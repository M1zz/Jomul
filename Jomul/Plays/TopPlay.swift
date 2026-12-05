import SwiftUI

/// 팽이 — 마루 위 팽이 셋(위에서 본 모습). 팽이를 휙 쓸고 지나가면 돈다. 빨리 쓸수록 오래 돈다.
/// 도는 동안 색 조각이 고리로 번지고 웅 소리가 나며(빠를수록 높다), 돌아다니다 서로 부딪힌다.
/// 느려지면 비틀거리다 쓰러진다. 도는 팽이를 톡 누르면 멈춘다. 셋이 함께 돌면 환호.
final class TopPlay: ToyModel {
    private struct Top {
        var x = 0.0, y = 0.0, vx = 0.0, vy = 0.0
        var w = 0.0, a = 0.0                     // 도는 빠르기(rad/s)와 각도
        var tilt = 1.0, dir = 0.0                // 기운 정도(1이면 누움)와 기운 쪽
        var phi = 0.0, hum = 0.0, bump = 9.0
        var colors: [Color]
    }
    private struct Finger { var last: CGPoint, at: Double, start: CGPoint, vx = 0.0, vy = 0.0, on = -1, path = 0.0, inside: Set<Int> = [] }
    private var clock = Clock(), sparks = Sparks()
    private var W = 0.0, H = 0.0
    private var u: Double { min(W, H) }
    private var R: Double { u * 0.13 }
    private var tops: [Top] = []
    private var fingers: [Int: Finger] = [:]
    private var allSpun = false
    private var tray: CGRect { CGRect(x: W * 0.04, y: H * 0.11, width: W * 0.92, height: H * 0.85) }

    func tick(_ date: Date, _ size: CGSize) {
        let fresh = W == 0
        W = size.width; H = size.height
        let dt = clock.step(date); sparks.tick(dt)
        if fresh {
            let sets: [[Color]] = [[.coral, .mustard, .cream], [.sky, .sage, .cream], [.plum, .mustard, .coral]]
            let at = [(0.22, 0.3), (0.5, 0.7), (0.78, 0.3)]
            tops = (0..<3).map { Top(x: tray.minX + tray.width * at[$0].0, y: tray.minY + tray.height * at[$0].1, dir: Double($0) * 2.1, colors: sets[$0]) }
        }
        let box = tray.insetBy(dx: R + 4, dy: R + 4)
        for i in tops.indices {
            var t = tops[i]; t.bump += dt
            if t.w > 0 {
                t.w = max(0, t.w - (1.5 + 0.12 * t.w) * dt); t.a += t.w * dt
                t.phi += Double.random(in: -3...3) * dt + 0.6 * dt; t.dir += 5 * dt
                let push = 60 * min(1, t.w / 20) + (t.w < 10 ? 50 : 0)                  // 돌아다닌다(비틀거릴 땐 더)
                t.vx += cos(t.phi) * push * dt; t.vy += sin(t.phi) * push * dt
                t.hum -= dt
                if t.hum <= 0 { t.hum = 0.32; S.glass(120 + t.w * 7 + Double(i) * 18, 0.1 + min(0.16, t.w / 300)) }
                if t.w == 0 { S.knock(.wood, 0.6); Haptic.buzz(5); t.bump = 0 }        // 툭 쓰러짐
            }
            let lean = t.w >= 10 ? 0 : t.w > 0 ? (1 - t.w / 10) * 0.5 : 1
            t.tilt += (lean - t.tilt) * min(1, dt * 8)
            let drag = t.w > 0 ? 1.0 : 4.0
            t.vx *= max(0, 1 - drag * dt); t.vy *= max(0, 1 - drag * dt)
            t.x += t.vx * dt; t.y += t.vy * dt
            let sp = hypot(t.vx, t.vy)
            if t.x < box.minX || t.x > box.maxX { t.vx = -t.vx * 0.8; t.x = clamp(t.x, box.minX, box.maxX); if sp > 40 { S.knock(.wood, sp / 400) } }
            if t.y < box.minY || t.y > box.maxY { t.vy = -t.vy * 0.8; t.y = clamp(t.y, box.minY, box.maxY); if sp > 40 { S.knock(.wood, sp / 400) } }
            tops[i] = t
        }
        for i in 0..<tops.count {                                                    // 서로 부딪히면 튕기고 딱
            for j in (i + 1)..<tops.count {
                let dx = tops[j].x - tops[i].x, dy = tops[j].y - tops[i].y, d = max(0.01, hypot(dx, dy))
                guard d < R * 2 else { continue }
                let nx = dx / d, ny = dy / d, over = (R * 2 - d) / 2
                tops[i].x -= nx * over; tops[i].y -= ny * over; tops[j].x += nx * over; tops[j].y += ny * over
                let rel = (tops[j].vx - tops[i].vx) * nx + (tops[j].vy - tops[i].vy) * ny
                guard rel < 0 else { continue }
                let kick = -rel + (tops[i].w + tops[j].w) * 2.5
                tops[i].vx -= nx * kick * 0.5; tops[i].vy -= ny * kick * 0.5; tops[j].vx += nx * kick * 0.5; tops[j].vy += ny * kick * 0.5
                tops[i].w *= 0.92; tops[j].w *= 0.92
                if kick > 25 {
                    S.wood(PENTA[3 + i + j], clamp(kick / 250, 0.2, 0.8)); Haptic.buzz(5)
                    sparks.burst(tops[i].x + nx * R, tops[i].y + ny * R, n: 5, speed: 120)
                }
            }
        }
        let spun = !tops.contains { $0.w < 10 }
        if spun, !allSpun { Cheer.win(&sparks, W / 2, H / 2) }
        if spun { allSpun = true } else if !tops.contains(where: { $0.w > 0 }) { allSpun = false }
    }

    private func top(_ ctx: GraphicsContext, _ t: Top, _ i: Int) {
        let hop = t.bump < 0.25 ? sin(t.bump / 0.25 * .pi) * R * 0.12 : 0
        let rock = t.w == 0 ? sin(clock.T * 1.6 + Double(i) * 2) * 0.04 : 0       // 누운 팽이도 가만있지 않고 살짝 흔들린다
        ctx.fill(ellipsePath(t.x + cos(t.dir) * R * 0.2 * t.tilt, t.y + R * 0.14 + sin(t.dir) * R * 0.2 * t.tilt, R * 1.02, R * 0.98), with: .color(.black.opacity(0.14)))
        var g = ctx
        g.translateBy(x: t.x, y: t.y - hop); g.rotate(by: .radians(t.dir + rock))
        g.translateBy(x: R * 0.3 * t.tilt, y: 0); g.scaleBy(x: 1 - 0.45 * t.tilt, y: 1)
        let blend = clamp((t.w - 8) / 10, 0, 1)
        g.volume(CGRect(x: -R, y: -R, width: R * 2, height: R * 2)) { l in
            for k in 0..<6 {                                                         // 색 조각 여섯
                var p = Path()
                let a0 = t.a - t.dir + Double(k) / 6 * TAU
                p.move(to: .zero); p.addArc(center: .zero, radius: R, startAngle: .radians(a0), endAngle: .radians(a0 + TAU / 6 + 0.02), clockwise: false); p.closeSubpath()
                l.fill(p, with: .color(t.colors[k % 3]))
            }
            if blend > 0 {                                                           // 빨리 돌면 조각이 고리로 번진다
                for (k, f) in [1.0, 0.74, 0.46].enumerated() { l.fill(ellipsePath(0, 0, R * f, R * f), with: .color(t.colors[k].opacity(blend))) }
                for k in 0..<3 {
                    var arc = Path()
                    let a0 = t.a * 0.23 + Double(k) * 2.1, rr = R * (0.86 - Double(k) * 0.26)
                    arc.addArc(center: .zero, radius: rr, startAngle: .radians(a0), endAngle: .radians(a0 + 0.9), clockwise: false)
                    l.stroke(arc, with: .color(.white.opacity(0.5 * blend)), style: StrokeStyle(lineWidth: R * 0.06, lineCap: .round))
                }
            }
            l.stroke(ellipsePath(0, 0, R * 0.97, R * 0.97), with: .color(.walnut.opacity(0.35)), lineWidth: R * 0.06)
        }
        // 꼭지(얼굴): 기울면 기운 쪽으로 쏠린다
        let kx = t.x + cos(t.dir) * R * 0.75 * t.tilt, ky = t.y - hop + sin(t.dir) * R * 0.75 * t.tilt
        let d = ctx.pen(kx, ky, k: R * 0.3)
        d.e(0, 0.12, 1, 1, .black.opacity(0.12)); d.e(0, 0, 1, 1, .maple)
        d.eyes(0, -0.1, 0.38, 0.14)
        if t.w > 10 { d.e(0, 0.36, 0.16, 0.2, .ink) } else { d.smile(0, 0.25, 0.22) }
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        ctx.fill(Path(CGRect(x: -BLEED, y: -BLEED, width: W + BLEED * 2, height: H + BLEED * 2)), with: .color(Color(hex: 0xcfe6ee)))
        Backdrops.tray(ctx, tray, radius: 28)
        ctx.stroke(Path(roundedRect: tray.insetBy(dx: 10, dy: 10), cornerRadius: 20), with: .color(.white.opacity(0.4)), lineWidth: 3)
        for (i, t) in tops.enumerated() where t.w == 0 { top(ctx, t, i) }
        for (i, t) in tops.enumerated() where t.w > 0 { top(ctx, t, i) }
        sparks.draw(ctx)
    }

    private func flick(_ i: Int, _ speed: Double, _ vx: Double, _ vy: Double) {
        let w0 = clamp(speed * 0.03, 10, 55)
        tops[i].w = min(62, max(tops[i].w, w0) + (tops[i].w > 0 ? w0 * 0.25 : 0))
        let k = min(160, speed * 0.06) / max(1, speed)
        tops[i].vx += vx * k; tops[i].vy += vy * k; tops[i].bump = 0; tops[i].hum = 0
        S.drop(PENTA[2 + i * 2], 0.5); S.tick(i); Haptic.buzz(w0 > 30 ? 10 : 7)
        sparks.burst(tops[i].x, tops[i].y, n: 6, speed: 100 + w0 * 3, colors: tops[i].colors)
        World.shared.add(1.5)
    }
    private func segDist(_ a: CGPoint, _ b: CGPoint, _ c: CGPoint) -> Double {
        let dx = b.x - a.x, dy = b.y - a.y, l2 = dx * dx + dy * dy
        let k = l2 == 0 ? 0 : clamp(((c.x - a.x) * dx + (c.y - a.y) * dy) / l2, 0, 1)
        return hypot(a.x + dx * k - c.x, a.y + dy * k - c.y)
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        let now = Date().timeIntervalSinceReferenceDate
        switch phase {
        case .began:
            var f = Finger(last: p, at: now, start: p)
            var bd = max(40, R * 1.2)
            for (i, t) in tops.enumerated() { let d = hypot(t.x - p.x, t.y - p.y); if d < bd { bd = d; f.on = i } }
            fingers[id] = f
            if f.on >= 0 { tops[f.on].bump = 0; S.tick(f.on + 2); Haptic.buzz(4) }
            else { S.tick(Int.random(in: 0...4)); sparks.add(0, p.x, p.y, vy: -130, life: 0.6, c: [Color.coral, .mustard, .sky].randomElement()!) }
        case .moved:
            guard var f = fingers[id] else { return }
            let dtm = max(0.004, now - f.at)
            f.vx = f.vx * 0.5 + (p.x - f.last.x) / dtm * 0.5; f.vy = f.vy * 0.5 + (p.y - f.last.y) / dtm * 0.5
            f.path += hypot(p.x - f.last.x, p.y - f.last.y)
            let speed = hypot(f.vx, f.vy)
            for (i, t) in tops.enumerated() {
                if segDist(f.last, p, CGPoint(x: t.x, y: t.y)) < max(40, R * 1.15) {
                    if !f.inside.contains(i), speed > 150, f.path > 12 { f.inside.insert(i); flick(i, speed, f.vx, f.vy) }
                } else { f.inside.remove(i) }
            }
            f.last = p; f.at = now; fingers[id] = f
        case .ended:
            guard let f = fingers.removeValue(forKey: id), f.on >= 0, f.path < 12 else { return }
            let i = f.on
            if tops[i].w > 0 {                                           // 도는 팽이를 톡: 멈춘다
                tops[i].w = 0; tops[i].vx = 0; tops[i].vy = 0; tops[i].bump = 0
                S.thock(); S.knock(.wood, 0.5); Haptic.buzz(8)
            } else {                                                     // 누운 팽이를 톡: 데구루루 조금 구른다
                let a = Double.random(in: 0..<TAU)
                tops[i].dir = a; tops[i].vx += cos(a) * 120; tops[i].vy += sin(a) * 120
                S.wood(PENTA[i * 2 + 1], 0.5); Haptic.buzz(5)
            }
        }
    }
}

extension Play {
    static let top = Play(id: "top", name: "팽이", hint: "팽이를 휙 쓸어 돌려요.", make: { TopPlay() }) { g, t in
        let lean = sin(t * 2.4) * 0.12
        let d = g.pen(50, 86, k: 20).turned(0, 0, lean)
        d.p([(-1.5, -1.7), (1.5, -1.7), (0, 0)], .coral)
        d.r(-1.5, -2.1, 3.0, 0.5, 0.2, .mustard)
        d.r(-1.5 + (sin(t * 9) + 1) * 1.1, -2.1, 0.8, 0.5, 0.2, .cream)
        d.r(-0.14, -2.9, 0.28, 0.9, 0.12, .walnut)
    }
}
