import SwiftUI

/// 하나 둘 셋: 과수원의 큰 나무에 열매가 N개 열려 있다(1→5로 늘고, 그 뒤로는 아무 수나. 넓은 화면에서는 일곱까지).
/// 열매를 누르면 꼭지가 똑 떨어져 바구니로 톡 들어가며 나무 팻말에 큰 숫자가 나타나고 "하나, 둘…" 하고 세어 준다(소리도 한 음씩 올라간다).
/// 팻말 아래 빈 칸이 딴 만큼 채워진다. 다 따면 "모두 셋!" 하고 다람쥐와 병아리가 폴짝폴짝 좋아한다. 그리고 새 열매가 열린다.
final class CountPlay: ToyModel {
    private struct Apple { var slot: Int; var state = 0; var t = 0.0; var seat = 0; var grow = QcSpring(); var delay = 0.0; var spin = 0.0 }   // state: 0 나무, 1 떨어지는 중, 2 바구니
    private static let words: [(ko: String, en: String)] = [("하나", "one"), ("둘", "two"), ("셋", "three"), ("넷", "four"), ("다섯", "five"), ("여섯", "six"), ("일곱", "seven")]
    private static let spots: [(Double, Double)] = [(-0.5, -0.25), (0.42, -0.4), (0.02, 0.1), (-0.42, 0.45), (0.5, 0.36), (-0.04, -0.66), (0.06, 0.66)]
    private static let fruit: [UInt32] = [0xe8604a, 0xf5c93a, 0x9ccf5a, 0xf28a3a]
    private static let leaves: [UInt32] = [0x5fbf7a, 0x4fb8a0, 0x7fc66a]

    private var clock = Clock(), sparks = Sparks(), taps = QcTaps(), props = QcProps(), laidFor = CGSize.zero
    private var W = 0.0, H = 0.0
    private var u: Double { Qc.unit(W, H) }
    private var n = 1, apples: [Apple] = [], picked = 0, round = 0, look = 0
    private var numPop = QcSpring(1), sway = QcSpring(), catchS = QcSpring(1), signW = 9.0, endIn = -1.0, doneT = -1.0, leaving = -1.0, sunPop = 9.0
    private var hop = [9.0, 9.0], lastPick = CGPoint.zero

    private var big: Bool { Qc.big(W, H) }
    private var wide: Bool { W > H * 1.15 && !big }
    private var maxN: Int { big ? 7 : 5 }
    private var R: Double { wide ? min(W * 0.2, H * 0.31) : min(W * 0.4, H * 0.26, 225) }
    private var crown: CGPoint { wide ? CGPoint(x: W * 0.27, y: H * 0.42) : CGPoint(x: W * (big && W > H ? 0.46 : 0.5), y: H * (big ? 0.31 : 0.33)) }
    private var gy: Double { wide ? H * 0.74 : crown.y + R * 1.32 }
    private var bw: Double { wide ? min(78, H * 0.2) : (big ? 150 : clamp(u * 0.2, 60, 84)) }
    private var basket: CGPoint { wide ? CGPoint(x: W * 0.56, y: H * 0.91) : CGPoint(x: crown.x - min(W * 0.17, 190), y: H * (big ? 0.82 : 0.885)) }
    private var sb: Double { wide ? min(124, H * 0.36) : (big ? 176 : clamp(u * 0.3, 100, 124)) }                // 팻말 판 한 변
    private var signFoot: CGPoint { wide ? CGPoint(x: W * 0.84, y: H * 0.94) : CGPoint(x: crown.x + min(W * 0.27, 240), y: H * (big ? 0.86 : 0.93)) }
    private var board: CGPoint { CGPoint(x: signFoot.x, y: signFoot.y - sb * (wide ? 1.05 : 1.2)) }
    private var ar: Double { clamp(R * 0.21, 32, 44) }
    private var fk: Double { clamp(u * 0.09, 32, 50) }
    private func friend(_ i: Int) -> CGPoint {
        if i == 1 { return CGPoint(x: board.x + sb * 0.22, y: board.y - sb * 0.5) }                             // 병아리는 팻말 위에
        return wide ? CGPoint(x: W * 0.41, y: H * 0.93) : CGPoint(x: basket.x - bw * 0.72, y: gy + (basket.y - bw * 0.8 - gy) * 0.5)
    }
    private func onTree(_ a: Apple) -> CGPoint {
        let s = Self.spots[a.slot]
        return CGPoint(x: crown.x + s.0 * R * 0.82, y: crown.y + s.1 * R * 0.8 + ar * 0.3)
    }
    private func inBasket(_ i: Int) -> CGPoint {
        let s: (Double, Double) = n <= 5 ? [(-0.58, 0), (0, 0), (0.58, 0), (-0.29, 1), (0.29, 1)][i] : [(-0.66, 0), (-0.22, 0), (0.22, 0), (0.66, 0), (-0.42, 1), (0, 1), (0.42, 1)][i]
        return CGPoint(x: basket.x + s.0 * bw * catchS.x, y: basket.y - bw * 0.66 - s.1 * ar * 0.95)
    }
    private func pos(_ a: Apple) -> CGPoint {
        let p = onTree(a), q = inBasket(a.seat)
        switch a.state {
        case 0: return CGPoint(x: p.x + sway.x * R * (0.6 + Self.spots[a.slot].1 * -0.5), y: p.y + sin(clock.T * 2 + Double(a.slot)) * 2)
        case 1:
            let e = a.t, hang = min(1, e / 0.18), f = max(0, (e - 0.18) / 0.82)                                // 꼭지가 늘어났다 똑
            return CGPoint(x: p.x + (q.x - p.x) * Qc.smooth(f), y: p.y + hang * ar * 0.25 * (f > 0 ? 0 : 1) + (q.y - p.y) * f * f - sin(f * .pi) * ar * 1.3)
        default:
            let j = a.t < 0.5 ? abs(sin(a.t * 14)) * ar * 0.35 * (1 - a.t / 0.5) : 0
            let out = leaving >= 0 ? Qc.smooth(leaving - Double(a.seat) * 0.07) : 0
            return CGPoint(x: q.x + out * bw * (a.seat % 2 == 0 ? -1.2 : 1.2), y: q.y - j - sin(out * .pi) * bw * 0.9 + out * bw * 0.4)
        }
    }

    private func layProps() {
        props = QcProps(); laidFor = CGSize(width: W, height: H)
        guard big else { return }
        props.add(.tree, W * 0.08, gy + 26, 86); props.add(.tree, W * 0.93, gy + 14, 74); props.add(.pine, W * 0.82, gy + 4, 56)
        props.add(.hive, W * 0.2, gy + 50, 44); props.add(.bee, W * 0.26, gy - 60, 20)
        props.add(.sheep, W * 0.88, H * 0.72, 50)
        props.add(.mushroom, W * 0.07, H * 0.8, 34); props.add(.mushroom, W * 0.13, H * 0.84, 24)
        props.add(.snail, W * 0.9, H * 0.92, 30); props.add(.butterfly, W * 0.74, H * 0.5, 22); props.add(.bird, W * 0.16, H * 0.2, 26, flip: true)
    }

    private func newRound() {
        var next = round < 5 ? round + 1 : Int.random(in: 1...maxN)
        if round >= 5, next == n { next = next % maxN + 1 }
        n = next; look = round
        apples = Array(0..<maxN).shuffled().prefix(n).enumerated().map { Apple(slot: $1, delay: 0.25 + Double($0) * 0.12) }
        picked = 0; endIn = -1; leaving = -1; numPop = QcSpring(0)
        sway.kick(0.5); S.squish(0.4)
    }

    func tick(_ date: Date, _ size: CGSize) {
        let first = W == 0
        W = Double(size.width); H = Double(size.height)
        if laidFor != size { layProps() }
        if first {
            if Qc.demo > 0 { round = 2 }
            newRound()
            if Qc.demo > 0 {                                             // (확인용) 1: 셋 가운데 둘 딴 모습, 2: 다 딴 모습
                for i in apples.indices { apples[i].delay = 0; apples[i].grow.x = 1 }
                let k = Qc.demo == 2 ? 3 : 2
                for i in 0..<k { apples[i].state = 2; apples[i].seat = i; apples[i].t = 9 }
                picked = k; numPop.x = 1
                if Qc.demo == 2 { doneT = -99 } else { apples[2].state = 1; apples[2].seat = 2; apples[2].t = 0.55; picked = 3 }
            }
        }
        let dt = clock.step(date); sparks.tick(dt); taps.tick(dt); props.tick(dt)
        signW += dt; sunPop += dt
        numPop.step(1, dt, k: 260, c: 12); sway.step(0, dt, k: 60, c: 5); catchS.step(1, dt, k: 300, c: 10)
        for i in 0..<2 { hop[i] += dt; if doneT >= 0 || doneT < -50, hop[i] > 0.55 + Double(i) * 0.13 { hop[i] = 0 } }
        for i in apples.indices {
            if apples[i].delay > 0 { apples[i].delay -= dt; if apples[i].delay <= 0 { S.pop() } } else { apples[i].grow.step(1, dt, k: 240, c: 11) }
            if apples[i].state == 2 { apples[i].t += dt }
            guard apples[i].state == 1, Qc.demo != 1 else { continue }
            apples[i].t += dt / 0.62; apples[i].spin += dt * 5
            if apples[i].t >= 1 {                                        // 바구니에 톡
                apples[i].state = 2; apples[i].t = 0; catchS.x = 1.1; catchS.kick(-1); S.thock(); S.wood(PENTA[min(9, apples[i].seat + 1)], 0.5); Haptic.buzz(6)
                if !apples.contains(where: { $0.state != 2 }) { endIn = 0.7 }
            }
        }
        if endIn > 0 {
            endIn -= dt
            if endIn <= 0 {                                              // 다 땄다: 모두 몇 개
                doneT = 0; numPop.x = 1.5; Cheer.win(&sparks, board.x, board.y)
                sparks.burst(basket.x, basket.y - bw, n: 10, kind: 4, speed: 260)
                let w = Self.words[n - 1]; Say.it(ko: "모두 \(w.ko)!", en: "\(w.en) in all!")
            }
        }
        if doneT >= 0 { doneT += dt; if doneT > 2.9 { doneT = -1; leaving = 0; S.boing(PENTA[2], 0.4) } }
        if leaving >= 0 { leaving += dt / 0.6; if leaving > 1.5 { round += 1; newRound() } }                     // 바구니를 비우고 새 열매
    }

    private func orchard(_ ctx: GraphicsContext, _ T: Double) {
        let y = gy - (wide ? H * 0.16 : R * 0.42)                         // 땅이 시작되는 높이(나무는 그 앞에 선다)
        ctx.fill(Path(CGRect(x: -BLEED, y: -BLEED, width: W + BLEED * 2, height: H + BLEED * 2)), with: .linearGradient(
            Gradient(colors: [Color(hex: 0xbfe3f2), Color(hex: 0xf3f8ee)]), startPoint: CGPoint(x: 0, y: -BLEED * 0.3), endPoint: CGPoint(x: 0, y: y)))
        let sp = wide ? CGPoint(x: W * 0.62, y: H * 0.2) : CGPoint(x: W * 0.86, y: H * (big ? 0.13 : 0.14))
        Qc.sun(ctx, sp.x, sp.y, u * 0.055 * (1 + Qc.wobble(sunPop, dur: 0.5, freq: 22) * 0.12), t: T + (sunPop < 1.2 ? (1.2 - sunPop) * 6 : 0))
        for i in 0..<(big ? 5 : 3) {
            let span = W + 360, x = (T * (6 + Double(i) * 3) + Double(i) * span * 0.41).truncatingRemainder(dividingBy: span) - 180
            Qc.cloud(ctx, x, H * (0.12 + 0.075 * Double(i % 3) + 0.03 * Double(i / 3)), u * (0.045 - 0.007 * Double(i % 3)), 0.85)
        }
        Qc.hill(ctx, W, H, y: y + 4, amp: u * 0.16, phase: 2.2, Color(hex: 0xc6e9c4), bumps: 1.2)
        Qc.hill(ctx, W, H, y: y + 4, amp: u * 0.08, phase: 5.0, Color(hex: 0xaee0b2), bumps: 2.3)
        for i in 0..<(big ? 9 : 5) {                                     // 멀리 줄지어 선 과일나무
            let x = W * (0.04 + Double(i) * (big ? 0.118 : 0.23)), s = u * 0.035
            if abs(x - crown.x) < R * 0.5 { continue }
            ctx.fill(Qc.rrect(x - s * 0.12, y - s * 0.9, s * 0.24, s, 2), with: .color(Color(hex: 0x9a7a5a)))
            ctx.fill(ellipsePath(x, y - s * 1.5, s * 0.9, s * 0.85), with: .color(Color(hex: 0x8fd0a0)))
            for q in [(-0.3, -1.6), (0.35, -1.35), (0.0, -1.1)] { ctx.fill(ellipsePath(x + q.0 * s, y + q.1 * s, s * 0.14, s * 0.14), with: .color(Color(hex: Self.fruit[look % 4], opacity: 0.8))) }
        }
        ctx.fill(Path(CGRect(x: -BLEED, y: y, width: W + BLEED * 2, height: H - y + BLEED)), with: .linearGradient(
            Gradient(colors: [Color(hex: 0xa5dcab), Color(hex: 0x8dd09a)]), startPoint: CGPoint(x: 0, y: y), endPoint: CGPoint(x: 0, y: H)))
        for j in 0..<4 {                                                 // 잔디 깎은 결
            let yy = y + (H - y) * (0.12 + Double(j) * 0.25)
            ctx.fill(ellipsePath(W / 2, yy + (H - y) * 0.2, W * 0.9 + BLEED, (H - y) * 0.11), with: .color(.white.opacity(0.07)))
        }
        for i in 0..<(big ? 26 : 12) {                                   // 풀포기와 들꽃
            let fx = (Double(i) * 0.618 + 0.11).truncatingRemainder(dividingBy: 1), fy = (Double(i) * 0.39 + 0.13).truncatingRemainder(dividingBy: 1)
            let x = fx * W, yy = y + 26 + fy * (H - y - 20)
            if abs(x - basket.x) < bw * 1.25 && abs(yy - basket.y + bw * 0.3) < bw * 0.8 { continue }
            if i % 3 == 1 { Qc.flower(ctx, x, yy, u * 0.034, [Color.white, Color(hex: 0xf9d862), Color(hex: 0xf0a9b4)][i % 5 % 3], t: T) }
            else { Qc.tuft(ctx, x, yy, u * 0.036, Color(hex: 0x6fc088), t: T) }
        }
    }

    private func drawTree(_ ctx: GraphicsContext, _ T: Double) {
        let c = crown, r = R, lean = sway.x * 0.09 + sin(T * 1.1) * 0.006
        Qc.contact(ctx, c.x, gy, r * 0.85, 0.24)
        var tg = ctx
        tg.translateBy(x: c.x, y: gy); tg.rotate(by: .radians(lean)); tg.translateBy(x: -c.x, y: -gy)
        tg.volume(CGRect(x: c.x - r * 1.2, y: c.y - r * 1.2, width: r * 2.4, height: gy - c.y + r * 1.2)) { l in
            let d = Pen(g: { var q = l; q.translateBy(x: c.x, y: self.gy); return q }(), k: r), hgt = (gy - c.y) / r
            let bark = Color(hex: 0x8a5c38), barkD = Color(hex: 0x70482a)
            d.p([(-0.2, 0), (-0.13, -hgt * 0.5), (-0.15, -hgt), (0.15, -hgt), (0.13, -hgt * 0.5), (0.2, 0)], bark)     // 줄기
            d.p([(0.03, 0), (0.05, -hgt), (0.15, -hgt), (0.13, -hgt * 0.5), (0.2, 0)], barkD)
            d.p([(-0.2, 0), (-0.36, 0.03), (-0.16, -0.14)], bark); d.p([(0.2, 0), (0.36, 0.03), (0.16, -0.14)], barkD)   // 뿌리
            d.l([(-0.04, -hgt * 0.3), (-0.06, -hgt * 0.55)], barkD.opacity(0.6), 0.025); d.e(-0.03, -hgt * 0.7, 0.045, 0.06, barkD)
        }
        var cg = ctx                                                     // 잎 뭉치는 줄기보다 더 크게 흔들린다(뒤따르는 움직임)
        cg.translateBy(x: c.x, y: gy); cg.rotate(by: .radians(lean * 1.5)); cg.translateBy(x: -c.x, y: -gy)
        let hex = Self.leaves[look % 3]
        cg.volume(CGRect(x: c.x - r * 1.2, y: c.y - r * 1.2, width: r * 2.4, height: r * 2.4)) { l in
            let blobs: [(Double, Double, Double)] = [(0, 0, 0.92), (-0.62, 0.36, 0.5), (0.62, 0.34, 0.52), (0.0, -0.5, 0.6), (-0.55, -0.3, 0.46), (0.55, -0.32, 0.46), (0, 0.5, 0.56)]
            for q in blobs { l.fill(ellipsePath(c.x + q.0 * r, c.y + q.1 * r + r * 0.06, q.2 * r, q.2 * r * 0.9), with: .color(Qc.tone(hex, 0.86))) }
            for (i, q) in blobs.enumerated() { let b = 1 + sin(T * 1.3 + Double(i) * 1.9) * 0.012; l.fill(ellipsePath(c.x + q.0 * r, c.y + q.1 * r, q.2 * r * b, q.2 * r * 0.88 * b), with: .color(Qc.c(hex))) }
            for q in [(-0.3, -0.48, 0.34), (0.38, -0.1, 0.26), (-0.5, 0.2, 0.22)] { l.fill(ellipsePath(c.x + q.0 * r, c.y + q.1 * r, q.2 * r, q.2 * r * 0.7), with: .color(Qc.tone(hex, 1.18))) }
            for i in 0..<9 {                                             // 잎사귀 무늬
                let a = Double(i) * 2.4, rad = r * (0.3 + 0.07 * Double(i % 5)), x = c.x + cos(a) * rad * 1.3, y = c.y + sin(a) * rad
                l.fill(ellipsePath(x, y, r * 0.07, r * 0.035, a + sin(T * 2 + a) * 0.2), with: .color(Qc.tone(hex, 0.8).opacity(0.7)))
            }
        }
    }

    private func drawFruit(_ ctx: GraphicsContext, _ p: CGPoint, _ q: Double, _ hex: UInt32, rot: Double = 0, stretch: Double = 1) {
        ctx.volume(CGRect(x: p.x - q, y: p.y - q, width: q * 2, height: q * 2)) { l in
            let d = Pen(g: { var g = l; g.translateBy(x: p.x, y: p.y); g.rotate(by: .radians(rot)); g.scaleBy(x: 2 - stretch, y: stretch); return g }(), k: q)
            d.l([(0, -0.62), (0.1, -1.12)], .walnut, 0.11); d.e(0.4, -1.0, 0.32, 0.15, Color(hex: 0x4fa873), -0.4); d.l([(0.18, -0.95), (0.6, -1.06)], Color(hex: 0x3f8f60), 0.035)
            for s in [-1.0, 1.0] { d.e(s * 0.3, 0.1, 0.68, 0.88, Qc.tone(hex, 0.84)) }
            for s in [-1.0, 1.0] { d.e(s * 0.3 - 0.04, 0.03, 0.66, 0.84, Qc.c(hex)) }
            d.e(0, -0.62, 0.2, 0.08, Qc.tone(hex, 0.8)); d.e(-0.48, -0.3, 0.17, 0.26, .white.opacity(0.45), 0.5); d.e(0.52, 0.42, 0.1, 0.07, .white.opacity(0.2))
        }
    }

    /// 팻말: 큰 숫자와, 딴 만큼 채워지는 칸
    private func drawSign(_ ctx: GraphicsContext, _ T: Double, _ fc: UInt32) {
        let f = signFoot, b = board, s = sb, wob = Qc.wobble(signW, dur: 0.5, freq: 24) * 0.06
        Qc.contact(ctx, f.x, f.y, s * 0.3, 0.24)
        var g = ctx; g.translateBy(x: f.x, y: f.y); g.rotate(by: .radians(wob)); g.translateBy(x: -f.x, y: -f.y)
        g.volume(CGRect(x: b.x - s, y: b.y - s, width: s * 2, height: f.y - b.y + s)) { l in
            l.fill(Qc.rrect(f.x - s * 0.07, b.y, s * 0.14, f.y - b.y, s * 0.03), with: .color(Color(hex: 0xa87c4a)))
            l.fill(Qc.rrect(f.x + s * 0.01, b.y, s * 0.06, f.y - b.y, s * 0.03), with: .color(Color(hex: 0x8a6238)))
            l.fill(Qc.rrect(b.x - s / 2, b.y - s / 2 + s * 0.05, s, s, s * 0.14), with: .color(Color(hex: 0xb58a58)))
            l.fill(Qc.rrect(b.x - s / 2, b.y - s / 2, s, s * 0.97, s * 0.14), with: .color(.maple))
            Qc.grain(l, CGRect(x: b.x - s / 2, y: b.y - s / 2, width: s, height: s * 0.97), n: 4, seed: 3, o: 0.08)
            for sx in [-1.0, 1.0] { l.fill(ellipsePath(b.x + sx * s * 0.4, b.y - s * 0.4, s * 0.025, s * 0.025), with: .color(Color(hex: 0x8a6238))) }
        }
        let per = n <= 5 ? n : 4, dot = min(s * 0.085, s * 0.7 / Double(per) / 2.4), rows = n <= 5 ? 1 : 2      // 칸: 아직은 움푹, 따면 열매 색
        for j in 0..<n {
            let row = j / per, inRow = row == 0 ? min(n, per) : n - per
            let x = b.x + (Double(j % per) - Double(inRow - 1) / 2) * dot * 2.7, y = b.y + s * (rows == 1 ? 0.34 : 0.27) + Double(row) * dot * 2.5
            let on = j < picked, popd = on && j == picked - 1 ? max(1, numPop.x) : 1.0
            g.fill(ellipsePath(x, y, dot, dot), with: .color(Color(hex: 0xc9a06c, opacity: 0.55)))
            if on { g.fill(ellipsePath(x, y, dot * popd, dot * popd), with: .color(Qc.c(fc))); g.fill(ellipsePath(x - dot * 0.3, y - dot * 0.3, dot * 0.3, dot * 0.3), with: .color(.white.opacity(0.4))) }
        }
        if picked > 0 {
            let done = doneT >= 0 || doneT < -50, sc = max(0.2, numPop.x) * (done ? 1 + abs(sin(T * 5)) * 0.07 : 1)
            var ng = g; ng.translateBy(x: b.x, y: b.y - s * 0.1); ng.scaleBy(x: sc, y: sc); ng.rotate(by: .radians((numPop.x - 1) * 0.3))
            ng.draw(Text(verbatim: "\(picked)").font(Theme.display(s * 0.62)).foregroundColor(Color(hex: 0x2f3b55, opacity: 0.15)), at: CGPoint(x: 1.5, y: 3))
            ng.draw(Text(verbatim: "\(picked)").font(Theme.display(s * 0.62)).foregroundColor(done ? .coral : .ink), at: .zero)
        }
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        let T = clock.T, b = basket, w = bw, fc = Self.fruit[look % 4]
        orchard(ctx, T)
        props.draw(ctx, t: T, only: [.tree, .pine, .hive, .bee, .bird])
        drawTree(ctx, T)
        props.draw(ctx, t: T, except: [.tree, .pine, .hive, .bee, .bird])
        taps.draw(ctx)
        drawSign(ctx, T, fc)
        let done = doneT >= 0 || doneT < -50
        for i in 0..<2 {                                                 // 구경하는 친구들
            let f = friend(i), a = hop[i] < 0.45 ? hop[i] / 0.45 : 0, up = sin(a * .pi) * fk * (done ? 0.9 : 0.6)
            let sq = a > 0 ? 1 + sin(a * .pi * 2) * 0.08 : 1 + sin(T * 2 + Double(i)) * 0.015
            let face = i == 0 ? lastPick.x > f.x || picked == 0 : board.x > crown.x
            if i == 0 { Qc.contact(ctx, f.x, f.y + 2, fk * (0.9 - up / fk * 0.3), 0.2) }
            ctx.thing(i == 0 ? .squirrel : .chick, f.x, f.y - up, k: fk * (i == 0 ? 1 : 0.92), t: T, a: a, flip: i == 0 ? face : !face, sx: 2 - sq, sy: sq, shadow: false)
        }
        Qc.contact(ctx, b.x, b.y, w * 1.25, 0.26)
        let cs = catchS.x                                                // 바구니 뒤판 → 열매 → 앞판
        ctx.fill(ellipsePath(b.x, b.y - w * 0.72, w * 1.06 * cs, w * 0.22), with: .color(Color(hex: 0x8a6238)))
        for a in apples.sorted(by: { ($0.state == 2 ? 0 : 1, -$0.seat / 10, $0.seat) < ($1.state == 2 ? 0 : 1, -$1.seat / 10, $1.seat) }) where a.state == 2 {
            let out = leaving >= 0 ? Qc.smooth(leaving - Double(a.seat) * 0.07) : 0
            let jig = done ? abs(sin(T * 6 + Double(a.seat) * 0.9)) * ar * 0.12 : 0, p = pos(a)
            drawFruit(ctx, CGPoint(x: p.x, y: p.y - jig), ar * (1 - out * 0.9), fc, rot: Double(a.seat % 3 - 1) * 0.15 + out * 3)
        }
        ctx.volume(CGRect(x: b.x - w * 1.2, y: b.y - w, width: w * 2.4, height: w * 1.1)) { l in    // 바구니 앞판(엮은 결)
            let d = Pen(g: { var g = l; g.translateBy(x: b.x, y: b.y); g.scaleBy(x: cs, y: 2 - cs); return g }(), k: w)
            let body = d.path([(-1.05, -0.68), (1.05, -0.68), (0.84, -0.06), (0.74, 0), (-0.74, 0), (-0.84, -0.06)])
            d.g.fill(body, with: .color(Color(hex: 0xd9ad74)))
            var wg = d.g; wg.clip(to: body)
            for (j, y) in [-0.6, -0.42, -0.24, -0.06].enumerated() {
                for i in -6...6 {
                    let x = (Double(i) + (j % 2 == 0 ? 0 : 0.5)) * 0.34
                    wg.fill(Qc.rrect((x - 0.15) * w, y * w - w * 0.07, 0.3 * w, 0.15 * w, 0.06 * w), with: .color(Color(hex: (i + j) % 2 == 0 ? 0xe6c08a : 0xc99a62)))
                }
            }
            wg.fill(Path(CGRect(x: 0.45 * w, y: -0.7 * w, width: 0.7 * w, height: 0.72 * w)), with: .color(Color(hex: 0x6b4526, opacity: 0.14)))
            d.r(-1.12, -0.8, 2.24, 0.2, 0.1, Color(hex: 0xb58a58)); d.r(-1.12, -0.8, 2.24, 0.09, 0.05, Color(hex: 0xc99a62))
        }
        for a in apples where a.state != 2 {                             // 나무에 달린 것과 떨어지는 것
            let p = pos(a), g = max(0, a.grow.x)
            if a.state == 0 {
                if g < 0.02 { continue }
                let hint = picked == 0 && doneT < 0 && clock.T > 4 ? max(0, sin(T * 2.4 - Double(a.slot))) * 0.06 : 0    // 처음엔 살짝 부풀며 손짓
                drawFruit(ctx, p, ar * g * (1 + hint), fc, rot: sway.x * 2 + sin(T * 1.7 + Double(a.slot) * 2) * 0.06)
            } else {
                let f = max(0, (a.t - 0.18) / 0.82), st = a.t < 0.18 ? 1 + a.t / 0.18 * 0.18 : 1 + f * 0.12
                drawFruit(ctx, p, ar, fc, rot: f * 2.5 * (a.seat % 2 == 0 ? 1 : -1), stretch: st)
            }
        }
        sparks.draw(ctx)
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        guard phase == .began else { return }
        let ready = apples.indices.filter { apples[$0].state == 0 && apples[$0].delay <= 0 }
        let near = ready.min { hypot(pos(apples[$0]).x - p.x, pos(apples[$0]).y - p.y) < hypot(pos(apples[$1]).x - p.x, pos(apples[$1]).y - p.y) }
        if let i = near, hypot(pos(apples[i]).x - p.x, pos(apples[i]).y - p.y) < max(46, ar * 1.5) {
            apples[i].state = 1; apples[i].t = 0; apples[i].seat = picked; picked += 1; numPop = QcSpring(0.3); numPop.kick(6); sway.kick(p.x < crown.x ? 0.5 : -0.5)
            lastPick = p
            S.pop(); S.pluck(PENTA[min(9, picked + 1)], 0.8); Haptic.buzz(7)   // 한 음씩 올라간다
            let w = Self.words[picked - 1]; Say.it(ko: w.ko, en: w.en)
            hop = [0, -0.12]
            for j in 0..<4 { sparks.add(4, p.x, p.y, vx: Double(j - 2) * 70 + 35, vy: -130, life: 0.9, c: Color(hex: Self.leaves[look % 3]), size: 0.8) }
            return
        }
        for i in 0..<2 where hypot(friend(i).x - p.x, friend(i).y - fk * 0.8 - p.y) < max(46, fk * 1.2) {
            hop[i] = 0; S.pop(); S.boing(PENTA[5 + i * 2], 0.4); sparks.hearts(friend(i).x, friend(i).y - fk * 2, n: 1); Haptic.buzz(4); return
        }
        if abs(p.x - board.x) < sb * 0.6, p.y > board.y - sb * 0.6, p.y < signFoot.y {    // 팻말: 지금 몇 개인지 다시 말해 준다
            signW = 0; S.wood(PENTA[3], 0.6); Haptic.buzz(5)
            if picked > 0 { numPop.kick(5); let w = Self.words[picked - 1]; Say.it(ko: w.ko, en: w.en) }
            return
        }
        if abs(p.x - basket.x) < bw * 1.2, abs(p.y - (basket.y - bw * 0.4)) < bw * 0.8 {
            catchS.x = 1.08; catchS.kick(-1.5); S.boing(PENTA[2], 0.5); S.wood(PENTA[0], 0.4); Haptic.buzz(5)
            for i in apples.indices where apples[i].state == 2 { apples[i].t = 0 }
            return
        }
        if hypot(p.x - crown.x, p.y - crown.y) < R * 1.05 {              // 나뭇잎을 흔든다
            sway.kick(p.x < crown.x ? 0.9 : -0.9); S.squish(0.5); S.tick(1); Haptic.buzz(4)
            for j in 0..<5 { sparks.add(4, p.x + Double(j - 2) * 14, p.y, vx: Double(j - 2) * 60, vy: -60, life: 1.1, c: Color(hex: Self.leaves[(look + j) % 3]), size: 0.8) }
            return
        }
        if abs(p.x - crown.x) < R * 0.22, p.y > crown.y, p.y < gy { sway.kick(0.4); S.knock(.wood, 0.6); Haptic.buzz(5); return }   // 줄기: 통
        let sp = wide ? CGPoint(x: W * 0.62, y: H * 0.2) : CGPoint(x: W * 0.86, y: H * (big ? 0.13 : 0.14))
        if hypot(p.x - sp.x, p.y - sp.y) < max(44, u * 0.1) { sunPop = 0; S.glass(PENTA[7], 0.5); S.glass(PENTA[9], 0.3); Haptic.buzz(5); sparks.burst(sp.x, sp.y, n: 8, speed: 150, colors: [.mustard, .white]); return }
        if props.tap(p, &sparks) { return }
        taps.add(p, .white); S.tick(Int.random(in: 0...4)); Haptic.buzz(3)
        if p.y > gy - R * 0.4 { for j in 0..<3 { sparks.add(4, p.x, p.y, vx: Double(j - 1) * 70, vy: -150, life: 0.6, c: Color(hex: 0x6fc088), size: 0.6) } } else { sparks.add(0, p.x, p.y, vy: -90, life: 0.6, c: .white) }
    }
}

extension Play {
    static let count = Play(id: "count", name: "하나 둘 셋", hint: "사과를 따며 수를 세요.", make: { CountPlay() }) { g, t in
        let cyc = t.truncatingRemainder(dividingBy: 4.5), d = g.pen(42, 86, k: 21)
        d.p([(-0.22, 0), (-0.14, -1.3), (0.14, -1.3), (0.22, 0)], Color(hex: 0x8a5c38)); d.p([(0.03, 0), (0.05, -1.3), (0.14, -1.3), (0.22, 0)], Color(hex: 0x70482a))
        let sw = sin(t * 1.4) * 0.02
        for q in [(0.0, -2.1, 1.2), (-0.8, -1.75, 0.62), (0.8, -1.8, 0.64), (0.0, -2.75, 0.7)] { d.e(q.0 + sw, q.1 + 0.07, q.2, q.2 * 0.9, Color(hex: 0x4fa873)) }
        for q in [(0.0, -2.1, 1.2), (-0.8, -1.75, 0.62), (0.8, -1.8, 0.64), (0.0, -2.75, 0.7)] { d.e(q.0 + sw, q.1, q.2, q.2 * 0.88, Color(hex: 0x5fbf7a)) }
        d.e(-0.35 + sw, -2.65, 0.4, 0.26, Color(hex: 0x7fd092))
        let fall = clamp((cyc - 1.2) / 0.6, 0, 1), back = cyc > 3.8                                        // 하나가 똑 떨어져 바구니로
        func apple(_ x: Double, _ y: Double, _ s: Double = 1) { d.e(x, y + 0.03, 0.3 * s, 0.3 * s, Color(hex: 0xc4483a)); d.e(x - 0.02, y, 0.29 * s, 0.28 * s, .coral); d.e(x - 0.1, y - 0.1, 0.08 * s, 0.1 * s, .white.opacity(0.5)); d.l([(x, y - 0.26 * s), (x + 0.05, y - 0.42 * s)], .walnut, 0.05) }
        apple(-0.6 + sw, -2.25); apple(0.55 + sw, -2.5)
        let ax = 0.1 + (1.75 - 0.1) * fall, ay = -1.65 + (-0.72 + 1.65) * fall * fall - sin(fall * .pi) * 0.4
        if !back { apple(ax, ay) } else { apple(0.1 + sw, -1.65, clamp((cyc - 3.8) / 0.3, 0, 1)) }
        let sq = cyc > 1.8 && cyc < 2.1 ? 1 + sin((cyc - 1.8) / 0.3 * .pi) * 0.1 : 1.0
        let bk = g.pen(42 + 1.75 * 21, 86, k: 21 * sq)
        bk.p([(-0.62, -0.6), (0.62, -0.6), (0.5, 0), (-0.5, 0)], Color(hex: 0xd9ad74)); bk.r(-0.68, -0.68, 1.36, 0.17, 0.08, Color(hex: 0xb58a58))
        for y in [-0.36, -0.16] { bk.l([(-0.52, y), (0.52, y)], Color(hex: 0xc99a62), 0.05) }
    }
}
