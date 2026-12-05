import SwiftUI

/// 딸랑이: 속이 비치는 큰 딸랑이 둘. 잡고 빠르게 흔들면 안의 구슬이 관성으로 날아가 벽에 부딪히고,
/// 부딪힐 때마다 세기만큼 큰 소리가 난다(딸랑이마다 소리가 다르다). 세게 흔들수록 옆의 친구가 빨리 춤춘다.
final class RattlePlay: ToyModel {
    private struct Bead { var x: Double, y: Double; var vx = 0.0, vy = 0.0; var c: Color }
    private struct Rattle {
        var x = 0.0, y = 0.0, px = 0.0, py = 0.0          // 머리 가운데와 직전 자리
        var vx = 0.0, vy = 0.0, sx = 0.0, sy = 0.0        // 머리 속도, 놓았을 때 용수철 속도
        var lean = 0.0, quiet = 0.0
        var held: Int?; var grab = CGPoint.zero
        var beads: [Bead] = []
    }
    private static let beadC: [Color] = [.coral, .mustard, .sky, .sage, .plum, Color(hex: 0xf28a3a)]

    private var clock = Clock(), sparks = Sparks()
    private var W = 0.0, H = 0.0
    private var u: Double { min(W, H) }
    private var R: Double { u * 0.19 }                    // 머리 반지름
    private var rattles = [Rattle(), Rattle()]
    private var energy = 0.0, dance = 0.0, noteT = 0.0, poke = 9.0

    private func home(_ i: Int) -> CGPoint { CGPoint(x: W * (i == 0 ? 0.27 : 0.73), y: H * 0.4) }
    private func beadR(_ i: Int) -> Double { R * (i == 0 ? 0.115 : 0.175) }

    private func place() {
        for i in 0..<2 {
            let h = home(i)
            rattles[i] = Rattle(x: h.x, y: h.y, px: h.x, py: h.y)
            rattles[i].beads = (0..<(i == 0 ? 9 : 5)).map { j in
                let a = Double.random(in: 0..<TAU), d = Double.random(in: 0...0.6) * R
                return Bead(x: cos(a) * d, y: sin(a) * d, c: Self.beadC[(j + i) % 6])
            }
        }
    }

    func tick(_ date: Date, _ size: CGSize) {
        let fresh = W != size.width || H != size.height
        W = size.width; H = size.height
        let dt = clock.step(date); sparks.tick(dt); poke += dt
        if fresh { place() }
        guard dt > 0 else { return }
        for i in 0..<2 {
            var r = rattles[i]
            if r.held == nil {                             // 놓으면 제자리로 출렁 돌아간다
                let h = home(i)
                r.sx += ((h.x - r.x) * 110 - r.sx * 11) * dt; r.sy += ((h.y - r.y) * 110 - r.sy * 11) * dt
                r.x += r.sx * dt; r.y += r.sy * dt
            }
            let nvx = (r.x - r.px) / dt, nvy = (r.y - r.py) / dt
            let ax = nvx - r.vx, ay = nvy - r.vy            // 머리가 얻은 속도만큼 구슬은 뒤에 남는다
            r.vx = nvx; r.vy = nvy; r.px = r.x; r.py = r.y
            r.lean += (clamp(nvx * 0.0007, -0.5, 0.5) - r.lean) * min(1, dt * 10)
            r.quiet -= dt
            let br = beadR(i), lim = R * 0.92 - br
            for j in r.beads.indices {
                var b = r.beads[j]
                b.vx -= ax; b.vy += H * 2.4 * dt - ay
                let sp = hypot(b.vx, b.vy)
                if sp > 3200 { b.vx *= 3200 / sp; b.vy *= 3200 / sp }
                b.vx *= exp(-dt * 0.8); b.vy *= exp(-dt * 0.8)
                b.x += b.vx * dt; b.y += b.vy * dt
                let d = hypot(b.x, b.y)
                if d > lim {
                    let nx = b.x / d, ny = b.y / d, vn = b.vx * nx + b.vy * ny
                    b.x = nx * lim; b.y = ny * lim
                    if vn > 0 {
                        b.vx -= 1.55 * vn * nx; b.vy -= 1.55 * vn * ny
                        if vn > 90, r.quiet <= 0 {         // 벽에 부딪힌 세기만큼 큰 소리
                            let v = clamp(vn / 1500, 0.08, 1)
                            if i == 0 { S.crunch(v) } else { S.knock(.stone, v) }
                            if v > 0.45 { Haptic.buzz(3 + v * 5) }
                            r.quiet = 0.035; energy = min(1, energy + v * 0.12)
                        }
                    }
                }
                r.beads[j] = b
            }
            for a in r.beads.indices { for c in (a + 1)..<max(a + 1, r.beads.count) {       // 구슬끼리는 서로 밀어낸다
                let dx = r.beads[c].x - r.beads[a].x, dy = r.beads[c].y - r.beads[a].y, d = max(0.01, hypot(dx, dy))
                guard d < br * 2 else { continue }
                let nx = dx / d, ny = dy / d, push = (br * 2 - d) / 2
                r.beads[a].x -= nx * push; r.beads[a].y -= ny * push; r.beads[c].x += nx * push; r.beads[c].y += ny * push
                let rel = (r.beads[c].vx - r.beads[a].vx) * nx + (r.beads[c].vy - r.beads[a].vy) * ny
                if rel < 0 { r.beads[a].vx += rel * nx; r.beads[a].vy += rel * ny; r.beads[c].vx -= rel * nx; r.beads[c].vy -= rel * ny }
            } }
            rattles[i] = r
        }
        energy *= exp(-dt * 1.1)
        dance += dt * (2 + energy * 16)
        noteT -= dt
        if energy > 0.45, noteT <= 0 { noteT = 0.3; sparks.add(5, W / 2 + Double.random(in: -1...1) * u * 0.08, H * 0.93 - u * 0.24, vy: -60, life: 1.1) }
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        Backdrops.room(ctx, W, H, wall: 0xfdf0dc, floor: 0xe9c9a0, floorY: 0.86)
        let T = clock.T, k = u * 0.1
        let jump = abs(sin(dance)) * k * (0.06 + 0.8 * energy) + (poke < 0.3 ? sin(poke / 0.3 * .pi) * k * 0.3 : 0)
        ctx.thing(.penguin, W / 2, H * 0.93 - jump, k: k, t: T, a: energy > 0.2 ? abs(sin(dance)) : 0, flip: energy > 0.15 && sin(dance / 2) > 0)
        for i in 0..<2 where rattles[i].held == nil { drawRattle(ctx, i) }
        for i in 0..<2 where rattles[i].held != nil { drawRattle(ctx, i) }
        sparks.draw(ctx)
    }

    private func drawRattle(_ ctx: GraphicsContext, _ i: Int) {
        let r = rattles[i], c: Color = i == 0 ? .coral : .sky, br = beadR(i), R = self.R
        var g = ctx
        g.translateBy(x: r.x, y: r.y + (r.held == nil ? sin(clock.T * 1.8 + Double(i) * 2) * R * 0.03 : 0))
        var hg = g
        hg.rotate(by: .radians(r.lean))          // 손잡이는 한 박자 늦게 따라온다
        hg.volume(CGRect(x: -R, y: 0, width: R * 2, height: R * 2.5)) { l in
            l.fill(Path(roundedRect: CGRect(x: -R * 0.13, y: R * 0.85, width: R * 0.26, height: R * 1.25), cornerRadius: R * 0.13), with: .color(.beech))
            l.stroke(ellipsePath(0, R * 2.22, R * 0.2, R * 0.2), with: .color(c), lineWidth: R * 0.1)
            l.fill(Path(roundedRect: CGRect(x: -R * 0.2, y: R * 0.86, width: R * 0.4, height: R * 0.16), cornerRadius: R * 0.08), with: .color(c))
        }
        g.fill(ellipsePath(0, 0, R, R), with: .color(.white.opacity(0.55)))
        g.fill(ellipsePath(0, 0, R, R), with: .color(c.opacity(0.2)))
        for b in r.beads {
            g.fill(ellipsePath(b.x, b.y, br, br), with: .color(b.c))
            g.fill(ellipsePath(b.x - br * 0.3, b.y - br * 0.35, br * 0.28, br * 0.2), with: .color(.white.opacity(0.6)))
        }
        g.volume(CGRect(x: -R, y: -R, width: R * 2, height: R * 2)) { l in
            l.stroke(ellipsePath(0, 0, R * 0.95, R * 0.95), with: .color(c), lineWidth: R * 0.11)
        }
        var shine = Path()
        shine.addArc(center: .zero, radius: R * 0.74, startAngle: .degrees(200), endAngle: .degrees(250), clockwise: false)
        g.stroke(shine, with: .color(.white.opacity(0.7)), style: StrokeStyle(lineWidth: R * 0.07, lineCap: .round))
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        guard W > 0 else { return }
        switch phase {
        case .began:
            let hit = (0..<2).first { i in
                let r = rattles[i]
                return r.held == nil && (hypot(p.x - r.x, p.y - r.y) < R * 1.25 || (abs(p.x - r.x) < R * 0.5 && p.y > r.y && p.y < r.y + R * 2.5))
            }
            if let i = hit {
                rattles[i].held = id; rattles[i].grab = CGPoint(x: rattles[i].x - p.x, y: rattles[i].y - p.y)
                for j in rattles[i].beads.indices { rattles[i].beads[j].vx += .random(in: -500...500); rattles[i].beads[j].vy -= .random(in: 200...600) }   // 잡는 순간 달그락
                S.tick(i * 3); Haptic.buzz(5)
            } else { poke = 0; energy = min(1, energy + 0.12); S.tick(2); sparks.add(0, p.x, p.y, vy: -120, life: 0.6, size: 0.7) }
        case .moved:
            guard let i = rattles.firstIndex(where: { $0.held == id }) else { return }
            rattles[i].x = clamp(p.x + rattles[i].grab.x, R * 0.6, W - R * 0.6)
            rattles[i].y = clamp(p.y + rattles[i].grab.y, H * 0.08 + R, H - R * 0.6)
        case .ended:
            guard let i = rattles.firstIndex(where: { $0.held == id }) else { return }
            rattles[i].held = nil; rattles[i].sx = clamp(rattles[i].vx, -1500, 1500); rattles[i].sy = clamp(rattles[i].vy, -1500, 1500)
        }
    }
}

extension Play {
    static let rattle = Play(id: "rattle", name: "딸랑이", hint: "딸랑이를 잡고 흔들어요.", make: { RattlePlay() }) { g, t in
        var h = g
        h.translateBy(x: 50, y: 84); h.rotate(by: .radians(sin(t * 6) * 0.22))
        h.fill(Path(roundedRect: CGRect(x: -4, y: -34, width: 8, height: 34), cornerRadius: 4), with: .color(.beech))
        h.fill(ellipsePath(0, -50, 21, 21), with: .color(Color.coral.opacity(0.35)))
        h.stroke(ellipsePath(0, -50, 21, 21), with: .color(.coral), lineWidth: 5)
        for (i, c) in [Color.mustard, .sky, .sage].enumerated() { h.fill(ellipsePath(Double(i - 1) * 9, -44 - Double(i % 2) * 6, 4.5, 4.5), with: .color(c)) }
    }
}
