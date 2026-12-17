//
//  ExternalCallHoldTrackerTests.swift
//  ippi Centrex SoftphoneTests
//

import Foundation
import Testing
@testable import ippi_Centrex_Softphone

struct ExternalCallHoldTrackerTests {
    private let call = UUID()

    @Test func callHeldForAGSMCallIsResumedWhenItEnds() {
        var tracker = ExternalCallHoldTracker()
        tracker.holdChanged(call, onHold: true, externalCallPresent: true)
        #expect(tracker.callsToResume(externalCallPresent: true).isEmpty)
        #expect(tracker.callsToResume(externalCallPresent: false) == [call])
        // Once only
        #expect(tracker.callsToResume(externalCallPresent: false).isEmpty)
    }

    @Test func callHeldByTheUserIsNeverResumed() {
        var tracker = ExternalCallHoldTracker()
        tracker.holdChanged(call, onHold: true, externalCallPresent: false)
        #expect(tracker.callsToResume(externalCallPresent: false).isEmpty)
    }

    @Test func callResumedMeanwhileIsForgotten() {
        var tracker = ExternalCallHoldTracker()
        tracker.holdChanged(call, onHold: true, externalCallPresent: true)
        tracker.holdChanged(call, onHold: false, externalCallPresent: true)
        #expect(tracker.callsToResume(externalCallPresent: false).isEmpty)
    }
}
