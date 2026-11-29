import AppKit

/// The Detour mark: a road that forks, with one branch taking the turn.
enum DetourIcon {
    /// Draws the mark into a square of side `size`, using the current stroke color.
    static func drawMark(in rect: NSRect, lineWidth: CGFloat) {
        let s = rect.width / 24
        func p(_ x: CGFloat, _ y: CGFloat) -> NSPoint {
            // Artwork is in a 24pt grid with y pointing down.
            NSPoint(x: rect.minX + x * s, y: rect.maxY - y * s)
        }
        let path = NSBezierPath()
        path.lineWidth = lineWidth
        path.lineCapStyle = .round
        path.lineJoinStyle = .round

        // Main road, straight up.
        path.move(to: p(9, 21))
        path.line(to: p(9, 3))
        // The detour: curves off to the right.
        path.move(to: p(9, 15))
        path.curve(to: p(19, 6), controlPoint1: p(9, 9), controlPoint2: p(13, 6))
        // Arrowhead on the detour.
        path.move(to: p(15.5, 2.5))
        path.line(to: p(19, 6))
        path.line(to: p(15.5, 9.5))
        path.stroke()
    }

    /// Monochrome template image for the menu bar (adapts to light and dark).
    static func menuBarImage() -> NSImage {
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: false) { rect in
            NSColor.black.setStroke()
            drawMark(in: rect, lineWidth: 1.9)
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = "Detour"
        return image
    }
}
