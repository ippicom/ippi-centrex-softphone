//
//  RTPEncryptionService.swift
//  ippi Centrex Softphone
//

import Foundation

/// Audio encryption (SRTP SDES) of the user's terminal, stored on the centrex (Terminals.rtpEncryption).
/// The server is strict both ways: when the app and the server disagree, calls fail. The server value
/// is the source of truth; the app aligns its media encryption on it.
protocol RTPEncryptionServicing {
    func fetchEnabled() async throws -> Bool
    /// Returns the value the server stored (read back from its database)
    func setEnabled(_ enabled: Bool) async throws -> Bool
}

/// get-rtp-encryption / set-rtp-encryption of the ipbx-user API
final class CentrexRTPEncryptionService: RTPEncryptionServicing {
    private let client: CentrexAPIClient

    init(client: CentrexAPIClient) {
        self.client = client
    }

    func fetchEnabled() async throws -> Bool {
        try await client.post("get-rtp-encryption", decoding: RTPEncryptionDTO.self).enabled
    }

    func setEnabled(_ enabled: Bool) async throws -> Bool {
        try await client.post(
            "set-rtp-encryption",
            body: SetRTPEncryptionRequest(enabled: enabled),
            decoding: RTPEncryptionDTO.self
        ).enabled
    }
}

struct RTPEncryptionDTO: Decodable {
    let enabled: Bool

    private enum CodingKeys: String, CodingKey {
        case enabled
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        guard let enabled = container.decodeFlexibleBool(forKey: .enabled) else {
            throw DecodingError.dataCorruptedError(
                forKey: .enabled, in: container, debugDescription: "Missing or invalid enabled"
            )
        }
        self.enabled = enabled
    }
}

private struct SetRTPEncryptionRequest: Encodable {
    let enabled: Bool
}
