//
//  PhonebookContactTests.swift
//  ippi Centrex SoftphoneTests
//

import Foundation
import Testing
@testable import ippi_Centrex_Softphone

@MainActor
struct PhonebookContactTests {
    @Test func myCardEditsOnlyExtraNumbers() {
        let me = PhonebookFixtures.me
        #expect(me.canEdit)
        #expect(!me.canDelete)
        #expect(!me.canChangeShare)
        #expect(me.extensionNumber == "101")
        #expect(me.editableNumbers.map(\.number) == ["33698765432"])
        #expect(me.badge == nil)
    }

    /// "Ma fiche" has no phonebookId until extra numbers are added: it stays editable
    @Test func myCardWithoutCardIsEditable() {
        let me = PhonebookFixtures.meWithoutCard
        #expect(me.canEdit)
        #expect(!me.canDelete)
        #expect(me.extensionNumber == "104")
        #expect(me.editableNumbers.isEmpty)
    }

    /// The API labels extensions "Extension"; the app shows its own localized word
    @Test func extensionLabelIsLocalized() {
        let colleague = PhonebookFixtures.colleagueWithoutCard
        #expect(colleague.label(for: colleague.numbers[0]) == String(localized: "phonebook.kind.extension"))
        let customer = PhonebookFixtures.customer
        #expect(customer.label(for: customer.numbers[0]) == "Mobile")
    }

    @Test func internalUsersAndCompanyContactsAreReadOnly() {
        let colleague = PhonebookFixtures.colleague
        #expect(!colleague.canEdit)
        #expect(!colleague.canDelete)
        #expect(colleague.badge == .extension)
        #expect(colleague.extensionNumber == "102")

        let company = PhonebookContact(
            id: "pb-5", phonebookId: 5, kind: .companyContact, firstName: "", lastName: "", company: "Support",
            numbers: [.init(serverId: 50, label: "", number: "3949")], isMe: false, isOwner: false, isShared: false
        )
        #expect(!company.canEdit)
        #expect(!company.canDelete)
        #expect(company.badge == .company)
    }

    @Test func personalContactOwnedByUser() {
        let contact = PhonebookFixtures.external(isOwner: true, isShared: false)
        #expect(contact.canEdit)
        #expect(contact.canDelete)
        #expect(contact.canChangeShare)
        #expect(contact.badge == .personal)
    }

    @Test func sharedContactFromColleague() {
        let contact = PhonebookFixtures.external(isOwner: false, isShared: true)
        #expect(contact.canEdit)
        #expect(!contact.canDelete)
        #expect(!contact.canChangeShare)
        #expect(contact.badge == .shared)
    }

    @Test func colleaguePrivateContactIsReadOnly() {
        let contact = PhonebookFixtures.external(isOwner: false, isShared: false)
        #expect(!contact.canEdit)
        #expect(!contact.canDelete)
    }

    @Test func contactWithoutIdCannotBeChanged() {
        let contact = PhonebookFixtures.external(isOwner: true, isShared: false, phonebookId: nil)
        #expect(!contact.canEdit)
        #expect(!contact.canDelete)
    }

    @Test func displayNameFallsBackToCompanyThenNumber() {
        #expect(PhonebookFixtures.customer.displayName == "Chloé Durand")
        let company = PhonebookContact(
            id: "a", phonebookId: 6, kind: .companyContact, firstName: " ", lastName: "", company: "Support",
            numbers: [.init(serverId: 1, label: "", number: "3949")], isMe: false, isOwner: false, isShared: false
        )
        #expect(company.displayName == "Support")
        let bare = PhonebookContact(
            id: "b", phonebookId: 7, kind: .externalContact, firstName: "", lastName: "", company: "",
            numbers: [.init(serverId: 1, label: "", number: "3949")], isMe: false, isOwner: true, isShared: false
        )
        #expect(bare.displayName == "3949")
        #expect(PhonebookFixtures.customer.initials == "CD")
    }

    @Test func searchMatchesNameCompanyAndNationalNumber() {
        let customer = PhonebookFixtures.customer
        #expect(customer.matches("chlo"))
        #expect(customer.matches("acme"))
        #expect(customer.matches("0612"))
        #expect(customer.matches("612345"))
        #expect(!customer.matches("bruno"))
        #expect(!customer.matches("0699"))
    }
}
