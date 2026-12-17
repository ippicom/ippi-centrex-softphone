//
//  FakeTransport.swift
//  ippi Centrex SoftphoneTests
//

import Foundation
@testable import ippi_Centrex_Softphone

/// In-memory stand-in for the network: queued JSON answers per endpoint, records every request.
@MainActor
final class FakeTransport {
    private var answers: [String: [Result<String, URLError>]] = [:]
    private(set) var requests: [URLRequest] = []

    static let tokenOK = #"{"code":"OK","data":{"token":"T1"}}"#

    func reply(_ endpoint: String, _ json: String) {
        answers[endpoint, default: []].append(.success(json))
    }

    func fail(_ endpoint: String, _ code: URLError.Code = .notConnectedToInternet) {
        answers[endpoint, default: []].append(.failure(URLError(code)))
    }

    func requests(to endpoint: String) -> [URLRequest] {
        requests.filter { $0.url?.lastPathComponent == endpoint }
    }

    func handle(_ request: URLRequest) async throws -> (Data, URLResponse) {
        requests.append(request)
        await Task.yield()
        let endpoint = request.url?.lastPathComponent ?? ""
        guard var queue = answers[endpoint], !queue.isEmpty else {
            throw URLError(.cannotConnectToHost)
        }
        let answer = queue.removeFirst()
        answers[endpoint] = queue
        let json = try answer.get()
        let response = HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!
        return (Data(json.utf8), response)
    }

    /// JSON body of a recorded request
    static func json(of request: URLRequest) -> [String: Any] {
        guard let body = request.httpBody,
              let object = try? JSONSerialization.jsonObject(with: body) as? [String: Any] else {
            return [:]
        }
        return object
    }
}

extension CentrexAPIClient {
    /// Client on the recette environment, wired to a fake transport and fixed credentials
    static func testClient(
        transport: FakeTransport,
        credentials: StoredCredentials? = StoredCredentials(username: "alice", password: "secret", domain: "entreprise.bx.ippi.com")
    ) -> CentrexAPIClient {
        CentrexAPIClient(
            environment: { .recette },
            credentials: {
                guard let credentials else { throw KeychainError.itemNotFound }
                return credentials
            },
            transport: { try await transport.handle($0) }
        )
    }
}
