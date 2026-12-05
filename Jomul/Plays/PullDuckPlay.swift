import SwiftUI

/// 끌고 다니는 오리: 바퀴 달린 나무 엄마 오리에 줄과 고리가 달려 있다. 고리를 끌면 줄이 팽팽해질 때부터 오리가 따라 구르고,
/// 바퀴가 도는 박자에 맞춰 고무 발이 딱-딱 바닥을 치고 고개가 까딱거린다. 새끼 오리 셋이 기차처럼 엄마가 지나간 길을 그대로 밟는다.
/// 웅덩이를 지나면 첨벙, 실로폰 다리를 건너면 음이 울리고, 꽃밭 곁을 지나면 나비가 날아오른다.
/// 손을 떼면 스르르 멈춰서 손가락 쪽을 돌아보며 꽥꽥 운다.
final class PullDuckPlay: ToyModel {
    private struct Duck { var x = 0.0, y = 0.0, dir = 1.0, wheel = 0.0, quack = 9.0, bar = -1, wet = -1, splashT = 9.0, step = 0.0; var flip = N2.Spring(1), bob = N2.Spring(), hop = N2.Spring() }
    private struct Fly { var bed: Int; var seed: Double; var t = 99.0; var x = 0.0, y = 0.0 }
    private struct Ripple { var x: Double, y: Double, t = 0.0, r: Double }
    private static let bars: [UInt32] = [0xe8604a, 0xf28a3a, 0xf5c93a, 0x8fd06a, 0x4fb8a0, 0x4fa3dc, 0x7f8fe0, 0x9a7fd0]
    private static let petals: [UInt32] = [0xe8604a, 0xf5aab6, 0xfbf6ec, 0x9a7fd0, 0xf5c93a]

    private var clock = Clock(), sparks = Sparks()
    private var W = 0.0, H = 0.0
    private var ducks: [Duck] = [], trail: [CGPoint] = [], flies: [Fly] = [], ripples: [Ripple] = []
    private var ring = CGPoint.zero, ringId: Int?, eye: CGPoint?
    private var vel = CGVector.zero, speed = 0.0, still = 9.0, quacked = true, clackT = 0.0, moved = 0.0
    private var barT = [Double](repeating: 9, count: 8), bedT: [Double] = [], frog = (i: 0, from: 0, t: 9.0), autoT = 0.0

    private var wide: Bool { W > H * 1.15 }
    private var pad: Bool { N2.pad(W, H) }
    private var u: Double { N2.unit(W, H) }
    private var sz: Double { clamp(u * 0.25, 82, 124) }                 // 엄마 오리 길이
    private var hz: Double { H * (wide ? 0.2 : 0.14) }                  // 땅이 시작되는 높이
    private var rope: Double { sz * 1.25 }
    private func gap(_ i: Int) -> Double { i == 0 ? 0 : sz * (0.92 + 0.62 * Double(i - 1)) }
    private func half(_ i: Int) -> Double { i == 0 ? sz * 0.5 : sz * 0.3 }
    private func at(_ fx: Double, _ fy: Double) -> CGPoint { CGPoint(x: W * fx, y: hz + (H - hz) * fy) }
    private var bridge: CGRect { let bw = clamp(W * 0.085, 30, 46), bh = clamp(u * 0.25, 88, 124), c = at(0.5, wide ? 0.5 : 0.47); return CGRect(x: c.x - bw * 4, y: c.y - bh / 2, width: bw * 8, height: bh) }
    private var puddles: [(p: CGPoint, r: Double)] {
        let r = clamp(u * 0.14, 46, 70), b = bridge
        var a: [(CGPoint, Double)] = [(CGPoint(x: b.midX, y: b.midY), b.width * 0.36)]      // 0번은 다리 아래 연못
        let f: [(Double, Double)] = wide ? [(0.13, 0.36), (0.88, 0.42), (0.72, 0.88)] : [(0.22, 0.2), (0.8, 0.72), (0.26, 0.9)]
        a += f.map { (at($0.0, $0.1), r) }
        if pad { a += [(at(0.8, 0.16), r), (at(0.5, 0.78), r * 0.9)] }
        return a
    }
    private var beds: [CGPoint] {
        var f: [(Double, Double)] = wide ? [(0.3, 0.14), (0.93, 0.84), (0.08, 0.84), (0.7, 0.14)] : [(0.82, 0.22), (0.12, 0.66), (0.72, 0.93), (0.5, 0.1)]
        if pad { f += [(0.2, 0.4), (0.88, 0.52), (0.4, 0.95)] }
        return f.map { at($0.0, $0.1) }
    }
    private var frogSpots: [CGPoint] { let b = bridge; return [CGPoint(x: b.maxX + 26, y: b.midY - b.height * 0.52), CGPoint(x: b.minX - 22, y: b.midY + b.height * 0.5), CGPoint(x: b.midX, y: b.maxY + b.height * 0.34)] }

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
            for (b, _) in beds.enumerated() { for j in 0..<2 { flies.append(Fly(bed: b, seed: Double(b * 2 + j) * 1.7)) } }
            bedT = Array(repeating: 9, count: beds.count)
        } else if old.0 != W || old.1 != H, old.0 > 0 {                 // 화면이 돌면 자리를 비율대로 옮긴다
            trail = trail.map { CGPoint(x: $0.x * W / old.0, y: $0.y * H / old.1) }; ring = CGPoint(x: ring.x * W / old.0, y: ring.y * H / old.1)
            flies = []; for (b, _) in beds.enumerated() { for j in 0..<2 { flies.append(Fly(bed: b, seed: Double(b * 2 + j) * 1.7)) } }; bedT = Array(repeating: 9, count: beds.count)
        }
        let dt = clock.step(date); sparks.tick(dt)
        guard dt > 0 else { place(0); return }
        if N2.demo > 0, N2.demo < 90 {                                  // (확인용) 혼자 끌려 다닌다. 2는 2초 뒤에 놓는다
            autoT += dt
            let go = N2.demo == 1 || autoT < 2.0, b = bridge
            if go { ringId = -1; ring = CGPoint(x: b.minX - 40 + autoT * W * 0.22, y: b.midY + sin(autoT * 1.4) * 14); eye = ring } else { ringId = nil; eye = CGPoint(x: W * 0.8, y: H * 0.3) }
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
        // 웅덩이·다리·꽃밭
        let ps = puddles, b = bridge, bw = b.width / 8
        for i in ducks.indices {
            let d = ducks[i], on = b.insetBy(dx: 0, dy: -6).contains(CGPoint(x: d.x, y: d.y))
            let bar = on ? clamp(Int((d.x - b.minX) / bw), 0, 7) : -1
            if bar >= 0, bar != d.bar { barT[bar] = 0; if i == 0 { S.wood(PENTA[bar] * 2, 0.7); S.glass(PENTA[bar] * 2, 0.25); Haptic.buzz(6) } else { S.wood(PENTA[bar] * 4, 0.16) }
                sparks.add(5, d.x, b.minY - 6, vx: Double.random(in: -20...20), vy: -70, life: 0.8, size: 0.8) }
            ducks[i].bar = bar
            var wet = -1
            if !on { for (j, p) in ps.enumerated() where pow((d.x - p.p.x) / p.r, 2) + pow((d.y - p.p.y) / (p.r * 0.55), 2) < 1 { wet = j } }
            ducks[i].splashT += dt
            if wet >= 0, wet != d.wet || (ducks[i].splashT > 0.16 && speed > 30) {
                let big = wet != d.wet; ducks[i].splashT = 0
                if big { S.splash(i == 0 ? 0.55 : 0.25); if i == 0 { Haptic.buzz(8) }; ripples.append(Ripple(x: d.x, y: d.y, r: half(i) * 1.5)); ducks[i].hop.v = -5 }
                for _ in 0..<(big ? 7 : 2) { sparks.add(3, d.x + Double.random(in: -12...12), d.y - 4, vx: Double.random(in: -110...110), vy: Double.random(in: -260 ... -110), life: 0.7, c: Color(hex: 0x9fd8f0)) }
            }
            ducks[i].wet = wet
        }
        for (j, c) in beds.enumerated() {
            bedT[j] += dt
            if bedT[j] > 1.5, ducks.contains(where: { hypot($0.x - c.x, $0.y - c.y) < sz * 0.95 }) {
                bedT[j] = 0; S.glass(PENTA[7 + j % 3] * 2, 0.3); S.pop()
                for f in flies.indices where flies[f].bed == j { flies[f].t = 0 }
                for _ in 0..<5 { sparks.add(4, c.x + Double.random(in: -24...24), c.y - 30, vx: Double.random(in: -50...50), vy: -130, life: 0.9, c: Color(hex: Self.petals.randomElement() ?? 0xf5aab6), size: 0.6) }
            }
        }
        for f in flies.indices { flies[f].t += dt }
        for i in barT.indices { barT[i] += dt }
        for i in ripples.indices { ripples[i].t += dt }; ripples.removeAll { $0.t > 1.1 }
        frog.t += dt
        let fs = frogSpots
        if frog.t > 1.2, ducks.contains(where: { hypot($0.x - fs[frog.i].x, $0.y - fs[frog.i].y) < sz * 0.7 }) { frog = ((frog.i + 1) % fs.count, frog.i, 0); N2.voice(3, 1.2, 0.5) }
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
        let T = clock.T, hz = hz, u = u
        Backdrops.outdoor(ctx, W, H, sky: (0xbfe3f2, 0xeef7ee), ground: (0xb7e2a4, 0x9bd392), hz: hz / H, t: T)
        ctx.fill(ellipsePath(W * 0.84, hz * 0.42, u * 0.05, u * 0.05), with: .color(Color(hex: 0xf7d354)))
        for (j, x) in [0.2, 0.62].enumerated() { let cx = (x * W + T * (6 + Double(j) * 3)).truncatingRemainder(dividingBy: W + 120) - 60; for q in [(-18.0, 0.0, 14.0), (0, -7, 19), (20, 0, 15)] { ctx.fill(ellipsePath(cx + q.0, hz * (0.4 + Double(j) * 0.22) + q.1, q.2, q.2 * 0.75), with: .color(.white.opacity(0.9))) } }
        for j in 0..<Int(W / 90) + 2 { let x = Double(j) * 90 + 20, k = 13 + Double((j * 7) % 3) * 4; ctx.thing(j % 3 == 0 ? .pine : .tree, x, hz + 6, k: k, t: T + Double(j), shadow: false) }   // 먼 나무
        for j in 0..<(pad ? 46 : 22) {                                  // 풀 포기
            let x = (Double(j) * 0.618).truncatingRemainder(dividingBy: 1) * W, y = hz + 30 + (Double(j) * 0.371).truncatingRemainder(dividingBy: 1) * (H - hz - 40)
            for s in [-1.0, 0, 1] { var p = Path(); p.move(to: CGPoint(x: x + s * 4, y: y)); p.addLine(to: CGPoint(x: x + s * 8, y: y - 9 - (s == 0 ? 4 : 0))); ctx.stroke(p, with: .color(Color(hex: 0x7cc47e, opacity: 0.7)), style: StrokeStyle(lineWidth: 3, lineCap: .round)) }
        }
        // 웅덩이와 연못
        let ps = puddles, b = bridge, bw = b.width / 8
        for (j, p) in ps.enumerated() {
            ctx.fill(ellipsePath(p.p.x, p.p.y + 3, p.r * 1.08, p.r * 0.6), with: .color(Color(hex: 0x86bf88)))
            ctx.fill(ellipsePath(p.p.x, p.p.y, p.r, p.r * 0.55), with: .color(Color(hex: 0x8ecdea)))
            ctx.fill(ellipsePath(p.p.x - p.r * 0.25, p.p.y - p.r * 0.2 + sin(T * 1.3 + Double(j)) * 2, p.r * 0.4, p.r * 0.1), with: .color(.white.opacity(0.45)))
        }
        for r in ripples { let e = r.t / 1.1; ctx.stroke(ellipsePath(r.x, r.y, r.r * (0.4 + e), r.r * (0.4 + e) * 0.45), with: .color(.white.opacity(0.8 * (1 - e))), lineWidth: 3) }
        // 실로폰 다리
        ctx.fill(Path(roundedRect: b.insetBy(dx: -8, dy: b.height * 0.3).offsetBy(dx: 0, dy: 7), cornerRadius: 8), with: .color(Color(hex: 0x2f3b55, opacity: 0.14)))
        for s in [0.24, 0.76] { N2.plank(ctx, CGRect(x: b.minX - 10, y: b.minY + b.height * s - 7, width: b.width + 20, height: 14), rad: 7, 0xc99a62, thick: 3, grain: 0) }
        for j in 0..<8 {
            let press = barT[j] < 0.4 ? sin(barT[j] / 0.4 * .pi) : 0, sh = Double(j) * b.height * 0.022
            let r = CGRect(x: b.minX + Double(j) * bw + 2.5, y: b.minY + sh + press * 3, width: bw - 5, height: b.height - sh * 2)
            ctx.fill(Path(roundedRect: r.offsetBy(dx: 0, dy: 5 - press * 3), cornerRadius: 7), with: .color(shade(Self.bars[j], -0.22)))
            ctx.fill(Path(roundedRect: r, cornerRadius: 7), with: .color(shade(Self.bars[j], press * 0.35)))
            ctx.fill(Path(roundedRect: CGRect(x: r.minX + 3, y: r.minY + 3, width: r.width * 0.25, height: r.height - 6), cornerRadius: 3), with: .color(.white.opacity(0.22)))
            for s in [0.24, 0.76] { ctx.fill(ellipsePath(r.midX, b.minY + b.height * s + press * 3, 3, 3), with: .color(Color(hex: 0xfbf6ec, opacity: 0.9))) }
        }
        // 깊이 차례로: 꽃밭, 개구리, 오리
        var items: [(y: Double, f: () -> Void)] = []
        for (j, c) in beds.enumerated() {
            items.append((c.y, { [self] in
                let sway = N2.wob(bedT[j], 0.9, 12) * 0.3, fk = clamp(u * 0.055, 20, 28)
                ctx.fill(ellipsePath(c.x, c.y + 2, fk * 2.3, fk * 0.5), with: .color(Color(hex: 0x7cc47e)))
                for q in 0..<5 {
                    let ox = (Double(q) - 2) * fk * 0.8, h = fk * (1.5 + Double((q * 3 + j) % 3) * 0.35), a = sway + sin(T * 1.4 + Double(q + j)) * 0.06
                    var g = ctx; g.translateBy(x: c.x + ox, y: c.y + (q % 2 == 0 ? 0 : -5)); g.rotate(by: .radians(a))
                    g.fill(Path(roundedRect: CGRect(x: -2, y: -h, width: 4, height: h), cornerRadius: 2), with: .color(Color(hex: 0x4fa873)))
                    g.fill(ellipsePath(6, -h * 0.45, 7, 3.5, -0.5), with: .color(Color(hex: 0x5fbf7a)))
                    let col = Color(hex: Self.petals[(q + j) % 5]); for pt in 0..<5 { let pa = Double(pt) * TAU / 5 + T * 0.2; g.fill(ellipsePath(cos(pa) * fk * 0.3, -h + sin(pa) * fk * 0.3, fk * 0.26, fk * 0.26), with: .color(col)) }
                    g.fill(ellipsePath(0, -h, fk * 0.2, fk * 0.2), with: .color(Color(hex: (q + j) % 5 == 4 ? 0xf28a3a : 0xf7d354)))
                }
            }))
        }
        let fs = frogSpots, fe = min(1, frog.t / 0.5), fa = fs[frog.from], fb = fs[frog.i], fr = clamp(u * 0.04, 15, 20)
        let fp = CGPoint(x: fa.x + (fb.x - fa.x) * N2.ease(fe), y: fa.y + (fb.y - fa.y) * N2.ease(fe))
        items.append((fp.y, { [self] in N2.buddy(ctx, 3, fp.x, fp.y, r: fr, T: T, look: N2.look(fp, CGPoint(x: ducks[0].x, y: ducks[0].y), reach: 200), mouth: frog.t < 0.6 ? 0.8 : 0, hop: sin(fe * .pi) * 3.2, squash: N2.wob(frog.t - 0.5, 0.3, 22) * 0.5) }))
        for i in ducks.indices { items.append((ducks[i].y, { [self] in duck(ctx, i, T) })) }
        // 줄(오리들 사이와 고리까지)
        for i in 1..<4 { cord(ctx, hook(i - 1, front: false), hook(i, front: true), sz * 0.42) }
        let hk = hook(0, front: true)
        N2.shadow(ctx, ring.x, max(ring.y, ducks[0].y) + (ringId == nil ? 6 : 26), 16, 0.1)
        cord(ctx, hk, CGPoint(x: ring.x, y: ring.y), rope)
        for it in items.sorted(by: { $0.y < $1.y }) { it.f() }
        // 고리
        let rr = clamp(u * 0.058, 22, 30), pulse = ringId == nil ? 1 + sin(T * 3) * 0.05 : 1.12
        if ringId == nil { N2.glow(ctx, ring.x, ring.y, rr * 2.2, T) }
        ctx.stroke(ellipsePath(ring.x, ring.y + 3, rr * pulse, rr * pulse), with: .color(Color(hex: 0x2f3b55, opacity: 0.18)), lineWidth: rr * 0.42)
        ctx.stroke(ellipsePath(ring.x, ring.y, rr * pulse, rr * pulse), with: .color(.coral), lineWidth: rr * 0.42)
        ctx.stroke(Path { p in p.addArc(center: ring, radius: rr * pulse, startAngle: .radians(3.4), endAngle: .radians(4.6), clockwise: false) }, with: .color(.white.opacity(0.5)), style: StrokeStyle(lineWidth: rr * 0.14, lineCap: .round))
        // 나비
        for f in flies {
            let c = beds[f.bed], up = f.t < 5 ? sin(min(1, f.t / 5) * .pi) : 0, a = f.t * 2.2 + f.seed
            let x = c.x + cos(f.seed * 3) * 22 + cos(a) * 46 * up, y = c.y - 46 - sin(f.seed * 2) * 8 - up * (70 + sin(a * 1.7) * 18)
            let fw = up > 0.02 ? abs(sin(T * 16 + f.seed)) * 0.85 + 0.15 : 0.6 + sin(T * 2 + f.seed) * 0.3, col = Color(hex: Self.petals[Int(f.seed * 3) % 4 == 2 ? 3 : Int(f.seed * 3) % 4])
            for s in [-1.0, 1.0] { ctx.fill(ellipsePath(x + s * 6 * fw, y - 2, 7 * fw, 8, s * 0.3), with: .color(col)); ctx.fill(ellipsePath(x + s * 4.5 * fw, y + 5, 5 * fw, 5), with: .color(col.opacity(0.75))) }
            ctx.fill(Path(roundedRect: CGRect(x: x - 1.5, y: y - 8, width: 3, height: 15), cornerRadius: 1.5), with: .color(.ink))
        }
        sparks.draw(ctx)
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        eye = p
        switch phase {
        case .began:
            let rr = max(44, u * 0.1)
            if ringId == nil, hypot(p.x - ring.x, p.y - ring.y) > rr {  // 고리 밖을 눌렀을 때: 오리·개구리·다리·꽃이 대답한다
                for i in ducks.indices where hypot(p.x - ducks[i].x, p.y - (ducks[i].y - half(i))) < max(34, half(i) * 1.1) { quack(i); sparks.hearts(ducks[i].x, ducks[i].y - half(i) * 2.2, n: 1); Haptic.buzz(6); return }
                let fs = frogSpots
                if hypot(p.x - fs[frog.i].x, p.y - (fs[frog.i].y - 20)) < 44, frog.t > 0.6 { frog = ((frog.i + 1) % fs.count, frog.i, 0); N2.voice(3); Haptic.buzz(6); return }
                let b = bridge
                if b.contains(p) { let j = clamp(Int((p.x - b.minX) / (b.width / 8)), 0, 7); barT[j] = 0; S.wood(PENTA[j] * 2, 0.7); S.glass(PENTA[j] * 2, 0.25); Haptic.buzz(6); sparks.add(5, p.x, b.minY - 6, vy: -70, life: 0.8, size: 0.8); return }
                for (j, c) in beds.enumerated() where hypot(p.x - c.x, p.y - (c.y - 24)) < 54 { bedT[j] = 0; for f in flies.indices where flies[f].bed == j { flies[f].t = 0 }; S.glass(PENTA[7 + j % 3] * 2, 0.35); S.pop(); Haptic.buzz(4); return }
                for q in puddles where pow((p.x - q.p.x) / q.r, 2) + pow((p.y - q.p.y) / (q.r * 0.55), 2) < 1 { ripples.append(Ripple(x: p.x, y: p.y, r: 40)); S.drop(PENTA[4], 0.6); Haptic.buzz(4); for _ in 0..<4 { sparks.add(3, p.x, p.y, vx: Double.random(in: -80...80), vy: -180, life: 0.6, c: Color(hex: 0x9fd8f0)) }; return }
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
