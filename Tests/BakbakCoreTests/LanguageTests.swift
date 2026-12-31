import Testing
@testable import BakbakCore

struct LanguageTests {
    @Test func devanagariMeansHindi() {
        #expect(isHindi("मौसम बहुत अच्छा है."))
        #expect(isHindi("Weekend का plan"))
    }

    @Test func shortHindiBeatsAnEnglishLookalike() {
        #expect(choose(hindi: "मैं भी.", english: "Maybe.") == "मैं भी.")
        #expect(choose(hindi: "हम भी.", english: "") == "हम भी.")
    }

    @Test func englishWinsOtherwise() {
        #expect(choose(hindi: "Maybe.", english: "Maybe.") == "Maybe.")
        #expect(choose(hindi: "लैक में चेक.", english: "Let me check.") == "Let me check.")
        #expect(choose(hindi: "Done.", english: "") == "Done.")
        #expect(choose(hindi: "मी तो.", english: "Me too.") == "Me too.")
    }

    @Test func finishedPhraseDoesNotTrailOff() {
        #expect(choose(hindi: "Maybe.", english: "Maybe...") == "Maybe.")
        #expect(choose(hindi: "Baby.", english: "Maybe...") == "Maybe...")
    }

    @Test func latinOrNothingMeansTryEnglish() {
        #expect(!isHindi("Thanks for your help at 8:30."))
        #expect(!isHindi(""))
    }
}
