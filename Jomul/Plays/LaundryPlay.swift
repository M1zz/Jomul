import SwiftUI

/// 빨래 널기 — 바구니의 젖은 빨래를 끌어다 줄에 놓으면 집게 두 개가 딸깍 물고, 물이 똑똑 떨어지다 바람에 흔들린다.
/// 해가 지나가며 마르면 팔랑팔랑: 톡 누르면 집게가 풀리고 저절로 개어져 쌓인다. 양말은 짝 옆에 널면 딩.
/// 해를 누르면 잠깐 더 빨리 마른다. 다 개면 잔치.
final class LaundryPlay: ToyModel {
    /// kind: 0 셔츠, 1 바지, 2 원피스, 3 수건, 4 양말. state: 0 바구니, 1 손에, 2 줄에, 3 개어지는 중, 4 갠 것
    private struct Item { var kind: Int; var c: Color; var state = 0, slot = -1, order = 0; var x = 0.0, y = 0.0, wet = 1.0, t = 0.0, shake = 9.0 }

    private var clock = Clock(), sparks = Sparks()
    private var W = 0.0, H = 0.0
    private var u: Double { min(W, H) }
    private var items: [Item] = [], drags: [Int: Int] = [:], fingers: [Int: CGPoint] = [:]
    private var boost = 0.0, sunSpin = 0.0, winT = -1.0, round = 0, placed = false

    private var g: Double { min(W * 0.08, H * 0.09) }
    private func slotX(_ j: Int) -> Double { W * (0.16 + 0.68 * Double(j) / 4) }
    private func lineY(_ x: Double) -> Double { let f = (x - W * 0.06) / (W * 0.88) * 2 - 1; return H * 0.3 + H * 0.025 * (1 - f * f) }
    private var basket: CGPoint { CGPoint(x: W * 0.3, y: H * 0.86) }
    private var pile: CGPoint { CGPoint(x: W * 0.75, y: H * 0.9) }
    private var sun: CGPoint { let a = (clock.T * 0.06).truncatingRemainder(dividingBy: 1); return CGPoint(x: W * (0.1 + 0.8 * a), y: H * 0.2 - sin(a * .pi) * H * 0.04) }
    private func rest(_ i: Int) -> CGPoint { CGPoint(x: Double(basket.x) + (Double(i) - 2) * 0.75 * g, y: Double(basket.y) - 1.3 * g) }

    private func newRound() {
        let cs: [Color] = [.coral, .mustard, .sky, .sage, .plum, Color(hex: 0xf29cb8)].shuffled()
        let kinds = [0, 1, 2, 3].shuffled().prefix(3)
        items = (kinds.enumerated().map { Item(kind: $0.element, c: cs[$0.offset]) } + [Item(kind: 4, c: cs[3]), Item(kind: 4, c: cs[3])]).shuffled()
        winT = -1; placed = false; round += 1
    }

    func tick(_ date: Date, _ size: CGSize) {
        W = Double(size.width); H = Double(size.height)
        if items.isEmpty { newRound() }
        let dt = clock.step(date); sparks.tick(dt)
        boost = max(0, boost - dt); sunSpin += dt * (boost > 0 ? 6 : 0.4)
        if winT >= 0 { winT += dt; if winT > 2.6 { newRound() } }
        for i in items.indices {
            items[i].t += dt; items[i].shake += dt
            var to = rest(i)
            switch items[i].state {
            case 1: if let f = drags.first(where: { $0.value == i }).flatMap({ fingers[$0.key] }) { to = CGPoint(x: f.x, y: f.y - g * 2.2) }
            case 2:
                let x = slotX(items[i].slot); to = CGPoint(x: x, y: lineY(x))
                let was = items[i].wet
                items[i].wet = max(0, was - dt / 7 * (boost > 0 ? 4 : 1))
                if was > 0.25, Double.random(in: 0...1) < dt * 2.5 * was { sparks.add(3, x + Double.random(in: -0.5...0.5) * g, lineY(x) + g * 1.5, vy: 30, life: 0.7, c: .sky, size: 0.8) }
                if was > 0, items[i].wet == 0 { S.glass(PENTA[6 + i % 3], 0.4); sparks.add(0, x, lineY(x) + g * 0.8, vy: -80, life: 0.8, c: .white) }
            case 3, 4:
                to = CGPoint(x: Double(pile.x), y: Double(pile.y) - Double(items[i].order) * 0.4 * g)
                if items[i].state == 3, items[i].t > 0.55 {
                    items[i].state = 4; S.thock()
                    if items.allSatisfy({ $0.state == 4 }) { winT = 0; Cheer.win(&sparks, W / 2, H * 0.5) }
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
    private func garment(_ ctx: GraphicsContext, _ it: Item, _ x: Double, _ y: Double, ang: Double, sy: Double = 1) {
        var c = ctx
        c.translateBy(x: x, y: y); c.rotate(by: .radians(ang)); c.scaleBy(x: 1, y: sy)
        let d = Pen(g: c, k: g)
        for (col, light) in [(it.c, Color.white.opacity(0.5)), (Color.ink.opacity(0.22 * it.wet), Color.clear)] {
            switch it.kind {
            case 0:
                d.p([(-0.5, 0), (-1.05, 0.35), (-0.85, 0.75), (-0.55, 0.6), (-0.55, 1.5), (0.55, 1.5), (0.55, 0.6), (0.85, 0.75), (1.05, 0.35), (0.5, 0)], col)
                d.e(0, 0.02, 0.22, 0.14, light)
            case 1:
                d.p([(-0.6, 0), (0.6, 0), (0.7, 1.6), (0.12, 1.6), (0, 0.6), (-0.12, 1.6), (-0.7, 1.6)], col); d.r(-0.6, 0, 1.2, 0.16, 0, light)
            case 2:
                d.p([(-0.4, 0), (0.4, 0), (0.45, 0.5), (0.9, 1.6), (-0.9, 1.6), (-0.45, 0.5)], col); d.r(-0.45, 0.46, 0.9, 0.12, 0.05, light)
            case 3:
                d.r(-0.65, 0, 1.3, 1.6, 0.06, col); d.r(-0.65, 1.1, 1.3, 0.14, 0, light); d.r(-0.65, 1.32, 1.3, 0.08, 0, light)
            default:
                d.r(-0.3, 0, 0.6, 1.15, 0.1, col); d.e(0.2, 1.15, 0.55, 0.3, col); d.r(-0.3, 0.05, 0.6, 0.2, 0, light); d.e(0.52, 1.17, 0.16, 0.2, light)
            }
        }
    }

    private func folded(_ ctx: GraphicsContext, _ it: Item, _ x: Double, _ y: Double) {
        let d = ctx.pen(x, y, k: g)
        d.r(-0.8, -0.38, 1.6, 0.4, 0.14, it.c); d.r(-0.8, -0.2, 1.6, 0.07, 0, .white.opacity(0.45))
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        Backdrops.outdoor(ctx, W, H, hz: 0.6)
        // 해(누르면 빙글, 더 빨리 마른다)
        let sp = sun, sr = u * 0.045 * (boost > 0 ? 1.2 : 1), sd = ctx.pen(Double(sp.x), Double(sp.y), k: sr)
        for j in 0..<8 { let a = Double(j) / 8 * TAU + sunSpin; sd.l([(cos(a) * 1.25, sin(a) * 1.25), (cos(a) * 1.7, sin(a) * 1.7)], .mustard, 0.22) }
        sd.e(0, 0, 1, 1, .mustard); sd.eyes(0, -0.1, 0.35, 0.12); sd.smile(0, 0.2, 0.25)
        // 장대와 줄
        for x in [W * 0.06, W * 0.94] { ctx.fill(Path(roundedRect: CGRect(x: x - 5, y: H * 0.3 - 10, width: 10, height: H * 0.38), cornerRadius: 5), with: .color(.beech)) }
        var line = Path()
        line.move(to: CGPoint(x: W * 0.06, y: H * 0.3)); line.addQuadCurve(to: CGPoint(x: W * 0.94, y: H * 0.3), control: CGPoint(x: W / 2, y: H * 0.35))
        ctx.stroke(line, with: .color(.walnut), lineWidth: 3)
        // 갠 빨래 자리(돗자리)와 쌓인 것
        ctx.fill(ellipsePath(Double(pile.x), Double(pile.y) + g * 0.1, g * 1.5, g * 0.4), with: .color(.cream))
        for it in items.filter({ $0.state == 4 }).sorted(by: { $0.order < $1.order }) { ctx.volume(CGRect(x: it.x - g, y: it.y - g, width: g * 2, height: g)) { l in folded(l, it, it.x, it.y) } }
        // 줄에 걸린 빨래
        for (i, it) in items.enumerated() where it.state == 2 {
            let dry = it.wet == 0, sh = sin(it.shake * 20) * exp(-it.shake * 5) * 0.3
            let ang = sin(clock.T * 1.4 + Double(i)) * 0.07 + (dry ? sin(clock.T * 9 + Double(i)) * 0.05 : 0) + sh
            ctx.volume(CGRect(x: it.x - g, y: it.y, width: g * 2, height: g * 2)) { l in garment(l, it, it.x, it.y, ang: ang) }
            let w = it.kind == 4 ? 0.0 : 0.38
            for s in (w == 0 ? [0.0] : [-1.0, 1.0]) { ctx.fill(Path(roundedRect: CGRect(x: it.x + s * w * g - g * 0.09, y: it.y - g * 0.3, width: g * 0.18, height: g * 0.5), cornerRadius: 2), with: .color(.maple)) }
        }
        // 바구니: 뒤, 빨래, 앞
        let b = ctx.pen(Double(basket.x), Double(basket.y), k: g)
        b.e(0, -0.6, 2.2, 0.35, Color(hex: 0xa5825a))
        for (i, it) in items.enumerated() where it.state == 0 { garment(ctx, it, it.x, it.y, ang: (Double(i) - 2) * 0.12 + sin(clock.T * 1.2 + Double(i)) * 0.02) }
        ctx.volume(CGRect(x: Double(basket.x) - g * 2.2, y: Double(basket.y) - g * 0.6, width: g * 4.4, height: g * 1.5)) { l in
            let q = l.pen(Double(basket.x), Double(basket.y), k: g)
            q.p([(-2.2, -0.6), (2.2, -0.6), (1.8, 0.85), (-1.8, 0.85)], Color(hex: 0xc9a777))
            for j in 0..<3 { q.r(-2.05 + Double(j) * 0.08, -0.35 + Double(j) * 0.36, 4.1 - Double(j) * 0.16, 0.08, 0.04, Color(hex: 0xa5825a)) }
            q.r(-2.3, -0.7, 4.6, 0.22, 0.11, Color(hex: 0xe6cba3))
        }
        // 개어지는 중, 손에 든 것
        for it in items where it.state == 3 {
            if it.t < 0.3 { garment(ctx, it, it.x, it.y, ang: it.t * 3, sy: 1 - it.t * 2.4) } else { folded(ctx, it, it.x, it.y) }
        }
        for it in items where it.state == 1 { ctx.volume(CGRect(x: it.x - g, y: it.y, width: g * 2, height: g * 2)) { l in garment(l, it, it.x, it.y, ang: sin(clock.T * 6) * 0.08) } }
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
                    for _ in 0..<4 { sparks.add(3, x + Double.random(in: -1...1) * g * 0.6, items[i].y + g * 1.4, vx: Double.random(in: -60...60), vy: -40, life: 0.7, c: .sky) }
                }
            } else if let i = items.indices.filter({ items[$0].state == 0 }).min(by: { abs(x - items[$0].x) < abs(x - items[$1].x) }), hypot(x - items[i].x, y - items[i].y - g * 0.5) < near * 1.2 {
                items[i].state = 1; drags[id] = i; S.squish(0.6); Haptic.buzz(5)
            } else if hypot(x - Double(sun.x), y - Double(sun.y)) < max(44, u * 0.09) {
                boost = 3; S.glass(PENTA[8], 0.6); Haptic.buzz(6); sparks.burst(Double(sun.x), Double(sun.y), n: 8, speed: 140, colors: [.mustard, .white])
            } else { S.pop(); sparks.add(0, x, y, vy: -100, life: 0.6, size: 0.7) }
        case .moved: if fingers[id] != nil { fingers[id] = p }
        case .ended:
            fingers[id] = nil
            guard let i = drags.removeValue(forKey: id) else { return }
            let used = Set(items.filter { $0.state == 2 }.map { $0.slot })
            if items[i].y < H * 0.52, let s = (0..<5).filter({ !used.contains($0) }).min(by: { abs(slotX($0) - items[i].x) < abs(slotX($1) - items[i].x) }) {
                items[i].state = 2; items[i].slot = s; items[i].shake = 0.12
                S.click(true); Haptic.buzz(8)
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) { S.click(false) }
                // 양말 짝이 바로 옆에 있으면 딩
                if items[i].kind == 4, items.indices.contains(where: { $0 != i && items[$0].kind == 4 && items[$0].state == 2 && abs(items[$0].slot - s) == 1 }) {
                    S.bell(PENTA[7] * 2, 0.6); sparks.hearts(slotX(s), lineY(slotX(s)) - g * 0.6)
                }
            } else { items[i].state = 0; S.thock() }
        }
    }
}

extension Play {
    static let laundry = Play(id: "laundry", name: "빨래 널기", hint: "젖은 빨래를 줄에 널고, 마르면 톡 눌러 개요.", make: { LaundryPlay() }) { g, t in
        let d = g.pen(50, 30, k: 16)
        d.r(-2.4, -0.2, 0.22, 3.6, 0.1, .beech); d.r(2.18, -0.2, 0.22, 3.6, 0.1, .beech)
        d.l([(-2.3, 0), (0, 0.25), (2.3, 0)], .walnut, 0.07)
        let s = d.turned(-0.9, 0.12, sin(t * 2) * 0.12)
        s.p([(-0.5, 0), (-1.05, 0.35), (-0.85, 0.75), (-0.55, 0.6), (-0.55, 1.5), (0.55, 1.5), (0.55, 0.6), (0.85, 0.75), (1.05, 0.35), (0.5, 0)], .coral)
        let k = d.turned(1.0, 0.12, sin(t * 2 + 1) * 0.15)
        k.r(-0.3, 0, 0.6, 1.15, 0.1, .sky); k.e(0.2, 1.15, 0.55, 0.3, .sky)
    }
}
