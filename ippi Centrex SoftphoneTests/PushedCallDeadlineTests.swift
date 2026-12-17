//
//  PushedCallDeadlineTests.swift
//  ippi Centrex SoftphoneTests
//

import Testing
@testable import ippi_Centrex_Softphone

struct PushedCallDeadlineTests {
    @Test func ringingCallWithoutInviteIsEnded() {
        #expect(PushedCallDeadline.shouldEnd(knownToCallKit: true, hasConnected: false, hasSIPCall: false, waitingForInvite: true))
    }

    @Test func callWhoseInviteArrivedIsKept() {
        #expect(!PushedCallDeadline.shouldEnd(knownToCallKit: true, hasConnected: false, hasSIPCall: true, waitingForInvite: true))
    }

    @Test func answeredCallIsKept() {
        #expect(!PushedCallDeadline.shouldEnd(knownToCallKit: true, hasConnected: true, hasSIPCall: false, waitingForInvite: true))
    }

    @Test func callAlreadyEndedIsLeftAlone() {
        #expect(!PushedCallDeadline.shouldEnd(knownToCallKit: false, hasConnected: false, hasSIPCall: false, waitingForInvite: true))
    }

    @Test func callWhoseInviteArrivedIsLeftAloneEvenIfCallKitLooksStale() {
        // Seen on the iPhone: caller hung up, app suspended, CallKit still listed the call 30 s later
        #expect(!PushedCallDeadline.shouldEnd(knownToCallKit: true, hasConnected: false, hasSIPCall: false, waitingForInvite: false))
    }
}
