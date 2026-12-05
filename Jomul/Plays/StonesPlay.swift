import SwiftUI

/// 징검다리: 개구리가 시냇가에 있고 돌 네댓 개가 지그재그로 놓였다. 돌이 차례로 반짝이며 짧은 가락을 들려주면,
/// 그 차례대로 돌을 톡톡 쳐서 개구리를 건네준다. 다른 돌을 치면 물결만 퐁 일고, 맞는 돌이 다시 반짝여 알려 준다.
/// 건너편에는 친구가 기다리고, 다음 판에는 돌이 하나 늘어 반대쪽으로 건넌다.
final class StonesPlay: ToyModel {
    private struct Ripple { var x: Double, y: Double; var t = 0.0; var big = 1.0 }
    private static let tunes = [[0, 2, 4, 5, 7, 9], [4, 2, 0, 2, 4, 5], [0, 4, 2, 5, 4, 7], [7, 5, 4, 2, 4, 5]]
    private static let friends: [K] = [.duck, .turtle, .chick, .snail]
    private var clock = Clock(), sparks = Sparks()
    private var W = 0.0, H = 0.0
    private var u: Double { min(W, H) }
    private var k: Double { u * 0.06 }
    private var wide: Bool { W > H }
    private var stones: [(f: Double, z: Double)] = [], bobs: [Double] = []
    private var ripples: [Ripple] = []
    private var round = 0, pos = 0, from = -1, to = -1, hopT = 1.0, stage = 0, doneT = -1.0
    private var demoT = -0.7, demoAt = -1, hintT = 9.0, idle = 0.0, croak = 9.0

    init() { newRound() }
    private func newRound() {
        let n = min(6, 4 + round), back = round % 2 == 1, side = Bool.random() ? 1.0 : -1.0
        stones = (0..<n).map { i in
            let g = Double(i + 1) / Double(n + 1)
            return (back ? 1 - g : g, side * (i % 2 == 0 ? 1 : -1) * Double.random(in: 0.65...1))
        }
        bobs = Array(repeating: 9, count: n)
        pos = 0; from = -1; to = -1; hopT = 1; stage = 0; doneT = -1; demoT = -0.7; demoAt = -1; hintT = 9; idle = 0
    }
    /// 냇물을 가로지르는 정도 f(0 이쪽 둑 … 1 건너편 둑)와 옆으로 비낀 정도 z
    private func point(_ f: Double, _ z: Double) -> CGPoint {
        wide ? CGPoint(x: W * (0.1 + 0.8 * f), y: H * 0.56 + z * H * 0.17) : CGPoint(x: W / 2 + z * W * 0.2, y: H * (0.87 - 0.66 * f))
    }
    /// 발 디딜 곳: -1 떠나는 둑, 0…n-1 돌, n 건너편 둑
    private func anchor(_ a: Int) -> CGPoint {
        let back = round % 2 == 1
        if a < 0 { return point(back ? 1 : 0, 0) }
        if a >= stones.count { return point(back ? 0 : 1, 0) }
        return point(stones[a].f, stones[a].z)
    }
    private var r: Double { u * 0.088 }
    private func note(_ i: Int) -> Double { PENTA[Self.tunes[round % Self.tunes.count][i % 6]] }

    func tick(_ date: Date, _ size: CGSize) {
        W = Double(size.width); H = Double(size.height)
        let dt = clock.step(date); sparks.tick(dt)
        hintT += dt; idle += dt; croak += dt
        for i in bobs.indices { bobs[i] += dt }
        for i in ripples.indices { ripples[i].t += dt }
        ripples.removeAll { $0.t > 1 }
        if hopT < 1 {
            hopT = min(1, hopT + dt / 0.36)
            if hopT >= 1 {   // 내려앉았다
                let p = anchor(to)
                if to >= 0, to < stones.count { ripples.append(Ripple(x: p.x, y: p.y)); bobs[to] = 0; S.drop(note(to), 0.5) }
                if stage == 1 { stage = 2; doneT = 0; Cheer.win(&sparks, p.x, p.y - k); sparks.hearts(p.x, p.y - k * 2.4, n: 4); S.animal(0) }
            }
        } else if stage == 0, pos == stones.count {   // 마지막 돌에서 둑으로 폴짝
            stage = 1; from = to; to = stones.count; hopT = 0; S.boing(PENTA[6], 0.5)
        }
        if doneT >= 0 { doneT += dt; if doneT > 2.7 { round += 1; newRound() } }
        // 가락 들려주기: 돌이 차례로 반짝인다. 한참 가만있으면 다시 들려준다
        if demoT < Double(stones.count) * 0.5 {
            demoT += dt
            let i = demoT < 0 ? -1 : Int(demoT / 0.5)
            if i != demoAt, i >= 0, i < stones.count { demoAt = i; S.bell(note(i), 0.45); bobs[i] = 0 }
        } else { demoAt = -1; if idle > 5, stage == 0 { demoT = Double(pos) * 0.5; idle = 0 } }
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        guard phase == .began else { return }
        idle = 0
        let fp = anchor(to)
        if hypot(p.x - fp.x, p.y - (fp.y - k)) < k * 1.6 { croak = 0; S.boing(PENTA[2], 0.6); Haptic.buzz(5); return }   // 개구리: 개굴
        let near = stones.indices.min { hypot(anchor($0).x - p.x, anchor($0).y - p.y) < hypot(anchor($1).x - p.x, anchor($1).y - p.y) }
        guard let i = near, hypot(anchor(i).x - p.x, anchor(i).y - p.y) < max(44, r * 1.5) else {   // 물이나 풀밭
            ripples.append(Ripple(x: p.x, y: p.y, big: 0.7)); S.drop(PENTA[clamp(Int(p.x / max(1, W) * 5), 0, 4)], 0.3); Haptic.buzz(3); return
        }
        if i == pos, stage == 0 {   // 맞는 돌: 개구리가 건너뛴다
            demoT = 99; demoAt = -1; from = to; to = i; hopT = 0; pos += 1
            S.pluck(note(i), 0.7); Cheer.good(i)
        } else {   // 다른 돌: 물결만 일고, 맞는 돌이 다시 반짝인다
            let q = anchor(i)
            ripples.append(Ripple(x: q.x, y: q.y, big: 1.3)); bobs[i] = 0; S.splash(0.35); Cheer.nope()
            for j in 0..<4 { sparks.add(3, q.x, q.y, vx: Double(j - 2) * 60 + 30, vy: -200, life: 0.6, c: .white) }
            if stage == 0, pos < stones.count { hintT = 0 }
        }
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        let all = CGRect(x: -BLEED, y: -BLEED, width: W + BLEED * 2, height: H + BLEED * 2)
        ctx.fill(Path(all), with: .color(Color(hex: 0xa8dfb4)))
        let water = wide ? CGRect(x: W * 0.17, y: -BLEED, width: W * 0.66, height: H + BLEED * 2) : CGRect(x: -BLEED, y: H * 0.25, width: W + BLEED * 2, height: H * 0.56)
        ctx.fill(Path(roundedRect: water.insetBy(dx: -6, dy: -6), cornerRadius: 30), with: .color(Color(hex: 0x8fd3a0)))
        ctx.fill(Path(roundedRect: water, cornerRadius: 26), with: .color(Color(hex: 0x8ecbe8)))
        var wctx = ctx; wctx.clip(to: Path(roundedRect: water, cornerRadius: 26))
        for i in 0..<12 {   // 흐르는 물결
            let fx = (Double(i) * 0.618 + clock.T * 0.03).truncatingRemainder(dividingBy: 1), fy = (Double(i) * 0.371).truncatingRemainder(dividingBy: 1)
            let p = wide ? CGPoint(x: water.minX + fy * water.width, y: fx * H) : CGPoint(x: fx * W, y: water.minY + fy * water.height)
            var wave = Path(); wave.move(to: CGPoint(x: p.x - u * 0.04, y: p.y)); wave.addQuadCurve(to: CGPoint(x: p.x + u * 0.04, y: p.y), control: CGPoint(x: p.x, y: p.y - u * 0.015))
            wctx.stroke(wave, with: .color(.white.opacity(0.45)), style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
        }
        for rp in ripples {
            let q = rp.t, rad = r * (0.6 + q * 1.4) * rp.big
            wctx.stroke(ellipsePath(rp.x, rp.y, rad, rad * 0.55), with: .color(.white.opacity(0.8 * (1 - q))), lineWidth: 3)
        }
        // 풀밭 꾸밈
        for (f, z, kind) in [(0.0, -1.9, K.flower), (1.0, 1.9, K.flower), (0.02, 1.8, K.mushroom), (0.98, -1.8, K.tree)] {
            let p = point(f, z); ctx.thing(kind, clamp(p.x, k, W - k), clamp(p.y, H * 0.2, H * 0.97), k: kind == .tree ? k * 0.9 : k * 0.6, t: clock.T)
        }
        // 돌
        let hint = hintT < 1.4 && stage == 0 && pos < stones.count
        for i in stones.indices {
            let p = anchor(i), on = to == i && hopT >= 1
            let dip = (bobs[i] < 0.5 ? sin(bobs[i] / 0.5 * .pi) * r * 0.12 : 0) + (on ? r * 0.06 : 0) + sin(clock.T * 1.6 + Double(i)) * r * 0.03
            let lit = demoAt == i || (hint && i == pos && sin(hintT * 12) > -0.3)
            ctx.stroke(ellipsePath(p.x, p.y + r * 0.2, r * 1.15, r * 0.7), with: .color(.white.opacity(0.5)), lineWidth: 2)
            if lit { ctx.fill(ellipsePath(p.x, p.y + dip, r * 1.45, r * 1.05), with: .color(Color.mustard.opacity(0.45))) }
            ctx.volume(CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2)) { l in
                l.fill(ellipsePath(p.x, p.y + dip + r * 0.12, r, r * 0.68), with: .color(Color(hex: 0x8f897f)))
                l.fill(ellipsePath(p.x, p.y + dip, r, r * 0.66), with: .color(lit ? Color(hex: 0xffe9a0) : (i < pos ? Color(hex: 0xd9d4c8) : Color(hex: 0xbdb8ad))))
                l.fill(ellipsePath(p.x - r * 0.3, p.y + dip - r * 0.2, r * 0.3, r * 0.13, -0.3), with: .color(.white.opacity(0.5)))
            }
        }
        // 기다리는 친구들과 개구리
        let back = round % 2 == 1, far = anchor(stones.count), home = anchor(-1)
        let wave = stage == 2 ? (doneT * 1.5).truncatingRemainder(dividingBy: 1) : 0
        ctx.thing(Self.friends[round % 4], far.x + (wide ? (back ? -1 : 1) : 1) * k * 1.5, far.y - abs(sin(clock.T * (stage == 2 ? 9 : 2.5))) * k * (stage == 2 ? 0.5 : 0.12), k: k, t: clock.T, a: wave, flip: wide && !back)
        if round > 0 { ctx.thing(Self.friends[(round - 1) % 4], home.x - (wide ? (back ? -1 : 1) : 1) * k * 1.5, home.y - abs(sin(clock.T * 2.2)) * k * 0.1, k: k, t: clock.T, flip: wide && back) }
        let a = anchor(from), b = anchor(to), e = hopT * hopT * (3 - 2 * hopT)
        let fx = a.x + (b.x - a.x) * e, fy = a.y + (b.y - a.y) * e - sin(hopT * .pi) * u * 0.13
        let squat = hopT < 1 ? 1 + sin(hopT * .pi) * 0.15 : 1 - (croak < 0.3 ? sin(croak / 0.3 * .pi) * 0.2 : 0) + sin(clock.T * 3) * 0.03
        ctx.thing(.frog, fx, fy + k * 0.15, k: k * 1.1, t: clock.T, a: stage == 2 ? wave : 0, sx: 2 - squat, sy: squat, shadow: hopT >= 1)
        sparks.draw(ctx)
    }
}

extension Play {
    static let stones = Play(id: "stones", name: "징검다리", hint: "반짝인 차례대로 돌을 눌러 개구리를 건네줘요.", make: { StonesPlay() }) { g, t in
        let n = Int(t * 1.3) % 3
        for (i, x) in [24.0, 50, 76].enumerated() {
            g.fill(ellipsePath(x, 84 - Double(i % 2) * 6, 12, 7), with: .color(i == n ? .mustard : Color(hex: 0xbdb8ad)))
        }
        let x = [24.0, 50, 76][n], y = 82 - Double(n % 2) * 6
        g.thing(.frog, x, y - abs(sin(t * 1.3 * .pi)) * 10, k: 10, t: t, shadow: false)
    }
}
