//
//  SettingsAccountDetailsTests.swift
//  ippi Centrex SoftphoneTests
//

import Testing
@testable import ippi_Centrex_Softphone

@MainActor
struct SettingsAccountDetailsTests {
    @Test func extensionAndDomain() {
        let details = SettingsViewModel.accountDetails(extensionNumber: "101", domain: "entreprise.bx.ippi.com")
        #expect(details?.contains("101") == true)
        #expect(details?.hasSuffix(" · entreprise.bx.ippi.com") == true)
    }

    @Test func domainOnlyBeforePhonebookLoads() {
        #expect(SettingsViewModel.accountDetails(extensionNumber: nil, domain: "entreprise.bx.ippi.com") == "entreprise.bx.ippi.com")
    }

    @Test func nothingWhenLoggedOut() {
        #expect(SettingsViewModel.accountDetails(extensionNumber: nil, domain: nil) == nil)
    }
}
