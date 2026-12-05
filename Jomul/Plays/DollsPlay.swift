import SwiftUI

/// 인형 속 인형: 큰 인형을 누르면 뽁 열리고 안에서 더 작은 인형이 나온다(다섯 개).
/// 다 나오면 흩어져 선 인형을 끌어 키 순서로 줄 세운다. 줄이 맞으면 올라가는 음계를 부르고 다시 서로의 안으로 쏙 들어간다.
final class DollsPlay: ToyModel {
    private struct Doll { var x = 0.0, y = 0.0; var slot = 0; var lid = 0.0; var hop = 9.0; var out = false }
    private static let paints: [Color] = [.coral, .sky, .mustard, .sage, .plum, Color(hex: 0xf28a3a), Color(hex: 0xe98fb0)]
    private static let scale = [1.0, 0.85, 0.7, 0.56, 0.44]

    private var clock = Clock(), sparks = Sparks()
    private var W = 0.0, H = 0.0
    private var base: Double { min(H * 0.36, W * 0.29) }     // 가장 큰 인형의 키
    private var floorY: Double { H * 0.74 }
    private var dolls = [Doll](repeating: Doll(), count: 5)
    private var held: [Int: Int] = [:]                       // 손가락 → 인형
    private var phase = 0                                    // 0 열기, 1 줄 세우기, 2 노래하고 들어가기
    private var current = 0, openT = -1.0, pt = 0.0, sung = 0, won = false, hue = 0

    private func hgt(_ i: Int) -> Double { base * Self.scale[i] }
    private func slotX(_ s: Int) -> Double { W * (0.14 + 0.18 * Double(s)) }
    private func note(_ i: Int) -> Double { PENTA[i * 2] }

    private func newRound() {
        let spots = [0, 1, 3, 4].shuffled()                  // 막내는 늘 가운데에 남으므로 처음부터 줄이 맞을 수는 없다
        for i in 0..<5 { dolls[i] = Doll(x: W / 2, y: floorY, slot: i < 4 ? spots[i] : 2) }
        phase = 0; current = 0; openT = -1; pt = 0; sung = 0; won = false; held = [:]
    }

    func tick(_ date: Date, _ size: CGSize) {
        let fresh = W != size.width || H != size.height
        W = size.width; H = size.height
        let dt = clock.step(date); sparks.tick(dt)
        if fresh { newRound() }
        if openT >= 0 {
            openT += dt
            if openT > 0.5 {                                 // 뚜껑이 열린 채 옆으로 비켜서고, 속 인형이 주인공이 된다
                dolls[current].out = true; current += 1; openT = -1
                dolls[current].hop = 0; S.wood(note(current), 0.6)
                if current == 4 { phase = 1; dolls[4].out = true }
            }
        }
        if phase == 2 {
            pt += dt
            if sung < 5, pt > 0.3 + 0.28 * Double(sung) { dolls[sung].hop = 0; S.glass(note(sung), 0.7); sparks.add(5, dolls[sung].x, floorY - hgt(sung), vy: -70); sung += 1 }
            if pt > 2.7, !won { won = true; S.thock(); Cheer.win(&sparks, W / 2, floorY - base * 0.6) }
            if pt > 5.3 { hue += 1; newRound(); S.pop() }
        }
        let nesting = phase == 2 && pt > 2.0
        for i in 0..<5 {
            var d = dolls[i]
            d.hop += dt
            let opening = (i == current && openT >= 0) || (i == 0 && nesting && pt < 2.6)
            d.lid += ((opening ? 1 : 0) - d.lid) * min(1, dt * 12)
            if !held.values.contains(i) {
                let tx = d.out && !nesting ? slotX(d.slot) : W / 2
                d.x += (tx - d.x) * min(1, dt * 8); d.y += (floorY - d.y) * min(1, dt * 12)
            }
            dolls[i] = d
        }
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        Backdrops.room(ctx, W, H, wall: 0xf3ead9, floor: 0xd9b98c, floorY: 0.62)
        ctx.fill(ellipsePath(W / 2, floorY + base * 0.04, W * 0.46, base * 0.24), with: .color(Color(hex: 0xc9644f, opacity: 0.35)))   // 깔개
        if phase == 0 {
            for i in 0..<current { drawDoll(ctx, i) }
            if openT >= 0, current < 4 { drawDoll(ctx, current + 1) }
            drawDoll(ctx, current)
        } else {
            for i in (0..<5).reversed() where !held.values.contains(i) { drawDoll(ctx, i) }
            for i in held.values.sorted() { drawDoll(ctx, i) }
        }
        sparks.draw(ctx)
    }

    private func drawDoll(_ ctx: GraphicsContext, _ i: Int) {
        let d = dolls[i], h = hgt(i)
        let hop = d.hop < 0.4 ? sin(d.hop / 0.4 * .pi) * h * 0.16 : 0
        Backdrops.shadow(ctx, d.x, floorY + h * 0.02, h * 0.3)
        var g = ctx
        g.translateBy(x: d.x, y: d.y - hop)
        g.rotate(by: .radians(sin(clock.T * 1.6 + Double(i) * 1.3) * 0.03))
        let c = Self.paints[(i + hue) % Self.paints.count], trim = Self.paints[(i + hue + 2) % Self.paints.count]
        func paint(_ l: GraphicsContext) {
            let p = Pen(g: l, k: h)
            p.e(0, -0.36, 0.3, 0.36, c); p.e(0, -0.74, 0.22, 0.22, c)
            p.e(0, -0.27, 0.17, 0.2, .cream); p.e(0, -0.27, 0.06, 0.06, trim)
            p.e(0, -0.73, 0.16, 0.16, Color(hex: 0xfbe6cc))
            p.l([(-0.275, -0.5), (0.275, -0.5)], .black.opacity(0.16), 0.012)
            let f = l.pen(0, -0.73 * h, k: h * 0.3)
            f.eyes(0, -0.06, 0.2); f.smile(0, 0.12, 0.12); f.blush(0, 0.1, 0.36)
        }
        g.volume(CGRect(x: -h * 0.3, y: -h, width: h * 0.6, height: h)) { l in
            if d.lid < 0.01 { paint(l); return }
            var low = l                                      // 아래 반쪽
            low.clip(to: Path(CGRect(x: -h, y: -h * 0.5, width: h * 2, height: h)))
            paint(low)
            var top = l                                      // 들린 뚜껑
            top.translateBy(x: 0, y: -d.lid * h * 0.52)
            top.rotate(by: .radians(d.lid * 0.12))
            top.clip(to: Path(CGRect(x: -h, y: -h * 1.5, width: h * 2, height: h)))
            paint(top)
        }
    }

    /// (p)에 서 있는 인형: 밖에 나와 있는 것 가운데 가장 가까운 것
    private func dollAt(_ p: CGPoint) -> Int? {
        guard p.y > floorY - base * 1.3, p.y < floorY + 50 else { return nil }
        let near = (0..<5).filter { dolls[$0].out && abs(dolls[$0].x - p.x) < max(30, hgt($0) * 0.32 + 8) }
        return near.min { abs(dolls[$0].x - p.x) < abs(dolls[$1].x - p.x) }
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        guard W > 0 else { return }
        switch phase {
        case .began:
            if self.phase == 0 {
                let onMe = abs(p.x - W / 2) < max(34, hgt(current) * 0.42) && p.y > floorY - hgt(current) * 1.25 && p.y < floorY + 50
                if onMe, openT < 0, current < 4 { openT = 0; S.pop(); Haptic.buzz(8); sparks.burst(W / 2, floorY - hgt(current) * 0.5, n: 8, speed: 170) }
                else if !onMe, let i = dollAt(p) { dolls[i].hop = 0; S.wood(note(i), 0.6); Haptic.buzz(4) }
                else { dolls[current].hop = 0; S.tick(current) }       // 딴 데를 눌러도 인형이 여기라고 폴짝
            } else if self.phase == 1, let i = dollAt(p), !held.values.contains(i) {
                held[id] = i; dolls[i].hop = 0; S.wood(note(i), 0.6); Haptic.buzz(5)
            } else {
                let i = (0..<5).min { abs(dolls[$0].x - p.x) < abs(dolls[$1].x - p.x) } ?? 0
                dolls[i].hop = 0; S.tick(i)
            }
        case .moved:
            guard let i = held[id] else { return }
            dolls[i].x = clamp(p.x, W * 0.06, W * 0.94); dolls[i].y = min(floorY, p.y - 8)   // 인형은 손가락 위에 선다
        case .ended:
            guard let i = held.removeValue(forKey: id) else { return }
            let s = (0..<5).min { abs(slotX($0) - dolls[i].x) < abs(slotX($1) - dolls[i].x) } ?? dolls[i].slot
            if let j = dolls.firstIndex(where: { $0.slot == s }), j != i { dolls[j].slot = dolls[i].slot; dolls[j].hop = 0 }
            dolls[i].slot = s
            S.thock(); Haptic.buzz(5)
            let asc = (0..<5).allSatisfy { dolls[$0].slot == $0 }, desc = (0..<5).allSatisfy { dolls[$0].slot == 4 - $0 }
            if (asc || desc), held.isEmpty { self.phase = 2; pt = 0; sung = 0; won = false }
        }
    }
}

extension Play {
    static let dolls = Play(id: "dolls", name: "인형 속 인형", hint: "인형을 열고 키 순서로 줄 세워요.", make: { DollsPlay() }) { g, t in
        for (x, k, c) in [(36.0, 44.0, Color.coral), (68.0, 28.0, Color.sky)] {
            let d = g.pen(x, 86 - (k < 30 ? abs(sin(t * 2.5)) * 5 : 0), k: k)
            d.e(0, -0.36, 0.3, 0.36, c); d.e(0, -0.74, 0.22, 0.22, c); d.e(0, -0.73, 0.16, 0.16, .cream)
            d.e(-0.06, -0.75, 0.025, 0.03, .ink); d.e(0.06, -0.75, 0.025, 0.03, .ink)
        }
    }
}
