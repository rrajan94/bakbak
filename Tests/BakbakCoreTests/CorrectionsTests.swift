import Testing
@testable import BakbakCore

struct CorrectionsTests {
    /// Dictates, lets the user edit what was shown, and learns from it.
    private func teach(_ corrections: inout Corrections, heard: String, edited: String) {
        corrections.learn(corrections.changes(from: corrections.apply(to: heard), to: edited, heard: heard))
    }

    @Test func aCorrectedWordIsRightNextTime() {
        var corrections = Corrections()
        teach(&corrections, heard: "The backbook is down.", edited: "The webhook is down.")
        #expect(corrections.words == ["backbook": "webhook"])
        #expect(corrections.apply(to: "Check the backbook, then \"Backbook\"\n logs.") == "Check the webhook, then \"webhook\"\n logs.")
        #expect(corrections.apply(to: "Done. Backbook failed.") == "Done. Webhook failed.")
        #expect(corrections.apply(to: "backbooks") == "backbooks")
    }

    @Test(arguments: [
        ("open the web book now", "open the webhook now", ["web book": "webhook"]), // two words for one
        ("push to github", "push to GitHub", ["github": "GitHub"]),
        ("i use c plus plus.", "i use C++.", ["c plus plus": "C++"]),
        ("मैं भी आ रहा हूँ।", "मैं भी जा रहा हूँ।", ["आ": "जा"]),
        ("send it today", "please send it today", [:]), // added
        ("send it it today", "send it today", [:]), // removed
        ("send it today", "send it, today!", [:]), // punctuation
        ("one two three four five", "a completely different sentence now", [:]), // rewritten
        ("go back. Book a cab", "go backbook a cab", [:]), // two sentences
    ]) func learning(heard: String, edited: String, learned: [String: String]) {
        var corrections = Corrections()
        teach(&corrections, heard: heard, edited: edited)
        #expect(corrections.words == learned)
        if !learned.isEmpty { #expect(corrections.apply(to: heard) == edited) }
    }

    @Test func aPhraseBeatsAWordAndNeedsItsWordsTogether() {
        let corrections = Corrections(["web": "Web", "web book": "webhook"])
        #expect(corrections.apply(to: "web book, web. Book") == "webhook, Web. Book")
    }

    @Test func correctingACorrectionReplacesIt() {
        var corrections = Corrections(["backbook": "webhook"])
        teach(&corrections, heard: "a backbook", edited: "a WebHook")
        #expect(corrections.words == ["backbook": "WebHook"])
    }

    @Test func changingAWordBackForgetsTheCorrection() {
        var corrections = Corrections(["back": "bag"])
        teach(&corrections, heard: "come back", edited: "come back")
        #expect(corrections.words.isEmpty)
    }

    @Test func eachCorrectedWordIsOneHint() {
        #expect(Corrections(["backbook": "webhook", "web work": "webhook", "cubanitis": "Kubernetes"]).hints == ["Kubernetes", "webhook"])
    }

    @Test func capitalLettersCanBeCorrected() {
        var corrections = Corrections()
        teach(&corrections, heard: "Haan theek hai", edited: "haan theek hai")
        #expect(corrections.apply(to: "Haan theek hai") == "haan theek hai")
    }

    @Test func textWithoutCorrectionsIsUntouched() {
        let text = "  Let's go... \"now\" (maybe) - 5:30!\n"
        #expect(Corrections(["zzz": "y"]).apply(to: text) == text)
    }
}
