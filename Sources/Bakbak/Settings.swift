import Foundation

enum Language: String, CaseIterable {
    case english, hindi

    var title: String { self == .english ? "English" : "Hindi and Hinglish" }
    var pack: String { self == .english ? "en-ru-uk" : "hi-mr-ur" }
    /// "hi" keeps many English words in Latin letters. "hi-Deva" would write everything in Devanagari.
    var code: String { self == .english ? "en" : "hi" }
}

enum Hotkey: String, CaseIterable {
    case rightOption, rightCommand, fn

    var title: String {
        switch self {
        case .rightOption: "Right Option"
        case .rightCommand: "Right Command"
        case .fn: "Fn (Globe)"
        }
    }

    /// Bits that tell the right-hand key from the left one (NX_DEVICE... in IOLLEvent.h).
    var flag: UInt64 {
        switch self {
        case .rightOption: 0x40
        case .rightCommand: 0x10
        case .fn: 0x80_0000
        }
    }
}

enum Settings {
    static var language: Language {
        get { UserDefaults.standard.string(forKey: "language").flatMap(Language.init) ?? .english }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: "language") }
    }
    static var hotkey: Hotkey {
        get { UserDefaults.standard.string(forKey: "hotkey").flatMap(Hotkey.init) ?? .rightOption }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: "hotkey") }
    }
}
