import SwiftUI

/// 춤추다 얼음: 큰 음악 단추를 누르고 있는 동안 노래가 흐르고 동물 친구 넷이 저마다 다른 춤을 춘다
/// (곰은 흔들흔들, 펭귄은 폴짝, 개구리는 쭉쭉, 병아리는 빙글). 손을 떼면 노래가 박자 중간에 뚝 끊기고
/// 모두 우스운 자세로 얼음! 한 마리는 못 참고 흔들거린다. 얼어 있는 친구를 누르면 간지러워 깔깔 흔들린다.
/// 빠르기 다이얼을 누르면 노래가 느리게·보통·빠르게로 바뀐다.
final class FreezePlay: ToyModel {
    private static let kinds: [K] = [.bear, .penguin, .frog, .chick]
    private static let scale = [1.0, 1.05, 1.3, 1.35]
    private static let tunes: [[Int]] = [[0, 2, 4, 2, 5, 4, 2, -1, 0, 2, 4, 5, 7, 5, 4, -1], [7, 5, 4, 2, 4, 5, 7, -1, 9, 7, 5, 4, 2, 4, 0, -1]]
    private static let speeds: [(dur: Double, ko: String, en: String)] = [(0.34, "느리게", "slow"), (0.25, "보통", "medium"), (0.18, "빠르게", "fast")]

    private var clock = Clock(), sparks = Sparks()
    private var W = 0.0, H = 0.0
    private var u: Double { min(W, H) }
    private var held: Set<Int> = [], frozen = false, freezeT = 9.0
    private var step = 0, acc = 0.0, ph = 0.0, tempo = 1
    private var pose = [0.0, 0.0, 0.0, 0.0], wobbler = 0
    private var tickle = [9.0, 9.0, 9.0, 9.0], hop = [9.0, 9.0, 9.0, 9.0], dialPop = 9.0, pulse = 9.0

    private var playing: Bool { !held.isEmpty }
    private var wide: Bool { W > H * 1.15 }
    private var k: Double { wide ? min(W * 0.1, H * 0.15) : min(W * 0.17, H * 0.1) }
    private func spot(_ i: Int) -> CGPoint {
        wide ? CGPoint(x: W * (0.14 + 0.24 * Double(i)), y: H * 0.6) : CGPoint(x: W * (i % 2 == 0 ? 0.28 : 0.72), y: H * (i < 2 ? 0.4 : 0.66))
    }
    private var button: CGPoint { CGPoint(x: W * 0.5, y: H * (wide ? 0.83 : 0.86)) }
    private var br: Double { max(44, u * 0.13) }
    private var dial: CGPoint { CGPoint(x: W * 0.84, y: H * 0.87) }
    private var dr: Double { max(30, u * 0.08) }

    /// 노래 한 칸(여덟째 박): 가락은 튕기는 소리, 바닥은 북
    private func playStep() {
        let i = step % 16, bar = step / 16 % 4, note = Self.tunes[bar == 2 ? 1 : 0][i]
        if note >= 0 {
            S.pluck(PENTA[note], 0.6)
            sparks.add(5, button.x + Double(i % 3 - 1) * br * 0.7, button.y - br, vx: Double(i % 3 - 1) * 30, vy: -80, life: 1.0, size: 1.2)
        }
        if i % 4 == 0 { S.drum(i % 8 == 0 ? 65 : 98, 0.6); pulse = 0; Haptic.buzz(4) }
        if i % 4 == 2 { S.tick(1) }
        if i == 12, bar == 3 { S.cymbal(0.18) }
        step += 1
    }

    private func freeze() {
        frozen = true; freezeT = 0
        pose = (0..<4).map { _ in Double.random(in: 0.15...0.4) * (Bool.random() ? 1 : -1) }
        wobbler = Int.random(in: 0..<4)
        S.click(true); S.glass(PENTA[9] * 2, 0.5); Haptic.buzz(10)
        for i in 0..<4 { for j in 0..<3 { sparks.add(0, spot(i).x + Double(j - 1) * k * 0.5, spot(i).y - k * 1.9, vy: -50, life: 0.9, c: j == 1 ? .white : .sky, size: 0.7) } }
    }

    func tick(_ date: Date, _ size: CGSize) {
        W = Double(size.width); H = Double(size.height)
        let dt = clock.step(date); sparks.tick(dt)
        freezeT += dt; dialPop += dt; pulse += dt
        for i in 0..<4 { tickle[i] += dt; hop[i] += dt }
        if playing {
            let dur = Self.speeds[tempo].dur
            acc += dt; ph += dt / (dur * 2)
            while acc >= dur { acc -= dur; playStep() }
        }
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        Backdrops.room(ctx, W, H, wall: 0xe8e0f5, floor: 0xf0d9a8, floorY: wide ? 0.42 : 0.26)
        let T = clock.T, k = k, b = ph, f = b - floor(b)
        for i in 0..<4 {                                                 // 무대 위 색 동그라미
            let p = spot(i), lit = playing && Int(b * 2) % 4 == i
            ctx.fill(ellipsePath(p.x, p.y + k * 0.05, k * 1.25, k * 0.36), with: .color((frozen ? Color(hex: 0xcfe9f2) : [Color.coral, .mustard, .sage, .sky][i]).opacity(lit ? 0.75 : 0.4)))
        }
        for i in 0..<4 {
            let p = spot(i), q = k * Self.scale[i]
            var x = 0.0, y = 0.0, rot = 0.0, sx = 1.0, sy = 1.0, a = 0.0, flip = false
            switch i {                                                   // 저마다 다른 춤(얼면 ph가 멈춰 그 자세로 굳는다)
            case 0: rot = sin(b * .pi) * 0.22; x = sin(b * .pi) * k * 0.3
            case 1: y = -abs(sin(b * .pi)) * k * 0.7; a = f
            case 2: sy = 1 + sin(b * TAU) * 0.22; sx = 1 - sin(b * TAU) * 0.15
            default: flip = Int(b) % 2 == 0; y = -abs(sin(b * TAU)) * k * 0.3; rot = sin(b * TAU) * 0.3; a = f
            }
            if frozen {
                rot += pose[i] * min(1, freezeT * 8)
                if i == wobbler { rot += sin(T * 10) * 0.09 }               // 못 참고 흔들흔들
                if tickle[i] < 0.9 { let e = 1 - tickle[i] / 0.9; rot += sin(tickle[i] * 45) * 0.22 * e; sy *= 1 + sin(tickle[i] * 30) * 0.08 * e; a = tickle[i] / 0.9 }
            } else if !playing { y = -abs(sin(T * 1.6 + Double(i))) * k * 0.04 }
            if hop[i] < 0.4 { y -= sin(hop[i] / 0.4 * .pi) * k * 0.5 }
            Backdrops.shadow(ctx, p.x + x, p.y + q * 0.04, q * 0.8)
            var g = ctx
            g.translateBy(x: p.x + x, y: p.y + y); g.rotate(by: .radians(rot))
            g.thing(Self.kinds[i], 0, 0, k: q, t: T, a: a, flip: flip, sx: sx, sy: sy, shadow: false)
        }
        let c = button, r = br, down = playing ? r * 0.1 : 0                // 음악 단추
        if !playing { let w = (T * 0.7).truncatingRemainder(dividingBy: 1); ctx.stroke(ellipsePath(c.x, c.y, r * (1 + w * 0.5), r * (1 + w * 0.5)), with: .color(Color.coral.opacity(0.5 * (1 - w))), lineWidth: 4) }
        ctx.volume(CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2.2)) { l in
            l.fill(ellipsePath(c.x, c.y + r * 0.14, r, r), with: .color(Color(hex: 0xb8442f)))
            let top = r * (1 + (pulse < 0.15 && playing ? 0.04 : 0))
            l.fill(ellipsePath(c.x, c.y + down, top, top), with: .color(playing ? Color(hex: 0xf07a62) : .coral))
            let d = Pen(g: { var n = l; n.translateBy(x: c.x, y: c.y + down); return n }(), k: r)
            d.e(-0.16, 0.3, 0.24, 0.18, .cream, -0.4); d.r(0.02, -0.5, 0.09, 0.82, 0.03, .cream); d.p([(0.02, -0.5), (0.44, -0.3), (0.44, -0.08), (0.11, -0.26)], .cream)
        }
        let dc = dial, q = dr * (dialPop < 0.2 ? 1.15 : 1)                  // 빠르기 다이얼
        ctx.volume(CGRect(x: dc.x - dr, y: dc.y - dr, width: dr * 2, height: dr * 2)) { l in
            l.fill(ellipsePath(dc.x, dc.y, q, q), with: .color(.maple)); l.stroke(ellipsePath(dc.x, dc.y, q, q), with: .color(.beech), lineWidth: 4)
            let d = Pen(g: { var n = l; n.translateBy(x: dc.x, y: dc.y); return n }(), k: q)
            for j in 0..<3 { let an = Double(j - 1) * 0.9; d.e(sin(an) * 0.68, -cos(an) * 0.68, 0.07 + Double(j) * 0.035, 0.07 + Double(j) * 0.035, j == tempo ? .coral : .beech) }
            let n = d.turned(0, 0.1, Double(tempo - 1) * 0.9)
            n.r(-0.05, -0.56, 0.1, 0.6, 0.05, .ink); d.e(0, 0.1, 0.13, 0.13, .ink)
        }
        sparks.draw(ctx)
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        if phase == .ended { if held.remove(id) != nil, held.isEmpty { freeze() }; return }   // 손을 떼면 얼음
        guard phase == .began else { return }
        if hypot(p.x - button.x, p.y - button.y) < br * 1.25 {            // 누르고 있는 동안 노래
            held.insert(id)
            if held.count == 1 { frozen = false; acc = Self.speeds[tempo].dur; S.pop(); Haptic.buzz(8) }
            return
        }
        if hypot(p.x - dial.x, p.y - dial.y) < dr * 1.4 {
            tempo = (tempo + 1) % 3; dialPop = 0; S.click(true); S.wood(PENTA[2 + tempo * 2], 0.6); Haptic.buzz(6)
            Say.it(ko: Self.speeds[tempo].ko, en: Self.speeds[tempo].en)
            return
        }
        for i in 0..<4 where hypot(p.x - spot(i).x, p.y - (spot(i).y - k * 0.8)) < max(46, k * 1.15) {
            if frozen {                                                  // 간질간질
                tickle[i] = 0; S.boing(PENTA[6 + i % 3], 0.5); S.glass(PENTA[8], 0.35); Haptic.buzz(7)
                sparks.hearts(spot(i).x, spot(i).y - k * 2, n: 2)
            } else { hop[i] = 0; S.pop(); Haptic.buzz(5); sparks.add(0, spot(i).x, spot(i).y - k * 2, vy: -90, life: 0.6, c: .mustard) }
            return
        }
        S.tick(Int.random(in: 0...4)); sparks.add(0, p.x, p.y, vy: -90, life: 0.6)
    }
}

extension Play {
    static let freeze = Play(id: "freeze", name: "춤추다 얼음", hint: "단추를 누르면 춤, 떼면 얼음!", make: { FreezePlay() }) { g, t in
        let on = t.truncatingRemainder(dividingBy: 4) < 2.6
        var c = g
        c.translateBy(x: 36, y: 84 - (on ? abs(sin(t * 5)) * 8 : 0)); c.rotate(by: .radians(on ? sin(t * 5) * 0.25 : 0.3))
        c.thing(.chick, 0, 0, k: 20, t: t, a: on ? t.truncatingRemainder(dividingBy: 1) : 0, shadow: false)
        let d = g.pen(72, 84, k: 16)
        d.e(0, -0.5, 0.75, 0.75, on ? Color(hex: 0xf07a62) : .coral); d.e(-0.12, -0.3, 0.2, 0.15, .cream, -0.4); d.r(0.02, -0.95, 0.08, 0.68, 0.03, .cream)
    }
}
