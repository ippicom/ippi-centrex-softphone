//
//  RTPEncryptionServiceTests.swift
//  ippi Centrex SoftphoneTests
//

import Foundation
import Testing
@testable import ippi_Centrex_Softphone

@MainActor
struct RTPEncryptionServiceTests {
    private func service(_ transport: FakeTransport) -> CentrexRTPEncryptionService {
        transport.reply("create-token", FakeTransport.tokenOK)
        return CentrexRTPEncryptionService(client: .testClient(transport: transport))
    }

    @Test(arguments: [
        (#"{"code":"OK","data":{"enabled":true}}"#, true),
        (#"{"code":"OK","data":{"enabled":false}}"#, false),
        (#"{"code":"OK","data":{"enabled":1}}"#, true),
        (#"{"code":"OK","data":{"enabled":"0"}}"#, false),
    ])
    func fetchReadsEnabled(answer: String, expected: Bool) async throws {
        let transport = FakeTransport()
        transport.reply("get-rtp-encryption", answer)
        #expect(try await service(transport).fetchEnabled() == expected)

        let request = try #require(transport.requests(to: "get-rtp-encryption").first)
        #expect(request.httpMethod == "POST")
        #expect(request.value(forHTTPHeaderField: CentrexAPIClient.tokenHeader) == "T1")
    }

    @Test func fetchRejectsAnAnswerWithoutEnabled() async {
        let transport = FakeTransport()
        transport.reply("get-rtp-encryption", #"{"code":"OK","data":{}}"#)
        await #expect(throws: CentrexAPIError.invalidResponse) {
            try await service(transport).fetchEnabled()
        }
    }

    @Test func setSendsTheValueAndReturnsTheStoredOne() async throws {
        let transport = FakeTransport()
        // The server answers with the value read back from its database
        transport.reply("set-rtp-encryption", #"{"code":"OK","data":{"enabled":false}}"#)
        #expect(try await service(transport).setEnabled(true) == false)

        let request = try #require(transport.requests(to: "set-rtp-encryption").first)
        #expect(FakeTransport.json(of: request)["enabled"] as? Bool == true)
    }

    @Test func setReportsTheServerCode() async {
        let transport = FakeTransport()
        transport.reply("set-rtp-encryption", #"{"code":"IPBX_USER_TERMINAL_NOT_FOUND"}"#)
        await #expect(throws: CentrexAPIError.server(code: "IPBX_USER_TERMINAL_NOT_FOUND")) {
            try await service(transport).setEnabled(true)
        }
    }
}
