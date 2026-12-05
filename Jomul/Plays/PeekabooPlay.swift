import SwiftUI

/// 까꿍: 기둥 침대에 앉은 친구가 얼굴을 가리고 있다. 톡 치거나 가리개를 끌어서 벌리면 "까꿍!" 하고 우스운 얼굴로 나타난다.
/// 천천히 끌면 조금씩 엿볼 수 있고, 놓으면 다시 가린다. 판마다 친구(일곱)와 가리개(두 손·커튼·이불)가 바뀐다.
/// 가만히 두면 친구가 먼저 살짝 엿본다.
final class PeekabooPlay: ToyModel {
    private var clock = Clock(), sparks = Sparks()
    private var W = 0.0, H = 0.0
    private var u: Double { Qb.unit(W, H) }
    private var big: Bool { Qb.big(W, H) }
    private var R: Double { min(W * 0.27, H * 0.215, 142) }           // 머리 반지름
    private var cx: Double { W / 2 }
    private var cy: Double { H * (big ? 0.5 : W > H ? 0.5 : 0.52) }   // 머리 가운데
    private var quiltY: Double { cy + R * 1.75 }                      // 앞 이불 가장자리
    private var floorY: Double { min(H * 0.9, cy + R * 3.0) }
    private var who = Int.random(in: 0..<7), cover = 0, face = 0, count = 0
    private var open = 0.0, target = 0.0          // 가리개가 열린 정도(0 꼭 가림 … 1 활짝)
    private var shown = -1.0                      // 까꿍 한 뒤 지난 시간(숨어 있으면 음수)
    private var closing = false, swapT = -1.0, swapped = false   // 다시 가린 뒤 이불 속으로 쏙 내려가 다음 친구와 바뀐다
    private var wiggle = 9.0, pop = QbSpring(1), gaze = QbGaze(), wait = 0.0
    private var fingers: [Int: (start: CGPoint, far: Double)] = [:]
    private var lead: Int?
    private let demo = Int(ProcessInfo.processInfo.environment["JOMUL_DEMO"] ?? "") ?? 0
    private var demoDone = false

    func tick(_ date: Date, _ size: CGSize) {
        W = size.width; H = size.height
        let dt = clock.step(date); sparks.tick(dt); wiggle += dt; gaze.tick(dt)
        pop.step(1, dt, k: 220, c: 11)
        if demo > 0, !demoDone, clock.T > 0.4 {                       // (확인용) 1…3: 가리개를 바꿔서 까꿍, 4…6: 가린 채로
            demoDone = true; cover = (demo - 1) % 3; who = demo % 7
            if demo <= 3 { reveal() }
        }
        if shown >= 0 { shown += dt; if shown > (demo > 0 ? 99 : 2.2) { shown = -1; target = 0; closing = true; pop.v = -1.2 } }
        if lead == nil { open += (target - open) * min(1, dt * (target > open ? 14 : 7)) }
        if closing, open < 0.03, lead == nil { closing = false; swapT = 0; swapped = false }
        if swapT >= 0 {
            swapT += dt
            if swapT > 0.45, !swapped {
                swapped = true; who = (who + Int.random(in: 1...6)) % 7; cover = (cover + Int.random(in: 1...2)) % 3
                S.drop(PENTA[3], 0.3)
            }
            if swapT > 0.9 { swapT = -1; wait = 0 }
        }
        // 가만히 두면 친구가 먼저 살짝 엿본다
        if shown < 0, lead == nil, swapT < 0, !closing {
            wait += dt
            if wait > 4.2, wait < 5.0 { if target == 0 { S.tick(5) }; target = 0.34 } else if wait >= 5.0 { target = 0; wait = 0 }
        } else { wait = 0 }
    }

    private func reveal() {
        guard shown < 0 else { return }
        shown = 0; lead = nil; target = 1; closing = false; count += 1; pop.v = 3.4
        face = (face + Int.random(in: 1...3)) % 4
        Say.it(ko: "까꿍", en: "peekaboo")
        S.pop(); S.boing(PENTA[4], 0.3); Haptic.buzz(9)
        sparks.hearts(cx, cy - R * 1.3)
        if count % 4 == 0 { Cheer.win(&sparks, cx, cy - R) } else { sparks.burst(cx, cy - R * 0.4, n: 8, speed: 200) }
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        guard W > 0 else { return }
        switch phase {
        case .began:
            fingers[id] = (p, 0); wiggle = 0; wait = 0
            gaze.at(p, from: CGPoint(x: cx, y: cy), reach: R * 2.5, hold: 2.5)
            if shown >= 0 {                                            // 나와 있을 땐 간지럼
                S.boing(PENTA[Int.random(in: 4...8)], 0.45); Haptic.buzz(4); sparks.hearts(p.x, p.y, n: 1); pop.v += 1.2
            } else { S.tick(Int.random(in: 0..<5)); Haptic.buzz(3); if lead == nil, swapT < 0 { lead = id } }
        case .moved:
            guard var f = fingers[id] else { return }
            let d = hypot(p.x - f.start.x, p.y - f.start.y)
            f.far = max(f.far, d); fingers[id] = f
            gaze.at(p, from: CGPoint(x: cx, y: cy), reach: R * 2.5, hold: 2.5)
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
        let T = clock.T, R = R, u = u, land = W > H
        Qb.room(ctx, W, H, wall: 0xdde6f3, floor: 0xdcc09a, floorY: floorY, pattern: 4)
        // 벽과 침대 곁
        let side = cx - R * 2.1                                         // 침대 옆에 남는 너비
        if side > R * 1.6 {
            let tx = cx - R * 2.1 - min(side * 0.5, R * 1.5)
            drawTable(ctx, tx, floorY + R * 0.12, R, T)
            Qb.plant(ctx, cx + R * 2.1 + min(side * 0.5, R * 1.5), floorY + R * 0.12, k: R * 1.1, T: T)
            Qb.picture(ctx, CGRect(x: tx - R * 0.6, y: cy - R * (land && !big ? 1.5 : 2.2), width: R * 1.2, height: R * 1.2), 2, T: T)
            Qb.picture(ctx, CGRect(x: 2 * cx - tx - R * 0.65, y: cy - R * (land && !big ? 1.4 : 2.0), width: R * 1.3, height: R * 1.0), 5, frame: 0xfffaf0, T: T)
        }
        if !land || big {
            let ps = u * 0.2, py = max(H * 0.1, cy - R * 1.75 - ps * 1.6)
            Qb.picture(ctx, CGRect(x: cx - ps * 1.45, y: py + ps * 0.1, width: ps * 0.9, height: ps * 1.1), 0, T: T)
            Qb.picture(ctx, CGRect(x: cx - ps * 0.4, y: py - ps * 0.05, width: ps * 0.8, height: ps * 0.8), 1, frame: 0xfffaf0, T: T)
            Qb.picture(ctx, CGRect(x: cx + ps * 0.55, y: py + ps * 0.15, width: ps * 0.95, height: ps * 0.95), 3, T: T)
        }
        if big {
            Qb.bunting(ctx, CGPoint(x: -20, y: H * 0.085), CGPoint(x: W + 20, y: H * 0.085), sag: u * 0.05, n: land ? 17 : 13, size: u * 0.075, T: T, colors: [0xf3c9cf, 0xfffaf0, 0xf6e3a6, 0xbfe0d6])
            Qb.rug(ctx, cx, floorY + (H - floorY) * 0.55, R * 3.4, (H - floorY) * 0.3, 0xf0b8a8)
        }
        drawBedBack(ctx, T)
        drawFriend(ctx, T)
        drawBedFront(ctx, T)
        sparks.draw(ctx)
    }

    /// 침대 옆 탁자와 등
    private func drawTable(_ ctx: GraphicsContext, _ x: Double, _ y: Double, _ R: Double, _ T: Double) {
        Qb.shadow(ctx, x, y, R * 0.8)
        let r = CGRect(x: x - R * 0.62, y: y - R * 1.15, width: R * 1.24, height: R * 1.1)
        ctx.volume(r) { l in
            for s in [-1.0, 1.0] { l.fill(Path(roundedRect: CGRect(x: x + s * R * 0.5 - R * 0.06, y: y - R * 0.3, width: R * 0.12, height: R * 0.3), cornerRadius: R * 0.04), with: .color(Qb.dark(Qb.beech, 0.25))) }
            Qb.box(l, r, R * 0.1, Qb.beech, grain: true)
            l.fill(Path(roundedRect: r.insetBy(dx: R * 0.12, dy: R * 0.2), cornerRadius: R * 0.06), with: .color(Qb.lite(Qb.beech, 0.25)))
            Qb.ball(l, x, y - R * 0.6, R * 0.07, 0xfffaf0, shine: false)
            Qb.box(l, CGRect(x: x - R * 0.7, y: y - R * 1.22, width: R * 1.4, height: R * 0.12), R * 0.06, Qb.oak)
        }
        // 등: 은은하게 숨 쉬는 불빛
        Qb.glow(ctx, x, y - R * 1.9, R * 1.3, Qb.c(0xfff0b0), 0.4 + 0.06 * sin(T * 1.3))
        ctx.volume(CGRect(x: x - R * 0.5, y: y - R * 2.3, width: R, height: R * 1.1)) { l in
            Qb.box(l, CGRect(x: x - R * 0.05, y: y - R * 1.7, width: R * 0.1, height: R * 0.4), R * 0.03, Qb.oak)
            Qb.box(l, CGRect(x: x - R * 0.22, y: y - R * 1.32, width: R * 0.44, height: R * 0.1), R * 0.05, Qb.oak)
            var sh = Path()
            sh.move(to: CGPoint(x: x - R * 0.28, y: y - R * 2.25)); sh.addLine(to: CGPoint(x: x + R * 0.28, y: y - R * 2.25))
            sh.addLine(to: CGPoint(x: x + R * 0.46, y: y - R * 1.62)); sh.addLine(to: CGPoint(x: x - R * 0.46, y: y - R * 1.62)); sh.closeSubpath()
            Qb.solid(l, sh, 0xfbdc8a, shade: 0.5)
        }
    }

    /// 침대 뒤쪽: 머리판, 기둥, 베개
    private func drawBedBack(_ ctx: GraphicsContext, _ T: Double) {
        let R = R, hw = R * 2.0, top = cy - R * 0.55
        var hb = Path()
        hb.move(to: CGPoint(x: cx - hw, y: quiltY)); hb.addLine(to: CGPoint(x: cx - hw, y: top + R * 0.5))
        hb.addQuadCurve(to: CGPoint(x: cx, y: top - R * 0.35), control: CGPoint(x: cx - hw, y: top - R * 0.3))
        hb.addQuadCurve(to: CGPoint(x: cx + hw, y: top + R * 0.5), control: CGPoint(x: cx + hw, y: top - R * 0.3))
        hb.addLine(to: CGPoint(x: cx + hw, y: quiltY)); hb.closeSubpath()
        ctx.volume(hb.boundingRect) { l in
            Qb.solid(l, hb, Qb.beech, grain: true, shade: 0.6)
            l.pen(cx, top + R * 0.28, k: R * 0.2).star(0, 0, 1, Qb.lite(Qb.beech, 0.4))
        }
        // 베개 둘
        for s in [-1.0, 1.0] {
            var g = ctx; g.translateBy(x: cx + s * R * 1.15, y: quiltY - R * 0.1); g.rotate(by: .radians(s * 0.18))
            Qb.cushion(g, 0, 0, w: R * 1.5, h: R * 0.95, s < 0 ? 0xfffaf0 : 0xfbe3a8, dots: s > 0)
        }
    }

    /// 침대 앞쪽: 이불과 침대 틀, 기둥과 커튼
    private func drawBedFront(_ ctx: GraphicsContext, _ T: Double) {
        let R = R, hw = R * 2.0, bot = floorY + R * 0.22
        Qb.shadow(ctx, cx, bot, hw * 1.05, o: 0.2, flat: 0.06)
        // 이불: 조각보 무늬
        var q = Path()
        q.move(to: CGPoint(x: cx - hw, y: quiltY + R * 0.1))
        q.addQuadCurve(to: CGPoint(x: cx, y: quiltY - R * 0.02), control: CGPoint(x: cx - hw * 0.5, y: quiltY - R * 0.14))
        q.addQuadCurve(to: CGPoint(x: cx + hw, y: quiltY + R * 0.1), control: CGPoint(x: cx + hw * 0.5, y: quiltY - R * 0.14))
        q.addLine(to: CGPoint(x: cx + hw, y: bot - R * 0.3)); q.addLine(to: CGPoint(x: cx - hw, y: bot - R * 0.3)); q.closeSubpath()
        ctx.volume(q.boundingRect) { l in
            Qb.solid(l, q, 0xf6c9d2, shade: 0.5)
            var k = l; k.clip(to: q)
            let s = R * 0.62, cols = Int((hw * 2 / s).rounded(.up)), rows = Int(((bot - quiltY) / s).rounded(.up)) + 1
            let patch: [UInt32] = [0xfbe3a8, 0xbfe0d6, 0xfffaf0, 0xc9d6f0, 0xf6c9d2]
            for row in 0..<rows { for j in 0..<cols {
                let x = cx - hw + Double(j) * s, y = quiltY + R * 0.22 + Double(row) * s, h = patch[(j * 2 + row * 3) % 5]
                k.fill(Path(roundedRect: CGRect(x: x + s * 0.05, y: y + s * 0.05, width: s * 0.9, height: s * 0.9), cornerRadius: s * 0.14), with: .color(Qb.c(h)))
                if (j + row) % 3 == 0 { k.pen(x + s / 2, y + s / 2, k: s * 0.2).star(0, 0, 1, Qb.dark(h, 0.12)) }
                else if (j + row) % 3 == 1 { k.fill(ellipsePath(x + s / 2, y + s / 2, s * 0.13, s * 0.13), with: .color(Qb.dark(h, 0.1))) }
            } }
            l.stroke(Path { $0.move(to: CGPoint(x: cx - hw, y: quiltY + R * 0.19)); $0.addQuadCurve(to: CGPoint(x: cx, y: quiltY + R * 0.07), control: CGPoint(x: cx - hw * 0.5, y: quiltY - R * 0.05)); $0.addQuadCurve(to: CGPoint(x: cx + hw, y: quiltY + R * 0.19), control: CGPoint(x: cx + hw * 0.5, y: quiltY - R * 0.05)) },
                     with: .color(.white.opacity(0.8)), style: StrokeStyle(lineWidth: R * 0.09, lineCap: .round))
        }
        // 침대 틀과 다리
        let rail = CGRect(x: cx - hw - R * 0.06, y: bot - R * 0.36, width: hw * 2 + R * 0.12, height: R * 0.3)
        ctx.volume(rail) { l in
            for s in [-1.0, 1.0] { l.fill(Path(roundedRect: CGRect(x: cx + s * hw * 0.9 - R * 0.09, y: bot - R * 0.1, width: R * 0.18, height: R * 0.22), cornerRadius: R * 0.05), with: .color(Qb.dark(Qb.beech, 0.28))) }
            Qb.box(l, rail, R * 0.12, Qb.beech, grain: true)
        }
        // 기둥 둘과 그 사이의 봉, 커튼
        let rodY = cy - R * 1.82, px = hw - R * 0.06, o = cover == 1 ? open : 1.0
        for s in [-1.0, 1.0] {
            let post = CGRect(x: cx + s * px - R * 0.08, y: rodY, width: R * 0.16, height: bot - R * 0.2 - rodY)
            ctx.volume(post) { l in Qb.box(l, post, R * 0.08, Qb.beech) }
        }
        let curtainBot = quiltY + R * 0.45
        for s in [-1.0, 1.0] {
            let full = px - R * 0.02, w = full * (1 - 0.8 * o), edge = cx + s * px                // 바깥 가장자리
            let sway = sin(T * 1.2 + s) * R * 0.02 * (1 + (1 - o))
            var p = Path()
            p.move(to: CGPoint(x: edge, y: rodY + R * 0.06)); p.addLine(to: CGPoint(x: edge - s * w, y: rodY + R * 0.06))
            let gather = o * R * 0.2                                    // 열리면 가운데가 잘록하게 묶인다
            p.addQuadCurve(to: CGPoint(x: edge - s * (w + sway), y: curtainBot), control: CGPoint(x: edge - s * (w - gather * 2), y: (rodY + curtainBot) / 2))
            let scallops = max(2, Int((w / (R * 0.3)).rounded()))
            for j in 0..<scallops {
                let x0 = edge - s * (w + sway) + s * (w + sway) * Double(j) / Double(scallops), x1 = edge - s * (w + sway) + s * (w + sway) * Double(j + 1) / Double(scallops)
                p.addQuadCurve(to: CGPoint(x: x1, y: curtainBot), control: CGPoint(x: (x0 + x1) / 2, y: curtainBot + R * 0.12))
            }
            p.closeSubpath()
            ctx.volume(p.boundingRect) { l in
                Qb.solid(l, p, 0xe8705c, shade: 0.6)
                var k = l; k.clip(to: p)
                let folds = max(2, Int((w / (R * 0.24)).rounded()))
                for j in 1..<folds {
                    let fx = edge - s * w * Double(j) / Double(folds)
                    k.fill(Path(CGRect(x: fx - R * 0.02, y: rodY, width: R * 0.04, height: curtainBot - rodY + R * 0.2)), with: .color(Qb.dark(0xe8705c, 0.35).opacity(0.35)))
                    k.fill(Path(CGRect(x: fx + R * 0.02, y: rodY, width: R * 0.03, height: curtainBot - rodY + R * 0.2)), with: .color(.white.opacity(0.14)))
                }
                k.fill(Path(CGRect(x: cx - px, y: curtainBot - R * 0.22, width: px * 2, height: R * 0.07)), with: .color(Qb.c(0xfff0c0, 0.85)))
            }
        }
        let rod = CGRect(x: cx - px - R * 0.22, y: rodY - R * 0.07, width: px * 2 + R * 0.44, height: R * 0.14)
        ctx.volume(rod) { l in
            Qb.box(l, rod, R * 0.07, Qb.oak)
            for s in [-1.0, 1.0] { Qb.ball(l, cx + s * (px + R * 0.24), rodY, R * 0.12, Qb.mustard) }
        }
    }

    private func drawFriend(_ ctx: GraphicsContext, _ T: Double) {
        let R = R, p = Qb.pals[who], o = open
        let dip = swapT >= 0 ? sin(.pi * min(1, swapT / 0.9)) : 0
        let y0 = cy + dip * R * 3.4 + sin(T * 2) * R * 0.015
        Qb.shadow(ctx, cx, quiltY + R * 0.02, R * 1.2 * (1 - dip * 0.6), o: 0.14)
        var g = ctx
        g.translateBy(x: cx, y: y0 + R * 1.9); g.scaleBy(x: 2 - pop.x, y: pop.x); g.translateBy(x: 0, y: -R * 1.9)       // 엉덩이를 축으로 쭉 늘었다 줄었다
        g.rotate(by: .radians(sin(wiggle * 30) * 0.06 * max(0, 1 - wiggle * 3)))
        let out = shown >= 0
        let mood: QbMood = out ? [QbMood.silly, .happy, .wow, .happy][face] : (o > 0.12 ? .shy : .calm)
        g.volume(CGRect(x: -R * 2.2, y: -R * 2, width: R * 4.4, height: R * 4.2)) { l in
            let d = Pen(g: l, k: R)
            Qb.torso(d, who, breathe: 1 + sin(T * 1.9) * 0.018)
            if cover != 0 {                                              // 손으로 가리지 않을 때의 팔: 나오면 만세
                let up = out ? 2.2 + sin(shown * 14) * 0.25 * max(0, 1 - shown) : (cover == 2 ? 1.1 : 0.05)
                if cover != 2 || out { Qb.arm(d, who, side: -1, ang: up); Qb.arm(d, who, side: 1, ang: up) }
            }
            Qb.ears(d, who, wiggle: out && shown < 0.6 ? sin(shown * 26) * 0.1 * (1 - shown / 0.6) : 0)
            let cross = out && face == 2 ? 0.0 : gaze.x
            Qb.head(d, who, mood: mood, look: CGPoint(x: cross, y: gaze.y), blink: Qb.blink(T, 3))
            switch cover {
            case 0:                                                      // 두 손: 눈을 가렸다가 양옆으로 활짝
                for s in [-1.0, 1.0] {
                    let wave = out ? sin(shown * 16 + s) * 0.06 * max(0, 1 - shown * 0.8) : 0
                    let px = s * (0.36 + o * 1.0), py = -0.13 + o * 0.5 - (out ? 0.35 : 0) + wave
                    d.l([(s * 0.72, 1.0), (px + s * 0.1, py + 0.3)], Qb.dark(p.body, 0.22), 0.3)
                    d.l([(s * 0.72, 1.0), (px + s * 0.1, py + 0.3)], Qb.dark(p.body, 0.08), 0.24)
                    d.e(px, py + 0.02, 0.37, 0.4, Qb.dark(p.body, 0.3)); d.e(px, py - 0.01, 0.34, 0.37, who >= 5 ? Qb.lite(p.body, 0.12) : Qb.c(p.body))
                    d.e(px, py + 0.08, 0.17, 0.15, who >= 5 ? Qb.lite(p.body, 0.3) : Qb.c(p.soft))
                    for j in -1...1 { d.e(px + Double(j) * 0.17, py - 0.17, 0.065, 0.075, who >= 5 ? Qb.lite(p.body, 0.3) : Qb.c(p.soft)) }
                }
            case 2:                                                      // 이불: 두 손으로 들고 있다가 내린다
                guard !out else { break }
                let top = -1.5 + 2.5 * o
                let r = CGRect(x: -R * 1.35, y: top * R, width: R * 2.7, height: (2.4 - top) * R)
                Qb.box(l, r, R * 0.24, Qb.plum)
                var k = l; k.clip(to: Path(roundedRect: r, cornerRadius: R * 0.24))
                for j in 0..<24 {
                    let x = (Double(j % 5) - 2 + (j / 5 % 2 == 0 ? 0 : 0.5)) * R * 0.56, y = top * R + R * (0.5 + Double(j / 5) * 0.5)
                    k.pen(x, y, k: R * 0.1).star(0, 0, 1, Qb.c(0xfff0a8, 0.9), Double(j))
                }
                l.fill(Path(roundedRect: CGRect(x: -R * 1.35, y: top * R, width: R * 2.7, height: R * 0.16), cornerRadius: R * 0.08), with: .color(Qb.lite(Qb.plum, 0.35)))
                for s in [-1.0, 1.0] {
                    d.e(s * 0.95, top + 0.08, 0.27, 0.22, Qb.dark(p.body, 0.18)); d.e(s * 0.95, top + 0.05, 0.26, 0.2, Qb.c(p.body))
                }
            default: break
            }
            if cover == 2, out {                                         // 내린 이불은 무릎에
                let r = CGRect(x: -R * 1.35, y: R * 1.25, width: R * 2.7, height: R * 1.2)
                Qb.box(l, r, R * 0.24, Qb.plum)
                for j in 0..<5 { l.pen((Double(j) - 2) * R * 0.56, R * 1.6, k: R * 0.1).star(0, 0, 1, Qb.c(0xfff0a8, 0.9), Double(j)) }
            }
        }
    }
}

extension Play {
    static let peekaboo = Play(id: "peekaboo", name: "까꿍", hint: "톡 치거나 손을 벌려서 숨은 얼굴을 찾아요.", make: { PeekabooPlay() }) { g, t in
        // 두 손으로 눈을 가렸다가 활짝 여는 곰
        let d = g.pen(50, 50, k: 23), p = Qb.pals[0], o = clamp(sin(t * 1.6) * 1.6, 0, 1)
        d.e(0, 1.22, 0.8, 0.5, Qb.c(p.body)); d.e(0, 1.3, 0.5, 0.36, Qb.c(p.soft))
        Qb.ears(d, 0)
        Qb.head(d, 0, mood: o > 0.6 ? .happy : .calm, blink: false)
        for s in [-1.0, 1.0] {
            let px = s * (0.37 + o * 0.95), py = -0.14 + o * 0.35
            d.e(px, py + 0.03, 0.44, 0.5, Qb.dark(p.body, 0.2)); d.e(px, py, 0.43, 0.48, Qb.c(p.body)); d.e(px, py + 0.1, 0.2, 0.18, Qb.c(p.soft))
        }
    }
}
