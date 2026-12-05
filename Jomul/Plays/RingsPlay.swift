import SwiftUI

/// 고리 쌓기 — 흔들 받침 위 막대와 크기가 다른 고리 다섯. 고리를 막대 위로 끌어다 놓으면 주르륵 내려간다.
/// 어떤 순서든 끼워지지만 작은 고리 위에 얹힌 큰 고리는 건들건들한다. 막대 끝 공을 누르면 고리가 모두 쏟아진다.
/// 큰 것부터 차례로 쌓으면 환호. 창가 깔개 위에 놓인 나무 장난감.
final class RingsPlay: ToyModel {
    private struct Ring {
        var size: Int, paint: QaPaint          // size 0이 가장 크다
        var x = 0.0, y = 0.0, vx = 0.0, vy = 0.0, slot = 0
        var state = 0                         // 0 바닥, 1 손에 들림, 2 막대를 타고 내려가는 중, 3 꽂힘, 4 날아가는 중
        var t = 0.0, fx = 0.0, fy = 0.0, rot = 0.0, bump = 9.0, lie = 1.0, wait = 0.0
    }
    private var clock = Clock(), sparks = Sparks()
    private var W = 0.0, H = 0.0
    private var pad: Bool { Qa.pad(W, H) }
    private var u: Double { pad ? 500 : min(W, H) }     // 장난감 크기의 기준(아이패드에서는 손 크기 그대로)
    private var rings: [Ring] = []
    private var stack: [Int] = []                 // 아래부터 꽂힌 고리
    private var holds: [Int: Int] = [:]
    private var rock = 0.0, rockV = 0.0, ballBump = 9.0, doneT = -1.0
    private var gaze: CGPoint?, gazeT = 9.0
    private let paints: [QaPaint] = QaPaint.five

    private var wide: Bool { W > H * 1.15 }
    private var cx: Double { W / 2 }
    private var floorY: Double { H * (pad ? (W > H ? 0.52 : 0.58) : wide ? 0.5 : 0.52) }
    private var baseY: Double { pad ? H * (W > H ? 0.66 : 0.71) : H * (wide ? 0.75 : 0.635) }
    private var pegH: Double { pad ? 430 : wide ? H * 0.57 : min(H * 0.44, u * 0.9) }
    private var th: Double { pegH * 0.152 }
    private var ballR: Double { max(26, u * 0.075) }
    private func rw(_ size: Int) -> Double { u * (0.2 - 0.022 * Double(size)) }
    private func slotAt(_ i: Int) -> CGPoint {
        if pad {
            let p: [(Double, Double)] = [(-350, -30), (-225, 115), (355, -20), (235, 120), (0, 190)]
            return CGPoint(x: cx + p[i].0, y: baseY + p[i].1)
        }
        let p: [(Double, Double)] = wide ? [(0.11, 0.63), (0.27, 0.8), (0.11, 0.93), (0.89, 0.65), (0.74, 0.86)]
                                         : [(0.26, 0.755), (0.74, 0.755), (0.5, 0.84), (0.25, 0.925), (0.75, 0.925)]
        return CGPoint(x: W * p[i].0, y: H * p[i].1)
    }
    /// 막대에 n번째로 꽂힌 고리의 가운데 높이
    private func levelY(_ n: Int) -> Double { baseY - th * 0.5 - th * (Double(n) + 0.5) }
    private var ball: CGPoint { CGPoint(x: cx + sin(rock) * pegH, y: baseY - pegH * cos(rock) - ballR * 0.6) }

    private func scatter(recolor: Bool) {
        let slots = [0, 1, 2, 3, 4].shuffled(), cs = recolor ? paints.shuffled() : rings.map { $0.paint }
        var k = 0
        for i in stack.reversed() + rings.indices.filter({ !stack.contains($0) }) {
            rings[i].slot = slots[i]; rings[i].paint = cs[i]
            if rings[i].state == 3 || rings[i].state == 2 { rings[i].state = 4; rings[i].t = 0; rings[i].wait = Double(k) * 0.07; rings[i].fx = rings[i].x; rings[i].fy = rings[i].y; k += 1 }
        }
        stack = []
    }

    func tick(_ date: Date, _ size: CGSize) {
        let fresh = W == 0
        W = size.width; H = size.height
        let dt = clock.step(date); sparks.tick(dt)
        if fresh {
            let cs = paints.shuffled(), slots = [0, 1, 2, 3, 4].shuffled()
            rings = (0..<5).map { let s = slotAt(slots[$0]); return Ring(size: $0, paint: cs[$0], x: s.x, y: s.y, slot: slots[$0]) }
            if Qa.demo == 1 || Qa.demo == 2 {                            // (확인용) 쌓는 중 / 다 쌓은 순간
                let n = Qa.demo == 1 ? 3 : 5
                for i in 0..<n { stack.append(i); rings[i].state = 3; rings[i].x = cx; rings[i].y = levelY(i); rings[i].lie = 0 }
                if Qa.demo == 1 { rings[3].state = 1; rings[3].x = cx + u * 0.2; rings[3].y = baseY - pegH - th * 1.6; holds[-1] = 3; gaze = CGPoint(x: rings[3].x, y: rings[3].y); gazeT = -99 }
                else { doneT = 0; Cheer.win(&sparks, cx, baseY - pegH * 0.6) }
            }
        }
        ballBump += dt; gazeT += dt
        rockV += (-rock * 60 - rockV * 3.2) * dt; rock += rockV * dt
        for i in rings.indices {
            var r = rings[i]; r.bump += dt
            switch r.state {
            case 0:
                let s = slotAt(r.slot)
                r.vx += ((s.x - r.x) * 120 - r.vx * 13) * dt; r.vy += ((s.y - r.y) * 120 - r.vy * 13) * dt
                r.x += r.vx * dt; r.y += r.vy * dt
                r.rot += (0 - r.rot) * min(1, dt * 8); r.lie += (1 - r.lie) * min(1, dt * 8)
            case 1: r.lie += (1 - r.lie) * min(1, dt * 10); r.rot += (0 - r.rot) * min(1, dt * 7)
            case 2:
                let n = stack.firstIndex(of: i) ?? 0, ty = levelY(n)
                r.x += (cx - r.x) * min(1, dt * 18); r.vy += 2600 * dt; r.y += r.vy * dt
                r.lie += (0 - r.lie) * min(1, dt * 16); r.rot += (0 - r.rot) * min(1, dt * 16)
                if r.y >= ty {
                    r.y = ty; r.state = 3; r.bump = 0; r.lie = 0
                    S.wood(PENTA[n + 1], 0.7); Haptic.buzz(7); rockV += (Bool.random() ? 1 : -1) * 0.5
                    for (m, j) in stack.enumerated() where j != i && rings[j].state == 3 { rings[j].bump = -0.03 * Double(n - m) }   // 아래 고리들도 차례로 움찔
                    landed(i, n)
                }
            case 3:
                let n = stack.firstIndex(of: i) ?? 0
                r.x = cx; r.y += (levelY(n) - r.y) * min(1, dt * 14)
            case 4:
                if r.wait > 0 { r.wait -= dt; break }
                r.t += dt / 0.62
                let s = slotAt(r.slot), e = min(1, r.t), q = Qa.smooth(e)
                r.x = r.fx + (s.x - r.fx) * q; r.y = r.fy + (s.y - r.fy) * q - sin(e * .pi) * u * 0.3
                r.rot = (1 - e) * 2.6 * (i % 2 == 0 ? 1 : -1); r.lie += (1 - r.lie) * min(1, dt * 8)
                if r.t >= 1 { r.state = 0; r.bump = 0; r.vx = 0; r.vy = 0; S.wood(PENTA[4 - r.size], 0.3) }
            default: break
            }
            rings[i] = r
        }
        if doneT >= 0 { doneT += dt; if doneT > 2.5, Qa.demo != 2 { doneT = -1; S.boing(PENTA[3], 0.5); rockV += 1.2; scatter(recolor: true) } }
    }

    private func landed(_ i: Int, _ n: Int) {
        World.shared.add(1.5)
        sparks.burst(cx, levelY(n), n: 5, speed: 120, colors: [rings[i].paint.c, .cream])
        guard stack.count == 5, n == 4 else { return }
        if stack == [0, 1, 2, 3, 4] { doneT = 0; Cheer.win(&sparks, cx, baseY - pegH * 0.6) } else { Cheer.good(2) }
    }
    /// 아래 고리보다 커서 건들거리는가
    private func wobbly(_ n: Int) -> Bool { n > 0 && rings[stack[n]].size < rings[stack[n - 1]].size }

    /// 도톰한 나무 고리. lie가 1이면 눕혀 놓아 가운데 구멍이 보이고, 0이면 막대에 꽂힌 옆모습.
    private func ring(_ ctx: GraphicsContext, _ r: Ring, _ x: Double, _ y: Double, _ rot: Double, lift: Bool = false) {
        var g = ctx
        let w = rw(r.size), j = Qa.jelly(r.bump, 0.4, 24) * 0.16, hh = th * (1 + 0.3 * r.lie)
        g.translateBy(x: x, y: y + th / 2); g.rotate(by: .radians(rot)); g.scaleBy(x: (lift ? 1.07 : 1) * (1 + j), y: (lift ? 1.07 : 1) * (1 - j)); g.translateBy(x: 0, y: -th / 2)
        let body = Qa.rr(-w, -hh / 2, w * 2, hh, hh / 2)
        Qa.solid(g, body, r.paint)
        g.fill(Qa.rr(-w * 0.78, -hh * 0.38, w * 1.56, hh * 0.15, hh * 0.08), with: .color(.white.opacity(0.3)))
        if r.lie > 0.05 {                                               // 구멍: 안쪽 벽이 살짝 보인다
            let hw = w * 0.46, hr = hh * 0.2 * r.lie, hy = -hh * 0.06
            g.fill(ellipsePath(0, hy, hw, hr), with: .color(r.paint.deep))
            var c = g
            c.clip(to: ellipsePath(0, hy, hw, hr))
            c.fill(ellipsePath(0, hy + hr * 0.75, hw, hr), with: .color(r.paint.lo))
            g.stroke(ellipsePath(0, hy + 1.5, hw, hr), with: .color(.white.opacity(0.22)), lineWidth: 2)
        }
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        let T = clock.T, fy = floorY
        // 놀이방 창가: 줄무늬 벽, 창문과 커튼, 깃발 줄, 마루와 둥근 깔개
        Qa.wall(ctx, W, H, floorY: fy, hex: 0xdcebe0, pattern: 2, tint: 0xffffff, strength: 0.3)
        Qa.wainscot(ctx, W, floorY: fy, height: min(110, H * 0.11))
        Qa.planks(ctx, W, H, floorY: fy, hex: 0xe4c595)
        if pad {
            Qa.window(ctx, CGRect(x: W * 0.09, y: H * 0.11, width: 280, height: 300), t: T, curtain: 0xf4c9a8)
            Qa.shelf(ctx, W * 0.8, H * 0.24, 270, items: [(.bear, -0.55, 34), (.rocket, 0.05, 30), (.ball, 0.6, 24)], t: T)
            Qa.picture(ctx, CGRect(x: W * 0.74, y: H * 0.3, width: 120, height: 100), kind: 3, tilt: -0.03)
            Qa.picture(ctx, CGRect(x: W * 0.74 + 140, y: H * 0.31, width: 84, height: 100), kind: 2, tilt: 0.04)
            Qa.bunting(ctx, CGPoint(x: -30, y: H * 0.035), CGPoint(x: W + 30, y: H * 0.045), sag: 60, n: 15, t: T)
            Qa.basket(ctx, W * 0.1, fy + 34, 70, t: T, toys: [.ball, .duck]); Qa.plant(ctx, W * 0.93, fy + 30, 74, t: T)
            Qa.blocks(ctx, W * 0.83, fy + 40, 44)
            Qa.sunPatch(ctx, W * 0.3, fy + 30, 300, 220, skew: 0.9, 0.16)
        } else if wide {
            Qa.window(ctx, CGRect(x: W * 0.07, y: H * 0.1, width: W * 0.19, height: H * 0.26), t: T, curtain: 0xf4c9a8)
            Qa.picture(ctx, CGRect(x: W * 0.74, y: H * 0.1, width: W * 0.1, height: H * 0.2), kind: 3, tilt: -0.03)
            Qa.picture(ctx, CGRect(x: W * 0.86, y: H * 0.13, width: W * 0.07, height: H * 0.17), kind: 2, tilt: 0.04)
            Qa.plant(ctx, W * 0.96, fy + 12, u * 0.14, t: T); Qa.basket(ctx, W * 0.36, fy + 10, u * 0.1, t: T, toys: [.ball])
        } else {
            Qa.window(ctx, CGRect(x: W * 0.1, y: H * 0.14, width: W * 0.32, height: H * 0.19), t: T, curtain: 0xf4c9a8)
            Qa.picture(ctx, CGRect(x: W * 0.66, y: H * 0.15, width: W * 0.24, height: H * 0.1), kind: 3, tilt: -0.03)
            Qa.picture(ctx, CGRect(x: W * 0.7, y: H * 0.28, width: W * 0.16, height: H * 0.085), kind: 2, tilt: 0.04)
            Qa.bunting(ctx, CGPoint(x: -20, y: H * 0.045), CGPoint(x: W + 20, y: H * 0.055), sag: 34, n: 9, t: T)
            Qa.basket(ctx, W * 0.12, fy + 14, u * 0.11, t: T, toys: [.ball, .duck]); Qa.plant(ctx, W * 0.9, fy + 12, u * 0.13, t: T)
        }
        let rugC = pad ? baseY + 85 : wide ? baseY + (H - baseY) * 0.25 : baseY + (H - baseY) * 0.42
        Qa.rug(ctx, cx, rugC, pad ? 540 : W * (wide ? 0.6 : 0.62), pad ? 205 : (H - fy) * (wide ? 0.4 : 0.47), [0xf2c4ae, 0xf8ead2, 0xf6dccb, 0xf8ead2])

        func loose(_ back: Bool) {
            for r in rings where r.state == 0 && (slotAt(r.slot).y < baseY) == back {
                Qa.contact(ctx, r.x, r.y + th * 0.62, rw(r.size) * 1.02, 0.2, flat: 0.16)
                ring(ctx, r, r.x, r.y + sin(T * 1.8 + Double(r.size)) * 1.5, r.rot)
            }
        }
        loose(true)
        // 흔들 받침과 막대(받침 바닥을 축으로 기운다)
        let bw = u * 0.27, pw = max(18, u * 0.062)
        Qa.contact(ctx, cx, baseY + th * 0.5, bw * 1.05, 0.24, flat: 0.13)
        var g = ctx
        g.translateBy(x: cx, y: baseY + th * 0.45); g.rotate(by: .radians(rock)); g.translateBy(x: -cx, y: -(baseY + th * 0.45))
        Qa.wood(g, Qa.rr(cx - pw / 2, baseY - pegH, pw, pegH, pw / 2), Qa.beech, vertical: true, seed: 5)
        if !holds.isEmpty, stack.count < 5 { Qa.glow(g, cx, baseY - pegH - ballR * 0.6, ballR * 2.3, T, Color(hex: 0xfff2b0), 0.9) }     // 여기에 끼워요
        var base = Path()
        base.move(to: CGPoint(x: cx - bw, y: baseY - th * 0.3))
        base.addLine(to: CGPoint(x: cx + bw, y: baseY - th * 0.3))
        base.addCurve(to: CGPoint(x: cx - bw, y: baseY - th * 0.3), control1: CGPoint(x: cx + bw * 0.8, y: baseY + th * 0.75), control2: CGPoint(x: cx - bw * 0.8, y: baseY + th * 0.75))
        Qa.wood(g, base, Qa.oak, seed: 9)
        Qa.wood(g, Qa.rr(cx - bw * 1.03, baseY - th * 0.52, bw * 2.06, th * 0.36, th * 0.18), Qa.maple, seed: 2, grain: 0.6)
        for (n, i) in stack.enumerated() where rings[i].state == 3 {
            let wob = wobbly(n) ? sin(T * 3.2 + Double(n)) * 0.09 + rockV * 0.25 : 0
            ring(g, rings[i], rings[i].x, rings[i].y, wob)
        }
        // 막대 끝 공(누르면 다 쏟아진다): 손가락을 보고, 고리가 내려오면 놀라고, 다 쌓으면 뿌듯해한다
        let by = baseY - pegH - ballR * 0.6, bb = 1 + Qa.jelly(ballBump, 0.5, 20) * 0.22 + sin(T * 2.4) * 0.02
        let falling = rings.contains { $0.state == 2 }
        Qa.ball(g, cx, by, ballR * bb, .coral)
        Qa.face(g, cx, by + ballR * 0.05, k: ballR * 0.95 * bb, t: T, look: gazeT < 2.5 ? Qa.look(ball.x, ball.y, gaze) : CGPoint(x: sin(T * 0.5) * 0.4, y: 0.3),
                mood: doneT >= 0 ? 3 : falling || ballBump < 0.4 ? 1 : !holds.isEmpty ? 2 : 0)
        loose(false)
        for r in rings where r.state == 2 || (r.state == 4 && r.wait <= 0) { ring(ctx, r, r.x, r.y, r.rot) }
        for r in rings where r.state == 4 && r.wait > 0 { ring(g, r, r.x, r.y, 0) }
        for r in rings where r.state == 1 {
            Qa.lifted(ctx, 1) { l in self.ring(l, r, r.x, r.y, r.rot, lift: true) }
        }
        sparks.draw(ctx)
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        if phase != .ended { gaze = p; gazeT = 0 }
        switch phase {
        case .began:
            if hypot(p.x - ball.x, p.y - ball.y) < max(36, ballR * 1.4) {
                ballBump = 0; rockV += 1.4; Haptic.buzz(8)
                if stack.isEmpty { S.boing(PENTA[4], 0.5) } else { S.boing(PENTA[2], 0.7); S.knock(.wood, 0.7); doneT = -1; scatter(recolor: false) }
                return
            }
            var best = -1, bd = 1.0
            for (i, r) in rings.enumerated() where r.state == 0 || (r.state == 3 && stack.last == i) {
                let d = hypot((r.x - p.x) / (rw(r.size) + 14), (r.y - p.y) / max(36, th * 0.95)); if d < bd { bd = d; best = i }
            }
            if best >= 0, doneT < 0 {
                if rings[best].state == 3 { stack.removeLast() }
                holds[id] = best; rings[best].state = 1; rings[best].x = p.x; rings[best].y = p.y - th * 1.2; rings[best].bump = 0
                rings[best].vx = 0; rings[best].vy = 0
                S.pop(); S.wood(PENTA[4 - rings[best].size] * 2, 0.25); Haptic.buzz(5)
            } else if abs(p.x - cx) < u * 0.27, p.y > baseY - pegH, p.y < baseY + th {
                rockV += p.x < cx ? 1.1 : -1.1; S.knock(.wood, 0.5); Haptic.buzz(4)
                for i in stack { rings[i].bump = 0 }
            } else {
                S.tick(Int.random(in: 0...4)); Haptic.buzz(3); sparks.add(0, p.x, p.y, vy: -140, life: 0.6, c: paints.randomElement()!.c)
            }
        case .moved:
            guard let i = holds[id] else { return }
            let nx = clamp(p.x, 20, W - 20)
            rings[i].rot = clamp(rings[i].rot + (nx - rings[i].x) * 0.006, -0.3, 0.3)
            rings[i].x = nx; rings[i].y = clamp(p.y - th * 1.2, H * 0.09, H - th)
        case .ended:
            guard let i = holds.removeValue(forKey: id) else { return }
            let r = rings[i]
            if abs(r.x - cx) < max(u * 0.17, rw(r.size) * 0.95), r.y < baseY, stack.count < 5 {
                rings[i].state = 2; rings[i].vy = 200; rings[i].y = min(r.y, baseY - pegH - th * 0.2)
                stack.append(i); S.tick(r.size)
            } else {
                rings[i].state = 0; rings[i].bump = 0; S.wood(PENTA[4 - r.size], 0.35)
            }
        }
    }
}

extension Play {
    static let rings = Play(id: "rings", name: "고리 쌓기", hint: "고리를 막대에 끼워요.", make: { Qa.toy(RingsPlay()) }) { g, t in
        // 흔들 받침, 고리 둘은 꽂혀 있고 하나가 통통 내려앉는다. 꼭대기 공이 웃는다.
        var c = g
        c.translateBy(x: 50, y: 86); c.rotate(by: .radians(sin(t * 1.6) * 0.05)); c.translateBy(x: -50, y: -86)
        Qa.wood(c, Qa.rr(46, 22, 8, 60, 4), Qa.beech, grain: 0)
        var base = Path()
        base.move(to: CGPoint(x: 20, y: 80)); base.addLine(to: CGPoint(x: 80, y: 80)); base.addQuadCurve(to: CGPoint(x: 20, y: 80), control: CGPoint(x: 50, y: 96))
        Qa.wood(c, base, Qa.oak, grain: 0)
        Qa.solid(c, Qa.rr(22, 66, 56, 14, 7), .coral); Qa.solid(c, Qa.rr(27, 52, 46, 14, 7), .mustard)
        let up = abs(sin(t * 2)) * 10
        Qa.solid(c, Qa.rr(32, 38 - up, 36, 14, 7), .sky)
        Qa.ball(c, 50, 18, 9, .coral)
        Qa.face(c, 50, 18.5, k: 7.5, t: t, blush: false)
    }
}
