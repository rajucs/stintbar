import AppKit
import StintbarCore

/// The menu bar tints SwiftUI text itself, so the coloured countdown is drawn as an image.
enum MenuBarImage {
    static func color(_ level: Countdown.Level) -> NSColor {
        switch level {
        case .normal: .systemGreen
        case .warning: .systemOrange
        case .over: .systemRed
        }
    }

    @MainActor
    static func make(countdown: Countdown, dot: AppModel.Dot, name: String = "") -> NSImage {
        let color = color(countdown.level)
        let text = NSAttributedString(string: name.isEmpty ? "⏱ \(countdown.text)" : "⏱ \(name) \(countdown.text)", attributes: [
            .font: NSFont.monospacedDigitSystemFont(ofSize: 13, weight: .medium),
            .foregroundColor: color,
        ])
        let textSize = text.size()
        let dotSpace: CGFloat = dot == .hidden ? 0 : 9
        let size = NSSize(width: ceil(textSize.width) + dotSpace, height: ceil(textSize.height))
        let image = NSImage(size: size, flipped: false) { _ in
            text.draw(at: .zero)
            if dot != .hidden {
                color.withAlphaComponent(dot == .bright ? 1 : 0.25).setFill()
                NSBezierPath(ovalIn: NSRect(x: size.width - 6, y: size.height / 2 - 3, width: 6, height: 6)).fill()
            }
            return true
        }
        image.isTemplate = false
        image.accessibilityDescription = "Time left \(countdown.text)"
        return image
    }
}
