import SwiftUI

/// 구슬 길 — 구불구불한 철사 셋(물결·고리·무지개)에 큰 구슬이 서너 알씩. 구슬을 끌면 철사를 따라서만 미끄러지고,
/// 구슬끼리 밀리며 딱 소리가 난다. 끝(별)까지 간 구슬은 종을 울리고, 모두 끝에 닿으면 환호 뒤에 주르륵 되돌아온다.
final class BeadsPlay: ToyModel {
    private struct Bead { var pos: Double; var color: Color; var atEnd = false, v = 0.0, pulse = 9.0 }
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
    private var u: Double { min(W, H) }
    private var r: Double { u * 0.065 }
    private var wires = [Wire(), Wire(), Wire()]
    private var holds: [Int: (w: Int, b: Int)] = [:]
    private var doneT = -1.0, sliding = false
    private let paints: [Color] = [.coral, .mustard, .sage, .sky, .plum]
    private let tints: [Color] = [.sky, .coral, .sage]

    /// 철사 모양(0…1 칸 안): 0 물결, 1 고리, 2 무지개
    private func curve(_ i: Int, _ s: Double) -> (Double, Double) {
        switch i {
        case 0: return (s, 0.5 - 0.38 * sin(s * TAU * 1.5))
        case 1: return (0.5 + (s - 0.5) * 0.9 - 0.45 * sin(TAU * (s - 0.5)), 0.85 - 0.35 * (1 + cos(TAU * (s - 0.5))))
        default: return (s, 0.88 - 0.76 * sin(.pi * s))
        }
    }
    private func lo(_ w: Wire, _ k: Int) -> Double { r + 2 * r * Double(k) }
    private func hi(_ w: Wire, _ k: Int) -> Double { w.L - r - 2 * r * Double(w.beads.count - 1 - k) }

    private func layout() {
        let wide = W > H * 1.15
        for i in 0..<3 {
            let old = wires[i].L
            let rect = wide ? CGRect(x: W * (0.04 + 0.31 * Double(i)), y: H * 0.16, width: W * 0.3, height: H * 0.76)
                            : CGRect(x: W * 0.06, y: H * (0.115 + 0.295 * Double(i)), width: W * 0.88, height: H * 0.27)
            let box = rect.insetBy(dx: r + 8, dy: r + 8)
            var pts: [CGPoint] = [], cum: [Double] = []
            for j in 0...140 {
                let c = curve(i, Double(j) / 140), p = CGPoint(x: box.minX + c.0 * box.width, y: box.minY + c.1 * box.height)
                cum.append(j == 0 ? 0 : cum[j - 1] + hypot(p.x - pts[j - 1].x, p.y - pts[j - 1].y)); pts.append(p)
            }
            wires[i].pts = pts; wires[i].cum = cum; wires[i].rect = rect
            if wires[i].beads.isEmpty {
                let n = i == 0 ? 4 : 3, cs = paints.shuffled()
                wires[i].beads = (0..<n).map { Bead(pos: lo(wires[i], $0), color: cs[$0]) }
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
        if changed { layout() }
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
                for k in wires[i].beads.indices { wires[i].beads[k].color = cs[k]; wires[i].beads[k].atEnd = false }
                wires[i].touching = [Bool](repeating: true, count: wires[i].beads.count - 1)
            }
            S.pop()
        }
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        Backdrops.room(ctx, W, H, wall: 0xf1ebf5, floor: 0xe6d3b0, floorY: 0.5)
        for (i, w) in wires.enumerated() {
            Backdrops.tray(ctx, w.rect.insetBy(dx: 4, dy: 4), radius: 22)
            guard let a = w.pts.first, let z = w.pts.last else { continue }
            let foot = Double(w.rect.maxY) - 12
            for q in [a, z] {                                            // 철사를 받치는 기둥
                var post = Path(); post.move(to: q); post.addLine(to: CGPoint(x: q.x, y: foot))
                ctx.stroke(post, with: .color(.beech), style: StrokeStyle(lineWidth: 9, lineCap: .round))
            }
            var path = Path()
            let shake = w.pluck < 0.4 ? sin(w.pluck * 60) * 3 * (1 - w.pluck / 0.4) : 0
            for (j, q) in w.pts.enumerated() {
                let q2 = CGPoint(x: q.x, y: q.y + shake * sin(Double(j) / 140 * .pi))
                if j == 0 { path.move(to: q2) } else { path.addLine(to: q2) }
            }
            ctx.stroke(path, with: .color(.white.opacity(0.6)), style: StrokeStyle(lineWidth: 10, lineCap: .round, lineJoin: .round))
            ctx.stroke(path, with: .color(tints[i]), style: StrokeStyle(lineWidth: 6, lineCap: .round, lineJoin: .round))
            ctx.fill(ellipsePath(a.x, a.y, 8, 8), with: .color(.walnut))
            ctx.pen(z.x, z.y, k: r * 0.62).star(0, 0, 1, .mustard, sin(clock.T * 1.5 + Double(i)) * 0.25)      // 가야 할 끝
            for (k, b) in w.beads.enumerated() {
                let p = w.at(b.pos)
                let s = (b.pulse < 0.3 ? 1 + sin(b.pulse / 0.3 * .pi) * 0.16 : 1 + sin(clock.T * 2 + Double(k + i * 3)) * 0.02) * r
                ctx.volume(CGRect(x: p.x - s, y: p.y - s, width: s * 2, height: s * 2)) { l in
                    l.fill(ellipsePath(p.x, p.y, s, s), with: .color(b.color))
                    l.fill(ellipsePath(p.x - s * 0.35, p.y - s * 0.42, s * 0.3, s * 0.16, -0.5), with: .color(.white.opacity(0.4)))
                }
                let d = ctx.pen(p.x, p.y, k: s)
                d.eyes(0, -0.05, 0.32, 0.11); d.smile(0, 0.25, 0.18)
            }
        }
        sparks.draw(ctx)
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        switch phase {
        case .began:
            var best: (w: Int, b: Int)?, bd = max(36, r * 1.6)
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
                S.tick(Int.random(in: 0...4)); sparks.add(0, p.x, p.y, vy: -140, life: 0.6, c: paints.randomElement()!)
            }
        case .moved:
            guard let h = holds[id], !sliding else { return }
            let w = wires[h.w], pos = w.beads[h.b].pos
            var bestD = Double.infinity, bestS = pos                     // 손가락을 철사 위에 내린다(지금 자리 근처에서만 찾아 고리에서 건너뛰지 않게)
            for (j, q) in w.pts.enumerated() where abs(w.cum[j] - pos) < r * 3.5 {
                let d = hypot(q.x - p.x, q.y - p.y); if d < bestD { bestD = d; bestS = w.cum[j] }
            }
            settle(h.w, moved: h.b, to: bestS)
        case .ended:
            if let h = holds.removeValue(forKey: id) { wires[h.w].beads[h.b].pulse = 0; S.tick(h.b) }
        }
    }
}

extension Play {
    static let beads = Play(id: "beads", name: "구슬 길", hint: "구슬을 길 따라 밀어요.", make: { BeadsPlay() }) { g, t in
        let d = g.pen(50, 86, k: 20)
        d.r(-1.9, -0.3, 3.8, 0.4, 0.2, .maple)
        d.arc(0, -0.3, 1.5, .sky, 0.16)
        let a = 0.5 + (sin(t * 1.4) + 1) * 1.0
        d.e(-cos(a) * 1.5, -0.3 - sin(a) * 1.5, 0.42, 0.42, .coral)
        d.e(-cos(a + 0.6) * 1.5, -0.3 - sin(a + 0.6) * 1.5, 0.42, 0.42, .mustard)
    }
}
