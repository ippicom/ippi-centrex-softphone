//
//  AudioSessionPolicyTests.swift
//  ippi Centrex SoftphoneTests
//

import Foundation
import Testing
@testable import ippi_Centrex_Softphone

@MainActor
struct AudioSessionPolicyTests {
    private func call(_ state: CallState) -> VoIPCall {
        VoIPCall(remoteAddress: "sip:102@entreprise.bx.ippi.com", direction: .incoming, state: state)
    }

    /// A call answered in the app stays after the CallKit consultation call ends
    @Test func callsAnsweredInTheAppTakeTheSessionBack() {
        let inApp = call(.paused)
        #expect(AudioSessionPolicy.shouldReclaimAfterCallKitDeactivation(calls: [inApp]) { _ in false })
    }

    /// CallKit put its own call on hold (GSM call answered): the session is CallKit's to give
    @Test func callKitCallsLeaveTheSessionToCallKit() {
        let callKitCall = call(.paused)
        #expect(!AudioSessionPolicy.shouldReclaimAfterCallKitDeactivation(calls: [callKitCall]) { _ in true })
    }

    @Test func mixedCallsLeaveTheSessionToCallKit() {
        let callKitCall = call(.paused)
        let inApp = call(.paused)
        let reclaim = AudioSessionPolicy.shouldReclaimAfterCallKitDeactivation(calls: [callKitCall, inApp]) { $0 == callKitCall.uuid }
        #expect(!reclaim)
    }

    @Test func noLiveCallNoSession() {
        #expect(!AudioSessionPolicy.shouldReclaimAfterCallKitDeactivation(calls: [call(.ended)]) { _ in false })
        #expect(!AudioSessionPolicy.shouldReclaimAfterCallKitDeactivation(calls: []) { _ in false })
    }
}
