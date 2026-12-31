import BakbakCore
import Foundation

/// Keeps one language pack loaded, and runs all model work on one background queue.
final class Transcriber {
    private let queue = DispatchQueue(label: "transcriber", qos: .userInitiated)
    private var model: SpeechModel? // touched on `queue` only
    private var language = Language.english

    /// `completion` gets nil on success, or the reason it failed.
    func load(_ language: Language, completion: @escaping (String?) -> Void) {
        queue.async { [self] in
            model = nil // free the old pack first, so two are never in memory together
            self.language = language
            func path(_ name: String, _ type: String) -> String { Bundle.main.path(forResource: name, ofType: type) ?? name }
            do {
                model = try SpeechModel(packPath: path(language.pack, "tzf"), vadPath: path("silero_vad", "onnx"))
                completion(nil)
            } catch {
                completion(error.localizedDescription)
            }
        }
    }

    func transcribe(_ audio: [Float], completion: @escaping (Result<String, Error>) -> Void) {
        queue.async { [self] in
            if isSilent(audio) { return completion(.success("")) }
            guard let model else { return completion(.failure(CocoaError(.fileNoSuchFile))) }
            completion(Result { try model.transcribe(audio, language: language.code) })
        }
    }
}
