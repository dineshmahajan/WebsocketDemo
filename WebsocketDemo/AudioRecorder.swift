import Foundation
import AVFoundation

/// Captures mic, converts to 16kHz mono float32, accumulates exactly 16000 samples, and outputs PCM16LE Data (32000 bytes)
final class AudioRecorder {
    private let engine = AVAudioEngine()
    private let inputNode: AVAudioInputNode
    private var isRunning = false

    private let targetSampleRate: Double = 16000
    private let samplesPerChunk = 8000 // 1 second chunks @16kHz
    private let tapBufferSize: AVAudioFrameCount = 1024

    private var sampleAccumulator = [Float]()

    var onChunkCaptured: ((Data)->Void)?

    init() {
        self.inputNode = engine.inputNode
    }

    func start() throws {
        guard !isRunning else { return }
        let inputFormat = inputNode.inputFormat(forBus: 0) // hardware format

        guard let targetFormat = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: targetSampleRate, channels: 1, interleaved: false) else {
            throw NSError(domain: "AudioRecorder", code: -1, userInfo: [NSLocalizedDescriptionKey: "Failed to create target format"])
        }

        guard let converter = AVAudioConverter(from: inputFormat, to: targetFormat) else {
            throw NSError(domain: "AudioRecorder", code: -2, userInfo: [NSLocalizedDescriptionKey: "Failed to create converter"])
        }

        sampleAccumulator.removeAll(keepingCapacity: true)

        inputNode.installTap(onBus: 0, bufferSize: tapBufferSize, format: inputFormat) { [weak self] buffer, _ in
            guard let self = self else { return }
            let capacity = AVAudioFrameCount(max(1024, buffer.frameLength))
            guard let converted = AVAudioPCMBuffer(pcmFormat: targetFormat, frameCapacity: capacity) else { return }

            var error: NSError?
            let inputBlock: AVAudioConverterInputBlock = { _, outStatus in
                outStatus.pointee = .haveData
                return buffer
            }

            let status = converter.convert(to: converted, error: &error, withInputFrom: inputBlock)
            if status == .haveData || status == .inputRanDry {
                let fptr = converted.floatChannelData![0]
                let cnt = Int(converted.frameLength)
                for i in 0..<cnt {
                    self.sampleAccumulator.append(fptr[i])
                }

                // Emit 16000-sample chunks
                while self.sampleAccumulator.count >= self.samplesPerChunk {
                    let chunkSamples = Array(self.sampleAccumulator.prefix(self.samplesPerChunk))
                    self.sampleAccumulator.removeFirst(self.samplesPerChunk)
                    let data = self.pcm16Data(fromFloat32Array: chunkSamples)
                    DispatchQueue.main.async {
                        self.onChunkCaptured?(data)
                    }
                }
            } else if let e = error {
                print("converter error: \(e)")
            }
        }

        try engine.start()
        isRunning = true
    }

    func stop() {
        guard isRunning else { return }
        inputNode.removeTap(onBus: 0)
        engine.stop()
        isRunning = false
    }

    private func pcm16Data(fromFloat32Array samples: [Float]) -> Data {
        var data = Data(capacity: samples.count * 2)
        for s in samples {
            let clamped = max(-1.0, min(1.0, s))
            var sample = Int16(clamped * Float(Int16.max)).littleEndian
            data.append(UnsafeBufferPointer(start: &sample, count: 1))
        }
        return data
    }
}
