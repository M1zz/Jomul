import SwiftUI

/// 깜짝 상자 — 옆에 손잡이가 달린 상자. 손가락으로 손잡이 둘레를 빙글빙글 돌리면 돌린 만큼 가락이 한 음씩 나온다
/// (빨리 돌리면 빠른 노래). 가락이 끝나면 뚜껑이 벌컥 열리며 용수철 달린 친구가 튀어나온다(매번 다른 친구).
/// 친구를 아래로 꾹 누르면 뚜껑이 닫히고 새 가락이 시작된다.
final class JackPlay: ToyModel {
    private var clock = Clock(), sparks = Sparks()
    private var W = 0.0, H = 0.0
    private var u: Double { min(W, H) }
    private let tunes = [[0, 2, 4, 5, 4, 2, 4, 7, 5, 4, 2, 1, 0, 2, 4, 5, 7, 9],
                         [4, 4, 5, 7, 5, 4, 2, 0, 2, 4, 2, 1, 0, 2, 4, 7],
                         [7, 5, 4, 2, 4, 5, 7, 9, 7, 5, 4, 2, 0, 1, 2, 4, 5, 7]]
    private var tune = 0, pos = 0
    private var acc = 0.0, crankA = -0.6, shakeT = 9.0
    private var cranks: [Int: Double] = [:]                         // 손가락 → 마지막 각도
    private var push: (id: Int, y: Double, from: Double, moved: Bool)?
    private var out = 0.0, outV = 0.0, target = 0.0, lid = 0.0
    private var open = false, closing = false
    private var bag: [K] = [], friend = K.chick
    private let tints: [Color] = [.sky, .sage, .plum, .coral]
    private var tint = 0

    private var bs: Double { min(u * 0.42, H * 0.36) }
    private var bx: Double { W * 0.42 }
    private var by: Double { H * 0.86 }
    private var top: Double { by - bs }
    private var crank: CGPoint { CGPoint(x: bx + bs * 0.6, y: by - bs * 0.5) }
    private var sl: Double { bs * 0.45 }
    private var fk: Double { bs * 0.28 }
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
        shakeT += dt
        lid += ((open ? 1 : 0) - lid) * min(1, dt * 14)
        if open {
            let held = push != nil
            outV += ((target - out) * (held ? 600 : 220) - outV * (held ? 40 : 7)) * dt; out += outV * dt
            if closing, out < 0.08 {                                     // 쏙 들어갔다: 뚜껑을 닫고 다음 친구를 준비한다
                open = false; closing = false; out = 0; outV = 0; push = nil
                S.thock(); S.knock(.wood, 0.6); Haptic.buzz(9); shakeT = 0
                nextFriend()
            }
        }
    }

    /// 손잡이가 한 칸 돌았다: 가락의 다음 음(열려 있을 땐 딸깍거리며 친구가 까딱인다)
    private func step() {
        shakeT = 0
        guard !open else { S.tick(Int.random(in: 0...4)); outV += 1.2; return }
        let n = tunes[tune][pos]
        S.pluck(PENTA[n] * 2, 0.5); S.glass(PENTA[n], 0.3); Haptic.buzz(4)
        sparks.add(5, bx + Double.random(in: -0.3...0.3) * bs, top - 8, vx: Double.random(in: -20...20), vy: -70, life: 1.2)
        pos += 1
        guard pos >= tunes[tune].count else { return }
        open = true; target = 1; out = 0; outV = 7                    // 벌컥!
        S.boing(PENTA[4], 0.8); S.pop()
        Cheer.win(&sparks, bx, top - sl)
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        Backdrops.room(ctx, W, H, wall: 0xfbefd9, floor: 0xd9c2e6, floorY: 0.74)
        Backdrops.shadow(ctx, bx, by + 3, bs * 0.66)
        let prog = open ? 0 : Double(pos) / Double(tunes[tune].count)
        let jit = sin(clock.T * 38) * prog * 2.2 + (shakeT < 0.2 ? sin(shakeT / 0.2 * .pi) * 3 : 0)
        var g = ctx
        g.translateBy(x: jit, y: -abs(jit) * 0.4)
        // 용수철과 친구(상자 앞판 뒤에서 올라온다)
        if out > 0.03 || lid > 0.05 {
            let f = feet, sway = sin(clock.T * 5) * outV * 1.5 + sin(clock.T * 2.2) * 2 * out
            var coil = Path()
            let y0 = top + bs * 0.8, n = 9
            coil.move(to: CGPoint(x: bx, y: y0))
            for j in 1...n { let e = Double(j) / Double(n); coil.addLine(to: CGPoint(x: bx + (j % 2 == 0 ? -1 : 1) * bs * 0.16 * (j == n ? 0 : 1) + sway * e, y: y0 + (f - y0) * e)) }
            g.stroke(coil, with: .color(Color(hex: 0x9aa3ab)), style: StrokeStyle(lineWidth: max(4, bs * 0.035), lineCap: .round, lineJoin: .round))
            let squash = clamp(1 - outV * 0.02, 0.8, 1.2)
            g.thing(friend, bx + sway, f, k: fk, t: clock.T, a: shakeT < 0.5 ? shakeT / 0.5 : 0, sx: 2 - squash, sy: squash, shadow: false)
        }
        // 상자
        let box = CGRect(x: bx - bs / 2, y: top, width: bs, height: bs), c = tints[tint]
        g.volume(box) { l in
            l.fill(Path(roundedRect: box, cornerRadius: bs * 0.08), with: .color(c))
            l.fill(Path(CGRect(x: bx - bs / 2, y: top + bs * 0.62, width: bs, height: bs * 0.14)), with: .color(.cream))
            l.fill(Path(CGRect(x: bx - bs / 2, y: top + bs * 0.12, width: bs, height: bs * 0.06)), with: .color(.white.opacity(0.25)))
        }
        g.pen(bx, top + bs * 0.38, k: bs * 0.17).star(0, 0, 1, .mustard, sin(clock.T * 1.3) * 0.2 + prog * 3)
        // 뚜껑: 왼쪽 위 경첩에서 열린다
        var lg = g
        lg.translateBy(x: bx - bs / 2, y: top); lg.rotate(by: .radians(-lid * 1.9))
        let lr = CGRect(x: -bs * 0.04, y: -bs * 0.1, width: bs * 1.08, height: bs * 0.12)
        lg.volume(lr) { l in l.fill(Path(roundedRect: lr, cornerRadius: bs * 0.05), with: .color(.mustard)) }
        // 손잡이: 축, 팔, 돌리는 공. 둘레에 돌리는 길을 옅게 보여 준다
        let cr = crank, arm = bs * 0.3
        g.stroke(ellipsePath(cr.x, cr.y, arm, arm), with: .color(.white.opacity(0.55)), style: StrokeStyle(lineWidth: 5, lineCap: .round, dash: [2, 12], dashPhase: -crankA * arm))
        var axle = Path(); axle.move(to: CGPoint(x: bx + bs / 2 - 2, y: cr.y)); axle.addLine(to: cr)
        g.stroke(axle, with: .color(.walnut), style: StrokeStyle(lineWidth: bs * 0.07, lineCap: .round))
        let knob = CGPoint(x: cr.x + cos(crankA) * arm, y: cr.y + sin(crankA) * arm)
        var armP = Path(); armP.move(to: cr); armP.addLine(to: knob)
        g.stroke(armP, with: .color(.beech), style: StrokeStyle(lineWidth: bs * 0.08, lineCap: .round))
        let kr = max(15, bs * 0.11) * (cranks.isEmpty ? 1 + sin(clock.T * 3) * 0.06 : 1.15)
        g.volume(CGRect(x: knob.x - kr, y: knob.y - kr, width: kr * 2, height: kr * 2)) { l in
            l.fill(ellipsePath(knob.x, knob.y, kr, kr), with: .color(.coral))
            l.fill(ellipsePath(knob.x - kr * 0.3, knob.y - kr * 0.36, kr * 0.3, kr * 0.17, -0.5), with: .color(.white.opacity(0.4)))
        }
        sparks.draw(ctx)
    }

    private func angle(_ p: CGPoint) -> Double { atan2(p.y - crank.y, p.x - crank.x) }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        switch phase {
        case .began:
            if open, !closing, push == nil, abs(p.x - bx) < max(44, fk * 1.4), p.y > feet - fk * 2.6, p.y < top {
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
    static let jack = Play(id: "jack", name: "깜짝 상자", hint: "손잡이를 빙글빙글 돌려요.", make: { JackPlay() }) { g, t in
        let up = abs(sin(t * 1.5)) * 14
        g.thing(.chick, 44, 54 - up, k: 14, t: t, shadow: false)
        let d = g.pen(44, 86, k: 20)
        d.l([(0, -1.5), (0.25, -1.7 - up / 40), (-0.25, -1.9 - up / 30), (0, -2.1 - up / 20)], Color(hex: 0x9aa3ab), 0.1)
        d.r(-1.1, -1.9, 2.2, 1.9, 0.18, .sky); d.r(-1.1, -0.8, 2.2, 0.3, 0, .cream)
        d.l([(1.1, -1.0), (1.6, -1.0), (1.6 + cos(t * 3) * 0.4, -1.0 + sin(t * 3) * 0.4)], .walnut, 0.14)
        d.e(1.6 + cos(t * 3) * 0.4, -1.0 + sin(t * 3) * 0.4, 0.22, 0.22, .coral)
    }
}
