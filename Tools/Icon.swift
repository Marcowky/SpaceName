import AppKit

// Vector master in a 1024-point coordinate system. All sizes are rasterized
// directly from the master so the source distribution needs no binary assets.
func rgb(_ value: Int) -> NSColor {
    NSColor(
        srgbRed: CGFloat(value >> 16) / 255, green: CGFloat(value >> 8 & 255) / 255,
        blue: CGFloat(value & 255) / 255, alpha: 1)
}

func drawIcon() {
    func rect(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ r: CGFloat) -> NSBezierPath {
        NSBezierPath(roundedRect: NSRect(x: x, y: y, width: w, height: h), xRadius: r, yRadius: r)
    }
    let base = rect(96, 96, 832, 832, 190)
    NSGraphicsContext.saveGraphicsState()
    let shadow = NSShadow()
    shadow.shadowColor = NSColor.black.withAlphaComponent(0.3)
    shadow.shadowBlurRadius = 28
    shadow.shadowOffset = NSSize(width: 0, height: -14)
    shadow.set()
    rgb(0x2449AC).setFill()
    base.fill()
    NSGraphicsContext.restoreGraphicsState()
    NSGradient(colors: [rgb(0x4333B8), rgb(0x2662DD), rgb(0x56BCFF)])!.draw(in: base, angle: 68)
    NSColor.white.withAlphaComponent(0.28).setStroke()
    base.lineWidth = 4
    base.stroke()

    NSGraphicsContext.saveGraphicsState()
    let lift = NSShadow()
    lift.shadowColor = rgb(0x092268).withAlphaComponent(0.35)
    lift.shadowBlurRadius = 24
    lift.shadowOffset = NSSize(width: 0, height: -16)
    lift.set()
    NSGradient(starting: rgb(0x92C8FF), ending: rgb(0xD4F4FF))!
        .draw(in: rect(310, 390, 504, 376, 68), angle: 90)
    rgb(0xFFFFFF).setFill()
    rect(210, 264, 520, 390, 68).fill()
    NSGraphicsContext.restoreGraphicsState()

    for x in [275, 319, 363] {
        rgb(0x5182EF).setFill()
        rect(CGFloat(x), 574, 25, 25, 12.5).fill()
    }
    let pill = rect(266, 343, 408, 154, 47)
    NSGradient(starting: rgb(0x2B72F4), ending: rgb(0x5542CE))!.draw(in: pill, angle: -20)
    NSColor.white.setFill()
    rect(321, 400, 222, 40, 20).fill()
    rgb(0x99FFED).setFill()
    rect(587, 374, 26, 92, 13).fill()
}

let folder = URL(fileURLWithPath: CommandLine.arguments[1])
for points in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let size = points * scale
        let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size,
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
            colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        let ratio = CGFloat(size) / 1024
        NSGraphicsContext.current!.cgContext.scaleBy(x: ratio, y: ratio)
        drawIcon()
        NSGraphicsContext.restoreGraphicsState()
        let suffix = scale == 2 ? "@2x" : ""
        let file = folder.appendingPathComponent("icon_\(points)x\(points)\(suffix).png")
        try rep.representation(using: .png, properties: [:])!.write(to: file)
    }
}
