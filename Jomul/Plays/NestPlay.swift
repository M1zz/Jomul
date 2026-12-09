import SwiftUI

/// 포개는 컵 — 크기가 다른 컵 다섯. 컵을 다른 컵 속으로 끌어다 놓으면 "톡" 하고 포개지고,
/// 컵 위쪽으로 가져가면 뒤집혀서 탑으로 쌓인다. 탑을 누르면 와르르 무너지고, 포갠 컵을 누르면 다시 튀어나온다.
/// 다섯을 하나로 포개거나 다섯 층 탑을 쌓으면 환호.
final class NestPlay: ToyModel {
    private struct Cup { var paint: QaPaint; var x = 0.0, y = 0.0, f = 0.0, spin = 0.0, hop = 9.0 }   // y는 컵 바닥, f는 뒤집힌 정도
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
    private var gaze: CGPoint?, gazeT = 9.0
    private let paints: [QaPaint] = QaPaint.five
    private var rolls = Rolls()   // 화면이 돌면 컵 더미마다 굴러서 제자리를 찾는다(끌고 있는 더미는 손가락 아래)

    private var wide: Bool { W > H * 1.15 }
    private var pad: Bool { Qa.pad(W, H) }
    private var floorY: Double { H * (pad ? (W > H ? 0.56 : 0.62) : wide ? 0.58 : 0.5) }
    private var cw: Double { pad ? 150 : wide ? min(W * 0.165, H * 0.32) : min(W * 0.285, H * 0.2) }
    private var hk: Double { pad ? 132 : min(cw * 0.9, (H * (wide ? 0.88 : 0.645) - H * 0.1) / 4.05) }
    private func w(_ i: Int) -> Double { cw * (1 - 0.1 * Double(i)) }
    private func h(_ i: Int) -> Double { hk * (1 - 0.1 * Double(i)) }
    private func slotAt(_ i: Int) -> CGPoint {
        if pad { return CGPoint(x: W / 2 + (Double(i) - 2) * 186, y: H * (W > H ? 0.72 : 0.76) + (i % 2 == 0 ? 0.0 : 50)) }
        if wide { return CGPoint(x: W * (0.12 + 0.19 * Double(i)), y: H * (i % 2 == 0 ? 0.86 : 0.92)) }
        return i < 3 ? CGPoint(x: W * (0.19 + 0.31 * Double(i)), y: H * 0.645) : CGPoint(x: W * (0.33 + 0.34 * Double(i - 3)), y: H * 0.9)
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
        let fresh = W == 0, flip = !fresh && (W > H) != (size.width > size.height)
        W = size.width; H = size.height
        let dt = clock.step(date); sparks.tick(dt)
        if fresh {
            let cs = paints.shuffled(), slots = [0, 1, 2, 3, 4].shuffled()
            cups = (0..<5).map { let s = slotAt(slots[$0]); return Cup(paint: cs[$0], x: s.x, y: s.y) }
            piles = (0..<5).map { make([$0], slot: slots[$0]) }
            if Qa.demo > 0 {                                             // (확인용) 1 포갠 셋과 쌓은 둘, 2 다섯 층 탑, 3 다섯을 하나로
                piles = Qa.demo == 1 ? [make([0, 1, 2], slot: 0), make([3, 4], slot: 2)] : [make([0, 1, 2, 3, 4], slot: pad ? 2 : 1)]
                if Qa.demo == 1 { piles[1].tower = true } else { piles[0].tower = Qa.demo == 2 }
                for p in piles { for c in p.cups { cups[c].x = slotAt(p.slot).x; cups[c].f = p.tower ? 1 : 0 } }
                if Qa.demo > 1 { doneT = 0; let b = slotAt(piles[0].slot); Cheer.win(&sparks, b.x, b.y - hk * 2) }
            }
        }
        gazeT += dt
        for p in piles {
            let b = base(p), k = flip ? 1 : min(1, dt * (p.drag == nil ? 11 : 30))      // 화면이 돈 순간엔 새 자리로 바로 옮기고 구르기만 보인다
            var up = 0.0
            for (r, c) in p.cups.enumerated() {
                var ty = b.y, tf = 0.0
                if p.tower { ty = b.y - up; up += h(c); tf = 1 }
                else { ty = b.y - h(p.cups[0]) - 0.07 * hk * Double(r) + h(c); tf = p.hoverTop ? 1 : 0 }
                cups[c].x += (b.x - cups[c].x) * k; cups[c].y += (ty - cups[c].y) * k
                cups[c].f += (tf - cups[c].f) * min(1, dt * 12); cups[c].spin *= max(0, 1 - dt * 7); cups[c].hop += dt
            }
        }
        let spots = piles.map { p in CGPoint(x: cups[p.cups[0]].x, y: cups[p.cups[0]].y - hk / 2) }
        rolls.track(size, dt, spots, r: cw / 2)
        if doneT >= 0 {
            doneT += dt
            if doneT > 2.5, Qa.demo < 2, let i = piles.firstIndex(where: { $0.cups.count == 5 }) {
                doneT = -1; holds = [:]
                let cs = paints.shuffled(); for j in 0..<5 { cups[j].paint = cs[j] }
                S.boing(PENTA[3], 0.5); scatter(i)
            }
        }
    }

    /// 칠한 나무 컵: 넓은 입에 도톰한 테, 크림색 띠, 얼굴. f가 1이면 엎어 놓은 모습(탑).
    private func cup(_ ctx: GraphicsContext, _ i: Int, mood: Int = 0) {
        let c = cups[i], ww = w(i), hh = h(i)
        let hop = c.hop < 0.3 ? sin(c.hop / 0.3 * .pi) * hh * 0.22 : 0, j = Qa.jelly(c.hop - 0.3, 0.4, 22) * 0.1
        var g = ctx
        g.translateBy(x: c.x, y: c.y - hop); g.scaleBy(x: 1 + j, y: 1 - j); g.translateBy(x: 0, y: -hh / 2); g.rotate(by: .radians(c.spin))
        let turn = cos(c.f * .pi), up = turn < 0                          // up: 엎어진 컵
        var s = g
        s.scaleBy(x: 1, y: max(0.08, abs(turn)))
        let wide = ww / 2, narrow = ww * 0.36, yr = up ? hh / 2 : -hh / 2, yb = -yr       // yr 입 쪽, yb 바닥 쪽
        let body = Qa.poly([(-wide, yr), (wide, yr), (narrow, yb), (-narrow, yb)])
        Qa.round(s, body, Qa.shade(c.paint, -hh / 2, hh / 2), hh * 0.1)
        let by = yr + (yb - yr) * 0.36, bh = hh * 0.1, bx = wide + (narrow - wide) * 0.36 + hh * 0.05      // 크림색 띠
        s.fill(Qa.poly([(-bx, by - bh / 2), (bx, by - bh / 2), (bx - (up ? -1 : 1) * hh * 0.012, by + bh / 2), (-bx + (up ? -1 : 1) * hh * 0.012, by + bh / 2)]), with: .color(Color.cream.opacity(0.9)))
        let rim = Qa.rr(-wide - hh * 0.09, yr - hh * 0.11, ww + hh * 0.18, hh * 0.22, hh * 0.11)
        s.fill(rim.offsetBy(dx: 0, dy: hh * 0.035), with: .color(c.paint.lo))
        s.fill(rim, with: .color(c.paint.hi))
        s.fill(Qa.rr(-wide * 0.8, yr - hh * 0.07, ww * 0.8, hh * 0.05, hh * 0.025), with: .color(.white.opacity(0.4)))
        if abs(turn) > 0.6 {
            Qa.face(g, 0, hh * (up ? -0.02 : 0.2), k: hh * 0.3, t: clock.T, seed: Double(i) * 1.9, look: gazeT < 2.5 ? Qa.look(c.x, c.y - hh / 2, gaze) : .zero, mood: mood)
        }
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        let T = clock.T
        Backdrops.plain(ctx, W, H, 0xf8e6d0, floor: 0xdfc08f, floorY: floorY / H)
        let order = piles.sorted { a, b in
            if (a.drag != nil) != (b.drag != nil) { return b.drag != nil }
            return base(a).y < base(b).y
        }
        let hovered = Set(piles.compactMap { $0.hover })
        for p in order {
            let ctx = p.drag == nil ? rolls.on(ctx, piles.firstIndex { $0.id == p.id } ?? 0) : ctx
            let b = base(p), big = w(p.cups[0])
            if hovered.contains(p.id) { Qa.glow(ctx, b.x, b.y - height(p) * 0.6, big * 1.25, T, Color(hex: 0xfff2b0), 0.9) }       // 여기에 놓으면 포개진다
            if p.drag == nil { Qa.contact(ctx, b.x, b.y + 2, big * 0.5, 0.24, flat: 0.16) } else { Qa.contact(ctx, b.x, b.y + hk * 0.5, big * 0.42, 0.12, flat: 0.2) }
            let bob = p.drag == nil && doneT < 0 ? sin(T * 1.7 + Double(p.id)) * 1.5 : 0
            var g = ctx
            g.translateBy(x: 0, y: bob)
            if p.tower && doneT < 0 {                                    // 탑은 살짝 건들거린다
                g.translateBy(x: b.x, y: b.y); g.rotate(by: .radians(sin(T * 2.2 + Double(p.id)) * 0.012 * Double(p.cups.count))); g.translateBy(x: -b.x, y: -b.y)
            }
            let mood = doneT >= 0 && p.cups.count == 5 ? 3 : p.drag != nil ? 2 : hovered.contains(p.id) ? 1 : 0
            if p.drag != nil { Qa.lifted(g, 1) { l in for c in p.tower ? p.cups : p.cups.reversed() { self.cup(l, c, mood: mood) } } }
            else { for c in p.tower ? p.cups : p.cups.reversed() { cup(g, c, mood: mood) } }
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
        if phase != .ended { gaze = p; gazeT = 0 }
        switch phase {
        case .began:
            guard let i = pileAt(p) else {
                S.tick(Int.random(in: 0...4)); Haptic.buzz(3); sparks.add(0, p.x, p.y, vy: -140, life: 0.6, c: paints.randomElement()!.c); return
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
            for c in piles.first(where: { $0.id == hv })?.cups ?? [] { cups[c].hop = 0.3 }       // 톡: 받은 더미가 출렁
            if isTower { S.wood(PENTA[n + 2], 0.7); S.pop() } else { S.thock(); S.wood(PENTA[n], 0.5) }
            Haptic.buzz(7); World.shared.add(1.5)
            sparks.burst(b.x, b.y - hk * 0.8, n: 6, speed: 140)
            if n == 5 { doneT = 0; Cheer.win(&sparks, b.x, b.y - hk * (isTower ? 2 : 1)) }
        }
    }
}

extension Play {
    static let nest = Play(id: "nest", name: "포개는 컵", hint: "컵을 포개거나 높이 쌓아요.", make: { Qa.toy(NestPlay()) }) { g, t in
        // 웃는 큰 컵 하나, 옆에는 엎어 쌓은 컵 둘(위 컵이 통통 뛴다)
        func cup(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ p: QaPaint, up: Bool) {
            let a = up ? w * 0.36 : w / 2, b = up ? w / 2 : w * 0.36
            Qa.round(g, Qa.poly([(x - a, y - h), (x + a, y - h), (x + b, y), (x - b, y)]), Qa.shade(p, y - h, y), 3)
            g.fill(Qa.rr(x - w / 2 - 2, up ? y - 4 : y - h - 2, w + 4, 6, 3), with: .color(p.hi))
        }
        cup(32, 86, 40, 34, .sky, up: false)
        Qa.face(g, 32, 72, k: 10, t: t, blush: true)
        cup(73, 86, 30, 22, .coral, up: true)
        let hop = abs(sin(t * 1.8)) * 9
        cup(73, 64 - hop, 23, 18, .mustard, up: true)
    }
}
