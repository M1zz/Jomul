import SwiftUI

/// 끈 꿰기: 놀이 깔개 위에 큼직한 나무 구슬이 놓여 있고, 나무 바늘이 달린 끈이 손가락을 쫓아간다.
/// 바늘 끝이 구슬 구멍을 지나면 구슬이 끈에 꿰여 뱀처럼 따라온다. 곁에 앉은 친구가 바늘을 눈으로 쫓으며 꿸 때마다 좋아한다.
/// 다 꿰면 끈이 목걸이로 묶여 친구가 걸고 춤추고, 곧 풀려서 새 구슬이 흩어진다. (넓은 화면에서는 여덟 알)
final class LacingPlay: ToyModel {
    private struct Bead { var shape: Int; var hex: UInt32; var x: Double, y: Double; var hx: Double, hy: Double; var on = -1; var pop = QbSpring(1); var near = 0.0; var spin = 0.0 }
    private static let friends = [0, 2, 5, 4, 3, 6]
    private static let paints: [UInt32] = [Qb.coral, Qb.mustard, Qb.sky, Qb.sage, Qb.plum, Qb.orange, 0xe98fb0, 0x6fc4d8]

    private var clock = Clock(), sparks = Sparks()
    private var W = 0.0, H = 0.0
    private var u: Double { Qb.unit(W, H) }
    private var big: Bool { Qb.big(W, H) }
    private var land: Bool { W > H }
    private var N: Int { big ? 8 : 6 }
    private var nodes: Int { N * 5 + 6 }
    private var br: Double { min(u * 0.086, 48) }  // 구슬 반지름
    private var seg: Double { br * 0.42 }         // 끈 마디 길이
    private var beads: [Bead] = []
    private var rope: [CGPoint] = []              // 0번이 바늘 끝. 느슨할 수 있고, 당겨질 때만 따라온다
    private var goal = CGPoint.zero
    private var finger: Int?
    private var threaded = 0, doneT = -1.0, round = 0
    private var gaze = QbGaze(), joy = 9.0, poke = 9.0, grow = QbSpring(1), needleLift = 0.0
    private let demo = Int(ProcessInfo.processInfo.environment["JOMUL_DEMO"] ?? "") ?? 0
    private var demoT = 0.0

    // 자리
    private var floorY: Double { H * (land ? (big ? 0.24 : 0.16) : 0.3) }
    private var fR: Double { min(u * 0.14, H * 0.14) }                  // 친구 머리 반지름
    private var fpos: CGPoint { land ? CGPoint(x: W * (big ? 0.17 : 0.15), y: H * (big ? 0.62 : 0.78)) : CGPoint(x: W / 2, y: H * (big ? 0.42 : 0.41)) }
    private var zone: CGRect {
        if land { return big ? CGRect(x: W * 0.34, y: H * 0.34, width: W * 0.58, height: H * 0.52) : CGRect(x: W * 0.3, y: H * 0.17, width: W * 0.66, height: H * 0.76) }
        return big ? CGRect(x: W * 0.12, y: H * 0.5, width: W * 0.76, height: H * 0.4) : CGRect(x: W * 0.05, y: H * 0.47, width: W * 0.9, height: H * 0.47)
    }

    private func slotPoint(_ s: Int) -> CGPoint {
        let z = zone, cols = z.width > z.height ? N / 2 : 2, rows = N / cols
        let dx = min(Double(z.width) / Double(cols), br * 4.2), dy = min(Double(z.height) / Double(rows), br * 3.6)
        let cx = Double(z.midX) + (Double(s % cols) - Double(cols - 1) / 2) * dx, cy = Double(z.midY) + (Double(s / cols) - Double(rows - 1) / 2) * dy
        return CGPoint(x: cx + Double.random(in: -1...1) * br * 0.35, y: cy + Double.random(in: -1...1) * br * 0.3)
    }

    private func newRound() {
        let slots = Array(0..<N).shuffled(), shapes = Array(0..<8).shuffled(), old = beads
        beads = (0..<N).map { i in
            let p = slotPoint(slots[i]), from = i < old.count ? CGPoint(x: old[i].x, y: old[i].y) : p
            var b = Bead(shape: shapes[i], hex: Self.paints[(i + round) % 8], x: from.x, y: from.y, hx: p.x, hy: p.y)
            b.pop.v = 2; b.spin = Double.random(in: -0.2...0.2)
            return b
        }
        // 끈은 친구 손에서 풀려나와 깔개 위에 구불구불 놓여 있다
        let f = fpos, tip = CGPoint(x: f.x + fR * 2.3, y: f.y + br * (land ? -1.5 : 0.2))
        rope = (0..<nodes).map { i in
            i == 0 ? tip : CGPoint(x: tip.x - seg * 2 - Double(i) * seg * 0.55, y: tip.y + sin(Double(i) * 0.55) * seg * 1.6 + Double(i) * seg * 0.05)
        }
        goal = tip; threaded = 0; doneT = -1; finger = nil
    }

    func tick(_ date: Date, _ size: CGSize) {
        let fresh = W != size.width || H != size.height
        W = size.width; H = size.height
        let dt = clock.step(date); sparks.tick(dt); joy += dt; poke += dt
        if fresh { beads = []; newRound() }
        let dancing = doneT >= 0
        grow.step(dancing ? 1.22 : 1, dt, k: 90, c: 10)
        needleLift += ((finger == nil ? 0 : 1) - needleLift) * min(1, dt * 12)
        if demo > 0, !dancing {                            // (확인용) 1: 셋 꿰는 중, 2: 다 꿰어 춤
            demoT += dt
            let want = demo == 1 ? 3 : N
            if threaded < want, let b = beads.first(where: { $0.on < 0 }) { goal = CGPoint(x: b.x, y: b.y) }
            else if demo == 1 { goal = CGPoint(x: Double(zone.midX), y: Double(zone.midY) - br * 0.5) }
        }

        if dancing {
            doneT += dt
            if doneT > (demo == 2 ? 99 : 3.4) { round += 1; S.pop(); newRound() }
        } else {
            // 바늘이 손가락을 부드럽게 쫓고, 끈은 당겨지는 만큼만 따라온다
            rope[0].x += (goal.x - rope[0].x) * min(1, dt * 14); rope[0].y += (goal.y - rope[0].y) * min(1, dt * 14)
            for i in 1..<rope.count {
                let dx = rope[i].x - rope[i - 1].x, dy = rope[i].y - rope[i - 1].y, d = hypot(dx, dy)
                if d > seg { rope[i].x = rope[i - 1].x + dx / d * seg; rope[i].y = rope[i - 1].y + dy / d * seg }
            }
            for i in beads.indices where beads[i].on < 0 && hypot(beads[i].x - rope[0].x, beads[i].y - rope[0].y) < br * 0.75 {
                beads[i].on = threaded; threaded += 1; beads[i].pop.v = 4; joy = 0
                Cheer.good(threaded)
                sparks.burst(beads[i].x, beads[i].y, n: 7, speed: 150, colors: [Qb.c(beads[i].hex), .white, .mustard])
                if threaded == N { doneT = 0; Cheer.win(&sparks, fpos.x, fpos.y - fR * 2) }
            }
            gaze.at(rope[0], from: CGPoint(x: fpos.x, y: fpos.y - fR * 2), reach: u * 0.5, hold: 0.5)
        }
        gaze.tick(dt)
        let ring = ringSpot()
        for i in beads.indices {
            var b = beads[i]
            b.pop.step(1, dt, k: 240, c: 10)
            var tx = b.hx, ty = b.hy + sin(clock.T * 2 + Double(i)) * u * 0.005
            if doneT >= 0 {
                let a = (18 + 144 * Double(b.on) / Double(N - 1)) * .pi / 180
                tx = ring.x + cos(a) * ring.r; ty = ring.y + sin(a) * ring.r * 0.85
            } else if b.on >= 0 {
                let n = rope[nodes - 4 - b.on * 5]          // 먼저 꿴 구슬이 매듭 쪽 끝으로 미끄러진다
                tx = n.x; ty = n.y
            }
            // 바늘이 다가오면 구슬이 "여기야" 하고 부푼다
            let dn = hypot(b.x - rope[0].x, b.y - rope[0].y)
            b.near += ((b.on < 0 && doneT < 0 && dn < br * 2.6 ? 1 : 0) - b.near) * min(1, dt * 10)
            b.x += (tx - b.x) * min(1, dt * 12); b.y += (ty - b.y) * min(1, dt * 12)
            beads[i] = b
        }
    }

    private var hop: Double {
        if doneT >= 0 { return abs(sin(doneT * 7)) * fR * 0.3 }
        if joy < 0.4 { return sin(joy / 0.4 * .pi) * fR * 0.22 }
        return poke < 0.4 ? sin(poke / 0.4 * .pi) * fR * 0.16 : 0
    }
    /// 목걸이가 걸리는 둥근 자리(친구 목 둘레)
    private func ringSpot() -> (x: Double, y: Double, r: Double) { let R = fR * grow.x; return (fpos.x, fpos.y - hop - R * 1.28, R * 1.02) }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0, !rope.isEmpty else { return }
        let T = clock.T, dancing = doneT >= 0, u = u, f = fpos, z = zone, R = fR
        Qb.room(ctx, W, H, wall: 0xd5ebe6, floor: 0xe6cba0, floorY: floorY, pattern: 6)
        // 벽
        if !land {
            let py = floorY - u * (big ? 0.5 : 0.36)
            Qb.picture(ctx, CGRect(x: W * 0.16 - u * 0.1, y: py, width: u * 0.2, height: u * 0.24), 4, T: T)
            Qb.picture(ctx, CGRect(x: W * 0.84 - u * 0.12, y: py + u * 0.03, width: u * 0.24, height: u * 0.19), 3, frame: 0xfffaf0, T: T)
        }
        if big {
            let ww = u * 0.36
            if land {
                Qb.window(ctx, CGRect(x: W * 0.62 - ww / 2, y: floorY - ww * 0.62 - u * 0.07, width: ww * 1.3, height: ww * 0.55), T: T, curtain: 0xf6c9a8)
                Qb.picture(ctx, CGRect(x: W * 0.17 - u * 0.1, y: H * 0.07, width: u * 0.2, height: u * 0.2), 4, T: T)
            } else {
                Qb.window(ctx, CGRect(x: W / 2 - ww / 2, y: floorY - ww * 1.25, width: ww, height: ww * 0.95), T: T, curtain: 0xf6c9a8)
            }
            Qb.plant(ctx, W * 0.92, floorY + u * 0.06, k: u * 0.22, T: T)
        }
        // 깔개(펠트)와 박음질
        let mat = z.insetBy(dx: -br * 0.9, dy: -br * 0.8), rad = br * 1.5
        ctx.fill(Path(roundedRect: mat.offsetBy(dx: 0, dy: br * 0.14), cornerRadius: rad), with: .color(Qb.c(0x3a2640, 0.13)))
        ctx.fill(Path(roundedRect: mat, cornerRadius: rad), with: .color(Qb.c(0xfbf1dc)))
        ctx.stroke(Path(roundedRect: mat.insetBy(dx: br * 0.3, dy: br * 0.3), cornerRadius: rad * 0.82), with: .color(Qb.c(0x8fcfc0)), lineWidth: max(2.5, br * 0.09))
        ctx.stroke(Path(roundedRect: mat.insetBy(dx: br * 0.52, dy: br * 0.52), cornerRadius: rad * 0.7), with: .color(Qb.c(0xf3b9a6, 0.8)), lineWidth: max(1.5, br * 0.05))
        // 실 바구니
        let bx = land ? f.x - R * 0.2 : (big ? W * 0.14 : W * 0.13), by = land ? H * (big ? 0.84 : 0.3) : f.y + R * 0.1
        if !(land && !big) || true { drawBasket(ctx, bx, by, R * (land && !big ? 0.62 : 0.8)) }
        // 친구: 바늘을 눈으로 쫓고, 꿸 때마다 손을 번쩍, 다 꿰면 목걸이를 걸고 춤춘다
        let kind = Self.friends[round % Self.friends.count], glad = joy < 0.9
        let wave = dancing ? 1.9 + sin(doneT * 14) * 0.5 : glad ? 1.8 * sin(min(1, joy / 0.9) * .pi) : (poke < 0.5 ? 0.8 : 0.12)
        let beat = dancing ? sin(doneT * 7) : 0
        Qb.cushion(ctx, f.x, f.y + R * 0.4, w: R * 3.4, h: R * 0.85, 0xf3b9a6)
        Qb.friend(ctx, kind, x: f.x, ground: f.y, R: R * grow.x, T: T, mood: dancing || glad || poke < 0.8 ? .happy : (finger != nil ? .wow : .calm), look: gaze.p,
                  hop: hop, armL: wave + (dancing ? beat * 0.4 : 0), armR: wave - (dancing ? beat * 0.4 : 0), tilt: beat * 0.09, seed: 4, wiggle: glad ? sin(joy * 28) * 0.07 * (1 - joy / 0.9) : 0)
        if big, !land { Qb.knick(ctx, 0, W * 0.86, f.y + R * 0.2, k: u * 0.2) }

        for (i, b) in beads.enumerated() where b.on < 0 { drawBead(ctx, b, i) }
        let cw = max(4, br * 0.2)
        let cord = StrokeStyle(lineWidth: cw, lineCap: .round, lineJoin: .round), cordC = Qb.c(0xe0584c), cordD = Qb.c(0xb8433b)
        if dancing {
            let ring = ringSpot()
            var arc = Path(); arc.addArc(center: .zero, radius: 1, startAngle: .degrees(-12), endAngle: .degrees(192), clockwise: false)
            let tf = CGAffineTransform(translationX: ring.x, y: ring.y).scaledBy(x: ring.r, y: ring.r * 0.85)
            ctx.stroke(arc.applying(tf), with: .color(cordC), style: cord)
        } else {
            var line = Path(); line.addLines(rope)
            ctx.stroke(line.offsetBy(dx: 0, dy: cw * 0.3), with: .color(Qb.c(0x3a2640, 0.14)), style: cord)
            ctx.stroke(line, with: .color(cordD), style: cord)
            ctx.stroke(line.offsetBy(dx: -cw * 0.08, dy: -cw * 0.12), with: .color(cordC), style: StrokeStyle(lineWidth: cw * 0.7, lineCap: .round, lineJoin: .round))
            if let end = rope.last { Qb.ball(ctx, end.x, end.y, br * 0.3, Qb.beech) }                    // 끝 매듭(나무 알)
        }
        for (i, b) in beads.enumerated() where b.on >= 0 { drawBead(ctx, b, i) }
        if !dancing { drawNeedle(ctx, T) }
        sparks.draw(ctx)
    }

    private func drawBasket(_ ctx: GraphicsContext, _ x: Double, _ y: Double, _ k: Double) {
        Qb.shadow(ctx, x, y, k * 1.0)
        for (j, h) in [Qb.plum, Qb.mustard, Qb.sky].enumerated() {
            let cx = x + (Double(j) - 1) * k * 0.55, cy = y - k * (0.86 + (j == 1 ? 0.2 : 0))
            Qb.ball(ctx, cx, cy, k * 0.38, h, shine: false)
            var g = ctx; g.clip(to: ellipsePath(cx, cy, k * 0.38, k * 0.38))
            for q in -2...2 { g.stroke(ellipsePath(cx + Double(q) * k * 0.14, cy, k * 0.3, k * 0.5, 0.5), with: .color(Qb.lite(h, 0.3).opacity(0.6)), lineWidth: max(1, k * 0.03)) }
        }
        var p = Path()
        p.move(to: CGPoint(x: x - k * 0.95, y: y - k * 0.72)); p.addLine(to: CGPoint(x: x + k * 0.95, y: y - k * 0.72))
        p.addQuadCurve(to: CGPoint(x: x + k * 0.62, y: y), control: CGPoint(x: x + k * 0.9, y: y - k * 0.1)); p.addLine(to: CGPoint(x: x - k * 0.62, y: y))
        p.addQuadCurve(to: CGPoint(x: x - k * 0.95, y: y - k * 0.72), control: CGPoint(x: x - k * 0.9, y: y - k * 0.1))
        ctx.volume(p.boundingRect) { l in
            Qb.solid(l, p, 0xd9a868)
            var c = l; c.clip(to: p)
            for j in 0..<4 { c.fill(Path(CGRect(x: x - k, y: y - k * 0.62 + Double(j) * k * 0.2, width: k * 2, height: k * 0.05)), with: .color(Qb.c(0xb58a58, 0.5))) }
            Qb.box(l, CGRect(x: x - k * 1.0, y: y - k * 0.8, width: k * 2.0, height: k * 0.17), k * 0.08, 0xe6bb80)
        }
    }

    /// 나무 바늘: 통통한 몸, 실 구멍, 둥근 끝. 가만히 있으면 "나를 잡아" 하고 은은히 빛난다.
    private func drawNeedle(_ ctx: GraphicsContext, _ T: Double) {
        let tip = rope[0], back = rope[min(4, rope.count - 1)]
        var dx = tip.x - back.x, dy = tip.y - back.y
        let d = hypot(dx, dy)
        if d < 0.5 { dx = 1; dy = 0 } else { dx /= d; dy /= d }
        let len = br * 2.5, wd = br * 0.5
        if finger == nil, demo == 0 { Qb.glow(ctx, tip.x - dx * len * 0.5, tip.y - dy * len * 0.5, br * (2.1 + 0.25 * sin(T * 3.4)), Qb.c(0xfff3b0), 0.75) }
        var g = ctx
        g.translateBy(x: tip.x, y: tip.y - needleLift * br * 0.12); g.rotate(by: .radians(atan2(dy, dx) + (finger == nil ? sin(T * 3.4) * 0.05 : 0)))
        var body = Path()
        body.move(to: CGPoint(x: 0, y: 0))
        body.addQuadCurve(to: CGPoint(x: -len * 0.45, y: -wd * 0.5), control: CGPoint(x: -len * 0.12, y: -wd * 0.48))
        body.addLine(to: CGPoint(x: -len * 0.86, y: -wd * 0.5)); body.addQuadCurve(to: CGPoint(x: -len * 0.86, y: wd * 0.5), control: CGPoint(x: -len * 1.06, y: 0))
        body.addLine(to: CGPoint(x: -len * 0.45, y: wd * 0.5)); body.addQuadCurve(to: CGPoint(x: 0, y: 0), control: CGPoint(x: -len * 0.12, y: wd * 0.48))
        ctx.fill(body.applying(CGAffineTransform(translationX: tip.x, y: tip.y + br * (0.1 + needleLift * 0.2)).rotated(by: atan2(dy, dx))), with: .color(Qb.c(0x3a2640, 0.15)))
        g.volume(CGRect(x: -len, y: -wd, width: len, height: wd * 2)) { l in
            Qb.solid(l, body, 0xe9cc9c, grain: true)
            l.fill(ellipsePath(-len * 0.8, 0, wd * 0.3, wd * 0.2), with: .color(Qb.c(0x7a5536)))
            l.fill(Path(roundedRect: CGRect(x: -len * 0.62, y: -wd * 0.5, width: len * 0.07, height: wd), cornerRadius: 1), with: .color(Qb.c(Qb.coral)))
            l.fill(Path(roundedRect: CGRect(x: -len * 0.5, y: -wd * 0.5, width: len * 0.04, height: wd), cornerRadius: 1), with: .color(Qb.c(Qb.sky)))
        }
    }

    private func beadPath(_ shape: Int, _ r: Double) -> Path {
        func poly(_ pts: [(Double, Double)]) -> Path {
            var p = Path()
            for (i, q) in pts.enumerated() { let c = CGPoint(x: q.0 * r, y: q.1 * r); if i == 0 { p.move(to: c) } else { p.addLine(to: c) } }
            p.closeSubpath(); return p
        }
        switch shape {
        case 0: return ellipsePath(0, 0, r, r)
        case 1: return Path(roundedRect: CGRect(x: -r * 0.9, y: -r * 0.9, width: r * 1.8, height: r * 1.8), cornerRadius: r * 0.34)
        case 2: return poly((0..<6).map { (cos(Double($0) / 6 * TAU) * 1.08, sin(Double($0) / 6 * TAU) * 1.08) })
        case 3: return poly((0..<10).map { let a = Double($0) * .pi / 5 - .pi / 2, q = $0 % 2 == 0 ? 1.28 : 0.74; return (cos(a) * q, sin(a) * q) })
        case 4: return ellipsePath(0, 0, r * 1.18, r * 0.84)
        case 5:
            var p = ellipsePath(0, 0, r * 0.62, r * 0.62)
            for j in 0..<5 { let a = Double(j) / 5 * TAU - .pi / 2; p.addPath(ellipsePath(cos(a) * r * 0.6, sin(a) * r * 0.6, r * 0.52, r * 0.52)) }
            return p
        case 6:
            var p = poly([(-1.02, -0.12), (1.02, -0.12), (0, 1.12)])
            for s in [-1.0, 1.0] { p.addPath(ellipsePath(s * r * 0.5, -r * 0.34, r * 0.58, r * 0.58)) }
            return p
        default: return Path(roundedRect: CGRect(x: -r * 1.15, y: -r * 0.72, width: r * 2.3, height: r * 1.44), cornerRadius: r * 0.72)
        }
    }

    private func drawBead(_ ctx: GraphicsContext, _ b: Bead, _ i: Int) {
        let r = br * (1 + b.near * 0.1) * (1 - 0.5 * clamp((grow.x - 1) / 0.2, 0, 1)), T = clock.T      // 목걸이가 되면 친구 목에 맞게 작아진다
        if b.near > 0.02 { Qb.glow(ctx, b.x, b.y, r * 1.9, Qb.c(0xfff3b0), 0.7 * b.near) }
        if b.on < 0 { Qb.shadow(ctx, b.x, b.y + r * 0.82, r * 0.95, o: 0.13, flat: 0.3) }
        var g = ctx
        g.translateBy(x: b.x, y: b.y)
        g.rotate(by: .radians(b.on < 0 ? b.spin + sin(T * 1.3 + Double(i)) * 0.07 : 0))
        g.scaleBy(x: 2 - b.pop.x, y: b.pop.x)
        let path = beadPath(b.shape, r)
        g.volume(CGRect(x: -r, y: -r, width: r * 2, height: r * 2)) { l in
            l.fill(path.offsetBy(dx: 0, dy: r * 0.1), with: .color(Qb.dark(b.hex, 0.34)))                 // 도톰한 옆면
            Qb.solid(l, path, b.hex, grain: true, shade: 0.7)
            let d = Pen(g: l, k: r)
            d.e(-0.4, -0.46, 0.2, 0.11, .white.opacity(0.5), -0.5)
            // 구멍
            d.e(0, 0.02, 0.33, 0.33, Qb.lite(b.hex, 0.25)); d.e(0, 0, 0.29, 0.29, Qb.c(0x5a3d26)); d.e(0, 0.07, 0.23, 0.2, Qb.c(0x7a5536))
        }
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        guard W > 0 else { return }
        let onFriend = hypot(p.x - fpos.x, p.y - (fpos.y - fR * 1.5)) < fR * 1.7
        if doneT >= 0 {                                // 춤추는 동안엔 어디를 눌러도 음표가 난다
            if phase == .began { S.glass(PENTA[Int.random(in: 4...9)], 0.4); Haptic.buzz(3); sparks.add(5, p.x, p.y, vy: -70, life: 1.0) }
            return
        }
        func aim() { goal = CGPoint(x: clamp(p.x, 0, W), y: clamp(p.y - br * 0.9, H * 0.1, H)) }       // 바늘 끝은 손가락보다 조금 위에 보인다
        switch phase {
        case .began:
            if onFriend, finger != nil || hypot(p.x - rope[0].x, p.y - rope[0].y) > br * 3 {
                poke = 0; S.boing(PENTA[5], 0.4); Haptic.buzz(5); sparks.hearts(fpos.x, fpos.y - fR * 3.2, n: 2)    // 친구를 간질이면 까르르
            } else if finger == nil { finger = id; S.tick(1); S.wood(PENTA[4], 0.25); Haptic.buzz(4); aim() }
            else if let i = beads.firstIndex(where: { $0.on < 0 && hypot($0.x - p.x, $0.y - p.y) < br * 1.5 }) { beads[i].pop.v = 3; S.wood(PENTA[i % 8 + 2], 0.5); Haptic.buzz(4) }
            else { S.tick(4); Haptic.buzz(3); sparks.add(0, p.x, p.y, vy: -90, life: 0.5, size: 0.6) }
        case .moved:
            if finger == id { aim() }
        case .ended:
            if finger == id { finger = nil; S.tick(0) }
        }
    }
}

extension Play {
    static let lacing = Play(id: "lacing", name: "끈 꿰기", hint: "끈을 끌어 구슬 구멍에 꿰어요.", make: { LacingPlay() }) { g, t in
        // 출렁이는 끈에 꿰인 나무 구슬 셋과 앞서가는 바늘
        let sway = sin(t * 2) * 4
        var p = Path()
        p.move(to: CGPoint(x: 8, y: 58)); p.addQuadCurve(to: CGPoint(x: 74, y: 52 + sway), control: CGPoint(x: 40, y: 96))
        g.stroke(p, with: .color(Qb.c(0xb8433b)), style: StrokeStyle(lineWidth: 4.5, lineCap: .round))
        g.stroke(p.offsetBy(dx: -0.4, dy: -0.6), with: .color(Qb.c(0xe0584c)), style: StrokeStyle(lineWidth: 3, lineCap: .round))
        for (i, (x, y, h)) in [(22.0, 68.0, Qb.sky), (41.0, 74.0, Qb.mustard), (59.0, 66.0, Qb.sage)].enumerated() {
            let yy = y + sway * Double(i) * 0.25
            if i == 1 { Qb.box(g, CGRect(x: x - 10, y: yy - 10, width: 20, height: 20), 5, h) } else { Qb.ball(g, x, yy, 10.5, h) }
            g.fill(ellipsePath(x, yy, 3.4, 3.4), with: .color(Qb.c(0x5a3d26)))
        }
        var n = g; n.translateBy(x: 74, y: 52 + sway); n.rotate(by: .radians(-0.55 + sway * 0.03))
        Qb.box(n, CGRect(x: -2, y: -4, width: 22, height: 8), 4, 0xe9cc9c)
        n.fill(ellipsePath(3, 0, 2, 1.5), with: .color(Qb.c(0x7a5536)))
    }
}
