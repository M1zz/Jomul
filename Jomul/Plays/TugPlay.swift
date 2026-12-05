import SwiftUI

/// 줄다리기(혼자서도, 둘이서도): 운동회 날 잔디밭. 줄 가운데 깃발이 달렸고 양쪽에 동물 편이 있다. 화면 왼쪽 반·오른쪽 반이 통째로 당기는 판이라
/// (아래의 큰 북 단추가 그 표시다), 톡 칠 때마다 그쪽으로 줄이 조금 끌려온다(여러 손가락, 두 아이가 양쪽에서 마구 두드려도 된다).
/// 깃발이 금을 넘으면 끌려간 편이 앞으로 데굴 넘어지며 웃고, 모두 일어나 함께 폴짝거린다. 혼자 하면 맞은편이 살살 버틴다. 심판 토끼가 가운데서 지켜본다.
final class TugPlay: ToyModel {
    private static let pool: [K] = [.bear, .penguin, .frog, .dino, .sheep, .duck, .chick, .robot, .turtle, .owl]
    private var clock = Clock(), sparks = Sparks(), ref = QeFriend(.bunny, hat: 4, tint: .mustard)
    private var W = 0.0, H = 0.0
    private var u: Double { Qe.unit(W, H) }
    private var wide: Bool { Qg.wide(W, H) }
    private var pad: Bool { Qe.pad(W, H) }
    private var k: Double { clamp(u * 0.125, 46, 66) }
    /// 줄이 끌려가는 폭. 좁은 화면에서는 끝까지 끌려가도 맨 바깥 동물이 화면 안에 남게 줄인다
    private var range: Double { max(18, min(W * 0.1, 96, W / 2 - 6 - gap - Double(n - 1) * step - k * 1.15)) }
    private var feet: Double { H * (wide ? 0.62 : 0.6) }
    private var hz: Double { feet - k * 1.7 }                               // 잔디밭이 시작되는 높이
    private var n: Int { W > 640 ? 3 : 2 }
    private var gap: Double { min(W * 0.15, k * 2.0) }
    private var step: Double { min(W * 0.125, k * 1.7) }
    private var padR: Double { clamp(u * 0.13, 44, 72) }                    // 북 단추
    private func padAt(_ side: Int) -> (x: Double, y: Double) {
        let s = side == 0 ? -1.0 : 1.0
        return wide && !pad ? (W / 2 + s * W * 0.4, H * 0.82) : (W / 2 + s * min(W * 0.26, 260), feet + (H - feet) * 0.6)
    }
    private var teams: [[K]] = [[], []]
    private var pos = 0.0, vel = 0.0
    private var kick = [9.0, 9.0], idle = [9.0, 9.0], flash = [0.0, 0.0], auto = [0.0, 0.0], press = [QbSpring(), QbSpring()]
    private var doneT = -1.0, winner = 0, round = 0, confT = 0.0, demoed = false

    init() { pick() }
    private func pick() { let p = Self.pool.shuffled(); teams = [Array(p[0..<3]), Array(p[3..<6])] }

    /// side: 0 왼쪽, 1 오른쪽
    private func pull(_ side: Int, _ power: Double, by hand: Bool) {
        let s = side == 0 ? -1.0 : 1.0
        vel += s * power; kick[side] = 0
        if hand { idle[side] = 0; flash[side] = 1; press[side].v -= 9; Haptic.buzz(5) }
        S.drum(side == 0 ? 82 : 110, hand ? 0.55 : 0.3); S.tick(side * 3)
        let x = W / 2 + pos * range + s * (gap + step * 0.5)
        sparks.add(6, x, feet, vx: -s * 50, vy: -20, life: 0.6, size: 0.7)
    }

    func tick(_ date: Date, _ size: CGSize) {
        W = Double(size.width); H = Double(size.height)
        let dt = clock.step(date); sparks.tick(dt); ref.tick(dt)
        if !demoed {
            demoed = true
            if Qe.demo == 1 { pos = 0.62; vel = 0.5; kick[1] = 0.1; flash[1] = 1; idle = [0, 0] }      // (확인용) 오른쪽이 당기는 중
            if Qe.demo == 2 { pos = 1; winner = 1; doneT = 0.3; ref.cheer() }                           // (확인용) 오른쪽이 이겼다
        }
        if Qe.demo == 1 { pos = 0.62; kick[1] = min(kick[1], 0.15); flash[1] = 0.8; idle = [0, 0] } else if Qe.demo == 2 { doneT = min(doneT, 1.2) }
        for i in 0..<2 { kick[i] += dt; idle[i] += dt; flash[i] = max(0, flash[i] - dt * 4); press[i].step(0, dt, k: 260, c: 14) }
        ref.watch(W / 2 + pos * range * 3, feet - k, from: W / 2, hz + k * 0.45, k: k * 0.7)
        if doneT >= 0 {
            doneT += dt; confT += dt
            if confT > 0.1, doneT < 2 { confT = 0; sparks.add(4, Double.random(in: 0...W), -10, vx: Double.random(in: -40...40), vy: 70, life: 2.4, c: [.coral, .mustard, .sky, .sage][Int.random(in: 0...3)]) }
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
            winner = pos < 0 ? 0 : 1; doneT = 0; vel = 0; ref.cheer()
            Cheer.win(&sparks, W / 2 + (winner == 0 ? -1 : 1) * (gap + step), feet - k * 2)
            for j in 0..<4 { DispatchQueue.main.asyncAfter(deadline: .now() + 0.2 + Double(j) * 0.16) { S.boing(PENTA[5 + j % 2 * 2], 0.4) } }   // 깔깔
            S.thock()
        }
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        guard phase == .began else { return }
        let side = p.x < W / 2 ? 0 : 1
        if doneT >= 0 {   // 쉬는 동안에도 두드리면 폴짝
            kick[side] = 0; flash[side] = 0.6; press[side].v -= 9; S.boing(PENTA[side * 2 + 3], 0.4); Haptic.buzz(4)
            sparks.add(0, p.x, p.y, vy: -120, life: 0.6, c: side == 0 ? .coral : .sky, size: 0.7); return
        }
        pull(side, 0.55, by: true)
        sparks.add(0, p.x, p.y, vx: (side == 0 ? -1 : 1) * 90, vy: -60, life: 0.5, c: side == 0 ? .coral : .sky, size: 0.7)
    }

    // MARK: 그리기

    private func drawField(_ ctx: GraphicsContext) {
        let T = clock.T, s = u
        Qg.skyHills(ctx, W, H, hz: hz, t: T)
        Qe.sun(ctx, W * (wide ? 0.21 : 0.18), H * (wide ? 0.24 : 0.22), clamp(s * 0.06, 22, 40), t: T)
        Qb.bunting(ctx, CGPoint(x: -20, y: H * (wide ? 0.12 : 0.13)), CGPoint(x: W + 20, y: H * (wide ? 0.12 : 0.13)), sag: clamp(s * 0.035, 12, 24), n: max(7, Int(W / 60)), size: clamp(s * 0.06, 20, 32), T: T)
        for (f, kk, leaf) in [(0.06, 0.2, UInt32(0x5fbf7a)), (0.3, 0.15, 0x7ccf9f), (0.72, 0.16, 0x5fbf7a), (0.95, 0.21, 0x7ccf9f)] { Qe.tree(ctx, W * f, hz + s * 0.015, clamp(s * kk * 0.7, 30, 84), t: T, leaf: leaf, shadow: false) }
        // 잔디(깎은 줄무늬)와 금
        ctx.fill(Path(CGRect(x: -BLEED, y: hz, width: W + BLEED * 2, height: H - hz + BLEED)), with: .linearGradient(Gradient(colors: [Color(hex: 0xa9dfa8), Color(hex: 0x86cf98)]), startPoint: CGPoint(x: 0, y: hz), endPoint: CGPoint(x: 0, y: H)))
        let sw = clamp(s * 0.2, 70, 120)
        var x = W / 2 - sw * 12; var j = 0
        while x < W + BLEED { if j % 2 == 0 { ctx.fill(Path(CGRect(x: x, y: hz, width: sw, height: H - hz + BLEED)), with: .color(.white.opacity(0.07))) }; x += sw; j += 1 }
        ctx.fill(Path(CGRect(x: -BLEED, y: hz, width: W + BLEED * 2, height: 5)), with: .color(.white.opacity(0.25)))
        for (dx, c) in [(-1.0, Color.coral), (0.0, Color.white), (1.0, Color.sky)] {
            let lx = W / 2 + dx * range, top = feet + k * 0.2, len = k * 0.8
            ctx.fill(Path(roundedRect: CGRect(x: lx - 5, y: top, width: 10, height: len), cornerRadius: 5), with: .color(c.opacity(dx == 0 ? 0.75 : 0.9)))
        }
        for i in 0..<(pad ? 12 : 6) { let fx = Qg.rnd(i, 0.618) * W, fy = feet + k * 1.4 + Qg.rnd(i, 0.371) * (H - feet - k * 1.4); Qe.tuft(ctx, fx, fy, clamp(s * 0.03, 11, 18), c: Color(hex: 0x6fc98a, opacity: 0.8), t: T) }
    }

    /// 북 단추: 누르면 푹 들어갔다 튀어 오르고 둘레에 빛이 번진다
    private func drawPad(_ ctx: GraphicsContext, _ side: Int) {
        let p = padAt(side), r = padR, c: UInt32 = side == 0 ? Qb.coral : Qb.sky, s = side == 0 ? -1.0 : 1.0, dip = clamp(-press[side].x, -0.3, 1) * r * 0.16, T = clock.T
        if flash[side] > 0 { ctx.stroke(ellipsePath(p.x, p.y, r * (1.1 + (1 - flash[side]) * 0.5), r * (1.1 + (1 - flash[side]) * 0.5) * 0.8), with: .color(Color(hex: c, opacity: flash[side] * 0.6)), lineWidth: 6) }
        else if doneT < 0, idle[side] > 2.5 { Qe.glow(ctx, p.x, p.y, r * 1.5, .white, t: T + Double(side), o: 0.5) }
        ctx.fill(ellipsePath(p.x, p.y + r * 0.3, r * 1.12, r * 0.8), with: .color(.black.opacity(0.1)))
        ctx.fill(ellipsePath(p.x, p.y + r * 0.22, r * 1.06, r * 0.8), with: .color(Color(hex: 0xb58a58)))
        ctx.fill(ellipsePath(p.x, p.y + r * 0.1, r * 1.06, r * 0.8), with: .color(.beech))
        ctx.fill(ellipsePath(p.x, p.y + r * 0.06 + dip, r * 0.9, r * 0.66), with: .color(Qb.dark(c, 0.25)))
        ctx.fill(ellipsePath(p.x, p.y - r * 0.06 + dip, r * 0.9, r * 0.66), with: .color(Color(hex: c)))
        ctx.fill(ellipsePath(p.x - r * 0.3, p.y - r * 0.34 + dip, r * 0.34, r * 0.12, -0.2), with: .color(.white.opacity(0.35)))
        for j in 0..<2 {                                                      // 바깥으로 당기라는 굵은 화살
            let q = (T * 0.9 + Double(j) * 0.5).truncatingRemainder(dividingBy: 1), ax = p.x + s * r * (-0.25 + Double(j) * 0.36 + q * 0.08), a = r * 0.24
            var ar = Path(); ar.move(to: CGPoint(x: ax - s * a * 0.6, y: p.y - r * 0.06 + dip - a)); ar.addLine(to: CGPoint(x: ax + s * a * 0.5, y: p.y - r * 0.06 + dip)); ar.addLine(to: CGPoint(x: ax - s * a * 0.6, y: p.y - r * 0.06 + dip + a))
            ctx.stroke(ar, with: .color(.white.opacity(0.75 + 0.25 * sin(q * .pi))), style: StrokeStyle(lineWidth: max(6, r * 0.13), lineCap: .round, lineJoin: .round))
        }
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        let T = clock.T
        drawField(ctx)
        // 심판 토끼(이긴 쪽으로 손을 든다)
        let won = doneT >= 0
        ref.draw(ctx, W / 2, hz + k * 0.45, k: k * 0.7, armL: won && winner == 0 ? 2.6 : (kick[0] < 0.3 ? 1.6 : 0.42), armR: won && winner == 1 ? 2.6 : (kick[1] < 0.3 ? 1.6 : 0.42))
        let cx = W / 2 + pos * range, ry = feet - k * 0.5
        let strain = min(1, abs(vel) * 2 + (kick[0] < 0.3 || kick[1] < 0.3 ? 0.6 : 0))
        for side in 0..<2 {
            let s = side == 0 ? -1.0 : 1.0, lost = doneT >= 0 && winner != side
            for i in (0..<n).reversed() {
                let x = cx + s * (gap + Double(i) * step)
                let tug = kick[side] < 0.3 ? sin(kick[side] / 0.3 * .pi) : 0
                var ang = s * (0.16 + tug * 0.22) + sin(T * 22 + Double(i) * 2) * 0.025 * strain + sin(T * 2 + Double(i)) * 0.02
                var hop = 0.0
                if doneT >= 0 {
                    let down = Qe.ease(doneT / 0.35) - Qe.ease((doneT - 1.4) / 0.4)
                    ang = lost ? -s * 1.35 * down : s * (0.16 + 0.3 * down)
                    if lost { ang += sin(doneT * 14 + Double(i)) * 0.06 * down }   // 웃느라 들썩
                    if doneT > 1.8 || !lost { hop = abs(sin(doneT * 8 + Double(i) * 0.9)) * k * 0.55 * (lost ? 1 : min(1, doneT)) }
                    if tug > 0 { hop += tug * k * 0.4 }
                }
                Qe.shadow(ctx, x, feet + k * 0.04, k * 0.8, o: 0.11)
                var g = ctx; g.translateBy(x: x, y: feet - hop); g.rotate(by: .radians(ang)); g.scaleBy(x: 1 + tug * 0.06, y: 1 - tug * 0.06)
                g.thing(teams[side][i], 0, 0, k: k, t: T, a: doneT > 1.8 ? (doneT * 1.3).truncatingRemainder(dividingBy: 1) : tug * 0.5, flip: side == 0, shadow: false)
            }
        }
        // 줄과 깃발
        let half = gap + Double(n - 1) * step + k * 1.3, rw = clamp(k * 0.24, 8, 13)
        var rope = Path(); rope.move(to: CGPoint(x: cx - half, y: ry))
        rope.addQuadCurve(to: CGPoint(x: cx + half, y: ry), control: CGPoint(x: cx, y: ry + (1 - strain) * k * 0.25 + sin(T * 30) * strain * 1.5))
        ctx.stroke(rope.offsetBy(dx: 0, dy: rw * 0.3), with: .color(Color(hex: 0x9a744a)), style: StrokeStyle(lineWidth: rw, lineCap: .round))
        ctx.stroke(rope, with: .color(Color(hex: 0xe6cba3)), style: StrokeStyle(lineWidth: rw, lineCap: .round))
        ctx.stroke(rope, with: .color(Color(hex: 0xc79f6a)), style: StrokeStyle(lineWidth: rw, lineCap: .butt, dash: [rw * 0.5, rw * 0.9], dashPhase: -pos * range))
        let fy = ry + (1 - strain) * k * 0.12, d = ctx.pen(cx, fy, k: k), sway = sin(T * 3) * 0.08 - vel * 0.15
        Qe.solid(d.g, d.path([(-0.36, 0.08), (0.36, 0.08), (sway, 1.1)]), .coral, under: k * 0.06); d.e(sway * 0.4, 0.42, 0.11, 0.11, Color(hex: 0xfdf3e2))
        Qb.ball(ctx, cx, fy, k * 0.2, Qb.mustard)
        for side in 0..<2 { drawPad(ctx, side) }
        sparks.draw(ctx)
    }
}

extension Play {
    static let tug = Play(id: "tug", name: "줄다리기", hint: "화면 양쪽을 두드려 줄을 당겨요.", make: { QeHost.make { TugPlay() } }) { g, t in
        let dx = sin(t * 1.6) * 6, lean = sin(t * 1.6) * 0.12
        for (x, kind, flip, s) in [(20.0, K.bear, true, -1.0), (80.0, K.duck, false, 1.0)] {
            var c = g; c.translateBy(x: x + dx, y: 86); c.rotate(by: .radians(s * 0.18 + lean))
            c.thing(kind, 0, 0, k: 14, t: t, flip: flip, shadow: false)
        }
        var rope = Path(); rope.move(to: CGPoint(x: 14 + dx, y: 73)); rope.addQuadCurve(to: CGPoint(x: 86 + dx, y: 73), control: CGPoint(x: 50 + dx, y: 75))
        g.stroke(rope, with: .color(Color(hex: 0x9a744a)), style: StrokeStyle(lineWidth: 4, lineCap: .round))
        g.stroke(rope, with: .color(Color(hex: 0xe6cba3)), style: StrokeStyle(lineWidth: 2.4, lineCap: .round, dash: [2.5, 3]))
        let f = g.pen(50 + dx, 73, k: 14)
        f.p([(-0.36, 0.05), (0.36, 0.05), (-lean * 2, 1.0)], .coral); f.e(0, 0, 0.2, 0.2, .mustard)
        g.fill(Path(roundedRect: CGRect(x: 48.5, y: 78, width: 3, height: 10), cornerRadius: 1.5), with: .color(.white.opacity(0.9)))
    }
}
