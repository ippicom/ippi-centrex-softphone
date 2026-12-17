//
//  PhonebookContactDraft.swift
//  ippi Centrex Softphone
//

import Foundation

/// Editable copy of a phonebook contact (add / edit form) and the API requests it produces
struct PhonebookContactDraft: Equatable {
    struct NumberField: Identifiable, Equatable {
        let id: UUID
        var label: String
        var number: String

        init(label: String = "", number: String = "") {
            self.id = UUID()
            self.label = label
            self.number = number
        }
    }

    enum ValidationError: Equatable {
        case missingName
        case missingNumber
    }

    /// nil for a new contact
    let phonebookId: Int?
    let isMe: Bool
    let canChangeShare: Bool
    var firstName = ""
    var lastName = ""
    var company = ""
    var numbers: [NumberField] = [NumberField()]
    var share = false

    /// New personal contact
    init() {
        phonebookId = nil
        isMe = false
        canChangeShare = true
    }

    init(editing contact: PhonebookContact) {
        phonebookId = contact.phonebookId
        isMe = contact.isMe
        canChangeShare = contact.canChangeShare
        firstName = contact.firstName
        lastName = contact.lastName
        company = contact.company
        share = contact.isShared
        let fields = contact.editableNumbers.map {
            NumberField(label: $0.label, number: CentrexNumberFormat.restoringPlus($0.number))
        }
        numbers = fields.isEmpty && !contact.isMe ? [NumberField()] : fields
    }

    var isNew: Bool { phonebookId == nil }

    /// Webphone rules: a first or last name and at least one number,
    /// except on "Ma fiche" where only extra numbers are edited (possibly none)
    func validate() -> ValidationError? {
        guard !isMe else { return nil }
        if firstName.trimmed.isEmpty && lastName.trimmed.isEmpty { return .missingName }
        if filledNumbers.isEmpty { return .missingNumber }
        return nil
    }

    /// New contact, or first save of "Ma fiche" (no phonebookId yet): numbers and share only.
    func addRequest(defaultLabel: String) -> AddPhonebookContactRequest {
        let numbers = payloadNumbers(defaultLabel: defaultLabel)
        if isMe {
            return AddPhonebookContactRequest(numbers: numbers, share: share ? 1 : 0)
        }
        return AddPhonebookContactRequest(
            firstName: firstName.trimmed,
            lastName: lastName.trimmed,
            company: company.trimmed,
            numbers: numbers,
            share: share ? 1 : 0
        )
    }

    /// nil when the contact has no phonebookId yet (new contact, or "Ma fiche" before its first save).
    /// "Ma fiche" sends its id, extra numbers (never the extension) and its current `share`:
    /// on "Ma fiche" share is the directory visibility, and the API hides the user without it.
    /// For other contacts `share` is sent only by the owner.
    func updateRequest(defaultLabel: String) -> UpdatePhonebookContactRequest? {
        guard let phonebookId else { return nil }
        let numbers = payloadNumbers(defaultLabel: defaultLabel)
        if isMe {
            return UpdatePhonebookContactRequest(id: phonebookId, numbers: numbers, share: share ? 1 : 0)
        }
        return UpdatePhonebookContactRequest(
            id: phonebookId,
            firstName: firstName.trimmed,
            lastName: lastName.trimmed,
            company: company.trimmed,
            numbers: numbers,
            share: canChangeShare ? (share ? 1 : 0) : nil
        )
    }

    private var filledNumbers: [NumberField] {
        numbers.filter { !$0.number.trimmed.isEmpty }
    }

    private func payloadNumbers(defaultLabel: String) -> [PhonebookNumberPayload] {
        filledNumbers.map { field in
            let label = field.label.trimmed
            return PhonebookNumberPayload(
                name: label.isEmpty ? defaultLabel : label,
                number: CentrexNumberFormat.phonebookFormat(field.number)
            )
        }
    }
}

private extension String {
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
}
