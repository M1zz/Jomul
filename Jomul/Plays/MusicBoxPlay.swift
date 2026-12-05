import SwiftUI

/// 오르골: 여덟 박 × 다섯 음의 원통. 칸을 누르면 핀이 꽂히거나 빠지고(밀면 이어서 꽂힌다), 바늘이 쉬지 않고 지나가며 핀마다 빗살을 튕긴다.
/// 옆의 손잡이를 누르면 빠르기가 세 가지로 바뀌고, 빗자루 단추는 핀을 모두 쓸어 낸다. 위에서는 발레리나가 빙글빙글 돈다.
final class MusicBoxPlay: ToyModel {
    private static let tints: [UInt32] = [0xe8604a, 0xf5c93a, 0x4fb8a0, 0x4fa3dc, 0x9a7fd0]
    private static let speeds = [2.0, 3.2, 4.8]    // 1초에 지나가는 박
    private var clock = Clock(), sparks = Sparks()
    private var W = 0.0, H = 0.0
    private var u: Double { min(W, H) }
    private var tall: Bool { H > W }
    private var pins = [Bool](repeating: false, count: 40), hitT = [Double](repeating: 9, count: 40)
    private var flick = [Double](repeating: 9, count: 5)
    private var ph = 0.0, speed = 0, crankA = 0.0, spin = 0.0, crankT = 9.0, broomT = 9.0
    private var fingers: [Int: (on: Bool, cell: Int)] = [:]
    // 자리: 원통(칸), 옆 단추들
    private var G: CGRect { tall ? CGRect(x: W * 0.08, y: H * 0.3, width: W * 0.7, height: H * 0.54) : CGRect(x: W * 0.1, y: H * 0.3, width: W * 0.62, height: H * 0.62) }
    private var cw: Double { G.width / (tall ? 5 : 8) }
    private var ch: Double { G.height / (tall ? 8 : 5) }
    private var side: Double { W * 0.885 }
    private var broom: (y: Double, r: Double) { (H * 0.36, max(26, u * 0.07)) }
    private var crank: (y: Double, r: Double) { (H * 0.62, min(u * 0.09, W * 0.08)) }

    init() {
        for s in 0..<8 where s % 2 == 0 || Int.random(in: 0..<3) == 0 { pins[s * 5 + Int.random(in: 0..<5)] = true }   // 처음부터 노래가 흐르게
    }
    private func center(_ s: Int, _ p: Int) -> CGPoint {
        tall ? CGPoint(x: G.minX + (Double(p) + 0.5) * cw, y: G.minY + (Double(s) + 0.5) * ch)
             : CGPoint(x: G.minX + (Double(s) + 0.5) * cw, y: G.minY + (Double(4 - p) + 0.5) * ch)
    }
    private func cell(_ pt: CGPoint) -> Int? {
        guard G.insetBy(dx: -8, dy: -8).contains(pt) else { return nil }
        let a = Int((pt.x - G.minX) / cw), b = Int((pt.y - G.minY) / ch)
        let s = clamp(tall ? b : a, 0, 7), p = clamp(tall ? a : 4 - b, 0, 4)
        return s * 5 + p
    }

    func tick(_ date: Date, _ size: CGSize) {
        W = size.width; H = size.height
        let dt = clock.step(date); sparks.tick(dt); crankT += dt; broomT += dt
        for i in 0..<40 { hitT[i] += dt }
        for i in 0..<5 { flick[i] += dt }
        let v = Self.speeds[speed], before = ph
        ph += dt * v; crankA += dt * v * 1.6; spin += dt * v * (pins.contains(true) ? 1.1 : 0.25)
        for s in 0..<8 where before < Double(s) + 0.5 && ph >= Double(s) + 0.5 {
            for p in 0..<5 where pins[s * 5 + p] { S.glass(PENTA[p] * 2, 0.6); hitT[s * 5 + p] = 0; flick[p] = 0 }
        }
        if ph >= 8 { ph -= 8 }
    }

    private func set(_ c: Int, _ on: Bool) {
        pins[c] = on; Haptic.buzz(4)
        if on { S.glass(PENTA[c % 5] * 2, 0.6); hitT[c] = 0 } else { S.thock() }
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        switch phase {
        case .began:
            if hypot(p.x - side, p.y - broom.y) < broom.r * 1.3 {          // 빗자루: 모두 쓸어 내기
                broomT = 0; S.crunch(0.4); Haptic.buzz(7)
                for c in 0..<40 where pins[c] { let q = center(c / 5, c % 5); sparks.add(0, q.x, q.y, vx: Double.random(in: -120...120), vy: -180, c: Color(hex: Self.tints[c % 5])) }
                pins = [Bool](repeating: false, count: 40)
            } else if hypot(p.x - side, p.y - crank.y) < crank.r * 1.4 {   // 손잡이: 빠르기
                speed = (speed + 1) % 3; crankT = 0; S.click(true); Haptic.buzz(7)
                for j in 0...speed { DispatchQueue.main.asyncAfter(deadline: .now() + Double(j) * 0.09) { S.tick(j * 2) } }
            } else if let c = cell(p) { let on = !pins[c]; fingers[id] = (on, c); set(c, on) }
            else { S.tick(Int.random(in: 0..<6)); spin += 1.5 }
        case .moved:
            guard let f = fingers[id], let c = cell(p), c != f.cell else { return }
            fingers[id] = (f.on, c)
            if pins[c] != f.on { set(c, f.on) }
        case .ended: fingers[id] = nil
        }
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        let T = clock.T, g = G, comb = u * 0.08, m = min(cw, ch)
        Backdrops.room(ctx, W, H, wall: 0xf7e9ec, floor: 0xe9d3ad, floorY: 0.9)
        let box = CGRect(x: g.minX - 14, y: g.minY - 14, width: g.width + 28 + (tall ? 0 : comb), height: g.height + 28 + (tall ? comb : 0))
        ctx.volume(box) { l in Backdrops.tray(l, box, radius: 18) }
        ctx.fill(Path(roundedRect: g, cornerRadius: 10), with: .color(Color(hex: 0xf6e7b4)))
        for s in 0..<8 where s % 2 == 1 {
            let r = tall ? CGRect(x: g.minX, y: g.minY + Double(s) * ch, width: g.width, height: ch) : CGRect(x: g.minX + Double(s) * cw, y: g.minY, width: cw, height: g.height)
            ctx.fill(Path(r), with: .color(Color(hex: 0xe6cf8a, opacity: 0.45)))
        }
        // 핀
        for c in 0..<40 {
            let q = center(c / 5, c % 5)
            if pins[c] {
                let r = m * 0.3 * (1 + 0.45 * max(0, 1 - hitT[c] * 5))
                ctx.fill(ellipsePath(q.x, q.y + 2, r, r), with: .color(.black.opacity(0.15)))
                ctx.fill(ellipsePath(q.x, q.y, r, r), with: .color(Color(hex: Self.tints[c % 5])))
                ctx.fill(ellipsePath(q.x - r * 0.3, q.y - r * 0.3, r * 0.25, r * 0.25), with: .color(.white.opacity(0.6)))
            } else { ctx.fill(ellipsePath(q.x, q.y, 4.5, 4.5), with: .color(Color.walnut.opacity(0.28))) }
        }
        // 빗살(음마다 하나)과 바늘
        for p in 0..<5 {
            let q = center(7, p), k = sin(flick[p] * 60) * 5 * max(0, 1 - flick[p] * 4)
            let r = tall ? CGRect(x: q.x - cw * 0.32, y: g.maxY + 8 + k, width: cw * 0.64, height: comb - 4) : CGRect(x: g.maxX + 8 + k, y: q.y - ch * 0.32, width: comb - 4, height: ch * 0.64)
            ctx.fill(Path(roundedRect: r, cornerRadius: 6), with: .color(Color(hex: flick[p] < 0.15 ? 0xffffff : 0xcfd6da)))
            ctx.fill(ellipsePath(r.midX, r.midY, 4, 4), with: .color(Color(hex: Self.tints[p])))
        }
        var head = Path()
        if tall { let y = g.minY + ph * ch; head.move(to: CGPoint(x: g.minX - 6, y: y)); head.addLine(to: CGPoint(x: g.maxX + 6, y: y)) }
        else { let x = g.minX + ph * cw; head.move(to: CGPoint(x: x, y: g.minY - 6)); head.addLine(to: CGPoint(x: x, y: g.maxY + 6)) }
        ctx.stroke(head, with: .color(.coral), style: StrokeStyle(lineWidth: 5, lineCap: .round))
        // 발레리나: 옆으로 납작해졌다 펴지며 도는 것처럼 보인다
        var b = ctx; b.translateBy(x: g.midX, y: g.minY - 14); b.scaleBy(x: cos(spin), y: 1)
        let d = Pen(g: b, k: u * 0.06)
        d.r(-0.5, -0.12, 1.0, 0.14, 0.06, .beech)
        d.l([(0, -0.1), (0, -1.0)], Color(hex: 0xf2c9a8), 0.1); d.l([(0, -0.9), (0.45, -0.55)], Color(hex: 0xf2c9a8), 0.1)
        d.e(0, -1.0, 0.6, 0.2, .coral); d.r(-0.17, -1.6, 0.34, 0.6, 0.12, Color(hex: 0xf0b8c4))
        d.l([(-0.15, -1.5), (-0.5, -2.05)], Color(hex: 0xf2c9a8), 0.09); d.l([(0.15, -1.5), (0.5, -2.05)], Color(hex: 0xf2c9a8), 0.09)
        d.e(0, -1.85, 0.24, 0.24, Color(hex: 0xf2c9a8)); d.e(0, -2.08, 0.13, 0.11, .walnut); d.eyes(0, -1.85, 0.1, 0.04)
        // 빗자루 단추
        let br = broom, bs = 1 + 0.15 * sin(.pi * min(1, broomT / 0.3))
        ctx.volume(CGRect(x: side - br.r, y: br.y - br.r, width: br.r * 2, height: br.r * 2)) { l in
            let d = l.pen(side, br.y, k: br.r * bs)
            d.e(0, 0.08, 1, 1, Color(hex: 0xb58a58)); d.e(0, 0, 1, 1, .maple)
            let s = d.turned(0, 0, 0.6 + sin(broomT * 25) * 0.3 * max(0, 1 - broomT * 2))
            s.r(-0.05, -0.75, 0.1, 0.9, 0.05, .walnut); s.p([(-0.28, 0.1), (0.28, 0.1), (0.42, 0.7), (-0.42, 0.7)], .mustard); s.r(-0.3, 0.05, 0.6, 0.14, 0.05, .coral)
        }
        // 손잡이(돌아가는 크랭크)와 빠르기 점
        let cr = crank, cs = 1 + 0.12 * sin(.pi * min(1, crankT / 0.3))
        ctx.volume(CGRect(x: side - cr.r * 1.3, y: cr.y - cr.r * 1.3, width: cr.r * 2.6, height: cr.r * 2.6)) { l in
            let d = l.pen(side, cr.y, k: cr.r * cs)
            d.e(0, 0, 1, 1, .beech); d.e(0, 0, 0.8, 0.8, .maple)
            let a = d.turned(0, 0, crankA)
            a.r(-0.1, -0.85, 0.2, 0.95, 0.1, .walnut); a.e(0, -0.85, 0.24, 0.24, .coral); d.e(0, 0, 0.16, 0.16, .walnut)
        }
        for j in 0..<3 { ctx.fill(ellipsePath(side + (Double(j) - 1) * 14, cr.y + cr.r + 16 + (j <= speed ? sin(T * 4 + Double(j)) * 1.5 : 0), 5, 5), with: .color(j <= speed ? Color.coral : Color.walnut.opacity(0.25))) }
        sparks.draw(ctx)
    }
}

extension Play {
    static let musicbox = Play(id: "musicbox", name: "오르골", hint: "칸을 눌러 핀을 꽂으면 노래가 돼요.", make: { MusicBoxPlay() }) { g, t in
        let d = g.pen(46, 86, k: 10)
        d.r(-3.4, -4.2, 6.8, 4.2, 0.5, .maple); d.r(-2.9, -3.7, 5.8, 3.2, 0.3, Color(hex: 0xf6e7b4))
        for (i, q) in [(0, 2), (1, 0), (2, 1), (3, 2), (4, 0)].enumerated() { d.e(-2.3 + Double(q.0) * 1.15, -3.1 + Double(q.1) * 1.0, 0.36, 0.36, [Color.coral, .mustard, .sage, .sky, .plum][i]) }
        let x = -2.9 + (t * 2).truncatingRemainder(dividingBy: 5.8)
        d.l([(x, -3.9), (x, -0.3)], .coral, 0.2)
        let c = d.turned(4.2, -2.1, t * 3); d.e(4.2, -2.1, 0.5, 0.5, .beech); c.r(-0.1, -1.0, 0.2, 1.0, 0.1, .walnut); c.e(0, -1.0, 0.3, 0.3, .coral)
    }
}
