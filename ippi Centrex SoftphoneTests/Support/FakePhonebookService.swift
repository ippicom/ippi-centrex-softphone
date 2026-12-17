//
//  FakePhonebookService.swift
//  ippi Centrex SoftphoneTests
//

@testable import ippi_Centrex_Softphone

@MainActor
final class FakePhonebookService: PhonebookServicing {
    var contacts: [PhonebookContact] = PhonebookFixtures.all
    var fetchError: CentrexAPIError?
    private(set) var fetchCount = 0
    private(set) var added: [AddPhonebookContactRequest] = []
    private(set) var updated: [UpdatePhonebookContactRequest] = []
    private(set) var deleted: [Int] = []

    func fetchContacts() async throws -> [PhonebookContact] {
        fetchCount += 1
        if let fetchError { throw fetchError }
        return contacts
    }

    func addContact(_ request: AddPhonebookContactRequest) async throws {
        added.append(request)
    }

    func updateContact(_ request: UpdatePhonebookContactRequest) async throws {
        updated.append(request)
    }

    func deleteContact(phonebookId: Int) async throws {
        deleted.append(phonebookId)
    }
}
