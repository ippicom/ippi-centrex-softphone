//
//  UserSettingsService.swift
//  ippi Centrex Softphone
//

import Foundation

protocol UserSettingsServicing {
    func fetchSettings() async throws -> CentrexUserSettings
    func updateLanguage(_ language: CentrexLanguage) async throws
    func updateForwarding(_ forwarding: CentrexForwarding) async throws
    func updateEmail(_ email: String) async throws
}

/// show-user / update-user. update-user is a partial update: one field per call.
final class CentrexUserSettingsService: UserSettingsServicing {
    private let client: CentrexAPIClient

    init(client: CentrexAPIClient) {
        self.client = client
    }

    func fetchSettings() async throws -> CentrexUserSettings {
        let profile = try await client.post("show-user", decoding: OneOrFirst<UserProfileDTO>.self).value
        return CentrexUserSettings(
            email: profile.email ?? "",
            language: CentrexLanguage(apiValue: profile.language),
            forwarding: CentrexForwarding(apiValue: profile.noAnswerDestination),
            timeZoneIdentifier: profile.timezone,
            extensionNumber: profile.extensionNumber
        )
    }

    func updateLanguage(_ language: CentrexLanguage) async throws {
        try await client.post("update-user", body: UpdateUserRequest(language: language.apiValue))
    }

    func updateForwarding(_ forwarding: CentrexForwarding) async throws {
        try await client.post("update-user", body: UpdateUserRequest(noAnswerDestination: forwarding.apiValue))
    }

    func updateEmail(_ email: String) async throws {
        try await client.post("update-user", body: UpdateUserRequest(email: email))
    }
}

/// Fields of show-user the app reads. `crmConnector` (it holds a CRM secret) is deliberately not decoded.
struct UserProfileDTO: Decodable {
    let email: String?
    let language: String?
    let noAnswerDestination: String?
    let timezone: String?
    let extensionNumber: String?

    private enum CodingKeys: String, CodingKey {
        case email, language, noAnswerDestination, timezone
        case extensionNumber = "extension"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        email = container.decodeFlexibleString(forKey: .email)
        language = container.decodeFlexibleString(forKey: .language)
        noAnswerDestination = container.decodeFlexibleString(forKey: .noAnswerDestination)
        timezone = container.decodeFlexibleString(forKey: .timezone)
        extensionNumber = container.decodeFlexibleString(forKey: .extensionNumber)
    }
}

/// Partial update: nil fields are not sent
struct UpdateUserRequest: Encodable, Equatable {
    var email: String?
    var language: String?
    var noAnswerDestination: String?

    init(email: String? = nil, language: String? = nil, noAnswerDestination: String? = nil) {
        self.email = email
        self.language = language
        self.noAnswerDestination = noAnswerDestination
    }
}
