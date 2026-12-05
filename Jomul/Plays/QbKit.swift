import SwiftUI

// 아기 방 놀이 여덟 가지(모빌·딸랑이·누르면 까꿍·까꿍·만화경·인형 속 인형·끈 꿰기·블록 쌓기)가 함께 쓰는 도구.
// 방(벽지·굽도리·마루), 가구(창·액자·선반·깔개·깃발 줄), 덩어리감(빛·그늘), 얼굴이 있는 친구, 용수철.

/// 용수철: 넘쳤다가 돌아오며 가라앉는다. 무엇이든 뚝 끊기지 않게 움직일 때 쓴다.
struct QbSpring {
    var x = 0.0, v = 0.0
    init(_ x: Double = 0) { self.x = x }
    mutating func step(_ to: Double, _ dt: Double, k: Double = 170, c: Double = 13) {
        v += ((to - x) * k - v * c) * dt; x += v * dt
    }
}

/// 친구의 눈길: 손가락이나 움직이는 것을 잠깐 쫓다가 다시 앞을 본다.
struct QbGaze {
    private(set) var x = 0.0, y = 0.0
    private var tx = 0.0, ty = 0.0, hold = 0.0
    mutating func at(_ p: CGPoint, from c: CGPoint, reach: Double, hold h: Double = 1.6) {
        let dx = p.x - c.x, dy = p.y - c.y, d = max(1, hypot(dx, dy)), m = min(1, d / max(1, reach))
        tx = dx / d * m; ty = dy / d * m; hold = h
    }
    mutating func tick(_ dt: Double) {
        hold -= dt
        if hold < 0 { tx = 0; ty = 0 }
        let k = min(1, dt * 9)
        x += (tx - x) * k; y += (ty - y) * k
    }
    var p: CGPoint { CGPoint(x: x, y: y) }
}

/// 친구의 기분
enum QbMood { case calm, happy, wow, sleepy, silly, shy }

enum Qb {
    static let coral: UInt32 = 0xe8604a, mustard: UInt32 = 0xf5c93a, sky: UInt32 = 0x4fa3dc, sage: UInt32 = 0x4fb8a0
    static let plum: UInt32 = 0x9a7fd0, orange: UInt32 = 0xf28a3a, pink: UInt32 = 0xef9fb8, cream: UInt32 = 0xfbf3e2
    static let beech: UInt32 = 0xddb987, oak: UInt32 = 0xc99a62, walnut: UInt32 = 0x7a5536, ink: UInt32 = 0x2f3b55
    static let paints: [UInt32] = [coral, mustard, sky, sage, plum, orange, pink]

    static func mixHex(_ a: UInt32, _ b: UInt32, _ t: Double) -> UInt32 {
        func ch(_ s: UInt32) -> UInt32 {
            let x = Double((a >> s) & 0xff), y = Double((b >> s) & 0xff)
            return UInt32(clamp(x + (y - x) * t, 0, 255))
        }
        return ch(16) << 16 | ch(8) << 8 | ch(0)
    }
    static func c(_ h: UInt32, _ o: Double = 1) -> Color { Color(hex: h, opacity: o) }
    /// 빛 받은 쪽
    static func lite(_ h: UInt32, _ t: Double = 0.3) -> Color { c(mixHex(h, 0xffffff, t)) }
    /// 그늘진 쪽(따뜻한 어둠을 섞는다)
    static func dark(_ h: UInt32, _ t: Double = 0.22) -> Color { c(mixHex(h, 0x3a2640, t)) }
    static func darkHex(_ h: UInt32, _ t: Double = 0.22) -> UInt32 { mixHex(h, 0x3a2640, t) }
    static func liteHex(_ h: UInt32, _ t: Double = 0.3) -> UInt32 { mixHex(h, 0xffffff, t) }

    /// 손에 맞는 크기 단위: 폰에서는 화면의 짧은 변, 아이패드에서는 그보다 더 커지지 않게 막는다(장난감이 거인처럼 커지지 않도록)
    static func unit(_ W: Double, _ H: Double, cap: Double = 600) -> Double { min(min(W, H), cap) }
    /// 넓은 화면(아이패드): 남는 자리에 가구와 친구를 더 놓는다
    static func big(_ W: Double, _ H: Double) -> Bool { min(W, H) > 700 }

    // MARK: 덩어리감

    /// 오린 색종이 한 장: 위는 살짝 밝고 아래는 부드럽게 그늘진다. grain이면 나뭇결 몇 줄.
    static func solid(_ g: GraphicsContext, _ path: Path, _ h: UInt32, grain: Bool = false, shade: Double = 1) {
        let b = path.boundingRect
        g.fill(path, with: .color(c(h)))
        var k = g; k.clip(to: path)
        k.fill(Path(b), with: .linearGradient(Gradient(colors: [dark(h, 0.3).opacity(0), dark(h, 0.3).opacity(0.75 * shade)]),
                                              startPoint: CGPoint(x: b.midX, y: b.minY + b.height * 0.5), endPoint: CGPoint(x: b.midX, y: b.maxY)))
        k.fill(Path(b), with: .linearGradient(Gradient(colors: [Color.white.opacity(0.3 * shade), Color.white.opacity(0)]),
                                              startPoint: CGPoint(x: b.midX, y: b.minY), endPoint: CGPoint(x: b.midX, y: b.minY + b.height * 0.36)))
        if grain {
            let lw = max(1.2, min(b.width, b.height) * 0.022)
            for j in 0..<3 {
                let y = b.minY + b.height * (0.26 + 0.24 * Double(j)), bend = b.height * (j == 1 ? -0.07 : 0.06)
                var p = Path()
                p.move(to: CGPoint(x: b.minX, y: y)); p.addQuadCurve(to: CGPoint(x: b.maxX, y: y + bend * 0.4), control: CGPoint(x: b.midX, y: y + bend))
                k.stroke(p, with: .color(dark(h, 0.35).opacity(0.22)), lineWidth: lw)
            }
        }
    }
    static func box(_ g: GraphicsContext, _ r: CGRect, _ rad: Double, _ h: UInt32, grain: Bool = false) {
        solid(g, Path(roundedRect: r, cornerRadius: min(rad, min(r.width, r.height) / 2)), h, grain: grain)
    }
    /// 둥근 알: 왼쪽 위가 밝고 오른쪽 아래가 그늘진 공
    static func ball(_ g: GraphicsContext, _ x: Double, _ y: Double, _ r: Double, _ h: UInt32, shine: Bool = true) {
        g.fill(ellipsePath(x, y, r, r), with: .radialGradient(Gradient(stops: [.init(color: lite(h, 0.3), location: 0), .init(color: c(h), location: 0.45), .init(color: dark(h, 0.26), location: 1)]),
                                                              center: CGPoint(x: x - r * 0.32, y: y - r * 0.38), startRadius: 0, endRadius: r * 1.55))
        if shine { g.fill(ellipsePath(x - r * 0.38, y - r * 0.42, r * 0.2, r * 0.11, -0.6), with: .color(.white.opacity(0.6))) }
    }
    /// 은은한 빛(짚어 주는 자리, 달빛)
    static func glow(_ g: GraphicsContext, _ x: Double, _ y: Double, _ r: Double, _ col: Color, _ o: Double = 0.6) {
        g.fill(ellipsePath(x, y, r, r), with: .radialGradient(Gradient(colors: [col.opacity(o), col.opacity(0)]), center: CGPoint(x: x, y: y), startRadius: r * 0.15, endRadius: r))
    }
    /// 바닥에 닿은 자리의 그림자(가운데가 짙고 가장자리가 옅다)
    static func shadow(_ g: GraphicsContext, _ x: Double, _ y: Double, _ rx: Double, o: Double = 0.16, flat: Double = 0.22) {
        g.fill(ellipsePath(x, y, rx, rx * flat), with: .color(c(0x3a2640, o * 0.5)))
        g.fill(ellipsePath(x, y, rx * 0.72, rx * flat * 0.66), with: .color(c(0x3a2640, o * 0.6)))
    }

    // MARK: 방

    /// 아기 방: 무늬 벽지(0 없음, 1 물방울, 2 줄, 3 별, 4 구름), 흰 굽도리, 나무 마루. floorY는 마루가 시작되는 높이(화면 좌표).
    static func room(_ ctx: GraphicsContext, _ W: Double, _ H: Double, wall: UInt32, floor: UInt32, floorY: Double, pattern: Int = 1, trim: UInt32 = 0xfffaf0) {
        let u = unit(W, H, cap: 520), x0 = -BLEED, x1 = W + BLEED
        ctx.fill(Path(CGRect(x: x0, y: -BLEED, width: x1 - x0, height: H + BLEED * 2)), with: .color(c(wall)))
        let pc = lite(wall, 0.42)
        switch pattern {
        case 1, 3, 4:
            let s = u * (pattern == 1 ? 0.15 : 0.22)
            var row = 0, y = floorY - s * 0.75
            while y > -BLEED {
                var x = W / 2 + (row % 2 == 0 ? 0 : s / 2) - (((W / 2 + BLEED) / s).rounded(.up)) * s
                while x < x1 {
                    if pattern == 1 { ctx.fill(ellipsePath(x, y, u * 0.013, u * 0.013), with: .color(pc)) }
                    else if pattern == 3 { ctx.pen(x, y, k: u * 0.022).star(0, 0, 1, pc, Double(row) * 0.4) }
                    else {
                        let k = u * 0.02
                        ctx.fill(ellipsePath(x - k, y, k, k * 0.8), with: .color(pc)); ctx.fill(ellipsePath(x + k * 0.8, y, k * 0.9, k * 0.7), with: .color(pc))
                        ctx.fill(ellipsePath(x, y - k * 0.6, k, k * 0.9), with: .color(pc))
                    }
                    x += s
                }
                y -= s * 0.8; row += 1
            }
        case 5, 6:                                          // 마름모 / 박음질 땀
            let s = u * 0.17
            var row = 0, y = floorY - s * 0.7
            while y > -BLEED {
                var x = W / 2 + (row % 2 == 0 ? 0 : s / 2) - (((W / 2 + BLEED) / s).rounded(.up)) * s
                while x < x1 {
                    if pattern == 5 { let k = u * 0.016; ctx.fill(Path { $0.move(to: CGPoint(x: x, y: y - k)); $0.addLine(to: CGPoint(x: x + k, y: y)); $0.addLine(to: CGPoint(x: x, y: y + k)); $0.addLine(to: CGPoint(x: x - k, y: y)); $0.closeSubpath() }, with: .color(pc)) }
                    else { ctx.fill(Path(roundedRect: CGRect(x: x - u * 0.022, y: y - u * 0.005, width: u * 0.044, height: u * 0.01), cornerRadius: u * 0.005), with: .color(pc)) }
                    x += s
                }
                y -= s * 0.62; row += 1
            }
        case 2:
            let s = u * 0.13
            var x = W / 2 - (((W / 2 + BLEED) / s).rounded(.up)) * s
            while x < x1 { ctx.fill(Path(CGRect(x: x, y: -BLEED, width: s * 0.5, height: floorY + BLEED)), with: .color(lite(wall, 0.26))); x += s }
        default: break
        }
        // 마루
        ctx.fill(Path(CGRect(x: x0, y: floorY, width: x1 - x0, height: H + BLEED - floorY)), with: .linearGradient(
            Gradient(colors: [c(floor), dark(floor, 0.1)]), startPoint: CGPoint(x: 0, y: floorY), endPoint: CGPoint(x: 0, y: H + BLEED * 0.4)))
        var y = floorY, step = u * 0.05, row = 0
        while y < H + BLEED {
            y += step; step *= 1.32; row += 1
            ctx.fill(Path(CGRect(x: x0, y: y, width: x1 - x0, height: max(1.5, u * 0.005))), with: .color(dark(floor, 0.3).opacity(0.3)))
            var x = W / 2 - 900 + Double(row * 137 % 211)
            while x < x1 { ctx.fill(Path(CGRect(x: x, y: y - step / 1.32, width: max(1.5, u * 0.005), height: step / 1.32)), with: .color(dark(floor, 0.3).opacity(0.22))); x += u * 0.62 }
        }
        ctx.fill(Path(CGRect(x: x0, y: floorY, width: x1 - x0, height: u * 0.035)), with: .linearGradient(
            Gradient(colors: [c(0x3a2640, 0.16), c(0x3a2640, 0)]), startPoint: CGPoint(x: 0, y: floorY), endPoint: CGPoint(x: 0, y: floorY + u * 0.035)))
        // 굽도리
        let bh = u * 0.04
        ctx.fill(Path(CGRect(x: x0, y: floorY - bh, width: x1 - x0, height: bh)), with: .color(c(trim)))
        ctx.fill(Path(CGRect(x: x0, y: floorY - bh, width: x1 - x0, height: max(1.5, bh * 0.14))), with: .color(dark(trim, 0.12)))
        ctx.fill(Path(CGRect(x: x0, y: floorY - bh * 0.22, width: x1 - x0, height: bh * 0.22)), with: .color(dark(trim, 0.16)))
    }

    /// 창: 흰 틀, 하늘(낮/밤), 흐르는 구름이나 달, 창턱. curtain 색을 주면 양쪽으로 묶은 커튼.
    static func window(_ ctx: GraphicsContext, _ r: CGRect, T: Double, night: Bool = false, curtain: UInt32? = nil, trim: UInt32 = 0xfffaf0) {
        let fw = Double(r.width) * 0.06, out = r.insetBy(dx: -fw, dy: -fw)
        ctx.volume(out) { l in l.fill(Path(roundedRect: out, cornerRadius: fw * 0.9), with: .color(c(trim))) }
        let sky = night ? (UInt32(0x2c3767), UInt32(0x5a6aa6)) : (UInt32(0xaedcf0), UInt32(0xe6f5fa))
        var g = ctx; g.clip(to: Path(roundedRect: r, cornerRadius: fw * 0.4))
        g.fill(Path(r), with: .linearGradient(Gradient(colors: [c(sky.0), c(sky.1)]), startPoint: CGPoint(x: r.midX, y: r.minY), endPoint: CGPoint(x: r.midX, y: r.maxY)))
        let w = Double(r.width), h = Double(r.height), x = Double(r.minX), y = Double(r.minY)
        if night {
            for i in 0..<7 {
                let sx = x + w * (Double(i) * 0.618).truncatingRemainder(dividingBy: 1), sy = y + h * 0.75 * (Double(i) * 0.371 + 0.1).truncatingRemainder(dividingBy: 1)
                g.pen(sx, sy, k: w * 0.035 * (0.8 + 0.3 * sin(T * 1.3 + Double(i) * 2))).star(0, 0, 1, c(0xfff3b8, 0.9))
            }
            glow(g, x + w * 0.68, y + h * 0.3, w * 0.34, c(0xfff3b8), 0.35)
            g.fill(ellipsePath(x + w * 0.68, y + h * 0.3, w * 0.15, w * 0.15), with: .color(c(0xfff3c4)))
            g.fill(ellipsePath(x + w * 0.74, y + h * 0.27, w * 0.12, w * 0.12), with: .color(c(sky.0, 0.9)))
        } else {
            g.fill(ellipsePath(x + w * 0.76, y + h * 0.22, w * 0.11, w * 0.11), with: .color(c(0xfff0a8)))
            for i in 0..<2 {
                let cx = x + (w * 1.6) * ((T * 0.012 + Double(i) * 0.55).truncatingRemainder(dividingBy: 1)) - w * 0.3, cy = y + h * (0.3 + 0.26 * Double(i)), k = w * 0.1
                for (dx, dy, rr) in [(-1.0, 0.1, 0.8), (0.0, -0.25, 1.0), (1.0, 0.1, 0.75)] { g.fill(ellipsePath(cx + dx * k, cy + dy * k, k * rr, k * rr * 0.8), with: .color(.white.opacity(0.92))) }
            }
        }
        var hill = Path()
        hill.move(to: CGPoint(x: x, y: y + h)); hill.addLine(to: CGPoint(x: x, y: y + h * 0.84))
        hill.addQuadCurve(to: CGPoint(x: x + w, y: y + h * 0.88), control: CGPoint(x: x + w * 0.4, y: y + h * 0.66)); hill.addLine(to: CGPoint(x: x + w, y: y + h)); hill.closeSubpath()
        g.fill(hill, with: .color(night ? c(0x3f5a7a) : c(0xa9dcae)))
        // 창살과 창턱
        ctx.fill(Path(CGRect(x: r.midX - fw * 0.3, y: r.minY, width: fw * 0.6, height: r.height)), with: .color(c(trim)))
        ctx.fill(Path(CGRect(x: r.minX, y: r.minY + r.height * 0.46, width: r.width, height: fw * 0.6)), with: .color(c(trim)))
        let sill = CGRect(x: out.minX - fw * 0.8, y: out.maxY - fw * 0.3, width: out.width + fw * 1.6, height: fw * 1.1)
        ctx.volume(sill) { l in Qb.box(l, sill, fw * 0.5, trim) }
        guard let cu = curtain else { return }
        let top = Double(out.minY) - fw * 1.2, bot = Double(out.maxY) + fw * 0.4, cw = w * 0.3
        for s in [-1.0, 1.0] {
            let ex = s < 0 ? Double(out.minX) - fw * 1.2 : Double(out.maxX) + fw * 1.2
            var p = Path()
            p.move(to: CGPoint(x: ex, y: top)); p.addLine(to: CGPoint(x: ex - s * cw * 1.25, y: top))
            p.addQuadCurve(to: CGPoint(x: ex - s * cw * 0.3, y: top + (bot - top) * 0.62), control: CGPoint(x: ex - s * cw * 1.1, y: top + (bot - top) * 0.5))
            p.addQuadCurve(to: CGPoint(x: ex - s * cw * 0.62, y: bot), control: CGPoint(x: ex - s * cw * 0.36, y: top + (bot - top) * 0.82))
            p.addLine(to: CGPoint(x: ex, y: bot)); p.closeSubpath()
            ctx.volume(p.boundingRect) { l in
                Qb.solid(l, p, cu, shade: 0.5)
                var k = l; k.clip(to: p)
                for j in 1..<4 { let fx = ex - s * cw * 0.3 * Double(j); k.fill(Path(CGRect(x: fx - 1.5, y: top, width: 3, height: bot - top)), with: .color(dark(cu, 0.3).opacity(0.25))) }
                l.fill(Path(roundedRect: CGRect(x: ex - s * cw * 0.2 - cw * 0.26, y: top + (bot - top) * 0.6, width: cw * 0.52, height: fw * 0.9), cornerRadius: fw * 0.45), with: .color(lite(cu, 0.45)))
            }
        }
        let rod = CGRect(x: Double(out.minX) - fw * 2.2, y: top - fw * 0.5, width: Double(out.width) + fw * 4.4, height: fw * 0.7)
        ctx.fill(Path(roundedRect: rod, cornerRadius: fw * 0.35), with: .color(c(oak)))
        for s in [0.0, 1.0] { ball(ctx, Double(rod.minX) + s * Double(rod.width), Double(rod.midY), fw * 0.6, oak, shine: false) }
    }

    /// 깃발 줄: 두 못 사이에 늘어진 줄과 살랑이는 세모 깃발
    static func bunting(_ ctx: GraphicsContext, _ a: CGPoint, _ b: CGPoint, sag: Double, n: Int, size: Double, T: Double, colors: [UInt32] = [coral, mustard, sky, sage, plum]) {
        let ctl = CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2 + sag * 2)
        var line = Path(); line.move(to: a); line.addQuadCurve(to: b, control: ctl)
        ctx.stroke(line, with: .color(c(0x8a6a4a, 0.7)), style: StrokeStyle(lineWidth: max(1.5, size * 0.07), lineCap: .round))
        for i in 0..<n {
            let t = (Double(i) + 0.5) / Double(n), m = 1 - t
            let x = m * m * a.x + 2 * m * t * ctl.x + t * t * b.x, y = m * m * a.y + 2 * m * t * ctl.y + t * t * b.y
            let tx = 2 * m * (ctl.x - a.x) + 2 * t * (b.x - ctl.x), ty = 2 * m * (ctl.y - a.y) + 2 * t * (b.y - ctl.y)
            var g = ctx; g.translateBy(x: x, y: y); g.rotate(by: .radians(atan2(ty, tx) + sin(T * 1.4 + Double(i) * 1.7) * 0.09))
            var f = Path(); f.move(to: CGPoint(x: -size * 0.5, y: 0)); f.addLine(to: CGPoint(x: size * 0.5, y: 0)); f.addLine(to: CGPoint(x: 0, y: size * 1.1)); f.closeSubpath()
            let h = colors[i % colors.count]
            g.volume(CGRect(x: -size, y: 0, width: size * 2, height: size)) { l in
                l.fill(f, with: .color(c(h))); l.fill(Path(CGRect(x: -size * 0.5, y: 0, width: size, height: size * 0.16)), with: .color(lite(h, 0.35)))
            }
        }
    }

    /// 액자: 나무틀과 종이, 안에 작은 그림(0 별, 1 하트, 2 달, 3 구름, 4 풍선, 5 무지개)
    static func picture(_ ctx: GraphicsContext, _ r: CGRect, _ kind: Int, frame: UInt32 = beech, T: Double = 0) {
        let fw = Double(min(r.width, r.height)) * 0.1
        ctx.volume(r) { l in
            Qb.box(l, r, fw * 0.8, frame, grain: frame != 0xfffaf0)
            l.fill(Path(roundedRect: r.insetBy(dx: fw, dy: fw), cornerRadius: fw * 0.3), with: .color(c(0xfffaf0)))
        }
        let k = Double(min(r.width, r.height)) * 0.27, d = ctx.pen(Double(r.midX), Double(r.midY), k: k)
        switch kind {
        case 0: d.star(0, 0.05, 1, c(mustard), sin(T * 0.8) * 0.1)
        case 1: d.p([(-0.95, -0.1), (0.95, -0.1), (0, 1.0)], c(coral)); for s in [-1.0, 1.0] { d.e(s * 0.47, -0.3, 0.52, 0.52, c(coral)) }
        case 2: d.e(0, 0, 0.9, 0.9, c(mustard)); d.e(0.4, -0.2, 0.75, 0.75, c(0xfffaf0))
        case 3: d.e(-0.5, 0.2, 0.55, 0.45, c(sky, 0.8)); d.e(0.45, 0.2, 0.5, 0.4, c(sky, 0.8)); d.e(0, -0.1, 0.6, 0.55, c(sky, 0.8))
        case 4: d.l([(0, 0.3), (0.1, 1.1)], c(ink, 0.5), 0.05); d.e(0, -0.25, 0.65, 0.75, c(coral)); d.e(-0.2, -0.5, 0.14, 0.2, .white.opacity(0.5), -0.4)
        default: for (i, h) in [coral, mustard, sage, sky].enumerated() { d.arc(0, 0.6, 1.0 - Double(i) * 0.2, c(h), 0.17) }
        }
    }

    /// 벽 선반: 널빤지와 받침 둘
    static func shelf(_ ctx: GraphicsContext, x: Double, y: Double, w: Double, th: Double, hex: UInt32 = beech) {
        for s in [-1.0, 1.0] {
            var p = Path()
            let bx = x + s * w * 0.34
            p.move(to: CGPoint(x: bx - th * 0.5, y: y + th * 0.6)); p.addLine(to: CGPoint(x: bx + th * 0.5, y: y + th * 0.6))
            p.addLine(to: CGPoint(x: bx + th * 0.5, y: y + th * 1.2)); p.addQuadCurve(to: CGPoint(x: bx - th * 0.5, y: y + th * 2.6), control: CGPoint(x: bx + th * 0.3, y: y + th * 2.2)); p.closeSubpath()
            ctx.fill(p, with: .color(dark(hex, 0.16)))
        }
        let r = CGRect(x: x - w / 2, y: y, width: w, height: th)
        ctx.volume(r) { l in Qb.box(l, r, th * 0.4, hex, grain: true) }
    }

    /// 둥근 깔개: 테두리 줄무늬가 있는 납작한 타원
    static func rug(_ ctx: GraphicsContext, _ x: Double, _ y: Double, _ rx: Double, _ ry: Double, _ h: UInt32, ring: UInt32 = 0xfffaf0) {
        ctx.fill(ellipsePath(x, y + ry * 0.07, rx, ry), with: .color(c(0x3a2640, 0.12)))
        ctx.fill(ellipsePath(x, y, rx, ry), with: .color(dark(h, 0.12)))
        ctx.fill(ellipsePath(x, y - ry * 0.03, rx * 0.985, ry * 0.97), with: .color(c(h)))
        ctx.stroke(ellipsePath(x, y - ry * 0.03, rx * 0.84, ry * 0.82), with: .color(c(ring, 0.75)), lineWidth: max(2, ry * 0.07))
        ctx.stroke(ellipsePath(x, y - ry * 0.03, rx * 0.66, ry * 0.63), with: .color(lite(h, 0.3)), lineWidth: max(1.5, ry * 0.04))
    }

    /// 화분
    static func plant(_ ctx: GraphicsContext, _ x: Double, _ y: Double, k: Double, T: Double) {
        shadow(ctx, x, y, k * 0.6)
        let d = ctx.pen(x, y, k: k)
        for (i, a) in [-0.9, -0.45, 0.0, 0.45, 0.9].enumerated() {
            let leaf = d.turned(0, -0.6, a + sin(T * 1.1 + Double(i)) * 0.04)
            leaf.e(0, -0.62, 0.2, 0.62, i % 2 == 0 ? c(0x5bb98a) : c(0x7ccf9f)); leaf.l([(0, -0.1), (0, -1.0)], c(0x3f9a70, 0.5), 0.03)
        }
        var pot = Path()
        pot.move(to: CGPoint(x: x - k * 0.46, y: y - k * 0.7)); pot.addLine(to: CGPoint(x: x + k * 0.46, y: y - k * 0.7))
        pot.addLine(to: CGPoint(x: x + k * 0.34, y: y)); pot.addLine(to: CGPoint(x: x - k * 0.34, y: y)); pot.closeSubpath()
        ctx.volume(pot.boundingRect) { l in
            Qb.solid(l, pot, 0xe39a6e)
            Qb.box(l, CGRect(x: x - k * 0.52, y: y - k * 0.78, width: k * 1.04, height: k * 0.2), k * 0.1, 0xeaa67c)
        }
    }

    /// 선반이나 바닥에 놓는 작은 장난감: 0 고리 탑, 1 책 더미, 2 블록 셋, 3 공, 4 오리, 5 곰 인형. (x, y)는 바닥 가운데, k는 대략의 키.
    static func knick(_ ctx: GraphicsContext, _ kind: Int, _ x: Double, _ y: Double, k: Double, T: Double = 0) {
        switch kind {
        case 0:
            ctx.volume(CGRect(x: x - k / 2, y: y - k, width: k, height: k)) { l in
                l.fill(Path(roundedRect: CGRect(x: x - k * 0.05, y: y - k, width: k * 0.1, height: k), cornerRadius: k * 0.05), with: .color(c(beech)))
                for (i, h) in [coral, mustard, sage, sky].enumerated() {
                    let w = k * (0.82 - Double(i) * 0.15)
                    box(l, CGRect(x: x - w / 2, y: y - k * 0.22 * Double(i + 1), width: w, height: k * 0.2), k * 0.1, h)
                }
                ball(l, x, y - k, k * 0.09, coral, shine: false)
            }
        case 1:
            ctx.volume(CGRect(x: x - k / 2, y: y - k, width: k, height: k)) { l in
                for (i, h) in [sky, coral, mustard].enumerated() {
                    let w = k * (1.2 - Double(i) * 0.14), r = CGRect(x: x - w / 2 + Double(i % 2) * k * 0.08, y: y - k * 0.3 * Double(i + 1), width: w, height: k * 0.28)
                    box(l, r, k * 0.05, h)
                    l.fill(Path(CGRect(x: r.minX + k * 0.05, y: r.minY + k * 0.07, width: w - k * 0.1, height: k * 0.14)), with: .color(c(0xfffaf0)))
                    l.fill(Path(CGRect(x: r.minX, y: r.minY, width: k * 0.16, height: k * 0.28)), with: .color(c(h)))
                }
            }
        case 2:
            ctx.volume(CGRect(x: x - k, y: y - k, width: k * 2, height: k)) { l in
                box(l, CGRect(x: x - k * 0.55, y: y - k * 0.5, width: k * 0.5, height: k * 0.5), k * 0.06, sky, grain: true)
                box(l, CGRect(x: x + k * 0.0, y: y - k * 0.5, width: k * 0.5, height: k * 0.5), k * 0.06, mustard, grain: true)
                var t = Path(); t.move(to: CGPoint(x: x - k * 0.52, y: y - k * 0.5)); t.addLine(to: CGPoint(x: x - k * 0.02, y: y - k * 0.5)); t.addLine(to: CGPoint(x: x - k * 0.27, y: y - k * 0.95)); t.closeSubpath()
                solid(l, t, coral)
            }
        case 3:
            shadow(ctx, x, y, k * 0.5)
            ball(ctx, x, y - k * 0.5, k * 0.5, coral)
            var g = ctx; g.clip(to: ellipsePath(x, y - k * 0.5, k * 0.5, k * 0.5))
            g.stroke(ellipsePath(x, y - k * 0.5, k * 0.5, k * 0.17), with: .color(c(0xfffaf0, 0.9)), lineWidth: k * 0.1)
        case 4: ctx.thing(.duck, x, y, k: k * 0.5, t: T)
        default: friend(ctx, 0, x: x, ground: y, R: k / 3, T: T, mood: .calm, seed: 5)
        }
    }

    /// 방석·베개
    static func cushion(_ ctx: GraphicsContext, _ x: Double, _ y: Double, w: Double, h: Double, _ hex: UInt32, dots: Bool = true) {
        let r = CGRect(x: x - w / 2, y: y - h, width: w, height: h)
        ctx.volume(r) { l in
            Qb.box(l, r, h * 0.46, hex)
            if dots { for i in 0..<3 { l.fill(ellipsePath(x + (Double(i) - 1) * w * 0.26, y - h * 0.52, h * 0.07, h * 0.07), with: .color(lite(hex, 0.55))) } }
        }
    }

    // MARK: 친구

    /// 0 곰, 1 토끼, 2 고양이, 3 개구리, 4 생쥐, 5 펭귄, 6 병아리
    static let pals: [(body: UInt32, soft: UInt32)] = [
        (0xb07a4c, 0xecd0a4), (0xf2b3c4, 0xfdebf0), (0xf2a65a, 0xfde3bd), (0x6cc487, 0xd6ecb8), (0xa79bcd, 0xe6e0f4), (0x55638a, 0xfaf6ee), (0xf8d04e, 0xfdeea6),
    ]
    /// 눈을 깜빡일 때인가(친구마다 seed를 달리 준다)
    static func blink(_ T: Double, _ seed: Double = 0) -> Bool { (T + seed * 1.7).truncatingRemainder(dividingBy: 3.3 + seed * 0.37) < 0.13 }

    /// 귀(머리 뒤에 그린다). 붓의 원점은 머리 가운데, 단위는 머리 반지름.
    static func ears(_ d: Pen, _ kind: Int, wiggle: Double = 0) {
        let p = pals[kind % pals.count], body = c(p.body), soft = c(p.soft)
        for s in [-1.0, 1.0] {
            let w = wiggle * s
            switch kind {
            case 1: let e = d.turned(s * 0.4, -0.7, s * 0.14 + w * 0.5); e.e(0, -0.62, 0.21, 0.6, body); e.e(0, -0.6, 0.1, 0.42, c(0xf7a1b6))
            case 2: d.p([(s * 0.28, -0.8), (s * (0.92 + w), -1.3 - abs(w)), (s * 0.95, -0.3)], body); d.p([(s * 0.52, -0.8), (s * (0.84 + w), -1.08 - abs(w)), (s * 0.86, -0.52)], c(0xf7a1b6))
            case 3: d.e(s * 0.48, -0.8, 0.34, 0.34, body)
            case 4: d.e(s * (0.82 + w), -0.78, 0.47, 0.47, body); d.e(s * (0.82 + w), -0.78, 0.3, 0.3, c(0xf7b9c8))
            case 5: break
            case 6: if s < 0 { for j in -1...1 { let f = d.turned(0, -0.86, Double(j) * 0.35 + wiggle); f.e(0, -0.2, 0.09, 0.24, body) } }
            default: d.e(s * (0.72 + w), -0.72 - abs(w) * 0.6, 0.32, 0.32, body); d.e(s * (0.72 + w), -0.72 - abs(w) * 0.6, 0.17, 0.17, soft)
            }
        }
    }

    /// 머리와 얼굴. 붓의 원점은 머리 가운데, 단위는 머리 반지름. look은 눈길(-1…1).
    static func head(_ d: Pen, _ kind: Int, mood: QbMood = .calm, look: CGPoint = .zero, blink: Bool = false) {
        let p = pals[kind % pals.count], body = c(p.body), soft = c(p.soft), inkC = c(ink)
        d.e(0, 0.03, 1, 0.95, dark(p.body, 0.16)); d.e(0, -0.02, 0.99, 0.92, body)
        d.e(-0.42, -0.52, 0.3, 0.16, lite(p.body, 0.22), -0.5)
        let beak = kind == 5 || kind == 6
        switch kind {
        case 5: for s in [-1.0, 1.0] { d.e(s * 0.36, -0.08, 0.44, 0.5, soft) }; d.e(0, 0.34, 0.66, 0.46, soft)
        case 3: d.e(0, 0.36, 0.7, 0.42, soft)
        case 6: break
        default: d.e(0, 0.32, 0.5, 0.36, soft)
        }
        // 눈
        let ex = 0.37, ey = kind == 3 ? -0.3 : -0.14, er = mood == .wow ? 0.15 : 0.115
        let lx = look.x * 0.05, ly = look.y * 0.04
        func arcEye(_ x: Double, up: Bool) {
            let o = up ? -0.08 : 0.07
            var q = Path()
            q.move(to: CGPoint(x: (x - 0.13) * d.k, y: (ey - o * 0.4) * d.k)); q.addQuadCurve(to: CGPoint(x: (x + 0.13) * d.k, y: (ey - o * 0.4) * d.k), control: CGPoint(x: x * d.k, y: (ey + o * 1.9) * d.k))
            d.g.stroke(q, with: .color(inkC), style: StrokeStyle(lineWidth: 0.065 * d.k, lineCap: .round))
        }
        for s in [-1.0, 1.0] {
            let x = s * ex
            if mood == .sleepy || blink { arcEye(x, up: false) }
            else if mood == .happy || (mood == .silly && s < 0) { arcEye(x, up: true) }
            else {
                if mood == .wow { d.e(x, ey, er * 1.45, er * 1.5, .white) }
                d.e(x + lx, ey + ly, er, er * 1.15, inkC)
                d.e(x + lx - er * 0.3, ey + ly - er * 0.42, er * 0.36, er * 0.36, .white)
                d.e(x + lx + er * 0.3, ey + ly + er * 0.4, er * 0.16, er * 0.16, .white.opacity(0.7))
            }
        }
        // 볼
        let blushO = mood == .shy || mood == .happy ? 0.75 : 0.5
        for s in [-1.0, 1.0] { d.e(s * 0.64, 0.14, 0.14, 0.09, c(0xee8478, blushO)) }
        // 코와 입
        if beak {
            let open = mood == .happy || mood == .wow || mood == .silly ? 0.12 : 0.0
            d.p([(-0.17, 0.12), (0.17, 0.12), (0, 0.3 + open)], dark(orange, 0.12))
            d.p([(-0.19, 0.12), (0.19, 0.12), (0, 0.0)], c(orange))
            return
        }
        let ny = kind == 3 ? 0.02 : 0.17
        switch kind {
        case 0: d.e(0, ny, 0.13, 0.09, c(0x4a3a2e)); d.e(-0.04, ny - 0.03, 0.04, 0.025, .white.opacity(0.6))
        case 3: for s in [-1.0, 1.0] { d.e(s * 0.1, ny, 0.03, 0.03, dark(p.body, 0.4)) }
        default: d.e(0, ny, 0.08, 0.06, c(0xee7f8f))
        }
        let my = kind == 3 ? 0.3 : 0.36
        switch mood {
        case .happy: d.dome(0, my - 0.06, 0.2, -0.24, c(0x4a2a34)); d.e(0, my + 0.1, 0.11, 0.07, c(0xf0827a))
        case .wow: d.e(0, my + 0.05, 0.1, 0.13, c(0x4a2a34))
        case .silly: d.dome(0, my - 0.04, 0.2, -0.16, c(0x4a2a34)); d.e(0.04, my + 0.12, 0.11, 0.13, c(0xf0827a))
        case .sleepy: d.smile(0, my - 0.02, 0.07)
        case .shy: d.smile(0, my - 0.02, 0.09)
        default: d.smile(0, my - 0.03, 0.13)
        }
    }

    /// 앉은 몸(머리 밑). 발밑은 머리 가운데에서 2.0 아래.
    static func torso(_ d: Pen, _ kind: Int, breathe: Double = 1) {
        let p = pals[kind % pals.count], body = c(p.body), soft = c(p.soft)
        for s in [-1.0, 1.0] { d.e(s * 0.5, 1.84, 0.32, 0.17, dark(p.body, 0.2)); d.e(s * 0.52, 1.86, 0.17, 0.085, kind >= 5 ? c(orange) : soft) }
        d.e(0, 1.3, 0.8 * breathe, 0.7, dark(p.body, 0.14)); d.e(0, 1.27, 0.79 * breathe, 0.67, body)
        d.e(0, 1.36, 0.5 * breathe, 0.47, soft)
    }
    /// 팔 하나: ang 0이면 아래로 늘어뜨리고, 클수록 바깥 위로 든다(약 2.6이면 만세)
    static func arm(_ d: Pen, _ kind: Int, side s: Double, ang: Double) {
        let p = pals[kind % pals.count]
        let a = d.turned(s * 0.66, 0.98, -s * (0.3 + ang))
        a.e(0, 0.3, 0.17, 0.38, dark(p.body, 0.1)); a.e(0, 0.6, 0.17, 0.15, kind >= 5 ? dark(p.body, 0.1) : c(p.soft))
    }

    /// 발밑 (x, ground)에 앉은 친구 하나를 통째로 그린다. R은 머리 반지름(키는 약 3R).
    static func friend(_ ctx: GraphicsContext, _ kind: Int, x: Double, ground: Double, R: Double, T: Double, mood: QbMood = .calm, look: CGPoint = .zero,
                       hop: Double = 0, armL: Double = 0, armR: Double = 0, tilt: Double = 0, sx: Double = 1, sy: Double = 1, seed: Double = 0, wiggle: Double = 0, shadow sh: Bool = true) {
        if sh { shadow(ctx, x, ground + R * 0.02, R * 1.05 * (1 - min(0.4, hop / (R * 4)))) }
        var g = ctx
        g.translateBy(x: x, y: ground - hop); g.scaleBy(x: sx, y: sy); g.rotate(by: .radians(tilt))
        g.volume(CGRect(x: -R * 1.6, y: -R * 3.9, width: R * 3.2, height: R * 3.9)) { l in
            let d = l.pen(0, -R * 2.0, k: R), br = 1 + sin(T * 1.9 + seed) * 0.018
            torso(d, kind, breathe: br)
            arm(d, kind, side: -1, ang: armL); arm(d, kind, side: 1, ang: armR)
            let hd = d.turned(0, 0.6, sin(T * 1.1 + seed) * 0.02)
            let h2 = Pen(g: hd.g, k: R)
            var hg = h2.g; hg.translateBy(x: 0, y: -0.6 * R)
            let hp = Pen(g: hg, k: R)
            ears(hp, kind, wiggle: wiggle)
            head(hp, kind, mood: mood, look: look, blink: blink(T, seed))
        }
    }
}
