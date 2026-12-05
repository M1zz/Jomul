import SwiftUI

/// 4. 퐁당 연못 — 물을 톡톡 두드리면 파문이 번지고 연잎이 밀려난다.
/// 왼쪽 그릇의 돌을 집어 던지면 풍덩 가라앉고, 오른쪽 그릇의 밥을 뿌리면 물고기가 와서 먹는다.
final class PondModel: ObservableObject, ToyModel {
    struct Pad { var x: Double, y: Double, vx = 0.0, vy = 0.0, k: Double, rot: Double, vr = 0.0, ph: Double, dip = 9.0 }
    struct Fish { var x: Double, y: Double, a: Double, sp = 30.0, col: Color, ph: Double }
    struct Ripple { var x: Double, y: Double, t = 0.0, v: Double }
    struct Stone { var x: Double, y: Double, vx: Double, vy: Double, t = 0.0, landed = false }
    struct Pellet { var x: Double, y: Double, ph: Double }
    private struct Carry { var stone: Bool; var p: CGPoint; var v = CGVector.zero; var at = 0.0; var dropped: CGPoint }

    private var stones: [Stone] = [], pellets: [Pellet] = [], carry: [Int: Carry] = [:]
    private var form = OtForm.tall
    private var pal = QeFriend(.bear, hat: 1, tint: .sage)
    private var sparks = Sparks()
    private var frogHop = 9.0, frogMood = 9.0
    private var u: Double { min(W, H, 620) }                 // 연잎·물고기 크기의 기준(아이패드에서 더 커지지 않는다)
    /// 물이 차 있는 자리: 전화에서는 화면 가득, 아이패드에서는 풀밭 둑을 넉넉히 두른다
    private var wx0: Double { form == .pad ? 96 : 0 }
    private var wx1: Double { W - wx0 }
    private var wy0: Double { form == .pad ? 120 : 0 }
    private var wy1: Double { form == .pad ? H - 190 : H }
    private var trayR: Double { clamp(min(W, H) * 0.11, 38, 60) }
    private var stoneTray: CGPoint { form == .pad ? CGPoint(x: W * 0.26, y: wy1 + 84) : CGPoint(x: trayR + 18, y: H - trayR - 40) }
    private var foodTray: CGPoint { form == .pad ? CGPoint(x: W * 0.74, y: wy1 + 84) : CGPoint(x: W - trayR - 18, y: H - trayR - 40) }
    private var palK: Double { form == .pad ? 48 : (form == .tall ? 34 : 30) }
    private var palAt: CGPoint { CGPoint(x: W / 2, y: form == .pad ? wy1 + 150 : H + palK * 0.95) }

    private func feed(_ x: Double, _ y: Double) {
        guard pellets.count < 30 else { return }
        pellets.append(Pellet(x: x + Double.random(in: -8...8), y: y + Double.random(in: -8...8), ph: Double.random(in: 0...6)))
        ripples.append(Ripple(x: x, y: y, v: 0.25))
        S.drop(1568, 0.12)
    }

    private var pads: [Pad] = [], fish: [Fish] = [], ripples: [Ripple] = []
    private var trail: [Int: CGPoint] = [:]
    private var W = 0.0, H = 0.0, T = 0.0, ready = false
    private var lastDate: Date?

    private func layout(_ size: CGSize) {
        let w = Double(size.width), h = Double(size.height)
        guard w > 0, h > 0, w != W || h != H else { return }
        if ready {
            // 화면이 돌면 연잎·물고기·파문도 비율대로 따라간다
            let kx = w / W, ky = h / H
            for i in pads.indices { pads[i].x *= kx; pads[i].y *= ky }
            for i in fish.indices { fish[i].x *= kx; fish[i].y *= ky }
            for i in ripples.indices { ripples[i].x *= kx; ripples[i].y *= ky }
        }
        W = w; H = h; form = Ot.form(W, H)
        if !ready {
            ready = true
            for (i, p) in [(0.2, 0.3, 1.0), (0.72, 0.22, 0.8), (0.82, 0.7, 1.1), (0.3, 0.78, 0.7)].enumerated() {
                pads.append(Pad(x: wx0 + (wx1 - wx0) * p.0, y: wy0 + (wy1 - wy0) * p.1, k: p.2, rot: Double(i) * 1.7, ph: Double(i)))
            }
            for (i, c) in [0xd98a4a, 0xe6c66a, 0xf4ecdc].enumerated() {
                let d = Double(i)
                fish.append(Fish(x: W * (0.3 + d * 0.2), y: H * (0.4 + d * 0.1), a: d * 2, col: Color(hex: UInt32(c)), ph: d * 2))
                if form == .pad { fish.append(Fish(x: W * (0.6 - d * 0.1), y: H * (0.6 - d * 0.1), a: d * 2 + 3, col: Color(hex: UInt32([0xe8604a, 0xfbf3e2, 0xf28a3a][i])), ph: d * 2 + 1)) }
            }
        }
    }

    private func plink(_ x: Double, _ y: Double, _ v: Double) {
        ripples.append(Ripple(x: x, y: y, v: v))
        let n = clamp(Int(x / W * Double(PENTA.count)), 0, PENTA.count - 1)
        S.drop(PENTA[n], v * (1 - 0.3 * y / H))
        pal.watch(x, y, from: palAt.x, palAt.y, k: palK)
        for i in pads.indices {
            let dx = pads[i].x - x, dy = pads[i].y - y, d = hypot(dx, dy) + 20
            if d < u * 0.6 {
                if i == 0, d < u * 0.4, frogHop > 0.6 { frogHop = 0; frogMood = 0; pads[0].dip = 0; S.boing(PENTA[2], 0.35) }   // 개구리가 놀라 폴짝
                let f = 5200 * v / d
                pads[i].vx += dx / d * f; pads[i].vy += dy / d * f
                pads[i].vr += Double.random(in: -1.5...1.5) * v
            }
        }
        for i in fish.indices {
            let dx = fish[i].x - x, dy = fish[i].y - y
            if hypot(dx, dy) < u * 0.4 { fish[i].a = atan2(dy, dx); fish[i].sp = 260 }
        }
    }

    func tick(_ date: Date, _ size: CGSize) {
        layout(size)
        let dt = min(lastDate.map { date.timeIntervalSince($0) } ?? 1 / 60, 1 / 30)
        lastDate = date
        guard dt > 0, ready else { return }
        T += dt; pal.tick(dt); sparks.tick(dt); frogHop += dt; frogMood += dt
        if Ot.demo > 0, T > 1.2, T < 1.25, ripples.isEmpty { plink(pads[0].x + 60, pads[0].y + 30, 1); feed(W * 0.55, wy0 + (wy1 - wy0) * 0.5) }
        let pr = u * 0.11, m = 40.0
        for i in fish.indices {
            var f = fish[i]
            // 밥이 떠 있으면 가장 가까운 알갱이로 헤엄쳐 가서 먹는다
            if let k = pellets.indices.min(by: { hypot(pellets[$0].x - f.x, pellets[$0].y - f.y) < hypot(pellets[$1].x - f.x, pellets[$1].y - f.y) }) {
                let dx = pellets[k].x - f.x, dy = pellets[k].y - f.y
                var turn = atan2(dy, dx) - f.a
                while turn > .pi { turn -= TAU }
                while turn < -.pi { turn += TAU }
                f.a += turn * min(1, dt * 4)
                if f.sp < 120 { f.sp += (120 - f.sp) * 3 * dt }
                if hypot(dx, dy) < u * 0.05 {
                    pellets.remove(at: k); pal.cheer()
                    sparks.add(1, f.x, f.y - 10, vx: 0, vy: -50, life: 0.9, c: .coral, size: 0.8)
                    ripples.append(Ripple(x: f.x, y: f.y, v: 0.3))
                    S.drop(1046, 0.22)
                    f.sp = 50
                }
            }
            f.a += sin(T * 0.6 + f.ph) * 0.5 * dt
            f.sp += (34 - f.sp) * 1.6 * dt
            // 가장자리에 가까워지면 슬쩍 돌아선다
            if f.x < wx0 + m, cos(f.a) < 0 { f.a += 3 * dt }
            if f.x > wx1 - m, cos(f.a) > 0 { f.a += 3 * dt }
            if f.y < wy0 + m, sin(f.a) < 0 { f.a += 3 * dt }
            if f.y > wy1 - m, sin(f.a) > 0 { f.a += 3 * dt }
            f.x = clamp(f.x + cos(f.a) * f.sp * dt, wx0 + 26, wx1 - 26)
            f.y = clamp(f.y + sin(f.a) * f.sp * dt, wy0 + 26, wy1 - 26)
            fish[i] = f
        }
        let damp = pow(0.25, dt)
        for i in pads.indices {
            var p = pads[i]
            p.x += p.vx * dt; p.y += p.vy * dt; p.rot += p.vr * dt
            p.vx *= damp; p.vy *= damp; p.vr *= damp
            let r = pr * p.k + 14
            p.dip += dt
            if p.x < wx0 + r { p.x = wx0 + r; p.vx = abs(p.vx) * 0.5 }
            if p.x > wx1 - r { p.x = wx1 - r; p.vx = -abs(p.vx) * 0.5 }
            if p.y < wy0 + r { p.y = wy0 + r; p.vy = abs(p.vy) * 0.5 }
            if p.y > wy1 - r { p.y = wy1 - r; p.vy = -abs(p.vy) * 0.5 }
            pads[i] = p
        }
        for i in ripples.indices { ripples[i].t += dt }
        ripples.removeAll { $0.t > 2.2 }
        // 던진 돌: 잠깐 날아가 풍덩 떨어지고 가라앉는다
        for i in stones.indices {
            stones[i].t += dt
            guard !stones[i].landed else { continue }
            stones[i].x = clamp(stones[i].x + stones[i].vx * dt, wx0 + 30, wx1 - 30)
            stones[i].y = clamp(stones[i].y + stones[i].vy * dt, wy0 + 30, wy1 - 30)
            if stones[i].t > 0.34 {
                stones[i].landed = true; stones[i].t = 0
                plink(stones[i].x, stones[i].y, 1.7)
                ripples.append(Ripple(x: stones[i].x, y: stones[i].y, t: -0.12, v: 1.3))
                S.splash(0.8); Haptic.buzz(12); pal.gasp()
                for k in 0..<8 { let a = Double(k) / 8 * TAU; sparks.add(3, stones[i].x, stones[i].y, vx: cos(a) * 150, vy: sin(a) * 150 - 160, life: 0.55, c: .white.opacity(0.9), size: 1.1) }
            }
        }
        stones.removeAll { $0.landed && $0.t > 1.3 }
    }

    // MARK: 그림

    /// 물가 둑: 풀이 몽글몽글 물 위로 넘어온다
    private func bank(_ ctx: GraphicsContext) {
        let pad = form == .pad, lip = pad ? 30.0 : 20.0, g0 = Qb.c(0x8ed39d), g1 = Qb.c(0xa9dcae)
        var p = Path()
        p.addRect(CGRect(x: -BLEED, y: -BLEED, width: W + BLEED * 2, height: H + BLEED * 2))
        var blobs = Path()
        let step = pad ? 74.0 : 58.0
        var x = wx0 - step
        while x < wx1 + step {
            for (y, s) in [(wy0, 1.0), (wy1, -1.0)] { let r = lip * (1.1 + 0.5 * Qg.rnd(Int(x) &+ (s > 0 ? 7 : 31), 0.37)); blobs.addEllipse(in: CGRect(x: x - step * 0.62, y: y - r + s * lip * 0.2 - (s < 0 ? 0 : 0), width: step * 1.24, height: r * 2)) }
            x += step
        }
        var y = wy0 - step
        while y < wy1 + step {
            for (xx, s) in [(wx0, 1.0), (wx1, -1.0)] { let r = lip * (1.1 + 0.5 * Qg.rnd(Int(y) &+ (s > 0 ? 3 : 17), 0.53)); blobs.addEllipse(in: CGRect(x: xx - r + s * lip * 0.2, y: y - step * 0.62, width: r * 2, height: step * 1.24)) }
            y += step
        }
        // 물 밖은 모두 풀밭
        var outer = Path()
        outer.addRect(CGRect(x: -BLEED, y: -BLEED, width: W + BLEED * 2, height: wy0 + BLEED)); outer.addRect(CGRect(x: -BLEED, y: wy1, width: W + BLEED * 2, height: H - wy1 + BLEED))
        outer.addRect(CGRect(x: -BLEED, y: -BLEED, width: wx0 + BLEED, height: H + BLEED * 2)); outer.addRect(CGRect(x: wx1, y: -BLEED, width: W - wx1 + BLEED, height: H + BLEED * 2))
        ctx.fill(blobs.offsetBy(dx: 0, dy: 7), with: .color(Qb.c(0x14465a, 0.22)))
        ctx.fill(blobs.offsetBy(dx: 0, dy: 3), with: .color(Qb.c(0x5bb98a)))
        ctx.fill(blobs, with: .color(g0)); ctx.fill(outer, with: .color(g0))
        // 그릇이 놓인 모래 자리와 친구 자리
        if !pad {
            for c in [stoneTray, foodTray] { ctx.fill(ellipsePath(c.x, c.y + 4, trayR * 1.5, trayR * 1.42), with: .color(Qb.c(0x5bb98a))); ctx.fill(ellipsePath(c.x, c.y, trayR * 1.5, trayR * 1.42), with: .color(g0)); ctx.fill(ellipsePath(c.x, c.y + 2, trayR * 1.22, trayR * 1.18), with: .color(Qb.c(0xf0dcae))) }
            ctx.fill(ellipsePath(W / 2, H + palK * 0.2, palK * 2.2, palK * 1.5), with: .color(Qb.c(0x5bb98a))); ctx.fill(ellipsePath(W / 2, H + palK * 0.3, palK * 2.2, palK * 1.5), with: .color(g1))
        } else {
            for i in 0..<16 { let fx = Qg.rnd(i, 0.618) * W, top = i % 2 == 0; Qe.tuft(ctx, fx, top ? wy0 - 44 - Qg.rnd(i, 0.3) * 40 : wy1 + 60 + Qg.rnd(i, 0.3) * 110, 20, c: Qb.c(0x6fc98a), t: T) }
            for (i, q) in [(0.08, 0.05), (0.9, 0.06), (0.5, 0.045), (0.05, 0.93), (0.95, 0.9), (0.42, 0.97), (0.6, 0.93)].enumerated() { Qe.flower(ctx, W * q.0, H * q.1, 20, c: [Color.white, .coral, .mustard, .plum][i % 4], t: T) }
            Qe.bush(ctx, W * 0.14, wy0 - 10, 44); Qe.bush(ctx, W * 0.84, wy0 - 6, 38)
            for c in [stoneTray, foodTray] { ctx.fill(ellipsePath(c.x, c.y + 4, trayR * 1.3, trayR * 1.2), with: .color(Qb.c(0xf0dcae))) }
        }
        // 부들과 물가의 돌
        let reeds: [(Double, Double)] = pad ? [(wx0 + 30, wy0 + 50), (wx1 - 40, wy0 + 30), (wx1 - 30, wy1 - 40), (wx0 + 50, wy1 - 20)] : [(26, H * 0.5), (W - 24, H * 0.22), (W * 0.62, 30)]
        for (i, q) in reeds.enumerated() {
            let d = ctx.pen(q.0, q.1, k: pad ? 46 : 36)
            for (j, a) in [-0.28, 0.05, 0.3].enumerated() {
                let sw = sin(T * 1.2 + Double(i + j)) * 0.05, t = d.turned(Double(j - 1) * 0.16, 0.3, a + sw)
                t.l([(0, 0), (0, -1.5)], Qb.c(0x3f9a70), 0.09); if j != 1 { t.r(-0.1, -1.56, 0.2, 0.5, 0.1, Qb.c(0x8a5f3c)) } else { t.e(0.14, -0.9, 0.12, 0.5, Qb.c(0x5bb98a), 0.2) }
            }
        }
        for (i, q) in [(wx0 + 14.0, wy0 + (wy1 - wy0) * 0.8), (wx1 - 16, wy0 + (wy1 - wy0) * 0.55), (wx0 + (wx1 - wx0) * 0.3, wy0 + 14)].enumerated() {
            Ot.thing(ctx, .stone, round: true, x: q.0, y: q.1, half: (pad ? 26 : 18) + Double(i) * 3)
        }
    }

    func draw(_ ctx: GraphicsContext) {
        guard ready else { return }
        let pr = u * 0.11
        // 물: 가운데는 깊고 가장자리는 옅다
        ctx.fill(Path(Qe.full(W, H)), with: .radialGradient(Gradient(colors: [Qb.c(0x5fb7dc), Qb.c(0x7fcbe4), Qb.c(0xa9e0e8)]), center: CGPoint(x: W * 0.5, y: (wy0 + wy1) / 2), startRadius: 0, endRadius: max(W, H) * 0.72))
        for (i, q) in [(0.22, 0.6, 0.2), (0.7, 0.34, 0.26), (0.55, 0.82, 0.16)].enumerated() {   // 바닥의 짙은 얼룩과 조약돌
            let x = wx0 + (wx1 - wx0) * q.0, y = wy0 + (wy1 - wy0) * q.1
            ctx.fill(ellipsePath(x, y, u * q.2, u * q.2 * 0.7, Double(i)), with: .color(Qb.c(0x3a88be, 0.14)))
            for j in 0..<3 { ctx.fill(ellipsePath(x + (Double(j) - 1) * 26, y + Double(j % 2) * 16, 10, 7, Double(j)), with: .color(Qb.c(0x3a88be, 0.2))) }
        }
        // 물결 빛
        let glint = StrokeStyle(lineWidth: 4, lineCap: .round)
        for i in 0..<9 {
            let d = Double(i), y = wy0 + (wy1 - wy0) * (d + 0.5) / 9
            let x0 = (d * 97 + T * 12).truncatingRemainder(dividingBy: W + 160) - 80
            var p = Path()
            p.move(to: CGPoint(x: x0, y: y + sin(T + d) * 4))
            p.addQuadCurve(to: CGPoint(x: x0 + 70, y: y + sin(T + d + 1) * 4), control: CGPoint(x: x0 + 35, y: y - 9))
            ctx.stroke(p, with: .color(.white.opacity(0.2)), style: glint)
        }
        // 물고기(비단잉어): 얼룩, 지느러미, 눈
        for (n, f) in fish.enumerated() {
            let L = u * 0.062, wag = sin(T * (5 + f.sp * 0.05) + f.ph) * 0.5
            var g = ctx
            g.translateBy(x: f.x, y: f.y); g.rotate(by: .radians(f.a)); g.opacity = 0.92
            g.fill(ellipsePath(5, 10, L, L * 0.42), with: .color(Qb.c(0x14465a, 0.2)))
            var tail = g
            tail.translateBy(x: -L * 0.85, y: 0); tail.rotate(by: .radians(wag))
            var t = Path()
            t.move(to: .zero); t.addQuadCurve(to: CGPoint(x: -L * 0.9, y: -L * 0.55), control: CGPoint(x: -L * 0.3, y: -L * 0.5)); t.addQuadCurve(to: CGPoint(x: -L * 0.9, y: L * 0.55), control: CGPoint(x: -L * 0.5, y: 0)); t.addQuadCurve(to: .zero, control: CGPoint(x: -L * 0.3, y: L * 0.5))
            tail.fill(t, with: .color(f.col.opacity(0.85)))
            for s in [-1.0, 1.0] { g.fill(ellipsePath(L * 0.15, s * L * 0.42, L * 0.3, L * 0.16, s * (0.6 + wag * 0.3)), with: .color(f.col.opacity(0.8))) }
            let body = ellipsePath(0, 0, L, L * 0.44)
            g.fill(body, with: .color(f.col))
            var sp = g
            sp.clip(to: body)
            sp.fill(ellipsePath(-L * 0.2, -L * 0.2, L * 0.34, L * 0.3), with: .color(n % 2 == 0 ? Color.white.opacity(0.75) : Color.coral.opacity(0.8)))
            sp.fill(ellipsePath(L * 0.5, L * 0.22, L * 0.24, L * 0.2), with: .color(n % 2 == 0 ? Color.coral.opacity(0.7) : .white.opacity(0.7)))
            for s in [-1.0, 1.0] { g.fill(ellipsePath(L * 0.66, s * L * 0.2, L * 0.075, L * 0.075), with: .color(.ink)) }
        }
        bank(ctx)
        // 연잎
        for (n, p) in pads.enumerated() {
            let r = pr * p.k, bob = 1 + sin(T * 1.3 + p.ph) * 0.02 + Qe.squash(p.dip, amp: 0.06)
            var g = ctx
            g.translateBy(x: p.x, y: p.y); g.rotate(by: .radians(p.rot + sin(T * 0.5 + p.ph) * 0.06)); g.scaleBy(x: bob, y: bob)
            func leaf(_ cx: Double, _ cy: Double, _ rr: Double) -> Path {
                var l = Path()
                l.move(to: CGPoint(x: cx, y: cy))
                l.addArc(center: CGPoint(x: cx, y: cy), radius: rr, startAngle: .radians(0.25), endAngle: .radians(TAU - 0.25), clockwise: false)
                l.closeSubpath()
                return l
            }
            g.fill(leaf(5, 9, r), with: .color(Qb.c(0x14465a, 0.25)))
            g.fill(leaf(0, 0, r), with: .color(Qb.c(0x4aa888)))
            g.fill(leaf(0, -1.5, r * 0.93), with: .radialGradient(Gradient(colors: [Qb.c(0x9fdc9a), Qb.c(0x6fc98a)]), center: CGPoint(x: -r * 0.3, y: -r * 0.3), startRadius: r * 0.1, endRadius: r * 1.3))
            var veins = Path()
            for i in 1..<7 {
                let a = 0.25 + (TAU - 0.5) * Double(i) / 7
                veins.move(to: .zero); veins.addLine(to: CGPoint(x: cos(a) * r * 0.78, y: sin(a) * r * 0.78))
            }
            g.stroke(veins, with: .color(.white.opacity(0.3)), style: StrokeStyle(lineWidth: 3, lineCap: .round))
            if n == 1 || n == 3 {                                 // 연꽃
                let fr = r * 0.42
                for j in 0..<8 { let a = Double(j) / 8 * TAU; g.fill(ellipsePath(cos(a) * fr * 0.62 - r * 0.2, sin(a) * fr * 0.62, fr * 0.55, fr * 0.3, a), with: .color(Qb.c(j % 2 == 0 ? 0xf7b9c8 : 0xfbd3dc))) }
                g.fill(ellipsePath(-r * 0.2, 0, fr * 0.34, fr * 0.34), with: .color(Qb.c(Qb.mustard)))
            }
        }
        // 큰 연잎에 앉은 개구리: 가까이 물을 치면 놀라 폴짝 뛴다
        if let p = pads.first {
            let R = pr * 0.34, hop = frogHop < 0.6 ? sin(frogHop / 0.6 * .pi) * R * 1.6 : 0
            Qb.friend(ctx, 3, x: p.x, ground: p.y + R * 1.1, R: R, T: T, mood: frogMood < 0.9 ? .wow : .calm, hop: hop, armL: frogMood < 0.9 ? 1.6 : 0, armR: frogMood < 0.9 ? 1.6 : 0, seed: 2, shadow: false)
        }
        for p in pellets {
            let y = p.y + sin(T * 2 + p.ph) * 1.5, r = u * 0.012 + 3
            ctx.fill(ellipsePath(p.x + 1, y + 3, r, r), with: .color(Qb.c(0x14465a, 0.2))); ctx.fill(ellipsePath(p.x, y, r, r), with: .color(Qb.c(0xc9965a))); ctx.fill(ellipsePath(p.x - 1.5, y - 1.5, r * 0.35, r * 0.35), with: .color(.white.opacity(0.5)))
        }
        for s in stones where s.landed {
            let k = s.t / 1.3
            ctx.fill(ellipsePath(s.x, s.y + k * 10, u * 0.045 * (1 - k * 0.5), u * 0.038 * (1 - k * 0.5)), with: .color(Color(hex: 0x5a646a, opacity: 0.8 * (1 - k))))
        }
        // 파문
        for r in ripples {
            for k in 0..<3 {
                let kk = Double(k), rad = r.t * u * 0.32 - kk * u * 0.045
                if rad <= 0 { continue }
                let a = clamp(1 - r.t / 2.2, 0, 1) * (1 - kk * 0.28) * r.v
                ctx.stroke(ellipsePath(r.x, r.y + 3, rad, rad * 0.96), with: .color(Qb.c(0x14465a, a * 0.22)), lineWidth: 4.5 - kk)
                ctx.stroke(ellipsePath(r.x, r.y, rad, rad * 0.96), with: .color(.white.opacity(a * 0.85)), lineWidth: 4.5 - kk)
            }
        }
        pal.draw(ctx, palAt.x, palAt.y, k: palK, shadow: form == .pad, feet: form == .pad)
        drawShore(ctx)
        sparks.draw(ctx)
    }

    /// 물가의 돌 그릇·밥 그릇, 들고 있는 것, 날아가는 돌
    func drawShore(_ ctx: GraphicsContext) {
        guard ready else { return }
        let r = trayR
        for (c, isStone) in [(stoneTray, true), (foodTray, false)] {
            Qb.shadow(ctx, c.x, c.y + r * 0.92, r * 1.05, o: 0.16)
            ctx.volume(CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)) { l in
                Qb.ball(l, c.x, c.y, r, Qb.oak, shine: false)
                l.fill(ellipsePath(c.x, c.y + 2, r * 0.84, r * 0.84), with: .color(Qb.dark(Qb.oak, 0.3)))
                l.fill(ellipsePath(c.x, c.y + 5, r * 0.8, r * 0.78), with: .color(Qb.c(0xf3dfbd)))
            }
            if isStone {
                for (dx, dy, k) in [(-0.3, 0.15, 0.36), (0.28, 0.2, 0.3), (0.0, -0.25, 0.4), (0.05, 0.32, 0.26)] {
                    Ot.thing(ctx, .stone, round: true, x: c.x + r * dx, y: c.y + r * dy, half: r * k)
                }
            } else {
                for (i, d) in [(-0.4, -0.1), (-0.1, -0.38), (0.25, -0.3), (0.42, 0.05), (0.1, 0.1), (-0.2, 0.22), (0.15, 0.42), (-0.38, 0.4), (0.0, -0.08)].enumerated() {
                    ctx.fill(ellipsePath(c.x + r * d.0, c.y + r * d.1 + 3, r * 0.12, r * 0.12), with: .color(Qb.c(i % 2 == 0 ? 0xc9965a : 0xa5754a)))
                    ctx.fill(ellipsePath(c.x + r * d.0 - 1.5, c.y + r * d.1 + 1.5, r * 0.04, r * 0.04), with: .color(.white.opacity(0.5)))
                }
            }
        }
        for c in carry.values {
            if c.stone {
                ctx.fill(ellipsePath(c.p.x + 4, c.p.y + 10, u * 0.055, u * 0.04), with: .color(Qb.c(0x14465a, 0.2)))
                Ot.thing(ctx, .stone, round: true, x: c.p.x, y: c.p.y - 30, half: u * 0.06)
            } else { for d in [(-9.0, -24.0), (8.0, -30.0), (0.0, -16.0)] { ctx.fill(ellipsePath(c.p.x + d.0, c.p.y + d.1, 6, 6), with: .color(Qb.c(0xc9965a))) } }
        }
        for s in stones where !s.landed {
            let k = s.t / 0.34, lift = sin(k * .pi)
            ctx.fill(ellipsePath(s.x + 4, s.y + 10 + lift * 14, u * 0.045, u * 0.034), with: .color(Color(hex: 0x14465a, opacity: 0.25)))
            Ot.thing(ctx, .stone, round: true, x: s.x, y: s.y - lift * 16, half: u * 0.045 * (1 + lift * 0.5))
        }
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        guard ready else { return }
        let x = Double(p.x), y = Double(p.y), now = CACurrentMediaTime()
        let onStones = hypot(x - stoneTray.x, y - stoneTray.y) < trayR * 1.2, onFood = hypot(x - foodTray.x, y - foodTray.y) < trayR * 1.2
        switch phase {
        case .began:
            if onStones { carry[id] = Carry(stone: true, p: p, at: now, dropped: p); S.knock(.stone, 0.2); Haptic.buzz(8); return }
            if onFood { carry[id] = Carry(stone: false, p: p, at: now, dropped: p); S.tick(3); Haptic.buzz(4); return }
            if hypot(x - palAt.x, y - (palAt.y - palK * 1.4)) < palK * 1.6 { pal.cheer(); S.boing(PENTA[4], 0.4); Haptic.buzz(5); return }
            guard x > wx0 - 10, x < wx1 + 10, y > wy0 - 10, y < wy1 + 10 else { S.knock(.cork, 0.2); return }   // 풀밭: 톡
            trail[id] = p
            plink(x, y, 1)
            Haptic.buzz(6)
        case .moved:
            if var c = carry[id] {
                let dt = max(now - c.at, 0.004)
                c.v = CGVector(dx: c.v.dx * 0.6 + (p.x - c.p.x) / dt * 0.4, dy: c.v.dy * 0.6 + (p.y - c.p.y) / dt * 0.4)
                c.p = p; c.at = now
                if !c.stone, !onFood, hypot(p.x - c.dropped.x, p.y - c.dropped.y) > 44 { c.dropped = p; feed(x, y) }
                carry[id] = c
                return
            }
            guard let last = trail[id] else { return }
            if hypot(p.x - last.x, p.y - last.y) > 48 { trail[id] = p; plink(Double(p.x), Double(p.y), 0.55) }
        case .ended:
            if let c = carry.removeValue(forKey: id) {
                if c.stone {
                    // 손을 휙 놓으면 그 방향으로 날아간다
                    let still = now - c.at > 0.12
                    if !onStones || !still {
                        stones.append(Stone(x: x, y: y, vx: still ? 0 : clamp(Double(c.v.dx), -1500, 1500), vy: still ? 0 : clamp(Double(c.v.dy), -1500, 1500)))
                    }
                } else if !onFood { feed(x, y) }
                return
            }
            trail[id] = nil
        }
    }
}

struct PondToy: View {
    let model: PondModel

    var body: some View {
        ToyCanvas(model: model)
            .background(Color(hex: 0x8ed39d))
        .accessibilityElement()
        .accessibilityLabel("퐁당 연못. 물을 톡톡 두드려 보세요.")
    }
}
