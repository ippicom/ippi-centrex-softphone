//
//  VoicemailPlayerTests.swift
//  ippi Centrex SoftphoneTests
//

import Foundation
import Testing
@testable import ippi_Centrex_Softphone

@MainActor
struct VoicemailPlayerTests {
    /// One second of silence in the API's format: WAV PCM 8 kHz mono 16 bits
    static func silentWAV(seconds: Int = 1) -> Data {
        let sampleRate: UInt32 = 8000
        let dataSize = UInt32(seconds) * sampleRate * 2
        var data = Data()
        func append<T>(_ value: T) { withUnsafeBytes(of: value) { data.append(contentsOf: $0) } }
        data.append(contentsOf: Array("RIFF".utf8)); append(UInt32(36 + dataSize).littleEndian)
        data.append(contentsOf: Array("WAVE".utf8)); data.append(contentsOf: Array("fmt ".utf8))
        append(UInt32(16).littleEndian); append(UInt16(1).littleEndian); append(UInt16(1).littleEndian)
        append(sampleRate.littleEndian); append((sampleRate * 2).littleEndian)
        append(UInt16(2).littleEndian); append(UInt16(16).littleEndian)
        data.append(contentsOf: Array("data".utf8)); append(dataSize.littleEndian)
        data.append(Data(count: Int(dataSize)))
        return data
    }

    @Test func playsFromMemoryThenStops() throws {
        let player = VoicemailPlayer()
        try player.play(Self.silentWAV(), id: "1195")

        #expect(player.playingID == "1195")
        #expect(player.isPlaying)
        #expect(abs(player.duration - 1) < 0.05)

        player.togglePause()
        #expect(!player.isPlaying)
        #expect(player.playingID == "1195")

        player.stop()
        #expect(player.playingID == nil)
        #expect(player.progress == 0)
    }

    @Test func invalidAudioThrows() {
        let player = VoicemailPlayer()
        #expect(throws: (any Error).self) {
            try player.play(Data("not audio".utf8), id: "1")
        }
        #expect(player.playingID == nil)
    }
}
