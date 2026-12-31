/// True when no 30 ms stretch is as loud as quiet speech. TinyASR's voice detector handles louder non-speech.
/// Measured on 20 real clips: speech peaks at 0.025 or more, background noise sits near 0.0015.
public func isSilent(_ audio: [Float], threshold: Float = 0.006) -> Bool {
    let window = 480
    var start = 0
    while start + window <= audio.count {
        var sum: Float = 0
        for sample in audio[start..<start + window] { sum += sample * sample }
        if (sum / Float(window)).squareRoot() >= threshold { return false }
        start += window
    }
    return true
}
