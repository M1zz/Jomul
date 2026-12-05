import SwiftUI

/// 4. 퐁당 연못 — 물을 톡톡 두드리면 파문이 번지고 연잎이 밀려난다.
/// 왼쪽 그릇의 돌을 집어 던지면 풍덩 가라앉고, 오른쪽 그릇의 밥을 뿌리면 물고기가 와서 먹는다.
final class PondModel: ObservableObject, ToyModel {
    struct Pad { var x: Double, y: Double, vx = 0.0, vy = 0.0, k: Double, rot: Double, vr = 0.0, ph: Double }
    struct Fish { var x: Double, y: Double, a: Double, sp = 30.0, col: Color, ph: Double }
    struct Ripple { var x: Double, y: Double, t = 0.0, v: Double }
    struct Stone { var x: Double, y: Double, vx: Double, vy: Double, t = 0.0, landed = false }
    struct Pellet { var x: Double, y: Double, ph: Double }
    private struct Carry { var stone: Bool; var p: CGPoint; var v = CGVector.zero; var at = 0.0; var dropped: CGPoint }

    private var stones: [Stone] = [], pellets: [Pellet] = [], carry: [Int: Carry] = [:]
    private var trayR: Double { clamp(min(W, H) * 0.11, 36, 62) }
    private var stoneTray: CGPoint { CGPoint(x: trayR + 18, y: H - trayR - 44) }
    private var foodTray: CGPoint { CGPoint(x: W - trayR - 18, y: H - trayR - 44) }

    private func feed(_ x: Double, _ y: Double) {
        guard pellets.count < 30 else { return }
        pellets.append(Pellet(x: x + Double.random(in: -8...8), y: y + Double.random(in: -8...8), ph: Double.random(in: 0...6)))
        ripples.append(Ripple(x: x, y: y, v: 0.25))
        S.drop(1568, 0.12)
    }

    private var pads: [Pad] = [], fish: [Fish] = [], ripples: [Ripple] = []
    private var trail: [Int: CGPoint] = [:]
    private var W = 0.0, H = 0.0, T = 0.0, ready = false
    private var lastDate: Date?

    private func layout(_ size: CGSize) {
        let w = Double(size.width), h = Double(size.height)
        guard w > 0, h > 0, w != W || h != H else { return }
        if ready {
            // 화면이 돌면 연잎·물고기·파문도 비율대로 따라간다
            let kx = w / W, ky = h / H
            for i in pads.indices { pads[i].x *= kx; pads[i].y *= ky }
            for i in fish.indices { fish[i].x *= kx; fish[i].y *= ky }
            for i in ripples.indices { ripples[i].x *= kx; ripples[i].y *= ky }
        }
        W = w; H = h
        if !ready {
            ready = true
            for (i, p) in [(0.2, 0.3, 1.0), (0.72, 0.22, 0.8), (0.82, 0.7, 1.1), (0.3, 0.78, 0.7)].enumerated() {
                pads.append(Pad(x: W * p.0, y: H * p.1, k: p.2, rot: Double(i) * 1.7, ph: Double(i)))
            }
            for (i, c) in [0xd98a4a, 0xe6c66a, 0xf4ecdc].enumerated() {
                let d = Double(i)
                fish.append(Fish(x: W * (0.3 + d * 0.2), y: H * (0.4 + d * 0.1), a: d * 2, col: Color(hex: UInt32(c)), ph: d * 2))
            }
        }
    }

    private func plink(_ x: Double, _ y: Double, _ v: Double) {
        ripples.append(Ripple(x: x, y: y, v: v))
        let n = clamp(Int(x / W * Double(PENTA.count)), 0, PENTA.count - 1)
        S.drop(PENTA[n], v * (1 - 0.3 * y / H))
        let u = min(W, H)
        for i in pads.indices {
            let dx = pads[i].x - x, dy = pads[i].y - y, d = hypot(dx, dy) + 20
            if d < u * 0.6 {
                let f = 5200 * v / d
                pads[i].vx += dx / d * f; pads[i].vy += dy / d * f
                pads[i].vr += Double.random(in: -1.5...1.5) * v
            }
        }
        for i in fish.indices {
            let dx = fish[i].x - x, dy = fish[i].y - y
            if hypot(dx, dy) < u * 0.4 { fish[i].a = atan2(dy, dx); fish[i].sp = 260 }
        }
    }

    func tick(_ date: Date, _ size: CGSize) {
        layout(size)
        let dt = min(lastDate.map { date.timeIntervalSince($0) } ?? 1 / 60, 1 / 30)
        lastDate = date
        guard dt > 0, ready else { return }
        T += dt
        let pr = min(W, H) * 0.11, m = 40.0
        for i in fish.indices {
            var f = fish[i]
            // 밥이 떠 있으면 가장 가까운 알갱이로 헤엄쳐 가서 먹는다
            if let k = pellets.indices.min(by: { hypot(pellets[$0].x - f.x, pellets[$0].y - f.y) < hypot(pellets[$1].x - f.x, pellets[$1].y - f.y) }) {
                let dx = pellets[k].x - f.x, dy = pellets[k].y - f.y
                var turn = atan2(dy, dx) - f.a
                while turn > .pi { turn -= TAU }
                while turn < -.pi { turn += TAU }
                f.a += turn * min(1, dt * 4)
                if f.sp < 120 { f.sp += (120 - f.sp) * 3 * dt }
                if hypot(dx, dy) < min(W, H) * 0.05 {
                    pellets.remove(at: k)
                    ripples.append(Ripple(x: f.x, y: f.y, v: 0.3))
                    S.drop(1046, 0.22)
                    f.sp = 50
                }
            }
            f.a += sin(T * 0.6 + f.ph) * 0.5 * dt
            f.sp += (34 - f.sp) * 1.6 * dt
            // 가장자리에 가까워지면 슬쩍 돌아선다
            if f.x < m, cos(f.a) < 0 { f.a += 3 * dt }
            if f.x > W - m, cos(f.a) > 0 { f.a += 3 * dt }
            if f.y < m, sin(f.a) < 0 { f.a += 3 * dt }
            if f.y > H - m, sin(f.a) > 0 { f.a += 3 * dt }
            f.x = clamp(f.x + cos(f.a) * f.sp * dt, 8, W - 8)
            f.y = clamp(f.y + sin(f.a) * f.sp * dt, 8, H - 8)
            fish[i] = f
        }
        let damp = pow(0.25, dt)
        for i in pads.indices {
            var p = pads[i]
            p.x += p.vx * dt; p.y += p.vy * dt; p.rot += p.vr * dt
            p.vx *= damp; p.vy *= damp; p.vr *= damp
            let r = pr * p.k
            if p.x < r { p.x = r; p.vx = abs(p.vx) * 0.5 }
            if p.x > W - r { p.x = W - r; p.vx = -abs(p.vx) * 0.5 }
            if p.y < r { p.y = r; p.vy = abs(p.vy) * 0.5 }
            if p.y > H - r { p.y = H - r; p.vy = -abs(p.vy) * 0.5 }
            pads[i] = p
        }
        for i in ripples.indices { ripples[i].t += dt }
        ripples.removeAll { $0.t > 2.2 }
        // 던진 돌: 잠깐 날아가 풍덩 떨어지고 가라앉는다
        for i in stones.indices {
            stones[i].t += dt
            guard !stones[i].landed else { continue }
            stones[i].x = clamp(stones[i].x + stones[i].vx * dt, 20, W - 20)
            stones[i].y = clamp(stones[i].y + stones[i].vy * dt, 20, H - 20)
            if stones[i].t > 0.34 {
                stones[i].landed = true; stones[i].t = 0
                plink(stones[i].x, stones[i].y, 1.7)
                ripples.append(Ripple(x: stones[i].x, y: stones[i].y, t: -0.12, v: 1.3))
                S.splash(0.8); Haptic.buzz(12)
            }
        }
        stones.removeAll { $0.landed && $0.t > 1.3 }
    }

    func draw(_ ctx: GraphicsContext) {
        guard ready else { return }
        let u = min(W, H), pr = u * 0.11
        // 물결 빛
        let glint = StrokeStyle(lineWidth: 2, lineCap: .round)
        for i in 0..<7 {
            let d = Double(i), y = H * (d + 0.5) / 7
            let x0 = (d * 97 + T * 12).truncatingRemainder(dividingBy: W + 160) - 80
            var p = Path()
            p.move(to: CGPoint(x: x0, y: y + sin(T + d) * 4))
            p.addQuadCurve(to: CGPoint(x: x0 + 70, y: y + sin(T + d + 1) * 4), control: CGPoint(x: x0 + 35, y: y - 8))
            ctx.stroke(p, with: .color(.white.opacity(0.1)), style: glint)
        }
        // 물고기
        for f in fish {
            let L = u * 0.05, wag = sin(T * (5 + f.sp * 0.05) + f.ph) * 0.5
            var g = ctx
            g.translateBy(x: f.x, y: f.y); g.rotate(by: .radians(f.a)); g.opacity = 0.75
            g.fill(ellipsePath(4, 8, L, L * 0.4), with: .color(Color(.sRGB, red: 20 / 255, green: 60 / 255, blue: 80 / 255, opacity: 0.25)))
            g.fill(ellipsePath(0, 0, L, L * 0.42), with: .color(f.col))
            var tail = g
            tail.translateBy(x: -L * 0.9, y: 0); tail.rotate(by: .radians(wag))
            var t = Path()
            t.move(to: .zero); t.addLine(to: CGPoint(x: -L * 0.8, y: -L * 0.45)); t.addLine(to: CGPoint(x: -L * 0.8, y: L * 0.45)); t.closeSubpath()
            tail.fill(t, with: .color(f.col))
        }
        // 연잎
        for p in pads {
            let r = pr * p.k, bob = 1 + sin(T * 1.3 + p.ph) * 0.02
            var g = ctx
            g.translateBy(x: p.x, y: p.y); g.rotate(by: .radians(p.rot + sin(T * 0.5 + p.ph) * 0.06)); g.scaleBy(x: bob, y: bob)
            func leaf(_ cx: Double, _ cy: Double) -> Path {
                var l = Path()
                l.move(to: CGPoint(x: cx, y: cy))
                l.addArc(center: CGPoint(x: cx, y: cy), radius: r, startAngle: .radians(0.25), endAngle: .radians(TAU - 0.25), clockwise: false)
                l.closeSubpath()
                return l
            }
            g.fill(leaf(5, 8), with: .color(Color(.sRGB, red: 15 / 255, green: 60 / 255, blue: 75 / 255, opacity: 0.3)))
            g.fill(leaf(0, 0), with: .radialGradient(Gradient(colors: [Color(hex: 0xb7d09e), Color(hex: 0x7aa36c)]),
                                                     center: CGPoint(x: -r * 0.3, y: -r * 0.3), startRadius: r * 0.1, endRadius: r * 1.35))
            var veins = Path()
            for i in 1..<7 {
                let a = 0.25 + (TAU - 0.5) * Double(i) / 7
                veins.move(to: .zero); veins.addLine(to: CGPoint(x: cos(a) * r * 0.85, y: sin(a) * r * 0.85))
            }
            g.stroke(veins, with: .color(.white.opacity(0.28)), lineWidth: 1.5)
        }
        for p in pellets {
            ctx.fill(ellipsePath(p.x, p.y + sin(T * 2 + p.ph) * 1.5, u * 0.012 + 2, u * 0.012 + 2), with: .color(Color(hex: 0xc9a777)))
        }
        for s in stones where s.landed {
            let k = s.t / 1.3
            ctx.fill(ellipsePath(s.x, s.y + k * 10, u * 0.04 * (1 - k * 0.5), u * 0.034 * (1 - k * 0.5)), with: .color(Color(hex: 0x5a646a, opacity: 0.8 * (1 - k))))
        }
        // 파문
        for r in ripples {
            for k in 0..<3 {
                let kk = Double(k), rad = r.t * u * 0.32 - kk * u * 0.045
                if rad <= 0 { continue }
                let a = clamp(1 - r.t / 2.2, 0, 1) * (1 - kk * 0.28) * r.v
                ctx.stroke(ellipsePath(r.x, r.y + 3, rad, rad * 0.96),
                           with: .color(Color(.sRGB, red: 20 / 255, green: 70 / 255, blue: 90 / 255, opacity: a * 0.25)), lineWidth: 3.5 - kk)
                ctx.stroke(ellipsePath(r.x, r.y, rad, rad * 0.96), with: .color(.white.opacity(a * 0.8)), lineWidth: 3.5 - kk)
            }
        }
        drawShore(ctx)
    }

    /// 물가의 돌 그릇·밥 그릇, 들고 있는 것, 날아가는 돌
    func drawShore(_ ctx: GraphicsContext) {
        guard ready else { return }
        let u = min(W, H), r = trayR
        for (c, isStone) in [(stoneTray, true), (foodTray, false)] {
            ctx.fill(ellipsePath(c.x + 3, c.y + 6, r, r), with: .color(.black.opacity(0.18)))
            ctx.fill(ellipsePath(c.x, c.y, r, r), with: .color(Color(hex: 0xb58a58)))
            ctx.fill(ellipsePath(c.x, c.y, r * 0.86, r * 0.86), with: .color(.maple))
            if isStone {
                for (dx, dy, k) in [(-0.3, 0.15, 0.36), (0.28, 0.2, 0.3), (0.0, -0.25, 0.4), (0.05, 0.32, 0.26)] {
                    drawThing(ctx, .stone, round: true, x: c.x + r * dx, y: c.y + r * dy, half: r * k)
                }
            } else {
                for (i, d) in [(-0.4, -0.1), (-0.1, -0.38), (0.25, -0.3), (0.42, 0.05), (0.1, 0.1), (-0.2, 0.22), (0.15, 0.42), (-0.38, 0.4), (0.0, -0.08)].enumerated() {
                    ctx.fill(ellipsePath(c.x + r * d.0, c.y + r * d.1, r * 0.1, r * 0.1), with: .color(Color(hex: i % 2 == 0 ? 0xc9a777 : 0xa5825a)))
                }
            }
        }
        for c in carry.values {
            if c.stone { drawThing(ctx, .stone, round: true, x: c.p.x, y: c.p.y - 6, half: u * 0.05) }
            else { for d in [(-7.0, 2.0), (6.0, -3.0), (0.0, 7.0)] { ctx.fill(ellipsePath(c.p.x + d.0, c.p.y + d.1, 4, 4), with: .color(Color(hex: 0xc9a777))) } }
        }
        for s in stones where !s.landed {
            let k = s.t / 0.34, lift = sin(k * .pi)
            ctx.fill(ellipsePath(s.x + 4, s.y + 10 + lift * 14, u * 0.04, u * 0.03), with: .color(Color(hex: 0x14465a, opacity: 0.25)))
            drawThing(ctx, .stone, round: true, x: s.x, y: s.y - lift * 16, half: u * 0.04 * (1 + lift * 0.5))
        }
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        guard ready else { return }
        let x = Double(p.x), y = Double(p.y), now = CACurrentMediaTime()
        let onStones = hypot(x - stoneTray.x, y - stoneTray.y) < trayR * 1.2, onFood = hypot(x - foodTray.x, y - foodTray.y) < trayR * 1.2
        switch phase {
        case .began:
            if onStones { carry[id] = Carry(stone: true, p: p, at: now, dropped: p); S.knock(.stone, 0.2); Haptic.buzz(8); return }
            if onFood { carry[id] = Carry(stone: false, p: p, at: now, dropped: p); S.tick(3); Haptic.buzz(4); return }
            trail[id] = p
            plink(x, y, 1)
            Haptic.buzz(6)
        case .moved:
            if var c = carry[id] {
                let dt = max(now - c.at, 0.004)
                c.v = CGVector(dx: c.v.dx * 0.6 + (p.x - c.p.x) / dt * 0.4, dy: c.v.dy * 0.6 + (p.y - c.p.y) / dt * 0.4)
                c.p = p; c.at = now
                if !c.stone, !onFood, hypot(p.x - c.dropped.x, p.y - c.dropped.y) > 44 { c.dropped = p; feed(x, y) }
                carry[id] = c
                return
            }
            guard let last = trail[id] else { return }
            if hypot(p.x - last.x, p.y - last.y) > 48 { trail[id] = p; plink(Double(p.x), Double(p.y), 0.55) }
        case .ended:
            if let c = carry.removeValue(forKey: id) {
                if c.stone {
                    // 손을 휙 놓으면 그 방향으로 날아간다
                    let still = now - c.at > 0.12
                    if !onStones || !still {
                        stones.append(Stone(x: x, y: y, vx: still ? 0 : clamp(Double(c.v.dx), -1500, 1500), vy: still ? 0 : clamp(Double(c.v.dy), -1500, 1500)))
                    }
                } else if !onFood { feed(x, y) }
                return
            }
            trail[id] = nil
        }
    }
}

struct PondToy: View {
    let model: PondModel

    var body: some View {
        GeometryReader { geo in
            ToyCanvas(model: model)
            .background(RadialGradient(
                stops: [.init(color: Color(hex: 0xb4d8d6), location: 0), .init(color: Color(hex: 0x5fb0dc), location: 0.55), .init(color: Color(hex: 0x5a949c), location: 1)],
                center: UnitPoint(x: 0.3, y: 0.2), startRadius: 0, endRadius: max(geo.size.width, geo.size.height) * 1.05))
        }
        .accessibilityElement()
        .accessibilityLabel("퐁당 연못. 물을 톡톡 두드려 보세요.")
    }
}
