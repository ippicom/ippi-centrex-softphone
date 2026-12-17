//
//  CallActions.swift
//  ippi Centrex Softphone
//

import Foundation

/// What the call screen offers for the calls in progress (spec 9.1).
/// One answered call: hold, blind or attended transfer. Two calls: "Fusionner" takes the place
/// of "Attente" and "Mettre en relation" the place of "Transférer"; two answered calls can be
/// merged or connected together. In a conference: mute, speaker and keypad, plus "Mettre en
/// relation" when it has two participants (they stay together, the app leaves).
struct CallActions: Equatable {
    /// "Mettre en relation": the held call is transferred to the active one
    /// (liblinphone's attended transfer expects the transferred call to be paused, spec 9.3)
    struct ConnectPair: Equatable {
        let transferred: UUID
        let destination: UUID
    }

    private(set) var canHold = false
    private(set) var canTransfer = false
    /// "Transfert accompagné": room for a second call
    private(set) var canCallFirst = false
    /// Two calls: "Fusionner" replaces "Attente" and "Mettre en relation" replaces "Transférer"
    private(set) var showsMerge = false
    private(set) var canMerge = false
    private(set) var connectPair: ConnectPair?
    private(set) var isConference = false

    var canConnect: Bool { connectPair != nil }

    init(calls: [VoIPCall]) {
        let live = calls.filter { $0.state != .ended && $0.state != .error }
        isConference = live.contains { $0.isInConference }
        guard !isConference else {
            if live.count == 2, live.allSatisfy({ $0.isInConference && $0.state.isActive }) {
                connectPair = ConnectPair(transferred: live[0].uuid, destination: live[1].uuid)
            }
            return
        }

        let answered = live.filter { $0.state.isActive }
        switch live.count {
        case 1:
            canHold = answered.count == 1
            canTransfer = answered.count == 1
            canCallFirst = canTransfer
        case 2:
            showsMerge = true
            let bothAnswered = answered.count == 2
            canMerge = bothAnswered
            if bothAnswered,
               let held = live.first(where: { $0.state == .paused }),
               let active = live.first(where: { $0.uuid != held.uuid && $0.state == .connected }) {
                connectPair = ConnectPair(transferred: held.uuid, destination: active.uuid)
            }
        default:
            break
        }
    }
}
