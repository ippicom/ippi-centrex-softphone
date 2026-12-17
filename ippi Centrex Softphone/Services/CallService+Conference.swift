//
//  CallService+Conference.swift
//  ippi Centrex Softphone
//

import Foundation

// MARK: - Conference (spec 9.4)

extension CallService {
    /// "Fusionner": through CallKit when it knows both calls, so its screen shows one group;
    /// directly otherwise (calls answered in the app without CallKit, simulator)
    func mergeCalls() async {
        let environment = AppEnvironment.shared
        guard CallActions(calls: environment.activeCalls).canMerge else { return }
        let calls = environment.activeCalls.filter { $0.state.isActive }
        let callKitUUIDs = calls.map { callKitUUID(for: $0.uuid) }
        // A call answered in the app is unknown to CallKit, which then either refuses the group
        // action or never answers it at all: merge directly unless CallKit holds both calls
        guard callKitUUIDs.allSatisfy({ callKitManager.isKnownToCallKit($0) }) else {
            Log.callKit.call("A call is not in CallKit, merging directly")
            mergeDirectly(calls)
            return
        }
        do {
            try await callKitManager.groupCall(uuid: callKitUUIDs[1], with: callKitUUIDs[0])
        } catch {
            Log.callKit.failure("CallKit merge failed, merging directly", error: error)
            mergeDirectly(calls)
        }
    }

    /// Shared by the app's button and CallKit's group action
    @discardableResult
    func mergeDirectly(_ calls: [VoIPCall]) -> Bool {
        do {
            try sipManager.mergeIntoConference(calls)
            // After the current CallKit action (group) is fulfilled
            Task { await releaseCallKitHold(of: calls) }
            return true
        } catch {
            Log.sip.failure("Merge failed", error: error)
            AppEnvironment.shared.callNotice = .mergeFailed
            return false
        }
    }

    /// Grouping calls does not take the held one off hold in CallKit's eyes. When the other
    /// participant hangs up, CallKit would then see a single call, on hold, and deactivate the
    /// audio session although the call goes on: tell CallKit the merged calls are all active.
    /// The resulting CXSetHeldCallAction only rejoins the mix (handleSetHeld, conference branch).
    private func releaseCallKitHold(of calls: [VoIPCall]) async {
        for call in calls {
            let uuid = callKitUUID(for: call.uuid)
            guard callKitManager.isOnHoldInCallKit(uuid) else { continue }
            do {
                try await callKitManager.setHeld(uuid: uuid, onHold: false)
            } catch {
                Log.callKit.failure("Could not take merged call \(uuid) off hold in CallKit", error: error)
            }
        }
    }

    /// The user hangs up during a conference: everyone is cut
    func endConference() throws {
        // Every call is hung up even if one fails (already released, refused): stopping at the
        // first error would leave the other participant on the line
        var firstError: Error?
        for call in AppEnvironment.shared.conferenceCalls {
            do {
                try sipManager.hangup(call: call)
            } catch {
                Log.sip.failure("Could not hang up conference call \(call.uuid)", error: error)
                firstError = firstError ?? error
            }
        }
        if let firstError { throw firstError }
    }
}
