import SwiftUI

/// 불꽃놀이: 어두운 밤하늘. 아래에서 위로 휙 튕기면 그 빠르기와 방향대로 폭죽이 휘파람을 불며 올라가, 힘이 다한 곳에서 터진다.
/// 세게 튕길수록 높이 올라가 크게 터진다. 모양은 여덟 가지(동그라미·버들·별·하트·토성·야자·꽃·웃는 얼굴)가 섞여 차례로 나와서,
/// 어떻게 튕겨도 여덟 번 안에 모두 본다. 하늘을 톡 치면 작은 불꽃이 핀다.
/// 여럿을 잇달아 터뜨리면 환호가 터진다.
final class FireworksPlay: ToyModel {
    private struct Rocket { var x: Double, y: Double, vx: Double, vy: Double; var power: Double; var t = 0.0, peep = 0.0; var hue: Int; var shape: Int }
    private struct Dot { var x: Double, y: Double, vx: Double, vy: Double; var px = 0.0, py = 0.0; var tx = -1e9, ty = 0.0; var t = 0.0; var life: Double; var c: Color; var grav: Double; var drag: Double; var r: Double }
    private struct Flick { var last: CGPoint; var at: Double; var vx = 0.0, vy = 0.0 }
    private struct Blast { var x: Double, y: Double; var t = 0.0; var c: Color; var size: Double }
    private static let hues: [[Color]] = [[.coral, .mustard], [.sky, .white], [.sage, .mustard], [.plum, Color(hex: 0xe9a6b0)], [.mustard, .white]]
    private var clock = Clock(), sparks = Sparks()
    private var W = 0.0, H = 0.0
    private var u: Double { min(W, H, 640) }                              // 아이패드에서도 불꽃·폭죽은 손 크기 그대로
    private var big: Bool { Qd.big(W, H) }
    private var rockets: [Rocket] = [], dots: [Dot] = [], blasts: [Blast] = []
    private var flicks: [Int: Flick] = [:]
    private var deck: [Int] = []                                         // 앞으로 터질 모양(여덟 가지를 섞어 한 번씩)
    private var glow = 0.0, flash = 0.0, flashC = Color.white, cheered = false, shots = 0, idle = 0.0, demoT = 0.0
    private var away = [Double](repeating: 9, count: 8)                  // 땅의 폭죽이 떠난 뒤 지난 시간(다시 돋아난다)
    private var nPad: Int { big ? 5 : 3 }
    private var rolls = Rolls()   // 화면이 돌면 땅의 폭죽이 굴러서 제자리를 찾는다
    private var pk: Double { clamp(u * 0.075, 26, 42) }
    private func pad(_ i: Int) -> CGPoint { CGPoint(x: W * (0.5 + (Double(i) - Double(nPad - 1) / 2) * (big ? 0.135 : 0.26)), y: H * 0.965) }

    func tick(_ date: Date, _ size: CGSize) {
        W = Double(size.width); H = Double(size.height)
        let dt = clock.step(date); sparks.tick(dt); idle += dt
        rolls.track(size, dt, (0..<nPad).map { pad($0) }, r: pk)
        for i in away.indices { away[i] += dt }
        glow = max(0, glow - dt * 0.22); flash = max(0, flash - dt * 2.5)
        if glow < 0.3 { cheered = false }
        if glow > 1.55, !cheered { cheered = true; Cheer.win(&sparks, W / 2, H * 0.6) }   // 잇달아 많이 터뜨렸다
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

    /// 힘이 다한 곳에서 터진다
    private func burst(_ r: Rocket) {
        let cs = Self.hues[r.hue % Self.hues.count], sp = u * (0.5 + r.power * 0.45)
        let shape = r.shape % 4
        func put(_ dx: Double, _ dy: Double, _ j: Int, life: Double = 1.5, grav: Double = 0.1, drag: Double = 2.2, r rad: Double = 3.4) {
            dots.append(Dot(x: r.x, y: r.y, vx: dx * sp, vy: dy * sp, px: r.x, py: r.y, life: life * Double.random(in: 0.85...1.1), c: cs[j % cs.count], grav: u * grav, drag: drag, r: rad))
        }
        switch r.shape {
        case 4:   // 토성: 속이 찬 공에 비스듬한 고리
            for _ in 0..<26 { let a = Double.random(in: 0...TAU), q = Double.random(in: 0.05...0.34); put(cos(a) * q, sin(a) * q, 0, life: 1.4, r: 3.4) }
            for j in 0..<40 {
                let a = Double(j) / 40 * TAU, ex = cos(a), ey = sin(a) * 0.3
                put(ex * cos(-0.4) - ey * sin(-0.4), ex * sin(-0.4) + ey * cos(-0.4), 1, life: 1.7, r: 3.8)
            }
        case 5:   // 야자: 굵은 줄기 일곱이 뻗었다가 휘어 내린다
            let turn = Double.random(in: 0...TAU)
            for i in 0..<7 {
                let a = Double(i) / 7 * TAU + turn
                for q in 0..<7 { let f = 0.3 + 0.7 * Double(q) / 6; put(cos(a) * f, sin(a) * f - 0.2, q == 6 ? 1 : 0, life: 2.3, grav: 0.5, drag: 1.6, r: 2.6 + f * 2) }
            }
            for j in 0..<8 { let a = Double(j) / 8 * TAU; put(cos(a) * 0.14, sin(a) * 0.14 - 0.1, 1, life: 1.2, grav: 0.3, r: 3) }
        case 6:   // 꽃: 꽃잎 여섯 장에 노란 꽃술
            for j in 0..<72 {
                let a = Double(j) / 72 * TAU, q = 0.32 + 0.68 * abs(cos(a * 3))
                put(cos(a) * q, sin(a) * q, 0, life: 1.9, r: 4)
                if j % 3 == 0 { put(cos(a) * q * 0.6, sin(a) * q * 0.6, 0, life: 1.5, r: 3) }
            }
            for j in 0..<10 { let a = Double(j) / 10 * TAU; put(cos(a) * 0.14, sin(a) * 0.14, 1, life: 1.6, r: 3.6) }
        case 7:   // 웃는 얼굴
            for j in 0..<40 { let a = Double(j) / 40 * TAU; put(cos(a), sin(a), 0, life: 2.0, r: 4) }
            for sx in [-0.36, 0.36] { for j in 0..<6 { let a = Double(j) / 6 * TAU; put(sx + cos(a) * 0.07, -0.3 + sin(a) * 0.1, 1, life: 2.0, r: 3.6) } }
            for j in 0..<13 { let a = (0.15 + 0.7 * Double(j) / 12) * .pi; put(cos(a) * 0.58, sin(a) * 0.58 - 0.02, 1, life: 2.0, r: 3.6) }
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
        glow = min(1.9, glow + 0.3 + r.power * 0.25); flash = 0.6 + r.power * 0.4; flashC = cs[0]
    }

    private func launch(_ p: CGPoint, vx: Double, vy: Double, power: Double) {
        if deck.isEmpty { deck = Array(0..<8).shuffled() }
        let h = max(H * 0.12, (p.y - H * 0.14) * (0.42 + 0.58 * power)), v0 = sqrt(2 * H * 1.6 * h)
        let lean = vy < 0 ? clamp(vx / -vy, -0.6, 0.6) : 0
        var from = p
        if p.y > H * 0.7, let i = (0..<nPad).filter({ away[$0] > 1.2 }).min(by: { abs(pad($0).x - p.x) < abs(pad($1).x - p.x) }), abs(pad(i).x - p.x) < max(70, W * 0.12) {
            away[i] = 0; from = CGPoint(x: pad(i).x, y: pad(i).y - pk * 1.4)            // 땅에서 기다리던 폭죽이 떠난다
        }
        rockets.append(Rocket(x: from.x, y: from.y, vx: lean * v0 * 0.55, vy: -v0, power: power, hue: shots, shape: deck.removeLast())); shots += 1; idle = 0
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

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        let T = clock.T, u = u
        Backdrops.plain(ctx, W, H, 0x10153a)                               // 어두운 밤 바탕
        if flash > 0 { ctx.fill(Path(CGRect(x: -BLEED, y: -BLEED, width: W + BLEED * 2, height: H + BLEED * 2)), with: .color(flashC.opacity(flash * 0.07))) }
        // 터진 자리: 번지는 빛, 속이 찬 빛 덩이, 퍼져 나가는 고리 두 겹
        for b in blasts {
            let a = b.t / 1.0, e = Qd.ease(min(1, a * 1.6))
            Qd.glow(ctx, b.x, b.y, b.size * (0.5 + a * 0.9), b.c, 0.55 * (1 - a))
            ctx.fill(ellipsePath(b.x, b.y, b.size * 0.75 * e, b.size * 0.75 * e), with: .radialGradient(Gradient(colors: [Color.white.opacity(0.5 * (1 - a) * (1 - a)), b.c.opacity(0.3 * (1 - a)), b.c.opacity(0)]), center: CGPoint(x: b.x, y: b.y), startRadius: 0, endRadius: b.size * 0.75 * e + 1))
            for (q, w) in [(0.95, 5.0), (0.6, 3.5)] { ctx.stroke(ellipsePath(b.x, b.y, b.size * q * e, b.size * q * e), with: .color(b.c.opacity(0.35 * (1 - a) * (1 - a))), lineWidth: w * (1 - a) + 0.5) }
        }
        // 땅에서 기다리는 폭죽(여기서 위로 튕기라는 눈짓): 떠나면 잠시 뒤 다시 돋아난다
        for i in 0..<nPad {
            let ctx = rolls.on(ctx, i)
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
