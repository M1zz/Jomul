import SwiftUI

/// 물컵 실로폰: 컵 여섯 개. 컵 안에서 손가락을 위아래로 끌면 물 높이가 따라오고(물이 많을수록 낮은 소리),
/// 컵을 톡 치면 숟가락이 땡 하고 지금 높이의 소리를 내며 물 위에 물결이 인다. 아이가 스스로 악기를 조율한다.
final class GlassesPlay: ToyModel {
    private static let scale = [261.63, 293.66, 329.63, 349.23, 392.0, 440.0, 493.88, 523.25, 587.33, 659.25]
    private static let tints: [UInt32] = [0xe8604a, 0xf5a03a, 0xf5c93a, 0x4fb8a0, 0x4fa3dc, 0x9a7fd0]
    private static let lo = 0.12, hi = 0.92
    private var clock = Clock(), sparks = Sparks()
    private var W = 0.0, H = 0.0
    private var u: Double { min(W, H) }
    private var level = [0, 2, 4, 5, 7, 9].map { 0.92 - Double($0) / 9 * 0.8 }
    private var ring = [Double](repeating: 9, count: 6), wob = [Double](repeating: 0, count: 6)
    private var spoon = 0, spoonT = 9.0
    private var fingers: [Int: (i: Int, y: Double, drag: Bool)] = [:]
    private var rows: Int { H > W * 1.2 ? 2 : 1 }
    private var gw: Double { min(W / Double(6 / rows) * 0.72, u * 0.24) }
    private var gh: Double { rows == 2 ? min(H * 0.27, gw * 2.1) : min(H * 0.5, gw * 2.1) }
    /// 컵 i의 가운데 x와 바닥 y
    private func geo(_ i: Int) -> (x: Double, y: Double) {
        let cols = 6 / rows, slot = W / Double(cols)
        return (slot * (Double(i % cols) + 0.5), rows == 2 ? H * (i < cols ? 0.5 : 0.88) : H * 0.82)
    }
    private func note(_ i: Int) -> Int { Int(((Self.hi - level[i]) / (Self.hi - Self.lo) * 9).rounded()) }

    func tick(_ date: Date, _ size: CGSize) {
        W = size.width; H = size.height
        let dt = clock.step(date); sparks.tick(dt); spoonT += dt
        for i in 0..<6 { ring[i] += dt; wob[i] *= exp(-2.2 * dt) }
    }

    private func strike(_ i: Int, _ v: Double) {
        let n = note(i), g = geo(i)
        S.glass(Self.scale[n], v); S.tick(n); Haptic.buzz(5)
        ring[i] = 0; wob[i] = 1; spoon = i; spoonT = 0
        sparks.add(5, g.x, g.y - gh - 8, vx: Double.random(in: -20...20), vy: -60, life: 1.0, size: 0.9)
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        switch phase {
        case .began:
            let i = (0..<6).min { hypot(geo($0).x - p.x, geo($0).y - gh / 2 - p.y) < hypot(geo($1).x - p.x, geo($1).y - gh / 2 - p.y) } ?? 0
            strike(i, 0.9)
            let g = geo(i)
            if abs(p.x - g.x) < gw * 0.5 + 16, p.y > g.y - gh - 24, p.y < g.y + 24 { fingers[id] = (i, p.y, false) }
        case .moved:
            guard var f = fingers[id] else { return }
            if !f.drag, abs(p.y - f.y) > 10 { f.drag = true }
            fingers[id] = f
            guard f.drag else { return }
            let before = note(f.i)
            level[f.i] = clamp((geo(f.i).y - p.y) / gh, Self.lo, Self.hi)        // 물 높이가 손가락을 따라온다
            wob[f.i] = max(wob[f.i], 0.45)
            if note(f.i) != before { S.drop(Self.scale[note(f.i)], 0.45); Haptic.buzz(3) }
        case .ended:
            if let f = fingers[id], f.drag { strike(f.i, 0.7) }                  // 다 맞췄으면 한 번 들려준다
            fingers[id] = nil
        }
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        let T = clock.T, w = gw, h = gh
        Backdrops.room(ctx, W, H, wall: 0xe6f1f4, floor: 0xddb987, floorY: geo(5).y / H - 0.015)
        if rows == 2 { ctx.fill(Path(CGRect(x: -BLEED, y: geo(0).y - 3, width: W + BLEED * 2, height: 14)), with: .color(.beech)) }
        for i in 0..<6 {
            let g = geo(i), top = g.y - h, tint = Color(hex: Self.tints[i])
            var cup = Path()
            cup.move(to: CGPoint(x: g.x - w / 2, y: top)); cup.addLine(to: CGPoint(x: g.x + w / 2, y: top))
            cup.addLine(to: CGPoint(x: g.x + w * 0.4, y: g.y - w * 0.12)); cup.addQuadCurve(to: CGPoint(x: g.x + w * 0.28, y: g.y), control: CGPoint(x: g.x + w * 0.39, y: g.y))
            cup.addLine(to: CGPoint(x: g.x - w * 0.28, y: g.y)); cup.addQuadCurve(to: CGPoint(x: g.x - w * 0.4, y: g.y - w * 0.12), control: CGPoint(x: g.x - w * 0.39, y: g.y))
            cup.closeSubpath()
            Backdrops.shadow(ctx, g.x, g.y + 3, w * 0.5)
            ctx.fill(cup, with: .color(.white.opacity(0.45)))
            // 물(컵 모양으로 잘라서)
            var c = ctx; c.clip(to: cup)
            let sy = g.y - h * level[i], amp = wob[i] * 5
            var water = Path()
            water.move(to: CGPoint(x: g.x - w / 2, y: g.y + 2))
            for j in 0...12 { let x = g.x - w / 2 + w * Double(j) / 12; water.addLine(to: CGPoint(x: x, y: sy + sin(Double(j) * 1.1 + T * 14) * amp + sin(T * 1.5 + Double(i)) * 1.2)) }
            water.addLine(to: CGPoint(x: g.x + w / 2, y: g.y + 2)); water.closeSubpath()
            c.fill(water, with: .color(tint.opacity(0.85)))
            c.fill(Path(CGRect(x: g.x - w / 2, y: sy + 6, width: w * 0.16, height: h)), with: .color(.white.opacity(0.22)))
            if ring[i] < 1 { for q in [0.0, 0.3] where ring[i] > q { let a = ring[i] - q; c.stroke(ellipsePath(g.x, sy + 2, w * 0.5 * a * 1.4, w * 0.1 * a * 1.4 + 2), with: .color(.white.opacity(0.9 * (1 - a))), lineWidth: 2.5) } }
            for j in 0..<3 { let b = (T * 0.3 + Double(j) * 0.37 + Double(i) * 0.2).truncatingRemainder(dividingBy: 1); c.fill(ellipsePath(g.x + (Double(j) - 1) * w * 0.22, g.y - b * h * level[i], 2.5, 2.5), with: .color(.white.opacity(0.5 * (1 - b)))) }
            ctx.stroke(cup, with: .color(.white.opacity(0.95)), style: StrokeStyle(lineWidth: 4, lineJoin: .round))
            ctx.stroke(cup, with: .color(Color.ink.opacity(0.12)), style: StrokeStyle(lineWidth: 1, lineJoin: .round))
            let d = ctx.pen(g.x, g.y - h * 0.09 - wob[i] * 3, k: w)
            d.eyes(0, -0.06, 0.14, 0.045); d.smile(0, 0.02, 0.07)
        }
        // 숟가락: 마지막으로 친 컵 옆에서 까딱
        let g = geo(spoon), hitA = spoonT < 0.25 ? sin(.pi * spoonT / 0.25) : 0
        let sd = g.x > W * 0.7 ? -1.0 : 1.0          // 오른쪽 끝 컵은 왼쪽에서 친다
        var s = ctx; s.translateBy(x: g.x + sd * (w * 0.5 + w * 0.3 * (1 - hitA)), y: g.y - h * 1.02 + sin(T * 2) * 2); s.rotate(by: .radians(sd * (0.5 - hitA * 0.5)))
        s.volume(CGRect(x: -w * 0.3, y: -w * 0.9, width: w * 0.6, height: w * 1.2)) { l in
            let d = Pen(g: l, k: w)
            d.r(-0.035, -0.75, 0.07, 0.7, 0.035, Color(hex: 0xb8c0c6)); d.e(0, 0.05, 0.13, 0.18, Color(hex: 0xcfd6da)); d.e(-0.03, 0.02, 0.05, 0.09, .white.opacity(0.7))
        }
        sparks.draw(ctx)
    }
}

extension Play {
    static let glasses = Play(id: "glasses", name: "물컵 실로폰", hint: "물을 채우고 컵을 톡 쳐요.", make: { GlassesPlay() }) { g, t in
        for (i, c) in [Color.coral, .mustard, .sky].enumerated() {
            let d = g.pen(24 + Double(i) * 26, 86, k: 10), lv = [2.6, 1.7, 0.9][i] + (Int(t * 1.5) % 3 == i ? sin(t * 20) * 0.12 : 0)
            d.r(-1.05, -3.6, 2.1, 3.6, 0.3, .white.opacity(0.7)); d.r(-0.85, -lv, 1.7, lv - 0.15, 0.2, c)
        }
    }
}
