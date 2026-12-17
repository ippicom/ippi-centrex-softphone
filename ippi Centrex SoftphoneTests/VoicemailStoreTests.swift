//
//  VoicemailStoreTests.swift
//  ippi Centrex SoftphoneTests
//

import Foundation
import Testing
@testable import ippi_Centrex_Softphone

@MainActor
struct VoicemailStoreTests {
    @Test func refreshLoadsMessagesAndCountsUnread() async {
        let store = VoicemailStore(service: FakeVoicemailService())
        await store.refresh()
        #expect(store.messages.map(\.id) == ["2", "1"])
        #expect(store.unreadCount == 1)
    }

    /// The server marks the message read when its audio is downloaded: the badge drops at once
    @Test func listeningMarksTheMessageListened() async throws {
        let service = FakeVoicemailService()
        let store = VoicemailStore(service: service)
        await store.refresh()

        let audio = try await store.audio(for: store.messages[0])

        #expect(audio == Data("RIFF2".utf8))
        #expect(store.unreadCount == 0)
        #expect(service.fetchCount == 1)
    }

    @Test func audioIsDownloadedOncePerSession() async throws {
        let service = FakeVoicemailService()
        let store = VoicemailStore(service: service)
        await store.refresh()

        _ = try await store.audio(for: store.messages[0])
        _ = try await store.audio(for: store.messages[0])

        #expect(service.audioRequests == ["2"])
    }

    @Test func deleteRemovesTheMessageThenReloads() async throws {
        let service = FakeVoicemailService()
        let store = VoicemailStore(service: service)
        await store.refresh()

        try await store.delete(store.messages[1])

        #expect(service.deleted == ["1"])
        #expect(store.messages.map(\.id) == ["2"])
        #expect(service.fetchCount == 2)
    }

    @Test func lateAnswerAfterLogoutIsDropped() async {
        let service = GatedVoicemailService()
        let store = VoicemailStore(service: service)

        let refresh = Task { await store.refresh() }
        await waitUntil { service.pendingCount == 1 }
        store.clear()
        service.release(with: [VoicemailMessage(id: "9", callerNumber: "101", callerName: "", date: Date(), duration: 3, isNew: true)])
        await refresh.value

        #expect(store.messages.isEmpty)
        #expect(store.unreadCount == 0)
        #expect(!store.isLoading)
    }

    @Test func pollingRefreshesUntilStopped() async throws {
        let service = FakeVoicemailService()
        let store = VoicemailStore(service: service)

        store.startPolling(every: .milliseconds(20))
        // Wait on the condition, not on the clock: the main actor may be busy with other suites
        for _ in 0..<300 where service.fetchCount < 2 {
            try await Task.sleep(for: .milliseconds(10))
        }
        store.stopPolling()
        let countAfterStop = service.fetchCount
        try await Task.sleep(for: .milliseconds(80))

        #expect(countAfterStop >= 2)
        #expect(service.fetchCount == countAfterStop)
    }

    @Test func clearForgetsMessagesAndAudio() async throws {
        let service = FakeVoicemailService()
        let store = VoicemailStore(service: service)
        await store.refresh()
        _ = try await store.audio(for: store.messages[0])

        store.clear()
        await store.refresh()
        _ = try await store.audio(for: store.messages[0])

        #expect(service.audioRequests == ["2", "2"])
    }
}
