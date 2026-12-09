import SwiftUI

/// 개구리 합창단: 밤 연못, 연잎 위에 크기가 다른 개구리들이 반달 모양으로 둘러앉았다. 큰 개구리는 낮은 소리, 작은 개구리는 높은 소리(오음계).
/// 톡 누르면 목을 부풀리고 누르고 있는 동안 한 음을 노래한다. 여러 손가락이면 화음, 손가락을 밀면 옆 개구리로 이어진다.
/// 그루터기 위의 두꺼비 지휘자를 누르면 지휘봉을 톡톡 치고, 개구리들이 짧은 돌림노래를 부른 뒤 다 같이 화음으로 맺는다.
/// 물을 치면 물결이 번진다. 화면은 연못 물빛 하나뿐이고 연잎·개구리·지휘자만 있다.
final class ChoirPlay: ToyModel {
    private struct Singer { var sing = 0.0, age = 9.0, noteT = 0.0, bob = 9.0; var puff = QdSpring() }
    private struct Ring { var x: Double, y: Double; var t = 0.0, s = 1.0 }
    /// 낮은 개구리부터: 보라·초록·연두·노랑·주황·분홍 …
    private static let order = [3, 1, 0, 5, 2, 6, 4, 3]
    /// 돌림노래 세 곡(개구리 번호, -1은 쉼). 둘째 목소리는 네 박 뒤에 같은 가락으로 들어온다.
    private static let songs: [[Int]] = [[0, 1, 2, 0, 2, 3, 4, -1, 4, 3, 2, 0], [0, 2, 3, 2, 4, 3, 5, -1, 5, 4, 3, 0], [5, 4, 3, 2, 3, 2, 1, -1, 0, 2, 3, 5]]

    private var clock = Clock(), sparks = Sparks(), notes = QiNotes()
    private var W = 0.0, H = 0.0
    private var rolls = Rolls()                                             // 화면이 돌면 연잎의 개구리들과 지휘자가 굴러서 제자리를 찾는다
    private var singers: [Singer] = []
    private var fingers: [Int: Int] = [:], pts: [Int: CGPoint] = [:]
    private var rings: [Ring] = []
    private var round = -1.0, song = 0, idle = 0.0, toadT = 9.0, joyT = 9.0, energy = 0.0, demoDone = false
    deinit { QiHold.shared.rest() }

    // MARK: 자리

    private var pad: Bool { Qi.pad(W, H) }
    private var wide: Bool { Qi.wide(W, H) }
    private var n: Int { pad ? 8 : 6 }
    private func radius(_ i: Int) -> Double {
        let big = pad ? 68.0 : (wide ? 40 : 44), small = pad ? 40.0 : 27
        return big + (small - big) * Double(i) / Double(n - 1)
    }
    /// i번째 연잎 가운데: 지휘자를 둘러싼 반달
    private func seat(_ i: Int) -> CGPoint {
        let f = Double(i) / Double(n - 1)
        if wide, !pad { return CGPoint(x: W * (0.1 + 0.8 * f), y: H * 0.62 - sin(f * .pi) * H * 0.1) }      // 가로: 한 줄로, 가운데가 멀다
        let a = (200 - 220 * f) * .pi / 180, cx = W / 2 + (radius(0) - radius(n - 1)) * 0.75
        let rx = pad ? min(W * 0.37, 400) : (W / 2 - radius(0) * 1.4 - 4) / 0.94, ry = pad ? min(H * 0.2, 290) : H * 0.2
        return CGPoint(x: cx + cos(a) * rx, y: H * (pad ? 0.56 : 0.62) - sin(a) * ry)
    }
    private func body(_ i: Int) -> CGPoint { let s = seat(i), r = radius(i); return CGPoint(x: s.x, y: s.y - r * 0.7 + abs(Qi.wob(singers[i].bob, speed: 16, fade: 5)) * 5) }
    private var toad: (x: Double, y: Double, r: Double) { (W / 2, H * (pad ? 0.8 : (wide ? 0.8 : 0.86)), pad ? 66 : (wide ? 36 : 46)) }
    private func skin(_ i: Int) -> Int { Self.order[i % Self.order.count] }
    private func tint(_ i: Int) -> Color { Qb.c(FrogsPlay.skins[skin(i)].0) }

    // MARK: 흐름

    func tick(_ date: Date, _ size: CGSize) {
        W = size.width; H = size.height
        guard W > 0 else { return }
        if singers.count != n { singers = [Singer](repeating: Singer(), count: n); fingers = [:] }
        let dt = clock.step(date); sparks.tick(dt); notes.tick(dt)
        rolls.track(size, dt, (0..<n).map { seat($0) } + [CGPoint(x: toad.x, y: toad.y)], r: radius(n / 2))
        idle += dt; toadT += dt; joyT += dt
        for i in rings.indices { rings[i].t += dt }
        rings.removeAll { $0.t > 1.3 }
        if Qi.demo == 2, !demoDone, clock.T > 0.2 { demoDone = true; round = 2.2 }      // (확인용) 돌림노래 한가운데
        let held = Set(fingers.values)
        var live = 0
        for i in 0..<n {
            if held.contains(i) || (Qi.demo == 1 && i % 2 == 0) { singers[i].sing = max(singers[i].sing, 0.1) }
            singers[i].age += dt; singers[i].bob += dt
            let on = singers[i].sing > 0
            if on {
                live += 1; singers[i].sing -= dt; singers[i].noteT -= dt
                QiHold.shared.set(i, PENTA[i], 0.8, .frog)
                if singers[i].noteT <= 0 {                                // 노래하는 동안 음표가 퐁퐁
                    singers[i].noteT = 0.42
                    let b = body(i), r = radius(i)
                    notes.add(b.x + Double.random(in: -0.3...0.3) * r, b.y - r * 1.1, vx: Double.random(in: -30...30), vy: -150, c: tint(i), s: clamp(r * 0.17, 5.5, 9))
                }
            } else { QiHold.shared.off(i) }
            singers[i].puff.step(on ? 1 : 0, dt, k: 260, c: 16)
        }
        energy += ((live > 0 ? 1 : 0) - energy) * min(1, dt * (live > 0 ? 4 : 0.8))
        guard round >= 0 else { return }
        let prev = round, b0 = 0.62, bt = 0.36
        round += dt
        for k in 0..<2 where prev <= Double(k) * 0.28 && round > Double(k) * 0.28 { S.tick(3); S.wood(PENTA[5], 0.3); toadT = 0; Haptic.buzz(4) }   // 지휘봉 톡톡
        guard round >= b0 else { return }
        let k = Int((round - b0) / bt)
        if prev < b0 || k != Int((prev - b0) / bt) { beat(k) }
    }

    private func beat(_ k: Int) {
        let m = Self.songs[song % Self.songs.count], L = m.count
        if k < L + 4 {
            for v in 0..<2 { let j = k - v * 4; if j >= 0, j < L, m[j] >= 0 { sing(m[j] + (v == 1 ? n - 6 : 0), 0.3) } }
            toadT = 0
        } else if k == L + 4 {                                            // 다 같이 화음으로 맺는다
            for i in [0, 2, 3, 5] { sing(i, 1.4) }
            for i in 0..<n { singers[i].bob = 0 }
            joyT = 0; toadT = 0; Haptic.buzz(12); World.shared.add(4)
            let t = toad
            sparks.burst(t.x, t.y - t.r * 1.6, n: 16, kind: 0, speed: 260, colors: [Qi.C(0xfff3a8), .white, .mustard, Qi.C(0xbfe8a0)])
        } else if k >= L + 9 { round = -1; song += 1 }
    }

    private func sing(_ i: Int, _ dur: Double) {
        guard singers.indices.contains(i) else { return }
        if singers[i].sing <= 0 {
            singers[i].age = 0; singers[i].bob = 0; singers[i].noteT = 0
            let s = seat(i)
            ripple(s.x, s.y + radius(i) * 0.2, 0.8 + radius(i) / 50)
        }
        singers[i].sing = max(singers[i].sing, dur); idle = 0
    }
    private func ripple(_ x: Double, _ y: Double, _ s: Double) { rings.append(Ring(x: x, y: y, s: s)); if rings.count > 30 { rings.removeFirst() } }

    private func frogAt(_ p: CGPoint) -> Int? {
        var best: Int?, bd = 1e9
        for i in 0..<n { let b = body(i), d = hypot(p.x - b.x, p.y - b.y) / max(46, radius(i) * 1.35); if d < 1, d < bd { bd = d; best = i } }
        return best
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        guard W > 0, singers.count == n else { return }
        switch phase {
        case .began:
            pts[id] = p; idle = 0
            let t = toad
            if hypot(p.x - t.x, p.y - t.y) < max(50, t.r * 1.5) {         // 지휘자: 돌림노래 시작(부르는 중이면 꾸벅)
                toadT = 0; Haptic.buzz(7)
                if round < 0 { round = 0 } else { S.wood(PENTA[3], 0.4) }
                return
            }
            if let i = frogAt(p) { fingers[id] = i; sing(i, 0.45); S.drop(PENTA[i], 0.12); Haptic.buzz(radius(i) > 40 ? 7 : 4); return }
            ripple(p.x, p.y, 1); S.drop(PENTA[Int.random(in: 3...8)], 0.3); Haptic.buzz(4)
            for j in 0..<4 { sparks.add(3, p.x, p.y, vx: (Double(j) - 1.5) * 34, vy: -120 - Double(j % 2) * 40, life: 0.5, c: .white.opacity(0.8), size: 0.8) }
        case .moved:
            pts[id] = p
            guard let old = fingers[id], let i = frogAt(p), i != old else { return }
            fingers[id] = i; sing(i, 0.45); Haptic.buzz(4)                // 밀면 옆 개구리로 이어진다
        case .ended: fingers[id] = nil; pts[id] = nil
        }
    }

    // MARK: 그림

    private func padArt(_ ctx: GraphicsContext, _ c: CGPoint, _ rx: Double, _ rot: Double, _ dip: Double, _ T: Double) {
        let y = c.y + sin(T * 1.1 + rot * 5) * 1.5 + dip
        ctx.fill(ellipsePath(c.x, y + rx * 0.1, rx * 1.06, rx * 0.45), with: .color(Qi.C(0x10203f, 0.3)))
        var g = ctx; g.translateBy(x: c.x, y: y); g.scaleBy(x: 1, y: 0.42); g.rotate(by: .radians(rot))
        func leaf(_ r: Double) -> Path { var p = Path(); p.move(to: .zero); p.addArc(center: .zero, radius: r, startAngle: .radians(0.2), endAngle: .radians(TAU - 0.2), clockwise: false); p.closeSubpath(); return p }
        var under = g; under.translateBy(x: 0, y: rx * 0.14)
        under.fill(leaf(rx), with: .color(Qi.C(0x2f7568)))
        g.fill(leaf(rx), with: .color(Qi.C(0x4a9c82))); g.fill(leaf(rx * 0.9), with: .color(Qi.C(0x5fb294)))
        for j in 1..<7 {
            let a = 0.2 + Double(j) * (TAU - 0.4) / 7
            g.stroke(Path { $0.move(to: CGPoint(x: cos(a) * rx * 0.14, y: sin(a) * rx * 0.14)); $0.addLine(to: CGPoint(x: cos(a) * rx * 0.78, y: sin(a) * rx * 0.78)) },
                     with: .color(Qi.C(0x3f8a74, 0.6)), style: StrokeStyle(lineWidth: max(2, rx * 0.045), lineCap: .round))
        }
        g.fill(ellipsePath(-rx * 0.35, -rx * 0.45, rx * 0.3, rx * 0.16, -0.5), with: .color(.white.opacity(0.16)))
    }
    func draw(_ ctx: GraphicsContext) {
        guard W > 0, singers.count == n else { return }
        if Qi.demo == 99 { Qi.iconSheet(ctx, W, H, clock.T); return }
        let T = clock.T
        Backdrops.plain(ctx, W, H, 0x27437c)                                  // 연못 물빛 하나
        for r in rings {
            for k in 0..<2 {
                let t = r.t - Double(k) * 0.22; guard t > 0 else { continue }
                let rx = (10 + t * 62) * r.s, o = max(0, 1 - t / 1.05)
                ctx.stroke(ellipsePath(r.x, r.y, rx, rx * 0.4), with: .color(.white.opacity(0.5 * o)), lineWidth: 2.5 + 1.5 * o)
            }
        }
        // 연잎과 개구리(먼 것부터)
        let nearest = pts.values.first
        for i in (0..<n).sorted(by: { seat($0).y < seat($1).y }) {
            let ctx = rolls.on(ctx, i)
            let s = singers[i], r = radius(i), c = seat(i), b = body(i), puff = clamp(s.puff.x, 0, 1.25), on = s.sing > 0
            padArt(ctx, c, r * 1.32, 0.6 + Qi.rnd(i, 0.33) * 2.2, abs(Qi.wob(s.bob, speed: 16, fade: 5)) * 5, T)
            if puff > 0.03 { Qd.glow(ctx, b.x, b.y, r * 2.1, tint(i), 0.32 * min(1, puff)) }
            let start = Qi.wob(s.age, speed: 22, fade: 7) * 0.16, hum = on ? sin(s.age * 13) * 0.025 : sin(T * 2.2 + Double(i)) * 0.015
            let finale = joyT < 1.6, hop = finale ? abs(sin(joyT * 7 + Double(i) * 0.5)) * r * 0.3 * (1 - joyT / 1.6) : 0
            let target = round >= 0 ? CGPoint(x: toad.x, y: toad.y - toad.r) : nearest
            FrogsPlay.art(ctx, b.x, b.y - hop, r, skin: skin(i), sx: 1 + start * 0.7 - hum, sy: 1 - start + hum, rot: sin(T * 2.6 + Double(i) * 1.1) * 0.05 * energy * (on ? 0 : 1),
                          puff: max(puff, 0.25 * pow(max(0, sin(T * 1.3 + Double(i) * 2)), 2)), open: on ? 0.5 + 0.2 * sin(s.age * 9) : 0,
                          look: N2.look(b, target, reach: 240), shut: on ? 0 : N2.blink(T, Double(i) + 1), joy: finale)
        }
        // 그루터기와 두꺼비 지휘자
        let tc = rolls.on(ctx, n)
        let t = toad, tr = t.r, beatT = round >= 0 ? round : T * 0.25
        let hopA = Qi.wob(toadT, speed: 18, fade: 6), ty = t.y - abs(hopA) * tr * 0.25
        tc.fill(ellipsePath(t.x, t.y + tr * 1.25, tr * 1.75, tr * 0.5), with: .color(Qi.C(0x10203f, 0.3)))
        let stump = CGRect(x: t.x - tr * 1.3, y: t.y + tr * 0.75, width: tr * 2.6, height: tr * 0.9)
        tc.volume(stump) { l in
            l.fill(Path(roundedRect: stump, cornerRadius: tr * 0.3), with: .color(Qi.C(0x6f5644)))
            for q in [-0.7, -0.1, 0.5] { l.fill(Path(roundedRect: CGRect(x: t.x + q * tr, y: stump.minY + tr * 0.3, width: tr * 0.1, height: tr * 0.45), cornerRadius: tr * 0.05), with: .color(Qi.C(0x55402f))) }
            l.fill(ellipsePath(t.x, stump.minY + tr * 0.1, tr * 1.36, tr * 0.34), with: .color(Qi.C(0xb89468)))
            l.stroke(ellipsePath(t.x, stump.minY + tr * 0.1, tr * 0.8, tr * 0.19), with: .color(Qi.C(0x9a7850, 0.7)), lineWidth: max(2, tr * 0.05))
            l.fill(ellipsePath(t.x - tr * 1.0, stump.minY + tr * 0.5, tr * 0.36, tr * 0.2), with: .color(Qi.C(0x5fb294)))
        }
        if idle > 6, round < 0 { Qd.glow(tc, t.x, ty, tr * 2.4, Qi.C(0xfff3a8), 0.28 + 0.14 * sin(T * 3)) }     // 한동안 조용하면 지휘자가 은은히 빛난다
        let wave = round >= 0 ? max(0.01, (round - 0.62) / 0.36 * .pi / 11 * 2) : 0.01 + T * 0.1
        FrogsPlay.art(tc, t.x, ty, tr, skin: 2, sx: 1 + hopA * 0.1, sy: 1 - hopA * 0.14, puff: 0.2 + 0.15 * sin(T * 1.2), open: round >= 0.62 ? 0.3 : 0,
                      wave: wave, look: N2.look(CGPoint(x: t.x, y: ty), nearest, reach: 260), shut: N2.blink(T, 7), joy: joyT < 1.6)
        let d = tc.pen(t.x, ty, k: tr), wart = Qb.dark(FrogsPlay.skins[2].0, 0.25)
        for (wx, wy, ws) in [(-0.62, 0.3, 0.07), (0.66, 0.36, 0.06), (-0.4, -0.08, 0.05), (0.3, -0.02, 0.045)] { d.e(wx, wy, ws, ws * 0.8, wart) }
        d.p([(0, 0.52), (-0.34, 0.36), (-0.34, 0.7)], .coral); d.p([(0, 0.52), (0.34, 0.36), (0.34, 0.7)], .coral); d.e(0, 0.52, 0.1, 0.1, Qi.C(0xc9483a))   // 나비넥타이
        // 지휘봉: 오른손에서 뻗는다(박마다 까딱)
        let a = sin(wave * 11 + 1) * 0.14, hand = CGPoint(x: t.x + (1.2 + a) * tr, y: ty - 0.44 * tr)
        let ba = -1.05 + sin(beatT / 0.36 * .pi) * (round >= 0 ? 0.5 : 0.12) - (toadT < 0.2 && round >= 0 && round < 0.62 ? 0.5 : 0)
        let tip = CGPoint(x: hand.x + cos(ba) * tr * 1.25, y: hand.y + sin(ba) * tr * 1.25)
        tc.stroke(Path { $0.move(to: hand); $0.addLine(to: tip) }, with: .color(Qi.C(0xfffaf0)), style: StrokeStyle(lineWidth: max(3.5, tr * 0.1), lineCap: .round))
        Qd.glow(tc, tip.x, tip.y, tr * 0.45, Qi.C(0xfff3a8), 0.7); tc.fill(ellipsePath(tip.x, tip.y, tr * 0.1, tr * 0.1), with: .color(.white))
        notes.draw(ctx); sparks.draw(ctx)
    }
}

extension Play {
    static let choir = Play(id: "choir", name: "개구리 합창단", hint: "개구리를 누르면 노래해요. 두꺼비 지휘자도 눌러 보세요.", make: { ChoirPlay() }) { g, t in
        // 연잎 위에 큰 개구리부터 작은 개구리까지 셋, 차례로 목을 부풀리며 노래한다
        let n = Int(t * 1.5) % 3, e = (t * 1.5).truncatingRemainder(dividingBy: 1), sing = sin(e * .pi)
        g.fill(ellipsePath(50, 86, 45, 9), with: .color(Color(hex: 0x3f8a74))); g.fill(ellipsePath(50, 84, 45, 9), with: .color(Color(hex: 0x5fb294)))
        for (i, q) in [(21.0, 17.0, 3), (52.0, 13.5, 0), (77.0, 10.0, 6)].enumerated() {
            let me = i == n, p = me ? sing : 0
            FrogsPlay.art(g, q.0, 83 - q.1 * 0.95, q.1, skin: q.2, sx: 1 - p * 0.05, sy: 1 + p * 0.08, puff: p, open: p * 0.5, shut: me ? 0 : N2.blink(t, Double(i)))
            if me { Qi.note(g, q.0 + q.1 * 0.5, 83 - q.1 * 2.3 - e * 12, 3.6, Color(hex: FrogsPlay.skins[q.2].0), rot: sin(t * 5) * 0.2, o: 1 - e * 0.7) }
        }
    }
}
