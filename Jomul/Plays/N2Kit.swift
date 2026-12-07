import SwiftUI

/// 장난감 가게 놀이(조각 퍼즐·공구·끌차 오리·전화·모래·주차 타워·얼굴·뽑기·사진기)가 함께 쓰는 도구.
/// 용수철, 손가락 돌리기, 나뭇결 판, 살아 있는 동물 친구 얼굴(깜빡임·눈길·말하는 입)을 한곳에 모았다.
enum N2 {
    /// (확인용) JOMUL_DEMO=n 이면 놀이가 n번 장면으로 건너뛴다. 99는 아홉 놀이의 마을 그림을 한꺼번에 보여 준다.
    static let demo = Int(ProcessInfo.processInfo.environment["JOMUL_DEMO"] ?? "") ?? 0

    /// 손에 잡히는 크기: 아이패드에서도 장난감이 거인이 되지 않게 기준 길이에 뚜껑을 씌운다
    static func unit(_ W: Double, _ H: Double, cap: Double = 520) -> Double { min(W, H, cap) }
    static func pad(_ W: Double, _ H: Double) -> Bool { min(W, H) > 700 }
    static func ease(_ t: Double) -> Double { let x = clamp(t, 0, 1); return x * x * (3 - 2 * x) }
    /// 살짝 넘쳤다 돌아오는 도착(0→1)
    static func back(_ t: Double) -> Double { let x = clamp(t, 0, 1) - 1; return 1 + x * x * (2.7 * x + 1.7) }
    /// 일이 있은 뒤 t초: 떨다가 잦아드는 흔들림(−1…1)
    static func wob(_ t: Double, _ dur: Double = 0.5, _ f: Double = 22) -> Double { t >= 0 && t < dur ? sin(t * f) * (1 - t / dur) : 0 }
    /// 깜빡임(1이면 감은 눈). seed마다 박자가 다르다
    static func blink(_ T: Double, _ seed: Double = 0) -> Double {
        let p = (T + seed * 1.37).truncatingRemainder(dividingBy: 2.9 + (seed * 0.61).truncatingRemainder(dividingBy: 1.4))
        return p < 0.15 ? sin(p / 0.15 * .pi) : 0
    }
    /// from에서 to를 바라보는 눈길(−1…1)
    static func look(_ from: CGPoint, _ to: CGPoint?, reach: Double = 160) -> CGPoint {
        guard let to else { return .zero }
        let dx = to.x - from.x, dy = to.y - from.y, d = max(1, hypot(dx, dy)), m = min(1, d / reach)
        return CGPoint(x: dx / d * m, y: dy / d * m)
    }

    /// 용수철: 목표(to)로 넘실거리며 간다
    struct Spring {
        var x = 0.0, v = 0.0, to = 0.0
        init(_ x: Double = 0) { self.x = x; to = x }
        mutating func step(_ dt: Double, k: Double = 170, d: Double = 13) { v += ((to - x) * k - v * d) * dt; x += v * dt }
    }
    /// 손가락을 축 둘레로 돌린 각도를 잰다
    struct Turn {
        var last = 0.0
        mutating func begin(_ p: CGPoint, _ c: CGPoint) { last = atan2(p.y - c.y, p.x - c.x) }
        mutating func move(_ p: CGPoint, _ c: CGPoint) -> Double {
            let a = atan2(p.y - c.y, p.x - c.x); var d = a - last
            while d > .pi { d -= TAU }; while d < -.pi { d += TAU }
            last = a
            return d
        }
    }

    /// 두께가 있는 나무 판: 아랫면 그늘, 윗면, 위쪽 빛 한 줄, 나뭇결
    static func plank(_ g: GraphicsContext, _ r: CGRect, rad: Double, _ hex: UInt32, thick: Double = 5, grain: Double = 0.5) {
        g.fill(Path(roundedRect: r.offsetBy(dx: 0, dy: thick), cornerRadius: rad), with: .color(shade(hex, -0.2)))
        let face = Path(roundedRect: r, cornerRadius: rad)
        g.fill(face, with: .color(Color(hex: hex)))
        var c = g; c.clip(to: face)
        c.fill(Path(CGRect(x: r.minX, y: r.minY, width: r.width, height: max(2, min(5, r.height * 0.05)))), with: .color(.white.opacity(0.28)))
        guard grain > 0 else { return }
        let n = max(2, Int(r.height / 26))
        for i in 0..<n {
            let y = r.minY + r.height * (Double(i) + 0.6) / Double(n), w = Double(r.width)
            var p = Path(); p.move(to: CGPoint(x: r.minX, y: y))
            p.addCurve(to: CGPoint(x: r.maxX, y: y + (i % 2 == 0 ? 3 : -3)), control1: CGPoint(x: r.minX + w * 0.3, y: y - 5), control2: CGPoint(x: r.minX + w * 0.7, y: y + 6))
            c.stroke(p, with: .color(shade(hex, -0.28).opacity(0.22 * grain)), style: StrokeStyle(lineWidth: 2, lineCap: .round))
        }
    }
    /// 닿을 자리를 알려 주는 부드러운 빛
    static func glow(_ g: GraphicsContext, _ x: Double, _ y: Double, _ r: Double, _ T: Double, _ c: Color = .white) {
        let s = 1 + sin(T * 3.2) * 0.08
        g.fill(ellipsePath(x, y, r * s, r * s), with: .radialGradient(Gradient(colors: [c.opacity(0.55), c.opacity(0)]), center: CGPoint(x: x, y: y), startRadius: r * 0.25, endRadius: r * s))
    }
    static func shadow(_ g: GraphicsContext, _ x: Double, _ y: Double, _ rx: Double, _ o: Double = 0.14) {
        g.fill(ellipsePath(x, y, rx, max(3, rx * 0.2)), with: .color(Color(hex: 0x2f3b55, opacity: o)))
    }
    /// 흰자위가 있는 큰 눈(장난감 얼굴용): 눈동자가 look 쪽으로 구른다
    static func eye(_ g: GraphicsContext, _ x: Double, _ y: Double, _ r: Double, look: CGPoint = .zero, blink: Double = 0) {
        g.fill(ellipsePath(x, y, r, r), with: .color(.white))
        var c = g; c.clip(to: ellipsePath(x, y, r, r))
        let px = x + look.x * r * 0.42, py = y + look.y * r * 0.42
        c.fill(ellipsePath(px, py, r * 0.52, r * 0.56), with: .color(.ink))
        c.fill(ellipsePath(px - r * 0.18, py - r * 0.2, r * 0.17, r * 0.17), with: .color(.white))
        if blink > 0.02 { c.fill(Path(CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2 * blink)), with: .color(Color(hex: 0xf2c9a8))) }
    }

    // MARK: 동물 친구

    static let furs: [UInt32] = [0xb9814f, 0xf5ead8, 0xf2a550, 0x70c282, 0xf8d251, 0xf5aab6, 0xea843e, 0xb9bfcc, 0xf8f3e8, 0xe9c898]
    static let kinds = 10
    /// 친구 목소리: 0 곰 1 토끼 2 고양이 3 개구리 4 병아리 5 돼지 6 여우 7 생쥐 8 판다 9 강아지. p는 높낮이 배수
    static func voice(_ kind: Int, _ p: Double = 1, _ v: Double = 0.7) {
        switch kind % kinds {
        case 0: S.boing(110 * p, v)
        case 1: S.pop(); S.glass(PENTA[7] * p, v * 0.7)
        case 2: if p == 1 { S.mew() } else { S.boing(520 * p, v * 0.7) }
        case 3: S.drop(180 * p, v); S.boing(150 * p, v * 0.5)
        case 4: S.glass(PENTA[9] * 2 * p, v * 0.6); DispatchQueue.main.asyncAfter(deadline: .now() + 0.09) { S.glass(PENTA[8] * 2 * p, v * 0.5) }
        case 5: if p == 1 { S.animal(3) } else { S.drum(140 * p, v * 0.6); S.squish(v * 0.6) }
        case 6: S.pluck(PENTA[6] * p, v); S.boing(330 * p, v * 0.4)
        case 7: S.glass(PENTA[9] * 2.5 * p, v * 0.5); S.tick(4)
        case 8: S.boing(165 * p, v); S.wood(196 * p, v * 0.4)
        default: S.drum(180 * p, v * 0.7); S.boing(260 * p, v * 0.6)
        }
    }

    /// 친구 얼굴. (x, y)가 얼굴 가운데, r이 얼굴 반지름. mouth 0 미소 … 1 크게 벌림, joy 0…1 눈웃음
    static func head(_ g0: GraphicsContext, _ kind: Int, _ x: Double, _ y: Double, r: Double, T: Double = 0, look: CGPoint = .zero, mouth: Double = 0, joy: Double = 0, tilt: Double = 0, seed: Double = 0, shut: Double? = nil) {
        var g = g0; g.translateBy(x: x, y: y); if tilt != 0 { g.rotate(by: .radians(tilt)) }
        let k = kind % kinds, d = Pen(g: g, k: r), hex = furs[k], fur = Color(hex: hex), dk = shade(hex, -0.16), pink = Color(hex: 0xf2a9b3)
        let wig = sin(T * 2.1 + seed) * 0.04
        var eyeY = -0.06, eyeDx = 0.38, muzzle: Color? = nil, nose = Color.ink
        switch k {                                                    // 귀·뒤통수
        case 0: for s in [-1.0, 1.0] { d.e(s * 0.72, -0.72, 0.32, 0.32, fur); d.e(s * 0.72, -0.72, 0.17, 0.17, Color(hex: 0xe8cda6)) }; muzzle = Color(hex: 0xecd3ae)
        case 1: for s in [-1.0, 1.0] { let e = d.turned(s * 0.38, -0.75, s * (0.16 + wig)); e.e(0, -0.62, 0.23, 0.66, fur); e.e(0, -0.6, 0.11, 0.46, pink) }; nose = pink
        case 2: for s in [-1.0, 1.0] { d.p([(s * 0.32, -0.82), (s * 0.86, -1.22 - wig), (s * 0.94, -0.38)], fur); d.p([(s * 0.5, -0.8), (s * 0.8, -1.02 - wig), (s * 0.84, -0.6)], pink) }; nose = pink
        case 3: for s in [-1.0, 1.0] { d.e(s * 0.5, -0.74, 0.36, 0.36, fur) }; eyeY = -0.76; eyeDx = 0.5
        case 4: d.l([(0, -0.9), (-0.14, -1.28), (0.02, -1.0), (0.16, -1.34), (0.08, -0.9)], dk, 0.1)
        case 5: for s in [-1.0, 1.0] { d.p([(s * 0.36, -0.82), (s * 0.92, -1.06), (s * 0.9, -0.42)], dk) }
        case 6: for s in [-1.0, 1.0] { d.p([(s * 0.26, -0.8), (s * 0.82, -1.3 - wig), (s * 0.96, -0.4)], fur); d.p([(s * 0.62, -1.02), (s * 0.82, -1.3 - wig), (s * 0.9, -0.92)], Color(hex: 0x5a3d26)) }
        case 7: for s in [-1.0, 1.0] { d.e(s * 0.84, -0.66, 0.48, 0.48, fur); d.e(s * 0.84, -0.66, 0.3, 0.3, pink) }; nose = pink
        case 8: for s in [-1.0, 1.0] { d.e(s * 0.72, -0.74, 0.32, 0.32, .ink) }
        default: break
        }
        d.e(0, 0, 1, 0.94, fur)
        switch k {                                                    // 얼굴 무늬
        case 2: for q in [-0.2, 0.0, 0.2] { d.l([(q, -0.9), (q * 0.9, -0.64)], dk, 0.08) }
        case 3: d.e(0, 0.3, 0.74, 0.5, Color(hex: 0xd8ecb8))
        case 5: d.e(0, 0.3, 0.4, 0.3, Color(hex: 0xee8f9f)); for s in [-1.0, 1.0] { d.e(s * 0.15, 0.3, 0.07, 0.1, Color(hex: 0xc9657a)) }
        case 6: d.p([(-0.98, 0.1), (0, 0.16), (0.98, 0.1), (0.62, 0.76), (0, 0.95), (-0.62, 0.76)], Color(hex: 0xfdf3e4))
        case 8: for s in [-1.0, 1.0] { d.e(s * 0.4, -0.06, 0.26, 0.3, .ink, s * 0.4) }
        case 9: d.e(0.42, -0.1, 0.34, 0.38, Color(hex: 0xb9814f)); for s in [-1.0, 1.0] { d.e(s * 0.92, 0.0, 0.26, 0.56, Color(hex: 0x9a6a44), s * (-0.2 - wig)) }; muzzle = Color(hex: 0xfdf3e4)
        default: break
        }
        if let m = muzzle { d.e(0, 0.34, 0.42, 0.32, m) }
        let cl = shut ?? blink(T, seed + Double(k)), er = k == 8 ? 0.1 : 0.125, lx = look.x * 0.05, ly = look.y * 0.04
        for s in [-1.0, 1.0] {                                        // 눈
            let ex = s * eyeDx + lx, ey = eyeY + ly
            if joy > 0.5 || cl > 0.6 {
                var p = Path(); p.move(to: CGPoint(x: (ex - er) * r, y: ey * r))
                p.addQuadCurve(to: CGPoint(x: (ex + er) * r, y: ey * r), control: CGPoint(x: ex * r, y: (ey + (joy > 0.5 ? -1.4 : 0.9) * er) * r))
                g.stroke(p, with: .color(k == 8 ? .white : .ink), style: StrokeStyle(lineWidth: max(2, 0.06 * r), lineCap: .round))
            } else {
                d.e(ex, ey, er, er * 1.15 * (1 - cl * 0.8), k == 8 ? .white : .ink)
                if k == 8 { d.e(ex, ey, er * 0.6, er * 0.7, .ink) }
                d.e(ex - er * 0.3 + lx, ey - er * 0.4, er * 0.36, er * 0.36, .white)
            }
            d.e(s * 0.62, 0.26, 0.15, 0.09, Color(hex: 0xe9867a, opacity: 0.45))
        }
        let my = k == 3 ? 0.18 : 0.36                                 // 코와 입
        if k == 4 { d.p([(-0.17, 0.14), (0.17, 0.14), (0, 0.36 + mouth * 0.1)], Color(hex: 0xf28a3a)); if mouth > 0.1 { d.p([(-0.13, 0.3), (0.13, 0.3), (0, 0.38 + mouth * 0.3)], Color(hex: 0xd96f28)) } }
        else {
            if k != 3, k != 5 { d.e(0, my - 0.14, 0.1, 0.075, nose) }
            let w = k == 3 ? 0.36 : 0.15
            if mouth > 0.1 { d.e(0, my + 0.06 + mouth * 0.07, w * (0.7 + mouth * 0.3), 0.07 + mouth * 0.16, Color(hex: 0x7a3440)); d.e(0, my + 0.1 + mouth * 0.18, w * 0.42, 0.06 * mouth + 0.02, Color(hex: 0xe9867a)) }
            else { d.smile(0, my + (k == 5 ? 0.3 : 0), w) }
            if k == 2 || k == 7 { for s in [-1.0, 1.0] { for q in [-0.06, 0.08] { d.l([(s * 0.5, 0.28 + q), (s * 0.98, 0.24 + q * 2.6)], .white.opacity(0.85), 0.03) } } }
        }
    }

    /// 온몸 친구: (x, y)는 발밑. 키는 r의 3.3배쯤. wave 0…1 손 흔들기, hop은 위로 뜬 높이(r 단위)
    static func buddy(_ g0: GraphicsContext, _ kind: Int, _ x: Double, _ y: Double, r: Double, T: Double = 0, look: CGPoint = .zero, mouth: Double = 0, joy: Double = 0, wave: Double = 0, hop: Double = 0, squash: Double = 0, seed: Double = 0, shadow: Bool = true) {
        let k = kind % kinds, hex = furs[k], fur = Color(hex: hex), dk = shade(hex, -0.16)
        if shadow { N2.shadow(g0, x, y, r * (1.0 - hop * 0.2)) }
        var g = g0; g.translateBy(x: x, y: y - hop * r); g.scaleBy(x: 1 + squash * 0.18, y: 1 - squash * 0.18)
        let d = Pen(g: g, k: r), br = sin(T * 2 + seed) * 0.02
        for s in [-1.0, 1.0] { d.e(s * 0.36, -0.08, 0.3, 0.16, dk) }                                          // 발
        d.e(0, -0.72, 0.68 + br, 0.72 - br, fur)
        d.e(0, -0.62, 0.42, 0.46, k == 8 ? .white : shade(hex, 0.35))                                          // 배
        for s in [-1.0, 1.0] {                                                                                  // 팔
            let up = s > 0 ? wave : 0, a = s * (0.5 + sin(T * 2 + seed) * 0.05) - s * up * (2.2 + sin(T * 14) * 0.35)
            d.turned(s * 0.6, -1.05, a).e(0, 0.3, 0.17, 0.36, k == 8 ? .ink : dk)
        }
        head(g, kind, 0, -2.05 * r + br * r, r: r, T: T, look: look, mouth: mouth, joy: joy, tilt: sin(T * 1.3 + seed) * 0.03, seed: seed)
    }

    /// (확인용) 마을에 놓일 그림 아홉을 크게 늘어놓는다
    static func iconSheet(_ ctx: GraphicsContext, _ W: Double, _ H: Double, _ T: Double) {
        ctx.fill(Path(CGRect(x: -BLEED, y: -BLEED, width: W + BLEED * 2, height: H + BLEED * 2)), with: .color(Color(hex: 0xfde9c4)))
        let all = N2Plays.all, cols = W > H ? 5 : 3, rows = (all.count + cols - 1) / cols, s = min(W / Double(cols), H * 0.9 / Double(rows)) * 0.92
        for (i, p) in all.enumerated() {
            var g = ctx
            g.translateBy(x: W * (Double(i % cols) + 0.5) / Double(cols) - s / 2, y: H * 0.08 + H * 0.9 * (Double(i / cols) + 0.5) / Double(rows) - s / 2)
            g.scaleBy(x: s / 100, y: s / 100)
            g.fill(ellipsePath(50, 88, 46, 10), with: .color(Color(hex: 0xc99a62))); g.fill(ellipsePath(50, 85, 46, 9.5), with: .color(Color(hex: 0xf2c98a)))
            p.icon(g, T + Double(i) * 1.3)
        }
    }
}

/// 이 묶음의 놀이들. 마을에 넣을 때는 Plays.villages에 N2Plays.village를 더하면 된다.
enum N2Plays {
    static let all: [Play] = [.pullduck, .phone, .sandbox, .garage, .capsule, .camera, .pullback, .pump, .yoyo]
    static let village = PlayVillage(name: "장난감 가게", sky: (0xfbe0c8, 0xfff4e6), ground: (0xf0c08c, 0xdca56a), decor: [.gift, .robot, .car], fliers: [.balloon, .kite], plays: all)
}
