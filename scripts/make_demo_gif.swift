// Renders docs/demo.gif: the Detour road rises, then forks, then says which sound goes where.
// Usage: swift scripts/make_demo_gif.swift [output.gif]
import AppKit
import ImageIO
import UniformTypeIdentifiers

let outPath = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "docs/demo.gif"
let width = 800, height = 400
// Near Spotify green (#1EBE5D), deliberately not their exact #1DB954 or #1ED760.
let background = CGColor(srgbRed: 0x1E / 255.0, green: 0xBE / 255.0, blue: 0x5D / 255.0, alpha: 1)
let ink = NSColor(srgbRed: 0.08, green: 0.08, blue: 0.08, alpha: 1)

// The mark uses the app icon's 24pt grid (y down), centered on the canvas.
let s: CGFloat = 13
let origin = CGPoint(x: CGFloat(width) / 2 - 14 * s, y: CGFloat(height) / 2 - 11.75 * s)
func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: origin.x + x * s, y: origin.y + y * s) }
func lerp(_ a: CGPoint, _ b: CGPoint, _ t: CGFloat) -> CGPoint { CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t) }
func easeOut(_ t: CGFloat) -> CGFloat { 1 - pow(1 - min(max(t, 0), 1), 3) }

func bezier(_ t: CGFloat) -> CGPoint {
    let (a, b, c, d) = (p(9, 15), p(9, 9), p(13, 6), p(19, 6))
    let u = 1 - t
    return CGPoint(
        x: u*u*u*a.x + 3*u*u*t*b.x + 3*u*t*t*c.x + t*t*t*d.x,
        y: u*u*u*a.y + 3*u*u*t*b.y + 3*u*t*t*c.y + t*t*t*d.y)
}

struct Frame { var bar, fork, arrow, left, right, fade: CGFloat; var delay: Double }

func render(_ f: Frame) -> CGImage {
    let ctx = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                        space: CGColorSpace(name: CGColorSpace.sRGB)!,
                        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    ctx.translateBy(x: 0, y: CGFloat(height)); ctx.scaleBy(x: 1, y: -1) // y down, like the grid
    ctx.setFillColor(background); ctx.fill(CGRect(x: 0, y: 0, width: width, height: height))

    ctx.setStrokeColor(ink.withAlphaComponent(f.fade).cgColor)
    ctx.setLineWidth(2.6 * s); ctx.setLineCap(.round); ctx.setLineJoin(.round)
    if f.bar > 0 { // The road comes up.
        ctx.move(to: p(9, 21)); ctx.addLine(to: lerp(p(9, 21), p(9, 3), f.bar)); ctx.strokePath()
    }
    if f.fork > 0 { // Then it forks.
        ctx.move(to: bezier(0))
        for i in 1...60 { ctx.addLine(to: bezier(f.fork * CGFloat(i) / 60)) }
        ctx.strokePath()
    }
    if f.arrow > 0 { // The detour gets its arrowhead.
        ctx.move(to: lerp(p(19, 6), p(15.5, 2.5), f.arrow)); ctx.addLine(to: p(19, 6))
        ctx.addLine(to: lerp(p(19, 6), p(15.5, 9.5), f.arrow)); ctx.strokePath()
    }

    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: true)
    func label(_ title: String, _ detail: String, alpha: CGFloat, at point: CGPoint, alignRight: Bool) {
        guard alpha > 0 else { return }
        let style = NSMutableParagraphStyle(); style.alignment = alignRight ? .right : .left
        let color = ink.withAlphaComponent(alpha * f.fade)
        let text = NSMutableAttributedString(string: title + "\n", attributes: [
            .font: NSFont.systemFont(ofSize: 26, weight: .bold), .foregroundColor: color, .paragraphStyle: style])
        text.append(NSAttributedString(string: detail, attributes: [
            .font: NSFont.systemFont(ofSize: 20, weight: .medium), .foregroundColor: color, .paragraphStyle: style]))
        let w: CGFloat = 260
        text.draw(in: CGRect(x: alignRight ? point.x - w : point.x, y: point.y - 4, width: w, height: 80))
    }
    label("Everything else", "stays on your Mac", alpha: f.left, at: CGPoint(x: p(9, 3).x - 34, y: p(9, 3).y - 14), alignRight: true)
    if f.right > 0 { // "Spotify / goes to your [Bluetooth] speaker", left-aligned after the arrow.
        let color = ink.withAlphaComponent(f.right * f.fade)
        let x = p(19, 6).x + 36, y = p(19, 6).y - 34
        let title = NSAttributedString(string: "Spotify", attributes: [.font: NSFont.systemFont(ofSize: 26, weight: .bold), .foregroundColor: color])
        title.draw(at: CGPoint(x: x, y: y))
        let detailFont = NSFont.systemFont(ofSize: 20, weight: .medium)
        let before = NSAttributedString(string: "goes to your ", attributes: [.font: detailFont, .foregroundColor: color])
        let after = NSAttributedString(string: " speaker", attributes: [.font: detailFont, .foregroundColor: color])
        let lineY = y + title.size().height + 1
        before.draw(at: CGPoint(x: x, y: lineY))
        // Bluetooth rune, sized to the capital letters and sitting on the text baseline.
        let h = detailFont.capHeight + 3, w = h * 0.55
        let baseline = lineY + detailFont.ascender
        let left = x + before.size().width + 1, top = baseline - h + 1.5, cx = left + w / 2
        ctx.saveGState()
        ctx.setStrokeColor(color.cgColor); ctx.setLineWidth(1.9); ctx.setLineCap(.round); ctx.setLineJoin(.round)
        ctx.move(to: CGPoint(x: left, y: top + h * 0.27))
        ctx.addLine(to: CGPoint(x: left + w, y: top + h * 0.75))
        ctx.addLine(to: CGPoint(x: cx, y: top + h))
        ctx.addLine(to: CGPoint(x: cx, y: top))
        ctx.addLine(to: CGPoint(x: left + w, y: top + h * 0.25))
        ctx.addLine(to: CGPoint(x: left, y: top + h * 0.73))
        ctx.strokePath()
        ctx.restoreGState()
        after.draw(at: CGPoint(x: left + w + 1, y: lineY))
    }
    NSGraphicsContext.restoreGraphicsState()
    return ctx.makeImage()!
}

// Timeline at 25 fps.
var frames: [Frame] = [Frame(bar: 0, fork: 0, arrow: 0, left: 0, right: 0, fade: 1, delay: 0.5)]
func steps(_ n: Int, _ make: (CGFloat) -> Frame) { for i in 1...n { frames.append(make(CGFloat(i) / CGFloat(n))) } }
steps(18) { Frame(bar: easeOut($0), fork: 0, arrow: 0, left: 0, right: 0, fade: 1, delay: 0.04) }
steps(18) { Frame(bar: 1, fork: easeOut($0), arrow: 0, left: 0, right: 0, fade: 1, delay: 0.04) }
steps(6) { Frame(bar: 1, fork: 1, arrow: easeOut($0), left: 0, right: 0, fade: 1, delay: 0.04) }
// Spotify's label first (it's the point), then everything else.
steps(8) { Frame(bar: 1, fork: 1, arrow: 1, left: 0, right: easeOut($0), fade: 1, delay: 0.04) }
frames[frames.count - 1].delay = 1.0 // Pause on the Spotify label before the next one.
steps(8) { Frame(bar: 1, fork: 1, arrow: 1, left: easeOut($0), right: 1, fade: 1, delay: 0.04) }
frames[frames.count - 1].delay = 2.6 // Hold the finished picture.
steps(8) { Frame(bar: 1, fork: 1, arrow: 1, left: 1, right: 1, fade: 1 - $0, delay: 0.04) }

let url = URL(fileURLWithPath: outPath)
guard let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.gif.identifier as CFString, frames.count, nil) else { fatalError("can't write \(outPath)") }
CGImageDestinationSetProperties(dest, [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFLoopCount: 0]] as CFDictionary)
for f in frames {
    CGImageDestinationAddImage(dest, render(f), [kCGImagePropertyGIFDictionary: [
        kCGImagePropertyGIFDelayTime: f.delay, kCGImagePropertyGIFUnclampedDelayTime: f.delay]] as CFDictionary)
}
guard CGImageDestinationFinalize(dest) else { fatalError("GIF encode failed") }
print("Wrote \(outPath) (\(frames.count) frames)")
