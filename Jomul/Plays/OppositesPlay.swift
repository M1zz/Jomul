import SwiftUI

/// 크게 작게: 풀밭 한가운데 곰 친구 하나와 나무 밀대(세로 화면은 가로로, 전화 가로 화면은 세로로) 하나. 밀대를 끌면 그 자리에서 바로 바뀐다.
/// 밀대 양 끝에는 그림이 있다(작은 곰↔큰 곰, 달팽이↔토끼, 작은 북↔큰 북). 그림 단추 셋으로 놀이를 고른다:
/// 크다↔작다(곰이 커지고 작아지며 소리도 낮아지고 높아진다), 빠르다↔느리다(걸음과 지나가는 풍경이 빨라지고 느려진다),
/// 큰 소리↔작은 소리(북소리와 소리 물결이 커지고 작아진다). 밀대가 끝에 닿으면 "커요", "작아요" 하고 말해 준다.
final class OppositesPlay: ToyModel {
    private static let ends: [(lo: (String, String), hi: (String, String))] = [
        (("작아요", "small"), ("커요", "big")), (("느려요", "slow"), ("빨라요", "fast")), (("작은 소리", "quiet"), ("큰 소리", "loud"))]
    private static let modes: [(String, String)] = [("크게 작게", "big and small"), ("빠르게 느리게", "fast and slow"), ("큰 소리 작은 소리", "loud and quiet")]
    private static let tint: [UInt32] = [0xe8604a, 0x4fa3dc, 0xf5c93a]
    private struct Deco { var kind: K?; var x: Double, y: Double, k: Double; var row: Int; var hue = 0 }

    private var clock = Clock(), sparks = Sparks(), taps = QcTaps()
    private var W = 0.0, H = 0.0, laidFor = CGSize.zero, deco: [Deco] = []
    private var u: Double { Qc.unit(W, H) }
    private var mode = 0, vals = [0.5, 0.4, 0.5], size = QcSpring(0.5)
    private var grabs: Set<Int> = [], lastQ = 6, endSaid = 0, lastSound = 0.0, idle = 0.0
    private var walk = 0.0, dist = 0.0, beat = 0.0, hit = 9.0, hitSide = 1.0, hop = 9.0, poke = 9.0, look = CGPoint.zero
    private var chip = [QcSpring(1), QcSpring(1), QcSpring(1)], knob = QcSpring(1), drumS = QcSpring(1), swap = QcSpring(1)
    private var rings: [(t: Double, size: Double)] = []

    private var v: Double { vals[mode] }
    private var big: Bool { Qc.big(W, H) }
    private var wide: Bool { W > H * 1.15 && !big }
    private var feet: CGPoint { wide ? CGPoint(x: W * 0.47, y: H * 0.82) : CGPoint(x: W * 0.5, y: H * (big ? 0.66 : 0.69)) }
    private var bk: Double { wide ? min(H * 0.155, 70) : min(u * 0.187, H * 0.1, 112) }          // 곰 크기 단위(가운데 크기일 때)
    private var hz: Double { feet.y - bk * 1.1 }
    private var kr: Double { clamp(u * 0.085, 32, 44) }                                          // 놀이 단추 반지름
    private func chipAt(_ m: Int) -> CGPoint {
        wide ? CGPoint(x: max(52, W * 0.075), y: H * (0.3 + 0.24 * Double(m))) : CGPoint(x: W / 2 + Double(m - 1) * kr * 2.7, y: max(H * 0.085 + kr + 14, H * 0.15))
    }
    private var hr: Double { clamp(u * 0.085, 32, 42) }                                          // 밀대 손잡이 반지름
    private var span: Double { wide ? H * 0.42 : min(W * 0.43, 460) }                             // 밀대가 움직이는 길이
    private func at(_ x: Double) -> CGPoint {
        wide ? CGPoint(x: W - max(56, W * 0.085), y: H * 0.52 + span * (0.5 - x)) : CGPoint(x: W / 2 + span * (x - 0.5), y: H * (big ? 0.89 : 0.895))
    }
    private func endIcon(_ hi: Bool) -> CGPoint {
        let e = at(hi ? 1 : 0), off = hr * 1.3 + ir
        return wide ? CGPoint(x: e.x, y: e.y + (hi ? -off : off)) : CGPoint(x: e.x + (hi ? off : -off), y: e.y)
    }
    private var ir: Double { wide ? min(30, H * 0.075) : clamp(W * 0.066, 24, 40) }               // 끝 그림 반지름
    private func value(_ p: CGPoint) -> Double { clamp(wide ? 0.5 - (p.y - H * 0.52) / span : (p.x - W / 2) / span + 0.5, 0, 1) }
    private func pitch(_ x: Double) -> Double { 620 * pow(2, -2.3 * x) }   // 클수록 낮은 목소리
    private var loop: Double { max(W, 500) + 360 }                         // 풍경이 한 바퀴 도는 길이

    private func lay() {
        laidFor = CGSize(width: W, height: H); deco = []
        let f = feet, k = bk, far: [K] = [.tree, .house, .pine, .windmill, .tree, .cabin, .pine, .tree]
        let n = Int(loop / (big ? 190 : 150))
        for i in 0..<n { deco.append(Deco(kind: far[i % far.count], x: (Double(i) + 0.3) * loop / Double(n), y: hz + 4, k: min(k * 0.42, 40) * (i % 3 == 0 ? 1.15 : 1), row: 0)) }
        deco.append(Deco(kind: .tree, x: wide ? f.x - k * 3.2 : max(k * 1.15, W * 0.17), y: f.y - k * 0.35, k: k * 0.95, row: 1))      // 키를 견줄 나무
        if big { deco.append(Deco(kind: .house, x: W * 0.86, y: f.y - k * 0.4, k: 80, row: 1)); deco.append(Deco(kind: .sheep, x: W * 0.74, y: f.y + 60, k: 42, row: 2)); deco.append(Deco(kind: .pine, x: W + 150, y: f.y - k * 0.3, k: 90, row: 1)) }
        deco.append(Deco(kind: .mushroom, x: wide ? f.x + k * 2.6 : min(W - k * 0.6, W * 0.87), y: f.y + k * 0.25, k: k * 0.42, row: 2))  // 키를 견줄 버섯
        let m = big ? 26 : 12, bottom = (wide ? H : at(0).y - hr * 2) - f.y
        for i in 0..<m {
            let fx = (Double(i) * 0.618 + 0.05).truncatingRemainder(dividingBy: 1), fy = (Double(i) * 0.37 + 0.21).truncatingRemainder(dividingBy: 1)
            deco.append(Deco(kind: nil, x: fx * loop, y: f.y + 14 + fy * max(20, bottom - 20), k: clamp(u * 0.036, 14, 22), row: 2, hue: i))
        }
        deco.sort { ($0.row, $0.y) < ($1.row, $1.y) }
    }

    private func set(_ x: Double) {
        vals[mode] = x
        let q = Int(x * 12)
        if q != lastQ, clock.T - lastSound > 0.065 {
            lastQ = q; lastSound = clock.T; Haptic.buzz(3)
            switch mode { case 0: S.boing(pitch(x) * Double.random(in: 0.99...1.01), 0.4); case 1: S.wood(PENTA[min(9, q * 9 / 12)], 0.3); default: S.drum(110, 0.05 + x * x * 0.5) }
        }
        let e = x > 0.96 ? 1 : (x < 0.04 ? -1 : (x > 0.15 && x < 0.85 ? 0 : endSaid))
        if e != endSaid {                                                // 끝에 닿았다: 말해 준다
            endSaid = e
            if e != 0 {
                let w = e > 0 ? Self.ends[mode].hi : Self.ends[mode].lo; Say.it(ko: w.0, en: w.1); hop = 0
                let p = endIcon(e > 0); sparks.burst(p.x, p.y, n: 8, speed: 160); Haptic.buzz(9)
            }
        }
    }

    func tick(_ date: Date, _ size: CGSize) {
        let first = W == 0
        W = Double(size.width); H = Double(size.height)
        if laidFor != size { lay() }
        if first, Qc.demo > 0 { mode = (Qc.demo - 1) % 3; vals = Qc.demo > 3 ? [0.05, 0.1, 0.1] : [1, 0.9, 1]; self.size.x = vals[0]; hit = 0.1 }   // (확인용) 1…3 끝까지 민 모습, 4…6 반대쪽
        let dt = clock.step(date); sparks.tick(dt); taps.tick(dt)
        hop += dt; hit += dt; poke += dt; idle += dt
        self.size.step(vals[0], dt, k: 140, c: 11); knob.step(grabs.isEmpty ? 1 : 1.14, dt, k: 300, c: 14); drumS.step(1, dt, k: 300, c: 10); swap.step(1, dt, k: 200, c: 12)
        for i in 0..<3 { chip[i].step(1, dt, k: 380, c: 13) }
        look.x *= 1 - min(1, dt * 1.2); look.y *= 1 - min(1, dt * 1.2)
        for i in rings.indices { rings[i].t += dt }
        rings.removeAll { $0.t > 0.9 }
        if mode == 1 {                                                   // 제자리걸음: 빠르기는 밀대 그대로
            let rate = 0.7 + v * v * 6.3, was = Int(walk)
            walk += rate * dt; dist += rate * bk * 0.62 * dt
            if Int(walk) != was {
                S.knock(.cork, 0.35 + v * 0.3); if v > 0.5 { S.tick(Int(walk) % 2) }; Haptic.buzz(3)
                sparks.add(6, feet.x + (Int(walk) % 2 == 0 ? -1 : 1) * bk * 0.45, feet.y, vx: -40 - v * 140, vy: -20, life: 0.5, size: 0.5 + v * 0.4)
            }
        } else {
            let home = (dist / loop).rounded() * loop                    // 풍경이 제자리로 스르르 돌아온다
            dist += (home - dist) * min(1, dt * 3)
            if mode == 2 { beat += dt; if beat > 0.5 { beat = 0; drum() } }
        }
    }
    private func drum() {
        hit = 0; hitSide = -hitSide; drumS.x = 1 + 0.03 + v * 0.1
        S.drum(110, 0.04 + v * v * 0.96); Haptic.buzz(3 + v * 8)
        rings.append((0, v))
        if v > 0.3 { sparks.add(5, feet.x + hitSide * bk * 1.3, feet.y - bk * 1.6, vx: hitSide * 50, vy: -70 - v * 60, life: 1.0, size: 0.7 + v * 0.9) }
    }

    /// 놀이마다의 그림(가운데 원점, 반지름 1쯤). level: 0 작은 쪽, 1 큰 쪽
    private static func icon(_ d: Pen, _ m: Int, _ level: Int, t: Double) {
        func head(_ x: Double, _ y: Double, _ s: Double) {
            let b = Qc.c(0xa9764a)
            for sg in [-1.0, 1.0] { d.e(x + sg * 0.62 * s, y - 0.62 * s, 0.3 * s, 0.3 * s, b); d.e(x + sg * 0.62 * s, y - 0.62 * s, 0.15 * s, 0.15 * s, Color(hex: 0xe6c79c)) }
            d.e(x, y + 0.03 * s, 0.9 * s, 0.8 * s, Qc.tone(0xa9764a, 0.84)); d.e(x - 0.02 * s, y, 0.88 * s, 0.78 * s, b); d.e(x, y + 0.24 * s, 0.4 * s, 0.3 * s, Color(hex: 0xe6c79c))
            for sg in [-1.0, 1.0] { d.e(x + sg * 0.34 * s, y - 0.12 * s, 0.11 * s, 0.13 * s, .ink); d.e(x + sg * 0.34 * s - 0.04 * s, y - 0.17 * s, 0.04 * s, 0.04 * s, .white) }
            d.e(x, y + 0.12 * s, 0.13 * s, 0.09 * s, Color(hex: 0x4a3a2e))
        }
        switch (m, level) {
        case (0, 0): head(0, 0.3, 0.5)
        case (0, _): head(0, 0.05, 1.0)
        case (1, 0): Things.draw({ var g = d.g; g.translateBy(x: 0, y: 0.6 * d.k); return g }(), .snail, k: d.k * 0.85, a: 0, on: false, t: t)
        case (1, _):
            for (i, y) in [-0.3, 0.1, 0.5].enumerated() { let o = (t * 2 + Double(i) * 0.33).truncatingRemainder(dividingBy: 1); d.r(-1.15 - o * 0.25, y, 0.5, 0.11, 0.05, Color.sky.opacity(0.9 - o * 0.6)) }
            var g = d.g; g.translateBy(x: 0.22 * d.k, y: 0.28 * d.k); g.rotate(by: .radians(0.12))
            WhoSoundPlay.face(Pen(g: g, k: d.k * 0.66), 0, t: t)
        default:
            let s = level == 0 ? 0.5 : 0.92, y0 = level == 0 ? 0.25 : 0.2
            d.r(-0.8 * s, y0 - 0.2 * s, 1.6 * s, 0.85 * s, 0.14 * s, Qc.tone(0xe8604a, 0.84)); d.r(-0.8 * s, y0 - 0.2 * s, 1.3 * s, 0.82 * s, 0.14 * s, .coral)
            for x in [-0.5, 0.0, 0.5] { d.l([((x - 0.12) * s, y0 - 0.02 * s), ((x + 0.12) * s, y0 + 0.5 * s)], .mustard, 0.07 * s) }
            d.e(0, y0 - 0.2 * s, 0.8 * s, 0.26 * s, Color(hex: 0xe0d2b4)); d.e(0, y0 - 0.23 * s, 0.76 * s, 0.22 * s, .cream)
            if level == 1 { for j in 0..<2 { for sg in [-1.0, 1.0] {
                var p = Path(); let rad = d.k * (0.42 + Double(j) * 0.26), a0 = sg > 0 ? -1.15 : .pi + 0.35
                p.addArc(center: CGPoint(x: sg * d.k * 0.55, y: -d.k * 0.3), radius: rad, startAngle: .radians(a0), endAngle: .radians(a0 + 0.8), clockwise: false)
                d.g.stroke(p, with: .color(Color.ink.opacity(0.75 - Double(j) * 0.3)), style: StrokeStyle(lineWidth: d.k * 0.11, lineCap: .round))
            } } }
        }
    }

    private func meadow(_ ctx: GraphicsContext, _ T: Double) {
        let y = hz, f = feet
        ctx.fill(Path(CGRect(x: -BLEED, y: -BLEED, width: W + BLEED * 2, height: H + BLEED * 2)), with: .linearGradient(
            Gradient(colors: [Color(hex: 0xc4e6f4), Color(hex: 0xf4f9f1)]), startPoint: CGPoint(x: 0, y: -BLEED * 0.3), endPoint: CGPoint(x: 0, y: y)))
        let sunP = wide ? CGPoint(x: W * 0.72, y: H * 0.2) : CGPoint(x: W * 0.84, y: chipAt(0).y + kr * 2.6)
        Qc.sun(ctx, sunP.x, sunP.y, u * 0.05, t: T)
        for i in 0..<(big ? 5 : 3) {
            let sp = W + 360, x = sp - (T * (6 + Double(i) * 3) + dist * 0.12 + Double(i) * sp * 0.39).truncatingRemainder(dividingBy: sp) - 180
            Qc.cloud(ctx, x, (wide ? H * 0.14 : chipAt(0).y + kr * 1.9) + H * 0.06 * Double(i % 3), u * (0.045 - 0.007 * Double(i % 3)), 0.85)
        }
        Qc.hill(ctx, W, H, y: y + 4, amp: u * 0.17, phase: 1.0 + dist * 0.0012, Color(hex: 0xc9ebc8), bumps: 1.3)
        Qc.hill(ctx, W, H, y: y + 4, amp: u * 0.08, phase: 4.0 + dist * 0.0028, Color(hex: 0xb2e2b6), bumps: 2.2)
        drawDeco(ctx, T, row: 0)
        ctx.fill(Path(CGRect(x: -BLEED, y: y, width: W + BLEED * 2, height: H - y + BLEED)), with: .linearGradient(
            Gradient(colors: [Color(hex: 0xa7ddae), Color(hex: 0x8fd29c)]), startPoint: CGPoint(x: 0, y: y), endPoint: CGPoint(x: 0, y: H)))
        var path = Path()                                                // 곰이 선 흙길(옆으로 길게)
        path.addRoundedRect(in: CGRect(x: -BLEED, y: f.y - bk * 0.2, width: W + BLEED * 2, height: bk * 0.62), cornerSize: CGSize(width: 20, height: 20))
        ctx.fill(path, with: .color(Color(hex: 0xead9b0, opacity: 0.85)))
        for i in 0..<10 {                                                // 길 위 자갈(걸으면 지나간다)
            let sp = loop, x = sp - (dist + Double(i) * sp / 10).truncatingRemainder(dividingBy: sp) - 180
            ctx.fill(ellipsePath(x, f.y + bk * (0.02 + 0.3 * Double(i % 3) / 2), bk * 0.07, bk * 0.03), with: .color(Color(hex: 0xcfb98a)))
        }
    }
    private func drawDeco(_ ctx: GraphicsContext, _ T: Double, row: Int) {
        let par = row == 0 ? 0.35 : 1.0
        for (i, d) in deco.enumerated() where d.row == row {
            var x = (d.x - dist * par).truncatingRemainder(dividingBy: loop); if x < -180 { x += loop }; if x > loop - 180 { x -= loop }
            guard x > -160, x < W + 160 else { continue }
            if let kind = d.kind {
                if row == 0 { var g = ctx; g.opacity = 0.75; g.thing(kind, x, d.y, k: d.k, t: T, shadow: false) }
                else { Qc.contact(ctx, x, d.y + 2, d.k * 0.9, 0.2); ctx.thing(kind, x, d.y, k: d.k, t: T + Double(i), shadow: false) }
            } else if d.hue % 3 == 0 { Qc.flower(ctx, x, d.y, d.k, [Color.white, Color(hex: 0xf9d862), Color(hex: 0xf0a9b4), Color(hex: 0xc9b6f0)][d.hue % 4], t: T) }
            else { Qc.tuft(ctx, x, d.y, d.k * 1.1, Color(hex: 0x6fc088), t: T) }
        }
    }

    private func drawBear(_ ctx: GraphicsContext, _ T: Double) {
        let f = feet, x = clamp(size.x, -0.08, 1.12)
        let k = bk * (mode == 0 ? 0.42 + 0.88 * x : 0.95) * (0.8 + 0.2 * min(1.2, swap.x))
        let step = walk.truncatingRemainder(dividingBy: 1), side = Int(walk) % 2 == 0 ? -1.0 : 1.0
        let jump = hop < 0.45 ? sin(hop / 0.45 * .pi) * k * 0.3 : 0
        var bear = QcBear()
        bear.look = look; bear.shut = Qc.blink(T, 3); bear.breathe = sin(T * 1.8) * 0.012
        bear.happy = hop < 0.6; bear.tummy = Qc.wobble(poke, dur: 0.6) * 0.1
        var bob = abs(sin(T * 1.6)) * k * 0.015, lean = 0.0, sy = 1.0
        switch mode {
        case 0:
            sy = 1 + clamp(size.v * 0.07, -0.12, 0.14)                    // 커질 때 길쭉, 줄 때 납작
            bear.wide = x > 0.9 ? 0.6 : 0; bear.look.y += (0.5 - x) * 0.6
            if x > 0.85 { bear.armL = 0.9 + sin(T * 3) * 0.1; bear.armR = 0.9 - sin(T * 3) * 0.1 }             // 다 크면 만세
            if x < 0.15 { bear.armL = -0.25; bear.armR = -0.25 }
        case 1:
            let lift = sin(step * .pi)
            bob = lift * k * (0.05 + v * 0.07); lean = side * lift * 0.05
            if side < 0 { bear.footL = lift * (0.14 + v * 0.14) } else { bear.footR = lift * (0.14 + v * 0.14) }
            let sw = sin((walk + (side < 0 ? 0 : 1)) * .pi) * (0.25 + v * 0.45)
            bear.armL = -0.1 + sw; bear.armR = -0.1 - sw
            if v > 0.75 { bear.mouth = 0.5 + sin(T * 9) * 0.3 } else if v < 0.12 { bear.shut = sin(T * 0.9) > -0.3 }
        default:
            let down = max(0, 1 - hit / 0.12), up = Qc.smooth((hit - 0.1) / 0.3) * (0.15 + v * 1.0)
            bear.armsFront = true
            bear.armL = hitSide < 0 ? -0.95 * down + (1 - down) * (-0.6 + up) : -0.6 + (0.15 + v * 1.0) * 0.6
            bear.armR = hitSide > 0 ? -0.95 * down + (1 - down) * (-0.6 + up) : -0.6 + (0.15 + v * 1.0) * 0.6
            bob = down * k * 0.03; bear.wide = v > 0.85 ? 0.5 : 0; bear.ear = v > 0.6 ? Qc.wobble(hit, dur: 0.3, freq: 40) * 0.05 * v : 0
            if v < 0.12 { bear.shut = true }
        }
        Qc.contact(ctx, f.x, f.y + k * 0.03, k * (1.25 - jump / k * 0.5), 0.26)
        for r in rings {                                                 // 소리 물결
            let q = r.t / 0.9, rad = k * (0.6 + q * (0.5 + r.size * 2.6))
            for sg in [-1.0, 1.0] {
                var rp = Path()
                rp.addArc(center: CGPoint(x: f.x, y: f.y - k * 0.5), radius: rad, startAngle: .radians(sg > 0 ? -1.0 : .pi - 0.3), endAngle: .radians(sg > 0 ? 0.3 : .pi + 1.0), clockwise: false)
                ctx.stroke(rp, with: .color(Color.coral.opacity((1 - q) * (0.2 + 0.6 * r.size))), style: StrokeStyle(lineWidth: 3 + r.size * 8, lineCap: .round))
            }
        }
        var g = ctx
        g.translateBy(x: f.x, y: f.y - bob - jump); g.rotate(by: .radians(lean)); g.scaleBy(x: 2 - sy, y: sy)
        g.volume(CGRect(x: -k * 1.4, y: -k * 2.9, width: k * 2.8, height: k * 2.9)) { l in
            bear.draw(Pen(g: l, k: k))
            guard mode == 2 else { return }
            let d = Pen(g: l, k: k), ds = drumS.x                         // 북과 북채
            for sg in [-1.0, 1.0] {
                let hnd = bear.hand(sg), down = hitSide == sg ? max(0, 1 - hit / 0.12) : 0
                let tip = CGPoint(x: hnd.x - sg * (0.12 + down * 0.1), y: hnd.y - 0.45 + down * 0.62)
                d.l([(hnd.x, hnd.y), (tip.x, tip.y)], Color(hex: 0xe6c79c), 0.07); d.e(tip.x, tip.y, 0.09, 0.09, .cream)
            }
            let dd = Pen(g: { var q = l; q.scaleBy(x: ds, y: 2 - ds); return q }(), k: k)
            dd.r(-0.52, -0.58, 1.04, 0.58, 0.1, Qc.tone(0xe8604a, 0.84)); dd.r(-0.52, -0.58, 0.84, 0.56, 0.1, .coral)
            for q in [-0.32, 0.0, 0.32] { dd.l([(q - 0.1, -0.42), (q + 0.1, -0.1)], .mustard, 0.045); dd.l([(q + 0.1, -0.42), (q + 0.2, -0.28)], .mustard, 0.045) }
            dd.r(-0.55, -0.12, 1.1, 0.1, 0.05, Color(hex: 0xb8442f))
            dd.e(0, -0.58, 0.55, 0.17, Color(hex: 0xe0d2b4)); dd.e(0, -0.6, 0.52, 0.15, .cream)
        }
        if mode == 1, v > 0.55 {                                         // 빠를 때 옆으로 지나가는 바람 줄
            for i in 0..<5 {
                let o = (T * (1.5 + v * 2) + Double(i) * 0.21).truncatingRemainder(dividingBy: 1), y = f.y - k * (0.4 + 0.5 * Double(i))
                ctx.fill(Qc.rrect(f.x + k * 1.5 - o * k * 4.5, y, k * (0.5 + v * 0.5), 5, 2.5), with: .color(.white.opacity((v - 0.55) * 1.6 * sin(o * .pi))))
            }
        }
    }

    /// 나무 밀대: 양 끝 그림, 가늘다 굵어지는 홈, 잡는 손잡이
    private func drawSlider(_ ctx: GraphicsContext, _ T: Double) {
        let a = at(0), b = at(1), lo = endIcon(false), hi = endIcon(true), pad = hr * 1.25, tint = Self.tint[mode]
        let rect = wide ? CGRect(x: a.x - pad, y: hi.y - ir - 10, width: pad * 2, height: lo.y - hi.y + ir * 2 + 20) : CGRect(x: lo.x - ir - 10, y: a.y - pad, width: hi.x - lo.x + ir * 2 + 20, height: pad * 2)
        ctx.volume(rect) { l in                                          // 나무판
            l.fill(Path(roundedRect: rect.offsetBy(dx: 0, dy: 5), cornerRadius: pad * 0.7), with: .color(Color(hex: 0xb58a58)))
            l.fill(Path(roundedRect: rect, cornerRadius: pad * 0.7), with: .color(.maple))
        }
        Qc.grain(ctx, rect.insetBy(dx: 8, dy: 6), n: wide ? 7 : 3, seed: 2, o: 0.06)
        let n = wide ? CGPoint(x: 1, y: 0) : CGPoint(x: 0, y: 1), w0 = hr * 0.14, w1 = hr * 0.5
        var groove = Path()                                              // 홈: 작은 쪽은 가늘고 큰 쪽은 굵다
        groove.move(to: CGPoint(x: a.x - n.x * w0, y: a.y - n.y * w0)); groove.addLine(to: CGPoint(x: b.x - n.x * w1, y: b.y - n.y * w1))
        groove.addLine(to: CGPoint(x: b.x + n.x * w1, y: b.y + n.y * w1)); groove.addLine(to: CGPoint(x: a.x + n.x * w0, y: a.y + n.y * w0)); groove.closeSubpath()
        ctx.fill(groove, with: .color(Color(hex: 0xb58a58))); ctx.stroke(groove, with: .color(Color(hex: 0xb58a58)), style: StrokeStyle(lineWidth: 8, lineJoin: .round))
        let nudge = grabs.isEmpty && idle > 5 ? sin((idle - 5) * 3) * 0.035 * min(1, (idle - 5) * 0.5) * (sin(idle * 0.5) > 0 ? 1 : 0) : 0   // 가만히 두면 살짝 흔들며 손짓
        let x = clamp(v + nudge, 0, 1), h = at(x)
        var fill = ctx; fill.clip(to: wide ? Path(CGRect(x: a.x - pad, y: h.y, width: pad * 2, height: a.y - h.y + 20)) : Path(CGRect(x: a.x - 20, y: a.y - pad, width: h.x - a.x + 20, height: pad * 2)))
        fill.fill(groove, with: .color(Qc.c(tint))); fill.stroke(groove, with: .color(Qc.c(tint)), style: StrokeStyle(lineWidth: 4, lineJoin: .round))
        for (i, p) in [lo, hi].enumerated() {                            // 끝 그림
            let on = i == 0 ? v < 0.2 : v > 0.8, s = ir * (i == 0 ? 0.92 : 1.0) * (on ? 1.08 + sin(T * 5) * 0.03 : 1)
            ctx.fill(ellipsePath(p.x, p.y, ir, ir), with: .color(Color(hex: 0xfffdf6, opacity: on ? 0.95 : 0.6)))
            if on { ctx.stroke(ellipsePath(p.x, p.y, ir, ir), with: .color(Qc.c(tint)), lineWidth: 3) }
            var g = ctx; g.clip(to: ellipsePath(p.x, p.y, ir * 1.25, ir * 1.25)); g.translateBy(x: p.x, y: p.y)
            Self.icon(Pen(g: g, k: s * 0.78), mode, i, t: T)
        }
        let r = hr * knob.x                                              // 손잡이
        Qc.contact(ctx, h.x, h.y + r * (0.9 + (knob.x - 1) * 2), r * 1.15, 0.3)
        ctx.volume(CGRect(x: h.x - r, y: h.y - r, width: r * 2, height: r * 2)) { l in
            l.fill(ellipsePath(h.x, h.y + r * 0.1, r, r), with: .color(Qc.tone(tint, 0.72)))
            l.fill(ellipsePath(h.x, h.y, r, r * 0.96), with: .color(Qc.c(tint)))
            l.fill(ellipsePath(h.x, h.y - r * 0.04, r * 0.7, r * 0.66), with: .color(Qc.tone(tint, 1.2)))
            let d = Pen(g: { var q = l; q.translateBy(x: h.x, y: h.y - r * 0.03); if self.wide { q.rotate(by: .radians(-.pi / 2)) }; return q }(), k: r)
            d.p([(-0.52, 0), (-0.2, -0.26), (-0.2, 0.26)], .white.opacity(0.9)); d.p([(0.52, 0), (0.2, -0.3), (0.2, 0.3)], .white)   // 이리저리 밀라는 화살표
            l.fill(ellipsePath(h.x - r * 0.38, h.y - r * 0.5, r * 0.24, r * 0.12, -0.5), with: .color(.white.opacity(0.55)))
        }
    }

    private func drawChips(_ ctx: GraphicsContext, _ T: Double) {
        let a = chipAt(0), b = chipAt(2), pad = kr * 1.32                  // 줄에 매단 나무판 위의 그림 단추 셋
        let rect = wide ? CGRect(x: a.x - pad, y: a.y - pad, width: pad * 2, height: b.y - a.y + pad * 2) : CGRect(x: a.x - pad, y: a.y - pad, width: b.x - a.x + pad * 2, height: pad * 2)
        if !wide { for s in [-1.0, 1.0] { ctx.fill(Path(CGRect(x: rect.midX + s * rect.width * 0.36 - 1.5, y: -BLEED, width: 3, height: rect.minY + BLEED + 6)), with: .color(Color(hex: 0x8a6a4a))) } }
        ctx.volume(rect) { l in
            l.fill(Path(roundedRect: rect.offsetBy(dx: 0, dy: 5), cornerRadius: pad * 0.6), with: .color(Color(hex: 0xb58a58)))
            l.fill(Path(roundedRect: rect, cornerRadius: pad * 0.6), with: .color(.maple))
        }
        Qc.grain(ctx, rect.insetBy(dx: 8, dy: 6), n: wide ? 7 : 3, seed: 5, o: 0.06)
        for m in 0..<3 {
            let c = chipAt(m), on = m == mode, r = kr * chip[m].x * (on ? 1.08 : 0.94)
            Qc.contact(ctx, c.x, c.y + r * 0.95, r * 1.1, on ? 0.28 : 0.18)
            ctx.volume(CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2.2)) { l in
                l.fill(ellipsePath(c.x, c.y + r * 0.12, r, r), with: .color(on ? Qc.tone(Self.tint[m], 0.72) : Color(hex: 0xb58a58)))
                l.fill(ellipsePath(c.x, c.y + (on ? r * 0.05 : 0), r, r), with: .color(on ? Qc.c(Self.tint[m]) : .maple))
                l.fill(ellipsePath(c.x, c.y + (on ? r * 0.05 : 0), r * 0.82, r * 0.82), with: .color(Color(hex: 0xfffdf6, opacity: on ? 1 : 0.55)))
            }
            var g = ctx; g.clip(to: ellipsePath(c.x, c.y + (on ? r * 0.05 : 0), r * 0.82, r * 0.82)); g.translateBy(x: c.x, y: c.y + (on ? r * 0.05 : 0)); g.opacity = on ? 1 : 0.8
            if m == 0 { Self.icon(Pen(g: { var q = g; q.translateBy(x: -r * 0.42, y: r * 0.12); return q }(), k: r * 0.5), 0, 0, t: T); Self.icon(Pen(g: { var q = g; q.translateBy(x: r * 0.22, y: -r * 0.02); return q }(), k: r * 0.5), 0, 1, t: T) }
            else { Self.icon(Pen(g: g, k: r * 0.6), m, 1, t: on ? T : 0) }
        }
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        let T = clock.T
        meadow(ctx, T)
        drawDeco(ctx, T, row: 1)
        taps.draw(ctx)
        drawBear(ctx, T)
        drawDeco(ctx, T, row: 2)
        drawSlider(ctx, T)
        drawChips(ctx, T)
        sparks.draw(ctx)
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        let a = at(0), b = at(1)
        if phase == .ended { grabs.remove(id); return }
        if phase == .moved { if grabs.contains(id) { idle = 0; set(value(p)) }; return }
        idle = 0
        let off = wide ? abs(p.x - a.x) : abs(p.y - a.y)
        let along = wide ? (p.y > b.y - hr * 1.3 && p.y < a.y + hr * 1.3) : (p.x > a.x - hr * 1.3 && p.x < b.x + hr * 1.3)
        if off < max(48, hr * 1.5), along { grabs.insert(id); lastQ = -1; knob.kick(1.5); set(value(p)); return }   // 밀대를 잡는다
        for (i, e) in [endIcon(false), endIcon(true)].enumerated() where hypot(p.x - e.x, p.y - e.y) < max(40, ir * 1.3) {   // 끝 그림: 그쪽 끝으로 간다
            lastQ = -1; S.pop(); set(Double(i)); return
        }
        for m in 0..<3 where hypot(p.x - chipAt(m).x, p.y - chipAt(m).y) < kr * 1.35 {   // 놀이 고르기
            chip[m].x = 0.85; S.click(true); Haptic.buzz(8)
            guard m != mode else { S.glass(PENTA[4 + m * 2], 0.4); return }
            mode = m; rings = []; endSaid = 0; beat = 0.3; lastQ = Int(v * 12); swap = QcSpring(0.4); hop = 0
            S.glass(PENTA[4 + mode * 2], 0.5)
            Say.it(ko: Self.modes[mode].0, en: Self.modes[mode].1)
            sparks.burst(chipAt(m).x, chipAt(m).y, n: 8, speed: 150)
            return
        }
        let k = bk * (mode == 0 ? 0.42 + 0.88 * v : 0.95)
        if abs(p.x - feet.x) < max(50, k * 1.1), p.y < feet.y + 30, p.y > feet.y - max(90, k * 2.8) {   // 곰을 누른다
            hop = 0; poke = 0; Haptic.buzz(6)
            look = CGPoint(x: clamp((p.x - feet.x) / k, -1, 1), y: clamp((p.y - feet.y) / k + 2, -1, 1))
            if mode == 0 { S.boing(pitch(v), 0.7) } else if mode == 1 { S.pop(); S.boing(PENTA[4], 0.4) } else { beat = 0; drum() }
            sparks.hearts(feet.x, feet.y - k * 2.9, n: 2)
            return
        }
        look = CGPoint(x: clamp((p.x - feet.x) / (W * 0.4), -1, 1), y: clamp((p.y - feet.y + k * 2) / (H * 0.3), -1, 1))   // 곰이 그쪽을 본다
        taps.add(p, .white); S.tick(Int.random(in: 0...4)); Haptic.buzz(3)
        if p.y > hz { for j in 0..<3 { sparks.add(4, p.x, p.y, vx: Double(j - 1) * 70, vy: -150, life: 0.6, c: Color(hex: 0x6fc088), size: 0.6) } } else { sparks.add(0, p.x, p.y, vy: -90, life: 0.6, c: .white) }
    }
}

extension Play {
    static let opposites = Play(id: "opposites", name: "크게 작게", hint: "밀대를 밀어 크게, 작게 바꿔요.", make: { OppositesPlay() }) { g, t in
        let s = (sin(t * 1.4) + 1) / 2, k = 9 + 15 * Qc.smooth(s)
        var bear = QcBear(); bear.shut = Qc.blink(t, 1); bear.happy = s > 0.9
        if s > 0.85 { bear.armL = 0.9; bear.armR = 0.9 }
        bear.draw(g.pen(50, 73, k: k))
        let d = g.pen(50, 88, k: 30)
        d.r(-1.3, -0.2, 2.6, 0.4, 0.2, Color(hex: 0xb58a58)); d.r(-1.3, -0.24, 2.6, 0.4, 0.2, .maple)
        d.p([(-1.0, -0.07), (1.0, -0.13), (1.0, 0.05), (-1.0, -0.01)], Color(hex: 0xb58a58))
        d.p([(-1.0, -0.07), (-1.0 + 2 * s, -0.07 - 0.06 * s), (-1.0 + 2 * s, -0.01 + 0.06 * s), (-1.0, -0.01)], .coral)
        d.e(-1.0 + 2.0 * s, -0.02, 0.27, 0.27, Color(hex: 0xb8442f)); d.e(-1.0 + 2.0 * s, -0.05, 0.27, 0.26, .coral); d.e(-1.08 + 2.0 * s, -0.14, 0.08, 0.05, .white.opacity(0.6))
    }
}
