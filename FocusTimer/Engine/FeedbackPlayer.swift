import AVFoundation
import Foundation
import os

/// Plays Deep's finish chime: three soft rising notes, synthesized in code.
/// It uses the ambient audio category, so it respects the silent switch and doesn't stop the user's music.
@MainActor
final class FeedbackPlayer {
    private var player: AVAudioPlayer?
    private let logger = Logger(subsystem: "com.nomad.focustimer", category: "Sound")

    func playChime() {
        if player == nil {
            player = makePlayer()
        }
        guard let player else { return }
        player.currentTime = 0
        player.play()
    }

    private func makePlayer() -> AVAudioPlayer? {
        do {
            try AVAudioSession.sharedInstance().setCategory(.ambient, options: [.mixWithOthers])
            let player = try AVAudioPlayer(data: ChimeSynth.wav())
            player.volume = 0.8
            player.prepareToPlay()
            return player
        } catch {
            logger.error("Chime unavailable: \(error.localizedDescription, privacy: .public)")
            return nil
        }
    }
}

/// Builds a short 16-bit mono WAV in memory.
enum ChimeSynth {
    static func wav(sampleRate: Int = 44_100) -> Data {
        // E5, B5 and E6, slightly staggered, each fading out like a struck bell.
        let notes: [(frequency: Double, start: Double)] = [(659.25, 0), (987.77, 0.13), (1318.51, 0.26)]
        let length = 1.5
        let count = Int(length * Double(sampleRate))
        var samples = [Int16](repeating: 0, count: count)
        for index in 0..<count {
            let t = Double(index) / Double(sampleRate)
            var value = 0.0
            for note in notes where t >= note.start {
                let local = t - note.start
                let attack = min(1, local / 0.008)
                let envelope = attack * exp(-local * 3.2)
                value += sin(2 * .pi * note.frequency * local) * envelope
                value += 0.25 * sin(2 * .pi * note.frequency * 2 * local) * envelope * exp(-local * 3)
            }
            samples[index] = Int16(max(-1, min(1, value * 0.22)) * Double(Int16.max))
        }

        var data = Data()
        let dataSize = UInt32(count * 2)
        data.append(contentsOf: Array("RIFF".utf8))
        data.appendLittleEndian(UInt32(36) + dataSize)
        data.append(contentsOf: Array("WAVE".utf8))
        data.append(contentsOf: Array("fmt ".utf8))
        data.appendLittleEndian(UInt32(16))
        data.appendLittleEndian(UInt16(1))
        data.appendLittleEndian(UInt16(1))
        data.appendLittleEndian(UInt32(sampleRate))
        data.appendLittleEndian(UInt32(sampleRate * 2))
        data.appendLittleEndian(UInt16(2))
        data.appendLittleEndian(UInt16(16))
        data.append(contentsOf: Array("data".utf8))
        data.appendLittleEndian(dataSize)
        for sample in samples {
            data.appendLittleEndian(UInt16(bitPattern: sample))
        }
        return data
    }
}

private extension Data {
    mutating func appendLittleEndian<T: FixedWidthInteger>(_ value: T) {
        Swift.withUnsafeBytes(of: value.littleEndian) { append(contentsOf: $0) }
    }
}
