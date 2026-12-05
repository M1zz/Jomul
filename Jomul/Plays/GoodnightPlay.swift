import SwiftUI

/// 잘 자요: 해 질 녘 작은 집들의 창마다 친구가 있다. 창을 누르면 친구가 하품을 하고, 낮은 소리와 함께 불이 꺼지고 지붕 위에 별이 뜬다.
/// 꺼진 창을 누르면 자는 모습을 살짝 엿본다(작은 코 고는 소리). 모두 잠들면 달이 뜨고 자장가가 흐르고, 한참 뒤 아침이 와서 다시 불이 켜진다.
final class GoodnightPlay: ToyModel {
    private struct House { var who: Int; var wall: UInt32, roof: UInt32; var tall: Double; var lit = true; var yawn = -1.0, light = 1.0, star = 0.0, peek = 9.0, hop = 9.0 }
    // 창 안의 친구: 그림, 발을 창 아래로 내리는 만큼(k), 입 높이(k)
    private static let pals: [(K, Double, Double)] = [(.chick, 0.0, -0.47), (.bear, 0.6, -1.08), (.penguin, 0.3, -0.96), (.frog, 0.0, -0.48), (.owl, 0.25, -0.85), (.squirrel, 0.4, -0.98)]
    private static let walls: [UInt32] = [0xf4ecdc, 0xe9a6b0, 0xa8cfe0, 0xf0d38a, 0xb8d8b0], roofs: [UInt32] = [0xc9644f, 0x7a6496, 0x4f8298, 0xa84a36, 0x5f8a6a]
    private static let lullaby = [4, 2, 2, 3, 1, 1, 0, 1, 2, 4, 2, 0]
    private var clock = Clock(), sparks = Sparks()
    private var W = 0.0, H = 0.0
    private var u: Double { min(W, H) }
    private var houses: [House] = []
    private var phase = 0, pt = 0.0, note = 0     // 0 저녁(놀이), 1 밤(자장가), 2 아침
    private var night = 0.0, moon = 0.0, dawn = 0.0
    private var base: Double { H * 0.74 }

    private func newRound() {
        let n = W > H ? Int.random(in: 4...5) : Int.random(in: 3...4)
        let who = Array(0..<6).shuffled(), cs = Array(0..<5).shuffled()
        houses = (0..<n).map { House(who: who[$0], wall: Self.walls[cs[$0]], roof: Self.roofs[cs[($0 + 2) % 5]], tall: Double.random(in: 0.24...0.34), light: houses.isEmpty ? 1 : 0) }
    }
    /// 집 i의 가운데 x, 폭, 벽 높이, 창 네모
    private func geo(_ i: Int) -> (x: Double, w: Double, h: Double, win: CGRect) {
        let slot = W / Double(houses.count), w = min(slot * 0.86, u * 0.3), h = u * houses[i].tall, s = min(w * 0.62, h * 0.6), x = slot * (Double(i) + 0.5)
        return (x, w, h, CGRect(x: x - s / 2, y: base - h * 0.2 - s, width: s, height: s))
    }

    func tick(_ date: Date, _ size: CGSize) {
        let turned = (size.width > size.height) != (W > H)
        W = size.width; H = size.height
        if houses.isEmpty || (turned && phase == 0 && houses.allSatisfy { $0.lit }) { houses = []; newRound() }
        let dt = clock.step(date); sparks.tick(dt); pt += dt
        for i in houses.indices {
            houses[i].peek += dt; houses[i].hop += dt
            houses[i].light += ((houses[i].lit ? 1 : 0) - houses[i].light) * min(1, dt * 3)
            houses[i].star += ((houses[i].lit ? 0 : 1) - houses[i].star) * min(1, dt * 2)
            if houses[i].yawn >= 0 {
                houses[i].yawn += dt
                if houses[i].yawn > 0.75 {         // 하품이 끝나면 불이 꺼진다
                    houses[i].yawn = -1; houses[i].lit = false
                    S.glass(PENTA[i % 5] * 0.5, 0.6); Haptic.buzz(4)
                    if houses.allSatisfy({ !$0.lit }) { phase = 1; pt = 0; note = 0; World.shared.add(8) }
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
                sparks.add(5, W * 0.82 - u * 0.1, H * 0.22, vx: -14, vy: -22, life: 2, size: 0.9)
            }
            if pt > 13 {                           // 아침: 꼬끼오
                phase = 2; pt = 0; newRound()
                for (j, n) in [5, 7, 9].enumerated() { DispatchQueue.main.asyncAfter(deadline: .now() + Double(j) * 0.16) { S.pluck(PENTA[n], 0.5) } }
            }
        } else if phase == 2, pt > 3.5 { phase = 0 }
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        guard phase == .began, !houses.isEmpty else { return }
        let i = clamp(Int(p.x / (W / Double(houses.count))), 0, houses.count - 1), g = geo(i)
        Haptic.buzz(3)
        if self.phase == 2 || houses[i].yawn >= 0 { S.tick(i); houses[i].hop = 0 }
        else if houses[i].lit { houses[i].yawn = 0; S.drop(PENTA[2], 0.3) }
        else {                                     // 자는 모습 엿보기
            houses[i].peek = 0; S.boing(PENTA[0] * 0.4, 0.22)
            sparks.add(2, g.win.midX + g.win.width * 0.3, g.win.minY, vx: 6, vy: -26, life: 1.8, size: 1.2)
        }
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        let T = clock.T, all = CGRect(x: -BLEED, y: -BLEED, width: W + BLEED * 2, height: H + BLEED * 2)
        ctx.fill(Path(all), with: .linearGradient(Gradient(colors: [Color(hex: 0x5a5a9a), Color(hex: 0xf2b08a)]), startPoint: CGPoint(x: 0, y: 0), endPoint: CGPoint(x: 0, y: base)))
        ctx.fill(ellipsePath(W * 0.3, base + u * 0.05, W * 0.7, u * 0.16), with: .color(Color(hex: 0x7fae8c)))
        ctx.fill(Path(CGRect(x: -BLEED, y: base, width: W + BLEED * 2, height: H + BLEED)), with: .color(Color(hex: 0x6a9a7a)))
        for i in houses.indices {
            let g = geo(i)
            ctx.volume(CGRect(x: g.x - g.w, y: base - g.h * 2, width: g.w * 2, height: g.h * 2)) { l in
                let d = Pen(g: l, k: 1)
                d.r(g.x + g.w * 0.2, base - g.h - g.w * 0.42, g.w * 0.14, g.w * 0.3, 2, Color(hex: 0x8f6a52))
                d.r(g.x - g.w / 2, base - g.h, g.w, g.h + 4, 5, Color(hex: houses[i].wall))
                d.p([(g.x - g.w * 0.6, base - g.h + 3), (g.x, base - g.h - g.w * 0.45), (g.x + g.w * 0.6, base - g.h + 3)], Color(hex: houses[i].roof))
            }
        }
        ctx.fill(Path(all), with: .color(Color(hex: 0x141c3a, opacity: 0.62 * night)))
        ctx.fill(Path(all), with: .color(Color(hex: 0xcfe8f5, opacity: 0.45 * dawn)))
        if moon > 0.01 { var g = ctx; g.opacity = moon; g.thing(.moon, W * 0.82, H * (0.5 - 0.22 * moon), k: u * 0.075, t: T, on: true, shadow: false) }
        for i in houses.indices {
            let h = houses[i], g = geo(i), r = g.win, pal = Self.pals[h.who], k = r.width * 0.45
            let peek = h.peek < 2 ? sin(.pi * h.peek / 2) : 0
            ctx.fill(Path(roundedRect: r.insetBy(dx: -4, dy: -4), cornerRadius: 9), with: .color(.cream))
            ctx.fill(Path(roundedRect: r, cornerRadius: 6), with: .color(Color(hex: 0x2a3350)))
            let glow = max(h.light * (0.94 + 0.06 * sin(T * 3 + Double(i))), peek * 0.3)
            ctx.fill(Path(roundedRect: r, cornerRadius: 6), with: .color(Color(hex: 0xffe08a, opacity: glow)))
            if max(h.light, peek) > 0.03 {
                var c = ctx; c.clip(to: Path(roundedRect: r, cornerRadius: 6)); c.opacity = max(h.light, peek * 0.75)
                let asleep = !h.lit && h.yawn < 0
                let fy = r.maxY + pal.1 * k - abs(sin(.pi * min(1, h.hop / 0.35))) * k * 0.3
                c.thing(pal.0, r.midX, fy, k: k, t: asleep ? 0 : T, sy: asleep ? 1 + 0.03 * sin(T * 2) : 1, shadow: false)
                if h.yawn >= 0 { let a = sin(.pi * min(1, h.yawn / 0.75)); c.fill(ellipsePath(r.midX, fy + pal.2 * k, k * 0.13 * a, k * 0.2 * a), with: .color(.ink)) }
                if asleep { c.fill(Path(roundedRect: CGRect(x: r.minX, y: r.maxY - r.height * 0.38, width: r.width, height: r.height * 0.5), cornerRadius: r.height * 0.14), with: .color(.plum)) }
            }
            ctx.fill(Path(roundedRect: CGRect(x: r.minX - 7, y: r.maxY + 2, width: r.width + 14, height: 6), cornerRadius: 3), with: .color(.cream))
            if h.star > 0.02 { ctx.pen(g.x, base - g.h - g.w * 0.45 - u * 0.07, k: u * 0.035 * h.star).star(0, 0, 1 + 0.12 * sin(T * 2 + Double(i) * 1.7), Color(hex: 0xfff3c4), sin(T + Double(i)) * 0.15) }
        }
        sparks.draw(ctx)
    }
}

extension Play {
    static let goodnight = Play(id: "goodnight", name: "잘 자요", hint: "창문을 눌러 불을 꺼 주세요.", make: { GoodnightPlay() }) { g, t in
        let d = g.pen(46, 84, k: 30), on = sin(t * 0.9) > 0
        d.r(-0.7, -1.0, 1.4, 1.0, 0.05, .cream); d.p([(-0.85, -0.95), (0, -1.7), (0.85, -0.95)], Color(hex: 0x7a6496))
        d.r(-0.3, -0.75, 0.6, 0.55, 0.06, on ? Color(hex: 0xffe08a) : Color(hex: 0x2a3350))
        if !on { g.pen(46, 22, k: 8).star(0, 0, 1, .mustard, sin(t) * 0.2) }
        g.thing(.moon, 82, 40 + sin(t) * 2, k: 11, shadow: false)
    }
}
