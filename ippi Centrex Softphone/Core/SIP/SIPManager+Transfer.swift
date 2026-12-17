//
//  SIPManager+Transfer.swift
//  ippi Centrex Softphone
//

import Foundation
import linphonesw

// MARK: - Transfers (spec 9.2, 9.3)

extension SIPManager {
    /// "Mettre en relation": the held call's party is put through to the other call's party
    /// (REFER with Replaces). The server then ends both of our calls.
    func attendedTransfer(call: VoIPCall, to destination: VoIPCall) throws {
        Log.sip.call("Attended transfer of \(call.uuid) to \(destination.uuid)")
        guard let transferred = linphoneCall(for: call.uuid),
              let target = linphoneCall(for: destination.uuid) else {
            throw SIPError.callNotFound
        }
        try transferred.transferToAnother(dest: target)
    }

    /// Progress of the new call at the other side, reported by NOTIFY
    func handleTransferStateChanged(_ transferred: Call, state: Call.State) {
        guard let uuid = callUUID(for: transferred) else { return }
        let mapped: CallTransferState
        switch state {
        case .OutgoingInit, .OutgoingProgress, .OutgoingRinging:
            mapped = .inProgress
        case .Connected, .StreamsRunning:
            mapped = .succeeded
        case .Error:
            mapped = .failed
        default:
            return
        }
        Log.sip.call("Transfer of \(uuid): \(state)")
        onTransferStateChanged?(uuid, mapped)
    }
}
