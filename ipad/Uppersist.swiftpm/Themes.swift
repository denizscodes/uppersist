import SwiftUI

let themes: [(id: String, name: String)] = [
    ("none", "Yok"), ("sunset", "Neon Gün Batımı"), ("stars", "Yıldızlı Gece"),
    ("aurora", "Kutup Işıkları"), ("rain", "Dijital Yağmur"), ("snow", "Kar"), ("lights", "Yılbaşı Işıkları")
]

// Sabit "rastgele" değer (0..1): her karede aynı yerde kalsın
private func rnd(_ i: Int, _ salt: Int) -> Double {
    let v = sin(Double(i * 127 + salt * 311) + 0.5) * 43758.5453
    return v - floor(v)
}

private func rgb(_ v: Int, _ a: Double = 1) -> Color {
    Color(.sRGB, red: Double(v >> 16 & 255) / 255, green: Double(v >> 8 & 255) / 255, blue: Double(v & 255) / 255, opacity: a)
}

private func dot(_ x: Double, _ y: Double, _ r: Double) -> Path {
    Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2))
}

func drawTheme(_ id: String, _ ctx: GraphicsContext, _ size: CGSize, _ t: Double) {
    let w = Double(size.width), h = Double(size.height)
    let all = Path(CGRect(origin: .zero, size: size))
    func gradient(_ colors: [Color]) {
        ctx.fill(all, with: .linearGradient(Gradient(colors: colors), startPoint: .zero, endPoint: CGPoint(x: 0, y: h)))
    }
    func line(_ a: CGPoint, _ b: CGPoint, _ color: Color, _ width: Double) {
        var p = Path(); p.move(to: a); p.addLine(to: b)
        ctx.stroke(p, with: .color(color), style: StrokeStyle(lineWidth: width, lineCap: .round))
    }

    switch id {
    case "sunset":
        gradient([rgb(0x2B0A4E), rgb(0xB5247A), rgb(0xFF8A4C)])
        let r = h * 0.55, cx = w * 0.68, base = h * 0.82
        var sun = ctx
        sun.clip(to: Path(CGRect(x: 0, y: 0, width: w, height: base)))
        sun.fill(dot(cx, base - r * 0.35, r), with: .linearGradient(Gradient(colors: [rgb(0xFFE66D), rgb(0xFF3D81)]),
                 startPoint: CGPoint(x: cx, y: base - r * 1.35), endPoint: CGPoint(x: cx, y: base)))
        for i in 0..<4 {
            sun.fill(Path(CGRect(x: cx - r, y: base - Double(i) * r * 0.2 - 3, width: r * 2, height: 3 - Double(i) * 0.5)), with: .color(rgb(0xB5247A)))
        }
        ctx.fill(Path(CGRect(x: 0, y: base, width: w, height: h - base)), with: .color(rgb(0x14032B)))
        for i in 0..<7 {
            let y = base + 2 + Double(i % 4) * (h - base) / 4
            let x = (rnd(i, 1) * w + t * 12).truncatingRemainder(dividingBy: w)
            line(CGPoint(x: x, y: y), CGPoint(x: x + 22, y: y), rgb(0x3DF2FF, 0.7), 1)
        }
        for (px, scale) in [(w * 0.1, 1.0), (w * 0.9, 0.8)] {
            let top = CGPoint(x: px + 6 * scale, y: h - h * 0.72 * scale)
            var trunk = Path()
            trunk.move(to: CGPoint(x: px, y: h))
            trunk.addQuadCurve(to: top, control: CGPoint(x: px - 4, y: h * 0.6))
            ctx.stroke(trunk, with: .color(rgb(0x0B0118)), lineWidth: 3 * scale)
            let sway = sin(t * 1.2 + px) * 2
            for (dx, dy) in [(-26.0, 8.0), (-18, -8), (0, -14), (19, -7), (26, 9)] {
                var leaf = Path()
                leaf.move(to: top)
                leaf.addQuadCurve(to: CGPoint(x: top.x + (dx + sway) * scale, y: top.y + dy * scale),
                                  control: CGPoint(x: top.x + dx * 0.5 * scale, y: top.y + (dy - 12) * scale))
                ctx.stroke(leaf, with: .color(rgb(0x0B0118)), style: StrokeStyle(lineWidth: 3 * scale, lineCap: .round))
            }
        }
    case "stars":
        gradient([rgb(0x02030F), rgb(0x141B4D)])
        for i in 0..<70 {
            let glow = 0.25 + 0.75 * abs(sin(t * (0.5 + rnd(i, 3)) + rnd(i, 4) * 6))
            let x = rnd(i, 1) * w, y = rnd(i, 2) * h, r = 0.5 + rnd(i, 5) * 1.1
            ctx.fill(dot(x, y, r), with: .color(.white.opacity(glow)))
            if i % 12 == 0 {
                line(CGPoint(x: x - r * 4, y: y), CGPoint(x: x + r * 4, y: y), .white.opacity(glow * 0.6), 0.6)
                line(CGPoint(x: x, y: y - r * 4), CGPoint(x: x, y: y + r * 4), .white.opacity(glow * 0.6), 0.6)
            }
        }
        let p = t.truncatingRemainder(dividingBy: 4) / 0.9
        if p < 1 {
            let n = Int(t / 4)
            let x = rnd(n, 7) * w * 0.7 + p * w * 0.35, y = rnd(n, 8) * h * 0.4 + p * h * 0.5
            line(CGPoint(x: x - 34, y: y - 14), CGPoint(x: x, y: y), .white.opacity(1 - p), 1.5)
        }
    case "aurora":
        gradient([rgb(0x01060F), rgb(0x062033)])
        var glow = ctx
        glow.addFilter(.blur(radius: 9))
        for (i, color) in [rgb(0x2CFFAA, 0.55), rgb(0x39A8FF, 0.5), rgb(0xB45CFF, 0.45)].enumerated() {
            var p = Path()
            let y = { (x: Double) in h * (0.3 + 0.18 * Double(i)) + sin(x / 55 + t * 0.7 + Double(i) * 2) * h * 0.18 }
            p.move(to: CGPoint(x: -10, y: y(-10)))
            for x in stride(from: -10.0, through: w + 10, by: 6) { p.addLine(to: CGPoint(x: x, y: y(x))) }
            glow.stroke(p, with: .color(color), lineWidth: h * 0.2)
        }
    case "rain":
        gradient([.black, rgb(0x001A08)])
        for i in 0..<Int(w / 11) {
            let head = (t * (30 + rnd(i, 1) * 50) + rnd(i, 2) * 500).truncatingRemainder(dividingBy: h + 90)
            for k in 0..<7 {
                let y = head - Double(k) * 11
                let char = (Int(t * 6) + i * 7 + k * 3) % 10
                ctx.draw(Text("\(char)").font(.system(size: 9, design: .monospaced))
                    .foregroundColor(k == 0 ? .white : rgb(0x2BFF66, 1 - Double(k) / 7)),
                         at: CGPoint(x: Double(i) * 11 + 6, y: y))
            }
        }
    case "snow":
        gradient([rgb(0x0C1E3A), rgb(0x35618E)])
        for i in 0..<60 {
            let y = (rnd(i, 2) * h + t * (8 + rnd(i, 3) * 18)).truncatingRemainder(dividingBy: h)
            let x = rnd(i, 1) * w + sin(t + Double(i)) * 5
            ctx.fill(dot(x, y, 0.8 + rnd(i, 4) * 1.4), with: .color(.white.opacity(0.85)))
        }
    case "lights":
        gradient([rgb(0x071108), rgb(0x10241A)])
        let wire = { (x: Double) in h - 14 + abs(sin(x / 40 * .pi / 1.5)) * 7 }
        var p = Path()
        p.move(to: CGPoint(x: 0, y: wire(0)))
        for x in stride(from: 0.0, through: w, by: 4) { p.addLine(to: CGPoint(x: x, y: wire(x))) }
        ctx.stroke(p, with: .color(rgb(0x3A5A40)), lineWidth: 1)
        let colors = [0xFF3B3B, 0xFFD23B, 0x3BFF7A, 0x3BB8FF, 0xFF5CD6]
        for (i, x) in stride(from: 14.0, through: w - 14, by: 20).enumerated() {
            let on = 0.35 + 0.65 * abs(sin(t * 2 + Double(i % 3) * 1.1))
            let c = colors[i % colors.count]
            ctx.fill(dot(x, wire(x) + 4, 8), with: .color(rgb(c, on * 0.25)))
            ctx.fill(dot(x, wire(x) + 4, 3), with: .color(rgb(c, on)))
        }
    default:
        break
    }
}

struct ThemeView: View {
    var id: String
    var animated: Bool

    var body: some View {
        if id != "none" {
            TimelineView(.animation(minimumInterval: 1 / 30, paused: !animated)) { context in
                let t = context.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 3600)
                Canvas { ctx, size in drawTheme(id, ctx, size, t) }
            }
        }
    }
}
