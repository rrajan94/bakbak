import Foundation

/// Rewrites Devanagari the way people text in Hinglish: "मैं भी आ रहा हूँ" becomes "main bhi aa raha hoon".
/// Everything else in the text stays as it is.
public func inLatinLetters(_ text: String) -> String {
    var result = "", word = String.UnicodeScalarView()
    func endWord() {
        if !word.isEmpty { result += latinWord(String(word)) }
        word.removeAll()
    }
    for scalar in text.unicodeScalars {
        switch scalar.value {
        case 0x964, 0x965: endWord(); result += "." // danda
        case 0x966...0x96F: endWord(); result += String(scalar.value - 0x966) // digits
        case 0x900...0x97F: word.append(scalar)
        case 0x200C, 0x200D: // Keep joiners outside Devanagari, e.g. in emoji.
            if word.isEmpty { result.unicodeScalars.append(scalar) }
        default: endWord(); result.unicodeScalars.append(scalar)
        }
    }
    endWord()
    return result
}

private func latinWord(_ word: String) -> String {
    let key = listKey(word)
    if let listed = latinWords[key] { return listed }
    // English plurals: मीटिंग्स is मीटिंग + ्स
    if Array(key.unicodeScalars.suffix(2)) == ["\u{94D}", "स"],
       let singular = latinWords[String(key.unicodeScalars.dropLast(2))] { return singular + "s" }
    return spell(word)
}

/// Recognisers are inconsistent about dots and chandrabindu, so word lists ignore the difference.
func listKey(_ word: String) -> String {
    var key = String.UnicodeScalarView()
    for scalar in word.decomposedStringWithCanonicalMapping.unicodeScalars where scalar != "\u{93C}" {
        key.append(scalar == "\u{901}" ? "\u{902}" : scalar)
    }
    return String(key)
}

// MARK: - Spelling rules

private enum Vowel { case none, inherent, sign(UInt32), letter(UInt32) }
private struct Sound { var consonant: String; var vowel: Vowel; var nasal = false }

private let consonants: [UInt32: String] = [
    0x915: "k", 0x916: "kh", 0x917: "g", 0x918: "gh", 0x919: "n", 0x91A: "ch", 0x91B: "chh", 0x91C: "j", 0x91D: "jh",
    0x91E: "n", 0x91F: "t", 0x920: "th", 0x921: "d", 0x922: "dh", 0x923: "n", 0x924: "t", 0x925: "th", 0x926: "d",
    0x927: "dh", 0x928: "n", 0x92A: "p", 0x92B: "f", 0x92C: "b", 0x92D: "bh", 0x92E: "m", 0x92F: "y", 0x930: "r",
    0x932: "l", 0x933: "l", 0x935: "v", 0x936: "sh", 0x937: "sh", 0x938: "s", 0x939: "h",
]
private let dotted = ["k": "q", "j": "z"] // with a nukta; the others don't change
/// Independent vowel letters, as the matching vowel sign.
private let letters: [UInt32: UInt32] = [
    0x906: 0x93E, 0x907: 0x93F, 0x908: 0x940, 0x909: 0x941, 0x90A: 0x942, 0x90B: 0x943, 0x90D: 0x945, 0x90F: 0x947,
    0x910: 0x948, 0x911: 0x949, 0x913: 0x94B, 0x914: 0x94C,
]
private let signs: [UInt32: String] = [
    0x93E: "a", 0x93F: "i", 0x940: "i", 0x941: "u", 0x942: "u", 0x943: "ri", 0x945: "e", 0x947: "e", 0x948: "ai",
    0x949: "o", 0x94B: "o", 0x94C: "au",
]

private func sounds(in word: String) -> [Sound] {
    var sounds: [Sound] = []
    for scalar in word.decomposedStringWithCanonicalMapping.unicodeScalars {
        let last = sounds.count - 1
        switch scalar.value {
        case let v where consonants[v] != nil: sounds.append(Sound(consonant: consonants[v]!, vowel: .inherent))
        case 0x905: sounds.append(Sound(consonant: "", vowel: .letter(0x905)))
        case let v where letters[v] != nil: sounds.append(Sound(consonant: "", vowel: .letter(letters[v]!)))
        case _ where last < 0: break
        case 0x93C: sounds[last].consonant = dotted[sounds[last].consonant] ?? sounds[last].consonant
        case 0x94D: sounds[last].vowel = .none
        case 0x901, 0x902: sounds[last].nasal = true
        case let v where signs[v] != nil: sounds[last].vowel = .sign(v)
        default: break
        }
    }
    return sounds
}

private func spell(_ word: String) -> String {
    var all = sounds(in: word)
    guard !all.isEmpty else { return "" }
    func isInherent(_ i: Int) -> Bool { if case .inherent = all[i].vowel { true } else { false } }
    func isSilent(_ i: Int) -> Bool { if case .none = all[i].vowel { true } else { false } }
    let end = all.count - 1

    // Hindi writes an "a" after every bare consonant but doesn't say all of them: घर is "ghar", करना is "karna".
    let endsInCluster = end > 0 && isSilent(end - 1) && ["r", "y", "v"].contains(all[end].consonant) // मित्र: "mitra"
    if end > 0, isInherent(end), !all[end].nasal, !endsInCluster { all[end].vowel = .none }
    if end > 1 {
        for i in stride(from: end - 1, to: 0, by: -1)
        where isInherent(i) && !all[i].nasal && !isSilent(i - 1) && !all[i - 1].nasal && !isSilent(i + 1) { all[i].vowel = .none }
    }

    let vowels = all.indices.filter { !isSilent($0) }.count
    var text = ""
    for i in all.indices {
        let sound = all[i], previous = i > 0 ? all[i - 1] : nil
        var consonant = sound.consonant
        if consonant == "v" { // हवा "hawa", स्वाद "swad", but विचार "vichar"
            switch sound.vowel {
            case .inherent, .sign(0x93E), .sign(0x948): consonant = "w"
            default: break
            }
        }
        if consonant == "n", let previous, previous.consonant == "j", case .none = previous.vowel { // ज्ञान "gyan"
            text.removeLast()
            consonant = "gy"
        }
        text += consonant

        // In short words that end in a consonant, long vowels are doubled: बात "baat", दूध "doodh".
        let long = vowels == 1 && i < end && !sound.nasal
        switch sound.vowel {
        case .none: break
        case .inherent, .letter(0x905):
            // "a" before "h" sounds like "e": कहना "kehna", शहर "shehar", रह "reh", but तरह "tarah".
            let next = i < end ? all[i + 1] : nil
            var softens = false
            if let next, next.consonant == "h", i + 1 < end || end == 1 {
                switch next.vowel { case .none, .inherent: softens = true; default: break }
            }
            text += softens ? "e" : "a"
        case .sign(0x93E): text += long ? "aa" : "a"
        case .sign(0x940): text += long ? "ee" : "i"
        case .sign(0x942): text += long ? "oo" : "u"
        case .sign(let v): text += signs[v]!
        case .letter(let v):
            var glide = "" // गए "gaye", चाहिए "chahiye", but हुए "hue"
            if v == 0x947 || v == 0x940, let previous {
                switch previous.vowel {
                case .inherent, .letter(0x905): glide = "y"
                case .sign(0x93E), .letter(0x93E), .sign(0x93F), .sign(0x940): if v == 0x947 { glide = "y" }
                default: break
                }
            }
            text += glide + (v == 0x93E ? (i == 0 ? "aa" : "a") : signs[v]!)
        }
        if sound.nasal {
            let next = i < end ? all[i + 1].consonant : ""
            text += ["p", "f", "b", "bh", "m"].contains(next) ? "m" : "n" // लंबा "lamba"
        }
    }
    return text.replacingOccurrences(of: "chchh", with: "chh").replacingOccurrences(of: "chch", with: "cch")
}
