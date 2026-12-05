import SwiftUI

/// 바이올린: 막 오른 무대에 통통한 바이올린 하나. 줄 위에서 손가락을 이리저리 문지르면 활이 따라 움직이며 소리가 이어진다.
/// 빨리 그을수록 크게, 천천히 그으면 작게. 어느 줄 위에서 긋느냐로 줄(솔·레·라·미)을 고르고, 톡 치기만 하면 줄을 튕기는 소리가 난다.
/// 여러 손가락으로 여러 줄을 함께 켤 수도 있다. 바이올린에 올라앉은 여우와 생쥐가 듣다가 소리가 커지면 눈을 감고 들썩인다.
/// 세로 화면에서는 바이올린이 서 있고, 가로 화면에서는 왼쪽으로 누워 있다(활은 언제나 줄을 가로지른다).
final class ViolinPlay: ToyModel {
    private struct Stroke { var p: CGPoint; var cx: Double; var string: Int; var moved = 0.0, speed = 0.0, noteT = 0.0 }
    private static let freqs = [196.0, 293.66, 440, 659.25]
    private static let tints: [UInt32] = [0x9a7fd0, 0x4fa3dc, 0x4fb8a0, 0xe8604a]
    private var clock = Clock(), sparks = Sparks(), notes = QiNotes()
    private var W = 0.0, H = 0.0
    private var strokes: [Int: Stroke] = [:], bowId: Int?
    private var amp = [Double](repeating: 0, count: 4), pluck = [Double](repeating: 9, count: 4)
    private var bowX = QdSpring(), bowY = QdSpring(), bowA = QdSpring()
    private var swell = 0.0, idle = 0.0, joy = [9.0, 9.0], look: CGPoint?
    deinit { QiHold.shared.rest() }

    // MARK: 자리(바이올린 좌표: 가운데가 원점, 목이 위쪽)

    private var pad: Bool { Qi.pad(W, H) }
    private var wide: Bool { Qi.wide(W, H) }
    private var bw: Double { pad ? 400 : (wide ? min(H * 0.78, 300) : min(W * 0.76, 300)) }
    private var Lh: Double { pad ? 820 : min((wide ? W * 0.74 : H * 0.8), bw * 2.05) }
    private var c: CGPoint { CGPoint(x: W * (wide ? 0.54 : 0.5), y: H * (pad ? 0.5 : 0.54)) }
    private var sp: Double { bw * 0.16 }
    private var y0: Double { -Lh * 0.14 }                                  // 몸통 위 끝
    private func toLocal(_ p: CGPoint) -> CGPoint { let d = CGPoint(x: p.x - c.x, y: p.y - c.y); return wide ? CGPoint(x: -d.y, y: d.x) : d }
    private func toScreen(_ x: Double, _ y: Double) -> CGPoint { wide ? CGPoint(x: c.x + y, y: c.y - x) : CGPoint(x: c.x + x, y: c.y + y) }
    private func prof(_ t: Double) -> Double { pow(max(0, sin(.pi * t)), 0.34) * (0.8 + 0.2 * t) * (1 - 0.38 * exp(-pow((t - 0.45) / 0.085, 2))) }
    private func bodyPath(_ k: Double = 1) -> Path {
        var p = Path(); let n = 48, len = Lh * 0.64, mid = y0 + len / 2
        for j in 0...n { let t = Double(j) / Double(n), q = CGPoint(x: prof(t) * bw * 0.5 * k, y: mid + (y0 + t * len - mid) * (k < 1 ? 0.955 : 1)); if j == 0 { p.move(to: q) } else { p.addLine(to: q) } }
        for j in (0...n).reversed() { let t = Double(j) / Double(n); p.addLine(to: CGPoint(x: -prof(t) * bw * 0.5 * k, y: mid + (y0 + t * len - mid) * (k < 1 ? 0.955 : 1))) }
        p.closeSubpath(); return p
    }
    private func stringX(_ i: Int) -> Double { (Double(i) - 1.5) * sp }
    /// 줄은 목 쪽으로 갈수록 모인다: 높이 y에서 줄 사이가 벌어진 정도(줄받침에서 1)
    private func spread(_ y: Double) -> Double { y < Lh * 0.2 ? 0.42 + 0.58 * clamp((y + Lh * 0.385) / (Lh * 0.585), 0, 1) : 1 - 0.38 * clamp((y - Lh * 0.2) / (Lh * 0.11), 0, 1) }
    private func stringAt(_ x: Double, _ y: Double) -> Int { clamp(Int((x / (sp * max(0.62, spread(y))) + 1.5).rounded()), 0, 3) }
    /// 친구가 앉는 자리(발밑, 화면 좌표)와 크기: 세로면 바이올린 어깨, 가로면 누운 목 위
    private func perch(_ j: Int) -> (p: CGPoint, r: Double) {
        let r = (pad ? 62.0 : (wide ? 31 : 46)) * (j == 0 ? 1 : 0.74)
        if wide { return (toScreen(bw * 0.115, Lh * (j == 0 ? -0.31 : -0.2)), r) }
        return (toScreen((j == 0 ? -1 : 1) * bw * 0.3, y0 + 0.15 * Lh * 0.64 + r * 0.12), r)
    }

    // MARK: 흐름

    func tick(_ date: Date, _ size: CGSize) {
        W = size.width; H = size.height
        guard W > 0 else { return }
        let dt = clock.step(date); sparks.tick(dt); notes.tick(dt)
        idle += dt; joy[0] += dt; joy[1] += dt
        for i in 0..<4 { pluck[i] += dt }
        if Qi.demo == 1 {                                                    // (확인용) 혼자 켜는 활
            let x = stringX(2) + sin(clock.T * 7) * bw * 0.3, old = strokes[-1].map { Double($0.p.x) } ?? x
            var s = strokes[-1] ?? Stroke(p: .zero, cx: stringX(2), string: 2)
            s.p = CGPoint(x: x, y: Lh * 0.1); s.moved += abs(x - old); strokes[-1] = s; bowId = -1
        }
        var want = [0.0, 0.0, 0.0, 0.0]
        if dt > 0 {
            for id in Array(strokes.keys) {
                guard var s = strokes[id] else { continue }
                let v = s.moved / max(dt, 0.008); s.moved = 0
                s.speed += (v - s.speed) * min(1, dt * (v > s.speed ? 20 : 5))
                s.cx += (Double(s.p.x) - s.cx) * min(1, dt * 3); s.string = stringAt(s.cx, Double(s.p.y))   // 문지르는 한가운데가 놓인 줄
                let a = pow(clamp(s.speed / 650, 0, 1), 0.7)
                want[s.string] = max(want[s.string], a)
                s.noteT -= dt
                if a > 0.25, s.noteT <= 0 {
                    s.noteT = 0.34; idle = 0
                    let f = toScreen((Bool.random() ? 1 : -1) * bw * 0.29, Lh * 0.17), col = Qi.C(Self.tints[s.string])
                    notes.add(f.x, f.y, vx: Double.random(in: -60...60), vy: -160, c: col, s: pad ? 9 : 7)
                    let q = toScreen(stringX(s.string) * spread(Double(s.p.y)), Double(s.p.y))
                    sparks.add(0, q.x, q.y, vx: Double.random(in: -70...70), vy: -80, life: 0.45, c: .white, size: 0.45)
                }
                strokes[id] = s
            }
        }
        var top = 0.0
        for i in 0..<4 {
            amp[i] += (want[i] - amp[i]) * min(1, dt * 14); top = max(top, amp[i])
            if amp[i] > 0.02 { QiHold.shared.set(i, Self.freqs[i], amp[i] * 0.9, .bow) } else { QiHold.shared.off(i) }
        }
        swell += (top - swell) * min(1, dt * 3)
        // 활: 손가락을 따라가고, 놓으면 줄 위에 비스듬히 눕는다
        if let id = bowId, let s = strokes[id] { bowX.step(Double(s.p.x), dt, k: 900, c: 44); bowY.step(Double(s.p.y), dt, k: 900, c: 44); bowA.step(0, dt, k: 200, c: 18) }
        else { bowX.step(bw * 0.05 + (idle > 5 ? sin(clock.T * 1.6) * bw * 0.14 : 0), dt, k: 60, c: 11); bowY.step(Lh * 0.1, dt, k: 60, c: 11); bowA.step(-0.14, dt, k: 60, c: 9) }
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        guard W > 0 else { return }
        let q = toLocal(p)
        switch phase {
        case .began:
            look = p
            for j in 0..<2 {
                let f = perch(j)
                if hypot(p.x - f.p.x, p.y - (f.p.y - f.r * 1.7)) < f.r * 1.6 {
                    joy[j] = 0; N2.voice(j == 0 ? 6 : 7, 1, 0.5); Haptic.buzz(5); sparks.hearts(f.p.x, f.p.y - f.r * 3.3, n: j == 0 ? 2 : 1); return
                }
            }
            guard abs(q.x) < bw * 0.5 + 24, q.y > -Lh * 0.4, q.y < Lh * 0.5 + 10 else {
                S.tick(Int.random(in: 0...5)); Haptic.buzz(3); sparks.add(0, p.x, p.y, vy: -90, life: 0.6, c: .white, size: 0.7); return
            }
            let i = stringAt(q.x, q.y)
            strokes[id] = Stroke(p: q, cx: Double(q.x), string: i); bowId = id; idle = 0
            S.pluck(Self.freqs[i], 0.45); pluck[i] = 0; Haptic.buzz(4)                 // 닿자마자 줄이 톡
        case .moved:
            look = p
            guard var s = strokes[id] else { return }
            s.moved += abs(q.x - s.p.x) + abs(q.y - s.p.y) * 0.4; s.p = q; strokes[id] = s
        case .ended:
            strokes[id] = nil
            if bowId == id { bowId = strokes.keys.first }
            if strokes.isEmpty { look = nil }
        }
    }

    // MARK: 그림

    private func curtain(_ ctx: GraphicsContext, _ T: Double) {
        let cw = pad ? 130.0 : (wide ? 64 : 40), n = pad ? 5 : 3, bot = H * (wide ? 0.9 : 0.93)
        for s in [0.0, 1.0] {
            for j in 0..<n {
                let fw = cw / Double(n), x = s == 0 ? Double(j) * fw - 6 : W - Double(j + 1) * fw + 6, sway = sin(T * 0.8 + Double(j) + s * 2) * 2
                var p = Path(); p.move(to: CGPoint(x: x, y: -BLEED)); p.addLine(to: CGPoint(x: x + fw + 1, y: -BLEED))
                p.addLine(to: CGPoint(x: x + fw + 1 + sway, y: bot - Double((j + Int(s)) % 2) * 8)); p.addQuadCurve(to: CGPoint(x: x + sway, y: bot - Double((j + Int(s)) % 2) * 8), control: CGPoint(x: x + fw / 2 + sway, y: bot + 12)); p.closeSubpath()
                ctx.fill(p, with: .color(Qi.C((j + Int(s)) % 2 == 0 ? 0xd9544a : 0xc4453f)))
                ctx.fill(Path(CGRect(x: x + fw * 0.15, y: -BLEED, width: fw * 0.14, height: bot + BLEED - 16)), with: .color(.white.opacity(0.1)))
            }
            ctx.fill(Path(CGRect(x: s == 0 ? -BLEED : W, y: -BLEED, width: BLEED, height: H + BLEED * 2)), with: .color(Qi.C(0xc4453f)))
        }
        // 위쪽 주름 장식
        let vh = H * 0.05, k = max(5, Int(W / (pad ? 120 : 80)))
        ctx.fill(Path(CGRect(x: -BLEED, y: -BLEED, width: W + BLEED * 2, height: BLEED + vh)), with: .color(Qi.C(0xb53c38)))
        for j in 0..<k {
            let sw = W / Double(k), x = Double(j) * sw
            ctx.fill(ellipsePath(x + sw / 2, vh, sw * 0.52, sw * 0.3), with: .color(Qi.C(j % 2 == 0 ? 0xc4453f : 0xb53c38)))
            ctx.fill(ellipsePath(x + sw / 2, vh + sw * 0.24, 5, 5), with: .color(Qi.C(Qi.gold)))
        }
    }

    private func violin(_ g: GraphicsContext, _ T: Double) {
        let bw = bw, Lh = Lh, y0 = y0, wood: UInt32 = 0xdb8540, woodD: UInt32 = 0xb1602c, dark = Qi.C(0x3a2a26)
        g.volume(CGRect(x: -bw * 0.5, y: -Lh * 0.5, width: bw, height: Lh)) { l in
            // 머리(소용돌이)와 줄감개, 목
            for sd in [-1.0, 1.0] { for q in [-0.452, -0.415] {
                l.fill(Path(roundedRect: CGRect(x: sd * bw * 0.19 - bw * 0.075, y: Lh * q - Lh * 0.011, width: bw * 0.15, height: Lh * 0.022), cornerRadius: Lh * 0.011), with: .color(dark))
                l.fill(ellipsePath(sd * bw * 0.26, Lh * q, bw * 0.035, Lh * 0.017), with: .color(dark))
            } }
            Qb.box(l, CGRect(x: -bw * 0.12, y: -Lh * 0.4, width: bw * 0.24, height: Lh * 0.3), bw * 0.04, woodD)
            Qb.box(l, CGRect(x: -bw * 0.14, y: -Lh * 0.475, width: bw * 0.28, height: Lh * 0.1), bw * 0.06, woodD)
            l.fill(ellipsePath(0, -Lh * 0.475, bw * 0.125, bw * 0.125), with: .color(Qi.C(woodD)))
            l.fill(ellipsePath(0, -Lh * 0.475, bw * 0.085, bw * 0.085), with: .color(Qi.C(wood))); l.fill(ellipsePath(bw * 0.015, -Lh * 0.475, bw * 0.04, bw * 0.04), with: .color(Qi.C(woodD)))
            // 몸통
            let body = bodyPath()
            Qb.solid(l, body, wood, grain: false, shade: 0.9)
            var k = l; k.clip(to: body)
            k.fill(ellipsePath(0, y0 + Lh * 0.34, bw * 0.34, Lh * 0.28), with: .radialGradient(Gradient(colors: [Qi.C(0xf3b56c, 0.75), Qi.C(0xf3b56c, 0)]), center: CGPoint(x: 0, y: y0 + Lh * 0.34), startRadius: 0, endRadius: bw * 0.42))
            for j in 0..<5 { let x = (Double(j) - 2) * bw * 0.17; k.stroke(Path { $0.move(to: CGPoint(x: x, y: y0)); $0.addQuadCurve(to: CGPoint(x: x + bw * 0.02, y: Lh * 0.5), control: CGPoint(x: x - bw * 0.03, y: y0 + Lh * 0.3)) }, with: .color(Qi.C(woodD, 0.13)), lineWidth: 2.5) }
            l.stroke(bodyPath(0.93), with: .color(Qi.C(woodD, 0.55)), lineWidth: max(2.5, bw * 0.012))
            for s in [-1.0, 1.0] {                                           // 에프 구멍
                var f = Path(); f.move(to: CGPoint(x: s * bw * 0.25, y: Lh * 0.1))
                f.addCurve(to: CGPoint(x: s * bw * 0.31, y: Lh * 0.25), control1: CGPoint(x: s * bw * 0.33, y: Lh * 0.14), control2: CGPoint(x: s * bw * 0.23, y: Lh * 0.21))
                l.stroke(f, with: .color(Qi.C(0x5a3018)), style: StrokeStyle(lineWidth: bw * 0.028, lineCap: .round))
                l.fill(ellipsePath(s * bw * 0.235, Lh * 0.095, bw * 0.026, bw * 0.026), with: .color(Qi.C(0x5a3018))); l.fill(ellipsePath(s * bw * 0.325, Lh * 0.255, bw * 0.026, bw * 0.026), with: .color(Qi.C(0x5a3018)))
            }
            l.fill(ellipsePath(-bw * 0.2, Lh * 0.44, bw * 0.13, Lh * 0.036, 0.3), with: .color(Qi.C(0x2f2320)))        // 턱받침
            var tail = Path(); tail.move(to: CGPoint(x: -bw * 0.19, y: Lh * 0.305)); tail.addLine(to: CGPoint(x: bw * 0.19, y: Lh * 0.305))
            tail.addQuadCurve(to: CGPoint(x: bw * 0.05, y: Lh * 0.455), control: CGPoint(x: bw * 0.14, y: Lh * 0.41)); tail.addLine(to: CGPoint(x: -bw * 0.05, y: Lh * 0.455))
            tail.addQuadCurve(to: CGPoint(x: -bw * 0.19, y: Lh * 0.305), control: CGPoint(x: -bw * 0.14, y: Lh * 0.41))
            l.fill(tail, with: .color(dark))
            l.fill(Path(roundedRect: CGRect(x: -bw * 0.02, y: Lh * 0.45, width: bw * 0.04, height: Lh * 0.045), cornerRadius: bw * 0.02), with: .color(dark))
            var board = Path(); board.move(to: CGPoint(x: -bw * 0.115, y: -Lh * 0.38)); board.addLine(to: CGPoint(x: bw * 0.115, y: -Lh * 0.38))
            board.addLine(to: CGPoint(x: bw * 0.185, y: Lh * 0.02)); board.addQuadCurve(to: CGPoint(x: -bw * 0.185, y: Lh * 0.02), control: CGPoint(x: 0, y: Lh * 0.04)); board.closeSubpath()
            l.fill(board, with: .color(dark))
            l.fill(Path(roundedRect: CGRect(x: -bw * 0.09, y: -Lh * 0.37, width: bw * 0.025, height: Lh * 0.36), cornerRadius: bw * 0.012), with: .color(.white.opacity(0.1)))
            l.fill(Path(roundedRect: CGRect(x: -bw * 0.125, y: -Lh * 0.392, width: bw * 0.25, height: Lh * 0.016), cornerRadius: Lh * 0.006), with: .color(Qi.C(0xf3dfbd)))
            Qb.box(l, CGRect(x: -bw * 0.31, y: Lh * 0.188, width: bw * 0.62, height: Lh * 0.024), Lh * 0.01, 0xf3dfbd)      // 줄받침
        }
        // 줄: 켜는 줄은 제 색으로 빛나며 떤다
        let by = clamp(bowY.x, -Lh * 0.3, Lh * 0.17)
        for i in 0..<4 {
            let x = stringX(i), a = amp[i], pl = Qi.wob(pluck[i], speed: 60, fade: 5) * 0.5
            let off = (a * sin(T * 70 + Double(i)) + pl) * min(sp * 0.3, 14), lw = (pad ? 9 : 7.5) - Double(i) * 0.9, col = Qi.C(Self.tints[i])
            func line(_ o: Double) -> Path { var p = Path(); p.move(to: CGPoint(x: x * 0.42, y: -Lh * 0.385)); p.addQuadCurve(to: CGPoint(x: x, y: Lh * 0.2), control: CGPoint(x: x * spread(by) + o * 2, y: by)); p.addLine(to: CGPoint(x: x * 0.62, y: Lh * 0.31)); return p }
            let hint = idle > 5 ? max(0, sin(T * 2.2 - Double(i) * 0.7)) * 0.6 : 0
            if a > 0.05 { g.stroke(line(-off), with: .color(col.opacity(0.4)), style: StrokeStyle(lineWidth: lw, lineCap: .round, lineJoin: .round)); g.stroke(line(off), with: .color(col.opacity(0.35 * a)), style: StrokeStyle(lineWidth: lw + 10, lineCap: .round, lineJoin: .round)) }
            g.stroke(line(off), with: .color(.black.opacity(0.25)), style: StrokeStyle(lineWidth: lw + 2.5, lineCap: .round, lineJoin: .round))
            g.stroke(line(off), with: .color(Qb.lite(Self.tints[i], 0.4 - 0.4 * min(1, a * 1.5 + hint))), style: StrokeStyle(lineWidth: lw, lineCap: .round, lineJoin: .round))
            g.stroke(line(off), with: .color(.white.opacity(0.5)), style: StrokeStyle(lineWidth: lw * 0.3, lineCap: .round, lineJoin: .round))
            g.fill(ellipsePath(x * 0.62, Lh * 0.31, lw * 0.8, lw * 0.8), with: .color(Qi.C(Qi.goldL)))
        }
    }

    private func bow(_ g0: GraphicsContext) {
        let bl = bw * 1.2, h = bw * 0.05, lift: Double = bowId == nil ? 0 : 1
        var g = g0; g.translateBy(x: bowX.x, y: bowY.x); g.rotate(by: .radians(bowA.x))
        g.fill(Path(roundedRect: CGRect(x: -bl / 2, y: 3 + lift * 5, width: bl, height: 7), cornerRadius: 3.5), with: .color(.black.opacity(0.14)))
        g.volume(CGRect(x: -bl / 2, y: -h * 2, width: bl, height: h * 3)) { l in
            l.fill(Path(roundedRect: CGRect(x: -bl * 0.47, y: -3.5, width: bl * 0.92, height: 7), cornerRadius: 2), with: .color(Qi.C(0xfbf3df)))                   // 활털
            l.fill(Path(CGRect(x: -bl * 0.47, y: 0.5, width: bl * 0.92, height: 3)), with: .color(Qi.C(0xe2d3b0)))
            var stick = Path(); stick.move(to: CGPoint(x: -bl * 0.5, y: -h * 0.5)); stick.addQuadCurve(to: CGPoint(x: bl * 0.5, y: -h), control: CGPoint(x: 0, y: -h * 0.55))
            l.stroke(stick, with: .color(Qi.C(0x7a4a2a)), style: StrokeStyle(lineWidth: max(7, h * 0.5), lineCap: .round))
            l.stroke(stick.offsetBy(dx: 0, dy: -2), with: .color(Qi.C(0xa86a40)), style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
            l.fill(Path(roundedRect: CGRect(x: bl * 0.4, y: -h * 1.15, width: bl * 0.07, height: h * 1.3 + 3), cornerRadius: 4), with: .color(Qi.C(0x2f2320)))        // 손잡이 쪽 굽
            l.fill(ellipsePath(bl * 0.435, -h * 0.45, h * 0.22, h * 0.22), with: .color(Qi.C(0xf3ead8)))
            l.fill(Pen(g: l, k: 1).path([(-bl * 0.5, -h * 0.75), (-bl * 0.47, 3.5), (-bl * 0.44, -h * 0.5)]), with: .color(Qi.C(0x7a4a2a)))
        }
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        if Qi.demo == 99 { Qi.iconSheet(ctx, W, H, clock.T); return }
        let T = clock.T, fy = wide ? 0.84 : (pad ? 0.8 : 0.87)
        // 무대: 벽, 마루, 조명, 막
        Qd.room(ctx, W, H, wall: 0xf6eadf, tint: 0xefdccb, floor: 0xd2a877, floorY: fy, pattern: 1)
        Qd.glow(ctx, c.x, c.y, max(bw, Lh) * 0.75, Qi.C(0xfff6d8), 0.55 + 0.25 * swell)
        ctx.fill(ellipsePath(c.x, H * fy + (H - H * fy) * 0.45, (wide ? Lh : bw) * 0.6, (H - H * fy) * 0.34), with: .color(Qi.C(0xfff6d8, 0.3)))
        curtain(ctx, T)
        if pad {                                                             // 넓은 무대: 방석에 앉은 손님들
            for (j, q) in [(1, 0.2), (8, 0.36), (4, 0.66), (5, 0.82)].enumerated() {
                let x = W * q.1, y = H * 0.93 + Double(j % 2) * 26, bob = abs(sin(T * 6 + Double(j))) * swell * 0.25
                ctx.fill(ellipsePath(x, y + 6, 74, 18), with: .color(Qi.C([0x4fb8a0, 0xf5c93a, 0x9a7fd0, 0x4fa3dc][j])))
                N2.buddy(ctx, q.0, x, y, r: 40, T: T, look: N2.look(CGPoint(x: x, y: y - 90), c, reach: 300), joy: swell > 0.4 ? 1 : 0, hop: bob, seed: Double(j) * 2.3, shadow: false)
            }
        }
        if !wide { Qe.shadow(ctx, c.x, c.y + Lh * 0.5, bw * 0.42, o: 0.12) }
        // 바이올린(가로 화면에서는 왼쪽으로 눕힌다)과 친구들
        var g = ctx; g.translateBy(x: c.x, y: c.y); if wide { g.rotate(by: .radians(-.pi / 2)) }
        violin(g, T)
        for j in [1, 0] {
            let f = perch(j), sway = sin(T * 5 + Double(j)) * swell * 0.08, hop = abs(sin(T * 6 + Double(j) * 1.4)) * swell * 0.16 + abs(Qi.wob(joy[j], speed: 14, fade: 4)) * 0.4
            var b = ctx; b.translateBy(x: f.p.x, y: f.p.y); b.rotate(by: .radians(sway)); b.translateBy(x: -f.p.x, y: -f.p.y)
            N2.buddy(b, j == 0 ? 6 : 7, f.p.x, f.p.y, r: f.r, T: T, look: N2.look(CGPoint(x: f.p.x, y: f.p.y - f.r * 2), look ?? toScreen(bowX.x, bowY.x), reach: 200),
                     mouth: joy[j] < 0.5 ? 0.6 : 0, joy: swell > 0.35 || joy[j] < 0.8 ? 1 : 0, hop: hop, seed: Double(j) * 3 + 1, shadow: false)
        }
        bow(g)
        notes.draw(ctx); sparks.draw(ctx)
    }
}

extension Play {
    static let violin = Play(id: "violin", name: "바이올린", hint: "줄 위를 문지르면 활이 소리를 내요.", make: { ViolinPlay() }) { g, t in
        // 비스듬히 선 바이올린과 그 위를 오가는 활
        var b = g; b.translateBy(x: 48, y: 52); b.rotate(by: .radians(0.3))
        let d = Pen(g: b, k: 1), wood = Qi.C(0xdb8540), woodD = Qi.C(0xb1602c), dark = Qi.C(0x3a2a26)
        d.r(-3, -44, 6, 30, 2, woodD); d.e(0, -44, 4.2, 4.2, woodD); d.e(0, -44, 2, 2, wood)
        for s in [-1.0, 1.0] { d.r(s * 5.5 - 2.5, -39, 5, 2.2, 1, dark) }
        d.e(0, -4, 14, 12, wood); d.e(0, 17, 17.5, 15, wood); d.r(-10.5, 0, 21, 12, 3, wood)
        d.e(0, 12, 9, 12, Qi.C(0xf3b56c, 0.6))
        d.r(-3.4, -32, 6.8, 34, 1.5, dark); d.r(-5.5, 13.5, 11, 2.4, 1, Qi.C(0xf3dfbd)); d.p([(-4.5, 20), (4.5, 20), (2, 30), (-2, 30)], dark)
        for i in 0..<3 { d.l([(Double(i - 1) * 1.8, -31), (Double(i - 1) * 2.6 + (i == 1 ? sin(t * 40) * 0.5 : 0), 5), (Double(i - 1) * 2.8, 20)], .white.opacity(0.9), 0.7) }
        var w = g; w.translateBy(x: 48 + sin(t * 3.2) * 13, y: 58); w.rotate(by: .radians(-0.16))
        let q = Pen(g: w, k: 1)
        q.l([(-34, 0), (34, -5)], Qi.C(0x7a4a2a), 2.6); q.l([(-33, 3), (33, 1)], Qi.C(0xfbf3df), 2); q.r(28, -5.5, 5, 8, 1.5, dark)
    }
}
