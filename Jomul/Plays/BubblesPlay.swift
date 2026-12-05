import SwiftUI

/// 비눗방울: 아무 데나 꾹 누르고 있으면 손가락 위에서 방울이 점점 커지고(출렁출렁, 소리가 점점 높아진다), 떼면 둥실 떠오른다.
/// 너무 오래 누르면 팡 터지며 물방울이 튄다. 떠다니는 방울은 서로 말랑하게 밀고, 톡 치면 터진다(큰 방울은 낮은 소리, 작은 방울은 높은 소리).
/// 가끔 방울 안에 작은 친구가 타고 있어서, 터지면 낙하산을 타고 내려온다. 다섯이 풀밭에 모이면 환호한다.
final class BubblesPlay: ToyModel {
    private struct Bubble { var x: Double, y: Double, r: Double; var vx = 0.0, vy = -50.0; var hue: Int; var seed: Double; var age = 0.0; var friend: K? }
    private struct Grow { var x: Double, y: Double; var t = 0.0; var hue: Int; var burst = false }
    private struct Pal { var kind: K; var x: Double, y: Double; var seed: Double; var landed = -1.0 }

    private static let hues: [Color] = [.sky, .plum, Color(hex: 0xf2a0b0), .sage, .mustard]
    private static let friends: [K] = [.chick, .frog, .duck, .penguin, .snail, .bear]
    private var clock = Clock(), sparks = Sparks()
    private var W = 0.0, H = 0.0
    private var u: Double { min(W, H) }
    private var bubbles: [Bubble] = [], grows: [Int: Grow] = [:], pals: [Pal] = []
    private var doneT = -1.0

    private var gy: Double { H * 0.9 }
    private var rmax: Double { u * 0.2 }
    private func radius(_ t: Double) -> Double { 14 + (rmax - 14) * min(1, t / 2.6) }
    private func centerY(_ g: Grow) -> Double { max(H * 0.09 + radius(g.t), g.y - radius(g.t) - 16) }   // 손가락에 가리지 않게 위에서 자란다

    func tick(_ date: Date, _ size: CGSize) {
        W = size.width; H = size.height
        let dt = clock.step(date), T = clock.T
        sparks.tick(dt)
        for (id, g) in grows where !g.burst {
            var n = g
            n.t += dt
            if Int(g.t / 0.14) != Int(n.t / 0.14) { S.glass(300 * pow(2, n.t / 1.3), 0.1) }   // 커질수록 높아지는 소리
            if n.t > 2.6 {   // 너무 커서 팡
                n.burst = true
                S.pop(); S.splash(0.3); Haptic.buzz(11)
                sparks.burst(g.x, centerY(g), n: 16, kind: 3, speed: 260, colors: [.white, Self.hues[g.hue]])
            }
            grows[id] = n
        }
        if grows.isEmpty, Int(T * 0.7) != Int((T - dt) * 0.7) { sparks.add(2, W / 2, gy - u * 0.2, vx: Double.random(in: -20...20), vy: -40, life: 1.6) }
        for i in bubbles.indices {
            bubbles[i].age += dt
            bubbles[i].vy += (-26 - bubbles[i].vy) * dt * 1.5
            bubbles[i].vx += (sin(T * 0.7 + bubbles[i].seed) * 14 - bubbles[i].vx) * dt
            for j in bubbles.indices where j > i {   // 서로 말랑하게 민다
                let dx = bubbles[j].x - bubbles[i].x, dy = bubbles[j].y - bubbles[i].y, d = max(1, hypot(dx, dy)), over = bubbles[i].r + bubbles[j].r - d
                guard over > 0 else { continue }
                let px = dx / d * over * 8 * dt, py = dy / d * over * 8 * dt
                bubbles[i].vx -= px; bubbles[i].vy -= py; bubbles[j].vx += px; bubbles[j].vy += py
            }
            let b = bubbles[i]
            if b.x < b.r { bubbles[i].vx += (b.r - b.x) * 10 * dt } else if b.x > W - b.r { bubbles[i].vx -= (b.x - W + b.r) * 10 * dt }
            if b.y < H * 0.1 + b.r { bubbles[i].vy += (H * 0.1 + b.r - b.y) * 10 * dt } else if b.y > gy - b.r { bubbles[i].vy -= (b.y - gy + b.r) * 10 * dt }
            bubbles[i].x += bubbles[i].vx * dt; bubbles[i].y += bubbles[i].vy * dt
        }
        if let i = bubbles.indices.first(where: { bubbles[$0].age > 18 }) ?? (bubbles.count > 12 ? 0 : nil) { pop(i, loud: false) }
        for i in pals.indices {
            if pals[i].landed >= 0 { pals[i].landed += dt; if doneT > 1.4 { pals[i].x += 260 * dt }; continue }
            pals[i].y += 75 * dt
            pals[i].x = clamp(pals[i].x + sin(T * 2 + pals[i].seed) * 25 * dt, 30, W - 30)
            if pals[i].y >= gy {   // 사뿐
                pals[i].y = gy; pals[i].landed = 0
                let n = pals.filter { $0.landed >= 0 }.count
                Cheer.good(n); S.drop(PENTA[4], 0.4)
                if n >= 5, doneT < 0 { doneT = 0; Cheer.win(&sparks, W / 2, gy - u * 0.2) }
            }
        }
        if doneT >= 0 {
            doneT += dt
            if doneT > 3 { doneT = -1; pals.removeAll { $0.landed >= 0 } }
        }
    }

    private func pop(_ i: Int, loud: Bool) {
        let b = bubbles.remove(at: i)
        S.pop()
        if loud { S.glass(PENTA[clamp(Int((1 - b.r / rmax) * 9.99), 0, 9)] * 2, 0.5); Haptic.buzz(4 + b.r / rmax * 8) }   // 클수록 낮은 소리
        sparks.burst(b.x, b.y, n: 10, kind: 3, speed: 70 + b.r * 2, colors: [.white, Self.hues[b.hue]])
        if let k = b.friend { pals.append(Pal(kind: k, x: b.x, y: b.y + b.r * 0.5, seed: b.seed)) }
    }

    // MARK: 그리기
    private func bubble(_ ctx: GraphicsContext, _ x: Double, _ y: Double, _ r: Double, _ hue: Int, _ wob: Double, friend: K? = nil) {
        let rx = r * (1 + wob), ry = r * (1 - wob), c = Self.hues[hue], round = ellipsePath(x, y, rx, ry)
        ctx.fill(round, with: .color(.white.opacity(0.18))); ctx.fill(round, with: .color(c.opacity(0.1)))
        if let k = friend { ctx.thing(k, x, y + r * 0.5, k: r * 0.42, t: clock.T, shadow: false) }
        ctx.stroke(round, with: .color(c.opacity(0.75)), lineWidth: 2.5)
        ctx.stroke(ellipsePath(x, y, max(1, rx - 2.5), max(1, ry - 2.5)), with: .color(.white.opacity(0.8)), lineWidth: 1.5)
        ctx.fill(ellipsePath(x - r * 0.4, y - r * 0.45, r * 0.2, r * 0.1, -0.6), with: .color(.white.opacity(0.85)))
    }
    private func wand(_ ctx: GraphicsContext, _ x: Double, _ y: Double, _ hx: Double, _ hy: Double) {
        let r = u * 0.045
        var h = Path()
        h.move(to: CGPoint(x: x, y: y + r)); h.addLine(to: CGPoint(x: hx, y: hy))
        ctx.stroke(h, with: .color(.coral), style: StrokeStyle(lineWidth: 7, lineCap: .round))
        ctx.fill(ellipsePath(x, y, r, r * 0.9), with: .color(.white.opacity(0.25 + 0.1 * sin(clock.T * 3))))
        ctx.stroke(ellipsePath(x, y, r, r * 0.9), with: .color(.coral), lineWidth: 6)
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        let T = clock.T
        Backdrops.outdoor(ctx, W, H, hz: 0.84)
        for (i, x) in [0.12, 0.3, 0.72, 0.9].enumerated() { ctx.thing(.flower, W * x, gy + 6 + Double(i % 2) * 10, k: u * 0.035, t: T + Double(i)) }
        if grows.isEmpty { wand(ctx, W / 2 + sin(T) * 4, gy - u * 0.2, W / 2, gy + 8) }   // 쉬는 요술 막대
        for p in pals {
            let k = u * 0.045
            var y = p.y
            if p.landed >= 0 { y -= doneT >= 0 ? abs(sin(doneT * 8 + p.seed)) * 14 : abs(sin(p.landed * 8)) * exp(-p.landed * 3) * 20 }
            else {   // 낙하산
                let d = ctx.pen(p.x, y - k * 2.3, k: k), sw = sin(T * 2 + p.seed) * 0.15
                for s in [-1.0, 0.0, 1.0] { d.l([(s * 1.0 + sw, 0), (s * 0.25, 1.4)], .white, 0.05) }
                d.dome(sw, 0, 1.15, 0.85, [Color.coral, .mustard, .sky][Int(p.seed) % 3]); d.dome(sw, 0, 0.4, 0.85, .white.opacity(0.6))
            }
            ctx.thing(p.kind, p.x, y, k: k, t: T + p.seed, flip: doneT > 1.4 && p.landed >= 0, shadow: p.landed >= 0)
        }
        for b in bubbles { bubble(ctx, b.x, b.y, b.r, b.hue, 0.03 * sin(T * 3 + b.seed), friend: b.friend) }
        for g in grows.values where !g.burst {
            let r = radius(g.t), y = centerY(g)
            wand(ctx, g.x, y + r + u * 0.03, g.x + u * 0.07, y + r + u * 0.17)
            bubble(ctx, g.x, y, r, g.hue, 0.02 + 0.04 * sin(T * 14) * g.t / 2.6)
        }
        sparks.draw(ctx)
    }

    // MARK: 손
    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        let x = Double(p.x), y = Double(p.y)
        switch phase {
        case .began:
            if let i = bubbles.indices.last(where: { hypot(x - bubbles[$0].x, y - bubbles[$0].y) < bubbles[$0].r + 10 }) { pop(i, loud: true); return }
            if let i = pals.indices.first(where: { pals[$0].landed >= 0 && hypot(x - pals[$0].x, y - (pals[$0].y - 20)) < 42 }) {
                pals[i].landed = 0; S.pop(); S.glass(PENTA[6 + i % 4], 0.4); Haptic.buzz(5); sparks.hearts(pals[i].x, pals[i].y - 50, n: 1); return
            }
            grows[id] = Grow(x: x, y: y, hue: Int.random(in: 0..<Self.hues.count))
            S.drop(PENTA[5], 0.25); Haptic.buzz(4)
        case .moved:
            grows[id]?.x = x; grows[id]?.y = y
        case .ended:
            guard let g = grows.removeValue(forKey: id), !g.burst else { return }
            let r = radius(g.t), carried = bubbles.filter { $0.friend != nil }.count + pals.count
            let friend = r > rmax * 0.35 && carried < 6 && Double.random(in: 0...1) < 0.5 ? Self.friends.randomElement() : nil
            bubbles.append(Bubble(x: g.x, y: centerY(g), r: r, hue: g.hue, seed: Double.random(in: 0...9), friend: friend))
            S.drop(PENTA[7], 0.3); Haptic.buzz(5)
        }
    }
}

extension Play {
    static let bubbles = Play(id: "bubbles", name: "비눗방울", hint: "꾹 누르고 있으면 방울이 커지고, 톡 치면 터져요.", make: { BubblesPlay() }) { g, t in
        let d = g.pen(50, 86, k: 20), r = 0.5 + (t * 0.4).truncatingRemainder(dividingBy: 1) * 0.5
        d.l([(0.9, 0), (0.3, -1.0)], .coral, 0.14); g.stroke(ellipsePath(50 + 4, 86 - 26, 7, 7), with: .color(.coral), lineWidth: 3)
        g.stroke(ellipsePath(38, 86 - 46 - r * 6, r * 16, r * 16), with: .color(.sky), lineWidth: 2.5)
        g.fill(ellipsePath(38, 86 - 46 - r * 6, r * 16, r * 16), with: .color(.white.opacity(0.4)))
        g.stroke(ellipsePath(70, 44 + sin(t) * 3, 7, 7), with: .color(.plum), lineWidth: 2)
    }
}
