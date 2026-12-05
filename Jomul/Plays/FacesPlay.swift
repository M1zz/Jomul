import SwiftUI

/// 얼굴 만들기: 부엌 조리대 위에 민얼굴 과일·채소(배, 호박, 가지, 토마토)가 서 있다. 눈·코·입·귀·모자·팔·신발 그릇에서
/// 조각을 끌어 몸 어디에든 대면 뽁 하고 꽂혀 그 자리에 머문다(눈이 셋이어도, 이마에 신발이 붙어도 좋다).
/// 꽂힌 것들은 살아 있다: 눈은 어디에 있든 깜빡이며 손가락을 보고, 입은 말하고, 팔은 흔들고, 신발은 까딱거린다.
/// 바구니 단추는 몸을 바꾸고, 몸을 잡고 빠르게 흔들면 조각이 우수수 떨어진다.
final class FacesPlay: ToyModel {
    private struct Part {
        var cat: Int, v: Int                       // 0 눈 1 코 2 입 3 귀 4 모자 5 팔 6 신발
        var ux = 0.0, uy = 0.0, flip = 1.0, seed = Double.random(in: 0...9)   // 몸 가운데 기준(k 단위)
        var x = 0.0, y = 0.0, vx = 0.0, vy = 0.0, rot = 0.0, vr = 0.0          // 손에 들렸거나 떨어지는 동안의 화면 자리
        var held: Int?, on = false, fall = -1.0, pop = 9.0, home = -1.0
    }
    private static let variants = [3, 3, 3, 2, 3, 2, 2]
    private static let bodyC: [UInt32] = [0xd3dd6a, 0xf29a3e, 0x8e6cc4, 0xe9584a]

    private var clock = Clock(), sparks = Sparks()
    private var W = 0.0, H = 0.0
    private var parts: [Part] = [], next = [0, 0, 0, 0, 0, 0, 0], slotWig = [Double](repeating: 9, count: 8)
    private var body = 0, bodyIn = 1.0, bodyOut = -1.0, squash = N2.Spring(), lean = N2.Spring(), off = CGPoint.zero, bodyId: Int?, grab = CGPoint.zero
    private var lastDx = 0.0, flips = 0, flipT = 9.0, talk = 9.0, eye: CGPoint?, alive = false, idle = 0.0, dizzy = 9.0

    private var wide: Bool { W > H * 1.15 }
    private var pad: Bool { N2.pad(W, H) }
    private var k: Double { wide ? min(W * 0.2, H * 0.3, 200) : min(W * 0.36, H * 0.19, 200) }                 // 몸 키의 반
    private var counterY: Double { wide ? H * 0.86 : H * (pad ? 0.6 : 0.61) }
    private var center: CGPoint { CGPoint(x: W / 2 + off.x, y: counterY - k * 1.06 + off.y) }
    private var ts: Double { wide ? clamp(H * 0.86 / 4.2, 64, 110) : clamp((W - 16) / (pad ? 8.4 : 4.2), 70, 112) }
    private func slot(_ i: Int) -> CGPoint {
        let t = ts
        if wide { let x = i < 4 ? max(t * 0.62 + 10, W / 2 - k * 1.5 - t * 1.0) : min(W - t * 0.62 - 10, W / 2 + k * 1.5 + t * 1.0); return CGPoint(x: x, y: H * 0.14 + t * 0.5 + Double(i % 4) * (H * 0.84 - t) / 3) }
        if pad { return CGPoint(x: W / 2 + (Double(i) - 3.5) * t * 1.06, y: counterY + (H - counterY) * 0.42) }
        return CGPoint(x: W / 2 + (Double(i % 4) - 1.5) * t * 1.04, y: counterY + (H - counterY) * (i < 4 ? 0.32 : 0.72))
    }
    /// 몸 모양 안인가(넉넉히). p는 몸 가운데 기준 k 단위
    private func inside(_ ux: Double, _ uy: Double, grow: Double = 1.3) -> Bool {
        func e(_ cx: Double, _ cy: Double, _ rx: Double, _ ry: Double) -> Bool { pow((ux - cx) / (rx * grow), 2) + pow((uy - cy) / (ry * grow), 2) < 1 }
        switch body {
        case 0: return e(0, 0.3, 0.74, 0.7) || e(0, -0.45, 0.46, 0.55)
        case 1: return e(0, 0.12, 0.98, 0.82)
        case 2: return e(0.04, 0.1, 0.6, 0.92)
        default: return e(0, 0.1, 0.9, 0.86)
        }
    }
    private func say(_ n: Int = 3) {
        talk = 0
        guard parts.contains(where: { $0.on && $0.cat == 2 }) else { S.glass(PENTA[[6, 2, 4, 7][body]], 0.3); return }
        let base = [330.0, 147, 220, 262][body]
        for j in 0..<n { DispatchQueue.main.asyncAfter(deadline: .now() + Double(j) * 0.16) { S.boing(base * [1, 1.25, 1.12, 1.5, 0.9][Int.random(in: 0...4)], 0.55) } }
    }
    private func shed() {
        guard parts.contains(where: { $0.on }) else { return }
        let c = center
        for i in parts.indices where parts[i].on {
            parts[i].on = false; parts[i].fall = 0; parts[i].x = c.x + parts[i].ux * k; parts[i].y = c.y + parts[i].uy * k
            parts[i].vx = parts[i].ux * 420 + Double.random(in: -160...160); parts[i].vy = -260 - Double.random(in: 0...260); parts[i].vr = Double.random(in: -9...9)
        }
        alive = false; dizzy = 0; flips = 0
        S.cymbal(0.25); S.boing(PENTA[6], 0.6); Haptic.buzz(12)
        for j in 0..<5 { DispatchQueue.main.asyncAfter(deadline: .now() + 0.05 * Double(j)) { S.pop() } }
    }
    private func demoFace() {
        let f: [(Int, Int, Double, Double)] = N2.demo == 2 ? [(0, 1, -0.3, -0.5), (0, 0, 0.5, 0.2), (0, 2, 0.0, 0.62), (6, 0, 0.1, -0.75), (2, 2, -0.35, 0.25), (1, 1, 0.35, -0.25), (4, 2, -0.7, -0.4), (5, 0, 0.95, 0.3), (3, 0, -0.95, 0.2)]
            : [(0, 0, -0.26, -0.12), (0, 0, 0.26, -0.12), (1, 0, 0, 0.2), (2, 0, 0, 0.56), (4, 0, 0, -1.02), (5, 0, -0.8, 0.3), (5, 1, 0.8, 0.3), (6, 0, -0.34, 1.0), (6, 1, 0.34, 1.0), (3, 0, -0.52, -0.3), (3, 0, 0.52, -0.3)]
        parts = f.map { Part(cat: $0.0, v: $0.1, ux: $0.2, uy: $0.3, flip: $0.2 < 0 ? -1 : 1, on: true) }
        if N2.demo == 2 { body = 1 }; if N2.demo == 3 { body = 2; shed(); for i in parts.indices { parts[i].fall = 0.01 } }
        alive = true; talk = 0
    }

    func tick(_ date: Date, _ size: CGSize) {
        let first = W == 0
        W = size.width; H = size.height
        if first, N2.demo > 0, N2.demo < 90 { demoFace() }
        let dt = clock.step(date); sparks.tick(dt)
        talk += dt; flipT += dt; idle += dt; dizzy += dt
        for i in 0..<8 { slotWig[i] += dt }
        squash.step(dt, k: 260, d: 11); lean.step(dt, k: 150, d: 8)
        bodyIn = min(1, bodyIn + dt * 2.6)
        if bodyOut >= 0 { bodyOut += dt * 3.2; if bodyOut >= 1 { bodyOut = -1; body = (body + 1) % 4; bodyIn = 0; S.boing(PENTA[[5, 1, 3, 4][body]], 0.6) } }
        if bodyId == nil { off.x += -off.x * min(1, dt * 9); off.y += -off.y * min(1, dt * 9) }
        if flipT > 0.5 { flips = 0 }
        let c = center, floor = counterY - 6
        for i in parts.indices {
            parts[i].pop += dt
            if parts[i].fall >= 0 {                                     // 떨어져 구르다 사라진다
                parts[i].fall += dt; parts[i].vy += 1500 * dt
                parts[i].x += parts[i].vx * dt; parts[i].y += parts[i].vy * dt; parts[i].rot += parts[i].vr * dt
                if parts[i].y > floor, parts[i].vy > 0 { parts[i].y = floor; if parts[i].vy > 200 { S.wood(PENTA[Int(parts[i].seed) % 10], 0.2) }; parts[i].vy *= -0.42; parts[i].vx *= 0.7; parts[i].vr *= 0.6 }
            } else if parts[i].home >= 0 {                              // 그릇으로 돌아간다
                parts[i].home += dt * 4; let s = slot(parts[i].cat)
                parts[i].x += (s.x - parts[i].x) * min(1, dt * 12); parts[i].y += (s.y - parts[i].y) * min(1, dt * 12)
            } else if parts[i].on { parts[i].x = c.x + parts[i].ux * k; parts[i].y = c.y + parts[i].uy * k }
        }
        parts.removeAll { $0.fall > 1.7 || $0.home > 1 }
        let face = parts.contains { $0.on && $0.cat == 0 } && parts.contains { $0.on && $0.cat == 2 }
        if face, !alive { alive = true; squash.v = -7; Cheer.win(&sparks, c.x, c.y - k); DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in self?.say(3) } }
        if idle > 6, !parts.contains(where: { $0.on }) { idle = 2; slotWig[Int.random(in: 0..<3)] = 0; S.glass(PENTA[6], 0.2) }
    }

    // MARK: 그림

    private func bodyArt(_ g: GraphicsContext, _ b: Int, _ k: Double, _ T: Double) {
        let d = Pen(g: g, k: k), hex = Self.bodyC[b], c = Color(hex: hex), dk = shade(hex, -0.12), lt = shade(hex, 0.22), leaf = Color(hex: 0x5aa86a)
        switch b {
        case 0:                                                         // 배
            d.l([(0.02, -0.95), (0.1, -1.28)], Color(hex: 0x8a6238), 0.08); d.e(0.3, -1.2, 0.26, 0.12, leaf, -0.5)
            d.e(0, 0.3, 0.76, 0.72, dk); d.e(0, -0.42, 0.47, 0.58, c); d.e(-0.03, 0.26, 0.74, 0.7, c)
            d.e(-0.3, -0.5, 0.11, 0.26, lt, 0.2); for (x, y) in [(0.3, 0.5), (0.42, 0.3), (0.2, 0.72), (-0.45, 0.6)] { d.e(x, y, 0.025, 0.025, shade(hex, -0.25)) }
        case 1:                                                         // 호박
            d.r(-0.1, -0.98, 0.2, 0.34, 0.07, Color(hex: 0x5aa86a)); d.l([(0.1, -0.86), (0.4, -0.98), (0.5, -0.8)], leaf, 0.05)
            d.e(0, 0.12, 1.0, 0.84, dk); for x in [-0.56, 0.56] { d.e(x, 0.12, 0.44, 0.8, c) }; d.e(0, 0.12, 0.5, 0.84, lt); d.e(-0.6, -0.2, 0.1, 0.3, lt, 0.3)
        case 2:                                                         // 가지
            d.e(0.06, 0.12, 0.62, 0.94, dk); d.e(0.02, 0.1, 0.6, 0.92, c); d.e(-0.26, -0.1, 0.1, 0.4, lt, 0.1)
            for a in [-1.0, -0.5, 0.0, 0.5, 1.0] { d.p([(-0.12 + a * 0.26, -0.84), (0.12 + a * 0.26, -0.84), (a * 0.5, -0.36 - (1 - abs(a)) * 0.08)], leaf) }
            d.e(0.02, -0.84, 0.46, 0.14, leaf); d.l([(0.02, -0.86), (0.1, -1.16)], Color(hex: 0x4a8f5a), 0.1)
        default:                                                        // 토마토
            d.e(0, 0.1, 0.92, 0.88, dk); d.e(-0.02, 0.08, 0.9, 0.86, c); d.e(-0.4, -0.3, 0.14, 0.26, lt, 0.5)
            for j in 0..<5 { let a = Double(j) * TAU / 5 - .pi / 2; d.p([(cos(a - 0.35) * 0.1, -0.74 + sin(a - 0.35) * 0.06), (cos(a) * 0.5, -0.74 + sin(a) * 0.2 + 0.04), (cos(a + 0.35) * 0.1, -0.74 + sin(a + 0.35) * 0.06)], leaf) }
            d.l([(0, -0.76), (0.04, -0.98)], Color(hex: 0x4a8f5a), 0.08)
        }
    }

    /// 조각 하나. u는 조각 크기 단위, 원점은 조각 가운데
    private func partArt(_ g0: GraphicsContext, _ p: Part, _ u: Double, _ T: Double, look: CGPoint, talk: Double, wave: Double) {
        var g = g0; g.scaleBy(x: p.flip, y: 1)
        let d = Pen(g: g, k: u), lk = CGPoint(x: look.x * p.flip, y: look.y)
        switch (p.cat, p.v) {
        case (0, 0): N2.eye(g, 0, 0, u, look: lk, blink: N2.blink(T, p.seed))
        case (0, 1):
            for a in [-0.6, 0.0, 0.6] { d.l([(sin(a) * 0.8, -cos(a) * 0.95), (sin(a) * 1.15, -cos(a) * 1.35)], .ink, 0.1) }
            d.e(0, 0, 0.9, 1.08, .white); var c = g; c.clip(to: ellipsePath(0, 0, 0.9 * u, 1.08 * u)); let e = Pen(g: c, k: u)
            e.e(lk.x * 0.3, lk.y * 0.3, 0.52, 0.56, .sky); e.e(lk.x * 0.34, lk.y * 0.34, 0.26, 0.28, .ink); e.e(lk.x * 0.3 - 0.16, lk.y * 0.3 - 0.2, 0.13, 0.13, .white)
            let cl = N2.blink(T, p.seed); if cl > 0.02 { e.r(-1, -1.1, 2, 2.2 * cl, 0, Color(hex: 0xf5aab6)) }
        case (0, _): N2.eye(g, 0, 0, u, look: CGPoint(x: lk.x, y: max(lk.y, 0.3)), blink: max(0.46, N2.blink(T, p.seed))); d.l([(-1.0, -0.08), (1.0, -0.08)], Color(hex: 0x9a7fd0), 0.12)
        case (1, 0): d.e(0, 0, 0.72, 0.72, .coral); d.e(-0.22, -0.26, 0.2, 0.15, .white.opacity(0.6))
        case (1, 1): d.p([(-0.5, -0.36), (1.25, 0.1), (-0.5, 0.42)], Color(hex: 0xf28a3a)); d.e(-0.5, 0.03, 0.2, 0.39, Color(hex: 0xf28a3a)); for x in [-0.1, 0.3, 0.7] { d.l([(x, -0.16 + x * 0.1), (x + 0.06, 0.06)], Color(hex: 0xd96f28), 0.06) }
        case (1, _): d.e(0, 0, 0.8, 0.6, Color(hex: 0xf5aab6)); for s in [-1.0, 1.0] { d.e(s * 0.3, 0, 0.14, 0.2, Color(hex: 0xc9657a)) }
        case (2, 0):
            let o = 0.5 + talk * 0.5
            var m = Path(); m.move(to: CGPoint(x: -1.3 * u, y: -0.3 * u)); m.addQuadCurve(to: CGPoint(x: 1.3 * u, y: -0.3 * u), control: CGPoint(x: 0, y: -0.1 * u)); m.addQuadCurve(to: CGPoint(x: -1.3 * u, y: -0.3 * u), control: CGPoint(x: 0, y: (0.6 + o * 1.4) * u))
            g.fill(m, with: .color(Color(hex: 0x7a3440))); var c = g; c.clip(to: m); Pen(g: c, k: u).r(-0.9, -0.3, 1.8, 0.3, 0.08, .white); Pen(g: c, k: u).e(0, 0.5 + o * 0.5, 0.6, 0.36, Color(hex: 0xe9867a))
        case (2, 1):
            for s in [-1.0, 1.0] { d.e(s * 0.42, -0.18, 0.56, 0.4, .coral, s * 0.3) }; d.e(0, 0.24, 0.84, 0.46, .coral); d.e(0, 0.06, 0.4 + talk * 0.1, 0.12 + talk * 0.34, Color(hex: 0x7a3440))
        case (2, _):
            d.l([(-1.1, -0.2), (-0.6, 0.2), (0.6, 0.2), (1.1, -0.2)], .ink, 0.16)
            d.r(-0.3, 0.14, 0.6, 0.55 + talk * 0.4 + sin(T * 5 + p.seed) * 0.06, 0.28, Color(hex: 0xe9867a)); d.l([(0, 0.26), (0, 0.5 + talk * 0.3)], Color(hex: 0xc9657a), 0.06)
        case (3, 0): d.e(0.2, 0, 0.7, 0.9, Color(hex: 0xf2c9a8)); d.e(0.3, 0.02, 0.36, 0.52, Color(hex: 0xe9a98a)); d.e(0.2, 0.1, 0.16, 0.26, Color(hex: 0xf2c9a8))
        case (3, _): let w = sin(T * 3 + p.seed) * 0.08; d.p([(-0.3, 0.5), (-0.2, -0.5), (1.5, -1.0 + w), (0.6, 0.3)], Color(hex: 0x9bd8b4)); d.p([(0, 0.2), (0.05, -0.3), (1.0, -0.66 + w), (0.5, 0.1)], Color(hex: 0xf5aab6))
        case (4, 0):
            d.p([(-0.95, 0.6), (0.95, 0.6), (0, -1.5)], .sky); var c = g; c.clip(to: d.path([(-0.95, 0.6), (0.95, 0.6), (0, -1.5)]))
            for j in 0..<4 { Pen(g: c, k: u).l([(-1.2, 0.5 - Double(j) * 0.55), (1.2, 0.0 - Double(j) * 0.55)], .mustard, 0.16) }
            d.r(-1.05, 0.46, 2.1, 0.26, 0.13, .coral); d.e(sin(T * 4 + p.seed) * 0.1 * (1 + wave * 2), -1.56, 0.3, 0.3, .coral)
        case (4, 1): d.r(-1.35, 0.3, 2.7, 0.26, 0.13, .ink); d.r(-0.8, -1.1, 1.6, 1.5, 0.14, .ink); d.r(-0.8, 0.0, 1.6, 0.3, 0.02, .coral); d.r(-0.62, -0.95, 0.2, 0.8, 0.1, .white.opacity(0.18))
        case (4, _):
            d.p([(-1.0, 0.5), (-1.1, -0.7), (-0.5, -0.1), (0, -0.9), (0.5, -0.1), (1.1, -0.7), (1.0, 0.5)], .mustard); d.r(-1.0, 0.3, 2.0, 0.3, 0.1, Color(hex: 0xd9a82a))
            for (x, c) in [(-0.55, Color.coral), (0.0, .sky), (0.55, .sage)] { d.e(x, 0.44, 0.13, 0.13, c) }; for x in [-1.1, 0.0, 1.1] { d.e(x, x == 0 ? -0.92 : -0.72, 0.13, 0.13, .coral) }
        case (5, let v):
            let a = -0.5 - wave * 0.9 + sin(T * (wave > 0 ? 13 : 2) + p.seed) * (0.1 + wave * 0.35)
            let ex = cos(a) * 1.5, ey = sin(a) * 1.5, hx = ex + cos(a - 0.5) * 1.3, hy = ey + sin(a - 0.5) * 1.3
            d.l([(-0.2, 0), (ex, ey), (hx, hy)], Color(hex: 0xfbf3e2), 0.42); d.e(-0.2, 0, 0.3, 0.3, Color(hex: 0xe6dcc6))
            d.e(hx, hy, 0.46, 0.46, v == 0 ? .mustard : Color(hex: 0xfbf3e2)); d.e(hx - 0.3, hy - 0.4, 0.17, 0.24, v == 0 ? .mustard : Color(hex: 0xfbf3e2), -0.5)
            if v == 1 { d.l([(hx, hy), (hx + 0.2, hy - 1.7)], Color(hex: 0x5aa86a), 0.1); for j in 0..<5 { let b = Double(j) * TAU / 5 + T; d.e(hx + 0.2 + cos(b) * 0.3, hy - 1.7 + sin(b) * 0.3, 0.24, 0.24, .coral) }; d.e(hx + 0.2, hy - 1.7, 0.18, 0.18, .mustard) }
        case (6, 0):
            let tap = d.turned(-0.5, 0.4, -abs(sin(T * 3 + p.seed)) * (0.12 + wave * 0.4))
            tap.r(0, -0.9, 0.8, 0.9, 0.2, .coral); tap.r(0.1, -0.46, 1.9, 0.5, 0.25, .coral); tap.r(0, -0.06, 2.0, 0.2, 0.1, Color(hex: 0xfbf3e2)); tap.e(1.6, -0.2, 0.3, 0.2, Color(hex: 0xfbf3e2)); for x in [0.75, 1.05] { tap.l([(x, -0.44), (x + 0.1, -0.2)], Color(hex: 0xfbf3e2), 0.07) }
        default:
            let tap = d.turned(-0.4, 0.5, -abs(sin(T * 3 + p.seed)) * (0.12 + wave * 0.4))
            tap.r(-0.1, -1.4, 0.9, 1.5, 0.2, .mustard); tap.r(0, -0.5, 1.7, 0.62, 0.3, .mustard); tap.r(-0.1, 0.02, 1.85, 0.2, 0.1, Color(hex: 0xd9a82a)); tap.r(-0.16, -1.46, 1.02, 0.24, 0.1, Color(hex: 0xf7d968))
        }
    }
    private func unit(_ cat: Int) -> Double { k * [0.2, 0.2, 0.2, 0.2, 0.3, 0.2, 0.18][cat] }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        let T = clock.T, k = k, cy = counterY, t = ts
        // 부엌: 타일 벽, 창문, 선반, 나무 조리대
        Backdrops.room(ctx, W, H, wall: 0xe6f1ee, floor: 0xe2bf8c, floorY: cy / H)
        let tile = 46.0
        for j in 0..<Int((W + BLEED * 2) / tile) + 1 { ctx.fill(Path(CGRect(x: -BLEED + Double(j) * tile, y: -BLEED, width: 2.5, height: cy + BLEED)), with: .color(.white.opacity(0.55))) }
        for j in 0..<Int((cy + BLEED) / tile) + 1 { ctx.fill(Path(CGRect(x: -BLEED, y: cy - Double(j) * tile, width: W + BLEED * 2, height: 2.5)), with: .color(.white.opacity(0.55))) }
        let wr = wide ? CGRect(x: W * 0.5 - k * 1.1, y: H * 0.1, width: k * 2.2, height: cy - H * 0.1 - k * 0.5) : CGRect(x: W * 0.5 - min(W * 0.36, k * 1.4), y: H * 0.1, width: min(W * 0.72, k * 2.8), height: cy - H * 0.1 - k * 0.7)
        N2.plank(ctx, wr.insetBy(dx: -9, dy: -9), rad: 14, 0xfbf6ec, thick: 4, grain: 0)
        ctx.fill(Path(roundedRect: wr, cornerRadius: 8), with: .linearGradient(Gradient(colors: [Color(hex: 0xbfe3f2), Color(hex: 0xe9f6f2)]), startPoint: CGPoint(x: 0, y: wr.minY), endPoint: CGPoint(x: 0, y: wr.maxY)))
        var wc = ctx; wc.clip(to: Path(roundedRect: wr, cornerRadius: 8))
        wc.fill(ellipsePath(wr.minX + wr.width * 0.2, wr.maxY + 10, wr.width * 0.6, wr.height * 0.3), with: .color(Color(hex: 0xa9dba6))); wc.fill(ellipsePath(wr.maxX - wr.width * 0.15, wr.maxY + 14, wr.width * 0.6, wr.height * 0.36), with: .color(Color(hex: 0x8fd09a)))
        wc.fill(ellipsePath(wr.maxX - 34, wr.minY + 34, 17, 17), with: .color(Color(hex: 0xf7d354)))
        for q in [(-14.0, 0.0, 12.0), (0, -6, 16), (16, 0, 12)] { wc.fill(ellipsePath(wr.minX + (T * 6).truncatingRemainder(dividingBy: wr.width + 80) - 40 + q.0, wr.minY + wr.height * 0.3 + q.1, q.2, q.2 * 0.75), with: .color(.white)) }
        ctx.fill(Path(CGRect(x: wr.midX - 4, y: wr.minY, width: 8, height: wr.height)), with: .color(Color(hex: 0xfbf6ec)))
        if pad || wide {                                                // 벽 선반의 화분과 병
            for sx in wide ? [W * 0.5 - k * 1.1 - 9 - min(170, W * 0.14), W * 0.5 + k * 1.1 + 9 + 14] : [W * 0.04, W * 0.82] {
                let r = CGRect(x: sx, y: H * (wide ? 0.34 : 0.3), width: min(150, W * 0.14), height: 12); guard r.minX > 4, r.maxX < W - 4, wide ? true : pad else { continue }
                N2.plank(ctx, r, rad: 5, 0xddb987, thick: 4, grain: 0)
                ctx.thing(.cactus, r.minX + r.width * 0.3, r.minY, k: 17, t: T, shadow: false); ctx.thing(.flower, r.minX + r.width * 0.72, r.minY, k: 15, t: T, shadow: false)
            }
        }
        ctx.fill(Path(CGRect(x: -BLEED, y: cy - 10, width: W + BLEED * 2, height: 16)), with: .color(Color(hex: 0xf0d3a2)))
        ctx.fill(Path(CGRect(x: -BLEED, y: cy + 6, width: W + BLEED * 2, height: 5)), with: .color(Color(hex: 0xb58a58, opacity: 0.5)))
        // 조각 그릇들
        for i in 0..<8 {
            let s = slot(i), wig = N2.wob(slotWig[i], 0.5, 22)
            var g = ctx; g.translateBy(x: s.x, y: s.y)
            g.volume(CGRect(x: -t / 2, y: -t / 2, width: t, height: t)) { l in
                l.fill(ellipsePath(0, t * 0.06, t * 0.48, t * 0.44), with: .color(Color(hex: 0xc99a62))); l.fill(ellipsePath(0, 0, t * 0.48, t * 0.44), with: .color(Color(hex: 0xf3e2c0))); l.fill(ellipsePath(0, t * 0.03, t * 0.4, t * 0.35), with: .color(Color(hex: 0xe6cfa4)))
            }
            g.translateBy(x: 0, y: -abs(sin(T * 1.7 + Double(i))) * 2.5 - abs(wig) * 10); g.rotate(by: .radians(wig * 0.25))
            if i < 7 {
                let u = t * [0.2, 0.2, 0.17, 0.2, 0.16, 0.13, 0.15][i]
                if i == 5 { g.translateBy(x: -u * 1.2, y: u * 1.0) }; if i == 6 { g.translateBy(x: -u * 0.5, y: u * 0.5) }; if i == 4 { g.translateBy(x: 0, y: u * 0.5) }
                g.volume(CGRect(x: -t / 2, y: -t / 2, width: t, height: t)) { l in partArt(l, Part(cat: i, v: next[i], seed: Double(i)), u, T, look: N2.look(s, eye, reach: 260), talk: 0, wave: 0) }
            } else {                                                    // 몸 바꾸기: 다음 몸이 담긴 바구니
                g.translateBy(x: 0, y: t * 0.02); g.volume(CGRect(x: -t / 2, y: -t / 2, width: t, height: t)) { l in bodyArt(l, (body + 1) % 4, t * 0.27, T) }
                for q in 0..<2 { let a = T * 2 + Double(q) * .pi; Pen(g: g, k: 5).star(cos(a) * t * 0.085, -t * 0.34 + sin(a) * 1.2, 1, Color(hex: 0xf5c93a), a) }
            }
        }
        // 몸
        let c = center, enter = N2.back(bodyIn), out = max(0, bodyOut)
        let bx = c.x + out * out * (W * 0.5 + k * 1.2), sq = squash.x * 0.05 + sin(T * 1.8) * 0.008, dz = N2.wob(dizzy, 0.9, 16) * 0.14
        N2.shadow(ctx, bx, cy - 3, k * 0.8 * enter, 0.16)
        ctx.fill(ellipsePath(W / 2, cy - 2, k * 1.0, k * 0.16), with: .color(Color(hex: 0xc99a62))); ctx.fill(ellipsePath(W / 2, cy - 7, k * 1.0, k * 0.16), with: .color(Color(hex: 0xddb987)))
        var g = ctx; g.translateBy(x: bx, y: c.y + k * 1.0); g.rotate(by: .radians(lean.x * 0.18 + dz + out * 1.5)); g.scaleBy(x: (1 - sq) * enter, y: (1 + sq) * enter); g.translateBy(x: 0, y: -k * 1.0)
        g.volume(CGRect(x: -k * 1.1, y: -k * 1.4, width: k * 2.2, height: k * 2.5)) { l in bodyArt(l, body, k, T) }
        let tk = talk < 0.7 ? abs(sin(talk * 14)) : 0, wv = talk < 1.0 ? 1.0 : 0
        let order = parts.indices.filter { parts[$0].on }.sorted { [5, 6, 3, 4, 2, 1, 0].firstIndex(of: parts[$0].cat)! < [5, 6, 3, 4, 2, 1, 0].firstIndex(of: parts[$1].cat)! }
        for i in order {
            let p = parts[i], u = unit(p.cat), e = N2.back(min(1, p.pop / 0.22))
            var pg = g; pg.translateBy(x: p.ux * k, y: p.uy * k); pg.rotate(by: .radians(N2.wob(p.pop, 0.45, 26) * 0.2 + N2.wob(flipT, 0.3, 30) * 0.25 * (flips > 0 ? 1 : 0))); pg.scaleBy(x: e, y: e)
            pg.volume(CGRect(x: -u * 2, y: -u * 2, width: u * 4, height: u * 4)) { l in partArt(l, p, u, T, look: N2.look(CGPoint(x: p.x, y: p.y), dizzy < 1 ? CGPoint(x: p.x + cos(T * 20) * 50, y: p.y + sin(T * 20) * 50) : eye, reach: 200), talk: tk, wave: wv) }
        }
        // 손에 든 것, 떨어지는 것
        for p in parts where !p.on {
            let u = unit(p.cat), fade = p.fall > 1.2 ? max(0, 1 - (p.fall - 1.2) / 0.5) : (p.home >= 0 ? max(0, 1 - p.home) : 1)
            if p.held != nil { N2.shadow(ctx, p.x, p.y + u * 2.6, u * 1.1, 0.12) }
            var pg = ctx; pg.translateBy(x: p.x, y: p.y); pg.rotate(by: .radians(p.rot)); let s = (p.held != nil ? 1.12 : 1) * fade; pg.scaleBy(x: s, y: s)
            pg.volume(CGRect(x: -u * 2, y: -u * 2, width: u * 4, height: u * 4)) { l in partArt(l, p, u, T, look: N2.look(CGPoint(x: p.x, y: p.y), CGPoint(x: c.x, y: c.y), reach: 200), talk: 0, wave: 0) }
        }
        sparks.draw(ctx)
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        eye = phase == .ended ? nil : p; idle = 0
        let c = center, t = ts
        switch phase {
        case .began:
            if let i = parts.indices.reversed().first(where: { parts[$0].on && hypot(parts[$0].x - p.x, parts[$0].y - p.y) < max(30, unit(parts[$0].cat) * 1.5) }) {   // 꽂힌 조각을 다시 뽑는다
                parts[i].on = false; parts[i].held = id; parts[i].x = p.x; parts[i].y = p.y - 26; let q = parts.remove(at: i); parts.append(q)
                S.pop(); S.tick(2); Haptic.buzz(5); squash.v = 3
                return
            }
            for i in 0..<8 where hypot(p.x - slot(i).x, p.y - slot(i).y) < t * 0.54 {
                slotWig[i] = 0; Haptic.buzz(5)
                if i == 7 { if bodyOut < 0, bodyIn >= 1 { bodyOut = 0; S.squish(0.6); S.wood(PENTA[3], 0.5) }; return }                    // 몸 바꾸기
                parts.append(Part(cat: i, v: next[i], x: p.x, y: p.y - 26, held: id)); next[i] = (next[i] + 1) % Self.variants[i]
                S.wood(PENTA[i + 2], 0.5); S.tick(i % 4)
                if parts.count > 26, let j = parts.firstIndex(where: { $0.on }) { parts.remove(at: j) }
                return
            }
            if inside((p.x - c.x) / k, (p.y - c.y) / k, grow: 1.05) {     // 몸: 간지럼, 잡고 흔들기
                bodyId = id; grab = p; lastDx = 0; squash.v = -5; lean.v = (p.x - c.x) / k * 3; Haptic.buzz(6); say(2)
                if !parts.contains(where: { $0.on }) { S.boing(PENTA[[5, 1, 3, 4][body]], 0.5) }
                return
            }
            S.glass(PENTA[clamp(Int(p.x / max(1, W) * 9), 0, 9)], 0.22); Haptic.buzz(3); sparks.add(0, p.x, p.y, vy: -80, life: 0.5, size: 0.6)
        case .moved:
            if let i = parts.firstIndex(where: { $0.held == id }) {
                let nx = p.x, ny = p.y - 26 - unit(parts[i].cat) * 0.8
                parts[i].rot = clamp((nx - parts[i].x) * 0.03, -0.4, 0.4); parts[i].x = nx; parts[i].y = ny
                parts[i].flip = nx < c.x ? -1 : 1
            } else if bodyId == id {
                let dx = p.x - grab.x - off.x
                off = CGPoint(x: clamp(p.x - grab.x, -k * 0.7, k * 0.7), y: clamp(p.y - grab.y, -k * 0.25, k * 0.12)); lean.x = clamp(dx * 0.06, -1.2, 1.2)
                if abs(dx) > 7, dx * lastDx < 0 { flips += 1; flipT = 0; S.tick(flips); S.wood(300 + Double(flips) * 60, 0.25); Haptic.buzz(5); if flips >= 4 { shed() } }   // 빠르게 흔들면 우수수
                if abs(dx) > 7 { lastDx = dx }
            }
        case .ended:
            if bodyId == id { bodyId = nil; lean.v += 2 }
            guard let i = parts.firstIndex(where: { $0.held == id }) else { return }
            parts[i].held = nil; parts[i].rot = 0
            let ux = (parts[i].x - c.x) / k, uy = (parts[i].y - c.y) / k
            if inside(ux, uy), bodyOut < 0 {                               // 뽁! 그 자리에 꽂힌다
                parts[i].on = true; parts[i].ux = ux; parts[i].uy = uy; parts[i].pop = 0; parts[i].flip = ux < -0.04 ? -1 : 1
                squash.v = 6; lean.v += ux * 1.5
                S.pop(); S.knock(.cork, 0.8); S.glass(PENTA[(parts[i].cat + 3) % 10], 0.4); Haptic.buzz(9)
                for j in 0..<6 { let a = Double(j) / 6 * TAU; sparks.add(0, parts[i].x + cos(a) * 14, parts[i].y + sin(a) * 14, vx: cos(a) * 110, vy: sin(a) * 110 - 50, life: 0.5, size: 0.6) }
                if parts[i].cat == 2 { say(2) } else if parts[i].cat == 0 { S.glass(PENTA[8], 0.3) }
            } else { parts[i].home = 0; S.wood(262, 0.25); Haptic.buzz(3) }
        }
    }
}

extension Play {
    static let faces = Play(id: "faces", name: "얼굴 만들기", hint: "눈, 코, 입을 끌어다 붙여요.", make: { FacesPlay() }) { g, t in
        let b = abs(sin(t * 2.2)) * 1.5, d = g.pen(50, 60 - b, k: 26)
        d.l([(0.02, -0.95), (0.1, -1.28)], Color(hex: 0x8a6238), 0.08); d.e(0.3, -1.2, 0.26, 0.12, Color(hex: 0x5aa86a), -0.5)
        d.e(0, -0.42, 0.47, 0.58, Color(hex: 0xd3dd6a)); d.e(0, 0.28, 0.75, 0.7, Color(hex: 0xd3dd6a))
        for s in [-1.0, 1.0] { N2.eye(g, 50 + s * 8, 52 - b + (s > 0 ? -5 : 0), s > 0 ? 6.5 : 5, look: CGPoint(x: cos(t * 1.4), y: sin(t * 1.4) * 0.6), blink: N2.blink(t, s)) }
        d.e(0, 0.2, 0.15, 0.15, .coral)
        var m = Path(); m.move(to: CGPoint(x: 39, y: 71 - b)); m.addQuadCurve(to: CGPoint(x: 61, y: 71 - b), control: CGPoint(x: 50, y: 82 - b + sin(t * 3) * 2)); m.closeSubpath(); g.fill(m, with: .color(Color(hex: 0x7a3440)))
        d.p([(-0.3, -0.86), (0.3, -0.86), (0, -1.5)], .sky); d.e(0, -1.52, 0.1, 0.1, .coral)
        let a = -0.9 + sin(t * 6) * 0.3; d.l([(0.7, 0.2), (0.7 + cos(a) * 0.5, 0.2 + sin(a) * 0.5)], .cream, 0.14); d.e(0.7 + cos(a) * 0.55, 0.2 + sin(a) * 0.55, 0.14, 0.14, .mustard)
        for s in [-1.0, 1.0] { d.r(s * 0.3 - 0.22, 0.9, 0.44, 0.2, 0.1, .coral) }
    }
}
