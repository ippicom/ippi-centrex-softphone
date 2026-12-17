//
//  PhonebookFixtures.swift
//  ippi Centrex SoftphoneTests
//

@testable import ippi_Centrex_Softphone

/// Phonebook of "Alice Martin" (extension 101) at the entreprise centrex
@MainActor
enum PhonebookFixtures {
    static let me = PhonebookContact(
        id: "pb-1", phonebookId: 1, kind: .ipbxUser,
        firstName: "Alice", lastName: "Martin", company: "",
        numbers: [
            .init(serverId: nil, label: "Poste", number: "101"),
            .init(serverId: 9, label: "Mobile", number: "33698765432"),
        ],
        isMe: true, isOwner: false, isShared: true
    )

    /// "Ma fiche" before any extra number: no phonebookId, only the userId (production API, 2026-10-08)
    static let meWithoutCard = PhonebookContact(
        id: "user-11", phonebookId: nil, kind: .ipbxUser,
        firstName: "Alice", lastName: "Martin", company: "",
        numbers: [.init(serverId: nil, label: "Extension", number: "104")],
        isMe: true, isOwner: false, isShared: true
    )

    /// Colleague without a personal card: extension only, labelled "Extension" by the API
    static let colleagueWithoutCard = PhonebookContact(
        id: "user-12", phonebookId: nil, kind: .ipbxUser,
        firstName: "Bob", lastName: "Bernard", company: "",
        numbers: [.init(serverId: nil, label: "Extension", number: "105")],
        isMe: false, isOwner: false, isShared: true
    )

    static let colleague = PhonebookContact(
        id: "pb-2", phonebookId: 2, kind: .ipbxUser,
        firstName: "Bruno", lastName: "Petit", company: "",
        numbers: [.init(serverId: 20, label: "Poste", number: "102")],
        isMe: false, isOwner: false, isShared: false
    )

    static let customer = PhonebookContact(
        id: "pb-3", phonebookId: 3, kind: .externalContact,
        firstName: "Chloé", lastName: "Durand", company: "Acme",
        numbers: [.init(serverId: 30, label: "Mobile", number: "33612345678")],
        isMe: false, isOwner: true, isShared: false
    )

    static var all: [PhonebookContact] { [customer, me, colleague] }

    static func external(isOwner: Bool, isShared: Bool, phonebookId: Int? = 4) -> PhonebookContact {
        PhonebookContact(
            id: "pb-x", phonebookId: phonebookId, kind: .externalContact,
            firstName: "Denis", lastName: "Roy", company: "",
            numbers: [.init(serverId: 40, label: "Bureau", number: "33123456789")],
            isMe: false, isOwner: isOwner, isShared: isShared
        )
    }
}
