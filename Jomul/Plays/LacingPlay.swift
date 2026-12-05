import SwiftUI

/// 끈 꿰기: 나무 바늘이 달린 끈이 손가락을 쫓아간다. 바늘 끝이 구슬 구멍을 지나면 구슬이 끈에 꿰여 뱀처럼 따라온다.
/// 여섯 알을 다 꿰면 끈이 목걸이로 묶여 친구가 걸고 춤추고, 곧 풀려서 새 구슬이 흩어진다.
final class LacingPlay: ToyModel {
    private struct Bead { var shape: Int; var c: Color; var x: Double, y: Double; var hx: Double, hy: Double; var on = -1; var wob = 9.0 }
    private static let friends: [K] = [.bear, .penguin, .owl, .frog, .sheep]
    private static let paints: [Color] = [.coral, .mustard, .sky, .sage, .plum, Color(hex: 0xf28a3a)]
    private static let nodes = 34

    private var clock = Clock(), sparks = Sparks()
    private var W = 0.0, H = 0.0
    private var u: Double { min(W, H) }
    private var seg: Double { u * 0.03 }          // 끈 마디 길이
    private var br: Double { u * 0.068 }          // 구슬 반지름
    private var beads: [Bead] = []
    private var rope: [CGPoint] = []              // 0번이 바늘 끝. 느슨할 수 있고, 당겨질 때만 따라온다
    private var goal = CGPoint.zero
    private var finger: Int?
    private var threaded = 0, doneT = -1.0, round = 0
    private var fx = 0.0, fy = 0.0, fk = 0.0      // 친구 자리와 크기

    private func slotPoint(_ s: Int) -> CGPoint {
        let cols = W > H ? 3 : 2, rows = 6 / cols
        let cx = (Double(s % cols) + 0.5) / Double(cols), cy = (Double(s / cols) + 0.5) / Double(rows)
        return CGPoint(x: W * (0.16 + 0.68 * cx) + Double.random(in: -1...1) * u * 0.03, y: H * (0.16 + 0.5 * cy) + Double.random(in: -1...1) * u * 0.03)
    }

    private func newRound() {
        let slots = Array(0..<6).shuffled(), shapes = Array(0..<6).shuffled(), old = beads
        beads = (0..<6).map { i in
            let p = slotPoint(slots[i]), from = i < old.count ? CGPoint(x: old[i].x, y: old[i].y) : p
            return Bead(shape: shapes[i], c: Self.paints[(i + round) % 6], x: from.x, y: from.y, hx: p.x, hy: p.y)
        }
        let tip = CGPoint(x: W * 0.3, y: H * 0.74)
        rope = (0..<Self.nodes).map { i in
            i == 0 ? tip : CGPoint(x: tip.x - seg * 2 - abs(Double(i % 12) - 6) * seg * 0.9, y: tip.y + Double(i) * seg * 0.2)
        }
        goal = tip; threaded = 0; doneT = -1; finger = nil
    }

    func tick(_ date: Date, _ size: CGSize) {
        let fresh = W != size.width || H != size.height
        W = size.width; H = size.height
        let dt = clock.step(date); sparks.tick(dt)
        if fresh { beads = []; newRound(); fx = W * 0.8; fy = H * 0.93; fk = u * 0.11 }
        let dancing = doneT >= 0, ease = min(1, dt * 6)
        fx += ((dancing ? W * 0.5 : W * 0.8) - fx) * ease
        fy += ((dancing ? H * 0.8 : H * 0.93) - fy) * ease
        fk += ((dancing ? u * 0.2 : u * 0.11) - fk) * ease

        if dancing {
            doneT += dt
            if doneT > 3.2 { round += 1; S.pop(); newRound() }
        } else {
            // 바늘이 손가락을 부드럽게 쫓고, 끈은 당겨지는 만큼만 따라온다
            rope[0].x += (goal.x - rope[0].x) * min(1, dt * 14); rope[0].y += (goal.y - rope[0].y) * min(1, dt * 14)
            for i in 1..<rope.count {
                let dx = rope[i].x - rope[i - 1].x, dy = rope[i].y - rope[i - 1].y, d = hypot(dx, dy)
                if d > seg { rope[i].x = rope[i - 1].x + dx / d * seg; rope[i].y = rope[i - 1].y + dy / d * seg }
            }
            for i in beads.indices where beads[i].on < 0 && hypot(beads[i].x - rope[0].x, beads[i].y - rope[0].y) < br * 0.75 {
                beads[i].on = threaded; threaded += 1; beads[i].wob = 0
                Cheer.good(threaded)
                sparks.burst(beads[i].x, beads[i].y, n: 6, speed: 140, colors: [beads[i].c, .white])
                if threaded == 6 { doneT = 0; Cheer.win(&sparks, W / 2, H * 0.45) }
            }
        }
        let ring = ringSpot()
        for i in beads.indices {
            var b = beads[i]
            b.wob += dt
            var tx = b.hx, ty = b.hy + sin(clock.T * 2 + Double(i)) * u * 0.006
            if doneT >= 0 {
                let a = (-20 + 220 * Double(b.on) / 5) * .pi / 180
                tx = ring.x + cos(a) * ring.r; ty = ring.y + sin(a) * ring.r
            } else if b.on >= 0 {
                let n = rope[30 - b.on * 5]          // 먼저 꿴 구슬이 매듭 쪽 끝으로 미끄러진다
                tx = n.x; ty = n.y
            }
            b.x += (tx - b.x) * min(1, dt * 12); b.y += (ty - b.y) * min(1, dt * 12)
            beads[i] = b
        }
    }

    private var hop: Double { doneT >= 0 ? abs(sin(doneT * 7)) * fk * 0.25 : 0 }
    /// 목걸이가 걸리는 둥근 자리(친구 몸 둘레)
    private func ringSpot() -> (x: Double, y: Double, r: Double) { (fx, fy - fk - hop, fk * 1.3) }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0, !rope.isEmpty else { return }
        Backdrops.room(ctx, W, H, wall: 0xf6efe0, floor: 0xe9d3ad, floorY: 0.86)
        let T = clock.T, dancing = doneT >= 0
        ctx.thing(Self.friends[round % Self.friends.count], fx, fy - hop, k: fk, t: T, flip: dancing && sin(doneT * 3.5) > 0)
        for (i, b) in beads.enumerated() where b.on < 0 { drawBead(ctx, b, i) }
        let cord = StrokeStyle(lineWidth: max(3, u * 0.012), lineCap: .round, lineJoin: .round)
        if dancing {
            let ring = ringSpot()
            ctx.stroke(ellipsePath(ring.x, ring.y, ring.r, ring.r), with: .color(Color(hex: 0xd9534a)), style: cord)
        } else {
            var line = Path(); line.addLines(rope)
            ctx.stroke(line, with: .color(Color(hex: 0xd9534a)), style: cord)
            if let end = rope.last { ctx.fill(ellipsePath(end.x, end.y, u * 0.017, u * 0.017), with: .color(Color(hex: 0xb8433b))) }
            // 나무 바늘
            let tip = rope[0], back = rope[3]
            var dx = tip.x - back.x, dy = tip.y - back.y
            let d = hypot(dx, dy)
            if d < 0.5 { dx = 1; dy = 0 } else { dx /= d; dy /= d }
            var needle = Path()
            needle.move(to: CGPoint(x: tip.x - dx * u * 0.11, y: tip.y - dy * u * 0.11)); needle.addLine(to: tip)
            ctx.stroke(needle, with: .color(.walnut), style: StrokeStyle(lineWidth: u * 0.034, lineCap: .round))
            ctx.stroke(needle, with: .color(.beech), style: StrokeStyle(lineWidth: u * 0.024, lineCap: .round))
            if finger == nil { ctx.stroke(ellipsePath(tip.x, tip.y, u * 0.05, u * 0.05), with: .color(.white.opacity(0.4 + 0.3 * sin(T * 4))), lineWidth: 3) }
        }
        for (i, b) in beads.enumerated() where b.on >= 0 { drawBead(ctx, b, i) }
        sparks.draw(ctx)
    }

    private func drawBead(_ ctx: GraphicsContext, _ b: Bead, _ i: Int) {
        let r = br * (1 + (b.wob < 0.4 ? sin(b.wob / 0.4 * .pi) * 0.2 : 0))
        var g = ctx
        g.translateBy(x: b.x, y: b.y)
        g.rotate(by: .radians(b.on < 0 ? sin(clock.T * 1.3 + Double(i)) * 0.12 : 0))
        g.volume(CGRect(x: -r, y: -r, width: r * 2, height: r * 2)) { l in
            let d = Pen(g: l, k: r)
            switch b.shape {
            case 0: d.e(0, 0, 1, 1, b.c)
            case 1: d.r(-0.9, -0.9, 1.8, 1.8, 0.3, b.c)
            case 2: d.p((0..<6).map { (cos(Double($0) / 6 * TAU) * 1.08, sin(Double($0) / 6 * TAU) * 1.08) }, b.c)
            case 3: d.star(0, 0, 1.25, b.c)
            case 4: d.e(0, 0, 1.15, 0.8, b.c)
            default:
                for j in 0..<5 { let a = Double(j) / 5 * TAU; d.e(cos(a) * 0.58, sin(a) * 0.58, 0.5, 0.5, b.c) }
                d.e(0, 0, 0.6, 0.6, b.c)
            }
            d.e(-0.35, -0.42, 0.2, 0.12, .white.opacity(0.45), -0.5)
            d.e(0, 0, 0.27, 0.27, Color.walnut.opacity(0.8))
        }
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        guard W > 0 else { return }
        if doneT >= 0 {                                // 춤추는 동안엔 어디를 눌러도 음표가 난다
            if phase == .began { S.glass(PENTA[Int.random(in: 4...9)], 0.4); sparks.add(5, p.x, p.y, vy: -70, life: 1.0) }
            return
        }
        switch phase {
        case .began:
            if finger == nil { finger = id; S.tick(1); Haptic.buzz(4) }
            else if let i = beads.firstIndex(where: { $0.on < 0 && hypot($0.x - p.x, $0.y - p.y) < br * 1.5 }) { beads[i].wob = 0; S.wood(PENTA[i + 2], 0.5) }
            else { S.tick(4) }
            if finger == id { goal = CGPoint(x: clamp(p.x, 0, W), y: clamp(p.y - u * 0.06, H * 0.1, H)) }
        case .moved:
            if finger == id { goal = CGPoint(x: clamp(p.x, 0, W), y: clamp(p.y - u * 0.06, H * 0.1, H)) }
        case .ended:
            if finger == id { finger = nil }
        }
    }
}

extension Play {
    static let lacing = Play(id: "lacing", name: "끈 꿰기", hint: "끈을 끌어 구슬 구멍에 꿰어요.", make: { LacingPlay() }) { g, t in
        var p = Path()
        p.move(to: CGPoint(x: 10, y: 62)); p.addQuadCurve(to: CGPoint(x: 90, y: 58 + sin(t * 2) * 4), control: CGPoint(x: 50, y: 100))
        g.stroke(p, with: .color(.coral), style: StrokeStyle(lineWidth: 3.5, lineCap: .round))
        for (i, c) in [Color.sky, .mustard, .sage].enumerated() {
            g.fill(ellipsePath(29 + Double(i) * 21, i == 1 ? 80 : 76, 10, 10), with: .color(c))
            g.fill(ellipsePath(29 + Double(i) * 21, i == 1 ? 80 : 76, 3, 3), with: .color(.walnut))
        }
    }
}
