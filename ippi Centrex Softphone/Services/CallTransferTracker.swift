//
//  CallTransferTracker.swift
//  ippi Centrex Softphone
//

import Foundation

/// Progress of a transfer as the other side reports it (NOTIFY of our REFER)
enum CallTransferState: Equatable {
    case inProgress
    case succeeded
    case failed
}

/// Remembers the transfers and the "Transfert accompagné" consultation in progress, and says what to
/// do when they end (spec 9.2, 9.3). Pure: CallService performs the actions.
struct CallTransferTracker {
    enum Action: Equatable {
        case hangUp(UUID)
        case resume(UUID)
        case notify(CallNotice)
    }

    private enum Transfer {
        case blind
        case attended(destination: UUID)
    }

    private struct Consultation {
        let held: UUID
        let call: UUID
        var answered = false
    }

    private var transfers: [UUID: Transfer] = [:]
    private var consultation: Consultation?

    mutating func blindTransferStarted(call: UUID) {
        transfers[call] = .blind
    }

    /// "Mettre en relation": the consultation becomes a transfer, its end no longer resumes anything
    mutating func attendedTransferStarted(transferred: UUID, destination: UUID) {
        transfers[transferred] = .attended(destination: destination)
        consultation = nil
    }

    mutating func consultationStarted(held: UUID, consultation call: UUID) {
        consultation = Consultation(held: held, call: call)
    }

    /// Accepted: our legs end on the iPhone if the server has not ended them already.
    /// Failed blind transfer: Asterisk has already taken the transferee and hung it up, so our
    /// leg is hung up too and the user is told. Failed attended transfer: both calls stay.
    mutating func transferStateChanged(call: UUID, state: CallTransferState) -> [Action] {
        guard let transfer = transfers[call] else { return [] }
        switch state {
        case .inProgress:
            return []
        case .failed:
            transfers[call] = nil
            switch transfer {
            case .blind:
                return [.hangUp(call), .notify(.transferFailedCallEnded)]
            case .attended:
                return [.notify(.transferFailed)]
            }
        case .succeeded:
            transfers[call] = nil
            switch transfer {
            case .blind:
                return [.hangUp(call)]
            case .attended(let destination):
                return [.hangUp(call), .hangUp(destination)]
            }
        }
    }

    /// The consultation call could not even be placed (CallKit start refused, registration lost…):
    /// no call will ever end, so the held call is resumed now
    mutating func callFailedToStart(_ uuid: UUID) -> [Action] {
        guard let current = consultation, current.call == uuid else { return [] }
        consultation = nil
        return [.resume(current.held), .notify(.callFailed)]
    }

    /// A consultation call that ends before being answered (destination unreachable, busy,
    /// cancelled) gives the floor back to the held call
    mutating func callStateChanged(_ call: VoIPCall) -> [Action] {
        let ended = call.state == .ended || call.state == .error
        if ended {
            transfers[call.uuid] = nil
        }
        guard var current = consultation else { return [] }
        if call.uuid == current.call {
            if call.state.isActive {
                current.answered = true
                consultation = current
            } else if ended {
                consultation = nil
                return current.answered ? [] : [.resume(current.held)]
            }
        } else if call.uuid == current.held, ended {
            consultation = nil
        }
        return []
    }
}
