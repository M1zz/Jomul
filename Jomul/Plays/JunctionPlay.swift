import SwiftUI

/// 갈림길 기차 — 풀밭 깔개 위 나무 기찻길을 장난감 기차가 혼자 돈다. 갈림길마다 큼직한 손잡이가 있어, 톡 치면 선로가 딸깍 넘어가고
/// 기차는 그 길로 간다: 강 위 다리(물고기가 뛴다), 언덕 굴(쏙 들어갔다 까꿍), 역(손님이 폴짝 타고 내린다), 목장(양들이 반긴다).
/// 어느 길이든 큰 고리로 다시 돌아오니 막다른 길도 틀린 길도 없다. 네 곳을 다 들르면 잔치가 열리고 칸이 하나 는다.
final class JunctionPlay: ToyModel {
    private struct Hop { var kind: K; var w: Int, j: Int; var board: Bool; var t: Double }   // 승강장 j ↔ w째 칸
    private static let paints: [[UInt32]] = [[0xe8604a, 0xf5c93a, 0x4fb8a0, 0x9a7fd0], [0x4fa3dc, 0xef9fb8, 0xf5c93a, 0x4fb8a0], [0x4fb8a0, 0xf28a3a, 0x4fa3dc, 0xe8604a]]
    private var clock = Clock(), sparks = Sparks(), pal = QeFriend(.bear, hat: 4, tint: .sky)
    private var W = 0.0, H = 0.0, laid = CGSize.zero
    private var routes: [[CGPoint]] = [], lens: [Double] = []      // 0 위·오른쪽 바깥(다리), 1 안(굴), 2 아래·왼쪽 바깥(역), 3 안(목장)
    private var marks = [0.0, 0.0, 0.0, 0.0, 0.0]                  // 다리, 굴 들머리, 굴 날머리, 역, 목장
    private var sw = [false, false], lever = [QbSpring(-1), QbSpring(-1)], leverAge = [9.0, 9.0]
    private var hist = [0, 2, 0], dist = 0.0, speed = 0.0, halt = 0.0, boost = 0.0, chug = 0.0, puff = 0.0, toot = 9.0
    private var riders: [K?] = [.chick, nil], slots: [K?] = [.frog, .bear, .penguin], hops: [Hop] = [], stops = 0
    private var seen = Set<Int>(), winT = -1.0, round = 0, idle = 0.0
    private var farmT = 9.0, fishT = 9.0, clatter = 9.0, hillT = 9.0, pondT = 9.0, hid = false, started = false

    private var wide: Bool { W > H }
    private var pad: Bool { Qe.pad(W, H) }
    private var hl: Double { min((wide ? W * 0.42 : H * 0.435), 440) }
    private var hw: Double { min((wide ? H * 0.385 : W * 0.4), 280) }
    private var cx: Double { W / 2 }
    private var cy: Double { H * (pad ? 0.5 : wide ? 0.535 : 0.53) }
    private var tw: Double { clamp(hw * 0.2, 30, 44) }
    /// 깔개 위 자리: l은 긴 쪽(-1…1), s는 짧은 쪽
    private func P(_ l: Double, _ s: Double) -> CGPoint { wide ? CGPoint(x: cx + l * hl, y: cy - s * hw) : CGPoint(x: cx + s * hw, y: cy - l * hl) }
    private func leverAt(_ i: Int) -> CGPoint { P((i == 0 ? -1 : 1) * (1 - hw * 0.38 / hl), 0) }
    private func slotAt(_ j: Int) -> CGPoint { let p = P((Double(j) - 1) * (wide ? 0.17 : 0.16), -0.69); return CGPoint(x: p.x, y: p.y + tw * (wide ? 0.2 : 0.45)) }
    private var mat: CGRect { let m = pad ? tw * 0.5 + 64 : 400.0, a = wide ? hl : hw, b = wide ? hw : hl; return CGRect(x: cx - a - m, y: cy - b - m, width: (a + m) * 2, height: (b + m) * 2) }
    private var mound: (x: Double, top: Double, base: Double, rx: Double) {
        let a = P(0.06, 0.38), b = P(0.44, 0.38)
        let x0 = Double(min(a.x, b.x)), x1 = Double(max(a.x, b.x)), y0 = Double(min(a.y, b.y)), y1 = Double(max(a.y, b.y))
        return ((x0 + x1) / 2, y0 - tw * (wide ? 1.7 : 0.25), y1 + tw * (wide ? 0.95 : 0.7), (x1 - x0) / 2 + tw * (wide ? 0.45 : 1.5))
    }

    // MARK: 선로

    /// 점들을 같은 간격으로 다시 놓는다(길이도 돌려준다)
    private func even(_ pts: [CGPoint], _ step: Double) -> ([CGPoint], Double) {
        var cum = [0.0]
        for i in 1..<pts.count { cum.append(cum[i - 1] + hypot(Double(pts[i].x - pts[i - 1].x), Double(pts[i].y - pts[i - 1].y))) }
        let L = cum[cum.count - 1], n = max(2, Int(L / step))
        var out: [CGPoint] = [], j = 1
        for k in 0...n {
            let d = L * Double(k) / Double(n)
            while j < pts.count - 1, cum[j] < d { j += 1 }
            let f = (d - cum[j - 1]) / max(0.001, cum[j] - cum[j - 1]), a = pts[j - 1], b = pts[j]
            out.append(CGPoint(x: Double(a.x) + Double(b.x - a.x) * f, y: Double(a.y) + Double(b.y - a.y) * f))
        }
        return (out, L)
    }
    private func layout() {
        let hl = self.hl, hw = self.hw, ri = hw * 0.38, ro = hw * 0.46
        func arc(_ cl: Double, _ cs: Double, _ r: Double, _ a0: Double) -> [(Double, Double)] {
            (0...10).map { let a = a0 - Double.pi / 2 * Double($0) / 10; return (cl + cos(a) * r / hl, cs + sin(a) * r / hw) }
        }
        let inner = arc(-1 + ri / hl, 0, ri, .pi) + arc(1 - ri / hl, 0, ri, .pi / 2)
        let outer = [(-1.0, 0.0)] + arc(-1 + ro / hl, 1 - ro / hw, ro, .pi) + arc(1 - ro / hl, 1 - ro / hw, ro, .pi / 2) + [(1.0, 0.0)]
        let raw = [outer, inner, outer.map { (-$0.0, -$0.1) }, inner.map { (-$0.0, -$0.1) }]
        routes = []; lens = []
        for r in raw { let e = even(r.map { P($0.0, $0.1) }, 6); routes.append(e.0); lens.append(e.1) }
        func mark(_ r: Int, _ p: CGPoint) -> Double {
            var best = 0, bd = 1e9
            for (i, q) in routes[r].enumerated() { let d = hypot(Double(q.x - p.x), Double(q.y - p.y)); if d < bd { bd = d; best = i } }
            return lens[r] * Double(best) / Double(routes[r].count - 1)
        }
        marks = [mark(0, P(-0.25, 1)), mark(1, P(0.03, 0.38)), mark(1, P(0.47, 0.38)), mark(2, P(-0.2, -1)), mark(3, P(-0.12, -0.38))]
        dist = min(dist, lens[hist[0]] - 1)
    }
    /// 길 r 위, 들머리에서 d만큼 간 자리와 가는 쪽
    private func at(_ r: Int, _ d: Double) -> (p: CGPoint, a: Double) {
        let pts = routes[r], f = clamp(d / lens[r] * Double(pts.count - 1), 0, Double(pts.count - 1) - 0.001), i = Int(f), q = f - Double(i)
        let a = pts[i], b = pts[i + 1]
        return (CGPoint(x: Double(a.x) + Double(b.x - a.x) * q, y: Double(a.y) + Double(b.y - a.y) * q), atan2(Double(b.y - a.y), Double(b.x - a.x)))
    }
    /// 기관차 뒤로 g만큼 떨어진 칸의 자리(지나온 길을 거슬러 간다)
    private func car(_ g: Double) -> (p: CGPoint, a: Double, r: Int, d: Double) {
        var d = dist - g, h = 0
        while d < 0, h < hist.count - 1 { h += 1; d += lens[hist[h]] }
        let q = at(hist[h], max(0, d))
        return (q.p, q.a, hist[h], d)
    }
    private func wagon(_ w: Int) -> CGPoint { car(tw * 1.72 * Double(w + 1)).p }
    private func inHill(_ r: Int, _ d: Double) -> Bool { r == 1 && d > marks[1] + tw * 0.2 && d < marks[2] - tw * 0.2 }

    private func flip(_ i: Int) {
        sw[i].toggle(); leverAge[i] = 0; idle = 0
        S.click(sw[i]); S.wood(PENTA[sw[i] ? 6 : 3], 0.5); Haptic.buzz(9)
        let p = leverAt(i); sparks.burst(Double(p.x), Double(p.y) - tw * 0.8, n: 6, kind: 0, speed: 120, colors: [.mustard, .white])
    }
    private func whistle() {
        toot = 0; boost = 1.4; S.glass(PENTA[5], 0.7); Haptic.buzz(6)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.16) { S.glass(PENTA[7], 0.7) }
        let e = car(0); for j in 0..<4 { sparks.add(6, Double(e.p.x) + Double(j) * 4 - 6, Double(e.p.y) - tw * 0.6, vx: Double(j) * 16 - 24, vy: -80, life: 1.0, size: 1.2) }
    }
    /// 역에 섰다: 기다리던 손님이 타고, 타고 있던 손님이 내린다
    private func board() {
        let w = stops % riders.count, j = stops % slots.count
        stops += 1; halt = 2.0; seen.insert(2); S.bell(PENTA[7], 0.4)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { S.bell(PENTA[5], 0.35) }
        guard let k = slots[j] else { return }
        if let out = riders[w] { hops.append(Hop(kind: out, w: w, j: j, board: false, t: -0.55)) }
        slots[j] = nil; riders[w] = nil; hops.append(Hop(kind: k, w: w, j: j, board: true, t: -0.35))
    }

    func tick(_ date: Date, _ size: CGSize) {
        W = Double(size.width); H = Double(size.height)
        if size != laid { laid = size; layout() }
        if !started {
            started = true; dist = lens[0] * 0.08
            if Qe.demo == 1 { hist = [2, 0, 3]; dist = marks[3] - 1; speed = 60 }                                   // (확인용) 역에서 타고 내리는 중
            if Qe.demo >= 2 { sw = [true, true]; lever = [QbSpring(1), QbSpring(1)]; riders = [.chick, .frog, .owl] }
            if Qe.demo == 2 { hist = [3, 1, 2]; dist = marks[4] - 1; speed = 60 }                                   // (확인용) 목장을 지나는 중
            if Qe.demo == 3 { hist = [1, 2, 0]; dist = marks[2] - 2; speed = 60; seen = [0, 2, 3] }                      // (확인용) 굴에서 나와 잔치
        }
        let dt = clock.step(date); sparks.tick(dt); pal.tick(dt)
        for i in 0..<2 { lever[i].step(sw[i] ? 1 : -1, dt, k: 260, c: 14); leverAge[i] += dt }
        farmT += dt; fishT += dt; clatter += dt; hillT += dt; pondT += dt; toot += dt; idle += dt; boost = max(0, boost - dt); halt = max(0, halt - dt)
        if Qe.demo == 1, stops > 0 { halt = 1; for i in hops.indices { hops[i].t = min(hops[i].t, 0.3) } }
        if Qe.demo == 2, farmT < 9 { halt = 1; farmT = min(farmT, 0.25) }
        if Qe.demo == 3, winT > 0.5 { halt = 1; winT = 0.5; if sparks.bits.count < 12 { let e = car(0); sparks.burst(Double(e.p.x), Double(e.p.y), n: 14, kind: 4, speed: 300) } }
        // 달리기
        let cruise = clamp(hw * 0.78, 110, 190) * (boost > 0 ? 1.7 : 1)
        speed += ((halt > 0 ? 0 : cruise) - speed) * min(1, dt * (halt > 0 ? 6 : 2.5))
        let d0 = dist, r = hist[0]
        dist += speed * dt
        func crossed(_ m: Double) -> Bool { d0 < m && dist >= m }
        switch r {
        case 0: if crossed(marks[0]) { seen.insert(0); clatter = 0; fishT = 0; DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { S.splash(0.35) } }
        case 1:
            if crossed(marks[1]) { hid = true; S.glass(PENTA[2] * 0.5, 0.6); S.glass(PENTA[4] * 0.5, 0.4) }
            if crossed(marks[2]) { hid = false; seen.insert(1); S.pop(); S.glass(PENTA[8], 0.5); Haptic.buzz(6); let p = at(1, marks[2]).p; sparks.burst(Double(p.x), Double(p.y), n: 9, kind: 0, speed: 170) }
        case 2: if crossed(marks[3]) { board() }
        default:
            if crossed(marks[4]) { seen.insert(3); farmT = 0; S.animal(1); let p = P(-0.2, -0.02); sparks.hearts(Double(p.x), Double(p.y) - tw * 1.2, n: 3) }
        }
        if clatter < 0.75, Int(clatter / 0.15) != Int((clatter - dt) / 0.15) { S.wood(PENTA[5 - Int(clatter / 0.15) % 3] * 2, 0.3) }      // 다리 널빤지가 달그락
        if dist >= lens[r] {
            dist -= lens[r]
            let side = r < 2 ? 1 : 0
            hist.insert(side * 2 + (sw[side] ? 1 : 0), at: 0); hist.removeLast()
            S.tick(side * 3); Haptic.buzz(3)
        }
        // 칙칙폭폭: 굴 속에서는 조용하다
        chug += speed * dt; puff += speed * dt
        if chug > tw * 1.5 { chug = 0; if !hid { S.knock(.cork, 0.22 + Double.random(in: 0...0.08)) } }
        if puff > tw * 0.9, !hid { puff = 0; let e = car(-tw * 0.3); sparks.add(6, Double(e.p.x), Double(e.p.y) - tw * 0.5, vx: Double.random(in: -10...10), vy: -46, life: 0.9, size: 0.75) }
        // 타고 내리기
        for i in hops.indices { hops[i].t += dt }
        for h in hops where h.t >= 0.55 {
            if h.board { riders[h.w] = h.kind; Cheer.good(h.w) } else { slots[h.j] = h.kind; S.pop() }
        }
        hops.removeAll { $0.t >= 0.55 }
        // 네 곳을 다 들렀다
        if seen.count == 4, winT < 0, halt == 0 { winT = 0; seen.removeAll(); pal.cheer(); let e = car(0); Cheer.win(&sparks, Double(e.p.x), Double(e.p.y) - tw); farmT = 0; fishT = 0; hillT = 0 }
        if winT >= 0 {
            winT += dt
            if winT > 2.6 { winT = -1; round += 1; if riders.count < 3 { riders.append(nil) } }
        }
        let e = car(0); pal.watch(Double(e.p.x), Double(e.p.y), from: palAt.x, palAt.y, k: palK)
    }

    // MARK: 그리기

    private var palK: Double { 40 }
    private var palAt: (x: Double, y: Double) { (Double(mat.minX) + 80, Double(mat.maxY) + (H - Double(mat.maxY)) * 0.5 + palK * 1.3) }

    private func drawGround(_ ctx: GraphicsContext) {
        let T = clock.T, m = mat
        Qe.room(ctx, W, H, floorY: -BLEED - 40, wall: 0xe6cfa6, floor: 0xe9d6b2, plank: 86)
        if pad {                                                        // 놀이방 마루에 흩어진 장난감들
            Qb.rug(ctx, Double(m.maxX) - 60, Double(m.maxY) + 62, 150, 54, 0xf6c7b0)
            Qb.knick(ctx, 2, Double(m.maxX) - 130, Double(m.maxY) + 84, k: 62); Qb.knick(ctx, 3, Double(m.maxX) - 10, Double(m.maxY) + 96, k: 54)
            Qb.knick(ctx, 0, Double(m.minX) + 40, max(96, Double(m.minY) - 22), k: 78); Qb.knick(ctx, 1, Double(m.maxX) - 70, max(96, Double(m.minY) - 22), k: 60)
            Qe.plant(ctx, Double(m.minX) - 70, Double(m.midY) - 120, 34, t: T, pot: .sky)
            Qb.knick(ctx, 4, Double(m.maxX) + 74, Double(m.midY) + 150, k: 60, T: T)
            ctx.fill(Path(roundedRect: m.offsetBy(dx: 0, dy: 7), cornerRadius: 46), with: .color(.black.opacity(0.12)))
        }
        var g = ctx
        g.clip(to: Path(roundedRect: m, cornerRadius: 46))
        Qg.meadow(g, W, H, top: -BLEED, t: T, c0: 0xbfe8b8, c1: 0x9bd9a4, tufts: pad ? 26 : 16)
        if pad { Qg.beads(ctx, [CGPoint(x: m.minX + 30, y: m.minY + 18), CGPoint(x: m.maxX - 30, y: m.minY + 18)], gap: 22, r: 3.5, .white.opacity(0.7)); Qg.beads(ctx, [CGPoint(x: m.minX + 30, y: m.maxY - 18), CGPoint(x: m.maxX - 30, y: m.maxY - 18)], gap: 22, r: 3.5, .white.opacity(0.7)) }
        // 강과 연못
        let pond = P(-0.25, 0.69), out = P(-0.25, 1.9), blue = Color(hex: 0x8ecbe8)
        var river = Path(); river.move(to: pond); river.addLine(to: out)
        g.stroke(river, with: .color(Color(hex: 0x6fb8dc)), style: StrokeStyle(lineWidth: tw * 1.25 + 6, lineCap: .round))
        g.stroke(river, with: .color(blue), style: StrokeStyle(lineWidth: tw * 1.25, lineCap: .round))
        let pr = tw * 1.25 + Qg.wob(pondT, 3)
        g.fill(ellipsePath(Double(pond.x), Double(pond.y) + 3, pr + 3, pr * 0.78 + 3), with: .color(Color(hex: 0x6fb8dc)))
        g.fill(ellipsePath(Double(pond.x), Double(pond.y), pr, pr * 0.78), with: .color(blue))
        Qg.beads(g, [pond, out], gap: 30, r: 3, .white.opacity(0.6), phase: (T * 22).truncatingRemainder(dividingBy: 30))
        for i in 0..<2 { let f = (T * 0.4 + Double(i) * 0.5).truncatingRemainder(dividingBy: 1); g.stroke(ellipsePath(Double(pond.x), Double(pond.y), pr * f, pr * 0.78 * f), with: .color(.white.opacity(0.5 * (1 - f))), lineWidth: 2.5) }
        // 역 승강장
        let a = slotAt(0), b = slotAt(2), pw = tw * 1.7
        let plat = CGRect(x: Double(min(a.x, b.x)) - pw / 2, y: Double(min(a.y, b.y)) - pw * (wide ? 0.5 : 0.42), width: abs(Double(b.x - a.x)) + pw, height: abs(Double(b.y - a.y)) + pw * (wide ? 0.72 : 0.84))
        Qe.wood(ctx, plat, radius: 12, Color(hex: 0xf3dfbd), under: 6)
        ctx.fill(Path(roundedRect: plat.insetBy(dx: 5, dy: 5), cornerRadius: 8), with: .color(.white.opacity(0.25)))
    }

    private func drawTrack(_ ctx: GraphicsContext) {
        let T = clock.T, round = StrokeStyle(lineWidth: tw, lineCap: .round, lineJoin: .round)
        let br = at(0, marks[0]), bp = br.p, bx = cos(br.a), by = sin(br.a)                    // 다리 바닥
        var deck = Path(); deck.move(to: CGPoint(x: Double(bp.x) - bx * tw * 1.5, y: Double(bp.y) - by * tw * 1.5)); deck.addLine(to: CGPoint(x: Double(bp.x) + bx * tw * 1.5, y: Double(bp.y) + by * tw * 1.5))
        ctx.stroke(deck.offsetBy(dx: 0, dy: 6), with: .color(Color(hex: 0x9a4a3a)), style: StrokeStyle(lineWidth: tw * 1.7, lineCap: .round))
        ctx.stroke(deck, with: .color(Color(hex: 0xd9705a)), style: StrokeStyle(lineWidth: tw * 1.7, lineCap: .round))
        var all = Path(); for pts in routes { all.addLines(pts) }
        ctx.stroke(all.offsetBy(dx: 0, dy: 5), with: .color(Color(hex: 0xb58a58)), style: round)
        ctx.stroke(all, with: .color(.maple), style: round)
        ctx.stroke(all.offsetBy(dx: 0, dy: -tw * 0.36), with: .color(.white.opacity(0.18)), style: StrokeStyle(lineWidth: tw * 0.1, lineCap: .round, lineJoin: .round))
        var grooves = Path()                                                                    // 바퀴 홈 두 줄
        for pts in routes { for sg in [-1.0, 1.0] {
            var line: [CGPoint] = []
            for i in pts.indices {
                let p0 = pts[max(0, i - 1)], p1 = pts[min(pts.count - 1, i + 1)], dx = Double(p1.x - p0.x), dy = Double(p1.y - p0.y), n = max(0.001, hypot(dx, dy))
                line.append(CGPoint(x: Double(pts[i].x) - dy / n * tw * 0.26 * sg, y: Double(pts[i].y) + dx / n * tw * 0.26 * sg))
            }
            grooves.addLines(line)
        } }
        ctx.stroke(grooves, with: .color(Color(hex: 0x9a744a, opacity: 0.5)), style: StrokeStyle(lineWidth: max(3, tw * 0.1), lineCap: .round, lineJoin: .round))
        // 갈 길을 알려 주는 흐르는 알과 넘어가는 선로 혀
        for i in 0..<2 {
            let r = i * 2 + (sw[i] ? 1 : 0), n = routes[r].count, head = Array(routes[r][2..<min(n, 2 + Int(tw * 4.6 / 6))])
            Qg.beads(ctx, head, gap: 17, r: max(3, tw * 0.1), .white.opacity(0.85), phase: (T * 34).truncatingRemainder(dividingBy: 17))
            let j = routes[i * 2][0], a0 = at(i * 2, tw * 1.5).p, a1 = at(i * 2 + 1, tw * 1.5).p, f = clamp((lever[i].x + 1) / 2, -0.15, 1.15)
            let tip = CGPoint(x: Double(a0.x) + Double(a1.x - a0.x) * f, y: Double(a0.y) + Double(a1.y - a0.y) * f)
            var tongue = Path(); tongue.move(to: j); tongue.addLine(to: tip)
            ctx.stroke(tongue.offsetBy(dx: 0, dy: 2.5), with: .color(.black.opacity(0.16)), style: StrokeStyle(lineWidth: tw * 0.36, lineCap: .round))
            ctx.stroke(tongue, with: .color(sw[i] ? .sky : .coral), style: StrokeStyle(lineWidth: tw * 0.36, lineCap: .round))
            ctx.fill(ellipsePath(Double(j.x), Double(j.y), tw * 0.24, tw * 0.24), with: .color(Color(hex: 0xfbf6ea)))
        }
        // 다리 난간
        for sg in [-1.0, 1.0] {
            let ox = -by * tw * 0.86 * sg, oy = bx * tw * 0.86 * sg
            var rail = Path(); rail.move(to: CGPoint(x: Double(bp.x) + ox - bx * tw * 1.5, y: Double(bp.y) + oy - by * tw * 1.5)); rail.addLine(to: CGPoint(x: Double(bp.x) + ox + bx * tw * 1.5, y: Double(bp.y) + oy + by * tw * 1.5))
            ctx.stroke(rail.offsetBy(dx: 0, dy: 3), with: .color(Color(hex: 0x9a4a3a)), style: StrokeStyle(lineWidth: 8, lineCap: .round))
            ctx.stroke(rail, with: .color(.coral), style: StrokeStyle(lineWidth: 8, lineCap: .round))
            for e in [-1.5, 0.0, 1.5] { Qb.ball(ctx, Double(bp.x) + ox + bx * tw * e, Double(bp.y) + oy + by * tw * e - 2, 6.5, Qb.mustard, shine: false) }
        }
    }

    private func drawScenery(_ ctx: GraphicsContext) {
        let T = clock.T, k = tw * 0.52
        // 나무들
        for (l, s, pine) in [(0.3, -0.16, false), (0.62, 0.69, true), (0.72, -0.69, false), (-0.72, 0.69, false), (-0.62, -0.69, true), (0.5, -0.1, true)] {
            let p = P(l, s)
            if pine { Qe.pine(ctx, Double(p.x), Double(p.y) + k, k * 1.1, t: T) } else { Qe.tree(ctx, Double(p.x), Double(p.y) + k, k, t: T) }
        }
        // 연못의 오리와 뛰는 물고기
        let pond = P(-0.25, 0.69)
        ctx.thing(.duck, Double(pond.x) - tw * 0.3, Double(pond.y) + tw * 0.3 + sin(T * 2) * 1.5, k: tw * 0.4, t: T, flip: true, shadow: false)
        if fishT < 0.9 {
            let f = fishT / 0.9
            var g = ctx; g.translateBy(x: Double(pond.x) + tw * (0.9 - f * 1.2), y: Double(pond.y) - sin(f * .pi) * tw * 1.5); g.rotate(by: .radians((f - 0.5) * -2.2))
            g.thing(.fish, 0, tw * 0.25, k: tw * 0.5, t: T, shadow: false)
        }
        // 목장: 헛간, 울타리, 양 두 마리와 병아리
        let barn = P(-0.3, 0.1), hop = { (i: Int) in self.farmT < 1.6 ? abs(sin(max(0, self.farmT - Double(i) * 0.12) * 9)) * exp(-self.farmT * 1.6) * self.tw * 0.7 : 0 }
        Qg.cottage(ctx, Double(barn.x), Double(barn.y) + tw * 0.9, tw * 1.5, wall: 0xe8604a, roof: 0x8d5a4a, t: T, smoke: false)
        let bd = ctx.pen(Double(barn.x), Double(barn.y) + tw * 0.9, k: tw * 1.5)
        bd.r(-0.2, -0.5, 0.4, 0.5, 0.04, Color(hex: 0xfbf6ea)); bd.l([(-0.14, -0.44), (0.14, -0.06)], .coral, 0.05); bd.l([(0.14, -0.44), (-0.14, -0.06)], .coral, 0.05)
        let f0 = P(-0.52, -0.22), f1 = P(-0.02, -0.22)
        if wide { Qe.fence(ctx, Double(f0.x), Double(f1.x), Double(f0.y) + tw * 0.2, tw * 0.5) }
        let s0 = P(-0.12, -0.08), s1 = P(-0.46, -0.06), ch = P(-0.02, 0.12)
        ctx.thing(.sheep, Double(s0.x), Double(s0.y) + tw * 0.5 - hop(0), k: tw * 0.52, t: T, a: farmT < 1 ? farmT : 0)
        ctx.thing(.sheep, Double(s1.x), Double(s1.y) + tw * 0.75 - hop(1), k: tw * 0.44, t: T, a: farmT < 1 ? farmT : 0, flip: true)
        ctx.thing(.chick, Double(ch.x), Double(ch.y) + tw * 1.1 - hop(2), k: tw * 0.3, t: T, a: farmT < 1 ? farmT : 0)
        // 역: 작은 역사와 기다리는 손님
        let st = P(wide ? 0.42 : 0.4, -0.69)
        Qg.cottage(ctx, Double(st.x), Double(st.y) + tw * 0.7, tw * 1.35, wall: 0xfbe9c0, roof: 0x4fa3dc, t: T, smoke: false)
        let sd = ctx.pen(Double(st.x), Double(st.y) + tw * 0.7, k: tw * 1.35)
        sd.r(-0.16, -0.46, 0.32, 0.46, 0.1, Color(hex: 0x8a6238)); sd.e(0, -1.02, 0.1, 0.1, Color(hex: 0xfbf6ea)); sd.l([(0, -1.02), (0.05, -1.07)], .ink, 0.025)
        for j in 0..<3 { if let kd = slots[j] { let p = slotAt(j); ctx.thing(kd, Double(p.x), Double(p.y) - abs(sin(T * 2.2 + Double(j) * 1.3)) * (halt > 0 ? 5 : 1.5), k: tw * 0.5, t: T, flip: !wide) } }
    }

    private func drawTrain(_ ctx: GraphicsContext) {
        let T = clock.T, pal = Self.paints[round % Self.paints.count], n = riders.count
        var cars: [(p: CGPoint, a: Double, i: Int)] = []
        for i in 0...n { let c = car(tw * 1.72 * Double(i)); if !inHill(c.r, c.d) || i == 0 { cars.append((c.p, c.a, i)) } }
        // 칸을 잇는 고리
        for i in 1...n { let a = car(tw * 1.72 * Double(i - 1)), b = car(tw * 1.72 * Double(i)); var l = Path(); l.move(to: a.p); l.addLine(to: b.p); ctx.stroke(l, with: .color(Color(hex: 0x6a5140)), style: StrokeStyle(lineWidth: 5, lineCap: .round)) }
        for c in cars.sorted(by: { $0.p.y < $1.p.y }) {
            let x = Double(c.p.x), y = Double(c.p.y), k = tw * 1.3, hex = pal[c.i % pal.count]
            let jig = c.i == 0 ? Qg.wob(toot, 0.07, speed: 24, fade: 5) : 0
            ctx.fill(ellipsePath(x, y + k * 0.16, k * 0.66, k * 0.42, c.a), with: .color(.black.opacity(0.16)))
            for pass in 0..<2 {
                var g = ctx; g.translateBy(x: x, y: y + (pass == 0 ? 4 : 0) - (c.i == 0 ? abs(jig) * k : 0)); g.rotate(by: .radians(c.a)); g.scaleBy(x: 1 + jig, y: 1 + jig)
                let d = Pen(g: g, k: k), body = pass == 0 ? Qb.dark(hex, 0.35) : Qb.c(hex)
                if c.i == 0 {
                    for wx in [-0.36, 0.3] { for sg in [-1.0, 1.0] { d.r(wx - 0.14, sg * 0.4 - 0.08, 0.28, 0.16, 0.06, Color(hex: 0x3a4055)) } }
                    d.r(-0.66, -0.36, 1.3, 0.72, 0.2, body)
                    guard pass == 1 else { continue }
                    d.r(-0.02, -0.27, 0.62, 0.54, 0.26, Qb.dark(hex, 0.14)); d.r(0.0, -0.25, 0.56, 0.16, 0.08, .white.opacity(0.2))
                    d.e(0.4, 0, 0.17, 0.17, Color(hex: 0xf5c93a)); d.e(0.4, 0, 0.09, 0.09, Color(hex: 0x3a4055)); d.e(0.1, 0, 0.09, 0.09, Color(hex: 0xf5c93a))
                    d.r(-0.64, -0.34, 0.52, 0.68, 0.14, Color(hex: 0x4fa3dc)); d.r(-0.6, -0.3, 0.44, 0.2, 0.08, .white.opacity(0.28))
                    // 얼굴(선로 놀이의 기관차와 같은 생김새): 크림색 앞 범퍼에 깜빡이는 두 눈과 볼
                    d.r(0.47, -0.31, 0.21, 0.62, 0.1, Qb.dark(hex, 0.3)); d.r(0.45, -0.31, 0.21, 0.62, 0.1, .cream)
                    let blink = T.truncatingRemainder(dividingBy: 3.3) < 0.12 || toot < 0.25
                    for sg in [-1.0, 1.0] {
                        if blink { d.l([(0.56, sg * 0.17 - 0.07), (0.56, sg * 0.17 + 0.07)], .ink, 0.05) }
                        else { d.e(0.56, sg * 0.17, 0.085, 0.09, .ink); d.e(0.585, sg * 0.17 - 0.03, 0.03, 0.03, .white) }
                        d.e(0.5, sg * 0.27, 0.035, 0.03, Color(hex: 0xf2a0a0, opacity: 0.7))
                    }
                } else {
                    for sg in [-1.0, 1.0] { d.r(-0.14, sg * 0.4 - 0.08, 0.28, 0.16, 0.06, Color(hex: 0x3a4055)) }
                    d.r(-0.56, -0.36, 1.12, 0.72, 0.18, body)
                    guard pass == 1 else { continue }
                    d.r(-0.44, -0.25, 0.88, 0.5, 0.12, Qb.dark(hex, 0.22)); d.r(-0.56, -0.36, 1.12, 0.12, 0.06, .white.opacity(0.22))
                }
            }
            if c.i > 0, let kd = riders[c.i - 1] {
                ctx.thing(kd, x, y + k * 0.2 - abs(sin(T * 5 + Double(c.i))) * (speed > 20 ? 2 : 0) - (winT >= 0 ? abs(sin(winT * 8 + Double(c.i))) * 8 : 0), k: tw * 0.5, t: T, shadow: false)
            }
        }
        for h in hops where h.t > 0 {                                  // 폴짝 타고 내리는 손님
            let f = Qe.ease(h.t / 0.55), a = h.board ? slotAt(h.j) : wagon(h.w), b = h.board ? wagon(h.w) : slotAt(h.j)
            ctx.thing(h.kind, Double(a.x) + Double(b.x - a.x) * f, Double(a.y) + Double(b.y - a.y) * f - sin(f * .pi) * tw * (h.board ? 1.7 : 1.1), k: tw * 0.5, t: T, shadow: false)
        }
        for h in hops where h.t <= 0 { let p = h.board ? slotAt(h.j) : wagon(h.w); ctx.thing(h.kind, Double(p.x), Double(p.y) + (h.board ? 0 : tw * 0.24), k: tw * 0.5 * (1 - 0.12 * sin(max(0, h.t + 0.3) * 10)), t: T, shadow: false) }
    }

    private func drawHill(_ ctx: GraphicsContext) {
        let T = clock.T, m = mound, f = m.rx * (wide ? 0.2 : 0.26), wob = Qg.wob(hillT, 0.05, speed: 16, fade: 4)
        let top = m.top - (m.base - m.top) * wob
        var p = Path()
        p.move(to: CGPoint(x: m.x - m.rx, y: m.base - f))
        p.addCurve(to: CGPoint(x: m.x, y: top), control1: CGPoint(x: m.x - m.rx, y: top + (m.base - top) * 0.3), control2: CGPoint(x: m.x - m.rx * 0.62, y: top))
        p.addCurve(to: CGPoint(x: m.x + m.rx, y: m.base - f), control1: CGPoint(x: m.x + m.rx * 0.62, y: top), control2: CGPoint(x: m.x + m.rx, y: top + (m.base - top) * 0.3))
        p.addQuadCurve(to: CGPoint(x: m.x, y: m.base), control: CGPoint(x: m.x + m.rx, y: m.base)); p.addQuadCurve(to: CGPoint(x: m.x - m.rx, y: m.base - f), control: CGPoint(x: m.x - m.rx, y: m.base))
        Qe.shadow(ctx, m.x, m.base - 2, m.rx * 1.05, o: 0.1)
        ctx.volume(p.boundingRect) { l in
            Qe.solid(l, p, Color(hex: 0x7ccf9f), under: 9, shade: 0.14)
            var g = l; g.clip(to: p)
            g.fill(ellipsePath(m.x - m.rx * 0.3, top + (m.base - top) * 0.3, m.rx * 0.5, (m.base - top) * 0.2, -0.3), with: .color(.white.opacity(0.16)))
            let a = P(0.06, 0.38), b = P(0.44, 0.38), dark = Color(hex: 0x3a4055)
            if wide { for q in [a, b] { let x = Double(q.x) + (q.x < m.x ? 1 : -1) * tw * 0.42
                g.fill(ellipsePath(x, Double(q.y) - tw * 0.02, tw * 0.62, tw * 0.74), with: .color(Color(hex: 0xc9b8a0))); g.fill(ellipsePath(x, Double(q.y), tw * 0.5, tw * 0.62), with: .color(dark)) } }
            else {
                let d = Pen(g: g, k: tw).turned(Double(a.x) / tw, m.base / tw, 0)
                d.dome(0, 0.1, 0.78, 1.42, Color(hex: 0xc9b8a0)); d.dome(0, 0.1, 0.62, 1.22, dark)
            }
        }
        for (dx, dy, c) in [(-0.5, 0.42, Color.white), (0.45, 0.3, Color(hex: 0xfbe07a)), (0.1, 0.16, Color(hex: 0xf7b9c8))] {
            Qe.flower(ctx, m.x + dx * m.rx, top + (m.base - top) * (dy + 0.2), tw * 0.2, c: c, t: T, a: hillT < 1 ? hillT : 0)
        }
        if hid { for i in 0..<2 { let q = (T * 0.9 + Double(i) * 0.5).truncatingRemainder(dividingBy: 1); ctx.fill(ellipsePath(m.x + sin(q * 6) * 5, top - q * tw * 1.3, 5 + q * 8, 5 + q * 8), with: .color(.white.opacity(0.6 * (1 - q)))) } }   // 굴 속 기차의 김이 언덕 위로
    }

    private func drawLevers(_ ctx: GraphicsContext) {
        let T = clock.T, r = clamp(tw * 0.95, 30, 40)
        for i in 0..<2 {
            let c = leverAt(i), x = Double(c.x), y = Double(c.y), ang = lever[i].x * 0.62, press = Qe.squash(leverAge[i], amp: 0.1)
            if idle > 7 { Qe.glow(ctx, x, y - r * 0.4, r * 1.9, .mustard, t: T, o: 0.5) }
            Qe.shadow(ctx, x, y + r * 0.62, r * 1.05, o: 0.12)
            ctx.volume(CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)) { l in
                l.fill(ellipsePath(x, y + 6, r, r * 0.7), with: .color(Color(hex: 0x9a744a)))
                l.fill(ellipsePath(x, y, r, r * 0.7), with: .color(.beech)); l.fill(ellipsePath(x, y - 2, r * 0.86, r * 0.56), with: .color(.white.opacity(0.18)))
                l.fill(Path(roundedRect: CGRect(x: x - r * 0.62, y: y - r * 0.13, width: r * 1.24, height: r * 0.26), cornerRadius: r * 0.13), with: .color(Color(hex: 0x6a5140)))
            }
            let len = r * 1.25 * (1 + press), kx = x + sin(ang) * len, ky = y - cos(ang) * len * 0.92
            var arm = Path(); arm.move(to: CGPoint(x: x + sin(ang) * r * 0.2, y: y)); arm.addLine(to: CGPoint(x: kx, y: ky))
            ctx.stroke(arm, with: .color(Color(hex: 0x8d98a8)), style: StrokeStyle(lineWidth: r * 0.26, lineCap: .round))
            ctx.stroke(arm.offsetBy(dx: -1.5, dy: 0), with: .color(.white.opacity(0.4)), style: StrokeStyle(lineWidth: r * 0.08, lineCap: .round))
            Qb.ball(ctx, kx, ky, r * 0.5 * (1 - press), sw[i] ? Qb.sky : Qb.coral)
        }
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0, !routes.isEmpty else { return }
        drawGround(ctx); drawTrack(ctx); drawScenery(ctx); drawTrain(ctx); drawHill(ctx); drawLevers(ctx)
        if pad { pal.draw(ctx, palAt.x, palAt.y, k: palK, armL: winT >= 0 ? 2.6 : 0.42, armR: winT >= 0 || toot < 0.6 ? 2.6 : 0.42) }
        sparks.draw(ctx)
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        guard phase == .began, !routes.isEmpty else { return }
        let x = Double(p.x), y = Double(p.y)
        func near(_ q: CGPoint, _ r: Double) -> Bool { hypot(x - Double(q.x), y - Double(q.y)) < r }
        idle = 0
        for i in 0..<2 where near(leverAt(i), max(52, tw * 1.7)) || near(routes[i * 2][0], 40) { flip(i); return }
        for i in 0...riders.count where near(car(tw * 1.72 * Double(i)).p, max(40, tw * 1.2)) { whistle(); return }
        let m = mound
        if abs(x - m.x) < m.rx, y > m.top, y < m.base { hillT = 0; S.boing(PENTA[2], 0.45); Haptic.buzz(5); sparks.burst(x, y, n: 5, kind: 0, speed: 110, colors: [.white, Color(hex: 0xfbe07a)]); return }
        if near(P(-0.25, 0.69), tw * 1.6) { pondT = 0; fishT = fishT > 0.9 ? 0 : fishT; S.drop(PENTA[6], 0.5); Haptic.buzz(5); for _ in 0..<5 { sparks.add(3, x, y, vx: Double.random(in: -90...90), vy: Double.random(in: -200...(-90)), life: 0.6, c: Color(hex: 0x8ecbe8)) }; return }
        if near(P(-0.25, 0.0), tw * 2.4) { farmT = 0; S.animal(1); Haptic.buzz(5); sparks.hearts(x, y - 20, n: 2); return }
        for j in 0..<3 where slots[j] != nil && near(slotAt(j), 40) { halt = max(halt, 0.01); S.boing(PENTA[4 + j], 0.4); sparks.add(5, x, y - 24, vy: -60, life: 0.9); Haptic.buzz(4); return }
        S.wood(PENTA[Int(x / 37) % 5 + 3], 0.3); Haptic.buzz(3)
        sparks.burst(x, y, n: 4, kind: 0, speed: 90, colors: [.white, Color(hex: 0xfbe07a)])
    }
}

extension Play {
    static let junction = Play(id: "junction", name: "갈림길 기차", hint: "손잡이를 톡 쳐서 기차가 갈 길을 바꿔요.", make: { QeHost.make { JunctionPlay() } }) { g, t in
        let wood = StrokeStyle(lineWidth: 9, lineCap: .round)                       // 고리 선로와 안쪽 갈림길
        let loop = ellipsePath(50, 62, 40, 21), a = (t * 0.9).truncatingRemainder(dividingBy: TAU)
        var br = Path(); br.move(to: CGPoint(x: 14, y: 54)); br.addQuadCurve(to: CGPoint(x: 86, y: 54), control: CGPoint(x: 50, y: 78))
        g.stroke(loop.offsetBy(dx: 0, dy: 2.5), with: .color(Color(hex: 0xb58a58)), style: wood); g.stroke(br.offsetBy(dx: 0, dy: 2.5), with: .color(Color(hex: 0xb58a58)), style: wood)
        g.stroke(loop, with: .color(.maple), style: wood); g.stroke(br, with: .color(.maple), style: wood)
        let d = g.pen(50, 52, k: 10), tilt = sin(t * 1.2) > 0 ? 0.5 : -0.5         // 손잡이
        d.e(0, 0, 0.9, 0.5, .beech); d.l([(0, 0), (sin(tilt) * 1.3, -cos(tilt) * 1.3)], Color(hex: 0x8d98a8), 0.22); d.e(sin(tilt) * 1.3, -cos(tilt) * 1.3, 0.42, 0.42, tilt > 0 ? .sky : .coral)
        for (i, c) in [Color.coral, .mustard, .sage].enumerated() {                 // 기차
            let q = a - Double(i) * 0.36
            var c2 = g; c2.translateBy(x: 50 + cos(q) * 40, y: 62 + sin(q) * 21 - 2); c2.rotate(by: .radians(atan2(cos(q) * 21, -sin(q) * 40)))
            c2.fill(Path(roundedRect: CGRect(x: -6.5, y: -5, width: 13, height: 10), cornerRadius: 3), with: .color(c))
            if i == 0 { c2.fill(ellipsePath(1.5, 0, 1.9, 1.9), with: .color(.mustard)); c2.fill(Path(roundedRect: CGRect(x: 4, y: -4, width: 2.6, height: 8), cornerRadius: 1.2), with: .color(.cream)); for sg in [-1.0, 1.0] { c2.fill(ellipsePath(5.3, sg * 2, 0.9, 0.9), with: .color(.ink)) }; c2.fill(Path(roundedRect: CGRect(x: -6, y: -4.5, width: 5, height: 9), cornerRadius: 2), with: .color(.sky)) }
        }
    }
}
