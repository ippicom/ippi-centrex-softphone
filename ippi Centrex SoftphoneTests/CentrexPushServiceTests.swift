//
//  CentrexPushServiceTests.swift
//  ippi Centrex SoftphoneTests
//

import Foundation
import Testing
@testable import ippi_Centrex_Softphone

@MainActor
struct CentrexPushServiceTests {
    private func service(_ transport: FakeTransport) -> CentrexAPIPushService {
        transport.reply("create-token", FakeTransport.tokenOK)
        return CentrexAPIPushService(client: .testClient(transport: transport))
    }

    @Test func pushIsAvailable() {
        #expect(service(FakeTransport()).isAvailable)
    }

    @Test func enableSendsBothTokensWithTheSessionToken() async throws {
        let transport = FakeTransport()
        transport.reply("enable-apn", #"{"code":"OK","data":"OK"}"#)
        try await service(transport).enablePush(voipToken: "voip-hex", standardToken: "apns-hex")

        let request = try #require(transport.requests(to: "enable-apn").first)
        #expect(request.httpMethod == "POST")
        #expect(request.value(forHTTPHeaderField: CentrexAPIClient.tokenHeader) == "T1")
        let body = FakeTransport.json(of: request)
        #expect(body["voipToken"] as? String == "voip-hex")
        #expect(body["standardToken"] as? String == "apns-hex")
    }

    /// The API refuses an empty token (IPBX_USER_DEVICE_TOKEN_MISSING): not worth a request
    @Test func enableRefusesAnEmptyTokenWithoutCallingTheAPI() async {
        let transport = FakeTransport()
        await #expect(throws: CentrexPushError.missingToken) {
            try await service(transport).enablePush(voipToken: "voip-hex", standardToken: "")
        }
        #expect(transport.requests(to: "enable-apn").isEmpty)
    }

    @Test func enableReportsTheServerCode() async {
        let transport = FakeTransport()
        transport.reply("enable-apn", #"{"code":"IPBX_USER_TERMINAL_NOT_FOUND"}"#)
        await #expect(throws: CentrexAPIError.server(code: "IPBX_USER_TERMINAL_NOT_FOUND")) {
            try await service(transport).enablePush(voipToken: "voip-hex", standardToken: "apns-hex")
        }
    }

    @Test func disableSendsNoToken() async throws {
        let transport = FakeTransport()
        transport.reply("disable-apn", #"{"code":"OK","data":"OK"}"#)
        try await service(transport).disablePush()

        let request = try #require(transport.requests(to: "disable-apn").first)
        #expect(request.value(forHTTPHeaderField: CentrexAPIClient.tokenHeader) == "T1")
        #expect(FakeTransport.json(of: request).isEmpty)
    }
}
