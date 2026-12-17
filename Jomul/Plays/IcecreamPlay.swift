import SwiftUI

/// 아이스크림 가게(떠서 쌓는 아이스크림 장난감): 다섯 가지 맛 통과 국자. 통에 국자를 꾹 넣고 문지르면 사각사각 긁히며 공이 뭉쳐지고,
/// 손을 떼면 콘으로 날아가 퐁 하고 눌려 앉는다(네 덩이까지, 흔들흔들). 통을 톡 누르기만 해도 한 덩이가 올라간다. 시럽 병은 콘 위에서 들고 있는 동안 쭉 짜지고,
/// 알록달록 가루 통은 흔들수록 뿌려지고, 체리는 꼭대기에 올라간다. 계산대 너머 동물 손님은 먹고 싶은 그림을 풍선으로 보여 주지만
/// 무엇을 주어도 좋아한다. 콘을 톡 누르거나 손님에게 끌어다 주면 날름날름 먹고 동전을 딸랑 내고 간다.
/// 입가에는 먹은 맛이 묻고, 두 덩이 넘게 먹으면 머리가 띵해 부르르 떤다. 먹고 싶던 대로 주면 알록달록 가루비가 내린다.
final class IcecreamPlay: ToyModel {
    private struct Scoop { var flavor: Int; var sauce = 0.0; var bits: [(x: Double, y: Double, c: Int)] = []; var cherry = false; var land = N1Spring() }
    private struct Ball { var flavor: Int; var a: CGPoint, b: CGPoint; var t = 0.0; var home: Bool; var cherry = false }
    private struct Tool { var pos = CGPoint.zero; var finger: Int?; var p = CGPoint.zero, start = CGPoint.zero; var auto = 0.0; var rot = N1Spring(); var moved = false, used = false }

    private static let col: [UInt32] = [0xf7a3b5, 0x94603f, 0xfbecbc, 0x9fdcc0, 0xa594e0]
    private static let dark: [UInt32] = [0xe57f97, 0x774a2e, 0xedd693, 0x7cc4a4, 0x8573c9]
    private static let bitCol: [Color] = [.coral, .sky, .mustard, .sage, .white, .plum]
    private static let sauceCol = Color(hex: 0xe59a2e)

    private var clock = Clock(), sparks = Sparks()
    private var W = 0.0, H = 0.0, started = false
    private var stack: [Scoop] = [], sway = N1Spring(), conePos = CGPoint.zero, coneAt = 0, flyT = 0.0, flyFrom = CGPoint.zero, conePop = 9.0, bite = 0, lickT = 0.0
    private var tools = [Tool(), Tool(), Tool()]                      // 0 국자, 1 시럽, 2 가루
    private var ball: (flavor: Int, size: Double)?, scrape = 0.0, shake = 0.0, squeeze = 0.0
    private var marks = [[CGPoint]](repeating: [], count: 5), tubHit = [Double](repeating: 9, count: 5)
    private var balls: [Ball] = [], cherryDrag: (id: Int, p: CGPoint, start: CGPoint)?
    private var coneDrag: (id: Int, p: CGPoint, start: CGPoint)?
    private var friend = N1Friend(0), next = N1Friend(1), phase = 0, phaseT = 0.0, wish: [Int] = [], wishCherry = false, hintT = 0.0
    private var guide = N1Guide(), ate = 0, smear: Int?                // 먹은 덩이 수, 입가에 묻은 맛
    private var coins = 0, coinPop = 9.0, served = 0
    private var rolls = Rolls()   // 화면이 돌면 통 다섯과 체리 접시가 굴러서 제자리를 찾는다

    // MARK: 자리
    private var u: Double { N1.unit(W, H) }
    private var stacked: Bool { H > 560 }
    private var pad: Bool { N1.pad(W, H) }
    private var slot: Double { stacked ? clamp(min(W / 5, u * 0.24), 70, 124) : min(W / 10, 110) }
    private var workTop: Double { stacked ? H - slot * 2 - 30 - (pad ? H * 0.07 : 0) : H - slot - 22 }
    private var counterY: Double { H * (stacked ? 0.47 : 0.45) }
    private var stage: Double { min(W, 720) }
    /// 0 콘 받침, 1…5 통, 6 시럽, 7 가루, 8 체리, 9 국자 쉬는 컵
    private func home(_ i: Int) -> CGPoint {
        if !stacked { return CGPoint(x: W / 2 + (Double(i) - 4.5) * slot, y: workTop + slot * 0.5 + (i == 0 ? slot * 0.28 : 0)) }
        if i == 0 { return CGPoint(x: W / 2 - stage * 0.24, y: workTop - 16) }
        if i <= 5 { return CGPoint(x: W / 2 + (Double(i) - 3) * slot, y: workTop + slot * 0.52) }
        return CGPoint(x: W / 2 + (Double(i) - 7.5) * slot * 1.12, y: workTop + slot * 1.54)
    }
    private var r: Double { min((home(0).y - H * 0.1) / 7.3, u * 0.105, 54) }
    private var rest: CGPoint { CGPoint(x: home(0).x, y: home(0).y - r * 1.9) }             // 받침에 꽂힌 콘의 입(테두리)
    private var k: Double { min(u * 0.19, (counterY - H * 0.1) / 2.45, 100) }
    private var seat: CGPoint { CGPoint(x: stacked ? W / 2 + stage * 0.2 : W * 0.56, y: counterY) }
    private var face: CGPoint { CGPoint(x: seat.x + slide, y: seat.y - k * 1.42) }
    private var slide: Double {
        let far = W - seat.x + k * 2.2
        if phase == 0 { return (1 - N1.back(phaseT / 0.7)) * far }
        if phase == 4, phaseT > 0.9 { return -N1.ease((phaseT - 0.9) / 0.7) * (seat.x + k * 2.2) }
        return 0
    }
    private func center(_ i: Int) -> CGPoint {
        let n = Double(i)
        return CGPoint(x: conePos.x + sway.x * r * 0.3 * (n + 1), y: conePos.y - r * 0.5 - n * r * 1.22 + abs(sway.x) * r * 0.05 * n)
    }
    private var top: CGPoint { stack.isEmpty ? CGPoint(x: conePos.x, y: conePos.y + r * 0.6) : center(stack.count - 1) }
    private var landing: CGPoint { center(stack.count) }
    private var jar: CGPoint { stacked ? CGPoint(x: W / 2 + stage * 0.27, y: (counterY + workTop) / 2 + 12) : CGPoint(x: W * 0.8, y: (counterY + workTop) / 2 + 10) }
    private func over(_ p: CGPoint) -> Bool { coneAt == 0 && abs(p.x - conePos.x) < r * 2.4 && p.y < conePos.y + r * 0.6 && p.y > top.y - r * 5.5 }
    private var pourSpot: CGPoint { CGPoint(x: top.x + r * 0.5, y: top.y - r * 2.5) }
    private func tub(at p: CGPoint) -> Int? { (0..<5).first { abs(p.x - home($0 + 1).x) < slot * 0.5 && abs(p.y - home($0 + 1).y) < slot * 0.52 } }

    // MARK: 흐름
    private func newCustomer() {
        var kd = Int.random(in: 0...6); if kd == friend.kind { kd = (kd + 3) % 7 }
        friend = next; next = N1Friend(kd)
        phase = 0; phaseT = 0; coneAt = 0; stack = []; bite = 0; conePop = 0; hintT = 0; smear = nil
        wish = (0..<Int.random(in: 1...min(3, 1 + served / 2))).map { _ in Int.random(in: 0..<5) }   // 처음 두 손님은 한 덩이만
        wishCherry = served >= 2 && Double.random(in: 0...1) < 0.45
    }
    /// 다음에 할 손놀림: 먹고 싶은 맛 통 → 체리 → 손님에게
    private var nextMove: N1Guide.Move? {
        guard phase == 1, coneAt == 0, balls.isEmpty else { return nil }
        if stack.count < wish.count {
            var left = wish
            for s in stack { if let i = left.firstIndex(of: s.flavor) { left.remove(at: i) } }
            if let f = left.first { return .tap(home(f + 1)) }
        }
        if wishCherry, !stack.contains(where: { $0.cherry }) { return .tap(home(8)) }
        return .drag(center(0), face)
    }
    func tick(_ date: Date, _ size: CGSize) {
        W = size.width; H = size.height
        if !started {
            started = true; newCustomer(); conePos = rest
            for i in 0..<3 { tools[i].pos = home([9, 6, 7][i]) }
            if N1.demo > 0 {
                stack = [Scoop(flavor: 0), Scoop(flavor: 3), Scoop(flavor: 2)]; stack[2].sauce = 0.8; stack[2].cherry = N1.demo != 3
                for j in 0..<14 { let a = -2.7 + Double(j) * 0.17; stack[2].bits.append((cos(a) * 0.6, sin(a) * 0.62 - Double(j % 3) * 0.1, j)) }
                phase = 1; phaseT = 1; wish = [0, 3, 2]; wishCherry = true; marks[0] = [CGPoint(x: -0.15, y: -0.1), CGPoint(x: 0.12, y: 0.12)]
                if N1.demo == 3 { stack.removeLast(); tools[0].finger = -1; tools[0].p = CGPoint(x: home(2).x + 10, y: home(2).y - 70); ball = (1, 1); tools[1].auto = 99 }
            }
        }
        let dt = clock.step(date), T = clock.T
        rolls.track(size, dt, (1...5).map { home($0) } + [home(8)], r: slot * 0.43)
        sparks.tick(dt); guide.tick(dt); friend.tick(dt); phaseT += dt; conePop += dt; coinPop += dt
        sway.step(dt, k: 70, d: 4.5)
        for i in stack.indices { stack[i].land.step(dt, k: 320, d: 11) }
        for i in 0..<5 { tubHit[i] += dt }
        if N1.demo == 2, T > 0.8, coneAt == 0, phase == 1 { give() }
        // 콘: 받침·손가락·손님 사이
        switch coneAt {
        case 0:
            let to = coneDrag.map { CGPoint(x: $0.p.x, y: $0.p.y - r * 0.4) } ?? rest
            let old = conePos.x
            conePos.x += (to.x - conePos.x) * min(1, dt * 16); conePos.y += (to.y - conePos.y) * min(1, dt * 16)
            sway.kick(-(conePos.x - old) * 0.06)
        case 1:
            flyT += dt * 2.8
            let e = N1.ease(flyT), to = eatSpot
            conePos = CGPoint(x: flyFrom.x + (to.x - flyFrom.x) * e, y: flyFrom.y + (to.y - flyFrom.y) * e - sin(e * .pi) * 30)
            if flyT >= 1 { coneAt = 2; phase = 2; phaseT = 0; lickT = 0.15 }
        default:
            let to = eatSpot
            conePos.x += (to.x - conePos.x) * min(1, dt * 9); conePos.y += (to.y - conePos.y) * min(1, dt * 9)
        }
        switch phase {
        case 0: if phaseT > 0.7 { phase = 1; phaseT = 0; N1.voice(friend.kind); friend.hop.kick(-2) }
        case 1:
            hintT += dt
            if !stack.isEmpty, hintT > 7 { hintT = 0; friend.openTo = 0.7; friend.hop.kick(-1.5); S.glass(PENTA[6], 0.25) }
            if hintT > 0.8, friend.openTo > 0, coneDrag == nil { friend.openTo = 0 }
            if let t = tools.first(where: { $0.finger != nil }) { friend.watch(t.pos, from: face) } else if let c = coneDrag { friend.watch(c.p, from: face) }
        case 2: eat(dt)
        case 3:
            if phaseT > 0.55 { phase = 4; phaseT = 0; coins += 1; coinPop = 0; N1.coin(); if coins % 5 == 0 { Cheer.win(&sparks, jar.x, jar.y - 30) } }
        default:
            if ate >= 2, phaseT < 0.9 {                                  // 머리가 띵! 부르르
                friend.lean.x = sin(T * 45) * 0.7
                if Int(T * 14) != Int((T - dt) * 14) {
                    S.tick(Int.random(in: 3...4)); Haptic.buzz(3)
                    sparks.add(0, face.x + Double.random(in: -1...1) * k * 0.7, face.y - k * 0.5, vy: -70, life: 0.6, c: .sky, size: 0.8)
                }
            }
            if phaseT > 1.6 { newCustomer() }
        }
        toolsTick(dt)
        for i in balls.indices { balls[i].t += dt * 3.4 }
        for b in balls where b.t >= 1 {
            if b.cherry { if b.home { S.pop() } else if !stack.isEmpty { stack[stack.count - 1].cherry = true; stack[stack.count - 1].land.kick(2); S.pop(); S.glass(PENTA[8], 0.5); Haptic.buzz(7); happy(0.5) } }
            else if b.home { S.squish(0.5); Haptic.buzz(4) } else { plop(b.flavor) }
        }
        balls.removeAll { $0.t >= 1 }
    }
    private var eatSpot: CGPoint {
        let n = Double(max(0, stack.count - 1))
        return CGPoint(x: face.x - k * 0.06, y: face.y + k * 0.42 + r * (stack.isEmpty ? -0.2 : 1.3) + n * r * 1.22)
    }
    private func toolsTick(_ dt: Double) {
        for i in 0..<3 {
            var t = tools[i]
            var to = home([9, 6, 7][i])
            if i == 0 { to.y -= slot * 0.2 }
            if t.finger != nil { to = CGPoint(x: t.p.x, y: t.p.y - (i == 0 ? r * 0.9 : slot * 0.5)) } else if t.auto > 0 { t.auto -= dt; to = pourSpot }
            let old = t.pos, f = min(1, dt * (t.finger != nil ? 24 : 10))
            t.pos.x += (to.x - t.pos.x) * f; t.pos.y += (to.y - t.pos.y) * f
            let on = i > 0 && !stack.isEmpty && over(t.pos) && (t.finger != nil || t.auto > 0)
            t.rot.to = on ? 2.45 : (i == 0 && t.finger != nil && ball != nil && (ball?.size ?? 1) < 1 ? 0.45 : 0)
            t.rot.step(dt, k: 140, d: 13)
            if on { t.used = true }
            if on, i == 1, t.rot.x > 1.6 {                              // 시럽: 들고 있는 동안 쭉
                let n = stack.count - 1
                stack[n].sauce = min(1, stack[n].sauce + dt * 0.5); squeeze -= dt
                if squeeze <= 0 { squeeze = 0.13; S.squish(0.22 + Double.random(in: 0...0.1)); Haptic.buzz(2); if stack[n].sauce >= 1 { sparks.add(3, top.x + Double.random(in: -1...1) * r, top.y + r * 0.4, vy: 30, life: 0.5, c: Self.sauceCol, size: 0.8) } }
            }
            if on, i == 2, t.rot.x > 1.6 {                              // 가루: 흔들수록 솔솔
                shake += hypot(t.pos.x - old.x, t.pos.y - old.y) + dt * 26
                while shake > 15 {
                    shake -= 15
                    let n = stack.count - 1, a = Double.random(in: -2.75 ... -0.4), q = Double.random(in: 0.25...0.86), c = Int.random(in: 0..<6)
                    if stack[n].bits.count < 30 { stack[n].bits.append((cos(a) * q, sin(a) * q * 0.9, c)) }
                    sparks.add(4, t.pos.x + Double.random(in: -8...8), t.pos.y + slot * 0.3, vx: Double.random(in: -20...20), vy: 120, life: 0.3, c: Self.bitCol[c], size: 0.5)
                    S.tick(Int.random(in: 1...4)); Haptic.buzz(2)
                }
            }
            tools[i] = t
        }
    }
    /// 공이 콘 위에 퐁
    private func plop(_ flavor: Int) {
        guard coneAt == 0, stack.count < 4 else { return }
        var s = Scoop(flavor: flavor); s.land.x = 1; stack.append(s)
        sway.kick(Double.random(in: -1...1) * 2.2)
        S.squish(0.7); S.drop(PENTA[stack.count], 0.5); S.thock(); Haptic.buzz(10)
        let c = top
        for j in 0..<6 { sparks.add(3, c.x + Double(j - 3) * r * 0.3, c.y + r * 0.5, vx: Double(j - 3) * 30 + 15, vy: -90, life: 0.45, c: N1.c(Self.col[flavor]), size: 0.9) }
        happy(stack.count <= wish.count && wish[stack.count - 1] == flavor ? 0.8 : 0.4); hintT = 0
        World.shared.add(2)
    }
    private func happy(_ s: Double) { if phase == 1 { friend.hop.kick(-2.4 * s); friend.joy = max(friend.joy, 0.7 * s) } }
    /// 손님에게 건넨다
    private func give() {
        guard coneAt == 0, phase == 1 else { return }
        coneAt = 1; flyT = 0; flyFrom = conePos; coneDrag = nil
        let match = stack.map { $0.flavor }.sorted() == wish.sorted() && (!wishCherry || stack.contains { $0.cherry })
        friend.cheer(match ? 1.2 : 0.8); friend.openTo = 0; N1.voice(friend.kind); S.pop(); Haptic.buzz(9)
        ate = stack.count
        if match {
            sparks.burst(face.x, face.y - k, n: 12, speed: 200); N1.tune([(4, 0.1), (6, 0.2), (8, 0.3)])
            for j in 0..<36 { sparks.add(4, Double.random(in: 0...W), Double.random(in: -80...H * 0.25), vy: 190, life: Double.random(in: 1.0...1.9), c: Self.bitCol[j % 6], size: 1.1) }   // 가루비
        } else { sparks.hearts(face.x, face.y - k) }
    }
    private func eat(_ dt: Double) {
        lickT += dt
        if !stack.isEmpty {
            friend.openTo = lickT > 0.2 ? 0.9 : 0.2
            guard lickT > 0.55 else { return }
            lickT = 0; smear = stack.removeLast().flavor
            S.squish(0.5); S.drop(PENTA[5 + stack.count], 0.35); Haptic.buzz(5); friend.hop.kick(-1.2)
            sparks.hearts(face.x + k * 0.7, face.y - k * 0.5, n: 1)
        } else if lickT > 0.32 {
            lickT = 0; bite += 1; S.crunch(0.7); Haptic.buzz(6); friend.openTo = 0; friend.munch(0.5)
            if bite >= 3 {
                phase = 3; phaseT = 0; served += 1; friend.cheer(1); N1.voice(friend.kind)
                Cheer.good(served); World.shared.add(6)
            }
        }
    }

    // MARK: 그리기
    func draw(_ ctx: GraphicsContext) {
        guard W > 0, started else { return }
        let T = clock.T, k = k, r = r
        Backdrops.plain(ctx, W, H, 0xfdf1e4)
        if phase == 1, !stack.isEmpty, coneDrag != nil { N1.glow(ctx, face.x, face.y, k * 1.3, t: T, col: .white) }
        friend.draw(ctx, seat.x + slide, counterY, k: k, t: T)
        if let m = smear {                                               // 입가에 묻은 아이스크림
            let d = ctx.pen(face.x, face.y + friend.hop.x * k * 0.1, k: k), col = N1.c(Self.col[m])
            d.e(-0.21, 0.27, 0.09, 0.07, col); d.e(0.2, 0.3, 0.11, 0.08, col); d.e(0.09, 0.4, 0.07, 0.06, col)
        }
        counter(ctx)
        // 동전 접시
        let j = jar
        N1.plate(ctx, j.x, j.y, r * 1.0, col: N1.c(0xbfe3ee))
        for i in 0..<min(coins % 5 == 0 && coins > 0 && coinPop < 1.2 ? 5 : coins % 5, 5) {
            let last = i == (coins + 4) % 5 && coinPop < 0.4, up = last ? (1 - N1.pop(coinPop, 0.4)) * 30 : 0
            N1.coin(ctx, j.x + (Double(i) - 2) * r * 0.2, j.y - 6 - Double(i) * 6 - up, r * 0.36, squash: 1)
        }
        if phase == 3 {                                                  // 동전이 날아간다
            let e = N1.ease(phaseT / 0.55), a = CGPoint(x: face.x - k * 0.6, y: counterY - k * 0.3)
            N1.coin(ctx, a.x + (j.x - a.x) * e, a.y + (j.y - 20 - a.y) * e - sin(e * .pi) * 60, r * 0.36, squash: abs(cos(e * 9)))
        }
        if phase == 1 { bubble(ctx) }
        // 통과 양념
        for i in 0..<5 { tubDraw(rolls.on(ctx, i), i) }
        let ch = home(8), cup = home(9), pg = rolls.on(ctx, 5)
        N1.plate(pg, ch.x, ch.y + slot * 0.16, slot * 0.4, col: N1.c(0x8fd0e8))
        for (i, d) in [(-0.2, -0.02), (0.02, -0.12), (0.2, 0.0), (-0.06, 0.08), (0.14, 0.1)].enumerated() { cherry(pg, ch.x + d.0 * slot, ch.y + d.1 * slot + slot * 0.1, slot * 0.13, T + Double(i)) }
        N1.rr(ctx, cup.x - slot * 0.24, cup.y - slot * 0.02, slot * 0.48, slot * 0.4, 9, N1.c(0xc3ced4)); N1.rr(ctx, cup.x - slot * 0.24, cup.y - slot * 0.02, slot * 0.48, 8, 4, N1.c(0xe3eaee))
        ctx.fill(ellipsePath(cup.x, cup.y + slot * 0.02, slot * 0.2, slot * 0.05), with: .color(N1.c(0x9fd8f0)))
        // 콘
        let st = home(0)
        N1.shadow(ctx, st.x, st.y + 6, r * 1.3)
        N1.wood(ctx, CGRect(x: st.x - r * 1.15, y: st.y - r * 0.5, width: r * 2.3, height: r * 0.56), radius: r * 0.2, col: N1.c(0xddb987), edge: 5, grain: false)
        ctx.fill(ellipsePath(st.x, st.y - r * 0.42, r * 0.5, r * 0.12), with: .color(N1.c(0x9a6a44, 0.6)))
        if coneAt == 0, coneDrag == nil, stack.count >= 4 || (phase == 1 && hintT > 5 && !stack.isEmpty) { N1.glow(ctx, conePos.x, conePos.y, r * 1.6, t: T, col: .white) }
        coneDraw(ctx)
        for b in balls {
            let e = b.t, x = b.a.x + (b.b.x - b.a.x) * e, y = b.a.y + (b.b.y - b.a.y) * e - sin(e * .pi) * r * (b.home ? 0.6 : 1.4)
            if b.cherry { cherry(ctx, x, y, r * 0.32, 0) } else { scoop(ctx, x, y, r, Scoop(flavor: b.flavor), stretch: 0.12) }
        }
        // 도구
        bottle(ctx, tools[1]); shaker(ctx, tools[2]); scooper(ctx, tools[0])
        if let c = cherryDrag { N1.shadow(ctx, c.p.x, c.p.y + 10, r * 0.3, 0.1); cherry(ctx, c.p.x, c.p.y - slot * 0.45, r * 0.36, T) }
        sparks.draw(ctx)
        guide.draw(ctx, nextMove, k: slot * 0.5)
    }
    private func counter(_ ctx: GraphicsContext) {
        let cy = counterY
        N1.fill(ctx, CGRect(x: -BLEED, y: cy, width: W + BLEED * 2, height: H - cy + BLEED), N1.c(0xfff7ea))
        N1.fill(ctx, CGRect(x: -BLEED, y: cy, width: W + BLEED * 2, height: 9), .white)
        N1.fill(ctx, CGRect(x: -BLEED, y: cy + 9, width: W + BLEED * 2, height: 5), N1.c(0xf48fa6, 0.55))
        let a = home(1), b = home(5), wd = b.x - a.x + slot + 12                         // 통이 앉은 냉장 칸
        N1.rr(ctx, a.x - slot / 2 - 6, a.y - slot * 0.52, wd, slot * 1.04, 20, N1.c(0xcfdde3)); N1.rr(ctx, a.x - slot / 2 - 6, a.y - slot * 0.52, wd, 7, 4, N1.c(0xb6c8d0))
    }
    private func tubDraw(_ ctx: GraphicsContext, _ i: Int) {
        let c = home(i + 1), s = slot * 0.86, hit = tubHit[i] < 0.3 ? sin(tubHit[i] / 0.3 * .pi) * 3 : 0
        N1.rr(ctx, c.x - s / 2, c.y - s / 2 + hit, s, s, s * 0.2, N1.c(0xf2f6f8)); N1.rr(ctx, c.x - s / 2 + 5, c.y - s / 2 + 5 + hit, s - 10, s - 10, s * 0.16, N1.c(Self.dark[i]))
        var g = ctx; g.clip(to: Path(roundedRect: CGRect(x: c.x - s / 2 + 5, y: c.y - s / 2 + 9 + hit, width: s - 10, height: s - 14), cornerRadius: s * 0.16))
        g.fill(Path(CGRect(x: c.x - s, y: c.y - s, width: s * 2, height: s * 2)), with: .color(N1.c(Self.col[i])))
        g.fill(ellipsePath(c.x - s * 0.12, c.y - s * 0.16 + hit, s * 0.26, s * 0.14, -0.3), with: .color(.white.opacity(0.28)))
        for m in marks[i] { g.fill(ellipsePath(c.x + m.x * s, c.y + m.y * s + hit, s * 0.17, s * 0.1, m.x * 3), with: .color(N1.c(Self.dark[i]))); g.fill(ellipsePath(c.x + m.x * s, c.y + m.y * s + hit + s * 0.035, s * 0.15, s * 0.075, m.x * 3), with: .color(N1.c(Self.col[i]))) }
        flecks(g, c.x, c.y + hit, s * 0.42, i)
    }
    private func flecks(_ g: GraphicsContext, _ x: Double, _ y: Double, _ q: Double, _ f: Int) {
        let pts = [(-0.5, 0.35), (0.45, -0.3), (0.3, 0.5), (-0.2, -0.55), (0.62, 0.2)]
        switch f {
        case 0: for p in pts.prefix(3) { g.fill(ellipsePath(x + p.0 * q, y + p.1 * q, q * 0.09, q * 0.06, p.0), with: .color(N1.c(0xe2536f))) }
        case 1: g.stroke(Path { $0.addArc(center: CGPoint(x: x + q * 0.1, y: y + q * 0.15), radius: q * 0.42, startAngle: .radians(0.4), endAngle: .radians(2.4), clockwise: false) }, with: .color(N1.c(0xb07a52)), style: StrokeStyle(lineWidth: q * 0.11, lineCap: .round))
        case 3: for p in pts { g.fill(ellipsePath(x + p.0 * q, y + p.1 * q, q * 0.08, q * 0.06, p.1 * 2), with: .color(N1.c(0x5a3d26))) }
        case 4: for p in pts.prefix(4) { g.fill(ellipsePath(x + p.0 * q, y + p.1 * q, q * 0.08, q * 0.08), with: .color(N1.c(0x6a57b8))) }
        default: break
        }
    }
    /// 아이스크림 한 덩이
    private func scoop(_ ctx: GraphicsContext, _ x: Double, _ y: Double, _ r: Double, _ s: Scoop, stretch: Double = 0, size: Double = 1) {
        let q = r * size, sq = s.land.x * 0.3 - stretch, sx = 1 + sq, sy = 1 - sq, col = N1.c(Self.col[s.flavor]), dk = N1.c(Self.dark[s.flavor])
        var g = ctx; g.translateBy(x: x, y: y + q * sq * 0.6); g.scaleBy(x: sx, y: sy)
        let d = Pen(g: g, k: q)
        for dx in [-0.66, -0.24, 0.2, 0.64] { d.e(dx, 0.6, 0.3, 0.24, dk) }
        d.e(0, 0, 1, 0.95, dk); d.e(-0.05, -0.07, 0.93, 0.86, col)
        for dx in [-0.6, -0.16, 0.3] { d.e(dx, 0.56, 0.27, 0.2, col) }
        d.e(-0.38, -0.46, 0.22, 0.12, .white.opacity(0.45), -0.5)
        flecks(g, 0, 0, q * 0.9, s.flavor)
        if s.sauce > 0 {                                               // 시럽 모자와 흘러내린 줄기
            let w = 0.5 + 0.48 * min(1, s.sauce * 1.5)
            d.dome(0, -0.1, w, 0.86 * (0.75 + 0.25 * min(1, s.sauce * 2)), Self.sauceCol)
            for (i, dx) in [-0.55, -0.1, 0.4, 0.72].enumerated() where abs(dx) < w {
                let len = max(0, s.sauce - 0.2 - Double(i % 2) * 0.15) * 0.75
                d.r(dx - 0.11, -0.2, 0.22, 0.14 + len, 0.11, Self.sauceCol)
            }
            d.e(-0.25, -0.62, 0.2, 0.08, .white.opacity(0.4), -0.4)
        }
        for b in s.bits { var bg = g; bg.translateBy(x: b.x * q, y: b.y * q); bg.rotate(by: .radians(Double(b.c) * 1.3 + b.x * 4)); bg.fill(Path(roundedRect: CGRect(x: -q * 0.1, y: -q * 0.035, width: q * 0.2, height: q * 0.07), cornerRadius: q * 0.035), with: .color(Self.bitCol[b.c % 6])) }
        if s.cherry { cherry(g, 0, -q * 1.0, q * 0.34, 0) }
    }
    private func cherry(_ g: GraphicsContext, _ x: Double, _ y: Double, _ q: Double, _ t: Double) {
        let d = g.pen(x, y, k: q)
        d.l([(0, -0.6), (0.25, -1.5), (0.7, -1.9 + sin(t * 2) * 0.05)], N1.c(0x6aa84f), 0.16)
        d.e(0, 0.06, 1, 0.95, N1.c(0xb8202f)); d.e(-0.05, 0, 0.94, 0.88, N1.c(0xdc3545)); d.e(-0.35, -0.35, 0.24, 0.15, .white.opacity(0.6), -0.5)
    }
    /// 와플 콘과 그 위에 쌓인 덩이들
    private func coneDraw(_ ctx: GraphicsContext) {
        let r = r, c = conePos, sc = N1.pop(conePop, 0.35), cut = Double(bite) * 0.62
        guard sc > 0.02, bite < 3 else { return }
        var g = ctx; g.translateBy(x: c.x, y: c.y); g.scaleBy(x: sc, y: sc); g.rotate(by: .radians(coneAt == 0 ? sway.x * 0.04 : 0))
        g.volume(CGRect(x: -r, y: 0, width: r * 2, height: r * 2.4)) { l in
            let d = Pen(g: l, k: r), w = 0.92 * (1 - cut / 2.4)
            let shape = d.path([(-w, cut), (w, cut), (0.1, 2.3), (-0.1, 2.3)])
            l.fill(shape, with: .color(N1.c(0xe2b06a)))
            var q = l; q.clip(to: shape)
            for i in -3...6 { let x = Double(i) * 0.42; q.stroke(Pen(g: q, k: r).path([(x, 0), (x - 1.0, 2.4)], close: false), with: .color(N1.c(0xc98f48)), lineWidth: max(2.5, r * 0.07)); q.stroke(Pen(g: q, k: r).path([(x - 1.2, 0), (x - 0.2, 2.4)], close: false), with: .color(N1.c(0xc98f48)), lineWidth: max(2.5, r * 0.07)) }
            if bite == 0 { d.r(-0.98, -0.06, 1.96, 0.3, 0.12, N1.c(0xedc281)) }
        }
        for (i, s) in stack.enumerated() {
            let p = center(i), licked = coneAt == 2 && i == stack.count - 1 ? 1 - max(0, lickT - 0.2) * 0.9 : 1
            scoop(ctx, p.x, p.y, r, s, size: sc * licked)
        }
    }
    private func bubble(_ ctx: GraphicsContext) {
        let k = k, T = clock.T, br = k * 0.78, sc = N1.pop(phaseT - 0.15, 0.3)
        guard sc > 0.02 else { return }
        let c = stacked ? CGPoint(x: min(W - br - 6, face.x + k * 0.5), y: max(H * 0.085 + br, face.y - k * 0.95 - br)) : CGPoint(x: face.x + k * 1.2 + br, y: face.y - k * 0.1)
        var g = ctx; g.translateBy(x: c.x, y: c.y); g.scaleBy(x: sc, y: sc); g.translateBy(x: -c.x, y: -c.y)
        N1.bubble(g, c.x, c.y, br, tail: face, t: T)
        let q = br * (wish.count > 2 ? 0.2 : 0.24), bob = sin(T * 2) * 2, base = c.y + br * 0.68 + bob - q * 2.1
        g.fill(Pen(g: g, k: q).path([(c.x / q - 0.9, base / q), (c.x / q + 0.9, base / q), (c.x / q, base / q + 2.1)]), with: .color(N1.c(0xe2b06a)))
        for (i, f) in wish.enumerated() { var s = Scoop(flavor: f); s.cherry = wishCherry && i == wish.count - 1; scoop(g, c.x, base - q * 0.5 - Double(i) * q * 1.22, q, s) }
    }
    private func scooper(_ ctx: GraphicsContext, _ t: Tool) {
        let r = r, lift = t.finger != nil
        if lift { N1.shadow(ctx, t.pos.x + r * 0.3, t.pos.y + r * 1.6, r * 0.8, 0.1) }
        var g = ctx; g.translateBy(x: t.pos.x, y: t.pos.y); g.rotate(by: .radians(t.rot.x * 0.5 + (lift ? 0 : 0.25)))
        g.volume(CGRect(x: -r, y: -r, width: r * 3, height: r * 4)) { l in
            let d = Pen(g: l, k: r)
            let h = d.turned(0.3, 0.6, -0.5)
            h.r(-0.16, 0, 0.32, 1.0, 0.1, N1.c(0xc3ced4)); h.r(-0.24, 0.8, 0.48, 1.7, 0.24, .coral); h.r(-0.24, 0.8, 0.16, 1.7, 0.08, N1.c(0xf28a72)); h.e(0, 2.25, 0.09, 0.09, N1.c(0xc94a38))
            d.e(0, 0.1, 0.98, 0.9, N1.c(0xaebbc2)); d.e(0, 0.02, 0.9, 0.8, N1.c(0xdfe7ea))
        }
        if let b = ball { scoop(ctx, t.pos.x, t.pos.y - r * 0.2, r, Scoop(flavor: b.flavor), size: 0.35 + 0.65 * sqrt(b.size)) }
    }
    private func bottle(_ ctx: GraphicsContext, _ t: Tool) {
        let s = slot * 0.8, on = t.rot.x > 1.6, T = clock.T, sq = on ? sin(T * 24) * 0.05 : 0
        if on, !stack.isEmpty {                                          // 흘러내리는 줄기
            let tip = CGPoint(x: t.pos.x + sin(t.rot.x) * s * 0.62, y: t.pos.y - cos(t.rot.x) * s * 0.62)
            var p = Path(); p.move(to: tip); p.addQuadCurve(to: CGPoint(x: top.x, y: top.y - r * 0.7), control: CGPoint(x: top.x, y: tip.y))
            ctx.stroke(p, with: .color(Self.sauceCol), style: StrokeStyle(lineWidth: 6 + sin(T * 30), lineCap: .round))
        }
        if t.finger != nil || t.auto > 0 { N1.shadow(ctx, t.pos.x, t.pos.y + s * 0.8, s * 0.3, 0.1) }
        var g = ctx; g.translateBy(x: t.pos.x, y: t.pos.y); g.rotate(by: .radians(t.rot.x)); g.scaleBy(x: 1 - sq * 2, y: 1 + sq)
        g.volume(CGRect(x: -s / 2, y: -s / 2, width: s, height: s)) { l in
            let d = Pen(g: l, k: s)
            d.r(-0.2, -0.22, 0.4, 0.68, 0.14, N1.c(0xf0a63a)); d.r(-0.2, -0.22, 0.13, 0.68, 0.06, N1.c(0xf7c165)); d.r(-0.2, 0.02, 0.4, 0.26, 0.04, .cream); d.e(0, 0.15, 0.09, 0.09, Self.sauceCol)
            d.r(-0.16, -0.32, 0.32, 0.14, 0.05, .coral); d.p([(-0.09, -0.32), (0.09, -0.32), (0.03, -0.6), (-0.03, -0.6)], .coral)
        }
    }
    private func shaker(_ ctx: GraphicsContext, _ t: Tool) {
        let s = slot * 0.8, jig = t.rot.x > 1.6 ? sin(clock.T * 30) * 2 : 0
        if t.finger != nil || t.auto > 0 { N1.shadow(ctx, t.pos.x, t.pos.y + s * 0.8, s * 0.3, 0.1) }
        var g = ctx; g.translateBy(x: t.pos.x, y: t.pos.y + jig); g.rotate(by: .radians(t.rot.x))
        g.volume(CGRect(x: -s / 2, y: -s / 2, width: s, height: s)) { l in
            let d = Pen(g: l, k: s)
            d.r(-0.22, -0.16, 0.44, 0.62, 0.12, N1.c(0xeef6f8)); d.r(-0.18, 0.02, 0.36, 0.4, 0.09, .white)
            for j in 0..<12 { d.e(-0.13 + Double(j % 4) * 0.085, 0.1 + Double(j / 4) * 0.11, 0.03, 0.03, Self.bitCol[j % 4]) }
            d.r(-0.24, -0.34, 0.48, 0.22, 0.08, N1.c(0xaebbc2)); for x in [-0.1, 0.0, 0.1] { d.e(x, -0.26, 0.022, 0.022, .ink.opacity(0.5)) }
        }
    }

    // MARK: 손
    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        guide.touch(id, phase)
        switch phase {
        case .began:
            if let j = tub(at: p) {
                tubHit[j] = 0
                guard tools[0].finger == nil else { S.squish(0.3); return }
                tools[0].finger = id; tools[0].p = p; tools[0].start = p; tools[0].moved = false
                if ball == nil || (ball?.size ?? 0) < 1 { ball = (j, 0.1) }
                S.squish(0.5); S.thock(); Haptic.buzz(7); return
            }
            for (i, h) in [9, 6, 7].enumerated() where tools[i].finger == nil && hypot(p.x - home(h).x, p.y - home(h).y) < slot * 0.55 {
                tools[i].finger = id; tools[i].p = p; tools[i].start = p; tools[i].moved = false; tools[i].used = false; tools[i].auto = 0
                if i == 0 { S.knock(.iron, 0.3) } else { S.pop() }; Haptic.buzz(6); return
            }
            if hypot(p.x - home(8).x, p.y - home(8).y) < slot * 0.55, cherryDrag == nil { cherryDrag = (id, p, p); S.pop(); Haptic.buzz(5); return }
            if coneAt == 0, abs(p.x - conePos.x) < r * 1.5, p.y > top.y - r * 1.4, p.y < home(0).y + 16, coneDrag == nil {
                coneDrag = (id, p, p); S.wood(PENTA[3], 0.4); Haptic.buzz(6); sway.kick(1); return
            }
            if hypot(p.x - face.x, p.y - face.y) < k * 1.2 {
                if self.phase == 1, !stack.isEmpty { give() } else { friend.hop.kick(-2.5); friend.joy = 0.6; N1.voice(friend.kind); Haptic.buzz(5) }
                return
            }
            if hypot(p.x - jar.x, p.y - jar.y) < r * 1.3, coins > 0 { N1.coin(); coinPop = 0.2; return }
            N1.poke(&sparks, p)
        case .moved:
            if cherryDrag?.id == id { cherryDrag?.p = p; return }
            if coneDrag?.id == id { coneDrag?.p = p; return }
            guard let i = tools.firstIndex(where: { $0.finger == id }) else { return }
            let dist = hypot(p.x - tools[i].p.x, p.y - tools[i].p.y)
            tools[i].p = p
            if hypot(p.x - tools[i].start.x, p.y - tools[i].start.y) > 14 { tools[i].moved = true }
            guard i == 0 else { return }
            if ball == nil, let j = tub(at: p) { ball = (j, 0.1); tubHit[j] = 0; S.squish(0.4) }   // 국자를 먼저 집어 통에 넣어도 떠진다
            if var b = ball, b.size < 1 {                               // 통을 긁어 공을 뭉친다
                if let j = tub(at: p) {
                    if b.flavor != j { b = (j, 0.1) }
                    b.size += dist / (slot * 0.7); scrape += dist
                    if scrape > 18 {
                        scrape = 0; S.crunch(0.1 + Double.random(in: 0...0.06)); S.squish(0.16); Haptic.buzz(3); tubHit[j] = 0.12
                        let c = home(j + 1); marks[j].append(CGPoint(x: clamp((p.x - c.x) / slot, -0.3, 0.3), y: clamp((p.y - c.y) / slot, -0.3, 0.3))); if marks[j].count > 5 { marks[j].removeFirst() }
                    }
                    if b.size >= 1 { b.size = 1; S.pop(); Haptic.buzz(8) }
                    ball = b
                } else { ball = (b.flavor, 1); S.pop(); Haptic.buzz(8) }          // 조금만 긁어도 한 덩이
            } else if let b = ball, coneAt == 0, stack.count < 4, hypot(tools[0].pos.x - landing.x, tools[0].pos.y - landing.y) < r * 1.1 {
                ball = nil; plop(b.flavor)                               // 콘 꼭대기에 닿으면 바로 퐁
            }
        case .ended:
            if let c = cherryDrag, c.id == id {
                cherryDrag = nil
                let from = CGPoint(x: p.x, y: p.y - slot * 0.45)
                let ok = coneAt == 0 && !stack.isEmpty && !(stack.last?.cherry ?? true)      // 어디에 놓아도 꼭대기로
                balls.append(Ball(flavor: 0, a: from, b: ok ? CGPoint(x: top.x, y: top.y - r) : home(8), home: !ok, cherry: true)); return
            }
            if let c = coneDrag, c.id == id {
                coneDrag = nil
                let tap = hypot(p.x - c.start.x, p.y - c.start.y) < 14
                if tap ? !stack.isEmpty : (hypot(p.x - face.x, p.y - face.y) < k * 2.4 || p.y < counterY) { give() }
                else { sway.kick(tap ? 3 : 1.5); S.boing(PENTA[4], 0.35); Haptic.buzz(4) }
                return
            }
            guard let i = tools.firstIndex(where: { $0.finger == id }) else { return }
            tools[i].finger = nil
            if i > 0 {
                if !tools[i].used { tools[i].auto = stack.isEmpty || coneAt != 0 ? 0 : 1.1; if tools[i].auto == 0 { S.boing(PENTA[2], 0.3) } }
                return
            }
            guard let b = ball else { return }
            ball = nil
            // 톡 눌렀든 덜 긁었든 어디서 놓았든, 자리가 있으면 콘으로 간다
            let from = tools[0].moved ? CGPoint(x: tools[0].pos.x, y: tools[0].pos.y - r * 0.2) : home(b.flavor + 1)
            let n = stack.count + balls.filter { !$0.home && !$0.cherry }.count, toCone = coneAt == 0 && n < 4
            if !toCone, coneAt == 0 { sway.kick(2.5); S.boing(PENTA[1], 0.3) }
            balls.append(Ball(flavor: b.flavor, a: from, b: toCone ? center(n) : home(b.flavor + 1), home: !toCone))
        }
    }
}

extension Play {
    static let icecream = Play(id: "icecream", name: "아이스크림 가게", hint: "아이스크림을 떠서 콘에 쌓아요.", make: { IcecreamPlay() }) { g, t in
        let d = g.pen(50, 86, k: 11), sw = sin(t * 1.8) * 0.07
        d.p([(-0.95, -2.5), (0.95, -2.5), (0.1, 0), (-0.1, 0)], Color(hex: 0xe2b06a))
        for x in [-0.45, 0.0, 0.45] { d.l([(x, -2.5), (x * 0.3 - 0.25, -1.1)], Color(hex: 0xc98f48), 0.09); d.l([(x, -2.5), (x * 0.3 + 0.25, -1.1)], Color(hex: 0xc98f48), 0.09) }
        d.r(-1.02, -2.62, 2.04, 0.3, 0.12, Color(hex: 0xedc281))
        for (i, c) in [0xf7a3b5, 0x9fdcc0, 0xfbecbc].enumerated() {
            let n = Double(i), x = sw * (n + 1) * 1.2, y = -3.15 - n * 1.15
            for dx in [-0.6, 0.0, 0.6] { d.e(x + dx, y + 0.55, 0.36, 0.24, Color(hex: UInt32(c))) }
            d.e(x, y, 1, 0.92, Color(hex: UInt32(c))); d.e(x - 0.38, y - 0.42, 0.22, 0.12, .white.opacity(0.5), -0.5)
        }
        let cx = sw * 3.6, cy = -6.3
        d.l([(cx, cy), (cx + 0.2, cy - 0.5)], Color(hex: 0x6aa84f), 0.1); d.e(cx, cy + 0.2, 0.36, 0.34, Color(hex: 0xdc3545))
        for (i, p) in [(-0.4, -5.7), (0.3, -5.9), (0.5, -5.4), (-0.1, -6.0)].enumerated() { d.e(cx * 0.8 + p.0, p.1, 0.12, 0.05, [Color.sky, .mustard, .coral, .white][i], Double(i)) }
    }
}
