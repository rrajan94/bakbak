import AppKit
import BakbakCore
import Carbon.HIToolbox

/// Pastes into the active text box with Cmd+V. Main thread only.
final class Paster {
    enum Outcome {
        case pasted, passwordField, notPasted
        case interrupted // settled before any app read the text
    }

    private var pending: (() -> Void)?

    /// Gives the clipboard back now, if a paste is still holding it.
    func settle() { pending?() }

    /// `onRead` runs when an app takes the text. `completion` runs once, with what happened.
    func paste(_ text: String, onRead: @escaping () -> Void, completion: @escaping (Outcome) -> Void) {
        settle() // never save our own text as the user's clipboard
        guard !isPasswordField() else { return completion(.passwordField) }
        guard AXIsProcessTrusted(),
              let down = CGEvent(keyboardEventSource: nil, virtualKey: CGKeyCode(kVK_ANSI_V), keyDown: true),
              let up = CGEvent(keyboardEventSource: nil, virtualKey: CGKeyCode(kVK_ANSI_V), keyDown: false)
        else { return completion(.notPasted) }

        var wasRead = false
        var report: ((Outcome) -> Void)? = completion
        var giveBack: (() -> Void)?
        let loan = ClipboardLoan(text) {
            wasRead = true
            onRead()
            // Some apps read twice, so leave the text there for a moment.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { giveBack?() }
        }
        giveBack = { [weak self] in
            giveBack = nil
            self?.pending = nil
            loan.restore()
            report?(wasRead ? .pasted : .interrupted)
            report = nil
        }
        pending = { giveBack?() }

        for event in [down, up] {
            event.flags = .maskCommand
            event.setIntegerValueField(.eventSourceUserData, value: HotkeyMonitor.ownEventMarker)
            event.post(tap: .cghidEventTap)
        }
        // Nobody has asked for the text, so there was probably no text box.
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
            if !wasRead { report?(.notPasted); report = nil }
        }
        // A frozen app may still act on our Cmd+V later. Restoring too soon would paste the user's old clipboard.
        DispatchQueue.main.asyncAfter(deadline: .now() + 10) { giveBack?() }
    }

    /// Secure input covers browsers and Terminal, which don't always report their password fields.
    private func isPasswordField() -> Bool {
        if IsSecureEventInputEnabled() { return true }
        let system = AXUIElementCreateSystemWide()
        AXUIElementSetMessagingTimeout(system, 0.2)
        var focused: CFTypeRef?
        guard AXUIElementCopyAttributeValue(system, kAXFocusedUIElementAttribute as CFString, &focused) == .success,
              let focused, CFGetTypeID(focused) == AXUIElementGetTypeID() else { return false }
        let element = focused as! AXUIElement
        AXUIElementSetMessagingTimeout(element, 0.2)
        var subrole: CFTypeRef?
        AXUIElementCopyAttributeValue(element, kAXSubroleAttribute as CFString, &subrole)
        return subrole as? String == kAXSecureTextFieldSubrole
    }
}
