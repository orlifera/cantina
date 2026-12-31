// Draws the app icon: swift scripts/icon.swift   (writes Resources/icon.icns and docs/images/icon.png)
import AppKit

func draw(_ px: Int) -> Data {
    let r = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState(); NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: r)
    let t = NSAffineTransform(); t.scale(by: CGFloat(px) / 1024); t.concat()
    func c(_ v: Int, _ a: CGFloat = 1) -> NSColor { NSColor(srgbRed: CGFloat(v >> 16) / 255, green: CGFloat(v >> 8 & 255) / 255, blue: CGFloat(v & 255) / 255, alpha: a) }
    func box(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ q: CGFloat) -> NSBezierPath { NSBezierPath(roundedRect: NSRect(x: x, y: y, width: w, height: h), xRadius: q, yRadius: q) }
    /// A doorway with a round top, standing on y.
    func arch(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> NSBezierPath {
        let p = NSBezierPath(); p.move(to: NSPoint(x: x, y: y)); p.line(to: NSPoint(x: x, y: y + h - w / 2))
        p.appendArc(withCenter: NSPoint(x: x + w / 2, y: y + h - w / 2), radius: w / 2, startAngle: 180, endAngle: 0, clockwise: true); p.line(to: NSPoint(x: x + w, y: y)); p.close(); return p
    }
    box(100, 100, 824, 824, 186).addClip()
    NSGradient(colors: [c(0x8e2a3a), c(0x4f1220)])!.draw(in: NSRect(x: 100, y: 100, width: 824, height: 824), angle: -90)
    // The way down to the cellar: a stone arch, and the ends of the bottles in the dark behind it.
    NSGraphicsContext.saveGraphicsState()
    let shade = NSShadow(); shade.shadowColor = c(0x1c0508, 0.5); shade.shadowBlurRadius = 40; shade.shadowOffset = NSSize(width: 0, height: -16); shade.set()
    c(0xf1e2c4).setFill(); arch(232, 180, 560, 668).fill(); NSGraphicsContext.restoreGraphicsState()
    c(0x2a0a12).setFill(); arch(302, 180, 420, 588).fill()
    NSGraphicsContext.saveGraphicsState(); arch(302, 180, 420, 588).addClip()
    for row in 0..<4 {
        for i in 0..<(row % 2 == 0 ? 3 : 4) {
            let x = (row % 2 == 0 ? 337 : 277) + CGFloat(i) * 120, y = 196 + CGFloat(row) * 104, lit = row == 2 && i == 1
            c(lit ? 0xf7c948 : 0x5d8a4e).setFill(); NSBezierPath(ovalIn: NSRect(x: x, y: y, width: 106, height: 106)).fill()
            c(lit ? 0xfff3c4 : 0x2f5230).setFill(); NSBezierPath(ovalIn: NSRect(x: x + 30, y: y + 30, width: 46, height: 46)).fill()
        }
    }
    NSGraphicsContext.restoreGraphicsState()
    c(0xd9c39a).setFill(); box(100, 100, 824, 84, 0).fill()
    NSGraphicsContext.restoreGraphicsState(); return r.representation(using: .png, properties: [:])!
}
let set = FileManager.default.temporaryDirectory.appendingPathComponent("cantina.iconset"); try? FileManager.default.removeItem(at: set); try! FileManager.default.createDirectory(at: set, withIntermediateDirectories: true)
for s in [16, 32, 128, 256, 512] { try! draw(s).write(to: set.appendingPathComponent("icon_\(s)x\(s).png")); try! draw(s * 2).write(to: set.appendingPathComponent("icon_\(s)x\(s)@2x.png")) }
let p = Process(); p.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil"); p.arguments = ["-c", "icns", set.path, "-o", "Resources/icon.icns"]; try! p.run(); p.waitUntilExit()
try! draw(256).write(to: URL(fileURLWithPath: "docs/images/icon.png"))
