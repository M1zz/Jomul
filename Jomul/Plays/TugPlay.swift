import SwiftUI

/// 줄다리기(혼자서도, 둘이서도): 줄 가운데 깃발이 달렸고 양쪽에 동물 편이 있다. 화면 왼쪽 반·오른쪽 반이 통째로 당기는 판이라,
/// 톡 칠 때마다 그쪽으로 줄이 조금 끌려온다(여러 손가락, 두 아이가 양쪽에서 마구 두드려도 된다). 깃발이 금을 넘으면
/// 끌려간 편이 앞으로 데굴 넘어지며 웃고, 모두 일어나 함께 폴짝거린다. 혼자 하면 맞은편이 살살 버틴다.
final class TugPlay: ToyModel {
    private static let pool: [K] = [.bear, .penguin, .frog, .dino, .sheep, .duck, .chick, .robot, .turtle, .owl]
    private var clock = Clock(), sparks = Sparks()
    private var W = 0.0, H = 0.0
    private var u: Double { min(W, H) }
    private var k: Double { u * 0.07 }
    private var range: Double { W * 0.1 }
    private var feet: Double { H * 0.72 }
    private var teams: [[K]] = [[], []]
    private var pos = 0.0, vel = 0.0
    private var kick = [9.0, 9.0], idle = [9.0, 9.0], flash = [0.0, 0.0], auto = [0.0, 0.0]
    private var doneT = -1.0, winner = 0, round = 0

    init() { pick() }
    private func pick() { let p = Self.pool.shuffled(); teams = [Array(p[0..<3]), Array(p[3..<6])] }

    /// side: 0 왼쪽, 1 오른쪽
    private func pull(_ side: Int, _ power: Double, by hand: Bool) {
        let s = side == 0 ? -1.0 : 1.0
        vel += s * power; kick[side] = 0
        if hand { idle[side] = 0; flash[side] = 1; Haptic.buzz(5) }
        S.drum(side == 0 ? 82 : 110, hand ? 0.55 : 0.3); S.tick(side * 3)
        let x = W / 2 + pos * range + s * W * 0.2
        sparks.add(6, x, feet, vx: -s * 50, vy: -20, life: 0.6, size: 0.7)
    }

    func tick(_ date: Date, _ size: CGSize) {
        W = Double(size.width); H = Double(size.height)
        let dt = clock.step(date); sparks.tick(dt)
        for i in 0..<2 { kick[i] += dt; idle[i] += dt; flash[i] = max(0, flash[i] - dt * 4) }
        if doneT >= 0 {
            doneT += dt
            if doneT > 1.5 { pos += (0 - pos) * min(1, dt * 3) }   // 일어나 제자리로
            if doneT > 3.2 { doneT = -1; round += 1; pos = 0; vel = 0; idle = [9, 9]; pick() }
            return
        }
        vel *= exp(-4 * dt); pos = clamp(pos + vel * dt, -1.05, 1.05)
        // 혼자 놀 때: 가만있는 편이 살살 당겨 버틴다(금을 넘기지는 않는다)
        for side in 0..<2 {
            let s = side == 0 ? -1.0 : 1.0
            guard idle[side] > 1.2, idle[1 - side] < 3, pos * s < 0.5 else { auto[side] = 0; continue }
            auto[side] += dt
            if auto[side] > 0.6 { auto[side] = 0; pull(side, 0.3, by: false) }
        }
        if abs(pos) >= 1 {   // 깃발이 금을 넘었다
            winner = pos < 0 ? 0 : 1; doneT = 0; vel = 0
            Cheer.win(&sparks, W / 2 + (winner == 0 ? -1 : 1) * W * 0.25, feet - k * 2)
            for j in 0..<4 { DispatchQueue.main.asyncAfter(deadline: .now() + 0.2 + Double(j) * 0.16) { S.boing(PENTA[5 + j % 2 * 2], 0.4) } }   // 깔깔
            S.thock()
        }
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        guard phase == .began else { return }
        let side = p.x < W / 2 ? 0 : 1
        if doneT >= 0 {   // 쉬는 동안에도 두드리면 폴짝
            kick[side] = 0; flash[side] = 0.6; S.boing(PENTA[side * 2 + 3], 0.4); Haptic.buzz(4)
            sparks.add(0, p.x, p.y, vy: -120, life: 0.6, c: side == 0 ? .coral : .sky, size: 0.7); return
        }
        pull(side, 0.55, by: true)
        sparks.add(0, p.x, p.y, vx: (side == 0 ? -1 : 1) * 90, vy: -60, life: 0.5, c: side == 0 ? .coral : .sky, size: 0.7)
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        Backdrops.outdoor(ctx, W, H, hz: 0.58, t: clock.T)
        ctx.thing(.cloud, W * 0.22 + sin(clock.T * 0.2) * W * 0.04, H * 0.26, k: u * 0.06, t: clock.T, shadow: false)
        ctx.thing(.cloud, W * 0.76 - sin(clock.T * 0.17) * W * 0.04, H * 0.2, k: u * 0.05, t: clock.T, shadow: false)
        // 당기는 판: 왼쪽 반은 주홍, 오른쪽 반은 파랑. 두드리면 번쩍
        for side in 0..<2 {
            let c: Color = side == 0 ? .coral : .sky, s = side == 0 ? -1.0 : 1.0
            ctx.fill(Path(CGRect(x: side == 0 ? -BLEED : W / 2, y: H * 0.58, width: W / 2 + BLEED, height: H + BLEED)), with: .color(c.opacity(0.1 + flash[side] * 0.22)))
            for j in 0..<3 {   // 바깥으로 당기라는 화살 무늬
                let q = (clock.T * 0.8 + Double(j) / 3).truncatingRemainder(dividingBy: 1), x = W / 2 + s * W * (0.2 + q * 0.22), y = H * 0.9, a = u * 0.035
                var p = Path(); p.move(to: CGPoint(x: x - s * a, y: y - a)); p.addLine(to: CGPoint(x: x, y: y)); p.addLine(to: CGPoint(x: x - s * a, y: y + a))
                ctx.stroke(p, with: .color(c.opacity(0.55 * sin(q * .pi))), style: StrokeStyle(lineWidth: u * 0.018, lineCap: .round, lineJoin: .round))
            }
        }
        // 땅의 금: 가운데와 양쪽 이기는 금
        for (dx, c) in [(-1.0, Color.coral), (0.0, Color.white), (1.0, Color.sky)] {
            ctx.fill(Path(roundedRect: CGRect(x: W / 2 + dx * range - 3, y: feet - k * 0.5, width: 6, height: k * 1.3), cornerRadius: 3), with: .color(c.opacity(dx == 0 ? 0.7 : 0.9)))
        }
        let cx = W / 2 + pos * range, n = W > H ? 3 : 2, gap = W * 0.18, step = min(W * 0.14, k * 2.3), ry = feet - k * 0.8
        let strain = min(1, abs(vel) * 2 + (kick[0] < 0.3 || kick[1] < 0.3 ? 0.6 : 0))
        for side in 0..<2 {
            let s = side == 0 ? -1.0 : 1.0, lost = doneT >= 0 && winner != side
            for i in (0..<n).reversed() {
                let x = cx + s * (gap + Double(i) * step)
                let tug = kick[side] < 0.3 ? sin(kick[side] / 0.3 * .pi) : 0
                var ang = s * (0.16 + tug * 0.22) + sin(clock.T * 22 + Double(i) * 2) * 0.025 * strain + sin(clock.T * 2 + Double(i)) * 0.02
                var hop = 0.0
                if doneT >= 0 {
                    let down = clamp(doneT / 0.35, 0, 1) - clamp((doneT - 1.4) / 0.4, 0, 1)
                    ang = lost ? -s * 1.35 * down : s * (0.16 + 0.3 * down)
                    if lost { ang += sin(doneT * 14 + Double(i)) * 0.06 * down }   // 웃느라 들썩
                    if doneT > 1.8 || !lost { hop = abs(sin(doneT * 8 + Double(i) * 0.9)) * k * 0.55 * (lost ? 1 : min(1, doneT)) }
                    if tug > 0 { hop += tug * k * 0.4 }
                }
                Backdrops.shadow(ctx, x, feet + k * 0.04, k * 0.8)
                var g = ctx; g.translateBy(x: x, y: feet - hop); g.rotate(by: .radians(ang))
                g.thing(teams[side][i], 0, 0, k: k, t: clock.T, a: doneT > 1.8 ? (doneT * 1.3).truncatingRemainder(dividingBy: 1) : tug * 0.5, flip: side == 0, shadow: false)
            }
        }
        // 줄과 깃발
        let half = gap + Double(n - 1) * step + k * 1.3
        var rope = Path(); rope.move(to: CGPoint(x: cx - half, y: ry))
        rope.addQuadCurve(to: CGPoint(x: cx + half, y: ry), control: CGPoint(x: cx, y: ry + (1 - strain) * k * 0.25 + sin(clock.T * 30) * strain * 1.5))
        ctx.stroke(rope, with: .color(.walnut), style: StrokeStyle(lineWidth: k * 0.2, lineCap: .round))
        ctx.stroke(rope, with: .color(.beech), style: StrokeStyle(lineWidth: k * 0.12, lineCap: .round, dash: [k * 0.18, k * 0.18]))
        let fy = ry + (1 - strain) * k * 0.12, d = ctx.pen(cx, fy, k: k), sway = sin(clock.T * 3) * 0.08 - vel * 0.15
        d.e(0, 0, 0.16, 0.16, .mustard)
        d.p([(-0.3, 0.1), (0.3, 0.1), (sway, 0.95)], .coral); d.e(sway * 0.4, 0.38, 0.09, 0.09, .cream)
        sparks.draw(ctx)
    }
}

extension Play {
    static let tug = Play(id: "tug", name: "줄다리기", hint: "화면 양쪽을 두드려 줄을 당겨요.", make: { TugPlay() }) { g, t in
        let dx = sin(t * 1.6) * 6
        g.thing(.bear, 22 + dx, 86, k: 12, t: t, flip: true, shadow: false); g.thing(.duck, 78 + dx, 86, k: 12, t: t, shadow: false)
        var rope = Path(); rope.move(to: CGPoint(x: 18 + dx, y: 74)); rope.addLine(to: CGPoint(x: 82 + dx, y: 74))
        g.stroke(rope, with: .color(.walnut), style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
        g.pen(50 + dx, 74, k: 12).p([(-0.3, 0), (0.3, 0), (0, 0.8)], .coral)
    }
}
