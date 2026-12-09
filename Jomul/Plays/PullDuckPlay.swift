import SwiftUI

/// 끌고 다니는 오리: 바퀴 달린 나무 엄마 오리에 줄과 고리가 달려 있다. 고리를 끌면 줄이 팽팽해질 때부터 오리가 따라 구르고,
/// 바퀴가 도는 박자에 맞춰 고무 발이 딱-딱 바닥을 치고 고개가 까딱거린다. 새끼 오리 셋이 기차처럼 엄마가 지나간 길을 그대로 밟는다.
/// 손을 떼면 스르르 멈춰서 손가락 쪽을 돌아보며 꽥꽥 운다.
final class PullDuckPlay: ToyModel {
    private struct Duck { var x = 0.0, y = 0.0, dir = 1.0, wheel = 0.0, quack = 9.0, step = 0.0; var flip = N2.Spring(1), bob = N2.Spring(), hop = N2.Spring() }

    private var clock = Clock(), sparks = Sparks()
    private var W = 0.0, H = 0.0
    private var ducks: [Duck] = [], trail: [CGPoint] = []
    private var ring = CGPoint.zero, ringId: Int?, eye: CGPoint?
    private var vel = CGVector.zero, speed = 0.0, still = 9.0, quacked = true, clackT = 0.0, moved = 0.0
    private var autoT = 0.0
    private var rolls = Rolls()   // 화면이 돌면 오리 넷과 놓인 고리가 굴러서 제자리를 찾는다

    private var wide: Bool { W > H * 1.15 }
    private var u: Double { N2.unit(W, H) }
    private var sz: Double { clamp(u * 0.25, 82, 124) }                 // 엄마 오리 길이
    private var hz: Double { H * (wide ? 0.2 : 0.14) }                  // 땅이 시작되는 높이
    private var rope: Double { sz * 1.25 }
    private func gap(_ i: Int) -> Double { i == 0 ? 0 : sz * (0.92 + 0.62 * Double(i - 1)) }
    private func half(_ i: Int) -> Double { i == 0 ? sz * 0.5 : sz * 0.3 }
    private func at(_ fx: Double, _ fy: Double) -> CGPoint { CGPoint(x: W * fx, y: hz + (H - hz) * fy) }

    /// 엄마가 지나온 길 위에서 d만큼 뒤의 자리와 가는 방향
    private func along(_ d: Double) -> (p: CGPoint, dx: Double) {
        var left = d
        for i in 1..<max(2, trail.count) where i < trail.count {
            let a = trail[i - 1], b = trail[i], l = hypot(a.x - b.x, a.y - b.y)
            if left <= l, l > 0 { let f = left / l; return (CGPoint(x: a.x + (b.x - a.x) * f, y: a.y + (b.y - a.y) * f), a.x - b.x) }
            left -= l
        }
        return (trail.last ?? .zero, 0)
    }
    private func quack(_ i: Int) {
        ducks[i].quack = 0; ducks[i].hop.v = -7
        if i == 0 { S.boing(PENTA[5], 0.6); DispatchQueue.main.asyncAfter(deadline: .now() + 0.13) { S.boing(PENTA[3], 0.55) } } else { S.glass(PENTA[6 + i] * 2, 0.4); S.tick(i) }
    }

    func tick(_ date: Date, _ size: CGSize) {
        let old = (W, H)
        W = size.width; H = size.height
        if ducks.isEmpty {
            let s = at(0.42, wide ? 0.84 : 0.72)
            trail = (0..<60).map { CGPoint(x: s.x - Double($0) * 6, y: s.y) }
            ducks = (0..<4).map { _ in Duck() }
            ring = CGPoint(x: s.x + rope * 0.8, y: s.y - 6)
        } else if old.0 != W || old.1 != H, old.0 > 0 {                 // 화면이 돌면 자리를 비율대로 옮긴다
            trail = trail.map { CGPoint(x: $0.x * W / old.0, y: $0.y * H / old.1) }; ring = CGPoint(x: ring.x * W / old.0, y: ring.y * H / old.1)
        }
        let dt = clock.step(date); sparks.tick(dt)
        guard dt > 0 else { place(0); roll(size, dt); return }
        if N2.demo > 0, N2.demo < 90 {                                  // (확인용) 혼자 끌려 다닌다. 2는 2초 뒤에 놓는다
            autoT += dt
            let go = N2.demo == 1 || autoT < 2.0, c = at(0.5, wide ? 0.5 : 0.47)
            if go { ringId = -1; ring = CGPoint(x: c.x - clamp(W * 0.085, 30, 46) * 4 - 40 + autoT * W * 0.22, y: c.y + sin(autoT * 1.4) * 14); eye = ring } else { ringId = nil; eye = CGPoint(x: W * 0.8, y: H * 0.3) }
        }
        // 줄: 팽팽해지면 엄마가 끌려오고, 느슨하면 구르던 힘으로 조금 더 간다
        var m = trail[0]
        let hx = ring.x - m.x, hy = ring.y - m.y, hd = max(0.001, hypot(hx, hy))
        var mv = CGVector.zero
        if hd > rope { let pull = (hd - rope) * min(1, dt * 13); mv = CGVector(dx: hx / hd * pull, dy: hy / hd * pull); vel = CGVector(dx: mv.dx / dt, dy: mv.dy / dt) }
        else { vel = CGVector(dx: vel.dx * max(0, 1 - dt * 5), dy: vel.dy * max(0, 1 - dt * 5)); mv = CGVector(dx: vel.dx * dt, dy: vel.dy * dt) }
        m.x = clamp(m.x + mv.dx, 20, W - 20); m.y = clamp(m.y + mv.dy, hz + sz * 0.25, H - 8)
        let step = hypot(m.x - trail[0].x, m.y - trail[0].y)
        if step > 0.01 { if hypot(m.x - trail[min(1, trail.count - 1)].x, m.y - trail[min(1, trail.count - 1)].y) > 4 { trail.insert(m, at: 0) } else { trail[0] = m }; if trail.count > 400 { trail.removeLast() } }
        speed = step / dt; moved += step
        place(dt)
        // 고무 발이 바닥을 치는 소리(바퀴 반 바퀴마다)
        clackT += dt
        if step > 0, Int(ducks[0].wheel / .pi) != Int((ducks[0].wheel - step / (sz * 0.1)) / .pi), clackT > 0.075 {
            clackT = 0; let alt = Int(ducks[0].wheel / .pi) % 2 == 0
            S.wood(alt ? 494 : 415, clamp(0.22 + speed / 1500, 0.2, 0.5)); S.tick(alt ? 0 : 2); Haptic.buzz(alt ? 4 : 3); ducks[0].bob.v += alt ? 5 : -5
            for i in 1..<4 { ducks[i].bob.v += Double(i % 2 == 0 ? 3 : -3) }
        }
        // 멈추면 돌아보고 운다
        if speed > 12 { still = 0; if moved > 40 { quacked = false } } else { still += dt }
        if !quacked, still > 0.45 {
            quacked = true; moved = 0
            for i in 0..<4 { DispatchQueue.main.asyncAfter(deadline: .now() + Double(i) * 0.17) { [weak self] in self?.quack(i) } }
        }
        roll(size, dt)
    }
    private func roll(_ size: CGSize, _ dt: Double) {
        let spots = ducks.indices.map { CGPoint(x: ducks[$0].x, y: ducks[$0].y - half($0)) }
        rolls.track(size, dt, spots + [ring], r: sz * 0.5)
    }
    /// 오리들을 길 위에 놓는다
    private func place(_ dt: Double) {
        for i in ducks.indices {
            let a = along(gap(i)), dx = a.p.x - ducks[i].x, st = hypot(dx, a.p.y - ducks[i].y)
            if ducks[i].x != 0 { ducks[i].wheel += st / (half(i) * 0.2) }
            ducks[i].x = a.p.x; ducks[i].y = a.p.y
            if abs(a.dx) > 1.2, st > 0.2 { ducks[i].dir = a.dx > 0 ? 1 : -1 }
            else if still > 0.5, let e = eye, abs(e.x - ducks[i].x) > 30 { ducks[i].dir = e.x > ducks[i].x ? 1 : -1 }   // 멈추면 손가락 쪽을 본다
            ducks[i].flip.to = ducks[i].dir
            ducks[i].flip.step(dt, k: 260, d: 22); ducks[i].bob.step(dt, k: 150, d: 9); ducks[i].hop.step(dt, k: 260, d: 12); ducks[i].quack += dt
        }
    }

    // MARK: 그림

    private func duck(_ ctx: GraphicsContext, _ i: Int, _ T: Double) {
        let d = ducks[i], k = half(i), baby = i > 0
        let fl = abs(d.flip.x) < 0.12 ? (d.flip.x < 0 ? -0.12 : 0.12) : d.flip.x
        N2.shadow(ctx, d.x, d.y + 2, k * 0.95)
        var g = ctx; g.translateBy(x: d.x, y: d.y + min(0, d.hop.x) * k * 0.1); g.scaleBy(x: fl, y: 1)
        let body: UInt32 = baby ? 0xfbe38a : 0xf7cf4d, q = d.quack < 0.4 ? sin(d.quack / 0.4 * .pi) : 0
        let look = N2.look(CGPoint(x: d.x, y: d.y - k * 1.5), still > 0.4 ? eye : nil, reach: 200)
        g.volume(CGRect(x: -k * 1.3, y: -k * 2.1, width: k * 2.6, height: k * 2.2)) { l in
            let p = Pen(g: l, k: k), hb = d.bob.x * 0.1, sq = 1 + d.hop.x * 0.03
            for ph in [0.0, .pi] {                                      // 바퀴에 달린 고무 발
                let a = d.wheel + ph, fx = 0.55 + cos(a) * 0.2, fy = -0.2 + sin(a) * 0.2
                p.turned(fx, fy, a + .pi / 2).p([(-0.07, 0), (0.07, 0), (0.17, 0.34), (0, 0.4), (-0.17, 0.34)], Color(hex: 0xf28a3a))
            }
            p.r(-0.88, -0.44, 1.76, 0.2, 0.08, Color(hex: 0xddb987)); p.r(-0.88, -0.44, 1.76, 0.05, 0.02, .white.opacity(0.3))
            for wx in [-0.55, 0.55] {
                p.e(wx, -0.2, 0.21, 0.21, .coral); let w = p.turned(wx, -0.2, d.wheel)
                for s in 0..<3 { w.turned(0, 0, Double(s) * TAU / 6).r(-0.17, -0.025, 0.34, 0.05, 0.02, Color(hex: 0xb9483a)) }
                w.e(0, 0, 0.07, 0.07, .cream)
            }
            p.p([(-0.6, -1.05), (-1.08, -1.42 - hb), (-0.42, -1.25)], Color(hex: body))                     // 꼬리
            p.e(-0.05, -0.86, 0.74, 0.47 * sq, Color(hex: body)); p.e(-0.05, -0.72, 0.6, 0.3, shade(body, -0.07))
            p.turned(-0.1, -0.92, -0.15 + q * 0.5 + sin(T * 2 + Double(i)) * 0.03).e(-0.08, 0.02, 0.38, 0.24, shade(body, -0.14))
            p.e(0.4 + hb * 0.5, -1.2, 0.27, 0.4, Color(hex: body), 0.25)                                   // 목
            let hx = 0.52 + hb, hy = -1.52 - q * 0.06 + (still > 0.5 ? look.y * 0.04 : 0)
            let h = p.turned(hx, hy, -q * 0.25 + look.y * 0.15)
            h.e(0, 0, 0.36, 0.34, Color(hex: body))
            h.p([(0.26, -0.1), (0.72, 0.0 - q * 0.1), (0.26, 0.08)], Color(hex: 0xf28a3a)); h.p([(0.26, 0.04), (0.64, 0.08 + q * 0.2), (0.26, 0.17)], Color(hex: 0xd96f28))
            let cl = N2.blink(T, Double(i) * 2.3)
            h.e(0.1 + look.x * 0.03, -0.1, 0.075, 0.09 * (1 - cl * 0.85), .ink); h.e(0.075 + look.x * 0.03, -0.135, 0.028, 0.028, .white); h.e(0.04, 0.1, 0.1, 0.06, Color(hex: 0xe9867a, opacity: 0.45))
            if !baby { h.l([(-0.12, -0.3), (-0.05, -0.5), (0.03, -0.32)], shade(body, -0.14), 0.07) }
            p.e(0.9, -0.34, 0.05, 0.05, Color(hex: 0x9aa5b0))
        }
    }
    private func hook(_ i: Int, front: Bool) -> CGPoint { let d = ducks[i], k = half(i); return CGPoint(x: d.x + d.flip.x * (front ? 0.9 : -0.86) * k, y: d.y - 0.34 * k) }
    private func cord(_ ctx: GraphicsContext, _ a: CGPoint, _ b: CGPoint, _ len: Double) {
        let d = hypot(a.x - b.x, a.y - b.y), sag = sqrt(max(0, len * len - d * d)) * 0.45
        var p = Path(); p.move(to: a); p.addQuadCurve(to: b, control: CGPoint(x: (a.x + b.x) / 2, y: min(max(a.y, b.y) + sag * 2, max(a.y, b.y) + sag * 0.6 + 40)))
        ctx.stroke(p, with: .color(Color(hex: 0xfbf6ec)), style: StrokeStyle(lineWidth: 3.5, lineCap: .round)); ctx.stroke(p, with: .color(Color(hex: 0xc9a777, opacity: 0.6)), style: StrokeStyle(lineWidth: 3.5, lineCap: .round, dash: [3, 5]))
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0, !ducks.isEmpty else { return }
        let T = clock.T, u = u
        Backdrops.plain(ctx, W, H, 0xbfe3f2, floor: 0xb7e2a4, floorY: hz / H)
        // 깊이 차례로(아래쪽 오리가 앞)
        var items: [(y: Double, f: () -> Void)] = []
        for i in ducks.indices { items.append((ducks[i].y, { [self] in duck(rolls.on(ctx, i), i, T) })) }
        // 줄(오리들 사이와 고리까지)
        for i in 1..<4 { cord(ctx, hook(i - 1, front: false), hook(i, front: true), sz * 0.42) }
        let hk = hook(0, front: true)
        N2.shadow(ctx, ring.x, max(ring.y, ducks[0].y) + (ringId == nil ? 6 : 26), 16, 0.1)
        cord(ctx, hk, CGPoint(x: ring.x, y: ring.y), rope)
        for it in items.sorted(by: { $0.y < $1.y }) { it.f() }
        // 고리
        let rr = clamp(u * 0.058, 22, 30), pulse = ringId == nil ? 1 + sin(T * 3) * 0.05 : 1.12
        let rg = ringId == nil ? rolls.on(ctx, ducks.count) : ctx           // 손에 든 고리는 손가락 아래 그대로
        if ringId == nil { N2.glow(rg, ring.x, ring.y, rr * 2.2, T) }
        rg.stroke(ellipsePath(ring.x, ring.y + 3, rr * pulse, rr * pulse), with: .color(Color(hex: 0x2f3b55, opacity: 0.18)), lineWidth: rr * 0.42)
        rg.stroke(ellipsePath(ring.x, ring.y, rr * pulse, rr * pulse), with: .color(.coral), lineWidth: rr * 0.42)
        rg.stroke(Path { p in p.addArc(center: ring, radius: rr * pulse, startAngle: .radians(3.4), endAngle: .radians(4.6), clockwise: false) }, with: .color(.white.opacity(0.5)), style: StrokeStyle(lineWidth: rr * 0.14, lineCap: .round))
        sparks.draw(ctx)
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        eye = p
        switch phase {
        case .began:
            let rr = max(44, u * 0.1)
            if ringId == nil, hypot(p.x - ring.x, p.y - ring.y) > rr {  // 고리 밖의 오리를 누르면 꽥 하고 대답한다
                for i in ducks.indices where hypot(p.x - ducks[i].x, p.y - (ducks[i].y - half(i))) < max(34, half(i) * 1.1) { quack(i); sparks.hearts(ducks[i].x, ducks[i].y - half(i) * 2.2, n: 1); Haptic.buzz(6); return }
            }
            if ringId == nil { ringId = id; ring = p; S.pluck(PENTA[4], 0.4); S.tick(3); Haptic.buzz(6) }      // 어디를 잡아도 고리가 손가락으로 온다
        case .moved:
            if ringId == id { ring = CGPoint(x: clamp(p.x, 0, W), y: clamp(p.y, hz - 10, H)) }
        case .ended:
            if ringId == id { ringId = nil; ring.y = min(H - 10, ring.y + 14); S.wood(330, 0.3); Haptic.buzz(3); if moved > 12 { quacked = false; still = 0.1 } }
        }
    }
}

extension Play {
    static let pullduck = Play(id: "pullduck", name: "끌고 다니는 오리", hint: "고리를 끌면 오리 가족이 따라와요.", make: { PullDuckPlay() }) { g, t in
        func duck(_ x: Double, _ k: Double, _ ph: Double) {
            let p = g.pen(x, 84 - abs(sin(t * 5 + ph)) * 1.2, k: k), c = Color(hex: 0xf7cf4d)
            p.r(-0.88, -0.44, 1.76, 0.2, 0.08, Color(hex: 0xddb987))
            for wx in [-0.55, 0.55] { p.e(wx, -0.2, 0.21, 0.21, .coral); p.turned(wx, -0.2, t * 5).r(-0.15, -0.03, 0.3, 0.06, 0.02, .cream) }
            p.p([(-0.6, -1.05), (-1.08, -1.42), (-0.42, -1.25)], c); p.e(-0.05, -0.86, 0.74, 0.47, c); p.e(-0.12, -0.9, 0.36, 0.22, Color(hex: 0xe2b53a))
            let hb = sin(t * 5 + ph) * 0.06
            p.e(0.4, -1.2, 0.27, 0.4, c, 0.25); p.e(0.52 + hb, -1.52, 0.36, 0.34, c); p.p([(0.78 + hb, -1.62), (1.24 + hb, -1.52), (0.78 + hb, -1.42)], Color(hex: 0xf28a3a)); p.e(0.62 + hb, -1.62, 0.07, 0.08, .ink)
        }
        g.stroke(Path { p in p.move(to: CGPoint(x: 58, y: 77)); p.addQuadCurve(to: CGPoint(x: 86, y: 60), control: CGPoint(x: 74, y: 80)) }, with: .color(.cream), style: StrokeStyle(lineWidth: 2, lineCap: .round))
        g.stroke(ellipsePath(89, 55, 6, 6), with: .color(.coral), lineWidth: 3)
        duck(14, 9, 1.5); duck(42, 17, 0)
    }
}
