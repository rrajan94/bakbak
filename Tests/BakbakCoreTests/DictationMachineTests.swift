import Testing
@testable import BakbakCore

struct DictationMachineTests {
    var machine = DictationMachine()

    @Test mutating func holdAndReleaseDelivers() {
        #expect(machine.handle(.keyDown(at: 10)) == .startRecording)
        #expect(machine.handle(.keyUp(at: 12)) == .transcribe(id: 1))
        #expect(machine.handle(.transcribed(id: 1)) == .deliver)
        #expect(machine.state == .idle)
    }

    @Test mutating func shortTapIsIgnored() {
        _ = machine.handle(.keyDown(at: 10))
        #expect(machine.handle(.keyUp(at: 10.2)) == .discardRecording)
        #expect(machine.state == .idle)
    }

    @Test mutating func cancelWhileRecordingIgnoresTheLaterRelease() {
        _ = machine.handle(.keyDown(at: 10))
        #expect(machine.handle(.cancel) == .discardRecording)
        #expect(machine.handle(.keyUp(at: 12)) == .none)
    }

    @Test mutating func cancelledTranscriptIsNeverDelivered() {
        _ = machine.handle(.keyDown(at: 10))
        _ = machine.handle(.keyUp(at: 12))
        #expect(machine.handle(.cancel) == .dropTranscript)
        // A second dictation is already transcribing when the first, cancelled result arrives.
        _ = machine.handle(.keyDown(at: 13))
        #expect(machine.handle(.keyUp(at: 15)) == .transcribe(id: 2))
        #expect(machine.handle(.transcribed(id: 1)) == .none)
        #expect(machine.handle(.transcribed(id: 2)) == .deliver)
    }

    @Test mutating func timeLimitTranscribesOnce() {
        _ = machine.handle(.keyDown(at: 10))
        #expect(machine.handle(.timeLimit) == .transcribe(id: 1))
        #expect(machine.handle(.keyUp(at: 400)) == .none)
        #expect(machine.handle(.transcribed(id: 1)) == .deliver)
    }

    @Test mutating func escapeDoesNothingWhenIdle() {
        #expect(machine.handle(.cancel) == .none)
    }
}
