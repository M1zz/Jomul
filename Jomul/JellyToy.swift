import SwiftUI

/// 말랑이 한 마리의 생김새. 모양·색·눈·입·무늬·장식을 따로따로 뽑아 섞는다.
struct JellyLook {
    var shape = 0, tint = 0, eyes = 0, mouth = 0, pattern = 0, deco = 0
    var cheeks = false

    static let tints: [UInt32] = [0xd0694f, 0xdba63f, 0x5fa8dc, 0x8fae7e, 0xa08bb8, 0xe59a86, 0x8ec3b0, 0xe8a76f, 0xd58aa6, 0x6f8fb8]

    static func random() -> JellyLook {
        var l = JellyLook()
        l.shape = Int.random(in: 0..<shapes.count)
        l.tint = Int.random(in: 0..<tints.count)
        l.eyes = Int.random(in: 0..<5)
        l.mouth = Int.random(in: 0..<5)
        l.pattern = Double.random(in: 0...1) < 0.45 ? 0 : Int.random(in: 1...4)
        // 귀나 뾰족한 끝이 있는 모양에는 머리 장식을 얹지 않는다
        l.deco = shapes[l.shape].top == nil || Double.random(in: 0...1) < 0.45 ? 0 : Int.random(in: 1...4)
        l.cheeks = Bool.random()
        return l
    }

    /// 반지름 1짜리 몸. 바닥은 y = 1 근처, face는 얼굴 중심 높이, top은 장식을 얹는 꼭대기(없으면 nil)
    struct Shape { let path: Path; let face: Double; let top: Double? }

    static let shapes: [Shape] = {
        func curve(_ n: Int = 120, _ f: (Double) -> (Double, Double)) -> Path {
            var p = Path()
            for i in 0..<n {
                let q = f(Double(i) / Double(n) * TAU), pt = CGPoint(x: q.0, y: q.1)
                if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
            }
            p.closeSubpath()
            return p
        }
        func lobes(_ n: Double, _ base: Double, _ amp: Double, _ dy: Double) -> Path {
            curve { a in let r = base + amp * cos(n * (a + .pi / 2)); return (cos(a) * r, sin(a) * r + dy) }
        }
        func pt(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x, y: y) }
        var out: [Shape] = []
        // 0 동글이
        out.append(Shape(path: ellipsePath(0, 0, 1, 1), face: 0.08, top: -1))
        // 1 달걀
        out.append(Shape(path: curve { a in (0.86 * cos(a) * (1 + 0.14 * sin(a)), sin(a) * 1.04 - 0.04) }, face: 0.14, top: -1.08))
        // 2 찹쌀떡
        out.append(Shape(path: ellipsePath(0, 0.22, 1.1, 0.78), face: 0.22, top: -0.56))
        // 3 깍두기
        out.append(Shape(path: Path(roundedRect: CGRect(x: -0.88, y: -0.76, width: 1.76, height: 1.76), cornerRadius: 0.44, style: .continuous), face: 0.1, top: -0.76))
        // 4 물방울
        var drop = Path()
        drop.move(to: pt(0, -1.3))
        drop.addCurve(to: pt(0.92, 0.1), control1: pt(0.25, -0.9), control2: pt(0.92, -0.45))
        drop.addCurve(to: pt(0, 1), control1: pt(0.92, 0.6), control2: pt(0.5, 1))
        drop.addCurve(to: pt(-0.92, 0.1), control1: pt(-0.5, 1), control2: pt(-0.92, 0.6))
        drop.addCurve(to: pt(0, -1.3), control1: pt(-0.92, -0.45), control2: pt(-0.25, -0.9))
        out.append(Shape(path: drop, face: 0.22, top: nil))
        // 5 별
        out.append(Shape(path: lobes(5, 0.9, 0.17, 0.13), face: 0.16, top: nil))
        // 6 꽃
        out.append(Shape(path: lobes(6, 0.88, 0.13, 0.12), face: 0.12, top: nil))
        // 7 하트
        var heart = Path()
        heart.move(to: pt(0, 1))
        heart.addCurve(to: pt(-1, -0.25), control1: pt(-0.55, 0.62), control2: pt(-1, 0.2))
        heart.addCurve(to: pt(0, -0.5), control1: pt(-1, -0.95), control2: pt(-0.2, -0.95))
        heart.addCurve(to: pt(1, -0.25), control1: pt(0.2, -0.95), control2: pt(1, -0.95))
        heart.addCurve(to: pt(0, 1), control1: pt(1, 0.2), control2: pt(0.55, 0.62))
        out.append(Shape(path: heart, face: -0.02, top: nil))
        // 8 고양이
        var cat = ellipsePath(0, 0.08, 1, 0.92)
        for s in [-1.0, 1.0] {
            cat.move(to: pt(s * 0.9, -0.3)); cat.addQuadCurve(to: pt(s * 0.72, -1.16), control: pt(s * 0.92, -0.9))
            cat.addQuadCurve(to: pt(s * 0.12, -0.8), control: pt(s * 0.4, -1.05)); cat.closeSubpath()
        }
        out.append(Shape(path: cat, face: 0.14, top: nil))
        // 9 곰
        var bear = ellipsePath(0, 0.08, 1, 0.92)
        for s in [-1.0, 1.0] { bear.addPath(ellipsePath(s * 0.68, -0.7, 0.36, 0.36)) }
        out.append(Shape(path: bear, face: 0.14, top: nil))
        // 10 토끼
        var bunny = ellipsePath(0, 0.14, 0.96, 0.86)
        for s in [-1.0, 1.0] { bunny.addPath(ellipsePath(s * 0.4, -1.0, 0.21, 0.6, s * 0.16)) }
        out.append(Shape(path: bunny, face: 0.18, top: nil))
        // 11 주먹밥
        out.append(Shape(path: lobes(3, 0.88, 0.13, 0.26), face: 0.3, top: -0.78))
        // 12 꼬마 유령
        var ghost = Path()
        ghost.move(to: pt(-0.9, 0.2))
        ghost.addCurve(to: pt(0, -1), control1: pt(-0.9, -0.6), control2: pt(-0.5, -1))
        ghost.addCurve(to: pt(0.9, 0.2), control1: pt(0.5, -1), control2: pt(0.9, -0.6))
        ghost.addLine(to: pt(0.9, 0.82))
        ghost.addQuadCurve(to: pt(0.3, 0.82), control: pt(0.6, 1.2))
        ghost.addQuadCurve(to: pt(-0.3, 0.82), control: pt(0, 1.2))
        ghost.addQuadCurve(to: pt(-0.9, 0.82), control: pt(-0.6, 1.2))
        ghost.closeSubpath()
        out.append(Shape(path: ghost, face: -0.08, top: -1))
        return out
    }()
}

/// hex 색을 흰색(+) 또는 검정(−) 쪽으로 섞는다
func shade(_ hex: UInt32, _ t: Double) -> Color {
    func ch(_ v: UInt32) -> Double {
        let c = Double(v & 0xff) / 255
        return t >= 0 ? c + (1 - c) * t : c * (1 + t)
    }
    return Color(.sRGB, red: ch(hex >> 16), green: ch(hex >> 8), blue: ch(hex), opacity: 1)
}

/// 1. 말랑 젤리 — 누르고, 끌고, 던진다. 올 때마다 다른 말랑이들이 떨어진다.
final class JellyModel: ObservableObject, ToyModel {
    struct Blob {
        var look: JellyLook
        let k: Double, f: Double
        var x = 0.0, y = 0.0, vx = 0.0, vy = 0.0, r = 40.0
        // 눌린 모양은 화살표 하나(길이 = 눌린 정도, 방향 = 눌린 축의 두 배 각)로 둔다.
        // 여러 번 부딪혀도 축이 한순간에 바뀌지 않고 부드럽게 섞인다.
        var qx = 0.0, qy = 0.0, qvx = 0.0, qvy = 0.0
        var lx = 0.0, ly = 0.0   // 그릴 때 쓰는 느긋한 빠르기(늘어남·눈길이 떨리지 않게)
        var blink = Double.random(in: 1...4), last = 0.0
        var grab: CGPoint?
    }
    private struct Puff { var x: Double, y: Double, r: Double, t = 0.0, c: Color }

    private var blobs: [Blob] = []
    private var puffs: [Puff] = []
    private var grabs: [Int: Int] = [:]
    private var W = 0.0, H = 0.0, floor = 0.0, u = 40.0
    private var fresh = true          // 새 말랑이들을 뿌려야 한다
    private var spin = 0.0            // 새로 뽑기 단추가 도는 각도
    private var lastDate: Date?
    private var rolls = Rolls()   // 화면이 돌면 말랑이들과 새로 뽑기 단추가 굴러서 제자리를 찾는다

    /// 다음에 그릴 때 말랑이들을 새로 뽑는다
    func shuffle() { fresh = true }

    private var dice: (x: Double, y: Double, r: Double) {
        let r = clamp((H - floor) * 0.36, 20, 30)
        return (W - r - 16, floor + (H - floor) / 2, r)
    }

    private func spawn() {
        for b in blobs { puffs.append(Puff(x: b.x, y: b.y, r: b.r, c: shade(JellyLook.tints[b.look.tint], 0.3))) }
        grabs = [:]
        let n = Int.random(in: 5...7)
        // 큰 것 하나, 작은 것 하나는 꼭 섞이게
        var sizes = (0..<n).map { _ in Double.random(in: 0.58...0.92) }
        sizes[0] = 1.02; sizes[1] = 0.5
        sizes.shuffle()
        var used = Set<Int>()
        blobs = sizes.enumerated().map { i, k in
            var look = JellyLook.random()
            // 같은 모양이 겹치지 않게 몇 번 다시 뽑는다
            for _ in 0..<6 where used.contains(look.shape) { look.shape = Int.random(in: 0..<JellyLook.shapes.count) }
            if JellyLook.shapes[look.shape].top == nil { look.deco = 0 }
            used.insert(look.shape)
            // 클수록 낮은 소리
            let note = clamp(Int(((1.05 - k) / 0.55 * 6).rounded()), 0, 6)
            var b = Blob(look: look, k: k, f: PENTA[note] * 0.75)
            b.r = u * k
            b.x = W * (Double(i) + 0.5) / Double(n) + Double.random(in: -10...10)
            b.y = -b.r - Double(i) * H * 0.09 - Double.random(in: 0...60)
            return b
        }
    }

    /// 화면 크기가 바뀌면(가로·세로 돌리기) 젤리 자리도 비율대로 옮긴다
    private func layout(_ size: CGSize) {
        let w = Double(size.width), h = Double(size.height)
        guard w > 0, h > 0, w != W || h != H else { return }
        let pW = W, pH = H, pFloor = floor
        W = w; H = h; floor = H * 0.88
        u = clamp(min(W, H) * 0.15, 34, 84)
        for i in blobs.indices {
            let r = u * blobs[i].k
            blobs[i].r = r
            guard pW > 0 else { continue }
            blobs[i].x = clamp(blobs[i].x * W / pW, r, max(r, W - r))
            blobs[i].y = min(floor - (pFloor - blobs[i].y) * H / pH, floor - r)
        }
    }

    func tick(_ date: Date, _ size: CGSize) {
        layout(size)
        let dt = min(lastDate.map { date.timeIntervalSince($0) } ?? 1 / 60, 1 / 30)
        lastDate = date
        let d = dice
        rolls.track(size, dt, blobs.map { CGPoint(x: $0.x, y: $0.y) } + [CGPoint(x: d.x, y: d.y)], r: u * 0.7)
        guard dt > 0, W > 0 else { return }
        if fresh { fresh = false; spawn() }
        step(dt * 0.5); step(dt * 0.5)
        spin *= pow(0.02, dt)
        for i in puffs.indices { puffs[i].t += dt }
        puffs.removeAll { $0.t > 0.4 }
    }

    private func hit(_ b: inout Blob, _ impact: Double, _ ang: Double) {
        push(&b, clamp(impact / 220, 0, 3.2), ang)
        let now = CACurrentMediaTime() * 1000
        if impact > 150, now - b.last > 90 {
            b.last = now
            S.boing(b.f, clamp(impact / 1500, 0.12, 1))
            if impact > 600 { Haptic.buzz(6) }
        }
    }

    /// ang 쪽으로 눌리게 민다
    private func push(_ b: inout Blob, _ k: Double, _ ang: Double) {
        b.qvx += cos(ang * 2) * k; b.qvy += sin(ang * 2) * k
    }

    private func step(_ dt: Double) {
        for i in blobs.indices {
            var b = blobs[i]
            if let g = b.grab {
                b.vx = clamp((Double(g.x) - b.x) * 22, -4200, 4200)
                b.vy = clamp((Double(g.y) - b.y) * 22, -4200, 4200)
            } else {
                b.vy += 2000 * dt
                b.vx *= pow(0.6, dt)
            }
            b.x += b.vx * dt; b.y += b.vy * dt
            if b.y + b.r > floor {
                b.y = floor - b.r
                if b.vy > 0 {
                    let im = b.vy
                    b.vy = im < 90 ? 0 : -im * 0.52
                    b.vx *= 0.9
                    if b.grab == nil { hit(&b, im, .pi / 2) }
                }
            }
            // 위에서 떨어져 들어오는 동안은 천장에 막히지 않는다
            if b.y - b.r < 0, b.vy < 0 { b.y = b.r; hit(&b, -b.vy, .pi / 2); b.vy *= -0.5 }
            if b.x - b.r < 0 { b.x = b.r; if b.vx < 0 { hit(&b, -b.vx, 0); b.vx *= -0.6 } }
            if b.x + b.r > W { b.x = W - b.r; if b.vx > 0 { hit(&b, b.vx, 0); b.vx *= -0.6 } }
            // 푸딩처럼: 천천히 출렁이고 두어 번 만에 가라앉는다
            b.qvx += (-150 * b.qx - 9 * b.qvx) * dt; b.qvy += (-150 * b.qy - 9 * b.qvy) * dt
            b.qx += b.qvx * dt; b.qy += b.qvy * dt
            let q = hypot(b.qx, b.qy)
            if q > 0.3 { b.qx *= 0.3 / q; b.qy *= 0.3 / q }
            let ease = 1 - pow(0.0005, dt)
            b.lx += (b.vx - b.lx) * ease; b.ly += (b.vy - b.ly) * ease
            b.blink -= dt
            if b.blink < -0.13 { b.blink = Double.random(in: 1.5...5) }
            blobs[i] = b
        }
        guard blobs.count > 1 else { return }
        for i in blobs.indices {
            for j in (i + 1)..<blobs.count {
                var a = blobs[i], b = blobs[j]
                let dx = b.x - a.x, dy = b.y - a.y
                let d = max(hypot(dx, dy), 0.01), o = a.r + b.r - d
                if o <= 0 { continue }
                let nx = dx / d, ny = dy / d
                let wa = a.grab != nil ? 0 : (b.grab != nil ? 1 : 0.5)
                a.x -= nx * o * wa; a.y -= ny * o * wa
                b.x += nx * o * (1 - wa); b.y += ny * o * (1 - wa)
                let rel = (b.vx - a.vx) * nx + (b.vy - a.vy) * ny
                if rel < 0 {
                    let imp = -rel * 0.8, ang = atan2(ny, nx)
                    if a.grab == nil { let m = b.grab != nil ? 1.6 : 1; a.vx -= nx * imp * m; a.vy -= ny * imp * m }
                    if b.grab == nil { let m = a.grab != nil ? 1.6 : 1; b.vx += nx * imp * m; b.vy += ny * imp * m }
                    if -rel > 160 { hit(&a, -rel * 0.7, ang); hit(&b, -rel * 0.5, ang) }
                }
                blobs[i] = a; blobs[j] = b
            }
        }
    }

    // MARK: 그리기

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        for (i, b) in blobs.enumerated() where b.y > -b.r {
            let h = clamp(1 - (floor - b.y - b.r) / (H * 0.6), 0.15, 1), ctx = b.grab == nil ? rolls.on(ctx, i) : ctx
            ctx.fill(ellipsePath(b.x, floor + 2, b.r * (0.6 + 0.4 * h), b.r * 0.16 * h + 2),
                     with: .color(Color(.sRGB, red: 90 / 255, green: 60 / 255, blue: 20 / 255, opacity: 0.22 * h)))
        }
        for (i, b) in blobs.enumerated() { drawBlob(b.grab == nil ? rolls.on(ctx, i) : ctx, b) }   // 손에 든 것은 손가락 아래에
        for p in puffs {
            let k = p.t / 0.4
            ctx.stroke(ellipsePath(p.x, p.y, p.r * (0.7 + k * 0.7), p.r * (0.7 + k * 0.7)), with: .color(p.c.opacity(1 - k)), lineWidth: 5 * (1 - k) + 1)
        }
        // 새로 뽑기 단추: 반짝이가 박힌 나무 단추
        let d = dice, btn = rolls.on(ctx, blobs.count)
        btn.fill(ellipsePath(d.x, d.y + 4, d.r, d.r), with: .color(Color(hex: 0x8a6238)))
        btn.fill(ellipsePath(d.x, d.y, d.r, d.r), with: .color(.maple))
        btn.stroke(ellipsePath(d.x, d.y, d.r - 1, d.r - 1), with: .color(.white.opacity(0.5)), lineWidth: 1.5)
        var g = btn
        g.translateBy(x: d.x, y: d.y); g.rotate(by: .radians(spin))
        for (dx, dy, k, c) in [(-0.22, 0.12, 0.42, Color.coral), (0.3, -0.26, 0.26, Color.mustard), (0.32, 0.34, 0.18, Color.sky)] {
            var star = Path()
            for i in 0..<8 {
                let a = Double(i) * .pi / 4, rr = d.r * k * (i % 2 == 0 ? 1 : 0.38)
                let pt = CGPoint(x: d.r * dx + cos(a) * rr, y: d.r * dy + sin(a) * rr)
                if i == 0 { star.move(to: pt) } else { star.addLine(to: pt) }
            }
            star.closeSubpath()
            g.fill(star, with: .color(c))
        }
    }

    private func drawBlob(_ ctx: GraphicsContext, _ b: Blob) {
        let r = b.r, sp = hypot(b.lx, b.ly), st = clamp(sp / 7000, 0, 0.16), va = atan2(b.ly, b.lx)
        let s = hypot(b.qx, b.qy), wa = atan2(b.qy, b.qx) / 2
        let look = b.look, shape = JellyLook.shapes[look.shape], hex = JellyLook.tints[look.tint]
        let ink = Color.ink, dark = shade(hex, -0.22)
        var g = ctx
        g.translateBy(x: b.x, y: b.y)
        g.rotate(by: .radians(wa)); g.scaleBy(x: 1 - s, y: 1 + s); g.rotate(by: .radians(-wa))
        if st > 0.01 { g.rotate(by: .radians(va)); g.scaleBy(x: 1 + st, y: 1 - st * 0.7); g.rotate(by: .radians(-va)) }
        g.scaleBy(x: r, y: r)   // 여기부터는 반지름 1짜리 눈금

        // 머리 장식(몸 뒤에 꽂히는 것 먼저)
        if let top = shape.top {
            switch look.deco {
            case 1:   // 새싹
                var stem = Path(); stem.move(to: CGPoint(x: 0, y: top + 0.08)); stem.addLine(to: CGPoint(x: 0, y: top - 0.24))
                g.stroke(stem, with: .color(Color(hex: 0x4fa873)), style: StrokeStyle(lineWidth: 0.07, lineCap: .round))
                g.fill(ellipsePath(-0.17, top - 0.3, 0.2, 0.1, 0.5), with: .color(Color(hex: 0x5fbf7a)))
                g.fill(ellipsePath(0.17, top - 0.3, 0.2, 0.1, -0.5), with: .color(Color(hex: 0x8fbd76)))
            case 2:   // 더듬이
                let sway = clamp(b.lx / 2500, -0.3, 0.3) + b.qx
                for s in [-1.0, 1.0] {
                    var a = Path(); a.move(to: CGPoint(x: s * 0.18, y: top + 0.08))
                    let tip = CGPoint(x: s * 0.34 - sway * 0.3, y: top - 0.34)
                    a.addQuadCurve(to: tip, control: CGPoint(x: s * 0.2, y: top - 0.2))
                    g.stroke(a, with: .color(dark), style: StrokeStyle(lineWidth: 0.05, lineCap: .round))
                    g.fill(ellipsePath(tip.x, tip.y, 0.09, 0.09), with: .color(.mustard))
                }
            default: break
            }
        }

        var body = g
        body.opacity = 0.95
        body.fill(shape.path, with: .radialGradient(
            Gradient(stops: [.init(color: shade(hex, 0.45), location: 0), .init(color: shade(hex, 0), location: 0.5), .init(color: dark, location: 1)]),
            center: CGPoint(x: -0.3, y: -0.38), startRadius: 0.08, endRadius: 1.5))

        // 몸 안쪽: 무늬와 빛
        var d = g
        d.clip(to: shape.path)
        switch look.pattern {
        case 1:   // 점박이
            for (x, y, q) in [(0.55, -0.35, 0.16), (-0.6, 0.45, 0.2), (0.35, 0.62, 0.13), (-0.1, -0.7, 0.12), (0.8, 0.25, 0.1)] {
                d.fill(ellipsePath(x, y, q, q), with: .color(dark.opacity(0.4)))
            }
        case 2:   // 줄무늬
            for y in [-0.62, -0.1, 0.5] { d.fill(Path(CGRect(x: -1.4, y: y, width: 2.8, height: 0.2)), with: .color(.white.opacity(0.22))) }
        case 3:   // 뿌린 알갱이
            let cs: [Color] = [.cream, .mustard, .coral, .sky]
            for (i, q) in [(0.5, -0.5), (-0.55, -0.3), (0.7, 0.2), (-0.7, 0.4), (0.2, 0.7), (-0.25, -0.75), (0.45, 0.55), (-0.4, 0.72), (0.05, -0.45)].enumerated() {
                d.fill(Path(roundedRect: CGRect(x: -0.07, y: -0.025, width: 0.14, height: 0.05), cornerRadius: 0.025)
                    .applying(CGAffineTransform(translationX: q.0, y: q.1).rotated(by: Double(i) * 1.3)), with: .color(cs[i % 4].opacity(0.85)))
            }
        case 4:   // 뽀얀 배
            d.fill(ellipsePath(0, shape.face + 0.62, 0.62, 0.5), with: .color(.white.opacity(0.3)))
        default: break
        }
        var rim = Path()
        rim.addArc(center: CGPoint(x: 0, y: 0.05), radius: 0.9, startAngle: .radians(.pi * 0.15), endAngle: .radians(.pi * 0.85), clockwise: false)
        d.stroke(rim, with: .color(.white.opacity(0.3)), lineWidth: 0.05)
        d.fill(ellipsePath(-0.36, -0.46, 0.27, 0.14, -0.55), with: .color(.white.opacity(0.5)))
        d.fill(ellipsePath(-0.62, -0.14, 0.06, 0.06), with: .color(.white.opacity(0.5)))

        // 얼굴: 움직이는 쪽을 쳐다본다
        let ex = clamp(b.lx / 900, -1, 1) * 0.08, ey = clamp(b.ly / 900, -1, 1) * 0.06 + shape.face
        let shut = b.blink < 0
        let gap = look.eyes == 3 ? 0.4 : 0.28
        func arcEye(_ x: Double, up: Bool) {
            var a = Path()
            a.addArc(center: CGPoint(x: x, y: ey + (up ? 0.05 : -0.03)), radius: 0.1, startAngle: .radians(up ? .pi : 0), endAngle: .radians(up ? TAU : .pi), clockwise: false)
            g.stroke(a, with: .color(ink), style: StrokeStyle(lineWidth: 0.05, lineCap: .round))
        }
        for sx in [-1.0, 1.0] {
            let x = sx * gap + ex
            if shut { g.fill(ellipsePath(x, ey, 0.09, 0.02), with: .color(ink)); continue }
            switch look.eyes {
            case 1:   // 왕눈이
                g.fill(ellipsePath(x, ey, 0.14, 0.16), with: .color(ink))
                g.fill(ellipsePath(x - 0.045, ey - 0.06, 0.05, 0.05), with: .color(.white))
                g.fill(ellipsePath(x + 0.05, ey + 0.06, 0.025, 0.025), with: .color(.white.opacity(0.8)))
            case 2:   // 웃는 눈
                arcEye(x, up: true)
            case 3:   // 콩알 눈
                g.fill(ellipsePath(x, ey, 0.06, 0.07), with: .color(ink))
            case 4 where sx < 0:   // 윙크
                arcEye(x, up: true)
            default:
                g.fill(ellipsePath(x, ey, 0.085, 0.11), with: .color(ink))
                g.fill(ellipsePath(x - 0.03, ey - 0.04, 0.03, 0.03), with: .color(.white))
            }
        }
        if look.cheeks {
            for sx in [-1.0, 1.0] { g.fill(ellipsePath(sx * (gap + 0.2) + ex, ey + 0.17, 0.11, 0.07), with: .color(Color(hex: 0xd0694f, opacity: 0.4))) }
        }
        let my = ey + 0.2
        let line = StrokeStyle(lineWidth: 0.045, lineCap: .round)
        switch look.mouth {
        case 1:   // 오
            g.fill(ellipsePath(ex, my + 0.03, 0.065, shut ? 0.03 : 0.085), with: .color(Color(hex: 0x8a3c2c)))
        case 2:   // 고양이 입
            for sx in [-1.0, 1.0] {
                var m = Path()
                m.addArc(center: CGPoint(x: ex + sx * 0.07, y: my - 0.02), radius: 0.07, startAngle: .radians(.pi * 0.05), endAngle: .radians(.pi * 0.95), clockwise: false)
                g.stroke(m, with: .color(ink), style: line)
            }
        case 3:   // 메롱
            var m = Path()
            m.addArc(center: CGPoint(x: ex, y: my - 0.06), radius: 0.11, startAngle: .radians(.pi * 0.12), endAngle: .radians(.pi * 0.88), clockwise: false)
            g.fill(ellipsePath(ex + 0.02, my + 0.07, 0.055, 0.07), with: .color(Color(hex: 0xe9867a)))
            g.stroke(m, with: .color(ink), style: line)
        case 4:   // 꾹 다문 입
            var m = Path(); m.move(to: CGPoint(x: ex - 0.06, y: my)); m.addLine(to: CGPoint(x: ex + 0.06, y: my))
            g.stroke(m, with: .color(ink), style: line)
        default:
            var m = Path()
            m.addArc(center: CGPoint(x: ex, y: my - 0.06), radius: 0.1, startAngle: .radians(.pi * 0.15), endAngle: .radians(.pi * 0.85), clockwise: false)
            g.stroke(m, with: .color(ink), style: line)
        }

        // 몸 앞에 얹는 장식
        if let top = shape.top {
            switch look.deco {
            case 3:   // 리본
                let c = CGPoint(x: 0.42, y: top + 0.2)
                for s in [-1.0, 1.0] {
                    var w = Path()
                    w.move(to: c); w.addLine(to: CGPoint(x: c.x + s * 0.3, y: c.y - 0.18)); w.addLine(to: CGPoint(x: c.x + s * 0.3, y: c.y + 0.18)); w.closeSubpath()
                    g.fill(w, with: .color(Color(hex: 0xfbf3df)))
                }
                g.fill(ellipsePath(c.x, c.y, 0.09, 0.09), with: .color(.mustard))
            case 4:   // 작은 꽃
                let c = CGPoint(x: -0.4, y: top + 0.22)
                for k in 0..<5 {
                    let a = Double(k) / 5 * TAU
                    g.fill(ellipsePath(c.x + cos(a) * 0.12, c.y + sin(a) * 0.12, 0.09, 0.09), with: .color(Color(hex: 0xfbf3df)))
                }
                g.fill(ellipsePath(c.x, c.y, 0.07, 0.07), with: .color(.mustard))
            default: break
            }
        }
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        let x = Double(p.x), y = Double(p.y)
        switch phase {
        case .began:
            let d = dice
            if hypot(x - d.x, y - d.y) < d.r * 1.5 {
                fresh = true; spin = 3
                S.pop(); S.glass(PENTA[Int.random(in: 4...7)] * 2, 0.5); Haptic.buzz(8)
                return
            }
            var target: Int?
            for i in blobs.indices where blobs[i].grab == nil && hypot(x - blobs[i].x, y - blobs[i].y) < blobs[i].r * 1.15 { target = i }
            if let t = target {
                blobs[t].grab = p
                grabs[id] = t
                push(&blobs[t], 2.2, atan2(y - blobs[t].y, x - blobs[t].x))
                S.squish(0.8); Haptic.buzz(8)
            } else {
                // 바닥을 쿵: 가까운 젤리가 폴짝
                S.thock()
                let reach = W * 0.45
                for i in blobs.indices where blobs[i].grab == nil {
                    let d = hypot(x - blobs[i].x, y - blobs[i].y)
                    if d < reach {
                        blobs[i].vy -= 900 * (1 - d / reach) + 200
                        blobs[i].vx += (blobs[i].x - x) * 1.5
                    }
                }
            }
        case .moved:
            if let i = grabs[id], i < blobs.count { blobs[i].grab = p }
        case .ended:
            if let i = grabs.removeValue(forKey: id), i < blobs.count {
                blobs[i].grab = nil
                push(&blobs[i], 1.6, .pi / 2)
                S.boing(blobs[i].f * 1.2, 0.5)
            }
        }
    }
}

struct JellyToy: View {
    let model: JellyModel

    var body: some View {
        ToyCanvas(model: model)
            .background(Backdrop(plank: 0.22))   // 리넨 벽 + 너도밤나무 선반
            .accessibilityElement()
            .accessibilityLabel("말랑 젤리. 누르고, 끌고, 던져 보세요.")
    }
}
