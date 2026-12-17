//
//  CallActionsTests.swift
//  ippi Centrex SoftphoneTests
//

import Testing
@testable import ippi_Centrex_Softphone

@MainActor
struct CallActionsTests {
    private func call(_ state: CallState, conference: Bool = false) -> VoIPCall {
        var call = VoIPCall(remoteAddress: "sip:102@entreprise.bx.ippi.com", direction: .outgoing, state: state)
        call.isInConference = conference
        return call
    }

    @Test func oneAnsweredCallCanBeHeldAndTransferred() {
        let actions = CallActions(calls: [call(.connected)])
        #expect(actions.canHold)
        #expect(actions.canTransfer)
        #expect(actions.canCallFirst)
        #expect(!actions.showsMerge)
        #expect(!actions.canMerge)
        #expect(!actions.canConnect)
        #expect(!actions.isConference)
    }

    @Test func ringingCallCannotBeTransferred() {
        let actions = CallActions(calls: [call(.outgoingRinging)])
        #expect(!actions.canTransfer)
        #expect(!actions.canCallFirst)
    }

    @Test func heldAndActiveCallsCanBeMergedOrConnected() {
        let held = call(.paused)
        let active = call(.connected)
        let actions = CallActions(calls: [held, active])
        #expect(actions.showsMerge)
        #expect(actions.canMerge)
        #expect(actions.connectPair == CallActions.ConnectPair(transferred: held.uuid, destination: active.uuid))
        #expect(actions.canConnect)
        // Two people on the line: "Mettre en relation", no transfer
        #expect(!actions.canTransfer)
        #expect(!actions.canCallFirst)
        #expect(!actions.canHold)
    }

    @Test func destinationStillRingingCannotBeMergedOrConnected() {
        let actions = CallActions(calls: [call(.paused), call(.outgoingRinging)])
        #expect(actions.showsMerge)
        #expect(!actions.canMerge)
        #expect(!actions.canConnect)
        #expect(!actions.canTransfer)
    }

    @Test func waitingIncomingCallBlocksMergeAndTransfer() {
        let actions = CallActions(calls: [call(.connected), call(.incoming)])
        #expect(!actions.canMerge)
        #expect(!actions.canConnect)
        #expect(!actions.canTransfer)
    }

    @Test func callHeldByTheOtherSideCanBeMergedButNotConnected() {
        let actions = CallActions(calls: [call(.pausedByRemote), call(.connected)])
        #expect(actions.canMerge)
        #expect(!actions.canConnect)
    }

    @Test func twoPartyConferenceOffersConnectOnly() {
        let actions = CallActions(calls: [call(.connected, conference: true), call(.connected, conference: true)])
        #expect(actions.isConference)
        #expect(!actions.canHold)
        #expect(!actions.canTransfer)
        #expect(!actions.canCallFirst)
        #expect(!actions.showsMerge)
        #expect(!actions.canMerge)
        #expect(actions.canConnect)
    }

    @Test func largerConferenceOffersNoConnect() {
        let actions = CallActions(calls: [
            call(.connected, conference: true), call(.connected, conference: true), call(.connected, conference: true)
        ])
        #expect(actions.isConference)
        #expect(!actions.canConnect)
    }

    @Test func endedCallsAreIgnored() {
        let actions = CallActions(calls: [call(.ended), call(.connected)])
        #expect(actions.canHold)
        #expect(actions.canCallFirst)
        #expect(!actions.showsMerge)
    }
}
