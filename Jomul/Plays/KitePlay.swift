import SwiftUI

/// 연 날리기: 곰이 연줄을 잡고 있다. 하늘을 쓱 쓸면 그쪽으로 바람이 불어(바람 줄기가 보인다) 연을 민다.
/// 연은 줄에 매인 채 묵직하게 끌려가고, 세게 불면 한 바퀴 돌고, 아래로 쓸면 곤두박질친다.
/// 위로 쓸면 높이 올라가 꼭대기의 친구를 만나고, 바람이 잦아들면 산들바람을 타고 곰 머리 위에 둥실 떠 있는다.
final class KitePlay: ToyModel {
    private struct Streak { var x: Double, y: Double, vx: Double, vy: Double; var t = 0.0 }

    private static let prizes: [K] = [.balloon, .star, .rainbow, .ufo, .plane, .moon]
    private var clock = Clock(), sparks = Sparks(), bear = QeFriend(.bear, hat: 4, tint: .sage)
    private var W = 0.0, H = 0.0
    private var u: Double { Qe.unit(W, H) }
    private var wide: Bool { W > H * 1.1 }
    private var fk: Double { clamp(u * 0.105, 38, 60) }
    /// 곰은 높은 언덕 꼭대기에 서 있다: 연이 올라가 땅이 멀어져도 곰은 조금만 내려가 늘 화면 안에 남는다
    private var bearAt: (x: Double, y: Double) { (W * (wide ? 0.16 : 0.22), H * 0.8 + min(cam * 0.25, H * 0.07)) }
    private var hover: Double { H * (wide ? 0.62 : 0.56) }                 // 산들바람에 떠 있는 높이
    // 세상 좌표: x는 화면 그대로, h는 놀이 칸 바닥에서 위로 잰 높이(화면보다 높이 올라간다)
    private var kx = 0.0, kh = 0.0, vx = 0.0, vh = 0.0, ang = 1.1
    private var wx = 0.0, wy = 0.0                    // 바람(오른쪽·위쪽이 +)
    private var cam = 0.0, loopT = 9.0, loopDir = 1.0, ready = false
    private var streaks: [Streak] = []
    private var prize = 0, prizeX = 0.0, prizeT = -1.0
    private var fingers: [Int: (x: Double, y: Double)] = [:]
    private var gust = 0.0, whoosh = 0.0
    private var rolls = Rolls()   // 화면이 돌면 곰(언덕 · 얼레 · 연줄) · 연 · 꼭대기 친구가 굴러서 제자리를 찾는다

    private var rest: Double { H * 0.24 }
    private var top: Double { H * 1.95 }
    private func sy(_ h: Double) -> Double { H - h + cam }
    private var raise: Double { clamp(2.0 + (kh - hover) / H * 0.8, 1.7, 2.75) }
    private var hand: (x: Double, y: Double) { let h = bear.hand(1, raise: raise, at: bearAt.x, bearAt.y, k: fk); return (h.x, h.y) }

    private func setup() {
        ready = true; kx = W * 0.56; kh = hover; vx = 0; vh = 0; cam = 0; prizeX = W * 0.68
        if Qe.demo == 1 { kh = H * 1.25; cam = kh - H * 0.62; wx = 320; vx = 200 }                      // (확인용) 높이 날아오른 모습
        if Qe.demo == 2 { kh = top; kx = prizeX - u * 0.1; cam = kh - H * 0.62; prizeT = 0.2; bear.cheer() }   // 구름 너머 친구를 만난 순간
    }

    func tick(_ date: Date, _ size: CGSize) {
        if !ready || abs(W - size.width) > 1 || abs(H - size.height) > 1 { W = size.width; H = size.height; setup() }
        let dt = clock.step(date), T = clock.T
        sparks.tick(dt); bear.tick(dt)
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
        for i in streaks.indices { streaks[i].t += dt; streaks[i].x += streaks[i].vx * dt; streaks[i].y += streaks[i].vy * dt }
        streaks.removeAll { $0.t > 0.6 }
        // 꼭대기의 친구를 만나면 환호, 잠시 뒤 다른 친구가 다른 자리에
        if prizeT < 0, hypot(kx - prizeX, kh - top) < u * 0.17 { prizeT = 0; bear.cheer(); Cheer.win(&sparks, prizeX, sy(top)); sparks.hearts(prizeX, sy(top) - u * 0.1) }
        if prizeT >= 0 {
            prizeT += dt
            if prizeT > 2.6 { prizeT = -1; prize = (prize + 1) % Self.prizes.count; prizeX = W * (kx < W / 2 ? 0.76 : 0.24) }
        }
        let q = kite
        rolls.track(size, dt, [CGPoint(x: bearAt.x, y: bearAt.y - fk), CGPoint(x: q.x, y: q.y), CGPoint(x: prizeX, y: sy(top))], r: fk)
    }

    // MARK: 그리기
    private var kite: (x: Double, y: Double, rot: Double) {
        let p = Qe.ease(loopT / 0.9), r = u * 0.1
        return (kx + sin(p * TAU) * r * loopDir, sy(kh) - (1 - cos(p * TAU)) * r, ang + p * TAU * loopDir + sin(clock.T * 5) * 0.05)
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0, ready else { return }
        let T = clock.T, k = clamp(u * 0.135, 48, 72)
        // 하늘 한 색, 땅은 색 띠 하나(연이 올라가면 아래로 물러난다)
        Backdrops.plain(ctx, W, H, 0xbfe3f5, floor: 0x92d8a3, floorY: 0.74 + cam / H)
        let pk = u * 0.09 * (prizeT >= 0 ? 1 + 0.25 * abs(sin(prizeT * 6)) : 1)
        let pz = rolls.on(ctx, 2), bc = rolls.on(ctx, 0), kc = rolls.on(ctx, 1)
        if prizeT < 0 { Qe.glow(pz, prizeX, sy(top) + sin(T * 1.5) * 5, pk * 2.0, .white, t: T, o: 0.5) }
        pz.thing(Self.prizes[prize], prizeX, sy(top) + pk + sin(T * 1.5) * 5, k: pk, t: T, on: prizeT >= 0, shadow: false)
        // 곰: 연을 올려다보며 줄을 잡고, 세게 당기면 뒤로 버틴다
        let b = bearAt, taut = clamp(hypot(vx, vh) / 300, 0, 1), cheer = bear.joy < 1.1
        let lift = cam - (b.y - H * 0.8)                                       // 땅이 곰보다 더 멀어진 만큼: 곰이 딛고 선 언덕 꼭대기가 드러난다
        if lift > 1 {
            var m = bc; m.opacity = min(1, lift / (H * 0.06))
            let mw = max(W * (wide ? 0.34 : 0.62), fk * 5.2), mh = H * 0.5
            m.fill(ellipsePath(b.x + mw * 0.1, b.y + mh - fk * 0.16, mw, mh), with: .linearGradient(Gradient(colors: [Color(hex: 0x9ddcaa), Color(hex: 0x78c98f)]), startPoint: CGPoint(x: 0, y: b.y - fk * 0.2), endPoint: CGPoint(x: 0, y: H)))
            m.fill(ellipsePath(b.x + mw * 0.1, b.y + mh - fk * 0.16, mw, mh), with: .linearGradient(Gradient(colors: [.white.opacity(0.22), .white.opacity(0)]), startPoint: CGPoint(x: 0, y: b.y - fk * 0.2), endPoint: CGPoint(x: 0, y: b.y + fk * 0.5)))
        }
        bear.draw(bc, b.x, b.y, k: fk, armL: cheer ? 2.6 : 0.42 + taut * 0.5, armR: raise, lean: -taut * 0.07)
        // 연줄
        let q2 = kite, h = hand
        var line = Path()
        line.move(to: CGPoint(x: h.x, y: h.y))
        line.addQuadCurve(to: CGPoint(x: q2.x, y: q2.y), control: CGPoint(x: (h.x + q2.x) / 2, y: (h.y + q2.y) / 2 + 60 * (1 - taut) + 12))
        bc.stroke(line, with: .color(.white.opacity(0.95)), style: StrokeStyle(lineWidth: 2.6, lineCap: .round))   // 연줄은 곰 손에 매여 곰과 함께
        bc.fill(ellipsePath(h.x, h.y, fk * 0.14, fk * 0.14), with: .color(.coral))                       // 얼레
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
        kc.stroke(tail, with: .color(.coral), style: StrokeStyle(lineWidth: 3.5, lineCap: .round, lineJoin: .round))
        for (i, bw) in bows.enumerated() {
            let d = kc.pen(bw.0.x, bw.0.y, k: k * 0.2).turned(0, 0, bw.1 + .pi / 2), c: Color = [.mustard, .sky, .sage][i % 3]
            d.p([(0, 0), (-1, -0.6), (-1, 0.6)], c); d.p([(0, 0), (1, -0.6), (1, 0.6)], c); d.e(0, 0, 0.26, 0.26, .white)
        }
        // 연: 네 조각 색종이와 살, 얼굴. 빠르면 길쭉해진다
        let fast = clamp(hypot(vx, vh) / 900, 0, 0.12)
        var g = kc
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
            if hypot(x - bearAt.x, y - (bearAt.y - fk * 1.5)) < fk * 1.3 { bear.cheer(); S.boing(PENTA[5], 0.4); Haptic.buzz(5); sparks.hearts(x, y - 24, n: 1); return }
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
