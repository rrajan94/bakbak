import AppKit
import SwiftUI

/// Small pill near the bottom of the screen. It ignores the mouse and never takes focus.
final class Indicator {
    enum Content: Equatable {
        case recording, transcribing, message(String)
    }

    private lazy var panel: NSPanel = {
        let panel = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        panel.level = .statusBar
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.ignoresMouseEvents = true
        panel.hidesOnDeactivate = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        return panel
    }()
    private var hide: DispatchWorkItem?

    func show(_ content: Content) {
        hide?.cancel()
        let view = NSHostingView(rootView: IndicatorView(content: content))
        let size = view.fittingSize
        panel.contentView = view
        if let screen = NSScreen.main?.visibleFrame {
            panel.setFrame(NSRect(x: screen.midX - size.width / 2, y: screen.minY + 60, width: size.width, height: size.height), display: true)
        }
        panel.orderFrontRegardless()
        if case .message = content {
            let work = DispatchWorkItem { [weak self] in self?.dismiss() }
            hide = work
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.5, execute: work)
        }
    }

    func dismiss() {
        hide?.cancel()
        panel.orderOut(nil)
        panel.contentView = nil // stops any animation, so idle CPU stays near zero
    }
}

private struct IndicatorView: View {
    let content: Indicator.Content

    var body: some View {
        HStack(spacing: 8) {
            switch content {
            case .recording:
                Circle().fill(.red).frame(width: 10, height: 10)
                Text("Listening")
            case .transcribing:
                ProgressView().controlSize(.small)
                Text("Transcribing")
            case .message(let text):
                Text(text)
            }
        }
        .font(.system(size: 13, weight: .medium))
        .foregroundStyle(.white)
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
        .background(Capsule().fill(.black.opacity(0.85)))
        .fixedSize()
    }
}
