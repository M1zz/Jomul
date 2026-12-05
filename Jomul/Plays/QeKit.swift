import SwiftUI

// 소리 공방·물과 바람 놀이들이 함께 쓰는 붓: 종이를 오려 붙인 듯한 재질(밑면 그늘·윤기), 방과 바깥 풍경의 소품, 살아 있는 친구.
// 크기는 모두 pt로 받는다(아이패드에서도 손에 잡히는 크기를 지키려고 화면 비율로 키우지 않는다).

enum Qe {
    /// (확인용) JOMUL_DEMO=1…: 놀이마다 중간·끝 장면으로 건너뛴다
    static var demo = Int(ProcessInfo.processInfo.environment["JOMUL_DEMO"] ?? "") ?? 0
    /// 장난감의 기준 길이: 화면이 커져도 cap에서 멈춘다
    static func unit(_ W: Double, _ H: Double, cap: Double = 600) -> Double { min(W, H, cap) }
    static func pad(_ W: Double, _ H: Double) -> Bool { min(W, H) > 700 }
    static func full(_ W: Double, _ H: Double) -> CGRect { CGRect(x: -BLEED, y: -BLEED, width: W + BLEED * 2, height: H + BLEED * 2) }
    static func box(_ cx: Double, _ cy: Double, _ w: Double, _ h: Double) -> CGRect { CGRect(x: cx - w / 2, y: cy - h / 2, width: w, height: h) }
    /// 부드럽게 출발하고 멈춘다
    static func ease(_ t: Double) -> Double { let e = clamp(t, 0, 1); return e * e * (3 - 2 * e) }
    /// 살짝 지나쳤다 돌아온다
    static func back(_ t: Double) -> Double { let e = clamp(t, 0, 1) - 1; return 1 + e * e * (2.7 * e + 1.7) }
    /// 눌렸다 튀는 찌그러짐(0에서 시작해 잦아든다): age는 닿은 뒤 지난 시간
    static func squash(_ age: Double, amp: Double = 0.18, speed: Double = 22, fade: Double = 7) -> Double { age < 1.2 ? -cos(age * speed) * exp(-age * fade) * amp : 0 }

    // MARK: 재질

    /// 오려 붙인 덩어리: 바탕색 + 아래쪽 가장자리의 그늘(밑면). under는 그늘 두께(pt)
    static func solid(_ ctx: GraphicsContext, _ path: Path, _ c: Color, under: Double = 4, shade: Double = 0.16) {
        ctx.fill(path, with: .color(c))
        guard under > 0 else { return }
        var g = ctx
        g.clip(to: path)
        var rim = Path(path.boundingRect.insetBy(dx: -4, dy: -4))
        rim.addPath(path.applying(CGAffineTransform(translationX: 0, y: -under)))
        g.fill(rim, with: .color(.black.opacity(shade)), style: FillStyle(eoFill: true))
    }
    /// 작은 윤기
    static func shine(_ ctx: GraphicsContext, _ x: Double, _ y: Double, _ rx: Double, _ ry: Double, rot: Double = -0.5, o: Double = 0.5) {
        ctx.fill(ellipsePath(x, y, rx, ry, rot), with: .color(.white.opacity(o)))
    }
    /// 바닥에 닿은 그림자(가운데가 짙다)
    static func shadow(_ ctx: GraphicsContext, _ x: Double, _ y: Double, _ rx: Double, o: Double = 0.1) {
        ctx.fill(ellipsePath(x, y, rx, rx * 0.2), with: .color(.black.opacity(o)))
        ctx.fill(ellipsePath(x, y, rx * 0.7, rx * 0.13), with: .color(.black.opacity(o * 0.8)))
    }
    /// 여기야 하고 알려 주는 은은한 빛(숨 쉬듯 커졌다 작아진다)
    static func glow(_ ctx: GraphicsContext, _ x: Double, _ y: Double, _ r: Double, _ c: Color = .mustard, t: Double, o: Double = 0.7) {
        let q = r * (1 + sin(t * 3.2) * 0.1)
        ctx.fill(ellipsePath(x, y, q, q), with: .radialGradient(Gradient(colors: [c.opacity(o), c.opacity(o * 0.45), c.opacity(0)]),
                                                                 center: CGPoint(x: x, y: y), startRadius: q * 0.25, endRadius: q))
    }
    /// 나무토막: 밑면 그늘, 위쪽 밝은 띠, 나뭇결 몇 줄
    static func wood(_ ctx: GraphicsContext, _ r: CGRect, radius: Double, _ c: Color = .maple, grain: Bool = true, under: Double = 5) {
        let p = Path(roundedRect: r, cornerRadius: radius)
        ctx.fill(Path(roundedRect: r.offsetBy(dx: 0, dy: under), cornerRadius: radius), with: .color(Color(hex: 0x9a744a)))
        ctx.fill(p, with: .color(c))
        var g = ctx
        g.clip(to: p)
        g.fill(Path(CGRect(x: r.minX, y: r.minY, width: r.width, height: max(2, min(5, r.height * 0.08)))), with: .color(.white.opacity(0.35)))
        guard grain else { return }
        let n = max(2, Int(r.height / 26))
        for i in 0..<n {
            let y = r.minY + r.height * (Double(i) + 0.6) / Double(n), w = Double(r.width)
            var l = Path()
            l.move(to: CGPoint(x: r.minX, y: y))
            l.addCurve(to: CGPoint(x: r.maxX, y: y + 3), control1: CGPoint(x: r.minX + w * 0.3, y: y - 5 + Double(i % 2) * 8), control2: CGPoint(x: r.minX + w * 0.7, y: y + 6 - Double(i % 2) * 8))
            g.stroke(l, with: .color(Color(hex: 0x8a6238, opacity: 0.16)), lineWidth: 2)
        }
    }
    /// 굵고 둥근 화살표 귀띔(dir: -1 왼쪽, 1 오른쪽). 가는 선 대신 도톰한 나무 단추처럼 그린다
    static func chevron(_ ctx: GraphicsContext, _ x: Double, _ y: Double, _ r: Double, dir: Double, _ c: Color = .cream, o: Double = 1) {
        var g = ctx
        g.opacity = o
        g.fill(ellipsePath(x, y + 3, r, r), with: .color(.black.opacity(0.1)))
        g.fill(ellipsePath(x, y, r, r), with: .color(c))
        var p = Path()
        p.move(to: CGPoint(x: x - dir * r * 0.18, y: y - r * 0.4)); p.addLine(to: CGPoint(x: x + dir * r * 0.25, y: y)); p.addLine(to: CGPoint(x: x - dir * r * 0.18, y: y + r * 0.4))
        g.stroke(p, with: .color(Color(hex: 0x8a93a8)), style: StrokeStyle(lineWidth: max(4, r * 0.2), lineCap: .round, lineJoin: .round))
    }

    // MARK: 방

    /// 벽과 마룻바닥(널빤지 이음, 걸레받이). floorY는 pt
    static func room(_ ctx: GraphicsContext, _ W: Double, _ H: Double, floorY: Double, wall: UInt32, floor: UInt32, base: UInt32 = 0xfbf6ea, plank: Double = 64) {
        ctx.fill(Path(full(W, H)), with: .color(Color(hex: wall)))
        ctx.fill(Path(CGRect(x: -BLEED, y: floorY, width: W + BLEED * 2, height: H - floorY + BLEED)), with: .color(Color(hex: floor)))
        var y = floorY + plank * 0.5, row = 0
        while y < H + BLEED {                                       // 널빤지: 가로 이음과 엇갈린 세로 이음
            ctx.fill(Path(CGRect(x: -BLEED, y: y, width: W + BLEED * 2, height: 2.5)), with: .color(.black.opacity(0.06)))
            var x = -BLEED + Double(row % 3) * plank * 1.3
            while x < W + BLEED { ctx.fill(Path(CGRect(x: x, y: y - plank * (row == 0 ? 0.5 : 1), width: 2.5, height: plank * (row == 0 ? 0.5 : 1))), with: .color(.black.opacity(0.05))); x += plank * 3.9 }
            y += plank; row += 1
        }
        ctx.fill(Path(CGRect(x: -BLEED, y: floorY - 14, width: W + BLEED * 2, height: 14)), with: .color(Color(hex: base)))
        ctx.fill(Path(CGRect(x: -BLEED, y: floorY, width: W + BLEED * 2, height: 7)), with: .color(.black.opacity(0.07)))
    }
    /// 벽지 무늬: 물방울(0) 또는 세로 줄(1)
    static func wallpaper(_ ctx: GraphicsContext, _ W: Double, _ top: Double, _ bottom: Double, kind: Int = 0, c: Color = .white, o: Double = 0.35, step: Double = 56) {
        if kind == 1 {
            var x = -BLEED
            while x < W + BLEED { ctx.fill(Path(CGRect(x: x, y: top, width: step * 0.42, height: bottom - top)), with: .color(c.opacity(o))); x += step }
            return
        }
        var dots = Path(), row = 0, y = top + step * 0.5
        while y < bottom - 6 {
            var x = -BLEED + (row % 2 == 0 ? 0 : step * 0.5)
            while x < W + BLEED { dots.addEllipse(in: CGRect(x: x - 5, y: y - 5, width: 10, height: 10)); x += step }
            y += step * 0.8; row += 1
        }
        ctx.fill(dots, with: .color(c.opacity(o)))
    }
    /// 창문: 하늘과 구름, 창살, 양옆 커튼
    static func window(_ ctx: GraphicsContext, _ r: CGRect, t: Double, curtain: Color = .coral, sky: UInt32 = 0xbfe3f2, night: Bool = false) {
        let rad = min(r.width, r.height) * 0.08, w = Double(r.width), h = Double(r.height)
        ctx.fill(Path(roundedRect: r.insetBy(dx: -8, dy: -8), cornerRadius: rad + 6), with: .color(Color(hex: 0xfbf6ea)))
        let pane = Path(roundedRect: r, cornerRadius: rad)
        ctx.fill(pane, with: .color(Color(hex: night ? 0x2c3a66 : sky)))
        var g = ctx
        g.clip(to: pane)
        if night { for i in 0..<7 { let f = Double(i); g.fill(ellipsePath(r.minX + w * (f * 0.618).truncatingRemainder(dividingBy: 1), r.minY + h * (0.1 + (f * 0.37).truncatingRemainder(dividingBy: 0.6)), 2.2, 2.2), with: .color(.white.opacity(0.5 + 0.4 * sin(t * 2 + f)))) } }
        else {
            cloud(g, r.minX + (w * 0.3 + t * 5).truncatingRemainder(dividingBy: w * 1.5) - w * 0.2, r.minY + h * 0.3, w * 0.13)
            cloud(g, r.minX + (w * 1.0 + t * 3).truncatingRemainder(dividingBy: w * 1.5) - w * 0.2, r.minY + h * 0.58, w * 0.09)
            g.fill(ellipsePath(r.midX, r.maxY + h * 0.25, w * 0.8, h * 0.5), with: .color(Color(hex: 0xa8dfb4)))
        }
        ctx.fill(Path(CGRect(x: r.midX - 3, y: r.minY, width: 6, height: h)), with: .color(Color(hex: 0xfbf6ea)))
        ctx.fill(Path(CGRect(x: r.minX, y: r.midY - 3, width: w, height: 6)), with: .color(Color(hex: 0xfbf6ea)))
        for s in [-1.0, 1.0] {                                      // 커튼(바람에 살랑)
            let x0 = s < 0 ? r.minX - 12 : r.maxX + 12, sw = sin(t * 1.1 + s) * w * 0.015
            var c = Path()
            c.move(to: CGPoint(x: x0, y: r.minY - 12))
            c.addLine(to: CGPoint(x: x0 - s * w * 0.3, y: r.minY - 12))
            c.addQuadCurve(to: CGPoint(x: x0 - s * (w * 0.1 + sw), y: r.maxY + 14), control: CGPoint(x: x0 - s * w * 0.3, y: r.midY))
            c.addLine(to: CGPoint(x: x0, y: r.maxY + 14)); c.closeSubpath()
            solid(ctx, c, curtain, under: 0)
            ctx.fill(Path(roundedRect: CGRect(x: min(x0, x0 - s * w * 0.14), y: r.midY + h * 0.18, width: w * 0.14, height: 7), cornerRadius: 3.5), with: .color(.white.opacity(0.6)))
        }
        ctx.fill(Path(roundedRect: CGRect(x: r.minX - 22, y: r.minY - 20, width: w + 44, height: 10), cornerRadius: 5), with: .color(Color(hex: 0xb58a58)))
        ctx.fill(Path(roundedRect: CGRect(x: r.minX - 16, y: r.maxY + 6, width: w + 32, height: 10), cornerRadius: 4), with: .color(Color(hex: 0xfbf6ea)))
    }
    /// 벽 선반(받침 둘)
    static func shelf(_ ctx: GraphicsContext, _ x: Double, _ y: Double, _ w: Double) {
        for s in [-1.0, 1.0] { ctx.fill(Path(roundedRect: CGRect(x: x + s * w * 0.32 - 5, y: y + 6, width: 10, height: 22), cornerRadius: 4), with: .color(Color(hex: 0xb58a58))) }
        wood(ctx, CGRect(x: x - w / 2, y: y, width: w, height: 12), radius: 5, .beech, grain: false, under: 4)
    }
    /// 액자 속 그림 한 점
    static func picture(_ ctx: GraphicsContext, _ r: CGRect, _ kind: K, t: Double, mat: UInt32 = 0xfdf8ee, frame: Color = .beech) {
        ctx.fill(Path(roundedRect: r.offsetBy(dx: 0, dy: 4), cornerRadius: 8), with: .color(.black.opacity(0.08)))
        ctx.fill(Path(roundedRect: r, cornerRadius: 8), with: .color(frame))
        ctx.fill(Path(roundedRect: r.insetBy(dx: 8, dy: 8), cornerRadius: 4), with: .color(Color(hex: mat)))
        ctx.thing(kind, r.midX, r.maxY - Double(r.height) * 0.22, k: Double(min(r.width, r.height)) * 0.22, t: t, shadow: false)
    }
    /// 화분
    static func plant(_ ctx: GraphicsContext, _ x: Double, _ y: Double, _ k: Double, t: Double, pot: Color = .coral, leaf: UInt32 = 0x5fbf7a) {
        shadow(ctx, x, y, k * 0.9)
        let d = ctx.pen(x, y, k: k), sw = sin(t * 1.3 + x * 0.01) * 0.05
        for (i, a) in [-0.9, -0.45, 0.0, 0.45, 0.9].enumerated() {
            d.e(sin(a + sw) * 0.9, -1.25 - cos(a) * 0.75, 0.28, 0.62, Color(hex: i % 2 == 0 ? leaf : 0x3fa08c), a + sw)
        }
        solid(d.g, d.path([(-0.62, -1.0), (0.62, -1.0), (0.46, 0), (-0.46, 0)]), pot, under: k * 0.12)
        d.r(-0.7, -1.1, 1.4, 0.24, 0.1, pot); d.r(-0.7, -1.1, 1.4, 0.08, 0.04, .white.opacity(0.3))
    }
    /// 타원 깔개(테두리 두 겹)
    static func rug(_ ctx: GraphicsContext, _ cx: Double, _ cy: Double, _ rx: Double, _ ry: Double, _ c: Color, _ c2: Color = .cream) {
        ctx.fill(ellipsePath(cx, cy + 3, rx, ry), with: .color(.black.opacity(0.08)))
        ctx.fill(ellipsePath(cx, cy, rx, ry), with: .color(c))
        ctx.stroke(ellipsePath(cx, cy, rx * 0.86, ry * 0.82), with: .color(c2.opacity(0.7)), style: StrokeStyle(lineWidth: max(4, ry * 0.07), dash: [2, 14], dashPhase: 0))
        ctx.fill(ellipsePath(cx, cy, rx * 0.66, ry * 0.6), with: .color(.white.opacity(0.14)))
    }

    // MARK: 바깥

    static func sky(_ ctx: GraphicsContext, _ W: Double, _ H: Double, _ top: UInt32, _ bottom: UInt32, to y: Double) {
        ctx.fill(Path(full(W, H)), with: .linearGradient(Gradient(colors: [Color(hex: top), Color(hex: bottom)]), startPoint: CGPoint(x: 0, y: -BLEED * 0.3), endPoint: CGPoint(x: 0, y: y)))
    }
    /// 웃는 해(빛살이 천천히 돈다)
    static func sun(_ ctx: GraphicsContext, _ x: Double, _ y: Double, _ r: Double, t: Double, face: Bool = true) {
        ctx.fill(ellipsePath(x, y, r * 1.9, r * 1.9), with: .radialGradient(Gradient(colors: [Color(hex: 0xfff3b8, opacity: 0.7), Color(hex: 0xfff3b8, opacity: 0)]), center: CGPoint(x: x, y: y), startRadius: r * 0.8, endRadius: r * 1.9))
        let d = ctx.pen(x, y, k: r)
        for i in 0..<10 { let a = Double(i) / 10 * TAU + t * 0.15; d.l([(cos(a) * 1.25, sin(a) * 1.25), (cos(a) * (1.5 + sin(t * 2 + Double(i)) * 0.06), sin(a) * (1.5 + sin(t * 2 + Double(i)) * 0.06))], Color(hex: 0xf8d560), 0.16) }
        d.e(0, 0, 1, 1, Color(hex: 0xf8d560)); d.e(-0.1, -0.1, 0.86, 0.86, Color(hex: 0xfbe07a))
        if face {
            if t.truncatingRemainder(dividingBy: 5) < 0.14 { for s in [-1.0, 1.0] { d.l([(s * 0.36 - 0.12, -0.12), (s * 0.36 + 0.12, -0.12)], .ink, 0.07) } }
            else { d.eyes(0, -0.12, 0.36, 0.1) }
            d.smile(0, 0.2, 0.2); d.blush(0, 0.18, 0.62)
        }
    }
    /// 뭉게구름
    static func cloud(_ ctx: GraphicsContext, _ x: Double, _ y: Double, _ k: Double, c: Color = .white, o: Double = 0.95) {
        var p = Path(roundedRect: CGRect(x: x - k * 1.5, y: y - k * 0.35, width: k * 3, height: k * 0.75), cornerRadius: k * 0.37)
        p.addEllipse(in: CGRect(x: x - k * 0.95, y: y - k * 0.95, width: k * 1.3, height: k * 1.2))
        p.addEllipse(in: CGRect(x: x - k * 0.1, y: y - k * 0.75, width: k * 1.1, height: k * 1.0))
        ctx.fill(p, with: .color(c.opacity(o)))
    }
    /// 굽이치는 언덕 띠(아래로는 화면 밖까지 칠한다)
    static func hill(_ ctx: GraphicsContext, _ W: Double, _ H: Double, y: Double, amp: Double, len: Double, phase: Double = 0, _ c: Color, _ c2: Color? = nil) {
        var p = Path()
        p.move(to: CGPoint(x: -BLEED, y: H + BLEED))
        var x = -BLEED
        while x <= W + BLEED + 12 { p.addLine(to: CGPoint(x: x, y: y - (sin(x / len + phase) * 0.6 + sin(x / len * 2.3 + phase * 1.7) * 0.4) * amp)); x += 12 }
        p.addLine(to: CGPoint(x: W + BLEED, y: H + BLEED)); p.closeSubpath()
        if let c2 { ctx.fill(p, with: .linearGradient(Gradient(colors: [c, c2]), startPoint: CGPoint(x: 0, y: y - amp), endPoint: CGPoint(x: 0, y: H))) }
        else { ctx.fill(p, with: .color(c)) }
    }
    /// 그 언덕의 x 자리 높이
    static func hillY(_ x: Double, y: Double, amp: Double, len: Double, phase: Double = 0) -> Double { y - (sin(x / len + phase) * 0.6 + sin(x / len * 2.3 + phase * 1.7) * 0.4) * amp }
    /// 둥근 나무(잎 덩이 셋, 살랑인다)
    static func tree(_ ctx: GraphicsContext, _ x: Double, _ y: Double, _ k: Double, t: Double, leaf: UInt32 = 0x5fbf7a, dark: UInt32 = 0x4aa888, shadow sh: Bool = true) {
        if sh { shadow(ctx, x, y, k * 0.9) }
        let d = ctx.pen(x, y, k: k), sw = sin(t * 1.1 + x * 0.013) * 0.04
        d.p([(-0.16, 0), (0.16, 0), (0.1, -1.3), (-0.1, -1.3)], Color(hex: 0x9a6a44)); d.l([(0, -0.9), (0.38, -1.3)], Color(hex: 0x9a6a44), 0.1)
        d.e(sw, -1.9, 0.95, 0.9, Color(hex: dark)); d.e(-0.5 + sw, -1.6, 0.6, 0.55, Color(hex: dark)); d.e(0.55 + sw, -1.65, 0.55, 0.5, Color(hex: dark))
        d.e(-0.12 + sw * 1.5, -2.05, 0.78, 0.7, Color(hex: leaf)); d.e(-0.5 + sw * 1.5, -1.72, 0.42, 0.36, Color(hex: leaf)); d.e(0.5 + sw * 1.5, -1.8, 0.38, 0.32, Color(hex: leaf))
        d.e(-0.35 + sw * 1.5, -2.3, 0.2, 0.12, .white.opacity(0.22), -0.5)
    }
    /// 전나무(눈을 얹을 수 있다)
    static func pine(_ ctx: GraphicsContext, _ x: Double, _ y: Double, _ k: Double, t: Double, snow: Bool = false, c: UInt32 = 0x3f9a86, shadow sh: Bool = true) {
        if sh { shadow(ctx, x, y, k * 0.8) }
        let d = ctx.pen(x, y, k: k), sw = sin(t * 0.9 + x * 0.02) * 0.03
        d.r(-0.12, -0.5, 0.24, 0.5, 0.04, Color(hex: 0x8a6238))
        for (i, yy) in [-0.35, -1.0, -1.6].enumerated() {
            let w = 0.95 - Double(i) * 0.22, tip = sw * Double(i + 1)
            d.p([(-w, yy), (w, yy), (tip, yy - 1.05)], Color(hex: c))
            d.p([(0, yy), (w, yy), (tip, yy - 1.05)], .black.opacity(0.08))
            if snow { d.p([(-w * 0.52 + tip * 0.5, yy - 0.5), (w * 0.52 + tip * 0.5, yy - 0.5), (tip, yy - 1.05)], Color(hex: 0xfbfdff)); d.e(-w * 0.26 + tip * 0.5, yy - 0.5, w * 0.27, 0.09, Color(hex: 0xfbfdff)); d.e(w * 0.26 + tip * 0.5, yy - 0.5, w * 0.27, 0.09, Color(hex: 0xfbfdff)) }
        }
    }
    static func bush(_ ctx: GraphicsContext, _ x: Double, _ y: Double, _ k: Double, c: UInt32 = 0x5fbf7a, dark: UInt32 = 0x4aa888) {
        let d = ctx.pen(x, y, k: k)
        d.e(-0.7, -0.4, 0.55, 0.5, Color(hex: dark)); d.e(0.7, -0.38, 0.6, 0.5, Color(hex: dark)); d.e(0, -0.62, 0.8, 0.72, Color(hex: c)); d.r(-1.25, -0.4, 2.5, 0.42, 0.2, Color(hex: dark))
        d.e(-0.2, -0.95, 0.24, 0.13, .white.opacity(0.2), -0.4)
    }
    /// 풀포기
    static func tuft(_ ctx: GraphicsContext, _ x: Double, _ y: Double, _ k: Double, c: Color, t: Double = 0) {
        let d = ctx.pen(x, y, k: k), sw = sin(t * 1.6 + x * 0.03) * 0.12
        for (a, h) in [(-0.5, 0.75), (0.0, 1.0), (0.45, 0.8)] { d.p([(a - 0.16, 0), (a + 0.16, 0), (a * 1.5 + sw, -h)], c) }
    }
    /// 들꽃(꽃잎 다섯)
    static func flower(_ ctx: GraphicsContext, _ x: Double, _ y: Double, _ k: Double, c: Color, t: Double = 0, a: Double = 0) {
        let sw = sin(t * 1.4 + x * 0.02) * 0.08 + (a > 0 ? sin(a * 30) * 0.3 * (1 - a) : 0), d = ctx.pen(x, y, k: k)
        d.l([(0, 0), (sw * 0.6, -0.8), (sw * 1.6, -1.6)], Color(hex: 0x3fa08c), 0.13)
        d.e(0.3 + sw * 0.5, -0.7, 0.3, 0.13, Color(hex: 0x4aa888), -0.5)
        let h = d.turned(sw * 1.6, -1.6, sw + t * 0.1)
        for i in 0..<5 { let q = Double(i) / 5 * TAU; h.e(cos(q) * 0.36, sin(q) * 0.36, 0.3, 0.3, c) }
        h.e(0, 0, 0.24, 0.24, Color(hex: 0xfbe07a))
    }
    /// 나무 울타리
    static func fence(_ ctx: GraphicsContext, _ x0: Double, _ x1: Double, _ y: Double, _ k: Double, c: UInt32 = 0xfbf6ea) {
        var x = x0
        while x <= x1 {
            var p = Path()
            p.move(to: CGPoint(x: x - k * 0.2, y: y)); p.addLine(to: CGPoint(x: x - k * 0.2, y: y - k * 0.85)); p.addLine(to: CGPoint(x: x, y: y - k)); p.addLine(to: CGPoint(x: x + k * 0.2, y: y - k * 0.85)); p.addLine(to: CGPoint(x: x + k * 0.2, y: y)); p.closeSubpath()
            ctx.fill(p, with: .color(Color(hex: c)))
            x += k * 0.62
        }
        for f in [0.35, 0.7] { ctx.fill(Path(roundedRect: CGRect(x: x0 - k * 0.3, y: y - k * f - k * 0.06, width: x1 - x0 + k * 0.6, height: k * 0.12), cornerRadius: k * 0.05), with: .color(Color(hex: c).opacity(0.9))) }
        ctx.fill(Path(CGRect(x: x0 - k * 0.3, y: y - k * 0.35 + k * 0.06, width: x1 - x0 + k * 0.6, height: 2)), with: .color(.black.opacity(0.06)))
    }
}

/// 살아 있는 친구(곰·토끼·고양이·여우): 숨 쉬고, 눈을 깜빡이고, 손가락 쪽을 보고, 기뻐서 폴짝 뛰고, 놀라고, 손을 든다.
/// 발밑이 원점이고 키는 k의 2.8배쯤. 팔은 어깨에서 든 각도(0 차렷 · π/2 옆으로 · π 만세)로 주고, 손 자리를 돌려받아 물건을 쥐여 준다.
struct QeFriend {
    enum Kind { case bear, bunny, cat, fox }
    var kind = Kind.bear
    var hat = 0                 // 0 없음, 1 밀짚모자, 2 털모자, 3 탐험 모자, 4 챙 모자
    var tint = Color.coral      // 모자 띠·목도리 색
    var scarf = false
    private(set) var t = Double.random(in: 0...9), joy = 9.0, wow = 9.0
    private var look = CGPoint.zero, eye = CGPoint.zero, lookHold = 0.0

    init(_ kind: Kind = .bear, hat: Int = 0, tint: Color = .coral, scarf: Bool = false) { self.kind = kind; self.hat = hat; self.tint = tint; self.scarf = scarf }

    mutating func tick(_ dt: Double) {
        t += dt; joy += dt; wow += dt; lookHold -= dt
        if lookHold <= 0 { look.x *= 1 - min(1, dt * 1.2); look.y *= 1 - min(1, dt * 1.2) }
        eye.x += (look.x - eye.x) * min(1, dt * 9); eye.y += (look.y - eye.y) * min(1, dt * 9)
    }
    /// (px, py)를 본다. (x, y)는 친구 발밑
    mutating func watch(_ px: Double, _ py: Double, from x: Double, _ y: Double, k: Double) {
        look = CGPoint(x: clamp((px - x) / (k * 4), -1, 1), y: clamp((py - (y - k * 2.1)) / (k * 4), -1, 1)); lookHold = 1.2
    }
    mutating func cheer() { joy = 0 }
    mutating func gasp() { wow = 0 }
    /// 폴짝 뛴 높이(k의 배수)
    var hop: Double { joy < 1.1 ? abs(sin(joy * 8.6)) * (1 - joy / 1.1) * 0.3 : 0 }
    /// s쪽(-1 왼쪽, 1 오른쪽) 손이 있는 자리
    func hand(_ s: Double, raise: Double, at x: Double, _ y: Double, k: Double) -> CGPoint {
        CGPoint(x: x + (s * 0.62 + s * sin(raise) * 0.76) * k, y: y + (-1.4 + cos(raise) * 0.76 - hop) * k)
    }

    func draw(_ ctx: GraphicsContext, _ x: Double, _ y: Double, k: Double, armL: Double = 0.42, armR: Double = 0.42, lean: Double = 0, shadow: Bool = true, feet: Bool = true) {
        let body: UInt32, dark: UInt32, tan: UInt32
        switch kind {
        case .bear: (body, dark, tan) = (0xa9764a, 0x8a5c38, 0xe6c79c)
        case .bunny: (body, dark, tan) = (0xf6efe6, 0xdccfc0, 0xffffff)
        case .cat: (body, dark, tan) = (0xf2a654, 0xd98838, 0xfbe6c4)
        case .fox: (body, dark, tan) = (0xea7a40, 0xc95e2a, 0xfbf0dc)
        }
        let B = Color(hex: body), D = Color(hex: dark), N = Color(hex: tan), nose = Color(hex: 0x4a3a2e), tint = self.tint
        let hop = self.hop, happy = joy < 1.3, wowed = wow < 0.7
        if shadow { Qe.shadow(ctx, x, y + k * 0.04, k * (1.0 - hop * 0.8)) }
        var g = ctx
        g.translateBy(x: x, y: y - hop * k); g.rotate(by: .radians(lean + sin(t * 1.3) * 0.008))
        let sq = joy < 1.1 ? sin(joy * 17.2) * 0.03 * (1 - joy / 1.1) : 0
        g.scaleBy(x: 1 - sq, y: 1 + sq)
        let T = t, eye = self.eye, kind = self.kind, hat = self.hat, scarf = self.scarf
        g.volume(CGRect(x: -k * 1.6, y: -k * 3.4, width: k * 3.2, height: k * 3.5)) { l in
            let d = Pen(g: l, k: k), br = 1 + sin(T * 1.8) * 0.014
            if feet { for s in [-1.0, 1.0] { d.e(s * 0.42, -0.12, 0.32, 0.18, D); d.e(s * 0.42, -0.1, 0.17, 0.09, N) } }
            for (s, r) in [(-1.0, armL), (1.0, armR)] {                 // 팔
                let arm = d.turned(s * 0.62, -1.4, -s * r)
                arm.e(0, 0.36, 0.2, 0.46, B); arm.e(0, 0.74, 0.19, 0.17, D)
            }
            d.e(0, -0.92, 0.76 * br, 0.8, B); d.e(0, -0.86, 0.47 * br, 0.5, N)
            if scarf { d.r(-0.6, -1.56, 1.2, 0.3, 0.14, tint); d.r(0.2, -1.5, 0.3, 0.72, 0.1, tint); d.r(0.2, -0.95, 0.3, 0.1, 0, .white.opacity(0.45)) }
            let hx = eye.x * 0.05, hy = eye.y * 0.03                      // 머리가 보는 쪽으로 살짝 따라간다
            let h = Pen(g: d.turned(hx, hy, eye.x * 0.05).g, k: k)
            switch kind {                                                // 귀
            case .bear: for s in [-1.0, 1.0] { h.e(s * 0.5, -2.5, 0.23, 0.23, B); h.e(s * 0.5, -2.5, 0.12, 0.12, N) }
            case .bunny:
                for s in [-1.0, 1.0] { let w = sin(T * 1.7 + s) * 0.04 + (wowed ? 0.12 : 0); h.e(s * 0.3, -2.95, 0.17, 0.52, B, s * (0.16 - w)); h.e(s * 0.3, -2.92, 0.08, 0.36, Color(hex: 0xf2b8c0), s * (0.16 - w)) }
            default: for s in [-1.0, 1.0] { h.p([(s * 0.66, -2.2), (s * 0.56, -2.86), (s * 0.12, -2.5)], kind == .fox ? D : B); h.p([(s * 0.56, -2.3), (s * 0.52, -2.68), (s * 0.28, -2.46)], N) }
            }
            h.e(0, -2.0, 0.7, 0.62, B)
            if kind == .fox { for s in [-1.0, 1.0] { h.e(s * 0.38, -1.8, 0.34, 0.3, N) } }
            h.e(0, -1.84, 0.32, 0.25, N)
            let blink = T.truncatingRemainder(dividingBy: 4.2) < 0.12 || (T + 1.9).truncatingRemainder(dividingBy: 9.3) < 0.1
            if happy { for s in [-1.0, 1.0] { h.l([(s * 0.27 - 0.1, -2.08), (s * 0.27, -2.17), (s * 0.27 + 0.1, -2.08)], .ink, 0.055) } }
            else if blink, !wowed { for s in [-1.0, 1.0] { h.l([(s * 0.27 - 0.1, -2.12), (s * 0.27 + 0.1, -2.12)], .ink, 0.05) } }
            else {
                let er = wowed ? 0.125 : 0.1
                for s in [-1.0, 1.0] { h.e(s * 0.27 + eye.x * 0.035, -2.12 + eye.y * 0.03, er, er * 1.15, .ink); h.e(s * 0.27 - 0.03 + eye.x * 0.06, -2.16 + eye.y * 0.05, 0.036, 0.036, .white) }
            }
            h.blush(0, -1.93, 0.47)
            h.e(0, -1.94, 0.1, 0.07, kind == .bunny ? Color(hex: 0xe9867a) : nose); h.e(-0.03, -1.96, 0.03, 0.02, .white.opacity(0.6))
            if happy { h.dome(0, -1.8, 0.13, -0.14, nose); h.e(0, -1.72, 0.07, 0.04, .coral) }
            else if wowed { h.e(0, -1.72, 0.065, 0.08, nose) }
            else { h.smile(0, -1.78, 0.1) }
            switch hat {
            case 1: h.e(0, -2.46, 0.92, 0.17, Color(hex: 0xf0d48a)); h.dome(0, -2.46, 0.5, 0.46, Color(hex: 0xf5dfa0)); h.r(-0.5, -2.62, 1.0, 0.14, 0.02, tint)
            case 2: h.dome(0, -2.36, 0.66, 0.52, tint); h.r(-0.7, -2.5, 1.4, 0.22, 0.11, Color(hex: 0xfbf6ea)); h.e(0, -2.92, 0.17, 0.17, Color(hex: 0xfbf6ea))
            case 3: h.dome(0, -2.42, 0.6, 0.5, Color(hex: 0xe9d9a8)); h.e(0, -2.42, 0.86, 0.13, Color(hex: 0xdcc88e)); h.r(-0.6, -2.58, 1.2, 0.12, 0.02, tint)
            case 4: h.dome(0, -2.4, 0.62, 0.46, tint); h.r(-0.1, -2.5, 1.0, 0.14, 0.07, tint); h.r(-0.1, -2.42, 1.0, 0.06, 0.03, .black.opacity(0.15)); h.e(0, -2.84, 0.08, 0.06, .white.opacity(0.7))
            default: break
            }
        }
    }
}

/// (확인용) JOMUL_QECTL=<파일>로 띄우면, 그 파일에 적힌 "놀이id 장면번호"를 읽어 앱을 다시 띄우지 않고 놀이와 장면을 바꾼다.
/// 환경 변수가 없으면 아무 일도 하지 않고 놀이를 그대로 돌려준다.
final class QeHost: ToyModel {
    private static let ctl = ProcessInfo.processInfo.environment["JOMUL_QECTL"]
    private static var building = false
    private var inner: any ToyModel, last = "", next = 0.0
    private init(_ m: any ToyModel) { inner = m }
    static func make(_ f: () -> any ToyModel) -> any ToyModel { ctl == nil || building ? f() : QeHost(f()) }
    func tick(_ date: Date, _ size: CGSize) {
        let now = date.timeIntervalSinceReferenceDate
        if now > next, let path = Self.ctl {
            next = now + 0.25
            if let s = try? String(contentsOfFile: path, encoding: .utf8), s != last {
                last = s
                let parts = s.split(whereSeparator: { $0 == " " || $0 == "\n" }).map(String.init)
                if let id = parts.first, let p = Plays.all.first(where: { $0.id == id }) {
                    Qe.demo = parts.count > 1 ? Int(parts[1]) ?? 0 : 0
                    Self.building = true; inner = p.make(); Self.building = false
                }
            }
        }
        inner.tick(date, size)
    }
    func draw(_ ctx: GraphicsContext) { inner.draw(ctx) }
    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) { inner.touch(id, phase, p) }
}
