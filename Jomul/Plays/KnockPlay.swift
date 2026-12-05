import SwiftUI

/// 똑똑 누구세요 — 오두막 안에서 바라본 현관문. 누가 문을 두드리고(손님마다 가락이 다르다) 문 아래 틈으로 발과 꼬리가,
/// 문의 뿌연 유리로 귀 그림자가 비친다. 손잡이를 누르거나 문을 옆으로 밀어 열면 양·늑대·돼지·토끼·곰·병아리가 인사한다.
/// 늑대는 "왁!" 하고는 머쓱하게 웃는다(무섭지 않다). 문을 닫으면 다음 손님이 온다. 닫힌 문을 톡톡 치면 나도 똑똑, 손님이 대답한다.
final class KnockPlay: ToyModel {
    private struct Pose { var hop = 0.0, armL = 0.42, armR = 0.42, mood = 0, sx = 1.0, scale = 1.0, step = 0.0, wag = 0.0, dx = 0.0 }   // mood: 0 평온, 1 활짝, 2 왁!, 3 머쓱
    private static let rhythm: [[Double]] = [[0, 0.36, 0.72], [0, 0.2, 0.4, 0.95, 1.15], [0, 0.55], [0, 0.15, 0.3, 0.45], [0, 0.62, 1.24], [0, 0.13, 0.5, 0.63]]
    private static let pitch: [Double] = [392, 196, 262, 587, 165, 784], force: [Double] = [0.55, 0.9, 0.75, 0.4, 1.0, 0.3]
    private static let looks: [(body: UInt32, dark: UInt32, soft: UInt32, foot: UInt32)] = [
        (0xfbf6ea, 0xe6dccb, 0xf6dcc8, 0x5a4a48), (0x8d98a8, 0x6f7a8c, 0xf4efe6, 0x6f7a8c), (0xf5b0bc, 0xe58fa0, 0xfbd3da, 0xb9788a),
        (0xfbf6f0, 0xe6d8cc, 0xffffff, 0xe6d8cc), (0xb07a4c, 0x8a5c38, 0xecd0a4, 0x8a5c38), (0xf8d04e, 0xe8b93a, 0xfdeea6, 0xf28a3a)]   // 양, 늑대, 돼지, 토끼, 곰, 병아리
    private static let doors: [UInt32] = [0x6fbf9f, 0xe8846a, 0x6fa8dc, 0xe9b84a]
    private var clock = Clock(), sparks = Sparks(), pal = QeFriend(.cat, tint: .sky, scarf: true)
    private var W = 0.0, H = 0.0, started = false
    private var order = [0, 1] + [2, 3, 4, 5].shuffled(), at = 0, round = 0
    private var phase = 0, pt = 0.0, knockT = -0.4, knockN = 0, won = false, poke = 9.0          // phase: 0 오는 중, 1 문밖에서 기다림, 2 인사, 3 돌아감
    private var open = QbSpring(), openTo = 0.0, drag: (id: Int, x0: Double, o0: Double, moved: Bool, knob: Bool)?
    private var kick = 9.0, bellT = 9.0, knobT = 9.0, mine = 9.0, mineAt = CGPoint.zero, creak = 0.0, idle = 0.0, taps = 0

    private var kind: Int { order[at % order.count] }
    private var u: Double { Qe.unit(W, H) }
    private var wide: Bool { Qg.wide(W, H) }
    private var pad: Bool { Qe.pad(W, H) }
    private var floorY: Double { H * 0.8 }
    private var dh: Double { min(H * (wide ? 0.66 : 0.6), 700) }
    private var dw: Double { min(dh * (wide ? 0.56 : 0.5), W * 0.52) }
    private var x0: Double { W / 2 - dw / 2 }                                // 경첩 쪽 가장자리
    private var gap: Double { clamp(dh * 0.075, 22, 40) }
    private var k: Double { dh * 0.225 }                                      // 손님 크기
    private var o: Double { clamp(open.x, 0, 1) }
    private var knob: CGPoint { CGPoint(x: x0 + dw * 0.84 * cos(o * 1.4), y: floorY - gap - (dh - gap) * 0.42) }
    private var palK: Double { clamp(u * 0.085, 28, 44) }
    private var palAt: (x: Double, y: Double) { (wide || pad ? W / 2 + dw / 2 + palK * 2.6 : W - palK * 1.45, H * (wide ? 0.95 : 0.93)) }

    private func knock(_ f: Double, _ v: Double, _ p: CGPoint) {
        kick = 0; bellT = 0; mine = 0; mineAt = p
        S.wood(f, 0.5 + v * 0.4); if v > 0.7 { S.thock() }; Haptic.buzz(3 + v * 5)
    }
    private func greet() {
        phase = 2; pt = 0; won = false; idle = 0; taps = 0
        let x = W / 2, y = floorY - k * 2.2
        switch kind {
        case 0: S.animal(1); for j in 0..<4 { sparks.add(6, x + Double(j) * 20 - 30, y, vx: Double(j) * 20 - 30, vy: -60, life: 1.0, size: 1.2) }
        case 1: S.drum(98, 0.9); S.boing(PENTA[0], 0.7); Haptic.buzz(12); pal.gasp(); sparks.burst(x, y, n: 10, kind: 0, speed: 260, colors: [.white, .mustard])
        case 2: S.animal(3)
        case 3: S.animal(0)
        case 4: S.drum(130, 0.6); S.boing(PENTA[2] * 0.5, 0.5)
        default: for j in 0..<3 { DispatchQueue.main.asyncAfter(deadline: .now() + Double(j) * 0.14) { S.glass(PENTA[8] * 2, 0.45) } }
        }
        if kind != 1 { pal.cheer(); sparks.hearts(x, y - k * 0.6, n: 3) }
    }

    func tick(_ date: Date, _ size: CGSize) {
        W = Double(size.width); H = Double(size.height)
        if !started {
            started = true
            if Qe.demo == 1 { phase = 1; knockT = 0.3; knockN = 1 }                                           // (확인용) 양이 두드리는 중
            if Qe.demo == 2 || Qe.demo == 3 { at = 1; round = 1; phase = 2; open.x = 1; openTo = 1; won = true }   // (확인용) 늑대: 왁! / 머쓱
            if Qe.demo == 4 { at = 2; round = 2; phase = 1; open.x = 0.45; openTo = 0.45 }                     // (확인용) 돼지, 문을 미는 중
        }
        let dt = clock.step(date); sparks.tick(dt); pal.tick(dt)
        kick += dt; bellT += dt; knobT += dt; mine += dt; creak += dt; idle += dt; poke += dt
        if Qe.demo == 1 { kick = min(kick, 0.07); knockT = min(knockT, 0.3) }
        if Qe.demo == 2 { pt = min(pt, 0.4) } else if Qe.demo == 3 { pt = clamp(pt, 1.2, 1.5) } else if Qe.demo == 4 { knockT = -1 }
        if drag?.moved != true { let was = o; open.step(openTo, dt, k: 130, c: 15)
            if was > 0.03, o <= 0.03, openTo == 0 { S.thock(); S.wood(147, 0.4); kick = 0; Haptic.buzz(7) } }                          // 쿵 닫혔다
        pt += dt
        let pat = Self.rhythm[kind], cx = W / 2
        switch phase {
        case 0:                                                           // 발소리가 다가온다
            for s in [0.15, 0.4, 0.65] where pt >= s && pt - dt < s { S.knock(.cork, 0.3 + Self.force[kind] * 0.3) }
            if pt >= 0.85 { phase = 1; pt = 0; knockT = -0.35; knockN = 0 }
        case 1:
            if o > 0.6 { greet() }
            else if o < 0.1, Qe.demo != 4 {
                knockT += dt
                if knockN < pat.count, knockT >= pat[knockN] {
                    if knockN == 0 { pal.gasp() }
                    knock(Self.pitch[kind], Self.force[kind], CGPoint(x: cx + dw * 0.08, y: floorY - k * 1.5)); knockN += 1
                }
                if knockT > pat[pat.count - 1] + 2.8 { knockT = 0; knockN = 0 }
            }
        case 2:
            if kind == 1, pt >= 0.95, pt - dt < 0.95 { S.boing(PENTA[7], 0.4); S.glass(PENTA[5], 0.4); pal.cheer(); sparks.hearts(cx, floorY - k * 2.9, n: 3) }   // 헤헤, 머쓱
            if !won, pt > (kind == 1 ? 1.5 : 0.7) { won = true; Cheer.win(&sparks, cx, floorY - dh * 0.6) }
            if o < 0.05, drag == nil { phase = 3; pt = 0 }
        default:
            if pt > 0.7 { phase = 0; pt = 0; at += 1; round += 1; if at % order.count == 0 { let last = order[order.count - 1]; repeat { order.shuffle() } while order[0] == last } }
        }
        pal.watch(drag != nil ? Double(knob.x) : cx, floorY - k * 1.8, from: palAt.x, palAt.y, k: palK)
    }

    // MARK: 그리기

    private func pose() -> Pose {
        let T = clock.T
        var p = Pose()
        p.wag = sin(T * (phase == 2 ? 9 : 4)) * 0.3
        switch phase {
        case 0: p.dx = (1 - Qe.ease(pt / 0.85)) * dw * 1.25; p.hop = abs(sin(pt * 12.5)) * 0.1; p.step = pt * 12.5
        case 3: p.dx = -Qe.ease(pt / 0.7) * dw * 1.25; p.hop = abs(sin(pt * 12.5)) * 0.1; p.step = pt * 12.5; p.sx = -1
        case 1:
            let since = knockN > 0 ? knockT - Self.rhythm[kind][knockN - 1] : 9
            p.hop = pow(max(0, sin(T * 2.3)), 4) * 0.22; p.armR = since < 0.15 ? 2.4 : 1.2; p.step = knockN >= Self.rhythm[kind].count ? T * 7 : 0
        default:
            let again = poke < 0.8 ? abs(sin(poke * 10)) * (1 - poke / 0.8) * 0.3 : 0
            switch kind {
            case 1:
                if pt < 0.95 { p.mood = 2; p.scale = 0.9 + 0.2 * Qe.back(pt / 0.16); p.armL = 2.5; p.armR = 2.5; p.hop = 0.1 }
                else { p.mood = 3; p.scale = 1 + 0.1 * (1 - Qe.ease((pt - 0.95) / 0.3)); p.armR = 2.75 + sin(T * 9) * 0.12; p.hop = abs(sin((pt - 0.95) * 6)) * exp(-(pt - 0.95) * 2) * 0.12 }
            case 2: p.mood = pt < 1.4 ? 1 : 0; p.sx = pt < 0.75 ? cos(pt / 0.75 * TAU) : 1; p.hop = pt < 0.75 ? sin(pt / 0.75 * .pi) * 0.45 : 0
            case 3: p.mood = pt < 1.6 ? 1 : 0; p.hop = pt < 1.2 ? abs(sin(pt * 7.85)) * 0.5 * (1 - pt / 1.4) : 0; p.armL = 1.8; p.armR = 1.8
            case 4: p.mood = pt < 1.6 ? 1 : 0; p.armR = 2.3 + sin(T * 10) * 0.35 * (pt < 2 ? 1 : 0.15); p.hop = abs(sin(pt * 6)) * exp(-pt * 2) * 0.2
            case 5: p.mood = pt < 1.6 ? 1 : 0; p.armL = 1.4 + sin(T * 24) * 0.7 * (pt < 1.4 ? 1 : 0); p.armR = p.armL; p.hop = pt < 1.4 ? abs(sin(pt * 11)) * 0.25 : 0
            default: p.mood = pt < 1.6 ? 1 : 0; p.hop = abs(sin(pt * 8)) * exp(-pt * 1.3) * 0.42; p.armR = 2.2
            }
            p.hop += again; if again > 0 { p.mood = max(p.mood, 1) }
        }
        return p
    }

    /// 손님 한 명: 발밑 (x, y), 크기 k
    private func guest(_ ctx: GraphicsContext, _ kd: Int, _ x: Double, _ y: Double, _ k: Double, _ p: Pose) {
        let c = Self.looks[kd], B = Qb.c(c.body), D = Qb.c(c.dark), N = Qb.c(c.soft), F = Qb.c(c.foot), T = clock.T, pink = Color(hex: 0xf2a8b8), nose = Color(hex: 0x4a3a2e)
        Qe.shadow(ctx, x + p.dx, y + k * 0.04, k * (0.95 - p.hop * 0.6), o: 0.12)
        var g = ctx; g.translateBy(x: x + p.dx, y: y - p.hop * k); g.scaleBy(x: p.sx * p.scale, y: p.scale * (1 + sin(T * 1.9) * 0.008))
        g.volume(CGRect(x: -k * 1.6, y: -k * 3.6, width: k * 3.2, height: k * 3.6)) { l in
            let d = Pen(g: l, k: k)
            if kd == 1 { let t = d.turned(0.5, -0.62, 0.5 + p.wag); t.e(0.42, 0.16, 0.5, 0.26, D, 0.5); t.e(0.74, 0.38, 0.24, 0.17, N, 0.5) }                      // 늑대 꼬리: 문틈으로도 보인다
            if kd == 2 { d.l([(0.7, -0.9), (0.95, -1.0), (0.98, -0.78), (0.82, -0.76), (0.86, -0.92)], D, 0.08) }
            if kd == 3 { d.e(0.66, -0.5, 0.2, 0.2, .white) }
            for s in [-1.0, 1.0] {                                        // 발
                let fy = -0.12 - max(0, sin(p.step) * s) * 0.14
                switch kd {
                case 0: d.r(s * 0.36 - 0.13, fy - 0.3, 0.26, 0.42, 0.08, F)
                case 2: d.r(s * 0.38 - 0.17, fy - 0.2, 0.34, 0.32, 0.1, F); d.r(s * 0.38 - 0.02, fy - 0.04, 0.04, 0.16, 0.02, .black.opacity(0.25))
                case 3: d.e(s * 0.44, fy, 0.4, 0.17, B); d.e(s * 0.48, fy + 0.02, 0.2, 0.08, pink)
                case 5: for a in [-0.5, 0.0, 0.5] { d.l([(s * 0.3, fy - 0.18), (s * 0.3 + sin(a) * 0.3, fy + 0.08)], F, 0.09) }
                default: d.e(s * 0.42, fy, 0.33, 0.18, D); d.e(s * 0.42, fy + 0.02, 0.17, 0.09, N)
                }
            }
            for (s, r) in [(-1.0, p.armL), (1.0, p.armR)] { let arm = d.turned(s * 0.62, -1.4, -s * r); arm.e(0, 0.36, 0.2, 0.46, kd == 0 ? N : B); arm.e(0, 0.74, 0.19, 0.17, kd == 0 ? F : D) }
            if kd == 0 { for j in 0..<9 { let a = Double(j) / 9 * TAU; d.e(cos(a) * 0.6, -0.95 + sin(a) * 0.58, 0.3, 0.3, B) }; d.e(0, -0.95, 0.72, 0.72, B); d.e(-0.2, -1.2, 0.3, 0.2, .white.opacity(0.5)) }
            else { d.e(0, -0.92, 0.76, 0.8, B); d.e(0, -0.84, 0.47, 0.5, N) }
            switch kd {                                                   // 귀
            case 0: for s in [-1.0, 1.0] { d.e(s * 0.8, -2.02, 0.3, 0.15, Qb.dark(c.soft, 0.16), s * 0.35) }
            case 1: for s in [-1.0, 1.0] { d.p([(s * 0.68, -2.2), (s * 0.6, -2.95), (s * 0.12, -2.5)], D); d.p([(s * 0.58, -2.3), (s * 0.55, -2.74), (s * 0.3, -2.46)], pink) }
            case 2: for s in [-1.0, 1.0] { d.p([(s * 0.66, -2.24), (s * 0.74, -2.82), (s * 0.2, -2.52)], D); d.p([(s * 0.7, -2.5), (s * 0.74, -2.82), (s * 0.44, -2.62)], B) }
            case 3: for s in [-1.0, 1.0] { let w = sin(T * 1.7 + s) * 0.04 + p.hop * 0.3; d.e(s * 0.32, -2.98, 0.18, 0.55, B, s * (0.16 - w)); d.e(s * 0.32, -2.95, 0.09, 0.38, pink, s * (0.16 - w)) }
            case 4: for s in [-1.0, 1.0] { d.e(s * 0.52, -2.5, 0.24, 0.24, B); d.e(s * 0.52, -2.5, 0.13, 0.13, N) }
            default: for a in [-0.4, 0.0, 0.4] { d.turned(0, -2.56, a).e(0, -0.16, 0.08, 0.2, D) }
            }
            d.e(0, -2.0, 0.7, 0.62, kd == 0 ? N : B)
            if kd == 0 { for (wx, wy, wr) in [(-0.36, -2.46, 0.3), (0.0, -2.56, 0.34), (0.36, -2.46, 0.3)] { d.e(wx, wy, wr, wr * 0.82, B) } }
            if kd == 1 { for s in [-1.0, 1.0] { d.e(s * 0.4, -1.8, 0.34, 0.3, N) }; d.e(0, -1.78, 0.4, 0.3, N) }
            else if kd == 2 { d.e(0, -1.82, 0.3, 0.21, D); for s in [-1.0, 1.0] { d.e(s * 0.1, -1.82, 0.05, 0.07, Qb.dark(c.dark, 0.3)) } }
            else if kd == 3 || kd == 4 { d.e(0, -1.84, 0.32, 0.25, N) }
            // 눈
            let ey = kd == 1 ? -2.16 : -2.12, ex = 0.28
            switch p.mood {
            case 1, 3: for s in [-1.0, 1.0] { d.l([(s * ex - 0.1, ey + 0.04), (s * ex, ey - 0.05), (s * ex + 0.1, ey + 0.04)], .ink, 0.055) }
            case 2: for s in [-1.0, 1.0] { d.e(s * ex, ey, 0.17, 0.18, .white); d.e(s * ex, ey + 0.01, 0.085, 0.095, .ink); d.e(s * ex - 0.03, ey - 0.03, 0.03, 0.03, .white) }
            default:
                if T.truncatingRemainder(dividingBy: 3.9) < 0.12 { for s in [-1.0, 1.0] { d.l([(s * ex - 0.1, ey), (s * ex + 0.1, ey)], .ink, 0.05) } }
                else { for s in [-1.0, 1.0] { d.e(s * ex, ey, 0.1, 0.115, .ink); d.e(s * ex - 0.03, ey - 0.04, 0.036, 0.036, .white) } }
            }
            if kd == 1 { for s in [-1.0, 1.0] { d.l([(s * 0.14, ey - (p.mood == 2 ? 0.4 : p.mood == 3 ? 0.32 : 0.27)), (s * 0.42, ey - (p.mood == 2 ? 0.34 : p.mood == 3 ? 0.22 : 0.25))], Qb.dark(c.dark, 0.35), 0.07) } }   // 익살스러운 눈썹
            for s in [-1.0, 1.0] { d.e(s * 0.5, -1.92, p.mood == 3 ? 0.15 : 0.11, p.mood == 3 ? 0.1 : 0.07, Color(hex: 0xe9867a, opacity: p.mood == 3 ? 0.75 : 0.45)) }
            // 코와 입
            let my = kd == 2 ? -1.56 : -1.72
            if kd == 5 { d.p([(-0.17, -1.94), (0.17, -1.94), (0, -1.74 + (p.mood == 1 ? 0.1 : 0))], Qb.dark(0xf28a3a, 0.12)); d.p([(-0.19, -1.94), (0.19, -1.94), (0, -2.06)], Color(hex: 0xf28a3a)) }
            else {
                if kd != 2 { d.e(0, -1.94, kd == 1 ? 0.14 : 0.1, kd == 1 ? 0.1 : 0.07, kd == 3 || kd == 0 ? Color(hex: 0xe9867a) : nose); d.e(-0.03, -1.96, 0.03, 0.02, .white.opacity(0.6)) }
                switch p.mood {
                case 1: d.dome(0, my - 0.08, 0.14, -0.15, nose); d.e(0, my + 0.02, 0.08, 0.045, .coral)
                case 2: d.e(0, my + 0.06, 0.26, 0.24, Color(hex: 0x4a2a34)); d.e(0, my + 0.18, 0.15, 0.09, .coral)
                    for s in [-1.0, 1.0] { d.e(s * 0.13, my - 0.12, 0.055, 0.07, .white) }
                case 3: d.l([(-0.16, my - 0.04), (-0.08, my), (0, my - 0.04), (0.08, my), (0.16, my - 0.04)], .ink, 0.045); d.e(0.62, -2.42, 0.07, 0.1, Color(hex: 0x8ecbe8))
                default: d.smile(0, my - 0.06, 0.1); if kd == 3 { d.r(-0.06, my - 0.02, 0.12, 0.1, 0.03, .white) }
                }
            }
        }
    }

    private func drawRoom(_ ctx: GraphicsContext) {
        let T = clock.T, cx = W / 2, top = floorY - dh, s = u
        Qb.room(ctx, W, H, wall: 0xf7e3c6, floor: 0xd8b07e, floorY: floorY, pattern: 2)
        let lx = max(clamp(u * 0.26, 110, 170) / 2 + 44, cx - dw / 2 - (wide || pad ? min(W * 0.24, 250) : 0)), rx = cx + dw / 2 + (W / 2 - dw / 2) * 0.5
        if wide || pad {                                                  // 넓으면 창과 액자, 화분
            let ww = clamp(s * 0.26, 110, 170)
            Qb.window(ctx, CGRect(x: lx - ww / 2, y: top + dh * 0.16, width: ww, height: ww * 1.05), T: T, night: round % 3 == 2, curtain: Qb.coral)
            Qb.picture(ctx, CGRect(x: rx - 34, y: top + dh * 0.12, width: 68, height: 80), 1, T: T)
            Qb.plant(ctx, lx - ww * 0.2, floorY + 14, k: clamp(s * 0.1, 44, 60), T: T)
            if pad { Qb.shelf(ctx, x: rx + 10, y: top + dh * 0.46, w: 150, th: 12); Qb.knick(ctx, 1, rx - 20, top + dh * 0.46, k: 44); Qb.knick(ctx, 4, rx + 46, top + dh * 0.46, k: 40, T: T) }
        }
        if !wide || pad { Qb.bunting(ctx, CGPoint(x: pad ? W * 0.06 : -10, y: top - (pad ? 150 : 46)), CGPoint(x: pad ? W * 0.94 : W + 10, y: top - (pad ? 150 : 46)), sag: pad ? 30 : 16, n: pad ? 13 : 7, size: pad ? 28 : 22, T: T) }
        if pad {                                                          // 넓은 벽: 시계와 액자, 천장 등
            Qb.picture(ctx, CGRect(x: rx - 60, y: top - 60, width: 84, height: 70), 5, T: T); Qb.picture(ctx, CGRect(x: rx + 44, y: top + dh * 0.1, width: 64, height: 78), 0, T: T)
            Qb.picture(ctx, CGRect(x: lx - 40, y: top - 56, width: 80, height: 80), 2, T: T)
            for f in [0.2, 0.8] { let x = W * f; ctx.fill(Path(CGRect(x: x - 1.5, y: -BLEED, width: 3, height: BLEED + H * 0.13)), with: .color(Color(hex: 0x8a6a4a))); Qb.glow(ctx, x, H * 0.16, 90, Color(hex: 0xfff3b8), 0.5)
                let d = ctx.pen(x, H * 0.13, k: 34); d.dome(0, 0.9, 1.0, 0.9, .coral); d.r(-1.0, 0.82, 2.0, 0.16, 0.08, Color(hex: 0xc94e3a)); d.e(0, 0.98, 0.3, 0.16, Color(hex: 0xfff3b8)) }
        }
        // 옷걸이: 가방과 목도리
        let hx = wide || pad ? rx : (cx - dw / 2) / 2 - 4, hy = top + dh * (wide || pad ? 0.52 : 0.2) + (pad ? 110 : 0), hw = min(84, (cx - dw / 2) - 22)
        if !(wide && !pad) || rx + 50 < palAt.x - palK {
            ctx.volume(CGRect(x: hx - hw / 2, y: hy, width: hw, height: 120)) { l in
                Qe.wood(l, CGRect(x: hx - hw / 2, y: hy, width: hw, height: 11), radius: 5, .beech, grain: false, under: 3)
                for sg in [-1.0, 1.0] { Qb.ball(l, hx + sg * hw * 0.26, hy + 8, 5, Qb.oak, shine: false) }
                let d = Pen(g: l, k: hw * 0.3).turned(hx / (hw * 0.3) - 0.87, hy / (hw * 0.3) + 0.3, sin(T * 1.1) * 0.03)
                d.l([(-0.3, 1.0), (0, 0), (0.3, 1.0)], Color(hex: 0x8a6238), 0.1); Qe.solid(d.g, Path(roundedRect: CGRect(x: -0.62 * d.k, y: 0.9 * d.k, width: 1.24 * d.k, height: 1.1 * d.k), cornerRadius: 0.24 * d.k), .coral, under: 4)
                d.r(-0.62, 0.9, 1.24, 0.5, 0.2, Color(hex: 0xf0806a)); d.e(0, 1.4, 0.1, 0.1, .mustard)
                let sc = hx + hw * 0.26, sw = sin(T * 1.2) * 2
                l.fill(Path(roundedRect: CGRect(x: sc - 9 + sw * 0.3, y: hy + 6, width: 18, height: hw * 0.95), cornerRadius: 7), with: .color(.sky))
                for j in 0..<3 { l.fill(Path(CGRect(x: sc - 9 + sw * 0.3, y: hy + hw * (0.42 + Double(j) * 0.17), width: 18, height: 5)), with: .color(.white.opacity(0.6))) }
            }
        }
        if !wide || pad {                                                 // 장화 한 켤레
            let b = ctx.pen(pad ? lx + 70 : max(34, (cx - dw / 2) / 2 - 2), floorY + 26, k: clamp(s * 0.075, 26, 38))
            Qe.shadow(ctx, b.g.transform.tx, floorY + 27, b.k * 1.0)
            for (ox, c) in [(-0.42, Qb.mustard), (0.42, Qb.mustard)] {
                Qe.solid(b.g, b.path([(ox - 0.3, -1.5), (ox + 0.3, -1.5), (ox + 0.3, -0.45), (ox + 0.62, -0.36), (ox + 0.62, 0), (ox - 0.3, 0)]), Qb.c(c), under: 4); b.r(ox - 0.34, -1.56, 0.68, 0.2, 0.08, Qb.lite(c, 0.4))
            }
        }
        Qb.rug(ctx, cx, floorY + (H - floorY) * 0.42, min(dw * 0.78, W * 0.36), (H - floorY) * 0.28, [Qb.coral, Qb.sage, Qb.plum][round % 3])
    }

    private func drawDoor(_ ctx: GraphicsContext) {
        let T = clock.T, cx = W / 2, top = floorY - dh, o = self.o, ft = clamp(dw * 0.07, 10, 18), tod = round % 3
        let way = CGRect(x: x0, y: top, width: dw, height: dh)
        // 문밖: 하늘, 언덕, 길, 손님
        var g = ctx; g.clip(to: Path(way))
        let sky: [(UInt32, UInt32)] = [(0xbfe3f2, 0xeef7ea), (0xf7c9a4, 0xfdeccb), (0x2c3767, 0x6a78b0)]
        g.fill(Path(way), with: .linearGradient(Gradient(colors: [Qb.c(sky[tod].0), Qb.c(sky[tod].1)]), startPoint: CGPoint(x: 0, y: top), endPoint: CGPoint(x: 0, y: floorY - dh * 0.3)))
        if tod == 2 { for i in 0..<8 { g.fill(ellipsePath(x0 + Qg.rnd(i, 0.618) * dw, top + Qg.rnd(i, 0.37) * dh * 0.45, 2.2, 2.2), with: .color(.white.opacity(0.5 + 0.4 * sin(T * 2 + Double(i))))) }; g.fill(ellipsePath(x0 + dw * 0.76, top + dh * 0.14, dw * 0.08, dw * 0.08), with: .color(Color(hex: 0xfff3c4))) }
        else { Qe.cloud(g, x0 + (dw * 0.3 + T * 4).truncatingRemainder(dividingBy: dw * 1.6) - dw * 0.2, top + dh * 0.16, dw * 0.1) }
        g.fill(ellipsePath(cx - dw * 0.3, floorY - dh * 0.1, dw * 0.9, dh * 0.22), with: .color(Qb.c(tod == 2 ? 0x5a8a8c : 0xb4e0b0)))
        g.fill(ellipsePath(cx + dw * 0.4, floorY - dh * 0.04, dw * 0.8, dh * 0.2), with: .color(Qb.c(tod == 2 ? 0x4a7a80 : 0x9bd9a4)))
        Qe.tree(g, x0 + dw * 0.16, floorY - dh * 0.16, dw * 0.1, t: T, shadow: false)
        var path = Path(); path.move(to: CGPoint(x: cx - dw * 0.07, y: floorY - dh * 0.2)); path.addLine(to: CGPoint(x: cx + dw * 0.07, y: floorY - dh * 0.2)); path.addLine(to: CGPoint(x: cx + dw * 0.42, y: floorY)); path.addLine(to: CGPoint(x: cx - dw * 0.42, y: floorY)); path.closeSubpath()
        g.fill(path, with: .color(Qb.c(tod == 2 ? 0xb9b6c4 : 0xf3e6cc)))
        g.fill(Path(CGRect(x: x0, y: floorY - gap * 0.5, width: dw, height: gap * 0.5)), with: .color(Qb.c(tod == 2 ? 0xa9a6b8 : 0xe6d3b0)))
        let p = pose()
        if phase != 3 || pt < 0.7 { guest(g, kind, cx, floorY - gap * 0.12, k, p) }
        // 문틈으로 새어 든 빛과 발 그림자
        var spill = Path(); spill.move(to: CGPoint(x: x0 + 4, y: floorY)); spill.addLine(to: CGPoint(x: x0 + dw - 4, y: floorY)); spill.addLine(to: CGPoint(x: x0 + dw + dw * (0.1 + o * 0.5), y: floorY + (H - floorY) * (0.3 + o * 0.5))); spill.addLine(to: CGPoint(x: x0 - dw * 0.1, y: floorY + (H - floorY) * (0.3 + o * 0.5))); spill.closeSubpath()
        ctx.fill(spill, with: .linearGradient(Gradient(colors: [Color(hex: 0xfff6d8, opacity: 0.4 + o * 0.2), Color(hex: 0xfff6d8, opacity: 0)]), startPoint: CGPoint(x: 0, y: floorY), endPoint: CGPoint(x: 0, y: floorY + (H - floorY) * (0.3 + o * 0.5))))
        if phase == 1 || phase == 2 { for sg in [-1.0, 1.0] { ctx.fill(ellipsePath(cx + sg * k * 0.42 + p.dx, floorY + 8, k * 0.3, 5), with: .color(.black.opacity(0.1 * (1 - o)))) } }
        // 문틀
        var frame = Path(roundedRect: way.insetBy(dx: -ft, dy: -ft).offsetBy(dx: 0, dy: ft / 2), cornerRadius: 8); frame.addRect(way)
        ctx.volume(way.insetBy(dx: -ft, dy: -ft)) { l in l.fill(frame, with: .color(Color(hex: 0xfffaf0)), style: FillStyle(eoFill: true)) }
        ctx.fill(Path(CGRect(x: x0, y: top, width: dw, height: 5)), with: .color(.black.opacity(0.1)))
        // 문짝: 경첩을 축으로 열린다
        let c = cos(o * 1.4), hex = Self.doors[at % 4], ph = dh - gap, sh = Qg.wob(kick, 2.2, speed: 60, fade: 9)
        var dg = ctx; dg.translateBy(x: x0 + sh * (1 - o), y: top); dg.scaleBy(x: c, y: 1)
        dg.volume(CGRect(x: 0, y: 0, width: dw, height: ph)) { l in
            Qe.solid(l, Path(roundedRect: CGRect(x: 0, y: 0, width: dw, height: ph), cornerRadius: 6), Qb.c(hex), under: 6)
            for f in [1.0 / 3, 2.0 / 3] { l.fill(Path(CGRect(x: dw * f - 1.5, y: 0, width: 3, height: ph)), with: .color(.black.opacity(0.06))) }
            for f in [0.1, 0.53] { let r = CGRect(x: dw * f, y: ph * 0.67, width: dw * 0.37, height: ph * 0.25)
                l.fill(Path(roundedRect: r, cornerRadius: 8), with: .color(Qb.dark(hex, 0.12))); l.fill(Path(roundedRect: r.insetBy(dx: 5, dy: 5).offsetBy(dx: 0, dy: 2), cornerRadius: 5), with: .color(Qb.c(hex))) }
            let gl = self.glass(0, 0)
            l.fill(gl, with: .linearGradient(Gradient(colors: [Color(hex: 0xf2f8fb), Color(hex: 0xd3e6ee)]), startPoint: CGPoint(x: 0, y: ph * 0.17), endPoint: CGPoint(x: 0, y: ph * 0.49)))
            l.stroke(gl, with: .color(Qb.lite(hex, 0.45)), lineWidth: 7)
            l.fill(Path(roundedRect: CGRect(x: dw * 0.34, y: ph * 0.565, width: dw * 0.28, height: 11), cornerRadius: 5.5), with: .color(Color(hex: 0xd9a83a))); l.fill(Path(roundedRect: CGRect(x: dw * 0.37, y: ph * 0.565 + 4, width: dw * 0.22, height: 3), cornerRadius: 1.5), with: .color(Color(hex: 0x6a5140)))
            for f in [0.14, 0.82] { l.fill(Path(roundedRect: CGRect(x: -2, y: ph * f, width: 12, height: 24), cornerRadius: 3), with: .color(Color(hex: 0x6a7388))) }
            let kr = clamp(dw * 0.09, 14, 22), kx = dw * 0.84, ky = ph * 0.58, turn = knobT < 0.5 ? sin(knobT / 0.5 * .pi) * 1.4 : 0
            l.fill(ellipsePath(kx, ky + 3, kr * 1.25, kr * 1.25), with: .color(.black.opacity(0.12))); l.fill(ellipsePath(kx, ky, kr * 1.25, kr * 1.25), with: .color(Color(hex: 0xc9952a)))
            Qb.ball(l, kx, ky - 1, kr * (1 - Qe.squash(knobT, amp: 0.12)), Qb.mustard)
            var kg = l; kg.translateBy(x: kx, y: ky - 1); kg.rotate(by: .radians(turn)); kg.fill(Path(roundedRect: CGRect(x: -kr * 0.5, y: -2, width: kr, height: 4), cornerRadius: 2), with: .color(Color(hex: 0xc9952a, opacity: 0.7)))
            l.fill(Path(CGRect(x: 0, y: 0, width: dw, height: ph)), with: .color(.black.opacity(0.24 * sin(o * 1.4))))
        }
        if o > 0.02 { ctx.fill(Path(roundedRect: CGRect(x: x0 + dw * c - 1, y: top, width: 9 * sin(o * 1.4), height: ph), cornerRadius: 2), with: .color(Qb.dark(hex, 0.3))) }
        if o < 0.12, phase != 3 || pt < 0.7 {                             // 뿌연 유리에 비친 그림자
            var sg = ctx; sg.opacity = 0.42 * (1 - o / 0.12); sg.clip(to: glass(x0 + sh, top)); sg.addFilter(.alphaThreshold(min: 0.4, color: Color(hex: 0x56688c))); sg.addFilter(.blur(radius: 2))
            sg.drawLayer { l in self.guest(l, self.kind, cx, self.floorY - self.gap * 0.12, self.k, p) }
            ctx.fill(ellipsePath(x0 + dw * 0.36, top + ph * 0.25, dw * 0.035, ph * 0.07, 0.5), with: .color(.white.opacity(0.5)))
        }
        if phase == 1, idle > 6 || taps >= 2 { Qe.glow(ctx, Double(knob.x), Double(knob.y), clamp(dw * 0.3, 40, 64), .white, t: T, o: 0.7) }
        // 똑똑 울림과 문 위의 종
        if mine < 0.35 { for j in 0..<2 { let f = mine / 0.35 + Double(j) * 0.3; ctx.stroke(ellipsePath(Double(mineAt.x), Double(mineAt.y), 12 + f * 30, 12 + f * 30), with: .color(.white.opacity(max(0, 0.8 * (1 - f)))), lineWidth: 5) } }
        let bell = ctx.pen(x0 + dw + ft * 0.4, top - ft * 0.2, k: clamp(dw * 0.11, 16, 26)), sw = Qg.wob(bellT, 0.5, speed: 16, fade: 3)
        bell.l([(0, 0), (0.9, -0.5)], Color(hex: 0x6a7388), 0.16)
        let bb = bell.turned(0.9, -0.5, sw)
        bb.e(0, 1.12 + abs(sw) * 0.2, 0.16, 0.16, Color(hex: 0x6a5140)); bb.dome(0, 1.0, 0.56, 0.9, .mustard); bb.r(-0.66, 0.9, 1.32, 0.2, 0.1, Color(hex: 0xe0b02a)); bb.e(-0.2, 0.5, 0.1, 0.22, .white.opacity(0.4), 0.3)
    }
    private func glass(_ ox: Double, _ oy: Double) -> Path {
        let ph = dh - gap, r = CGRect(x: ox + dw * 0.22, y: oy + ph * 0.17, width: dw * 0.56, height: ph * 0.32)
        var p = Path(); p.move(to: CGPoint(x: r.minX, y: r.maxY)); p.addLine(to: CGPoint(x: r.minX, y: r.minY + r.width / 2))
        p.addArc(center: CGPoint(x: r.midX, y: r.minY + r.width / 2), radius: r.width / 2, startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false)
        p.addLine(to: CGPoint(x: r.maxX, y: r.maxY)); p.closeSubpath()
        return p
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        drawRoom(ctx); drawDoor(ctx)
        let scared = kind == 1 && phase == 2 && pt < 0.95
        pal.draw(ctx, palAt.x, palAt.y, k: palK, armL: scared || won && pt < 2.5 ? 2.6 : 0.42, armR: scared || won && pt < 2.5 ? 2.6 : phase == 1 && o < 0.1 ? 1.5 : 0.42, lean: scared ? 0.12 : 0)
        sparks.draw(ctx)
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        let x = Double(p.x), y = Double(p.y), top = floorY - dh, o = self.o
        switch phase {
        case .began:
            idle = 0
            let onKnob = hypot(x - Double(knob.x), y - Double(knob.y)) < max(46, dw * 0.26)
            let onDoor = x > x0 - 10 && x < x0 + dw + 10 && y > top - 10 && y < floorY + 10
            if onDoor || onKnob {
                if o > 0.5, !onKnob, x > x0 + dw * cos(o * 1.4) + 26 {                           // 열린 문 안의 손님을 콕
                    if self.phase == 2 { poke = 0; Haptic.buzz(5); sparks.hearts(x, y - 20, n: 2)
                        switch kind { case 0: S.animal(1); case 2: S.animal(3); case 3: S.animal(0); case 5: S.glass(PENTA[8] * 2, 0.45); default: S.boing(PENTA[kind == 1 ? 6 : 1], 0.5) } }
                    else { S.pop() }
                    return
                }
                if drag == nil { drag = (id, x, openTo > 0.5 ? 1 : o, false, onKnob) }
                if onKnob { knobT = 0; S.click(true); Haptic.buzz(6) }
                else if o < 0.1 {                                                                // 나도 똑똑: 손님이 대답한다
                    knock(330, 0.6, p); taps += 1
                    if self.phase == 1 { knockT = -0.5; knockN = 0 }
                } else { S.wood(196, 0.4); Haptic.buzz(4) }
                return
            }
            if hypot(x - (x0 + dw + 20), y - (top + 6)) < 46 { bellT = 0; S.bell(PENTA[9], 0.5); Haptic.buzz(5); return }
            if hypot(x - palAt.x, y - (palAt.y - palK * 1.4)) < palK * 1.8 { pal.cheer(); S.mew(); Haptic.buzz(5); sparks.hearts(x, y - palK, n: 2); return }
            S.wood(PENTA[Int(x / 39) % 5 + 2], 0.25); Haptic.buzz(3); sparks.burst(x, y, n: 4, kind: 0, speed: 90, colors: [.white, Color(hex: 0xfbe07a)])
        case .moved:
            guard var d = drag, d.id == id else { return }
            if abs(x - d.x0) > 12 { d.moved = true }
            if d.moved {
                let was = self.o
                open.x = clamp(d.o0 - (x - d.x0) / (dw * 0.8), 0, 1); open.v = 0; openTo = open.x
                if was < 0.04, open.x >= 0.04 { S.click(true) }
                if abs(open.x - was) > 0.004, creak > 0.09 { creak = 0; S.wood(110 + open.x * 120 + Double.random(in: -8...8), 0.12) }   // 끼이익
            }
            drag = d
        case .ended:
            guard let d = drag, d.id == id else { return }
            drag = nil
            if d.moved { openTo = d.o0 < 0.5 ? (open.x > 0.25 ? 1 : 0) : (open.x < 0.75 ? 0 : 1) }
            else if d.knob || d.o0 > 0.5 { openTo = d.o0 > 0.5 ? 0 : 1; S.wood(d.o0 > 0.5 ? 147 : 220, 0.35) }
        }
    }
}

extension Play {
    static let knock = Play(id: "knock", name: "똑똑 누구세요", hint: "문을 열어 찾아온 손님을 만나요.", make: { QeHost.make { KnockPlay() } }) { g, t in
        let d = g.pen(50, 86, k: 20), o = max(0, sin(t * 0.9)), kn = (t * 0.9).truncatingRemainder(dividingBy: TAU) > 3.6 ? abs(sin(t * 14)) * 0.05 : 0
        d.r(-1.15, -3.1, 2.3, 3.1, 0.14, Color(hex: 0xfffaf0)); d.r(-0.95, -2.92, 1.9, 2.92, 0.06, Color(hex: 0xbfe3f2))        // 문틀과 문밖
        d.e(0, -0.1, 1.2, 0.5, Color(hex: 0xa9dcae))
        let h = g.pen(56, 86, k: 11)                                                                                          // 빼꼼 내다보는 양
        for a in 0..<7 { let q = Double(a) / 7 * TAU; h.e(cos(q) * 0.5, -0.9 + sin(q) * 0.5, 0.36, 0.36, Color(hex: 0xfbf6ea)) }
        h.e(0, -1.9, 0.62, 0.55, Color(hex: 0xf6dcc8)); h.e(0, -2.35, 0.5, 0.3, Color(hex: 0xfbf6ea)); h.eyes(0, -1.95, 0.24, 0.09); h.smile(0, -1.72, 0.1)
        let w = 1.9 * (1 - o * 0.72)                                                                                          // 열렸다 닫히는 문
        d.r(-0.95 + kn, -2.92, w, 2.8, 0.06, Color(hex: 0x6fbf9f)); d.r(-0.95 + kn + w * 0.18, -2.6, w * 0.64, 0.9, 0.2, Color(hex: 0xe6f1f5))
        d.e(-0.95 + kn + w * 0.84, -1.3, 0.16, 0.16, .mustard)
    }
}
