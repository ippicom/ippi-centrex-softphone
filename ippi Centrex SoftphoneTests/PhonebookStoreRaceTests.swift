//
//  PhonebookStoreRaceTests.swift
//  ippi Centrex SoftphoneTests
//

import Foundation
import Testing
@testable import ippi_Centrex_Softphone

@MainActor
struct PhonebookStoreRaceTests {
    private let cacheURL = FileManager.default.temporaryDirectory
        .appendingPathComponent(UUID().uuidString)
        .appendingPathComponent("phonebook.json")

    /// Logout while show-phonebook is in flight: the previous user's late answer must be dropped
    @Test func lateAnswerAfterLogoutIsDropped() async {
        let service = GatedPhonebookService()
        let store = PhonebookStore(service: service, cache: PhonebookCache(fileURL: cacheURL))

        let refresh = Task { await store.refresh() }
        await waitUntil { service.pendingCount == 1 }
        store.clear()
        service.release(with: PhonebookFixtures.all)
        await refresh.value

        #expect(store.contacts.isEmpty)
        #expect(store.name(forNumber: "102") == nil)
        #expect(!FileManager.default.fileExists(atPath: cacheURL.path))
        #expect(!store.isLoading)
    }

    /// Two refreshes in flight (e.g. foreground, then reload after a save): the older answer must not win
    @Test func olderAnswerDoesNotOverwriteNewerOne() async {
        let service = GatedPhonebookService()
        let store = PhonebookStore(service: service, cache: PhonebookCache(fileURL: cacheURL))

        let older = Task { await store.refresh() }
        await waitUntil { service.pendingCount == 1 }
        let newer = Task { await store.refresh() }
        await waitUntil { service.pendingCount == 2 }

        service.release(1, with: PhonebookFixtures.all)
        await newer.value
        service.release(0, with: [PhonebookFixtures.me])
        await older.value

        #expect(store.contacts.count == 3)
        #expect(PhonebookCache(fileURL: cacheURL).load().count == 3)
        #expect(!store.isLoading)
    }
}
