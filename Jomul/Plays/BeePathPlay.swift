import SwiftUI

/// 꿀벌 길: 손가락으로 줄을 그으면(벌에서 시작한다) 손을 뗄 때 벌이 그 길을 그대로 따라 난다. 붕붕 소리는 빠를수록 높아진다.
/// 길이 지나간 꽃은 활짝 피어 꽃가루를 주고(벌 다리에 노란 경단이 붙는다), 벌집에서 길을 끝내면 꿀단지가 찬다.
/// 길은 벌 뒤에서 지워진다. 어떤 길이든 좋다. 빙글 돌려 그리면 벌도 빙글 돈다.
final class BeePathPlay: ToyModel {
    private struct Flower { var fx: Double, fy: Double; var c: Color; var open = 0.0; var pollen = true; var pop = 9.0 }
    private static let spots: [(Double, Double)] = [(0.17, 0.4), (0.5, 0.5), (0.22, 0.68), (0.76, 0.66), (0.47, 0.86), (0.84, 0.92)]
    private static let petals: [Color] = [Color(hex: 0xf7a1b6), .coral, .plum, .sky, Color(hex: 0xfdf8ea), Color(hex: 0xf28a3a)]
    private var clock = Clock(), sparks = Sparks(), bear = QeFriend(.bear, hat: 1, tint: .mustard)
    private var W = 0.0, H = 0.0
    private var u: Double { Qe.unit(W, H) }
    private var pad: Bool { Qe.pad(W, H) }
    private var k: Double { clamp(u * 0.09, 32, 56) }
    private var hz: Double { H * (W > H ? 0.14 : 0.115) }                  // 꽃밭이 시작되는 높이
    private var bearK: Double { clamp(u * 0.075, 28, 42) }
    private var demoed = false
    private var flowers: [Flower] = []
    private var bee = CGPoint.zero, right = true, wig = 9.0
    private var path: [CGPoint] = [], cum: [Double] = [], seg = 0, dist = 0.0, speed = 0.0, flying = false, buzz = 0.0
    private var pencil: Int?, inked = 0.0
    private var load = 0, jar = 0, jarShown = 0.0, round = 0, doneT = -1.0, hiveHop = 9.0

    init() { plant() }
    private func plant() {
        let cs = Self.petals.shuffled()
        flowers = Self.spots.enumerated().map { Flower(fx: $1.0 + Double.random(in: -0.04...0.04), fy: $1.1 + Double.random(in: -0.03...0.03), c: cs[$0]) }
    }
    private var hive: CGPoint { CGPoint(x: W * 0.84, y: H * 0.31) }
    private var jarAt: CGPoint { CGPoint(x: W * 0.84 - clamp(u * 0.24, 90, 150), y: H * 0.31) }
    private func head(_ f: Flower) -> CGPoint { CGPoint(x: f.fx * W, y: f.fy * H - k * 1.3) }

    func tick(_ date: Date, _ size: CGSize) {
        let fresh = W != Double(size.width) || H != Double(size.height)
        W = Double(size.width); H = Double(size.height)
        let dt = clock.step(date); sparks.tick(dt); wig += dt; hiveHop += dt; bear.tick(dt)
        if fresh { bee = CGPoint(x: W * 0.22, y: H * 0.27); path = []; flying = false; pencil = nil }
        if !demoed {
            demoed = true
            if Qe.demo == 1 {                                   // (확인용) 꽃 둘을 지나 벌집으로 가는 길을 긋는 중
                let a = bee, b = head(flowers[1]), c = head(flowers[3]), e = CGPoint(x: hive.x, y: hive.y - k * 1.6)
                path = (0...60).map { i in let t = Double(i) / 20; let (p, q, f) = t < 1 ? (a, b, t) : (t < 2 ? (b, c, t - 1) : (c, e, t - 2)); return CGPoint(x: p.x + (q.x - p.x) * f + sin(f * .pi) * 30, y: p.y + (q.y - p.y) * f - sin(f * .pi) * 24) }
                pencil = -9; flowers[0].pollen = false; flowers[0].open = 1; load = 1; jar = 2; jarShown = 2
            }
            if Qe.demo == 2 { jar = 6; jarShown = 6; doneT = 0.2; bear.cheer(); bee = CGPoint(x: hive.x - k * 0.6, y: hive.y - k * 1.6); for i in flowers.indices { flowers[i].pollen = false; flowers[i].open = 1 } }   // (확인용) 꿀단지가 찼다
        }
        if Qe.demo == 2 { doneT = min(doneT, 2) }
        bear.watch(bee.x, bee.y, from: jarAt.x - 70, jarAt.y, k: bearK)
        jarShown += (Double(jar) - jarShown) * min(1, dt * 4)
        for i in flowers.indices {
            flowers[i].pop += dt
            flowers[i].open += ((flowers[i].pollen ? 0 : 1) - flowers[i].open) * min(1, dt * 5)
        }
        if doneT >= 0 { doneT += dt; if doneT > 2.7 { doneT = -1; jar = 0; round += 1; plant() } }
        guard flying, cum.count > 1 else { return }
        // 굽은 곳에서는 천천히, 곧은 곳에서는 빠르게
        while seg < path.count - 2, cum[seg + 1] < dist { seg += 1 }
        let a = path[seg], b = path[seg + 1], far = path[min(path.count - 1, seg + 5)]
        let d1 = (b.x - a.x, b.y - a.y), d2 = (far.x - b.x, far.y - b.y), l1 = hypot(d1.0, d1.1), l2 = hypot(d2.0, d2.1)
        let straight = l1 > 0 && l2 > 0 ? max(0, (d1.0 * d2.0 + d1.1 * d2.1) / (l1 * l2)) : 1
        speed += (u * 0.9 * (0.4 + 0.6 * straight) - speed) * min(1, dt * 5)
        dist += speed * dt
        let f = clamp((dist - cum[seg]) / max(0.001, cum[seg + 1] - cum[seg]), 0, 1)
        bee = CGPoint(x: a.x + (b.x - a.x) * f, y: a.y + (b.y - a.y) * f)
        if abs(d1.0) > 0.5 { right = d1.0 > 0 }
        buzz += dt
        if buzz > 0.11 { buzz = 0; S.boing(130 + speed / u * 190 + Double.random(in: -4...4), 0.13) }   // 붕붕: 빠를수록 높게
        for i in flowers.indices where flowers[i].pollen && load < 6 {
            let h = head(flowers[i])
            if hypot(h.x - bee.x, h.y - bee.y) < u * 0.09 {   // 꽃을 지나간다: 활짝 피고 꽃가루를 준다
                flowers[i].pollen = false; flowers[i].pop = 0; load += 1
                Cheer.good(load); sparks.burst(h.x, h.y, n: 6, kind: 0, speed: 110, colors: [.mustard, flowers[i].c])
            }
        }
        if dist >= (cum.last ?? 0) { flying = false; path = []; arrive() }
    }

    private func arrive() {
        let h = hive
        guard hypot(bee.x - h.x, bee.y - (h.y - k * 1.1)) < u * 0.17, load > 0, doneT < 0 else { S.boing(PENTA[3], 0.3); wig = 0; return }
        // 벌집에 닿았다: 꽃가루만큼 꿀이 찬다
        for j in 0..<load { DispatchQueue.main.asyncAfter(deadline: .now() + Double(j) * 0.14) { S.drop(PENTA[min(9, 2 + j)], 0.5) } }
        jar = min(6, jar + load); load = 0; hiveHop = 0; Haptic.buzz(9); bear.cheer()
        sparks.burst(jarAt.x, jarAt.y - u * 0.08, n: 8, kind: 3, speed: 120, colors: [.mustard, Color(hex: 0xf28a3a)])
        for i in flowers.indices { flowers[i].pollen = true }
        if jar >= 6 { doneT = 0; Cheer.win(&sparks, jarAt.x, jarAt.y - u * 0.08) }
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        switch phase {
        case .began:
            guard pencil == nil else { sparks.add(0, p.x, p.y, vy: -80, life: 0.5, c: .mustard, size: 0.6); S.tick(2); return }
            pencil = id; flying = false; path = [bee, p]; inked = 0; wig = 0
            S.pop(); Haptic.buzz(4)
        case .moved:
            guard pencil == id, let l = path.last else { return }
            let d = hypot(p.x - l.x, p.y - l.y)
            guard d > 5, path.count < 700 else { return }
            path.append(p); inked += d
            if inked > u * 0.12 { inked = 0; S.tick(path.count / 6 % 7); Haptic.buzz(3) }
        case .ended:
            guard pencil == id else { return }
            pencil = nil
            cum = [0]; for i in 1..<path.count { cum.append(cum[i - 1] + hypot(path[i].x - path[i - 1].x, path[i].y - path[i - 1].y)) }
            seg = 0; dist = 0; speed = u * 0.3; flying = (cum.last ?? 0) > 2; buzz = 1
            if !flying { path = []; wig = 0; S.boing(PENTA[5], 0.35) }
        }
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        let T = clock.T, s = u
        // 먼 하늘과 산울타리, 그 아래로 내려다본 꽃밭
        Qg.skyHills(ctx, W, H, hz: hz, t: T, clouds: false)
        var hx = -BLEED, hi = 0
        while hx < W + BLEED { Qe.bush(ctx, hx, hz + s * 0.035, clamp(s * 0.06, 22, 36), c: hi % 2 == 0 ? 0x5fbf7a : 0x7ccf9f); hx += clamp(s * 0.13, 48, 80); hi += 1 }
        Qg.meadow(ctx, W, H, top: hz + s * 0.03, t: T, c0: 0xc3e8b2, c1: 0x9bd79c, tufts: pad ? 30 : 16, flowers: [Color(hex: 0xf7a1b6), .white])
        Qe.fence(ctx, -BLEED, W + BLEED, hz + s * 0.075, clamp(s * 0.08, 28, 44))
        // 꿀을 기다리는 곰, 그루터기 위의 꿀단지, 벌집
        let h = hive, hop = hiveHop < 0.5 ? hiveHop / 0.5 : 0, j = jarAt, jw = clamp(s * 0.13, 50, 74), jh = jw * 1.25
        bear.draw(ctx, j.x - jw * 1.35, j.y + k * 0.25, k: bearK, armL: doneT >= 0 ? 2.6 : 0.42, armR: doneT >= 0 ? 2.6 : (load > 0 ? 1.4 : 0.42))
        Qe.shadow(ctx, j.x, j.y + jw * 0.34, jw * 0.9, o: 0.1)
        Qe.wood(ctx, CGRect(x: j.x - jw * 0.72, y: j.y - jw * 0.04, width: jw * 1.44, height: jw * 0.36), radius: jw * 0.12, Color(hex: 0xc99a62), under: 5)
        ctx.fill(ellipsePath(j.x, j.y - jw * 0.02, jw * 0.72, jw * 0.14), with: .color(Color(hex: 0xe6cba3))); ctx.stroke(ellipsePath(j.x, j.y - jw * 0.02, jw * 0.4, jw * 0.075), with: .color(Color(hex: 0xc99a62)), lineWidth: 2.5)
        let glass = CGRect(x: j.x - jw / 2, y: j.y - jh, width: jw, height: jh)
        ctx.volume(glass.insetBy(dx: -6, dy: -10)) { l in
            l.fill(Path(roundedRect: glass, cornerRadius: jw * 0.26), with: .color(Color(hex: 0xfdfaf2, opacity: 0.9)))
            var c = l; c.clip(to: Path(roundedRect: glass.insetBy(dx: 4, dy: 4), cornerRadius: jw * 0.2))
            let lv = jarShown / 6 * (jh - 8), top = j.y - 4 - lv + sin(T * 3) * 1.5
            c.fill(Path(CGRect(x: glass.minX, y: top, width: jw, height: lv + 8)), with: .linearGradient(Gradient(colors: [Color(hex: 0xf8bd4a), Color(hex: 0xe89a2a)]), startPoint: CGPoint(x: 0, y: top), endPoint: CGPoint(x: 0, y: j.y)))
            c.fill(ellipsePath(j.x, top, jw * 0.6, 4.5), with: .color(Color(hex: 0xffdc82)))
            Qg.heart(l, j.x, j.y - jh * 0.52, jw * 0.13, Color(hex: 0xfdfaf2, opacity: 0.9))
            Qe.solid(l, Path(roundedRect: CGRect(x: j.x - jw * 0.58, y: j.y - jh - jw * 0.14, width: jw * 1.16, height: jw * 0.28), cornerRadius: jw * 0.1), .coral, under: 4)
            l.fill(ellipsePath(j.x - jw * 0.3, j.y - jh * 0.6, jw * 0.06, jh * 0.22), with: .color(.white.opacity(0.7)))
        }
        if load > 0, doneT < 0 { Qe.glow(ctx, h.x, h.y - k * 1.1, k * 2.2, .mustard, t: T, o: 0.7) }
        ctx.thing(.hive, h.x, h.y, k: k * 1.25, t: T, a: hop, sy: 1 + sin(hop * .pi) * 0.1)
        // 꽃: 꽃가루가 있으면 봉오리, 벌이 지나가면 활짝 웃는다
        for (i, f) in flowers.enumerated() {
            let fx = f.fx * W, fy = f.fy * H, d = ctx.pen(fx, fy, k: k), sw = sin(T * 1.5 + Double(i)) * 0.06, o = 0.62 + f.open * 0.38 + (f.pop < 0.4 ? sin(f.pop / 0.4 * .pi) * 0.3 : 0)
            Qe.shadow(ctx, fx, fy, k * 0.55, o: 0.1)
            d.l([(0, 0), (sw * 0.5, -0.7), (sw, -1.3)], Color(hex: 0x4aa873), 0.13); d.e(0.3, -0.5, 0.3, 0.13, Color(hex: 0x5fbf7a), -0.5); d.e(-0.3, -0.75, 0.3, 0.13, Color(hex: 0x6fc98a), 0.5)
            ctx.volume(Qe.box(fx, fy - k * 1.3, k * 2, k * 2)) { l in
                let q = l.pen(fx, fy, k: k)
                for n in 0..<6 { let b = Double(n) * .pi / 3 + T * 0.3 * f.open; q.e(sw + cos(b) * 0.4 * o, -1.3 + sin(b) * 0.4 * o, 0.34 * o, 0.22 * o, f.c, b) }
                for n in 0..<6 { let b = Double(n) * .pi / 3 + T * 0.3 * f.open; q.e(sw + cos(b) * 0.46 * o, -1.34 + sin(b) * 0.46 * o, 0.12 * o, 0.07 * o, .white.opacity(0.3), b) }
                q.e(sw, -1.28, 0.25, 0.25, Color(hex: 0xe0a82e)); q.e(sw, -1.3, 0.25, 0.25, Color(hex: 0xfbd04a))
            }
            if f.pollen { for n in 0..<3 { let b = Double(n) * TAU / 3 + T; d.e(sw + cos(b) * 0.1, -1.3 + sin(b) * 0.1, 0.06, 0.06, Color(hex: 0xfff3b0)) } }
            else { d.eyes(sw, -1.34, 0.09, 0.04); d.smile(sw, -1.25, 0.07) }
        }
        // 그은 길(통통한 흰 알): 벌 뒤쪽은 지워진다
        if path.count > 1 {
            let pts = flying ? [bee] + Array(path[(seg + 1)...]) : path
            Qg.beads(ctx, pts, gap: clamp(s * 0.045, 16, 24), r: clamp(s * 0.012, 4.5, 7), .white.opacity(0.92), phase: flying ? 0 : 0)
            if let e = path.last, !flying { Qe.glow(ctx, e.x, e.y, 26, .mustard, t: T, o: 0.8); Qb.ball(ctx, e.x, e.y, clamp(s * 0.02, 8, 12), Qb.mustard) }
        } else if !flying, doneT < 0 { Qe.glow(ctx, bee.x, bee.y, k * 1.5, .white, t: T, o: 0.55) }                    // 여기서 긋기 시작해요
        // 벌: 꽃가루를 실을수록 통통해진다
        let bk = clamp(s * 0.085, 30, 52) * (1 + Double(load) * 0.05), bob = flying ? sin(T * 14) * 2 : sin(T * 4) * k * 0.15
        let tilt = wig < 0.4 ? sin(wig * 40) * 0.25 * (1 - wig / 0.4) : (flying ? (right ? 0.12 : -0.12) : 0)
        Qe.shadow(ctx, bee.x, bee.y + bk * 1.5, bk * 0.5, o: 0.07)
        var g = ctx; g.translateBy(x: bee.x, y: bee.y + bob); g.rotate(by: .radians(tilt))
        g.thing(.bee, 0, bk * 0.55, k: bk, t: T, flip: right, shadow: false)
        for n in 0..<load { Qb.ball(g, (Double(n % 3) - 1) * bk * 0.32, bk * (0.46 + Double(n / 3) * 0.28), bk * 0.16, 0xffd23a, shine: false) }
        sparks.draw(ctx)
    }
}

extension Play {
    static let beepath = Play(id: "beepath", name: "꿀벌 길", hint: "줄을 그어 꿀벌이 날아갈 길을 만들어요.", make: { QeHost.make { BeePathPlay() } }) { g, t in
        for i in 0...11 { let a = Double(i) / 12 * TAU; g.fill(ellipsePath(52 + cos(a) * 28, 42 + sin(a * 2) * 15, 2.4, 2.4), with: .color(.white)) }   // 통통한 점 길
        for (x, c, k) in [(24.0, Color(hex: 0xf7a1b6), 13.0), (78.0, Color.coral, 11.0)] {                     // 꽃 두 송이
            let d = g.pen(x, 86, k: k)
            d.l([(0, 0), (0, -1.3)], Color(hex: 0x4aa873), 0.14); d.e(0.3, -0.5, 0.3, 0.13, Color(hex: 0x5fbf7a), -0.5)
            for n in 0..<6 { let b = Double(n) * .pi / 3 + t * 0.4; d.e(cos(b) * 0.4, -1.3 + sin(b) * 0.4, 0.34, 0.22, c, b) }
            d.e(0, -1.3, 0.25, 0.25, Color(hex: 0xfbd04a))
        }
        g.thing(.bee, 52 + cos(t * 1.5) * 28, 48 + sin(t * 3) * 15, k: 12, t: t, flip: sin(t * 1.5) < 0, shadow: false)
    }
}
