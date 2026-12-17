//
//  VoicemailPlayerSessionTests.swift
//  ippi Centrex SoftphoneTests
//

import Foundation
import Testing
@testable import ippi_Centrex_Softphone

/// Records what the player does to the shared audio session
@MainActor
final class FakeVoicemailAudioSession: VoicemailAudioSession {
    private(set) var activations = 0
    private(set) var deactivations = 0
    private(set) var speakerOverrides: [Bool] = []
    private(set) var proximityMonitoring = false

    func activateForPlayback() throws { activations += 1 }
    func deactivate() { deactivations += 1 }
    func setSpeaker(_ enabled: Bool) { speakerOverrides.append(enabled) }
    func setProximityMonitoring(_ enabled: Bool) { proximityMonitoring = enabled }
}

/// The audio session is shared with the ringtone and calls: the player must only release
/// what it took, and a call must stop playback without touching the session
@MainActor
struct VoicemailPlayerSessionTests {
    private let audio = VoicemailPlayerTests.silentWAV()

    @Test func stoppingWhenNothingPlaysLeavesTheSessionAlone() {
        let session = FakeVoicemailAudioSession()
        let player = VoicemailPlayer(audioSession: session)

        player.stop()

        #expect(session.deactivations == 0)
        #expect(session.speakerOverrides.isEmpty)
    }

    @Test func stoppingReleasesTheSessionThePlayerTook() throws {
        let session = FakeVoicemailAudioSession()
        let player = VoicemailPlayer(audioSession: session)
        player.usesSpeaker = true

        try player.play(audio, id: "1")
        player.stop()

        #expect(session.activations == 1)
        #expect(session.deactivations == 1)
        #expect(session.speakerOverrides.last == false)
    }

    @Test func aCallStopsPlaybackWithoutReleasingTheSession() throws {
        let session = FakeVoicemailAudioSession()
        let player = VoicemailPlayer(audioSession: session)

        try player.play(audio, id: "1")
        player.interruptForCall()

        #expect(player.playingID == nil)
        #expect(session.deactivations == 0)
        player.stop()
        #expect(session.deactivations == 0)
    }

    @Test func speakerChangesOnlyApplyWhilePlaying() throws {
        let session = FakeVoicemailAudioSession()
        let player = VoicemailPlayer(audioSession: session)

        player.usesSpeaker = true
        #expect(session.speakerOverrides.isEmpty)

        try player.play(audio, id: "1")
        #expect(session.speakerOverrides.last == true)
    }

    /// Earpiece playback: the screen must turn off against the cheek (no accidental call-back)
    @Test func proximitySensorIsOnOnlyForEarpiecePlayback() throws {
        let session = FakeVoicemailAudioSession()
        let player = VoicemailPlayer(audioSession: session)

        try player.play(audio, id: "1")
        #expect(session.proximityMonitoring)

        player.usesSpeaker = true
        #expect(!session.proximityMonitoring)

        player.usesSpeaker = false
        #expect(session.proximityMonitoring)

        player.stop()
        #expect(!session.proximityMonitoring)
    }
}
