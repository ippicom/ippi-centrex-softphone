//
//  CallTransferTrackerTests.swift
//  ippi Centrex SoftphoneTests
//

import Foundation
import Testing
@testable import ippi_Centrex_Softphone

@MainActor
struct CallTransferTrackerTests {
    private let first = UUID()
    private let second = UUID()

    private func call(_ uuid: UUID, _ state: CallState) -> VoIPCall {
        VoIPCall(uuid: uuid, remoteAddress: "sip:102@entreprise.bx.ippi.com", direction: .outgoing, state: state)
    }

    @Test func acceptedBlindTransferHangsUpTheCall() {
        var tracker = CallTransferTracker()
        tracker.blindTransferStarted(call: first)
        #expect(tracker.transferStateChanged(call: first, state: .inProgress).isEmpty)
        #expect(tracker.transferStateChanged(call: first, state: .succeeded) == [.hangUp(first)])
    }

    /// Once the server has accepted the REFER, Asterisk owns the transferee: when the
    /// destination fails it hangs the transferee up, and our leg is left with nobody on it
    @Test func failedBlindTransferHangsUpAndTellsTheUser() {
        var tracker = CallTransferTracker()
        tracker.blindTransferStarted(call: first)
        #expect(tracker.transferStateChanged(call: first, state: .failed) == [.hangUp(first), .notify(.transferFailedCallEnded)])
    }

    @Test func acceptedAttendedTransferHangsUpBothCalls() {
        var tracker = CallTransferTracker()
        tracker.attendedTransferStarted(transferred: first, destination: second)
        #expect(tracker.transferStateChanged(call: first, state: .succeeded) == [.hangUp(first), .hangUp(second)])
    }

    @Test func refusedAttendedTransferKeepsBothCalls() {
        var tracker = CallTransferTracker()
        tracker.attendedTransferStarted(transferred: first, destination: second)
        #expect(tracker.transferStateChanged(call: first, state: .failed) == [.notify(.transferFailed)])
    }

    @Test func transferOutcomeIsActedOnOnce() {
        var tracker = CallTransferTracker()
        tracker.blindTransferStarted(call: first)
        _ = tracker.transferStateChanged(call: first, state: .succeeded)
        #expect(tracker.transferStateChanged(call: first, state: .succeeded).isEmpty)
        #expect(tracker.transferStateChanged(call: first, state: .failed).isEmpty)
    }

    @Test func callsWithoutTransferAreIgnored() {
        var tracker = CallTransferTracker()
        #expect(tracker.transferStateChanged(call: first, state: .succeeded).isEmpty)
        #expect(tracker.transferStateChanged(call: first, state: .failed).isEmpty)
    }

    @Test func callEndedByTheServerNeedsNoHangUp() {
        var tracker = CallTransferTracker()
        tracker.blindTransferStarted(call: first)
        #expect(tracker.callStateChanged(call(first, .ended)).isEmpty)
        #expect(tracker.transferStateChanged(call: first, state: .succeeded).isEmpty)
    }

    @Test func unreachableDestinationResumesTheHeldCall() {
        var tracker = CallTransferTracker()
        tracker.consultationStarted(held: first, consultation: second)
        #expect(tracker.callStateChanged(call(second, .outgoingRinging)).isEmpty)
        #expect(tracker.callStateChanged(call(second, .error)) == [.resume(first)])
    }

    @Test func cancelledConsultationResumesTheHeldCall() {
        var tracker = CallTransferTracker()
        tracker.consultationStarted(held: first, consultation: second)
        #expect(tracker.callStateChanged(call(second, .ended)) == [.resume(first)])
    }

    @Test func answeredConsultationLeavesTheHeldCallOnHold() {
        var tracker = CallTransferTracker()
        tracker.consultationStarted(held: first, consultation: second)
        #expect(tracker.callStateChanged(call(second, .connected)).isEmpty)
        #expect(tracker.callStateChanged(call(second, .ended)).isEmpty)
    }

    @Test func heldCallerHangingUpStopsTheConsultationTracking() {
        var tracker = CallTransferTracker()
        tracker.consultationStarted(held: first, consultation: second)
        #expect(tracker.callStateChanged(call(first, .ended)).isEmpty)
        #expect(tracker.callStateChanged(call(second, .error)).isEmpty)
    }

    /// CallKit or the SIP stack refused to place the consultation call: no call will ever end
    @Test func consultationThatCannotStartResumesTheHeldCallAndTellsTheUser() {
        var tracker = CallTransferTracker()
        tracker.consultationStarted(held: first, consultation: second)
        #expect(tracker.callFailedToStart(second) == [.resume(first), .notify(.callFailed)])
        #expect(tracker.callStateChanged(call(second, .error)).isEmpty)
    }

    @Test func otherCallFailingToStartIsIgnored() {
        var tracker = CallTransferTracker()
        tracker.consultationStarted(held: first, consultation: second)
        #expect(tracker.callFailedToStart(UUID()).isEmpty)
    }

    @Test func connectingTheCallsStopsTheConsultationTracking() {
        var tracker = CallTransferTracker()
        tracker.consultationStarted(held: first, consultation: second)
        tracker.attendedTransferStarted(transferred: first, destination: second)
        #expect(tracker.callStateChanged(call(second, .ended)).isEmpty)
    }
}
