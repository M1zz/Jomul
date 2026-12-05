import SwiftUI

/// 짝 찾기(아기용): 엎어 둔 카드 여섯 장(세 쌍), 몇 판 뒤에는 여덟 장. 톡 치면 빙글 뒤집혀 그림이 보인다.
/// 같은 그림 둘은 그대로 남아 폴짝 뛰고, 다른 그림 둘은 아이가 볼 수 있게 한참 보여 준 뒤 다시 엎어진다. 벌도 점수도 없다.
final class MemoryPlay: ToyModel {
    private struct Card { var kind: K; var f = 0.0, to = 0.0; var matched = false; var hop = 9.0, wig = 9.0 }
    private static let pool: [K] = [.duck, .frog, .sheep, .chick, .bear, .penguin, .owl, .turtle, .crab, .snail, .fish, .whale, .bee, .butterfly, .car, .balloon]
    private static let backs: [Color] = [.sky, .sage, .plum, .coral]
    private var clock = Clock(), sparks = Sparks()
    private var W = 0.0, H = 0.0
    private var u: Double { min(W, H) }
    private var cards: [Card] = []
    private var open: [Int] = [], waitT = 0.0, round = 0, doneT = -1.0, born = 0.0

    init() { deal() }
    private func deal() {
        let kinds = Array(Self.pool.shuffled().prefix(round < 2 ? 3 : 4))
        cards = (kinds + kinds).shuffled().map { Card(kind: $0) }
        open = []; waitT = 0; doneT = -1; born = 0
    }
    /// 카드 칸: 세로 화면은 두 줄로 세우고, 가로 화면은 두 층으로 눕힌다
    private func frame(_ i: Int) -> CGRect {
        let n = cards.count, cols = W > H ? n / 2 : 2, rows = n / cols
        let aw = W * 0.9 / Double(cols), ah = H * 0.84 / Double(rows)
        let cw = min(aw, ah * 0.8) * 0.88, ch = min(cw * 1.25, ah * 0.9)
        let cx = W * 0.05 + aw * (Double(i % cols) + 0.5), cy = H * 0.12 + ah * (Double(i / cols) + 0.5)
        return CGRect(x: cx - cw / 2, y: cy - ch / 2, width: cw, height: ch)
    }

    func tick(_ date: Date, _ size: CGSize) {
        W = Double(size.width); H = Double(size.height)
        let dt = clock.step(date); sparks.tick(dt); born += dt
        for i in cards.indices {
            cards[i].hop += dt; cards[i].wig += dt
            let d = cards[i].to - cards[i].f
            cards[i].f += clamp(d, -dt * 3.2, dt * 3.2)
        }
        if waitT > 0 { waitT -= dt; if waitT <= 0 { closeOpen() } }
        if doneT >= 0 { doneT += dt; if doneT > 2.8 { round += 1; deal() } }
    }
    private func closeOpen() {
        for i in open { cards[i].to = 0 }
        if !open.isEmpty { S.wood(PENTA[1], 0.3) }
        open = []; waitT = 0
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        guard phase == .began else { return }
        guard let i = cards.indices.first(where: { frame($0).insetBy(dx: -6, dy: -6).contains(p) }) else {
            S.tick(clamp(Int(p.y / max(1, H) * 6), 0, 6)); Haptic.buzz(3)
            sparks.add(0, p.x, p.y, vy: -90, life: 0.5, c: .mustard, size: 0.6); return
        }
        let r = frame(i)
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
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [weak self] in
                guard let self, self.cards.indices.contains(a), self.cards.indices.contains(b), self.cards[a].matched else { return }
                self.cards[a].hop = 0; self.cards[b].hop = 0; Cheer.good(n)
                let ra = self.frame(a); self.sparks.hearts(ra.midX, ra.minY, n: 2); self.sparks.hearts(r.midX, r.minY, n: 2)
                if n == self.cards.count / 2 { self.doneT = 0; Cheer.win(&self.sparks, self.W / 2, self.H / 2) }
            }
        } else { waitT = 1.7 }   // 다른 그림: 충분히 보여 준 뒤 엎는다
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        Backdrops.room(ctx, W, H, wall: 0xeaf3f8, floor: 0xe9d3ad, floorY: 0.08)
        let back = Self.backs[round % Self.backs.count]
        for (i, c) in cards.enumerated() {
            let r = frame(i), w = Double(r.width), h = Double(r.height)
            let inn = clamp((born - Double(i) * 0.07) / 0.3, 0, 1), out = doneT > 2.3 ? clamp(1 - (doneT - 2.3) / 0.4, 0, 1) : 1
            let hop = c.hop < 0.7 ? abs(sin(c.hop / 0.7 * TAU)) * (1 - c.hop / 0.7) * h * 0.16 : (c.matched ? abs(sin(clock.T * 3 + Double(i))) * h * 0.02 : 0)
            let wig = c.wig < 0.35 ? sin(c.wig * 40) * 0.05 * (1 - c.wig / 0.35) : sin(clock.T * 1.3 + Double(i) * 2) * 0.012
            let face = c.f > 0.5, sx = max(0.03, abs(cos(c.f * .pi))), lift = sin(c.f * .pi) * 0.08
            Backdrops.shadow(ctx, r.midX, r.maxY + 4, w * 0.42 * sx * inn)
            var g = ctx
            g.translateBy(x: r.midX, y: r.midY - hop); g.rotate(by: .radians(wig)); g.scaleBy(x: sx * inn * out * (1 + lift), y: inn * out * (1 + lift))
            let box = CGRect(x: -w / 2, y: -h / 2, width: w, height: h)
            g.volume(box) { l in
                l.fill(Path(roundedRect: box, cornerRadius: w * 0.14), with: .color(face ? Color(hex: 0xfbf6ea) : back))
                if face {
                    l.stroke(Path(roundedRect: box.insetBy(dx: w * 0.05, dy: w * 0.05), cornerRadius: w * 0.1), with: .color(c.matched ? .mustard : back.opacity(0.5)), lineWidth: w * 0.03)
                } else {   // 뒷면: 테두리와 별 하나
                    l.stroke(Path(roundedRect: box.insetBy(dx: w * 0.07, dy: w * 0.07), cornerRadius: w * 0.09), with: .color(.white.opacity(0.55)), lineWidth: w * 0.025)
                    Pen(g: l, k: w * 0.2).star(0, 0, 1, .white.opacity(0.85), sin(clock.T * 1.2 + Double(i)) * 0.2)
                }
            }
            if face { g.thing(c.kind, 0, h * 0.27, k: min(w * 0.27, h * 0.2), t: clock.T, a: c.hop < 0.7 ? c.hop / 0.7 : 0, on: true, shadow: false) }
        }
        sparks.draw(ctx)
    }
}

extension Play {
    static let memory = Play(id: "memory", name: "짝 찾기", hint: "카드를 뒤집어 같은 그림을 찾아요.", make: { MemoryPlay() }) { g, t in
        let f = abs(sin(t * 0.9))
        for (i, x) in [30.0, 70].enumerated() {
            var c = g; c.translateBy(x: x, y: 56); c.rotate(by: .radians(i == 0 ? -0.08 : 0.08)); c.scaleBy(x: i == 0 ? 1 : max(0.05, f), y: 1)
            let box = CGRect(x: -16, y: -24, width: 32, height: 48), up = i == 0 || f > 0.5
            c.fill(Path(roundedRect: box, cornerRadius: 6), with: .color(up && (i == 0 || t.truncatingRemainder(dividingBy: 7) < 3.5) ? .cream : .sky))
            if up && (i == 0 || t.truncatingRemainder(dividingBy: 7) < 3.5) { c.thing(.chick, 0, 14, k: 11, t: t, shadow: false) } else { Pen(g: c, k: 8).star(0, 0, 1, .white) }
        }
    }
}
