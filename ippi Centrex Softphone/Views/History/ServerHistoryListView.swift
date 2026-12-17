//
//  ServerHistoryListView.swift
//  ippi Centrex Softphone
//

import SwiftUI

/// Récents › Tous les appels: every call of the extension, from the centrex
struct ServerHistoryListView: View {
    /// From the Récents search bar: matches the shown name or the number
    var searchText: String = ""

    @Environment(\.appEnvironment) private var environment

    @State private var filter: CallHistoryViewModel.HistoryFilter = .all

    private var store: ServerHistoryStore { environment.serverHistoryStore }

    var body: some View {
        Group {
            if store.records.isEmpty {
                // In a List so that pull-to-refresh also works on an empty or failed history
                List {
                    if store.lastError != nil {
                        Section {
                            RetryRow(title: "history.server.error.title", isLoading: store.isLoading) {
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
                            RetryRow(title: "history.server.error.title", isLoading: store.isLoading) {
                                await store.refresh()
                            }
                        }
                    }
                    // Filter picker as list header, as in the iPhone history
                    Section {
                        Picker(String(localized: "history.filter.all"), selection: $filter) {
                            ForEach(CallHistoryViewModel.HistoryFilter.allCases, id: \.self) { filter in
                                Text(filterName(for: filter)).tag(filter)
                            }
                        }
                        .pickerStyle(.segmented)
                        .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))
                        .listRowBackground(Color.clear)
                    }
                    let records = store.records.filtered(by: filter).filter(matchesSearch)
                    if records.isEmpty {
                        Section {
                            ContentUnavailableView(
                                String(localized: "history.filter.empty.title"),
                                systemImage: "phone.badge.waveform",
                                description: Text("history.filter.empty.description")
                            )
                            .listRowBackground(Color.clear)
                        }
                    } else {
                    Section {
                        ForEach(records) { record in
                            Button {
                                callBack(record)
                            } label: {
                                row(for: record)
                            }
                            .buttonStyle(.plain)
                            // Not .disabled: it would grey the row and turn a missed call pale
                            .allowsHitTesting(record.canCallBack)
                        }
                    }
                    }
                }
                .listStyle(.insetGrouped)
            }
        }
        .navigationTitle(String(localized: "history.title"))
        .task { await store.refresh() }
        .refreshable { await store.refresh() }
        .onChange(of: environment.activeCallCount) { oldCount, newCount in
            // The centrex writes the call record when the call ends
            if oldCount > 0 && newCount == 0 {
                Task {
                    try? await Task.sleep(for: .seconds(2))
                    await store.refresh()
                }
            }
        }
    }

    @ViewBuilder
    private var emptyState: some View {
        if store.isLoading || !store.hasLoaded && store.lastError == nil {
            ProgressView()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            ContentUnavailableView(
                String(localized: "history.empty.title"),
                systemImage: "phone.badge.waveform",
                description: Text("history.server.empty.description")
            )
        }
    }

    private func row(for record: ServerCallRecord) -> some View {
        HStack(spacing: 12) {
            Image(systemName: record.direction == .incoming ? "phone.arrow.down.left" : "phone.arrow.up.right")
                .foregroundStyle(record.isMissed ? .red : (record.direction == .incoming ? .green : .blue))
                .frame(width: 24)
            VStack(alignment: .leading, spacing: 4) {
                Text(title(for: record))
                    .font(.body)
                    .fontWeight(record.isMissed ? .semibold : .regular)
                    .foregroundStyle(record.isMissed ? .red : .primary)
                if let subtitle = subtitle(for: record) {
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                HStack(spacing: 4) {
                    Text(record.date.formatted(date: .abbreviated, time: .shortened))
                    if record.duration > 0 {
                        Text("•")
                        Text(record.formattedDuration)
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }
            Spacer()
            if record.canCallBack {
                Image(systemName: "phone.fill")
                    .foregroundStyle(Color.ippiBlue)
            }
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle())
    }

    private func matchesSearch(_ record: ServerCallRecord) -> Bool {
        let query = searchText.trimmingCharacters(in: .whitespaces).lowercased()
        guard !query.isEmpty else { return true }
        if title(for: record).lowercased().contains(query) { return true }
        guard record.canCallBack else { return false }
        let digits = query.filter(\.isNumber)
        guard !digits.isEmpty else { return false }
        let number = record.remoteNumber.filter(\.isNumber)
        // 06… typed for a number stored as +336…
        let national = digits.hasPrefix("0") ? "33" + digits.dropFirst() : digits
        return number.contains(digits) || number.contains(national)
    }

    private func filterName(for filter: CallHistoryViewModel.HistoryFilter) -> String {
        switch filter {
        case .all: String(localized: "history.filter.all")
        case .missed: String(localized: "history.filter.missed")
        case .incoming: String(localized: "history.filter.incoming")
        case .outgoing: String(localized: "history.filter.outgoing")
        }
    }

    private func title(for record: ServerCallRecord) -> String {
        guard record.canCallBack else { return String(localized: "history.anonymous") }
        return environment.contactsService.findContactName(for: record.remoteNumber)
            ?? PhoneNumberFormatter.format(record.remoteNumber)
    }

    private func subtitle(for record: ServerCallRecord) -> String? {
        guard record.canCallBack else { return nil }
        let number = PhoneNumberFormatter.format(record.remoteNumber)
        return number == title(for: record) ? nil : number
    }

    private func callBack(_ record: ServerCallRecord) {
        guard record.canCallBack else { return }
        Task {
            do {
                try await environment.callService.dial(CentrexNumberFormat.dialDestination(for: record.remoteNumber))
            } catch {
                Log.general.failure("Failed to call back from the centrex history", error: error)
            }
        }
    }
}
