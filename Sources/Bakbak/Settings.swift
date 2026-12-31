import BakbakCore
import CoreGraphics
import Foundation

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

    /// The left or right key.
    var modifier: CGEventFlags {
        switch self {
        case .rightOption: .maskAlternate
        case .rightCommand: .maskCommand
        case .fn: .maskSecondaryFn
        }
    }

    var keyCode: CGKeyCode {
        switch self {
        case .rightOption: 61
        case .rightCommand: 54
        case .fn: 63
        }
    }
}

enum Settings {
    static var language: Language {
        get { UserDefaults.standard.string(forKey: "language").flatMap(Language.init) ?? .automatic }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: "language") }
    }
    static var hindiInLatinLetters: Bool {
        get { UserDefaults.standard.object(forKey: "hindiInLatinLetters") as? Bool ?? true }
        set { UserDefaults.standard.set(newValue, forKey: "hindiInLatinLetters") }
    }
    static var makesLists: Bool {
        get { UserDefaults.standard.object(forKey: "makesLists") as? Bool ?? true }
        set { UserDefaults.standard.set(newValue, forKey: "makesLists") }
    }
    static var corrections: Corrections {
        get { Corrections(UserDefaults.standard.dictionary(forKey: "corrections") as? [String: String] ?? [:]) }
        set { UserDefaults.standard.set(newValue.words, forKey: "corrections") }
    }
    static var hotkey: Hotkey {
        get { UserDefaults.standard.string(forKey: "hotkey").flatMap(Hotkey.init) ?? .rightOption }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: "hotkey") }
    }
}
