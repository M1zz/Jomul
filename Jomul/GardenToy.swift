import SwiftUI

/// 텃밭 — 씨앗을 흙에 심고 물을 주면 싹이 트고 자라서 꽃이 핀다.
/// 물을 안 주면 자라지 않는다. 다 핀 꽃을 누르면 꽃잎이 흩날리고 다시 심을 수 있다.
/// 어떤 꽃이 필지는 심을 때마다 다르다(데이지·튤립·해바라기·수국·별꽃). 꽃이 피면 나비가 찾아온다.
final class GardenModel: ObservableObject, ToyModel {
    private struct Plot { var planted = false, bloomed = false; var g = 0.0, wet = 0.0, sway = 0.0, swayV = 0.0; var kind = 0, tint = 0 }
    private struct Fly { var x = -40.0, y = 80.0, tx = 100.0, ty = 100.0, wait = 0.0, ph = 0.0; var tint: Int; var plot: Int? }
    private var flies = [Fly(tint: 1, plot: nil), Fly(tint: 4, plot: nil)]
    private struct Drop { var x: Double, y: Double, vx: Double, vy: Double }
    private struct Petal { var x: Double, y: Double, vx: Double, vy: Double, rot: Double, t = 0.0; var c: Int }
    private enum Tool { case seed, can }

    private var plots = [Plot](repeating: Plot(), count: 5)
    private var n = 4
    private var carry: [Int: (tool: Tool, p: CGPoint)] = [:]
    /// 골라 둔 도구: 그릇이나 물뿌리개를 톡 누르면 고르고, 다시 누르면 내려놓는다. 끌어서 쓰는 것도 그대로 된다.
    private var picked: Tool?
    private var starts: [Int: CGPoint] = [:]
    private var drops: [Drop] = [], petals: [Petal] = []
    private var can = CGPoint.zero, tilt = 0.0, spray = 0.0, hiss = 0.0
    private var W = 0.0, H = 0.0, T = 0.0
    private var lastDate: Date?
    private let colors: [Color] = [Color(hex: 0xd0694f), Color(hex: 0xdba63f), Color(hex: 0xa08bb8), Color(hex: 0xe59a86), Color(hex: 0x5fa8dc)]

    private var ground: Double { H * 0.7 }
    private var trayR: Double { clamp(min(W, H) * 0.1, 34, 56) }
    private var seedTray: CGPoint { CGPoint(x: trayR + 18, y: H - trayR - 40) }
    private var canHome: CGPoint { CGPoint(x: W - 64, y: H - 74) }
    private func plotX(_ i: Int) -> Double { W * (Double(i) + 0.5) / Double(n) }
    private var tall: Double { min(H * 0.42, 300) }
    private func height(_ g: Double) -> Double { tall * (1 - pow(1 - g, 1.6)) }

    func tick(_ date: Date, _ size: CGSize) {
        let w = Double(size.width), h = Double(size.height)
        if w != W || h != H {
            let first = W == 0
            W = w; H = h; n = W > H ? 5 : 4
            if first { can = canHome }
            if first, ProcessInfo.processInfo.environment["JOMUL_GARDEN"] != nil {   // (확인용) 꽃을 종류별로 피워 둔다
                for i in plots.indices { plots[i] = Plot(planted: true, bloomed: true, g: 1, kind: (i + 1) % 5, tint: i) }
            }
        }
        let dt = min(lastDate.map { date.timeIntervalSince($0) } ?? 1 / 60, 1 / 30)
        lastDate = date
        guard dt > 0, W > 0 else { return }
        T += dt

        // 물뿌리개: 들고 있으면 손가락 위쪽에, 놓으면 제자리로
        let held = carry.values.first { $0.tool == .can }
        let target = held.map { CGPoint(x: $0.p.x + 16, y: $0.p.y - 56) } ?? (picked == .can ? CGPoint(x: can.x, y: min(can.y, ground - 70)) : canHome)
        let k = min(1, dt * 14)
        can.x += (target.x - can.x) * k; can.y += (target.y - can.y) * k
        let pouring = held != nil && Double(can.y) < ground - 30
        tilt += ((pouring ? -0.55 : 0) - tilt) * min(1, dt * 10)
        if pouring {
            spray += dt * 45
            while spray > 1 {
                spray -= 1
                drops.append(Drop(x: Double(can.x) - 44, y: Double(can.y) + 16, vx: Double.random(in: -70 ... -10), vy: Double.random(in: 0...80)))
            }
            hiss += dt
            if hiss > 0.1 { hiss = 0; S.drop(Double.random(in: 1400...2100), 0.05) }
        }
        for i in drops.indices { drops[i].vy += 1800 * dt; drops[i].x += drops[i].vx * dt; drops[i].y += drops[i].vy * dt }
        for d in drops where d.y >= ground + 6 {
            if let i = (0..<n).first(where: { abs(plotX($0) - d.x) < W / Double(n) * 0.42 }) { plots[i].wet = min(1, plots[i].wet + 0.03) }
        }
        drops.removeAll { $0.y >= ground + 6 }

        for i in 0..<n {
            var p = plots[i]
            p.swayV += (-40 * p.sway - 3 * p.swayV) * dt; p.sway += p.swayV * dt
            if p.planted, p.wet > 0, p.g < 1 {
                // 흙이 젖어 있는 동안만 자란다
                let before = p.g
                p.g = min(1, p.g + dt * 0.13 * (0.6 + p.wet))
                p.wet = max(0, p.wet - dt * 0.07)
                if before < 0.08, p.g >= 0.08 { S.glass(PENTA[2] * 2, 0.35) }
                if before < 0.55, p.g >= 0.55 { S.glass(PENTA[4] * 2, 0.35) }
                if p.g >= 1 { p.bloomed = true; S.bell(PENTA[i % 5] * 2, 0.45); Haptic.buzz(6); p.swayV += 1.2 }
            } else { p.wet = max(0, p.wet - dt * 0.025) }
            plots[i] = p
        }
        stepFlies(dt)
        for i in petals.indices {
            petals[i].t += dt; petals[i].vy += 500 * dt; petals[i].vx *= pow(0.3, dt)
            petals[i].x += petals[i].vx * dt; petals[i].y += petals[i].vy * dt; petals[i].rot += dt * 5
        }
        petals.removeAll { $0.t > 1.6 }
    }

    /// 나비: 핀 꽃이 있으면 그 위에 앉았다가 다른 꽃으로, 없으면 하늘을 떠돈다
    private func stepFlies(_ dt: Double) {
        let open = (0..<n).filter { plots[$0].bloomed }
        for i in flies.indices {
            var f = flies[i]
            f.ph += dt
            let dx = f.tx - f.x, dy = f.ty - f.y, d = hypot(dx, dy)
            if d > 6 {
                let v = 90.0
                f.x += dx / d * v * dt + sin(f.ph * 5) * 26 * dt
                f.y += dy / d * v * dt + cos(f.ph * 7) * 34 * dt
            } else {
                f.wait -= dt
                if let p = f.plot, !plots[p].bloomed { f.wait = 0 }   // 앉아 있던 꽃이 없어지면 날아오른다
            }
            if d <= 6, f.wait <= 0 {
                let others = open.filter { p in !flies.indices.contains { $0 != i && flies[$0].plot == p } && p != f.plot }
                if let p = others.randomElement() {
                    f.plot = p; f.tx = plotX(p) + Double.random(in: -6...6); f.ty = ground - height(1) - min(W, H) * 0.06; f.wait = Double.random(in: 2.5...5)
                } else {
                    f.plot = nil; f.tx = Double.random(in: 0.1...0.9) * W; f.ty = Double.random(in: 0.12...0.4) * H; f.wait = Double.random(in: 0.2...1)
                }
            }
            flies[i] = f
        }
    }

    /// 꽃 머리(중심이 원점). open은 0…1로 벌어진 정도
    private func bloom(_ g: GraphicsContext, _ kind: Int, _ c: Color, _ pr: Double, _ open: Double, _ spin: Double) {
        let seed = Color(hex: 0x6e4a2e)
        switch kind {
        case 1:   // 튤립: 꽃잎 셋이 컵처럼 모여 있다가 벌어진다
            for a in [-1.0, 1.0] { g.fill(ellipsePath(a * pr * 0.42 * (0.4 + open * 0.6), -pr * 0.35, pr * 0.42, pr * 0.95, a * 0.32 * open), with: .color(c.opacity(0.85))) }
            g.fill(ellipsePath(0, -pr * 0.3, pr * 0.46, pr * 0.95), with: .color(c))
            g.fill(ellipsePath(-pr * 0.12, -pr * 0.6, pr * 0.1, pr * 0.3, 0.1), with: .color(.white.opacity(0.3)))
        case 2:   // 해바라기
            for k in 0..<14 {
                let a = Double(k) / 14 * TAU + spin
                g.fill(ellipsePath(cos(a) * pr * 1.05, sin(a) * pr * 1.05, pr * 0.62, pr * 0.22, a), with: .color(Color(hex: k % 2 == 0 ? 0xdba63f : 0xe8b94f)))
            }
            g.fill(ellipsePath(0, 0, pr * 0.72, pr * 0.72), with: .color(seed))
            for k in 0..<7 { let a = Double(k) / 7 * TAU; g.fill(ellipsePath(cos(a) * pr * 0.38, sin(a) * pr * 0.38, pr * 0.07, pr * 0.07), with: .color(Color(hex: 0x4a3120))) }
        case 3:   // 수국: 작은 꽃이 공처럼 모였다
            for (k, q) in [(0.0, 0.0), (0.62, 0.0), (-0.62, 0.0), (0.3, 0.52), (-0.3, 0.52), (0.3, -0.52), (-0.3, -0.52), (0.0, 0.95), (0.0, -0.95), (0.85, 0.5), (-0.85, 0.5), (0.85, -0.5), (-0.85, -0.5)].enumerated() {
                let r = pr * 0.34 * (0.5 + open * 0.5)
                g.fill(ellipsePath(q.0 * pr * open, q.1 * pr * open, r, r), with: .color(k % 3 == 0 ? c : c.opacity(0.78)))
                g.fill(ellipsePath(q.0 * pr * open, q.1 * pr * open, r * 0.25, r * 0.25), with: .color(.white.opacity(0.7)))
            }
        case 4:   // 별꽃: 뾰족한 꽃잎 다섯
            for k in 0..<5 {
                let a = Double(k) / 5 * TAU - .pi / 2 + spin * 0.5
                var p = Path()
                p.move(to: CGPoint(x: cos(a - 0.55) * pr * 0.42, y: sin(a - 0.55) * pr * 0.42))
                p.addQuadCurve(to: CGPoint(x: cos(a) * pr * 1.55, y: sin(a) * pr * 1.55), control: CGPoint(x: cos(a - 0.3) * pr * 1.1, y: sin(a - 0.3) * pr * 1.1))
                p.addQuadCurve(to: CGPoint(x: cos(a + 0.55) * pr * 0.42, y: sin(a + 0.55) * pr * 0.42), control: CGPoint(x: cos(a + 0.3) * pr * 1.1, y: sin(a + 0.3) * pr * 1.1))
                p.closeSubpath()
                g.fill(p, with: .color(c))
            }
            g.fill(ellipsePath(0, 0, pr * 0.42, pr * 0.42), with: .color(.mustard))
        default:  // 데이지
            for k in 0..<7 {
                let a = Double(k) / 7 * TAU + spin
                g.fill(ellipsePath(cos(a) * pr * 0.9, sin(a) * pr * 0.9, pr * 0.75, pr * 0.42, a), with: .color(c))
            }
            g.fill(ellipsePath(0, 0, pr * 0.45, pr * 0.45), with: .color(seed))
        }
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        let u = min(W, H)
        // 해
        ctx.fill(ellipsePath(W * 0.84, H * 0.14, u * 0.12, u * 0.12), with: .color(Color(hex: 0xdba63f, opacity: 0.22)))
        ctx.fill(ellipsePath(W * 0.84, H * 0.14, u * 0.07, u * 0.07), with: .color(.mustard))
        // 뒤 언덕과 흙
        var hill = Path()
        hill.move(to: CGPoint(x: -BLEED, y: ground - H * 0.08))
        hill.addQuadCurve(to: CGPoint(x: W + BLEED, y: ground - H * 0.05), control: CGPoint(x: W * 0.5, y: ground - H * 0.24))
        hill.addLine(to: CGPoint(x: W + BLEED, y: H)); hill.addLine(to: CGPoint(x: -BLEED, y: H)); hill.closeSubpath()
        ctx.fill(hill, with: .color(Color(hex: 0xa8dfb4)))
        ctx.fill(Path(CGRect(x: -BLEED, y: ground, width: W + BLEED * 2, height: H - ground + BLEED)), with: .color(Color(hex: 0x8a6238)))
        ctx.fill(Path(CGRect(x: -BLEED, y: ground, width: W + BLEED * 2, height: 6)), with: .color(Color(hex: 0xa57c50)))
        let pw = W / Double(n)
        for i in 0..<n {
            let p = plots[i], x = plotX(i)
            // 젖을수록 흙이 짙어진다
            ctx.fill(ellipsePath(x, ground + 6, pw * 0.4, 16), with: .color(Color(hex: 0xa57c50)))
            ctx.fill(ellipsePath(x, ground + 6, pw * 0.4, 16), with: .color(Color(hex: 0x4a3120, opacity: 0.7 * p.wet)))
            guard p.planted else { continue }
            if p.g < 0.08 { ctx.fill(ellipsePath(x, ground + 2, 6, 4.5, 0.4), with: .color(Color(hex: 0xe6cba3))); continue }
            let h = height(p.g), lean = sin(T * 1.3 + Double(i)) * 0.03 + p.sway
            var g = ctx
            g.translateBy(x: x, y: ground + 2); g.rotate(by: .radians(lean))
            var stem = Path()
            stem.move(to: .zero); stem.addQuadCurve(to: CGPoint(x: 0, y: -h), control: CGPoint(x: h * 0.08, y: -h * 0.5))
            g.stroke(stem, with: .color(Color(hex: 0x4fa873)), style: StrokeStyle(lineWidth: 3 + p.g * 3, lineCap: .round))
            let leaf = clamp((p.g - 0.2) / 0.35, 0, 1) * u * 0.06
            if leaf > 1 {
                g.fill(ellipsePath(-leaf * 0.9, -h * 0.35, leaf, leaf * 0.42, 0.5), with: .color(Color(hex: 0x5fbf7a)))
                g.fill(ellipsePath(leaf * 0.9 + h * 0.03, -h * 0.55, leaf, leaf * 0.42, -0.5), with: .color(Color(hex: 0x5fbf7a)))
            }
            let bud = clamp((p.g - 0.5) / 0.25, 0, 1) * u * 0.035, open = clamp((p.g - 0.75) / 0.25, 0, 1)
            if open > 0 {
                var head = g
                head.translateBy(x: 0, y: -h)
                bloom(head, p.kind, colors[p.tint % colors.count], u * 0.055 * open + bud * 0.4, open, T * 0.2)
            } else if bud > 0 { g.fill(ellipsePath(0, -h, bud, bud * 1.2), with: .color(Color(hex: 0x5fbf7a))) }
        }
        for f in flies {
            let sitting = hypot(f.tx - f.x, f.ty - f.y) <= 6, flap = abs(sin(f.ph * (sitting ? 3 : 16))), c = colors[f.tint]
            var b = ctx
            b.translateBy(x: f.x, y: f.y); b.rotate(by: .radians(sitting ? 0 : sin(f.ph * 5) * 0.3))
            for sgn in [-1.0, 1.0] {
                b.fill(ellipsePath(sgn * u * 0.016 * (0.3 + flap * 0.7), -u * 0.008, u * 0.02 * (0.25 + flap * 0.75), u * 0.024, sgn * 0.3), with: .color(c))
                b.fill(ellipsePath(sgn * u * 0.012 * (0.3 + flap * 0.7), u * 0.012, u * 0.013 * (0.25 + flap * 0.75), u * 0.014, sgn * -0.3), with: .color(c.opacity(0.8)))
            }
            b.fill(Path(roundedRect: CGRect(x: -1.5, y: -u * 0.02, width: 3, height: u * 0.04), cornerRadius: 1.5), with: .color(.ink))
        }
        for d in drops { ctx.fill(ellipsePath(d.x, d.y, 2.5, 4), with: .color(Color(hex: 0x5fa8dc))) }
        for p in petals {
            ctx.fill(ellipsePath(p.x, p.y, u * 0.025, u * 0.014, p.rot), with: .color(colors[plotsTint(p.c)].opacity(clamp(1.6 - p.t, 0, 1))))
        }
        // 씨앗 그릇
        let r = trayR, c = seedTray
        if picked == .seed { ctx.stroke(ellipsePath(c.x, c.y, r * 1.16, r * 1.16), with: .color(.white.opacity(0.7 + 0.3 * sin(T * 5))), lineWidth: 5) }
        if picked == .can { ctx.stroke(ellipsePath(can.x, can.y, 48, 48), with: .color(.white.opacity(0.7 + 0.3 * sin(T * 5))), style: StrokeStyle(lineWidth: 4, dash: [8, 8])) }
        ctx.fill(ellipsePath(c.x + 3, c.y + 6, r, r), with: .color(.black.opacity(0.2)))
        ctx.fill(ellipsePath(c.x, c.y, r, r), with: .color(Color(hex: 0xb58a58)))
        ctx.fill(ellipsePath(c.x, c.y, r * 0.86, r * 0.86), with: .color(.maple))
        for (i, d) in [(-0.35, -0.1), (0.1, -0.35), (0.38, 0.05), (0.0, 0.1), (-0.25, 0.35), (0.25, 0.4)].enumerated() {
            ctx.fill(ellipsePath(c.x + r * d.0, c.y + r * d.1, r * 0.17, r * 0.12, Double(i)), with: .color(Color(hex: 0xc9a777)))
        }
        for v in carry.values where v.tool == .seed { ctx.fill(ellipsePath(v.p.x, v.p.y - 18, 9, 6.5, 0.4), with: .color(Color(hex: 0xc9a777))) }
        // 물뿌리개
        var g = ctx
        g.translateBy(x: can.x, y: can.y); g.rotate(by: .radians(tilt))
        g.stroke(Path(ellipseIn: CGRect(x: 8, y: -22, width: 34, height: 38)), with: .color(Color(hex: 0x5a8da3)), lineWidth: 6)
        var spout = Path()
        spout.move(to: CGPoint(x: -18, y: 8)); spout.addLine(to: CGPoint(x: -46, y: -14))
        g.stroke(spout, with: .color(Color(hex: 0x5a8da3)), style: StrokeStyle(lineWidth: 8, lineCap: .round))
        g.fill(ellipsePath(-48, -15, 5, 9, -0.9), with: .color(Color(hex: 0x4f7f95)))
        g.fill(Path(roundedRect: CGRect(x: -24, y: -18, width: 46, height: 38), cornerRadius: 9), with: .color(.sky))
        g.fill(Path(roundedRect: CGRect(x: -24, y: 10, width: 46, height: 10), cornerRadius: 5), with: .color(Color(hex: 0x5a8da3)))
        g.fill(ellipsePath(-12, -8, 5, 9, 0.3), with: .color(.white.opacity(0.35)))
    }

    private func plotsTint(_ c: Int) -> Int { c % colors.count }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        let x = Double(p.x), y = Double(p.y)
        switch phase {
        case .began:
            if hypot(x - Double(seedTray.x), y - Double(seedTray.y)) < trayR * 1.25 { carry[id] = (.seed, p); starts[id] = p; S.tick(4); Haptic.buzz(4); return }
            if hypot(x - Double(can.x), y - Double(can.y)) < 56, !carry.values.contains(where: { $0.tool == .can }) { carry[id] = (.can, p); starts[id] = p; S.knock(.iron, 0.1); Haptic.buzz(6); return }
            // 고른 씨앗: 빈 흙을 누르면 심는다
            if picked == .seed, y > ground - H * 0.3, let i = (0..<n).first(where: { abs(plotX($0) - x) < W / Double(n) * 0.45 }), !plots[i].planted { plant(i); return }
            // 고른 물뿌리개: 누르고 있는 곳에 물을 준다
            if picked == .can, !carry.values.contains(where: { $0.tool == .can }) { carry[id] = (.can, p); return }
            for i in 0..<n where plots[i].planted && abs(x - plotX(i)) < W / Double(n) * 0.4 && y < ground {
                if plots[i].bloomed, abs(y - (ground - height(1))) < 60 {
                    // 꽃 따기: 꽃잎이 흩날리고 빈 흙으로 돌아간다
                    for k in 0..<14 {
                        let a = Double(k) / 14 * TAU
                        petals.append(Petal(x: plotX(i), y: ground - height(1), vx: cos(a) * 260, vy: sin(a) * 260 - 160, rot: a, c: plots[i].kind == 2 ? 1 : plots[i].tint))
                    }
                    plots[i] = Plot()
                    S.pop(); S.glass(PENTA[(i + 2) % 5] * 2, 0.5); Haptic.buzz(8)
                } else { plots[i].swayV += x < plotX(i) ? 1.4 : -1.4; S.tick(i) }
                return
            }
        case .moved:
            if let c = carry[id] { carry[id] = (c.tool, p) }
        case .ended:
            guard let c = carry.removeValue(forKey: id) else { return }
            if let s = starts.removeValue(forKey: id), hypot(p.x - s.x, p.y - s.y) < 14 {   // 끌지 않고 톡: 고르기/내려놓기
                picked = picked == c.tool ? nil : c.tool
                S.pop(); Haptic.buzz(5)
                return
            }
            guard c.tool == .seed else { return }
            if y > ground - H * 0.3, let i = (0..<n).first(where: { abs(plotX($0) - x) < W / Double(n) * 0.45 }), !plots[i].planted { plant(i) }
        }
    }

    private func plant(_ i: Int) {
        plots[i].planted = true; plots[i].g = 0; plots[i].bloomed = false
        plots[i].kind = Int.random(in: 0..<5); plots[i].tint = Int.random(in: 0..<colors.count)
        S.knock(.cork, 0.45); Haptic.buzz(6)
    }
}

struct GardenToy: View {
    let model: GardenModel
    var body: some View {
        ToyCanvas(model: model)
            .background(LinearGradient(colors: [Color(hex: 0xcde2df), .linen], startPoint: .top, endPoint: .center))
            .accessibilityElement()
            .accessibilityLabel("텃밭. 씨앗을 심고 물을 주어 꽃을 피워 보세요.")
    }
}
