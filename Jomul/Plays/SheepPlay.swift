import SwiftUI

/// 양 몰이: 손가락이 양치기 개다. 양은 손가락에서 달아나고(서로 조금 떨어지고, 개가 멀어지면 느려져 풀을 뜯는다),
/// 열린 문으로 몰아넣으면 매애 울고 울타리 등이 하나씩 켜진다. 다섯 마리가 다 들어가면 문이 닫히고 잠들었다가,
/// 우르르 뛰쳐나오고 우리는 맞은편으로 옮겨 간다.
final class SheepPlay: ToyModel {
    private struct Sheep { var x = 0.0, y = 0.0, vx = 0.0, vy = 0.0; var slot = -1; var flip = false; var ph = Double.random(in: 0...6); var joy = 9.0 }
    private var clock = Clock(), sparks = Sparks()
    private var W = 0.0, H = 0.0
    private var u: Double { min(W, H) }
    private var k: Double { u * 0.055 }
    private var top: Double { H * 0.09 + k * 2.2 }
    private var flock: [Sheep] = []
    private var fingers: [Int: CGPoint] = [:]
    private var dog = CGPoint.zero, dogFlip = false, bark = 9.0
    private var pen = CGRect.zero, gate = CGPoint.zero, inward = (0.0, 0.0), gw = 0.0
    private var round = 0, doneT = -1.0, gateA = 1.0, count = 0, puff = 0.0

    /// 우리 자리: 세로 화면은 위/아래, 가로 화면은 오른쪽/왼쪽을 판마다 번갈아
    private func layout() {
        let odd = round % 2 == 1
        if H >= W {
            pen = CGRect(x: W * 0.2, y: odd ? H * 0.76 : H * 0.12, width: W * 0.6, height: H * 0.2)
            gate = CGPoint(x: W / 2, y: odd ? pen.minY : pen.maxY); inward = (0, odd ? 1 : -1)
        } else {
            pen = CGRect(x: odd ? W * 0.03 : W * 0.77, y: H * 0.22, width: W * 0.2, height: H * 0.6)
            gate = CGPoint(x: odd ? pen.maxX : pen.minX, y: pen.midY); inward = (odd ? -1 : 1, 0)
        }
        gw = max(48, u * 0.14)
    }
    private func scatter() {
        flock = []; count = 0; doneT = -1; gateA = 1
        let keep = pen.insetBy(dx: -k * 2, dy: -k * 2)
        while flock.count < 5 {
            let p = CGPoint(x: Double.random(in: k * 2...(W - k * 2)), y: Double.random(in: top...(H - k)))
            if !keep.contains(p) { flock.append(Sheep(x: p.x, y: p.y)) }
        }
        dog = CGPoint(x: W / 2, y: H / 2)
    }
    private func slot(_ i: Int) -> CGPoint {
        let cols = pen.width > pen.height ? 3 : 2, rows = cols == 3 ? 2 : 3
        return CGPoint(x: pen.minX + pen.width * (Double(i % cols) + 0.5 + (i / cols == rows - 1 && cols == 3 ? 0.5 : 0)) / Double(cols),
                       y: pen.minY + pen.height * (Double(i / cols) + 0.92) / Double(rows))
    }

    func tick(_ date: Date, _ size: CGSize) {
        let fresh = W != Double(size.width) || H != Double(size.height)
        W = Double(size.width); H = Double(size.height)
        let dt = clock.step(date); sparks.tick(dt); bark += dt
        if fresh { layout(); scatter() }
        gateA += ((doneT >= 0 ? 0 : 1) - gateA) * min(1, dt * 5)
        if doneT >= 0 {
            doneT += dt; puff += dt
            if puff > 0.55, doneT > 0.8 { puff = 0; let q = slot(Int.random(in: 0..<5)); sparks.add(6, q.x, q.y - k * 1.6, vy: -30, life: 1.3, size: 0.6) }
            if doneT > 3.4 {   // 우르르 뛰쳐나온다. 우리는 맞은편으로
                for i in flock.indices {
                    let a = Double.random(in: 0...TAU)
                    flock[i].slot = -1; flock[i].joy = 0
                    flock[i].vx = -inward.0 * u * 0.9 + cos(a) * u * 0.5; flock[i].vy = -inward.1 * u * 0.9 + sin(a) * u * 0.5
                }
                sparks.burst(pen.midX, pen.midY, n: 10, kind: 4); S.animal(1); S.boing(PENTA[4], 0.5)
                round += 1; count = 0; doneT = -1; layout()
            }
        }
        let R = u * 0.42, dogs = fingers.values.map { CGPoint(x: $0.x, y: $0.y - u * 0.05) }
        for i in flock.indices {
            var s = flock[i]; s.joy += dt
            if s.slot >= 0 {
                let q = slot(s.slot); s.x += (q.x - s.x) * min(1, dt * 5); s.y += (q.y - s.y) * min(1, dt * 5)
                flock[i] = s; continue
            }
            var ax = 0.0, ay = 0.0
            for d in dogs {   // 개에게서 달아난다(가까울수록 세게)
                let dx = s.x - d.x, dy = s.y - d.y, r = max(1, hypot(dx, dy))
                if r < R { let f = (1 - r / R) * u * 7; ax += dx / r * f; ay += dy / r * f }
            }
            for j in flock.indices where j != i && flock[j].slot < 0 {   // 서로 조금 떨어진다
                let dx = s.x - flock[j].x, dy = s.y - flock[j].y, r = max(1, hypot(dx, dy))
                if r < k * 2.6 { let f = (1 - r / (k * 2.6)) * u * 3; ax += dx / r * f; ay += dy / r * f }
            }
            let gx = gate.x - s.x, gy = gate.y - s.y, gr = max(1, hypot(gx, gy))
            if !dogs.isEmpty, gr < gw * 1.6, hypot(s.vx, s.vy) > u * 0.05 {   // 문 앞에서는 살짝 빨려 든다
                ax += (gx / gr + inward.0) * u * 1.6; ay += (gy / gr + inward.1) * u * 1.6
            }
            ax += cos(clock.T * 0.4 + s.ph * 3) * u * 0.05; ay += sin(clock.T * 0.33 + s.ph * 5) * u * 0.05   // 풀 뜯으며 어슬렁
            let damp = exp(-2.6 * dt)
            s.vx = (s.vx + ax * dt) * damp; s.vy = (s.vy + ay * dt) * damp
            let sp = hypot(s.vx, s.vy), cap = u * 0.85
            if sp > cap { s.vx *= cap / sp; s.vy *= cap / sp }
            let px = s.x, py = s.y
            s.x = clamp(s.x + s.vx * dt, k * 1.4, W - k * 1.4); s.y = clamp(s.y + s.vy * dt, top, H - k * 0.5)
            if abs(s.vx) > u * 0.04 { s.flip = s.vx > 0 }
            if pen.contains(CGPoint(x: s.x, y: s.y)) {
                let along = inward.0 == 0 ? abs(s.x - gate.x) : abs(s.y - gate.y)
                let depth = (s.x - gate.x) * inward.0 + (s.y - gate.y) * inward.1
                if doneT < 0, along < gw * 0.95, depth < k * 2 {   // 문으로 들어왔다
                    s.slot = count; s.joy = 0; count += 1
                    S.animal(1); Cheer.good(count); sparks.hearts(s.x, s.y - k * 2, n: 1)
                    if count == flock.count { doneT = 0; puff = 0; Cheer.win(&sparks, pen.midX, pen.midY); S.knock(.wood, 0.6) }
                } else if !pen.contains(CGPoint(x: s.x, y: py)) { s.y = py; s.vy *= -0.4 }   // 울타리에 막히면 따라 미끄러진다
                else if !pen.contains(CGPoint(x: px, y: s.y)) { s.x = px; s.vx *= -0.4 }
                else { s.x = px; s.y = py; s.vx *= -0.4; s.vy *= -0.4 }
            }
            flock[i] = s
        }
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        switch phase {
        case .began:
            fingers[id] = p; bark = 0
            S.drum(PENTA[2] * 0.6, 0.45); Haptic.buzz(4)
            for j in 0..<4 { sparks.add(3, p.x, p.y, vx: Double(j - 2) * 50 + 25, vy: -160, life: 0.5, c: Color(hex: 0x6fc98a)) }
        case .moved: fingers[id] = p
        case .ended: fingers[id] = nil
        }
        if phase != .ended {
            let q = CGPoint(x: p.x, y: clamp(p.y - u * 0.05, top, H))
            if abs(q.x - dog.x) > 3 { dogFlip = q.x > dog.x }
            dog = q
        }
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        Backdrops.outdoor(ctx, W, H, hz: 0.1, t: clock.T)
        for i in 0..<16 {   // 풀포기와 작은 꽃
            let x = (Double(i) * 0.618 + 0.11).truncatingRemainder(dividingBy: 1) * W, y = H * 0.16 + (Double(i) * 0.371).truncatingRemainder(dividingBy: 1) * H * 0.8
            let d = ctx.pen(x, y, k: k), sw = sin(clock.T * 1.3 + Double(i)) * 0.08
            for s in [-1.0, 0.0, 1.0] { d.l([(s * 0.12, 0), (s * 0.3 + sw, -0.4)], Color(hex: 0x6fc98a), 0.08) }
            if i % 4 == 0 { d.e(0.3, -0.3, 0.12, 0.12, i % 8 == 0 ? .cream : .mustard) }
        }
        // 우리: 짚 바닥, 울타리, 문, 등
        ctx.fill(Path(roundedRect: pen, cornerRadius: k * 0.5), with: .color(Color(hex: 0xe9d3ad, opacity: 0.8)))
        let tan = (-inward.1, inward.0), c = [CGPoint(x: pen.minX, y: pen.minY), CGPoint(x: pen.maxX, y: pen.minY), CGPoint(x: pen.maxX, y: pen.maxY), CGPoint(x: pen.minX, y: pen.maxY)]
        let g0 = CGPoint(x: gate.x - tan.0 * gw, y: gate.y - tan.1 * gw), g1 = CGPoint(x: gate.x + tan.0 * gw, y: gate.y + tan.1 * gw)
        var rails = Path()
        for i in 0..<4 {
            let a = c[i], b = c[(i + 1) % 4]
            if abs((b.x - a.x) * (gate.y - a.y) - (b.y - a.y) * (gate.x - a.x)) < 1 {
                let near0 = hypot(a.x - g0.x, a.y - g0.y) < hypot(a.x - g1.x, a.y - g1.y)
                rails.move(to: a); rails.addLine(to: near0 ? g0 : g1); rails.move(to: near0 ? g1 : g0); rails.addLine(to: b)
            } else { rails.move(to: a); rails.addLine(to: b) }
        }
        ctx.volume(pen) { l in
            l.stroke(rails, with: .color(.beech), style: StrokeStyle(lineWidth: k * 0.34, lineCap: .round))
            for q in c + [g0, g1] { l.fill(ellipsePath(q.x, q.y, k * 0.3, k * 0.3), with: .color(.walnut)) }
            let a = gateA * 1.3, end = CGPoint(x: g0.x + (tan.0 * cos(a) - inward.0 * sin(a)) * gw * 2, y: g0.y + (tan.1 * cos(a) - inward.1 * sin(a)) * gw * 2)
            var door = Path(); door.move(to: g0); door.addLine(to: end)
            l.stroke(door, with: .color(.coral), style: StrokeStyle(lineWidth: k * 0.3, lineCap: .round))
        }
        let depth = inward.0 == 0 ? pen.height : pen.width, span = (inward.0 == 0 ? pen.width : pen.height) / 5.6
        for i in 0..<5 {
            let x = gate.x + inward.0 * depth + tan.0 * Double(i - 2) * span, y = gate.y + inward.1 * depth + tan.1 * Double(i - 2) * span
            let lit = i < count, pulse = lit ? 1 + sin(clock.T * 4 + Double(i)) * 0.08 : 1
            if lit { ctx.fill(ellipsePath(x, y, k * 0.75 * pulse, k * 0.75 * pulse), with: .color(Color.mustard.opacity(0.35))) }
            ctx.fill(ellipsePath(x, y, k * 0.4, k * 0.4), with: .color(lit ? .mustard : Color(hex: 0xfbf6ea)))
            ctx.stroke(ellipsePath(x, y, k * 0.4, k * 0.4), with: .color(.walnut), lineWidth: 2)
        }
        // 양과 개(아래쪽에 있는 것이 앞)
        let asleep = doneT > 0.8
        for s in flock.sorted(by: { $0.y < $1.y }) {
            let run = hypot(s.vx, s.vy) / u, hop = s.slot < 0 ? abs(sin(clock.T * 14 + s.ph)) * min(1, run * 3) * k * 0.35 : 0
            let breathe = asleep && s.slot >= 0 ? 0.8 + sin(clock.T * 2 + s.ph) * 0.04 : 1 + sin(clock.T * 2.2 + s.ph) * 0.03
            ctx.thing(.sheep, s.x, s.y - hop, k: k, t: clock.T, a: s.joy < 0.5 ? s.joy / 0.5 : 0, flip: s.flip, sy: breathe)
        }
        drawDog(ctx)
        sparks.draw(ctx)
    }

    private func drawDog(_ ctx: GraphicsContext) {
        let hop = bark < 0.25 ? sin(bark / 0.25 * .pi) * k * 0.5 : 0, y = dog.y + k * 0.4 - hop
        Backdrops.shadow(ctx, dog.x, dog.y + k * 0.45, k * 0.8)
        var g = ctx; g.translateBy(x: dog.x, y: y); g.scaleBy(x: dogFlip ? -1 : 1, y: 1)
        g.volume(CGRect(x: -k * 1.3, y: -k * 2, width: k * 2.6, height: k * 2.2)) { l in
            let d = Pen(g: l, k: k * 1.15), wag = sin(clock.T * (fingers.isEmpty ? 5 : 16)) * 0.2
            d.l([(0.5, -0.7), (0.85 + wag, -1.15)], .ink, 0.14)
            for x in [-0.32, 0.32] { d.r(x - 0.08, -0.35, 0.16, 0.35, 0.06, .ink) }
            d.e(0.05, -0.6, 0.62, 0.4, Color(hex: 0xfbf6ea)); d.e(0.3, -0.68, 0.34, 0.3, .ink)
            d.e(-0.5, -1.02, 0.36, 0.33, Color(hex: 0xfbf6ea)); d.e(-0.3, -1.22, 0.16, 0.24, .ink, 0.5)
            d.e(-0.86, -0.95, 0.09, 0.07, .ink); d.eyes(-0.58, -1.08, 0, 0.06)
            if bark < 0.25 { d.e(-0.72, -0.82, 0.1, 0.12, .coral) } else { d.smile(-0.66, -0.88, 0.1) }
        }
    }
}

extension Play {
    static let sheep = Play(id: "sheep", name: "양 몰이", hint: "양을 살살 몰아 우리에 넣어요.", make: { SheepPlay() }) { g, t in
        let d = g.pen(72, 86, k: 16)
        d.l([(-0.9, -0.5), (0.9, -0.5)], .beech, 0.14); d.l([(-0.9, -1.0), (0.9, -1.0)], .beech, 0.14)
        for x in [-0.9, 0.0, 0.9] { d.r(x - 0.1, -1.3, 0.2, 1.3, 0.06, .walnut) }
        g.thing(.sheep, 34 + sin(t * 1.4) * 5, 86, k: 15, t: t, flip: true, shadow: false)
    }
}
