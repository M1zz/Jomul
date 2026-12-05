import SwiftUI

/// 별자리 잇기: 밤하늘에 별 다섯여섯 개와 흐린 점선 그림이 있다. 별에서 별로 손가락을 끌면(또는 이웃한 별을 차례로 톡톡)
/// 빛나는 줄이 남고 음이 하나씩 올라간다. 순서는 아무래도 좋다. 줄을 다 이으면 별자리가 진짜 그림으로 살아나 둥실 떠나고, 새 별자리가 뜬다.
final class StarsPlay: ToyModel {
    private struct Shape { let kind: K?; let pts: [(Double, Double)]; let edges: [(Int, Int)] }
    private static let shapes: [Shape] = [
        Shape(kind: .house, pts: [(-0.7, 0.8), (0.7, 0.8), (0.7, -0.1), (0, -0.85), (-0.7, -0.1)], edges: [(0, 1), (1, 2), (2, 3), (3, 4), (4, 0), (4, 2)]),
        Shape(kind: .boat, pts: [(-0.9, 0.25), (0.9, 0.25), (0.5, 0.8), (-0.5, 0.8), (0, -0.9), (0, 0.25)], edges: [(0, 5), (5, 1), (1, 2), (2, 3), (3, 0), (5, 4), (4, 1)]),
        Shape(kind: .fish, pts: [(-0.9, 0), (-0.2, -0.55), (-0.2, 0.55), (0.45, 0), (0.9, -0.5), (0.9, 0.5)], edges: [(0, 1), (1, 3), (3, 2), (2, 0), (3, 4), (4, 5), (5, 3)]),
        Shape(kind: nil, pts: [(0, -0.35), (-0.45, -0.8), (-0.9, -0.25), (0, 0.85), (0.9, -0.25), (0.45, -0.8)], edges: [(0, 1), (1, 2), (2, 3), (3, 4), (4, 5), (5, 0)]),
        Shape(kind: .kite, pts: [(0, -0.9), (0.6, -0.2), (0, 0.45), (-0.6, -0.2), (0.3, 0.95)], edges: [(0, 1), (1, 2), (2, 3), (3, 0), (0, 2), (2, 4)]),
        Shape(kind: .star, pts: (0..<5).map { (cos(Double($0) * TAU / 5 - .pi / 2) * 0.9, sin(Double($0) * TAU / 5 - .pi / 2) * 0.9) }, edges: [(0, 2), (2, 4), (4, 1), (1, 3), (3, 0)]),
        Shape(kind: .pine, pts: [(0, -0.9), (-0.7, 0.35), (0.7, 0.35), (0, 0.35), (0, 0.9)], edges: [(0, 1), (1, 3), (3, 2), (2, 0), (3, 4)]),
    ]
    private var clock = Clock(), sparks = Sparks()
    private var W = 0.0, H = 0.0
    private var u: Double { min(W, H) }
    private var s: Double { min(u * 0.36, H * 0.34) }
    private var hit: Double { max(44, u * 0.1) }
    private var order = Array(StarsPlay.shapes.indices).shuffled(), round = 0
    private var shape = StarsPlay.shapes[0]
    private var done: [Bool] = [], pulse: [Double] = []
    private var hold: [Int: Int] = [:], finger: [Int: CGPoint] = [:], lastTap: Int?
    private var doneT = -1.0, born = 0.0

    init() { newRound() }
    private func newRound() {
        shape = Self.shapes[order[round % order.count]]
        done = Array(repeating: false, count: shape.edges.count); pulse = Array(repeating: 9, count: shape.pts.count)
        hold = [:]; finger = [:]; lastTap = nil; doneT = -1; born = 0
    }
    private func pos(_ i: Int) -> CGPoint { CGPoint(x: W / 2 + shape.pts[i].0 * s, y: H * 0.53 + shape.pts[i].1 * s) }
    private func star(at p: CGPoint) -> Int? {
        let near = shape.pts.indices.min { hypot(pos($0).x - p.x, pos($0).y - p.y) < hypot(pos($1).x - p.x, pos($1).y - p.y) }
        guard let i = near, hypot(pos(i).x - p.x, pos(i).y - p.y) < hit else { return nil }
        return i
    }
    /// 두 별 사이에 아직 안 그은 줄이 있으면 긋는다
    @discardableResult private func connect(_ a: Int, _ b: Int) -> Bool {
        guard let e = shape.edges.firstIndex(where: { ($0.0 == a && $0.1 == b) || ($0.0 == b && $0.1 == a) }), !done[e] else { return false }
        done[e] = true; pulse[a] = 0; pulse[b] = 0
        let n = done.filter { $0 }.count, pa = pos(a), pb = pos(b)
        S.bell(PENTA[min(9, n + 1)] * 2, 0.45); S.glass(PENTA[min(9, n + 1)], 0.6); Haptic.buzz(7)
        for j in 0...4 { let f = Double(j) / 4; sparks.add(0, pa.x + (pb.x - pa.x) * f, pa.y + (pb.y - pa.y) * f, vx: Double.random(in: -40...40), vy: -80, life: 0.8, c: .mustard, size: 0.7) }
        if n == done.count { doneT = 0; hold = [:]; Cheer.win(&sparks, W / 2, H * 0.5) }
        return true
    }

    func tick(_ date: Date, _ size: CGSize) {
        W = Double(size.width); H = Double(size.height)
        let dt = clock.step(date); sparks.tick(dt); born += dt
        for i in pulse.indices { pulse[i] += dt }
        if doneT >= 0 { doneT += dt; if doneT > 3.0 { round += 1; if round % order.count == 0 { order.shuffle() }; newRound() } }
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        guard doneT < 0 else { if phase == .began { sparks.add(0, p.x, p.y, vy: -60, life: 0.6, c: .white, size: 0.6); S.glass(PENTA[7], 0.3) }; return }
        switch phase {
        case .began:
            finger[id] = p
            if let i = star(at: p) {
                hold[id] = i; pulse[i] = 0; Haptic.buzz(5)
                if let l = lastTap, l != i, connect(l, i) {} else { S.glass(PENTA[i % 5 + 3], 0.5) }
                lastTap = i
            } else {   // 빈 하늘: 작은 별똥
                S.glass(PENTA[clamp(Int(p.x / max(1, W) * 5) + 4, 4, 9)] * 2, 0.25); Haptic.buzz(3)
                sparks.add(0, p.x, p.y, vx: 60, vy: 30, life: 0.7, c: .white, size: 0.6)
            }
        case .moved:
            finger[id] = p
            guard let from = hold[id], let j = star(at: p), j != from else { return }
            if !connect(from, j) { pulse[j] = 0; S.tick(j) }   // 줄이 없는 사이면 그냥 그 별로 옮겨 간다
            hold[id] = j; lastTap = j
        case .ended:
            hold[id] = nil; finger[id] = nil
        }
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        Backdrops.outdoor(ctx, W, H, sky: (0x1a1f4a, 0x41468a), ground: (0x35635c, 0x274f4c), hz: 0.88, night: true, t: clock.T)
        ctx.thing(.telescope, W * 0.14, H * 0.95, k: u * 0.045, t: clock.T); ctx.thing(.owl, W * 0.88, H * 0.955, k: u * 0.04, t: clock.T)
        let fade = doneT < 0 ? min(1, born * 2) : clamp(1 - (doneT - 0.3) / 0.7, 0, 1)
        if fade > 0 {
            for (e, ab) in shape.edges.enumerated() {
                var line = Path(); line.move(to: pos(ab.0)); line.addLine(to: pos(ab.1))
                if done[e] {
                    ctx.stroke(line, with: .color(Color.mustard.opacity(0.3 * fade)), style: StrokeStyle(lineWidth: u * 0.035, lineCap: .round))
                    ctx.stroke(line, with: .color(Color(hex: 0xfff6c9).opacity(fade)), style: StrokeStyle(lineWidth: u * 0.011, lineCap: .round))
                } else {
                    ctx.stroke(line, with: .color(.white.opacity(0.28 * fade)), style: StrokeStyle(lineWidth: u * 0.008, lineCap: .round, dash: [u * 0.004, u * 0.03], dashPhase: -clock.T * 6))
                }
            }
            for (id, i) in hold {   // 끌고 가는 줄
                guard let f = finger[id] else { continue }
                var line = Path(); line.move(to: pos(i)); line.addLine(to: f)
                ctx.stroke(line, with: .color(Color(hex: 0xfff6c9).opacity(0.7)), style: StrokeStyle(lineWidth: u * 0.009, lineCap: .round))
            }
            for i in shape.pts.indices {
                let p = pos(i), held = hold.values.contains(i), pop = pulse[i] < 0.4 ? sin(pulse[i] / 0.4 * .pi) * 0.5 : 0
                let lit = shape.edges.enumerated().contains { done[$0.offset] && ($0.element.0 == i || $0.element.1 == i) }
                let r = u * 0.04 * (1 + pop + (held ? 0.25 : 0) + sin(clock.T * 3 + Double(i) * 1.7) * 0.08)
                ctx.fill(ellipsePath(p.x, p.y, r * 1.9, r * 1.9), with: .color(Color.mustard.opacity((lit ? 0.3 : 0.14) * fade)))
                ctx.pen(p.x, p.y, k: r).star(0, 0, 1, (lit ? Color.mustard : Color(hex: 0xfff6c9)).opacity(fade), sin(clock.T + Double(i)) * 0.15)
            }
        }
        if doneT >= 0 {   // 진짜 그림으로 살아나 떠난다
            let appear = min(1, doneT / 0.6), fl = max(0, doneT - 1.2), k = s * 0.72 * (0.6 + 0.4 * appear)
            var g = ctx; g.opacity = appear
            let x = W / 2 + sin(fl * 2.4) * u * 0.1 * min(1, fl), y = H * 0.53 + k * 0.95 - fl * fl * H * 0.3 + sin(doneT * 6) * u * 0.01
            if let kind = shape.kind { g.thing(kind, x, y, k: k, t: clock.T, a: (doneT * 1.1).truncatingRemainder(dividingBy: 1), on: true, shadow: false) }
            else {
                let d = g.pen(x, y - k * 0.95, k: k * (1 + sin(doneT * 8) * 0.05))
                for sg in [-1.0, 1.0] { d.e(sg * 0.42, -0.35, 0.5, 0.5, .coral) }
                d.p([(-0.86, -0.1), (0.86, -0.1), (0, 0.9)], .coral)
                d.eyes(0, -0.2, 0.25, 0.07); d.smile(0, 0, 0.16); d.blush(0, -0.02, 0.45)
            }
        }
        sparks.draw(ctx)
    }
}

extension Play {
    static let stars = Play(id: "stars", name: "별자리 잇기", hint: "별에서 별로 손가락을 끌어 그림을 이어요.", make: { StarsPlay() }) { g, t in
        let pts: [(Double, Double)] = [(28, 62), (50, 30), (72, 62), (50, 78)], n = Int(t * 1.2) % 5
        for i in 0..<4 where i < n {
            var line = Path(); line.move(to: CGPoint(x: pts[i].0, y: pts[i].1)); line.addLine(to: CGPoint(x: pts[(i + 1) % 4].0, y: pts[(i + 1) % 4].1))
            g.stroke(line, with: .color(.mustard), style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
        }
        for (i, p) in pts.enumerated() { g.pen(p.0, p.1, k: 8 + sin(t * 3 + Double(i)) * 0.8).star(0, 0, 1, .mustard) }
    }
}
