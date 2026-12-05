import SwiftUI

// 소리 공방·별밤 마을 놀이들이 함께 쓰는 붓: 용수철, 꾸민 방, 밤하늘, 나무 단추, 빛무리.

/// 튕겨서 넘쳤다가 자리 잡는 값(용수철)
struct QdSpring {
    var x = 0.0, v = 0.0
    mutating func step(_ to: Double, _ dt: Double, k: Double = 220, c: Double = 15) {
        guard dt > 0 else { return }
        v += ((to - x) * k - v * c) * dt; x += v * dt
    }
}

enum Qd {
    static func C(_ h: UInt32, _ o: Double = 1) -> Color { Color(hex: h, opacity: o) }
    /// (확인용) JOMUL_DEMO=1…: 놀이마다 중간·끝 모습을 바로 보여 준다
    static let demo = Int(ProcessInfo.processInfo.environment["JOMUL_DEMO"] ?? "") ?? 0

    /// 큰 화면(아이패드)인가: 장난감은 손에 맞는 크기로 두고 남는 자리는 방을 꾸민다
    static func big(_ W: Double, _ H: Double) -> Bool { min(W, H) > 600 }
    /// 장난감이 놓이는 칸: 화면이 커도 maxW×maxH를 넘지 않고 가운데(세로는 at 비율)에 놓인다
    static func stage(_ W: Double, _ H: Double, maxW: Double, maxH: Double, at: Double = 0.5) -> CGRect {
        let w = min(W, maxW), h = min(H, maxH)
        return CGRect(x: (W - w) / 2, y: (H - h) * at, width: w, height: h)
    }

    /// 0…1을 부드럽게(천천히 떠나 천천히 닿는다)
    static func ease(_ x: Double) -> Double { let t = clamp(x, 0, 1); return t * t * (3 - 2 * t) }
    /// 뛰어올랐다 내려앉는 몸짓: a는 0…1. (높이, 가로 늘임, 세로 늘임) — 웅크렸다(예비) 길게 뛰고 납작하게 앉는다
    static func hop(_ a: Double) -> (up: Double, sx: Double, sy: Double) {
        guard a > 0, a < 1 else { return (0, 1, 1) }
        if a < 0.14 { let q = sin(a / 0.14 * .pi); return (0, 1 + 0.12 * q, 1 - 0.16 * q) }          // 웅크림
        if a < 0.78 { let q = (a - 0.14) / 0.64, h = sin(q * .pi); return (h, 1 - 0.08 * h, 1 + 0.12 * h) }   // 솟음
        let q = (a - 0.78) / 0.22, s = sin(q * .pi) * (1 - q * 0.5)                                   // 착지
        return (0, 1 + 0.14 * s, 1 - 0.16 * s)
    }

    /// 부드러운 빛무리
    static func glow(_ ctx: GraphicsContext, _ x: Double, _ y: Double, _ r: Double, _ c: Color, _ o: Double = 0.5) {
        guard r > 0, o > 0.005 else { return }
        ctx.fill(ellipsePath(x, y, r, r), with: .radialGradient(Gradient(colors: [c.opacity(o), c.opacity(o * 0.45), c.opacity(0)]),
                                                               center: CGPoint(x: x, y: y), startRadius: 0, endRadius: r))
    }

    /// 위쪽과 아래쪽 모서리 둥글기가 다른 네모
    static func topRound(_ r: CGRect, top: Double, bottom: Double) -> Path {
        let t = min(top, r.width / 2, r.height / 2), b = min(bottom, r.width / 2, r.height / 2)
        var p = Path()
        p.move(to: CGPoint(x: r.minX, y: r.minY + t))
        p.addArc(center: CGPoint(x: r.minX + t, y: r.minY + t), radius: t, startAngle: .degrees(180), endAngle: .degrees(270), clockwise: false)
        p.addArc(center: CGPoint(x: r.maxX - t, y: r.minY + t), radius: t, startAngle: .degrees(270), endAngle: .degrees(0), clockwise: false)
        p.addArc(center: CGPoint(x: r.maxX - b, y: r.maxY - b), radius: b, startAngle: .degrees(0), endAngle: .degrees(90), clockwise: false)
        p.addArc(center: CGPoint(x: r.minX + b, y: r.maxY - b), radius: b, startAngle: .degrees(90), endAngle: .degrees(180), clockwise: false)
        p.closeSubpath()
        return p
    }

    // MARK: 방

    /// 벽지 바른 벽 + 걸레받이 + 나무 바닥. pattern: 0 민무늬, 1 세로줄, 2 물방울, 3 타일
    static func room(_ ctx: GraphicsContext, _ W: Double, _ H: Double, wall: UInt32, tint: UInt32, floor: UInt32, floorY: Double, pattern: Int = 1) {
        let fy = H * floorY, u = min(W, H, 520)
        ctx.fill(Path(CGRect(x: -BLEED, y: -BLEED, width: W + BLEED * 2, height: H + BLEED * 2)), with: .color(C(wall)))
        var w = ctx; w.clip(to: Path(CGRect(x: -BLEED, y: -BLEED, width: W + BLEED * 2, height: fy + BLEED)))
        let tc = C(tint, 0.5)
        switch pattern {
        case 1:
            let s = u * 0.16
            var x = -BLEED - (-BLEED).truncatingRemainder(dividingBy: s)
            while x < W + BLEED { w.fill(Path(CGRect(x: x, y: -BLEED, width: s * 0.5, height: fy + BLEED)), with: .color(tc)); x += s }
        case 2:
            let s = u * 0.15
            var row = 0, y = fy - s * 0.6
            while y > -BLEED {
                var x = -BLEED + (row % 2 == 0 ? 0 : s / 2) - (-BLEED).truncatingRemainder(dividingBy: s)
                while x < W + BLEED { w.fill(ellipsePath(x, y, s * 0.11, s * 0.11), with: .color(tc)); x += s }
                y -= s * 0.8; row += 1
            }
        case 3:
            let s = u * 0.15
            var row = 0, y = fy - s
            while y > -BLEED - s {
                var x = -BLEED + (row % 2 == 0 ? 0 : s / 2) - (-BLEED).truncatingRemainder(dividingBy: s)
                while x < W + BLEED { w.fill(Path(roundedRect: CGRect(x: x + 3, y: y + 3, width: s - 6, height: s - 6), cornerRadius: s * 0.1), with: .color(tc)); x += s }
                y -= s; row += 1
            }
        default: break
        }
        // 바닥: 널빤지
        let fl = C(floor)
        ctx.fill(Path(CGRect(x: -BLEED, y: fy, width: W + BLEED * 2, height: H - fy + BLEED)), with: .color(fl))
        var f = ctx; f.clip(to: Path(CGRect(x: -BLEED, y: fy, width: W + BLEED * 2, height: H - fy + BLEED)))
        let ph = max(26, u * 0.085)
        var row = 0, y = fy
        while y < H + BLEED {
            if row % 2 == 1 { f.fill(Path(CGRect(x: -BLEED, y: y, width: W + BLEED * 2, height: ph)), with: .color(.black.opacity(0.035))) }
            var x = -BLEED + Double((row * 37) % 100) / 100 * u * 0.5
            while x < W + BLEED { f.fill(Path(roundedRect: CGRect(x: x, y: y + ph * 0.2, width: 3, height: ph * 0.6), cornerRadius: 1.5), with: .color(.black.opacity(0.07))); x += u * 0.62 }
            y += ph; row += 1
        }
        // 걸레받이와 바닥에 지는 벽 그늘
        ctx.fill(Path(CGRect(x: -BLEED, y: fy - u * 0.028, width: W + BLEED * 2, height: u * 0.028)), with: .color(.white.opacity(0.75)))
        ctx.fill(Path(CGRect(x: -BLEED, y: fy - 3, width: W + BLEED * 2, height: 3)), with: .color(.black.opacity(0.08)))
        ctx.fill(Path(CGRect(x: -BLEED, y: fy, width: W + BLEED * 2, height: u * 0.03)), with: .linearGradient(
            Gradient(colors: [.black.opacity(0.1), .black.opacity(0)]), startPoint: CGPoint(x: 0, y: fy), endPoint: CGPoint(x: 0, y: fy + u * 0.03)))
    }

    /// 창문: 틀·하늘·구름·커튼. night 0…1
    static func window(_ ctx: GraphicsContext, _ r: CGRect, t: Double, night: Double = 0, curtain: UInt32 = 0xe9a6b0, arch: Bool = false) {
        let w = r.width, rad = arch ? w / 2 : w * 0.08
        let frame = topRound(r.insetBy(dx: -w * 0.06, dy: -w * 0.06), top: rad + w * 0.06, bottom: w * 0.05)
        let glass = topRound(r, top: rad, bottom: w * 0.03)
        ctx.fill(frame.offsetBy(dx: 0, dy: 3), with: .color(.black.opacity(0.08)))
        ctx.fill(frame, with: .color(C(0xfbf6ea)))
        ctx.fill(glass, with: .linearGradient(Gradient(colors: [C(0xa9d8f0), C(0xe4f4fa)]), startPoint: CGPoint(x: 0, y: r.minY), endPoint: CGPoint(x: 0, y: r.maxY)))
        if night > 0.01 { ctx.fill(glass, with: .linearGradient(Gradient(colors: [C(0x232a55, night), C(0x4a4f8a, night)]), startPoint: CGPoint(x: 0, y: r.minY), endPoint: CGPoint(x: 0, y: r.maxY))) }
        var c = ctx; c.clip(to: glass)
        // 먼 언덕과 흘러가는 구름
        c.fill(ellipsePath(r.minX + w * 0.3, r.maxY + w * 0.12, w * 0.6, w * 0.34), with: .color(C(0x9fd3a8, 1 - night * 0.6)))
        c.fill(ellipsePath(r.minX + w * 0.85, r.maxY + w * 0.16, w * 0.5, w * 0.34), with: .color(C(0x86c598, 1 - night * 0.6)))
        for j in 0..<2 {
            let x = r.minX + ((t * 0.012 + Double(j) * 0.55).truncatingRemainder(dividingBy: 1.4) - 0.2) * w, y = r.minY + r.height * (0.28 + Double(j) * 0.2), s = w * (0.13 - Double(j) * 0.03)
            for (dx, k) in [(-1.0, 0.7), (0.0, 1.0), (1.0, 0.75)] { c.fill(ellipsePath(x + dx * s * 0.8, y + (1 - k) * s * 0.5, s * k, s * k * 0.7), with: .color(.white.opacity(0.9 - night * 0.6))) }
        }
        if night > 0.3 { for j in 0..<5 { let q = Double(j) * 0.618; c.fill(ellipsePath(r.minX + (q * 3.1).truncatingRemainder(dividingBy: 1) * w, r.minY + (q * 1.7).truncatingRemainder(dividingBy: 1) * r.height * 0.6, 2.2, 2.2), with: .color(.white.opacity(night * (0.5 + 0.4 * sin(t * 2 + q * 9))))) } }
        // 창살
        ctx.fill(Path(CGRect(x: r.midX - w * 0.025, y: r.minY, width: w * 0.05, height: r.height)), with: .color(C(0xfbf6ea)))
        ctx.fill(Path(CGRect(x: r.minX, y: r.minY + r.height * 0.5 - w * 0.025, width: w, height: w * 0.05)), with: .color(C(0xfbf6ea)))
        // 창턱
        ctx.fill(Path(roundedRect: CGRect(x: r.minX - w * 0.14, y: r.maxY + w * 0.03, width: w * 1.28, height: w * 0.09), cornerRadius: w * 0.03), with: .color(C(0xfbf6ea)))
        ctx.fill(Path(roundedRect: CGRect(x: r.minX - w * 0.14, y: r.maxY + w * 0.09, width: w * 1.28, height: w * 0.03), cornerRadius: w * 0.015), with: .color(.black.opacity(0.08)))
        // 커튼(양옆으로 묶은)
        if curtain != 0 {
            let cc = C(curtain)
            for s in [-1.0, 1.0] {
                let x0 = r.midX + s * w * 0.62, x1 = r.midX + s * w * 0.3, sway = sin(t * 0.9 + s) * w * 0.012
                var p = Path()
                p.move(to: CGPoint(x: x0, y: r.minY - w * 0.14)); p.addLine(to: CGPoint(x: x1, y: r.minY - w * 0.14))
                p.addQuadCurve(to: CGPoint(x: x0 - s * w * 0.06 + sway, y: r.minY + r.height * 0.62), control: CGPoint(x: x1 + s * w * 0.02, y: r.minY + r.height * 0.42))
                p.addQuadCurve(to: CGPoint(x: x0 + sway, y: r.maxY + w * 0.1), control: CGPoint(x: x0 - s * w * 0.14, y: r.minY + r.height * 0.85))
                p.closeSubpath()
                ctx.fill(p, with: .color(cc))
                var fold = Path(); fold.move(to: CGPoint(x: x0 - s * w * 0.1, y: r.minY - w * 0.1)); fold.addQuadCurve(to: CGPoint(x: x0 - s * w * 0.05 + sway, y: r.minY + r.height * 0.6), control: CGPoint(x: x0 - s * w * 0.13, y: r.minY + r.height * 0.36))
                ctx.stroke(fold, with: .color(.white.opacity(0.28)), style: StrokeStyle(lineWidth: w * 0.035, lineCap: .round))
                ctx.fill(ellipsePath(x0 - s * w * 0.05 + sway, r.minY + r.height * 0.62, w * 0.045, w * 0.045), with: .color(C(0xf5c93a)))
            }
            ctx.fill(Path(roundedRect: CGRect(x: r.midX - w * 0.7, y: r.minY - w * 0.19, width: w * 1.4, height: w * 0.07), cornerRadius: w * 0.035), with: .color(C(0xc99a62)))
            for s in [-1.0, 1.0] { ctx.fill(ellipsePath(r.midX + s * w * 0.7, r.minY - w * 0.155, w * 0.05, w * 0.05), with: .color(C(0xb58a58))) }
        }
    }

    /// 바닥에 깐 둥근 깔개
    static func rug(_ ctx: GraphicsContext, _ x: Double, _ y: Double, _ rx: Double, _ ry: Double, _ a: UInt32, _ b: UInt32) {
        ctx.fill(ellipsePath(x, y + ry * 0.08, rx * 1.02, ry * 1.02), with: .color(.black.opacity(0.08)))
        ctx.fill(ellipsePath(x, y, rx, ry), with: .color(C(a)))
        ctx.fill(ellipsePath(x, y, rx * 0.8, ry * 0.8), with: .color(C(b)))
        ctx.fill(ellipsePath(x, y, rx * 0.56, ry * 0.56), with: .color(C(a)))
    }

    /// 벽에 건 그림 액자. kind: 0 산과 해, 1 꽃, 2 음표, 3 배
    static func picture(_ ctx: GraphicsContext, _ r: CGRect, kind: Int, tilt: Double = 0) {
        var g = ctx; g.translateBy(x: r.midX, y: r.midY); g.rotate(by: .radians(tilt))
        let w = r.width, h = r.height, d = Pen(g: g, k: w)
        let hh = h / w
        d.r(-0.5, -hh / 2 + 0.04, 1, hh, 0.06, .black.opacity(0.08))
        d.r(-0.5, -hh / 2, 1, hh, 0.06, C(0xc99a62)); d.r(-0.42, -hh / 2 + 0.08, 0.84, hh - 0.16, 0.03, C(0xfbf6ea))
        switch kind {
        case 1:
            d.l([(0, hh * 0.3), (0, -0.02)], C(0x4fb8a0), 0.05)
            for j in 0..<5 { let a = Double(j) / 5 * TAU; d.e(cos(a) * 0.12, -0.08 + sin(a) * 0.12, 0.09, 0.09, C(0xe9a6b0)) }
            d.e(0, -0.08, 0.07, 0.07, C(0xf5c93a))
        case 2:
            d.e(-0.12, 0.12, 0.11, 0.085, C(0x9a7fd0), -0.4); d.r(-0.04, -0.2, 0.045, 0.32, 0.02, C(0x9a7fd0))
            d.e(0.14, 0.04, 0.11, 0.085, C(0x9a7fd0), -0.4); d.r(0.22, -0.26, 0.045, 0.3, 0.02, C(0x9a7fd0)); d.l([(-0.02, -0.19), (0.24, -0.25)], C(0x9a7fd0), 0.06)
        case 3:
            d.r(-0.42, 0.1, 0.84, hh / 2 - 0.18, 0.02, C(0xa9d8f0))
            d.p([(-0.24, 0.02), (0.24, 0.02), (0.15, 0.16), (-0.15, 0.16)], C(0xe8604a)); d.l([(0, 0.02), (0, -0.24)], C(0x5a3d26), 0.03); d.p([(0.02, -0.24), (0.2, -0.04), (0.02, -0.04)], C(0xf5c93a))
        default:
            d.e(0.16, -0.1, 0.09, 0.09, C(0xf5c93a))
            d.p([(-0.42, hh / 2 - 0.08), (-0.14, -0.06), (0.1, hh / 2 - 0.08)], C(0x8fd3a0)); d.p([(-0.1, hh / 2 - 0.08), (0.18, 0.04), (0.42, hh / 2 - 0.08)], C(0x6fbf9a))
        }
    }

    /// 화분: 잎이 살랑인다
    static func plant(_ ctx: GraphicsContext, _ x: Double, _ y: Double, k: Double, t: Double, pot: UInt32 = 0xe8604a) {
        Backdrops.shadow(ctx, x, y, k * 0.6)
        let d = ctx.pen(x, y, k: k)
        for (j, a) in [-0.75, -0.3, 0.2, 0.7].enumerated() {
            let sw = a + sin(t * 1.1 + Double(j)) * 0.05
            let leaf = d.turned(0, -0.7, sw)
            leaf.e(0, -0.62, 0.2, 0.62, C(j % 2 == 0 ? 0x4fb8a0 : 0x6fca9a)); leaf.l([(0, -0.1), (0, -1.0)], C(0x3a9a86, 0.6), 0.03)
        }
        d.p([(-0.5, -0.8), (0.5, -0.8), (0.38, 0), (-0.38, 0)], C(pot)); d.r(-0.56, -0.92, 1.12, 0.2, 0.08, C(pot)); d.r(-0.56, -0.92, 1.12, 0.07, 0.035, .white.opacity(0.25))
    }

    /// 줄에 매단 세모 깃발
    static func bunting(_ ctx: GraphicsContext, from a: CGPoint, to b: CGPoint, sag: Double, n: Int, t: Double, colors: [UInt32] = [0xe8604a, 0xf5c93a, 0x4fb8a0, 0x4fa3dc, 0x9a7fd0]) {
        func pt(_ f: Double) -> CGPoint { CGPoint(x: a.x + (b.x - a.x) * f, y: a.y + (b.y - a.y) * f + sin(f * .pi) * sag) }
        var line = Path(); line.move(to: a)
        for j in 1...20 { line.addLine(to: pt(Double(j) / 20)) }
        ctx.stroke(line, with: .color(C(0xb58a58)), style: StrokeStyle(lineWidth: 3, lineCap: .round))
        let fw = hypot(b.x - a.x, b.y - a.y) / Double(n) * 0.36
        for j in 0..<n {
            let p = pt((Double(j) + 0.5) / Double(n)), sw = sin(t * 1.6 + Double(j) * 0.9) * 0.12
            var g = ctx; g.translateBy(x: p.x, y: p.y); g.rotate(by: .radians(sw))
            var f = Path(); f.move(to: CGPoint(x: -fw, y: 0)); f.addLine(to: CGPoint(x: fw, y: 0)); f.addLine(to: CGPoint(x: 0, y: fw * 2.1)); f.closeSubpath()
            g.fill(f, with: .color(C(colors[j % colors.count])))
        }
    }

    // MARK: 밤

    /// 밤하늘: 위에서 아래로 밝아지는 하늘 + 크기가 다른 별
    static func night(_ ctx: GraphicsContext, _ W: Double, _ H: Double, top: UInt32, bottom: UInt32, hz: Double, t: Double, stars: Int = 70, starO: Double = 1) {
        ctx.fill(Path(CGRect(x: -BLEED, y: -BLEED, width: W + BLEED * 2, height: H + BLEED * 2)), with: .linearGradient(
            Gradient(colors: [C(top), C(bottom)]), startPoint: CGPoint(x: 0, y: -BLEED * 0.3), endPoint: CGPoint(x: 0, y: H * hz)))
        guard starO > 0.01 else { return }
        for i in 0..<stars {
            let q = Double(i) * 0.6180339, x = -40 + (q * 7.3).truncatingRemainder(dividingBy: 1) * (W + 80), y = -40 + (q * 3.17).truncatingRemainder(dividingBy: 1) * (H * hz + 20)
            let big = i % 9 == 0, r = big ? 2.6 : 1.1 + Double(i % 3) * 0.45, o = (0.35 + 0.55 * abs(sin(t * (0.6 + Double(i % 5) * 0.2) + q * 20))) * starO
            ctx.fill(ellipsePath(x, y, r, r), with: .color(.white.opacity(o)))
            if big { ctx.fill(ellipsePath(x, y, r * 3, r * 3), with: .color(.white.opacity(o * 0.12))) }
        }
    }

    /// 굽이진 언덕 한 겹(화면 밖까지). y는 언덕 마루 높이, amp는 굽이 크기
    static func hill(_ ctx: GraphicsContext, _ W: Double, _ H: Double, y: Double, amp: Double, phase: Double, waves: Double = 1.5, _ c: Color) {
        var p = Path()
        p.move(to: CGPoint(x: -BLEED, y: H + BLEED))
        let n = 40
        for j in 0...n {
            let x = -BLEED + (W + BLEED * 2) * Double(j) / Double(n)
            p.addLine(to: CGPoint(x: x, y: y - sin(x / max(1, W) * .pi * waves + phase) * amp))
        }
        p.addLine(to: CGPoint(x: W + BLEED, y: H + BLEED)); p.closeSubpath()
        ctx.fill(p, with: .color(c))
    }
    static func hillY(_ W: Double, x: Double, y: Double, amp: Double, phase: Double, waves: Double = 1.5) -> Double { y - sin(x / max(1, W) * .pi * waves + phase) * amp }

    /// 초승달(얼굴): 살짝 끄덕인다
    static func moon(_ ctx: GraphicsContext, _ x: Double, _ y: Double, r: Double, t: Double, o: Double = 1, sleepy: Bool = true) {
        var g = ctx; g.opacity = o
        glow(g, x, y, r * 2.6, C(0xfff3c4), 0.35)
        var m = g; m.translateBy(x: x, y: y); m.rotate(by: .radians(sin(t * 0.7) * 0.06))
        let d = Pen(g: m, k: r)
        d.e(0, 0, 1, 1, C(0xf9efc4))
        for (cx, cy, s) in [(-0.42, -0.36, 0.17), (0.4, 0.34, 0.14), (0.34, -0.5, 0.09), (-0.5, 0.42, 0.1)] { d.e(cx, cy, s, s, C(0xecdfa6)) }
        if sleepy { for s in [-1.0, 1.0] { d.l([(s * 0.3 - 0.13, -0.02), (s * 0.3, 0.05), (s * 0.3 + 0.13, -0.02)], .ink, 0.055) } }
        else { d.eyes(0, -0.02, 0.3, 0.09) }
        d.smile(0, 0.22, 0.14); d.blush(0, 0.2, 0.55)
    }

    // MARK: 단추

    /// 둥근 나무 단추: since는 누른 뒤 지난 시간(통 튄다). 그림은 반지름을 단위로 그린다.
    static func button(_ ctx: GraphicsContext, _ x: Double, _ y: Double, r: Double, since: Double, t: Double, on: Bool = false, _ icon: (Pen) -> Void) {
        let pop = since < 0.45 ? sin(since / 0.45 * .pi) * (1 - since / 0.45) * 0.22 : 0, press = since < 0.1 ? 0.07 : 0
        let s = 1 + pop - press + 0.015 * sin(t * 2.2 + x * 0.01)
        ctx.fill(ellipsePath(x, y + r * 0.16, r * 1.02, r * 0.98), with: .color(.black.opacity(0.14)))
        var g = ctx; g.translateBy(x: x, y: y); g.scaleBy(x: s, y: s)
        let d = Pen(g: g, k: r)
        if on { d.e(0, 0.02, 1.14, 1.14, C(0xf5c93a)) }
        d.e(0, 0.09, 1, 1, C(0xb58a58)); d.e(0, 0, 1, 1, .maple)
        d.e(0, -0.04, 0.86, 0.84, C(0xf7ead0)); d.e(-0.36, -0.5, 0.3, 0.14, .white.opacity(0.5), -0.6)
        icon(d)
    }
}
