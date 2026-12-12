import AppKit

// Logo: siyah zemin, üstten sarkan gradyan çentik
let px = 1024
let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8, samplesPerPixel: 4,
                           hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
func rgb(_ v: Int) -> NSColor {
    NSColor(srgbRed: CGFloat(v >> 16 & 255) / 255, green: CGFloat(v >> 8 & 255) / 255, blue: CGFloat(v & 255) / 255, alpha: 1)
}

let tile = NSBezierPath(roundedRect: NSRect(x: 100, y: 100, width: 824, height: 824), xRadius: 186, yRadius: 186)
tile.addClip()
rgb(0x000000).setFill()
tile.fill()

// çentik
let n = NSBezierPath()
let top: CGFloat = 924, bottom: CGFloat = 690, left: CGFloat = 232, right: CGFloat = 792, t: CGFloat = 46, r: CGFloat = 84
n.move(to: NSPoint(x: left - t, y: top))
n.curve(to: NSPoint(x: left, y: top - t), controlPoint1: NSPoint(x: left - t / 3, y: top), controlPoint2: NSPoint(x: left, y: top - t / 3))
n.line(to: NSPoint(x: left, y: bottom + r))
n.appendArc(withCenter: NSPoint(x: left + r, y: bottom + r), radius: r, startAngle: 180, endAngle: 270)
n.line(to: NSPoint(x: right - r, y: bottom))
n.appendArc(withCenter: NSPoint(x: right - r, y: bottom + r), radius: r, startAngle: 270, endAngle: 360)
n.line(to: NSPoint(x: right, y: top - t))
n.curve(to: NSPoint(x: right + t, y: top), controlPoint1: NSPoint(x: right, y: top - t / 3), controlPoint2: NSPoint(x: right + t / 3, y: top))
n.close()
NSGradient(colors: [rgb(0xFF9A52), rgb(0xD92E82), rgb(0x7B2FF7)])!.draw(in: n, angle: 0)

try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: "logo.png"))
