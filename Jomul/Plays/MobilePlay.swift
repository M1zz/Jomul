import SwiftUI

/// 모빌: 가장 어린 아기를 위한 흑백·빨강 모양들이 천천히 도는 걸이에 실로 매달려 있다.
/// 건드리거나 쓸면 그 모양이 진자처럼 흔들리며 작은 종이 울리고, 화면을 쓸면 바람이 불어 모두 흔들린다.
/// 여럿이 함께 흔들리면 자장가 같은 음이 천천히 이어진다. 목표는 없고, 모든 것이 느리고 조용하다.
final class MobilePlay: ToyModel {
    private struct Toy { var len: Double; var phi = 0.0, om = 0.0, ring = 9.0; var x = 0.0, y = 0.0, ax = 0.0, ay = 0.0, z = 0.0 }
    private static let bells = [5, 7, 4, 8, 6, 9]
    private static let song = [2, 2, 3, 2, 2, 3, 2, 3, 5, 4, 3, 3, 2, 0, 0, 1, 2, 0, 1, 2]

    private var clock = Clock(), sparks = Sparks()
    private var W = 0.0, H = 0.0
    private var u: Double { min(W, H) }
    private var r: Double { u * 0.085 }
    private var hub: CGPoint { CGPoint(x: W / 2, y: H * 0.12) }
    private var toys = [0.34, 0.46, 0.3, 0.42, 0.36, 0.48].map { Toy(len: $0) }
    private var last: [Int: CGPoint] = [:]
    private var rot = 0.0, lull = 0.0, note = 0, puff = 0.0

    func tick(_ date: Date, _ size: CGSize) {
        W = size.width; H = size.height
        let dt = clock.step(date); sparks.tick(dt)
        rot += dt * 0.14
        let A = min(W * 0.36, H * 0.7)
        var swinging = 0
        for i in toys.indices {
            var t = toys[i]
            let th = rot + Double(i) / Double(toys.count) * TAU
            t.z = sin(th); t.ax = hub.x + cos(th) * A; t.ay = hub.y + H * 0.03 + t.z * H * 0.025
            // 진자: 긴 실일수록 느리게 흔들린다
            t.om += (-6.5 * (0.4 / t.len) * sin(t.phi) - 0.32 * t.om) * dt
            t.om = clamp(t.om, -1.6, 1.6); t.phi = clamp(t.phi + t.om * dt, -0.75, 0.75)
            t.x = t.ax + sin(t.phi) * H * t.len; t.y = t.ay + cos(t.phi) * H * t.len
            t.ring += dt
            if abs(t.phi) + abs(t.om) * 0.4 > 0.18 { swinging += 1 }
            toys[i] = t
        }
        // 셋 이상이 함께 흔들리면 자장가
        if swinging >= 3 {
            lull -= dt
            if lull <= 0 {
                lull = 0.85
                S.glass(PENTA[Self.song[note % Self.song.count]], 0.22); note += 1
                sparks.add(5, hub.x + Double.random(in: -1...1) * u * 0.2, hub.y + H * 0.1, vy: -22, life: 2.0, size: 0.9)
            }
        } else { lull = min(lull, 0.4) }
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        ctx.fill(Path(CGRect(x: -BLEED, y: -BLEED, width: W + BLEED * 2, height: H + BLEED * 2)), with: .color(Color(hex: 0xf3eee3)))
        ctx.fill(ellipsePath(W / 2, H * 0.56, u * 0.52, u * 0.52), with: .color(.white.opacity(0.55)))
        let A = min(W * 0.36, H * 0.7), wood = Color(hex: 0x8a6a4a)
        // 걸이
        var cord = Path(); cord.move(to: CGPoint(x: hub.x, y: -BLEED)); cord.addLine(to: hub)
        ctx.stroke(cord, with: .color(wood), lineWidth: 3)
        ctx.stroke(ellipsePath(hub.x, hub.y + H * 0.03, A, H * 0.025), with: .color(.beech), lineWidth: 5)
        for t in toys {
            var arm = Path(); arm.move(to: hub); arm.addLine(to: CGPoint(x: t.ax, y: t.ay))
            ctx.stroke(arm, with: .color(wood.opacity(0.7)), style: StrokeStyle(lineWidth: 3, lineCap: .round))
        }
        ctx.fill(ellipsePath(hub.x, hub.y, u * 0.022, u * 0.022), with: .color(.coral))
        // 뒤에 있는 것부터
        for i in toys.indices.sorted(by: { toys[$0].z < toys[$1].z }) {
            let t = toys[i]
            var line = Path(); line.move(to: CGPoint(x: t.ax, y: t.ay)); line.addLine(to: CGPoint(x: t.x, y: t.y))
            ctx.stroke(line, with: .color(Color.ink.opacity(0.55)), lineWidth: 2)
            let k = r * (1 + t.z * 0.12) * (1 + (t.ring < 0.3 ? sin(t.ring / 0.3 * .pi) * 0.12 : 0))
            var g = ctx
            g.translateBy(x: t.x, y: t.y); g.rotate(by: .radians(-t.phi))
            g.volume(CGRect(x: -k, y: -k, width: k * 2, height: k * 2)) { l in drawShape(l, i, k) }
        }
        sparks.draw(ctx)
    }

    /// 또렷한 대비: 과녁, 줄무늬, 바둑판, 얼굴, 별, 하트
    private func drawShape(_ l: GraphicsContext, _ i: Int, _ k: Double) {
        let d = Pen(g: l, k: k), black = Color(hex: 0x1c1c22), white = Color.white
        switch i {
        case 0:
            d.e(0, 0, 1, 1, black); d.e(0, 0, 0.74, 0.74, white); d.e(0, 0, 0.48, 0.48, black); d.e(0, 0, 0.22, 0.22, .coral)
        case 1:
            d.e(0, 0, 1, 1, white)
            var c = l; c.clip(to: ellipsePath(0, 0, k, k))
            for x in [-0.9, -0.3, 0.3] { c.fill(Path(CGRect(x: x * k, y: -k, width: k * 0.3, height: k * 2)), with: .color(black)) }
            l.stroke(ellipsePath(0, 0, k * 0.96, k * 0.96), with: .color(black), lineWidth: k * 0.08)
        case 2:
            d.r(-0.9, -0.9, 1.8, 1.8, 0.16, white)
            for j in 0..<9 where j % 2 == 0 { d.r(-0.9 + Double(j % 3) * 0.6, -0.9 + Double(j / 3) * 0.6, 0.6, 0.6, j == 4 ? 0 : 0.12, j == 4 ? .coral : black) }
        case 3:
            d.e(0, 0, 1, 1, black); d.e(0, 0, 0.9, 0.9, white)
            d.e(-0.36, -0.18, 0.14, 0.17, black); d.e(0.36, -0.18, 0.14, 0.17, black)
            var m = Path(); m.move(to: CGPoint(x: -0.42 * k, y: 0.22 * k)); m.addQuadCurve(to: CGPoint(x: 0.42 * k, y: 0.22 * k), control: CGPoint(x: 0, y: 0.72 * k))
            l.stroke(m, with: .color(black), style: StrokeStyle(lineWidth: k * 0.1, lineCap: .round))
            d.e(-0.62, 0.2, 0.14, 0.1, Color.coral.opacity(0.7)); d.e(0.62, 0.2, 0.14, 0.1, Color.coral.opacity(0.7))
        case 4:
            d.star(0, 0, 1.25, black); d.star(0, 0, 0.9, .mustard)
        default:
            let h = Pen(g: l, k: k * 0.78)
            h.p([(-1.05, -0.05), (1.05, -0.05), (0, 1.2)], .coral)
            for s in [-1.0, 1.0] { h.e(s * 0.52, -0.3, 0.6, 0.6, .coral) }
            h.e(-0.55, -0.48, 0.16, 0.12, .white.opacity(0.7), -0.5)
        }
    }

    private func ring(_ i: Int) {
        guard toys[i].ring > 0.45 else { return }
        toys[i].ring = 0
        S.bell(PENTA[Self.bells[i]], 0.26); Haptic.buzz(5)
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        guard W > 0 else { return }
        let reach = max(46, r * 1.5)
        switch phase {
        case .began:
            last[id] = p
            if let i = toys.indices.filter({ hypot(toys[$0].x - p.x, toys[$0].y - p.y) < reach }).min(by: { hypot(toys[$0].x - p.x, toys[$0].y - p.y) < hypot(toys[$1].x - p.x, toys[$1].y - p.y) }) {
                toys[i].om += toys[i].x >= p.x ? 1.1 : -1.1          // 누른 반대쪽으로 밀려난다
                ring(i)
            } else {
                // 빈 곳을 누르면 그 자리에서 숨결이 퍼진다
                for i in toys.indices {
                    let dx = toys[i].x - p.x, near = 1 / (1 + hypot(dx, toys[i].y - p.y) / (u * 0.4))
                    toys[i].om += (dx >= 0 ? 0.45 : -0.45) * near
                }
                S.glass(PENTA[2], 0.16); Haptic.buzz(3)
                sparks.add(6, p.x, p.y, vy: -18, life: 1.2)
            }
        case .moved:
            guard let q = last[id] else { return }
            let dx = clamp(p.x - q.x, -40, 40)
            for i in toys.indices {
                if hypot(toys[i].x - p.x, toys[i].y - p.y) < reach { toys[i].om += dx * 0.05; ring(i) }
                else { toys[i].om += dx * 0.006 }                    // 쓸면 바람
            }
            puff += abs(dx)
            if puff > 70 { puff = 0; sparks.add(6, p.x, p.y, vx: dx * 4, vy: -8, life: 0.9, size: 0.8) }
            last[id] = p
        case .ended:
            last[id] = nil
        }
    }
}

extension Play {
    static let mobile = Play(id: "mobile", name: "모빌", hint: "살랑살랑 건드리면 흔들리며 종이 울려요.", make: { MobilePlay() }) { g, t in
        g.stroke(Path { $0.move(to: CGPoint(x: 18, y: 26)); $0.addLine(to: CGPoint(x: 82, y: 26)) }, with: .color(.walnut), style: StrokeStyle(lineWidth: 4, lineCap: .round))
        for (i, x) in [26.0, 50, 74].enumerated() {
            let a = sin(t * 1.6 + Double(i)) * 0.25, len = i == 1 ? 46.0 : 32.0
            let q = CGPoint(x: x + sin(a) * len, y: 26 + cos(a) * len)
            g.stroke(Path { $0.move(to: CGPoint(x: x, y: 26)); $0.addLine(to: q) }, with: .color(.ink), lineWidth: 1.5)
            g.fill(ellipsePath(q.x, q.y, 10, 10), with: .color(i == 1 ? .coral : .ink))
            g.fill(ellipsePath(q.x, q.y, 5, 5), with: .color(.white))
        }
    }
}
