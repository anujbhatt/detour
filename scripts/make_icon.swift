// Renders the Detour app icon (green, black detour arrow) as a 1024px PNG.
// Usage: swift scripts/make_icon.swift <output.png>
import AppKit

let outPath = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "icon_1024.png"
let size: CGFloat = 1024
let image = NSImage(size: NSSize(width: size, height: size), flipped: false) { rect in
    // macOS icon grid: 824pt rounded square centered in 1024.
    let inset: CGFloat = 100
    let tile = rect.insetBy(dx: inset, dy: inset)
    let shape = NSBezierPath(roundedRect: tile, xRadius: 185, yRadius: 185)
    NSColor(srgbRed: 0x1E / 255.0, green: 0xBE / 255.0, blue: 0x5D / 255.0, alpha: 1).setFill() // same green as docs/demo.gif
    shape.fill()

    // Same artwork as the menu bar mark, on a 24pt grid.
    let art = tile.insetBy(dx: 120, dy: 120)
    let s = art.width / 24
    func p(_ x: CGFloat, _ y: CGFloat) -> NSPoint { NSPoint(x: art.minX + x * s, y: art.maxY - y * s) }
    let path = NSBezierPath()
    path.lineWidth = 2.6 * s
    path.lineCapStyle = .round
    path.lineJoinStyle = .round
    path.move(to: p(9, 21)); path.line(to: p(9, 3))
    path.move(to: p(9, 15)); path.curve(to: p(19, 6), controlPoint1: p(9, 9), controlPoint2: p(13, 6))
    path.move(to: p(15.5, 2.5)); path.line(to: p(19, 6)); path.line(to: p(15.5, 9.5))
    NSColor(srgbRed: 0.08, green: 0.08, blue: 0.08, alpha: 1).setStroke()
    path.stroke()
    return true
}

guard let tiff = image.tiffRepresentation,
      let rep = NSBitmapImageRep(data: tiff),
      let png = rep.representation(using: .png, properties: [:]) else { fatalError("render failed") }
try! png.write(to: URL(fileURLWithPath: outPath))
print("Wrote \(outPath)")
