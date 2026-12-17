//
//  VoicemailListView.swift
//  ippi Centrex Softphone
//

import SwiftUI

/// Messagerie tab: newest first, a blue dot on unheard messages; tap a message to play it
struct VoicemailListView: View {
    @Environment(\.appEnvironment) private var environment
    @State private var expandedID: String?
    @State private var loadingAudioID: String?
    /// Download then playback of the opened message (cancelled when the screen goes away)
    @State private var playbackTask: Task<Void, Never>?
    @State private var messageToDelete: VoicemailMessage?
    /// Messages whose deletion is in flight: their row is dimmed, inert, and shows a spinner
    @State private var deletingIDs: Set<String> = []
    @State private var errorMessage: String?

    private var store: VoicemailStore { environment.voicemailStore }
    private var player: VoicemailPlayer { environment.voicemailPlayer }

    var body: some View {
        Group {
            if store.messages.isEmpty {
                // In a List so that pull-to-refresh also works on an empty or failed mailbox
                List {
                    if store.lastError != nil {
                        Section {
                            RetryRow(title: "voicemail.error.title", isLoading: store.isLoading) {
                                await store.refresh()
                            }
                        }
                    } else {
                        Section {
                            emptyState
                                .frame(maxWidth: .infinity, minHeight: 360)
                                .listRowBackground(Color.clear)
                        }
                    }
                }
                .listStyle(.insetGrouped)
            } else {
                List {
                    if store.lastError != nil {
                        Section {
                            RetryRow(title: "voicemail.error.title", isLoading: store.isLoading) {
                                await store.refresh()
                            }
                        }
                    }
                    Section {
                        ForEach(store.messages) { message in
                            VStack(alignment: .leading, spacing: 10) {
                                Button {
                                    toggle(message)
                                } label: {
                                    row(for: message)
                                }
                                .buttonStyle(.plain)
                                if expandedID == message.id {
                                    controls(for: message)
                                }
                            }
                            .padding(.vertical, 4)
                            .opacity(deletingIDs.contains(message.id) ? 0.5 : 1)
                            .allowsHitTesting(!deletingIDs.contains(message.id))
                        }
                    }
                }
                .listStyle(.insetGrouped)
                .animation(.default, value: store.messages.map(\.id))
            }
        }
        .background { AppBackgroundGradient() }
        .navigationTitle(String(localized: "voicemail.title"))
        .task { await store.refresh() }
        .refreshable { await store.refresh() }
        .onDisappear {
            playbackTask?.cancel()
            player.stop()
            // Coming back shows the plain list, without an open player
            expandedID = nil
        }
        .confirmationDialog(
            String(localized: "voicemail.delete.confirm"),
            isPresented: Binding(get: { messageToDelete != nil }, set: { if !$0 { messageToDelete = nil } }),
            titleVisibility: .visible
        ) {
            Button(String(localized: "common.delete"), role: .destructive) {
                if let message = messageToDelete {
                    Task { await delete(message) }
                }
            }
            Button(String(localized: "common.cancel"), role: .cancel) {}
        }
        .alert(
            String(localized: "common.error"),
            isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })
        ) {
            Button(String(localized: "common.ok")) { errorMessage = nil }
        } message: {
            Text(errorMessage ?? "")
        }
    }

    @ViewBuilder
    private var emptyState: some View {
        if store.isLoading || !store.hasLoaded && store.lastError == nil {
            ProgressView()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            ContentUnavailableView(
                String(localized: "voicemail.empty.title"),
                systemImage: "recordingtape",
                description: Text("voicemail.empty.description")
            )
        }
    }

    // MARK: - Rows

    private func row(for message: VoicemailMessage) -> some View {
        HStack(spacing: 12) {
            Circle()
                .fill(message.isNew ? Color.ippiBlue : Color.clear)
                .frame(width: 8, height: 8)
            VStack(alignment: .leading, spacing: 3) {
                Text(callerTitle(for: message))
                    .font(.body)
                    .fontWeight(message.isNew ? .semibold : .regular)
                    .foregroundStyle(.primary)
                if let subtitle = callerSubtitle(for: message) {
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 3) {
                Text(message.date.formatted(date: .abbreviated, time: .shortened))
                Text(message.formattedDuration)
            }
            .font(.caption)
            .foregroundStyle(.secondary)
        }
        .contentShape(Rectangle())
    }

    private func controls(for message: VoicemailMessage) -> some View {
        let isCurrent = player.playingID == message.id
        return VStack(spacing: 10) {
            Slider(
                value: Binding(
                    get: { isCurrent ? player.progress : 0 },
                    set: { player.seek(to: $0) }
                ),
                in: 0...1
            )
            .tint(Color.ippiBlue)
            .disabled(!isCurrent)
            HStack(spacing: 24) {
                Button {
                    playbackTask?.cancel()
                    playbackTask = Task { await playOrPause(message) }
                } label: {
                    if loadingAudioID == message.id {
                        ProgressView()
                    } else {
                        Image(systemName: isCurrent && player.isPlaying ? "pause.circle.fill" : "play.circle.fill")
                            .font(.system(size: 36))
                            .foregroundStyle(Color.ippiBlue)
                    }
                }
                .disabled(environment.activeCallCount > 0)

                Button {
                    player.usesSpeaker.toggle()
                } label: {
                    Image(systemName: player.usesSpeaker ? "speaker.wave.3.fill" : "speaker.fill")
                        .font(.title3)
                        .foregroundStyle(player.usesSpeaker ? Color.ippiBlue : .secondary)
                }
                .accessibilityLabel(String(localized: "voicemail.speaker"))

                Spacer()

                if message.canCallBack {
                    Button {
                        callBack(message)
                    } label: {
                        Image(systemName: "phone.fill")
                            .font(.title3)
                            .foregroundStyle(Color.ippiBlue)
                    }
                    .accessibilityLabel(String(localized: "voicemail.callBack"))
                }

                if deletingIDs.contains(message.id) {
                    ProgressView()
                } else {
                    Button {
                        messageToDelete = message
                    } label: {
                        Image(systemName: "trash")
                            .font(.title3)
                            .foregroundStyle(.red)
                    }
                    .accessibilityLabel(String(localized: "common.delete"))
                }
            }
            .buttonStyle(.plain)
            if environment.activeCallCount > 0 {
                Text("voicemail.error.duringCall")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    // MARK: - Caller

    private func callerTitle(for message: VoicemailMessage) -> String {
        guard message.canCallBack else { return String(localized: "history.anonymous") }
        if let name = environment.contactsService.findContactName(for: message.callerNumber) {
            return name
        }
        if !message.callerName.isEmpty {
            return message.callerName
        }
        return PhoneNumberFormatter.format(message.callerNumber)
    }

    private func callerSubtitle(for message: VoicemailMessage) -> String? {
        guard message.canCallBack else { return nil }
        let number = PhoneNumberFormatter.format(message.callerNumber)
        return number == callerTitle(for: message) ? nil : number
    }

    // MARK: - Actions

    private func toggle(_ message: VoicemailMessage) {
        if expandedID == message.id {
            expandedID = nil
            player.stop()
        } else {
            player.stop()
            expandedID = message.id
            playbackTask?.cancel()
            playbackTask = Task { await playOrPause(message) }
        }
    }

    private func playOrPause(_ message: VoicemailMessage) async {
        guard environment.activeCallCount == 0 else { return }
        if player.playingID == message.id {
            player.togglePause()
            return
        }
        loadingAudioID = message.id
        defer { loadingAudioID = nil }
        do {
            let audio = try await store.audio(for: message)
            // A call may have arrived during the download: playing now would take the
            // audio session from it
            guard !Task.isCancelled, expandedID == message.id, environment.activeCallCount == 0 else { return }
            try player.play(audio, id: message.id)
        } catch {
            Log.centrex.failure("Voicemail playback failed", error: error)
            errorMessage = String(localized: "voicemail.error.audio")
        }
    }

    private func callBack(_ message: VoicemailMessage) {
        player.stop()
        Task {
            do {
                try await environment.callService.dial(CentrexNumberFormat.dialDestination(for: message.callerNumber))
            } catch {
                Log.general.failure("Failed to call back from voicemail", error: error)
                errorMessage = error.localizedDescription
            }
        }
    }

    private func delete(_ message: VoicemailMessage) async {
        guard !deletingIDs.contains(message.id) else { return }
        if player.playingID == message.id {
            playbackTask?.cancel()
            player.stop()
        }
        deletingIDs.insert(message.id)
        defer { deletingIDs.remove(message.id) }
        do {
            try await store.delete(message)
            if expandedID == message.id { expandedID = nil }
        } catch {
            errorMessage = String(localized: "voicemail.error.delete")
        }
    }
}
