//
//  SIPAddressHelperCentrexTests.swift
//  ippi Centrex SoftphoneTests
//

import Testing
@testable import ippi_Centrex_Softphone

struct SIPAddressHelperCentrexTests {
    @Test func centrexUsernameShowsUserPartOnly() {
        #expect(SIPAddressHelper.displayableUser(from: "sip:alice@entreprise.bx.ippi.com;transport=tls") == "alice")
    }

    @Test func centrexExtensionShowsNumberOnly() {
        #expect(SIPAddressHelper.displayableUser(from: "sip:101@entreprise.bx.ippi.com") == "101")
    }

    @Test func foreignDomainKeepsDomain() {
        #expect(SIPAddressHelper.displayableUser(from: "sip:bob@example.com") == "bob@example.com")
    }

    @Test func centrexDomainCountsAsIppiDomain() {
        #expect(SIPAddressHelper.isIppiDomain("entreprise.bx.ippi.com"))
        #expect(!SIPAddressHelper.isIppiDomain("example.com"))
    }
}
