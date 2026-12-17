//
//  ServerHistoryService.swift
//  ippi Centrex Softphone
//

import Foundation

protocol ServerHistoryServicing {
    /// Newest first
    func fetchRecords() async throws -> [ServerCallRecord]
}

/// show-user-cdrs: the centrex call history of the user (no filter, sorted here)
final class CentrexServerHistoryService: ServerHistoryServicing {
    private let client: CentrexAPIClient
    private let session: CentrexSession

    init(client: CentrexAPIClient, session: CentrexSession) {
        self.client = client
        self.session = session
    }

    func fetchRecords() async throws -> [ServerCallRecord] {
        let entries = try await client.post("show-user-cdrs", decoding: [ServerCallRecordDTO].self)
        let parser = CentrexDateParser(timeZone: session.timeZone)
        var seen: [String: Int] = [:]
        let records = entries.compactMap { entry -> ServerCallRecord? in
            guard let record = entry.record(extensionNumber: session.extensionNumber, parser: parser) else { return nil }
            // Same second, same parties: keep both, with distinct ids
            let occurrence = seen[record.id, default: 0]
            seen[record.id] = occurrence + 1
            guard occurrence > 0 else { return record }
            return ServerCallRecord(
                id: "\(record.id)#\(occurrence)", date: record.date, duration: record.duration,
                direction: record.direction, remoteNumber: record.remoteNumber, isInternal: record.isInternal
            )
        }
        return records.sorted { $0.date > $1.date }
    }
}

/// show-user-cdrs entry. `user` (always the history's owner), callerFormated, calleeFormated
/// and destination (a label such as "Incoming call") are not used.
struct ServerCallRecordDTO: Decodable {
    let startTime: String?
    let duration: Int?
    let direction: String?
    let caller: String?
    let callee: String?

    private enum CodingKeys: String, CodingKey {
        case startTime, duration, direction, caller, callee
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        startTime = container.decodeFlexibleString(forKey: .startTime)
        duration = container.decodeFlexibleInt(forKey: .duration)
        direction = container.decodeFlexibleString(forKey: .direction)
        caller = container.decodeFlexibleString(forKey: .caller)
        callee = container.decodeFlexibleString(forKey: .callee)
    }

    /// "in" shows the caller, "out" the callee. "internal" is outgoing when the caller is the
    /// user's own extension, incoming otherwise. (The webphone compares `user` with the login,
    /// but on the production API `user` is always the history's owner — checked 2026-10-08.)
    func record(extensionNumber: String?, parser: CentrexDateParser) -> ServerCallRecord? {
        guard let startTime, let date = parser.date(from: startTime) else { return nil }
        let isInternal = direction == "internal"
        let placedByUser: Bool
        switch direction {
        case "out":
            placedByUser = true
        case "internal":
            placedByUser = extensionNumber != nil && caller == extensionNumber
        default:
            placedByUser = false
        }
        let remote = placedByUser ? callee : caller
        return ServerCallRecord(
            id: "\(startTime)|\(caller ?? "")|\(callee ?? "")",
            date: date,
            duration: max(duration ?? 0, 0),
            direction: placedByUser ? .outgoing : .incoming,
            remoteNumber: SIPAddressHelper.extractPhoneNumber(from: remote ?? ""),
            isInternal: isInternal
        )
    }
}
