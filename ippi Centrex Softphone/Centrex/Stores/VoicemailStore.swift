//
//  VoicemailStore.swift
//  ippi Centrex Softphone
//

import Foundation

/// Messagerie tab: voicemails and their audio, in memory only; refreshed every 10 minutes
/// while the app is in the foreground (no voicemail push before stage 5)
@Observable
final class VoicemailStore {
    static let pollingInterval: Duration = .seconds(600)

    private(set) var messages: [VoicemailMessage] = []
    private(set) var isLoading = false
    private(set) var lastError: CentrexAPIError?
    private(set) var hasLoaded = false

    var unreadCount: Int {
        messages.filter(\.isNew).count
    }

    @ObservationIgnored private let service: any VoicemailServicing
    @ObservationIgnored private var latestRequest = 0
    /// Downloaded audio (voice of the callers): memory only, dropped at logout
    @ObservationIgnored private var audioCache: [String: Data] = [:]
    @ObservationIgnored private var pollingTask: Task<Void, Never>?

    init(service: any VoicemailServicing) {
        self.service = service
    }

    func refresh() async {
        latestRequest += 1
        let request = latestRequest
        isLoading = true
        let result: Result<[VoicemailMessage], Error>
        do {
            result = .success(try await service.fetchMessages())
        } catch {
            result = .failure(error)
        }
        guard request == latestRequest else { return }
        isLoading = false
        switch result {
        case .success(let fresh):
            messages = fresh
            hasLoaded = true
            lastError = nil
            let ids = Set(fresh.map(\.id))
            audioCache = audioCache.filter { ids.contains($0.key) }
        case .failure(let error):
            lastError = (error as? CentrexAPIError) ?? .invalidResponse
            Log.centrex.failure("Voicemail refresh failed", error: error)
        }
    }

    /// WAV audio of a message. Downloading it marks the message listened on the server;
    /// the list shows it at once, without a reload.
    func audio(for message: VoicemailMessage) async throws -> Data {
        if let cached = audioCache[message.id] {
            return cached
        }
        let audio = try await service.fetchAudio(messageID: message.id)
        audioCache[message.id] = audio
        if let index = messages.firstIndex(where: { $0.id == message.id }) {
            messages[index].isNew = false
        }
        return audio
    }

    func delete(_ message: VoicemailMessage) async throws {
        try await service.deleteMessage(messageID: message.id)
        messages.removeAll { $0.id == message.id }
        audioCache[message.id] = nil
        await refresh()
    }

    /// Refresh now, then every `interval` until stopPolling() (background, logout)
    func startPolling(every interval: Duration = VoicemailStore.pollingInterval) {
        stopPolling()
        pollingTask = Task { [weak self] in
            while !Task.isCancelled {
                await self?.refresh()
                try? await Task.sleep(for: interval)
            }
        }
    }

    func stopPolling() {
        pollingTask?.cancel()
        pollingTask = nil
    }

    /// Logout
    func clear() {
        stopPolling()
        latestRequest += 1
        isLoading = false
        messages = []
        audioCache = [:]
        hasLoaded = false
        lastError = nil
    }
}
