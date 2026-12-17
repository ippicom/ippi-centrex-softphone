//
//  PushedCallDeadline.swift
//  ippi Centrex Softphone
//

import Foundation

/// Whether a pushed call should be ended once its INVITE deadline has passed
enum PushedCallDeadline {
    /// `waitingForInvite`: the push's UUID is still pending in SIPManager (an INVITE that
    /// arrived consumed it, even if the call has ended since). CallKit's own view can be stale
    /// when the app comes back from suspension, so it is not enough on its own.
    static func shouldEnd(knownToCallKit: Bool, hasConnected: Bool, hasSIPCall: Bool, waitingForInvite: Bool) -> Bool {
        // Already ended (caller, user, decline), answered, or its INVITE arrived: leave it alone
        knownToCallKit && !hasConnected && !hasSIPCall && waitingForInvite
    }
}
