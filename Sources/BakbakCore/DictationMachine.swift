import Foundation

/// What dictation is doing, and what each event should cause. Holds no resources, so it can be tested directly.
public struct DictationMachine {
    public enum State: Equatable {
        case idle
        case recording(since: TimeInterval)
        case transcribing(id: Int)
    }

    public enum Event {
        case keyDown(at: TimeInterval)
        case keyUp(at: TimeInterval)
        case cancel   // Esc
        case otherKey // pressed while the hotkey is held: the user is typing a shortcut, not dictating
        case timeLimit
        case failed
        case transcribed(id: Int)
    }

    public enum Action: Equatable {
        case none
        case startRecording
        case discardRecording
        case transcribe(id: Int)
        case dropTranscript
        case deliver
    }

    /// Shorter holds are accidental taps.
    public static let minimumHold: TimeInterval = 0.3

    public private(set) var state = State.idle
    private var lastID = 0
    private var pressWaiting = false

    public init() {}

    /// True once if the hotkey was pressed during transcription and is still held. Ask after delivering the
    /// result, then send `keyDown`, so the next sentence isn't lost.
    public mutating func takeWaitingPress() -> Bool {
        guard state == .idle else { return false }
        defer { pressWaiting = false }
        return pressWaiting
    }

    public mutating func handle(_ event: Event) -> Action {
        switch event {
        case .keyDown: if case .transcribing = state { pressWaiting = true }
        case .keyUp, .cancel, .otherKey: pressWaiting = false
        default: break
        }
        switch (state, event) {
        case (.idle, .keyDown(let time)):
            state = .recording(since: time)
            return .startRecording
        case (.recording(let since), .keyUp(let time)) where time - since < Self.minimumHold:
            state = .idle
            return .discardRecording
        case (.recording, .keyUp), (.recording, .timeLimit):
            lastID += 1
            state = .transcribing(id: lastID)
            return .transcribe(id: lastID)
        case (.recording, .cancel), (.recording, .otherKey), (.recording, .failed):
            state = .idle
            return .discardRecording
        case (.transcribing, .cancel), (.transcribing, .failed):
            state = .idle
            return .dropTranscript
        case (.transcribing(let current), .transcribed(let id)) where current == id:
            state = .idle
            return .deliver
        default:
            return .none // includes the result of a transcription that was cancelled
        }
    }
}
