import AppKit

/// Draws the menu bar icon: an "F1" keycap. In function-keys mode the keycap
/// is filled (active look); in media mode it's an outline. When the engine is
/// disabled the whole glyph is dimmed.
enum MenuBarIcon {
    static let menuBarSize: CGFloat = 22

    static func image(mode: FKeyMode, enabled: Bool) -> NSImage {
        let size = NSSize(width: menuBarSize, height: menuBarSize)
        let image = NSImage(size: size, flipped: false) { rect in
            guard let ctx = NSGraphicsContext.current?.cgContext else { return false }
            ctx.saveGState()
            if !enabled {
                ctx.setAlpha(0.35)
            }

            let capRect = rect.insetBy(dx: 1.5, dy: 2.5)
            let radius: CGFloat = 4.5
            let capPath = NSBezierPath(roundedRect: capRect, xRadius: radius, yRadius: radius)

            let label = "F1" as NSString
            let font = NSFont.systemFont(ofSize: 9.5, weight: .bold)
            let attributes: [NSAttributedString.Key: Any] = [
                .font: font,
                .foregroundColor: NSColor.black,
            ]
            let textSize = label.size(withAttributes: attributes)
            let textOrigin = NSPoint(
                x: capRect.midX - textSize.width / 2,
                y: capRect.midY - textSize.height / 2
            )

            switch mode {
            case .function:
                // Filled keycap, text knocked out.
                NSColor.black.setFill()
                capPath.fill()
                ctx.setBlendMode(.clear)
                label.draw(at: textOrigin, withAttributes: attributes)
                ctx.setBlendMode(.normal)
            case .media:
                // Outlined keycap, solid text.
                capPath.lineWidth = 1.6
                NSColor.black.setStroke()
                capPath.stroke()
                label.draw(at: textOrigin, withAttributes: attributes)
            }

            ctx.restoreGState()
            return true
        }
        image.isTemplate = true
        return image
    }
}
