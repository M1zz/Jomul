import SwiftUI

/// 고리 쌓기 — 흔들 받침 위 막대와 크기가 다른 고리 다섯. 고리를 막대 위로 끌어다 놓으면 주르륵 내려간다.
/// 어떤 순서든 끼워지지만 작은 고리 위에 얹힌 큰 고리는 건들건들한다. 막대 끝 공을 누르면 고리가 모두 쏟아진다.
/// 큰 것부터 차례로 쌓으면 환호.
final class RingsPlay: ToyModel {
    private struct Ring {
        var size: Int, color: Color           // size 0이 가장 크다
        var x = 0.0, y = 0.0, slot = 0
        var state = 0                         // 0 바닥, 1 손에 들림, 2 막대를 타고 내려가는 중, 3 꽂힘, 4 날아가는 중
        var vy = 0.0, t = 0.0, fx = 0.0, fy = 0.0, rot = 0.0, bump = 9.0
    }
    private var clock = Clock(), sparks = Sparks()
    private var W = 0.0, H = 0.0
    private var u: Double { min(W, H) }
    private var rings: [Ring] = []
    private var stack: [Int] = []                 // 아래부터 꽂힌 고리
    private var holds: [Int: Int] = [:]
    private var rock = 0.0, rockV = 0.0, ballBump = 9.0, doneT = -1.0
    private let paints: [Color] = [.coral, .mustard, .sage, .sky, .plum]

    private var wide: Bool { W > H * 1.15 }
    private var cx: Double { W / 2 }
    private var baseY: Double { H * (wide ? 0.88 : 0.9) }
    private var pegH: Double { wide ? H * 0.55 : min(H * 0.5, u * 0.75) }
    private var th: Double { pegH * 0.15 }
    private var ballR: Double { max(24, u * 0.065) }
    private func rw(_ size: Int) -> Double { u * (0.19 - 0.022 * Double(size)) }
    private func slotAt(_ i: Int) -> CGPoint {
        let p: [(Double, Double)] = wide ? [(0.13, 0.42), (0.27, 0.68), (0.12, 0.88), (0.8, 0.46), (0.84, 0.82)]
                                         : [(0.25, 0.17), (0.73, 0.2), (0.3, 0.3), (0.74, 0.33), (0.5, 0.42)]
        return CGPoint(x: W * p[i].0, y: H * p[i].1)
    }
    /// 막대에 n번째로 꽂힌 고리의 가운데 높이
    private func levelY(_ n: Int) -> Double { baseY - th * 0.45 - th * (Double(n) + 0.5) }
    private var ball: CGPoint { CGPoint(x: cx + sin(rock) * pegH, y: baseY - pegH * cos(rock) - ballR * 0.6) }

    private func scatter(recolor: Bool) {
        let slots = [0, 1, 2, 3, 4].shuffled(), cs = recolor ? paints.shuffled() : rings.map { $0.color }
        for i in rings.indices {
            rings[i].slot = slots[i]; rings[i].color = cs[i]
            if rings[i].state == 3 || rings[i].state == 2 { rings[i].state = 4; rings[i].t = 0; rings[i].fx = rings[i].x; rings[i].fy = rings[i].y }
        }
        stack = []
    }

    func tick(_ date: Date, _ size: CGSize) {
        let fresh = W == 0
        W = size.width; H = size.height
        let dt = clock.step(date); sparks.tick(dt)
        if fresh {
            let cs = paints.shuffled(), slots = [0, 1, 2, 3, 4].shuffled()
            rings = (0..<5).map { let s = slotAt(slots[$0]); return Ring(size: $0, color: cs[$0], x: s.x, y: s.y, slot: slots[$0]) }
        }
        ballBump += dt
        rockV += (-rock * 60 - rockV * 3.2) * dt; rock += rockV * dt
        for i in rings.indices {
            var r = rings[i]; r.bump += dt
            switch r.state {
            case 0:
                let s = slotAt(r.slot), k = min(1, dt * 8)
                r.x += (s.x - r.x) * k; r.y += (s.y - r.y) * k; r.rot += (0 - r.rot) * k
            case 2:
                let n = stack.firstIndex(of: i) ?? 0, ty = levelY(n)
                r.x += (cx - r.x) * min(1, dt * 18); r.vy += 2600 * dt; r.y += r.vy * dt
                if r.y >= ty {
                    r.y = ty; r.state = 3; r.bump = 0
                    S.wood(PENTA[n + 1], 0.7); Haptic.buzz(7); rockV += (Bool.random() ? 1 : -1) * 0.5
                    landed(i, n)
                }
            case 3:
                let n = stack.firstIndex(of: i) ?? 0
                r.x = cx; r.y += (levelY(n) - r.y) * min(1, dt * 14)
            case 4:
                r.t += dt / 0.6
                let s = slotAt(r.slot), e = min(1, r.t)
                r.x = r.fx + (s.x - r.fx) * e; r.y = r.fy + (s.y - r.fy) * e - sin(e * .pi) * u * 0.22
                r.rot = (1 - e) * 2.4 * (i % 2 == 0 ? 1 : -1)
                if r.t >= 1 { r.state = 0; r.bump = 0; S.wood(PENTA[4 - r.size], 0.3) }
            default: break
            }
            rings[i] = r
        }
        if doneT >= 0 { doneT += dt; if doneT > 2.5 { doneT = -1; S.boing(PENTA[3], 0.5); scatter(recolor: true) } }
    }

    private func landed(_ i: Int, _ n: Int) {
        World.shared.add(1.5)
        guard stack.count == 5, n == 4 else { return }
        if stack == [0, 1, 2, 3, 4] { doneT = 0; Cheer.win(&sparks, cx, baseY - pegH * 0.6) } else { Cheer.good(2) }
    }
    /// 아래 고리보다 커서 건들거리는가
    private func wobbly(_ n: Int) -> Bool { n > 0 && rings[stack[n]].size < rings[stack[n - 1]].size }

    private func ring(_ ctx: GraphicsContext, _ r: Ring, _ x: Double, _ y: Double, _ rot: Double, lift: Bool = false) {
        var g = ctx
        let w = rw(r.size), sq = r.bump < 0.25 ? 1 - sin(r.bump / 0.25 * .pi) * 0.18 : 1
        g.translateBy(x: x, y: y); g.rotate(by: .radians(rot)); g.scaleBy(x: (lift ? 1.06 : 1) * (2 - sq), y: (lift ? 1.06 : 1) * sq)
        let rect = CGRect(x: -w, y: -th / 2, width: w * 2, height: th)
        g.volume(rect) { l in
            l.fill(Path(roundedRect: rect, cornerRadius: th / 2), with: .color(r.color))
            l.fill(Path(roundedRect: CGRect(x: -w * 0.8, y: -th * 0.34, width: w * 1.6, height: th * 0.2), cornerRadius: th * 0.1), with: .color(.white.opacity(0.32)))
            l.fill(Path(roundedRect: CGRect(x: -w * 0.9, y: th * 0.22, width: w * 1.8, height: th * 0.2), cornerRadius: th * 0.1), with: .color(.black.opacity(0.1)))
        }
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        Backdrops.room(ctx, W, H, wall: 0xe8f1ea, floor: 0xe6cfa6, floorY: wide ? 0.3 : 0.1)
        for r in rings where r.state == 0 { Backdrops.shadow(ctx, r.x, r.y + th * 0.55, rw(r.size) * 0.95); ring(ctx, r, r.x, r.y + sin(clock.T * 1.8 + Double(r.size)) * 2, r.rot) }
        // 흔들 받침과 막대(받침 바닥을 축으로 기운다)
        Backdrops.shadow(ctx, cx, baseY + 3, u * 0.24)
        var g = ctx
        g.translateBy(x: cx, y: baseY); g.rotate(by: .radians(rock)); g.translateBy(x: -cx, y: -baseY)
        let pw = max(10, u * 0.035), bw = u * 0.22
        g.volume(CGRect(x: cx - bw, y: baseY - pegH, width: bw * 2, height: pegH)) { l in
            l.fill(Path(roundedRect: CGRect(x: cx - pw / 2, y: baseY - pegH, width: pw, height: pegH), cornerRadius: pw / 2), with: .color(.beech))
            var base = Path()
            base.move(to: CGPoint(x: cx - bw, y: baseY - th * 0.45))
            base.addLine(to: CGPoint(x: cx + bw, y: baseY - th * 0.45))
            base.addQuadCurve(to: CGPoint(x: cx - bw, y: baseY - th * 0.45), control: CGPoint(x: cx, y: baseY + th * 0.55))
            l.fill(base, with: .color(.wood))
            l.fill(Path(roundedRect: CGRect(x: cx - bw, y: baseY - th * 0.62, width: bw * 2, height: th * 0.3), cornerRadius: th * 0.15), with: .color(.beech))
        }
        for (n, i) in stack.enumerated() where rings[i].state == 3 {
            let wob = wobbly(n) ? sin(clock.T * 3.2 + Double(n)) * 0.09 + rockV * 0.25 : 0
            ring(g, rings[i], rings[i].x, rings[i].y, wob)
        }
        // 막대 끝 공(누르면 다 쏟아진다)
        let by = baseY - pegH - ballR * 0.6, bb = ballBump < 0.3 ? 1 + sin(ballBump / 0.3 * .pi) * 0.25 : 1 + sin(clock.T * 2.4) * 0.03
        let d = g.pen(cx, by, k: ballR * bb)
        d.e(0, 0, 1, 1, .coral); d.e(-0.3, -0.36, 0.3, 0.18, .white.opacity(0.35), -0.5)
        d.eyes(0, -0.05, 0.36, 0.12); d.smile(0, 0.25, 0.2)
        for r in rings where r.state == 2 || r.state == 4 { ring(ctx, r, r.x, r.y, r.rot) }
        for r in rings where r.state == 1 { ring(ctx, r, r.x, r.y, 0, lift: true) }
        sparks.draw(ctx)
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        switch phase {
        case .began:
            if hypot(p.x - ball.x, p.y - ball.y) < max(34, ballR * 1.5) {
                ballBump = 0; rockV += 1.4; Haptic.buzz(8)
                if stack.isEmpty { S.boing(PENTA[4], 0.5) } else { S.boing(PENTA[2], 0.7); S.knock(.wood, 0.7); doneT = -1; scatter(recolor: false) }
                return
            }
            var best = -1, bd = 1.0
            for (i, r) in rings.enumerated() where r.state == 0 || (r.state == 3 && stack.last == i) {
                let d = hypot((r.x - p.x) / (rw(r.size) + 14), (r.y - p.y) / max(34, th * 0.9)); if d < bd { bd = d; best = i }
            }
            if best >= 0, doneT < 0 {
                if rings[best].state == 3 { stack.removeLast() }
                holds[id] = best; rings[best].state = 1; rings[best].x = p.x; rings[best].y = p.y - th * 1.1
                S.pop(); Haptic.buzz(5)
            } else if abs(p.x - cx) < u * 0.24, p.y > baseY - pegH {
                rockV += p.x < cx ? 1.1 : -1.1; S.knock(.wood, 0.5); Haptic.buzz(4)
            } else {
                S.tick(Int.random(in: 0...4)); sparks.add(0, p.x, p.y, vy: -140, life: 0.6, c: paints.randomElement()!)
            }
        case .moved:
            guard let i = holds[id] else { return }
            rings[i].x = clamp(p.x, 20, W - 20); rings[i].y = clamp(p.y - th * 1.1, H * 0.09, H - th)
        case .ended:
            guard let i = holds.removeValue(forKey: id) else { return }
            let r = rings[i]
            if abs(r.x - cx) < max(u * 0.16, rw(r.size) * 0.9), r.y < baseY, stack.count < 5 {
                rings[i].state = 2; rings[i].vy = 200; rings[i].y = min(r.y, baseY - pegH - th * 0.2)
                stack.append(i); S.tick(r.size)
            } else {
                rings[i].state = 0; rings[i].bump = 0; S.wood(PENTA[4 - r.size], 0.35)
            }
        }
    }
}

extension Play {
    static let rings = Play(id: "rings", name: "고리 쌓기", hint: "고리를 막대에 끼워요.", make: { RingsPlay() }) { g, t in
        let d = g.pen(50, 86, k: 20)
        d.r(-0.12, -3.1, 0.24, 3.1, 0.12, .beech); d.r(-1.5, -0.3, 3.0, 0.4, 0.2, .wood)
        d.r(-1.3, -0.9, 2.6, 0.6, 0.3, .coral); d.r(-1.0, -1.5, 2.0, 0.6, 0.3, .mustard)
        d.r(-0.7, -2.2 - abs(sin(t * 2)) * 0.6, 1.4, 0.6, 0.3, .sky)
        d.e(0, -3.2, 0.3, 0.3, .coral)
    }
}
