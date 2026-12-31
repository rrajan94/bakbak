// Phase 0 benchmark: records numbered clips and transcribes them with each TinyASR pack.
// Run from the repository root. See CLAUDE.md for commands.
import AVFoundation
import CTinyASR

struct Sentence {
    let number: Int, category: String, text: String
}

struct Config {
    let title: String, pack: String, lang: String
}

struct ClipResult: Codable {
    let clip: Int, seconds: Double, ms: Double, text: String
}

struct WorkerResult: Codable {
    let loadMs: Double, peakMB: Double, clips: [ClipResult]
}

let configs = [
    Config(title: "English", pack: "en-ru-uk", lang: "en"),
    Config(title: "Hindi (hi)", pack: "hi-mr-ur", lang: "hi"),
    Config(title: "Hindi (hi-Deva)", pack: "hi-mr-ur", lang: "hi-Deva"),
]
// Overridable so the tool can be tested on synthetic clips without touching real recordings.
let env = ProcessInfo.processInfo.environment
let samplesDir = env["BENCH_SAMPLES"] ?? "samples"
let resultsPath = env["BENCH_RESULTS"] ?? "bench/results.md"

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data("error: \(message)\n".utf8))
    exit(1)
}

func clipURL(_ number: Int) -> URL {
    URL(fileURLWithPath: String(format: "%@/%02d.wav", samplesDir, number))
}

func loadSentences() -> [Sentence] {
    guard let text = try? String(contentsOfFile: "bench/sentences.txt", encoding: .utf8) else {
        fail("bench/sentences.txt not found. Run from the repository root.")
    }
    return text.split(separator: "\n").enumerated().map { index, line in
        let parts = line.split(separator: "|", maxSplits: 1).map(String.init)
        return Sentence(number: index + 1, category: parts[0], text: parts[1])
    }
}

func performanceCores() -> UInt32 {
    var count: Int32 = 1
    var size = MemoryLayout<Int32>.size
    sysctlbyname("hw.perflevel0.physicalcpu", &count, &size, nil, 0)
    return UInt32(max(count, 1))
}

func elapsedMs(_ body: () -> Void) -> Double {
    let duration = ContinuousClock().measure(body)
    return duration / .milliseconds(1)
}

/// Peak physical footprint: the figure Activity Monitor calls "Memory".
func peakFootprintMB() -> Double {
    var info = rusage_info_v4()
    let status = withUnsafeMutablePointer(to: &info) {
        $0.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) {
            proc_pid_rusage(getpid(), RUSAGE_INFO_V4, $0)
        }
    }
    guard status == 0 else { fail("could not read memory usage") }
    return Double(info.ri_lifetime_max_phys_footprint) / 1_048_576
}

// MARK: - record

func record(only: Int?) {
    let permission = DispatchSemaphore(value: 0)
    var granted = false
    AVCaptureDevice.requestAccess(for: .audio) { granted = $0; permission.signal() }
    permission.wait()
    guard granted else {
        fail("no microphone access. Allow your terminal in System Settings > Privacy & Security > Microphone.")
    }
    try? FileManager.default.createDirectory(atPath: samplesDir, withIntermediateDirectories: true)

    let settings: [String: Any] = [
        AVFormatIDKey: kAudioFormatLinearPCM, AVSampleRateKey: 16_000, AVNumberOfChannelsKey: 1,
        AVLinearPCMBitDepthKey: 16, AVLinearPCMIsFloatKey: false,
    ]
    let pending = loadSentences().filter { sentence in
        if let only { return sentence.number == only }
        return !FileManager.default.fileExists(atPath: clipURL(sentence.number).path)
    }
    if pending.isEmpty { print("Nothing to record. To redo one clip: bakbak-bench record <number>") }

    for sentence in pending {
        while true {
            print("\n[\(sentence.number)/20] \(sentence.category)\n\n    \(sentence.text)\n")
            print("Enter to start (q to quit): ", terminator: "")
            guard let line = readLine(), line != "q" else { return }

            // Record beside the final file, so quitting midway never leaves a half clip that looks finished.
            let temp = clipURL(sentence.number).appendingPathExtension("tmp.wav")
            guard let recorder = try? AVAudioRecorder(url: temp, settings: settings) else { fail("cannot open the microphone") }
            recorder.isMeteringEnabled = true
            guard recorder.record() else { fail("recording did not start") }
            print("● Recording. Enter to stop: ", terminator: "")
            _ = readLine()
            let seconds = recorder.currentTime
            recorder.updateMeters()
            recorder.stop()

            let peak = readClip(temp).map(abs).max() ?? 0
            print(String(format: "%.1f s, peak level %.2f%@", seconds, peak, peak < 0.02 ? "  ← almost silent, check your mic" : ""))
            print("Enter to keep, r to redo: ", terminator: "")
            if readLine() == "r" { continue }
            let final = clipURL(sentence.number)
            try? FileManager.default.removeItem(at: final)
            do { try FileManager.default.moveItem(at: temp, to: final) } catch { fail("\(error)") }
            break
        }
    }
}

// MARK: - transcribe

func readClip(_ url: URL) -> [Float] {
    do {
        let file = try AVAudioFile(forReading: url)
        let format = file.processingFormat
        guard format.sampleRate == 16_000, format.channelCount == 1 else { fail("\(url.path) is not 16 kHz mono") }
        guard file.length > 0, let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(file.length)) else { return [] }
        try file.read(into: buffer)
        return Array(UnsafeBufferPointer(start: buffer.floatChannelData![0], count: Int(buffer.frameLength)))
    } catch {
        fail("cannot read \(url.path): \(error)")
    }
}

struct Word: Decodable {
    let text: String
    let join: Bool? // true: no space before this word
}

func transcribe(_ models: OpaquePointer, _ lang: String, _ audio: [Float]) -> String {
    var err = [CChar](repeating: 0, count: 512)
    guard let file = tinyasr_file_new(models, lang, 0, &err, err.count) else { fail(String(cString: err)) }
    defer { tinyasr_file_free(file) }
    tinyasr_file_push(file, audio, audio.count)
    tinyasr_file_finish(file)
    var text = ""
    while let json = tinyasr_file_next(file) {
        guard let words = try? JSONDecoder().decode([Word].self, from: Data(String(cString: json).utf8)) else {
            fail("unexpected TinyASR output: \(String(cString: json))")
        }
        for word in words {
            if !text.isEmpty && word.join != true { text += " " }
            text += word.text
        }
    }
    return text
}

/// One pack per process, so that peak memory belongs to that pack alone.
func worker(pack: String, lang: String) {
    var err = [CChar](repeating: 0, count: 512)
    var models: OpaquePointer?
    let loadMs = elapsedMs {
        models = tinyasr_load_file("vendor/models/\(pack).tzf", "vendor/models/silero_vad.onnx", &err, err.count)
    }
    guard let models else { fail("\(String(cString: err)). Run scripts/setup.sh first.") }
    tinyasr_set_threads(models, env["BENCH_THREADS"].flatMap(UInt32.init) ?? performanceCores())

    let clips = loadSentences().filter { FileManager.default.fileExists(atPath: clipURL($0.number).path) }.map { sentence in
        let audio = readClip(clipURL(sentence.number))
        var text = ""
        let ms = elapsedMs { text = transcribe(models, lang, audio) }
        return ClipResult(clip: sentence.number, seconds: Double(audio.count) / 16_000, ms: ms, text: text)
    }
    let result = WorkerResult(loadMs: loadMs, peakMB: peakFootprintMB(), clips: clips)
    FileHandle.standardOutput.write(try! JSONEncoder().encode(result))
}

func runWorker(_ config: Config) -> WorkerResult {
    let process = Process()
    process.executableURL = Bundle.main.executableURL
    process.arguments = ["worker", config.pack, config.lang]
    process.qualityOfService = .userInitiated // what the app will use after key release
    let pipe = Pipe()
    process.standardOutput = pipe
    do { try process.run() } catch { fail("\(error)") }
    let data = pipe.fileHandleForReading.readDataToEndOfFile()
    process.waitUntilExit()
    guard process.terminationStatus == 0, let result = try? JSONDecoder().decode(WorkerResult.self, from: data) else {
        fail("the \(config.title) run failed")
    }
    return result
}

// MARK: - report

let wisprLabel = "- **Wispr Flow:**"
let passLabel = "- **Pass (y/n):**"

/// What the user typed into an earlier report, by clip number, so a rerun doesn't erase it.
func previousNotes() -> [Int: (wispr: String, pass: String)] {
    guard let old = try? String(contentsOfFile: resultsPath, encoding: .utf8) else { return [:] }
    var notes: [Int: (wispr: String, pass: String)] = [:]
    var clip = 0
    for line in old.components(separatedBy: "\n") {
        if line.hasPrefix("### ") {
            clip = Int(line.dropFirst(4).prefix { $0.isNumber }) ?? 0
        } else if line.hasPrefix(wisprLabel) {
            notes[clip, default: ("", "")].wispr = String(line.dropFirst(wisprLabel.count))
        } else if line.hasPrefix(passLabel) {
            notes[clip, default: ("", "")].pass = String(line.dropFirst(passLabel.count))
        }
    }
    return notes
}

func run() {
    let sentences = loadSentences()
    let results = configs.map { config in
        print("Running \(config.title)...")
        return runWorker(config)
    }
    guard !results[0].clips.isEmpty else { fail("no clips in \(samplesDir)/. Record some first.") }
    let notes = previousNotes()

    var out = "# Phase 0 results\n\n"
    out += "\(results[0].clips.count) of \(sentences.count) clips. Pass mark: 16 of 20 needing little or no editing. "
    out += "Judge English and Technical on the English line, Hindi and Hinglish on a Hindi line.\n\n"
    out += "| Pack | Load | Slowest clip | Peak memory |\n|---|---|---|---|\n"
    for (config, result) in zip(configs, results) {
        let slowest = result.clips.max { $0.ms < $1.ms }!
        out += String(format: "| %@ | %.0f ms | %.0f ms (clip %d, %.1f s of audio) | %.0f MB |\n",
                      config.title, result.loadMs, slowest.ms, slowest.clip, slowest.seconds, result.peakMB)
    }
    for sentence in sentences {
        guard let index = results[0].clips.firstIndex(where: { $0.clip == sentence.number }) else { continue }
        out += String(format: "\n### %d. %@ (%.1f s)\n\n", sentence.number, sentence.category, results[0].clips[index].seconds)
        out += "- **Script:** \(sentence.text)\n"
        for (config, result) in zip(configs, results) {
            let clip = result.clips[index]
            out += "- **\(config.title), \(Int(clip.ms.rounded())) ms:** \(clip.text.isEmpty ? "(nothing)" : clip.text)\n"
        }
        out += "\(wisprLabel)\(notes[sentence.number]?.wispr ?? "")\n\(passLabel)\(notes[sentence.number]?.pass ?? "")\n"
    }
    do { try out.write(toFile: resultsPath, atomically: true, encoding: .utf8) } catch { fail("\(error)") }
    print("Wrote \(resultsPath)")
}

setbuf(stdout, nil)
let args = CommandLine.arguments
switch args.dropFirst().first {
case "record": record(only: args.count > 2 ? Int(args[2]) : nil)
case "run": run()
case "worker" where args.count == 4: worker(pack: args[2], lang: args[3])
default: print("usage: bakbak-bench record [clip number] | run")
}
