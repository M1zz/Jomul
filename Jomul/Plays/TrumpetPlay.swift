import SwiftUI

/// 트럼펫: 풀밭 음악회. 곰이 금빛 트럼펫을 물고 있고, 앞에는 큼직한 누름 단추(피스톤) 셋이 대롱으로 트럼펫에 이어져 있다.
/// 단추를 누르고 있는 동안 소리가 이어지고, 어느 단추를 함께 누르느냐에 따라 일곱 가지 음이 난다(도·미·솔, 둘이면 레·라·높은 도, 셋이면 높은 미).
/// 불 때마다 곰의 볼이 빵빵해지고 나팔 입이 들썩이며 색색 음표가 튀어나온다. 나팔 입을 톡 치면 짧게 "빰", 곰과 구경꾼들도 누르면 대답한다.
final class TrumpetPlay: ToyModel {
    /// 누른 단추 조합(비트) → 오음계 자리
    private static let table = [0, 0, 2, 1, 3, 5, 4, 7]
    private static let caps: [UInt32] = [0xe8604a, 0xf5c93a, 0x4fa3dc]
    private var clock = Clock(), sparks = Sparks(), notes = QiNotes()
    private var W = 0.0, H = 0.0
    private var fingers: [Int: Int] = [:], look: CGPoint?
    private var press = [QdSpring](repeating: QdSpring(), count: 3)
    private var blow = QdSpring(), bell = 9.0, toot = 0.0, noteT = 0.0, last = 0, lastMask = 1, joy = 9.0, idle = 0.0, hopT = [9.0, 9.0, 9.0]
    deinit { QiHold.shared.rest() }

    // MARK: 자리

    private var pad: Bool { Qi.pad(W, H) }
    private var wide: Bool { Qi.wide(W, H) }
    private var pw: Double { pad ? 124 : (wide ? min(96, H * 0.26) : min(W * 0.25, 104)) }      // 단추 지름
    private var gap: Double { pw * 1.24 }
    private var py: Double { pad ? H * 0.82 : (wide ? H - pw * 0.74 : H * 0.83) }
    private func px(_ i: Int) -> Double { W / 2 + (Double(i) - 1) * gap }
    private var L: Double { pad ? 500 : (wide ? min(W * 0.42, 340) : W * 0.62) }                 // 트럼펫 길이
    private var r: Double { pad ? 92 : (wide ? 44 : 52) }                                       // 곰 머리 반지름
    private var gy: Double { pad ? H * 0.54 : (wide ? H * 0.6 : H * 0.56) }                      // 곰이 선 땅
    private var bx: Double { max(r * 1.5, W / 2 - L / 2 - r * 0.2) }
    private var ang: Double { -0.1 - clamp(blow.x, -0.2, 1.2) * 0.05 }
    private var mouth: CGPoint { CGPoint(x: bx + r * 0.12, y: gy - r * 1.62 - abs(sin(clock.T * 9)) * max(0, blow.x) * r * 0.05) }
    /// 트럼펫 위의 한 점(길이 비율 fx, fy) → 화면
    private func at(_ fx: Double, _ fy: Double) -> CGPoint {
        let m = mouth, a = ang
        return CGPoint(x: m.x + (fx * cos(a) - fy * sin(a)) * L, y: m.y + (fx * sin(a) + fy * cos(a)) * L)
    }
    private var mask: Int { fingers.values.reduce(0) { $0 | (1 << $1) } }
    private var pals: [(K, Double, Double)] {                                                   // 구경꾼: 종류, 자리 x, 크기
        if pad { return [(.chick, W * 0.66, 50), (.duck, W * 0.78, 56), (.sheep, W * 0.9, 60)] }
        return wide ? [(.chick, W * 0.83, 30), (.duck, W * 0.92, 34)] : [(.chick, W * 0.66, 30), (.duck, W * 0.86, 34)]
    }

    // MARK: 흐름

    func tick(_ date: Date, _ size: CGSize) {
        W = size.width; H = size.height
        guard W > 0 else { return }
        let dt = clock.step(date); sparks.tick(dt); notes.tick(dt)
        bell += dt; joy += dt; idle += dt; toot -= dt
        for i in 0..<3 { hopT[i] += dt }
        var m = mask
        if Qi.demo == 1 { m = 5 } else if Qi.demo == 2 { m = 7 }                                // (확인용)
        for i in 0..<3 { press[i].step(m & (1 << i) != 0 ? 1 : 0, dt, k: 520, c: 26) }
        let sounding = m != 0 || toot > 0
        if m != 0 { lastMask = m }
        blow.step(sounding ? 1 : 0, dt, k: 240, c: 17)
        guard sounding else { QiHold.shared.off(0); last = 0; return }
        let f = m != 0 ? PENTA[Self.table[m]] : PENTA[5]
        QiHold.shared.set(0, f, 1, .brass)
        idle = 0; noteT -= dt
        if m != last || noteT <= 0 {                                                            // 음이 바뀌거나 길게 불면 음표가 나온다
            let b = at(1.02, 0), a = ang, c = Qi.C(QiNotes.colors[(max(m, 1) - 1) % 7])
            notes.add(b.x, b.y + Double.random(in: -0.08...0.08) * L, vx: cos(a) * 110 + Double.random(in: -30...30), vy: -150, c: c, s: pad ? 9.5 : 7.5, life: 1.7)
            if m != last { bell = 0; Haptic.buzz(m == 7 ? 9 : 5); hopT[Int.random(in: 0..<3)] = 0; sparks.add(0, b.x, b.y, vx: 120, vy: -90, life: 0.5, c: c, size: 0.7) }
            noteT = 0.24; last = m
        }
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        guard W > 0 else { return }
        if phase == .ended { fingers[id] = nil; if fingers.isEmpty { look = nil }; return }
        look = p
        let i = clamp(Int(((p.x - px(0)) / gap).rounded()), 0, 2), onRow = p.y > py - pw * 0.82 && abs(p.x - px(i)) < gap * 0.62
        if phase == .moved {
            if let old = fingers[id], onRow, old != i { fingers[id] = i; S.click(true) }        // 밀어서 옆 단추로
            return
        }
        if onRow { fingers[id] = i; S.click(false); return }
        let b = at(0.9, 0), h = CGPoint(x: bx, y: gy - r * 2.05)
        if hypot(p.x - b.x, p.y - b.y) < max(56, L * 0.2) {                                     // 나팔 입: 짧게 빰
            toot = 0.28; bell = 0; last = -1; Haptic.buzz(7)
        } else if hypot(p.x - h.x, p.y - (h.y + r * 0.6)) < r * 1.7 {                            // 곰
            joy = 0; N2.voice(0, 1.6, 0.5); Haptic.buzz(6); sparks.hearts(h.x, h.y - r * 1.2, n: 2)
        } else if let j = pals.indices.first(where: { hypot(p.x - pals[$0].1, p.y - (gy - pals[$0].2 * 0.6)) < 48 }) {
            hopT[j] = 0; S.pop(); S.glass(PENTA[6 + j], 0.3); Haptic.buzz(4)
        } else {
            S.tick(Int.random(in: 0...5)); Haptic.buzz(3); sparks.add(0, p.x, p.y, vy: -90, life: 0.6, c: .white, size: 0.7)
        }
    }

    // MARK: 그림

    private func trumpet(_ ctx: GraphicsContext, _ T: Double) {
        let L = L, m = mouth, tw = L * 0.052, bl = clamp(blow.x, -0.3, 1.3), bw = Qi.wob(bell, speed: 26, fade: 7)
        var g = ctx; g.translateBy(x: m.x, y: m.y); g.rotate(by: .radians(ang))
        g.volume(CGRect(x: 0, y: -L * 0.25, width: L * 1.05, height: L * 0.5)) { l in
            // 아래로 한 바퀴 도는 대롱
            var loop = Path(); loop.move(to: CGPoint(x: L * 0.2, y: 0)); loop.addLine(to: CGPoint(x: L * 0.2, y: L * 0.09))
            loop.addQuadCurve(to: CGPoint(x: L * 0.26, y: L * 0.15), control: CGPoint(x: L * 0.2, y: L * 0.15)); loop.addLine(to: CGPoint(x: L * 0.62, y: L * 0.15))
            loop.addQuadCurve(to: CGPoint(x: L * 0.68, y: L * 0.09), control: CGPoint(x: L * 0.68, y: L * 0.15)); loop.addLine(to: CGPoint(x: L * 0.68, y: 0))
            Qi.tube(l, loop, tw * 0.8)
            // 나팔 입: 불면 벌어지며 들썩인다
            let br = L * 0.165 * (1 + bl * 0.06 + bw * 0.1), x0 = L * 0.66, x1 = L * (1 + bw * 0.02)
            var flare = Path(); flare.move(to: CGPoint(x: x0, y: -tw / 2))
            flare.addCurve(to: CGPoint(x: x1, y: -br), control1: CGPoint(x: L * 0.86, y: -tw / 2), control2: CGPoint(x: L * 0.95, y: -br * 0.55))
            flare.addLine(to: CGPoint(x: x1, y: br))
            flare.addCurve(to: CGPoint(x: x0, y: tw / 2), control1: CGPoint(x: L * 0.95, y: br * 0.55), control2: CGPoint(x: L * 0.86, y: tw / 2)); flare.closeSubpath()
            Qb.solid(l, flare, Qi.gold, shade: 1)
            l.fill(ellipsePath(x1, 0, L * 0.036, br), with: .color(Qi.C(Qi.goldL)))
            l.fill(ellipsePath(x1 + L * 0.004, 0, L * 0.024, br * 0.86), with: .color(Qi.C(0x8a5f1e)))
            l.fill(ellipsePath(x1 + L * 0.008, br * 0.1, L * 0.014, br * 0.6), with: .color(Qi.C(0x5f3f12)))
            var hi = Path(); hi.move(to: CGPoint(x: L * 0.74, y: -tw * 0.42)); hi.addQuadCurve(to: CGPoint(x: L * 0.95, y: -br * 0.6), control: CGPoint(x: L * 0.9, y: -tw * 0.6))
            l.stroke(hi, with: .color(.white.opacity(0.5)), style: StrokeStyle(lineWidth: tw * 0.22, lineCap: .round))
            // 곧은 대롱과 입 대는 자리
            Qi.tube(l, Path { $0.move(to: CGPoint(x: L * 0.05, y: 0)); $0.addLine(to: CGPoint(x: L * 0.7, y: 0)) }, tw)
            l.fill(Qd.topRound(CGRect(x: -L * 0.005, y: -tw * 0.62, width: L * 0.07, height: tw * 1.24), top: tw * 0.6, bottom: tw * 0.6), with: .color(Qi.C(Qi.goldD)))
            l.fill(ellipsePath(L * 0.005, 0, tw * 0.3, tw * 0.74), with: .color(Qi.C(Qi.goldL)))
            // 작은 피스톤 셋(큰 단추와 함께 내려간다)
            for i in 0..<3 {
                let x = L * (0.345 + 0.1 * Double(i)), d = clamp(press[i].x, -0.2, 1.2), cw = L * 0.07
                l.fill(Path(roundedRect: CGRect(x: x - cw * 0.16, y: -L * 0.15 + d * L * 0.04, width: cw * 0.32, height: L * 0.12), cornerRadius: 2), with: .color(Qi.C(Qi.goldD)))
                Qb.box(l, CGRect(x: x - cw / 2, y: -L * 0.07, width: cw, height: L * 0.25), cw * 0.3, Qi.gold)
                l.fill(Path(roundedRect: CGRect(x: x - cw * 0.3, y: -L * 0.05, width: cw * 0.18, height: L * 0.2), cornerRadius: cw * 0.09), with: .color(.white.opacity(0.4)))
                let cy = -L * 0.155 + d * L * 0.04
                l.fill(ellipsePath(x, cy + L * 0.012, cw * 0.62, L * 0.022), with: .color(Qb.dark(Self.caps[i], 0.25)))
                l.fill(ellipsePath(x, cy, cw * 0.62, L * 0.022), with: .color(Qi.C(Self.caps[i])))
            }
        }
    }

    private func piston(_ ctx: GraphicsContext, _ i: Int, _ T: Double) {
        let x = px(i), y = py, w = pw, d = clamp(press[i].x, -0.25, 1.25), hex = Self.caps[i], cy = y - w * 0.46 + d * w * 0.2
        let hint = idle > 5 ? max(0, sin(T * 2.4 - Double(i) * 0.9)) : 0
        let box = CGRect(x: x - w * 0.6, y: y - w * 0.8, width: w * 1.2, height: w * 1.4)
        ctx.volume(box) { l in
            Qb.box(l, CGRect(x: x - w * 0.36, y: y - w * 0.1, width: w * 0.72, height: w * 0.56), w * 0.12, Qi.gold)        // 통
            l.fill(ellipsePath(x, y - w * 0.1, w * 0.36, w * 0.1), with: .color(Qi.C(Qi.goldD)))
            l.fill(Path(roundedRect: CGRect(x: x - w * 0.24, y: y - w * 0.02, width: w * 0.1, height: w * 0.4), cornerRadius: w * 0.05), with: .color(.white.opacity(0.4)))
            l.fill(Path(CGRect(x: x - w * 0.13, y: cy, width: w * 0.26, height: y - w * 0.1 - cy)), with: .color(Qi.C(Qi.goldD)))   // 자루
            l.fill(Path(CGRect(x: x - w * 0.13, y: cy, width: w * 0.08, height: y - w * 0.1 - cy)), with: .color(Qi.C(Qi.goldL)))
            // 단추 머리: 두툼한 색 원판
            l.fill(ellipsePath(x, cy + w * 0.11, w * 0.5, w * 0.2), with: .color(Qb.dark(hex, 0.3)))
            l.fill(Path(CGRect(x: x - w * 0.5, y: cy, width: w, height: w * 0.11)), with: .color(Qb.dark(hex, 0.3)))
            l.fill(ellipsePath(x, cy, w * 0.5, w * 0.2), with: .color(Qi.C(hex)))
            l.fill(ellipsePath(x, cy - w * 0.01, w * 0.36, w * 0.13), with: .color(Qb.lite(hex, 0.22 + 0.4 * max(hint, clamp(d, 0, 1)))))
            l.fill(ellipsePath(x - w * 0.2, cy - w * 0.07, w * 0.14, w * 0.04, -0.2), with: .color(.white.opacity(0.55)))
        }
        if hint > 0.02 { Qd.glow(ctx, x, cy, w * 0.8, .white, 0.3 * hint) }
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        if Qi.demo == 99 { Qi.iconSheet(ctx, W, H, clock.T); return }
        let T = clock.T, r = r, gy = gy, bl = clamp(blow.x, 0, 1.2), u = min(W, H, 600)
        // 풀밭 음악회: 하늘, 언덕, 해, 깃발 줄, 나무
        let hz = gy - r * 0.5
        Qg.skyHills(ctx, W, H, hz: hz, t: T, sky: (0xbfe3f2, 0xf2f8ee), far: 0xcdeacb, near: 0xb4e0b4)
        if pad || !wide { Qe.sun(ctx, W * 0.8, H * (pad ? 0.2 : 0.24), pad ? 46 : 34, t: T) }
        Qg.meadow(ctx, W, H, top: hz, t: T, tufts: pad ? 30 : 16)
        Qb.bunting(ctx, CGPoint(x: -20, y: H * 0.09), CGPoint(x: W + 20, y: H * 0.09), sag: pad ? 44 : H * 0.03, n: pad ? 17 : (wide ? 15 : 9), size: pad ? 34 : 22, T: T)
        if pad || wide { Qe.tree(ctx, W * 0.07, hz + u * 0.03, pad ? 110 : 56, t: T); Qe.tree(ctx, W * 0.95, hz + u * 0.02, pad ? 90 : 46, t: T, leaf: 0x7cc98a) }
        else { Qe.tree(ctx, W * 0.93, hz + 10, 52, t: T) }
        // 구경꾼: 소리가 나면 폴짝
        for (j, q) in pals.enumerated() {
            let a = min(1, hopT[j] / 0.5), h = Qd.hop(a), bob = abs(sin(T * 7 + Double(j) * 1.3)) * bl * q.2 * 0.22
            ctx.thing(q.0, q.1, gy + q.2 * 0.25 - h.up * q.2 * 0.7 - bob, k: q.2, t: T + Double(j), sx: h.sx, sy: h.sy)
        }
        // 단추에서 트럼펫으로 올라가는 대롱
        for i in 0..<3 {
            let a = CGPoint(x: px(i), y: py - pw * 0.05), b = at(0.345 + 0.1 * Double(i), 0.17)
            var p = Path(); p.move(to: a); p.addCurve(to: b, control1: CGPoint(x: a.x, y: a.y - (a.y - b.y) * 0.55), control2: CGPoint(x: b.x, y: b.y + (a.y - b.y) * 0.5))
            Qi.tube(ctx, p, pad ? 16 : 12, lit: clamp(press[i].x, 0, 1))
        }
        // 곰
        let look = N2.look(CGPoint(x: bx, y: gy - r * 2), look, reach: 240), happy = joy < 1 ? 1.0 : (bl > 0.5 ? 1 : 0)
        N2.buddy(ctx, 0, bx, gy, r: r, T: T, look: look, joy: happy, hop: abs(sin(T * 9)) * bl * 0.05 + abs(Qi.wob(joy, speed: 14, fade: 4)) * 0.3, seed: 2)
        let fur = Color(hex: N2.furs[0]), dk = shade(N2.furs[0], -0.16), hy = gy - r * 2.05 - abs(sin(T * 9)) * bl * r * 0.05
        for s in [-1.0, 1.0] {                                                                  // 볼이 빵빵
            let cr = r * (0.26 + 0.2 * bl)
            ctx.fill(ellipsePath(bx + s * r * 0.66, hy + r * 0.34, cr, cr * 0.9), with: .color(fur))
            ctx.fill(ellipsePath(bx + s * r * 0.7, hy + r * 0.36, cr * 0.55, cr * 0.4), with: .color(Qi.C(0xe9867a, 0.35 + 0.3 * bl)))
        }
        trumpet(ctx, T)
        let paw = at(0.2, 0.02), sh = CGPoint(x: bx + r * 0.55, y: gy - r * 1.0)                 // 트럼펫을 받친 팔
        ctx.stroke(Path { $0.move(to: sh); $0.addQuadCurve(to: paw, control: CGPoint(x: sh.x + r * 0.5, y: sh.y + r * 0.2)) }, with: .color(dk), style: StrokeStyle(lineWidth: r * 0.34, lineCap: .round))
        ctx.fill(ellipsePath(paw.x, paw.y, r * 0.24, r * 0.22), with: .color(fur))
        // 단추 받침과 단추
        let base = CGRect(x: px(0) - pw * 0.72, y: py + pw * 0.3, width: gap * 2 + pw * 1.44, height: pw * 0.34)
        Qe.shadow(ctx, W / 2, base.maxY + 4, Double(base.width) * 0.54, o: 0.1)
        Qe.wood(ctx, base, radius: pw * 0.14, .beech, under: 6)
        for i in 0..<3 { piston(ctx, i, T) }
        notes.draw(ctx); sparks.draw(ctx)
    }
}

extension Play {
    static let trumpet = Play(id: "trumpet", name: "트럼펫", hint: "단추를 누르고 있으면 트럼펫 소리가 나요.", make: { TrumpetPlay() }) { g, t in
        // 금빛 트럼펫: 단추 셋이 차례로 내려가고 나팔 입에서 음표가 나온다
        let n = Int(t * 2) % 3, e = (t * 2).truncatingRemainder(dividingBy: 1), gold = Qi.C(Qi.gold), goldD = Qi.C(Qi.goldD)
        var b = g; b.translateBy(x: 50, y: 60); b.rotate(by: .radians(-0.22 + sin(t * 4) * 0.03)); b.translateBy(x: -50, y: -46)
        let d = Pen(g: b, k: 1)
        d.l([(30, 62), (30, 72), (58, 72), (58, 62)], goldD, 4)
        d.l([(10, 62), (64, 62)], gold, 5.5); d.l([(12, 60.6), (62, 60.6)], Qi.C(Qi.goldL), 1.2)
        d.p([(62, 59), (76, 56), (88, 46), (88, 78), (76, 68), (62, 65)], gold); d.e(88, 62, 3.2, 16, Qi.C(Qi.goldL)); d.e(88.6, 62, 2, 13.5, Qi.C(0x8a5f1e))
        d.r(6, 58.5, 6, 7, 2.5, goldD)
        for i in 0..<3 {
            let x = 34.0 + Double(i) * 9, dn = i == n ? sin(e * .pi) * 4 : 0
            d.r(x - 1.2, 47 + dn, 2.4, 10, 1, goldD); d.r(x - 3.4, 55, 6.8, 14, 2.4, gold)
            d.e(x, 47 + dn, 4.2, 2.2, [Color.coral, .mustard, .sky][i])
        }
        Qi.note(g, 86 + e * 6, 40 - e * 14, 4, [Color.coral, .mustard, .sky][n], rot: sin(t * 5) * 0.2, o: 1 - e * 0.8)
    }
}
