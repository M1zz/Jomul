import SwiftUI

/// 군고구마 — 눈 내리는 겨울 저녁 골목의 군고구마 통. 상자에서 고구마를 꺼내 통에 넣고, 부채를 흔들어 불을 키우면
/// 껍질 빛이 짙어지며 김이 오른다. 다 익으면 집게로 꺼내 상에 올리고, 톡 치면 반으로 갈라져 노란 속이 김을 뿜는다.
/// 친구들이 후후 불어서 나눠 먹는다. 너무 오래 두어도 괜찮다(친구가 꺼내 준다). 손을 놓으면 고구마는 제 갈 곳으로 날아간다.
final class SweetPotatoPlay: ToyModel {
    private struct Spud { var seed: Double
        var st = 0, finger = -1                      // 0 상자, 1 손에 듦, 2 통으로, 3 굽는 중, 4 집게로 듦, 5 상으로, 6 상 위, 7 갈라져 후후, 8 먹는 중, 9 없음, 10 상자에 돋아남
        var x = 0.0, y = 0.0, fx = 0.0, fy = 0.0, t = 0.0, roast = 0.0, done = 0.0, wob = 9.0 }
    private var clock = Clock(), sparks = Sparks()
    private var pals = [QeFriend(.bear, hat: 2, tint: .coral, scarf: true), QeFriend(.fox, hat: 2, tint: .sage, scarf: true), QeFriend(.cat, hat: 2, tint: .plum, scarf: true)]
    private var W = 0.0, H = 0.0, started = false
    private var spuds: [Spud] = [], round = 0, winT = -1.0
    private var heat = 0.2, puffT = 0.0, crackle = 0.0, whoosh = 0.0, drumT = 9.0, idle = 0.0
    private var fan: (finger: Int?, x: QbSpring, y: QbSpring, a: QbSpring, flap: Double, last: CGPoint) = (nil, QbSpring(), QbSpring(), QbSpring(0.45), 0, .zero)

    private var u: Double { Qe.unit(W, H) }
    private var wide: Bool { Qg.wide(W, H) }
    private var pad: Bool { Qe.pad(W, H) }
    private var narrow: Bool { !wide && !pad }                             // 세로 전화기
    private var nPals: Int { pad || narrow ? 3 : 2 }
    private var gy: Double { H * (wide ? 0.56 : 0.5) }                    // 눈밭이 시작되는 높이
    private var dwm: Double { clamp(u * (wide ? 0.52 : 0.6), 190, 270) }                   // 군고구마 통
    private var dhm: Double { wide ? min(H * 0.6, dwm * 1.25) : dwm * 1.36 }
    private var dx: Double { wide ? W * 0.4 : W * 0.5 }
    private var dyb: Double { H * (wide ? 0.88 : 0.655) }
    private var pr: Double { clamp(u * 0.078, 27, 34) }                      // 고구마 반 길이
    private var front: Double { wide ? H * 0.93 : dyb + min(H * 0.3, 260) }
    private var rack: CGRect { CGRect(x: dx - dwm * 0.42, y: dyb - dhm * 0.87, width: dwm * 0.84, height: dhm * 0.3) }
    private var fire: CGPoint { CGPoint(x: dx, y: dyb - dhm * 0.22) }
    private var crate: CGRect {
        let w = min(W * (wide ? 0.24 : 0.38), 240), h = clamp(u * 0.2, 70, 110), cx = wide ? dx - dwm * 0.5 - w * 0.5 - 26 : dx - min(W * 0.27, 250)
        return CGRect(x: cx - w / 2, y: front - h, width: w, height: h)
    }
    private var table: CGRect {
        let w = min(W * (wide ? 0.32 : 0.48), 330), h = clamp(u * 0.13, 44, 70), cx = wide ? dx + dwm * 0.5 + w * 0.5 + 30 + fanR * 1.7 : dx + min(W * 0.24, 230)
        return CGRect(x: cx - w / 2, y: front - h, width: w, height: h)
    }
    private var k: Double { clamp(u * 0.085, 30, 42) }
    private func palAt(_ j: Int) -> (x: Double, y: Double) {
        let t = table
        if j == 2 { return narrow ? (max(k * 1.35, W * 0.16), dyb + k * 2.5) : (dx - dwm * 0.5 - k * 1.5, dyb + k * 0.5) }   // 세로 전화기: 통 앞 눈밭에서 불을 쬔다
        return (Double(t.minX) + Double(t.width) * (j == 0 ? 0.26 : 0.76), Double(t.minY) + k * 0.05)
    }
    private var fanR: Double { clamp(u * 0.09, 34, 48) }
    private var fanRest: CGPoint { CGPoint(x: dx + dwm * 0.5 + fanR * (wide ? 0.5 : 0.72), y: dyb - fanR * 1.5) }
    private func spot(_ i: Int, _ at: Int) -> CGPoint {                      // at: 0 상자, 1 통, 2 상
        let f = (Double(i) + 0.5) / 3
        switch at {
        case 0: let c = crate; return CGPoint(x: Double(c.minX) + Double(c.width) * (0.1 + f * 0.8), y: Double(c.minY) + pr * 0.1 + Double(i % 2) * 5)
        case 1: let r = rack; return CGPoint(x: Double(r.minX) + Double(r.width) * f, y: Double(r.maxY) - pr * 0.62 - 6)
        default: let t = table; return CGPoint(x: Double(t.minX) + Double(t.width) * f, y: Double(t.minY) - pr * 0.55)
        }
    }
    private func at(_ i: Int) -> CGPoint {
        let s = spuds[i]
        switch s.st { case 0, 10: return spot(i, 0); case 3: return spot(i, 1); case 6, 7, 8: return spot(i, 2); default: return CGPoint(x: s.x, y: s.y) }
    }
    private func fill() { spuds = (0..<3).map { _ in Spud(seed: Double.random(in: 0...1), st: 10) } }
    private func send(_ i: Int, _ st: Int) { let p = at(i); spuds[i].fx = Double(p.x); spuds[i].fy = Double(p.y); spuds[i].x = Double(p.x); spuds[i].y = Double(p.y); spuds[i].st = st; spuds[i].t = 0; spuds[i].finger = -1 }

    func tick(_ date: Date, _ size: CGSize) {
        W = Double(size.width); H = Double(size.height)
        if !started {
            started = true; fill(); for i in 0..<3 { spuds[i].st = 0 }
            fan.x.x = Double(fanRest.x); fan.y.x = Double(fanRest.y)
            if Qe.demo == 1 { spuds[0].st = 3; spuds[0].roast = 0.55; let p = spot(1, 1); spuds[1].st = 1; spuds[1].finger = -9; spuds[1].x = Double(p.x) - pr * 2.6; spuds[1].y = Double(p.y) + pr * 3.2
                fan.finger = -9; fan.last = CGPoint(x: Double(fire.x) + dwm * 0.34, y: Double(fire.y) + fanR * 1.0); heat = 0.95 }                    // (확인용) 넣고 부채질하는 중
            if Qe.demo == 2 { spuds[0].st = 6; spuds[0].roast = 1.2; spuds[2].st = 3; spuds[2].roast = 1.05; let p = spot(1, 1); spuds[1].st = 4; spuds[1].roast = 1.1; spuds[1].finger = -9; spuds[1].x = Double(p.x) + pr * 1.4; spuds[1].y = Double(p.y) - pr * 2.2; heat = 0.6 }   // (확인용) 집게로 꺼내는 중
            if Qe.demo == 3 { spuds[0].st = 9; spuds[1].st = 7; spuds[1].roast = 1.2; spuds[1].t = 0.5; spuds[2].st = 6; spuds[2].roast = 1.2; heat = 0.4 }                   // (확인용) 갈라서 후후
        }
        let dt = clock.step(date), T = clock.T; sparks.tick(dt)
        for j in 0..<3 { pals[j].tick(dt) }
        drumT += dt; idle += dt; whoosh += dt
        // 불: 부채질하면 커지고, 가만두면 잦아들지만 꺼지지는 않는다
        heat = max(0.16, heat - dt * 0.1)
        if Qe.demo == 1 { heat = 0.95; fan.flap += dt * 14 } else if Qe.demo > 1 { heat = max(heat, 0.5) }
        crackle -= dt
        if crackle <= 0 { crackle = Double.random(in: 0.25...0.7) / (0.4 + heat); S.crunch(0.05 + heat * 0.1)
            sparks.add(0, Double(fire.x) + Double.random(in: -20...20), Double(fire.y), vx: Double.random(in: -40...40), vy: -120 - heat * 120, life: 0.6, c: Color(hex: 0xfbd04a), size: 0.35) }
        puffT -= dt
        if puffT <= 0 { puffT = 0.55 - heat * 0.3; sparks.add(6, dx + dwm * 0.3, dyb - dhm * 1.28, vx: 14, vy: -40 - heat * 30, life: 1.6, size: 1 + heat * 0.6) }
        // 부채
        let to = fan.finger != nil ? CGPoint(x: Double(fan.last.x), y: Double(fan.last.y) - fanR * 1.2) : fanRest
        fan.x.step(Double(to.x), dt, k: 300, c: 26); fan.y.step(Double(to.y), dt, k: 300, c: 26)
        fan.a.step(fan.finger != nil ? clamp(fan.x.v / 1400, -0.6, 0.6) - 0.5 : 0.45, dt, k: 120, c: 10)
        for i in spuds.indices {
            spuds[i].wob += dt
            switch spuds[i].st {
            case 10: spuds[i].t += dt / 0.4; if spuds[i].t >= 1 + Double(i) * 0.3 { spuds[i].st = 0; spuds[i].wob = 0; S.pop() }
            case 2, 5:
                spuds[i].t += dt / 0.45
                let e = Qe.ease(spuds[i].t), q = spot(i, spuds[i].st == 2 ? 1 : 2)
                spuds[i].x = spuds[i].fx + (Double(q.x) - spuds[i].fx) * e; spuds[i].y = spuds[i].fy + (Double(q.y) - spuds[i].fy) * e - sin(e * .pi) * pr * 1.6
                if spuds[i].t >= 1 {
                    spuds[i].wob = 0
                    if spuds[i].st == 2 { spuds[i].st = 3; drumT = 0; S.knock(.iron, 0.35); S.wood(196, 0.4); Haptic.buzz(7); sparks.burst(Double(q.x), Double(q.y), n: 5, kind: 0, speed: 110, colors: [Color(hex: 0xfbd04a), .coral]) }
                    else { spuds[i].st = 6; spuds[i].t = 0; S.wood(PENTA[3], 0.5); Cheer.good(i); pals[0].cheer(); pals[1].cheer() }
                }
            case 3:
                let r0 = spuds[i].roast; spuds[i].roast += dt * (0.035 + heat * 0.3) * (r0 < 1 ? 1 : 0.15)
                if Double.random(in: 0...1) < dt * (0.6 + r0 * 2) { sparks.add(6, Double(at(i).x) + Double.random(in: -10...10), Double(at(i).y) - pr * 0.5, vy: -50, life: 0.9, size: 0.6 + min(1, r0) * 0.5) }
                if r0 < 1, spuds[i].roast >= 1 { spuds[i].wob = 0; S.bell(PENTA[7], 0.4); Haptic.buzz(8); pals[0].cheer(); let p = at(i); sparks.burst(Double(p.x), Double(p.y), n: 7, kind: 0, speed: 130, colors: [.white, Color(hex: 0xfbe07a)]) }
                if spuds[i].roast >= 1 { spuds[i].done += dt; if spuds[i].done > 7, Qe.demo == 0 { send(i, 5); pals[1].gasp(); S.click(true) } }     // 오래 두면 친구가 꺼내 준다
            case 6: spuds[i].t += dt
            case 7:                                                       // 후후 불기
                let t0 = spuds[i].t; spuds[i].t += dt
                if Qe.demo == 3 { spuds[i].t = min(spuds[i].t, 0.6) }
                for s in [0.1, 0.55, 1.0] where t0 < s && spuds[i].t >= s { S.squish(0.3); pals[0].gasp(); pals[1].gasp() }
                if spuds[i].t > 1.5 { spuds[i].st = 8; spuds[i].t = 0 }
            case 8:
                let t0 = spuds[i].t; spuds[i].t += dt
                for s in [0.4, 0.7, 1.0] where t0 < s && spuds[i].t >= s { S.crunch(0.6); Haptic.buzz(5) }
                if spuds[i].t > 1.3 {
                    spuds[i].st = 9; pals[0].cheer(); pals[1].cheer(); S.glass(PENTA[7], 0.5)
                    for j in 0..<2 { sparks.hearts(palAt(j).x, palAt(j).y - k * 3.3, n: 2) }
                    if spuds.allSatisfy({ $0.st == 9 }) { winT = 0; Cheer.win(&sparks, Double(table.midX), Double(table.minY) - k * 2); pals[2].cheer() }
                }
            default: break
            }
        }
        if winT >= 0 { winT += dt; if winT > 2.6 { winT = -1; round += 1; fill() } }
        // 친구들의 눈길
        let hot = spuds.firstIndex { $0.st == 7 || $0.st == 6 || $0.st == 4 || $0.st == 1 }
        for j in 0..<3 { let a = palAt(j), p = hot.map { at($0) } ?? (j == 2 ? fire : CGPoint(x: fan.x.x, y: fan.y.x)); pals[j].watch(Double(p.x), Double(p.y), from: a.x, a.y, k: k) }
        _ = T
    }

    // MARK: 그리기

    /// 고구마: roast 0(날것)…1(다 익음), open 0…1 갈라진 정도, eat 0…1 먹은 정도
    private func spud(_ ctx: GraphicsContext, _ x: Double, _ y: Double, _ r: Double, _ s: Spud, rot: Double = 0, open: Double = 0, eat: Double = 0, to: [CGPoint] = []) {
        let q = clamp(s.roast, 0, 1.3), hex = q < 1 ? Qb.mixHex(0xb8587e, 0x86503c, q) : Qb.mixHex(0x86503c, 0x6a4034, (q - 1) / 0.3), b = s.seed * 0.16
        var p = Path()
        p.move(to: CGPoint(x: -r, y: r * 0.04))
        p.addCurve(to: CGPoint(x: r, y: -r * 0.04), control1: CGPoint(x: -r * 0.75, y: -r * (0.7 + b)), control2: CGPoint(x: r * 0.6, y: -r * (0.72 - b)))
        p.addCurve(to: CGPoint(x: -r, y: r * 0.04), control1: CGPoint(x: r * 0.72, y: r * (0.66 + b)), control2: CGPoint(x: -r * 0.55, y: r * (0.7 - b)))
        for (i, sg) in [-1.0, 1.0].enumerated() where open == 0 ? sg < 0 : true {
            var g = ctx
            let e = Qe.ease(eat / 0.3), tx = to.count > i ? Double(to[i].x) : x, ty = to.count > i ? Double(to[i].y) : y
            g.translateBy(x: x + (tx - x) * e + sg * open * r * 0.3 * (1 - e), y: y + (ty - y) * e - open * r * 0.25 - sin(e * .pi) * r)
            g.rotate(by: .radians(rot + sg * open * 0.45)); g.scaleBy(x: 1 - 0.75 * max(0, eat - 0.3) / 0.7, y: 1 - 0.75 * max(0, eat - 0.3) / 0.7)
            g.volume(CGRect(x: -r, y: -r, width: r * 2, height: r * 2)) { l in
                var c = l
                if open > 0 { c.clip(to: Path(CGRect(x: sg < 0 ? -r * 1.2 : 0, y: -r, width: r * 1.2, height: r * 2))) }
                Qb.solid(c, p, hex)
                let d = Pen(g: c, k: r)
                for j in 0..<5 { let a = Qg.rnd(j + Int(s.seed * 20), 0.618) * 1.5 - 0.75, yy = Qg.rnd(j + Int(s.seed * 30), 0.37) * 0.6 - 0.3; d.e(a, yy, 0.07, 0.025, Qb.dark(hex, 0.3), a) }
                if q > 0.5 { for j in 0..<3 { d.e(Qg.rnd(j, s.seed + 0.3) * 1.3 - 0.65, Qg.rnd(j, s.seed + 0.6) * 0.5 - 0.2, 0.16, 0.09, Color(hex: 0x3a2620, opacity: 0.3 * min(1, (q - 0.5) * 2)), Double(j)) } }
                d.e(-0.3, -0.34, 0.34, 0.08, .white.opacity(0.22), -0.25)
                if open > 0 {                                             // 노란 속
                    let w = 0.16 + open * 0.24
                    Pen(g: l, k: r).e(0, 0.02, w + 0.05, 0.6, Qb.c(hex)); Pen(g: l, k: r).e(0, 0.02, w, 0.54, Color(hex: 0xf8c048)); Pen(g: l, k: r).e(-sg * w * 0.2, -0.04, w * 0.6, 0.36, Color(hex: 0xfde490))
                }
            }
        }
    }
    private func steam(_ ctx: GraphicsContext, _ x: Double, _ y: Double, _ h: Double, n: Int = 2) {
        let T = clock.T
        for j in 0..<n {
            let ox = (Double(j) - Double(n - 1) / 2) * h * 0.36, ph = T * 2.2 + Double(j) * 2
            var p = Path(); p.move(to: CGPoint(x: x + ox, y: y))
            p.addCurve(to: CGPoint(x: x + ox + sin(ph) * h * 0.1, y: y - h), control1: CGPoint(x: x + ox + h * 0.24 * sin(ph + 1), y: y - h * 0.35), control2: CGPoint(x: x + ox - h * 0.24 * sin(ph + 1), y: y - h * 0.7))
            ctx.stroke(p, with: .linearGradient(Gradient(colors: [.white.opacity(0.75), .white.opacity(0)]), startPoint: CGPoint(x: x, y: y), endPoint: CGPoint(x: x, y: y - h)), style: StrokeStyle(lineWidth: 5, lineCap: .round))
        }
    }

    private func drawAlley(_ ctx: GraphicsContext) {
        let T = clock.T, s = u, wall = clamp(s * 0.2, 70, 130)
        ctx.fill(Path(Qe.full(W, H)), with: .linearGradient(Gradient(colors: [Color(hex: 0x39427c), Color(hex: 0x7f79b4), Color(hex: 0xf0b7a8)]), startPoint: CGPoint(x: 0, y: -BLEED * 0.2), endPoint: CGPoint(x: 0, y: gy - wall)))
        for i in 0..<14 { ctx.fill(ellipsePath(Qg.rnd(i, 0.618) * W, Qg.rnd(i, 0.371) * (gy - wall) * 0.6, 1.8, 1.8), with: .color(.white.opacity(0.35 + 0.4 * abs(sin(T + Double(i)))))) }
        let m = ctx.pen(W * 0.16, max(H * 0.14, 70), k: clamp(s * 0.06, 22, 36)); m.e(0, 0, 1, 1, Color(hex: 0xfff3c4)); m.e(0.42, -0.2, 0.86, 0.86, Color(hex: 0x4a528c))
        // 먼 집들: 눈 덮인 지붕과 불 켜진 창
        var x = -BLEED * 0.2, i = 0
        while x < W + 60 {
            let w = s * (0.2 + Qg.rnd(i, 0.37) * 0.1), h = s * (0.16 + Qg.rnd(i, 0.73) * 0.16), top = gy - wall - h + 12, c = [0x565f94, 0x4c5488, 0x5f6aa0][i % 3]
            ctx.fill(Path(CGRect(x: x, y: top, width: w, height: h + 10)), with: .color(Color(hex: UInt32(c))))
            var roof = Path(); roof.move(to: CGPoint(x: x - 8, y: top + 4)); roof.addLine(to: CGPoint(x: x + w / 2, y: top - h * 0.36)); roof.addLine(to: CGPoint(x: x + w + 8, y: top + 4)); roof.closeSubpath()
            ctx.fill(roof, with: .color(Color(hex: UInt32(c)))); ctx.stroke(roof, with: .color(Color(hex: 0xeef3fa)), style: StrokeStyle(lineWidth: 9, lineCap: .round, lineJoin: .round))
            for j in 0..<2 { let wx = x + w * (0.26 + Double(j) * 0.48), wy = top + h * 0.42, on = (i + j) % 3 != 0
                if on { Qb.glow(ctx, wx, wy, w * 0.24, Color(hex: 0xffd98a), 0.4) }
                ctx.fill(Path(roundedRect: CGRect(x: wx - w * 0.09, y: wy - w * 0.1, width: w * 0.18, height: w * 0.2), cornerRadius: 3), with: .color(Color(hex: on ? 0xffd98a : 0x3a4278))) }
            x += w + s * 0.03; i += 1
        }
        // 골목 담
        ctx.fill(Path(CGRect(x: -BLEED, y: gy - wall, width: W + BLEED * 2, height: wall + 6)), with: .color(Color(hex: 0x8088b4)))
        var row = 0, by = gy - wall + 12
        while by < gy { var bx = -BLEED + Double(row % 2) * 30; while bx < W + BLEED { ctx.fill(Path(roundedRect: CGRect(x: bx, y: by, width: 52, height: wall * 0.2), cornerRadius: 4), with: .color(.white.opacity(Qg.rnd(Int(bx) / 60 + row * 7, 0.618) > 0.6 ? 0.1 : 0.04))); bx += 60 }; by += wall * 0.27; row += 1 }
        ctx.fill(Path(roundedRect: CGRect(x: -BLEED, y: gy - wall - 7, width: W + BLEED * 2, height: 14), cornerRadius: 7), with: .color(Color(hex: 0xf4f7fc)))
        // 가로등
        let lx = wide ? W * 0.2 : W * 0.88, lh = clamp(s * 0.62, 190, 340), ly = gy + 26
        Qb.glow(ctx, lx, ly - lh, s * 0.36, Color(hex: 0xffe9a8), 0.5)
        ctx.fill(Path(roundedRect: CGRect(x: lx - 4, y: ly - lh, width: 8, height: lh), cornerRadius: 4), with: .color(Color(hex: 0x3a4266)))
        ctx.fill(Path(roundedRect: CGRect(x: lx - 9, y: ly - 14, width: 18, height: 16), cornerRadius: 5), with: .color(Color(hex: 0x3a4266)))
        let lp = ctx.pen(lx, ly - lh, k: clamp(s * 0.05, 18, 28))
        lp.p([(-0.6, 0.1), (0.6, 0.1), (0.42, -1.0), (-0.42, -1.0)], Color(hex: 0xfff0b8)); lp.p([(-0.74, -1.0), (0.74, -1.0), (0, -1.5)], Color(hex: 0x3a4266)); lp.r(-0.7, 0.04, 1.4, 0.16, 0.08, Color(hex: 0x3a4266)); lp.e(0, -1.5, 0.5, 0.14, Color(hex: 0xf4f7fc))
        // 눈밭
        ctx.fill(Path(CGRect(x: -BLEED, y: gy, width: W + BLEED * 2, height: H - gy + BLEED)), with: .linearGradient(Gradient(colors: [Color(hex: 0xeef3fb), Color(hex: 0xd0daf0)]), startPoint: CGPoint(x: 0, y: gy), endPoint: CGPoint(x: 0, y: H)))
        for i in 0..<7 { ctx.fill(ellipsePath(Qg.rnd(i, 0.618) * (W + 100) - 50, gy + 20 + Qg.rnd(i, 0.371) * (H - gy), s * (0.2 + Qg.rnd(i, 0.27) * 0.14), s * 0.04), with: .color(i % 2 == 0 ? .white.opacity(0.6) : Color(hex: 0x8a96c8, opacity: 0.1))) }
        Qb.glow(ctx, dx, dyb, dwm * (1.0 + heat * 0.5), Color(hex: 0xffb060), 0.2 + heat * 0.25)
        if pad || wide { let sx = wide ? W * 0.06 : W * 0.1, sy = wide ? gy + 40 : H * 0.9; ctx.thing(.snowman, sx, sy, k: clamp(s * 0.07, 26, 40), t: T) }
        // 가로등 불빛이 눈 위에 떨어진 자리
        ctx.fill(ellipsePath(lx - s * 0.06, ly + s * 0.1, s * 0.34, s * 0.1), with: .radialGradient(Gradient(colors: [Color(hex: 0xffe9a8, opacity: 0.5), Color(hex: 0xffe9a8, opacity: 0)]), center: CGPoint(x: lx - s * 0.06, y: ly + s * 0.1), startRadius: 0, endRadius: s * 0.34))
        if narrow {                                                       // 세로 전화기: 통과 걸상 사이 눈밭에 발자국, 눈더미, 눈사람
            let mid = dyb + (front - dyb) * 0.4, cat = palAt(2), pc = Color(hex: 0x8a96c8, opacity: 0.45)
            for (mx, my, mr) in [(W * 0.52, dyb + k * 1.5, s * 0.2), (W * 0.9, mid + k * 1.0, s * 0.17), (W * 0.3, mid + k * 1.6, s * 0.15)] {
                ctx.fill(ellipsePath(mx, my + mr * 0.1, mr, mr * 0.2), with: .color(Color(hex: 0x8a96c8, opacity: 0.13))); ctx.fill(ellipsePath(mx, my, mr, mr * 0.19), with: .color(.white.opacity(0.75)))
            }
            Fx.prints(ctx, from: CGPoint(x: -8, y: cat.y + k * 0.9), to: CGPoint(x: cat.x - k * 0.5, y: cat.y + k * 0.25), step: 17, r: 4.5, c: pc)
            Fx.prints(ctx, from: CGPoint(x: Double(table.minX) + Double(table.width) * 0.3, y: Double(table.minY) - k * 2.5), to: CGPoint(x: dx + dwm * 0.08, y: dyb + k * 0.75), step: 24, r: 7, c: pc, bend: 9)
            ctx.thing(.snowman, W * 0.9, mid - k * 0.35, k: clamp(s * 0.085, 30, 40), t: T)
        }
        if pad { Qe.pine(ctx, W * 0.93, H * 0.9, 50, t: T, snow: true); Qe.pine(ctx, W * 0.07, gy + 30, 40, t: T, snow: true) }
    }

    private func drawDrum(_ ctx: GraphicsContext) {
        let T = clock.T, w = dwm, h = dhm, top = dyb - h, sq = Qe.squash(drumT, amp: 0.03), steel: UInt32 = 0x61768c, r = rack
        Qe.shadow(ctx, dx, dyb + 4, w * 0.62, o: 0.14)
        var g = ctx; g.translateBy(x: dx, y: dyb); g.scaleBy(x: 1 + sq, y: 1 - sq); g.translateBy(x: -dx, y: -dyb)
        // 연통
        let px = dx + w * 0.3
        g.volume(CGRect(x: px - 20, y: top - h * 0.3, width: 40, height: h * 0.3)) { l in
            Qe.solid(l, Path(roundedRect: CGRect(x: px - w * 0.065, y: top - h * 0.26, width: w * 0.13, height: h * 0.3), cornerRadius: 4), Qb.c(Qb.darkHex(steel, 0.15)), under: 0)
            Qe.solid(l, Path(roundedRect: CGRect(x: px - w * 0.1, y: top - h * 0.3, width: w * 0.2, height: h * 0.07), cornerRadius: 5), Qb.c(steel), under: 3)
        }
        g.volume(CGRect(x: dx - w / 2, y: top, width: w, height: h)) { l in
            for sg in [-1.0, 1.0] { l.fill(Path(roundedRect: CGRect(x: dx + sg * w * 0.34 - 9, y: dyb - 12, width: 18, height: 18), cornerRadius: 5), with: .color(Color(hex: 0x3a4658))) }
            Qe.solid(l, Path(roundedRect: CGRect(x: dx - w / 2, y: top, width: w, height: h - 6), cornerRadius: w * 0.13), Qb.c(steel), under: 8, shade: 0.2)
            l.fill(Path(roundedRect: CGRect(x: dx - w * 0.44, y: top + 8, width: w * 0.1, height: h - 30), cornerRadius: w * 0.05), with: .color(.white.opacity(0.13)))
            for f in [0.5, 0.93] { l.fill(Path(roundedRect: CGRect(x: dx - w / 2 - 3, y: top + h * f - 6, width: w + 6, height: 12), cornerRadius: 6), with: .color(Qb.lite(steel, 0.18))) }
            l.fill(Path(roundedRect: CGRect(x: dx - w * 0.52, y: top - 5, width: w * 1.04, height: 18), cornerRadius: 9), with: .color(Qb.lite(steel, 0.22)))
            l.fill(Path(roundedRect: CGRect(x: dx - w * 0.3, y: top - 13, width: w * 0.6, height: 12), cornerRadius: 6), with: .color(Color(hex: 0xf4f7fc)))    // 뚜껑에 쌓인 눈
        }
        // 고구마 굽는 칸
        let inner = Path(roundedRect: r, cornerRadius: 16)
        g.fill(Path(roundedRect: r.insetBy(dx: -6, dy: -6), cornerRadius: 21), with: .color(Qb.lite(steel, 0.3)))
        g.fill(inner, with: .linearGradient(Gradient(colors: [Qb.c(Qb.mixHex(0x3a2a34, 0x9a4a30, heat)), Qb.c(Qb.mixHex(0x5a3a34, 0xf28a3a, heat * 0.85))]), startPoint: CGPoint(x: 0, y: r.minY), endPoint: CGPoint(x: 0, y: r.maxY)))
        var c = g; c.clip(to: inner)
        Qb.glow(c, dx, Double(r.maxY) + Double(r.height) * 0.2, Double(r.width) * 0.62, Color(hex: 0xfbd04a), 0.3 + heat * 0.45)
        for i in spuds.indices where spuds[i].st == 3 {
            let p = spot(i, 1), s = spuds[i]
            spud(c, Double(p.x), Double(p.y) - abs(Qg.wob(s.wob, 5)), pr * 0.98, s, rot: Qg.wob(s.wob, 0.12) + (s.seed - 0.5) * 0.2)
            if s.roast >= 1 { steam(c, Double(p.x), Double(p.y) - pr * 0.5, pr * 1.3) }
        }
        c.fill(Path(CGRect(x: r.minX, y: r.maxY - 8, width: r.width, height: 5)), with: .color(Qb.c(0x2f3a4a)))
        for f in [0.0, 1.0 / 3, 2.0 / 3, 1.0] { c.fill(Path(CGRect(x: Double(r.minX) + Double(r.width) * f - 2, y: Double(r.maxY) - 8, width: 4, height: 8)), with: .color(Qb.c(0x2f3a4a))) }
        c.fill(Path(CGRect(x: r.minX, y: r.minY, width: r.width, height: 8)), with: .color(.black.opacity(0.2)))
        for i in spuds.indices where spuds[i].st == 3 && spuds[i].roast >= 1 { let p = spot(i, 1); Qg.twinkle(g, Double(p.x) + pr * 0.6, Double(p.y) - pr * 0.6, 9, .white, t: T); if spuds[i].done > 2.5 { Qe.glow(g, Double(p.x), Double(p.y), pr * 1.5, .white, t: T, o: 0.5) } }
        // 아궁이와 불
        let f = fire, fw = w * 0.25, fh = h * 0.17
        var door = Path(); door.move(to: CGPoint(x: Double(f.x) - fw, y: Double(f.y) + fh)); door.addLine(to: CGPoint(x: Double(f.x) - fw, y: Double(f.y) - fh * 0.2))
        door.addQuadCurve(to: CGPoint(x: Double(f.x) + fw, y: Double(f.y) - fh * 0.2), control: CGPoint(x: Double(f.x), y: Double(f.y) - fh * 2.0)); door.addLine(to: CGPoint(x: Double(f.x) + fw, y: Double(f.y) + fh)); door.closeSubpath()
        g.stroke(door, with: .color(Qb.lite(steel, 0.3)), style: StrokeStyle(lineWidth: 10, lineJoin: .round)); g.fill(door, with: .color(Color(hex: 0x3a2a34)))
        var fg = g; fg.clip(to: door)
        Qb.glow(fg, Double(f.x), Double(f.y) + fh, fw * 1.6, Color(hex: 0xf28a3a), 0.5 + heat * 0.4)
        for (j, ox) in [-0.5, 0.5, 0.0].enumerated() {
            let fl = fg.pen(Double(f.x) + ox * fw, Double(f.y) + fh + 2, k: fh * (0.7 + heat * 1.1) * (j == 2 ? 1 : 0.78)), a = sin(T * 9 + Double(j) * 2) * 0.14, b = sin(T * 7 + Double(j)) * 0.1
            fl.p([(-0.6, 0), (-0.66, -0.4), (-0.36, -0.75), (a * 2 - 0.22, -1.1 + b), (a * 2, -1.6 + a), (0.3, -0.9), (0.5 + b, -1.05), (0.64, -0.4), (0.6, 0)], Color(hex: 0xe8604a))
            fl.p([(-0.44, 0), (-0.4, -0.5), (a * 2, -1.2 + a), (0.4, -0.5), (0.44, 0)], Color(hex: 0xf28a3a)); fl.p([(-0.26, 0), (-0.2, -0.3), (a, -0.75), (0.2, -0.3), (0.26, 0)], Color(hex: 0xfbd04a))
        }
        Qb.glow(g, Double(f.x), Double(f.y), fw * (1.6 + heat), Color(hex: 0xffb060), 0.12 + heat * 0.3)
        if idle > 6, spuds.contains(where: { $0.st == 3 && $0.roast < 1 }), fan.finger == nil { Qe.glow(ctx, fan.x.x, fan.y.x, fanR * 1.7, .white, t: T, o: 0.6) }
    }

    private func drawFront(_ ctx: GraphicsContext) {
        let T = clock.T, cr = crate, tb = table
        // 상자: 뒤판, 고구마, 앞판
        Qe.shadow(ctx, Double(cr.midX), Double(cr.maxY) + 3, Double(cr.width) * 0.58, o: 0.1)
        ctx.fill(Path(roundedRect: cr.insetBy(dx: 5, dy: 0).offsetBy(dx: 0, dy: -8), cornerRadius: 6), with: .color(Color(hex: 0x9a744a)))
        for i in spuds.indices where spuds[i].st == 0 || spuds[i].st == 10 {
            let p = spot(i, 0), s = spuds[i], up = s.st == 10 ? Qg.pop(max(0, s.t - Double(i) * 0.3), 1) : 1
            if idle > 8, s.st == 0, i == spuds.firstIndex(where: { $0.st == 0 }) { Qe.glow(ctx, Double(p.x), Double(p.y) - pr * 0.4, pr * 1.5, .white, t: T, o: 0.6) }
            spud(ctx, Double(p.x), Double(p.y) + (1 - up) * pr * 2 - abs(Qg.wob(s.wob, 6)), pr, s, rot: -1.25 + Double(i) * 0.5 + Qg.wob(s.wob, 0.15))
        }
        ctx.volume(cr) { l in
            for j in 0..<3 { Qe.wood(l, CGRect(x: cr.minX, y: cr.minY + cr.height * (0.12 + Double(j) * 0.3), width: cr.width, height: cr.height * 0.26), radius: 5, .beech, under: 3) }
            for sg in [0.0, 1.0] { Qe.wood(l, CGRect(x: Double(cr.minX) + sg * (Double(cr.width) - 14), y: Double(cr.minY) + 2, width: 14, height: Double(cr.height) - 2), radius: 5, Color(hex: 0xc99a62), grain: false, under: 0) }
        }
        ctx.fill(Path(roundedRect: CGRect(x: cr.minX - 6, y: cr.maxY - 7, width: cr.width + 12, height: 16), cornerRadius: 8), with: .color(Color(hex: 0xf4f7fc)))
        // 친구들과 상
        for j in 0..<nPals {
            let a = palAt(j), blow = spuds.firstIndex { $0.st == 7 }, eat = spuds.firstIndex { $0.st == 8 }
            let lean = j == 2 ? 0.1 : blow != nil ? (j == 0 ? 0.14 : -0.14) : 0, up = eat != nil && j < 2 ? 2.3 : winT >= 0 ? 2.6 : 0.42
            pals[j].draw(ctx, a.x, a.y, k: k, armL: j == 2 ? 1.1 : j == 1 ? up : 0.42, armR: j == 2 ? 1.1 : j == 0 ? up : 0.42, lean: lean, feet: j == 2)
            if let b = blow, j < 2 {                                      // 후후 부는 입김
                let p = at(b), mx = a.x + (j == 0 ? 1 : -1) * k * 0.5, my = a.y - k * 1.72
                for q in 0..<3 { let f = (spuds[b].t * 1.6 + Double(q) * 0.33).truncatingRemainder(dividingBy: 1)
                    ctx.fill(ellipsePath(mx + (Double(p.x) - mx) * f, my + (Double(p.y) - pr * 0.6 - my) * f, 4 + f * 5, 3 + f * 3), with: .color(.white.opacity(0.7 * (1 - f)))) }
            }
        }
        Qe.shadow(ctx, Double(tb.midX), Double(tb.maxY) + 3, Double(tb.width) * 0.56, o: 0.1)
        ctx.volume(tb) { l in
            for sg in [0.08, 0.92] { l.fill(Path(roundedRect: CGRect(x: Double(tb.minX) + Double(tb.width) * sg - 7, y: Double(tb.minY) + 8, width: 14, height: Double(tb.height) - 8), cornerRadius: 5), with: .color(Color(hex: 0x9a744a))) }
            Qe.wood(l, CGRect(x: tb.minX, y: tb.minY, width: tb.width, height: tb.height * 0.42), radius: 9, .maple, under: 5)
        }
        ctx.fill(Path(roundedRect: CGRect(x: tb.minX + tb.width * 0.05, y: tb.minY - 5, width: tb.width * 0.9, height: 11), cornerRadius: 5.5), with: .color(Color(hex: 0xfbf3e2)))     // 종이 깔개
        for i in spuds.indices where (6...8).contains(spuds[i].st) {
            let p = spot(i, 2), s = spuds[i], x = Double(p.x), y = Double(p.y)
            if s.st == 6 {
                if s.t > 3 { Qe.glow(ctx, x, y, pr * 1.6, .white, t: T, o: 0.6) }
                spud(ctx, x, y - abs(Qg.wob(s.wob, 6)), pr, s, rot: Qg.wob(s.wob, 0.15)); steam(ctx, x, y - pr * 0.5, pr * 1.5)
            } else {
                let mouths = (0..<2).map { j in CGPoint(x: palAt(j).x, y: palAt(j).y - k * 1.75) }
                if s.st == 7 { Qb.glow(ctx, x, y - pr * 0.3, pr * 1.6, Color(hex: 0xfde490), 0.5) }
                spud(ctx, x, y, pr * 1.2, s, open: s.st == 7 ? Qe.back(s.t / 0.25) : 1, eat: s.st == 8 ? min(1, s.t / 1.3) : 0, to: mouths)
                if s.st == 7 { steam(ctx, x, y - pr * 0.9, pr * 2.2, n: 3) }
            }
        }
    }

    private func drawHands(_ ctx: GraphicsContext) {
        let T = clock.T
        for i in spuds.indices where [1, 2, 4, 5].contains(spuds[i].st) {
            let s = spuds[i], x = s.x, y = s.y, held = s.st == 1 || s.st == 4
            if s.st >= 4 {                                                // 집게
                for sg in [-1.0, 1.0] {
                    var arm = Path(); arm.move(to: CGPoint(x: x + pr * 1.8, y: y + pr * 2.5)); arm.addQuadCurve(to: CGPoint(x: x + sg * pr * 0.25, y: y + sg * pr * 0.66), control: CGPoint(x: x + pr * (1.0 + sg * 0.62), y: y + pr * (1.1 + sg * 0.62)))
                    ctx.stroke(arm.offsetBy(dx: 0, dy: 2.5), with: .color(.black.opacity(0.14)), style: StrokeStyle(lineWidth: 10, lineCap: .round))
                    ctx.stroke(arm, with: .color(Color(hex: 0xb4bece)), style: StrokeStyle(lineWidth: 10, lineCap: .round)); ctx.stroke(arm, with: .color(.white.opacity(0.45)), style: StrokeStyle(lineWidth: 3, lineCap: .round))
                }
                Qb.ball(ctx, x + pr * 1.8, y + pr * 2.5, 10, Qb.coral)
            }
            if held { Qe.shadow(ctx, x, y + pr * 1.5, pr * 0.8, o: 0.08) }
            spud(ctx, x, y, pr * (held ? 1.12 : 1), s, rot: held ? sin(T * 5) * 0.08 - 0.2 : s.t * 4)
            if s.roast >= 1 { steam(ctx, x, y - pr * 0.5, pr * 1.4) }
        }
        // 부채
        let x = fan.x.x, y = fan.y.x, r = fanR
        var g = ctx; g.translateBy(x: x, y: y); g.rotate(by: .radians(fan.a.x)); g.scaleBy(x: 1 - 0.3 * abs(sin(fan.flap)), y: 1)
        if fan.finger == nil { Qe.shadow(ctx, x + r * 0.5, y + r * 1.5, r * 0.8, o: 0.08) }
        g.volume(CGRect(x: -r, y: -r, width: r * 2, height: r * 3)) { l in
            Qe.wood(l, CGRect(x: -r * 0.11, y: r * 0.6, width: r * 0.22, height: r * 1.3), radius: r * 0.11, Color(hex: 0xc99a62), grain: false, under: 0)
            Qe.solid(l, ellipsePath(0, 0, r, r * 0.92), Color(hex: 0xfbf3e2), under: 5, shade: 0.1)
            let d = Pen(g: l, k: r)
            for a in [-0.7, -0.35, 0.0, 0.35, 0.7] { d.l([(0, 0.82), (sin(a) * 0.9, 0.82 - cos(a) * 1.6)], Color(hex: 0xc99a62, opacity: 0.35), 0.035) }
            d.e(0, -0.1, 0.42, 0.42, .coral); d.e(0, -0.1, 0.42, 0.21, .sky, 0); d.e(-0.21, -0.1, 0.21, 0.21, .coral); d.e(0.21, -0.1, 0.21, 0.21, .sky)
            l.stroke(ellipsePath(0, 0, r * 0.94, r * 0.86), with: .color(Color(hex: 0xe6cfa6)), lineWidth: 4)
        }
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        let T = clock.T
        drawAlley(ctx); drawDrum(ctx); drawFront(ctx); drawHands(ctx)
        for i in 0..<(pad ? 60 : 34) {                                    // 내리는 눈
            let f = Qg.rnd(i, 0.618), sp = 22 + Qg.rnd(i, 0.27) * 30, y = (Qg.rnd(i, 0.371) * (H + 60) + T * sp).truncatingRemainder(dividingBy: H + 60) - 30
            ctx.fill(ellipsePath(f * W + sin(T * 0.8 + Double(i)) * 14, y, 2 + f * 2, 2 + f * 2), with: .color(.white.opacity(0.85)))
        }
        sparks.draw(ctx)
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        let x = Double(p.x), y = Double(p.y)
        switch phase {
        case .began:
            idle = 0
            var best = -1, bd = max(46, pr * 1.6)
            for i in spuds.indices where [0, 3, 6, 7].contains(spuds[i].st) { let q = at(i), d = hypot(x - Double(q.x), y - Double(q.y)); if d < bd { bd = d; best = i } }
            if best >= 0 {
                let i = best
                switch spuds[i].st {
                case 0: spuds[i].st = 1; spuds[i].finger = id; spuds[i].x = x; spuds[i].y = y - pr * 1.1; S.pop(); S.knock(.cork, 0.4); Haptic.buzz(6)
                case 3:
                    if spuds[i].roast >= 1 { spuds[i].st = 4; spuds[i].finger = id; spuds[i].x = x; spuds[i].y = y - pr * 1.1; S.click(true); S.knock(.iron, 0.25); Haptic.buzz(7) }
                    else { spuds[i].wob = 0; heat = min(1, heat + 0.08); S.wood(PENTA[2], 0.3); Haptic.buzz(3); sparks.add(6, x, y - pr, vy: -60, life: 0.8) }     // 아직 덜 익었다
                case 6:                                                   // 톡, 반으로 갈라진다
                    spuds[i].st = 7; spuds[i].t = 0; S.pop(); S.drop(PENTA[6], 0.5); Haptic.buzz(10)
                    for _ in 0..<7 { sparks.add(6, x + Double.random(in: -14...14), Double(at(i).y) - pr * 0.4, vx: Double.random(in: -30...30), vy: -90, life: 1.1, size: 1.2) }
                default: sparks.hearts(x, y - pr, n: 1); S.pop()
                }
                return
            }
            for j in 0..<nPals where hypot(x - palAt(j).x, y - (palAt(j).y - k * 1.6)) < k * 1.5 { pals[j].cheer(); S.boing(PENTA[3 + j * 2], 0.4); Haptic.buzz(5); sparks.hearts(x, y - k, n: 2); return }
            if fan.finger == nil || fan.finger == -9 {
                fan.finger = id; fan.last = p
                if hypot(x - Double(fire.x), y - Double(fire.y)) < dwm * 0.4 { heat = min(1, heat + 0.14); S.squish(0.3) }                             // 불을 톡 쳐도 화르르
                else if abs(x - dx) < dwm * 0.5, y < dyb, y > dyb - dhm * 1.1 { drumT = 0; S.knock(.iron, 0.5); Haptic.buzz(6) }
                else { S.tick(1); Haptic.buzz(3) }
            } else { S.glass(PENTA[Int(x / 41) % 5 + 5], 0.2); Haptic.buzz(3); for j in 0..<4 { sparks.add(3, x, y, vx: Double(j) * 50 - 75, vy: -120, life: 0.6, c: .white, size: 0.8) } }
        case .moved:
            if let i = spuds.firstIndex(where: { $0.finger == id }) { spuds[i].x += (x - spuds[i].x) * 0.7; spuds[i].y += (y - pr * 1.1 - spuds[i].y) * 0.7; return }
            guard fan.finger == id else { return }
            let d = hypot(x - Double(fan.last.x), y - Double(fan.last.y)), far = hypot(fan.x.x - Double(fire.x), fan.y.x - Double(fire.y))
            fan.last = p; fan.flap += d * 0.045
            heat = min(1, heat + d / 900 * clamp(1.5 - far / (dwm * 1.3), 0.35, 1))                                                                     // 가까이서 부칠수록 잘 붙는다
            if d > 3, whoosh > 0.11 { whoosh = 0; S.squish(min(0.34, 0.1 + d / 80)); Haptic.buzz(2)
                sparks.add(6, fan.x.x, fan.y.x, vx: (Double(fire.x) - fan.x.x) * 1.4, vy: (Double(fire.y) - fan.y.x) * 1.4, life: 0.5, size: 0.5) }
        case .ended:
            if let i = spuds.firstIndex(where: { $0.finger == id }) { let hot = spuds[i].st == 4; send(i, hot ? 5 : 2); S.boing(PENTA[hot ? 6 : 4], 0.3) }
            if fan.finger == id { fan.finger = nil }
        }
    }
}

extension Play {
    static let sweetpotato = Play(id: "sweetpotato", name: "군고구마", hint: "고구마를 굽고 부채질해서 친구들과 나눠 먹어요.", make: { QeHost.make { SweetPotatoPlay() } }) { g, t in
        let d = g.pen(36, 86, k: 20), steel = Color(hex: 0x61768c)                         // 군고구마 통
        d.r(0.34, -3.3, 0.3, 0.7, 0.06, Color(hex: 0x4f6278)); d.r(-1.0, -2.7, 2.0, 2.7, 0.3, steel); d.r(-1.08, -2.8, 2.16, 0.3, 0.15, Color(hex: 0x8296aa))
        d.r(-0.76, -2.3, 1.52, 0.8, 0.2, Color(hex: 0x7a3a2e)); d.e(0, -1.84, 0.56, 0.26, Color(hex: 0x9a5a44), -0.1)
        d.dome(0, -0.2, 0.5, 0.9, Color(hex: 0x3a2a34)); let f = sin(t * 9) * 0.1
        d.p([(-0.36, -0.2), (-0.3, -0.6), (f, -1.0 + f), (0.3, -0.6), (0.36, -0.2)], Color(hex: 0xf28a3a)); d.p([(-0.18, -0.2), (f * 0.5, -0.66), (0.18, -0.2)], Color(hex: 0xfbd04a))
        for i in 0..<2 { let q = (t * 0.5 + Double(i) * 0.5).truncatingRemainder(dividingBy: 1); d.e(0.5 + q * 0.3, -3.4 - q * 0.7, 0.14 + q * 0.14, 0.14 + q * 0.14, .white.opacity(0.7 * (1 - q))) }
        let h = g.pen(78, 84, k: 13), o = 0.3 + abs(sin(t * 1.2)) * 0.3                    // 반으로 갈라 김 나는 군고구마
        for sg in [-1.0, 1.0] { let q = h.turned(sg * o, -0.6, sg * 0.45); q.e(sg * 0.5, 0, 0.75, 0.52, Color(hex: 0x86503c)); q.e(sg * 0.02, 0, 0.26, 0.46, Color(hex: 0xf8c048)) }
        for i in 0..<2 { let q = (t * 0.6 + Double(i) * 0.5).truncatingRemainder(dividingBy: 1); h.e(sin(q * 5 + Double(i)) * 0.2, -1.4 - q * 1.0, 0.16 + q * 0.1, 0.16 + q * 0.1, .white.opacity(0.8 * (1 - q))) }
    }
}
