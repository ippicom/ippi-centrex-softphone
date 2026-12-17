//
//  CentrexAPIClientTests.swift
//  ippi Centrex SoftphoneTests
//

import Foundation
import Testing
@testable import ippi_Centrex_Softphone

@MainActor
struct CentrexAPIClientTests {
    struct Probe: Decodable, Equatable {
        let value: String
    }

    private let probeOK = #"{"code":"OK","data":{"value":"hello"}}"#
    private let notAuthenticated = #"{"code":"NOT_AUTHENTICATED"}"#

    @Test func createsTokenThenSendsItInHeader() async throws {
        let transport = FakeTransport()
        transport.reply("create-token", FakeTransport.tokenOK)
        transport.reply("show-user", probeOK)
        let client = CentrexAPIClient.testClient(transport: transport)

        let probe = try await client.post("show-user", decoding: Probe.self)

        #expect(probe == Probe(value: "hello"))
        let login = try #require(transport.requests(to: "create-token").first)
        #expect(login.url?.absoluteString == Secrets.Recette.apiBaseURL + "/create-token")
        #expect(login.value(forHTTPHeaderField: CentrexAPIClient.tokenHeader) == nil)
        #expect(FakeTransport.json(of: login)["login"] as? String == "alice@entreprise.bx.ippi.com")
        #expect(FakeTransport.json(of: login)["password"] as? String == "secret")
        let call = try #require(transport.requests(to: "show-user").first)
        #expect(call.httpMethod == "POST")
        #expect(call.value(forHTTPHeaderField: "Content-Type") == "application/json")
        #expect(call.value(forHTTPHeaderField: CentrexAPIClient.tokenHeader) == "T1")
    }

    @Test func reusesTokenAcrossRequests() async throws {
        let transport = FakeTransport()
        transport.reply("create-token", FakeTransport.tokenOK)
        transport.reply("show-user", probeOK)
        transport.reply("show-user", probeOK)
        let client = CentrexAPIClient.testClient(transport: transport)

        _ = try await client.post("show-user", decoding: Probe.self)
        _ = try await client.post("show-user", decoding: Probe.self)

        #expect(transport.requests(to: "create-token").count == 1)
    }

    @Test func expiredTokenIsRenewedOnceAndRequestReplayed() async throws {
        let transport = FakeTransport()
        transport.reply("create-token", FakeTransport.tokenOK)
        transport.reply("show-user", notAuthenticated)
        transport.reply("create-token", #"{"code":"OK","data":{"token":"T2"}}"#)
        transport.reply("show-user", probeOK)
        let client = CentrexAPIClient.testClient(transport: transport)

        let probe = try await client.post("show-user", decoding: Probe.self)

        #expect(probe.value == "hello")
        #expect(transport.requests(to: "create-token").count == 2)
        #expect(transport.requests(to: "show-user").last?.value(forHTTPHeaderField: CentrexAPIClient.tokenHeader) == "T2")
    }

    @Test func givesUpAfterSecondRefusal() async {
        let transport = FakeTransport()
        transport.reply("create-token", FakeTransport.tokenOK)
        transport.reply("show-user", notAuthenticated)
        transport.reply("create-token", FakeTransport.tokenOK)
        transport.reply("show-user", notAuthenticated)
        let client = CentrexAPIClient.testClient(transport: transport)

        await #expect(throws: CentrexAPIError.notAuthenticated) {
            try await client.post("show-user", decoding: Probe.self)
        }
        #expect(transport.requests(to: "show-user").count == 2)
    }

    @Test func otherCodesAreServerErrors() async {
        let transport = FakeTransport()
        transport.reply("create-token", FakeTransport.tokenOK)
        transport.reply("show-user", #"{"code":"IPBX_USER_UNKNOWN","data":"nope"}"#)
        let client = CentrexAPIClient.testClient(transport: transport)

        await #expect(throws: CentrexAPIError.server(code: "IPBX_USER_UNKNOWN")) {
            try await client.post("show-user", decoding: Probe.self)
        }
        #expect(transport.requests(to: "create-token").count == 1)
    }

    @Test func transportFailureIsNetworkError() async {
        let transport = FakeTransport()
        transport.fail("create-token")
        let client = CentrexAPIClient.testClient(transport: transport)

        await #expect(throws: CentrexAPIError.network) {
            try await client.post("show-user", decoding: Probe.self)
        }
    }

    @Test func nonJSONAnswerIsInvalidResponse() async {
        let transport = FakeTransport()
        transport.reply("create-token", FakeTransport.tokenOK)
        transport.reply("show-user", "<html>502 Bad Gateway</html>")
        let client = CentrexAPIClient.testClient(transport: transport)

        await #expect(throws: CentrexAPIError.invalidResponse) {
            try await client.post("show-user", decoding: Probe.self)
        }
    }

    @Test func refusedLoginIsNotAuthenticated() async {
        let transport = FakeTransport()
        transport.reply("create-token", notAuthenticated)
        let client = CentrexAPIClient.testClient(transport: transport)

        await #expect(throws: CentrexAPIError.notAuthenticated) {
            try await client.post("show-user", decoding: Probe.self)
        }
        #expect(transport.requests(to: "show-user").isEmpty)
    }

    @Test func missingCredentialsIsReported() async {
        let transport = FakeTransport()
        let client = CentrexAPIClient.testClient(transport: transport, credentials: nil)

        await #expect(throws: CentrexAPIError.missingCredentials) {
            try await client.post("show-user", decoding: Probe.self)
        }
        #expect(transport.requests.isEmpty)
    }

    @Test func concurrentRequestsShareOneToken() async throws {
        let transport = FakeTransport()
        transport.reply("create-token", FakeTransport.tokenOK)
        transport.reply("show-user", probeOK)
        transport.reply("show-user", probeOK)
        let client = CentrexAPIClient.testClient(transport: transport)

        async let first = client.post("show-user", decoding: Probe.self)
        async let second = client.post("show-user", decoding: Probe.self)
        _ = try await (first, second)

        #expect(transport.requests(to: "create-token").count == 1)
    }

    @Test func forgetTokenForcesNewLogin() async throws {
        let transport = FakeTransport()
        transport.reply("create-token", FakeTransport.tokenOK)
        transport.reply("show-user", probeOK)
        transport.reply("create-token", #"{"code":"OK","data":{"token":"T2"}}"#)
        transport.reply("show-user", probeOK)
        let client = CentrexAPIClient.testClient(transport: transport)

        _ = try await client.post("show-user", decoding: Probe.self)
        client.forgetToken()
        _ = try await client.post("show-user", decoding: Probe.self)

        #expect(transport.requests(to: "create-token").count == 2)
        #expect(transport.requests(to: "show-user").last?.value(forHTTPHeaderField: CentrexAPIClient.tokenHeader) == "T2")
    }

    @Test func bodyAndQueryAreSent() async throws {
        struct Body: Encodable { let language: String }
        let transport = FakeTransport()
        transport.reply("create-token", FakeTransport.tokenOK)
        transport.reply("update-user", #"{"code":"OK"}"#)
        let client = CentrexAPIClient.testClient(transport: transport)

        try await client.post("update-user", body: Body(language: "en"), query: [URLQueryItem(name: "voicemailId", value: "7")])

        let request = try #require(transport.requests(to: "update-user").first)
        #expect(FakeTransport.json(of: request)["language"] as? String == "en")
        #expect(request.url?.query == "voicemailId=7")
    }
}
