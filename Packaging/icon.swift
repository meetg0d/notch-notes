// Draws the app icon, a sticky note hanging from the notch, at every size macOS asks for.
// Usage: swift icon.swift <folder.iconset>
import AppKit
import SwiftUI

let folder = URL(filePath: CommandLine.arguments[1], directoryHint: .isDirectory)
let sRGB = CGColorSpace(name: CGColorSpace.sRGB)!

func color(_ hex: UInt32, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(
        srgbRed: CGFloat(hex >> 16 & 0xFF) / 255,
        green: CGFloat(hex >> 8 & 0xFF) / 255,
        blue: CGFloat(hex & 0xFF) / 255,
        alpha: alpha
    )
}

func rounded(_ rect: CGRect, _ radius: CGFloat) -> CGPath {
    RoundedRectangle(cornerRadius: radius, style: .continuous).path(in: rect).cgPath
}

/// Everything is laid out on Apple's 1024 point icon grid, with the origin at the top left.
func icon(pixels: Int) -> CGImage {
    let context = CGContext(
        data: nil, width: pixels, height: pixels, bitsPerComponent: 8, bytesPerRow: 0,
        space: sRGB, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    )!
    let scale = CGFloat(pixels) / 1024
    context.translateBy(x: 0, y: CGFloat(pixels))
    context.scaleBy(x: scale, y: -scale)

    func fill(_ path: CGPath, _ fill: CGColor) {
        context.addPath(path)
        context.setFillColor(fill)
        context.fillPath()
    }
    func gradient(from top: (CGFloat, CGColor), to bottom: (CGFloat, CGColor)) {
        let gradient = CGGradient(colorsSpace: sRGB, colors: [top.1, bottom.1] as CFArray, locations: [0, 1])!
        context.drawLinearGradient(gradient, start: CGPoint(x: 0, y: top.0), end: CGPoint(x: 0, y: bottom.0), options: [])
    }

    // Tile
    let tile = CGRect(x: 100, y: 100, width: 824, height: 824)
    context.saveGState()
    context.setShadow(offset: CGSize(width: 0, height: -10 * scale), blur: 20 * scale, color: color(0x000000, 0.3))
    fill(rounded(tile, 185), color(0x8CC4EE))
    context.restoreGState()
    context.addPath(rounded(tile, 185))
    context.clip()
    gradient(from: (tile.minY, color(0xB4DCF8)), to: (tile.maxY, color(0x79B4E4)))

    // Note, with its loose corner turned up
    let note = CGRect(x: 237, y: 168, width: 550, height: 550), radius: CGFloat = 44, fold: CGFloat = 132
    let paper = CGMutablePath()
    paper.move(to: CGPoint(x: note.minX + radius, y: note.minY))
    paper.addArc(tangent1End: CGPoint(x: note.maxX, y: note.minY), tangent2End: CGPoint(x: note.maxX, y: note.maxY), radius: radius)
    paper.addLine(to: CGPoint(x: note.maxX, y: note.maxY - fold))
    paper.addLine(to: CGPoint(x: note.maxX - fold, y: note.maxY))
    paper.addArc(tangent1End: CGPoint(x: note.minX, y: note.maxY), tangent2End: CGPoint(x: note.minX, y: note.minY), radius: radius)
    paper.addArc(tangent1End: note.origin, tangent2End: CGPoint(x: note.maxX, y: note.minY), radius: radius)
    paper.closeSubpath()
    context.saveGState()
    context.setShadow(offset: CGSize(width: 0, height: -16 * scale), blur: 40 * scale, color: color(0x123A5C, 0.35))
    fill(paper, color(0xFADD72))
    context.restoreGState()

    let flap = CGMutablePath()
    flap.move(to: CGPoint(x: note.maxX, y: note.maxY - fold))
    flap.addArc(
        tangent1End: CGPoint(x: note.maxX - fold, y: note.maxY - fold),
        tangent2End: CGPoint(x: note.maxX - fold, y: note.maxY),
        radius: 34
    )
    flap.addLine(to: CGPoint(x: note.maxX - fold, y: note.maxY))
    flap.closeSubpath()
    fill(flap, color(0xDDB23A))

    let isSmall = pixels < 64
    let lines: [(y: CGFloat, width: CGFloat)] = isSmall ? [(350, 400), (500, 230)] : [(330, 410), (430, 410), (530, 220)]
    for line in lines {
        let height: CGFloat = isSmall ? 70 : 42
        fill(rounded(CGRect(x: 307, y: line.y, width: line.width, height: height), height / 2), color(0x372D07, 0.82))
    }

    // Notch, in the proportions of the real one
    let notch = CGRect(x: 322, y: 100, width: 380, height: isSmall ? 96 : 80), ear: CGFloat = 16, corner: CGFloat = 32
    let outline = CGMutablePath()
    outline.move(to: CGPoint(x: notch.minX - ear, y: notch.minY))
    outline.addArc(tangent1End: notch.origin, tangent2End: CGPoint(x: notch.minX, y: notch.maxY), radius: ear)
    outline.addArc(tangent1End: CGPoint(x: notch.minX, y: notch.maxY), tangent2End: CGPoint(x: notch.maxX, y: notch.maxY), radius: corner)
    outline.addArc(tangent1End: CGPoint(x: notch.maxX, y: notch.maxY), tangent2End: CGPoint(x: notch.maxX, y: notch.minY), radius: corner)
    outline.addArc(tangent1End: CGPoint(x: notch.maxX, y: notch.minY), tangent2End: CGPoint(x: notch.maxX + ear, y: notch.minY), radius: ear)
    outline.closeSubpath()
    fill(outline, color(0x000000))

    return context.makeImage()!
}

try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
for points in [16, 32, 128, 256, 512] {
    for density in [1, 2] {
        let image = NSBitmapImageRep(cgImage: icon(pixels: points * density))
        let name = "icon_\(points)x\(points)\(density == 2 ? "@2x" : "").png"
        try image.representation(using: .png, properties: [:])!.write(to: folder.appending(path: name))
    }
}
