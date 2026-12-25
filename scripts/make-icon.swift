// Draws the app icon: swift scripts/make-icon.swift  →  Resources/AppIcon.icns
import AppKit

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

    let tile = NSBezierPath(roundedRect: NSRect(x: 100, y: 100, width: 824, height: 824), xRadius: 186, yRadius: 186)
    NSGradient(
        starting: NSColor(srgbRed: 0.17, green: 0.19, blue: 0.29, alpha: 1),
        ending: NSColor(srgbRed: 0.07, green: 0.08, blue: 0.13, alpha: 1))!.draw(in: tile, angle: -90)

    func color(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1) -> NSColor {
        NSColor(srgbRed: r, green: g, blue: b, alpha: a)
    }
    func flame(bottom: CGFloat, top: CGFloat, width: CGFloat) -> NSBezierPath {
        let h = top - bottom
        let path = NSBezierPath()
        path.move(to: NSPoint(x: 512, y: top))
        path.curve(to: NSPoint(x: 512, y: bottom), controlPoint1: NSPoint(x: 512 + width * 0.9, y: bottom + h * 0.48),
                   controlPoint2: NSPoint(x: 512 + width * 0.62, y: bottom))
        path.curve(to: NSPoint(x: 512, y: top), controlPoint1: NSPoint(x: 512 - width * 0.62, y: bottom),
                   controlPoint2: NSPoint(x: 512 - width * 0.9, y: bottom + h * 0.48))
        path.close()
        return path
    }

    // Glow around the flame.
    NSGradient(starting: color(1, 0.66, 0.22, 0.42), ending: color(1, 0.66, 0.22, 0))!
        .draw(in: NSBezierPath(ovalIn: NSRect(x: 232, y: 420, width: 560, height: 500)), relativeCenterPosition: .zero)

    // Where the candle stood at the start of the day.
    let ghost = NSBezierPath(roundedRect: NSRect(x: 397, y: 190, width: 230, height: 440), xRadius: 34, yRadius: 34)
    ghost.lineWidth = 8
    ghost.setLineDash([22, 22], count: 2, phase: 0)
    color(1, 1, 1, 0.22).setStroke()
    ghost.stroke()

    // The wax that is left.
    let wax = NSBezierPath(roundedRect: NSRect(x: 397, y: 190, width: 230, height: 306), xRadius: 34, yRadius: 34)
    NSGradient(starting: color(0.99, 0.95, 0.85), ending: color(0.90, 0.81, 0.63))!.draw(in: wax, angle: 0)
    color(0.99, 0.95, 0.85).setFill()
    NSBezierPath(roundedRect: NSRect(x: 421, y: 392, width: 44, height: 90), xRadius: 22, yRadius: 22).fill()  // a drip

    // The meter: hour marks beside the candle.
    color(1, 1, 1, 0.55).setFill()
    for (index, y) in [230, 330, 430, 530, 630].enumerated() {
        let width: CGFloat = index % 2 == 0 ? 76 : 48
        NSBezierPath(roundedRect: NSRect(x: 678, y: CGFloat(y) - 10, width: width, height: 20), xRadius: 10, yRadius: 10).fill()
    }

    color(0.30, 0.22, 0.18).setFill()
    NSBezierPath(roundedRect: NSRect(x: 501, y: 482, width: 22, height: 70), xRadius: 11, yRadius: 11).fill()  // wick
    NSGradient(starting: color(1, 0.45, 0.12), ending: color(1, 0.78, 0.22))!
        .draw(in: flame(bottom: 530, top: 812, width: 150), angle: 90)
    color(1, 0.95, 0.70).setFill()
    flame(bottom: 548, top: 684, width: 72).fill()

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
