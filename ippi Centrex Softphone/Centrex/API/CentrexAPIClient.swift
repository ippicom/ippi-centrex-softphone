//
//  CentrexAPIClient.swift
//  ippi Centrex Softphone
//

import Foundation

/// Client of the ippi `ipbx-user` API (centrex end-user API).
/// Authenticates with the user's SIP credentials; the token lives in memory only and is renewed
/// once when the API answers NOT_AUTHENTICATED. Never calls delete-token: it would also log
/// the user out of the webphone.
final class CentrexAPIClient {
    /// Runs off the caller's actor (`@concurrent`): network I/O never blocks the main actor
    typealias Transport = @concurrent (URLRequest) async throws -> (Data, URLResponse)
    typealias CredentialsProvider = () throws -> StoredCredentials

    static let tokenHeader = "X-Authentication-Ipbx-User"
    static let requestTimeout: TimeInterval = 5

    private let environment: () -> CentrexAPIEnvironment
    private let credentials: CredentialsProvider
    private let transport: Transport
    private var token: String?
    private var tokenTask: Task<String, Error>?
    /// Bumped by forgetToken (logout): requests started before never hand a token or an answer to the next session
    private var sessionEpoch = 0

    init(
        environment: @escaping () -> CentrexAPIEnvironment = { .current },
        credentials: @escaping CredentialsProvider,
        transport: @escaping Transport = CentrexAPIClient.urlSessionTransport
    ) {
        self.environment = environment
        self.credentials = credentials
        self.transport = transport
    }

    // MARK: - Requests

    /// POST an endpoint and decode the `data` of its answer
    func post<T: Decodable>(
        _ endpoint: String,
        body: (any Encodable)? = nil,
        query: [URLQueryItem] = [],
        decoding type: T.Type
    ) async throws -> T {
        let data = try await perform(endpoint, body: body, query: query)
        do {
            return try JSONDecoder().decode(DataEnvelope<T>.self, from: data).data
        } catch {
            Log.centrex.failure("Unexpected \(endpoint) response", error: error)
            throw CentrexAPIError.invalidResponse
        }
    }

    /// POST an endpoint whose `data` is not used
    func post(_ endpoint: String, body: (any Encodable)? = nil, query: [URLQueryItem] = []) async throws {
        _ = try await perform(endpoint, body: body, query: query)
    }

    /// Forget the token (logout, API environment switch). Requests in flight end with CancellationError.
    func forgetToken() {
        sessionEpoch += 1
        token = nil
        tokenTask?.cancel()
        tokenTask = nil
    }

    // MARK: - Private

    private func perform(_ endpoint: String, body: (any Encodable)?, query: [URLQueryItem]) async throws -> Data {
        let epoch = sessionEpoch
        let bodyData = try body.map { try JSONEncoder().encode($0) }
        var didRenewToken = false
        while true {
            let currentToken = try await validToken(epoch: epoch)
            let data = try await send(endpoint, body: bodyData, query: query, token: currentToken)
            try ensureSession(epoch)
            let code = try responseCode(of: data, endpoint: endpoint)
            switch code {
            case "OK":
                return data
            case "NOT_AUTHENTICATED":
                token = nil
                if didRenewToken {
                    Log.centrex.failure("\(endpoint) refused the renewed token")
                    throw CentrexAPIError.notAuthenticated
                }
                didRenewToken = true
            default:
                Log.centrex.failure("\(endpoint) failed with code \(code)")
                throw CentrexAPIError.server(code: code)
            }
        }
    }

    /// What create-token says about credentials typed on the login screen
    enum CredentialCheck: Equatable {
        case accepted
        case rejected
        /// No usable answer (offline, timeout, maintenance, unexpected code)
        case unknown
    }

    /// Asks create-token whether login and password are right, without keeping the token.
    /// Only AUTHENTICATION_FAILED counts as a refusal: an API that is down or answers anything
    /// else gives `.unknown`, so it can never block the SIP login.
    func checkCredentials(_ credentials: StoredCredentials) async -> CredentialCheck {
        guard let body = try? JSONEncoder().encode(CreateTokenRequest(
                login: "\(credentials.username)@\(credentials.domain)",
                password: credentials.password
              )),
              let data = try? await send("create-token", body: body, query: [], token: nil),
              let code = try? responseCode(of: data, endpoint: "create-token") else {
            return .unknown
        }
        switch code {
        case "OK": return .accepted
        case "AUTHENTICATION_FAILED": return .rejected
        default: return .unknown
        }
    }

    /// The current token, or a new one. Concurrent callers share the same create-token request.
    private func validToken(epoch: Int) async throws -> String {
        try ensureSession(epoch)
        if let token { return token }
        if let tokenTask {
            let sharedToken = try await tokenTask.value
            try ensureSession(epoch)
            return sharedToken
        }
        let task = Task { try await self.createToken() }
        tokenTask = task
        let result = await task.result
        if sessionEpoch == epoch {
            tokenTask = nil
        }
        try ensureSession(epoch)
        let newToken = try result.get()
        token = newToken
        return newToken
    }

    /// Throws when the user logged out (forgetToken) since the request started
    private func ensureSession(_ epoch: Int) throws {
        if sessionEpoch != epoch {
            throw CancellationError()
        }
    }

    private func createToken() async throws -> String {
        let stored: StoredCredentials
        do {
            stored = try credentials()
        } catch {
            throw CentrexAPIError.missingCredentials
        }
        let body = try JSONEncoder().encode(CreateTokenRequest(
            login: "\(stored.username)@\(stored.domain)",
            password: stored.password
        ))
        let data = try await send("create-token", body: body, query: [], token: nil)
        let code = try responseCode(of: data, endpoint: "create-token")
        guard code == "OK" else {
            Log.centrex.failure("create-token failed with code \(code)")
            throw CentrexAPIError.notAuthenticated
        }
        guard let newToken = try? JSONDecoder().decode(DataEnvelope<TokenPayload>.self, from: data).data.token,
              !newToken.isEmpty else {
            throw CentrexAPIError.invalidResponse
        }
        return newToken
    }

    private func send(_ endpoint: String, body: Data?, query: [URLQueryItem], token: String?) async throws -> Data {
        var components = URLComponents(
            url: environment().baseURL.appendingPathComponent(endpoint),
            resolvingAgainstBaseURL: false
        )!
        if !query.isEmpty {
            components.queryItems = query
        }
        var request = URLRequest(url: components.url!)
        request.httpMethod = "POST"
        request.timeoutInterval = Self.requestTimeout
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if let token {
            request.setValue(token, forHTTPHeaderField: Self.tokenHeader)
        }
        request.httpBody = body
        do {
            let (data, _) = try await transport(request)
            return data
        } catch {
            Log.centrex.failure("\(endpoint) request failed", error: error)
            throw CentrexAPIError.network
        }
    }

    private func responseCode(of data: Data, endpoint: String) throws -> String {
        guard let envelope = try? JSONDecoder().decode(CodeEnvelope.self, from: data) else {
            Log.centrex.failure("\(endpoint) answered with something other than JSON")
            throw CentrexAPIError.invalidResponse
        }
        return envelope.code
    }

    // MARK: - Transport

    /// Ephemeral session (no cookies, no cache) that never follows redirects
    static let session = URLSession(configuration: .ephemeral, delegate: NoRedirectDelegate(), delegateQueue: nil)

    static let urlSessionTransport: Transport = { request in
        try await CentrexAPIClient.session.data(for: request)
    }
}

// MARK: - Wire types

/// Every answer: {"code": "...", "data": ...}
private struct CodeEnvelope: Decodable {
    let code: String
}

struct DataEnvelope<T: Decodable>: Decodable {
    let data: T
}

private struct CreateTokenRequest: Encodable {
    let login: String
    let password: String
}

private struct TokenPayload: Decodable {
    let token: String
}

private final class NoRedirectDelegate: NSObject, URLSessionTaskDelegate {
    nonisolated func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        willPerformHTTPRedirection response: HTTPURLResponse,
        newRequest request: URLRequest,
        completionHandler: @escaping @Sendable (URLRequest?) -> Void
    ) {
        // Completion-handler form: the async form crashes the Xcode 27.2 compiler
        completionHandler(nil)
    }
}
