//
//  SIPURITests.swift
//  ippi Centrex SoftphoneTests
//

import Testing
@testable import ippi_Centrex_Softphone

@MainActor
struct SIPURITests {
    @Test(arguments: [
        ("101", "sip:101@entreprise.bx.ippi.com"),
        ("+33612345678", "sip:+33612345678@entreprise.bx.ippi.com"),
        ("alice", "sip:alice@entreprise.bx.ippi.com"),
        ("alice@example.com", "sip:alice@example.com"),
        ("sip:alice@example.com", "sip:alice@example.com"),
        ("SIP:alice@example.com", "SIP:alice@example.com"),
        ("sips:alice@example.com", "sips:alice@example.com"),
    ])
    func destinationURI(destination: String, expected: String) {
        #expect(SIPAddressHelper.sipURI(for: destination, domain: "entreprise.bx.ippi.com") == expected)
    }
}
