//
//  TransferCandidates.swift
//  ippi Centrex Softphone
//

import Foundation

/// A number the transfer sheet offers: one row per number of a contact
struct TransferCandidate: Identifiable, Equatable {
    let id: String
    let name: String
    let label: String
    let displayNumber: String
    /// What CallService transfers to or calls first
    let destination: String
}

/// Destinations of the transfer sheet: the centrex phonebook ("Entreprise", without the user's
/// own card) and the iPhone contacts, dialed like everywhere else in the app
enum TransferCandidates {
    static func company(_ contacts: [PhonebookContact]) -> [TransferCandidate] {
        contacts.filter { !$0.isMe }.flatMap { contact in
            contact.numbers.map { number in
                TransferCandidate(
                    id: "company:\(contact.id):\(number.id)",
                    name: contact.displayName,
                    label: number.label,
                    displayNumber: CentrexNumberFormat.displayPhonebookNumber(number.number),
                    destination: CentrexNumberFormat.phonebookDialDestination(for: number.number)
                )
            }
        }
    }

    static func iPhone(_ contacts: [Contact]) -> [TransferCandidate] {
        contacts.flatMap { contact in
            contact.phoneNumbers.map { number in
                TransferCandidate(
                    id: "iphone:\(contact.id):\(number.id)",
                    name: contact.fullName,
                    label: number.displayLabel,
                    displayNumber: PhoneNumberFormatter.format(number.value),
                    destination: CentrexNumberFormat.dialDestination(for: number.value)
                )
            }
        }
    }
}
