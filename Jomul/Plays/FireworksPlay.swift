import SwiftUI

/// 불꽃놀이: 아래에서 위로 휙 튕기면 그 빠르기와 방향대로 폭죽이 휘파람을 불며 올라가, 힘이 다한 곳에서 터진다.
/// 살살 튕기면 동그라미, 조금 세게는 버들, 더 세게는 별, 아주 세게는 하트. 하늘을 톡 치면 작은 불꽃이 핀다.
/// 여럿을 잇달아 터뜨리면 마을 집에 불이 켜지고 창문에서 웃는 얼굴이 내다본다.
final class FireworksPlay: ToyModel {
    private struct Rocket { var x: Double, y: Double, vx: Double, vy: Double; var power: Double; var t = 0.0, peep = 0.0; var hue: Int }
    private struct Dot { var x: Double, y: Double, vx: Double, vy: Double; var t = 0.0; var life: Double; var c: Color; var grav: Double; var drag: Double; var r: Double }
    private struct Flick { var last: CGPoint; var at: Double; var vx = 0.0, vy = 0.0 }
    private static let hues: [[Color]] = [[.coral, .mustard], [.sky, .white], [.sage, .mustard], [.plum, Color(hex: 0xe9a6b0)], [.mustard, .white]]
    private var clock = Clock(), sparks = Sparks()
    private var W = 0.0, H = 0.0
    private var u: Double { min(W, H) }
    private var rockets: [Rocket] = [], dots: [Dot] = []
    private var flicks: [Int: Flick] = [:]
    private var glow = 0.0, flash = 0.0, cheered = false, shots = 0
    private let houses: [(x: Double, need: Double)] = [(0.12, 0.9), (0.31, 0.35), (0.5, 1.2), (0.69, 0.6), (0.88, 1.5)]

    func tick(_ date: Date, _ size: CGSize) {
        W = Double(size.width); H = Double(size.height)
        let dt = clock.step(date); sparks.tick(dt)
        glow = max(0, glow - dt * 0.22); flash = max(0, flash - dt * 2.5)
        if glow < 0.3 { cheered = false }
        if glow > 1.55, !cheered {   // 온 마을이 깼다
            cheered = true; Cheer.win(&sparks, W / 2, H * 0.6)
            for h in houses { sparks.hearts(h.x * W, H * 0.74, n: 1) }
        }
        let g = H * 1.6
        var live: [Rocket] = []
        for var r in rockets {
            r.t += dt; r.peep += dt; r.vy += g * dt
            r.x += r.vx * dt; r.y += r.vy * dt
            if r.x < W * 0.06 || r.x > W * 0.94 { r.vx = -r.vx; r.x = clamp(r.x, W * 0.06, W * 0.94) }
            if r.peep > 0.085 { r.peep = 0; S.glass(880 + r.t * 900, 0.13) }   // 휘이이
            dots.append(Dot(x: r.x, y: r.y, vx: Double.random(in: -20...20), vy: 60, life: 0.45, c: .mustard, grav: 80, drag: 1, r: 2))
            if r.vy >= 0 || r.t > 2.5 { burst(r) } else { live.append(r) }
        }
        rockets = live
        for i in dots.indices {
            dots[i].t += dt; dots[i].vy += dots[i].grav * dt
            let k = exp(-dots[i].drag * dt); dots[i].vx *= k; dots[i].vy *= k
            dots[i].x += dots[i].vx * dt; dots[i].y += dots[i].vy * dt
        }
        dots.removeAll { $0.t > $0.life }
        if dots.count > 700 { dots.removeFirst(dots.count - 700) }
    }

    /// 힘이 다한 곳에서 터진다. 모양은 튕긴 세기에 따라
    private func burst(_ r: Rocket) {
        let cs = Self.hues[r.hue % Self.hues.count], sp = u * (0.5 + r.power * 0.45)
        let shape = r.power < 0.42 ? 0 : r.power < 0.62 ? 1 : r.power < 0.82 ? 2 : 3
        func put(_ dx: Double, _ dy: Double, _ j: Int, life: Double = 1.5, grav: Double = 0.1, drag: Double = 2.2, r rad: Double = 3) {
            dots.append(Dot(x: r.x, y: r.y, vx: dx * sp, vy: dy * sp, life: life * Double.random(in: 0.85...1.1), c: cs[j % cs.count], grav: u * grav, drag: drag, r: rad))
        }
        switch shape {
        case 0:   // 동그라미
            for j in 0..<30 { let a = Double(j) / 30 * TAU; put(cos(a), sin(a), j) }
            for j in 0..<12 { let a = Double(j) / 12 * TAU; put(cos(a) * 0.45, sin(a) * 0.45, j + 1) }
        case 1:   // 버들: 길게 늘어진다
            for _ in 0..<44 { let a = Double.random(in: 0...TAU), q = Double.random(in: 0.25...0.9); put(cos(a) * q, sin(a) * q - 0.25, 0, life: 2.4, grav: 0.55, drag: 1.5, r: 2.6) }
        case 2:   // 별
            for j in 0..<50 {
                let f = Double(j) / 50 * 10, i = Int(f), w = f - Double(i)
                let a0 = Double(i) * .pi / 5 - .pi / 2, a1 = a0 + .pi / 5, r0 = i % 2 == 0 ? 1.0 : 0.45, r1 = i % 2 == 0 ? 0.45 : 1.0
                put((cos(a0) * r0) * (1 - w) + (cos(a1) * r1) * w, (sin(a0) * r0) * (1 - w) + (sin(a1) * r1) * w, j / 5, life: 1.8)
            }
        default:  // 하트
            for j in 0..<48 {
                let a = Double(j) / 48 * TAU
                put(pow(sin(a), 3) * 0.95, -(13 * cos(a) - 5 * cos(2 * a) - 2 * cos(3 * a) - cos(4 * a)) / 17, j / 6, life: 2.0, r: 3.4)
            }
            sparks.hearts(r.x, r.y, n: 3)
        }
        S.drum(70 + Double(3 - shape) * 14, 0.9); S.cymbal(0.25 + r.power * 0.3); S.crunch(0.3)
        for j in 0..<3 { DispatchQueue.main.asyncAfter(deadline: .now() + 0.25 + Double(j) * 0.12) { S.tick(j * 3) } }
        Haptic.buzz(6 + r.power * 6)
        glow = min(1.9, glow + 0.3 + r.power * 0.25); flash = 0.6 + r.power * 0.4
    }

    private func launch(_ p: CGPoint, vx: Double, vy: Double, power: Double) {
        let h = max(H * 0.12, (p.y - H * 0.14) * (0.42 + 0.58 * power)), v0 = sqrt(2 * H * 1.6 * h)
        let lean = vy < 0 ? clamp(vx / -vy, -0.6, 0.6) : 0
        rockets.append(Rocket(x: p.x, y: p.y, vx: lean * v0 * 0.55, vy: -v0, power: power, hue: shots)); shots += 1
        S.pop(); S.boing(PENTA[5], 0.3); Haptic.buzz(5)
        for j in 0..<5 { sparks.add(0, p.x, p.y, vx: Double(j - 2) * 60, vy: 40, life: 0.5, c: .mustard, size: 0.6) }
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        let now = Date().timeIntervalSinceReferenceDate
        switch phase {
        case .began:
            flicks[id] = Flick(last: p, at: now)
            S.tick(clamp(Int(p.x / max(1, W) * 6), 0, 6)); Haptic.buzz(3)
            for j in 0..<6 { let a = Double(j) / 6 * TAU; dots.append(Dot(x: p.x, y: p.y, vx: cos(a) * 70, vy: sin(a) * 70, life: 0.35, c: .mustard, grav: 0, drag: 2, r: 2)) }
        case .moved:
            guard var f = flicks[id] else { return }
            let dt = max(0.004, now - f.at)
            f.vx = f.vx * 0.4 + (p.x - f.last.x) / dt * 0.6; f.vy = f.vy * 0.4 + (p.y - f.last.y) / dt * 0.6
            f.last = p; f.at = now; flicks[id] = f
            if Int(now * 30) % 2 == 0 { dots.append(Dot(x: p.x, y: p.y, vx: 0, vy: 30, life: 0.4, c: .mustard, grav: 60, drag: 1, r: 2)) }
        case .ended:
            guard let f = flicks.removeValue(forKey: id) else { return }
            let fresh = now - f.at < 0.12, up = fresh ? -f.vy : 0
            if up > u * 0.5 { launch(p, vx: f.vx, vy: f.vy, power: clamp(up / (u * 4.2), 0.2, 1)) }           // 휙 튕겼다
            else if p.y > H * 0.66 { launch(p, vx: Double.random(in: -0.2...0.2), vy: -1, power: Double.random(in: 0.2...0.4)) }   // 땅에서 톡: 작은 폭죽
            else {   // 하늘에서 톡: 손끝 불꽃
                let cs = Self.hues[shots % Self.hues.count]; shots += 1
                for j in 0..<16 { let a = Double(j) / 16 * TAU, q = u * Double.random(in: 0.12...0.3); dots.append(Dot(x: p.x, y: p.y, vx: cos(a) * q, vy: sin(a) * q, life: 0.7, c: cs[j % 2], grav: u * 0.2, drag: 2.5, r: 2.4)) }
                S.glass(PENTA[Int.random(in: 4...9)] * 2, 0.4); S.crunch(0.2); glow = min(1.9, glow + 0.07); flash = max(flash, 0.2)
            }
        }
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        Backdrops.outdoor(ctx, W, H, sky: (0x151a3c, 0x3b3f7c), ground: (0x2f5f58, 0x234a48), hz: 0.76, night: true, t: clock.T)
        ctx.thing(.moon, W * 0.84, H * 0.26, k: u * 0.06, t: clock.T, on: true, shadow: false)
        if flash > 0 { ctx.fill(Path(CGRect(x: -BLEED, y: -BLEED, width: W + BLEED * 2, height: H * 0.76 + BLEED)), with: .color(.white.opacity(flash * 0.07))) }
        // 마을: 불꽃이 쌓이면 집마다 불이 켜지고 얼굴이 내다본다
        let k = min(u * 0.075, W * 0.085)
        for (i, h) in houses.enumerated() {
            let lit = glow > h.need, x = h.x * W, y = H * (0.83 + Double(i % 2) * 0.03)
            ctx.thing(.house, x, y, k: k, t: clock.T, on: lit)
            let d = ctx.pen(x, y, k: k)
            d.e(0.45 + sin(clock.T * 0.8 + Double(i)) * 0.06, -2.0 - (clock.T * 0.25 + Double(i) * 0.3).truncatingRemainder(dividingBy: 1) * 0.5, 0.12, 0.12, .white.opacity(0.25))
            if lit {
                let bob = sin(clock.T * 5 + Double(i)) * 0.02
                d.e(-0.39, -0.52 + bob, 0.15, 0.15, Color(hex: 0xf6d7b0)); d.eyes(-0.39, -0.55 + bob, 0.06, 0.028); d.smile(-0.39, -0.49 + bob, 0.06)
                ctx.fill(ellipsePath(x - 0.39 * k, y - 0.58 * k, k * 0.6, k * 0.6), with: .color(Color.mustard.opacity(0.14)))
            }
        }
        // 땅에서 기다리는 폭죽(여기서 위로 튕기라는 눈짓)
        for i in 0..<3 {
            let x = W * (0.25 + Double(i) * 0.25), wob = sin(clock.T * 2.2 + Double(i) * 2)
            ctx.thing(.rocket, x, H * 0.975 - abs(wob) * u * 0.012, k: u * 0.035, t: clock.T)
        }
        // 올라가는 폭죽과 불티
        for r in rockets {
            var g = ctx; g.translateBy(x: r.x, y: r.y); g.rotate(by: .radians(atan2(r.vy, r.vx) + .pi / 2))
            g.fill(ellipsePath(0, 0, 9, 9), with: .color(Color.mustard.opacity(0.3)))
            g.fill(Path(roundedRect: CGRect(x: -3.5, y: -9, width: 7, height: 18), cornerRadius: 3.5), with: .color(.cream))
            g.fill(ellipsePath(0, -9, 3.5, 4), with: .color(.coral))
        }
        for d in dots {
            let o = clamp(1 - d.t / d.life, 0, 1), tw = 0.75 + 0.25 * sin(d.t * 30 + d.x)
            ctx.fill(ellipsePath(d.x, d.y, d.r * 2.6, d.r * 2.6), with: .color(d.c.opacity(o * 0.18)))
            ctx.fill(ellipsePath(d.x, d.y, d.r, d.r), with: .color(d.c.opacity(min(1, o * 1.6) * tw)))
        }
        sparks.draw(ctx)
    }
}

extension Play {
    static let fireworks = Play(id: "fireworks", name: "불꽃놀이", hint: "아래에서 위로 휙 튕겨 폭죽을 쏘아요.", make: { FireworksPlay() }) { g, t in
        let q = (t * 0.6).truncatingRemainder(dividingBy: 1), d = g.pen(50, 40, k: 10)
        for j in 0..<10 {
            let a = Double(j) / 10 * TAU, r = 0.6 + q * 2.2
            d.e(cos(a) * r, sin(a) * r, 0.24, 0.24, ([Color.coral, .mustard, .sky][j % 3]).opacity(1 - q * 0.8))
        }
        d.star(0, 0, 0.6 - q * 0.3, .mustard, t)
        g.thing(.rocket, 50, 86, k: 9, t: t, shadow: false)
    }
}
