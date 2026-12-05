import SwiftUI

// 소꿉놀이(병원·미용실·빨래·소방서·우체부)와 동물·들판 놀이(강아지·양 몰이·나비·징검다리·줄다리기·꿀벌 길)가 함께 쓰는 붓.
// 방과 친구, 재질은 Qe·Qb의 것을 그대로 쓰고, 여기에는 이 놀이들에만 필요한 것(도구 쟁반, 위에서 본 풀밭, 작은 집, 하트 등)을 둔다.
// 크기는 모두 pt로 받는다.

enum Qg {
    static func wide(_ W: Double, _ H: Double) -> Bool { W > H * 1.1 }
    /// 잦아드는 떨림(닿은 뒤 지난 시간 age)
    static func wob(_ age: Double, _ amp: Double = 1, speed: Double = 20, fade: Double = 6) -> Double { age < 1.6 ? sin(age * speed) * exp(-age * fade) * amp : 0 }
    /// 0에서 1로 튀어 오르며 나타난다
    static func pop(_ age: Double, _ dur: Double = 0.35) -> Double { Qe.back(age / dur) }
    /// i번째 것의 제멋대로인 자리(0…1): 판마다 같은 값
    static func rnd(_ i: Int, _ salt: Double = 0.618) -> Double { (Double(i + 1) * salt + 0.137).truncatingRemainder(dividingBy: 1) }

    static func heart(_ ctx: GraphicsContext, _ x: Double, _ y: Double, _ s: Double, _ c: Color) {
        let d = ctx.pen(x, y, k: s)
        d.p([(-0.98, -0.02), (0.98, -0.02), (0, 1.15)], c); d.e(-0.5, -0.2, 0.55, 0.55, c); d.e(0.5, -0.2, 0.55, 0.55, c)
        d.e(-0.55, -0.38, 0.2, 0.13, .white.opacity(0.45), -0.5)
    }
    /// 반짝임(네 갈래 빛)
    static func twinkle(_ ctx: GraphicsContext, _ x: Double, _ y: Double, _ r: Double, _ c: Color = .white, t: Double = 0) {
        let q = r * (0.75 + 0.25 * sin(t * 5 + x * 0.05))
        var p = Path()
        for i in 0..<8 { let a = Double(i) * .pi / 4, rr = i % 2 == 0 ? q : q * 0.3; let pt = CGPoint(x: x + cos(a) * rr, y: y + sin(a) * rr); if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) } }
        p.closeSubpath()
        ctx.fill(p, with: .color(c))
    }
    /// 도구를 올려 두는 나무 쟁반(둥근 홈 n개). 홈의 자리는 seats로 받는다
    static func tray(_ ctx: GraphicsContext, _ r: CGRect, seats: [(x: Double, y: Double)], seat: Double, on: Int?, t: Double) {
        Qe.shadow(ctx, r.midX, r.maxY + 6, Double(r.width) * 0.52, o: 0.07)
        Qe.wood(ctx, r, radius: min(26, Double(r.height) * 0.3), .beech, under: 7)
        for (i, s) in seats.enumerated() {
            ctx.fill(ellipsePath(s.x, s.y + 2, seat, seat), with: .color(Color(hex: 0xc79f6a)))
            ctx.fill(ellipsePath(s.x, s.y + 4, seat * 0.96, seat * 0.94), with: .color(Color(hex: 0xf3dfbd)))
            if on == i { Qe.glow(ctx, s.x, s.y, seat * 1.25, .white, t: t, o: 0.85) }
        }
    }
    /// 위에서 비스듬히 내려다본 풀밭: 밝고 어두운 얼룩, 풀포기, 작은 꽃. top 아래로 칠한다
    static func meadow(_ ctx: GraphicsContext, _ W: Double, _ H: Double, top: Double, t: Double, c0: UInt32 = 0xb5e4b2, c1: UInt32 = 0x8ed39d, tufts: Int = 18, flowers: [Color] = [.white, Color(hex: 0xfbe07a)]) {
        ctx.fill(Path(CGRect(x: -BLEED, y: top, width: W + BLEED * 2, height: H - top + BLEED)),
                 with: .linearGradient(Gradient(colors: [Color(hex: c0), Color(hex: c1)]), startPoint: CGPoint(x: 0, y: top), endPoint: CGPoint(x: 0, y: H)))
        let s = min(W, H, 700)
        for i in 0..<9 {                                        // 햇빛 든 자리와 그늘진 자리
            let x = rnd(i, 0.618) * (W + 200) - 100, y = top + rnd(i, 0.371) * (H - top + 60)
            ctx.fill(ellipsePath(x, y, s * (0.2 + rnd(i, 0.27) * 0.16), s * (0.06 + rnd(i, 0.71) * 0.05)), with: .color(i % 3 == 0 ? Color(hex: 0x4aa888, opacity: 0.06) : .white.opacity(0.1)))
        }
        let k = clamp(s * 0.045, 14, 24)
        for i in 0..<tufts {
            let x = rnd(i, 0.754) * W, y = top + k + rnd(i, 0.433) * (H - top - k)
            Qe.tuft(ctx, x, y, k * (0.7 + rnd(i, 0.19) * 0.5), c: Color(hex: 0x6fc98a, opacity: 0.8), t: t)
            if i % 3 == 0 {
                let c = flowers[(i / 3) % max(1, flowers.count)], fx = x + k * 1.3, fy = y - k * 0.2, fk = k * 0.2
                for j in 0..<5 { let a = Double(j) / 5 * TAU; ctx.fill(ellipsePath(fx + cos(a) * fk, fy + sin(a) * fk, fk * 0.8, fk * 0.8), with: .color(c)) }
                ctx.fill(ellipsePath(fx, fy, fk * 0.6, fk * 0.6), with: .color(Color(hex: 0xf5b83a)))
            }
        }
    }
    /// 하늘과 먼 언덕 두 겹(멀리 있는 것일수록 옅다). hz는 풀밭이 시작되는 높이(pt)
    static func skyHills(_ ctx: GraphicsContext, _ W: Double, _ H: Double, hz: Double, t: Double, sky: (UInt32, UInt32) = (0xbfe3f2, 0xeaf6f6), far: UInt32 = 0xc4e6c6, near: UInt32 = 0xa9dcae, clouds: Bool = true) {
        Qe.sky(ctx, W, H, sky.0, sky.1, to: hz)
        let s = min(W, H, 700)
        if clouds {
            for i in 0..<3 {
                let span = W + 300, x = (rnd(i, 0.41) * span + t * (5 + Double(i) * 2)).truncatingRemainder(dividingBy: span) - 150
                Qe.cloud(ctx, x, hz * (0.3 + 0.2 * Double(i)) - s * 0.02, s * (0.055 - Double(i) * 0.008), o: 0.9)
            }
        }
        Qe.hill(ctx, W, H, y: hz - s * 0.05, amp: s * 0.05, len: s * 0.45, phase: 1.3, Color(hex: far))
        Qe.hill(ctx, W, H, y: hz - s * 0.005, amp: s * 0.03, len: s * 0.3, phase: 4.1, Color(hex: near))
    }
    /// 작은 집(박공지붕, 굴뚝, 둥근 창). (x, y)는 문턱 가운데, w는 벽 너비. 문은 따로 그린다
    static func cottage(_ ctx: GraphicsContext, _ x: Double, _ y: Double, _ w: Double, wall: UInt32, roof: UInt32, t: Double, smoke: Bool = true) {
        let d = ctx.pen(x, y, k: w)
        ctx.volume(CGRect(x: x - w * 0.75, y: y - w * 1.5, width: w * 1.5, height: w * 1.5)) { l in
            let q = Pen(g: l, k: w).turned(x / w, y / w, 0)
            q.r(0.2, -1.42, 0.16, 0.42, 0.03, Color(hex: 0xc9705a)); q.r(0.17, -1.46, 0.22, 0.08, 0.03, Color(hex: 0xa9543f))
            Qe.solid(q.g, Path(roundedRect: CGRect(x: -0.5 * w, y: -0.86 * w, width: w, height: 0.86 * w), cornerRadius: w * 0.04), Color(hex: wall), under: w * 0.05, shade: 0.1)
            Qe.solid(q.g, q.path([(-0.66, -0.8), (0, -1.4), (0.66, -0.8), (0.6, -0.72), (-0.6, -0.72)]), Color(hex: roof), under: w * 0.05)
            q.e(0, -1.02, 0.11, 0.11, Color(hex: 0xfbf6ea)); q.e(0, -1.02, 0.075, 0.075, Color(hex: 0xbfe3f2))
            q.r(-0.5, -0.06, 1.0, 0.06, 0, .black.opacity(0.08))
        }
        if smoke {
            for i in 0..<3 { let f = (t * 0.25 + Double(i) / 3).truncatingRemainder(dividingBy: 1); d.e(0.28 + sin(f * 5 + Double(i)) * 0.03, -1.5 - f * 0.26, 0.035 + f * 0.035, 0.035 + f * 0.035, .white.opacity(0.7 * (1 - f))) }
        }
    }
    /// 굵은 점으로 이어진 길(가는 점선 대신 통통한 알들)
    static func beads(_ ctx: GraphicsContext, _ pts: [CGPoint], gap: Double, r: Double, _ c: Color, phase: Double = 0) {
        guard pts.count > 1 else { return }
        var need = phase.truncatingRemainder(dividingBy: gap), dots = Path()
        for i in 1..<pts.count {
            let a = pts[i - 1], b = pts[i], len = hypot(b.x - a.x, b.y - a.y)
            guard len > 0 else { continue }
            var at = need
            while at <= len { let f = at / len; dots.addEllipse(in: CGRect(x: a.x + (b.x - a.x) * f - r, y: a.y + (b.y - a.y) * f - r, width: r * 2, height: r * 2)); at += gap }
            need = at - len
        }
        ctx.fill(dots.offsetBy(dx: 0, dy: 2), with: .color(.black.opacity(0.08)))
        ctx.fill(dots, with: .color(c))
    }
}
