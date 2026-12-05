import SwiftUI

/// 모래 놀이: 뒷마당의 모래 상자. 모래는 높낮이·젖음 격자로 기억한다.
/// 삽을 끌면 고랑이 파이고 퍼낸 모래가 양동이로 날아가 쌓인다. 틀(양동이·별·거북·성탑)을 모래 위에 끌어다 놓으면 뒤집히며 쿵,
/// 톡 치면 들리면서 찍힌 모래 모양이 나타난다. 손가락으로 톡톡 두드리면 납작해지고, 끌면 모래에 그림이 그려진다.
/// 조개·깃발로 꾸미고(모래성 위에도 꽂힌다), 물뿌리개로 모래를 적시면 짙어진다. 게가 지나가다 이것저것 툭툭 건드린다.
final class SandboxPlay: ToyModel {
    private struct Tool { var x = 0.0, y = 0.0, vx = 0.0, vy = 0.0, a = 0.0, wig = 9.0; var held: Int?; var placed = false, fx = 0.0, fy = 0.0, flip = 9.0 }
    private struct Shape { var kind: Int; var fx: Double, fy: Double; var full = 1.0, pop = 0.0, wig = 9.0; var squash = 0 }
    private struct Deco { var kind: Int; var fx = 0.0, fy = 0.0, x = 0.0, y = 0.0, pop = 0.0, wig = 9.0; var held: Int? }
    private struct Blob { var x: Double, y: Double; var t = 0.0 }
    private static let gx = 30
    private static let moldC: [UInt32] = [0, 0x4fa3dc, 0, 0, 0xe8604a, 0x4fb8a0, 0x9a7fd0, 0]
    private static let flagC: [UInt32] = [0xe8604a, 0x4fa3dc, 0xf5c93a]

    private var clock = Clock(), sparks = Sparks()
    private var W = 0.0, H = 0.0, gy = 20
    private var h: [Double] = [], wet: [Double] = []
    private var tools = [Tool](repeating: Tool(), count: 8), shapes: [Shape] = [], decos: [Deco] = [], blobs: [Blob] = []
    private var level = 0.0, levelShow = N2.Spring(), dug = 0.0, grain = 0.0, pour = 0.0, nextDeco = [0, 3]
    private var fingers: [Int: CGPoint] = [:], pats: [(p: CGPoint, t: Double)] = [], won = false
    private var crab = (x: 0.0, y: 0.0, dir: 1.0, pause: 1.0, bump: 9.0, tap: 9.0)

    private var wide: Bool { W > H * 1.15 }
    private var pad: Bool { N2.pad(W, H) }
    private var box: CGRect {
        if wide { let w = min(W * 0.62, 820), hh = min(H * 0.86, 620); return CGRect(x: (W - w) / 2, y: max(H * 0.11, (H - hh) / 2 + H * 0.02), width: w, height: hh) }
        let w = min(W - 24, 780), hh = min(H * 0.56, 640); return CGRect(x: (W - w) / 2, y: H * (pad ? 0.15 : 0.115), width: w, height: hh)
    }
    private var ts: Double { wide ? clamp((H * 0.86) / 4.3, 62, 112) : clamp(min(W - 24, 780) / 4.4, 70, 116) }
    private var cell: Double { box.width / Double(Self.gx) }
    private func slot(_ i: Int) -> CGPoint {
        let b = box, t = ts
        if wide { let x = i < 4 ? b.minX - 26 - t * 0.56 : b.maxX + 26 + t * 0.56; return CGPoint(x: x, y: b.midY + (Double(i % 4) - 1.5) * min(t * 1.12, b.height / 4)) }
        return CGPoint(x: b.midX + (Double(i % 4) - 1.5) * min(t * 1.16, b.width / 4), y: b.maxY + 34 + t * 0.6 + Double(i / 4) * t * 1.14)
    }
    private func pt(_ fx: Double, _ fy: Double) -> CGPoint { CGPoint(x: box.minX + fx * box.width, y: box.minY + fy * box.height) }
    private func inBox(_ p: CGPoint, _ m: Double = 0) -> Bool { box.insetBy(dx: m, dy: m).contains(p) }

    /// 모래 격자에 붓질: r 안의 칸을 f로 바꾼다
    private func stamp(_ p: CGPoint, _ r: Double, _ f: (inout Double, inout Double, Double) -> Void) {
        let c = cell, b = box, cx = Int((p.x - b.minX) / c), cy = Int((p.y - b.minY) / c), n = Int(r / c) + 1
        let y0 = max(0, cy - n), y1 = min(gy - 1, cy + n), x0 = max(0, cx - n), x1 = min(Self.gx - 1, cx + n)
        guard y0 <= y1, x0 <= x1 else { return }
        for j in y0...y1 { for i in x0...x1 {
            let d = hypot((Double(i) + 0.5) * c + b.minX - p.x, (Double(j) + 0.5) * c + b.minY - p.y)
            if d < r, j * Self.gx + i < h.count { f(&h[j * Self.gx + i], &wet[j * Self.gx + i], d / r) }
        } }
    }
    private func dust(_ p: CGPoint, _ n: Int, _ v: Double = 140) { for _ in 0..<n { sparks.add(4, p.x + Double.random(in: -10...10), p.y, vx: Double.random(in: -v...v), vy: Double.random(in: -v * 1.4 ... -v * 0.4), life: 0.6, c: Color(hex: [0xf1dca7, 0xe2c583, 0xf8e8b8].randomElement() ?? 0xf1dca7), size: 0.5) } }

    func tick(_ date: Date, _ size: CGSize) {
        let changed = abs(W - size.width) > 1 || abs(H - size.height) > 1
        W = size.width; H = size.height
        if changed {
            gy = max(8, Int(box.height / cell))
            h = Array(repeating: 0, count: Self.gx * gy); wet = h
            for i in tools.indices where tools[i].held == nil { let s = tools[i].placed ? pt(tools[i].fx, tools[i].fy) : slot(i); tools[i].x = s.x; tools[i].y = s.y }
            if crab.x == 0 { crab.x = box.minX - 40; crab.y = box.midY }
            if N2.demo > 0, N2.demo < 90, shapes.isEmpty {                // (확인용) 놀던 모습
                level = 2; levelShow.x = 2; levelShow.to = 2
                for q in 0..<40 { let t = Double(q) / 39; stamp(pt(0.12 + t * 0.5, 0.2 + sin(t * 5) * 0.06), cell * 1.7) { hh, _, d in if d < 0.6 { hh = -1 } else if hh > -0.5 { hh = max(hh, 0.4) } } }
                for q in 0..<14 { stamp(pt(0.7 + cos(Double(q)) * 0.1, 0.3 + sin(Double(q) * 1.3) * 0.08), cell * 2.6) { _, w, _ in w = 0.9 } }
                shapes = [Shape(kind: 0, fx: 0.25, fy: 0.62), Shape(kind: 1, fx: 0.72, fy: 0.78), Shape(kind: 3, fx: 0.55, fy: 0.5)]
                decos = [Deco(kind: 3, fx: 0.25, fy: 0.62), Deco(kind: 0, fx: 0.42, fy: 0.84), Deco(kind: 1, fx: 0.85, fy: 0.55)]
                tools[5].placed = true; tools[5].fx = 0.8; tools[5].fy = 0.3; let s = pt(0.8, 0.3); tools[5].x = s.x; tools[5].y = s.y; tools[5].flip = 1
                crab.x = box.minX + box.width * 0.42; crab.y = box.minY + box.height * 0.36; crab.pause = 0
                if N2.demo == 2 { shapes.append(Shape(kind: 2, fx: 0.42, fy: 0.3)); tools[2].held = -1; let c = pt(0.6, 0.66); tools[2].x = c.x; tools[2].y = c.y }
            }
        }
        let dt = clock.step(date), T = clock.T; sparks.tick(dt)
        grain += dt; levelShow.to = level; levelShow.step(dt, k: 220, d: 12); crab.bump += dt; crab.tap += dt
        for i in pats.indices { pats[i].t += dt }; pats.removeAll { $0.t > 0.5 }
        for i in shapes.indices { shapes[i].pop += dt; shapes[i].wig += dt }
        for i in decos.indices { decos[i].pop += dt; decos[i].wig += dt }
        for i in wet.indices where wet[i] > 0 { wet[i] = max(0, wet[i] - dt * 0.012) }
        for i in tools.indices {
            tools[i].wig += dt; tools[i].flip += dt
            if tools[i].held == nil {
                let s = tools[i].placed ? pt(tools[i].fx, tools[i].fy) : slot(i)
                tools[i].vx += ((s.x - tools[i].x) * 200 - tools[i].vx * 20) * dt; tools[i].vy += ((s.y - tools[i].y) * 200 - tools[i].vy * 20) * dt
                tools[i].x += tools[i].vx * dt; tools[i].y += tools[i].vy * dt
            }
            let ta = tools[i].held != nil ? clamp(tools[i].vx * 0.0007, -0.35, 0.35) + (i == 2 && inBox(CGPoint(x: tools[i].x, y: tools[i].y)) ? -0.6 : 0) : 0
            tools[i].a += (ta - tools[i].a) * min(1, dt * 10)
        }
        // 물뿌리개: 모래 위에 있으면 기울어 물이 떨어진다
        if tools[2].held != nil, inBox(CGPoint(x: tools[2].x, y: tools[2].y)) {
            pour += dt
            let sp = CGPoint(x: tools[2].x - ts * 0.62, y: tools[2].y - ts * 0.1), land = CGPoint(x: sp.x - ts * 0.1, y: sp.y + ts * 0.7)
            sparks.add(3, sp.x + Double.random(in: -4...4), sp.y, vx: Double.random(in: -50 ... -10), vy: 60, life: 0.35, c: Color(hex: 0x8ecdea), size: 0.8)
            stamp(land, cell * 2.4) { _, w, d in w = min(1, w + dt * 2.2 * (1 - d * 0.6)) }
            if pour > 0.13 { pour = 0; S.drop(PENTA[Int.random(in: 4...8)] * 1.5, 0.22) }
        }
        for i in blobs.indices { blobs[i].t += dt / 0.45 }
        for bl in blobs where bl.t >= 1 { level = min(4, level + 1); levelShow.v += 4; tools[1].wig = 0; S.drum(105 + level * 12, 0.45); S.crunch(0.3); Haptic.buzz(6); if level == 4 { S.glass(PENTA[7], 0.5) } }
        blobs.removeAll { $0.t >= 1 }
        // 게
        if crab.pause > 0 { crab.pause -= dt } else {
            crab.x += crab.dir * (crab.tap < 1 ? 150 : 34) * dt; crab.y += sin(T * 0.7) * 6 * dt
            let b = box
            if crab.x > b.maxX - 24 { crab.dir = -1; crab.pause = Double.random(in: 0.5...2.5) } else if crab.x < b.minX + 24, crab.dir < 0 { crab.dir = 1; crab.pause = Double.random(in: 0.5...2.5); crab.y = b.minY + b.height * Double.random(in: 0.2...0.85) }
            if crab.bump > 0.8 {
                for i in shapes.indices { let s = pt(shapes[i].fx, shapes[i].fy); if hypot(s.x - crab.x, s.y - crab.y) < ts * 0.5 { shapes[i].wig = 0; crab.bump = 0; crab.dir *= -1; crab.y += crab.y > s.y ? 26 : -26; S.knock(.cork, 0.7); S.boing(PENTA[2], 0.3); dust(s, 5, 80); break } }
                for i in tools.indices where tools[i].placed { let s = pt(tools[i].fx, tools[i].fy); if hypot(s.x - crab.x, s.y - crab.y) < ts * 0.5, crab.bump > 0.8 { tools[i].wig = 0; crab.bump = 0; crab.dir *= -1; S.knock(.cork, 0.7) } }
                for i in decos.indices where decos[i].held == nil { let s = pt(decos[i].fx, decos[i].fy); if hypot(s.x - crab.x, s.y - crab.y) < 24 { decos[i].wig = 0; decos[i].fx = clamp(decos[i].fx + crab.dir * 12 / box.width, 0.04, 0.96); crab.bump = 0.4; S.tick(1) } }
            }
            crab.y = clamp(crab.y, box.minY + 30, box.maxY - 14)
        }
        if !won, shapes.count >= 4 { won = true; Cheer.win(&sparks, box.midX, box.midY) } else if shapes.count < 3 { won = false }
    }

    // MARK: 그림

    private func sandShape(_ ctx: GraphicsContext, _ s: Shape, _ p: CGPoint) {
        let k = ts * 0.5, e = min(1, s.pop / 0.35), sq = 1 - Double(s.squash) * 0.26
        let top = Color(hex: 0xf9eabd), mid = Color(hex: 0xecd092), side = Color(hex: 0xd9b976), f = s.full * sq
        N2.shadow(ctx, p.x + k * 0.12, p.y + k * 0.1, k * 0.95, 0.16)
        var g = ctx; g.translateBy(x: p.x, y: p.y); g.rotate(by: .radians(N2.wob(s.wig, 0.5, 22) * 0.09))
        g.scaleBy(x: 1 + (1 - N2.back(e)) * 0.25 + (1 - sq) * 0.3, y: N2.back(e))
        let d = Pen(g: g, k: k)
        switch s.kind {
        case 0:
            d.e(0, 0, 0.82, 0.24, side); d.p([(-0.82, 0), (0.82, 0), (0.56, -1.05 * f), (-0.56, -1.05 * f)], mid); d.p([(0.3, 0), (0.82, 0), (0.56, -1.05 * f), (0.22, -1.05 * f)], side)
            for q in [0.33, 0.66] { d.l([(-0.82 + 0.26 * q, -1.05 * f * q), (0.82 - 0.26 * q, -1.05 * f * q)], top.opacity(0.7), 0.05) }
            d.e(0, -1.05 * f, 0.56, 0.17, top)
        case 1:
            var a = g; a.scaleBy(x: 1, y: 0.62); let sd = Pen(g: a, k: k)
            sd.star(0, 0.1, 0.95, side); sd.star(0, -0.36 * f, 0.95, top)
            var fc = a; fc.translateBy(x: 0, y: -0.36 * f * k); let fp = Pen(g: fc, k: k)
            for q in [-1.0, 1.0] { fp.e(q * 0.2, -0.08, 0.06, 0.08, side) }; fp.l([(-0.14, 0.14), (0, 0.22), (0.14, 0.14)], side, 0.05)
        case 2:
            for (x, y) in [(-0.6, -0.42), (0.6, -0.42), (-0.62, 0.1), (0.62, 0.1)] { d.e(x, y, 0.24, 0.15, side, x * y > 0 ? 0.6 : -0.6) }
            d.e(-0.92, -0.2 * f, 0.24, 0.2, mid); for q in [-0.07, 0.07] { d.e(-1.0, -0.22 * f + q, 0.03, 0.03, side) }
            d.e(0, 0, 0.74, 0.46, side); d.e(0, -0.3 * f, 0.7, 0.44, top)
            for (x, y) in [(0.0, -0.3), (-0.34, -0.36), (0.34, -0.36), (-0.2, -0.1), (0.2, -0.1), (0.0, -0.52)] { d.e(x, y * (0.4 + f * 0.6), 0.13, 0.085, mid) }
        default:
            d.e(0, 0, 0.56, 0.18, side); d.r(-0.52, -1.5 * f, 1.04, 1.5 * f, 0.04, mid); d.r(0.16, -1.5 * f, 0.36, 1.5 * f, 0.04, side)
            d.e(0, -1.5 * f, 0.52, 0.15, top)
            for x in [-0.4, 0.0, 0.4] { d.r(x - 0.13, -1.5 * f - 0.26, 0.26, 0.26, 0.04, x > 0.2 ? mid : top) }
            d.r(-0.15, -0.5 * f, 0.3, 0.5 * f, 0.14, side); d.r(-0.08, -1.05 * f, 0.16, 0.2 * f, 0.07, side)
        }
    }

    /// 틀·삽·물뿌리개. up이면 뒤집혀 모래에 엎어진 모습
    private func toolArt(_ g: GraphicsContext, _ i: Int, _ k: Double, _ T: Double, up: Bool) {
        let d = Pen(g: g, k: k), c = Self.moldC[i]
        switch i {
        case 0:                                                         // 삽
            d.r(-0.09, -1.0, 0.18, 1.1, 0.08, Color(hex: 0xddb987)); d.r(-0.3, -1.12, 0.6, 0.2, 0.1, .coral)
            d.p([(-0.42, 0.0), (0.42, 0.0), (0.36, 0.7), (0, 0.92), (-0.36, 0.7)], .coral); d.p([(-0.3, 0.08), (-0.1, 0.08), (-0.08, 0.72), (-0.26, 0.62)], .white.opacity(0.3))
        case 1:                                                         // 양동이
            if up { d.p([(-0.56, -1.05), (0.56, -1.05), (0.8, 0), (-0.8, 0)], Color(hex: c)); d.r(-0.86, -0.14, 1.72, 0.18, 0.08, shade(c, -0.15)); d.e(0, -1.05, 0.56, 0.14, shade(c, 0.2)); d.p([(-0.4, -1.0), (-0.22, -1.0), (-0.36, -0.2), (-0.58, -0.2)], .white.opacity(0.25)) }
            else {
                d.arc(0, -0.95, 0.72, shade(c, -0.25), 0.07)
                d.p([(-0.8, -1.0), (0.8, -1.0), (0.56, 0.05), (-0.56, 0.05)], Color(hex: c)); d.p([(-0.62, -0.9), (-0.42, -0.9), (-0.32, -0.02), (-0.46, -0.02)], .white.opacity(0.25))
                d.e(0, -1.0, 0.8, 0.2, shade(c, -0.25))
                let lv = max(0, levelShow.x) / 4
                if lv > 0.02 { var cl = g; cl.clip(to: ellipsePath(0, -1.0 * k, 0.76 * k, 0.4 * k)); let p = Pen(g: lv > 0.9 ? g : cl, k: k); p.e(0, -1.0, 0.72, 0.17, Color(hex: 0xe2c583)); p.dome(0, -1.0, 0.66 * min(1, lv * 1.3), 0.5 * lv, Color(hex: 0xf1dca7)) }
                d.r(-0.86, -1.08, 1.72, 0.16, 0.08, shade(c, 0.12))
            }
        case 2:                                                         // 물뿌리개
            d.p([(-0.5, -0.5), (-1.1, -0.86), (-1.0, -1.0), (-0.42, -0.72)], Color(hex: 0x3fa08c)); d.e(-1.08, -0.94, 0.16, 0.2, Color(hex: 0x3fa08c), 0.5)
            g.stroke(ellipsePath(0.62 * k, -0.5 * k, 0.3 * k, 0.36 * k), with: .color(Color(hex: 0x3fa08c)), lineWidth: 0.13 * k)
            d.r(-0.58, -0.98, 1.16, 1.0, 0.16, .sage); d.r(-0.58, -0.98, 1.16, 0.16, 0.08, Color(hex: 0x7fd0bb)); d.r(-0.44, -0.74, 0.16, 0.62, 0.08, .white.opacity(0.25))
            d.e(0.1, -0.42, 0.2, 0.2, .mustard); for q in 0..<5 { let a = Double(q) * TAU / 5; d.e(0.1 + cos(a) * 0.2, -0.42 + sin(a) * 0.2, 0.11, 0.11, Color(hex: 0xfbf6ec)) }; d.e(0.1, -0.42, 0.1, 0.1, .mustard)
        case 4:                                                         // 별 틀
            d.star(0, -0.5, 0.92, shade(c, -0.2)); d.star(0, -0.58, 0.92, Color(hex: c))
            if up { d.e(0, -0.58, 0.14, 0.14, shade(c, 0.25)) } else { d.star(0, -0.58, 0.64, shade(c, -0.28)); d.star(0, -0.54, 0.6, shade(c, -0.12)) }
        case 5:                                                         // 거북 틀
            for (x, y) in [(-0.6, -0.86), (0.6, -0.86), (-0.62, -0.26), (0.62, -0.26)] { d.e(x, y, 0.24, 0.16, Color(hex: c), x * (y + 0.5) > 0 ? 0.6 : -0.6) }
            d.e(-0.9, -0.56, 0.24, 0.2, Color(hex: c)); d.e(0, -0.5, 0.76, 0.5, shade(c, -0.2)); d.e(0, -0.56, 0.76, 0.5, Color(hex: c))
            if up { for (x, y) in [(0.0, -0.56), (-0.36, -0.62), (0.36, -0.62), (0, -0.84), (0, -0.3)] { d.e(x, y, 0.14, 0.09, shade(c, 0.22)) } } else { d.e(0, -0.56, 0.56, 0.34, shade(c, -0.28)); d.e(0, -0.52, 0.52, 0.3, shade(c, -0.12)) }
        default:                                                        // 성탑 틀
            if up { d.r(-0.56, -1.5, 1.12, 1.5, 0.06, Color(hex: c)); for x in [-0.42, 0.0, 0.42] { d.r(x - 0.14, -1.76, 0.28, 0.3, 0.05, Color(hex: c)) }; d.r(-0.62, -0.14, 1.24, 0.18, 0.08, shade(c, -0.15)); d.r(-0.42, -1.4, 0.16, 1.1, 0.08, .white.opacity(0.22)) }
            else { d.r(-0.56, -1.3, 1.12, 1.35, 0.1, Color(hex: c)); d.r(-0.42, -1.1, 0.16, 1.0, 0.08, .white.opacity(0.22)); d.e(0, -1.3, 0.56, 0.16, shade(c, -0.28)); d.r(-0.62, -1.38, 1.24, 0.15, 0.07, shade(c, 0.12)) }
        }
    }
    private func decoArt(_ g: GraphicsContext, _ kind: Int, _ k: Double, _ T: Double) {
        let d = Pen(g: g, k: k)
        if kind >= 3 { d.r(-0.04, -1.5, 0.08, 1.5, 0.03, Color(hex: 0x8a6238)); let w = sin(T * 4 + Double(kind)) * 0.08; d.p([(0.04, -1.5), (0.8, -1.26 + w), (0.04, -1.0)], Color(hex: Self.flagC[kind - 3])); d.e(0, -1.52, 0.07, 0.07, .mustard); return }
        switch kind {
        case 0: d.dome(0, 0, 0.6, 0.62, Color(hex: 0xf5aab6)); for a in [-0.9, -0.45, 0.0, 0.45, 0.9] { d.l([(0, -0.02), (sin(a) * 0.54, -cos(a) * 0.56)], Color(hex: 0xd98a96), 0.05) }; d.r(-0.24, -0.08, 0.48, 0.14, 0.07, Color(hex: 0xd98a96))
        case 1: d.e(0, -0.3, 0.5, 0.32, Color(hex: 0xfbf3e2)); d.e(0.08, -0.32, 0.3, 0.2, Color(hex: 0xf2c9a8)); d.e(0.14, -0.33, 0.13, 0.09, Color(hex: 0xfbf3e2)); d.p([(-0.44, -0.3), (-0.74, -0.2), (-0.44, -0.14)], Color(hex: 0xfbf3e2))
        default: for q in 0..<5 { let a = Double(q) * TAU / 5 - .pi / 2; d.e(cos(a) * 0.3, -0.3 + sin(a) * 0.3, 0.26, 0.13, Color(hex: 0xf28a3a), a) }; d.e(0, -0.3, 0.16, 0.16, Color(hex: 0xf7b26a))
        }
    }
    /// 꾸미개가 모래성 위에 놓였으면 그 높이만큼 올려 그린다
    private func rise(_ fx: Double, _ fy: Double) -> Double {
        for s in shapes where hypot((s.fx - fx) * box.width, (s.fy - fy) * box.height) < ts * 0.36 { return ts * 0.5 * [1.05, 0.25, 0.32, 1.6][s.kind] * s.full * (1 - Double(s.squash) * 0.26) }
        return 0
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0, !h.isEmpty else { return }
        let T = clock.T, b = box, c = cell, t = ts
        // 뒷마당: 잔디, 울타리, 디딤돌
        Backdrops.outdoor(ctx, W, H, sky: (0xcbe9f2, 0xeaf6ee), ground: (0xb4dea0, 0x9fd493), hz: max(0.04, (b.minY - 44) / H * 0.55), t: T)
        let fy = max(H * 0.04, (b.minY - 44) * 0.55) + 12
        for j in 0..<Int((W + 80) / 34) + 1 { let x = Double(j) * 34 - 30; ctx.fill(Path(roundedRect: CGRect(x: x, y: fy - 34, width: 22, height: 40), cornerRadius: 8), with: .color(Color(hex: 0xfbf6ec))) }
        ctx.fill(Path(CGRect(x: -BLEED, y: fy - 16, width: W + BLEED * 2, height: 7)), with: .color(Color(hex: 0xf0e6d2)))
        for j in 0..<(pad ? 40 : 18) { let x = (Double(j) * 0.618).truncatingRemainder(dividingBy: 1) * W, y = fy + 20 + (Double(j) * 0.371).truncatingRemainder(dividingBy: 1) * (H - fy); if !b.insetBy(dx: -30, dy: -30).contains(CGPoint(x: x, y: y)) { for s in [-1.0, 0, 1] { var p = Path(); p.move(to: CGPoint(x: x + s * 4, y: y)); p.addLine(to: CGPoint(x: x + s * 7, y: y - 8)); ctx.stroke(p, with: .color(Color(hex: 0x7cc47e, opacity: 0.7)), style: StrokeStyle(lineWidth: 3, lineCap: .round)) } } }
        if pad { ctx.thing(.umbrella, b.maxX + (wide ? 190 : -60), b.minY - 6, k: 54, t: T); ctx.thing(.ball, b.minX + (wide ? -190 : 70), b.minY - 14, k: 22, t: T) }
        // 장난감 깔개(틀이 놓이는 자리)
        let s0 = slot(0), s3 = slot(3), s4 = slot(4), s7 = slot(7)
        for r in wide ? [CGRect(x: s0.x - t * 0.62, y: s0.y - t * 0.7, width: t * 1.24, height: s3.y - s0.y + t * 1.36), CGRect(x: s4.x - t * 0.62, y: s4.y - t * 0.7, width: t * 1.24, height: s7.y - s4.y + t * 1.36)] : [CGRect(x: s0.x - t * 0.66, y: s0.y - t * 0.72, width: s3.x - s0.x + t * 1.32, height: s4.y - s0.y + t * 1.36)] {
            ctx.fill(Path(roundedRect: r.offsetBy(dx: 0, dy: 4), cornerRadius: 22), with: .color(Color(hex: 0x2f3b55, opacity: 0.1)))
            ctx.fill(Path(roundedRect: r, cornerRadius: 22), with: .color(Color(hex: 0xfbe9c6)))
            var cl = ctx; cl.clip(to: Path(roundedRect: r, cornerRadius: 22))
            for j in 0..<Int(r.width / 26) + 1 where j % 2 == 0 { cl.fill(Path(CGRect(x: r.minX + Double(j) * 26, y: r.minY, width: 26, height: r.height)), with: .color(Color(hex: 0xf7d9a8, opacity: 0.7))) }
        }
        // 모래 상자
        let fr = clamp(c * 1.2, 14, 22)
        N2.shadow(ctx, b.midX, b.maxY + fr + 4, b.width * 0.52, 0.1)
        ctx.volume(b.insetBy(dx: -fr, dy: -fr)) { l in N2.plank(l, b.insetBy(dx: -fr, dy: -fr), rad: 16, 0xd9ae72, thick: 7) }
        for q in [CGPoint(x: b.minX - fr / 2, y: b.minY - fr / 2), CGPoint(x: b.maxX + fr / 2, y: b.minY - fr / 2), CGPoint(x: b.minX - fr / 2, y: b.maxY + fr / 2), CGPoint(x: b.maxX + fr / 2, y: b.maxY + fr / 2)] { ctx.fill(ellipsePath(q.x, q.y, 4, 4), with: .color(Color(hex: 0x8a6238, opacity: 0.6))) }
        let sandP = Path(roundedRect: b, cornerRadius: 8)
        ctx.fill(sandP, with: .color(Color(hex: 0xf1dca7)))
        var sg = ctx; sg.clip(to: sandP)
        sg.fill(Path(CGRect(x: b.minX, y: b.minY, width: b.width, height: 7)), with: .color(Color(hex: 0xcda968, opacity: 0.5)))
        for j in 0..<90 { let x = b.minX + (Double(j) * 0.618).truncatingRemainder(dividingBy: 1) * b.width, y = b.minY + (Double(j) * 0.377).truncatingRemainder(dividingBy: 1) * b.height; sg.fill(ellipsePath(x, y, 1.6, 1.6), with: .color(Color(hex: j % 3 == 0 ? 0xfbefc8 : 0xdcc081))) }
        let raw = sg; sg.addFilter(.blur(radius: c * 0.42))        // 낱알이 아니라 부드러운 모래 결로 보이게
        sg.drawLayer { sg in
        for i in h.indices where wet[i] > 0.04 { sg.fill(ellipsePath(b.minX + (Double(i % Self.gx) + 0.5) * c, b.minY + (Double(i / Self.gx) + 0.5) * c, c * 0.95, c * 0.95), with: .color(Color(hex: 0xc59a5c, opacity: wet[i] * 0.34))) }
        for i in h.indices where abs(h[i]) > 0.04 {
            let x = b.minX + (Double(i % Self.gx) + 0.5) * c, y = b.minY + (Double(i / Self.gx) + 0.5) * c
            if h[i] < 0 { sg.fill(ellipsePath(x, y + 1.5, c * 0.8, c * 0.8), with: .color(Color(hex: 0xb98f52, opacity: -h[i] * 0.44))) }
            else { sg.fill(ellipsePath(x, y - 1, c * 0.8, c * 0.8), with: .color(Color(hex: 0xfdf3d2, opacity: h[i] * 0.7))) }
        }
        }
        sg = raw
        for p in pats { let e = p.t / 0.5; sg.stroke(ellipsePath(p.p.x, p.p.y, 16 + e * 26, (16 + e * 26) * 0.7), with: .color(Color(hex: 0xfdf3d2, opacity: 0.9 * (1 - e))), lineWidth: 4) }
        // 깊이 차례: 모래 모양, 엎어 놓은 틀, 꾸미개, 게
        var items: [(y: Double, f: () -> Void)] = []
        for s in shapes { let p = pt(s.fx, s.fy); items.append((p.y, { [self] in sandShape(ctx, s, p) })) }
        for i in tools.indices where tools[i].placed && tools[i].held == nil {
            let tl = tools[i]
            items.append((tl.y + 1, { [self] in
                let e = min(1, tl.flip / 0.28), k = t * 0.5
                N2.shadow(ctx, tl.x, tl.y + 4, k * 0.9, 0.16)
                if e >= 1 { N2.glow(ctx, tl.x, tl.y - k * 0.5, k * 1.5, T) }
                var g = ctx; g.translateBy(x: tl.x, y: tl.y - sin(e * .pi) * k * 0.9); g.rotate(by: .radians((1 - e) * .pi + N2.wob(tl.wig, 0.5, 22) * 0.12 + (e >= 1 ? sin(T * 5) * 0.03 : 0)))
                g.scaleBy(x: 1 + N2.wob(tl.flip - 0.28, 0.3, 26) * 0.12, y: 1 - N2.wob(tl.flip - 0.28, 0.3, 26) * 0.12)
                g.volume(CGRect(x: -k, y: -k * 2, width: k * 2, height: k * 2)) { l in toolArt(l, i, k, T, up: true) }
            }))
        }
        for dc in decos where dc.held == nil {
            let p = pt(dc.fx, dc.fy), up = rise(dc.fx, dc.fy)
            items.append((p.y + 2, { [self] in
                var g = ctx; g.translateBy(x: p.x, y: p.y - up); g.rotate(by: .radians(N2.wob(dc.wig, 0.6, 20) * 0.3)); let e = N2.back(min(1, dc.pop / 0.25)); g.scaleBy(x: e, y: e)
                if up == 0 { N2.shadow(ctx, p.x, p.y + 1, t * 0.16, 0.14) }
                g.volume(CGRect(x: -t * 0.3, y: -t * 0.5, width: t * 0.6, height: t * 0.5)) { l in decoArt(l, dc.kind, t * 0.3, T) }
            }))
        }
        if inBox(CGPoint(x: crab.x, y: crab.y), -30) { items.append((crab.y, { [self] in ctx.thing(.crab, crab.x, crab.y - (crab.tap < 0.4 ? sin(crab.tap / 0.4 * .pi) * 16 : 0), k: clamp(t * 0.26, 18, 26), t: crab.pause > 0 ? 0 : T, a: crab.bump < 0.5 ? crab.bump * 2 : (crab.tap < 0.5 ? crab.tap * 2 : 0), flip: crab.dir > 0) })) }
        for it in items.sorted(by: { $0.y < $1.y }) { it.f() }
        // 제자리의 도구와 틀
        for i in tools.indices where !tools[i].placed || tools[i].held != nil {
            let tl = tools[i], k = t * (i == 0 || i == 2 ? 0.4 : 0.36), lift = tl.held != nil ? 1.0 : 0
            if i == 3 || i == 7 { continue }
            N2.shadow(ctx, tl.x, (lift > 0 ? tl.y + t * 0.5 : slot(i).y + t * 0.36), k * (1 - lift * 0.25), 0.13)
            var g = ctx; g.translateBy(x: tl.x, y: tl.y + (i == 0 || i == 2 || i == 4 || i == 5 ? (i == 0 ? -k * 0.1 : k * 0.55) : k * 0.75))
            g.rotate(by: .radians(tl.a + N2.wob(tl.wig, 0.5, 22) * 0.16 + (i == 1 && level >= 4 && lift == 0 ? sin(T * 6) * 0.04 : 0))); g.scaleBy(x: 1 + lift * 0.1, y: 1 + lift * 0.1)
            if i == 1, level >= 4, lift == 0 { N2.glow(ctx, tl.x, tl.y, t * 0.7, T) }
            g.volume(CGRect(x: -k * 1.2, y: -k * 2, width: k * 2.4, height: k * 3)) { l in toolArt(l, i, k, T, up: false) }
        }
        for (j, i) in [3, 7].enumerated() {                             // 조개·깃발 바구니
            let s = slot(i), k = t * 0.4
            ctx.volume(CGRect(x: s.x - k, y: s.y - k, width: k * 2, height: k * 2)) { l in let d = Pen(g: l, k: k).turned(s.x / k, s.y / k + 0.5, 0); d.e(0, 0, 0.95, 0.3, Color(hex: 0xb58a58)); d.p([(-0.95, 0), (0.95, 0), (0.75, 0.42), (-0.75, 0.42)], Color(hex: 0xc99a62)); d.e(0, 0, 0.8, 0.2, Color(hex: 0x8a6238)) }
            var g = ctx; g.translateBy(x: s.x, y: s.y + k * 0.5 - abs(sin(T * 1.6 + Double(j))) * 3); g.rotate(by: .radians(N2.wob(tools[i].wig, 0.5, 22) * 0.2))
            g.volume(CGRect(x: -k, y: -k * 1.6, width: k * 2, height: k * 1.6)) { l in decoArt(l, nextDeco[j], k * (j == 0 ? 0.8 : 0.72), T) }
        }
        for dc in decos where dc.held != nil { N2.shadow(ctx, dc.x, dc.y + t * 0.5, t * 0.14, 0.12); var g = ctx; g.translateBy(x: dc.x, y: dc.y); g.scaleBy(x: 1.15, y: 1.15); g.volume(CGRect(x: -t * 0.3, y: -t * 0.5, width: t * 0.6, height: t * 0.5)) { l in decoArt(l, dc.kind, t * 0.3, T) } }
        for bl in blobs {                                               // 양동이로 날아가는 모래
            let e = bl.t, to = CGPoint(x: tools[1].x, y: tools[1].y - t * 0.3), x = bl.x + (to.x - bl.x) * e, y = bl.y + (to.y - bl.y) * e - sin(e * .pi) * t * 1.2
            for q in 0..<4 { ctx.fill(ellipsePath(x - Double(q) * 5 * (1 - e), y + Double(q % 2) * 5, 7 - Double(q), 6 - Double(q)), with: .color(Color(hex: q % 2 == 0 ? 0xecd092 : 0xddbd7c))) }
        }
        sparks.draw(ctx)
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        let t = ts
        switch phase {
        case .began:
            fingers[id] = p
            for i in decos.indices.reversed() where decos[i].held == nil { let q = pt(decos[i].fx, decos[i].fy); if hypot(p.x - q.x, p.y - (q.y - rise(decos[i].fx, decos[i].fy) - t * 0.12)) < 34 { decos[i].held = id; decos[i].x = p.x; decos[i].y = p.y - 30; S.pop(); Haptic.buzz(4); return } }
            for i in tools.indices where tools[i].placed && tools[i].held == nil && tools[i].flip > 0.3 && hypot(p.x - tools[i].x, p.y - (tools[i].y - t * 0.3)) < t * 0.62 {   // 엎어 놓은 틀을 톡: 들어 올린다
                tools[i].placed = false; tools[i].vy = -500
                let kind = [1: 0, 4: 1, 5: 2, 6: 3][i] ?? 0
                shapes.append(Shape(kind: kind, fx: tools[i].fx, fy: tools[i].fy, full: i == 1 ? max(0.4, level / 4) : 1))
                if i == 1 { level = 0 }
                let q = pt(tools[i].fx, tools[i].fy); stamp(q, t * 0.6) { hh, _, _ in hh = 0 }
                S.pop(); Cheer.good(shapes.count); sparks.burst(q.x, q.y - t * 0.3, n: 10, speed: 170); dust(q, 6)
                return
            }
            if hypot(p.x - crab.x, p.y - (crab.y - 14)) < 40 { crab.tap = 0; S.click(true); DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) { S.click(false) }; sparks.hearts(crab.x, crab.y - 40, n: 1); Haptic.buzz(6); return }
            for i in tools.indices where tools[i].held == nil && !tools[i].placed && hypot(p.x - tools[i].x, p.y - tools[i].y) < t * 0.56 {
                if i == 3 || i == 7 {                                     // 바구니에서 조개·깃발을 꺼낸다
                    let j = i == 3 ? 0 : 1; decos.append(Deco(kind: nextDeco[j], x: p.x, y: p.y - 30, held: id)); nextDeco[j] = (j == 0 ? 0 : 3) + (nextDeco[j] + 1) % 3
                    tools[i].wig = 0; S.pop(); S.glass(PENTA[6 + j], 0.3); Haptic.buzz(5)
                    if decos.count > 14, let k = decos.firstIndex(where: { $0.held == nil }) { decos.remove(at: k) }
                } else { tools[i].held = id; tools[i].wig = 0; Haptic.buzz(5); switch i { case 0: S.knock(.wood, 0.5); case 2: S.drop(PENTA[3], 0.5); default: S.knock(.cork, 0.8); S.tick(i) } }
                return
            }
            if inBox(p) {                                                // 맨손으로 톡: 납작하게
                stamp(p, cell * 2.6) { hh, _, d in hh *= d * 0.4 }
                pats.append((p, 0)); S.knock(.cork, 0.9); S.thock(); Haptic.buzz(6); dust(p, 4, 70)
                for i in shapes.indices.reversed() { let q = pt(shapes[i].fx, shapes[i].fy); if hypot(p.x - q.x, p.y - (q.y - t * 0.25)) < t * 0.5 {
                    shapes[i].squash += 1; shapes[i].wig = 0
                    if shapes[i].squash >= 3 { shapes.remove(at: i); S.crunch(0.7); dust(q, 14, 170) }
                    break } }
            } else { S.wood(PENTA[clamp(Int(p.x / max(1, W) * 5), 0, 9)] * 0.5, 0.3); Haptic.buzz(3); sparks.add(0, p.x, p.y, vy: -80, life: 0.5, size: 0.6) }
        case .moved:
            let last = fingers[id] ?? p; fingers[id] = p
            let mv = hypot(p.x - last.x, p.y - last.y)
            if let i = decos.firstIndex(where: { $0.held == id }) { decos[i].x = p.x; decos[i].y = p.y - 30; return }
            if let i = tools.firstIndex(where: { $0.held == id }) {
                let nx = p.x, ny = p.y - t * (i == 0 ? 0.5 : 0.42)
                tools[i].vx = (nx - tools[i].x) * 60; tools[i].x = nx; tools[i].y = ny
                if i == 0 {                                              // 삽날이 모래를 지나가면 고랑이 파인다
                    let tip = CGPoint(x: nx, y: ny + t * 0.34)
                    guard inBox(tip), mv > 0.3 else { return }
                    stamp(tip, cell * 2.3) { hh, _, d in if d < 0.55 { hh = -1 } else if hh > -0.5 { hh = max(hh, 0.55 * (1 - (d - 0.55) / 0.45) + 0.1) } }
                    dug += mv
                    if grain > 0.07 { grain = 0; S.crunch(clamp(mv / 16, 0.12, 0.5)); Haptic.buzz(3); dust(tip, 1, 90) }
                    if dug > 110 { dug = 0; if level + Double(blobs.count) < 4, !tools[1].placed, tools[1].held == nil { blobs.append(Blob(x: tip.x, y: tip.y)); S.squish(0.4) } else { dust(tip, 6, 160) } }
                }
                return
            }
            if inBox(p), mv > 0.5 {                                      // 손가락으로 그리기
                stamp(p, cell * 1.3) { hh, _, d in hh = min(hh, -0.6 * (1 - d * 0.5)) }
                if grain > 0.08 { grain = 0; S.crunch(clamp(mv / 30, 0.06, 0.2)) }
            }
        case .ended:
            fingers[id] = nil
            if let i = decos.firstIndex(where: { $0.held == id }) {
                decos[i].held = nil
                let q = CGPoint(x: decos[i].x, y: decos[i].y + 22)
                if inBox(q) { decos[i].fx = (q.x - box.minX) / box.width; decos[i].fy = (q.y - box.minY) / box.height; decos[i].pop = 0; S.pop(); S.knock(.cork, 0.5); Haptic.buzz(6); sparks.add(0, q.x, q.y - 16, vy: -80, life: 0.5, size: 0.6) }
                else { decos.remove(at: i); S.wood(330, 0.25) }
                return
            }
            guard let i = tools.firstIndex(where: { $0.held == id }) else { return }
            tools[i].held = nil
            let q = CGPoint(x: tools[i].x, y: tools[i].y + t * 0.3)
            if [1, 4, 5, 6].contains(i), inBox(q, t * 0.2) {              // 틀을 모래에 엎는다: 쿵
                tools[i].placed = true; tools[i].flip = 0; tools[i].fx = (q.x - box.minX) / box.width; tools[i].fy = (q.y - box.minY) / box.height; tools[i].x = q.x; tools[i].y = q.y; tools[i].vx = 0; tools[i].vy = 0
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.26) { [weak self] in S.drum(78, 0.7); S.thock(); Haptic.buzz(11); self?.dust(q, 10, 150) }
            } else { S.wood(294, 0.3); Haptic.buzz(3) }
        }
    }
}

extension Play {
    static let sandbox = Play(id: "sandbox", name: "모래 놀이", hint: "삽으로 모래를 파고 틀로 찍어요.", make: { SandboxPlay() }) { g, t in
        g.fill(ellipsePath(50, 82, 42, 9), with: .color(Color(hex: 0xf1dca7)))
        let d = g.pen(40, 84, k: 22), top = Color(hex: 0xf9eabd), mid = Color(hex: 0xecd092), side = Color(hex: 0xd9b976)
        d.r(-0.52, -1.5, 1.04, 1.5, 0.04, mid); d.r(0.16, -1.5, 0.36, 1.5, 0.04, side); d.e(0, -1.5, 0.52, 0.15, top)
        for x in [-0.4, 0.0, 0.4] { d.r(x - 0.13, -1.76, 0.26, 0.26, 0.04, x > 0.2 ? mid : top) }
        d.r(-0.15, -0.5, 0.3, 0.5, 0.14, side)
        d.r(-0.03, -2.5, 0.06, 0.78, 0.02, Color(hex: 0x8a6238)); d.p([(0.03, -2.5), (0.6, -2.3 + sin(t * 4) * 0.06), (0.03, -2.1)], .coral)
        var s = g; s.translateBy(x: 76, y: 70); s.rotate(by: .radians(0.5 + sin(t * 3) * 0.25))
        let p = Pen(g: s, k: 14); p.r(-0.09, -1.5, 0.18, 1.5, 0.08, Color(hex: 0xddb987)); p.p([(-0.42, 0.0), (0.42, 0.0), (0.36, 0.7), (0, 0.92), (-0.36, 0.7)], .sky)
        g.thing(.crab, 70 + sin(t * 1.2) * 6, 88, k: 7, t: t, shadow: false)
    }
}
