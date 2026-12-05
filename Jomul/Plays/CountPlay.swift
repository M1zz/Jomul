import SwiftUI

/// 하나 둘 셋: 나무에 사과가 N개 열려 있다(1→5로 늘고, 그 뒤로는 아무 수나). 사과를 누르면 바구니로 톡 떨어지며
/// 큰 숫자가 나타나고 "하나, 둘…" 하고 세어 준다(소리도 한 음씩 올라간다). 다 따면 바구니에 모두 몇 개인지 숫자가 붙고
/// 동물 친구들이 폴짝폴짝 좋아한다. 그리고 새 나무가 온다.
final class CountPlay: ToyModel {
    private struct Apple { var slot: Int; var state = 0; var t = 0.0; var seat = 0 }   // state: 0 나무, 1 떨어지는 중, 2 바구니
    private static let words: [(ko: String, en: String)] = [("하나", "one"), ("둘", "two"), ("셋", "three"), ("넷", "four"), ("다섯", "five")]
    private static let spots: [(Double, Double)] = [(-0.5, -0.25), (0.42, -0.4), (0.02, 0.1), (-0.42, 0.45), (0.5, 0.36)]
    private static let fruit: [UInt32] = [0xe8604a, 0xf5c93a, 0x9ccf5a, 0xf28a3a]
    private static let leaves: [UInt32] = [0x5fbf7a, 0x4fb8a0, 0x7fc66a]

    private var clock = Clock(), sparks = Sparks()
    private var W = 0.0, H = 0.0
    private var u: Double { min(W, H) }
    private var n = 1, apples: [Apple] = [], picked = 0, round = 0, look = 0
    private var numPop = 9.0, grow = 0.0, shake = 9.0, jig = 9.0, endIn = -1.0, doneT = -1.0
    private var hop = [9.0, 9.0]

    private var wide: Bool { W > H * 1.15 }
    private var R: Double { min(W * 0.4, H * 0.26) }
    private var crown: CGPoint { wide ? CGPoint(x: W * 0.3, y: H * 0.38) : CGPoint(x: W * 0.5, y: H * 0.36) }
    private var gy: Double { wide ? H * 0.7 : H * 0.66 }
    private var basket: CGPoint { wide ? CGPoint(x: W * 0.6, y: H * 0.84) : CGPoint(x: W * 0.3, y: H * 0.88) }
    private var bw: Double { max(52, u * 0.15) }
    private var numAt: CGPoint { wide ? CGPoint(x: W * 0.84, y: H * 0.4) : CGPoint(x: W * 0.72, y: H * 0.8) }
    private var ar: Double { clamp(R * 0.17, 24, 46) }
    private func friend(_ i: Int) -> CGPoint { wide ? CGPoint(x: W * (0.78 + 0.13 * Double(i)), y: H * 0.9) : CGPoint(x: W * (i == 0 ? 0.1 : 0.9), y: gy + u * 0.06) }
    private func onTree(_ a: Apple) -> CGPoint {
        let s = Self.spots[a.slot]
        return CGPoint(x: crown.x + s.0 * R * 0.82, y: crown.y + s.1 * R * 0.82 + ar * 0.5)
    }
    private func inBasket(_ i: Int) -> CGPoint {
        CGPoint(x: basket.x + [-0.5, 0, 0.5, -0.25, 0.25][i] * bw, y: basket.y - bw * 0.62 - (i < 3 ? 0 : ar * 0.9))
    }
    private func pos(_ a: Apple) -> CGPoint {
        let p = onTree(a), q = inBasket(a.seat)
        switch a.state {
        case 0: return CGPoint(x: p.x + (shake < 0.5 ? sin(shake * 30 + Double(a.slot)) * 3 : 0), y: p.y + sin(clock.T * 2 + Double(a.slot)) * 2)
        case 1: return CGPoint(x: p.x + (q.x - p.x) * a.t, y: p.y + (q.y - p.y) * a.t * a.t - sin(a.t * .pi) * ar * 0.6)
        default: return CGPoint(x: q.x, y: q.y - (jig < 0.4 ? abs(sin(jig * 16)) * 5 : 0))
        }
    }

    private func newRound() {
        var next = round < 5 ? round + 1 : Int.random(in: 1...5)
        if round >= 5, next == n { next = next % 5 + 1 }
        n = next; look = round
        apples = Array(0..<5).shuffled().prefix(n).map { Apple(slot: $0) }
        picked = 0; grow = 0; endIn = -1
        S.squish(0.4)
    }

    func tick(_ date: Date, _ size: CGSize) {
        let first = W == 0
        W = Double(size.width); H = Double(size.height)
        if first { newRound() }
        let dt = clock.step(date); sparks.tick(dt)
        numPop += dt; shake += dt; jig += dt; grow = min(1, grow + dt * 3)
        for i in 0..<2 { hop[i] += dt; if doneT >= 0, hop[i] > 0.5 + Double(i) * 0.13 { hop[i] = 0 } }
        for i in apples.indices where apples[i].state == 1 {
            apples[i].t += dt / 0.5
            if apples[i].t >= 1 {                                        // 바구니에 톡
                apples[i].state = 2; jig = 0; S.thock(); Haptic.buzz(6)
                if !apples.contains(where: { $0.state != 2 }) { endIn = 0.8 }
            }
        }
        if endIn > 0 {
            endIn -= dt
            if endIn <= 0 {                                              // 다 땄다: 모두 몇 개
                doneT = 0; numPop = 0; Cheer.win(&sparks, basket.x, basket.y - bw)
                let w = Self.words[n - 1]; Say.it(ko: "모두 \(w.ko)!", en: "\(w.en) in all!")
            }
        }
        if doneT >= 0 { doneT += dt; if doneT > 2.7 { doneT = -1; round += 1; newRound() } }
    }

    private func numeral(_ ctx: GraphicsContext, _ v: Int, _ at: CGPoint, _ size: Double, _ c: Color) {
        ctx.draw(Text(verbatim: "\(v)").font(Theme.display(size)).foregroundColor(c), at: at)
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        Backdrops.outdoor(ctx, W, H, hz: (gy - H * 0.02) / H, t: clock.T)
        let T = clock.T, c = crown, r = R * (0.7 + 0.3 * grow), b = basket, w = bw
        let sway = shake < 0.5 ? sin(shake * 30) * 0.03 * (1 - shake / 0.5) : sin(T * 1.2) * 0.008
        Backdrops.shadow(ctx, c.x, gy, R * 0.7)
        var tg = ctx
        tg.translateBy(x: c.x, y: gy); tg.rotate(by: .radians(sway)); tg.translateBy(x: -c.x, y: -gy)
        tg.volume(CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: gy - c.y + r)) { l in    // 나무
            l.fill(Path(roundedRect: CGRect(x: c.x - R * 0.11, y: c.y, width: R * 0.22, height: gy - c.y), cornerRadius: R * 0.05), with: .color(.walnut))
            let leaf = Color(hex: Self.leaves[look % 3])
            l.fill(ellipsePath(c.x, c.y, r, r * 0.9), with: .color(leaf))
            for q in [(-0.62, 0.42, 0.5), (0.62, 0.4, 0.52), (0.0, -0.5, 0.62)] { l.fill(ellipsePath(c.x + q.0 * r, c.y + q.1 * r, q.2 * r, q.2 * r * 0.85), with: .color(leaf)) }
            l.fill(ellipsePath(c.x - r * 0.35, c.y - r * 0.5, r * 0.36, r * 0.24), with: .color(.white.opacity(0.22)))
        }
        for i in 0..<2 {                                                 // 구경하는 친구들
            let f = friend(i), a = hop[i] < 0.45 ? hop[i] / 0.45 : 0
            ctx.thing(i == 0 ? .squirrel : .chick, f.x, f.y - sin(a * .pi) * u * 0.05, k: u * (i == 0 ? 0.06 : 0.065), t: T, a: a, flip: i == 0)
        }
        Backdrops.shadow(ctx, b.x, b.y, w * 1.1)
        ctx.fill(Path(roundedRect: CGRect(x: b.x - w, y: b.y - w * 0.8, width: w * 2, height: w * 0.5), cornerRadius: w * 0.1), with: .color(Color(hex: 0x9a6a44)))
        let fc = Color(hex: Self.fruit[look % 4])
        for a in apples.sorted(by: { $0.state > $1.state || ($0.state == $1.state && $0.seat > $1.seat) }) {
            let p = pos(a), q = ar * (a.state == 0 ? grow : 1)
            ctx.volume(CGRect(x: p.x - q, y: p.y - q, width: q * 2, height: q * 2)) { l in
                let d = Pen(g: { var g = l; g.translateBy(x: p.x, y: p.y); return g }(), k: q)
                for s in [-1.0, 1.0] { d.e(s * 0.3, 0.05, 0.68, 0.9, fc) }
                d.l([(0, -0.7), (0.1, -1.15)], .walnut, 0.12); d.e(0.4, -1.0, 0.32, 0.15, Color(hex: 0x4fa873), -0.4)
                d.e(-0.45, -0.35, 0.2, 0.12, .white.opacity(0.5), -0.5)
            }
        }
        ctx.volume(CGRect(x: b.x - w, y: b.y - w * 0.7, width: w * 2, height: w * 0.7)) { l in   // 바구니 앞판
            let d = Pen(g: { var g = l; g.translateBy(x: b.x, y: b.y); return g }(), k: w)
            d.p([(-1.05, -0.66), (1.05, -0.66), (0.85, 0), (-0.85, 0)], .beech)
            for y in [-0.44, -0.22] { d.l([(-0.95, y), (0.95, y)], Color(hex: 0xb58a58), 0.05) }
            d.r(-1.1, -0.74, 2.2, 0.16, 0.08, Color(hex: 0xc99a62))
        }
        let big = u * 0.3, np = numAt
        if doneT >= 0 {                                                  // 바구니에 붙는 숫자표
            let s = 1 + max(0, 1 - numPop / 0.3) * 0.4, tag = max(40, w * 0.62) * s
            ctx.fill(ellipsePath(b.x, b.y - w * 0.3, tag, tag), with: .color(.cream))
            ctx.stroke(ellipsePath(b.x, b.y - w * 0.3, tag, tag), with: .color(.coral), lineWidth: 4)
            numeral(ctx, n, CGPoint(x: b.x, y: b.y - w * 0.3), max(60, tag * 1.4), .ink)
        }
        if picked > 0 {                                                  // 지금까지 센 수: 큰 숫자와 그만큼의 점
            let s = 1 + max(0, 1 - numPop / 0.3) * 0.35 + (doneT >= 0 ? abs(sin(T * 5)) * 0.06 : 0)
            numeral(ctx, picked, CGPoint(x: np.x, y: np.y), big * s, numPop < 0.3 ? .coral : .ink)
            for j in 0..<picked {
                let x = np.x + (Double(j) - Double(picked - 1) / 2) * big * 0.2
                ctx.fill(ellipsePath(x, np.y + big * 0.62, big * 0.07, big * 0.07), with: .color(fc))
            }
        }
        sparks.draw(ctx)
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        guard phase == .began else { return }
        let near = apples.indices.filter { apples[$0].state == 0 }.min { hypot(pos(apples[$0]).x - p.x, pos(apples[$0]).y - p.y) < hypot(pos(apples[$1]).x - p.x, pos(apples[$1]).y - p.y) }
        if let i = near, hypot(pos(apples[i]).x - p.x, pos(apples[i]).y - p.y) < max(44, ar * 1.6) {
            apples[i].state = 1; apples[i].seat = picked; picked += 1; numPop = 0; shake = 0.25
            S.pluck(PENTA[picked + 1], 0.8); Haptic.buzz(7)                // 한 음씩 올라간다
            let w = Self.words[picked - 1]; Say.it(ko: w.ko, en: w.en)
            hop = [0, 0.1]
            for j in 0..<3 { sparks.add(4, p.x, p.y, vx: Double(j - 1) * 80, vy: -120, life: 0.8, c: Color(hex: 0x5fbf7a)) }
            return
        }
        for i in 0..<2 where hypot(friend(i).x - p.x, friend(i).y - u * 0.05 - p.y) < max(44, u * 0.1) { hop[i] = 0; S.pop(); sparks.hearts(friend(i).x, friend(i).y - u * 0.14, n: 1); Haptic.buzz(4); return }
        if abs(p.x - basket.x) < bw * 1.2, abs(p.y - (basket.y - bw * 0.4)) < bw * 0.8 { jig = 0; S.boing(PENTA[2], 0.5); Haptic.buzz(5); return }
        if hypot(p.x - crown.x, p.y - crown.y) < R * 1.05 {              // 나뭇잎을 흔든다
            shake = 0; S.squish(0.5); Haptic.buzz(4)
            for j in 0..<4 { sparks.add(4, p.x, p.y, vx: Double(j - 2) * 60, vy: -60, life: 1.0, c: Color(hex: Self.leaves[j % 3])) }
            return
        }
        S.tick(Int.random(in: 0...4)); sparks.add(0, p.x, p.y, vy: -90, life: 0.6)
    }
}

extension Play {
    static let count = Play(id: "count", name: "하나 둘 셋", hint: "사과를 따며 수를 세요.", make: { CountPlay() }) { g, t in
        let d = g.pen(50, 85, k: 22)
        d.r(-0.14, -1.2, 0.28, 1.2, 0.05, .walnut); d.e(0, -2.0, 1.25, 1.1, Color(hex: 0x5fbf7a))
        for (i, q) in [(-0.6, -2.2), (0.5, -2.4), (0.05, -1.6)].enumerated() { d.e(q.0, q.1 + (i == 2 ? abs(sin(t * 2)) * 0.5 : 0), 0.26, 0.26, .coral) }
        d.p([(0.7, -0.5), (1.7, -0.5), (1.55, 0), (0.85, 0)], .beech)
    }
}
