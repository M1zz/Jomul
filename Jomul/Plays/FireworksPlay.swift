import SwiftUI

/// 불꽃놀이: 밤 언덕 마을. 아래에서 위로 휙 튕기면 그 빠르기와 방향대로 폭죽이 휘파람을 불며 올라가, 힘이 다한 곳에서 터진다.
/// 살살 튕기면 동그라미, 조금 세게는 버들, 더 세게는 별, 아주 세게는 하트. 하늘을 톡 치면 작은 불꽃이 핀다.
/// 여럿을 잇달아 터뜨리면 마을 집에 불이 켜지고 창문에서 웃는 얼굴이 내다본다. 언덕의 구경꾼들은 터질 때마다 폴짝 뛴다.
final class FireworksPlay: ToyModel {
    private struct Rocket { var x: Double, y: Double, vx: Double, vy: Double; var power: Double; var t = 0.0, peep = 0.0; var hue: Int }
    private struct Dot { var x: Double, y: Double, vx: Double, vy: Double; var px = 0.0, py = 0.0; var tx = -1e9, ty = 0.0; var t = 0.0; var life: Double; var c: Color; var grav: Double; var drag: Double; var r: Double }
    private struct Flick { var last: CGPoint; var at: Double; var vx = 0.0, vy = 0.0 }
    private struct Blast { var x: Double, y: Double; var t = 0.0; var c: Color; var size: Double }
    private static let hues: [[Color]] = [[.coral, .mustard], [.sky, .white], [.sage, .mustard], [.plum, Color(hex: 0xe9a6b0)], [.mustard, .white]]
    private static let crowd: [K] = [.bear, .chick, .penguin, .frog, .sheep, .squirrel]
    private var clock = Clock(), sparks = Sparks()
    private var W = 0.0, H = 0.0
    private var u: Double { min(W, H, 640) }                              // 아이패드에서도 불꽃·집·폭죽은 손 크기 그대로
    private var big: Bool { Qd.big(W, H) }
    private var rockets: [Rocket] = [], dots: [Dot] = [], blasts: [Blast] = []
    private var flicks: [Int: Flick] = [:]
    private var glow = 0.0, flash = 0.0, flashC = Color.white, cheered = false, shots = 0, cheerT = 9.0, idle = 0.0, demoT = 0.0
    private var away = [Double](repeating: 9, count: 8)                  // 땅의 폭죽이 떠난 뒤 지난 시간(다시 돋아난다)
    private static let needs = [0.9, 0.35, 1.2, 0.6, 1.5, 0.75, 1.05]
    private var nHouse: Int { clamp(Int(W / 180), 3, 7) }
    private var hk: Double { min(W / Double(nHouse) * 0.44, 62) }
    private var nPad: Int { big ? 5 : 3 }
    private var pk: Double { clamp(u * 0.075, 26, 42) }
    private func pad(_ i: Int) -> CGPoint { CGPoint(x: W * (0.5 + (Double(i) - Double(nPad - 1) / 2) * (big ? 0.135 : 0.26)), y: H * 0.965) }

    func tick(_ date: Date, _ size: CGSize) {
        W = Double(size.width); H = Double(size.height)
        let dt = clock.step(date); sparks.tick(dt); cheerT += dt; idle += dt
        for i in away.indices { away[i] += dt }
        glow = max(0, glow - dt * 0.22); flash = max(0, flash - dt * 2.5)
        if glow < 0.3 { cheered = false }
        if glow > 1.55, !cheered {   // 온 마을이 깼다
            cheered = true; Cheer.win(&sparks, W / 2, H * 0.6)
            for i in 0..<nHouse { sparks.hearts(houseAt(i).x, houseAt(i).y - hk * 2, n: 1) }
        }
        if Qd.demo > 0 { demoT += dt; if demoT > 0.7 { demoT = 0; launch(CGPoint(x: W * Double.random(in: 0.2...0.8), y: H * 0.9), vx: Double.random(in: -0.3...0.3), vy: -1, power: [0.3, 0.55, 0.75, 0.95][shots % 4]) } }   // (확인용)
        let g = H * 1.6
        var live: [Rocket] = []
        for var r in rockets {
            r.t += dt; r.peep += dt; r.vy += g * dt
            r.x += r.vx * dt; r.y += r.vy * dt
            if r.x < W * 0.06 || r.x > W * 0.94 { r.vx = -r.vx; r.x = clamp(r.x, W * 0.06, W * 0.94) }
            if r.peep > 0.085 { r.peep = 0; S.glass(880 + r.t * 900 + Double.random(in: -20...20), 0.13) }   // 휘이이
            dots.append(Dot(x: r.x + Double.random(in: -3...3), y: r.y + 10, vx: Double.random(in: -24...24), vy: 70, life: 0.5, c: .mustard, grav: 80, drag: 1, r: 2.4))
            if r.vy >= 0 || r.t > 2.5 { burst(r) } else { live.append(r) }
        }
        rockets = live
        for i in dots.indices {
            dots[i].px = dots[i].x; dots[i].py = dots[i].y
            if dots[i].tx < -1e8 { dots[i].tx = dots[i].x; dots[i].ty = dots[i].y }
            dots[i].t += dt; dots[i].vy += dots[i].grav * dt
            let k = exp(-dots[i].drag * dt); dots[i].vx *= k; dots[i].vy *= k
            dots[i].x += dots[i].vx * dt; dots[i].y += dots[i].vy * dt
            let lag = min(1, dt * 5.5); dots[i].tx += (dots[i].x - dots[i].tx) * lag; dots[i].ty += (dots[i].y - dots[i].ty) * lag   // 꼬리 끝이 느긋하게 따라온다
        }
        dots.removeAll { $0.t > $0.life }
        if dots.count > 900 { dots.removeFirst(dots.count - 900) }
        for i in blasts.indices { blasts[i].t += dt }
        blasts.removeAll { $0.t > 1.0 }
    }

    /// 힘이 다한 곳에서 터진다. 모양은 튕긴 세기에 따라
    private func burst(_ r: Rocket) {
        let cs = Self.hues[r.hue % Self.hues.count], sp = u * (0.5 + r.power * 0.45)
        let shape = r.power < 0.42 ? 0 : r.power < 0.62 ? 1 : r.power < 0.82 ? 2 : 3
        func put(_ dx: Double, _ dy: Double, _ j: Int, life: Double = 1.5, grav: Double = 0.1, drag: Double = 2.2, r rad: Double = 3.4) {
            dots.append(Dot(x: r.x, y: r.y, vx: dx * sp, vy: dy * sp, px: r.x, py: r.y, life: life * Double.random(in: 0.85...1.1), c: cs[j % cs.count], grav: u * grav, drag: drag, r: rad))
        }
        switch shape {
        case 0:   // 동그라미
            for j in 0..<36 { let a = Double(j) / 36 * TAU; put(cos(a), sin(a), j, r: 4) }
            for j in 0..<20 { let a = (Double(j) + 0.5) / 20 * TAU; put(cos(a) * 0.66, sin(a) * 0.66, j + 1) }
            for j in 0..<10 { let a = Double(j) / 10 * TAU; put(cos(a) * 0.32, sin(a) * 0.32, 1, life: 1.2, r: 3) }
        case 1:   // 버들: 길게 늘어진다
            for j in 0..<60 { let a = Double.random(in: 0...TAU), q = Double.random(in: 0.2...0.9); put(cos(a) * q, sin(a) * q - 0.25, j % 5 == 0 ? 1 : 0, life: 2.4, grav: 0.55, drag: 1.5, r: 3.4) }
        case 2:   // 별
            for j in 0..<50 {
                let f = Double(j) / 50 * 10, i = Int(f), w = f - Double(i)
                let a0 = Double(i) * .pi / 5 - .pi / 2, a1 = a0 + .pi / 5, r0 = i % 2 == 0 ? 1.0 : 0.45, r1 = i % 2 == 0 ? 0.45 : 1.0
                let sx = (cos(a0) * r0) * (1 - w) + (cos(a1) * r1) * w, sy = (sin(a0) * r0) * (1 - w) + (sin(a1) * r1) * w
                put(sx, sy, j / 5, life: 1.8, r: 4)
                if j % 2 == 0 { put(sx * 0.55, sy * 0.55, j / 5 + 1, life: 1.4, r: 3) }     // 속을 채우는 작은 별
            }
            for j in 0..<8 { let a = Double(j) / 8 * TAU; put(cos(a) * 0.2, sin(a) * 0.2, 1, life: 1.0, r: 3) }
        default:  // 하트
            for j in 0..<48 {
                let a = Double(j) / 48 * TAU
                let hx = pow(sin(a), 3) * 0.95, hy = -(13 * cos(a) - 5 * cos(2 * a) - 2 * cos(3 * a) - cos(4 * a)) / 17
                put(hx, hy, j / 6, life: 2.0, r: 4.2)
                if j % 2 == 0 { put(hx * 0.6, hy * 0.6, j / 6 + 1, life: 1.6, r: 3.2) }; if j % 4 == 0 { put(hx * 0.25, hy * 0.25, 1, life: 1.2, r: 3) }   // 속까지 찬 하트
            }
            sparks.hearts(r.x, r.y, n: 3)
        }
        blasts.append(Blast(x: r.x, y: r.y, c: cs[0], size: sp))
        S.drum(70 + Double(3 - shape) * 14, 0.9); S.cymbal(0.25 + r.power * 0.3); S.crunch(0.3)
        for j in 0..<3 { DispatchQueue.main.asyncAfter(deadline: .now() + 0.25 + Double(j) * 0.12) { S.tick(j * 3) } }
        Haptic.buzz(6 + r.power * 6)
        glow = min(1.9, glow + 0.3 + r.power * 0.25); flash = 0.6 + r.power * 0.4; flashC = cs[0]; cheerT = 0
    }

    private func launch(_ p: CGPoint, vx: Double, vy: Double, power: Double) {
        let h = max(H * 0.12, (p.y - H * 0.14) * (0.42 + 0.58 * power)), v0 = sqrt(2 * H * 1.6 * h)
        let lean = vy < 0 ? clamp(vx / -vy, -0.6, 0.6) : 0
        var from = p
        if p.y > H * 0.7, let i = (0..<nPad).filter({ away[$0] > 1.2 }).min(by: { abs(pad($0).x - p.x) < abs(pad($1).x - p.x) }), abs(pad(i).x - p.x) < max(70, W * 0.12) {
            away[i] = 0; from = CGPoint(x: pad(i).x, y: pad(i).y - pk * 1.4)            // 땅에서 기다리던 폭죽이 떠난다
        }
        rockets.append(Rocket(x: from.x, y: from.y, vx: lean * v0 * 0.55, vy: -v0, power: power, hue: shots)); shots += 1; idle = 0
        S.pop(); S.boing(PENTA[5], 0.3); Haptic.buzz(5)
        for j in 0..<7 { sparks.add(j % 2 == 0 ? 0 : 6, from.x, from.y + 10, vx: Double(j - 3) * 50, vy: 30, life: 0.6, c: .mustard, size: 0.7) }
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        let now = Date().timeIntervalSinceReferenceDate
        switch phase {
        case .began:
            flicks[id] = Flick(last: p, at: now)
            S.tick(clamp(Int(p.x / max(1, W) * 6), 0, 6)); Haptic.buzz(3)
            for j in 0..<6 { let a = Double(j) / 6 * TAU; dots.append(Dot(x: p.x, y: p.y, vx: cos(a) * 70, vy: sin(a) * 70, px: p.x, py: p.y, life: 0.35, c: .mustard, grav: 0, drag: 2, r: 2.4)) }
        case .moved:
            guard var f = flicks[id] else { return }
            let dt = max(0.004, now - f.at)
            f.vx = f.vx * 0.4 + (p.x - f.last.x) / dt * 0.6; f.vy = f.vy * 0.4 + (p.y - f.last.y) / dt * 0.6
            f.last = p; f.at = now; flicks[id] = f
            if Int(now * 30) % 2 == 0 { dots.append(Dot(x: p.x, y: p.y, vx: 0, vy: 30, px: p.x, py: p.y, life: 0.45, c: .mustard, grav: 60, drag: 1, r: 2.6)) }
        case .ended:
            guard let f = flicks.removeValue(forKey: id) else { return }
            let fresh = now - f.at < 0.12, up = fresh ? -f.vy : 0
            if up > u * 0.5 { launch(p, vx: f.vx, vy: f.vy, power: clamp(up / (u * 4.2), 0.2, 1)) }           // 휙 튕겼다
            else if p.y > H * 0.66 { launch(p, vx: Double.random(in: -0.2...0.2), vy: -1, power: Double.random(in: 0.2...0.4)) }   // 땅에서 톡: 작은 폭죽
            else {   // 하늘에서 톡: 손끝 불꽃
                let cs = Self.hues[shots % Self.hues.count]; shots += 1; idle = 0
                for j in 0..<16 { let a = Double(j) / 16 * TAU, q = u * Double.random(in: 0.12...0.3); dots.append(Dot(x: p.x, y: p.y, vx: cos(a) * q, vy: sin(a) * q, px: p.x, py: p.y, life: 0.7, c: cs[j % 2], grav: u * 0.2, drag: 2.5, r: 2.8)) }
                blasts.append(Blast(x: p.x, y: p.y, c: cs[0], size: u * 0.25))
                S.glass(PENTA[Int.random(in: 4...9)] * 2, 0.4); S.crunch(0.2); glow = min(1.9, glow + 0.07); flash = max(flash, 0.2); flashC = cs[0]
            }
        }
    }

    private func houseAt(_ i: Int) -> CGPoint { CGPoint(x: W * (Double(i) + 0.5) / Double(nHouse), y: H * (0.8 + Double(i % 2) * 0.025)) }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        let T = clock.T, u = u
        // 밤하늘, 달, 먼 산과 언덕 겹겹
        Qd.night(ctx, W, H, top: 0x10153a, bottom: 0x4a3f86, hz: 0.72, t: T, stars: big ? 130 : 70)
        Qd.moon(ctx, W * 0.84, H * 0.2, r: clamp(u * 0.075, 30, 48), t: T, sleepy: false)
        if flash > 0 { ctx.fill(Path(CGRect(x: -BLEED, y: -BLEED, width: W + BLEED * 2, height: H + BLEED * 2)), with: .color(flashC.opacity(flash * 0.07))) }
        // 지나가는 밤구름과 별똥별(가만히 있을 때도 하늘이 살아 있다)
        Fx.clouds(ctx, W, top: H * 0.12, bottom: H * 0.5, k: clamp(u * 0.1, 36, 60), t: T, n: big ? 6 : 4, seed: 7, o: 0.16, c: Qd.C(0x9aa0e8))
        let sq = (T / 7).truncatingRemainder(dividingBy: 1), sn = Int(T / 7)
        if sq < 0.16 {
            let f = sq / 0.16, x0 = W * (0.15 + Qg.rnd(sn, 0.618) * 0.5), y0 = H * (0.1 + Qg.rnd(sn, 0.377) * 0.2), len = u * 0.55
            let hx = x0 + len * f, hy = y0 + len * 0.45 * f, tl = u * 0.16 * sin(f * .pi)
            var st = Path(); st.move(to: CGPoint(x: hx - tl, y: hy - tl * 0.45)); st.addLine(to: CGPoint(x: hx, y: hy))
            ctx.stroke(st, with: .linearGradient(Gradient(colors: [.white.opacity(0), .white.opacity(0.9 * sin(f * .pi))]), startPoint: CGPoint(x: hx - tl, y: hy - tl * 0.45), endPoint: CGPoint(x: hx, y: hy)), style: StrokeStyle(lineWidth: 3, lineCap: .round))
            Qd.glow(ctx, hx, hy, 9, .white, 0.7 * sin(f * .pi))
        }
        for j in 0..<(big ? 5 : 3) { Qg.twinkle(ctx, W * Qg.rnd(j + 2, 0.713), H * (0.1 + Qg.rnd(j + 5, 0.291) * 0.4), 5 + 3 * abs(sin(T * 0.9 + Double(j) * 2)), .white.opacity(0.5 + 0.4 * sin(T * 0.9 + Double(j) * 2)), t: T) }
        // 터진 자리: 번지는 빛, 속이 찬 빛 덩이, 퍼져 나가는 고리 두 겹
        for b in blasts {
            let a = b.t / 1.0, e = Qd.ease(min(1, a * 1.6))
            Qd.glow(ctx, b.x, b.y, b.size * (0.5 + a * 0.9), b.c, 0.55 * (1 - a))
            ctx.fill(ellipsePath(b.x, b.y, b.size * 0.75 * e, b.size * 0.75 * e), with: .radialGradient(Gradient(colors: [Color.white.opacity(0.5 * (1 - a) * (1 - a)), b.c.opacity(0.3 * (1 - a)), b.c.opacity(0)]), center: CGPoint(x: b.x, y: b.y), startRadius: 0, endRadius: b.size * 0.75 * e + 1))
            for (q, w) in [(0.95, 5.0), (0.6, 3.5)] { ctx.stroke(ellipsePath(b.x, b.y, b.size * q * e, b.size * q * e), with: .color(b.c.opacity(0.35 * (1 - a) * (1 - a))), lineWidth: w * (1 - a) + 0.5) }
        }
        Qd.hill(ctx, W, H, y: H * 0.66, amp: u * 0.09, phase: 0.4, waves: 2.6, Qd.C(0x2c2f66))
        Qd.hill(ctx, W, H, y: H * 0.71, amp: u * 0.05, phase: 2.6, waves: 1.7, Qd.C(0x263a5e))
        for j in 0..<(big ? 9 : 5) {                                       // 먼 숲
            let x = W * (Double(j) + 0.3) / Double(big ? 9 : 5)
            ctx.thing(.pine, x, Qd.hillY(W, x: x, y: H * 0.71, amp: u * 0.05, phase: 2.6, waves: 1.7) + 6, k: clamp(u * 0.05, 20, 30), t: T, shadow: false)
        }
        ctx.fill(Path(CGRect(x: -BLEED, y: H * 0.62, width: W + BLEED * 2, height: H * 0.2)), with: .color(Qd.C(0x1a2248, 0.35)))   // 먼 것은 밤안개에 잠긴다
        Qd.hill(ctx, W, H, y: H * 0.785, amp: u * 0.03, phase: 1.0, waves: 1.4, Qd.C(0x2c5a58))
        // 마을: 불꽃이 쌓이면 집마다 불이 켜지고 얼굴이 내다본다
        let k = hk
        for i in 0..<nHouse {
            let p = houseAt(i), lit = glow > Self.needs[i % Self.needs.count], x = p.x, y = p.y
            ctx.thing(.house, x, y, k: k, t: T, on: lit)
            let d = ctx.pen(x, y, k: k)
            for j in 0..<2 { let a = (T * 0.25 + Double(i) * 0.3 + Double(j) * 0.5).truncatingRemainder(dividingBy: 1); d.e(0.45 + sin(T * 0.8 + Double(i + j)) * 0.06, -1.9 - a * 0.6, 0.08 + a * 0.08, 0.08 + a * 0.08, .white.opacity(0.3 * (1 - a))) }
            if lit {
                let bob = sin(T * 5 + Double(i)) * 0.02
                Qd.glow(ctx, x - 0.39 * k, y - 0.58 * k, k * 0.9, .mustard, 0.3)
                d.e(-0.39, -0.5 + bob, 0.16, 0.16, Qd.C(0xf6d7b0)); d.eyes(-0.39, -0.54 + bob, 0.065, 0.03); d.smile(-0.39, -0.47 + bob, 0.06)
            }
        }
        Qd.hill(ctx, W, H, y: H * 0.9, amp: u * 0.025, phase: 2.2, waves: 1.2, Qd.C(0x234a4c))
        // 언덕의 구경꾼: 터질 때마다 폴짝
        let ck = clamp(u * 0.085, 30, 46), jh = Qd.hop(min(1, cheerT / 0.5))
        let seats: [Double] = big ? [0.035, 0.095, 0.155, 0.845, 0.905, 0.965] : [0.07, 0.93]
        for (j, sx) in seats.enumerated() {
            let x = W * sx, y = H * 0.93 + Double(j % 2) * 8
            ctx.thing(Self.crowd[j % Self.crowd.count], x, y - jh.up * ck * (0.35 + Double(j % 3) * 0.1), k: ck, t: T + Double(j), flip: sx < 0.5, sx: jh.sx, sy: jh.sy)
        }
        // 땅에서 기다리는 폭죽(여기서 위로 튕기라는 눈짓): 떠나면 잠시 뒤 다시 돋아난다
        for i in 0..<nPad {
            let p = pad(i), back = clamp((away[i] - 1.2) / 0.4, 0, 1), sc = back < 1 ? back * (1 + sin(back * .pi) * 0.25) : 1
            ctx.fill(Path(roundedRect: CGRect(x: p.x - pk * 0.6, y: p.y - pk * 0.12, width: pk * 1.2, height: pk * 0.24), cornerRadius: pk * 0.1), with: .color(Qd.C(0x8a6238)))
            ctx.fill(Path(roundedRect: CGRect(x: p.x - pk * 0.6, y: p.y - pk * 0.12, width: pk * 1.2, height: pk * 0.09), cornerRadius: pk * 0.045), with: .color(Qd.C(0xb58a58)))
            guard sc > 0.01 else { continue }
            let hinting = idle > 5 && i == Int(T / 2.2) % nPad, wob = sin(T * 2.2 + Double(i) * 2)
            let hopA = hinting ? Qd.hop((T / 2.2).truncatingRemainder(dividingBy: 1) * 2) : (up: 0.0, sx: 1.0, sy: 1.0)
            var g = ctx; g.translateBy(x: p.x, y: p.y - pk * 0.1 - hopA.up * pk * 0.5); g.rotate(by: .radians(wob * 0.05))
            g.thing(.rocket, 0, 0, k: pk * sc, t: T, sx: hopA.sx, sy: hopA.sy, shadow: false)
            if hinting {                                                   // 위로 솟는 반짝이 줄
                for j in 0..<4 { let a = ((T * 0.8 + Double(j) * 0.25).truncatingRemainder(dividingBy: 1)); ctx.pen(p.x, p.y - pk * (2.2 + a * 3), k: pk * 0.16 * (1 - a)).star(0, 0, 1, Color.mustard.opacity(1 - a), T) }
            }
        }
        // 올라가는 폭죽과 불티
        for d in dots {
            let o = clamp(1 - d.t / d.life, 0, 1), tw = 0.75 + 0.25 * sin(d.t * 30 + d.x)
            // 빛나는 꼬리: 넓고 옅은 빛 위에 또렷한 줄기, 머리에는 흰 심
            var tr = Path(); tr.move(to: CGPoint(x: d.tx < -1e8 ? d.x : d.tx, y: d.tx < -1e8 ? d.y : d.ty)); tr.addLine(to: CGPoint(x: d.x, y: d.y))
            ctx.stroke(tr, with: .color(d.c.opacity(o * 0.2)), style: StrokeStyle(lineWidth: d.r * 2.6, lineCap: .round))
            ctx.stroke(tr, with: .color(d.c.opacity(o * 0.7)), style: StrokeStyle(lineWidth: d.r * 1.2, lineCap: .round))
            ctx.fill(ellipsePath(d.x, d.y, d.r * 2.8, d.r * 2.8), with: .color(d.c.opacity(o * 0.2)))
            ctx.fill(ellipsePath(d.x, d.y, d.r * 1.15, d.r * 1.15), with: .color(d.c.opacity(min(1, o * 1.6) * tw)))
            if o > 0.35 { ctx.fill(ellipsePath(d.x, d.y, d.r * 0.5, d.r * 0.5), with: .color(.white.opacity((o - 0.35) * 1.3))) }
            else if d.life > 1, Int(d.t * 24 + d.x) % 5 == 0 { Qg.twinkle(ctx, d.x, d.y, d.r * 2.2, .white.opacity(0.8), t: d.t) }   // 사그라들며 반짝
        }
        let rk = clamp(u * 0.04, 15, 22)
        for r in rockets {
            Qd.glow(ctx, r.x, r.y, rk * 2.2, .mustard, 0.45)
            var g = ctx; g.translateBy(x: r.x, y: r.y); g.rotate(by: .radians(atan2(r.vy, r.vx) + .pi / 2))
            let st = 1 + min(0.25, abs(r.vy) / (H * 3))                    // 빠를수록 길쭉하게
            g.thing(.rocket, 0, rk * 2.5, k: rk, t: T, a: 0.5, sx: 1 / st, sy: st, shadow: false)   // a 0.5: 불꽃을 뿜는 모습(그림이 1.6k 솟으므로 그만큼 내려 그린다)
        }
        sparks.draw(ctx)
    }
}

extension Play {
    static let fireworks = Play(id: "fireworks", name: "불꽃놀이", hint: "아래에서 위로 휙 튕겨 폭죽을 쏘아요.", make: { FireworksPlay() }) { g, t in
        let q = (t * 0.5).truncatingRemainder(dividingBy: 1), d = g.pen(50, 34, k: 10)
        let fly = min(1, q / 0.35), boom = clamp((q - 0.35) / 0.65, 0, 1)
        if boom > 0 {
            Qd.glow(g, 50, 34, 30 * (0.5 + boom), .mustard, 0.5 * (1 - boom))
            for ring in 0..<2 {
                let n = ring == 0 ? 12 : 7
                for j in 0..<n {
                    let a = Double(j) / Double(n) * TAU + Double(ring) * 0.3, r = (ring == 0 ? 3.0 : 1.6) * Qd.ease(boom * 1.4)
                    d.l([(cos(a) * r * 0.75, sin(a) * r * 0.75 + boom * boom * 0.5), (cos(a) * r, sin(a) * r + boom * boom * 0.7)], ([Color.coral, .mustard, .sky, .white][(j + ring) % 4]).opacity(1 - boom * boom), 0.3)
                }
            }
        }
        if fly < 1 {
            var r = g; r.translateBy(x: 50, y: 84 - Qd.ease(fly) * 44)
            r.thing(.rocket, 0, 0, k: 9, t: t, a: 0.4, shadow: false)
        } else { g.thing(.rocket, 50, 88, k: 9 * min(1, boom * 3), t: t, shadow: false) }
        g.thing(.house, 20, 88, k: 9, t: t, on: boom > 0.1, shadow: false); g.thing(.house, 82, 88, k: 8, t: t, on: boom > 0.3, shadow: false)
    }
}
