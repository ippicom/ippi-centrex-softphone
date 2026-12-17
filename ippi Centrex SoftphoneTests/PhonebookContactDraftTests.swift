//
//  PhonebookContactDraftTests.swift
//  ippi Centrex SoftphoneTests
//

import Testing
@testable import ippi_Centrex_Softphone

@MainActor
struct PhonebookContactDraftTests {
    @Test func newContactNeedsNameAndNumber() {
        var draft = PhonebookContactDraft()
        #expect(draft.isNew)
        #expect(draft.validate() == .missingName)
        draft.lastName = "Martin"
        #expect(draft.validate() == .missingNumber)
        draft.numbers[0].number = "06 12 34 56 78"
        #expect(draft.validate() == nil)
    }

    @Test func addRequestFormatsNumbersAndDefaultsLabels() {
        var draft = PhonebookContactDraft()
        draft.firstName = " Bob "
        draft.company = "Acme"
        draft.share = true
        draft.numbers = [
            .init(label: "", number: "06 12 34 56 78"),
            .init(label: "Poste", number: "101"),
            .init(label: "Vide", number: "  "),
        ]

        let request = draft.addRequest(defaultLabel: "Téléphone")

        #expect(request == AddPhonebookContactRequest(
            firstName: "Bob", lastName: "", company: "Acme",
            numbers: [
                PhonebookNumberPayload(name: "Téléphone", number: "33612345678"),
                PhonebookNumberPayload(name: "Poste", number: "101"),
            ],
            share: 1
        ))
    }

    @Test func newContactHasNoUpdateRequest() {
        #expect(PhonebookContactDraft().updateRequest(defaultLabel: "Téléphone") == nil)
    }

    @Test func myCardSendsOnlyIdAndExtraNumbers() {
        var draft = PhonebookContactDraft(editing: PhonebookFixtures.me)
        #expect(draft.numbers.map(\.number) == ["+33698765432"])
        draft.numbers.append(.init(label: "Maison", number: "01 23 45 67 89"))
        #expect(draft.validate() == nil)

        #expect(draft.updateRequest(defaultLabel: "Téléphone") == UpdatePhonebookContactRequest(
            id: 1,
            numbers: [
                PhonebookNumberPayload(name: "Mobile", number: "33698765432"),
                PhonebookNumberPayload(name: "Maison", number: "33123456789"),
            ],
            share: 1
        ))
    }

    /// First save of "Ma fiche" (no phonebookId yet) goes through add-phonebook-contact, like the
    /// webphone, but keeps the directory visibility: without `share` the API hides the user
    /// from colleagues (checked on the production API, 2026-10-08)
    @Test func myCardWithoutCardIsSavedWithAddAndStaysVisible() {
        var draft = PhonebookContactDraft(editing: PhonebookFixtures.meWithoutCard)
        #expect(draft.numbers.isEmpty)
        draft.numbers.append(.init(label: "Mobile", number: "06 12 34 56 78"))

        #expect(draft.updateRequest(defaultLabel: "Téléphone") == nil)
        #expect(draft.addRequest(defaultLabel: "Téléphone") == AddPhonebookContactRequest(
            numbers: [PhonebookNumberPayload(name: "Mobile", number: "33612345678")],
            share: 1
        ))
    }

    @Test func myCardMayHaveNoExtraNumber() {
        var draft = PhonebookContactDraft(editing: PhonebookFixtures.me)
        draft.numbers.removeAll()
        #expect(draft.validate() == nil)
        #expect(draft.updateRequest(defaultLabel: "Téléphone")?.numbers == [])
    }

    @Test func sharedContactEditedByColleagueLeavesShareUntouched() {
        var draft = PhonebookContactDraft(editing: PhonebookFixtures.external(isOwner: false, isShared: true))
        draft.lastName = "Royer"
        let request = draft.updateRequest(defaultLabel: "Téléphone")
        #expect(request?.share == nil)
        #expect(request?.lastName == "Royer")
        #expect(request?.numbers == [PhonebookNumberPayload(name: "Bureau", number: "33123456789")])
    }

    @Test func ownerCanStopSharing() {
        var draft = PhonebookContactDraft(editing: PhonebookFixtures.external(isOwner: true, isShared: true))
        #expect(draft.share)
        draft.share = false
        #expect(draft.updateRequest(defaultLabel: "Téléphone")?.share == 0)
    }
}
