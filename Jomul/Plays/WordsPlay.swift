import SwiftUI

/// 이게 뭘까: 선반에 뚜껑 덮인 상자 여섯 개. 상자를 누르면 뚜껑이 젖혀지고 물건이 쏙 올라오며 이름을 말해 주고,
/// 선반 아래에 큰 글자로 낱말이 나타난다. 물건을 다시 누르면 재주를 부리며 한 번 더 말해 주고, 상자를 누르면 다시 숨는다.
/// 여섯 개를 다 보면 새 물건들로 바뀐다.
final class WordsPlay: ToyModel {
    private typealias Item = (k: K, ko: String, en: String)
    private static let pool: [Item] = [
        (.duck, "오리", "duck"), (.ball, "공", "ball"), (.flower, "꽃", "flower"), (.car, "자동차", "car"), (.star, "별", "star"), (.moon, "달", "moon"),
        (.tree, "나무", "tree"), (.fish, "물고기", "fish"), (.house, "집", "house"), (.train, "기차", "train"), (.cake, "케이크", "cake"), (.bear, "곰", "bear"),
        (.frog, "개구리", "frog"), (.bird, "새", "bird"), (.bee, "벌", "bee"), (.boat, "배", "boat"), (.bus, "버스", "bus"), (.plane, "비행기", "plane"),
        (.rocket, "로켓", "rocket"), (.robot, "로봇", "robot"), (.cloud, "구름", "cloud"), (.egg, "알", "egg"), (.bread, "빵", "bread"), (.sheep, "양", "sheep"),
        (.chick, "병아리", "chick"), (.snail, "달팽이", "snail"), (.owl, "부엉이", "owl"), (.penguin, "펭귄", "penguin"), (.whale, "고래", "whale"), (.turtle, "거북이", "turtle"),
        (.kite, "연", "kite"), (.mushroom, "버섯", "mushroom"), (.gift, "선물", "gift"), (.clock, "시계", "clock"), (.crab, "게", "crab"), (.snowman, "눈사람", "snowman"),
        (.butterfly, "나비", "butterfly"), (.donut, "도넛", "donut"), (.pumpkin, "호박", "pumpkin"), (.umbrella, "우산", "umbrella"), (.dino, "공룡", "dinosaur")]
    private static let paint: [Color] = [.coral, .sky, .mustard, .sage, .plum, Color(hex: 0xf28a3a)]

    private var clock = Clock(), sparks = Sparks()
    private var W = 0.0, H = 0.0
    private var items: [Item] = [], bag: [Item] = []
    private var want = [Bool](repeating: false, count: 6), seen = [Bool](repeating: false, count: 6)
    private var open = [Double](repeating: 0, count: 6), trick = [Double](repeating: 9, count: 6), bump = [Double](repeating: 9, count: 6)
    private var doneT = -1.0, swapIn = -1.0

    private var cols: Int { W > H * 1.3 ? 6 : 3 }
    private var cellW: Double { W / Double(cols) }
    private var rowH: Double { H * 0.86 / Double(6 / cols) }
    private var fs: Double { clamp(cellW * 0.2, 22, 40) }                 // 낱말 글자 크기
    private var bw: Double { min(cellW * 0.74, rowH * 0.4) }              // 상자 너비
    private var bh: Double { bw * 0.62 }
    /// 상자가 놓인 선반 위 자리(상자 발밑 가운데)
    private func base(_ i: Int) -> CGPoint {
        CGPoint(x: (Double(i % cols) + 0.5) * cellW, y: H * 0.1 + rowH * Double(i / cols + 1) - fs * 1.9)
    }

    private func deal() {
        if bag.count < 6 { bag = Self.pool.shuffled().filter { p in !items.contains { $0.k == p.k } } }
        items = Array(bag.prefix(6)); bag.removeFirst(6)
        seen = [Bool](repeating: false, count: 6)
    }
    private func say(_ i: Int) { Say.it(ko: items[i].ko, en: items[i].en) }

    func tick(_ date: Date, _ size: CGSize) {
        W = Double(size.width); H = Double(size.height)
        if items.isEmpty { deal() }
        let dt = clock.step(date); sparks.tick(dt)
        for i in 0..<6 { open[i] += ((want[i] ? 1 : 0) - open[i]) * min(1, dt * 9); trick[i] += dt; bump[i] += dt }
        if doneT >= 0 {
            doneT += dt
            if doneT > 3.4 { doneT = -1; want = [Bool](repeating: false, count: 6); swapIn = 0.6; S.knock(.wood, 0.5) }   // 다 봤다: 뚜껑을 덮고
        }
        if swapIn > 0 { swapIn -= dt; if swapIn <= 0 { deal(); for i in 0..<6 { bump[i] = Double(i) * -0.07 }; S.squish(0.5) } }   // 새 물건으로
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0, items.count == 6 else { return }
        Backdrops.room(ctx, W, H, wall: 0xeaf3f8, floor: 0xe9d3ad, floorY: 0.97)
        let T = clock.T, w = bw, h = bh
        for r in 0..<(6 / cols) {                                        // 선반
            let y = base(r * cols).y
            ctx.fill(Path(CGRect(x: -BLEED, y: y, width: W + BLEED * 2, height: 12)), with: .color(.beech))
            ctx.fill(Path(CGRect(x: -BLEED, y: y + 12, width: W + BLEED * 2, height: 4)), with: .color(Color(hex: 0xb58a58)))
        }
        for i in 0..<6 {
            let b = base(i), o = open[i], it = items[i], c = Self.paint[i]
            let jig = bump[i] > 0 && bump[i] < 0.4 ? sin(bump[i] * 30) * 0.05 * (1 - bump[i] / 0.4) : (want[i] ? 0 : sin(T * 1.5 + Double(i) * 1.7) * 0.012)
            var g = ctx
            g.translateBy(x: b.x, y: b.y); g.rotate(by: .radians(jig))
            g.fill(Path(roundedRect: CGRect(x: -w * 0.46, y: -h, width: w * 0.92, height: h * 0.5), cornerRadius: 3), with: .color(Color(hex: 0x4a3a2e)))   // 상자 속
            if o > 0.05 {                                                // 쏙 올라오는 물건
                let a = trick[i] < 0.8 ? trick[i] / 0.8 : 0, k = w * 0.3 * (0.3 + 0.7 * o)
                var tg = g
                tg.translateBy(x: 0, y: -h * (0.15 + 0.6 * o) - abs(sin(a * TAU)) * k * 0.5 + (it.k.floats ? sin(T * 2 + Double(i)) * 3 : 0))
                tg.rotate(by: .radians(sin(a * TAU) * 0.3))
                tg.thing(it.k, 0, 0, k: k, t: T, a: a, on: a > 0, shadow: false)
            }
            g.volume(CGRect(x: -w / 2, y: -h, width: w, height: h)) { l in   // 상자 앞판
                let d = Pen(g: l, k: w)
                d.r(-0.5, -0.5, 1, 0.5, 0.04, c); d.r(-0.5, -0.5, 1, 0.09, 0.03, .white.opacity(0.3))
                d.star(0, -0.22, 0.11, .white.opacity(0.75), 0)
                let lid = d.turned(-0.52, -0.62, -o * 1.9)                // 왼쪽 모서리를 축으로 젖혀지는 뚜껑
                lid.r(0, -0.07, 1.04, 0.14, 0.05, c); lid.r(0, -0.07, 1.04, 0.05, 0.03, .white.opacity(0.35)); lid.e(0.52, -0.1, 0.07, 0.05, .cream)
            }
            if o > 0.5 {                                                 // 낱말
                var wg = ctx
                wg.opacity = clamp(o * 2 - 1, 0, 1)
                let s = trick[i] < 0.3 ? 1 + (1 - trick[i] / 0.3) * 0.2 : 1
                wg.draw(Text(LocalizedStringKey(it.ko)).font(Theme.display(fs * s)).foregroundColor(.ink), at: CGPoint(x: b.x, y: b.y + 16 + fs * 0.75))
            }
        }
        sparks.draw(ctx)
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        guard phase == .began, items.count == 6, swapIn <= 0 else {
            if phase == .began { S.tick(2) }
            return
        }
        let col = clamp(Int(p.x / cellW), 0, cols - 1)
        var row = 0
        while row < 6 / cols - 1, p.y > base(row * cols).y + fs * 2.4 { row += 1 }
        let i = row * cols + col, b = base(i)
        if !want[i] {                                                    // 뚜껑을 연다
            want[i] = true; trick[i] = 0.5; S.thock(); S.pop(); Haptic.buzz(7); say(i)
            sparks.burst(b.x, b.y - bh * 1.3, n: 8, speed: 160)
            if !seen[i] {
                seen[i] = true
                if !seen.contains(false), doneT < 0 { doneT = 0; Cheer.win(&sparks, W / 2, H * 0.4) }
            }
        } else if p.y < b.y - bh * 0.8 || p.y > b.y + 6 {                 // 물건(이나 낱말)을 누르면 재주를 부리며 다시 말한다
            trick[i] = 0; S.boing(PENTA[3 + i], 0.5); Haptic.buzz(5); say(i)
            sparks.add(i % 2 == 0 ? 0 : 1, b.x, b.y - bh * 1.6, vy: -90, life: 0.8, c: Self.paint[i])
        } else {                                                         // 상자를 누르면 숨는다
            want[i] = false; bump[i] = 0; S.knock(.wood, 0.5); Haptic.buzz(4)
        }
    }
}

extension Play {
    static let words = Play(id: "words", name: "이게 뭘까", hint: "상자를 열어 이름을 들어요.", make: { WordsPlay() }) { g, t in
        let up = abs(sin(t * 1.5))
        g.thing(.duck, 50, 62 - up * 14, k: 16, t: t, shadow: false)
        let d = g.pen(50, 86, k: 44)
        d.r(-0.5, -0.56, 1, 0.56, 0.05, .sky)
        let lid = d.turned(-0.52, -0.62, -up * 1.6); lid.r(0, -0.07, 1.04, 0.14, 0.05, Color(hex: 0x3f8fc4))
    }
}
