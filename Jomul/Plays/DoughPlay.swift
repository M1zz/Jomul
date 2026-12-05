import SwiftUI

/// 찰흙 찍기: 공작 탁자를 위에서 내려다본 그림. 도마 위 찰흙 덩이를 손가락으로 문지르면 눌린 쪽으로 넓게 퍼진다(뿌직 소리와 손자국).
/// 모양 틀(별·하트·동그라미·곰)을 골라 편 찰흙을 톡 누르면 틀이 꾹 찍히고 모양이 오븐 판으로 튀어 나온다. 찰흙 통을 누르면 색이 바뀐다.
/// 판에 여섯 개가 모이면 다 같이 춤추고, 새 덩이가 놓인다. 탁자 건너편의 곰이 내내 지켜보며 좋아한다.
final class DoughPlay: ToyModel {
    private struct Cut { var kind: Int; var c: Int; var x: Double, y: Double; var slot: Int; var t = 0.0 }
    private struct Hole { var kind: Int; var x: Double, y: Double; var a = 1.0 }          // 판 가운데 기준
    private struct Dent { var x: Double, y: Double; var rot: Double; var t = 0.0 }
    private struct Finger { var x: Double, y: Double; var travel = 0.0; var t0: Double; var on: Bool }

    private static let colors: [Color] = [.coral, .mustard, .sky, .sage]
    private static let cutterTint: [Color] = [.mustard, .coral, .sky, .plum]
    private var clock = Clock(), sparks = Sparks(), bear = QeFriend(.bear)
    private var W = 0.0, H = 0.0
    private var u: Double { Qe.unit(W, H) }
    private var rad = [Double](repeating: 0.42, count: 40)   // 가운데에서 가장자리까지(R의 배수), 방향마다 하나
    private var color = Int.random(in: 0..<4), cutter = 0
    private var cuts: [Cut] = [], holes: [Hole] = [], dents: [Dent] = []
    private var fingers: [Int: Finger] = [:]
    private var shake = 9.0, doneT = -1.0, step = 0.0
    private var tapCut = [Double](repeating: 9, count: 4), tapPot = [Double](repeating: 9, count: 4)   // 눌린 뒤 지난 시간
    private var stampT = 9.0, stampAt = CGPoint.zero, stampKind = 0, plop = 9.0, squishAt = 0.0

    private var wide: Bool { W > H * 1.2 }
    private var tableY: Double { H * (wide ? 0.2 : 0.17) }    // 탁자의 먼 쪽 모서리
    private var span: Double { min(W, wide ? 980 : 640) }     // 장난감이 놓이는 폭(큰 화면에서는 가운데로 모은다)
    private func fx(_ f: Double) -> Double { W / 2 + (f - 0.5) * span }
    private var cx: Double { wide ? fx(0.47) : W / 2 }
    private var cy: Double { wide ? tableY + (H - tableY) * 0.52 : tableY + (H - tableY) * 0.47 }
    private var R: Double { wide ? min(span * 0.19, (H - tableY) * 0.4, 220) : min(W * 0.4, (H - tableY) * 0.235, 220) }
    private var cs: Double { R * 0.21 }                       // 찍히는 모양 크기
    private var br: Double { clamp(u * 0.088, 33, 50) }       // 틀·통 반지름
    private var ss: Double { wide ? min((H - tableY) * 0.24, span * 0.105, 104) : min(W * 0.15, 100) }   // 오븐 판 한 칸
    private var flat: Double { clamp((rad.reduce(0, +) / Double(rad.count) - 0.42) / 0.36, 0, 1) }
    private var bk: Double { min(clamp(u * 0.115, 40, 64), (tableY - H * 0.03) / 1.3) }
    private var bearAt: (x: Double, y: Double) { (wide ? cx : W / 2, tableY + bk * 1.42) }

    private func slot(_ i: Int) -> (x: Double, y: Double) {
        if wide { return (fx(0.86) + (Double(i % 2) - 0.5) * ss, cy + (Double(i / 2) - 1) * ss) }
        return (W / 2 + (Double(i) - 2.5) * ss, tableY + ss * 0.82)
    }
    private func tool(_ i: Int, pot: Bool) -> (x: Double, y: Double) {
        if wide {
            let gap = min((H - tableY) * 0.215, br * 2.5)
            return (fx(0.1) + (Double(i % 2) - 0.5) * br * 2.4, cy + (Double(i / 2 + (pot ? 2 : 0)) - 1.5) * gap)
        }
        let top = cy + R * 1.12, room = H - top
        return (W / 2 + (Double(i) - 1.5) * min(W * 0.235, br * 2.8), top + room * (pot ? 0.76 : 0.3))
    }
    /// (x, y) 쪽으로 찰흙 가장자리까지의 거리
    private func edge(_ x: Double, _ y: Double) -> Double {
        let n = rad.count, a = atan2(y - cy, x - cx)
        return rad[((Int((a / TAU * Double(n)).rounded()) % n) + n) % n] * R
    }

    func tick(_ date: Date, _ size: CGSize) {
        let first = W == 0
        W = size.width; H = size.height
        if first, Qe.demo > 0 {   // (확인용) 1: 펴서 셋 찍은 모습, 2: 다 찍고 춤추는 모습
            for i in rad.indices { rad[i] = 0.86 + 0.05 * sin(Double(i) * 0.9) }
            let n = Qe.demo == 1 ? 3 : 6
            for i in 0..<n {
                let a = Double(i) * 1.05 + 0.3, hx = cos(a) * R * 0.5, hy = sin(a) * R * 0.5
                holes.append(Hole(kind: i % 4, x: hx, y: hy)); cuts.append(Cut(kind: i % 4, c: (color + i / 2) % 4, x: cx + hx, y: cy + hy, slot: i, t: 3))
            }
            if Qe.demo >= 2 { doneT = 0.5; bear.cheer() }
        }
        let dt = clock.step(date); sparks.tick(dt); bear.tick(dt)
        shake += dt; stampT += dt; plop += dt
        for i in 0..<4 { tapCut[i] += dt; tapPot[i] += dt }
        for i in dents.indices { dents[i].t += dt }
        dents.removeAll { $0.t > 6 }
        for i in cuts.indices {
            let before = cuts[i].t
            cuts[i].t += dt
            if before < 0.6, cuts[i].t >= 0.6 {   // 오븐 판에 톡 내려앉는다
                S.wood(PENTA[cuts[i].slot + 2], 0.7); Haptic.buzz(5); bear.cheer()
                let s = slot(cuts[i].slot)
                sparks.burst(s.x, s.y, n: 5, kind: 0, speed: 90, colors: [.white, Self.colors[cuts[i].c]])
                if cuts[i].slot == 5 { doneT = 0; Cheer.win(&sparks, slot(2).x, slot(2).y) }
            }
        }
        if let f = fingers.values.first { bear.watch(f.x, f.y, from: bearAt.x, bearAt.y, k: bk) }
        if doneT >= 0 { doneT += dt; if doneT > 3.2 { fresh() } }
    }

    private func fresh() {
        let ph = Double.random(in: 0..<TAU)
        for i in rad.indices { rad[i] = 0.42 + 0.04 * sin(Double(i) / Double(rad.count) * TAU * 3 + ph) }
        cuts = []; holes = []; dents = []; doneT = -1; plop = 0
        color = (color + Int.random(in: 1...3)) % 4
        S.squish(0.9); S.boing(PENTA[2], 0.35)
    }

    // MARK: 그리기
    private func shape(_ kind: Int, _ x: Double, _ y: Double, _ s: Double) -> Path {
        var p = Path()
        switch kind {
        case 0:
            var pts: [CGPoint] = []
            for i in 0..<10 { let a = Double(i) * .pi / 5 - .pi / 2, q = i % 2 == 0 ? s * 1.08 : s * 0.6; pts.append(CGPoint(x: x + cos(a) * q, y: y + sin(a) * q)) }
            func mid(_ a: CGPoint, _ b: CGPoint, _ f: Double) -> CGPoint { CGPoint(x: a.x + (b.x - a.x) * f, y: a.y + (b.y - a.y) * f) }
            p.move(to: mid(pts[9], pts[0], 0.75))                   // 모서리를 굴린 별
            for i in 0..<10 { p.addQuadCurve(to: mid(pts[i], pts[(i + 1) % 10], 0.25), control: pts[i]); p.addLine(to: mid(pts[i], pts[(i + 1) % 10], 0.75)) }
            p.closeSubpath()
        case 1:
            p.move(to: CGPoint(x: x, y: y + s * 0.95))
            p.addCurve(to: CGPoint(x: x, y: y - s * 0.45), control1: CGPoint(x: x - s * 1.6, y: y - s * 0.1), control2: CGPoint(x: x - s * 0.75, y: y - s * 1.35))
            p.addCurve(to: CGPoint(x: x, y: y + s * 0.95), control1: CGPoint(x: x + s * 0.75, y: y - s * 1.35), control2: CGPoint(x: x + s * 1.6, y: y - s * 0.1))
        case 2: p = ellipsePath(x, y, s * 0.9, s * 0.9)
        default:
            p = ellipsePath(x, y + s * 0.12, s * 0.82, s * 0.76)
            for sg in [-1.0, 1.0] { p.addPath(ellipsePath(x + sg * s * 0.62, y - s * 0.56, s * 0.34, s * 0.34)) }
        }
        return p
    }
    private func blob(_ dy: Double, grow: Double = 1) -> Path {
        let n = rad.count, born = plop < 0.6 ? 1 + Qe.squash(plop, amp: 0.2, speed: 18, fade: 6) : 1
        var pts: [CGPoint] = []
        for i in 0..<n {
            let a = Double(i) / Double(n) * TAU, r = rad[i] * R * grow * (1 + 0.012 * sin(clock.T * 2 + Double(i)))
            pts.append(CGPoint(x: cx + cos(a) * r * born, y: cy + dy + sin(a) * r / born))
        }
        func mid(_ a: CGPoint, _ b: CGPoint) -> CGPoint { CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2) }
        var p = Path()
        p.move(to: mid(pts[n - 1], pts[0]))
        for i in 0..<n { p.addQuadCurve(to: mid(pts[i], pts[(i + 1) % n]), control: pts[i]) }
        p.closeSubpath()
        return p
    }
    /// 찍혀 나온 찰흙 모양: 도톰한 밑면, 윤기, 얼굴
    private func cookie(_ ctx: GraphicsContext, _ kind: Int, _ c: Color, k: Double, face: Bool, t: Double) {
        ctx.fill(shape(kind, 0, k * 0.16, k), with: .color(c)); ctx.fill(shape(kind, 0, k * 0.16, k), with: .color(.black.opacity(0.22)))
        ctx.fill(shape(kind, 0, 0, k), with: .color(c))
        Qe.shine(ctx, -k * 0.3, -k * (kind == 0 ? 0.2 : 0.42), k * 0.2, k * 0.1, o: 0.4)
        guard face else { return }
        let f = Pen(g: ctx, k: k), y = kind == 3 ? 0.12 : 0.0
        if (t * 0.8).truncatingRemainder(dividingBy: 3.1) < 0.1 { for s in [-1.0, 1.0] { f.l([(s * 0.27 - 0.09, y - 0.05), (s * 0.27 + 0.09, y - 0.05)], .ink, 0.06) } }
        else { f.eyes(0, y - 0.05, 0.27, 0.09) }
        f.smile(0, y + 0.2, 0.14); f.blush(0, y + 0.2, 0.48)
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        let T = clock.T, pad = Qe.pad(W, H), ty = tableY
        // 벽과 건너편에서 지켜보는 곰
        ctx.fill(Path(Qe.full(W, H)), with: .color(Color(hex: 0xf3e6cf)))
        Qe.wallpaper(ctx, W, -BLEED, ty, kind: 1, c: .white, o: 0.3, step: 44)
        if pad {
            Qe.window(ctx, CGRect(x: W * 0.14, y: ty * 0.22, width: ty * 0.62, height: ty * 0.5), t: T, curtain: .sage)
            Qe.shelf(ctx, W * 0.82, ty * 0.62, ty * 0.8)
            ctx.thing(.cake, W * 0.76, ty * 0.62, k: ty * 0.1, t: T, shadow: false); ctx.thing(.gift, W * 0.88, ty * 0.62, k: ty * 0.09, t: T, shadow: false)
        }
        let cheer = bear.joy < 1.1, b = bearAt
        bear.draw(ctx, b.x, b.y, k: bk, armL: cheer ? 2.5 : 0.5, armR: cheer ? 2.5 : 0.5, shadow: false, feet: false)
        // 탁자(나무 널) · 깔개
        ctx.fill(Path(CGRect(x: -BLEED, y: ty, width: W + BLEED * 2, height: H - ty + BLEED)), with: .color(Color(hex: 0xe7c794)))
        var x = -BLEED, n = 0
        while x < W + BLEED {
            if n % 2 == 0 { ctx.fill(Path(CGRect(x: x, y: ty, width: 86, height: H - ty + BLEED)), with: .color(.white.opacity(0.07))) }
            ctx.fill(Path(CGRect(x: x, y: ty, width: 2.5, height: H - ty + BLEED)), with: .color(Color(hex: 0x9a744a, opacity: 0.16)))
            x += 86; n += 1
        }
        ctx.fill(Path(CGRect(x: -BLEED, y: ty, width: W + BLEED * 2, height: 9)), with: .color(.white.opacity(0.38)))
        if !cheer { for s in [-1.0, 1.0] { ctx.fill(ellipsePath(b.x + s * bk * 0.72, ty + 2, bk * 0.24, bk * 0.17), with: .color(Color(hex: 0x8a5c38))) } }   // 탁자 모서리에 올린 손
        let mat = Qe.box(cx, cy, R * 2.75, R * 2.5)
        ctx.fill(Path(roundedRect: mat.offsetBy(dx: 0, dy: 3), cornerRadius: 22), with: .color(.black.opacity(0.08)))
        ctx.fill(Path(roundedRect: mat, cornerRadius: 22), with: .color(Color(hex: 0xcfe6dc)))
        var m = ctx
        m.clip(to: Path(roundedRect: mat, cornerRadius: 22))
        var sx = mat.minX + 18
        while sx < mat.maxX { m.fill(Path(CGRect(x: sx, y: mat.minY, width: 10, height: mat.height)), with: .color(.white.opacity(0.4))); sx += 34 }
        ctx.stroke(Path(roundedRect: mat.insetBy(dx: 9, dy: 9), cornerRadius: 15), with: .color(.white.opacity(0.6)), style: StrokeStyle(lineWidth: 3, dash: [1, 9], dashPhase: 0))
        if pad { drawProps(ctx); drawTable(ctx) }
        // 오븐 판과 빈 자리
        let s0 = slot(0), s5 = slot(5)
        let tray = CGRect(x: min(s0.x, s5.x) - ss * 0.64, y: min(s0.y, s5.y) - ss * 0.6, width: abs(s5.x - s0.x) + ss * 1.28, height: abs(s5.y - s0.y) + ss * 1.2)
        ctx.fill(Path(roundedRect: tray.offsetBy(dx: 0, dy: 7), cornerRadius: ss * 0.3), with: .color(.black.opacity(0.12)))
        ctx.fill(Path(roundedRect: tray.offsetBy(dx: 0, dy: 4), cornerRadius: ss * 0.3), with: .color(Color(hex: 0x8b98a6)))
        ctx.fill(Path(roundedRect: tray, cornerRadius: ss * 0.3), with: .color(Color(hex: 0xb9c5d1)))
        ctx.fill(Path(roundedRect: tray.insetBy(dx: ss * 0.1, dy: ss * 0.1), cornerRadius: ss * 0.22), with: .color(Color(hex: 0xf6efe0)))
        for i in cuts.count..<6 {
            let s = slot(i), next = i == cuts.count && flat > 0.4
            if next { Qe.glow(ctx, s.x, s.y, ss * 0.5, .mustard, t: T, o: 0.45) }
            ctx.fill(ellipsePath(s.x, s.y, ss * 0.3, ss * 0.3), with: .color(Color(hex: 0xe6dcc6)))
        }
        // 도마와 찰흙
        ctx.fill(ellipsePath(cx, cy + 10, R * 1.12, R * 1.12), with: .color(.black.opacity(0.1)))
        ctx.fill(ellipsePath(cx, cy + 6, R * 1.1, R * 1.1), with: .color(Color(hex: 0xa9814f)))
        ctx.fill(ellipsePath(cx, cy, R * 1.1, R * 1.1), with: .color(.beech))
        var bd = ctx
        bd.clip(to: ellipsePath(cx, cy, R * 1.1, R * 1.1))
        for j in 0..<4 { bd.stroke(ellipsePath(cx - R * 0.3, cy + R * 1.5, R * (1.1 + Double(j) * 0.42), R * (1.0 + Double(j) * 0.42)), with: .color(Color(hex: 0x8a6238, opacity: 0.13)), lineWidth: 3) }
        bd.fill(ellipsePath(cx, cy - R * 0.06, R * 1.1, R * 1.1), with: .color(.white.opacity(0.08)))
        ctx.fill(ellipsePath(cx + R * 0.86, cy - R * 0.5, R * 0.06, R * 0.06), with: .color(Color(hex: 0xa9814f)))   // 걸이 구멍
        let col = Self.colors[color], top = blob(0), under = blob(5 + (1 - flat) * R * 0.11)
        ctx.fill(blob(9 + (1 - flat) * R * 0.12, grow: 1.02), with: .color(.black.opacity(0.13)))
        ctx.fill(under, with: .color(col)); ctx.fill(under, with: .color(.black.opacity(0.22)))
        ctx.fill(top, with: .color(col))
        var d = ctx
        d.clip(to: top)
        d.fill(ellipsePath(cx - R * 0.14, cy - R * 0.16, R * 0.2, R * 0.11, -0.5), with: .color(.white.opacity(0.36 * (1 - flat * 0.6))))
        d.fill(ellipsePath(cx - R * 0.3, cy - R * 0.05, R * 0.05, R * 0.04), with: .color(.white.opacity(0.3 * (1 - flat * 0.6))))
        for q in dents {   // 손자국: 가장자리 없이 폭 눌린 자리만
            let o = 1 - q.t / 6
            d.fill(ellipsePath(cx + q.x, cy + q.y + 2, 17, 21, q.rot), with: .color(.black.opacity(0.07 * o)))
            d.fill(ellipsePath(cx + q.x, cy + q.y, 12, 15, q.rot), with: .color(.black.opacity(0.06 * o)))
            d.fill(ellipsePath(cx + q.x - 3, cy + q.y + 9, 8, 4, q.rot), with: .color(.white.opacity(0.12 * o)))
        }
        for h in holes {   // 찍어 낸 자리
            d.fill(shape(h.kind, cx + h.x, cy + h.y, cs * h.a * 1.1), with: .color(.black.opacity(0.26)))
            d.fill(shape(h.kind, cx + h.x, cy + h.y + 4, cs * h.a), with: .color(.beech))
        }
        if flat > 0.4, cuts.isEmpty, fingers.isEmpty, doneT < 0 {   // 이제 찍어도 된다는 귀띔: 틀 모양이 찰흙 위에 어른거린다
            ctx.fill(shape(cutter, cx, cy, cs * (1.05 + sin(T * 3.2) * 0.08)), with: .color(.white.opacity(0.3 + 0.12 * sin(T * 3.2))))
        }
        // 모양 틀과 찰흙 통
        for i in 0..<4 { drawCutter(ctx, i); drawPot(ctx, i) }
        if stampT < 0.32 {   // 틀이 꾹 내려찍힌다
            let e = stampT / 0.32, k = cs * (1.5 - Qe.back(min(1, e * 2)) * 0.42)
            var g = ctx
            g.opacity = e < 0.6 ? 1 : 1 - (e - 0.6) / 0.4
            g.stroke(shape(stampKind, stampAt.x, stampAt.y, k), with: .color(Self.cutterTint[stampKind]), style: StrokeStyle(lineWidth: max(5, cs * 0.24), lineJoin: .round))
        }
        // 찍혀 나온 모양(날아가는 중이거나 오븐 판 위)
        for cu in cuts {
            let s = slot(cu.slot), e = clamp((cu.t - 0.1) / 0.5, 0, 1), ez = Qe.ease(e), land = cu.t - 0.6
            let x = cu.x + (s.x - cu.x) * ez, k = cs + (ss * 0.36 - cs) * ez
            var y = cu.y + (s.y - cu.y) * ez - sin(e * .pi) * u * 0.16, rot = (1 - ez) * 0.7
            var sq = land >= 0 ? Qe.squash(land) : -min(0.12, cu.t * 1.2) * (1 - e)          // 떠날 때 길쭉하게, 내려앉을 때 납작하게
            if doneT >= 0 { let w = doneT * 7 + Double(cu.slot) * 0.9; y -= abs(sin(w)) * ss * 0.24; rot = sin(doneT * 9 + Double(cu.slot)) * 0.22; sq = -cos(w * 2) * 0.08 }
            if land >= 0 { Qe.shadow(ctx, x, s.y + k * 0.95, k * 0.8, o: 0.07) }
            var g = ctx
            g.translateBy(x: x, y: y); g.rotate(by: .radians(rot)); g.scaleBy(x: 1 - sq, y: 1 + sq)
            cookie(g, cu.kind, Self.colors[cu.c], k: k, face: land >= 0, t: T + Double(cu.slot) * 1.3)
        }
        sparks.draw(ctx)
    }

    /// 탁자 위 소품(큰 화면에서만): 밀대와 굴러다니는 찰흙 알
    /// 큰 화면의 넓은 탁자: 밀가루 자국, 밀가루 그릇과 나무 숟가락, 과자 접시, 뿌림 가루 그릇, 행주
    private func drawTable(_ ctx: GraphicsContext) {
        let mx = (W - span) / 2
        guard mx > 110 else { return }
        let r = min(mx * 0.36, 70), lx = mx * 0.52, rx = W - mx * 0.52
        for j in 0..<9 {                                                     // 밀가루 자국
            let x = j % 2 == 0 ? Qg.rnd(j, 0.618) * mx * 1.3 : W - Qg.rnd(j, 0.618) * mx * 1.3, y = tableY + 60 + Qg.rnd(j, 0.371) * (H - tableY - 120), k = r * (0.5 + Qg.rnd(j, 0.27) * 0.6)
            ctx.fill(ellipsePath(x, y, k, k * 0.6, Double(j)), with: .radialGradient(Gradient(colors: [.white.opacity(0.4), .white.opacity(0)]), center: CGPoint(x: x, y: y), startRadius: 0, endRadius: k))
        }
        // 행주(체크무늬)와 밀가루 그릇, 숟가락
        let by = cy - R * 1.72
        var tw = ctx; tw.translateBy(x: lx + r * 0.2, y: by + r * 0.3); tw.rotate(by: .radians(-0.22))
        let towel = CGRect(x: -r * 1.25, y: -r * 1.0, width: r * 2.5, height: r * 2.0)
        tw.fill(Path(roundedRect: towel.offsetBy(dx: 0, dy: 4), cornerRadius: 10), with: .color(.black.opacity(0.07))); tw.fill(Path(roundedRect: towel, cornerRadius: 10), with: .color(Color(hex: 0xfbf6ea)))
        var tc = tw; tc.clip(to: Path(roundedRect: towel, cornerRadius: 10))
        var q = towel.minX + 10; while q < towel.maxX { tc.fill(Path(CGRect(x: q, y: towel.minY, width: 9, height: towel.height)), with: .color(Color(hex: 0xef8d7a, opacity: 0.35))); q += 30 }
        q = towel.minY + 10; while q < towel.maxY { tc.fill(Path(CGRect(x: towel.minX, y: q, width: towel.width, height: 9)), with: .color(Color(hex: 0xef8d7a, opacity: 0.35))); q += 30 }
        func bowl(_ x: Double, _ y: Double, _ r: Double, _ c: UInt32, _ fill: UInt32) {
            ctx.fill(ellipsePath(x + 3, y + 8, r * 1.04, r * 1.0), with: .color(.black.opacity(0.12)))
            ctx.fill(ellipsePath(x, y + 4, r, r * 0.97), with: .color(Qb.dark(c, 0.25))); ctx.fill(ellipsePath(x, y, r, r * 0.97), with: .color(Color(hex: c)))
            ctx.fill(ellipsePath(x, y + r * 0.03, r * 0.82, r * 0.8), with: .color(Qb.dark(c, 0.18))); ctx.fill(ellipsePath(x, y + r * 0.08, r * 0.78, r * 0.74), with: .color(Color(hex: fill)))
            ctx.fill(ellipsePath(x - r * 0.5, y - r * 0.62, r * 0.3, r * 0.1, -0.5), with: .color(.white.opacity(0.5)))
        }
        bowl(lx, by, r, 0x8fb8e0, 0xfdfaf2)
        ctx.fill(ellipsePath(lx - r * 0.15, by, r * 0.45, r * 0.34), with: .color(.white.opacity(0.9)))
        var sp = ctx; sp.translateBy(x: lx + r * 0.2, y: by + r * 0.12); sp.rotate(by: .radians(-0.7))
        Qe.wood(sp, CGRect(x: 0, y: -r * 0.09, width: r * 1.5, height: r * 0.18), radius: r * 0.09, .maple, grain: false, under: 3); sp.fill(ellipsePath(0, 0, r * 0.26, r * 0.2), with: .color(.maple))
        // 다 구운 과자 접시
        let py = cy + R * 1.85, cook = Color(hex: 0xe9b96e), dark = Color(hex: 0xc99548)
        ctx.fill(ellipsePath(lx + 3, py + 7, r * 1.12, r * 1.08), with: .color(.black.opacity(0.1)))
        ctx.fill(ellipsePath(lx, py, r * 1.1, r * 1.06), with: .color(Color(hex: 0xfdfaf2))); ctx.stroke(ellipsePath(lx, py, r * 0.8, r * 0.77), with: .color(Color(hex: 0xbfd6e6)), lineWidth: 3)
        let d = ctx.pen(lx, py, k: r)
        d.star(-0.36, -0.26 + 0.05, 0.36, dark, 0.2); d.star(-0.36, -0.26, 0.36, cook, 0.2)
        d.e(0.4, -0.08, 0.31, 0.31, dark); d.e(0.4, -0.13, 0.31, 0.31, cook); d.e(0.4, -0.13, 0.11, 0.11, Color(hex: 0xfdfaf2))
        Qg.heart(ctx, lx - r * 0.02, py + r * 0.47, r * 0.33, dark); Qg.heart(ctx, lx - r * 0.02, py + r * 0.42, r * 0.33, cook)
        // 뿌림 가루 그릇
        let sy2 = cy + R * 1.8
        bowl(rx, sy2, r * 0.8, 0xf2a0b0, 0xfdfaf2)
        for j in 0..<16 {
            let a = Qg.rnd(j, 0.618) * TAU, rr = sqrt(Qg.rnd(j, 0.371)) * r * 0.5, col = Self.colors[j % 4]
            ctx.fill(Path(roundedRect: Qe.box(rx + cos(a) * rr, sy2 + r * 0.06 + sin(a) * rr * 0.9, 9, 4.5), cornerRadius: 2.2).applying(CGAffineTransform(translationX: -(rx + cos(a) * rr), y: -(sy2 + r * 0.06 + sin(a) * rr * 0.9)).concatenating(CGAffineTransform(rotationAngle: a * 3)).concatenating(CGAffineTransform(translationX: rx + cos(a) * rr, y: sy2 + r * 0.06 + sin(a) * rr * 0.9))), with: .color(col))
        }
        for j in 0..<5 { let x = rx - r * 1.2 + Qg.rnd(j, 0.53) * r * 0.9, y = sy2 + r * 0.9 + Qg.rnd(j, 0.29) * r * 0.5; ctx.fill(ellipsePath(x, y, 4.5, 2.6, Double(j)), with: .color(Self.colors[(j + 1) % 4])) }
    }

    private func drawProps(_ ctx: GraphicsContext) {
        let k = br * 0.9
        var g = ctx
        g.translateBy(x: wide ? W * 0.94 : W * 0.9, y: cy + R * 0.1); g.rotate(by: .radians(1.36))
        g.fill(Path(roundedRect: CGRect(x: -k * 2.6, y: -k * 0.16 + 5, width: k * 5.2, height: k * 0.32), cornerRadius: k * 0.16), with: .color(.black.opacity(0.1)))
        g.fill(Path(roundedRect: CGRect(x: -k * 2.6, y: -k * 0.16, width: k * 5.2, height: k * 0.32), cornerRadius: k * 0.16), with: .color(.coral))
        Qe.wood(g, CGRect(x: -k * 1.7, y: -k * 0.42, width: k * 3.4, height: k * 0.84), radius: k * 0.4, .maple, under: 5)
        let spots: [(Double, Double)] = wide ? [(-2.9, 0.9), (-2.75, -0.2), (-3.0, -0.95)] : [(-1.85, 0.75), (-1.95, -0.2), (-1.8, -0.95)]
        for (i, q) in spots.enumerated() {
            let x = cx + q.0 * R, y = cy + q.1 * R, r = k * (0.34 + Double(i) * 0.07), c = Self.colors[(color + i + 1) % 4]
            Qe.shadow(ctx, x, y + r, r * 1.1); Qe.solid(ctx, ellipsePath(x, y, r, r * 0.92), c, under: r * 0.3); Qe.shine(ctx, x - r * 0.3, y - r * 0.4, r * 0.25, r * 0.13)
        }
    }
    /// 과자 틀: 도톰한 띠. 고른 틀은 들려서 살랑거린다
    private func drawCutter(_ ctx: GraphicsContext, _ i: Int) {
        let q = tool(i, pot: false), on = i == cutter, T = clock.T, tint = Self.cutterTint[i]
        let sq = Qe.squash(tapCut[i]), lift = on ? 6 + sin(T * 3) * 1.5 : 0, wig = on && shake < 0.4 ? sin(shake * 40) * 5 : 0
        let k = br * (on ? 0.98 : 0.84)
        if on { Qe.glow(ctx, q.x, q.y + 2, br * 1.5, tint, t: T, o: 0.4) }
        ctx.fill(shape(i, q.x, q.y + 5 + lift * 0.7, k * 1.02), with: .color(.black.opacity(on ? 0.12 : 0.1)))
        var g = ctx
        g.translateBy(x: q.x + wig, y: q.y - lift); g.rotate(by: .radians(on ? sin(T * 2.2) * 0.06 : 0)); g.scaleBy(x: 1 - sq, y: 1 + sq)
        var ring = shape(i, 0, 0, k)
        ring.addPath(shape(i, 0, 0, k * (i == 0 ? 0.66 : 0.72)))
        g.fill(ring.applying(CGAffineTransform(translationX: 0, y: 5)), with: .color(tint), style: FillStyle(eoFill: true))
        g.fill(ring.applying(CGAffineTransform(translationX: 0, y: 5)), with: .color(.black.opacity(0.22)), style: FillStyle(eoFill: true))
        g.fill(ring, with: .color(tint), style: FillStyle(eoFill: true))
        Qe.shine(g, -k * 0.55, -k * (i == 0 ? 0.28 : 0.6), k * 0.2, k * 0.08, o: 0.55)
    }
    /// 찰흙 통: 뚜껑 없는 둥근 통에 담긴 색 찰흙
    private func drawPot(_ ctx: GraphicsContext, _ i: Int) {
        let p = tool(i, pot: true), sel = i == color, T = clock.T, c = Self.colors[i]
        let sq = Qe.squash(tapPot[i]), pk = br * (sel ? 0.98 : 0.86)
        if sel { Qe.glow(ctx, p.x, p.y, br * 1.5, .white, t: T, o: 0.55) }
        ctx.fill(ellipsePath(p.x, p.y + 6, pk * 1.02, pk * 1.02), with: .color(.black.opacity(0.1)))
        var g = ctx
        g.translateBy(x: p.x, y: p.y); g.scaleBy(x: 1 + sq, y: 1 - sq)
        g.fill(ellipsePath(0, 4, pk, pk), with: .color(Color(hex: 0xd3c8b4)))
        g.fill(ellipsePath(0, 0, pk, pk), with: .color(Color(hex: 0xfbf6ea)))
        g.fill(ellipsePath(0, 1, pk * 0.8, pk * 0.8), with: .color(c)); g.fill(ellipsePath(0, 1, pk * 0.8, pk * 0.8), with: .color(.black.opacity(0.2)))
        let wob = sel ? sin(T * 3) * 0.03 : 0
        g.fill(ellipsePath(0, -1, pk * 0.74 * (1 + wob), pk * 0.72 * (1 - wob)), with: .color(c))
        var sw = Path()
        sw.addArc(center: CGPoint(x: 0, y: 0), radius: pk * 0.36, startAngle: .radians(0.4), endAngle: .radians(4.2), clockwise: false)
        g.stroke(sw, with: .color(.black.opacity(0.1)), style: StrokeStyle(lineWidth: pk * 0.13, lineCap: .round))
        Qe.shine(g, -pk * 0.3, -pk * 0.36, pk * 0.2, pk * 0.1)
    }

    // MARK: 손
    /// 누른 쪽으로 찰흙이 퍼진다. 찰흙 밖이면 false
    private func press(_ x: Double, _ y: Double, _ amt: Double) -> Bool {
        let d = hypot(x - cx, y - cy), n = rad.count
        guard d < edge(x, y) + 34 else { return false }
        var ang = atan2(y - cy, x - cx)
        if ang < 0 { ang += TAU }
        let far = min(1, d / (R * 0.3))
        for i in 0..<n {
            var da = abs(Double(i) / Double(n) * TAU - ang)
            if da > .pi { da = TAU - da }
            rad[i] = min(1, rad[i] + amt * (exp(-da * da / 0.35) * far + 0.3))
        }
        return true
    }
    private func dent(_ x: Double, _ y: Double) {
        dents.append(Dent(x: x - cx, y: y - cy, rot: Double.random(in: -0.5...0.5)))
        if dents.count > 12 { dents.removeFirst() }
    }
    private func stamp(_ x: Double, _ y: Double) {
        guard doneT < 0, cuts.count < 6 else { return }
        guard flat > 0.4, hypot(x - cx, y - cy) + cs * 0.8 < edge(x, y) else { plop = 0; S.squish(0.6); return }   // 아직 두껍다: 출렁
        if holes.contains(where: { hypot(cx + $0.x - x, cy + $0.y - y) < cs * 1.7 }) { Cheer.nope(); shake = 0; return }   // 이미 찍은 자리
        holes.append(Hole(kind: cutter, x: x - cx, y: y - cy))
        cuts.append(Cut(kind: cutter, c: color, x: x, y: y, slot: cuts.count))
        stampT = 0; stampAt = CGPoint(x: x, y: y); stampKind = cutter; bear.gasp()
        S.thock(); S.pop(); Haptic.buzz(9)
        sparks.burst(x, y, n: 6, kind: 0, speed: 120, colors: [Self.colors[color], .white])
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        let x = Double(p.x), y = Double(p.y)
        switch phase {
        case .began:
            for i in 0..<4 {
                let a = tool(i, pot: false), b = tool(i, pot: true)
                if hypot(x - a.x, y - a.y) < br * 1.25 { cutter = i; tapCut[i] = 0; S.tick(i); S.wood(PENTA[i + 3], 0.6); Haptic.buzz(5); return }
                if hypot(x - b.x, y - b.y) < br * 1.25 {
                    color = i; tapPot[i] = 0; plop = 0.12; S.squish(0.7); S.glass(PENTA[i + 4], 0.4); Haptic.buzz(5)
                    sparks.burst(cx, cy, n: 8, kind: 3, speed: 130, colors: [Self.colors[i]]); return
                }
            }
            if hypot(x - bearAt.x, y - (bearAt.y - bk * 2)) < bk * 0.9, y < tableY + 6 {   // 곰: 간질간질
                bear.cheer(); S.boing(PENTA[5], 0.4); Haptic.buzz(5); sparks.hearts(x, y - 24, n: 1); return
            }
            if let i = cuts.indices.first(where: { cuts[$0].t > 0.6 && hypot(x - slot(cuts[$0].slot).x, y - slot(cuts[$0].slot).y) < ss * 0.5 }) {   // 판 위의 모양: 폴짝
                cuts[i].t = 0.6; S.boing(PENTA[4 + cuts[i].slot], 0.4); Haptic.buzz(4); return
            }
            let on = doneT < 0 && press(x, y, 0.035)
            fingers[id] = Finger(x: x, y: y, t0: clock.T, on: on)
            if on { dent(x, y); S.squish(0.8); Haptic.buzz(5) } else { S.knock(.wood, 0.3); sparks.add(0, x, y, vy: -60, life: 0.5, size: 0.6) }
        case .moved:
            guard var f = fingers[id] else { return }
            let d = hypot(x - f.x, y - f.y)
            f.travel += d; f.x = x; f.y = y
            fingers[id] = f
            guard doneT < 0, press(x, y, d * 0.0011) else { return }
            step += d
            for i in holes.indices where hypot(cx + holes[i].x - x, cy + holes[i].y - y) < cs * 1.2 { holes[i].a -= d * 0.012 }   // 문지르면 구멍이 메워진다
            holes.removeAll { $0.a < 0.3 }
            if step > 38, clock.T - squishAt > 0.07 { step = 0; squishAt = clock.T; dent(x, y); S.squish(clamp(d * 0.05, 0.2, 0.45)); Haptic.buzz(4) }
        case .ended:
            guard let f = fingers.removeValue(forKey: id) else { return }
            if f.on, f.travel < 14, clock.T - f.t0 < 0.45 { stamp(x, y) }
        }
    }
}

extension Play {
    static let dough = Play(id: "dough", name: "찰흙 찍기", hint: "찰흙을 문질러 펴고 모양 틀로 찍어요.", make: { QeHost.make { DoughPlay() } }) { g, t in
        let d = g.pen(50, 84, k: 30), hop = abs(sin(t * 2)), sq = cos(t * 4) * 0.06
        d.e(0, -0.22, 1.3, 0.5, .beech); d.e(0, -0.28, 1.3, 0.5, .maple)                       // 도마
        d.e(0, -0.36, 1.02, 0.36, Color(hex: 0xb9483a)); d.e(0, -0.44, 1.02, 0.36, .coral)     // 편 찰흙
        d.star(0, -0.44, 0.24, Color(hex: 0xb9483a)); d.e(-0.55, -0.56, 0.16, 0.06, .white.opacity(0.4), -0.3)
        let s = Pen(g: d.turned(0, -1.3 - hop * 0.45, sin(t * 2) * 0.2).g, k: 30 * (1 + sq))    // 튀어 나온 별
        s.star(0, 0.06, 0.5, Color(hex: 0xd9a92a)); s.star(0, 0, 0.5, .mustard); s.eyes(0, -0.02, 0.14, 0.05); s.smile(0, 0.1, 0.07)
    }
}
