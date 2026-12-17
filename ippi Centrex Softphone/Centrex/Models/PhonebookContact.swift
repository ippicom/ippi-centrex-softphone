//
//  PhonebookContact.swift
//  ippi Centrex Softphone
//

import Foundation

/// A centrex phonebook entry (show-phonebook). Codable for the on-disk cache.
struct PhonebookContact: Identifiable, Equatable, Codable {
    enum Kind: String, Codable {
        case ipbxUser = "ipbx_user"
        case companyContact = "company_contact"
        case externalContact = "external_contact"
        case unknown
    }

    /// Tag shown under the name
    enum Badge: Equatable {
        case `extension`
        case company
        case personal
        case shared

        var title: String {
            switch self {
            case .extension: return String(localized: "phonebook.kind.extension")
            case .company: return String(localized: "phonebook.kind.company")
            case .personal: return String(localized: "phonebook.kind.personal")
            case .shared: return String(localized: "phonebook.kind.shared")
            }
        }
    }

    struct Number: Identifiable, Equatable, Codable {
        /// Server id; nil for the user's own extension (read-only)
        var serverId: Int?
        var label: String
        /// As stored by the API: E.164 without "+" ("33612345678") or a short number ("101")
        var number: String

        var id: String { "\(serverId.map(String.init) ?? "-"):\(number)" }
    }

    let id: String
    /// Id sent back on update and delete; nil when the API gave none
    let phonebookId: Int?
    let kind: Kind
    let firstName: String
    let lastName: String
    let company: String
    let numbers: [Number]
    let isMe: Bool
    let isOwner: Bool
    let isShared: Bool

    var displayName: String {
        let name = "\(firstName) \(lastName)".trimmingCharacters(in: .whitespaces)
        if !name.isEmpty { return name }
        if !company.isEmpty { return company }
        return numbers.first?.number ?? ""
    }

    var initials: String {
        let first = firstName.trimmingCharacters(in: .whitespaces).first.map { String($0).uppercased() } ?? ""
        let last = lastName.trimmingCharacters(in: .whitespaces).first.map { String($0).uppercased() } ?? ""
        let initials = first + last
        if !initials.isEmpty { return initials }
        return displayName.first.map { String($0).uppercased() } ?? "?"
    }

    var badge: Badge? {
        guard !isMe else { return nil }
        switch kind {
        case .ipbxUser: return .extension
        case .companyContact: return .company
        case .externalContact: return isShared ? .shared : .personal
        case .unknown: return nil
        }
    }

    /// The user's own extension ("Ma fiche"), or an internal user's extension
    var extensionNumber: String? {
        if isMe { return numbers.first { $0.serverId == nil }?.number }
        return kind == .ipbxUser ? numbers.first?.number : nil
    }

    /// Numbers the user may edit: all of them, except the extension on "Ma fiche"
    var editableNumbers: [Number] {
        isMe ? numbers.filter { $0.serverId != nil } : numbers
    }

    /// Webphone rules: "Ma fiche" (extra numbers only, even before it has a phonebookId),
    /// and external contacts the user owns or that are shared
    var canEdit: Bool {
        if isMe { return true }
        guard phonebookId != nil else { return false }
        return kind == .externalContact && (isOwner || isShared)
    }

    /// Only the owner deletes an external contact
    var canDelete: Bool {
        phonebookId != nil && !isMe && kind == .externalContact && isOwner
    }

    /// Only the owner decides whether a contact is shared with the company
    var canChangeShare: Bool {
        !isMe && kind == .externalContact && isOwner
    }

    /// Label shown next to a number: extensions get the app's own word (the API says "Extension")
    func label(for number: Number) -> String {
        if kind == .ipbxUser && number.serverId == nil {
            return String(localized: "phonebook.kind.extension")
        }
        return number.label.isEmpty ? String(localized: "phonebook.number.defaultLabel") : number.label
    }

    /// Name, company or number digits contain the query ("0612…" also matches "33612…")
    func matches(_ query: String) -> Bool {
        let trimmed = query.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return true }
        if displayName.localizedStandardContains(trimmed) || company.localizedStandardContains(trimmed) {
            return true
        }
        let digits = trimmed.filter { ("0"..."9").contains($0) }
        guard !digits.isEmpty else { return false }
        let international = digits.hasPrefix("0") && !digits.hasPrefix("00") ? "33" + digits.dropFirst() : digits
        return numbers.contains { $0.number.contains(digits) || $0.number.contains(international) }
    }
}
