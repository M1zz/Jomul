import SwiftUI

/// 이게 뭘까: 놀이방의 나무 칸막이장에 뚜껑 덮인 선물 상자가 칸마다 하나씩(전화 여섯, 넓은 화면 여덟). 상자를 누르면 뚜껑이 젖혀지고
/// 물건이 쏙 올라오며 이름을 말해 주고, 칸 위에서 이름표가 톡 내려온다. 물건을 다시 누르면 재주를 부리며 한 번 더 말해 주고,
/// 상자를 누르면 다시 숨는다. 다 보면 모두 한 번 춤추고 새 물건들로 바뀐다.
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
    private static let paint: [UInt32] = [0xe8604a, 0x4fa3dc, 0xf5c93a, 0x4fb8a0, 0x9a7fd0, 0xf28a3a, 0xe98fa8, 0x6fbf6a]
    private static let M = 8

    private var clock = Clock(), sparks = Sparks(), taps = QcTaps(), props = QcProps(), laidFor = CGSize.zero
    private var W = 0.0, H = 0.0
    private var items: [Item] = [], bag: [Item] = []
    private var want = [Bool](repeating: false, count: M), seen = [Bool](repeating: false, count: M)
    private var open = [QcSpring](repeating: QcSpring(), count: M), rise = [QcSpring](repeating: QcSpring(), count: M), tag = [QcSpring](repeating: QcSpring(), count: M)
    private var trick = [Double](repeating: 9, count: M), bump = [Double](repeating: 9, count: M), press = [QcSpring](repeating: QcSpring(1), count: M)
    private var doneT = -1.0, swapIn = -1.0, rattle = 3.0, plantW = 9.0, booksW = 9.0

    private var big: Bool { Qc.big(W, H) }
    private var wide: Bool { W > H * 1.3 && !big }
    private var N: Int { big ? 8 : 6 }
    private var cols: Int { big ? 4 : (wide ? 6 : 3) }
    private var rows: Int { N / cols }
    private var cw: Double { min((W - (wide ? 44 : 48)) / Double(cols), big ? 178 : 220) }                // 칸 너비
    private var rowH: Double { wide ? H * 0.64 : min(big ? 300 : 320, H * 0.365) }
    private var x0: Double { (W - cw * Double(cols)) / 2 }
    private var yTop: Double { wide ? H * 0.21 : (big ? H * (W > H ? 0.8 : 0.74) - rowH * 2 : H * 0.175) }                // 장 안쪽 맨 위
    private var yBot: Double { yTop + rowH * Double(rows) }
    private var fs: Double { clamp(cw * 0.2, 22, 30) }                                                    // 낱말 글자 크기
    private var bw: Double { min(cw * 0.74, rowH * 0.36, 124) }                                           // 상자 너비
    private var bh: Double { bw * 0.6 }
    private var board: Double { max(10, min(16, cw * 0.1)) }                                              // 선반 판 두께
    /// 상자가 놓인 선반 위 자리(상자 발밑 가운데)
    private func base(_ i: Int) -> CGPoint {
        CGPoint(x: x0 + (Double(i % cols) + 0.5) * cw, y: yTop + rowH * Double(i / cols + 1) - board)
    }

    private func deal() {
        if bag.count < N { bag = Self.pool.shuffled().filter { p in !items.contains { $0.k == p.k } } }
        items = Array(bag.prefix(N)); bag.removeFirst(N)
        seen = [Bool](repeating: false, count: Self.M)
    }
    private func say(_ i: Int) { Say.it(ko: items[i].ko, en: items[i].en) }

    /// 넓은 화면: 바닥의 장난감들
    private func layProps() {
        props = QcProps(); laidFor = CGSize(width: W, height: H)
        guard big else { return }
        let fy = yBot + 34
        props.add(.bear, x0 - 70, fy + H * 0.05, 50, flip: true); props.add(.ball, x0 - 10, fy + H * 0.12, 30)
        props.add(.train, W - x0 + 80, fy + H * 0.06, 44); props.add(.robot, W * 0.5 + 250, fy + H * 0.15, 40)
        props.add(.gift, W * 0.5 - 240, fy + H * 0.17, 36)
    }

    func tick(_ date: Date, _ size: CGSize) {
        W = Double(size.width); H = Double(size.height)
        if laidFor != size { layProps(); if !items.isEmpty, items.count != N { items = []; want = [Bool](repeating: false, count: Self.M); doneT = -1; swapIn = -1 } }
        if items.isEmpty {
            deal()
            if Qc.demo > 0 { for i in 0..<N where Qc.demo == 2 || i % 2 == 0 { want[i] = true; seen[i] = true; open[i].x = 1; rise[i].x = 1; tag[i].x = 1 }; if Qc.demo == 2 { doneT = -99 } }   // (확인용)
        }
        let dt = clock.step(date); sparks.tick(dt); taps.tick(dt); props.tick(dt)
        plantW += dt; booksW += dt
        for i in 0..<Self.M {
            open[i].step(want[i] ? 1 : 0, dt, k: 200, c: 13); rise[i].step(want[i] && open[i].x > 0.35 ? 1 : 0, dt, k: 170, c: 10); tag[i].step(want[i] && rise[i].x > 0.5 ? 1 : 0, dt, k: 150, c: 9)
            trick[i] += dt; bump[i] += dt; press[i].step(1, dt, k: 400, c: 14)
        }
        rattle -= dt
        if rattle <= 0, doneT < 0, swapIn < 0 {                          // 닫힌 상자 하나가 달그락(나 열어 봐)
            rattle = Double.random(in: 2.6...4.2)
            if let i = (0..<N).filter({ !want[$0] }).randomElement() { bump[i] = 0 }
        }
        if doneT >= 0 {
            doneT += dt
            if doneT > 3.4 { doneT = -1; want = [Bool](repeating: false, count: Self.M); swapIn = 0.7; S.knock(.wood, 0.5) }   // 다 봤다: 뚜껑을 덮고
        }
        if swapIn > 0 { swapIn -= dt; if swapIn <= 0 { swapIn = -1; deal(); for i in 0..<N { bump[i] = Double(i) * -0.07 }; S.squish(0.5) } }   // 새 물건으로
    }

    /// 놀이방: 벽·창·액자, 바닥과 깔개
    private func setting(_ ctx: GraphicsContext, _ T: Double) {
        let floorY = wide ? H * 0.9 : yBot + (big ? 34 : 22)
        Qc.room(ctx, W, H, floorY: floorY, wall: 0xdcefe6, floor: 0xe6c79c, pattern: 2)
        if big {
            let wy = max(H * 0.1, yTop - 330)
            let land = W > H, fx = land ? W - x0 + 100 : W * 0.5 + 60, fy = land ? H * 0.34 : wy + 80   // 가로로 넓으면 창과 액자를 장 양옆 벽으로
            Qc.window(ctx, land ? CGRect(x: x0 - 215, y: H * 0.3, width: 150, height: 170) : CGRect(x: W * 0.5 - 300, y: wy, width: 150, height: 170), t: T, curtain: 0xf5c93a)
            Qc.frame(ctx, fx, fy, 110, 90, tilt: -0.03) { d in d.r(-1, -1, 2, 2, 0, Color(hex: 0xcfe6f2)); d.e(0, 0.9, 1.2, 0.5, Color(hex: 0x8fd3a0)); d.e(0.4, -0.3, 0.26, 0.26, .mustard) }
            Qc.frame(ctx, fx + (land ? 125 : 170), fy + (land ? 60 : -20), 80, 100, tilt: 0.04, wood: 0xe8604a) { d in d.r(-1, -1.3, 2, 2.6, 0, Color(hex: 0xfbe7a6)); d.star(0, 0, 0.6, .coral, 0.2) }
            Qc.bunting(ctx, CGPoint(x: -20, y: wy - 40), CGPoint(x: W + 20, y: wy - 60), sag: land ? 26 : 50, n: W > H ? 22 : 16, t: T)
            Qc.rug(ctx, W / 2, floorY + (H - floorY) * 0.5, min(W * 0.36, 380), (H - floorY) * 0.3, 0xf2b8a0)
        }
    }

    /// 칸막이장(틀·칸·선반)과 그 위 소품
    private func cabinet(_ ctx: GraphicsContext, _ T: Double) {
        let b = board, fr = b * 1.2, x1 = x0 + cw * Double(cols), frame: UInt32 = 0xddb987
        let outer = CGRect(x: x0 - fr, y: yTop - fr, width: x1 - x0 + fr * 2, height: yBot - yTop + fr)
        Qc.contact(ctx, W / 2, outer.maxY + b * 1.6, (x1 - x0) * 0.56, 0.22)
        for s in [-1.0, 1.0] { ctx.fill(Qc.rrect(W / 2 + s * (x1 - x0) * 0.44 - b, outer.maxY - 2, b * 2, b * 1.7, 4), with: .color(Qc.tone(frame, 0.72))) }   // 다리
        ctx.volume(outer) { l in
            l.fill(Path(roundedRect: outer, cornerRadius: fr * 0.9), with: .color(Qc.tone(frame, 0.84)))
            l.fill(Qc.rrect(outer.minX, outer.minY, outer.width, outer.height - 4, fr * 0.9), with: .color(Qc.c(frame)))
        }
        Qc.grain(ctx, CGRect(x: outer.minX, y: outer.minY, width: outer.width, height: fr), n: 2, seed: 1, o: 0.08)
        for r in 0..<rows {
            for c in 0..<cols {                                          // 칸 안쪽: 파스텔 뒤판과 위쪽 그늘
                let cell = CGRect(x: x0 + Double(c) * cw + b * 0.35, y: yTop + Double(r) * rowH, width: cw - b * 0.7, height: rowH - b)
                let back: UInt32 = [0xf7efdf, 0xf3e8d2][(r + c) % 2]
                ctx.fill(Path(roundedRect: cell, cornerRadius: 6), with: .color(Qc.c(back)))
                ctx.fill(Path(roundedRect: cell, cornerRadius: 6), with: .linearGradient(Gradient(colors: [Color(hex: 0x6b4526, opacity: 0.2), Color(hex: 0x6b4526, opacity: 0)]), startPoint: CGPoint(x: 0, y: cell.minY), endPoint: CGPoint(x: 0, y: cell.minY + rowH * 0.2)))
                ctx.fill(Path(CGRect(x: cell.minX, y: cell.minY + 4, width: b * 0.5, height: cell.height - 4)), with: .color(Color(hex: 0x6b4526, opacity: 0.07)))
            }
            let y = yTop + Double(r + 1) * rowH - b                       // 선반 판
            ctx.fill(Path(CGRect(x: x0, y: y, width: x1 - x0, height: b)), with: .color(Qc.tone(frame, 1.08)))
            ctx.fill(Path(CGRect(x: x0, y: y + b * 0.62, width: x1 - x0, height: b * 0.38)), with: .color(Qc.tone(frame, 0.8)))
        }
        // 장 위에 놓인 것들: 화분과 책
        let top = Double(outer.minY), pk = clamp(cw * 0.26, 26, 40)
        Qc.plant(ctx, x0 + cw * 0.42, top, pk * (1 + Qc.wobble(plantW, dur: 0.5) * 0.06), t: T + (plantW < 0.8 ? plantW * 6 : 0), pot: 0x4fa3dc)
        let bx = x1 - cw * 0.55, bwob = Qc.wobble(booksW, dur: 0.5, freq: 22)
        for (i, c) in [UInt32(0xe8604a), 0x4fb8a0, 0xf5c93a].enumerated() {
            var g = ctx; g.translateBy(x: bx + Double(i) * pk * 0.42, y: top); g.rotate(by: .radians((i == 2 ? 0.22 : 0) + bwob * 0.12 * Double(i + 1)))
            let h = pk * (1.5 - Double(i) * 0.14)
            g.fill(Qc.rrect(-pk * 0.18, -h, pk * 0.36, h, 3), with: .color(Qc.c(c))); g.fill(Qc.rrect(-pk * 0.18, -h * 0.8, pk * 0.36, h * 0.12, 0), with: .color(.white.opacity(0.5)))
            g.fill(Qc.rrect(pk * 0.06, -h, pk * 0.12, h, 3), with: .color(Qc.tone(c, 0.85)))
        }
    }

    private func drawBox(_ ctx: GraphicsContext, _ i: Int, _ T: Double) {
        let b = base(i), o = clamp(open[i].x, -0.1, 1.2), up = rise[i].x, it = items[i], hex = Self.paint[i], w = bw, h = bh
        let rat = bump[i] > 0 && bump[i] < 0.45 ? Qc.wobble(bump[i], dur: 0.45, freq: 30) : 0
        let jig = rat * 0.07 + (want[i] ? 0 : sin(T * 1.5 + Double(i) * 1.7) * 0.008), hopY = abs(rat) * h * 0.12
        let done = doneT >= 0 || doneT < -50
        Qc.contact(ctx, b.x, b.y, w * 0.62, 0.22)
        var g = ctx
        g.translateBy(x: b.x, y: b.y - hopY); g.rotate(by: .radians(jig)); g.scaleBy(x: 2 - press[i].x, y: press[i].x)
        g.fill(Qc.rrect(-w * 0.46, -h * 1.0, w * 0.92, h * 0.5, 3), with: .color(Qc.tone(hex, 0.45)))   // 상자 속
        if up > 0.03 {                                                   // 쏙 올라오는 물건
            let a = trick[i] < 0.8 ? trick[i] / 0.8 : 0, k = min(w * 0.5, rowH * 0.19) * (0.35 + 0.65 * min(1.1, up))
            let dance = done ? abs(sin(T * 6 - Double(i) * 0.7)) * k * 0.4 : 0
            var tg = g
            tg.translateBy(x: 0, y: -h * (0.25 + 0.98 * up) - abs(sin(a * TAU)) * k * 0.55 - dance + (it.k.floats ? sin(T * 2 + Double(i)) * 3 - k * 0.5 : 0))
            tg.rotate(by: .radians(sin(a * TAU) * 0.3 + (done ? sin(T * 6 - Double(i) * 0.7) * 0.12 : 0)))
            let st = 1 + (up - 1) * 0.5
            Qc.glow(tg, 0, -k, k * 1.9, .white, 0.55 * min(1, up))
            tg.thing(it.k, 0, 0, k: k, t: T, a: a, on: a > 0 || done, sx: 2 - st, sy: st, shadow: false)
        }
        g.volume(CGRect(x: -w * 0.6, y: -h * 1.3, width: w * 1.2, height: h * 1.3)) { l in   // 상자 앞판
            let d = Pen(g: l, k: w)
            d.r(-0.5, -0.56, 1, 0.56, 0.05, Qc.tone(hex, 0.84)); d.r(-0.5, -0.56, 1, 0.53, 0.05, Qc.c(hex))
            d.r(0.3, -0.56, 0.2, 0.53, 0.05, Qc.tone(hex, 0.9)); d.r(-0.5, -0.56, 1, 0.1, 0.03, .white.opacity(0.22))
            d.r(-0.07, -0.56, 0.14, 0.54, 0, .white.opacity(0.85))                                              // 리본
            d.e(-0.34, -0.26, 0.05, 0.05, .white.opacity(0.5)); d.e(0.3, -0.16, 0.04, 0.04, .white.opacity(0.5)); d.e(-0.24, -0.1, 0.035, 0.035, .white.opacity(0.5))
            let lid = d.turned(-0.53, -0.6, -o * 1.68)                    // 왼쪽 모서리를 축으로 젖혀지는 뚜껑
            lid.r(0, -0.09, 1.06, 0.17, 0.05, Qc.tone(hex, 0.84)); lid.r(0, -0.09, 1.06, 0.14, 0.05, Qc.tone(hex, 1.1)); lid.r(0.46, -0.09, 0.14, 0.15, 0, .white.opacity(0.85))
            for s in [-1.0, 1.0] { lid.e(0.53 + s * 0.1, -0.15, 0.11, 0.075, .white, s * -0.5) }                // 리본 매듭
            lid.e(0.53, -0.12, 0.05, 0.05, Qc.c(0xf4ecdc))
        }
    }

    /// 칸 위에서 내려오는 이름표
    private func drawTag(_ ctx: GraphicsContext, _ i: Int) {
        let v = tag[i].x
        guard v > 0.02 else { return }
        let b = base(i), top = b.y + board - rowH, tw = cw * 0.9, th = fs * 1.55, y = top + (th + 9) * min(1.15, v)
        var g = ctx; g.clip(to: Path(CGRect(x: b.x - cw / 2, y: top, width: cw, height: rowH)))
        g.translateBy(x: b.x, y: y); g.rotate(by: .radians((v - 1) * 0.25 + Qc.wobble(trick[i], dur: 0.5, freq: 20) * 0.06))
        for s in [-1.0, 1.0] { g.fill(Path(CGRect(x: s * tw * 0.3 - 1.25, y: -th - 12, width: 2.5, height: th + 6)), with: .color(Color(hex: 0x8a6a4a))) }
        g.fill(Qc.rrect(-tw / 2 + 1.5, -th + 3, tw, th, th * 0.3), with: .color(Color(hex: 0x2f3b55, opacity: 0.14)))
        g.fill(Qc.rrect(-tw / 2, -th, tw, th, th * 0.3), with: .color(Color(hex: 0xfffdf6)))
        g.stroke(Qc.rrect(-tw / 2 + 3, -th + 3, tw - 6, th - 6, th * 0.24), with: .color(Qc.c(Self.paint[i]).opacity(0.5)), lineWidth: 2.5)
        let s = trick[i] < 0.3 ? 1 + (1 - trick[i] / 0.3) * 0.14 : 1
        g.draw(Text(LocalizedStringKey(items[i].ko)).font(Theme.display(fs * s)).foregroundColor(.ink), at: CGPoint(x: 0, y: -th / 2))
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0, items.count == N else { return }
        let T = clock.T
        setting(ctx, T)
        props.draw(ctx, t: T)
        cabinet(ctx, T)
        for i in 0..<N { drawBox(ctx, i, T) }
        for i in 0..<N { drawTag(ctx, i) }
        taps.draw(ctx)
        sparks.draw(ctx)
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        guard phase == .began else { return }
        guard items.count == N, swapIn <= 0 else { S.tick(2); taps.add(p); return }
        let inside = p.x > x0 && p.x < x0 + cw * Double(cols) && p.y > yTop && p.y < yBot + 20
        guard inside else {
            let top = yTop - board * 1.2
            if p.y < top, p.y > top - 90, abs(p.x - (x0 + cw * 0.42)) < 50 { plantW = 0; S.squish(0.5); S.glass(PENTA[5], 0.35); Haptic.buzz(4); for j in 0..<3 { sparks.add(4, p.x, top - 40, vx: Double(j - 1) * 60, vy: -120, life: 0.8, c: Color(hex: 0x5fbf7a), size: 0.7) }; return }
            if p.y < top, p.y > top - 90, abs(p.x - (x0 + cw * (Double(cols) - 0.4))) < 60 { booksW = 0; S.wood(PENTA[2], 0.6); S.thock(); Haptic.buzz(5); return }
            if props.tap(p, &sparks) { return }
            taps.add(p); S.tick(Int.random(in: 0...4)); sparks.add(0, p.x, p.y, vy: -90, life: 0.6, c: .mustard); Haptic.buzz(3)
            return
        }
        let col = clamp(Int((p.x - x0) / cw), 0, cols - 1), row = clamp(Int((p.y - yTop) / rowH), 0, rows - 1)
        let i = row * cols + col, b = base(i)
        press[i].x = 0.9
        if !want[i] {                                                    // 뚜껑을 연다
            want[i] = true; trick[i] = 0.5; open[i].kick(4); S.thock(); S.pop(); S.glass(PENTA[(i + 2) % 10], 0.4); Haptic.buzz(7); say(i)
            sparks.burst(b.x, b.y - bh * 1.3, n: 8, speed: 160)
            if !seen[i] {
                seen[i] = true
                if !seen.prefix(N).contains(false), doneT < 0 { doneT = 0; Cheer.win(&sparks, W / 2, (yTop + yBot) / 2) }
            }
        } else if p.y < b.y - bh * 0.85 {                                 // 물건(이나 이름표)을 누르면 재주를 부리며 다시 말한다
            trick[i] = 0; rise[i].kick(3); S.boing(PENTA[3 + i % 6], 0.5); Haptic.buzz(5); say(i)
            sparks.add(i % 2 == 0 ? 0 : 1, b.x, b.y - bh * 1.8, vy: -90, life: 0.8, c: Qc.c(Self.paint[i]))
        } else {                                                         // 상자를 누르면 숨는다
            want[i] = false; bump[i] = 0; S.knock(.wood, 0.5); Haptic.buzz(4)
        }
    }
}

extension Play {
    static let words = Play(id: "words", name: "이게 뭘까", hint: "상자를 열어 이름을 들어요.", make: { WordsPlay() }) { g, t in
        let cyc = t.truncatingRemainder(dividingBy: 4), o = Qc.back((cyc - 0.6) / 0.35) * (1 - Qc.smooth((cyc - 3.3) / 0.3))
        let rat = cyc < 0.5 ? sin(cyc * 40) * 0.05 * (1 - cyc / 0.5) : 0
        var b = g; b.translateBy(x: 50, y: 87); b.rotate(by: .radians(rat))
        b.fill(Qc.rrect(-21, -26, 42, 14, 2), with: .color(Color(hex: 0x24506e)))
        if o > 0.05 {
            Qc.glow(b, 0, -40, 26, .white, 0.6 * min(1, o))
            b.thing(.duck, 0, -12 - 22 * o - abs(sin(t * 5)) * 2 * o, k: 15 * (0.4 + 0.6 * min(1, o)), t: t, shadow: false)
        }
        let d = Pen(g: b, k: 46)
        d.r(-0.5, -0.56, 1, 0.56, 0.05, Color(hex: 0x3f8fc4)); d.r(-0.5, -0.56, 1, 0.53, 0.05, .sky); d.r(0.3, -0.56, 0.2, 0.53, 0.05, Color(hex: 0x4596cf))
        d.r(-0.07, -0.56, 0.14, 0.54, 0, .white.opacity(0.85))
        let lid = d.turned(-0.53, -0.6, -o * 1.8)
        lid.r(0, -0.09, 1.06, 0.16, 0.05, Color(hex: 0x6fb8e6)); lid.r(0.46, -0.09, 0.14, 0.15, 0, .white.opacity(0.85))
        for s in [-1.0, 1.0] { lid.e(0.53 + s * 0.1, -0.15, 0.11, 0.075, .white, s * -0.5) }
    }
}
