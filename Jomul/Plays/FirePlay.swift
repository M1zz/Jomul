import SwiftUI

/// 소방서 — 창문마다 웃는 꼬마 불꽃이 앉은 집과 그 앞 길가의 소방차. 아무 데나 끌면 물줄기가 포물선으로 손가락까지 날아간다
/// (멀수록 세게). 물을 맞는 불꽃은 줄어들다 치익 꺼지고, 그 창으로 식구가 고개를 내민다.
/// 다 끄면 사다리 끝을 끌어 고양이 창문에 대 주고, 고양이가 내려온다. 소방관 여우가 곁에서 응원한다.
final class FirePlay: ToyModel {
    private var clock = Clock(), sparks = Sparks(), pal = QeFriend(.fox, hat: 4, tint: .coral)
    private var W = 0.0, H = 0.0
    private var u: Double { Qe.unit(W, H) }
    private var flames = [Double](repeating: 0, count: 6), outT = [Double](repeating: -1, count: 6), who: [K] = [.chick, .frog, .bear, .penguin, .duck, .owl]
    private var catWin = 0, wall: UInt32 = 0xfbf0dc, round = 0, started = false
    private var stage = 0, stageT = 0.0                         // 0 불 끄기, 1 사다리, 2 고양이 내려오는 중, 3 잔치
    private var aim: (id: Int, x: Double, y: Double)?, grab: Int?, ladderTop: CGPoint?
    private var hissT = 0.0, stepN = 0, kick = 9.0

    private var wide: Bool { Qg.wide(W, H) }
    private var pad: Bool { Qe.pad(W, H) }
    private var cols: Int { wide ? 3 : 2 }
    private var rows: Int { wide ? 2 : 3 }
    private var gy: Double { H * 0.8 }                           // 집이 선 길가
    private var bw: Double { min(W * (wide ? 0.44 : 0.52), wide ? 600 : 440) }
    private var bh: Double { min(gy - H * 0.14, bw * (wide ? 0.75 : 2.4), 760) }
    private var bx: Double { wide ? W * 0.5 - (pad ? bw * 0.2 : 0) : W * 0.95 - bw - (pad ? W * 0.12 : 0) }
    private var by: Double { gy - bh }
    private var ww: Double { bw / Double(cols) * 0.6 }
    private var frac: Double { wide ? 0.64 : 0.76 }           // 창문들이 차지하는 높이(나머지는 문)
    private var wh: Double { min(bh * frac / Double(rows) * 0.66, ww * 1.2) }
    private func win(_ i: Int) -> CGPoint { CGPoint(x: bx + bw * (Double(i % cols) + 0.5) / Double(cols), y: by + bh * (0.07 + (Double(i / cols) + 0.5) * frac / Double(rows))) }
    private var k: Double { clamp(u * 0.15, 44, 96) }            // 소방차 크기
    private var ex: Double { wide ? bx - k * 2.9 : max(k * 1.45, bx - k * 1.5) }
    private var ey: Double { H * 0.95 }
    private var nozzle: CGPoint { CGPoint(x: ex + k * 0.34, y: ey - k * 1.62) }
    private var base: CGPoint { CGPoint(x: ex - k * 0.75, y: ey - k * 1.22) }
    private var top: CGPoint { ladderTop ?? CGPoint(x: Double(base.x) + k * 1.55, y: Double(base.y) - k * 0.12) }
    private var palK: Double { clamp(u * 0.075, 28, 48) }
    private var palAt: (x: Double, y: Double) { wide ? (bx - palK * 1.5, gy + palK * 1.0) : (bx + bw * 0.83, gy + palK * 1.0) }

    private func newRound() {
        catWin = Int.random(in: 0..<4)
        flames = [Double](repeating: 0, count: 6); outT = [Double](repeating: -1, count: 6); who.shuffle()
        for i in (0..<6).filter({ $0 != catWin }).shuffled().prefix(min(5, 3 + round / 2)) { flames[i] = 1 }
        wall = [UInt32(0xfbf0dc), 0xf6d6bc, 0xd6e8dc, 0xe0daf2][round % 4]
        stage = 0; stageT = 0; ladderTop = nil; round += 1
    }

    /// 물줄기: 호스 끝에서 손가락까지 가는 포물선 위의 점들
    private func arc(_ x: Double, _ y: Double) -> [CGPoint] {
        let n = nozzle, dx = x - Double(n.x), dy = y - Double(n.y), g = u * 2.5
        let T = 0.45 + hypot(dx, dy) / (u * 2.2), vx = dx / T, vy = dy / T - g * T / 2
        return (0...20).map { let t = T * Double($0) / 20; return CGPoint(x: Double(n.x) + vx * t, y: Double(n.y) + vy * t + g * t * t / 2) }
    }

    func tick(_ date: Date, _ size: CGSize) {
        W = Double(size.width); H = Double(size.height)
        if !started {
            started = true; newRound()
            if Qe.demo == 1 { let i = flames.firstIndex(where: { $0 > 0 }) ?? 0; flames[i] = 0.55; aim = (-9, Double(win(i).x), Double(win(i).y)); if let j = flames.lastIndex(where: { $0 > 0 }), j != i { flames[j] = 0; outT[j] = 1 } }   // (확인용) 물 뿌리는 중
            if Qe.demo >= 2 { for i in 0..<6 where flames[i] > 0 { flames[i] = 0; outT[i] = 1 }; let c = win(catWin); ladderTop = CGPoint(x: Double(c.x), y: Double(c.y) + wh * 0.5); stage = Qe.demo; stageT = Qe.demo == 2 ? 1.0 : 0.3 }   // (확인용) 고양이 구하기
        }
        let dt = clock.step(date); sparks.tick(dt); pal.tick(dt)
        stageT += dt; kick += dt
        for i in 0..<6 where outT[i] >= 0 { outT[i] += dt }
        if let a = aim {
            pal.watch(a.x, a.y, from: palAt.x, palAt.y, k: palK)
            hissT += dt; if hissT > 0.1 { hissT = 0; S.squish(0.18 + Double.random(in: 0...0.06)) }
            sparks.add(3, a.x + Double.random(in: -8...8), a.y, vx: Double.random(in: -110...110), vy: Double.random(in: -200...(-60)), life: 0.5, c: Color(hex: 0x8ecbe8), size: 0.9)
            for i in 0..<6 where flames[i] > 0 && hypot(a.x - Double(win(i).x), a.y - Double(win(i).y)) < max(44, min(ww, wh) * 0.75) {
                flames[i] -= dt * 0.55
                if Double.random(in: 0...1) < dt * 10 { sparks.add(6, Double(win(i).x), Double(win(i).y) - wh * 0.2, vy: -70, life: 0.9) }
                if flames[i] <= 0 {     // 치익, 꺼졌다
                    flames[i] = 0; outT[i] = 0; S.splash(0.55); Cheer.good(i); pal.cheer()
                    for _ in 0..<5 { sparks.add(6, Double(win(i).x) + Double.random(in: -12...12), Double(win(i).y), vy: -90, life: 1.2, size: 1.3) }
                    if flames.allSatisfy({ $0 == 0 }) { stage = 1; stageT = 0; S.mew() }
                }
            }
        }
        if stage == 2 {
            if Int(stageT * 5) != stepN { stepN = Int(stageT * 5); S.wood(PENTA[max(0, 9 - stepN)], 0.4) }
            if stageT > 2, Qe.demo != 2 { stage = 3; stageT = 0; pal.cheer(); Cheer.win(&sparks, ex, ey - k * 1.9); sparks.hearts(ex, ey - k * 2.3); S.mew() }
        } else if stage == 3, stageT > 2.7, Qe.demo != 3 { newRound() }
    }

    // MARK: 그리기

    private func drawFlame(_ ctx: GraphicsContext, _ x: Double, _ y: Double, _ s: Double, _ ph: Double, hit: Bool) {
        let d = ctx.pen(x, y, k: s), f = sin(clock.T * 9 + ph) * 0.12, f2 = sin(clock.T * 7 + ph * 2) * 0.1
        d.p([(-0.78, 0.15), (-0.86, -0.3), (-0.5, -0.62), (f * 2 - 0.3, -1.05 + f2), (f * 2, -1.45 + f), (0.36, -0.8), (0.62 + f2, -0.95), (0.8, -0.3), (0.78, 0.15)], Color(hex: 0xe8604a))
        d.e(0, 0.15, 0.78, 0.62, Color(hex: 0xe8604a))
        d.p([(-0.62, 0.15), (-0.5, -0.5), (f * 2, -1.2 + f), (0.5, -0.5), (0.62, 0.15)], Color(hex: 0xf28a3a)); d.e(0, 0.17, 0.62, 0.56, Color(hex: 0xf28a3a))
        d.p([(-0.4, 0.3), (-0.25, -0.2), (f, -0.7), (0.25, -0.2), (0.4, 0.3)], Color(hex: 0xfbd04a)); d.e(0, 0.3, 0.4, 0.34, Color(hex: 0xfbd04a))
        if hit { for sg in [-1.0, 1.0] { d.l([(sg * 0.24 - 0.09, 0.0), (sg * 0.24, 0.07), (sg * 0.24 + 0.09, 0.0)], .ink, 0.05) }; d.e(0, 0.3, 0.07, 0.08, .ink) }   // 물을 맞으면 눈을 꼭 감는다
        else { d.eyes(0, 0.05, 0.24, 0.085); d.smile(0, 0.26, 0.13) }
        d.blush(0, 0.24, 0.42)
    }

    private func drawCat(_ ctx: GraphicsContext, _ x: Double, _ y: Double, _ s: Double, body: Bool, happy: Bool = false) {
        let d = ctx.pen(x, y, k: s), fur = Color(hex: 0xf2a654), dark = Color(hex: 0xd98838), tan = Color(hex: 0xfdf3e0)
        if body { d.l([(0.35, 0.62), (0.8, 0.3 + sin(clock.T * 5) * 0.15)], dark, 0.16); d.e(0, 0.38, 0.44, 0.5, fur); d.e(0, 0.46, 0.26, 0.32, tan) }
        for sg in [-1.0, 1.0] { d.p([(sg * 0.54, -0.6), (sg * 0.48, -1.12), (sg * 0.12, -0.84)], fur); d.p([(sg * 0.47, -0.7), (sg * 0.44, -0.98), (sg * 0.24, -0.82)], Color(hex: 0xf3b8c2)) }
        d.e(0, -0.5, 0.6, 0.48, fur); d.e(0, -0.36, 0.22, 0.15, tan)
        for j in [-1.0, 0.0, 1.0] { d.l([(j * 0.12, -0.93), (j * 0.1, -0.8)], dark, 0.05) }
        if happy { for sg in [-1.0, 1.0] { d.l([(sg * 0.25 - 0.09, -0.54), (sg * 0.25, -0.62), (sg * 0.25 + 0.09, -0.54)], .ink, 0.05) } } else { d.eyes(0, -0.56, 0.25, 0.085) }
        d.e(0, -0.42, 0.05, 0.04, Color(hex: 0xe9867a)); d.blush(0, -0.38, 0.42)
        if !body { for sg in [-1.0, 1.0] { d.e(sg * 0.32, 0, 0.15, 0.1, fur) } }
    }

    private func drawStreet(_ ctx: GraphicsContext) {
        let T = clock.T, s = u
        Qe.sky(ctx, W, H, 0xbfe3f2, 0xeef7f4, to: gy)
        Qe.sun(ctx, W * (wide ? 0.3 : 0.16), H * (wide ? 0.2 : 0.19), clamp(s * 0.06, 22, 40), t: T)
        for i in 0..<3 { let sp = W + 300; Qe.cloud(ctx, (Qg.rnd(i, 0.41) * sp + T * (5 + Double(i) * 2)).truncatingRemainder(dividingBy: sp) - 150, H * (0.16 + 0.09 * Double(i)), s * (0.055 - Double(i) * 0.008)) }
        // 먼 동네
        var x = -BLEED, i = 0
        while x < W + BLEED {
            let w = s * (0.14 + Qg.rnd(i, 0.37) * 0.1), h = s * (0.16 + Qg.rnd(i, 0.73) * 0.26)
            ctx.fill(Path(roundedRect: CGRect(x: x, y: gy - h, width: w, height: h + 10), cornerRadius: 6), with: .color(Color(hex: [0xd3e6ea, 0xdce9e2, 0xe6e2ee][i % 3])))
            for j in 0..<Int(h / (s * 0.07)) { ctx.fill(Path(roundedRect: CGRect(x: x + w * 0.2, y: gy - h + s * 0.03 + Double(j) * s * 0.07, width: w * 0.6, height: s * 0.025), cornerRadius: 3), with: .color(.white.opacity(0.45))) }
            x += w + s * 0.02; i += 1
        }
        Qe.tree(ctx, wide ? W * 0.05 : W * 0.08, gy + 4, clamp(s * 0.12, 40, 70), t: T, shadow: false)
        if pad { Qe.tree(ctx, W * 0.93, gy + 4, 76, t: T, leaf: 0x7ccf9f, shadow: false); Qe.bush(ctx, W * 0.84, gy + 6, 40) }
        // 길가와 찻길
        let road = gy + (H - gy) * 0.32
        ctx.fill(Path(CGRect(x: -BLEED, y: gy, width: W + BLEED * 2, height: H - gy + BLEED)), with: .color(Color(hex: 0xe6e1d6)))
        ctx.fill(Path(CGRect(x: -BLEED, y: gy, width: W + BLEED * 2, height: 5)), with: .color(.white.opacity(0.5)))
        var tx = -BLEED; while tx < W + BLEED { ctx.fill(Path(CGRect(x: tx, y: gy, width: 2.5, height: road - gy)), with: .color(.black.opacity(0.05))); tx += clamp(s * 0.16, 50, 84) }
        ctx.fill(Path(CGRect(x: -BLEED, y: road, width: W + BLEED * 2, height: H - road + BLEED)), with: .color(Color(hex: 0x8d93a3)))
        ctx.fill(Path(CGRect(x: -BLEED, y: road, width: W + BLEED * 2, height: 6)), with: .color(Color(hex: 0xc9c4b8)))
        var dx = -BLEED; while dx < W + BLEED { ctx.fill(Path(roundedRect: CGRect(x: dx, y: road + (H - road) * 0.62, width: 44, height: 7), cornerRadius: 3.5), with: .color(.white.opacity(0.55))); dx += 96 }
        // 소화전
        let hx = wide ? bx + bw + palK * 1.6 : W * 0.04 + palK * 0.2, h = ctx.pen(hx, gy + (road - gy) * 0.7, k: palK * 0.8)
        if hx < W - palK {
            Qe.shadow(ctx, hx, gy + (road - gy) * 0.7, palK * 0.6)
            h.r(-0.32, -1.2, 0.64, 1.2, 0.1, .coral); h.dome(0, -1.2, 0.36, 0.3, .coral); h.r(-0.42, -0.14, 0.84, 0.16, 0.06, Color(hex: 0xc94e3a)); h.e(0, -1.56, 0.1, 0.08, Color(hex: 0xc94e3a))
            for sg in [-1.0, 1.0] { h.r(sg * 0.42 - 0.12, -0.84, 0.24, 0.22, 0.06, Color(hex: 0xc94e3a)) }
            h.e(0, -0.72, 0.15, 0.15, Color(hex: 0xfbe07a)); h.r(-0.24, -1.14, 0.1, 0.9, 0.05, .white.opacity(0.25))
        }
    }

    private func drawHouse(_ ctx: GraphicsContext) {
        let T = clock.T, m = min(ww, wh)
        Qe.shadow(ctx, bx + bw / 2, gy + 4, bw * 0.56, o: 0.08)
        ctx.volume(CGRect(x: bx, y: by, width: bw, height: bh)) { l in
            Qe.solid(l, Path(roundedRect: CGRect(x: bx, y: by, width: bw, height: bh + 2), cornerRadius: 10), Color(hex: wall), under: 0)
            var c = l; c.clip(to: Path(roundedRect: CGRect(x: bx, y: by, width: bw, height: bh + 2), cornerRadius: 10))
            for j in 0..<14 {                                   // 벽돌 몇 장
                let x = bx + Qg.rnd(j, 0.618) * bw, y = by + Qg.rnd(j, 0.371) * bh, w = clamp(bw * 0.09, 18, 34)
                c.fill(Path(roundedRect: CGRect(x: x, y: y, width: w, height: w * 0.4), cornerRadius: 3), with: .color(Qb.dark(wall, 0.1).opacity(0.7)))
            }
            c.fill(Path(CGRect(x: bx + bw * 0.86, y: by, width: bw * 0.14, height: bh + 2)), with: .color(.black.opacity(0.05)))
            c.fill(Path(CGRect(x: bx, y: gy - bh * 0.03, width: bw, height: bh * 0.04)), with: .color(Qb.dark(wall, 0.2)))
            Qe.solid(l, Path(roundedRect: CGRect(x: bx - 10, y: by - 12, width: bw + 20, height: clamp(bh * 0.05, 18, 32)), cornerRadius: 8), .coral, under: 5)
        }
        // 문과 차양
        let dh = bh * (wide ? 0.2 : 0.15), dw = min(clamp(bw * 0.2, 36, 84), dh * 0.72), dx = bx + bw / 2
        Qe.wood(ctx, CGRect(x: dx - dw / 2, y: gy - dh, width: dw, height: dh), radius: dw * 0.14, .walnut, grain: false, under: 0)
        ctx.fill(ellipsePath(dx, gy - dh * 0.66, dw * 0.2, dw * 0.2), with: .color(Color(hex: 0xbfe3f2))); ctx.fill(ellipsePath(dx + dw * 0.3, gy - dh * 0.4, 3.5, 3.5), with: .color(.mustard))
        let aw = dw * 1.7, ay = gy - dh - dw * 0.34
        for j in 0..<6 { ctx.fill(Path(CGRect(x: dx - aw / 2 + aw * Double(j) / 6, y: ay, width: aw / 6 + 0.5, height: dw * 0.3)), with: .color(j % 2 == 0 ? .coral : Color(hex: 0xfdfdfb))) }
        for j in 0..<6 { ctx.fill(ellipsePath(dx - aw / 2 + aw * (Double(j) + 0.5) / 6, ay + dw * 0.3, aw / 12, dw * 0.09), with: .color(j % 2 == 0 ? .coral : Color(hex: 0xfdfdfb))) }
        for i in 0..<6 {
            let c = win(i), x = Double(c.x), y = Double(c.y), r = CGRect(x: x - ww / 2, y: y - wh / 2, width: ww, height: wh), lit = flames[i] > 0
            if i == catWin, stage == 1 { Qe.glow(ctx, x, y, m * 1.1, .mustard, t: T, o: 0.7) }
            ctx.fill(Path(roundedRect: r.insetBy(dx: -5, dy: -5).offsetBy(dx: 0, dy: 3), cornerRadius: 10), with: .color(.black.opacity(0.1)))
            ctx.fill(Path(roundedRect: r.insetBy(dx: -5, dy: -5), cornerRadius: 10), with: .color(Color(hex: 0xfdfdfb)))
            ctx.fill(Path(roundedRect: r, cornerRadius: 6), with: .linearGradient(Gradient(colors: lit ? [Color(hex: 0xffe9b8), Color(hex: 0xffd08a)] : [Color(hex: 0x9fc4e2), Color(hex: 0x7fa9cf)]), startPoint: CGPoint(x: x, y: r.minY), endPoint: CGPoint(x: x, y: r.maxY)))
            var g = ctx
            g.clip(to: Path(roundedRect: r, cornerRadius: 6))
            if !lit { g.fill(ellipsePath(x - ww * 0.2, y - wh * 0.2, ww * 0.08, wh * 0.3, 0.5), with: .color(.white.opacity(0.3))) }
            if outT[i] >= 0, i != catWin {                      // 불이 꺼진 창으로 식구가 고개를 내민다
                let up = Qe.back(outT[i] / 0.5)
                g.thing(who[i], x, y + wh * 0.5 + m * 0.6 * (1 - up) + m * 0.02, k: m * 0.36, t: T, a: outT[i] < 1 ? outT[i] : 0, flip: i % 2 == 0, shadow: false)
            }
            if lit {
                let hit = aim.map { hypot($0.x - x, $0.y - y) < max(44, m * 0.75) } ?? false
                drawFlame(g, x + (hit ? sin(T * 40) * 2 : 0), y + wh * 0.26 + sin(T * 4 + Double(i)) * 2, m * 0.44 * (0.4 + 0.6 * flames[i]), Double(i), hit: hit)
            }
            if i == catWin, stage < 2 { drawCat(g, x, y + wh * 0.5 - m * 0.08 - abs(sin(T * (stage == 1 ? 6 : 2))) * m * 0.06, m * 0.5, body: false) }
            Qe.solid(ctx, Path(roundedRect: CGRect(x: x - ww / 2 - 9, y: y + wh / 2 + 2, width: ww + 18, height: 9), cornerRadius: 4), Color(hex: 0xfdfdfb), under: 3)
        }
    }

    private func drawTruck(_ ctx: GraphicsContext) {
        let T = clock.T, jit = sin(T * 30) * (aim != nil ? 1.2 : 0), sq = Qg.wob(kick, 0.05, speed: 18, fade: 6)
        ctx.fill(ellipsePath(ex, ey + k * 0.03, k * 1.45, k * 0.12), with: .color(.black.opacity(0.16)))
        var c = ctx; c.translateBy(x: ex, y: ey + jit); c.scaleBy(x: 1 + sq, y: 1 - sq)
        c.volume(CGRect(x: -k * 1.5, y: -k * 1.8, width: k * 3, height: k * 1.8)) { l in
            let d = Pen(g: l, k: k), red = Color(hex: 0xe8604a), steel = Color(hex: 0xaab4be)
            Qe.solid(l, Path(roundedRect: CGRect(x: -1.36 * k, y: -1.08 * k, width: 2.0 * k, height: 0.82 * k), cornerRadius: 0.12 * k), red, under: k * 0.09)
            Qe.solid(l, d.path([(0.56, -0.26), (0.56, -1.4), (1.02, -1.4), (1.36, -0.9), (1.4, -0.26)]), red, under: k * 0.09)
            d.p([(0.7, -1.28), (0.98, -1.28), (1.24, -0.88), (0.7, -0.88)], Color(hex: 0xd3ecf5)); d.p([(0.76, -1.24), (0.9, -1.24), (0.82, -0.92), (0.72, -0.92)], .white.opacity(0.6))
            d.r(-1.36, -0.68, 2.74, 0.12, 0, Color(hex: 0xfdf3e2)); d.e(1.36, -0.5, 0.07, 0.1, Color(hex: 0xfbe07a)); d.r(-1.42, -0.36, 2.86, 0.14, 0.06, steel)
            d.r(0.74, -1.56, 0.26, 0.18, 0.06, T.truncatingRemainder(dividingBy: 0.6) < 0.3 ? Color(hex: 0x8ecbe8) : .mustard)
            for j in 0..<3 { d.r(-1.2 + Double(j) * 0.56, -0.98, 0.42, 0.24, 0.06, Color(hex: 0xc94e3a)) }
            for x in [-0.78, 0.86] { d.e(x, -0.28, 0.31, 0.31, Color(hex: 0x3a4055)); d.e(x, -0.28, 0.16, 0.16, steel); d.e(x, -0.28, 0.06, 0.06, Color(hex: 0x3a4055)) }
            d.r(0.2, -1.3, 0.28, 0.26, 0.06, steel); d.l([(0.34, -1.2), (0.34, -1.6)], Color(hex: 0x56688c), 0.14); d.e(0.34, -1.62, 0.12, 0.12, .mustard)
            d.r(-0.9, -1.26, 0.3, 0.2, 0.05, steel)
        }
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        let T = clock.T
        drawStreet(ctx); drawHouse(ctx)
        pal.draw(ctx, palAt.x, palAt.y, k: palK, armL: stage == 3 ? 2.6 : 0.42, armR: stage == 3 || aim != nil ? 2.6 : 0.42)
        drawTruck(ctx)
        // 물줄기
        if let a = aim {
            let pts = arc(a.x, a.y)
            var p = Path(); p.addLines(pts)
            ctx.stroke(p, with: .color(Color(hex: 0x4fa3dc, opacity: 0.35)), style: StrokeStyle(lineWidth: clamp(u * 0.05, 16, 26), lineCap: .round, lineJoin: .round))
            ctx.stroke(p, with: .color(Color(hex: 0x8ecbe8)), style: StrokeStyle(lineWidth: clamp(u * 0.034, 11, 18), lineCap: .round, lineJoin: .round))
            Qg.beads(ctx, pts, gap: 26, r: clamp(u * 0.008, 2.5, 4.5), .white.opacity(0.8), phase: 26 - (T * 240).truncatingRemainder(dividingBy: 26))
            ctx.fill(ellipsePath(a.x, a.y, 16 + sin(T * 30) * 3, 12 + sin(T * 30) * 3), with: .color(.white.opacity(0.6)))
        }
        // 사다리
        let b = base, t = top, len = hypot(Double(t.x - b.x), Double(t.y - b.y)), ang = atan2(Double(t.y - b.y), Double(t.x - b.x)), lw = clamp(k * 0.2, 9, 16)
        var lg = ctx
        lg.translateBy(x: b.x, y: b.y); lg.rotate(by: .radians(ang))
        lg.volume(CGRect(x: 0, y: -lw * 1.5, width: len, height: lw * 3)) { l in
            for j in 0...Int(len / (lw * 1.5)) { l.fill(Path(roundedRect: CGRect(x: Double(j) * lw * 1.5 + lw * 0.3, y: -lw, width: lw * 0.36, height: lw * 2), cornerRadius: 2), with: .color(Color(hex: 0xc3ccd6))) }
            for s in [-1.0, 1.0] { l.fill(Path(roundedRect: CGRect(x: 0, y: s * lw - lw * 0.22, width: len, height: lw * 0.44), cornerRadius: lw * 0.22), with: .color(Color(hex: 0x8d98a8))) }
        }
        if stage == 1 {     // 끌 수 있는 사다리 끝
            let r = max(24, k * 0.34)
            Qe.glow(ctx, Double(t.x), Double(t.y), r * 2.2, .mustard, t: T, o: 0.8)
            Qb.ball(ctx, Double(t.x), Double(t.y), r * (grab != nil ? 1.15 : 1 + sin(T * 5) * 0.08), Qb.mustard)
        }
        // 내려오는 고양이
        let cs = min(ww, wh) * 0.5
        if stage == 2 {
            let f = Qe.ease(min(1, stageT / 2))
            drawCat(ctx, Double(t.x) + Double(b.x - t.x) * f, Double(t.y) + Double(b.y - t.y) * f - cs * 0.5 - abs(sin(stageT * 15)) * 4, cs, body: true)
        } else if stage == 3 { drawCat(ctx, ex - k * 0.5, ey - k * 1.08 - cs * 0.85 - abs(sin(stageT * 7)) * exp(-stageT) * k * 0.4, cs, body: true, happy: true) }
        sparks.draw(ctx)
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        let x = Double(p.x), y = Double(p.y)
        switch phase {
        case .began:
            if stage == 1, grab == nil, hypot(x - Double(top.x), y - Double(top.y)) < max(64, k) { grab = id; S.click(true); Haptic.buzz(6); return }
            if stage >= 2 { S.pop(); sparks.hearts(x, y, n: 1); if hypot(x - ex, y - (ey - k * 0.7)) < k * 1.4 { kick = 0; S.boing(PENTA[3], 0.4) }; return }
            if aim == nil { aim = (id, x, y); kick = 0; S.splash(0.4); Haptic.buzz(5) } else { S.pop(); sparks.add(0, x, y, vy: -100, life: 0.5, size: 0.7) }
        case .moved:
            if aim?.id == id { aim = (id, x, y) }
            guard grab == id, stage == 1 else { return }
            let b = base, c = win(catWin)
            var q = CGPoint(x: x, y: y - 24)
            let d = hypot(Double(q.x - b.x), Double(q.y - b.y))
            if d < k { q = CGPoint(x: Double(b.x) + (Double(q.x - b.x)) / max(1, d) * k, y: Double(b.y) + (Double(q.y - b.y)) / max(1, d) * k) }
            if Int(d / (k * 0.3)) != Int(hypot(Double(top.x - b.x), Double(top.y - b.y)) / (k * 0.3)) { S.tick(Int(d / (k * 0.3)) % 8) }     // 사다리 칸이 드르륵
            ladderTop = q
            if hypot(Double(q.x - c.x), Double(q.y - c.y)) < max(58, ww * 0.7) {      // 창문에 닿았다
                ladderTop = CGPoint(x: Double(c.x), y: Double(c.y) + wh * 0.5); grab = nil
                stage = 2; stageT = 0; stepN = 0; S.thock(); S.mew(); Haptic.buzz(10); pal.cheer()
            }
        case .ended:
            if aim?.id == id { aim = nil }
            if grab == id { grab = nil }
        }
    }
}

extension Play {
    static let fire = Play(id: "fire", name: "소방서", hint: "물줄기로 불을 끄고 사다리로 고양이를 구해요.", make: { QeHost.make { FirePlay() } }) { g, t in
        let h = g.pen(74, 86, k: 20)                                              // 집과 창문의 꼬마 불꽃
        h.r(-0.9, -3.2, 1.8, 3.2, 0.12, Color(hex: 0xfbf0dc)); h.r(-1.0, -3.3, 2.0, 0.3, 0.1, .coral)
        h.r(-0.52, -2.7, 1.04, 1.1, 0.12, .white); h.r(-0.42, -2.6, 0.84, 0.9, 0.08, Color(hex: 0xffe3b0)); h.r(-0.52, -1.2, 1.04, 0.9, 0.12, .white); h.r(-0.42, -1.1, 0.84, 0.7, 0.08, Color(hex: 0x9fc4e2))
        let f = g.pen(74, 86 - 40 + sin(t * 6) * 1, k: 10)
        f.p([(-0.72, 0.15), (-0.5, -0.5), (sin(t * 8) * 0.2, -1.35), (0.5, -0.5), (0.72, 0.15)], Color(hex: 0xf28a3a)); f.e(0, 0.15, 0.72, 0.6, Color(hex: 0xf28a3a))
        f.e(0, 0.3, 0.4, 0.34, Color(hex: 0xfbd04a)); f.eyes(0, 0.05, 0.24, 0.1); f.smile(0, 0.26, 0.13)
        var w = Path(); w.move(to: CGPoint(x: 36, y: 56)); w.addQuadCurve(to: CGPoint(x: 68, y: 44), control: CGPoint(x: 50, y: 22 + sin(t * 5) * 2))
        g.stroke(w, with: .color(Color(hex: 0x8ecbe8)), style: StrokeStyle(lineWidth: 5, lineCap: .round))
        let d = g.pen(28, 86, k: 19)                                              // 소방차
        d.r(-1.3, -1.05, 2.0, 0.8, 0.12, .coral); d.p([(0.56, -0.26), (0.56, -1.4), (1.0, -1.4), (1.3, -0.9), (1.34, -0.26)], .coral)
        d.p([(0.7, -1.26), (0.96, -1.26), (1.18, -0.9), (0.7, -0.9)], Color(hex: 0xd3ecf5)); d.r(-1.3, -0.68, 2.64, 0.12, 0, Color(hex: 0xfdf3e2))
        for x in [-0.76, 0.84] { d.e(x, -0.28, 0.3, 0.3, Color(hex: 0x3a4055)); d.e(x, -0.28, 0.14, 0.14, Color(hex: 0xaab4be)) }
        d.l([(0.3, -1.1), (0.4, -1.6)], Color(hex: 0x56688c), 0.14); d.r(0.74, -1.56, 0.26, 0.18, 0.06, Int(t * 3) % 2 == 0 ? .sky : .mustard)
    }
}
