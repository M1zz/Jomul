import SwiftUI

/// 모양 맞추기 — 뚜껑에 구멍 넷(동그라미·네모·세모·별). 아래 놓인 블록을 끌어다 제 구멍에 넣으면 쏙 떨어진다.
/// 다른 구멍이면 말랑하게 제자리로 돌아오고, 다 넣으면 상자가 흔들리다 블록을 다시 쏟아 낸다(자리·색이 바뀐다).
final class ShapesPlay: ToyModel {
    private struct Block {
        var kind: Int, color: Color
        var x = 0.0, y = 0.0, home = 0
        var state = 0                 // 0 놓여 있음, 1 손에 들림, 2 구멍으로 들어가는 중, 3 상자 안
        var s = 1.0, rot = 0.0, hole = 0, bump = 9.0
    }
    private var clock = Clock(), sparks = Sparks()
    private var W = 0.0, H = 0.0
    private var u: Double { min(W, H) }
    private var blocks: [Block] = []
    private var holes = [0, 1, 2, 3]              // 구멍 자리 → 모양
    private var holds: [Int: Int] = [:]           // 손가락 → 블록
    private var doneT = -1.0, lidBump = 9.0, round = 0
    private let paints: [Color] = [.coral, .mustard, .sky, .sage, .plum]

    // 자리 잡기
    private var cols: Int { H > W * 1.15 ? 2 : 4 }
    private var cell: Double { min(W * 0.86 / Double(cols), H * 0.5 / Double(4 / cols), u * 0.42) }
    private var lid: CGRect {
        let w = cell * Double(cols), h = cell * Double(4 / cols)
        return CGRect(x: W / 2 - w / 2, y: H * 0.11, width: w, height: h)
    }
    private var br: Double { cell * 0.29 }
    private func holeAt(_ i: Int) -> CGPoint {
        CGPoint(x: lid.minX + (Double(i % cols) + 0.5) * cell, y: lid.minY + (Double(i / cols) + 0.5) * cell)
    }
    private func homeAt(_ i: Int) -> CGPoint {
        let rows = 4 / cols, sp = min(cell * 0.8, W * 0.9 / Double(cols)), y0 = Double(lid.maxY) + 8
        return CGPoint(x: W / 2 + (Double(i % cols) - Double(cols - 1) / 2) * sp,
                       y: y0 + (H - y0) * (Double(i / cols) + 0.5) / Double(rows) - 6)
    }

    private func newRound() {
        holes.shuffle()
        let homes = [0, 1, 2, 3].shuffled(), cs = paints.shuffled()
        let c = CGPoint(x: lid.midX, y: lid.midY)
        blocks = (0..<4).map { Block(kind: $0, color: cs[$0], x: c.x, y: c.y, home: homes[$0], s: 0.2, rot: Double.random(in: -4...4)) }
        if round > 0 { S.knock(.wood, 0.5); for i in 0..<4 { DispatchQueue.main.asyncAfter(deadline: .now() + 0.08 * Double(i)) { S.wood(PENTA[i + 1], 0.35) } } }
        round += 1
    }

    func tick(_ date: Date, _ size: CGSize) {
        let fresh = W == 0
        W = size.width; H = size.height
        let dt = clock.step(date); sparks.tick(dt)
        if fresh { newRound() }
        lidBump += dt
        for i in blocks.indices {
            var b = blocks[i]; b.bump += dt
            switch b.state {
            case 0:
                let h = homeAt(b.home), k = min(1, dt * 9)
                b.x += (h.x - b.x) * k; b.y += (h.y - b.y) * k; b.s += (1 - b.s) * k; b.rot += (0 - b.rot) * k
            case 2:
                let h = holeAt(b.hole), k = min(1, dt * 16)
                b.x += (h.x - b.x) * k; b.y += (h.y - b.y) * k; b.s -= dt * 2.6
                if b.s < 0.62 { b.s = 0.62; b.state = 3 }
            default: break
            }
            blocks[i] = b
        }
        if doneT >= 0 { doneT += dt; if doneT > 2.5 { doneT = -1; holds = [:]; newRound() } }
    }

    private func shape(_ kind: Int, _ x: Double, _ y: Double, _ r: Double, _ rot: Double = 0) -> Path {
        var p = Path()
        switch kind {
        case 0: p = ellipsePath(0, 0, r, r)
        case 1: p = Path(roundedRect: CGRect(x: -r * 0.88, y: -r * 0.88, width: r * 1.76, height: r * 1.76), cornerRadius: r * 0.22)
        case 2:
            for j in 0..<3 { let a = Double(j) / 3 * TAU - .pi / 2, q = CGPoint(x: cos(a) * r * 1.12, y: sin(a) * r * 1.12 + r * 0.16); if j == 0 { p.move(to: q) } else { p.addLine(to: q) } }
            p.closeSubpath()
        default:
            for j in 0..<10 { let a = Double(j) * .pi / 5 - .pi / 2, q = j % 2 == 0 ? r * 1.12 : r * 0.6, c = CGPoint(x: cos(a) * q, y: sin(a) * q); if j == 0 { p.move(to: c) } else { p.addLine(to: c) } }
            p.closeSubpath()
        }
        return p.applying(CGAffineTransform(translationX: x, y: y).rotated(by: rot))
    }
    private func paint(_ ctx: GraphicsContext, _ p: Path, _ c: Color, _ w: Double) {
        ctx.fill(p, with: .color(c)); ctx.stroke(p, with: .color(c), style: StrokeStyle(lineWidth: w, lineJoin: .round))
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        Backdrops.room(ctx, W, H, wall: 0xf3ecdf, floor: 0xdcc39a, floorY: 0.6)
        // 상자 뚜껑: 다 넣으면 흔들리다 기운다
        var g = ctx
        let shake = doneT >= 0 ? sin(doneT * 26) * 0.035 * clamp(doneT / 1.2, 0, 1) + clamp((doneT - 1.9) * 1.2, 0, 0.5) * 0.5 : 0
        let bump = lidBump < 0.3 ? sin(lidBump / 0.3 * .pi) * 4 : 0
        g.translateBy(x: lid.midX, y: lid.maxY + bump); g.rotate(by: .radians(shake)); g.translateBy(x: -lid.midX, y: -lid.maxY)
        g.volume(lid) { l in
            l.fill(Path(roundedRect: lid.insetBy(dx: -6, dy: -6).offsetBy(dx: 0, dy: 7), cornerRadius: cell * 0.16), with: .color(Color(hex: 0xb58a58)))
            l.fill(Path(roundedRect: lid.insetBy(dx: -6, dy: -6), cornerRadius: cell * 0.16), with: .color(.maple))
        }
        for i in 0..<4 {
            let h = holeAt(i), hp = shape(holes[i], h.x, h.y, cell * 0.33)
            paint(g, hp, .walnut, cell * 0.05)
            paint(g, shape(holes[i], h.x, h.y + cell * 0.035, cell * 0.3), Color(hex: 0x3f2a1a), cell * 0.03)
            if let b = blocks.first(where: { $0.state == 3 && $0.hole == i }) {                // 안에 들어간 블록이 살짝 보인다
                paint(g, shape(b.kind, h.x, h.y + cell * 0.05, br * 0.62), b.color.opacity(0.55), 2)
            }
        }
        // 블록: 놓인 것 먼저, 들린 것은 맨 위에
        for pass in 0..<2 {
            for b in blocks where b.state != 3 && (b.state == 1) == (pass == 1) {
                let lift = b.state == 1 ? 1.12 : 1.0, r = br * b.s * lift
                let bob = b.state == 0 ? sin(clock.T * 2 + Double(b.kind) * 1.7) * 2.5 : 0
                let hop = b.bump < 0.35 ? -sin(b.bump / 0.35 * .pi) * br * 0.3 : 0
                if b.state == 0 { Backdrops.shadow(ctx, b.x, b.y + br * 1.05, br * 0.9) }
                let p = shape(b.kind, b.x, b.y + bob + hop, r, b.rot)
                ctx.volume(CGRect(x: b.x - r, y: b.y - r, width: r * 2, height: r * 2)) { l in
                    paint(l, p.offsetBy(dx: 0, dy: r * 0.1), .black.opacity(0.18), r * 0.16)
                    paint(l, p, b.color, r * 0.16)
                }
                if b.state != 2 {
                    let d = ctx.pen(b.x, b.y + bob + hop + (b.kind == 2 ? r * 0.2 : 0), k: r)
                    d.eyes(0, -0.08, 0.3, 0.1); d.smile(0, 0.16, 0.16); d.blush(0, 0.14, 0.48)
                }
            }
        }
        sparks.draw(ctx)
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        switch phase {
        case .began:
            var best = -1, bd = max(40, br * 1.5)
            for (i, b) in blocks.enumerated() where b.state == 0 && !holds.values.contains(i) {
                let d = hypot(b.x - p.x, b.y - p.y); if d < bd { bd = d; best = i }
            }
            if best >= 0, doneT < 0 {
                holds[id] = best; blocks[best].state = 1; blocks[best].x = p.x; blocks[best].y = p.y - br * 0.9
                S.pop(); Haptic.buzz(5)
            } else if lid.insetBy(dx: -10, dy: -10).contains(p) {
                lidBump = 0; S.knock(.wood, 0.6); Haptic.buzz(4)
                sparks.add(0, p.x, p.y, vy: -120, life: 0.6)
            } else {
                S.tick(Int.random(in: 0...4)); sparks.add(0, p.x, p.y, vy: -140, life: 0.6, c: paints.randomElement()!)
            }
        case .moved:
            guard let i = holds[id] else { return }
            blocks[i].x = clamp(p.x, br, W - br); blocks[i].y = clamp(p.y - br * 0.9, H * 0.09, H - br)
        case .ended:
            guard let i = holds.removeValue(forKey: id) else { return }
            let b = blocks[i]
            var near = -1, nd = cell * 0.62
            for h in 0..<4 { let c = holeAt(h), d = hypot(c.x - b.x, c.y - b.y); if d < nd { nd = d; near = h } }
            if near >= 0, holes[near] == b.kind {
                blocks[i].state = 2; blocks[i].hole = near
                S.thock(); S.glass(PENTA[b.kind * 2 + 1], 0.6); Haptic.buzz(8); lidBump = 0
                let c = holeAt(near); sparks.burst(c.x, c.y, n: 7, speed: 150)
                World.shared.add(2)
                if !blocks.contains(where: { $0.state < 2 }) {
                    doneT = 0
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [weak self] in
                        guard let self else { return }
                        Cheer.win(&self.sparks, Double(self.lid.midX), Double(self.lid.midY))
                    }
                }
            } else {
                blocks[i].state = 0; blocks[i].bump = 0
                if near >= 0 { Cheer.nope(); lidBump = 0 } else { S.wood(PENTA[b.kind], 0.3) }
            }
        }
    }
}

extension Play {
    static let shapes = Play(id: "shapes", name: "모양 맞추기", hint: "블록을 같은 모양 구멍에 넣어요.", make: { ShapesPlay() }) { g, t in
        let d = g.pen(50, 84, k: 20)
        d.r(-1.6, -1.9, 3.2, 1.9, 0.3, .maple)
        d.e(-0.75, -1.0, 0.48, 0.48, .walnut); d.r(0.3, -1.45, 0.9, 0.9, 0.12, .walnut)
        g.pen(50, 34 + sin(t * 2) * 5, k: 20).star(0, 0, 0.7, .mustard, sin(t) * 0.3)
        g.pen(22, 30 - sin(t * 2) * 3, k: 20).e(0, 0, 0.42, 0.42, .coral)
    }
}
