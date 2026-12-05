import SwiftUI

/// 세차 — 진흙투성이 차가 띠를 타고 세 칸을 지난다. 칸마다 아이가 손으로 돌린다:
/// 거품 단추를 누르고 있으면 차가 지나가는 자리에 거품이 덮이고, 다이얼을 빙글빙글 돌리면 솔이 돌아 진흙이 벗겨지고(돌 때만),
/// 손잡이를 튕기면 바람이 불어 물방울이 날아간다. 반짝이는 차는 빵빵 하고 떠나고 다른 차(승용차·버스·트랙터·소방차)가 온다.
final class CarwashPlay: ToyModel {
    private var clock = Clock(), sparks = Sparks()
    private var W = 0.0, H = 0.0
    private var u: Double { min(W, H) }
    private var kind = Int.random(in: 0..<4), carX = -999.0, stage = 0, dir = 1.0, entered = false, stageT = 0.0
    private var foam = [Double](repeating: 0, count: 8), mud = 1.0, wet = 0.0, bump = 9.0
    private var hold: Int?, wheel: (id: Int, a: Double)?, lever: (id: Int, y: Double, fired: Bool)?
    private var spin = 0.0, rollA = 0.0, dialA = 0.0, tickAcc = 0.0, hissT = 0.0, blast = 0.0, pull = 0.0

    private var L: Double { min(W * 0.3, H * 0.3) }                 // 차 길이
    private var ty: Double { H * 0.6 }                              // 띠 높이
    private func sx(_ i: Int) -> Double { W * (0.22 + 0.28 * Double(i)) }
    private var cy: Double { H * 0.84 }
    private var cr: Double { clamp(u * 0.1, 32, 50) }
    private var arch: Double { min(L * 0.62, W * 0.13) }
    private var atStation: Bool { stage < 3 && abs(carX - sx(stage)) < (stage == 0 ? L * 0.5 : 3) }

    private func honk() { S.boing(392, 0.7); DispatchQueue.main.asyncAfter(deadline: .now() + 0.22) { S.boing(392, 0.7) } }

    private func fire() {
        blast = 0.9; S.splash(0.6); Haptic.buzz(10)
        guard stage == 2, atStation else { return }
        for _ in 0..<14 { sparks.add(3, carX + Double.random(in: -0.5...0.5) * L, ty - Double.random(in: 0.2...0.6) * L, vx: Double.random(in: 120...420), vy: Double.random(in: -260...(-40)), life: 0.9, c: .sky) }
        wet -= 0.4
        if wet <= 0.01 { wet = 0; stage = 3; stageT = 0; honk(); Cheer.win(&sparks, carX, ty - L * 0.5) } else { Cheer.good(2) }
    }

    func tick(_ date: Date, _ size: CGSize) {
        W = Double(size.width); H = Double(size.height)
        if carX == -999 { carX = -L }
        let dt = clock.step(date); sparks.tick(dt)
        bump += dt; stageT += dt; blast = max(0, blast - dt)
        spin *= exp(-dt * 1.2); rollA += spin * dt
        if lever == nil { pull *= exp(-dt * 12) }
        if abs(spin) > 2 { tickAcc += abs(spin) * dt; if tickAcc > 1.6 { tickAcc = 0; S.tick(2) } }
        if hold != nil {
            hissT += dt; if hissT > 0.1 { hissT = 0; S.squish(0.2) }
            for _ in 0..<2 { sparks.add(2, sx(0) + Double.random(in: -0.1...0.1) * L, ty - L * 0.85, vx: Double.random(in: -30...30), vy: Double.random(in: 120...220), life: 0.45, size: Double.random(in: 0.6...1.2)) }
        }
        switch stage {
        case 0:
            let lo = sx(0) - L * 0.45, hi = sx(0) + L * 0.45
            if !entered { carX += L * 1.2 * dt; if carX >= lo { entered = true; dir = 1 } }
            else {      // 거품 칸을 천천히 오간다: 덜 덮인 데가 있으면 되돌아온다
                carX += dir * L * 0.3 * dt
                if carX > hi { dir = -1 } else if carX < lo { dir = 1 }
            }
            if hold != nil { for j in 0..<8 where abs(carX + (Double(j) - 3.5) / 8 * L - sx(0)) < L * 0.13 { foam[j] = min(1, foam[j] + dt * 2.2) } }
            if foam.allSatisfy({ $0 >= 1 }) { stage = 1; Cheer.good(0) }
        case 1, 2:
            let v = L * 0.8 * dt
            carX += clamp(sx(stage) - carX, -v, v)
            if stage == 1, atStation, abs(spin) > 2 {
                mud -= dt * 0.4
                if Double.random(in: 0...1) < dt * 14 { sparks.add(Bool.random() ? 2 : 3, carX + Double.random(in: -0.5...0.5) * L, ty - L * 0.4, vx: Double.random(in: -160...160), vy: -160, life: 0.7, c: Color(hex: 0x8a6238)) }
                if mud <= 0 { mud = 0; wet = 1; stage = 2; Cheer.good(1) }
            }
        default:
            if stageT > 1.1 { carX += L * 1.6 * dt }
            if Int(stageT * 6) != Int((stageT - dt) * 6) { sparks.add(0, carX + Double.random(in: -0.5...0.5) * L, ty - Double.random(in: 0.1...0.7) * L, vy: -40, life: 0.6, c: .white, size: 0.8) }
            if carX > W + L {       // 다음 차
                kind = (kind + Int.random(in: 1...3)) % 4; carX = -L; stage = 0; entered = false
                foam = [Double](repeating: 0, count: 8); mud = 1; wet = 0
            }
        }
    }

    // MARK: 그리기

    private func drawCar(_ ctx: GraphicsContext) {
        typealias R4 = (Double, Double, Double, Double, Double)
        let bodies: [[R4]] = [[(-0.5, -0.36, 1, 0.24, 0.1), (-0.28, -0.56, 0.56, 0.26, 0.12)], [(-0.5, -0.66, 1, 0.56, 0.1)],
                              [(-0.02, -0.42, 0.5, 0.3, 0.06), (-0.42, -0.7, 0.42, 0.58, 0.08)], [(-0.5, -0.46, 1, 0.36, 0.06), (0.18, -0.62, 0.32, 0.2, 0.06)]]
        let glass: [[R4]] = [[(-0.22, -0.52, 0.2, 0.15, 0.04), (0.02, -0.52, 0.2, 0.15, 0.04)], [(-0.42, -0.58, 0.22, 0.2, 0.04), (-0.12, -0.58, 0.22, 0.2, 0.04), (0.18, -0.58, 0.22, 0.2, 0.04)],
                             [(-0.36, -0.64, 0.3, 0.24, 0.04)], [(0.26, -0.58, 0.18, 0.13, 0.03)]]
        let wheels: [[(Double, Double)]] = [[(-0.3, 0.11), (0.3, 0.11)], [(-0.3, 0.1), (0.3, 0.1)], [(-0.22, 0.2), (0.3, 0.12)], [(-0.3, 0.1), (0.3, 0.1)]]
        let col: [Color] = [.sky, .mustard, .sage, .coral]
        var c = ctx
        c.translateBy(x: carX, y: ty - abs(sin(bump * 16)) * exp(-bump * 5) * L * 0.08 - abs(sin(clock.T * 9)) * 1.5)
        let d = Pen(g: c, k: L)
        var body = Path()
        for r in bodies[kind] { body.addRoundedRect(in: CGRect(x: r.0 * L, y: r.1 * L, width: r.2 * L, height: r.3 * L), cornerSize: CGSize(width: r.4 * L, height: r.4 * L)) }
        c.fill(body, with: .color(col[kind]))
        for r in glass[kind] { d.r(r.0, r.1, r.2, r.3, r.4, Color(hex: 0xd3ecf5)) }
        if kind == 3 { d.l([(-0.44, -0.52), (0.1, -0.52)], .cream, 0.05); for j in 0..<5 { d.l([(-0.4 + Double(j) * 0.11, -0.55), (-0.4 + Double(j) * 0.11, -0.49)], .cream, 0.03) } }
        d.e(0.47, -0.24, 0.035, 0.05, .cream); d.eyes(0.3, -0.27, 0.07, 0.035); d.smile(0.3, -0.21, 0.05)
        // 진흙·물방울은 차 몸 안에만
        var m = c
        m.clip(to: body)
        let blobs: [(Double, Double, Double)] = [(-0.38, -0.2, 0.12), (-0.12, -0.3, 0.1), (0.14, -0.18, 0.13), (0.4, -0.3, 0.09), (-0.3, -0.5, 0.1), (0.05, -0.5, 0.08), (0.3, -0.45, 0.09), (-0.05, -0.14, 0.08)]
        for (i, b) in blobs.enumerated() {
            m.fill(ellipsePath(b.0 * L, b.1 * L, b.2 * L, b.2 * L * 0.75), with: .color(Color(hex: 0x8a6238, opacity: min(1, mud * 1.4))))
            if wet > 0 { m.fill(ellipsePath((b.0 + 0.06) * L, (b.1 + 0.03 + Double(i % 3) * 0.02) * L, L * 0.02, L * 0.03), with: .color(Color.sky.opacity(min(1, wet * 1.5)))) }
        }
        if stage == 3 { m.fill(Pen(g: m, k: L).path([(-0.2, -0.75), (-0.08, -0.75), (-0.3, -0.1), (-0.42, -0.1)]), with: .color(.white.opacity(0.45))) }
        for w in wheels[kind] {
            d.e(w.0, -w.1, w.1, w.1, .ink); d.e(w.0, -w.1, w.1 * 0.45, w.1 * 0.45, Color(hex: 0x9aa3ab))
            d.l([(w.0, -w.1), (w.0 + cos(carX / (w.1 * L)) * w.1 * 0.8, -w.1 + sin(carX / (w.1 * L)) * w.1 * 0.8)], .ink, 0.02)
        }
        // 거품
        let fa = stage == 0 ? 1.0 : (stage == 1 ? mud : 0)
        for j in 0..<8 where foam[j] > 0 && fa > 0 {
            let x = (Double(j) - 3.5) / 8
            for (q, yy) in [(0.0, -0.3), (0.05, -0.42), (-0.04, -0.2)] { d.e(x + q, yy + sin(Double(j) * 2.1 + q * 30) * 0.04, 0.085 * foam[j], 0.085 * foam[j], .white.opacity(0.95 * fa)) }
        }
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        Backdrops.room(ctx, W, H, wall: 0xdff0f5, floor: 0xb9c4d0, floorY: 0.6)
        // 띠
        ctx.fill(Path(CGRect(x: -BLEED, y: ty - 2, width: W + BLEED * 2, height: 12)), with: .color(.ink))
        let ph = (clock.T * 40).truncatingRemainder(dividingBy: 30)
        for i in -1..<Int(W / 30) + 2 { ctx.fill(Path(CGRect(x: Double(i) * 30 + ph, y: ty + 2, width: 12, height: 4)), with: .color(.white.opacity(0.3))) }
        // 세 칸의 문틀(차 뒤)
        let tints: [Color] = [.coral, .plum, .mustard], top = ty - L * 0.98
        for i in 0..<3 {
            let x = sx(i)
            for s in [-1.0, 1.0] { ctx.fill(Path(roundedRect: CGRect(x: x + s * arch - 6, y: top, width: 12, height: ty - top), cornerRadius: 6), with: .color(tints[i])) }
            ctx.fill(Path(roundedRect: CGRect(x: x - arch - 8, y: top - 8, width: arch * 2 + 16, height: 20), cornerRadius: 10), with: .color(tints[i]))
        }
        ctx.fill(Path(roundedRect: CGRect(x: sx(0) - 9, y: top + 8, width: 18, height: L * 0.12), cornerRadius: 5), with: .color(.ink))
        // 바람개비
        let fan = ctx.pen(sx(2), top + L * 0.14, k: L * 0.12), fa = clock.T * (blast > 0 ? 30 : 1.5)
        fan.e(0, 0, 1.1, 1.1, .cream)
        for j in 0..<3 { let a = fa + Double(j) / 3 * TAU; fan.e(cos(a) * 0.5, sin(a) * 0.5, 0.5, 0.22, .ink, a) }
        ctx.volume(CGRect(x: carX - L * 0.6, y: ty - L * 0.8, width: L * 1.2, height: L * 0.8)) { l in drawCar(l) }
        // 솔(차 앞에서 돈다)
        for s in [-1.0, 1.0] {
            let b = ctx.pen(sx(1) + s * arch * 0.8, ty - L * 0.36, k: L * 0.2)
            b.e(0, 0, 1, 1, Color(hex: 0x7a62b0))
            for j in 0..<8 { let a = rollA * s + Double(j) / 8 * TAU; b.l([(cos(a) * 0.3, sin(a) * 0.3), (cos(a) * 1.05, sin(a) * 1.05)], j % 2 == 0 ? .plum : .cream, 0.2) }
            b.e(0, 0, 0.25, 0.25, .ink)
        }
        if blast > 0 { for j in 0..<5 { let y = top + L * (0.3 + Double(j) * 0.12), o = (clock.T * 4 + Double(j) * 0.37).truncatingRemainder(dividingBy: 1)
            ctx.fill(Path(roundedRect: CGRect(x: sx(2) - arch + o * arch * 2.4, y: y, width: L * 0.2, height: 4), cornerRadius: 2), with: .color(.white.opacity(0.8 * (1 - o)))) } }
        // 손으로 돌리는 것들: 단추, 다이얼, 손잡이. 차가 기다리는 칸의 것은 살짝 부푼다.
        for i in 0..<3 {
            let x = sx(i), r = cr * (stage == i && atStation ? 1 + sin(clock.T * 5) * 0.06 : 1)
            ctx.volume(CGRect(x: x - r, y: cy - r, width: r * 2, height: r * 2)) { l in
                let d = l.pen(x, cy, k: r)
                d.e(0, 0.1, 1, 1, Color(hex: 0xb58a58)); d.e(0, 0, 1, 1, .maple)
                switch i {
                case 0:
                    let dn = hold != nil ? 0.1 : 0
                    d.e(0, 0.1, 0.72, 0.72, Color(hex: 0xb5402e)); d.e(0, dn, 0.72, 0.72, .coral); d.e(-0.2, dn - 0.25, 0.22, 0.12, .white.opacity(0.5), -0.5)
                    for (q, yy) in [(-0.2, 0.1), (0.15, -0.05), (0.05, 0.25)] { d.g.stroke(ellipsePath(q * r, (yy + dn) * r, 0.14 * r, 0.14 * r), with: .color(.white), lineWidth: 2) }
                case 1:
                    let t = d.turned(0, 0, dialA)
                    t.e(0, 0, 0.78, 0.78, .plum)
                    for j in 0..<3 { let a = Double(j) / 3 * TAU; t.l([(0, 0), (cos(a) * 0.7, sin(a) * 0.7)], Color(hex: 0x7a62b0), 0.12) }
                    t.e(0.52, 0, 0.2, 0.2, .cream); t.e(0, 0, 0.14, 0.14, .ink)
                default:
                    d.r(-0.16, -0.62, 0.32, 1.24, 0.16, .ink)
                    let y = -0.45 + min(1, pull / r) * 0.9 + (blast > 0.6 ? 0.9 * (blast - 0.6) / 0.3 : 0)
                    d.r(-0.07, min(y, 0), 0.14, abs(y), 0, Color(hex: 0x9aa3ab)); d.e(0, min(y, 0.45), 0.36, 0.36, .mustard); d.e(-0.1, min(y, 0.45) - 0.12, 0.1, 0.06, .white.opacity(0.6), -0.5)
                }
            }
        }
        sparks.draw(ctx)
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        let x = Double(p.x), y = Double(p.y)
        switch phase {
        case .began:
            if let i = (0..<3).first(where: { hypot(x - sx($0), y - cy) < cr * 1.35 }) {
                switch i {
                case 0: hold = id; S.thock(); Haptic.buzz(6)
                case 1: wheel = (id, atan2(y - cy, x - sx(1))); spin += spin < 0 ? -3 : 3; S.tick(0); Haptic.buzz(4)
                default: lever = (id, y, false); S.tick(1); Haptic.buzz(4)
                }
            } else if abs(x - carX) < L * 0.6, abs(y - (ty - L * 0.35)) < L * 0.5 { bump = 0; S.boing(330, 0.5); Haptic.buzz(5) }
            else { S.pop(); sparks.add(2, x, y, vy: -80, life: 0.7) }
        case .moved:
            if let w = wheel, w.id == id {
                let a = atan2(y - cy, x - sx(1))
                var d = a - w.a
                if d > .pi { d -= TAU } else if d < -.pi { d += TAU }
                spin = clamp(spin + d * 4, -22, 22); dialA += d; wheel = (id, a)
            }
            if let l = lever, l.id == id {
                pull = clamp(y - l.y, 0, cr)
                if !l.fired, abs(y - l.y) > cr * 0.45 { lever = (id, l.y, true); fire() }
            }
        case .ended:
            if hold == id { hold = nil }
            if wheel?.id == id { wheel = nil }
            if let l = lever, l.id == id { if !l.fired { fire() }; lever = nil }
        }
    }
}

extension Play {
    static let carwash = Play(id: "carwash", name: "세차", hint: "거품을 뿌리고, 솔을 돌리고, 바람으로 말려요.", make: { CarwashPlay() }) { g, t in
        let d = g.pen(50, 84, k: 50)
        d.r(-0.5, -0.36, 1, 0.24, 0.1, .sky); d.r(-0.28, -0.56, 0.56, 0.26, 0.12, .sky); d.r(-0.2, -0.52, 0.4, 0.15, 0.04, Color(hex: 0xd3ecf5))
        for x in [-0.3, 0.3] { d.e(x, -0.11, 0.11, 0.11, .ink); d.e(x, -0.11, 0.05, 0.05, Color(hex: 0x9aa3ab)) }
        for j in 0..<5 { d.e(-0.4 + Double(j) * 0.2, -0.62 - abs(sin(t * 2 + Double(j))) * 0.08, 0.1, 0.1, .white) }
        d.e(0.36, -0.9 - sin(t * 3) * 0.04, 0.06, 0.06, .white); d.e(-0.3, -0.95 + sin(t * 3) * 0.04, 0.05, 0.05, .white)
    }
}
