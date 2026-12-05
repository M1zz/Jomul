import SwiftUI

/// 깜짝 상자 — 옆에 손잡이가 달린 상자. 손가락으로 손잡이 둘레를 빙글빙글 돌리면 돌린 만큼 가락이 한 음씩 나온다
/// (빨리 돌리면 빠른 노래). 가락이 끝나면 뚜껑이 벌컥 열리며 용수철 달린 친구가 튀어나온다(매번 다른 친구).
/// 친구를 아래로 꾹 누르면 뚜껑이 닫히고 새 가락이 시작된다. 줄무늬 벽지 방, 둥근 깔개 한가운데 놓인 칠한 나무 상자.
final class JackPlay: ToyModel {
    private var clock = Clock(), sparks = Sparks()
    private var W = 0.0, H = 0.0
    private var pad: Bool { Qa.pad(W, H) }
    private var wide: Bool { !pad && W > H * 1.15 }
    private var u: Double { pad ? 480 : min(W, H) }
    private let tunes = [[0, 2, 4, 5, 4, 2, 4, 7, 5, 4, 2, 1, 0, 2, 4, 5, 7, 9],
                         [4, 4, 5, 7, 5, 4, 2, 0, 2, 4, 2, 1, 0, 2, 4, 7],
                         [7, 5, 4, 2, 4, 5, 7, 9, 7, 5, 4, 2, 0, 1, 2, 4, 5, 7]]
    private var tune = 0, pos = 0
    private var acc = 0.0, crankA = -0.6, shakeT = 9.0
    private var cranks: [Int: Double] = [:]                         // 손가락 → 마지막 각도
    private var push: (id: Int, y: Double, from: Double, moved: Bool)?
    private var out = 0.0, outV = 0.0, target = 0.0, lid = QaSpring(), popT = 9.0, idle = 0.0
    private var gaze: CGPoint?, gazeT = 9.0
    private var open = false, closing = false
    private var bag: [K] = [], friend = K.chick
    private let tints: [QaPaint] = [.sky, .sage, .plum, .coral]
    private var tint = 0

    private var bs: Double { pad ? 250 : wide ? H * 0.42 : min(u * 0.5, H * 0.3) }
    private var bx: Double { pad ? W / 2 - 16 : W * (wide ? 0.47 : 0.44) }
    private var by: Double { H * (pad ? 0.73 : wide ? 0.92 : 0.8) }
    private var floorY: Double { H * (pad ? 0.6 : wide ? 0.66 : 0.64) }
    private var top: Double { by - bs }
    private var crank: CGPoint { CGPoint(x: bx + bs * 0.62, y: by - bs * 0.5) }
    private var sl: Double { bs * (wide ? 0.3 : 0.5) }
    private var fk: Double { bs * (wide ? 0.27 : 0.33) }
    private var feet: Double { top + (1 - out) * bs * 0.78 - out * sl }

    private func nextFriend() {
        if bag.isEmpty { bag = [K.chick, .duck, .frog, .penguin, .owl, .sheep, .bear, .robot, .alien, .snowman, .turtle, .squirrel].shuffled().filter { $0 != friend } }
        friend = bag.removeLast()
        tune = (tune + Int.random(in: 1...2)) % tunes.count; pos = 0; tint = (tint + 1) % tints.count
    }

    func tick(_ date: Date, _ size: CGSize) {
        let fresh = W == 0
        W = size.width; H = size.height
        let dt = clock.step(date); sparks.tick(dt)
        if fresh { nextFriend() }
        if fresh, Qa.demo == 1 { pos = tunes[tune].count - 3 }               // (확인용) 가락이 거의 끝나 덜덜 떠는 상자
        if fresh, Qa.demo == 2 { open = true; target = 1; out = 0; outV = 7; popT = 0; Cheer.win(&sparks, bx, top - sl) }
        shakeT += dt; gazeT += dt; popT += dt; idle += dt
        let prog = open ? 0 : Double(pos) / Double(tunes[tune].count)
        lid.step(open ? 1 : prog > 0.6 && shakeT < 0.25 ? 0.06 : 0, dt, k: 260, d: 11)                 // 뚜껑: 열릴 땐 덜컹 넘쳤다 돌아오고, 끝이 가까우면 들썩인다
        if open {
            let held = push != nil
            outV += ((target - out) * (held ? 600 : 220) - outV * (held ? 40 : 7)) * dt; out += outV * dt
            if closing, out < 0.08 {                                     // 쏙 들어갔다: 뚜껑을 닫고 다음 친구를 준비한다
                open = false; closing = false; out = 0; outV = 0; push = nil
                S.thock(); S.knock(.wood, 0.6); Haptic.buzz(9); shakeT = 0; lid.v = -6
                nextFriend()
            }
        }
    }

    /// 손잡이가 한 칸 돌았다: 가락의 다음 음(열려 있을 땐 딸깍거리며 친구가 까딱인다)
    private func step() {
        shakeT = 0; idle = 0
        guard !open else { S.tick(Int.random(in: 0...4)); outV += 1.2; return }
        let n = tunes[tune][pos]
        S.pluck(PENTA[n] * 2, 0.5); S.glass(PENTA[n], 0.3); Haptic.buzz(4)
        sparks.add(5, bx + Double.random(in: -0.3...0.3) * bs, top - 8, vx: Double.random(in: -20...20), vy: -70, life: 1.2)
        pos += 1
        guard pos >= tunes[tune].count else { return }
        open = true; target = 1; out = 0; outV = 7; popT = 0          // 벌컥!
        S.boing(PENTA[4], 0.8); S.pop()
        Cheer.win(&sparks, bx, top - sl)
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        let T = clock.T, fy = floorY, c = tints[tint]
        // 줄무늬 벽지 방: 선반과 액자, 깃발 줄, 마루와 둥근 깔개
        Qa.wall(ctx, W, H, floorY: fy, hex: 0xfbeed6, pattern: 2, tint: 0xf7dcb4, strength: 0.55)
        Qa.wainscot(ctx, W, floorY: fy, height: min(100, H * 0.1), hex: 0xfbf3e4)
        Qa.planks(ctx, W, H, floorY: fy, hex: 0xddbb8c)
        let cheer = popT < 0.7 ? popT / 0.7 : 0
        if pad {
            Qa.bunting(ctx, CGPoint(x: -30, y: H * 0.04), CGPoint(x: W + 30, y: H * 0.05), sag: 64, n: 15, t: T)
            Qa.shelf(ctx, W * 0.19, H * 0.26, 260, items: [(.duck, -0.5, 32), (.penguin, 0.1, 34), (.gift, 0.62, 26)], t: T)
            Qa.picture(ctx, CGRect(x: W * 0.75, y: H * 0.17, width: 130, height: 110), kind: 2, tilt: 0.03); Qa.picture(ctx, CGRect(x: W * 0.75 + 150, y: H * 0.2, width: 90, height: 110), kind: 1, tilt: -0.04)
            Qa.wallClock(ctx, W * 0.19, H * 0.38, 40, t: T)
            Qa.basket(ctx, W * 0.09, fy + 34, 70, t: T, toys: [.ball, .robot]); Qa.plant(ctx, W * 0.93, fy + 30, 74, t: T, pot: 0xc9b6e6)
            Qa.books(ctx, W * 0.74, fy + 30, 56, [0x8fd0bc, 0xe8806a, 0x8fbfe6])
        } else if wide {
            Qa.bunting(ctx, CGPoint(x: -20, y: H * 0.06), CGPoint(x: W + 20, y: H * 0.07), sag: 22, n: 15, t: T)
            Qa.shelf(ctx, W * 0.17, H * 0.36, W * 0.22, items: [(.duck, -0.5, H * 0.065), (.penguin, 0.4, H * 0.07)], t: T)
            Qa.picture(ctx, CGRect(x: W * 0.76, y: H * 0.2, width: W * 0.1, height: H * 0.22), kind: 2, tilt: 0.03); Qa.picture(ctx, CGRect(x: W * 0.88, y: H * 0.24, width: W * 0.07, height: H * 0.2), kind: 1, tilt: -0.04)
            Qa.basket(ctx, W * 0.08, fy + 12, H * 0.11, t: T, toys: [.ball]); Qa.plant(ctx, W * 0.95, fy + 12, H * 0.14, t: T, pot: 0xc9b6e6)
        } else {
            Qa.bunting(ctx, CGPoint(x: -20, y: H * 0.045), CGPoint(x: W + 20, y: H * 0.055), sag: 34, n: 9, t: T)
            Qa.shelf(ctx, W * 0.2, H * 0.3, W * 0.3, items: [(.duck, -0.45, W * 0.07), (.gift, 0.5, W * 0.06)], t: T)
            Qa.picture(ctx, CGRect(x: W * 0.72, y: H * 0.17, width: W * 0.2, height: H * 0.09), kind: 2, tilt: 0.03)
            Qa.basket(ctx, W * 0.1, fy + 12, W * 0.1, t: T, toys: [.ball]); Qa.plant(ctx, W * 0.91, fy + 12, W * 0.13, t: T, pot: 0xc9b6e6)
        }
        Qa.rug(ctx, bx + bs * 0.08, by + bs * 0.04, pad ? 400 : wide ? W * 0.36 : W * 0.56, pad ? 110 : wide ? H * 0.1 : (H - fy) * 0.34, [0xc4b0e2, 0xf8ecd6, 0xdccdf0, 0xf8ecd6])
        if pad {                                                         // 구경꾼들: 친구가 튀어나오면 폴짝 놀란다
            ctx.thing(.bear, bx - bs * 1.25, by + 40, k: 66, t: T, a: cheer, flip: true); ctx.thing(.chick, bx + bs * 1.5, by + 50, k: 40, t: T, a: cheer)
        } else if !wide { ctx.thing(.bear, W * 0.14, H * 0.95, k: u * 0.1, t: T, a: cheer, flip: true) }
        let prog = open ? 0 : Double(pos) / Double(tunes[tune].count)
        let jit = sin(T * 38) * prog * 2.2 + Qa.jelly(shakeT, 0.3, 30) * 3
        Qa.contact(ctx, bx, by + 3, bs * 0.66, 0.26, flat: 0.12)
        var g = ctx
        g.translateBy(x: jit, y: -abs(jit) * 0.4)
        let sq = Qa.jelly(popT, 0.5, 20) * 0.06                              // 벌컥 열릴 때 상자가 움찔
        g.translateBy(x: bx, y: by); g.scaleBy(x: 1 - sq, y: 1 + sq); g.translateBy(x: -bx, y: -by)
        // 용수철과 친구(상자 앞판 뒤에서 올라온다)
        if out > 0.03 || lid.x > 0.05 {
            let f = feet, sway = sin(T * 5) * outV * 1.5 + sin(T * 2.2) * 2 * out
            var coil = Path()
            let y0 = top + bs * 0.8, n = 11
            coil.move(to: CGPoint(x: bx, y: y0))
            for j in 1...n { let e = Double(j) / Double(n); coil.addLine(to: CGPoint(x: bx + (j % 2 == 0 ? -1 : 1) * bs * 0.17 * (j == n ? 0 : 1) + sway * e, y: y0 + (f - y0) * e)) }
            let lw = max(5, bs * 0.04)
            g.stroke(coil, with: .color(Qa.col(0x7f8a94)), style: StrokeStyle(lineWidth: lw, lineCap: .round, lineJoin: .round))
            g.stroke(coil.offsetBy(dx: 0, dy: -lw * 0.22), with: .color(Qa.col(0xc4ccd4)), style: StrokeStyle(lineWidth: lw * 0.45, lineCap: .round, lineJoin: .round))
            let squash = clamp(1 - outV * 0.02, 0.8, 1.2)
            g.thing(friend, bx + sway, f, k: fk, t: T, a: shakeT < 0.5 ? shakeT / 0.5 : 0, sx: 2 - squash, sy: squash, shadow: false)
        }
        // 상자: 칠한 몸통, 크림 띠와 마름모, 별 메달, 나무 모서리와 발
        let x0 = bx - bs / 2
        for s in [-1.0, 1.0] { Qa.wood(g, Qa.rr(bx + s * bs * 0.36 - bs * 0.07, by - bs * 0.05, bs * 0.14, bs * 0.08, bs * 0.03), Qa.oak, grain: 0) }
        Qa.solid(g, Qa.rr(x0, top, bs, bs - bs * 0.02, bs * 0.07), c)
        g.fill(Path(CGRect(x: x0, y: top + bs * 0.7, width: bs, height: bs * 0.15)), with: .color(.cream))
        for j in 0..<6 { let dx = x0 + bs * (0.1 + Double(j) * 0.16), dy = top + bs * 0.775; g.fill(Qa.poly([(dx, dy - bs * 0.045), (dx + bs * 0.04, dy), (dx, dy + bs * 0.045), (dx - bs * 0.04, dy)]), with: .color(j % 2 == 0 ? QaPaint.coral.c : QaPaint.mustard.c)) }
        for s in [-1.0, 1.0] { Qa.wood(g, Qa.rr(bx + s * (bs / 2 - bs * 0.045) - bs * 0.045, top, bs * 0.09, bs - bs * 0.02, bs * 0.045), Qa.beech, vertical: true, seed: s < 0 ? 2 : 6, grain: 0.7) }
        let my = top + bs * 0.38, mr = bs * 0.23
        g.fill(ellipsePath(bx, my, mr, mr), with: .color(c.lo)); g.fill(ellipsePath(bx, my - mr * 0.05, mr * 0.9, mr * 0.9), with: .color(.cream))
        let spin = sin(T * 1.3) * 0.2 + prog * 3
        g.pen(bx, my, k: mr * 0.68).star(0, 0.08, 1, QaPaint.mustard.deep, spin); g.pen(bx, my, k: mr * 0.68).star(0, 0, 1, .mustard, spin)
        // 뚜껑: 왼쪽 위 경첩에서 열린다
        var lg = g
        lg.translateBy(x: x0, y: top); lg.rotate(by: .radians(-lid.x * 1.9))
        Qa.solid(lg, Qa.rr(-bs * 0.05, -bs * 0.11, bs * 1.1, bs * 0.13, bs * 0.05), .mustard)
        lg.fill(Qa.rr(bs * 0.02, -bs * 0.09, bs * 0.9, bs * 0.025, bs * 0.012), with: .color(.white.opacity(0.4)))
        g.fill(ellipsePath(x0, top, bs * 0.035, bs * 0.035), with: .color(Qa.col(Qa.walnut)))
        // 손잡이: 축, 팔, 돌리는 공. 가만히 있으면 돌리는 길이 은은하게 빛난다
        let cr = crank, arm = bs * 0.3
        let hint = open ? 0 : clamp((idle - 1.2) / 0.8, 0, 1) * (cranks.isEmpty ? 1 : 0)
        if hint > 0 {
            g.stroke(ellipsePath(cr.x, cr.y, arm, arm), with: .color(.white.opacity(0.22 * hint)), lineWidth: bs * 0.07)
            var tail = Path()
            let a0 = crankA + (T * 1.6).truncatingRemainder(dividingBy: TAU)
            tail.addArc(center: cr, radius: arm, startAngle: .radians(a0), endAngle: .radians(a0 + 1.1), clockwise: false)
            g.stroke(tail, with: .color(Color(hex: 0xfff2b0).opacity(0.7 * hint)), style: StrokeStyle(lineWidth: bs * 0.07, lineCap: .round))
        }
        var axle = Path(); axle.move(to: CGPoint(x: bx + bs / 2 - 2, y: cr.y)); axle.addLine(to: cr)
        g.stroke(axle, with: .color(Qa.col(Qa.walnut)), style: StrokeStyle(lineWidth: bs * 0.075, lineCap: .round))
        g.fill(ellipsePath(bx + bs / 2, cr.y, bs * 0.06, bs * 0.075), with: .color(Qa.col(Qa.oak)))
        let knob = CGPoint(x: cr.x + cos(crankA) * arm, y: cr.y + sin(crankA) * arm)
        var armP = Path(); armP.move(to: cr); armP.addLine(to: knob)
        g.stroke(armP, with: .color(Qa.col(Qa.mix(Qa.beech, 0x6a3f1c, 0.25))), style: StrokeStyle(lineWidth: bs * 0.1, lineCap: .round))
        g.stroke(armP, with: .color(Qa.col(Qa.beech)), style: StrokeStyle(lineWidth: bs * 0.07, lineCap: .round))
        let kr = max(18, bs * 0.125) * (cranks.isEmpty ? 1 + sin(T * 3) * 0.05 : 1.15)
        Qa.lifted(g, cranks.isEmpty ? 0.1 : 0.5) { l in Qa.ball(l, knob.x, knob.y, kr, .coral) }
        sparks.draw(ctx)
    }

    private func angle(_ p: CGPoint) -> Double { atan2(p.y - crank.y, p.x - crank.x) }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        if phase != .ended { gaze = p; gazeT = 0 }
        idle = 0
        switch phase {
        case .began:
            if open, !closing, push == nil, abs(p.x - bx) < max(48, fk * 1.4), p.y > feet - fk * 2.7, p.y < top {
                push = (id, p.y, out, false); outV -= 2.5                // 친구를 잡았다
                S.squish(0.7); Haptic.buzz(5)
            } else if p.x < bx + bs / 2 - 4, p.x > bx - bs / 2, p.y > top, p.y < by {
                shakeT = 0; S.knock(.wood, 0.7); Haptic.buzz(5)         // 상자를 똑똑
                if open { outV += 2 }
            } else {
                cranks[id] = angle(p); crankA = angle(p); step()
            }
        case .moved:
            if let h = push, h.id == id {
                let d = (p.y - h.y) / (sl + bs * 0.78)
                target = clamp(h.from - d, 0, 1.05)
                if abs(p.y - h.y) > 10 { push?.moved = true }
            } else if let last = cranks[id], hypot(p.x - crank.x, p.y - crank.y) > 14 {
                let a = angle(p)
                var d = a - last
                if d > .pi { d -= TAU } else if d < -.pi { d += TAU }
                cranks[id] = a; crankA = a; acc += abs(d)
                while acc >= 0.8 { acc -= 0.8; step() }
            }
        case .ended:
            cranks[id] = nil
            guard let h = push, h.id == id else { return }
            push = nil
            if target < 0.45 { closing = true; target = 0 }
            else {
                target = 1; S.boing(PENTA[h.moved ? 3 : 5], 0.6)
                if !h.moved { outV -= 3; sparks.hearts(bx, feet - fk * 2.2) }
            }
        }
    }
}

extension Play {
    static let jack = Play(id: "jack", name: "깜짝 상자", hint: "손잡이를 빙글빙글 돌려요.", make: { Qa.toy(JackPlay()) }) { g, t in
        // 손잡이가 돌다가 뚜껑이 벌컥, 병아리가 용수철 타고 통통
        let cyc = (t * 0.45).truncatingRemainder(dividingBy: 1), up = cyc < 0.3 ? 0 : Qa.back((cyc - 0.3) / 0.18) * (cyc > 0.9 ? (1 - cyc) * 10 : 1)
        if up > 0.05 {
            var coil = Path(); coil.move(to: CGPoint(x: 44, y: 70))
            for j in 1...6 { coil.addLine(to: CGPoint(x: 44 + (j % 2 == 0 ? -5.0 : 5) * (j == 6 ? 0 : 1), y: 70 - Double(j) / 6 * (16 + up * 12))) }
            g.stroke(coil, with: .color(Qa.col(0x8a949c)), style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
            g.thing(.chick, 44, 54 - up * 12 + sin(t * 6) * up, k: 13, t: t, shadow: false)
        }
        Qa.solid(g, Qa.rr(22, 50, 44, 37, 4), .sky)
        g.fill(Path(CGRect(x: 22, y: 73, width: 44, height: 6)), with: .color(.cream))
        g.fill(ellipsePath(44, 62, 8, 8), with: .color(.cream)); Pen(g: g, k: 6).star(44.0 / 6, 62.0 / 6, 1, .mustard, t)
        var lid = g
        lid.translateBy(x: 22, y: 50); lid.rotate(by: .radians(-min(1, up) * 1.8))
        Qa.solid(lid, Qa.rr(-2, -5, 48, 6, 3), .mustard)
        let a = cyc < 0.3 ? t * 7 : 0.6, kx = 74 + cos(a) * 8, ky = 68 + sin(a) * 8
        g.stroke(Path { p in p.move(to: CGPoint(x: 66, y: 68)); p.addLine(to: CGPoint(x: 74, y: 68)); p.addLine(to: CGPoint(x: kx, y: ky)) }, with: .color(Qa.col(Qa.walnut)), style: StrokeStyle(lineWidth: 3.5, lineCap: .round, lineJoin: .round))
        Qa.ball(g, kx, ky, 5.5, .coral)
    }
}
