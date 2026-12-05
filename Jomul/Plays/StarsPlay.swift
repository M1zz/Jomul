import SwiftUI

/// 별자리 잇기: 밤 언덕의 야영지 위로 졸린 별 다섯여섯 개가 뜬다. 별에서 별로 손가락을 끌면(또는 이웃한 별을 차례로 톡톡)
/// 빛나는 줄이 남고 음이 하나씩 올라가며, 닿은 별은 눈을 반짝 뜬다. 순서는 아무래도 좋다. 줄을 다 이으면 별자리가 진짜 그림으로 살아나 둥실 떠나고,
/// 새 별들이 하나씩 내려와 앉는다.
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
    private var u: Double { min(W, H, 560) }                              // 아이패드에서도 별자리는 손 크기 그대로
    private var big: Bool { Qd.big(W, H) }
    private var s: Double { min(u * 0.4, H * 0.3, 230) }
    private var hit: Double { clamp(u * 0.11, 44, 62) }
    private var sr: Double { clamp(u * 0.058, 21, 30) }                   // 별 크기
    private var mid: CGPoint { CGPoint(x: W / 2, y: H * (W > H && !big ? 0.44 : 0.46)) }
    private var order = Array(StarsPlay.shapes.indices).shuffled(), round = 0
    private var shape = StarsPlay.shapes[0]
    private var done: [Bool] = [], pulse: [Double] = []
    private var hold: [Int: Int] = [:], finger: [Int: CGPoint] = [:], lastTap: Int?
    private var doneT = -1.0, born = 0.0, shoot = 5.0, cheerT = 9.0, demoT = 0.0

    init() { newRound() }
    private func newRound() {
        shape = Self.shapes[order[round % order.count]]
        done = Array(repeating: false, count: shape.edges.count); pulse = Array(repeating: 9, count: shape.pts.count)
        hold = [:]; finger = [:]; lastTap = nil; doneT = -1; born = 0
    }
    private func pos(_ i: Int) -> CGPoint { CGPoint(x: mid.x + shape.pts[i].0 * s, y: mid.y + shape.pts[i].1 * s) }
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
        for j in 0...5 { let f = Double(j) / 5; sparks.add(0, pa.x + (pb.x - pa.x) * f, pa.y + (pb.y - pa.y) * f, vx: Double.random(in: -40...40), vy: -80, life: 0.8, c: [Color.mustard, .white][j % 2], size: 0.7) }
        if n == done.count { doneT = 0; hold = [:]; cheerT = 0; Cheer.win(&sparks, mid.x, mid.y) }
        return true
    }

    func tick(_ date: Date, _ size: CGSize) {
        W = Double(size.width); H = Double(size.height)
        let dt = clock.step(date); sparks.tick(dt); born += dt; shoot += dt; cheerT += dt
        if shoot > 9 { shoot = 0 }
        for i in pulse.indices { pulse[i] += dt }
        if doneT >= 0 { doneT += dt; if doneT > 3.0 { round += 1; if round % order.count == 0 { order.shuffle() }; newRound() } }
        if Qd.demo > 0, doneT < 0, born > 0.9 {                           // (확인용) 줄을 하나씩 잇는다
            demoT += dt
            let left = done.indices.filter { !done[$0] }
            if demoT > 0.5, left.count > (Qd.demo == 1 ? shape.edges.count / 2 : 0), let e = left.first { demoT = 0; connect(shape.edges[e].0, shape.edges[e].1) }
        }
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
            } else if p.y > H * 0.86 {   // 야영지: 부엉이가 부엉
                cheerT = 0; S.boing(PENTA[2] * 0.5, 0.4); Haptic.buzz(5)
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
        let T = clock.T, u = u, m = mid
        drawSky(ctx, T)
        let fade = doneT < 0 ? 1.0 : clamp(1 - (doneT - 0.3) / 0.7, 0, 1)
        func arrive(_ i: Int) -> Double { doneT >= 0 ? 1 : clamp((born - Double(i) * 0.12) / 0.45, 0, 1) }     // 새 별이 하나씩 내려앉는다
        if fade > 0 {
            // 무엇이 될지 비치는 흐린 그림자
            if doneT < 0 {
                var g = ctx; g.opacity = 0.08 * min(1, born)
                if let kind = shape.kind { g.thing(kind, m.x, m.y + s * 0.72 * 0.95, k: s * 0.72, t: 0, shadow: false) }
            }
            for (e, ab) in shape.edges.enumerated() {
                let a = pos(ab.0), b = pos(ab.1)
                var line = Path(); line.move(to: a); line.addLine(to: b)
                if done[e] {
                    ctx.stroke(line, with: .color(Color.mustard.opacity(0.28 * fade)), style: StrokeStyle(lineWidth: sr * 0.9, lineCap: .round))
                    ctx.stroke(line, with: .color(Qd.C(0xfff6c9).opacity(fade)), style: StrokeStyle(lineWidth: sr * 0.26, lineCap: .round))
                } else {
                    // 아직 안 이은 사이: 흐린 길 위로 작은 빛이 오간다
                    let o = min(arrive(ab.0), arrive(ab.1)) * fade
                    ctx.stroke(line, with: .color(.white.opacity(0.1 * o)), style: StrokeStyle(lineWidth: sr * 0.3, lineCap: .round))
                    let f = 0.5 + 0.5 * sin(T * 1.3 + Double(e) * 1.9)
                    Qd.glow(ctx, a.x + (b.x - a.x) * f, a.y + (b.y - a.y) * f, sr * 0.5, .white, 0.5 * o)
                }
            }
            for (id, i) in hold {   // 끌고 가는 줄
                guard let f = finger[id] else { continue }
                var line = Path(); line.move(to: pos(i)); line.addLine(to: f)
                ctx.stroke(line, with: .color(Color.mustard.opacity(0.25)), style: StrokeStyle(lineWidth: sr * 0.7, lineCap: .round))
                ctx.stroke(line, with: .color(Qd.C(0xfff6c9).opacity(0.85)), style: StrokeStyle(lineWidth: sr * 0.22, lineCap: .round))
            }
            for i in shape.pts.indices {
                let ar = arrive(i); guard ar > 0 else { continue }
                let p = pos(i), held = hold.values.contains(i), pop = pulse[i] < 0.45 ? sin(pulse[i] / 0.45 * .pi) * 0.45 * (1 - pulse[i] / 0.45 * 0.5) : 0
                let lit = shape.edges.enumerated().contains { done[$0.offset] && ($0.element.0 == i || $0.element.1 == i) }
                let land = ar < 1 ? 1 + sin(ar * .pi) * 0.3 : 1
                let r = sr * (ar * land + pop + (held ? 0.22 : 0) + sin(T * 3 + Double(i) * 1.7) * 0.05)
                let y = p.y - (1 - Qd.ease(ar)) * u * 0.35
                Qd.glow(ctx, p.x, y, r * 2.4, .mustard, (lit || held ? 0.5 : 0.22) * fade)
                var g = ctx; g.opacity = fade
                let d = g.pen(p.x, y, k: r), tilt = sin(T + Double(i)) * 0.12 + (pulse[i] < 0.45 ? sin(pulse[i] * 30) * 0.15 * (1 - pulse[i] / 0.45) : 0)
                d.star(0, 0.06, 1.08, Qd.C(lit || held ? 0xd9a520 : 0xcdbf8a), tilt)
                d.star(0, 0, 1.05, lit || held ? .mustard : Qd.C(0xfff3c4), tilt)
                // 얼굴: 닿기 전에는 졸고, 이어지면 눈을 반짝 뜬다
                if lit || held {
                    if (T + Double(i) * 0.8).truncatingRemainder(dividingBy: 3.6) < 0.12 { for sg in [-1.0, 1.0] { d.l([(sg * 0.22 - 0.09, 0.02), (sg * 0.22 + 0.09, 0.02)], .ink, 0.06) } } else { d.eyes(0, 0.02, 0.22, 0.085) }
                    d.smile(0, 0.2, 0.12); d.blush(0, 0.2, 0.4)
                } else {
                    for sg in [-1.0, 1.0] { d.l([(sg * 0.22 - 0.09, 0.02), (sg * 0.22, 0.07), (sg * 0.22 + 0.09, 0.02)], .ink.opacity(0.7), 0.055) }
                    d.e(0, 0.24, 0.045, 0.04, .ink.opacity(0.6))
                }
            }
        }
        if doneT >= 0 {   // 진짜 그림으로 살아나 떠난다: 통 하고 나타나 한 번 웅크렸다 날아오른다
            let ap = min(1, doneT / 0.5), popS = ap < 1 ? ap * (1 + sin(ap * .pi) * 0.25) : 1, fl = max(0, doneT - 1.3)
            let crouch = doneT > 1.0 && doneT < 1.3 ? sin((doneT - 1.0) / 0.3 * .pi) * 0.12 : 0
            let k = s * 0.72 * popS
            var g = ctx; g.opacity = min(1, ap * 2) * clamp(1 - (doneT - 2.6) / 0.4, 0, 1)
            let x = m.x + sin(fl * 2.4) * u * 0.12 * min(1, fl), y = m.y + s * 0.72 * 0.95 - fl * fl * H * 0.28 + sin(doneT * 6) * u * 0.008
            Qd.glow(ctx, x, y - k, k * 1.8, .mustard, 0.3 * (1 - min(1, fl)))
            if let kind = shape.kind { g.thing(kind, x, y, k: k, t: T, a: (doneT * 1.1).truncatingRemainder(dividingBy: 1), on: true, sx: 1 + crouch, sy: 1 - crouch, shadow: false) }
            else {
                let d = g.pen(x, y - k * 0.95, k: k * (1 + sin(doneT * 8) * 0.05))
                for sg in [-1.0, 1.0] { d.e(sg * 0.42, -0.35, 0.5, 0.5, .coral) }
                d.p([(-0.86, -0.1), (0.86, -0.1), (0, 0.9)], .coral); d.e(-0.5, -0.5, 0.16, 0.1, .white.opacity(0.35), -0.6)
                d.eyes(0, -0.2, 0.25, 0.07); d.smile(0, 0, 0.16); d.blush(0, -0.02, 0.45)
            }
        }
        sparks.draw(ctx)
    }

    /// 밤하늘과 야영지: 은하수, 달, 별똥별, 언덕 겹겹, 망원경과 부엉이(아이패드는 천막과 모닥불, 곰까지)
    private func drawSky(_ ctx: GraphicsContext, _ T: Double) {
        let u = u
        Qd.night(ctx, W, H, top: 0x141a45, bottom: 0x4f4a98, hz: 0.86, t: T, stars: big ? 150 : 80)
        var mw = ctx; mw.translateBy(x: W * 0.5, y: H * 0.3); mw.rotate(by: .radians(-0.5))                    // 은하수
        let len = hypot(W, H) * 0.75
        mw.fill(ellipsePath(0, 0, len, u * 0.2), with: .radialGradient(Gradient(colors: [.white.opacity(0.1), .white.opacity(0)]), center: .zero, startRadius: 0, endRadius: len))
        for j in 0..<(big ? 70 : 40) { let q = Double(j) * 0.618, x = ((q * 5.3).truncatingRemainder(dividingBy: 1) - 0.5) * len * 1.8, y = (((q * 2.9).truncatingRemainder(dividingBy: 1) - 0.5) + ((q * 7.1).truncatingRemainder(dividingBy: 1) - 0.5)) * u * 0.14
            mw.fill(ellipsePath(x, y, 1.3, 1.3), with: .color(.white.opacity(0.3 + 0.3 * abs(sin(T + q * 9))))) }
        Qd.moon(ctx, W * 0.85, H * 0.17, r: clamp(u * 0.07, 28, 44), t: T)
        if shoot < 1.0 {
            let a = shoot, x = W * (0.1 + a * 0.45), y = H * (0.12 + a * 0.1)
            var p = Path(); p.move(to: CGPoint(x: x, y: y)); p.addLine(to: CGPoint(x: x - u * 0.18, y: y - u * 0.04))
            ctx.stroke(p, with: .linearGradient(Gradient(colors: [.white.opacity(sin(a * .pi)), .white.opacity(0)]), startPoint: CGPoint(x: x, y: y), endPoint: CGPoint(x: x - u * 0.18, y: y - u * 0.04)), style: StrokeStyle(lineWidth: 4, lineCap: .round))
        }
        Qd.hill(ctx, W, H, y: H * 0.84, amp: u * 0.05, phase: 0.5, waves: 2.4, Qd.C(0x2f3a70))
        Qd.hill(ctx, W, H, y: H * 0.875, amp: u * 0.03, phase: 2.4, waves: 1.6, Qd.C(0x2c5560))
        let pk = clamp(u * 0.06, 22, 34)
        for j in 0..<(big ? 8 : 4) { let x = W * [0.03, 0.3, 0.68, 0.97, 0.16, 0.45, 0.58, 0.82][j]; ctx.thing(.pine, x, Qd.hillY(W, x: x, y: H * 0.875, amp: u * 0.03, phase: 2.4, waves: 1.6) + 6, k: pk * (0.8 + Double(j % 3) * 0.2), t: T, shadow: false) }
        Qd.hill(ctx, W, H, y: H * 0.925, amp: u * 0.02, phase: 1.1, waves: 1.2, Qd.C(0x356a62))
        // 야영지
        let k = clamp(u * 0.075, 30, 44), gy = H * 0.965, jh = Qd.hop(min(1, cheerT / 0.5))
        ctx.thing(.telescope, W * 0.14, gy, k: k, t: T, a: cheerT < 1 ? cheerT : 0)
        // 그루터기 위의 부엉이
        let ox = W * 0.87
        ctx.fill(Path(roundedRect: CGRect(x: ox - k * 0.5, y: gy - k * 0.5, width: k, height: k * 0.55), cornerRadius: k * 0.1), with: .color(Qd.C(0x7a5536)))
        ctx.fill(ellipsePath(ox, gy - k * 0.5, k * 0.5, k * 0.13), with: .color(Qd.C(0xb58a58)))
        ctx.thing(.owl, ox, gy - k * 0.5 - jh.up * k * 0.5, k: k * 0.85, t: T, a: (T.truncatingRemainder(dividingBy: 4.4) < 0.15) ? 0.2 : 0, sx: jh.sx, sy: jh.sy, shadow: false)
        if big {
            ctx.thing(.tent, W * 0.3, gy - 6, k: k * 1.3, t: T, on: true); Qd.glow(ctx, W * 0.3, gy - k * 0.6, k * 1.6, Qd.C(0xffe08a), 0.3)
            ctx.thing(.fire, W * 0.66, gy + 4, k: k * 0.7, t: T); Qd.glow(ctx, W * 0.66, gy - k * 0.5, k * 2.2, Qd.C(0xf5a03a), 0.3 + 0.05 * sin(T * 9))
            ctx.thing(.bear, W * 0.74, gy + 2 - jh.up * k * 0.4, k: k * 0.95, t: T, flip: false, sx: jh.sx, sy: jh.sy)
        } else { ctx.thing(.bear, W * 0.27, gy + 2 - jh.up * k * 0.4, k: k * 0.85, t: T, flip: true, sx: jh.sx, sy: jh.sy) }
    }
}

extension Play {
    static let stars = Play(id: "stars", name: "별자리 잇기", hint: "별에서 별로 손가락을 끌어 그림을 이어요.", make: { StarsPlay() }) { g, t in
        let pts: [(Double, Double)] = [(24, 60), (50, 26), (76, 60), (50, 80)], ph = (t * 0.5).truncatingRemainder(dividingBy: 1) * 5.5, n = Int(ph)
        for i in 0..<4 where i < n || (i == n) {
            let f = i < n ? 1 : ph - Double(n), a = pts[i], b = pts[(i + 1) % 4]
            var line = Path(); line.move(to: CGPoint(x: a.0, y: a.1)); line.addLine(to: CGPoint(x: a.0 + (b.0 - a.0) * f, y: a.1 + (b.1 - a.1) * f))
            g.stroke(line, with: .color(Color.mustard.opacity(0.35)), style: StrokeStyle(lineWidth: 7, lineCap: .round))
            g.stroke(line, with: .color(Qd.C(0xfff6c9)), style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
        }
        for (i, p) in pts.enumerated() {
            let lit = i <= n, d = g.pen(p.0, p.1, k: (lit ? 11 : 9.5) + sin(t * 3 + Double(i)) * 0.6)
            d.star(0, 0, 1, lit ? .mustard : Qd.C(0xfff3c4), sin(t + Double(i)) * 0.15)
            if lit { d.eyes(0, 0.02, 0.24, 0.1); d.smile(0, 0.22, 0.13) } else { for s in [-1.0, 1.0] { d.l([(s * 0.24 - 0.1, 0.02), (s * 0.24 + 0.1, 0.02)], .ink, 0.07) } }
        }
    }
}
