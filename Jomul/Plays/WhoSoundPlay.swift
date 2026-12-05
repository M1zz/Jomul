import SwiftUI

/// 누구 소리일까: 닫힌 헛간이 흔들리며 안에서 울음소리가 난다. 아래 그림 카드 셋 가운데 맞는 동물을 누르면
/// 문이 활짝 열리고 그 동물이 나와 제 이름을 말한다. 틀린 카드는 살짝 흔들리고 소리가 다시 난다(벌 없음).
/// 헛간을 누르면 소리를 다시 들려준다.
final class WhoSoundPlay: ToyModel {
    private static let names: [(ko: String, en: String)] = [("토끼", "rabbit"), ("염소", "goat"), ("말", "horse"), ("돼지", "pig"), ("젖소", "cow"), ("고양이", "cat")]
    private var clock = Clock(), sparks = Sparks()
    private var W = 0.0, H = 0.0
    private var answer = 0, cards = [0, 1, 2], last = -1, round = 0
    private var open = 0.0, found = false, doneT = -1.0
    private var shake = 9.0, cryIn = 0.9, idle = 0.0, sayIn = -1.0, hop = 9.0
    private var wig = [9.0, 9.0, 9.0]

    private var bk: Double { min(W * 0.26, H * 0.2) }                    // 헛간 크기 단위
    private var barn: CGPoint { CGPoint(x: W / 2, y: H * 0.6) }          // 헛간 발밑
    private var cs: Double { min(W * 0.26, H * 0.3, 130) }               // 카드 한 변
    private func card(_ i: Int) -> CGPoint { CGPoint(x: W * (0.2 + 0.3 * Double(i)), y: H * 0.8) }

    private func newRound() {
        var pool = Array(0..<6).shuffled()
        if pool[0] == last { pool.swapAt(0, 1) }
        answer = pool[0]; last = answer
        cards = Array(pool.prefix(3)).shuffled()
        found = false; cryIn = 0.9; idle = 0
    }

    /// 헛간 안에서 운다
    private func cry() {
        idle = 0; shake = 0
        if answer == 5 { S.mew() } else { S.animal(answer) }
        for j in 0..<3 { sparks.add(5, barn.x + Double(j - 1) * bk * 0.5, barn.y - bk * 2.1, vx: Double(j - 1) * 30, vy: -60 - Double(j) * 14, life: 1.3) }
        Haptic.buzz(5)
    }

    func tick(_ date: Date, _ size: CGSize) {
        let first = W == 0
        W = Double(size.width); H = Double(size.height)
        if first { newRound() }
        let dt = clock.step(date); sparks.tick(dt)
        shake += dt; hop += dt; idle += dt
        for i in 0..<3 { wig[i] += dt }
        open += ((found ? 1 : 0) - open) * min(1, dt * 7)
        if cryIn > 0 { cryIn -= dt; if cryIn <= 0 { cry() } }
        if sayIn > 0 { sayIn -= dt; if sayIn <= 0 { let n = Self.names[answer]; Say.it(ko: n.ko, en: n.en); hop = 0 } }
        if !found, idle > 7 { cry() }                                   // 가만히 있으면 한 번 더 들려준다
        if doneT >= 0 { doneT += dt; if doneT > 2.8 { doneT = -1; round += 1; newRound() } }
    }

    /// 동물 얼굴(가운데가 원점, 머리 반지름이 1쯤). talk이면 입을 벌린다.
    static func face(_ d: Pen, _ a: Int, t: Double, talk: Bool = false) {
        let white = Color(hex: 0xfbf6ea), pink = Color(hex: 0xf0a9b4), dark = Color(hex: 0x4a3a2e)
        switch a {
        case 0:   // 토끼: 긴 귀
            for s in [-1.0, 1.0] {
                d.e(s * 0.34, -1.02, 0.2, 0.55, white, s * (0.12 + sin(t * 2) * 0.04)); d.e(s * 0.34, -1.0, 0.09, 0.38, pink, s * 0.12)
            }
            d.e(0, 0, 0.82, 0.74, white); d.e(0, 0.12, 0.07, 0.05, pink)
        case 1:   // 염소: 뿔과 수염
            for s in [-1.0, 1.0] {
                d.l([(s * 0.25, -0.7), (s * 0.42, -1.12), (s * 0.7, -1.25)], Color(hex: 0xb99a72), 0.13)
                d.e(s * 0.8, -0.3, 0.32, 0.14, Color(hex: 0xe0d2b4), s * 0.4)
            }
            d.p([(-0.2, 0.75), (0.2, 0.75), (0, 1.22)], white)
            d.e(0, 0, 0.66, 0.85, Color(hex: 0xf1e7d2)); d.e(0, 0.4, 0.36, 0.3, white); d.e(0, 0.28, 0.1, 0.06, dark)
        case 2:   // 말: 긴 얼굴과 갈기
            let brown = Color(hex: 0xa8703e)
            for s in [-1.0, 1.0] { d.p([(s * 0.26, -0.75), (s * 0.5, -1.3), (s * 0.64, -0.6)], brown) }
            d.e(0, -0.1, 0.62, 0.85, brown); d.e(0, -0.88, 0.3, 0.26, dark); d.e(0, 0.5, 0.48, 0.38, Color(hex: 0xe0c49a))
            for s in [-1.0, 1.0] { d.e(s * 0.18, 0.44, 0.05, 0.07, dark) }
        case 3:   // 돼지: 납작코
            let pinkD = Color(hex: 0xe58f9e)
            for s in [-1.0, 1.0] { d.p([(s * 0.42, -0.6), (s * 0.88, -0.98), (s * 0.82, -0.3)], pinkD) }
            d.e(0, 0, 0.86, 0.78, pink); d.e(0, 0.2, 0.34, 0.24, pinkD)
            for s in [-1.0, 1.0] { d.e(s * 0.12, 0.2, 0.05, 0.08, Color(hex: 0xb8606e)) }
        case 4:   // 젖소: 얼룩과 뿔
            for s in [-1.0, 1.0] {
                d.l([(s * 0.4, -0.68), (s * 0.56, -1.08)], Color(hex: 0xe6d9a8), 0.13); d.e(s * 0.9, -0.38, 0.3, 0.15, white, s * 0.3)
            }
            d.e(0, 0, 0.8, 0.78, white); d.e(-0.4, -0.3, 0.3, 0.34, .ink, 0.3); d.e(0, 0.42, 0.5, 0.3, pink)
            for s in [-1.0, 1.0] { d.e(s * 0.2, 0.36, 0.05, 0.07, Color(hex: 0xb8606e)) }
        default:  // 고양이: 세모 귀와 수염
            let orange = Color(hex: 0xf2a24a)
            for s in [-1.0, 1.0] {
                d.p([(s * 0.3, -0.6), (s * 0.74, -1.15), (s * 0.82, -0.3)], orange); d.p([(s * 0.46, -0.62), (s * 0.7, -0.98), (s * 0.74, -0.5)], pink)
            }
            d.e(0, 0, 0.84, 0.74, orange)
            for x in [-0.16, 0.0, 0.16] { d.l([(x, -0.7), (x, -0.5)], Color(hex: 0xd9822e), 0.07) }
            for s in [-1.0, 1.0] { d.l([(s * 0.5, 0.14), (s * 1.08, 0.04)], white, 0.035); d.l([(s * 0.5, 0.24), (s * 1.05, 0.3)], white, 0.035) }
            d.e(0, 0.1, 0.07, 0.05, pink)
        }
        let ey = [-0.12, -0.2, -0.3, -0.2, -0.15, -0.1][a], my = [0.24, 0.48, 0.66, 0.54, 0.56, 0.22][a]
        d.eyes(0, ey, 0.32, 0.085); d.blush(0, ey + 0.26, 0.56)
        if talk { d.e(0, my + 0.04, 0.12, 0.1 + abs(sin(t * 14)) * 0.07, dark) } else { d.smile(0, my, 0.12) }
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        Backdrops.outdoor(ctx, W, H, hz: 0.58, t: clock.T)
        let k = bk, b = barn, T = clock.T
        Backdrops.shadow(ctx, b.x, b.y + k * 0.03, k * 1.35)
        var g = ctx
        g.translateBy(x: b.x, y: b.y)
        g.rotate(by: .radians(shake < 0.7 ? sin(shake * 34) * 0.035 * (1 - shake / 0.7) : sin(T * 1.6) * 0.004))
        let jump = hop < 0.5 ? abs(sin(hop / 0.5 * .pi)) * k * 0.14 : 0
        g.volume(CGRect(x: -k * 1.3, y: -k * 2.3, width: k * 2.6, height: k * 2.3)) { l in
            let d = Pen(g: l, k: k), trim = Color(hex: 0xfbf6ea), roof = Color(hex: 0x8f3a2e)
            d.p([(-1.05, -1.3), (-0.65, -1.85), (0, -2.05), (0.65, -1.85), (1.05, -1.3)], .coral)
            d.r(-1.05, -1.3, 2.1, 1.3, 0.04, .coral)
            d.l([(-1.2, -1.2), (-0.7, -1.92), (0, -2.14), (0.7, -1.92), (1.2, -1.2)], roof, 0.14)
            d.e(0, -1.58, 0.2, 0.2, trim); d.e(0, -1.58, 0.13, 0.13, Color(hex: 0x4a2a22))
            d.r(-0.6, -1.1, 1.2, 1.1, 0.04, trim); d.r(-0.55, -1.05, 1.1, 1.05, 0.03, Color(hex: 0x4a2a22))
            if open > 0.04 {                                             // 문 안의 동물
                var a = l; a.translateBy(x: 0, y: -k * 0.45 - jump); a.opacity = min(1, open * 2)
                Self.face(Pen(g: a, k: k * 0.42), answer, t: T, talk: sayIn < 0 && hop < 0.9)
            }
            for s in [-1.0, 1.0] {                                       // 양쪽으로 열리는 문짝
                let w = 0.55 * (1 - open * 0.86), x0 = s < 0 ? -0.55 : 0.55 - w
                d.r(x0, -1.05, w, 1.05, 0.02, Color(hex: 0xd9503c))
                d.l([(x0 + w * 0.1, -0.95), (x0 + w * 0.9, -0.1)], trim, 0.05); d.l([(x0 + w * 0.9, -0.95), (x0 + w * 0.1, -0.1)], trim, 0.05)
            }
        }
        for i in 0..<cards.count {                                       // 그림 카드
            let c = card(i), right = cards[i] == answer
            var cg = ctx
            cg.translateBy(x: c.x, y: c.y + sin(T * 2 + Double(i)) * 2 - (found && right ? abs(sin(T * 5)) * cs * 0.1 : 0))
            cg.rotate(by: .radians(wig[i] < 0.5 ? sin(wig[i] * 30) * 0.13 * (1 - wig[i] / 0.5) : 0))
            if found && !right { cg.opacity = 0.45 }
            cg.volume(CGRect(x: -cs / 2, y: -cs / 2, width: cs, height: cs)) { l in
                l.fill(Path(roundedRect: CGRect(x: -cs / 2, y: -cs / 2, width: cs, height: cs), cornerRadius: cs * 0.18), with: .color(.cream))
                l.fill(Path(roundedRect: CGRect(x: -cs * 0.43, y: -cs * 0.43, width: cs * 0.86, height: cs * 0.86), cornerRadius: cs * 0.13),
                       with: .color([Color.sky, .mustard, .sage][i].opacity(0.35)))
                var f = l; f.translateBy(x: 0, y: cs * 0.07)
                Self.face(Pen(g: f, k: cs * 0.27), cards[i], t: T)
            }
        }
        sparks.draw(ctx)
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        guard phase == .began else { return }
        let b = barn, k = bk
        for i in 0..<cards.count where abs(p.x - card(i).x) < cs * 0.57 && abs(p.y - card(i).y) < cs * 0.62 {
            wig[i] = 0
            if found { S.pop(); Haptic.buzz(4) }
            else if cards[i] == answer {                                 // 맞았다: 문이 열린다
                found = true; cryIn = -1; S.thock(); S.knock(.wood, 0.7)
                Cheer.win(&sparks, b.x, b.y - k); sayIn = 0.5; doneT = 0
            } else { Cheer.nope(); cryIn = 0.55 }                        // 아니야: 다시 들어 보자
            return
        }
        if abs(p.x - b.x) < k * 1.25, p.y < b.y + k * 0.15, p.y > b.y - k * 2.25 {
            if found { hop = 0; shake = 0; if answer == 5 { S.mew() } else { S.animal(answer) }; Haptic.buzz(5) } else { cry() }
            return
        }
        S.tick(Int.random(in: 0...4)); sparks.add(0, p.x, p.y, vy: -90, life: 0.6, c: .mustard); Haptic.buzz(3)
    }
}

extension Play {
    static let whosound = Play(id: "whosound", name: "누구 소리일까", hint: "소리를 듣고 누구인지 골라요.", make: { WhoSoundPlay() }) { g, t in
        let d = g.pen(50, 85, k: 27)
        d.p([(-1.1, -1.15), (0, -1.9), (1.1, -1.15)], Color(hex: 0x8f3a2e)); d.r(-0.92, -1.2, 1.84, 1.2, 0.05, .coral)
        d.r(-0.45, -0.88, 0.9, 0.88, 0.04, Color(hex: 0x4a2a22))
        WhoSoundPlay.face(g.pen(50, 85 - 27 * 0.42 - abs(sin(t * 2)) * 3, k: 10), 3, t: t)
    }
}
