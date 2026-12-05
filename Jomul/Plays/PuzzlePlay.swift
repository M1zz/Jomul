import SwiftUI

/// 조각 퍼즐: 나무 쟁반에 그림이 4조각(다음엔 6, 9조각)으로 나뉘어 있다. 조각마다 꼭지가 달렸고, 쟁반 바닥에는 그림이 흐릿하게 비친다.
/// 조각을 끌어 제자리 가까이 가면 스르르 바로 서며 자석처럼 끌리고, 놓으면 딸깍 들어간다. 다 맞추면 그림이 살아난다
/// (동물이 눈을 깜빡이고 움직이고, 누르면 대답한다). 틀린 자리에 놓아도 그냥 거기 놓일 뿐이다. 옆에서 고양이가 구경한다.
final class PuzzlePlay: ToyModel {
    private struct Piece {
        var col: Int, row: Int
        var x = 0.0, y = 0.0, vx = 0.0, vy = 0.0, a = 0.0
        var fx = 0.5, fy = 0.5, restA = 0.0           // 놓여 있는 자리(화면 비율)와 기울기
        var home = false, held = false
        var lift = 0.0, snapT = 9.0, wig = 9.0, delay = 0.0
    }
    private static let grids = [(2, 2), (3, 2), (3, 3)]
    private static let stars: [UInt32] = [0xb9814f, 0x70c282, 0xf2a550, 0xf5ead8, 0xea843e, 0xf5aab6]

    private var clock = Clock(), sparks = Sparks()
    private var W = 0.0, H = 0.0
    private var pieces: [Piece] = [], order: [Int] = [], fingers: [Int: (i: Int, dx: Double, dy: Double)] = [:]
    private var pics = Array(0..<6).shuffled(), round = 0, pic = 0, cols = 2, rows = 2
    private var doneT = -1.0, aliveT = 0.0, joy = 9.0, idle = 0.0, hint = -1, hintT = 9.0, trayWig = 9.0
    private var cat = N2.Spring(), catJoy = 9.0, eye: CGPoint?

    private var wide: Bool { W > H * 1.15 }
    private var side: Double { wide ? min(H * 0.74, W * 0.42, 500) : min(W * 0.84, H * 0.44, 500) }
    private var tray: CGRect { trayAt(N2.ease(settle)) }
    /// f 0: 조각을 아래에 늘어놓고 맞추는 자리, 1: 다 맞춘 그림을 화면 가운데로 내려 보여 주는 자리(세로 화면)
    private func trayAt(_ f: Double) -> CGRect {
        let s = side, top = N2.pad(W, H) ? H * 0.4 : H * 0.18 + s / 2, cy = wide ? H * 0.55 : top + (H * 0.52 - top) * f
        return CGRect(x: (W - s) / 2, y: cy - s / 2, width: s, height: s)
    }
    private var settle = 0.0
    private var cw: Double { side / Double(cols) }
    private var ch: Double { side / Double(rows) }
    private func homeOf(_ p: Piece) -> CGPoint { CGPoint(x: tray.minX + (Double(p.col) + 0.5) * cw, y: tray.minY + (Double(p.row) + 0.5) * ch) }
    private var catPt: CGPoint { CGPoint(x: tray.maxX - side * 0.16, y: tray.minY - side * 0.045) }

    /// 흩어 놓을 자리들과 그 칸 크기
    private func slots(_ n: Int) -> (pts: [CGPoint], size: Double) {
        var rects: [CGRect] = []
        let t = trayAt(0), gap = 22.0
        if wide {
            let w = min(t.minX - gap - 10, side * 0.86), h = min(H * 0.86, side * 1.25), y = clamp(t.midY - h / 2, H * 0.1, H - h - 4)
            rects = [CGRect(x: t.minX - gap - w, y: y, width: w, height: h), CGRect(x: t.maxX + gap, y: y, width: w, height: h)]
        } else {
            let w = min(W - 16, side * 1.7), y = t.maxY + gap + 6
            rects = [CGRect(x: (W - w) / 2, y: y, width: w, height: min(H - 8 - y, side * 0.95))]
        }
        var pts: [CGPoint] = [], size = 999.0
        for (j, r) in rects.enumerated() {
            let m = rects.count == 1 ? n : (j == 0 ? (n + 1) / 2 : n / 2)
            guard m > 0 else { continue }
            var best = (c: 1, s: 0.0)
            for c in 1...m { let rr = (m + c - 1) / c, s = min(r.width / Double(c), r.height / Double(rr)); if s > best.s { best = (c, s) } }
            let rr = (m + best.c - 1) / best.c
            for q in 0..<m { pts.append(CGPoint(x: r.minX + r.width * (Double(q % best.c) + 0.5) / Double(best.c), y: r.minY + r.height * (Double(q / best.c) + 0.5) / Double(rr))) }
            size = min(size, best.s)
        }
        return (pts, size)
    }
    private var restScale: Double { clamp(slots(pieces.count).size * 0.9 / max(cw, ch), 0.5, 1) }

    /// 새 판: 조각들이 쟁반에서 튀어나와 둘레에 흩어진다
    private func deal(_ first: Bool) {
        let g = Self.grids[round % 3]; cols = g.0; rows = g.1
        pic = pics[round % pics.count]
        if round > 0, round % pics.count == 0 { pics.shuffle() }
        pieces = (0..<cols * rows).map { Piece(col: $0 % cols, row: $0 / cols) }
        order = Array(pieces.indices); fingers = [:]; doneT = -1; aliveT = 0; idle = 0; hint = -1
        scatter(fly: true)
        trayWig = 0
        if !first { S.thock(); S.squish(0.5) }
    }
    private func scatter(fly: Bool) {
        let s = slots(pieces.count), mix = Array(pieces.indices).shuffled()
        var q = 0
        for i in pieces.indices where !pieces[i].home {
            let p = s.pts[mix[q] % s.pts.count]; q += 1
            pieces[i].fx = (p.x + Double.random(in: -6...6)) / W; pieces[i].fy = (p.y + Double.random(in: -5...5)) / H
            pieces[i].restA = Double.random(in: -0.5...0.5)
            if fly { let h = homeOf(pieces[i]); pieces[i].x = h.x; pieces[i].y = h.y; pieces[i].delay = 0.25 + Double(q) * 0.09 }
        }
    }

    func tick(_ date: Date, _ size: CGSize) {
        let changed = abs(W - size.width) > 1 || abs(H - size.height) > 1
        W = size.width; H = size.height
        if pieces.isEmpty {
            deal(true)
            if N2.demo == 1 { for i in pieces.indices where i != 1 { pieces[i].home = true; let h = homeOf(pieces[i]); pieces[i].x = h.x; pieces[i].y = h.y } }
            if N2.demo >= 10 { round = N2.demo >= 30 ? 2 : (N2.demo >= 20 ? 1 : 0); pics = Array(0..<6); pic = min(5, N2.demo % 10); let g = Self.grids[round]; cols = g.0; rows = g.1
                pieces = (0..<cols * rows).map { Piece(col: $0 % cols, row: $0 / cols) }; order = Array(pieces.indices); scatter(fly: false)
                for i in pieces.indices { pieces[i].x = pieces[i].fx * W; pieces[i].y = pieces[i].fy * H; pieces[i].a = pieces[i].restA } }
            if N2.demo == 2 || (10..<20).contains(N2.demo) { for i in pieces.indices { pieces[i].home = true; let h = homeOf(pieces[i]); pieces[i].x = h.x; pieces[i].y = h.y; pieces[i].a = 0 }; doneT = 0.8; settle = 1 }
        } else if changed { scatter(fly: false) }
        let dt = clock.step(date); sparks.tick(dt)
        joy += dt; hintT += dt; trayWig += dt; catJoy += dt; idle += dt
        settle = clamp(settle + (doneT > 0.7 ? dt * 1.4 : -dt * 2.2), 0, 1)                     // 다 맞추면 쟁반이 가운데로 내려온다
        cat.step(dt, k: 240, d: 9)
        for i in pieces.indices {
            pieces[i].snapT += dt; pieces[i].wig += dt
            if pieces[i].delay > 0 { pieces[i].delay -= dt; if pieces[i].delay <= 0 { S.wood(PENTA[(i * 2) % 10] * 0.5, 0.35) }; continue }
            let h = homeOf(pieces[i])
            var tx = pieces[i].fx * W, ty = pieces[i].fy * H, ta = pieces[i].restA
            if pieces[i].home { tx = h.x; ty = h.y; ta = 0 }
            if pieces[i].home, doneT > 0.5 { pieces[i].x = h.x; pieces[i].y = h.y; pieces[i].vx = 0; pieces[i].vy = 0; continue }   // 쟁반과 함께 움직인다
            else if pieces[i].held, let f = fingers.first(where: { $0.value.i == i })?.value {
                tx = pieces[i].fx * W + f.dx; ty = pieces[i].fy * H + f.dy                      // (fx, fy)는 잡은 동안 손가락 자리
                let d = hypot(tx - h.x, ty - h.y - ch * 0.2), near = clamp(1 - d / (max(cw, ch) * 2.2), 0, 1)
                ta = pieces[i].restA * (1 - N2.ease(near * 1.6))                                  // 가까워지면 바로 선다
                if d < max(cw, ch) * 0.55 { let m = 0.45 * (1 - d / (max(cw, ch) * 0.55)) + 0.2; tx += (h.x - tx) * m; ty += (h.y - ty) * m }   // 자석
            }
            let k = pieces[i].held ? 420.0 : 210, dmp = pieces[i].held ? 34.0 : 19
            pieces[i].vx += ((tx - pieces[i].x) * k - pieces[i].vx * dmp) * dt; pieces[i].vy += ((ty - pieces[i].y) * k - pieces[i].vy * dmp) * dt
            pieces[i].x += pieces[i].vx * dt; pieces[i].y += pieces[i].vy * dt
            pieces[i].a += (ta - pieces[i].a) * min(1, dt * 10)
            pieces[i].lift += ((pieces[i].held ? 1 : 0) - pieces[i].lift) * min(1, dt * 12)
        }
        if doneT >= 0 {
            doneT += dt; aliveT += dt
            if doneT > 5.5, joy > 1.2, N2.demo == 0 { round += 1; deal(false) }
        } else if !pieces.isEmpty, pieces.allSatisfy({ $0.home && $0.snapT > 0.35 }) {
            doneT = 0; aliveT = 0; catJoy = 0; cat.v = -9
            Cheer.win(&sparks, tray.midX, tray.midY); N2.voice([0, 3, 2, 1, 6, 5][pic])
        } else if idle > 6, fingers.isEmpty, let i = pieces.indices.filter({ !pieces[$0].home }).randomElement() {   // 가만히 있으면 귀띔
            idle = 2; hint = i; hintT = 0; pieces[i].wig = 0; S.glass(PENTA[6], 0.2)
        }
    }

    // MARK: 그림

    /// 그림 여섯 장. (0,0)–(s,s) 안에 그린다. t가 흐르면 살아 움직인다(맞추기 전에는 0에 멈춰 있다).
    private static func scene(_ g: GraphicsContext, _ i: Int, _ s: Double, _ t: Double, joy: Double, look: CGPoint) {
        let d = Pen(g: g, k: s), bob = sin(t * 2.2), hop = joy > 0 ? abs(sin(joy * 9)) * 0.05 : 0, m = joy > 0 ? 0.8 : 0.0
        func bg(_ a: UInt32, _ b: UInt32) { g.fill(Path(CGRect(x: 0, y: 0, width: s, height: s)), with: .linearGradient(Gradient(colors: [Color(hex: a), Color(hex: b)]), startPoint: .zero, endPoint: CGPoint(x: 0, y: s))) }
        func cloud(_ x: Double, _ y: Double, _ k: Double) { for (dx, dy, r) in [(-0.07, 0.0, 0.05), (0.0, -0.025, 0.07), (0.08, 0.0, 0.055)] { d.e(x + dx * k + sin(t * 0.4 + x * 9) * 0.02, y + dy * k, r * k, r * k * 0.8, .white) } }
        func sun(_ x: Double, _ y: Double) { for j in 0..<10 { let a = Double(j) * TAU / 10 + t * 0.3; d.l([(x + cos(a) * 0.1, y + sin(a) * 0.1), (x + cos(a) * 0.135, y + sin(a) * 0.135)], Color(hex: 0xf5c93a), 0.022) }; d.e(x, y, 0.085, 0.085, Color(hex: 0xf7d354)) }
        switch i {
        case 0:                                                        // 열기구를 탄 곰
            bg(0xa9daf0, 0xe6f5f4); sun(0.15, 0.15); cloud(0.82, 0.2, 1); cloud(0.2, 0.52, 0.8)
            d.e(0.2, 1.05, 0.5, 0.22, Color(hex: 0x9ed6a6)); d.e(0.8, 1.06, 0.55, 0.26, Color(hex: 0x7cc78f))
            for (x, c) in [(0.12, 0xe8604a), (0.9, 0xf5c93a)] as [(Double, UInt32)] { d.r(x - 0.012, 0.86, 0.024, 0.08, 0.01, Color(hex: 0x8a6238)); d.e(x, 0.84, 0.05, 0.06, Color(hex: c)) }
            let y = bob * 0.018 - hop
            for sg in [-1.0, 1.0] { d.l([(0.5 + sg * 0.2, 0.52 + y), (0.5 + sg * 0.1, 0.72 + y)], Color(hex: 0x8a6238), 0.012) }
            d.e(0.5, 0.33 + y, 0.29, 0.3, Color(hex: 0xe8604a)); d.e(0.5, 0.33 + y, 0.18, 0.3, Color(hex: 0xf7d354)); d.e(0.5, 0.33 + y, 0.07, 0.3, Color(hex: 0xfbf3e2))
            d.r(0.36, 0.585 + y, 0.28, 0.045, 0.02, Color(hex: 0x4fa3dc))
            N2.head(g, 0, 0.5 * s, (0.66 + y) * s, r: 0.105 * s, T: t, look: look, mouth: m, joy: joy > 0 ? 1 : 0)
            d.r(0.38, 0.72 + y, 0.24, 0.15, 0.03, Color(hex: 0xd9a868)); for q in [0.44, 0.5, 0.56] { d.l([(q, 0.735 + y), (q, 0.855 + y)], Color(hex: 0xb58a58), 0.012) }
            d.r(0.365, 0.705 + y, 0.27, 0.04, 0.02, Color(hex: 0xb58a58))
            d.e(0.4, 0.71 + y - (t > 0 ? abs(sin(t * 5)) * 0.03 : 0), 0.035, 0.04, Color(hex: 0xb9814f))
        case 1:                                                        // 연잎 위 개구리
            bg(0xfdf0c2, 0xd9f0dc); sun(0.83, 0.16)
            g.fill(Path(CGRect(x: 0, y: 0.5 * s, width: s, height: 0.5 * s)), with: .color(Color(hex: 0x7cc4de)))
            for (x, y, w) in [(0.2, 0.6, 0.12), (0.75, 0.66, 0.16), (0.3, 0.93, 0.14), (0.9, 0.9, 0.1)] { d.r(x - w / 2 + sin(t + x * 7) * 0.02, y, w, 0.014, 0.007, .white.opacity(0.6)) }
            for (x, h) in [(0.08, 0.34), (0.15, 0.44), (0.23, 0.3)] { d.l([(x, 0.62), (x + sin(t * 1.4 + x * 20) * 0.015, 0.62 - h)], Color(hex: 0x5aa86a), 0.02); d.e(x + sin(t * 1.4 + x * 20) * 0.015, 0.62 - h, 0.026, 0.07, Color(hex: 0x8a6238)) }
            d.e(0.5, 0.82, 0.36, 0.13, Color(hex: 0x4fa873)); d.p([(0.5, 0.82), (0.9, 0.74), (0.9, 0.8)], Color(hex: 0x7cc4de)); d.e(0.44, 0.8, 0.2, 0.05, Color(hex: 0x6cc27c))
            let fl = d.turned(0.85, 0.6, sin(t) * 0.1); for a in [-0.7, 0.0, 0.7] { fl.e(sin(a) * 0.05, -cos(a) * 0.05, 0.035, 0.07, Color(hex: 0xf5aab6), a) }; fl.e(0, 0.01, 0.09, 0.03, Color(hex: 0x4fa873))
            let fa = t * 1.6, fx = 0.26 + cos(fa) * 0.1, fy = 0.2 + sin(fa * 2) * 0.05
            for sg in [-1.0, 1.0] { d.e(fx + sg * 0.035, fy - 0.02, 0.045, 0.018, .white.opacity(0.85), sg * (0.4 + sin(t * 30) * 0.3)) }; d.r(fx - 0.035, fy - 0.008, 0.07, 0.016, 0.008, Color(hex: 0x4fa3dc))
            N2.buddy(g, 3, 0.5 * s, 0.84 * s, r: 0.125 * s, T: t, look: look, mouth: m, joy: joy > 0 ? 1 : 0, hop: hop * 8 + (t > 0 ? max(0, sin(t * 1.5)) * 0.25 : 0), shadow: false)
        case 2:                                                        // 돛단배를 탄 고양이
            bg(0xffe2c4, 0xfff3dc); sun(0.18, 0.17); cloud(0.72, 0.14, 0.9)
            for sg in [-1.0, 1.0] { d.l([(0.84 - sg * 0.04, 0.33 + sin(t * 6) * 0.01), (0.84, 0.35), (0.84 + sg * 0.04, 0.33 + sin(t * 6) * 0.01)], Color(hex: 0x2f3b55), 0.012) }
            g.fill(Path(CGRect(x: 0, y: 0.66 * s, width: s, height: 0.34 * s)), with: .color(Color(hex: 0x5fb0dc)))
            var bt = g; bt.translateBy(x: 0.47 * s, y: (0.7 + bob * 0.012) * s); bt.rotate(by: .radians(sin(t * 1.1) * 0.05)); let b = Pen(g: bt, k: s)
            b.r(-0.012, -0.56, 0.024, 0.52, 0.01, Color(hex: 0x8a6238))
            b.p([(0.03, -0.54), (0.33, -0.12), (0.03, -0.12)], Color(hex: 0xfbf3e2)); b.p([(0.03, -0.3), (0.2, -0.3), (0.26, -0.21), (0.03, -0.21)], Color(hex: 0xe8604a))
            b.p([(-0.03, -0.46), (-0.22, -0.12), (-0.03, -0.12)], Color(hex: 0xf7d354)); b.p([(-0.012, -0.56), (-0.012, -0.5), (0.1 + sin(t * 5) * 0.01, -0.53)], Color(hex: 0x4fb8a0))
            N2.head(bt, 2, -0.16 * s, (-0.1 - hop) * s, r: 0.1 * s, T: t, look: look, mouth: m, joy: joy > 0 ? 1 : 0)
            b.p([(-0.36, -0.06), (0.38, -0.06), (0.27, 0.11), (-0.26, 0.11)], Color(hex: 0xe8604a)); b.r(-0.38, -0.085, 0.78, 0.05, 0.02, Color(hex: 0xb9483a)); b.e(0.2, 0.02, 0.035, 0.035, Color(hex: 0xfbf3e2))
            for j in 0..<6 { d.e(Double(j) * 0.2 + sin(t * 1.3 + Double(j)) * 0.02, 0.83, 0.12, 0.04, Color(hex: 0x86c6e8)) }
            for j in 0..<5 { d.e(0.1 + Double(j) * 0.22 - sin(t * 1.1 + Double(j)) * 0.02, 0.94, 0.13, 0.04, Color(hex: 0x4a9bcc)) }
            let fp = t > 0 ? (t * 0.45).truncatingRemainder(dividingBy: 1) : 0.42, fx = 0.72 + fp * 0.22, fy = 0.82 - sin(fp * .pi) * 0.2
            let f = d.turned(fx, fy, (fp - 0.5) * 2.2); f.e(0, 0, 0.055, 0.035, Color(hex: 0xf5c93a)); f.p([(-0.04, 0), (-0.09, -0.035), (-0.09, 0.035)], Color(hex: 0xf5c93a)); f.e(0.025, -0.008, 0.008, 0.008, .ink)
        case 3:                                                        // 당근밭 토끼
            bg(0xbfe3f2, 0xeaf7f2); sun(0.84, 0.15); cloud(0.24, 0.16, 0.9)
            d.e(0.5, 1.02, 0.9, 0.42, Color(hex: 0x9ed6a6))
            d.r(0.735, 0.34, 0.05, 0.36, 0.02, Color(hex: 0x8a6238)); for (x, y, r) in [(0.76, 0.3, 0.17), (0.66, 0.38, 0.11), (0.87, 0.38, 0.11)] { d.e(x + sin(t * 1.2) * 0.006, y, r, r, Color(hex: 0x5fbf7a)) }
            for (x, y) in [(0.7, 0.3), (0.83, 0.26), (0.78, 0.4)] { d.e(x, y + (t > 0 ? sin(t * 2 + x * 9) * 0.006 : 0), 0.03, 0.03, Color(hex: 0xe8604a)) }
            d.r(0.04, 0.84, 0.92, 0.12, 0.05, Color(hex: 0xb58a58))
            for (j, x) in [0.14, 0.34, 0.66, 0.86].enumerated() {
                let up = x == 0.34 && t > 0 ? abs(sin(t * 1.3)) * 0.05 : 0
                d.p([(x - 0.04, 0.84 - up), (x + 0.04, 0.84 - up), (x, 0.93 - up)], Color(hex: 0xf28a3a))
                for a in [-0.5, 0.0, 0.5] { d.e(x + sin(a) * 0.05, 0.8 - up - cos(a) * 0.03 + sin(t * 2 + Double(j)) * 0.004, 0.022, 0.05, Color(hex: 0x4fa873), a) }
            }
            N2.buddy(g, 1, 0.36 * s, 0.82 * s, r: 0.13 * s, T: t, look: look, mouth: m, joy: joy > 0 ? 1 : 0, wave: t > 0 ? 0.5 + 0.5 * sin(t * 1.3) : 0, hop: hop * 8, shadow: false)
            let bf = d.turned(0.6 + sin(t * 0.9) * 0.1, 0.5 + cos(t * 1.3) * 0.06, sin(t) * 0.3), fw = t > 0 ? abs(sin(t * 8)) * 0.8 + 0.2 : 1
            for sg in [-1.0, 1.0] { bf.e(sg * 0.03 * fw, 0, 0.035 * fw, 0.045, Color(hex: 0x9a7fd0)) }; bf.r(-0.006, -0.035, 0.012, 0.07, 0.006, .ink)
        case 4:                                                        // 로켓을 탄 여우
            bg(0x27325e, 0x4a4f8f)
            for j in 0..<16 { let x = (Double(j) * 0.618).truncatingRemainder(dividingBy: 1), y = (Double(j) * 0.377).truncatingRemainder(dividingBy: 1); Pen(g: g, k: s).star(x, y, 0.014 + 0.008 * abs(sin(t * 2 + Double(j))), Color(hex: 0xfbf3c8, opacity: 0.85), Double(j)) }
            d.e(0.17, 0.19, 0.11, 0.11, Color(hex: 0xf7d354)); d.e(0.215, 0.165, 0.09, 0.09, Color(hex: 0x2b3763))
            d.e(0.84, 0.82, 0.12, 0.12, Color(hex: 0x4fb8a0)); d.e(0.84, 0.82, 0.19, 0.035, Color(hex: 0xf5aab6), -0.35); d.e(0.8, 0.78, 0.035, 0.025, Color(hex: 0x7fd0bb))
            var rk = g; rk.translateBy(x: (0.46 + sin(t * 1.7) * 0.012) * s, y: (0.5 + bob * 0.015 - hop) * s); rk.rotate(by: .radians(0.3 + sin(t * 1.3) * 0.04)); let r = Pen(g: rk, k: s)
            let fl = 0.14 + (t > 0 ? abs(sin(t * 17)) * 0.07 : 0.03)
            r.p([(-0.09, 0.3), (0.09, 0.3), (0, 0.3 + fl * 1.6)], Color(hex: 0xf28a3a)); r.p([(-0.05, 0.3), (0.05, 0.3), (0, 0.3 + fl)], Color(hex: 0xf7d354))
            for sg in [-1.0, 1.0] { r.p([(sg * 0.12, 0.08), (sg * 0.27, 0.34), (sg * 0.1, 0.28)], Color(hex: 0xe8604a)) }
            r.e(0, 0, 0.17, 0.33, Color(hex: 0xfbf3e2)); r.p([(-0.13, -0.2), (0, -0.42), (0.13, -0.2), (0.1, -0.16), (-0.1, -0.16)], Color(hex: 0xe8604a)); r.r(-0.13, 0.24, 0.26, 0.06, 0.02, Color(hex: 0x4fa3dc))
            r.e(0, -0.01, 0.135, 0.135, Color(hex: 0x4fa3dc)); r.e(0, -0.01, 0.112, 0.112, Color(hex: 0xcfeaf7))
            N2.head(rk, 6, 0, 0.0, r: 0.08 * s, T: t, look: look, mouth: m, joy: joy > 0 ? 1 : 0)
        default:                                                       // 진흙 웅덩이의 돼지
            bg(0xc9e9f4, 0xf2f8e6); sun(0.5, 0.13); cloud(0.84, 0.2, 0.8)
            d.e(0.5, 1.04, 0.95, 0.44, Color(hex: 0xb4dd9a))
            d.r(0.06, 0.3, 0.36, 0.36, 0.02, Color(hex: 0xd9584a)); d.p([(0.03, 0.31), (0.24, 0.14), (0.45, 0.31)], Color(hex: 0xfbf3e2)); d.p([(0.07, 0.3), (0.24, 0.17), (0.41, 0.3)], Color(hex: 0xb9483a))
            d.r(0.17, 0.44, 0.14, 0.22, 0.02, Color(hex: 0xfbf3e2)); d.l([(0.18, 0.45), (0.3, 0.65)], Color(hex: 0xd9584a), 0.014); d.l([(0.3, 0.45), (0.18, 0.65)], Color(hex: 0xd9584a), 0.014); d.e(0.24, 0.26, 0.04, 0.04, Color(hex: 0xfbf3e2))
            for x in stride(from: 0.5, through: 0.98, by: 0.12) { d.r(x, 0.52, 0.03, 0.14, 0.012, Color(hex: 0xfbf3e2)) }; d.r(0.47, 0.56, 0.56, 0.028, 0.012, Color(hex: 0xfbf3e2))
            let sf = d.turned(0.88, 0.7, sin(t * 1.2) * 0.07); sf.l([(0, 0), (0, -0.26)], Color(hex: 0x4fa873), 0.02)
            for j in 0..<8 { let a = Double(j) * TAU / 8 + t * 0.2; sf.e(cos(a) * 0.06, -0.3 + sin(a) * 0.06, 0.04, 0.025, Color(hex: 0xf7d354), a) }; sf.e(0, -0.3, 0.045, 0.045, Color(hex: 0x8a6238))
            d.e(0.5, 0.88, 0.36, 0.09, Color(hex: 0x9a6a44)); d.e(0.44, 0.87, 0.2, 0.04, Color(hex: 0xb58a58))
            N2.buddy(g, 5, 0.5 * s, 0.89 * s, r: 0.125 * s, T: t, look: look, mouth: m, joy: joy > 0 ? 1 : 0, hop: hop * 8, squash: t > 0 ? max(0, sin(t * 3)) * 0.3 : 0, shadow: false)
            for sg in [-1.0, 1.0] { let sp = t > 0 ? abs(sin(t * 3)) : 0.5; d.e(0.5 + sg * (0.2 + sp * 0.07), 0.84 - sp * 0.07, 0.02, 0.026, Color(hex: 0x9a6a44)) }
        }
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        if N2.demo == 99 { N2.iconSheet(ctx, W, H, clock.T); return }
        let T = clock.T, t = tray, s = side, pad = N2.pad(W, H), fr = s * 0.055
        // 방: 벽, 걸레받이, 마룻바닥, 둥근 깔개
        let fy = max(H * 0.1, trayAt(0).minY - fr - s * (wide ? 0.06 : 0.12))
        Backdrops.room(ctx, W, H, wall: 0xf3e9dc, floor: 0xe4c79b, floorY: fy / H)
        for j in 0..<14 { let y = fy + pow(Double(j) / 13, 1.4) * (H + BLEED - fy); ctx.fill(Path(CGRect(x: -BLEED, y: y, width: W + BLEED * 2, height: 2)), with: .color(Color(hex: 0xc9a777, opacity: 0.35))) }
        ctx.fill(Path(CGRect(x: -BLEED, y: fy - 12, width: W + BLEED * 2, height: 12)), with: .color(Color(hex: 0xfbf6ec)))
        for j in 0..<9 { ctx.fill(ellipsePath(W * (0.06 + Double(j) * 0.11), fy * (j % 2 == 0 ? 0.42 : 0.68), 5, 5), with: .color(Color(hex: 0xe8d6c2))) }
        if pad || wide {                                                // 벽에 걸린 그림과 장난감 선반
            let k = min(fy * 0.34, 54.0)
            if k > 16 {
                for (j, x) in [W * 0.14, W * 0.86].enumerated() {
                    let r = CGRect(x: x - k * 0.9, y: fy * 0.5 - k * 0.6, width: k * 1.8, height: k * 1.25)
                    N2.plank(ctx, r, rad: 5, 0xddb987, thick: 3, grain: 0)
                    ctx.fill(Path(roundedRect: r.insetBy(dx: k * 0.14, dy: k * 0.14), cornerRadius: 3), with: .color(Color(hex: j == 0 ? 0xcfe9f2 : 0xfde9c4)))
                    N2.head(ctx, j == 0 ? 8 : 4, r.midX, r.midY + k * 0.08, r: k * 0.33, T: T, seed: Double(j) * 3)
                }
            }
        }
        let rugW = wide ? min(W * 0.98, s * 3.0) : min(W * 1.2, s * 2.1), rugH = wide ? s * 1.42 : (H - fy) * (pad ? 0.8 : 1.02), rcy = wide ? t.midY + s * 0.03 : fy + (H - fy) * (pad ? 0.47 : 0.53)
        ctx.fill(Path(roundedRect: CGRect(x: W / 2 - rugW / 2, y: rcy - rugH / 2, width: rugW, height: rugH), cornerRadius: s * 0.3), with: .color(Color(hex: 0xa9d6cf)))
        ctx.stroke(Path(roundedRect: CGRect(x: W / 2 - rugW / 2, y: rcy - rugH / 2, width: rugW, height: rugH).insetBy(dx: 12, dy: 12), cornerRadius: s * 0.27), with: .color(Color(hex: 0xfbf6ec, opacity: 0.8)), style: StrokeStyle(lineWidth: 5, lineCap: .round, dash: [2, 16]))
        // 구경하는 고양이(쟁반 뒤에 앉아 있다)
        let cp = catPt, cr = clamp(s * 0.085, 22, 40), cj = catJoy < 1.2
        let target = fingers.values.first.map { CGPoint(x: pieces[$0.i].x, y: pieces[$0.i].y) } ?? eye
        for sg in [-1.0, 1.0] { ctx.fill(ellipsePath(cp.x + sg * cr * 0.7, cp.y + cr * 0.55, cr * 0.3, cr * 0.24), with: .color(shade(N2.furs[2], -0.1))) }
        ctx.volume(CGRect(x: cp.x - cr, y: cp.y - cr * 2, width: cr * 2, height: cr * 2)) { l in
            N2.head(l, 2, cp.x, cp.y - cr * 0.55 + cat.x * cr * 0.1 + sin(T * 2) * 1.2, r: cr, T: T, look: N2.look(cp, target, reach: 220), mouth: cj ? 0.8 : 0, joy: cj ? 1 : 0, tilt: cj ? sin(catJoy * 12) * 0.12 : sin(T * 0.9) * 0.04)
        }
        // 쟁반
        var tg = ctx; tg.translateBy(x: t.midX, y: t.midY); tg.rotate(by: .radians(N2.wob(trayWig, 0.5, 26) * 0.025)); tg.translateBy(x: -t.midX, y: -t.midY)
        N2.shadow(tg, t.midX, t.maxY + fr + 8, s * 0.56, 0.12)
        tg.volume(t.insetBy(dx: -fr, dy: -fr)) { l in
            N2.plank(l, t.insetBy(dx: -fr, dy: -fr), rad: fr * 1.3, 0xe8c58e, thick: 8)
            l.fill(Path(roundedRect: t.insetBy(dx: -3, dy: -3), cornerRadius: 9), with: .color(Color(hex: 0xc49a62)))
            l.fill(Path(roundedRect: t, cornerRadius: 7), with: .color(Color(hex: 0xf3e2c0)))
        }
        let well = Path(roundedRect: t, cornerRadius: 7), done = doneT >= 0
        let look = N2.look(CGPoint(x: t.midX, y: t.midY), eye, reach: 200)
        var wg = tg; wg.clip(to: well); wg.translateBy(x: t.minX, y: t.minY)
        if done {                                                       // 살아난 그림
            let pop = 1 + sin(min(1, doneT * 2.2) * .pi) * 0.025
            wg.translateBy(x: s / 2, y: s / 2); wg.scaleBy(x: pop, y: pop); wg.translateBy(x: -s / 2, y: -s / 2)
            Self.scene(wg, pic, s, aliveT, joy: joy < 1.1 ? joy + 0.01 : 0, look: look)
        } else {
            wg.drawLayer { l in l.opacity = 0.2; Self.scene(l, pic, s, 0, joy: 0, look: .zero) }
            wg.fill(Path(CGRect(x: 0, y: 0, width: s, height: 5)), with: .color(Color(hex: 0x8a6238, opacity: 0.22)))    // 움푹한 안쪽 그늘
        }
        let seam = done ? 1 - N2.ease(doneT * 1.6) : 1.0
        if seam > 0.01 {
            for c in 1..<cols { tg.fill(Path(roundedRect: CGRect(x: t.minX + Double(c) * cw - 1.5, y: t.minY + 4, width: 3, height: s - 8), cornerRadius: 1.5), with: .color(Color(hex: 0xb58a58, opacity: 0.55 * seam))) }
            for r in 1..<rows { tg.fill(Path(roundedRect: CGRect(x: t.minX + 4, y: t.minY + Double(r) * ch - 1.5, width: s - 8, height: 3), cornerRadius: 1.5), with: .color(Color(hex: 0xb58a58, opacity: 0.55 * seam))) }
        }
        if hint >= 0, hint < pieces.count, hintT < 2.2, !pieces[hint].home { let h = homeOf(pieces[hint]); N2.glow(ctx, h.x, h.y, min(cw, ch) * 0.55, T, .white.opacity(1 - hintT / 2.2)) }
        // 조각: 들어간 것 먼저, 그다음 흩어진 것(나중에 잡은 것이 위)
        if !done || doneT < 0.7 { for i in order where pieces[i].home { piece(tg, i, T, knob: seam) } }
        for i in order where !pieces[i].home { piece(ctx, i, T, knob: 1) }
        sparks.draw(ctx)
    }

    private func piece(_ ctx: GraphicsContext, _ i: Int, _ T: Double, knob: Double) {
        let p = pieces[i], rs = restScale, h = homeOf(p)
        let far = p.home ? 0 : clamp(hypot(p.x - h.x, p.y - h.y) / (max(cw, ch) * 1.2), 0, 1)
        let sc = (1 - (1 - rs) * far * (1 - p.lift)) * (1 + p.lift * 0.06) * (1 - N2.wob(p.snapT, 0.3, 24) * 0.05)
        let r = CGRect(x: -cw / 2 + 1.5, y: -ch / 2 + 1.5, width: cw - 3, height: ch - 3), rad = min(cw, ch) * 0.1, shape = Path(roundedRect: r, cornerRadius: rad)
        var g = ctx; g.translateBy(x: p.x, y: p.y - p.lift * 10)
        g.rotate(by: .radians(p.a + N2.wob(p.wig, 0.55, 24) * 0.12)); g.scaleBy(x: sc, y: sc)
        if !p.home || p.snapT < 0.3 {
            let dp = 4 + p.lift * 12
            g.fill(Path(roundedRect: r.offsetBy(dx: 0, dy: dp + 4), cornerRadius: rad), with: .color(Color(hex: 0x2f3b55, opacity: 0.16 - p.lift * 0.05)))
            g.fill(Path(roundedRect: r.offsetBy(dx: 0, dy: 5), cornerRadius: rad), with: .color(Color(hex: 0xc49a62)))
        }
        g.fill(shape, with: .color(Color(hex: 0xf3e2c0)))
        var c = g; c.clip(to: shape); c.translateBy(x: -(Double(p.col) + 0.5) * cw, y: -(Double(p.row) + 0.5) * ch)
        Self.scene(c, pic, side, 0, joy: 0, look: .zero)
        if !p.home { g.stroke(Path(roundedRect: r.insetBy(dx: 1, dy: 1), cornerRadius: rad), with: .color(.white.opacity(0.35)), lineWidth: 2) }
        let kr = clamp(min(cw, ch) * 0.09, 8, 13) * knob                // 꼭지
        if kr > 1 {
            g.fill(ellipsePath(0, 3, kr * 1.05, kr * 0.9), with: .color(Color(hex: 0x2f3b55, opacity: 0.22)))
            g.fill(ellipsePath(0, 0, kr, kr), with: .color(Color(hex: Self.stars[pic], opacity: 1))); g.fill(ellipsePath(0, -kr * 0.12, kr * 0.82, kr * 0.8), with: .color(shade(Self.stars[pic], 0.25)))
            g.fill(ellipsePath(-kr * 0.3, -kr * 0.38, kr * 0.26, kr * 0.2), with: .color(.white.opacity(0.7)))
        }
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        idle = 0; eye = phase == .ended ? nil : p
        switch phase {
        case .began:
            if doneT >= 0 {                                             // 살아난 그림을 누르면 대답한다
                if tray.contains(p) { joy = 0; N2.voice([0, 3, 2, 1, 6, 5][pic], [1, 1.2, 0.9].randomElement() ?? 1); sparks.hearts(p.x, p.y - 20, n: 2); Haptic.buzz(7) }
                else { tapElse(p) }
                return
            }
            let grab = max(34, max(cw, ch) * restScale * 0.6)
            if let i = order.reversed().first(where: { !pieces[$0].home && pieces[$0].delay <= 0 && !pieces[$0].held && hypot(pieces[$0].x - p.x, pieces[$0].y - p.y) < grab }) {
                pieces[i].held = true; pieces[i].fx = p.x / W; pieces[i].fy = p.y / H
                fingers[id] = (i, pieces[i].x - p.x, pieces[i].y - p.y - max(cw, ch) * 0.16)   // 손가락 위로 살짝 든다
                order.removeAll { $0 == i }; order.append(i)
                S.wood(PENTA[(i * 3) % 10], 0.4); S.tick(2); Haptic.buzz(5)
            } else if tray.contains(p) {
                let c = clamp(Int((p.x - tray.minX) / cw), 0, cols - 1), r = clamp(Int((p.y - tray.minY) / ch), 0, rows - 1), i = r * cols + c
                if pieces[i].home { pieces[i].wig = 0; S.wood(PENTA[(i * 2 + 1) % 10], 0.5); Haptic.buzz(4) }
                else { hint = i; hintT = 0; pieces[i].wig = 0; pieces[i].vy -= 260; S.glass(PENTA[5], 0.35); Haptic.buzz(3) }   // 빈칸: 그 조각이 폴짝
            } else { tapElse(p) }
        case .moved:
            guard let f = fingers[id] else { return }
            pieces[f.i].fx = p.x / W; pieces[f.i].fy = p.y / H
            fingers[id] = (f.i, f.dx * 0.9, (f.dy + max(cw, ch) * 0.16) * 0.9 - max(cw, ch) * 0.16)   // 잡은 자리 어긋남은 스르르 없앤다
        case .ended:
            guard let f = fingers.removeValue(forKey: id) else { return }
            let i = f.i, h = homeOf(pieces[i])
            pieces[i].held = false
            if hypot(pieces[i].x - h.x, pieces[i].y - h.y) < max(cw, ch) * 0.5 {         // 딸깍
                pieces[i].home = true; pieces[i].snapT = 0; catJoy = 0.5; cat.v = -6; hint = -1
                let n = pieces.filter { $0.home }.count
                S.knock(.wood, 0.9); S.thock(); S.glass(PENTA[min(9, n + 1)], 0.5); Haptic.buzz(9)
                for j in 0..<6 { let a = Double(j) / 6 * TAU; sparks.add(0, h.x + cos(a) * cw * 0.4, h.y + sin(a) * ch * 0.4, vx: cos(a) * 90, vy: sin(a) * 90 - 60, life: 0.6, size: 0.7) }
            } else {
                pieces[i].fx = clamp(pieces[i].x, 30, W - 30) / W; pieces[i].fy = clamp(pieces[i].y, H * 0.1, H - 30) / H
                pieces[i].restA = pieces[i].a + Double.random(in: -0.12...0.12)
                S.wood(196, 0.3); Haptic.buzz(3)
            }
        }
    }
    private func tapElse(_ p: CGPoint) {
        let cp = catPt
        if hypot(p.x - cp.x, p.y - (cp.y - 20)) < 50 { catJoy = 0; cat.v = -10; S.mew(); sparks.hearts(cp.x, cp.y - 60, n: 1); Haptic.buzz(6); return }
        S.wood(PENTA[clamp(Int(p.x / max(1, W) * 5), 0, 9)] * 0.5, 0.3); Haptic.buzz(3); sparks.add(0, p.x, p.y, vy: -90, life: 0.5, size: 0.6)
    }
}

extension Play {
    static let puzzle = Play(id: "puzzle", name: "조각 퍼즐", hint: "조각을 끌어 제자리에 딸깍 맞춰요.", make: { PuzzlePlay() }) { g, t in
        let r = CGRect(x: 14, y: 26, width: 62, height: 56)
        N2.plank(g, r, rad: 8, 0xe8c58e, thick: 4, grain: 0)
        g.fill(Path(roundedRect: r.insetBy(dx: 6, dy: 6), cornerRadius: 4), with: .color(Color(hex: 0xa9daf0)))
        var c = g; c.clip(to: Path(roundedRect: r.insetBy(dx: 6, dy: 6), cornerRadius: 4))
        c.fill(ellipsePath(45, 84, 40, 14), with: .color(Color(hex: 0x9ed6a6)))
        N2.head(c, 0, 45, 56, r: 15, T: t)
        g.fill(Path(CGRect(x: 44.2, y: 32, width: 1.6, height: 44)), with: .color(Color(hex: 0xb58a58, opacity: 0.7)))
        g.fill(Path(CGRect(x: 20, y: 53.2, width: 25, height: 1.6)), with: .color(Color(hex: 0xb58a58, opacity: 0.7)))
        g.fill(Path(roundedRect: CGRect(x: 45, y: 32, width: 25, height: 22), cornerRadius: 3), with: .color(Color(hex: 0xf3e2c0)))   // 빈칸
        let lift = abs(sin(t * 1.6)) * 7                                  // 들어가려는 조각
        var pg = g; pg.translateBy(x: 76, y: 30 - lift + 6); pg.rotate(by: .radians(0.25 - lift * 0.03))
        let pr = CGRect(x: -12.5, y: -11, width: 25, height: 22)
        pg.fill(Path(roundedRect: pr.offsetBy(dx: 0, dy: 3), cornerRadius: 3), with: .color(Color(hex: 0xc49a62)))
        pg.fill(Path(roundedRect: pr, cornerRadius: 3), with: .color(Color(hex: 0xa9daf0)))
        var pc = pg; pc.clip(to: Path(roundedRect: pr, cornerRadius: 3)); N2.head(pc, 0, -12.5, 13, r: 15, T: t)
        pg.fill(ellipsePath(0, 0, 4, 4), with: .color(.coral)); pg.fill(ellipsePath(-1, -1.2, 1.3, 1.1), with: .color(.white.opacity(0.7)))
    }
}
