//
//  ContactsServiceLookupTests.swift
//  ippi Centrex SoftphoneTests
//

import Testing
@testable import ippi_Centrex_Softphone

@MainActor
struct ContactsServiceLookupTests {
    @Test func phonebookNameComesFirst() {
        let service = ContactsService()
        service.externalNameLookup = { $0 == "102" ? "Bruno Petit" : nil }

        #expect(service.findContactName(for: "102") == "Bruno Petit")
        #expect(service.findContactName(for: "0699999999") == nil)
    }
}
