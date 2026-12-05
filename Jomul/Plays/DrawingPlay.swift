import SwiftUI

/// 자석 그림판: 회색 판을 손가락으로 그으면 벌집 점이 박힌 굵고 검은 선이 생긴다. 옆의 도장(동그라미·별·하트·네모)을 고르면 누른 자리에 찍힌다.
/// 아래 막대를 옆으로 밀면 "쓱" 소리와 함께 막대가 지나간 자리만 지워진다. 선은 점 목록으로 두고 프레임마다 다시 그린다.
final class DrawingPlay: ToyModel {
    private struct Stroke { var id: Int; var pts: [CGPoint] }                    // 점은 판 크기에 대한 비율(0…1)
    private struct Finger { var kind: Int; var sid = 0; var last: CGPoint; var travel = 0.0 }   // kind: 0 그리기, 1 도장, 2 지우개 막대
    private var clock = Clock(), sparks = Sparks()
    private var W = 0.0, H = 0.0
    private var u: Double { min(W, H) }
    private var strokes: [Stroke] = [], nextId = 1
    private var tool = 0, toolT = 9.0              // 0 자석 펜, 1 동그라미, 2 별, 3 하트, 4 네모
    private var knob = 0.0, slideT = 9.0
    private var fingers: [Int: Finger] = [:]
    private var dots = Path(), dotsFor = CGRect.zero
    // 자리: 틀, 판, 도구 줄, 막대 길
    private var F: CGRect { CGRect(x: W * 0.02, y: H * 0.1, width: W * 0.96, height: H * 0.87) }
    private var toolW: Double { H > W ? W * 0.19 : W * 0.12 }
    private var bar: Double { max(48, u * 0.13) }
    private var B: CGRect { CGRect(x: F.minX + toolW, y: F.minY + 12, width: F.width - toolW - 12, height: F.height - 32 - bar) }
    private var lw: Double { u * 0.032 }
    private var knobW: Double { max(56, u * 0.15) }
    private func toolAt(_ j: Int) -> (x: Double, y: Double, r: Double) {
        (F.minX + toolW / 2 + 3, B.minY + (Double(j) + 0.5) * B.height / 5, min(toolW * 0.4, B.height / 5 * 0.45))
    }
    private func norm(_ p: CGPoint) -> CGPoint { CGPoint(x: (p.x - B.minX) / B.width, y: (p.y - B.minY) / B.height) }
    private func newId() -> Int { nextId += 1; return nextId }

    func tick(_ date: Date, _ size: CGSize) {
        W = size.width; H = size.height
        let dt = clock.step(date); sparks.tick(dt); toolT += dt; slideT += dt
        if dotsFor != B {                          // 벌집 점 무늬는 크기가 바뀔 때만 다시 만든다
            dotsFor = B; dots = Path()
            let s = max(7, u * 0.021), r = s * 0.2
            var row = 0, y = B.minY + s / 2
            while y < B.maxY { var x = B.minX + (row % 2 == 0 ? s / 2 : s); while x < B.maxX { dots.addEllipse(in: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)); x += s }; y += s * 0.87; row += 1 }
        }
    }

    /// a에서 b까지 촘촘히 점을 이어 붙인다(지울 때 선이 막대 자리에서 정확히 끊기게)
    private func extend(_ sid: Int, from a: CGPoint, to b: CGPoint) {
        let n = max(1, Int((hypot(b.x - a.x, b.y - a.y) / 6).rounded(.up)))
        let add = (1...n).map { norm(CGPoint(x: a.x + (b.x - a.x) * Double($0) / Double(n), y: a.y + (b.y - a.y) * Double($0) / Double(n))) }
        if let i = strokes.lastIndex(where: { $0.id == sid }) { strokes[i].pts += add } else { strokes.append(Stroke(id: sid, pts: [norm(a)] + add)) }
        var total = strokes.reduce(0) { $0 + $1.pts.count }
        while total > 6000, strokes.count > 1 { total -= strokes.removeFirst().pts.count }   // 너무 많으면 오래된 선부터 사라진다
    }

    private func stamp(_ c: CGPoint) {
        let r = u * 0.075, q = CGPoint(x: clamp(c.x, B.minX + r, B.maxX - r), y: clamp(c.y, B.minY + r, B.maxY - r))
        var poly: [CGPoint] = []
        switch tool {
        case 1: poly = (0..<24).map { let a = Double($0) / 24 * TAU; return CGPoint(x: cos(a) * r, y: sin(a) * r) }
        case 2: poly = (0..<10).map { let a = Double($0) * .pi / 5 - .pi / 2, k = $0 % 2 == 0 ? r * 1.15 : r * 0.52; return CGPoint(x: cos(a) * k, y: sin(a) * k) }
        case 3: poly = (0..<32).map { let a = Double($0) / 32 * TAU, s = sin(a), k = r / 15
            return CGPoint(x: 16 * s * s * s * k, y: -(13 * cos(a) - 5 * cos(2 * a) - 2 * cos(3 * a) - cos(4 * a)) * k - r * 0.1) }
        default: poly = [CGPoint(x: -r, y: -r), CGPoint(x: r, y: -r), CGPoint(x: r, y: r), CGPoint(x: -r, y: r)].map { CGPoint(x: $0.x * 0.9, y: $0.y * 0.9) }
        }
        let sid = newId()
        for i in 0..<poly.count {
            let a = poly[i], b = poly[(i + 1) % poly.count]
            extend(sid, from: CGPoint(x: q.x + a.x, y: q.y + a.y), to: CGPoint(x: q.x + b.x, y: q.y + b.y))
        }
        S.thock(); Haptic.buzz(7)
    }

    /// 막대가 지나간 띠(비율 a…b) 안의 점만 지우고, 선은 그 자리에서 둘로 나뉜다
    private func wipe(_ a: Double, _ b: Double) {
        var out: [Stroke] = []
        for s in strokes {
            var run: [CGPoint] = []
            for p in s.pts {
                if p.x >= a, p.x <= b { if !run.isEmpty { out.append(Stroke(id: newId(), pts: run)); run = [] } } else { run.append(p) }
            }
            if !run.isEmpty { out.append(Stroke(id: run.count == s.pts.count ? s.id : newId(), pts: run)) }
        }
        strokes = out
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        let b = B
        switch phase {
        case .began:
            if let j = (0..<5).first(where: { hypot(p.x - toolAt($0).x, p.y - toolAt($0).y) < toolAt($0).r * 1.25 }) {
                tool = (j == tool && j != 0) ? 0 : j; toolT = 0; S.pop(); Haptic.buzz(5)      // 고른 도장을 다시 누르면 펜으로
            } else if p.y > b.maxY, p.x > b.minX - 20 {
                knob = clamp((p.x - b.minX) / b.width, 0, 1); slideT = 0
                fingers[id] = Finger(kind: 2, last: p); S.crunch(0.25); Haptic.buzz(4)
            } else if b.contains(p) {
                if tool == 0 { let sid = newId(); fingers[id] = Finger(kind: 0, sid: sid, last: p); extend(sid, from: p, to: p); S.tick(0); Haptic.buzz(3) }
                else { fingers[id] = Finger(kind: 1, last: p); stamp(p) }
            } else { S.knock(.wood, 0.3) }
        case .moved:
            guard var f = fingers[id] else { return }
            let d = hypot(p.x - f.last.x, p.y - f.last.y)
            switch f.kind {
            case 0:
                guard d > 3 else { return }
                if b.contains(p) { extend(f.sid, from: f.last, to: p) } else { f.sid = newId() }   // 판 밖으로 나가면 선이 끊긴다
                f.travel += d; f.last = p
                if f.travel > 28 { f.travel = 0; S.tick(Int(p.y / 40) % 6) }
            case 1:
                if d > u * 0.2, b.contains(p) { f.last = p; stamp(p) }
            default:
                let to = clamp((p.x - b.minX) / b.width, 0, 1), half = 9 / b.width
                wipe(min(knob, to) - half, max(knob, to) + half)
                f.travel += abs(to - knob) * b.width; knob = to; f.last = p; slideT = 0
                if f.travel > 26 { f.travel = 0; S.crunch(0.3); Haptic.buzz(3) }
            }
            fingers[id] = f
        case .ended: fingers[id] = nil
        }
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        let T = clock.T, f = F, b = B
        Backdrops.room(ctx, W, H, wall: 0xeaf3f8, floor: 0xe9d3ad, floorY: 0.93)
        ctx.volume(f) { l in
            l.fill(Path(roundedRect: f.offsetBy(dx: 0, dy: 5), cornerRadius: 26), with: .color(Color(hex: 0xc9644f)))
            l.fill(Path(roundedRect: f, cornerRadius: 26), with: .color(.coral))
        }
        let board = Path(roundedRect: b, cornerRadius: 12)
        ctx.fill(board, with: .color(Color(hex: 0xc6cbc6)))
        var c = ctx; c.clip(to: board)
        let dark = Color(hex: 0x3a3f46), style = StrokeStyle(lineWidth: lw, lineCap: .round, lineJoin: .round)
        var lines = Path()
        for s in strokes {
            for (i, q) in s.pts.enumerated() {
                let pt = CGPoint(x: b.minX + q.x * b.width, y: b.minY + q.y * b.height)
                if i == 0 { lines.move(to: pt); lines.addLine(to: pt) } else { lines.addLine(to: pt) }
            }
        }
        c.stroke(lines, with: .color(dark), style: style)
        c.fill(dots, with: .color(Color(hex: 0xdde1dc, opacity: 0.75)))
        let kx = b.minX + knob * b.width
        c.fill(Path(CGRect(x: kx - 3, y: b.minY, width: 6, height: b.height)), with: .color(Color.ink.opacity(slideT < 0.4 ? 0.3 : 0.08)))   // 판 뒤의 지우개 막대
        ctx.stroke(board, with: .color(Color(hex: 0xa84a36)), lineWidth: 3)
        // 도구: 펜과 도장 넷
        for j in 0..<5 {
            let t = toolAt(j), on = j == tool, s = on ? 1.1 + 0.03 * sin(T * 3) + 0.15 * sin(.pi * min(1, toolT / 0.3)) : 1
            ctx.volume(CGRect(x: t.x - t.r, y: t.y - t.r, width: t.r * 2, height: t.r * 2)) { l in
                let d = l.pen(t.x, t.y, k: t.r * s)
                if on { d.e(0, 0, 1.12, 1.12, .mustard) }
                d.e(0, 0, 1, 1, .maple)
                switch j {
                case 1: d.e(0, 0, 0.58, 0.58, dark); d.e(0, 0, 0.36, 0.36, .maple)
                case 2: d.star(0, 0, 0.66, dark)
                case 3: d.p([(-0.56, 0.02), (0.56, 0.02), (0, 0.62)], dark); for sg in [-1.0, 1.0] { d.e(sg * 0.28, -0.12, 0.31, 0.31, dark) }
                case 4: d.r(-0.48, -0.48, 0.96, 0.96, 0.12, dark)
                default: let p = d.turned(0, 0, 0.6); p.r(-0.13, -0.7, 0.26, 1.0, 0.1, .sky); p.p([(-0.13, 0.3), (0.13, 0.3), (0, 0.68)], dark)
                }
            }
        }
        // 지우개 막대 길과 손잡이
        let ty = b.maxY + 10, th = bar - 4
        ctx.fill(Path(roundedRect: CGRect(x: b.minX, y: ty + th * 0.3, width: b.width, height: th * 0.4), cornerRadius: th * 0.2), with: .color(Color(hex: 0xa84a36)))
        let kw = knobW, x = clamp(kx, b.minX + kw / 2, b.maxX - kw / 2) + (slideT > 3 ? sin(T * 3) * 3 : 0)
        let kr = CGRect(x: x - kw / 2, y: ty, width: kw, height: th)
        ctx.volume(kr) { l in
            l.fill(Path(roundedRect: kr.offsetBy(dx: 0, dy: 3), cornerRadius: 12), with: .color(Color(hex: 0xc9a02e)))
            l.fill(Path(roundedRect: kr, cornerRadius: 12), with: .color(.mustard))
            for g in -1...1 { l.fill(Path(roundedRect: CGRect(x: x + Double(g) * 9 - 2, y: ty + th * 0.25, width: 4, height: th * 0.5), cornerRadius: 2), with: .color(Color(hex: 0xc9a02e))) }
        }
        sparks.draw(ctx)
    }
}

extension Play {
    static let drawing = Play(id: "drawing", name: "자석 그림판", hint: "그리고, 도장을 찍고, 쓱 밀어 지워요.", make: { DrawingPlay() }) { g, t in
        let d = g.pen(50, 86, k: 10), dark = Color(hex: 0x3a3f46), a = (t * 0.5).truncatingRemainder(dividingBy: 1)
        d.r(-3.8, -5.6, 7.6, 5.6, 0.7, .coral); d.r(-3.2, -5.1, 6.4, 3.8, 0.3, Color(hex: 0xc6cbc6))
        let pts: [(Double, Double)] = (0...Int(a * 12)).map { (-2.5 + Double($0) * 0.42, -3.2 + sin(Double($0) * 0.9) * 1.1) }
        d.l(pts, dark, 0.34)
        d.r(-3.2, -0.9, 6.4, 0.3, 0.15, Color(hex: 0xa84a36)); d.r(-3.2 + a * 5.2, -1.15, 1.2, 0.8, 0.25, .mustard)
    }
}
