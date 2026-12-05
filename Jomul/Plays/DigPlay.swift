import SwiftUI

/// 화석 찾기: 모래밭을 손가락으로 문지르면 지나간 자리의 모래가 쓸려 나가고(쓱쓱 소리와 먼지) 공룡 뼈 다섯 개가 드러난다.
/// 다 드러난 뼈는 집어서 위쪽 뼈대 그림의 제자리에 놓을 수 있다. 뼈대가 다 맞춰지면 덜덜 떨다가
/// 살아 있는 꼬마 공룡이 되어 쿵쿵 걸어 나가고, 뼈가 다르게 묻힌 새 모래밭이 나온다.
final class DigPlay: ToyModel {
    private struct Bone { var kind: Int; var x: Double, y: Double; var rot: Double; var found = false; var placed = false }   // 0 머리, 1 갈비, 2 꼬리, 3·4 다리

    private static let slots: [(Double, Double)] = [(-2.2, -0.7), (-0.2, -0.3), (2.1, -0.1), (-0.9, 0.9), (0.7, 0.9)]
    private var clock = Clock(), sparks = Sparks()
    private var W = 0.0, H = 0.0
    private var u: Double { min(W, H) }
    private var sand: [Double] = [], cols = 1, rows = 1   // 칸마다 덮인 모래(1 → 0)
    private var bones: [Bone] = []
    private var grabs: [Int: Int] = [:], brush: [Int: (x: Double, y: Double)] = [:]
    private var doneT = -1.0, step = 0.0, rattle = 9.0

    private var dx0: Double { W * 0.03 }
    private var dy0: Double { H * 0.37 }
    private var dw: Double { W * 0.94 }
    private var dh: Double { H * 0.6 }
    private var dig: CGRect { CGRect(x: dx0, y: dy0, width: dw, height: dh) }
    private var sk: Double { min(H * 0.075, W * 0.085) }
    private var bk: Double { min(u * 0.085, min(dw / (W > H ? 3 : 2), dh / (W > H ? 2 : 3)) * 0.28) }
    private var br: Double { max(28, u * 0.075) }
    private func slot(_ kind: Int) -> (x: Double, y: Double) { (W / 2 + Self.slots[kind].0 * sk, H * 0.21 + Self.slots[kind].1 * sk) }
    private func cell(_ i: Int) -> (x: Double, y: Double) {
        (dx0 + (Double(i % cols) + 0.5) * dw / Double(cols), dy0 + (Double(i / cols) + 0.5) * dh / Double(rows))
    }

    private func fresh() {
        cols = max(1, Int(dw / 22)); rows = max(1, Int(dh / 22))
        sand = [Double](repeating: 1, count: cols * rows)
        let zc = W > H ? 3 : 2, zr = 6 / zc, zw = dw / Double(zc), zh = dh / Double(zr)
        bones = zip(0..<5, (0..<6).shuffled()).map { kind, z in
            Bone(kind: kind, x: dx0 + (Double(z % zc) + 0.5 + Double.random(in: -0.12...0.12)) * zw,
                 y: dy0 + (Double(z / zc) + 0.5 + Double.random(in: -0.1...0.1)) * zh, rot: Double.random(in: -0.5...0.5))
        }
        grabs = [:]; brush = [:]; doneT = -1
    }

    func tick(_ date: Date, _ size: CGSize) {
        if sand.isEmpty || abs(W - size.width) > 1 || abs(H - size.height) > 1 { W = size.width; H = size.height; fresh() }
        let dt = clock.step(date); sparks.tick(dt)
        rattle += dt
        guard doneT >= 0 else { return }
        let before = doneT
        doneT += dt
        if doneT < 1, Int(before * 12) != Int(doneT * 12) { S.tick(Int(doneT * 12) % 5) }   // 달그락달그락
        if before < 1, doneT >= 1 {   // 펑! 살아났다
            Cheer.win(&sparks, W / 2, H * 0.21); S.boing(PENTA[0] / 2, 0.7)
            for _ in 0..<8 { sparks.add(6, W / 2 + Double.random(in: -sk * 2...sk * 2), H * 0.21 + Double.random(in: -sk...sk), vy: -30, life: 0.8) }
        }
        if doneT > 1.3, Int(before * 3) != Int(doneT * 3) { S.drum(62, 0.55); Haptic.buzz(8) }   // 쿵쿵
        if doneT > 3.8 { fresh() }
    }

    /// (x, y) 둘레의 모래를 쓸어 낸다. 모래밭 밖이면 false
    private func sweep(_ x: Double, _ y: Double, _ amt: Double) -> Bool {
        guard doneT < 0, dig.insetBy(dx: -br * 0.5, dy: -br * 0.5).contains(CGPoint(x: x, y: y)) else { return false }
        for i in sand.indices where sand[i] > 0 {
            let c = cell(i), d = hypot(c.x - x, c.y - y)
            if d < br { sand[i] = max(0, sand[i] - amt * (1 - d * d / (br * br))) }
        }
        for j in bones.indices where !bones[j].found {
            var sum = 0.0, n = 0.0
            for i in sand.indices { let c = cell(i); if hypot(c.x - bones[j].x, c.y - bones[j].y) < bk { sum += sand[i]; n += 1 } }
            guard n > 0, sum / n < 0.25 else { continue }
            bones[j].found = true   // 다 드러났다
            S.glass(PENTA[5 + j], 0.5); S.pop(); Haptic.buzz(9)
            sparks.burst(bones[j].x, bones[j].y, n: 8, speed: 150)
        }
        return true
    }

    // MARK: 그리기
    private func bone(_ d: Pen, _ kind: Int, _ c: Color, _ hole: Color) {
        switch kind {
        case 0:
            d.r(-1.15, -0.1, 1.0, 0.55, 0.2, c); d.e(0.1, -0.05, 0.8, 0.62, c); d.e(0.15, -0.15, 0.2, 0.2, hole); d.e(-0.95, 0.05, 0.06, 0.06, hole)
            for x in [-0.95, -0.7, -0.45] { d.p([(x, 0.4), (x + 0.2, 0.4), (x + 0.1, 0.62)], c) }
        case 1:
            d.l([(-1.1, -0.45), (1.1, -0.45)], c, 0.24)
            for x in [-0.75, -0.25, 0.25, 0.75] { d.l([(x, -0.45), (x - 0.12, 0.2), (x + 0.05, 0.62)], c, 0.14) }
        case 2: for j in 0..<5 { let f = Double(j); d.e(-0.9 + f * 0.46, f * 0.07, 0.27 - f * 0.035, 0.23 - f * 0.03, c) }
        default:
            d.l([(0, -0.7), (0, 0.5)], c, 0.24); d.l([(0, 0.6), (-0.55, 0.68)], c, 0.22)
            for s in [-1.0, 1.0] { d.e(s * 0.15, -0.78, 0.17, 0.17, c) }
        }
    }
    private func drawBone(_ ctx: GraphicsContext, _ b: Bone, k: Double, lift: Double = 0) {
        let T = clock.T, free = b.found && !b.placed && lift == 0
        var g = ctx
        g.translateBy(x: b.x, y: b.y - lift); g.rotate(by: .radians(b.placed ? 0 : b.rot + (free ? sin(T * 4 + Double(b.kind)) * 0.08 : 0)))
        g.volume(CGRect(x: -k * 1.3, y: -k * 1.3, width: k * 2.6, height: k * 2.6)) { l in bone(Pen(g: l, k: k), b.kind, Color(hex: 0xfbf6ea), Color(hex: 0x8a6a4a)) }
        if free { Pen(g: g, k: k).star(0.8, -0.7, 0.16 + 0.06 * sin(T * 6), .white, T) }   // 집을 수 있다는 반짝임
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0, !sand.isEmpty else { return }
        let T = clock.T, cy = H * 0.21
        ctx.fill(Path(CGRect(x: -BLEED, y: -BLEED, width: W + BLEED * 2, height: H + BLEED * 2)), with: .color(Color(hex: 0xf3e3bd)))
        // 뼈대 판
        let jx = doneT >= 0 && doneT < 1 ? sin(doneT * 50) * 4 : rattle < 0.3 ? sin(rattle * 40) * 3 : 0
        ctx.fill(Path(roundedRect: CGRect(x: W / 2 - sk * 3.7, y: cy - sk * 1.75, width: sk * 7.4, height: sk * 3.7), cornerRadius: sk * 0.5), with: .color(Color(hex: 0x4a5a78)))
        if doneT < 1 {
            for kind in 0..<5 {
                let s = slot(kind), on = bones.contains { $0.kind == kind && $0.placed }
                let c = on ? Color(hex: 0xfbf6ea) : Color(hex: 0x61728f).opacity(0.75 + 0.25 * sin(T * 2 + Double(kind)))
                bone(ctx.pen(s.x + (on ? jx : 0), s.y, k: sk), kind, c, on ? Color(hex: 0x4a5a78) : c)
            }
        } else {   // 꼬마 공룡이 쿵쿵 걸어 나간다
            let go = max(0, doneT - 1.3)
            ctx.thing(.dino, W / 2 + go * W * 0.3, cy + sk * 1.5 - abs(sin(go * 9.4)) * sk * 0.3, k: sk * 1.5, t: T, a: doneT < 1.5 ? (doneT - 1) * 2 : 0, flip: go > 0)
        }
        // 모래밭: 구덩이 → 아직 묻힌 뼈 → 모래 → 드러난 뼈
        let pit = Path(roundedRect: dig, cornerRadius: 14)
        ctx.fill(Path(roundedRect: dig.insetBy(dx: -7, dy: -7), cornerRadius: 20), with: .color(Color(hex: 0xb58a58)))
        ctx.fill(pit, with: .color(Color(hex: 0xa98454)))
        var g = ctx
        g.clip(to: pit)
        for b in bones where !b.found { drawBone(g, b, k: bk) }
        let cw = dw / Double(cols), ch = dh / Double(rows), tan = Color(hex: 0xe8cf9a)
        var full = Path(), dots = Path()
        for i in sand.indices where sand[i] > 0.03 {
            let c = cell(i), r = CGRect(x: c.x - cw / 2 - 0.5, y: c.y - ch / 2 - 0.5, width: cw + 1, height: ch + 1)
            if sand[i] > 0.97 { full.addRect(r); if i % 7 == 3 { dots.addEllipse(in: CGRect(x: c.x - 2 + Double(i % 5), y: c.y - 2, width: 3.5, height: 3)) } }
            else { g.fill(Path(r), with: .color(tan.opacity(sand[i]))) }
        }
        g.fill(full, with: .color(tan)); g.fill(dots, with: .color(Color(hex: 0xcfb07a)))
        let held = Set(grabs.values)
        for (i, b) in bones.enumerated() where b.found && !b.placed && !held.contains(i) { drawBone(ctx, b, k: bk) }
        for i in held { drawBone(ctx, bones[i], k: bk * 1.15, lift: 34) }
        sparks.draw(ctx)
    }

    // MARK: 손
    private func dust(_ x: Double, _ y: Double) {
        for _ in 0..<2 { sparks.add(3, x, y, vx: Double.random(in: -90...90), vy: -130, life: 0.5, c: Color(hex: 0xd9bd85), size: 0.7) }
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        let x = Double(p.x), y = Double(p.y)
        switch phase {
        case .began:
            let held = Set(grabs.values)
            if doneT < 0, let i = bones.indices.first(where: { bones[$0].found && !bones[$0].placed && !held.contains($0) && hypot(x - bones[$0].x, y - bones[$0].y) < max(38, bk * 1.1) }) {
                grabs[id] = i; S.pop(); Haptic.buzz(6); return
            }
            brush[id] = (x, y)
            if sweep(x, y, 0.5) { S.crunch(0.25); dust(x, y); Haptic.buzz(4) }
            else if y < dy0 { rattle = 0; S.wood(PENTA[Int(x / max(1, W) * 8) % 8], 0.5); Haptic.buzz(4) }   // 뼈대 판: 달그락
            else { S.tick(2); sparks.add(0, x, y, vy: -60, life: 0.5, size: 0.6) }
        case .moved:
            if let i = grabs[id] { bones[i].x = x; bones[i].y = y; return }
            guard let b = brush[id] else { return }
            let d = hypot(x - b.x, y - b.y)
            brush[id] = (x, y)
            guard sweep(x, y, d * 0.03) else { return }
            step += d
            if step > 30 { step = 0; S.crunch(0.18); dust(x, y); Haptic.buzz(4) }
        case .ended:
            brush[id] = nil
            guard let i = grabs.removeValue(forKey: id) else { return }
            let s = slot(bones[i].kind), by = bones[i].y - 34
            if by < dy0 || hypot(bones[i].x - s.x, by - s.y) < sk * 1.8 {   // 뼈대 쪽에 놓으면 제자리에 척
                bones[i].placed = true; bones[i].x = s.x; bones[i].y = s.y
                let n = bones.filter { $0.placed }.count
                Cheer.good(n); S.knock(.wood, 0.5); sparks.burst(s.x, s.y, n: 6, speed: 120)
                if n == 5 { doneT = 0 }
            } else {   // 모래밭 아무 데나 내려놓아도 된다
                bones[i].x = clamp(bones[i].x, dx0 + bk, (dx0 + dw) - bk); bones[i].y = clamp(by, dy0 + bk, (dy0 + dh) - bk)
                S.thock()
            }
        }
    }
}

extension Play {
    static let dig = Play(id: "dig", name: "화석 찾기", hint: "모래를 문질러 뼈를 찾고 제자리에 놓아요.", make: { DigPlay() }) { g, t in
        let d = g.pen(50, 84, k: 20), c = Color(hex: 0xfbf6ea)
        d.e(0, -0.4, 1.9, 0.6, Color(hex: 0xe8cf9a))
        let b = d.turned(0, -0.6, sin(t * 2) * 0.25)
        b.l([(-0.8, 0), (0.8, 0)], c, 0.3); for s in [-1.0, 1.0] { for q in [-0.17, 0.17] { b.e(s * 0.85, q, 0.2, 0.2, c) } }
        d.star(0.9, -1.4, 0.25 + 0.08 * sin(t * 5), .mustard, t)
    }
}
