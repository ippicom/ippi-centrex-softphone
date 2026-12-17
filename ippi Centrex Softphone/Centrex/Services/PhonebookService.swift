//
//  PhonebookService.swift
//  ippi Centrex Softphone
//

import Foundation

protocol PhonebookServicing {
    func fetchContacts() async throws -> [PhonebookContact]
    func addContact(_ request: AddPhonebookContactRequest) async throws
    func updateContact(_ request: UpdatePhonebookContactRequest) async throws
    func deleteContact(phonebookId: Int) async throws
}

/// show-phonebook, add-, update- and delete-phonebook-contact
final class CentrexPhonebookService: PhonebookServicing {
    private let client: CentrexAPIClient

    init(client: CentrexAPIClient) {
        self.client = client
    }

    func fetchContacts() async throws -> [PhonebookContact] {
        let payload = try await client.post("show-phonebook", decoding: PhonebookPayload.self)
        return payload.phonebook.enumerated().map { index, entry in entry.contact(fallbackIndex: index) }
    }

    func addContact(_ request: AddPhonebookContactRequest) async throws {
        try await client.post("add-phonebook-contact", body: request)
    }

    func updateContact(_ request: UpdatePhonebookContactRequest) async throws {
        try await client.post("update-phonebook-contact", body: request)
    }

    func deleteContact(phonebookId: Int) async throws {
        try await client.post("delete-phonebook-contact", body: DeletePhonebookContactRequest(id: phonebookId))
    }
}

// MARK: - Requests

/// A number as sent on add and update. Number ids are never sent: like the webphone,
/// the editable list is sent whole and replaces the previous one.
struct PhonebookNumberPayload: Encodable, Equatable {
    let name: String
    let number: String
}

/// New contact, or first save of "Ma fiche" (numbers and share only); nil fields are not sent
struct AddPhonebookContactRequest: Encodable, Equatable {
    var firstName: String?
    var lastName: String?
    var company: String?
    let numbers: [PhonebookNumberPayload]
    /// 1 = shared with the company; on "Ma fiche", 1 = visible in the company directory
    let share: Int

    init(firstName: String? = nil, lastName: String? = nil, company: String? = nil, numbers: [PhonebookNumberPayload], share: Int) {
        self.firstName = firstName
        self.lastName = lastName
        self.company = company
        self.numbers = numbers
        self.share = share
    }
}

/// Partial update: nil fields are not sent ("Ma fiche" sends only id and numbers)
struct UpdatePhonebookContactRequest: Encodable, Equatable {
    let id: Int
    var firstName: String?
    var lastName: String?
    var company: String?
    let numbers: [PhonebookNumberPayload]
    var share: Int?

    init(id: Int, firstName: String? = nil, lastName: String? = nil, company: String? = nil, numbers: [PhonebookNumberPayload], share: Int? = nil) {
        self.id = id
        self.firstName = firstName
        self.lastName = lastName
        self.company = company
        self.numbers = numbers
        self.share = share
    }
}

private struct DeletePhonebookContactRequest: Encodable {
    let id: Int
}

// MARK: - show-phonebook payload

struct PhonebookPayload: Decodable {
    let phonebook: [PhonebookContactDTO]
}

/// show-phonebook entry as the API sends it (ids as numbers or strings, booleans as 0/1 or "true")
struct PhonebookContactDTO: Decodable {
    let phonebookId: Int?
    let type: String?
    let firstName: String?
    let lastName: String?
    let company: String?
    let userId: Int?
    let numbers: [NumberDTO]
    let isMe: Bool
    let isOwner: Bool
    let share: Bool

    struct NumberDTO: Decodable {
        let id: Int?
        let name: String?
        let number: String?

        private enum CodingKeys: String, CodingKey {
            case id, name, number
        }

        init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            id = container.decodeFlexibleInt(forKey: .id)
            name = container.decodeFlexibleString(forKey: .name)
            number = container.decodeFlexibleString(forKey: .number)
        }
    }

    private enum CodingKeys: String, CodingKey {
        case phonebookId, userId, type, firstName, lastName, company, numbers, isMe, isOwner, share
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        phonebookId = container.decodeFlexibleInt(forKey: .phonebookId)
        userId = container.decodeFlexibleInt(forKey: .userId)
        type = container.decodeFlexibleString(forKey: .type)
        firstName = container.decodeFlexibleString(forKey: .firstName)
        lastName = container.decodeFlexibleString(forKey: .lastName)
        company = container.decodeFlexibleString(forKey: .company)
        numbers = (try? container.decodeIfPresent([NumberDTO].self, forKey: .numbers)) ?? []
        isMe = container.decodeFlexibleBool(forKey: .isMe) ?? false
        isOwner = container.decodeFlexibleBool(forKey: .isOwner) ?? false
        share = container.decodeFlexibleBool(forKey: .share) ?? false
    }

    /// Internal users without a personal card (and "Ma fiche" before its first extra number)
    /// have no phonebookId but a userId, like the webphone uses
    private func stableID(fallbackIndex: Int) -> String {
        if let phonebookId { return "pb-\(phonebookId)" }
        if let userId { return "user-\(userId)" }
        if isMe { return "me" }
        return "pb-index-\(fallbackIndex)"
    }

    func contact(fallbackIndex: Int) -> PhonebookContact {
        PhonebookContact(
            id: stableID(fallbackIndex: fallbackIndex),
            phonebookId: phonebookId,
            kind: PhonebookContact.Kind(rawValue: type ?? "") ?? .unknown,
            firstName: firstName?.trimmingCharacters(in: .whitespaces) ?? "",
            lastName: lastName?.trimmingCharacters(in: .whitespaces) ?? "",
            company: company?.trimmingCharacters(in: .whitespaces) ?? "",
            numbers: numbers.compactMap { entry in
                guard let number = entry.number?.trimmingCharacters(in: .whitespaces), !number.isEmpty else {
                    return nil
                }
                return PhonebookContact.Number(serverId: entry.id, label: entry.name ?? "", number: number)
            },
            isMe: isMe,
            isOwner: isOwner,
            isShared: share
        )
    }
}
