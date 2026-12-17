//
//  PhonebookStoreTests.swift
//  ippi Centrex SoftphoneTests
//

import Foundation
import Testing
@testable import ippi_Centrex_Softphone

@MainActor
struct PhonebookStoreTests {
    private let cacheURL = FileManager.default.temporaryDirectory
        .appendingPathComponent(UUID().uuidString)
        .appendingPathComponent("phonebook.json")

    private func makeStore(_ service: FakePhonebookService) -> PhonebookStore {
        PhonebookStore(service: service, cache: PhonebookCache(fileURL: cacheURL))
    }

    @Test func refreshLoadsAndGroupsContacts() async {
        let store = makeStore(FakePhonebookService())
        await store.refresh()

        #expect(store.me == PhonebookFixtures.me)
        #expect(store.groupedContacts.map(\.letter) == ["B", "C"])
        #expect(store.groupedContacts.flatMap(\.contacts).map(\.id) == ["pb-2", "pb-3"])
        #expect(store.lastError == nil)
    }

    @Test func callerNamesResolveWhateverTheNumberFormat() async {
        let store = makeStore(FakePhonebookService())
        await store.refresh()

        #expect(store.name(forNumber: "+33612345678") == "Chloé Durand")
        #expect(store.name(forNumber: "0612345678") == "Chloé Durand")
        #expect(store.name(forNumber: "102") == "Bruno Petit")
        #expect(store.name(forNumber: "101") == nil)
        #expect(store.name(forNumber: "0699999999") == nil)
    }

    @Test func namesAreSharedWithTheNotificationExtensionAndForgottenAtLogout() async throws {
        let suite = "test-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = PhonebookStore(service: FakePhonebookService(), cache: PhonebookCache(fileURL: cacheURL), sharedDefaults: defaults)
        await store.refresh()

        let names = defaults.dictionary(forKey: CallerNameShare.defaultsKey) as? [String: String]
        #expect(names?[CallerNameShare.key(for: "+33612345678")] == "Chloé Durand")
        #expect(names?[CallerNameShare.key(for: "0612345678")] == "Chloé Durand")
        #expect(names?[CallerNameShare.key(for: "102")] == "Bruno Petit")
        #expect(names?[CallerNameShare.key(for: "101")] == nil)

        store.clear()
        #expect(defaults.dictionary(forKey: CallerNameShare.defaultsKey) == nil)
    }

    @Test func failedRefreshKeepsListAndReportsError() async {
        let service = FakePhonebookService()
        let store = makeStore(service)
        await store.refresh()

        service.fetchError = .network
        await store.refresh()
        #expect(store.contacts.count == 3)
        #expect(store.lastError == .network)

        service.fetchError = nil
        await store.refresh()
        #expect(store.lastError == nil)
    }

    @Test func cacheSurvivesRestart() async {
        let store = makeStore(FakePhonebookService())
        await store.refresh()

        let restarted = PhonebookStore(service: FakePhonebookService(), cache: PhonebookCache(fileURL: cacheURL))

        #expect(restarted.contacts == PhonebookFixtures.all)
        #expect(restarted.name(forNumber: "102") == "Bruno Petit")
    }

    @Test func clearForgetsMemoryAndDisk() async {
        let store = makeStore(FakePhonebookService())
        await store.refresh()

        store.clear()

        #expect(store.contacts.isEmpty)
        #expect(store.name(forNumber: "102") == nil)
        #expect(!FileManager.default.fileExists(atPath: cacheURL.path))
    }

    @Test func savingNewDraftAddsThenReloads() async throws {
        let service = FakePhonebookService()
        let store = makeStore(service)
        var draft = PhonebookContactDraft()
        draft.lastName = "Martin"
        draft.numbers[0].number = "0612345678"

        try await store.save(draft)

        #expect(service.added.count == 1)
        #expect(service.updated.isEmpty)
        #expect(service.fetchCount == 1)
    }

    @Test func savingExistingDraftUpdates() async throws {
        let service = FakePhonebookService()
        let store = makeStore(service)

        try await store.save(PhonebookContactDraft(editing: PhonebookFixtures.customer))

        #expect(service.updated.first?.id == 3)
        #expect(service.added.isEmpty)
    }

    @Test func deleteSendsIdThenReloads() async throws {
        let service = FakePhonebookService()
        let store = makeStore(service)

        try await store.delete(PhonebookFixtures.customer)

        #expect(service.deleted == [3])
        #expect(service.fetchCount == 1)
    }

    @Test func searchCoversNamesCompaniesAndNumbers() async {
        let store = makeStore(FakePhonebookService())
        await store.refresh()

        #expect(store.search("acme").map(\.id) == ["pb-3"])
        #expect(store.search("0612").map(\.id) == ["pb-3"])
        #expect(store.search("bru").map(\.id) == ["pb-2"])
    }
}
