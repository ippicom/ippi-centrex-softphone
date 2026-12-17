//
//  CentrexSession.swift
//  ippi Centrex Softphone
//

import Foundation

/// What the centrex API services need to know about the signed-in user:
/// their extension (direction of internal calls) and the centrex time zone (dates)
final class CentrexSession {
    /// show-user `extension` (e.g. "104")
    var extensionNumber: String?
    var timeZone: TimeZone = CentrexDateParser.defaultTimeZone

    /// Logout
    func reset() {
        extensionNumber = nil
        timeZone = CentrexDateParser.defaultTimeZone
    }
}
