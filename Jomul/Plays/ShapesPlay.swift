import SwiftUI

/// 모양 맞추기 — 뚜껑에 구멍 넷(동그라미·네모·세모·별). 아래 놓인 블록을 끌어다 제 구멍에 넣으면 쏙 떨어진다.
/// 다른 구멍이면 말랑하게 제자리로 돌아오고, 다 넣으면 상자가 흔들리다 블록을 다시 쏟아 낸다(자리·색이 바뀐다).
/// 놀이방 마루의 깔개 위, 위에서 내려다본 나무 상자.
final class ShapesPlay: ToyModel {
    private struct Block {
        var kind: Int, paint: QaPaint
        var x = 0.0, y = 0.0, vx = 0.0, vy = 0.0, home = 0
        var state = 0                 // 0 놓여 있음, 1 손에 들림, 2 구멍으로 들어가는 중, 3 상자 안
        var s = 1.0, rot = 0.0, hole = 0, bump = 9.0, wait = 0.0, t = 0.0, tilt = 0.0
    }
    private var clock = Clock(), sparks = Sparks()
    private var W = 0.0, H = 0.0
    private var u: Double { min(W, H) }
    private var blocks: [Block] = []
    private var holes: [Int] = []                 // 구멍 자리 → 모양
    private var holds: [Int: Int] = [:]           // 손가락 → 블록
    private var doneT = -1.0, lidBump = 9.0, round = 0, idleHop = 3.0
    private var gaze: CGPoint?, gazeT = 9.0
    private var nopeHole = -1, nopeT = 9.0
    private let paints: [QaPaint] = QaPaint.five + [.rose]

    // 자리 잡기: 전화기는 구멍 넷(세로 2×2, 가로 한 줄), 아이패드는 손에 맞는 크기 그대로 구멍 여섯(3×2)에 블록은 아래 한 줄
    private var pad: Bool { Qa.pad(W, H) }
    private var n: Int { pad ? 6 : 4 }
    private var cols: Int { pad ? 3 : H > W * 1.15 ? 2 : 4 }
    private var rows: Int { n / cols }
    private var cell: Double { pad ? 188 : min(W * 0.88 / Double(cols), H * (cols == 2 ? 0.52 : 0.5) / Double(rows), u * 0.43) }
    private var lid: CGRect {
        let w = cell * Double(cols), h = cell * Double(rows)
        let y = pad ? (W > H ? (H - h - front) / 2 + 30 : (H - h - front - cell * 1.95) / 2 + 40) : H * (cols == 2 ? 0.135 : 0.12)
        return CGRect(x: W / 2 - w / 2, y: y, width: w, height: h)
    }
    private var front: Double { cell * 0.2 }
    private var br: Double { cell * 0.31 }
    private var wallY: Double { pad ? min(H * 0.17, Double(lid.minY) - cell * 0.5) : Double(lid.minY) - cell * (cols == 2 ? 0.2 : 0.1) }
    private func holeAt(_ i: Int) -> CGPoint {
        CGPoint(x: lid.minX + (Double(i % cols) + 0.5) * cell, y: lid.minY + (Double(i / cols) + 0.5) * cell)
    }
    private func homeAt(_ i: Int) -> CGPoint {
        if pad, W > H {                                                  // 아이패드 가로: 상자 양옆에 셋씩
            let j = i % 3, sgn = i < 3 ? -1.0 : 1.0
            return CGPoint(x: (sgn < 0 ? Double(lid.minX) : Double(lid.maxX)) + sgn * cell * [0.78, 1.62, 0.78][j], y: Double(lid.midY) + cell * [-0.62, 0.12, 0.86][j])
        }
        if pad { return CGPoint(x: W / 2 + Double(i % 3 - 1) * cell * 1.08, y: Double(lid.maxY) + front + cell * (0.66 + 0.98 * Double(i / 3))) }
        let sp = min(cell * 0.92, W * 0.92 / Double(cols)), y0 = Double(lid.maxY) + front + 6
        return CGPoint(x: W / 2 + (Double(i % cols) - Double(cols - 1) / 2) * sp,
                       y: y0 + (H - y0) * (Double(i / cols) + 0.5) / Double(rows) - 4)
    }

    private func newRound() {
        holes = Array(0..<n).shuffled()
        let homes = Array(0..<n).shuffled(), cs = paints.shuffled()
        let c = CGPoint(x: lid.midX, y: Double(lid.maxY) + front * 0.5)
        blocks = (0..<n).map { Block(kind: $0, paint: cs[$0], x: c.x, y: c.y, vy: 260, home: homes[$0], s: 0.1, rot: Double.random(in: -4...4), wait: round == 0 ? 0 : Double($0) * 0.11) }
        if round > 0 { S.knock(.wood, 0.5); for i in 0..<n { DispatchQueue.main.asyncAfter(deadline: .now() + 0.11 * Double(i)) { S.wood(PENTA[i + 1], 0.35) } } }
        else { for i in 0..<n { let h = homeAt(homes[i]); blocks[i].x = h.x; blocks[i].y = h.y; blocks[i].s = 1; blocks[i].rot = 0; blocks[i].vy = 0 } }
        round += 1
    }

    func tick(_ date: Date, _ size: CGSize) {
        let fresh = W == 0
        W = size.width; H = size.height
        let dt = clock.step(date); sparks.tick(dt)
        if fresh {
            newRound()
            if Qa.demo == 1 {                                            // (확인용) 둘은 들어갔고 하나는 손에 들려 있다
                for k in 0..<2 { blocks[k].state = 3; blocks[k].hole = holes.firstIndex(of: k) ?? 0; blocks[k].s = 0.66 }
                let h = holeAt(holes.firstIndex(of: 2) ?? 0)
                blocks[2].state = 1; blocks[2].x = h.x + cell * 0.42; blocks[2].y = h.y + cell * 0.3; holds[-1] = 2; gaze = CGPoint(x: h.x + cell * 0.42, y: h.y + cell * 0.5); gazeT = -99
            } else if Qa.demo == 2 {
                for k in 0..<n { blocks[k].state = 3; blocks[k].hole = holes.firstIndex(of: k) ?? 0; blocks[k].s = 0.66 }
                doneT = 0; Cheer.win(&sparks, Double(lid.midX), Double(lid.midY))
            }
        }
        lidBump += dt; gazeT += dt; nopeT += dt
        idleHop -= dt
        if idleHop < 0 {                                                 // 가만히 있으면 블록이 가끔 폴짝
            idleHop = Double.random(in: 2.6...4.8)
            if let i = blocks.indices.filter({ blocks[$0].state == 0 && blocks[$0].wait <= 0 }).randomElement(), holds.isEmpty, doneT < 0 { blocks[i].bump = 0 }
        }
        for i in blocks.indices {
            var b = blocks[i]; b.bump += dt
            switch b.state {
            case 0:
                if b.wait > 0 { b.wait -= dt; break }
                let h = homeAt(b.home)
                b.vx += ((h.x - b.x) * 130 - b.vx * 13) * dt; b.vy += ((h.y - b.y) * 130 - b.vy * 13) * dt
                b.x += b.vx * dt; b.y += b.vy * dt
                b.s += (1 - b.s) * min(1, dt * 9); b.rot += (0 - b.rot) * min(1, dt * 7); b.tilt += (0 - b.tilt) * min(1, dt * 10)
            case 1:
                b.tilt += (0 - b.tilt) * min(1, dt * 6); b.s += (1 - b.s) * min(1, dt * 12)
            case 2:
                b.t += dt / 0.3
                let h = holeAt(b.hole), k = min(1, dt * 20)
                b.x += (h.x - b.x) * k; b.y += (h.y - b.y) * k; b.rot += (0 - b.rot) * k; b.tilt = 0
                b.s = 1 - Qa.smooth(b.t) * 0.34
                if b.t >= 1 { b.s = 0.66; b.state = 3 }
            default: break
            }
            blocks[i] = b
        }
        if doneT >= 0 { doneT += dt; if doneT > 2.5, Qa.demo != 2 { doneT = -1; holds = [:]; newRound() } }
    }

    private func shape(_ kind: Int, _ x: Double, _ y: Double, _ r: Double, _ rot: Double = 0) -> Path {
        var p = Path()
        switch kind {
        case 0: p = ellipsePath(0, 0, r, r)
        case 1: p = Path(roundedRect: CGRect(x: -r * 0.88, y: -r * 0.88, width: r * 1.76, height: r * 1.76), cornerRadius: r * 0.22)
        case 2:
            for j in 0..<3 { let a = Double(j) / 3 * TAU - .pi / 2, q = CGPoint(x: cos(a) * r * 1.12, y: sin(a) * r * 1.12 + r * 0.16); if j == 0 { p.move(to: q) } else { p.addLine(to: q) } }
            p.closeSubpath()
        case 4:                                                          // 하트
            p.move(to: CGPoint(x: 0, y: r * 1.02))
            p.addCurve(to: CGPoint(x: -r * 1.05, y: -r * 0.3), control1: CGPoint(x: -r * 0.5, y: r * 0.62), control2: CGPoint(x: -r * 1.1, y: r * 0.2))
            p.addCurve(to: CGPoint(x: 0, y: -r * 0.52), control1: CGPoint(x: -r * 1.0, y: -r * 1.1), control2: CGPoint(x: -r * 0.1, y: -r * 1.1))
            p.addCurve(to: CGPoint(x: r * 1.05, y: -r * 0.3), control1: CGPoint(x: r * 0.1, y: -r * 1.1), control2: CGPoint(x: r * 1.0, y: -r * 1.1))
            p.addCurve(to: CGPoint(x: 0, y: r * 1.02), control1: CGPoint(x: r * 1.1, y: r * 0.2), control2: CGPoint(x: r * 0.5, y: r * 0.62))
            p.closeSubpath()
        case 5:                                                          // 여섯모
            for j in 0..<6 { let a = Double(j) / 6 * TAU, q = CGPoint(x: cos(a) * r * 1.04, y: sin(a) * r * 1.04); if j == 0 { p.move(to: q) } else { p.addLine(to: q) } }
            p.closeSubpath()
        default:
            for j in 0..<10 { let a = Double(j) * .pi / 5 - .pi / 2, q = j % 2 == 0 ? r * 1.12 : r * 0.62, c = CGPoint(x: cos(a) * q, y: sin(a) * q); if j == 0 { p.move(to: c) } else { p.addLine(to: c) } }
            p.closeSubpath()
        }
        return p.applying(CGAffineTransform(translationX: x, y: y).rotated(by: rot))
    }

    /// 도톰한 나무 블록: 옆면(두께), 윗면, 빛 받은 안쪽, 얼굴
    private func block(_ ctx: GraphicsContext, _ b: Block, x: Double, y: Double, r: Double, face: Bool, mood: Int = 0, dim: Double = 0) {
        var g = ctx
        g.translateBy(x: x, y: y); g.rotate(by: .radians(b.rot + b.tilt))
        let th = r * 0.2, w = r * 0.16
        let p = shape(b.kind, 0, 0, r)
        Qa.round(g, p.offsetBy(dx: 0, dy: th), .color(b.paint.deep), w)
        Qa.round(g, p, Qa.shade(b.paint, -r * 1.15, r * 1.2), w)
        g.fill(shape(b.kind, 0, -r * 0.05, r * 0.74), with: .color(.white.opacity(0.09)))
        if face {
            let fy = b.kind == 2 ? r * 0.26 : 0.0
            Qa.face(g, 0, fy - r * (b.kind == 4 ? 0.12 : 0.04), k: r * (b.kind == 3 ? 0.62 : 0.78), t: clock.T, seed: Double(b.kind) * 2.3, look: gazeT < 2.5 ? Qa.look(x, y, gaze) : .zero, mood: mood)
        }
        if dim > 0 { Qa.round(g, p, .color(Qa.col(0x2a1a10, dim)), w); Qa.round(g, p.offsetBy(dx: 0, dy: th), .color(Qa.col(0x2a1a10, dim)), w) }
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        let T = clock.T, portrait = cols == 2
        // 놀이방 구석: 벽 아랫단, 마루, 햇살, 깔개
        Qa.wall(ctx, W, H, floorY: wallY, hex: 0xf6e7d2, pattern: 1, tint: 0xf0c9a8, strength: 0.5)
        Qa.baseboard(ctx, W, floorY: wallY, h: 16)
        Qa.floorTop(ctx, W, H, top: wallY, hex: 0xe6c898, plank: min(74, u * 0.16))
        Qa.sunPatch(ctx, W * (portrait ? 0.62 : 0.74), wallY + 10, u * 0.5, u * 0.62, skew: 0.4, 0.2)
        var matR = CGRect(x: W * 0.035, y: Double(lid.minY) + cell * 0.3, width: W * 0.93, height: H - Double(lid.minY) - cell * 0.3 - 10)
        if pad { let hw = W > H ? cell * 3.45 : min(W * 0.46, cell * 2.3), y0 = Double(lid.minY) + (W > H ? -cell * 0.28 : cell * 0.5); matR = CGRect(x: W / 2 - hw, y: y0, width: hw * 2, height: Double(lid.maxY) + front + cell * (W > H ? 0.42 : 2.25) - y0) }
        Qa.mat(ctx, matR, [0x8fc9b4, 0xf6ecd6, 0xbfe0d0], radius: min(44, u * 0.08))
        if pad {                                                         // 넓은 방: 벽 앞에 바구니·책·화분·블록, 마루에 굴러다니는 장난감
            let k = 62.0
            Qa.basket(ctx, W * 0.1, wallY + 30, k, t: T, toys: [.ball, .bear]); Qa.blocks(ctx, W * 0.27, wallY + 26, k * 0.62)
            Qa.plant(ctx, W * 0.92, wallY + 30, k, t: T); Qa.basket(ctx, W * 0.76, wallY + 28, k * 0.8, t: T, toys: [.robot])
            ctx.thing(.train, W * 0.1, H * 0.93, k: 46, t: T); ctx.thing(.duck, W * 0.9, H * 0.95, k: 36, t: T, flip: true)
            if W < H { ctx.thing(.ball, W * 0.93, H * 0.3, k: 34, t: T); ctx.thing(.rocket, W * 0.07, H * 0.36, k: 40, t: T) }
        } else if portrait {
            Qa.basket(ctx, W * 0.12, wallY + 12, u * 0.085, t: T, toys: [.ball, .bear]); Qa.plant(ctx, W * 0.9, wallY + 12, u * 0.085, t: T)
        } else {
            Qa.basket(ctx, W * 0.045, wallY + 34, u * 0.1, t: T, toys: [.bear]); Qa.plant(ctx, W * 0.96, wallY + 34, u * 0.1, t: T)
        }
        // 상자: 다 넣으면 흔들리다 기운다
        var g = ctx
        let shake = doneT >= 0 ? sin(doneT * 26) * 0.03 * clamp(doneT / 1.2, 0, 1) * clamp((2.3 - doneT) * 3, 0, 1) : 0
        let hopUp = doneT > 1.9 ? sin(clamp((doneT - 1.9) / 0.5, 0, 1) * .pi) * cell * 0.1 : 0
        let bump = Qa.jelly(lidBump, 0.4, 24) * 5
        let boxR = lid.insetBy(dx: -cell * 0.05, dy: -cell * 0.05)
        ctx.fill(Qa.rr(Double(boxR.minX) - 5, Double(boxR.maxY) + front - 14, Double(boxR.width) + 10, 26, 13), with: .color(Qa.col(0x4a3020, 0.2)))
        g.translateBy(x: lid.midX, y: Double(lid.maxY) + bump - hopUp); g.rotate(by: .radians(shake)); g.translateBy(x: -lid.midX, y: -lid.maxY)
        let rad = cell * 0.16
        Qa.wood(g, Qa.rr(Double(boxR.minX), Double(boxR.maxY) - rad * 2, Double(boxR.width), front + rad * 2, rad), Qa.oak, seed: 3)
        g.fill(Qa.rr(Double(boxR.minX) + cell * 0.12, Double(boxR.maxY) + front * 0.34, Double(boxR.width) - cell * 0.24, front * 0.3, front * 0.15), with: .color(QaPaint.coral.c.opacity(0.85)))
        Qa.wood(g, Path(roundedRect: boxR, cornerRadius: rad, style: .continuous), Qa.maple, seed: 11)
        g.stroke(Path(roundedRect: boxR.insetBy(dx: cell * 0.045, dy: cell * 0.045), cornerRadius: rad * 0.8, style: .continuous), with: .color(.white.opacity(0.45)), lineWidth: 3)
        let hr = cell * 0.35
        for i in 0..<n {
            let h = holeAt(i), wrong = i == nopeHole ? Qa.jelly(nopeT, 0.4, 30) * 5 : 0
            let hp = shape(holes[i], h.x + wrong, h.y, hr)
            if let hi = holds.values.first(where: { blocks[$0].kind == holes[i] }), blocks[hi].state == 1 {      // 손에 든 블록의 제 구멍이 은은히 빛난다
                Qa.glow(g, h.x, h.y, hr * 1.75, T, Color(hex: 0xfff2b0), 0.85)
            }
            Qa.round(g, hp.offsetBy(dx: 0, dy: 2.5), .color(.white.opacity(0.55)), cell * 0.05)                    // 아래 턱에 걸린 빛
            Qa.round(g, hp, .color(Qa.col(0x9a6f42)), cell * 0.045)                                              // 구멍 안쪽 벽(나무 두께)
            var c = g
            var cp = hp.strokedPath(StrokeStyle(lineWidth: cell * 0.045, lineJoin: .round)); cp.addPath(hp)
            c.clip(to: cp)
            let deep = shape(holes[i], h.x + wrong, h.y + cell * 0.075, hr)
            Qa.round(c, deep, .linearGradient(Gradient(colors: [Qa.col(0x2e1c10), Qa.col(0x553a24)]), startPoint: CGPoint(x: h.x, y: h.y - hr), endPoint: CGPoint(x: h.x, y: h.y + hr * 1.2)), cell * 0.045)
            if let b = blocks.first(where: { $0.state == 3 && $0.hole == i }) {                // 안에 들어간 블록이 깊숙이 보인다
                let pop = doneT > 1.9 ? sin(clamp((doneT - 1.9) / 0.5, 0, 1) * .pi) * cell * 0.05 : 0
                block(c, b, x: h.x, y: h.y + cell * 0.1 - pop, r: br * 0.66, face: true, mood: doneT >= 0 ? 3 : 4, dim: 0.42)
            }
            for b in blocks where b.state == 2 && b.hole == i && b.t > 0.45 {                 // 쏙 빠지는 중
                block(c, b, x: b.x, y: b.y + (b.t - 0.45) * cell * 0.18, r: br * b.s, face: true, mood: 1, dim: (b.t - 0.45) * 0.7)
            }
        }
        // 블록: 놓인 것 먼저, 들어가는 것, 들린 것은 맨 위에
        for b in blocks where b.state == 0 && b.wait <= 0 {
            let squash = Qa.jelly(b.bump, 0.45, 20) * 0.1
            let hop = b.bump < 0.36 ? -sin(b.bump / 0.36 * .pi) * br * 0.34 : 0
            let bob = sin(T * 2 + Double(b.kind) * 1.7) * 2.2
            let h = homeAt(b.home), away = hypot(h.x - b.x, h.y - b.y)
            Qa.contact(ctx, b.x, b.y + br * 1.12, br * (0.95 + hop / br * 0.4) * b.s, 0.2, flat: 0.2)
            var q = ctx
            q.translateBy(x: b.x, y: b.y + br + bob + hop); q.scaleBy(x: 1 + squash, y: 1 - squash); q.translateBy(x: -b.x, y: -(b.y + br))
            block(q, b, x: b.x, y: b.y, r: br * b.s, face: true, mood: doneT >= 0 ? 3 : away > br * 2 ? 1 : 0)
        }
        for b in blocks where b.state == 2 && b.t <= 0.45 { block(ctx, b, x: b.x, y: b.y, r: br * b.s, face: true, mood: 1) }
        for b in blocks where b.state == 1 {
            Qa.contact(ctx, b.x, b.y + br * 1.75, br * 0.8, 0.12, flat: 0.22)
            Qa.lifted(ctx, 1) { l in self.block(l, b, x: b.x, y: b.y, r: self.br * 1.13 * b.s, face: true, mood: 2) }
        }
        sparks.draw(ctx)
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        if phase != .ended { gaze = p; gazeT = 0 }
        switch phase {
        case .began:
            var best = -1, bd = max(44, br * 1.5)
            for (i, b) in blocks.enumerated() where b.state == 0 && b.wait <= 0 && !holds.values.contains(i) {
                let d = hypot(b.x - p.x, b.y - p.y); if d < bd { bd = d; best = i }
            }
            if best >= 0, doneT < 0 {
                holds[id] = best; blocks[best].state = 1; blocks[best].x = p.x; blocks[best].y = p.y - br * 0.9; blocks[best].s = 0.86
                blocks[best].vx = 0; blocks[best].vy = 0
                S.pop(); S.wood(PENTA[blocks[best].kind + 2], 0.3); Haptic.buzz(5)
            } else if lid.insetBy(dx: -10, dy: -10).contains(p) {
                lidBump = 0; S.knock(.wood, 0.6); Haptic.buzz(4)
                if blocks.contains(where: { $0.state == 3 }) { S.tick(Int.random(in: 0...4)) }
                sparks.add(0, p.x, p.y, vy: -120, life: 0.6)
            } else {
                S.tick(Int.random(in: 0...4)); Haptic.buzz(3); sparks.add(0, p.x, p.y, vy: -140, life: 0.6, c: paints.randomElement()!.c)
            }
        case .moved:
            guard let i = holds[id] else { return }
            let nx = clamp(p.x, br, W - br)
            blocks[i].tilt = clamp(blocks[i].tilt + (nx - blocks[i].x) * 0.012, -0.35, 0.35)
            blocks[i].x = nx; blocks[i].y = clamp(p.y - br * 0.9, H * 0.09, H - br)
        case .ended:
            guard let i = holds.removeValue(forKey: id) else { return }
            let b = blocks[i]
            var near = -1, nd = cell * 0.66
            for h in 0..<n { let c = holeAt(h), d = hypot(c.x - b.x, c.y - b.y); if d < nd { nd = d; near = h } }
            if near >= 0, holes[near] == b.kind {
                blocks[i].state = 2; blocks[i].hole = near; blocks[i].t = 0
                S.thock(); S.glass(PENTA[b.kind * 2 + 1], 0.6); Haptic.buzz(8); lidBump = 0
                let c = holeAt(near); sparks.burst(c.x, c.y, n: 7, speed: 150, colors: [b.paint.c, .mustard, .cream])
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
                if near >= 0 { Cheer.nope(); nopeHole = near; nopeT = 0; blocks[i].vy += 240 } else { S.wood(PENTA[b.kind], 0.3) }
            }
        }
    }
}

extension Play {
    static let shapes = Play(id: "shapes", name: "모양 맞추기", hint: "블록을 같은 모양 구멍에 넣어요.", make: { Qa.toy(ShapesPlay()) }) { g, t in
        // 작은 나무 상자와 구멍 둘, 그 위로 폴짝이는 별·동그라미 블록
        Qa.wood(g, Qa.rr(17, 58, 66, 28, 7), Qa.oak, grain: 0)
        g.fill(Qa.rr(24, 74, 52, 5, 2.5), with: .color(QaPaint.coral.c))
        Qa.wood(g, Qa.rr(17, 44, 66, 26, 8), Qa.maple, grain: 0)
        g.fill(ellipsePath(36, 57, 10, 7.5), with: .color(Qa.col(0x9a6f42))); g.fill(ellipsePath(36, 58.5, 9, 6), with: .color(Qa.col(0x3a2616)))
        g.fill(Qa.rr(55, 50, 19, 14, 3), with: .color(Qa.col(0x9a6f42))); g.fill(Qa.rr(56, 52.5, 17, 11.5, 2.5), with: .color(Qa.col(0x3a2616)))
        let hop = abs(sin(t * 2.2)), sy = 30 - hop * 12
        g.fill(ellipsePath(36, 57, 7 - hop * 2, 3), with: .color(.black.opacity(0.18)))
        Qa.ball(g, 36, sy + 6, 11, .coral)
        Qa.face(g, 36, sy + 6, k: 9, t: t, blush: false)
        var s = g
        s.translateBy(x: 67, y: 26 + sin(t * 2.2 + 1.5) * 4); s.rotate(by: .radians(sin(t * 1.4) * 0.25))
        let d = Pen(g: s, k: 13)
        d.star(0, 0.1, 1, QaPaint.mustard.deep); d.star(0, 0, 1, .mustard)
        Qa.face(s, 0, 0.5, k: 7.5, t: t, seed: 2, blush: false)
    }
}
