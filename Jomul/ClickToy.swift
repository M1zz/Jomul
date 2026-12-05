import SwiftUI

/// 3. 딸깍 판 — 불 켜는 스위치 셋, 꾹 단추, 드르륵 다이얼, 종, 또르르 구슬이 한 나무판에 달려 있다.
/// 작업실 벽에 세워 둔 판 앞에서 곰이 구경하다가, 불을 셋 다 켜면 좋아서 뛴다. 여러 손가락으로 한꺼번에 만질 수 있다.
final class ClickModel: ObservableObject, ToyModel {
    private var W = 0.0, H = 0.0, T = 0.0
    private var form = OtForm.tall
    private var lastDate: Date?
    private var board = CGRect.zero, cells = [CGRect](repeating: .zero, count: 5)
    private var owner: [Int: Int] = [:]                  // 손가락 → 만지고 있는 칸
    // 스위치
    private var on = [false, false, false], lever = [QbSpring](repeating: QbSpring(), count: 3), lit = [0.0, 0.0, 0.0]
    private let lamps: [UInt32] = [0xe8604a, 0xf5c93a, 0x4fa3dc]
    private let notes = [523.25, 659.25, 783.99]
    // 단추
    private var held = false, depth = QbSpring(), popAge = 9.0
    // 다이얼
    private var step = 0, turns = 0.0, dialAng = QbSpring()
    // 종
    private var swing = 0.0, swingV = 0.0, dingAge = 9.0
    // 구슬
    private var bead = QbSpring(), idx = 0, beadHeld = false
    private var pal = QeFriend(.bear, hat: 4, tint: .coral), pal2 = QeFriend(.bunny, tint: .sky, scarf: true)
    private var sparks = Sparks()
    private var demoN = 0

    private var benchY: Double { form == .pad ? H * 0.8 : (form == .tall ? H * 0.9 : H * 0.88) }
    private var palK: Double { form == .pad ? 46 : (form == .tall ? 32 : 30) }
    private var palX: Double { form == .tall ? W * 0.8 : (form == .pad ? board.maxX + (W - board.maxX) * 0.5 : W * 0.905) }

    private func layout(_ size: CGSize) {
        let w = Double(size.width), h = Double(size.height)
        guard w > 0, h > 0, w != W || h != H else { return }
        W = w; H = h; form = Ot.form(W, H)
        switch form {
        case .tall: board = CGRect(x: 10, y: 6, width: W - 20, height: H * 0.775 - 6)
        case .wide: board = CGRect(x: 10, y: 8, width: W * 0.81 - 10, height: H * 0.88 - 8)
        case .pad: let bw = min(W * 0.76, 780), bh = min(H * 0.62, 820); board = CGRect(x: (W - bw) / 2, y: benchY - bh, width: bw, height: bh)
        }
        // 스위치·단추·다이얼·종·구슬 순서의 자리. 넓으면 3×2, 좁으면 2×3.
        let pad = 16.0, gap = 12.0, bw = board.width - pad * 2, bh = board.height - pad * 2
        func rect(_ x: Double, _ y: Double, _ cw: Double, _ ch: Double) -> CGRect { CGRect(x: board.minX + pad + x, y: board.minY + pad + y, width: cw, height: ch) }
        if board.width > board.height * 1.1 {
            let cw = (bw - gap * 2) / 3, ch = (bh - gap) / 2
            cells = [rect(0, 0, cw * 2 + gap, ch), rect(0, ch + gap, cw, ch), rect(cw + gap, ch + gap, cw, ch), rect((cw + gap) * 2, 0, cw, ch), rect((cw + gap) * 2, ch + gap, cw, ch)]
        } else {
            let cw = (bw - gap) / 2, unit = (bh - gap * 2) / 3.1, h1 = unit, h2 = unit * 1.1
            cells = [rect(0, 0, bw, h1), rect(0, h1 + gap, cw, h2), rect(cw + gap, h1 + gap, cw, h2), rect(0, h1 + h2 + gap * 2, cw, h1), rect(cw + gap, h1 + h2 + gap * 2, cw, h1)]
        }
    }

    func tick(_ date: Date, _ size: CGSize) {
        layout(size)
        let dt = min(lastDate.map { date.timeIntervalSince($0) } ?? 1 / 60, 1 / 30)
        lastDate = date
        guard dt > 0, W > 0 else { return }
        T += dt; pal.tick(dt); pal2.tick(dt); sparks.tick(dt); popAge += dt; dingAge += dt
        for i in 0..<3 { lever[i].step(on[i] ? 1 : 0, dt, k: 420, c: 22); lit[i] += ((on[i] ? 1 : 0) - lit[i]) * min(1, dt * 14) }
        depth.step(held ? 1 : 0, dt, k: 520, c: 20)
        dialAng.step(turns, dt, k: 520, c: 30)
        swingV += (-70 * swing - 2.6 * swingV) * dt; swing += swingV * dt
        if !beadHeld { bead.step(Double(idx) / 7, dt, k: 300, c: 22) }
        if Ot.demo > 0 {                                         // (확인용) 차례로 만진다
            let plan = [0.5, 0.8, 1.1, 1.4, 1.7, 2.0]
            if demoN < plan.count, T > plan[demoN] {
                switch demoN { case 0, 1, 2: toggle(demoN); case 3: ding(1); case 4: setDial(4); default: setBead(5) }
                demoN += 1
            }
            held = T > 2.4
        }
    }

    // MARK: 움직임

    private func toggle(_ i: Int) {
        on[i].toggle()
        S.click(on[i]); Haptic.buzz(10)
        let c = lampAt(i)
        if on[i] {
            S.glass(notes[i], 0.7)
            for k in 0..<5 { let a = Double(k) / 5 * TAU; sparks.add(0, c.x, c.y, vx: cos(a) * 130, vy: sin(a) * 130 - 60, life: 0.5, c: Qb.c(lamps[i]), size: 0.7) }
            // 셋 다 켜면 종이 울리고 친구가 좋아한다
            if on.allSatisfy({ $0 }) {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.14) { S.bell(1046.5) }
                pal.cheer(); pal2.cheer(); sparks.burst(cells[0].midX, cells[0].midY, n: 14, speed: 220)
            }
        }
    }
    private func ding(_ dir: Double) {
        swingV += dir * 5.5; dingAge = 0
        S.bell(); Haptic.buzz(8)
        let c = cells[3]
        sparks.add(5, c.midX + 18, c.minY + c.height * 0.3, vx: 30, vy: -70, life: 1.1)
        for k in 0..<3 { sparks.add(0, c.midX, c.midY, vx: Double(k - 1) * 120, vy: -170, life: 0.6, c: .mustard, size: 0.7) }
    }
    private func setDial(_ raw: Int) {
        let n = ((raw % 12) + 12) % 12
        guard n != step else { return }
        var delta = n - step
        if delta > 6 { delta -= 12 } else if delta < -6 { delta += 12 }
        step = n; turns += Double(delta)
        S.tick(n); Haptic.buzz(4)
    }
    private func setBead(_ raw: Int) {
        let n = clamp(raw, 0, 7)
        guard n != idx else { return }
        idx = n
        S.tick(n); S.glass(PENTA[n] * 2, 0.6); Haptic.buzz(4)
    }

    // MARK: 자리

    private func swUnit() -> Double { clamp(min(cells[0].width / 3 * 0.46, cells[0].height * 0.3), 36, 72) }
    private func swX(_ i: Int) -> Double { cells[0].midX + (Double(i) - 1) * min(cells[0].width * 0.3, swUnit() * 2.4) }
    private func lampAt(_ i: Int) -> CGPoint { CGPoint(x: swX(i), y: cells[0].minY + cells[0].height * 0.24) }
    private var domeR: Double { min(cells[1].width * 0.36, cells[1].height * 0.4, 100) }
    private var dialR: Double { min(cells[2].width * 0.4, cells[2].height * 0.42, 108) }
    private var bellW: Double { min(cells[3].width * 0.6, cells[3].height * 0.62, 150) }
    private var beadR: Double { clamp(min(cells[4].height * 0.26, cells[4].width * 0.14), 22, 36) }
    private var beadRun: (x0: Double, x1: Double, y: Double) { (cells[4].minX + cells[4].width * 0.1 + beadR, cells[4].maxX - cells[4].width * 0.1 - beadR, cells[4].midY + 2) }

    // MARK: 그림

    private func plate(_ ctx: GraphicsContext, _ r: CGRect, _ hex: UInt32) {
        let p = Path(roundedRect: r, cornerRadius: 20)
        ctx.fill(p.offsetBy(dx: 0, dy: 4), with: .color(Qb.c(0x3a2640, 0.16)))
        ctx.fill(p, with: .color(Qb.c(hex)))
        ctx.fill(Path(roundedRect: CGRect(x: r.minX + 10, y: r.minY + 3, width: r.width - 20, height: 4), cornerRadius: 2), with: .color(.white.opacity(0.5)))
        for (sx, sy) in [(0.0, 0.0), (1.0, 0.0), (0.0, 1.0), (1.0, 1.0)] {
            let x = r.minX + 13 + (r.width - 26) * sx, y = r.minY + 13 + (r.height - 26) * sy
            ctx.fill(ellipsePath(x, y + 1, 4.5, 4.5), with: .color(Qb.c(0x3a2640, 0.2))); ctx.fill(ellipsePath(x, y, 4.5, 4.5), with: .color(Qb.c(0xc9a35a)))
            ctx.fill(ellipsePath(x - 1, y - 1, 1.6, 1.6), with: .color(.white.opacity(0.6)))
        }
    }

    private func room(_ ctx: GraphicsContext) {
        Ot.wall(ctx, W, H, 0xf3e3ef, to: benchY)
        if form == .pad {
            Qb.bunting(ctx, CGPoint(x: -20, y: H * 0.05), CGPoint(x: W + 20, y: H * 0.05), sag: 44, n: 15, size: 30, T: T)
            Qb.picture(ctx, CGRect(x: W * 0.02, y: H * 0.24, width: 100, height: 120), 4, T: T); Qb.picture(ctx, CGRect(x: W - W * 0.02 - 100, y: H * 0.22, width: 100, height: 90), 3, T: T)
        }
        if form == .wide { Qb.picture(ctx, CGRect(x: W * 0.86, y: H * 0.1, width: 76, height: 64), 3, T: T) }
        Ot.bench(ctx, W, H, y: benchY)
        if form == .tall { Ot.jar(ctx, W * 0.13, benchY, k: 46, Qb.mustard); Ot.jar(ctx, W * 0.26, benchY, k: 36, Qb.sage); Qb.knick(ctx, 2, W * 0.46, benchY, k: 40, T: T) }
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        room(ctx)
        if form != .tall { pal.draw(ctx, palX, benchY, k: palK) }
        if form == .pad { pal2.draw(ctx, board.minX * 0.5, benchY, k: palK) }
        // 나무판
        ctx.fill(Path(roundedRect: board.offsetBy(dx: 0, dy: 8), cornerRadius: 30), with: .color(Qb.c(0x3a2640, 0.16)))
        Qe.wood(ctx, board, radius: 30, Color(hex: 0xddb987), under: 7)
        let tints: [UInt32] = [0xfdf3da, 0xfbe1da, 0xdcefe8, 0xfff0c2, 0xdde9f7]
        for i in 0..<5 { plate(ctx, cells[i], tints[i]) }
        drawSwitches(ctx); drawDome(ctx); drawDial(ctx); drawBell(ctx); drawBead(ctx)
        if form == .tall { pal.draw(ctx, palX, benchY, k: palK) }
        sparks.draw(ctx)
    }

    private func drawSwitches(_ ctx: GraphicsContext) {
        let c = cells[0], u = swUnit(), slotH = min(u * 1.5, c.height * 0.42), cy = c.minY + c.height * 0.66
        for i in 0..<3 {
            let x = swX(i), l = lampAt(i), lr = clamp(u * 0.36, 15, 26), k = lit[i], hex = lamps[i]
            // 등
            if k > 0.02 { Qb.glow(ctx, l.x, l.y, lr * 2.6, Qb.c(hex), 0.55 * k) }
            ctx.fill(ellipsePath(l.x, l.y + 2, lr + 5, lr + 5), with: .color(Qb.c(0x3a2640, 0.18)))
            ctx.fill(ellipsePath(l.x, l.y, lr + 5, lr + 5), with: .color(Qb.c(0xfffaf0)))
            Qb.ball(ctx, l.x, l.y, lr, Qb.mixHex(0xcbbfae, hex, k))
            if k > 0.5 { ctx.fill(ellipsePath(l.x, l.y, lr * 0.55, lr * 0.55), with: .color(.white.opacity(0.35 * k))) }
            // 올리고 내리는 손잡이
            let slot = CGRect(x: x - u * 0.3, y: cy - slotH / 2, width: u * 0.6, height: slotH)
            ctx.fill(Path(roundedRect: slot.insetBy(dx: -5, dy: -5), cornerRadius: u * 0.3 + 5), with: .color(Qb.c(0xfffaf0)))
            ctx.fill(Path(roundedRect: slot, cornerRadius: u * 0.3), with: .color(Qb.c(0x6e4a30)))
            ctx.fill(Path(roundedRect: CGRect(x: slot.minX, y: slot.minY, width: slot.width, height: 7), cornerRadius: 3.5), with: .color(Qb.c(0x3a2640, 0.3)))
            let ky = slot.maxY - u * 0.3 - (slotH - u * 0.6) * lever[i].x, kr = u * 0.46
            ctx.fill(ellipsePath(x, ky + 5, kr, kr), with: .color(Qb.c(0x3a2640, 0.25)))
            Qb.ball(ctx, x, ky, kr, hex)
        }
    }

    private func drawDome(_ ctx: GraphicsContext) {
        let c = cells[1], r = domeR, x = c.midX, y = c.midY + 4, d = depth.x, up = r * 0.2 * (1 - d)
        ctx.fill(ellipsePath(x, y + 5, r * 1.12, r * 1.12), with: .color(Qb.c(0x3a2640, 0.18)))
        Qb.ball(ctx, x, y, r * 1.12, 0x7a5536, shine: false)
        ctx.fill(ellipsePath(x, y, r * 0.96, r * 0.96), with: .color(Qb.c(0x4a3120)))
        ctx.fill(ellipsePath(x, y, r * 0.9, r * 0.9), with: .color(Qb.dark(Qb.coral, 0.34)))
        let sq = Qe.squash(popAge, amp: 0.06)
        var g = ctx
        g.translateBy(x: x, y: y - up); g.scaleBy(x: 1 - sq, y: 1 + sq)
        Qb.ball(g, 0, 0, r * 0.9, Qb.coral)
        let f = g.pen(0, 0, k: r * 0.9)                           // 단추의 얼굴: 누르면 눈을 꼭 감는다
        if d > 0.4 { for s in [-1.0, 1.0] { f.l([(s * 0.38, -0.14), (s * 0.24, -0.05), (s * 0.38, 0.04)], .ink, 0.06) }; f.e(0, 0.24, 0.08, 0.08, .ink) }
        else { f.eyes(0, -0.06, 0.3, 0.085); f.smile(0, 0.16, 0.14) }
        f.blush(0, 0.12, 0.52)
    }

    private func drawDial(_ ctx: GraphicsContext) {
        let c = cells[2], R = dialR, x = c.midX, y = c.midY + 2, kr = R * 0.66
        for i in 0..<12 {
            let a = Double(i) * .pi / 6 - .pi / 2, px = x + cos(a) * R * 0.92, py = y + sin(a) * R * 0.92, cur = i == step
            if cur { Qb.glow(ctx, px, py, R * 0.3, .mustard, 0.7) }
            ctx.fill(ellipsePath(px, py, R * (cur ? 0.1 : 0.075), R * (cur ? 0.1 : 0.075)), with: .color(cur ? Color.mustard : Qb.c(0x3a2640, 0.2)))
        }
        ctx.fill(ellipsePath(x, y + 6, kr, kr), with: .color(Qb.c(0x3a2640, 0.2)))
        ctx.fill(ellipsePath(x, y + 4, kr, kr), with: .color(Qb.dark(Qb.sage, 0.34)))
        let ang = dialAng.x * .pi / 6
        var rim = Path()
        for j in 0..<36 {                                        // 손에 걸리는 톱니 테두리
            let a = Double(j) / 36 * TAU + ang, rr = kr * (j % 2 == 0 ? 1 : 0.93), pt = CGPoint(x: x + cos(a) * rr, y: y + sin(a) * rr)
            if j == 0 { rim.move(to: pt) } else { rim.addLine(to: pt) }
        }
        rim.closeSubpath()
        ctx.fill(rim, with: .color(Qb.c(Qb.sage)))
        Qb.ball(ctx, x, y, kr * 0.82, Qb.liteHex(Qb.sage, 0.22), shine: false)
        var p = ctx
        p.translateBy(x: x, y: y); p.rotate(by: .radians(ang))
        p.fill(Path(roundedRect: CGRect(x: -kr * 0.07, y: -kr * 0.72, width: kr * 0.14, height: kr * 0.36), cornerRadius: kr * 0.07), with: .color(Qb.c(Qb.cream)))
        ctx.fill(ellipsePath(x - kr * 0.3, y - kr * 0.36, kr * 0.2, kr * 0.1, -0.6), with: .color(.white.opacity(0.45)))
    }

    private func drawBell(_ ctx: GraphicsContext) {
        let c = cells[3], w = bellW, h = w * 0.95, x = c.midX, top = c.midY - h * 0.56
        if dingAge < 0.6 { Qb.glow(ctx, x, c.midY, w * 0.95, .white, 0.6 * (1 - dingAge / 0.6)) }
        ctx.fill(Path(roundedRect: CGRect(x: x - w * 0.3, y: top - 9, width: w * 0.6, height: 12), cornerRadius: 6), with: .color(Qb.c(Qb.walnut)))
        var g = ctx
        g.translateBy(x: x, y: top); g.rotate(by: .radians(swing))
        var cl = g
        cl.translateBy(x: 0, y: h * 0.3); cl.rotate(by: .radians(-swing * 1.8))
        Qb.ball(cl, 0, h * 0.72, w * 0.11, 0xd9a436)
        var b = Path()
        let y0 = 6.0, y1 = h * 0.86
        b.move(to: CGPoint(x: -w * 0.42, y: y1))
        b.addCurve(to: CGPoint(x: 0, y: y0), control1: CGPoint(x: -w * 0.42, y: y0 + h * 0.3), control2: CGPoint(x: -w * 0.3, y: y0))
        b.addCurve(to: CGPoint(x: w * 0.42, y: y1), control1: CGPoint(x: w * 0.3, y: y0), control2: CGPoint(x: w * 0.42, y: y0 + h * 0.3))
        b.addQuadCurve(to: CGPoint(x: w * 0.52, y: y1 + h * 0.09), control: CGPoint(x: w * 0.45, y: y1 + h * 0.07))
        b.addLine(to: CGPoint(x: -w * 0.52, y: y1 + h * 0.09)); b.addQuadCurve(to: CGPoint(x: -w * 0.42, y: y1), control: CGPoint(x: -w * 0.45, y: y1 + h * 0.07)); b.closeSubpath()
        g.volume(b.boundingRect) { l in
            Qb.solid(l, b, 0xf0c552)
            var k = l
            k.clip(to: b)
            k.fill(Path(CGRect(x: -w, y: y1 - h * 0.08, width: w * 2, height: h * 0.07)), with: .color(Qb.c(0xd9a436)))
            k.fill(ellipsePath(-w * 0.2, y0 + h * 0.3, w * 0.07, h * 0.18, 0.25), with: .color(.white.opacity(0.55)))
        }
        Qb.ball(g, 0, 3, w * 0.09, 0xd9a436, shine: false)
    }

    private func drawBead(_ ctx: GraphicsContext) {
        let t = beadRun, r = beadR
        let track = CGRect(x: t.x0 - r * 0.5, y: t.y - r * 0.32, width: t.x1 - t.x0 + r, height: r * 0.64)
        ctx.fill(Path(roundedRect: track.insetBy(dx: -5, dy: -5), cornerRadius: r * 0.32 + 5), with: .color(Qb.c(0xfffaf0)))
        ctx.fill(Path(roundedRect: track, cornerRadius: r * 0.32), with: .color(Qb.c(0x6e4a30)))
        ctx.fill(Path(roundedRect: CGRect(x: track.minX, y: track.minY, width: track.width, height: 5), cornerRadius: 2.5), with: .color(Qb.c(0x3a2640, 0.3)))
        for i in 0..<8 {
            let x = t.x0 + (t.x1 - t.x0) * Double(i) / 7
            ctx.fill(ellipsePath(x, t.y, 4.5, 4.5), with: .color(i == idx ? Color.mustard : Qb.c(0xd9c4a0)))
        }
        let x = t.x0 + (t.x1 - t.x0) * clamp(bead.x, -0.03, 1.03), kr = r * (beadHeld ? 1.1 : 1)
        ctx.fill(ellipsePath(x + 2, t.y + 7, kr, kr), with: .color(Qb.c(0x3a2640, 0.22)))
        Qb.ball(ctx, x, t.y, kr, Qb.sky)
        var band = ctx
        band.clip(to: ellipsePath(x, t.y, kr, kr))
        let roll = (x - t.x0) / r
        for s in [-1.0, 1.0] { band.fill(ellipsePath(x + cos(roll) * kr * 0.5 * s, t.y + sin(roll) * kr * 0.5 * s, kr * 0.16, kr * 0.16), with: .color(Qb.c(Qb.cream, 0.9))) }
    }

    // MARK: 손가락

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        let x = Double(p.x), y = Double(p.y)
        pal.watch(x, y, from: palX, benchY, k: palK); pal2.watch(x, y, from: board.minX * 0.5, benchY, k: palK)
        switch phase {
        case .began:
            guard let c = cells.firstIndex(where: { $0.contains(p) }) else {
                if hypot(x - palX, y - (benchY - palK * 1.3)) < palK * 1.7 { pal.cheer(); S.boing(PENTA[4], 0.4); Haptic.buzz(5) }
                else if board.contains(p) { S.knock(.wood, 0.12) }
                return
            }
            owner[id] = c
            switch c {
            case 0:
                let i = (0..<3).min { abs(swX($0) - x) < abs(swX($1) - x) } ?? 0
                if abs(swX(i) - x) < swUnit() * 1.2 { toggle(i) }
            case 1:
                if hypot(x - cells[1].midX, y - cells[1].midY) < domeR * 1.3, !held { held = true; S.thock(); Haptic.buzz(12) } else { owner[id] = nil }
            case 2: dial(x, y)
            case 3: ding(x < cells[3].midX ? 1 : -1)
            default: beadHeld = true; slide(x); Haptic.buzz(4)
            }
        case .moved:
            switch owner[id] { case 2: dial(x, y); case 4: slide(x); default: break }
        case .ended:
            switch owner.removeValue(forKey: id) {
            case 1:
                held = false; popAge = 0; S.pop()
                for k in 0..<5 { let a = Double(k) / 5 * TAU; sparks.add(0, cells[1].midX, cells[1].midY, vx: cos(a) * 170, vy: sin(a) * 170 - 80, life: 0.55, c: [.coral, .mustard, .white][k % 3], size: 0.75) }
            case 4: if !owner.values.contains(4) { beadHeld = false }
            default: break
            }
        }
    }
    private func dial(_ x: Double, _ y: Double) {
        let a = atan2(y - cells[2].midY, x - cells[2].midX) * 180 / .pi + 90
        setDial(Int((a / 30).rounded()))
    }
    private func slide(_ x: Double) {
        let t = beadRun, f = clamp((x - t.x0) / max(1, t.x1 - t.x0), 0, 1)
        bead.x = f; bead.v = 0
        setBead(Int((f * 7).rounded()))
    }
}

struct ClickToy: View {
    @StateObject private var model = ClickModel()
    var body: some View {
        ToyCanvas(model: model)
            .background(Color(hex: 0xf3e3ef))
            .accessibilityElement()
            .accessibilityLabel("딸깍 판")
    }
}
