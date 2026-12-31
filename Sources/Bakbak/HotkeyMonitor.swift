import AppKit
import os

/// Watches the keyboard on its own thread, so a busy main thread never delays the user's typing.
final class HotkeyMonitor {
    enum Event { case down(TimeInterval), up(TimeInterval), escape, otherKey, lostPermission }

    /// Marks key presses that Bakbak posts itself.
    static let ownEventMarker: Int64 = 0x42414B

    private struct Shared {
        var hotkey: Hotkey
        var held = false
        var swallowsEscape = false
        var escapeSwallowed = false // its repeats and release must not reach the active app either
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

    /// Asks the system directly, without relying on having received every event.
    /// Which source can see a modifier key varies, so this returns every source that says it is down.
    func sourcesSeeingKeyDown() -> [String] {
        let hotkey = shared.withLock { $0.hotkey }
        var sources: [String] = []
        for (name, state) in [("hardware", CGEventSourceStateID.hidSystemState), ("session", .combinedSessionState)] {
            if CGEventSource.keyState(state, key: hotkey.keyCode) { sources.append(name + " key") }
            if CGEventSource.flagsState(state).contains(hotkey.modifier) { sources.append(name + " modifier") }
        }
        return sources
    }
    /// Acts as if the hotkey was released now, unless a release already arrived.
    func release() {
        let wasHeld = shared.withLock { state in defer { state.held = false }; return state.held }
        if wasHeld { send(.up(ProcessInfo.processInfo.systemUptime)) }
    }

    /// Needs Accessibility permission. Returns false without it.
    func start() -> Bool {
        if tap != nil { return true }
        let mask = CGEventMask(1 << CGEventType.flagsChanged.rawValue | 1 << CGEventType.keyDown.rawValue | 1 << CGEventType.keyUp.rawValue)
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
            let isEscape = event.getIntegerValueField(.keyboardEventKeycode) == 53
            let isRepeat = event.getIntegerValueField(.keyboardEventAutorepeat) != 0
            let (held, swallow) = shared.withLock { state in
                if isEscape && !isRepeat { state.escapeSwallowed = state.swallowsEscape }
                return (state.held, isEscape && state.escapeSwallowed)
            }
            if swallow {
                if !isRepeat { send(.escape) }
                return nil
            }
            if held { send(.otherKey) }
        case .keyUp where event.getIntegerValueField(.keyboardEventKeycode) == 53:
            let swallow = shared.withLock { state in
                defer { state.escapeSwallowed = false }
                return state.escapeSwallowed
            }
            if swallow { return nil }
        case .tapDisabledByTimeout, .tapDisabledByUserInput:
            // A release may have been missed while the tap was off.
            release()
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
