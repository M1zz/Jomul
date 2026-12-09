import SwiftUI

/// 날씨 바퀴: 받침대에 달린 큰 나무 바퀴의 테두리를 잡고 돌리면 딸깍딸깍 넘어가고, 바늘 아래 날씨대로 바탕색과 날씨가 바로 바뀐다.
/// 해가 뜨고, 비가 내리고, 눈이 오고, 바람결에 나뭇잎이 날리고, 구름이 낀다(풍경·집·나무·친구는 없다).
/// 바퀴가 멈추면 날씨 이름을 말해 준다. 비 온 뒤 해가 나면 무지개.
final class WeatherPlay: ToyModel {
    // 바퀴 칸 차례: 0 해, 1 비, 2 눈, 3 바람, 4 구름
    private static let skies: [UInt32] = [0x8fd0f2, 0x7f93a8, 0xc4d6e6, 0x9fd6d0, 0xb4c4d2]
    private static let wedge: [UInt32] = [0xfbd65c, 0x6fb2e0, 0xdcecf5, 0x7fd0b8, 0xc3ccd6]
    private static let names: [(String, String)] = [("해", "sunny"), ("비", "rain"), ("눈", "snow"), ("바람", "windy"), ("구름", "cloudy")]
    private var clock = Clock(), sparks = Sparks()
    private var W = 0.0, H = 0.0
    private var u: Double { min(W, H, 520) }                              // 아이패드에서도 물건은 손 크기 그대로
    private var big: Bool { Qd.big(W, H) }
    private var wide: Bool { W > H * 1.3 }
    private var hz: Double { wide ? 0.7 : 0.47 }                          // 무지개가 서는 높이
    private var wheel: (x: Double, y: Double, r: Double) {
        wide ? (W * 0.7, H * 0.55, min(W * 0.25, H * 0.34, 240)) : (W / 2, H * (big ? 0.7 : 0.72), min(W * 0.4, H * 0.21, 240))
    }
    private var ang = 0.0, omega = 0.0, pending = 0.0
    private var cur = 0, settled = true, wasRain = false, rainbow = 0.0, rainbowOn = false
    private var mix = [1.0, 0, 0, 0, 0]
    private var flick = 9.0, idle = 0.0, grown = QdSpring(), demoed = false
    private var grab: (id: Int, a: Double, far: Double)?
    private let step = TAU / 5
    private var rolls = Rolls()   // 화면이 돌면 날씨 바퀴(받침째)와 해가 굴러서 제자리를 찾는다
    private var sunAt: CGPoint { wide ? CGPoint(x: W * 0.1, y: H * 0.24) : CGPoint(x: W * 0.2, y: H * 0.2) }

    func tick(_ date: Date, _ size: CGSize) {
        W = size.width; H = size.height
        if !demoed { demoed = true; if Qd.demo > 0 { cur = Qd.demo % 5; ang = -Double(cur) * step; mix = (0..<5).map { $0 == cur ? 1 : 0 }; if Qd.demo == 5 { rainbowOn = true; rainbow = 1 } } }   // (확인용)
        let dt = clock.step(date); sparks.tick(dt); flick += dt; idle += dt
        let w = wheel
        rolls.track(size, dt, [CGPoint(x: w.x, y: w.y + w.r * 0.2), sunAt], r: w.r)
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
        if n != cur { cur = n; flick = 0; S.tick(n); S.wood(PENTA[n + 2], 0.25); Haptic.buzz(4); settled = false; if n != 0 { rainbowOn = false } }
        for i in 0..<5 { mix[i] += ((i == cur ? 1 : 0) - mix[i]) * min(1, dt * 5) }
        rainbow += ((rainbowOn ? 1 : 0) - rainbow) * min(1, dt * 2)
        grown.step(settled ? 1 : 0.55, dt, k: 90, c: 9)              // 멈추면 바늘 아래 그림이 통 하고 커진다
    }

    private func settle() {
        let nm = Self.names[cur]
        Say.it(ko: nm.0, en: nm.1); S.glass(PENTA[cur + 2], 0.6); S.glass(PENTA[cur + 4], 0.35); Haptic.buzz(8)
        let w = wheel
        sparks.burst(w.x, w.y - w.r * 1.1, n: 8, speed: 150, colors: [Color(hex: Self.wedge[cur]), .white, .mustard])
        if cur == 0, wasRain { rainbowOn = true; Cheer.win(&sparks, W / 2, H * 0.3) }
        wasRain = cur == 1
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        let w = wheel, a = atan2(p.y - w.y, p.x - w.x)
        idle = 0
        switch phase {
        case .began:
            if hypot(p.x - w.x, p.y - w.y) < w.r * 1.2, grab == nil { grab = (id, a, 0); omega = 0; pending = 0; settled = false; S.tick(cur); Haptic.buzz(3) }
            else { omega += (p.x < w.x ? -1 : 1) * Double.random(in: 5...8); settled = false; S.pop(); Haptic.buzz(4); sparks.add(0, p.x, p.y, vy: -80, life: 0.5, c: .white, size: 0.7) }   // 바퀴 밖을 치면 휙 돌아간다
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
        let T = clock.T, u = u, hy = H * hz
        Backdrops.plain(ctx, W, H, Self.skies[0])                       // 바탕은 날씨마다 한 색
        for i in 1..<5 where mix[i] > 0.01 {
            var g = ctx; g.opacity = mix[i]
            Backdrops.plain(g, W, H, Self.skies[i])
        }
        // 해
        let sunAt = sunAt
        if mix[0] > 0.01 {
            var g = rolls.on(ctx, 1); g.opacity = mix[0]
            let d = g.pen(sunAt.x, sunAt.y + (1 - mix[0]) * u * 0.1, k: u * 0.09 * (1 + sin(T * 2) * 0.02))
            for j in 0..<10 { let r = d.turned(0, 0, Double(j) * TAU / 10 + T * 0.4); r.r(-0.1, -1.55 - (j % 2 == 0 ? 0.1 : 0), 0.2, 0.42, 0.1, Qd.C(0xf7b93a)) }
            d.e(0, 0, 1, 1, .mustard); d.e(-0.3, -0.4, 0.4, 0.26, .white.opacity(0.25), -0.5)
            if T.truncatingRemainder(dividingBy: 3.9) < 0.12 { for s in [-1.0, 1.0] { d.l([(s * 0.34 - 0.12, -0.1), (s * 0.34 + 0.12, -0.1)], .ink, 0.06) } } else { d.eyes(0, -0.1, 0.34, 0.11) }
            d.smile(0, 0.2, 0.22); d.blush(0, 0.18, 0.6)
        }
        if rainbow > 0.01 { var g = ctx; g.opacity = rainbow; g.thing(.rainbow, wide ? W * 0.3 : W * 0.6, hy + u * 0.02, k: u * 0.24, on: true, shadow: false) }
        // 구름(비·눈·구름 낀 날)
        let cloudy = max(mix[1], mix[2], mix[4])
        if cloudy > 0.01 {
            var g = ctx; g.opacity = cloudy
            for j in 0..<(big ? 7 : 4) {
                let x = (Double(j) * 0.29 + T * 0.012).truncatingRemainder(dividingBy: 1.2) - 0.1
                g.thing(.cloud, W * x, H * (0.2 + Double(j % 3) * 0.06), k: u * (0.1 + Double(j % 3) * 0.02), t: T, shadow: false)
            }
        }
        // 비와 눈, 바람결과 나뭇잎
        let drops = big ? 70 : 36
        for j in 0..<drops {
            let s = Double(j) * 0.618, x = W * (s.truncatingRemainder(dividingBy: 1) * 1.2 - 0.1)
            if mix[1] > 0.01 {
                let y = ((T * 1.3 + s * 3.7).truncatingRemainder(dividingBy: 1)) * H * 1.05
                ctx.stroke(Path { $0.move(to: CGPoint(x: x, y: y)); $0.addLine(to: CGPoint(x: x - 5, y: y + 18)) }, with: .color(Qd.C(0xe6f3fb, 0.8 * mix[1])), style: StrokeStyle(lineWidth: 3.5, lineCap: .round))
            }
            if mix[2] > 0.01 {
                let y = ((T * 0.2 + s * 2.3).truncatingRemainder(dividingBy: 1)) * H * 1.05
                ctx.fill(ellipsePath(x + sin(T * 1.5 + s * 9) * 12, y, 4 + Double(j % 3) * 1.5, 4 + Double(j % 3) * 1.5), with: .color(.white.opacity(0.95 * mix[2])))
            }
            if mix[3] > 0.01, j < 12 {
                let y = H * (0.14 + Double(j) * 0.065), q = (T * 0.45 + s).truncatingRemainder(dividingBy: 1), xx = q * (W + 240) - 120
                if j % 2 == 0 {
                    var p = Path(); p.move(to: CGPoint(x: xx, y: y)); p.addQuadCurve(to: CGPoint(x: xx + 90, y: y), control: CGPoint(x: xx + 45, y: y - 16))
                    ctx.stroke(p, with: .color(.white.opacity(0.75 * mix[3] * sin(q * .pi))), style: StrokeStyle(lineWidth: 5, lineCap: .round))
                } else {
                    ctx.fill(ellipsePath(xx, y + sin(T * 4 + s * 7) * 18, 9, 4.5, T * 5 + s), with: .color([Qd.C(0xf28a3a), Qd.C(0xe8604a), Qd.C(0x4fb8a0)][j % 3].opacity(mix[3])))
                }
            }
        }
        drawWheel(rolls.on(ctx, 0))
        sparks.draw(ctx)
    }

    private func drawWheel(_ ctx: GraphicsContext) {
        let w = wheel, r = w.r, T = clock.T
        let footY = wide ? max(w.y + r * 1.16, H * 0.93) : w.y + r * 1.2
        // 받침대: 기둥과 넓은 발
        ctx.fill(ellipsePath(w.x, footY + r * 0.07, r * 0.75, r * 0.09), with: .color(.black.opacity(0.14)))
        ctx.volume(CGRect(x: w.x - r, y: w.y, width: r * 2, height: footY - w.y + r * 0.1)) { l in
            l.fill(Path(roundedRect: CGRect(x: w.x - r * 0.11, y: w.y, width: r * 0.22, height: footY - w.y), cornerRadius: 6), with: .color(Qd.C(0xc99a62)))
            l.fill(Path(roundedRect: CGRect(x: w.x - r * 0.11, y: w.y, width: r * 0.07, height: footY - w.y), cornerRadius: 4), with: .color(Qd.C(0xddb987)))
            l.fill(Path(roundedRect: CGRect(x: w.x - r * 0.6, y: footY - r * 0.07, width: r * 1.2, height: r * 0.16), cornerRadius: r * 0.07), with: .color(Qd.C(0xb58a58)))
            l.fill(Path(roundedRect: CGRect(x: w.x - r * 0.6, y: footY - r * 0.07, width: r * 1.2, height: r * 0.06), cornerRadius: r * 0.03), with: .color(Qd.C(0xc99a62)))
        }
        let wig = idle > 6 && grab == nil ? sin(T * 5) * 0.03 * max(0, sin(T * 0.9)) : 0        // 가만있으면 살짝 까딱(돌려 보라는 눈짓)
        var g = ctx; g.translateBy(x: w.x, y: w.y)
        g.fill(ellipsePath(0, r * 0.06, r * 1.09, r * 1.09), with: .color(.black.opacity(0.14)))
        g.volume(CGRect(x: -r * 1.2, y: -r * 1.3, width: r * 2.4, height: r * 2.6)) { l in
            l.fill(ellipsePath(0, 0, r * 1.08, r * 1.08), with: .color(Qd.C(0xb58a58)))
            l.fill(ellipsePath(0, 0, r * 1.04, r * 1.04), with: .color(Qd.C(0xddb987)))
            var c = l; c.rotate(by: .radians(ang + wig))
            for i in 0..<5 {
                let a0 = Double(i) * step - .pi / 2 - step / 2
                var p = Path(); p.move(to: .zero)
                p.addArc(center: .zero, radius: r * 0.95, startAngle: .radians(a0), endAngle: .radians(a0 + step), clockwise: false); p.closeSubpath()
                c.fill(p, with: .color(Color(hex: Self.wedge[i])))
                var band = Path(); band.addArc(center: .zero, radius: r * 0.9, startAngle: .radians(a0), endAngle: .radians(a0 + step), clockwise: false)
                c.stroke(band, with: .color(.white.opacity(0.22)), lineWidth: r * 0.05)
            }
            for i in 0..<5 {
                var q = c; q.rotate(by: .radians(Double(i) * step))
                let sel = i == cur ? 1 + 0.08 * clamp(grown.x, 0, 1.3) : 1
                self.glyph(Pen(g: q, k: r * 0.2 * sel).turned(0, -3.05 / sel, 0), i, T)
                var sep = Path(); sep.move(to: .zero); sep.addLine(to: CGPoint(x: r * 0.95 * sin(step / 2), y: -r * 0.95 * cos(step / 2)))
                q.stroke(sep, with: .color(Qd.C(0xfbf6ea)), style: StrokeStyle(lineWidth: max(3, r * 0.022), lineCap: .round))
                q.fill(ellipsePath(r * 0.995 * sin(step / 2), -r * 0.995 * cos(step / 2), r * 0.05, r * 0.05), with: .color(Qd.C(0x8a6238)))      // 칸 사이 못
                q.fill(ellipsePath(r * 0.995 * sin(step / 2) - 1.5, -r * 0.995 * cos(step / 2) - 1.5, r * 0.02, r * 0.02), with: .color(.white.opacity(0.5)))
            }
            l.fill(ellipsePath(0, r * 0.015, r * 0.19, r * 0.19), with: .color(Qd.C(0xb58a58))); l.fill(ellipsePath(0, 0, r * 0.18, r * 0.18), with: .color(.maple))
            Pen(g: c, k: r * 0.11).star(0, 0, 1, .coral)
            // 바늘(칸이 넘어갈 때 까딱)
            var n = l; n.translateBy(x: 0, y: -r * 1.13); n.rotate(by: .radians(sin(flick * 40) * 0.5 * max(0, 1 - flick * 5)))
            let nd = Pen(g: n, k: r * 0.17)
            nd.p([(-0.62, -0.4), (0.62, -0.4), (0, 1.25)], Qd.C(0xc9483a)); nd.e(0, -0.45, 0.66, 0.66, Qd.C(0xc9483a))
            nd.p([(-0.5, -0.45), (0.5, -0.45), (0, 1.05)], .coral); nd.e(0, -0.5, 0.56, 0.56, .coral); nd.e(0, -0.5, 0.22, 0.22, .white)
        }
    }

    /// 바퀴 칸에 그리는 날씨 그림(얼굴 있는 해, 비구름, 눈송이, 바람과 나뭇잎, 구름)
    private func glyph(_ d: Pen, _ i: Int, _ T: Double) {
        let white = Qd.C(0xffffff)
        switch i {
        case 0:
            for j in 0..<8 { d.turned(0, 0, Double(j) * TAU / 8).r(-0.1, -1.08, 0.2, 0.38, 0.1, Qd.C(0xf28a3a)) }
            d.e(0, 0, 0.62, 0.62, Qd.C(0xf28a3a)); d.e(0, 0, 0.54, 0.54, Qd.C(0xf7a94a)); d.eyes(0, -0.08, 0.2, 0.075); d.smile(0, 0.12, 0.14)
        case 1:
            for (x, y, s) in [(-0.45, -0.25, 0.36), (0.0, -0.45, 0.48), (0.45, -0.25, 0.38), (0.0, -0.15, 0.5)] { d.e(x, y, s * 1.1, s * 0.82, white) }
            for (j, x) in [-0.45, 0.0, 0.45].enumerated() { let y = 0.55 + (j == 1 ? 0.18 : 0); d.p([(x, y - 0.3), (x + 0.15, y), (x - 0.15, y)], Qd.C(0x2f6fa8)); d.e(x, y, 0.15, 0.15, Qd.C(0x2f6fa8)) }
        case 2:
            for j in 0..<3 {
                let b = d.turned(0, 0, Double(j) * .pi / 3)
                b.r(-0.075, -0.95, 0.15, 1.9, 0.075, Qd.C(0x4fa3dc))
                for s in [-1.0, 1.0] { b.l([(0, s * 0.58), (-0.22, s * 0.8)], Qd.C(0x4fa3dc), 0.12); b.l([(0, s * 0.58), (0.22, s * 0.8)], Qd.C(0x4fa3dc), 0.12) }
            }
            d.e(0, 0, 0.2, 0.2, white)
        case 3:
            for (y, len) in [(-0.5, 0.5), (0.0, 0.8), (0.5, 0.35)] {
                var p = Path(); p.move(to: CGPoint(x: -0.9 * d.k, y: y * d.k)); p.addLine(to: CGPoint(x: len * d.k * 0.6, y: y * d.k))
                p.addArc(center: CGPoint(x: len * d.k * 0.6, y: (y - 0.22) * d.k), radius: 0.22 * d.k, startAngle: .degrees(90), endAngle: .degrees(-150), clockwise: true)
                d.g.stroke(p, with: .color(white), style: StrokeStyle(lineWidth: 0.17 * d.k, lineCap: .round, lineJoin: .round))
            }
            d.e(0.72, 0.42, 0.26, 0.14, Qd.C(0xe8604a), -0.5)
        default:
            for (x, y, s) in [(-0.5, 0.1, 0.42), (0.0, -0.18, 0.58), (0.52, 0.1, 0.44), (0.0, 0.2, 0.55)] { d.e(x, y, s * 1.1, s * 0.82, white) }
            d.eyes(0, 0.0, 0.22, 0.07); d.smile(0, 0.16, 0.1); d.blush(0, 0.14, 0.42)
        }
    }
}

extension Play {
    static let weather = Play(id: "weather", name: "날씨 바퀴", hint: "바퀴를 돌려서 날씨를 바꿔요.", make: { WeatherPlay() }) { g, t in
        let hexes: [UInt32] = [0xfbd65c, 0x6fb2e0, 0xdcecf5, 0x7fd0b8, 0xc3ccd6]
        g.fill(Path(roundedRect: CGRect(x: 46, y: 50, width: 8, height: 38), cornerRadius: 3), with: .color(Qd.C(0xc99a62)))
        g.fill(Path(roundedRect: CGRect(x: 30, y: 82, width: 40, height: 7), cornerRadius: 3.5), with: .color(Qd.C(0xb58a58)))
        g.fill(ellipsePath(50, 48, 33, 33), with: .color(Qd.C(0xddb987)))
        var c = g; c.translateBy(x: 50, y: 48); c.rotate(by: .radians(Qd.ease((t * 0.35).truncatingRemainder(dividingBy: 1) * 2) * TAU / 5 + floor(t * 0.35) * TAU / 5))
        for (i, hex) in hexes.enumerated() {
            let a0 = Double(i) * TAU / 5 - .pi / 2 - TAU / 10
            var p = Path(); p.move(to: .zero); p.addArc(center: .zero, radius: 29, startAngle: .radians(a0), endAngle: .radians(a0 + TAU / 5), clockwise: false); p.closeSubpath()
            c.fill(p, with: .color(Color(hex: hex)))
            var q = c; q.rotate(by: .radians(Double(i) * TAU / 5))
            let d = Pen(g: q, k: 6).turned(0, -3.1, 0)
            switch i {
            case 0: d.e(0, 0, 0.9, 0.9, Qd.C(0xf28a3a))
            case 1: d.p([(0, -0.9), (0.6, 0.2), (-0.6, 0.2)], Qd.C(0x2f6fa8)); d.e(0, 0.2, 0.6, 0.6, Qd.C(0x2f6fa8))
            case 2: for j in 0..<3 { d.turned(0, 0, Double(j) * .pi / 3).r(-0.14, -0.95, 0.28, 1.9, 0.14, Qd.C(0x4fa3dc)) }
            case 3: d.l([(-0.8, -0.3), (0.5, -0.3)], .white, 0.3); d.l([(-0.5, 0.4), (0.8, 0.4)], .white, 0.3)
            default: d.e(-0.4, 0.15, 0.5, 0.4, .white); d.e(0.3, 0, 0.65, 0.55, .white)
            }
        }
        g.fill(ellipsePath(50, 48, 5, 5), with: .color(.maple))
        g.pen(50, 11, k: 7).p([(-0.7, -0.6), (0.7, -0.6), (0, 1.1)], .coral)
    }
}
