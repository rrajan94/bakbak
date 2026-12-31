import Foundation

// MARK: - "option a" becomes "option A"

private let labels: Set<String> = [
    "option", "plan", "type", "version", "grade", "vitamin", "team", "section", "group", "block",
    "ऑप्शन", "प्लान", "टाइप", "वर्जन", "ग्रेड", "विटामिन", "टीम", "सेक्शन", "ग्रुप", "ब्लॉक",
]
private let hindiLetters = ["ए": "A", "बी": "B", "सी": "C", "डी": "D", "ई": "E", "एफ": "F"]
/// After these, the "a" in "plan a is fine" is a letter. In "plan a trip" it isn't.
private let wordsAfterLetter: Set<String> = [
    "is", "are", "was", "or", "and", "for", "to", "with", "in", "if", "instead", "aur", "ya", "hai", "nahi", "theek",
    "है", "और", "या", "नहीं", "ठीक", "को", "में", "से",
]

public func capitalizingOptionLetters(_ text: String) -> String {
    var tokens = tokenize(text)
    for i in tokens.indices.dropFirst() {
        guard labels.contains(tokens[i - 1].word.lowercased()), tokens[i - 1].after.isEmpty else { continue }
        let word = tokens[i].word.lowercased()
        if let letter = hindiLetters[word] {
            tokens[i].word = letter
        } else if word.count == 1, ("a"..."z").contains(word), word != "i" {
            let isArticle = word == "a" && tokens[i - 1].word.lowercased() != "option" && tokens[i].after.isEmpty
                && i + 1 < tokens.count && !wordsAfterLetter.contains(tokens[i + 1].word.lowercased())
            if !isArticle { tokens[i].word = word.uppercased() }
        }
    }
    return join(tokens[...])
}

// MARK: - Lists

/// Puts spoken lists on separate lines. Strict on purpose: a missed list is easier to fix than a broken sentence.
/// "First, … Second, … Third, …" and "Number one … number two …" are numbered.
/// "These are the list: milk, eggs and bread" gets a dash for each item.
public func makingLists(_ text: String) -> String {
    let tokens = tokenize(text)
    return numberedList(tokens) ?? dashedList(tokens) ?? text
}

private let ordinals = [
    ["first", "firstly", "pehla", "pehle", "पहला"], ["second", "secondly", "dusra", "दूसरा"], ["third", "thirdly", "tisra", "तीसरा"],
    ["fourth", "chautha", "चौथा"], ["fifth", "panchva", "पांचवा"], ["sixth"], ["seventh"], ["eighth"], ["ninth"], ["tenth"],
]
private let numbers = [
    ["1", "one", "ek", "एक"], ["2", "two", "do", "दो"], ["3", "three", "teen", "तीन"], ["4", "four", "char", "चार"], ["5", "five", "paanch", "पांच"],
    ["6", "six"], ["7", "seven"], ["8", "eight"], ["9", "nine"], ["10", "ten"],
]
private let soundAlikes = [2: ["to", "too"], 4: ["for"]] // "point two" is often heard as "point to"
private let numberLabels: Set<String> = ["number", "point", "step", "नंबर", "पॉइंट", "स्टेप"]
private let joiners: Set<String> = ["and", "then", "aur", "और"]
private let sentenceEnds = ".?!।"

private func numberedList(_ tokens: [Token]) -> String? {
    enum Style: Equatable { case ordinal, bare, labelled(String) }

    func marker(at i: Int, number: Int) -> (style: Style, length: Int)? {
        guard number <= numbers.count else { return nil }
        // Only at the start of a clause: "the first, …" isn't a marker.
        var before = i - 1
        if before >= 0, joiners.contains(tokens[before].word.lowercased()), tokens[before].after.isEmpty { before -= 1 }
        guard before < 0 || !tokens[before].after.isEmpty else { return nil }
        let word = tokens[i].word.lowercased()
        if numberLabels.contains(word), tokens[i].after.isEmpty, i + 1 < tokens.count {
            let next = tokens[i + 1].word.lowercased()
            let fits = numbers[number - 1].contains(next) || soundAlikes[number]?.contains(next) == true
            return fits ? (.labelled(word), 2) : nil
        }
        guard !tokens[i].after.isEmpty else { return nil }
        if ordinals[number - 1].contains(word) { return (.ordinal, 1) }
        if numbers[number - 1].contains(word) { return (.bare, 1) }
        return nil
    }

    var markers: [(start: Int, length: Int)] = [], style: Style?
    for i in tokens.indices {
        guard let found = marker(at: i, number: markers.count + 1), style == nil || style == found.style else { continue }
        style = found.style
        markers.append((i, found.length))
    }
    var minimum = 3
    if case .labelled = style { minimum = 2 }
    guard markers.count >= minimum else { return nil }

    var items: [ArraySlice<Token>] = [], rest = tokens[tokens.endIndex...]
    for (n, marker) in markers.enumerated() {
        let start = marker.start + marker.length
        var end = n + 1 < markers.count ? markers[n + 1].start : tokens.count
        if n + 1 == markers.count, start < end, let stop = tokens[start...].firstIndex(where: endsSentence) {
            end = stop + 1 // what follows the last item's sentence isn't part of the list
            rest = tokens[end...]
        } else if end - 1 > start, joiners.contains(tokens[end - 1].word.lowercased()) {
            end -= 1
        }
        guard start < end else { return nil } // "one, two, three, go"
        items.append(tokens[start..<end])
    }
    var introEnd = markers[0].start
    if introEnd > 0, joiners.contains(tokens[introEnd - 1].word.lowercased()) { introEnd -= 1 }
    return layOut(intro: tokens[..<introEnd], items: items, rest: rest) { "\($0 + 1). " }
}

private func dashedList(_ tokens: [Token]) -> String? {
    guard let introEnd = tokens.indices.first(where: { announcesList(tokens[...$0]) }) else { return nil }
    let body = tokens[(introEnd + 1)...]
    guard let bodyEnd = body.firstIndex(where: endsSentence) ?? body.indices.last else { return nil }

    var items: [ArraySlice<Token>] = [], start = body.startIndex
    for i in body.startIndex...bodyEnd where i == bodyEnd || tokens[i].after.contains(",") {
        items.append(tokens[start...i])
        start = i + 1
    }
    guard items.count >= 2, var last = items.popLast() else { return nil }
    if joiners.contains(last.first!.word.lowercased()) {
        last = last.dropFirst()
    } else if let joiner = last.firstIndex(where: { joiners.contains($0.word.lowercased()) }) { // "eggs, bread and butter"
        items.append(last[..<joiner])
        last = last[(joiner + 1)...]
    }
    items.append(last)
    guard items.count >= 3, items.allSatisfy({ (1...6).contains($0.count) }) else { return nil }
    return layOut(intro: tokens[...introEnd], items: items, rest: tokens[(bodyEnd + 1)...]) { _ in "- " }
}

/// "These are the list," or "I need the following things:", but not "I read the list, made changes, and left".
private func announcesList(_ intro: ArraySlice<Token>) -> Bool {
    guard let mark = intro.last?.after, mark.contains(where: { ":,.।".contains($0) }) else { return false }
    let start = intro.dropLast().lastIndex(where: endsSentence).map { $0 + 1 } ?? intro.startIndex
    let words = intro[start...].map { $0.word.lowercased() }
    let names: Set = ["list", "following", "items", "things", "लिस्ट"]
    if mark.contains(":") { return words.contains(where: names.contains) }
    if words.suffix(3).contains("following") { return true }
    let presents = ["these are", "this is", "here is", "here are", "here's", "ye", "yeh", "ये", "यह"]
    let sentence = words.joined(separator: " ")
    return presents.contains { sentence.hasPrefix($0 + " ") }
        && words.suffix(2).contains { ["list", "items", "things", "लिस्ट"].contains($0) }
}

private func endsSentence(_ token: Token) -> Bool { token.after.contains { sentenceEnds.contains($0) } }

private func layOut(intro: ArraySlice<Token>, items: [ArraySlice<Token>], rest: ArraySlice<Token>, bullet: (Int) -> String) -> String {
    var lines: [String] = []
    if !intro.isEmpty {
        var intro = Array(intro)
        intro[intro.count - 1].after = intro.last!.after.filter { !",:.।".contains($0) } + ":"
        lines.append(join(intro[...]))
    }
    for (n, item) in items.enumerated() {
        var item = Array(item)
        item[0].space = ""
        item[item.count - 1].after = item.last!.after.filter { !",.;:।…".contains($0) }
        let line = join(item[...])
        lines.append(bullet(n) + line.prefix(1).uppercased() + line.dropFirst())
    }
    if !rest.isEmpty { lines.append(join(rest).trimmingCharacters(in: .whitespaces)) }
    return lines.joined(separator: "\n")
}
