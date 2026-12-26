import AppKit

let folder = URL(fileURLWithPath: CommandLine.arguments[1])
let gull = NSImage(contentsOfFile: CommandLine.arguments[2])!

func drawIcon(pixels: Int) {
    let bitmap = NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels,
        bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
        colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
    )!
    let ctx = NSGraphicsContext(bitmapImageRep: bitmap)!
    NSGraphicsContext.current = ctx
    let scale = CGFloat(pixels) / 1024
    ctx.cgContext.scaleBy(x: scale, y: scale)

    let canvas = NSRect(x: 0, y: 0, width: 1024, height: 1024)
    let rect = canvas.insetBy(dx: 64, dy: 64)
    let radius = rect.width * 0.223

    ctx.cgContext.clear(canvas)
    let gradient = NSGradient(colors: [
        NSColor(calibratedWhite: 0.96, alpha: 1),
        NSColor(calibratedWhite: 0.82, alpha: 1),
        NSColor(calibratedWhite: 0.62, alpha: 1)
    ])
    gradient?.draw(in: NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius), angle: 270)

    let rim = NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius)
    NSColor(calibratedWhite: 0.18, alpha: 0.35).setStroke()
    rim.lineWidth = 3
    rim.stroke()

    let birdInset = rect.width * (pixels < 64 ? 0.16 : 0.14)
    let birdRect = rect.insetBy(dx: birdInset, dy: birdInset + rect.height * 0.02)
    ctx.imageInterpolation = pixels < 64 ? .medium : .high
    if pixels < 48 {
        NSColor(calibratedWhite: 0.12, alpha: 1).setFill()
        let simplified = NSBezierPath(ovalIn: birdRect.insetBy(dx: birdRect.width * 0.12, dy: birdRect.height * 0.28))
        simplified.fill()
    } else {
        gull.draw(in: birdRect)
    }
    do {
        try bitmap.representation(using: .png, properties: [:])!.write(to: folder.appendingPathComponent(iconName(pixels: pixels)))
    } catch {
        fatalError("无法写入图标：\(error)")
    }
}

func iconName(pixels: Int) -> String {
    switch pixels {
    case 16: return "icon_16x16.png"
    case 32: return "icon_32x32.png"
    case 64: return "icon_32x32@2x.png"
    case 128: return "icon_128x128.png"
    case 256: return "icon_128x128@2x.png"
    case 512: return "icon_256x256.png"
    case 1024: return "icon_512x512@2x.png"
    default: fatalError("unexpected size")
    }
}

for size in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        drawIcon(pixels: size * scale)
    }
}
