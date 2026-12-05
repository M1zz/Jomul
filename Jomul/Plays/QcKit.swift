import SwiftUI

// 배움 마당 여덟 놀이(누구 소리·색깔·하나 둘 셋·이게 뭘까·크게 작게·몸 놀이·버스·얼음)가 함께 쓰는 도구.
// 용수철, 두 톤 칠, 방·마당 배경 조각, 살아 있는 눈. 이름은 모두 Qc로 시작한다.

/// 넘쳤다 돌아오는 용수철 값. step(목표, dt)로 따라가고 kick으로 툭 친다.
struct QcSpring {
    var x: Double, v = 0.0
    init(_ x: Double = 0) { self.x = x }
    mutating func step(_ target: Double, _ dt: Double, k: Double = 180, c: Double = 13) {
        var left = dt
        while left > 0 { let h = min(left, 0.008); v += ((target - x) * k - v * c) * h; x += v * h; left -= h }
    }
    mutating func kick(_ dv: Double) { v += dv }
}

enum Qc {
    /// (확인용) JOMUL_DEMO=n 으로 놀이마다 중간·마친 모습으로 바로 간다
    static let demo = Int(ProcessInfo.processInfo.environment["JOMUL_DEMO"] ?? "") ?? 0

    /// 크기 단위: 아이패드에서도 장난감이 손에 잡히는 크기로 남도록 위를 막는다(넓어진 자리는 배경과 소품이 채운다)
    static func unit(_ W: Double, _ H: Double, cap: Double = 600) -> Double { min(W, H, cap) }
    /// 아이패드처럼 넉넉한 화면
    static func big(_ W: Double, _ H: Double) -> Bool { min(W, H) > 700 }

    static func c(_ hex: UInt32, _ o: Double = 1) -> Color { Color(hex: hex, opacity: o) }
    /// 같은 색의 그늘(f < 1)이나 빛(f > 1)
    static func tone(_ hex: UInt32, _ f: Double) -> Color {
        let r = Double((hex >> 16) & 0xff) / 255, g = Double((hex >> 8) & 0xff) / 255, b = Double(hex & 0xff) / 255
        if f <= 1 { return Color(.sRGB, red: r * f, green: g * f * (0.97 + 0.03 * f), blue: b * f, opacity: 1) }
        let w = min(1, f - 1)
        return Color(.sRGB, red: r + (1 - r) * w, green: g + (1 - g) * w, blue: b + (1 - b) * w, opacity: 1)
    }
    static func smooth(_ x: Double) -> Double { let t = clamp(x, 0, 1); return t * t * (3 - 2 * t) }
    /// 살짝 넘쳤다 돌아오는 0→1
    static func back(_ x: Double) -> Double { let t = clamp(x, 0, 1) - 1; return 1 + 2.7 * t * t * t + 1.7 * t * t }
    /// 통 하고 한 번 솟았다 가라앉는 값(0…1 사이 x)
    static func hopArc(_ x: Double) -> Double { x <= 0 || x >= 1 ? 0 : sin(x * .pi) }
    /// 눌렸다 흔들리며 가라앉는 값: age초 지난 뒤의 흔들림(-1…1)
    static func wobble(_ age: Double, dur: Double = 0.6, freq: Double = 26) -> Double { age < 0 || age >= dur ? 0 : sin(age * freq) * (1 - age / dur) * (1 - age / dur) }
    /// 가끔 깜빡
    static func blink(_ T: Double, _ seed: Double = 0) -> Bool { (T + seed * 1.37).truncatingRemainder(dividingBy: 3.4 + (seed * 0.61).truncatingRemainder(dividingBy: 1.3)) < 0.12 }

    // MARK: 칠

    /// 은은한 빛(힌트·불빛)
    static func glow(_ ctx: GraphicsContext, _ x: Double, _ y: Double, _ r: Double, _ c: Color, _ o: Double = 0.6) {
        ctx.fill(ellipsePath(x, y, r, r), with: .radialGradient(Gradient(colors: [c.opacity(o), c.opacity(o * 0.5), c.opacity(0)]), center: CGPoint(x: x, y: y), startRadius: 0, endRadius: r))
    }
    /// 발밑에 닿은 그림자(가운데가 짙고 가장자리가 흐리다)
    static func contact(_ ctx: GraphicsContext, _ x: Double, _ y: Double, _ rx: Double, _ o: Double = 0.2) {
        var g = ctx; g.translateBy(x: x, y: y); g.scaleBy(x: 1, y: 0.22)
        g.fill(ellipsePath(0, 0, rx, rx), with: .radialGradient(Gradient(colors: [Color(hex: 0x2f3b55, opacity: o), Color(hex: 0x2f3b55, opacity: o * 0.6), Color(hex: 0x2f3b55, opacity: 0)]), center: .zero, startRadius: 0, endRadius: rx))
    }
    /// 두 톤 칠: 위는 제 색, 아래쪽 가장자리는 그늘
    static func solid(_ ctx: GraphicsContext, _ p: Path, _ hex: UInt32, lift: Double, shade: Double = 0.84) {
        ctx.fill(p, with: .color(tone(hex, shade)))
        var g = ctx; g.clip(to: p)
        g.fill(p.offsetBy(dx: -lift * 0.25, dy: -lift), with: .color(c(hex)))
    }
    static func rrect(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ r: Double) -> Path {
        Path(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerRadius: min(r, w / 2, h / 2))
    }
    /// 나뭇결 몇 줄(판자 위에)
    static func grain(_ ctx: GraphicsContext, _ r: CGRect, n: Int = 3, seed: Int = 0, o: Double = 0.1) {
        var g = ctx; g.clip(to: Path(r))
        for i in 0..<n {
            let f = (Double(i) + 0.5 + Double((seed * 7 + i * 3) % 5) * 0.08) / Double(n), y = r.minY + r.height * f
            var p = Path()
            p.move(to: CGPoint(x: r.minX, y: y))
            p.addCurve(to: CGPoint(x: r.maxX, y: y + r.height * 0.04), control1: CGPoint(x: r.minX + r.width * 0.3, y: y - r.height * 0.1), control2: CGPoint(x: r.minX + r.width * 0.7, y: y + r.height * 0.12))
            g.stroke(p, with: .color(Color(hex: 0x6b4526, opacity: o)), style: StrokeStyle(lineWidth: max(1.5, r.height * 0.035), lineCap: .round))
        }
    }

    // MARK: 방

    /// 방: 벽(무늬) + 걸레받이 + 마룻바닥. floorY는 바닥이 시작되는 높이(화면 좌표).
    /// pattern: 0 민무늬, 1 물방울, 2 세로줄, 3 작은 별
    static func room(_ ctx: GraphicsContext, _ W: Double, _ H: Double, floorY: Double, wall: UInt32, floor: UInt32, pattern: Int = 1, trim: UInt32 = 0xfbf6ea) {
        let all = CGRect(x: -BLEED, y: -BLEED, width: W + BLEED * 2, height: H + BLEED * 2)
        ctx.fill(Path(all), with: .linearGradient(Gradient(colors: [tone(wall, 1.12), c(wall)]), startPoint: CGPoint(x: 0, y: -BLEED), endPoint: CGPoint(x: 0, y: floorY)))
        let u = min(W, H), step = max(44, u * 0.15), mark = tone(wall, 0.94)
        var wg = ctx; wg.clip(to: Path(CGRect(x: -BLEED, y: -BLEED, width: W + BLEED * 2, height: floorY + BLEED)))
        if pattern == 2 {
            var x = -BLEED - (-BLEED).truncatingRemainder(dividingBy: step)
            while x < W + BLEED { wg.fill(Path(CGRect(x: x, y: -BLEED, width: step * 0.42, height: floorY + BLEED)), with: .color(mark.opacity(0.7))); x += step }
        } else if pattern != 0 {
            var row = 0, y = floorY - step * 0.6
            while y > -BLEED {
                var x = -BLEED - (-BLEED).truncatingRemainder(dividingBy: step) + (row % 2 == 0 ? 0 : step / 2)
                while x < W + BLEED {
                    if pattern == 1 { wg.fill(ellipsePath(x, y, step * 0.075, step * 0.075), with: .color(mark)) }
                    else { Pen(g: { var q = wg; q.translateBy(x: x, y: y); return q }(), k: step * 0.1).star(0, 0, 1, mark, 0.2) }
                    x += step
                }
                y -= step * 0.62; row += 1
            }
        }
        woodFloor(ctx, W, H, y: floorY, hex: floor)
        let bh = max(10, u * 0.035)                                      // 걸레받이
        ctx.fill(Path(CGRect(x: -BLEED, y: floorY - bh, width: W + BLEED * 2, height: bh)), with: .color(c(trim)))
        ctx.fill(Path(CGRect(x: -BLEED, y: floorY - bh * 0.22, width: W + BLEED * 2, height: bh * 0.22)), with: .color(tone(trim, 0.88)))
        ctx.fill(Path(CGRect(x: -BLEED, y: floorY, width: W + BLEED * 2, height: bh * 0.7)), with: .linearGradient(Gradient(colors: [Color(hex: 0x2f3b55, opacity: 0.14), Color(hex: 0x2f3b55, opacity: 0)]), startPoint: CGPoint(x: 0, y: floorY), endPoint: CGPoint(x: 0, y: floorY + bh * 0.7)))
    }
    /// 마룻바닥: 앞으로 올수록 넓어지는 판자
    static func woodFloor(_ ctx: GraphicsContext, _ W: Double, _ H: Double, y: Double, hex: UInt32) {
        let bottom = H + BLEED
        ctx.fill(Path(CGRect(x: -BLEED, y: y, width: W + BLEED * 2, height: bottom - y)), with: .linearGradient(Gradient(colors: [tone(hex, 0.93), c(hex), tone(hex, 1.06)]), startPoint: CGPoint(x: 0, y: y), endPoint: CGPoint(x: 0, y: H)))
        var g = ctx; g.clip(to: Path(CGRect(x: -BLEED, y: y, width: W + BLEED * 2, height: bottom - y)))
        let n = 9, cx = W / 2, span = max(W, 420) * 0.17
        for i in -n...n {                                                // 소실점으로 모이는 판자 이음
            var p = Path()
            p.move(to: CGPoint(x: cx + Double(i) * span, y: y)); p.addLine(to: CGPoint(x: cx + Double(i) * span * 3.2, y: bottom))
            g.stroke(p, with: .color(tone(hex, 0.8).opacity(0.5)), lineWidth: 2)
        }
        var d = (H - y) * 0.2, yy = y
        for j in 0..<6 {                                                 // 판자 마디
            yy += d; d *= 1.5
            for i in stride(from: -n, through: n, by: 2) {
                let f = (yy - y) / max(1, bottom - y), k = 1 + 2.2 * f, x0 = cx + (Double(i) + (j % 2 == 0 ? 0 : 1)) * span * k
                g.fill(rrect(x0 + 3, yy, span * k - 6, 2.5, 1.2), with: .color(tone(hex, 0.8).opacity(0.45)))
            }
        }
    }
    /// 창문: 하늘과 흘러가는 구름, 창틀과 커튼. rect는 유리 자리.
    static func window(_ ctx: GraphicsContext, _ r: CGRect, t: Double, curtain: UInt32 = 0xf2b8a0, night: Double = 0) {
        let w = Double(r.width), h = Double(r.height), fr = max(6, w * 0.06)
        ctx.fill(rrect(r.minX - fr, r.minY - fr, w + fr * 2, h + fr * 2.2, fr * 0.8), with: .color(Color(hex: 0xfbf6ea)))
        let glass = rrect(r.minX, r.minY, w, h, fr * 0.4)
        ctx.fill(glass, with: .linearGradient(Gradient(colors: [Color(hex: 0x9fd3ee), Color(hex: 0xdff1f7)]), startPoint: CGPoint(x: 0, y: r.minY), endPoint: CGPoint(x: 0, y: r.maxY)))
        var g = ctx; g.clip(to: glass)
        g.fill(ellipsePath(r.minX + w * 0.5, r.maxY + h * 0.25, w * 0.8, h * 0.5), with: .color(Color(hex: 0xa8dfb4)))
        g.fill(ellipsePath(r.minX + w * 0.1, r.maxY + h * 0.2, w * 0.5, h * 0.42), with: .color(Color(hex: 0x8fd3a0)))
        for i in 0..<2 {
            let x = r.minX + (t * (5 + Double(i) * 3) + Double(i) * w * 0.7).truncatingRemainder(dividingBy: w * 1.6) - w * 0.3
            cloud(g, x, r.minY + h * (0.25 + 0.22 * Double(i)), w * (0.16 - 0.04 * Double(i)))
        }
        if night > 0.01 { g.fill(Path(r), with: .color(Color(hex: 0x24304f, opacity: night * 0.85))) }
        g.fill(Path(CGRect(x: r.minX, y: r.minY, width: w, height: h * 0.12)), with: .color(Color(hex: 0x2f3b55, opacity: 0.08)))
        ctx.fill(Path(CGRect(x: r.midX - fr * 0.3, y: r.minY, width: fr * 0.6, height: h)), with: .color(Color(hex: 0xfbf6ea)))
        ctx.fill(Path(CGRect(x: r.minX, y: r.midY - fr * 0.3, width: w, height: fr * 0.6)), with: .color(Color(hex: 0xfbf6ea)))
        ctx.fill(rrect(r.minX - fr * 1.6, r.maxY + fr * 0.6, w + fr * 3.2, fr * 1.1, fr * 0.4), with: .color(Color(hex: 0xefe4cc)))
        for s in [-1.0, 1.0] {                                           // 묶어 둔 커튼
            let x0 = s < 0 ? Double(r.minX) - fr * 1.5 : Double(r.maxX) + fr * 1.5, sway = sin(t * 0.9 + s) * w * 0.012
            var p = Path()
            p.move(to: CGPoint(x: x0, y: r.minY - fr * 1.6))
            p.addLine(to: CGPoint(x: x0 - s * w * 0.34, y: r.minY - fr * 1.6))
            p.addQuadCurve(to: CGPoint(x: x0 - s * w * 0.1 + sway, y: r.minY + h * 0.62), control: CGPoint(x: x0 - s * w * 0.32, y: r.minY + h * 0.4))
            p.addQuadCurve(to: CGPoint(x: x0 - s * w * 0.16 + sway, y: r.maxY + fr * 0.4), control: CGPoint(x: x0 - s * w * 0.05, y: r.minY + h * 0.8))
            p.addLine(to: CGPoint(x: x0, y: r.maxY + fr * 0.4)); p.closeSubpath()
            ctx.fill(p, with: .color(c(curtain)))
            var cg = ctx; cg.clip(to: p)
            for j in 1..<3 { cg.fill(Path(CGRect(x: x0 - s * w * 0.11 * Double(j) - 2, y: r.minY - fr * 2, width: 4, height: h * 1.3)), with: .color(tone(curtain, 0.88).opacity(0.7))) }
            ctx.fill(rrect(x0 - s * w * 0.13 + sway - w * 0.045, r.minY + h * 0.6, w * 0.09, fr * 0.9, fr * 0.4), with: .color(tone(curtain, 0.8)))
        }
        ctx.fill(rrect(r.minX - fr * 2.4, r.minY - fr * 2.3, w + fr * 4.8, fr * 0.9, fr * 0.45), with: .color(Color(hex: 0xc99a62)))
    }
    /// 타원 깔개(테두리 줄무늬)
    static func rug(_ ctx: GraphicsContext, _ x: Double, _ y: Double, _ rx: Double, _ ry: Double, _ hex: UInt32, ring: UInt32 = 0xfbf6ea) {
        ctx.fill(ellipsePath(x, y + ry * 0.07, rx, ry), with: .color(Color(hex: 0x2f3b55, opacity: 0.1)))
        ctx.fill(ellipsePath(x, y, rx, ry), with: .color(c(hex)))
        ctx.stroke(ellipsePath(x, y, rx * 0.84, ry * 0.84), with: .color(c(ring).opacity(0.75)), lineWidth: max(3, rx * 0.035))
        ctx.fill(ellipsePath(x, y, rx * 0.6, ry * 0.6), with: .color(tone(hex, 1.14)))
    }
    /// 액자(안 그림은 draw가 그린다: 가운데가 원점, 반 너비 1 단위 k)
    static func frame(_ ctx: GraphicsContext, _ x: Double, _ y: Double, _ w: Double, _ h: Double, tilt: Double = 0, wood: UInt32 = 0xc99a62, paper: UInt32 = 0xfbf6ea, _ draw: (Pen) -> Void) {
        var g = ctx; g.translateBy(x: x, y: y); g.rotate(by: .radians(tilt))
        let b = max(4, w * 0.08)
        g.fill(rrect(-w / 2 - b, -h / 2 - b + 3, w + b * 2, h + b * 2, b * 0.7), with: .color(Color(hex: 0x2f3b55, opacity: 0.12)))
        g.fill(rrect(-w / 2 - b, -h / 2 - b, w + b * 2, h + b * 2, b * 0.7), with: .color(c(wood)))
        g.fill(rrect(-w / 2, -h / 2, w, h, b * 0.3), with: .color(c(paper)))
        var q = g; q.clip(to: Path(CGRect(x: -w / 2, y: -h / 2, width: w, height: h)))
        draw(Pen(g: q, k: w / 2))
    }
    /// 화분의 풀
    static func plant(_ ctx: GraphicsContext, _ x: Double, _ y: Double, _ k: Double, t: Double, pot: UInt32 = 0xe8604a) {
        let d = Pen(g: { var q = ctx; q.translateBy(x: x, y: y); return q }(), k: k)
        contact(ctx, x, y, k * 0.6)
        for (i, a) in [-0.75, -0.35, 0.0, 0.4, 0.8].enumerated() {
            let sw = a + sin(t * 1.1 + Double(i)) * 0.04, len = 1.25 - abs(a) * 0.35
            d.turned(0, -0.7, sw).e(0, -len / 2, 0.17, len / 2, i % 2 == 0 ? c(0x5fbf7a) : c(0x4fa873))
        }
        d.p([(-0.42, -0.78), (0.42, -0.78), (0.3, 0), (-0.3, 0)], tone(pot, 0.86)); d.p([(-0.42, -0.78), (0.3, -0.78), (0.2, 0), (-0.3, 0)], c(pot))
        d.r(-0.48, -0.9, 0.96, 0.2, 0.08, c(pot)); d.r(-0.48, -0.9, 0.96, 0.07, 0.03, .white.opacity(0.25))
    }

    // MARK: 마당

    static func cloud(_ ctx: GraphicsContext, _ x: Double, _ y: Double, _ k: Double, _ o: Double = 0.95) {
        var p = Path()
        for q in [(-1.0, 0.1, 0.62), (-0.3, -0.3, 0.8), (0.55, -0.1, 0.68), (1.15, 0.18, 0.46)] { p.addEllipse(in: CGRect(x: x + (q.0 - q.2) * k, y: y + (q.1 - q.2) * k, width: q.2 * 2 * k, height: q.2 * 2 * k)) }
        p.addRoundedRect(in: CGRect(x: x - 1.5 * k, y: y + 0.05 * k, width: 3.05 * k, height: 0.62 * k), cornerSize: CGSize(width: 0.31 * k, height: 0.31 * k))
        ctx.fill(p, with: .color(.white.opacity(o)))
    }
    /// 웃는 해(살이 천천히 돈다)
    static func sun(_ ctx: GraphicsContext, _ x: Double, _ y: Double, _ r: Double, t: Double, face: Bool = true) {
        glow(ctx, x, y, r * 2.6, Color(hex: 0xfff3a0), 0.5)
        let d = Pen(g: { var q = ctx; q.translateBy(x: x, y: y); return q }(), k: r)
        for i in 0..<10 { d.turned(0, 0, Double(i) * TAU / 10 + t * 0.15).r(-0.09, -1.55 - sin(t * 2 + Double(i)) * 0.05, 0.18, 0.36, 0.09, c(0xf7d254)) }
        d.e(0, 0, 1, 1, c(0xf5c93a)); d.e(-0.12, -0.14, 0.82, 0.8, c(0xf9d862))
        if face { if blink(t, 2) { for s in [-1.0, 1.0] { d.l([(s * 0.34 - 0.12, -0.1), (s * 0.34 + 0.12, -0.1)], .ink, 0.07) } } else { d.eyes(0, -0.1, 0.34, 0.1) }; d.smile(0, 0.2, 0.2); d.blush(0, 0.18, 0.6) }
    }
    /// 부드러운 언덕 한 겹(화면 너비를 넘어 이어진다)
    static func hill(_ ctx: GraphicsContext, _ W: Double, _ H: Double, y: Double, amp: Double, phase: Double, _ color: Color, bumps: Double = 1.5) {
        var p = Path()
        p.move(to: CGPoint(x: -BLEED, y: H + BLEED)); p.addLine(to: CGPoint(x: -BLEED, y: y))
        var x = -BLEED
        while x <= W + BLEED { p.addLine(to: CGPoint(x: x, y: y - (sin(x / max(W, 300) * .pi * bumps + phase) * 0.5 + 0.5) * amp)); x += 12 }
        p.addLine(to: CGPoint(x: W + BLEED, y: H + BLEED)); p.closeSubpath()
        ctx.fill(p, with: .color(color))
    }
    /// 풀 한 포기
    static func tuft(_ ctx: GraphicsContext, _ x: Double, _ y: Double, _ k: Double, _ color: Color, t: Double = 0) {
        let d = Pen(g: { var q = ctx; q.translateBy(x: x, y: y); return q }(), k: k)
        for (i, a) in [-0.5, 0.0, 0.45].enumerated() { d.turned(0, 0, a + sin(t * 1.4 + x * 0.05 + Double(i)) * 0.07).p([(-0.16, 0), (0.16, 0), (0, -1.0 + abs(a) * 0.5)], color) }
    }
    /// 작은 꽃(줄기와 꽃잎)
    static func flower(_ ctx: GraphicsContext, _ x: Double, _ y: Double, _ k: Double, _ petal: Color, t: Double = 0, nod: Double = 0) {
        let d = Pen(g: { var q = ctx; q.translateBy(x: x, y: y); return q }(), k: k).turned(0, 0, sin(t * 1.2 + x * 0.03) * 0.06 + nod)
        d.l([(0, 0), (0, -1.1)], c(0x4fa873), 0.11); d.e(0.2, -0.45, 0.22, 0.09, c(0x5fbf7a), -0.5)
        for i in 0..<5 { let a = Double(i) * TAU / 5 + t * 0.2; d.e(cos(a) * 0.26, -1.2 + sin(a) * 0.26, 0.2, 0.2, petal) }
        d.e(0, -1.2, 0.15, 0.15, c(0xf5c93a))
    }
    /// 나무 울타리 한 줄(x0…x1)
    static func fence(_ ctx: GraphicsContext, _ x0: Double, _ x1: Double, _ y: Double, _ h: Double, hex: UInt32 = 0xfbf6ea) {
        let gap = h * 0.62, n = max(1, Int((x1 - x0) / gap))
        for f in [0.38, 0.72] { ctx.fill(rrect(x0 - gap * 0.3, y - h * f, x1 - x0 + gap * 0.6, h * 0.13, h * 0.05), with: .color(tone(hex, 0.9))) }
        for i in 0...n {
            let x = x0 + Double(i) * (x1 - x0) / Double(n), w = h * 0.24
            var p = Path()
            p.move(to: CGPoint(x: x - w / 2, y: y)); p.addLine(to: CGPoint(x: x - w / 2, y: y - h * 0.86)); p.addLine(to: CGPoint(x: x, y: y - h))
            p.addLine(to: CGPoint(x: x + w / 2, y: y - h * 0.86)); p.addLine(to: CGPoint(x: x + w / 2, y: y)); p.closeSubpath()
            ctx.fill(p, with: .color(c(hex)))
            ctx.fill(Path(CGRect(x: x + w * 0.2, y: y - h * 0.86, width: w * 0.3, height: h * 0.86)), with: .color(tone(hex, 0.9)))
        }
    }
    /// 줄에 매단 세모 깃발
    static func bunting(_ ctx: GraphicsContext, _ a: CGPoint, _ b: CGPoint, sag: Double, n: Int, t: Double, colors: [Color] = [.coral, .mustard, .sage, .sky, .plum]) {
        func at(_ f: Double) -> CGPoint { CGPoint(x: a.x + (b.x - a.x) * f, y: a.y + (b.y - a.y) * f + sin(f * .pi) * sag) }
        var line = Path(); line.move(to: a)
        for i in 1...24 { line.addLine(to: at(Double(i) / 24)) }
        ctx.stroke(line, with: .color(Color(hex: 0x8a6a4a)), style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
        let w = hypot(b.x - a.x, b.y - a.y) / Double(n) * 0.36
        for i in 0..<n {
            let p = at((Double(i) + 0.5) / Double(n)), sw = sin(t * 1.6 + Double(i) * 0.9) * 0.12
            let d = Pen(g: { var q = ctx; q.translateBy(x: p.x, y: p.y); q.rotate(by: .radians(sw)); return q }(), k: w)
            d.p([(-1, 0), (1, 0), (0, 1.9)], colors[i % colors.count]); d.p([(0.2, 0), (1, 0), (0, 1.9)], Color(hex: 0x2f3b55, opacity: 0.08))
        }
    }

    // MARK: 얼굴

    /// 살아 있는 눈: look(-1…1) 쪽을 보고, shut이면 감는다. wide는 놀랐을 때 커지는 정도(0…1).
    static func eyes(_ d: Pen, _ x: Double, _ y: Double, _ dx: Double, _ r: Double, look: CGPoint = .zero, shut: Bool = false, wide: Double = 0, happy: Bool = false) {
        for s in [-1.0, 1.0] {
            let ex = x + s * dx
            if happy { d.l([(ex - r * 1.1, y + r * 0.3), (ex, y - r * 0.6), (ex + r * 1.1, y + r * 0.3)], .ink, r * 0.55) }
            else if shut { d.l([(ex - r * 1.05, y), (ex + r * 1.05, y)], .ink, r * 0.5) }
            else {
                let q = r * (1 + wide * 0.35)
                d.e(ex + look.x * r * 0.35, y + look.y * r * 0.3, q, q * 1.15, .ink)
                d.e(ex + look.x * r * 0.35 - q * 0.32, y + look.y * r * 0.3 - q * 0.42, q * 0.34, q * 0.34, .white)
                d.e(ex + look.x * r * 0.35 + q * 0.3, y + look.y * r * 0.3 + q * 0.38, q * 0.15, q * 0.15, .white.opacity(0.7))
            }
        }
    }
    /// 톡 누른 자리에 번지는 고리(누름 답)
    static func ripple(_ ctx: GraphicsContext, _ x: Double, _ y: Double, age: Double, r: Double, _ c: Color = .white) {
        guard age >= 0, age < 0.45 else { return }
        let f = age / 0.45, q = r * (0.4 + 0.9 * (1 - (1 - f) * (1 - f)))
        ctx.stroke(ellipsePath(x, y, q, q), with: .color(c.opacity(0.7 * (1 - f))), lineWidth: max(2, r * 0.14 * (1 - f)))
    }
}

/// 빈 데를 눌러도 답하는 잔물결들(어느 놀이든 바탕에 깐다)
struct QcTaps {
    private var taps: [(x: Double, y: Double, t: Double, c: Color)] = []
    mutating func add(_ p: CGPoint, _ c: Color = .white) { taps.append((p.x, p.y, 0, c)); if taps.count > 12 { taps.removeFirst() } }
    mutating func tick(_ dt: Double) { for i in taps.indices { taps[i].t += dt }; taps.removeAll { $0.t > 0.45 } }
    func draw(_ ctx: GraphicsContext, r: Double = 34) { for t in taps { Qc.ripple(ctx, t.x, t.y, age: t.t, r: r, t.c) } }
}

/// 넓은 화면의 빈자리를 채우는 소품·친구들(Things). 누르면 저마다 폴짝 하고 소리를 낸다.
struct QcProps {
    struct P { var kind: K; var x: Double, y: Double, k: Double; var flip = false; var age = 9.0; var on = false }
    var list: [P] = []
    mutating func add(_ kind: K, _ x: Double, _ y: Double, _ k: Double, flip: Bool = false, on: Bool = false) { list.append(P(kind: kind, x: x, y: y, k: k, flip: flip, on: on)) }
    mutating func tick(_ dt: Double) { for i in list.indices { list[i].age += dt } }
    /// kinds를 주면 그 종류만(겹침 순서를 나눠 그릴 때)
    func draw(_ ctx: GraphicsContext, t: Double, only: Set<K>? = nil, except: Set<K>? = nil, lit: Bool? = nil) {
        for (i, p) in list.enumerated() {
            if let o = only, !o.contains(p.kind) { continue }
            if let e = except, e.contains(p.kind) { continue }
            let a = p.age < 0.6 ? p.age / 0.6 : 0
            let lift = p.kind.floats ? sin(t * 1.3 + Double(i) * 2) * p.k * 0.08 : 0, hop = p.kind.floats || p.kind == .pond ? 0 : sin(a * .pi) * p.k * 0.3
            let sq = a > 0 ? sin(a * 18) * 0.07 * (1 - a) : 0
            if !p.kind.floats && p.kind != .pond { Qc.contact(ctx, p.x, p.y + p.k * 0.03, p.k * (0.95 - hop / p.k * 0.6), 0.2) }
            ctx.thing(p.kind, p.x, p.y - hop + lift, k: p.k, t: t + Double(i), a: a, on: lit ?? p.on, flip: p.flip, sx: 1 + sq, sy: 1 - sq, shadow: false)
        }
    }
    /// 눌린 소품이 있으면 답하고 true
    mutating func tap(_ p: CGPoint, _ sparks: inout Sparks) -> Bool {
        for i in list.indices.reversed() {
            let q = list[i], top = q.kind.floats ? q.y - q.k * 1.7 : q.y - q.k * 2.1
            guard abs(p.x - q.x) < max(40, q.k * 1.0), p.y > top - 10, p.y < q.y + max(14, q.k * 0.3) else { continue }
            list[i].age = 0; if q.kind.toggles { list[i].on.toggle() }
            let n = PENTA[(i * 3 + 2) % PENTA.count]
            switch q.kind.feel.sound { case 1: S.bell(n * 2, 0.35); case 2: S.wood(n, 0.6); case 3: S.drop(n, 0.6); case 4: S.pop(); S.glass(n, 0.3); case 5: S.glass(n * 2, 0.5); default: S.boing(n, 0.5) }
            let kind = [0, 3, 2, 4, 4, 6, 5][q.kind.feel.bit], col: Color = [Color.mustard, .sky, .white, Color(hex: 0xf0a9b4), .white, .white, .ink][q.kind.feel.bit]
            for j in 0..<4 { sparks.add(kind, q.x + Double(j - 2) * q.k * 0.25, q.y - q.k * 1.2, vx: Double(j - 2) * 50 + 25, vy: -130 - Double(j % 2) * 40, life: 0.9, c: col, size: 0.8) }
            Haptic.buzz(5)
            return true
        }
        return false
    }
}

/// 우리를 보고 선 곰(몸 놀이·크게 작게가 함께 쓴다). 발밑 가운데가 원점, 키는 2.75k쯤.
struct QcBear {
    var look = CGPoint.zero, shut = false, happy = false, wide = 0.0
    var armL = 0.0, armR = 0.0                 // 팔을 바깥 위로 든 정도(라디안. 음수면 몸 앞으로 모은다)
    var footL = 0.0, footR = 0.0               // 발을 든 높이(k 단위)
    var ear = 0.0, earSide = 0.0               // 귀 쫑긋(흔들림 값), earSide ≠ 0이면 그쪽 귀만
    var nose = 0.0, mouth = 0.0, tummy = 0.0, breathe = 0.0, blush = 1.0, tilt = 0.0
    var armsFront = false
    var fur: UInt32 = 0xa9764a

    /// 손이 있는 자리(k 단위)
    func hand(_ s: Double) -> CGPoint {
        let th = s * (-0.42 - (s < 0 ? armL : armR))
        return CGPoint(x: s * 0.62 - sin(th) * 0.76, y: -1.4 + cos(th) * 0.76)
    }
    private func arms(_ d: Pen) {
        let brown = Qc.c(fur), brownD = Qc.tone(fur, 0.82), tan = Color(hex: 0xe6c79c)
        for s in [-1.0, 1.0] {
            let arm = d.turned(s * 0.62, -1.4, s * (-0.42 - (s < 0 ? armL : armR)))
            arm.e(0, 0.36, 0.2, 0.46, armsFront ? Qc.tone(fur, 0.93) : brown); arm.e(0, 0.74, 0.19, 0.17, brownD); arm.e(0, 0.76, 0.1, 0.08, tan)
        }
    }
    func draw(_ d: Pen) {
        let brown = Qc.c(fur), brownD = Qc.tone(fur, 0.82), tan = Color(hex: 0xe6c79c), tanD = Color(hex: 0xd4b084), dark = Color(hex: 0x4a3a2e)
        let br = 1 + breathe
        for s in [-1.0, 1.0] {                                           // 발
            let up = s < 0 ? footL : footR
            d.e(s * 0.42, -0.12 - up, 0.32, 0.18, brownD); d.e(s * 0.42, -0.1 - up, 0.17, 0.09, tan)
            for j in [-1.0, 0.0, 1.0] { d.e(s * 0.42 + j * 0.13, -0.22 - up + abs(j) * 0.02, 0.045, 0.04, tan) }
        }
        if !armsFront { arms(d) }
        d.e(0, -0.9, 0.76 * br, 0.8, brownD); d.e(-0.025, -0.94, 0.735 * br, 0.765, brown)                    // 몸통(아래가 그늘)
        d.e(0, -0.84, 0.47 * (1 + tummy) * br, 0.5 * (1 - tummy), tanD); d.e(-0.01, -0.87, 0.455 * (1 + tummy) * br, 0.475 * (1 - tummy), tan)
        d.e(0, -0.62, 0.04, 0.03, brownD)
        let h = d.turned(0, -1.5, tilt)                                  // 머리는 목을 축으로 갸웃
        for s in [-1.0, 1.0] {                                           // 귀
            let wg = earSide == 0 || earSide == s ? ear : 0
            h.e(s * (0.5 + wg), -1.0 - abs(wg) * 0.8, 0.23, 0.23, brown); h.e(s * (0.5 + wg), -1.0 - abs(wg) * 0.8, 0.12, 0.12, tan)
        }
        h.e(0, -0.47, 0.7, 0.62, brownD); h.e(-0.02, -0.505, 0.685, 0.6, brown); h.e(0, -0.34, 0.32, 0.25, tan)
        Qc.eyes(h, 0, -0.62, 0.27, 0.1, look: look, shut: shut, wide: wide, happy: happy)
        for s in [-1.0, 1.0] { h.e(s * 0.47, -0.43, 0.1 + blush * 0.012, 0.06 + blush * 0.012, Color(hex: 0xe9867a, opacity: min(0.85, 0.42 * blush))) }
        h.e(0, -0.44, 0.1 * (1 + nose * 0.7), 0.07 * (1 + nose * 0.5), dark); h.e(-0.03, -0.46, 0.03, 0.02, .white.opacity(0.6))
        if mouth > 0.05 { h.e(0, -0.2, 0.1 + mouth * 0.06, mouth * 0.13, dark); h.e(0, -0.2 + mouth * 0.07, 0.06, mouth * 0.05, .coral) }
        else if happy { h.p([(-0.13, -0.27), (0.13, -0.27), (0.09, -0.18), (0, -0.15), (-0.09, -0.18)], dark); h.e(0, -0.185, 0.06, 0.03, .coral) }
        else { h.smile(0, -0.26, 0.1) }
        if armsFront { arms(d) }
    }
}
