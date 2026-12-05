import SwiftUI

/// 만화경: 색유리 조각이 깔린 판을 쐐기 한 쪽으로 들여다보고, 그 쐐기를 거울처럼 뒤집어 가며 한 바퀴 돌려 그린다.
/// 문지르면 조각판이 손가락을 따라 밀리고 조각이 돌며, 두 손가락으로 비틀면 무늬 전체가 돈다. 톡 치면 새 조각 한 줌이 떨어진다. 목표는 없다.
final class KaleidoPlay: ToyModel {
    private struct Piece { var x: Double, y: Double; var kind: Int; var c: Color; var s: Double; var rot: Double; var born: Double }
    private struct Finger { var p: CGPoint; var t0: Double; var moved = 0.0 }
    private static let gems: [Color] = [.coral, .mustard, .sky, .sage, .plum, Color(hex: 0xf28a3a), Color(hex: 0xff8fb0), Color(hex: 0x6fe0d0), Color(hex: 0xfdf6e3)]

    private var clock = Clock(), sparks = Sparks()
    private var W = 0.0, H = 0.0
    private var u: Double { min(W, H) }
    private var pieces: [Piece] = []
    private var fingers: [Int: Finger] = [:]
    private var ox = 0.0, oy = 0.0, vx = 16.0, vy = 10.0             // 조각판이 밀린 거리와 속도
    private var spin = 0.0, vspin = 0.15, twist = 0.0, vtwist = 0.02   // 조각의 자전, 무늬 전체의 회전
    private var fold = 6, taps = 0, pulse = 9.0, chimeD = 0.0

    private func piece(_ born: Double) -> Piece {
        Piece(x: .random(in: 0..<1), y: .random(in: 0..<1), kind: .random(in: 0..<7), c: Self.gems.randomElement() ?? .coral,
              s: .random(in: 0.05...0.13), rot: .random(in: 0..<TAU), born: born)
    }

    func tick(_ date: Date, _ size: CGSize) {
        W = size.width; H = size.height
        let dt = clock.step(date); sparks.tick(dt); pulse += dt
        if pieces.isEmpty { pieces = (0..<18).map { _ in piece(-1) } }
        if fingers.isEmpty {                               // 손을 떼면 미끄러지다가 느린 흐름으로 돌아간다
            let T = clock.T, k = min(1, dt * 1.4)
            vx += (cos(T * 0.11) * 16 - vx) * k; vy += (sin(T * 0.13) * 16 - vy) * k
            vspin += (0.14 - vspin) * k; vtwist += (0.02 - vtwist) * k
            ox += vx * dt; oy += vy * dt; spin += vspin * dt; twist += vtwist * dt
        }
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        let all = CGRect(x: -BLEED, y: -BLEED, width: W + BLEED * 2, height: H + BLEED * 2)
        ctx.fill(Path(all), with: .color(Color(hex: 0x1b2240)))
        let R = hypot(W, H) / 2 + 110, far = R * 1.2, wa = Double.pi / Double(fold)
        let zoom = 1 + (pulse < 0.35 ? sin(pulse / 0.35 * .pi) * 0.03 : 0)
        var wedge = Path()                                  // 쐐기 한 쪽(이음매가 안 보이게 아주 조금 넓게)
        wedge.move(to: .zero)
        wedge.addLine(to: CGPoint(x: far * cos(-0.004), y: far * sin(-0.004)))
        wedge.addLine(to: CGPoint(x: far * cos(wa + 0.004), y: far * sin(wa + 0.004)))
        wedge.closeSubpath()
        for j in 0..<(fold * 2) {
            var g = ctx
            g.translateBy(x: W / 2, y: H / 2); g.scaleBy(x: zoom, y: zoom)
            if j % 2 == 0 { g.rotate(by: .radians(twist + Double(j) * wa)) }
            else { g.rotate(by: .radians(twist + Double(j + 1) * wa)); g.scaleBy(x: 1, y: -1) }   // 홀수 쪽은 거울상
            g.clip(to: wedge)
            g.blendMode = .screen
            drawPieces(g, L: R * 0.62, xmax: far, ymax: far * sin(wa) + 4)
        }
        ctx.fill(Path(all), with: .radialGradient(Gradient(colors: [.clear, Color(hex: 0x1b2240, opacity: 0.6)]), center: CGPoint(x: W / 2, y: H / 2), startRadius: u * 0.42, endRadius: R))
        ctx.fill(ellipsePath(W / 2, H / 2, u * 0.012, u * 0.012), with: .color(.white.opacity(0.8)))
        sparks.draw(ctx)
    }

    /// 조각판은 L마다 되풀이되는 무한한 판. 쐐기에 걸치는 복사본만 그린다.
    private func drawPieces(_ g: GraphicsContext, L: Double, xmax: Double, ymax: Double) {
        let T = clock.T, nx = Int((xmax / L).rounded(.up)), ny = Int((ymax / L).rounded(.up))
        for (i, p) in pieces.enumerated() {
            var qx = (p.x * L + ox).truncatingRemainder(dividingBy: L), qy = (p.y * L + oy).truncatingRemainder(dividingBy: L)
            if qx < 0 { qx += L }; if qy < 0 { qy += L }
            let age = T - p.born
            let grow = p.born < 0 || age > 0.4 ? 1 : 1 + sin(age / 0.4 * .pi) * 0.35 - (1 - age / 0.4) * (1 - age / 0.4)
            let s = p.s * u * max(0.05, grow), rot = p.rot + spin * (i % 2 == 0 ? 1 : -1.3)
            let fillC = GraphicsContext.Shading.color(p.c.opacity(0.85))
            for ix in -1..<nx { for iy in -1..<ny {
                let x = qx + Double(ix) * L, y = qy + Double(iy) * L
                if x + s < 0 || x - s > xmax || y + s < 0 || y - s > ymax || y - s > x * ymax / xmax * 1.2 + s * 2 { continue }
                var h = g
                h.translateBy(x: x, y: y); h.rotate(by: .radians(rot))
                switch p.kind {
                case 0: h.fill(ellipsePath(0, 0, s, s), with: fillC)
                case 1: h.fill(Pen(g: h, k: s).path([(0, -1.1), (1, 0.8), (-1, 0.8)]), with: fillC)
                case 2: h.fill(Path(roundedRect: CGRect(x: -s * 0.8, y: -s * 0.8, width: s * 1.6, height: s * 1.6), cornerRadius: s * 0.25), with: fillC)
                case 3: h.fill(Pen(g: h, k: s).path([(0, -1.4), (0.55, 0), (0, 1.4), (-0.55, 0)]), with: fillC)
                case 4: h.stroke(ellipsePath(0, 0, s * 0.85, s * 0.85), with: fillC, lineWidth: s * 0.34)
                case 5: h.fill(ellipsePath(0, 0, s * 1.3, s * 0.5), with: fillC)
                default: Pen(g: h, k: s).star(0, 0, 1.2, p.c.opacity(0.85))
                }
                h.fill(ellipsePath(-s * 0.25, -s * 0.25, s * 0.2, s * 0.1), with: .color(.white.opacity(0.35)))
            } }
        }
    }

    /// 새 조각 한 줌: 가장 오래된 다섯을 바꾼다. 세 번에 한 번은 거울 수(6↔8)도 바뀐다.
    private func handful(_ p: CGPoint) {
        taps += 1
        pieces.removeFirst(min(5, pieces.count))
        for _ in 0..<5 { pieces.append(piece(clock.T)) }
        if taps % 3 == 0 { fold = fold == 6 ? 8 : 6 }
        let n = Int.random(in: 3...6)
        for (i, d) in [0, 2, 4].enumerated() { DispatchQueue.main.asyncAfter(deadline: .now() + Double(i) * 0.09) { S.glass(PENTA[min(9, n + d)] * 2, 0.45) } }
        sparks.burst(p.x, p.y, n: 9, speed: 170, colors: [.white, .mustard, Color(hex: 0x6fe0d0)])
        Haptic.buzz(8); pulse = 0
        World.shared.add(1)
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        guard W > 0 else { return }
        switch phase {
        case .began:
            fingers[id] = Finger(p: p, t0: clock.T)
            pulse = 0; S.glass(PENTA[Int.random(in: 5...9)] * 2, 0.16); Haptic.buzz(4)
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
            if chimeD > 90 { chimeD = 0; S.glass(PENTA[Int.random(in: 5...9)] * 2, 0.1) }
        case .ended:
            guard let f = fingers.removeValue(forKey: id) else { return }
            if f.moved < 12, clock.T - f.t0 < 0.45 { handful(p) }
        }
    }
}

extension Play {
    static let kaleido = Play(id: "kaleido", name: "만화경", hint: "문지르면 무늬가 빙글빙글 바뀌어요.", make: { KaleidoPlay() }) { g, t in
        g.fill(ellipsePath(50, 54, 32, 32), with: .color(.ink))
        for i in 0..<6 {
            let a = Double(i) / 6 * TAU + t * 0.5
            g.fill(ellipsePath(50 + cos(a) * 17, 54 + sin(a) * 17, 8, 5, a), with: .color([Color.coral, .mustard, .sky][i % 3]))
        }
        g.fill(ellipsePath(50, 54, 5, 5), with: .color(.sage))
    }
}
