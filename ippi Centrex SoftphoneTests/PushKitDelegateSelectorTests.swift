//
//  PushKitDelegateSelectorTests.swift
//  ippi Centrex SoftphoneTests
//

import Foundation
import Testing
@testable import ippi_Centrex_Softphone

/// iOS calls the delegate by Objective-C selector: a Swift label that "nearly matches"
/// compiles but is never called
struct PushKitDelegateSelectorTests {
    @Test func respondsToTheIOS264VoIPPushSelector() {
        let selector = NSSelectorFromString("pushRegistry:didReceiveIncomingVoIPPushWithPayload:metadata:withCompletionHandler:")
        #expect(PushKitManager.instancesRespond(to: selector))
    }

    @Test func respondsToTheLegacyVoIPPushSelector() {
        let selector = NSSelectorFromString("pushRegistry:didReceiveIncomingPushWithPayload:forType:withCompletionHandler:")
        #expect(PushKitManager.instancesRespond(to: selector))
    }
}
