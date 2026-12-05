import SwiftUI

/// 미용실 — 머리카락이 가닥가닥인 덥수룩한 친구. 가위로 가닥을 가로질러 쓸면 그 자리에서 싹둑 잘려 떨어지고(천천히 다시 자란다),
/// 분무기로 톡 누르면 그 둘레가 물들고, 드라이기를 대고 있으면 가닥이 바람에 밀려나고, 리본은 누른 자리에 달린다.
/// 거울 단추를 누르면 친구가 거울을 보며 좋아하고 새 머리로 돌아온다.
final class SalonPlay: ToyModel {
    private struct Strand { var a: Double, maxLen: Double, len: Double; var c: Color; var bx = 0.0, by = 0.0, vx = 0.0, vy = 0.0 }
    private struct Piece { var x: Double, y: Double, dx: Double, dy: Double, vx: Double, vy: Double; var c: Color; var rot = 0.0, t = 0.0 }
    private struct Bow { var x: Double, y: Double; var c: Color; var t = 0.0 }      // 머리 가운데 기준, R 단위

    private var clock = Clock(), sparks = Sparks()
    private var W = 0.0, H = 0.0
    private var u: Double { min(W, H) }
    private var strands: [Strand] = [], pieces: [Piece] = [], bows: [Bow] = []
    private var tool = 0, dye = 0, bowC = 0, fingers: [Int: CGPoint] = [:]
    private var snip = 9.0, pick = 9.0, humT = 0.0, mirrorT = -1.0, poke = 9.0
    private let dyes: [Color] = [.coral, .mustard, .sky, .sage, .plum, Color(hex: 0xf29cb8)]
    private let naturals: [Color] = [Color(hex: 0x7a4a2a), Color(hex: 0x2f3b55), Color(hex: 0xe0a13a), Color(hex: 0xc9644f)]

    private var R: Double { min(W * 0.2, H * 0.135) }
    private var cx: Double { W / 2 }
    private var cy: Double { H * 0.34 }
    private var trayY: Double { H * 0.875 }
    private var ts: Double { clamp(u * 0.085, 30, 44) }
    private func toolX(_ i: Int) -> Double { W / 2 + (Double(i) - 1.5) * min(W * 0.23, ts * 3) }
    private var mirror: CGPoint { CGPoint(x: W - max(u * 0.14, 50), y: H * 0.2) }
    private var mirrorR: Double { max(u * 0.085, 32) }

    private func fresh() {
        let base = naturals.randomElement() ?? .walnut, n = 28
        strands = (0..<n).map { i in
            let a = Double.pi - 0.3 + (Double.pi + 0.6) * Double(i) / Double(n - 1)
            let m = abs(cos(a)) > 0.5 ? Double.random(in: 2.0...2.6) : Double.random(in: 0.4...0.55)   // 옆머리는 길게, 앞머리는 짧게
            return Strand(a: a, maxLen: m, len: m, c: base)
        }
        bows = []; pieces = []
    }

    /// 가닥 하나의 뿌리·굽은 점·끝
    private func shape(_ s: Strand) -> (CGPoint, CGPoint, CGPoint) {
        let L = s.len * R, ax = cx + cos(s.a) * R * 0.92, ay = cy + sin(s.a) * R * 0.92
        let sway = sin(clock.T * 1.5 + s.a * 3) * 0.05 * L
        let tip = CGPoint(x: ax + cos(s.a) * 0.35 * L + s.bx * L + sway, y: ay + L * (1 - min(0.8, abs(s.bx)) * 0.4) + s.by * L)
        return (CGPoint(x: ax, y: ay), CGPoint(x: ax + cos(s.a) * 0.6 * L + s.bx * L * 0.3, y: ay + L * 0.25), tip)
    }
    private func along(_ q: (CGPoint, CGPoint, CGPoint), _ t: Double) -> CGPoint {
        let a = (1 - t) * (1 - t), b = 2 * t * (1 - t), c = t * t
        return CGPoint(x: a * q.0.x + b * q.1.x + c * q.2.x, y: a * q.0.y + b * q.1.y + c * q.2.y)
    }
    private func crosses(_ a: CGPoint, _ b: CGPoint, _ c: CGPoint, _ d: CGPoint) -> Bool {
        func side(_ p: CGPoint, _ q: CGPoint, _ r: CGPoint) -> Double { Double((q.x - p.x) * (r.y - p.y) - (q.y - p.y) * (r.x - p.x)) }
        return side(a, b, c) * side(a, b, d) < 0 && side(c, d, a) * side(c, d, b) < 0
    }

    /// 손가락이 지나간 선(a→b)에 걸린 가닥을 그 자리에서 자른다
    private func cut(_ a: CGPoint, _ b: CGPoint) {
        var n = 0
        for i in strands.indices {
            let q = shape(strands[i])
            for j in 0..<6 where crosses(a, b, along(q, Double(j) / 6), along(q, Double(j + 1) / 6)) {
                let f = max(0.12, (Double(j) + 0.5) / 6), at = along(q, f)
                guard strands[i].len * f > 0.14, strands[i].len * (1 - f) > 0.05 else { break }
                pieces.append(Piece(x: Double(at.x), y: Double(at.y), dx: Double(q.2.x - at.x), dy: Double(q.2.y - at.y),
                                    vx: Double.random(in: -40...40), vy: -60, c: strands[i].c))
                strands[i].len *= f; n += 1
                break
            }
        }
        if n > 0 { S.click(true); S.tick(n); Haptic.buzz(6); snip = 0 }
        if pieces.count > 60 { pieces.removeFirst(pieces.count - 60) }
    }

    private func spray(_ p: CGPoint, sound: Bool) {
        let c = dyes[dye % dyes.count]
        for i in strands.indices {
            let q = shape(strands[i])
            if [0.1, 0.5, 0.95].contains(where: { let m = along(q, $0); return hypot(Double(m.x - p.x), Double(m.y - p.y)) < R * 0.7 }) { strands[i].c = c }
        }
        for _ in 0..<5 { sparks.add(3, Double(p.x), Double(p.y), vx: Double.random(in: -90...90), vy: Double.random(in: -160...(-20)), life: 0.6, c: c) }
        if sound { S.splash(0.35); Haptic.buzz(5) }
    }

    func tick(_ date: Date, _ size: CGSize) {
        W = Double(size.width); H = Double(size.height)
        if strands.isEmpty { fresh() }
        let dt = clock.step(date); sparks.tick(dt)
        snip += dt; pick += dt; poke += dt
        let blow = tool == 2 ? fingers.values.first : nil
        if blow != nil { humT += dt; if humT > 0.11 { humT = 0; S.squish(0.22) } }
        for i in strands.indices {
            strands[i].len = min(strands[i].maxLen, strands[i].len + strands[i].maxLen * dt / 26)     // 천천히 다시 자란다
            var fx = 0.0, fy = 0.0
            if let b = blow {
                let tip = shape(strands[i]).2, dx = Double(tip.x - b.x), dy = Double(tip.y - b.y) + ts, d = max(1, hypot(dx, dy))
                let f = 16 / (1 + pow(d / (R * 1.3), 2))
                fx = dx / d * f; fy = dy / d * f - f * 0.3
            }
            strands[i].vx += (fx - 30 * strands[i].bx - 5 * strands[i].vx) * dt; strands[i].vy += (fy - 30 * strands[i].by - 5 * strands[i].vy) * dt
            strands[i].bx = clamp(strands[i].bx + strands[i].vx * dt, -1.2, 1.2); strands[i].by = clamp(strands[i].by + strands[i].vy * dt, -1.2, 0.3)
        }
        for i in pieces.indices { pieces[i].t += dt; pieces[i].vy += 700 * dt; pieces[i].x += pieces[i].vx * dt; pieces[i].y += pieces[i].vy * dt; pieces[i].rot += dt * 3 }
        pieces.removeAll { $0.y > H + 80 }
        for i in bows.indices { bows[i].t += dt }
        if mirrorT >= 0 {
            mirrorT += dt
            if Int(mirrorT * 5) != Int((mirrorT - dt) * 5) { sparks.add(0, cx + Double.random(in: -2...2) * R, cy + Double.random(in: -1.5...1.5) * R, vy: -60, life: 0.8, c: .white) }
            if mirrorT > 2.6 { mirrorT = -1; fresh(); S.pop() }
        }
    }

    // MARK: 그리기

    private func drawBow(_ ctx: GraphicsContext, _ x: Double, _ y: Double, _ s: Double, _ c: Color) {
        let d = ctx.pen(x, y, k: s)
        d.p([(0, 0), (-1, -0.6), (-1, 0.6)], c); d.p([(0, 0), (1, -0.6), (1, 0.6)], c)
        d.p([(-0.15, 0.1), (-0.55, 1.0), (-0.05, 0.75)], c); d.p([(0.15, 0.1), (0.55, 1.0), (0.05, 0.75)], c)
        d.e(0, 0, 0.28, 0.28, .cream)
    }

    /// 0 가위, 1 분무기, 2 드라이기, 3 리본
    private func drawTool(_ ctx: GraphicsContext, _ i: Int, _ x: Double, _ y: Double, _ s: Double) {
        let d = ctx.pen(x, y, k: s), steel = Color(hex: 0x9aa3ab)
        switch i {
        case 0:
            let o = 0.28 + (snip < 0.2 ? -0.22 * sin(snip / 0.2 * .pi) : sin(clock.T * 3) * 0.04)
            for sg in [-1.0, 1.0] {
                let b = d.turned(0, 0.1, sg * o)
                b.l([(0, 0.25), (0, -0.95)], steel, 0.16)
                b.g.stroke(ellipsePath(sg * 0.18 * s, 0.6 * s, 0.26 * s, 0.3 * s), with: .color(.coral), lineWidth: 0.13 * s)
            }
            d.e(0, 0.1, 0.08, 0.08, .ink)
        case 1:
            d.r(-0.42, -0.15, 0.84, 1.1, 0.22, dyes[dye % dyes.count]); d.r(-0.42, 0.3, 0.84, 0.2, 0, .white.opacity(0.35))
            d.r(-0.15, -0.5, 0.3, 0.4, 0.05, .cream); d.r(-0.55, -0.85, 0.85, 0.36, 0.1, .ink); d.r(0.2, -0.55, 0.14, 0.4, 0.05, .ink)
        case 2:
            d.r(0.1, -0.1, 0.36, 1.0, 0.14, Color(hex: 0x7a62b0)); d.e(0.15, -0.4, 0.6, 0.5, .plum)
            d.p([(-0.2, -0.75), (-1.0, -0.62), (-1.0, -0.18), (-0.2, -0.05)], .plum); d.r(-1.08, -0.68, 0.16, 0.56, 0.05, .ink)
            d.e(0.2, -0.4, 0.22, 0.22, .cream)
        default: drawBow(ctx, x, y, s * 0.75, dyes[bowC % dyes.count])
        }
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        Backdrops.room(ctx, W, H, wall: 0xf6e6e0, floor: 0xd9c3a5, floorY: 0.78)
        let looking = mirrorT >= 0
        // 거울(단추) — 볼 때는 친구 뒤로 크게 선다
        if looking {
            let g = min(1, mirrorT * 4)
            ctx.fill(ellipsePath(cx, cy + R * 0.5, R * 3.1 * g, R * 3.4 * g), with: .color(.mustard))
            ctx.fill(ellipsePath(cx, cy + R * 0.5, R * 2.85 * g, R * 3.15 * g), with: .color(Color(hex: 0xd3ecf5)))
            ctx.fill(ellipsePath(cx - R * 1.2, cy - R * 1.1, R * 0.3 * g, R * 0.9 * g, 0.5), with: .color(.white.opacity(0.6)))
        }
        let mp = mirror, mr = mirrorR * (1 + sin(clock.T * 2) * 0.03)
        ctx.fill(ellipsePath(Double(mp.x), Double(mp.y) + mr * 1.2, mr * 0.22, mr * 0.5), with: .color(.beech))
        ctx.fill(ellipsePath(Double(mp.x), Double(mp.y), mr * 0.86, mr), with: .color(.mustard))
        ctx.fill(ellipsePath(Double(mp.x), Double(mp.y), mr * 0.68, mr * 0.82), with: .color(Color(hex: 0xd3ecf5)))
        ctx.fill(ellipsePath(Double(mp.x) - mr * 0.25, Double(mp.y) - mr * 0.3, mr * 0.1, mr * 0.3, 0.5), with: .color(.white.opacity(0.7)))
        // 친구: 가운, 얼굴
        let hop = looking ? abs(sin(mirrorT * 6)) * R * 0.12 : 0, sq = sin(poke * 18) * exp(-poke * 5) * 0.06
        var g = ctx
        g.translateBy(x: 0, y: -hop)
        g.volume(CGRect(x: cx - R * 2, y: cy - R, width: R * 4, height: R * 4)) { l in
            let d = l.pen(cx, cy, k: R)
            d.p([(-0.7, 0.7), (0.7, 0.7), (1.7, 2.6), (-1.7, 2.6)], .cream); d.r(-1.7, 2.3, 3.4, 0.4, 0.2, .cream)
            for j in 0..<3 { d.e(0, 1.3 + Double(j) * 0.4, 0.07, 0.07, .sky) }
            d.e(0, 0, 1 + sq, 1 - sq, Color(hex: 0xf7d9b9))
            for sg in [-1.0, 1.0] { d.e(sg * 0.98, 0.1, 0.16, 0.22, Color(hex: 0xf7d9b9)) }
        }
        let f = g.pen(cx, cy, k: R)
        if looking { for sg in [-1.0, 1.0] { f.l([(sg * 0.34 - 0.12, 0.12), (sg * 0.34, 0.02), (sg * 0.34 + 0.12, 0.12)], .ink, 0.05) } }
        else { f.eyes(0, 0.1, 0.34, 0.09) }
        f.smile(0, 0.42, looking ? 0.26 : 0.18); f.blush(0, 0.36, 0.58)
        // 머리카락
        for s in strands {
            let q = shape(s)
            var p = Path(); p.move(to: q.0); p.addQuadCurve(to: q.2, control: q.1)
            g.stroke(p, with: .color(s.c), style: StrokeStyle(lineWidth: R * 0.17, lineCap: .round))
            g.stroke(p, with: .color(.white.opacity(0.16)), style: StrokeStyle(lineWidth: R * 0.05, lineCap: .round))
        }
        for b in bows { drawBow(g, cx + b.x * R, cy + b.y * R, R * 0.26 * (1 + sin(min(b.t, 0.3) / 0.3 * .pi) * 0.4), b.c) }
        for pc in pieces {
            var p = Path(); p.move(to: CGPoint(x: pc.x, y: pc.y)); p.addLine(to: CGPoint(x: pc.x + pc.dx * cos(pc.rot), y: pc.y + pc.dy * cos(pc.rot)))
            ctx.stroke(p, with: .color(pc.c), style: StrokeStyle(lineWidth: R * 0.17, lineCap: .round))
        }
        // 쟁반과 도구
        let half = abs(toolX(3) - toolX(0)) / 2 + ts * 1.5
        Backdrops.tray(ctx, CGRect(x: W / 2 - half, y: trayY - ts * 1.25, width: half * 2, height: ts * 2.5))
        for i in 0..<4 {
            let sel = tool == i, x = toolX(i)
            if sel { ctx.fill(ellipsePath(x, trayY, ts * 1.15, ts * 1.15), with: .color(.white.opacity(0.75))) }
            if sel, !fingers.isEmpty { continue }
            let up = sel ? ts * 0.15 + sin(pick * 20) * exp(-pick * 6) * ts * 0.3 : 0
            ctx.volume(CGRect(x: x - ts, y: trayY - ts, width: ts * 2, height: ts * 2)) { l in drawTool(l, i, x, trayY - up, ts * 0.8) }
        }
        for p in fingers.values {
            let x = Double(p.x), y = Double(p.y) - ts * 1.1
            ctx.volume(CGRect(x: x - ts, y: y - ts, width: ts * 2, height: ts * 2)) { l in drawTool(l, tool, x, y, ts) }
            if tool == 2 { for j in 0..<3 { ctx.fill(ellipsePath(x - ts * (1.4 + Double(j) * 0.5 + (clock.T * 3).truncatingRemainder(dividingBy: 0.5)), y - ts * 0.4, ts * 0.12, ts * 0.05), with: .color(.white.opacity(0.7))) } }
        }
        sparks.draw(ctx)
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        let x = Double(p.x), y = Double(p.y)
        switch phase {
        case .began:
            if let i = (0..<4).first(where: { hypot(x - toolX($0), y - trayY) < ts * 1.3 }) {
                if i == tool { if i == 1 { dye += 1 } else if i == 3 { bowC += 1 } }       // 다시 누르면 색이 바뀐다
                tool = i; pick = 0; S.thock(); Haptic.buzz(5); return
            }
            if hypot(x - Double(mirror.x), y - Double(mirror.y)) < mirrorR * 1.4 {
                guard mirrorT < 0 else { S.pop(); return }
                mirrorT = 0; Cheer.win(&sparks, cx, cy); sparks.hearts(cx, cy - R * 1.4)
                return
            }
            guard mirrorT < 0 else { S.pop(); sparks.hearts(x, y, n: 1); return }
            fingers[id] = p
            switch tool {
            case 0: snip = 0; S.click(false); cut(CGPoint(x: x - 16, y: y), CGPoint(x: x + 16, y: y))
            case 1: spray(p, sound: true)
            case 2: S.squish(0.5); Haptic.buzz(4)
            default:
                guard hypot(x - cx, y - cy - R * 0.6) < R * 3 else { S.pop(); return }
                bows.append(Bow(x: (x - cx) / R, y: (y - cy) / R, c: dyes[bowC % dyes.count])); bowC += 1
                if bows.count > 7 { bows.removeFirst() }
                Cheer.good(bows.count); poke = 0
                fingers[id] = nil
            }
        case .moved:
            guard let prev = fingers[id] else { return }
            fingers[id] = p
            if tool == 0 { cut(prev, p) } else if tool == 1, hypot(x - Double(prev.x), y - Double(prev.y)) > 6 { spray(p, sound: false) }
        case .ended: fingers[id] = nil
        }
    }
}

extension Play {
    static let salon = Play(id: "salon", name: "미용실", hint: "머리를 자르고 물들이고 리본을 달아요.", make: { SalonPlay() }) { g, t in
        let d = g.pen(50, 52, k: 24)
        for i in 0..<9 {
            let a = Double.pi - 0.3 + (Double.pi + 0.6) * Double(i) / 8, long = abs(cos(a)) > 0.5 ? 1.3 : 0.4
            d.l([(cos(a) * 0.9, sin(a) * 0.9), (cos(a) * 1.15 + sin(t * 2 + Double(i)) * 0.05, sin(a) * 0.9 + long)], [.coral, .mustard, .sky][i % 3], 0.3)
        }
        d.e(0, 0, 0.95, 0.95, Color(hex: 0xf7d9b9)); d.eyes(0, 0.05, 0.32, 0.09); d.smile(0, 0.38, 0.18); d.blush(0, 0.32, 0.55)
        let o = 0.3 + sin(t * 4) * 0.2
        for sg in [-1.0, 1.0] { d.turned(1.25, 0.6, sg * o).l([(0, 0.3), (0, -0.7)], Color(hex: 0x9aa3ab), 0.12) }
    }
}
