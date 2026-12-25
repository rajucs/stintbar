import AppKit
import WickmeterCore

/// The menu bar tints SwiftUI text itself, so the coloured countdown is drawn as an image.
enum MenuBarImage {
    static func color(_ level: Countdown.Level) -> NSColor {
        switch level {
        case .normal: Style.fresh
        case .warning: Style.low
        case .over: Style.over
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
        let meterSpace: CGFloat = 19
        let dotSpace: CGFloat = dot == .hidden ? 0 : 9
        let size = NSSize(width: meterSpace + ceil(textSize.width) + dotSpace, height: ceil(textSize.height))
        let image = NSImage(size: size, flipped: false) { _ in
            drawMeter(height: size.height, fractionLeft: countdown.fractionLeft, color: color)
            text.draw(at: NSPoint(x: meterSpace, y: 0))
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

    /// The logo in small: a ring that burns away as the budget is used, with the flame on top of it.
    private static func drawMeter(height: CGFloat, fractionLeft: Double, color: NSColor) {
        let center = NSPoint(x: 7.5, y: height / 2 - 1.5)
        func ring(to fraction: Double, _ stroke: NSColor) {
            let path = NSBezierPath()
            path.appendArc(withCenter: center, radius: 5, startAngle: 90, endAngle: 90 - 360 * CGFloat(fraction),
                           clockwise: true)
            path.lineWidth = 2.4
            path.lineCapStyle = .round
            stroke.setStroke()
            path.stroke()
        }
        ring(to: 1, color.withAlphaComponent(0.3))
        guard fractionLeft > 0 else { return }
        ring(to: fractionLeft, color)
        let bottom = center.y + 2.5, top = bottom + 7
        let flame = NSBezierPath()
        flame.move(to: NSPoint(x: center.x, y: top))
        flame.curve(to: NSPoint(x: center.x, y: bottom), controlPoint1: NSPoint(x: center.x + 4, y: bottom + 3.2),
                    controlPoint2: NSPoint(x: center.x + 3, y: bottom))
        flame.curve(to: NSPoint(x: center.x, y: top), controlPoint1: NSPoint(x: center.x - 3, y: bottom),
                    controlPoint2: NSPoint(x: center.x - 4, y: bottom + 3.2))
        color.setFill()
        flame.fill()
    }
}
