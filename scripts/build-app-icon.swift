#!/usr/bin/env swift
// Draws the GitNest icon: a compact nest outline holding a Git branch.
// Run from the repository root: `swift scripts/build-app-icon.swift`

import AppKit
import Foundation

let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
let appIcon = root.appendingPathComponent("App/Resources/Assets.xcassets/AppIcon.appiconset")
let menuIcon = root.appendingPathComponent("App/Resources/Assets.xcassets/MenuBarIcon.imageset")
try FileManager.default.createDirectory(at: appIcon, withIntermediateDirectories: true)
try FileManager.default.createDirectory(at: menuIcon, withIntermediateDirectories: true)

func bitmap(pixels: Int) -> NSBitmapImageRep {
    let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: pixels,
        pixelsHigh: pixels,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    )!
    rep.size = NSSize(width: pixels, height: pixels)
    return rep
}

func drawAppIcon(size: CGFloat, dark: Bool) -> NSImage {
    let pixels = Int(size)
    let rep = bitmap(pixels: pixels)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let rect = NSRect(x: 0, y: 0, width: size, height: size)
    let inset = size * 0.08
    let squircle = NSBezierPath(roundedRect: rect.insetBy(dx: inset, dy: inset), xRadius: size * 0.22, yRadius: size * 0.22)
    if dark {
        NSColor(calibratedRed: 0.12, green: 0.14, blue: 0.16, alpha: 1).setFill()
    } else {
        NSColor(calibratedRed: 0.93, green: 0.94, blue: 0.95, alpha: 1).setFill()
    }
    squircle.fill()

    let stroke = dark ? NSColor(calibratedWhite: 0.92, alpha: 1) : NSColor(calibratedWhite: 0.16, alpha: 1)
    stroke.setStroke()
    stroke.setFill()

    let nest = NSBezierPath()
    nest.lineWidth = max(1.2, size * 0.045)
    nest.lineCapStyle = .round
    let cx = size * 0.50
    nest.move(to: NSPoint(x: size * 0.22, y: size * 0.46))
    nest.curve(
        to: NSPoint(x: size * 0.78, y: size * 0.46),
        controlPoint1: NSPoint(x: size * 0.24, y: size * 0.22),
        controlPoint2: NSPoint(x: size * 0.76, y: size * 0.22)
    )
    nest.stroke()

    let branch = NSBezierPath()
    branch.lineWidth = max(1.2, size * 0.05)
    branch.lineCapStyle = .round
    branch.move(to: NSPoint(x: cx, y: size * 0.34))
    branch.line(to: NSPoint(x: cx, y: size * 0.70))
    branch.move(to: NSPoint(x: cx, y: size * 0.56))
    branch.line(to: NSPoint(x: size * 0.66, y: size * 0.68))
    branch.stroke()

    func node(_ x: CGFloat, _ y: CGFloat) {
        let r = size * 0.045
        NSBezierPath(ovalIn: NSRect(x: x - r, y: y - r, width: r * 2, height: r * 2)).fill()
    }
    node(cx, size * 0.34)
    node(cx, size * 0.70)
    node(size * 0.66, size * 0.68)

    NSGraphicsContext.restoreGraphicsState()
    let image = NSImage(size: NSSize(width: size, height: size))
    image.addRepresentation(rep)
    return image
}

func drawMenuIcon(size: CGFloat) -> NSImage {
    let pixels = Int(size)
    let rep = bitmap(pixels: pixels)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    NSColor.black.setStroke()
    NSColor.black.setFill()
    let nest = NSBezierPath()
    nest.lineWidth = max(1.0, size * 0.08)
    nest.lineCapStyle = .round
    nest.move(to: NSPoint(x: size * 0.16, y: size * 0.48))
    nest.curve(
        to: NSPoint(x: size * 0.84, y: size * 0.48),
        controlPoint1: NSPoint(x: size * 0.18, y: size * 0.16),
        controlPoint2: NSPoint(x: size * 0.82, y: size * 0.16)
    )
    nest.stroke()
    let branch = NSBezierPath()
    branch.lineWidth = max(1.0, size * 0.09)
    branch.lineCapStyle = .round
    branch.move(to: NSPoint(x: size * 0.50, y: size * 0.30))
    branch.line(to: NSPoint(x: size * 0.50, y: size * 0.78))
    branch.move(to: NSPoint(x: size * 0.50, y: size * 0.58))
    branch.line(to: NSPoint(x: size * 0.70, y: size * 0.74))
    branch.stroke()
    NSGraphicsContext.restoreGraphicsState()
    let image = NSImage(size: NSSize(width: size, height: size))
    image.addRepresentation(rep)
    image.isTemplate = true
    return image
}

func writePNG(_ image: NSImage, to url: URL) throws {
    guard let rep = image.representations.first as? NSBitmapImageRep,
          let data = rep.representation(using: .png, properties: [:])
    else {
        throw NSError(domain: "icon", code: 1)
    }
    try data.write(to: url)
}

let appSizes: [(String, CGFloat)] = [
    ("icon_16.png", 16),
    ("icon_16@2x.png", 32),
    ("icon_32.png", 32),
    ("icon_32@2x.png", 64),
    ("icon_128.png", 128),
    ("icon_128@2x.png", 256),
    ("icon_256.png", 256),
    ("icon_256@2x.png", 512),
    ("icon_512.png", 512),
    ("icon_512@2x.png", 1024),
]

for (name, size) in appSizes {
    try writePNG(drawAppIcon(size: size, dark: false), to: appIcon.appendingPathComponent(name))
}

try writePNG(drawMenuIcon(size: 18), to: menuIcon.appendingPathComponent("menubar.png"))
try writePNG(drawMenuIcon(size: 36), to: menuIcon.appendingPathComponent("menubar@2x.png"))
try? FileManager.default.removeItem(at: menuIcon.appendingPathComponent("menubar@3x.png"))

print("Wrote GitNest icons")
