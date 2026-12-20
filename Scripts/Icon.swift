import AppKit

// Draw at the target pixel size for a crisp Finder icon at each scale.
func render(_ pixels: Int) -> Data {
    let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels,
        bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
        colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    defer { NSGraphicsContext.restoreGraphicsState() }
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
    let scale = CGFloat(pixels) / 100
    NSGraphicsContext.current!.cgContext.scaleBy(x: scale, y: scale)
    let tile = NSBezierPath(roundedRect: NSRect(x: 6, y: 6, width: 88, height: 88),
                            xRadius: 21, yRadius: 21)
    NSGradient(starting: NSColor(srgbRed: 0.13, green: 0.25, blue: 0.31, alpha: 1),
               ending: NSColor(srgbRed: 0.025, green: 0.08, blue: 0.13, alpha: 1))!
        .draw(in: tile, angle: -90)
    func stroke(_ points: [CGPoint], _ color: NSColor, _ width: CGFloat) {
        let path = NSBezierPath()
        path.lineWidth = width
        path.lineCapStyle = .round
        path.lineJoinStyle = .round
        path.move(to: points[0])
        points.dropFirst().forEach { path.line(to: $0) }
        color.setStroke()
        path.stroke()
    }
    let cyan = NSColor(srgbRed: 0.27, green: 0.91, blue: 0.87, alpha: 1)
    let orange = NSColor(srgbRed: 1, green: 0.55, blue: 0.16, alpha: 1)
    stroke([.init(x: 19, y: 49), .init(x: 27, y: 49), .init(x: 33, y: 67),
            .init(x: 43, y: 32), .init(x: 50, y: 49), .init(x: 54, y: 49)], cyan, 5)
    stroke([.init(x: 68, y: 38), .init(x: 68, y: 70)], .white, 15)
    NSColor.white.setFill()
    NSBezierPath(ovalIn: NSRect(x: 55, y: 22, width: 26, height: 26)).fill()
    stroke([.init(x: 68, y: 35), .init(x: 68, y: 60)], orange, 6)
    orange.setFill()
    NSBezierPath(ovalIn: NSRect(x: 59.5, y: 26.5, width: 17, height: 17)).fill()
    return bitmap.representation(using: .png, properties: [:])!
}

let dir = URL(fileURLWithPath: CommandLine.arguments[1])
for size in [16, 32, 128, 256, 512] {
    for factor in [1, 2] {
        let suffix = factor == 1 ? "" : "@2x"
        let name = "icon_\(size)x\(size)\(suffix).png"
        try render(size * factor).write(to: dir.appendingPathComponent(name))
    }
}
