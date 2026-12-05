import SwiftUI

/// 빨래 널기 — 뒷마당 빨랫줄. 바구니의 젖은 빨래를 끌어다 줄에 놓으면 집게 두 개가 딸깍 물고, 물이 똑똑 떨어지다 바람에 흔들린다.
/// 해가 지나가며 마르면 팔랑팔랑 반짝인다: 톡 누르면 집게가 풀리고 저절로 개어져 걸상 위에 쌓인다. 양말은 짝 옆에 널면 딩.
/// 해를 누르면 잠깐 더 빨리 마른다. 다 개면 토끼가 폴짝 뛰고 잔치.
final class LaundryPlay: ToyModel {
    /// kind: 0 셔츠, 1 바지, 2 원피스, 3 수건, 4 양말. state: 0 바구니, 1 손에, 2 줄에, 3 개어지는 중, 4 갠 것
    private struct Item { var kind: Int; var c: UInt32; var state = 0, slot = -1, order = 0; var x = 0.0, y = 0.0, wet = 1.0, t = 0.0, shake = 9.0 }

    private var clock = Clock(), sparks = Sparks(), pal = QeFriend(.bunny, hat: 1, tint: .coral)
    private var W = 0.0, H = 0.0
    private var u: Double { Qe.unit(W, H) }
    private var items: [Item] = [], drags: [Int: Int] = [:], fingers: [Int: CGPoint] = [:]
    private var boost = 0.0, sunSpin = 0.0, sunHit = 9.0, winT = -1.0, round = 0, placed = false, confT = 0.0, basketT = 9.0

    private var wide: Bool { Qg.wide(W, H) }
    private var pad: Bool { Qe.pad(W, H) }
    private var g: Double { min(W * (wide ? 0.05 : 0.108), H * (wide ? 0.105 : 0.08), 54) }      // 빨래 크기의 단위
    private var hz: Double { H * 0.6 }                                            // 풀밭이 시작되는 높이
    private var span: (l: Double, r: Double) { let h = min(W * 0.43, g * 8.6); return (W / 2 - h, W / 2 + h) }
    private var lineTop: Double { H * (wide ? (pad ? 0.3 : 0.23) : 0.36) }
    private func slotX(_ j: Int) -> Double { span.l + (span.r - span.l) * (0.11 + 0.78 * Double(j) / 4) }
    private func lineY(_ x: Double) -> Double { let f = (x - span.l) / (span.r - span.l) * 2 - 1; return lineTop + g * 0.55 * (1 - f * f) }
    private var basket: CGPoint { CGPoint(x: wide ? W / 2 - g * 5.2 : W * 0.28, y: H * (pad ? 0.8 : 0.86)) }
    private var pile: CGPoint { CGPoint(x: wide ? W / 2 + g * 5.2 : W * 0.76, y: H * (pad ? 0.8 : 0.86) - g * 0.5) }
    private var sun: CGPoint { let a = (clock.T * 0.05 + 0.2).truncatingRemainder(dividingBy: 1); return CGPoint(x: W * (0.12 + 0.76 * a), y: H * (wide ? 0.2 : 0.17) - sin(a * .pi) * H * 0.035) }
    private var sunR: Double { clamp(u * 0.065, 24, 40) }
    private var palK: Double { clamp(g * 0.95, 30, 48) }
    private var palAt: (x: Double, y: Double) { (span.r - g * 1.9, hz + palK * 1.3) }
    private func rest(_ i: Int) -> CGPoint { CGPoint(x: Double(basket.x) + (Double(i) - 2) * 0.72 * g, y: Double(basket.y) - 1.35 * g) }

    private func newRound() {
        let cs: [UInt32] = [Qb.coral, Qb.mustard, Qb.sky, Qb.sage, Qb.plum, Qb.pink].shuffled()
        let kinds = [0, 1, 2, 3].shuffled().prefix(3)
        items = (kinds.enumerated().map { Item(kind: $0.element, c: cs[$0.offset]) } + [Item(kind: 4, c: cs[3]), Item(kind: 4, c: cs[3])]).shuffled()
        winT = -1; placed = false; round += 1
    }

    func tick(_ date: Date, _ size: CGSize) {
        W = Double(size.width); H = Double(size.height)
        if items.isEmpty {
            newRound()
            if Qe.demo == 1 {                                   // (확인용) 셋은 줄에(하나는 다 말랐다), 하나는 손에
                for (j, w) in [0.0, 0.7, 0.35].enumerated() { items[j].state = 2; items[j].slot = [0, 2, 3][j]; items[j].wet = w }
                items[3].state = 1; drags[-9] = 3; fingers[-9] = CGPoint(x: W * 0.62, y: H * 0.66)
            }
            if Qe.demo == 2 { for i in items.indices { items[i].state = 4; items[i].order = i; items[i].wet = 0 }; winT = 0.1; pal.cheer() }   // (확인용) 다 갰다
        }
        let dt = clock.step(date); sparks.tick(dt); pal.tick(dt)
        boost = max(0, boost - dt); sunSpin += dt * (boost > 0 ? 6 : 0.4); sunHit += dt; basketT += dt
        if let f = fingers.values.first { pal.watch(f.x, f.y, from: palAt.x, palAt.y, k: palK) }
        if winT >= 0 {
            winT += dt; confT += dt
            if confT > 0.12, winT < 2 { confT = 0; sparks.add(4, Double.random(in: 0...W), -10, vx: Double.random(in: -40...40), vy: 60, life: 2.4, c: [.coral, .mustard, .sky, .sage][Int.random(in: 0...3)]) }
            if winT > 2.6, Qe.demo != 2 { newRound() }
        }
        for i in items.indices {
            items[i].t += dt; items[i].shake += dt
            var to = rest(i)
            switch items[i].state {
            case 1: if let f = drags.first(where: { $0.value == i }).flatMap({ fingers[$0.key] }) { to = CGPoint(x: f.x, y: f.y - g * 2.3) }
            case 2:
                let x = slotX(items[i].slot); to = CGPoint(x: x, y: lineY(x))
                let was = items[i].wet
                items[i].wet = max(0, was - dt / 7 * (boost > 0 ? 4 : 1))
                if was > 0.25, Double.random(in: 0...1) < dt * 2.5 * was { sparks.add(3, x + Double.random(in: -0.5...0.5) * g, lineY(x) + g * 1.6, vy: 30, life: 0.7, c: Color(hex: 0x8ecbe8), size: 0.9) }
                if was > 0, items[i].wet == 0 { S.glass(PENTA[6 + i % 3], 0.4); sparks.burst(x, lineY(x) + g * 0.8, n: 6, speed: 110, colors: [.white, .mustard]); pal.cheer() }
            case 3, 4:
                to = CGPoint(x: Double(pile.x), y: Double(pile.y) - Double(items[i].order) * 0.42 * g)
                if items[i].state == 3, items[i].t > 0.55 {
                    items[i].state = 4; items[i].t = 0; S.thock()
                    if items.allSatisfy({ $0.state == 4 }) { winT = 0; pal.cheer(); Cheer.win(&sparks, W / 2, H * 0.5) }
                }
            default: break
            }
            if !placed { items[i].x = Double(to.x); items[i].y = Double(to.y) }
            let e = min(1, dt * (items[i].state == 1 ? 22 : 9))
            items[i].x += (Double(to.x) - items[i].x) * e; items[i].y += (Double(to.y) - items[i].y) * e
        }
        placed = true
    }

    // MARK: 그리기

    /// 위쪽 가운데(집게 자리)를 원점으로 아래로 늘어진 빨래
    private func garment(_ ctx: GraphicsContext, _ it: Item, _ x: Double, _ y: Double, ang: Double, sy: Double = 1, s: Double = 1) {
        var c0 = ctx
        c0.translateBy(x: x, y: y); c0.rotate(by: .radians(ang)); c0.scaleBy(x: s, y: sy * s)
        c0.drawLayer { c in
        let d = Pen(g: c, k: g), col = Color(hex: it.c), lite = Qb.lite(it.c, 0.5), dark = Qb.dark(it.c, 0.2), un = g * 0.1
        switch it.kind {
        case 0:
            Qe.solid(c, d.path([(-0.5, 0), (-1.08, 0.36), (-0.86, 0.8), (-0.56, 0.62), (-0.56, 1.52), (0.56, 1.52), (0.56, 0.62), (0.86, 0.8), (1.08, 0.36), (0.5, 0)]), col, under: un)
            d.p([(-0.26, 0), (0, 0.3), (0.26, 0)], lite); d.p([(-0.14, 0), (0, 0.16), (0.14, 0)], dark)
            for j in 0..<3 { d.e(0, 0.52 + Double(j) * 0.3, 0.05, 0.05, lite) }
            d.r(-0.56, 1.3, 1.12, 0.08, 0, lite.opacity(0.7))
        case 1:
            Qe.solid(c, d.path([(-0.62, 0), (0.62, 0), (0.72, 1.62), (0.12, 1.62), (0, 0.62), (-0.12, 1.62), (-0.72, 1.62)]), col, under: un)
            d.r(-0.62, 0, 1.24, 0.18, 0.04, lite); d.r(0.24, 0.3, 0.28, 0.28, 0.06, dark.opacity(0.5)); d.e(0, 0.09, 0.05, 0.05, dark)
        case 2:
            Qe.solid(c, d.path([(-0.4, 0), (-0.14, 0.08), (0.14, 0.08), (0.4, 0), (0.46, 0.52), (0.94, 1.62), (-0.94, 1.62), (-0.46, 0.52)]), col, under: un)
            d.r(-0.47, 0.46, 0.94, 0.13, 0.06, lite)
            for (fx, fy) in [(-0.4, 0.95), (0.1, 0.85), (0.5, 1.2), (-0.1, 1.3), (-0.55, 1.4)] { d.e(fx, fy, 0.07, 0.07, lite) }
        case 3:
            Qe.solid(c, Path(roundedRect: CGRect(x: -0.68 * g, y: 0, width: 1.36 * g, height: 1.62 * g), cornerRadius: 0.07 * g), col, under: un)
            d.r(-0.68, 1.06, 1.36, 0.14, 0, lite); d.r(-0.68, 1.28, 1.36, 0.08, 0, lite); d.r(-0.68, 0.16, 1.36, 0.06, 0, lite.opacity(0.6))
            for j in 0..<6 { d.r(-0.62 + Double(j) * 0.23, 1.6, 0.1, 0.14, 0.04, col) }
        default:
            var p = Path(roundedRect: CGRect(x: -0.32 * g, y: 0, width: 0.64 * g, height: 1.25 * g), cornerRadius: 0.12 * g)
            p.addEllipse(in: CGRect(x: -0.32 * g, y: 0.86 * g, width: 1.1 * g, height: 0.62 * g))
            Qe.solid(c, p, col, under: un)
            d.r(-0.32, 0.04, 0.64, 0.12, 0.04, lite); d.r(-0.32, 0.24, 0.64, 0.08, 0, lite); d.e(0.56, 1.2, 0.2, 0.22, lite); d.e(-0.16, 1.02, 0.16, 0.16, lite.opacity(0.7))
        }
        if it.wet > 0.02 {                                      // 젖은 자리는 아래쪽이 짙다
            let h = it.kind == 4 ? 1.5 : 1.64
            c.blendMode = .sourceAtop
            c.fill(Path(CGRect(x: -1.2 * g, y: h * (1 - it.wet) * g, width: 2.4 * g, height: h * it.wet * g + g * 0.2)), with: .color(Color(hex: 0x2f3b55, opacity: 0.22)))
        }
        }
    }

    private func folded(_ ctx: GraphicsContext, _ it: Item, _ x: Double, _ y: Double, s: Double = 1) {
        var c = ctx; c.translateBy(x: x, y: y); c.scaleBy(x: s, y: s)
        let d = Pen(g: c, k: g)
        Qe.solid(c, Path(roundedRect: CGRect(x: -0.85 * g, y: -0.42 * g, width: 1.7 * g, height: 0.44 * g), cornerRadius: 0.16 * g), Color(hex: it.c), under: g * 0.1)
        d.r(-0.85, -0.42, 1.7, 0.1, 0.05, .white.opacity(0.35)); d.r(-0.5, -0.24, 1.0, 0.06, 0.03, Qb.lite(it.c, 0.5))
    }

    private func peg(_ ctx: GraphicsContext, _ x: Double, _ y: Double) {
        let r = CGRect(x: x - g * 0.1, y: y - g * 0.34, width: g * 0.2, height: g * 0.56)
        ctx.fill(Path(roundedRect: r.offsetBy(dx: 0, dy: 2), cornerRadius: g * 0.07), with: .color(Color(hex: 0x9a744a)))
        ctx.fill(Path(roundedRect: r, cornerRadius: g * 0.07), with: .color(.maple))
        ctx.fill(Path(CGRect(x: r.minX, y: r.midY - 1.5, width: r.width, height: 3)), with: .color(Color(hex: 0x8792a0)))
    }

    private func drawYard(_ ctx: GraphicsContext) {
        let T = clock.T, s = u
        Qg.skyHills(ctx, W, H, hz: hz, t: T)
        // 해(누르면 빙글, 더 빨리 마른다)
        let sp = sun, sr = sunR * (1 + (sunHit < 0.5 ? sin(sunHit / 0.5 * .pi) * 0.25 : 0) + (boost > 0 ? 0.1 : 0))
        Qe.sun(ctx, Double(sp.x), Double(sp.y), sr, t: sunSpin * 3)
        Qe.hill(ctx, W, H, y: hz + s * 0.02, amp: s * 0.012, len: s * 0.5, phase: 0.6, Color(hex: 0xa6dfae), Color(hex: 0x86cf98))
        Qe.tree(ctx, wide ? W * 0.36 : W * 0.2, hz + s * 0.02, clamp(s * 0.2, 60, 110), t: T, shadow: false)
        Qe.fence(ctx, -BLEED, W + BLEED, hz + s * 0.035, clamp(s * 0.1, 34, 56))
        if wide || pad { Qe.bush(ctx, span.r + g * 2.2, hz + s * 0.08, clamp(s * 0.07, 26, 44)); Qe.bush(ctx, W * 0.03, hz + s * 0.1, clamp(s * 0.06, 22, 38), c: 0x6fc98a) }
        for i in 0..<(pad ? 12 : 7) {
            let x = Qg.rnd(i, 0.618) * W, y = hz + s * 0.1 + Qg.rnd(i, 0.371) * (H - hz - s * 0.12)
            if i % 2 == 0 { Qe.tuft(ctx, x, y, clamp(s * 0.035, 12, 20), c: Color(hex: 0x6fc98a), t: T) }
            else { Qe.flower(ctx, x, y, clamp(s * 0.03, 11, 17), c: [.white, Color(hex: 0xf7a1b6), Color(hex: 0xfbe07a)][i % 3], t: T) }
        }
        if pad { drawLawn(ctx) }
    }

    /// 큰 화면의 넓은 잔디밭: 디딤돌 길, 빨래 대야, 꽃밭, 나비
    private func drawLawn(_ ctx: GraphicsContext) {
        let T = clock.T, s = u, bottom = H - s * 0.04, top = hz + s * 0.2
        for i in 0..<6 {                                                     // 디딤돌 길(멀수록 작게)
            let f = Double(i) / 5, x = W * (0.52 + sin(f * 2.6 + 0.4) * 0.06), y = bottom - (bottom - top) * f, rx = s * (0.1 - f * 0.045)
            ctx.fill(ellipsePath(x, y + 5, rx, rx * 0.42), with: .color(Color(hex: 0x6fb686, opacity: 0.55)))
            ctx.fill(ellipsePath(x, y, rx, rx * 0.42), with: .color(Color(hex: 0xe0dccb)))
            ctx.fill(ellipsePath(x - rx * 0.2, y - rx * 0.08, rx * 0.55, rx * 0.2), with: .color(.white.opacity(0.35)))
        }
        // 빨래 대야: 나무 통에 비눗물과 방울, 기대 놓은 빨래판
        let tx = W * 0.12, ty = H * 0.93, d = ctx.pen(tx, ty, k: clamp(s * 0.1, 44, 62))
        Qe.shadow(ctx, tx, ty + 2, d.k * 1.25, o: 0.1)
        d.p([(0.75, -1.55), (1.25, -1.55), (1.5, -0.1), (1.0, -0.1)], Color(hex: 0xd9b27c)); for j in 0..<4 { d.l([(0.92 + Double(j) * 0.03, -1.3 + Double(j) * 0.28), (1.26 + Double(j) * 0.04, -1.3 + Double(j) * 0.28)], Color(hex: 0xb98d5a), 0.07) }
        d.p([(-1.1, -0.78), (1.1, -0.78), (0.92, 0), (-0.92, 0)], Color(hex: 0xc99a62)); d.e(0, 0, 0.92, 0.16, Color(hex: 0xc99a62))
        for q in [-0.55, 0.0, 0.55] { d.l([(q * 1.15, -0.74), (q, 0.08)], Color(hex: 0xa97a48), 0.035) }
        d.l([(-1.03, -0.5), (1.03, -0.5)], Color(hex: 0x8d98a8), 0.09); d.l([(-0.96, -0.18), (0.96, -0.18)], Color(hex: 0x8d98a8), 0.09)
        d.e(0, -0.78, 1.1, 0.3, Color(hex: 0xb58a58)); d.e(0, -0.78, 0.98, 0.24, Color(hex: 0xcdeaf6))
        for (j, q) in [(-0.5, 0.2), (-0.1, 0.27), (0.35, 0.22), (0.62, 0.15), (-0.72, 0.13), (0.1, 0.16)].enumerated() { d.e(q.0, -0.86 - q.1 * 0.4 + sin(T * 1.6 + Double(j)) * 0.02, q.1, q.1, .white.opacity(0.92)) }
        for j in 0..<3 { let a = (T * 0.22 + Double(j) * 0.33).truncatingRemainder(dividingBy: 1); d.g.stroke(ellipsePath((-0.3 + Double(j) * 0.35 + sin(T + Double(j)) * 0.1) * d.k, (-1.1 - a * 1.5) * d.k, d.k * (0.1 + a * 0.08), d.k * (0.1 + a * 0.08)), with: .color(.white.opacity(0.9 * (1 - a))), lineWidth: 2.5) }
        // 꽃밭: 오른쪽 아래 구석에 덤불과 꽃 무더기
        let bx = W * 0.88, by = H * 0.95, cols: [Color] = [.coral, Color(hex: 0xf7a1b6), Color(hex: 0xfbe07a), .white, .plum]
        Qe.bush(ctx, bx + s * 0.06, by - s * 0.02, clamp(s * 0.08, 34, 50)); Qe.bush(ctx, bx - s * 0.1, by + s * 0.01, clamp(s * 0.06, 26, 38), c: 0x6fc98a)
        for j in 0..<9 { Qe.flower(ctx, bx + (Qg.rnd(j, 0.618) - 0.5) * s * 0.42, by + (Qg.rnd(j, 0.371) - 0.3) * s * 0.1, clamp(s * 0.036, 15, 22), c: cols[j % cols.count], t: T + Double(j)) }
        for j in 0..<16 { let x = Qg.rnd(j + 20, 0.618) * W, y = top + Qg.rnd(j + 20, 0.371) * (bottom - top); Qe.tuft(ctx, x, y, clamp(s * 0.035, 14, 20), c: Color(hex: 0x6fc98a, opacity: 0.8), t: T + Double(j)) }
        for j in 0..<2 {                                                     // 나비
            let x = W * (j == 0 ? 0.4 : 0.7) + sin(T * 0.5 + Double(j) * 2) * s * 0.14, y = H * (j == 0 ? 0.9 : 0.72) + sin(T * 1.3 + Double(j)) * s * 0.04
            ctx.thing(.butterfly, x, y, k: clamp(s * 0.035, 16, 22), t: T * 1.4 + Double(j), shadow: false)
        }
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        let T = clock.T, sp = span
        drawYard(ctx)
        pal.draw(ctx, palAt.x, palAt.y, k: palK, armL: winT >= 0 ? 2.6 : 0.42, armR: winT >= 0 ? 2.6 : 0.42)
        // 장대와 줄
        for x in [sp.l, sp.r] {
            let foot = hz + g * 1.5
            Qe.shadow(ctx, x, foot, g * 0.7, o: 0.09)
            Qe.wood(ctx, CGRect(x: x - g * 0.16, y: lineTop - g * 0.5, width: g * 0.32, height: foot - lineTop + g * 0.5), radius: g * 0.14, .beech, under: 0)
            Qe.wood(ctx, CGRect(x: x - g * 0.7, y: lineTop - g * 0.3, width: g * 1.4, height: g * 0.26), radius: g * 0.12, .beech, grain: false, under: 3)
        }
        var line = Path()
        line.move(to: CGPoint(x: sp.l, y: lineTop)); line.addQuadCurve(to: CGPoint(x: sp.r, y: lineTop), control: CGPoint(x: W / 2, y: lineTop + g * 1.1))
        ctx.stroke(line.offsetBy(dx: 0, dy: 2), with: .color(.black.opacity(0.1)), style: StrokeStyle(lineWidth: 4.5, lineCap: .round))
        ctx.stroke(line, with: .color(Color(hex: 0xfbf3e2)), style: StrokeStyle(lineWidth: 4.5, lineCap: .round))
        ctx.stroke(line, with: .color(Color(hex: 0xb58a58)), style: StrokeStyle(lineWidth: 4.5, lineCap: .butt, dash: [5, 7]))
        // 줄에 걸린 빨래
        for (i, it) in items.enumerated() where it.state == 2 {
            let dry = it.wet == 0, sh = Qg.wob(it.shake, 0.3, speed: 20, fade: 5)
            let ang = sin(T * 1.4 + Double(i)) * 0.07 + (dry ? sin(T * 9 + Double(i)) * 0.05 : 0) + sh
            if dry { Qe.glow(ctx, it.x, it.y + g * 0.8, g * 1.7, .white, t: T + Double(i), o: 0.55) }
            ctx.volume(CGRect(x: it.x - g, y: it.y, width: g * 2, height: g * 2)) { l in garment(l, it, it.x, it.y, ang: ang, sy: 1 + Qg.wob(it.shake, 0.12, speed: 16, fade: 5)) }
            if it.kind == 4 { peg(ctx, it.x, it.y) } else { for s in [-1.0, 1.0] { peg(ctx, it.x + s * 0.4 * g, it.y) } }
            if dry { Qg.twinkle(ctx, it.x + g * 0.7, it.y + g * 0.35, g * 0.24, .white, t: T + Double(i)); Qg.twinkle(ctx, it.x - g * 0.6, it.y + g * 1.2, g * 0.17, .white, t: T * 1.3 + Double(i)) }
        }
        // 걸상과 갠 빨래
        let pl = pile, px = Double(pl.x), py = Double(pl.y)
        Qe.shadow(ctx, px, py + g * 1.02, g * 1.5, o: 0.09)
        for s in [-1.0, 1.0] { ctx.fill(Path(roundedRect: CGRect(x: px + s * g * 0.95 - g * 0.12, y: py + g * 0.2, width: g * 0.24, height: g * 0.82), cornerRadius: g * 0.08), with: .color(Color(hex: 0xb58a58))) }
        Qe.wood(ctx, CGRect(x: px - g * 1.4, y: py, width: g * 2.8, height: g * 0.3), radius: g * 0.13, .beech, under: 5)
        for it in items.filter({ $0.state == 4 }).sorted(by: { $0.order < $1.order }) {
            ctx.volume(CGRect(x: it.x - g, y: it.y - g, width: g * 2, height: g)) { l in folded(l, it, it.x, it.y, s: 1 + Qg.wob(it.t, 0.2, speed: 18, fade: 6)) }
        }
        // 바구니: 뒤, 빨래, 앞
        let bq = 1 + Qg.wob(basketT, 0.06, speed: 18, fade: 6)
        var bg = ctx; bg.translateBy(x: Double(basket.x), y: Double(basket.y) + g * 0.85); bg.scaleBy(x: 2 - bq, y: bq); bg.translateBy(x: -Double(basket.x), y: -Double(basket.y) - g * 0.85)
        Qe.shadow(ctx, Double(basket.x), Double(basket.y) + g * 0.86, g * 2.2, o: 0.1)
        let b = bg.pen(Double(basket.x), Double(basket.y), k: g)
        b.e(0, -0.6, 2.2, 0.36, Color(hex: 0x9a744a))
        for (i, it) in items.enumerated() where it.state == 0 { garment(bg, it, it.x, it.y, ang: (Double(i) - 2) * 0.12 + sin(T * 1.2 + Double(i)) * 0.02) }
        bg.volume(CGRect(x: Double(basket.x) - g * 2.3, y: Double(basket.y) - g * 0.7, width: g * 4.6, height: g * 1.7)) { l in
            let q = l.pen(Double(basket.x), Double(basket.y), k: g)
            Qe.solid(q.g, q.path([(-2.2, -0.6), (2.2, -0.6), (1.82, 0.85), (-1.82, 0.85)]), Color(hex: 0xd9b27c), under: g * 0.12)
            for j in 0..<3 { q.r(-2.08 + Double(j) * 0.09, -0.3 + Double(j) * 0.36, 4.16 - Double(j) * 0.18, 0.09, 0.04, Color(hex: 0xb58a58, opacity: 0.7)) }
            for j in 0..<9 { q.r(-1.8 + Double(j) * 0.44, -0.5, 0.08, 1.3, 0.04, Color(hex: 0xb58a58, opacity: 0.35)) }
            Qe.solid(q.g, Path(roundedRect: CGRect(x: -2.32 * g, y: -0.74 * g, width: 4.64 * g, height: 0.28 * g), cornerRadius: 0.14 * g), Color(hex: 0xecd0a2), under: g * 0.07)
        }
        // 개어지는 중, 손에 든 것
        for it in items where it.state == 3 {
            if it.t < 0.3 { garment(ctx, it, it.x, it.y, ang: it.t * 3, sy: 1 - it.t * 2.4) } else { folded(ctx, it, it.x, it.y) }
        }
        for it in items where it.state == 1 {
            Qe.shadow(ctx, it.x, it.y + g * 3.2, g * 0.8, o: 0.07)
            ctx.volume(CGRect(x: it.x - g, y: it.y, width: g * 2, height: g * 2)) { l in garment(l, it, it.x, it.y, ang: sin(T * 6) * 0.08, s: 1.14) }
            if it.y < lineTop + g * 3.4 {                       // 줄 가까이 오면 놓을 자리가 빛난다
                let used = Set(items.filter { $0.state == 2 }.map { $0.slot })
                if let s = (0..<5).filter({ !used.contains($0) }).min(by: { abs(slotX($0) - it.x) < abs(slotX($1) - it.x) }) { Qe.glow(ctx, slotX(s), lineY(slotX(s)) + g * 0.3, g * 0.9, .mustard, t: T, o: 0.6) }
            }
        }
        sparks.draw(ctx)
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        let x = Double(p.x), y = Double(p.y), near = max(44, g * 1.3)
        switch phase {
        case .began:
            fingers[id] = p
            guard winT < 0 else { S.pop(); sparks.hearts(x, y, n: 1); return }
            if let i = items.indices.filter({ items[$0].state == 2 }).first(where: { hypot(x - items[$0].x, y - items[$0].y - g * 0.8) < near }) {
                if items[i].wet == 0 {
                    // 다 말랐다: 집게를 풀고 갠다
                    items[i].order = items.filter { $0.state >= 3 }.count; items[i].state = 3; items[i].t = 0; items[i].slot = -1
                    S.click(false); Cheer.good(items[i].order)
                } else {
                    items[i].shake = 0; items[i].wet = max(0.01, items[i].wet - 0.12); S.drop(PENTA[4], 0.5); Haptic.buzz(4)
                    for _ in 0..<4 { sparks.add(3, x + Double.random(in: -1...1) * g * 0.6, items[i].y + g * 1.4, vx: Double.random(in: -60...60), vy: -40, life: 0.7, c: Color(hex: 0x8ecbe8)) }
                }
            } else if let i = items.indices.filter({ items[$0].state == 0 }).min(by: { abs(x - items[$0].x) < abs(x - items[$1].x) }), hypot(x - items[i].x, y - items[i].y - g * 0.5) < near * 1.25 {
                items[i].state = 1; drags[id] = i; basketT = 0; S.squish(0.6); Haptic.buzz(5)
            } else if hypot(x - Double(sun.x), y - Double(sun.y)) < max(48, sunR * 1.8) {
                boost = 3; sunHit = 0; S.glass(PENTA[8], 0.6); Haptic.buzz(6); sparks.burst(Double(sun.x), Double(sun.y), n: 8, speed: 140, colors: [.mustard, .white])
            } else if hypot(x - palAt.x, y - (palAt.y - palK * 1.4)) < max(44, palK * 1.6) { pal.cheer(); S.boing(PENTA[5], 0.4); Haptic.buzz(4) }
            else { S.pop(); sparks.add(0, x, y, vy: -100, life: 0.6, size: 0.7) }
        case .moved: if fingers[id] != nil { fingers[id] = p }
        case .ended:
            fingers[id] = nil
            guard let i = drags.removeValue(forKey: id) else { return }
            let used = Set(items.filter { $0.state == 2 }.map { $0.slot })
            if items[i].y < lineTop + g * 3.4, let s = (0..<5).filter({ !used.contains($0) }).min(by: { abs(slotX($0) - items[i].x) < abs(slotX($1) - items[i].x) }) {
                items[i].state = 2; items[i].slot = s; items[i].shake = 0
                S.click(true); Haptic.buzz(8)
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) { S.click(false) }
                // 양말 짝이 바로 옆에 있으면 딩
                if items[i].kind == 4, items.indices.contains(where: { $0 != i && items[$0].kind == 4 && items[$0].state == 2 && abs(items[$0].slot - s) == 1 }) {
                    S.bell(PENTA[7] * 2, 0.6); sparks.hearts(slotX(s), lineY(slotX(s)) - g * 0.6); pal.cheer()
                }
            } else { items[i].state = 0; basketT = 0; S.thock() }
        }
    }
}

extension Play {
    static let laundry = Play(id: "laundry", name: "빨래 널기", hint: "젖은 빨래를 줄에 널고, 마르면 톡 눌러 개요.", make: { QeHost.make { LaundryPlay() } }) { g, t in
        let d = g.pen(50, 26, k: 15)
        for x in [-2.5, 2.5] { d.r(x - 0.13, -0.3, 0.26, 4.2, 0.1, .beech); d.r(x - 0.5, -0.2, 1.0, 0.2, 0.08, .beech) }
        d.l([(-2.5, 0), (-1.2, 0.2), (0, 0.26), (1.2, 0.2), (2.5, 0)], Color(hex: 0xb58a58), 0.09)
        let s = d.turned(-1.25, 0.2, sin(t * 2) * 0.12)                         // 셔츠
        s.p([(-0.5, 0), (-1.05, 0.35), (-0.85, 0.78), (-0.55, 0.6), (-0.55, 1.5), (0.55, 1.5), (0.55, 0.6), (0.85, 0.78), (1.05, 0.35), (0.5, 0)], .coral)
        s.p([(-0.24, 0), (0, 0.28), (0.24, 0)], Color(hex: 0xfbd9cf)); s.r(-0.55, 1.26, 1.1, 0.24, 0, .black.opacity(0.1))
        for x in [-0.36, 0.36] { s.r(x - 0.08, -0.26, 0.16, 0.42, 0.05, .maple) }
        let k = d.turned(0.42, 0.26, sin(t * 2 + 1) * 0.15)                     // 양말
        k.r(-0.3, 0, 0.6, 1.15, 0.1, .sky); k.e(0.2, 1.15, 0.55, 0.3, .sky); k.r(-0.3, 0.06, 0.6, 0.18, 0, .white.opacity(0.6)); k.r(-0.08, -0.24, 0.16, 0.42, 0.05, .maple)
        let w = d.turned(1.55, 0.18, sin(t * 2 + 2) * 0.1)                      // 수건
        w.r(-0.5, 0, 1.0, 1.4, 0.06, .mustard); w.r(-0.5, 0.95, 1.0, 0.14, 0, .white.opacity(0.6)); w.r(-0.08, -0.24, 0.16, 0.42, 0.05, .maple)
        let b = g.pen(50, 86, k: 12)                                             // 바구니
        b.p([(-1.5, -1.0), (1.5, -1.0), (1.2, 0), (-1.2, 0)], Color(hex: 0xd9b27c)); b.r(-1.62, -1.12, 3.24, 0.26, 0.12, Color(hex: 0xecd0a2)); b.r(-1.3, -0.5, 2.6, 0.1, 0.04, Color(hex: 0xb58a58))
    }
}
