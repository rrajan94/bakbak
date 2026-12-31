import AppKit
import AVFoundation
import SwiftUI

/// First-run window for the two permissions. Checks them only while it is open.
final class Setup: NSObject, NSWindowDelegate, ObservableObject {
    @Published private(set) var microphone = false
    @Published private(set) var accessibility = false
    private var window: NSWindow?
    private var timer: Timer?
    private let onReady: () -> Void

    init(onReady: @escaping () -> Void) {
        self.onReady = onReady
        super.init()
        refresh()
    }

    var isReady: Bool { microphone && accessibility }

    func refresh() {
        let mic = AVCaptureDevice.authorizationStatus(for: .audio) == .authorized
        let ax = AXIsProcessTrusted()
        if mic != microphone { microphone = mic }
        if ax != accessibility { accessibility = ax }
    }

    func show() {
        if window == nil {
            let window = NSWindow(contentRect: .zero, styleMask: [.titled, .closable], backing: .buffered, defer: true)
            window.title = "Set up Bakbak"
            window.isReleasedWhenClosed = false
            window.delegate = self
            window.contentView = NSHostingView(rootView: SetupView(setup: self))
            window.setContentSize(window.contentView!.fittingSize)
            window.center()
            self.window = window
        }
        NSApp.activate()
        window?.makeKeyAndOrderFront(nil)
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            guard let self else { return }
            let wasReady = isReady
            refresh()
            if isReady && !wasReady { onReady() }
        }
    }

    func windowWillClose(_ notification: Notification) {
        timer?.invalidate()
        timer = nil
    }

    func requestMicrophone() {
        if AVCaptureDevice.authorizationStatus(for: .audio) == .notDetermined {
            AVCaptureDevice.requestAccess(for: .audio) { _ in }
        } else {
            openPrivacyPane("Privacy_Microphone") // macOS asks only once
        }
    }

    func requestAccessibility() {
        // Adds Bakbak to the list, so there is only a switch to turn on.
        _ = AXIsProcessTrustedWithOptions([kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary)
    }

    private func openPrivacyPane(_ pane: String) {
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?\(pane)")!)
    }
}

private struct SetupView: View {
    @ObservedObject var setup: Setup

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            step("1. Allow the microphone", "Audio stays in memory and is deleted after each dictation.",
                 done: setup.microphone, action: setup.requestMicrophone)
            step("2. Turn on Accessibility", "Lets Bakbak notice your key and paste the text.",
                 done: setup.accessibility, action: setup.requestAccessibility)
            Text(setup.isReady
                 ? "Ready. Click in any text box, hold \(Settings.hotkey.title), speak, then release."
                 : "Bakbak works offline and lives in the menu bar.")
                .font(.callout)
                .foregroundStyle(setup.isReady ? .primary : .secondary)
        }
        .padding(24)
        .frame(width: 440)
    }

    private func step(_ title: String, _ detail: String, done: Bool, action: @escaping () -> Void) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.headline)
                Text(detail).font(.callout).foregroundStyle(.secondary)
            }
            Spacer()
            if done {
                Label("Done", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
            } else {
                Button("Allow", action: action)
            }
        }
    }
}
