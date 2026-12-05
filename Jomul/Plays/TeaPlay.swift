import SwiftUI

/// 차 마시기(소꿉 찻잔 세트): 풀밭 소풍 식탁에 봉제 인형 손님 셋이 앉아 있다. 찻주전자를 들어 찻잔 위로 가져가면 기울어지며
/// 들고 있는 동안 졸졸 따라지고(잔이 차오르고 김이 난다), 각설탕을 넣으면 퐁, 숟가락을 잔에 넣고 빙글빙글 돌리면 땡그랑 저어진다.
/// 과자 접시의 과자를 손님에게 건네면 냠냠 먹고, 손님은 차를 홀짝 마신 뒤 고맙다고 운다. 잔 둘을 끌어 맞대면 짠!
/// 빈 잔의 손님은 더 달라고 주전자 그림을 떠올린다. 순서도 정답도 없다.
final class TeaPlay: ToyModel {
    private struct Cup { var level = 0.0, sugar = 0, stirred = 0.0, swirl = 0.0, sweet = false, quiet = 0.0, sip = -1.0, sips = 0, off = CGPoint.zero, bump = N1Spring(), empty = 0.0, asked = false, cakes = 0 }
    private struct Drag { var kind: Int, n: Int; var p: CGPoint, start: CGPoint; var moved = false; var ang = 0.0, turn = 0.0 }   // 0 주전자, 1 설탕, 2 숟가락, 3 과자, 4 찻잔
    private struct Fly { var kind: Int, n: Int, to: Int; var a: CGPoint, b: CGPoint; var t = 0.0 }

    private static let band: [Color] = [.coral, .sage, .mustard]
    private static let tea = Color(hex: 0xc9853f)

    private var clock = Clock(), sparks = Sparks()
    private var W = 0.0, H = 0.0, started = false
    private var cups = [Cup(), Cup(), Cup()], guests = [N1Friend(1), N1Friend(0), N1Friend(2)]
    private var drags: [Int: Drag] = [:], flies: [Fly] = []
    private var pot = CGPoint.zero, tilt = N1Spring(), pouring = -1, pourTick = 0.0, auto: (cup: Int, t: Double)?, lid = 9.0
    private var spoon = CGPoint.zero, stirring = -1, cakes = [0.0, 0.0, 0.0, 0.0], clinkT = 9.0, doneT = -1.0, steamT = 0.0

    // MARK: 자리
    private var u: Double { N1.unit(W, H) }
    private var tall: Bool { H > W }
    private var pad: Bool { N1.pad(W, H) }
    private var tableY: Double { H * (tall ? 0.4 : 0.44) }
    private var sw: Double { min(W, 700) }
    private var k: Double { min(u * 0.15, (tableY - H * 0.12) / 2.5, 86) }
    private var cw: Double { clamp(u * 0.2, 64, 100) }
    private var ps: Double { clamp(u * 0.3, 96, 150) }
    private func seat(_ i: Int) -> CGPoint { CGPoint(x: W / 2 + Double(i - 1) * min(sw * 0.31, 250), y: tableY) }
    private func face(_ i: Int) -> CGPoint { CGPoint(x: seat(i).x, y: tableY - k * 1.42) }
    private func saucer(_ i: Int) -> CGPoint { CGPoint(x: seat(i).x, y: tableY + cw * 0.78) }
    private var below: Double { H - tableY }
    private var potHome: CGPoint { tall ? CGPoint(x: W / 2 - sw * 0.23, y: tableY + below * 0.56) : CGPoint(x: W / 2 - min(W * 0.4, 460), y: tableY + below * 0.56) }
    private var cakeHome: CGPoint { tall ? CGPoint(x: W / 2 + sw * 0.23, y: tableY + below * 0.57) : CGPoint(x: W / 2 + min(W * 0.4, 460), y: tableY + below * 0.56) }
    private var sugarHome: CGPoint { tall ? CGPoint(x: W / 2 - sw * 0.2, y: tableY + below * (pad ? 0.8 : 0.87)) : CGPoint(x: W / 2 - min(W * 0.15, 170), y: tableY + below * 0.8) }
    private var spoonHome: CGPoint { tall ? CGPoint(x: W / 2 + sw * 0.2, y: tableY + below * (pad ? 0.8 : 0.87)) : CGPoint(x: W / 2 + min(W * 0.15, 170), y: tableY + below * 0.8) }
    private func cake(_ j: Int) -> CGPoint { CGPoint(x: cakeHome.x + (Double(j % 2) - 0.5) * ps * 0.44, y: cakeHome.y + (Double(j / 2) - 0.5) * ps * 0.3 - 6) }
    private func cupAt(_ i: Int) -> CGPoint {
        let s = saucer(i), c = cups[i]
        if c.sip >= 0 { let e = sin(min(1, c.sip / 1.3) * .pi), f = face(i); return CGPoint(x: s.x + (f.x - s.x) * e, y: s.y + (f.y + k * 0.62 - s.y) * min(1, e * 1.15)) }
        return CGPoint(x: s.x + c.off.x, y: s.y + c.off.y - c.bump.x * 6)
    }
    private var spout: CGPoint { CGPoint(x: pot.x - ps * 0.58 * cos(tilt.x) - ps * 0.12 * sin(tilt.x), y: pot.y + ps * 0.58 * sin(tilt.x) - ps * 0.12 * cos(tilt.x)) }
    private func cupNear(_ p: CGPoint, _ f: Double) -> Int? { (0..<3).filter { cups[$0].sip < 0 }.min { hypot(p.x - cupAt($0).x, p.y - cupAt($0).y) < hypot(p.x - cupAt($1).x, p.y - cupAt($1).y) }.flatMap { hypot(p.x - cupAt($0).x, p.y - cupAt($0).y) < cw * f ? $0 : nil } }

    // MARK: 흐름
    func tick(_ date: Date, _ size: CGSize) {
        W = size.width; H = size.height
        if !started {
            started = true; pot = potHome; spoon = spoonHome
            if N1.demo > 0 {
                cups[0].level = 0.9; cups[0].sugar = 2; cups[1].level = 0.5; cups[1].sips = 1; cups[2].asked = true; cups[2].empty = 9; cups[0].quiet = -9; cups[1].quiet = -9
                if N1.demo == 1 { drags[-1] = Drag(kind: 0, n: 0, p: CGPoint(x: saucer(1).x + ps * 0.6, y: saucer(1).y - cw * 0.9), start: .zero, moved: true) }
                if N1.demo == 2 { cups[0].sip = 0.5; drags[-1] = Drag(kind: 2, n: 0, p: CGPoint(x: saucer(1).x + 8, y: saucer(1).y - cw * 0.2), start: .zero, moved: true) }
            }
        }
        let dt = clock.step(date), T = clock.T
        sparks.tick(dt); clinkT += dt; lid += dt
        for i in 0..<3 { guests[i].tick(dt); cups[i].bump.step(dt, k: 300, d: 10); cups[i].quiet += dt }
        for j in 0..<4 where cakes[j] < 0 { cakes[j] += dt; if cakes[j] >= 0 { cakes[j] = 0.001; S.pop() } }
        for j in 0..<4 where cakes[j] > 0 { cakes[j] += dt }
        // 주전자: 손가락(또는 혼자서) 잔 위로
        let potDrag = drags.values.first { $0.kind == 0 }
        var to = potHome
        if let d = potDrag { to = CGPoint(x: d.p.x, y: d.p.y - ps * 0.42) }
        else if var a = auto { a.t += dt; auto = a.t > 1.5 ? nil : a; let c = cupAt(a.cup); to = CGPoint(x: c.x + ps * 0.6, y: c.y - cw * 1.25) }
        let f = min(1, dt * (potDrag != nil ? 22 : 9))
        pot.x += (to.x - pot.x) * f; pot.y += (to.y - pot.y) * f
        pouring = -1
        if potDrag?.moved ?? (auto != nil) {
            let sx = pot.x - ps * 0.6
            for i in 0..<3 where cups[i].sip < 0 { let c = cupAt(i); if abs(sx - c.x) < cw * 0.62, pot.y < c.y - cw * 0.35, pot.y > c.y - cw * 3.2 { pouring = i } }
        }
        tilt.to = pouring >= 0 ? 0.62 : 0; tilt.step(dt, k: 110, d: 12)
        if pouring >= 0, tilt.x > 0.4 {
            let i = pouring
            cups[i].quiet = 0; cups[i].empty = 0; cups[i].asked = false; pourTick -= dt
            let full = cups[i].level >= 1
            cups[i].level = min(1, cups[i].level + dt * 0.42)
            if pourTick <= 0 {
                pourTick = 0.095; S.drop(210 + cups[i].level * 420 + Double.random(in: -8...8), 0.17); Haptic.buzz(2)
                if full { let c = cupAt(i); sparks.add(3, c.x + Double.random(in: -1...1) * cw * 0.4, c.y - cw * 0.3, vx: Double.random(in: -70...70), vy: -120, life: 0.4, c: Self.tea, size: 0.7); guests[i].joy = 0.4 }
            }
            guests[i].watch(cupAt(i), from: face(i), hold: 0.3)
        }
        // 숟가락
        let sd = drags.values.first { $0.kind == 2 }
        let st = sd.map { CGPoint(x: $0.p.x, y: $0.p.y - (stirring >= 0 ? 0 : cw * 0.3)) } ?? spoonHome
        spoon.x += (st.x - spoon.x) * min(1, dt * 22); spoon.y += (st.y - spoon.y) * min(1, dt * 22)
        if sd == nil { stirring = -1 }
        // 손님: 홀짝, 더 주세요
        steamT -= dt
        for i in 0..<3 {
            var c = cups[i]
            let busy = drags.values.contains { $0.kind == 4 && $0.n == i } || stirring == i || pouring == i
            if c.sip >= 0 {
                let was = c.sip; c.sip += dt
                if was < 0.5, c.sip >= 0.5 { S.squish(0.4); S.drop(PENTA[6], 0.4); c.level = max(0, c.level - 0.34); c.sips += 1; guests[i].joy = 1.0; Haptic.buzz(5); World.shared.add(2) }
                if c.sip > 1.3 {
                    c.sip = -1; c.quiet = 0; S.glass(PENTA[7] * 2, 0.25); c.bump.kick(2)
                    if c.sips == 1 || c.level < 0.05 { N1.voice(guests[i].kind); guests[i].cheer(0.8); sparks.hearts(face(i).x, face(i).y - k, n: c.sweet ? 3 : 1) }
                    if c.level < 0.05 { c.level = 0; c.sugar = 0; c.sweet = false; c.stirred = 0 }
                }
            } else if c.level >= 0.3, !busy, c.quiet > 1.5, doneT < 0 { c.sip = 0; guests[i].openTo = 0 }
            else if c.level < 0.05, c.sips > 0 {
                c.empty += dt
                if c.empty > 1.6, !c.asked { c.asked = true; guests[i].hop.kick(-2); S.glass(PENTA[5], 0.3) }
            }
            if c.level > 0.3, steamT <= 0, c.sip < 0 { let p = cupAt(i); sparks.add(6, p.x + Double.random(in: -8...8), p.y - cw * 0.3, vy: -34, life: 1.4, size: 0.7) }
            cups[i] = c
            if let d = drags.values.first(where: { $0.moved }) { guests[i].watch(d.p, from: face(i)) }
        }
        if steamT <= 0 { steamT = 0.5 }
        // 날아가는 설탕·과자
        for i in flies.indices { flies[i].t += dt * 3 }
        for fl in flies where fl.t >= 1 { land(fl) }
        flies.removeAll { $0.t >= 1 }
        // 셋 다 흡족하면 다 같이 짠
        if doneT < 0, cups.allSatisfy({ $0.sips >= 3 && $0.sip < 0 }) { doneT = 0; Cheer.win(&sparks, W / 2, tableY - k); for i in 0..<3 { guests[i].cheer(1.2) }; N1.tune([(4, 0.5), (7, 0.62), (9, 0.74)], kind: 1, v: 0.3) }
        if doneT >= 0 { doneT += dt; if doneT > 3 { doneT = -1; for i in 0..<3 { cups[i].sips = 0; cups[i].asked = false; cups[i].empty = 0 }; let ks = Array(0...6).shuffled(); for i in 0..<3 { guests[i] = N1Friend(ks[i]) } } }
        _ = T
    }
    private func land(_ fl: Fly) {
        let i = fl.to
        if fl.kind == 1 {
            guard i >= 0 else { S.wood(PENTA[4], 0.3); return }
            cups[i].sugar = min(3, cups[i].sugar + 1); cups[i].quiet = 0; cups[i].bump.kick(2.5); cups[i].stirred = 0; cups[i].sweet = false
            S.drop(PENTA[3], 0.6); S.pop(); Haptic.buzz(7)
            let c = cupAt(i); for j in 0..<5 { sparks.add(3, c.x + Double(j - 2) * 6, c.y - cw * 0.3, vx: Double(j - 2) * 34, vy: -150, life: 0.45, c: cups[i].level > 0.1 ? Self.tea : .white, size: 0.7) }
            guests[i].hop.kick(-1.6); guests[i].joy = 0.5
        } else if i >= 0 {
            guests[i].munch(1.2); guests[i].hop.kick(-1.8); cups[i].cakes += 1
            S.crunch(0.7); Haptic.buzz(6); World.shared.add(2)
            if cups[i].cakes == 1 { N1.voice(guests[i].kind) }
            for j in 0..<5 { sparks.add(3, face(i).x + Double(j - 2) * 8, face(i).y + k * 0.3, vx: Double(j - 2) * 40, vy: -70, life: 0.5, c: N1.c(0xf3d9a6), size: 0.7) }
        } else { cakes[fl.n] = 0.001; S.wood(PENTA[4], 0.3) }
    }

    // MARK: 그리기
    func draw(_ ctx: GraphicsContext) {
        guard W > 0, started else { return }
        let T = clock.T, ty = tableY, k = k, cw = cw
        garden(ctx)
        for i in 0..<3 {
            if drags.values.contains(where: { $0.kind == 3 && $0.moved }) { N1.glow(ctx, face(i).x, face(i).y, k * 1.2, t: T + Double(i), col: .white) }
            guests[i].draw(ctx, seat(i).x, ty, k: k, t: T)
        }
        cloth(ctx)
        for i in 0..<3 {                                                 // 잔 받침
            let s = saucer(i)
            N1.plate(ctx, s.x, s.y + cw * 0.3, cw * 0.72, col: .white)
            ctx.stroke(ellipsePath(s.x, s.y + cw * 0.3, cw * 0.6, cw * 0.17), with: .color(Self.band[i].opacity(0.7)), lineWidth: 3)
            if cups[i].asked, cups[i].sip < 0, pouring != i { N1.glow(ctx, s.x, s.y, cw * 0.9, t: T, col: .white) }
        }
        // 설탕 그릇, 과자 접시, 숟가락 자리
        let sg = sugarHome, ch = cakeHome, sp = spoonHome
        N1.shadow(ctx, sg.x, sg.y + cw * 0.36, cw * 0.56)
        var b = ctx; b.translateBy(x: sg.x, y: sg.y)
        b.volume(CGRect(x: -cw, y: -cw, width: cw * 2, height: cw * 2)) { l in
            let d = Pen(g: l, k: cw)
            for (x, y, r) in [(-0.2, -0.16, 0.2), (0.14, -0.2, -0.3), (0.0, -0.3, 0.1), (0.24, -0.1, 0.5), (-0.1, -0.1, -0.2)] { let q = d.turned(x, y, r); q.r(-0.11, -0.11, 0.22, 0.22, 0.05, .white); q.r(-0.11, 0.04, 0.22, 0.07, 0.03, N1.c(0xe6ecf0)) }
            d.p([(-0.5, -0.1), (0.5, -0.1), (0.36, 0.34), (-0.36, 0.34)], N1.c(0x8fc7e0)); d.r(-0.54, -0.16, 1.08, 0.14, 0.07, N1.c(0xb4dcee)); d.r(-0.3, 0.3, 0.6, 0.08, 0.04, N1.c(0x6fa9c4))
            for x in [-0.25, 0.0, 0.25] { d.e(x, 0.1, 0.05, 0.05, .white.opacity(0.8)) }
        }
        N1.plate(ctx, ch.x, ch.y + ps * 0.16, ps * 0.56, col: N1.c(0xfdf3f0))
        ctx.stroke(ellipsePath(ch.x, ch.y + ps * 0.16, ps * 0.46, ps * 0.13), with: .color(N1.c(0xf3b6bd, 0.8)), lineWidth: 3)
        for j in 0..<4 where cakes[j] > 0 && !drags.values.contains(where: { $0.kind == 3 && $0.n == j }) { let c = cake(j); treat(ctx, j, c.x, c.y, cw * 0.3 * N1.pop(cakes[j], 0.3), T) }
        N1.rr(ctx, sp.x - cw * 0.5, sp.y - cw * 0.24, cw, cw * 0.48, 8, N1.c(0xfdf3f0)); N1.rr(ctx, sp.x - cw * 0.5, sp.y - cw * 0.24, cw, 7, 3, N1.c(0xf3b6bd, 0.7))
        // 찻잔(들린 잔은 나중에)
        let lifted = Set(drags.values.filter { $0.kind == 4 }.map { $0.n })
        for i in 0..<3 where !lifted.contains(i) { cupDraw(ctx, i) }
        for i in 0..<3 where cups[i].asked && cups[i].sip < 0 {           // 더 주세요
            let f = face(i), br = k * 0.48, c = CGPoint(x: f.x + k * 0.3, y: max(H * 0.1 + br, f.y - k - br))
            N1.bubble(ctx, c.x, c.y, br, tail: f, t: T + Double(i))
            var g = ctx; g.translateBy(x: c.x + br * 0.1, y: c.y + br * 0.1 + sin(T * 2) * 2); g.scaleBy(x: br * 1.25 / ps, y: br * 1.25 / ps); potShape(g, 0)
        }
        for i in lifted { cupDraw(ctx, i) }
        // 따르는 줄기
        if pouring >= 0, tilt.x > 0.4 {
            let a = spout, c = cupAt(pouring), end = CGPoint(x: c.x, y: c.y - cw * 0.22)
            var p = Path(); p.move(to: a); p.addQuadCurve(to: end, control: CGPoint(x: a.x - cw * 0.25, y: a.y - 4))
            ctx.stroke(p, with: .color(Self.tea), style: StrokeStyle(lineWidth: 7 + sin(T * 30), lineCap: .round))
            ctx.stroke(p, with: .color(.white.opacity(0.3)), style: StrokeStyle(lineWidth: 2, lineCap: .round))
        }
        let held = drags.values.contains { $0.kind == 0 } || auto != nil
        N1.shadow(ctx, pot.x, pot.y + ps * (held ? 0.62 : 0.36), ps * (held ? 0.36 : 0.44), held ? 0.08 : 0.13)
        var pg = ctx; pg.translateBy(x: pot.x, y: pot.y); pg.rotate(by: .radians(-tilt.x)); potShape(pg, lid < 0.4 ? sin(lid * 40) * (1 - lid / 0.4) : 0, shadow: true)
        // 숟가락
        var s = ctx; s.translateBy(x: spoon.x, y: spoon.y)
        if stirring >= 0 { s.rotate(by: .radians(0.2 + sin(cups[stirring].swirl) * 0.2)) } else { s.rotate(by: .radians(drags.values.contains { $0.kind == 2 } ? 0.2 : 1.2)) }
        s.volume(CGRect(x: -cw / 2, y: -cw, width: cw, height: cw * 1.2)) { l in
            let d = Pen(g: l, k: cw)
            d.r(-0.045, -0.92, 0.09, 0.8, 0.045, N1.c(0xc3ced4)); d.e(0, -0.92, 0.07, 0.07, .coral)
            if self.stirring < 0 { d.e(0, 0, 0.14, 0.19, N1.c(0xc3ced4)); d.e(-0.02, -0.03, 0.08, 0.11, N1.c(0xe6ecf0)) }
        }
        for d in drags.values where d.moved {
            if d.kind == 1 { sugar(ctx, d.p.x, d.p.y - cw * 0.5, cw * 0.3, 0.2) } else if d.kind == 3 { treat(ctx, d.n, d.p.x, d.p.y - cw * 0.55, cw * 0.36, T) }
        }
        for fl in flies {
            let e = fl.t, x = fl.a.x + (fl.b.x - fl.a.x) * e, y = fl.a.y + (fl.b.y - fl.a.y) * e - sin(e * .pi) * cw * 0.8
            if fl.kind == 1 { sugar(ctx, x, y, cw * 0.28, e * 4) } else { treat(ctx, fl.n, x, y, cw * 0.32 * (1 - e * 0.3), T) }
        }
        sparks.draw(ctx)
    }
    private func garden(_ ctx: GraphicsContext) {
        let T = clock.T, ty = tableY, u = u
        Backdrops.outdoor(ctx, W, H, sky: (0xbfe6f5, 0xf3fbf4), ground: (0xb5e3a8, 0x97d394), hz: (ty - k * 1.2) / H, t: T)
        ctx.thing(.cloud, W * 0.22 + sin(T * 0.1) * 30, H * 0.13, k: u * 0.07, t: T, shadow: false)
        ctx.thing(.tree, tall ? W * 0.9 : W * 0.93, ty - k * 0.5, k: min(u * 0.24, 120), t: T)
        var x = -20.0                                                    // 울타리
        while x < W + 20 { N1.rr(ctx, x, ty - k * 1.5, 14, k * 0.7, 6, N1.c(0xfffaf0, 0.9)); x += 34 }
        N1.rr(ctx, -BLEED, ty - k * 1.28, W + BLEED * 2, 9, 4, N1.c(0xfffaf0, 0.9))
        for (i, fx) in [0.06, 0.34, 0.66, 0.97].enumerated() { ctx.thing(.flower, W * fx, ty - k * 0.72, k: u * 0.045, t: T + Double(i), shadow: false) }
        ctx.thing(.butterfly, W * 0.3 + sin(T * 0.5) * W * 0.12, H * 0.2 + sin(T * 1.3) * 14, k: u * 0.04, t: T, shadow: false)
        if pad || W > 900 { ctx.thing(.tent, W * 0.1, ty - k * 0.6, k: 110, t: T); N1.bunting(ctx, from: CGPoint(x: W * 0.12, y: H * 0.12), to: CGPoint(x: W * 0.9, y: H * 0.14), sag: 50, n: 13, t: T) }
    }
    /// 체크무늬 식탁보
    private func cloth(_ ctx: GraphicsContext) {
        let ty = tableY, step = 44.0
        N1.fill(ctx, CGRect(x: -BLEED, y: ty, width: W + BLEED * 2, height: H - ty + BLEED), N1.c(0xfff6ea))
        var x = W / 2 - (((W / 2 + BLEED) / (step * 2)).rounded(.up)) * step * 2
        while x < W + BLEED { N1.fill(ctx, CGRect(x: x, y: ty, width: step, height: H - ty + BLEED), N1.c(0xf28a8a, 0.2)); x += step * 2 }
        var y = ty + step * 0.5
        while y < H + BLEED { N1.fill(ctx, CGRect(x: -BLEED, y: y, width: W + BLEED * 2, height: step), N1.c(0xf28a8a, 0.2)); y += step * 2 }
        N1.fill(ctx, CGRect(x: -BLEED, y: ty, width: W + BLEED * 2, height: 10), .white); N1.fill(ctx, CGRect(x: -BLEED, y: ty + 10, width: W + BLEED * 2, height: 5), .black.opacity(0.05))
    }
    private func potShape(_ g: GraphicsContext, _ jig: Double, shadow: Bool = false) {
        let s = ps
        let body: (inout GraphicsContext) -> Void = { l in
            let d = Pen(g: l, k: s)
            l.stroke(Path { $0.addArc(center: CGPoint(x: 0.36 * s, y: 0.02 * s), radius: 0.2 * s, startAngle: .radians(-1.5), endAngle: .radians(1.5), clockwise: false) }, with: .color(N1.c(0xe9a0a8)), style: StrokeStyle(lineWidth: 0.075 * s, lineCap: .round))
            d.p([(-0.3, 0.12), (-0.62, -0.2), (-0.54, -0.26), (-0.22, -0.08)], N1.c(0xf7c6cc)); d.e(-0.58, -0.23, 0.05, 0.035, N1.c(0xe9a0a8), 0.8)
            d.e(0, 0.04, 0.42, 0.34, N1.c(0xe9a0a8)); d.e(-0.01, 0.02, 0.4, 0.32, N1.c(0xfbdde0))
            for (x, y) in [(-0.16, 0.0), (0.12, -0.06), (0.0, 0.16), (0.24, 0.12), (-0.24, 0.16)] { d.e(x, y, 0.045, 0.045, .coral); d.e(x, y, 0.018, 0.018, .mustard) }
            d.e(-0.2, -0.16, 0.1, 0.05, .white.opacity(0.6), -0.5)
            let ld = d.turned(0, -0.28, jig * 0.2)
            ld.e(0, 0, 0.26, 0.07, N1.c(0xe9a0a8)); ld.dome(0, -0.02, 0.22, 0.1, N1.c(0xf7c6cc)); ld.e(0, -0.14, 0.06, 0.06, .coral)
            d.r(-0.22, 0.32, 0.44, 0.07, 0.035, N1.c(0xe9a0a8))
        }
        var c = g
        if shadow { c.volume(CGRect(x: -s * 0.7, y: -s * 0.5, width: s * 1.4, height: s), body) } else { body(&c) }
    }
    private func sugar(_ ctx: GraphicsContext, _ x: Double, _ y: Double, _ q: Double, _ rot: Double) {
        var g = ctx; g.translateBy(x: x, y: y); g.rotate(by: .radians(rot))
        g.volume(CGRect(x: -q, y: -q, width: q * 2, height: q * 2)) { l in N1.rr(l, -q / 2, -q / 2 + q * 0.14, q, q, q * 0.2, N1.c(0xdfe6ea)); N1.rr(l, -q / 2, -q / 2, q, q, q * 0.2, .white) }
    }
    /// 과자: 0 컵케이크, 1 도넛, 2 딸기 케이크, 3 쿠키
    private func treat(_ ctx: GraphicsContext, _ j: Int, _ x: Double, _ y: Double, _ q: Double, _ t: Double) {
        guard q > 0.5 else { return }
        var g = ctx; g.translateBy(x: x, y: y)
        g.volume(CGRect(x: -q, y: -q, width: q * 2, height: q * 2)) { l in
            let d = Pen(g: l, k: q)
            switch j {
            case 0: d.p([(-0.7, 0), (0.7, 0), (0.5, 0.8), (-0.5, 0.8)], N1.c(0x8fc7e0)); for x in [-0.3, 0.0, 0.3] { d.r(x - 0.05, 0.05, 0.1, 0.7, 0.04, N1.c(0x6fa9c4)) }; d.e(0, -0.1, 0.82, 0.42, N1.c(0xf7a3b5)); d.e(0, -0.46, 0.56, 0.34, N1.c(0xf7a3b5)); d.e(0, -0.84, 0.2, 0.2, N1.c(0xdc3545))
            case 1: d.e(0, 0.1, 0.9, 0.62, N1.c(0xd9a05a)); d.e(0, 0, 0.86, 0.54, N1.c(0x94603f)); d.e(0, 0.0, 0.26, 0.15, N1.c(0xfdf3f0)); for (i, p) in [(-0.5, -0.1), (0.4, -0.22), (0.5, 0.16), (-0.3, 0.26), (0.0, -0.36)].enumerated() { d.e(p.0, p.1, 0.1, 0.04, [Color.mustard, .white, .sky, .coral, .sage][i], Double(i)) }
            case 2: d.p([(-0.85, 0.7), (0.85, 0.7), (0.85, -0.1), (-0.85, -0.3)], N1.c(0xfbeed2)); d.p([(-0.85, 0.22), (0.85, 0.3), (0.85, 0.44), (-0.85, 0.36)], N1.c(0xf7a3b5)); d.p([(-0.85, -0.3), (0.85, -0.1), (0.85, 0.06), (-0.85, -0.12)], .white); d.e(0.1, -0.44, 0.24, 0.26, N1.c(0xdc3545)); d.e(0.1, -0.68, 0.1, 0.05, N1.c(0x5fbf7a))
            default: d.e(0, 0.08, 0.86, 0.8, N1.c(0xc98f48)); d.e(0, 0, 0.84, 0.78, N1.c(0xe2b06a)); for (px, py) in [(-0.34, -0.26), (0.3, -0.34), (0.1, 0.2), (-0.36, 0.3), (0.46, 0.2)] { d.e(px, py, 0.12, 0.11, N1.c(0x774a2e)) }
            }
        }
    }
    private func cupDraw(_ ctx: GraphicsContext, _ i: Int) {
        let c = cups[i], p = cupAt(i), cw = cw, lifted = drags.values.contains { $0.kind == 4 && $0.n == i }
        let sipTilt = c.sip >= 0 ? sin(min(1, c.sip / 1.3) * .pi) * 0.5 : 0
        if lifted { N1.shadow(ctx, p.x, p.y + cw * 0.5, cw * 0.4, 0.08) }
        var g = ctx; g.translateBy(x: p.x, y: p.y - (lifted ? 6 : 0)); g.rotate(by: .radians(-sipTilt + c.bump.x * 0.03)); g.scaleBy(x: 1 + c.bump.x * 0.03, y: 1 - c.bump.x * 0.03)
        g.volume(CGRect(x: -cw * 0.7, y: -cw * 0.5, width: cw * 1.4, height: cw)) { l in
            let d = Pen(g: l, k: cw)
            l.stroke(Path { $0.addArc(center: CGPoint(x: 0.42 * cw, y: 0.02 * cw), radius: 0.15 * cw, startAngle: .radians(-1.5), endAngle: .radians(1.6), clockwise: false) }, with: .color(.white), style: StrokeStyle(lineWidth: 0.07 * cw, lineCap: .round))
            d.p([(-0.44, -0.24), (0.44, -0.24), (0.3, 0.3), (-0.3, 0.3)], N1.c(0xe9eef0)); d.p([(-0.44, -0.24), (0.36, -0.24), (0.24, 0.3), (-0.3, 0.3)], .white)
            d.r(-0.3, 0.24, 0.6, 0.1, 0.05, N1.c(0xe9eef0)); d.r(-0.41, -0.08, 0.82, 0.1, 0, Self.band[i])
            d.e(0, -0.24, 0.44, 0.13, N1.c(0xdfe6ea)); d.e(0, -0.235, 0.39, 0.105, N1.c(0xf7f9fa))
            var q = l; q.clip(to: ellipsePath(0, -0.235 * cw, 0.39 * cw, 0.105 * cw))
            if c.level > 0.01 {
                let r = 0.2 + 0.19 * min(1, c.level * 1.4)
                q.fill(ellipsePath(0, (-0.2 - c.level * 0.035) * cw, r * cw, r * 0.27 * cw + 2), with: .color(Self.tea))
                if c.swirl != 0 { q.stroke(Path { $0.addArc(center: CGPoint(x: 0, y: -0.23 * cw), radius: r * 0.55 * cw, startAngle: .radians(c.swirl), endAngle: .radians(c.swirl + 2.4), clockwise: false) }.applying(CGAffineTransform(scaleX: 1, y: 0.3).translatedBy(x: 0, y: -0.54 * cw)), with: .color(.white.opacity(0.4)), style: StrokeStyle(lineWidth: 2.5, lineCap: .round)) }
                if c.sweet { q.fill(ellipsePath(-0.1 * cw, -0.25 * cw, 0.05 * cw, 0.02 * cw), with: .color(.white.opacity(0.8))) }
            }
            for n in 0..<c.sugar { q.fill(Path(roundedRect: CGRect(x: (-0.2 + Double(n) * 0.15) * cw, y: (-0.27 + Double(n % 2) * 0.02) * cw, width: 0.12 * cw, height: 0.09 * cw), cornerRadius: 2), with: .color(.white)) }
        }
    }

    // MARK: 손
    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        switch phase {
        case .began:
            func free(_ kd: Int) -> Bool { !drags.values.contains { $0.kind == kd } }
            if hypot(p.x - pot.x, p.y - pot.y) < ps * 0.56, free(0) { drags[id] = Drag(kind: 0, n: 0, p: p, start: p); auto = nil; S.knock(.stone, 0.3); S.glass(PENTA[4], 0.3); Haptic.buzz(7); return }
            if hypot(p.x - sugarHome.x, p.y - sugarHome.y) < cw * 0.7 { drags[id] = Drag(kind: 1, n: 0, p: p, start: p); S.tick(3); S.pop(); Haptic.buzz(5); return }
            if hypot(p.x - spoon.x, p.y - spoon.y + cw * 0.3) < cw * 0.6, free(2) { drags[id] = Drag(kind: 2, n: 0, p: p, start: p); S.knock(.iron, 0.25); Haptic.buzz(5); return }
            for j in 0..<4 where cakes[j] > 0 && hypot(p.x - cake(j).x, p.y - cake(j).y) < cw * 0.42 && !drags.values.contains(where: { $0.kind == 3 && $0.n == j }) { drags[id] = Drag(kind: 3, n: j, p: p, start: p); S.pop(); Haptic.buzz(5); return }
            if let i = cupNear(p, 0.62), !drags.values.contains(where: { $0.kind == 4 && $0.n == i }) { drags[id] = Drag(kind: 4, n: i, p: p, start: p); cups[i].quiet = 0; S.glass(PENTA[6 + i], 0.5); Haptic.buzz(6); return }
            for i in 0..<3 where hypot(p.x - face(i).x, p.y - face(i).y) < k * 1.1 { guests[i].hop.kick(-2.5); guests[i].joy = 0.6; N1.voice(guests[i].kind); Haptic.buzz(5); return }
            N1.poke(&sparks, p)
        case .moved:
            guard var d = drags[id] else { return }
            let old = d.p
            d.p = p; if hypot(p.x - d.start.x, p.y - d.start.y) > 12 { d.moved = true }
            switch d.kind {
            case 2:                                                      // 잔 안에서 빙글빙글
                if let i = cupNear(CGPoint(x: p.x, y: p.y + cw * 0.1), 0.5), cups[i].sip < 0 {
                    let c = cupAt(i), a = atan2(p.y - c.y + cw * 0.2, p.x - c.x)
                    if stirring != i { stirring = i; d.ang = a; d.turn = 0; S.glass(PENTA[8] * 2, 0.3) }
                    var da = a - d.ang; if da > .pi { da -= TAU } else if da < -.pi { da += TAU }
                    d.ang = a; d.turn += abs(da); cups[i].swirl += da; cups[i].quiet = 0
                    if d.turn > 1.3 {
                        d.turn = 0; S.glass(PENTA[5 + Int.random(in: 0...4)] * 2, 0.22); Haptic.buzz(3)
                        if cups[i].sugar > 0, cups[i].level > 0.1 { cups[i].stirred += 0.26; if cups[i].stirred >= 1 { cups[i].sugar = 0; cups[i].sweet = true; cups[i].stirred = 0; N1.tune([(5, 0), (7, 0.1), (9, 0.2)], v: 0.4, oct: 2); sparks.burst(c.x, c.y - cw * 0.3, n: 7, speed: 130); guests[i].cheer(0.6) } }
                    }
                } else { stirring = -1 }
            case 4:
                cups[d.n].off = CGPoint(x: p.x - d.start.x, y: p.y - d.start.y); cups[d.n].quiet = 0
                let me = cupAt(d.n)
                for j in 0..<3 where j != d.n && cups[j].sip < 0 && clinkT > 0.6 && hypot(me.x - cupAt(j).x, me.y - cupAt(j).y) < cw * 0.92 {   // 짠!
                    clinkT = 0; S.glass(1568, 0.7); S.bell(2093, 0.3); Haptic.buzz(11)
                    cups[j].bump.kick(4); cups[d.n].bump.kick(-4)
                    sparks.burst((me.x + cupAt(j).x) / 2, me.y - cw * 0.3, n: 8, speed: 170)
                    guests[j].cheer(0.7); guests[d.n].cheer(0.7); World.shared.add(2)
                }
            default: break
            }
            _ = old; drags[id] = d
        case .ended:
            guard let d = drags.removeValue(forKey: id) else { return }
            switch d.kind {
            case 0:
                if !d.moved { lid = 0; S.glass(PENTA[8], 0.4); if let i = (0..<3).filter({ cups[$0].sip < 0 }).min(by: { cups[$0].level < cups[$1].level }), cups[i].level < 0.95 { auto = (i, 0) } } else { S.knock(.stone, 0.25) }
            case 1:
                let from = CGPoint(x: p.x, y: p.y - cw * 0.5)
                let i = d.moved ? cupNear(CGPoint(x: p.x, y: p.y - cw * 0.2), 1.1) : (0..<3).filter { cups[$0].sip < 0 }.min { cups[$0].sugar < cups[$1].sugar }
                if let i = i { let c = cupAt(i); flies.append(Fly(kind: 1, n: 0, to: i, a: d.moved ? from : sugarHome, b: CGPoint(x: c.x, y: c.y - cw * 0.22))) }
                else { flies.append(Fly(kind: 1, n: 0, to: -1, a: from, b: sugarHome)) }
            case 2: stirring = -1; S.knock(.iron, 0.2)
            case 3:
                let from = d.moved ? CGPoint(x: p.x, y: p.y - cw * 0.55) : cake(d.n)
                var best = -1, bd = k * 2.2
                for i in 0..<3 { let q = min(hypot(from.x - face(i).x, from.y - face(i).y), hypot(from.x - saucer(i).x, from.y - saucer(i).y) + k * 0.4); if q < bd { bd = q; best = i } }
                if !d.moved { best = (0..<3).min { cups[$0].cakes < cups[$1].cakes } ?? 0 }
                if best >= 0 { cakes[d.n] = -1.6; flies.append(Fly(kind: 3, n: d.n, to: best, a: from, b: CGPoint(x: face(best).x, y: face(best).y + k * 0.25))); guests[best].openTo = 0.9; S.pop() }
                else { cakes[d.n] = 0; flies.append(Fly(kind: 3, n: d.n, to: -1, a: from, b: cake(d.n))) }
            default:
                let i = d.n, at = cupAt(i)
                cups[i].off = .zero; cups[i].bump.kick(2); S.glass(PENTA[6 + i] * 2, 0.3); Haptic.buzz(4)
                if !d.moved, cups[i].level < 0.05, auto == nil, !drags.values.contains(where: { $0.kind == 0 }) { auto = (i, 0) }   // 빈 잔을 톡: 주전자가 와서 따라 준다
                else if hypot(at.x - face(i).x, at.y - face(i).y) < k * 1.6, cups[i].level >= 0.2 { cups[i].sip = 0 }
                else if !d.moved, cups[i].level >= 0.2 { cups[i].sip = 0 }
            }
        }
    }
}

extension Play {
    static let tea = Play(id: "tea", name: "차 마시기", hint: "주전자로 차를 따라 손님에게 대접해요.", make: { TeaPlay() }) { g, t in
        let tip = max(0, sin(t * 1.3)) * 0.5
        let c = g.pen(30, 84, k: 30)                                      // 찻잔
        c.e(0, 0, 0.7, 0.14, .white); c.p([(-0.44, -0.62), (0.44, -0.62), (0.3, -0.08), (-0.3, -0.08)], .white); c.r(-0.41, -0.46, 0.82, 0.1, 0, .coral)
        c.e(0, -0.62, 0.44, 0.12, Color(hex: 0xdfe6ea)); c.e(0, -0.6, 0.34, 0.08, Color(hex: 0xc9853f))
        if tip > 0.2 { var p = Path(); p.move(to: CGPoint(x: 48, y: 44 + tip * 6)); p.addQuadCurve(to: CGPoint(x: 31, y: 66), control: CGPoint(x: 34, y: 44)); g.stroke(p, with: .color(Color(hex: 0xc9853f)), style: StrokeStyle(lineWidth: 3.5, lineCap: .round)) }
        for j in 0..<2 { let ph = (t * 0.5 + Double(j) * 0.5).truncatingRemainder(dividingBy: 1); g.fill(ellipsePath(26 + Double(j) * 8, 58 - ph * 14, 2 + ph * 3, 2 + ph * 3), with: .color(.white.opacity(0.7 * (1 - ph)))) }
        var pg = g; pg.translateBy(x: 66, y: 44); pg.rotate(by: .radians(-tip))
        let d = Pen(g: pg, k: 46)
        d.l([(0.36, -0.14), (0.56, -0.06), (0.56, 0.12), (0.36, 0.2)], Color(hex: 0xe9a0a8), 0.07)
        d.p([(-0.3, 0.12), (-0.62, -0.2), (-0.54, -0.26), (-0.22, -0.08)], Color(hex: 0xf7c6cc))
        d.e(0, 0.04, 0.42, 0.34, Color(hex: 0xfbdde0)); for (x, y) in [(-0.16, 0.0), (0.12, -0.06), (0.0, 0.16)] { d.e(x, y, 0.05, 0.05, .coral) }
        d.e(0, -0.28, 0.26, 0.07, Color(hex: 0xe9a0a8)); d.e(0, -0.38, 0.06, 0.06, .coral)
    }
}
