import SwiftUI

/// 징검다리: 개구리가 시냇가에 있고 돌 네댓 개가 지그재그로 놓였다. 돌이 차례로 반짝이며 짧은 가락을 들려주면,
/// 그 차례대로 돌을 톡톡 쳐서 개구리를 건네준다. 다른 돌을 치면 물결만 퐁 일고, 맞는 돌이 다시 반짝여 알려 준다.
/// 다 건너면 다음 판에는 돌이 하나 늘어 반대쪽으로 건넌다.
final class StonesPlay: ToyModel {
    private struct Ripple { var x: Double, y: Double; var t = 0.0; var big = 1.0 }
    private static let tunes = [[0, 2, 4, 5, 7, 9], [4, 2, 0, 2, 4, 5], [0, 4, 2, 5, 4, 7], [7, 5, 4, 2, 4, 5]]
    private var clock = Clock(), sparks = Sparks()
    private var W = 0.0, H = 0.0
    private var u: Double { Qe.unit(W, H) }
    private var k: Double { clamp(u * 0.075, 28, 42) }
    private var wide: Bool { W > H }
    private var pad: Bool { Qe.pad(W, H) }
    private var demoed = false
    private var stones: [(f: Double, z: Double)] = [], bobs: [Double] = []
    private var ripples: [Ripple] = []
    private var round = 0, pos = 0, from = -1, to = -1, hopT = 1.0, stage = 0, doneT = -1.0
    private var demoT = -0.7, demoAt = -1, hintT = 9.0, idle = 0.0, croak = 9.0
    private var rolls = Rolls()   // 화면이 돌면 돌들이 굴러서 제자리를 찾는다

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
        wide ? CGPoint(x: W / 2 + (f - 0.5) * min(W * 0.78, 1000), y: H * 0.56 + z * min(H * 0.17, 130)) : CGPoint(x: W / 2 + z * min(W * 0.2, 150), y: H * 0.54 + (0.5 - f) * min(H * 0.66, 860))
    }
    /// 발 디딜 곳: -1 떠나는 둑, 0…n-1 돌, n 건너편 둑
    private func anchor(_ a: Int) -> CGPoint {
        let back = round % 2 == 1
        if a < 0 { return point(back ? 1 : 0, 0) }
        if a >= stones.count { return point(back ? 0 : 1, 0) }
        return point(stones[a].f, stones[a].z)
    }
    private var r: Double { clamp(u * 0.1, 38, 56) }
    private func note(_ i: Int) -> Double { PENTA[Self.tunes[round % Self.tunes.count][i % 6]] }

    func tick(_ date: Date, _ size: CGSize) {
        W = Double(size.width); H = Double(size.height)
        let dt = clock.step(date); sparks.tick(dt)
        if !demoed {
            demoed = true
            if Qe.demo == 1 { pos = 2; from = 0; to = 1; hopT = 1; demoT = 99; hintT = 0.3 }                 // (확인용) 둘째 돌 위, 다음 돌이 반짝
            if Qe.demo == 2 { pos = stones.count; from = stones.count - 1; to = stones.count; hopT = 1; stage = 2; doneT = 0.2; demoT = 99 }   // (확인용) 다 건넜다
        }
        if Qe.demo == 1 { hintT = min(hintT, 0.5); idle = 0 } else if Qe.demo == 2 { doneT = min(doneT, 2) }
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
        rolls.track(size, dt, stones.indices.map { anchor($0) }, r: r)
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

    /// 냇물: 양쪽 둑이 구불구불한 띠(세로 화면은 가로로, 가로 화면은 세로로 흐른다)
    private func stream(inset: Double) -> Path {
        let a = point(0, 0), b = point(1, 0), m = r * 1.7 - inset
        var p = Path()
        func wob(_ t: Double, _ ph: Double) -> Double { sin(t / (u * 0.21) + ph) * r * 0.22 + sin(t / (u * 0.09) + ph * 2) * r * 0.08 }
        if wide {
            let x0 = min(a.x, b.x) + m, x1 = max(a.x, b.x) - m
            var y = -BLEED; p.move(to: CGPoint(x: x0 + wob(y, 0), y: y))
            while y <= H + BLEED { p.addLine(to: CGPoint(x: x0 + wob(y, 0), y: y)); y += 14 }
            while y >= -BLEED { p.addLine(to: CGPoint(x: x1 + wob(y, 2), y: y)); y -= 14 }
        } else {
            let y0 = min(a.y, b.y) + m, y1 = max(a.y, b.y) - m
            var x = -BLEED; p.move(to: CGPoint(x: x, y: y0 + wob(x, 0)))
            while x <= W + BLEED { p.addLine(to: CGPoint(x: x, y: y0 + wob(x, 0))); x += 14 }
            while x >= -BLEED { p.addLine(to: CGPoint(x: x, y: y1 + wob(x, 2))); x -= 14 }
        }
        p.closeSubpath()
        return p
    }

    private func drawBrook(_ ctx: GraphicsContext) {
        let T = clock.T
        Backdrops.plain(ctx, W, H, 0xb5e4b2)
        ctx.fill(stream(inset: -r * 0.3), with: .color(Color(hex: 0xe9dcb4)))                      // 모래 둑
        ctx.fill(stream(inset: -r * 0.12), with: .color(Color(hex: 0xb9e3ee)))                     // 얕은 물
        let water = stream(inset: r * 0.12)
        ctx.fill(water, with: .linearGradient(Gradient(colors: [Color(hex: 0x8fd0ea), Color(hex: 0x6fbde0)]), startPoint: .zero, endPoint: wide ? CGPoint(x: W, y: 0) : CGPoint(x: 0, y: H)))
        var wctx = ctx; wctx.clip(to: water)
        for i in 0..<(pad ? 22 : 12) {   // 흐르는 물결(도톰한 흰 줄)
            let fx = (Double(i) * 0.618 + T * 0.03).truncatingRemainder(dividingBy: 1), fy = (Double(i) * 0.371).truncatingRemainder(dividingBy: 1)
            let p = wide ? CGPoint(x: W * (0.12 + fy * 0.76), y: fx * H) : CGPoint(x: fx * W, y: H * (0.2 + fy * 0.66))
            var wave = Path(); wave.move(to: CGPoint(x: p.x - r * 0.4, y: p.y)); wave.addQuadCurve(to: CGPoint(x: p.x + r * 0.4, y: p.y), control: CGPoint(x: p.x, y: p.y - r * 0.16))
            wctx.stroke(wave, with: .color(.white.opacity(0.45)), style: StrokeStyle(lineWidth: 3.5, lineCap: .round))
        }
        for rp in ripples {
            let q = rp.t, rad = r * (0.6 + q * 1.4) * rp.big
            wctx.stroke(ellipsePath(rp.x, rp.y, rad, rad * 0.55), with: .color(.white.opacity(0.85 * (1 - q))), lineWidth: 4)
        }
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        let T = clock.T
        drawBrook(ctx)
        // 돌
        let hint = hintT < 1.4 && stage == 0 && pos < stones.count
        for i in stones.indices {
            let ctx = rolls.on(ctx, i)
            let p = anchor(i), on = to == i && hopT >= 1
            let dip = (bobs[i] < 0.5 ? sin(bobs[i] / 0.5 * .pi) * r * 0.14 : 0) + (on ? r * 0.06 : 0) + sin(T * 1.6 + Double(i)) * r * 0.03
            let lit = demoAt == i || (hint && i == pos && sin(hintT * 12) > -0.3), next = i == pos && stage == 0 && demoAt < 0 && hopT >= 1
            ctx.stroke(ellipsePath(p.x, p.y + r * 0.26, r * (1.16 + sin(T * 2 + Double(i)) * 0.03), r * 0.7), with: .color(.white.opacity(0.55)), lineWidth: 3.5)
            ctx.fill(ellipsePath(p.x, p.y + r * 0.3, r * 1.05, r * 0.62), with: .color(Color(hex: 0x3a7fae, opacity: 0.22)))
            if lit { Qe.glow(ctx, p.x, p.y + dip, r * 1.9, .mustard, t: T, o: 0.9) } else if next { Qe.glow(ctx, p.x, p.y + dip, r * 1.5, .white, t: T, o: 0.45) }
            let wob = 0.96 + Qg.rnd(i, 0.53) * 0.1, body: UInt32 = lit ? 0xffe9a0 : (i < pos ? 0xdcd6c8 : [0xc3bdb0, 0xb9b8b0, 0xc9c0ae][i % 3])
            var g = ctx; g.translateBy(x: p.x, y: p.y + dip); g.scaleBy(x: 1 + (bobs[i] < 0.5 ? sin(bobs[i] / 0.5 * .pi) * 0.05 : 0), y: 1)
            g.volume(CGRect(x: -r, y: -r, width: r * 2, height: r * 2)) { l in
                l.fill(ellipsePath(0, r * 0.16, r * wob, r * 0.68), with: .color(Qb.dark(body, 0.3)))
                Qe.solid(l, ellipsePath(0, 0, r * wob, r * 0.66), Color(hex: body), under: r * 0.08, shade: 0.1)
                l.fill(ellipsePath(-r * 0.32, -r * 0.24, r * 0.3, r * 0.12, -0.3), with: .color(.white.opacity(0.55)))
                for j in 0..<3 { l.fill(ellipsePath(r * (Qg.rnd(i * 3 + j, 0.37) - 0.4) * 1.1, r * (Qg.rnd(i * 3 + j, 0.71) - 0.4) * 0.5, r * 0.06, r * 0.04), with: .color(Qb.dark(body, 0.2).opacity(0.6))) }
                if i % 2 == 1, !lit { l.fill(ellipsePath(r * 0.5, r * 0.18, r * 0.3, r * 0.14, -0.2), with: .color(Color(hex: 0x7ccf9f, opacity: 0.9))); l.fill(ellipsePath(r * 0.28, r * 0.3, r * 0.16, r * 0.08), with: .color(Color(hex: 0x7ccf9f, opacity: 0.9))) }   // 이끼
            }
        }
        // 개구리
        let fk = k * 1.25
        let wave = stage == 2 ? (doneT * 1.5).truncatingRemainder(dividingBy: 1) : 0
        let a = anchor(from), b = anchor(to), e = hopT * hopT * (3 - 2 * hopT)
        let fx = a.x + (b.x - a.x) * e, fy = a.y + (b.y - a.y) * e - sin(hopT * .pi) * u * 0.15
        let landed = hopT >= 1 && to >= 0 && to < stones.count ? Qg.wob(bobs[to], 0.22, speed: 20, fade: 7) : 0
        let squat = hopT < 1 ? 1 + sin(hopT * .pi) * 0.18 : 1 - landed - (croak < 0.3 ? sin(croak / 0.3 * .pi) * 0.2 : 0) + sin(T * 3) * 0.03
        if hopT < 1 { Qe.shadow(ctx, fx, a.y + (b.y - a.y) * e + fk * 0.2, fk * (1 - sin(hopT * .pi) * 0.5), o: 0.1) }
        ctx.thing(.frog, fx, fy + fk * 0.15, k: fk * 1.2, t: T, a: stage == 2 ? wave : 0, flip: b.x > a.x + 4, sx: 2 - squat, sy: squat, shadow: hopT >= 1)
        sparks.draw(ctx)
    }
}

extension Play {
    static let stones = Play(id: "stones", name: "징검다리", hint: "반짝인 차례대로 돌을 눌러 개구리를 건네줘요.", make: { QeHost.make { StonesPlay() } }) { g, t in
        g.fill(Path(roundedRect: CGRect(x: 6, y: 62, width: 88, height: 28), cornerRadius: 12), with: .color(Color(hex: 0x8fd0ea)))
        for (x, y) in [(20.0, 70.0), (62, 86), (84, 68)] { g.fill(Path(roundedRect: CGRect(x: x - 6, y: y, width: 12, height: 2.4), cornerRadius: 1.2), with: .color(.white.opacity(0.6))) }
        let n = Int(t * 1.3) % 3
        for (i, x) in [24.0, 50, 76].enumerated() {
            let y = 82 - Double(i % 2) * 7
            g.fill(ellipsePath(x, y + 2.5, 13, 7.5), with: .color(Color(hex: 0x8f897f)))
            g.fill(ellipsePath(x, y, 13, 7.5), with: .color(i == n ? Color(hex: 0xffe9a0) : Color(hex: 0xc3bdb0)))
            g.fill(ellipsePath(x - 4, y - 3, 4, 1.6, -0.3), with: .color(.white.opacity(0.6)))
        }
        let x = [24.0, 50, 76][n], y = 80 - Double(n % 2) * 7
        g.thing(.frog, x, y - abs(sin(t * 1.3 * .pi)) * 12, k: 12, t: t, shadow: false)
    }
}
