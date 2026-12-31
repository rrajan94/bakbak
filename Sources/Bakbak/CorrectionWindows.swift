import AppKit
import BakbakCore
import SwiftUI

/// The "Correct Last Dictation" and "My Corrections" windows. Main thread only.
final class CorrectionWindows: NSObject, NSWindowDelegate {
    private var window: NSWindow?
    private var previousApp: NSRunningApplication?

    /// `onSave` gets the edited text.
    func correct(_ shown: String, heard: String, onSave: @escaping (String) -> Void) {
        show("Correct Last Dictation", CorrectView(shown: shown, heard: heard, save: { [weak self] edited, learned in
            Settings.corrections.learn(learned)
            onSave(edited)
            self?.window?.close()
        }, cancel: { [weak self] in self?.window?.close() }, draft: .init(shown)))
    }

    func showList() { show("My Corrections", CorrectionList(list: .init())) }

    private func show(_ title: String, _ view: some View) {
        window?.close()
        previousApp = NSWorkspace.shared.frontmostApplication
        let window = NSWindow(contentViewController: NSHostingController(rootView: view))
        window.title = title
        window.styleMask = [.titled, .closable]
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.center()
        self.window = window
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
    }

    /// Puts the user back where they were typing.
    func windowWillClose(_ notification: Notification) {
        window = nil
        if NSApp.isActive { previousApp?.activate() }
        previousApp = nil
    }
}

struct CorrectView: View {
    let shown: String
    let heard: String
    let save: (String, [Correction]) -> Void
    let cancel: () -> Void
    @ObservedObject var draft: Draft

    final class Draft: ObservableObject {
        @Published var text: String
        @Published var skipped: Set<String> = []
        init(_ text: String) { self.text = text }
    }

    var body: some View {
        let text = draft.text
        let changes = Settings.corrections.changes(from: shown, to: text, heard: heard)
        let learned = changes.filter { !draft.skipped.contains($0.heard) }
        VStack(alignment: .leading, spacing: 14) {
            Text("Fix the words Bakbak got wrong:")
            TextField("", text: $draft.text, axis: .vertical)
                .lineLimit(3...10)
                .autocorrectionDisabled()
                .accessibilityLabel("Last dictation")
            if changes.isEmpty {
                Text(text == shown ? "Bakbak will remember the words you change." : "No changed words to remember.")
                    .font(.callout).foregroundStyle(.secondary)
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 6) {
                        ForEach(changes, id: \.heard) { change in
                            Toggle(isOn: Binding(
                                get: { !draft.skipped.contains(change.heard) },
                                set: { if $0 { draft.skipped.remove(change.heard) } else { draft.skipped.insert(change.heard) } }
                            )) {
                                if let output = change.undoes {
                                    Text("Stop changing “\(change.heard)” to “\(output)”")
                                } else {
                                    Text("“\(change.heard)” becomes “\(change.meant)”")
                                }
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(height: min(CGFloat(changes.count) * 24, 120))
                Text("Ticked changes apply to every dictation from now on. Untick any word that is right at other times.")
                    .font(.callout).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            HStack {
                Spacer()
                Button("Cancel", action: cancel).keyboardShortcut(.cancelAction)
                Button("Save") { save(text, learned) }
                    .keyboardShortcut(.defaultAction)
                    .disabled(learned.isEmpty)
            }
        }
        .padding(20)
        .frame(width: 460)
    }
}

struct CorrectionList: View {
    @ObservedObject var list: Contents

    final class Contents: ObservableObject {
        @Published var words = Settings.corrections.words

        func remove(_ heard: String) {
            Settings.corrections.remove(heard)
            words = Settings.corrections.words
        }
    }

    var body: some View {
        Group {
            if list.words.isEmpty {
                Text("No corrections yet. After a dictation with a wrong word, choose Correct Last Dictation… in the Bakbak menu.")
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(30)
            } else {
                List(list.words.sorted { $0.key < $1.key }, id: \.key) { heard, meant in
                    HStack {
                        Text("“\(heard)” becomes “\(meant)”")
                        Spacer()
                        Button("Remove") { list.remove(heard) }
                            .accessibilityLabel("Remove \(heard)")
                    }
                }
            }
        }
        .frame(width: 420, height: 300)
    }
}
