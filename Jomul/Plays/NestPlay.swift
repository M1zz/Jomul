import SwiftUI

/// 포개는 컵 — 크기가 다른 컵 다섯. 컵을 다른 컵 속으로 끌어다 놓으면 "톡" 하고 포개지고,
/// 컵 위쪽으로 가져가면 뒤집혀서 탑으로 쌓인다. 탑을 누르면 와르르 무너지고, 포갠 컵을 누르면 다시 튀어나온다.
/// 다섯을 하나로 포개거나 다섯 층 탑을 쌓으면 환호.
final class NestPlay: ToyModel {
    private struct Cup { var color: Color; var x = 0.0, y = 0.0, f = 0.0, spin = 0.0, hop = 9.0 }   // y는 컵 바닥, f는 뒤집힌 정도
    private struct Pile {
        let id: Int
        var cups: [Int]                    // 큰 것부터(0이 가장 큰 컵)
        var tower = false, slot = 0
        var drag: CGPoint?, start = CGPoint.zero, moved = false
        var hover: Int?, hoverTop = false
    }
    private var clock = Clock(), sparks = Sparks()
    private var W = 0.0, H = 0.0
    private var cups: [Cup] = []
    private var piles: [Pile] = []
    private var holds: [Int: Int] = [:]           // 손가락 → 더미 id
    private var nextID = 0, doneT = -1.0
    private let paints: [Color] = [.coral, .mustard, .sage, .sky, .plum]

    private var wide: Bool { W > H * 1.15 }
    private var cw: Double { wide ? min(W * 0.16, H * 0.3) : min(W * 0.26, H * 0.2) }
    private var hk: Double { min(cw * 0.9, (H * (wide ? 0.88 : 0.62) - H * 0.1) / 3.75) }
    private func w(_ i: Int) -> Double { cw * (1 - 0.13 * Double(i)) }
    private func h(_ i: Int) -> Double { hk * (1 - 0.13 * Double(i)) }
    private func slotAt(_ i: Int) -> CGPoint {
        if wide { return CGPoint(x: W * (0.12 + 0.19 * Double(i)), y: H * 0.88) }
        return i < 3 ? CGPoint(x: W * (0.2 + 0.3 * Double(i)), y: H * 0.62) : CGPoint(x: W * (0.33 + 0.34 * Double(i - 3)), y: H * 0.88)
    }
    private func base(_ p: Pile) -> CGPoint {
        if let d = p.drag { return CGPoint(x: d.x, y: d.y - 12) }
        return slotAt(p.slot)
    }
    private func height(_ p: Pile) -> Double {
        p.tower ? p.cups.reduce(0) { $0 + h($1) } : h(p.cups[0]) + 0.07 * hk * Double(p.cups.count - 1)
    }
    private func make(_ cs: [Int], slot: Int) -> Pile { nextID += 1; return Pile(id: nextID, cups: cs, slot: slot) }

    /// 더미를 풀어 빈자리에 하나씩 흩어 놓는다
    private func scatter(_ pi: Int) {
        let p = piles.remove(at: pi)
        let free = (0..<5).filter { s in !piles.contains { $0.slot == s } }.shuffled()
        for (j, c) in p.cups.enumerated() {
            piles.append(make([c], slot: free[j])); cups[c].spin = Double.random(in: -3...3)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.07 * Double(j)) { S.wood(PENTA[c + 1], 0.45) }
        }
    }

    func tick(_ date: Date, _ size: CGSize) {
        let fresh = W == 0
        W = size.width; H = size.height
        let dt = clock.step(date); sparks.tick(dt)
        if fresh {
            let cs = paints.shuffled(), slots = [0, 1, 2, 3, 4].shuffled()
            cups = (0..<5).map { let s = slotAt(slots[$0]); return Cup(color: cs[$0], x: s.x, y: s.y) }
            piles = (0..<5).map { make([$0], slot: slots[$0]) }
        }
        for p in piles {
            let b = base(p), k = min(1, dt * (p.drag == nil ? 11 : 30))
            var up = 0.0
            for (r, c) in p.cups.enumerated() {
                var ty = b.y, tf = 0.0
                if p.tower { ty = b.y - up; up += h(c); tf = 1 }
                else { ty = b.y - h(p.cups[0]) - 0.07 * hk * Double(r) + h(c); tf = p.hoverTop ? 1 : 0 }
                cups[c].x += (b.x - cups[c].x) * k; cups[c].y += (ty - cups[c].y) * k
                cups[c].f += (tf - cups[c].f) * min(1, dt * 12); cups[c].spin *= max(0, 1 - dt * 7); cups[c].hop += dt
            }
        }
        if doneT >= 0 {
            doneT += dt
            if doneT > 2.5, let i = piles.firstIndex(where: { $0.cups.count == 5 }) {
                doneT = -1; holds = [:]
                let cs = paints.shuffled(); for j in 0..<5 { cups[j].color = cs[j] }
                S.boing(PENTA[3], 0.5); scatter(i)
            }
        }
    }

    private func cup(_ ctx: GraphicsContext, _ i: Int) {
        let c = cups[i], ww = w(i), hh = h(i)
        let hop = c.hop < 0.3 ? sin(c.hop / 0.3 * .pi) * hh * 0.25 : 0
        var g = ctx
        g.translateBy(x: c.x, y: c.y - hh / 2 - hop); g.rotate(by: .radians(c.spin))
        var s = g
        s.scaleBy(x: 1, y: cos(c.f * .pi))
        var body = Path()
        body.move(to: CGPoint(x: -ww / 2, y: -hh / 2)); body.addLine(to: CGPoint(x: ww / 2, y: -hh / 2))
        body.addLine(to: CGPoint(x: ww * 0.36, y: hh / 2)); body.addLine(to: CGPoint(x: -ww * 0.36, y: hh / 2)); body.closeSubpath()
        s.volume(CGRect(x: -ww / 2, y: -hh / 2, width: ww, height: hh)) { l in
            l.fill(body, with: .color(c.color)); l.stroke(body, with: .color(c.color), style: StrokeStyle(lineWidth: hh * 0.1, lineJoin: .round))
            l.fill(Path(roundedRect: CGRect(x: -ww / 2 - hh * 0.07, y: -hh / 2 - hh * 0.05, width: ww + hh * 0.14, height: hh * 0.2), cornerRadius: hh * 0.08), with: .color(c.color))
            l.fill(Path(roundedRect: CGRect(x: -ww / 2 - hh * 0.07, y: -hh / 2 - hh * 0.05, width: ww + hh * 0.14, height: hh * 0.2), cornerRadius: hh * 0.08), with: .color(.white.opacity(0.3)))
        }
        if abs(cos(c.f * .pi)) > 0.6 {
            let d = Pen(g: g, k: hh)
            d.eyes(0, 0.02, 0.2, 0.065); d.smile(0, 0.18, 0.1); d.blush(0, 0.16, 0.3)
        }
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        Backdrops.room(ctx, W, H, wall: 0xf6ead8, floor: 0xcfe3d2, floorY: wide ? 0.6 : 0.4)
        let order = piles.sorted { a, b in
            if (a.drag != nil) != (b.drag != nil) { return b.drag != nil }
            return base(a).y < base(b).y
        }
        for p in order {
            let b = base(p)
            if p.drag == nil { Backdrops.shadow(ctx, b.x, b.y + 3, w(p.cups[0]) * 0.5) }
            let bob = p.drag == nil && doneT < 0 ? sin(clock.T * 1.7 + Double(p.id)) * 1.5 : 0
            var g = ctx
            g.translateBy(x: 0, y: bob)
            if p.tower && doneT < 0 {                                    // 탑은 살짝 건들거린다
                g.translateBy(x: b.x, y: b.y); g.rotate(by: .radians(sin(clock.T * 2.2 + Double(p.id)) * 0.012 * Double(p.cups.count))); g.translateBy(x: -b.x, y: -b.y)
            }
            for c in p.tower ? p.cups : p.cups.reversed() { cup(g, c) }
        }
        sparks.draw(ctx)
    }

    private func pileAt(_ p: CGPoint, except: Int? = nil, pad: Double = 12, above: Double = 12) -> Int? {
        var best: Int?, bd = Double.infinity
        for (i, q) in piles.enumerated() where q.id != except && q.drag == nil {
            let b = base(q), dx = abs(p.x - b.x)
            if dx < w(q.cups[0]) / 2 + pad, p.y > b.y - height(q) - above, p.y < b.y + 18, dx < bd { bd = dx; best = i }
        }
        return best
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        switch phase {
        case .began:
            guard let i = pileAt(p) else {
                S.tick(Int.random(in: 0...4)); sparks.add(0, p.x, p.y, vy: -140, life: 0.6, c: paints.randomElement()!); return
            }
            if piles[i].tower {                                          // 탑은 누르면 무너진다
                let b = base(piles[i])
                doneT = -1; S.knock(.wood, 0.9); Haptic.buzz(10); sparks.burst(b.x, b.y - height(piles[i]) / 2, n: 8, speed: 180)
                scatter(i)
            } else {
                holds[id] = piles[i].id; piles[i].drag = p; piles[i].start = p; piles[i].moved = false
                for c in piles[i].cups { cups[c].hop = 0 }
                S.wood(PENTA[piles[i].cups[0] + 2], 0.5); Haptic.buzz(5)
            }
        case .moved:
            guard let pid = holds[id], let i = piles.firstIndex(where: { $0.id == pid }) else { return }
            if hypot(p.x - piles[i].start.x, p.y - piles[i].start.y) > 14 { piles[i].moved = true }
            let hh = height(piles[i])
            piles[i].drag = CGPoint(x: clamp(p.x, 20, W - 20), y: clamp(p.y, H * 0.09 + hh + 12, H))
            let foot = CGPoint(x: p.x, y: p.y - 12)
            if let t = pileAt(foot, except: pid, pad: w(piles[i].cups[0]) * 0.4, above: hh * 1.3) {
                let b = base(piles[t]), top = b.y - height(piles[t])
                piles[i].hover = piles[t].id
                piles[i].hoverTop = piles[t].tower || (piles[i].cups.count == 1 && piles[t].cups.count == 1 && foot.y < top + height(piles[t]) * 0.4)
            } else { piles[i].hover = nil; piles[i].hoverTop = false }
        case .ended:
            guard let pid = holds.removeValue(forKey: id), let i = piles.firstIndex(where: { $0.id == pid }) else { return }
            let a = piles[i]
            piles[i].drag = nil; piles[i].hover = nil; piles[i].hoverTop = false
            if !a.moved {
                if a.cups.count > 1 { doneT = -1; S.pop(); Haptic.buzz(7); scatter(i) }          // 포갠 컵을 누르면 튀어나온다
                return
            }
            guard doneT < 0, let hv = a.hover, let t = piles.firstIndex(where: { $0.id == hv }) else { S.wood(PENTA[a.cups[0] + 1], 0.3); return }
            piles[t].cups = (piles[t].cups + a.cups).sorted()
            piles[t].tower = piles[t].tower || a.hoverTop
            let n = piles[t].cups.count, b = base(piles[t]), isTower = piles[t].tower
            piles.remove(at: i)
            if isTower { S.wood(PENTA[n + 2], 0.7); S.pop() } else { S.thock(); S.wood(PENTA[n], 0.5) }
            Haptic.buzz(7); World.shared.add(1.5)
            sparks.burst(b.x, b.y - hk * 0.8, n: 6, speed: 140)
            if n == 5 { doneT = 0; Cheer.win(&sparks, b.x, b.y - hk * (isTower ? 2 : 1)) }
        }
    }
}

extension Play {
    static let nest = Play(id: "nest", name: "포개는 컵", hint: "컵을 포개거나 높이 쌓아요.", make: { NestPlay() }) { g, t in
        let d = g.pen(34, 86, k: 20)
        d.p([(-1.0, -1.6), (1.0, -1.6), (0.72, 0), (-0.72, 0)], .sky); d.r(-1.08, -1.7, 2.16, 0.34, 0.12, Color(hex: 0x8cc4ea))
        let e = g.pen(74, 86, k: 20)
        e.p([(-0.62, 0), (0.62, 0), (0.45, -1.0), (-0.45, -1.0)], .coral)
        let up = abs(sin(t * 1.6)) * 0.35
        e.p([(-0.45, -1.0 - up), (0.45, -1.0 - up), (0.32, -1.75 - up), (-0.32, -1.75 - up)], .mustard)
    }
}
