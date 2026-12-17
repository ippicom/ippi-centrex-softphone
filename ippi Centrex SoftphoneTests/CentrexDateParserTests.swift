//
//  CentrexDateParserTests.swift
//  ippi Centrex SoftphoneTests
//

import Foundation
import Testing
@testable import ippi_Centrex_Softphone

@MainActor
struct CentrexDateParserTests {
    private func utc(_ iso: String) -> Date? {
        ISO8601DateFormatter().date(from: iso)
    }

    /// Seen on the production API: startTime 19:10:08 for a call made at 19:10 Paris time
    @Test func parsesLocalTimeInCentrexTimeZone() {
        let parser = CentrexDateParser(timeZone: TimeZone(identifier: "Europe/Paris")!)
        #expect(parser.date(from: "2026-10-08 19:10:08") == utc("2026-10-08T17:10:08Z"))
    }

    @Test func usesTheGivenTimeZone() {
        let parser = CentrexDateParser(timeZone: TimeZone(identifier: "America/New_York")!)
        #expect(parser.date(from: "2026-10-08 19:10:08") == utc("2026-10-08T23:10:08Z"))
    }

    @Test func rejectsOtherFormats() {
        let parser = CentrexDateParser(timeZone: CentrexDateParser.defaultTimeZone)
        #expect(parser.date(from: "") == nil)
        #expect(parser.date(from: "08/10/2026 19:10") == nil)
    }

    @Test func sessionDefaultsToParisAndResets() {
        let session = CentrexSession()
        #expect(session.timeZone.identifier == "Europe/Paris")
        session.extensionNumber = "104"
        session.timeZone = TimeZone(identifier: "America/New_York")!
        session.reset()
        #expect(session.extensionNumber == nil)
        #expect(session.timeZone.identifier == "Europe/Paris")
    }
}
