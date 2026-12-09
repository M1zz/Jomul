import SwiftUI

/// 춤추다 얼음: 큰 북을 누르고 있는 동안 노래가 흐르고 동물 친구들이 저마다 다른 춤을 춘다
/// (곰은 흔들흔들, 펭귄은 폴짝, 개구리는 쭉쭉, 병아리는 빙글). 손을 떼면 노래가 박자 중간에 뚝 끊기고
/// 화면이 파랗게 식으며 모두 우스운 자세로 얼음! 한 마리는 못 참고 흔들거린다. 얼어 있는 친구를 누르면 간지러워 깔깔 흔들린다.
/// 똑딱이(메트로놈)를 누르면 노래가 느리게·보통·빠르게로 바뀐다.
final class FreezePlay: ToyModel {
    private static let kinds: [K] = [.bear, .penguin, .frog, .chick, .duck, .sheep]
    private static let scale = [1.0, 1.05, 1.3, 1.35, 1.25, 1.05]
    private static let spot: [UInt32] = [0xe8604a, 0xf5c93a, 0x4fb8a0, 0x4fa3dc, 0x9a7fd0, 0xf28a3a]
    private static let tunes: [[Int]] = [[0, 2, 4, 2, 5, 4, 2, -1, 0, 2, 4, 5, 7, 5, 4, -1], [7, 5, 4, 2, 4, 5, 7, -1, 9, 7, 5, 4, 2, 4, 0, -1]]
    private static let speeds: [(dur: Double, ko: String, en: String)] = [(0.34, "느리게", "slow"), (0.25, "보통", "medium"), (0.18, "빠르게", "fast")]

    private var clock = Clock(), sparks = Sparks(), taps = QcTaps()
    private var W = 0.0, H = 0.0
    private var u: Double { Qc.unit(W, H) }
    private var held: Set<Int> = [], frozen = false, freezeT = 9.0, cold = 0.0
    private var step = 0, acc = 0.0, ph = 0.0, tempo = 1
    private var pose = [Double](repeating: 0, count: 6), wobbler = 0
    private var tickle = [Double](repeating: 9, count: 6), hop = [Double](repeating: 9, count: 6)
    private var drumS = QcSpring(1), metro = QcSpring(1), pulse = 9.0, weight = QcSpring(0.5)

    private var rolls = Rolls()   // 화면이 돌면 북·똑딱이·친구들이 굴러서 제자리를 찾는다

    private var playing: Bool { !held.isEmpty }
    private var big: Bool { Qc.big(W, H) }
    private var wide: Bool { W > H * 1.15 && !big }
    private var n: Int { big ? 6 : 4 }                                     // 넓은 화면에는 여섯 친구
    private var k: Double { wide ? min(W * 0.1, H * 0.15) : (big ? 78 : min(W * 0.17, H * 0.1)) }
    private var stageTop: Double { H * (wide ? 0.46 : (big ? 0.44 : 0.4)) }                 // 무대 바닥이 시작되는 높이
    private var stageEdge: Double { H * (wide ? 0.7 : (big ? 0.66 : 0.7)) }                 // 무대 앞 모서리
    private var twoRows: Bool { !wide && !big }
    private func spot(_ i: Int) -> CGPoint {
        if twoRows { return CGPoint(x: W * (i % 2 == 0 ? 0.27 : 0.73), y: i < 2 ? stageTop + k * 0.5 : stageEdge - k * 0.3) }
        let gap = min(W * (wide ? 0.2 : 0.155), k * 2.6)
        return CGPoint(x: W / 2 + (Double(i) - Double(n - 1) / 2) * gap, y: (stageTop + stageEdge) / 2 + k * (i % 2 == 0 ? 0.25 : -0.15))
    }
    private var br: Double { clamp(u * 0.15, 46, 84) }
    private var button: CGPoint { CGPoint(x: W * (big ? 0.44 : (wide ? 0.46 : 0.4)), y: stageEdge + (H - stageEdge) * (wide ? 0.56 : 0.54)) }
    private var dr: Double { clamp(u * 0.1, 36, 52) }
    private var dial: CGPoint { CGPoint(x: big ? button.x + br * 2.9 : W * (wide ? 0.72 : 0.8), y: button.y + br * 0.5) }   // 똑딱이 발밑 가운데

    /// 노래 한 칸(여덟째 박): 가락은 튕기는 소리, 바닥은 북
    private func playStep() {
        let i = step % 16, bar = step / 16 % 4, note = Self.tunes[bar == 2 ? 1 : 0][i]
        if note >= 0 {
            S.pluck(PENTA[note], 0.6)
            sparks.add(5, button.x + Double(i % 3 - 1) * br * 0.7, button.y - br, vx: Double(i % 3 - 1) * 30, vy: -80, life: 1.0, size: 1.2)
        }
        if i % 4 == 0 { S.drum(i % 8 == 0 ? 65 : 98, 0.6); pulse = 0; drumS.x = 0.94; Haptic.buzz(4) }
        if i % 4 == 2 { S.tick(1) }
        if i == 12, bar == 3 { S.cymbal(0.18) }
        step += 1
    }

    private func freeze() {
        frozen = true; freezeT = 0
        pose = (0..<6).map { _ in Double.random(in: 0.15...0.4) * (Bool.random() ? 1 : -1) }
        wobbler = Int.random(in: 0..<n)
        S.click(true); S.glass(PENTA[9] * 2, 0.5); S.glass(PENTA[7] * 2, 0.3); Haptic.buzz(10)
        for i in 0..<n { for j in 0..<4 { sparks.add(0, spot(i).x + Double(j - 2) * k * 0.4 + k * 0.2, spot(i).y - k * (1.2 + Double(j % 2) * 0.8), vx: Double(j - 2) * 20, vy: -60, life: 1.0, c: j % 2 == 0 ? .white : Color(hex: 0xbfe6f5), size: 0.7) } }
    }

    func tick(_ date: Date, _ size: CGSize) {
        let first = W == 0
        W = Double(size.width); H = Double(size.height)
        if first, Qc.demo == 1 { ph = 2.3; step = 5 }           // (확인용) 1: 춤추는 중, 2: 얼음
        if first, Qc.demo == 2 { ph = 2.3; freeze(); cold = 1; freezeT = 0.5; tickle[1] = 0.2 }
        let dt = clock.step(date); sparks.tick(dt); taps.tick(dt)
        rolls.track(size, dt, [button, CGPoint(x: dial.x, y: dial.y - dr * 1.25)] + (0..<n).map { CGPoint(x: spot($0).x, y: spot($0).y - k * 0.6) }, r: br)
        freezeT += dt; pulse += dt
        for i in 0..<6 { tickle[i] += dt; hop[i] += dt }
        let on = playing || Qc.demo == 1
        cold += ((frozen ? 1 : 0) - cold) * min(1, dt * 5)
        drumS.step(on ? 0.96 : 1, dt, k: 320, c: 12); metro.step(1, dt, k: 300, c: 12); weight.step(Double(tempo) / 2, dt, k: 120, c: 11)
        if on {
            let dur = Self.speeds[tempo].dur
            if Qc.demo != 1 { acc += dt; ph += dt / (dur * 2) }
            while acc >= dur { acc -= dur; playStep() }
        }
    }

    private func drawDancers(_ ctx: GraphicsContext, _ T: Double) {
        let k = k, b = ph, f = b - floor(b), on = playing || Qc.demo == 1
        let order = (0..<n).sorted { spot($0).y < spot($1).y }
        for i in order {                                                 // 발밑 색 동그라미
            let ctx = rolls.on(ctx, i + 2)
            let p = spot(i), lit = on && Int(b * 2) % n == i, c = frozen ? Color(hex: 0xbfe6f5) : Qc.c(Self.spot[i])
            ctx.fill(ellipsePath(p.x, p.y + k * 0.05, k * 1.25, k * 0.36), with: .color(c.opacity(lit ? 0.85 : 0.5)))
            ctx.stroke(ellipsePath(p.x, p.y + k * 0.05, k * 1.05, k * 0.28), with: .color(.white.opacity(lit ? 0.6 : 0.3)), lineWidth: 2.5)
        }
        for i in order {
            let ctx = rolls.on(ctx, i + 2)
            let p = spot(i), q = k * Self.scale[i]
            var x = 0.0, y = 0.0, rot = 0.0, sx = 1.0, sy = 1.0, a = 0.0, flip = false
            switch i % 4 {                                               // 저마다 다른 춤(얼면 ph가 멈춰 그 자세로 굳는다)
            case 0: rot = sin(b * .pi) * 0.22; x = sin(b * .pi) * k * 0.3; sy = 1 + abs(sin(b * .pi)) * 0.05
            case 1: let up = abs(sin(b * .pi)); y = -up * k * 0.7; a = f; sy = 1 + (up - 0.5) * 0.16; sx = 1 - (up - 0.5) * 0.12
            case 2: sy = 1 + sin(b * TAU) * 0.22; sx = 1 - sin(b * TAU) * 0.15
            default: flip = Int(b) % 2 == 0; y = -abs(sin(b * TAU)) * k * 0.3; rot = sin(b * TAU) * 0.3; a = f
            }
            if i >= 4 { rot = -rot; x = -x }
            if frozen {
                rot += pose[i] * Qc.back(freezeT * 5)
                if i == wobbler { rot += sin(T * 10) * 0.09; x += sin(T * 10) * k * 0.03 }                    // 못 참고 흔들흔들
                if tickle[i] < 0.9 { let e = 1 - tickle[i] / 0.9; rot += sin(tickle[i] * 45) * 0.22 * e; sy *= 1 + sin(tickle[i] * 30) * 0.08 * e; a = tickle[i] / 0.9 }
            } else if !on { y = -abs(sin(T * 1.6 + Double(i))) * k * 0.04; sy = 1 + sin(T * 1.8 + Double(i)) * 0.015 }
            if hop[i] < 0.4 { y -= sin(hop[i] / 0.4 * .pi) * k * 0.5 }
            Qc.contact(ctx, p.x + x, p.y + q * 0.04, q * (0.95 + y / k * 0.4), 0.26)
            var g = ctx
            g.translateBy(x: p.x + x, y: p.y + y); g.rotate(by: .radians(rot))
            g.thing(Self.kinds[i], 0, 0, k: q, t: T, a: a, flip: flip, sx: sx, sy: sy, shadow: false)
            if cold > 0.3 {                                              // 얼음 반짝이
                for j in 0..<3 {
                    let tw = abs(sin(T * 3 + Double(i * 3 + j) * 1.7))
                    Pen(g: g, k: q * 0.13 * tw).star((Double(j) - 1) * 5.2, -7 - Double(j % 2) * 5, 1, .white.opacity(0.9 * cold), T)
                }
            }
        }
    }

    /// 큰 북(누르고 있으면 노래)
    private func drawDrum(_ ctx: GraphicsContext, _ T: Double) {
        let c = button, r = br, on = playing || Qc.demo == 1, s = drumS.x, hit = pulse < 0.12 && on
        Qc.contact(ctx, c.x, c.y + r * 0.62, r * 1.3, 0.3)
        if !on { let w = (T * 0.7).truncatingRemainder(dividingBy: 1); ctx.stroke(ellipsePath(c.x, c.y - r * 0.1, r * (1.05 + w * 0.4), r * 0.62 * (1.05 + w * 0.4)), with: .color(Color(hex: 0xfff3a0, opacity: 0.6 * (1 - w))), lineWidth: 4) }   // 눌러 보라는 물결
        var g = ctx; g.translateBy(x: c.x, y: c.y + r * 0.55); g.scaleBy(x: 2 - s, y: s); g.translateBy(x: 0, y: -r * 0.55)
        g.volume(CGRect(x: -r * 1.1, y: -r, width: r * 2.2, height: r * 1.7)) { l in
            let d = Pen(g: l, k: r)
            var shell = Path()                                           // 북통
            shell.move(to: CGPoint(x: -r, y: -r * 0.1)); shell.addLine(to: CGPoint(x: -r * 0.94, y: r * 0.36))
            shell.addQuadCurve(to: CGPoint(x: r * 0.94, y: r * 0.36), control: CGPoint(x: 0, y: r * 0.86)); shell.addLine(to: CGPoint(x: r, y: -r * 0.1)); shell.closeSubpath()
            l.fill(shell, with: .color(.coral))
            var sg = l; sg.clip(to: shell)
            sg.fill(Path(CGRect(x: r * 0.42, y: -r, width: r, height: r * 2)), with: .color(Color(hex: 0xc94a38)))
            for j in 0..<7 {                                             // 지그재그 줄
                let x0 = -r + Double(j) * r * 2 / 6
                var z = Path(); z.move(to: CGPoint(x: x0, y: r * 0.02)); z.addLine(to: CGPoint(x: x0 + r / 6, y: r * 0.52)); z.addLine(to: CGPoint(x: x0 + r / 3, y: r * 0.02))
                sg.stroke(z, with: .color(Color(hex: 0xfbe7a6)), style: StrokeStyle(lineWidth: max(2.5, r * 0.045), lineCap: .round, lineJoin: .round))
            }
            d.e(0, -0.1, 1.03, 0.64, Color(hex: 0xb58a58)); d.e(0, -0.13, 1.0, 0.61, Color(hex: 0xe6c79c))        // 나무 테
            d.e(0, -0.14, 0.9, 0.53, Color(hex: 0xe6dcc6)); d.e(0, -0.15 + (on ? 0.02 : 0), 0.88, 0.51, hit ? .white : .cream)   // 북 가죽
            if on { d.e(0, -0.12, 0.5 + (hit ? 0.1 : 0), 0.28 + (hit ? 0.06 : 0), Color(hex: 0xe6dcc6, opacity: 0.8)) }
            let nt = d.turned(0, -0.14, -0.08)                           // 음표
            let nc = on ? Color.coral : Color(hex: 0xd9564a)
            nt.e(-0.2, 0.12, 0.17, 0.1, nc, -0.4); nt.r(-0.07, -0.26, 0.06, 0.4, 0.02, nc); nt.e(0.2, 0.06, 0.17, 0.1, nc, -0.4); nt.r(0.33, -0.32, 0.06, 0.4, 0.02, nc); nt.p([(-0.07, -0.26), (0.39, -0.32), (0.39, -0.22), (-0.07, -0.16)], nc)
        }
    }

    /// 똑딱이(빠르기): 추가 박자에 맞춰 흔들리고, 추의 높이와 아래 점 셋이 빠르기를 알려 준다
    private func drawMetro(_ ctx: GraphicsContext, _ T: Double) {
        let c = dial, r = dr * metro.x, on = playing || Qc.demo == 1
        Qc.contact(ctx, c.x, c.y + 2, r * 1.2, 0.3)
        let swing = on ? sin(ph * .pi) * 0.5 : sin(T * (1.4 + Double(tempo) * 0.8)) * (frozen ? 0.0 : 0.16)
        ctx.volume(CGRect(x: c.x - r * 1.2, y: c.y - r * 3, width: r * 2.4, height: r * 3)) { l in
            let d = Pen(g: { var q = l; q.translateBy(x: c.x, y: c.y); return q }(), k: r)
            d.p([(-0.95, 0), (-0.5, -2.5), (0.5, -2.5), (0.95, 0)], Color(hex: 0xb58a58)); d.p([(-0.95, 0), (-0.5, -2.5), (0.22, -2.5), (0.5, 0)], Color(hex: 0xddb987))   // 몸통
            d.p([(-0.55, -0.62), (-0.33, -2.25), (0.33, -2.25), (0.55, -0.62)], Color(hex: 0xfbf6ea))                                                                         // 눈금판
            for j in 0..<5 { let y = -0.9 - Double(j) * 0.3; d.r(-0.12, y, 0.24, 0.035, 0.01, Color(hex: 0xc9b99a)) }
            let rod = d.turned(0, -0.66, swing)
            rod.r(-0.03, -1.6, 0.06, 1.6, 0.02, Color(hex: 0x6b7480))
            let wy = -1.3 + weight.x * 0.85                              // 느리면 추가 위, 빠르면 아래
            rod.p([(-0.2, wy - 0.14), (0.2, wy - 0.14), (0.14, wy + 0.14), (-0.14, wy + 0.14)], Color(hex: 0xe0ac24)); rod.r(-0.2, wy - 0.14, 0.4, 0.08, 0.02, Color(hex: 0xf7cc3e))
            d.r(-1.02, -0.56, 2.04, 0.56, 0.12, Color(hex: 0xa87c4a)); d.r(-1.02, -0.56, 2.04, 0.5, 0.12, Color(hex: 0xc99a62))                                                   // 받침과 빠르기 점
            for j in 0..<3 { let x = Double(j - 1) * 0.56, rr = 0.11 + Double(j) * 0.035; d.e(x, -0.3, rr + 0.04, rr + 0.04, Color(hex: 0x8a6238)); d.e(x, -0.3, rr, rr, j == tempo ? Color(hex: 0xfff3a0) : Color(hex: 0xb58a58)) }
        }
        Qc.glow(ctx, c.x + Double(tempo - 1) * 0.56 * r, c.y - 0.3 * r, r * 0.5, Color(hex: 0xfff3a0), 0.6)
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        let T = clock.T
        Backdrops.plain(ctx, W, H, 0x5b4a8a, floor: 0xd9b07a, floorY: stageTop / H)
        drawDancers(ctx, T)
        if cold > 0.02 { ctx.fill(Path(CGRect(x: -BLEED, y: -BLEED, width: W + BLEED * 2, height: H + BLEED * 2)), with: .color(Color(hex: 0x8fd0ee, opacity: 0.16 * cold))) }   // 얼면 화면이 파랗게 식는다
        taps.draw(ctx)
        drawDrum(rolls.on(ctx, 0), T)
        drawMetro(rolls.on(ctx, 1), T)
        sparks.draw(ctx)
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        if phase == .ended { if held.remove(id) != nil, held.isEmpty { freeze() }; return }   // 손을 떼면 얼음
        guard phase == .began else { return }
        if hypot(p.x - button.x, (p.y - button.y) * 1.15) < br * 1.25 {     // 누르고 있는 동안 노래
            held.insert(id)
            if held.count == 1 { frozen = false; acc = Self.speeds[tempo].dur; drumS.x = 0.88; S.pop(); Haptic.buzz(8) }
            return
        }
        if abs(p.x - dial.x) < max(44, dr * 1.3), p.y < dial.y + 16, p.y > dial.y - dr * 2.9 {
            tempo = (tempo + 1) % 3; metro.x = 1.14; S.click(true); S.wood(PENTA[2 + tempo * 2], 0.6); Haptic.buzz(6)
            Say.it(ko: Self.speeds[tempo].ko, en: Self.speeds[tempo].en)
            return
        }
        for i in 0..<n where hypot(p.x - spot(i).x, p.y - (spot(i).y - k * 0.8)) < max(46, k * 1.15) {
            if frozen {                                                  // 간질간질
                tickle[i] = 0; S.boing(PENTA[6 + i % 3], 0.5); S.glass(PENTA[8], 0.35); Haptic.buzz(7)
                sparks.hearts(spot(i).x, spot(i).y - k * 2, n: 2)
            } else { hop[i] = 0; S.pop(); S.boing(PENTA[3 + i], 0.35); Haptic.buzz(5); sparks.add(0, spot(i).x, spot(i).y - k * 2, vy: -90, life: 0.6, c: .mustard) }
            return
        }
        taps.add(p, Color(hex: 0xfff3a0)); S.tick(Int.random(in: 0...4)); sparks.add(0, p.x, p.y, vy: -90, life: 0.6, c: Color(hex: 0xfff3a0)); Haptic.buzz(3)
    }
}

extension Play {
    static let freeze = Play(id: "freeze", name: "춤추다 얼음", hint: "단추를 누르면 춤, 떼면 얼음!", make: { FreezePlay() }) { g, t in
        let on = t.truncatingRemainder(dividingBy: 4) < 2.6
        g.fill(ellipsePath(34, 85, 20, 5), with: .color((on ? Color.mustard : Color(hex: 0xbfe6f5)).opacity(0.7)))
        var c = g
        c.translateBy(x: 34, y: 84 - (on ? abs(sin(t * 5)) * 8 : 0)); c.rotate(by: .radians(on ? sin(t * 5) * 0.25 : 0.3))
        c.thing(.chick, 0, 0, k: 21, t: t, a: on ? t.truncatingRemainder(dividingBy: 1) : 0, shadow: false)
        if !on { for j in 0..<3 { Pen(g: g, k: 3.5 * abs(sin(t * 3 + Double(j) * 2))).star((14 + Double(j) * 9) / 1, (40 + Double(j % 2) * 10) / 1, 1, .white, t) } }
        let hit = on && (t * 5 / .pi).truncatingRemainder(dividingBy: 1) < 0.25, d = g.pen(74, 86, k: 17 * (hit ? 0.96 : 1))
        d.p([(-1, -0.75), (-0.94, -0.25), (0, 0.0), (0.94, -0.25), (1, -0.75)], .coral); d.p([(0.45, -0.75), (0.45, -0.1), (0.94, -0.25), (1, -0.75)], Color(hex: 0xc94a38))
        for x in [-0.66, 0.0, 0.66] { d.l([(x - 0.3, -0.62), (x, -0.2), (x + 0.3, -0.62)], Color(hex: 0xfbe7a6), 0.07) }
        d.e(0, -0.78, 1.02, 0.5, Color(hex: 0xe6c79c)); d.e(0, -0.8, 0.86, 0.4, hit ? .white : .cream)
        if on { let n = g.pen(74 + sin(t * 3) * 4, 52 - (t * 14).truncatingRemainder(dividingBy: 16), k: 1); n.e(0, 0, 4, 3.2, .ink, -0.4); n.r(2.8, -11, 1.6, 11, 0.5, .ink) }
    }
}
