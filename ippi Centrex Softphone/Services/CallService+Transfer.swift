//
//  CallService+Transfer.swift
//  ippi Centrex Softphone
//

import Foundation

// MARK: - Transfers (spec 9.2, 9.3)

extension CallService {
    /// "Transfert direct": REFER the call in front to the destination. Accepted, the call ends
    /// here; refused, it stays and the user is told.
    func blindTransfer(to destination: String) throws {
        guard let call = AppEnvironment.shared.currentCall else { throw SIPError.callNotFound }
        Log.general.call("Blind transfer of \(call.uuid)")
        try sipManager.transfer(call: call, to: destination)
        transferTracker.blindTransferStarted(call: call.uuid)
    }

    /// "Transfert accompagné": hold the call in front, then call the destination. A destination that
    /// does not answer gives the floor back to the held call.
    func callFirst(_ destination: String) async throws {
        guard let held = AppEnvironment.shared.currentCall else { throw SIPError.callNotFound }
        if held.state != .paused {
            try await holdCall(uuid: held.uuid)
        }
        // Tracked before dialing: through CallKit, the call can fail before dial returns
        let consultation = UUID()
        transferTracker.consultationStarted(held: held.uuid, consultation: consultation)
        do {
            try await dial(destination, uuid: consultation)
        } catch {
            consultationFailedToStart(consultation)
            throw error
        }
    }

    /// The consultation call was never placed: resume the held call and tell the user
    func consultationFailedToStart(_ uuid: UUID) {
        perform(transferTracker.callFailedToStart(uuid))
    }

    /// "Mettre en relation": put the held call's party through to the active call's party
    func connectCalls() throws {
        let environment = AppEnvironment.shared
        guard let pair = CallActions(calls: environment.activeCalls).connectPair,
              let transferred = environment.call(for: pair.transferred),
              let destination = environment.call(for: pair.destination) else {
            throw SIPError.callNotFound
        }
        try sipManager.attendedTransfer(call: transferred, to: destination)
        transferTracker.attendedTransferStarted(transferred: pair.transferred, destination: pair.destination)
    }

    func handleTransferStateChanged(callID: UUID, state: CallTransferState) {
        perform(transferTracker.transferStateChanged(call: callID, state: state))
    }

    /// Every call state change goes through the tracker (consultation that fails, transferred
    /// call ended by the server)
    func trackCallStateChange(_ call: VoIPCall) {
        perform(transferTracker.callStateChanged(call))
    }

    /// The other side transferred us: liblinphone already calls the new destination. CallKit is
    /// told about this outgoing call so that it keeps the audio session when the first call ends.
    func declareCallCreatedByTransfer(_ call: VoIPCall) {
        Log.callKit.call("Declaring call \(call.uuid) placed after a transfer")
        callsCreatedByTransfer.insert(call.uuid)
        Task {
            do {
                try await callKitManager.startOutgoingCall(uuid: call.uuid, handle: call.cleanPhoneNumber)
            } catch {
                callsCreatedByTransfer.remove(call.uuid)
                Log.callKit.failure("CallKit refused the call placed after a transfer", error: error)
            }
        }
    }

    private func perform(_ actions: [CallTransferTracker.Action]) {
        let environment = AppEnvironment.shared
        for action in actions {
            switch action {
            case .hangUp(let uuid):
                guard let call = environment.call(for: uuid) else { continue }
                Log.general.call("Transfer done, hanging up \(uuid)")
                try? sipManager.hangup(call: call)
            case .resume(let uuid):
                // Not "is paused": the hold asked by "Transfert accompagné" may not be reported yet
                guard environment.call(for: uuid)?.state.isActive == true else { continue }
                Log.general.call("Consultation ended unanswered, resuming \(uuid)")
                Task { try? await self.resumeCall(uuid: uuid) }
            case .notify(.transferFailedCallEnded) where environment.activeCallCount <= 1:
                // The call screen closes with the call: show it on the main screen
                environment.endedCallNotice = .transferFailedCallEnded
            case .notify(let notice):
                environment.callNotice = notice
            }
        }
    }
}
