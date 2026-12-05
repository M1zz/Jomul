import SwiftUI

/// 나비 키우기: 몇 분 만에 보는 나비의 한살이. 손놀림이 단계마다 다르다.
/// 알을 톡톡 쳐서 깨우고 → 잎 더미에서 잎을 끌어다 애벌레에게 먹이고(베어 문 자국, 먹을수록 길고 통통해진다) →
/// 나뭇가지를 눌러 갈 곳을 알려 주면 기어올라 번데기가 되고 → 번데기를 살살 문질러 데우면 갈라지고 →
/// 접힌 날개를 끌어 펴 주면 → 나비가 손가락을 따라 날다가 잎에 새 알을 낳는다.
final class ButterflyPlay: ToyModel {
    private static let wings: [(Color, Color)] = [(.plum, Color(hex: 0xf7a1b6)), (.coral, .mustard), (.sky, Color(hex: 0xfdf8ea)), (Color(hex: 0xf28a3a), .mustard)]
    private var clock = Clock(), sparks = Sparks()
    private var W = 0.0, H = 0.0
    private var u: Double { min(W, H, 560) * 1.3 }               // 손에 잡히는 크기(아이패드에서도 더 커지지 않는다)
    private var joy = 9.0, lastStage = 0, demoed = false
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
    private var catR: Double { u * (0.03 + Double(fed) * 0.004) }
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
        eggWob += dt; catWig += dt; rubT += dt; joy += dt
        if !demoed {
            demoed = true
            switch Qe.demo {                                    // (확인용) 단계마다 건너뛴다
            case 1: stage = 1; hasEgg = false; fed = 2; eat = 0.6; bites = 1
            case 2: stage = 3; hasEgg = false; fed = 4; climb = 1; spin = 1; warm = 0.7; rubT = 0
            case 3: stage = 4; hasEgg = false; spread = 0.7
            case 4: stage = 5; hasEgg = false; bp = CGPoint(x: W * 0.4, y: H * 0.4); finger[-9] = CGPoint(x: W * 0.36, y: H * 0.46)
            default: break
            }
        }
        if Qe.demo == 1 { eat = min(eat, 0.9) } else if Qe.demo == 4 { flown = 0; air = 0 }
        if stage != lastStage { lastStage = stage; joy = 0 }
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

    // MARK: 그리기

    /// 끝이 뾰족한 잎(가운데 잎맥과 옆 잎맥). r은 반 길이
    private func leafShape(_ g: GraphicsContext, _ x: Double, _ y: Double, _ r: Double, _ rot: Double, _ hex: UInt32, wide w: Double = 0.56) {
        var c = g; c.translateBy(x: x, y: y); c.rotate(by: .radians(rot))
        var p = Path(); p.move(to: CGPoint(x: -r, y: 0))
        p.addCurve(to: CGPoint(x: r, y: 0), control1: CGPoint(x: -r * 0.6, y: -r * w * 1.25), control2: CGPoint(x: r * 0.5, y: -r * w * 1.1))
        p.addCurve(to: CGPoint(x: -r, y: 0), control1: CGPoint(x: r * 0.5, y: r * w * 1.1), control2: CGPoint(x: -r * 0.6, y: r * w * 1.25))
        Qe.solid(c, p, Color(hex: hex), under: max(2, r * 0.05), shade: 0.12)
        var k = c; k.clip(to: p)
        k.fill(Path(CGRect(x: -r, y: -r, width: r * 2, height: r)), with: .color(.white.opacity(0.08)))
        let rib = Qb.dark(hex, 0.16), lw = max(2, r * 0.035)
        var m = Path(); m.move(to: CGPoint(x: -r * 0.95, y: 0)); m.addLine(to: CGPoint(x: r * 0.86, y: 0))
        k.stroke(m, with: .color(rib), style: StrokeStyle(lineWidth: lw * 1.3, lineCap: .round))
        for j in 0..<4 { for sg in [-1.0, 1.0] {
            let bx = -r * 0.6 + Double(j) * r * 0.36
            var s = Path(); s.move(to: CGPoint(x: bx, y: 0)); s.addQuadCurve(to: CGPoint(x: bx + r * 0.3, y: sg * r * w * 0.62), control: CGPoint(x: bx + r * 0.22, y: sg * r * w * 0.2))
            k.stroke(s, with: .color(rib.opacity(0.7)), style: StrokeStyle(lineWidth: lw, lineCap: .round))
        } }
    }

    private func drawGarden(_ ctx: GraphicsContext) {
        let T = clock.T, gy = H * 0.84
        Qe.sky(ctx, W, H, 0xbfe3f2, 0xeef8ea, to: gy)
        Qe.sun(ctx, W * 0.15, H * 0.19, clamp(u * 0.05, 24, 40), t: T)
        Qe.cloud(ctx, W * 0.5 + sin(T * 0.1) * W * 0.1, H * 0.14, clamp(u * 0.04, 18, 30)); Qe.cloud(ctx, W * 0.2 - sin(T * 0.08) * W * 0.08, H * 0.34, clamp(u * 0.03, 14, 24), o: 0.8)
        for i in 0..<8 {                                                         // 멀리 흐릿한 수풀
            let x = Qg.rnd(i, 0.618) * W, y = H * (0.3 + Qg.rnd(i, 0.371) * 0.5), r = u * (0.12 + Qg.rnd(i, 0.27) * 0.12)
            ctx.fill(ellipsePath(x, y, r, r * 0.9), with: .color(Color(hex: i % 2 == 0 ? 0x8fd3a0 : 0xa8dfb4, opacity: 0.22)))
        }
        // 오른쪽 가장자리의 나무 줄기(가지가 여기서 뻗는다)
        let tw = twig, tx = W - u * 0.035
        ctx.fill(Path(CGRect(x: tx, y: -BLEED, width: BLEED + u, height: H + BLEED * 2)), with: .color(Color(hex: 0x9a6a44)))
        ctx.fill(Path(CGRect(x: tx, y: -BLEED, width: u * 0.012, height: H + BLEED * 2)), with: .color(.white.opacity(0.12)))
        for j in 0..<6 { ctx.fill(Path(roundedRect: CGRect(x: tx + u * 0.016, y: H * (0.08 + Double(j) * 0.17), width: 4, height: u * 0.05), cornerRadius: 2), with: .color(Color(hex: 0x7a5236, opacity: 0.5))) }
        Qe.hill(ctx, W, H, y: gy, amp: u * 0.012, len: u * 0.4, phase: 1.2, Color(hex: 0xa6dfae), Color(hex: 0x86cf98))
        for i in 0..<7 {
            let x = W * (0.34 + Qg.rnd(i, 0.618) * 0.6), y = gy + u * 0.03 + Qg.rnd(i, 0.371) * (H - gy)
            if i % 2 == 0 { Qe.tuft(ctx, x, y, clamp(u * 0.03, 12, 20), c: Color(hex: 0x6fc98a), t: T) } else { Qe.flower(ctx, x, y, clamp(u * 0.03, 12, 20), c: [.white, Color(hex: 0xf7a1b6), Color(hex: 0xfbe07a)][i % 3], t: T) }
        }
        // 나뭇가지(2단계에는 여기로 오라고 빛난다)
        if stage == 2, climb < 0 { Qe.glow(ctx, tw.x, tw.y, u * 0.13, .mustard, t: T, o: 0.75) }
        var branch = Path(); branch.move(to: CGPoint(x: W * 0.5, y: tw.y + u * 0.025)); branch.addQuadCurve(to: CGPoint(x: W + 20, y: tw.y - u * 0.05), control: CGPoint(x: tw.x, y: tw.y - u * 0.02))
        ctx.stroke(branch.offsetBy(dx: 0, dy: u * 0.008), with: .color(Color(hex: 0x7a5236)), style: StrokeStyle(lineWidth: u * 0.034, lineCap: .round))
        ctx.stroke(branch, with: .color(Color(hex: 0x9a6a44)), style: StrokeStyle(lineWidth: u * 0.034, lineCap: .round))
        ctx.stroke(branch.offsetBy(dx: 0, dy: -u * 0.008), with: .color(.white.opacity(0.14)), style: StrokeStyle(lineWidth: u * 0.008, lineCap: .round))
        leafShape(ctx, W * 0.56, tw.y - u * 0.035, u * 0.06, -0.6 + sin(T * 1.4) * 0.05, 0x5fbf7a); leafShape(ctx, W * 0.9, tw.y - u * 0.085, u * 0.065, -2.4 + sin(T * 1.2) * 0.05, 0x8fd39a)
        // 지켜보는 달팽이
        let hop = joy < 0.6 ? sin(joy / 0.6 * .pi) * u * 0.03 : 0
        ctx.thing(.snail, W * 0.82, H * 0.955 - hop, k: clamp(u * 0.105, 42, 62), t: T, a: joy < 1 ? joy : 0)
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        let T = clock.T, green: UInt32 = 0x5fbf7a, light: UInt32 = 0x8fd39a, tw = twig
        drawGarden(ctx)
        // 큰 잎과 줄기, 잎 더미
        let lf = leaf, sway = sin(T * 1.1) * 0.015
        var stem = Path(); stem.move(to: CGPoint(x: lf.x - u * 0.3, y: lf.y)); stem.addQuadCurve(to: CGPoint(x: lf.x - u * 0.2, y: H * 0.86), control: CGPoint(x: lf.x - u * 0.4, y: lf.y + u * 0.1))
        ctx.stroke(stem, with: .color(Color(hex: 0x4aa873)), style: StrokeStyle(lineWidth: u * 0.024, lineCap: .round))
        leafShape(ctx, lf.x - u * 0.36, lf.y + u * 0.14, u * 0.09, 2.5 + sway * 2, light)
        Qe.shadow(ctx, lf.x, H * 0.87, u * 0.2, o: 0.035)
        ctx.volume(CGRect(x: lf.x - u * 0.32, y: lf.y - u * 0.16, width: u * 0.64, height: u * 0.32)) { l in leafShape(l, lf.x, lf.y, u * 0.32, sway, green, wide: 0.5) }
        let stock = stage == 1 ? 5 - fed - (drag != nil || eat >= 0 ? 1 : 0) : (stage == 0 ? 5 : 1)
        if stage == 1, eat < 0, drag == nil { Qe.glow(ctx, pile.x, pile.y, u * 0.16, .white, t: T, o: 0.8) }
        Qe.shadow(ctx, pile.x, pile.y + u * 0.04, u * 0.12, o: 0.04)
        for j in 0..<max(1, stock) { leafShape(ctx, pile.x + Double(j - 2) * u * 0.035, pile.y - Double(j % 2) * u * 0.02, u * 0.085, -0.5 + Double(j) * 0.35 + sin(T * 1.5 + Double(j)) * 0.03, j % 2 == 0 ? light : green) }
        // 알
        if hasEgg {
            let wob = eggWob < 0.4 ? sin(eggWob * 45) * 0.2 * (1 - eggWob / 0.4) : sin(T * 2) * 0.04, ek = clamp(u * 0.17, 58, 96)   // 알은 손끝에 걸리게 큼직하게
            if stage == 0 { Qe.glow(ctx, egg.x, egg.y + u * 0.045 - ek * 0.55, ek * 1.1, .white, t: T, o: 0.7) }
            let d = ctx.pen(egg.x, egg.y + u * 0.045, k: ek).turned(0, 0, wob), crack = Color(hex: 0x8a7a66)
            ctx.volume(Qe.box(egg.x, egg.y + u * 0.045 - ek * 0.55, ek * 1.2, ek * 1.5)) { l in
                let e = l.pen(egg.x, egg.y + u * 0.045, k: ek).turned(0, 0, wob)
                Qe.solid(e.g, ellipsePath(0, -0.55 * ek, 0.43 * ek, 0.56 * ek), Color(hex: 0xfdf8ea), under: ek * 0.08, shade: 0.12)
                e.e(-0.15, -0.8, 0.1, 0.15, .white, -0.3); for (sx, sy) in [(0.1, -0.5), (-0.12, -0.3), (0.2, -0.82)] { e.e(sx, sy, 0.035, 0.035, Color(hex: 0xe6d9bd)) }
            }
            if taps >= 1 { d.l([(-0.3, -0.6), (-0.1, -0.72), (0.02, -0.58)], crack, 0.05) }
            if taps >= 2 { d.l([(0.02, -0.58), (0.2, -0.7), (0.34, -0.55)], crack, 0.05) }
            if taps >= 3 { d.l([(-0.1, -0.72), (-0.05, -0.95)], crack, 0.05); d.l([(0.2, -0.7), (0.15, -0.4)], crack, 0.05) }
        }
        // 번데기(실을 감는 동안 자라난다)
        if (stage == 2 && spin > 0) || stage == 3 || stage == 4 {
            let pu = pupa, shake = rubT < 0.3 ? sin(T * 40) * 0.08 : sin(T * 1.5) * 0.04, sc = stage == 2 ? spin : 1
            if stage == 3 { Qe.glow(ctx, pu.x, pu.y, u * (0.15 + warm * 0.06), rubT < 0.4 ? .coral : .white, t: T, o: 0.6) }
            var thread = Path(); thread.move(to: tw); thread.addLine(to: CGPoint(x: pu.x, y: pu.y - u * 0.09)); ctx.stroke(thread, with: .color(.white.opacity(0.95)), style: StrokeStyle(lineWidth: 3, lineCap: .round))
            var g = ctx; g.translateBy(x: tw.x, y: tw.y); g.rotate(by: .radians(shake)); g.translateBy(x: 0, y: u * 0.125)
            let pk = u * 0.1 * sc, d = Pen(g: g, k: pk)
            let c = stage == 4 ? Color(hex: 0xe3ddcf) : Color(hex: Qb.mixHex(0x4fb8a0, 0xf2cd40, warm))
            if stage == 4 { for s in [-1.0, 1.0] { d.e(s * 0.3, -0.5, 0.26, 0.5, c.opacity(0.85), s * 0.5) } }
            else {
                g.volume(CGRect(x: -pk, y: -pk, width: pk * 2, height: pk * 2)) { l in Qe.solid(l, ellipsePath(0, 0, 0.46 * pk, 0.92 * pk), c, under: pk * 0.1, shade: 0.14) }
                for y in [-0.45, -0.1, 0.25, 0.6] { d.l([(-0.38 + abs(y) * 0.2, y), (0.38 - abs(y) * 0.2, y)], .white.opacity(0.45), 0.06) }
                d.e(-0.16, -0.5, 0.08, 0.2, .white.opacity(0.4), 0.2)
                if warm > 0.55 { d.l([(-0.1, -0.7), (0.1, -0.45), (-0.08, -0.2), (0.1, 0.05 + (warm - 0.55) * 1.2)], Color(hex: 0x6a5a3a), 0.055) }
            }
        }
        // 애벌레: 마디가 뒤따라 꿈틀
        if stage == 1 || (stage == 2 && spin < 1) {
            let c = cat, r = catR * (stage == 2 ? 1 - spin * 0.6 : 1), n = 3 + fed, move = eat >= 0 || (climb >= 0 && climb < 1) || catWig < 0.5 ? 1.0 : 0.25
            ctx.volume(CGRect(x: c.x - r * 12, y: c.y - r * 2, width: r * 14, height: r * 4)) { l in
                for i in (0..<n).reversed() {
                    let x = c.x - Double(i) * r * 1.35, y = c.y - abs(sin(T * 6 - Double(i) * 0.9)) * r * 0.5 * move, rr = i == 0 ? r * 1.2 : r
                    if i > 0 { for sg in [-1.0, 1.0] { l.fill(ellipsePath(x + sg * r * 0.35, y + r * 0.9, r * 0.2, r * 0.16), with: .color(Color(hex: 0x4aa873))) } }
                    Qb.ball(l, x, y - (i == 0 ? r * 0.15 : 0), rr, i % 2 == 0 ? light : green, shine: i > 0)
                    if i == 0 {
                        let d = Pen(g: l, k: rr * 2.2).turned(x / (rr * 2.2), (y - r * 0.15) / (rr * 2.2), eat >= 0 ? sin(eat * 18) * 0.15 : 0)
                        for s in [-1.0, 1.0] { d.l([(s * 0.15, -0.4), (s * 0.28, -0.7 + sin(T * 3 + s) * 0.03)], Color(hex: 0x4aa873), 0.06); d.e(s * 0.28, -0.74, 0.07, 0.07, .coral) }
                        if catWig < 0.5 || eat >= 0 { for s in [-1.0, 1.0] { d.l([(0.08 + s * 0.17 - 0.07, -0.05), (0.08 + s * 0.17, -0.12), (0.08 + s * 0.17 + 0.07, -0.05)], .ink, 0.045) } } else { d.eyes(0.08, -0.08, 0.17, 0.075) }
                        if eat >= 0 { d.e(0.1, 0.16, 0.07, 0.05 + abs(sin(eat * 18)) * 0.05, Color(hex: 0x4a3a2e)) } else { d.smile(0.1, 0.12, 0.12) }
                        d.blush(0.08, 0.1, 0.33)
                    }
                }
            }
            if eat >= 0 {   // 먹는 잎: 베어 문 자국이 늘어난다
                let fx = c.x + r * 1.4 + u * 0.075, fr = u * 0.075
                ctx.drawLayer { l in
                    leafShape(l, fx, c.y, fr, 0.1, light)
                    l.blendMode = .destinationOut
                    for j in 0..<bites { l.fill(ellipsePath(fx - fr * (0.95 - Double(j) * 0.55), c.y - fr * (j % 2 == 0 ? 0.2 : -0.15), fr * 0.42, fr * 0.42), with: .color(.black)) }
                }
            } else if stage == 1, let d = drag { Qe.glow(ctx, c.x, c.y, u * 0.12, .mustard, t: T, o: 0.6 * (near(CGPoint(x: d.p.x, y: d.p.y - u * 0.08), c, u * 0.4) ? 1 : 0.4)) }
        }
        if let d = drag { Qe.shadow(ctx, d.p.x, d.p.y + u * 0.02, u * 0.06, o: 0.07); leafShape(ctx, d.p.x, d.p.y - u * 0.08, u * 0.095, sin(T * 6) * 0.15, light) }
        // 나비
        if stage >= 4 {
            let flying = stage >= 5, at = flying ? bp : CGPoint(x: pupa.x, y: pupa.y + sin(T * 2) * 2)
            let cs = Self.wings[round % Self.wings.count], f = flying ? 0.3 + abs(sin(T * 9)) * 0.7 : max(0.14, spread) * (1 + sin(T * 10) * 0.04 * spread)
            var g = ctx; g.translateBy(x: at.x, y: at.y + (flying ? sin(T * 9) * u * 0.008 : 0)); g.rotate(by: .radians(flying ? (faceR ? 0.25 : -0.25) : 0))
            g.volume(CGRect(x: -u * 0.15, y: -u * 0.14, width: u * 0.3, height: u * 0.28)) { l in
                let d = Pen(g: l, k: u * 0.11), k = u * 0.11
                for s in [-1.0, 1.0] {
                    Qe.solid(l, ellipsePath(s * 0.56 * f * k, -0.22 * k, 0.56 * f * k, 0.6 * k, s * 0.3), cs.0, under: k * 0.06, shade: 0.14)
                    Qe.solid(l, ellipsePath(s * 0.4 * f * k, 0.42 * k, 0.4 * f * k, 0.4 * k, s * -0.3), cs.1, under: k * 0.05, shade: 0.12)
                    d.e(s * 0.62 * f, -0.3, 0.2 * f, 0.22, cs.1); d.e(s * 0.62 * f, -0.3, 0.1 * f, 0.11, .white.opacity(0.6)); d.e(s * 0.42 * f, 0.44, 0.13 * f, 0.13, cs.0.opacity(0.7))
                    d.l([(s * 0.05, -0.62), (s * 0.24, -0.98)], Color(hex: 0x3a4055), 0.04); d.e(s * 0.25, -1.0, 0.045, 0.045, Color(hex: 0x3a4055))
                }
                d.r(-0.09, -0.56, 0.18, 1.12, 0.09, Color(hex: 0x3a4055)); d.e(0, -0.62, 0.19, 0.18, Color(hex: 0x3a4055))
                for s in [-1.0, 1.0] { d.e(s * 0.075, -0.65, 0.045, 0.05, .white); d.e(s * 0.08, -0.64, 0.02, 0.025, .ink) }
                d.blush(0, -0.56, 0.15)
            }
            if stage == 4 {   // 바깥으로 끌라는 눈짓: 양옆으로 번지는 둥근 화살표
                let q = (T * 0.9).truncatingRemainder(dividingBy: 1)
                for s in [-1.0, 1.0] { Qe.chevron(ctx, at.x + s * u * (0.1 + q * 0.1), at.y - u * 0.02, clamp(u * 0.035, 14, 22), dir: s, o: sin(q * .pi)) }
            }
        }
        sparks.draw(ctx)
    }
}

extension Play {
    static let butterfly = Play(id: "butterfly", name: "나비 키우기", hint: "알을 깨우고 애벌레를 먹여 나비로 키워요.", make: { QeHost.make { ButterflyPlay() } }) { g, t in
        var leaf = Path(); leaf.move(to: CGPoint(x: 8, y: 80))
        leaf.addCurve(to: CGPoint(x: 86, y: 76), control1: CGPoint(x: 26, y: 62), control2: CGPoint(x: 66, y: 62)); leaf.addCurve(to: CGPoint(x: 8, y: 80), control1: CGPoint(x: 66, y: 92), control2: CGPoint(x: 26, y: 94))
        g.fill(leaf, with: .color(Color(hex: 0x5fbf7a)))
        var rib = Path(); rib.move(to: CGPoint(x: 12, y: 80)); rib.addLine(to: CGPoint(x: 80, y: 77)); g.stroke(rib, with: .color(Color(hex: 0x4aa873)), style: StrokeStyle(lineWidth: 2, lineCap: .round))
        for i in (0..<4).reversed() {                                              // 꿈틀대는 애벌레
            let x = 54 - Double(i) * 9, y = 70 - abs(sin(t * 4 - Double(i) * 0.9)) * 3
            g.fill(ellipsePath(x, y, i == 0 ? 8 : 6.5, i == 0 ? 8 : 6.5), with: .color(i % 2 == 0 ? Color(hex: 0x8fd39a) : Color(hex: 0x6fc98a)))
        }
        let h = g.pen(54, 70 - abs(sin(t * 4)) * 3, k: 16)
        for s in [-1.0, 1.0] { h.l([(s * 0.15, -0.4), (s * 0.28, -0.7)], Color(hex: 0x4aa873), 0.06); h.e(s * 0.28, -0.74, 0.07, 0.07, .coral) }
        h.eyes(0.06, -0.06, 0.17, 0.08); h.smile(0.08, 0.14, 0.12); h.blush(0.06, 0.12, 0.33)
        let f = 0.35 + abs(sin(t * 6)) * 0.65, b = g.pen(76 + sin(t) * 5, 34 + cos(t * 1.3) * 4, k: 15)   // 나비
        for s in [-1.0, 1.0] { b.e(s * 0.56 * f, -0.22, 0.56 * f, 0.6, .plum, s * 0.3); b.e(s * 0.4 * f, 0.42, 0.4 * f, 0.4, Color(hex: 0xf7a1b6), s * -0.3); b.e(s * 0.62 * f, -0.3, 0.2 * f, 0.22, Color(hex: 0xf7a1b6)) }
        b.r(-0.09, -0.56, 0.18, 1.12, 0.09, .ink); b.e(0, -0.62, 0.18, 0.17, .ink)
    }
}
