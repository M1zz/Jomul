import SwiftUI

/// 손전등 밤 탐험 — 캄캄한 밤의 뜰. 화면에 댄 손가락이 손전등이다: 뜰을 그린 다음 어둠으로 덮고, 손가락 자리에만 둥글고 부드러운 구멍을 낸다.
/// 숨은 친구(부엉이·유령·달팽이…)는 덤불·바위·통나무 뒤에서 눈만 깜빡이다가, 잠깐 비추고 있으면 고개를 내밀고 깨어나 깔깔 웃으며 제 등불을 켠다.
/// 손을 대지 않으면 반딧불이 한 마리가 작은 불빛을 끌고 뜰을 돌아다니며 여기를 비춰 보라고 알려 준다. 다 찾으면 해가 뜬다.
final class FlashlightPlay: ToyModel {
    private struct Friend { var kind: K; var x: Double, y: Double; var cover: Int; var found = false; var hold = 0.0, t = 9.0 }   // cover: 0 없음, 1 덤불, 2 바위, 3 통나무

    private var clock = Clock(), sparks = Sparks()
    private var W = 0.0, H = 0.0
    private var u: Double { min(W, H, 560) }                              // 아이패드에서도 불빛과 친구는 손 크기 그대로
    private var big: Bool { Qd.big(W, H) }
    private var friends: [Friend] = [], lights: [Int: CGPoint] = [:]
    private var dark = 1.0, dawn = -1.0, round = 0, humT = 0.0, idle = 9.0, guide = 1.0

    private var R: Double { clamp(u * 0.27, 100, 150) }                   // 불빛 반지름
    private var fk: Double { clamp(u * 0.09, 34, 48) }                    // 친구 크기
    private func at(_ f: Friend) -> CGPoint { CGPoint(x: f.x * W, y: f.y * H) }

    private func newRound() {
        var spots: [(Double, Double, Int)] = [(0.14, 0.7, 1), (0.42, 0.66, 0), (0.66, 0.7, 1), (0.86, 0.79, 2), (0.24, 0.9, 3), (0.56, 0.93, 1), (0.82, 0.95, 0), (0.48, 0.8, 2)]
        if big { spots += [(0.06, 0.86, 2), (0.3, 0.76, 1), (0.7, 0.84, 3), (0.94, 0.68, 1)] }
        spots.shuffle()
        let kinds: [K] = [.owl, .ghost, .snail, .frog, .bear, .squirrel, .turtle, .sheep, .chick, .penguin].shuffled()
        let n = big ? 8 : min(6, 4 + round / 2)
        friends = (0..<n).map { Friend(kind: kinds[$0], x: spots[$0].0, y: spots[$0].1, cover: spots[$0].2) }
        if round == 0, Qd.demo > 0 { for i in 0..<(Qd.demo == 1 ? 2 : n) { friends[i].found = true; friends[i].t = 2 }; if Qd.demo == 1 { lights[-1] = CGPoint(x: friends[2].x * W, y: friends[2].y * H - 30); idle = 0 } else { dawn = 1.2 } }   // (확인용)
        else { dawn = -1 }
        round += 1
    }

    private func wake(_ i: Int) {
        friends[i].found = true; friends[i].t = 0
        let p = at(friends[i])
        S.boing(PENTA[5], 0.5); Haptic.buzz(9)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.14) { S.boing(PENTA[7], 0.5) }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.28) { S.boing(PENTA[9], 0.5) }
        sparks.burst(Double(p.x), Double(p.y) - fk, n: 10, speed: 170, colors: [.mustard, .white])
        if friends.allSatisfy({ $0.found }) { dawn = 0; Cheer.win(&sparks, W / 2, H * 0.45) } else { S.glass(PENTA[4 + i % 5], 0.5) }
    }

    /// 길잡이 반딧불이의 자리(아직 못 찾은 친구들 사이를 천천히 돈다)
    private func guideAt(_ T: Double) -> CGPoint { CGPoint(x: W * (0.5 + 0.3 * sin(T * 0.35)), y: H * (0.76 + 0.12 * sin(T * 0.7 + 0.6))) }

    func tick(_ date: Date, _ size: CGSize) {
        W = Double(size.width); H = Double(size.height)
        if friends.isEmpty { newRound() }
        let dt = clock.step(date); sparks.tick(dt)
        idle = lights.isEmpty ? idle + dt : 0
        guide += ((idle > 2.5 && dawn < 0 ? 1 : 0) - guide) * min(1, dt * 2)
        if dawn >= 0 { dawn += dt; if dawn > 4.6 { newRound() } }
        dark += ((dawn >= 0 ? 0 : 1) - dark) * min(1, dt * 1.4)
        for i in friends.indices {
            friends[i].t += dt
            guard !friends[i].found, dawn < 0 else { continue }
            let p = at(friends[i])
            let lit = lights.contains { $0.key >= 0 && hypot(Double($0.value.x - p.x), Double($0.value.y - p.y) - R * 0.25 + fk * 0.8) < R * 0.62 }
            if lit {
                // 비추고 있으면 꼼지락거리다 깨어난다
                if friends[i].hold == 0 { S.tick(i) }
                friends[i].hold += dt; humT += dt
                if humT > 0.16 { humT = 0; S.tick(Int(friends[i].hold * 8)); Haptic.buzz(3) }
                if friends[i].hold > 0.75 { wake(i) }
            } else { friends[i].hold = max(0, friends[i].hold - dt * 2) }
        }
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        let T = clock.T, u = u, fk = fk
        drawGarden(ctx, T)
        // 친구들: 숨을 곳 뒤에 웅크렸다가, 비추면 고개를 내밀고, 깨어나면 폴짝 나온다
        for f in friends.sorted(by: { $0.y < $1.y }) {
            let p = at(f), x = Double(p.x), y = Double(p.y)
            let jh = f.found ? Qd.hop(min(1, f.t / 0.55)) : (up: 0.0, sx: 1.0, sy: 1.0)
            let hop = f.found ? jh.up * fk * 0.8 + (dawn >= 0 ? abs(sin(T * 6 + f.x * 9)) * fk * 0.25 : 0) : 0
            let rise = f.found ? 1.0 : min(1, f.hold / 0.6) * 0.6, sunk = f.cover == 0 ? 0 : (1 - rise) * fk * 0.55
            let wig = f.found ? 0 : sin(T * 30) * min(1, f.hold * 2) * fk * 0.06
            if f.cover == 0 || f.found { Backdrops.shadow(ctx, x, y + fk * 0.04, fk * 0.8) }
            ctx.thing(f.kind, x + wig, y - hop + sunk, k: fk, t: T, a: f.found && f.t < 1 ? f.t : 0, sx: jh.sx, sy: jh.sy, shadow: false)
            cover(ctx, f.cover, x, y, T)
            if f.found { ctx.thing(.lantern, x + fk * 1.25, y + fk * 0.2 + sin(T * 2 + f.x * 7) * 2, k: fk * 0.62, t: T, on: true, shadow: false) }
        }
        if dawn >= 0 {
            let y = H * (0.5 - Qd.ease(dawn / 2.4) * 0.3), s = ctx.pen(W / 2, y, k: clamp(u * 0.09, 34, 50))
            Qd.glow(ctx, W / 2, y, u * 0.4, Qd.C(0xfff3c4), 0.6 * (1 - dark))
            for j in 0..<10 { let a = Double(j) / 10 * TAU + T * 0.4; s.l([(cos(a) * 1.3, sin(a) * 1.3), (cos(a) * 1.75, sin(a) * 1.75)], Qd.C(0xf7b93a), 0.2) }
            s.e(0, 0, 1, 1, .mustard); s.eyes(0, -0.1, 0.35, 0.12); s.smile(0, 0.2, 0.25); s.blush(0, 0.2, 0.6)
        }
        // 어둠: 한 겹에 칠하고 불빛 자리만 지운다(가장자리는 부드럽게)
        var holes: [(x: Double, y: Double, r: Double, o: Double)] = lights.values.map { (Double($0.x), Double($0.y) - R * 0.25, R * (1 + sin(T * 7) * 0.012), 1.0) }
        for f in friends where f.found { holes.append((f.x * W + fk * 0.5, f.y * H - fk * 0.7, R * 0.62 * min(1, f.t * 3) * (1 + sin(T * 3 + f.x * 9) * 0.03), 0.9)) }
        let gp = guideAt(T)
        if guide > 0.02 { holes.append((gp.x, gp.y, R * 0.72 * (1 + sin(T * 2.4) * 0.06), 0.8 * guide)) }
        holes.append((W * 0.82, H * 0.19, max(W, H) * 0.95, 0.2))                                  // 달빛: 달 쪽이 어슴푸레 밝아 숨은 모습의 윤곽이 읽힌다
        var c = ctx
        c.opacity = dark * 0.8
        c.drawLayer { l in
            l.fill(Path(CGRect(x: -BLEED, y: -BLEED, width: W + BLEED * 2, height: H + BLEED * 2)), with: .linearGradient(Gradient(colors: [Qd.C(0x0c112e), Qd.C(0x1a2350)]), startPoint: .zero, endPoint: CGPoint(x: 0, y: H)))
            l.blendMode = .destinationOut
            for h in holes {
                l.fill(ellipsePath(h.x, h.y, h.r, h.r), with: .radialGradient(Gradient(stops: [.init(color: .black.opacity(h.o), location: 0), .init(color: .black.opacity(h.o), location: 0.55), .init(color: .clear, location: 1)]),
                                                                              center: CGPoint(x: h.x, y: h.y), startRadius: 0, endRadius: h.r))
            }
        }
        for h in holes { Qd.glow(ctx, h.x, h.y, h.r, Qd.C(0xfff3c4), 0.1 * h.o * dark) }                       // 따뜻한 불빛 기운
        // 어둠 위: 별, 달, 오두막 창의 불빛, 반딧불이, 깜빡이는 눈(아직 못 찾은 친구의 귀띔)
        for i in 0..<(big ? 90 : 50) {
            let q = Double(i) * 0.618, x = (q * 7.3).truncatingRemainder(dividingBy: 1) * W, y = (q * 3.17).truncatingRemainder(dividingBy: 1) * H * 0.46
            ctx.fill(ellipsePath(x, y, i % 7 == 0 ? 2.6 : 1.5, i % 7 == 0 ? 2.6 : 1.5), with: .color(.white.opacity(dark * (0.3 + 0.5 * abs(sin(T * (0.7 + Double(i % 4) * 0.2) + q * 20))))))
        }
        Qd.moon(ctx, W * 0.82, H * 0.19, r: clamp(u * 0.085, 34, 52), t: T, o: dark)
        let cb = cabin
        Qd.glow(ctx, cb.x - cb.k * 0.39, cb.y - cb.k * 0.52, cb.k * 1.3, Qd.C(0xffe08a), 0.5 * dark)
        ctx.fill(Path(roundedRect: CGRect(x: cb.x - cb.k * 0.6, y: cb.y - cb.k * 0.72, width: cb.k * 0.42, height: cb.k * 0.4), cornerRadius: cb.k * 0.04), with: .color(Qd.C(0xffe08a, dark)))
        for j in 0..<(big ? 12 : 7) {
            let a = Double(j) * 1.7, x = W * (0.5 + 0.45 * sin(T * 0.21 + a * 2.3)), y = H * (0.6 + 0.3 * sin(T * 0.17 + a))
            Qd.glow(ctx, x, y, 8, Qd.C(0xf5e36a), dark * (0.3 + 0.6 * abs(sin(T * 1.3 + a))))
        }
        for (i, f) in friends.enumerated() where !f.found {
            let blink = (T * 0.45 + Double(i) * 0.37).truncatingRemainder(dividingBy: 1)
            guard blink < 0.75 else { continue }
            let o = dark * 0.75 * sin(blink / 0.75 * .pi), ey = f.y * H - fk * (f.cover == 0 ? 1.0 : 0.62)
            for s in [-1.0, 1.0] {
                ctx.fill(ellipsePath(f.x * W + s * fk * 0.24, ey, fk * 0.12, fk * 0.14), with: .color(.white.opacity(o)))
                ctx.fill(ellipsePath(f.x * W + s * fk * 0.24 + sin(T * 0.8 + Double(i)) * fk * 0.03, ey + fk * 0.02, fk * 0.05, fk * 0.07), with: .color(Qd.C(0x0a0e26, o)))
            }
        }
        if guide > 0.02 {                                                // 길잡이 반딧불이: 손짓하듯 맴돈다
            let fx = gp.x + sin(T * 3) * 6, fy = gp.y - R * 0.1 + cos(T * 2.3) * 5
            Qd.glow(ctx, fx, fy, fk * 0.9, Qd.C(0xf5e36a), 0.8 * guide)
            let d = ctx.pen(fx, fy, k: fk * 0.3)
            for s in [-1.0, 1.0] { d.e(s * 0.5, -0.5 - abs(sin(T * 20)) * 0.2, 0.45, 0.28, .white.opacity(0.7 * guide), s * 0.5) }
            d.e(0, 0, 0.5, 0.42, Qd.C(0xf5e36a, guide)); d.eyes(0, -0.05, 0.2, 0.09)
            let ring = (T * 0.7).truncatingRemainder(dividingBy: 1)
            ctx.stroke(ellipsePath(gp.x, gp.y, R * 0.3 * (0.4 + ring), R * 0.3 * (0.4 + ring)), with: .color(Qd.C(0xfff3c4, 0.5 * (1 - ring) * guide)), lineWidth: 3)
        }
        sparks.draw(ctx)
    }

    private var cabin: (x: Double, y: Double, k: Double) { (W * 0.92, H * 0.6, clamp(u * 0.11, 40, 58)) }

    /// 숨을 곳: 친구의 아랫도리를 가린다
    private func cover(_ ctx: GraphicsContext, _ kind: Int, _ x: Double, _ y: Double, _ T: Double) {
        let fk = fk, d = ctx.pen(x, y + fk * 0.1, k: fk)
        switch kind {
        case 1:
            let sw = sin(T * 1.3 + x) * 0.02
            for (dx, r, c) in [(-0.6, 0.5, 0x4fa873), (0.55, 0.55, 0x4fa873), (0.0, 0.62, 0x5fbf7a)] { d.e(dx + sw, -0.36, r, r * 0.75, Qd.C(UInt32(c))) }
            for (dx, dy) in [(-0.5, -0.5), (0.2, -0.6), (0.6, -0.3)] { d.e(dx, dy, 0.08, 0.08, Qd.C(0xe9a6b0)) }
        case 2:
            d.e(0, -0.3, 1.0, 0.5, Qd.C(0x8f97a0)); d.e(-0.25, -0.42, 0.55, 0.3, Qd.C(0xa9b1b8)); d.e(0.5, -0.2, 0.3, 0.2, Qd.C(0x7c848c))
        case 3:
            d.r(-1.1, -0.6, 2.2, 0.6, 0.3, Qd.C(0x8a6238)); d.e(-1.0, -0.3, 0.2, 0.3, Qd.C(0xddb987)); d.e(-1.0, -0.3, 0.1, 0.16, Qd.C(0xb58a58))
            d.l([(-0.5, -0.42), (0.6, -0.42)], Qd.C(0x6f4c2a), 0.05); d.e(0.3, -0.62, 0.16, 0.08, Qd.C(0x5fbf7a))
        default: break
        }
    }

    /// 뜰(불빛이 닿아야 보인다): 언덕 겹겹, 오두막, 나무, 울타리, 꽃과 버섯
    private func drawGarden(_ ctx: GraphicsContext, _ T: Double) {
        let u = u
        Backdrops.outdoor(ctx, W, H, sky: (0x3a4a8c, 0x8a8fc8), ground: (0x8fd3a0, 0x6fbf8c), hz: 0.56)
        Qd.hill(ctx, W, H, y: H * 0.74, amp: u * 0.03, phase: 1.4, waves: 1.8, Qd.C(0x7fca94))
        Qd.hill(ctx, W, H, y: H * 0.88, amp: u * 0.025, phase: 3.0, waves: 1.3, Qd.C(0x72c08a))
        var path = Path(); path.move(to: CGPoint(x: W * 0.9, y: H * 0.62)); path.addCurve(to: CGPoint(x: W * 0.4, y: H + 20), control1: CGPoint(x: W * 0.5, y: H * 0.68), control2: CGPoint(x: W * 0.75, y: H * 0.86))
        ctx.stroke(path, with: .color(Qd.C(0xe8d9b0, 0.7)), style: StrokeStyle(lineWidth: u * 0.07, lineCap: .round))
        let fy = H * 0.61                                                  // 울타리
        for j in 0..<Int(W * 0.62 / (u * 0.07)) { ctx.fill(Path(roundedRect: CGRect(x: Double(j) * u * 0.07, y: fy - u * 0.05, width: u * 0.026, height: u * 0.075), cornerRadius: u * 0.013), with: .color(Qd.C(0xf7efdf))) }
        ctx.fill(Path(CGRect(x: -BLEED, y: fy - u * 0.028, width: BLEED + W * 0.62, height: u * 0.014)), with: .color(Qd.C(0xf7efdf)))
        let cb = cabin
        ctx.thing(.cabin, cb.x, cb.y, k: cb.k, t: T, on: true)
        let tk = clamp(u * 0.13, 50, 72)
        var trees: [(Double, Double, Double, Bool)] = [(0.27, 0.63, 1, false), (0.53, 0.6, 0.8, true), (0.75, 0.62, 0.92, false)]
        if big { trees += [(0.05, 0.62, 0.9, true), (0.4, 0.59, 0.75, false), (0.64, 0.6, 0.7, true)] }
        for (j, t) in trees.enumerated() { ctx.thing(t.3 ? .pine : .tree, W * t.0, H * t.1, k: tk * t.2, t: T + Double(j), on: !t.3) }
        let small: [(K, Double, Double)] = [(.mushroom, 0.36, 0.82), (.flower, 0.08, 0.8), (.flower, 0.95, 0.9), (.mushroom, 0.7, 0.98), (.flower, 0.62, 0.78), (.flower, 0.34, 0.97), (.tent, 0.12, 0.985)]
            + (big ? [(.flower, 0.2, 0.7), (.mushroom, 0.88, 0.72), (.flower, 0.5, 0.88), (.pumpkin, 0.78, 0.74), (.flower, 0.02, 0.95)] : [])
        for (j, s) in small.enumerated() where s.0 != .tent || big || H > W { ctx.thing(s.0, W * s.1, H * s.2, k: clamp(u * 0.05, 19, 28) * (s.0 == .tent ? 2.2 : 1), t: T + Double(j)) }
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        let x = Double(p.x), y = Double(p.y)
        switch phase {
        case .began:
            if dawn >= 0 { S.pop(); sparks.hearts(x, y, n: 1); return }
            lights[id] = p; S.click(true); Haptic.buzz(5)
            // 이미 깨어난 친구를 누르면 또 폴짝
            if let i = friends.indices.first(where: { friends[$0].found && hypot(x - friends[$0].x * W, y - friends[$0].y * H + fk) < max(44, fk * 1.3) }) {
                friends[i].t = 0; S.boing(PENTA[5 + i % 4], 0.45)
            }
        case .moved: if lights[id] != nil { lights[id] = p }
        case .ended: if lights.removeValue(forKey: id) != nil { S.click(false) }
        }
    }
}

extension Play {
    static let flashlight = Play(id: "flashlight", name: "손전등 밤 탐험", hint: "손전등을 비춰 숨은 친구를 찾아요.", make: { FlashlightPlay() }) { g, t in
        // 손전등이 흔들흔들 비추면 불빛 속에서 부엉이가 눈을 뜬다
        let sw = sin(t * 1.3) * 0.22, a = -0.95 + sw, hx = 30.0, hy = 70.0
        let dir = (cos(a), sin(a)), nx = -dir.1, ny = dir.0
        var beam = Path()
        beam.move(to: CGPoint(x: hx + nx * 5, y: hy + ny * 5)); beam.addLine(to: CGPoint(x: hx + dir.0 * 62 + nx * 26, y: hy + dir.1 * 62 + ny * 26))
        beam.addLine(to: CGPoint(x: hx + dir.0 * 62 - nx * 26, y: hy + dir.1 * 62 - ny * 26)); beam.addLine(to: CGPoint(x: hx - nx * 5, y: hy - ny * 5)); beam.closeSubpath()
        g.fill(beam, with: .linearGradient(Gradient(colors: [Qd.C(0xfff3c4, 0.85), Qd.C(0xfff3c4, 0.15)]), startPoint: CGPoint(x: hx, y: hy), endPoint: CGPoint(x: hx + dir.0 * 62, y: hy + dir.1 * 62)))
        let lit = abs(sw) < 0.14
        g.thing(.owl, 66, 50, k: 13, t: t, a: lit ? 0 : 0.2, shadow: false)
        if !lit { g.fill(ellipsePath(66, 40, 13, 16), with: .color(Qd.C(0x1f2a4d, 0.55))) }
        var f = g; f.translateBy(x: hx, y: hy); f.rotate(by: .radians(a + .pi / 2))
        let d = Pen(g: f, k: 10)
        d.r(-0.55, 0.5, 1.1, 2.2, 0.35, Qd.C(0xc9483a)); d.r(-0.55, 0.5, 1.1, 2.0, 0.35, .coral); d.r(-0.3, 1.1, 0.6, 0.5, 0.2, Qd.C(0xfbf6ea))
        d.p([(-0.55, 0.7), (0.55, 0.7), (0.95, -0.3), (-0.95, -0.3)], Qd.C(0xb8c0c6)); d.r(-0.95, -0.55, 1.9, 0.4, 0.15, Qd.C(0x8f9aa3)); d.e(0, -0.5, 0.8, 0.2, Qd.C(0xfff3c4))
    }
}
