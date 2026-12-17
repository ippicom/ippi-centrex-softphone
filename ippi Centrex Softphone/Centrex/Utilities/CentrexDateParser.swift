//
//  CentrexDateParser.swift
//  ippi Centrex Softphone
//

import Foundation

/// Dates of the ipbx-user API: "yyyy-MM-dd HH:mm:ss", in the local time of the user's
/// centrex time zone (show-user `timezone`), with no offset in the string
struct CentrexDateParser {
    /// Used until show-user has been read (the time zone of every account seen so far)
    static let defaultTimeZone = TimeZone(identifier: "Europe/Paris")!

    private let formatter: DateFormatter

    init(timeZone: TimeZone) {
        formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.timeZone = timeZone
        formatter.dateFormat = "yyyy-MM-dd HH:mm:ss"
    }

    func date(from string: String) -> Date? {
        formatter.date(from: string.trimmingCharacters(in: .whitespaces))
    }
}
