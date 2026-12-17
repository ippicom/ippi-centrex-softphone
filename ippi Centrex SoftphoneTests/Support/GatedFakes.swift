//
//  GatedFakes.swift
//  ippi Centrex SoftphoneTests
//

import Foundation
@testable import ippi_Centrex_Softphone

/// Phonebook service whose fetches wait until the test releases them, to replay races
@MainActor
final class GatedPhonebookService: PhonebookServicing {
    private var pending: [CheckedContinuation<[PhonebookContact], Error>] = []
    var pendingCount: Int { pending.count }

    func fetchContacts() async throws -> [PhonebookContact] {
        try await withCheckedThrowingContinuation { pending.append($0) }
    }

    func release(_ index: Int = 0, with contacts: [PhonebookContact]) {
        pending.remove(at: index).resume(returning: contacts)
    }

    func addContact(_ request: AddPhonebookContactRequest) async throws {}
    func updateContact(_ request: UpdatePhonebookContactRequest) async throws {}
    func deleteContact(phonebookId: Int) async throws {}
}

/// Transport whose answers the test releases one by one, in request order
@MainActor
final class GatedTransport {
    private(set) var requests: [URLRequest] = []
    private var pending: [CheckedContinuation<(Data, URLResponse), Error>] = []
    var pendingCount: Int { pending.count }

    func handle(_ request: URLRequest) async throws -> (Data, URLResponse) {
        requests.append(request)
        return try await withCheckedThrowingContinuation { pending.append($0) }
    }

    func release(_ json: String) {
        let request = requests[requests.count - pending.count]
        let response = HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!
        pending.removeFirst().resume(returning: (Data(json.utf8), response))
    }
}

/// Lets queued tasks run until the condition holds (bounded)
@MainActor
func waitUntil(_ condition: () -> Bool) async {
    for _ in 0..<1000 where !condition() {
        await Task.yield()
    }
}
