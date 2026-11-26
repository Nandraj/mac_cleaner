import AppKit

// Draws the app icon at any size. Usage: swift Scripts/make_icon.swift <output.iconset dir>
func render(_ px: Int) -> Data {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8,
                               samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                               colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let ctx = NSGraphicsContext.current!.cgContext
    let s = CGFloat(px) / 1024
    ctx.scaleBy(x: s, y: s)

    // Squircle body (824pt inside a 1024 canvas, per macOS icon grid) with soft shadow.
    let body = CGRect(x: 100, y: 100, width: 824, height: 824)
    let shape = NSBezierPath(roundedRect: body, xRadius: 185, yRadius: 185)
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -14), blur: 28, color: NSColor.black.withAlphaComponent(0.35).cgColor)
    NSColor.white.setFill(); shape.fill()
    ctx.restoreGState()

    ctx.saveGState()
    shape.addClip()
    let grad = NSGradient(colors: [NSColor(red: 0.10, green: 0.82, blue: 0.78, alpha: 1),
                                   NSColor(red: 0.13, green: 0.45, blue: 0.95, alpha: 1),
                                   NSColor(red: 0.40, green: 0.27, blue: 0.88, alpha: 1)],
                          atLocations: [0, 0.55, 1], colorSpace: .deviceRGB)!
    grad.draw(in: body, angle: -60)
    // Glossy highlight
    let gloss = NSGradient(colors: [NSColor.white.withAlphaComponent(0.30), NSColor.white.withAlphaComponent(0)])!
    gloss.draw(in: CGRect(x: 100, y: 520, width: 824, height: 404), angle: -90)

    // 4-point sparkle.
    func sparkle(center c: CGPoint, radius r: CGFloat, alpha: CGFloat) {
        let p = NSBezierPath()
        let tips = [CGPoint(x: c.x, y: c.y + r), CGPoint(x: c.x + r, y: c.y),
                    CGPoint(x: c.x, y: c.y - r), CGPoint(x: c.x - r, y: c.y)]
        p.move(to: tips[0])
        for i in 1...4 {
            let next = tips[i % 4]
            let mid = CGPoint(x: (tips[i - 1].x + next.x) / 2, y: (tips[i - 1].y + next.y) / 2)
            let ctrl = CGPoint(x: c.x + (mid.x - c.x) * 0.18, y: c.y + (mid.y - c.y) * 0.18)
            p.curve(to: next, controlPoint1: ctrl, controlPoint2: ctrl)
        }
        p.close()
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -8), blur: 18, color: NSColor.black.withAlphaComponent(0.25).cgColor)
        NSColor.white.withAlphaComponent(alpha).setFill(); p.fill()
        ctx.restoreGState()
    }
    sparkle(center: CGPoint(x: 500, y: 500), radius: 290, alpha: 1)
    sparkle(center: CGPoint(x: 745, y: 735), radius: 105, alpha: 0.95)
    sparkle(center: CGPoint(x: 290, y: 750), radius: 70, alpha: 0.85)
    sparkle(center: CGPoint(x: 740, y: 275), radius: 55, alpha: 0.8)
    ctx.restoreGState()

    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

let out = URL(fileURLWithPath: CommandLine.arguments[1])
try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
// (point size, scale) pairs required by iconutil.
for (pt, scale) in [(16, 1), (16, 2), (32, 1), (32, 2), (128, 1), (128, 2), (256, 1), (256, 2), (512, 1), (512, 2)] {
    let name = "icon_\(pt)x\(pt)" + (scale == 2 ? "@2x" : "") + ".png"
    try render(pt * scale).write(to: out.appendingPathComponent(name))
}
