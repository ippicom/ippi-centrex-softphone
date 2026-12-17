//
//  SIPManager+Conference.swift
//  ippi Centrex Softphone
//

import Foundation
import linphonesw

// MARK: - Local Conference (spec 9.4)

extension SIPManager {
    /// "Fusionner": an audio conference mixed on the iPhone with both calls. liblinphone resumes
    /// the held call; when a participant leaves, the other one goes back to a simple call.
    func mergeIntoConference(_ calls: [VoIPCall]) throws {
        guard let core else { throw SIPError.notInitialized }
        let participants = calls.compactMap { linphoneCall(for: $0.uuid) }
        guard participants.count >= 2, participants.count == calls.count else {
            throw SIPError.callNotFound
        }
        Log.sip.call("Merging \(participants.count) calls into a local conference")

        let params = try core.createConferenceParams(conference: nil)
        params.audioEnabled = true
        params.videoEnabled = false
        params.localParticipantEnabled = true
        params.oneParticipantConferenceEnabled = false
        let conference = try core.createConferenceWithParams(params: params)
        localConference = conference
        do {
            try conference.addParticipants(calls: participants)
        } catch {
            // liblinphone reports a failure when it can't "redirect" the local participant
            // (it has no session of its own), although every call did join: only a call left
            // outside the conference is a real failure
            guard participants.allSatisfy({ $0.conference?.getCobject == conference.getCobject }) else {
                // A call stayed outside: show the calls as they really are (a call may have
                // joined), and forget the conference if nobody is left in it
                let joined = participants.filter { $0.conference?.getCobject == conference.getCobject }.count
                Log.sip.failure("Merge failed: \(joined) of \(participants.count) calls joined the conference", error: error)
                if joined == 0 {
                    localConference = nil
                    _ = conference.terminate()
                }
                refreshConferenceMembership()
                throw error
            }
            Log.sip.warning("addParticipants reported an error but every call joined the conference")
        }
        // addParticipants only guarantees the local user joins when a call is running
        _ = conference.enter()
    }

    /// Asks liblinphone, not the last published state: CallKit can act on a call right after a
    /// merge, before its state callbacks have reached the app
    func isInConference(callID: UUID) -> Bool {
        linphoneCall(for: callID)?.conference != nil
    }

    /// CallKit holds the conference as a whole (e.g. a GSM call answered with "Hold & Accept"):
    /// the user leaves the mix and the two participants keep talking together
    func setConferenceHeld(_ held: Bool) {
        guard let conference = localConference else { return }
        Log.sip.call("Conference \(held ? "left" : "entered") by the user")
        _ = held ? conference.leave() : conference.enter()
    }

    /// Created, emptied or ended: tell the app which calls are in it
    func handleConferenceStateChanged(_ conference: Conference, state: Conference.State) {
        Log.sip.call("Conference state: \(state)")
        switch state {
        case .CreationFailed, .Terminated, .Deleted:
            if localConference === conference {
                localConference = nil
            }
        default:
            break
        }
        refreshConferenceMembership()
    }
}
