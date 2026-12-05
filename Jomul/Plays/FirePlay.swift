import SwiftUI

/// 소방서 — 창문마다 웃는 꼬마 불꽃이 앉은 집과 그 아래 소방차. 아무 데나 끌면 물줄기가 포물선으로 손가락까지 날아간다
/// (멀수록 세게). 물을 맞는 불꽃은 줄어들다 치익 꺼진다. 다 끄면 사다리 끝을 끌어 고양이 창문에 대 주고, 고양이가 내려온다.
final class FirePlay: ToyModel {
    private var clock = Clock(), sparks = Sparks()
    private var W = 0.0, H = 0.0
    private var u: Double { min(W, H) }
    private var flames = [Double](repeating: 0, count: 6), catWin = 0, wall = Color.cream, round = 0, started = false
    private var stage = 0, stageT = 0.0                         // 0 불 끄기, 1 사다리, 2 고양이 내려오는 중, 3 잔치
    private var aim: (id: Int, x: Double, y: Double)?, grab: Int?, ladderTop: CGPoint?
    private var hissT = 0.0, stepN = 0

    private var gy: Double { H * 0.8 }
    private var bx: Double { W * 0.42 }
    private var bw: Double { W * 0.5 }
    private var by: Double { H * 0.14 }
    private var bh: Double { gy - by }
    private var ww: Double { bw * 0.3 }
    private var wh: Double { bh * 0.17 }
    private func win(_ i: Int) -> CGPoint { CGPoint(x: bx + bw * (0.28 + 0.44 * Double(i % 2)), y: by + bh * (0.2 + 0.27 * Double(i / 2))) }
    private var k: Double { u * 0.15 }                           // 소방차 크기
    private var ex: Double { W * 0.2 }
    private var ey: Double { H * 0.95 }
    private var nozzle: CGPoint { CGPoint(x: ex + k * 0.3, y: ey - k * 1.45) }
    private var base: CGPoint { CGPoint(x: ex - k * 0.5, y: ey - k * 1.15) }
    private var top: CGPoint { ladderTop ?? CGPoint(x: Double(base.x) + k * 1.5, y: Double(base.y) - k * 0.25) }

    private func newRound() {
        catWin = Int.random(in: 0..<4)
        flames = [Double](repeating: 0, count: 6)
        for i in (0..<6).filter({ $0 != catWin }).shuffled().prefix(min(5, 3 + round / 2)) { flames[i] = 1 }
        wall = [Color.cream, Color(hex: 0xf3c9a8), Color(hex: 0xcfe3d6), Color(hex: 0xd9d3ee)][round % 4]
        stage = 0; ladderTop = nil; round += 1
    }

    /// 물줄기: 호스 끝에서 손가락까지 가는 포물선 위의 점들
    private func arc(_ x: Double, _ y: Double) -> [CGPoint] {
        let n = nozzle, dx = x - Double(n.x), dy = y - Double(n.y), g = u * 2.5
        let T = 0.45 + hypot(dx, dy) / (u * 2.2), vx = dx / T, vy = dy / T - g * T / 2
        return (0...16).map { let t = T * Double($0) / 16; return CGPoint(x: Double(n.x) + vx * t, y: Double(n.y) + vy * t + g * t * t / 2) }
    }

    func tick(_ date: Date, _ size: CGSize) {
        W = Double(size.width); H = Double(size.height)
        if !started { started = true; newRound() }
        let dt = clock.step(date); sparks.tick(dt)
        stageT += dt
        if let a = aim {
            hissT += dt; if hissT > 0.1 { hissT = 0; S.squish(0.22) }
            sparks.add(3, a.x + Double.random(in: -8...8), a.y, vx: Double.random(in: -110...110), vy: Double.random(in: -200...(-60)), life: 0.5, c: .sky, size: 0.8)
            for i in 0..<6 where flames[i] > 0 && hypot(a.x - Double(win(i).x), a.y - Double(win(i).y)) < max(42, min(ww, wh) * 0.75) {
                flames[i] -= dt * 0.55
                if Double.random(in: 0...1) < dt * 10 { sparks.add(6, Double(win(i).x), Double(win(i).y) - wh * 0.2, vy: -70, life: 0.9) }
                if flames[i] <= 0 {     // 치익, 꺼졌다
                    flames[i] = 0; S.splash(0.55); Cheer.good(i)
                    for _ in 0..<5 { sparks.add(6, Double(win(i).x) + Double.random(in: -12...12), Double(win(i).y), vy: -90, life: 1.2, size: 1.3) }
                    if flames.allSatisfy({ $0 == 0 }) { stage = 1; stageT = 0; S.mew() }
                }
            }
        }
        if stage == 2 {
            if Int(stageT * 5) != stepN { stepN = Int(stageT * 5); S.wood(PENTA[max(0, 9 - stepN)], 0.4) }
            if stageT > 2 { stage = 3; stageT = 0; Cheer.win(&sparks, ex, ey - k * 1.6); sparks.hearts(ex, ey - k * 2); S.mew() }
        } else if stage == 3, stageT > 2.7 { newRound() }
    }

    // MARK: 그리기

    private func drawFlame(_ ctx: GraphicsContext, _ x: Double, _ y: Double, _ s: Double, _ ph: Double) {
        let d = ctx.pen(x, y, k: s), f = sin(clock.T * 9 + ph) * 0.12
        d.p([(-0.72, 0.15), (-0.5, -0.5), (f * 2, -1.35 + f), (0.5, -0.5), (0.72, 0.15)], Color(hex: 0xf28a3a)); d.e(0, 0.15, 0.72, 0.6, Color(hex: 0xf28a3a))
        d.p([(-0.4, 0.3), (-0.25, -0.2), (f, -0.7), (0.25, -0.2), (0.4, 0.3)], .mustard); d.e(0, 0.3, 0.4, 0.34, .mustard)
        d.eyes(0, 0.05, 0.24, 0.085); d.smile(0, 0.28, 0.14); d.blush(0, 0.24, 0.42)
    }

    private func drawCat(_ ctx: GraphicsContext, _ x: Double, _ y: Double, _ s: Double, body: Bool) {
        let d = ctx.pen(x, y, k: s), fur = Color(hex: 0xf0a85a)
        if body { d.e(0, 0.35, 0.42, 0.5, fur); d.l([(0.35, 0.6), (0.75, 0.3 + sin(clock.T * 5) * 0.15)], fur, 0.14) }
        for sg in [-1.0, 1.0] { d.p([(sg * 0.5, -0.6), (sg * 0.46, -1.08), (sg * 0.12, -0.84)], fur) }
        d.e(0, -0.5, 0.56, 0.46, fur); d.e(0, -0.36, 0.2, 0.14, .cream)
        d.eyes(0, -0.56, 0.24, 0.08); d.e(0, -0.42, 0.05, 0.04, Color(hex: 0xe9867a)); d.blush(0, -0.38, 0.4)
        if !body { for sg in [-1.0, 1.0] { d.e(sg * 0.3, 0, 0.14, 0.1, fur) } }
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        Backdrops.outdoor(ctx, W, H, hz: 0.78)
        // 집
        ctx.volume(CGRect(x: bx, y: by, width: bw, height: bh)) { l in
            l.fill(Path(roundedRect: CGRect(x: bx, y: by, width: bw, height: bh + 8), cornerRadius: 8), with: .color(wall))
            l.fill(Path(roundedRect: CGRect(x: bx - 8, y: by - 8, width: bw + 16, height: 18), cornerRadius: 6), with: .color(.coral))
        }
        for i in 0..<6 {
            let c = win(i), x = Double(c.x), y = Double(c.y), r = CGRect(x: x - ww / 2, y: y - wh / 2, width: ww, height: wh)
            ctx.fill(Path(roundedRect: r.insetBy(dx: -4, dy: -4), cornerRadius: 8), with: .color(.white))
            ctx.fill(Path(roundedRect: r, cornerRadius: 5), with: .color(Color(hex: flames[i] > 0 ? 0xffe3b0 : 0x8fb4d6)))
            var g = ctx
            g.clip(to: Path(roundedRect: r, cornerRadius: 5))
            let m = min(ww, wh)
            if flames[i] > 0 { drawFlame(g, x, y + wh * 0.28 + sin(clock.T * 4 + Double(i)) * 2, m * 0.42 * (0.4 + 0.6 * flames[i]), Double(i)) }
            if i == catWin, stage < 2 { drawCat(g, x, y + wh * 0.5 - m * 0.08 - abs(sin(clock.T * (stage == 1 ? 6 : 2))) * m * 0.06, m * 0.5, body: false) }
            ctx.fill(Path(roundedRect: CGRect(x: x - ww / 2 - 7, y: y + wh / 2, width: ww + 14, height: 7), cornerRadius: 3), with: .color(.white))
        }
        // 물줄기
        if let a = aim {
            var p = Path(); p.addLines(arc(a.x, a.y))
            ctx.stroke(p, with: .color(.sky), style: StrokeStyle(lineWidth: u * 0.032, lineCap: .round, lineJoin: .round))
            ctx.stroke(p, with: .color(.white.opacity(0.7)), style: StrokeStyle(lineWidth: u * 0.012, lineCap: .round, dash: [10, 14], dashPhase: -clock.T * 260))
        }
        // 소방차
        ctx.volume(CGRect(x: ex - k * 1.3, y: ey - k * 1.5, width: k * 2.6, height: k * 1.5)) { l in
            let d = l.pen(ex, ey + sin(clock.T * 10) * (aim != nil ? 1 : 0.3), k: k)
            d.r(-1.2, -1.0, 2.4, 0.75, 0.1, .coral); d.r(0.45, -1.3, 0.75, 0.5, 0.12, .coral); d.r(0.6, -1.2, 0.5, 0.3, 0.06, Color(hex: 0xd3ecf5))
            d.r(-1.2, -0.62, 2.4, 0.1, 0, .cream); d.e(1.16, -0.5, 0.06, 0.09, .mustard)
            d.r(0.72, -1.42, 0.2, 0.14, 0.05, clock.T.truncatingRemainder(dividingBy: 0.6) < 0.3 ? .sky : .mustard)
            for x in [-0.7, 0.7] { d.e(x, -0.26, 0.27, 0.27, .ink); d.e(x, -0.26, 0.12, 0.12, Color(hex: 0x9aa3ab)) }
            d.l([(0.1, -1.0), (0.3, -1.45)], .ink, 0.12); d.e(0.3, -1.45, 0.1, 0.1, .mustard)
        }
        // 사다리
        let b = base, t = top, len = hypot(Double(t.x - b.x), Double(t.y - b.y)), ang = atan2(Double(t.y - b.y), Double(t.x - b.x))
        var lg = ctx
        lg.translateBy(x: b.x, y: b.y); lg.rotate(by: .radians(ang))
        for s in [-1.0, 1.0] { lg.fill(Path(roundedRect: CGRect(x: 0, y: s * k * 0.15 - 3, width: len, height: 6), cornerRadius: 3), with: .color(Color(hex: 0x9aa3ab))) }
        for j in 0...Int(len / (k * 0.3)) { lg.fill(Path(CGRect(x: Double(j) * k * 0.3 + 4, y: -k * 0.15, width: 4, height: k * 0.3)), with: .color(Color(hex: 0x9aa3ab))) }
        if stage == 1 {     // 끌 수 있는 사다리 끝
            let r = max(22, k * 0.3) * (1 + sin(clock.T * 5) * 0.12)
            ctx.fill(ellipsePath(Double(t.x), Double(t.y), r, r), with: .color(.mustard)); ctx.fill(ellipsePath(Double(t.x), Double(t.y), r * 0.45, r * 0.45), with: .color(.white))
        }
        // 내려오는 고양이
        let cs = min(ww, wh) * 0.5
        if stage == 2 {
            let f = min(1, stageT / 2)
            drawCat(ctx, Double(t.x) + Double(b.x - t.x) * f, Double(t.y) + Double(b.y - t.y) * f - cs * 0.5 - abs(sin(stageT * 15)) * 4, cs, body: true)
        } else if stage == 3 { drawCat(ctx, ex - k * 0.4, ey - k * 1.0 - cs * 0.85 - abs(sin(stageT * 7)) * exp(-stageT) * k * 0.4, cs, body: true) }
        sparks.draw(ctx)
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        let x = Double(p.x), y = Double(p.y)
        switch phase {
        case .began:
            if stage == 1, grab == nil, hypot(x - Double(top.x), y - Double(top.y)) < max(60, k) { grab = id; S.click(true); Haptic.buzz(6); return }
            if stage >= 2 { S.pop(); sparks.hearts(x, y, n: 1); return }
            if aim == nil { aim = (id, x, y); S.splash(0.4); Haptic.buzz(5) } else { S.pop() }
        case .moved:
            if aim?.id == id { aim = (id, x, y) }
            guard grab == id, stage == 1 else { return }
            let b = base, c = win(catWin)
            var q = CGPoint(x: x, y: y - 24)
            let d = hypot(Double(q.x - b.x), Double(q.y - b.y))
            if d < k { q = CGPoint(x: Double(b.x) + (Double(q.x - b.x)) / max(1, d) * k, y: Double(b.y) + (Double(q.y - b.y)) / max(1, d) * k) }
            if Int(d / (k * 0.3)) != Int(hypot(Double(top.x - b.x), Double(top.y - b.y)) / (k * 0.3)) { S.tick(Int(d / (k * 0.3)) % 8) }     // 사다리 칸이 드르륵
            ladderTop = q
            if hypot(Double(q.x - c.x), Double(q.y - c.y)) < max(54, ww * 0.6) {      // 창문에 닿았다
                ladderTop = CGPoint(x: Double(c.x), y: Double(c.y) + wh * 0.5); grab = nil
                stage = 2; stageT = 0; stepN = 0; S.thock(); S.mew(); Haptic.buzz(10)
            }
        case .ended:
            if aim?.id == id { aim = nil }
            if grab == id { grab = nil }
        }
    }
}

extension Play {
    static let fire = Play(id: "fire", name: "소방서", hint: "물줄기로 불을 끄고 사다리로 고양이를 구해요.", make: { FirePlay() }) { g, t in
        let d = g.pen(34, 86, k: 20)
        d.r(-1.2, -1.0, 2.4, 0.75, 0.1, .coral); d.r(0.45, -1.3, 0.75, 0.5, 0.12, .coral); d.r(0.6, -1.2, 0.5, 0.3, 0.06, Color(hex: 0xd3ecf5))
        for x in [-0.7, 0.7] { d.e(x, -0.26, 0.27, 0.27, .ink) }
        d.l([(0.3, -1.4), (1.2, -2.6), (2.1, -2.7), (2.6, -2.2)], .sky, 0.16)
        let f = g.pen(86, 44 + sin(t * 6) * 1.5, k: 11)
        f.p([(-0.72, 0.15), (-0.5, -0.5), (sin(t * 8) * 0.2, -1.35), (0.5, -0.5), (0.72, 0.15)], Color(hex: 0xf28a3a)); f.e(0, 0.15, 0.72, 0.6, Color(hex: 0xf28a3a))
        f.e(0, 0.3, 0.4, 0.34, .mustard); f.eyes(0, 0.05, 0.24, 0.1)
    }
}
