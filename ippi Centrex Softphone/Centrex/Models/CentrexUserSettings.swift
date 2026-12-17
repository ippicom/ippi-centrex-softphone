//
//  CentrexUserSettings.swift
//  ippi Centrex Softphone
//

import Foundation

/// Announcement language of the centrex user (voicemail, prompts)
enum CentrexLanguage: Hashable {
    case french
    case english
    case spanish
    /// Any other value the API returns ("default"…): shown as "Default", never written back
    case other(String)

    static let selectable: [CentrexLanguage] = [.french, .english, .spanish]

    init(apiValue: String?) {
        switch apiValue?.lowercased() {
        case "fr": self = .french
        case "en": self = .english
        case "es": self = .spanish
        default: self = .other(apiValue ?? "")
        }
    }

    var apiValue: String {
        switch self {
        case .french: return "fr"
        case .english: return "en"
        case .spanish: return "es"
        case .other(let value): return value
        }
    }

    /// Native language name (not translated); nil for `.other`
    var displayName: String? {
        switch self {
        case .french: return "Français"
        case .english: return "English"
        case .spanish: return "Español"
        case .other: return nil
        }
    }
}

/// "Forward if no answer" destination (`noAnswerDestination`, same setting as the webphone)
enum CentrexForwarding: Equatable {
    case none
    case voicemail
    /// E.164 with "+"
    case number(String)

    init(apiValue: String?) {
        let value = apiValue?.trimmingCharacters(in: .whitespaces) ?? ""
        switch value {
        case "", "none": self = .none
        case "voicemail": self = .voicemail
        default: self = .number(value)
        }
    }

    var apiValue: String {
        switch self {
        case .none: return "none"
        case .voicemail: return "voicemail"
        case .number(let number): return number
        }
    }
}

/// Centrex settings stored on the server, shared with the webphone
struct CentrexUserSettings: Equatable {
    /// Address that receives voicemail notifications; may be empty
    var email: String
    var language: CentrexLanguage
    var forwarding: CentrexForwarding
    /// Time zone of the centrex user (show-user `timezone`, e.g. "Europe/Paris"); read-only
    var timeZoneIdentifier: String? = nil
    /// The user's extension (show-user `extension`, e.g. "104"); read-only
    var extensionNumber: String? = nil

    /// A simple x@y.z; an empty address is refused (voicemails must go somewhere)
    static func isValidEmail(_ email: String) -> Bool {
        let trimmed = email.trimmingCharacters(in: .whitespaces)
        return trimmed.range(of: #"^[^@\s]+@[^@\s]+\.[^@\s]+$"#, options: .regularExpression) != nil
    }
}
