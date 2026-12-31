import AppKit

/// The menu bar icon: a plain waveform, or a glowing red one that moves while the microphone is on. Main thread only.
final class MenuBarIcon {
    private let button: NSStatusBarButton?
    private let plain = NSImage(systemSymbolName: "waveform", accessibilityDescription: "Bakbak")
    private lazy var frames = (0..<Self.frameCount).map { Self.glowing(phase: Double($0) / Double(Self.frameCount)) }
    private var timer: Timer? // exists only while listening, so idle CPU stays near zero

    private static let frameCount = 12, framesPerSecond = 10.0

    init(_ button: NSStatusBarButton?) {
        self.button = button
        button?.image = plain
    }

    var isListening = false {
        didSet {
            guard isListening != oldValue else { return }
            timer?.invalidate()
            timer = nil
            guard isListening else { button?.image = plain; return }
            button?.image = frames[0]
            if NSWorkspace.shared.accessibilityDisplayShouldReduceMotion { return }
            var frame = 0
            let timer = Timer(timeInterval: 1 / Self.framesPerSecond, repeats: true) { [weak self] _ in
                guard let self else { return }
                frame = (frame + 1) % self.frames.count
                self.button?.image = self.frames[frame]
            }
            RunLoop.main.add(timer, forMode: .common) // keeps moving while a menu is open
            self.timer = timer
        }
    }

    /// `phase` goes from 0 to 1 over one loop.
    static func glowing(phase: Double) -> NSImage {
        let image = NSImage(size: NSSize(width: 22, height: 22), flipped: false) { bounds in
            let angle = phase * 2 * .pi
            let bars = NSBezierPath()
            for (index, tallest) in [6.0, 11, 15, 11, 6].enumerated() {
                let height = tallest * (0.7 + 0.3 * sin(angle - Double(index) * 1.1))
                let rect = NSRect(x: bounds.midX - 7 + Double(index) * 3, y: bounds.midY - height / 2, width: 2, height: height)
                bars.appendRoundedRect(rect, xRadius: 1, yRadius: 1)
            }
            let glow = NSShadow()
            glow.shadowColor = NSColor.systemRed.withAlphaComponent(0.75 + 0.25 * sin(angle))
            glow.shadowBlurRadius = 4
            glow.set()
            NSColor.systemRed.setFill()
            bars.fill()
            bars.fill() // a second pass makes the glow stronger
            return true
        }
        image.accessibilityDescription = "Bakbak, listening"
        return image
    }
}
