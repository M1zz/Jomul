import SwiftUI

/// 팬케이크 요리(소꿉 부엌): 화덕 손잡이를 빙글 돌리면 불꽃이 커진다. 반죽 주전자를 팬 위에서 들고 있으면 반죽이 흘러 둥글게 퍼지고 보글보글,
/// 가장자리가 노릇해지면 팬에서 위로 휙 튕겨 뒤집는다(늘 받아진다. 가끔 고양이 머리 위에 철퍼덕 앉아 웃음이 난다).
/// 다 익은 것을 한 번 더 튕기면 접시에 쌓인다. 버터·시럽·열매를 올리고 친구를 누르면 냠냠 먹는다. 태우는 일도 틀리는 일도 없다.
final class PancakePlay: ToyModel {
    private struct Cake { var size = 0.0, a = 0.0, b = 0.0, flipped = false, hop = N1Spring() }
    private struct Stacked { var butter = 0.0, syrup = 0.0, berries = false, land = N1Spring() }
    private struct Fly { var kind: Int; var a: CGPoint, b: CGPoint; var t = 0.0; var cake = Cake() }     // 0 뒤집혀 팬으로, 1 고양이 머리로, 2 머리에서 팬으로, 3 접시로, 4 입으로, 5 버터, 6 열매
    private struct Tool { var pos = CGPoint.zero; var finger: Int?; var p = CGPoint.zero, start = CGPoint.zero; var moved = false; var auto = 0.0; var rot = N1Spring() }

    private var clock = Clock(), sparks = Sparks()
    private var W = 0.0, H = 0.0, started = false
    private var knob = 0.0, knobTo: Double?, knobDrag: (id: Int, ang: Double, turned: Double)?, click = 0.0
    private var cake: Cake?, flies: [Fly] = [], onCat = -1.0, catCake = Cake(), toss = N1Spring()
    private var panTouch: (id: Int, start: CGPoint, t: Double)?
    private var stack: [Stacked] = [], tools = [Tool(), Tool()]                          // 0 반죽 주전자, 1 시럽
    private var drags: [Int: (kind: Int, p: CGPoint, start: CGPoint)] = [:]              // 5 버터, 6 열매
    private var sizzle = 0.0, pop = 0.0, pourTick = 0.0, flips = 0
    private var friend = N1Friend(0), cat = N1Friend(2), phase = 0, phaseT = 0.0, wish = (n: 2, top: 0), biteT = 0.0, hintT = 0.0, served = 0

    // MARK: 자리
    private var u: Double { N1.unit(W, H) }
    private var tall: Bool { H > W || H > 700 }
    private var pad: Bool { N1.pad(W, H) }
    private var sw: Double { min(W, 640) }
    private var counterY: Double { H * (tall ? 0.36 : 0.4) }
    private var k: Double { min(u * 0.15, (counterY - H * 0.11) / 2.5, 84) }
    private var PR: Double { tall ? min(u * 0.24, sw * 0.26, 125) : min(u * 0.24, (H - counterY - 30) / 2 - 4) }
    private var pan: CGPoint { tall ? CGPoint(x: W / 2 - sw * 0.14, y: counterY + (H - counterY) * (pad ? 0.42 : 0.5) - toss.x * 14) : CGPoint(x: W * 0.27, y: counterY + (H - counterY) * 0.5 + 4 - toss.x * 14) }
    private var knobAt: CGPoint { tall ? CGPoint(x: pan.x + PR * 0.5, y: pan.y + toss.x * 14 + PR + 56) : CGPoint(x: pan.x + PR + 62, y: H - 62) }
    private var catSeat: CGPoint { CGPoint(x: tall ? W / 2 - sw * 0.3 : W * 0.1, y: counterY) }
    private var seat: CGPoint { CGPoint(x: tall ? W / 2 + sw * 0.22 : W * 0.6, y: counterY) }
    private var slide: Double {
        if phase == 0 { return (1 - N1.back(phaseT / 0.7)) * (W - seat.x + k * 2.2) }
        if phase == 3 { return N1.ease((phaseT - 0.5) / 0.7) * (W - seat.x + k * 2.2) }
        return 0
    }
    private var face: CGPoint { CGPoint(x: seat.x + slide, y: counterY - k * 1.42) }
    private var catHead: CGPoint { CGPoint(x: catSeat.x, y: counterY - k * 2.05) }
    private var plateR: Double { min(u * 0.16, 84) }
    private var plate: CGPoint { CGPoint(x: seat.x, y: counterY + plateR * 0.5 + (tall ? 34 : 26)) }
    private func layer(_ i: Int) -> CGPoint { CGPoint(x: plate.x, y: plate.y - 8 - Double(i) * plateR * 0.2) }
    /// 0 반죽 주전자, 1 시럽, 5 버터, 6 열매
    private func home(_ i: Int) -> CGPoint {
        let n: Double = i == 5 ? 1 : (i == 1 ? 2 : (i == 6 ? 3 : 0))
        if tall { let y0: Double = plate.y + plateR * 0.5 + 66, y1: Double = H - 52 - (pad ? H * 0.1 : 0); let y: Double = y0 + (y1 - y0) * n / 3; return CGPoint(x: W / 2 + sw * 0.31, y: y) }
        let x0: Double = max(knobAt.x + 90, W * 0.56), x1: Double = W - 50
        let x: Double = x0 + (x1 - x0) * n / 3
        return CGPoint(x: x, y: H - 56)
    }
    private var cell: Double { clamp(u * 0.2, 66, 96) }
    private var cakeR: Double { PR * 0.74 }
    private var ready: Bool { (cake?.size ?? 0) >= 0.5 && (cake?.a ?? 0) >= 1 && !(cake?.flipped ?? true) }
    private var done: Bool { (cake?.flipped ?? false) && (cake?.b ?? 0) >= 1 }

    // MARK: 흐름
    private func newFriend() {
        var kd = Int.random(in: 0...6); if kd == friend.kind || kd == 2 { kd = [0, 1, 3, 4, 5, 6].filter { $0 != friend.kind }.randomElement() ?? 1 }
        friend = N1Friend(kd); phase = 0; phaseT = 0; wish = (served < 2 ? Int.random(in: 1...2) : Int.random(in: 1...3), Int.random(in: 0...2)); hintT = 0
    }
    func tick(_ date: Date, _ size: CGSize) {
        W = size.width; H = size.height
        if !started {
            started = true; newFriend(); tools[0].pos = home(0); tools[1].pos = home(1)
            if N1.demo > 0 {
                knob = 0.8; phase = 1; phaseT = 2; stack = [Stacked(), Stacked()]; stack[1].butter = 1; stack[1].syrup = 0.8; stack[1].berries = true
                cake = Cake(size: 1, a: 0.7)
                if N1.demo == 2 { cake = nil; var c = Cake(size: 1, a: 1); c.flipped = true; flies.append(Fly(kind: 0, a: pan, b: pan, t: 0.45, cake: c)); toss.x = 0.6 }
                if N1.demo == 3 { cake = nil; catCake = Cake(size: 1, a: 1); catCake.flipped = true; onCat = 0.4 }
                if N1.demo == 4 { cake = Cake(size: 0.4); tools[0].finger = -1; tools[0].p = CGPoint(x: pan.x + cell * 0.7, y: pan.y - 10); tools[0].moved = true }
            }
        }
        let dt = clock.step(date), T = clock.T
        sparks.tick(dt); friend.tick(dt); cat.tick(dt); phaseT += dt; toss.step(dt, k: 200, d: 12); hintT += dt
        for i in stack.indices { stack[i].land.step(dt, k: 300, d: 11); if stack[i].butter > 0 { stack[i].butter += dt } }
        if let to = knobTo { knob += (to - knob) * min(1, dt * 8); if abs(to - knob) < 0.01 { knob = to; knobTo = nil } }
        if phase == 0, phaseT > 0.7 { phase = 1; phaseT = 0; N1.voice(friend.kind); friend.hop.kick(-2) }
        if phase == 3, phaseT > 1.3 { newFriend() }
        // 굽기
        if var c = cake {
            c.hop.step(dt, k: 260, d: 9)
            if c.size >= 0.3, knob > 0.04 {
                if !c.flipped { let was = c.a; c.a = min(1, c.a + dt * knob / 3.2); if was < 1, c.a >= 1 { c.hop.kick(3); N1.tune([(5, 0), (8, 0.1)], v: 0.4); Haptic.buzz(7) } }
                else { let was = c.b; c.b = min(1, c.b + dt * knob / 2.0); if was < 1, c.b >= 1 { c.hop.kick(3); N1.tune([(4, 0), (6, 0.1), (9, 0.2)], v: 0.4); Haptic.buzz(7) } }
                sizzle -= dt; pop -= dt
                if sizzle <= 0 { sizzle = 0.33; S.cymbal(0.02 + knob * 0.03) }
                if pop <= 0, !c.flipped, c.a < 1 { pop = Double.random(in: 0.25...0.5) / max(0.3, knob); S.drop(PENTA[Int.random(in: 4...8)], 0.1) }
                if ready || done, Int(T * 0.7) != Int((T - dt) * 0.7) { c.hop.kick(2) }
            }
            cake = c
        }
        // 날아가는 것들
        for i in flies.indices { flies[i].t += dt * (flies[i].kind <= 3 ? 1.35 : 3) }
        for f in flies where f.t >= 1 { land(f) }
        flies.removeAll { $0.t >= 1 }
        if onCat >= 0 {
            onCat += dt; cat.lookTo = CGPoint(x: 0, y: -1); cat.lookHold = 0.2
            if onCat > 1.5 { onCat = -1; cat.cheer(1); S.mew(); flies.append(Fly(kind: 2, a: catHead, b: pan, cake: catCake)); S.boing(PENTA[4], 0.5) }
        }
        toolsTick(dt)
        // 친구가 먹는다
        if phase == 2 {
            biteT -= dt
            if biteT <= 0 {
                if !stack.isEmpty {
                    biteT = 0.5; stack.removeLast(); flies.append(Fly(kind: 4, a: layer(stack.count), b: CGPoint(x: face.x, y: face.y + k * 0.25))); friend.openTo = 0.9; S.pop()
                } else if !flies.contains(where: { $0.kind == 4 }) {
                    phase = 3; phaseT = 0; served += 1; friend.cheer(1.2); N1.voice(friend.kind); cat.cheer(0.6)
                    Cheer.win(&sparks, face.x, face.y - k)
                }
            }
        } else if phase == 1 {
            if let t = tools.first(where: { $0.finger != nil }) { friend.watch(t.pos, from: face); cat.watch(t.pos, from: catHead) }
            else if let f = flies.first(where: { $0.kind <= 3 }) { let p = flyAt(f).p; friend.watch(p, from: face, hold: 0.2); cat.watch(p, from: catHead, hold: 0.2) }
            if hintT > 8, !stack.isEmpty { hintT = 0; friend.openTo = 0.7; friend.hop.kick(-1.5); S.glass(PENTA[6], 0.25) } else if hintT > 0.9, hintT < 2 { friend.openTo = 0 }
        }
    }
    private func toolsTick(_ dt: Double) {
        for i in 0..<2 {
            var t = tools[i]
            let target = i == 0 ? CGPoint(x: pan.x + cell * 0.72, y: pan.y - PR * 0.55) : CGPoint(x: layer(stack.count).x + cell * 0.6, y: layer(stack.count).y - cell * 0.95)
            var to = home(i)
            if t.finger != nil { to = CGPoint(x: t.p.x, y: t.p.y - cell * 0.45) } else if t.auto > 0 { t.auto -= dt; to = target }
            let f = min(1, dt * (t.finger != nil ? 22 : 9))
            t.pos.x += (to.x - t.pos.x) * f; t.pos.y += (to.y - t.pos.y) * f
            let active = (t.finger != nil && t.moved) || t.auto > 0
            var on = false
            if i == 0 { on = active && hypot(t.pos.x - cell * 0.6 - pan.x, t.pos.y - pan.y) < PR * 1.25 && (cake?.size ?? 0) < 1 && !(cake?.flipped ?? false) && (cake?.a ?? 0) < 0.5 && !flies.contains { $0.kind <= 2 } && onCat < 0 }
            else { on = active && !stack.isEmpty && abs(t.pos.x - cell * 0.6 - plate.x) < plateR * 1.2 && t.pos.y < plate.y && t.pos.y > plate.y - plateR * 3.2 && phase < 2 }
            t.rot.to = on ? 1.9 : 0; t.rot.step(dt, k: 120, d: 12)
            if on, t.rot.x > 1.2 {
                pourTick -= dt
                if i == 0 {                                                  // 반죽이 흘러 퍼진다
                    var c = cake ?? Cake(); c.size = min(1, c.size + dt * 0.62); cake = c
                    if pourTick <= 0 { pourTick = 0.11; S.squish(0.16 + Double.random(in: 0...0.08)); S.drop(180 + c.size * 120, 0.12); Haptic.buzz(2) }
                    if c.size >= 1 { t.auto = min(t.auto, 0.01) }
                } else {
                    let n = stack.count - 1; stack[n].syrup = min(1, stack[n].syrup + dt * 0.5)
                    if pourTick <= 0 { pourTick = 0.13; S.squish(0.2 + Double.random(in: 0...0.08)); Haptic.buzz(2) }
                }
            }
            tools[i] = t
        }
    }
    private func flyAt(_ f: Fly) -> (p: CGPoint, flip: Double, scale: Double) {
        let e = f.t, high = f.kind <= 2 ? min(PR * 2.6, f.a.y - H * 0.16) : (f.kind == 3 ? PR * 1.3 : 30)
        let x = f.a.x + (f.b.x - f.a.x) * N1.ease(e), y = f.a.y + (f.b.y - f.a.y) * e - sin(e * .pi) * high
        return (CGPoint(x: x, y: y), f.kind <= 3 ? e * .pi * (f.kind == 0 ? 3 : 2) : 0, 1 + sin(e * .pi) * (f.kind <= 3 ? 0.22 : 0))
    }
    private func land(_ f: Fly) {
        switch f.kind {
        case 0, 2:
            var c = f.cake; c.hop.x = 0; c.hop.kick(5); cake = c; toss.kick(-3)
            S.squish(0.6); S.thock(); S.cymbal(0.12); Haptic.buzz(10)
            for j in 0..<6 { sparks.add(3, pan.x + Double(j - 3) * 12, pan.y, vx: Double(j - 3) * 40 + 20, vy: -150, life: 0.4, c: N1.c(0xfbeab8), size: 0.7) }
            if f.kind == 0 { friend.hop.kick(-2); friend.joy = 0.7; World.shared.add(2) }
        case 1:
            onCat = 0; catCake = f.cake; cat.hop.kick(3); cat.sad = 0; S.squish(0.7); S.boing(PENTA[2], 0.5); Haptic.buzz(10)
            friend.cheer(0.9); N1.voice(friend.kind)
        case 3:
            var s = Stacked(); s.land.x = 1; stack.append(s)
            S.squish(0.5); S.wood(PENTA[stack.count + 1], 0.5); S.drop(PENTA[stack.count], 0.4); Haptic.buzz(9)
            friend.hop.kick(-2.2); friend.joy = 0.8; hintT = 2; World.shared.add(3)
        case 4:
            friend.munch(0.9); friend.hop.kick(-1.5); S.crunch(0.6); Haptic.buzz(6)
            for j in 0..<4 { sparks.add(3, face.x + Double(j - 2) * 8, face.y + k * 0.3, vx: Double(j - 2) * 40, vy: -70, life: 0.5, c: N1.c(0xe0a050), size: 0.7) }
        case 5: if !stack.isEmpty { stack[stack.count - 1].butter = 0.01; stack[stack.count - 1].land.kick(2); S.squish(0.4); S.pop(); Haptic.buzz(6) }
        default: if !stack.isEmpty { stack[stack.count - 1].berries = true; stack[stack.count - 1].land.kick(2); S.pop(); S.glass(PENTA[8], 0.4); Haptic.buzz(6) }
        }
    }
    /// 팬을 위로 휙
    private func flick() {
        guard let c = cake, c.size >= 0.3, !flies.contains(where: { $0.kind <= 3 }) else { toss.kick(3); S.boing(PENTA[1], 0.3); return }
        toss.kick(7); Haptic.buzz(9)
        if done {
            guard stack.count < 4 else { cake?.hop.kick(4); S.boing(PENTA[1], 0.35); friend.openTo = 0.7; hintT = 0; return }
            cake = nil; flies.append(Fly(kind: 3, a: pan, b: layer(stack.count), cake: c)); S.boing(PENTA[5], 0.5); S.cymbal(0.06)
        } else if ready {
            cake = nil; flips += 1
            var n = c; n.flipped = true
            flies.append(Fly(kind: flips % 4 == 2 ? 1 : 0, a: pan, b: flips % 4 == 2 ? CGPoint(x: catHead.x, y: catHead.y - k * 0.1) : pan, cake: n))
            S.boing(PENTA[3], 0.6); S.cymbal(0.08)
        } else { cake?.hop.kick(4); S.squish(0.4); S.boing(PENTA[2], 0.3); if knob < 0.05 { hintT = 0 } }   // 아직: 말캉 흔들리기만
    }

    // MARK: 그리기
    func draw(_ ctx: GraphicsContext) {
        guard W > 0, started else { return }
        let T = clock.T, cy = counterY, k = k, PR = PR
        N1.room(ctx, W, H, floorY: cy + 30, wall: 0xfdf3dc, tint: 0xf8e4b8, floor: 0xd9c2a0, pattern: 3, plank: false)
        let wx = tall ? W / 2 - 70 - (pad ? 0 : 6) : W * 0.3
        N1.window(ctx, CGRect(x: wx, y: max(H * 0.1, cy - k * 2.9), width: min(140, u * 0.34), height: min(120, u * 0.3)), sky: (0xfbe3b0, 0xfdf3e0), t: T)
        if pad { N1.shelf(ctx, W / 2 + 150, cy - k * 2.9, 220); for (i, c) in [Color.coral, .sage, .mustard].enumerated() { N1.rr(ctx, W / 2 + 180 + Double(i) * 60, cy - k * 2.9 - 50, 40, 50, 10, c.opacity(0.85)) }; N1.plant(ctx, W / 2 - 330, cy, k: 60, t: T) }
        cat.draw(ctx, catSeat.x, cy, k: k * 0.92, t: T)
        if onCat >= 0 { pancake(ctx, CGPoint(x: catHead.x, y: catHead.y + cat.hop.x * k * 0.1), cakeR * 0.8, catCake, flip: 0, squashY: 0.34) }
        if phase == 1, !stack.isEmpty, hintT > 6 { N1.glow(ctx, face.x, face.y, k * 1.3, t: T, col: .white) }
        friend.draw(ctx, seat.x + slide, cy, k: k, t: T)
        N1.fill(ctx, CGRect(x: -BLEED, y: cy, width: W + BLEED * 2, height: H - cy + BLEED), N1.c(0xead8b6))
        N1.fill(ctx, CGRect(x: -BLEED, y: cy, width: W + BLEED * 2, height: 8), N1.c(0xf7ead0)); N1.fill(ctx, CGRect(x: -BLEED, y: cy + 8, width: W + BLEED * 2, height: 5), .black.opacity(0.06))
        if phase == 1 { bubble(ctx) }
        stove(ctx)
        // 접시와 쌓인 팬케이크
        N1.plate(ctx, plate.x, plate.y + 4, plateR * 1.15, col: N1.c(0xbfe3ee))
        for (i, s) in stack.enumerated() { stacked(ctx, layer(i), s, top: i == stack.count - 1) }
        // 버터 접시, 열매 그릇
        let bh = home(5), eh = home(6), c = cell
        N1.plate(ctx, bh.x, bh.y + c * 0.2, c * 0.52, col: .white)
        if !drags.values.contains(where: { $0.kind == 5 }) { butter(ctx, bh.x, bh.y + c * 0.06, c * 0.2, 0) }
        var bg = ctx; bg.translateBy(x: eh.x, y: eh.y)
        bg.volume(CGRect(x: -c / 2, y: -c / 2, width: c, height: c)) { l in
            let d = Pen(g: l, k: c)
            d.e(0, 0.18, 0.46, 0.26, N1.c(0xd98a66)); d.e(0, 0.06, 0.46, 0.22, N1.c(0xeaa57f)); d.e(0, 0.05, 0.38, 0.16, N1.c(0xd98a66))
            for (i, q) in [(-0.2, 0.02), (0.02, -0.04), (0.22, 0.03), (-0.08, 0.1), (0.12, 0.11)].enumerated() { self.berry(l, q.0 * c, q.1 * c, c * 0.085, i) }
        }
        // 날아가는 것, 든 것
        for f in flies {
            let a = flyAt(f)
            switch f.kind {
            case 5: butter(ctx, a.p.x, a.p.y, c * 0.2, f.t * 3)
            case 6: for j in 0..<3 { berry(ctx, a.p.x + Double(j - 1) * 12, a.p.y - Double(j % 2) * 8, c * 0.1, j) }
            case 4: pancake(ctx, a.p, plateR * (1 - f.t * 0.4), Cake(size: 1, a: 1, b: 1, flipped: true), flip: 0, squashY: 0.3)
            default: N1.shadow(ctx, a.p.x, f.a.y + (f.b.y - f.a.y) * f.t + PR * 0.2, cakeR * 0.7, 0.08); pancake(ctx, a.p, cakeR * a.scale, f.cake, flip: a.flip, squashY: f.kind == 3 ? 1 - f.t * 0.66 : 1)
            }
        }
        jug(ctx, tools[0]); syrup(ctx, tools[1])
        for d in drags.values { N1.shadow(ctx, d.p.x, d.p.y + 8, c * 0.24, 0.08); if d.kind == 5 { butter(ctx, d.p.x, d.p.y - c * 0.5, c * 0.24, 0.2) } else { for j in 0..<3 { berry(ctx, d.p.x + Double(j - 1) * 13, d.p.y - c * 0.5 - Double(j % 2) * 9, c * 0.11, j) } } }
        sparks.draw(ctx)
    }
    private func bubble(_ ctx: GraphicsContext) {
        let br = k * 0.66, sc = N1.pop(phaseT - 0.1, 0.3), T = clock.T
        guard sc > 0.02 else { return }
        let c = tall ? CGPoint(x: min(W - br - 6, face.x + k * 0.35), y: max(H * 0.095 + br, face.y - k * 1.0 - br)) : CGPoint(x: face.x + k * 1.2 + br, y: face.y - k * 0.1)
        var g = ctx; g.translateBy(x: c.x, y: c.y); g.scaleBy(x: sc, y: sc); g.translateBy(x: -c.x, y: -c.y)
        N1.bubble(g, c.x, c.y, br, tail: face, t: T)
        let r = br * 0.5, by = c.y + br * 0.4 + sin(T * 2) * 2
        g.fill(ellipsePath(c.x, by + 3, r * 1.25, r * 0.3), with: .color(N1.c(0xbfe3ee)))
        for i in 0..<wish.n {
            var s = Stacked(); if i == wish.n - 1 { s.butter = wish.top == 0 ? 1 : 0; s.syrup = wish.top == 1 ? 0.9 : 0; s.berries = wish.top == 2 }
            var q = g; q.translateBy(x: c.x, y: by - 3 - Double(i) * r * 0.36); q.scaleBy(x: r / plateR, y: r / plateR); stacked(q, .zero, s, top: true)
        }
    }
    private func stove(_ ctx: GraphicsContext) {
        let PR = PR, p = pan, base = CGPoint(x: p.x, y: p.y + toss.x * 14), T = clock.T, kn = knobAt
        let body = tall ? CGRect(x: base.x - PR - 34, y: base.y - PR - 30, width: PR * 2 + 68, height: PR * 2 + 128) : CGRect(x: base.x - PR - 30, y: max(counterY + 12, base.y - PR - 22), width: PR * 2 + 150, height: min(H - counterY - 20, PR * 2 + 44))
        N1.shadow(ctx, body.midX, body.maxY + 6, body.width * 0.5, 0.1)
        var sg = ctx; sg.addFilter(.shadow(color: .black.opacity(0.12), radius: 1, x: 0, y: 2))
        sg.drawLayer { l in
            l.fill(Path(roundedRect: body.offsetBy(dx: 0, dy: 6), cornerRadius: 26), with: .color(N1.c(0xc9d3d8)))
            l.fill(Path(roundedRect: body, cornerRadius: 26), with: .color(N1.c(0xf4f7f8)))
            if self.tall { l.fill(Path(roundedRect: CGRect(x: body.minX, y: body.maxY - 92, width: body.width, height: 92), cornerRadius: 26), with: .color(N1.c(0xe3eaee))) }
            else { l.fill(Path(roundedRect: CGRect(x: body.maxX - 124, y: body.minY, width: 124, height: body.height), cornerRadius: 26), with: .color(N1.c(0xe3eaee))) }
        }
        ctx.fill(ellipsePath(base.x, base.y, PR * 1.1, PR * 1.1), with: .color(N1.c(0x4a5568))); ctx.fill(ellipsePath(base.x, base.y, PR * 0.5, PR * 0.5), with: .color(N1.c(0x35404f)))
        for j in 0..<4 { let a = Double(j) * .pi / 2 + .pi / 4; var bar = Path(); bar.move(to: CGPoint(x: base.x + cos(a) * PR * 0.5, y: base.y + sin(a) * PR * 0.5)); bar.addLine(to: CGPoint(x: base.x + cos(a) * PR * 1.08, y: base.y + sin(a) * PR * 1.08)); ctx.stroke(bar, with: .color(N1.c(0x6a7688)), style: StrokeStyle(lineWidth: 7, lineCap: .round)) }
        if knob > 0.03 {                                                         // 불꽃: 팬 둘레로 비죽비죽
            for j in 0..<14 {
                let a = Double(j) / 14 * TAU, fl = 0.5 + 0.5 * sin(T * 11 + Double(j) * 2.3), len = PR * (0.1 + knob * 0.2) * (0.7 + 0.3 * fl), rr = PR * 1.0
                var g = ctx; g.translateBy(x: base.x + cos(a) * rr, y: base.y + sin(a) * rr); g.rotate(by: .radians(a + .pi / 2))
                g.fill(ellipsePath(0, -len * 0.5, PR * 0.08, len), with: .color(N1.c(0x4fa3dc, 0.9))); g.fill(ellipsePath(0, -len * 0.9, PR * 0.05, len * 0.6), with: .color(N1.c(0xffc04a, 0.95)))
            }
            N1.glow(ctx, base.x, base.y, PR * (1.2 + knob * 0.3), t: T * 2, col: N1.c(0xff9a3a))
        }
        // 팬
        N1.shadow(ctx, p.x + 4, p.y + PR * 0.2 + toss.x * 20, PR * 1.02, 0.14)
        var pg = ctx; pg.translateBy(x: p.x, y: p.y); pg.rotate(by: .radians(-toss.x * 0.05))
        pg.volume(CGRect(x: -PR * 1.6, y: -PR, width: PR * 3.2, height: PR * 2.6)) { l in
            var h = l; h.rotate(by: .radians(tall ? 2.1 : 0.9))
            h.fill(Path(roundedRect: CGRect(x: PR * 0.9, y: -13, width: PR * 0.9, height: 26), cornerRadius: 13), with: .color(.coral)); h.fill(Path(roundedRect: CGRect(x: PR * 0.9, y: -13, width: PR * 0.9, height: 9), cornerRadius: 5), with: .color(N1.c(0xf28a72)))
            h.fill(ellipsePath(PR * 1.66, 0, 5, 5), with: .color(N1.c(0xc94a38)))
            l.fill(ellipsePath(0, 0, PR, PR), with: .color(N1.c(0x3d4756))); l.fill(ellipsePath(0, 0, PR * 0.9, PR * 0.9), with: .color(N1.c(0x566274)))
            l.fill(ellipsePath(-PR * 0.4, -PR * 0.45, PR * 0.3, PR * 0.12, -0.7), with: .color(.white.opacity(0.12)))
        }
        if let c = cake { pancake(ctx, CGPoint(x: p.x, y: p.y - max(0, c.hop.x) * 5), cakeR * (0.25 + 0.75 * N1.ease(c.size)) * (1 + c.hop.x * 0.03), c, flip: 0, squashY: 1) }
        if ready || done, !flies.contains(where: { $0.kind <= 3 }) {              // 위로 튕기라는 귀띔
            let ph = (T * 0.9).truncatingRemainder(dividingBy: 1)
            for j in 0..<2 { let y = p.y - PR * (1.15 + 0.3 * Double(j)) - ph * 14; var a = Path(); a.move(to: CGPoint(x: p.x - 16, y: y + 10)); a.addLine(to: CGPoint(x: p.x, y: y - 4)); a.addLine(to: CGPoint(x: p.x + 16, y: y + 10)); ctx.stroke(a, with: .color(.white.opacity(0.85 * (1 - ph) + (j == 0 ? 0.1 : 0))), style: StrokeStyle(lineWidth: 7, lineCap: .round, lineJoin: .round)) }
        }
        // 불 손잡이
        if knob < 0.04, (cake?.size ?? 0) >= 0.3 || hintT > 5 && T.truncatingRemainder(dividingBy: 5) > 3.5 { N1.glow(ctx, kn.x, kn.y, 62, t: T, col: .mustard) }
        for j in 0..<5 { let a = 2.4 + Double(j) / 4 * 4.4, lit = knob * 4.4 >= Double(j) / 4 * 4.4 - 0.1; ctx.fill(ellipsePath(kn.x + cos(a) * 47, kn.y + sin(a) * 47, 3.5 + Double(j) * 0.9, 3.5 + Double(j) * 0.9), with: .color(lit && knob > 0.02 ? N1.c(0xff9a3a) : N1.c(0xc3ced4))) }
        ctx.fill(ellipsePath(kn.x, kn.y + 5, 36, 36), with: .color(.black.opacity(0.14))); ctx.fill(ellipsePath(kn.x, kn.y + 3, 36, 36), with: .color(N1.c(0xc94a38))); ctx.fill(ellipsePath(kn.x, kn.y, 36, 36), with: .color(.coral))
        var kg = ctx; kg.translateBy(x: kn.x, y: kn.y); kg.rotate(by: .radians(2.4 + knob * 4.4))
        kg.fill(Path(roundedRect: CGRect(x: -30, y: -8, width: 60, height: 16), cornerRadius: 8), with: .color(N1.c(0xf28a72))); kg.fill(ellipsePath(22, 0, 5, 5), with: .color(.white))
    }
    private func mix(_ a: UInt32, _ b: UInt32, _ t: Double) -> Color {
        func ch(_ s: UInt32) -> Double { let x = Double((a >> s) & 0xff), y = Double((b >> s) & 0xff); return (x + (y - x) * clamp(t, 0, 1)) / 255 }
        return Color(.sRGB, red: ch(16), green: ch(8), blue: ch(0), opacity: 1)
    }
    /// 팬 위(또는 공중)의 팬케이크. flip은 돌아간 각도
    private func pancake(_ ctx: GraphicsContext, _ c: CGPoint, _ r: Double, _ k: Cake, flip: Double, squashY: Double) {
        let cs = cos(flip), up = (cs >= 0) != k.flipped                           // up이면 아직 안 구운(또는 나중에 구운) 면이 위
        let top = up ? k.b : k.a, T = clock.T
        var g = ctx; g.translateBy(x: c.x, y: c.y); g.scaleBy(x: 1, y: max(0.12, abs(cs)) * squashY)
        g.volume(CGRect(x: -r, y: -r, width: r * 2, height: r * 2)) { l in
            l.fill(ellipsePath(0, r * 0.07, r, r), with: .color(mix(0xe8cf8f, 0xb87a34, max(k.a, k.b))))
            l.fill(ellipsePath(0, 0, r, r), with: .color(mix(0xfbeab8, 0xd99a48, max(top, k.flipped ? 0 : k.a * 0.55))))
            l.fill(ellipsePath(0, 0, r * 0.86, r * 0.86), with: .color(mix(0xfdf1c8, 0xe6ac58, top)))
            if top > 0.5 { for j in 0..<7 { let a = Double(j) * 2.4, q = r * (0.2 + Double(j % 3) * 0.2); l.fill(ellipsePath(cos(a) * q, sin(a) * q, r * 0.13, r * 0.1, a), with: .color(N1.c(0xc98a3a, 0.5 * top))) } }
            else if k.a > 0.05, !k.flipped {                                      // 보글보글 올라오는 방울
                for j in 0..<8 { let a = Double(j) * 2.4, q = r * (0.15 + Double(j % 4) * 0.17), ph = (T * 1.1 + Double(j) * 0.29).truncatingRemainder(dividingBy: 1); l.stroke(ellipsePath(cos(a) * q, sin(a) * q, r * 0.07 * ph + 1, r * 0.07 * ph + 1), with: .color(N1.c(0xd9b46a, (1 - ph) * min(1, k.a * 3))), lineWidth: 2.5) }
            }
            l.fill(ellipsePath(-r * 0.35, -r * 0.42, r * 0.28, r * 0.1, -0.6), with: .color(.white.opacity(0.25)))
        }
    }
    /// 접시에 쌓인 한 장(옆에서 본 모양)
    private func stacked(_ ctx: GraphicsContext, _ c: CGPoint, _ s: Stacked, top: Bool) {
        let r = plateR, sq = s.land.x * 0.25
        var g = ctx; g.translateBy(x: c.x, y: c.y); g.scaleBy(x: 1 + sq, y: 1 - sq)
        g.volume(CGRect(x: -r, y: -r * 0.5, width: r * 2, height: r)) { l in
            let d = Pen(g: l, k: r)
            d.e(0, 0.1, 0.96, 0.27, N1.c(0xc98a3a)); d.e(0, 0, 0.96, 0.25, N1.c(0xe6ac58)); d.e(0, -0.01, 0.8, 0.18, N1.c(0xeebb6c))
            if s.syrup > 0 {
                let w = 0.3 + 0.55 * s.syrup
                d.e(0, -0.01, w, 0.2 * (0.5 + 0.5 * s.syrup), N1.c(0xb8641e))
                for (i, x) in [-0.7, -0.3, 0.2, 0.62].enumerated() where abs(x) < w { d.r(x - 0.07, 0.08, 0.14, 0.1 + max(0, s.syrup - 0.3 - Double(i % 2) * 0.2) * 0.5, 0.07, N1.c(0xb8641e)) }
                d.e(-0.2, -0.06, 0.2, 0.03, .white.opacity(0.35))
            }
            if s.butter > 0 { let m = min(1, s.butter / 6); d.e(0, -0.05, 0.2 + m * 0.12, 0.07 + m * 0.02, N1.c(0xfbe08a, 0.8 * m)); self.butter(l, 0, -r * 0.13, r * 0.16 * (1 - m * 0.3), 0) }
            if s.berries { for (i, x) in [-0.36, 0.3, 0.52].enumerated() { self.berry(l, x * r, -r * (0.12 + Double(i % 2) * 0.05), r * 0.1, i) } }
        }
    }
    private func butter(_ ctx: GraphicsContext, _ x: Double, _ y: Double, _ q: Double, _ rot: Double) {
        var g = ctx; g.translateBy(x: x, y: y); g.rotate(by: .radians(rot))
        N1.rr(g, -q, -q * 0.45, q * 2, q * 1.25, q * 0.2, N1.c(0xe9c24a)); N1.rr(g, -q, -q * 0.7, q * 2, q * 1.2, q * 0.2, N1.c(0xfbe08a)); N1.rr(g, -q * 0.8, -q * 0.6, q * 0.9, q * 0.2, q * 0.1, .white.opacity(0.5))
    }
    private func berry(_ ctx: GraphicsContext, _ x: Double, _ y: Double, _ q: Double, _ i: Int) {
        let blue = i % 2 == 1
        ctx.fill(ellipsePath(x, y + q * 0.1, q, q), with: .color(blue ? N1.c(0x4a5aa8) : N1.c(0xb8202f))); ctx.fill(ellipsePath(x, y, q, q * 0.95), with: .color(blue ? N1.c(0x6a7ad0) : N1.c(0xdc3545)))
        ctx.fill(ellipsePath(x - q * 0.3, y - q * 0.35, q * 0.3, q * 0.18), with: .color(.white.opacity(0.5)))
    }
    private func jug(_ ctx: GraphicsContext, _ t: Tool) {
        let s = cell, on = t.rot.x > 1.2, T = clock.T, held = t.finger != nil || t.auto > 0
        if on {                                                                   // 흘러내리는 반죽
            let tip = CGPoint(x: t.pos.x - s * 0.46 * cos(t.rot.x) - s * 0.3 * sin(t.rot.x), y: t.pos.y + s * 0.46 * sin(t.rot.x) - s * 0.3 * cos(t.rot.x))
            var p = Path(); p.move(to: tip); p.addQuadCurve(to: CGPoint(x: pan.x, y: pan.y), control: CGPoint(x: pan.x, y: tip.y))
            ctx.stroke(p, with: .color(N1.c(0xfbeab8)), style: StrokeStyle(lineWidth: 9 + sin(T * 26) * 1.5, lineCap: .round))
        }
        N1.shadow(ctx, t.pos.x, t.pos.y + s * (held ? 0.8 : 0.48), s * (held ? 0.3 : 0.4), held ? 0.08 : 0.13)
        var g = ctx; g.translateBy(x: t.pos.x, y: t.pos.y); g.rotate(by: .radians(-t.rot.x))
        g.volume(CGRect(x: -s * 0.6, y: -s * 0.6, width: s * 1.2, height: s * 1.2)) { l in
            let d = Pen(g: l, k: s)
            l.stroke(Path { $0.addArc(center: CGPoint(x: 0.3 * s, y: 0.02 * s), radius: 0.2 * s, startAngle: .radians(-1.4), endAngle: .radians(1.4), clockwise: false) }, with: .color(N1.c(0x6fa9c4)), style: StrokeStyle(lineWidth: 0.08 * s, lineCap: .round))
            d.p([(-0.3, -0.4), (0.3, -0.4), (0.36, 0.44), (-0.36, 0.44)], N1.c(0x8fc7e0)); d.p([(-0.3, -0.4), (-0.5, -0.46), (-0.3, -0.24)], N1.c(0x8fc7e0))
            d.r(-0.36, 0.36, 0.72, 0.1, 0.05, N1.c(0x6fa9c4)); d.e(0, -0.4, 0.3, 0.07, N1.c(0xfbeab8)); d.r(-0.3, -0.1, 0.6, 0.12, 0, .white.opacity(0.8)); d.e(-0.18, 0.14, 0.05, 0.14, .white.opacity(0.4))
        }
    }
    private func syrup(_ ctx: GraphicsContext, _ t: Tool) {
        let s = cell, on = t.rot.x > 1.2, T = clock.T, held = t.finger != nil || t.auto > 0, sq = on ? sin(T * 24) * 0.04 : 0
        if on, !stack.isEmpty {
            let tip = CGPoint(x: t.pos.x - s * 0.56 * sin(t.rot.x), y: t.pos.y - s * 0.56 * cos(t.rot.x)), to = layer(stack.count - 1)
            var p = Path(); p.move(to: tip); p.addQuadCurve(to: CGPoint(x: to.x, y: to.y - 6), control: CGPoint(x: to.x, y: tip.y))
            ctx.stroke(p, with: .color(N1.c(0xb8641e)), style: StrokeStyle(lineWidth: 5.5 + sin(T * 30), lineCap: .round))
        }
        N1.shadow(ctx, t.pos.x, t.pos.y + s * (held ? 0.8 : 0.48), s * 0.3, held ? 0.08 : 0.13)
        var g = ctx; g.translateBy(x: t.pos.x, y: t.pos.y); g.rotate(by: .radians(-t.rot.x)); g.scaleBy(x: 1 - sq * 2, y: 1 + sq)
        g.volume(CGRect(x: -s / 2, y: -s * 0.6, width: s, height: s * 1.2)) { l in
            let d = Pen(g: l, k: s)
            d.r(-0.22, -0.2, 0.44, 0.66, 0.14, N1.c(0xb8641e)); d.r(-0.22, -0.2, 0.14, 0.66, 0.07, N1.c(0xd4853a)); d.e(0, -0.2, 0.22, 0.12, N1.c(0xb8641e))
            d.r(-0.22, 0.06, 0.44, 0.24, 0.03, .cream); d.p([(-0.1, 0.24), (0.1, 0.24), (0, 0.1)], N1.c(0xe6ac58))
            d.r(-0.1, -0.44, 0.2, 0.18, 0.04, .mustard); d.p([(-0.07, -0.44), (0.07, -0.44), (0.02, -0.6), (-0.02, -0.6)], .mustard)
        }
    }

    // MARK: 손
    func touch(_ id: Int, _ ph: TouchPhase, _ p: CGPoint) {
        let kn = knobAt
        switch ph {
        case .began:
            hintT = min(hintT, 4)
            if hypot(p.x - kn.x, p.y - kn.y) < 56, knobDrag == nil { knobDrag = (id, atan2(p.y - kn.y, p.x - kn.x), 0); knobTo = nil; S.click(false); Haptic.buzz(5); return }
            for i in 0..<2 where tools[i].finger == nil && hypot(p.x - tools[i].pos.x, p.y - tools[i].pos.y) < cell * 0.62 { tools[i].finger = id; tools[i].p = p; tools[i].start = p; tools[i].moved = false; tools[i].auto = 0; S.pop(); Haptic.buzz(6); return }
            for kd in [5, 6] where hypot(p.x - home(kd).x, p.y - home(kd).y) < cell * 0.6 && !drags.values.contains(where: { $0.kind == kd }) { drags[id] = (kd, p, p); S.pop(); Haptic.buzz(5); return }
            if hypot(p.x - pan.x, p.y - pan.y) < PR * 1.15, panTouch == nil { panTouch = (id, p, clock.T); toss.kick(-1.5); S.knock(.iron, 0.2); Haptic.buzz(4); return }
            if hypot(p.x - face.x, p.y - face.y) < k * 1.1 || (hypot(p.x - plate.x, p.y - plate.y + plateR * 0.3) < plateR * 1.2 && !stack.isEmpty) {
                if phase == 1, !stack.isEmpty, !flies.contains(where: { $0.kind == 3 }) { phase = 2; biteT = 0.2; friend.cheer(0.7) } else { friend.hop.kick(-2.5); friend.joy = 0.6; N1.voice(friend.kind); Haptic.buzz(5) }
                return
            }
            if hypot(p.x - catSeat.x, p.y - (counterY - k * 1.3)) < k * 1.1 { cat.hop.kick(-2.5); cat.joy = 0.6; S.mew(); Haptic.buzz(5); return }
            N1.poke(&sparks, p)
        case .moved:
            if var d = knobDrag, d.id == id {                                     // 손잡이를 돌린다
                let a = atan2(p.y - kn.y, p.x - kn.x); var da = a - d.ang
                if da > .pi { da -= TAU } else if da < -.pi { da += TAU }
                let was = knob
                d.ang = a; d.turned += abs(da); knobDrag = d
                knob = clamp(knob + da / 4.4, 0, 1); click += abs(knob - was)
                if click > 0.09 { click = 0; S.click(true); Haptic.buzz(4) }
                if was < 0.04, knob >= 0.04 { S.cymbal(0.12); S.pop(); Haptic.buzz(9) }
                return
            }
            if let i = tools.firstIndex(where: { $0.finger == id }) { tools[i].p = p; if hypot(p.x - tools[i].start.x, p.y - tools[i].start.y) > 12 { tools[i].moved = true }; return }
            if drags[id] != nil { drags[id]?.p = p; return }
            if let t = panTouch, t.id == id, t.start.y - p.y > 44, clock.T - t.t < 0.6 { panTouch = nil; flick() }
        case .ended:
            if let d = knobDrag, d.id == id {
                knobDrag = nil
                if d.turned < 0.15 { knobTo = knob < 0.3 ? 0.75 : 0; S.click(true); if knob < 0.3 { S.cymbal(0.12); S.pop() }; Haptic.buzz(7) }   // 톡: 켜고 끄기
                return
            }
            if let i = tools.firstIndex(where: { $0.finger == id }) {
                tools[i].finger = nil
                if !tools[i].moved { let can = i == 0 ? (cake?.size ?? 0) < 1 && !(cake?.flipped ?? false) && (cake?.a ?? 0) < 0.5 : !stack.isEmpty; tools[i].auto = can ? (i == 0 ? 2.2 : 1.4) : 0; if !can { S.boing(PENTA[2], 0.3) } }
                return
            }
            if let d = drags.removeValue(forKey: id) {
                let from = CGPoint(x: d.p.x, y: d.p.y - cell * 0.5), tap = hypot(d.p.x - d.start.x, d.p.y - d.start.y) < 14
                let ok = !stack.isEmpty && phase < 2 && (tap || hypot(from.x - plate.x, from.y - layer(stack.count).y) < plateR * 1.6)
                if ok { flies.append(Fly(kind: d.kind, a: tap ? home(d.kind) : from, b: CGPoint(x: plate.x, y: layer(stack.count - 1).y - plateR * 0.12))) } else { S.wood(PENTA[2], 0.3) }
                return
            }
            if let t = panTouch, t.id == id { panTouch = nil; if hypot(p.x - t.start.x, p.y - t.start.y) < 16 { flick() } }   // 톡 눌러도 튕긴다
        }
    }
}

extension Play {
    static let pancake = Play(id: "pancake", name: "팬케이크 요리", hint: "반죽을 붓고 휙 뒤집어요.", make: { PancakePlay() }) { g, t in
        let ph = (t * 0.55).truncatingRemainder(dividingBy: 1), up = sin(ph * .pi), d = g.pen(46, 78, k: 30)
        var h = g; h.translateBy(x: 46, y: 78 - up * 3); h.rotate(by: .radians(0.35))
        h.fill(Path(roundedRect: CGRect(x: 24, y: -5, width: 30, height: 10), cornerRadius: 5), with: .color(.coral))
        d.e(0, -up * 0.1, 1.0, 0.34, Color(hex: 0x3d4756)); d.e(0, -0.03 - up * 0.1, 0.86, 0.26, Color(hex: 0x566274))
        for j in 0..<5 { let x = -0.6 + Double(j) * 0.3; d.e(x, 0.4, 0.08, 0.14 + 0.05 * sin(t * 9 + Double(j)), Color(hex: 0xffb04a)) }
        var c = g; c.translateBy(x: 46, y: 74 - up * 44); c.scaleBy(x: 1, y: 0.3 + 0.7 * abs(cos(ph * .pi * 2)))
        c.fill(ellipsePath(0, 2, 20, 9), with: .color(Color(hex: 0xb87a34))); c.fill(ellipsePath(0, 0, 20, 8.5), with: .color(Color(hex: 0xe6ac58))); c.fill(ellipsePath(0, -0.5, 15, 5.5), with: .color(Color(hex: 0xf0c078)))
    }
}
