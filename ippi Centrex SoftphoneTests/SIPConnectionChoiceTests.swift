//
//  SIPConnectionChoiceTests.swift
//  ippi Centrex SoftphoneTests
//

import Foundation
import Testing
@testable import ippi_Centrex_Softphone

struct SIPConnectionChoiceTests {
    private func makeDefaults() -> UserDefaults {
        let suite = "SIPConnectionChoiceTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        return defaults
    }

    @Test func connectionIsOnByDefault() {
        #expect(!SIPConnectionChoice(defaults: makeDefaults()).isDisabledByUser)
    }

    @Test func choiceIsRememberedAcrossInstances() {
        let defaults = makeDefaults()
        SIPConnectionChoice(defaults: defaults).isDisabledByUser = true
        #expect(SIPConnectionChoice(defaults: defaults).isDisabledByUser)

        SIPConnectionChoice(defaults: defaults).isDisabledByUser = false
        #expect(!SIPConnectionChoice(defaults: defaults).isDisabledByUser)
    }
}
