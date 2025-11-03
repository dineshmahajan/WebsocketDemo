import Foundation
import AVFoundation

/// Plays incoming PCM16LE @16kHz mono chunks smoothly using a player node.
final class AudioPlayer {
    private let engine = AVAudioEngine()
    private let player = AVAudioPlayerNode()
    private let sampleRate: Double = 16000
    private var isRunning = false
    private let queue = DispatchQueue(label: "AudioPlayer.queue")

    init() {
        engine.attach(player)
        let clientFormat = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: sampleRate, channels: 1, interleaved: false)!
        engine.connect(player, to: engine.mainMixerNode, format: clientFormat)
    }

    func start() throws {
        guard !isRunning else { return }
        try engine.start()
        player.play()
        isRunning = true
    }

    func stop() {
        guard isRunning else { return }
        player.stop()
        engine.stop()
        isRunning = false
    }

    func playChunk(_ data: Data) {
        queue.async { [weak self] in
            guard let self = self else { return }
            let frameCount = data.count / 2
            guard frameCount > 0 else { return }
            let format = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: self.sampleRate, channels: 1, interleaved: false)!
            guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(frameCount)) else { return }
            buffer.frameLength = AVAudioFrameCount(frameCount)
            let floats = buffer.floatChannelData![0]
            data.withUnsafeBytes { raw in
                let ptr = raw.bindMemory(to: Int16.self)
                for i in 0..<frameCount {
                    let v = Int16(littleEndian: ptr[i])
                    floats[i] = Float(v) / Float(Int16.max)
                }
            }
            self.player.scheduleBuffer(buffer, at: nil, options: [], completionHandler: nil)
        }
    }
}
