import SwiftUI

/// 아기 인형 돌보기(아기 돌봄 세트): 요람에 누운 아기 곰. 바라는 것을 작은 그림 풍선으로 떠올린다.
/// 젖병을 입에 대고 있으면 꿀꺽꿀꺽 마시며 병이 비고, 토닥토닥 두드리면 끄억 트림을 하고, 울 때 딸랑이를 흔들어 주면 방긋 웃고,
/// 이불을 끌어다 덮으면 폭 감싸이고, 요람을 좌우로 밀어 흔들면 자장가가 한 음씩 울리며 스르르 잠든다. 어느 것부터 해도 된다.
final class BabydollPlay: ToyModel {
    private struct Tool { var pos = CGPoint.zero; var finger: Int?; var p = CGPoint.zero, start = CGPoint.zero; var moved = false; var auto = 0.0 }
    private static let lullaby = [4, 2, 0, 2, 4, 4, 2, 5, 4, 2, 0, 2, 2, 0, 4, 7, 5, 4, 2, 0]

    private var clock = Clock(), sparks = Sparks()
    private var W = 0.0, H = 0.0, started = false
    private var tools = [Tool(), Tool(), Tool()]                          // 0 젖병, 1 딸랑이, 2 이불
    private var order = [0, 1, 2, 3, 4], done = Set<Int>(), needAge = 0.0  // 0 젖병, 1 트림, 2 딸랑이(울음), 3 이불, 4 재우기
    private var milk = 1.0, gulp = 0.0, feeding = false, pats = 0, patT = 9.0, burpT = 9.0
    private var shakeDir = 0.0, shakes = 0, rattleT = 9.0, cryT = 0.0, tuck = 0.0, tucked = false
    private var angle = 0.0, angV = 0.0, rock: (id: Int, start: CGPoint, a0: Double, moved: Bool)?, lastSign = 0.0, note = 0
    private var drowsy = 0.0, asleep = -1.0, yawn = 9.0, dawn = 1.0, night = 0.0, joy = 0.0, look = CGPoint.zero, hop = N1Spring(), mobile = N1Spring(), rounds = 0

    // MARK: 자리
    private var u: Double { N1.unit(W, H) }
    private var tall: Bool { H > W }
    private var pad: Bool { N1.pad(W, H) }
    private var cw: Double { tall ? min(u * 0.8, 430) : min(u * 0.8, (H * 0.8) / 0.95, 430) }
    private var cradle: CGPoint { tall ? CGPoint(x: W / 2, y: H * (pad ? 0.5 : 0.47)) : CGPoint(x: W * (pad ? 0.44 : 0.4), y: H * 0.5) }
    private var floorY: Double { cradle.y + cw * 0.34 }
    private var cell: Double { clamp(u * 0.22, 76, 110) }
    private func home(_ i: Int) -> CGPoint {
        if tall { return CGPoint(x: W / 2 + Double(i - 1) * min(W * 0.31, 190), y: min(H - cell * 0.62 - (pad ? H * 0.08 : 6), cradle.y + cw * 0.5 + cell * 1.25)) }
        return CGPoint(x: min(W - cell * 0.7, cradle.x + cw * 0.5 + cell * 1.5 + (pad ? 60 : 0)), y: H * (0.24 + 0.27 * Double(i)))
    }
    private var crying: Bool { need == 2 && asleep < 0 }
    private var need: Int { order.first { !done.contains($0) } ?? 4 }
    /// 요람과 함께 기운 자리(요람 단위 → 화면)
    private func at(_ x: Double, _ y: Double) -> CGPoint {
        let px = x * cw, py = y * cw - cw * 0.9, c = cos(angle), s = sin(angle)
        return CGPoint(x: cradle.x + px * c - py * s, y: cradle.y + cw * 0.9 + px * s + py * c)
    }
    private var mouth: CGPoint { at(0, -0.075) }
    private var hk: Double { cw * 0.2 }

    // MARK: 흐름
    private func newRound() {
        var o = [0, 2, 3].shuffled(); o.insert(1, at: (o.firstIndex(of: 0) ?? 0) + 1)
        if rounds == 0 { o = [0, 1, 2, 3] }
        order = o + [4]; done = []; milk = 1; pats = 0; shakes = 0; tucked = false; drowsy = 0; asleep = -1; needAge = 0; rounds += 1
    }
    private func finish(_ n: Int) {
        guard !done.contains(n), asleep < 0 else { return }
        done.insert(n); needAge = 0; joy = 1.4; hop.kick(-3)
        Cheer.good(done.count); sparks.hearts(mouth.x, mouth.y - hk * 1.4, n: 2); World.shared.add(4)
    }
    func tick(_ date: Date, _ size: CGSize) {
        W = size.width; H = size.height
        if !started {
            started = true; newRound(); for i in 0..<3 { tools[i].pos = home(i) }
            switch N1.demo {
            case 1: tools[0].finger = -1; tools[0].p = CGPoint(x: mouth.x + cell * 0.5, y: mouth.y + cell * 0.2 + cell * 0.4); tools[0].moved = true; tools[0].pos = CGPoint(x: mouth.x + cell * 0.5, y: mouth.y + cell * 0.2); milk = 0.5
            case 2: done = [0, 1]; order = [0, 1, 2, 3, 4]; tools[1].finger = -1; tools[1].p = CGPoint(x: cradle.x + cw * 0.36, y: cradle.y - cw * 0.1); tools[1].moved = true
            case 3: done = [0, 1, 2, 3]; tucked = true; tuck = 1; drowsy = 0.8; angle = 0.14
            case 4: done = [0, 1, 2, 3, 4]; tucked = true; tuck = 1; drowsy = 1; asleep = 0.5; night = 1
            default: break
            }
        }
        let dt = clock.step(date), T = clock.T
        sparks.tick(dt); needAge += dt; patT += dt; burpT += dt; rattleT += dt; yawn += dt
        joy = max(0, joy - dt); hop.step(dt, k: 220, d: 11); mobile.step(dt, k: 30, d: 1.2)
        look.x *= 1 - min(1, dt * 1.5); look.y *= 1 - min(1, dt * 1.5)
        tuck += ((tucked ? 1 : 0) - tuck) * min(1, dt * 7)
        night += ((asleep >= 0 ? 1 : 0) - night) * min(1, dt * 1.5); dawn = min(1, dawn + dt * 0.8)
        // 요람: 손으로 밀거나, 놓으면 흔들이처럼
        if let r = rock, r.moved { let to = r.a0; let old = angle; angle += (to - angle) * min(1, dt * 14); angV = (angle - old) / max(dt, 0.001) }
        else { angV += (-angle * 9 - angV * 0.55) * dt; angle += angV * dt }
        let sign: Double = angle > 0.05 ? 1 : (angle < -0.05 ? -1 : 0)
        if sign != 0, sign != lastSign {                                   // 한 번 기울 때마다 자장가 한 음
            lastSign = sign
            if asleep < 0 {
                let n = Self.lullaby[note % Self.lullaby.count]; note += 1
                S.glass(PENTA[n], 0.38); S.pluck(PENTA[n] / 2, 0.12); Haptic.buzz(3)
                drowsy = min(1, drowsy + 0.085); sparks.add(5, cradle.x + sign * cw * 0.5, cradle.y - cw * 0.3, vy: -36, life: 1.4, size: 0.9)
                if drowsy > 0.4, drowsy < 0.5 { yawn = 0; S.boing(PENTA[3], 0.25) }
                if drowsy >= 1 { asleep = 0; done.insert(4); N1.tune([(4, 0.2), (2, 0.5), (0, 0.8)], kind: 1, v: 0.25); for j in 0..<8 { sparks.add(0, cradle.x + Double(j - 4) * cw * 0.12, cradle.y - cw * 0.5, vy: -40 - Double(j % 3) * 20, life: 1.6, c: N1.c(0xfbe08a), size: 0.8) }; Haptic.buzz(9); World.shared.add(10) }
            }
        }
        if asleep < 0, rock == nil, abs(angV) < 0.1 { drowsy = max(0, drowsy - dt * 0.03) }
        if asleep >= 0 {
            asleep += dt
            if Int(asleep * 0.8) != Int((asleep - dt) * 0.8) { sparks.add(0, mouth.x + hk * 0.9, mouth.y - hk * 0.9, vx: 14, vy: -30, life: 1.6, c: N1.c(0xdfe6ff), size: 0.6) }
            if asleep > 5.5 { newRound(); dawn = 0; joy = 1.5; hop.kick(-4); S.boing(PENTA[5], 0.4); N1.tune([(0, 0.1), (2, 0.22), (4, 0.34), (7, 0.46)], v: 0.4) }   // 아침: 기지개
        }
        // 울음(딸랑이를 바랄 때)
        if crying { cryT -= dt; if cryT <= 0 { cryT = 1.7; S.boing(PENTA[6], 0.22); S.boing(PENTA[4], 0.16); for s in [-1.0, 1.0] { sparks.add(3, mouth.x + s * hk * 0.36, mouth.y - hk * 0.3, vx: s * 30, vy: -20, life: 0.7, c: N1.c(0x9fd8f0), size: 0.8) } } }
        toolsTick(dt)
        _ = T
    }
    private func toolsTick(_ dt: Double) {
        feeding = false
        for i in 0..<3 {
            var t = tools[i]
            var to = home(i)
            if t.finger != nil { to = CGPoint(x: t.p.x, y: t.p.y - cell * 0.4) }
            else if t.auto > 0 { t.auto -= dt; to = i == 0 ? CGPoint(x: mouth.x + cell * 0.42, y: mouth.y + cell * 0.2) : (i == 1 ? CGPoint(x: cradle.x + cw * 0.3 + sin(clock.T * 26) * 16, y: cradle.y - cw * 0.16) : cradle) }
            let old = t.pos, f = min(1, dt * (t.finger != nil ? 24 : (i == 1 && t.auto > 0 ? 20 : 9)))
            t.pos.x += (to.x - t.pos.x) * f; t.pos.y += (to.y - t.pos.y) * f
            let active = (t.finger != nil && t.moved) || t.auto > 0
            if active, asleep < 0 { look = CGPoint(x: clamp((t.pos.x - mouth.x) / (cw * 0.4), -1, 1), y: clamp((t.pos.y - mouth.y) / (cw * 0.4), -1, 1)) }
            switch i {
            case 0:                                                        // 젖병: 입에 대고 있는 동안 꿀꺽꿀꺽
                let tip = CGPoint(x: t.pos.x - cell * 0.42, y: t.pos.y - cell * 0.2)
                if active, milk > 0, asleep < 0, hypot(tip.x - mouth.x, tip.y - mouth.y) < cw * 0.1 {
                    feeding = true; milk = max(0, milk - dt / 3.4); gulp -= dt
                    if gulp <= 0 { gulp = 0.34; S.drop(150 + Double.random(in: -10...10), 0.32); S.squish(0.14); Haptic.buzz(4); hop.kick(-0.6) }
                    if milk <= 0 { S.pop(); t.auto = 0; finish(0) }
                }
                if t.finger == nil, t.auto <= 0, milk < 1, hypot(t.pos.x - home(0).x, t.pos.y - home(0).y) < 8 { milk = min(1, milk + dt * 0.7) }
            case 1:                                                        // 딸랑이: 방향이 바뀔 때마다 딸랑
                let v = t.pos.x - old.x + (t.pos.y - old.y) * 0.5
                if active, abs(v) > 1.6, v * shakeDir <= 0 {
                    shakeDir = v > 0 ? 1 : -1; rattleT = 0
                    S.tick(Int.random(in: 2...4)); S.glass(PENTA[7 + Int.random(in: 0...2)] * 2, 0.26); Haptic.buzz(4)
                    if asleep < 0, hypot(t.pos.x - cradle.x, t.pos.y - cradle.y) < cw * 0.95 {
                        shakes += 1; hop.kick(-0.8)
                        if shakes % 3 == 0 { joy = max(joy, 0.6); sparks.add(5, t.pos.x, t.pos.y - 24, vy: -50, life: 1) }
                        if shakes >= 5, crying || need == 2 { finish(2); S.boing(PENTA[7], 0.35) }
                    }
                }
            default: break
            }
            tools[i] = t
        }
    }
    private func pat(_ p: CGPoint) {
        patT = 0; hop.kick(2.2); pats += 1
        S.drum(105 + Double(pats % 3) * 12, 0.4); S.wood(PENTA[1], 0.2); Haptic.buzz(6)
        guard asleep < 0 else { return }
        if done.contains(0), !done.contains(1), pats >= 4 {                // 끄억
            burpT = 0; S.boing(92, 0.9); S.pop(); Haptic.buzz(11); pats = 0
            sparks.add(2, mouth.x + hk * 0.3, mouth.y, vx: 30, vy: -60, life: 1.2, size: 1.6); sparks.add(2, mouth.x + hk * 0.5, mouth.y - 10, vx: 40, vy: -40, life: 1, size: 1)
            finish(1)
        } else if pats % 3 == 0 { joy = max(joy, 0.7); sparks.hearts(p.x, p.y - 30, n: 1); if !done.contains(0) || done.contains(1) { pats = 0 } }
    }
    private func tuckIn() {
        guard !tucked else { return }
        tucked = true; S.squish(0.5); S.drum(90, 0.3); S.glass(PENTA[5], 0.4); Haptic.buzz(9); hop.kick(1.5)
        if asleep < 0 { finish(3) }
    }

    // MARK: 그리기
    func draw(_ ctx: GraphicsContext) {
        guard W > 0, started else { return }
        let T = clock.T, c = cradle, w = cw, fy = floorY
        N1.room(ctx, W, H, floorY: fy, wall: 0xe9e3f6, tint: 0xffffff, floor: 0xdcc3a0, pattern: 2)
        let wr = CGRect(x: tall ? W * 0.08 : W * 0.04, y: H * 0.11, width: min(u * 0.3, 170), height: min(u * 0.3, 170) * 0.95)
        N1.window(ctx, wr, sky: (0x2f3b6a, 0x56649c), mode: 3, t: T)
        if dawn < 1 { var g = ctx; g.opacity = 1 - abs(dawn * 2 - 1); N1.window(g, wr, sky: (0xfbd9a6, 0xfdf0d6), mode: 0, t: T) }
        let sx = tall ? W - min(u * 0.34, 200) - 14 : cradle.x + cw * 0.56, sy = H * 0.2
        if tall || pad { N1.shelf(ctx, sx, sy, min(u * 0.34, 200)); ctx.thing(.duck, sx + 36, sy, k: 20, t: T, shadow: false); ctx.thing(.ball, sx + min(u * 0.34, 200) - 40, sy, k: 16, t: T, shadow: false); ctx.thing(.robot, sx + min(u * 0.34, 200) / 2, sy, k: 20, t: T, shadow: false) }
        if pad { N1.plant(ctx, W * 0.9, fy, k: 70, t: T); N1.frame(ctx, W * 0.5 + 260, H * 0.3, 110, .moon, t: T) }
        // 모빌
        let mx = c.x, my = max(H * 0.1, c.y - w * 0.95), sw = mobile.x * 0.3 + sin(T * 0.9) * 0.05
        ctx.stroke(Path { $0.move(to: CGPoint(x: mx, y: -BLEED)); $0.addLine(to: CGPoint(x: mx, y: my)) }, with: .color(.white.opacity(0.9)), lineWidth: 3)
        N1.rr(ctx, mx - w * 0.3, my - 4, w * 0.6, 8, 4, N1.c(0xddb987))
        for (i, dx) in [-0.28, 0.0, 0.28].enumerated() {
            let len = w * (0.12 + 0.05 * Double(i % 2)), a = sw * (1 + Double(i) * 0.4) + sin(T * 1.3 + Double(i) * 2) * 0.06, x0 = mx + dx * w, x = x0 + sin(a) * len, y = my + cos(a) * len
            ctx.stroke(Path { $0.move(to: CGPoint(x: x0, y: my)); $0.addLine(to: CGPoint(x: x, y: y)) }, with: .color(.white.opacity(0.9)), lineWidth: 2.5)
            let d = ctx.pen(x, y + w * 0.04, k: w * 0.05)
            if i == 1 { d.e(0, 0, 1, 1, N1.c(0xfbe08a)); d.e(0.4, -0.25, 0.85, 0.85, N1.c(0xe9e3f6)) } else { d.star(0, 0, 1.1, i == 0 ? .coral : .sky, a * 3) }
        }
        // 깔개와 요람
        ctx.fill(ellipsePath(c.x, fy + w * 0.12, w * 0.8, w * 0.17), with: .color(N1.c(0xf7c6cc))); ctx.fill(ellipsePath(c.x, fy + w * 0.12, w * 0.64, w * 0.125), with: .color(N1.c(0xfbdde0)))
        N1.shadow(ctx, c.x, fy + w * 0.1, w * 0.56, 0.14)
        if need == 4, asleep < 0, rock == nil, needAge > 3 { let ph = sin(T * 3); for s in [-1.0, 1.0] { var a = Path(); let x = c.x + s * (w * 0.66 + ph * 6 * s); a.move(to: CGPoint(x: x - s * 12, y: c.y - 14)); a.addLine(to: CGPoint(x: x, y: c.y)); a.addLine(to: CGPoint(x: x - s * 12, y: c.y + 14)); ctx.stroke(a, with: .color(.white.opacity(0.85)), style: StrokeStyle(lineWidth: 7, lineCap: .round, lineJoin: .round)) } }
        var g = ctx; g.translateBy(x: c.x, y: c.y + w * 0.9); g.rotate(by: .radians(angle)); g.translateBy(x: 0, y: -w * 0.9)
        g.volume(CGRect(x: -w * 0.6, y: -w * 0.45, width: w * 1.2, height: w * 0.95)) { l in
            let d = Pen(g: l, k: w), wood = N1.c(0xddb987), woodD = N1.c(0xc49a62)
            for s in [-1.0, 1.0] {                                         // 흔들 받침
                l.stroke(Path { $0.addArc(center: CGPoint(x: 0, y: -0.52 * w), radius: 0.93 * w, startAngle: .radians(.pi / 2 - s * 0.2), endAngle: .radians(.pi / 2 - s * 0.62), clockwise: s > 0) }, with: .color(woodD), style: StrokeStyle(lineWidth: 0.05 * w, lineCap: .round))
                d.r(s * 0.4 - 0.03, 0.12, 0.06, 0.22, 0.03, woodD); d.e(s * 0.52, -0.2, 0.045, 0.045, .coral)
            }
            d.e(0, 0.03, 0.56, 0.36, woodD); d.e(0, 0, 0.56, 0.35, wood)
            for x in [-0.4, -0.2, 0.0, 0.2, 0.4] { d.r(x - 0.012, 0.16, 0.024, 0.16 * (1 - x * x * 2.4), 0.012, woodD.opacity(0.6)) }
            d.e(0, -0.02, 0.49, 0.29, N1.c(0xfff6ea)); d.e(0, -0.14, 0.26, 0.12, .white)             // 요, 베개
            self.baby(l)
            d.e(0, 0.335, 0.5, 0.05, N1.c(0xeccb9c, 0.0))
        }
        if night > 0.01 { ctx.fill(Path(CGRect(x: -BLEED, y: -BLEED, width: W + BLEED * 2, height: H + BLEED * 2)), with: .color(N1.c(0x1f2a4d, 0.36 * night))) }
        if asleep < 0 { bubble(ctx) }
        for i in [2, 1, 0] { toolDraw(ctx, i) }
        sparks.draw(ctx)
    }
    /// 요람 안의 아기 곰(요람 좌표, 단위 cw)
    private func baby(_ l: GraphicsContext) {
        let w = cw, T = clock.T, d = Pen(g: l, k: w), c = N1.pal(0), up = hop.x * 0.012, br = 1 + sin(T * (asleep >= 0 ? 1.2 : 2)) * 0.02
        let patSq = patT < 0.25 ? sin(patT / 0.25 * .pi) * 0.02 : 0
        for s in [-1.0, 1.0] { d.e(s * 0.1, 0.27 + up, 0.065, 0.05, c.dark); d.e(s * 0.1, 0.275 + up, 0.035, 0.025, c.belly) }
        d.e(0, 0.13 + up, 0.17 * br + patSq, 0.165 - patSq, N1.c(0xfbe9a8)); d.e(0, 0.14 + up, 0.1, 0.09, N1.c(0xfdf3cc))
        if tuck > 0.02 {                                                   // 이불: 아래에서 올라와 폭 덮는다
            var q = l; q.clip(to: ellipsePath(0, -0.02 * w, 0.49 * w, 0.29 * w))
            let top = (0.3 - tuck * 0.27 + up) * w
            q.fill(Path(roundedRect: CGRect(x: -0.5 * w, y: top, width: w, height: 0.5 * w), cornerRadius: 0.07 * w), with: .color(N1.c(0x8fc0ea)))
            for j in 0..<7 { Pen(g: q, k: w * 0.028).star((-0.33 + Double(j % 4) * 0.22 + (j > 3 ? 0.11 : 0)) / 0.028, top / (w * 0.028) + 3.8 + Double(j / 4) * 3.4, 1, .white.opacity(0.8)) }
            q.fill(Path(roundedRect: CGRect(x: -0.5 * w, y: top, width: w, height: 0.05 * w), cornerRadius: 0.025 * w), with: .color(.white))
        }
        let wave = joy > 0 && asleep < 0 ? sin(T * 14) * 0.3 : 0
        for s in [-1.0, 1.0] { let a = d.turned(s * 0.15, 0.06 + up, s * (-0.9 - wave * s - (feeding ? 0.5 : 0))); a.e(0, 0.06, 0.045, 0.075, c.main); a.e(0, 0.12, 0.042, 0.04, c.dark) }
        var hg = l; hg.translateBy(x: look.x * w * 0.01, y: (-0.12 + up) * w); hg.rotate(by: .radians(look.x * 0.06))
        let yawning = yawn < 0.9, suck = feeding ? 0.25 + 0.15 * sin(T * 18) : 0
        N1.head(Pen(g: hg, k: hk), kind: 0, t: T, look: look, open: yawning ? 1 : (crying ? 0.75 : (burpT < 0.5 ? 0.9 : suck)), joy: joy > 0 && !crying, sad: crying, sleep: asleep >= 0 || (drowsy > 0.6 && Int(T * 1.2) % 2 == 0) || yawning)
        if feeding { d.e(-0.085, -0.075 + up, 0.03, 0.022, N1.c(0xe9867a, 0.5)); d.e(0.085, -0.075 + up, 0.03, 0.022, N1.c(0xe9867a, 0.5)) }
    }
    private func bubble(_ ctx: GraphicsContext) {
        let w = cw, T = clock.T, br = w * 0.15, sc = N1.pop(needAge - 0.5, 0.3), f = at(0.05, -0.2)
        guard sc > 0.02 else { return }
        let c = CGPoint(x: min(W - br - 6, cradle.x + w * 0.4), y: max(H * 0.09 + br, cradle.y - w * 0.5))
        var g = ctx; g.translateBy(x: c.x, y: c.y); g.scaleBy(x: sc, y: sc); g.translateBy(x: -c.x, y: -c.y)
        N1.bubble(g, c.x, c.y, br, tail: f, t: T)
        let y = c.y + sin(T * 2) * 2, q = br * 0.5, d = g.pen(c.x, y, k: q)
        switch need {
        case 0: var b = g; b.translateBy(x: c.x, y: y); b.scaleBy(x: q * 1.9 / cell, y: q * 1.9 / cell); bottleShape(b, 0.9, 0.4)
        case 1: d.e(0, 0.15, 0.6, 0.5, N1.pal(0).main); for (i, x) in [-0.55, -0.2, 0.2, 0.55].enumerated() { d.e(x, -0.5 - (i == 1 || i == 2 ? 0.14 : 0), 0.2, 0.22, N1.pal(0).main) }; d.e(0, 0.2, 0.3, 0.24, N1.pal(0).belly)
        case 2: var r = g; r.translateBy(x: c.x, y: y); r.scaleBy(x: q * 1.9 / cell, y: q * 1.9 / cell); r.rotate(by: .radians(sin(T * 9) * 0.3)); rattleShape(r)
        case 3: d.r(-0.8, -0.6, 1.6, 1.2, 0.25, N1.c(0x8fc0ea)); d.r(-0.8, -0.6, 1.6, 0.3, 0.15, .white); d.star(0, 0.2, 0.34, .white)
        default: d.e(0, 0, 0.8, 0.8, N1.c(0xfbe08a)); d.e(0.34, -0.2, 0.7, 0.7, .white); d.star(0.5, 0.5, 0.2, N1.c(0xfbe08a))
        }
    }
    private func bottleShape(_ g: GraphicsContext, _ level: Double, _ rot: Double) {
        let s = cell
        var c = g; c.rotate(by: .radians(rot))
        let d = Pen(g: c, k: s)
        d.r(-0.17, -0.2, 0.34, 0.62, 0.1, N1.c(0xeaf4fa))
        var q = c; q.clip(to: Path(roundedRect: CGRect(x: -0.17 * s, y: -0.2 * s, width: 0.34 * s, height: 0.62 * s), cornerRadius: 0.1 * s))
        q.fill(Path(CGRect(x: -0.2 * s, y: (0.42 - 0.58 * level) * s, width: 0.4 * s, height: 0.7 * s)), with: .color(.white))
        if feeding { for j in 0..<3 { let ph = (clock.T * 1.6 + Double(j) * 0.33).truncatingRemainder(dividingBy: 1); q.fill(ellipsePath((Double(j) - 1) * 0.08 * s, (0.36 - ph * 0.5) * s, 3, 3), with: .color(N1.c(0xcfe6f2))) } }
        for y in [0.0, 0.14, 0.28] { d.r(-0.17, y, 0.1, 0.025, 0.01, N1.c(0xb9d6e6)) }
        d.r(-0.2, -0.3, 0.4, 0.14, 0.05, .sky); d.dome(0, -0.3, 0.13, 0.12, N1.c(0xf2c9a0)); d.r(-0.05, -0.5, 0.1, 0.14, 0.05, N1.c(0xf2c9a0))
    }
    private func rattleShape(_ g: GraphicsContext) {
        let d = Pen(g: g, k: cell)
        d.r(-0.045, 0.0, 0.09, 0.42, 0.045, N1.c(0xfbe08a)); d.e(0, 0.44, 0.09, 0.09, .coral)
        d.e(0, -0.16, 0.26, 0.26, .sky); d.e(0, -0.16, 0.26, 0.09, .white.opacity(0.85)); for (x, c) in [(-0.14, Color.coral), (0.0, .mustard), (0.14, .sage)] { d.e(x, -0.16, 0.04, 0.04, c) }
        d.e(-0.1, -0.3, 0.07, 0.04, .white.opacity(0.5), -0.5)
    }
    private func toolDraw(_ ctx: GraphicsContext, _ i: Int) {
        let t = tools[i], s = cell, T = clock.T, held = t.finger != nil || t.auto > 0, h = home(i)
        ctx.fill(ellipsePath(h.x, h.y + s * 0.4, s * 0.5, s * 0.12), with: .color(N1.c(0xc9ae88, 0.55)))
        if i == 2, tucked, !held { return }
        if need == [0, 2, 3][i], !held, needAge > 5, asleep < 0 { N1.glow(ctx, h.x, h.y, s * 0.8, t: T, col: .white) }
        N1.shadow(ctx, t.pos.x, t.pos.y + s * (held ? 0.75 : 0.42), s * (held ? 0.3 : 0.38), held ? 0.08 : 0.13)
        var g = ctx; g.translateBy(x: t.pos.x, y: t.pos.y)
        switch i {
        case 0: g.volume(CGRect(x: -s / 2, y: -s / 2, width: s, height: s)) { l in self.bottleShape(l, self.milk, held ? -1.15 : 0) }
        case 1: g.rotate(by: .radians(rattleT < 0.25 ? shakeDir * 0.5 * (1 - rattleT / 0.25) : sin(T * 1.4) * 0.05)); g.volume(CGRect(x: -s / 2, y: -s / 2, width: s, height: s)) { l in self.rattleShape(l) }
        default:
            g.volume(CGRect(x: -s / 2, y: -s / 2, width: s, height: s)) { l in
                let d = Pen(g: l, k: s), wv = held ? sin(T * 6) * 0.03 : 0
                if held { d.p([(-0.46, -0.3), (0.46, -0.3 + wv), (0.5, 0.36), (0, 0.42 + wv), (-0.5, 0.36)], N1.c(0x8fc0ea)); d.r(-0.46, -0.32, 0.92, 0.12, 0.05, .white); for (x, y) in [(-0.2, 0.0), (0.2, 0.06), (0.0, 0.24)] { d.star(x, y, 0.07, .white.opacity(0.85)) } }
                else { for j in 0..<3 { d.r(-0.4, 0.14 - Double(j) * 0.15, 0.8, 0.2, 0.09, j == 2 ? N1.c(0x8fc0ea) : N1.c(0x74a8d6)) }; d.r(-0.4, -0.16, 0.8, 0.07, 0.03, .white); d.star(0.18, -0.03, 0.06, .white) }
            }
        }
    }

    // MARK: 손
    func touch(_ id: Int, _ ph: TouchPhase, _ p: CGPoint) {
        let c = cradle, w = cw
        switch ph {
        case .began:
            for i in 0..<3 where tools[i].finger == nil && hypot(p.x - tools[i].pos.x, p.y - tools[i].pos.y) < cell * 0.6 && !(i == 2 && tucked) {
                tools[i].finger = id; tools[i].p = p; tools[i].start = p; tools[i].moved = false; tools[i].auto = 0
                if i == 1 { S.glass(PENTA[8] * 2, 0.3); S.tick(3) } else { S.pop() }; Haptic.buzz(6); return
            }
            if abs(p.x - c.x) < w * 0.62, abs(p.y - c.y) < w * 0.46, rock == nil { rock = (id, p, angle, false); return }
            if abs(p.x - c.x) < w * 0.4, p.y < c.y - w * 0.46, p.y > c.y - w * 1.0 { mobile.kick(Double.random(in: 2...4) * (p.x < c.x ? 1 : -1)); N1.tune([(7, 0), (9, 0.1), (8, 0.2)], v: 0.3, oct: 2); Haptic.buzz(4); return }
            N1.poke(&sparks, p)
        case .moved:
            if let i = tools.firstIndex(where: { $0.finger == id }) { tools[i].p = p; if hypot(p.x - tools[i].start.x, p.y - tools[i].start.y) > 12 { tools[i].moved = true }; return }
            guard var r = rock, r.id == id else { return }
            if !r.moved, hypot(p.x - r.start.x, p.y - r.start.y) > 14 { r.moved = true; r.start = p; r.a0 = angle; S.wood(PENTA[0], 0.3) }
            if r.moved { r.a0 = clamp(angle + (p.x - r.start.x) / (w * 1.1), -0.22, 0.22); r.start = p }
            rock = r
        case .ended:
            if let i = tools.firstIndex(where: { $0.finger == id }) {
                tools[i].finger = nil
                if i == 2 { if !tools[2].moved || hypot(tools[2].pos.x - c.x, tools[2].pos.y - c.y) < w * 0.6 { tools[2].pos = c; tuckIn() } else { S.wood(PENTA[2], 0.3) } }
                else if !tools[i].moved { tools[i].auto = i == 0 ? (milk > 0.05 && asleep < 0 ? 4 : 0) : 1.2; if i == 0, tools[i].auto == 0 { S.boing(PENTA[2], 0.3) } }
                return
            }
            guard let r = rock, r.id == id else { return }
            rock = nil
            if !r.moved {                                                  // 톡: 토닥(아기) 또는 살짝 밀기(요람)
                if hypot(p.x - c.x, p.y - c.y) < w * 0.36 { pat(p) } else { angV += p.x < c.x ? 1.1 : -1.1; S.wood(PENTA[0], 0.4); Haptic.buzz(5) }
            }
        }
    }
}

extension Play {
    static let babydoll = Play(id: "babydoll", name: "아기 인형 돌보기", hint: "아기 곰을 먹이고 재워요.", make: { BabydollPlay() }) { g, t in
        var c = g; c.translateBy(x: 50, y: 110); c.rotate(by: .radians(sin(t * 1.6) * 0.13)); c.translateBy(x: 0, y: -52)
        let d = Pen(g: c, k: 40), wood = Color(hex: 0xddb987), dark = Color(hex: 0xc49a62)
        d.l([(-0.85, 0.36), (-0.5, 0.56), (0, 0.62), (0.5, 0.56), (0.85, 0.36)], dark, 0.1)
        d.e(0, 0.05, 0.92, 0.5, dark); d.e(0, 0, 0.92, 0.48, wood); d.e(0, -0.04, 0.78, 0.36, Color(hex: 0xfff6ea))
        d.r(-0.7, 0.02, 1.4, 0.3, 0.14, Color(hex: 0x8fc0ea)); d.r(-0.7, 0.02, 1.4, 0.09, 0.04, .white)
        N1.head(Pen(g: c, k: 30).turned(0, -0.3, 0), kind: 0, t: t, sleep: true)
        for j in 0..<2 { let ph = (t * 0.4 + Double(j) * 0.5).truncatingRemainder(dividingBy: 1); Pen(g: g, k: 5 + ph * 3).star((72 + ph * 8) / (5 + ph * 3), (34 - ph * 18) / (5 + ph * 3), 1, Color(hex: 0xfbe08a, opacity: 1 - ph), t) }
    }
}
