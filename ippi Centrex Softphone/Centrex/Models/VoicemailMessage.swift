//
//  VoicemailMessage.swift
//  ippi Centrex Softphone
//

import Foundation

/// A voicemail of the centrex mailbox (show-voicemail-messages). Kept in memory only.
struct VoicemailMessage: Identifiable, Equatable {
    let id: String
    /// Extension ("101"), number, or "anonymous"
    let callerNumber: String
    /// May be empty
    let callerName: String
    let date: Date
    /// Seconds
    let duration: Int
    /// Not listened yet; the server clears it when the audio is downloaded
    var isNew: Bool

    var formattedDuration: String {
        String(format: "%02d:%02d", duration / 60, duration % 60)
    }

    var canCallBack: Bool {
        !callerNumber.isEmpty && callerNumber.lowercased() != "anonymous"
    }
}
