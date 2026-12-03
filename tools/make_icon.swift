// Generates Mirage app icons:
//   assets/icon/mirage-1024.png
//   build/AppIcon.iconset/*.png  (for iconutil)
//   android/app/src/main/res/mipmap-*/ic_launcher.png
//   harmony/{AppScope,entry/src/main}/resources/base/media/*.png
// Run from the repository root: swift tools/make_icon.swift
import AppKit
import CoreGraphics
import Foundation

let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
let iconColorSpace = CGColorSpace(name: CGColorSpace.sRGB)!

func color(_ value: Int, alpha: CGFloat = 1) -> CGColor {
    CGColor(colorSpace: iconColorSpace, components: [
        CGFloat((value >> 16) & 0xff) / 255.0,
        CGFloat((value >> 8) & 0xff) / 255.0,
        CGFloat(value & 0xff) / 255.0,
        alpha
    ])!
}

// All drawing uses the approved SVG's 64 × 64, top-left-origin coordinates.
func drawImage(size: Int, drawing: (CGContext) -> Void) -> CGImage {
    guard let context = CGContext(
        data: nil,
        width: size,
        height: size,
        bitsPerComponent: 8,
        bytesPerRow: 0,
        space: iconColorSpace,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ) else {
        fatalError("cannot create context")
    }
    context.setAllowsAntialiasing(true)
    context.translateBy(x: 0, y: CGFloat(size))
    context.scaleBy(x: CGFloat(size) / 64, y: -CGFloat(size) / 64)
    drawing(context)
    return context.makeImage()!
}

func drawBackground(in context: CGContext, tile: Bool) {
    context.setFillColor(color(0x303034))
    if tile {
        context.addPath(CGPath(
            roundedRect: CGRect(x: 1, y: 1, width: 62, height: 62),
            cornerWidth: 14,
            cornerHeight: 14,
            transform: nil
        ))
        context.setStrokeColor(color(0xC4C4C7, alpha: 0.45))
        context.setLineWidth(0.75)
        context.drawPath(using: .fillStroke)
    } else {
        context.fill(CGRect(x: 0, y: 0, width: 64, height: 64))
    }
}

func drawGlyph(in context: CGContext) {
    let k: CGFloat = 0.5522847498 // Quarter-circle cubic control point.
    let back = CGMutablePath()
    back.move(to: CGPoint(x: 14, y: 16))
    back.addLine(to: CGPoint(x: 44, y: 16))
    back.addCurve(to: CGPoint(x: 48, y: 20),
                  control1: CGPoint(x: 44 + 4 * k, y: 16),
                  control2: CGPoint(x: 48, y: 20 - 4 * k))
    for point in [CGPoint(x: 48, y: 25), CGPoint(x: 43, y: 25),
                  CGPoint(x: 43, y: 21), CGPoint(x: 14, y: 21),
                  CGPoint(x: 14, y: 40), CGPoint(x: 23, y: 40),
                  CGPoint(x: 23, y: 45), CGPoint(x: 14, y: 45)] {
        back.addLine(to: point)
    }
    back.addCurve(to: CGPoint(x: 9, y: 40),
                  control1: CGPoint(x: 14 - 5 * k, y: 45),
                  control2: CGPoint(x: 9, y: 40 + 5 * k))
    back.addLine(to: CGPoint(x: 9, y: 21))
    back.addCurve(to: CGPoint(x: 14, y: 16),
                  control1: CGPoint(x: 9, y: 21 - 5 * k),
                  control2: CGPoint(x: 14 - 5 * k, y: 16))
    back.closeSubpath()
    context.setFillColor(color(0xC4C4C7))
    context.addPath(back)
    context.fillPath()

    let front = CGMutablePath()
    front.addRoundedRect(in: CGRect(x: 26, y: 27, width: 29, height: 23),
                         cornerWidth: 4, cornerHeight: 4)
    front.addRect(CGRect(x: 31, y: 32, width: 19, height: 13))
    assert(!front.contains(CGPoint(x: 40, y: 38), using: .evenOdd))
    context.setFillColor(color(0xFFFFFF))
    context.addPath(front)
    context.drawPath(using: .eoFill)
}

func drawIcon(size: Int) -> CGImage {
    drawImage(size: size) { context in
        // Leave roughly 6% outside the tile for the native macOS icon mask.
        context.translateBy(x: 64 * 0.06, y: 64 * 0.06)
        context.scaleBy(x: 0.88, y: 0.88)
        drawBackground(in: context, tile: true)
        drawGlyph(in: context)
    }
}

func drawLayer(size: Int, foreground: Bool) -> CGImage {
    drawImage(size: size) { context in
        if foreground {
            // Match Android's central 60-of-108 safe area, without a second tile.
            let scale: CGFloat = 60.0 / 108.0
            context.translateBy(x: 32 * (1 - scale), y: 32 * (1 - scale))
            context.scaleBy(x: scale, y: scale)
            drawGlyph(in: context)
        } else {
            drawBackground(in: context, tile: false)
        }
    }
}

func write(_ image: CGImage, to relativePath: String) {
    let url = root.appendingPathComponent(relativePath)
    do {
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        let representation = NSBitmapImageRep(cgImage: image)
        guard let data = representation.representation(using: .png, properties: [:]) else {
            fatalError("cannot encode \(relativePath)")
        }
        try data.write(to: url)
        print("wrote \(relativePath)")
    } catch {
        fatalError("cannot write \(relativePath): \(error)")
    }
}

write(drawIcon(size: 1024), to: "assets/icon/mirage-1024.png")

let iconSet: [(String, Int)] = [
    ("icon_16x16.png", 16),
    ("icon_16x16@2x.png", 32),
    ("icon_32x32.png", 32),
    ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128),
    ("icon_128x128@2x.png", 256),
    ("icon_256x256.png", 256),
    ("icon_256x256@2x.png", 512),
    ("icon_512x512.png", 512),
    ("icon_512x512@2x.png", 1024),
]
for (name, size) in iconSet {
    write(drawIcon(size: size), to: "build/AppIcon.iconset/\(name)")
}

let androidMipmaps: [(String, Int)] = [
    ("mdpi", 48),
    ("hdpi", 72),
    ("xhdpi", 96),
    ("xxhdpi", 144),
    ("xxxhdpi", 192),
]
for (density, size) in androidMipmaps {
    write(
        drawIcon(size: size),
        to: "android/app/src/main/res/mipmap-\(density)/ic_launcher.png"
    )
}

for scope in ["AppScope", "entry/src/main"] {
    let media = "harmony/\(scope)/resources/base/media"
    write(drawLayer(size: 1024, foreground: true), to: "\(media)/foreground.png")
    write(drawLayer(size: 1024, foreground: false), to: "\(media)/background.png")
}
write(drawIcon(size: 144), to: "harmony/entry/src/main/resources/base/media/startIcon.png")
