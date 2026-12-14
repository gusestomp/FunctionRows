// generate-icon.swift — renders the FunctionRows app icon into
// FunctionRows/Assets.xcassets/AppIcon.appiconset/ in all required sizes.
//
// Design: a single keyboard keycap labeled "F1" centered on the standard
// macOS squircle — same concept as the menu bar icon.
//
// Run: swiftc -o /tmp/generate-icon Scripts/generate-icon.swift -framework Cocoa && /tmp/generate-icon

import Cocoa

// MARK: - Drawing helpers

/// Superellipse (squircle-ish) path, n controls the corner roundness.
/// macOS icons use a continuous corner approximated well by n ≈ 4.7.
func superellipsePath(in rect: CGRect, exponent: CGFloat = 4.7, points: Int = 200) -> NSBezierPath {
    let path = NSBezierPath()
    let a = rect.width / 2, b = rect.height / 2
    let cx = rect.midX, cy = rect.midY
    for i in 0...points {
        let t = CGFloat(i) / CGFloat(points) * 2 * .pi
        let ct = cos(t), st = sin(t)
        let x = cx + a * pow(abs(ct), 2 / exponent) * (ct >= 0 ? 1 : -1)
        let y = cy + b * pow(abs(st), 2 / exponent) * (st >= 0 ? 1 : -1)
        if i == 0 { path.move(to: NSPoint(x: x, y: y)) } else { path.line(to: NSPoint(x: x, y: y)) }
    }
    path.close()
    return path
}

func renderIcon(pixels: CGFloat) -> NSImage {
    let size = NSSize(width: pixels, height: pixels)
    return NSImage(size: size, flipped: false) { rect in
        let scale = pixels / 1024

        // --- Background squircle: 824x824 centered on the 1024 canvas ------
        let bgSide = 824 * scale
        let bgRect = CGRect(
            x: (pixels - bgSide) / 2,
            y: (pixels - bgSide) / 2,
            width: bgSide,
            height: bgSide
        )
        let bgPath = superellipsePath(in: bgRect)

        // Graphite gradient, slightly lighter at the top
        let bgGradient = NSGradient(colors: [
            NSColor(calibratedRed: 0.23, green: 0.23, blue: 0.26, alpha: 1),
            NSColor(calibratedRed: 0.10, green: 0.10, blue: 0.12, alpha: 1),
        ])!
        bgGradient.draw(in: bgPath, angle: -90)

        // --- Keycap ---------------------------------------------------------
        let capSide = 520 * scale
        let capRect = CGRect(
            x: (pixels - capSide) / 2,
            y: (pixels - capSide) / 2 - 6 * scale,
            width: capSide,
            height: capSide
        )
        let capRadius = capSide * 0.14
        let capPath = NSBezierPath(roundedRect: capRect, xRadius: capRadius, yRadius: capRadius)

        // Drop shadow under the keycap
        NSGraphicsContext.current?.saveGraphicsState()
        let shadow = NSShadow()
        shadow.shadowColor = NSColor.black.withAlphaComponent(0.45)
        shadow.shadowOffset = NSSize(width: 0, height: -10 * scale)
        shadow.shadowBlurRadius = 18 * scale
        shadow.set()
        NSColor(calibratedRed: 0.80, green: 0.80, blue: 0.84, alpha: 1).setFill()
        capPath.fill()
        NSGraphicsContext.current?.restoreGraphicsState()

        // Keycap body: light gradient, top-down
        let capGradient = NSGradient(colors: [
            NSColor(calibratedRed: 0.99, green: 0.99, blue: 1.00, alpha: 1),
            NSColor(calibratedRed: 0.82, green: 0.82, blue: 0.86, alpha: 1),
        ])!
        capGradient.draw(in: capPath, angle: -90)

        // Subtle inset bezel — darker line just inside the keycap edge
        let bezel = NSBezierPath(
            roundedRect: capRect.insetBy(dx: 7 * scale, dy: 7 * scale),
            xRadius: capRadius * 0.85, yRadius: capRadius * 0.85
        )
        bezel.lineWidth = 2.5 * scale
        NSColor.black.withAlphaComponent(0.12).setStroke()
        bezel.stroke()

        // --- "F1" label ------------------------------------------------------
        let fontSize = capSide * 0.46
        let font = NSFont.systemFont(ofSize: fontSize, weight: .bold)
        let label = "F1" as NSString
        let attributes: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: NSColor(calibratedRed: 0.12, green: 0.12, blue: 0.15, alpha: 1),
        ]
        let textSize = label.size(withAttributes: attributes)
        // Center optically: cap height includes the bottom shadow lip, shift up a hair
        let textOrigin = NSPoint(
            x: capRect.midX - textSize.width / 2,
            y: capRect.midY - textSize.height / 2 + fontSize * 0.02
        )
        label.draw(at: textOrigin, withAttributes: attributes)

        return true
    }
}

func pngData(image: NSImage, pixels: CGFloat) -> Data? {
    guard let tiff = image.tiffRepresentation,
          let rep = NSBitmapImageRep(data: tiff) else { return nil }
    rep.size = NSSize(width: pixels, height: pixels)
    return rep.representation(using: .png, properties: [:])
}

// MARK: - Iconset generation

let setPath = "FunctionRows/Assets.xcassets/AppIcon.appiconset"
try? FileManager.default.createDirectory(atPath: setPath, withIntermediateDirectories: true)

// (idiom-size, scale, pixel size)
let slots: [(String, String, CGFloat)] = [
    ("16x16", "1x", 16),
    ("16x16", "2x", 32),
    ("32x32", "1x", 32),
    ("32x32", "2x", 64),
    ("128x128", "1x", 128),
    ("128x128", "2x", 256),
    ("256x256", "1x", 256),
    ("256x256", "2x", 512),
    ("512x512", "1x", 512),
    ("512x512", "2x", 1024),
]

var entries: [[String: String]] = []
for (size, scale, px) in slots {
    let image = renderIcon(pixels: px)
    let name = "icon-\(Int(px)).png"
    let out = "\(setPath)/\(name)"
    // Render through a bitmap rep at exact pixel dimensions for crisp output
    guard let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: Int(px), pixelsHigh: Int(px),
        bitsPerSample: 8, samplesPerPixel: 4,
        hasAlpha: true, isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0, bitsPerPixel: 0
    ) else { fatalError("no bitmap rep") }
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    image.draw(in: NSRect(x: 0, y: 0, width: px, height: px),
               from: NSRect(x: 0, y: 0, width: px, height: px),
               operation: .sourceOver, fraction: 1)
    NSGraphicsContext.restoreGraphicsState()
    guard let data = rep.representation(using: .png, properties: [:]) else { fatalError("no png") }
    try! data.write(to: URL(fileURLWithPath: out))
    entries.append(["size": size, "idiom": "mac", "filename": name, "scale": scale])
    print("wrote \(out)")
}

let contents: [String: Any] = [
    "images": entries,
    "info": ["author": "xcode", "version": 1],
]
let json = try! JSONSerialization.data(withJSONObject: contents, options: [.prettyPrinted, .sortedKeys])
try! json.write(to: URL(fileURLWithPath: "\(setPath)/Contents.json"))
print("wrote \(setPath)/Contents.json")
