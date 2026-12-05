import SwiftUI

/// 우체부 — 문 색이 저마다 다른 집 네 채와 같은 색 깃발의 우편함. 가방의 편지에는 색 모양이 찍혀 있다.
/// 편지를 문 색이 같은 집으로 끌어다 놓으면 우편함이 꿀꺽 삼키고 깃발이 서고, 문이 열려 식구가 나와 기쁘게 읽는다.
/// 가끔 나오는 소포는 문 앞에 내려놓고 문을 똑똑 두드려야 받는다. 다른 집에 가면 말랑 하고 돌아올 뿐.
final class PostPlay: ToyModel {
    private struct House { var c: Int; var who: K; var flag = 0.0, open = 0.0, outT = 0.0, shake = 9.0; var flagUp = false, parcel = false, reads = false }
    private struct Item { var c: Int; var parcel: Bool; var x = 0.0, y = 0.0; var held = false, placed = false }
    private struct Fly { var c: Int, house: Int; var x: Double, y: Double; var t = 0.0 }

    private var clock = Clock(), sparks = Sparks()
    private var W = 0.0, H = 0.0
    private var u: Double { min(W, H) }
    private var houses: [House] = [], slots: [Item?] = [nil, nil, nil], queue: [(Int, Bool)] = [], flies: [Fly] = []
    private var drags: [Int: Int] = [:], fingers: [Int: CGPoint] = [:]
    private var left = 0, round = 0, winT = -1.0
    private let tints: [Color] = [.coral, .sky, .mustard, .sage]

    private func hx(_ i: Int) -> Double { W * (Double(i) + 0.5) / 4 }
    private var hy: Double { H * 0.56 }
    private var hw: Double { min(W * 0.23, H * 0.3) }
    private func box(_ i: Int) -> CGPoint { CGPoint(x: hx(i) + hw * 0.34, y: hy + H * 0.05) }
    private func slot(_ j: Int) -> CGPoint { CGPoint(x: W * (0.2 + 0.3 * Double(j)), y: H * 0.87) }
    private var lw: Double { clamp(u * 0.2, 64, 90) }

    private func newRound() {
        let cs = [0, 1, 2, 3].shuffled(), who: [K] = [.chick, .frog, .bear, .penguin, .sheep, .duck, .squirrel, .owl].shuffled()
        houses = (0..<4).map { House(c: cs[$0], who: who[$0]) }
        queue = ([0, 1, 2, 3].shuffled() + (0..<min(2, round)).map { _ in Int.random(in: 0..<4) }).map { ($0, false) }
        if round == 0 || Double.random(in: 0...1) < 0.7 { queue.insert((Int.random(in: 0..<4), true), at: 2) }      // 소포
        left = queue.count; slots = [nil, nil, nil]; flies = []; winT = -1; round += 1
    }

    private func delivered(_ h: Int) {
        houses[h].outT = 3; houses[h].reads = true; left -= 1
        sparks.hearts(hx(h), hy - hw * 0.7)
        if left == 0 { winT = 0; Cheer.win(&sparks, W / 2, H * 0.4) } else { Cheer.good(h) }
    }

    func tick(_ date: Date, _ size: CGSize) {
        W = Double(size.width); H = Double(size.height)
        if houses.isEmpty { newRound() }
        let dt = clock.step(date); sparks.tick(dt)
        if winT >= 0 { winT += dt; if winT > 2.7 { newRound() } }
        for j in 0..<3 {
            if slots[j] == nil, !queue.isEmpty { let q = queue.removeFirst(); slots[j] = Item(c: q.0, parcel: q.1, x: Double(slot(j).x), y: H + lw); S.tick(j) }
            guard var it = slots[j] else { continue }
            var to = slot(j)
            if it.held, let f = drags.first(where: { $0.value == j }).flatMap({ fingers[$0.key] }) { to = CGPoint(x: f.x, y: f.y - lw * 0.55) }
            if !it.placed { it.placed = true; it.x = Double(to.x) }
            let e = min(1, dt * (it.held ? 24 : 10))
            it.x += (Double(to.x) - it.x) * e; it.y += (Double(to.y) - it.y) * e
            slots[j] = it
        }
        for i in flies.indices { flies[i].t += dt }
        for f in flies where f.t > 0.35 {       // 우편함이 꿀꺽
            S.thock(); S.click(true); Haptic.buzz(8)
            houses[f.house].flagUp = true; houses[f.house].shake = 0
            delivered(f.house)
        }
        flies.removeAll { $0.t > 0.35 }
        for i in houses.indices {
            houses[i].shake += dt
            let wasOut = houses[i].outT > 0
            houses[i].outT = max(0, houses[i].outT - dt)
            if wasOut, houses[i].outT == 0 { houses[i].flagUp = false; houses[i].reads = false; S.click(false) }
            houses[i].flag += ((houses[i].flagUp ? 1 : 0) - houses[i].flag) * min(1, dt * 10)
            houses[i].open += ((houses[i].outT > 0 ? 1 : 0) - houses[i].open) * min(1, dt * 8)
        }
    }

    // MARK: 그리기

    /// 색마다 정해진 모양: 동그라미, 네모, 세모, 별
    private func mark(_ d: Pen, _ c: Int, _ x: Double, _ y: Double, _ r: Double, _ col: Color) {
        switch c {
        case 0: d.e(x, y, r, r, col)
        case 1: d.r(x - r * 0.85, y - r * 0.85, r * 1.7, r * 1.7, r * 0.2, col)
        case 2: d.p([(x, y - r), (x + r, y + r * 0.8), (x - r, y + r * 0.8)], col)
        default: d.star(x, y, r * 1.15, col)
        }
    }

    private func drawItem(_ ctx: GraphicsContext, _ c: Int, _ parcel: Bool, _ x: Double, _ y: Double, _ s: Double, _ ang: Double = 0) {
        let d = ctx.pen(x, y, k: s).turned(0, 0, ang)
        if parcel {
            d.r(-0.36, -0.36, 0.72, 0.72, 0.06, .beech); d.r(-0.07, -0.36, 0.14, 0.72, 0, tints[c]); d.r(-0.36, -0.07, 0.72, 0.14, 0, tints[c])
            d.e(0, 0, 0.2, 0.2, .cream); mark(d, c, 0, 0, 0.12, tints[c])
        } else {
            d.r(-0.5, -0.33, 1, 0.66, 0.06, .white); d.l([(-0.5, -0.3), (0, 0.05), (0.5, -0.3)], Color(hex: 0xd9d3c4), 0.03)
            mark(d, c, 0, 0.02, 0.19, tints[c])
        }
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        Backdrops.outdoor(ctx, W, H, hz: 0.5)
        ctx.fill(Path(CGRect(x: -BLEED, y: hy + H * 0.19, width: W + BLEED * 2, height: H * 0.07)), with: .color(Color(hex: 0xe6d9b8)))    // 길
        let walls: [Color] = [.cream, Color(hex: 0xf6e0d0), Color(hex: 0xe3eef2), Color(hex: 0xf3ecc8)]
        for (i, h) in houses.enumerated() {
            let x = hx(i) + sin(h.shake * 24) * exp(-h.shake * 6) * 5, t = tints[h.c]
            ctx.volume(CGRect(x: x - hw * 0.65, y: hy - hw * 1.45, width: hw * 1.3, height: hw * 1.45)) { l in
                let d = l.pen(x, hy, k: hw)
                d.r(-0.5, -0.9, 1, 0.9, 0.04, walls[i]); d.p([(-0.64, -0.86), (0, -1.42), (0.64, -0.86)], Color(hex: 0xb5653f)); d.e(0, -1.08, 0.1, 0.1, .cream)
                d.r(-0.2, -0.58, 0.4, 0.58, 0.03, Color(hex: 0x3a3048))
            }
            // 문 안에서 나오는 식구
            let o = h.open
            if o > 0.3 {
                let hop = h.reads ? abs(sin(clock.T * 7)) * hw * 0.06 : 0
                ctx.thing(h.who, x, hy - hw * 0.02 + (o - 0.3) * hw * 0.3 - hop, k: hw * 0.2, t: clock.T, shadow: false)
                if h.reads { drawItem(ctx, h.c, false, x + hw * 0.2, hy - hw * 0.12 + (o - 0.3) * hw * 0.3 - hop, hw * 0.3, -0.2) }
            }
            let d = ctx.pen(x, hy, k: hw)
            d.r(-0.2, -0.58, 0.4 * (1 - o * 0.82), 0.58, 0.03, t)
            if o < 0.5 { mark(d, h.c, 0, -0.34, 0.09, .white); d.e(0.13, -0.26, 0.025, 0.025, .cream) }
            if h.parcel { drawItem(ctx, h.c, true, x - hw * 0.34, hy + hw * 0.02, hw * 0.5) }
            // 우편함과 깃발
            let b = box(i), m = ctx.pen(Double(b.x) + (x - hx(i)), Double(b.y), k: hw * 0.22)
            m.r(-0.12, 0.3, 0.24, H * 0.12 / (hw * 0.22), 0.08, .walnut)
            m.r(-0.9, -0.5, 1.8, 1.0, 0.3, Color(hex: 0x6f8fb8)); m.r(-0.6, -0.12, 1.2, 0.18, 0.09, .ink)
            let f = m.turned(0.75, 0.3, -h.flag * .pi / 2 - 0.1)
            f.l([(0, 0), (0.85, 0)], .ink, 0.1); f.r(0.5, -0.42, 0.45, 0.4, 0.05, t)
        }
        // 가방과 편지
        Backdrops.tray(ctx, CGRect(x: Double(slot(0).x) - lw * 0.8, y: Double(slot(0).y) - lw * 0.55, width: Double(slot(2).x - slot(0).x) + lw * 1.6, height: lw * 1.1))
        for f in flies {
            let b = box(f.house), e = min(1, f.t / 0.35)
            drawItem(ctx, f.c, false, f.x + (Double(b.x) - f.x) * e, f.y + (Double(b.y) - f.y) * e, lw * (1 - e * 0.7), e * 2)
        }
        for held in [false, true] {
            for (j, s) in slots.enumerated() {
                guard let it = s, it.held == held else { continue }
                let k = lw * (held ? 1.15 : 1), ang = held ? sin(clock.T * 6) * 0.06 : sin(clock.T * 1.5 + Double(j)) * 0.03
                ctx.volume(CGRect(x: it.x - k / 2, y: it.y - k / 2, width: k, height: k)) { l in drawItem(l, it.c, it.parcel, it.x, it.y, k, ang) }
            }
        }
        sparks.draw(ctx)
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        let x = Double(p.x), y = Double(p.y)
        switch phase {
        case .began:
            fingers[id] = p
            if let j = (0..<3).first(where: { slots[$0] != nil && slots[$0]?.held == false && hypot(x - Double(slot($0).x), y - Double(slot($0).y)) < lw * 0.75 }) {
                slots[j]?.held = true; drags[id] = j; S.pop(); Haptic.buzz(5)
            } else if y < hy + H * 0.2, y > hy - hw * 1.5 {
                // 문 두드리기: 소포가 있으면 받고, 없어도 빼꼼 내다본다
                let h = clamp(Int(x / (W / 4)), 0, 3)
                S.knock(.wood, 0.7); Haptic.buzz(7); houses[h].shake = 0
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.16) { S.knock(.wood, 0.5) }
                if houses[h].parcel { houses[h].parcel = false; delivered(h) } else if houses[h].outT == 0 { houses[h].outT = 1.1 }
            } else { S.pop(); sparks.add(0, x, y, vy: -100, life: 0.6, size: 0.7) }
        case .moved: if fingers[id] != nil { fingers[id] = p }
        case .ended:
            fingers[id] = nil
            guard let j = drags.removeValue(forKey: id), let it = slots[j] else { return }
            slots[j]?.held = false
            guard it.y < hy + H * 0.2 else { S.thock(); return }
            let h = clamp(Int(it.x / (W / 4)), 0, 3)
            guard houses[h].c == it.c, !(it.parcel && houses[h].parcel) else { Cheer.nope(); houses[h].shake = 0; return }
            slots[j] = nil
            if it.parcel { houses[h].parcel = true; S.knock(.cork, 0.8); Haptic.buzz(8); sparks.add(0, hx(h) - hw * 0.34, hy - hw * 0.3, vy: -90, life: 0.7) }
            else { flies.append(Fly(c: it.c, house: h, x: it.x, y: it.y)) }
        }
    }
}

extension Play {
    static let post = Play(id: "post", name: "우체부", hint: "편지를 문 색이 같은 집에 배달해요.", make: { PostPlay() }) { g, t in
        let d = g.pen(36, 86, k: 44)
        d.r(-0.5, -0.9, 1, 0.9, 0.04, .cream); d.p([(-0.64, -0.86), (0, -1.42), (0.64, -0.86)], Color(hex: 0xb5653f)); d.r(-0.2, -0.58, 0.4, 0.58, 0.03, .coral)
        let m = g.pen(80, 62, k: 11)
        m.r(-0.12, 0.3, 0.24, 2, 0.08, .walnut); m.r(-0.9, -0.5, 1.8, 1.0, 0.3, Color(hex: 0x6f8fb8))
        let f = m.turned(0.75, 0.3, -(0.5 + sin(t * 2) * 0.5) * .pi / 2)
        f.l([(0, 0), (0.85, 0)], .ink, 0.1); f.r(0.5, -0.42, 0.45, 0.4, 0.05, .coral)
        let l = g.pen(74, 34 + sin(t * 2) * 4, k: 26)
        l.r(-0.5, -0.33, 1, 0.66, 0.06, .white); l.e(0, 0.02, 0.17, 0.17, .coral)
    }
}
