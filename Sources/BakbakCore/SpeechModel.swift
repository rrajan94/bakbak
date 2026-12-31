import CTinyASR
import Foundation

public struct SpeechError: LocalizedError {
    let message: String
    public var errorDescription: String? { message }
}

/// One TinyASR language pack held in memory. Not thread-safe: use it from one queue.
public final class SpeechModel {
    public static let sampleRate = 16_000.0
    private let models: OpaquePointer

    public init(packPath: String, vadPath: String, threads: UInt32 = performanceCores()) throws {
        var err = [CChar](repeating: 0, count: 512)
        guard let models = tinyasr_load_file(packPath, vadPath, &err, err.count) else {
            throw SpeechError(message: String(cString: err))
        }
        self.models = models
        tinyasr_set_threads(models, threads)
    }

    deinit { tinyasr_free(models) }

    /// `audio`: 16 kHz mono samples. `hints`: names and unusual words to listen for; TinyASR skips common words and uses
    /// at most 32. Returns "" when there is no speech.
    public func transcribe(_ audio: [Float], language: String, hints: [String] = []) throws -> String {
        struct Word: Decodable {
            let text: String
            let join: Bool? // true: no space before this word
        }
        var err = [CChar](repeating: 0, count: 512)
        guard let file = tinyasr_file_new(models, language, 0, &err, err.count) else {
            throw SpeechError(message: String(cString: err))
        }
        defer { tinyasr_file_free(file) }
        if !hints.isEmpty {
            // The dashes stop TinyASR from pairing unrelated neighbours. 0.7 is gentle: from 1.5 up, it started to put
            // hinted words where nobody had said them.
            tinyasr_file_set_context(file, hints.joined(separator: " - "), nil, nil, 0.7)
        }
        tinyasr_file_push(file, audio, audio.count)
        tinyasr_file_finish(file)
        var text = ""
        while let json = tinyasr_file_next(file) {
            for word in try JSONDecoder().decode([Word].self, from: Data(String(cString: json).utf8)) {
                if !text.isEmpty && word.join != true { text += " " }
                text += word.text
            }
        }
        return text
    }

    public static func performanceCores() -> UInt32 {
        var count: Int32 = 1
        var size = MemoryLayout<Int32>.size
        sysctlbyname("hw.perflevel0.physicalcpu", &count, &size, nil, 0)
        return UInt32(max(count, 1))
    }
}
