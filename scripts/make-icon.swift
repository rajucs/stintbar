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

    let center = NSPoint(x: 512, y: 512)
    func arc(_ from: CGFloat, _ to: CGFloat, _ color: NSColor) {
        let path = NSBezierPath()
        path.appendArc(withCenter: center, radius: 250, startAngle: from, endAngle: to, clockwise: true)
        path.lineWidth = 92
        path.lineCapStyle = .round
        color.setStroke()
        path.stroke()
    }
    arc(90, -270, NSColor(white: 1, alpha: 0.12))
    let green = NSColor(srgbRed: 0.24, green: 0.85, blue: 0.47, alpha: 1)
    arc(90, -180, green)  // three quarters of the day used

    // The "stint": a play mark, nudged right so it looks centred.
    let play = NSBezierPath()
    play.move(to: NSPoint(x: 458, y: 606))
    play.line(to: NSPoint(x: 618, y: 512))
    play.line(to: NSPoint(x: 458, y: 418))
    play.close()
    play.lineJoinStyle = .round
    play.lineWidth = 44
    NSColor.white.set()
    play.fill()
    play.stroke()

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
