import Testing
@testable import BakbakCore

struct LanguageTests {
    @Test func devanagariMeansHindi() {
        #expect(isHindi("मौसम बहुत अच्छा है."))
        #expect(isHindi("Weekend का plan"))
    }

    @Test func latinOrNothingMeansTryEnglish() {
        #expect(!isHindi("Thanks for your help at 8:30."))
        #expect(!isHindi(""))
    }
}
