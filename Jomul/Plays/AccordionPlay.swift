import SwiftUI

/// 아코디언: 양쪽 통을 손가락으로 잡고 벌리거나 오므리면(두 손가락으로 벌리기·오므리기, 한 손가락으로 한쪽만 끌기)
/// 주름통이 늘었다 줄었다 하며 바람이 지나가는 만큼 소리가 난다. 빨리 움직일수록 크게, 멈추면 조용히.
/// 오른쪽 통의 큰 자개 단추 넷이 화음(도·파·솔·라단조)을 고른다. 단추를 누르면 그 화음이 한 번 "뿡" 하고 울린다.
final class AccordionPlay: ToyModel {
    private static let chords: [[Double]] = [[261.63, 329.63, 392], [261.63, 349.23, 440], [246.94, 293.66, 392], [261.63, 329.63, 440]]
    private static let roots = [130.81, 174.61, 196, 220.0]
    private static let tints: [UInt32] = [0xe8604a, 0xf5c93a, 0x4fb8a0, 0x4fa3dc]
    private struct Grip { var side: Int; var x0: Double; var e0: Double }
    private var clock = Clock(), sparks = Sparks(), notes = QiNotes()
    private var W = 0.0, H = 0.0
    private var e = [-1.0, -1.0]                                            // 왼쪽·오른쪽으로 벌어진 만큼(pt)
    private var grips: [Int: Grip] = [:]
    private var chord = 0, btnT = [9.0, 9.0, 9.0, 9.0], puff = 9.0, lastW = 0.0, speed = 0.0, amp = 0.0, noteT = 0.0
    private var idle = 0.0, bump = [9.0, 9.0]
    private var rolls = Rolls()   // 화면이 돌면 아코디언이 통째로 굴러서 제자리를 찾는다
    deinit { QiHold.shared.rest() }

    // MARK: 자리

    private var pad: Bool { Qi.pad(W, H) }
    private var wide: Bool { Qi.wide(W, H) }
    private var bxw: Double { pad ? 150 : (wide ? 140 : 96) }               // 통 너비
    private var ah: Double { pad ? 380 : (wide ? min(H * 0.6, 240) : min(H * 0.42, 310)) }
    private var bmin: Double { pad ? 110 : 70 }
    private var emax: Double { (min(W - bxw * 2 - 24, pad ? 470 : 420) - bmin) / 2 }
    private var cy: Double { H * (pad ? 0.6 : (wide ? 0.62 : 0.58)) }
    private var xL: Double { W / 2 - bmin / 2 - e[0] }
    private var xR: Double { W / 2 + bmin / 2 + e[1] }
    private var top: Double { cy - ah / 2 }
    private var grid: Bool { ah < 290 }                                     // 낮은 화면: 단추를 두 줄로
    private var br: Double { grid ? min(bxw / 4 - 4, ah / 4 - 8) : min(bxw * 0.36, (ah - 30) / 8 - 3) }
    private func btn(_ i: Int) -> CGPoint {
        if grid { return CGPoint(x: xR + bxw * (i % 2 == 0 ? 0.27 : 0.73), y: cy + (i < 2 ? -1 : 1) * ah * 0.22) }
        return CGPoint(x: xR + bxw * 0.5, y: top + 15 + (Double(i) * 2 + 1) * (ah - 30) / 8)
    }

    // MARK: 흐름

    func tick(_ date: Date, _ size: CGSize) {
        W = size.width; H = size.height
        guard W > 0 else { return }
        if e[0] < 0 { e = [emax * 0.45, emax * 0.45] }
        e = [min(e[0], emax), min(e[1], emax)]
        let dt = clock.step(date); sparks.tick(dt); notes.tick(dt)
        puff += dt; idle += dt
        for i in 0..<4 { btnT[i] += dt }
        for i in 0..<2 { bump[i] += dt }
        rolls.track(size, dt, [CGPoint(x: (xL + xR) / 2, y: cy)], r: (xR - xL) / 2 + bxw)
        guard dt > 0 else { return }
        if Qi.demo == 1 { chord = 2; e[1] = emax * (0.5 + 0.45 * sin(clock.T * 2.8)); e[0] = emax * (0.5 + 0.3 * sin(clock.T * 2.8)) }    // (확인용) 혼자 움직이는 주름통
        let w = e[0] + e[1], v = abs(w - lastW) / dt
        lastW = w
        speed += (v - speed) * min(1, dt * (v > speed ? 16 : 5))
        var a = pow(clamp(speed / 420, 0, 1), 0.6)
        if puff < 0.45 { a = max(a, sin(puff / 0.45 * .pi) * 0.75) }         // 단추를 누르면 한 번 뿡
        amp += (a - amp) * min(1, dt * 18)
        guard amp > 0.02 else { for s in 0..<5 { QiHold.shared.off(s) }; return }
        let c = Self.chords[chord]
        for s in 0..<3 { QiHold.shared.set(s, c[s], amp * 0.8, .reed) }
        QiHold.shared.set(3, c[2] * 1.007, amp * 0.45, .reed)                // 살짝 어긋난 리드(떨리는 맛)
        QiHold.shared.set(4, Self.roots[chord], amp * 0.7, .reed)
        idle = 0; noteT -= dt
        if amp > 0.3, noteT <= 0 {
            noteT = 0.3
            notes.add(xR + bxw * Double.random(in: 0.2...0.8), top - 4, vx: Double.random(in: -30...50), vy: -170, c: Qi.C(Self.tints[chord]), s: pad ? 9 : 7)
        }
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        guard W > 0, e[0] >= 0 else { return }
        switch phase {
        case .began:
            idle = 0
            if let i = (0..<4).first(where: { hypot(p.x - btn($0).x, p.y - btn($0).y) < max(30, br * 1.08) }) {    // 화음 단추
                chord = i; btnT[i] = 0; puff = 0; S.click(true); Haptic.buzz(6)
                sparks.add(0, btn(i).x, btn(i).y, vy: -120, life: 0.5, c: Qi.C(Self.tints[i]), size: 0.8)
                grips[id] = Grip(side: 1, x0: p.x, e0: e[1]); return
            }
            if abs(p.y - cy) < ah / 2 + 44, p.x > xL - bxw - 34, p.x < xR + bxw + 34 {                             // 통을 잡는다
                let side = p.x < (xL + xR) / 2 ? 0 : 1
                grips[id] = Grip(side: side, x0: p.x, e0: e[side]); S.knock(.cork, 0.35); Haptic.buzz(4); bump[side] = 0; return
            }
            S.tick(Int.random(in: 0...5)); Haptic.buzz(3); sparks.add(0, p.x, p.y, vy: -90, life: 0.6, c: .white, size: 0.7)
        case .moved:
            guard let g = grips[id] else { return }
            let want = g.e0 + (g.side == 0 ? -1 : 1) * (p.x - g.x0), now = clamp(want, 0, emax)
            if now != e[g.side], want != now, bump[g.side] > 0.3 { bump[g.side] = 0; S.knock(.cork, 0.3); Haptic.buzz(5) }   // 끝까지 가면 툭
            e[g.side] = now
        case .ended:
            grips[id] = nil
        }
    }

    // MARK: 그림

    private func box(_ ctx: GraphicsContext, _ r: CGRect, left: Bool, _ T: Double) {
        let w = Double(r.width), h = Double(r.height), bw = Qi.wob(bump[left ? 0 : 1], speed: 30, fade: 9) * 3
        var g = ctx; g.translateBy(x: (left ? -1 : 1) * bw, y: 0)
        g.volume(r) { l in
            Qb.box(l, r, w * 0.16, 0x2f7f8c)
            l.stroke(Path(roundedRect: r.insetBy(dx: w * 0.07, dy: w * 0.07), cornerRadius: w * 0.11), with: .color(Qi.C(0xfbf3df, 0.75)), lineWidth: max(2.5, w * 0.025))
            for cx in [r.minX + w * 0.1, r.maxX - w * 0.1] { for cyy in [r.minY + w * 0.1, r.maxY - w * 0.1] { l.fill(ellipsePath(cx, cyy, w * 0.035, w * 0.035), with: .color(Qi.C(Qi.goldL))) } }
            guard left else { return }
            // 왼쪽 통: 낮은 소리 단추들과 손목 끈
            let rows = Int(h / (w * 0.26))
            for j in 0..<rows { for q in 0..<2 {
                let x = r.minX + w * (0.5 + 0.2 * Double(q)) + (j % 2 == 0 ? 0 : w * 0.05), y = r.minY + h * (Double(j) + 0.8) / (Double(rows) + 0.6)
                l.fill(ellipsePath(x, y + 1.5, w * 0.065, w * 0.065), with: .color(Qi.C(0x1f5a66))); l.fill(ellipsePath(x, y, w * 0.06, w * 0.06), with: .color(Qi.C(0xfbf3df)))
            } }
            Qb.box(l, CGRect(x: r.minX + w * 0.14, y: r.minY + h * 0.12, width: w * 0.2, height: h * 0.76), w * 0.08, 0x7a5536)
        }
    }

    private func bellows(_ ctx: GraphicsContext, _ T: Double) {
        let x0 = xL - 2, x1 = xR + 2, w = x1 - x0, n = pad ? 11 : 9, y0 = top + ah * 0.05, y1 = top + ah * 0.95
        let deep = clamp(16 - w * 0.03, 5, 14) * (pad ? 1.3 : 1)             // 오므릴수록 주름이 깊다
        func x(_ i: Int) -> Double { x0 + w * Double(i) / Double(n * 2) }
        ctx.volume(CGRect(x: x0, y: y0, width: w, height: y1 - y0)) { l in
            for i in 0..<(n * 2) {
                let a = x(i), b = x(i + 1), ya = i % 2 == 0 ? 0 : deep, yb = i % 2 == 0 ? deep : 0
                var p = Path(); p.move(to: CGPoint(x: a, y: y0 + ya)); p.addLine(to: CGPoint(x: b + 0.6, y: y0 + yb)); p.addLine(to: CGPoint(x: b + 0.6, y: y1 - yb)); p.addLine(to: CGPoint(x: a, y: y1 - ya)); p.closeSubpath()
                l.fill(p, with: .color(Qi.C(i % 2 == 0 ? 0xd9544a : 0xb53c38)))
            }
        }
        for i in stride(from: 0, through: n * 2, by: 2) {                    // 주름 마루의 크림색 테
            ctx.stroke(Path { $0.move(to: CGPoint(x: x(i), y: y0)); $0.addLine(to: CGPoint(x: x(i), y: y1)) }, with: .color(Qi.C(0xfbe3b0)), style: StrokeStyle(lineWidth: pad ? 4 : 3, lineCap: .round))
            for yy in [y0, y1] { ctx.fill(ellipsePath(x(i), yy, pad ? 5 : 4, pad ? 5 : 4), with: .color(Qi.C(Qi.goldL))) }
        }
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0, e[0] >= 0 else { return }
        if Qi.demo == 99 { Qi.iconSheet(ctx, W, H, clock.T); return }
        let T = clock.T, a = clamp(amp, 0, 1)
        Backdrops.plain(ctx, W, H, 0xf0d2a6)
        // 아코디언: 주름통과 두 통
        let wobY = sin(puff * 30) * (puff < 0.45 ? 3 * (1 - puff / 0.45) : 0)
        let whole = rolls.on(ctx, 0)
        var g = whole; g.translateBy(x: 0, y: wobY)
        bellows(g, T)
        let lr = CGRect(x: xL - bxw, y: top, width: bxw, height: ah), rr = CGRect(x: xR, y: top, width: bxw, height: ah)
        box(g, lr, left: true, T); box(g, rr, left: false, T)
        for i in 0..<4 {                                                     // 화음 단추(자개): 고른 단추에 불이 켜진다
            let b = btn(i), on = i == chord, hint = idle > 5 ? max(0, sin(T * 2.4 - Double(i) * 0.8)) : 0
            let pop = btnT[i] < 0.4 ? sin(btnT[i] / 0.4 * .pi) * (1 - btnT[i] / 0.4) * 0.2 - (btnT[i] < 0.08 ? 0.08 : 0) : 0, r = br * (1 + pop)
            if on { Qd.glow(g, b.x, b.y, r * 1.7, Qi.C(Self.tints[i]), 0.5 + 0.3 * a) }
            g.fill(ellipsePath(b.x, b.y + r * 0.12, r, r), with: .color(Qi.C(0x1f5a66)))
            g.fill(ellipsePath(b.x, b.y, r, r), with: .color(Qi.C(0xfbf3df)))
            Qb.ball(g, b.x, b.y - r * 0.03, r * 0.78, on ? Self.tints[i] : Qb.liteHex(Self.tints[i], 0.25 - 0.2 * hint))
            if on { g.stroke(ellipsePath(b.x, b.y, r * 1.08, r * 1.08), with: .color(.white.opacity(0.9)), lineWidth: 3) }
        }
        if idle > 5, grips.isEmpty {                                         // 귀띔: 양쪽 통이 은은히 빛난다
            let o = 0.2 + 0.15 * sin(T * 3)
            Qd.glow(whole, lr.midX, cy, bxw * 0.9, .white, o); Qd.glow(whole, rr.midX, cy, bxw * 0.9, .white, o * 0.6)
        }
        notes.draw(ctx); sparks.draw(ctx)
    }
}

extension Play {
    static let accordion = Play(id: "accordion", name: "아코디언", hint: "양쪽을 잡고 벌렸다 오므리면 소리가 나요.", make: { AccordionPlay() }) { g, t in
        // 늘었다 줄었다 하는 주름통
        let d = Pen(g: g, k: 1), w = 22 + sin(t * 2.4) * 9, x0 = 50 - w / 2, n = 5
        for i in 0..<(n * 2) {
            let a = x0 + w * Double(i) / Double(n * 2), b = x0 + w * Double(i + 1) / Double(n * 2), ya = i % 2 == 0 ? 0.0 : 2.5, yb = i % 2 == 0 ? 2.5 : 0.0
            d.p([(a, 44 + ya), (b + 0.3, 44 + yb), (b + 0.3, 82 - yb), (a, 82 - ya)], i % 2 == 0 ? Qi.C(0xd9544a) : Qi.C(0xb53c38))
        }
        for s in [-1.0, 1.0] {
            let x = s < 0 ? x0 - 17 : x0 + w
            d.r(x, 40, 17, 46, 4, Qi.C(0x2f7f8c)); d.r(x, 40, 17, 4, 2, Qi.C(0x4fa3ae))
            if s < 0 { for j in 0..<4 { d.e(x + 10, 49 + Double(j) * 9.5, 1.8, 1.8, Qi.C(0xfbf3df)) }; d.r(x + 2.5, 46, 3.5, 34, 1.5, Qi.C(0x7a5536)) }
            else { for (j, c) in [Color.coral, .mustard, .sage, .sky].enumerated() { d.e(x + 8.5, 48 + Double(j) * 10, 3.6, 3.6, Qi.C(0xfbf3df)); d.e(x + 8.5, 48 + Double(j) * 10, 2.5, 2.5, c) } }
        }
        Qi.note(g, 78, 30 - (t * 0.8).truncatingRemainder(dividingBy: 1) * 10, 3.6, .coral, rot: sin(t * 4) * 0.2, o: 1 - (t * 0.8).truncatingRemainder(dividingBy: 1) * 0.8)
    }
}
