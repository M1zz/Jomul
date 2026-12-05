import SwiftUI

/// 우체부 — 문 색이 저마다 다른 집 네 채와 같은 색 깃발의 우편함. 우체부 곰의 편지에는 색 모양이 찍혀 있다.
/// 편지를 문 색이 같은 집으로 끌어다 놓으면 우편함이 꿀꺽 삼키고 깃발이 서고, 문이 열려 식구가 나와 기쁘게 읽는다.
/// 가끔 나오는 소포는 문 앞에 내려놓고 문을 똑똑 두드려야 받는다. 다른 집에 가면 말랑 하고 돌아올 뿐.
final class PostPlay: ToyModel {
    private struct House { var c: Int; var who: K; var flag = QbSpring(), open = 0.0, outT = 0.0, shake = 9.0; var flagUp = false, parcel = false, reads = false }
    private struct Item { var c: Int; var parcel: Bool; var x = 0.0, y = 0.0; var held = false, placed = false; var t = 0.0 }
    private struct Fly { var c: Int, house: Int; var x: Double, y: Double; var t = 0.0 }

    private var clock = Clock(), sparks = Sparks(), pal = QeFriend(.bear, hat: 4, tint: .sky)
    private var W = 0.0, H = 0.0
    private var u: Double { Qe.unit(W, H) }
    private var houses: [House] = [], slots: [Item?] = [nil, nil, nil], queue: [(Int, Bool)] = [], flies: [Fly] = []
    private var drags: [Int: Int] = [:], fingers: [Int: CGPoint] = [:]
    private var left = 0, round = 0, winT = -1.0, confT = 0.0
    private let tints: [UInt32] = [Qb.coral, Qb.sky, Qb.mustard, Qb.sage]
    private let walls: [UInt32] = [0xfbf0dc, 0xf8e0d2, 0xe3eef2, 0xf4ecc6]
    private let roofs: [UInt32] = [0xb5653f, 0x8a6a8f, 0xc9705a, 0x6f8fb8]

    private var wide: Bool { Qg.wide(W, H) }
    private var pad: Bool { Qe.pad(W, H) }
    private var hw: Double { wide ? min(W * 0.2, H * 0.3, 210) : min(W * 0.36, H * 0.17, 210) }       // 집 벽 너비
    /// 집 문턱 자리: 세로 화면은 두 줄(뒷줄은 먼 언덕 위), 가로 화면은 한 줄
    private func hp(_ i: Int) -> (x: Double, y: Double) {
        if wide { return (W / 2 + (Double(i) - 1.5) * min(W / 4, hw * 1.7), H * (pad ? 0.52 : 0.57)) }
        return (W / 2 + (i % 2 == 0 ? -1 : 1) * min(W * 0.25, hw * 1.0), H * (i < 2 ? (pad ? 0.36 : 0.37) : (pad ? 0.63 : 0.7)))
    }
    private func box(_ i: Int) -> (x: Double, y: Double) { (hp(i).x + hw * 0.54, hp(i).y - hw * 0.04) }
    private var lw: Double { clamp(u * 0.2, 64, 96) }
    private var trayY: Double { H * (pad ? 0.86 : (wide ? 0.845 : 0.895)) }
    private var palK: Double { clamp(lw * 0.42, 28, 46) }
    private func slot(_ j: Int) -> CGPoint { CGPoint(x: W / 2 + palK * 1.1 + (Double(j) - 1) * lw * 1.16, y: trayY) }
    private var palAt: (x: Double, y: Double) { (Double(slot(0).x) - lw * 0.75 - palK * 1.3, trayY + lw * 0.5) }
    private func nearest(_ x: Double, _ y: Double) -> Int? {
        let far: (Int) -> Double = { hypot(x - self.hp($0).x, y - (self.hp($0).y - self.hw * 0.45)) }
        guard let i = (0..<4).min(by: { far($0) < far($1) }), far(i) < hw * 1.05 else { return nil }
        return i
    }

    private func newRound() {
        let cs = [0, 1, 2, 3].shuffled(), who: [K] = [.chick, .frog, .bear, .penguin, .sheep, .duck, .squirrel, .owl].shuffled()
        houses = (0..<4).map { House(c: cs[$0], who: who[$0]) }
        queue = ([0, 1, 2, 3].shuffled() + (0..<min(2, round)).map { _ in Int.random(in: 0..<4) }).map { ($0, false) }
        if round == 0 || Double.random(in: 0...1) < 0.7 { queue.insert((Int.random(in: 0..<4), true), at: 2) }      // 소포
        left = queue.count; slots = [nil, nil, nil]; flies = []; winT = -1; round += 1
    }

    private func delivered(_ h: Int) {
        houses[h].outT = 3; houses[h].reads = true; left -= 1; pal.cheer()
        sparks.hearts(hp(h).x, hp(h).y - hw * 0.8)
        if left == 0 { winT = 0; Cheer.win(&sparks, W / 2, H * 0.4) } else { Cheer.good(h) }
    }

    func tick(_ date: Date, _ size: CGSize) {
        W = Double(size.width); H = Double(size.height)
        let dt = clock.step(date)
        if houses.isEmpty {
            newRound()
            if Qe.demo == 1 {                                   // (확인용) 한 집은 읽는 중, 한 집 문 앞엔 소포, 편지 하나는 손에
                houses[0].outT = 99; houses[0].reads = true; houses[0].flagUp = true; houses[3].parcel = true
                slots = [Item(c: houses[1].c, parcel: false), Item(c: houses[2].c, parcel: false, held: true), Item(c: houses[3].c, parcel: true)]
                drags[-9] = 1; fingers[-9] = CGPoint(x: hp(2).x - hw * 0.3, y: hp(2).y + hw * 0.5); queue = []
            }
            if Qe.demo == 2 { for i in 0..<4 { houses[i].outT = 99; houses[i].reads = true; houses[i].flagUp = true }; queue = []; winT = 0.1; pal.cheer() }   // (확인용) 다 배달했다
        }
        sparks.tick(dt); pal.tick(dt)
        if let f = fingers.values.first { pal.watch(f.x, f.y, from: palAt.x, palAt.y, k: palK) }
        if winT >= 0 {
            winT += dt; confT += dt
            if confT > 0.12, winT < 2 { confT = 0; sparks.add(4, Double.random(in: 0...W), -10, vx: Double.random(in: -40...40), vy: 60, life: 2.4, c: [.coral, .mustard, .sky, .sage][Int.random(in: 0...3)]) }
            if winT > 2.7, Qe.demo != 2 { newRound() }
        }
        for j in 0..<3 {
            if slots[j] == nil, !queue.isEmpty { let q = queue.removeFirst(); slots[j] = Item(c: q.0, parcel: q.1, x: Double(slot(j).x), y: H + lw); S.tick(j) }
            guard var it = slots[j] else { continue }
            var to = slot(j)
            if it.held, let f = drags.first(where: { $0.value == j }).flatMap({ fingers[$0.key] }) { to = CGPoint(x: f.x, y: f.y - lw * 0.62) }
            if !it.placed { it.placed = true; it.x = Double(to.x) }
            let e = min(1, dt * (it.held ? 24 : 10))
            it.x += (Double(to.x) - it.x) * e; it.y += (Double(to.y) - it.y) * e; it.t += dt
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
            houses[i].flag.step(houses[i].flagUp ? 1 : 0, dt, k: 150, c: 9)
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

    /// 편지 봉투나 소포. (x, y)가 가운데, s가 너비
    private func drawItem(_ ctx: GraphicsContext, _ c: Int, _ parcel: Bool, _ x: Double, _ y: Double, _ s: Double, _ ang: Double = 0) {
        let d = ctx.pen(x, y, k: s).turned(0, 0, ang), t = Color(hex: tints[c])
        if parcel {
            Qe.solid(d.g, Path(roundedRect: CGRect(x: -0.38 * s, y: -0.38 * s, width: 0.76 * s, height: 0.76 * s), cornerRadius: 0.07 * s), Color(hex: 0xe0bd8c), under: s * 0.06)
            d.r(-0.38, -0.38, 0.76, 0.1, 0.05, .white.opacity(0.25)); d.r(-0.07, -0.38, 0.14, 0.76, 0, t); d.r(-0.38, -0.07, 0.76, 0.14, 0, t)
            for sg in [-1.0, 1.0] { d.e(sg * 0.1, -0.44, 0.11, 0.07, t, sg * 0.5) }
            d.e(0, 0, 0.21, 0.21, Color(hex: 0xfdfdfb)); mark(d, c, 0, 0, 0.12, t)
        } else {
            Qe.solid(d.g, Path(roundedRect: CGRect(x: -0.5 * s, y: -0.34 * s, width: s, height: 0.68 * s), cornerRadius: 0.07 * s), Color(hex: 0xfdfdfb), under: s * 0.05, shade: 0.14)
            d.p([(-0.5, -0.3), (0, 0.1), (0.5, -0.3), (0.46, -0.34), (-0.46, -0.34)], Color(hex: 0xf1ebdf))
            d.l([(-0.47, -0.3), (0, 0.1), (0.47, -0.3)], Color(hex: 0xd9d0bf), 0.025)
            d.e(0, 0.08, 0.2, 0.2, Color(hex: 0xfdfdfb)); mark(d, c, 0, 0.08, 0.15, t)
        }
    }

    private func drawLand(_ ctx: GraphicsContext) {
        let T = clock.T, s = u, back = hp(0).y, front = hp(3).y
        Qg.skyHills(ctx, W, H, hz: back - hw * 0.5, t: T)
        Qe.sun(ctx, W * 0.5, H * (wide ? 0.17 : 0.15), clamp(s * 0.055, 20, 38), t: T)
        if !wide {                                              // 뒷줄이 선 먼 언덕
            Qe.hill(ctx, W, H, y: back - hw * 0.06, amp: s * 0.012, len: s * 0.5, phase: 2, Color(hex: 0xb4e3b0), Color(hex: 0x9fdaa6))
            ctx.fill(Path(roundedRect: CGRect(x: -BLEED, y: back + hw * 0.16, width: W + BLEED * 2, height: hw * 0.14), cornerRadius: 0), with: .color(Color(hex: 0xf1e6c8, opacity: 0.8)))
            Qe.tree(ctx, W / 2, back + hw * 0.1, hw * 0.3, t: T); Qe.bush(ctx, W * 0.03, back + hw * 0.12, hw * 0.16); Qe.bush(ctx, W * 0.97, back + hw * 0.12, hw * 0.16)
        }
        Qe.hill(ctx, W, H, y: front - hw * (wide ? 0.06 : 0.42), amp: s * 0.012, len: s * 0.6, phase: 0.6, Color(hex: 0xa6dfae), Color(hex: 0x86cf98))
        let ry = front + hw * 0.2, rh = clamp(hw * 0.2, 22, 40)                                         // 길
        ctx.fill(Path(CGRect(x: -BLEED, y: ry, width: W + BLEED * 2, height: rh)), with: .color(Color(hex: 0xf1e6c8)))
        ctx.fill(Path(CGRect(x: -BLEED, y: ry + rh - 4, width: W + BLEED * 2, height: 4)), with: .color(.black.opacity(0.05)))
        var x = -BLEED; while x < W + BLEED { ctx.fill(ellipsePath(x, ry + rh * (0.3 + Qg.rnd(Int(x), 0.37) * 0.4), 4, 2.5), with: .color(Color(hex: 0xd9c9a2))); x += 37 }
        for i in 0..<(pad ? 14 : 8) {
            let fx = Qg.rnd(i, 0.618) * W, fy = ry + rh + s * 0.03 + Qg.rnd(i, 0.371) * (H - ry - rh)
            if i % 2 == 0 { Qe.tuft(ctx, fx, fy, clamp(s * 0.035, 12, 20), c: Color(hex: 0x6fc98a), t: T) } else { Qe.flower(ctx, fx, fy, clamp(s * 0.03, 11, 17), c: [.white, Color(hex: 0xf7a1b6), Color(hex: 0xfbe07a)][i % 3], t: T) }
        }
        if wide { Qe.tree(ctx, W * 0.02, front + hw * 0.1, hw * 0.34, t: T); Qe.tree(ctx, W * 0.985, front + hw * 0.12, hw * 0.3, t: T, leaf: 0x7ccf9f) }
        if pad { Qe.fence(ctx, -BLEED, W + BLEED, front - hw * (wide ? 0.0 : 0.36), 44) }
    }

    private func drawHouse(_ ctx: GraphicsContext, _ i: Int, _ h: House) {
        let T = clock.T, p = hp(i), x = p.x + Qg.wob(h.shake, 5, speed: 24, fade: 6), hy = p.y, t = Color(hex: tints[h.c])
        Qe.shadow(ctx, x, hy + 3, hw * 0.62, o: 0.08)
        var hg = ctx; hg.translateBy(x: x, y: hy); hg.scaleBy(x: 1 + Qg.wob(h.shake, 0.03, speed: 20, fade: 6), y: 1 - Qg.wob(h.shake, 0.03, speed: 20, fade: 6)); hg.translateBy(x: -x, y: -hy)
        Qg.cottage(hg, x, hy, hw, wall: walls[i], roof: roofs[i], t: T + Double(i))
        let d = hg.pen(x, hy, k: hw), o = h.open
        // 창과 꽃 상자
        let wx = -0.33
        d.r(wx - 0.12, -0.62, 0.24, 0.26, 0.04, Color(hex: 0xfdfdfb)); d.r(wx - 0.09, -0.59, 0.18, 0.2, 0.03, Color(hex: 0xbfe3f2)); d.r(wx - 0.14, -0.38, 0.28, 0.07, 0.03, Color(hex: 0xb58a58))
        for j in [-1.0, 0.0, 1.0] { d.e(wx + j * 0.08, -0.41, 0.04, 0.04, j == 0 ? Color(hex: 0xfbe07a) : Color(hex: 0xf7a1b6)) }
        // 문 안과 나오는 식구
        d.r(-0.07, -0.58, 0.4, 0.58, 0.05, Color(hex: 0x4a3f5c))
        if o > 0.3 {
            let hop = h.reads ? abs(sin(T * 7 + Double(i))) * hw * 0.06 : 0
            var c = hg; c.clip(to: Path(CGRect(x: x - hw * 0.4, y: hy - hw, width: hw * 1.2, height: hw + (o - 0.3) * hw * 0.14)))
            c.thing(h.who, x + hw * 0.13, hy - hw * 0.02 + (o - 0.3) * hw * 0.1 - hop, k: hw * 0.2, t: T, a: h.reads ? (T * 1.2).truncatingRemainder(dividingBy: 1) : 0, shadow: false)
            if h.reads { drawItem(hg, h.c, false, x + hw * 0.3, hy - hw * 0.16 - hop, hw * 0.3, -0.2) }
        }
        // 문(열리면 옆으로 접힌다)
        let dw = 0.4 * (1 - o * 0.8)
        Qe.solid(d.g, Path(roundedRect: CGRect(x: -0.07 * hw, y: -0.58 * hw, width: dw * hw, height: 0.58 * hw), cornerRadius: 0.05 * hw), t, under: 0)
        if o < 0.5 {
            d.r(-0.03, -0.54, 0.32, 0.5, 0.03, .white.opacity(0.14)); d.e(0.13, -0.33, 0.115, 0.115, Color(hex: 0xfdfdfb)); mark(d, h.c, 0.13, -0.33, 0.07, t); d.e(0.28, -0.24, 0.028, 0.028, Color(hex: 0xfbe07a))
        }
        d.r(-0.13, -0.03, 0.52, 0.07, 0.03, Color(hex: 0xd9c9a2))
        if h.parcel { Qe.shadow(ctx, x - hw * 0.3, hy + hw * 0.16, hw * 0.2); drawItem(ctx, h.c, true, x - hw * 0.3, hy - hw * 0.02, hw * 0.46); Qe.glow(ctx, x + hw * 0.13, hy - hw * 0.3, hw * 0.4, .white, t: T, o: 0.5) }
        // 우편함과 깃발
        let b = box(i), mk = hw * 0.2, m = hg.pen(b.x + (x - p.x), b.y, k: mk), gulp = 1 + Qg.wob(h.shake, 0.18, speed: 20, fade: 7)
        m.r(-0.13, 0.3, 0.26, 1.5, 0.08, Color(hex: 0x9a744a)); m.e(0, 1.82, 0.5, 0.1, .black.opacity(0.08))
        let mb = Pen(g: m.turned(0, 0.4, 0).g, k: mk * gulp)
        Qe.solid(mb.g, Path(roundedRect: CGRect(x: -0.95 * mb.k, y: -1.0 * mb.k, width: 1.9 * mb.k, height: 1.1 * mb.k), cornerRadius: 0.42 * mb.k), Color(hex: 0x6f8fb8), under: mb.k * 0.14)
        mb.r(-0.62, -0.62, 1.24, 0.2, 0.1, Color(hex: 0x3a4055)); mb.e(-0.5, -0.82, 0.24, 0.08, .white.opacity(0.3), -0.2)
        let f = mb.turned(0.8, -0.2, -h.flag.x * .pi / 2 - 0.1)
        f.l([(0, 0), (0.9, 0)], Color(hex: 0x3a4055), 0.12); f.r(0.5, -0.5, 0.5, 0.46, 0.06, t)
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        let T = clock.T
        drawLand(ctx)
        // 손에 든 편지와 같은 색 집이 은은히 빛난다
        if let it = slots.compactMap({ $0 }).first(where: { $0.held }), let i = houses.firstIndex(where: { $0.c == it.c }) { Qe.glow(ctx, hp(i).x, hp(i).y - hw * 0.5, hw * 1.0, Color(hex: tints[it.c]), t: T, o: 0.4) }
        for (i, h) in houses.enumerated() { drawHouse(ctx, i, h) }
        // 우체부와 편지 쟁반
        pal.draw(ctx, palAt.x, palAt.y, k: palK, armL: winT >= 0 ? 2.6 : 0.42, armR: winT >= 0 ? 2.6 : 0.9)
        let bg = ctx.pen(palAt.x + palK * 0.55, palAt.y - palK * 0.9 - pal.hop * palK, k: palK)        // 우체부 가방
        bg.l([(-0.9, -0.75), (0, -0.05)], Color(hex: 0x9a744a), 0.09); bg.r(-0.36, -0.1, 0.72, 0.56, 0.12, Color(hex: 0xb58a58)); bg.r(-0.36, -0.1, 0.72, 0.24, 0.1, Color(hex: 0xc99a62)); bg.e(0, 0.15, 0.06, 0.06, .mustard)
        let s0 = slot(0), s2 = slot(2)
        Qg.tray(ctx, CGRect(x: Double(s0.x) - lw * 0.75, y: trayY - lw * 0.56, width: Double(s2.x - s0.x) + lw * 1.5, height: lw * 1.12), seats: [], seat: 0, on: nil, t: T)
        for j in 0..<3 { let q = slot(j); ctx.fill(Path(roundedRect: Qe.box(Double(q.x), Double(q.y) + 2, lw * 0.98, lw * 0.76), cornerRadius: lw * 0.12), with: .color(Color(hex: 0xc79f6a, opacity: 0.55))) }
        for f in flies {
            let b = box(f.house), e = Qe.ease(f.t / 0.35)
            drawItem(ctx, f.c, false, f.x + (b.x - f.x) * e, f.y + (b.y - hw * 0.12 - f.y) * e - sin(e * .pi) * lw * 0.3, lw * (1 - e * 0.72), e * 2)
        }
        for held in [false, true] {
            for (j, s) in slots.enumerated() {
                guard let it = s, it.held == held else { continue }
                let k = lw * (held ? 1.16 : 0.92) * (it.t < 0.4 ? Qg.pop(it.t, 0.4) : 1), ang = held ? sin(T * 6) * 0.07 : sin(T * 1.5 + Double(j)) * 0.03
                if held { Qe.shadow(ctx, it.x, it.y + lw * 0.9, lw * 0.5, o: 0.08) }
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
            if let j = (0..<3).first(where: { slots[$0] != nil && slots[$0]?.held == false && hypot(x - Double(slot($0).x), y - Double(slot($0).y)) < lw * 0.72 }) {
                slots[j]?.held = true; drags[id] = j; S.pop(); Haptic.buzz(5)
            } else if let h = nearest(x, y) {
                // 문 두드리기: 소포가 있으면 받고, 없어도 빼꼼 내다본다
                S.knock(.wood, 0.7); Haptic.buzz(7); houses[h].shake = 0
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.16) { S.knock(.wood, 0.5) }
                if houses[h].parcel { houses[h].parcel = false; delivered(h) } else if houses[h].outT == 0 { houses[h].outT = 1.1 }
            } else if hypot(x - palAt.x, y - (palAt.y - palK * 1.4)) < max(44, palK * 1.6) { pal.cheer(); S.boing(PENTA[5], 0.4); Haptic.buzz(4) }
            else { S.pop(); sparks.add(0, x, y, vy: -100, life: 0.6, size: 0.7) }
        case .moved: if fingers[id] != nil { fingers[id] = p }
        case .ended:
            fingers[id] = nil
            guard let j = drags.removeValue(forKey: id), let it = slots[j] else { return }
            slots[j]?.held = false
            guard let h = nearest(it.x, it.y) ?? nearest(x, y) else { S.thock(); return }
            guard houses[h].c == it.c, !(it.parcel && houses[h].parcel) else { Cheer.nope(); houses[h].shake = 0; return }
            slots[j] = nil
            if it.parcel { houses[h].parcel = true; S.knock(.cork, 0.8); Haptic.buzz(8); sparks.add(0, hp(h).x - hw * 0.3, hp(h).y - hw * 0.3, vy: -90, life: 0.7) }
            else { flies.append(Fly(c: it.c, house: h, x: it.x, y: it.y)) }
        }
    }
}

extension Play {
    static let post = Play(id: "post", name: "우체부", hint: "편지를 문 색이 같은 집에 배달해요.", make: { QeHost.make { PostPlay() } }) { g, t in
        let d = g.pen(38, 86, k: 46)                                              // 집
        d.r(0.2, -1.4, 0.15, 0.4, 0.03, Color(hex: 0xc9705a))
        d.r(-0.5, -0.86, 1, 0.86, 0.04, Color(hex: 0xfbf0dc)); d.p([(-0.66, -0.8), (0, -1.4), (0.66, -0.8), (0.6, -0.72), (-0.6, -0.72)], Color(hex: 0xb5653f))
        d.e(0, -1.02, 0.1, 0.1, Color(hex: 0xbfe3f2)); d.r(-0.38, -0.6, 0.22, 0.24, 0.03, Color(hex: 0xbfe3f2))
        d.r(-0.04, -0.58, 0.38, 0.58, 0.05, .coral); d.e(0.15, -0.34, 0.1, 0.1, Color(hex: 0xfdfdfb)); d.e(0.15, -0.34, 0.06, 0.06, .coral)
        let m = g.pen(80, 64, k: 11)                                              // 우편함과 깃발
        m.r(-0.13, 0.1, 0.26, 2.0, 0.08, Color(hex: 0x9a744a)); m.r(-0.95, -1.0, 1.9, 1.1, 0.42, Color(hex: 0x6f8fb8)); m.r(-0.62, -0.62, 1.24, 0.2, 0.1, Color(hex: 0x3a4055))
        let f = m.turned(0.8, -0.2, -(0.5 + sin(t * 2) * 0.5) * .pi / 2)
        f.l([(0, 0), (0.9, 0)], Color(hex: 0x3a4055), 0.12); f.r(0.5, -0.5, 0.5, 0.46, 0.06, .coral)
        let l = g.pen(76, 30 + sin(t * 2) * 4, k: 28).turned(0, 0, sin(t * 2) * 0.1)   // 날아가는 편지
        l.r(-0.5, -0.34, 1, 0.68, 0.07, Color(hex: 0xfdfdfb)); l.l([(-0.47, -0.3), (0, 0.1), (0.47, -0.3)], Color(hex: 0xd9d0bf), 0.03); l.e(0, 0.1, 0.15, 0.15, .coral)
    }
}
