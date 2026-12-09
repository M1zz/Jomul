import SwiftUI

/// 화석 찾기: 모래 위의 발굴터. 말뚝을 박은 구덩이의 모래를 손가락(붓)으로 문지르면 지나간 자리의 모래가 켜켜이 쓸려 나가고(쓱쓱 소리와 먼지)
/// 공룡 뼈 다섯 개가 드러난다. 다 드러난 뼈는 집어서 뼈대 판의 제자리에 놓을 수 있다. 뼈대가 다 맞춰지면 덜덜 떨다가
/// 살아 있는 꼬마 공룡이 되어 쿵쿵 걸어 나가고, 다른 공룡의 뼈가 묻힌 새 모래밭이 나온다.
/// 공룡은 넷이 돌아가며 나온다: 티라노사우루스, 트리케라톱스, 스테고사우루스, 브라키오사우루스.
final class DigPlay: ToyModel {
    private struct Bone { var kind: Int; var x: Double, y: Double; var rot: Double; var found = false; var placed = false; var t = 9.0 }   // 0 머리, 1 갈비, 2 꼬리, 3·4 다리

    private static let slots: [(Double, Double)] = [(-2.2, -0.7), (-0.2, -0.3), (2.1, -0.1), (-0.9, 0.9), (0.7, 0.9)]
    private var clock = Clock(), sparks = Sparks()
    private var rolls = Rolls()   // 화면이 돌면 새로 짠 뼈대 판과 발굴 구덩이가 굴러서 제자리를 찾는다
    private var W = 0.0, H = 0.0
    private var u: Double { Qe.unit(W, H) }
    private var sand: [Double] = [], cols = 1, rows = 1   // 칸마다 덮인 모래(1 → 0)
    private var bones: [Bone] = []
    private var grabs: [Int: Int] = [:], brush: [Int: (x: Double, y: Double)] = [:]
    private var dino = Int(ProcessInfo.processInfo.environment["JOMUL_DINO"] ?? "") ?? Int.random(in: 0..<4)   // 0 티라노, 1 트리케라, 2 스테고, 3 브라키오 ((확인용) JOMUL_DINO 로 고른다)
    private var doneT = -1.0, step = 0.0, rattle = 9.0, swept = false, brushAt = CGPoint.zero, brushT = 9.0

    private var wide: Bool { W > H * 1.1 }
    private var dig: CGRect {
        if wide { let w = min(W * 0.56, 780), h = min(H * 0.82, 640); return CGRect(x: W * 0.4 + (W * 0.57 - w) / 2, y: H * 0.12 + (H * 0.84 - h) / 2, width: w, height: h) }
        let w = min(W * 0.92, 720), h = min(H * 0.565, 640)
        return CGRect(x: (W - w) / 2, y: H * 0.385 + (H * 0.585 - h) / 2, width: w, height: h)
    }
    private var dx0: Double { dig.minX }
    private var dy0: Double { dig.minY }
    private var dw: Double { dig.width }
    private var dh: Double { dig.height }
    private var sk: Double { wide ? min(H * 0.085, W * 0.043, 50) : min(H * 0.07, W * 0.076, 54) }
    private var board: (x: Double, y: Double) { wide ? (W * 0.2, H * 0.42) : (W / 2, H * 0.215) }
    private var bk: Double { clamp(min(u * 0.085, min(dw / (wide ? 3 : 2), dh / (wide ? 2 : 3)) * 0.28), 26, 56) }
    private var br: Double { clamp(u * 0.08, 30, 46) }
    private func slot(_ kind: Int) -> (x: Double, y: Double) { (board.x + Self.slots[kind].0 * sk, board.y + Self.slots[kind].1 * sk) }
    private func cell(_ i: Int) -> (x: Double, y: Double) {
        (dx0 + (Double(i % cols) + 0.5) * dw / Double(cols), dy0 + (Double(i / cols) + 0.5) * dh / Double(rows))
    }
    private func onBoard(_ x: Double, _ y: Double) -> Bool { abs(x - board.x) < sk * 4.3 && abs(y - board.y) < sk * 2.5 }

    private func fresh() {
        cols = max(1, Int(dw / 22)); rows = max(1, Int(dh / 22))
        sand = [Double](repeating: 1, count: cols * rows)
        let zc = wide ? 3 : 2, zr = 6 / zc, zw = dw / Double(zc), zh = dh / Double(zr)
        bones = zip(0..<5, (0..<6).shuffled()).map { kind, z in
            Bone(kind: kind, x: dx0 + (Double(z % zc) + 0.5 + Double.random(in: -0.1...0.1)) * zw,
                 y: dy0 + (Double(z / zc) + 0.5 + Double.random(in: -0.08...0.08)) * zh, rot: Double.random(in: -0.5...0.5))
        }
        grabs = [:]; brush = [:]; doneT = -1
        if Qe.demo > 0 {   // (확인용) 1: 반쯤 파서 뼈 둘을 찾은 모습, 2: 뼈대를 다 맞춘 뒤
            for j in 0..<(Qe.demo == 1 ? 2 : 5) {
                for i in sand.indices { let c = cell(i), d = hypot(c.x - bones[j].x, c.y - bones[j].y); if d < bk * 2.1 { sand[i] = min(sand[i], clamp((d - bk * 1.1) / bk, 0, 1)) } }
                bones[j].found = true
                if j == 0 || Qe.demo == 2 { bones[j].placed = true; bones[j].x = slot(j).x; bones[j].y = slot(j).y }
            }
            swept = true
            if Qe.demo == 2 { doneT = 1.5 }
        }
    }

    func tick(_ date: Date, _ size: CGSize) {
        if sand.isEmpty || abs(W - size.width) > 1 || abs(H - size.height) > 1 { W = size.width; H = size.height; fresh() }
        let dt = clock.step(date); sparks.tick(dt)
        rolls.track(size, dt, [CGPoint(x: board.x, y: board.y), CGPoint(x: dig.midX, y: dig.midY)], r: sk * 2)
        rattle += dt; brushT += dt
        for i in bones.indices { bones[i].t += dt }
        guard doneT >= 0 else { return }
        let before = doneT
        doneT += dt
        if Qe.demo == 2 { doneT = min(doneT, 1.9) }
        if doneT < 1, Int(before * 12) != Int(doneT * 12) { S.tick(Int(doneT * 12) % 5) }   // 달그락달그락
        if before < 1, doneT >= 1 {   // 펑! 살아났다
            Cheer.win(&sparks, board.x, board.y); S.boing(PENTA[0] / 2, 0.7)
            for _ in 0..<8 { sparks.add(6, board.x + Double.random(in: -sk * 2...sk * 2), board.y + Double.random(in: -sk...sk), vy: -30, life: 0.8) }
        }
        if doneT > 1.3, Int(before * 3) != Int(doneT * 3) { S.drum(62, 0.55); Haptic.buzz(8) }   // 쿵쿵
        if doneT > 4.2 { dino = (dino + 1) % 4; fresh() }   // 다음 공룡
    }

    /// (x, y) 둘레의 모래를 쓸어 낸다. 모래밭 밖이면 false
    private func sweep(_ x: Double, _ y: Double, _ amt: Double) -> Bool {
        guard doneT < 0, dig.insetBy(dx: -br * 0.5, dy: -br * 0.5).contains(CGPoint(x: x, y: y)) else { return false }
        swept = true
        for i in sand.indices where sand[i] > 0 {
            let c = cell(i), d = hypot(c.x - x, c.y - y)
            if d < br { sand[i] = max(0, sand[i] - amt * (1 - d * d / (br * br))) }
        }
        for j in bones.indices where !bones[j].found && hypot(bones[j].x - x, bones[j].y - y) < bk * 2.5 {
            var sum = 0.0, n = 0.0
            for i in sand.indices { let c = cell(i); if hypot(c.x - bones[j].x, c.y - bones[j].y) < bk { sum += sand[i]; n += 1 } }
            guard n > 0, sum / n < 0.25 else { continue }
            bones[j].found = true; bones[j].t = 0   // 다 드러났다
            S.glass(PENTA[5 + j], 0.5); S.pop(); Haptic.buzz(9)
            sparks.burst(bones[j].x, bones[j].y, n: 8, speed: 150)
        }
        return true
    }

    // MARK: 그리기
    private func bone(_ d: Pen, _ kind: Int, _ c: Color, _ hole: Color) {
        switch (kind, dino) {
        // 머리
        case (0, 1):   // 트리케라톱스: 목 방패와 뿔 셋, 부리
            d.e(0.55, -0.18, 0.62, 0.8, c); d.e(0.72, -0.2, 0.15, 0.32, hole)
            d.p([(-0.3, -0.25), (-0.8, -1.05), (0.05, -0.4)], c); d.p([(0.0, -0.35), (-0.3, -1.1), (0.35, -0.45)], c)
            d.e(-0.25, 0.08, 0.75, 0.48, c); d.p([(-0.8, -0.2), (-1.3, 0.3), (-0.75, 0.45)], c); d.p([(-0.85, -0.1), (-1.0, -0.6), (-0.6, -0.2)], c)
            d.e(-0.2, 0.0, 0.16, 0.16, hole)
        case (0, 2):   // 스테고사우루스: 작고 길쭉한 머리
            d.e(0.15, -0.05, 0.8, 0.42, c); d.r(-1.1, -0.15, 0.9, 0.4, 0.18, c); d.e(0.25, -0.1, 0.16, 0.16, hole); d.e(-0.9, -0.02, 0.06, 0.06, hole)
            for x in [-0.9, -0.65, -0.4, -0.15] { d.p([(x, 0.22), (x + 0.16, 0.22), (x + 0.08, 0.38)], c) }
        case (0, 3):   // 브라키오사우루스: 볏이 솟은 작은 머리와 긴 목뼈
            for j in 0..<5 { let f = Double(j); d.e(1.0 - f * 0.32, 0.62 - f * 0.26, 0.2, 0.17, c) }
            d.e(-0.62, -0.55, 0.5, 0.3, c); d.e(-0.45, -0.8, 0.26, 0.24, c); d.e(-0.5, -0.72, 0.1, 0.1, hole); d.e(-0.9, -0.5, 0.05, 0.05, hole)
        case (0, _):
            d.r(-1.15, -0.1, 1.0, 0.55, 0.2, c); d.e(0.1, -0.05, 0.8, 0.62, c); d.e(0.15, -0.15, 0.2, 0.2, hole); d.e(-0.95, 0.05, 0.06, 0.06, hole)
            for x in [-0.95, -0.7, -0.45] { d.p([(x, 0.4), (x + 0.2, 0.4), (x + 0.1, 0.62)], c) }
        // 몸통
        case (1, 1):   // 통통한 갈비와 엉덩뼈
            d.l([(-1.1, -0.45), (1.0, -0.45)], c, 0.28); d.e(1.0, -0.32, 0.3, 0.26, c)
            for x in [-0.8, -0.4, 0.0, 0.4] { d.l([(x, -0.45), (x - 0.2, 0.15), (x, 0.66)], c, 0.17) }
        case (1, 2):   // 등에 솟은 골판
            d.l([(-1.1, -0.2), (1.1, -0.2)], c, 0.24)
            for (x, h) in [(-0.8, 0.42), (-0.27, 0.62), (0.27, 0.62), (0.8, 0.42)] { d.p([(x, -0.38 - h * 1.3), (x + 0.25, -0.38 - h * 0.5), (x, -0.3), (x - 0.25, -0.38 - h * 0.5)], c) }
            for x in [-0.7, -0.25, 0.2, 0.65] { d.l([(x, -0.2), (x - 0.1, 0.3), (x + 0.04, 0.66)], c, 0.15) }
        case (1, 3):   // 크고 둥근 갈비통
            d.l([(-1.15, -0.3), (0, -0.62), (1.15, -0.3)], c, 0.26)
            for (x, y) in [(-0.8, -0.4), (-0.4, -0.52), (0.0, -0.6), (0.4, -0.52), (0.8, -0.4)] { d.l([(x, y), (x - 0.16, 0.2), (x + 0.04, 0.72)], c, 0.15) }
        case (1, _):
            d.l([(-1.1, -0.45), (1.1, -0.45)], c, 0.26)
            for x in [-0.75, -0.25, 0.25, 0.75] { d.l([(x, -0.45), (x - 0.12, 0.2), (x + 0.05, 0.62)], c, 0.16) }
        // 꼬리
        case (2, 1): for j in 0..<4 { let f = Double(j); d.e(-0.75 + f * 0.5, f * 0.08, 0.3 - f * 0.05, 0.26 - f * 0.045, c) }   // 짧고 굵다
        case (2, 2):   // 끝에 가시 넷
            for j in 0..<4 { let f = Double(j); d.e(-0.95 + f * 0.44, f * 0.05, 0.25 - f * 0.03, 0.21 - f * 0.025, c) }
            for (x, s) in [(0.62, -1.0), (0.95, -1.0), (0.62, 1.0), (0.95, 1.0)] { d.p([(x - 0.1, 0.14), (x + 0.1, 0.14), (x + 0.22, 0.14 + s * 0.72)], c) }
        case (2, 3): for j in 0..<7 { let f = Double(j); d.e(-1.1 + f * 0.37, sin(f * 0.5) * 0.18, 0.2 - f * 0.018, 0.17 - f * 0.016, c) }   // 길고 가늘다
        case (2, _): for j in 0..<5 { let f = Double(j); d.e(-0.9 + f * 0.46, f * 0.07, 0.27 - f * 0.035, 0.23 - f * 0.03, c) }
        // 다리
        case (_, 1):   // 짧고 튼튼하다
            d.l([(0, -0.5), (0, 0.42)], c, 0.36); d.l([(0.05, 0.55), (-0.5, 0.6)], c, 0.28)
            for s in [-1.0, 1.0] { d.e(s * 0.19, -0.58, 0.22, 0.22, c) }
        case (_, 3):   // 기둥처럼 길다
            d.l([(0, -0.95), (0, 0.6)], c, 0.28); d.l([(0, 0.72), (-0.4, 0.76)], c, 0.26)
            for s in [-1.0, 1.0] { d.e(s * 0.16, -1.0, 0.19, 0.19, c) }
        default:
            d.l([(0, -0.7), (0, 0.5)], c, 0.26); d.l([(0, 0.6), (-0.55, 0.68)], c, 0.24)
            for s in [-1.0, 1.0] { d.e(s * 0.15, -0.78, 0.18, 0.18, c) }
        }
    }
    /// 살아난 꼬마 공룡(발밑이 0, 왼쪽을 본다). 스테고사우루스는 마을의 그 공룡 그대로
    private func alive(_ ctx: GraphicsContext, _ x: Double, _ y: Double, k: Double, flip: Bool, sy: Double) {
        guard dino != 2 else { ctx.thing(.dino, x, y, k: k, t: clock.T, flip: flip, sy: sy); return }
        Qe.shadow(ctx, x, y, k * 0.9, o: 0.12)
        var g = ctx; g.translateBy(x: x, y: y); g.scaleBy(x: flip ? -1 : 1, y: sy)
        let d = Pen(g: g, k: k)
        switch dino {
        case 0:   // 티라노사우루스: 큰 머리로 우뚝 선다
            let c = Color(hex: 0x6fae7c), dk = Color(hex: 0x5a9468)
            d.p([(0.35, -0.75), (1.3, -0.35), (0.35, -0.3)], c)
            for x in [-0.15, 0.3] { d.r(x - 0.14, -0.5, 0.28, 0.5, 0.1, dk); d.r(x - 0.26, -0.12, 0.36, 0.12, 0.06, dk) }
            d.e(0.1, -0.85, 0.55, 0.6, c); d.e(0.0, -0.7, 0.32, 0.36, Color(hex: 0xd8ebb8))
            d.e(-0.5, -1.6, 0.6, 0.42, c); d.r(-1.12, -1.55, 0.7, 0.36, 0.16, c)
            for x in [-0.98, -0.78, -0.58] { d.p([(x, -1.22), (x + 0.14, -1.22), (x + 0.07, -1.08)], .white) }
            d.l([(-0.35, -1.0), (-0.62, -0.88)], dk, 0.1)
            d.eyes(-0.45, -1.72, 0.0, 0.06); d.blush(-0.3, -1.52, 0.0)
        case 1:   // 트리케라톱스: 방패와 뿔 셋
            let c = Color(hex: 0xe7a868), dk = Color(hex: 0xcf8d50)
            d.p([(0.6, -0.7), (1.35, -0.45), (0.6, -0.3)], c)
            for x in [-0.4, -0.05, 0.35, 0.65] { d.r(x - 0.12, -0.4, 0.24, 0.4, 0.1, dk) }
            d.e(0.2, -0.7, 0.8, 0.48, c); d.e(0.2, -0.52, 0.5, 0.24, Color(hex: 0xf7dfb4))
            d.e(-0.5, -1.0, 0.42, 0.58, .coral); d.e(-0.5, -1.0, 0.28, 0.42, Color(hex: 0xf4b9a4))
            d.e(-0.85, -0.82, 0.48, 0.36, c); d.p([(-1.2, -0.9), (-1.42, -0.7), (-1.15, -0.62)], dk)
            d.p([(-0.78, -1.1), (-0.95, -1.62), (-0.58, -1.12)], .white); d.p([(-1.12, -0.98), (-1.25, -1.3), (-0.98, -1.02)], .white)
            d.eyes(-0.92, -0.88, 0.0, 0.055); d.smile(-1.1, -0.72, 0.07); d.blush(-0.72, -0.72, 0.0)
        default:  // 브라키오사우루스: 목이 길다
            let c = Color(hex: 0x7fb3d6), dk = Color(hex: 0x669bc0)
            d.l([(0.5, -0.7), (1.0, -0.45), (1.45, -0.15)], c, 0.26)
            for x in [-0.35, 0.0, 0.3, 0.6] { d.r(x - 0.12, -0.5, 0.24, 0.5, 0.1, dk) }
            d.e(0.12, -0.78, 0.72, 0.46, c); d.e(0.12, -0.62, 0.46, 0.24, Color(hex: 0xd6ebf4))
            d.l([(-0.35, -0.95), (-0.6, -1.6), (-0.68, -2.25)], c, 0.3); d.e(-0.82, -2.36, 0.34, 0.24, c); d.e(-0.66, -2.56, 0.16, 0.14, c)
            for y in [-1.3, -1.7, -2.05] { d.e(-0.42 + y * 0.09, y, 0.07, 0.07, dk) }
            d.eyes(-0.86, -2.42, 0.0, 0.05); d.smile(-0.98, -2.28, 0.07); d.blush(-0.78, -2.3, 0.0)
        }
    }
    /// 뼈 하나: 아래로 살짝 어긋난 그늘 위에 밝은 뼈를 겹쳐 도톰하게
    private func drawBone(_ ctx: GraphicsContext, _ b: Bone, k: Double, lift: Double = 0) {
        let T = clock.T, free = b.found && !b.placed && lift == 0, pop = b.found ? Qe.squash(b.t, amp: 0.2) : 0
        if free { Qe.glow(ctx, b.x, b.y, k * 1.5, .white, t: T + Double(b.kind), o: 0.6) }
        if lift > 0 { Qe.shadow(ctx, b.x, b.y + k * 0.5, k * 1.0, o: 0.12) }
        var g = ctx
        g.translateBy(x: b.x, y: b.y - lift); g.rotate(by: .radians(b.placed ? 0 : b.rot + (free ? sin(T * 4 + Double(b.kind)) * 0.07 : 0) + (lift > 0 ? sin(T * 9) * 0.05 : 0))); g.scaleBy(x: 1 + pop, y: 1 - pop)
        var sh = g; sh.translateBy(x: 0, y: k * 0.09)
        bone(Pen(g: sh, k: k), b.kind, Color(hex: 0xcbbf9f), Color(hex: 0xcbbf9f))
        bone(Pen(g: g, k: k), b.kind, Color(hex: 0xfbf6ea), Color(hex: 0x8a6a4a))
    }
    /// 붓: 털끝이 (x, y)에 닿는다
    private func drawBrush(_ ctx: GraphicsContext, _ x: Double, _ y: Double, rot: Double, k: Double) {
        var g = ctx
        g.translateBy(x: x, y: y); g.rotate(by: .radians(rot))
        let d = Pen(g: g, k: k)
        d.p([(-0.42, 0), (0.42, 0), (0.34, -0.75), (-0.34, -0.75)], Color(hex: 0xf0d48a)); d.p([(0.1, 0), (0.42, 0), (0.34, -0.75), (0.1, -0.75)], .black.opacity(0.1))
        for x in [-0.2, 0.0, 0.2] { d.l([(x, -0.08), (x, -0.6)], Color(hex: 0xd9b96a), 0.04) }
        d.r(-0.4, -1.05, 0.8, 0.36, 0.08, Color(hex: 0xaab4bd)); d.r(-0.4, -1.05, 0.8, 0.12, 0.05, .white.opacity(0.4))
        d.r(-0.24, -2.6, 0.48, 1.6, 0.22, .coral); d.r(-0.14, -2.4, 0.1, 1.0, 0.05, .white.opacity(0.35)); d.e(0, -2.42, 0.07, 0.07, Color(hex: 0xb9483a))
    }

    /// 뼈대 판: 이젤에 세운 남색 판. 빈 자리는 옅은 그림자, 놓인 뼈는 환하게
    private func drawBoard(_ ctx: GraphicsContext) {
        let T = clock.T, b = board, sk = self.sk
        let jx = doneT >= 0 && doneT < 1 ? sin(doneT * 50) * 4 : rattle < 0.3 ? sin(rattle * 40) * 3 : 0
        let r = Qe.box(b.x, b.y, sk * 7.6, sk * 3.9)
        Qe.shadow(ctx, b.x, r.maxY + sk * 0.72, sk * 3.6, o: 0.1)
        for s in [-1.0, 1.0] {                                               // 이젤 다리
            ctx.stroke(Path { $0.move(to: CGPoint(x: b.x + s * sk * 2.6, y: r.maxY - sk * 0.4)); $0.addLine(to: CGPoint(x: b.x + s * sk * 3.2, y: r.maxY + sk * 0.7)) }, with: .color(Color(hex: 0x9a744a)), style: StrokeStyle(lineWidth: max(7, sk * 0.2), lineCap: .round))
        }
        Qe.wood(ctx, r.insetBy(dx: -sk * 0.2, dy: -sk * 0.2), radius: sk * 0.55, .beech, grain: false, under: 6)
        ctx.fill(Path(roundedRect: r, cornerRadius: sk * 0.4), with: .color(Color(hex: 0x4a5a78)))
        ctx.fill(Path(roundedRect: CGRect(x: r.minX, y: r.minY, width: r.width, height: sk * 0.5), cornerRadius: sk * 0.4), with: .color(.white.opacity(0.06)))
        guard doneT < 1 else { return }
        let holding = Set(grabs.values.map { bones[$0].kind })
        for kind in 0..<5 {
            let s = slot(kind), placed = bones.first { $0.kind == kind && $0.placed }
            if let p = placed {
                let pop = Qe.squash(p.t, amp: 0.2)
                var g = ctx; g.translateBy(x: s.x + jx, y: s.y); g.scaleBy(x: 1 + pop, y: 1 - pop)
                bone(Pen(g: g, k: sk), kind, Color(hex: 0xfbf6ea), Color(hex: 0x4a5a78))
            } else {
                if holding.contains(kind) { Qe.glow(ctx, s.x, s.y, sk * 1.5, .mustard, t: T, o: 0.6) }   // 든 뼈가 갈 자리가 빛난다
                let c = Color(hex: 0x6a7b99).opacity(0.75 + 0.25 * sin(T * 2 + Double(kind)))
                bone(ctx.pen(s.x, s.y, k: sk), kind, c, c)
            }
        }
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0, !sand.isEmpty else { return }
        let T = clock.T, sk = self.sk
        Backdrops.plain(ctx, W, H, 0xf3dfb4)                                  // 모래 한 색
        let easel = rolls.on(ctx, 0), pitC = rolls.on(ctx, 1)
        drawBoard(easel)
        if doneT >= 1 {   // 꼬마 공룡이 쿵쿵 걸어 나간다
            let go = max(0, doneT - 1.3), b = board
            alive(easel, b.x + go * W * 0.3, b.y + sk * 1.6 - abs(sin(go * 9.4)) * sk * 0.3, k: sk * 1.6, flip: go > 0, sy: 1 + Qe.squash(doneT - 1, amp: 0.2))
        }
        // 발굴 구덩이: 나무 틀 → 바닥 → 아직 묻힌 뼈 → 흙 두 겹 → 드러난 뼈
        let pit = Path(roundedRect: dig, cornerRadius: 16)
        pitC.fill(Path(roundedRect: dig.insetBy(dx: -12, dy: -12).offsetBy(dx: 0, dy: 5), cornerRadius: 26), with: .color(.black.opacity(0.1)))
        Qe.wood(pitC, dig.insetBy(dx: -12, dy: -12), radius: 26, .beech, grain: false, under: 5)
        pitC.fill(pit, with: .color(Color(hex: 0x8f6a44)))
        var g = pitC
        g.clip(to: pit)
        for i in 0..<10 { let f = Double(i); g.fill(ellipsePath(dig.minX + dig.width * ((f * 0.618 + 0.2).truncatingRemainder(dividingBy: 1)), dig.minY + dig.height * ((f * 0.37 + 0.13).truncatingRemainder(dividingBy: 1)), 9, 6, f), with: .color(Color(hex: 0x7a5836, opacity: 0.7))) }
        for b in bones where !b.found { drawBone(g, b, k: bk) }
        let cw = dw / Double(cols), ch = dh / Double(rows), r = max(cw, ch) * 0.78
        var mid = Path(), top = Path(), dots = Path()
        for i in sand.indices where sand[i] > 0.02 {
            let c = cell(i), v = sand[i], box = CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)
            if v >= 0.5 { mid.addEllipse(in: box) } else { g.fill(Path(ellipseIn: box), with: .color(Color(hex: 0xcf9f62, opacity: v * 2))) }
        }
        g.fill(mid, with: .color(Color(hex: 0xcf9f62)))
        for i in sand.indices where sand[i] > 0.5 {
            let c = cell(i), v = sand[i], box = CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)
            if v > 0.97 { top.addEllipse(in: box); if i % 7 == 3 { dots.addEllipse(in: CGRect(x: c.x - 2 + Double(i % 5), y: c.y - 2, width: 4.5, height: 3.5)) } }
            else { g.fill(Path(ellipseIn: box), with: .color(Color(hex: 0xedd6a2, opacity: v * 2 - 1))) }
        }
        g.fill(top, with: .color(Color(hex: 0xedd6a2)))
        var rp = g; rp.clip(to: top)                                         // 안 건드린 모래의 물결 무늬(쓸면 같이 사라진다)
        for i in 0..<Int(dh / 46) + 1 {
            var l = Path(); let y = dig.minY + 30 + Double(i) * 46, x0 = dig.minX + dig.width * (0.08 + 0.5 * (Double(i) * 0.618).truncatingRemainder(dividingBy: 1)), w = dig.width * 0.3
            l.move(to: CGPoint(x: x0, y: y)); l.addCurve(to: CGPoint(x: x0 + w, y: y), control1: CGPoint(x: x0 + w * 0.3, y: y - 9), control2: CGPoint(x: x0 + w * 0.7, y: y + 9))
            rp.stroke(l, with: .color(Color(hex: 0xdcc288, opacity: 0.8)), style: StrokeStyle(lineWidth: 4, lineCap: .round))
            rp.stroke(l.applying(CGAffineTransform(translationX: -w * 0.45, y: 21)), with: .color(.white.opacity(0.35)), style: StrokeStyle(lineWidth: 3.5, lineCap: .round))
        }
        g.fill(dots, with: .color(Color(hex: 0xcfb07a)))
        g.fill(Path(CGRect(x: dig.minX, y: dig.minY, width: dig.width, height: 10)), with: .linearGradient(Gradient(colors: [.black.opacity(0.16), .black.opacity(0)]), startPoint: CGPoint(x: 0, y: dig.minY), endPoint: CGPoint(x: 0, y: dig.minY + 10)))
        // 모서리 말뚝
        for (fx, fy) in [(0.0, 0.0), (1.0, 0.0), (0.0, 1.0), (1.0, 1.0)] {
            let x = dig.minX - 6 + (dig.width + 12) * fx, y = dig.minY - 6 + (dig.height + 12) * fy
            pitC.fill(ellipsePath(x, y + 3, 9, 9), with: .color(.black.opacity(0.12))); pitC.fill(ellipsePath(x, y, 8, 8), with: .color(.coral)); pitC.fill(ellipsePath(x - 2, y - 2, 3, 2), with: .color(.white.opacity(0.5)))
        }
        let held = Set(grabs.values)
        for (i, b) in bones.enumerated() where b.found && !b.placed && !held.contains(i) { drawBone(pitC, b, k: bk) }
        for i in held { drawBone(ctx, bones[i], k: bk * 1.18, lift: 36) }
        // 붓: 쉴 때는 구덩이 모서리에 놓여 있고, 문지르면 손끝 위에서 쓱쓱
        let bks = clamp(u * 0.075, 28, 42)
        if brush.isEmpty {
            if brushT < 0.25 { drawBrush(ctx, brushAt.x, brushAt.y - 8, rot: 0.5, k: bks) }
            else if doneT < 0 {
                let x = dig.maxX - bks * 1.1, y = dig.minY + bks * 2.0
                if !swept { Qe.glow(pitC, x - bks * 0.3, y - bks * 0.9, bks * 2.1, .mustard, t: T, o: 0.6) }
                drawBrush(pitC, x, y + (swept ? 0 : sin(T * 3.2) * 4), rot: -0.6 + (swept ? 0 : sin(T * 3.2) * 0.12), k: bks)
            }
        } else {
            for b in brush.values where dig.insetBy(dx: -br, dy: -br).contains(CGPoint(x: b.x, y: b.y)) { drawBrush(ctx, b.x, b.y - 8, rot: 0.5 + sin(T * 24) * 0.14, k: bks) }
        }
        sparks.draw(ctx)
    }

    // MARK: 손
    private func dust(_ x: Double, _ y: Double) {
        for _ in 0..<2 { sparks.add(3, x, y, vx: Double.random(in: -90...90), vy: -130, life: 0.5, c: Color(hex: 0xd9bd85), size: 0.8) }
        sparks.add(6, x, y - 6, vx: Double.random(in: -30...30), vy: -30, life: 0.5, size: 0.5)
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        let x = Double(p.x), y = Double(p.y)
        switch phase {
        case .began:
            let held = Set(grabs.values)
            if doneT < 0, let i = bones.indices.first(where: { bones[$0].found && !bones[$0].placed && !held.contains($0) && hypot(x - bones[$0].x, y - bones[$0].y) < max(40, bk * 1.1) }) {
                grabs[id] = i; S.pop(); Haptic.buzz(6); return
            }
            brush[id] = (x, y); brushAt = CGPoint(x: x, y: y)
            if sweep(x, y, 0.5) { S.crunch(0.25); dust(x, y); Haptic.buzz(4) }
            else if onBoard(x, y) { rattle = 0; S.wood(PENTA[Int(x / max(1, W) * 8) % 8], 0.5); Haptic.buzz(4) }   // 뼈대 판: 달그락
            else { S.crunch(0.15); Haptic.buzz(3); dust(x, y) }                                                  // 맨 모래: 폴폴
        case .moved:
            if let i = grabs[id] { bones[i].x = x; bones[i].y = y; return }
            guard let b = brush[id] else { return }
            let d = hypot(x - b.x, y - b.y)
            brush[id] = (x, y); brushAt = CGPoint(x: x, y: y)
            guard sweep(x, y, d * 0.03) else { return }
            step += d
            if step > 30 { step = 0; S.crunch(clamp(d * 0.02, 0.1, 0.24)); dust(x, y); Haptic.buzz(4) }
        case .ended:
            if brush.removeValue(forKey: id) != nil { brushT = 0 }
            guard let i = grabs.removeValue(forKey: id) else { return }
            let s = slot(bones[i].kind), by = bones[i].y - 36
            if onBoard(bones[i].x, by) || hypot(bones[i].x - s.x, by - s.y) < sk * 1.8 {   // 뼈대 판에 놓으면 제자리에 척
                bones[i].placed = true; bones[i].x = s.x; bones[i].y = s.y; bones[i].t = 0
                let n = bones.filter { $0.placed }.count
                Cheer.good(n); S.knock(.wood, 0.5); sparks.burst(s.x, s.y, n: 6, speed: 120)
                if n == 5 { doneT = 0 }
            } else {   // 모래밭 아무 데나 내려놓아도 된다
                bones[i].x = clamp(bones[i].x, dx0 + bk, (dx0 + dw) - bk); bones[i].y = clamp(by, dy0 + bk, (dy0 + dh) - bk); bones[i].t = 0
                S.thock()
            }
        }
    }
}

extension Play {
    static let dig = Play(id: "dig", name: "화석 찾기", hint: "모래를 문질러 뼈를 찾고 제자리에 놓아요.", make: { QeHost.make { DigPlay() } }) { g, t in
        let d = g.pen(50, 84, k: 20), c = Color(hex: 0xfbf6ea), sweep = sin(t * 3)
        d.e(0, -0.35, 2.0, 0.66, Color(hex: 0xd9b57c)); d.e(0, -0.42, 1.9, 0.6, Color(hex: 0xedd6a2)); d.e(-0.1, -0.42, 1.25, 0.36, Color(hex: 0x8f6a44))   // 모래밭과 판 자리
        let b = d.turned(-0.1, -0.44, -0.2)
        b.l([(-0.7, 0), (0.7, 0)], c, 0.26); for s in [-1.0, 1.0] { for q in [-0.14, 0.14] { b.e(s * 0.75, q, 0.17, 0.17, c) } }                       // 드러난 뼈
        let br = d.turned(0.75 + sweep * 0.5, -0.5, 0.45 + sweep * 0.2)                                                                              // 쓱쓱 붓
        br.p([(-0.26, 0), (0.26, 0), (0.2, -0.5), (-0.2, -0.5)], Color(hex: 0xf0d48a)); br.r(-0.24, -0.72, 0.48, 0.24, 0.05, Color(hex: 0xaab4bd)); br.r(-0.14, -1.9, 0.28, 1.2, 0.14, .coral)
        d.e(0.75 + sweep * 0.5, -0.38, 0.14, 0.08, Color(hex: 0xedd6a2, opacity: 0.8))
        d.star(-1.2, -1.5, 0.22 + 0.08 * sin(t * 5), .mustard, t)
    }
}
