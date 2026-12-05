import SwiftUI

/// 짝 찾기(아기용): 풀밭에 편 소풍 돗자리 위에 엎어 둔 카드 여섯 장(세 쌍), 몇 판 뒤에는 여덟 장(큰 화면은 여덟 장에서 열두 장).
/// 톡 치면 빙글 뒤집혀 그림이 보인다. 같은 그림 둘은 그대로 남아 폴짝 뛰고, 다른 그림 둘은 아이가 볼 수 있게 한참 보여 준 뒤
/// 갸웃하고 다시 엎어진다. 벌도 점수도 없다. 곁에 앉은 토끼가 같이 보며 좋아한다.
final class MemoryPlay: ToyModel {
    private struct Card { var kind: K; var f = 0.0, to = 0.0; var matched = false; var hop = 9.0, wig = 9.0, no = 9.0; var tilt = Double.random(in: -0.035...0.035) }
    private static let pool: [K] = [.duck, .frog, .sheep, .chick, .bear, .penguin, .owl, .turtle, .crab, .snail, .fish, .whale, .bee, .butterfly, .car, .balloon]
    private static let backs: [(Color, Color)] = [(.coral, Color(hex: 0xc94a36)), (.sky, Color(hex: 0x3f86bd)), (.plum, Color(hex: 0x7a62b0)), (.sage, Color(hex: 0x3f9a86))]
    private var clock = Clock(), sparks = Sparks(), bunny = QeFriend(.bunny, tint: .mustard, scarf: true)
    private var W = 0.0, H = 0.0
    private var u: Double { Qe.unit(W, H) }
    private var cards: [Card] = []
    private var open: [Int] = [], waitT = 0.0, round = 0, doneT = -1.0, born = 0.0, big = false, basket = 9.0

    init() { deal() }
    private func deal() {
        let n = big ? (round < 1 ? 4 : 6) : (round < 2 ? 3 : 4)
        let kinds = Array(Self.pool.shuffled().prefix(n))
        cards = (kinds + kinds).shuffled().map { Card(kind: $0) }
        open = []; waitT = 0; doneT = -1; born = 0
        if Qe.demo > 0 {   // (확인용) 1: 한 쌍을 찾고 다른 두 장을 연 모습, 2: 다 찾은 뒤
            let k0 = cards[0].kind
            for i in cards.indices where Qe.demo == 2 || cards[i].kind == k0 { cards[i].matched = true; cards[i].f = 1; cards[i].to = 1 }
            if Qe.demo == 1 { let rest = cards.indices.filter { !cards[$0].matched }; open = [rest[0], rest.first { cards[$0].kind != cards[rest[0]].kind } ?? rest[1]]; for i in open { cards[i].f = 1; cards[i].to = 1 }; waitT = 99 }
            else { doneT = 0.5 }
            born = 3
        }
    }
    private var wide: Bool { W > H * 1.1 }
    private var hz: Double { H * (wide ? 0.12 : 0.13) }                       // 지평선
    private var area: CGRect { wide ? CGRect(x: W * 0.21, y: H * 0.16, width: W * 0.75, height: H * 0.8) : CGRect(x: W * 0.05, y: H * 0.225, width: W * 0.9, height: H * 0.75) }
    private var fk: Double { clamp(u * 0.095, 34, 54) }
    private var bunnyAt: (x: Double, y: Double) { wide ? (W * 0.105, H * 0.66) : (W * 0.2, H * 0.215) }
    private var grid: (cols: Int, rows: Int) { let n = cards.count; if wide { let r = n <= 8 ? 2 : 3; return (n / r, r) }; let c = n <= 8 ? 2 : 3; return (c, n / c) }
    /// 카드 칸: 세로 화면은 두(세) 줄로 세우고, 가로 화면은 두(세) 층으로 눕힌다
    private func frame(_ i: Int) -> CGRect {
        let g = grid, a = area
        let cw0 = min(a.width / Double(g.cols) * 0.88, a.height / Double(g.rows) * 0.9 / 1.25, 190), ch = cw0 * 1.25
        let gx = min(a.width / Double(g.cols), cw0 * 1.22), gy = min(a.height / Double(g.rows), ch * 1.18)
        let cx = a.midX + (Double(i % g.cols) - Double(g.cols - 1) / 2) * gx, cy = a.midY + (Double(i / g.cols) - Double(g.rows - 1) / 2) * gy
        return CGRect(x: cx - cw0 / 2, y: cy - ch / 2, width: cw0, height: ch)
    }

    func tick(_ date: Date, _ size: CGSize) {
        let pad = Qe.pad(Double(size.width), Double(size.height))
        W = Double(size.width); H = Double(size.height)
        if pad != big { big = pad; deal() }
        let dt = clock.step(date); sparks.tick(dt); bunny.tick(dt); born += dt; basket += dt
        for i in cards.indices {
            cards[i].hop += dt; cards[i].wig += dt; cards[i].no += dt
            let d = cards[i].to - cards[i].f
            cards[i].f += clamp(d, -dt * 2.8, dt * 2.8)
        }
        if waitT > 0 {
            let before = waitT
            waitT -= dt
            if before > 0.45, waitT <= 0.45 { for i in open { cards[i].no = 0 }; S.boing(PENTA[1], 0.25) }   // 엎기 전에 갸웃
            if waitT <= 0 { closeOpen() }
        }
        if doneT >= 0 { doneT += dt; if Qe.demo == 2 { doneT = min(doneT, 1.4) }; if doneT > 3.0 { round += 1; deal() } }
    }
    private func closeOpen() {
        for i in open { cards[i].to = 0 }
        if !open.isEmpty { S.wood(PENTA[1], 0.3) }
        open = []; waitT = 0
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        guard phase == .began else { return }
        guard let i = cards.indices.first(where: { frame($0).insetBy(dx: -6, dy: -6).contains(p) }) else {
            if hypot(p.x - bunnyAt.x, p.y - (bunnyAt.y - fk * 1.5)) < fk * 1.4 { bunny.cheer(); S.boing(PENTA[6], 0.4); Haptic.buzz(5); sparks.hearts(p.x, p.y - 24, n: 1); return }   // 토끼: 간질간질
            let b = basketAt
            if hypot(p.x - b.x, p.y - (b.y - fk * 0.5)) < fk * 1.2 { basket = 0; S.wood(PENTA[3], 0.5); S.pop(); Haptic.buzz(5); sparks.burst(b.x, b.y - fk, n: 6, kind: 4, speed: 150); return }   // 바구니: 들썩
            S.tick(clamp(Int(p.y / max(1, H) * 6), 0, 6)); Haptic.buzz(3)
            if p.y > hz { for j in 0..<3 { sparks.add(4, p.x, p.y, vx: Double(j - 1) * 60, vy: -120, life: 0.6, c: .sage, size: 0.7) } } else { sparks.add(0, p.x, p.y, vy: -90, life: 0.5, c: .mustard, size: 0.6) }
            return
        }
        let r = frame(i)
        bunny.watch(r.midX, r.midY, from: bunnyAt.x, bunnyAt.y, k: fk)
        if cards[i].matched {   // 이미 찾은 짝: 폴짝
            cards[i].hop = 0; S.boing(PENTA[4 + i % 5], 0.4); Haptic.buzz(4); return
        }
        if open.contains(i) { cards[i].wig = 0; S.tick(3); Haptic.buzz(3); return }
        if open.count == 2 { closeOpen() }   // 기다리던 두 장은 바로 엎고 새 카드를 연다
        cards[i].to = 1; cards[i].wig = 0; open.append(i)
        S.thock(); S.glass(PENTA[(Self.pool.firstIndex(of: cards[i].kind) ?? 0) % 10], 0.5); Haptic.buzz(6)
        guard open.count == 2 else { return }
        let a = open[0], b = open[1]
        if cards[a].kind == cards[b].kind {
            cards[a].matched = true; cards[b].matched = true; open = []
            let n = cards.filter { $0.matched }.count / 2
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { [weak self] in
                guard let self, self.cards.indices.contains(a), self.cards.indices.contains(b), self.cards[a].matched else { return }
                self.cards[a].hop = 0; self.cards[b].hop = 0; Cheer.good(n); self.bunny.cheer()
                let ra = self.frame(a); self.sparks.hearts(ra.midX, ra.minY, n: 2); self.sparks.hearts(r.midX, r.minY, n: 2)
                self.sparks.burst(ra.midX, ra.midY, n: 6, kind: 0, speed: 150); self.sparks.burst(r.midX, r.midY, n: 6, kind: 0, speed: 150)
                if n == self.cards.count / 2 { self.doneT = 0; Cheer.win(&self.sparks, self.area.midX, self.area.midY) }
            }
        } else { waitT = 1.9; bunny.gasp() }   // 다른 그림: 충분히 보여 준 뒤 엎는다
    }

    private var basketAt: (x: Double, y: Double) { wide ? (W * 0.105, H * 0.92) : (W * 0.8, H * 0.2) }

    /// 소풍 나온 풀밭: 하늘과 나무, 체크무늬 돗자리, 바구니
    private func drawPicnic(_ ctx: GraphicsContext) {
        let T = clock.T, q = clamp(u * 0.11, 40, 64), pad = Qe.pad(W, H), hz = self.hz
        Qe.sky(ctx, W, H, 0xbfe6f5, 0xf2fafc, to: hz)
        Qe.cloud(ctx, (W * 0.3 + T * 5).truncatingRemainder(dividingBy: W + 300) - 150, hz * 0.45, q * 0.45, o: 0.9)
        Qe.hill(ctx, W, H, y: hz - q * 0.1, amp: q * 0.32, len: W * 0.3, phase: 1.4, Color(hex: 0xc5ecc9))
        for (i, x) in (pad || wide ? [0.04, 0.3, 0.52, 0.76, 0.97] : [0.05, 0.5, 0.95]).enumerated() { Qe.tree(ctx, W * x, hz + q * 0.42, q * (0.62 + 0.12 * Double(i % 2)), t: T + Double(i), shadow: false) }
        Qe.hill(ctx, W, H, y: hz + q * 0.45, amp: q * 0.1, len: W * 0.5, phase: 3.3, Color(hex: 0xa3dcae), Color(hex: 0x8fd3a0))
        let cols: [Color] = [.white, .mustard, Color(hex: 0xf2a0b0), .coral]
        for i in 0..<(pad ? 30 : 16) {
            let f = Double(i), x = W * ((f * 0.618 + 0.07).truncatingRemainder(dividingBy: 1)), y = hz + q * 0.9 + (H - hz - q * 0.9) * ((f * 0.37 + 0.03).truncatingRemainder(dividingBy: 1))
            if i % 2 == 0 { Qe.tuft(ctx, x, y, q * 0.24, c: Color(hex: 0x74c48a), t: T) } else { Qe.flower(ctx, x, y, q * 0.17, c: cols[i % cols.count], t: T) }
        }
        // 돗자리: 카드가 놓인 자리보다 넉넉하게
        let n = cards.count
        var box = frame(0)
        for i in 1..<n { box = box.union(frame(i)) }
        let m = clamp(u * 0.05, 16, 34), mat = box.insetBy(dx: -m, dy: -m), rad = m * 1.2
        ctx.fill(Path(roundedRect: mat.offsetBy(dx: 0, dy: 6), cornerRadius: rad), with: .color(.black.opacity(0.1)))
        let shape = Path(roundedRect: mat, cornerRadius: rad)
        ctx.fill(shape, with: .color(Color(hex: 0xfbf6ea)))
        var g = ctx; g.clip(to: shape)
        let cell = clamp(u * 0.1, 38, 56)
        var x = mat.minX - cell * 0.3, k = 0
        while x < mat.maxX { if k % 2 == 0 { g.fill(Path(CGRect(x: x, y: mat.minY, width: cell, height: mat.height)), with: .color(Color(hex: 0xa9d2ec, opacity: 0.45))) }; x += cell; k += 1 }
        var y = mat.minY - cell * 0.3; k = 0
        while y < mat.maxY { if k % 2 == 0 { g.fill(Path(CGRect(x: mat.minX, y: y, width: mat.width, height: cell)), with: .color(Color(hex: 0xa9d2ec, opacity: 0.45))) }; y += cell; k += 1 }
        ctx.stroke(Path(roundedRect: mat.insetBy(dx: 5, dy: 5), cornerRadius: rad - 4), with: .color(.white.opacity(0.9)), style: StrokeStyle(lineWidth: 3, lineCap: .round, dash: [8, 9]))
        // 바구니(누르면 들썩)
        let b = basketAt, bk = fk * 0.62, sq = Qe.squash(basket, amp: 0.14)
        Qe.shadow(ctx, b.x, b.y + 2, bk * 1.4)
        var bg = ctx; bg.translateBy(x: b.x, y: b.y); bg.scaleBy(x: 1 + sq, y: 1 - sq)
        let d = Pen(g: bg, k: bk)
        d.arc(0, -0.9, 0.95, Color(hex: 0xb58a58), 0.16)
        d.e(-0.45, -1.15, 0.36, 0.34, .coral); d.e(0.3, -1.2, 0.4, 0.36, Color(hex: 0x8fd3a0)); d.e(0.32, -1.5, 0.08, 0.14, Color(hex: 0x3fa08c), 0.4)   // 사과와 배
        d.p([(-1.2, -1.0), (1.2, -1.0), (0.95, 0), (-0.95, 0)], Color(hex: 0xd9a868)); d.p([(0.3, -1.0), (1.2, -1.0), (0.95, 0), (0.25, 0)], .black.opacity(0.08))
        for yy in [-0.72, -0.4] { d.r(-1.1, yy, 2.2, 0.06, 0, Color(hex: 0xb58a58)) }
        d.r(-1.28, -1.1, 2.56, 0.22, 0.1, Color(hex: 0xe6bd80)); d.p([(-0.5, -1.0), (0.2, -1.0), (-0.05, -0.45), (-0.4, -0.55)], Color(hex: 0xfbf6ea)); d.p([(-0.36, -1.0), (-0.14, -1.0), (-0.2, -0.5), (-0.34, -0.54)], Color(hex: 0xe8604a, opacity: 0.6))
    }

    private func drawCard(_ ctx: GraphicsContext, _ i: Int, lifted: Bool) {
        let c = cards[i], r = frame(i), w = Double(r.width), h = Double(r.height), T = clock.T
        let back = Self.backs[round % Self.backs.count]
        let inn = Qe.back(clamp((born - Double(i) * 0.07) / 0.4, 0, 1)), out = doneT > 2.4 ? clamp(1 - (doneT - 2.4) / 0.4, 0, 1) : 1
        let hop = c.hop < 0.7 ? abs(sin(c.hop / 0.7 * TAU)) * (1 - c.hop / 0.7) * h * 0.16 : (c.matched ? abs(sin(T * 3 + Double(i))) * h * 0.012 : 0)
        let dance = doneT >= 0 ? abs(sin(doneT * 7 + Double(i) * 0.8)) * h * 0.07 : 0
        var wig = c.wig < 0.35 ? sin(c.wig * 40) * 0.05 * (1 - c.wig / 0.35) : sin(T * 1.3 + Double(i) * 2) * 0.008
        if c.no < 0.45 { wig += sin(c.no * 28) * 0.07 * (1 - c.no / 0.45) }
        let fv = Qe.ease(c.f), face = fv > 0.5, sx = max(0.03, abs(cos(fv * .pi))), lift = sin(fv * .pi) * 0.1, land = Qe.squash(c.wig - 0.36, amp: face ? 0.05 : 0)
        ctx.fill(Path(roundedRect: Qe.box(r.midX, r.midY + 7 + lift * h * 0.3 + (hop + dance) * 0.4, w * sx * inn * out * (1 - lift), h * inn * out * (1 - lift)), cornerRadius: w * 0.14), with: .color(.black.opacity(0.13 - lift * 0.5)))
        var g = ctx
        g.translateBy(x: r.midX, y: r.midY - hop - dance - lift * h * 0.12 + (1 - inn) * h * 0.5); g.rotate(by: .radians(wig + c.tilt * (1 - fv)))
        g.scaleBy(x: sx * inn * out * (1 + lift) * (1 + land), y: inn * out * (1 + lift) * (1 - land))
        let box = CGRect(x: -w / 2, y: -h / 2, width: w, height: h), rad = w * 0.14, edge = max(4, w * 0.035)
        g.fill(Path(roundedRect: box.offsetBy(dx: 0, dy: edge), cornerRadius: rad), with: .color(face ? Color(hex: 0xd9cdb6) : back.1))      // 도톰한 옆면
        g.fill(Path(roundedRect: box, cornerRadius: rad), with: .color(face ? Color(hex: 0xfdf8ee) : back.0))
        if face {
            let tint: Color = c.matched ? .mustard : back.0
            g.fill(Path(roundedRect: box.insetBy(dx: w * 0.07, dy: w * 0.07), cornerRadius: rad * 0.7), with: .color(tint.opacity(c.matched ? 0.28 : 0.13)))
            g.stroke(Path(roundedRect: box.insetBy(dx: w * 0.07, dy: w * 0.07), cornerRadius: rad * 0.7), with: .color(tint.opacity(c.matched ? 1 : 0.55)), lineWidth: max(3, w * 0.03))
            g.fill(ellipsePath(0, h * 0.3, w * 0.28, w * 0.06), with: .color(.black.opacity(0.08)))
            g.thing(c.kind, 0, h * 0.29, k: min(w * 0.29, h * 0.215), t: T + Double(i), a: c.hop < 0.7 ? c.hop / 0.7 : 0, on: true, shadow: false)
            if c.matched { let s = Pen(g: g, k: w * 0.1); s.star(3.4, -4.6, 0.8 + 0.2 * sin(T * 5 + Double(i)), .mustard, T); s.star(-3.6, -4.9, 0.45 + 0.15 * sin(T * 4 + Double(i)), .white, -T) }
        } else {   // 뒷면: 물방울무늬와 가운데 별 딱지
            var p = g; p.clip(to: Path(roundedRect: box.insetBy(dx: w * 0.07, dy: w * 0.07), cornerRadius: rad * 0.7))
            var dots = Path(); let st = w * 0.2
            var yy = -h / 2 + st * 0.6, row = 0
            while yy < h / 2 { var xx = -w / 2 + (row % 2 == 0 ? st * 0.5 : st); while xx < w / 2 { dots.addEllipse(in: CGRect(x: xx - w * 0.03, y: yy - w * 0.03, width: w * 0.06, height: w * 0.06)); xx += st }; yy += st * 0.8; row += 1 }
            p.fill(dots, with: .color(.white.opacity(0.3)))
            g.stroke(Path(roundedRect: box.insetBy(dx: w * 0.07, dy: w * 0.07), cornerRadius: rad * 0.7), with: .color(.white.opacity(0.6)), lineWidth: max(3, w * 0.03))
            g.fill(ellipsePath(0, 3, w * 0.25, w * 0.25), with: .color(back.1)); g.fill(ellipsePath(0, 0, w * 0.25, w * 0.25), with: .color(Color(hex: 0xfdf8ee)))
            Pen(g: g, k: w * 0.16).star(0, 0.02, 1, .mustard, sin(T * 1.2 + Double(i)) * 0.2)
            g.fill(Path(roundedRect: CGRect(x: -w / 2 + rad, y: -h / 2 + 3, width: w - rad * 2, height: 4), cornerRadius: 2), with: .color(.white.opacity(0.3)))
        }
        _ = lifted
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0, !cards.isEmpty else { return }
        let T = clock.T
        drawPicnic(ctx)
        let cheer = bunny.joy < 1.1 || doneT >= 0
        bunny.draw(ctx, bunnyAt.x, bunnyAt.y, k: fk, armL: cheer ? 2.6 + sin(T * 9) * 0.15 : 0.42, armR: cheer ? 2.6 - sin(T * 9) * 0.15 : 0.42)
        if open.isEmpty, doneT < 0, born > 1.2, !cards.contains(where: { $0.matched }) { let r = frame(0); Qe.glow(ctx, r.midX, r.midY, Double(r.width) * 0.85, .white, t: T, o: 0.5) }   // 첫 장을 눌러 보라는 귀띔
        for i in cards.indices where cards[i].f <= 0.001 || cards[i].f >= 0.999 { drawCard(ctx, i, lifted: false) }
        for i in cards.indices where cards[i].f > 0.001 && cards[i].f < 0.999 { drawCard(ctx, i, lifted: true) }   // 뒤집히는 카드는 맨 위에
        sparks.draw(ctx)
    }
}

extension Play {
    static let memory = Play(id: "memory", name: "짝 찾기", hint: "카드를 뒤집어 같은 그림을 찾아요.", make: { QeHost.make { MemoryPlay() } }) { g, t in
        let cyc = t.truncatingRemainder(dividingBy: 5), f = cyc < 0.5 ? cyc / 0.5 : (cyc < 3.2 ? 1 : (cyc < 3.7 ? 1 - (cyc - 3.2) / 0.5 : 0))   // 오른쪽 카드가 뒤집혔다 엎어진다
        for (i, x) in [30.0, 70].enumerated() {
            let fv = i == 0 ? 1.0 : f, up = fv > 0.5, hop = i == 0 || up ? abs(sin(t * 3 + Double(i))) * 2 : 0
            var c = g; c.translateBy(x: x, y: 55 - hop); c.rotate(by: .radians(i == 0 ? -0.08 : 0.08)); c.scaleBy(x: max(0.06, abs(cos(fv * .pi))), y: 1)
            let box = CGRect(x: -17, y: -25, width: 34, height: 50)
            c.fill(Path(roundedRect: box.offsetBy(dx: 0, dy: 3), cornerRadius: 7), with: .color(up ? Color(hex: 0xd9cdb6) : Color(hex: 0x3f86bd)))
            c.fill(Path(roundedRect: box, cornerRadius: 7), with: .color(up ? Color(hex: 0xfdf8ee) : .sky))
            if up { c.stroke(Path(roundedRect: box.insetBy(dx: 3.5, dy: 3.5), cornerRadius: 4.5), with: .color(.mustard), lineWidth: 2); c.thing(.chick, 0, 15, k: 11.5, t: t, shadow: false) }
            else { c.fill(ellipsePath(0, 0, 9, 9), with: .color(Color(hex: 0xfdf8ee))); Pen(g: c, k: 6).star(0, 0, 1, .mustard) }
        }
    }
}
