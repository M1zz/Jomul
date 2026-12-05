import SwiftUI

/// 오카리나: 아침 숲, 그루터기 위에 통통한 하늘색 오카리나. 판다가 뒤에서 불 준비를 하고 있다.
/// 큰 구멍 다섯 가운데 어디든 손가락으로 막으면 판다가 불기 시작하고, 막고 있는 동안 소리가 이어진다(따로 부는 단추는 없다).
/// 어느 구멍을 막느냐로 음이 정해지고, 구멍을 더 막을수록 한 음씩 낮아진다. 손가락을 옮기면 소리가 미끄러지듯 바뀐다.
/// 소리가 나면 새들이 하나둘 나뭇가지로 날아와 앉고, 손을 떼면 그 가운데 한 마리가 같은 음으로 짹 하고 따라 부른다. 한참 조용하면 다시 날아간다.
final class OcarinaPlay: ToyModel {
    private struct Bird { var t = 0.0, out = -1.0, hop = 9.0 }
    private static let scale = [293.66, 329.63, 392, 440, 523.25, 587.33, 659.25, 783.99]
    private static let tints: [UInt32] = [0xe8604a, 0xf28a3a, 0xf5c93a, 0x4fb8a0, 0x9a7fd0]
    /// 구멍 자리(몸통 너비·높이 비율)
    private static let spots: [(Double, Double)] = [(-0.27, -0.16), (-0.01, -0.2), (0.25, -0.13), (-0.14, 0.2), (0.13, 0.21)]
    private var clock = Clock(), sparks = Sparks(), notes = QiNotes()
    private var W = 0.0, H = 0.0
    private var fingers: [Int: Int] = [:], look: CGPoint?
    private var cover = [QdSpring](repeating: QdSpring(), count: 5), coverT = [Double](repeating: 9, count: 5)
    private var blow = QdSpring(), noteT = 0.0, lastF = 0.0, lastIdx = -1, quiet = 9.0, idle = 0.0, joy = 9.0, tink = 9.0, echo = -1.0
    private var birds: [Bird] = []
    deinit { QiHold.shared.rest() }

    // MARK: 자리

    private var pad: Bool { Qi.pad(W, H) }
    private var wide: Bool { Qi.wide(W, H) }
    private var side: Bool { pad || wide }                                  // 입 대는 대롱이 옆으로 나온다(세로 전화기에서는 위로)
    private var ow: Double { pad ? 520 : (wide ? min(W * 0.56, 440) : W * 0.9) }
    private var oh: Double { min(ow * 0.62, pad ? 330 : H * 0.6) }
    private var oc: CGPoint { CGPoint(x: W * (side ? 0.57 : 0.52), y: H * (pad ? 0.63 : (wide ? 0.62 : 0.68))) }
    private var hr: Double { oh * 0.155 }
    private func hole(_ i: Int) -> CGPoint { CGPoint(x: oc.x + Self.spots[i].0 * ow, y: oc.y + Self.spots[i].1 * oh) }
    private var mpBase: CGPoint { side ? CGPoint(x: oc.x - ow * 0.45, y: oc.y - oh * 0.1) : CGPoint(x: oc.x - ow * 0.27, y: oc.y - oh * 0.38) }
    private var mpTip: CGPoint { side ? CGPoint(x: mpBase.x - ow * 0.2, y: mpBase.y - oh * 0.12) : CGPoint(x: mpBase.x - ow * 0.04, y: mpBase.y - ow * 0.2) }
    private var pr: Double { pad ? 76 : (wide ? 42 : 54) }
    private var head: CGPoint { CGPoint(x: mpTip.x - pr * 0.1, y: mpTip.y - pr * 0.34) }
    private var branchY: Double { H * (wide && !pad ? 0.24 : 0.2) }
    private var bk: Double { pad ? 34 : 22 }
    private var maxBirds: Int { pad ? 7 : 5 }
    private func perch(_ k: Int) -> CGPoint { CGPoint(x: W * (wide && !pad ? 0.5 : 0.36) + Double(k) * bk * (pad ? 2.4 : 2.1) + bk, y: branchY - 2 + sin(Double(k) * 1.3) * 3) }
    private func birdPos(_ k: Int) -> CGPoint {
        let b = birds[k], p = perch(k)
        if b.out >= 0 { let e = Qi.ease(b.out / 0.9); return CGPoint(x: p.x + e * (W + 80 - p.x), y: p.y - bk * 0.2 - e * H * 0.22 - sin(e * .pi) * 30) }
        let e = Qi.ease(b.t / 0.9), from = CGPoint(x: W + 60, y: p.y - H * 0.12 - Double(k % 3) * 20)
        return CGPoint(x: from.x + (p.x - from.x) * e, y: from.y + (p.y - from.y) * e - sin(e * .pi) * 46 - abs(Qi.wob(b.hop, speed: 12, fade: 4)) * bk * 0.8)
    }
    private var covered: [Int] { Array(Set(fingers.values)).sorted() }

    // MARK: 흐름

    func tick(_ date: Date, _ size: CGSize) {
        W = size.width; H = size.height
        guard W > 0 else { return }
        let dt = clock.step(date); sparks.tick(dt); notes.tick(dt)
        quiet += dt; idle += dt; joy += dt; tink += dt
        var on = covered
        if Qi.demo == 1 { on = [1, 3]; if birds.count < 3, clock.T > Double(birds.count) * 0.2 { birds.append(Bird()) } }       // (확인용)
        for i in 0..<5 { cover[i].step(on.contains(i) ? 1 : 0, dt, k: 420, c: 24); coverT[i] += dt }
        for k in birds.indices { birds[k].t = min(0.9, birds[k].t + dt); birds[k].hop += dt; if birds[k].out >= 0 { birds[k].out += dt } }
        while let last = birds.last, last.out > 0.9 { birds.removeLast() }
        blow.step(on.isEmpty ? 0 : 1, dt, k: 200, c: 16)
        if echo >= 0 {                                                       // 새가 같은 음으로 따라 부른다
            echo -= dt
            if echo < 0, let k = birds.indices.filter({ birds[$0].out < 0 && birds[$0].t >= 0.9 }).randomElement() {
                birds[k].hop = 0; S.glass(lastF * 2, 0.32); S.tick(5)
                let p = perch(k); notes.add(p.x + bk * 0.5, p.y - bk * 1.6, vx: -20, vy: -120, c: Qi.C(Self.tints[max(0, lastIdx) % 5]), s: pad ? 7 : 5.5, life: 1.2)
            }
        }
        guard let hi = on.last else {
            QiHold.shared.off(0); lastIdx = -1
            if quiet > 4.5, let k = birds.indices.last(where: { birds[$0].out < 0 }), birds.last.map({ $0.out < 0 || $0.out > 0.5 }) ?? true { birds[k].out = 0; quiet = 3.6; S.tick(4) }   // 조용하면 하나씩 날아간다
            return
        }
        let idx = clamp(hi + 3 - (on.count - 1), 0, 7), f = Self.scale[idx]
        QiHold.shared.set(0, f, 1, .flute)
        quiet = 0; idle = 0; noteT -= dt; lastF = f
        if idx != lastIdx || noteT <= 0 {
            let b = mpBase, c = Qi.C(Self.tints[hi])
            notes.add(b.x + ow * 0.09, b.y - oh * 0.1, vx: Double.random(in: -20...60), vy: -170, c: c, s: pad ? 9.5 : 7.5, life: 1.7)
            if idx != lastIdx {
                Haptic.buzz(4)
                if birds.filter({ $0.out < 0 }).count < maxBirds, birds.last.map({ $0.out < 0 }) ?? true { birds.append(Bird()) }      // 새가 날아온다
                for k in birds.indices where birds[k].out < 0 && birds[k].t >= 0.9 && Int.random(in: 0..<3) == 0 { birds[k].hop = 0 }
            }
            noteT = 0.36; lastIdx = idx
        }
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        guard W > 0 else { return }
        let near = (0..<5).min { hypot(p.x - hole($0).x, p.y - hole($0).y) < hypot(p.x - hole($1).x, p.y - hole($1).y) } ?? 0
        let onHole = hypot(p.x - hole(near).x, p.y - hole(near).y) < max(34, hr * 1.25)
        switch phase {
        case .began:
            look = p; idle = 0
            if onHole { fingers[id] = near; coverT[near] = 0; S.tick(near); return }
            if abs(p.x - oc.x) < ow * 0.5, abs(p.y - oc.y) < oh * 0.5 { tink = 0; S.glass(PENTA[9], 0.3); S.knock(.stone, 0.2); Haptic.buzz(4); return }   // 몸통: 도자기 소리
            if hypot(p.x - head.x, p.y - head.y) < pr * 1.3 { joy = 0; N2.voice(8, 1.4, 0.5); Haptic.buzz(6); sparks.hearts(head.x, head.y - pr * 1.2, n: 2); return }
            if let k = birds.indices.first(where: { birds[$0].out < 0 && hypot(p.x - birdPos($0).x, p.y - (birdPos($0).y - bk)) < 40 }) {
                birds[k].hop = 0; S.glass(PENTA[7 + k % 3] * 2, 0.3); S.tick(5); Haptic.buzz(4); return
            }
            S.tick(Int.random(in: 0...5)); Haptic.buzz(3); sparks.add(0, p.x, p.y, vy: -90, life: 0.6, c: .white, size: 0.7)
        case .moved:
            look = p
            guard let old = fingers[id], onHole, near != old else { return }
            fingers[id] = near; coverT[near] = 0                             // 밀어서 옆 구멍으로
        case .ended:
            if fingers[id] != nil, fingers.count == 1, birds.contains(where: { $0.out < 0 && $0.t >= 0.9 }) { echo = 0.28 }
            fingers[id] = nil
            if fingers.isEmpty { look = nil }
        }
    }

    // MARK: 그림

    private func ocarina(_ ctx: GraphicsContext, _ T: Double) {
        let ow = ow, oh = oh, c = oc, hex: UInt32 = 0x5aaee0, wob = Qi.wob(tink, speed: 30, fade: 8) * 0.03, bl = clamp(blow.x, 0, 1.2)
        var g = ctx; g.translateBy(x: c.x, y: c.y + oh * 0.5); g.rotate(by: .radians(wob)); g.scaleBy(x: 1 + bl * 0.012 * sin(T * 20), y: 1); g.translateBy(x: -c.x, y: -c.y - oh * 0.5)
        g.volume(CGRect(x: c.x - ow * 0.7, y: c.y - oh, width: ow * 1.3, height: oh * 1.6)) { l in
            // 입 대는 대롱
            let b = mpBase, t = mpTip, dx = t.x - b.x, dy = t.y - b.y, len = hypot(dx, dy), nx = -dy / len, ny = dx / len, w0 = ow * 0.07, w1 = ow * 0.036
            var mp = Path(); mp.move(to: CGPoint(x: b.x - dx * 0.5 + nx * w0, y: b.y - dy * 0.5 + ny * w0)); mp.addLine(to: CGPoint(x: t.x + nx * w1, y: t.y + ny * w1))
            mp.addQuadCurve(to: CGPoint(x: t.x - nx * w1, y: t.y - ny * w1), control: CGPoint(x: t.x + dx / len * w1 * 1.2, y: t.y + dy / len * w1 * 1.2))
            mp.addLine(to: CGPoint(x: b.x - dx * 0.5 - nx * w0, y: b.y - dy * 0.5 - ny * w0)); mp.closeSubpath()
            Qb.solid(l, mp, Qb.darkHex(hex, 0.12), shade: 0.8)
            // 통통한 몸통(오른쪽이 살짝 가는 알 모양)
            var body = Path(); body.move(to: CGPoint(x: c.x - ow * 0.5, y: c.y))
            body.addCurve(to: CGPoint(x: c.x - ow * 0.06, y: c.y - oh * 0.5), control1: CGPoint(x: c.x - ow * 0.5, y: c.y - oh * 0.3), control2: CGPoint(x: c.x - ow * 0.32, y: c.y - oh * 0.5))
            body.addCurve(to: CGPoint(x: c.x + ow * 0.5, y: c.y + oh * 0.04), control1: CGPoint(x: c.x + ow * 0.26, y: c.y - oh * 0.5), control2: CGPoint(x: c.x + ow * 0.5, y: c.y - oh * 0.3))
            body.addCurve(to: CGPoint(x: c.x - ow * 0.04, y: c.y + oh * 0.5), control1: CGPoint(x: c.x + ow * 0.5, y: c.y + oh * 0.34), control2: CGPoint(x: c.x + ow * 0.26, y: c.y + oh * 0.5))
            body.addCurve(to: CGPoint(x: c.x - ow * 0.5, y: c.y), control1: CGPoint(x: c.x - ow * 0.32, y: c.y + oh * 0.5), control2: CGPoint(x: c.x - ow * 0.5, y: c.y + oh * 0.3))
            Qb.solid(l, body, hex, shade: 1)
            var k = l; k.clip(to: body)
            var band = Path()                                               // 물결 띠와 점 무늬
            for j in 0...24 { let x = c.x - ow * 0.5 + ow * Double(j) / 24, y = c.y + oh * 0.02 + sin(Double(j) * 0.9) * oh * 0.025; if j == 0 { band.move(to: CGPoint(x: x, y: y)) } else { band.addLine(to: CGPoint(x: x, y: y)) } }
            k.stroke(band, with: .color(Qi.C(0xfbf3df, 0.85)), style: StrokeStyle(lineWidth: oh * 0.035, lineCap: .round, lineJoin: .round))
            for j in 0..<9 { k.fill(ellipsePath(c.x - ow * 0.42 + ow * 0.105 * Double(j), c.y + oh * 0.43 - sin(Double(j) / 8 * .pi) * oh * 0.03, oh * 0.022, oh * 0.022), with: .color(Qi.C(0xfbf3df, 0.7))) }
            k.fill(ellipsePath(c.x - ow * 0.22, c.y - oh * 0.36, ow * 0.2, oh * 0.06, -0.25), with: .color(.white.opacity(0.4)))
            // 소리가 나오는 창
            let wx = side ? c.x - ow * 0.39 : c.x - ow * 0.36, wy = side ? c.y - oh * 0.22 : c.y - oh * 0.1
            l.fill(Path(roundedRect: CGRect(x: wx - ow * 0.03, y: wy - oh * 0.03, width: ow * 0.07, height: oh * 0.075), cornerRadius: oh * 0.02), with: .color(Qi.C(0x1f4a6a)))
        }
        // 구멍: 막으면 손끝 색 뚜껑이 톡 덮인다
        for i in 0..<5 {
            let h = hole(i), r = hr, cv = clamp(cover[i].x, 0, 1.2), hint = idle > 5 ? max(0, sin(T * 2.6 - Double(i) * 0.8)) : 0, col = Qi.C(Self.tints[i])
            if hint > 0.02 || cv > 0.05 { Qd.glow(g, h.x, h.y, r * 1.9, cv > 0.05 ? col : .white, cv > 0.05 ? 0.55 * min(1, cv) : 0.4 * hint) }
            g.fill(ellipsePath(h.x, h.y - r * 0.06, r * 1.08, r * 1.08), with: .color(Qb.dark(0x5aaee0, 0.25)))
            g.fill(ellipsePath(h.x, h.y, r, r), with: .color(Qi.C(0x183a56)))
            g.fill(ellipsePath(h.x, h.y + r * 0.22, r * 0.86, r * 0.72), with: .color(Qi.C(0x265a80)))
            if cv > 0.03 {
                let s = r * (0.5 + 0.56 * min(1.1, cv))
                g.fill(ellipsePath(h.x, h.y, s, s), with: .color(col)); g.fill(ellipsePath(h.x - s * 0.3, h.y - s * 0.35, s * 0.3, s * 0.16, -0.6), with: .color(.white.opacity(0.5)))
            }
            if coverT[i] < 0.4 { let e = coverT[i] / 0.4; g.stroke(ellipsePath(h.x, h.y, r * (1 + e * 0.9), r * (1 + e * 0.9)), with: .color(.white.opacity(0.7 * (1 - e))), lineWidth: 3) }
        }
    }

    /// 가지에 앉은 작은 새(왼쪽을 본다). p는 발밑
    private func bird(_ ctx: GraphicsContext, _ p: CGPoint, _ k: Double, _ i: Int, flying: Bool, sing: Double, _ T: Double) {
        let hex = [0xe8604a, 0xf5c93a, 0x4fa3dc, 0xef9fb8, 0x9a7fd0, 0xf28a3a, 0x4fb8a0][i % 7] as UInt32, dk = Qb.dark(hex, 0.25)
        var g = ctx; g.translateBy(x: p.x, y: p.y); g.rotate(by: .radians(flying ? -0.25 : sin(T * 1.7 + Double(i)) * 0.04))
        g.volume(CGRect(x: -k * 1.3, y: -k * 1.8, width: k * 2.6, height: k * 2)) { l in
            let d = Pen(g: l, k: k)
            if !flying { for s in [-0.2, 0.2] { d.l([(s, -0.2), (s, 0.02)], Qi.C(0xf28a3a), 0.09) } }
            d.p([(0.45, -0.75), (1.25, -1.0), (1.2, -0.5)], dk)
            d.e(0, -0.78, 0.78, 0.7, Qi.C(hex)); d.e(-0.18, -0.6, 0.46, 0.42, Qb.lite(hex, 0.55))
            if flying { d.e(0.25, -1.2 - sin(T * 22 + Double(i)) * 0.35, 0.55, 0.3, dk, -0.5 + sin(T * 22 + Double(i)) * 0.6) } else { d.e(0.3, -0.72, 0.44, 0.3, dk, 0.35) }
            let op = clamp(sing, 0, 1) * 0.16
            d.p([(-0.68, -1.02), (-1.08, -0.92 - op), (-0.68, -0.86)], Qi.C(0xf28a3a)); d.p([(-0.68, -0.9), (-1.02, -0.84 + op), (-0.68, -0.76)], Qi.C(0xd96f28))
            d.e(-0.36, -1.02, 0.09, 0.1, .ink); d.e(-0.39, -1.05, 0.03, 0.03, .white); d.e(-0.2, -0.82, 0.12, 0.07, Qi.C(0xe9867a, 0.5))
        }
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        if Qi.demo == 99 { Qi.iconSheet(ctx, W, H, clock.T); return }
        let T = clock.T, c = oc, ow = ow, oh = oh, pr = pr, bl = clamp(blow.x, 0, 1.2), u = min(W, H, 600), by = branchY, bk = bk
        // 아침 숲: 하늘, 언덕, 나무들, 풀밭
        let hz = c.y - oh * (side ? 0.5 : 0.75)
        Qg.skyHills(ctx, W, H, hz: hz, t: T, sky: (0xcdebe2, 0xf5fbe9), far: 0xbfe2c0, near: 0xa5d6ab)
        for (i, q) in (pad ? [(0.06, 1.2), (0.22, 0.8), (0.9, 1.0)] : [(0.07, 0.9), (0.3, 0.6)]).enumerated() { Qe.pine(ctx, W * q.0, hz + u * 0.02, (pad ? 100 : 64) * q.1, t: T + Double(i)) }
        Qg.meadow(ctx, W, H, top: hz, t: T, c0: 0xb9e6b0, c1: 0x92d49c, tufts: pad ? 30 : 16)
        // 새들이 앉는 나뭇가지(오른쪽 큰 나무에서 뻗어 나온다)
        let x0 = perch(0).x - bk * 1.6
        ctx.fill(Path(roundedRect: CGRect(x: W - bk * (pad ? 1.4 : 0.7), y: by - bk * 2, width: bk * 4 + BLEED, height: H + BLEED), cornerRadius: bk), with: .color(Qi.C(0x9a744a)))
        var br = Path(); br.move(to: CGPoint(x: W + 20, y: by + bk * 0.3)); br.addQuadCurve(to: CGPoint(x: x0, y: by + 4), control: CGPoint(x: (W + x0) / 2, y: by + bk * 0.5 + bl * 2 * sin(T * 9)))
        ctx.stroke(br, with: .color(Qi.C(0x9a744a)), style: StrokeStyle(lineWidth: bk * 0.5, lineCap: .round))
        ctx.stroke(br.offsetBy(dx: 0, dy: -bk * 0.1), with: .color(Qi.C(0xb58a58)), style: StrokeStyle(lineWidth: bk * 0.14, lineCap: .round))
        for (lx, ly, rot) in [(x0 + bk * 0.2, by - bk * 0.3, -0.8), (x0 + bk * 1.0, by + bk * 0.7, 0.6), (W - bk * 2.2, by - bk * 0.7, -0.5)] { ctx.fill(ellipsePath(lx, ly, bk * 0.6, bk * 0.28, rot + sin(T * 1.4 + lx) * 0.1), with: .color(Qi.C(0x6fbf7a))) }
        for s in 0..<3 { ctx.fill(ellipsePath(W - bk * (0.4 + Double(s) * 1.2), by - bk * (2.2 + Double(s % 2) * 0.9), bk * 2, bk * 1.6), with: .color(Qi.C(s % 2 == 0 ? 0x5fbf7a : 0x4aa888))) }
        for k in birds.indices {
            let p = birdPos(k), flying = birds[k].out >= 0 || birds[k].t < 0.9
            bird(ctx, CGPoint(x: p.x, y: p.y - abs(sin(T * 8 + Double(k))) * bl * bk * 0.25), bk, k, flying: flying, sing: max(bl * (0.5 + 0.5 * sin(T * 10 + Double(k))), birds[k].hop < 0.3 ? 1 : 0), T)
        }
        // 그루터기
        let sy = c.y + oh * 0.46, srx = ow * 0.4, stump = CGRect(x: c.x - srx, y: sy, width: srx * 2, height: H - sy + 40)
        Qe.shadow(ctx, c.x, min(H - 6, sy + oh * 0.5), srx * 1.15, o: 0.1)
        ctx.volume(stump) { l in
            l.fill(Path(roundedRect: CGRect(x: c.x - srx * 0.96, y: sy, width: srx * 1.92, height: min(oh * 0.45, H - sy + 40)), cornerRadius: srx * 0.1), with: .color(Qi.C(0x9a744a)))
            for q in [-0.6, -0.15, 0.4, 0.75] { l.fill(Path(roundedRect: CGRect(x: c.x + q * srx, y: sy + oh * 0.14, width: srx * 0.035, height: oh * 0.2), cornerRadius: 3), with: .color(Qi.C(0x7a5536))) }
            l.fill(ellipsePath(c.x, sy, srx, oh * 0.14), with: .color(Qi.C(0xe2c08a)))
            for q in [0.75, 0.45] { l.stroke(ellipsePath(c.x, sy, srx * q, oh * 0.14 * q), with: .color(Qi.C(0xc79f6a, 0.8)), lineWidth: 2.5) }
        }
        if pad { ctx.thing(.mushroom, W * 0.12, H * 0.84, k: 40, t: T); ctx.thing(.squirrel, W * 0.9, H * 0.8, k: 50, t: T, flip: true); ctx.thing(.mushroom, W * 0.8, H * 0.92, k: 30, t: T) }
        else if !wide { ctx.thing(.mushroom, W * 0.9, H * 0.93, k: 24, t: T) }
        // 판다: 불 때는 눈을 감고 볼이 부푼다
        let h = head, sway = sin(T * 5) * bl * 0.04
        var pg = ctx; pg.translateBy(x: h.x, y: h.y + pr * 2); pg.rotate(by: .radians(sway)); pg.translateBy(x: -h.x, y: -h.y - pr * 2)
        N2.buddy(pg, 8, h.x, h.y + pr * 2.05, r: pr, T: T, look: N2.look(h, look ?? c, reach: 260), mouth: joy < 0.5 ? 0.6 : 0, joy: bl > 0.5 || joy < 0.8 ? 1 : 0, hop: abs(Qi.wob(joy, speed: 14, fade: 4)) * 0.3, seed: 5, shadow: !side ? false : true)
        for s in [-1.0, 1.0] {
            let cr = pr * (0.22 + 0.16 * bl)
            pg.fill(ellipsePath(h.x + s * pr * 0.68, h.y + pr * 0.36, cr, cr * 0.9), with: .color(Color(hex: N2.furs[8])))
            pg.fill(ellipsePath(h.x + s * pr * 0.7, h.y + pr * 0.38, cr * 0.55, cr * 0.4), with: .color(Qi.C(0xe9867a, 0.3 + 0.3 * bl)))
        }
        ocarina(ctx, T)
        notes.draw(ctx); sparks.draw(ctx)
    }
}

extension Play {
    static let ocarina = Play(id: "ocarina", name: "오카리나", hint: "구멍을 손가락으로 막으면 소리가 나요.", make: { OcarinaPlay() }) { g, t in
        // 하늘색 오카리나: 구멍이 차례로 막히고 음표가 떠오른다
        var b = g; b.translateBy(x: 50, y: 70); b.rotate(by: .radians(-0.12 + sin(t * 2) * 0.03))
        let d = Pen(g: b, k: 1), n = Int(t * 1.6) % 4, e = (t * 1.6).truncatingRemainder(dividingBy: 1), blue = Qi.C(0x5aaee0)
        d.p([(-30, -6), (-44, -22), (-36, -27), (-22, -12)], Qi.C(0x4a98c9))
        d.e(0, 0, 34, 21, blue); d.e(8, 4, 28, 16, blue); d.e(-8, -9, 16, 4, .white.opacity(0.4), -0.15)
        d.l([(-30, 4), (-14, 6), (2, 3), (18, 6), (32, 3)], Qi.C(0xfbf3df, 0.85), 1.6)
        for (i, q) in [(-14.0, -6.0), (4.0, -8.0), (20.0, -4.0), (4.0, 10.0)].enumerated() {
            d.e(q.0, q.1, 5.2, 5.2, Qi.C(0x183a56))
            if i == n { d.e(q.0, q.1, 4.6 * min(1, e * 3), 4.6 * min(1, e * 3), [Color.coral, .mustard, .sage, .plum][i]) }
        }
        Qi.note(g, 34 + e * 5, 38 - e * 12, 4, [Color.coral, .mustard, .sage, .plum][n], rot: sin(t * 5) * 0.2, o: 1 - e * 0.8)
        let q = Pen(g: g, k: 1), by = 34 - abs(sin(t * 5)) * 3
        q.p([(84, by - 1), (91, by - 4), (90, by + 2)], Qi.C(0xc9483a)); q.e(79, by, 6.5, 5.8, .coral); q.e(77.5, by + 1.5, 3.8, 3.4, Qi.C(0xf7b7ab)); q.p([(73.5, by - 2), (69.5, by - 0.5), (73.5, by + 1)], Qi.C(0xf28a3a)); q.e(76, by - 2, 0.9, 1, .ink)
    }
}
