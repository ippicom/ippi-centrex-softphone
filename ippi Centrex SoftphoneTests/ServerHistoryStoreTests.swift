//
//  ServerHistoryStoreTests.swift
//  ippi Centrex SoftphoneTests
//

import Foundation
import Testing
@testable import ippi_Centrex_Softphone

@MainActor
struct ServerHistoryStoreTests {
    @Test func refreshLoadsRecords() async {
        let store = ServerHistoryStore(service: FakeServerHistoryService())
        #expect(!store.hasLoaded)
        await store.refresh()
        #expect(store.records.map(\.id) == ["a", "b"])
        #expect(store.hasLoaded)
        #expect(store.lastError == nil)
    }

    @Test func failedRefreshKeepsRecordsAndReportsError() async {
        let service = FakeServerHistoryService()
        let store = ServerHistoryStore(service: service)
        await store.refresh()
        service.error = .network
        await store.refresh()
        #expect(store.records.count == 2)
        #expect(store.lastError == .network)
    }

    @Test func clearForgetsEverything() async {
        let store = ServerHistoryStore(service: FakeServerHistoryService())
        await store.refresh()
        store.clear()
        #expect(store.records.isEmpty)
        #expect(!store.hasLoaded)
    }
}

@MainActor
final class GatedServerHistoryService: ServerHistoryServicing {
    private var pending: [CheckedContinuation<[ServerCallRecord], Error>] = []
    var pendingCount: Int { pending.count }

    func fetchRecords() async throws -> [ServerCallRecord] {
        try await withCheckedThrowingContinuation { pending.append($0) }
    }

    func release(with records: [ServerCallRecord]) {
        pending.removeFirst().resume(returning: records)
    }
}

extension ServerHistoryStoreTests {
    @Test func lateAnswerAfterLogoutIsDropped() async {
        let service = GatedServerHistoryService()
        let store = ServerHistoryStore(service: service)

        let refresh = Task { await store.refresh() }
        await waitUntil { service.pendingCount == 1 }
        store.clear()
        service.release(with: FakeServerHistoryService().records)
        await refresh.value

        #expect(store.records.isEmpty)
        #expect(!store.isLoading)
    }

    @Test func recordsAreFilteredLikeTheIPhoneHistory() {
        func record(_ id: String, _ direction: ServerCallRecord.Direction, _ duration: Int) -> ServerCallRecord {
            ServerCallRecord(id: id, date: .now, duration: duration, direction: direction, remoteNumber: "101", isInternal: true)
        }
        let records = [record("in", .incoming, 30), record("missed", .incoming, 0), record("out", .outgoing, 12)]
        #expect(records.filtered(by: .all).map(\.id) == ["in", "missed", "out"])
        #expect(records.filtered(by: .missed).map(\.id) == ["missed"])
        #expect(records.filtered(by: .incoming).map(\.id) == ["in", "missed"])
        #expect(records.filtered(by: .outgoing).map(\.id) == ["out"])
    }
}
