//
//  CentrexAPIClientSessionTests.swift
//  ippi Centrex SoftphoneTests
//

import Foundation
import Testing
@testable import ippi_Centrex_Softphone

@MainActor
struct CentrexAPIClientSessionTests {
    /// Logout (forgetToken) right as create-token answers: the previous user's token must never be
    /// used again, and the next user's requests must log in with their own credentials
    @Test func logoutDuringLoginStartsANewSession() async throws {
        let transport = GatedTransport()
        var user = "alice"
        let client = CentrexAPIClient(
            environment: { .recette },
            credentials: { StoredCredentials(username: user, password: "secret", domain: "entreprise.bx.ippi.com") },
            transport: { try await transport.handle($0) }
        )

        // Alice's request is logging in when she logs out
        let first = Task { try await client.post("show-phonebook") }
        await waitUntil { transport.pendingCount == 1 }
        transport.release(#"{"code":"OK","data":{"token":"ALICE"}}"#)
        client.forgetToken()
        user = "bob"
        for _ in 0..<200 { await Task.yield() }
        while transport.pendingCount > 0 {
            transport.release(#"{"code":"OK"}"#)
            for _ in 0..<50 { await Task.yield() }
        }
        let firstResult = await first.result
        #expect(throws: CancellationError.self) { try firstResult.get() }

        // Bob's first request logs in as Bob
        let second = Task { try await client.post("show-user") }
        await waitUntil { transport.pendingCount == 1 }
        let login = try #require(transport.requests.last)
        #expect(login.url?.lastPathComponent == "create-token")
        #expect(FakeTransport.json(of: login)["login"] as? String == "bob@entreprise.bx.ippi.com")
        transport.release(#"{"code":"OK","data":{"token":"BOB"}}"#)
        await waitUntil { transport.pendingCount == 1 }
        while transport.pendingCount > 0 {
            transport.release(#"{"code":"OK"}"#)
            for _ in 0..<50 { await Task.yield() }
        }
        _ = await second.result

        let tokens = transport.requests.compactMap { $0.value(forHTTPHeaderField: CentrexAPIClient.tokenHeader) }
        #expect(tokens == ["BOB"])
    }
}
