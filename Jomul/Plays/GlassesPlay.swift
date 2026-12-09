import SwiftUI

/// 물컵 실로폰: 컵 여섯 개. 컵 안에서 손가락을 위아래로 끌면 물 높이가 따라오고(물이 많을수록 낮은 소리),
/// 컵을 톡 치면 숟가락이 날아와 땡 하고 지금 높이의 소리를 내며 물 위에 물결이 인다. 아이가 스스로 악기를 조율한다.
final class GlassesPlay: ToyModel {
    private static let scale = [261.63, 293.66, 329.63, 349.23, 392.0, 440.0, 493.88, 523.25, 587.33, 659.25]
    private static let tints: [UInt32] = [0xe8604a, 0xf5a03a, 0xf5c93a, 0x4fb8a0, 0x4fa3dc, 0x9a7fd0]
    private static let lo = 0.12, hi = 0.92
    private var clock = Clock(), sparks = Sparks()
    private var W = 0.0, H = 0.0
    private var u: Double { min(W, H) }
    private var big: Bool { Qd.big(W, H) }
    private var level = [0, 2, 4, 5, 7, 9].map { 0.92 - Double($0) / 9 * 0.8 }
    private var ring = [Double](repeating: 9, count: 6), wob = [Double](repeating: 0, count: 6)
    private var squash = [QdSpring](repeating: QdSpring(), count: 6)
    private var spoon = 0, spoonT = 9.0, spX = QdSpring(), spY = QdSpring(), placed = false, demoT = 0.0, demoN = 0
    private var fingers: [Int: (i: Int, y: Double, drag: Bool)] = [:]
    private var rolls = Rolls()   // 화면이 돌면 컵 여섯이 굴러서 제자리를 찾는다
    private var rows: Int { !big && H > W * 1.2 ? 2 : 1 }
    private var cols: Int { 6 / rows }
    private var slot: Double { min(W / Double(cols), big ? 142 : 160) }              // 아이패드에서도 컵은 손 크기 그대로
    private var gw: Double { min(slot * 0.72, u * 0.24, 112) }
    private var gh: Double { rows == 2 ? min(H * 0.27, gw * 2.1) : min(H * 0.5, gw * 2.1) }
    /// 컵 i의 가운데 x와 바닥 y
    private func geo(_ i: Int) -> (x: Double, y: Double) {
        let x = W / 2 + (Double(i % cols) - Double(cols - 1) / 2) * slot
        return (x, rows == 2 ? H * (i < cols ? 0.52 : 0.88) : H * (big ? 0.66 : 0.84))
    }
    private func note(_ i: Int) -> Int { Int(((Self.hi - level[i]) / (Self.hi - Self.lo) * 9).rounded()) }
    private func spoonHome(_ i: Int) -> (x: Double, y: Double, side: Double) {
        let g = geo(i), sd = g.x > W * 0.7 ? -1.0 : 1.0                  // 오른쪽 끝 컵은 왼쪽에서 친다
        return (g.x + sd * gw * 0.62, g.y - gh * 1.0, sd)
    }

    func tick(_ date: Date, _ size: CGSize) {
        W = size.width; H = size.height
        let dt = clock.step(date); sparks.tick(dt); spoonT += dt
        rolls.track(size, dt, (0..<6).map { CGPoint(x: geo($0).x, y: geo($0).y - gh / 2) }, r: gw / 2)
        for i in 0..<6 { ring[i] += dt; wob[i] *= exp(-2.2 * dt); squash[i].step(0, dt, k: 260, c: 11) }
        let h = spoonHome(spoon)
        if !placed { placed = true; spX.x = h.x; spY.x = h.y }
        spX.step(h.x, dt, k: 240, c: 22); spY.step(h.y, dt, k: 240, c: 22)
        if Qd.demo > 0 { demoT += dt; if demoT > 0.55 { demoT = 0; strike([0, 3, 5, 1, 4, 2][demoN % 6], 0.8); demoN += 1 } }   // (확인용)
    }

    private func strike(_ i: Int, _ v: Double) {
        let n = note(i), g = geo(i)
        S.glass(Self.scale[n], v); S.tick(n); Haptic.buzz(5)
        ring[i] = 0; wob[i] = 1; spoon = i; spoonT = 0; squash[i].v -= 2.6
        let sy = g.y - gh * level[i]
        sparks.add(5, g.x, g.y - gh - 8, vx: Double.random(in: -20...20), vy: -60, life: 1.0, size: 1.0)
        for j in 0..<3 { sparks.add(3, g.x + Double(j - 1) * gw * 0.2, sy, vx: Double(j - 1) * 50, vy: -150 - Double.random(in: 0...60), life: 0.5, c: Color(hex: Self.tints[i]).opacity(0.9), size: 0.8) }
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
        Backdrops.plain(ctx, W, H, 0xe9f3f1)
        let dragging = Set(fingers.values.filter { $0.drag }.map { $0.i })
        for i in 0..<6 {
            let ctx = rolls.on(ctx, i)
            let g = geo(i), tint = Color(hex: Self.tints[i]), sq = clamp(squash[i].x, -0.2, 0.2)
            // 컵받침
            ctx.fill(ellipsePath(g.x, g.y + 5, w * 0.56, w * 0.11), with: .color(.black.opacity(0.12)))
            ctx.fill(ellipsePath(g.x, g.y + 1, w * 0.54, w * 0.1), with: .color(Qd.C(0xfbf6ea))); ctx.fill(ellipsePath(g.x, g.y + 1, w * 0.4, w * 0.07), with: .color(tint.opacity(0.35)))
            var cg = ctx; cg.translateBy(x: g.x, y: g.y); cg.scaleBy(x: 1 - sq * 0.5, y: 1 + sq * 0.5); cg.translateBy(x: -g.x, y: -g.y)   // 맞으면 통 하고 출렁
            let top = g.y - h
            var cup = Path()
            cup.move(to: CGPoint(x: g.x - w / 2, y: top)); cup.addLine(to: CGPoint(x: g.x + w / 2, y: top))
            cup.addLine(to: CGPoint(x: g.x + w * 0.4, y: g.y - w * 0.14)); cup.addQuadCurve(to: CGPoint(x: g.x + w * 0.26, y: g.y), control: CGPoint(x: g.x + w * 0.39, y: g.y))
            cup.addLine(to: CGPoint(x: g.x - w * 0.26, y: g.y)); cup.addQuadCurve(to: CGPoint(x: g.x - w * 0.4, y: g.y - w * 0.14), control: CGPoint(x: g.x - w * 0.39, y: g.y))
            cup.closeSubpath()
            if dragging.contains(i) { Qd.glow(cg, g.x, g.y - h / 2, h * 0.75, tint, 0.35) }      // 물을 맞추는 동안 컵이 빛난다
            cg.fill(cup, with: .color(.white.opacity(0.5)))
            // 물(컵 모양으로 잘라서)
            var c = cg; c.clip(to: cup)
            let sy = g.y - h * level[i], amp = wob[i] * 5
            var water = Path()
            water.move(to: CGPoint(x: g.x - w / 2, y: g.y + 2))
            for j in 0...12 { let x = g.x - w / 2 + w * Double(j) / 12; water.addLine(to: CGPoint(x: x, y: sy + sin(Double(j) * 1.1 + T * 14) * amp + sin(T * 1.5 + Double(i)) * 1.2)) }
            water.addLine(to: CGPoint(x: g.x + w / 2, y: g.y + 2)); water.closeSubpath()
            c.fill(water, with: .color(tint.opacity(0.88)))
            c.fill(Path(CGRect(x: g.x - w / 2, y: sy - 8, width: w, height: 11 + amp)), with: .color(.white.opacity(0.22)))                 // 물 윗면
            c.fill(Path(CGRect(x: g.x - w / 2, y: g.y - w * 0.13, width: w, height: w * 0.13)), with: .color(.black.opacity(0.08)))          // 두꺼운 유리 바닥
            if ring[i] < 1 { for q in [0.0, 0.3] where ring[i] > q { let a = ring[i] - q; c.stroke(ellipsePath(g.x, sy + 2, w * 0.5 * a * 1.4, w * 0.1 * a * 1.4 + 2), with: .color(.white.opacity(0.9 * (1 - a))), lineWidth: 3) } }
            for j in 0..<3 { let b = (T * 0.3 + Double(j) * 0.37 + Double(i) * 0.2).truncatingRemainder(dividingBy: 1); c.fill(ellipsePath(g.x + (Double(j) - 1) * w * 0.22, g.y - b * h * level[i], 3, 3), with: .color(.white.opacity(0.5 * (1 - b)))) }
            c.fill(Path(roundedRect: CGRect(x: g.x - w * 0.4, y: top + h * 0.08, width: w * 0.1, height: h * 0.74), cornerRadius: w * 0.05), with: .color(.white.opacity(0.38)))   // 유리에 비친 빛
            cg.stroke(cup, with: .color(.white.opacity(0.95)), style: StrokeStyle(lineWidth: 4.5, lineJoin: .round))
            cg.stroke(cup, with: .color(Color.ink.opacity(0.14)), style: StrokeStyle(lineWidth: 1.2, lineJoin: .round))
            cg.fill(Path(roundedRect: CGRect(x: g.x - w / 2 - 3, y: top - 3, width: w + 6, height: 7), cornerRadius: 3.5), with: .color(.white))
            // 얼굴: 물이 낮으면 유리 위에, 맞으면 눈을 꼭 감고 "오!"
            let fk = min(w, 104.0), d = cg.pen(g.x, g.y - h * 0.11 - wob[i] * 3, k: fk)
            let hitNow = ring[i] < 0.35, blink = (T + Double(i) * 0.9).truncatingRemainder(dividingBy: 4.3) < 0.12
            if hitNow { for s in [-1.0, 1.0] { d.l([(s * 0.15 - 0.055, -0.05), (s * 0.15, -0.095), (s * 0.15 + 0.055, -0.05)], .ink, 0.035) }; d.e(0, 0.05, 0.045, 0.055, .ink) }
            else if blink { for s in [-1.0, 1.0] { d.l([(s * 0.15 - 0.05, -0.06), (s * 0.15 + 0.05, -0.06)], .ink, 0.035) }; d.smile(0, 0.02, 0.07) }
            else { d.eyes(0, -0.06, 0.15, 0.05); d.smile(0, 0.02, 0.07) }
            d.blush(0, 0.02, 0.27)
        }
        // 숟가락: 마지막으로 친 컵 옆으로 날아가 까딱 친다
        let hm = spoonHome(spoon), hitA = spoonT < 0.25 ? sin(.pi * spoonT / 0.25) : 0, sk = min(w, 104.0)
        var s = ctx; s.translateBy(x: spX.x - hm.side * sk * 0.2 * hitA, y: spY.x + sin(T * 2) * 3 + sk * 0.08 * hitA); s.rotate(by: .radians(hm.side * (0.55 - hitA * 0.6)))
        s.volume(CGRect(x: -sk * 0.4, y: -sk * 1.3, width: sk * 0.8, height: sk * 1.8)) { l in
            let d = Pen(g: l, k: sk)
            d.r(-0.055, -1.2, 0.11, 0.72, 0.055, Qd.C(0xc99a62)); d.r(-0.055, -1.2, 0.045, 0.72, 0.02, Qd.C(0xddb987))      // 나무 손잡이
            d.r(-0.04, -0.52, 0.08, 0.36, 0.04, Qd.C(0xb8c0c6)); d.e(0, 0, 0.19, 0.25, Qd.C(0xcfd6da)); d.e(0, 0.015, 0.14, 0.2, Qd.C(0xb8c0c6)); d.e(-0.05, -0.06, 0.05, 0.1, .white.opacity(0.75))
        }
        sparks.draw(ctx)
    }
}

extension Play {
    static let glasses = Play(id: "glasses", name: "물컵 실로폰", hint: "물을 채우고 컵을 톡 쳐요.", make: { GlassesPlay() }) { g, t in
        let n = Int(t * 1.5) % 3
        g.fill(Path(roundedRect: CGRect(x: 8, y: 84, width: 84, height: 6), cornerRadius: 3), with: .color(Qd.C(0xddb987)))
        for (i, c) in [Color.coral, .mustard, .sky].enumerated() {
            let d = g.pen(22 + Double(i) * 28, 85, k: 10), hit = n == i, lv = [2.9, 2.0, 1.1][i] + (hit ? sin(t * 20) * 0.14 : 0)
            d.p([(-1.15, -4.0), (1.15, -4.0), (0.9, 0), (-0.9, 0)], .white.opacity(0.75))
            d.p([(-1.15 + (4.0 - lv) * 0.06, -lv), (1.15 - (4.0 - lv) * 0.06, -lv), (0.9, 0), (-0.9, 0)], c)
            d.r(-0.95, -3.7, 0.25, 2.9, 0.12, .white.opacity(0.45))
            d.eyes(0, -0.75, 0.36, 0.11); d.smile(0, -0.5, 0.16)
        }
        var s = g; s.translateBy(x: 36 + Double(n) * 28, y: 36); s.rotate(by: .radians(0.6 - abs(sin(t * 1.5 * .pi)) * 0.5))
        let p = Pen(g: s, k: 10)
        p.r(-0.12, -2.0, 0.24, 1.8, 0.12, Qd.C(0xc99a62)); p.e(0, 0, 0.42, 0.55, Qd.C(0xcfd6da))
    }
}
