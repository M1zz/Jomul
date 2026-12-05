import SwiftUI

// 장난감 방 놀이 여덟(모양 맞추기·고리 쌓기·포개는 컵·망치 통통·구슬 길·깜짝 상자·팽이·쏙 상자)이 함께 쓰는 붓.
// 밀크페인트 칠, 나뭇결, 살아 있는 얼굴, 그리고 아늑한 놀이방 한구석을 그리는 소품들.

/// 칠 한 가지: 바탕색과 빛 받은 윗면·그늘진 밑면
struct QaPaint: Equatable {
    let hex: UInt32
    var c: Color { Color(hex: hex) }
    var hi: Color { Color(hex: Qa.mix(hex, 0xfff6e0, 0.3)) }
    var lo: Color { Color(hex: Qa.mix(hex, 0x4a2a3a, 0.2)) }
    var deep: Color { Color(hex: Qa.mix(hex, 0x3a2030, 0.38)) }
    static let coral = QaPaint(hex: 0xe8604a), mustard = QaPaint(hex: 0xf5c93a), sky = QaPaint(hex: 0x4fa3dc)
    static let sage = QaPaint(hex: 0x4fb8a0), plum = QaPaint(hex: 0x9a7fd0), cream = QaPaint(hex: 0xf4ecdc)
    static let rose = QaPaint(hex: 0xee8fa8)
    static let five: [QaPaint] = [.coral, .mustard, .sage, .sky, .plum]
}

/// 통통 튀는 용수철 값(넘쳤다가 돌아온다)
struct QaSpring {
    var x = 0.0, v = 0.0
    mutating func step(_ to: Double, _ dt: Double, k: Double = 190, d: Double = 13) { v += ((to - x) * k - v * d) * dt; x += v * dt }
    mutating func kick(_ dv: Double) { v += dv }
}

enum Qa {
    static let maple: UInt32 = 0xf2e0bd, beech: UInt32 = 0xe2bf8c, oak: UInt32 = 0xcf9f66, walnut: UInt32 = 0x7a5536

    static func mix(_ a: UInt32, _ b: UInt32, _ k: Double) -> UInt32 {
        func ch(_ s: UInt32) -> UInt32 { UInt32(Double((a >> s) & 0xff) * (1 - k) + Double((b >> s) & 0xff) * k) & 0xff }
        return ch(16) << 16 | ch(8) << 8 | ch(0)
    }
    static func col(_ h: UInt32, _ o: Double = 1) -> Color { Color(hex: h, opacity: o) }
    /// 늘 같은 값이 나오는 주사위(0…1)
    static func rnd(_ i: Int, _ j: Int = 0) -> Double {
        let v = sin(Double(i) * 127.1 + Double(j) * 311.7) * 43758.5453
        return v - floor(v)
    }
    static func rr(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ r: Double) -> Path {
        Path(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerRadius: min(r, min(w, h) / 2), style: .continuous)
    }
    static func poly(_ pts: [(Double, Double)]) -> Path {
        var p = Path()
        for (i, q) in pts.enumerated() { if i == 0 { p.move(to: CGPoint(x: q.0, y: q.1)) } else { p.addLine(to: CGPoint(x: q.0, y: q.1)) } }
        p.closeSubpath(); return p
    }
    /// 0→1을 살짝 넘쳤다 돌아오게(되튐)
    static func back(_ e: Double) -> Double { let c = 1.70158, x = clamp(e, 0, 1) - 1; return 1 + (c + 1) * x * x * x + c * x * x }
    static func smooth(_ e: Double) -> Double { let x = clamp(e, 0, 1); return x * x * (3 - 2 * x) }
    /// 눌린 뒤 지난 시간 a(초)로 만드는 통 튀는 떨림(1에서 시작해 잦아든다)
    static func jelly(_ a: Double, _ dur: Double = 0.5, _ freq: Double = 22) -> Double {
        a >= dur || a < 0 ? 0 : cos(a * freq) * pow(1 - a / dur, 2)
    }

    // MARK: 재료

    /// 칠한 덩어리: 위는 밝게, 아래는 어둡게(두 톤)
    static func solid(_ g: GraphicsContext, _ p: Path, _ paint: QaPaint) {
        let b = p.boundingRect
        g.fill(p, with: .linearGradient(Gradient(stops: [.init(color: paint.hi, location: 0), .init(color: paint.c, location: 0.4),
                                                         .init(color: paint.c, location: 0.62), .init(color: paint.lo, location: 1)]),
                                        startPoint: CGPoint(x: b.midX, y: b.minY), endPoint: CGPoint(x: b.midX, y: b.maxY)))
    }
    /// 둥근 덩어리(공·구슬): 왼쪽 위에서 빛
    static func ball(_ g: GraphicsContext, _ x: Double, _ y: Double, _ r: Double, _ paint: QaPaint) {
        g.fill(ellipsePath(x, y, r, r), with: .radialGradient(Gradient(stops: [.init(color: paint.hi, location: 0), .init(color: paint.c, location: 0.55), .init(color: paint.lo, location: 1)]),
                                                              center: CGPoint(x: x - r * 0.35, y: y - r * 0.4), startRadius: r * 0.05, endRadius: r * 1.45))
        g.fill(ellipsePath(x - r * 0.38, y - r * 0.46, r * 0.26, r * 0.14, -0.6), with: .color(.white.opacity(0.5)))
    }
    /// 나무 덩어리: 두 톤 바탕에 나뭇결 몇 줄
    static func wood(_ g: GraphicsContext, _ p: Path, _ hex: UInt32 = Qa.maple, vertical: Bool = false, seed: Int = 0, grain: Double = 1) {
        let b = p.boundingRect
        g.fill(p, with: .linearGradient(Gradient(stops: [.init(color: col(mix(hex, 0xfff8e8, 0.3)), location: 0), .init(color: col(hex), location: 0.45), .init(color: col(mix(hex, 0x7a4a22, 0.2)), location: 1)]),
                                        startPoint: CGPoint(x: b.midX, y: b.minY), endPoint: CGPoint(x: b.midX, y: b.maxY)))
        guard grain > 0, b.width > 8, b.height > 8 else { return }
        var c = g
        c.clip(to: p)
        let line = col(mix(hex, 0x6a3f1c, 0.55), 0.17 * grain)
        let across = vertical ? b.width : b.height, along = vertical ? b.height : b.width
        let n = clamp(Int(across / 17), 2, 9)
        for j in 0..<n {
            let o = (Double(j) + 0.25 + rnd(seed, j) * 0.5) / Double(n) * across, bend = (rnd(seed + 7, j) - 0.5) * across * 0.16
            var q = Path()
            if vertical {
                q.move(to: CGPoint(x: b.minX + o, y: b.minY - 2)); q.addQuadCurve(to: CGPoint(x: b.minX + o + bend * 0.3, y: b.maxY + 2), control: CGPoint(x: b.minX + o + bend, y: b.minY + along * 0.5))
            } else {
                q.move(to: CGPoint(x: b.minX - 2, y: b.minY + o)); q.addQuadCurve(to: CGPoint(x: b.maxX + 2, y: b.minY + o + bend * 0.3), control: CGPoint(x: b.minX + along * 0.5, y: b.minY + o + bend))
            }
            c.stroke(q, with: .color(line), style: StrokeStyle(lineWidth: 1.6 + rnd(seed + 3, j) * 1.2, lineCap: .round))
        }
    }
    /// 바닥에 닿은 그림자(가운데가 짙다)
    static func contact(_ g: GraphicsContext, _ x: Double, _ y: Double, _ rx: Double, _ o: Double = 0.16, flat: Double = 0.2) {
        g.fill(ellipsePath(x, y, rx, rx * flat), with: .color(col(0x4a3020, o * 0.6)))
        g.fill(ellipsePath(x, y, rx * 0.72, rx * flat * 0.7), with: .color(col(0x4a3020, o * 0.6)))
    }
    /// 들린 물건: 높이 들릴수록 그림자가 크고 멀다
    static func lifted(_ g: GraphicsContext, _ lift: Double = 0, _ draw: (inout GraphicsContext) -> Void) {
        var c = g
        c.addFilter(.shadow(color: col(0x3a2a20, 0.2 + 0.08 * lift), radius: 1.5 + lift * 9, x: 0, y: 2 + lift * 14))
        c.drawLayer { l in draw(&l) }
    }
    /// 은은히 숨 쉬는 빛(가야 할 자리)
    static func glow(_ g: GraphicsContext, _ x: Double, _ y: Double, _ r: Double, _ t: Double, _ c: Color = .white, _ o: Double = 0.5) {
        let k = 0.75 + 0.25 * sin(t * 2.6)
        g.fill(ellipsePath(x, y, r * (0.95 + 0.1 * k), r * (0.95 + 0.1 * k)), with: .radialGradient(Gradient(colors: [c.opacity(o * k), c.opacity(0)]), center: CGPoint(x: x, y: y), startRadius: r * 0.25, endRadius: r * 1.05))
    }

    // MARK: 얼굴

    /// 눈이 떠 있는 정도(가끔 깜빡)
    static func blink(_ t: Double, _ seed: Double = 0) -> Double {
        let p = (t + seed * 1.37).truncatingRemainder(dividingBy: 3.4 + (seed.truncatingRemainder(dividingBy: 3)) * 0.5)
        return p < 0.13 ? abs(p - 0.065) / 0.065 : 1
    }
    /// 얼굴에서 손가락 쪽을 보는 눈길(-1…1)
    static func look(_ fx: Double, _ fy: Double, _ to: CGPoint?) -> CGPoint {
        guard let to else { return .zero }
        let dx = to.x - fx, dy = to.y - fy, d = max(1, hypot(dx, dy)), k = min(1, d / 60)
        return CGPoint(x: dx / d * k, y: dy / d * k)
    }
    /// 얼굴: k는 얼굴 너비의 반쯤. mood 0 방긋, 1 오!(놀람), 2 활짝, 3 눈웃음(뿌듯), 4 잠
    static func face(_ g: GraphicsContext, _ x: Double, _ y: Double, k: Double, t: Double, seed: Double = 0, look: CGPoint = .zero, mood: Int = 0, blush: Bool = true) {
        let ox = x + look.x * k * 0.09, oy = y + look.y * k * 0.07
        let dx = k * 0.36, er = k * 0.115, open = mood == 4 ? 0 : blink(t, seed), ink = Color.ink
        if blush { for s in [-1.0, 1.0] { g.fill(ellipsePath(ox + s * k * 0.6, oy + k * 0.2, k * 0.15, k * 0.095), with: .color(col(0xe9665a, 0.38))) } }
        for s in [-1.0, 1.0] {
            let ex = ox + s * dx + look.x * k * 0.035, ey = oy - k * 0.06 + look.y * k * 0.03
            if mood == 3 || mood == 4 {
                var p = Path()
                let up = mood == 3 ? -1.0 : 1.0
                p.move(to: CGPoint(x: ex - er, y: ey + er * 0.2 * up)); p.addQuadCurve(to: CGPoint(x: ex + er, y: ey + er * 0.2 * up), control: CGPoint(x: ex, y: ey - er * 1.1 * up))
                g.stroke(p, with: .color(ink), style: StrokeStyle(lineWidth: max(2, k * 0.07), lineCap: .round))
            } else {
                let big = mood == 1 ? 1.2 : 1
                g.fill(ellipsePath(ex, ey, er * big, max(er * 0.16, er * 1.15 * big * open)), with: .color(ink))
                if open > 0.6 { g.fill(ellipsePath(ex - er * 0.32 + look.x * er * 0.2, ey - er * 0.42, er * 0.36, er * 0.36), with: .color(.white)) }
            }
        }
        let my = oy + k * 0.3
        switch mood {
        case 1: g.fill(ellipsePath(ox, my + k * 0.04, k * 0.1, k * 0.13), with: .color(ink))
        case 2, 3:
            var p = Path()
            p.move(to: CGPoint(x: ox - k * 0.24, y: my - k * 0.04)); p.addQuadCurve(to: CGPoint(x: ox + k * 0.24, y: my - k * 0.04), control: CGPoint(x: ox, y: my + k * 0.42)); p.closeSubpath()
            g.fill(p, with: .color(ink))
            g.fill(ellipsePath(ox, my + k * 0.13, k * 0.1, k * 0.055), with: .color(col(0xe9665a)))
        default:
            var p = Path()
            p.move(to: CGPoint(x: ox - k * 0.2, y: my - k * 0.02)); p.addQuadCurve(to: CGPoint(x: ox + k * 0.2, y: my - k * 0.02), control: CGPoint(x: ox, y: my + k * 0.2))
            g.stroke(p, with: .color(ink), style: StrokeStyle(lineWidth: max(2, k * 0.075), lineCap: .round))
        }
    }

    // MARK: 놀이방

    /// 벽: 화면 밖까지 칠하고 은은한 무늬를 얹는다. pattern 0 민무늬, 1 물방울, 2 세로 줄, 3 작은 별, 4 마름모
    static func wall(_ g: GraphicsContext, _ W: Double, _ H: Double, floorY: Double, hex: UInt32, pattern: Int = 0, tint: UInt32 = 0xffffff, strength: Double = 0.35) {
        g.fill(Path(CGRect(x: -BLEED, y: -BLEED, width: W + BLEED * 2, height: floorY + BLEED)), with: .linearGradient(
            Gradient(colors: [col(mix(hex, 0xffffff, 0.18)), col(hex)]), startPoint: CGPoint(x: 0, y: -BLEED * 0.3), endPoint: CGPoint(x: 0, y: floorY)))
        let ink = col(tint, strength), x0 = -100.0, x1 = W + 100
        switch pattern {
        case 1, 3, 4:
            let sp = 62.0
            var row = 0, y = floorY - sp * 0.5
            while y > -90 {
                var x = x0 + (row % 2 == 0 ? 0 : sp / 2)
                while x < x1 {
                    if pattern == 1 { g.fill(ellipsePath(x, y, 5, 5), with: .color(ink)) }
                    else if pattern == 3 { Pen(g: g, k: 7).star(x / 7, y / 7, 1, ink, 0.2) }
                    else { g.fill(poly([(x, y - 8), (x + 6, y), (x, y + 8), (x - 6, y)]), with: .color(ink)) }
                    x += sp
                }
                y -= sp * 0.8; row += 1
            }
        case 2:
            var x = x0
            while x < x1 { g.fill(Path(CGRect(x: x, y: -BLEED, width: 20, height: floorY + BLEED)), with: .color(ink)); x += 56 }
        default: break
        }
    }
    /// 허리 판벽(벽 아래쪽 널판)과 걸레받이
    static func wainscot(_ g: GraphicsContext, _ W: Double, floorY: Double, height: Double, hex: UInt32 = 0xf7efe0) {
        let top = floorY - height
        g.fill(Path(CGRect(x: -BLEED, y: top, width: W + BLEED * 2, height: height)), with: .color(col(hex)))
        var x = -96.0
        while x < W + 100 { g.fill(Path(CGRect(x: x, y: top + 8, width: 3, height: height - 8)), with: .color(col(mix(hex, 0x8a6a4a, 0.14)))); x += 44 }
        g.fill(Path(CGRect(x: -BLEED, y: top - 5, width: W + BLEED * 2, height: 11)), with: .color(col(mix(hex, 0xffffff, 0.5))))
        g.fill(Path(CGRect(x: -BLEED, y: top + 6, width: W + BLEED * 2, height: 3)), with: .color(col(mix(hex, 0x8a6a4a, 0.18))))
        baseboard(g, W, floorY: floorY, hex: mix(hex, 0xffffff, 0.4))
    }
    static func baseboard(_ g: GraphicsContext, _ W: Double, floorY: Double, hex: UInt32 = 0xfbf6ea, h: Double = 14) {
        g.fill(Path(CGRect(x: -BLEED, y: floorY - h, width: W + BLEED * 2, height: h)), with: .color(col(hex)))
        g.fill(Path(CGRect(x: -BLEED, y: floorY - 3, width: W + BLEED * 2, height: 3)), with: .color(col(mix(hex, 0x6a4a2a, 0.22))))
    }
    /// 마룻바닥(앞에서 본 모습): 아래로 올수록 널이 넓어진다
    static func planks(_ g: GraphicsContext, _ W: Double, _ H: Double, floorY: Double, hex: UInt32 = 0xe3c392) {
        g.fill(Path(CGRect(x: -BLEED, y: floorY, width: W + BLEED * 2, height: H - floorY + BLEED)), with: .linearGradient(
            Gradient(colors: [col(mix(hex, 0x7a4a22, 0.12)), col(hex), col(mix(hex, 0xfff4dc, 0.12))]), startPoint: CGPoint(x: 0, y: floorY), endPoint: CGPoint(x: 0, y: H + 60)))
        let seam = col(mix(hex, 0x6a3f1c, 0.5), 0.2)
        var y = floorY, step = max(16, (H - floorY) * 0.09), row = 0
        while y < H + 90 {
            if row > 0 { g.fill(Path(CGRect(x: -BLEED, y: y, width: W + BLEED * 2, height: 2.5)), with: .color(seam)) }
            let n = 3
            for j in 0..<n {                                             // 널 이음매
                let x = -80 + (rnd(row, j) + Double(j)) / Double(n) * (W + 160)
                g.fill(Path(CGRect(x: x, y: y, width: 2.5, height: step)), with: .color(seam))
            }
            y += step; step *= 1.32; row += 1
        }
        g.fill(Path(CGRect(x: -BLEED, y: floorY, width: W + BLEED * 2, height: 10)), with: .linearGradient(
            Gradient(colors: [col(0x4a3020, 0.16), col(0x4a3020, 0)]), startPoint: CGPoint(x: 0, y: floorY), endPoint: CGPoint(x: 0, y: floorY + 10)))
    }
    /// 마룻바닥(위에서 내려다본 모습): 세로로 긴 널
    static func floorTop(_ g: GraphicsContext, _ W: Double, _ H: Double, top: Double, hex: UInt32 = 0xe3c392, plank: Double = 58) {
        g.fill(Path(CGRect(x: -BLEED, y: top, width: W + BLEED * 2, height: H - top + BLEED)), with: .color(col(hex)))
        let seam = col(mix(hex, 0x6a3f1c, 0.5), 0.18)
        var x = -BLEED + (W / 2).truncatingRemainder(dividingBy: plank), i = 0
        while x < W + BLEED {
            if i % 3 == 0 { g.fill(Path(CGRect(x: x, y: top, width: plank, height: H - top + BLEED)), with: .color(col(0xfff4dc, 0.1))) }
            g.fill(Path(CGRect(x: x, y: top, width: 2.5, height: H - top + BLEED)), with: .color(seam))
            var y = top + rnd(i, 1) * 260
            while y < H + BLEED { g.fill(Path(CGRect(x: x, y: y, width: plank, height: 2.5)), with: .color(seam)); y += 250 + rnd(i, 2) * 120 }
            x += plank; i += 1
        }
        g.fill(Path(CGRect(x: -BLEED, y: top, width: W + BLEED * 2, height: 14)), with: .linearGradient(
            Gradient(colors: [col(0x4a3020, 0.18), col(0x4a3020, 0)]), startPoint: CGPoint(x: 0, y: top), endPoint: CGPoint(x: 0, y: top + 14)))
    }
    /// 깔개: 둥근 테가 겹친 타원(가장자리에 올 술)
    static func rug(_ g: GraphicsContext, _ cx: Double, _ cy: Double, _ rx: Double, _ ry: Double, _ colors: [UInt32], fringe: Bool = true) {
        g.fill(ellipsePath(cx, cy + 4, rx + 3, ry + 3), with: .color(col(0x4a3020, 0.13)))
        if fringe {
            let n = max(24, Int(rx / 5))
            for j in 0..<n { let a = Double(j) / Double(n) * TAU; g.fill(ellipsePath(cx + cos(a) * (rx + 3), cy + sin(a) * (ry + 3), 5, 5), with: .color(col(colors[0]))) }
        }
        for (i, c) in colors.enumerated() {
            let k = 1 - Double(i) * (0.62 / Double(max(1, colors.count)))
            g.fill(ellipsePath(cx, cy, rx * k, ry * k), with: .color(col(c)))
        }
    }
    /// 네모 깔개(위에서 본 모습): 테두리 줄과 양 끝 술
    static func mat(_ g: GraphicsContext, _ r: CGRect, _ colors: [UInt32], radius: Double = 22) {
        g.fill(Path(roundedRect: r.offsetBy(dx: 0, dy: 5), cornerRadius: radius), with: .color(col(0x4a3020, 0.13)))
        var x = Double(r.minX) + 14
        while x < Double(r.maxX) - 10 {
            for y in [Double(r.minY) - 5, Double(r.maxY) + 5] { g.fill(rr(x - 2.5, y - 7, 5, 14, 2.5), with: .color(col(colors[0]))) }
            x += 13
        }
        for (i, c) in colors.enumerated() {
            let d = Double(i) * min(r.width, r.height) * 0.055
            g.fill(Path(roundedRect: r.insetBy(dx: d, dy: d), cornerRadius: max(4, radius - d)), with: .color(col(c)))
        }
    }
    /// 창문: 하늘, 흘러가는 구름, 먼 언덕, 창틀과 커튼
    static func window(_ g: GraphicsContext, _ r: CGRect, t: Double, curtain: UInt32 = 0xf2b8a8, frame: UInt32 = 0xfbf6ea) {
        let x = Double(r.minX), y = Double(r.minY), w = Double(r.width), h = Double(r.height), fw = max(7, w * 0.05)
        g.fill(rr(x - fw, y - fw, w + fw * 2, h + fw * 2, fw), with: .color(col(mix(frame, 0x6a4a2a, 0.16))))
        g.fill(rr(x - fw, y - fw - 2, w + fw * 2, h + fw * 2, fw), with: .color(col(frame)))
        var c = g
        c.clip(to: Path(r))
        c.fill(Path(r), with: .linearGradient(Gradient(colors: [col(0xa9d8ee), col(0xe3f3f7)]), startPoint: CGPoint(x: x, y: y), endPoint: CGPoint(x: x, y: y + h)))
        c.fill(ellipsePath(x + w * 0.76, y + h * 0.26, w * 0.1, w * 0.1), with: .color(col(0xffe9a0)))
        c.fill(ellipsePath(x + w * 0.76, y + h * 0.26, w * 0.16, w * 0.16), with: .color(col(0xffe9a0, 0.3)))
        for j in 0..<2 {
            let cx = x + ((t * (5 + Double(j) * 3) + Double(j) * w * 0.6).truncatingRemainder(dividingBy: w * 1.6)) - w * 0.3, cy = y + h * (0.24 + Double(j) * 0.2), s = w * (0.1 - Double(j) * 0.02)
            for (dx, k) in [(-1.0, 0.75), (0.0, 1.0), (1.0, 0.7)] { c.fill(ellipsePath(cx + dx * s, cy + (1 - k) * s * 0.6, s * k, s * k * 0.72), with: .color(.white.opacity(0.9))) }
        }
        c.fill(ellipsePath(x + w * 0.25, y + h * 1.12, w * 0.6, h * 0.36), with: .color(col(0xa9d9b0)))
        c.fill(ellipsePath(x + w * 0.85, y + h * 1.14, w * 0.5, h * 0.3), with: .color(col(0x8fcfa0)))
        g.fill(Path(CGRect(x: x + w / 2 - fw * 0.35, y: y, width: fw * 0.7, height: h)), with: .color(col(frame)))
        g.fill(Path(CGRect(x: x, y: y + h * 0.5 - fw * 0.35, width: w, height: fw * 0.7)), with: .color(col(frame)))
        g.fill(rr(x - fw * 2, y + h + fw * 0.6, w + fw * 4, fw * 1.3, fw * 0.5), with: .color(col(frame)))
        g.fill(rr(x - fw * 2, y + h + fw * 1.6, w + fw * 4, fw * 0.4, fw * 0.2), with: .color(col(mix(frame, 0x6a4a2a, 0.2))))
        // 커튼: 양옆으로 묶여 있고 바람에 아주 살짝 흔들린다
        for s in [-1.0, 1.0] {
            let ex = s < 0 ? x - fw * 1.6 : x + w + fw * 1.6, sway = sin(t * 0.9 + s) * w * 0.012
            var p = Path()
            p.move(to: CGPoint(x: ex, y: y - fw * 2.2))
            p.addLine(to: CGPoint(x: ex - s * w * 0.34, y: y - fw * 2.2))
            p.addQuadCurve(to: CGPoint(x: ex - s * w * 0.1 + sway, y: y + h * 0.62), control: CGPoint(x: ex - s * w * 0.32, y: y + h * 0.4))
            p.addQuadCurve(to: CGPoint(x: ex - s * w * 0.2 + sway, y: y + h + fw * 2.4), control: CGPoint(x: ex - s * w * 0.08, y: y + h * 0.8))
            p.addLine(to: CGPoint(x: ex, y: y + h + fw * 2.4)); p.closeSubpath()
            g.fill(p, with: .color(col(curtain)))
            var f = g
            f.clip(to: p)
            for j in 1..<3 { f.fill(Path(CGRect(x: ex - s * w * 0.11 * Double(j) - 2, y: y - fw * 3, width: 4, height: h + fw * 7)), with: .color(col(mix(curtain, 0x7a3a3a, 0.3), 0.3))) }
            g.fill(rr(ex - s * w * 0.13 + sway - 6, y + h * 0.6, w * 0.13 + 6, 9, 4.5), with: .color(col(mix(curtain, 0xffffff, 0.45))))
        }
        g.fill(rr(x - fw * 3, y - fw * 3, w + fw * 6, fw * 0.9, fw * 0.45), with: .color(col(walnut)))
        for s in [-1.0, 1.0] { g.fill(ellipsePath(x + w / 2 + s * (w / 2 + fw * 3), y - fw * 2.55, fw * 0.8, fw * 0.8), with: .color(col(walnut))) }
    }
    /// 창으로 든 햇살이 바닥에 누운 자리
    static func sunPatch(_ g: GraphicsContext, _ x: Double, _ y: Double, _ w: Double, _ h: Double, skew: Double = 0.35, _ o: Double = 0.2) {
        for (i, j) in [(0.0, 0.0), (1.0, 0.0), (0.0, 1.0), (1.0, 1.0)] {
            let x0 = x + i * w * 0.52 - j * h * 0.5 * skew, y0 = y + j * h * 0.52, pw = w * 0.46, ph = h * 0.46
            g.fill(poly([(x0, y0), (x0 + pw, y0), (x0 + pw - ph * skew, y0 + ph), (x0 - ph * skew, y0 + ph)]), with: .color(col(0xfff3c4, o)))
        }
    }
    /// 벽 선반: 나무 널과 받침, 그 위에 물건들(Things)
    static func shelf(_ g: GraphicsContext, _ x: Double, _ y: Double, _ w: Double, items: [(K, Double, Double)] = [], t: Double = 0, hex: UInt32 = Qa.beech) {
        for s in [-1.0, 1.0] {
            let bx = x + s * w * 0.36
            g.fill(poly([(bx - 4, y + 6), (bx + 4, y + 6), (bx + 4, y + 26), (bx - 4, y + 20)]), with: .color(col(mix(hex, 0x6a3f1c, 0.28))))
        }
        g.fill(rr(x - w / 2, y + 9, w, 5, 2.5), with: .color(col(0x4a3020, 0.12)))
        for (kind, dx, k) in items { g.thing(kind, x + dx * w / 2, y, k: k, t: t, shadow: false) }
        wood(g, rr(x - w / 2, y, w, 10, 5), hex, seed: Int(x))
    }
    /// 책 몇 권(선반 위·바닥)
    static func books(_ g: GraphicsContext, _ x: Double, _ y: Double, _ k: Double, _ colors: [UInt32]) {
        var bx = x
        for (i, c) in colors.enumerated() {
            let w = k * (0.26 + rnd(i, 4) * 0.12), h = k * (0.95 + rnd(i, 5) * 0.4)
            let p = rr(bx, y - h, w, h, w * 0.18)
            if i == colors.count - 1 { var t = g; t.translateBy(x: bx + w, y: y); t.rotate(by: .radians(0.22)); t.fill(rr(0, -h, w, h, w * 0.18), with: .color(col(c))); t.fill(Path(CGRect(x: 0, y: -h * 0.78, width: w, height: h * 0.1)), with: .color(.white.opacity(0.5))) }
            else { g.fill(p, with: .color(col(c))); g.fill(Path(CGRect(x: bx, y: y - h * 0.78, width: w, height: h * 0.1)), with: .color(.white.opacity(0.5))) }
            bx += w + 1.5
        }
    }
    /// 액자: kind 0 해와 언덕, 1 하트, 2 별, 3 무지개
    static func picture(_ g: GraphicsContext, _ r: CGRect, kind: Int, tilt: Double = 0, hex: UInt32 = Qa.beech) {
        var c = g
        c.translateBy(x: r.midX, y: r.midY); c.rotate(by: .radians(tilt))
        let w = Double(r.width), h = Double(r.height)
        c.fill(rr(-w / 2, -h / 2 + 3, w, h, 5), with: .color(col(0x4a3020, 0.12)))
        wood(c, rr(-w / 2, -h / 2, w, h, 5), hex, grain: 0.6)
        let m = min(w, h) * 0.12, inner = rr(-w / 2 + m, -h / 2 + m, w - m * 2, h - m * 2, 3)
        c.fill(inner, with: .color(col(0xfbf6ea)))
        var p = c
        p.clip(to: inner)
        let u = min(w, h) - m * 2
        switch kind {
        case 0:
            p.fill(ellipsePath(u * 0.14, -u * 0.12, u * 0.15, u * 0.15), with: .color(col(0xf5c93a)))
            p.fill(ellipsePath(-u * 0.2, u * 0.56, u * 0.6, u * 0.36), with: .color(col(0x9fd6b0)))
            p.fill(ellipsePath(u * 0.36, u * 0.6, u * 0.5, u * 0.3), with: .color(col(0x7fc6a0)))
        case 1:
            let d = Pen(g: p, k: u * 0.24)
            d.p([(-1, 0.0), (1, 0.0), (0, 1.15)], col(0xee8a7a)); d.e(-0.5, -0.1, 0.56, 0.56, col(0xee8a7a)); d.e(0.5, -0.1, 0.56, 0.56, col(0xee8a7a))
        case 2: Pen(g: p, k: u * 0.3).star(0, 0.05, 1, col(0xf5c93a), 0.1)
        default:
            let d = Pen(g: p, k: u * 0.36)
            for (i, cc) in [UInt32(0xee8a7a), 0xf5c93a, 0x7fc6a0, 0x7fb6e0].enumerated() { d.arc(0, 0.55, 1 - Double(i) * 0.2, col(cc), 0.2) }
        }
    }
    /// 세모 깃발 줄: 살랑살랑
    static func bunting(_ g: GraphicsContext, _ a: CGPoint, _ b: CGPoint, sag: Double, n: Int = 7, t: Double = 0, colors: [UInt32] = [0xee8a7a, 0xf5d36a, 0x8fd0bc, 0x8fbfe6, 0xb9a6e0]) {
        func at(_ e: Double) -> CGPoint { CGPoint(x: a.x + (b.x - a.x) * e, y: a.y + (b.y - a.y) * e + sin(e * .pi) * sag) }
        var line = Path()
        for j in 0...24 { let p = at(Double(j) / 24); if j == 0 { line.move(to: p) } else { line.addLine(to: p) } }
        g.stroke(line, with: .color(col(0x9a7a5a, 0.7)), style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
        let fw = hypot(b.x - a.x, b.y - a.y) / Double(n) * 0.62
        for j in 0..<n {
            let e = (Double(j) + 0.5) / Double(n), p = at(e), q = at(e + 0.01), ang = atan2(q.y - p.y, q.x - p.x) + sin(t * 1.3 + Double(j) * 0.9) * 0.07
            var c = g
            c.translateBy(x: p.x, y: p.y); c.rotate(by: .radians(ang))
            c.fill(poly([(-fw / 2, 0), (fw / 2, 0), (0, fw * 1.15)]), with: .color(col(colors[j % colors.count])))
            c.fill(poly([(-fw / 2, 0), (fw / 2, 0), (fw * 0.42, fw * 0.18), (-fw * 0.42, fw * 0.18)]), with: .color(.white.opacity(0.3)))
        }
    }
    /// 화분: 잎이 느릿느릿 흔들린다
    static func plant(_ g: GraphicsContext, _ x: Double, _ y: Double, _ k: Double, t: Double, pot: UInt32 = 0xe9a27a) {
        contact(g, x, y, k * 0.6, 0.14)
        for (j, a) in [-0.9, -0.45, 0.0, 0.45, 0.9].enumerated() {
            var c = g
            c.translateBy(x: x, y: y - k * 0.75); c.rotate(by: .radians(a + sin(t * 0.8 + Double(j)) * 0.04))
            let len = k * (1.25 - abs(a) * 0.3)
            var leaf = Path()
            leaf.move(to: .zero); leaf.addQuadCurve(to: CGPoint(x: 0, y: -len), control: CGPoint(x: -k * 0.3, y: -len * 0.5)); leaf.addQuadCurve(to: .zero, control: CGPoint(x: k * 0.3, y: -len * 0.5))
            c.fill(leaf, with: .color(col(j % 2 == 0 ? 0x6fbf8f : 0x8fd0a0)))
        }
        g.fill(poly([(x - k * 0.46, y - k * 0.8), (x + k * 0.46, y - k * 0.8), (x + k * 0.34, y), (x - k * 0.34, y)]), with: .linearGradient(
            Gradient(colors: [col(mix(pot, 0xffffff, 0.2)), col(mix(pot, 0x5a2a1a, 0.18))]), startPoint: CGPoint(x: x, y: y - k * 0.8), endPoint: CGPoint(x: x, y: y)))
        g.fill(rr(x - k * 0.52, y - k * 0.9, k * 1.04, k * 0.2, k * 0.08), with: .color(col(mix(pot, 0xffffff, 0.25))))
    }
    /// 장난감 바구니(벽 앞에 놓인)
    static func basket(_ g: GraphicsContext, _ x: Double, _ y: Double, _ k: Double, t: Double, toys: [K] = [.ball, .bear]) {
        contact(g, x, y, k * 0.95, 0.14)
        for (i, kind) in toys.enumerated() { g.thing(kind, x + (Double(i) - Double(toys.count - 1) / 2) * k * 0.7, y - k * 0.72, k: k * 0.42, t: t, shadow: false) }
        let body = poly([(x - k * 0.9, y - k * 0.85), (x + k * 0.9, y - k * 0.85), (x + k * 0.72, y), (x - k * 0.72, y)])
        g.fill(body, with: .linearGradient(Gradient(colors: [col(0xe6c690), col(0xc9a468)]), startPoint: CGPoint(x: x, y: y - k * 0.85), endPoint: CGPoint(x: x, y: y)))
        var c = g
        c.clip(to: body)
        for j in 0..<4 { c.fill(Path(CGRect(x: x - k, y: y - k * 0.85 + Double(j) * k * 0.24 + k * 0.14, width: k * 2, height: 3)), with: .color(col(0x9a7440, 0.3))) }
        for j in 0..<9 { c.fill(Path(CGRect(x: x - k * 0.9 + Double(j) * k * 0.225, y: y - k, width: 3, height: k)), with: .color(col(0x9a7440, 0.16))) }
        g.fill(rr(x - k * 0.98, y - k * 0.95, k * 1.96, k * 0.2, k * 0.1), with: .color(col(0xeed3a0)))
    }
    /// 벽에 걸린 둥근 시계: 초침이 간다
    static func wallClock(_ g: GraphicsContext, _ x: Double, _ y: Double, _ r: Double, t: Double, rim: UInt32 = Qa.beech) {
        g.fill(ellipsePath(x, y + 3, r, r), with: .color(col(0x4a3020, 0.12)))
        g.fill(ellipsePath(x, y, r, r), with: .color(col(rim))); g.fill(ellipsePath(x, y, r * 0.8, r * 0.8), with: .color(col(0xfbf6ea)))
        for j in 0..<4 { let a = Double(j) / 4 * TAU; g.fill(ellipsePath(x + cos(a) * r * 0.62, y + sin(a) * r * 0.62, r * 0.06, r * 0.06), with: .color(col(0x9a8a7a))) }
        for (a, len, w) in [(t * 0.02 - 1.2, 0.36, 0.09), (floor(t) * TAU / 60, 0.56, 0.06)] {
            var p = Path(); p.move(to: CGPoint(x: x, y: y)); p.addLine(to: CGPoint(x: x + cos(a) * r * len, y: y + sin(a) * r * len))
            g.stroke(p, with: .color(.ink), style: StrokeStyle(lineWidth: max(2, r * w), lineCap: .round))
        }
        g.fill(ellipsePath(x, y, r * 0.08, r * 0.08), with: .color(col(0xe8604a)))
    }
    /// 쌓아 둔 나무 블록 몇 개(구석 소품)
    static func blocks(_ g: GraphicsContext, _ x: Double, _ y: Double, _ k: Double) {
        contact(g, x, y, k * 1.1, 0.13)
        solid(g, rr(x - k, y - k * 0.8, k * 0.8, k * 0.8, k * 0.12), .sky); solid(g, rr(x - k * 0.1, y - k * 0.8, k * 0.8, k * 0.8, k * 0.12), .mustard)
        solid(g, rr(x - k * 0.55, y - k * 1.6, k * 0.8, k * 0.8, k * 0.12), .coral)
        solid(g, poly([(x - k * 0.55, y - k * 1.6), (x + k * 0.25, y - k * 1.6), (x - k * 0.15, y - k * 2.2)]), .sage)
    }
}

extension Qa {
    /// (확인용) JOMUL_DEMO=1 놀던 중, 2 다 마친 순간, 3… 놀이마다 다른 장면
    /// 아이패드처럼 넓은 화면인가(장난감은 손 크기 그대로 두고 방을 넓게 쓴다)
    static func pad(_ W: Double, _ H: Double) -> Bool { min(W, H) > 620 }
    static var demo = Int(ProcessInfo.processInfo.environment["JOMUL_DEMO"] ?? "") ?? 0
    /// 놀이를 만든다. (확인용) JOMUL_QA_CTL이 있으면 그 파일이 시키는 놀이를 보여 주는 둘러보기로 바꿔 끼운다.
    static func toy(_ make: @autoclosure () -> any ToyModel) -> any ToyModel { QaTour.path != nil ? QaTour() : make() }
    /// 위는 밝고 아래는 어두운 칠(y0…y1 사이)
    static func shade(_ paint: QaPaint, _ y0: Double, _ y1: Double) -> GraphicsContext.Shading {
        .linearGradient(Gradient(stops: [.init(color: paint.hi, location: 0), .init(color: paint.c, location: 0.4), .init(color: paint.c, location: 0.62), .init(color: paint.lo, location: 1)]),
                        startPoint: CGPoint(x: 0, y: y0), endPoint: CGPoint(x: 0, y: y1))
    }
    /// 모서리를 둥글린 채움(같은 칠로 테두리를 덧그린다)
    static func round(_ g: GraphicsContext, _ p: Path, _ s: GraphicsContext.Shading, _ w: Double) {
        g.fill(p, with: s); g.stroke(p, with: s, style: StrokeStyle(lineWidth: w, lineJoin: .round))
    }
}

/// (확인용) JOMUL_QA_CTL=<파일>: 파일에 "놀이id 장면번호"를 적으면 앱을 다시 띄우지 않고 그 놀이·장면으로 바꿔 보여 준다(화면 찍기용).
final class QaTour: ToyModel {
    static let path = ProcessInfo.processInfo.environment["JOMUL_QA_CTL"]
    private var model: (any ToyModel)?, last = "", checked = 0.0
    func tick(_ date: Date, _ size: CGSize) {
        let now = date.timeIntervalSinceReferenceDate
        if now - checked > 0.2, let p = Self.path {
            checked = now
            let s = ((try? String(contentsOfFile: p, encoding: .utf8)) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            if s != last {
                last = s
                let parts = s.split(separator: " ")
                Qa.demo = parts.count > 1 ? Int(parts[1]) ?? 0 : 0
                switch parts.first.map(String.init) ?? "" {
                case "shapes": model = ShapesPlay()
                case "rings": model = RingsPlay()
                case "nest": model = NestPlay()
                case "hammer": model = HammerPlay()
                case "beads": model = BeadsPlay()
                case "jack": model = JackPlay()
                case "top": model = TopPlay()
                case "coinbox": model = CoinboxPlay()
                default: model = nil
                }
            }
        }
        model?.tick(date, size)
    }
    func draw(_ ctx: GraphicsContext) { model?.draw(ctx) }
    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) { model?.touch(id, phase, p) }
}
