//
//  FakeUserSettingsService.swift
//  ippi Centrex SoftphoneTests
//

@testable import ippi_Centrex_Softphone

@MainActor
final class FakeUserSettingsService: UserSettingsServicing {
    var settings = CentrexUserSettings(email: "agent@societe.fr", language: .french, forwarding: .none)
    var fetchError: CentrexAPIError?
    var updateError: CentrexAPIError?
    private(set) var sentLanguages: [CentrexLanguage] = []
    private(set) var sentForwardings: [CentrexForwarding] = []
    private(set) var sentEmails: [String] = []

    func fetchSettings() async throws -> CentrexUserSettings {
        if let fetchError { throw fetchError }
        return settings
    }

    func updateLanguage(_ language: CentrexLanguage) async throws {
        if let updateError { throw updateError }
        sentLanguages.append(language)
    }

    func updateForwarding(_ forwarding: CentrexForwarding) async throws {
        if let updateError { throw updateError }
        sentForwardings.append(forwarding)
    }

    func updateEmail(_ email: String) async throws {
        if let updateError { throw updateError }
        sentEmails.append(email)
    }
}
