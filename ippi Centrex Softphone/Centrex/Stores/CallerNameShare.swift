//
//  CallerNameShare.swift
//  ippi Centrex Softphone
//

import Foundation

/// Phonebook names shared with the notification extension, which cannot read the app's files:
/// the missed-call notification shows "Alice Martin" rather than "101".
/// Keys must be computed exactly like `NotificationService.callerNameKey` in the extension.
enum CallerNameShare {
    static let defaultsKey = "phonebookCallerNames"

    /// Short numbers as-is; longer ones by their last 9 digits, so "+33612345678",
    /// "0612345678" and "33612345678" meet without a phone-number library
    static func key(for number: String) -> String {
        let digits = number.filter { ("0"..."9").contains($0) }
        guard digits.count > CentrexNumberFormat.maxShortNumberLength else { return digits }
        return String(digits.suffix(9))
    }

    static func names(of contacts: [PhonebookContact]) -> [String: String] {
        var names: [String: String] = [:]
        for contact in contacts where !contact.isMe {
            for number in contact.numbers {
                let key = key(for: number.number)
                if !key.isEmpty { names[key] = contact.displayName }
            }
        }
        return names
    }
}
