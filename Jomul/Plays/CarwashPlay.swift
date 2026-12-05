import SwiftUI

/// 세차 — 진흙투성이 차가 띠를 타고 세 칸을 지난다(화면이 좁으면 차를 따라 풍경이 옆으로 흐른다). 칸마다 아래 조종대에 큰 장치가 하나 나온다:
/// 거품 단추를 누르고 있으면 차가 지나가는 자리에 거품이 덮이고, 다이얼을 빙글빙글 돌리면 솔이 돌아 진흙이 벗겨지고(돌 때만),
/// 손잡이를 당기면 바람이 불어 물방울이 날아간다. 차를 직접 눌러 뿌리고, 문질러 닦고, 쓸어 말려도 된다.
/// 반짝이는 차는 빵빵 하고 떠나고 다른 차(승용차·버스·트랙터·소방차)가 온다. 모자 쓴 고양이가 곁에서 거든다.
final class CarwashPlay: ToyModel {
    private var clock = Clock(), sparks = Sparks(), cat = QeFriend(.cat, hat: 4, tint: .sky)
    private var W = 0.0, H = 0.0
    private var u: Double { Qe.unit(W, H) }
    private var kind = Int.random(in: 0..<4), carX = -99999.0, stage = 0, dir = 1.0, entered = false, stageT = 0.0, ctlT = 9.0
    private var foam = [Double](repeating: 0, count: 8), mud = 1.0, wet = 0.0, bump = 9.0
    private var hold: Int?, wheel: (id: Int, a: Double)?, lever: (id: Int, y: Double, fired: Bool)?
    private var rub: [Int: (x: Double, y: Double, far: Double)] = [:]
    private var spin = 0.0, rollA = 0.0, dialA = 0.0, tickAcc = 0.0, hissT = 0.0, blast = 0.0, pull = 0.0, cam = 0.0, hornT = 9.0

    private var wide: Bool { W > H * 1.1 }
    private var L: Double { min(W * 0.6, H * (wide ? 0.46 : 0.3), Qe.pad(W, H) ? 380 : 300) }   // 차 길이
    private var ty: Double { H * (wide ? 0.61 : 0.55) }                   // 띠 높이
    private var gap: Double { L * 1.75 }                                  // 칸 사이
    private func wx(_ i: Int) -> Double { Double(i) * gap }               // 칸의 자리(세상 좌표)
    private func sx(_ x: Double) -> Double { x - cam + W / 2 }            // 세상 → 화면
    private var fixed: Bool { W > gap * 2 + L * 1.9 }                     // 세 칸이 한눈에 들어오는 넓은 화면
    private var arch: Double { L * 0.64 }
    private var top: Double { ty - L * 1.0 }
    private var ctl: (x: Double, y: Double, r: Double) { wide ? (W / 2, H * 0.815, clamp(H * 0.105, 44, 70)) : (W / 2, ty + (H - ty) * 0.6, clamp(u * 0.16, 56, Qe.pad(W, H) ? 100 : 76)) }
    private var fk: Double { wide ? clamp(H * 0.085, 30, 54) : clamp(u * 0.1, 36, Qe.pad(W, H) ? 72 : 56) }
    private var catAt: (x: Double, y: Double) { (max(fk * 1.05, ctl.x - ctl.r * 1.5 - fk * 1.6), min(H - 6, ctl.y + ctl.r * 1.2)) }
    private var atStation: Bool { stage < 3 && abs(carX - wx(stage)) < (stage == 0 ? L * 0.5 : 3) }
    private var startX: Double { (fixed ? wx(1) : wx(0)) - W / 2 - L }

    private func honk() { hornT = 0; S.boing(392, 0.7); DispatchQueue.main.asyncAfter(deadline: .now() + 0.22) { S.boing(392, 0.7) } }
    private func go(_ s: Int) { stage = s; stageT = 0; ctlT = 0; hold = nil; wheel = nil; lever = nil; cat.cheer() }

    private func fire() {
        blast = 0.9; S.splash(0.6); Haptic.buzz(10)
        guard stage == 2, atStation else { return }
        for _ in 0..<14 { sparks.add(3, sx(carX) + Double.random(in: -0.5...0.5) * L, ty - Double.random(in: 0.2...0.6) * L, vx: Double.random(in: 120...420), vy: Double.random(in: -260...(-40)), life: 0.9, c: .sky) }
        wet -= 0.4
        if wet <= 0.01 { wet = 0; go(3); honk(); Cheer.win(&sparks, sx(carX), ty - L * 0.5) } else { Cheer.good(2) }
    }

    func tick(_ date: Date, _ size: CGSize) {
        let first = W == 0
        W = Double(size.width); H = Double(size.height)
        if carX == -99999 || first {
            carX = startX; cam = fixed ? wx(1) : wx(0)
            if Qe.demo == 1 { carX = wx(0); entered = true; foam = [1, 1, 1, 0.8, 0.5, 0, 0, 0]; hold = -9 }                    // (확인용) 거품 뿌리는 중
            if Qe.demo == 2 { stage = 1; carX = wx(1); cam = fixed ? wx(1) : wx(1); mud = 0.5; foam = [Double](repeating: 1, count: 8); spin = 14 }   // 솔질 중
            if Qe.demo == 3 { stage = 3; carX = wx(2); cam = fixed ? wx(1) : wx(2); mud = 0; stageT = 0.4; cat.cheer() }        // 반짝반짝
        }
        let dt = clock.step(date); sparks.tick(dt); cat.tick(dt)
        if Qe.demo == 2 { spin = 14; mud = 0.5 }
        if Qe.demo == 3 { stageT = min(stageT, 0.9) }
        bump += dt; stageT += dt; ctlT += dt; hornT += dt; blast = max(0, blast - dt)
        spin *= exp(-dt * 1.2); rollA += spin * dt
        if lever == nil { pull *= exp(-dt * 12) }
        if abs(spin) > 2 { tickAcc += abs(spin) * dt; if tickAcc > 1.6 { tickAcc = 0; S.tick(2) } }
        cam += ((fixed ? wx(1) : clamp(carX, wx(0), wx(2))) - cam) * min(1, dt * 3.5)
        cat.watch(sx(carX), ty - L * 0.4, from: catAt.x, catAt.y, k: fk)
        if hold != nil {
            hissT += dt; if hissT > 0.1 { hissT = 0; S.squish(Double.random(in: 0.14...0.22)) }
            for _ in 0..<2 { sparks.add(2, sx(wx(0)) + Double.random(in: -0.12...0.12) * L, top + L * 0.22, vx: Double.random(in: -40...40), vy: Double.random(in: 140...240), life: 0.5, size: Double.random(in: 0.8...1.5)) }
        }
        switch stage {
        case 0:
            let lo = wx(0) - L * 0.45, hi = wx(0) + L * 0.45
            if !entered { carX += L * 1.2 * dt; if carX >= lo { entered = true; dir = 1; ctlT = 0 } }
            else {      // 거품 칸을 천천히 오간다: 덜 덮인 데가 있으면 되돌아온다
                carX += dir * L * 0.3 * dt
                if carX > hi { dir = -1 } else if carX < lo { dir = 1 }
            }
            if hold != nil { for j in 0..<8 where abs(carX + (Double(j) - 3.5) / 8 * L - wx(0)) < L * 0.14 { foam[j] = min(1, foam[j] + dt * 2.2) } }
            if foam.allSatisfy({ $0 >= 1 }) { go(1); Cheer.good(0) }
        case 1, 2:
            let v = L * 0.8 * dt
            carX += clamp(wx(stage) - carX, -v, v)
            if stage == 1, atStation, abs(spin) > 2 {
                mud -= dt * 0.4
                if Double.random(in: 0...1) < dt * 14 { sparks.add(Bool.random() ? 2 : 3, sx(carX) + Double.random(in: -0.5...0.5) * L, ty - L * 0.4, vx: Double.random(in: -160...160), vy: -160, life: 0.7, c: Color(hex: 0x8a6238)) }
                if mud <= 0 { mud = 0; wet = 1; go(2); Cheer.good(1) }
            }
        default:
            if stageT > 1.1 { carX += L * 1.6 * dt }
            if Int(stageT * 6) != Int((stageT - dt) * 6) { sparks.add(0, sx(carX) + Double.random(in: -0.5...0.5) * L, ty - Double.random(in: 0.1...0.7) * L, vy: -40, life: 0.6, c: .white, size: 0.9) }
            if carX > cam + W / 2 + L {       // 다음 차
                kind = (kind + Int.random(in: 1...3)) % 4; carX = startX; stage = 0; entered = false; ctlT = 0
                foam = [Double](repeating: 0, count: 8); mud = 1; wet = 0
            }
        }
    }

    // MARK: 그리기

    private func drawCar(_ ctx: GraphicsContext) {
        typealias R4 = (Double, Double, Double, Double, Double)
        let bodies: [[R4]] = [[(-0.5, -0.36, 1, 0.24, 0.1), (-0.28, -0.56, 0.56, 0.26, 0.12)], [(-0.5, -0.66, 1, 0.56, 0.1)],
                              [(-0.02, -0.42, 0.5, 0.3, 0.06), (-0.42, -0.7, 0.42, 0.58, 0.08)], [(-0.5, -0.46, 1, 0.36, 0.06), (0.18, -0.62, 0.32, 0.2, 0.06)]]
        let glass: [[R4]] = [[(-0.22, -0.52, 0.2, 0.15, 0.04), (0.02, -0.52, 0.2, 0.15, 0.04)], [(-0.42, -0.58, 0.22, 0.2, 0.04), (-0.12, -0.58, 0.22, 0.2, 0.04), (0.18, -0.58, 0.22, 0.2, 0.04)],
                             [(-0.36, -0.64, 0.3, 0.24, 0.04)], [(0.26, -0.58, 0.18, 0.13, 0.03)]]
        let wheels: [[(Double, Double)]] = [[(-0.3, 0.11), (0.3, 0.11)], [(-0.3, 0.1), (0.3, 0.1)], [(-0.22, 0.2), (0.3, 0.12)], [(-0.3, 0.1), (0.3, 0.1)]]
        let col: [Color] = [.sky, .mustard, .sage, .coral], L = self.L, T = clock.T
        let hop = abs(sin(bump * 16)) * exp(-bump * 5) * L * 0.08 + (stage == 3 && stageT < 1.1 ? abs(sin(stageT * 9)) * L * 0.05 * (1 - stageT / 1.1) : 0)
        let sq = Qe.squash(bump, amp: 0.07) + (stage == 3 && stageT < 0.6 ? Qe.squash(stageT, amp: 0.1) : 0)
        Qe.shadow(ctx, sx(carX), ty + 3, L * 0.5, o: 0.14)
        var c = ctx
        c.translateBy(x: sx(carX), y: ty - hop - abs(sin(T * 9)) * 1.2); c.scaleBy(x: 1 - sq, y: 1 + sq)
        let d = Pen(g: c, k: L)
        var body = Path()
        for r in bodies[kind] { body.addRoundedRect(in: CGRect(x: r.0 * L, y: r.1 * L, width: r.2 * L, height: r.3 * L), cornerSize: CGSize(width: r.4 * L, height: r.4 * L)) }
        c.fill(body, with: .color(col[kind]))
        var sh = c; sh.clip(to: body)
        sh.fill(Path(CGRect(x: -L, y: -L * 0.2, width: L * 2, height: L * 0.2)), with: .color(.black.opacity(0.13)))         // 아래쪽 그늘
        sh.fill(Path(CGRect(x: -L, y: -L, width: L * 2, height: L * (kind == 1 ? 0.39 : 0.48))), with: .color(.white.opacity(0.1)))
        for r in glass[kind] { d.r(r.0, r.1, r.2, r.3, r.4, Color(hex: 0xd3ecf5)); d.r(r.0 + r.2 * 0.12, r.1 + r.3 * 0.14, r.2 * 0.2, r.3 * 0.5, r.4 * 0.5, .white.opacity(0.6)) }
        if kind == 3 { d.l([(-0.44, -0.52), (0.1, -0.52)], .cream, 0.05); for j in 0..<5 { d.l([(-0.4 + Double(j) * 0.11, -0.55), (-0.4 + Double(j) * 0.11, -0.49)], .cream, 0.03) } }
        if kind == 1 { d.r(-0.5, -0.3, 1, 0.05, 0, .white.opacity(0.5)) }
        d.r(0.44, -0.17, 0.09, 0.08, 0.03, .cream); d.r(-0.53, -0.17, 0.07, 0.08, 0.03, Color(hex: 0xb9483a))                   // 범퍼와 꼬리등
        d.e(0.47, -0.25, 0.035, 0.05, hornT < 0.5 ? Color(hex: 0xfff3b8) : .cream)
        // 얼굴: 진흙투성이일 땐 시무룩, 거품 속에선 눈을 꼭 감고, 깨끗해지면 활짝
        let fx = 0.3, fy = kind == 2 ? -0.3 : -0.27
        if stage == 3 { for s in [-1.0, 1.0] { d.l([(fx + s * 0.07 - 0.03, fy), (fx + s * 0.07, fy - 0.03), (fx + s * 0.07 + 0.03, fy)], .ink, 0.016) }; d.dome(fx, fy + 0.04, 0.045, -0.05, .ink) }
        else if hold != nil && stage == 0 || T.truncatingRemainder(dividingBy: 3.8) < 0.12 { for s in [-1.0, 1.0] { d.l([(fx + s * 0.07 - 0.03, fy), (fx + s * 0.07 + 0.03, fy)], .ink, 0.016) }; d.smile(fx, fy + 0.05, 0.04) }
        else { d.eyes(fx, fy, 0.07, 0.036); if mud > 0.6 && stage < 2 { d.l([(fx - 0.04, fy + 0.07), (fx + 0.04, fy + 0.07)], .ink, 0.016) } else { d.smile(fx, fy + 0.055, 0.045) } }
        d.blush(fx, fy + 0.055, 0.12)
        // 진흙·물방울은 차 몸 안에만
        var m = c
        m.clip(to: body)
        let blobs: [(Double, Double, Double)] = [(-0.38, -0.2, 0.12), (-0.12, -0.3, 0.1), (0.14, -0.16, 0.11), (0.44, -0.36, 0.07), (-0.3, -0.5, 0.1), (0.05, -0.5, 0.08), (-0.46, -0.4, 0.07), (-0.05, -0.14, 0.08)]
        for (i, b) in blobs.enumerated() {
            let o = min(1, mud * 1.4), r = b.2 * L * (0.6 + 0.4 * min(1, mud * 1.5))
            m.fill(ellipsePath(b.0 * L, b.1 * L, r, r * 0.75), with: .color(Color(hex: 0x8a6238, opacity: o)))
            m.fill(ellipsePath((b.0 - 0.02) * L, (b.1 - 0.02) * L, r * 0.5, r * 0.3), with: .color(Color(hex: 0xa9814f, opacity: o)))
            m.fill(ellipsePath((b.0 + 0.09) * L, (b.1 + 0.07) * L, r * 0.22, r * 0.2), with: .color(Color(hex: 0x8a6238, opacity: o)))
            if wet > 0 { let wy = (b.1 + 0.03 + Double(i % 3) * 0.02) * L + (T * 14 + Double(i) * 9).truncatingRemainder(dividingBy: L * 0.1); m.fill(ellipsePath((b.0 + 0.06) * L, wy, L * 0.02, L * 0.03), with: .color(Color.sky.opacity(min(1, wet * 1.5)))) }
        }
        if stage == 3 {                                                       // 반짝: 흰 빛줄기가 훑고 지나간다
            let sw = -0.7 + (stageT * 1.2).truncatingRemainder(dividingBy: 1.6)
            m.fill(Pen(g: m, k: L).path([(sw, -0.75), (sw + 0.12, -0.75), (sw - 0.1, -0.1), (sw - 0.22, -0.1)]), with: .color(.white.opacity(0.5)))
        }
        for w in wheels[kind] {
            d.e(w.0, -w.1, w.1, w.1, Color(hex: 0x2f3b55)); d.e(w.0, -w.1, w.1 * 0.52, w.1 * 0.52, Color(hex: 0xcfd6da)); d.e(w.0, -w.1, w.1 * 0.2, w.1 * 0.2, Color(hex: 0x8a93a0))
            let a = carX / (w.1 * L)
            for j in 0..<3 { let q = a + Double(j) / 3 * TAU; d.l([(w.0 + cos(q) * w.1 * 0.24, -w.1 + sin(q) * w.1 * 0.24), (w.0 + cos(q) * w.1 * 0.46, -w.1 + sin(q) * w.1 * 0.46)], Color(hex: 0x8a93a0), 0.022) }
        }
        // 거품
        let fa = stage == 0 ? 1.0 : (stage == 1 ? mud : 0)
        for j in 0..<8 where foam[j] > 0 && fa > 0 {
            let x = (Double(j) - 3.5) / 8
            for (q, yy, r) in [(0.0, -0.3, 0.095), (0.05, -0.43, 0.08), (-0.04, -0.19, 0.085), (0.02, -0.55, 0.06)] {
                let y = yy + sin(Double(j) * 2.1 + q * 30) * 0.04, rr = r * foam[j] * (1 + sin(T * 3 + Double(j) + q * 40) * 0.06)
                d.e(x + q, y, rr, rr, .white.opacity(0.96 * fa)); d.e(x + q - rr * 0.3, y - rr * 0.3, rr * 0.3, rr * 0.2, Color(hex: 0xdff2fa, opacity: fa))
            }
        }
    }

    /// 세차장 바깥: 하늘과 언덕, 줄무늬 차양을 단 세차장 벽, 바닥
    private func drawPlace(_ ctx: GraphicsContext) {
        let T = clock.T, q = clamp(u * 0.11, 40, 64), par = (cam - wx(1)) * 0.25
        Qe.sky(ctx, W, H, 0xbfe6f5, 0xeef8fc, to: ty)
        Qe.sun(ctx, W * 0.86, max(H * 0.14, top * 0.5), q * 0.5, t: T)
        Qe.cloud(ctx, (W * 0.2 + T * 5).truncatingRemainder(dividingBy: W + 300) - 150, max(H * 0.12, top * 0.42), q * 0.6)
        Qe.cloud(ctx, (W * 0.75 + T * 3).truncatingRemainder(dividingBy: W + 300) - 150, max(H * 0.18, top * 0.75), q * 0.42, o: 0.8)
        var hills = ctx; hills.translateBy(x: -par, y: 0)
        Qe.hill(hills, W, H, y: ty - L * 0.5, amp: q * 0.5, len: W * 0.33 + 60, phase: 1.3, Color(hex: 0xc5ecc9))
        for (i, x) in [-0.25, 0.08, 0.5, 0.92, 1.3].enumerated() { Qe.tree(hills, W * x, ty - L * 0.36, q * (0.72 + 0.12 * Double(i % 2)), t: T + Double(i), shadow: false) }
        // 세차장 뒷벽과 차양
        let x0 = sx(wx(0)) - arch - L * 0.3, x1 = sx(wx(2)) + arch + L * 0.3, wy = top + L * 0.16
        ctx.fill(Path(CGRect(x: x0, y: wy, width: x1 - x0, height: ty - wy)), with: .color(Color(hex: 0xf7efe0)))
        var xx = x0, n = 0
        while xx < x1 { ctx.fill(Path(CGRect(x: xx, y: wy, width: min(L * 0.11, x1 - xx), height: ty - wy)), with: .color(Color(hex: 0xe9f1f4, opacity: n % 2 == 0 ? 1 : 0))); xx += L * 0.11; n += 1 }
        ctx.fill(Path(CGRect(x: x0, y: ty - L * 0.14, width: x1 - x0, height: L * 0.14)), with: .color(Color(hex: 0xcfdde6)))
        // 바닥: 띠와 그 아래 마당
        ctx.fill(Path(CGRect(x: -BLEED, y: ty, width: W + BLEED * 2, height: H - ty + BLEED)), with: .color(Color(hex: 0xdbe5ec)))
        let bh = clamp(L * 0.09, 14, 26)
        ctx.fill(Path(CGRect(x: -BLEED, y: ty - 3, width: W + BLEED * 2, height: bh + 5)), with: .color(Color(hex: 0x56617a)))
        ctx.fill(Path(CGRect(x: -BLEED, y: ty - 3, width: W + BLEED * 2, height: 4)), with: .color(Color(hex: 0x7f8aa3)))
        let ph = (T * 40 - cam).truncatingRemainder(dividingBy: 34)
        for i in -2..<Int(W / 34) + 3 { ctx.fill(Path(roundedRect: CGRect(x: Double(i) * 34 + ph, y: ty + bh * 0.42, width: 15, height: 5), cornerRadius: 2.5), with: .color(.white.opacity(0.35))) }
        ctx.fill(Path(CGRect(x: -BLEED, y: ty + bh + 2, width: W + BLEED * 2, height: 6)), with: .color(.black.opacity(0.07)))
        var yy = ty + bh + 60, row = 0                                        // 마당의 타일 줄눈과 물웅덩이
        while yy < H + BLEED { ctx.fill(Path(CGRect(x: -BLEED, y: yy, width: W + BLEED * 2, height: 2.5)), with: .color(.white.opacity(0.55))); yy += 60; row += 1 }
        var tx = -BLEED - (cam.truncatingRemainder(dividingBy: 120))
        while tx < W + BLEED { ctx.fill(Path(CGRect(x: tx, y: ty + bh + 8, width: 2.5, height: H - ty + BLEED)), with: .color(.white.opacity(0.45))); tx += 120 }
        for (fx, fy, s) in [(0.84, 0.3, 1.0), (0.1, 0.5, 0.7)] {
            let px = W * fx, py = ty + (H - ty) * fy
            ctx.fill(ellipsePath(px, py, q * 0.9 * s, q * 0.22 * s), with: .color(Color(hex: 0xa9d8ee, opacity: 0.8))); ctx.fill(ellipsePath(px - q * 0.2 * s, py - q * 0.04 * s, q * 0.3 * s, q * 0.05 * s), with: .color(.white.opacity(0.6)))
        }
    }

    /// 한 칸의 문틀. front이면 차 앞에 오는 것(솔·윗보)만 그린다
    private func drawBay(_ ctx: GraphicsContext, _ i: Int, front: Bool) {
        let x = sx(wx(i)), L = self.L, T = clock.T, tint: Color = [.coral, .plum, .mustard][i], dark = [Color(hex: 0xc94a36), Color(hex: 0x7a62b0), Color(hex: 0xd9a92a)][i]
        let pw = L * 0.1, on = stage == i && atStation
        guard x > -arch - 60, x < W + arch + 60 else { return }
        if !front {
            for s in [-1.0, 1.0] {
                ctx.fill(Path(roundedRect: CGRect(x: x + s * arch - pw / 2, y: top, width: pw, height: ty - top + 2), cornerRadius: pw * 0.3), with: .color(tint))
                ctx.fill(Path(roundedRect: CGRect(x: x + s * arch + pw * 0.14, y: top, width: pw * 0.36, height: ty - top + 2), cornerRadius: pw * 0.18), with: .color(dark))
            }
            if i == 0 {                                                       // 거품 꼭지
                ctx.fill(Path(roundedRect: CGRect(x: x - L * 0.05, y: top + L * 0.1, width: L * 0.1, height: L * 0.15), cornerRadius: 5), with: .color(Color(hex: 0x56617a)))
                ctx.fill(Path(roundedRect: CGRect(x: x - L * 0.08, y: top + L * 0.22, width: L * 0.16, height: L * 0.05), cornerRadius: 4), with: .color(Color(hex: 0x7f8aa3)))
            }
            if i == 2 {                                                       // 바람개비
                let fan = ctx.pen(x, top + L * 0.3, k: L * 0.13), fa = T * (blast > 0 ? 30 : 1.5)
                fan.e(0, 0.08, 1.12, 1.12, Color(hex: 0xcfc6b2)); fan.e(0, 0, 1.12, 1.12, .cream)
                for j in 0..<3 { let a = fa + Double(j) / 3 * TAU; fan.e(cos(a) * 0.5, sin(a) * 0.5, 0.5, 0.22, Color(hex: 0x56617a), a) }
                fan.e(0, 0, 0.2, 0.2, .mustard)
            }
            return
        }
        if i == 1 {                                                           // 솔(차 앞에서 돈다)
            for s in [-1.0, 1.0] {
                let b = ctx.pen(x + s * arch * 0.74, ty - L * 0.38, k: L * 0.2)
                b.e(0.06, 0.1, 1.05, 1.05, .black.opacity(0.1)); b.e(0, 0, 1, 1, Color(hex: 0x7a62b0))
                for j in 0..<10 { let a = rollA * s + Double(j) / 10 * TAU; b.l([(cos(a) * 0.3, sin(a) * 0.3), (cos(a) * 1.05, sin(a) * 1.05)], j % 2 == 0 ? .plum : .cream, 0.2) }
                b.e(0, 0, 0.27, 0.27, Color(hex: 0x56617a)); b.e(-0.06, -0.06, 0.1, 0.07, .white.opacity(0.5))
            }
        }
        if i == 2, blast > 0 {
            for j in 0..<6 { let y = top + L * (0.34 + Double(j) * 0.1), o = (T * 4 + Double(j) * 0.37).truncatingRemainder(dividingBy: 1)
                ctx.fill(Path(roundedRect: CGRect(x: x - arch + o * arch * 2.4, y: y, width: L * 0.22, height: 6), cornerRadius: 3), with: .color(.white.opacity(0.85 * (1 - o)))) }
        }
        // 윗보와 간판(무슨 칸인지 그림으로)
        let beam = CGRect(x: x - arch - pw * 0.8, y: top - L * 0.06, width: arch * 2 + pw * 1.6, height: L * 0.2)
        ctx.fill(Path(roundedRect: beam.offsetBy(dx: 0, dy: 5), cornerRadius: L * 0.08), with: .color(dark))
        ctx.fill(Path(roundedRect: beam, cornerRadius: L * 0.08), with: .color(tint))
        ctx.fill(Path(roundedRect: CGRect(x: beam.minX + 6, y: beam.minY + 4, width: beam.width - 12, height: 5), cornerRadius: 2.5), with: .color(.white.opacity(0.3)))
        let sr = L * 0.15 * (on ? 1 + sin(T * 5) * 0.06 : 1), sy = top - L * 0.02
        ctx.fill(ellipsePath(x, sy + 4, sr, sr), with: .color(dark)); ctx.fill(ellipsePath(x, sy, sr, sr), with: .color(.cream))
        let d = ctx.pen(x, sy, k: sr)
        switch i {
        case 0: for (bx, by, r) in [(-0.3, 0.15, 0.36), (0.25, -0.1, 0.42), (-0.05, -0.42, 0.24)] { d.e(bx, by, r, r, Color(hex: 0x9ad6ee)); d.e(bx - r * 0.3, by - r * 0.3, r * 0.3, r * 0.2, .white) }
        case 1: for j in 0..<8 { let a = Double(j) / 8 * TAU + rollA * 0.3; d.l([(cos(a) * 0.2, sin(a) * 0.2), (cos(a) * 0.7, sin(a) * 0.7)], .plum, 0.16) }; d.e(0, 0, 0.2, 0.2, Color(hex: 0x56617a))
        default: for (j, y) in [-0.36, 0.0, 0.36].enumerated() { let w = sin(T * 4 + Double(j)) * 0.08; d.l([(-0.55, y), (-0.1, y - 0.14 + w), (0.3, y + 0.1 - w), (0.6, y)], Color(hex: 0x7fb8dc), 0.13) }
        }
    }

    /// 조종대: 지금 칸에 맞는 큰 장치 하나(거품 단추 · 솔 다이얼 · 바람 손잡이 · 빵빵 나팔)
    private func drawControl(_ ctx: GraphicsContext) {
        let c = ctl, T = clock.T, r = c.r, show = entered || stage > 0
        let panel = Qe.box(c.x, c.y + r * 0.08, r * 2.9, r * 2.5)
        Qe.shadow(ctx, c.x, panel.maxY + 4, r * 2.0, o: 0.09)
        Qe.wood(ctx, panel, radius: r * 0.5, .maple, under: 8)
        for s in [-1.0, 1.0] { for q in [-1.0, 1.0] { ctx.fill(ellipsePath(c.x + s * r * 1.22, c.y + r * 0.08 + q * r * 1.0, r * 0.07, r * 0.07), with: .color(Color(hex: 0xb58a58))) } }
        for i in 0..<3 {                                                     // 어디까지 왔는지: 불 셋
            let done = stage > i, x = c.x + (Double(i) - 1) * r * 0.5, y = panel.minY + r * 0.24
            ctx.fill(ellipsePath(x, y, r * 0.13, r * 0.13), with: .color(done ? [Color.coral, .plum, .mustard][i] : Color(hex: 0xd9c9a8)))
            if stage == i { ctx.stroke(ellipsePath(x, y, r * 0.17, r * 0.17), with: .color([Color.coral, .plum, .mustard][i].opacity(0.5 + 0.4 * sin(T * 5))), lineWidth: 3) }
        }
        guard show else { return }
        let pop = min(1, Qe.back(ctlT / 0.35)), cy = c.y + r * 0.2, k = r * 0.86 * pop
        if atStation, hold == nil, wheel == nil, lever == nil, stage < 3 { Qe.glow(ctx, c.x, cy, k * 1.5, [Color.coral, .plum, .mustard][stage], t: T, o: 0.45) }
        let d = ctx.pen(c.x, cy, k: k)
        switch stage {
        case 0:
            let dn = hold != nil ? 0.13 : 0
            d.e(0, 0.14, 0.98, 0.98, Color(hex: 0x8f9bb0)); d.e(0, 0.1, 0.84, 0.84, Color(hex: 0xb5402e)); d.e(0, dn - 0.03, 0.84, 0.8, .coral); d.e(-0.3, dn - 0.38, 0.22, 0.1, .white.opacity(0.5), -0.5)
            for (q, yy, rr) in [(-0.24, 0.12, 0.2), (0.2, -0.06, 0.25), (0.02, 0.3, 0.14), (-0.1, -0.3, 0.13)] { d.e(q, yy + dn, rr, rr, .white.opacity(0.92)); d.e(q - rr * 0.3, yy + dn - rr * 0.3, rr * 0.3, rr * 0.2, Color(hex: 0xdff2fa)) }
        case 1:
            d.e(0, 0.12, 0.98, 0.98, Color(hex: 0x8f9bb0)); d.e(0, 0.08, 0.9, 0.9, Color(hex: 0x7a62b0))
            let t = d.turned(0, 0, dialA)
            t.e(0, 0, 0.9, 0.9, .plum)
            for j in 0..<8 { let a = Double(j) / 8 * TAU; t.e(cos(a) * 0.72, sin(a) * 0.72, 0.09, 0.09, Color(hex: 0x7a62b0)) }
            t.e(0.5, 0, 0.27, 0.27, Color(hex: 0xd3c8b4)); t.e(0.5, -0.03, 0.25, 0.25, .cream); t.e(0.44, -0.1, 0.08, 0.05, .white); t.e(0, 0, 0.14, 0.14, Color(hex: 0x56617a))
            if wheel == nil, atStation {                                    // 돌리라는 귀띔: 둥근 화살
                var arc = Path(); arc.addArc(center: CGPoint(x: c.x, y: cy), radius: k * 1.16, startAngle: .radians(T * 2), endAngle: .radians(T * 2 + 1.6), clockwise: false)
                ctx.stroke(arc, with: .color(.white.opacity(0.9)), style: StrokeStyle(lineWidth: max(5, k * 0.09), lineCap: .round))
                let a = T * 2 + 1.6; ctx.fill(ellipsePath(c.x + cos(a) * k * 1.16, cy + sin(a) * k * 1.16, k * 0.09, k * 0.09), with: .color(.white))
            }
        case 2:
            d.r(-0.24, -0.8, 0.48, 1.7, 0.24, Color(hex: 0x56617a)); d.r(-0.12, -0.7, 0.24, 1.5, 0.12, Color(hex: 0x2f3b55))
            let y = -0.56 + min(1, pull / c.r) * 1.0 + (blast > 0.6 ? 1.0 * (blast - 0.6) / 0.3 : 0) + (lever == nil && atStation ? max(0, sin(T * 3.2)) * 0.12 : 0)
            d.r(-0.08, min(y, 0), 0.16, abs(y), 0, Color(hex: 0xaab4bd)); d.e(0, min(y, 0.62) + 0.06, 0.44, 0.44, Color(hex: 0xd9a92a)); d.e(0, min(y, 0.62), 0.44, 0.42, .mustard); d.e(-0.14, min(y, 0.62) - 0.16, 0.12, 0.07, .white.opacity(0.6), -0.5)
        default:
            let sq = Qe.squash(hornT, amp: 0.15)
            let h = Pen(g: d.turned(0, 0, -0.2).g, k: k * (1 + sq))
            h.e(-0.55, 0, 0.42, 0.42, Color(hex: 0x2f3b55)); h.p([(-0.3, -0.2), (0.6, -0.62), (0.6, 0.62), (-0.3, 0.2)], .mustard); h.e(0.6, 0, 0.2, 0.62, Color(hex: 0xd9a92a)); h.e(-0.66, -0.12, 0.12, 0.08, .white.opacity(0.35))
        }
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        let T = clock.T
        drawPlace(ctx)
        for i in 0..<3 { drawBay(ctx, i, front: false) }
        drawCar(ctx)
        for i in 0..<3 { drawBay(ctx, i, front: true) }
        // 마당의 소품: 양동이와 스펀지, 고깔
        let c = ctl, q = clamp(u * 0.1, 36, 56), px = min(W - q * 1.0, c.x + c.r * 1.5 + q * 1.5), py = min(H - 8, c.y + c.r * 1.2)
        do {
            let p = ctx.pen(px, py, k: q * 0.62)
            p.e(0, 0.05, 0.8, 0.16, .black.opacity(0.1)); p.p([(-0.58, -1.0), (0.58, -1.0), (0.44, 0), (-0.44, 0)], .sky); p.p([(0.15, -1.0), (0.58, -1.0), (0.44, 0), (0.1, 0)], .black.opacity(0.1))
            p.r(-0.65, -1.1, 1.3, 0.2, 0.08, Color(hex: 0x3f86bd))
            for (bx, r) in [(-0.3, 0.24), (0.1, 0.3), (0.42, 0.2)] { p.e(bx, -1.16 + sin(T * 2 + bx * 5) * 0.03, r, r, .white) }
            p.r(0.7, -0.36, 0.7, 0.36, 0.1, .mustard); p.r(0.7, -0.36, 0.7, 0.12, 0.06, .white.opacity(0.3))
        }
        drawControl(ctx)
        let cheer = cat.joy < 1.1 || stage == 3
        do { cat.draw(ctx, catAt.x, catAt.y, k: fk, armL: cheer ? 2.6 + sin(T * 9) * 0.15 : 0.42, armR: cheer ? 2.6 - sin(T * 9) * 0.15 : (stage == 0 && !entered ? 2.3 + sin(T * 8) * 0.25 : 0.42)) }
        sparks.draw(ctx)
    }

    // MARK: 손
    private func onCar(_ x: Double, _ y: Double) -> Bool { abs(x - sx(carX)) < L * 0.62 && abs(y - (ty - L * 0.38)) < L * 0.5 }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        let x = Double(p.x), y = Double(p.y), c = ctl, cy = c.y + c.r * 0.2
        switch phase {
        case .began:
            if hypot(x - c.x, y - cy) < c.r * 1.3, entered || stage > 0 {
                switch stage {
                case 0: hold = id; S.thock(); Haptic.buzz(6)
                case 1: wheel = (id, atan2(y - cy, x - c.x)); spin += spin < 0 ? -3 : 3; S.tick(0); Haptic.buzz(4)
                case 2: lever = (id, y, false); S.tick(1); Haptic.buzz(4)
                default: honk(); bump = 0; Haptic.buzz(6)
                }
            } else if onCar(x, y) {                                          // 차를 직접: 칸에 맞는 일을 한다
                bump = 0; S.boing(330, 0.5); Haptic.buzz(5)
                rub[id] = (x, y, 0)
                if stage == 0, entered { hold = id } else if stage == 3 { honk() }
            } else if hypot(x - catAt.x, y - (catAt.y - fk * 1.5)) < fk * 1.4 { cat.cheer(); S.mew(); Haptic.buzz(5); sparks.hearts(x, y - 24, n: 1) }
            else if y < ty, let i = (0..<3).first(where: { abs(x - sx(wx($0))) < arch }) {   // 빈 칸의 장치를 눌러 본다
                switch i { case 0: for _ in 0..<8 { sparks.add(2, sx(wx(0)) + Double.random(in: -12...12), top + L * 0.25, vx: Double.random(in: -40...40), vy: Double.random(in: 80...200), life: 0.6, size: 1.2) }; S.squish(0.4)
                case 1: spin += 9; S.tick(2)
                default: blast = 0.6; S.splash(0.3) }
                Haptic.buzz(4)
            } else { S.pop(); Haptic.buzz(3); sparks.add(2, x, y, vy: -80, life: 0.7); if y > ty { for j in 0..<4 { sparks.add(3, x, y, vx: Double(j - 2) * 50 + 25, vy: -120, life: 0.4, c: Color(hex: 0xa9d8ee), size: 0.7) } } }
        case .moved:
            if let w = wheel, w.id == id {
                let a = atan2(y - cy, x - c.x)
                var d = a - w.a
                if d > .pi { d -= TAU } else if d < -.pi { d += TAU }
                spin = clamp(spin + d * 4, -22, 22); dialA += d; wheel = (id, a)
            }
            if let l = lever, l.id == id {
                pull = clamp(y - l.y, 0, c.r)
                if !l.fired, abs(y - l.y) > c.r * 0.45 { lever = (id, l.y, true); fire() }
            }
            if let r = rub[id] {
                let d = hypot(x - r.x, y - r.y)
                rub[id] = (x, y, r.far + d)
                if stage == 1, atStation { spin = clamp(spin + (spin < 0 ? -1 : 1) * d * 0.12, -22, 22); dialA += d * 0.02 }          // 문지르면 솔이 돈다
                if stage == 2, atStation, r.far + d > L * 0.5 { rub[id] = (x, y, 0); fire() }                                          // 쓱 쓸면 바람
            }
        case .ended:
            if hold == id { hold = nil }
            if wheel?.id == id { wheel = nil }
            if let l = lever, l.id == id { if !l.fired { fire() }; lever = nil }
            rub[id] = nil
        }
    }
}

extension Play {
    static let carwash = Play(id: "carwash", name: "세차", hint: "거품을 뿌리고, 솔을 돌리고, 바람으로 말려요.", make: { QeHost.make { CarwashPlay() } }) { g, t in
        for s in [-1.0, 1.0] { g.fill(Path(roundedRect: CGRect(x: 50 + s * 38 - 4, y: 22, width: 8, height: 64), cornerRadius: 3), with: .color(.coral)) }   // 세차 문틀
        g.fill(Path(roundedRect: CGRect(x: 6, y: 16, width: 88, height: 13), cornerRadius: 6), with: .color(.coral)); g.fill(Path(roundedRect: CGRect(x: 10, y: 18, width: 80, height: 3), cornerRadius: 1.5), with: .color(.white.opacity(0.35)))
        let d = g.pen(50, 85 - abs(sin(t * 4)) * 1.2, k: 54)
        d.r(-0.5, -0.36, 1, 0.24, 0.1, .sky); d.r(-0.28, -0.56, 0.56, 0.26, 0.12, .sky); d.r(-0.5, -0.2, 1, 0.08, 0.04, .black.opacity(0.12))
        d.r(-0.2, -0.52, 0.18, 0.15, 0.04, Color(hex: 0xd3ecf5)); d.r(0.03, -0.52, 0.18, 0.15, 0.04, Color(hex: 0xd3ecf5))
        d.eyes(0.3, -0.27, 0.07, 0.036); d.smile(0.3, -0.21, 0.045)
        for x in [-0.3, 0.3] { d.e(x, -0.11, 0.11, 0.11, .ink); d.e(x, -0.11, 0.05, 0.05, Color(hex: 0xcfd6da)) }
        for j in 0..<5 { let r = 0.09 + abs(sin(t * 2 + Double(j) * 1.3)) * 0.03; d.e(-0.36 + Double(j) * 0.17, -0.6 - abs(sin(t * 2 + Double(j))) * 0.07, r, r, .white) }   // 거품
        for j in 0..<3 { let f = (t * 0.6 + Double(j) * 0.33).truncatingRemainder(dividingBy: 1); g.stroke(ellipsePath(30 + Double(j) * 20, 44 - f * 16, 3.5, 3.5), with: .color(.white.opacity(1 - f)), lineWidth: 1.6) }
    }
}
