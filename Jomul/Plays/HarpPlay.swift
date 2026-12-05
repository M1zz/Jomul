import SwiftUI

/// 하프: 굽은 틀에 길이가 다른 줄 열 개. 손가락으로 쓸면 지나가는 줄마다 차례로 튕기고(빨리 쓸수록 크게), 줄이 파르르 떨다가 잦아든다.
/// 줄 하나를 톡 치면 그 줄만 울린다. 두 옥타브 오음계라 어떻게 쓸어도 고운 소리가 난다.
final class HarpPlay: ToyModel {
    private struct Wire { var amp = 0.0, since = 9.0, dir = 1.0, at = 0.5 }
    private var clock = Clock(), sparks = Sparks()
    private var W = 0.0, H = 0.0
    private var u: Double { min(W, H) }
    private var wires = [Wire](repeating: Wire(), count: 10)
    private var fingers: [Int: CGPoint] = [:]
    private var joy = 0.0                          // 새가 들썩이는 정도
    private var gap: Double { W * 0.66 / 9 }
    private var bottom: Double { H * 0.84 }
    private func sx(_ i: Int) -> Double { W * 0.2 + Double(i) * gap }
    private func top(_ i: Int) -> Double { H * 0.16 + H * 0.42 * pow(Double(i) / 9, 1.2) }

    func tick(_ date: Date, _ size: CGSize) {
        W = size.width; H = size.height
        let dt = clock.step(date); sparks.tick(dt)
        joy *= exp(-1.2 * dt)
        for i in 0..<10 { wires[i].since += dt; wires[i].amp *= exp(-2.4 * dt) }
    }

    private func pluck(_ i: Int, _ v: Double, _ dir: Double, _ y: Double) {
        guard wires[i].since > 0.07 else { return }
        S.pluck(PENTA[i], v); Haptic.buzz(v > 0.7 ? 6 : 4)
        wires[i] = Wire(amp: v, since: 0, dir: dir, at: clamp((y - top(i)) / (bottom - top(i)), 0.15, 0.85))
        joy = min(1.5, joy + 0.3)
        if Int.random(in: 0..<3) == 0 { sparks.add(5, sx(i), top(i) - 6, vx: Double.random(in: -20...20), vy: -60, life: 1.1, size: 0.9) }
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        switch phase {
        case .began:
            fingers[id] = p
            let i = clamp(Int(((p.x - W * 0.2) / gap).rounded()), 0, 9)
            pluck(i, 0.7, p.x < sx(i) ? 1 : -1, p.y)
        case .moved:
            guard let q = fingers[id] else { return }
            fingers[id] = p
            let v = clamp(0.35 + abs(p.x - q.x) / 45, 0.35, 1)      // 빨리 쓸수록 크게
            let order = p.x > q.x ? Array(0..<10) : Array((0..<10).reversed())
            for i in order where (sx(i) - q.x) * (sx(i) - p.x) < 0 { pluck(i, v, p.x > q.x ? 1 : -1, p.y) }
        case .ended: fingers[id] = nil
        }
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        let T = clock.T, gold = Color(hex: 0xe0b63c), goldD = Color(hex: 0xc9952e)
        Backdrops.room(ctx, W, H, wall: 0xf1e9f6, floor: 0xe9d3ad, floorY: 0.88)
        // 틀: 기둥, 굽은 목, 울림통
        let px = W * 0.1, th = u * 0.05
        ctx.volume(CGRect(x: 0, y: 0, width: W, height: H)) { l in
            var neck = Path()
            neck.move(to: CGPoint(x: px, y: H * 0.13))
            neck.addQuadCurve(to: CGPoint(x: sx(4), y: top(4) - th * 0.3), control: CGPoint(x: sx(1), y: H * 0.1))
            neck.addQuadCurve(to: CGPoint(x: sx(9) + gap * 0.5, y: top(9) - th * 0.2), control: CGPoint(x: sx(7), y: top(7) - th * 0.3))
            l.stroke(neck, with: .color(gold), style: StrokeStyle(lineWidth: th, lineCap: .round, lineJoin: .round))
            l.fill(Path(roundedRect: CGRect(x: px - th / 2, y: H * 0.13 - th / 2, width: th, height: bottom - H * 0.13 + th), cornerRadius: th / 2), with: .color(gold))
            l.fill(ellipsePath(px, H * 0.13, th * 0.85, th * 0.85), with: .color(goldD))
            l.fill(Path(roundedRect: CGRect(x: W * 0.06, y: bottom, width: W * 0.88, height: u * 0.075), cornerRadius: u * 0.035), with: .color(goldD))
            l.fill(Path(roundedRect: CGRect(x: W * 0.06, y: bottom, width: W * 0.88, height: u * 0.03), cornerRadius: u * 0.015), with: .color(gold))
        }
        // 줄
        for i in 0..<10 {
            let w = wires[i], x = sx(i), t0 = top(i)
            let off = w.amp * sin(w.since * 46) * w.dir * min(gap * 0.5, 22)
            var p = Path()
            p.move(to: CGPoint(x: x, y: t0))
            p.addQuadCurve(to: CGPoint(x: x, y: bottom + 2), control: CGPoint(x: x + off * 2, y: t0 + (bottom - t0) * w.at))
            let base: Color = i % 5 == 0 ? .coral : (i % 5 == 3 ? .sky : .cream)
            ctx.stroke(p, with: .color(.ink.opacity(0.18)), style: StrokeStyle(lineWidth: 6.5 - Double(i) * 0.25, lineCap: .round))
            ctx.stroke(p, with: .color(base), style: StrokeStyle(lineWidth: 4.5 - Double(i) * 0.25, lineCap: .round))
            if w.amp > 0.05 { ctx.stroke(p, with: .color(.white.opacity(min(1, w.amp))), style: StrokeStyle(lineWidth: 2, lineCap: .round)) }
            ctx.fill(ellipsePath(x, t0, 4, 4), with: .color(goldD)); ctx.fill(ellipsePath(x, bottom + 3, 4, 4), with: .color(.walnut))
        }
        // 듣는 새
        ctx.thing(.bird, W * 0.8, H * 0.32 + sin(T * 1.6) * u * 0.012 - abs(sin(T * 9)) * joy * u * 0.03, k: u * 0.075, t: T * (0.3 + joy), shadow: false)
        sparks.draw(ctx)
    }
}

extension Play {
    static let harp = Play(id: "harp", name: "하프", hint: "줄을 쓸어서 소리를 내요.", make: { HarpPlay() }) { g, t in
        let d = g.pen(50, 86, k: 10), gold = Color(hex: 0xe0b63c), n = Int(t * 3) % 5
        d.l([(-3, 0), (-3, -6.4), (-1, -6.6), (1.2, -4.6), (3, -3.2)], gold, 0.7); d.r(-3.4, -0.6, 6.8, 0.8, 0.3, Color(hex: 0xc9952e))
        for i in 0..<5 {
            let x = -2 + Double(i) * 1.1, w = i == n ? sin(t * 40) * 0.2 : 0
            d.l([(x, -6.2 + Double(i) * 0.75), (x + w, -3), (x, -0.5)], i == 0 ? .coral : .cream, 0.18)
        }
    }
}
