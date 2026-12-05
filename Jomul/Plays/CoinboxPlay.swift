import SwiftUI

/// 쏙 상자 — 위에는 둥근 구멍, 옆에는 길쭉한 틈, 아래에는 서랍이 달린 상자와 공 셋·동전 셋.
/// 공을 구멍에 넣으면 달그락 사라졌다가 잠시 뒤 미끄럼길로 데굴데굴 나오고,
/// 동전을 틈에 넣으면 서랍에 모인다. 서랍 손잡이를 끌어당겨 열면 동전이 튀어나온다. 없어진 게 아니라 안에 있다!
final class CoinboxPlay: ToyModel {
    private struct Piece {
        var ball: Bool, paint: QaPaint, home: Int
        var x = 0.0, y = 0.0, vx = 0.0, vy = 0.0
        var state = 0                 // 0 제자리, 1 손에 들림, 2 들어가는 중, 3 상자 안, 4 굴러 나오는 중(공), 5 튀어나오는 중(동전)
        var t = 0.0, rot = 0.0, bump = 9.0, fx = 0.0, fy = 0.0
    }
    private var clock = Clock(), sparks = Sparks()
    private var W = 0.0, H = 0.0
    private var pad: Bool { Qa.pad(W, H) }
    private var u: Double { pad ? 480 : min(W, H) }
    private var gaze: CGPoint?, gazeT = 9.0
    private var pieces: [Piece] = []
    private var holds: [Int: Int] = [:]
    private var drawer: [Int] = []                 // 서랍 속 동전
    private var pull: (id: Int, dx: Double)?
    private var open = 0.0, wob = 9.0, doneT = -1.0
    private var through: Set<Int> = []
    private let paints: [QaPaint] = [.coral, .sage, .plum, .mustard]

    private var wide: Bool { !pad && W > H * 1.15 }
    private var r: Double { pad ? 42 : max(31, u * 0.083) }
    private var bw: Double { pad ? 300 : u * 0.48 }
    private var bh: Double { pad ? 320 : u * (wide ? 0.56 : 0.52) }
    private var bx: Double { pad ? W / 2 - 10 : wide ? W / 2 : W * 0.47 }
    private var bottom: Double { H * (pad ? 0.64 : wide ? 0.84 : 0.62) }
    private var floorY: Double { H * (pad ? 0.52 : wide ? 0.6 : 0.47) }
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
        let zig = p.home == 1 ? 1.0 : 0.0
        if pad { return CGPoint(x: bx + (p.ball ? -430 + 105 * i : 250 + 100 * i), y: bottom + 50 + zig * 70) }
        if wide { return CGPoint(x: W * (p.ball ? 0.06 + 0.085 * i : 0.79 + 0.08 * i), y: bottom - r * 0.4 - zig * H * 0.13 + H * 0.06) }
        return CGPoint(x: W * (p.ball ? 0.13 + 0.1 * i : 0.67 + 0.1 * i), y: H * (0.775 + zig * 0.125))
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
            pieces = (0..<6).map { Piece(ball: $0 < 3, paint: $0 < 3 ? cs[$0 % 3] : cs[($0 + 1) % 3], home: $0 % 3) }
            for i in pieces.indices { let h = homeAt(pieces[i]); pieces[i].x = h.x; pieces[i].y = h.y }
            if Qa.demo == 1 {                                            // (확인용) 공을 구멍 위로 든 순간, 동전 하나는 서랍 속
                pieces[0].state = 1; pieces[0].x = hole.x + r * 1.5; pieces[0].y = hole.y - r * 2; holds[-1] = 0; gaze = CGPoint(x: pieces[0].x, y: pieces[0].y); gazeT = -99
                pieces[3].state = 3; drawer = [3]
            } else if Qa.demo == 2 { through = [0, 1, 2, 3, 4]; arrived(5) }
            else if Qa.demo == 3 { pieces[3].state = 3; pieces[4].state = 3; drawer = [3, 4]; pull = (-1, 0); open = 0.62 }
        }
        wob += dt; gazeT += dt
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
                p.vx += ((h.x - p.x) * 130 - p.vx * 14) * dt; p.vy += ((h.y - p.y) * 130 - p.vy * 14) * dt; p.x += p.vx * dt; p.y += p.vy * dt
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
            if doneT > 2.5, Qa.demo != 2 {                                             // 새 판: 색을 바꿔 다시
                doneT = -1; through = []
                let cs = paints.shuffled()
                for i in pieces.indices { pieces[i].paint = cs[(i + (pieces[i].ball ? 0 : 1)) % 3]; pieces[i].bump = -0.06 * Double(i) }
                S.pop()
            }
        }
    }

    private func piece(_ ctx: GraphicsContext, _ p: Piece, lift: Bool = false) {
        var s = (lift ? 1.12 : 1) * r
        var sx = 1.0
        if p.state == 2 { if p.ball { s *= 1 - p.t * 0.6 } else { sx = 1 - p.t * 0.85 } }
        let hop = p.bump >= 0 && p.bump < 0.3 ? sin(p.bump / 0.3 * .pi) * r * 0.35 : 0, j = Qa.jelly(p.bump - 0.3, 0.35, 22) * 0.1
        let bob = p.state == 0 ? sin(clock.T * 2 + Double(p.home) * 1.9 + (p.ball ? 0 : 1)) * 1.6 : 0
        var g = ctx
        g.translateBy(x: p.x, y: p.y + r - hop + bob); g.scaleBy(x: sx * (1 + j), y: 1 - j); g.translateBy(x: 0, y: -r)
        Qa.lifted(g, lift ? 1 : 0.08) { l in
            if p.ball {
                Qa.ball(l, 0, 0, s, p.paint)
                var c = l
                c.clip(to: ellipsePath(0, 0, s, s))
                c.fill(ellipsePath(0, 0, s * 1.1, s * 0.26, p.rot), with: .color(Color.cream.opacity(0.9)))
                c.fill(ellipsePath(0, 0, s * 0.26, s * 1.1, p.rot), with: .color(Color.cream.opacity(0.9)))
            } else {                                                     // 나무 동전: 도톰한 옆면, 테, 가운데 칠한 별
                l.fill(ellipsePath(0, s * 0.13, s, s), with: .color(Qa.col(Qa.mix(Qa.oak, 0x6a3f1c, 0.3))))
                Qa.wood(l, ellipsePath(0, 0, s, s), Qa.maple, seed: p.home + 2, grain: 0.8)
                l.stroke(ellipsePath(0, 0, s * 0.78, s * 0.78), with: .color(Qa.col(Qa.oak, 0.7)), lineWidth: max(2.5, s * 0.08))
                Pen(g: l, k: s).star(0, 0.05, 0.5, p.paint.deep, 0); Pen(g: l, k: s).star(0, 0, 0.5, p.paint.c, 0)
            }
        }
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        let T = clock.T, fy = floorY
        // 놀이방 한구석: 마름모 무늬 벽, 선반과 액자, 마루와 깔개
        Qa.wall(ctx, W, H, floorY: fy, hex: 0xf7ecca, pattern: 4, tint: 0xf0d79a, strength: 0.6)
        Qa.wainscot(ctx, W, floorY: fy, height: min(104, H * 0.1), hex: 0xfbf6ea)
        Qa.planks(ctx, W, H, floorY: fy, hex: 0xe1c292)
        if pad {
            Qa.window(ctx, CGRect(x: W * 0.72, y: H * 0.11, width: 230, height: 270), t: T, curtain: 0x9fd0c0)
            Qa.shelf(ctx, W * 0.24, H * 0.22, 320, items: [(.robot, -0.6, 36), (.clock, -0.05, 30), (.chick, 0.55, 28)], t: T)
            Qa.picture(ctx, CGRect(x: W * 0.14, y: H * 0.28, width: 120, height: 100), kind: 0, tilt: -0.03); Qa.picture(ctx, CGRect(x: W * 0.14 + 140, y: H * 0.29, width: 84, height: 100), kind: 2, tilt: 0.04)
            Qa.basket(ctx, W * 0.08, fy + 30, 66, t: T, toys: [.bear, .ball]); Qa.plant(ctx, W * 0.94, fy + 30, 72, t: T)
            Qa.blocks(ctx, W * 0.22, fy + 34, 40)
        } else if wide {
            Qa.shelf(ctx, W * 0.17, H * 0.3, W * 0.22, items: [(.robot, -0.5, H * 0.07), (.chick, 0.5, H * 0.055)], t: T)
            Qa.picture(ctx, CGRect(x: W * 0.74, y: H * 0.12, width: W * 0.1, height: H * 0.22), kind: 0, tilt: -0.03); Qa.picture(ctx, CGRect(x: W * 0.86, y: H * 0.16, width: W * 0.07, height: H * 0.2), kind: 2, tilt: 0.04)
            Qa.plant(ctx, W * 0.96, fy + 10, H * 0.14, t: T)
        } else {
            Qa.shelf(ctx, W * 0.26, H * 0.2, W * 0.38, items: [(.robot, -0.5, W * 0.085), (.chick, 0.5, W * 0.065)], t: T)
            Qa.picture(ctx, CGRect(x: W * 0.62, y: H * 0.13, width: W * 0.26, height: H * 0.105), kind: 0, tilt: -0.03)
            Qa.plant(ctx, W * 0.91, fy + 10, W * 0.13, t: T); Qa.basket(ctx, W * 0.1, fy + 10, W * 0.1, t: T, toys: [.bear])
        }
        Qa.rug(ctx, pad ? bx : W / 2, pad ? bottom + 55 : wide ? bottom + H * 0.02 : (bottom + H) / 2 - H * 0.01, pad ? 560 : W * (wide ? 0.56 : 0.6), pad ? 150 : wide ? H * 0.15 : (H - fy) * 0.4, [0xa6d8cc, 0xf8ecd6, 0xcdeae2, 0xf8ecd6])
        Qa.contact(ctx, bx, bottom + 3, bw * 0.62, 0.26, flat: 0.1)
        var g = ctx
        let tip = wob < 0.5 ? sin(wob * 32) * 0.035 * (1 - wob / 0.5) : 0
        g.translateBy(x: bx, y: bottom); g.rotate(by: .radians(tip)); g.translateBy(x: -bx, y: -bottom)
        let holding = holds.values.first.map { pieces[$0] }
        // 서랍(상자 뒤에서 오른쪽으로 나온다)과 그 안의 동전
        let right = bx + bw / 2 + open * dw, dh = bh * 0.26, x0 = bx - bw / 2
        let tray = CGRect(x: right - bw * 0.5, y: dy - dh / 2, width: bw * 0.5, height: dh)
        Qa.wood(g, Path(roundedRect: tray, cornerRadius: 7), Qa.oak, grain: 0.6)
        g.fill(Path(roundedRect: tray.insetBy(dx: 6, dy: 6).offsetBy(dx: 0, dy: -4), cornerRadius: 5), with: .color(Qa.col(0x5a3d26, 0.6)))
        for (j, i) in drawer.enumerated() { var c = pieces[i]; let q = inDrawer(j); c.x = q.x; c.y = q.y; c.state = 3; c.bump = 9; piece(g, c) }
        g.fill(Qa.rr(Double(tray.minX), dy + dh * 0.1, Double(tray.width), dh * 0.4, 6), with: .color(Qa.col(Qa.oak)))                        // 서랍 앞턱(동전이 그 뒤에 담긴다)
        Qa.wood(g, Qa.rr(right - 9, dy - dh / 2 - 4, 15, dh + 8, 6), Qa.beech, vertical: true, grain: 0)
        let k = knob, kx = k.x + (pull == nil && !drawer.isEmpty ? sin(T * 5) * 3 : 0)
        if pull == nil, !drawer.isEmpty { Qa.glow(g, kx, k.y, kr * 2.3, T, Color(hex: 0xfff2b0), 0.95) }                                      // 동전이 모였다: 손잡이를 당겨요
        Qa.ball(g, kx, k.y, kr * (pull != nil ? 1.12 : 1), .coral)
        // 미끄럼길
        Qa.wood(g, Qa.poly([(x0 + 4, bottom - bh * 0.2 + r * 0.8), (bx - bw * 0.88, bottom - 3), (bx - bw * 0.88, bottom), (x0 + 4, bottom)]), Qa.beech, grain: 0)
        // 상자 몸통, 윗면의 구멍, 옆면의 틈
        Qa.wood(g, Qa.rr(x0 - 6, bottom - bh * 0.07, bw + 12, bh * 0.07, bh * 0.03), Qa.oak, grain: 0)
        Qa.solid(g, Qa.rr(x0, top, bw, bh - bh * 0.03, bw * 0.07), .sky)
        g.fill(Qa.rr(x0 + bw * 0.06, top + bh * 0.1, bw * 0.05, bh * 0.76, bw * 0.025), with: .color(.white.opacity(0.2)))
        g.fill(Qa.rr(bx + bw * 0.34, top + r * 0.4, bw * 0.16, bh * 0.52, bw * 0.05), with: .color(QaPaint.sky.lo))                           // 틈이 난 옆 기둥
        if let h = holding, !h.ball { Qa.glow(g, slot.x, slot.y, r * 1.9, T, Color(hex: 0xfff2b0), 0.95) }
        g.fill(Qa.rr(slot.x - r * 0.34, slot.y - r * 1.4, r * 0.68, r * 2.8, r * 0.3), with: .color(Qa.col(0xf5d36a)))
        g.fill(Qa.rr(slot.x - r * 0.2, slot.y - r * 1.22, r * 0.4, r * 2.44, r * 0.2), with: .color(Qa.col(0x3a2616)))
        // 서랍 자리(앞판)와 공이 나오는 굴
        g.fill(Qa.rr(bx - bw * 0.14, dy - dh / 2, bw * 0.64, dh, 8), with: .color(QaPaint.sky.lo.opacity(0.7)))
        g.fill(Qa.rr(bx - bw * 0.14 + 4, dy - dh / 2 + 4, bw * 0.64 - 8, dh - 8, 6), with: .color(QaPaint.sky.hi.opacity(0.55)))
        let mr = r * 1.12
        var arch = Path()
        arch.move(to: CGPoint(x: x0, y: bottom - bh * 0.035)); arch.addLine(to: CGPoint(x: x0, y: mouth.y))
        arch.addArc(center: CGPoint(x: x0 + mr * 0.2, y: mouth.y), radius: mr, startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false)
        arch.addLine(to: CGPoint(x: x0 + mr * 1.2, y: bottom - bh * 0.035)); arch.closeSubpath()
        var ag = g
        ag.clip(to: Qa.rr(x0, top, bw, bh - bh * 0.03, bw * 0.07))
        ag.fill(arch, with: .linearGradient(Gradient(colors: [Qa.col(0x2e1c10), Qa.col(0x5a3d26)]), startPoint: CGPoint(x: 0, y: mouth.y - mr), endPoint: CGPoint(x: 0, y: bottom)))
        // 나무 윗판과 둥근 구멍(깊이가 보인다)
        Qa.wood(g, Qa.rr(x0 - 7, top - r * 0.6, bw + 14, r * 1.2, r * 0.5), Qa.maple, seed: 7)
        if let h = holding, h.ball { Qa.glow(g, hole.x, hole.y, r * 2.1, T, Color(hex: 0xfff2b0), 0.95) }
        g.fill(ellipsePath(hole.x, hole.y + 2, r * 1.38, r * 0.46), with: .color(.white.opacity(0.5)))
        g.fill(ellipsePath(hole.x, hole.y, r * 1.34, r * 0.44), with: .color(Qa.col(0x9a6f42)))
        var hg = g
        hg.clip(to: ellipsePath(hole.x, hole.y, r * 1.34, r * 0.44))
        hg.fill(ellipsePath(hole.x, hole.y + r * 0.16, r * 1.3, r * 0.42), with: .color(Qa.col(0x2e1c10)))
        // 얼굴: 든 조각을 바라보고, 삼키면 꿀꺽 놀란다
        let fx = bx - bw * 0.1, fcy = top + bh * 0.38
        Qa.face(g, fx, fcy, k: bw * 0.2, t: T, look: gazeT < 2.5 ? Qa.look(fx, fcy, gaze) : .zero, mood: doneT >= 0 ? 3 : wob < 0.5 ? 1 : holding != nil ? 2 : 0)
        // 조각들
        for p in pieces where p.state == 0 { Qa.contact(ctx, p.x, p.y + r * 1.0, r * 0.82, 0.22, flat: 0.22); piece(ctx, p) }
        for p in pieces where p.state == 2 || p.state == 4 || p.state == 5 { if p.state != 5 || p.t >= 0 { piece(ctx, p) } }
        for p in pieces where p.state == 1 { piece(ctx, p, lift: true) }
        sparks.draw(ctx)
    }

    private func rattle() {
        wob = 0; S.knock(.wood, 0.6)
        for j in 1...3 { DispatchQueue.main.asyncAfter(deadline: .now() + 0.07 * Double(j)) { S.tick(j * 2) } }
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        if phase != .ended { gaze = p; gazeT = 0 }
        switch phase {
        case .began:
            if pull == nil, hypot(p.x - knob.x, p.y - knob.y) < max(40, kr * 2.2) {
                pull = (id, p.x - knob.x); S.tick(3); Haptic.buzz(5); return
            }
            var best = -1, bd = max(44, r * 1.4)
            for (i, q) in pieces.enumerated() where q.state == 0 { let d = hypot(q.x - p.x, q.y - p.y); if d < bd { bd = d; best = i } }
            if best >= 0 {
                holds[id] = best; pieces[best].state = 1; pieces[best].x = p.x; pieces[best].y = p.y - r * 1.1; pieces[best].vx = 0; pieces[best].vy = 0
                S.pop(); Haptic.buzz(5)
            } else if abs(p.x - bx) < bw / 2 + 8, p.y > top - r, p.y < bottom {
                rattle(); Haptic.buzz(5)
                if pieces.contains(where: { $0.state == 3 }) { S.glass(PENTA[6], 0.3) }
            } else {
                S.tick(Int.random(in: 0...4)); Haptic.buzz(3); sparks.add(0, p.x, p.y, vy: -140, life: 0.6, c: paints.randomElement()!.c)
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
            if let h = pull, h.id == id { pull = nil; S.tick(1); return }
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
    static let coinbox = Play(id: "coinbox", name: "쏙 상자", hint: "공과 동전을 상자에 쏙 넣어요.", make: { Qa.toy(CoinboxPlay()) }) { g, t in
        // 웃는 상자: 위 구멍으로 공이 쏙 떨어지고, 옆으로 서랍이 살짝 나왔다 들어간다
        let f = (t * 0.55).truncatingRemainder(dividingBy: 1), dr = max(0, sin(t * 1.1)) * 7
        Qa.wood(g, Qa.rr(64, 68, 20 + dr, 12, 3), Qa.oak, grain: 0); Qa.ball(g, 86 + dr, 74, 4.5, .coral)
        Qa.solid(g, Qa.rr(22, 42, 52, 45, 5), .sky)
        Qa.wood(g, Qa.rr(19, 37, 58, 10, 4), Qa.maple, grain: 0)
        g.fill(ellipsePath(46, 41, 13, 4), with: .color(Qa.col(0x3a2616)))
        if f < 0.62 {
            var c = g
            c.clip(to: Path(CGRect(x: 0, y: 0, width: 100, height: 42)))
            let y = 8 + Qa.smooth(f / 0.62) * Qa.smooth(f / 0.62) * 36
            Qa.ball(c, 46, y, 10, .coral)
        }
        Qa.face(g, 44, 60, k: 11, t: t, mood: f > 0.55 && f < 0.8 ? 1 : 0)
    }
}
