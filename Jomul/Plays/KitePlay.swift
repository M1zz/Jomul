import SwiftUI

/// 연 날리기: 언덕 위의 곰이 연줄을 잡고 있다. 하늘을 쓱 쓸면 그쪽으로 바람이 불어(바람 줄기가 보인다)
/// 연·구름·나뭇잎·바람개비를 민다. 연은 줄에 매인 채 묵직하게 끌려가고, 세게 불면 한 바퀴 돌고, 아래로 쓸면 곤두박질친다.
/// 위로 쓸면 구름 너머까지 올라가 새와 풍선을 만나고, 바람이 잦아들면 산들바람을 타고 곰 머리 위에 둥실 떠 있는다.
final class KitePlay: ToyModel {
    private struct Streak { var x: Double, y: Double, vx: Double, vy: Double; var t = 0.0 }
    private struct Leaf { var x: Double, h: Double, floor: Double; var vx = 0.0, vh = 0.0; var rot = 0.0; var c: Color }
    private struct Bird { var x: Double, h: Double, dir: Double; var hop = 9.0 }

    private static let prizes: [K] = [.balloon, .star, .rainbow, .ufo, .plane, .moon]
    private var clock = Clock(), sparks = Sparks(), bear = QeFriend(.bear, hat: 4, tint: .sage)
    private var W = 0.0, H = 0.0
    private var u: Double { Qe.unit(W, H) }
    private var wide: Bool { W > H * 1.1 }
    private var fk: Double { clamp(u * 0.105, 38, 60) }
    /// 곰은 높은 언덕 꼭대기에 서 있다: 연이 올라가 땅이 멀어져도 곰은 조금만 내려가 늘 화면 안에 남는다
    private var bearAt: (x: Double, y: Double) { (W * (wide ? 0.16 : 0.22), H * 0.8 + min(cam * 0.25, H * 0.07)) }
    private var hover: Double { H * (wide ? 0.62 : 0.56) }                 // 산들바람에 떠 있는 높이
    private var sunT = 9.0, pinT = 9.0, shake = 9.0
    // 세상 좌표: x는 화면 그대로, h는 놀이 칸 바닥에서 위로 잰 높이(화면보다 높이 올라간다)
    private var kx = 0.0, kh = 0.0, vx = 0.0, vh = 0.0, ang = 1.1
    private var wx = 0.0, wy = 0.0                    // 바람(오른쪽·위쪽이 +)
    private var cam = 0.0, loopT = 9.0, loopDir = 1.0, pin = 0.0
    private var streaks: [Streak] = [], leaves: [Leaf] = [], birds: [Bird] = []
    private var clouds: [(x: Double, h: Double, k: Double)] = []
    private var prize = 0, prizeX = 0.0, prizeT = -1.0
    private var fingers: [Int: (x: Double, y: Double)] = [:]
    private var gust = 0.0, whoosh = 0.0

    private var rest: Double { H * 0.24 }
    private var top: Double { H * 1.95 }
    private func sy(_ h: Double) -> Double { H - h + cam }
    private var raise: Double { clamp(2.0 + (kh - hover) / H * 0.8, 1.7, 2.75) }
    private var hand: (x: Double, y: Double) { let h = bear.hand(1, raise: raise, at: bearAt.x, bearAt.y, k: fk); return (h.x, h.y) }

    private func setup() {
        kx = W * 0.56; kh = hover; vx = 0; vh = 0; cam = 0; prizeX = W * 0.68
        clouds = (0..<6).map { (x: W * ((Double($0) * 0.37 + 0.1).truncatingRemainder(dividingBy: 1)), h: H * (0.74 + Double($0) * 0.19), k: u * Double.random(in: 0.075...0.11)) }
        if Qe.demo == 1 { kh = H * 1.25; cam = kh - H * 0.62; wx = 320; vx = 200 }                      // (확인용) 높이 날아오른 모습
        if Qe.demo == 2 { kh = top; kx = prizeX - u * 0.1; cam = kh - H * 0.62; prizeT = 0.2; bear.cheer() }   // 구름 너머 친구를 만난 순간
        birds = (0..<3).map { Bird(x: Double.random(in: 0...W), h: H * (1.5 + Double($0) * 0.14), dir: $0 % 2 == 0 ? 1 : -1) }
        leaves = (0..<7).map { let f = H * Double.random(in: 0.08...0.19); return Leaf(x: Double.random(in: 0...W), h: f, floor: f, c: [Color.coral, .mustard, .sage][$0 % 3]) }
    }

    func tick(_ date: Date, _ size: CGSize) {
        if leaves.isEmpty || abs(W - size.width) > 1 || abs(H - size.height) > 1 { W = size.width; H = size.height; setup() }
        let dt = clock.step(date), T = clock.T
        sparks.tick(dt); bear.tick(dt); sunT += dt; pinT += dt; shake += dt
        bear.watch(kx, sy(kh), from: bearAt.x, bearAt.y, k: fk)
        if Qe.demo > 0 { kh = Qe.demo == 1 ? H * 1.25 : top; vh = 0 }
        wx *= exp(-dt * 0.8); wy *= exp(-dt * 0.8)
        let wind = hypot(wx, wy)
        // 연: 바람을 따라가려 하고(묵직하게), 옆바람도 연을 띄운다. 바람이 없으면 살며시 가라앉는다
        vx += (wx - vx) * 1.6 * dt
        vh += ((wy + abs(wx) * 0.35 - vh) * 1.6 - 110 + clamp((hover - kh) * 0.9, 0, 260)) * dt        // 낮게 내려오면 산들바람이 다시 받쳐 올린다
        if wind < 30 { vx += (W * 0.56 - kx) * 0.35 * dt }
        kx += vx * dt; kh += vh * dt
        if kx < W * 0.08 { kx = W * 0.08; vx = abs(vx) * 0.4 } else if kx > W * 0.92 { kx = W * 0.92; vx = -abs(vx) * 0.4 }
        if kh <= rest {
            if vh < -160 { S.boing(PENTA[1], 0.4); Haptic.buzz(6); vh = -vh * 0.3 } else { vh = max(0, vh) }   // 곤두박질: 통
            kh = rest; vx *= exp(-dt * 4)
        }
        if kh > H * 2.15 { kh = H * 2.15; vh = min(0, vh) }
        cam += (clamp(kh - H * 0.62, 0, H * 1.3) - cam) * min(1, dt * 4)
        loopT += dt
        ang += ((kh <= rest + 1 && wind < 40 ? 1.1 : clamp(vx / 350, -0.9, 0.9) + sin(T * 1.1) * 0.08) - ang) * min(1, dt * 4)
        pin += (0.5 + wind * 0.02) * dt
        for i in streaks.indices { streaks[i].t += dt; streaks[i].x += streaks[i].vx * dt; streaks[i].y += streaks[i].vy * dt }
        streaks.removeAll { $0.t > 0.6 }
        for i in clouds.indices {
            clouds[i].x += (8 + wx * 0.12) * dt
            if clouds[i].x > W + 110 { clouds[i].x = -100 } else if clouds[i].x < -110 { clouds[i].x = W + 100 }
        }
        for i in birds.indices {
            birds[i].x += (birds[i].dir * 45 + wx * 0.06) * dt; birds[i].hop += dt
            if birds[i].x > W + 60 { birds[i].x = -50 } else if birds[i].x < -60 { birds[i].x = W + 50 }
            if birds[i].hop > 1.2, hypot(birds[i].x - kx, birds[i].h - kh) < u * 0.16 {   // 새가 반긴다
                birds[i].hop = 0; S.glass(PENTA[9] * 2, 0.25); S.glass(PENTA[7] * 2, 0.2); Haptic.buzz(4)
                sparks.add(5, birds[i].x, sy(birds[i].h) - 20, vy: -50, life: 1)
            }
        }
        for i in leaves.indices {
            leaves[i].vx += (wx * 0.6 - leaves[i].vx) * 2 * dt
            leaves[i].vh += ((wy * 0.4 + abs(wx) * 0.3 * sin(T * 3 + Double(i)) - leaves[i].vh) * 2 - 200) * dt
            leaves[i].x += leaves[i].vx * dt; leaves[i].h += leaves[i].vh * dt; leaves[i].rot += leaves[i].vx * dt * 0.03
            if leaves[i].h < leaves[i].floor { leaves[i].h = leaves[i].floor; leaves[i].vh = 0; leaves[i].vx *= exp(-dt * 3) }
            if leaves[i].x > W + 20 { leaves[i].x = -15 } else if leaves[i].x < -20 { leaves[i].x = W + 15 }
        }
        // 구름 너머의 친구를 만나면 환호, 잠시 뒤 다른 친구가 다른 자리에
        if prizeT < 0, hypot(kx - prizeX, kh - top) < u * 0.17 { prizeT = 0; bear.cheer(); Cheer.win(&sparks, prizeX, sy(top)); sparks.hearts(prizeX, sy(top) - u * 0.1) }
        if prizeT >= 0 {
            prizeT += dt
            if prizeT > 2.6 { prizeT = -1; prize = (prize + 1) % Self.prizes.count; prizeX = W * (kx < W / 2 ? 0.76 : 0.24) }
        }
    }

    // MARK: 그리기
    private var kite: (x: Double, y: Double, rot: Double) {
        let p = Qe.ease(loopT / 0.9), r = u * 0.1
        return (kx + sin(p * TAU) * r * loopDir, sy(kh) - (1 - cos(p * TAU)) * r, ang + p * TAU * loopDir + sin(clock.T * 5) * 0.05)
    }

    /// 바람 부는 언덕: 먼 산, 나무, 풍차 집, 꽃밭(연이 올라가면 아래로 물러난다)
    private func drawLand(_ ctx: GraphicsContext) {
        let T = clock.T, q = clamp(u * 0.11, 40, 64), pad = Qe.pad(W, H), hz = H * 0.72
        Qe.hill(ctx, W, H, y: hz - q * 1.0, amp: q * 0.9, len: W * 0.26, phase: 1.2, Color(hex: 0xc9ecd0))
        Qe.hill(ctx, W, H, y: hz - q * 0.2, amp: q * 0.5, len: W * 0.4, phase: 3.1, Color(hex: 0xaee2b8))
        let wx = W * (wide ? 0.62 : 0.6), wy = Qe.hillY(wx, y: hz - q * 0.2, amp: q * 0.5, len: W * 0.4, phase: 3.1) + 6
        ctx.thing(.windmill, wx, wy, k: q * 0.62, t: pin * 0.6, shadow: false)
        Qe.tree(ctx, W * 0.93, hz + q * 0.5, q * 1.05 * (1 + Qe.squash(shake, amp: 0.05)), t: T + (shake < 0.8 ? sin(shake * 20) * 2 : 0))
        if pad || wide { Qe.tree(ctx, W * 0.4, hz + q * 0.1, q * 0.7, t: T + 1.5, leaf: 0x7fcf8f, dark: 0x5fbf7a); Qe.bush(ctx, W * 0.74, hz + q * 0.35, q * 0.5) }
        Qe.tree(ctx, W * 0.03, hz + q * 0.3, q * 0.8, t: T + 3, leaf: 0x7fcf8f, dark: 0x5fbf7a)
        Qe.hill(ctx, W, H, y: hz + q * 0.5, amp: q * 0.22, len: W * 0.5, phase: 5, Color(hex: 0x92d8a3), Color(hex: 0x78c98f))
        let cols: [Color] = [.coral, .mustard, .white, Color(hex: 0xf2a0b0)]
        for i in 0..<(pad ? 16 : 9) {
            let f = Double(i), x = W * ((f * 0.618 + 0.3).truncatingRemainder(dividingBy: 1)), y = hz + q * (1.1 + 1.6 * (f * 0.37).truncatingRemainder(dividingBy: 1))
            if i % 3 == 0 { Qe.tuft(ctx, x, y, q * 0.26, c: Color(hex: 0x66bb80), t: T + wxWind) } else { Qe.flower(ctx, x, y, q * 0.2, c: cols[i % cols.count], t: T + wxWind) }
        }
    }
    private var wxWind: Double { wx * 0.004 }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0, !leaves.isEmpty else { return }
        let T = clock.T, k = clamp(u * 0.135, 48, 72), q = clamp(u * 0.11, 40, 64), pad = Qe.pad(W, H)
        // 하늘: 올라갈수록 짙어진다
        let high = clamp(cam / (H * 1.3), 0, 1)
        ctx.fill(Path(Qe.full(W, H)), with: .linearGradient(Gradient(colors: [Color(hex: 0x8fc9ee), Color(hex: 0xbfe3f5), Color(hex: 0xeef8fc)]), startPoint: CGPoint(x: 0, y: -H * 1.3 + cam), endPoint: CGPoint(x: 0, y: H * 0.75 + cam)))
        Qe.sun(ctx, W * 0.84, H * (wide ? 0.2 : 0.15) + cam * 0.25, q * 0.62 * (1 + Qe.squash(sunT, amp: 0.1)), t: T)
        // 멀리: 지평선 구름 둑, 낮은 구름, 새 떼, 열기구, 다른 아이들의 연
        Fx.bank(ctx, W, y: sy(H * 0.4), k: q * 1.2, t: T, o: 0.6)
        Fx.clouds(ctx, W, top: sy(H * 0.9), bottom: sy(H * 0.5), k: q * 0.55, t: T, n: wide ? 4 : 5, seed: 5, o: 0.8)
        Fx.balloon(ctx, W * (wide ? 0.34 : 0.26), sy(H * 0.86), q * (pad ? 0.5 : 0.4), t: T, c: 0x8fb8e8)
        Fx.flock(ctx, W, y: sy(H * 0.74), s: q * 0.16, t: T, n: 3, dir: -1)
        Fx.farKite(ctx, W * (wide ? 0.44 : 0.3), sy(H * 0.66), q * 0.24, t: T, c: Color(hex: 0x8fb8e8), c2: Color(hex: 0x6fa0d8))
        Fx.farKite(ctx, W * (wide ? 0.72 : 0.9), sy(H * 0.6), q * 0.19, t: T + 2, c: Color(hex: 0xb9a0e0), c2: Color(hex: 0x9a80c8))
        for (i, c) in clouds.enumerated() { Qe.cloud(ctx, c.x, sy(c.h), c.k, o: i % 2 == 0 ? 0.95 : 0.8) }
        var land = ctx
        land.translateBy(x: 0, y: cam)
        if high < 0.98 { drawLand(land) }
        for b in birds { ctx.thing(.bird, b.x, sy(b.h) - abs(sin(b.hop * 9)) * (b.hop < 0.7 ? 12 : 0), k: u * 0.055, t: T + b.h, flip: b.dir < 0, shadow: false) }
        let pk = u * 0.09 * (prizeT >= 0 ? 1 + 0.25 * abs(sin(prizeT * 6)) : 1)
        if prizeT < 0 { Qe.glow(ctx, prizeX, sy(top) + sin(T * 1.5) * 5, pk * 2.0, .white, t: T, o: 0.5) }
        ctx.thing(Self.prizes[prize], prizeX, sy(top) + pk + sin(T * 1.5) * 5, k: pk, t: T, on: prizeT >= 0, shadow: false)
        ctx.thing(.pinwheel, W * (wide ? 0.82 : 0.8), sy(H * 0.17), k: u * 0.1 * (1 + Qe.squash(pinT, amp: 0.1)), t: pin)
        // 곰: 연을 올려다보며 줄을 잡고, 세게 당기면 뒤로 버틴다
        let b = bearAt, taut = clamp(hypot(vx, vh) / 300, 0, 1), cheer = bear.joy < 1.1
        let lift = cam - (b.y - H * 0.8)                                       // 땅이 곰보다 더 멀어진 만큼: 발밑 언덕 꼭대기가 드러난다
        if lift > 1 {
            var m = ctx; m.opacity = min(1, lift / (H * 0.06))
            let mw = max(W * (wide ? 0.34 : 0.62), fk * 5.2), mh = H * 0.5
            m.fill(ellipsePath(b.x + mw * 0.1, b.y + mh - fk * 0.16, mw, mh), with: .linearGradient(Gradient(colors: [Color(hex: 0x9ddcaa), Color(hex: 0x78c98f)]), startPoint: CGPoint(x: 0, y: b.y - fk * 0.2), endPoint: CGPoint(x: 0, y: H)))
            m.fill(ellipsePath(b.x + mw * 0.1, b.y + mh - fk * 0.16, mw, mh), with: .linearGradient(Gradient(colors: [.white.opacity(0.22), .white.opacity(0)]), startPoint: CGPoint(x: 0, y: b.y - fk * 0.2), endPoint: CGPoint(x: 0, y: b.y + fk * 0.5)))
            for (i, dx) in [-1.5, 1.3, 2.3].enumerated() { let tx = b.x + dx * fk, ty = b.y + fk * (0.25 + abs(dx) * 0.16); if i == 1 { Qe.flower(m, tx, ty, q * 0.2, c: .mustard, t: T + wxWind) } else { Qe.tuft(m, tx, ty, q * 0.26, c: Color(hex: 0x66bb80), t: T + wxWind) } }
        }
        bear.draw(ctx, b.x, b.y, k: fk, armL: cheer ? 2.6 : 0.42 + taut * 0.5, armR: raise, lean: -taut * 0.07)
        for l in leaves {
            var g = ctx; g.translateBy(x: l.x, y: sy(l.h)); g.rotate(by: .radians(l.rot))
            var leaf = Path(); leaf.move(to: CGPoint(x: -11, y: 0)); leaf.addQuadCurve(to: CGPoint(x: 11, y: 0), control: CGPoint(x: 0, y: -11)); leaf.addQuadCurve(to: CGPoint(x: -11, y: 0), control: CGPoint(x: 0, y: 11))
            g.fill(leaf, with: .color(l.c)); g.stroke(Path { $0.move(to: CGPoint(x: -15, y: 0)); $0.addLine(to: CGPoint(x: 7, y: 0)) }, with: .color(.black.opacity(0.16)), style: StrokeStyle(lineWidth: 2, lineCap: .round))
        }
        // 연줄
        let q2 = kite, h = hand
        var line = Path()
        line.move(to: CGPoint(x: h.x, y: h.y))
        line.addQuadCurve(to: CGPoint(x: q2.x, y: q2.y), control: CGPoint(x: (h.x + q2.x) / 2, y: (h.y + q2.y) / 2 + 60 * (1 - taut) + 12))
        ctx.stroke(line, with: .color(.white.opacity(0.95)), style: StrokeStyle(lineWidth: 2.6, lineCap: .round))
        ctx.fill(ellipsePath(h.x, h.y, fk * 0.14, fk * 0.14), with: .color(.coral))                       // 얼레
        // 꼬리: 날아가는 반대쪽으로 나부끼는 리본
        let n = hypot(vx * 0.004, vh * 0.004 + 1), tx = -vx * 0.004 / n, ty = (vh * 0.004 + 1) / n
        let bx = q2.x - sin(q2.rot) * k * 1.1, by = q2.y + cos(q2.rot) * k * 1.1
        var tail = Path(), bows: [(CGPoint, Double)] = []
        tail.move(to: CGPoint(x: bx, y: by))
        for j in 1...7 {
            let f = Double(j), w = sin(T * 6 - f * 0.9) * k * 0.1 * f * 0.5, pt = CGPoint(x: bx + tx * f * k * 0.4 - ty * w, y: by + ty * f * k * 0.4 + tx * w)
            tail.addLine(to: pt)
            if j % 2 == 0 { bows.append((pt, atan2(ty, tx) + sin(T * 6 - f) * 0.5)) }
        }
        ctx.stroke(tail, with: .color(.coral), style: StrokeStyle(lineWidth: 3.5, lineCap: .round, lineJoin: .round))
        for (i, bw) in bows.enumerated() {
            let d = ctx.pen(bw.0.x, bw.0.y, k: k * 0.2).turned(0, 0, bw.1 + .pi / 2), c: Color = [.mustard, .sky, .sage][i % 3]
            d.p([(0, 0), (-1, -0.6), (-1, 0.6)], c); d.p([(0, 0), (1, -0.6), (1, 0.6)], c); d.e(0, 0, 0.26, 0.26, .white)
        }
        // 연: 네 조각 색종이와 살, 얼굴. 빠르면 길쭉해진다
        let fast = clamp(hypot(vx, vh) / 900, 0, 0.12)
        var g = ctx
        g.translateBy(x: q2.x, y: q2.y); g.rotate(by: .radians(q2.rot)); g.scaleBy(x: 1 - fast, y: 1 + fast)
        g.fill(Pen(g: g, k: k).path([(0, -0.94), (0.78, -0.04), (0, 1.18), (-0.78, -0.04)]).applying(CGAffineTransform(translationX: 3, y: 6)), with: .color(.black.opacity(0.1)))
        let d = Pen(g: g, k: k)
        d.p([(0, -1.0), (-0.74, -0.1), (0, -0.1)], .coral); d.p([(0, -1.0), (0.74, -0.1), (0, -0.1)], Color(hex: 0xd4533e))
        d.p([(0, 1.12), (-0.74, -0.1), (0, -0.1)], .mustard); d.p([(0, 1.12), (0.74, -0.1), (0, -0.1)], Color(hex: 0xe3b62c))
        d.l([(0, -0.92), (0, 1.02)], .white.opacity(0.45), 0.04); d.l([(-0.66, -0.1), (0.66, -0.1)], .white.opacity(0.45), 0.04)
        d.e(-0.3, -0.5, 0.12, 0.05, .white.opacity(0.4), -0.9)
        let happy = prizeT >= 0 || loopT < 0.9
        if happy { for s in [-1.0, 1.0] { d.l([(s * 0.24 - 0.09, -0.3), (s * 0.24, -0.38), (s * 0.24 + 0.09, -0.3)], .ink, 0.05) }; d.dome(0, -0.14, 0.13, -0.14, .ink) }
        else if T.truncatingRemainder(dividingBy: 3.6) < 0.12 { for s in [-1.0, 1.0] { d.l([(s * 0.24 - 0.09, -0.33), (s * 0.24 + 0.09, -0.33)], .ink, 0.05) }; d.smile(0, -0.14, 0.14) }
        else { d.eyes(0, -0.33, 0.24, 0.085); d.smile(0, -0.14, 0.14) }
        d.blush(0, -0.17, 0.42)
        for s in streaks {   // 바람 줄기: 굵게 시작해 가늘게 사라진다
            var p = Path(); let o = 1 - s.t / 0.6
            p.move(to: CGPoint(x: s.x, y: s.y)); p.addQuadCurve(to: CGPoint(x: s.x - s.vx * 0.13, y: s.y - s.vy * 0.13), control: CGPoint(x: s.x - s.vx * 0.06 - s.vy * 0.02, y: s.y - s.vy * 0.06 + s.vx * 0.02))
            ctx.stroke(p, with: .color(.white.opacity(0.85 * o)), style: StrokeStyle(lineWidth: 2 + 4 * o, lineCap: .round))
        }
        sparks.draw(ctx)
    }

    // MARK: 손
    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        let x = Double(p.x), y = Double(p.y)
        switch phase {
        case .began:   // 톡: 작은 바람 한 줌
            fingers[id] = (x, y)
            let q = clamp(u * 0.11, 40, 64)
            if hypot(x - bearAt.x, y - (bearAt.y - fk * 1.5)) < fk * 1.3 { bear.cheer(); S.boing(PENTA[5], 0.4); Haptic.buzz(5); sparks.hearts(x, y - 24, n: 1); return }
            if hypot(x - W * 0.84, y - (H * (wide ? 0.2 : 0.15) + cam * 0.25)) < q * 0.9 { sunT = 0; S.bell(PENTA[8], 0.25); Haptic.buzz(4); sparks.burst(x, y, n: 8, kind: 0, speed: 130, colors: [.mustard, .white]); return }
            if hypot(x - W * (wide ? 0.82 : 0.8), y - (sy(H * 0.17) - u * 0.15)) < u * 0.13 { pinT = 0; pin += 6; S.tick(4); S.glass(PENTA[6], 0.3); Haptic.buzz(4) }
            if hypot(x - W * 0.93, y - (H * 0.72 + q * 0.5 + cam - q * 1.9)) < q * 1.1 {
                shake = 0; S.pluck(PENTA[3], 0.35)
                for _ in 0..<5 { sparks.add(4, x + Double.random(in: -30...30), y, vx: Double.random(in: -40...40), vy: -30, life: 1.2, c: .sage) }
            }
            wy += 70; streaks.append(Streak(x: x, y: y, vx: 0, vy: -320))
            S.tick(1); S.cymbal(0.04); Haptic.buzz(4)
        case .moved:
            guard let f = fingers[id] else { return }
            let dx = x - f.x, dy = y - f.y, d = hypot(dx, dy)
            fingers[id] = (x, y)
            guard d > 0 else { return }
            wx = clamp(wx + dx * 4, -600, 600); wy = clamp(wy - dy * 4, -600, 600)
            gust += d; whoosh += d
            if gust > 26 {
                gust = 0
                for _ in 0..<2 { streaks.append(Streak(x: x + Double.random(in: -50...50), y: y + Double.random(in: -50...50), vx: dx / d * 520, vy: dy / d * 520)) }
                if streaks.count > 40 { streaks.removeFirst(streaks.count - 40) }
            }
            if whoosh > 90 { whoosh = 0; S.cymbal(0.07); Haptic.buzz(4) }
            if abs(wx) > 480, loopT > 1.4, kh > rest + u * 0.3 {   // 센 바람: 빙글 한 바퀴
                loopT = 0; loopDir = wx > 0 ? 1 : -1
                S.glass(PENTA[6], 0.3); DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { S.glass(PENTA[9], 0.3) }
            }
        case .ended:
            fingers[id] = nil
        }
    }
}

extension Play {
    static let kite = Play(id: "kite", name: "연 날리기", hint: "하늘을 쓸어 바람을 일으켜 연을 날려요.", make: { QeHost.make { KitePlay() } }) { g, t in
        let x = 58 + sin(t * 1.3) * 8, y = 34 + cos(t * 1.7) * 5, rot = 0.35 + sin(t * 1.3) * 0.2
        let b = g.pen(22, 86, k: 9), brown = Color(hex: 0xa9764a)                                          // 줄을 잡은 곰
        b.e(0, -0.8, 0.7, 0.8, brown); b.e(0, -1.9, 0.62, 0.56, brown); for s in [-1.0, 1.0] { b.e(s * 0.45, -2.35, 0.2, 0.2, brown) }
        b.e(0.1, -1.78, 0.26, 0.2, Color(hex: 0xe6c79c)); b.eyes(0.1, -2.0, 0.2, 0.07); b.l([(0.5, -1.2), (1.0, -1.9)], brown, 0.34)
        var s = Path()
        s.move(to: CGPoint(x: 31, y: 69)); s.addQuadCurve(to: CGPoint(x: x, y: y), control: CGPoint(x: 44, y: 62))
        g.stroke(s, with: .color(.white), lineWidth: 1.8)
        let d = g.pen(x, y, k: 17).turned(0, 0, rot)
        d.l([(0, 1.1), (0.25 + sin(t * 5) * 0.1, 1.6), (-0.1 + sin(t * 5 + 1) * 0.12, 2.1)], .sky, 0.1); d.e(0.25 + sin(t * 5) * 0.1, 1.6, 0.14, 0.1, .sage)
        d.p([(0, -1.0), (-0.72, -0.1), (0, -0.1)], .coral); d.p([(0, -1.0), (0.72, -0.1), (0, -0.1)], Color(hex: 0xd4533e))
        d.p([(0, 1.1), (-0.72, -0.1), (0, -0.1)], .mustard); d.p([(0, 1.1), (0.72, -0.1), (0, -0.1)], Color(hex: 0xe3b62c))
        d.eyes(0, -0.32, 0.22, 0.08); d.smile(0, -0.14, 0.12)
    }
}
