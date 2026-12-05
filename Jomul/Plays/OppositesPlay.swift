import SwiftUI

/// 크게 작게: 가운데 곰 친구 하나와 큰 밀대(세로 화면은 가로로, 가로 화면은 세로로) 하나. 밀대를 끌면 그 자리에서 바로 바뀐다.
/// 동그란 단추를 누르면 놀이가 돌아가며 바뀐다: 크다↔작다(곰이 커지고 작아지며 소리도 낮아지고 높아진다),
/// 빠르다↔느리다(제자리걸음과 발소리가 빨라지고 느려진다), 큰 소리↔작은 소리(북소리와 소리 물결이 커지고 작아진다).
/// 밀대가 끝에 닿으면 "커요", "작아요" 하고 말해 준다.
final class OppositesPlay: ToyModel {
    private static let ends: [(lo: (String, String), hi: (String, String))] = [
        (("작아요", "small"), ("커요", "big")), (("느려요", "slow"), ("빨라요", "fast")), (("작은 소리", "quiet"), ("큰 소리", "loud"))]
    private static let modes: [(String, String)] = [("크게 작게", "big and small"), ("빠르게 느리게", "fast and slow"), ("큰 소리 작은 소리", "loud and quiet")]

    private var clock = Clock(), sparks = Sparks()
    private var W = 0.0, H = 0.0
    private var u: Double { min(W, H) }
    private var mode = 0, vals = [0.5, 0.4, 0.5], shown = 0.5
    private var grabs: Set<Int> = [], lastQ = 6, endSaid = 0
    private var walk = 0.0, dist = 0.0, beat = 0.0, hit = 9.0, hop = 9.0, knobPop = 9.0
    private var rings: [(t: Double, size: Double)] = []

    private var v: Double { vals[mode] }
    private var wide: Bool { W > H * 1.15 }
    private var feet: CGPoint { wide ? CGPoint(x: W * 0.45, y: H * 0.76) : CGPoint(x: W * 0.5, y: H * 0.66) }
    private var bk: Double { u * 0.16 }
    private var knob: CGPoint { wide ? CGPoint(x: W * 0.1, y: H * 0.26) : CGPoint(x: W * 0.84, y: H * 0.17) }
    private var kr: Double { max(32, u * 0.09) }
    private var hr: Double { max(30, u * 0.075) }                          // 밀대 손잡이 반지름
    private func at(_ x: Double) -> CGPoint {
        wide ? CGPoint(x: W * 0.9, y: H * (0.84 - 0.64 * x)) : CGPoint(x: W * (0.14 + 0.72 * x), y: H * 0.88)
    }
    private func value(_ p: CGPoint) -> Double { clamp(wide ? (0.84 - p.y / H) / 0.64 : (p.x / W - 0.14) / 0.72, 0, 1) }
    private func pitch(_ x: Double) -> Double { 620 * pow(2, -2.3 * x) }   // 클수록 낮은 목소리

    private func set(_ x: Double) {
        vals[mode] = x
        let q = Int(x * 12)
        if q != lastQ {
            lastQ = q; Haptic.buzz(3)
            if mode == 0 { S.boing(pitch(x), 0.45) } else { S.tick(q % 5) }
        }
        let e = x > 0.96 ? 1 : (x < 0.04 ? -1 : (x > 0.15 && x < 0.85 ? 0 : endSaid))
        if e != endSaid {                                                // 끝에 닿았다: 말해 준다
            endSaid = e
            if e != 0 { let w = e > 0 ? Self.ends[mode].hi : Self.ends[mode].lo; Say.it(ko: w.0, en: w.1); sparks.burst(at(x).x, at(x).y, n: 8, speed: 160); Haptic.buzz(9) }
        }
    }

    func tick(_ date: Date, _ size: CGSize) {
        W = Double(size.width); H = Double(size.height)
        let dt = clock.step(date); sparks.tick(dt)
        hop += dt; hit += dt; knobPop += dt
        shown += (v - shown) * min(1, dt * 14)
        for i in rings.indices { rings[i].t += dt }
        rings.removeAll { $0.t > 0.8 }
        if mode == 1 {                                                   // 제자리걸음: 빠르기는 밀대 그대로
            let rate = 0.7 + v * v * 6.3, was = Int(walk)
            walk += rate * dt; dist += rate * u * 0.2 * dt
            if Int(walk) != was {
                S.tick(Int(walk) % 2); S.knock(.cork, 0.5); Haptic.buzz(3)
                sparks.add(6, feet.x + (Int(walk) % 2 == 0 ? -1 : 1) * bk * 0.4, feet.y, vx: -40, vy: -20, life: 0.5, size: 0.6)
            }
        } else if mode == 2 {                                            // 북: 세기는 밀대 그대로
            beat += dt
            if beat > 0.5 { beat = 0; drum() }
        }
    }
    private func drum() {
        hit = 0; S.drum(110, 0.04 + v * v * 0.96); Haptic.buzz(3 + v * 8)
        rings.append((0, v))
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        Backdrops.outdoor(ctx, W, H, sky: (0xcfe8f5, 0xf1f8fb), hz: (feet.y - u * 0.03) / H, t: clock.T)
        let T = clock.T, f = feet, x = shown
        if mode == 1 {                                                   // 발밑으로 지나가는 풀
            for i in 0..<6 {
                let span = W + 80, gx = span - (dist + Double(i) * span / 6).truncatingRemainder(dividingBy: span) - 40
                ctx.fill(ellipsePath(gx, f.y + u * 0.05 + Double(i % 2) * u * 0.04, u * 0.03, u * 0.008), with: .color(Color(hex: 0x6fbf86)))
            }
        }
        let s = mode == 0 ? 0.45 + 1.05 * x : 1.0, k = bk * s
        let step = walk.truncatingRemainder(dividingBy: 1)
        let bob = mode == 1 ? abs(sin(step * .pi)) * k * 0.12 : (mode == 2 ? max(0, 1 - hit / 0.15) * k * 0.05 : abs(sin(T * 1.6)) * k * 0.02)
        let jump = hop < 0.45 ? sin(hop / 0.45 * .pi) * k * 0.35 : 0
        Backdrops.shadow(ctx, f.x, f.y + k * 0.04, k * 0.8)
        for r in rings {                                                 // 소리 물결
            let q = r.t / 0.8, rad = k * (0.5 + q * (0.6 + r.size * 3.2))
            ctx.stroke(ellipsePath(f.x, f.y - k * 0.5, rad, rad), with: .color(Color.coral.opacity((1 - q) * (0.25 + 0.6 * r.size))), lineWidth: 2 + r.size * 7)
        }
        var g = ctx
        g.translateBy(x: f.x, y: f.y - bob - jump)
        g.rotate(by: .radians(mode == 1 ? (Int(walk) % 2 == 0 ? 1 : -1) * sin(step * .pi) * 0.09 : 0))
        g.thing(.bear, 0, 0, k: k, t: T, a: hop < 0.45 ? hop / 0.45 : 0, shadow: false)
        if mode == 2 {                                                   // 북과 북채
            let d = Pen(g: g, k: k), up = min(1, hit / 0.3)
            d.r(-0.5, -0.5, 1, 0.5, 0.06, .coral); d.e(0, -0.5, 0.5, 0.14, .cream)
            for q in [-0.3, 0.0, 0.3] { d.l([(q - 0.1, -0.38), (q + 0.1, -0.08)], .mustard, 0.04) }
            for sg in [-1.0, 1.0] {
                d.l([(sg * 0.62, -0.85), (sg * 0.22, -0.56 - up * (0.25 + 0.3 * x))], .walnut, 0.07)
                d.e(sg * 0.22, -0.56 - up * (0.25 + 0.3 * x), 0.08, 0.08, .cream)
            }
        }
        // 밀대: 한쪽이 가늘고 다른 쪽이 굵은 홈
        let a = at(0), b = at(1), h = at(x), n = wide ? CGPoint(x: 1, y: 0) : CGPoint(x: 0, y: 1)
        var groove = Path()
        groove.move(to: CGPoint(x: a.x - n.x * 5, y: a.y - n.y * 5)); groove.addLine(to: CGPoint(x: b.x - n.x * hr * 0.6, y: b.y - n.y * hr * 0.6))
        groove.addLine(to: CGPoint(x: b.x + n.x * hr * 0.6, y: b.y + n.y * hr * 0.6)); groove.addLine(to: CGPoint(x: a.x + n.x * 5, y: a.y + n.y * 5)); groove.closeSubpath()
        ctx.fill(groove, with: .color(.beech)); ctx.stroke(groove, with: .color(.beech), style: StrokeStyle(lineWidth: 10, lineJoin: .round))
        ctx.fill(ellipsePath(a.x, a.y, 6, 6), with: .color(.walnut)); ctx.fill(ellipsePath(b.x, b.y, hr * 0.5, hr * 0.5), with: .color(.walnut.opacity(0.35)))
        let press = grabs.isEmpty ? 1 + sin(T * 2.5) * 0.03 : 1.12
        ctx.volume(CGRect(x: h.x - hr, y: h.y - hr, width: hr * 2, height: hr * 2)) { l in
            l.fill(ellipsePath(h.x, h.y, hr * press, hr * press), with: .color([Color.coral, .sky, .mustard][mode]))
            l.fill(ellipsePath(h.x, h.y, hr * 0.55, hr * 0.55), with: .color(.white.opacity(0.35)))
            l.fill(ellipsePath(h.x - hr * 0.3, h.y - hr * 0.4, hr * 0.26, hr * 0.14, -0.5), with: .color(.white.opacity(0.6)))
        }
        // 놀이를 바꾸는 단추: 지금 놀이의 그림
        let c = knob, kp = kr * (knobPop < 0.25 ? 1.2 - knobPop * 0.8 : 1 + sin(T * 2) * 0.02)
        ctx.volume(CGRect(x: c.x - kr, y: c.y - kr, width: kr * 2, height: kr * 2)) { l in
            l.fill(ellipsePath(c.x, c.y, kp, kp), with: .color(.maple)); l.stroke(ellipsePath(c.x, c.y, kp, kp), with: .color(.beech), lineWidth: 4)
            let d = Pen(g: { var q = l; q.translateBy(x: c.x, y: c.y); return q }(), k: kp)
            switch mode {
            case 0: d.e(-0.42, 0.22, 0.2, 0.2, .coral); d.e(0.22, -0.05, 0.46, 0.46, .coral)
            case 1: for j in 0..<3 { d.l([(-0.5 + Double(j) * 0.36, -0.36), (-0.14 + Double(j) * 0.36, 0), (-0.5 + Double(j) * 0.36, 0.36)], .sky, 0.13) }
            default: d.r(-0.4, -0.1, 0.8, 0.45, 0.06, .mustard); d.e(0, -0.1, 0.4, 0.12, .cream); d.arc(0, -0.25, 0.3, .ink, 0.06); d.arc(0, -0.25, 0.52, .ink.opacity(0.5), 0.06)
            }
        }
        sparks.draw(ctx)
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        let a = at(0), b = at(1)
        if phase == .ended { grabs.remove(id); return }
        if phase == .moved { if grabs.contains(id) { set(value(p)) }; return }
        let off = wide ? abs(p.x - a.x) : abs(p.y - a.y)
        let along = wide ? (p.y > b.y - hr * 1.5 && p.y < a.y + hr * 1.5) : (p.x > a.x - hr * 1.5 && p.x < b.x + hr * 1.5)
        if off < max(48, hr * 1.7), along { grabs.insert(id); lastQ = -1; set(value(p)); return }   // 밀대를 잡는다
        if hypot(p.x - knob.x, p.y - knob.y) < kr * 1.4 {                 // 다음 놀이로
            mode = (mode + 1) % 3; knobPop = 0; rings = []; endSaid = 0; beat = 0.3; lastQ = Int(v * 12)
            S.click(true); S.glass(PENTA[4 + mode * 2], 0.5); Haptic.buzz(8)
            Say.it(ko: Self.modes[mode].0, en: Self.modes[mode].1)
            sparks.burst(knob.x, knob.y, n: 8, speed: 150)
            return
        }
        let k = bk * (mode == 0 ? 0.45 + 1.05 * v : 1)
        if abs(p.x - feet.x) < max(50, k * 0.9), p.y < feet.y + 30, p.y > feet.y - max(90, k * 1.9) {   // 곰을 누른다
            hop = 0; Haptic.buzz(6)
            if mode == 0 { S.boing(pitch(v), 0.7) } else if mode == 1 { S.pop() } else { beat = 0; drum() }
            sparks.hearts(feet.x, feet.y - k * 1.9, n: 2)
            return
        }
        S.tick(Int.random(in: 0...4)); sparks.add(0, p.x, p.y, vy: -90, life: 0.6)
    }
}

extension Play {
    static let opposites = Play(id: "opposites", name: "크게 작게", hint: "밀대를 밀어 크게, 작게 바꿔요.", make: { OppositesPlay() }) { g, t in
        let s = 0.5 + (sin(t * 1.5) + 1) * 0.3
        g.thing(.bear, 50, 74, k: 22 * s, t: t, shadow: false)
        let d = g.pen(50, 88, k: 30)
        d.p([(-1.1, -0.04), (1.1, -0.14), (1.1, 0.14), (-1.1, 0.04)], .beech); d.e(-1.1 + (s - 0.5) / 0.6 * 2.2, 0, 0.24, 0.24, .coral)
    }
}
