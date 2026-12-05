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
    private var clock = Clock(), sparks = Sparks(), bear = QeFriend(.bear, hat: 1, tint: .coral)
    private var W = 0.0, H = 0.0
    private var u: Double { Qe.unit(W, H) }
    private var wide: Bool { W > H * 1.1 }
    private var gullX = -200.0, gullHop = 9.0, pailT = 9.0, sunT = 9.0, weed = 9.0
    private var fish: [Fish] = [], flies: [Fly] = [], bucket: [Int] = []
    private var fingers: [Int: (x: Double, y: Double)] = [:]
    private var hookX = 0.0, hookY = 0.0, hookT = 0.0, hooked: Int?, bite = 9.0, reel = 0.0
    private var doneT = -1.0

    private var sy: Double { H * (wide ? 0.36 : 0.3) }              // 물 높이
    private var bk: Double { min(u * 0.1, H * (wide ? 0.085 : 0.07), 58) }
    private var bob: Double { sin(clock.T * 1.5) * 3 }
    private var rock: Double { sin(clock.T * 1.5 + 0.9) * 0.025 + (bite < 0.6 ? sin(bite * 20) * 0.05 * (1 - bite / 0.6) : 0) }
    private var bx: Double { W / 2 - min(W * 0.1, bk * 1.2) }
    private var deck: Double { sy - bk * 0.5 + bob }
    /// 배 위의 자리(배 가운데 기준, bk의 배수)를 화면 자리로: 배가 흔들리는 만큼 돈다
    private func onBoat(_ x: Double, _ y: Double) -> (x: Double, y: Double) { let r = rock; return (bx + (x * cos(r) - y * sin(r)) * bk, deck + (x * sin(r) + y * cos(r)) * bk) }
    private var tip: (x: Double, y: Double) { onBoat(3.5, -3.3 + (hooked != nil ? 0.35 : 0)) }
    private var pail: (x: Double, y: Double) { onBoat(1.55, 0) }
    private func laneY(_ l: Int) -> Double { sy + (H - sy) * (0.2 + 0.158 * Double(l)) }
    private func size(_ kind: Int) -> Double { u * 0.056 * Self.scale[kind] }

    func tick(_ date: Date, _ size: CGSize) {
        W = size.width; H = size.height
        if fish.isEmpty {
            let lanes = Qe.pad(W, H) ? [0, 1, 2, 3, 4, 0, 1, 2, 3] : [0, 1, 2, 3, 4, 0]                              // 큰 바다에는 물고기도 더 많이
            fish = lanes.enumerated().map { Fish(kind: $1, lane: $1, x: Double.random(in: 0...W), dir: $0 % 2 == 0 ? 1 : -1, speed: Double.random(in: 30...58), seed: Double($0) * 1.7) }
            hookX = tip.x; hookY = sy + 40; hookT = hookY
            if Qe.demo == 1 { hooked = 1; hookX = W * 0.62; hookY = sy + (H - sy) * 0.42; hookT = hookY; fingers[-9] = (hookX, hookY); bucket = [0, 2] }   // (확인용) 문 채로 끌어올리는 중
            if Qe.demo == 2 { bucket = [0, 1, 2, 3, 0]; doneT = 0.3; bear.cheer() }                                                                  // 다섯을 잡은 뒤
        }
        let dt = clock.step(date), T = clock.T
        sparks.tick(dt); bite += dt; bear.tick(dt); gullHop += dt; pailT += dt; sunT += dt; weed += dt
        gullX += 26 * dt; if gullX > W + 260 { gullX = -260 }
        bear.watch(hookX, hookY, from: onBoat(-1.15, 0.4).x, onBoat(-1.15, 0.4).y, k: bk)
        if Int(T * 0.9) != Int((T - dt) * 0.9) { sparks.add(2, Double.random(in: 0...W), H - Double.random(in: 10...60), vx: 0, vy: -38, life: 2.6, size: Double.random(in: 0.5...1.1)) }   // 바닥에서 올라오는 공기 방울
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
                hooked = fish[i].kind; fish[i].wait = 2.5; bite = 0; bear.gasp()
                S.pluck(PENTA[2], 0.7); S.splash(0.15); Haptic.buzz(10)
                for _ in 0..<4 { sparks.add(2, hookX + Double.random(in: -14...14), hookY, vy: -60, life: 1) }
            }
        }
        // 낚싯바늘: 손가락을 따라가고, 문 친구가 잡아당긴다
        if let f = fingers.values.first { hookX += (clamp(f.x, 20, W - 20) - hookX) * min(1, dt * 3) }
        hookY += (hookT - hookY) * min(1, dt * 7)
        if hooked != nil {
            hookY += sin(T * 22) * 1.4; hookX += sin(T * 13) * 1.0
            if Int(T * 3) != Int((T - dt) * 3) { Haptic.buzz(5); S.tick(1); sparks.add(2, hookX + Double.random(in: -10...10), hookY, vy: -50, life: 0.8, size: 0.7) }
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
                bucket.append(flies[i].kind); pailT = 0; bear.cheer()
                Cheer.good(bucket.count); S.drop(PENTA[bucket.count + 2], 0.5)
                for j in 0..<5 { sparks.add(3, pail.x + Double(j - 2) * 6, pail.y - bk, vx: Double(j - 2) * 34, vy: -150, life: 0.5, c: .white, size: 0.7) }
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

    private var sunAt: (x: Double, y: Double) { (W * 0.87, wide ? H * 0.14 : H * 0.115) }
    /// 하늘과 바다: 해, 구름, 먼 섬, 깊이에 따라 짙어지는 물, 모래 바닥의 물풀과 조개
    private func drawSea(_ ctx: GraphicsContext) {
        let T = clock.T, q = clamp(u * 0.1, 38, 60)
        Qe.sky(ctx, W, H, 0xbfe6f5, 0xe9f6fb, to: sy)
        Qe.sun(ctx, sunAt.x, sunAt.y, q * 0.56 * (1 + Qe.squash(sunT, amp: 0.1)), t: T)
        Qe.cloud(ctx, (W * 0.22 + T * 6).truncatingRemainder(dividingBy: W + 300) - 150, sy * 0.5, q * 0.62)
        Qe.cloud(ctx, (W * 0.8 + T * 4).truncatingRemainder(dividingBy: W + 300) - 150, sy * 0.74, q * 0.42, o: 0.8)
        // 먼 섬: 야자수와 등대
        let ix = wide ? W * 0.14 : W * 0.13, ik = q * 0.5
        ctx.fill(ellipsePath(ix, sy + ik * 0.2, ik * 2.5, ik * 0.85), with: .color(Color(hex: 0xf2dca4)))
        ctx.fill(ellipsePath(ix - ik * 0.3, sy + ik * 0.1, ik * 1.6, ik * 0.75), with: .color(Color(hex: 0x9fd8ac)))
        ctx.thing(.palm, ix - ik * 0.7, sy - ik * 0.35, k: ik * 0.95, t: T, shadow: false)
        if wide || Qe.pad(W, H) { ctx.thing(.lighthouse, W * 0.93, sy + 4, k: ik * 0.9, t: T, shadow: false) }
        // 갈매기: 천천히 가로질러 난다(누르면 끼룩)
        let gy = sy * (wide ? 0.3 : 0.36) + sin(T * 1.3) * 6 - (gullHop < 0.6 ? sin(gullHop / 0.6 * .pi) * 16 : 0)
        ctx.thing(.bird, gullX, gy, k: q * 0.4, t: T, a: gullHop < 0.6 ? gullHop / 0.6 : 0, flip: true, shadow: false)
        // 물: 얕은 데서 깊은 데로 세 겹
        ctx.fill(Path(CGRect(x: -BLEED, y: sy, width: W + BLEED * 2, height: H - sy + BLEED)), with: .linearGradient(
            Gradient(colors: [Color(hex: 0x86d0e6), Color(hex: 0x4c9ccc), Color(hex: 0x2f6fa8)]), startPoint: CGPoint(x: 0, y: sy), endPoint: CGPoint(x: 0, y: H)))
        for (i, f) in [0.36, 0.68].enumerated() {
            var band = Path(); let y = sy + (H - sy) * f
            band.move(to: CGPoint(x: -BLEED, y: H + BLEED)); var x = -BLEED
            while x <= W + BLEED + 20 { band.addLine(to: CGPoint(x: x, y: y + sin(x * 0.012 + T * 0.5 + Double(i) * 2) * 9)); x += 20 }
            band.addLine(to: CGPoint(x: W + BLEED, y: H + BLEED)); band.closeSubpath()
            ctx.fill(band, with: .color(Color(hex: 0x1f4f86, opacity: 0.13)))
        }
        for i in 0..<4 {                                                      // 물속으로 드는 빛줄기
            let f = Double(i), x = W * (0.12 + 0.26 * f) + sin(T * 0.4 + f) * 18
            var ray = Path()
            ray.move(to: CGPoint(x: x, y: sy)); ray.addLine(to: CGPoint(x: x + q * 0.7, y: sy)); ray.addLine(to: CGPoint(x: x + q * 0.2 - q * 1.6, y: H)); ray.addLine(to: CGPoint(x: x - q * 2.6, y: H)); ray.closeSubpath()
            ctx.fill(ray, with: .linearGradient(Gradient(colors: [.white.opacity(0.13), .white.opacity(0)]), startPoint: CGPoint(x: 0, y: sy), endPoint: CGPoint(x: 0, y: sy + (H - sy) * 0.8)))
        }
        for i in 0..<9 {                                                      // 멀리 지나가는 작은 물고기 떼
            let f = Double(i), x = (W * 1.3 - (T * 14 + f * 23 + Double(i / 3) * W * 0.5).truncatingRemainder(dividingBy: W * 1.6)), y = sy + (H - sy) * (0.3 + 0.2 * Double(i / 3)) + sin(f * 2.1) * 12 + sin(T + f) * 3
            let d = ctx.pen(x, y, k: q * 0.16)
            d.e(0, 0, 1, 0.5, Color(hex: 0x1f4f86, opacity: 0.2)); d.p([(0.8, 0), (1.5, -0.5), (1.5, 0.5)], Color(hex: 0x1f4f86, opacity: 0.2))
        }
        // 모래 바닥
        let by = H - min(H * 0.045, 40)
        Qe.hill(ctx, W, H, y: by, amp: q * 0.16, len: W * 0.21, phase: 1, Color(hex: 0xf0d9a4), Color(hex: 0xe0c487))
        let sway = sin(T * 1.2) * 0.25 + (weed < 0.8 ? sin(weed * 16) * 0.5 * (1 - weed / 0.8) : 0)
        for (i, fxp) in [0.06, 0.24, 0.5, 0.72, 0.93].enumerated() {              // 물풀
            let x = W * fxp, k = q * (0.5 + 0.12 * Double(i % 3)), base = Qe.hillY(x, y: by, amp: q * 0.16, len: W * 0.21, phase: 1) + 6
            for (j, dx) in [-0.35, 0.0, 0.35].enumerated() {
                var p = Path(); let h = k * (1.7 + Double(j % 2) * 0.7), bend = (sway + sin(T * 0.9 + Double(i + j)) * 0.12) * h * 0.4
                p.move(to: CGPoint(x: x + dx * k, y: base)); p.addQuadCurve(to: CGPoint(x: x + dx * k + bend, y: base - h), control: CGPoint(x: x + dx * k - bend * 0.4, y: base - h * 0.55))
                ctx.stroke(p, with: .color(Color(hex: j == 1 ? 0x3fa08c : 0x4fb8a0, opacity: 0.9)), style: StrokeStyle(lineWidth: k * 0.22, lineCap: .round))
            }
        }
        ctx.thing(.coral, W * 0.15, by + q * 0.25, k: q * 0.56, t: T, shadow: false); ctx.thing(.shell, W * 0.82, by + q * 0.3, k: q * 0.36, t: T, shadow: false)
        ctx.thing(.starfish, W * 0.38, by + q * 0.34, k: q * 0.3, t: T, shadow: false); ctx.thing(.rock, W * 0.63, by + q * 0.32, k: q * 0.42, t: T, shadow: false)
    }

    /// 배와 곰, 양동이, 낚싯대(배와 함께 살랑살랑 흔들린다)
    private func drawBoat(_ ctx: GraphicsContext) {
        let T = clock.T, bk = self.bk
        var g = ctx
        g.translateBy(x: bx, y: deck); g.rotate(by: .radians(rock))
        // 양동이 속 친구들이 고개를 내민다
        for (i, k) in bucket.enumerated() {
            let peek = min(1, pailT * 4) * (i == bucket.count - 1 ? 1 : 1)
            creature(g, k, bk * (1.55 + (Double(i) - 2) * 0.2), -bk * (0.85 + Double(i % 2) * 0.22) * peek - abs(sin(T * 5 + Double(i))) * 3, k: bk * 0.4, rot: sin(T * 6 + Double(i)) * 0.3, open: true)
        }
        // 곰: 물면 뒤로 버티고, 잡으면 만세
        let pull = hooked != nil, cheer = bear.joy < 1.1
        bear.draw(g, -bk * 1.15, bk * 0.4, k: bk, armL: cheer ? 2.6 : 0.5, armR: cheer ? 2.6 : (pull ? 2.15 + sin(T * 22) * 0.06 : 1.9), lean: pull ? -0.1 : 0, shadow: false, feet: false)
        let hand = bear.hand(1, raise: cheer ? 2.6 : (pull ? 2.15 : 1.9), at: -bk * 1.15, bk * 0.4, k: bk)
        // 낚싯대(물면 휜다)
        var rod = Path(); let tipL = CGPoint(x: bk * 3.5, y: bk * (-3.3 + (pull ? 0.35 : 0)))
        rod.move(to: CGPoint(x: hand.x - bk * 0.25, y: hand.y + bk * 0.2))
        rod.addQuadCurve(to: tipL, control: CGPoint(x: hand.x + (tipL.x - hand.x) * 0.55, y: hand.y + (tipL.y - hand.y) * (pull ? 0.95 : 0.6) - bk * 0.2))
        g.stroke(rod, with: .color(Color(hex: 0x8a6238)), style: StrokeStyle(lineWidth: max(4, bk * 0.11), lineCap: .round))
        g.fill(ellipsePath(hand.x - bk * 0.02, hand.y + bk * 0.1, bk * 0.17, bk * 0.17), with: .color(.coral)); g.fill(ellipsePath(hand.x, hand.y, bk * 0.2, bk * 0.18), with: .color(Color(hex: 0x8a5c38)))   // 릴과 손
        // 양동이
        let sq = Qe.squash(pailT, amp: 0.14)
        var pl = g; pl.translateBy(x: bk * 1.55, y: 0); pl.scaleBy(x: 1 + sq, y: 1 - sq)
        let pd = Pen(g: pl, k: bk)
        pd.p([(-0.52, -1.0), (0.52, -1.0), (0.4, 0), (-0.4, 0)], Color(hex: 0xa9bccb)); pd.p([(0.15, -1.0), (0.52, -1.0), (0.4, 0), (0.1, 0)], .black.opacity(0.08))
        pd.r(-0.58, -1.08, 1.16, 0.18, 0.07, Color(hex: 0x8498a8)); pd.r(-0.4, -0.72, 0.12, 0.5, 0.06, .white.opacity(0.4))
        // 배: 두 겹으로 칠한 나무배
        let b = Pen(g: g, k: bk)
        var hull = Path()
        hull.move(to: CGPoint(x: -3.15 * bk, y: -0.08 * bk)); hull.addLine(to: CGPoint(x: 3.3 * bk, y: -0.08 * bk))
        hull.addQuadCurve(to: CGPoint(x: 2.2 * bk, y: 1.0 * bk), control: CGPoint(x: 3.05 * bk, y: 0.8 * bk)); hull.addLine(to: CGPoint(x: -2.2 * bk, y: 1.0 * bk))
        hull.addQuadCurve(to: CGPoint(x: -3.15 * bk, y: -0.08 * bk), control: CGPoint(x: -2.95 * bk, y: 0.8 * bk)); hull.closeSubpath()
        g.fill(hull, with: .color(.coral))
        var hc = g; hc.clip(to: hull)
        hc.fill(Path(CGRect(x: -4 * bk, y: 0.42 * bk, width: 8 * bk, height: bk)), with: .color(Color(hex: 0xc94a36)))
        hc.fill(Path(CGRect(x: -4 * bk, y: 0.26 * bk, width: 8 * bk, height: 0.13 * bk)), with: .color(.cream))
        b.r(-3.25, -0.2, 6.65, 0.26, 0.13, .cream); b.r(-3.25, -0.2, 6.65, 0.09, 0.04, .white.opacity(0.6))
        for x in [-2.2, 0.2, 2.4] { b.e(x, 0.02, 0.06, 0.06, Color(hex: 0xb58a58)) }
        b.l([(-2.75, -0.15), (-2.75, -2.0)], Color(hex: 0x8a6238), 0.09)                                               // 깃대와 깃발
        b.p([(-2.75, -2.0), (-1.95, -1.78 + sin(T * 4) * 0.06), (-2.75, -1.5)], .mustard)
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0, !fish.isEmpty else { return }
        let T = clock.T
        drawSea(ctx)
        // 물고기(바늘이 가까우면 그쪽을 본다)
        for f in fish where f.wait <= 0 {
            let y = laneY(f.lane) + sin(T * 1.2 + f.seed) * 6, near = hooked == nil && hypot(f.x - hookX, y - hookY) < size(f.kind) * 3
            creature(ctx, f.kind, f.x, y, k: size(f.kind) * (near ? 1.08 : 1), rot: f.kind >= 5 ? sin(T + f.seed) * 0.2 : sin(T * 3 + f.seed) * 0.04, flip: f.dir > 0, open: near)
        }
        drawBoat(ctx)
        // 물결 두 겹(배 밑을 살짝 덮는다)과 물비늘
        for (i, o) in [(0, 0.5), (1, 0.8)] {
            var wave = Path(); let ph = Double(i) * 1.7, yy = sy + Double(i) * 4
            wave.move(to: CGPoint(x: -BLEED, y: yy + 34))
            var x = -BLEED
            while x <= W + BLEED + 16 { wave.addLine(to: CGPoint(x: x, y: yy + sin(x * 0.03 + T * (2 - Double(i) * 0.6) + ph) * 3.5)); x += 16 }
            wave.addLine(to: CGPoint(x: W + BLEED, y: yy + 34))
            ctx.fill(wave, with: .linearGradient(Gradient(colors: [Color(hex: 0x9adcf0, opacity: o), Color(hex: 0x86d0e6, opacity: 0)]), startPoint: CGPoint(x: 0, y: yy), endPoint: CGPoint(x: 0, y: yy + 34)))
        }
        for i in 0..<6 { let f = Double(i); ctx.fill(Path(roundedRect: CGRect(x: (W * (0.1 + 0.19 * f) + T * 9).truncatingRemainder(dividingBy: W + 60) - 30, y: sy + 9 + Double(i % 2) * 8, width: 26 + f * 3, height: 3.5), cornerRadius: 1.75), with: .color(.white.opacity(0.5))) }
        // 낚싯줄과 자석 바늘
        let tp = tip
        var line = Path()
        line.move(to: CGPoint(x: tp.x, y: tp.y))
        line.addQuadCurve(to: CGPoint(x: hookX, y: hookY - 10), control: CGPoint(x: (tp.x + hookX) / 2 + sin(T * 2) * (hooked != nil ? 3 : 10), y: (tp.y + hookY) / 2 + (hooked != nil ? 0 : 22)))
        ctx.stroke(line, with: .color(.white.opacity(0.95)), style: StrokeStyle(lineWidth: 2.6, lineCap: .round))
        if let k = hooked {
            let headUp = k == 0 || k == 1 || k == 4
            creature(ctx, k, hookX, hookY + size(k) * 0.55, k: size(k), rot: (headUp ? Double.pi / 2 : 0) + sin(T * 14) * 0.3, open: true)
        }
        let mk = clamp(u * 0.04, 15, 22), m = ctx.pen(hookX, hookY, k: mk)
        ctx.fill(ellipsePath(hookX, hookY - mk * 1.0, mk * 0.3, mk * 0.3), with: .color(.mustard))                      // 찌
        m.l([(-0.5, -0.5), (-0.5, 0.1), (-0.25, 0.45), (0.25, 0.45), (0.5, 0.1), (0.5, -0.5)], Color(hex: 0xc94a36), 0.4)
        m.l([(-0.5, -0.5), (-0.5, 0.1), (-0.25, 0.45), (0.25, 0.45), (0.5, 0.1), (0.5, -0.5)], .coral, 0.3)
        for s in [-1.0, 1.0] { m.r(s * 0.5 - 0.2, -0.86, 0.4, 0.34, 0.06, Color(hex: 0xdfe5e9)) }
        if hooked == nil, fingers.isEmpty, doneT < 0 { Qe.glow(ctx, hookX, hookY, mk * 2.2, .white, t: T, o: 0.35) }
        for f in flies where f.t >= 0 {   // 날아가는 중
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
            if y < sy - 4 {                                               // 물 위: 해·갈매기·곰이 대답한다
                let q = clamp(u * 0.1, 38, 60), b = onBoat(-1.15, -1.6)
                if hypot(x - b.x, y - b.y) < bk * 1.5 { bear.cheer(); S.boing(PENTA[5], 0.4); Haptic.buzz(5); sparks.hearts(x, y - 24, n: 1); return }
                if hypot(x - gullX, y - sy * 0.36) < q * 1.1 { gullHop = 0; S.glass(PENTA[9] * 2, 0.3); S.glass(PENTA[7] * 2, 0.25); Haptic.buzz(4); sparks.add(5, gullX, y - 24, vy: -50, life: 1); return }
                if hypot(x - sunAt.x, y - sunAt.y) < q * 1.1 { sunT = 0; S.bell(PENTA[8], 0.25); Haptic.buzz(4); sparks.burst(x, y, n: 8, kind: 0, speed: 130, colors: [.mustard, .white]); return }
            }
            if y > H - bk * 1.6 { weed = 0 }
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
    static let fishing = Play(id: "fishing", name: "낚시", hint: "아래로 끌어 낚싯줄을 내리고 위로 끌어 올려요.", make: { QeHost.make { FishingPlay() } }) { g, t in
        let bob = sin(t * 1.5) * 1.5, dip = (sin(t * 1.1) + 1) / 2                                       // 찌가 내려갔다 물고기를 달고 올라온다
        g.fill(ellipsePath(50, 78, 42, 13), with: .color(Color(hex: 0x4fa3dc))); g.fill(ellipsePath(46, 75, 30, 6), with: .color(.white.opacity(0.22)))
        let d = g.pen(40, 68 + bob, k: 11)
        d.e(-0.5, -1.55, 0.62, 0.55, Color(hex: 0xa9764a)); for s in [-1.0, 1.0] { d.e(-0.5 + s * 0.45, -2.0, 0.2, 0.2, Color(hex: 0xa9764a)) }   // 곰
        d.e(-0.5, -1.42, 0.28, 0.2, Color(hex: 0xe6c79c)); d.eyes(-0.5, -1.65, 0.22, 0.07); d.e(-0.5, -1.48, 0.08, 0.06, .ink)
        d.e(-0.5, -0.6, 0.62, 0.62, Color(hex: 0xa9764a))
        d.p([(-2.2, -0.3), (2.2, -0.3), (1.6, 0.55), (-1.6, 0.55)], .coral); d.r(-2.25, -0.4, 4.5, 0.24, 0.1, .cream)                              // 배
        d.l([(0.0, -0.9), (2.6, -3.0)], .walnut, 0.12)
        let hx = 40 + 2.6 * 11, hy = 68 + bob - 33.0, fy = 62 + dip * 22
        g.stroke(Path { $0.move(to: CGPoint(x: hx, y: hy)); $0.addLine(to: CGPoint(x: hx, y: fy - 6)) }, with: .color(.white), lineWidth: 1.6)
        g.thing(.fish, hx, fy + 4, k: 9, t: t, shadow: false)
    }
}
