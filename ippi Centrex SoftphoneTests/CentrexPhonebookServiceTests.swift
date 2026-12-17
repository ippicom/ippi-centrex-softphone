//
//  CentrexPhonebookServiceTests.swift
//  ippi Centrex SoftphoneTests
//

import Foundation
import Testing
@testable import ippi_Centrex_Softphone

@MainActor
struct CentrexPhonebookServiceTests {
    static let phonebookJSON = """
    {"code":"OK","data":{"phonebook":[
      {"phonebookId":1,"type":"ipbx_user","firstName":"Alice","lastName":"Martin","company":"","numbers":[{"name":"Poste","number":"101"},{"id":"9","name":"Mobile","number":"33698765432"}],"isMe":true,"isOwner":false,"share":0},
      {"phonebookId":"2","type":"external_contact","firstName":"Bob","lastName":null,"company":"Acme","numbers":[{"id":3,"name":"Bureau","number":"33123456789"}],"isMe":"false","isOwner":"1","share":"1","isInternal":false},
      {"type":"company_contact","firstName":"","lastName":"","company":"Support","numbers":[{"id":4,"name":"","number":"3949"},{"id":5,"name":"x","number":""}],"isMe":false,"isOwner":false,"share":false}
    ]}}
    """

    private func makeService(_ transport: FakeTransport) -> CentrexPhonebookService {
        transport.reply("create-token", FakeTransport.tokenOK)
        return CentrexPhonebookService(client: .testClient(transport: transport))
    }

    @Test func decodesPhonebookWithLooseTypes() async throws {
        let transport = FakeTransport()
        let service = makeService(transport)
        transport.reply("show-phonebook", Self.phonebookJSON)

        let contacts = try await service.fetchContacts()

        #expect(contacts.count == 3)
        let me = contacts[0]
        #expect(me.isMe)
        #expect(me.kind == .ipbxUser)
        #expect(me.extensionNumber == "101")
        #expect(me.numbers[1].serverId == 9)
        let bob = contacts[1]
        #expect(bob.phonebookId == 2)
        #expect(bob.kind == .externalContact)
        #expect(bob.isOwner)
        #expect(bob.isShared)
        #expect(bob.lastName == "")
        #expect(bob.displayName == "Bob")
        let support = contacts[2]
        #expect(support.phonebookId == nil)
        #expect(support.numbers.map(\.number) == ["3949"])
        #expect(support.displayName == "Support")
        #expect(Set(contacts.map(\.id)).count == 3)
    }

    @Test func addSendsWebphoneShape() async throws {
        let transport = FakeTransport()
        let service = makeService(transport)
        transport.reply("add-phonebook-contact", #"{"code":"OK","data":{"id":12,"message":"ok"}}"#)

        try await service.addContact(AddPhonebookContactRequest(
            firstName: "Bob", lastName: "", company: "Acme",
            numbers: [PhonebookNumberPayload(name: "Mobile", number: "33612345678")],
            share: 1
        ))

        let body = FakeTransport.json(of: try #require(transport.requests(to: "add-phonebook-contact").first))
        #expect(body["firstName"] as? String == "Bob")
        #expect(body["company"] as? String == "Acme")
        #expect(body["share"] as? Int == 1)
        let numbers = try #require(body["numbers"] as? [[String: Any]])
        #expect(numbers.first?["number"] as? String == "33612345678")
        #expect(numbers.first?["name"] as? String == "Mobile")
        #expect(numbers.first?["id"] == nil)
    }

    @Test func updateOmitsAbsentFields() async throws {
        let transport = FakeTransport()
        let service = makeService(transport)
        transport.reply("update-phonebook-contact", #"{"code":"OK"}"#)

        try await service.updateContact(UpdatePhonebookContactRequest(
            id: 1,
            numbers: [PhonebookNumberPayload(name: "Mobile", number: "33698765432")]
        ))

        let body = FakeTransport.json(of: try #require(transport.requests(to: "update-phonebook-contact").first))
        #expect(Set(body.keys) == ["id", "numbers"])
        #expect(body["id"] as? Int == 1)
        let numbers = try #require(body["numbers"] as? [[String: Any]])
        #expect(Set(numbers[0].keys) == ["name", "number"])
    }

    /// Shapes seen on the production API (2026-10-08): internal users without a personal card have
    /// no phonebookId but a userId — "Ma fiche" too, until extra numbers are added
    @Test func decodesEntriesWithoutPhonebookId() async throws {
        let transport = FakeTransport()
        let service = makeService(transport)
        transport.reply("show-phonebook", #"""
        {"code":"OK","data":{"phonebook":[
          {"type":"ipbx_user","firstName":"Alice","lastName":"Martin","company":null,"numbers":[{"name":"Extension","number":"104"}],"isMe":true,"share":1,"phonebookId":null,"userId":11,"isInternal":true},
          {"type":"ipbx_user","firstName":"Bob","lastName":"Bernard","company":null,"numbers":[{"name":"Extension","number":"105"}],"isMe":false,"share":1,"phonebookId":null,"userId":12,"isInternal":true}
        ],"totalEntries":2}}
        """#)

        let contacts = try await service.fetchContacts()

        #expect(contacts.map(\.id) == ["user-11", "user-12"])
        #expect(contacts[0] == PhonebookFixtures.meWithoutCard)
        #expect(contacts[1] == PhonebookFixtures.colleagueWithoutCard)
    }

    @Test func deleteSendsId() async throws {
        let transport = FakeTransport()
        let service = makeService(transport)
        transport.reply("delete-phonebook-contact", #"{"code":"OK"}"#)

        try await service.deleteContact(phonebookId: 2)

        let body = FakeTransport.json(of: try #require(transport.requests(to: "delete-phonebook-contact").first))
        #expect(body["id"] as? Int == 2)
    }
}
