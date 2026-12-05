import SwiftUI

/// 낚시: 바다를 옆에서 본 그림. 배 위의 곰이 낚싯대를 들고 있다. 아래로 끌면 낚싯줄이 손가락 깊이까지 내려가고(줄이 흔들린다),
/// 깊이마다 다른 물고기가 헤엄친다(깊을수록 크고 별나다). 자석 바늘이 닿으면 덥석 물고 당긴다.
/// 위로 끌어 올리면 파닥거리며 양동이로 들어간다. 가끔 헌 장화나 보물 상자가 걸린다. 다섯을 잡으면 모두 바다로 뛰어 돌아간다.
final class FishingPlay: ToyModel {
    private struct Fish { var kind: Int; var lane: Int; var x: Double; var dir: Double; var speed: Double; var wait = 0.0; var seed: Double }
    private struct Fly { var kind: Int; var x0: Double, y0: Double, x1: Double, y1: Double; var t: Double; var out: Bool }

    private static let kinds: [K] = [.fish, .turtle, .jellyfish, .octopus, .whale, .rock, .chest]   // 5는 장화(따로 그린다)
    private static let scale = [0.85, 1.0, 1.1, 1.3, 1.8, 1.0, 1.0]
    private static let mid = [0.5, 0.4, 0.45, 0.65, 0.62, 0.5, 0.6]                                // 발밑에서 몸 가운데까지
    private var clock = Clock(), sparks = Sparks()
    private var W = 0.0, H = 0.0
    private var u: Double { min(W, H) }
    private var fish: [Fish] = [], flies: [Fly] = [], bucket: [Int] = []
    private var fingers: [Int: (x: Double, y: Double)] = [:]
    private var hookX = 0.0, hookY = 0.0, hookT = 0.0, hooked: Int?, bite = 9.0, reel = 0.0
    private var doneT = -1.0

    private var sy: Double { H * 0.3 }                              // 물 높이
    private var bk: Double { min(u * 0.06, H * 0.055) }
    private var bob: Double { sin(clock.T * 1.5) * 3 }
    private var bx: Double { W * 0.4 }
    private var deck: Double { sy - bk * 0.5 + bob }
    private var tip: (x: Double, y: Double) { (bx + bk * 3.6, deck - bk * 3.0) }
    private var pail: (x: Double, y: Double) { (bx + bk * 1.6, deck) }
    private func laneY(_ l: Int) -> Double { sy + (H - sy) * (0.22 + 0.165 * Double(l)) }
    private func size(_ kind: Int) -> Double { u * 0.05 * Self.scale[kind] }

    func tick(_ date: Date, _ size: CGSize) {
        W = size.width; H = size.height
        if fish.isEmpty {
            fish = [0, 1, 2, 3, 4, 0].enumerated().map { Fish(kind: $1, lane: $1, x: Double.random(in: 0...W), dir: $0 % 2 == 0 ? 1 : -1, speed: Double.random(in: 30...58), seed: Double($0) * 1.7) }
            hookX = tip.x; hookY = sy + 40; hookT = hookY
        }
        let dt = clock.step(date), T = clock.T
        sparks.tick(dt); bite += dt
        for i in fish.indices {
            if fish[i].wait > 0 {   // 잡혀 간 자리에 새 친구(가끔 장화·보물 상자)가 온다
                fish[i].wait -= dt
                if fish[i].wait <= 0 {
                    fish[i].dir = Bool.random() ? 1 : -1; fish[i].x = fish[i].dir > 0 ? -70 : W + 70
                    fish[i].kind = fish[i].lane >= 2 && Double.random(in: 0...1) < 0.28 ? Int.random(in: 5...6) : fish[i].lane
                }
                continue
            }
            fish[i].x += fish[i].dir * fish[i].speed * (fish[i].kind >= 5 ? 0.5 : 1) * dt
            if fish[i].x > W + 80 { fish[i].dir = -1 } else if fish[i].x < -80 { fish[i].dir = 1 }
            let k = self.size(fish[i].kind)
            if hooked == nil, doneT < 0, hypot(fish[i].x - hookX, laneY(fish[i].lane) - hookY) < max(30, k * 0.9) {   // 덥석
                hooked = fish[i].kind; fish[i].wait = 2.5; bite = 0
                S.pluck(PENTA[2], 0.7); S.splash(0.15); Haptic.buzz(10)
                for _ in 0..<4 { sparks.add(2, hookX + Double.random(in: -14...14), hookY, vy: -60, life: 1) }
            }
        }
        // 낚싯바늘: 손가락을 따라가고, 문 친구가 잡아당긴다
        if let f = fingers.values.first { hookX += (clamp(f.x, 20, W - 20) - hookX) * min(1, dt * 3) }
        hookY += (hookT - hookY) * min(1, dt * 7)
        if hooked != nil {
            hookY += sin(T * 22) * 1.4; hookX += sin(T * 13) * 1.0
            if Int(T * 3) != Int((T - dt) * 3) { Haptic.buzz(5); S.tick(1) }
        }
        if let k = hooked, hookY < sy + 26 {   // 물 밖으로: 양동이로 날아간다
            hooked = nil
            flies.append(Fly(kind: k, x0: hookX, y0: hookY, x1: pail.x, y1: pail.y - bk * 0.9, t: 0, out: false))
            S.splash(0.4); Haptic.buzz(8)
            for j in 0..<6 { sparks.add(3, hookX, sy, vx: Double(j - 3) * 40, vy: -220, life: 0.7, c: .white) }
        }
        for i in flies.indices {
            let before = flies[i].t
            flies[i].t += dt
            guard before < 0.6, flies[i].t >= 0.6 else { continue }
            if flies[i].out { S.splash(0.3); for j in 0..<5 { sparks.add(3, flies[i].x1, sy, vx: Double(j - 2) * 40, vy: -180, life: 0.6, c: .white) } }
            else {
                bucket.append(flies[i].kind)
                Cheer.good(bucket.count); S.drop(PENTA[bucket.count + 2], 0.5)
                if bucket.count == 5 { doneT = 0; Cheer.win(&sparks, pail.x, pail.y - bk * 2) }
            }
        }
        flies.removeAll { $0.t >= 0.6 }
        if doneT >= 0 {
            doneT += dt
            if doneT > 1, !bucket.isEmpty {   // 다 같이 바다로 풍덩
                for (i, k) in bucket.enumerated() { flies.append(Fly(kind: k, x0: pail.x, y0: pail.y - bk, x1: W * Double.random(in: 0.1...0.9), y1: sy + 16, t: -Double(i) * 0.18, out: true)) }
                bucket = []
            }
            if doneT > 3.2 { doneT = -1; for i in fish.indices { fish[i].speed = Double.random(in: 30...58); if fish[i].kind >= 5 { fish[i].kind = fish[i].lane } } }
        }
    }

    // MARK: 그리기
    /// 몸 가운데가 (x, y)에 오도록 그린다
    private func creature(_ ctx: GraphicsContext, _ kind: Int, _ x: Double, _ y: Double, k: Double, rot: Double = 0, flip: Bool = false, open: Bool = false) {
        var g = ctx
        g.translateBy(x: x, y: y); g.rotate(by: .radians(rot)); g.scaleBy(x: flip ? -1 : 1, y: 1); g.translateBy(x: 0, y: Self.mid[kind] * k)
        let T = clock.T
        g.volume(CGRect(x: -k * 1.7, y: -k * 2, width: k * 3.4, height: k * 2.4)) { l in
            guard kind == 5 else { Things.draw(l, Self.kinds[kind], k: k, a: 0, on: open, t: T + Double(kind)); return }
            let d = Pen(g: l, k: k), brown = Color(hex: 0x8a6a4a)
            d.r(-0.4, -1.1, 0.62, 0.95, 0.12, brown); d.r(-0.4, -0.52, 1.2, 0.44, 0.2, brown); d.r(-0.45, -0.14, 1.3, 0.14, 0.05, .ink)
            for y in [-0.9, -0.7] { d.l([(-0.25, y), (0.08, y)], .cream, 0.05) }
        }
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0, !fish.isEmpty else { return }
        let T = clock.T, full = CGRect(x: -BLEED, y: -BLEED, width: W + BLEED * 2, height: H + BLEED * 2)
        ctx.fill(Path(full), with: .color(Color(hex: 0xcfeaf5)))
        ctx.fill(ellipsePath(W * 0.86, sy * 0.6, u * 0.05, u * 0.05), with: .color(.mustard))
        ctx.fill(Path(CGRect(x: -BLEED, y: sy, width: W + BLEED * 2, height: H - sy + BLEED)), with: .linearGradient(
            Gradient(colors: [Color(hex: 0x7cc8e0), Color(hex: 0x2f6fa8)]), startPoint: CGPoint(x: 0, y: sy), endPoint: CGPoint(x: 0, y: H)))
        ctx.fill(ellipsePath(W / 2, H + BLEED * 0.5, W + BLEED, BLEED * 0.5 + H * 0.05), with: .color(Color(hex: 0xe8cf9a)))
        ctx.thing(.coral, W * 0.1, H * 0.99, k: u * 0.05, t: T, shadow: false); ctx.thing(.shell, W * 0.86, H * 0.99, k: u * 0.035, t: T, shadow: false)
        // 물고기
        for f in fish where f.wait <= 0 {
            creature(ctx, f.kind, f.x, laneY(f.lane) + sin(T * 1.2 + f.seed) * 6, k: size(f.kind), rot: f.kind >= 5 ? sin(T + f.seed) * 0.2 : 0, flip: f.dir > 0)
        }
        // 배, 곰, 양동이
        let d = ctx.pen(bx, deck, k: bk), p = pail
        ctx.thing(.bear, bx - bk * 1.2, deck, k: bk, t: T, a: bite < 0.5 ? bite * 2 : 0, shadow: false)
        for (i, k) in bucket.enumerated() { creature(ctx, k, p.x + (Double(i) - 2) * bk * 0.22, p.y - bk * (1.0 + Double(i % 2) * 0.25) - abs(sin(T * 5 + Double(i))) * 3, k: bk * 0.42, rot: sin(T * 6 + Double(i)) * 0.3, open: true) }
        ctx.volume(CGRect(x: bx - bk * 3, y: deck - bk, width: bk * 6, height: bk * 2)) { l in
            var q = l
            q.translateBy(x: bx, y: deck)
            let b = Pen(g: q, k: bk)
            b.p([(-3.0, 0), (3.0, 0), (2.3, 0.95), (-2.3, 0.95)], .coral); b.r(-2.95, 0, 5.9, 0.22, 0.05, .cream)
            b.p([(1.1, -1.0), (2.1, -1.0), (1.95, 0), (1.25, 0)], Color(hex: 0x9fb4c4)); b.r(1.05, -1.05, 1.1, 0.16, 0.06, Color(hex: 0x7f94a4))
        }
        d.l([(-0.75, -0.75), ((tip.x - bx) / bk, (tip.y - deck) / bk)], .walnut, 0.09)
        // 물결(배 밑을 살짝 덮는다)
        var wave = Path()
        wave.move(to: CGPoint(x: -BLEED, y: sy + 30))
        for j in 0...40 { let x = -BLEED + (W + BLEED * 2) * Double(j) / 40; wave.addLine(to: CGPoint(x: x, y: sy + sin(x * 0.03 + T * 2) * 3)) }
        wave.addLine(to: CGPoint(x: W + BLEED, y: sy + 30))
        ctx.fill(wave, with: .color(Color(hex: 0x7cc8e0, opacity: 0.75)))
        // 낚싯줄과 자석 바늘
        var line = Path()
        line.move(to: CGPoint(x: tip.x, y: tip.y))
        line.addQuadCurve(to: CGPoint(x: hookX, y: hookY - 8), control: CGPoint(x: (tip.x + hookX) / 2 + sin(T * 2) * 10, y: (tip.y + hookY) / 2 + 20))
        ctx.stroke(line, with: .color(.white.opacity(0.9)), lineWidth: 1.8)
        if let k = hooked {
            let headUp = k == 0 || k == 1 || k == 4
            creature(ctx, k, hookX, hookY + size(k) * 0.55, k: size(k), rot: (headUp ? Double.pi / 2 : 0) + sin(T * 14) * 0.3, open: true)
        }
        let m = ctx.pen(hookX, hookY, k: 11)
        m.l([(-0.5, -0.5), (-0.5, 0.1), (-0.25, 0.45), (0.25, 0.45), (0.5, 0.1), (0.5, -0.5)], .coral, 0.32)
        for s in [-1.0, 1.0] { m.r(s * 0.5 - 0.17, -0.8, 0.34, 0.3, 0.05, Color(hex: 0xcfd6da)) }
        for f in flies {   // 날아가는 중
            let e = clamp(f.t / 0.6, 0, 1)
            creature(ctx, f.kind, f.x0 + (f.x1 - f.x0) * e, f.y0 + (f.y1 - f.y0) * e - sin(e * .pi) * u * 0.22, k: size(f.kind) * (f.out ? 0.5 + e * 0.5 : 1 - e * 0.5), rot: e * TAU, open: true)
        }
        sparks.draw(ctx)
    }

    // MARK: 손
    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        let x = Double(p.x), y = Double(p.y)
        switch phase {
        case .began:
            fingers[id] = (x, y); hookT = clamp(y, sy + 10, H - 24)
            S.drop(PENTA[3], 0.3); Haptic.buzz(4)
            for _ in 0..<3 { sparks.add(2, hookX + Double.random(in: -10...10), max(hookY, sy + 8), vy: -50, life: 0.9) }
        case .moved:
            guard let f = fingers[id] else { return }
            reel += abs(y - f.y)
            if reel > 28 { reel = 0; S.tick(y < f.y ? 4 : 0); if hooked != nil { Haptic.buzz(4) } }   // 릴 감는 소리
            fingers[id] = (x, y); hookT = clamp(y, sy + 10, H - 24)
        case .ended:
            fingers[id] = nil
        }
    }
}

extension Play {
    static let fishing = Play(id: "fishing", name: "낚시", hint: "아래로 끌어 낚싯줄을 내리고 위로 끌어 올려요.", make: { FishingPlay() }) { g, t in
        let d = g.pen(50, 84, k: 20), y = -0.3 + sin(t * 1.5) * 0.25
        d.e(0, -0.3, 2.0, 0.5, .sky)
        d.l([(-1.3, -2.6), (0.6, -3.0), (0.6, y - 0.9)], .walnut, 0.08)
        g.thing(.fish, 62, 84 + (y - 0.1) * 20, k: 13, t: t, shadow: false)
    }
}
