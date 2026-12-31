import AudioToolbox
import BakbakCore
import os

/// Records the default microphone as 16 kHz mono, in memory only. The microphone is on only while recording.
final class Recorder {
    private let control = DispatchQueue(label: "recorder.control", qos: .userInteractive)
    private let callbacks = DispatchQueue(label: "recorder.audio", qos: .userInteractive)
    private var queue: AudioQueueRef?
    private var samples: [Float] = [] // touched on `callbacks` only

    /// `onStart` gets the time from this call to the first audio, in ms.
    func start(onStart: @escaping (Double) -> Void, onFailure: @escaping (String) -> Void) {
        let asked = ProcessInfo.processInfo.systemUptime
        control.async { [self] in
            _ = close() // in case an earlier recording is still finishing
            var format = AudioStreamBasicDescription(
                mSampleRate: SpeechModel.sampleRate, mFormatID: kAudioFormatLinearPCM,
                mFormatFlags: kAudioFormatFlagIsFloat | kAudioFormatFlagIsPacked,
                mBytesPerPacket: 4, mFramesPerPacket: 1, mBytesPerFrame: 4, mChannelsPerFrame: 1, mBitsPerChannel: 32,
                mReserved: 0)
            var first = true
            var newQueue: AudioQueueRef?
            var status = AudioQueueNewInputWithDispatchQueue(&newQueue, &format, 0, callbacks) { [self] queue, buffer, _, _, _ in
                if first {
                    first = false
                    onStart((ProcessInfo.processInfo.systemUptime - asked) * 1000)
                }
                let count = Int(buffer.pointee.mAudioDataByteSize) / 4
                let data = buffer.pointee.mAudioData.assumingMemoryBound(to: Float.self)
                samples.append(contentsOf: UnsafeBufferPointer(start: data, count: count))
                AudioQueueEnqueueBuffer(queue, buffer, 0, nil) // fails harmlessly once stopped
            }
            guard status == noErr, let newQueue else { return onFailure("Can't open the microphone (\(status))") }
            for _ in 0..<4 {
                var buffer: AudioQueueBufferRef?
                AudioQueueAllocateBuffer(newQueue, UInt32(SpeechModel.sampleRate * 0.03) * 4, &buffer)
                if let buffer { AudioQueueEnqueueBuffer(newQueue, buffer, 0, nil) }
            }
            status = AudioQueueStart(newQueue, nil)
            guard status == noErr else {
                AudioQueueDispose(newQueue, true)
                return onFailure("Can't start the microphone (\(status))")
            }
            queue = newQueue
        }
    }

    /// Keeps listening briefly, because people release the key on their last syllable.
    func finish(_ completion: @escaping ([Float]) -> Void) {
        control.asyncAfter(deadline: .now() + 0.12) { [self] in completion(close()) }
    }

    func discard() { control.async { [self] in _ = close() } }

    private func close() -> [Float] {
        if let queue {
            AudioQueueStop(queue, true)
            AudioQueueDispose(queue, true)
        }
        queue = nil
        return callbacks.sync {
            defer { samples = [] }
            return samples
        }
    }
}
