//
//  PushRegisterHeaderTests.swift
//  ippi Centrex SoftphoneTests
//

import Testing
@testable import ippi_Centrex_Softphone

struct PushRegisterHeaderTests {
    private static let voipToken = String(repeating: "0123456789abcdef", count: 4)

    @Test func headerNameIsXAPP() {
        #expect(PushRegisterHeader.name == "X-APP")
    }

    @Test func acceptsAVoipTokenInLowercaseHex() {
        #expect(PushRegisterHeader.value(for: Self.voipToken) == Self.voipToken)
    }

    @Test(arguments: [32, 255])
    func acceptsTheLengthLimits(length: Int) {
        let token = String(repeating: "a", count: length)
        #expect(PushRegisterHeader.value(for: token) == token)
    }

    @Test(arguments: [
        nil,
        "",
        String(repeating: "a", count: 31),
        String(repeating: "a", count: 256),
        "0123456789abcdef0123456789abcdef 0123",
        "0123456789abcdef0123456789abcdef;0123",
        "0123456789abcdef0123456789abcdef\r\nX: y",
    ] as [String?])
    func refusesWhatTheServerWouldReject(token: String?) {
        #expect(PushRegisterHeader.value(for: token) == nil)
    }

    @Test func refreshNeededOnlyWhenTheValueChanges() {
        #expect(PushRegisterHeader.needsUpdate(sent: nil, new: Self.voipToken))
        #expect(PushRegisterHeader.needsUpdate(sent: String(repeating: "b", count: 64), new: Self.voipToken))
        #expect(!PushRegisterHeader.needsUpdate(sent: Self.voipToken, new: Self.voipToken))
    }

    @Test func pushTurnedOffMeansTheHeaderMustGo() {
        #expect(PushRegisterHeader.needsUpdate(sent: Self.voipToken, new: nil))
        #expect(!PushRegisterHeader.needsUpdate(sent: nil, new: nil))
    }
}
