import SwiftUI

/// 텃밭 수확 — 버팀대를 타고 오른 토마토, 땅에 낮게 달린 딸기, 나무에 열린 레몬. 익은 열매를 잡아당기면 꼭지가 쭉 늘어나다 뽁 떨어지고,
/// 손을 놓으면 바구니로 날아간다(톡 치기만 해도 저 혼자 쭉 늘어났다 떨어진다). 밀짚모자 곰이 바구니를 들고 따라다니다
/// 다 따면 하나를 맛본다: 레몬이면 눈을 질끈, 몸을 부르르. 그러고 나면 꽃이 피고 열매가 다시 자란다.
final class HarvestPlay: ToyModel {
    private struct Fruit { var kind: Int, spot: Int                       // 0 토마토, 1 딸기, 2 레몬
        var st = 1, finger = -1                                           // 0 자라는 중, 1 익음, 2 당기는 중, 3 손에 듦, 4 저 혼자 늘어남, 5 날아감, 6 없음
        var grow = 1.0, ox = 0.0, oy = 0.0, vx = 0.0, vy = 0.0, x = 0.0, y = 0.0, fx = 0.0, fy = 0.0, t = 0.0, twang = 0.0 }
    private static let lemonSpots = [(-0.6, 0.3), (-0.18, 0.62), (0.3, 0.6), (0.66, 0.26), (0.02, 0.08), (-0.42, -0.2), (0.4, -0.24)]
    private static let tomatoSpots = [(0.16, 0.12), (0.52, 0.06), (0.86, 0.16), (0.3, 0.38), (0.72, 0.4), (0.12, 0.62), (0.5, 0.66), (0.88, 0.64)]
    private static let ripe: [UInt32] = [0xe8503e, 0xe8455a, 0xf8d648], half: [UInt32] = [0xf2b24a, 0xf6c9a0, 0xd8dc5a], raw: [UInt32] = [0xa9d46a, 0xcfe08a, 0xb4d86a]
    private var clock = Clock(), sparks = Sparks(), pal = QeFriend(.bear, hat: 1, tint: .coral)
    private var W = 0.0, H = 0.0, started = false
    private var fruits: [Fruit] = [], basket: [Int] = [], round = 0
    private var palX = -1.0, palTo = -1.0, walk = 0.0, basketT = 9.0, shake = [9.0, 9.0, 9.0], creak = 0.0
    private var taste: (kind: Int, t: Double, last: Bool)?

    private var u: Double { Qe.unit(W, H) }
    private var wide: Bool { Qg.wide(W, H) }
    private var pad: Bool { Qe.pad(W, H) }
    private var fr: Double { clamp(u * 0.062, 23, 30) }                    // 열매 반지름
    private var hang: Double { fr * 1.3 }
    private var gy: Double { H * 0.6 }
    private var treeBase: Double { H * (wide ? 0.72 : 0.7) }
    private var crown: (x: Double, y: Double, r: Double) {
        let r = wide ? min(H * 0.27, 150) : min(W * 0.235, 170)
        return (wide ? max(W * 0.16, r + 12) : W * (pad ? 0.26 : 0.3), treeBase - r - clamp(H * (wide ? 0.1 : 0.25), 30, 300), r)
    }
    private var trellis: CGRect {
        if wide { let w = min(W * 0.27, 340), h = min(H * 0.5, 420); return CGRect(x: W * 0.36, y: H * 0.67 - h, width: w, height: h) }
        let w = min(W * 0.38, 330), h = min(H * 0.46, 540)
        return CGRect(x: W * 0.75 - w / 2, y: H * 0.67 - h, width: w, height: h)
    }
    /// 딸기 이랑: 위쪽 가장자리가 잎이 난 줄
    private var bed: CGRect { wide ? CGRect(x: W * 0.37, y: H * 0.735, width: min(W * 0.36, 460), height: fr * 2.7) : CGRect(x: W * 0.05, y: H * 0.725, width: min(W * 0.6, 520), height: fr * 2.7) }
    private var k: Double { clamp(u * 0.1, 33, 48) }
    private var lane: (a: Double, b: Double, y: Double) { wide ? (W * 0.82, W * 0.92, H * 0.97) : (W * 0.22, W * 0.78, H * 0.965) }
    private var bask: (x: Double, y: Double, w: Double, h: Double) { (palX, lane.y - k * 0.52, k * 2.3, k * 0.95) }
    private func anchor(_ f: Fruit) -> CGPoint {
        switch f.kind {
        case 2: let c = crown, q = Self.lemonSpots[f.spot % 7]; return CGPoint(x: c.x + q.0 * c.r, y: c.y + q.1 * c.r)
        case 0: let r = trellis, q = Self.tomatoSpots[f.spot % 8]; return CGPoint(x: Double(r.minX) + Double(r.width) * q.0, y: Double(r.minY) + Double(r.height) * q.1)
        default: let r = bed; return CGPoint(x: Double(r.minX) + Double(r.width) * (0.07 + 0.86 * Double(f.spot % 6) / 5), y: Double(r.minY) + (f.spot % 2 == 0 ? 0 : fr * 0.3))
        }
    }
    /// 지금 열매가 있는 자리
    private func at(_ f: Fruit) -> CGPoint {
        if f.st == 3 || f.st == 5 { return CGPoint(x: f.x, y: f.y) }
        let a = anchor(f); return CGPoint(x: Double(a.x) + f.ox, y: Double(a.y) + hang + f.oy)
    }
    private var pull: Double { max(50, fr * 2) }                           // 이만큼 당기면 떨어진다

    private func plant(grown: Bool) {
        let n = pad ? [6, 5, 5] : [4, 3, 3]
        fruits = []
        for kind in [2, 0, 1] { for (j, s) in Array(0..<(kind == 0 ? 8 : kind == 1 ? 6 : 7)).shuffled().prefix(n[kind] + (round > 0 && kind == round % 3 ? 1 : 0)).enumerated() {
            fruits.append(Fruit(kind: kind, spot: s, st: grown ? 1 : 0, grow: grown ? 1 : -Double(j) * 0.07 - Double(fruits.count) * 0.03))
        } }
    }
    private func pop(_ i: Int) {
        let a = anchor(fruits[i]), p = at(fruits[i])
        fruits[i].x = Double(p.x); fruits[i].y = Double(p.y); fruits[i].twang = 0
        shake[fruits[i].kind] = 0; S.pop(); S.pluck(PENTA[[4, 6, 8][fruits[i].kind]], 0.5); Haptic.buzz(9)
        for j in 0..<4 { sparks.add(4, Double(a.x), Double(a.y), vx: Double(j) * 50 - 75, vy: -120, life: 0.8, c: Color(hex: j % 2 == 0 ? 0x5fbf7a : 0x8ed39d), size: 0.8) }
    }
    private func fly(_ i: Int) { fruits[i].st = 5; fruits[i].t = 0; fruits[i].fx = fruits[i].x; fruits[i].fy = fruits[i].y; fruits[i].finger = -1; palTo = clamp(fruits[i].x, lane.a, lane.b) }

    func tick(_ date: Date, _ size: CGSize) {
        W = Double(size.width); H = Double(size.height)
        if !started {
            started = true; palX = (lane.a + lane.b) / 2; palTo = palX; plant(grown: true)
            if Qe.demo == 1 { for i in [0, 4, 5] { basket.append(fruits[i].kind); fruits[i].st = 6 }; fruits[6].st = 2; fruits[6].ox = fr * 1.1; fruits[6].oy = fr * 1.2 }   // (확인용) 당기는 중
            if Qe.demo == 2 { for i in fruits.indices { basket.append(fruits[i].kind); fruits[i].st = 6 }; taste = (2, 0, true) }                                         // (확인용) 레몬 맛보기
            if Qe.demo == 3 { round = 1; plant(grown: false); for i in fruits.indices { fruits[i].grow = 0.12 + Double(i % 5) * 0.14 } }                                    // (확인용) 꽃 피고 다시 자람
        }
        let dt = clock.step(date); sparks.tick(dt); pal.tick(dt)
        basketT += dt; creak += dt; for i in 0..<3 { shake[i] += dt }
        let b = bask, thr = pull
        for i in fruits.indices {
            fruits[i].twang += dt
            switch fruits[i].st {
            case 0:
                guard Qe.demo != 3 else { break }
                let g0 = fruits[i].grow; fruits[i].grow += dt / 2.8
                if g0 < 0, fruits[i].grow >= 0 { S.glass(PENTA[5 + i % 5], 0.22) }
                if fruits[i].grow >= 1 { fruits[i].grow = 1; fruits[i].st = 1; fruits[i].vy = 90; S.drop(PENTA[4 + i % 5], 0.25) }
            case 1:                                                       // 꼭지에 매달려 잦아드는 흔들림
                fruits[i].vx += (-fruits[i].ox * 190 - fruits[i].vx * 7) * dt; fruits[i].vy += (-fruits[i].oy * 190 - fruits[i].vy * 7) * dt
                fruits[i].ox += fruits[i].vx * dt; fruits[i].oy += fruits[i].vy * dt
            case 4:                                                       // 톡 치면 저 혼자 쭉 늘어났다가 떨어진다
                fruits[i].t += dt / 0.3
                let e = Qe.ease(fruits[i].t), a = anchor(fruits[i]), dx = b.x - Double(a.x), dy = b.y - Double(a.y) - hang, d = max(1, hypot(dx, dy))
                fruits[i].ox = dx / d * thr * 1.05 * e; fruits[i].oy = (dy / d * 0.6 + 0.4) * thr * 1.05 * e
                if fruits[i].t >= 1 { pop(i); fly(i) }
            case 5:
                fruits[i].t += dt / 0.55
                let e = fruits[i].t, tx = b.x, ty = b.y - b.h * 0.5
                fruits[i].x = fruits[i].fx + (tx - fruits[i].fx) * e; fruits[i].y = fruits[i].fy + (ty - fruits[i].fy) * e - sin(e * .pi) * u * 0.22
                if e >= 1 {
                    fruits[i].st = 6; basket.append(fruits[i].kind); basketT = 0; pal.cheer()
                    S.knock(.cork, 0.6); Cheer.good(basket.count); sparks.burst(tx, ty, n: 5, kind: 0, speed: 120)
                }
            default: break
            }
        }
        // 곰은 방금 딴 열매 쪽으로 걸어온다
        palTo = clamp(palTo, lane.a, lane.b)
        let dx = palTo - palX
        if abs(dx) > 2, taste == nil { let step = min(abs(dx), u * 0.55 * dt); palX += dx > 0 ? step : -step; walk += dt * 11 } else { walk = 0 }
        if let h = fruits.first(where: { $0.st == 2 || $0.st == 3 }) { let p = at(h); pal.watch(Double(p.x), Double(p.y), from: palX, lane.y, k: k) }
        // 맛보기
        if var t = taste {
            let t0 = t.t; t.t += dt
            if Qe.demo == 2 { t.t = min(t.t, 1.0) }
            if t0 < 0.45, t.t >= 0.45 { S.crunch(0.7); Haptic.buzz(6) }
            if t0 < 0.7, t.t >= 0.7 {
                if t.kind == 2 { S.boing(PENTA[9], 0.5); Haptic.buzz(10); for j in 0..<5 { sparks.add(3, palX + Double(j) * 9 - 18, lane.y - k * 2.6, vx: Double(j) * 40 - 80, vy: -150, life: 0.7, c: Color(hex: 0xf8d648), size: 0.8) } }
                else { pal.cheer(); sparks.hearts(palX, lane.y - k * 3.2, n: 3); S.glass(PENTA[7], 0.5) }
            }
            taste = t
            if t.t > 2.0 {
                taste = nil
                if t.last {                                               // 한 판 끝: 바구니를 비우고 꽃이 핀다
                    Cheer.win(&sparks, b.x, b.y - b.h); pal.cheer(); basket.removeAll(); round += 1; plant(grown: false)
                }
            }
        } else if !fruits.isEmpty, fruits.allSatisfy({ $0.st == 6 }) {
            taste = (round == 0 ? 2 : basket.randomElement() ?? 2, 0, true)
            if let j = basket.lastIndex(of: taste!.kind) { basket.remove(at: j) }
        }
    }

    // MARK: 그리기

    /// 열매 하나: ripe 0(풋것)…1(익음), rot은 꼭지가 향하는 쪽
    private func fruit(_ ctx: GraphicsContext, _ kind: Int, _ x: Double, _ y: Double, _ r: Double, rot: Double = 0, ripe: Double = 1) {
        let hex = ripe < 0.5 ? Qb.mixHex(Self.raw[kind], Self.half[kind], ripe * 2) : Qb.mixHex(Self.half[kind], Self.ripe[kind], ripe * 2 - 1), leaf = Color(hex: 0x4aa26a)
        var g = ctx; g.translateBy(x: x, y: y); g.rotate(by: .radians(rot))
        g.volume(CGRect(x: -r, y: -r, width: r * 2, height: r * 2)) { l in
            let d = Pen(g: l, k: r)
            switch kind {
            case 0:
                var q = l; q.scaleBy(x: 1.06, y: 0.94); Qb.ball(q, 0, 0, r, hex)
                d.star(0, -0.8, 0.42, leaf, 0.3); d.l([(0, -0.8), (0, -1.02)], leaf, 0.13)
            case 1:
                var p = Path()
                p.move(to: CGPoint(x: 0, y: -r * 0.78))
                p.addCurve(to: CGPoint(x: r * 0.9, y: -r * 0.3), control1: CGPoint(x: r * 0.5, y: -r * 0.95), control2: CGPoint(x: r * 0.95, y: -r * 0.75))
                p.addCurve(to: CGPoint(x: 0, y: r * 1.05), control1: CGPoint(x: r * 0.85, y: r * 0.35), control2: CGPoint(x: r * 0.3, y: r * 1.0))
                p.addCurve(to: CGPoint(x: -r * 0.9, y: -r * 0.3), control1: CGPoint(x: -r * 0.3, y: r * 1.0), control2: CGPoint(x: -r * 0.85, y: r * 0.35))
                p.addCurve(to: CGPoint(x: 0, y: -r * 0.78), control1: CGPoint(x: -r * 0.95, y: -r * 0.75), control2: CGPoint(x: -r * 0.5, y: -r * 0.95))
                Qb.solid(l, p, hex)
                for (sx, sy) in [(-0.42, -0.2), (0.0, -0.3), (0.42, -0.2), (-0.24, 0.2), (0.24, 0.2), (0.0, 0.58)] { d.e(sx, sy, 0.055, 0.075, Color(hex: 0xfdf0b0)) }
                d.e(-0.4, -0.45, 0.16, 0.09, .white.opacity(0.45), -0.6)
                for a in [-0.9, -0.3, 0.3, 0.9] { d.e(sin(a) * 0.36, -0.82 + abs(a) * 0.1, 0.13, 0.3, leaf, a + .pi / 2) }
                d.l([(0, -0.8), (0, -1.02)], leaf, 0.12)
            default:
                var q = l; q.scaleBy(x: 0.9, y: 1.08); Qb.ball(q, 0, 0, r, hex)
                d.e(0, 1.04, 0.16, 0.13, Qb.dark(hex, 0.1)); d.e(0, -1.0, 0.15, 0.1, Qb.c(hex))
                d.e(0.3, -0.98, 0.3, 0.12, leaf, 0.35); d.l([(0, -0.95), (0, -1.1)], leaf, 0.12)
            }
        }
    }
    private func blossom(_ ctx: GraphicsContext, _ x: Double, _ y: Double, _ r: Double, _ kind: Int) {
        let d = ctx.pen(x, y, k: r), c = kind == 0 ? Color(hex: 0xfbe07a) : Color(hex: 0xfdfdfb)
        for i in 0..<5 { let a = Double(i) / 5 * TAU + clock.T * 0.3; d.e(cos(a) * 0.5, sin(a) * 0.5, 0.42, 0.42, c) }
        d.e(0, 0, 0.3, 0.3, kind == 0 ? Color(hex: 0xf28a3a) : Color(hex: 0xf5c93a))
    }

    private func drawGarden(_ ctx: GraphicsContext) {
        let T = clock.T, s = u
        Qg.skyHills(ctx, W, H, hz: gy, t: T, sky: (0xbfe3f2, 0xf3f8ec), far: 0xcfe9c8, near: 0xb4e0b0)
        Qe.sun(ctx, wide ? W * 0.72 : W * 0.78, H * (wide ? 0.17 : 0.15), clamp(s * 0.065, 24, 40), t: T)
        if pad || wide { Qg.cottage(ctx, wide ? W * 0.84 : W * 0.52, gy + 8, clamp(s * 0.2, 70, 120), wall: 0xfbf0dc, roof: 0xe8604a, t: T) }
        Qe.fence(ctx, -20, W + 20, gy + 14, clamp(s * 0.07, 26, 40))
        Qg.meadow(ctx, W, H, top: gy + 12, t: T, c0: 0xb9e6b0, c1: 0x93d6a0, tufts: pad ? 22 : 12)
        if pad { Qe.bush(ctx, W * 0.06, H * 0.9, 44); Qe.bush(ctx, W * 0.95, H * 0.71, 50); Qe.flower(ctx, W * 0.9, H * 0.95, 20, c: .coral, t: T); Qe.flower(ctx, W * 0.12, H * 0.97, 18, c: .plum, t: T) }
        let can = wide ? (W * 0.27, H * 0.93) : (W * 0.84, H * 0.81), cd = ctx.pen(can.0, can.1, k: fr * 1.5)                 // 물뿌리개와 달팽이
        Qe.shadow(ctx, can.0, can.1, fr * 1.2)
        cd.l([(-0.45, -0.72), (-0.9, -0.62), (-0.86, -0.2), (-0.45, -0.2)], Color(hex: 0x3fa08c), 0.13); cd.p([(0.42, -0.5), (1.0, -0.98), (1.1, -0.86), (0.48, -0.22)], Color(hex: 0x3fa08c)); cd.e(1.08, -0.94, 0.12, 0.2, Color(hex: 0x3fa08c), 0.7)
        Qe.solid(cd.g, Path(roundedRect: CGRect(x: -0.5 * cd.k, y: -0.92 * cd.k, width: cd.k, height: 0.92 * cd.k), cornerRadius: 0.14 * cd.k), .sage, under: 5); cd.r(-0.4, -0.84, 0.16, 0.6, 0.08, .white.opacity(0.28))
        ctx.thing(.snail, can.0 + fr * (wide ? 3.2 : -2.6), can.1 + fr * 0.5, k: fr * 0.5, t: T, flip: true)
        let bf = (W * 0.5 + sin(T * 0.37) * W * 0.34, H * 0.2 + sin(T * 0.53) * H * 0.07 + sin(T * 3) * 4)
        ctx.thing(.butterfly, bf.0, bf.1, k: clamp(s * 0.035, 13, 19), t: T, flip: cos(T * 0.37) > 0, shadow: false)
        Qe.cloud(ctx, (W * 0.2 + T * 4).truncatingRemainder(dividingBy: W + 200) - 100, H * 0.12, clamp(s * 0.07, 24, 44), o: 0.85)
        if pad { Qe.cloud(ctx, (W * 0.7 + T * 6).truncatingRemainder(dividingBy: W + 300) - 150, H * 0.25, 52, o: 0.85); ctx.thing(.bird, (W * 1.2 - T * 30).truncatingRemainder(dividingBy: W + 200) + (T * 30 > W * 1.2 ? W + 100 : -100), H * 0.18 + sin(T * 2) * 8, k: 16, t: T, shadow: false) }
        // 레몬 나무
        let c = crown, sw = sin(T * 1.1) * 0.012 + Qg.wob(shake[2], 0.03, speed: 18, fade: 4)
        Qe.shadow(ctx, c.x, treeBase, c.r * 0.8, o: 0.1)
        let tr = ctx.pen(c.x, treeBase, k: c.r)
        tr.p([(-0.2, 0), (0.2, 0), (0.11, -(treeBase - c.y) / c.r), (-0.11, -(treeBase - c.y) / c.r)], Color(hex: 0x9a6a44)); tr.p([(0.03, 0), (0.2, 0), (0.11, -(treeBase - c.y) / c.r), (0.03, -(treeBase - c.y) / c.r)], .black.opacity(0.1))
        let cr = ctx.pen(c.x, c.y, k: c.r)
        for (dx, dy, r, dark) in [(0.0, 0.05, 0.98, true), (-0.62, 0.3, 0.5, true), (0.64, 0.28, 0.5, true), (-0.1, -0.12, 0.84, false), (-0.58, 0.16, 0.42, false), (0.56, 0.12, 0.42, false), (0.1, 0.42, 0.5, false)] {
            cr.e(dx + sw * (dark ? 1 : 1.6) * 3, dy, r, r * 0.92, Color(hex: dark ? 0x4aa888 : 0x62c184))
        }
        cr.e(-0.32, -0.55, 0.3, 0.16, .white.opacity(0.2), -0.5)
        for i in 0..<7 { let a = Qg.rnd(i, 0.618) * TAU, q = 0.25 + Qg.rnd(i, 0.37) * 0.5; cr.e(cos(a) * q + sw * 4, sin(a) * q * 0.8 - 0.05, 0.13, 0.07, Color(hex: 0x4aa888, opacity: 0.6), a) }
        // 토마토 버팀대와 덩굴
        let r = trellis, x0 = Double(r.minX), y0 = Double(r.minY), tw = Double(r.width), th = Double(r.height), sh = Qg.wob(shake[0], 4, speed: 20, fade: 4)
        for f in [0.3, 0.62] { ctx.fill(Path(roundedRect: CGRect(x: x0 + tw * 0.08, y: y0 + th * f, width: tw * 0.84, height: 4), cornerRadius: 2), with: .color(Color(hex: 0xe6cfa6))) }
        for f in [0.14, 0.5, 0.86] {
            let x = x0 + tw * f
            Qe.shadow(ctx, x, y0 + th, 16, o: 0.08)
            Qe.wood(ctx, CGRect(x: x - 6, y: y0 - 14, width: 12, height: th + 14), radius: 6, .beech, grain: false, under: 0)
            var vine = Path(); vine.move(to: CGPoint(x: x, y: y0 + th))
            var y = y0 + th, side = f < 0.5 ? 1.0 : -1.0
            while y > y0 + 10 { let ny = max(y0, y - max(56, th * 0.2)); vine.addQuadCurve(to: CGPoint(x: x + sh * 0.4, y: ny), control: CGPoint(x: x + side * 16 + sh, y: (y + ny) / 2)); y = ny; side = -side }
            ctx.stroke(vine, with: .color(Color(hex: 0x4aa26a)), style: StrokeStyle(lineWidth: 6, lineCap: .round))
            let nl = max(5, Int(th / 52))
            for j in 0..<nl { let ly = y0 + th * (0.08 + Double(j) * 0.88 / Double(nl)), sd = (j % 2 == 0 ? 1.0 : -1.0) * (f < 0.5 ? 1 : -1)
                ctx.fill(ellipsePath(x + sd * 17 + sh, ly, 15, 8.5, sd * 0.5 + sin(T * 1.3 + Double(j)) * 0.06), with: .color(Color(hex: j % 2 == 0 ? 0x5fbf7a : 0x74cb8c))) }
        }
        // 딸기 이랑
        let b = bed, soil = CGRect(x: Double(b.minX) - 14, y: Double(b.minY) + fr * 1.0, width: Double(b.width) + 28, height: Double(b.height) - fr * 0.6)
        ctx.volume(soil) { l in Qe.solid(l, Path(roundedRect: soil, cornerRadius: fr * 0.8), Color(hex: 0xc29a70), under: 7, shade: 0.14)
            for i in 0..<5 { l.fill(ellipsePath(Double(soil.minX) + Double(soil.width) * (0.12 + 0.19 * Double(i)), Double(soil.minY) + 9, Double(soil.width) * 0.06, 3.5), with: .color(.white.opacity(0.22))) } }
        for i in 0..<6 {
            let x = Double(b.minX) + Double(b.width) * (0.07 + 0.86 * Double(i) / 5), y = Double(b.minY) + fr * 1.15, d = ctx.pen(x + Qg.wob(shake[1], 3, speed: 22, fade: 4), y, k: fr), a = sin(T * 1.2 + Double(i)) * 0.04
            for (q, c) in [(-0.9, 0x4aa888), (0.9, 0x4aa888), (-0.35, 0x62c184), (0.4, 0x5fbf7a)] { let lf = d.turned(0, 0, q + a); lf.e(0, -0.62, 0.4, 0.62, Color(hex: UInt32(c))); lf.l([(0, -0.1), (0, -0.95)], .white.opacity(0.18), 0.05) }
        }
    }

    private func drawFruits(_ ctx: GraphicsContext, held: Bool) {
        for f in fruits where f.st != 6 && ((f.st == 3 || f.st == 5) == held) {
            let a = anchor(f), p = at(f), x = Double(p.x), y = Double(p.y), g = clamp(f.grow, 0, 1)
            if f.st == 3 || f.st == 5 { fruit(ctx, f.kind, x, y - (f.st == 3 ? fr * 0.2 : 0), fr * (f.st == 3 ? 1.12 : 1 - 0.25 * max(0, f.t - 0.6)), rot: f.st == 5 ? f.t * 5 : sin(clock.T * 6) * 0.1); continue }
            let dx = Double(a.x) - x, dy = Double(a.y) - y, rot = atan2(dx, -dy), len = hypot(dx, dy), size = f.st == 0 ? 0.25 + 0.75 * Qe.ease((g - 0.3) / 0.7) : 1.0
            if f.st != 0 || g > 0.3 {
                let top = CGPoint(x: x + dx / max(1, len) * fr * 0.9 * size, y: y + dy / max(1, len) * fr * 0.9 * size)
                var stem = Path(); stem.move(to: a)
                stem.addQuadCurve(to: top, control: CGPoint(x: Double(a.x) + (f.kind == 1 ? (f.spot % 2 == 0 ? -8 : 8) : 0), y: (Double(a.y) + Double(top.y)) / 2))
                ctx.stroke(stem, with: .color(Color(hex: 0x3f9a70)), style: StrokeStyle(lineWidth: max(3, 6 * hang / max(hang, len)), lineCap: .round))
                let sq = f.st == 2 || f.st == 4 ? min(0.16, max(0, len - hang) / pull * 0.16) : 0          // 당기면 살짝 길쭉해진다
                var c = ctx; c.translateBy(x: x, y: y); c.rotate(by: .radians(rot)); c.scaleBy(x: 1 - sq * 0.6, y: 1 + sq); c.rotate(by: .radians(-rot)); c.translateBy(x: -x, y: -y)
                fruit(c, f.kind, x, y, fr * size * (f.st == 2 ? 1.08 : 1), rot: rot, ripe: f.st == 0 ? Qe.ease((g - 0.45) / 0.55) : 1)
            }
            if f.st == 0, g > 0, g < 0.5 { blossom(ctx, Double(a.x), Double(a.y) + hang * 0.5, fr * 0.62 * Qg.pop(g * 2.8, 0.5) * (g > 0.36 ? (0.5 - g) / 0.14 : 1), f.kind) }
        }
    }

    private func drawPal(_ ctx: GraphicsContext) {
        let T = clock.T, b = bask, y = lane.y, tt = taste?.t ?? -1, sour = taste?.kind == 2 && tt > 0.7 && tt < 1.8
        let lean = sour ? sin(T * 46) * 0.035 : walk > 0 ? sin(walk) * 0.05 : 0, bob = walk > 0 ? abs(sin(walk)) * k * 0.07 : 0
        let raise = tt >= 0 ? 0.9 + 1.5 * Qe.ease(min(tt / 0.45, (2.0 - tt) / 0.3)) : 0.9
        pal.draw(ctx, palX, y - bob, k: k, armL: 0.9, armR: raise, lean: lean)
        if sour {                                                        // 아이 셔! 눈을 질끈 감고 입을 오므린다
            var g = ctx; g.translateBy(x: palX, y: y - bob - pal.hop * k); g.rotate(by: .radians(lean))
            let d = Pen(g: g, k: k)
            for s in [-1.0, 1.0] { d.e(s * 0.27, -2.12, 0.17, 0.16, Color(hex: 0xa9764a)); d.l([(s * 0.38, -2.2), (s * 0.19, -2.12), (s * 0.38, -2.04)], .ink, 0.06) }
            d.e(0, -1.74, 0.2, 0.1, Color(hex: 0xe6c79c)); d.l([(-0.13, -1.75), (-0.065, -1.8), (0, -1.75), (0.065, -1.8), (0.13, -1.75)], .ink, 0.05)
            for s in [-1.0, 1.0] { d.l([(s * 0.86, -2.3), (s * 1.02, -2.4)], Color(hex: 0xf8d648), 0.07); d.l([(s * 0.9, -2.0), (s * 1.08, -2.0)], Color(hex: 0xf8d648), 0.07) }
        }
        // 바구니: 안쪽, 담긴 열매, 앞쪽
        let sq = Qe.squash(basketT, amp: 0.12), w = b.w * (1 - sq * 0.5), h = b.h * (1 + sq), top = b.y - bob - h / 2, wicker = Color(hex: 0xd9a868)
        ctx.fill(ellipsePath(b.x, top, w / 2, h * 0.2), with: .color(Color(hex: 0x9a6f42)))
        for (i, kd) in basket.suffix(10).enumerated() {
            let row = i / 5, col = i % 5, n = min(5, basket.suffix(10).count - row * 5)
            fruit(ctx, kd, b.x + (Double(col) - Double(n - 1) / 2) * w * 0.19, top + 3 - Double(row) * fr * 0.4 - (i == basket.suffix(10).count - 1 ? abs(Qg.wob(basketT, 6)) : 0), fr * 0.6, rot: Qg.rnd(i, 0.37) - 0.5)
        }
        var body = Path()
        body.move(to: CGPoint(x: b.x - w / 2, y: top)); body.addQuadCurve(to: CGPoint(x: b.x + w / 2, y: top), control: CGPoint(x: b.x, y: top + h * 0.34))
        body.addLine(to: CGPoint(x: b.x + w * 0.4, y: top + h * 0.82)); body.addQuadCurve(to: CGPoint(x: b.x - w * 0.4, y: top + h * 0.82), control: CGPoint(x: b.x, y: top + h * 1.12)); body.closeSubpath()
        ctx.volume(body.boundingRect) { l in
            Qe.solid(l, body, wicker, under: 6)
            var c = l; c.clip(to: body)
            for j in 1..<4 { var band = Path(); band.move(to: CGPoint(x: b.x - w / 2, y: top + h * 0.24 * Double(j))); band.addQuadCurve(to: CGPoint(x: b.x + w / 2, y: top + h * 0.24 * Double(j)), control: CGPoint(x: b.x, y: top + h * (0.24 * Double(j) + 0.3)))
                c.stroke(band, with: .color(Color(hex: 0xb5824e, opacity: 0.55)), style: StrokeStyle(lineWidth: 3.5, lineCap: .round, dash: [w * 0.09, w * 0.05], dashPhase: Double(j) * w * 0.07)) }
            var rim = Path(); rim.move(to: CGPoint(x: b.x - w / 2, y: top)); rim.addQuadCurve(to: CGPoint(x: b.x + w / 2, y: top), control: CGPoint(x: b.x, y: top + h * 0.34))
            l.stroke(rim, with: .color(Color(hex: 0xedc48a)), style: StrokeStyle(lineWidth: 8, lineCap: .round))
        }
        for s in [-1.0, 1.0] where !(s > 0 && tt >= 0) { ctx.fill(ellipsePath(b.x + s * w * 0.5, top + 4, k * 0.2, k * 0.17), with: .color(Color(hex: 0x8a5c38))) }   // 바구니를 쥔 손
        if let t = taste, t.t < 0.95 {                                   // 입으로 가져가는 열매
            let e = Qe.ease(t.t / 0.45), mx = palX + k * 0.34, my = y - bob - k * 1.7
            fruit(ctx, t.kind, b.x + w * 0.3 + (mx - b.x - w * 0.3) * e, top + (my - top) * e, fr * 0.6 * (t.t > 0.45 ? max(0, 1 - (t.t - 0.45) * 2) : 1), rot: 0.3)
        }
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        drawGarden(ctx); drawFruits(ctx, held: false); drawPal(ctx); drawFruits(ctx, held: true)
        sparks.draw(ctx)
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        let x = Double(p.x), y = Double(p.y)
        switch phase {
        case .began:
            var best = -1, bd = max(40, fr * 1.6)
            for (i, f) in fruits.enumerated() where f.st <= 1 { let q = at(f), d = hypot(x - Double(q.x), y - Double(q.y)); if d < bd { bd = d; best = i } }
            if best >= 0 {
                if fruits[best].st == 0 { fruits[best].vx = 120; S.boing(PENTA[2], 0.3); Haptic.buzz(3); return }                     // 아직 덜 익었다: 흔들리기만
                fruits[best].st = 2; fruits[best].finger = id; fruits[best].t = 0; S.squish(0.3); Haptic.buzz(5); return
            }
            if hypot(x - palX, y - (lane.y - k * 1.3)) < k * 1.9 {                                                                     // 곰을 누르면 하나 맛본다
                if taste == nil, let kd = basket.popLast() { taste = (kd, 0, false) } else { pal.cheer(); S.boing(PENTA[4], 0.4) }
                Haptic.buzz(5); return
            }
            let c = crown, r = trellis
            if hypot(x - c.x, y - c.y) < c.r { shake[2] = 0 } else if r.insetBy(dx: -10, dy: -10).contains(p) { shake[0] = 0 } else if bed.insetBy(dx: -10, dy: -20).contains(p) { shake[1] = 0 }
            S.squish(0.22); S.wood(PENTA[Int(x / 41) % 5 + 4], 0.18); Haptic.buzz(3)
            for j in 0..<3 { sparks.add(4, x, y, vx: Double(j) * 60 - 60, vy: -130, life: 0.7, c: Color(hex: j == 1 ? 0xfbe07a : 0x74cb8c), size: 0.7) }
        case .moved:
            guard let i = fruits.firstIndex(where: { $0.finger == id }) else { return }
            if fruits[i].st == 2 {
                let a = anchor(fruits[i]), ox = x - Double(a.x), oy = y - fr * 0.5 - Double(a.y) - hang, d = hypot(ox, oy), d0 = hypot(fruits[i].ox, fruits[i].oy)
                fruits[i].ox = ox; fruits[i].oy = oy
                if Int(d / 12) > Int(d0 / 12), creak > 0.07 { creak = 0; S.pluck(PENTA[min(9, 1 + Int(d / 12))], 0.22); Haptic.buzz(3) }  // 꼭지가 늘어나는 소리
                if d > pull { pop(i); fruits[i].st = 3 }
            }
            if fruits[i].st == 3 { fruits[i].x += (x - fruits[i].x) * 0.7; fruits[i].y += (y - fr * 0.9 - fruits[i].y) * 0.7 }
        case .ended:
            guard let i = fruits.firstIndex(where: { $0.finger == id }) else { return }
            fruits[i].finger = -1
            if fruits[i].st == 3 { fly(i); S.boing(PENTA[6], 0.3) }
            else if fruits[i].st == 2 {
                if hypot(fruits[i].ox, fruits[i].oy) < 14 { fruits[i].st = 4; fruits[i].t = 0 }                                       // 톡 쳤다: 저 혼자 늘어났다 떨어진다
                else { fruits[i].st = 1; fruits[i].vx = 0; fruits[i].vy = 0; S.boing(PENTA[3], 0.4) }                                // 덜 당겼다: 튕겨 돌아간다
            }
        }
    }
}

extension Play {
    static let harvest = Play(id: "harvest", name: "텃밭 수확", hint: "익은 열매를 잡아당겨 바구니에 담아요.", make: { QeHost.make { HarvestPlay() } }) { g, t in
        let leaf = Color(hex: 0x4aa26a), sw = sin(t * 2.2) * 0.25
        let v = g.pen(26, 20, k: 10)                                               // 덩굴에 매달려 흔들리는 토마토
        v.l([(-1.4, 0), (2.2, 0.3)], leaf, 0.3); v.e(1.4, 0.5, 0.7, 0.36, Color(hex: 0x62c184), 0.4); v.e(-0.9, -0.4, 0.7, 0.36, Color(hex: 0x62c184), -0.4)
        let h = v.turned(0.2, 0.1, sw)
        h.l([(0, 0), (0, 1.4)], leaf, 0.2); h.e(0, 2.6, 1.3, 1.2, Color(hex: 0xe8503e)); h.e(-0.45, 2.1, 0.3, 0.2, .white.opacity(0.5), -0.5); h.star(0, 1.55, 0.55, leaf, 0.3)
        let b = g.pen(58, 86, k: 15)                                               // 열매가 담긴 바구니
        b.e(-0.75, -1.5, 0.6, 0.56, Color(hex: 0xe8503e)); b.e(0.0, -1.66, 0.52, 0.62, Color(hex: 0xf8d648)); b.e(0.72, -1.5, 0.52, 0.6, Color(hex: 0xe8455a)); b.star(0.72, -2.0, 0.26, leaf)
        b.p([(-1.5, -1.3), (1.5, -1.3), (1.15, 0), (-1.15, 0)], Color(hex: 0xd9a868)); b.r(-1.62, -1.44, 3.24, 0.3, 0.15, Color(hex: 0xedc48a))
        for y in [-0.86, -0.44] { b.l([(-1.3, y), (1.3, y)], Color(hex: 0xb5824e, opacity: 0.6), 0.1) }
    }
}
