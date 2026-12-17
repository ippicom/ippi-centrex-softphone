//
//  CentrexNumberFormat.swift
//  ippi Centrex Softphone
//

import Foundation

/// Number formats for the centrex: what is dialed from the dialer, history and contacts.
enum CentrexNumberFormat {
    /// Longest digits-only number dialed as typed: internal extensions ("101"),
    /// emergency and service numbers ("15", "3949"). French national numbers have 10 digits.
    static let maxShortNumberLength = 6

    /// Digits only (no "+"), at most `maxShortNumberLength` digits
    static func isShortNumber(_ input: String) -> Bool {
        !input.isEmpty
            && input.count <= maxShortNumberLength
            && input.allSatisfy { ("0"..."9").contains($0) }
    }

    /// Destination handed to `CallService.dial` for what the user typed or tapped:
    /// - SIP URI ("alice@entreprise.bx.ippi.com") → as-is
    /// - service codes with * or # → as-is (normalize() would drop them)
    /// - short numbers ("101") → as-is
    /// - other phone numbers → E.164 ("06 12 34 56 78" → "+33612345678"), whatever the
    ///   separators (non-breaking spaces, "/", invisible direction marks from copied numbers)
    /// - usernames ("alice") → as-is; SIPManager appends the account domain
    static func dialDestination(for input: String) -> String {
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.contains("@") || trimmed.contains("*") || trimmed.contains("#") {
            return trimmed
        }
        // Usernames contain letters; anything else is a number with separators
        if trimmed.contains(where: \.isLetter) {
            return trimmed
        }
        let compact = trimmed.filter { $0 == "+" || ("0"..."9").contains($0) }
        if isShortNumber(compact) {
            return compact
        }
        if SIPAddressHelper.isPhoneNumber(compact) {
            return PhoneNumberFormatter.normalize(compact)
        }
        return trimmed
    }

    // MARK: - Phonebook and forwarding (ipbx-user API)

    /// Phonebook numbers are stored as E.164 without "+" ("33612345678"): put the "+" back
    /// so they parse. Short numbers and national numbers ("06…") are left as they are.
    static func restoringPlus(_ stored: String) -> String {
        let isDigitsOnly = !stored.isEmpty && stored.allSatisfy { ("0"..."9").contains($0) }
        guard isDigitsOnly, stored.count > maxShortNumberLength, !stored.hasPrefix("0") else {
            return stored
        }
        return "+" + stored
    }

    /// What to dial for a number read from the phonebook
    static func phonebookDialDestination(for stored: String) -> String {
        dialDestination(for: restoringPlus(stored))
    }

    /// Phonebook number as shown to the user ("+33 6 12 34 56 78", "101")
    static func displayPhonebookNumber(_ stored: String) -> String {
        isShortNumber(stored) ? stored : PhoneNumberFormatter.format(restoringPlus(stored))
    }

    /// Key that makes "+33612345678", "0612345678" and the stored "33612345678" equal,
    /// to find the phonebook contact of a caller
    static func matchKey(for number: String) -> String {
        let compact = digitsAndPlus(number)
        guard !compact.isEmpty else { return number }
        if isShortNumber(compact) {
            return compact
        }
        return PhoneNumberFormatter.normalize(restoringPlus(compact))
    }

    /// Number as the phonebook API stores it: E.164 without "+" ("33612345678"),
    /// short numbers as-is, anything unrecognized as typed (like the webphone)
    static func phonebookFormat(_ input: String) -> String {
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        let compact = internationalPrefixAsPlus(digitsAndPlus(trimmed))
        if isShortNumber(compact) {
            return compact
        }
        guard !compact.isEmpty, PhoneNumberFormatter.isValid(compact) else {
            return trimmed
        }
        let e164 = PhoneNumberFormatter.normalize(compact)
        return e164.hasPrefix("+") ? String(e164.dropFirst()) : e164
    }

    /// Forwarding destination as the API expects it: E.164 with "+" ("+33612345678").
    /// nil for short numbers and anything that is not a valid phone number.
    static func forwardingFormat(_ input: String) -> String? {
        let compact = internationalPrefixAsPlus(digitsAndPlus(input))
        guard !compact.isEmpty,
              !isShortNumber(compact),
              PhoneNumberFormatter.isValid(compact) else {
            return nil
        }
        let e164 = PhoneNumberFormatter.normalize(compact)
        return e164.hasPrefix("+") ? e164 : "+" + e164
    }

    private static func digitsAndPlus(_ input: String) -> String {
        input.filter { $0 == "+" || ("0"..."9").contains($0) }
    }

    /// "0033…" → "+33…"
    private static func internationalPrefixAsPlus(_ compact: String) -> String {
        compact.hasPrefix("00") ? "+" + compact.dropFirst(2) : compact
    }
}
