import AppKit

enum StatusIcon {
    /// Draws a crisp Retina template keycap icon with "Gh" and a subtle swap indicator.
    static func makeMenuBarIcon(isActive: Bool) -> NSImage {
        let size = NSSize(width: 24, height: 18)
        let image = NSImage(size: size, flipped: false) { rect in
            NSColor.black.setStroke()
            NSColor.black.setFill()

            // Outer keycap rounded rect
            let keyRect = NSRect(x: 1.0, y: 1.5, width: 22.0, height: 15.0)
            let keyPath = NSBezierPath(roundedRect: keyRect, xRadius: 4.0, yRadius: 4.0)
            keyPath.lineWidth = 1.4
            keyPath.stroke()

            // Subtle inner 3D keycap bottom lip
            let lipPath = NSBezierPath()
            lipPath.move(to: NSPoint(x: 3.5, y: 3.2))
            lipPath.line(to: NSPoint(x: 20.5, y: 3.2))
            lipPath.lineWidth = 0.8
            NSColor.black.withAlphaComponent(0.45).setStroke()
            lipPath.stroke()

            // "Gh" typography
            NSColor.black.setFill()
            let font = NSFont.systemFont(ofSize: 10.5, weight: .heavy)
            let attrs: [NSAttributedString.Key: Any] = [
                .font: font,
                .foregroundColor: NSColor.black
            ]
            let label = isActive ? "Gh" : "Gh!"
            let textSize = label.size(withAttributes: attrs)
            let textRect = NSRect(
                x: (rect.width - textSize.width) / 2.0 - (isActive ? 1.2 : 0.0),
                y: (rect.height - textSize.height) / 2.0 + 0.6,
                width: textSize.width,
                height: textSize.height
            )
            label.draw(in: textRect, withAttributes: attrs)

            // Tiny playful swap arrow in top-right corner when active
            if isActive {
                let arrow = NSBezierPath()
                arrow.move(to: NSPoint(x: 18.2, y: 13.0))
                arrow.line(to: NSPoint(x: 20.6, y: 13.0))
                arrow.line(to: NSPoint(x: 19.6, y: 14.2))
                arrow.move(to: NSPoint(x: 20.6, y: 11.4))
                arrow.line(to: NSPoint(x: 18.2, y: 11.4))
                arrow.line(to: NSPoint(x: 19.2, y: 10.2))
                arrow.lineWidth = 1.1
                arrow.lineCapStyle = .round
                arrow.lineJoinStyle = .round
                NSColor.black.setStroke()
                arrow.stroke()
            }

            return true
        }
        image.isTemplate = true
        return image
    }
}
