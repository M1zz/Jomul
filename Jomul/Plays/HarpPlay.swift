import SwiftUI

/// 하프: 기둥·굽은 목·비스듬한 울림통으로 된 금빛 하프에 길이가 다른 줄 열 개. 손가락으로 쓸면 지나가는 줄마다 차례로 튕기고(빨리 쓸수록 크게),
/// 줄이 파르르 떨다가 잦아든다. 줄 하나를 톡 치면 그 줄만 울린다. 두 옥타브 오음계라 어떻게 쓸어도 고운 소리가 난다.
/// 기둥 꼭대기의 새와 방석 위 곰이 듣다가, 주르륵 길게 쓸면 좋아서 들썩인다.
final class HarpPlay: ToyModel {
    private struct Wire { var amp = 0.0, since = 9.0, dir = 1.0, at = 0.5 }
    private var clock = Clock(), sparks = Sparks()
    private var W = 0.0, H = 0.0
    private var u: Double { min(W, H) }
    private var wires = [Wire](repeating: Wire(), count: 10)
    private var fingers: [Int: CGPoint] = [:]
    private var joy = 0.0, run = 0.0, wow = 9.0, idle = 0.0, demoT = 0.0     // run: 잇달아 튕긴 줄 수(스르르 줄어든다)
    // 하프가 들어가는 칸
    private var big: Bool { Qd.big(W, H) }
    private var hw: Double { min(W * 0.88, H * 1.15, 540) }              // 아이패드에서도 하프는 손 크기 그대로
    private var hh: Double { min(H * 0.76, hw * 1.7, 800) }
    private var bx: Double { (W - hw) / 2 }
    private var by: Double { big ? H * 0.86 - hh : H * 0.13 }
    private func P(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: bx + x * hw, y: by + y * hh) }
    private var th: Double { hw * 0.075 }
    private var gap: Double { hw * 0.07 }
    private func sx(_ i: Int) -> Double { bx + hw * (0.2 + 0.07 * Double(i)) }
    private func neckY(_ fx: Double) -> Double { let f = (fx - 0.07) / 0.9; return 0.07 + 0.1 * sin(f * .pi * 0.9) + 0.06 * f }   // 목의 굽이(칸 비율)
    private func boardY(_ fx: Double) -> Double { 0.965 - (fx - 0.12) / 0.81 * 0.52 }                                           // 울림통 안쪽 모서리
    private func top(_ i: Int) -> Double { by + hh * neckY(0.2 + 0.07 * Double(i)) + th * 0.3 }
    private func bottom(_ i: Int) -> Double { by + hh * boardY(0.2 + 0.07 * Double(i)) + 2 }

    func tick(_ date: Date, _ size: CGSize) {
        W = size.width; H = size.height
        let dt = clock.step(date); sparks.tick(dt); wow += dt; idle += dt
        joy *= exp(-1.2 * dt); run = max(0, run - dt * 5)
        for i in 0..<10 { wires[i].since += dt; wires[i].amp *= exp(-2.4 * dt) }
        if Qd.demo > 0 { demoT += dt; let n = Int(demoT / 0.07); if n < 10, wires[n].since > 1 { pluck(n, 0.9, 1, by + hh * 0.5) }; if demoT > 2.2 { demoT = 0 } }   // (확인용)
    }

    private func pluck(_ i: Int, _ v: Double, _ dir: Double, _ y: Double) {
        guard wires[i].since > 0.07 else { return }
        S.pluck(PENTA[i], v); Haptic.buzz(v > 0.7 ? 6 : 4)
        wires[i] = Wire(amp: v, since: 0, dir: dir, at: clamp((y - top(i)) / max(1, bottom(i) - top(i)), 0.2, 0.8))
        joy = min(1.5, joy + 0.3); run += 1; idle = 0
        let c: Color = i % 5 == 0 ? .coral : (i % 5 == 3 ? .sky : .mustard)
        sparks.add(0, sx(i), clamp(y, top(i), bottom(i)), vx: dir * 60, vy: -60, life: 0.5, c: c, size: 0.6)
        if Int.random(in: 0..<3) == 0 { sparks.add(5, sx(i), top(i) - th, vx: Double.random(in: -20...20), vy: -60, life: 1.1, size: 1.1) }
        if run >= 7, wow > 2 {                                           // 길게 주르륵: 반짝이 잔치
            wow = 0; S.bell(PENTA[9] * 2, 0.25); Haptic.buzz(9)
            for j in 0..<10 { sparks.add(0, sx(j), top(j) - th * 0.5, vx: Double.random(in: -60...60), vy: -200, life: 1.0, c: [Color.mustard, .white, .coral][j % 3]) }
            sparks.hearts(bearAt.x, bearAt.y - bearK * 2, n: 2)
        }
    }

    private var bearK: Double { min(hw * 0.12, hh * 0.085) }
    private var bearAt: CGPoint { CGPoint(x: bx + hw * 0.78, y: by + hh * 0.97) }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        switch phase {
        case .began:
            fingers[id] = p
            let b = bearAt
            if hypot(p.x - b.x, p.y - (b.y - bearK)) < bearK * 1.2 { joy = 1.5; S.boing(PENTA[4], 0.5); Haptic.buzz(6); sparks.hearts(b.x, b.y - bearK * 2, n: 1); return }
            let i = clamp(Int(((p.x - sx(0)) / gap).rounded()), 0, 9)
            pluck(i, 0.7, p.x < sx(i) ? 1 : -1, p.y)
        case .moved:
            guard let q = fingers[id] else { return }
            fingers[id] = p
            let v = clamp(0.35 + abs(p.x - q.x) / 45, 0.35, 1)      // 빨리 쓸수록 크게
            let order = p.x > q.x ? Array(0..<10) : Array((0..<10).reversed())
            for i in order where (sx(i) - q.x) * (sx(i) - p.x) < 0 { pluck(i, v, p.x > q.x ? 1 : -1, p.y) }
        case .ended: fingers[id] = nil
        }
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        let T = clock.T, gold = Qd.C(0xe6bc45), goldD = Qd.C(0xc9952e), goldL = Qd.C(0xf5d778), th = th
        // 볕 드는 방: 물방울 벽지, 창, 깔개
        let fy = (by + hh * 0.93) / H
        Qd.room(ctx, W, H, wall: 0xefe8f6, tint: 0xe2d8ee, floor: 0xdcbf94, floorY: fy, pattern: 2)
        if bx > 140 {
            let ww = min(bx * 0.6, H * 0.34, 260)
            Qd.window(ctx, CGRect(x: bx * 0.5 - ww / 2, y: H * 0.2, width: ww, height: ww * 1.25), t: T, curtain: 0xb9a6e6, arch: true)
            Qd.picture(ctx, CGRect(x: W - bx * 0.5 - ww * 0.4, y: H * 0.22, width: ww * 0.8, height: ww * 0.9), kind: 0, tilt: 0.04)
            Qd.plant(ctx, W - bx * 0.45, H * fy + min(u * 0.05, 40), k: min(u * 0.11, 80), t: T, pot: 0x9a7fd0)
            if big {                                                     // 넓은 방: 깃발 줄, 그림 하나 더, 방석에 앉은 손님들
                Qd.bunting(ctx, from: CGPoint(x: -20, y: H * 0.09), to: CGPoint(x: W + 20, y: H * 0.09), sag: 44, n: 17, t: T, colors: [0xb9a6e6, 0xf5c93a, 0xe9a6b0, 0x4fb8a0])
                Qd.picture(ctx, CGRect(x: W - bx * 0.5 - 60, y: H * 0.22 + ww + 20, width: 120, height: 110), kind: 2, tilt: -0.04)
                for (j, kind) in [K.sheep, .chick].enumerated() {
                    let x = bx * (0.34 + Double(j) * 0.42), y = H * fy + 70 + Double(j) * 46, bob = abs(sin(T * 8 + Double(j))) * min(1, joy) * 12
                    ctx.fill(ellipsePath(x, y + 4, 62, 16), with: .color(Qd.C(j == 0 ? 0x4fb8a0 : 0xf5c93a)))
                    ctx.thing(kind, x, y - bob, k: j == 0 ? 50 : 46, t: T, flip: true, shadow: false)
                }
            }
        } else {
            // 좁은 화면: 줄 뒤는 비워 두고(줄이 잘 보이게) 머리 위에 깃발 줄만
            Qd.bunting(ctx, from: CGPoint(x: -20, y: H * 0.095), to: CGPoint(x: W + 20, y: H * 0.095), sag: H * 0.03, n: 9, t: T, colors: [0xb9a6e6, 0xf5c93a, 0xe9a6b0, 0x4fb8a0])
        }
        Qd.rug(ctx, bx + hw * 0.45, by + hh * 1.0, hw * 0.62, max(18, hh * 0.05), 0xb9a6e6, 0xf1e6c8)
        // 방석 위에서 듣는 곰
        let b = bearAt, bk = bearK, bob = abs(sin(T * 8)) * min(1, joy) * bk * 0.22
        ctx.fill(ellipsePath(b.x, b.y + bk * 0.08, bk * 1.15, bk * 0.3), with: .color(Qd.C(0xe8604a)))
        ctx.fill(ellipsePath(b.x, b.y, bk * 1.05, bk * 0.24), with: .color(Qd.C(0xf08a72)))
        var bg = ctx; bg.translateBy(x: b.x, y: b.y - bob); bg.rotate(by: .radians(sin(T * 1.4) * 0.05 * (1 + joy)))
        bg.thing(.bear, 0, 0, k: bk, t: T, sx: 1 + bob / bk * 0.2, sy: 1 + sin(T * 1.8) * 0.015, shadow: false)
        // 하프 틀: 받침, 울림통, 기둥, 굽은 목
        let frame = CGRect(x: bx, y: by, width: hw, height: hh)
        Backdrops.shadow(ctx, bx + hw * 0.3, by + hh * 1.0, hw * 0.4)
        ctx.volume(frame) { l in
            // 울림통(아래가 두껍고 위로 갈수록 가는 나무 통)
            var box = Path()
            box.move(to: P(0.1, 0.985)); box.addLine(to: P(0.12, 0.965)); box.addLine(to: P(0.93, 0.445)); box.addLine(to: P(0.93, 0.13))
            box.addQuadCurve(to: P(1.0, 0.16), control: P(0.99, 0.11)); box.addLine(to: P(1.0, 0.4))
            box.addQuadCurve(to: P(0.36, 0.995), control: P(0.8, 0.75)); box.closeSubpath()
            l.fill(box, with: .color(Qd.C(0xe9c98f)))
            var edge = Path(); edge.move(to: P(0.12, 0.965)); edge.addLine(to: P(0.93, 0.445))
            l.stroke(edge, with: .color(gold), style: StrokeStyle(lineWidth: th * 0.55, lineCap: .round))
            for (fx, s) in [(0.42, 1.0), (0.6, 0.85), (0.76, 0.7)] {                 // 소리 구멍
                let c = P(fx + 0.07, boardY(fx) + 0.075)
                l.fill(ellipsePath(c.x, c.y, th * 0.4 * s, th * 0.52 * s, -0.5), with: .color(Qd.C(0x8a6238)))
            }
            // 받침과 발
            l.fill(Path(roundedRect: CGRect(x: bx - hw * 0.02, y: by + hh * 0.955, width: hw * 0.42, height: hh * 0.05), cornerRadius: hh * 0.02), with: .color(goldD))
            l.fill(Path(roundedRect: CGRect(x: bx - hw * 0.02, y: by + hh * 0.955, width: hw * 0.42, height: hh * 0.018), cornerRadius: hh * 0.009), with: .color(gold))
            // 기둥
            let px = bx + hw * 0.07
            l.fill(Path(roundedRect: CGRect(x: px - th / 2, y: by + hh * 0.07, width: th, height: hh * 0.89), cornerRadius: th / 2), with: .color(gold))
            l.fill(Path(roundedRect: CGRect(x: px - th * 0.3, y: by + hh * 0.1, width: th * 0.22, height: hh * 0.82), cornerRadius: th * 0.11), with: .color(goldL))
            for fy in [0.2, 0.88] { l.fill(Path(roundedRect: CGRect(x: px - th * 0.7, y: by + hh * fy, width: th * 1.4, height: th * 0.45), cornerRadius: th * 0.2), with: .color(goldD)) }
            // 목
            var neck = Path(); neck.move(to: P(0.07, neckY(0.07)))
            for j in 1...24 { let fx = 0.07 + 0.89 * Double(j) / 24; neck.addLine(to: P(fx, neckY(fx))) }
            l.stroke(neck, with: .color(gold), style: StrokeStyle(lineWidth: th, lineCap: .round, lineJoin: .round))
            l.stroke(neck.offsetBy(dx: 0, dy: -th * 0.22), with: .color(goldL), style: StrokeStyle(lineWidth: th * 0.2, lineCap: .round, lineJoin: .round))
            // 기둥 머리 소용돌이
            let c = P(0.07, neckY(0.07))
            l.fill(ellipsePath(c.x, c.y, th * 0.95, th * 0.95), with: .color(goldD)); l.fill(ellipsePath(c.x, c.y, th * 0.6, th * 0.6), with: .color(gold)); l.fill(ellipsePath(c.x, c.y, th * 0.25, th * 0.25), with: .color(goldD))
        }
        // 줄
        for i in 0..<10 {
            let w = wires[i], x = sx(i), t0 = top(i), b0 = bottom(i)
            let off = w.amp * sin(w.since * 46) * w.dir * min(gap * 0.45, 20)
            let lw = max(4.5, min(10, gap * 0.3)) - Double(i) * 0.25
            func line(_ o: Double) -> Path { var p = Path(); p.move(to: CGPoint(x: x, y: t0)); p.addQuadCurve(to: CGPoint(x: x, y: b0), control: CGPoint(x: x + o * 2, y: t0 + (b0 - t0) * w.at)); return p }
            let base: Color = i % 5 == 0 ? .coral : (i % 5 == 3 ? .sky : Qd.C(0xfffaf0))
            let hint = idle > 5 ? max(0, sin(T * 2.2 - Double(i) * 0.5)) * 0.5 : 0        // 가만있으면 줄이 차례로 반짝
            if w.amp > 0.08 { ctx.stroke(line(-off), with: .color(base.opacity(0.3)), style: StrokeStyle(lineWidth: lw, lineCap: .round)) }
            ctx.stroke(line(off), with: .color(Qd.C(0x5a3d26, 0.3)), style: StrokeStyle(lineWidth: lw + 2.5, lineCap: .round))
            ctx.stroke(line(off), with: .color(base), style: StrokeStyle(lineWidth: lw, lineCap: .round))
            if w.amp > 0.05 || hint > 0.02 { ctx.stroke(line(off), with: .color(.white.opacity(min(1, w.amp + hint))), style: StrokeStyle(lineWidth: lw * 0.4, lineCap: .round)) }
            ctx.fill(ellipsePath(x, t0, lw * 0.9, lw * 0.9), with: .color(goldD)); ctx.fill(ellipsePath(x, t0 - 1, lw * 0.5, lw * 0.5), with: .color(goldL))
            ctx.fill(ellipsePath(x, b0, lw * 0.8, lw * 0.8), with: .color(Qd.C(0x8a6238)))
        }
        // 기둥 머리 위의 새: 줄이 울리면 들썩이며 노래한다
        let c = P(0.07, neckY(0.07)), sk = max(th * 1.25, min(u * 0.075, 54)), flip = wow < 0.6 ? sin(wow / 0.6 * .pi) : 0
        ctx.thing(.bird, c.x + th * 0.2, c.y - th * 0.3 + sin(T * 1.6) * 2 - abs(sin(T * 9)) * min(1, joy) * sk * 0.35 - flip * sk * 0.9, k: sk, t: T * (0.3 + joy), flip: true, shadow: false)
        sparks.draw(ctx)
    }
}

extension Play {
    static let harp = Play(id: "harp", name: "하프", hint: "줄을 쓸어서 소리를 내요.", make: { HarpPlay() }) { g, t in
        let d = g.pen(50, 88, k: 10), gold = Qd.C(0xe6bc45), goldD = Qd.C(0xc9952e), n = Int(t * 3) % 5
        d.p([(-2.9, 0), (-2.6, -0.5), (3.3, -4.4), (3.3, -6.6), (3.9, -6.3), (3.9, -4.0), (-0.6, 0)], Qd.C(0xe9c98f))
        d.l([(-2.6, -0.5), (3.3, -4.4)], gold, 0.4)
        for i in 0..<5 {
            let x = -2.0 + Double(i) * 1.15, w = i == n ? sin(t * 40) * 0.22 : 0, y0 = -6.0 + sin(Double(i) / 4 * 2.6) * 0.9, y1 = -0.9 - Double(i) * 0.76
            d.l([(x, y0), (x + w, (y0 + y1) / 2), (x, y1)], i == 0 ? .coral : (i == 3 ? .sky : Qd.C(0xfffaf0)), 0.2)
        }
        d.l([(-3.2, -0.3), (-3.2, -6.6)], gold, 0.75); d.r(-3.9, -0.5, 3.4, 0.6, 0.25, goldD)
        d.l([(-3.2, -6.6), (-1.6, -6.3), (0.4, -5.6), (2.2, -5.9), (3.6, -6.5)], gold, 0.7); d.e(-3.2, -6.6, 0.62, 0.62, goldD)
        g.thing(.bird, 20, 16 - abs(sin(t * 5)) * 3, k: 8, t: t, flip: true, shadow: false)
    }
}
