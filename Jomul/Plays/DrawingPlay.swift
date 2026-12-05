import SwiftUI

/// 자석 그림판: 책상 위에 놓인 빨간 그림판. 회색 판을 손가락으로 그으면 벌집 점이 박힌 굵고 검은 선이 생긴다.
/// 옆의 도장(동그라미·별·하트·네모)을 고르면 누른 자리에 찍힌다. 아래 지우개 손잡이(얼굴이 있다)를 옆으로 밀면 "쓱" 소리와 함께 지나간 자리만 지워진다.
/// 선은 점 목록으로 두고 프레임마다 다시 그린다. 처음에는 작은 낙서가 하나 그려져 있다.
final class DrawingPlay: ToyModel {
    private struct Stroke { var id: Int; var pts: [CGPoint] }                    // 점은 판 크기에 대한 비율(0…1)
    private struct Finger { var kind: Int; var sid = 0; var last: CGPoint; var travel = 0.0 }   // kind: 0 그리기, 1 도장, 2 지우개 막대
    private var clock = Clock(), sparks = Sparks()
    private var W = 0.0, H = 0.0
    private var big: Bool { Qd.big(W, H) }
    private var strokes: [Stroke] = [], nextId = 1, seeded = false, seedFor = CGRect.zero, seedT = 0.0
    private var tool = 0, toolT = 9.0              // 0 자석 펜, 1 동그라미, 2 별, 3 하트, 4 네모
    private var knob = 0.0, slideT = 9.0, knobV = 0.0, lastSound = 0.0
    private var stamps: [(p: CGPoint, t: Double)] = []                            // 방금 찍은 자리(번쩍)
    private var fingers: [Int: Finger] = [:]
    private var dots = Path(), dotsFor = CGRect.zero
    // 자리: 틀, 판, 도구 줄, 막대 길. 아이패드에서는 그림판이 손 크기 그대로 책상 가운데 놓인다.
    private var F: CGRect {
        if big { return Qd.stage(W, H, maxW: 780, maxH: 660, at: 0.56) }
        return CGRect(x: W * 0.025, y: H * 0.115, width: W * 0.95, height: H * 0.835)
    }
    private var u: Double { min(F.width, F.height) }
    private var bar: Double { clamp(u * 0.14, 50, 74) }
    private var twoCol: Bool { (F.height - 36 - bar) / 5 < 66 }                  // 낮은 화면: 도구를 두 줄로
    private var toolW: Double { twoCol ? min(F.width * 0.2, 168) : clamp(F.width * 0.2, 76, 108) }
    private var B: CGRect { CGRect(x: F.minX + toolW, y: F.minY + 14, width: F.width - toolW - 14, height: F.height - 36 - bar) }
    private var lw: Double { clamp(u * 0.034, 11, 18) }
    private var knobW: Double { clamp(u * 0.18, 64, 96) }
    private func toolAt(_ j: Int) -> (x: Double, y: Double, r: Double) {
        if twoCol {
            let rh = B.height / 3, cwid = (toolW - 6) / 2
            return (F.minX + 8 + cwid * (Double(j % 2) + 0.5), B.minY + (Double(j / 2) + 0.5) * rh, min(cwid * 0.44, rh * 0.44, 40))
        }
        return (F.minX + toolW / 2 + 4, B.minY + (Double(j) + 0.5) * B.height / 5, min(toolW * 0.4, B.height / 5 * 0.44, 42))
    }
    private func norm(_ p: CGPoint) -> CGPoint { CGPoint(x: (p.x - B.minX) / B.width, y: (p.y - B.minY) / B.height) }
    private func newId() -> Int { nextId += 1; return nextId }

    func tick(_ date: Date, _ size: CGSize) {
        W = size.width; H = size.height
        let dt = clock.step(date); sparks.tick(dt); toolT += dt; slideT += dt
        knobV *= exp(-6 * dt)
        for i in stamps.indices { stamps[i].t += dt }
        stamps.removeAll { $0.t > 0.5 }
        if dotsFor != B {                          // 벌집 점 무늬는 크기가 바뀔 때만 다시 만든다
            dotsFor = B; dots = Path()
            let s = clamp(u * 0.021, 7, 11), r = s * 0.2
            var row = 0, y = B.minY + s / 2
            while y < B.maxY { var x = B.minX + (row % 2 == 0 ? s / 2 : s); while x < B.maxX { dots.addEllipse(in: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)); x += s }; y += s * 0.87; row += 1 }
        }
        // 처음 낙서는 판 크기가 자리 잡은 뒤에 그린다(돌리는 중에 그리면 찌그러진다)
        if !seeded, B.width > 10 { if seedFor == B { seedT += dt } else { seedFor = B; seedT = 0 }; if seedT > 0.2 { seeded = true; seed() } }
    }

    /// 처음에 그려져 있는 작은 낙서: 웃는 얼굴(또는 (확인용) 더 많은 낙서)
    private func seed() {
        let b = B, c = CGPoint(x: b.midX, y: b.midY), r = min(b.width, b.height) * 0.2
        func ring(_ o: CGPoint, _ rad: Double, _ a0: Double, _ a1: Double) {
            let sid = newId(), n = 28
            for j in 0..<n { let a = a0 + (a1 - a0) * Double(j) / Double(n), a2 = a0 + (a1 - a0) * Double(j + 1) / Double(n)
                extend(sid, from: CGPoint(x: o.x + cos(a) * rad, y: o.y + sin(a) * rad), to: CGPoint(x: o.x + cos(a2) * rad, y: o.y + sin(a2) * rad)) }
        }
        ring(c, r, 0, TAU); ring(c, r * 0.55, 0.5, .pi - 0.5)
        for s in [-1.0, 1.0] { let e = CGPoint(x: c.x + s * r * 0.36, y: c.y - r * 0.28); let sid = newId(); extend(sid, from: e, to: CGPoint(x: e.x, y: e.y + 2)) }
        if Qd.demo > 0 {
            tool = 2; stamp(CGPoint(x: b.minX + b.width * 0.2, y: b.minY + b.height * 0.25), quiet: true); tool = 3; stamp(CGPoint(x: b.maxX - b.width * 0.2, y: b.minY + b.height * 0.75), quiet: true)
            let sid = newId(); for j in 0..<30 { let x0 = b.minX + b.width * (0.1 + 0.8 * Double(j) / 30), x1 = b.minX + b.width * (0.1 + 0.8 * Double(j + 1) / 30)
                extend(sid, from: CGPoint(x: x0, y: b.maxY - b.height * 0.1 + sin(Double(j) * 0.7) * 12), to: CGPoint(x: x1, y: b.maxY - b.height * 0.1 + sin(Double(j + 1) * 0.7) * 12)) }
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

    private func stamp(_ c: CGPoint, quiet: Bool = false) {
        let r = clamp(u * 0.085, 30, 52), q = CGPoint(x: clamp(c.x, B.minX + r, B.maxX - r), y: clamp(c.y, B.minY + r, B.maxY - r))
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
        guard !quiet else { return }
        stamps.append((q, 0)); S.thock(); S.glass(PENTA[tool + 3], 0.35); Haptic.buzz(7)
        for j in 0..<6 { let a = Double(j) / 6 * TAU; sparks.add(0, q.x + cos(a) * r, q.y + sin(a) * r, vx: cos(a) * 90, vy: sin(a) * 90 - 60, life: 0.5, c: [Color.mustard, .white][j % 2], size: 0.6) }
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
            if let j = (0..<5).first(where: { hypot(p.x - toolAt($0).x, p.y - toolAt($0).y) < max(34, toolAt($0).r * 1.3) }) {
                tool = (j == tool && j != 0) ? 0 : j; toolT = 0; S.pop(); S.glass(PENTA[tool + 2], 0.3); Haptic.buzz(5)      // 고른 도장을 다시 누르면 펜으로
            } else if p.y > b.maxY, p.y < F.maxY + 20, p.x > b.minX - 20 {
                knob = clamp((p.x - b.minX) / b.width, 0, 1); slideT = 0
                fingers[id] = Finger(kind: 2, last: p); S.crunch(0.25); Haptic.buzz(4)
            } else if b.contains(p) {
                if tool == 0 { let sid = newId(); fingers[id] = Finger(kind: 0, sid: sid, last: p); extend(sid, from: p, to: CGPoint(x: p.x, y: p.y + 1)); S.tick(0); Haptic.buzz(3) }
                else { fingers[id] = Finger(kind: 1, last: p); stamp(p) }
            } else { S.knock(.wood, 0.3); Haptic.buzz(3); sparks.add(0, p.x, p.y, vy: -80, life: 0.5, c: .white, size: 0.6) }
        case .moved:
            guard var f = fingers[id] else { return }
            let d = hypot(p.x - f.last.x, p.y - f.last.y)
            switch f.kind {
            case 0:
                guard d > 3 else { return }
                if b.contains(p) { extend(f.sid, from: f.last, to: p) } else { f.sid = newId() }   // 판 밖으로 나가면 선이 끊긴다
                f.travel += d; f.last = p
                if f.travel > 30, clock.T - lastSound > 0.075 { f.travel = 0; lastSound = clock.T; S.tick(Int(p.y / 40) % 5 + Int.random(in: 0...1)) }   // 사각사각(촘촘해도 끊기지 않게)
            case 1:
                if d > u * 0.22, b.contains(p) { f.last = p; stamp(p) }
            default:
                let to = clamp((p.x - b.minX) / b.width, 0, 1), half = 9 / b.width
                wipe(min(knob, to) - half, max(knob, to) + half)
                f.travel += abs(to - knob) * b.width; knobV = clamp((to - knob) * b.width / 10, -1, 1); knob = to; f.last = p; slideT = 0
                if f.travel > 28, clock.T - lastSound > 0.08 {
                    f.travel = 0; lastSound = clock.T; S.crunch(0.22 + min(0.2, abs(knobV) * 0.2)); Haptic.buzz(3)
                    sparks.add(6, b.minX + knob * b.width, b.maxY + bar * 0.4, vx: -knobV * 40, vy: -20, life: 0.5, size: 0.7)
                }
            }
            fingers[id] = f
        case .ended: fingers[id] = nil
        }
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        let T = clock.T, f = F, b = B
        drawDesk(ctx, T)
        // 틀: 빨간 플라스틱(위는 밝고 아래는 짙다), 네 귀의 나사
        ctx.fill(Path(roundedRect: f.offsetBy(dx: 0, dy: 12), cornerRadius: 30), with: .color(.black.opacity(0.14)))
        ctx.volume(f) { l in
            l.fill(Path(roundedRect: f.offsetBy(dx: 0, dy: 7), cornerRadius: 30), with: .color(Qd.C(0xc24a37)))
            l.fill(Path(roundedRect: f, cornerRadius: 30), with: .color(.coral))
            l.fill(Path(roundedRect: CGRect(x: f.minX + 16, y: f.minY + 4, width: f.width - 32, height: 5), cornerRadius: 2.5), with: .color(.white.opacity(0.3)))
        }
        let board = Path(roundedRect: b, cornerRadius: 14)
        ctx.fill(Path(roundedRect: b.insetBy(dx: -5, dy: -5), cornerRadius: 18), with: .color(Qd.C(0xa84a36)))
        ctx.fill(board, with: .color(Qd.C(0xc9cec9)))
        var c = ctx; c.clip(to: board)
        let dark = Qd.C(0x3a3f46), style = StrokeStyle(lineWidth: lw, lineCap: .round, lineJoin: .round)
        var lines = Path()
        for s in strokes {
            for (i, q) in s.pts.enumerated() {
                let pt = CGPoint(x: b.minX + q.x * b.width, y: b.minY + q.y * b.height)
                if i == 0 { lines.move(to: pt); lines.addLine(to: pt) } else { lines.addLine(to: pt) }
            }
        }
        c.stroke(lines, with: .color(dark.opacity(0.25)), style: StrokeStyle(lineWidth: lw + 4, lineCap: .round, lineJoin: .round))   // 자석 가루가 번진 가장자리
        c.stroke(lines, with: .color(dark), style: style)
        c.fill(dots, with: .color(Qd.C(0xdfe3de, 0.75)))
        for s in stamps { let a = s.t / 0.5; c.stroke(ellipsePath(s.p.x, s.p.y, u * 0.1 * (0.8 + a), u * 0.1 * (0.8 + a)), with: .color(.white.opacity(0.8 * (1 - a))), lineWidth: 6 * (1 - a) + 1) }
        let kx = b.minX + knob * b.width
        c.fill(Path(CGRect(x: kx - 4, y: b.minY, width: 8, height: b.height)), with: .color(Color.ink.opacity(slideT < 0.4 ? 0.3 : 0.07)))   // 판 뒤의 지우개 막대
        c.fill(Path(CGRect(x: b.minX, y: b.minY, width: b.width, height: 10)), with: .linearGradient(Gradient(colors: [.black.opacity(0.16), .black.opacity(0)]), startPoint: CGPoint(x: 0, y: b.minY), endPoint: CGPoint(x: 0, y: b.minY + 10)))
        // 도구: 펜과 도장 넷
        for j in 0..<5 {
            let t = toolAt(j), on = j == tool
            Qd.button(ctx, t.x, t.y, r: t.r * (on ? 1.06 : 0.96), since: on ? toolT : 9, t: T, on: on) { d in
                switch j {
                case 1: d.e(0, 0, 0.58, 0.58, dark); d.e(0, 0, 0.36, 0.36, Qd.C(0xf7ead0))
                case 2: d.star(0, 0, 0.66, dark)
                case 3: d.p([(-0.56, 0.02), (0.56, 0.02), (0, 0.62)], dark); for sg in [-1.0, 1.0] { d.e(sg * 0.28, -0.12, 0.31, 0.31, dark) }
                case 4: d.r(-0.46, -0.46, 0.92, 0.92, 0.14, dark)
                default: let p = d.turned(0, 0, 0.6); p.r(-0.15, -0.72, 0.3, 1.0, 0.1, .sky); p.r(-0.15, -0.72, 0.3, 0.22, 0.1, Qd.C(0x3a88be)); p.p([(-0.15, 0.28), (0.15, 0.28), (0, 0.7)], dark)
                }
            }
        }
        // 지우개 막대 길과 손잡이(얼굴: 미는 쪽을 본다)
        let ty = b.maxY + 12, th = bar - 6
        ctx.fill(Path(roundedRect: CGRect(x: b.minX, y: ty + th * 0.28, width: b.width, height: th * 0.44), cornerRadius: th * 0.22), with: .color(Qd.C(0xa84a36)))
        ctx.fill(Path(roundedRect: CGRect(x: b.minX + 4, y: ty + th * 0.28, width: b.width - 8, height: 5), cornerRadius: 2.5), with: .color(.black.opacity(0.15)))
        let kw = knobW, hint = slideT > 4 ? sin(T * 3) * 4 * min(1, (slideT - 4)) : 0
        let x = clamp(kx, b.minX + kw / 2, b.maxX - kw / 2) + hint, st = abs(knobV) * 0.12
        var kg = ctx; kg.translateBy(x: x, y: ty + th / 2); kg.scaleBy(x: 1 + st, y: 1 - st)
        let kr = CGRect(x: -kw / 2, y: -th / 2, width: kw, height: th)
        kg.fill(Path(roundedRect: kr.offsetBy(dx: 0, dy: 6), cornerRadius: th * 0.36), with: .color(.black.opacity(0.16)))
        kg.fill(Path(roundedRect: kr.offsetBy(dx: 0, dy: 4), cornerRadius: th * 0.36), with: .color(Qd.C(0xc9a02e)))
        kg.fill(Path(roundedRect: kr, cornerRadius: th * 0.36), with: .color(.mustard))
        kg.fill(Path(roundedRect: CGRect(x: -kw * 0.36, y: -th * 0.4, width: kw * 0.5, height: th * 0.12), cornerRadius: th * 0.06), with: .color(.white.opacity(0.4)))
        let kd = Pen(g: kg, k: th), lookX = clamp(knobV, -1, 1) * 0.06
        if T.truncatingRemainder(dividingBy: 4.1) < 0.12 { for s in [-1.0, 1.0] { kd.l([(s * 0.24 - 0.08 + lookX, -0.06), (s * 0.24 + 0.08 + lookX, -0.06)], .ink, 0.05) } }
        else { kd.eyes(lookX, -0.07, 0.24, 0.085) }
        kd.smile(lookX, 0.1, 0.11); kd.blush(lookX, 0.1, 0.42)
        sparks.draw(ctx)
    }

    /// 책상: 나뭇결, 종이, 크레파스. 아이패드에서는 블록과 구경하는 곰까지
    private func drawDesk(_ ctx: GraphicsContext, _ T: Double) {
        let f = F
        Qd.room(ctx, W, H, wall: 0xe9d3ad, tint: 0xe9d3ad, floor: 0xe6cba0, floorY: -2, pattern: 0)
        func paper(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ rot: Double, _ kind: Int) {
            var g = ctx; g.translateBy(x: x, y: y); g.rotate(by: .radians(rot))
            g.fill(Path(roundedRect: CGRect(x: -w / 2 + 3, y: -h / 2 + 5, width: w, height: h), cornerRadius: 6), with: .color(.black.opacity(0.1)))
            g.fill(Path(roundedRect: CGRect(x: -w / 2, y: -h / 2, width: w, height: h), cornerRadius: 6), with: .color(Qd.C(0xfdf9ef)))
            let d = Pen(g: g, k: min(w, h))
            switch kind {
            case 0: d.e(0, -0.05, 0.22, 0.22, Qd.C(0xf5c93a)); for j in 0..<8 { let a = Double(j) / 8 * TAU; d.l([(cos(a) * 0.29, -0.05 + sin(a) * 0.29), (cos(a) * 0.38, -0.05 + sin(a) * 0.38)], Qd.C(0xf5c93a), 0.04) }
            case 1: d.l([(-0.3, 0.15), (-0.15, -0.15), (0, 0.1), (0.15, -0.2), (0.3, 0.12)], Qd.C(0x4fa3dc), 0.05)
            default: for s in [-1.0, 1.0] { d.e(s * 0.11, -0.08, 0.13, 0.13, Qd.C(0xe9a6b0)) }; d.p([(-0.23, -0.03), (0.23, -0.03), (0, 0.24)], Qd.C(0xe9a6b0))
            }
        }
        func crayon(_ x: Double, _ y: Double, _ len: Double, _ rot: Double, _ c: UInt32) {
            var g = ctx; g.translateBy(x: x, y: y); g.rotate(by: .radians(rot))
            let th = len * 0.17
            g.fill(Path(roundedRect: CGRect(x: -len / 2 + 2, y: -th / 2 + 4, width: len, height: th), cornerRadius: th * 0.3), with: .color(.black.opacity(0.12)))
            g.fill(Path(roundedRect: CGRect(x: -len / 2, y: -th / 2, width: len * 0.8, height: th), cornerRadius: th * 0.25), with: .color(Qd.C(c)))
            g.fill(Pen(g: g, k: 1).path([(len * 0.3, -th / 2), (len * 0.5, 0), (len * 0.3, th / 2)]), with: .color(Qd.C(c)))
            g.fill(Path(CGRect(x: -len * 0.28, y: -th / 2, width: len * 0.34, height: th)), with: .color(.white.opacity(0.4)))
            g.fill(Path(roundedRect: CGRect(x: -len / 2, y: -th / 2, width: len * 0.8, height: th * 0.3), cornerRadius: th * 0.15), with: .color(.white.opacity(0.22)))
        }
        if big {
            paper(f.minX - 40, f.minY + 60, 230, 290, -0.14, 0); paper(f.maxX + 50, f.maxY - 80, 240, 300, 0.1, 2); paper(f.minX + 180, f.maxY + 110, 260, 200, 0.05, 1)
            let cs: [UInt32] = [0xe8604a, 0xf5c93a, 0x4fb8a0, 0x4fa3dc, 0x9a7fd0]
            for (j, c) in cs.enumerated() { crayon(f.midX + 120 + Double(j) * 34, f.minY - 80 + Double(j % 2) * 14, 120, -1.35 + Double(j) * 0.07, c) }
            crayon(f.minX + 60, f.maxY + 70, 120, 0.3, 0xf28a3a); crayon(f.maxX - 100, f.maxY + 90, 120, -0.2, 0x4fb8a0)
            // 구경하는 곰과 블록
            let bx = f.minX > 150 ? f.minX * 0.45 : f.minX + 110, byy = f.minX > 150 ? f.midY + 120 : f.minY - 30
            ctx.thing(.bear, bx, byy, k: 62, t: T, sy: 1 + sin(T * 1.8) * 0.015)
            let gx = f.minX > 150 ? W - f.minX * 0.45 : f.maxX - 120, gy = f.minX > 150 ? f.minY + 150 : f.maxY + 190
            for (j, c) in [0x4fa3dc, 0xf5c93a, 0xe8604a].enumerated() {
                let r = CGRect(x: gx - 40 + Double(j % 2) * 56 - Double(j / 2) * 26, y: gy - Double(j / 2) * 58, width: 60, height: 60)
                ctx.fill(Path(roundedRect: r.offsetBy(dx: 0, dy: 6), cornerRadius: 10), with: .color(.black.opacity(0.12)))
                ctx.fill(Path(roundedRect: r, cornerRadius: 10), with: .color(Qd.C(UInt32(c)))); ctx.fill(Path(roundedRect: CGRect(x: r.minX, y: r.minY, width: 60, height: 12), cornerRadius: 6), with: .color(.white.opacity(0.3)))
            }
        } else {
            // 좁은 화면: 틀 밖으로 살짝 내민 종이와 크레파스
            paper(f.minX + f.width * 0.2, f.minY + 20, f.width * 0.42, 150, -0.08, 0); paper(f.maxX - f.width * 0.18, f.maxY - 30, f.width * 0.4, 160, 0.07, 2)
            crayon(f.minX + f.width * 0.72, f.minY - 4, 96, 0.06, 0x4fa3dc); crayon(f.minX + f.width * 0.3, f.maxY + 12, 96, -0.05, 0x4fb8a0); crayon(f.minX + f.width * 0.56, f.maxY + 16, 90, 0.04, 0xf5c93a)
        }
    }
}

extension Play {
    static let drawing = Play(id: "drawing", name: "자석 그림판", hint: "그리고, 도장을 찍고, 쓱 밀어 지워요.", make: { DrawingPlay() }) { g, t in
        let d = g.pen(50, 88, k: 10), dark = Qd.C(0x3a3f46), a = (t * 0.4).truncatingRemainder(dividingBy: 1)
        d.r(-4.0, -6.0, 8.0, 6.2, 0.9, Qd.C(0xc24a37)); d.r(-4.0, -6.2, 8.0, 6.2, 0.9, .coral); d.r(-3.3, -5.6, 6.6, 4.0, 0.4, Qd.C(0xc9cec9))
        let n = Int(min(1, a * 1.5) * 20)
        let pts: [(Double, Double)] = (0...max(1, n)).map { let q = Double($0) / 20 * TAU; return (cos(q - 1.57) * 1.25 - 0.9, -3.6 + sin(q - 1.57) * 1.25) }
        d.l(pts, dark, 0.36)
        if a > 0.7 { d.star(1.6, -3.6, 0.9, dark, 0) }
        d.r(-3.3, -1.05, 6.6, 0.36, 0.18, Qd.C(0xa84a36))
        let kx = -3.3 + (0.5 + 0.5 * sin(t * 1.2)) * 5.0
        d.r(kx, -1.4, 1.6, 1.05, 0.38, .mustard); d.eyes(kx + 0.8, -0.98, 0.3, 0.1); d.smile(kx + 0.8, -0.8, 0.14)
    }
}
