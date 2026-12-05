import SwiftUI

/// 손전등 밤 탐험 — 캄캄한 밤의 뜰. 화면에 댄 손가락이 손전등이다: 뜰을 그린 다음 어둠으로 덮고, 손가락 자리에만 둥글고 부드러운 구멍을 낸다.
/// 숨은 친구(부엉이·유령·달팽이…)는 불빛 안에서만 보인다. 잠깐 비추고 있으면 깨어나 깔깔 웃고 제 등불을 켜서 계속 보인다.
/// 다 찾으면 해가 뜬다.
final class FlashlightPlay: ToyModel {
    private struct Friend { var kind: K; var x: Double, y: Double; var found = false; var hold = 0.0, t = 9.0 }

    private var clock = Clock(), sparks = Sparks()
    private var W = 0.0, H = 0.0
    private var u: Double { min(W, H) }
    private var friends: [Friend] = [], lights: [Int: CGPoint] = [:]
    private var dark = 1.0, dawn = -1.0, round = 0, humT = 0.0

    private var R: Double { u * 0.27 }             // 불빛 반지름
    private var fk: Double { u * 0.085 }           // 친구 크기
    private func at(_ f: Friend) -> CGPoint { CGPoint(x: f.x * W, y: f.y * H) }

    private func newRound() {
        let spots: [(Double, Double)] = [(0.14, 0.7), (0.4, 0.66), (0.66, 0.7), (0.88, 0.78), (0.26, 0.9), (0.56, 0.92), (0.8, 0.95)].shuffled()
        let kinds: [K] = [.owl, .ghost, .snail, .frog, .bear, .squirrel, .turtle, .sheep, .chick].shuffled()
        friends = (0..<min(6, 4 + round / 2)).map { Friend(kind: kinds[$0], x: spots[$0].0, y: spots[$0].1) }
        dawn = -1; round += 1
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

    func tick(_ date: Date, _ size: CGSize) {
        W = Double(size.width); H = Double(size.height)
        if friends.isEmpty { newRound() }
        let dt = clock.step(date); sparks.tick(dt)
        if dawn >= 0 { dawn += dt; if dawn > 4.6 { newRound() } }
        dark += ((dawn >= 0 ? 0 : 1) - dark) * min(1, dt * 1.4)
        for i in friends.indices {
            friends[i].t += dt
            guard !friends[i].found, dawn < 0 else { continue }
            let p = at(friends[i])
            let lit = lights.values.contains { hypot(Double($0.x - p.x), Double($0.y - p.y) - R * 0.25 + fk * 0.8) < R * 0.62 }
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
        // 뜰(불빛이 닿아야 보인다)
        Backdrops.outdoor(ctx, W, H, hz: 0.55)
        if dawn >= 0 {
            let y = H * (0.52 - min(1, dawn / 2.4) * 0.3), s = ctx.pen(W / 2, y, k: u * 0.09)
            for j in 0..<10 { let a = Double(j) / 10 * TAU + clock.T * 0.4; s.l([(cos(a) * 1.3, sin(a) * 1.3), (cos(a) * 1.75, sin(a) * 1.75)], .mustard, 0.2) }
            s.e(0, 0, 1, 1, .mustard); s.eyes(0, -0.1, 0.35, 0.12); s.smile(0, 0.2, 0.25)
        }
        let T = clock.T
        ctx.thing(.tree, W * 0.27, H * 0.63, k: u * 0.13, t: T); ctx.thing(.pine, W * 0.53, H * 0.6, k: u * 0.1, t: T); ctx.thing(.tree, W * 0.77, H * 0.62, k: u * 0.12, t: T)
        ctx.thing(.mushroom, W * 0.48, H * 0.8, k: u * 0.045, t: T); ctx.thing(.flower, W * 0.1, H * 0.88, k: u * 0.045, t: T)
        ctx.thing(.flower, W * 0.94, H * 0.66, k: u * 0.045, t: T); ctx.thing(.rock, W * 0.7, H * 0.86, k: u * 0.05, t: T)
        for f in friends {
            let p = at(f), x = Double(p.x), y = Double(p.y)
            let hop = f.found ? abs(sin(f.t * 9)) * exp(-f.t * 1.6) * fk * 0.7 + (dawn >= 0 ? abs(sin(T * 6 + f.x * 9)) * fk * 0.25 : 0) : 0
            let wig = f.found ? 0 : sin(T * 30) * min(1, f.hold * 2) * fk * 0.06
            ctx.thing(f.kind, x + wig, y - hop, k: fk, t: T, a: f.found && f.t < 1 ? f.t : 0)
            if f.found { ctx.thing(.lantern, x + fk * 1.25, y + fk * 0.2 + sin(T * 2 + f.x * 7) * 2, k: fk * 0.62, t: T, on: true, shadow: false) }
        }
        // 어둠: 한 겹에 칠하고 불빛 자리만 지운다(가장자리는 부드럽게)
        var holes: [(x: Double, y: Double, r: Double, o: Double)] = lights.values.map { (Double($0.x), Double($0.y) - R * 0.25, R * (1 + sin(T * 7) * 0.012), 1.0) }
        for f in friends where f.found { holes.append((f.x * W + fk * 0.5, f.y * H - fk * 0.7, R * 0.62 * min(1, f.t * 3) * (1 + sin(T * 3 + f.x * 9) * 0.03), 0.9)) }
        var c = ctx
        c.opacity = dark * 0.97
        c.drawLayer { l in
            l.fill(Path(CGRect(x: -BLEED, y: -BLEED, width: W + BLEED * 2, height: H + BLEED * 2)), with: .color(Color(hex: 0x0b1026)))
            l.blendMode = .destinationOut
            for h in holes {
                l.fill(ellipsePath(h.x, h.y, h.r, h.r), with: .radialGradient(Gradient(stops: [.init(color: .black.opacity(h.o), location: 0), .init(color: .black.opacity(h.o), location: 0.55), .init(color: .clear, location: 1)]),
                                                                              center: CGPoint(x: h.x, y: h.y), startRadius: 0, endRadius: h.r))
            }
        }
        // 어둠 위: 달, 반딧불이, 깜빡이는 눈(아직 못 찾은 친구의 귀띔)
        let m = ctx.pen(W * 0.84, H * 0.17, k: u * 0.05)
        m.e(0, 0, 1, 1, Color(hex: 0xf4ecc8, opacity: 0.55 * dark)); m.e(0.4, -0.25, 0.85, 0.85, Color(hex: 0x0b1026, opacity: dark))
        for j in 0..<7 {
            let a = Double(j) * 1.7, x = W * (0.5 + 0.45 * sin(T * 0.21 + a * 2.3)), y = H * (0.5 + 0.32 * sin(T * 0.17 + a))
            ctx.fill(ellipsePath(x, y, 3, 3), with: .color(Color.mustard.opacity(dark * (0.35 + 0.5 * abs(sin(T * 1.3 + a))))))
        }
        for (i, f) in friends.enumerated() where !f.found {
            let blink = (T * 0.5 + Double(i) * 0.37).truncatingRemainder(dividingBy: 1)
            guard blink < 0.7 else { continue }
            let o = dark * 0.5 * sin(blink / 0.7 * .pi)
            for s in [-1.0, 1.0] { ctx.fill(ellipsePath(f.x * W + s * fk * 0.22, f.y * H - fk * 1.0, fk * 0.09, fk * 0.11), with: .color(.white.opacity(o))) }
        }
        sparks.draw(ctx)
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
        let x = 50 + sin(t * 1.2) * 14
        g.fill(Path(roundedRect: CGRect(x: 12, y: 22, width: 76, height: 62), cornerRadius: 16), with: .color(Color(hex: 0x1c2444)))
        g.fill(ellipsePath(x, 56, 24, 24), with: .color(Color(hex: 0xfff3c4)))
        g.thing(.owl, 50, 76, k: 13, t: t, shadow: false)
        var c = g
        c.blendMode = .multiply
        c.fill(Path(roundedRect: CGRect(x: 12, y: 22, width: 76, height: 62), cornerRadius: 16), with: .radialGradient(Gradient(colors: [.white, .white, Color(hex: 0x1c2444)]), center: CGPoint(x: x, y: 56), startRadius: 0, endRadius: 34))
    }
}
