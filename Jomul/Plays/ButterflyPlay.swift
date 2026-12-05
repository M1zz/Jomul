import SwiftUI

/// 나비 키우기: 몇 분 만에 보는 나비의 한살이. 손놀림이 단계마다 다르다.
/// 알을 톡톡 쳐서 깨우고 → 잎 더미에서 잎을 끌어다 애벌레에게 먹이고(베어 문 자국, 먹을수록 길고 통통해진다) →
/// 나뭇가지를 눌러 갈 곳을 알려 주면 기어올라 번데기가 되고 → 번데기를 살살 문질러 데우면 갈라지고 →
/// 접힌 날개를 끌어 펴 주면 → 나비가 손가락을 따라 날다가 잎에 새 알을 낳는다.
final class ButterflyPlay: ToyModel {
    private static let wings: [(Color, Color)] = [(.plum, Color(hex: 0xe9a6b0)), (.coral, .mustard), (.sky, Color(hex: 0xfbf6ea)), (Color(hex: 0xf28a3a), .mustard)]
    private var clock = Clock(), sparks = Sparks()
    private var W = 0.0, H = 0.0
    private var u: Double { min(W, H) }
    /// 0 알, 1 먹이기, 2 가지로, 3 번데기 데우기, 4 날개 펴기, 5 날기, 6 알 낳기, 7 떠나기
    private var stage = 0, round = 0
    private var taps = 0, eggWob = 9.0, hasEgg = true
    private var fed = 0, eat = -1.0, bites = 0, catWig = 9.0
    private var drag: (id: Int, p: CGPoint)?
    private var climb = -1.0, spin = 0.0, inch = 0.0
    private var warm = 0.0, rubT = 9.0, spread = 0.0, grab: Int?
    private var bp = CGPoint.zero, finger: [Int: CGPoint] = [:], flown = 0.0, air = 0.0, layT = 0.0, faceR = true

    private var leaf: CGPoint { CGPoint(x: W * 0.5, y: H * 0.58) }
    private var egg: CGPoint { CGPoint(x: leaf.x - u * 0.08, y: leaf.y - u * 0.06) }
    private var twig: CGPoint { CGPoint(x: W * 0.74, y: H * 0.24) }
    private var pupa: CGPoint { CGPoint(x: twig.x, y: twig.y + u * 0.125) }
    private var pile: CGPoint { CGPoint(x: W * 0.2, y: H * 0.88) }
    private var catR: Double { u * (0.024 + Double(fed) * 0.0035) }
    private var cat: CGPoint {
        let home = CGPoint(x: leaf.x + u * 0.06, y: leaf.y - u * 0.05), c = max(0, climb), e = c * c * (3 - 2 * c)
        return CGPoint(x: home.x + (twig.x - home.x) * e, y: home.y + (twig.y + u * 0.03 - home.y) * e)
    }
    private func near(_ p: CGPoint, _ q: CGPoint, _ r: Double) -> Bool { hypot(p.x - q.x, p.y - q.y) < r }
    private func rustle(_ p: CGPoint) {
        S.tick(clamp(Int(p.x / max(1, W) * 6), 0, 6)); Haptic.buzz(3)
        for j in 0..<3 { sparks.add(3, p.x, p.y, vx: Double(j - 1) * 70, vy: -150, life: 0.5, c: Color(hex: 0x6fc98a)) }
    }

    func tick(_ date: Date, _ size: CGSize) {
        W = Double(size.width); H = Double(size.height)
        let dt = clock.step(date); sparks.tick(dt)
        eggWob += dt; catWig += dt; rubT += dt
        switch stage {
        case 1:
            guard eat >= 0 else { break }
            eat += dt
            let b = min(3, Int(eat / 0.35))
            if b > bites { bites = b; S.crunch(0.6); Haptic.buzz(4); sparks.add(3, cat.x + catR * 2, cat.y, vx: 40, vy: -120, life: 0.4, c: Color(hex: 0x8fd39a)) }
            if eat > 1.3 {   // 한 잎 다 먹었다: 조금 더 길고 통통해진다
                eat = -1; bites = 0; fed += 1; catWig = 0; Cheer.good(fed)
                if fed >= 4 { stage = 2; S.bell(PENTA[7], 0.5) }
            }
        case 2:
            guard climb >= 0 else { break }
            if climb < 1 {
                climb = min(1, climb + dt / 2.4); inch += dt
                if inch > 0.3 { inch = 0; S.tick(Int(climb * 6)) }
            } else {
                spin += dt / 1.5; inch += dt
                if inch > 0.25 { inch = 0; S.pluck(PENTA[min(9, Int(spin * 8))], 0.3) }   // 실을 감는다
                if spin >= 1 { spin = 1; stage = 3; warm = 0; Cheer.good(3) }
            }
        case 5:
            air += dt; if !finger.isEmpty { flown += dt }
            let t = finger.values.first.map { CGPoint(x: $0.x, y: $0.y - u * 0.09) } ?? CGPoint(x: W * (0.5 + sin(clock.T * 0.7) * 0.3), y: H * (0.42 + sin(clock.T * 1.1) * 0.14))
            if abs(t.x - bp.x) > 4 { faceR = t.x > bp.x }
            bp.x += (t.x - bp.x) * min(1, dt * 3.5); bp.y += (max(H * 0.14, t.y) - bp.y) * min(1, dt * 3.5)
            if flown > 5 || air > 14 { stage = 6; layT = 0 }
        case 6:   // 잎에 내려앉아 알을 낳는다
            let t = CGPoint(x: egg.x, y: egg.y - u * 0.07)
            bp.x += (t.x - bp.x) * min(1, dt * 3); bp.y += (t.y - bp.y) * min(1, dt * 3)
            guard near(bp, t, 8) else { break }
            layT += dt
            if !hasEgg, layT > 0.4 { hasEgg = true; taps = 0; eggWob = 0; S.pop(); Cheer.good(1); sparks.hearts(egg.x, egg.y - u * 0.1, n: 3) }
            if layT > 1.4 { stage = 7; layT = 0 }
        case 7:   // 나비는 떠나고, 알에서 다시 시작
            layT += dt; bp.x += u * 0.5 * dt; bp.y -= u * 0.45 * dt; faceR = true
            if layT > 1.8 { stage = 0; round += 1; fed = 0; climb = -1; spin = 0; warm = 0; spread = 0; flown = 0; air = 0 }
        default: break
        }
    }

    private func openWings() {
        guard spread >= 1, stage == 4 else { return }
        stage = 5; grab = nil; bp = pupa; flown = 0; air = 0
        Cheer.win(&sparks, pupa.x, pupa.y)
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        let was = finger[id]
        finger[id] = phase == .ended ? nil : p
        switch (stage, phase) {
        case (0, .began) where near(p, egg, max(50, u * 0.16)):   // 알을 톡톡
            taps += 1; eggWob = 0; S.knock(.stone, 0.5); Haptic.buzz(5)
            if taps >= 4 {
                stage = 1; hasEgg = false; catWig = 0; S.crunch(0.7); Cheer.good(0)
                sparks.burst(egg.x, egg.y, n: 8, kind: 4, speed: 150, colors: [Color(hex: 0xfbf6ea), .cream])
            }
        case (1, .began):
            if eat < 0, drag == nil, near(p, pile, max(60, u * 0.2)) { drag = (id, p); S.pop(); Haptic.buzz(4) }
            else if near(p, cat, u * 0.16) { catWig = 0; S.squish(0.6); Haptic.buzz(4) } else { rustle(p) }
        case (1, .moved): if drag?.id == id { drag?.p = p }
        case (1, .ended):
            guard let d = drag, d.id == id else { break }
            drag = nil
            if near(CGPoint(x: p.x, y: p.y - u * 0.08), cat, u * 0.26) { eat = 0; bites = 0; S.squish(0.4) } else { S.boing(PENTA[2], 0.3) }   // 놓치면 잎은 더미로 돌아간다
        case (2, .began):
            if climb < 0, near(p, twig, u * 0.28) || (p.y < twig.y + u * 0.1 && p.x > W * 0.5) { climb = 0; inch = 0; Cheer.good(2) }
            else if near(p, cat, u * 0.16) { catWig = 0; S.squish(0.6); Haptic.buzz(4) } else { rustle(p) }
        case (3, .began), (3, .moved):   // 번데기를 문질러 데운다
            guard near(p, pupa, max(60, u * 0.22)) else { if phase == .began { rustle(p) }; break }
            let before = Int(warm * 8)
            warm += phase == .began ? 0.04 : hypot(p.x - (was?.x ?? p.x), p.y - (was?.y ?? p.y)) / (u * 4)
            rubT = 0
            if Int(warm * 8) > before || phase == .began { S.glass(PENTA[min(9, Int(warm * 9))], 0.4); S.squish(0.25); Haptic.buzz(4) }
            if warm >= 1 {   // 갈라졌다
                stage = 4; spread = 0; S.crunch(0.8); Cheer.good(4)
                sparks.burst(pupa.x, pupa.y, n: 8, kind: 4, speed: 140, colors: [.sage, .mustard])
            }
        case (4, .began):
            if near(p, pupa, u * 0.3) { grab = id; spread = min(1, spread + 0.12); S.boing(PENTA[min(9, Int(spread * 9))], 0.4); Haptic.buzz(4); openWings() } else { rustle(p) }
        case (4, .moved):   // 날개를 바깥으로 끌어 편다
            guard grab == id else { break }
            let s = clamp((hypot(p.x - pupa.x, p.y - pupa.y) - u * 0.05) / (u * 0.2), 0, 1)
            if s > spread { if Int(s * 6) > Int(spread * 6) { S.boing(PENTA[min(9, Int(s * 9))], 0.4); Haptic.buzz(4) }; spread = s; openWings() }
        case (4, .ended): if grab == id { grab = nil }
        case (5, .began): S.glass(PENTA[Int.random(in: 5...9)], 0.35); Haptic.buzz(3); sparks.add(0, p.x, p.y, vy: -60, life: 0.5, c: .mustard, size: 0.6)
        case (_, .began): rustle(p)
        default: break
        }
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        Backdrops.outdoor(ctx, W, H, hz: 0.78, t: clock.T)
        ctx.thing(.flower, W * 0.62, H * 0.93, k: u * 0.045, t: clock.T); ctx.thing(.flower, W * 0.9, H * 0.9, k: u * 0.055, t: clock.T)
        let green = Color(hex: 0x5fbf7a), light = Color(hex: 0x8fd39a), dark = Color(hex: 0x4fa873)
        func leafShape(_ g: GraphicsContext, _ x: Double, _ y: Double, _ r: Double, _ rot: Double, _ c: Color) {
            g.fill(ellipsePath(x, y, r, r * 0.5, rot), with: .color(c))
            var rib = Path(); rib.move(to: CGPoint(x: x - cos(rot) * r, y: y - sin(rot) * r)); rib.addLine(to: CGPoint(x: x + cos(rot) * r * 0.8, y: y + sin(rot) * r * 0.8))
            g.stroke(rib, with: .color(dark.opacity(0.6)), style: StrokeStyle(lineWidth: max(1.5, r * 0.06), lineCap: .round))
        }
        // 나뭇가지(2단계에는 여기로 오라고 반짝인다)
        let tw = twig
        if stage == 2, climb < 0 { let q = 1 + sin(clock.T * 5) * 0.2; ctx.fill(ellipsePath(tw.x, tw.y, u * 0.1 * q, u * 0.1 * q), with: .color(Color.mustard.opacity(0.4))) }
        var branch = Path(); branch.move(to: CGPoint(x: W * 0.5, y: tw.y + u * 0.025)); branch.addQuadCurve(to: CGPoint(x: W + BLEED, y: tw.y - u * 0.05), control: CGPoint(x: tw.x, y: tw.y - u * 0.02))
        ctx.stroke(branch, with: .color(.walnut), style: StrokeStyle(lineWidth: u * 0.03, lineCap: .round))
        leafShape(ctx, W * 0.56, tw.y - u * 0.02, u * 0.05, -0.6 + sin(clock.T * 1.4) * 0.05, green); leafShape(ctx, W * 0.9, tw.y - u * 0.07, u * 0.055, -2.4 + sin(clock.T * 1.2) * 0.05, light)
        // 큰 잎과 줄기, 잎 더미
        let lf = leaf, sway = sin(clock.T * 1.1) * 0.015
        var stem = Path(); stem.move(to: CGPoint(x: lf.x - u * 0.3, y: lf.y)); stem.addQuadCurve(to: CGPoint(x: lf.x - u * 0.2, y: H * 0.86), control: CGPoint(x: lf.x - u * 0.4, y: lf.y + u * 0.1))
        ctx.stroke(stem, with: .color(dark), style: StrokeStyle(lineWidth: u * 0.022, lineCap: .round))
        ctx.volume(CGRect(x: lf.x - u * 0.32, y: lf.y - u * 0.16, width: u * 0.64, height: u * 0.32)) { l in leafShape(l, lf.x, lf.y, u * 0.32, sway, green) }
        let stock = stage == 1 ? 5 - fed - (drag != nil || eat >= 0 ? 1 : 0) : (stage == 0 ? 5 : 1)
        for j in 0..<max(1, stock) { leafShape(ctx, pile.x + Double(j - 2) * u * 0.035, pile.y - Double(j % 2) * u * 0.02, u * 0.085, -0.5 + Double(j) * 0.35 + sin(clock.T * 1.5 + Double(j)) * 0.03, j % 2 == 0 ? light : green) }
        if stage == 1, eat < 0, drag == nil { let q = 1 + sin(clock.T * 4) * 0.15; ctx.stroke(ellipsePath(pile.x, pile.y, u * 0.13 * q, u * 0.07 * q), with: .color(.white.opacity(0.5)), lineWidth: 3) }
        // 알
        if hasEgg {
            let wob = eggWob < 0.4 ? sin(eggWob * 45) * 0.2 * (1 - eggWob / 0.4) : sin(clock.T * 2) * 0.04
            let d = ctx.pen(egg.x, egg.y + u * 0.045, k: u * 0.085).turned(0, 0, wob)
            d.e(0, -0.55, 0.42, 0.55, Color(hex: 0xfbf6ea)); d.e(-0.14, -0.78, 0.1, 0.14, .white)
            if taps >= 1 { d.l([(-0.3, -0.6), (-0.1, -0.72), (0.02, -0.58)], .ink, 0.04) }
            if taps >= 2 { d.l([(0.02, -0.58), (0.2, -0.7), (0.34, -0.55)], .ink, 0.04) }
            if taps >= 3 { d.l([(-0.1, -0.72), (-0.05, -0.95)], .ink, 0.04); d.l([(0.2, -0.7), (0.15, -0.4)], .ink, 0.04) }
        }
        // 번데기(실을 감는 동안 자라난다)
        if (stage == 2 && spin > 0) || stage == 3 || stage == 4 {
            let pu = pupa, shake = rubT < 0.3 ? sin(clock.T * 40) * 0.08 : sin(clock.T * 1.5) * 0.04, sc = stage == 2 ? spin : 1
            var thread = Path(); thread.move(to: tw); thread.addLine(to: CGPoint(x: pu.x, y: pu.y - u * 0.09)); ctx.stroke(thread, with: .color(.white.opacity(0.9)), lineWidth: 2)
            var g = ctx; g.translateBy(x: tw.x, y: tw.y); g.rotate(by: .radians(shake)); g.translateBy(x: 0, y: u * 0.125)
            let d = Pen(g: g, k: u * 0.1 * sc), c = stage == 4 ? Color(hex: 0xd9d4c8) : Color(hex: UInt32(0x4f + Int(warm * 0xa3)) << 16 | UInt32(0xb8 + Int(warm * 0x15)) << 8 | UInt32(0xa0 - Int(warm * 0x60)))
            if stage == 4 { for s in [-1.0, 1.0] { d.e(s * 0.3, -0.5, 0.26, 0.5, c.opacity(0.8), s * 0.5) } }
            else {
                d.e(0, 0, 0.46, 0.92, c); for y in [-0.45, -0.1, 0.25, 0.6] { d.l([(-0.4 + abs(y) * 0.2, y), (0.4 - abs(y) * 0.2, y)], .white.opacity(0.45), 0.05) }
                if warm > 0.55 { d.l([(-0.1, -0.7), (0.1, -0.45), (-0.08, -0.2), (0.1, 0.05 + (warm - 0.55) * 1.2)], .ink, 0.045) }
                if warm > 0.02, rubT < 0.4 { ctx.fill(ellipsePath(pu.x, pu.y, u * 0.14, u * 0.16), with: .color(Color.coral.opacity(0.18))) }
            }
        }
        // 애벌레: 마디가 뒤따라 꿈틀
        if stage == 1 || (stage == 2 && spin < 1) {
            let c = cat, r = catR * (stage == 2 ? 1 - spin * 0.6 : 1), n = 3 + fed, move = eat >= 0 || (climb >= 0 && climb < 1) || catWig < 0.5 ? 1.0 : 0.25
            ctx.volume(CGRect(x: c.x - r * 12, y: c.y - r * 2, width: r * 14, height: r * 4)) { l in
                for i in (0..<n).reversed() {
                    let x = c.x - Double(i) * r * 1.35, y = c.y - abs(sin(clock.T * 6 - Double(i) * 0.9)) * r * 0.5 * move
                    l.fill(ellipsePath(x, y, r, r), with: .color(i % 2 == 0 ? light : green))
                    if i == 0 {
                        let d = Pen(g: l, k: r * 2.2).turned(x / (r * 2.2), y / (r * 2.2), eat >= 0 ? sin(eat * 18) * 0.15 : 0)
                        for s in [-1.0, 1.0] { d.l([(s * 0.15, -0.4), (s * 0.28, -0.72)], .ink, 0.05); d.e(s * 0.28, -0.74, 0.06, 0.06, .coral) }
                        d.eyes(0.08, -0.08, 0.17, 0.07); d.smile(0.1, 0.12, 0.12); d.blush(0.08, 0.1, 0.33)
                    }
                }
            }
            if eat >= 0 {   // 먹는 잎: 베어 문 자국이 늘어난다
                let fx = c.x + r * 1.2 + u * 0.075, fr = u * 0.075
                ctx.drawLayer { l in
                    leafShape(l, fx, c.y, fr, 0.1, light)
                    l.blendMode = .destinationOut
                    for j in 0..<bites { l.fill(ellipsePath(fx - fr * (0.95 - Double(j) * 0.55), c.y - fr * (j % 2 == 0 ? 0.2 : -0.15), fr * 0.42, fr * 0.42), with: .color(.black)) }
                }
            }
        }
        if let d = drag { leafShape(ctx, d.p.x, d.p.y - u * 0.08, u * 0.085, sin(clock.T * 6) * 0.15, light) }
        // 나비
        if stage >= 4 {
            let flying = stage >= 5, at = flying ? bp : CGPoint(x: pupa.x, y: pupa.y + sin(clock.T * 2) * 2)
            let cs = Self.wings[round % Self.wings.count], f = flying ? 0.3 + abs(sin(clock.T * 9)) * 0.7 : max(0.14, spread) * (1 + sin(clock.T * 10) * 0.04 * spread)
            var g = ctx; g.translateBy(x: at.x, y: at.y + (flying ? sin(clock.T * 9) * u * 0.008 : 0)); g.rotate(by: .radians(flying ? (faceR ? 0.25 : -0.25) : 0))
            g.volume(CGRect(x: -u * 0.15, y: -u * 0.12, width: u * 0.3, height: u * 0.24)) { l in
                let d = Pen(g: l, k: u * 0.11)
                for s in [-1.0, 1.0] {
                    d.e(s * 0.56 * f, -0.22, 0.56 * f, 0.6, cs.0, s * 0.3); d.e(s * 0.4 * f, 0.42, 0.4 * f, 0.4, cs.1, s * -0.3)
                    d.e(s * 0.6 * f, -0.3, 0.2 * f, 0.22, cs.1); d.l([(s * 0.05, -0.62), (s * 0.24, -0.98)], .ink, 0.035)
                }
                d.r(-0.08, -0.6, 0.16, 1.15, 0.08, .ink); d.e(0, -0.62, 0.15, 0.15, .ink)
                for s in [-1.0, 1.0] { d.e(s * 0.06, -0.64, 0.035, 0.035, .white) }
            }
            if stage == 4 {   // 바깥으로 끌라는 눈짓
                for s in [-1.0, 1.0] { let q = (clock.T * 0.9).truncatingRemainder(dividingBy: 1); ctx.fill(ellipsePath(at.x + s * u * (0.07 + q * 0.14), at.y - u * 0.02, u * 0.014, u * 0.014), with: .color(.white.opacity(0.8 * (1 - q)))) }
            }
        }
        sparks.draw(ctx)
    }
}

extension Play {
    static let butterfly = Play(id: "butterfly", name: "나비 키우기", hint: "알을 깨우고 애벌레를 먹여 나비로 키워요.", make: { ButterflyPlay() }) { g, t in
        g.fill(ellipsePath(46, 80, 30, 10, -0.1), with: .color(Color(hex: 0x5fbf7a)))
        for i in (0..<4).reversed() { g.fill(ellipsePath(50 - Double(i) * 8, 72 - abs(sin(t * 4 - Double(i) * 0.9)) * 3, 6, 6), with: .color(i % 2 == 0 ? Color(hex: 0x8fd39a) : Color(hex: 0x5fbf7a))) }
        g.pen(50, 72, k: 13).eyes(0.05, -0.05, 0.16, 0.07)
        g.thing(.butterfly, 74 + sin(t) * 5, 44 + cos(t * 1.3) * 4, k: 12, t: t, shadow: false)
    }
}
