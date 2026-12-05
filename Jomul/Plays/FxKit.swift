import SwiftUI

/// 빈 하늘·빈 자리를 채우는 조용한 배경 소품(다듬기용). 모두 옅고 느려서 주인공을 가리지 않는다.
enum Fx {
    /// 깊이가 있는 구름: 먼 구름(작고 옅고 느림)부터 가까운 구름(크고 또렷하고 빠름)까지 top…bottom 사이를 흐른다
    static func clouds(_ ctx: GraphicsContext, _ W: Double, top: Double, bottom: Double, k: Double, t: Double, n: Int = 5, seed: Int = 0, o: Double = 1, c: Color = .white) {
        for i in 0..<n {
            let f = Double(i) / Double(max(1, n - 1)), near = Qg.rnd(i + seed, 0.471)          // near 0 먼 구름 … 1 가까운 구름
            let kk = k * (0.45 + near * 0.75), span = W + kk * 6
            let x = (Qg.rnd(i + seed, 0.618) * span + t * (2 + near * 5)).truncatingRemainder(dividingBy: span) - kk * 3
            let y = top + (bottom - top) * (f * 0.8 + Qg.rnd(i + seed, 0.283) * 0.2)
            if near > 0.5 { Qe.cloud(ctx, x + kk * 0.08, y + kk * 0.16, kk, c: Color(hex: 0x9fc4dc), o: 0.16 * o) }   // 가까운 구름은 아랫면 그늘
            Qe.cloud(ctx, x, y, kk, c: c, o: (0.38 + near * 0.55) * o)
        }
    }

    /// 지평선에 깔린 먼 구름 둑(아주 옅게)
    static func bank(_ ctx: GraphicsContext, _ W: Double, y: Double, k: Double, t: Double, o: Double = 0.5, c: Color = .white) {
        var p = Path(); var x = -k * 2; var i = 0
        while x < W + k * 2 {
            let r = k * (0.7 + Qg.rnd(i, 0.377) * 0.7)
            p.addEllipse(in: CGRect(x: x - r + sin(t * 0.1 + Double(i)) * 4, y: y - r * 0.75, width: r * 2, height: r * 1.5))
            x += r * 1.15; i += 1
        }
        p.addRect(CGRect(x: -k * 2, y: y, width: W + k * 4, height: k * 1.2))
        ctx.fill(p, with: .linearGradient(Gradient(colors: [c.opacity(o), c.opacity(0)]), startPoint: CGPoint(x: 0, y: y - k), endPoint: CGPoint(x: 0, y: y + k * 1.2)))
    }

    /// 멀리 나는 새 한 마리(날개 두 획). flap: 날갯짓 시각
    static func gull(_ ctx: GraphicsContext, _ x: Double, _ y: Double, _ s: Double, flap: Double, c: Color = Color(hex: 0x6f8fa8, opacity: 0.7)) {
        let up = sin(flap) * 0.45
        var p = Path()
        p.move(to: CGPoint(x: x - s, y: y - s * (0.15 + up)))
        p.addQuadCurve(to: CGPoint(x: x, y: y), control: CGPoint(x: x - s * 0.45, y: y - s * (0.5 + up * 0.6)))
        p.addQuadCurve(to: CGPoint(x: x + s, y: y - s * (0.15 + up)), control: CGPoint(x: x + s * 0.45, y: y - s * (0.5 + up * 0.6)))
        ctx.stroke(p, with: .color(c), style: StrokeStyle(lineWidth: max(2.2, s * 0.26), lineCap: .round, lineJoin: .round))
    }

    /// 줄지어 건너가는 새 떼(화면을 가로질러 천천히, 넘어가면 다시 온다)
    static func flock(_ ctx: GraphicsContext, _ W: Double, y: Double, s: Double, t: Double, n: Int = 3, speed: Double = 14, dir: Double = 1, c: Color = Color(hex: 0x6f8fa8, opacity: 0.7)) {
        let span = W + s * 16, lead = (t * speed).truncatingRemainder(dividingBy: span)
        for i in 0..<n {
            let row = Double((i + 1) / 2), side = i % 2 == 0 ? 1.0 : -1.0
            let bx = lead - row * s * 2.6 - s * 4, x = dir > 0 ? bx : W - bx
            gull(ctx, x, y + side * row * s * 1.3 + sin(t * 1.3 + Double(i)) * s * 0.3, s * (1 - row * 0.08), flap: t * 5 + Double(i) * 1.7, c: c)
        }
    }

    /// 멀리 떠가는 열기구(작고 옅게). 살짝 오르내린다
    static func balloon(_ ctx: GraphicsContext, _ x: Double, _ y: Double, _ k: Double, t: Double, c: UInt32 = 0xef8d7a, c2: UInt32 = 0xfbf3df, o: Double = 0.9) {
        var g = ctx; g.opacity = o
        let d = g.pen(x + sin(t * 0.4) * k * 0.15, y + sin(t * 0.7) * k * 0.12, k: k)
        d.l([(-0.5, 0.75), (-0.2, 1.42)], Color(hex: 0x9a8468), 0.05); d.l([(0.5, 0.75), (0.2, 1.42)], Color(hex: 0x9a8468), 0.05)
        d.e(0, 0, 1, 1.05, Color(hex: c)); d.p([(-0.72, 0.72), (0.72, 0.72), (0.3, 1.12), (-0.3, 1.12)], Color(hex: c))
        d.e(0, 0, 0.52, 1.05, Color(hex: c2)); d.p([(-0.36, 0.76), (0.36, 0.76), (0.16, 1.12), (-0.16, 1.12)], Color(hex: c2))
        d.e(0, 0, 0.16, 1.05, Color(hex: c))
        d.e(-0.42, -0.42, 0.2, 0.34, .white.opacity(0.35), 0.5)
        d.r(-0.27, 1.38, 0.54, 0.4, 0.1, Color(hex: 0xc79a62)); d.r(-0.27, 1.38, 0.54, 0.13, 0.06, Color(hex: 0xa97f4c))
    }

    /// 멀리서 나는 작은 연(줄은 아래로 옅게 사라진다)
    static func farKite(_ ctx: GraphicsContext, _ x: Double, _ y: Double, _ k: Double, t: Double, c: Color, c2: Color, o: Double = 0.85) {
        var g = ctx; g.opacity = o
        let sw = sin(t * 1.2 + x) * 0.18, kx = x + sin(t * 0.6 + x) * k * 0.5, ky = y + cos(t * 0.8 + x) * k * 0.3
        var line = Path(); line.move(to: CGPoint(x: kx, y: ky + k)); line.addQuadCurve(to: CGPoint(x: x - k * 2.2, y: y + k * 7), control: CGPoint(x: kx - k * 0.2, y: y + k * 5))
        g.stroke(line, with: .linearGradient(Gradient(colors: [.white.opacity(0.8), .white.opacity(0)]), startPoint: CGPoint(x: 0, y: ky + k), endPoint: CGPoint(x: 0, y: y + k * 7)), style: StrokeStyle(lineWidth: 1.6, lineCap: .round))
        let d = g.pen(kx, ky, k: k).turned(0, 0, sw + 0.25)
        d.p([(0, -1), (-0.7, -0.1), (0, 1.1)], c); d.p([(0, -1), (0.7, -0.1), (0, 1.1)], c2)
        var tail = Path(); tail.move(to: CGPoint(x: 0, y: k * 1.1))
        for j in 1...4 { tail.addLine(to: CGPoint(x: sin(t * 4 - Double(j)) * k * 0.25, y: k * (1.1 + Double(j) * 0.45))) }
        d.g.stroke(tail, with: .color(c), style: StrokeStyle(lineWidth: max(1.6, k * 0.12), lineCap: .round, lineJoin: .round))
    }

    /// 눈·모래 위의 발자국 줄(둘씩 엇갈려 찍힌다)
    static func prints(_ ctx: GraphicsContext, from a: CGPoint, to b: CGPoint, step: Double, r: Double, c: Color, bend: Double = 0) {
        let len = hypot(b.x - a.x, b.y - a.y), n = max(2, Int(len / step)), ang = atan2(b.y - a.y, b.x - a.x)
        for i in 0...n {
            let f = Double(i) / Double(n), side = i % 2 == 0 ? 1.0 : -1.0, off = sin(f * .pi) * bend
            let x = a.x + (b.x - a.x) * f - sin(ang) * (side * r * 1.1 + off), y = a.y + (b.y - a.y) * f + cos(ang) * (side * r * 1.1 + off) * 0.6
            ctx.fill(ellipsePath(x, y, r, r * 0.58, ang * 0.5), with: .color(c))
            ctx.fill(ellipsePath(x + r * 0.15, y - r * 0.2, r * 0.8, r * 0.3, ang * 0.5), with: .color(.white.opacity(0.35)))
        }
    }
}
