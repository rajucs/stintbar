import AppKit
import WickmeterCore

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
        let text = NSAttributedString(string: name.isEmpty ? countdown.text : "\(name) \(countdown.text)", attributes: [
            .font: NSFont.monospacedDigitSystemFont(ofSize: 13, weight: .medium),
            .foregroundColor: color,
        ])
        let textSize = text.size()
        let candleSpace: CGFloat = 12
        let dotSpace: CGFloat = dot == .hidden ? 0 : 9
        let size = NSSize(width: candleSpace + ceil(textSize.width) + dotSpace, height: ceil(textSize.height))
        let image = NSImage(size: size, flipped: false) { _ in
            drawCandle(height: size.height, fractionLeft: countdown.fractionLeft, color: color)
            text.draw(at: NSPoint(x: candleSpace, y: 0))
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

    /// A candle that gets shorter as the budget is used. Burnt out, only the stub is left, without a flame.
    private static func drawCandle(height: CGFloat, fractionLeft: Double, color: NSColor) {
        let base = max((height - 14) / 2, 0)
        let wax = 2 + 6 * CGFloat(fractionLeft)
        color.setFill()
        NSBezierPath(roundedRect: NSRect(x: 1, y: base, width: 6, height: wax), xRadius: 1, yRadius: 1).fill()
        guard fractionLeft > 0 else {
            NSBezierPath(rect: NSRect(x: 3.5, y: base + wax, width: 1, height: 4)).fill()  // the burnt wick
            return
        }
        let bottom = base + wax + 1
        let flame = NSBezierPath()
        flame.move(to: NSPoint(x: 4, y: bottom + 5))
        flame.curve(to: NSPoint(x: 4, y: bottom), controlPoint1: NSPoint(x: 7.2, y: bottom + 2.2),
                    controlPoint2: NSPoint(x: 6.4, y: bottom))
        flame.curve(to: NSPoint(x: 4, y: bottom + 5), controlPoint1: NSPoint(x: 1.6, y: bottom),
                    controlPoint2: NSPoint(x: 0.8, y: bottom + 2.2))
        flame.fill()
    }
}
