import SwiftUI

/// 까꿍: 친구가 얼굴을 가리고 있다. 톡 치거나 가리개를 끌어서 벌리면 "까꿍!" 하고 우스운 얼굴로 나타난다.
/// 천천히 끌면 조금씩 엿볼 수 있고, 놓으면 다시 가린다. 판마다 친구와 가리개(두 손·커튼·이불)가 바뀐다.
final class PeekabooPlay: ToyModel {
    private struct Friend { let body: UInt32, soft: UInt32; let ears: Int }   // ears: 0 곰, 1 토끼, 2 고양이, 3 개구리, 4 생쥐
    private static let friends = [
        Friend(body: 0x9a6a44, soft: 0xd9b68a, ears: 0), Friend(body: 0xf0b8c4, soft: 0xfbe6ea, ears: 1),
        Friend(body: 0xf2a65a, soft: 0xfbe0b8, ears: 2), Friend(body: 0x5fbf7a, soft: 0xcfe3b0, ears: 3),
        Friend(body: 0x9b8fc0, soft: 0xdcd6ee, ears: 4),
    ]
    private var clock = Clock(), sparks = Sparks()
    private var W = 0.0, H = 0.0
    private var u: Double { min(W, H) }
    private var R: Double { u * 0.22 }
    private var cx: Double { W / 2 }
    private var cy: Double { H * 0.58 }
    private var who = Int.random(in: 0..<5), cover = 0, face = 0, count = 0
    private var open = 0.0, target = 0.0          // 가리개가 열린 정도(0 꼭 가림 … 1 활짝)
    private var shown = -1.0                      // 까꿍 한 뒤 지난 시간(숨어 있으면 음수)
    private var closing = false, swapT = -1.0, swapped = false   // 다시 가린 뒤 아래로 쏙 내려가 다음 친구와 바뀐다
    private var wiggle = 9.0
    private var fingers: [Int: (start: CGPoint, far: Double)] = [:]
    private var lead: Int?

    func tick(_ date: Date, _ size: CGSize) {
        W = size.width; H = size.height
        let dt = clock.step(date); sparks.tick(dt); wiggle += dt
        if shown >= 0 { shown += dt; if shown > 2.0 { shown = -1; target = 0; closing = true } }
        if lead == nil { open += (target - open) * min(1, dt * (target > open ? 14 : 7)) }
        if closing, open < 0.03, lead == nil { closing = false; swapT = 0; swapped = false }
        if swapT >= 0 {
            swapT += dt
            if swapT > 0.4, !swapped {
                swapped = true; who = (who + Int.random(in: 1...4)) % 5; cover = (cover + Int.random(in: 1...2)) % 3
                S.drop(PENTA[3], 0.3)
            }
            if swapT > 0.8 { swapT = -1 }
        }
    }

    private func reveal() {
        guard shown < 0 else { return }
        shown = 0; lead = nil; target = 1; closing = false; count += 1
        face = (face + Int.random(in: 1...4)) % 5
        Say.it(ko: "까꿍", en: "peekaboo")
        S.pop(); Haptic.buzz(9)
        sparks.hearts(cx, cy - R * 1.2)
        if count % 4 == 0 { Cheer.win(&sparks, cx, cy - R) } else { sparks.burst(cx, cy - R * 0.4, n: 8, speed: 200) }
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        switch phase {
        case .began:
            fingers[id] = (p, 0); wiggle = 0
            if shown >= 0 { S.boing(PENTA[Int.random(in: 4...8)], 0.45); sparks.hearts(p.x, p.y, n: 1) }   // 나와 있을 땐 간지럼
            else { S.tick(Int.random(in: 0..<5)); if lead == nil, swapT < 0 { lead = id } }
        case .moved:
            guard var f = fingers[id] else { return }
            let d = hypot(p.x - f.start.x, p.y - f.start.y)
            f.far = max(f.far, d); fingers[id] = f
            if id == lead { open = clamp(d / (R * 1.3), 0, 1); target = open; if open > 0.8 { reveal() } }
        case .ended:
            if id == lead {
                lead = nil
                if (fingers[id]?.far ?? 0) < 14 { reveal() } else if shown < 0 { target = 0; S.squish(0.35) }
            }
            fingers[id] = nil
        }
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        Backdrops.room(ctx, W, H, wall: 0xf6ecd8, floor: 0xe6c79a, floorY: 0.8)
        let f = Self.friends[who], body = Color(hex: f.body), soft = Color(hex: f.soft)
        let dip = swapT >= 0 ? sin(.pi * min(1, swapT / 0.8)) : 0
        let y0 = cy + dip * (H - cy + R * 2) + sin(clock.T * 2) * R * 0.02
        let pop = shown >= 0 ? 1 + 0.12 * sin(.pi * min(1, shown / 0.3)) : 1
        Backdrops.shadow(ctx, cx, H * 0.8 + R * 0.75, R * 1.1)
        var g = ctx
        g.translateBy(x: cx, y: y0); g.rotate(by: .radians(sin(wiggle * 30) * 0.06 * max(0, 1 - wiggle * 3)))
        g.volume(CGRect(x: -R * 1.5, y: -R * 2, width: R * 3, height: R * 4)) { l in
            let d = Pen(g: l, k: R * pop)
            d.e(0, 1.1, 0.85, 0.6, body); d.e(0, 1.2, 0.5, 0.42, soft)
            for s in [-1.0, 1.0] {
                switch f.ears {
                case 1: d.e(s * 0.4, -1.2, 0.2, 0.55, body, s * 0.12); d.e(s * 0.4, -1.2, 0.09, 0.38, soft, s * 0.12)
                case 2: d.p([(s * 0.3, -0.85), (s * 0.95, -1.25), (s * 0.92, -0.35)], body); d.p([(s * 0.5, -0.8), (s * 0.85, -1.05), (s * 0.84, -0.55)], soft)
                case 3: d.e(s * 0.5, -0.85, 0.3, 0.3, body)
                case 4: d.e(s * 0.8, -0.8, 0.45, 0.45, body); d.e(s * 0.8, -0.8, 0.28, 0.28, soft)
                default: d.e(s * 0.72, -0.72, 0.3, 0.3, body); d.e(s * 0.72, -0.72, 0.16, 0.16, soft)
                }
            }
            d.e(0, 0, 1, 0.95, body); d.e(0, 0.3, 0.5, 0.36, soft)
            self.drawFace(d, silly: shown >= 0)
        }
        // 가리개
        let o = open
        switch cover {
        case 1:                                    // 커튼(제자리에 걸려 있다)
            let top = cy - R * 2.0, h = R * 3.3
            for s in [-1.0, 1.0] {
                let w = R * 1.55 * (1 - 0.85 * o), x = s < 0 ? cx - R * 1.55 : cx + R * 1.55 - w
                ctx.fill(Path(roundedRect: CGRect(x: x, y: top, width: w, height: h), cornerRadius: R * 0.1), with: .color(.coral))
                for j in 1..<4 { ctx.fill(Path(CGRect(x: x + w * Double(j) / 4 - 1.5, y: top, width: 3, height: h)), with: .color(Color(hex: 0xc9644f, opacity: 0.6))) }
            }
            ctx.fill(Path(roundedRect: CGRect(x: cx - R * 1.75, y: top - R * 0.1, width: R * 3.5, height: R * 0.16), cornerRadius: R * 0.08), with: .color(.walnut))
        case 2:                                    // 이불(친구가 들고 있다)
            let top = y0 + (-1.95 + 2.3 * o) * R
            g.volume(CGRect(x: -R * 1.4, y: -R * 2, width: R * 2.8, height: R * 4)) { l in
                l.fill(Path(roundedRect: CGRect(x: -R * 1.3, y: top - y0, width: R * 2.6, height: (3.7 - 2.3 * o) * R), cornerRadius: R * 0.22), with: .color(.plum))
                for j in 0..<10 { l.fill(ellipsePath((Double(j % 4) - 1.5) * R * 0.6 + (j % 2 == 0 ? 0 : R * 0.2), top - y0 + R * (0.5 + Double(j / 4) * 0.55), R * 0.09, R * 0.09), with: .color(Color.mustard.opacity(o > 0.7 && j > 3 ? 0 : 0.9))) }
                for s in [-1.0, 1.0] { l.fill(ellipsePath(s * R * 0.85, top - y0 + R * 0.05, R * 0.26, R * 0.2), with: .color(body)) }
            }
        default:                                   // 두 손
            g.volume(CGRect(x: -R * 2, y: -R, width: R * 4, height: R * 2.5)) { l in
                let d = Pen(g: l, k: R)
                for s in [-1.0, 1.0] {
                    let px = s * (0.4 + o * 1.0), py = -0.12 + o * 0.75
                    d.l([(s * 0.7, 1.0), (px, py + 0.2)], body, 0.3)
                    d.e(px, py, 0.42, 0.5, body); d.e(px, py + 0.1, 0.2, 0.2, soft)
                    for j in -1...1 { d.e(px + Double(j) * 0.2, py - 0.24, 0.08, 0.09, soft) }
                }
            }
        }
        sparks.draw(ctx)
    }

    /// 숨어 있을 땐 순한 얼굴, 까꿍 하면 다섯 가지 우스운 얼굴 가운데 하나
    private func drawFace(_ d: Pen, silly: Bool) {
        let arc: (Double, Double) -> Void = { x, y in d.l([(x - 0.12, y + 0.04), (x, y - 0.07), (x + 0.12, y + 0.04)], .ink, 0.06) }
        guard silly else { d.eyes(0, -0.15, 0.36, 0.1); d.smile(0, 0.28, 0.16); d.blush(0, 0.12, 0.6); return }
        switch face {
        case 0:                                    // 메롱
            d.eyes(0, -0.15, 0.36, 0.13); d.dome(0, 0.2, 0.32, -0.3, .ink); d.e(0, 0.42, 0.15, 0.17, .coral)
        case 1:                                    // 윙크
            arc(-0.36, -0.15); d.eyes(0.36, -0.15, 0, 0.13); d.smile(0, 0.24, 0.24); d.e(0.16, 0.42, 0.1, 0.12, .coral)
        case 2:                                    // 깜짝
            for s in [-1.0, 1.0] { d.e(s * 0.36, -0.18, 0.2, 0.22, .white); d.e(s * 0.36, -0.18, 0.09, 0.1, .ink) }
            d.e(0, 0.36, 0.13, 0.17, .ink)
        case 3:                                    // 사팔눈
            for s in [-1.0, 1.0] { d.e(s * 0.34, -0.15, 0.19, 0.19, .white); d.e(s * 0.24, -0.1, 0.08, 0.09, .ink) }
            d.l([(-0.24, 0.32), (-0.08, 0.26), (0.08, 0.36), (0.24, 0.28)], .ink, 0.05)
        default:                                   // 볼 빵빵 웃음
            arc(-0.36, -0.15); arc(0.36, -0.15)
            for s in [-1.0, 1.0] { d.e(s * 0.62, 0.16, 0.2, 0.16, Color(hex: 0xe9867a, opacity: 0.6)) }
            d.dome(0, 0.2, 0.3, -0.24, .ink)
        }
        if face != 4 { d.blush(0, 0.12, 0.62) }
    }
}

extension Play {
    static let peekaboo = Play(id: "peekaboo", name: "까꿍", hint: "톡 치거나 손을 벌려서 숨은 얼굴을 찾아요.", make: { PeekabooPlay() }) { g, t in
        let d = g.pen(50, 62, k: 24), brown = Color(hex: 0x9a6a44), o = max(0, sin(t * 1.6))
        for s in [-1.0, 1.0] { d.e(s * 0.72, -0.72, 0.3, 0.3, brown) }
        d.e(0, 0, 1, 0.95, brown); d.eyes(0, -0.15, 0.36, 0.1); d.smile(0, 0.25, 0.2)
        for s in [-1.0, 1.0] { d.e(s * (0.4 + o * 0.8), -0.1 + o * 0.6, 0.4, 0.46, Color(hex: 0xd9b68a)) }
    }
}
