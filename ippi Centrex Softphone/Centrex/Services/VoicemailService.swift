//
//  VoicemailService.swift
//  ippi Centrex Softphone
//

import Foundation

protocol VoicemailServicing {
    /// Newest first
    func fetchMessages() async throws -> [VoicemailMessage]
    /// WAV audio. Downloading it marks the message as listened on the server.
    func fetchAudio(messageID: String) async throws -> Data
    func deleteMessage(messageID: String) async throws
}

/// show-voicemail-messages (list, or one message with its audio) and delete-voicemail-message.
/// The message id goes in the URL query, as the API expects.
final class CentrexVoicemailService: VoicemailServicing {
    private let client: CentrexAPIClient
    private let session: CentrexSession

    init(client: CentrexAPIClient, session: CentrexSession) {
        self.client = client
        self.session = session
    }

    func fetchMessages() async throws -> [VoicemailMessage] {
        let entries = try await client.post("show-voicemail-messages", decoding: [VoicemailMessageDTO].self)
        let parser = CentrexDateParser(timeZone: session.timeZone)
        return entries
            .compactMap { $0.message(parser: parser) }
            .sorted { $0.date > $1.date }
    }

    func fetchAudio(messageID: String) async throws -> Data {
        let entries = try await client.post(
            "show-voicemail-messages",
            query: [URLQueryItem(name: "voicemailId", value: messageID)],
            decoding: [VoicemailMessageDTO].self
        )
        guard let encoded = entries.first?.voicemail,
              let audio = Data(base64Encoded: encoded, options: .ignoreUnknownCharacters),
              !audio.isEmpty else {
            Log.centrex.failure("show-voicemail-messages returned no audio")
            throw CentrexAPIError.invalidResponse
        }
        return audio
    }

    func deleteMessage(messageID: String) async throws {
        try await client.post("delete-voicemail-message", query: [URLQueryItem(name: "voicemailId", value: messageID)])
    }
}

/// show-voicemail-messages entry (id as a number or a string, new as "true"/"false" or a boolean)
struct VoicemailMessageDTO: Decodable {
    let id: String?
    let callerNumber: String?
    let callerName: String?
    let datetime: String?
    let duration: Int?
    let isNew: Bool?
    /// Base64 WAV, only when one message is asked for
    let voicemail: String?

    private enum CodingKeys: String, CodingKey {
        case id, callerNumber, callerName, datetime, duration, voicemail
        case isNew = "new"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = container.decodeFlexibleString(forKey: .id)
        callerNumber = container.decodeFlexibleString(forKey: .callerNumber)
        callerName = container.decodeFlexibleString(forKey: .callerName)
        datetime = container.decodeFlexibleString(forKey: .datetime)
        duration = container.decodeFlexibleInt(forKey: .duration)
        isNew = container.decodeFlexibleBool(forKey: .isNew)
        voicemail = container.decodeFlexibleString(forKey: .voicemail)
    }

    func message(parser: CentrexDateParser) -> VoicemailMessage? {
        guard let id, let datetime, let date = parser.date(from: datetime) else { return nil }
        return VoicemailMessage(
            id: id,
            callerNumber: SIPAddressHelper.extractPhoneNumber(from: callerNumber ?? ""),
            callerName: callerName?.trimmingCharacters(in: .whitespaces) ?? "",
            date: date,
            duration: max(duration ?? 0, 0),
            isNew: isNew ?? false
        )
    }
}
