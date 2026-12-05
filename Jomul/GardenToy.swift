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

    private var plots = [Plot](repeating: Plot(), count: 7)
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

    private var form = OtForm.tall
    private var pal = QeFriend(.bunny, hat: 1, tint: .coral)
    private var sparks = Sparks()
    private var popAt = [Double](repeating: 9, count: 7)

    private var ground: Double { form == .pad ? H * 0.62 : H * 0.7 }
    private var bedH: Double { form == .pad ? 92 : min(H * 0.1, 78) }
    /// 꽃밭(나무 테두리 안의 흙)의 왼쪽·오른쪽 끝. 아이패드에서는 고랑 너비를 묶는다
    private var bedW: Double { form == .wide ? W * 0.74 : min(W * 0.96, Double(n) * 158) }
    private var bx0: Double { (W - bedW) / 2 }
    private var plotW: Double { bedW / Double(n) }
    private var fu: Double { min(W, H, 600) }                // 꽃·잎 크기의 기준(아이패드에서 더 커지지 않는다)
    private var cs: Double { form == .pad ? 1.5 : 1.2 }      // 물뿌리개 크기
    private var trayR: Double { clamp(min(W, H) * 0.1, 36, 56) }
    private var seedTray: CGPoint {
        switch form {
        case .tall: return CGPoint(x: trayR + 20, y: H - trayR - 34)
        case .wide: return CGPoint(x: trayR + 12, y: H - trayR - 14)
        case .pad: return CGPoint(x: bx0 + 90, y: ground + bedH + 170)
        }
    }
    private var canHome: CGPoint {
        switch form {
        case .tall: return CGPoint(x: W - 76, y: H - 78)
        case .wide: return CGPoint(x: W - 62, y: H - 54)
        case .pad: return CGPoint(x: bx0 + bedW - 110, y: ground + bedH + 170)
        }
    }
    private var palK: Double { form == .pad ? 48 : (form == .tall ? 31 : 27) }
    private var palAt: CGPoint { form == .wide ? CGPoint(x: W - 48, y: ground + 12) : CGPoint(x: W / 2, y: form == .pad ? ground + bedH + 230 : H - 22) }
    private func plotX(_ i: Int) -> Double { bx0 + plotW * (Double(i) + 0.5) }
    private var tall: Double { min(H * 0.42, 300) }
    private func height(_ g: Double) -> Double { tall * (1 - pow(1 - g, 1.6)) }

    func tick(_ date: Date, _ size: CGSize) {
        let w = Double(size.width), h = Double(size.height)
        if w != W || h != H {
            let first = W == 0
            W = w; H = h; form = Ot.form(W, H); n = form == .pad ? 6 : (form == .wide ? 5 : 4)
            if first { can = canHome }
            if first, Ot.demo > 0 || ProcessInfo.processInfo.environment["JOMUL_GARDEN"] != nil {   // (확인용) 꽃을 종류별로 피워 둔다
                for i in plots.indices { plots[i] = Plot(planted: true, bloomed: true, g: i == 3 ? 0.45 : 1, kind: (i + 1) % 5, tint: i); if i == 3 { plots[i].bloomed = false; plots[i].wet = 1 } }
            }
        }
        let dt = min(lastDate.map { date.timeIntervalSince($0) } ?? 1 / 60, 1 / 30)
        lastDate = date
        guard dt > 0, W > 0 else { return }
        T += dt; pal.tick(dt); sparks.tick(dt)
        for i in popAt.indices { popAt[i] += dt }
        if let c = carry.values.first { pal.watch(c.p.x, c.p.y, from: palAt.x, palAt.y, k: palK) }

        // 물뿌리개: 들고 있으면 손가락 위쪽에, 놓으면 제자리로
        let held = carry.values.first { $0.tool == .can }
        let target = held.map { CGPoint(x: $0.p.x + 16 * cs, y: $0.p.y - 56 * cs) } ?? (picked == .can ? CGPoint(x: can.x, y: min(can.y, ground - 70)) : canHome)
        let k = min(1, dt * 14)
        can.x += (target.x - can.x) * k; can.y += (target.y - can.y) * k
        let pouring = held != nil && Double(can.y) < ground - 30
        tilt += ((pouring ? -0.55 : 0) - tilt) * min(1, dt * 10)
        if pouring {
            spray += dt * 45
            while spray > 1 {
                spray -= 1
                drops.append(Drop(x: Double(can.x) - 50 * cs, y: Double(can.y) + 10 * cs, vx: Double.random(in: -70 ... -10), vy: Double.random(in: 0...80)))
            }
            hiss += dt
            if hiss > 0.1 { hiss = 0; S.drop(Double.random(in: 1400...2100), 0.05) }
        }
        for i in drops.indices { drops[i].vy += 1800 * dt; drops[i].x += drops[i].vx * dt; drops[i].y += drops[i].vy * dt }
        for d in drops where d.y >= ground + 6 {
            if let i = (0..<n).first(where: { abs(plotX($0) - d.x) < plotW * 0.42 }) { plots[i].wet = min(1, plots[i].wet + 0.03) }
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
                if p.g >= 1 {
                    p.bloomed = true; S.bell(PENTA[i % 5] * 2, 0.45); Haptic.buzz(6); p.swayV += 1.2
                    popAt[i] = 0; pal.cheer(); sparks.burst(plotX(i), ground - height(1), n: 10, speed: 190)
                }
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
                    f.plot = p; f.tx = plotX(p) + Double.random(in: -6...6); f.ty = ground - height(1) - fu * 0.075; f.wait = Double.random(in: 2.5...5)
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

    private func face(_ g: GraphicsContext, _ r: Double, happy: Bool) {
        let d = Pen(g: g, k: r)
        if happy { for s in [-1.0, 1.0] { d.l([(s * 0.34 - 0.13, -0.04), (s * 0.34, -0.17), (s * 0.34 + 0.13, -0.04)], .ink, 0.08) }; d.e(0, 0.26, 0.13, 0.15, Qb.c(0x4a2a34)) }
        else { d.eyes(0, -0.08, 0.34, 0.11); d.smile(0, 0.2, 0.17) }
        for s in [-1.0, 1.0] { d.e(s * 0.6, 0.16, 0.14, 0.09, Qb.c(0xee8478, 0.6)) }
    }

    private func scene(_ ctx: GraphicsContext) {
        let hz = ground - (form == .wide ? H * 0.16 : H * 0.11), s = fu
        Qg.skyHills(ctx, W, H, hz: hz, t: T)
        Qe.sun(ctx, W * (form == .tall ? 0.8 : 0.86), form == .wide ? H * 0.17 : H * 0.15, s * (form == .pad ? 0.085 : 0.075), t: T)
        Qg.meadow(ctx, W, H, top: hz, t: T, tufts: form == .pad ? 26 : 12)
        // 먼 나무와 덤불, 꽃밭 뒤 울타리
        switch form {
        case .tall: Qe.tree(ctx, W * 0.12, hz + 8, 40, t: T); Qe.bush(ctx, W * 0.9, hz + 12, 26)
        case .wide: Qe.tree(ctx, W * 0.06, hz + 10, 38, t: T); Qe.bush(ctx, W * 0.2, hz + 12, 24); Qe.tree(ctx, W * 0.95, hz + 4, 30, t: T, leaf: 0x7ccf9f, dark: 0x5bb98a)
        case .pad:
            Qe.tree(ctx, W * 0.1, hz + 14, 70, t: T); Qe.tree(ctx, W * 0.93, hz + 6, 58, t: T, leaf: 0x7ccf9f, dark: 0x5bb98a); Qe.bush(ctx, W * 0.24, hz + 20, 40); Qe.bush(ctx, W * 0.78, hz + 18, 34)
            Qg.cottage(ctx, W * 0.6, hz + 6, 110, wall: 0xfbf3e2, roof: 0xe8604a, t: T)
            for (i, q) in [(0.08, 0.86), (0.2, 0.93), (0.9, 0.84), (0.8, 0.94), (0.36, 0.9)].enumerated() { Qe.flower(ctx, W * q.0, H * q.1, 22, c: [Color.coral, .white, .plum, .mustard, .white][i], t: T) }
        }
        Qe.fence(ctx, bx0 - 6, bx0 + bedW + 6, ground - 2, form == .pad ? 64 : 46)
        // 꽃밭: 나무 테두리와 흙
        let bed = CGRect(x: bx0 - 10, y: ground - 8, width: bedW + 20, height: bedH + 22)
        Qb.shadow(ctx, Double(bed.midX), Double(bed.maxY) + 4, Double(bed.width) * 0.52, o: 0.1, flat: 0.05)
        ctx.volume(bed) { l in Qb.box(l, bed, 18, Qb.oak, grain: true) }
        let soil = Path(roundedRect: CGRect(x: bx0, y: ground, width: bedW, height: bedH), cornerRadius: 12)
        ctx.fill(soil, with: .color(Qb.c(0x8a5f3c)))
        var sg = ctx
        sg.clip(to: soil)
        sg.fill(Path(CGRect(x: bx0, y: ground, width: bedW, height: 9)), with: .color(Qb.c(0x3a2640, 0.22)))
        for i in 0..<Int(bedW / 34) { sg.fill(ellipsePath(bx0 + 17 + Double(i) * 34, ground + bedH * (0.72 + 0.16 * sin(Double(i) * 2.4)), 5, 3.5), with: .color(Qb.c(0x6e4a30, 0.6))) }
    }

    private func drawCan(_ ctx: GraphicsContext) {
        let c = cs, blue: UInt32 = 0x4fa3dc
        if picked == .can { Qe.glow(ctx, can.x, can.y, 62 * c, .white, t: T, o: 0.8) }
        else if carry.isEmpty { Qb.shadow(ctx, can.x, can.y + 24 * c, 34 * c, o: 0.12) }
        var g = ctx
        g.translateBy(x: can.x, y: can.y); g.rotate(by: .radians(tilt)); g.scaleBy(x: c, y: c)
        g.volume(CGRect(x: -60, y: -34, width: 110, height: 64)) { l in
            l.stroke(Path(ellipseIn: CGRect(x: 6, y: -24, width: 38, height: 40)), with: .color(Qb.dark(blue, 0.18)), lineWidth: 8)
            var spout = Path()
            spout.move(to: CGPoint(x: -18, y: 10)); spout.addLine(to: CGPoint(x: -46, y: -13))
            l.stroke(spout, with: .color(Qb.dark(blue, 0.18)), style: StrokeStyle(lineWidth: 10, lineCap: .round))
            l.fill(ellipsePath(-49, -15, 7, 12, -0.9), with: .color(Qb.c(Qb.mustard)))
            Qb.box(l, CGRect(x: -26, y: -19, width: 50, height: 42), 11, blue)
            l.fill(Path(roundedRect: CGRect(x: -28, y: -22, width: 54, height: 9), cornerRadius: 4.5), with: .color(Qb.lite(blue, 0.3)))
            l.fill(ellipsePath(-12, -3, 5, 10, 0.3), with: .color(.white.opacity(0.4)))
            Pen(g: l, k: 9).star(0.4, 0.3, 1, Qb.c(Qb.cream, 0.9), 0.2)
        }
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        scene(ctx)
        let u = fu
        for i in 0..<n {
            let p = plots[i], x = plotX(i), mw = min(plotW * 0.38, 62)
            // 흙 둔덕: 젖을수록 짙어진다
            if picked == .seed, !p.planted { Qe.glow(ctx, x, ground + 4, mw * 1.2, .white, t: T + Double(i), o: 0.6) }
            ctx.fill(ellipsePath(x, ground + 8, mw, 15), with: .color(Qb.c(0xa57c50)))
            ctx.fill(ellipsePath(x, ground + 5, mw * 0.8, 9), with: .color(Qb.c(0xb98d5e)))
            ctx.fill(ellipsePath(x, ground + 8, mw, 15), with: .color(Qb.c(0x4a3120, 0.6 * p.wet)))
            guard p.planted else { continue }
            if p.g < 0.08 { ctx.fill(ellipsePath(x, ground + 1, 8, 6, 0.4), with: .color(Qb.c(0xecd0a4))); ctx.fill(ellipsePath(x - 2, ground - 1, 3, 2, 0.4), with: .color(.white.opacity(0.5))); continue }
            let h = height(p.g), lean = sin(T * 1.3 + Double(i)) * 0.03 + p.sway
            var g = ctx
            g.translateBy(x: x, y: ground + 3); g.rotate(by: .radians(lean))
            var stem = Path()
            stem.move(to: .zero); stem.addQuadCurve(to: CGPoint(x: 0, y: -h), control: CGPoint(x: h * 0.08, y: -h * 0.5))
            g.stroke(stem, with: .color(Qb.c(0x3f9a70)), style: StrokeStyle(lineWidth: 5 + p.g * 4, lineCap: .round))
            g.stroke(stem.offsetBy(dx: -1.5, dy: 0), with: .color(Qb.c(0x7ccf9f, 0.7)), style: StrokeStyle(lineWidth: 2, lineCap: .round))
            let leaf = clamp((p.g - 0.2) / 0.35, 0, 1) * u * 0.075
            if leaf > 1 {
                for (sx, fy, rot) in [(-1.0, 0.35, 0.5), (1.0, 0.55, -0.5)] {
                    let lx = sx * leaf * 0.95 + (sx > 0 ? h * 0.03 : 0), ly = -h * fy
                    g.fill(ellipsePath(lx, ly, leaf, leaf * 0.44, rot), with: .color(Qb.c(0x4aa888)))
                    g.fill(ellipsePath(lx, ly - leaf * 0.1, leaf * 0.88, leaf * 0.3, rot), with: .color(Qb.c(0x6fc98a)))
                }
            }
            let bud = clamp((p.g - 0.5) / 0.25, 0, 1) * u * 0.042, open = clamp((p.g - 0.75) / 0.25, 0, 1)
            if open > 0 {
                var head = g
                let pop = 1 + Qe.squash(popAt[i], amp: 0.22, speed: 16, fade: 5), pr = (u * 0.068 * open + bud * 0.4) * pop
                head.translateBy(x: 0, y: -h)
                head.volume(CGRect(x: -pr * 2, y: -pr * 2, width: pr * 4, height: pr * 4)) { l in self.bloom(l, p.kind, self.colors[p.tint % self.colors.count], pr, open, self.T * 0.2) }
                if open > 0.9, p.kind == 0 || p.kind == 2 || p.kind == 4 {   // 꽃 얼굴(줄기가 기울어도 똑바로 본다)
                    var f = head
                    f.rotate(by: .radians(-lean))
                    face(f, pr * (p.kind == 2 ? 0.66 : 0.44), happy: popAt[i] < 1.2 || abs(p.sway) > 0.05)
                }
            } else if bud > 0 {
                g.fill(ellipsePath(0, -h, bud, bud * 1.25), with: .color(Qb.c(0x4aa888))); g.fill(ellipsePath(-bud * 0.2, -h - bud * 0.2, bud * 0.6, bud * 0.9), with: .color(Qb.c(0x6fc98a)))
            }
        }
        // 흙을 가리는 앞 테두리
        let lip = CGRect(x: bx0 - 10, y: ground + bedH - 4, width: bedW + 20, height: 18)
        ctx.volume(lip) { l in Qb.box(l, lip, 9, Qb.beech, grain: true) }
        pal.draw(ctx, palAt.x, palAt.y, k: palK)
        for f in flies {
            let sitting = hypot(f.tx - f.x, f.ty - f.y) <= 6, flap = abs(sin(f.ph * (sitting ? 3 : 16))), c = colors[f.tint], k = u * 1.5
            var b = ctx
            b.translateBy(x: f.x, y: f.y); b.rotate(by: .radians(sitting ? 0 : sin(f.ph * 5) * 0.3))
            for sgn in [-1.0, 1.0] {
                b.fill(ellipsePath(sgn * k * 0.016 * (0.3 + flap * 0.7), -k * 0.008, k * 0.02 * (0.25 + flap * 0.75), k * 0.024, sgn * 0.3), with: .color(c))
                b.fill(ellipsePath(sgn * k * 0.012 * (0.3 + flap * 0.7), k * 0.012, k * 0.013 * (0.25 + flap * 0.75), k * 0.014, sgn * -0.3), with: .color(c.opacity(0.8)))
                b.fill(ellipsePath(sgn * k * 0.017 * (0.3 + flap * 0.7), -k * 0.01, k * 0.007 * (0.25 + flap * 0.75), k * 0.008), with: .color(.white.opacity(0.7)))
            }
            b.fill(Path(roundedRect: CGRect(x: -2.5, y: -k * 0.02, width: 5, height: k * 0.04), cornerRadius: 2.5), with: .color(.ink))
        }
        for d in drops { ctx.fill(ellipsePath(d.x, d.y, 3.5, 5.5), with: .color(Qb.c(0x6fbfe8))) }
        for p in petals {
            ctx.fill(ellipsePath(p.x, p.y, u * 0.03, u * 0.017, p.rot), with: .color(colors[plotsTint(p.c)].opacity(clamp(1.6 - p.t, 0, 1))))
        }
        // 씨앗 그릇
        let r = trayR, c = seedTray
        if picked == .seed { Qe.glow(ctx, c.x, c.y, r * 1.5, .white, t: T, o: 0.85) }
        Qb.shadow(ctx, c.x, c.y + r * 0.9, r * 1.05, o: 0.14)
        ctx.volume(CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)) { l in
            Qb.ball(l, c.x, c.y, r, Qb.oak, shine: false)
            l.fill(ellipsePath(c.x, c.y + 2, r * 0.84, r * 0.84), with: .color(Qb.dark(Qb.oak, 0.3)))
            l.fill(ellipsePath(c.x, c.y + 5, r * 0.8, r * 0.78), with: .color(Qb.c(0xf3dfbd)))
            for (i, d) in [(-0.35, -0.1), (0.1, -0.35), (0.38, 0.05), (0.0, 0.12), (-0.25, 0.38), (0.25, 0.42)].enumerated() {
                l.fill(ellipsePath(c.x + r * d.0, c.y + r * d.1 + 3, r * 0.19, r * 0.14, Double(i)), with: .color(Qb.c(0xb98d5e)))
                l.fill(ellipsePath(c.x + r * d.0 - 2, c.y + r * d.1 + 1, r * 0.07, r * 0.04, Double(i)), with: .color(.white.opacity(0.45)))
            }
        }
        for v in carry.values where v.tool == .seed {
            ctx.fill(ellipsePath(v.p.x + 2, v.p.y - 26, 13, 10, 0.4), with: .color(Qb.c(0x3a2640, 0.15)))
            ctx.fill(ellipsePath(v.p.x, v.p.y - 30, 13, 10, 0.4), with: .color(Qb.c(0xb98d5e))); ctx.fill(ellipsePath(v.p.x - 3, v.p.y - 33, 5, 3, 0.4), with: .color(.white.opacity(0.45)))
        }
        drawCan(ctx)
        sparks.draw(ctx)
    }

    private func plotsTint(_ c: Int) -> Int { c % colors.count }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        let x = Double(p.x), y = Double(p.y)
        switch phase {
        case .began:
            if hypot(x - Double(seedTray.x), y - Double(seedTray.y)) < trayR * 1.25 { carry[id] = (.seed, p); starts[id] = p; S.tick(4); Haptic.buzz(4); return }
            if hypot(x - Double(can.x), y - Double(can.y)) < 50 * cs, !carry.values.contains(where: { $0.tool == .can }) { carry[id] = (.can, p); starts[id] = p; S.knock(.iron, 0.1); Haptic.buzz(6); return }
            // 고른 씨앗: 빈 흙을 누르면 심는다
            if picked == .seed, y > ground - H * 0.3, let i = (0..<n).first(where: { abs(plotX($0) - x) < plotW * 0.45 }), !plots[i].planted { plant(i); return }
            // 고른 물뿌리개: 누르고 있는 곳에 물을 준다
            if picked == .can, !carry.values.contains(where: { $0.tool == .can }) { carry[id] = (.can, p); return }
            if hypot(x - Double(palAt.x), y - (Double(palAt.y) - palK * 1.3)) < palK * 1.7 { pal.cheer(); S.boing(PENTA[6], 0.4); Haptic.buzz(5); return }
            pal.watch(x, y, from: palAt.x, palAt.y, k: palK)
            for i in 0..<n where plots[i].planted && abs(x - plotX(i)) < plotW * 0.4 && y < ground {
                if plots[i].bloomed, abs(y - (ground - height(1))) < 60 {
                    // 꽃 따기: 꽃잎이 흩날리고 빈 흙으로 돌아간다
                    for k in 0..<14 {
                        let a = Double(k) / 14 * TAU
                        petals.append(Petal(x: plotX(i), y: ground - height(1), vx: cos(a) * 260, vy: sin(a) * 260 - 160, rot: a, c: plots[i].kind == 2 ? 1 : plots[i].tint))
                    }
                    plots[i] = Plot(); pal.gasp()
                    S.pop(); S.glass(PENTA[(i + 2) % 5] * 2, 0.5); Haptic.buzz(8)
                } else { plots[i].swayV += x < plotX(i) ? 1.4 : -1.4; S.tick(i); Haptic.buzz(3) }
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
            if y > ground - H * 0.3, let i = (0..<n).first(where: { abs(plotX($0) - x) < plotW * 0.45 }), !plots[i].planted { plant(i) }
        }
    }

    private func plant(_ i: Int) {
        plots[i].planted = true; plots[i].g = 0; plots[i].bloomed = false
        plots[i].kind = Int.random(in: 0..<5); plots[i].tint = Int.random(in: 0..<colors.count)
        S.knock(.cork, 0.45); Haptic.buzz(6)
        for k in 0..<4 { sparks.add(3, plotX(i), ground, vx: Double(k) * 50 - 75, vy: -150, life: 0.45, c: Qb.c(0xa57c50), size: 0.9) }
    }
}

struct GardenToy: View {
    let model: GardenModel
    var body: some View {
        ToyCanvas(model: model)
            .background(Color(hex: 0xbfe3f2))
            .accessibilityElement()
            .accessibilityLabel("텃밭. 씨앗을 심고 물을 주어 꽃을 피워 보세요.")
    }
}
