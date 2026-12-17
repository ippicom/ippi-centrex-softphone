//
//  VoicemailServiceTests.swift
//  ippi Centrex SoftphoneTests
//

import Foundation
import Testing
@testable import ippi_Centrex_Softphone

@MainActor
struct VoicemailServiceTests {
    /// Same shape as the production API on 2026-10-08 (id as a number, new as a string)
    nonisolated static let listJSON = """
    {"code":"OK","data":[
      {"id":1195,"new":"true","datetime":"2026-10-08 19:02:51","callerName":"Paul D","callerNumber":"101","duration":6},
      {"id":"1180","new":false,"datetime":"2026-10-07 09:00:00","callerName":"","callerNumber":"anonymous","duration":31}
    ]}
    """

    private func makeService(_ transport: FakeTransport) -> CentrexVoicemailService {
        transport.reply("create-token", FakeTransport.tokenOK)
        return CentrexVoicemailService(client: .testClient(transport: transport), session: CentrexSession())
    }

    @Test func readsMessagesWithLooseTypes() async throws {
        let transport = FakeTransport()
        let service = makeService(transport)
        transport.reply("show-voicemail-messages", Self.listJSON)

        let messages = try await service.fetchMessages()

        #expect(messages.map(\.id) == ["1195", "1180"])
        #expect(messages[0].isNew)
        #expect(!messages[1].isNew)
        #expect(messages[0].callerNumber == "101")
        #expect(messages[0].date == ISO8601DateFormatter().date(from: "2026-10-08T17:02:51Z"))
        #expect(messages[0].formattedDuration == "00:06")
        #expect(!messages[1].canCallBack)
        #expect(transport.requests(to: "show-voicemail-messages")[0].url?.query == nil)
    }

    @Test func audioIsFetchedByIdInTheQueryAndDecoded() async throws {
        let transport = FakeTransport()
        let service = makeService(transport)
        let wav = Data("RIFF....WAVE".utf8)
        transport.reply("show-voicemail-messages", #"{"code":"OK","data":[{"id":1195,"new":"false","voicemail":"\#(wav.base64EncodedString())"}]}"#)

        let audio = try await service.fetchAudio(messageID: "1195")

        #expect(audio == wav)
        #expect(transport.requests(to: "show-voicemail-messages")[0].url?.query == "voicemailId=1195")
        #expect(transport.requests(to: "show-voicemail-messages")[0].httpBody == nil)
    }

    @Test func missingAudioIsAnInvalidResponse() async {
        let transport = FakeTransport()
        let service = makeService(transport)
        transport.reply("show-voicemail-messages", #"{"code":"OK","data":[{"id":1195}]}"#)

        await #expect(throws: CentrexAPIError.invalidResponse) {
            try await service.fetchAudio(messageID: "1195")
        }
    }

    @Test func deleteSendsTheIdInTheQuery() async throws {
        let transport = FakeTransport()
        let service = makeService(transport)
        transport.reply("delete-voicemail-message", #"{"code":"OK"}"#)

        try await service.deleteMessage(messageID: "1195")

        #expect(transport.requests(to: "delete-voicemail-message")[0].url?.query == "voicemailId=1195")
    }
}
