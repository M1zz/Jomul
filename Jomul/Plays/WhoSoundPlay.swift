import SwiftUI

/// 누구 소리일까: 빈 바탕의 풀밭에 선 닫힌 헛간이 흔들리며 안에서 울음소리가 난다(문틈으로 눈만 반짝). 아래 나무 그림패 셋 가운데
/// 맞는 동물을 누르면 문이 활짝 열리고 그 동물이 나와 제 이름을 말한다. 틀린 패는 살짝 흔들리고 소리가 다시 난다(벌 없음).
/// 헛간을 누르면 소리를 다시 들려주고, 지붕의 바람개비 닭을 누르면 빙글 돈다.
final class WhoSoundPlay: ToyModel {
    private static let names: [(ko: String, en: String)] = [("토끼", "rabbit"), ("염소", "goat"), ("말", "horse"), ("돼지", "pig"), ("젖소", "cow"), ("고양이", "cat")]
    private var clock = Clock(), sparks = Sparks(), taps = QcTaps()
    private var W = 0.0, H = 0.0
    private var answer = 0, cards = [0, 1, 2], last = -1, round = 0, misses = 0
    private var open = QcSpring(), found = false, doneT = -1.0, swapIn = -1.0
    private var shake = 9.0, cryIn = 0.9, idle = 0.0, sayIn = -1.0, hop = 9.0
    private var wig = [Double](repeating: 9, count: 4), press = [QcSpring](repeating: QcSpring(1), count: 4)
    private var enter = [QcSpring](repeating: QcSpring(1), count: 4), enterTo = [Double](repeating: 1, count: 4), enterIn = [Double](repeating: 0, count: 4)
    private var vane = QcSpring(), vaneSpin = 0.0
    private var rolls = Rolls()   // 화면이 돌면 그림패들이 굴러서 제자리를 찾는다

    private var big: Bool { Qc.big(W, H) }
    private var wide: Bool { W > H * 1.15 && !big }                                                  // 낮고 넓은 화면(전화 가로)
    private var nc: Int { big ? 4 : 3 }                                                              // 넓은 화면에서는 그림패가 넷
    private var bk: Double { wide ? min(W * 0.17, H * 0.33) : min(W * 0.27, H * 0.2, 185) }           // 헛간 크기 단위
    private var barn: CGPoint { wide ? CGPoint(x: W * 0.3, y: H * 0.84) : CGPoint(x: W / 2, y: H * (big ? 0.57 : 0.6)) }   // 헛간 발밑
    private var hz: Double { barn.y - bk * 0.55 }                                                    // 땅이 시작되는 높이
    private var cs: Double { wide ? min(W * 0.135, H * 0.36, 150) : min(W * 0.27, H * 0.19, 124) }   // 그림패 한 변
    private func card(_ i: Int) -> CGPoint {
        if wide { return CGPoint(x: W * (0.6 + 0.155 * Double(i)), y: H * 0.62) }
        let gap = min(W * 0.31, cs * 1.38)
        return CGPoint(x: W / 2 + (Double(i) - Double(nc - 1) / 2) * gap, y: H * (big ? 0.82 : 0.845))
    }

    private func newRound() {
        var pool = Array(0..<6).shuffled()
        if pool[0] == last { pool.swapAt(0, 1) }
        answer = pool[0]; last = answer; misses = 0
        cards = Array(pool.prefix(nc)).shuffled()
        found = false; cryIn = 1.0; idle = 0
        for i in 0..<4 { enterTo[i] = 0; enterIn[i] = 0.08 + Double(i) * 0.09 }
    }

    /// 헛간 안에서 운다
    private func cry() {
        idle = 0; shake = 0
        if answer == 5 { S.mew() } else { S.animal(answer) }
        let b = barn, k = bk
        for j in 0..<3 { sparks.add(5, b.x + Double(j - 1) * k * 0.5, b.y - k * 2.1, vx: Double(j - 1) * 30, vy: -60 - Double(j) * 14, life: 1.3) }
        Haptic.buzz(5)
    }

    func tick(_ date: Date, _ size: CGSize) {
        let first = W == 0
        W = Double(size.width); H = Double(size.height)
        if first {
            newRound()
            if Qc.demo == 1 { found = true; cryIn = -1; doneT = -50; hop = 0; open.x = 1; for i in 0..<4 { enter[i].x = 0; enterIn[i] = 0 } }   // (확인용) 맞힌 모습
            if Qc.demo == 2 { shake = 0.25; cryIn = -1; misses = 2; for i in 0..<4 { enter[i].x = 0; enterIn[i] = 0 } }                       // (확인용) 우는 중 + 힌트
        }
        if cards.count != nc { newRound() }                              // 화면이 바뀌어 그림패 수가 달라졌다
        let dt = clock.step(date); sparks.tick(dt); taps.tick(dt)
        if Qc.demo == 2 { shake = 0.25 } else { shake += dt }
        hop += dt; idle += dt
        open.step(found ? 1 : 0, dt, k: 120, c: 11)
        vane.step(0, dt, k: 30, c: 2.2); vaneSpin += dt * 0.25
        for i in 0..<4 {
            wig[i] += dt; press[i].step(1, dt, k: 420, c: 16)
            if enterIn[i] > 0 { enterIn[i] -= dt; if enterIn[i] <= 0, enterTo[i] == 0, i < nc { S.wood(PENTA[2 + i * 2], 0.35) } }
            else { enter[i].step(enterTo[i], dt, k: 150, c: 15) }
        }
        if cryIn > 0 { cryIn -= dt; if cryIn <= 0 { cry() } }
        if sayIn > 0 { sayIn -= dt; if sayIn <= 0 { let n = Self.names[answer]; Say.it(ko: n.ko, en: n.en); hop = 0 } }
        if !found, swapIn < 0, idle > 7 { cry() }                         // 가만히 있으면 한 번 더 들려준다
        if doneT >= 0 {
            doneT += dt
            if doneT > 3.0 {                                             // 문을 닫고 패를 걷는다
                doneT = -1; found = false; swapIn = 0.6; S.knock(.wood, 0.5)
                for i in 0..<4 { enterTo[i] = 1; enterIn[i] = Double(i) * 0.05 + 0.01 }
            }
        }
        if swapIn > 0 { swapIn -= dt; if swapIn <= 0 { swapIn = -1; round += 1; newRound() } }
        rolls.track(size, dt, (0..<nc).map { card($0) }, r: cs / 2)
    }

    /// 동물 얼굴(가운데가 원점, 머리 반지름이 1쯤). talk이면 입을 벌린다. look은 눈이 향하는 쪽(-1…1), shut이면 눈을 감는다.
    static func face(_ d: Pen, _ a: Int, t: Double, talk: Bool = false, look: CGPoint = .zero, shut: Bool = false, glad: Bool = false) {
        let white = Color(hex: 0xfbf6ea), whiteD = Color(hex: 0xe6dcc6), pink = Color(hex: 0xf0a9b4), dark = Color(hex: 0x4a3a2e)
        switch a {
        case 0:   // 토끼: 긴 귀
            for s in [-1.0, 1.0] {
                let r = s * (0.12 + sin(t * 2 + s) * 0.05)
                d.e(s * 0.34, -1.02, 0.2, 0.55, white, r); d.e(s * 0.34, -1.0, 0.09, 0.38, pink, r)
            }
            d.e(0, 0.04, 0.82, 0.72, whiteD); d.e(0, 0, 0.82, 0.72, white); d.e(0, 0.12, 0.07, 0.05, pink)
            for s in [-1.0, 1.0] { d.e(s * 0.16, 0.26, 0.17, 0.13, .white) }
        case 1:   // 염소: 뿔과 수염
            let coat = Color(hex: 0xf1e7d2)
            for s in [-1.0, 1.0] {
                d.l([(s * 0.25, -0.7), (s * 0.42, -1.12), (s * 0.7, -1.25)], Color(hex: 0xb99a72), 0.13)
                d.e(s * 0.8, -0.3 + sin(t * 2.2 + s) * 0.02, 0.32, 0.14, Color(hex: 0xe0d2b4), s * 0.4)
            }
            d.p([(-0.2, 0.75), (0.2, 0.75), (0, 1.22 + sin(t * 3) * 0.03)], white)
            d.e(0, 0.04, 0.66, 0.85, Color(hex: 0xdccfb4)); d.e(0, 0, 0.66, 0.85, coat); d.e(0, 0.4, 0.36, 0.3, white); d.e(0, 0.28, 0.1, 0.06, dark)
        case 2:   // 말: 긴 얼굴과 갈기
            let brown = Color(hex: 0xa8703e)
            for s in [-1.0, 1.0] { d.p([(s * 0.26, -0.75), (s * 0.5, -1.3), (s * 0.64, -0.6)], brown); d.p([(s * 0.36, -0.78), (s * 0.5, -1.12), (s * 0.57, -0.7)], Color(hex: 0xd9a070)) }
            d.e(0, -0.06, 0.62, 0.85, Color(hex: 0x8f5c30)); d.e(0, -0.1, 0.62, 0.85, brown)
            d.e(-0.05, -0.86, 0.32, 0.28, dark); d.e(0.12, -0.7, 0.16, 0.2, dark, 0.4); d.e(0, -0.35, 0.1, 0.3, Color(hex: 0xfbf6ea))
            d.e(0, 0.5, 0.48, 0.38, Color(hex: 0xe0c49a))
            for s in [-1.0, 1.0] { d.e(s * 0.18, 0.44, 0.05, 0.07, dark) }
        case 3:   // 돼지: 납작코
            let pinkD = Color(hex: 0xe58f9e)
            for s in [-1.0, 1.0] { d.p([(s * 0.42, -0.6), (s * 0.88, -0.98 + sin(t * 2.4 + s) * 0.03), (s * 0.82, -0.3)], pinkD) }
            d.e(0, 0.04, 0.86, 0.78, pinkD); d.e(0, 0, 0.86, 0.78, pink); d.e(0, 0.2, 0.34, 0.24, pinkD); d.e(-0.06, 0.14, 0.2, 0.1, Color(hex: 0xf0a9b4, opacity: 0.6))
            for s in [-1.0, 1.0] { d.e(s * 0.12, 0.2, 0.05, 0.08, Color(hex: 0xb8606e)) }
        case 4:   // 젖소: 얼룩과 뿔
            for s in [-1.0, 1.0] {
                d.l([(s * 0.4, -0.68), (s * 0.56, -1.08)], Color(hex: 0xe6d9a8), 0.13); d.e(s * 0.9, -0.38 + sin(t * 2 + s) * 0.02, 0.3, 0.15, white, s * 0.3); d.e(s * 0.9, -0.38, 0.17, 0.07, pink, s * 0.3)
            }
            d.e(0, 0.04, 0.8, 0.78, whiteD); d.e(0, 0, 0.8, 0.78, white); d.e(-0.4, -0.3, 0.3, 0.34, .ink, 0.3); d.e(0.5, 0.05, 0.16, 0.2, .ink, -0.3); d.e(0, 0.42, 0.5, 0.3, pink)
            for s in [-1.0, 1.0] { d.e(s * 0.2, 0.36, 0.05, 0.07, Color(hex: 0xb8606e)) }
        default:  // 고양이: 세모 귀와 수염
            let orange = Color(hex: 0xf2a24a)
            for s in [-1.0, 1.0] {
                d.p([(s * 0.3, -0.6), (s * 0.74, -1.15), (s * 0.82, -0.3)], orange); d.p([(s * 0.46, -0.62), (s * 0.7, -0.98), (s * 0.74, -0.5)], pink)
            }
            d.e(0, 0.04, 0.84, 0.74, Color(hex: 0xd9822e)); d.e(0, 0, 0.84, 0.74, orange); d.e(0, 0.22, 0.4, 0.3, Color(hex: 0xfbe3bd))
            for x in [-0.16, 0.0, 0.16] { d.l([(x, -0.7), (x, -0.5)], Color(hex: 0xd9822e), 0.07) }
            for s in [-1.0, 1.0] { d.l([(s * 0.5, 0.14), (s * 1.08, 0.04)], white, 0.035); d.l([(s * 0.5, 0.24), (s * 1.05, 0.3)], white, 0.035) }
            d.e(0, 0.1, 0.07, 0.05, pink)
        }
        let ey = [-0.12, -0.2, -0.3, -0.2, -0.15, -0.1][a], my = [0.24, 0.48, 0.66, 0.54, 0.56, 0.22][a]
        Qc.eyes(d, 0, ey, 0.32, 0.085, look: look, shut: shut, happy: glad); d.blush(0, ey + 0.26, 0.56)
        if talk { d.e(0, my + 0.04, 0.12, 0.1 + abs(sin(t * 14)) * 0.07, dark); d.e(0, my + 0.1, 0.07, 0.04, .coral) } else { d.smile(0, my, 0.12) }
    }

    private func drawBarn(_ ctx: GraphicsContext, _ T: Double) {
        let k = bk, b = barn
        Qc.contact(ctx, b.x, b.y + k * 0.02, k * 1.5, 0.26)
        let cryA = shake < 0.7 ? shake / 0.7 : 1.0
        if cryA < 1 {                                                    // 지붕 위로 번지는 소리 물결
            for j in 0..<3 {
                let f = clamp(cryA * 1.4 - Double(j) * 0.18, 0, 1)
                if f <= 0 || f >= 1 { continue }
                for s in [-1.0, 1.0] {
                    var p = Path()
                    let rad = k * (0.5 + f * 0.9), cx = b.x + s * k * 0.95, cy = b.y - k * 1.7, a0 = s > 0 ? -1.0 : .pi - 0.2
                    p.addArc(center: CGPoint(x: cx, y: cy), radius: rad, startAngle: .radians(a0), endAngle: .radians(a0 + 1.2), clockwise: false)
                    ctx.stroke(p, with: .color(Color.coral.opacity(0.55 * (1 - f))), style: StrokeStyle(lineWidth: k * 0.07, lineCap: .round))
                }
            }
        }
        var g = ctx
        g.translateBy(x: b.x, y: b.y)
        let squash = cryA < 1 ? sin(shake * 30) * 0.02 * (1 - cryA) : 0
        g.rotate(by: .radians(cryA < 1 ? sin(shake * 34) * 0.035 * (1 - cryA) : sin(T * 1.6) * 0.003))
        g.scaleBy(x: 1 + squash, y: 1 - squash)
        let o = clamp(open.x, 0, 1.08), peek = cryA < 1 && !found ? sin(cryA * .pi) * 0.13 : 0, gap = max(o, peek)
        let jump = hop < 0.5 ? abs(sin(hop / 0.5 * .pi)) * k * 0.14 : 0
        g.volume(CGRect(x: -k * 1.3, y: -k * 2.5, width: k * 2.6, height: k * 2.5)) { l in
            let d = Pen(g: l, k: k), trim = Color(hex: 0xfbf6ea), red = Color(hex: 0xe0584a), redD = Color(hex: 0xc4483a), roof = Color(hex: 0x8f3a2e), inside = Color(hex: 0x4a2a22)
            d.l([(0, -2.05), (0, -2.42)], Color(hex: 0x6b7480), 0.045)        // 바람개비 닭
            let sp = cos(vaneSpin * 6 + vane.x), vn = Pen(g: { var q = l; q.translateBy(x: 0, y: -2.42 * k); q.scaleBy(x: abs(sp) < 0.12 ? 0.12 : sp, y: 1); return q }(), k: k)
            vn.r(-0.3, -0.025, 0.6, 0.05, 0.02, Color(hex: 0x6b7480)); vn.p([(0.3, -0.1), (0.46, 0), (0.3, 0.1)], Color(hex: 0x6b7480))
            vn.e(-0.05, -0.16, 0.15, 0.12, .mustard); vn.e(0.1, -0.26, 0.08, 0.08, .mustard); vn.p([(0.16, -0.27), (0.25, -0.24), (0.16, -0.21)], .coral); vn.p([(-0.2, -0.2), (-0.34, -0.3), (-0.26, -0.12)], .coral)
            d.p([(-1.05, -1.3), (-0.65, -1.85), (0, -2.05), (0.65, -1.85), (1.05, -1.3)], red)
            d.r(-1.05, -1.3, 2.1, 1.3, 0.04, red)
            d.p([(0.62, -1.3), (1.05, -1.3), (1.05, 0), (0.62, 0)], redD)       // 오른쪽 그늘
            for x in [-0.84, -0.63, 0.63, 0.84] { d.r(x - 0.012, -1.26, 0.024, 1.24, 0.01, Color(hex: 0x8f3a2e, opacity: 0.35)) }   // 판자 이음
            d.r(-1.05, -0.09, 2.1, 0.09, 0.03, Color(hex: 0x8a8f99))             // 돌 받침
            d.l([(-1.2, -1.2), (-0.7, -1.92), (0, -2.14), (0.7, -1.92), (1.2, -1.2)], roof, 0.15)
            d.l([(-1.17, -1.25), (-0.69, -1.95), (0, -2.17)], Color(hex: 0xb04e3c), 0.05)
            d.e(0, -1.58, 0.22, 0.22, trim); d.e(0, -1.58, 0.15, 0.15, inside)   // 다락 창과 삐져나온 짚
            for a in [-0.5, -0.1, 0.35] { d.turned(0, -1.46, a + sin(T * 2 + a * 4) * 0.05).r(-0.015, -0.2, 0.03, 0.2, 0.01, Color(hex: 0xf1d48a)) }
            d.r(-0.62, -1.12, 1.24, 1.12, 0.05, trim); d.r(-0.55, -1.05, 1.1, 1.05, 0.03, inside)
            var dl = l; dl.clip(to: Path(CGRect(x: -0.55 * k, y: -1.05 * k, width: 1.1 * k, height: 1.05 * k)))
            if o > 0.04 {                                                // 문 안: 따뜻한 빛과 짚, 그리고 동물
                dl.fill(Path(CGRect(x: -0.55 * k, y: -1.05 * k, width: 1.1 * k, height: 1.05 * k)), with: .color(Color(hex: 0xffd98a, opacity: 0.22 * min(1, o))))
                dl.fill(ellipsePath(0, 0, 0.6 * k, 0.16 * k), with: .color(Color(hex: 0xf1d48a)))
                var a = dl; a.translateBy(x: 0, y: -k * 0.5 - jump + (1 - min(1, o)) * k * 0.3)
                let grow = 0.3 + 0.7 * o, talking = sayIn < 0 && hop < 0.9
                a.scaleBy(x: grow * (1 + (talking ? sin(T * 14) * 0.015 : 0)), y: grow)
                Self.face(Pen(g: a, k: k * 0.42), answer, t: T, talk: talking, shut: Qc.blink(T, 5), glad: hop < 0.5 && sayIn < 0)
            } else if peek > 0.02 {                                      // 문틈으로 반짝이는 눈
                let e = Pen(g: dl, k: k)
                e.e(0, -0.55, 0.035, 0.05, .white); e.e(0, -0.55, 0.018, 0.03, .ink)
            }
            for s in [-1.0, 1.0] {                                       // 양쪽으로 열리는 문짝
                let w = 0.55 * (1 - gap * 0.84), x0 = s < 0 ? -0.55 : 0.55 - w
                d.r(x0, -1.05, w, 1.05, 0.02, Color(hex: 0xd9503c))
                d.r(x0, -1.05, w, 0.07, 0.02, trim); d.r(x0, -0.07, w, 0.07, 0.02, trim)
                d.l([(x0 + w * 0.08, -0.98), (x0 + w * 0.92, -0.07)], trim, 0.055); d.l([(x0 + w * 0.92, -0.98), (x0 + w * 0.08, -0.07)], trim, 0.055)
                d.r(s < 0 ? x0 : x0 + w - 0.05, -1.05, 0.05, 1.05, 0.02, trim)
                d.e(s < 0 ? x0 + w - 0.07 : x0 + 0.07, -0.5, 0.035, 0.035, Color(hex: 0x6b7480))
            }
        }
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        let T = clock.T, b = barn
        Backdrops.plain(ctx, W, H, 0xe6f4f8, floor: 0x9bd6a6, floorY: hz / H)
        drawBarn(ctx, T)
        for i in 0..<cards.count {                                       // 나무 그림패
            let ctx = rolls.on(ctx, i)
            let c = card(i), right = cards[i] == answer, e = enter[i].x
            if e > 0.98 { continue }
            let bounce = found && right ? abs(sin(T * 5)) * cs * 0.1 : 0
            let y = c.y + sin(T * 1.7 + Double(i) * 1.3) * 2 - bounce + e * (H - c.y + cs)
            Qc.contact(ctx, c.x, c.y + cs * 0.56 + e * (H - c.y + cs), cs * (0.55 - bounce / cs * 0.6), 0.2)
            if !found, misses >= 2, right { Qc.glow(ctx, c.x, y, cs * (0.95 + sin(T * 3.5) * 0.06), Color(hex: 0xfff3a0), 0.85) }   // 두 번 헤매면 은은한 귀띔
            if found, right { Qc.glow(ctx, c.x, y, cs * 1.0, Color(hex: 0xfff3a0), 0.8) }
            var cg = ctx
            cg.translateBy(x: c.x, y: y)
            cg.rotate(by: .radians(Qc.wobble(wig[i], dur: 0.5, freq: 30) * 0.14 + sin(T * 1.3 + Double(i) * 2) * 0.012 - e * 0.3 * (Double(i) - 1)))
            let sc = press[i].x * (found && !right ? 0.9 : 1)
            cg.scaleBy(x: sc, y: sc)
            if found && !right { cg.opacity = 0.72 }
            let tint: UInt32 = [0xbfe0f2, 0xfbe7a6, 0xc4ead8, 0xf6cfc6][i]
            cg.volume(CGRect(x: -cs / 2, y: -cs / 2, width: cs, height: cs)) { l in
                l.fill(Qc.rrect(-cs / 2, -cs / 2 + cs * 0.05, cs, cs, cs * 0.2), with: .color(Color(hex: 0xc9a06c)))
                l.fill(Qc.rrect(-cs / 2, -cs / 2, cs, cs * 0.97, cs * 0.2), with: .color(.maple))
                Qc.grain(l, CGRect(x: -cs / 2, y: -cs / 2, width: cs, height: cs * 0.97), n: 4, seed: i, o: 0.07)
                l.fill(Qc.rrect(-cs * 0.42, -cs * 0.42, cs * 0.84, cs * 0.81, cs * 0.14), with: .color(Color(hex: tint)))
                l.fill(Qc.rrect(-cs * 0.42, -cs * 0.42, cs * 0.84, cs * 0.3, cs * 0.14), with: .color(.white.opacity(0.22)))
                var f = l; f.translateBy(x: 0, y: cs * 0.07)
                let lk = CGPoint(x: clamp((b.x - c.x) / cs * 0.5, -1, 1), y: wide ? 0 : -0.8)
                Self.face(Pen(g: f, k: cs * 0.265), cards[i], t: T + Double(i), look: lk, shut: Qc.blink(T, Double(i) + 1), glad: found && right)
            }
        }
        taps.draw(ctx)
        sparks.draw(ctx)
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        guard phase == .began else { return }
        let b = barn, k = bk
        for i in 0..<cards.count where abs(p.x - card(i).x) < cs * 0.57 && abs(p.y - card(i).y) < cs * 0.62 && enter[i].x < 0.5 {
            press[i].x = 0.88; press[i].kick(-1.5)
            if found { S.wood(PENTA[3 + i * 2], 0.5); Haptic.buzz(4); if cards[i] == answer { hop = 0; sparks.hearts(card(i).x, card(i).y - cs * 0.6, n: 1) } else { wig[i] = 0 } }
            else if swapIn > 0 { S.tick(i) }
            else if cards[i] == answer {                                 // 맞았다: 문이 열린다
                found = true; cryIn = -1; S.thock(); S.knock(.wood, 0.7); open.kick(3)
                Cheer.win(&sparks, b.x, b.y - k); sayIn = 0.55; doneT = 0
                sparks.burst(card(i).x, card(i).y, n: 8, kind: 0, speed: 180)
            } else { wig[i] = 0; misses += 1; Cheer.nope(); cryIn = 0.6 }  // 아니야: 다시 들어 보자
            return
        }
        if hypot(p.x - b.x, p.y - (b.y - k * 2.35)) < max(34, k * 0.4) {     // 바람개비 닭: 빙글
            vane.kick(Bool.random() ? 14 : -14); S.tick(3); S.glass(PENTA[8], 0.3); Haptic.buzz(4); return
        }
        if abs(p.x - b.x) < k * 1.25, p.y < b.y + k * 0.15, p.y > b.y - k * 2.25 {
            if found { hop = 0; shake = 0; if answer == 5 { S.mew() } else { S.animal(answer) }; Haptic.buzz(5) } else if swapIn < 0 { cry() } else { S.knock(.wood, 0.4) }
            return
        }
        taps.add(p, p.y < hz ? .white : Color(hex: 0xfff3a0))
        S.tick(Int.random(in: 0...4)); Haptic.buzz(3)
        if p.y > hz { for j in 0..<3 { sparks.add(4, p.x, p.y, vx: Double(j - 1) * 70, vy: -150, life: 0.6, c: Color(hex: 0x6fbf86), size: 0.6) } }
        else { sparks.add(0, p.x, p.y, vy: -90, life: 0.6, c: .white) }
    }
}

extension Play {
    static let whosound = Play(id: "whosound", name: "누구 소리일까", hint: "소리를 듣고 누구인지 골라요.", make: { WhoSoundPlay() }) { g, t in
        let cyc = t.truncatingRemainder(dividingBy: 5), o = Qc.smooth((cyc - 1.6) / 0.4) * (1 - Qc.smooth((cyc - 4.3) / 0.4))   // 흔들 → 열림 → 닫힘
        var b = g
        b.translateBy(x: 50, y: 86); b.rotate(by: .radians(cyc < 1.3 && cyc > 0.5 ? sin(cyc * 30) * 0.04 : 0))
        let d = Pen(g: b, k: 31), trim = Color(hex: 0xfbf6ea)
        d.p([(-1.0, -1.25), (-0.62, -1.78), (0, -1.96), (0.62, -1.78), (1.0, -1.25)], Color(hex: 0xe0584a)); d.r(-1.0, -1.25, 2.0, 1.25, 0.05, Color(hex: 0xe0584a))
        d.r(0.6, -1.25, 0.4, 1.25, 0.03, Color(hex: 0xc4483a))
        d.l([(-1.14, -1.16), (-0.66, -1.85), (0, -2.05), (0.66, -1.85), (1.14, -1.16)], Color(hex: 0x8f3a2e), 0.16)
        d.e(0, -1.52, 0.2, 0.2, trim); d.e(0, -1.52, 0.13, 0.13, Color(hex: 0x4a2a22))
        d.r(-0.6, -1.06, 1.2, 1.06, 0.05, trim); d.r(-0.53, -1.0, 1.06, 1.0, 0.03, Color(hex: 0x4a2a22))
        if o > 0.05 {
            var f = b; f.clip(to: Path(CGRect(x: -0.53 * 31, y: -31, width: 1.06 * 31, height: 31)))
            f.translateBy(x: 0, y: -31 * 0.46 - abs(sin(t * 5)) * 2 * o + (1 - o) * 8); f.scaleBy(x: 0.4 + 0.6 * o, y: 0.4 + 0.6 * o)
            WhoSoundPlay.face(Pen(g: f, k: 12.5), 3, t: t, talk: cyc > 2.2 && cyc < 3)
        }
        for s in [-1.0, 1.0] {
            let w = 0.53 * (1 - o * 0.85), x0 = s < 0 ? -0.53 : 0.53 - w
            d.r(x0, -1.0, w, 1.0, 0.02, Color(hex: 0xd9503c)); d.l([(x0 + w * 0.1, -0.92), (x0 + w * 0.9, -0.08)], trim, 0.06); d.l([(x0 + w * 0.9, -0.92), (x0 + w * 0.1, -0.08)], trim, 0.06)
        }
        if cyc > 0.5 && cyc < 1.4 { let n = g.pen(80, 30 - (cyc - 0.5) * 10, k: 1); n.e(0, 0, 4, 3.2, Color.ink.opacity(1.4 - cyc), -0.4); n.r(2.8, -11, 1.6, 11, 0.5, Color.ink.opacity(1.4 - cyc)) }
    }
}
