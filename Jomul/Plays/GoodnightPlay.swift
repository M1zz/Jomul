import SwiftUI

/// 잘 자요: 해 질 녘의 집들. 집마다 창 안에 친구가 있다. 집을 누르면 친구가 하품을 하고, 낮은 소리와 함께 불이 꺼지고 지붕 위에 별이 뜬다.
/// 꺼진 창을 누르면 자는 모습을 살짝 엿본다(작은 코 고는 소리). 모두 잠들면 달이 뜨고 자장가가 흐르고, 한참 뒤 아침이 와서 새 마을에 다시 불이 켜진다.
final class GoodnightPlay: ToyModel {
    private struct House { var who: Int; var wall: UInt32, roof: UInt32; var tall: Double; var dome: Bool; var lit = true; var yawn = -1.0, light = 1.0, star = 0.0, peek = 9.0, hop = 9.0, born = 9.0 }
    // 창 안의 친구: 그림, 발을 창 아래로 내리는 만큼(k), 입 높이(k)
    private static let pals: [(K, Double, Double)] = [(.chick, 0.0, -0.47), (.bear, 0.6, -1.08), (.penguin, 0.3, -0.96), (.frog, 0.0, -0.48), (.owl, 0.25, -0.85), (.squirrel, 0.4, -0.98)]
    private static let walls: [UInt32] = [0xf7efdf, 0xf2b8c0, 0xb4d8e8, 0xf5dc9a, 0xc2e0ba, 0xd9c8ee], roofs: [UInt32] = [0xd9694f, 0x8a72aa, 0x4f8ea8, 0xb8563e, 0x5f9a78, 0xe0963c]
    private static let lullaby = [4, 2, 2, 3, 1, 1, 0, 1, 2, 4, 2, 0]
    private var clock = Clock(), sparks = Sparks()
    private var W = 0.0, H = 0.0
    private var u: Double { min(W, H, 520) }
    private var big: Bool { Qd.big(W, H) }
    private var twoRows: Bool { big || H > W }
    private var houses: [House] = []
    private var phase = 0, pt = 0.0, note = 0     // 0 저녁(놀이), 1 밤(자장가), 2 아침
    private var night = 0.0, moon = 0.0, dawn = 0.0
    private var rolls = Rolls()   // 화면이 돌면 집들이 굴러서 제자리를 찾는다

    private func newRound() {
        let n = big ? 6 : (W > H ? Int.random(in: 4...5) : 4)
        let who = Array(0..<6).shuffled(), cs = Array(0..<6).shuffled()
        let first = houses.isEmpty
        houses = (0..<n).map { House(who: who[$0], wall: Self.walls[cs[$0]], roof: Self.roofs[cs[($0 + 2) % 6]], tall: Double.random(in: 1.0...1.22), dome: Int.random(in: 0..<3) == 0, born: first ? 9 : -Double($0) * 0.12) }
        if first, Qd.demo > 0 { for i in 0..<(Qd.demo == 1 ? 2 : n) { houses[i].lit = false; houses[i].light = 0; houses[i].star = 1 }; if Qd.demo >= 2 { phase = 1; pt = 3; night = 1 } }   // (확인용)
    }
    /// 집 i의 발밑 가운데(화면 비율)와 크기 배수: 좁은 화면과 아이패드는 두 줄, 가로 전화는 한 줄
    private func slot(_ i: Int) -> (x: Double, y: Double, s: Double) {
        let n = houses.count
        if !twoRows { return (0.07 + 0.88 * (Double(i) + 0.5) / Double(n), 0.83 + Double(i % 2) * 0.035, 1) }
        let back = n / 2, front = n - back
        if i < back { return (0.5 + (Double(i) - Double(back - 1) / 2) * (big ? 0.33 : 0.47) - 0.01, 0.5 + Double(i % 2) * 0.025, 0.9) }
        let j = i - back
        return (0.5 + (Double(j) - Double(front - 1) / 2) * (big ? 0.32 : 0.47) + (big ? 0.015 : 0), 0.845 + Double(j % 2) * 0.025, 1)
    }
    /// 집 i의 가운데 x, 발밑 y, 벽 폭·높이, 창 네모
    private func geo(_ i: Int) -> (x: Double, base: Double, w: Double, h: Double, win: CGRect) {
        let sl = slot(i), n = Double(houses.count)
        let cap = big ? 200.0 : (twoRows ? W * 0.385 : min(W * 0.88 / n * 0.7, H * 0.34))
        let w = cap * sl.s, h = w * houses[i].tall, s = w * 0.54, x = W * sl.x, base = H * sl.y
        return (x, base, w, h, CGRect(x: x - s / 2, y: base - h + w * 0.1, width: s, height: s))
    }

    func tick(_ date: Date, _ size: CGSize) {
        let turned = (size.width > size.height) != (W > H)
        W = size.width; H = size.height
        if houses.isEmpty || (turned && phase == 0 && houses.allSatisfy { $0.lit }) { houses = []; newRound() }
        let dt = clock.step(date); sparks.tick(dt); pt += dt
        rolls.track(size, dt, houses.indices.map { i -> CGPoint in let g = geo(i); return CGPoint(x: g.x, y: g.base - g.h / 2) }, r: houses.isEmpty ? 60 : geo(0).w / 2)
        for i in houses.indices {
            houses[i].peek += dt; houses[i].hop += dt; houses[i].born += dt
            houses[i].light += ((houses[i].lit ? 1 : 0) - houses[i].light) * min(1, dt * 3)
            houses[i].star += ((houses[i].lit ? 0 : 1) - houses[i].star) * min(1, dt * 2)
            if houses[i].yawn >= 0 {
                houses[i].yawn += dt
                if houses[i].yawn > 0.9 {          // 하품이 끝나면 불이 꺼진다
                    houses[i].yawn = -1; houses[i].lit = false
                    S.glass(PENTA[i % 5] * 0.5, 0.6); S.click(false); Haptic.buzz(4)
                    let g = geo(i); sparks.add(0, g.x, g.base - g.h - g.w * 0.6, vy: -40, life: 0.8, c: Qd.C(0xfff3c4), size: 0.8)
                    if houses.allSatisfy({ !$0.lit }) { phase = 1; pt = 0; note = 0; World.shared.add(8); Haptic.buzz(10) }
                }
            }
        }
        let dark = Double(houses.filter { !$0.lit }.count) / Double(max(1, houses.count))
        night += ((phase == 2 ? 0 : dark) - night) * min(1, dt * 1.5)
        moon += ((phase == 1 ? 1 : 0) - moon) * min(1, dt * 0.8)
        dawn += ((phase == 2 ? 1 : 0) - dawn) * min(1, dt * 0.9)
        if phase == 1 {
            if note < Self.lullaby.count, pt > 1.5 + Double(note) * 0.6 {
                S.glass(PENTA[Self.lullaby[note]], 0.4); note += 1
                sparks.add(5, W * 0.5 + u * 0.12, H * 0.2, vx: 14, vy: -22, life: 2, size: 1.0)
            }
            if pt > 13 {                           // 아침: 꼬끼오
                phase = 2; pt = 0; newRound()
                for (j, n) in [5, 7, 9].enumerated() { DispatchQueue.main.asyncAfter(deadline: .now() + Double(j) * 0.16) { S.pluck(PENTA[n], 0.5) } }
            }
        } else if phase == 2, pt > 3.5 { phase = 0 }
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        guard phase == .began, !houses.isEmpty else { return }
        func dist(_ i: Int) -> Double { let g = geo(i); return hypot(g.x - p.x, (g.base - g.h * 0.6 - p.y) * 0.8) }
        let i = houses.indices.min { dist($0) < dist($1) } ?? 0, g = geo(i)
        Haptic.buzz(3)
        guard dist(i) < g.w * 0.95 else {          // 집 밖: 누른 자리에 작은 반짝이
            S.glass(PENTA[clamp(Int(p.x / max(1, W) * 5) + 4, 4, 9)], 0.25)
            sparks.add(0, p.x, p.y, vx: Double.random(in: -30...30), vy: -70, life: 0.8, c: Qd.C(0xfff3c4), size: 0.6); return
        }
        if self.phase == 2 || houses[i].yawn >= 0 { S.tick(i); houses[i].hop = 0 }
        else if houses[i].lit { houses[i].yawn = 0; houses[i].hop = 0; S.drop(PENTA[2], 0.3); S.boing(PENTA[3] * 0.5, 0.25) }
        else {                                     // 자는 모습 엿보기
            houses[i].peek = 0; S.boing(PENTA[0] * 0.4, 0.22)
            sparks.add(2, g.win.midX + g.win.width * 0.3, g.win.minY, vx: 6, vy: -26, life: 1.8, size: 1.4)
        }
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        let T = clock.T, u = u, all = CGRect(x: -BLEED, y: -BLEED, width: W + BLEED * 2, height: H + BLEED * 2)
        let rowB = twoRows ? H * 0.5 : H * 0.83
        // 바탕: 노을빛 한 색이 불이 꺼질수록 밤빛으로, 아침이면 하늘빛으로 바뀐다. 집이 서는 땅은 색 띠 하나
        Backdrops.plain(ctx, W, H, 0xfbd3a0)
        if dawn > 0.01 { ctx.fill(Path(all), with: .color(Qd.C(0x9fd4f0, dawn))) }
        if night > 0.01 { ctx.fill(Path(all), with: .color(Qd.C(0x4a4a8c, night))) }
        ctx.fill(Path(CGRect(x: -BLEED, y: rowB - u * 0.03, width: W + BLEED * 2, height: H + BLEED)), with: .color(Qd.C(0x74ac84)))
        for i in houses.indices { drawHouse(rolls.on(ctx, i), i, T) }
        // 어둠을 덮고, 그 위에 빛나는 것들: 창, 달, 지붕 위의 별
        ctx.fill(Path(all), with: .color(Qd.C(0x141c3a, 0.55 * night)))
        Qd.moon(ctx, W * (twoRows ? 0.5 : 0.5), H * (0.36 - 0.19 * Qd.ease(moon)), r: u * 0.085, t: T, o: moon)
        for i in houses.indices { drawWindow(rolls.on(ctx, i), i, T) }
        sparks.draw(ctx)
    }

    /// 집 몸통(어둠 아래에 깔린다): 굴뚝·벽·지붕·문·창틀. 아침에 새로 설 때는 통 하고 솟는다.
    private func drawHouse(_ ctx: GraphicsContext, _ i: Int, _ T: Double) {
        let h = houses[i], g = geo(i), w = g.w
        let b = h.born < 0 ? 0 : (h.born < 0.6 ? 1 + sin(h.born / 0.6 * .pi) * 0.12 * (1 - h.born / 0.6) - pow(1 - min(1, h.born / 0.25), 2) : 1)
        guard b > 0.01 else { return }
        let yn = h.yawn >= 0 ? sin(.pi * min(1, h.yawn / 0.9)) * 0.03 : 0          // 하품할 때 집도 같이 부푼다
        Backdrops.shadow(ctx, g.x, g.base + 3, w * 0.62)
        var c = ctx; c.translateBy(x: g.x, y: g.base); c.scaleBy(x: b * (1 + yn), y: b * (1 - yn * 0.6)); c.translateBy(x: -g.x, y: -g.base)
        let wall = Color(hex: h.wall), roof = Color(hex: h.roof), top = g.base - g.h
        c.volume(CGRect(x: g.x - w, y: top - w, width: w * 2, height: g.h + w)) { l in
            let d = Pen(g: l, k: 1)
            d.r(g.x + w * 0.2, top - w * 0.5, w * 0.15, w * 0.4, 3, Qd.C(0x9a705a)); d.r(g.x + w * 0.18, top - w * 0.53, w * 0.19, w * 0.07, 3, Qd.C(0x7f5a48))
            d.r(g.x - w / 2, top, w, g.h + 4, 8, wall)
            d.r(g.x - w / 2, g.base - w * 0.09, w, w * 0.09 + 4, 4, .black.opacity(0.08))
            if h.dome { d.dome(g.x, top + 5, w * 0.6, w * 0.5, roof); d.r(g.x - w * 0.6, top - 2, w * 1.2, 10, 5, roof) }
            else { d.p([(g.x - w * 0.62, top + 5), (g.x, top - w * 0.5), (g.x + w * 0.62, top + 5)], roof); d.r(g.x - w * 0.62, top - 3, w * 1.24, 10, 5, roof) }
            for j in 0..<3 { d.e(g.x + (Double(j) - 1) * w * 0.2, top - w * (h.dome ? 0.2 : 0.12), w * 0.05, w * 0.03, .white.opacity(0.22)) }     // 기와 무늬
            // 문
            let dw = w * 0.24, dh = g.h - w * 0.74
            if dh > w * 0.2 {
                l.fill(Qd.topRound(CGRect(x: g.x - dw / 2, y: g.base - dh, width: dw, height: dh + 2), top: dw / 2, bottom: 2), with: .color(roof.opacity(0.85)))
                d.e(g.x + dw * 0.26, g.base - dh * 0.45, w * 0.022, w * 0.022, Qd.C(0xf5c93a))
            }
            // 창틀과 꽃 상자
            let r = g.win
            d.r(r.minX - 6, r.minY - 6, r.width + 12, r.height + 12, 12, Qd.C(0xfbf6ea))
            d.r(r.minX - 10, r.maxY + 3, r.width + 20, r.height * 0.14, 5, Qd.C(0xc99a62))
            for j in 0..<4 { let fx = r.minX + r.width * (0.14 + Double(j) * 0.24); d.e(fx, r.maxY + 2, r.width * 0.07, r.width * 0.07, [Qd.C(0xe8604a), Qd.C(0xf5c93a), Qd.C(0xe9a6b0), Qd.C(0xf5c93a)][j]); d.e(fx + r.width * 0.07, r.maxY + 4, r.width * 0.05, r.width * 0.035, Qd.C(0x4fb8a0)) }
        }
        // 굴뚝 연기
        if h.lit { for j in 0..<3 { let a = (T * 0.22 + Double(j) * 0.33 + Double(i) * 0.2).truncatingRemainder(dividingBy: 1); ctx.fill(ellipsePath(g.x + w * 0.275 + sin(T * 0.8 + Double(j + i)) * 4, top - w * (0.56 + a * 0.4), w * (0.04 + a * 0.05), w * (0.04 + a * 0.05)), with: .color(.white.opacity(0.4 * (1 - a) * b))) } }
    }

    /// 창 안(어둠 위에 그린다): 불빛, 친구, 커튼, 지붕 위의 별
    private func drawWindow(_ ctx: GraphicsContext, _ i: Int, _ T: Double) {
        let h = houses[i], g = geo(i), r = g.win, pal = Self.pals[h.who], k = r.width * 0.45
        guard h.born > 0.25 else { return }
        let peek = h.peek < 2 ? sin(.pi * h.peek / 2) : 0
        let glass = Path(roundedRect: r, cornerRadius: 8)
        let glow = max(h.light * (0.94 + 0.06 * sin(T * 3 + Double(i))), peek * 0.35)
        if glow > 0.05 { Qd.glow(ctx, r.midX, r.midY, r.width * 1.25, Qd.C(0xffe08a), 0.4 * glow * night) }
        ctx.fill(glass, with: .color(Qd.C(0x2a3358)))
        ctx.fill(glass, with: .color(Qd.C(0xffe6a0, glow)))
        var c = ctx; c.clip(to: glass)
        let asleep = !h.lit && h.yawn < 0
        c.opacity = asleep ? max(0.3, peek * 0.9) : 1                                // 잠든 친구는 어스름 속에 희미하게 보인다
        let yawnA = h.yawn >= 0 ? sin(.pi * min(1, h.yawn / 0.9)) : 0
        let fy = r.maxY + pal.1 * k - abs(sin(.pi * min(1, h.hop / 0.35))) * k * 0.25 - yawnA * k * 0.12 + (asleep ? k * 0.12 : 0)
        c.thing(pal.0, r.midX + (asleep ? 0 : sin(T * 1.1 + Double(i) * 2) * k * 0.06), fy, k: k, t: asleep ? 0 : T, sx: 1 - yawnA * 0.05, sy: asleep ? 1 + 0.035 * sin(T * 1.6 + Double(i)) : 1 + yawnA * 0.08, shadow: false)
        if yawnA > 0.02 { c.fill(ellipsePath(r.midX, fy + pal.2 * k, k * 0.14 * yawnA, k * 0.22 * yawnA), with: .color(.ink)); c.fill(ellipsePath(r.midX, fy + pal.2 * k + k * 0.1 * yawnA, k * 0.08 * yawnA, k * 0.07 * yawnA), with: .color(.coral)) }
        if asleep {                                                                  // 이불
            let by = r.maxY - r.height * 0.36 + sin(T * 1.6 + Double(i)) * 1.5
            c.fill(Path(roundedRect: CGRect(x: r.minX - 2, y: by, width: r.width + 4, height: r.height * 0.5), cornerRadius: r.height * 0.16), with: .color(.plum))
            c.fill(Path(roundedRect: CGRect(x: r.minX - 2, y: by, width: r.width + 4, height: r.height * 0.1), cornerRadius: r.height * 0.05), with: .color(Qd.C(0xfbf6ea)))
        }
        // 커튼(양옆)과 창살
        var cc = ctx; cc.clip(to: glass)
        for s in [-1.0, 1.0] { cc.fill(ellipsePath(r.midX + s * r.width * 0.58, r.minY + r.height * 0.3, r.width * 0.26, r.height * 0.62), with: .color(Color(hex: h.roof).opacity(0.75))) }
        cc.fill(Path(CGRect(x: r.minX, y: r.minY, width: r.width, height: r.height * 0.09)), with: .color(Color(hex: h.roof)))
        ctx.stroke(glass, with: .color(Qd.C(0xfbf6ea)), lineWidth: 4)
        if h.star > 0.02 {
            let sy = g.base - g.h - g.w * 0.5 - u * 0.075, sk = u * 0.042 * h.star
            Qd.glow(ctx, g.x, sy, sk * 2.6, Qd.C(0xfff3c4), 0.5 * h.star)
            ctx.pen(g.x, sy, k: sk).star(0, 0, 1 + 0.12 * sin(T * 2 + Double(i) * 1.7), Qd.C(0xfff3c4), sin(T + Double(i)) * 0.15)
        }
    }
}

extension Play {
    static let goodnight = Play(id: "goodnight", name: "잘 자요", hint: "창문을 눌러 불을 꺼 주세요.", make: { GoodnightPlay() }) { g, t in
        let d = g.pen(44, 87, k: 30), ph = (t * 0.25).truncatingRemainder(dividingBy: 1), on = ph < 0.5, yawn = ph > 0.38 && ph < 0.5
        d.r(0.28, -1.95, 0.2, 0.5, 0.04, Qd.C(0x9a705a))
        d.r(-0.75, -1.15, 1.5, 1.15, 0.08, Qd.C(0xf7efdf)); d.p([(-0.92, -1.1), (0, -1.9), (0.92, -1.1)], Qd.C(0x8a72aa)); d.r(-0.92, -1.2, 1.84, 0.14, 0.06, Qd.C(0x8a72aa))
        d.r(-0.42, -0.98, 0.84, 0.8, 0.1, Qd.C(0xfbf6ea)); d.r(-0.36, -0.92, 0.72, 0.68, 0.07, on ? Qd.C(0xffe08a) : Qd.C(0x2a3358))
        if on {
            d.e(0, -0.42, 0.26, 0.26, Qd.C(0xf2c94c)); d.eyes(0, -0.48, 0.1, 0.035)
            if yawn { d.e(0, -0.34, 0.06, 0.08, .ink) } else { d.p([(-0.05, -0.4), (0.05, -0.4), (0, -0.32)], Qd.C(0xf28a3a)) }
        } else { g.pen(44, 16, k: 8 + sin(t * 3) * 0.6).star(0, 0, 1, Qd.C(0xfff3c4), sin(t) * 0.2); d.r(-0.36, -0.52, 0.72, 0.28, 0.07, .plum) }
        Qd.moon(g, 82, 34 + sin(t) * 2, r: 10, t: t, o: 1)
    }
}
