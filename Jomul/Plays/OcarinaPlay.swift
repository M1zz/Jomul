import SwiftUI

/// 오카리나: 통통한 하늘색 오카리나 하나.
/// 큰 구멍 다섯 가운데 어디든 손가락으로 막으면 소리가 나기 시작하고, 막고 있는 동안 소리가 이어진다(따로 부는 단추는 없다).
/// 어느 구멍을 막느냐로 음이 정해지고, 구멍을 더 막을수록 한 음씩 낮아진다. 손가락을 옮기면 소리가 미끄러지듯 바뀐다.
/// 소리가 나는 동안 대롱 곁에서 음표가 떠오른다.
final class OcarinaPlay: ToyModel {
    private static let scale = [293.66, 329.63, 392, 440, 523.25, 587.33, 659.25, 783.99]
    private static let tints: [UInt32] = [0xe8604a, 0xf28a3a, 0xf5c93a, 0x4fb8a0, 0x9a7fd0]
    /// 구멍 자리(몸통 너비·높이 비율)
    private static let spots: [(Double, Double)] = [(-0.27, -0.16), (-0.01, -0.2), (0.25, -0.13), (-0.14, 0.2), (0.13, 0.21)]
    private var clock = Clock(), sparks = Sparks(), notes = QiNotes()
    private var W = 0.0, H = 0.0
    private var fingers: [Int: Int] = [:]
    private var cover = [QdSpring](repeating: QdSpring(), count: 5), coverT = [Double](repeating: 9, count: 5)
    private var blow = QdSpring(), noteT = 0.0, lastIdx = -1, idle = 0.0, tink = 9.0
    private var rolls = Rolls()   // 화면이 돌면 오카리나가 구멍과 함께 굴러서 제자리를 찾는다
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
    private var covered: [Int] { Array(Set(fingers.values)).sorted() }

    // MARK: 흐름

    func tick(_ date: Date, _ size: CGSize) {
        W = size.width; H = size.height
        guard W > 0 else { return }
        let dt = clock.step(date); sparks.tick(dt); notes.tick(dt)
        rolls.track(size, dt, [oc], r: ow / 2)
        idle += dt; tink += dt
        var on = covered
        if Qi.demo == 1 { on = [1, 3] }       // (확인용)
        for i in 0..<5 { cover[i].step(on.contains(i) ? 1 : 0, dt, k: 420, c: 24); coverT[i] += dt }
        blow.step(on.isEmpty ? 0 : 1, dt, k: 200, c: 16)
        guard let hi = on.last else { QiHold.shared.off(0); lastIdx = -1; return }
        let idx = clamp(hi + 3 - (on.count - 1), 0, 7), f = Self.scale[idx]
        QiHold.shared.set(0, f, 1, .flute)
        idle = 0; noteT -= dt
        if idx != lastIdx || noteT <= 0 {
            let b = mpBase, c = Qi.C(Self.tints[hi])
            notes.add(b.x + ow * 0.09, b.y - oh * 0.1, vx: Double.random(in: -20...60), vy: -170, c: c, s: pad ? 9.5 : 7.5, life: 1.7)
            if idx != lastIdx { Haptic.buzz(4) }
            noteT = 0.36; lastIdx = idx
        }
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        guard W > 0 else { return }
        let near = (0..<5).min { hypot(p.x - hole($0).x, p.y - hole($0).y) < hypot(p.x - hole($1).x, p.y - hole($1).y) } ?? 0
        let onHole = hypot(p.x - hole(near).x, p.y - hole(near).y) < max(34, hr * 1.25)
        switch phase {
        case .began:
            idle = 0
            if onHole { fingers[id] = near; coverT[near] = 0; S.tick(near); return }
            if abs(p.x - oc.x) < ow * 0.5, abs(p.y - oc.y) < oh * 0.5 { tink = 0; S.glass(PENTA[9], 0.3); S.knock(.stone, 0.2); Haptic.buzz(4); return }   // 몸통: 도자기 소리
            S.tick(Int.random(in: 0...5)); Haptic.buzz(3); sparks.add(0, p.x, p.y, vy: -90, life: 0.6, c: .white, size: 0.7)
        case .moved:
            guard let old = fingers[id], onHole, near != old else { return }
            fingers[id] = near; coverT[near] = 0                             // 밀어서 옆 구멍으로
        case .ended:
            fingers[id] = nil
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

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        if Qi.demo == 99 { Qi.iconSheet(ctx, W, H, clock.T); return }
        let T = clock.T
        Backdrops.plain(ctx, W, H, 0xcdebe2)
        ocarina(rolls.on(ctx, 0), T)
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
