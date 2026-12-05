import SwiftUI

/// 색깔 섞기: 미술 탁자 위 물감 병 셋(빨강·노랑·파랑)에서 물감 방울을 끌어다 흰 그릇에 넣는다. 둘째 방울이 들어가면 빙글빙글 섞여
/// 진짜 섞은 색(주황·초록·보라, 셋 다면 갈색)이 되고 색 이름을 말해 준다. 이젤 종이에 그 색에 어울리는 하얀 그림이 나타나는데,
/// 누르면 그릇에 퐁당 담갔다 나와 색을 입고 살아난다. 다 된 그림은 벽에 붙고, 그릇을 씻고 새로 섞는다.
final class ColorsPlay: ToyModel {
    private struct RGB {
        var r: Double, g: Double, b: Double
        var color: Color { Color(red: r, green: g, blue: b) }
        func mix(_ o: RGB, _ t: Double) -> RGB { RGB(r: r + (o.r - r) * t, g: g + (o.g - g) * t, b: b + (o.b - b) * t) }
        func dark(_ f: Double) -> Color { Color(red: r * f, green: g * f, blue: b * f) }
    }
    private struct Drag { var pot: Int; var x: Double, y: Double; var sx: Double, sy: Double; var vx = 0.0, vy = 0.0; var age = 0.0 }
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

    private var clock = Clock(), sparks = Sparks(), taps = QcTaps()
    private var W = 0.0, H = 0.0
    private var u: Double { Qc.unit(W, H) }
    private var mask = 0, cur = ColorsPlay.white, spin = 0.0, spinV = 0.0, blend = 1.0, ring = 9.0
    private var drags: [Int: Drag] = [:], flies: [Fly] = []
    private var variant = 0, pop = QcSpring(), painted = false, paintT = -1.0, doneT = -1.0, hangT = -1.0, hop = 9.0, poke = 9.0
    private var potPress = [QcSpring(1), QcSpring(1), QcSpring(1)], bowlPress = QcSpring(1)
    private var gallery: [(id: Int, c: RGB)?] = [(8, ColorsPlay.pots[2]), (5, ColorsPlay.pots[1]), nil, nil], slot = 2, pinned = [9.0, 9.0, 9.0, 9.0]

    private var cupW = 9.0, crayW = 9.0

    private var big: Bool { Qc.big(W, H) }
    private var wide: Bool { W > H * 1.15 }
    private var tableY: Double { wide ? H * (big ? 0.42 : 0.36) : obj.y + ok * 1.72 }   // 세로 화면에서는 이젤 발이 탁자에 닿게
    private var bowl: CGPoint { wide ? CGPoint(x: W * (big ? 0.37 : 0.3), y: H * (big ? 0.64 : 0.5)) : CGPoint(x: W * 0.5, y: H * (big ? 0.6 : 0.64)) }
    private var br: Double { u * (wide && !big ? 0.21 : 0.24) }
    private var obj: CGPoint { wide ? CGPoint(x: W * 0.74, y: H * (big ? 0.36 : 0.47)) : CGPoint(x: W * 0.5, y: H * (big ? 0.25 : 0.27)) }
    private var ok: Double { wide && !big ? u * 0.17 : u * 0.145 }
    private var pr: Double { clamp(u * 0.115, 38, 70) }
    private func pot(_ i: Int) -> CGPoint {
        if wide { return CGPoint(x: bowl.x + Double(i - 1) * min(W * 0.2, pr * 3.3), y: H * (big ? 0.87 : 0.86)) }
        return CGPoint(x: W * 0.5 + Double(i - 1) * min(W * 0.3, pr * 3.3), y: H * (big ? 0.83 : 0.9))
    }
    private func wallSlot(_ i: Int) -> CGPoint {
        if big { return wide ? CGPoint(x: W * (0.07 + 0.095 * Double(i)), y: H * 0.27) : CGPoint(x: W * (i % 2 == 0 ? 0.1 : 0.26), y: H * (i < 2 ? 0.2 : 0.32)) }
        return wide ? CGPoint(x: W * (0.09 + 0.155 * Double(i)), y: H * 0.2) : CGPoint(x: W * (i % 2 == 0 ? 0.13 : 0.87), y: H * (i < 2 ? 0.2 : 0.345))
    }
    private var slotK: Double { wide && !big ? min(W * 0.05, H * 0.085) : (big ? 50 : u * 0.075) }
    private var cupAt: CGPoint { CGPoint(x: bowl.x - br * 2.35, y: bowl.y - br * 0.1) }
    private var crayAt: CGPoint { CGPoint(x: bowl.x + br * (wide ? 1.9 : 2.3), y: bowl.y + br * (wide ? 0.9 : 0.5)) }
    private func dist(_ p: CGPoint, _ q: CGPoint) -> Double { hypot(Double(p.x - q.x), Double(p.y - q.y)) }

    /// 방울 하나가 그릇에 들어갔다
    private func add(_ i: Int) {
        guard !painted, paintT < 0, hangT < 0 else { S.splash(0.4); return }   // 색을 입히는 동안에는 섞지 않는다
        let had = mask
        mask |= 1 << i
        spinV = 11; blend = 0; ring = 0; bowlPress.x = 0.94
        S.splash(0.5); S.drop(PENTA[2 + i * 2], 0.6); Haptic.buzz(7)
        for j in 0..<7 { let a = Double(j) / 7 * TAU; sparks.add(3, bowl.x, bowl.y, vx: cos(a) * 150, vy: sin(a) * 90 - 170, life: 0.7, c: Self.pots[i].color) }
        Say.it(ko: Self.names[mask].ko, en: Self.names[mask].en)
        if mask != had { variant = Int.random(in: 0..<2); pop = QcSpring(0); if had != 0 { Cheer.good(mask) } }
    }

    func tick(_ date: Date, _ size: CGSize) {
        let first = W == 0
        W = Double(size.width); H = Double(size.height)
        if first, Qc.demo > 0 { mask = 3; cur = Self.mixes[3]; pop.x = 1; variant = 1; if Qc.demo == 2 { painted = true; doneT = -99 }; if Qc.demo == 3 { blend = 0.2; mask = 5 } }   // (확인용)
        let dt = clock.step(date); sparks.tick(dt); taps.tick(dt)
        hop += dt; ring += dt; poke += dt; cupW += dt; crayW += dt
        if Qc.demo == 3 { blend = 0.25 } else { blend = min(1, blend + dt / 1.5) }
        for i in 0..<3 { potPress[i].step(1, dt, k: 380, c: 13) }
        for i in 0..<4 { pinned[i] += dt }
        bowlPress.step(1, dt, k: 300, c: 12)
        if mask != 0 { pop.step(1, dt, k: 210, c: 13) }
        cur = cur.mix(Self.mixes[mask], min(1, dt * 2.2))
        spinV += (0.5 - spinV) * min(1, dt * 1.5); spin += spinV * dt
        for k in Array(drags.keys) { drags[k]?.age += dt; drags[k]?.vx *= 1 - min(1, dt * 8); drags[k]?.vy *= 1 - min(1, dt * 8) }
        for i in flies.indices { flies[i].t += dt / 0.34 }
        for f in flies where f.t >= 1 { add(f.pot) }
        flies.removeAll { $0.t >= 1 }
        if paintT >= 0 {                                                 // 그릇에 담갔다 나온다
            let was = paintT
            paintT += dt / 1.0
            if was < 0.5, paintT >= 0.5 { S.splash(0.8); ring = 0; bowlPress.x = 0.92; for j in 0..<9 { sparks.add(3, bowl.x, bowl.y, vx: Double(j - 4) * 45, vy: -280, life: 0.8, c: cur.color) } }
            if paintT >= 1 {
                paintT = -1; painted = true; hop = 0; doneT = 0
                Cheer.win(&sparks, obj.x, obj.y)
                let n = Self.things[mask][variant]; Say.it(ko: n.ko, en: n.en)
            }
        }
        if doneT >= 0 {
            doneT += dt
            if doneT > 2.6 { doneT = -1; hangT = 0; S.boing(PENTA[6], 0.4) }   // 벽으로 날아가 붙는다
        }
        if hangT >= 0 {
            hangT += dt / 0.6
            if hangT >= 1 {                                              // 붙었다. 그릇을 씻는다
                hangT = -1; gallery[slot] = (mask * 2 + variant, Self.mixes[mask]); pinned[slot] = 0; slot = (slot + 1) % 4
                painted = false; mask = 0; spinV = 14; blend = 1; S.pop(); S.splash(1); Haptic.buzz(6)
                for j in 0..<10 { sparks.add(2, bowl.x + Double(j - 5) * br * 0.15, bowl.y, vy: -70 - Double(j % 3) * 30, life: 1.2) }
            }
        }
    }

    /// 그림(가운데가 원점, 반지름 1쯤). mono면 모든 조각을 c 한 색으로(테두리·하얀 밑그림), 아니면 잎·부리는 제 색.
    private static func thing(_ d: Pen, _ id: Int, _ c: Color, mono: Bool, t: Double, shut: Bool = false) {
        let x: (Color) -> Color = { mono ? c : $0 }
        let green = Color(hex: 0x5fbf7a), orange = Color(hex: 0xf28a3a), hi = Color.white.opacity(mono ? 0 : 0.28)
        switch id {
        case 2: for s in [-1.0, 1.0] { d.e(s * 0.3, 0.05, 0.6, 0.75, c) }; d.l([(0, -0.6), (0.1, -1.0)], x(.walnut), 0.1); d.e(0.38, -0.9, 0.28, 0.13, x(green), -0.4); d.e(-0.5, -0.3, 0.16, 0.24, hi, 0.4)
        case 3: d.p([(-0.93, -0.12), (0.93, -0.12), (0, 0.95)], c); for s in [-1.0, 1.0] { d.e(s * 0.47, -0.3, 0.5, 0.5, c) }; d.e(-0.55, -0.45, 0.16, 0.2, hi, 0.5)
        case 4: d.p([(0.7, 0.1), (1.12, -0.3), (0.9, 0.4)], c); d.e(0.1, 0.3, 0.8, 0.55, c); d.e(-0.45, -0.45, 0.42, 0.4, c); d.p([(-0.8, -0.52), (-1.2, -0.4), (-0.8, -0.28)], x(orange)); d.e(0.25, 0.3, 0.36, 0.22, hi, -0.3)
        case 5: d.star(0, 0, 1.0, c, sin(t * 1.5) * 0.08)
        case 6: d.e(0, 0.05, 0.85, 0.82, c); d.e(0.2, -0.85, 0.3, 0.13, x(green), -0.4); d.e(-0.42, -0.35, 0.18, 0.26, hi, 0.5)
        case 7: d.p([(-0.45, -0.5), (0.45, -0.5), (0, 1.05)], c); d.e(0, -0.5, 0.45, 0.2, c); for a in [-0.4, 0.0, 0.4] { d.e(a * 0.7, -0.9, 0.14, 0.36, x(green), a) }
        case 8: d.p([(0.5, 0), (1.1, -0.5), (1.1, 0.5)], c); d.e(-0.15, 0, 0.8, 0.55, c); d.p([(-0.2, -0.5), (0.2, -0.88), (0.3, -0.45)], c); d.e(-0.1, -0.22, 0.4, 0.14, hi, -0.1)
        case 9: d.p([(0, -1.0), (0.58, 0.05), (-0.58, 0.05)], c); d.e(0, 0.3, 0.65, 0.62, c); d.e(-0.3, 0.15, 0.13, 0.22, hi, 0.4)
        case 10:
            for q in [(-0.4, -0.4), (0.4, -0.4), (0.0, -0.4), (-0.2, 0.12), (0.2, 0.12), (0.0, 0.62)] { d.e(q.0, q.1, 0.36, 0.36, c); d.e(q.0 - 0.12, q.1 - 0.14, 0.1, 0.08, hi) }
            d.l([(0, -0.7), (0.1, -1.05)], x(.walnut), 0.09)
        case 11:
            let f = mono ? 1.0 : 0.6 + abs(sin(t * 5)) * 0.4
            for s in [-1.0, 1.0] { d.e(s * 0.5 * f, -0.3, 0.48 * f, 0.55, c, s * 0.3); d.e(s * 0.4 * f, 0.45, 0.34 * f, 0.38, c, s * -0.3); d.e(s * 0.5 * f, -0.3, 0.16 * f, 0.2, hi) }
            d.r(-0.08, -0.7, 0.16, 1.4, 0.08, x(.ink))
        case 12: d.e(0, 0, 0.55, 1.0, c, 0.6); d.l([(-0.5, 0.7), (0.5, -0.7)], x(Color(hex: 0x3f9a5c)), 0.06)
        case 13: d.e(0, 0.2, 0.9, 0.65, c); for s in [-1.0, 1.0] { d.e(s * 0.45, -0.45, 0.3, 0.3, c); if !mono { d.e(s * 0.45, -0.47, 0.19, 0.19, .white) } }
        case 14: for s in [-1.0, 1.0] { d.e(s * 0.6, -0.65, 0.3, 0.3, c) }; d.e(0, 0, 0.9, 0.82, c); d.e(0, 0.25, 0.36, 0.28, x(Color(hex: 0xd9b68a))); d.e(0, 0.14, 0.09, 0.06, x(.ink))
        default: d.e(0, 0, 0.9, 0.9, c); for q in [(-0.4, -0.45), (0.45, -0.3), (-0.5, 0.35), (0.3, 0.5), (0.0, -0.62)] { d.e(q.0, q.1, 0.1, 0.1, x(.walnut)) }
        }
        guard !mono else { return }                                      // 색을 입으면 눈을 뜬다
        let f: [(Double, Double, Double, Double)] = [(0, 0, 0.25, 0.3), (0, -0.08, 0.28, 0.22), (-0.5, -0.5, 0, 9), (0, -0.08, 0.2, 0.15), (0, 0, 0.25, 0.3), (0, -0.15, 0.16, 0.1),
                                                     (-0.5, -0.1, 0, 9), (0, 0.25, 0.22, 0.5), (0, -0.4, 0.3, -0.12), (0, 9, 0, 9), (0, -0.05, 0.17, 0.2), (0, -0.47, 0.45, 0.2), (0, -0.15, 0.3, 0.46), (0, -0.1, 0.28, 0.25)]
        let q = f[id - 2]
        if q.1 < 5 { if q.2 == 0 { d.e(q.0, q.1, 0.085, shut ? 0.02 : 0.1, .ink); if !shut { d.e(q.0 - 0.03, q.1 - 0.04, 0.03, 0.03, .white) } } else { Qc.eyes(d, q.0, q.1, q.2, 0.085, shut: shut) } }
        if q.3 < 5 { d.smile(0, q.3, 0.13) }
    }

    /// 벽·창·탁자
    private func setting(_ ctx: GraphicsContext, _ T: Double) {
        let ty = tableY
        ctx.fill(Path(CGRect(x: -BLEED, y: -BLEED, width: W + BLEED * 2, height: ty + BLEED)), with: .linearGradient(Gradient(colors: [Color(hex: 0xf7efdf), Color(hex: 0xf1e6d0)]), startPoint: CGPoint(x: 0, y: 0), endPoint: CGPoint(x: 0, y: ty)))
        let step = max(40, u * 0.13)                                     // 벽: 물감 튄 점무늬
        let dots: [UInt32] = [0xf6c9c0, 0xfbe7a6, 0xbfe0f2, 0xc4ead8]
        var row = 0, y = ty - step * 0.7
        while y > -BLEED {
            var x = -BLEED - (-BLEED).truncatingRemainder(dividingBy: step) + (row % 2 == 0 ? 0 : step / 2), n = row
            while x < W + BLEED { ctx.fill(ellipsePath(x, y, step * 0.07, step * 0.07), with: .color(Color(hex: dots[((n % 4) + 4) % 4], opacity: 0.75))); x += step; n += 1 }
            y -= step * 0.62; row += 1
        }
        if big {                                                         // 넓은 벽에는 창문
            let ww = 170.0, wx = wide ? W * 0.5 : W * 0.8
            Qc.window(ctx, CGRect(x: wx - ww / 2, y: H * 0.155, width: ww, height: ww * 1.1), t: T, curtain: 0xf6c9a8)
        }
        // 탁자 윗면(뒤쪽 모서리가 살짝 밝다)과 그 위의 종이 깔개
        ctx.fill(Path(CGRect(x: -BLEED, y: ty - 6, width: W + BLEED * 2, height: 10)), with: .color(Color(hex: 0x2f3b55, opacity: 0.08)))
        ctx.fill(Path(CGRect(x: -BLEED, y: ty, width: W + BLEED * 2, height: H - ty + BLEED)), with: .linearGradient(Gradient(colors: [Color(hex: 0xe6c9a0), Color(hex: 0xddb987)]), startPoint: CGPoint(x: 0, y: ty), endPoint: CGPoint(x: 0, y: H)))
        var tg = ctx; tg.clip(to: Path(CGRect(x: -BLEED, y: ty, width: W + BLEED * 2, height: H - ty + BLEED)))
        var py = ty, ph = (H - ty) * 0.16, j = 0
        while py < H + BLEED {                                           // 가로 판자
            tg.fill(Path(CGRect(x: -BLEED, y: py, width: W + BLEED * 2, height: 2.5)), with: .color(Color(hex: 0xb58a58, opacity: 0.45)))
            Qc.grain(tg, CGRect(x: -BLEED, y: py, width: W + BLEED * 2, height: ph), n: 2, seed: j, o: 0.07)
            py += ph; ph *= 1.22; j += 1
        }
        ctx.fill(Path(CGRect(x: -BLEED, y: ty, width: W + BLEED * 2, height: 5)), with: .color(.white.opacity(0.4)))
        let b = bowl, r = br
        let mat = Qc.rrect(b.x - r * 1.75, b.y - r * 1.0, r * 3.5, r * 2.15, r * 0.12)   // 그릇 밑 종이
        var mg = ctx; mg.translateBy(x: b.x, y: b.y); mg.rotate(by: .radians(-0.03)); mg.translateBy(x: -b.x, y: -b.y)
        mg.fill(mat.offsetBy(dx: 2, dy: 4), with: .color(Color(hex: 0x2f3b55, opacity: 0.1)))
        mg.fill(mat, with: .color(Color(hex: 0xfbf6ea)))
        let splat: [(Double, Double, Double, Int)] = [(-1.45, -0.6, 0.11, 0), (-1.25, 0.72, 0.15, 2), (1.4, -0.55, 0.14, 1), (1.3, 0.75, 0.09, 0), (-1.52, 0.1, 0.07, 1), (1.55, 0.2, 0.08, 2), (0.6, 0.98, 0.07, 1), (-0.5, -0.86, 0.06, 2)]
        for s in splat {                                                 // 말라붙은 물감 자국
            let c = Self.pots[s.3].color.opacity(0.55)
            mg.fill(ellipsePath(b.x + s.0 * r, b.y + s.1 * r, s.2 * r, s.2 * r * 0.8), with: .color(c))
            mg.fill(ellipsePath(b.x + (s.0 + s.2 * 1.3) * r, b.y + (s.1 - s.2 * 0.7) * r, s.2 * r * 0.35, s.2 * r * 0.3), with: .color(c))
        }
    }

    /// 벽 위쪽 줄에 걸린 색 견본(빨강·주황·노랑·초록·파랑·보라): 지금 그릇의 색이면 흔들린다
    private func drawSwatches(_ ctx: GraphicsContext, _ T: Double) {
        guard !wide || big else { return }                              // 낮은 화면에서는 벽이 좁아 그림만 붙인다
        let y0 = H * (big ? 0.06 : 0.04), n = 6, sag = big ? 12.0 : 14.0, order = [1, 3, 2, 6, 4, 5]
        let x0 = wide && !big ? W * 0.04 : -10.0, x1 = wide && !big ? W * 0.56 : W + 10
        func at(_ f: Double) -> CGPoint { CGPoint(x: x0 + (x1 - x0) * f, y: y0 + sin(f * .pi) * sag) }
        var line = Path(); line.move(to: at(0)); for i in 1...24 { line.addLine(to: at(Double(i) / 24)) }
        ctx.stroke(line, with: .color(Color(hex: 0x8a6a4a)), style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
        let w = min((x1 - x0) / Double(n) * 0.52, 58)
        for i in 0..<n {
            let p = at((Double(i) + 0.5) / Double(n)), m = order[i], hot = m == mask
            var g = ctx; g.translateBy(x: p.x, y: p.y); g.rotate(by: .radians(sin(T * 1.3 + Double(i)) * 0.04 + (hot ? sin(T * 7) * 0.1 : 0)))
            g.fill(Qc.rrect(-w / 2 + 2, 5, w, w * 1.05, 5), with: .color(Color(hex: 0x2f3b55, opacity: 0.1)))
            g.fill(Qc.rrect(-w / 2, 2, w, w * 1.05, 5), with: .color(Color(hex: 0xfffdf6)))
            g.fill(Qc.rrect(-w * 0.38, w * 0.16, w * 0.76, w * 0.76, w * 0.2), with: .color(Self.mixes[m].color))
            g.fill(Qc.rrect(-w * 0.38, w * 0.16, w * 0.76, w * 0.26, w * 0.2), with: .color(.white.opacity(0.2)))
            g.fill(Qc.rrect(-4, -5, 8, 14, 2.5), with: .color(Color(hex: 0xc99a62)))
        }
    }

    /// 넓은 탁자의 소품: 붓 꽂힌 물컵과 크레용
    private func drawExtras(_ ctx: GraphicsContext, _ T: Double) {
        guard big else { return }
        let c = cupAt, k = 46.0, w = Qc.wobble(cupW, dur: 0.6, freq: 20)
        Qc.contact(ctx, c.x, c.y + k * 0.04, k * 1.1, 0.22)
        ctx.volume(CGRect(x: c.x - k, y: c.y - k * 3, width: k * 2, height: k * 3)) { l in
            let d = Pen(g: { var q = l; q.translateBy(x: c.x, y: c.y); return q }(), k: k)
            for (i, a) in [-0.34, 0.08, 0.4].enumerated() {              // 붓 세 자루
                let b = d.turned(0, -0.5, a + w * 0.25 * Double(i - 1) + w * 0.1)
                b.r(-0.07, -1.9, 0.14, 1.6, 0.06, Color(hex: 0xe6c79c)); b.r(-0.09, -2.05, 0.18, 0.22, 0.03, Color(hex: 0x9aa3ab))
                b.p([(-0.11, -2.03), (0.11, -2.03), (0.02, -2.5)], Self.pots[i].color)
            }
            d.r(-0.62, -1.2, 1.24, 1.2, 0.16, Color(hex: 0xcfe6ee)); d.r(0.25, -1.2, 0.37, 1.2, 0.16, Color(hex: 0xb9d6e0))
            d.r(-0.54, -0.8, 1.08, 0.72, 0.12, Color(hex: 0x9fcfe6, opacity: 0.8)); d.e(0, -1.2, 0.62, 0.2, Color(hex: 0xe6f3f7)); d.r(-0.46, -1.0, 0.1, 0.7, 0.05, .white.opacity(0.5))
        }
        let q = crayAt, cw = Qc.wobble(crayW, dur: 0.5, freq: 22)
        for (i, col) in [Color.coral, .mustard, .sage, .sky, .plum].enumerated() {
            var g = ctx; g.translateBy(x: q.x + Double(i) * 17 - 30, y: q.y + Double(i % 2) * 9 - Double(i) * 3); g.rotate(by: .radians(-0.5 + Double(i) * 0.22 + cw * 0.3 * Double(i % 2 == 0 ? 1 : -1)))
            g.fill(Qc.rrect(-7 + 2, -34 + 3, 14, 68, 5), with: .color(Color(hex: 0x2f3b55, opacity: 0.12)))
            g.fill(Qc.rrect(-7, -34, 14, 68, 5), with: .color(col)); g.fill(Qc.rrect(-7, -12, 14, 26, 1), with: .color(.white.opacity(0.3)))
            var tip = Path(); tip.move(to: CGPoint(x: -6, y: -33)); tip.addLine(to: CGPoint(x: 0, y: -46)); tip.addLine(to: CGPoint(x: 6, y: -33)); tip.closeSubpath()
            g.fill(tip, with: .color(col))
        }
    }

    /// 벽에 붙인 그림들
    private func drawGallery(_ ctx: GraphicsContext, _ T: Double) {
        for i in 0..<4 {
            guard let it = gallery[i] else { continue }
            let p = wallSlot(i), k = slotK, drop = Qc.wobble(pinned[i], dur: 0.7, freq: 16)
            var g = ctx; g.translateBy(x: p.x, y: p.y - k * 1.3); g.rotate(by: .radians([-0.06, 0.05, 0.04, -0.05][i] + drop * 0.25 + sin(T * 0.8 + Double(i)) * 0.008)); g.translateBy(x: 0, y: k * 1.3)
            g.fill(Qc.rrect(-k * 1.2 + 2, -k * 1.3 + 3, k * 2.4, k * 2.6, 4), with: .color(Color(hex: 0x2f3b55, opacity: 0.1)))
            g.fill(Qc.rrect(-k * 1.2, -k * 1.3, k * 2.4, k * 2.6, 4), with: .color(Color(hex: 0xfffdf6)))
            g.fill(ellipsePath(0, k * 0.1, k * 0.95, k * 0.9), with: .color(it.c.color.opacity(0.16)))
            var q = g; q.translateBy(x: 0, y: k * 0.08)
            Self.thing(Pen(g: q, k: k * 0.7), it.id, it.c.color, mono: false, t: T + Double(i) * 2, shut: Qc.blink(T, Double(i) * 3 + 1))
            g.fill(Qc.rrect(-k * 0.34, -k * 1.42, k * 0.68, k * 0.3, 2), with: .color([Color.coral, .sky, .sage, .mustard][i].opacity(0.8)))   // 종이테이프
        }
    }

    /// 탁자 위 작은 이젤과 종이
    private func drawEasel(_ ctx: GraphicsContext) {
        let o = obj, k = ok, w = k * 1.55, top = o.y - k * 1.5, bottom = o.y + k * 1.5, foot = bottom + k * 0.42
        Qc.contact(ctx, o.x, foot, w * 1.15, 0.2)
        let wood = Color(hex: 0xc99a62), woodD = Color(hex: 0xa87c4a)
        for s in [-1.0, 1.0] {                                           // 다리
            var p = Path(); p.move(to: CGPoint(x: o.x + s * w * 0.55, y: top - k * 0.2)); p.addLine(to: CGPoint(x: o.x + s * w * 1.0, y: foot))
            ctx.stroke(p, with: .color(s < 0 ? wood : woodD), style: StrokeStyle(lineWidth: max(7, k * 0.17), lineCap: .round))
        }
        ctx.fill(Qc.rrect(o.x - w * 0.85, top - k * 0.32, w * 1.7, max(7, k * 0.17), 4), with: .color(wood))
        ctx.fill(Qc.rrect(o.x - w + 3, top + 4, w * 2, k * 3.0, 5), with: .color(Color(hex: 0x2f3b55, opacity: 0.12)))
        ctx.fill(Qc.rrect(o.x - w, top, w * 2, k * 3.0, 5), with: .color(Color(hex: 0xfffdf6)))           // 종이
        ctx.fill(Qc.rrect(o.x - w, top, w * 2, k * 0.2, 5), with: .color(Color(hex: 0x2f3b55, opacity: 0.04)))
        if mask != 0 { ctx.fill(ellipsePath(o.x, o.y, k * 1.25, k * 1.18), with: .color(cur.color.opacity(painted ? 0.2 : 0.07))) }
        for s in [-1.0, 1.0] { ctx.fill(Qc.rrect(o.x + s * w * 0.6 - k * 0.09, top - k * 0.14, k * 0.18, k * 0.34, 3), with: .color(.coral)) }   // 집게
        ctx.fill(Qc.rrect(o.x - w * 1.1, bottom - 2, w * 2.2, max(9, k * 0.2), 4), with: .color(wood))       // 받침대
        ctx.fill(Qc.rrect(o.x - w * 1.1, bottom + max(9, k * 0.2) * 0.55 - 2, w * 2.2, max(9, k * 0.2) * 0.45, 3), with: .color(woodD))
    }

    /// 물감 겉면(가운데 원점, 반지름 r인 원으로 그리고 납작하게 눌러 놓는다)
    private func paintTop(_ ctx: GraphicsContext, _ c: CGPoint, _ r: Double, _ squash: Double) {
        var g = ctx; g.translateBy(x: c.x, y: c.y); g.scaleBy(x: 1, y: squash)
        let disc = ellipsePath(0, 0, r, r)
        g.fill(disc, with: .color(cur.color))
        var q = g; q.clip(to: disc)
        if mask == 0 { q.fill(ellipsePath(0, r * 0.2, r * 0.82, r * 0.82), with: .color(Color(hex: 0xeef3f4))) }
        let bits = (0..<3).filter { mask & (1 << $0) != 0 }
        if blend < 1 {                                                   // 아직 덜 섞인 물감 줄기가 소용돌이친다
            for (n, i) in bits.enumerated() {
                for j in 0..<3 {
                    var p = Path()
                    let rad = r * (0.2 + 0.24 * Double(j) + 0.09 * Double(n)), a0 = spin * (1.5 - 0.2 * Double(j)) + Double(n) * TAU / Double(max(1, bits.count)) + Double(j) * 1.1
                    p.addArc(center: .zero, radius: rad, startAngle: .radians(a0), endAngle: .radians(a0 + 2.2 - blend), clockwise: false)
                    q.stroke(p, with: .color(Self.pots[i].color.opacity((1 - blend) * 0.95)), style: StrokeStyle(lineWidth: r * 0.2 * (1 - blend * 0.5), lineCap: .round))
                }
            }
        }
        if mask != 0 {
            for j in 0..<3 {                                             // 빙글 도는 결
                var p = Path()
                let a0 = spin + Double(j) * TAU / 3
                p.addArc(center: .zero, radius: r * (0.3 + 0.2 * Double(j)), startAngle: .radians(a0), endAngle: .radians(a0 + 1.3), clockwise: false)
                q.stroke(p, with: .color(.white.opacity(0.26)), style: StrokeStyle(lineWidth: r * 0.06, lineCap: .round))
            }
        }
        if ring < 0.6 { let f = ring / 0.6; q.stroke(ellipsePath(0, 0, r * f, r * f), with: .color(.white.opacity(0.6 * (1 - f))), lineWidth: r * 0.07) }
        q.stroke(ellipsePath(0, r * 0.06, r * 1.02, r * 1.02), with: .color(Color(hex: 0x2f3b55, opacity: 0.12)), lineWidth: r * 0.1)   // 안쪽 그늘
        q.fill(ellipsePath(-r * 0.4, -r * 0.5, r * 0.3, r * 0.12, -0.4), with: .color(.white.opacity(0.4)))
    }

    private func drawBowl(_ ctx: GraphicsContext) {
        let b = bowl, r = br * bowlPress.x, sq = 0.66, wall = r * 0.3
        Qc.contact(ctx, b.x, b.y + r * sq + wall * 0.7, r * 1.25, 0.24)
        ctx.volume(CGRect(x: b.x - r, y: b.y - r, width: r * 2, height: r * 2)) { l in
            var side = Path()                                            // 바깥 벽
            side.move(to: CGPoint(x: b.x - r, y: b.y)); side.addLine(to: CGPoint(x: b.x - r * 0.72, y: b.y + r * sq * 0.72 + wall))
            side.addQuadCurve(to: CGPoint(x: b.x + r * 0.72, y: b.y + r * sq * 0.72 + wall), control: CGPoint(x: b.x, y: b.y + r * sq * 1.25 + wall))
            side.addLine(to: CGPoint(x: b.x + r, y: b.y)); side.closeSubpath()
            l.fill(side, with: .color(Color(hex: 0xdfe6ea)))
            var sg = l; sg.clip(to: side)
            sg.fill(Path(CGRect(x: b.x + r * 0.3, y: b.y, width: r, height: r * 2)), with: .color(Color(hex: 0xc9d3d9)))
            sg.fill(Qc.rrect(b.x - r, b.y + r * sq * 0.55 + wall * 0.35, r * 2, wall * 0.22, 2), with: .color(Color.sky.opacity(0.7)))   // 파란 띠
            l.fill(ellipsePath(b.x, b.y, r, r * sq), with: .color(.white))
        }
        paintTop(ctx, b, r * 0.87, sq)
    }

    private func drawPot(_ ctx: GraphicsContext, _ i: Int, _ T: Double) {
        let c = pot(i), q = pr, s = potPress[i].x, col = Self.pots[i], taken = drags.values.contains { $0.pot == i }
        Qc.contact(ctx, c.x, c.y + q * 0.95, q * 1.25, 0.24)
        var g = ctx; g.translateBy(x: c.x, y: c.y + q * 0.9); g.scaleBy(x: 2 - s, y: s); g.translateBy(x: 0, y: -q * 0.9)
        g.volume(CGRect(x: -q, y: -q, width: q * 2, height: q * 2)) { l in
            let d = Pen(g: l, k: q)
            d.p([(-0.9, 0), (-0.78, 0.82), (-0.6, 0.94), (0.6, 0.94), (0.78, 0.82), (0.9, 0)], Color(hex: 0xfbf6ea))       // 하얀 통
            d.p([(0.42, 0), (0.36, 0.94), (0.6, 0.94), (0.78, 0.82), (0.9, 0)], Color(hex: 0xe6dcc6))
            d.p([(-0.86, 0.3), (-0.8, 0.7), (0.8, 0.7), (0.86, 0.3)], col.color); d.p([(0.4, 0.3), (0.37, 0.7), (0.8, 0.7), (0.86, 0.3)], col.dark(0.86))   // 색 띠
            d.e(0, 0, 0.92, 0.42, Color(hex: 0xfffdf6)); d.e(0, 0.015, 0.8, 0.34, col.dark(0.84)); d.e(0, -0.02, 0.78, 0.31, col.color)    // 테와 물감 겉면
            d.e(-0.34, -0.12, 0.22, 0.07, .white.opacity(0.5), -0.2)
            d.e(0.74, 0.2, 0.09, 0.15 + sin(T * 1.5 + Double(i)) * 0.02, col.color); d.e(0.74, 0.06, 0.11, 0.07, col.color)                    // 흘러내린 방울
            if !taken {                                                  // 집어 가라고 봉긋 솟은 방울
                let bob = sin(T * 2.2 + Double(i) * 2.1) * 0.03
                d.p([(-0.2, -0.3 + bob), (0, -0.7 + bob), (0.2, -0.3 + bob)], col.color); d.e(0, -0.22 + bob, 0.27, 0.24, col.color); d.e(-0.09, -0.3 + bob, 0.07, 0.09, .white.opacity(0.6), 0.4)
            }
        }
    }

    private func blob(_ ctx: GraphicsContext, _ i: Int, _ x: Double, _ y: Double, vx: Double = 0, vy: Double = 0, grow: Double = 1) {
        let q = pr * 0.6 * grow, c = Self.pots[i], sp = min(1, hypot(vx, vy) / 900), ang = sp > 0.05 ? atan2(vy, vx) - .pi / 2 : 0
        var g = ctx; g.translateBy(x: x, y: y); g.rotate(by: .radians(ang)); g.scaleBy(x: 1 - sp * 0.2, y: 1 + sp * 0.35)
        g.addFilter(.shadow(color: Color(hex: 0x2f3b55, opacity: 0.25), radius: 5, x: 0, y: 7))
        g.drawLayer { l in
            var p = Path()                                               // 꼬리가 달린 방울
            p.move(to: CGPoint(x: 0, y: -q * 1.5))
            p.addQuadCurve(to: CGPoint(x: q, y: q * 0.1), control: CGPoint(x: q * 0.9, y: -q * 0.7))
            p.addArc(center: CGPoint(x: 0, y: q * 0.1), radius: q, startAngle: .radians(0), endAngle: .radians(.pi), clockwise: false)
            p.addQuadCurve(to: CGPoint(x: 0, y: -q * 1.5), control: CGPoint(x: -q * 0.9, y: -q * 0.7))
            l.fill(p, with: .color(c.dark(0.86)))
            var cl = l; cl.clip(to: p); cl.fill(ellipsePath(-q * 0.12, -q * 0.15, q * 1.0, q * 1.35), with: .color(c.color))
            l.fill(ellipsePath(-q * 0.36, -q * 0.2, q * 0.22, q * 0.32, 0.5), with: .color(.white.opacity(0.65)))
        }
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        let T = clock.T, b = bowl
        setting(ctx, T)
        drawSwatches(ctx, T)
        drawGallery(ctx, T)
        drawEasel(ctx)
        taps.draw(ctx, r: 26)
        drawExtras(ctx, T)
        drawBowl(ctx)
        for i in 0..<3 { drawPot(ctx, i, T) }
        if mask != 0 {                                                   // 색을 기다리는 그림
            let id = mask * 2 + variant, e = paintT >= 0 ? paintT : 0
            let go = Qc.smooth(min(1, e / 0.42)) * (1 - Qc.smooth((e - 0.62) / 0.38)), under = e > 0.42 && e < 0.62    // 가서 → 잠겼다 → 돌아온다
            let grow = max(0.01, pop.x), jump = hop < 0.6 ? abs(sin(hop / 0.6 * TAU)) * ok * 0.3 * (1 - hop / 0.6) : 0
            var x = obj.x + (b.x - obj.x) * go, y = obj.y + (b.y - obj.y) * go - jump - sin(go * .pi) * ok * 0.9 + (painted ? 0 : sin(T * 2) * 2.5)
            var k = ok * grow * (1 - go * 0.35), rot = painted ? sin(T * 4) * 0.07 : Qc.wobble(poke, dur: 0.4) * 0.15
            if hangT >= 0 {                                              // 벽 자리로 날아간다
                let f = Qc.smooth(hangT), s = wallSlot(slot)
                x = obj.x + (s.x - obj.x) * f; y = obj.y + (s.y + slotK * 0.08 - obj.y) * f - sin(f * .pi) * ok * 0.5; k = ok + (slotK * 0.7 - ok) * f; rot = sin(f * .pi) * -0.3
            }
            let colored = painted || paintT >= 0.5 || hangT >= 0
            if !colored && paintT < 0 { Qc.glow(ctx, x, y, k * (1.5 + sin(T * 3) * 0.1), Color(hex: 0xfff3a0), 0.55) }      // 눌러 보라는 은은한 빛
            if !under {
                ctx.volume(CGRect(x: x - k, y: y - k, width: k * 2, height: k * 2)) { l in
                    var g = l
                    g.translateBy(x: x, y: y); g.rotate(by: .radians(rot))
                    let st = 1 + (paintT >= 0 ? sin(e * .pi * 2) * 0.08 : 0)
                    g.scaleBy(x: 2 - st, y: st)
                    if !colored { Self.thing(Pen(g: g, k: k * 1.09), id, Color(hex: 0x9aa3ab), mono: true, t: T) }
                    Self.thing(Pen(g: g, k: k), id, colored ? cur.color : Color(hex: 0xfffdf6), mono: !colored, t: T, shut: Qc.blink(T, 4))
                }
                if paintT > 0.62 { for j in 0..<2 { ctx.fill(ellipsePath(x + Double(j * 2 - 1) * k * 0.4, y + k * (1.0 + (e - 0.62) * 2), k * 0.08, k * 0.12), with: .color(cur.color)) } }   // 뚝뚝
            }
        }
        for f in flies { let e = f.t; blob(ctx, f.pot, f.x + (b.x - f.x) * e, f.y + (b.y - f.y) * e - sin(e * .pi) * pr * 1.4, vx: 0, vy: e > 0.5 ? 500 : -300, grow: 1 - e * 0.25) }
        for d in drags.values { blob(ctx, d.pot, d.x, d.y - pr * 1.05, vx: d.vx, vy: d.vy, grow: Qc.back(d.age / 0.18)) }   // 손가락 위로 들린다
        sparks.draw(ctx)
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        switch phase {
        case .began:
            for i in 0..<3 where abs(p.x - pot(i).x) < pr * 1.3 && p.y > pot(i).y - pr * 1.1 && p.y < pot(i).y + pr * 1.3 {   // 병에서 방울을 집는다
                potPress[i].x = 0.86; S.squish(0.6); S.drop(PENTA[2 + i * 2], 0.3); Haptic.buzz(5)
                if doneT < 0, paintT < 0, hangT < 0, !drags.values.contains(where: { $0.pot == i }) { drags[id] = Drag(pot: i, x: p.x, y: p.y, sx: p.x, sy: p.y) }
                return
            }
            if mask != 0, hangT < 0, dist(p, obj) < max(60, ok * 1.6) {
                if painted || paintT >= 0 { hop = 0; S.pop(); S.glass(PENTA[6], 0.4); sparks.hearts(obj.x, obj.y - ok) }
                else if blend < 0.6 { poke = 0; S.tick(2) }
                else { paintT = 0; S.boing(PENTA[4], 0.5) }               // 퐁당 담근다
                Haptic.buzz(6); return
            }
            if dist(p, bowl) < br * 1.15 { spinV = 9; ring = 0; bowlPress.x = 0.95; S.glass(PENTA[Int.random(in: 3...6)], 0.4); S.drop(PENTA[1], 0.25); Haptic.buzz(4); return }
            for i in 0..<4 where gallery[i] != nil && dist(p, wallSlot(i)) < max(44, slotK * 1.5) { pinned[i] = 0; S.wood(PENTA[4 + i], 0.4); Haptic.buzz(4); return }
            if big, abs(p.x - cupAt.x) < 60, p.y < cupAt.y + 20, p.y > cupAt.y - 150 { cupW = 0; S.glass(PENTA[6], 0.5); S.wood(PENTA[3], 0.4); Haptic.buzz(5); return }
            if big, dist(p, crayAt) < 70 { crayW = 0; S.wood(PENTA[5], 0.5); S.tick(2); Haptic.buzz(4); return }
            S.tick(Int.random(in: 0...4)); Haptic.buzz(3)
            let c = Self.pots[Int.random(in: 0..<3)].color
            if p.y > tableY { taps.add(p, c); for j in 0..<3 { sparks.add(3, p.x, p.y, vx: Double(j - 1) * 60, vy: -130, life: 0.5, c: c, size: 0.7) } } else { sparks.add(0, p.x, p.y, vy: -90, life: 0.6, c: c) }
        case .moved:
            if let d = drags[id] {
                let nx = d.vx * 0.6 + (p.x - d.x) * 60 * 0.4, ny = d.vy * 0.6 + (p.y - d.y) * 60 * 0.4
                drags[id]?.x = p.x; drags[id]?.y = p.y; drags[id]?.vx = nx; drags[id]?.vy = ny
            }
        case .ended:
            guard let d = drags.removeValue(forKey: id) else { return }
            let lifted = CGPoint(x: p.x, y: p.y - pr * 1.05)
            if dist(lifted, bowl) < br * 1.45 || dist(p, bowl) < br * 1.45 || hypot(p.x - d.sx, p.y - d.sy) < 16 {
                flies.append(Fly(pot: d.pot, x: p.x, y: p.y - pr * 1.05))   // 그릇 가까이 놓거나 톡 치면 그릇으로 날아간다
            } else {                                                     // 딴 데 놓으면 철퍽 떨어져 번진다
                S.drop(PENTA[0], 0.4); taps.add(lifted, Self.pots[d.pot].color)
                for j in 0..<5 { sparks.add(3, p.x, p.y - pr * 1.05, vx: Double(j - 2) * 55, vy: -130, life: 0.6, c: Self.pots[d.pot].color) }
            }
        }
    }
}

extension Play {
    static let colors = Play(id: "colors", name: "색깔 섞기", hint: "물감을 그릇에 넣어 섞어요.", make: { ColorsPlay() }) { g, t in
        let cyc = t.truncatingRemainder(dividingBy: 6) / 6, mixed = Qc.smooth((cyc - 0.35) / 0.25) * (1 - Qc.smooth((cyc - 0.92) / 0.08))
        let red = Color(hex: 0xe8544a), yel = Color(hex: 0xf7cc38), blue = Color(hex: 0x4799e0)
        let d = g.pen(50, 86, k: 20)
        d.p([(-1.55, -1.5), (1.55, -1.5), (1.15, -0.62), (-1.15, -0.62)], Color(hex: 0xdfe6ea)); d.r(-1.2, -0.95, 2.4, 0.12, 0.04, Color.sky.opacity(0.7))   // 그릇
        d.e(0, -1.5, 1.55, 0.62, .white); d.e(0, -1.48, 1.32, 0.5, yel)
        var q = g; q.translateBy(x: 50, y: 86 - 1.48 * 20); q.scaleBy(x: 1, y: 0.38); q.clip(to: ellipsePath(0, 0, 26.4, 26.4))
        q.fill(ellipsePath(0, 0, 27, 27), with: .color(Color(hex: 0xf58f33).opacity(mixed)))
        for j in 0..<3 {
            var p = Path(); p.addArc(center: .zero, radius: 7 + Double(j) * 6.5, startAngle: .radians(t * 2.5 + Double(j) * 2), endAngle: .radians(t * 2.5 + Double(j) * 2 + 2), clockwise: false)
            q.stroke(p, with: .color((j == 1 ? yel : red).opacity(1 - mixed * 0.75)), style: StrokeStyle(lineWidth: 5, lineCap: .round))
        }
        let fall = cyc < 0.3 ? cyc / 0.3 : 1                                // 떨어지는 빨간 방울
        if fall < 1 { let b = g.pen(50, 18 + fall * fall * 36, k: 6); b.p([(0, -1.7), (0.8, -0.3), (-0.8, -0.3)], red); b.e(0, 0, 1, 1, red); b.e(-0.35, -0.2, 0.25, 0.3, .white.opacity(0.6)) }
        for (i, c) in [red, yel, blue].enumerated() {                      // 물감 병
            let x = Double(i - 1) * 1.45, bob = abs(sin(t * 2 + Double(i))) * 0.06
            d.r(x - 0.42, -0.42, 0.84, 0.44, 0.1, c); d.e(x, -0.42, 0.44, 0.18, Color(hex: 0xeef5f7)); d.e(x, -0.43, 0.34, 0.13, c); d.e(x, -0.5 - bob, 0.2, 0.16, c)
        }
    }
}
