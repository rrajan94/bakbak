import Foundation

/// A word or short phrase that Bakbak hears wrong, and what the user wants instead.
public struct Correction: Equatable {
    public let heard: String // lowercase
    public let meant: String
    /// What Bakbak currently writes for it, when this takes back an earlier correction.
    public var undoes: String? = nil
}

/// The user's corrections, applied to each dictation just before it is pasted.
public struct Corrections: Equatable {
    /// What was heard, in lowercase, and what to write instead.
    public private(set) var words: [String: String]

    /// The corrected words, for the speech model to listen for.
    public var hints: [String] { Set(words.values).sorted() }

    public init(_ words: [String: String] = [:]) { self.words = words }

    public func apply(to text: String) -> String {
        guard !words.isEmpty else { return text }
        let longest = words.keys.map { $0.split(separator: " ").count }.max() ?? 1
        let tokens = tokenize(text)
        var result = "", i = 0
        while i < tokens.count {
            let match = (1...longest).reversed().lazy
                .filter { i + $0 <= tokens.count }
                .compactMap { count -> (Int, String, String)? in
                    guard let key = phrase(tokens[i..<(i + count)]), let meant = words[key] else { return nil }
                    return (count, key, meant)
                }.first
            guard let (count, key, meant) = match else {
                result += join(tokens[i...i])
                i += 1
                continue
            }
            // "Backbook failed." becomes "Webhook failed.", unless the correction was about the capital letter.
            let startsSentence = i == 0 || tokens[i - 1].word == "-" || tokens[i - 1].after.contains { ".?!।".contains($0) }
            let capitalize = startsSentence && tokens[i].word.first!.isUppercase && meant.lowercased() != key
            result += tokens[i].space + tokens[i].before
            result += capitalize ? meant.prefix(1).uppercased() + meant.dropFirst() : meant
            result += tokens[i + count - 1].after
            i += count
        }
        return result
    }

    /// What there is to learn when the user edits `shown` into `edited`. `heard` is the same dictation before any
    /// corrections. Added words, removed words and long rewrites teach nothing.
    public func changes(from shown: String, to edited: String, heard: String) -> [Correction] {
        let old = tokenize(shown).filter { !$0.word.isEmpty }, new = tokenize(edited).filter { !$0.word.isEmpty }
        let heardTokens = tokenize(heard)
        var removed = Set<Int>(), inserted = Set<Int>()
        for change in new.map(\.word).difference(from: old.map(\.word)) {
            switch change {
            case .remove(let offset, _, _): removed.insert(offset)
            case .insert(let offset, _, _): inserted.insert(offset)
            }
        }

        var found: [Correction] = []
        func add(_ correction: Correction) {
            if !found.contains(where: { $0.heard == correction.heard }) { found.append(correction) }
        }
        var i = 0, j = 0
        while i < old.count || j < new.count {
            let oldStart = i, newStart = j
            while removed.contains(i) { i += 1 }
            while inserted.contains(j) { j += 1 }
            if i == oldStart, j == newStart { i += 1; j += 1; continue }
            guard (1...4).contains(i - oldStart), (1...4).contains(j - newStart), let key = phrase(old[oldStart..<i]) else { continue }
            let meant = new[newStart..<j].map(\.word).joined(separator: " ")
            // The wrong text may have come from an earlier correction. Then that is the one to change.
            for (earlier, output) in words.sorted(by: { $0.key < $1.key })
            where output.lowercased() == key && contains(heardTokens, earlier) {
                add(Correction(heard: earlier, meant: meant, undoes: meant.lowercased() == earlier ? output : nil))
            }
            if contains(heardTokens, key) { add(Correction(heard: key, meant: meant)) }
        }
        return found
    }

    public mutating func learn(_ corrections: [Correction]) {
        for correction in corrections { words[correction.heard] = correction.undoes == nil ? correction.meant : nil }
    }

    public mutating func remove(_ heard: String) { words[heard] = nil }
}

/// A word with the space and punctuation around it, so that text can be put back together unchanged.
struct Token { var space = "", before = "", word = "", after = "" }

func tokenize(_ text: String) -> [Token] {
    let quotes = "\"'“”‘’()[]", ends = quotes + ".,?!;:…।"
    var tokens: [Token] = [], rest = text[...]
    while !rest.isEmpty {
        var token = Token()
        token.space = String(rest.prefix { $0.isWhitespace })
        rest = rest.dropFirst(token.space.count)
        var word = rest.prefix { !$0.isWhitespace }
        rest = rest.dropFirst(word.count)
        token.before = String(word.prefix { quotes.contains($0) })
        word = word.dropFirst(token.before.count)
        token.after = String(word.reversed().prefix { ends.contains($0) }.reversed())
        token.word = String(word.dropLast(token.after.count))
        tokens.append(token)
    }
    return tokens
}

func join(_ tokens: ArraySlice<Token>) -> String {
    tokens.map { $0.space + $0.before + $0.word + $0.after }.joined()
}

/// The words in lowercase, or nil if punctuation separates them: "go back. Book a cab" doesn't contain "back book".
private func phrase(_ tokens: ArraySlice<Token>) -> String? {
    guard tokens.allSatisfy({ !$0.word.isEmpty }),
          tokens.dropLast().allSatisfy({ $0.after.isEmpty }), tokens.dropFirst().allSatisfy({ $0.before.isEmpty })
    else { return nil }
    return tokens.map { $0.word.lowercased() }.joined(separator: " ")
}

private func contains(_ tokens: [Token], _ key: String) -> Bool {
    let count = key.split(separator: " ").count
    return tokens.indices.contains { $0 + count <= tokens.count && phrase(tokens[$0..<($0 + count)]) == key }
}
