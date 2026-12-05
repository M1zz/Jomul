import SwiftUI

/// 구슬 길 — 구불구불한 철사 셋(물결·고리·무지개)에 큰 구슬이 서너 알씩. 구슬을 끌면 철사를 따라서만 미끄러지고,
/// 구슬끼리 밀리며 딱 소리가 난다. 끝(별)까지 간 구슬은 종을 울리고, 모두 끝에 닿으면 환호 뒤에 주르륵 되돌아온다.
/// 철사 셋이 한 나무 틀(받침과 기둥)에 걸린 장난감 하나로, 창가 탁자 위에 서 있다.
final class BeadsPlay: ToyModel {
    private struct Bead { var pos: Double; var paint: QaPaint; var atEnd = false, v = 0.0, pulse = 9.0 }
    private struct Wire {
        var pts: [CGPoint] = [], cum: [Double] = [], rect = CGRect.zero
        var beads: [Bead] = [], touching: [Bool] = [], pluck = 9.0
        var L: Double { cum.last ?? 1 }
        func at(_ d: Double) -> CGPoint {
            guard let j = cum.firstIndex(where: { $0 >= d }), j > 0 else { return d <= 0 ? pts[0] : pts[pts.count - 1] }
            let k = (d - cum[j - 1]) / max(0.001, cum[j] - cum[j - 1])
            return CGPoint(x: pts[j - 1].x + (pts[j].x - pts[j - 1].x) * k, y: pts[j - 1].y + (pts[j].y - pts[j - 1].y) * k)
        }
    }
    private var clock = Clock(), sparks = Sparks()
    private var W = 0.0, H = 0.0
    private var pad: Bool { Qa.pad(W, H) }
    private var wide: Bool { !pad && W > H * 1.15 }
    private var u: Double { pad ? 480 : min(W, H) }
    private var r: Double { pad ? 37 : max(30, u * 0.078) }
    private var frame = CGRect.zero                // 나무 틀(기둥 바깥에서 받침 바닥까지)
    private var postW: Double { pad ? 34 : max(20, u * 0.062) }
    private var baseH: Double { pad ? 44 : max(26, u * 0.085) }
    private var postX: [Double] = []
    private var gaze: CGPoint?, gazeT = 9.0, rollAt = 0.0, rolled = 0.0
    private var wires = [Wire(), Wire(), Wire()]
    private var holds: [Int: (w: Int, b: Int)] = [:]
    private var doneT = -1.0, sliding = false
    private let paints: [QaPaint] = QaPaint.five
    private let tints: [QaPaint] = [.sky, .coral, .sage]

    /// 철사 모양(0…1 칸 안): 0 물결, 1 고리, 2 무지개
    private func curve(_ i: Int, _ s: Double) -> (Double, Double) {
        switch i {
        case 0: return (s, 0.5 - 0.38 * sin(s * TAU * 1.5))
        case 1: return (0.5 + (s - 0.5) - 0.4 * sin(TAU * (s - 0.5)), 0.85 - 0.35 * (1 + cos(TAU * (s - 0.5))))
        default: return (s, 0.88 - 0.76 * sin(.pi * s))
        }
    }
    private func lo(_ w: Wire, _ k: Int) -> Double { r + 2 * r * Double(k) }
    private func hi(_ w: Wire, _ k: Int) -> Double { w.L - r - 2 * r * Double(w.beads.count - 1 - k) }

    private func layout() {
        // 세로·아이패드: 기둥 둘 사이에 철사 셋을 위아래로. 전화기 가로: 기둥 넷 사이 세 칸에 나란히.
        frame = pad ? CGRect(x: W / 2 - 280, y: max(H * 0.14, H / 2 - 430), width: 560, height: min(820, H * 0.76))
                    : wide ? CGRect(x: W * 0.04, y: H * 0.14, width: W * 0.92, height: H * 0.8)
                           : CGRect(x: W * 0.045, y: H * 0.125, width: W * 0.91, height: H * 0.8)
        let fx = Double(frame.minX), fw = Double(frame.width), top = Double(frame.minY) + postW * 0.9, inner = Double(frame.height) - baseH - postW * 0.9
        postX = wide ? (0..<4).map { fx + postW / 2 + Double($0) * (fw - postW) / 3 } : [fx + postW / 2, fx + fw - postW / 2]
        for i in 0..<3 {
            let old = wires[i].L
            let rect = wide ? CGRect(x: postX[i] + postW / 2, y: top, width: postX[i + 1] - postX[i] - postW, height: inner)
                            : CGRect(x: postX[0] + postW / 2, y: top + inner / 3 * Double(i), width: postX[1] - postX[0] - postW, height: inner / 3)
            let box = rect.insetBy(dx: -2, dy: r + (wide ? 10 : 5))
            var pts: [CGPoint] = [], cum: [Double] = []
            for j in 0...140 {
                let c = curve(i, Double(j) / 140), p = CGPoint(x: box.minX + c.0 * box.width, y: box.minY + c.1 * box.height)
                cum.append(j == 0 ? 0 : cum[j - 1] + hypot(p.x - pts[j - 1].x, p.y - pts[j - 1].y)); pts.append(p)
            }
            wires[i].pts = pts; wires[i].cum = cum; wires[i].rect = rect
            if wires[i].beads.isEmpty {
                let n = (i == 0 ? 4 : 3) + (pad ? 1 : 0), cs = paints.shuffled()
                wires[i].beads = (0..<n).map { Bead(pos: lo(wires[i], $0), paint: cs[$0]) }
                wires[i].touching = [Bool](repeating: true, count: n - 1)
            } else {
                for k in wires[i].beads.indices { wires[i].beads[k].pos *= wires[i].L / old }
                settle(i, quiet: true)
            }
        }
    }

    /// k번 구슬을 d로 옮기고 이웃을 민다. 새로 맞닿으면 딱, 끝에 닿으면 종.
    private func settle(_ i: Int, moved k: Int? = nil, to d: Double = 0, quiet: Bool = false) {
        var w = wires[i]
        let n = w.beads.count
        if let k {
            w.beads[k].pos = clamp(d, lo(w, k), hi(w, k))
            if k + 1 < n { for j in (k + 1)..<n { w.beads[j].pos = max(w.beads[j].pos, w.beads[j - 1].pos + 2 * r) } }
            for j in (0..<k).reversed() { w.beads[j].pos = min(w.beads[j].pos, w.beads[j + 1].pos - 2 * r) }
        }
        for j in 0..<n {
            w.beads[j].pos = clamp(w.beads[j].pos, lo(w, j), hi(w, j))
            if j + 1 < n {
                let t = w.beads[j + 1].pos - w.beads[j].pos < 2 * r + 1
                if t, !w.touching[j], !quiet { S.tick(j + i * 2); Haptic.buzz(4); w.beads[j].pulse = 0; w.beads[j + 1].pulse = 0 }
                w.touching[j] = t
            }
            let end = hi(w, j)
            if w.beads[j].pos >= end - 1, !w.beads[j].atEnd {
                w.beads[j].atEnd = true
                if !quiet, !sliding {
                    w.beads[j].pulse = 0
                    S.bell(PENTA[(i * 3 + n - 1 - j) % PENTA.count] * 2, 0.5); Haptic.buzz(7)
                    let p = w.at(end); sparks.burst(p.x, p.y, n: 6, speed: 150); World.shared.add(1)
                }
            } else if w.beads[j].pos < end - r { w.beads[j].atEnd = false }
        }
        wires[i] = w
        if !quiet, !sliding, doneT < 0, !wires.contains(where: { $0.beads.contains { !$0.atEnd } }) {
            doneT = 0; Cheer.win(&sparks, W / 2, H / 2)
        }
    }

    func tick(_ date: Date, _ size: CGSize) {
        let changed = W != size.width || H != size.height
        W = size.width; H = size.height
        let dt = clock.step(date); sparks.tick(dt)
        if changed {
            let first = wires[0].beads.isEmpty
            layout()
            if first, Qa.demo == 1 {                                     // (확인용) 밀던 중
                settle(0, moved: 1, to: wires[0].L * 0.55, quiet: true); settle(1, moved: 0, to: wires[1].L, quiet: true); settle(2, moved: 2, to: wires[2].L * 0.5, quiet: true)
                holds[-1] = (0, 1); gaze = wires[0].at(wires[0].beads[1].pos); gazeT = -99
            } else if first, Qa.demo == 2 { for i in 0..<3 { settle(i, moved: 0, to: wires[i].L, quiet: true) }; doneT = 0; Cheer.win(&sparks, W / 2, H / 2) }
        }
        gazeT += dt
        if Qa.demo == 2 { doneT = min(doneT, 1.2) }
        for i in 0..<3 { wires[i].pluck += dt; for k in wires[i].beads.indices { wires[i].beads[k].pulse += dt } }
        if doneT >= 0 {
            doneT += dt
            if doneT > 1.4, !sliding { sliding = true; holds = [:]; S.drop(PENTA[4], 0.5) }
        }
        guard sliding else { return }
        var moving = false                                               // 주르륵: 구슬이 처음 자리로 미끄러져 돌아온다
        for i in 0..<3 {
            for k in wires[i].beads.indices {
                var b = wires[i].beads[k]
                let stop = lo(wires[i], k)
                guard b.pos > stop else { continue }
                b.v += 1500 * dt; b.pos -= b.v * dt
                if b.pos <= stop { b.pos = stop; b.v = 0; b.pulse = 0; b.atEnd = false; S.tick(k + i * 2) } else { moving = true }
                wires[i].beads[k] = b
            }
        }
        if !moving {
            sliding = false; doneT = -1
            for i in 0..<3 {                                             // 새 판: 구슬 색이 바뀐다
                let cs = paints.shuffled()
                for k in wires[i].beads.indices { wires[i].beads[k].paint = cs[k]; wires[i].beads[k].atEnd = false; wires[i].beads[k].pulse = 0.02 * Double(k) }
                wires[i].touching = [Bool](repeating: true, count: wires[i].beads.count - 1)
            }
            S.pop()
        }
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0, postX.count >= 2 else { return }
        let T = clock.T, fx = Double(frame.minX), fw = Double(frame.width), bottom = Double(frame.maxY), top = Double(frame.minY)
        let tableY = bottom - baseH * (pad ? 1.6 : 0.9)
        // 창가 탁자: 물방울 벽, (넓으면) 창과 선반, 나무 탁자
        Qa.wall(ctx, W, H, floorY: tableY, hex: 0xebe3f1, pattern: 1, tint: 0xffffff, strength: 0.5)
        if pad {
            Qa.window(ctx, CGRect(x: W * 0.5 - 150, y: H * 0.07, width: 300, height: W > H ? 190 : 250), t: T, curtain: 0xc9b6e6)
            Qa.shelf(ctx, W * 0.13, H * 0.3, 190, items: [(.duck, -0.45, 30), (.gift, 0.45, 28)], t: T)
            Qa.shelf(ctx, W * 0.87, H * 0.26, 190, items: [(.rocket, -0.4, 30), (.ball, 0.5, 22)], t: T)
            Qa.picture(ctx, CGRect(x: W * 0.87 - 55, y: H * 0.32, width: 110, height: 92), kind: 3, tilt: 0.03)
            Qa.picture(ctx, CGRect(x: W * 0.13 - 45, y: H * 0.36, width: 90, height: 104), kind: 1, tilt: -0.03)
            if W > H { Qa.wallClock(ctx, W * 0.26, H * 0.16, 44, t: T); Qa.bunting(ctx, CGPoint(x: W * 0.66, y: H * 0.07), CGPoint(x: W + 30, y: H * 0.1), sag: 50, n: 8, t: T) }
        } else {
            Qa.bunting(ctx, CGPoint(x: -20, y: H * 0.04), CGPoint(x: W + 20, y: H * 0.05), sag: wide ? 20 : 30, n: wide ? 15 : 9, t: T)
        }
        ctx.fill(Path(CGRect(x: -BLEED, y: tableY - 10, width: W + BLEED * 2, height: 10)), with: .color(Qa.col(0xb98a55)))
        Qa.planks(ctx, W, H, floorY: tableY, hex: 0xe0bc8a)
        if pad {
            ctx.thing(.bear, fx - 120, bottom + 40, k: 74, t: T, a: gazeT < 0.6 ? gazeT / 0.6 : 0, flip: true)         // 구경하는 곰
            Qa.blocks(ctx, fx + fw + 110, bottom + 30, 42); Qa.plant(ctx, W * 0.94, tableY + 50, 64, t: T, pot: 0xc9b6e6)
            ctx.thing(.train, fx + fw + 150, bottom + 150, k: 40, t: T)
        }
        // 나무 틀: 받침, 기둥, 기둥 머리 공
        Qa.contact(ctx, fx + fw / 2, bottom + 2, fw * 0.56, 0.24, flat: 0.05)
        Qa.wood(ctx, Qa.rr(fx - postW * 0.5, bottom - baseH, fw + postW, baseH, baseH * 0.36), Qa.oak, seed: 4)
        ctx.fill(Qa.rr(fx - postW * 0.2, bottom - baseH * 0.82, fw + postW * 0.4, baseH * 0.13, baseH * 0.07), with: .color(.white.opacity(0.35)))
        // 철사(기둥 뒤로 들어간다)
        for (i, w) in wires.enumerated() {
            var path = Path()
            let shake = w.pluck < 0.5 ? sin(w.pluck * 60) * 4 * pow(1 - w.pluck / 0.5, 2) : 0
            for (j, q) in w.pts.enumerated() {
                let q2 = CGPoint(x: q.x, y: q.y + shake * sin(Double(j) / 140 * .pi))
                if j == 0 { path.move(to: q2) } else { path.addLine(to: q2) }
            }
            let lw = pad ? 10.0 : 9.0
            ctx.stroke(path.offsetBy(dx: 0, dy: 4), with: .color(Qa.col(0x4a3050, 0.1)), style: StrokeStyle(lineWidth: lw, lineCap: .round, lineJoin: .round))
            ctx.stroke(path, with: .color(tints[i].lo), style: StrokeStyle(lineWidth: lw, lineCap: .round, lineJoin: .round))
            ctx.stroke(path.offsetBy(dx: 0, dy: -1.2), with: .color(tints[i].c), style: StrokeStyle(lineWidth: lw - 2.4, lineCap: .round, lineJoin: .round))
            ctx.stroke(path.offsetBy(dx: 0, dy: -2.6), with: .color(.white.opacity(0.45)), style: StrokeStyle(lineWidth: 2.4, lineCap: .round, lineJoin: .round))
        }
        for (j, x) in postX.enumerated() {
            Qa.wood(ctx, Qa.rr(x - postW / 2, top + postW * 0.3, postW, bottom - baseH * 0.6 - top - postW * 0.3, postW * 0.3), Qa.beech, vertical: true, seed: j + 1)
            Qa.ball(ctx, x, top + postW * 0.2, postW * 0.62, [QaPaint.coral, .mustard, .sage, .plum][j % 4])
        }
        for (i, w) in wires.enumerated() {
            guard let z = w.pts.last else { continue }
            // 가야 할 끝: 기둥에 붙은 별이 은은히 빛난다
            let sx = z.x + postW / 2 + 2, got = w.beads.last?.atEnd ?? false
            Qa.glow(ctx, sx, z.y, postW * 1.15, T + Double(i), Color(hex: 0xfff2b0), got ? 0.95 : 0.6)
            ctx.pen(sx, z.y, k: postW * 0.5).star(0, 0.08, 1, QaPaint.mustard.deep, sin(T * 1.5 + Double(i)) * 0.25)
            ctx.pen(sx, z.y, k: postW * 0.5).star(0, 0, 1, .mustard, sin(T * 1.5 + Double(i)) * 0.25)
        }
        for (i, w) in wires.enumerated() {
            for (k, b) in w.beads.enumerated() {
                let p = w.at(b.pos), held = holds.values.contains { $0.w == i && $0.b == k }
                let s = (1 + Qa.jelly(b.pulse, 0.45, 22) * 0.16 + sin(T * 2 + Double(k + i * 3)) * 0.015) * r * (held ? 1.1 : 1)
                Qa.lifted(ctx, held ? 0.7 : 0.12) { l in Qa.ball(l, p.x, p.y, s, b.paint) }
                Qa.face(ctx, p.x, p.y + s * 0.04, k: s * 0.74, t: T, seed: Double(k * 3 + i * 5), look: gazeT < 2.5 ? Qa.look(p.x, p.y, gaze) : .zero,
                        mood: doneT >= 0 ? 3 : held ? 2 : b.pulse < 0.35 ? 1 : b.atEnd ? 3 : 0)
            }
        }
        sparks.draw(ctx)
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        if phase != .ended { gaze = p; gazeT = 0 }
        switch phase {
        case .began:
            var best: (w: Int, b: Int)?, bd = max(40, r * 1.5)
            var wd = 34.0, wi = -1
            for (i, w) in wires.enumerated() {
                for (k, b) in w.beads.enumerated() { let q = w.at(b.pos), d = hypot(q.x - p.x, q.y - p.y); if d < bd { bd = d; best = (i, k) } }
                for q in w.pts { let d = hypot(q.x - p.x, q.y - p.y); if d < wd { wd = d; wi = i } }
            }
            if let best, !sliding {
                holds[id] = best; wires[best.w].beads[best.b].pulse = 0
                S.wood(PENTA[best.b + best.w * 2], 0.4); Haptic.buzz(5)
            } else if wi >= 0 {
                wires[wi].pluck = 0; S.pluck(PENTA[wi * 2 + 1], 0.5); Haptic.buzz(4)
            } else {
                S.tick(Int.random(in: 0...4)); Haptic.buzz(3); sparks.add(0, p.x, p.y, vy: -140, life: 0.6, c: paints.randomElement()!.c)
            }
        case .moved:
            guard let h = holds[id], !sliding else { return }
            let w = wires[h.w], pos = w.beads[h.b].pos
            var bestD = Double.infinity, bestS = pos                     // 손가락을 철사 위에 내린다(지금 자리 근처에서만 찾아 고리에서 건너뛰지 않게)
            for (j, q) in w.pts.enumerated() where abs(w.cum[j] - pos) < r * 3.5 {
                let d = hypot(q.x - p.x, q.y - p.y); if d < bestD { bestD = d; bestS = w.cum[j] }
            }
            settle(h.w, moved: h.b, to: bestS)
            rolled += abs(wires[h.w].beads[h.b].pos - pos)                 // 철사를 타는 소리: 조금 갈 때마다 도르륵(촘촘하지 않게)
            if rolled > r * 0.9, clock.T - rollAt > 0.075 {
                S.wood(PENTA[(h.b + h.w * 2) % 5 + 5] * Double.random(in: 0.97...1.03), clamp(rolled / r * 0.06, 0.06, 0.16)); rollAt = clock.T; rolled = 0
            }
        case .ended:
            if let h = holds.removeValue(forKey: id) { wires[h.w].beads[h.b].pulse = 0; S.tick(h.b) }
        }
    }
}

extension Play {
    static let beads = Play(id: "beads", name: "구슬 길", hint: "구슬을 길 따라 밀어요.", make: { Qa.toy(BeadsPlay()) }) { g, t in
        // 받침과 기둥 둘, 무지개 철사를 오가는 웃는 구슬 둘
        var arc = Path()
        arc.move(to: CGPoint(x: 20, y: 76)); arc.addCurve(to: CGPoint(x: 80, y: 76), control1: CGPoint(x: 22, y: 10), control2: CGPoint(x: 78, y: 10))
        g.stroke(arc, with: .color(QaPaint.sky.c), style: StrokeStyle(lineWidth: 4.5, lineCap: .round))
        Qa.wood(g, Qa.rr(14, 40, 8, 42, 4), Qa.beech, grain: 0); Qa.wood(g, Qa.rr(78, 40, 8, 42, 4), Qa.beech, grain: 0)
        Qa.wood(g, Qa.rr(8, 78, 84, 10, 5), Qa.oak, grain: 0)
        let e = 0.5 + sin(t * 1.3) * 0.26
        for (j, p) in [QaPaint.coral, .mustard].enumerated() {
            let s = e + (Double(j) - 0.5) * 0.3, q = 1 - s
            let x = q * q * q * 20 + 3 * q * q * s * 22 + 3 * q * s * s * 78 + s * s * s * 80, y = q * q * q * 76 + 3 * q * q * s * 10 + 3 * q * s * s * 10 + s * s * s * 76
            Qa.ball(g, x, y, 10, p); Qa.face(g, x, y + 0.5, k: 8, t: t, seed: Double(j) * 2, blush: false)
        }
    }
}
