//
//  VoIPCallUpdatesTests.swift
//  ippi Centrex SoftphoneTests
//

import Testing
@testable import ippi_Centrex_Softphone

@MainActor
struct VoIPCallUpdatesTests {
    private func call(_ state: CallState, muted: Bool = false, conference: Bool = false) -> VoIPCall {
        var call = VoIPCall(remoteAddress: "sip:102@entreprise.bx.ippi.com", direction: .outgoing, state: state)
        call.isMuted = muted
        call.isInConference = conference
        return call
    }

    /// The microphone is shared: in a conference, muting from either call shows on both
    @Test func muteChangesEveryLiveCall() {
        let first = call(.connected, conference: true)
        let second = call(.connected, conference: true)
        let updated = VoIPCall.updatingMute(true, in: [first, second])
        #expect(Set(updated.map(\.uuid)) == [first.uuid, second.uuid])
        #expect(updated.allSatisfy { $0.isMuted })
    }

    @Test func muteLeavesEndedAndUnchangedCallsAlone() {
        let ended = call(.ended)
        let alreadyMuted = call(.paused, muted: true)
        #expect(VoIPCall.updatingMute(true, in: [ended, alreadyMuted]).isEmpty)
    }

    @Test func conferenceMembershipPublishesLiveChangesOnly() {
        let joined = call(.connected)
        let unchanged = call(.connected, conference: true)
        let ended = call(.ended, conference: true)
        let updated = VoIPCall.updatingConferenceMembership([(joined, true), (unchanged, true), (ended, false)])
        #expect(updated.map(\.uuid) == [joined.uuid])
        #expect(updated.first?.isInConference == true)
    }
}
