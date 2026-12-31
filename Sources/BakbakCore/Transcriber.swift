import Foundation
import os

public enum Language: String, CaseIterable {
    case automatic, english, hindi

    public var title: String {
        switch self {
        case .automatic: "Automatic"
        case .english: "English only"
        case .hindi: "Hindi and Hinglish only"
        }
    }
}

enum Pack: String {
    case english = "en-ru-uk"
    case hindi = "hi-mr-ur"

    /// "hi" keeps many English words in Latin letters. "hi-Deva" would write everything in Devanagari.
    var code: String { self == .english ? "en" : "hi" }
}

/// The Hindi pack writes Hindi in Devanagari but plain English in Latin letters, which tells us what was spoken.
/// On 20 real clips this was right every time. TinyASR's own language detector got 15.
func isHindi(_ hindiPackText: String) -> Bool {
    hindiPackText.unicodeScalars.contains { (0x0900...0x097F).contains($0.value) }
}

/// Chooses between the packs when the Hindi pack's first try found no Hindi. Hindi from a retry fills in
/// when the English pack heard nothing, but it must not replace real English: "Me too" can come back as "मी तो".
/// The exception is a short "Maybe...", which is usually "मैं भी".
func choose(hindi: String, english: String) -> String {
    let heard = words(english)
    if isHindi(hindi) && heard.first == "maybe" && heard.count < 3 { return hindi }
    // The English pack often ends short phrases with "...". If both packs heard the same words, avoid that.
    if english.hasSuffix("...") && words(hindi) == heard { return hindi }
    return english.isEmpty ? hindi : english
}

private func words(_ text: String) -> [Substring] {
    text.lowercased().split { !$0.isLetter && !$0.isNumber }
}

/// Runs all model work on one background queue, with one language pack in memory at a time.
public final class Transcriber {
    private let queue = DispatchQueue(label: "transcriber", qos: .userInitiated)
    private let folder: String
    private let log = Logger(subsystem: "local.bakbak", category: "language") // never log what was said
    // Touched on `queue` only.
    private var loaded: (pack: Pack, model: SpeechModel)?
    private var language = Language.automatic

    public init(modelFolder: String) { folder = modelFolder }

    /// `completion` gets nil on success, or the reason it failed.
    public func setLanguage(_ language: Language, completion: @escaping (String?) -> Void) {
        queue.async { [self] in
            self.language = language
            do {
                _ = try model(for: language == .english ? .english : .hindi)
                completion(nil)
            } catch {
                completion(error.localizedDescription)
            }
        }
    }

    /// The result is nil for silence, and "" when there was sound but no recognisable speech.
    public func transcribe(_ audio: [Float], hints: [String] = [], completion: @escaping (Result<String?, Error>) -> Void) {
        queue.async { [self] in
            if isSilent(audio) { return completion(.success(nil)) }
            completion(Result { try text(for: audio, hints) })
            // Be ready for the next dictation. This happens after the text is delivered, so nobody waits for it.
            if language == .automatic { _ = try? model(for: .hindi) }
        }
    }

    private func text(for audio: [Float], _ hints: [String]) throws -> String {
        if language == .english { return try run(.english, audio, hints) }
        var hindi = try run(.hindi, audio, hints)
        if isHindi(hindi) { return hindi }
        log.notice("Hindi pack: \(hindi.isEmpty ? "nothing" : "Latin letters only", privacy: .public)")
        // The pack sometimes misses a short phrase only because of where its 40 ms steps fall, so move them.
        for skipped in [320, 640] where hindi.isEmpty && audio.count > skipped { // 20 and 40 ms
            hindi = try run(.hindi, Array(audio.dropFirst(skipped)), hints)
        }
        if language == .hindi { return hindi }
        return choose(hindi: hindi, english: try run(.english, audio, hints))
    }

    private func run(_ pack: Pack, _ audio: [Float], _ hints: [String]) throws -> String {
        // Without a pause at the end, the English pack often ends short phrases with "..." instead of a full stop.
        let pause = pack == .english ? [Float](repeating: 0, count: 16_000) : []
        return try model(for: pack).transcribe(audio + pause, language: pack.code, hints: hints)
    }

    private func model(for pack: Pack) throws -> SpeechModel {
        if let loaded, loaded.pack == pack { return loaded.model }
        loaded = nil // free the old pack first, so two are never in memory together
        let model = try SpeechModel(packPath: "\(folder)/\(pack.rawValue).tzf", vadPath: "\(folder)/silero_vad.onnx")
        loaded = (pack, model)
        return model
    }
}
