//
//  FakeHistoryAndVoicemailServices.swift
//  ippi Centrex SoftphoneTests
//

import Foundation
@testable import ippi_Centrex_Softphone

@MainActor
final class FakeServerHistoryService: ServerHistoryServicing {
    var records: [ServerCallRecord] = [
        ServerCallRecord(id: "a", date: Date(timeIntervalSince1970: 200), duration: 0, direction: .incoming, remoteNumber: "0612345678", isInternal: false),
        ServerCallRecord(id: "b", date: Date(timeIntervalSince1970: 100), duration: 60, direction: .outgoing, remoteNumber: "101", isInternal: true),
    ]
    var error: CentrexAPIError?
    private(set) var fetchCount = 0

    func fetchRecords() async throws -> [ServerCallRecord] {
        fetchCount += 1
        if let error { throw error }
        return records
    }
}

@MainActor
final class FakeVoicemailService: VoicemailServicing {
    var messages: [VoicemailMessage] = [
        VoicemailMessage(id: "2", callerNumber: "101", callerName: "Paul D", date: Date(timeIntervalSince1970: 200), duration: 6, isNew: true),
        VoicemailMessage(id: "1", callerNumber: "0612345678", callerName: "", date: Date(timeIntervalSince1970: 100), duration: 30, isNew: false),
    ]
    var error: CentrexAPIError?
    private(set) var fetchCount = 0
    private(set) var audioRequests: [String] = []
    private(set) var deleted: [String] = []

    func fetchMessages() async throws -> [VoicemailMessage] {
        fetchCount += 1
        if let error { throw error }
        return messages
    }

    func fetchAudio(messageID: String) async throws -> Data {
        audioRequests.append(messageID)
        if let error { throw error }
        return Data("RIFF\(messageID)".utf8)
    }

    func deleteMessage(messageID: String) async throws {
        if let error { throw error }
        deleted.append(messageID)
        messages.removeAll { $0.id == messageID }
    }
}

/// Voicemail service whose list fetches wait for the test, to replay races
@MainActor
final class GatedVoicemailService: VoicemailServicing {
    private var pending: [CheckedContinuation<[VoicemailMessage], Error>] = []
    var pendingCount: Int { pending.count }

    func fetchMessages() async throws -> [VoicemailMessage] {
        try await withCheckedThrowingContinuation { pending.append($0) }
    }

    func release(with messages: [VoicemailMessage]) {
        pending.removeFirst().resume(returning: messages)
    }

    func fetchAudio(messageID: String) async throws -> Data { Data() }
    func deleteMessage(messageID: String) async throws {}
}
