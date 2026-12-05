import SwiftUI

/// 찰흙 찍기: 탁자 위 찰흙 덩이를 손가락으로 문지르면 눌린 쪽으로 넓게 퍼진다(뿌직 소리와 손자국).
/// 모양 틀(별·하트·동그라미·곰)을 골라 편 찰흙을 톡 누르면 모양이 쟁반으로 튀어 나오고, 색 단지를 누르면 찰흙 색이 바뀐다.
/// 쟁반에 여섯 개가 모이면 얼굴이 생겨 꼼지락거리고, 새 덩이가 놓인다.
final class DoughPlay: ToyModel {
    private struct Cut { var kind: Int; var c: Color; var x: Double, y: Double; var slot: Int; var t = 0.0 }
    private struct Hole { var kind: Int; var x: Double, y: Double; var a = 1.0 }          // 판 가운데 기준
    private struct Dent { var x: Double, y: Double; var rot: Double; var t = 0.0 }
    private struct Finger { var x: Double, y: Double; var travel = 0.0; var t0: Double; var on: Bool }

    private static let colors: [Color] = [.coral, .mustard, .sky, .sage]
    private var clock = Clock(), sparks = Sparks()
    private var W = 0.0, H = 0.0
    private var u: Double { min(W, H) }
    private var rad = [Double](repeating: 0.42, count: 40)   // 가운데에서 가장자리까지(R의 배수), 방향마다 하나
    private var color = Int.random(in: 0..<4), cutter = 0
    private var cuts: [Cut] = [], holes: [Hole] = [], dents: [Dent] = []
    private var fingers: [Int: Finger] = [:]
    private var shake = 9.0, doneT = -1.0, step = 0.0

    private var wide: Bool { W > H * 1.2 }
    private var cx: Double { W / 2 }
    private var cy: Double { H * (wide ? 0.62 : 0.5) }
    private var R: Double { wide ? min(W * 0.24, H * 0.33) : min(W * 0.44, H * 0.22) }
    private var cs: Double { R * 0.21 }                       // 모양 틀 크기
    private var br: Double { max(26, u * 0.075) }             // 틀·단지 단추 반지름
    private var ss: Double { wide ? H * 0.13 : W * 0.14 }     // 쟁반 한 칸
    private var flat: Double { clamp((rad.reduce(0, +) / Double(rad.count) - 0.42) / 0.36, 0, 1) }

    private func slot(_ i: Int) -> (x: Double, y: Double) { (cx + (Double(i) - 2.5) * ss, H * (wide ? 0.17 : 0.15)) }
    private func tool(_ i: Int, pot: Bool) -> (x: Double, y: Double) {
        if wide { return (W * ((pot ? 0.81 : 0.09) + Double(i % 2) * 0.1), H * (i < 2 ? 0.5 : 0.76)) }
        return (W * (0.5 + (Double(i) - 1.5) * 0.22), H * (pot ? 0.92 : 0.8))
    }
    /// (x, y) 쪽으로 찰흙 가장자리까지의 거리
    private func edge(_ x: Double, _ y: Double) -> Double {
        let n = rad.count, a = atan2(y - cy, x - cx)
        return rad[((Int((a / TAU * Double(n)).rounded()) % n) + n) % n] * R
    }

    func tick(_ date: Date, _ size: CGSize) {
        W = size.width; H = size.height
        let dt = clock.step(date); sparks.tick(dt)
        shake += dt
        for i in dents.indices { dents[i].t += dt }
        dents.removeAll { $0.t > 6 }
        for i in cuts.indices where cuts[i].t < 0.55 {
            cuts[i].t += dt
            if cuts[i].t >= 0.55 {   // 쟁반에 톡 내려앉는다
                S.wood(PENTA[cuts[i].slot + 2], 0.7); Haptic.buzz(5)
                if cuts[i].slot == 5 { doneT = 0; Cheer.win(&sparks, cx, slot(0).y) }
            }
        }
        if doneT >= 0 { doneT += dt; if doneT > 2.8 { fresh() } }
    }

    private func fresh() {
        let ph = Double.random(in: 0..<TAU)
        for i in rad.indices { rad[i] = 0.42 + 0.04 * sin(Double(i) / Double(rad.count) * TAU * 3 + ph) }
        cuts = []; holes = []; dents = []; doneT = -1
        color = (color + Int.random(in: 1...3)) % 4
        S.squish(0.9)
    }

    // MARK: 그리기
    private func shape(_ kind: Int, _ x: Double, _ y: Double, _ s: Double) -> Path {
        var p = Path()
        switch kind {
        case 0:
            for i in 0..<10 {
                let a = Double(i) * .pi / 5 - .pi / 2, q = i % 2 == 0 ? s * 1.05 : s * 0.55, pt = CGPoint(x: x + cos(a) * q, y: y + sin(a) * q)
                if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
            }
            p.closeSubpath()
        case 1:
            p.move(to: CGPoint(x: x, y: y + s * 0.95))
            p.addCurve(to: CGPoint(x: x, y: y - s * 0.45), control1: CGPoint(x: x - s * 1.6, y: y - s * 0.1), control2: CGPoint(x: x - s * 0.75, y: y - s * 1.35))
            p.addCurve(to: CGPoint(x: x, y: y + s * 0.95), control1: CGPoint(x: x + s * 0.75, y: y - s * 1.35), control2: CGPoint(x: x + s * 1.6, y: y - s * 0.1))
        case 2: p = ellipsePath(x, y, s * 0.9, s * 0.9)
        default:
            p = ellipsePath(x, y + s * 0.12, s * 0.82, s * 0.76)
            for sg in [-1.0, 1.0] { p.addPath(ellipsePath(x + sg * s * 0.62, y - s * 0.56, s * 0.34, s * 0.34)) }
        }
        return p
    }
    private func blob(_ dy: Double) -> Path {
        let n = rad.count
        var pts: [CGPoint] = []
        for i in 0..<n {
            let a = Double(i) / Double(n) * TAU, r = rad[i] * R * (1 + 0.012 * sin(clock.T * 2 + Double(i)))
            pts.append(CGPoint(x: cx + cos(a) * r, y: cy + dy + sin(a) * r))
        }
        func mid(_ a: CGPoint, _ b: CGPoint) -> CGPoint { CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2) }
        var p = Path()
        p.move(to: mid(pts[n - 1], pts[0]))
        for i in 0..<n { p.addQuadCurve(to: mid(pts[i], pts[(i + 1) % n]), control: pts[i]) }
        p.closeSubpath()
        return p
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        ctx.fill(Path(CGRect(x: -BLEED, y: -BLEED, width: W + BLEED * 2, height: H + BLEED * 2)), with: .color(Color(hex: 0xdcefe8)))
        // 쟁반과 빈 자리
        Backdrops.tray(ctx, CGRect(x: slot(0).x - ss * 0.62, y: slot(0).y - ss * 0.56, width: ss * 6.24, height: ss * 1.12), radius: ss * 0.3)
        for i in cuts.count..<6 { let s = slot(i); ctx.fill(ellipsePath(s.x, s.y, ss * 0.3, ss * 0.3), with: .color(Color(hex: 0xb58a58, opacity: 0.22))) }
        // 도마와 찰흙
        ctx.fill(ellipsePath(cx, cy + 6, R * 1.1, R * 1.1), with: .color(Color(hex: 0xb58a58)))
        ctx.fill(ellipsePath(cx, cy, R * 1.1, R * 1.1), with: .color(.beech))
        let col = Self.colors[color], top = blob(0), under = blob(4 + (1 - flat) * R * 0.1)
        ctx.fill(under, with: .color(col)); ctx.fill(under, with: .color(.black.opacity(0.22)))
        ctx.fill(top, with: .color(col))
        var d = ctx
        d.clip(to: top)
        d.fill(ellipsePath(cx - R * 0.12, cy - R * 0.14, R * 0.2, R * 0.12, -0.5), with: .color(.white.opacity(0.32 * (1 - flat))))
        for q in dents {   // 손자국
            let o = 1 - q.t / 6
            d.fill(ellipsePath(cx + q.x, cy + q.y, 15, 19, q.rot), with: .color(.black.opacity(0.09 * o)))
            for k in [0.45, 0.75] { d.stroke(ellipsePath(cx + q.x, cy + q.y, 15 * k, 19 * k, q.rot), with: .color(.black.opacity(0.08 * o)), lineWidth: 1.5) }
        }
        for h in holes {   // 찍어 낸 자리
            d.fill(shape(h.kind, cx + h.x, cy + h.y + 2, cs * h.a * 1.06), with: .color(.black.opacity(0.25)))
            d.fill(shape(h.kind, cx + h.x, cy + h.y + 3, cs * h.a), with: .color(.beech))
        }
        // 모양 틀과 색 단지
        for i in 0..<4 {
            let q = tool(i, pot: false), on = i == cutter
            let k = br * (on ? 1.12 : 0.92) + (on ? sin(clock.T * 3) * 1.5 : 0), wig = on && shake < 0.4 ? sin(shake * 40) * 5 : 0
            ctx.volume(CGRect(x: q.x - br * 1.3, y: q.y - br * 1.3, width: br * 2.6, height: br * 2.6)) { l in
                l.fill(ellipsePath(q.x + wig, q.y, k, k), with: .color(on ? .mustard : .cream))
                l.fill(shape(i, q.x + wig, q.y, k * 0.62), with: .color(.walnut))
                l.fill(shape(i, q.x + wig, q.y, k * 0.42), with: .color(on ? .mustard : .cream))
            }
            let p = tool(i, pot: true), sel = i == color, pk = br * (sel ? 1.08 : 0.9)
            ctx.volume(CGRect(x: p.x - br * 1.3, y: p.y - br * 1.3, width: br * 2.6, height: br * 2.6)) { l in
                l.fill(ellipsePath(p.x, p.y, pk, pk), with: .color(sel ? .white : .cream))
                l.fill(ellipsePath(p.x, p.y, pk * 0.78, pk * 0.78), with: .color(Self.colors[i]))
                l.fill(ellipsePath(p.x - pk * 0.25, p.y - pk * 0.3, pk * 0.2, pk * 0.12, -0.5), with: .color(.white.opacity(0.45)))
            }
        }
        // 찍혀 나온 모양(날아가는 중이거나 쟁반 위)
        for cu in cuts {
            let s = slot(cu.slot), e = clamp(cu.t / 0.55, 0, 1), ez = e * e * (3 - 2 * e)
            let x = cu.x + (s.x - cu.x) * ez, k = cs + (ss * 0.34 - cs) * ez
            var y = cu.y + (s.y - cu.y) * ez - sin(e * .pi) * u * 0.14, rot = (1 - ez) * 0.6
            if doneT >= 0 { y -= abs(sin(doneT * 7 + Double(cu.slot))) * ss * 0.2; rot = sin(doneT * 9 + Double(cu.slot)) * 0.2 }
            var g = ctx
            g.translateBy(x: x, y: y); g.rotate(by: .radians(rot))
            g.volume(CGRect(x: -k * 1.2, y: -k * 1.2, width: k * 2.4, height: k * 2.4)) { l in l.fill(shape(cu.kind, 0, 0, k), with: .color(cu.c)) }
            if doneT >= 0 { let f = Pen(g: g, k: k); f.eyes(0, -0.05, 0.3, 0.1); f.smile(0, 0.22, 0.17); f.blush(0, 0.2, 0.5) }
        }
        sparks.draw(ctx)
    }

    // MARK: 손
    /// 누른 쪽으로 찰흙이 퍼진다. 찰흙 밖이면 false
    private func press(_ x: Double, _ y: Double, _ amt: Double) -> Bool {
        let d = hypot(x - cx, y - cy), n = rad.count
        guard d < edge(x, y) + 34 else { return false }
        var ang = atan2(y - cy, x - cx)
        if ang < 0 { ang += TAU }
        let far = min(1, d / (R * 0.3))
        for i in 0..<n {
            var da = abs(Double(i) / Double(n) * TAU - ang)
            if da > .pi { da = TAU - da }
            rad[i] = min(1, rad[i] + amt * (exp(-da * da / 0.35) * far + 0.3))
        }
        return true
    }
    private func dent(_ x: Double, _ y: Double) {
        dents.append(Dent(x: x - cx, y: y - cy, rot: Double.random(in: -0.5...0.5)))
        if dents.count > 12 { dents.removeFirst() }
    }
    private func stamp(_ x: Double, _ y: Double) {
        guard doneT < 0, cuts.count < 6, flat > 0.4, hypot(x - cx, y - cy) + cs * 0.8 < edge(x, y) else { return }
        if holes.contains(where: { hypot(cx + $0.x - x, cy + $0.y - y) < cs * 1.7 }) { Cheer.nope(); shake = 0; return }   // 이미 찍은 자리
        holes.append(Hole(kind: cutter, x: x - cx, y: y - cy))
        cuts.append(Cut(kind: cutter, c: Self.colors[color], x: x, y: y, slot: cuts.count))
        S.thock(); S.pop(); Haptic.buzz(9)
        sparks.burst(x, y, n: 6, kind: 0, speed: 120, colors: [Self.colors[color], .white])
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        let x = Double(p.x), y = Double(p.y)
        switch phase {
        case .began:
            for i in 0..<4 {
                let a = tool(i, pot: false), b = tool(i, pot: true)
                if hypot(x - a.x, y - a.y) < br * 1.3 { cutter = i; S.tick(i); S.wood(PENTA[i + 3], 0.6); Haptic.buzz(5); return }
                if hypot(x - b.x, y - b.y) < br * 1.3 {
                    color = i; S.squish(0.7); S.glass(PENTA[i + 4], 0.4); Haptic.buzz(5)
                    sparks.burst(cx, cy, n: 8, kind: 3, speed: 130, colors: [Self.colors[i]]); return
                }
            }
            let on = doneT < 0 && press(x, y, 0.035)
            fingers[id] = Finger(x: x, y: y, t0: clock.T, on: on)
            if on { dent(x, y); S.squish(0.8); Haptic.buzz(5) } else { S.knock(.wood, 0.3); sparks.add(0, x, y, vy: -60, life: 0.5, size: 0.6) }
        case .moved:
            guard var f = fingers[id] else { return }
            let d = hypot(x - f.x, y - f.y)
            f.travel += d; f.x = x; f.y = y
            fingers[id] = f
            guard doneT < 0, press(x, y, d * 0.0011) else { return }
            step += d
            for i in holes.indices where hypot(cx + holes[i].x - x, cy + holes[i].y - y) < cs * 1.2 { holes[i].a -= d * 0.012 }   // 문지르면 구멍이 메워진다
            holes.removeAll { $0.a < 0.3 }
            if step > 38 { step = 0; dent(x, y); S.squish(0.35); Haptic.buzz(4) }
        case .ended:
            guard let f = fingers.removeValue(forKey: id) else { return }
            if f.on, f.travel < 14, clock.T - f.t0 < 0.45 { stamp(x, y) }
        }
    }
}

extension Play {
    static let dough = Play(id: "dough", name: "찰흙 찍기", hint: "찰흙을 문질러 펴고 모양 틀로 찍어요.", make: { DoughPlay() }) { g, t in
        let d = g.pen(50, 84, k: 30)
        d.e(0, -0.3, 1.15, 0.42, .coral); d.star(0, -0.32, 0.26, Color(hex: 0xb9483a))
        d.star(0, -1.25 - abs(sin(t * 2)) * 0.3, 0.42, .mustard, sin(t) * 0.2)
    }
}
