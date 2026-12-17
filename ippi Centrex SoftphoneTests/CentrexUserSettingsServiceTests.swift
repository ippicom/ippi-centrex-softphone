//
//  CentrexUserSettingsServiceTests.swift
//  ippi Centrex SoftphoneTests
//

import Foundation
import Testing
@testable import ippi_Centrex_Softphone

@MainActor
struct CentrexUserSettingsServiceTests {
    private func service(showUser json: String) -> CentrexUserSettingsService {
        let transport = FakeTransport()
        transport.reply("create-token", FakeTransport.tokenOK)
        transport.reply("show-user", json)
        return CentrexUserSettingsService(client: .testClient(transport: transport))
    }

    @Test func readsProfileObjectAndIgnoresCRMSecret() async throws {
        let json = #"{"code":"OK","data":{"email":"agent@societe.fr","language":"en","noAnswerDestination":"+33612345678","dnd":"false","crmConnector":{"platform":"hubspot","credentials":{"accessToken":"secret"}}}}"#
        let settings = try await service(showUser: json).fetchSettings()
        #expect(settings == CentrexUserSettings(email: "agent@societe.fr", language: .english, forwarding: .number("+33612345678")))
    }

    @Test func readsProfileWrappedInArray() async throws {
        let json = #"{"code":"OK","data":[{"email":"","language":"fr","noAnswerDestination":"voicemail"}]}"#
        let settings = try await service(showUser: json).fetchSettings()
        #expect(settings == CentrexUserSettings(email: "", language: .french, forwarding: .voicemail))
    }

    @Test func missingFieldsGetDefaults() async throws {
        let json = #"{"code":"OK","data":{"language":"default","noAnswerDestination":null}}"#
        let settings = try await service(showUser: json).fetchSettings()
        #expect(settings == CentrexUserSettings(email: "", language: .other("default"), forwarding: .none))
    }

    @Test func forwardingValues() {
        #expect(CentrexForwarding(apiValue: nil) == .none)
        #expect(CentrexForwarding(apiValue: "") == .none)
        #expect(CentrexForwarding(apiValue: "none") == .none)
        #expect(CentrexForwarding(apiValue: "voicemail") == .voicemail)
        #expect(CentrexForwarding(apiValue: "+33612345678") == .number("+33612345678"))
        #expect(CentrexForwarding.number("+33612345678").apiValue == "+33612345678")
        #expect(CentrexForwarding.none.apiValue == "none")
    }

    @Test func languageValues() {
        #expect(CentrexLanguage(apiValue: "fr") == .french)
        #expect(CentrexLanguage(apiValue: "ES") == .spanish)
        #expect(CentrexLanguage(apiValue: nil) == .other(""))
        #expect(CentrexLanguage.english.apiValue == "en")
        #expect(CentrexLanguage.selectable == [.french, .english, .spanish])
    }

    @Test func updatesSendOnlyTheChangedField() async throws {
        let transport = FakeTransport()
        transport.reply("create-token", FakeTransport.tokenOK)
        for _ in 0..<3 { transport.reply("update-user", #"{"code":"OK"}"#) }
        let service = CentrexUserSettingsService(client: .testClient(transport: transport))

        try await service.updateLanguage(.spanish)
        try await service.updateForwarding(.voicemail)
        try await service.updateEmail("agent@societe.fr")

        let bodies = transport.requests(to: "update-user").map { NSDictionary(dictionary: FakeTransport.json(of: $0)) }
        #expect(bodies == [
            ["language": "es"],
            ["noAnswerDestination": "voicemail"],
            ["email": "agent@societe.fr"],
        ])
    }

    @Test func emailValidation() {
        #expect(!CentrexUserSettings.isValidEmail(""))
        #expect(!CentrexUserSettings.isValidEmail("   "))
        #expect(CentrexUserSettings.isValidEmail("agent@societe.fr"))
        #expect(!CentrexUserSettings.isValidEmail("agent@societe"))
        #expect(!CentrexUserSettings.isValidEmail("agent societe@x.fr"))
    }

    @Test func readsTheCentrexTimeZone() async throws {
        let json = #"{"code":"OK","data":[{"email":"","language":"fr","noAnswerDestination":"voicemail","timezone":"Europe/Paris","extension":"104"}]}"#
        let settings = try await service(showUser: json).fetchSettings()
        #expect(settings.timeZoneIdentifier == "Europe/Paris")
        #expect(settings.extensionNumber == "104")
    }
}
