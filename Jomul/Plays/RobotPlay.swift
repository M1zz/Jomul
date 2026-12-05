import SwiftUI

/// 로봇 조립: 머리·몸·다리 세 칸을 옆으로 쓸어 넘기면(그림책 넘기듯) 부품이 바뀐다. 어떤 조합이든 맞다.
/// 큰 전원 단추를 누르면 로봇이 깨어나 조합대로 움직인다: 바퀴 다리는 구르고, 용수철 다리는 통통 뛰고,
/// 프로펠러 머리는 떠오르고, 몸마다 삑삑 소리 가락이 다르다.
final class RobotPlay: ToyModel {
    private static let counts = [4, 3, 4]
    private var clock = Clock(), sparks = Sparks()
    private var W = 0.0, H = 0.0
    private var u: Double { Qe.unit(W, H) }
    private var part = [Int.random(in: 0..<4), Int.random(in: 0..<3), Int.random(in: 0..<4)]   // 머리, 몸, 다리
    private var off = [0.0, 0.0, 0.0]                   // 칸이 옆으로 밀린 길이
    private var bump = [9.0, 9.0, 9.0]
    private var drags: [Int: (slot: Int, x0: Double, off0: Double)] = [:]
    private var on = false, onT = 0.0, beat = 0, flash = 9.0, press = 9.0
    private var seen: Set<Int> = []
    private var x = 0.0, lift = 0.0, tilt = 0.0
    private var look = CGPoint.zero, wake = 9.0, tapSide = [0.0, 0.0, 0.0], tapT = [9.0, 9.0, 9.0], poke = 9.0

    private var wide: Bool { W > H * 1.2 }
    private var k: Double { min(W * 0.2, H * (wide ? 0.128 : 0.112), 100) }
    private var baseY: Double { H * (wide ? 0.87 : 0.79) }
    private var floorY: Double { baseY - k * 0.7 }
    private var gap: Double { k * 4.2 }
    private var roam: Double { min(W * 0.16, k * 1.3) }
    private var chev: (dx: Double, r: Double) { let r = clamp(u * 0.062, 24, 34); return (min(k * 2.45, W / 2 - r - 6), r) }
    private var btn: (x: Double, y: Double, r: Double) {
        let r = clamp(u * 0.095, 36, 54)
        return wide ? (min(W / 2 + k * 5.4, W - r * 1.9), baseY - k * 1.5, r) : (W / 2, min(H - r * 1.25, baseY + (H - baseY) * 0.6), r)
    }

    func tick(_ date: Date, _ size: CGSize) {
        let first = W == 0
        W = size.width; H = size.height
        if first, Qe.demo > 0 {   // (확인용) 1: 깨어난 모습, 2: 칸을 넘기는 중
            part = [3, 1, 0]
            if Qe.demo == 1 { on = true; onT = 2 } else { off[0] = gap * 0.42; drags[-1] = (0, 0, off[0]) }
        }
        let dt = clock.step(date); sparks.tick(dt)
        flash += dt; press += dt; wake += dt; poke += dt
        look.x *= 1 - min(1, dt * 0.8); look.y *= 1 - min(1, dt * 0.8)
        for s in 0..<3 {
            bump[s] += dt; tapT[s] += dt
            if !drags.values.contains(where: { $0.slot == s }) { off[s] *= exp(-dt * 12) }
        }
        var tx = 0.0, tl = 0.0, tt = 0.0
        if on {
            let before = onT
            onT += dt
            func crossed(_ rate: Double) -> Bool { Int(before * rate) != Int(onT * rate) }
            switch part[2] {
            case 0: tx = sin(onT * 1.6) * roam; if crossed(5) { S.tick(0) }                                   // 바퀴: 데굴데굴
            case 1: tl = abs(sin(onT * 4)) * k * 0.7; if crossed(4 / .pi) { S.boing(PENTA[2], 0.45); Haptic.buzz(4) }   // 용수철: 통통
            case 2: tt = sin(onT * 5) * 0.09; tx = sin(onT * 0.9) * roam * 0.6; if crossed(5 / .pi) { S.thock() }      // 발: 뒤뚱뒤뚱
            default:                                                                                             // 로켓: 둥실
                tl = k * (0.6 + sin(onT * 3) * 0.1)
                if crossed(8) { sparks.add(6, W / 2 + x, baseY - lift, vy: 90, life: 0.6) }
                if crossed(2.5) { S.drum(70, 0.25) }
            }
            if part[0] == 1 { tl += k * (0.3 + sin(onT * 2.2) * 0.1) }   // 프로펠러 머리는 더 떠오른다
            if crossed(4.5) { beep() }
        }
        x += (tx - x) * min(1, dt * 8); lift += (tl - lift) * min(1, dt * 10); tilt += (tt - tilt) * min(1, dt * 10)
    }

    /// 몸마다 다른 가락
    private func beep() {
        beat += 1
        let n = [[0, -1, 0, 4, -1, 2, -1, 7], [5, 7, 9, 7, 5, -1, 4, -1], [0, -1, 0, 0, -1, 3, -1, -1]][part[1]][beat % 8]
        guard n >= 0 else { return }
        flash = 0
        if beat % 2 == 0 { sparks.add(5, W / 2 + x + (beat % 4 == 0 ? -1 : 1) * k * 1.2, baseY - lift - k * 4.6, vx: (beat % 4 == 0 ? -30 : 30), vy: -60, life: 1.1, size: 1.1) }
        switch part[1] { case 0: S.glass(PENTA[n] * 2, 0.35); case 1: S.bell(PENTA[n], 0.3); default: S.drum(PENTA[n] / 2, 0.5) }
    }

    // MARK: 그리기
    private func face(_ d: Pen, _ y: Double, _ dx: Double) {
        let T = clock.T
        if on {
            if T.truncatingRemainder(dividingBy: 3.7) < 0.12 { for s in [-1.0, 1.0] { d.l([(s * dx - 0.11, y), (s * dx + 0.11, y)], .ink, 0.06) } }
            else { for s in [-1.0, 1.0] { d.e(s * dx + look.x * 0.05, y + look.y * 0.04, 0.115, 0.13, .ink); d.e(s * dx - 0.035 + look.x * 0.08, y - 0.05 + look.y * 0.06, 0.04, 0.04, .white) } }
            if flash < 0.18 { d.e(0, y + 0.33, 0.13, 0.1, .ink); d.e(0, y + 0.37, 0.07, 0.04, .coral) } else { d.smile(0, y + 0.3, 0.2) }
            d.blush(0, y + 0.22, dx + 0.22)
        } else {   // 자는 얼굴: 감은 눈이 숨결에 맞춰 살짝 오르내린다
            let z = sin(T * 1.6) * 0.015
            for s in [-1.0, 1.0] { d.l([(s * dx - 0.11, y + z), (s * dx, y + 0.05 + z), (s * dx + 0.11, y + z)], .ink, 0.055) }
            d.e(0, y + 0.34, 0.05 + sin(T * 1.6) * 0.015, 0.05 + sin(T * 1.6) * 0.015, .ink)
        }
    }
    private func head(_ d: Pen, _ i: Int) {
        let T = clock.T, gray = Color(hex: 0x9aa3ab)
        switch i {
        case 0:   // 네모 머리 + 안테나
            d.l([(0, -1.4), (0, -1.85)], gray, 0.08); d.e(0, -1.9, 0.14, 0.14, on && sin(T * 9) > 0 ? .mustard : .coral)
            d.r(-0.85, -1.45, 1.7, 1.4, 0.25, .sky); d.r(-0.85, -0.42, 1.7, 0.37, 0.2, .black.opacity(0.1)); d.r(-0.6, -1.2, 1.2, 0.85, 0.15, .cream); d.e(-0.6, -1.3, 0.14, 0.05, .white.opacity(0.5), -0.3)
            for s in [-1.0, 1.0] { d.r(s * 0.95 - 0.09, -1.0, 0.18, 0.5, 0.08, Color(hex: 0x3f86bd)) }
            face(d, -0.9, 0.3)
        case 1:   // 둥근 머리 + 프로펠러
            let sp = T * (on ? 22 : 1.2)
            d.l([(0, -1.4), (0, -1.75)], gray, 0.08)
            d.e(0, -1.78, 0.12 + 0.75 * abs(cos(sp)), 0.09, Color(hex: 0x4f8298)); d.e(0, -1.78, 0.12 + 0.75 * abs(sin(sp)), 0.07, .sky)
            d.e(0, -0.75, 0.9, 0.72, Color(hex: 0xd9a92a)); d.e(0, -0.8, 0.9, 0.67, .mustard); d.e(0, -0.72, 0.62, 0.48, .cream); d.e(-0.5, -1.22, 0.16, 0.06, .white.opacity(0.5), -0.5); face(d, -0.82, 0.28)
        case 2:   // 전구 머리
            d.e(0, -1.5, 0.26, 0.26, on ? Color(hex: 0xffe08a) : .cream)
            if on { for j in 0..<6 { let a = Double(j) / 6 * TAU + T; d.l([(cos(a) * 0.36, -1.5 + sin(a) * 0.36), (cos(a) * 0.5, -1.5 + sin(a) * 0.5)], .mustard, 0.05) } }
            d.dome(0, -0.25, 0.85, 1.05, .sage); d.r(-0.85, -0.3, 1.7, 0.3, 0.1, Color(hex: 0x3f9a86)); d.e(-0.48, -0.98, 0.15, 0.06, .white.opacity(0.45), -0.7); d.e(0, -0.72, 0.6, 0.42, .cream); face(d, -0.82, 0.26)
        default:  // 고양이 귀 화면 머리
            let w = on ? sin(T * 8) * 0.08 : 0
            for s in [-1.0, 1.0] { d.p([(s * 0.85, -1.1), (s * (0.75 + w), -1.75), (s * 0.3, -1.3)], .plum) }
            d.r(-0.9, -1.35, 1.8, 1.3, 0.3, .plum); d.r(-0.9, -0.4, 1.8, 0.35, 0.2, .black.opacity(0.1)); d.r(-0.65, -1.12, 1.3, 0.85, 0.18, on ? .cream : Color(hex: 0xe6e0f0)); d.e(-0.62, -1.24, 0.14, 0.05, .white.opacity(0.45), -0.3); face(d, -0.82, 0.3)
        }
    }
    private func body(_ d: Pen, _ i: Int) {
        let gray = Color(hex: 0x9aa3ab), wave = on ? sin(onT * 6) * 0.4 : 0, f = max(0, 1 - flash * 4)
        for s in [-1.0, 1.0] {   // 팔
            let hy = on ? -1.9 + wave * s : -0.6 + sin(clock.T * 1.6) * 0.03
            d.l([(s * 0.9, -1.45), (s * 1.45, hy)], gray, 0.14); d.e(s * 1.45, hy, 0.17, 0.17, .coral)
        }
        switch i {
        case 0:   // 네모 몸: 바늘 달린 계기판
            d.r(-1.0, -1.85, 2.0, 1.8, 0.22, .coral); d.r(-1.0, -0.5, 2.0, 0.45, 0.2, .black.opacity(0.1)); d.e(-0.72, -1.68, 0.16, 0.05, .white.opacity(0.4), -0.2); d.e(0, -0.98, 0.58, 0.58, Color(hex: 0xb9483a)); d.e(0, -0.98, 0.5 + f * 0.06, 0.5 + f * 0.06, .cream)
            let a = Double(beat) * 0.8
            d.l([(0, -0.98), (cos(a) * 0.36, -0.98 + sin(a) * 0.36)], .ink, 0.07); d.e(0, -0.98, 0.08, 0.08, .ink)
            for x in [-0.6, 0.0, 0.6] { d.e(x, -0.3, 0.09, 0.09, f > 0.3 ? .mustard : .cream) }
        case 1:   // 둥근 몸: 하트 불빛
            d.e(0, -0.95, 1.08, 0.95, Color(hex: 0x3f86bd)); d.e(0, -1.0, 1.08, 0.9, .sky); d.e(-0.6, -1.55, 0.18, 0.07, .white.opacity(0.45), -0.6); d.e(0, -0.95, 0.7, 0.62, .cream)
            let h = 0.2 + f * 0.1
            for s in [-1.0, 1.0] { d.e(s * h * 0.55, -1.02, h * 0.62, h * 0.62, .coral) }
            d.p([(-h * 1.1, -0.92), (h * 1.1, -0.92), (0, -0.92 + h * 1.4)], .coral)
        default:  // 길쭉한 몸: 스피커
            d.r(-0.8, -1.9, 1.6, 1.9, 0.38, Color(hex: 0x3f9a86)); d.r(-0.8, -1.9, 1.6, 1.8, 0.38, .sage); d.e(-0.5, -1.7, 0.14, 0.05, .white.opacity(0.45), -0.4); d.r(-0.6, -1.6, 1.2, 1.2, 0.2, .cream)
            for (j, y) in [-1.35, -1.0, -0.65].enumerated() { let w = 0.45 + f * (j == 1 ? 0.3 : 0.15); d.l([(-w, y), (w, y)], .ink, 0.09) }
        }
    }
    private func legs(_ d: Pen, _ i: Int) {
        let gray = Color(hex: 0x9aa3ab), dark = Color(hex: 0x6f7880)
        switch i {
        case 0:   // 바퀴
            d.r(-0.25, -1.45, 0.5, 0.9, 0.1, gray); d.r(-0.95, -0.78, 1.9, 0.3, 0.12, dark)
            for s in [-1.0, 1.0] {
                let a = x / (k * 0.45)
                d.e(s * 0.7, -0.45, 0.45, 0.45, .ink); d.e(s * 0.7, -0.45, 0.2, 0.2, .cream)
                d.l([(s * 0.7 - cos(a) * 0.38, -0.45 - sin(a) * 0.38), (s * 0.7 + cos(a) * 0.38, -0.45 + sin(a) * 0.38)], .cream, 0.07)
            }
        case 1:   // 용수철
            for s in [-1.0, 1.0] {
                var pts: [(Double, Double)] = []
                for j in 0...8 { pts.append((s * 0.45 + (j % 2 == 0 ? -0.22 : 0.22), -1.42 + Double(j) * 0.16)) }
                d.l(pts, dark, 0.09); d.e(s * 0.45, -0.1, 0.38, 0.14, .mustard)
            }
        case 2:   // 발
            for (j, s) in [-1.0, 1.0].enumerated() {
                let up = on ? max(0, sin(onT * 5 + Double(j) * .pi)) * 0.22 : 0
                d.r(s * 0.5 - 0.17, -1.45, 0.34, 1.3 - up, 0.1, gray); d.e(s * 0.56, -0.16 - up, 0.46, 0.2, .coral)
            }
        default:  // 로켓
            if on {
                let fl = 0.5 + sin(clock.T * 30) * 0.12
                d.p([(-0.3, -0.4), (0.3, -0.4), (0, -0.4 + fl * 1.3)], .coral); d.p([(-0.16, -0.4), (0.16, -0.4), (0, -0.4 + fl * 0.8)], .mustard)
            }
            for s in [-1.0, 1.0] { d.p([(s * 0.4, -0.9), (s * 0.95, 0), (s * 0.3, -0.35)], .coral) }
            d.p([(-0.65, -1.45), (0.65, -1.45), (0.36, -0.35), (-0.36, -0.35)], gray); d.r(-0.42, -0.42, 0.84, 0.16, 0.05, dark)
        }
    }
    private func drawSlot(_ ctx: GraphicsContext, _ s: Int, _ i: Int, _ dx: Double) {
        let n = Self.counts[s], idx = ((i % n) + n) % n, sq = bump[s] < 0.25 ? sin(bump[s] / 0.25 * .pi) * 0.06 : 0
        var g = ctx
        g.translateBy(x: dx, y: -[3.3, 1.4, 0.0][s] * k); g.scaleBy(x: 1 + sq, y: 1 - sq)
        g.opacity = clamp(1.15 - abs(dx) / gap, 0, 1)
        let rect = CGRect(x: -k * 1.7, y: -k * 2.1, width: k * 3.4, height: k * 2.4)
        g.volume(rect) { l in
            let d = Pen(g: l, k: k)
            switch s { case 0: head(d, idx); case 1: body(d, idx); default: legs(d, idx) }
        }
    }

    /// 톱니바퀴 소품
    private func gear(_ ctx: GraphicsContext, _ x: Double, _ y: Double, _ r: Double, _ a: Double, _ c: Color) {
        var g = ctx
        g.translateBy(x: x, y: y); g.rotate(by: .radians(a))
        for i in 0..<8 { var t = g; t.rotate(by: .radians(Double(i) / 8 * TAU)); t.fill(Path(roundedRect: CGRect(x: -r * 0.2, y: -r * 1.2, width: r * 0.4, height: r * 0.5), cornerRadius: r * 0.1), with: .color(c)) }
        g.fill(ellipsePath(0, 0, r * 0.9, r * 0.9), with: .color(c)); g.fill(ellipsePath(0, 0, r * 0.62, r * 0.62), with: .color(.white.opacity(0.18))); g.fill(ellipsePath(0, 0, r * 0.26, r * 0.26), with: .color(Color(hex: 0xcbd8e4)))
    }
    /// 공방: 벽의 연장판·선반·창, 마룻바닥, 조립대
    private func drawRoom(_ ctx: GraphicsContext) {
        let T = clock.T, pad = Qe.pad(W, H), fy = floorY, q = clamp(u * 0.11, 40, 62)
        Qe.room(ctx, W, H, floorY: fy, wall: 0xdbe7f0, floor: 0xd9c4a0, plank: 58)
        Qe.wallpaper(ctx, W, -BLEED, fy - 14, kind: 0, c: .white, o: 0.28, step: 64)
        ctx.fill(ellipsePath(W / 2, baseY - k * 2.9, k * 3.3, k * 3.5), with: .radialGradient(Gradient(colors: [.white.opacity(on ? 0.55 : 0.32), .white.opacity(0)]), center: CGPoint(x: W / 2, y: baseY - k * 2.9), startRadius: k, endRadius: k * 3.4))
        let side = wide || pad ? min(W / 2 - k * 2.2, q * 5.2) : W * 0.19          // 로봇 양옆 벽의 가운데까지 거리
        let lx = wide || pad ? W / 2 - k * 2.2 - side * 0.5 : W * 0.17, rx = W - lx
        // 세로 전화기: 벽 소품을 위로 올리고, 맨 윗줄 화살 단추에 닿지 않는 높이에서 끝낸다
        let narrow = !wide && !pad, limit = narrow ? baseY - 4.2 * k - chev.r * 1.5 - 12 : fy
        let top = wide ? H * 0.2 : H * (pad ? 0.17 : 0.055)
        // 왼쪽: 구멍판에 걸린 연장
        let bw = wide || pad ? min(side * 0.74, q * 3.6) : W * 0.27, bh = min(q * 3.9, fy - top - q * 0.9, limit - top)
        let board = CGRect(x: lx - bw / 2, y: top, width: bw, height: bh)
        ctx.fill(Path(roundedRect: board.offsetBy(dx: 0, dy: 4), cornerRadius: 12), with: .color(.black.opacity(0.07)))
        ctx.fill(Path(roundedRect: board, cornerRadius: 12), with: .color(Color(hex: 0xf1e2c4)))
        var holes = Path(), hy = board.minY + 14
        while hy < board.maxY - 8 { var hx = board.minX + 14; while hx < board.maxX - 8 { holes.addEllipse(in: CGRect(x: hx - 2.5, y: hy - 2.5, width: 5, height: 5)); hx += 22 }; hy += 22 }
        ctx.fill(holes, with: .color(Color(hex: 0xc9b48c, opacity: 0.7)))
        let tk = min(bw * 0.3, bh * 0.2), sway = sin(T * 1.2) * 0.03 + (poke < 0.8 ? sin(poke * 18) * 0.25 * (1 - poke / 0.8) : 0)
        let wr = Pen(g: ctx.pen(lx - bw * 0.2, board.minY + bh * 0.16, k: tk).turned(0, 0, sway).g, k: tk)      // 렌치
        wr.l([(0, 0.3), (0, 2.5)], Color(hex: 0x9aa9b8), 0.34); wr.e(0, 0.25, 0.46, 0.46, Color(hex: 0x9aa9b8)); wr.p([(-0.17, -0.3), (0.17, -0.3), (0.14, 0.3), (-0.14, 0.3)], Color(hex: 0xf1e2c4)); wr.e(0, 2.5, 0.12, 0.12, Color(hex: 0xf1e2c4))
        let sd = Pen(g: ctx.pen(lx + bw * 0.22, board.minY + bh * 0.14, k: tk).turned(0, 0, -sway * 0.8).g, k: tk)   // 드라이버
        sd.l([(0, 1.2), (0, 2.6)], Color(hex: 0x9aa9b8), 0.16); sd.r(-0.24, 0, 0.48, 1.3, 0.2, .coral); sd.r(-0.24, 0.9, 0.48, 0.16, 0, .black.opacity(0.12)); sd.e(-0.08, 0.3, 0.06, 0.2, .white.opacity(0.4))
        // 오른쪽: 선반 위의 톱니바퀴와 기름통, 그 아래 설계도
        let sy = top + q * 1.25, sw = wide || pad ? min(side * 0.78, q * 3.8) : W * 0.3
        Qe.shelf(ctx, rx, sy, sw)
        let spin = on ? onT * 2.4 : T * 0.12
        gear(ctx, rx - sw * 0.22, sy - q * 0.52, q * 0.42, spin, .mustard); gear(ctx, rx + sw * 0.16, sy - q * 0.4, q * 0.31, -spin * 1.35 + 0.3, .sage)
        if fy - sy > q * 3.3 {
            let pr = CGRect(x: rx - sw * 0.42, y: sy + q * 0.75, width: sw * 0.84, height: min(q * 2.3, fy - sy - q * 1.5, limit - sy - q * 0.75))
            ctx.fill(Path(roundedRect: pr.offsetBy(dx: 0, dy: 3), cornerRadius: 6), with: .color(.black.opacity(0.07)))
            ctx.fill(Path(roundedRect: pr, cornerRadius: 6), with: .color(Color(hex: 0x7fb3d9)))
            let b = ctx.pen(pr.midX, pr.maxY - pr.height * 0.14, k: min(pr.width, pr.height) * 0.2), wh = Color.white.opacity(0.85)
            b.g.stroke(Path(roundedRect: CGRect(x: -b.k * 0.75, y: -b.k * 2.0, width: b.k * 1.5, height: b.k * 1.3), cornerRadius: b.k * 0.25), with: .color(wh), lineWidth: 3)
            b.g.stroke(Path(roundedRect: CGRect(x: -b.k * 0.95, y: -b.k * 3.3, width: b.k * 1.9, height: b.k * 1.15), cornerRadius: b.k * 0.3), with: .color(wh), lineWidth: 3)
            for s in [-1.0, 1.0] { b.e(s * 0.38, -2.75, 0.13, 0.13, wh); b.l([(s * 0.4, -0.7), (s * 0.4, 0)], wh, 0.16) }
            for (i, c) in [(pr.minX + 10, pr.minY + 10), (pr.maxX - 10, pr.minY + 10)].enumerated() { ctx.fill(ellipsePath(c.0, c.1, 4.5, 4.5), with: .color(i == 0 ? .coral : .mustard)) }
        }
        if pad || (wide && lx - bw / 2 > q * 3.4) {   // 넓은 화면: 창과 화분, 연장통
            let wx = wide ? max(q * 1.9, lx - bw / 2 - q * 2.3) : W * 0.5
            if wide { Qe.window(ctx, CGRect(x: wx - q * 1.3, y: top + q * 0.2, width: q * 2.6, height: q * 2.5), t: T, curtain: .mustard) }
            Qe.plant(ctx, wide ? wx : lx - bw * 0.1, fy + q * 0.25, q * 0.7, t: T, pot: .sage)
        }
        if pad {
            let tx = rx + sw * 0.1, ty = fy + q * 0.4                         // 연장통
            Qe.shadow(ctx, tx, ty, q * 1.3)
            Qe.wood(ctx, CGRect(x: tx - q * 1.1, y: ty - q * 1.0, width: q * 2.2, height: q * 1.0), radius: 10, .coral, grain: false, under: 0)
            ctx.fill(Path(roundedRect: CGRect(x: tx - q * 1.18, y: ty - q * 1.12, width: q * 2.36, height: q * 0.3), cornerRadius: 8), with: .color(Color(hex: 0xc94a36)))
            ctx.stroke(Path { $0.addArc(center: CGPoint(x: tx, y: ty - q * 1.1), radius: q * 0.42, startAngle: .radians(.pi), endAngle: .radians(0), clockwise: false) }, with: .color(Color(hex: 0x9aa9b8)), style: StrokeStyle(lineWidth: 7, lineCap: .round))
            ctx.fill(Path(roundedRect: CGRect(x: tx - q * 0.22, y: ty - q * 0.7, width: q * 0.44, height: q * 0.26), cornerRadius: 5), with: .color(.mustard))
        }
        // 조립대(둥근 발판)
        let py = baseY + k * 0.08, pw = min(k * 2.1, W * 0.44)
        ctx.fill(ellipsePath(W / 2, py + k * 0.3, pw * 1.06, k * 0.5), with: .color(.black.opacity(0.1)))
        ctx.fill(ellipsePath(W / 2, py + k * 0.2, pw, k * 0.46), with: .color(Color(hex: 0x7f8fa6)))
        ctx.fill(Path(CGRect(x: W / 2 - pw, y: py, width: pw * 2, height: k * 0.2)), with: .color(Color(hex: 0x7f8fa6)))
        ctx.fill(ellipsePath(W / 2, py, pw, k * 0.46), with: .color(Color(hex: 0xb6c4d6)))
        ctx.stroke(ellipsePath(W / 2, py, pw * 0.86, k * 0.38), with: .color(on ? Color.mustard : Color.white.opacity(0.6)), style: StrokeStyle(lineWidth: max(4, k * 0.07), dash: [k * 0.3, k * 0.22], dashPhase: on ? -onT * k * 0.9 : 0))
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        let T = clock.T
        drawRoom(ctx)
        Qe.shadow(ctx, W / 2 + x, baseY + k * 0.06, k * (1.25 - lift / (k * 4)), o: 0.12)
        // 옆으로 넘길 수 있다는 귀띔: 도톰한 화살 단추(누르면 그쪽으로 넘어간다)
        let c = chev
        for s in 0..<3 {
            let y = baseY - [4.2, 2.35, 0.75][s] * k
            for sg in [-1.0, 1.0] {
                let hit = tapT[s] < 0.3 && tapSide[s] == sg, nud = sin(T * 2.6 + Double(s) * 0.9) * 3
                Qe.chevron(ctx, W / 2 + sg * (c.dx + nud + (hit ? 5 : 0)), y, c.r * (hit ? 0.88 : 1), dir: sg, .white, o: on ? 0.7 : 0.95)
            }
        }
        // 로봇: 깨어날 때 움츠렸다가 쭉 펴진다, 자는 동안엔 숨 쉰다
        let w = wake < 0.7 ? (wake < 0.16 ? -wake / 0.16 * 0.12 : Qe.squash(wake - 0.16, amp: 0.14, speed: 16, fade: 6)) : 0
        let breathe = on ? 0 : sin(T * 1.6) * 0.008
        var g = ctx
        g.translateBy(x: W / 2 + x, y: baseY - lift); g.rotate(by: .radians(tilt)); g.scaleBy(x: 1 - w * 0.7 - breathe, y: 1 + w + breathe)
        for s in [2, 1, 0] {
            drawSlot(g, s, part[s], off[s])
            if off[s] > 1 { drawSlot(g, s, part[s] - 1, off[s] - gap) }
            if off[s] < -1 { drawSlot(g, s, part[s] + 1, off[s] + gap) }
        }
        // 전원 단추가 달린 조종대
        let b = btn, dn = press < 0.18 ? 0.45 : 0, r = b.r
        if wide {
            ctx.fill(Path(roundedRect: CGRect(x: b.x - r * 0.3, y: b.y, width: r * 0.6, height: baseY + k * 0.2 - b.y), cornerRadius: 6), with: .color(Color(hex: 0x7f8fa6)))
            Qe.shadow(ctx, b.x, baseY + k * 0.2, r * 1.2)
            ctx.fill(ellipsePath(b.x, baseY + k * 0.18, r * 0.9, r * 0.2), with: .color(Color(hex: 0x7f8fa6)))
        } else { Qe.shadow(ctx, b.x, b.y + r * 1.15, r * 1.9) }
        Qe.wood(ctx, Qe.box(b.x, b.y + r * 0.1, r * 3.3, r * 2.1), radius: r * 0.5, .maple, under: 7)
        for sg in [-1.0, 1.0] { ctx.fill(ellipsePath(b.x + sg * r * 1.32, b.y + r * 0.1, r * 0.11, r * 0.11), with: .color(Color(hex: 0xb58a58))) }
        if !on { Qe.glow(ctx, b.x, b.y, r * 1.45, .coral, t: T, o: 0.45) }
        let face = on ? Color.sage : Color.coral
        ctx.fill(ellipsePath(b.x, b.y + r * 0.12, r * 0.98, r * 0.98), with: .color(Color(hex: 0x6f7f96)))
        ctx.fill(ellipsePath(b.x, b.y + r * 0.1, r * 0.84, r * 0.84), with: .color(face)); ctx.fill(ellipsePath(b.x, b.y + r * 0.1, r * 0.84, r * 0.84), with: .color(.black.opacity(0.22)))
        let by = b.y - r * 0.16 * (1 - dn) + (on ? r * 0.06 : 0)
        ctx.fill(ellipsePath(b.x, by, r * 0.84, r * 0.8), with: .color(face))
        Qe.shine(ctx, b.x - r * 0.36, by - r * 0.42, r * 0.22, r * 0.1)
        var arc = Path()
        arc.addArc(center: CGPoint(x: b.x, y: by), radius: r * 0.34, startAngle: .radians(-0.9), endAngle: .radians(.pi + 0.9), clockwise: false)
        arc.move(to: CGPoint(x: b.x, y: by - r * 0.48)); arc.addLine(to: CGPoint(x: b.x, y: by - r * 0.12))
        ctx.stroke(arc, with: .color(.white), style: StrokeStyle(lineWidth: r * 0.13, lineCap: .round))
        sparks.draw(ctx)
    }

    // MARK: 손
    private func flip(_ s: Int, _ dir: Int) {
        let n = Self.counts[s]
        part[s] = (part[s] + dir + n) % n
        off[s] += Double(dir) * gap; bump[s] = 0
        S.tick(s * 2); S.wood(PENTA[part[s] + s * 2], 0.6); Haptic.buzz(6)
        sparks.burst(W / 2 + x, baseY - lift - [4.2, 2.35, 0.75][s] * k, n: 4, kind: 0, speed: 110, colors: [.white, .mustard])
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        let px = Double(p.x), py = Double(p.y)
        look = CGPoint(x: clamp((px - W / 2 - x) / (k * 3), -1, 1), y: clamp((py - (baseY - k * 4.2)) / (k * 3), -1, 1))
        switch phase {
        case .began:
            let b = btn
            if hypot(px - b.x, py - b.y) < b.r * 1.5 {
                on.toggle(); press = 0; onT = 0; beat = 0
                if on {
                    wake = 0
                    let code = part[0] * 100 + part[1] * 10 + part[2]
                    for (i, n) in [2, 5, 8].enumerated() { DispatchQueue.main.asyncAfter(deadline: .now() + Double(i) * 0.07) { S.glass(PENTA[n] * 2, 0.4) } }
                    if seen.insert(code).inserted { Cheer.win(&sparks, W / 2, baseY - k * 3) } else { Cheer.good(part[1]); sparks.burst(W / 2, baseY - k * 3, n: 8) }
                } else { S.boing(PENTA[0], 0.5); S.glass(PENTA[4], 0.25); Haptic.buzz(6) }
                return
            }
            let yy = (baseY - py) / k
            guard yy > -0.4, yy < 6.2, abs(px - W / 2 - x) < max(chev.dx + chev.r * 1.4, k * 2.2) else {   // 방 안 다른 데: 연장이 달그락
                poke = 0; S.tick(3); S.wood(PENTA[Int(px / max(1, W) * 5) + 3], 0.3); Haptic.buzz(3)
                sparks.add(0, px, py, vy: -60, life: 0.5, size: 0.6); return
            }
            let s = yy > 3.3 ? 0 : yy > 1.4 ? 1 : 2
            drags[id] = (s, px, off[s]); bump[s] = 0
            S.tick(s * 2); Haptic.buzz(4)
        case .moved:
            guard let d = drags[id] else { return }
            off[d.slot] = clamp(d.off0 + px - d.x0, -gap * 0.9, gap * 0.9)
        case .ended:
            guard let d = drags.removeValue(forKey: id) else { return }
            let dx = px - d.x0
            if abs(dx) < 12 {                                              // 톡: 화살 쪽이면 그쪽으로, 몸통이면 다음 것으로
                let left = px < W / 2 + x - k * 1.3
                tapSide[d.slot] = left ? -1 : 1; tapT[d.slot] = 0
                flip(d.slot, left ? -1 : 1)
            } else if dx < -30 { flip(d.slot, 1) } else if dx > 30 { flip(d.slot, -1) }
        }
    }
}

extension Play {
    static let robot = Play(id: "robot", name: "로봇 조립", hint: "머리·몸·다리를 옆으로 넘겨 바꾸고 단추를 눌러요.", make: { QeHost.make { RobotPlay() } }) { g, t in
        let hop = abs(sin(t * 3)) * 4, d = g.pen(50, 86 - hop, k: 16.5), gray = Color(hex: 0x9aa3ab), wave = sin(t * 6) * 0.35
        g.fill(ellipsePath(50, 87, 20 - hop, 4), with: .color(.black.opacity(0.1)))
        for s in [-1.0, 1.0] { d.e(s * 0.5, -0.3, 0.32, 0.32, .ink); d.e(s * 0.5, -0.3, 0.13, 0.13, .cream) }                       // 바퀴
        d.l([(-0.9, -1.6), (-1.45, -2.2 + wave)], gray, 0.16); d.e(-1.45, -2.2 + wave, 0.2, 0.2, .mustard)                          // 흔드는 팔
        d.l([(0.9, -1.6), (1.4, -0.9)], gray, 0.16); d.e(1.4, -0.9, 0.2, 0.2, .mustard)
        d.r(-0.9, -2.0, 1.8, 1.5, 0.25, .coral); d.r(-0.9, -0.85, 1.8, 0.35, 0.2, .black.opacity(0.1)); d.e(0, -1.25, 0.4, 0.4, .cream)
        d.l([(0, -1.25), (cos(t * 2) * 0.28, -1.25 + sin(t * 2) * 0.28)], .ink, 0.08)                                               // 계기 바늘
        d.l([(0, -3.2), (0, -3.5)], gray, 0.1); d.e(0, -3.55, 0.15, 0.15, sin(t * 6) > 0 ? .mustard : .coral)
        d.r(-0.75, -3.2, 1.5, 1.15, 0.25, .sky); d.r(-0.55, -3.02, 1.1, 0.75, 0.15, .cream); d.eyes(0, -2.72, 0.26, 0.1); d.smile(0, -2.5, 0.13)
    }
}
