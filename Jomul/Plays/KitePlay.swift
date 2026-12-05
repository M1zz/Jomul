import SwiftUI

/// 연 날리기: 언덕 위의 곰이 연줄을 잡고 있다. 하늘을 쓱 쓸면 그쪽으로 바람이 불어(바람 줄기가 보인다)
/// 연·구름·나뭇잎·바람개비를 민다. 연은 줄에 매인 채 묵직하게 끌려가고, 세게 불면 한 바퀴 돌고, 아래로 쓸면 곤두박질친다.
/// 위로 쓸면 구름 너머까지 올라가 새와 풍선을 만나고, 바람이 한동안 없으면 풀밭으로 살며시 내려앉는다.
final class KitePlay: ToyModel {
    private struct Streak { var x: Double, y: Double, vx: Double, vy: Double; var t = 0.0 }
    private struct Leaf { var x: Double, h: Double, floor: Double; var vx = 0.0, vh = 0.0; var rot = 0.0; var c: Color }
    private struct Bird { var x: Double, h: Double, dir: Double; var hop = 9.0 }

    private static let prizes: [K] = [.balloon, .star, .rainbow, .ufo, .plane, .moon]
    private var clock = Clock(), sparks = Sparks()
    private var W = 0.0, H = 0.0
    private var u: Double { min(W, H) }
    // 세상 좌표: x는 화면 그대로, h는 놀이 칸 바닥에서 위로 잰 높이(화면보다 높이 올라간다)
    private var kx = 0.0, kh = 0.0, vx = 0.0, vh = 0.0, ang = 1.1
    private var wx = 0.0, wy = 0.0                    // 바람(오른쪽·위쪽이 +)
    private var cam = 0.0, loopT = 9.0, loopDir = 1.0, pin = 0.0
    private var streaks: [Streak] = [], leaves: [Leaf] = [], birds: [Bird] = []
    private var clouds: [(x: Double, h: Double, k: Double)] = []
    private var prize = 0, prizeX = 0.0, prizeT = -1.0
    private var fingers: [Int: (x: Double, y: Double)] = [:]
    private var gust = 0.0, whoosh = 0.0

    private var rest: Double { H * 0.24 }
    private var top: Double { H * 1.95 }
    private func sy(_ h: Double) -> Double { H - h + cam }
    private var hand: (x: Double, y: Double) { (W * 0.2 + u * 0.04, sy(H * 0.2) - u * 0.05) }

    private func setup() {
        kx = W * 0.42; kh = rest; vx = 0; vh = 0; cam = 0; prizeX = W * 0.68
        clouds = (0..<4).map { (x: Double.random(in: 0...W), h: H * (0.95 + Double($0) * 0.13), k: u * Double.random(in: 0.06...0.09)) }
        birds = (0..<3).map { Bird(x: Double.random(in: 0...W), h: H * (1.5 + Double($0) * 0.14), dir: $0 % 2 == 0 ? 1 : -1) }
        leaves = (0..<7).map { let f = H * Double.random(in: 0.08...0.19); return Leaf(x: Double.random(in: 0...W), h: f, floor: f, c: [Color.coral, .mustard, .sage][$0 % 3]) }
    }

    func tick(_ date: Date, _ size: CGSize) {
        if leaves.isEmpty || abs(W - size.width) > 1 || abs(H - size.height) > 1 { W = size.width; H = size.height; setup() }
        let dt = clock.step(date), T = clock.T
        sparks.tick(dt)
        wx *= exp(-dt * 0.8); wy *= exp(-dt * 0.8)
        let wind = hypot(wx, wy)
        // 연: 바람을 따라가려 하고(묵직하게), 옆바람도 연을 띄운다. 바람이 없으면 살며시 가라앉는다
        vx += (wx - vx) * 1.6 * dt
        vh += ((wy + abs(wx) * 0.35 - vh) * 1.6 - 110) * dt
        kx += vx * dt; kh += vh * dt
        if kx < W * 0.08 { kx = W * 0.08; vx = abs(vx) * 0.4 } else if kx > W * 0.92 { kx = W * 0.92; vx = -abs(vx) * 0.4 }
        if kh <= rest {
            if vh < -160 { S.boing(PENTA[1], 0.4); Haptic.buzz(6); vh = -vh * 0.3 } else { vh = max(0, vh) }   // 곤두박질: 통
            kh = rest; vx *= exp(-dt * 4)
        }
        if kh > H * 2.15 { kh = H * 2.15; vh = min(0, vh) }
        cam += (clamp(kh - H * 0.62, 0, H * 1.3) - cam) * min(1, dt * 4)
        loopT += dt
        ang += ((kh <= rest + 1 && wind < 40 ? 1.1 : clamp(vx / 350, -0.9, 0.9)) - ang) * min(1, dt * 4)
        pin += (0.5 + wind * 0.02) * dt
        for i in streaks.indices { streaks[i].t += dt; streaks[i].x += streaks[i].vx * dt; streaks[i].y += streaks[i].vy * dt }
        streaks.removeAll { $0.t > 0.6 }
        for i in clouds.indices {
            clouds[i].x += (8 + wx * 0.12) * dt
            if clouds[i].x > W + 110 { clouds[i].x = -100 } else if clouds[i].x < -110 { clouds[i].x = W + 100 }
        }
        for i in birds.indices {
            birds[i].x += (birds[i].dir * 45 + wx * 0.06) * dt; birds[i].hop += dt
            if birds[i].x > W + 60 { birds[i].x = -50 } else if birds[i].x < -60 { birds[i].x = W + 50 }
            if birds[i].hop > 1.2, hypot(birds[i].x - kx, birds[i].h - kh) < u * 0.16 {   // 새가 반긴다
                birds[i].hop = 0; S.glass(PENTA[9] * 2, 0.25); S.glass(PENTA[7] * 2, 0.2); Haptic.buzz(4)
                sparks.add(5, birds[i].x, sy(birds[i].h) - 20, vy: -50, life: 1)
            }
        }
        for i in leaves.indices {
            leaves[i].vx += (wx * 0.6 - leaves[i].vx) * 2 * dt
            leaves[i].vh += ((wy * 0.4 + abs(wx) * 0.3 * sin(T * 3 + Double(i)) - leaves[i].vh) * 2 - 200) * dt
            leaves[i].x += leaves[i].vx * dt; leaves[i].h += leaves[i].vh * dt; leaves[i].rot += leaves[i].vx * dt * 0.03
            if leaves[i].h < leaves[i].floor { leaves[i].h = leaves[i].floor; leaves[i].vh = 0; leaves[i].vx *= exp(-dt * 3) }
            if leaves[i].x > W + 20 { leaves[i].x = -15 } else if leaves[i].x < -20 { leaves[i].x = W + 15 }
        }
        // 구름 너머의 친구를 만나면 환호, 잠시 뒤 다른 친구가 다른 자리에
        if prizeT < 0, hypot(kx - prizeX, kh - top) < u * 0.15 { prizeT = 0; Cheer.win(&sparks, prizeX, sy(top)); sparks.hearts(prizeX, sy(top) - u * 0.1) }
        if prizeT >= 0 {
            prizeT += dt
            if prizeT > 2.6 { prizeT = -1; prize = (prize + 1) % Self.prizes.count; prizeX = W * (kx < W / 2 ? 0.76 : 0.24) }
        }
    }

    // MARK: 그리기
    private var kite: (x: Double, y: Double, rot: Double) {
        let p = clamp(loopT / 0.9, 0, 1), r = u * 0.08
        return (kx + sin(p * TAU) * r * loopDir, sy(kh) - (1 - cos(p * TAU)) * r, ang + p * TAU * loopDir + sin(clock.T * 5) * 0.05)
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0, !leaves.isEmpty else { return }
        let T = clock.T, k = u * 0.07
        ctx.fill(Path(CGRect(x: -BLEED, y: -BLEED, width: W + BLEED * 2, height: H + BLEED * 2)), with: .color(Color(hex: 0xa9d8f0)))
        var land = ctx
        land.translateBy(x: 0, y: cam)
        Backdrops.outdoor(land, W, H, sky: (0xa9d8f0, 0xeaf5fa), hz: 0.72)
        for c in clouds { ctx.thing(.cloud, c.x, sy(c.h), k: c.k, t: T, shadow: false) }
        for b in birds { ctx.thing(.bird, b.x, sy(b.h) - abs(sin(b.hop * 9)) * (b.hop < 0.7 ? 12 : 0), k: u * 0.045, t: T + b.h, flip: b.dir < 0, shadow: false) }
        let pk = u * 0.07 * (prizeT >= 0 ? 1 + 0.25 * abs(sin(prizeT * 6)) : 1)
        ctx.thing(Self.prizes[prize], prizeX, sy(top) + pk + sin(T * 1.5) * 5, k: pk, t: T, on: prizeT >= 0, shadow: false)
        ctx.thing(.pinwheel, W * 0.84, sy(H * 0.19), k: u * 0.075, t: pin)
        ctx.thing(.bear, W * 0.2, sy(H * 0.2), k: k, t: T)
        for l in leaves { ctx.fill(ellipsePath(l.x, sy(l.h), 9, 5, l.rot), with: .color(l.c)) }
        // 연줄
        let q = kite, h = hand, taut = clamp(hypot(vx, vh) / 300, 0, 1)
        var line = Path()
        line.move(to: CGPoint(x: h.x, y: h.y))
        line.addQuadCurve(to: CGPoint(x: q.x, y: q.y), control: CGPoint(x: (h.x + q.x) / 2, y: (h.y + q.y) / 2 + 50 * (1 - taut) + 10))
        ctx.stroke(line, with: .color(.white.opacity(0.95)), lineWidth: 1.8)
        // 꼬리: 날아가는 반대쪽으로 나부낀다
        let n = hypot(vx * 0.004, vh * 0.004 + 1), tx = -vx * 0.004 / n, ty = (vh * 0.004 + 1) / n
        let bx = q.x - sin(q.rot) * k * 1.1, by = q.y + cos(q.rot) * k * 1.1
        var tail = Path()
        tail.move(to: CGPoint(x: bx, y: by))
        for j in 1...6 {
            let f = Double(j), w = sin(T * 6 - f * 0.9) * k * 0.1 * f * 0.5, pt = CGPoint(x: bx + tx * f * k * 0.42 - ty * w, y: by + ty * f * k * 0.42 + tx * w)
            tail.addLine(to: pt)
            if j % 2 == 0 { ctx.fill(ellipsePath(pt.x, pt.y, k * 0.16, k * 0.1, f), with: .color(.mustard)) }
        }
        ctx.stroke(tail, with: .color(.coral), style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
        var g = ctx
        g.translateBy(x: q.x, y: q.y); g.rotate(by: .radians(q.rot))
        g.volume(CGRect(x: -k, y: -k * 1.1, width: k * 2, height: k * 2.3)) { l in
            let d = Pen(g: l, k: k)
            d.p([(0, -1.0), (0.72, -0.1), (0, 1.1), (-0.72, -0.1)], .coral); d.p([(0, -1.0), (0.72, -0.1), (0, -0.1)], Color(hex: 0xc94a36)); d.p([(0, 1.1), (-0.72, -0.1), (0, -0.1)], .mustard)
            d.eyes(0, -0.3, 0.22, 0.075); d.smile(0, -0.08, 0.14); d.blush(0, -0.14, 0.4)
        }
        for s in streaks {   // 바람 줄기
            var p = Path()
            p.move(to: CGPoint(x: s.x, y: s.y)); p.addLine(to: CGPoint(x: s.x - s.vx * 0.09, y: s.y - s.vy * 0.09))
            ctx.stroke(p, with: .color(.white.opacity(0.8 * (1 - s.t / 0.6))), style: StrokeStyle(lineWidth: 3.5, lineCap: .round))
        }
        sparks.draw(ctx)
    }

    // MARK: 손
    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        let x = Double(p.x), y = Double(p.y)
        switch phase {
        case .began:   // 톡: 작은 바람 한 줌
            fingers[id] = (x, y)
            wy += 70; streaks.append(Streak(x: x, y: y, vx: 0, vy: -320))
            S.tick(1); S.cymbal(0.04); Haptic.buzz(4)
        case .moved:
            guard let f = fingers[id] else { return }
            let dx = x - f.x, dy = y - f.y, d = hypot(dx, dy)
            fingers[id] = (x, y)
            guard d > 0 else { return }
            wx = clamp(wx + dx * 4, -600, 600); wy = clamp(wy - dy * 4, -600, 600)
            gust += d; whoosh += d
            if gust > 26 {
                gust = 0
                for _ in 0..<2 { streaks.append(Streak(x: x + Double.random(in: -50...50), y: y + Double.random(in: -50...50), vx: dx / d * 520, vy: dy / d * 520)) }
                if streaks.count > 40 { streaks.removeFirst(streaks.count - 40) }
            }
            if whoosh > 90 { whoosh = 0; S.cymbal(0.07); Haptic.buzz(4) }
            if abs(wx) > 480, loopT > 1.4, kh > rest + u * 0.3 {   // 센 바람: 빙글 한 바퀴
                loopT = 0; loopDir = wx > 0 ? 1 : -1
                S.glass(PENTA[6], 0.3); DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { S.glass(PENTA[9], 0.3) }
            }
        case .ended:
            fingers[id] = nil
        }
    }
}

extension Play {
    static let kite = Play(id: "kite", name: "연 날리기", hint: "하늘을 쓸어 바람을 일으켜 연을 날려요.", make: { KitePlay() }) { g, t in
        let x = 56 + sin(t * 1.3) * 8, y = 36 + cos(t * 1.7) * 5
        var s = Path()
        s.move(to: CGPoint(x: 30, y: 84)); s.addQuadCurve(to: CGPoint(x: x, y: y), control: CGPoint(x: 40, y: 62))
        g.stroke(s, with: .color(.ink.opacity(0.5)), lineWidth: 1.5)
        let d = g.pen(x, y, k: 16).turned(0, 0, 0.35 + sin(t * 1.3) * 0.2)
        d.p([(0, -1.0), (0.72, -0.1), (0, 1.1), (-0.72, -0.1)], .coral); d.p([(0, 1.1), (-0.72, -0.1), (0, -0.1)], .mustard)
        d.l([(0, 1.1), (0.2, 1.6), (-0.1, 2.0)], .sky, 0.1)
    }
}
