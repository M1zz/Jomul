import SwiftUI

/// 강아지 돌보기 — 마당의 강아지. 공을 튕겨 던지면(손을 뗄 때의 빠르기 그대로 날아가 통통 튄다) 쫓아가 물고 와서 내려놓는다.
/// 몸을 천천히 쓰다듬으면 발라당 누워 꼬리를 빨리 흔들고 하트, 톡톡 빠르게 찌르면 깽 하고 빙글 돈다.
/// 땅에 손가락을 가만히 대고 있으면 다가와 킁킁 냄새를 맡고, 한참 내버려 두면 잠든다(누르면 깬다).
final class PuppyPlay: ToyModel {
    private struct Finger { var p: CGPoint; var t0: Double; var moved = 0.0, still = 0.0; var onPup = false; var at = 0.0 }

    private var clock = Clock(), sparks = Sparks()
    private var W = 0.0, H = 0.0
    private var u: Double { Qe.unit(W, H) }
    private var gaze = QbGaze(), land = 9.0, ballSpin = 0.0, houseT = 9.0, bowlT = 9.0
    private var px = 0.0, face = 1.0, state = 0, stT = 0.0, run = 0.0, idleT = 0.0, excite = 0.0, pet = 0.0, started = false, walking = false
    // state: 0 가만히, 1 쫓기, 2 물고 오기, 3 발라당, 4 빙글, 5 킁킁, 6 낮잠
    private var bx = 0.0, by = 0.0, bvx = 0.0, bvy = 0.0, held: Int?, carried = false, fetch = false, homeX = 0.0, lastMove = 0.0
    private var fingers: [Int: Finger] = [:], sniff: Int?, beatT = 0.0

    private var wide: Bool { Qg.wide(W, H) }
    private var pad: Bool { Qe.pad(W, H) }
    private var k: Double { clamp(u * 0.17, 56, 90) }
    private var gy: Double { H * (wide ? 0.82 : 0.76) }
    private var hz: Double { H * 0.5 }                     // 풀밭이 시작되는 높이
    private var r: Double { clamp(u * 0.062, 22, 36) }
    private var house: (x: Double, y: Double, s: Double) { (wide ? W * 0.15 : W * 0.25, hz + k * 1.15, clamp(u * 0.3, 96, 170)) }
    private var bowl: (x: Double, y: Double) { (house.x + house.s * (wide ? 0.95 : 0.9), house.y + k * 0.25) }
    private func now() -> Double { Date().timeIntervalSinceReferenceDate }
    private func yip() { S.boing(640, 0.5); Haptic.buzz(6) }
    private func go(_ s: Int) { state = s; stT = 0 }

    func tick(_ date: Date, _ size: CGSize) {
        if started, W > 0, W != Double(size.width) { px *= Double(size.width) / W; bx *= Double(size.width) / W; homeX *= Double(size.width) / W; by = min(by, Double(size.height) * 0.76) }   // 화면이 돌면 자리도 같이 옮긴다
        W = Double(size.width); H = Double(size.height)
        if !started {
            started = true; px = W * 0.4; bx = W * 0.72; by = gy - r
            if Qe.demo == 1 { state = 3; stT = 0.6; beatT = 0.4 }                                         // (확인용) 발라당
            if Qe.demo == 2 { state = 2; carried = true; homeX = W * 0.15; px = W * 0.62; face = -1 }      // (확인용) 공을 물고 온다
            if Qe.demo == 3 { state = 6; idleT = 20 }                                                      // (확인용) 낮잠
        }
        let dt = clock.step(date); sparks.tick(dt)
        stT += dt; idleT += dt; beatT += dt; excite = max(0, excite - dt); gaze.tick(dt); land += dt; houseT += dt; bowlT += dt
        if Qe.demo == 1 { stT = min(stT, 1.5) } else if Qe.demo == 2 { px = W * 0.62 }
        if let f = fingers.values.first { gaze.at(f.p, from: CGPoint(x: px + face * k, y: gy - k * 1.4), reach: k * 4) } else if !carried { gaze.at(CGPoint(x: bx, y: by), from: CGPoint(x: px + face * k, y: gy - k * 1.4), reach: k * 5, hold: 0.3) }
        for id in fingers.keys { fingers[id]?.still += dt }
        // 공
        if carried { bx = px + face * 1.5 * k; by = gy - 1.12 * k }
        else if held == nil {
            bvy += u * 3.2 * dt; bx += bvx * dt; by += bvy * dt; ballSpin += bvx * dt / r
            if by > gy - r {
                by = gy - r
                if bvy > 90 { S.drop(PENTA[2], min(0.6, bvy / 900)); bvy *= -0.6; land = 0 } else { bvy = 0 }
                bvx *= exp(-dt * 2.5)
            }
            if by < H * 0.08 + r, bvy < 0 { by = H * 0.08 + r; bvy *= -0.6 }
            if bx < r, bvx < 0 { bx = r; bvx *= -0.7; S.pop() } else if bx > W - r, bvx > 0 { bx = W - r; bvx *= -0.7; S.pop() }
        }
        // 강아지
        let speed = u * 1.1
        walking = false
        func walk(to x: Double, _ v: Double) -> Bool {
            let d = x - px
            if abs(d) < 4 { return true }
            face = d > 0 ? 1 : -1; px += clamp(d, -v * dt, v * dt); run += dt * 14; walking = true
            return false
        }
        switch state {
        case 0:
            if held != nil { face = bx > px ? 1 : -1 }
            else if fetch { go(1); yip() }
            else if let s = fingers.first(where: { !$0.value.onPup && $0.value.still > 0.6 && Double($0.value.p.y) > H * 0.5 && $0.key != held }) { sniff = s.key; go(5) }
            else if idleT > 14 { go(6) }
        case 1:
            let side = px < bx ? 1.0 : -1.0
            if held != nil { go(0) }
            else if walk(to: bx - side * 0.9 * k, speed), by > gy - 2.2 * k {
                face = side; carried = true; bvx = 0; bvy = 0; go(2); S.squish(0.6); Haptic.buzz(6)
            }
        case 2:
            if walk(to: homeX, speed * 0.8) {       // 물고 와서 톡 내려놓는다
                carried = false; fetch = false; bvx = face * 60; bvy = -160; go(0); yip(); excite = 2; idleT = 0; sparks.hearts(px, gy - k * 1.8, n: 1)
                World.shared.add(1)
            }
        case 3:
            if beatT > 0.5 { beatT = 0; sparks.hearts(px, gy - k * 1.6, n: 1); S.glass(PENTA[Int.random(in: 4...8)], 0.3) }
            if stT > 2.4 { go(0); excite = 1.5 }
        case 4: if stT > 0.55 { go(0); excite = 1 }
        case 5:
            guard let id = sniff, let f = fingers[id] else { go(0); break }
            let side = Double(f.p.x) > px ? 1.0 : -1.0
            if walk(to: Double(f.p.x) - side * 1.5 * k, u * 0.6) { face = side; if beatT > 0.28 { beatT = 0; S.tick(Int.random(in: 0...3)); Haptic.buzz(3) } }
        default:
            if beatT > 1.4 { beatT = 0; sparks.add(2, px + face * k, gy - k * 1.2, vx: face * 10, vy: -45, life: 1.6) }
        }
        px = clamp(px, k * 1.2, W - k * 1.2)
    }

    // MARK: 그리기

    /// 강아지(발밑이 원점, 오른쪽을 본다). 색종이를 겹친 듯 밑면에 그늘이 진다
    private func drawPup(_ ctx: GraphicsContext) {
        let fur: UInt32 = 0xe8b676, F = Color(hex: fur), D = Color(hex: 0xa9764a), far = Color(hex: 0xcf9a5e), N = Color(hex: 0xfdf3e0), T = clock.T
        let moving = walking, belly = state == 3
        var g = ctx
        let hop = state == 4 ? sin(stT / 0.55 * .pi) * k * 0.7 : (held != nil || excite > 0 ? abs(sin(T * 9)) * k * 0.14 : 0)
        g.translateBy(x: px, y: gy - hop); g.scaleBy(x: face, y: 1)
        if state == 3 || state == 4 {
            g.translateBy(x: 0, y: -0.75 * k)
            g.rotate(by: .radians(state == 3 ? Qe.back(stT * 4) * .pi + sin(T * 6) * 0.12 : stT / 0.55 * TAU))
            g.translateBy(x: 0, y: 0.75 * k)
        } else if state == 6 { g.scaleBy(x: 1.05, y: 0.74 + sin(T * 1.6) * 0.02) }
        else if state == 5 { g.rotate(by: .radians(0.16 + sin(T * 14) * 0.04)) }
        else { g.scaleBy(x: 1 - sin(T * 2.2) * 0.012, y: 1 + sin(T * 2.2) * 0.02) }
        let d = Pen(g: g, k: k)
        let wag = state == 6 ? 1.5 : (belly ? 24 : (excite > 0 || held != nil ? 16 : 6))
        let tail = d.turned(-0.76, -0.98, sin(T * wag) * 0.5)
        tail.l([(0, 0), (-0.34, -0.42)], F, 0.22); tail.e(-0.4, -0.5, 0.13, 0.13, N)
        for (i, x) in [-0.56, -0.28, 0.3, 0.58].enumerated() {                                        // 다리와 발
            let sw = moving ? sin(run + Double(i) * 1.6) * 0.3 : (belly ? sin(T * 9 + Double(i) * 1.3) * 0.18 : 0), fy = state == 6 ? -0.2 : -0.08
            d.l([(x, -0.5), (x + sw, fy)], i % 2 == 0 ? far : F, 0.25); d.e(x + sw + 0.05, fy + 0.03, 0.17, 0.1, i % 2 == 0 ? Color(hex: 0xf1dcc0) : N)
        }
        Qe.solid(g, ellipsePath(0, -0.8 * k, 0.92 * k, 0.52 * k), F, under: k * 0.08, shade: 0.12)
        d.e(0.05, -0.62, 0.54, 0.27, N); d.e(-0.36, -1.02, 0.3, 0.2, D)
        d.e(0.5, -1.02, 0.14, 0.32, .coral, 0.5); d.e(0.63, -0.8, 0.075, 0.075, .mustard)                 // 목걸이와 이름표
        let hy = state == 6 ? 0.5 : 0.0, tilt = state == 6 ? 0 : gaze.y * 0.12 * face.magnitude + (state == 5 ? 0.1 : 0)
        let h = Pen(g: d.turned(0.6, -1.2 + hy, tilt).g, k: k)                                           // 머리는 보는 쪽으로 살짝 기운다
        Qe.solid(h.g, ellipsePath(0.24 * k, -0.18 * k, 0.54 * k, 0.48 * k), F, under: k * 0.06, shade: 0.1)
        h.e(0.66, -0.04, 0.32, 0.23, N); h.e(0.9, -0.12, 0.1, 0.08, Color(hex: 0x4a3a2e)); h.e(0.88, -0.14, 0.03, 0.02, .white.opacity(0.6))
        h.turned(-0.06, -0.42, 0.3 + (moving ? sin(run) * 0.3 : sin(T * 1.7) * 0.04) + (excite > 0 ? -0.25 : 0)).e(0, 0.3, 0.2, 0.4, D)
        if state == 6 || belly { h.l([(0.3, -0.26), (0.4, -0.2), (0.5, -0.26)], .ink, 0.05) }
        else if T.truncatingRemainder(dividingBy: 3.4) < 0.12 { h.l([(0.3, -0.25), (0.5, -0.25)], .ink, 0.05) }
        else { h.e(0.4 + gaze.x * face * 0.03, -0.27 + gaze.y * 0.03, 0.085, 0.098, .ink); h.e(0.375 + gaze.x * face * 0.04, -0.305 + gaze.y * 0.04, 0.032, 0.032, .white) }
        h.e(0.28, -0.02, 0.11, 0.07, Color(hex: 0xe9867a, opacity: 0.45))
        if belly || excite > 0 || held != nil { h.e(0.7, 0.16, 0.085, 0.13 + sin(T * 12) * 0.02, Color(hex: 0xee7f8f)); h.l([(0.56, 0.1), (0.7, 0.14), (0.82, 0.08)], Color(hex: 0x4a3a2e), 0.04) }   // 혀
        else { h.l([(0.58, 0.1), (0.7, 0.15), (0.82, 0.09)], Color(hex: 0x4a3a2e), 0.04) }
    }

    /// 개집: 빨간 지붕, 둥근 문, 뼈다귀 문패
    private func drawHouse(_ ctx: GraphicsContext) {
        let hs = house, s = hs.s, wb = Qg.wob(houseT, 0.04, speed: 20, fade: 6)
        Qe.shadow(ctx, hs.x, hs.y + 2, s * 0.62, o: 0.1)
        var g = ctx; g.translateBy(x: hs.x, y: hs.y); g.scaleBy(x: 1 + wb, y: 1 - wb)
        g.volume(CGRect(x: -s * 0.7, y: -s * 1.1, width: s * 1.4, height: s * 1.1)) { l in
            let d = Pen(g: l, k: s)
            Qe.wood(l, CGRect(x: -0.5 * s, y: -0.62 * s, width: s, height: 0.62 * s), radius: s * 0.04, .beech, under: 0)
            var door = Path(roundedRect: CGRect(x: -0.2 * s, y: -0.36 * s, width: 0.4 * s, height: 0.4 * s), cornerRadius: 0)
            door.addEllipse(in: CGRect(x: -0.2 * s, y: -0.56 * s, width: 0.4 * s, height: 0.4 * s))
            l.fill(door, with: .color(Color(hex: 0x5a4636)))
            var c = l; c.clip(to: Path(CGRect(x: -0.5 * s, y: -0.7 * s, width: s, height: 0.7 * s)))
            c.fill(ellipsePath(0, 0.02 * s, 0.24 * s, 0.08 * s), with: .color(Color(hex: 0xf7a1b6)))
            Qe.solid(l, d.path([(-0.66, -0.56), (0, -1.06), (0.66, -0.56), (0.6, -0.48), (-0.6, -0.48)]), .coral, under: s * 0.04)
            d.r(-0.17, -0.82, 0.34, 0.14, 0.07, Color(hex: 0xfdfdfb)); for sg in [-1.0, 1.0] { d.e(sg * 0.16, -0.79, 0.055, 0.055, Color(hex: 0xfdfdfb)); d.e(sg * 0.16, -0.71, 0.055, 0.055, Color(hex: 0xfdfdfb)) }
        }
    }

    private func drawYard(_ ctx: GraphicsContext) {
        let T = clock.T, s = u
        Qg.skyHills(ctx, W, H, hz: hz, t: T)
        Qe.sun(ctx, W * (wide ? 0.58 : 0.2), H * 0.2, clamp(s * 0.06, 22, 40), t: T)
        Qe.tree(ctx, W * (wide ? 0.78 : 0.86), hz + s * 0.03, clamp(s * 0.2, 60, 110), t: T, shadow: false)
        if pad { Qe.tree(ctx, W * 0.5, hz + s * 0.02, 84, t: T, leaf: 0x7ccf9f, shadow: false) }
        Qe.hill(ctx, W, H, y: hz + s * 0.02, amp: s * 0.012, len: s * 0.5, phase: 0.6, Color(hex: 0xa6dfae), Color(hex: 0x86cf98))
        Qe.fence(ctx, -BLEED, W + BLEED, hz + s * 0.04, clamp(s * 0.1, 34, 56))
        for i in 0..<(pad ? 14 : 8) {
            let x = Qg.rnd(i, 0.618) * W, y = hz + s * 0.12 + Qg.rnd(i, 0.371) * (H - hz - s * 0.1)
            if i % 2 == 0 { Qe.tuft(ctx, x, y, clamp(s * 0.035, 12, 20), c: Color(hex: 0x6fc98a), t: T) }
            else { Qe.flower(ctx, x, y, clamp(s * 0.03, 11, 17), c: [.white, Color(hex: 0xf7a1b6), Color(hex: 0xfbe07a)][i % 3], t: T) }
        }
        drawHouse(ctx)
        // 밥그릇
        let b = bowl, q = 1 + Qg.wob(bowlT, 0.12, speed: 20, fade: 6), d = ctx.pen(b.x, b.y, k: k * 0.5 * q)
        Qe.shadow(ctx, b.x, b.y, k * 0.5, o: 0.1)
        d.e(0, -0.42, 0.78, 0.2, Color(hex: 0x9a6a44)); for j in [-1.0, 0.0, 1.0] { d.e(j * 0.3, -0.5, 0.17, 0.13, Color(hex: 0xc99a62)) }
        Qe.solid(d.g, d.path([(-0.86, -0.42), (0.86, -0.42), (0.98, 0), (-0.98, 0)]), Color(hex: 0x8ecbe8), under: k * 0.05); d.r(-0.86, -0.46, 1.72, 0.1, 0.05, Color(hex: 0xd3ecf5))
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        drawYard(ctx)
        Qe.shadow(ctx, px, gy + k * 0.04, k * 1.0, o: 0.12)
        let high = clamp((gy - by) / (H * 0.6), 0, 0.7)
        if !carried { Qe.shadow(ctx, bx, gy + 3, r * (1 - high), o: 0.12) }
        ctx.volume(CGRect(x: px - k * 1.8, y: gy - k * 2.2, width: k * 3.6, height: k * 2.3)) { l in drawPup(l) }
        // 공(구르면 줄무늬가 돈다, 땅에 닿으면 납작)
        let sq = held == nil && !carried ? Qg.wob(land, 0.2, speed: 22, fade: 9) : 0
        var bg = ctx; bg.translateBy(x: bx, y: by + r * sq); bg.scaleBy(x: (1 + sq) * (held != nil ? 1.12 : 1), y: (1 - sq) * (held != nil ? 1.12 : 1))
        bg.volume(CGRect(x: -r, y: -r, width: r * 2, height: r * 2)) { l in
            Qb.ball(l, 0, 0, r, Qb.coral)
            var c = l; c.clip(to: ellipsePath(0, 0, r, r)); c.rotate(by: .radians(ballSpin))
            c.fill(Path(CGRect(x: -r, y: -r * 0.22, width: r * 2, height: r * 0.44)), with: .color(Color(hex: 0xfdf3e0)))
            c.fill(ellipsePath(0, 0, r * 0.3, r * 0.3), with: .color(.mustard))
            l.fill(ellipsePath(-r * 0.38, -r * 0.42, r * 0.2, r * 0.11, -0.6), with: .color(.white.opacity(0.6)))
        }
        if state == 6 { for j in 0..<2 { let f = (clock.T * 0.4 + Double(j) * 0.5).truncatingRemainder(dividingBy: 1); Qg.twinkle(ctx, px + face * k * (1.2 + f * 0.5), gy - k * (1.3 + f * 1.2), k * 0.12 * (1 - f) + 3, .white.opacity(1 - f), t: 0) } }
        sparks.draw(ctx)
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        let x = Double(p.x), y = Double(p.y), t = now()
        func onPup() -> Bool { hypot(x - px, y - (gy - 0.95 * k)) < 1.55 * k }
        switch phase {
        case .began:
            idleT = 0
            fingers[id] = Finger(p: p, t0: t, at: t)
            if state == 6 { go(4); yip(); return }                  // 깨우기
            if !carried, held == nil, hypot(x - bx, y - by) < max(48, r * 2.2) {
                held = id; bvx = 0; bvy = 0; S.pop(); Haptic.buzz(5)
            } else if onPup() {
                fingers[id]?.onPup = true; excite = max(excite, 0.6); S.squish(0.45); Haptic.buzz(4)
            } else if hypot(x - house.x, y - (house.y - house.s * 0.45)) < house.s * 0.55 {
                houseT = 0; S.knock(.wood, 0.6); Haptic.buzz(5); if state == 0 { face = x > px ? 1 : -1 }      // 개집을 똑똑
            } else if hypot(x - bowl.x, y - bowl.y) < max(44, k * 0.7) {
                bowlT = 0; S.crunch(0.5); Haptic.buzz(4); sparks.burst(bowl.x, bowl.y - k * 0.3, n: 5, speed: 120, colors: [Color(hex: 0xc99a62), Color(hex: 0x9a6a44)])
            } else {
                S.tick(1); for j in 0..<3 { sparks.add(3, x, y, vx: Double(j - 1) * 60, vy: -150, life: 0.5, c: Color(hex: 0x6fc98a)) }
                if state == 0 { face = x > px ? 1 : -1 }
            }
        case .moved:
            guard var f = fingers[id] else { return }
            let d = hypot(x - Double(f.p.x), y - Double(f.p.y)), dtm = max(0.004, t - f.at)
            if held == id {
                bvx = bvx * 0.5 + (x - Double(f.p.x)) / dtm * 0.5; bvy = bvy * 0.5 + (y - Double(f.p.y)) / dtm * 0.5
                bx = clamp(x, r, W - r); by = min(gy - r, y - r * 0.6); lastMove = t
            } else if f.onPup, onPup(), state != 4, d / dtm < 700 {
                // 천천히 쓰다듬기
                pet += d / (k * 5); idleT = 0
                if state == 3 { stT = min(stT, 1.2) }
                else if pet >= 1, state == 0 || state == 5 { pet = 0; go(3); beatT = 9; S.boing(520, 0.4); Haptic.buzz(8) }
                else if pet.truncatingRemainder(dividingBy: 0.25) < d / (k * 5) { S.squish(0.25); excite = max(excite, 0.5) }
            }
            f.moved += d; if d > 3 { f.still = 0 }
            f.p = p; f.at = t; fingers[id] = f
        case .ended:
            guard let f = fingers.removeValue(forKey: id) else { return }
            if sniff == id { sniff = nil }
            if held == id {
                held = nil
                if t - lastMove > 0.12 { bvx = 0; bvy = 0 }
                let v = hypot(bvx, bvy), m = min(1, u * 5 / max(1, v))
                bvx *= m; bvy *= m; fetch = true; homeX = clamp(bx, k * 1.5, W - k * 1.5)
                if v > 200 { S.boing(PENTA[3], 0.35) }
            } else if f.onPup, t - f.t0 < 0.28, f.moved < 14, state == 0 || state == 5 || state == 3 {
                go(4); yip(); pet = 0                                // 톡 찌르면 깽, 빙글
                sparks.burst(px, gy - k, n: 6, speed: 150)
            }
        }
    }
}

extension Play {
    static let puppy = Play(id: "puppy", name: "강아지 돌보기", hint: "공을 던져 주고 쓰다듬어 줘요.", make: { QeHost.make { PuppyPlay() } }) { g, t in
        let d = g.pen(38, 86, k: 23), F = Color(hex: 0xe8b676), D = Color(hex: 0xa9764a), N = Color(hex: 0xfdf3e0)
        let tail = d.turned(-0.76, -0.98, sin(t * 10) * 0.5); tail.l([(0, 0), (-0.34, -0.42)], F, 0.22); tail.e(-0.4, -0.5, 0.13, 0.13, N)
        for (i, x) in [-0.56, -0.28, 0.3, 0.58].enumerated() { d.l([(x, -0.5), (x, -0.08)], i % 2 == 0 ? D : F, 0.25); d.e(x + 0.05, -0.05, 0.17, 0.1, i % 2 == 0 ? D : N) }
        d.e(0, -0.8, 0.92, 0.52, F); d.e(0.05, -0.62, 0.54, 0.27, N); d.e(-0.36, -1.02, 0.3, 0.2, D); d.e(0.5, -1.02, 0.14, 0.32, .coral, 0.5); d.e(0.63, -0.8, 0.075, 0.075, .mustard)
        d.e(0.84, -1.38, 0.54, 0.48, F); d.e(1.26, -1.24, 0.32, 0.23, N); d.e(1.5, -1.32, 0.1, 0.08, .ink)
        d.e(0.5, -1.36, 0.2, 0.4, D, 0.3 + sin(t * 3) * 0.06); d.e(1.0, -1.47, 0.085, 0.098, .ink); d.e(0.975, -1.5, 0.032, 0.032, .white)
        d.e(0.88, -1.22, 0.11, 0.07, Color(hex: 0xe9867a, opacity: 0.45)); d.e(1.3, -1.04, 0.085, 0.13, Color(hex: 0xee7f8f))
        let by = 86 - 9 - abs(sin(t * 3)) * 28                                   // 통통 튀는 공
        g.fill(ellipsePath(84, by, 9, 9), with: .color(.coral)); g.fill(Path(CGRect(x: 75, y: by - 2, width: 18, height: 4)), with: .color(N)); g.fill(ellipsePath(81, by - 4, 2, 1.2), with: .color(.white.opacity(0.7)))
    }
}
