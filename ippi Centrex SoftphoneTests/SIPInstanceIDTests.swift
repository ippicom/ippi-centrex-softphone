//
//  SIPInstanceIDTests.swift
//  ippi Centrex SoftphoneTests
//

import Foundation
import Testing
@testable import ippi_Centrex_Softphone

struct SIPInstanceIDTests {

    private func freshDefaults() -> UserDefaults {
        let suite = "SIPInstanceIDTests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        return defaults
    }

    @Test func generatesABareUUIDOnFirstUse() {
        // liblinphone adds the urn:uuid: prefix itself
        let id = SIPInstanceID.current(in: freshDefaults())
        #expect(!id.hasPrefix("urn:"))
        #expect(UUID(uuidString: id) != nil)
        #expect(id == id.lowercased())
    }

    @Test func staysTheSameAcrossCalls() {
        let defaults = freshDefaults()
        let first = SIPInstanceID.current(in: defaults)
        #expect(SIPInstanceID.current(in: defaults) == first)
    }

    @Test func replacesAnInvalidStoredValue() {
        let defaults = freshDefaults()
        defaults.set("garbage", forKey: SIPInstanceID.defaultsKey)
        let id = SIPInstanceID.current(in: defaults)
        #expect(id != "garbage")
        #expect(UUID(uuidString: id) != nil)
        #expect(SIPInstanceID.current(in: defaults) == id)
    }
}
