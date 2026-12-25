// Draws the app icon: swift scripts/make-icon.swift  →  Resources/AppIcon.icns
import AppKit

/// A flame: pointed top, round belly, leaning a little
func flame(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> NSBezierPath {
    let p = NSBezierPath()
    p.move(to: NSPoint(x: x + w * 0.08, y: y + h))
    p.curve(to: NSPoint(x: x + w / 2, y: y + h * 0.34), controlPoint1: NSPoint(x: x + w * 0.10, y: y + h * 0.74),
            controlPoint2: NSPoint(x: x + w / 2, y: y + h * 0.62))
    p.curve(to: NSPoint(x: x, y: y), controlPoint1: NSPoint(x: x + w / 2, y: y + h * 0.13),
            controlPoint2: NSPoint(x: x + w * 0.28, y: y))
    p.curve(to: NSPoint(x: x - w / 2, y: y + h * 0.34), controlPoint1: NSPoint(x: x - w * 0.28, y: y),
            controlPoint2: NSPoint(x: x - w / 2, y: y + h * 0.13))
    p.curve(to: NSPoint(x: x + w * 0.08, y: y + h), controlPoint1: NSPoint(x: x - w / 2, y: y + h * 0.66),
            controlPoint2: NSPoint(x: x + w * 0.02, y: y + h * 0.70))
    p.close()
    return p
}
func draw(_ pixels: Int) -> Data {
    let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels, bitsPerSample: 8, samplesPerPixel: 4,
        hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let scale = CGFloat(pixels) / 1024
    let transform = NSAffineTransform()
    transform.scale(by: scale)
    transform.concat()

    func color(_ hex: UInt32, _ alpha: CGFloat = 1) -> NSColor {
        NSColor(srgbRed: CGFloat(hex >> 16 & 255) / 255, green: CGFloat(hex >> 8 & 255) / 255,
                blue: CGFloat(hex & 255) / 255, alpha: alpha)
    }
    let tile = NSBezierPath(roundedRect: NSRect(x: 100, y: 100, width: 824, height: 824), xRadius: 186, yRadius: 186)
    NSGradient(starting: color(0x23243A), ending: color(0x0E0F18))!.draw(in: tile, angle: -90)

    // Where the day has already burned away: only dots are left.
    let center = NSPoint(x: 512, y: 446)
    let radius: CGFloat = 244, width: CGFloat = 104
    let track = NSBezierPath()
    track.appendArc(withCenter: center, radius: radius, startAngle: 0, endAngle: 360)
    track.lineWidth = 22
    track.lineCapStyle = .round
    track.setLineDash([2, 52], count: 2, phase: 0)
    color(0xFFFFFF, 0.28).setStroke()
    track.stroke()

    // What is left: a thick fuse, from fresh yellow to red, burning at its upper end.
    let ramp = NSGradient(colors: [color(0xFFD54A), color(0xFF8A24), color(0xFF4D4D)])!
    for step in 0..<270 {
        let angle = 90 - CGFloat(step)
        let part = NSBezierPath()
        part.appendArc(withCenter: center, radius: radius, startAngle: angle, endAngle: angle - 1.6, clockwise: true)
        part.lineWidth = width
        ramp.interpolatedColor(atLocation: CGFloat(step) / 270).setStroke()
        part.stroke()
    }
    color(0xFF4D4D).setFill()
    NSBezierPath(ovalIn: NSRect(x: center.x - radius - width / 2, y: center.y - width / 2, width: width, height: width)).fill()

    NSGradient(starting: color(0xFFB01F), ending: color(0xFFE27A))!
        .draw(in: flame(512, center.y + radius - 66, 180, 250), angle: 90)
    color(0xFFF6D5).setFill()
    flame(512, center.y + radius - 40, 78, 112).fill()

    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

let set = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("AppIcon.iconset")
try? FileManager.default.removeItem(at: set)
try FileManager.default.createDirectory(at: set, withIntermediateDirectories: true)
for size in [16, 32, 128, 256, 512] {
    try draw(size).write(to: set.appendingPathComponent("icon_\(size)x\(size).png"))
    try draw(size * 2).write(to: set.appendingPathComponent("icon_\(size)x\(size)@2x.png"))
}
let iconutil = Process()
iconutil.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
iconutil.arguments = ["-c", "icns", set.path, "-o", "Resources/AppIcon.icns"]
try iconutil.run()
iconutil.waitUntilExit()
try draw(256).write(to: URL(fileURLWithPath: "docs/icon.png"))
exit(iconutil.terminationStatus)
