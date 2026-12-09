import SwiftUI

/// 만화경: 보석 조각이 깔린 판을 쐐기 한 쪽으로 들여다보고, 그 쐐기를 거울처럼 뒤집어 가며 한 바퀴 돌려 그린다.
/// 문지르면 조각판이 손가락을 따라 밀리고 조각이 돌며, 두 손가락으로 비틀면 무늬 전체가 돈다. 톡 치면 새 보석 한 줌이 떨어진다. 목표는 없다.
/// 조각은 칸마다 하나씩만 두어 서로 뭉개지지 않고, 가운데에는 늘 또렷한 꽃 한 송이가 빛난다.
final class KaleidoPlay: ToyModel {
    private struct Piece { var x: Double, y: Double; var kind: Int; var hex: UInt32; var s: Double; var rot: Double; var born: Double; var cell: Int }
    private struct Finger { var p: CGPoint; var t0: Double; var moved = 0.0 }
    /// 루비, 호박, 에메랄드, 사파이어, 자수정, 장미, 물빛, 진주
    private static let gems: [UInt32] = [0xec4a62, 0xf8b83a, 0x2fc792, 0x3f8ff2, 0xa66cec, 0xff8fb4, 0x58dfd6, 0xfff1d0]
    private static let gx = 5, gy = 4

    private var clock = Clock(), sparks = Sparks()
    private var W = 0.0, H = 0.0
    private var u: Double { Qb.unit(W, H) }                // 아이패드에서도 보석은 손톱만 한 크기 그대로, 무늬만 더 넓게 보인다
    private var pieces: [Piece] = []
    private var fingers: [Int: Finger] = [:]
    private var ox = 0.0, oy = 0.0, vx = 16.0, vy = 10.0             // 조각판이 밀린 거리와 속도
    private var spin = 0.0, vspin = 0.15, twist = 0.0, vtwist = 0.02   // 조각의 자전, 무늬 전체의 회전
    private var fold = 6, taps = 0, pulse = QbSpring(1), chimeD = 0.0, chimeT = 0.0, nextCell = 0, lastHue = -1
    private let demo = ProcessInfo.processInfo.environment["JOMUL_DEMO"] != nil
    private var demoDone = false
    private var rolls = Rolls()   // 화면이 돌면 무늬와 가운데 꽃이 함께 빙글 돌아 제자리를 찾는다

    private func piece(_ born: Double, _ cell: Int) -> Piece {
        var h = Int.random(in: 0..<Self.gems.count)
        if h == lastHue { h = (h + 1 + Int.random(in: 0..<3)) % Self.gems.count }      // 같은 색이 잇달아 나오지 않게
        lastHue = h
        let cx = Double(cell % Self.gx), cy = Double(cell / Self.gx)
        return Piece(x: (cx + 0.5 + .random(in: -0.22...0.22)) / Double(Self.gx), y: (cy + 0.5 + .random(in: -0.22...0.22)) / Double(Self.gy),
                     kind: .random(in: 0..<8), hex: Self.gems[h], s: .random(in: 0.05...0.088), rot: .random(in: 0..<TAU), born: born, cell: cell)
    }

    func tick(_ date: Date, _ size: CGSize) {
        W = size.width; H = size.height
        let dt = clock.step(date); sparks.tick(dt)
        pulse.step(1, dt, k: 120, c: 9)
        rolls.track(size, dt, [CGPoint(x: W / 2, y: H / 2)], r: Qb.unit(W, H) * 0.15)
        if pieces.isEmpty { pieces = (0..<(Self.gx * Self.gy)).map { piece(-1, $0) } }
        if demo, !demoDone, clock.T > 0.5 { demoDone = true; taps = 2; handful(CGPoint(x: W / 2, y: H / 2)) }      // (확인용) 여덟 겹 거울
        if fingers.isEmpty {                               // 손을 떼면 미끄러지다가 느린 흐름으로 돌아간다
            let T = clock.T, k = min(1, dt * 1.4)
            vx += (cos(T * 0.11) * 16 - vx) * k; vy += (sin(T * 0.13) * 16 - vy) * k
            vspin += (0.14 - vspin) * k; vtwist += (0.02 - vtwist) * k
            ox += vx * dt; oy += vy * dt; spin += vspin * dt; twist += vtwist * dt
        }
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        let u = u, T = clock.T, c = CGPoint(x: W / 2, y: H / 2)
        let all = CGRect(x: -BLEED, y: -BLEED, width: W + BLEED * 2, height: H + BLEED * 2)
        let R = hypot(W, H) / 2 + 110, far = R * 1.2, wa = Double.pi / Double(fold)
        // 깊은 밤빛 유리 바탕
        Backdrops.plain(ctx, W, H, 0x1d2258)
        let zoom = pulse.x
        var wedge = Path()                                  // 쐐기 한 쪽(이음매가 안 보이게 아주 조금 넓게)
        wedge.move(to: .zero)
        wedge.addLine(to: CGPoint(x: far * cos(-0.004), y: far * sin(-0.004)))
        wedge.addLine(to: CGPoint(x: far * cos(wa + 0.004), y: far * sin(wa + 0.004)))
        wedge.closeSubpath()
        let scope = rolls.on(ctx, 0)
        for j in 0..<(fold * 2) {
            var g = scope
            g.translateBy(x: c.x, y: c.y); g.scaleBy(x: zoom, y: zoom)
            if j % 2 == 0 { g.rotate(by: .radians(twist + Double(j) * wa)) }
            else { g.rotate(by: .radians(twist + Double(j + 1) * wa)); g.scaleBy(x: 1, y: -1) }   // 홀수 쪽은 거울상
            g.clip(to: wedge)
            drawPieces(g, L: u * 1.1, xmax: far, ymax: far * sin(wa) + 4, T: T)
        }
        // 가운데: 어둑한 자리 위에 또렷한 보석 꽃 한 송이
        scope.fill(ellipsePath(c.x, c.y, u * 0.15, u * 0.15), with: .radialGradient(Gradient(stops: [.init(color: Color(hex: 0x161a4a, opacity: 0.92), location: 0), .init(color: Color(hex: 0x161a4a, opacity: 0.8), location: 0.55), .init(color: Color(hex: 0x161a4a, opacity: 0), location: 1)]),
                                                                              center: c, startRadius: 0, endRadius: u * 0.15))
        var m = scope
        m.translateBy(x: c.x, y: c.y); m.rotate(by: .radians(twist)); m.scaleBy(x: zoom * zoom, y: zoom * zoom)
        let breath = 1 + sin(T * 1.4) * 0.04
        for ring in 0..<2 {
            let n = fold, len = u * (ring == 0 ? 0.125 : 0.078) * breath, wid = u * (ring == 0 ? 0.03 : 0.026)
            let hex = ring == 0 ? Self.gems[(taps + 3) % 7] : Self.gems[(taps + 1) % 7]
            for j in 0..<n {
                var p = m; p.rotate(by: .radians(Double(j) / Double(n) * TAU + (ring == 0 ? 0 : .pi / Double(n))))
                var leaf = Path()
                leaf.move(to: CGPoint(x: u * 0.012, y: 0)); leaf.addQuadCurve(to: CGPoint(x: len, y: 0), control: CGPoint(x: len * 0.5, y: -wid))
                leaf.addQuadCurve(to: CGPoint(x: u * 0.012, y: 0), control: CGPoint(x: len * 0.5, y: wid))
                p.fill(leaf, with: .linearGradient(Gradient(colors: [Qb.lite(hex, 0.55), Qb.c(hex), Qb.dark(hex, 0.2)]), startPoint: CGPoint(x: 0, y: -wid * 0.5), endPoint: CGPoint(x: len, y: wid * 0.5)))
                var half = Path()
                half.move(to: CGPoint(x: u * 0.012, y: 0)); half.addQuadCurve(to: CGPoint(x: len, y: 0), control: CGPoint(x: len * 0.5, y: -wid)); half.closeSubpath()
                p.fill(half, with: .color(.white.opacity(0.22)))
            }
        }
        Qb.glow(scope, c.x, c.y, u * 0.07, .white, 0.75)
        Qb.ball(scope, c.x, c.y, u * 0.022, 0xfff1d0)
        // 가장자리는 어둑하게
        ctx.fill(Path(all), with: .radialGradient(Gradient(colors: [.clear, Color(hex: 0x0d1030, opacity: 0.66)]), center: c, startRadius: min(W, H) * 0.42, endRadius: R))
        sparks.draw(ctx)
    }

    private func gemPath(_ kind: Int, _ s: Double) -> Path {
        switch kind {
        case 0: return ellipsePath(0, 0, s, s)
        case 1:                                             // 물방울
            var p = Path()
            p.move(to: CGPoint(x: 0, y: -s * 1.4)); p.addQuadCurve(to: CGPoint(x: 0, y: s), control: CGPoint(x: s * 1.6, y: s * 0.75))
            p.addQuadCurve(to: CGPoint(x: 0, y: -s * 1.4), control: CGPoint(x: -s * 1.6, y: s * 0.75))
            return p
        case 2: return Path(roundedRect: CGRect(x: -s * 0.82, y: -s * 0.82, width: s * 1.64, height: s * 1.64), cornerRadius: s * 0.3)
        case 3: return poly([(0, -1.45), (0.62, 0), (0, 1.45), (-0.62, 0)], s)
        case 4: return poly((0..<6).map { (cos(Double($0) / 6 * TAU) * 1.05, sin(Double($0) / 6 * TAU) * 1.05) }, s)
        case 5: return ellipsePath(0, 0, s * 1.4, s * 0.56)
        case 6:
            var pts: [(Double, Double)] = []
            for i in 0..<10 { let a = Double(i) * .pi / 5 - .pi / 2, q = i % 2 == 0 ? 1.25 : 0.68; pts.append((cos(a) * q, sin(a) * q)) }
            return poly(pts, s)
        default: return ellipsePath(0, 0, s * 0.82, s * 0.82).strokedPath(StrokeStyle(lineWidth: s * 0.4))
        }
    }
    private func poly(_ pts: [(Double, Double)], _ s: Double) -> Path {
        var p = Path()
        for (i, q) in pts.enumerated() { let c = CGPoint(x: q.0 * s, y: q.1 * s); if i == 0 { p.move(to: c) } else { p.addLine(to: c) } }
        p.closeSubpath()
        return p
    }

    /// 조각판은 L마다 되풀이되는 무한한 판. 쐐기에 걸치는 복사본만 그린다.
    private func drawPieces(_ g: GraphicsContext, L: Double, xmax: Double, ymax: Double, T: Double) {
        let nx = Int((xmax / L).rounded(.up)), ny = Int((ymax / L).rounded(.up)), u = u
        var halo = g; halo.blendMode = .plusLighter
        // 밑에 깔린 큰 빛 번짐: 색유리 너머로 물든 듯
        for w in 0..<4 {
            var qx = ((0.13 + Double(w) * 0.27) * L + ox * 0.6).truncatingRemainder(dividingBy: L), qy = ((0.2 + Double(w * 3 % 4) * 0.23) * L + oy * 0.6).truncatingRemainder(dividingBy: L)
            if qx < 0 { qx += L }; if qy < 0 { qy += L }
            let r = L * 0.3, hex = Self.gems[(w * 2 + taps) % 7]
            let sh = GraphicsContext.Shading.radialGradient(Gradient(colors: [Qb.c(hex, 0.2), Qb.c(hex, 0)]), center: .zero, startRadius: 0, endRadius: r)
            for ix in -1..<nx { for iy in -1..<ny {
                let x = qx + Double(ix) * L, y = qy + Double(iy) * L
                if x + r < 0 || x - r > xmax || y + r < 0 || y - r > ymax { continue }
                var a = halo; a.translateBy(x: x, y: y); a.fill(ellipsePath(0, 0, r, r), with: sh)
            } }
        }
        for (i, p) in pieces.enumerated() {
            var qx = (p.x * L + ox).truncatingRemainder(dividingBy: L), qy = (p.y * L + oy).truncatingRemainder(dividingBy: L)
            if qx < 0 { qx += L }; if qy < 0 { qy += L }
            let age = T - p.born
            let grow = p.born < 0 || age > 0.5 ? 1 : 1 + sin(age / 0.5 * .pi) * 0.4 - (1 - age / 0.5) * (1 - age / 0.5)      // 새 조각은 통 하고 부풀며 나타난다
            let s = p.s * u * max(0.05, grow), rot = p.rot + spin * (i % 2 == 0 ? 1 : -1.3), reach = s * 1.9
            let path = gemPath(p.kind, s), facet = path.applying(CGAffineTransform(translationX: -s * 0.1, y: -s * 0.14).scaledBy(x: 0.52, y: 0.52))
            let body = GraphicsContext.Shading.linearGradient(Gradient(colors: [Qb.lite(p.hex, 0.5).opacity(0.96), Qb.c(p.hex, 0.94), Qb.dark(p.hex, 0.3).opacity(0.94)]),
                                                              startPoint: CGPoint(x: -s, y: -s * 1.1), endPoint: CGPoint(x: s, y: s * 1.1))
            let glowS = GraphicsContext.Shading.radialGradient(Gradient(colors: [Qb.c(p.hex, 0.34), Qb.c(p.hex, 0)]), center: .zero, startRadius: s * 0.5, endRadius: reach)
            let tw = 0.5 + 0.5 * sin(T * 2.3 + Double(i) * 1.9)
            for ix in -1..<nx { for iy in -1..<ny {
                let x = qx + Double(ix) * L, y = qy + Double(iy) * L
                if x + reach < 0 || x - reach > xmax || y + reach < 0 || y - reach > ymax || y - reach > x * ymax / xmax * 1.2 + reach * 2 { continue }
                var a = halo; a.translateBy(x: x, y: y)
                a.fill(ellipsePath(0, 0, reach, reach), with: glowS)
                var h = g
                h.translateBy(x: x, y: y); h.rotate(by: .radians(rot))
                h.fill(path, with: body)
                h.fill(facet, with: .color(.white.opacity(0.26)))
                h.fill(ellipsePath(-s * 0.3, -s * 0.36, s * 0.13, s * 0.08, -0.6), with: .color(.white.opacity(0.5 + 0.4 * tw)))
            } }
        }
    }

    /// 새 보석 한 줌: 칸 넷의 조각을 차례로 바꾼다. 세 번에 한 번은 거울 수(6↔8)도 바뀐다.
    private func handful(_ p: CGPoint) {
        taps += 1
        for k in 0..<4 {
            let cell = (nextCell + k * 5) % (Self.gx * Self.gy)
            if let i = pieces.firstIndex(where: { $0.cell == cell }) { pieces[i] = piece(clock.T + Double(k) * 0.07, cell) }
        }
        nextCell = (nextCell + 7) % (Self.gx * Self.gy)
        if taps % 3 == 0 { fold = fold == 6 ? 8 : 6 }
        let n = Int.random(in: 3...6)
        for (i, d) in [0, 2, 4].enumerated() { DispatchQueue.main.asyncAfter(deadline: .now() + Double(i) * 0.09) { S.glass(PENTA[min(9, n + d)] * 2, 0.45) } }
        sparks.burst(p.x, p.y, n: 10, speed: 190, colors: [.white, Qb.c(0xfff1d0), Qb.c(0x58dfd6), Qb.c(0xff8fb4)])
        Haptic.buzz(8); pulse.v = 0.9
        World.shared.add(1)
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        guard W > 0 else { return }
        switch phase {
        case .began:
            fingers[id] = Finger(p: p, t0: clock.T)
            pulse.v += 0.35; S.glass(PENTA[Int.random(in: 5...9)] * 2, 0.16); Haptic.buzz(4)
            sparks.add(0, p.x, p.y, vy: -40, life: 0.5, c: .white, size: 0.6)
        case .moved:
            guard var f = fingers[id] else { return }
            let dx = p.x - f.p.x, dy = p.y - f.p.y, dist = hypot(dx, dy)
            if let other = fingers.first(where: { $0.key != id })?.value {
                // 두 손가락: 서로를 축으로 돈 만큼 무늬 전체를 비튼다
                var da = atan2(p.y - other.p.y, p.x - other.p.x) - atan2(f.p.y - other.p.y, f.p.x - other.p.x)
                if da > .pi { da -= TAU } else if da < -.pi { da += TAU }
                twist += da; spin -= da * 0.5; vtwist = clamp(da * 30, -3, 3)
            } else {
                // 한 손가락: 조각판이 손가락을 따라 밀리고(쐐기의 눈으로 본 방향), 가운데를 도는 만큼 조각이 돈다
                let c = cos(twist), s = sin(twist)
                let mx = dx * c + dy * s, my = -dx * s + dy * c
                ox += mx; oy += my
                vx = vx * 0.6 + mx * 24; vy = vy * 0.6 + my * 24
                let rx = p.x - W / 2, ry = p.y - H / 2
                let da = (rx * dy - ry * dx) / max(rx * rx + ry * ry, u * u * 0.02)
                spin += da * 1.4; vspin = clamp(da * 40, -4, 4)
            }
            f.p = p; f.moved += dist; fingers[id] = f
            chimeD += dist
            if chimeD > 90, clock.T - chimeT > 0.09 {       // 문지르는 빠르기만큼 잔잔한 유리 소리(촘촘히 겹치지 않게)
                chimeD = 0; chimeT = clock.T; S.glass(PENTA[Int.random(in: 5...9)] * 2, clamp(dist / 60, 0.05, 0.14))
                sparks.add(0, p.x, p.y, vx: dx * 3, vy: dy * 3 - 30, life: 0.45, c: Qb.c(Self.gems[Int.random(in: 0..<8)]), size: 0.5)
            }
        case .ended:
            guard let f = fingers.removeValue(forKey: id) else { return }
            if f.moved < 12, clock.T - f.t0 < 0.45 { handful(p) }
        }
    }
}

extension Play {
    static let kaleido = Play(id: "kaleido", name: "만화경", hint: "문지르면 무늬가 빙글빙글 바뀌어요.", make: { KaleidoPlay() }) { g, t in
        // 놋쇠 테 안에서 천천히 도는 보석 꽃
        g.fill(ellipsePath(50, 52, 36, 36), with: .color(Qb.dark(0xd9a94a, 0.25)))
        g.fill(ellipsePath(50, 51, 36, 36), with: .color(Qb.c(0xe6bb5c)))
        g.fill(ellipsePath(50, 51, 31, 31), with: .radialGradient(Gradient(colors: [Color(hex: 0x323a86), Color(hex: 0x151a48)]), center: CGPoint(x: 50, y: 51), startRadius: 0, endRadius: 31))
        var m = g; m.translateBy(x: 50, y: 51); m.rotate(by: .radians(t * 0.35))
        let hues: [UInt32] = [0xec4a62, 0xf8b83a, 0x58dfd6]
        for ring in 0..<2 {
            for j in 0..<6 {
                var p = m; p.rotate(by: .radians(Double(j) / 6 * TAU + (ring == 0 ? 0 : .pi / 6)))
                let r0 = ring == 0 ? 13.0 : 4.0, len = ring == 0 ? 15.0 + sin(t * 1.5) * 1.5 : 11.0, wid = ring == 0 ? 5.5 : 4.0
                var leaf = Path()
                leaf.move(to: CGPoint(x: r0, y: 0)); leaf.addQuadCurve(to: CGPoint(x: r0 + len, y: 0), control: CGPoint(x: r0 + len * 0.5, y: -wid))
                leaf.addQuadCurve(to: CGPoint(x: r0, y: 0), control: CGPoint(x: r0 + len * 0.5, y: wid))
                let h = ring == 0 ? hues[j % 2 == 0 ? 0 : 2] : hues[1]
                p.fill(leaf, with: .linearGradient(Gradient(colors: [Qb.lite(h, 0.5), Qb.c(h)]), startPoint: CGPoint(x: r0, y: -wid), endPoint: CGPoint(x: r0 + len, y: wid)))
            }
        }
        Qb.ball(g, 50, 51, 3.6, 0xfff1d0)
    }
}
