//
//  ServerHistoryServiceTests.swift
//  ippi Centrex SoftphoneTests
//

import Foundation
import Testing
@testable import ippi_Centrex_Softphone

@MainActor
struct ServerHistoryServiceTests {
    /// Same shape as the production API on 2026-10-08 (numbers changed)
    nonisolated static let cdrsJSON = """
    {"code":"OK","data":[
      {"user":"Alice_Martin","startTime":"2026-10-08 19:10:08","duration":5,"direction":"internal","caller":"101","callee":"104","callerFormated":"101","calleeFormated":"104","destination":"Internal call"},
      {"user":"Alice_Martin","startTime":"2026-10-08 19:09:28","duration":4,"direction":"in","caller":"anonymous","callee":"104","callerFormated":"anonymous","calleeFormated":"104","destination":"Incoming call"},
      {"user":"Alice_Martin","startTime":"2026-10-08 19:09:12","duration":0,"direction":"in","caller":"0612345678@entreprise.bx.ippi.com","callee":"104","callerFormated":"06 12 34 56 78","calleeFormated":"104","destination":"Incoming call"},
      {"user":"Alice_Martin","startTime":"2026-10-08 18:00:00","duration":"62","direction":"out","caller":"104","callee":"+33123456789","callerFormated":"104","calleeFormated":"+33 1 23 45 67 89","destination":"Outgoing call"},
      {"user":"Alice_Martin","startTime":"not a date","duration":1,"direction":"in","caller":"105","callee":"104"}
    ]}
    """

    private func fetch(_ json: String = Self.cdrsJSON, extensionNumber: String = "104") async throws -> [ServerCallRecord] {
        let transport = FakeTransport()
        transport.reply("create-token", FakeTransport.tokenOK)
        transport.reply("show-user-cdrs", json)
        let session = CentrexSession()
        session.extensionNumber = extensionNumber
        return try await CentrexServerHistoryService(client: .testClient(transport: transport), session: session).fetchRecords()
    }

    @Test func readsRecordsNewestFirstAndSkipsUnreadableDates() async throws {
        let records = try await fetch()
        #expect(records.count == 4)
        #expect(records.map(\.duration) == [5, 4, 0, 62])
        #expect(records[0].date == ISO8601DateFormatter().date(from: "2026-10-08T17:10:08Z"))
        #expect(Set(records.map(\.id)).count == 4)
    }

    @Test func incomingAndOutgoingCallsShowTheOtherParty() async throws {
        let records = try await fetch()
        #expect(records[2].direction == .incoming)
        #expect(records[2].remoteNumber == "0612345678")
        #expect(records[3].direction == .outgoing)
        #expect(records[3].remoteNumber == "+33123456789")
    }

    @Test func internalCallDirectionDependsOnWhoCalled() async throws {
        let received = try await fetch()
        #expect(received[0].isInternal)
        #expect(received[0].direction == .incoming)
        #expect(received[0].remoteNumber == "101")

        let placedJSON = #"{"code":"OK","data":[{"user":"Alice_Martin","startTime":"2026-10-08 19:10:08","duration":5,"direction":"internal","caller":"104","callee":"101"}]}"#
        let placed = try await fetch(placedJSON)
        #expect(placed[0].direction == .outgoing)
        #expect(placed[0].remoteNumber == "101")
    }

    @Test func unansweredIncomingCallIsMissed() async throws {
        let records = try await fetch()
        #expect(records[2].isMissed)
        #expect(!records[1].isMissed)
        #expect(!records[3].isMissed)
    }

    @Test func anonymousCallerCannotBeCalledBack() async throws {
        let records = try await fetch()
        #expect(records[1].isAnonymous)
        #expect(!records[1].canCallBack)
        #expect(records[2].canCallBack)
    }

    @Test func durationIsShownAsMinutesAndSeconds() async throws {
        let records = try await fetch()
        #expect(records[3].formattedDuration == "01:02")
    }
}
