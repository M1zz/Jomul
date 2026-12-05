import SwiftUI

/// 꿀벌 길: 손가락으로 줄을 그으면(벌에서 시작한다) 손을 뗄 때 벌이 그 길을 그대로 따라 난다. 붕붕 소리는 빠를수록 높아진다.
/// 길이 지나간 꽃은 활짝 피어 꽃가루를 주고(벌 다리에 노란 경단이 붙는다), 벌집에서 길을 끝내면 꿀단지가 찬다.
/// 길은 벌 뒤에서 지워진다. 어떤 길이든 좋다. 빙글 돌려 그리면 벌도 빙글 돈다.
final class BeePathPlay: ToyModel {
    private struct Flower { var fx: Double, fy: Double; var c: Color; var open = 0.0; var pollen = true; var pop = 9.0 }
    private static let spots: [(Double, Double)] = [(0.17, 0.4), (0.5, 0.5), (0.22, 0.68), (0.76, 0.66), (0.47, 0.86), (0.84, 0.92)]
    private static let petals: [Color] = [Color(hex: 0xe9a6b0), .coral, .plum, .sky, Color(hex: 0xfbf6ea), Color(hex: 0xf28a3a)]
    private var clock = Clock(), sparks = Sparks()
    private var W = 0.0, H = 0.0
    private var u: Double { min(W, H) }
    private var k: Double { u * 0.06 }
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
    private var hive: CGPoint { CGPoint(x: W * 0.82, y: H * 0.3) }
    private var jarAt: CGPoint { CGPoint(x: W * 0.82 - u * 0.2, y: H * 0.3) }
    private func head(_ f: Flower) -> CGPoint { CGPoint(x: f.fx * W, y: f.fy * H - k * 1.3) }

    func tick(_ date: Date, _ size: CGSize) {
        let fresh = W != Double(size.width) || H != Double(size.height)
        W = Double(size.width); H = Double(size.height)
        let dt = clock.step(date); sparks.tick(dt); wig += dt; hiveHop += dt
        if fresh { bee = CGPoint(x: W * 0.3, y: H * 0.24); path = []; flying = false; pencil = nil }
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
        if buzz > 0.11 { buzz = 0; S.boing(130 + speed / u * 190, 0.13) }   // 붕붕: 빠를수록 높게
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
        jar = min(6, jar + load); load = 0; hiveHop = 0; Haptic.buzz(9)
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
        Backdrops.outdoor(ctx, W, H, hz: 0.12, t: clock.T)
        for i in 0..<14 {
            let x = (Double(i) * 0.618 + 0.3).truncatingRemainder(dividingBy: 1) * W, y = H * 0.2 + (Double(i) * 0.371).truncatingRemainder(dividingBy: 1) * H * 0.78
            let d = ctx.pen(x, y, k: k), sw = sin(clock.T * 1.3 + Double(i)) * 0.08
            for s in [-1.0, 0.0, 1.0] { d.l([(s * 0.12, 0), (s * 0.3 + sw, -0.4)], Color(hex: 0x6fc98a), 0.08) }
        }
        // 벌집과 꿀단지
        let h = hive, hop = hiveHop < 0.5 ? hiveHop / 0.5 : 0
        if load > 0, doneT < 0 { let q = 1.2 + sin(clock.T * 4) * 0.15; ctx.fill(ellipsePath(h.x, h.y - k * 1.1, k * 1.5 * q, k * 1.5 * q), with: .color(Color.mustard.opacity(0.25))) }
        ctx.thing(.hive, h.x, h.y, k: k * 1.15, t: clock.T, a: hop, sy: 1 + sin(hop * .pi) * 0.1)
        let j = jarAt, jw = u * 0.12, jh = u * 0.15, glass = CGRect(x: j.x - jw / 2, y: j.y - jh, width: jw, height: jh)
        Backdrops.shadow(ctx, j.x, j.y, jw * 0.6)
        ctx.volume(glass) { l in
            l.fill(Path(roundedRect: glass, cornerRadius: jw * 0.25), with: .color(Color(hex: 0xfbf6ea, opacity: 0.85)))
            var c = l; c.clip(to: Path(roundedRect: glass.insetBy(dx: 3, dy: 3), cornerRadius: jw * 0.2))
            let lv = jarShown / 6 * (jh - 6), top = j.y - 3 - lv + sin(clock.T * 3) * 1.5
            c.fill(Path(CGRect(x: glass.minX, y: top, width: jw, height: lv + 6)), with: .color(Color(hex: 0xf2a93a)))
            c.fill(Path(CGRect(x: glass.minX, y: top, width: jw, height: 4)), with: .color(Color(hex: 0xffd772)))
            l.fill(Path(roundedRect: CGRect(x: j.x - jw * 0.56, y: j.y - jh - jw * 0.12, width: jw * 1.12, height: jw * 0.24), cornerRadius: jw * 0.08), with: .color(.coral))
            l.fill(ellipsePath(j.x - jw * 0.22, j.y - jh * 0.6, jw * 0.07, jh * 0.2), with: .color(.white.opacity(0.6)))
        }
        // 꽃: 꽃가루가 있으면 봉오리, 벌이 지나가면 활짝
        for (i, f) in flowers.enumerated() {
            let d = ctx.pen(f.fx * W, f.fy * H, k: k), sw = sin(clock.T * 1.5 + Double(i)) * 0.06, o = 0.35 + f.open * 0.65 + (f.pop < 0.4 ? sin(f.pop / 0.4 * .pi) * 0.3 : 0)
            Backdrops.shadow(ctx, f.fx * W, f.fy * H, k * 0.5)
            d.l([(0, 0), (sw * 0.5, -0.7), (sw, -1.3)], Color(hex: 0x4fa873), 0.1); d.e(0.25, -0.5, 0.26, 0.11, Color(hex: 0x5fbf7a), -0.5); d.e(-0.25, -0.75, 0.26, 0.11, Color(hex: 0x5fbf7a), 0.5)
            for n in 0..<6 { let b = Double(n) * .pi / 3 + clock.T * 0.3 * f.open; d.e(sw + cos(b) * 0.36 * o, -1.3 + sin(b) * 0.36 * o, 0.3 * o, 0.19 * o, f.c, b) }
            d.e(sw, -1.3, 0.2, 0.2, .mustard)
            if f.pollen { for n in 0..<3 { let b = Double(n) * TAU / 3 + clock.T; d.e(sw + cos(b) * 0.09, -1.3 + sin(b) * 0.09, 0.05, 0.05, Color(hex: 0xfff3b0)) } }
        }
        // 그은 길: 벌 뒤쪽은 지워진다
        if path.count > 1 {
            var line = Path(); line.move(to: flying ? bee : path[0])
            for q in path[(flying ? seg + 1 : 1)...] { line.addLine(to: q) }
            ctx.stroke(line, with: .color(.white.opacity(0.85)), style: StrokeStyle(lineWidth: u * 0.014, lineCap: .round, lineJoin: .round, dash: [u * 0.005, u * 0.032], dashPhase: flying ? 0 : -clock.T * 20))
            if let e = path.last, !flying { ctx.fill(ellipsePath(e.x, e.y, u * 0.02, u * 0.02), with: .color(Color.mustard.opacity(0.8))) }
        }
        // 벌: 꽃가루를 실을수록 통통해진다
        let bk = u * 0.055 * (1 + Double(load) * 0.05), bob = flying ? 0 : sin(clock.T * 4) * k * 0.15
        let tilt = wig < 0.4 ? sin(wig * 40) * 0.25 * (1 - wig / 0.4) : 0
        var g = ctx; g.translateBy(x: bee.x, y: bee.y + bob); g.rotate(by: .radians(tilt))
        g.thing(.bee, 0, bk * 0.55, k: bk, t: clock.T, flip: right, shadow: false)
        for n in 0..<load { g.fill(ellipsePath((Double(n % 3) - 1) * bk * 0.3, bk * (0.42 + Double(n / 3) * 0.26), bk * 0.15, bk * 0.15), with: .color(Color(hex: 0xffd23a))) }
        sparks.draw(ctx)
    }
}

extension Play {
    static let beepath = Play(id: "beepath", name: "꿀벌 길", hint: "줄을 그어 꿀벌이 날아갈 길을 만들어요.", make: { BeePathPlay() }) { g, t in
        var line = Path()
        for i in 0...24 { let a = Double(i) / 24 * TAU, p = CGPoint(x: 50 + cos(a) * 26, y: 44 + sin(a * 2) * 14); if i == 0 { line.move(to: p) } else { line.addLine(to: p) } }
        g.stroke(line, with: .color(.white), style: StrokeStyle(lineWidth: 2.5, lineCap: .round, dash: [1, 6]))
        g.thing(.flower, 30, 86, k: 12, t: t, shadow: false)
        g.thing(.bee, 50 + cos(t * 1.5) * 26, 50 + sin(t * 3) * 14, k: 10, t: t, flip: sin(t * 1.5) < 0, shadow: false)
    }
}
