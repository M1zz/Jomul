import SwiftUI

/// 모빌: 굽은 나무 팔에 걸린 모빌. 가장 어린 아기를 위한 흑백·빨강 모양들이 천천히 도는 걸이에 실로 매달려 있다.
/// 건드리거나 쓸면 그 모양이 진자처럼 흔들리며 작은 종이 울리고, 화면을 쓸면 바람이 불어 모두 흔들린다.
/// 여럿이 함께 흔들리면 자장가가 천천히 이어진다. 목표는 없고, 모든 것이 느리고 조용하다.
final class MobilePlay: ToyModel {
    private struct Toy { var len: Double; var phi = 0.0, om = 0.0, ring = 9.0; var x = 0.0, y = 0.0, ax = 0.0, ay = 0.0, z = 0.0; var turn = 0.0, vturn = 0.0 }
    private static let bells = [5, 7, 4, 8, 6, 9]
    private static let song = [2, 2, 3, 2, 2, 3, 2, 3, 5, 4, 3, 3, 2, 0, 0, 1, 2, 0, 1, 2]

    private var clock = Clock(), sparks = Sparks()
    private var W = 0.0, H = 0.0
    private var u: Double { Qb.unit(W, H) }                 // 아이패드에서도 손에 맞는 크기
    private var big: Bool { Qb.big(W, H) }
    private var r: Double { u * 0.1 }
    private var hub: CGPoint { CGPoint(x: W / 2, y: H * (big ? 0.2 : 0.13)) }
    private var Hs: Double { min(H, 950) }
    /// 실 길이: 화면 아래쪽을 넉넉히 남기도록 화면에 맞춘다
    private var lenK: Double { clamp((H * (big ? 0.76 : 0.83) - min(u * 0.13, H * 0.11) * 2.5 - hub.y - r) / (Hs * 0.48), 0.55, 1.12) }
    private var A: Double { min(W * 0.36, H * 0.72, u * 0.74) }
    private var toys = [0.34, 0.46, 0.3, 0.42, 0.36, 0.48].map { Toy(len: $0) }
    private var last: [Int: CGPoint] = [:]
    private var rot = 0.6, lull = 0.0, note = 0, puff = 0.0
    private var demo = ProcessInfo.processInfo.environment["JOMUL_DEMO"] != nil, demoT = 0.0
    private var rolls = Rolls()   // 화면이 돌면 나무 팔과 모빌이 통째로 굴러서 제자리를 찾는다

    func tick(_ date: Date, _ size: CGSize) {
        W = size.width; H = size.height
        let dt = clock.step(date); sparks.tick(dt)
        rot += dt * 0.14
        rolls.track(size, dt, [CGPoint(x: hub.x, y: hub.y + A * 0.5)], r: A)
        if demo {                                                        // (확인용) 저절로 흔들린다
            demoT += dt
            if demoT > 0.5, demoT < 0.5 + dt * 1.5 { for i in toys.indices { toys[i].om += i % 2 == 0 ? 1.3 : -1.1; toys[i].ring = 0; toys[i].vturn += 3 } }
        }
        var swinging = 0
        for i in toys.indices {
            var t = toys[i]
            let th = rot + Double(i) / Double(toys.count) * TAU
            t.z = sin(th); t.ax = hub.x + cos(th) * A; t.ay = hub.y + Hs * 0.035 + t.z * Hs * 0.022
            // 진자: 긴 실일수록 느리게 흔들린다
            t.om += (-6.5 * (0.4 / t.len) * sin(t.phi) - 0.32 * t.om) * dt
            t.om = clamp(t.om, -1.6, 1.6); t.phi = clamp(t.phi + t.om * dt, -0.75, 0.75)
            let L = Hs * t.len * lenK
            t.x = t.ax + sin(t.phi) * L; t.y = t.ay + cos(t.phi) * L
            // 실에 매달린 판은 건드리면 살짝 돌아가다 멈춘다
            t.vturn += (-t.turn * 9 - t.vturn * 1.1) * dt; t.turn += t.vturn * dt
            t.ring += dt
            if abs(t.phi) + abs(t.om) * 0.4 > 0.18 { swinging += 1 }
            toys[i] = t
        }
        // 셋 이상이 함께 흔들리면 자장가
        if swinging >= 3 {
            lull -= dt
            if lull <= 0 {
                lull = 0.85
                S.glass(PENTA[Self.song[note % Self.song.count]], 0.22); note += 1
                sparks.add(5, hub.x + Double.random(in: -1...1) * u * 0.2, hub.y + H * 0.1, vy: -22, life: 2.0, size: 0.9)
            }
        } else { lull = min(lull, 0.4) }
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        Backdrops.plain(ctx, W, H, 0xe6e3f1)
        let mobile = rolls.on(ctx, 0)
        drawArm(mobile)
        drawMobile(mobile)
        sparks.draw(ctx)
    }

    /// 아래에서 올라와 가운데로 굽은 나무 팔
    private func drawArm(_ ctx: GraphicsContext) {
        let px = min(W * (W > H ? 0.86 : 0.9), hub.x + u * 0.95), top = hub.y - u * 0.085
        var arm = Path()
        arm.move(to: CGPoint(x: px, y: H + BLEED)); arm.addLine(to: CGPoint(x: px, y: top + u * 0.16))
        arm.addQuadCurve(to: CGPoint(x: px - u * 0.16, y: top), control: CGPoint(x: px, y: top))
        arm.addLine(to: CGPoint(x: hub.x, y: top))
        let lw = u * 0.03
        ctx.volume(CGRect(x: hub.x, y: top, width: px - hub.x, height: H - top)) { l in
            l.stroke(arm, with: .color(Qb.dark(Qb.beech, 0.2)), style: StrokeStyle(lineWidth: lw, lineCap: .round, lineJoin: .round))
            var hi = l; hi.translateBy(x: -lw * 0.16, y: -lw * 0.16)
            hi.stroke(arm, with: .color(Qb.c(Qb.beech)), style: StrokeStyle(lineWidth: lw * 0.66, lineCap: .round, lineJoin: .round))
        }
        var cord = Path(); cord.move(to: CGPoint(x: hub.x, y: top)); cord.addLine(to: hub)
        ctx.stroke(cord, with: .color(Qb.c(0x8a6a4a)), style: StrokeStyle(lineWidth: max(2, u * 0.007), lineCap: .round))
        Qb.ball(ctx, hub.x, top, lw * 0.75, Qb.coral)
    }

    private func drawMobile(_ ctx: GraphicsContext) {
        let u = u, ry = Hs * 0.022, cy = hub.y + Hs * 0.035, wood = Qb.c(0x8a6a4a)
        // 걸이: 고리의 뒤쪽 반 → 살 → 앞쪽 반
        var back = Path(); back.addArc(center: .zero, radius: 1, startAngle: .degrees(180), endAngle: .degrees(360), clockwise: false)
        var front = Path(); front.addArc(center: .zero, radius: 1, startAngle: .degrees(0), endAngle: .degrees(180), clockwise: false)
        let tf = CGAffineTransform(translationX: hub.x, y: cy).scaledBy(x: A, y: ry)
        ctx.stroke(back.applying(tf), with: .color(Qb.dark(Qb.beech, 0.25)), style: StrokeStyle(lineWidth: u * 0.016, lineCap: .round))
        for t in toys {
            var arm = Path(); arm.move(to: hub); arm.addLine(to: CGPoint(x: t.ax, y: t.ay))
            ctx.stroke(arm, with: .color(wood.opacity(0.75)), style: StrokeStyle(lineWidth: max(2, u * 0.007), lineCap: .round))
        }
        // 뒤에 있는 것부터
        var ringDrawn = false
        for i in toys.indices.sorted(by: { toys[$0].z < toys[$1].z }) {
            let t = toys[i]
            if t.z >= 0, !ringDrawn {
                ringDrawn = true
                ctx.stroke(front.applying(tf), with: .color(Qb.c(Qb.beech)), style: StrokeStyle(lineWidth: u * 0.018, lineCap: .round))
            }
            var line = Path(); line.move(to: CGPoint(x: t.ax, y: t.ay)); line.addLine(to: CGPoint(x: t.x, y: t.y))
            ctx.stroke(line, with: .color(Color.ink.opacity(0.5)), lineWidth: max(1.5, u * 0.005))
            Qb.ball(ctx, t.ax, t.ay, u * 0.012, Qb.beech, shine: false)
            let pulse = t.ring < 0.45 ? sin(t.ring / 0.45 * .pi) * exp(-t.ring * 3) * 0.3 : 0
            let k = r * (1 + t.z * 0.1)
            var g = ctx
            g.translateBy(x: t.x, y: t.y); g.rotate(by: .radians(-t.phi * 0.85))
            // 판 밑에 달린 작은 방울이 한 박자 늦게 흔들린다
            let bx = -t.om * k * 0.22, by = k * 1.32
            g.stroke(Path { $0.move(to: CGPoint(x: 0, y: k * 0.9)); $0.addLine(to: CGPoint(x: bx, y: by)) }, with: .color(Color.ink.opacity(0.5)), lineWidth: max(1.5, u * 0.004))
            Qb.ball(g, bx, by + k * 0.1, k * 0.15 * (1 + pulse), 0xe9bb45)
            g.fill(ellipsePath(bx, by + k * 0.16, k * 0.07, k * 0.025), with: .color(Qb.c(0x7a5a1e)))
            g.scaleBy(x: cos(t.turn * 0.9) * (1 + pulse), y: 1 - pulse * 0.6)
            g.volume(CGRect(x: -k, y: -k, width: k * 2, height: k * 2)) { l in drawShape(l, i, k) }
        }
        if !ringDrawn { ctx.stroke(front.applying(tf), with: .color(Qb.c(Qb.beech)), style: StrokeStyle(lineWidth: u * 0.018, lineCap: .round)) }
        Qb.ball(ctx, hub.x, hub.y, u * 0.026, Qb.coral)
    }

    /// 또렷한 대비: 과녁, 줄무늬, 바둑판, 얼굴, 별, 하트. 도톰한 펠트처럼 밑에 그늘 한 겹을 둔다.
    private func drawShape(_ l: GraphicsContext, _ i: Int, _ k: Double) {
        let black = Color(hex: 0x23232b), white = Color(hex: 0xfffdf6), red = Color.coral, under = Color(hex: 0x23232b, opacity: 0.28)
        var lo = l; lo.translateBy(x: 0, y: k * 0.07)
        let d = Pen(g: l, k: k), s = Pen(g: lo, k: k)
        switch i {
        case 0:
            s.e(0, 0, 1, 1, under)
            d.e(0, 0, 1, 1, black); d.e(0, 0, 0.74, 0.74, white); d.e(0, 0, 0.48, 0.48, black); d.e(0, 0, 0.22, 0.22, red)
        case 1:
            s.e(0, 0, 1, 1, under)
            d.e(0, 0, 1, 1, black); d.e(0, 0, 0.9, 0.9, white)
            var c = l; c.clip(to: ellipsePath(0, 0, k * 0.9, k * 0.9))
            for x in [-0.78, -0.26, 0.26] { c.fill(Path(CGRect(x: x * k, y: -k, width: k * 0.26, height: k * 2)), with: .color(black)) }
        case 2:
            s.r(-0.92, -0.92, 1.84, 1.84, 0.26, under)
            d.r(-0.92, -0.92, 1.84, 1.84, 0.26, black); d.r(-0.8, -0.8, 1.6, 1.6, 0.16, white)
            for j in 0..<9 where j % 2 == 0 {
                let x = -0.8 + Double(j % 3) * 0.533, y = -0.8 + Double(j / 3) * 0.533
                if j == 4 { d.e(x + 0.267, y + 0.267, 0.2, 0.2, red) } else { d.r(x + 0.04, y + 0.04, 0.453, 0.453, 0.1, black) }
            }
        case 3:
            s.e(0, 0, 1, 1, under)
            d.e(0, 0, 1, 1, black); d.e(0, 0, 0.9, 0.9, white)
            d.e(-0.36, -0.18, 0.14, 0.17, black); d.e(0.36, -0.18, 0.14, 0.17, black)
            d.e(-0.4, -0.24, 0.045, 0.045, white); d.e(0.32, -0.24, 0.045, 0.045, white)
            var m = Path(); m.move(to: CGPoint(x: -0.42 * k, y: 0.2 * k)); m.addQuadCurve(to: CGPoint(x: 0.42 * k, y: 0.2 * k), control: CGPoint(x: 0, y: 0.74 * k))
            l.stroke(m, with: .color(black), style: StrokeStyle(lineWidth: k * 0.11, lineCap: .round))
            d.e(-0.62, 0.2, 0.15, 0.1, red.opacity(0.75)); d.e(0.62, 0.2, 0.15, 0.1, red.opacity(0.75))
        case 4:
            s.star(0, 0.03, 1.25, under)
            d.star(0, 0.03, 1.25, black); d.star(0, 0.03, 0.92, .mustard); d.star(0, 0.03, 0.4, white.opacity(0.55))
        default:
            let h = Pen(g: l, k: k * 0.8), hs = Pen(g: lo, k: k * 0.8)
            for (q, c, m) in [(hs, under, 1.0), (h, black, 1.0), (h, red, 0.84)] {
                q.p([(-1.07 * m, -0.07), (1.07 * m, -0.07), (0, 1.25 * m)], c)
                for sg in [-1.0, 1.0] { q.e(sg * 0.53 * m, -0.3, 0.61 * m, 0.61 * m, c) }
            }
            h.e(-0.5, -0.46, 0.17, 0.11, .white.opacity(0.75), -0.5)
        }
    }

    private func ring(_ i: Int) {
        guard toys[i].ring > 0.45 else { return }
        toys[i].ring = 0
        S.bell(PENTA[Self.bells[i]], 0.26); Haptic.buzz(5)
        sparks.add(0, toys[i].x, toys[i].y + r * 1.4, vy: -30, life: 0.7, c: Color(hex: 0xf3d37a), size: 0.6)
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        guard W > 0 else { return }
        let reach = max(46, r * 1.4)
        switch phase {
        case .began:
            last[id] = p
            if let i = toys.indices.filter({ hypot(toys[$0].x - p.x, toys[$0].y - p.y) < reach }).min(by: { hypot(toys[$0].x - p.x, toys[$0].y - p.y) < hypot(toys[$1].x - p.x, toys[$1].y - p.y) }) {
                toys[i].om += toys[i].x >= p.x ? 1.1 : -1.1          // 누른 반대쪽으로 밀려난다
                toys[i].vturn += toys[i].x >= p.x ? 4 : -4
                ring(i)
            } else {
                // 빈 곳을 누르면 그 자리에서 숨결이 퍼진다
                for i in toys.indices {
                    let dx = toys[i].x - p.x, near = 1 / (1 + hypot(dx, toys[i].y - p.y) / (u * 0.4))
                    toys[i].om += (dx >= 0 ? 0.45 : -0.45) * near; toys[i].vturn += (dx >= 0 ? 2 : -2) * near
                }
                S.glass(PENTA[2], 0.16); Haptic.buzz(3)
                for j in 0..<3 { sparks.add(6, p.x + Double(j - 1) * 14, p.y, vx: Double(j - 1) * 30, vy: -18, life: 1.2, size: 0.8) }
            }
        case .moved:
            guard let q = last[id] else { return }
            let dx = clamp(p.x - q.x, -40, 40)
            for i in toys.indices {
                if hypot(toys[i].x - p.x, toys[i].y - p.y) < reach { toys[i].om += dx * 0.05; toys[i].vturn += dx * 0.12; ring(i) }
                else { toys[i].om += dx * 0.006 }                    // 쓸면 바람
            }
            puff += abs(dx)
            if puff > 70 { puff = 0; sparks.add(6, p.x, p.y, vx: dx * 4, vy: -8, life: 0.9, size: 0.8) }
            last[id] = p
        case .ended:
            last[id] = nil
        }
    }
}

extension Play {
    static let mobile = Play(id: "mobile", name: "모빌", hint: "살랑살랑 건드리면 흔들리며 종이 울려요.", make: { MobilePlay() }) { g, t in
        // 굽은 나무 팔과 걸이, 흔들리는 과녁·별·하트
        var arm = Path()
        arm.move(to: CGPoint(x: 84, y: 86)); arm.addLine(to: CGPoint(x: 84, y: 26)); arm.addQuadCurve(to: CGPoint(x: 70, y: 12), control: CGPoint(x: 84, y: 12)); arm.addLine(to: CGPoint(x: 46, y: 12))
        g.stroke(arm, with: .color(Qb.dark(Qb.beech, 0.15)), style: StrokeStyle(lineWidth: 5, lineCap: .round, lineJoin: .round))
        g.stroke(Path { $0.move(to: CGPoint(x: 46, y: 12)); $0.addLine(to: CGPoint(x: 46, y: 22)) }, with: .color(.walnut), lineWidth: 1.5)
        g.stroke(Path { $0.move(to: CGPoint(x: 14, y: 24)); $0.addQuadCurve(to: CGPoint(x: 78, y: 24), control: CGPoint(x: 46, y: 18)) }, with: .color(.beech), style: StrokeStyle(lineWidth: 4, lineCap: .round))
        Qb.ball(g, 46, 12, 4, Qb.coral, shine: false)
        for (i, x) in [20.0, 46, 71].enumerated() {
            let a = sin(t * 1.6 + Double(i) * 1.4) * 0.26, len = i == 1 ? 44.0 : 28.0, y0 = i == 1 ? 21.5 : 23.5
            let q = CGPoint(x: x + sin(a) * len, y: y0 + cos(a) * len)
            g.stroke(Path { $0.move(to: CGPoint(x: x, y: y0)); $0.addLine(to: q) }, with: .color(Color.ink.opacity(0.6)), lineWidth: 1.3)
            var h = g; h.translateBy(x: q.x, y: q.y); h.rotate(by: .radians(-a))
            let d = Pen(g: h, k: 11), black = Color(hex: 0x23232b)
            switch i {
            case 0: d.e(0, 0, 1, 1, black); d.e(0, 0, 0.72, 0.72, .white); d.e(0, 0, 0.45, 0.45, black); d.e(0, 0, 0.2, 0.2, .coral)
            case 1: d.star(0, 0, 1.3, black); d.star(0, 0, 0.92, .mustard)
            default:
                let k = Pen(g: h, k: 9)
                k.p([(-1.07, -0.07), (1.07, -0.07), (0, 1.25)], .coral); for s in [-1.0, 1.0] { k.e(s * 0.53, -0.3, 0.61, 0.61, .coral) }
                k.e(-0.5, -0.46, 0.17, 0.11, .white.opacity(0.7), -0.5)
            }
        }
    }
}
