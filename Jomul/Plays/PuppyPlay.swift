import SwiftUI

/// 강아지 돌보기 — 마당의 강아지. 공을 튕겨 던지면(손을 뗄 때의 빠르기 그대로 날아가 통통 튄다) 쫓아가 물고 와서 내려놓는다.
/// 몸을 천천히 쓰다듬으면 발라당 누워 꼬리를 빨리 흔들고 하트, 톡톡 빠르게 찌르면 깽 하고 빙글 돈다.
/// 땅에 손가락을 가만히 대고 있으면 다가와 킁킁 냄새를 맡고, 한참 내버려 두면 잠든다(누르면 깬다).
final class PuppyPlay: ToyModel {
    private struct Finger { var p: CGPoint; var t0: Double; var moved = 0.0, still = 0.0; var onPup = false; var at = 0.0 }

    private var clock = Clock(), sparks = Sparks()
    private var W = 0.0, H = 0.0
    private var u: Double { min(W, H) }
    private var px = 0.0, face = 1.0, state = 0, stT = 0.0, run = 0.0, idleT = 0.0, excite = 0.0, pet = 0.0, started = false, walking = false
    // state: 0 가만히, 1 쫓기, 2 물고 오기, 3 발라당, 4 빙글, 5 킁킁, 6 낮잠
    private var bx = 0.0, by = 0.0, bvx = 0.0, bvy = 0.0, held: Int?, carried = false, fetch = false, homeX = 0.0, lastMove = 0.0
    private var fingers: [Int: Finger] = [:], sniff: Int?, beatT = 0.0

    private var k: Double { u * 0.11 }
    private var gy: Double { H * 0.84 }
    private var r: Double { max(16, u * 0.045) }
    private func now() -> Double { Date().timeIntervalSinceReferenceDate }
    private func yip() { S.boing(640, 0.5); Haptic.buzz(6) }
    private func go(_ s: Int) { state = s; stT = 0 }

    func tick(_ date: Date, _ size: CGSize) {
        W = Double(size.width); H = Double(size.height)
        if !started { started = true; px = W * 0.35; bx = W * 0.68; by = gy - r }
        let dt = clock.step(date); sparks.tick(dt)
        stT += dt; idleT += dt; beatT += dt; excite = max(0, excite - dt)
        for id in fingers.keys { fingers[id]?.still += dt }
        // 공
        if carried { bx = px + face * 1.3 * k; by = gy - 1.05 * k }
        else if held == nil {
            bvy += u * 3.2 * dt; bx += bvx * dt; by += bvy * dt
            if by > gy - r {
                by = gy - r
                if bvy > 90 { S.drop(PENTA[2], min(0.6, bvy / 900)); bvy *= -0.6 } else { bvy = 0 }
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

    private func drawPup(_ ctx: GraphicsContext) {
        let fur = Color(hex: 0xe8b676), dark = Color(hex: 0x9a6a44), T = clock.T
        let moving = walking
        var g = ctx
        let hop = state == 4 ? sin(stT / 0.55 * .pi) * k * 0.7 : (held != nil || excite > 0 ? abs(sin(T * 9)) * k * 0.14 : 0)
        g.translateBy(x: px, y: gy - hop); g.scaleBy(x: face, y: 1)
        if state == 3 || state == 4 {
            g.translateBy(x: 0, y: -0.75 * k)
            g.rotate(by: .radians(state == 3 ? min(1, stT * 5) * .pi + sin(T * 6) * 0.15 : stT / 0.55 * TAU))
            g.translateBy(x: 0, y: 0.75 * k)
        } else if state == 6 { g.scaleBy(x: 1.05, y: 0.72) }
        else if state == 5 { g.rotate(by: .radians(0.16 + sin(T * 14) * 0.04)) }
        else { g.scaleBy(x: 1, y: 1 + sin(T * 2.2) * 0.02) }
        let d = Pen(g: g, k: k)
        let wag = state == 6 ? 1.5 : (state == 3 ? 24 : (excite > 0 || held != nil ? 16 : 6))
        d.turned(-0.72, -0.92, sin(T * wag) * 0.5).l([(0, 0), (-0.45, -0.5)], fur, 0.17)
        for (i, x) in [-0.52, -0.26, 0.3, 0.56].enumerated() {
            let sw = moving ? sin(run + Double(i) * 1.6) * 0.3 : (state == 3 ? sin(T * 9 + Double(i) * 1.3) * 0.18 : 0)
            d.l([(x, -0.45), (x + sw, state == 6 ? -0.2 : -0.04)], i % 2 == 0 ? dark : fur, 0.2)
        }
        d.e(0, -0.75, 0.85, 0.48, fur); d.e(0.05, -0.58, 0.5, 0.24, .cream); d.e(-0.35, -0.95, 0.26, 0.2, dark)
        let hy = state == 6 ? 0.45 : 0.0
        d.e(0.8, -1.3 + hy, 0.48, 0.44, fur); d.e(1.2, -1.18 + hy, 0.27, 0.2, .cream); d.e(1.42, -1.25 + hy, 0.08, 0.07, .ink)
        d.e(0.52, -1.32 + hy, 0.18, 0.36, dark, 0.35 + (moving ? sin(run) * 0.3 : 0))
        if state == 6 || state == 3 { d.l([(0.86, -1.42 + hy), (0.95, -1.36 + hy), (1.04, -1.42 + hy)], .ink, 0.045) }
        else { d.e(0.95, -1.42, 0.07, 0.08, .ink); d.e(0.93, -1.45, 0.025, 0.025, .white) }
        d.e(0.82, -1.16 + hy, 0.1, 0.06, Color(hex: 0xe9867a, opacity: 0.45))
        if state == 3 || excite > 0 { d.e(1.2, -1.02 + hy, 0.08, 0.12, Color(hex: 0xe9867a)) }     // 혀
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        Backdrops.outdoor(ctx, W, H, hz: 0.6)
        ctx.thing(.tree, W * 0.1, H * 0.66, k: u * 0.11, t: clock.T); ctx.thing(.flower, W * 0.9, H * 0.7, k: u * 0.05, t: clock.T)
        ctx.thing(.cloud, W * 0.7, H * 0.2 + sin(clock.T * 0.5) * 4, k: u * 0.07, t: clock.T, shadow: false)
        Backdrops.shadow(ctx, px, gy + k * 0.04, k * 0.9)
        if !carried { Backdrops.shadow(ctx, bx, gy + 3, r * clamp(1 - (gy - by) / (H * 0.6), 0.3, 1)) }
        ctx.volume(CGRect(x: px - k * 1.6, y: gy - k * 2, width: k * 3.2, height: k * 2)) { l in drawPup(l) }
        ctx.thing(.ball, bx, by + r, k: r / 0.6, t: clock.T, shadow: false)
        sparks.draw(ctx)
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        let x = Double(p.x), y = Double(p.y), t = now()
        func onPup() -> Bool { hypot(x - px, y - (gy - 0.85 * k)) < 1.45 * k }
        switch phase {
        case .began:
            idleT = 0
            fingers[id] = Finger(p: p, t0: t, at: t)
            if state == 6 { go(4); yip(); return }                  // 깨우기
            if !carried, held == nil, hypot(x - bx, y - by) < max(46, r * 2.4) {
                held = id; bvx = 0; bvy = 0; S.pop(); Haptic.buzz(5)
            } else if onPup() {
                fingers[id]?.onPup = true; excite = max(excite, 0.6); S.squish(0.45); Haptic.buzz(4)
            } else {
                S.tick(1); sparks.add(0, x, y, vy: -90, life: 0.5, c: .sage, size: 0.6)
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
    static let puppy = Play(id: "puppy", name: "강아지 돌보기", hint: "공을 던져 주고 쓰다듬어 줘요.", make: { PuppyPlay() }) { g, t in
        let d = g.pen(40, 86, k: 22), fur = Color(hex: 0xe8b676), dark = Color(hex: 0x9a6a44)
        d.turned(-0.72, -0.92, sin(t * 10) * 0.5).l([(0, 0), (-0.45, -0.5)], fur, 0.17)
        for x in [-0.5, 0.5] { d.l([(x, -0.45), (x, -0.04)], dark, 0.2) }
        d.e(0, -0.75, 0.85, 0.48, fur); d.e(0.8, -1.3, 0.48, 0.44, fur); d.e(1.2, -1.18, 0.27, 0.2, .cream); d.e(1.42, -1.25, 0.08, 0.07, .ink)
        d.e(0.52, -1.32, 0.18, 0.36, dark, 0.35); d.e(0.95, -1.42, 0.07, 0.08, .ink)
        g.thing(.ball, 84, 86 - abs(sin(t * 3)) * 26, k: 9, t: t, shadow: false)
    }
}
