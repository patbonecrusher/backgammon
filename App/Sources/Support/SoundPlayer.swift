import AVFoundation

/// Plays the game's sound effects. They are synthesised when first needed, so the app ships no audio files.
@MainActor
final class SoundPlayer {
    enum Effect: CaseIterable { case move, hit, bearOff, dice, cube, win, lose }

    var enabled = true

    private let engine = AVAudioEngine()
    private let format = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1)!
    private var players: [AVAudioPlayerNode] = []
    private var buffers: [Effect: AVAudioPCMBuffer] = [:]
    private var next = 0

    init() {
        for _ in 0..<4 {
            let player = AVAudioPlayerNode()
            engine.attach(player)
            engine.connect(player, to: engine.mainMixerNode, format: format)
            players.append(player)
        }
    }

    func play(_ effect: Effect) {
        guard enabled else { return }
        if !engine.isRunning {
            // Ambient: obeys the silent switch and plays alongside the player's music.
            try? AVAudioSession.sharedInstance().setCategory(.ambient)
            guard (try? engine.start()) != nil else { return }
        }
        let buffer = buffers[effect] ?? render(effect)
        buffers[effect] = buffer
        let player = players[next]
        next = (next + 1) % players.count
        player.scheduleBuffer(buffer, at: nil, options: .interrupts)
        player.play()
    }

    private func render(_ effect: Effect) -> AVAudioPCMBuffer {
        var seed: UInt32 = 12345
        func noise() -> Double {
            seed = seed &* 1_664_525 &+ 1_013_904_223
            return Double(seed >> 8) / Double(1 << 23) - 1
        }
        /// A short knock of wood or plastic starting at `start`.
        func clack(_ t: Double, start: Double, pitch: Double, ring: Double, gain: Double) -> Double {
            let u = t - start
            guard u >= 0 else { return 0 }
            let tone = sin(2 * .pi * pitch * u) * 0.6 + sin(2 * .pi * pitch * 2.31 * u) * 0.3
            return gain * (tone * exp(-u / ring) + noise() * 0.5 * exp(-u / 0.004))
        }
        /// A soft bell note.
        func note(_ t: Double, start: Double, pitch: Double) -> Double {
            let u = t - start
            guard u >= 0 else { return 0 }
            return (sin(2 * .pi * pitch * u) + 0.3 * sin(4 * .pi * pitch * u)) * exp(-u / 0.28) * min(u / 0.005, 1) * 0.3
        }

        let duration: Double
        let sample: (Double) -> Double
        switch effect {
        case .move: duration = 0.12; sample = { clack($0, start: 0, pitch: 720, ring: 0.016, gain: 0.7) }
        case .hit:
            // A sharp crack as the checker is struck, then a low thud as it lands on the bar.
            duration = 0.42
            sample = { clack($0, start: 0, pitch: 560, ring: 0.022, gain: 1.0) + clack($0, start: 0.012, pitch: 1450, ring: 0.008, gain: 0.5)
                + clack($0, start: 0.14, pitch: 150, ring: 0.07, gain: 1.0) + clack($0, start: 0.2, pitch: 210, ring: 0.03, gain: 0.3) }
        case .bearOff:
            // A light tick with a short bright ring, like a checker dropped in the tray.
            duration = 0.3
            sample = { clack($0, start: 0, pitch: 1250, ring: 0.014, gain: 0.5) + note($0, start: 0.01, pitch: 1568) * 0.5 * exp(-$0 / 0.07) }
        case .cube: duration = 0.3; sample = { clack($0, start: 0, pitch: 330, ring: 0.035, gain: 0.9) + clack($0, start: 0.1, pitch: 300, ring: 0.03, gain: 0.6) }
        case .dice:
            duration = 0.6
            let knocks: [(Double, Double, Double)] = [(0, 2100, 0.55), (0.05, 1700, 0.5), (0.11, 2500, 0.45), (0.16, 1900, 0.4), (0.24, 2300, 0.32), (0.31, 1800, 0.25), (0.4, 2200, 0.16), (0.47, 2000, 0.1)]
            sample = { t in knocks.reduce(0) { $0 + clack(t, start: $1.0, pitch: $1.1, ring: 0.008, gain: $1.2) } }
        case .win:
            duration = 1.2
            sample = { t in zip([0, 0.12, 0.24, 0.36], [523.25, 659.25, 783.99, 1046.5]).reduce(0) { $0 + note(t, start: $1.0, pitch: $1.1) } }
        case .lose:
            duration = 1.0
            sample = { t in zip([0, 0.18, 0.36], [392.0, 329.63, 261.63]).reduce(0) { $0 + note(t, start: $1.0, pitch: $1.1) } }
        }

        let frames = AVAudioFrameCount(duration * format.sampleRate)
        let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames)!
        buffer.frameLength = frames
        let samples = buffer.floatChannelData![0]
        for i in 0..<Int(frames) {
            let t = Double(i) / format.sampleRate
            let fadeOut = min((duration - t) / 0.01, 1)
            samples[i] = Float(max(-1, min(1, sample(t))) * fadeOut)
        }
        return buffer
    }
}
