import AVFoundation

/// 効果音。音声ファイルは持たず、短い波形を合成して鳴らす。
/// `.ambient` なので消音スイッチに従い、ほかの音楽を止めない。
@MainActor
final class SoundPlayer {
    enum Effect: CaseIterable { case select, miss, stamp, solve }

    static let shared = SoundPlayer()

    private let engine = AVAudioEngine()
    private let player = AVAudioPlayerNode()
    private var buffers: [Effect: AVAudioPCMBuffer] = [:]
    private var prepared = false

    private init() {}

    func play(_ effect: Effect) {
        guard UserDefaults.standard.bool(forKey: SettingsKey.sound) else { return }
        prepare()
        if !engine.isRunning { try? engine.start() }
        guard engine.isRunning, let buffer = buffers[effect] else { return }
        player.scheduleBuffer(buffer, at: nil, options: .interrupts)
        if !player.isPlaying { player.play() }
    }

    private func prepare() {
        guard !prepared else { return }
        prepared = true
        try? AVAudioSession.sharedInstance().setCategory(.ambient)
        let format = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1)!
        engine.attach(player)
        engine.connect(player, to: engine.mainMixerNode, format: format)
        for e in Effect.allCases { buffers[e] = Self.buffer(e, format: format) }
    }

    /// (開始秒, 長さ, 周波数の始まり, 終わり, 音量)
    static func tones(_ effect: Effect) -> [(Double, Double, Double, Double, Double)] {
        switch effect {
        case .select: return [(0, 0.07, 620, 520, 0.18)]
        case .miss: return [(0, 0.26, 170, 95, 0.30)]
        case .stamp: return [(0, 0.16, 120, 60, 0.55), (0, 0.04, 900, 300, 0.12)]
        case .solve: return [(0, 0.22, 660, 660, 0.20), (0.12, 0.36, 990, 990, 0.20), (0.24, 0.45, 1320, 1320, 0.14)]
        }
    }

    private static func buffer(_ effect: Effect, format: AVAudioFormat) -> AVAudioPCMBuffer? {
        let rate = format.sampleRate
        let tones = tones(effect)
        let length = tones.map { $0.0 + $0.1 }.max() ?? 0.1
        let frames = AVAudioFrameCount(length * rate)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames),
              let out = buffer.floatChannelData?[0] else { return nil }
        buffer.frameLength = frames
        for i in 0..<Int(frames) { out[i] = 0 }
        for (start, duration, from, to, volume) in tones {
            let first = Int(start * rate), count = Int(duration * rate)
            var phase = 0.0
            for i in 0..<count where first + i < Int(frames) {
                let t = Double(i) / Double(count)
                phase += 2 * .pi * (from + (to - from) * t) / rate
                // 立ち上がり 5ms、あとは減衰（クリック音を防ぐ）
                let envelope = min(1, Double(i) / (rate * 0.005)) * pow(1 - t, 2)
                out[first + i] += Float(sin(phase) * envelope * volume)
            }
        }
        return buffer
    }
}
