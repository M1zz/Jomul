import SwiftUI

/// 날씨 바퀴: 큰 바퀴의 테두리를 잡고 돌리면 딸깍딸깍 넘어가고, 바늘 아래 날씨대로 뒤 풍경이 바로 바뀐다.
/// 곰은 선글라스·우산·목도리를 하고, 바람이 불면 연이 날아간다. 바퀴가 멈추면 날씨 이름을 말해 준다. 비 온 뒤 해가 나면 무지개.
final class WeatherPlay: ToyModel {
    // 바퀴 칸 차례: 0 해, 1 비, 2 눈, 3 바람, 4 구름
    private static let skies: [(UInt32, UInt32)] = [(0x8fd0f2, 0xe6f6fb), (0x7f93a8, 0xb8c6d0), (0xc4d6e6, 0xf2f6fa), (0x9fd6d0, 0xe6f4ee), (0xb4c4d2, 0xe2e9ee)]
    private static let lands: [UInt32] = [0x8fd3a0, 0x6fae8c, 0xf4f7fa, 0xa8d49a, 0x9cc4a4]
    private static let wedge: [UInt32] = [0xf5c93a, 0x4fa3dc, 0xe6f0f6, 0x4fb8a0, 0xb8c0c6]
    private static let names: [(String, String)] = [("해", "sunny"), ("비", "rain"), ("눈", "snow"), ("바람", "windy"), ("구름", "cloudy")]
    private var clock = Clock(), sparks = Sparks()
    private var W = 0.0, H = 0.0
    private var u: Double { min(W, H) }
    private var wide: Bool { W > H * 1.3 }
    private var wheel: (x: Double, y: Double, r: Double) { wide ? (W * 0.68, H * 0.57, min(W * 0.25, H * 0.36)) : (W / 2, H * 0.95 - min(W * 0.42, H * 0.3), min(W * 0.42, H * 0.3)) }
    private var friend: (x: Double, y: Double, k: Double) { wide ? (W * 0.22, H * 0.82, u * 0.13) : (W * 0.25, wheel.y - wheel.r - u * 0.02, u * 0.13) }
    private var ang = 0.0, omega = 0.0, pending = 0.0
    private var cur = 0, settled = true, wasRain = false, rainbow = 0.0, rainbowOn = false
    private var mix = [1.0, 0, 0, 0, 0]
    private var flick = 9.0, hop = 9.0, windT = 0.0
    private var grab: (id: Int, a: Double, far: Double)?
    private let step = TAU / 5

    func tick(_ date: Date, _ size: CGSize) {
        W = size.width; H = size.height
        let dt = clock.step(date); sparks.tick(dt); flick += dt; hop += dt
        guard dt > 0 else { return }
        if grab != nil { ang += pending; omega = omega * 0.6 + pending / dt * 0.4; pending = 0 }
        else {
            ang += omega * dt; omega *= exp(-1.5 * dt)
            if abs(omega) < 0.9 {                 // 느려지면 가까운 칸 한가운데로 끌려가 멈춘다
                omega = 0
                let to = (ang / step).rounded() * step
                ang += (to - ang) * min(1, dt * 9)
                if !settled, abs(to - ang) < 0.02 { settled = true; settle() }
            }
        }
        let n = ((Int((-ang / step).rounded()) % 5) + 5) % 5
        if n != cur { cur = n; flick = 0; S.tick(n); Haptic.buzz(4); settled = false; if n != 0 { rainbowOn = false } }
        for i in 0..<5 { mix[i] += ((i == cur ? 1 : 0) - mix[i]) * min(1, dt * 5) }
        rainbow += ((rainbowOn ? 1 : 0) - rainbow) * min(1, dt * 2)
        windT = cur == 3 ? windT + dt : 0
    }

    private func settle() {
        let nm = Self.names[cur]
        Say.it(ko: nm.0, en: nm.1); S.glass(PENTA[cur + 2], 0.6); hop = 0
        if cur == 0, wasRain { rainbowOn = true; Cheer.win(&sparks, W / 2, H * 0.3) }
        wasRain = cur == 1
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        let w = wheel, a = atan2(p.y - w.y, p.x - w.x)
        switch phase {
        case .began:
            if hypot(p.x - w.x, p.y - w.y) < w.r * 1.2, grab == nil { grab = (id, a, 0); omega = 0; pending = 0; settled = false; S.tick(cur) }
            else { omega += (p.x < w.x ? -1 : 1) * Double.random(in: 5...8); settled = false; S.pop(); hop = 0 }   // 바퀴 밖을 치면 휙 돌아간다
        case .moved:
            guard var gr = grab, gr.id == id else { return }
            var d = a - gr.a
            if d > .pi { d -= TAU } else if d < -.pi { d += TAU }
            pending += d; gr.a = a; gr.far += abs(d); grab = gr
        case .ended:
            guard let gr = grab, gr.id == id else { return }
            grab = nil
            if gr.far < 0.05 { omega = (p.x < w.x ? -1 : 1) * 5 }   // 톡 치기만 해도 돈다
            omega = clamp(omega, -22, 22)
        }
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        let hz = wide ? 0.7 : 0.5, T = clock.T, f = friend
        Backdrops.outdoor(ctx, W, H, sky: Self.skies[0], ground: (Self.lands[0], Self.lands[0]), hz: hz)
        for i in 1..<5 where mix[i] > 0.01 {
            var g = ctx; g.opacity = mix[i]
            Backdrops.outdoor(g, W, H, sky: Self.skies[i], ground: (Self.lands[i], Self.lands[i]), hz: hz)
        }
        // 해
        if mix[0] > 0.01 {
            var g = ctx; g.opacity = mix[0]
            let d = g.pen(W * 0.2, H * 0.25, k: u * 0.09)
            for j in 0..<8 { let r = d.turned(0, 0, Double(j) * TAU / 8 + T * 0.4); r.r(-0.09, -1.5, 0.18, 0.4, 0.09, .mustard) }
            d.e(0, 0, 1, 1, .mustard); d.eyes(0, -0.1, 0.34, 0.1); d.smile(0, 0.2, 0.22); d.blush(0, 0.18, 0.6)
        }
        if rainbow > 0.01 { var g = ctx; g.opacity = rainbow; g.thing(.rainbow, W * 0.6, H * hz, k: u * 0.2, on: true, shadow: false) }
        // 구름(비·눈·구름 낀 날)
        let cloudy = max(mix[1], mix[2], mix[4])
        if cloudy > 0.01 {
            var g = ctx; g.opacity = cloudy
            for j in 0..<4 {
                let x = (Double(j) * 0.29 + T * 0.012).truncatingRemainder(dividingBy: 1.2) - 0.1
                g.thing(.cloud, W * x, H * (0.24 + Double(j % 2) * 0.08), k: u * (0.09 + Double(j % 3) * 0.015), t: T, shadow: false)
            }
        }
        // 비와 눈
        for j in 0..<36 {
            let s = Double(j) * 0.618, x = W * (s.truncatingRemainder(dividingBy: 1) * 1.2 - 0.1)
            if mix[1] > 0.01 {
                let y = ((T * 1.3 + s * 3.7).truncatingRemainder(dividingBy: 1)) * H * hz * 1.1 + H * 0.2
                ctx.stroke(Path { $0.move(to: CGPoint(x: x, y: y)); $0.addLine(to: CGPoint(x: x - 4, y: y + 16)) }, with: .color(Color(hex: 0xdff0fa, opacity: 0.85 * mix[1])), style: StrokeStyle(lineWidth: 3, lineCap: .round))
            }
            if mix[2] > 0.01 {
                let y = ((T * 0.22 + s * 2.3).truncatingRemainder(dividingBy: 1)) * H * hz * 1.1 + H * 0.15
                ctx.fill(ellipsePath(x + sin(T * 1.5 + s * 9) * 10, y, 4 + Double(j % 3), 4 + Double(j % 3)), with: .color(.white.opacity(0.95 * mix[2])))
            }
            if mix[3] > 0.01, j < 9 {
                let y = H * (0.16 + Double(j) * 0.06), xx = ((T * 0.5 + s).truncatingRemainder(dividingBy: 1)) * (W + 200) - 100
                var p = Path(); p.move(to: CGPoint(x: xx, y: y)); p.addQuadCurve(to: CGPoint(x: xx + 70, y: y), control: CGPoint(x: xx + 35, y: y - 12))
                ctx.stroke(p, with: .color(.white.opacity(0.8 * mix[3])), style: StrokeStyle(lineWidth: 4, lineCap: .round))
            }
        }
        // 곰과 소품
        let hy = f.y - abs(sin(.pi * min(1, hop / 0.4))) * f.k * 0.4
        ctx.thing(.bear, f.x, hy, k: f.k, t: T)
        let d = ctx.pen(f.x, hy, k: f.k)
        if mix[0] > 0.3 { for s in [-1.0, 1.0] { d.e(s * 0.2, -1.33, 0.16, 0.13, .ink) }; d.l([(-0.2, -1.36), (0.2, -1.36)], .ink, 0.05) }
        if mix[2] > 0.3 { d.r(-0.42, -1.0, 0.84, 0.2, 0.1, .coral); d.r(0.14, -0.95, 0.2, 0.55, 0.08, .coral); d.r(-0.3, -1.86, 0.6, 0.22, 0.1, .sky); d.e(0, -1.9, 0.12, 0.12, .cream) }
        if mix[1] > 0.3 { ctx.thing(.umbrella, f.x + f.k * 0.6, hy - f.k * 0.75, k: f.k, shadow: false) }
        if mix[3] > 0.3 {                          // 연이 줄을 끌고 날아간다
            let q = (windT * 0.3).truncatingRemainder(dividingBy: 1.4), kx = f.x + f.k * 1.4 + q * W * 0.7, ky = hy - f.k * 2.4 - q * u * 0.3 + sin(T * 3) * 6
            if q < 0.25 { ctx.stroke(Path { $0.move(to: CGPoint(x: f.x + f.k * 0.5, y: hy - f.k * 0.8)); $0.addLine(to: CGPoint(x: kx, y: ky + f.k * 0.9)) }, with: .color(Color(hex: 0xb99a72)), lineWidth: 2) }
            ctx.thing(.kite, kx, ky, k: f.k * 0.8, t: T * 3, shadow: false)
        }
        drawWheel(ctx)
        sparks.draw(ctx)
    }

    private func drawWheel(_ ctx: GraphicsContext) {
        let w = wheel, r = w.r
        var g = ctx; g.translateBy(x: w.x, y: w.y)
        g.volume(CGRect(x: -r * 1.2, y: -r * 1.3, width: r * 2.4, height: r * 2.6)) { l in
            l.fill(Path(roundedRect: CGRect(x: -r * 0.12, y: 0, width: r * 0.24, height: H), cornerRadius: 6), with: .color(.beech))   // 기둥
            l.fill(ellipsePath(0, 0, r * 1.06, r * 1.06), with: .color(.walnut))
            var c = l; c.rotate(by: .radians(ang))
            for i in 0..<5 {
                let a0 = Double(i) * step - .pi / 2 - step / 2
                var p = Path(); p.move(to: .zero)
                p.addArc(center: .zero, radius: r, startAngle: .radians(a0), endAngle: .radians(a0 + step), clockwise: false); p.closeSubpath()
                c.fill(p, with: .color(Color(hex: Self.wedge[i])))
                var q = c; q.rotate(by: .radians(Double(i) * step))
                self.glyph(Pen(g: q, k: r * 0.2).turned(0, -3.1, 0), i)
                q.fill(ellipsePath(r * 0.94 * sin(step / 2), -r * 0.94 * cos(step / 2), r * 0.045, r * 0.045), with: .color(.cream))   // 칸 사이 못
            }
            l.fill(ellipsePath(0, 0, r * 0.16, r * 0.16), with: .color(.walnut)); l.fill(ellipsePath(0, 0, r * 0.08, r * 0.08), with: .color(.mustard))
            // 바늘(칸이 넘어갈 때 까딱)
            var n = l; n.translateBy(x: 0, y: -r * 1.12); n.rotate(by: .radians(sin(flick * 40) * 0.5 * max(0, 1 - flick * 5)))
            n.fill(Pen(g: n, k: r * 0.16).path([(-0.6, -0.5), (0.6, -0.5), (0, 1.1)]), with: .color(.coral))
            n.fill(ellipsePath(0, -r * 0.08, r * 0.1, r * 0.1), with: .color(.coral))
        }
    }

    /// 바퀴 칸에 그리는 날씨 그림
    private func glyph(_ d: Pen, _ i: Int) {
        switch i {
        case 0: for j in 0..<8 { d.turned(0, 0, Double(j) * TAU / 8).r(-0.08, -1.0, 0.16, 0.36, 0.08, .coral) }; d.e(0, 0, 0.55, 0.55, .coral)
        case 1: for x in [-0.5, 0.0, 0.5] { d.p([(x, -0.6), (x + 0.26, 0.1), (x - 0.26, 0.1)], .cream); d.e(x, 0.1, 0.26, 0.26, .cream) }
        case 2: for j in 0..<3 { d.turned(0, 0, Double(j) * .pi / 3).r(-0.07, -0.8, 0.14, 1.6, 0.07, .sky) }; d.e(0, 0, 0.2, 0.2, .white)
        case 3: for y in [-0.45, 0.0, 0.45] { d.l([(-0.8, y), (0.3, y), (0.6, y - 0.25)], .cream, 0.16) }
        default: for (x, y, s) in [(-0.45, 0.1, 0.4), (0.0, -0.15, 0.55), (0.5, 0.1, 0.42)] { d.e(x, y, s, s * 0.8, .white) }
        }
    }
}

extension Play {
    static let weather = Play(id: "weather", name: "날씨 바퀴", hint: "바퀴를 돌려서 날씨를 바꿔요.", make: { WeatherPlay() }) { g, t in
        var c = g; c.translateBy(x: 50, y: 52); c.rotate(by: .radians(t * 0.8))
        for (i, hex) in [0xf5c93a, 0x4fa3dc, 0xe6f0f6, 0x4fb8a0, 0xb8c0c6].enumerated() {
            let a0 = Double(i) * TAU / 5
            var p = Path(); p.move(to: .zero); p.addArc(center: .zero, radius: 30, startAngle: .radians(a0), endAngle: .radians(a0 + TAU / 5), clockwise: false); p.closeSubpath()
            c.fill(p, with: .color(Color(hex: UInt32(hex))))
        }
        g.fill(ellipsePath(50, 52, 5, 5), with: .color(.walnut))
        g.pen(50, 16, k: 7).p([(-0.7, -0.6), (0.7, -0.6), (0, 1)], .coral)
    }
}
