import AppKit
import os

/// Watches the keyboard on its own thread, so a busy main thread never delays the user's typing.
final class HotkeyMonitor {
    enum Event { case down(TimeInterval), up(TimeInterval), cancel, lostPermission }

    /// Marks key presses that Bakbak posts itself.
    static let ownEventMarker: Int64 = 0x42414B

    private struct Shared {
        var hotkey: Hotkey
        var held = false
        var swallowsEscape = false
    }
    private let shared: OSAllocatedUnfairLock<Shared>
    private let handler: (Event) -> Void // called on the main thread
    private var tap: CFMachPort?

    init(hotkey: Hotkey, handler: @escaping (Event) -> Void) {
        shared = OSAllocatedUnfairLock(initialState: Shared(hotkey: hotkey))
        self.handler = handler
    }

    func setHotkey(_ hotkey: Hotkey) { shared.withLock { $0.hotkey = hotkey; $0.held = false } }
    /// While dictating, Esc cancels and must not also reach the active app.
    func setSwallowsEscape(_ value: Bool) { shared.withLock { $0.swallowsEscape = value } }

    /// Needs Accessibility permission. Returns false without it.
    func start() -> Bool {
        if tap != nil { return true }
        let mask = CGEventMask(1 << CGEventType.flagsChanged.rawValue | 1 << CGEventType.keyDown.rawValue)
        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap, place: .headInsertEventTap, options: .defaultTap, eventsOfInterest: mask,
            callback: { _, type, event, context in
                Unmanaged<HotkeyMonitor>.fromOpaque(context!).takeUnretainedValue().receive(type, event)
            },
            userInfo: Unmanaged.passUnretained(self).toOpaque()
        ) else { return false }
        self.tap = tap
        let thread = Thread {
            CFRunLoopAddSource(CFRunLoopGetCurrent(), CFMachPortCreateRunLoopSource(nil, tap, 0), .commonModes)
            CFRunLoopRun()
        }
        thread.name = "hotkey"
        thread.qualityOfService = .userInteractive
        thread.start()
        return true
    }

    private func send(_ event: Event) { DispatchQueue.main.async { self.handler(event) } }

    private func receive(_ type: CGEventType, _ event: CGEvent) -> Unmanaged<CGEvent>? {
        let pass = Unmanaged.passUnretained(event)
        let now = ProcessInfo.processInfo.systemUptime
        switch type {
        case .flagsChanged:
            let change: Bool? = shared.withLock {
                let held = event.flags.rawValue & $0.hotkey.flag != 0
                defer { $0.held = held }
                return held == $0.held ? nil : held
            }
            if let change { send(change ? .down(now) : .up(now)) }
        case .keyDown where event.getIntegerValueField(.eventSourceUserData) != Self.ownEventMarker:
            let (held, swallowsEscape) = shared.withLock { ($0.held, $0.swallowsEscape) }
            let isEscape = event.getIntegerValueField(.keyboardEventKeycode) == 53
            if isEscape && swallowsEscape {
                send(.cancel)
                return nil
            }
            if held { send(.cancel) } // the hotkey is being used as a normal modifier
        case .tapDisabledByTimeout, .tapDisabledByUserInput:
            // A release may have been missed while the tap was off.
            if shared.withLock({ state in defer { state.held = false }; return state.held }) { send(.up(now)) }
            if AXIsProcessTrusted(), let tap {
                CGEvent.tapEnable(tap: tap, enable: true)
            } else {
                send(.lostPermission)
            }
        default: break
        }
        return pass
    }

    /// After permission was removed and granted again.
    func resume() { if let tap { CGEvent.tapEnable(tap: tap, enable: true) } }
}
