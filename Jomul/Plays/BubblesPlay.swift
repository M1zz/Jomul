import SwiftUI

/// 비눗방울: 아무 데나 꾹 누르고 있으면 손가락 위에서 방울이 점점 커지고(출렁출렁, 소리가 점점 높아진다), 떼면 둥실 떠오른다.
/// 너무 오래 누르면 팡 터지며 물방울이 튄다. 떠다니는 방울은 서로 말랑하게 밀고, 톡 치면 터진다(큰 방울은 낮은 소리, 작은 방울은 높은 소리).
/// 마이크에 후 불면(Breath) 토끼의 막대에서 방울이 줄줄이 나온다: 세게 불수록 크고 빠르고 촘촘하다.
/// 가끔 방울 안에 작은 친구가 타고 있어서, 터지면 낙하산을 타고 내려온다. 다섯이 풀밭에 모이면 환호한다.
final class BubblesPlay: ToyModel {
    private struct Bubble { var x: Double, y: Double, r: Double; var vx = 0.0, vy = -50.0; var hue: Int; var seed: Double; var age = 0.0; var friend: K?; var life = 18.0; var puffed = false }
    private struct Grow { var x: Double, y: Double; var t = 0.0; var hue: Int; var burst = false }
    private struct Pal { var kind: K; var x: Double, y: Double; var seed: Double; var landed = -1.0 }

    private static let hues: [Color] = [.sky, .plum, Color(hex: 0xf2a0b0), .sage, .mustard]
    private static let friends: [K] = [.chick, .frog, .duck, .penguin, .snail, .bear]
    private var clock = Clock(), sparks = Sparks(), bunny = QeFriend(.bunny, tint: .sky, scarf: true)
    private var W = 0.0, H = 0.0
    private var u: Double { Qe.unit(W, H) }
    private var blowT = 1.5, puff = 9.0, sunT = 9.0, shake = 9.0
    private var bubbles: [Bubble] = [], grows: [Int: Grow] = [:], pals: [Pal] = []
    private var doneT = -1.0
    private var wind = 0.0, streamT = 0.0, streamSound = 9.0             // 입김: 다듬은 세기, 다음 방울까지, 마지막 소리 뒤로

    init() { Breath.shared.begin() }
    deinit { Breath.shared.end() }

    private var wide: Bool { W > H * 1.1 }
    private var gy: Double { H * (wide ? 0.84 : 0.85) }
    private var fk: Double { min(clamp(u * 0.135, 46, 72), H * 0.12) }      // 토끼 크기
    private var bunnyAt: (x: Double, y: Double) { (wide ? W * 0.14 : W * 0.2, gy + fk * 0.2) }
    private var ring: CGPoint { let h = bunny.hand(1, raise: 2.0 + sin(clock.T * 1.3) * 0.06, at: bunnyAt.x, bunnyAt.y, k: fk); return CGPoint(x: h.x + fk * 0.5, y: h.y - fk * 1.0) }
    private var rmax: Double { u * 0.2 }
    private func radius(_ t: Double) -> Double { 14 + (rmax - 14) * min(1, t / 2.6) }
    private func centerY(_ g: Grow) -> Double { max(H * 0.09 + radius(g.t), g.y - radius(g.t) - 16) }   // 손가락에 가리지 않게 위에서 자란다

    func tick(_ date: Date, _ size: CGSize) {
        let first = W == 0
        W = size.width; H = size.height
        if first, Qe.demo > 0 {   // (확인용) 1: 방울이 떠다니고 하나는 자라는 중, 2: 친구 다섯이 내려앉은 뒤
            for i in 0..<5 { bubbles.append(Bubble(x: W * (0.3 + 0.14 * Double(i)), y: H * (0.25 + 0.1 * Double(i % 3)), r: rmax * (0.45 + 0.13 * Double(i % 3)), hue: i, seed: Double(i) * 1.3, friend: i % 2 == 0 ? Self.friends[i] : nil)) }
            if Qe.demo == 1 { grows[-9] = Grow(x: W * 0.62, y: H * 0.72, t: 1.4, hue: 1); pals.append(Pal(kind: .chick, x: W * 0.8, y: H * 0.5, seed: 1)) }
            else { for i in 0..<5 { pals.append(Pal(kind: Self.friends[i], x: W * (0.4 + 0.12 * Double(i)), y: gy, seed: Double(i), landed: 0.5)) }; doneT = 0.4; bunny.cheer() }
        }
        if first, Qe.demo == 0 {   // 들어서면 방울 몇 개가 벌써 떠 있다
            for i in 0..<3 { bubbles.append(Bubble(x: W * (0.42 + 0.2 * Double(i)), y: H * (0.5 - 0.13 * Double(i)), r: rmax * (0.38 + 0.12 * Double(i)), hue: i * 2, seed: Double(i) * 2.1, age: 1, friend: i == 2 ? Self.friends.randomElement() : nil)) }
        }
        let dt = clock.step(date), T = clock.T
        sparks.tick(dt); bunny.tick(dt); puff += dt; sunT += dt; shake += dt
        if Qe.demo == 1 { grows[-9]?.t = 1.4 }
        if let g = grows.values.first { bunny.watch(g.x, centerY(g), from: bunnyAt.x, bunnyAt.y, k: fk) }
        else if let b = bubbles.last { bunny.watch(b.x, b.y, from: bunnyAt.x, bunnyAt.y, k: fk) }
        blowT -= dt
        if blowT <= 0, bubbles.count < 9, doneT < 0 {   // 토끼가 후 하고 작은 방울을 분다
            blowT = Double.random(in: 2.6...4.2); puff = 0
            let r = ring
            bubbles.append(Bubble(x: r.x, y: r.y, r: Double.random(in: 16...26), vx: Double.random(in: 20...60), vy: -70, hue: Int.random(in: 0..<Self.hues.count), seed: Double.random(in: 0...9)))
            S.drop(PENTA[8], 0.12)
        }
        // 입김: 부는 동안 막대에서 방울이 줄줄이 나온다(셀수록 크고 빠르고 촘촘하게). 진동은 마이크를 건드리므로 울리지 않는다.
        wind += (Breath.shared.level - wind) * min(1, dt * 10); streamSound += dt
        if wind > 0.05, doneT < 0 {
            puff = 0.25; streamT -= dt
            if streamT <= 0, bubbles.filter({ $0.puffed }).count < 34 {
                streamT = 0.3 - 0.21 * wind
                let at = ring, r = max(9, rmax * (0.1 + 0.3 * wind) * Double.random(in: 0.7...1.15)), carried = bubbles.filter { $0.friend != nil }.count + pals.count
                let friend = r > rmax * 0.3 && carried < 6 && Double.random(in: 0...1) < 0.15 ? Self.friends.randomElement() : nil
                bubbles.append(Bubble(x: at.x + r * 0.6, y: at.y + Double.random(in: -6...6), r: r, vx: (110 + 380 * wind) * Double.random(in: 0.7...1.2), vy: Double.random(in: -100...(-20)),
                                      hue: Int.random(in: 0..<Self.hues.count), seed: Double.random(in: 0...9), friend: friend, life: Double.random(in: 4...7.5), puffed: true))
                if streamSound > 0.15 { streamSound = 0; S.drop(PENTA[Int.random(in: 6...9)], 0.1 + 0.08 * wind) }
            }
        } else { streamT = 0 }
        for (id, g) in grows where !g.burst {
            var n = g
            n.t += dt
            if Int(g.t / 0.14) != Int(n.t / 0.14) { S.glass(300 * pow(2, n.t / 1.3), 0.1) }   // 커질수록 높아지는 소리
            if n.t > 2.6 {   // 너무 커서 팡
                n.burst = true
                S.pop(); S.splash(0.3); Haptic.buzz(11); bunny.gasp()
                sparks.burst(g.x, centerY(g), n: 16, kind: 3, speed: 260, colors: [.white, Self.hues[g.hue]])
            }
            grows[id] = n
        }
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
        let crowded = bubbles.filter({ !$0.puffed }).count > 12                                  // 입김으로 분 방울은 따로 센다(제 수명대로 터진다)
        if let i = bubbles.indices.first(where: { bubbles[$0].age > bubbles[$0].life }) ?? (crowded ? bubbles.firstIndex(where: { !$0.puffed }) : nil) { pop(i, loud: false) }
        for i in pals.indices {
            if pals[i].landed >= 0 { pals[i].landed += dt; if doneT > 1.4 { pals[i].x += 260 * dt }; continue }
            pals[i].y += 75 * dt
            pals[i].x = clamp(pals[i].x + sin(T * 2 + pals[i].seed) * 25 * dt, 30, W - 30)
            if pals[i].y >= gy {   // 사뿐
                pals[i].y = gy; pals[i].landed = 0
                let n = pals.filter { $0.landed >= 0 }.count
                Cheer.good(n); S.drop(PENTA[4], 0.4); bunny.cheer()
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
        if b.puffed, !loud { S.glass(PENTA[9] * 2, 0.1) } else { S.pop() }                      // 입김 방울이 저절로 터질 때는 작게 톡
        if loud { S.glass(PENTA[clamp(Int((1 - b.r / rmax) * 9.99), 0, 9)] * 2, 0.5); Haptic.buzz(4 + b.r / rmax * 8) }   // 클수록 낮은 소리
        sparks.burst(b.x, b.y, n: b.puffed ? 6 : 10, kind: 3, speed: 70 + b.r * 2, colors: [.white, Self.hues[b.hue]])
        if let k = b.friend { pals.append(Pal(kind: k, x: b.x, y: b.y + b.r * 0.5, seed: b.seed)) }
    }

    // MARK: 그리기
    /// 비눗방울: 도톰한 테, 무지갯빛 두 줄, 윤기
    private func bubble(_ ctx: GraphicsContext, _ x: Double, _ y: Double, _ r: Double, _ hue: Int, _ wob: Double, friend: K? = nil) {
        let rx = r * (1 + wob), ry = r * (1 - wob), c = Self.hues[hue], round = ellipsePath(x, y, rx, ry), w = clamp(r * 0.07, 2.5, 5)
        ctx.fill(round, with: .radialGradient(Gradient(colors: [.white.opacity(0.06), .white.opacity(0.14), c.opacity(0.3)]), center: CGPoint(x: x, y: y), startRadius: r * 0.3, endRadius: r))
        if let k = friend { ctx.thing(k, x, y + r * 0.5 + sin(clock.T * 2 + x) * 2, k: r * 0.42, t: clock.T, shadow: false) }
        ctx.stroke(round, with: .color(c.opacity(0.8)), lineWidth: w)
        var a1 = Path(), a2 = Path()
        a1.addArc(center: CGPoint(x: x, y: y), radius: max(1, r - w * 1.4), startAngle: .radians(3.3), endAngle: .radians(4.6), clockwise: false)
        a2.addArc(center: CGPoint(x: x, y: y), radius: max(1, r - w * 1.4), startAngle: .radians(0.2), endAngle: .radians(1.4), clockwise: false)
        ctx.stroke(a1, with: .color(.white.opacity(0.85)), style: StrokeStyle(lineWidth: w * 0.9, lineCap: .round))
        ctx.stroke(a2, with: .color(Self.hues[(hue + 2) % Self.hues.count].opacity(0.55)), style: StrokeStyle(lineWidth: w * 0.9, lineCap: .round))
        ctx.fill(ellipsePath(x - r * 0.38, y - r * 0.42, r * 0.2, r * 0.11, -0.6), with: .color(.white.opacity(0.9)))
        ctx.fill(ellipsePath(x - r * 0.56, y - r * 0.16, r * 0.06, r * 0.06), with: .color(.white.opacity(0.8)))
    }
    /// 방울 막대: 고리와 손잡이
    private func wand(_ ctx: GraphicsContext, _ x: Double, _ y: Double, _ hx: Double, _ hy: Double, film: Bool = true) {
        let r = clamp(u * 0.05, 19, 30)
        var h = Path()
        h.move(to: CGPoint(x: x + (hx - x) * 0.22, y: y + (hy - y) * 0.22)); h.addLine(to: CGPoint(x: hx, y: hy))
        ctx.stroke(h, with: .color(Color(hex: 0xc94a36)), style: StrokeStyle(lineWidth: 9, lineCap: .round))
        ctx.stroke(h, with: .color(.coral), style: StrokeStyle(lineWidth: 6, lineCap: .round))
        if film { ctx.fill(ellipsePath(x, y, r, r * 0.92), with: .color(.white.opacity(0.3 + 0.12 * sin(clock.T * 3)))); Qe.shine(ctx, x - r * 0.3, y - r * 0.3, r * 0.22, r * 0.1, o: 0.7) }
        ctx.stroke(ellipsePath(x, y + 1.5, r, r * 0.92), with: .color(Color(hex: 0xc94a36)), lineWidth: 7)
        ctx.stroke(ellipsePath(x, y, r, r * 0.92), with: .color(.coral), lineWidth: 6)
    }

    /// 뒷마당: 해와 구름, 먼 언덕과 집, 나무와 울타리, 꽃밭
    private func drawGarden(_ ctx: GraphicsContext) {
        let T = clock.T, q = clamp(u * 0.11, 40, 64), pad = Qe.pad(W, H)
        Qe.sky(ctx, W, H, 0xb9e2f5, 0xf0f9fc, to: gy)
        Qe.sun(ctx, W * 0.82, H * (wide ? 0.2 : 0.15), q * 0.6 * (1 + Qe.squash(sunT, amp: 0.1)), t: T)
        let far = gy - q * 2.1, midY = gy - q * 0.85
        // 하늘을 채우는 먼 것들: 지평선 구름 둑, 깊이가 다른 구름, 열기구, 새 떼, 아득한 산
        Fx.clouds(ctx, W, top: H * (wide ? 0.14 : 0.13), bottom: far - q * (wide ? 1.2 : 2.6), k: q * 0.62, t: T, n: wide ? 5 : 7, seed: 3)
        Fx.balloon(ctx, W * (wide ? 0.3 : 0.2), H * (wide ? 0.26 : 0.3), q * (pad ? 0.5 : 0.4), t: T)
        Fx.flock(ctx, W, y: H * (wide ? 0.4 : 0.44), s: q * 0.16, t: T, n: 3)
        Fx.bank(ctx, W, y: far - q * (wide ? 0.9 : 1.5), k: q * 1.1, t: T, o: 0.6)
        Qe.hill(ctx, W, H, y: far - q * (wide ? 0.5 : 1.0), amp: q * 0.8, len: W * 0.22, phase: 2.9, Color(hex: 0xd6f0e0))
        Qe.hill(ctx, W, H, y: far, amp: q * 0.6, len: W * 0.3, phase: 0.6, Color(hex: 0xc5ecc9))
        ctx.thing(.house, W * (wide ? 0.6 : 0.66), Qe.hillY(W * (wide ? 0.6 : 0.66), y: far, amp: q * 0.6, len: W * 0.3, phase: 0.6) + q * 0.12, k: q * 0.5, t: T, shadow: false)
        Qe.pine(ctx, W * 0.42, Qe.hillY(W * 0.42, y: far, amp: q * 0.6, len: W * 0.3, phase: 0.6) + 6, q * 0.42, t: T, c: 0x7fcfa0, shadow: false)
        Qe.hill(ctx, W, H, y: midY, amp: q * 0.3, len: W * 0.45, phase: 2.2, Color(hex: 0xa9e0b3))
        Qe.tree(ctx, W * (wide ? 0.9 : 0.88), midY + q * 0.5, q * (wide ? 1.0 : 1.15) * (1 + Qe.squash(shake, amp: 0.05)), t: T + (shake < 0.8 ? sin(shake * 20) * 2 : 0))
        if pad || wide { Qe.tree(ctx, W * 0.04, midY + q * 0.4, q * 0.85, t: T + 2, leaf: 0x7fcf8f, dark: 0x5fbf7a); Qe.bush(ctx, W * 0.7, midY + q * 0.42, q * 0.5) }
        Qe.fence(ctx, W * (wide ? 0.3 : 0.36), W * (wide ? 0.76 : 0.72), midY + q * 0.32, q * 0.62)
        Qe.hill(ctx, W, H, y: gy - q * 0.12, amp: q * 0.1, len: W * 0.6, phase: 4, Color(hex: 0x8fd6a0), Color(hex: 0x7ccb92))
        let cols: [Color] = [.coral, .mustard, Color(hex: 0xf2a0b0), .white, .plum]
        for i in 0..<(pad ? 14 : 8) {
            let f = Double(i), x = W * ((f * 0.618 + 0.05).truncatingRemainder(dividingBy: 1)), y = gy + q * (0.35 + 0.7 * (f * 0.37).truncatingRemainder(dividingBy: 1))
            if i % 3 == 2 { Qe.tuft(ctx, x, y, q * 0.26, c: Color(hex: 0x6fbf86), t: T) } else { Qe.flower(ctx, x, y, q * 0.2, c: cols[i % cols.count], t: T) }
        }
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        let T = clock.T
        drawGarden(ctx)
        // 토끼와 방울 막대: 후 불 때 몸을 살짝 젖힌다
        let b = bunnyAt, lean = puff < 0.5 ? -sin(puff / 0.5 * .pi) * 0.08 : 0, raise = 2.0 + sin(T * 1.3) * 0.06, cheer = bunny.joy < 1.1 || doneT >= 0
        bunny.draw(ctx, b.x, b.y, k: fk, armL: cheer ? 2.6 : 0.42, armR: raise, lean: lean)
        let hand = bunny.hand(1, raise: raise, at: b.x, b.y, k: fk), r = ring
        wand(ctx, r.x, r.y, hand.x, hand.y)
        for p in pals {
            let k = clamp(u * 0.05, 19, 30)
            var y = p.y
            if p.landed >= 0 { y -= doneT >= 0 ? abs(sin(doneT * 8 + p.seed)) * 14 : abs(sin(p.landed * 8)) * exp(-p.landed * 3) * 20 }
            else {   // 낙하산
                let d = ctx.pen(p.x, y - k * 2.3, k: k), sw = sin(T * 2 + p.seed) * 0.15, col = [Color.coral, .mustard, .sky][Int(p.seed) % 3]
                for s in [-1.0, 0.0, 1.0] { d.l([(s * 1.0 + sw, 0), (s * 0.25, 1.4)], .white, 0.07) }
                d.dome(sw, 0, 1.15, 0.9, col); d.dome(sw - 0.76, 0, 0.38, 0.72, .white.opacity(0.45)); d.dome(sw + 0.76, 0, 0.38, 0.72, .black.opacity(0.08)); d.dome(sw, 0, 0.4, 0.9, .white.opacity(0.6))
            }
            ctx.thing(p.kind, p.x, y, k: k, t: T + p.seed, flip: doneT > 1.4 && p.landed >= 0, sy: p.landed >= 0 ? 1 + Qe.squash(p.landed, amp: 0.2) : 1, shadow: p.landed >= 0)
        }
        for b in bubbles { let born = min(1, b.age * 5); bubble(ctx, b.x, b.y, b.r * (0.4 + 0.6 * born), b.hue, 0.03 * sin(T * 3 + b.seed) + (b.age < 0.5 ? sin(b.age * 26) * 0.08 * (1 - b.age * 2) : 0), friend: b.friend) }
        for g in grows.values where !g.burst {
            let r = radius(g.t), y = centerY(g)
            wand(ctx, g.x, y + r + u * 0.03, g.x + u * 0.07, y + r + u * 0.17, film: false)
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
            let q = clamp(u * 0.11, 40, 64)
            if hypot(x - bunnyAt.x, y - (bunnyAt.y - fk * 1.5)) < fk * 1.3 {                 // 토끼: 간질간질, 그리고 방울 하나
                bunny.cheer(); blowT = 0.15; S.boing(PENTA[6], 0.4); Haptic.buzz(5); sparks.hearts(x, y - 24, n: 1); return
            }
            if hypot(x - W * 0.82, y - H * (wide ? 0.2 : 0.15)) < q * 0.9 { sunT = 0; S.bell(PENTA[8], 0.25); Haptic.buzz(4); sparks.burst(x, y, n: 8, kind: 0, speed: 130, colors: [.mustard, .white]); return }
            if hypot(x - W * (wide ? 0.9 : 0.88), y - (gy - q * 2.4)) < q * 1.1 {            // 나무: 바스락, 나뭇잎이 떨어진다
                shake = 0; S.pluck(PENTA[3], 0.35); Haptic.buzz(4)
                for _ in 0..<5 { sparks.add(4, x + Double.random(in: -30...30), y, vx: Double.random(in: -40...40), vy: -30, life: 1.2, c: .sage) }
                return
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
    static let bubbles = Play(id: "bubbles", name: "비눗방울", hint: "꾹 누르고 있으면 방울이 커지고, 톡 치면 터져요.", make: { QeHost.make { BubblesPlay() } }) { g, t in
        func ball(_ x: Double, _ y: Double, _ r: Double, _ c: Color) {
            g.fill(ellipsePath(x, y, r, r), with: .color(.white.opacity(0.4))); g.stroke(ellipsePath(x, y, r, r), with: .color(c), lineWidth: 2.6)
            g.fill(ellipsePath(x - r * 0.38, y - r * 0.4, r * 0.24, r * 0.13, -0.6), with: .color(.white))
        }
        let d = g.pen(30, 86, k: 13), grow = (t * 0.35).truncatingRemainder(dividingBy: 1)
        for s in [-1.0, 1.0] { d.e(s * 0.3, -2.85, 0.17, 0.5, Color(hex: 0xf6efe6), s * 0.16); d.e(s * 0.3, -2.82, 0.08, 0.34, Color(hex: 0xf2b8c0), s * 0.16) }   // 토끼
        d.e(0, -0.9, 0.72, 0.8, Color(hex: 0xf6efe6)); d.e(0, -1.95, 0.68, 0.6, Color(hex: 0xf6efe6)); d.eyes(0, -2.05, 0.25, 0.09); d.e(0, -1.86, 0.08, 0.06, Color(hex: 0xe9867a)); d.blush(0, -1.85, 0.44)
        d.l([(0.6, -1.2), (1.3, -1.9)], Color(hex: 0xf6efe6), 0.3); d.l([(1.3, -1.9), (1.75, -2.6)], .coral, 0.14)                                              // 팔과 막대
        g.stroke(ellipsePath(30 + 1.95 * 13, 86 - 3.0 * 13, 6, 6), with: .color(.coral), lineWidth: 2.6)
        ball(30 + 1.95 * 13 + 4 + grow * 4, 86 - 3.0 * 13 - 8 - grow * 10, 5 + grow * 11, .sky)
        ball(78 + sin(t) * 2, 30 + cos(t * 1.3) * 3, 8, .plum); ball(84 + cos(t) * 2, 62 + sin(t * 1.1) * 3, 5.5, Color(hex: 0xf2a0b0))
    }
}
