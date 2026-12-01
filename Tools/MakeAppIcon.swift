// Draws Deep's app icon in code and writes the asset catalog.
//
//   swift Tools/MakeAppIcon.swift FocusTimer/Assets.xcassets/AppIcon.appiconset
//
// The design: a deep-ocean gradient, a three-quarter progress ring in lagoon to iris,
// and the SF Symbol "water.waves" in the center. It writes the three 1024 pt images iOS 18 uses
// (default, dark and tinted). Xcode makes every device size from them at build time.

import AppKit
import CoreGraphics
import Foundation

enum Variant: String, CaseIterable {
    case standard = "AppIcon.png"
    case dark = "AppIcon-Dark.png"
    case tinted = "AppIcon-Tinted.png"
}

func color(_ hex: UInt32, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(
        srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
        green: CGFloat((hex >> 8) & 0xFF) / 255,
        blue: CGFloat(hex & 0xFF) / 255,
        alpha: alpha
    )
}

func drawIcon(_ variant: Variant, size: Int) -> Data? {
    let s = CGFloat(size)
    guard let ctx = CGContext(
        data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
        space: CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB(),
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ) else { return nil }

    let space = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()

    // Background
    let backgroundColors: [CGColor]
    switch variant {
    case .standard: backgroundColors = [color(0x0B1A3A), color(0x0A0E1F)]
    case .dark: backgroundColors = [color(0x05070F), color(0x000000)]
    case .tinted: backgroundColors = [color(0x000000), color(0x000000)]
    }
    if let gradient = CGGradient(colorsSpace: space, colors: backgroundColors as CFArray, locations: [0, 1]) {
        ctx.drawLinearGradient(gradient, start: CGPoint(x: 0, y: s), end: CGPoint(x: s, y: 0), options: [])
    }

    // A soft glow behind the ring
    if variant != .tinted, let glow = CGGradient(
        colorsSpace: space,
        colors: [color(0x34D1C6, variant == .dark ? 0.18 : 0.32), color(0x34D1C6, 0)] as CFArray,
        locations: [0, 1]
    ) {
        ctx.drawRadialGradient(glow, startCenter: CGPoint(x: s / 2, y: s / 2), startRadius: 0,
                               endCenter: CGPoint(x: s / 2, y: s / 2), endRadius: s * 0.48, options: [])
    }

    // Ring track and progress arc
    let center = CGPoint(x: s / 2, y: s / 2)
    let radius = s * 0.30
    let lineWidth = s * 0.075
    ctx.setLineWidth(lineWidth)
    ctx.setLineCap(.round)
    ctx.setStrokeColor(variant == .tinted ? color(0xFFFFFF, 0.25) : color(0xFFFFFF, 0.10))
    ctx.addArc(center: center, radius: radius, startAngle: 0, endAngle: .pi * 2, clockwise: false)
    ctx.strokePath()

    let start = CGFloat.pi / 2
    let end = start - .pi * 1.5
    ctx.saveGState()
    ctx.addArc(center: center, radius: radius, startAngle: start, endAngle: end, clockwise: true)
    ctx.replacePathWithStrokedPath()
    ctx.clip()
    let arcColors = variant == .tinted
        ? [color(0xFFFFFF), color(0xBFBFBF)]
        : [color(0x34D1C6), color(0x8B7CFF)]
    if let arcGradient = CGGradient(colorsSpace: space, colors: arcColors as CFArray, locations: [0, 1]) {
        ctx.drawLinearGradient(arcGradient, start: CGPoint(x: s * 0.2, y: s * 0.8), end: CGPoint(x: s * 0.8, y: s * 0.2), options: [])
    }
    ctx.restoreGState()

    // Center symbol
    let config = NSImage.SymbolConfiguration(pointSize: s * 0.20, weight: .semibold)
    if let symbol = NSImage(systemSymbolName: "water.waves", accessibilityDescription: nil)?.withSymbolConfiguration(config) {
        let tinted = NSImage(size: symbol.size, flipped: false) { rect in
            symbol.draw(in: rect)
            NSColor.white.set()
            rect.fill(using: .sourceAtop)
            return true
        }
        var rect = CGRect(origin: .zero, size: tinted.size)
        if let cg = tinted.cgImage(forProposedRect: &rect, context: nil, hints: nil) {
            let w = tinted.size.width
            let h = tinted.size.height
            ctx.draw(cg, in: CGRect(x: (s - w) / 2, y: (s - h) / 2, width: w, height: h))
        }
    }

    guard let image = ctx.makeImage() else { return nil }
    let rep = NSBitmapImageRep(cgImage: image)
    return rep.representation(using: .png, properties: [:])
}

let arguments = CommandLine.arguments
guard arguments.count > 1 else {
    FileHandle.standardError.write(Data("usage: swift MakeAppIcon.swift <AppIcon.appiconset>\n".utf8))
    exit(1)
}
let output = URL(fileURLWithPath: arguments[1], isDirectory: true)
try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)

for variant in Variant.allCases {
    guard let data = drawIcon(variant, size: 1024) else {
        FileHandle.standardError.write(Data("could not draw \(variant.rawValue)\n".utf8))
        exit(1)
    }
    try data.write(to: output.appendingPathComponent(variant.rawValue))
}

let contents = """
{
  "images" : [
    { "filename" : "AppIcon.png", "idiom" : "universal", "platform" : "ios", "size" : "1024x1024" },
    { "appearances" : [ { "appearance" : "luminosity", "value" : "dark" } ], "filename" : "AppIcon-Dark.png", "idiom" : "universal", "platform" : "ios", "size" : "1024x1024" },
    { "appearances" : [ { "appearance" : "luminosity", "value" : "tinted" } ], "filename" : "AppIcon-Tinted.png", "idiom" : "universal", "platform" : "ios", "size" : "1024x1024" }
  ],
  "info" : { "author" : "xcode", "version" : 1 }
}
"""
try Data(contents.utf8).write(to: output.appendingPathComponent("Contents.json"))
