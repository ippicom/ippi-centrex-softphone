//
//  VoicemailPlayer.swift
//  ippi Centrex Softphone
//

import AVFoundation
import UIKit

/// The part of the shared audio session the player uses (faked in tests)
protocol VoicemailAudioSession {
    func activateForPlayback() throws
    func deactivate()
    func setSpeaker(_ enabled: Bool)
    func setProximityMonitoring(_ enabled: Bool)
}

/// AVAudioSession is shared with the ringtone (RingtonePlayer) and calls (linphone, CallKit)
struct SystemVoicemailAudioSession: VoicemailAudioSession {
    /// playAndRecord routes to the earpiece; the speaker is an override
    func activateForPlayback() throws {
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playAndRecord, mode: .default, options: [.allowBluetoothHFP])
        try session.setActive(true)
    }

    func deactivate() {
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    func setSpeaker(_ enabled: Bool) {
        try? AVAudioSession.sharedInstance().overrideOutputAudioPort(enabled ? .speaker : .none)
    }

    /// The screen turns off against the cheek, so it cannot tap "Rappeler"
    func setProximityMonitoring(_ enabled: Bool) {
        UIDevice.current.isProximityMonitoringEnabled = enabled
    }
}

/// Plays a voicemail from memory (never from a file). Earpiece by default, speaker on demand.
/// It only releases the audio session it took itself, and a call stops it without touching
/// the session (the ringtone or the call owns it then).
@Observable
final class VoicemailPlayer: NSObject, AVAudioPlayerDelegate {
    private(set) var playingID: String?
    private(set) var isPlaying = false
    /// 0…1
    private(set) var progress: Double = 0
    private(set) var duration: TimeInterval = 0

    var usesSpeaker = false {
        didSet { applyRoute() }
    }

    @ObservationIgnored private let audioSession: any VoicemailAudioSession
    @ObservationIgnored private var player: AVAudioPlayer?
    @ObservationIgnored private var progressTask: Task<Void, Never>?
    /// The player activated the session and has not released it yet
    @ObservationIgnored private var ownsSession = false

    init(audioSession: any VoicemailAudioSession = SystemVoicemailAudioSession()) {
        self.audioSession = audioSession
        super.init()
    }

    func play(_ audio: Data, id: String) throws {
        stop()
        let player = try AVAudioPlayer(data: audio)
        player.delegate = self
        guard player.prepareToPlay() else {
            throw CentrexAPIError.invalidResponse
        }
        try audioSession.activateForPlayback()
        ownsSession = true
        self.player = player
        playingID = id
        duration = player.duration
        applyRoute()
        player.play()
        isPlaying = true
        startProgressUpdates()
    }

    func togglePause() {
        guard let player else { return }
        if player.isPlaying {
            player.pause()
            isPlaying = false
        } else {
            player.play()
            isPlaying = true
        }
    }

    /// Move to a point of the message (0…1), from the progress bar
    func seek(to fraction: Double) {
        guard let player, player.duration > 0 else { return }
        let clamped = min(max(fraction, 0), 1)
        player.currentTime = clamped * player.duration
        progress = clamped
    }

    /// Stop and release the audio session if the player took it
    func stop() {
        endPlayback()
        guard ownsSession else { return }
        ownsSession = false
        audioSession.setSpeaker(false)
        audioSession.deactivate()
    }

    /// A call starts: stop playback but leave the session to the ringtone and the call
    func interruptForCall() {
        endPlayback()
        ownsSession = false
    }

    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        Task { @MainActor in
            guard self.player === player else { return }
            self.stop()
        }
    }

    // MARK: - Private

    private func endPlayback() {
        progressTask?.cancel()
        progressTask = nil
        player?.stop()
        player = nil
        playingID = nil
        isPlaying = false
        progress = 0
        duration = 0
        audioSession.setProximityMonitoring(false)
    }

    /// Route and proximity sensor follow the speaker choice, only while playing
    private func applyRoute() {
        guard player != nil else { return }
        audioSession.setSpeaker(usesSpeaker)
        audioSession.setProximityMonitoring(!usesSpeaker)
    }

    private func startProgressUpdates() {
        progressTask = Task { [weak self] in
            while !Task.isCancelled {
                guard let self, let player = self.player, player.duration > 0 else { return }
                self.progress = min(player.currentTime / player.duration, 1)
                try? await Task.sleep(for: .milliseconds(200))
            }
        }
    }
}
