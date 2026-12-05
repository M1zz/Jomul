import SwiftUI

/// 팽이 — 놀이방 마루에 놓인 나무 쟁반 위 팽이 셋(아이패드는 다섯). 비스듬히 내려다본 모습이라 팽이는 꼭지를 딛고 서 있다.
/// 팽이를 휙 쓸고 지나가면 돈다. 빨리 쓸수록 오래 돈다.
/// 도는 동안 색 조각이 고리로 번지고 웅 소리가 나며(빠를수록 높다), 돌아다니다 서로 부딪힌다.
/// 느려지면 비틀거리다 쓰러진다. 도는 팽이를 톡 누르면 멈춘다. 셋이 함께 돌면 환호.
final class TopPlay: ToyModel {
    private struct Top {
        var x = 0.0, y = 0.0, vx = 0.0, vy = 0.0
        var w = 0.0, a = 0.0                     // 도는 빠르기(rad/s)와 각도
        var tilt = 1.0, dir = 0.0                // 기운 정도(1이면 누움)와 기운 쪽
        var phi = 0.0, hum = 0.0, bump = 9.0
        var colors: [QaPaint]
    }
    private struct Finger { var last: CGPoint, at: Double, start: CGPoint, vx = 0.0, vy = 0.0, on = -1, path = 0.0, inside: Set<Int> = [] }
    private var clock = Clock(), sparks = Sparks()
    private var W = 0.0, H = 0.0
    private var pad: Bool { Qa.pad(W, H) }
    private var u: Double { pad ? 480 : min(W, H) }
    private var R: Double { pad ? 62 : u * 0.14 }
    private var gaze: CGPoint?, gazeT = 9.0, idle = 0.0
    private var tops: [Top] = []
    private var fingers: [Int: Finger] = [:]
    private var allSpun = false
    private var tray: CGRect {
        if pad { let w = min(W * 0.82, 860), h = min(H * 0.6, 720); return CGRect(x: W / 2 - w / 2, y: H * 0.56 - h / 2, width: w, height: h) }
        return W > H ? CGRect(x: W * 0.05, y: H * 0.2, width: W * 0.9, height: H * 0.73) : CGRect(x: W * 0.05, y: H * 0.17, width: W * 0.9, height: H * 0.78)
    }
    private var box: CGRect { CGRect(x: tray.minX + R + 8, y: tray.minY + R * 0.55, width: tray.width - R * 2 - 16, height: tray.height - R * 0.55 - R * 0.5 - 8) }
    private func mid(_ t: Top) -> CGPoint { CGPoint(x: t.x, y: t.y - R * 0.85) }      // 눈에 보이는 팽이의 가운데

    func tick(_ date: Date, _ size: CGSize) {
        let fresh = W == 0
        W = size.width; H = size.height
        let dt = clock.step(date); sparks.tick(dt)
        if fresh {
            let sets: [[QaPaint]] = [[.coral, .mustard, .cream], [.sky, .sage, .cream], [.plum, .mustard, .coral], [.sage, .cream, .coral], [.mustard, .sky, .plum]]
            let at = pad ? [(0.16, 0.3), (0.5, 0.2), (0.84, 0.32), (0.3, 0.8), (0.72, 0.78)] : [(0.2, 0.28), (0.5, 0.74), (0.8, 0.3)]
            tops = at.indices.map { Top(x: box.minX + box.width * at[$0].0, y: box.minY + box.height * at[$0].1, dir: [-1.2, 0.9, 1.2, -0.9, 1.0][$0], colors: sets[$0]) }
            if Qa.demo == 1 { tops[0].w = 40; tops[1].w = 6; tops[1].tilt = 0.3 }                 // (확인용) 하나는 쌩쌩, 하나는 비틀
            if Qa.demo == 2 { for i in tops.indices { tops[i].w = 42; tops[i].tilt = 0 } }
        }
        gazeT += dt; idle += dt
        if tops.contains(where: { $0.w > 0 }) || !fingers.isEmpty { idle = 0 }
        for i in tops.indices {
            var t = tops[i]; t.bump += dt
            if t.w > 0 {
                if Qa.demo == 0 { t.w = max(0, t.w - (1.5 + 0.12 * t.w) * dt) }; t.a += t.w * dt
                t.phi += Double.random(in: -3...3) * dt + 0.6 * dt; t.dir += 5 * dt
                let push = 60 * min(1, t.w / 20) + (t.w < 10 ? 50 : 0)                  // 돌아다닌다(비틀거릴 땐 더)
                t.vx += cos(t.phi) * push * dt; t.vy += sin(t.phi) * push * dt
                t.hum -= dt
                if t.hum <= 0 { t.hum = 0.32; S.glass(120 + t.w * 7 + Double(i) * 18, 0.1 + min(0.16, t.w / 300)) }
                if t.w == 0 { S.knock(.wood, 0.6); Haptic.buzz(5); t.bump = 0 }        // 툭 쓰러짐
            }
            let lean = t.w >= 10 ? 0 : t.w > 0 ? (1 - t.w / 10) * 0.5 : 1
            t.tilt += (lean - t.tilt) * min(1, dt * 8)
            let drag = t.w > 0 ? 1.0 : 4.0
            t.vx *= max(0, 1 - drag * dt); t.vy *= max(0, 1 - drag * dt)
            t.x += t.vx * dt; t.y += t.vy * dt
            let sp = hypot(t.vx, t.vy)
            if t.x < box.minX || t.x > box.maxX { t.vx = -t.vx * 0.8; t.x = clamp(t.x, box.minX, box.maxX); if sp > 40 { S.knock(.wood, sp / 400) } }
            if t.y < box.minY || t.y > box.maxY { t.vy = -t.vy * 0.8; t.y = clamp(t.y, box.minY, box.maxY); if sp > 40 { S.knock(.wood, sp / 400) } }
            tops[i] = t
        }
        for i in 0..<tops.count {                                                    // 서로 부딪히면 튕기고 딱
            for j in (i + 1)..<tops.count {
                let dx = tops[j].x - tops[i].x, dy = tops[j].y - tops[i].y, d = max(0.01, hypot(dx, dy))
                guard d < R * 1.8 else { continue }
                let nx = dx / d, ny = dy / d, over = (R * 1.8 - d) / 2
                tops[i].x -= nx * over; tops[i].y -= ny * over; tops[j].x += nx * over; tops[j].y += ny * over
                let rel = (tops[j].vx - tops[i].vx) * nx + (tops[j].vy - tops[i].vy) * ny
                guard rel < 0 else { continue }
                let kick = -rel + (tops[i].w + tops[j].w) * 2.5
                tops[i].vx -= nx * kick * 0.5; tops[i].vy -= ny * kick * 0.5; tops[j].vx += nx * kick * 0.5; tops[j].vy += ny * kick * 0.5
                tops[i].w *= 0.92; tops[j].w *= 0.92
                if kick > 25 {
                    S.wood(PENTA[3 + i + j], clamp(kick / 250, 0.2, 0.8)); Haptic.buzz(5)
                    sparks.burst(tops[i].x + nx * R * 0.9, tops[i].y + ny * R * 0.9 - R * 0.7, n: 5, speed: 120)
                }
            }
        }
        let spun = !tops.contains { $0.w < 10 }
        if spun, !allSpun { Cheer.win(&sparks, W / 2, H / 2) }
        if spun { allSpun = true } else if !tops.contains(where: { $0.w > 0 }) { allSpun = false }
    }

    /// 꼭지를 딛고 선 나무 팽이: 뾰족한 몸통, 색 조각이 도는 윗면, 손잡이. 느려지면 비틀거리고 멈추면 옆으로 눕는다.
    private func top(_ ctx: GraphicsContext, _ t: Top, _ i: Int) {
        let T = clock.T
        let hop = t.bump < 0.3 ? sin(t.bump / 0.3 * .pi) * R * 0.22 : 0
        let side = sin(t.dir) >= 0 ? 1.0 : -1.0, fall = clamp((t.tilt - 0.5) * 2, 0, 1)
        let sway = sin(t.dir) * (1 - fall) + side * fall
        let lean = (t.tilt <= 0.5 ? t.tilt * 1.2 : 0.6 + (t.tilt - 0.5) * 0.92) * sway + (t.w == 0 ? sin(T * 1.6 + Double(i) * 2) * 0.03 : 0)       // 누운 팽이도 살짝 까딱인다
        let fast = clamp((t.w - 8) / 10, 0, 1)
        Qa.contact(ctx, t.x + sin(lean) * R * 0.8, t.y + R * 0.06, R * (0.62 + 0.3 * abs(sin(lean))) * (1 - hop / R * 0.5), 0.26, flat: 0.3)
        if t.w > 16 {                                                    // 쌩쌩 돌 때 발밑에 번지는 바람
            for k in 0..<2 {
                var arc = Path()
                let a0 = t.a * 0.31 + Double(k) * .pi
                arc.addArc(center: .zero, radius: 1, startAngle: .radians(a0), endAngle: .radians(a0 + 1.3), clockwise: false)
                ctx.stroke(arc.applying(CGAffineTransform(translationX: t.x, y: t.y + R * 0.04).scaledBy(x: R * 1.05, y: R * 0.34)), with: .color(.white.opacity(0.5 * fast)), style: StrokeStyle(lineWidth: 3, lineCap: .round))
            }
        }
        var g = ctx
        g.translateBy(x: t.x, y: t.y - hop); g.rotate(by: .radians(lean))
        let bob = t.w > 0 ? sin(t.a * 0.5) * fast * 1.2 : 0
        g.translateBy(x: bob, y: 0)
        let eq = -R * 0.86, ry = R * 0.36, c0 = t.colors[0]
        Qa.lifted(g, 0.05) { l in
            // 손잡이
            Qa.wood(l, Qa.rr(-R * 0.13, eq - R * 0.92, R * 0.26, R * 0.9, R * 0.1), Qa.beech, vertical: true, grain: 0)
            Qa.ball(l, 0, eq - R * 0.98, R * 0.24, t.colors[1])
            // 몸통(아래로 뾰족)
            var cone = Path()
            cone.move(to: CGPoint(x: -R, y: eq))
            cone.addCurve(to: CGPoint(x: 0, y: 0), control1: CGPoint(x: -R * 0.95, y: eq + R * 0.55), control2: CGPoint(x: -R * 0.2, y: -R * 0.12))
            cone.addCurve(to: CGPoint(x: R, y: eq), control1: CGPoint(x: R * 0.2, y: -R * 0.12), control2: CGPoint(x: R * 0.95, y: eq + R * 0.55))
            cone.closeSubpath()
            l.fill(cone, with: .linearGradient(Gradient(colors: [c0.c, c0.lo, c0.deep]), startPoint: CGPoint(x: 0, y: eq), endPoint: CGPoint(x: 0, y: 0)))
            var cc = l
            cc.clip(to: cone)
            cc.fill(ellipsePath(0, eq + R * 0.5, R * 1.2, R * 0.2), with: .color(Color.cream.opacity(0.85)))                 // 크림색 띠
            cc.fill(ellipsePath(-R * 0.5, eq + R * 0.3, R * 0.16, R * 0.3, 0.5), with: .color(.white.opacity(0.22)))
            Qa.wood(l, ellipsePath(0, -R * 0.03, R * 0.09, R * 0.09), Qa.walnut, grain: 0)
            // 윗면: 색 조각 여섯, 빨리 돌면 고리로 번진다
            let disc = ellipsePath(0, eq, R, ry)
            l.fill(ellipsePath(0, eq + R * 0.05, R, ry), with: .color(c0.lo))
            var d = l
            d.clip(to: disc)
            d.translateBy(x: 0, y: eq); d.scaleBy(x: 1, y: ry / R)
            for k in 0..<6 {
                var p = Path()
                let a0 = t.a + Double(k) / 6 * TAU
                p.move(to: .zero); p.addArc(center: .zero, radius: R * 1.05, startAngle: .radians(a0), endAngle: .radians(a0 + TAU / 6 + 0.02), clockwise: false); p.closeSubpath()
                d.fill(p, with: .color(t.colors[k % 3].c))
            }
            if fast > 0 {
                for (k, f) in [1.05, 0.76, 0.48].enumerated() { d.fill(ellipsePath(0, 0, R * f, R * f), with: .color(t.colors[k].c.opacity(fast))) }
                for k in 0..<3 {
                    var arc = Path()
                    let a0 = t.a * 0.23 + Double(k) * 2.1, rr = R * (0.88 - Double(k) * 0.27)
                    arc.addArc(center: .zero, radius: rr, startAngle: .radians(a0), endAngle: .radians(a0 + 0.9), clockwise: false)
                    d.stroke(arc, with: .color(.white.opacity(0.55 * fast)), style: StrokeStyle(lineWidth: R * 0.07, lineCap: .round))
                }
            }
            l.fill(ellipsePath(0, eq, R * 0.2, ry * 0.2), with: .color(Qa.col(Qa.mix(Qa.beech, 0x6a3f1c, 0.2))))
        }
        // 얼굴(몸통 앞): 돌면 신나고, 비틀거리면 놀라고, 누우면 잠든다
        let mood = t.bump < 0.4 && t.w == 0 ? 1 : t.w >= 10 ? 2 : t.w > 0 ? 1 : idle > 5 ? 4 : 0
        let m = mid(t)
        var fg = ctx                                                    // 얼굴은 몸통을 따라가되 덜 기운다(누워도 알아볼 수 있게)
        let yL = eq + R * 0.42
        fg.translateBy(x: t.x + bob - yL * sin(lean), y: t.y - hop + yL * cos(lean)); fg.rotate(by: .radians(lean * 0.35))
        Qa.face(fg, 0, 0, k: R * 0.42, t: T, seed: Double(i) * 2.7, look: gazeT < 2 && t.w == 0 ? Qa.look(m.x, m.y, gaze) : .zero, mood: mood)
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        let T = clock.T, tr = tray, wallY = Double(tr.minY) - (pad ? 150 : min(H * 0.07, 60))
        // 놀이방 마루: 벽 아랫단과 소품, 긴 마루 널, 테두리가 도톰한 나무 쟁반
        Qa.wall(ctx, W, H, floorY: wallY, hex: 0xd9e8ef, pattern: 1, tint: 0xffffff, strength: 0.5)
        Qa.baseboard(ctx, W, floorY: wallY, h: 16)
        Qa.floorTop(ctx, W, H, top: wallY, hex: 0xdcb98a, plank: min(72, u * 0.17))
        if pad {
            Qa.basket(ctx, W * 0.1, wallY + 34, 64, t: T, toys: [.bear, .ball]); Qa.plant(ctx, W * 0.92, wallY + 34, 64, t: T, pot: 0xf2c078)
            Qa.blocks(ctx, W * 0.26, wallY + 30, 40); Qa.books(ctx, W * 0.7, wallY + 28, 54, [0xe8806a, 0xf5d36a, 0x8fbfe6, 0x8fd0bc])
            ctx.thing(.duck, W * 0.06, H * 0.95, k: 40, t: T, flip: true); ctx.thing(.robot, W * 0.95, H * 0.96, k: 44, t: T)
            Qa.sunPatch(ctx, W * 0.82, wallY + 20, 300, 340, skew: 0.5, 0.14)
        } else {
            Qa.basket(ctx, W * 0.1, wallY + 12, u * 0.085, t: T, toys: [.bear]); Qa.plant(ctx, W * 0.92, wallY + 12, u * 0.085, t: T, pot: 0xf2c078)
        }
        let rim = min(26, u * 0.055), rad = min(46, u * 0.1), x = Double(tr.minX), y = Double(tr.minY), w = Double(tr.width), h = Double(tr.height)
        ctx.fill(Qa.rr(x - rim - 4, y - rim + 10, w + rim * 2 + 8, h + rim * 2 + 8, rad + rim), with: .color(Qa.col(0x4a3020, 0.16)))
        Qa.wood(ctx, Qa.rr(x - rim, y - rim + rim * 0.5, w + rim * 2, h + rim * 2, rad + rim), Qa.mix(Qa.oak, 0x6a3f1c, 0.15), grain: 0)       // 앞턱(두께)
        Qa.wood(ctx, Qa.rr(x - rim, y - rim, w + rim * 2, h + rim * 2, rad + rim), Qa.beech, seed: 2)
        ctx.fill(Qa.rr(x, y, w, h, rad), with: .color(Qa.col(0xf3e2c0)))
        var inner = ctx
        inner.clip(to: Qa.rr(x, y, w, h, rad))
        inner.fill(Qa.rr(x - 4, y - 14, w + 8, 26, 12), with: .linearGradient(Gradient(colors: [Qa.col(0x6a4a2a, 0.26), Qa.col(0x6a4a2a, 0)]), startPoint: CGPoint(x: 0, y: y), endPoint: CGPoint(x: 0, y: y + 12)))   // 테두리 그늘
        for k in 0..<3 {                                                 // 쟁반 바닥에 그려진 둥근 과녁 무늬
            let f = 1 - Double(k) * 0.3, rr = min(w, h) * 0.42 * f
            inner.fill(ellipsePath(x + w / 2, y + h / 2, rr, rr * 0.82), with: .color(Qa.col([0xf8ecd2, 0xf3dcb4, 0xf8ecd2][k])))
        }
        if idle > 3.5, let i = tops.indices.min(by: { tops[$0].x < tops[$1].x }) {       // 가만히 있으면: 휙 쓸어 보라는 빛줄기
            let e = ((idle - 3.5) / 2.4).truncatingRemainder(dividingBy: 1), m = mid(tops[i]), o = sin(min(1, e * 1.6) * .pi)
            if e < 0.62 {
                let hx = m.x - R * 2.2 + e / 0.62 * R * 4.4
                var streak = Path(); streak.move(to: CGPoint(x: hx - R * 1.3, y: m.y + R * 0.1)); streak.addLine(to: CGPoint(x: hx, y: m.y))
                ctx.stroke(streak, with: .linearGradient(Gradient(colors: [.white.opacity(0), Color(hex: 0xfff2b0).opacity(0.8 * o)]), startPoint: CGPoint(x: hx - R * 1.3, y: m.y), endPoint: CGPoint(x: hx, y: m.y)), style: StrokeStyle(lineWidth: R * 0.3, lineCap: .round))
                Qa.glow(ctx, hx, m.y, R * 0.42, 0.6, Color(hex: 0xfff2b0), 0.9 * o)
            }
        }
        for i in tops.indices.sorted(by: { tops[$0].y < tops[$1].y }) { top(ctx, tops[i], i) }
        sparks.draw(ctx)
    }

    private func flick(_ i: Int, _ speed: Double, _ vx: Double, _ vy: Double) {
        let w0 = clamp(speed * 0.03, 10, 55)
        tops[i].w = min(62, max(tops[i].w, w0) + (tops[i].w > 0 ? w0 * 0.25 : 0))
        let k = min(160, speed * 0.06) / max(1, speed)
        tops[i].vx += vx * k; tops[i].vy += vy * k; tops[i].bump = 0; tops[i].hum = 0
        S.drop(PENTA[2 + i * 2], 0.5); S.tick(i); Haptic.buzz(w0 > 30 ? 10 : 7)
        sparks.burst(tops[i].x, tops[i].y - R * 0.8, n: 6, speed: 100 + w0 * 3, colors: tops[i].colors.map { $0.c })
        World.shared.add(1.5)
    }
    private func segDist(_ a: CGPoint, _ b: CGPoint, _ c: CGPoint) -> Double {
        let dx = b.x - a.x, dy = b.y - a.y, l2 = dx * dx + dy * dy
        let k = l2 == 0 ? 0 : clamp(((c.x - a.x) * dx + (c.y - a.y) * dy) / l2, 0, 1)
        return hypot(a.x + dx * k - c.x, a.y + dy * k - c.y)
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        let now = Date().timeIntervalSinceReferenceDate
        if phase != .ended { gaze = p; gazeT = 0 }
        switch phase {
        case .began:
            var f = Finger(last: p, at: now, start: p)
            var bd = max(44, R * 1.25)
            for (i, t) in tops.enumerated() { let m = mid(t), d = hypot(m.x - p.x, m.y - p.y); if d < bd { bd = d; f.on = i } }
            fingers[id] = f
            if f.on >= 0 { tops[f.on].bump = 0; S.tick(f.on + 2); Haptic.buzz(4) }
            else { S.tick(Int.random(in: 0...4)); Haptic.buzz(3); sparks.add(0, p.x, p.y, vy: -130, life: 0.6, c: [Color.coral, .mustard, .sky].randomElement()!) }
        case .moved:
            guard var f = fingers[id] else { return }
            let dtm = max(0.004, now - f.at)
            f.vx = f.vx * 0.5 + (p.x - f.last.x) / dtm * 0.5; f.vy = f.vy * 0.5 + (p.y - f.last.y) / dtm * 0.5
            f.path += hypot(p.x - f.last.x, p.y - f.last.y)
            let speed = hypot(f.vx, f.vy)
            for (i, t) in tops.enumerated() {
                if segDist(f.last, p, mid(t)) < max(44, R * 1.2) {
                    if !f.inside.contains(i), speed > 150, f.path > 12 { f.inside.insert(i); flick(i, speed, f.vx, f.vy) }
                } else { f.inside.remove(i) }
            }
            f.last = p; f.at = now; fingers[id] = f
        case .ended:
            guard let f = fingers.removeValue(forKey: id), f.on >= 0, f.path < 12 else { return }
            let i = f.on
            if tops[i].w > 0 {                                           // 도는 팽이를 톡: 멈춘다
                tops[i].w = 0; tops[i].vx = 0; tops[i].vy = 0; tops[i].bump = 0
                S.thock(); S.knock(.wood, 0.5); Haptic.buzz(8)
            } else {                                                     // 누운 팽이를 톡: 데구루루 조금 구른다
                let a = Double.random(in: 0..<TAU)
                tops[i].dir = a; tops[i].vx += cos(a) * 120; tops[i].vy += sin(a) * 120
                S.wood(PENTA[i * 2 + 1], 0.5); Haptic.buzz(5)
            }
        }
    }
}

extension Play {
    static let top = Play(id: "top", name: "팽이", hint: "팽이를 휙 쓸어 돌려요.", make: { Qa.toy(TopPlay()) }) { g, t in
        // 꼭지를 딛고 까딱까딱 도는 웃는 팽이: 윗면 색 조각이 빙글 돈다
        g.fill(ellipsePath(50, 87, 20, 4.5), with: .color(.black.opacity(0.16)))
        var c = g
        c.translateBy(x: 50, y: 86); c.rotate(by: .radians(sin(t * 2.4) * 0.13))
        Qa.wood(c, Qa.rr(-3.5, -70, 7, 24, 3), Qa.beech, grain: 0); Qa.ball(c, 0, -71, 6.5, .mustard)
        var cone = Path()
        cone.move(to: CGPoint(x: -30, y: -44)); cone.addCurve(to: .zero, control1: CGPoint(x: -28, y: -16), control2: CGPoint(x: -6, y: -6))
        cone.addCurve(to: CGPoint(x: 30, y: -44), control1: CGPoint(x: 6, y: -6), control2: CGPoint(x: 28, y: -16)); cone.closeSubpath()
        c.fill(cone, with: .linearGradient(Gradient(colors: [QaPaint.coral.c, QaPaint.coral.deep]), startPoint: CGPoint(x: 0, y: -44), endPoint: .zero))
        var d = c
        d.clip(to: ellipsePath(0, -44, 30, 11)); d.translateBy(x: 0, y: -44); d.scaleBy(x: 1, y: 11.0 / 30)
        for k in 0..<6 {
            var p = Path()
            let a0 = t * 5 + Double(k) / 6 * TAU
            p.move(to: .zero); p.addArc(center: .zero, radius: 32, startAngle: .radians(a0), endAngle: .radians(a0 + TAU / 6 + 0.03), clockwise: false); p.closeSubpath()
            d.fill(p, with: .color([QaPaint.mustard.c, .cream, QaPaint.sky.c][k % 3]))
        }
        Qa.face(c, 0, -27, k: 11, t: t, mood: 2, blush: false)
    }
}
