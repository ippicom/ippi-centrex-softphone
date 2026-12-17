//
//  ExternalCallHoldTracker.swift
//  ippi Centrex Softphone
//

import Foundation

/// Calls that iOS put on hold for another app's call (a GSM call answered with "Hold & Accept").
/// iOS does not take them off hold when that call ends, and a held conference has no resume
/// button in the app: they are resumed as soon as no other app's call is left.
/// A call the user held himself is never resumed. Pure: CallService performs the actions.
struct ExternalCallHoldTracker {
    private(set) var held: Set<UUID> = []

    /// CallKit asks to hold or resume one of our calls (CallKit UUID)
    mutating func holdChanged(_ uuid: UUID, onHold: Bool, externalCallPresent: Bool) {
        if onHold && externalCallPresent {
            held.insert(uuid)
        } else if !onHold {
            held.remove(uuid)
        }
    }

    /// The system's calls changed: once no other app's call is left, the calls to resume
    mutating func callsToResume(externalCallPresent: Bool) -> [UUID] {
        guard !externalCallPresent, !held.isEmpty else { return [] }
        defer { held.removeAll() }
        return held.sorted { $0.uuidString < $1.uuidString }
    }
}
