// Copyright (c) 2026 Evgeniy Ivon. All rights reserved.

import AppKit

func color(_ hex: Int, alpha: CGFloat = 1) -> NSColor {
    NSColor(
        srgbRed: CGFloat(hex >> 16) / 255,
        green: CGFloat(hex >> 8 & 255) / 255,
        blue: CGFloat(hex & 255) / 255,
        alpha: alpha
    )
}

func sparkle(_ x: CGFloat, _ y: CGFloat, _ radius: CGFloat) {
    NSGraphicsContext.saveGraphicsState()
    let transform = NSAffineTransform()
    transform.translateX(by: x, yBy: y)
    transform.scale(by: radius)
    transform.concat()
    let star = NSBezierPath()
    star.move(to: NSPoint(x: 0, y: 1))
    for _ in 0..<4 {
        star.curve(to: NSPoint(x: 1, y: 0), controlPoint1: NSPoint(x: 0.16, y: 0.24), controlPoint2: NSPoint(x: 0.24, y: 0.16))
        let rotation = NSAffineTransform()
        rotation.rotate(byDegrees: 90)
        star.transform(using: rotation as AffineTransform)
    }
    star.close()
    color(0xfffaff).setFill()
    star.fill()
    NSGraphicsContext.restoreGraphicsState()
}

func draw(size: Int) {
    let tile = NSBezierPath(roundedRect: NSRect(x: 100, y: 100, width: 824, height: 824), xRadius: 188, yRadius: 188)
    NSGraphicsContext.saveGraphicsState()
    let shadow = NSShadow()
    shadow.shadowOffset = NSSize(width: 0, height: -14)
    shadow.shadowBlurRadius = CGFloat(size) * 0.024
    shadow.shadowColor = color(0x160744, alpha: 0.35)
    shadow.set()
    color(0x41249c).setFill()
    tile.fill()
    NSGraphicsContext.restoreGraphicsState()
    tile.addClip()
    NSGradient(colors: [color(0x261050), color(0x5827cd), color(0x9163ff), color(0xe4c6ff)])?.draw(in: tile, angle: 62)
    let disc = NSBezierPath(ovalIn: NSRect(x: 162, y: 162, width: 700, height: 700))
    NSGradient(colors: [color(0x371188), color(0x1d0b55), color(0x6541d9)])?.draw(in: disc, angle: 50)
    NSGraphicsContext.saveGraphicsState()
    disc.addClip()
    if size >= 64 {
        for index in 0..<12 {
            let radius = CGFloat(208 + index * 12)
            let groove = NSBezierPath(ovalIn: NSRect(x: 512 - radius, y: 512 - radius, width: radius * 2, height: radius * 2))
            groove.lineWidth = 2.8
            color(0xe1bfff, alpha: 0.14).setStroke()
            groove.stroke()
        }
        let sheen = NSGradient(colors: [color(0xe5ccff, alpha: 0), color(0xe5ccff, alpha: 0.18), color(0xe5ccff, alpha: 0)])
        sheen?.draw(from: NSPoint(x: 420, y: 445), to: NSPoint(x: 604, y: 579), options: [])
    }
    NSGraphicsContext.restoreGraphicsState()
    color(0xe6ccff, alpha: 0.55).setStroke()
    disc.lineWidth = 5
    disc.stroke()
    let note = NSBezierPath()
    note.move(to: NSPoint(x: 410, y: 368))
    note.line(to: NSPoint(x: 410, y: 608))
    note.curve(to: NSPoint(x: 451, y: 660), controlPoint1: NSPoint(x: 410, y: 638), controlPoint2: NSPoint(x: 424, y: 653))
    note.line(to: NSPoint(x: 652, y: 708))
    note.curve(to: NSPoint(x: 696, y: 672), controlPoint1: NSPoint(x: 680, y: 715), controlPoint2: NSPoint(x: 696, y: 702))
    note.line(to: NSPoint(x: 696, y: 421))
    note.curve(to: NSPoint(x: 572, y: 361), controlPoint1: NSPoint(x: 696, y: 363), controlPoint2: NSPoint(x: 620, y: 340))
    note.curve(to: NSPoint(x: 590, y: 461), controlPoint1: NSPoint(x: 526, y: 381), controlPoint2: NSPoint(x: 537, y: 448))
    note.line(to: NSPoint(x: 636, y: 473))
    note.line(to: NSPoint(x: 636, y: 596))
    note.line(to: NSPoint(x: 470, y: 556))
    note.line(to: NSPoint(x: 470, y: 368))
    note.curve(to: NSPoint(x: 346, y: 308), controlPoint1: NSPoint(x: 470, y: 310), controlPoint2: NSPoint(x: 394, y: 287))
    note.curve(to: NSPoint(x: 364, y: 408), controlPoint1: NSPoint(x: 300, y: 328), controlPoint2: NSPoint(x: 311, y: 395))
    note.line(to: NSPoint(x: 410, y: 420))
    note.close()
    NSGradient(colors: [color(0xe6d6ff), color(0xffffff), color(0xfffffe)])?.draw(in: note, angle: 82)
    sparkle(329, 666, 75)
    if size >= 48 {
        sparkle(414, 754, 32)
    }
}

let directory = URL(fileURLWithPath: "AIMusicStudio/Resources/Assets/Images.xcassets/AppIcon.appiconset")
for size in [16, 32, 64, 128, 256, 512, 1024] {
    guard let bitmap = NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size, bitsPerSample: 8, samplesPerPixel: 4,
        hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
    ), let context = NSGraphicsContext(bitmapImageRep: bitmap) else {
        throw CocoaError(.fileWriteUnknown)
    }
    NSGraphicsContext.current = context
    context.cgContext.scaleBy(x: CGFloat(size) / 1024, y: CGFloat(size) / 1024)
    draw(size: size)
    guard let data = bitmap.representation(using: .png, properties: [:]) else {
        throw CocoaError(.fileWriteUnknown)
    }
    try data.write(to: directory.appending(path: "studio-\(size).png"))
}

