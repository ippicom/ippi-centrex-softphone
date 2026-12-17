//
//  TransferCandidatesTests.swift
//  ippi Centrex SoftphoneTests
//

import Testing
@testable import ippi_Centrex_Softphone

@MainActor
struct TransferCandidatesTests {
    @Test func companyListsEveryNumberButNotMyOwnCard() {
        let candidates = TransferCandidates.company(PhonebookFixtures.all)
        #expect(candidates.map(\.name) == ["Chloé Durand", "Bruno Petit"])
        #expect(candidates.map(\.destination) == ["+33612345678", "102"])
        #expect(candidates.map(\.label) == ["Mobile", "Poste"])
        #expect(candidates[1].displayNumber == "102")
    }

    @Test func iPhoneNumbersAreDialedInInternationalFormat() {
        let contact = Contact(
            id: "c-1", givenName: "Denis", familyName: "Roux",
            phoneNumbers: [PhoneNumber(label: "mobile", value: "06 12 34 56 78"), PhoneNumber(label: "travail", value: "101")],
            thumbnailImageData: nil
        )
        let candidates = TransferCandidates.iPhone([contact])
        #expect(candidates.map(\.destination) == ["+33612345678", "101"])
        #expect(candidates.allSatisfy { $0.name == "Denis Roux" })
        #expect(Set(candidates.map(\.id)).count == 2)
    }
}
