import SwiftUI

/// 쏙 상자 — 위에는 둥근 구멍, 옆에는 길쭉한 틈, 아래에는 서랍이 달린 상자와 공 셋·동전 셋.
/// 공을 구멍에 넣으면 달그락 사라졌다가 잠시 뒤 미끄럼길로 데굴데굴 나오고,
/// 동전을 틈에 넣으면 서랍에 모인다. 서랍 손잡이를 끌어당겨 열면 동전이 튀어나온다. 없어진 게 아니라 안에 있다!
final class CoinboxPlay: ToyModel {
    private struct Piece {
        var ball: Bool, color: Color, home: Int
        var x = 0.0, y = 0.0
        var state = 0                 // 0 제자리, 1 손에 들림, 2 들어가는 중, 3 상자 안, 4 굴러 나오는 중(공), 5 튀어나오는 중(동전)
        var t = 0.0, rot = 0.0, bump = 9.0, fx = 0.0, fy = 0.0
    }
    private var clock = Clock(), sparks = Sparks()
    private var W = 0.0, H = 0.0
    private var u: Double { min(W, H) }
    private var pieces: [Piece] = []
    private var holds: [Int: Int] = [:]
    private var drawer: [Int] = []                 // 서랍 속 동전
    private var pull: (id: Int, dx: Double)?
    private var open = 0.0, wob = 9.0, doneT = -1.0
    private var through: Set<Int> = []
    private let paints: [Color] = [.coral, .sky, .sage, .plum]

    private var wide: Bool { W > H * 1.15 }
    private var r: Double { u * 0.07 }
    private var bw: Double { u * 0.46 }
    private var bh: Double { u * 0.5 }
    private var bx: Double { wide ? W / 2 : W * 0.46 }
    private var bottom: Double { H * (wide ? 0.86 : 0.68) }
    private var top: Double { bottom - bh }
    private var hole: CGPoint { CGPoint(x: bx - bw * 0.12, y: top) }
    private var slot: CGPoint { CGPoint(x: bx + bw * 0.44, y: top + bh * 0.3) }
    private var dw: Double { bw * 0.45 }
    private var dy: Double { bottom - bh * 0.17 }
    private var kr: Double { max(16, r * 0.62) }
    private var knob: CGPoint { CGPoint(x: bx + bw / 2 + open * dw + kr, y: dy) }
    private var mouth: CGPoint { CGPoint(x: bx - bw / 2, y: bottom - bh * 0.2) }
    private func homeAt(_ p: Piece) -> CGPoint {
        let i = Double(p.home)
        if wide { return CGPoint(x: W * (p.ball ? 0.07 + 0.09 * i : 0.79 + 0.08 * i), y: bottom - r) }
        return CGPoint(x: W * (p.ball ? 0.1 + 0.15 * i : 0.6 + 0.15 * i), y: H * 0.88)
    }
    private func inDrawer(_ j: Int) -> CGPoint { CGPoint(x: bx + bw / 2 + open * dw - r * 1.1 - Double(j) * r * 1.2, y: dy - r * 0.1) }

    private func arrived(_ i: Int) {
        pieces[i].state = 0; pieces[i].bump = 0
        through.insert(i); World.shared.add(1.5)
        if through.count == 6, doneT < 0 { doneT = 0; Cheer.win(&sparks, bx, top) }
    }

    func tick(_ date: Date, _ size: CGSize) {
        let fresh = W == 0
        W = size.width; H = size.height
        let dt = clock.step(date); sparks.tick(dt)
        if fresh {
            let cs = paints.shuffled()
            pieces = (0..<6).map { Piece(ball: $0 < 3, color: cs[$0 % 3], home: $0 % 3) }
            for i in pieces.indices { let h = homeAt(pieces[i]); pieces[i].x = h.x; pieces[i].y = h.y }
        }
        wob += dt
        if pull == nil, open > 0 { let was = open; open = max(0, open - dt * 4); if open == 0, was > 0 { S.thock(); wob = 0.25 } }
        if open > 0.7, !drawer.isEmpty {                                 // 서랍이 열렸다: 동전이 차례로 튀어나온다
            for (j, i) in drawer.enumerated() { let q = inDrawer(j); pieces[i].state = 5; pieces[i].t = -0.12 * Double(j); pieces[i].fx = q.x; pieces[i].fy = q.y }
            drawer = []; S.pop(); Haptic.buzz(8)
        }
        for i in pieces.indices {
            var p = pieces[i]; p.bump += dt
            let h = homeAt(p)
            switch p.state {
            case 0:
                let k = min(1, dt * 9); p.x += (h.x - p.x) * k; p.y += (h.y - p.y) * k
            case 2:
                p.t += dt / 0.24
                let goal = p.ball ? hole : slot, k = min(1, dt * 20)
                p.x += (goal.x - p.x) * k; p.y += (goal.y - p.y) * k
                if p.t >= 1 { p.state = 3; p.t = 0; if !p.ball { drawer.append(i) } }
            case 3:
                if p.ball { p.t += dt; if p.t > 0.9 { p.state = 4; p.t = 0; S.pop() } }
            case 4:
                p.t += dt / 1.1
                let e = min(1, p.t), a = mouth, b = CGPoint(x: bx - bw * 0.82, y: bottom - r), ox = p.x
                if e < 0.35 { let q = (e / 0.35) * (e / 0.35); p.x = a.x + (b.x - a.x) * q; p.y = a.y - r * 0.3 + (b.y - a.y + r * 0.3) * q }
                else { let q = 1 - pow(1 - (e - 0.35) / 0.65, 2); p.x = b.x + (h.x - b.x) * q; p.y = b.y + (h.y - b.y) * q }
                p.rot += (p.x - ox) / r
                pieces[i] = p
                if p.t >= 1 { S.wood(PENTA[p.home + 1], 0.5); arrived(i); continue }
            case 5:
                p.t += dt / 0.5
                let e = clamp(p.t, 0, 1)
                p.x = p.fx + (h.x - p.fx) * e; p.y = p.fy + (h.y - p.fy) * e - sin(e * .pi) * u * 0.2
                pieces[i] = p
                if p.t >= 1 { S.glass(PENTA[p.home + 5], 0.5); arrived(i); continue }
            default: break
            }
            pieces[i] = p
        }
        if doneT >= 0 {
            doneT += dt
            if doneT > 2.5 {                                             // 새 판: 색을 바꿔 다시
                doneT = -1; through = []
                let cs = paints.shuffled()
                for i in pieces.indices { pieces[i].color = cs[(i + (pieces[i].ball ? 0 : 1)) % 3]; pieces[i].bump = 0 }
                S.pop()
            }
        }
    }

    private func piece(_ ctx: GraphicsContext, _ p: Piece, lift: Bool = false) {
        var s = (lift ? 1.12 : 1) * r
        var sx = 1.0
        if p.state == 2 { if p.ball { s *= 1 - p.t * 0.6 } else { sx = 1 - p.t * 0.85 } }
        let hop = p.bump < 0.3 ? sin(p.bump / 0.3 * .pi) * r * 0.35 : 0
        let bob = p.state == 0 ? sin(clock.T * 2 + Double(p.home) * 1.9 + (p.ball ? 0 : 1)) * 2 : 0
        var g = ctx
        g.translateBy(x: p.x, y: p.y - hop + bob); g.scaleBy(x: sx, y: 1)
        g.volume(CGRect(x: -s, y: -s, width: s * 2, height: s * 2)) { l in
            if p.ball {
                l.fill(ellipsePath(0, 0, s, s), with: .color(p.color))
                var c = l
                c.clip(to: ellipsePath(0, 0, s, s))
                c.fill(ellipsePath(0, 0, s * 1.1, s * 0.28, p.rot), with: .color(.cream.opacity(0.85)))
                l.fill(ellipsePath(-s * 0.35, -s * 0.42, s * 0.28, s * 0.15, -0.5), with: .color(.white.opacity(0.45)))
            } else {
                l.fill(ellipsePath(0, s * 0.1, s, s), with: .color(Color(hex: 0xc99a2a)))
                l.fill(ellipsePath(0, 0, s, s), with: .color(.mustard))
                l.stroke(ellipsePath(0, 0, s * 0.76, s * 0.76), with: .color(.white.opacity(0.5)), lineWidth: s * 0.08)
                Pen(g: l, k: s).star(0, 0, 0.48, p.color, 0)
            }
        }
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        Backdrops.room(ctx, W, H, wall: 0xeaf3ee, floor: 0xe8d2b0, floorY: wide ? 0.7 : 0.58)
        Backdrops.shadow(ctx, bx, bottom + 3, bw * 0.6)
        var g = ctx
        let tip = wob < 0.5 ? sin(wob * 32) * 0.035 * (1 - wob / 0.5) : 0
        g.translateBy(x: bx, y: bottom); g.rotate(by: .radians(tip)); g.translateBy(x: -bx, y: -bottom)
        // 서랍(상자 뒤에서 오른쪽으로 나온다)과 그 안의 동전
        let right = bx + bw / 2 + open * dw, dh = bh * 0.24
        let tray = CGRect(x: right - bw * 0.5, y: dy - dh / 2, width: bw * 0.5, height: dh)
        g.fill(Path(roundedRect: tray, cornerRadius: 6), with: .color(Color(hex: 0xb58a58)))
        g.fill(Path(roundedRect: tray.insetBy(dx: 5, dy: 5).offsetBy(dx: 0, dy: -3), cornerRadius: 4), with: .color(.walnut.opacity(0.55)))
        for (j, i) in drawer.enumerated() { var c = pieces[i]; let q = inDrawer(j); c.x = q.x; c.y = q.y; c.state = 3; c.bump = 9; piece(g, c) }
        g.fill(Path(roundedRect: CGRect(x: right - 8, y: dy - dh / 2 - 3, width: 12, height: dh + 6), cornerRadius: 5), with: .color(.beech))
        let k = knob, kx = k.x + (pull == nil && !drawer.isEmpty ? sin(clock.T * 5) * 3 : 0)
        g.fill(ellipsePath(kx, k.y, kr, kr), with: .color(.coral)); g.fill(ellipsePath(kx - kr * 0.3, k.y - kr * 0.35, kr * 0.3, kr * 0.17, -0.5), with: .color(.white.opacity(0.4)))
        // 미끄럼길
        var ramp = Path()
        ramp.move(to: CGPoint(x: bx - bw / 2 + 4, y: bottom - bh * 0.2 + r * 0.8)); ramp.addLine(to: CGPoint(x: bx - bw * 0.86, y: bottom)); ramp.addLine(to: CGPoint(x: bx - bw / 2 + 4, y: bottom)); ramp.closeSubpath()
        g.fill(ramp, with: .color(.beech))
        // 상자 몸통, 윗면의 구멍, 옆면의 틈
        let box = CGRect(x: bx - bw / 2, y: top, width: bw, height: bh)
        g.volume(box) { l in
            l.fill(Path(roundedRect: box, cornerRadius: bw * 0.07), with: .color(.sky))
            l.fill(Path(roundedRect: CGRect(x: bx + bw * 0.36, y: top, width: bw * 0.14, height: bh), cornerRadius: bw * 0.07), with: .color(Color(hex: 0x3f8cc4)))
            l.fill(Path(roundedRect: CGRect(x: bx - bw / 2 - 5, y: top - r * 0.55, width: bw + 10, height: r * 1.1), cornerRadius: r * 0.5), with: .color(.maple))
        }
        g.fill(ellipsePath(hole.x, hole.y, r * 1.3, r * 0.42), with: .color(.walnut))
        g.fill(ellipsePath(hole.x, hole.y + r * 0.08, r * 1.12, r * 0.3), with: .color(Color(hex: 0x3f2a1a)))
        g.fill(Path(roundedRect: CGRect(x: slot.x - r * 0.22, y: slot.y - r * 1.25, width: r * 0.44, height: r * 2.5), cornerRadius: r * 0.22), with: .color(Color(hex: 0x3f2a1a)))
        g.fill(ellipsePath(mouth.x + r * 0.5, mouth.y, r * 0.5, r * 1.05), with: .color(Color(hex: 0x3f2a1a)))
        g.fill(Path(roundedRect: CGRect(x: bx - bw * 0.3, y: dy - dh / 2, width: bw * 0.62, height: dh), cornerRadius: 6), with: .color(.white.opacity(0.22)))
        let d = g.pen(bx - bw * 0.06, top + bh * 0.42, k: bw)
        d.eyes(0, 0, 0.17, 0.045); d.blush(0, 0.08, 0.27)
        if wob < 0.5 { d.e(0, 0.1, 0.05, 0.06, .ink) } else { d.smile(0, 0.07, 0.08) }
        // 조각들
        for p in pieces where p.state == 0 { Backdrops.shadow(ctx, p.x, p.y + r * 1.02, r * 0.85); piece(ctx, p) }
        for p in pieces where p.state == 2 || p.state == 4 || p.state == 5 { if p.state != 5 || p.t >= 0 { piece(ctx, p) } }
        for p in pieces where p.state == 1 { piece(ctx, p, lift: true) }
        sparks.draw(ctx)
    }

    private func rattle() {
        wob = 0; S.knock(.wood, 0.6)
        for j in 1...3 { DispatchQueue.main.asyncAfter(deadline: .now() + 0.07 * Double(j)) { S.tick(j * 2) } }
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        switch phase {
        case .began:
            if pull == nil, hypot(p.x - knob.x, p.y - knob.y) < max(36, kr * 2.2) {
                pull = (id, p.x - knob.x); S.tick(3); Haptic.buzz(5); return
            }
            var best = -1, bd = max(38, r * 1.5)
            for (i, q) in pieces.enumerated() where q.state == 0 { let d = hypot(q.x - p.x, q.y - p.y); if d < bd { bd = d; best = i } }
            if best >= 0 {
                holds[id] = best; pieces[best].state = 1; pieces[best].x = p.x; pieces[best].y = p.y - r * 1.1
                S.pop(); Haptic.buzz(5)
            } else if abs(p.x - bx) < bw / 2 + 8, p.y > top - r, p.y < bottom {
                rattle(); Haptic.buzz(5)
                if pieces.contains(where: { $0.state == 3 }) { S.glass(PENTA[6], 0.3) }
            } else {
                S.tick(Int.random(in: 0...4)); sparks.add(0, p.x, p.y, vy: -140, life: 0.6, c: paints.randomElement()!)
            }
        case .moved:
            if let h = pull, h.id == id {
                let was = open
                open = clamp((p.x - h.dx - kr - bx - bw / 2) / dw, 0, 1)
                if Int(open * 6) != Int(was * 6) { S.tick(Int(open * 6)) }
                if open == 1, was < 1 { S.knock(.wood, 0.5); Haptic.buzz(6) }
            } else if let i = holds[id] {
                pieces[i].x = clamp(p.x, r, W - r); pieces[i].y = clamp(p.y - r * 1.1, H * 0.09, H - r)
            }
        case .ended:
            if let h = pull, h.id == id { pull = nil; return }
            guard let i = holds.removeValue(forKey: id) else { return }
            let q = pieces[i]
            let dh = hypot(q.x - hole.x, q.y - hole.y), ds = hypot(q.x - slot.x, q.y - slot.y)
            let atHole = dh < bw * 0.45 && dh <= ds, atSlot = ds < bw * 0.42 && ds < dh
            if (atHole && q.ball) || (atSlot && !q.ball) {
                pieces[i].state = 2; pieces[i].t = 0
                rattle(); Haptic.buzz(8)
                if q.ball { S.drop(PENTA[q.home + 2], 0.6) } else { S.glass(PENTA[q.home + 6] * 2, 0.5) }
            } else {
                pieces[i].state = 0; pieces[i].bump = 0
                if atHole || atSlot { Cheer.nope(); wob = 0.2 } else { S.wood(PENTA[q.home], 0.3) }
            }
        }
    }
}

extension Play {
    static let coinbox = Play(id: "coinbox", name: "쏙 상자", hint: "공과 동전을 상자에 쏙 넣어요.", make: { CoinboxPlay() }) { g, t in
        let d = g.pen(50, 86, k: 20)
        d.r(-1.3, -2.0, 2.6, 2.0, 0.2, .sky); d.r(-1.4, -2.2, 2.8, 0.4, 0.2, .maple)
        d.e(0, -2.0, 0.55, 0.16, .walnut)
        let f = (t * 0.6).truncatingRemainder(dividingBy: 1)
        if f < 0.7 { d.e(0, -3.4 + f * 2.0, 0.42, 0.42, .coral) }
        d.r(-0.7, -0.75, 1.4, 0.45, 0.1, Color(hex: 0x8cc4ea)); d.e(0, -0.52, 0.12, 0.12, .mustard)
    }
}
