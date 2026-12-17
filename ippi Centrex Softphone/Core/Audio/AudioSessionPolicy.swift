//
//  AudioSessionPolicy.swift
//  ippi Centrex Softphone
//

import Foundation

/// Who owns the audio session once CallKit lets go of it
enum AudioSessionPolicy {
    /// CallKit deactivates the session when its last call ends. Calls answered in the app (unknown
    /// to CallKit) still need it, so the app takes it back. While a call CallKit knows is still
    /// live (e.g. held for a GSM call), the decision stays CallKit's.
    static func shouldReclaimAfterCallKitDeactivation(calls: [VoIPCall], isKnownToCallKit: (UUID) -> Bool) -> Bool {
        let live = calls.filter { $0.state != .ended && $0.state != .error }
        return !live.isEmpty && !live.contains { isKnownToCallKit($0.uuid) }
    }
}
