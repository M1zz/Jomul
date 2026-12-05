import SwiftUI

/// 코코코 몸 놀이: 우리를 보고 선 큰 곰. 눈·귀·코·입·배·손·발을 누르면 이름을 말해 주고 그 자리가 움직인다
/// (눈 깜빡, 귀 쫑긋, 코 빵, 입 아, 배 출렁, 손 흔들, 발 쿵). 가끔 곰이 "코코코 눈!" 하고 묻고 그 자리가 은은히 빛난다.
/// 맞게 누르면 좋아하지만, 어디를 눌러도 늘 대답한다(틀림 없음).
final class BodyPlay: ToyModel {
    /// 0 눈, 1 귀, 2 코, 3 입, 4 배, 5 손, 6 발
    private static let names: [(ko: String, en: String, ask: String)] = [
        ("눈", "eyes", "Where are the eyes?"), ("귀", "ears", "Where are the ears?"), ("코", "nose", "Where is the nose?"), ("입", "mouth", "Where is the mouth?"),
        ("배", "tummy", "Where is the tummy?"), ("손", "hand", "Where are the hands?"), ("발", "foot", "Where are the feet?")]
    /// 누르는 자리(곰 단위 k, 발밑이 원점): 부위, x, y, 반지름
    private static let spots: [(part: Int, x: Double, y: Double, r: Double)] = [
        (0, -0.27, -2.12, 0.24), (0, 0.27, -2.12, 0.24), (1, -0.5, -2.5, 0.3), (1, 0.5, -2.5, 0.3), (2, 0, -1.93, 0.19), (3, 0, -1.68, 0.21),
        (4, 0, -0.9, 0.5), (5, -0.98, -0.78, 0.36), (5, 0.98, -0.78, 0.36), (6, -0.42, -0.1, 0.34), (6, 0.42, -0.1, 0.34)]

    private var clock = Clock(), sparks = Sparks()
    private var W = 0.0, H = 0.0
    private var act = [Double](repeating: 9, count: 7), side = [Double](repeating: 1, count: 7)
    private var ask = -1, askIn = 6.0, askAge = 0.0, lastAsk = -1, hop = 9.0, giggle = 9.0
    private var look = CGPoint.zero

    private var k: Double { min(W * 0.36, H * 0.27) }
    private var feet: CGPoint { CGPoint(x: W / 2, y: H * 0.88) }

    func tick(_ date: Date, _ size: CGSize) {
        W = Double(size.width); H = Double(size.height)
        let dt = clock.step(date); sparks.tick(dt)
        for i in 0..<7 { act[i] += dt }
        hop += dt; giggle += dt
        look.x *= 1 - min(1, dt * 1.5); look.y *= 1 - min(1, dt * 1.5)
        if ask < 0 {
            askIn -= dt
            if askIn <= 0 { var a = Int.random(in: 0..<7); if a == lastAsk { a = (a + 1) % 7 }; ask = a; lastAsk = a; askAge = 0; call() }   // 곰이 묻는다
        } else { askAge += dt; if askAge > 9 { askAge = 0; call() } }      // 기다리다 한 번 더 불러 준다(재촉은 아님)
    }
    private func call() {
        let n = Self.names[ask]
        Say.it(ko: "코코코 \(n.ko)!", en: n.ask); S.glass(PENTA[6], 0.4)
    }

    private func react(_ part: Int, _ s: Double, _ p: CGPoint) {
        act[part] = 0; side[part] = s
        let n = Self.names[part]
        switch part {
        case 0: S.tick(4); S.glass(PENTA[7], 0.4)
        case 1: S.boing(PENTA[6], 0.5)
        case 2: S.boing(150, 0.9); S.squish(0.6)
        case 3: S.pop(); S.drop(PENTA[3], 0.5)
        case 4: S.drum(95, 0.8); S.boing(110, 0.4)
        case 5: S.glass(PENTA[5], 0.5); S.glass(PENTA[8], 0.3)
        default: S.thock(); S.drum(70, 0.9)
        }
        Haptic.buzz(part == 6 || part == 4 ? 10 : 6)
        if part == ask {                                                 // 물은 데를 눌렀다
            ask = -1; askIn = Double.random(in: 6...9); hop = 0
            Cheer.win(&sparks, p.x, p.y)
            Say.it(ko: "\(n.ko)! 잘했어요!", en: "\(n.en)! Well done!")
        } else {
            Say.it(ko: n.ko, en: n.en)
            sparks.add(part == 4 ? 1 : 0, p.x, p.y - 20, vy: -110, life: 0.8, c: [Color.mustard, .coral, .sky][part % 3])
        }
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        Backdrops.room(ctx, W, H, wall: 0xf7ead2, floor: 0xd9b98a, floorY: 0.84)
        let T = clock.T, f = feet, k = k
        let brown = Color(hex: 0xa9764a), brownD = Color(hex: 0x8a5c38), tan = Color(hex: 0xe6c79c), dark = Color(hex: 0x4a3a2e)
        func a(_ i: Int) -> Double { act[i] < 0.7 ? act[i] / 0.7 : 0 }      // 0…1로 지나가는 반응
        func kick(_ i: Int) -> Double { sin(a(i) * .pi) }
        let jump = hop < 1.2 ? abs(sin(hop * 7)) * k * 0.14 * (1 - hop / 1.2) : 0
        let gig = giggle < 0.5 ? sin(giggle * 40) * 0.03 * (1 - giggle / 0.5) : 0
        Backdrops.shadow(ctx, f.x, f.y + k * 0.03, k * 1.0)
        if ask >= 0 {                                                    // 물은 자리가 은은히 빛난다
            for s in Self.spots where s.part == ask {
                let r = k * s.r * (1.5 + sin(T * 4) * 0.2)
                ctx.fill(ellipsePath(f.x + s.x * k, f.y + s.y * k - jump, r, r), with: .radialGradient(Gradient(colors: [Color.mustard.opacity(0.9), Color.mustard.opacity(0)]),
                    center: CGPoint(x: f.x + s.x * k, y: f.y + s.y * k - jump), startRadius: r * 0.4, endRadius: r))
            }
        }
        var g = ctx
        g.translateBy(x: f.x, y: f.y - jump); g.rotate(by: .radians(gig + sin(T * 1.3) * 0.006))
        g.volume(CGRect(x: -k * 1.3, y: -k * 2.9, width: k * 2.6, height: k * 2.9)) { l in
            let d = Pen(g: l, k: k), breathe = 1 + sin(T * 1.8) * 0.012
            for s in [-1.0, 1.0] {                                       // 발: 누른 쪽이 들렸다 쿵
                let up = side[6] == s ? kick(6) * 0.3 : 0
                d.e(s * 0.42, -0.12 - up, 0.32, 0.18, brownD); d.e(s * 0.42, -0.1 - up, 0.17, 0.09, tan)
            }
            for s in [-1.0, 1.0] {                                       // 팔과 손: 누른 쪽이 흔든다
                let wave = side[5] == s && a(5) > 0 ? 1.9 * min(1, a(5) * 4) * min(1, (1 - a(5)) * 4) + sin(a(5) * 22) * 0.3 : 0
                let arm = d.turned(s * 0.62, -1.4, s * (-0.42 - wave))
                arm.e(0, 0.36, 0.2, 0.46, brown); arm.e(0, 0.74, 0.19, 0.17, brownD); arm.e(0, 0.76, 0.1, 0.08, tan)
            }
            d.e(0, -0.92, 0.76 * breathe, 0.8, brown)
            let tj = a(4) > 0 ? sin(a(4) * 26) * 0.1 * (1 - a(4)) : 0       // 배가 출렁
            d.e(0, -0.86, 0.47 * (1 + tj) * breathe, 0.5 * (1 - tj), tan); d.e(0, -0.62, 0.04, 0.03, brownD)
            for s in [-1.0, 1.0] {                                       // 귀가 쫑긋
                let wg = a(1) > 0 ? sin(a(1) * 24) * 0.09 * (1 - a(1)) : 0
                d.e(s * (0.5 + wg), -2.5 - abs(wg) * 0.8, 0.23, 0.23, brown); d.e(s * (0.5 + wg), -2.5 - abs(wg) * 0.8, 0.12, 0.12, tan)
            }
            d.e(0, -2.0, 0.7, 0.62, brown); d.e(0, -1.84, 0.32, 0.25, tan)
            let blink = a(0) > 0 && (a(0) < 0.3 || (a(0) > 0.5 && a(0) < 0.8)) || T.truncatingRemainder(dividingBy: 4.2) < 0.12
            if blink { for s in [-1.0, 1.0] { d.l([(s * 0.27 - 0.1, -2.12), (s * 0.27 + 0.1, -2.12)], .ink, 0.05) } }
            else {
                for s in [-1.0, 1.0] { d.e(s * 0.27, -2.12, 0.1, 0.115, .ink); d.e(s * 0.27 - 0.03 + look.x * 0.03, -2.16 + look.y * 0.03, 0.035, 0.035, .white) }
            }
            d.blush(0, -1.93, 0.47)
            let hk = kick(2)                                             // 코가 빵
            d.e(0, -1.94, 0.1 * (1 + hk * 0.7), 0.07 * (1 + hk * 0.5), dark); d.e(-0.03, -1.96, 0.03, 0.02, .white.opacity(0.6))
            let mo = kick(3)                                             // 입이 아
            if mo > 0.05 { d.e(0, -1.7, 0.1 + mo * 0.06, mo * 0.13, dark); d.e(0, -1.7 + mo * 0.07, 0.06, mo * 0.05, .coral) }
            else { d.smile(0, -1.76, 0.1) }
        }
        sparks.draw(ctx)
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        guard phase == .began else { return }
        let f = feet, k = k
        let x = (p.x - f.x) / k, y = (p.y - f.y) / k
        look = CGPoint(x: clamp(x, -1, 1), y: clamp(y + 2, -1, 1))
        var best = -1, score = 1.3                                       // 반지름에 견준 거리가 가장 가까운 부위(넉넉하게)
        for (i, s) in Self.spots.enumerated() {
            let q = hypot(x - s.x, y - s.y) / max(s.r, 30 / k)
            if q < score { score = q; best = i }
        }
        if best >= 0 { let s = Self.spots[best]; react(s.part, s.x < 0 ? -1 : 1, p); return }
        if abs(x) < 0.85, y > -2.7, y < 0.1 {                            // 곰의 다른 데: 간질간질
            giggle = 0; S.boing(PENTA[5], 0.4); S.tick(3); Haptic.buzz(5); sparks.hearts(p.x, p.y - 20, n: 1)
        } else { S.tick(Int.random(in: 0...4)); sparks.add(0, p.x, p.y, vy: -90, life: 0.6); Haptic.buzz(3) }
    }
}

extension Play {
    static let body = Play(id: "body", name: "코코코 몸 놀이", hint: "곰의 눈, 코, 입을 눌러 봐요.", make: { BodyPlay() }) { g, t in
        let d = g.pen(50, 86, k: 30), brown = Color(hex: 0xa9764a), tan = Color(hex: 0xe6c79c)
        for s in [-1.0, 1.0] { d.e(s * 0.62, -1.75 - abs(sin(t * 3)) * 0.06, 0.26, 0.26, brown) }
        d.e(0, -1.0, 0.95, 0.85, brown); d.e(0, -0.75, 0.42, 0.32, tan)
        d.e(0, -0.88, 0.14 * (1 + abs(sin(t * 2)) * 0.5), 0.1, .ink); d.eyes(0, -1.2, 0.36, 0.09); d.smile(0, -0.66, 0.12)
    }
}
