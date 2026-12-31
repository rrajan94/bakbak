import AppKit
import BakbakCore
import os

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    /// Measurements only. Never log what the user said.
    private let log = Logger(subsystem: "local.bakbak", category: "timing")

    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private lazy var icon = MenuBarIcon(statusItem.button)
    private let recorder = Recorder()
    private let transcriber = Transcriber(modelFolder: Bundle.main.resourcePath ?? ".")
    private let paster = Paster()
    private let indicator = Indicator()
    private let correctionWindows = CorrectionWindows()
    private lazy var setup = Setup { [weak self] in self?.startListening() }
    private lazy var hotkeys = HotkeyMonitor(hotkey: Settings.hotkey) { [weak self] in self?.receive($0) }

    private var machine = DictationMachine()
    private var releaseTimer: Timer?
    private var releasedAt: TimeInterval = 0
    private var transcript: String? // waiting for the machine to say whether to deliver it
    private var lastTranscript = "" // in memory only
    private var lastHeard = ""      // the same text before the user's corrections
    private var unpasted: (text: String, heard: String)? // failed to paste while the user was already dictating again
    private var modelError: String?

    func applicationDidFinishLaunching(_ notification: Notification) {
        icon.isListening = false // creates the icon
        let menu = NSMenu()
        menu.delegate = self
        statusItem.menu = menu
        NSApp.mainMenu = editMenu()
        loadModel()
        if setup.isReady { startListening() } else { setup.show() }
    }

    private func startListening() {
        if hotkeys.start() {
            hotkeys.resume()
        } else {
            indicator.show(.message("Can't watch the keyboard. Quit and reopen Bakbak."))
        }
    }

    func applicationWillTerminate(_ notification: Notification) { paster.settle() }

    private func loadModel() {
        let language = Settings.language
        let started = ProcessInfo.processInfo.systemUptime
        transcriber.setLanguage(language) { [weak self] error in
            DispatchQueue.main.async {
                guard let self else { return }
                self.modelError = error
                if let error { self.indicator.show(.message("Can't load the speech model: \(error)")) }
                let ms = (ProcessInfo.processInfo.systemUptime - started) * 1000
                self.log.notice("loaded \(language.rawValue, privacy: .public) in \(ms, format: .fixed(precision: 0)) ms, memory \(memoryFootprintMB().current, format: .fixed(precision: 0)) MB")
            }
        }
    }

    // MARK: - Dictation

    private func receive(_ event: HotkeyMonitor.Event) {
        switch event {
        case .down(let time):
            setup.refresh()
            if setup.isReady { handle(.keyDown(at: time)) } else { setup.show() }
        case .up(let time):
            releasedAt = time
            handle(.keyUp(at: time))
        case .escape: handle(.cancel)
        case .otherKey: handle(.otherKey)
        case .lostPermission:
            handle(.cancel)
            setup.refresh()
            setup.show()
        }
    }

    private func handle(_ event: DictationMachine.Event) {
        let action = machine.handle(event)
        hotkeys.setSwallowsEscape(machine.state != .idle)
        if case .recording = machine.state {} else { icon.isListening = false }
        if action != .none && action != .startRecording {
            releaseTimer?.invalidate()
            releaseTimer = nil
        }
        switch action {
        case .none: break
        case .startRecording: startRecording()
        case .discardRecording:
            recorder.discard()
            indicator.dismiss()
        case .transcribe(let id):
            indicator.show(.transcribing)
            recorder.finish { [weak self] audio in self?.transcribe(audio, id: id) }
        case .dropTranscript: indicator.dismiss()
        case .deliver: deliver(transcript)
        }
    }

    private func startRecording() {
        let recording = machine.state
        // Recordings have no length limit, so a missed release must not leave the microphone on.
        var seenDown = false
        releaseTimer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            guard let self else { return }
            let sources = self.hotkeys.sourcesSeeingKeyDown()
            if !sources.isEmpty {
                if !seenDown { self.log.notice("key check works: \(sources.joined(separator: ", "), privacy: .public)") }
                seenDown = true
            } else if seenDown { // otherwise this check can't see the key, so don't trust it
                self.log.notice("key release was missed")
                self.hotkeys.release()
            }
        }
        recorder.start(
            onStart: { [weak self] ms in
                DispatchQueue.main.async {
                    guard let self else { return }
                    self.log.notice("microphone started in \(ms, format: .fixed(precision: 0)) ms")
                    // Only now is the microphone really on.
                    if self.machine.state == recording {
                        self.indicator.show(.recording)
                        self.icon.isListening = true
                    }
                }
            },
            onFailure: { [weak self] message in
                DispatchQueue.main.async {
                    self?.handle(.failed)
                    self?.indicator.show(.message(message))
                }
            })
    }

    private func transcribe(_ audio: [Float], id: Int) {
        let started = ProcessInfo.processInfo.systemUptime
        transcriber.transcribe(audio, hints: Settings.corrections.hints) { [weak self] result in
            let ms = (ProcessInfo.processInfo.systemUptime - started) * 1000
            DispatchQueue.main.async {
                guard let self else { return }
                self.log.notice("transcribed \(Double(audio.count) / SpeechModel.sampleRate, format: .fixed(precision: 1)) s in \(ms, format: .fixed(precision: 0)) ms")
                switch result {
                case .success(let text):
                    self.transcript = text.map(self.format)
                    self.handle(.transcribed(id: id))
                case .failure(let error):
                    guard self.machine.state == .transcribing(id: id) else { return }
                    self.handle(.failed)
                    self.indicator.show(.message("Transcription failed: \(self.modelError ?? error.localizedDescription)"))
                }
                if self.machine.takeWaitingPress() { self.handle(.keyDown(at: ProcessInfo.processInfo.systemUptime)) }
            }
        }
    }

    private func format(_ text: String) -> String {
        var text = capitalizingOptionLetters(text)
        if Settings.hindiInLatinLetters { text = inLatinLetters(text) }
        return Settings.makesLists ? makingLists(text) : text
    }

    private func deliver(_ heard: String?) {
        transcript = nil
        guard let heard else { return indicator.show(.message("Didn't hear anything")) }
        guard !heard.isEmpty else {
            return indicator.show(.message(Settings.language == .automatic
                ? "Couldn't make that out"
                : "Couldn't make that out. Language is set to \(Settings.language.title)."))
        }
        paster.settle() // may add the previous text to `unpasted`
        let text = Settings.corrections.apply(to: heard)
        lastTranscript = text
        lastHeard = heard
        if let unpasted {
            lastTranscript = unpasted.text + " " + text
            lastHeard = unpasted.heard + " " + heard
            indicator.show(.message("The text before this wasn't pasted. Both are in the Bakbak menu."))
        } else {
            indicator.dismiss()
        }
        unpasted = nil
        paster.paste(text, onRead: { [log, releasedAt] in
            let ms = (ProcessInfo.processInfo.systemUptime - releasedAt) * 1000
            let memory = memoryFootprintMB()
            log.notice("release to paste \(ms, format: .fixed(precision: 0)) ms, memory \(memory.current, format: .fixed(precision: 0)) MB, peak \(memory.peak, format: .fixed(precision: 0)) MB")
        }, completion: { [weak self] outcome in
            guard let self else { return }
            switch outcome {
            case .pasted: break
            case .passwordField: self.indicator.show(.message("Password field: not pasted. Text is in the Bakbak menu."))
            case .notPasted where self.machine.state == .idle:
                self.indicator.show(.message("Couldn't paste. Text is in the Bakbak menu."))
            case .notPasted, .interrupted: self.unpasted = (self.lastTranscript, self.lastHeard)
            }
        })
    }

    // MARK: - Menu

    func menuNeedsUpdate(_ menu: NSMenu) {
        setup.refresh()
        menu.removeAllItems()
        if setup.isReady {
            menu.addItem(withTitle: "Hold \(Settings.hotkey.title) to talk", action: nil, keyEquivalent: "")
        } else {
            add("Finish Setup…", #selector(finishSetup), to: menu)
        }
        menu.addItem(.separator())
        for language in Language.allCases {
            add(language.title, #selector(chooseLanguage), to: menu, value: language.rawValue, on: language == Settings.language)
        }
        add("Write Hindi in English letters", #selector(toggleLatinLetters), to: menu, on: Settings.hindiInLatinLetters)
        add("Make lists automatically", #selector(toggleLists), to: menu, on: Settings.makesLists)
        menu.addItem(.separator())
        if !lastTranscript.isEmpty {
            let line = lastTranscript.replacingOccurrences(of: "\n", with: " ")
            let preview = line.count > 50 ? line.prefix(50) + "…" : line[...]
            menu.addItem(withTitle: String(preview), action: nil, keyEquivalent: "")
        }
        // Without a transcript it has no action, so it shows greyed out.
        add("Copy last transcript", lastTranscript.isEmpty ? nil : #selector(copyLastTranscript), to: menu)
        add("Correct last dictation…", lastTranscript.isEmpty ? nil : #selector(correctLastDictation), to: menu)
        add("My corrections…", #selector(showCorrections), to: menu)
        menu.addItem(.separator())
        let keys = NSMenu()
        for hotkey in Hotkey.allCases {
            add(hotkey.title, #selector(chooseHotkey), to: keys, value: hotkey.rawValue, on: hotkey == Settings.hotkey)
        }
        menu.addItem(withTitle: "Hotkey", action: nil, keyEquivalent: "").submenu = keys
        menu.addItem(withTitle: "Quit Bakbak", action: #selector(NSApplication.terminate), keyEquivalent: "q")
    }

    private func add(_ title: String, _ action: Selector?, to menu: NSMenu, value: String? = nil, on: Bool = false) {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
        item.target = self
        item.representedObject = value
        item.state = on ? .on : .off
        menu.addItem(item)
    }

    /// Never visible, but without it Cmd+V (and so dictation) does nothing in our own windows.
    private func editMenu() -> NSMenu {
        let edit = NSMenu(title: "Edit")
        edit.addItem(withTitle: "Undo", action: Selector(("undo:")), keyEquivalent: "z")
        edit.addItem(withTitle: "Redo", action: Selector(("redo:")), keyEquivalent: "Z")
        edit.addItem(withTitle: "Cut", action: #selector(NSText.cut), keyEquivalent: "x")
        edit.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        edit.addItem(withTitle: "Paste", action: #selector(NSText.paste), keyEquivalent: "v")
        edit.addItem(withTitle: "Select All", action: #selector(NSText.selectAll), keyEquivalent: "a")
        edit.addItem(withTitle: "Close", action: #selector(NSWindow.performClose), keyEquivalent: "w")
        let main = NSMenu()
        main.addItem(withTitle: "Edit", action: nil, keyEquivalent: "").submenu = edit
        return main
    }

    @objc private func correctLastDictation() {
        let shown = lastTranscript
        correctionWindows.correct(shown, heard: lastHeard) { [weak self] edited in
            guard let self, self.lastTranscript == shown else { return } // there is a newer dictation
            self.lastTranscript = edited
        }
    }

    @objc private func showCorrections() { correctionWindows.showList() }

    @objc private func finishSetup() { setup.show() }

    @objc private func chooseLanguage(_ item: NSMenuItem) {
        guard let language = (item.representedObject as? String).flatMap(Language.init), language != Settings.language else { return }
        Settings.language = language
        loadModel()
    }

    @objc private func toggleLatinLetters() { Settings.hindiInLatinLetters.toggle() }

    @objc private func toggleLists() { Settings.makesLists.toggle() }

    @objc private func chooseHotkey(_ item: NSMenuItem) {
        guard let hotkey = (item.representedObject as? String).flatMap(Hotkey.init) else { return }
        handle(.otherKey) // stop recording, because the old key's release won't be noticed
        Settings.hotkey = hotkey
        hotkeys.setHotkey(hotkey)
    }

    @objc private func copyLastTranscript() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(lastTranscript, forType: .string)
    }
}
