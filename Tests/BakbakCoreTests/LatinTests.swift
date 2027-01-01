import Testing
@testable import BakbakCore

struct LatinTests {
    @Test(arguments: [
        ("मैं भी आ रहा हूँ.", "main bhi aa raha hoon."),
        ("मुझे समझ नहीं आ रहा कि उसने ऐसा क्यों कहा।", "mujhe samajh nahi aa raha ki usne aisa kyun kaha."),
        ("यार कल की meeting cancel हो गई है, अब Monday को रखते हैं.", "yaar kal ki meeting cancel ho gayi hai, ab Monday ko rakhte hain."),
        ("तुम प्लीज मुझे लिंक शेयर कर दो", "tum please mujhe link share kar do"),
        ("डन।", "done."),
    ]) func wholeSentences(hindi: String, latin: String) { #expect(inLatinLetters(hindi) == latin) }

    @Test(arguments: [
        ("करना", "karna"), ("समझ", "samajh"), ("मित्र", "mitra"), // which "a"s are silent
        ("बात", "baat"), ("दूध", "doodh"), ("बाहर", "bahar"), // long vowels
        ("कहना", "kehna"), ("शहर", "shehar"), ("तरह", "tarah"), // "a" before "h"
        ("जाएगा", "jayega"), ("चाहिए", "chahiye"), ("हुए", "hue"), ("जाओ", "jao"), // vowels in a row
        ("हवा", "hawa"), ("विचार", "vichar"), ("विज्ञान", "vigyan"), ("लंबा", "lamba"), ("बच्चा", "baccha"),
        ("मीटिंग्स", "meetings"), ("ज़्यादा", "zyada"), ("ज्यादा", "zyada"), // lists: plurals, with or without the dot
    ]) func words(hindi: String, latin: String) { #expect(inLatinLetters(hindi) == latin) }

    @Test func otherTextIsUntouched() {
        let text = "Let's meet at 5:30 PM, okay? नहीं १०!\n— Zoë 👍🏽"
        #expect(inLatinLetters(text) == "Let's meet at 5:30 PM, okay? nahi 10!\n— Zoë 👍🏽")
        #expect(inLatinLetters("") == "")
    }

    @Test func joinersAreIgnoredOnlyInDevanagariWords() {
        #expect(inLatinLetters("नहीं 👩‍💻") == "nahi 👩‍💻")
        let persian = "می\u{200C}خواهم"
        #expect(inLatinLetters(persian) == persian)
        #expect(inLatinLetters("मित्\u{200D}र") == "mitra")
        #expect(inLatinLetters("मित्\u{200C}र") == "mitra")
    }
}
