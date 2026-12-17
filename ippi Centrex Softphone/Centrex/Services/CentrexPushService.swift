//
//  CentrexPushService.swift
//  ippi Centrex Softphone
//

import Foundation

/// Registers the device push tokens with the centrex so IVOZ can wake the app for incoming calls
protocol CentrexPushServicing {
    /// False when the server side is not available: the UI hides push options
    var isAvailable: Bool { get }
    func enablePush(voipToken: String, standardToken: String) async throws
    func disablePush() async throws
}

enum CentrexPushError: LocalizedError, Equatable {
    case missingToken

    var errorDescription: String? {
        switch self {
        case .missingToken:
            return "Missing push token"
        }
    }
}

/// enable-apn / disable-apn of the ipbx-user API. The session token identifies the SIP account.
/// enable-apn keeps one iOS device per account (the last one replaces the previous one);
/// disable-apn removes the tokens of every platform.
final class CentrexAPIPushService: CentrexPushServicing {
    private let client: CentrexAPIClient

    init(client: CentrexAPIClient) {
        self.client = client
    }

    var isAvailable: Bool { true }

    func enablePush(voipToken: String, standardToken: String) async throws {
        // The API refuses an empty token (IPBX_USER_DEVICE_TOKEN_MISSING)
        guard !voipToken.isEmpty, !standardToken.isEmpty else {
            throw CentrexPushError.missingToken
        }
        try await client.post("enable-apn", body: EnableAPNRequest(voipToken: voipToken, standardToken: standardToken))
    }

    func disablePush() async throws {
        try await client.post("disable-apn")
    }
}

private struct EnableAPNRequest: Encodable {
    let voipToken: String
    let standardToken: String
}
