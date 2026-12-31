import AppKit
import BakbakCore
import Carbon.HIToolbox

/// Pastes into the active text box with Cmd+V. Main thread only.
final class Paster {
    enum Outcome { case pasted, passwordField, notPasted }

    private var pending: (() -> Void)?

    /// `onRead` runs when an app takes the text, `completion` once the clipboard is restored.
    func paste(_ text: String, onRead: @escaping () -> Void, completion: @escaping (Outcome) -> Void) {
        pending?() // never save our own text as the user's clipboard
        guard !isPasswordField() else { return completion(.passwordField) }
        guard AXIsProcessTrusted(),
              let down = CGEvent(keyboardEventSource: nil, virtualKey: CGKeyCode(kVK_ANSI_V), keyDown: true),
              let up = CGEvent(keyboardEventSource: nil, virtualKey: CGKeyCode(kVK_ANSI_V), keyDown: false)
        else { return completion(.notPasted) }

        var finish: ((Outcome) -> Void)?
        let loan = ClipboardLoan(text) {
            onRead()
            // Some apps read twice, so leave the text there for a moment.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { finish?(.pasted) }
        }
        finish = { [weak self] outcome in
            finish = nil
            self?.pending = nil
            loan.restore()
            completion(outcome)
        }
        pending = { finish?(.pasted) }

        for event in [down, up] {
            event.flags = .maskCommand
            event.setIntegerValueField(.eventSourceUserData, value: HotkeyMonitor.ownEventMarker)
            event.post(tap: .cghidEventTap)
        }
        // Nobody asked for the text: there was no text box to paste into.
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { finish?(.notPasted) }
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
