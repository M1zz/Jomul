import SwiftUI

/// 색깔 섞기: 물감 단지 셋(빨강·노랑·파랑)에서 물감 방울을 끌어다 흰 그릇에 넣는다. 둘째 방울이 들어가면 빙글빙글 섞여
/// 진짜 섞은 색(주황·초록·보라, 셋 다면 갈색)이 되고 색 이름을 말해 준다. 그 색에 어울리는 하얀 그림이 나타나는데,
/// 누르면 그릇에 퐁당 담갔다 나와 색을 입고 살아난다. 그다음 그릇을 씻고 새로 섞는다.
final class ColorsPlay: ToyModel {
    private struct RGB {
        var r: Double, g: Double, b: Double
        var color: Color { Color(red: r, green: g, blue: b) }
        func mix(_ o: RGB, _ t: Double) -> RGB { RGB(r: r + (o.r - r) * t, g: g + (o.g - g) * t, b: b + (o.b - b) * t) }
    }
    private struct Drag { var pot: Int; var x: Double, y: Double; var sx: Double, sy: Double }
    private struct Fly { var pot: Int; var x: Double, y: Double; var t = 0.0 }

    private static let white = RGB(r: 0.98, g: 0.97, b: 0.94)
    private static let pots = [RGB(r: 0.91, g: 0.33, b: 0.27), RGB(r: 0.97, g: 0.8, b: 0.22), RGB(r: 0.28, g: 0.6, b: 0.88)]
    /// 섞인 색: 비트 1 빨강, 2 노랑, 4 파랑
    private static let mixes: [RGB] = [white, pots[0], pots[1], RGB(r: 0.96, g: 0.56, b: 0.2), pots[2], RGB(r: 0.6, g: 0.45, b: 0.82), RGB(r: 0.36, g: 0.74, b: 0.45), RGB(r: 0.6, g: 0.41, b: 0.26)]
    private static let names: [(ko: String, en: String)] = [("", ""), ("빨강", "red"), ("노랑", "yellow"), ("주황", "orange"), ("파랑", "blue"), ("보라", "purple"), ("초록", "green"), ("갈색", "brown")]
    /// 색마다 그림 둘
    private static let things: [[(ko: String, en: String)]] = [
        [], [("빨간 사과", "red apple"), ("빨간 하트", "red heart")], [("노란 오리", "yellow duck"), ("노란 별", "yellow star")],
        [("주황 귤", "orange tangerine"), ("주황 당근", "orange carrot")], [("파란 물고기", "blue fish"), ("파란 물방울", "blue raindrop")],
        [("보라 포도", "purple grapes"), ("보라 나비", "purple butterfly")], [("초록 나뭇잎", "green leaf"), ("초록 개구리", "green frog")],
        [("갈색 곰", "brown bear"), ("갈색 과자", "brown cookie")]]

    private var clock = Clock(), sparks = Sparks()
    private var W = 0.0, H = 0.0
    private var u: Double { min(W, H) }
    private var mask = 0, cur = ColorsPlay.white, spin = 0.0, spinV = 0.0
    private var streak: (c: RGB, t: Double)?
    private var drags: [Int: Drag] = [:], flies: [Fly] = []
    private var variant = 0, pop = 9.0, painted = false, paintT = -1.0, doneT = -1.0
    private var potWig = [9.0, 9.0, 9.0], hop = 9.0

    private var wide: Bool { W > H * 1.15 }
    private var bowl: CGPoint { wide ? CGPoint(x: W * 0.32, y: H * 0.44) : CGPoint(x: W * 0.5, y: H * 0.6) }
    private var br: Double { u * 0.2 }
    private var obj: CGPoint { wide ? CGPoint(x: W * 0.7, y: H * 0.42) : CGPoint(x: W * 0.5, y: H * 0.27) }
    private var ok: Double { u * 0.13 }
    private var pr: Double { clamp(u * 0.11, 36, 70) }
    private func pot(_ i: Int) -> CGPoint { CGPoint(x: W * (0.2 + 0.3 * Double(i)), y: H * 0.87) }
    private func dist(_ p: CGPoint, _ q: CGPoint) -> Double { hypot(Double(p.x - q.x), Double(p.y - q.y)) }

    /// 방울 하나가 그릇에 들어갔다
    private func add(_ i: Int) {
        guard !painted, paintT < 0 else { S.splash(0.4); return }       // 색을 입히는 동안에는 섞지 않는다
        let had = mask
        mask |= 1 << i
        streak = (Self.pots[i], 0); spinV = 10
        S.splash(0.5); S.drop(PENTA[2 + i * 2], 0.6); Haptic.buzz(7)
        for j in 0..<6 { let a = Double(j) / 6 * TAU; sparks.add(3, bowl.x, bowl.y, vx: cos(a) * 150, vy: sin(a) * 150 - 120, life: 0.7, c: Self.pots[i].color) }
        Say.it(ko: Self.names[mask].ko, en: Self.names[mask].en)
        if mask != had { variant = Int.random(in: 0..<2); pop = 0; if had != 0 { Cheer.good(mask) } }
    }

    func tick(_ date: Date, _ size: CGSize) {
        W = Double(size.width); H = Double(size.height)
        let dt = clock.step(date); sparks.tick(dt)
        pop += dt; hop += dt
        for i in 0..<3 { potWig[i] += dt }
        cur = cur.mix(Self.mixes[mask], min(1, dt * 2.5))
        spinV += (0.5 - spinV) * min(1, dt * 1.5); spin += spinV * dt
        if var s = streak { s.t += dt / 1.2; streak = s.t < 1 ? s : nil }
        for i in flies.indices { flies[i].t += dt / 0.3 }
        for f in flies where f.t >= 1 { add(f.pot) }
        flies.removeAll { $0.t >= 1 }
        if paintT >= 0 {                                                 // 그릇에 담갔다 나온다
            let was = paintT
            paintT += dt / 0.9
            if was < 0.5, paintT >= 0.5 { S.splash(0.8); for j in 0..<8 { sparks.add(3, bowl.x, bowl.y, vx: Double(j - 4) * 40, vy: -260, life: 0.8, c: cur.color) } }
            if paintT >= 1 {
                paintT = -1; painted = true; hop = 0; doneT = 0
                Cheer.win(&sparks, obj.x, obj.y)
                let n = Self.things[mask][variant]; Say.it(ko: n.ko, en: n.en)
            }
        }
        if doneT >= 0 {
            doneT += dt
            if doneT > 2.6 {                                             // 그릇을 씻는다
                doneT = -1; painted = false; mask = 0; spinV = 14; S.splash(1)
                for j in 0..<10 { sparks.add(2, bowl.x + Double(j - 5) * br * 0.15, bowl.y, vy: -70 - Double(j % 3) * 30, life: 1.2) }
            }
        }
    }

    /// 그림(가운데가 원점, 반지름 1쯤). mono면 모든 조각을 c 한 색으로(테두리·하얀 밑그림), 아니면 잎·부리는 제 색.
    private static func thing(_ d: Pen, _ id: Int, _ c: Color, mono: Bool, t: Double) {
        let x: (Color) -> Color = { mono ? c : $0 }
        let green = Color(hex: 0x5fbf7a), orange = Color(hex: 0xf28a3a)
        switch id {
        case 2: for s in [-1.0, 1.0] { d.e(s * 0.3, 0.05, 0.6, 0.75, c) }; d.l([(0, -0.6), (0.1, -1.0)], x(.walnut), 0.1); d.e(0.38, -0.9, 0.28, 0.13, x(green), -0.4)
        case 3: d.p([(-0.93, -0.12), (0.93, -0.12), (0, 0.95)], c); for s in [-1.0, 1.0] { d.e(s * 0.47, -0.3, 0.5, 0.5, c) }
        case 4: d.p([(0.7, 0.1), (1.12, -0.3), (0.9, 0.4)], c); d.e(0.1, 0.3, 0.8, 0.55, c); d.e(-0.45, -0.45, 0.42, 0.4, c); d.p([(-0.8, -0.52), (-1.2, -0.4), (-0.8, -0.28)], x(orange))
        case 5: d.star(0, 0, 1.0, c, sin(t * 1.5) * 0.08)
        case 6: d.e(0, 0.05, 0.85, 0.82, c); d.e(0.2, -0.85, 0.3, 0.13, x(green), -0.4)
        case 7: d.p([(-0.45, -0.5), (0.45, -0.5), (0, 1.05)], c); d.e(0, -0.5, 0.45, 0.2, c); for a in [-0.4, 0.0, 0.4] { d.e(a * 0.7, -0.9, 0.14, 0.36, x(green), a) }
        case 8: d.p([(0.5, 0), (1.1, -0.5), (1.1, 0.5)], c); d.e(-0.15, 0, 0.8, 0.55, c); d.p([(-0.2, -0.5), (0.2, -0.88), (0.3, -0.45)], c)
        case 9: d.p([(0, -1.0), (0.58, 0.05), (-0.58, 0.05)], c); d.e(0, 0.3, 0.65, 0.62, c)
        case 10:
            for q in [(-0.4, -0.4), (0.4, -0.4), (0.0, -0.4), (-0.2, 0.12), (0.2, 0.12), (0.0, 0.62)] { d.e(q.0, q.1, 0.36, 0.36, c) }
            d.l([(0, -0.7), (0.1, -1.05)], x(.walnut), 0.09)
        case 11:
            let f = mono ? 1.0 : 0.6 + abs(sin(t * 5)) * 0.4
            for s in [-1.0, 1.0] { d.e(s * 0.5 * f, -0.3, 0.48 * f, 0.55, c, s * 0.3); d.e(s * 0.4 * f, 0.45, 0.34 * f, 0.38, c, s * -0.3) }
            d.r(-0.08, -0.7, 0.16, 1.4, 0.08, x(.ink))
        case 12: d.e(0, 0, 0.55, 1.0, c, 0.6); d.l([(-0.5, 0.7), (0.5, -0.7)], x(Color(hex: 0x3f9a5c)), 0.06)
        case 13: d.e(0, 0.2, 0.9, 0.65, c); for s in [-1.0, 1.0] { d.e(s * 0.45, -0.45, 0.3, 0.3, c) }
        case 14: for s in [-1.0, 1.0] { d.e(s * 0.6, -0.65, 0.3, 0.3, c) }; d.e(0, 0, 0.9, 0.82, c); d.e(0, 0.25, 0.36, 0.28, x(Color(hex: 0xd9b68a))); d.e(0, 0.14, 0.09, 0.06, x(.ink))
        default: d.e(0, 0, 0.9, 0.9, c); for q in [(-0.4, -0.45), (0.45, -0.3), (-0.5, 0.35), (0.3, 0.5), (0.0, -0.62)] { d.e(q.0, q.1, 0.1, 0.1, x(.walnut)) }
        }
        guard !mono else { return }                                      // 색을 입으면 눈을 뜬다
        let f: [(Double, Double, Double, Double)] = [(0, 0, 0.25, 0.3), (0, -0.08, 0.28, 0.22), (-0.5, -0.5, 0, 9), (0, -0.08, 0.2, 0.15), (0, 0, 0.25, 0.3), (0, -0.15, 0.16, 0.1),
                                                     (-0.5, -0.1, 0, 9), (0, 0.25, 0.22, 0.5), (0, -0.4, 0.3, -0.12), (0, 9, 0, 9), (0, -0.05, 0.17, 0.2), (0, -0.47, 0.45, 0.2), (0, -0.15, 0.3, 0.46), (0, -0.1, 0.28, 0.25)]
        let q = f[id - 2]
        if q.1 < 5 { d.eyes(q.0, q.1, q.2, 0.085) }
        if q.3 < 5 { d.smile(0, q.3, 0.13) }
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        Backdrops.room(ctx, W, H, wall: 0xf4ecdc, floor: 0xe2c89c, floorY: wide ? 0.7 : 0.76)
        let T = clock.T, b = bowl, r = br
        Backdrops.shadow(ctx, b.x, b.y + r * 0.95, r * 1.05)
        ctx.volume(CGRect(x: b.x - r, y: b.y - r, width: r * 2, height: r * 2)) { l in     // 그릇(위에서 본 모습)
            l.fill(ellipsePath(b.x, b.y, r, r), with: .color(.white))
            l.fill(ellipsePath(b.x, b.y, r * 0.86, r * 0.86), with: .color(cur.color))
        }
        for j in 0..<3 {                                                 // 빙글 도는 결
            var p = Path()
            let a0 = spin + Double(j) * TAU / 3, rad = r * (0.3 + 0.17 * Double(j))
            p.addArc(center: b, radius: rad, startAngle: .radians(a0), endAngle: .radians(a0 + 1.5), clockwise: false)
            ctx.stroke(p, with: .color(.white.opacity(mask == 0 ? 0.0 : 0.28)), style: StrokeStyle(lineWidth: r * 0.07, lineCap: .round))
            if let s = streak {                                          // 방금 넣은 물감이 풀려 나간다
                var q = Path()
                q.addArc(center: b, radius: r * (0.15 + 0.5 * s.t) + Double(j) * r * 0.06, startAngle: .radians(a0 * 1.4), endAngle: .radians(a0 * 1.4 + 2.4), clockwise: false)
                ctx.stroke(q, with: .color(s.c.color.opacity(1 - s.t)), style: StrokeStyle(lineWidth: r * 0.2 * (1 - s.t), lineCap: .round))
            }
        }
        for i in 0..<3 {                                                 // 물감 단지
            let c = pot(i), w = potWig[i] < 0.4 ? sin(potWig[i] * 34) * 4 * (1 - potWig[i] / 0.4) : 0, q = pr
            ctx.volume(CGRect(x: c.x - q, y: c.y - q, width: q * 2, height: q * 2)) { l in
                l.fill(ellipsePath(c.x + w, c.y, q, q), with: .color(.maple))
                l.fill(ellipsePath(c.x + w, c.y, q * 0.8, q * 0.8), with: .color(Self.pots[i].color))
                l.fill(ellipsePath(c.x + w - q * 0.3, c.y - q * 0.35 + sin(T * 2 + Double(i)) * 2, q * 0.2, q * 0.1, -0.5), with: .color(.white.opacity(0.55)))
            }
        }
        if mask != 0 {                                                   // 색을 기다리는 그림
            let id = mask * 2 + variant, dip = paintT >= 0 ? sin(paintT * .pi) : 0
            let grow = min(1, pop / 0.25), jump = hop < 0.6 ? abs(sin(hop / 0.6 * TAU)) * ok * 0.3 : 0
            let x = obj.x + (b.x - obj.x) * dip, y = obj.y + (b.y - obj.y) * dip - jump + sin(T * 2) * 3
            let colored = painted || paintT >= 0.5, k = ok * grow * (1 - dip * 0.3)
            ctx.volume(CGRect(x: x - k, y: y - k, width: k * 2, height: k * 2)) { l in
                var g = l
                g.translateBy(x: x, y: y); g.rotate(by: .radians(painted ? sin(T * 4) * 0.08 : 0))
                Self.thing(Pen(g: g, k: k * 1.1), id, .ink, mono: true, t: T)
                Self.thing(Pen(g: g, k: k), id, colored ? cur.color : .white, mono: !colored, t: T)
            }
        }
        for f in flies { blob(ctx, f.pot, f.x + (b.x - f.x) * f.t, f.y + (b.y - f.y) * f.t - sin(f.t * .pi) * pr) }
        for d in drags.values { blob(ctx, d.pot, d.x, d.y - pr * 0.9) }   // 손가락 위로 살짝 들린다
        sparks.draw(ctx)
    }

    private func blob(_ ctx: GraphicsContext, _ i: Int, _ x: Double, _ y: Double) {
        let q = pr * 0.55, c = Self.pots[i].color
        ctx.fill(ellipsePath(x, y, q, q), with: .color(c)); ctx.fill(ellipsePath(x, y + q * 0.9, q * 0.4, q * 0.5), with: .color(c))
        ctx.fill(ellipsePath(x - q * 0.35, y - q * 0.35, q * 0.24, q * 0.14, -0.5), with: .color(.white.opacity(0.6)))
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        switch phase {
        case .began:
            for i in 0..<3 where dist(p, pot(i)) < pr * 1.35 {           // 단지에서 방울을 집는다
                potWig[i] = 0; S.squish(0.6); Haptic.buzz(5)
                if doneT < 0, paintT < 0 { drags[id] = Drag(pot: i, x: p.x, y: p.y, sx: p.x, sy: p.y) }
                return
            }
            if mask != 0, dist(p, obj) < max(56, ok * 1.5) {
                if painted || paintT >= 0 { hop = 0; S.pop(); sparks.hearts(obj.x, obj.y - ok) }
                else { paintT = 0; S.boing(PENTA[4], 0.5) }               // 퐁당 담근다
                Haptic.buzz(6); return
            }
            if dist(p, bowl) < br * 1.15 { spinV = 9; S.glass(PENTA[Int.random(in: 3...6)], 0.4); Haptic.buzz(4); return }
            S.tick(Int.random(in: 0...4)); sparks.add(0, p.x, p.y, vy: -90, life: 0.6, c: Self.pots[Int.random(in: 0..<3)].color)
        case .moved:
            if drags[id] != nil { drags[id]?.x = p.x; drags[id]?.y = p.y }
        case .ended:
            guard let d = drags.removeValue(forKey: id) else { return }
            let lifted = CGPoint(x: p.x, y: p.y - pr * 0.9)
            if dist(lifted, bowl) < br * 1.4 || dist(p, bowl) < br * 1.4 || hypot(p.x - d.sx, p.y - d.sy) < 16 {
                flies.append(Fly(pot: d.pot, x: p.x, y: p.y - pr * 0.9))   // 그릇 가까이 놓거나 톡 치면 그릇으로 날아간다
            } else { S.drop(PENTA[0], 0.4); for j in 0..<4 { sparks.add(3, p.x, p.y - pr * 0.9, vx: Double(j - 2) * 50, vy: -120, life: 0.6, c: Self.pots[d.pot].color) } }
        }
    }
}

extension Play {
    static let colors = Play(id: "colors", name: "색깔 섞기", hint: "물감을 그릇에 넣어 섞어요.", make: { ColorsPlay() }) { g, t in
        let d = g.pen(50, 85, k: 20)
        d.e(0, -1.6, 1.1, 1.1, .white); d.e(0, -1.6, 0.9, 0.9, Color(hex: 0xf28a3a))
        d.e(cos(t * 2) * 0.4, -1.6 + sin(t * 2) * 0.4, 0.3, 0.3, .coral); d.e(-cos(t * 2) * 0.4, -1.6 - sin(t * 2) * 0.4, 0.3, 0.3, .mustard)
        for (i, c) in [Color.coral, .mustard, .sky].enumerated() { d.e(Double(i - 1) * 1.1, -0.1, 0.42, 0.42, .maple); d.e(Double(i - 1) * 1.1, -0.1, 0.3, 0.3, c) }
    }
}
