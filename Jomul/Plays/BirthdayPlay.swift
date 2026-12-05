import SwiftUI

/// 생일 케이크(나무 생일 케이크 세트): 받침 위의 맨 케이크를 문지르면 고른 색 크림이 발려 흘러내리고, 짤주머니로 톡톡 누르면 가장자리에 크림 방울이 짜진다.
/// 딸기·별사탕·초콜릿을 올리고, 초를 끌어다 꽂고, 성냥을 초 위로 쓱 지나가면 하나씩 포 하고 불이 붙는다.
/// 불이 다 붙으면 방이 어둑해지며 친구들이 짧은 축하 노래를 부르고, 케이크 위를 휙 쓸면(후!) 촛불이 꺼지며 연기가 오르고 색종이가 터진다.
/// 마이크에 후 불어도 된다(Breath): 살살 불면 불꽃이 눕고 떨리며, 세게 불면 한꺼번에 꺼진다.
/// 케이크는 잘려 친구들에게 한 조각씩 돌아가고, 새 케이크가 온다. 틀린 꾸밈은 없다.
final class BirthdayPlay: ToyModel {
    private struct Candle { var slot: Int; var lit = false; var out = -1.0; var pop = N1Spring(); var col: Int }
    private struct Decor { var kind: Int; var x: Double, y: Double; var pop = N1Spring() }
    private struct Carry { var tool: Int; var p: CGPoint, start: CGPoint, last: CGPoint; var moved = false; var t0 = 0.0; var fromItem = false }

    private static let frost: [UInt32] = [0xf7a3b5, 0xfff6e6, 0x8a5a3c, 0x9fdcc0]
    private static let frostD: [UInt32] = [0xe57f97, 0xeedfc4, 0x74482d, 0x7cc4a4]
    private static let slots = [0.0, -0.3, 0.3, -0.58, 0.58, -0.15]
    private static let song: [Int] = [0, 2, 4, 4, 5, 4, 2, -1, 4, 5, 7, 7, 5, 4, 2, 0, -1, 5, 7, 9]

    private var clock = Clock(), sparks = Sparks()
    private var W = 0.0, H = 0.0, started = false
    private var amt = [Double](repeating: 0, count: 12), col = [Int](repeating: 0, count: 12), frosted = false
    private var dots: [(x: Double, c: Int, pop: Double)] = [], decor: [Decor] = [], candles: [Candle] = []
    private var tool = 0, toolPop = [Double](repeating: 9, count: 10), led = 0, carries: [Int: Carry] = [:], grain = 0.0
    private var mode = 0, modeT = 0.0, note = 0, dim = 0.0, litWait = 0.0, autoLight = -1.0, sponge = 0, drop = N1Spring(), sing = -1
    private var friends: [N1Friend] = [], round = 0
    private var wind = 0.0, gust = 0.0                                    // 입김: 다듬은 세기, 세게 분 시간

    init() { Breath.shared.begin() }
    deinit { Breath.shared.end() }

    // MARK: 자리
    private var u: Double { N1.unit(W, H) }
    private var tall: Bool { H > W || H > 700 }
    private var pad: Bool { N1.pad(W, H) }
    private var count: Int { pad ? 5 : 3 }
    private var tableY: Double { H * (tall ? 0.34 : 0.38) }
    private var k: Double { min(u * 0.14, (tableY - H * 0.12) / 2.5, 80) }
    private var cellW: Double { tall ? min(min(W, 600) / 5, 110) : min((W - cake.x - cw / 2 - 62) / 5, 96) }
    private var cw: Double { tall ? min(u * 0.6, 320) : min(u * 0.56, 240) }
    private var ch: Double { cw * 0.4 }
    private var cake: CGPoint {                                           // 케이크 밑바닥 가운데
        if tall { return CGPoint(x: W / 2, y: min(H * 0.6, H - cellW * 2.4 - (pad ? H * 0.06 : 8) - 64)) }
        return CGPoint(x: max(W * 0.3, cw / 2 + 70), y: H * 0.8)
    }
    private var top: CGPoint { CGPoint(x: cake.x, y: cake.y - ch - drop.x * 4) }
    private var ry: Double { cw * 0.13 }
    private func seat(_ i: Int) -> CGPoint { CGPoint(x: cake.x + (Double(i) - Double(count - 1) / 2) * (tall ? min(min(W, 940) / Double(count) * 0.97, 190) : min(W * 0.2, 230)), y: tableY) }
    private func face(_ i: Int) -> CGPoint { CGPoint(x: seat(i).x, y: tableY - k * 1.42) }
    /// 0…3 크림 단지, 4 짤주머니, 5…7 장식, 8 초, 9 성냥
    private func item(_ i: Int) -> CGPoint {
        let c = cellW
        if tall { let m = pad ? H * 0.06 : 8.0; return CGPoint(x: W / 2 + (Double(i % 5) - 2) * c, y: H - m - c * (i < 5 ? 1.42 : 0.5)) }
        let x0 = cake.x + cw / 2 + 56, h = H - tableY
        return CGPoint(x: x0 + (Double(i % 5) + 0.5) * c, y: tableY + h * (i < 5 ? 0.3 : 0.75))
    }
    private func wick(_ c: Candle) -> CGPoint { let x = Self.slots[c.slot]; return CGPoint(x: top.x + x * cw * 0.5, y: top.y + (c.slot % 2 == 0 ? -0.2 : 0.25) * ry - cw * 0.17 * (1 + c.pop.x * 0.1)) }
    private func onCake(_ p: CGPoint, _ m: Double = 12) -> Bool { abs(p.x - cake.x) < cw / 2 + m && p.y > top.y - ry - cw * 0.2 && p.y < cake.y + ry + m }

    // MARK: 흐름
    private func reset() {
        amt = [Double](repeating: 0, count: 12); frosted = false; dots = []; decor = []; candles = []; tool = round % 4; led = 0; toolPop[tool] = 0
        mode = 0; modeT = 0; note = 0; litWait = 0; autoLight = -1; sponge = round % 3; drop.x = 3; drop.v = 0; round += 1
        if friends.isEmpty || round % 2 == 1 { let ks = Array(0...6).shuffled(); friends = (0..<5).map { N1Friend(ks[$0]) } }
    }
    func tick(_ date: Date, _ size: CGSize) {
        W = size.width; H = size.height
        if !started {
            started = true; reset(); drop.x = 0
            if N1.demo > 0 {
                for i in 0..<12 { amt[i] = 0.55 + 0.4 * abs(sin(Double(i) * 1.7)); col[i] = i > 7 ? 3 : 0 }
                frosted = true
                for i in 0..<9 { dots.append((-0.88 + Double(i) * 0.22, 1, 9)) }
                for (i, x) in [-0.5, 0.0, 0.5, -0.25, 0.3].enumerated() { decor.append(Decor(kind: i % 3, x: x, y: i < 3 ? 0.55 : -0.3)) }
                for i in 0..<4 { candles.append(Candle(slot: i, lit: N1.demo >= 2 || i < 2, col: i)) }
                tool = 9
                if N1.demo == 1 { carries[-1] = Carry(tool: 9, p: CGPoint(x: wick(candles[2]).x + 4, y: wick(candles[2]).y + 30), start: .zero, last: .zero, moved: true) }
                if N1.demo == 2 { mode = 1; modeT = 2; note = 7; dim = 1 }
                if N1.demo == 3 { mode = 3; modeT = 2.15; for i in candles.indices { candles[i].lit = false; candles[i].out = 2 } }
            }
        }
        let dt = clock.step(date), T = clock.T
        sparks.tick(dt); modeT += dt; drop.step(dt, k: 200, d: 10)
        for i in 0..<10 { toolPop[i] += dt }
        for i in friends.indices { friends[i].tick(dt) }
        for i in dots.indices { dots[i].pop += dt }
        for i in decor.indices { decor[i].pop.step(dt, k: 320, d: 12) }
        for i in candles.indices { candles[i].pop.step(dt, k: 300, d: 11); if candles[i].out >= 0 { candles[i].out += dt } }
        dim += ((mode == 1 || mode == 2 ? 1 : 0) - dim) * min(1, dt * 3)
        // 입김: 살살 불면 불꽃이 눕고 떨린다. 세게(0.55 넘게) 0.15초 이어 불면 후 하고 모두 꺼진다.
        let breath = Breath.shared.level
        wind += (breath - wind) * min(1, dt * 10)
        if mode != 3, breath > 0.55, candles.contains(where: { $0.lit }) { gust += dt; if gust > 0.15 { gust = 0; blow(nil) } } else { gust = 0 }
        if let p = carries.values.first?.p, mode == 0 { for i in 0..<count { friends[i].watch(p, from: face(i)) } }
        // 성냥이 지나가면 불이 붙는다
        if let m = carries.values.first(where: { $0.tool == 9 }) { light(near: CGPoint(x: m.p.x, y: m.p.y - 34)) }
        if autoLight >= 0 {
            autoLight += dt
            if let i = candles.firstIndex(where: { !$0.lit }) { if autoLight > 0.28 { autoLight = 0; light(near: wick(candles[i])) } } else { autoLight = -1 }
        }
        switch mode {
        case 0:
            if !candles.isEmpty, candles.allSatisfy({ $0.lit }) {
                litWait += dt
                if litWait > 1.1, !carries.values.contains(where: { $0.tool == 9 }), autoLight < 0 { mode = 1; modeT = -0.5; note = 0; carries = [:] }
            } else { litWait = 0 }
        case 1:                                                           // 축하 노래(이 놀이만의 가락)
            let at = Int(modeT / 0.3)
            if modeT >= 0, at >= note, note < Self.song.count {
                let n = Self.song[note]; sing = note % count
                if n >= 0 { S.pluck(PENTA[n], 0.5); S.glass(PENTA[n] * 2, 0.22); friends[sing].openTo = 0.9; friends[sing].hop.kick(-1.6); if note % 4 == 0 { sparks.add(5, face(sing).x + k * 0.6, face(sing).y - k * 0.6, vy: -50, life: 1.3) } }
                else { for i in 0..<count { friends[i].openTo = 0 } }
                if note > 0 { friends[(note - 1) % count].openTo = 0 }
                note += 1
            }
            for i in 0..<count { friends[i].lean.to = sin(T * 3.3 + Double(i)) * 0.8 }
            if note >= Self.song.count, modeT > Double(Self.song.count) * 0.3 + 0.5 { mode = 2; modeT = 0; for i in 0..<count { friends[i].openTo = 0; friends[i].lean.to = 0; friends[i].joy = 1.2 }; S.bell(PENTA[9] * 2, 0.3) }
        case 2:
            if modeT > 7 { for i in 0..<count { friends[i].openTo = 0.5 }; blow(nil) }               // 기다리다 친구들이 대신 후
        default:
            let was = modeT - dt
            if was < 1.3, modeT >= 1.3 { S.crunch(0.6); S.thock(); Haptic.buzz(8) }
            if was < 2.0, modeT >= 2.0 { S.pop(); for i in 0..<count { friends[i].openTo = 0.9 } }
            if was < 2.6, modeT >= 2.6 { for i in 0..<count { friends[i].munch(1.3); friends[i].openTo = 0 }; Haptic.buzz(7); World.shared.add(8) }
            if was < 4.0, modeT >= 4.0 { for i in 0..<count { friends[i].cheer(0.9) }; N1.voice(friends[0].kind) }
            if modeT > 4.9 { reset(); S.wood(PENTA[2], 0.6); S.squish(0.5) }
        }
    }
    private func light(near p: CGPoint) {
        guard mode == 0 else { return }
        for i in candles.indices where !candles[i].lit && hypot(p.x - wick(candles[i]).x, p.y - wick(candles[i]).y) < 30 {
            candles[i].lit = true; candles[i].out = -1; candles[i].pop.kick(3)
            S.cymbal(0.07); S.glass(PENTA[5 + i % 5] * 2, 0.4); S.pop(); Haptic.buzz(8)
            let w = wick(candles[i]); for j in 0..<5 { sparks.add(0, w.x, w.y, vx: Double(j - 2) * 40, vy: -120, life: 0.4, c: .mustard, size: 0.6) }
            for f in 0..<count { friends[f].hop.kick(-1.2); friends[f].joy = 0.5 }
            World.shared.add(2)
        }
    }
    /// 후! x가 있으면 그 근처 촛불만, 없으면 전부
    private func blow(_ x: Double?) {
        var any = false
        for i in candles.indices where candles[i].lit && (x.map { abs($0 - wick(candles[i]).x) < 46 } ?? true) {
            candles[i].lit = false; candles[i].out = 0; any = true
            let w = wick(candles[i]); for j in 0..<3 { sparks.add(6, w.x, w.y - 6, vx: Double(j - 1) * 12, vy: -40 - Double(j) * 14, life: 1.5, size: 0.6) }
        }
        guard any else { return }
        S.cymbal(0.1); S.pop(); Haptic.buzz(8)
        guard mode != 3, !candles.contains(where: { $0.lit }) else { return }
        mode = 3; modeT = 0                                                // 다 꺼졌다: 잔치
        Cheer.win(&sparks, cake.x, top.y - cw * 0.3, xp: 10)
        for (j, fx) in [0.2, 0.5, 0.8].enumerated() { sparks.burst(W * fx, H * 0.2, n: 14, kind: 4, speed: 260 + Double(j) * 30, colors: [.coral, .mustard, .sky, .sage, .plum]) }
        for i in 0..<count { friends[i].cheer(1.2); friends[i].lean.to = 0; DispatchQueue.main.asyncAfter(deadline: .now() + 0.25 * Double(i)) { [k = friends[i].kind] in N1.voice(k) } }
    }
    private func apply(_ t: Int, _ p: CGPoint, dist: Double, tap: Bool) {
        guard mode == 0, onCake(p) else { return }
        let x = clamp((p.x - cake.x) / (cw / 2), -1, 1); grain += dist
        switch t {
        case 0...3:
            let i = clamp(Int((x + 1) * 6), 0, 11)
            for (j, f) in [(i - 1, 0.5), (i, 1.0), (i + 1, 0.5)] where j >= 0 && j < 12 { amt[j] = min(1, amt[j] + (dist + (tap ? 14 : 0)) / (ch * 1.3) * f); if f == 1 || amt[j] < 0.2 { col[j] = t } }
            if grain > 20 || tap { grain = 0; S.squish(0.2 + Double.random(in: 0...0.1)); Haptic.buzz(3) }
            if !frosted, amt.allSatisfy({ $0 > 0.5 }) { frosted = true; drop.kick(2); N1.tune([(2, 0), (4, 0.1), (7, 0.2)]); Haptic.buzz(9); if led == 0 { led = 1; tool = 4; toolPop[4] = 0 }; World.shared.add(3) }
        case 4:
            guard dots.count < 16, !dots.contains(where: { abs($0.x - x * 0.94) < 0.105 }) else { if tap { S.squish(0.2) }; return }
            dots.append((x * 0.94, 1, 0)); S.pop(); S.squish(0.4); S.glass(PENTA[clamp(Int((x + 1) * 4.5), 0, 9)], 0.3); Haptic.buzz(6); World.shared.add(1)
            if dots.count >= 7, led == 1 { led = 2; tool = 5; toolPop[5] = 0 }
        case 5...7:
            guard tap || grain > cw * 0.2, decor.count < 18 else { return }
            grain = 0
            let onTop = p.y < top.y + ry * 0.8, yy = onTop ? clamp((p.y - top.y) / ry, -0.7, 0.7) : clamp((p.y - top.y) / ch, 0.3, 0.9) + 1
            var d = Decor(kind: t - 5, x: x * (onTop ? 0.8 * (1 - yy * yy * 0.4).squareRoot() : 0.9), y: yy); d.pop.x = 1.6; decor.append(d)
            S.pop(); S.wood(PENTA[t - 1], 0.4); Haptic.buzz(6); World.shared.add(1)
            if decor.count >= 4, led == 2 { led = 3; tool = 8; toolPop[8] = 0 }
        case 8:
            guard tap else { return }
            addCandle()
        default: break
        }
    }
    private func addCandle() {
        guard mode == 0, candles.count < 6 else { S.boing(PENTA[2], 0.3); return }
        var c = Candle(slot: candles.count, col: candles.count); c.pop.x = 2; candles.append(c)
        S.wood(PENTA[4 + candles.count], 0.5); S.thock(); Haptic.buzz(8); World.shared.add(1)
        if candles.count >= 3, led == 3 { led = 4; tool = 9; toolPop[9] = 0 }
    }

    // MARK: 그리기
    func draw(_ ctx: GraphicsContext) {
        guard W > 0, started else { return }
        let T = clock.T, ty = tableY, k = k
        N1.room(ctx, W, H, floorY: ty + 30, wall: 0xdfeefa, tint: 0xffffff, floor: 0xd9c2a0, pattern: 2, plank: false)
        N1.bunting(ctx, from: CGPoint(x: -10, y: H * 0.07), to: CGPoint(x: W + 10, y: H * 0.07), sag: H * 0.05, n: max(7, Int(W / 58)), t: T, size: 24)
        for (i, fx) in (pad ? [0.06, 0.94, 0.2, 0.8] : [0.07, 0.93]).enumerated() { ctx.thing(.balloon, W * fx, ty - k * (2.0 + Double(i % 2) * 0.5) + sin(T * 1.1 + Double(i)) * 5, k: min(u * 0.075, 40), t: T + Double(i), shadow: false) }
        for i in 0..<count { friends[i].draw(ctx, seat(i).x, ty, k: k, t: T); hat(ctx, i) }
        // 식탁보
        N1.fill(ctx, CGRect(x: -BLEED, y: ty, width: W + BLEED * 2, height: H - ty + BLEED), N1.c(0xfff3f0))
        var sx = -BLEED + 10.0; while sx < W + BLEED { N1.fill(ctx, CGRect(x: sx, y: ty, width: 26, height: H - ty + BLEED), N1.c(0xf7a3b5, 0.16)); sx += 64 }
        N1.fill(ctx, CGRect(x: -BLEED, y: ty, width: W + BLEED * 2, height: 9), .white); N1.fill(ctx, CGRect(x: -BLEED, y: ty + 9, width: W + BLEED * 2, height: 5), .black.opacity(0.05))
        for i in 0..<10 { itemDraw(ctx, i) }
        stand(ctx)
        if mode == 3, modeT > 1.3 {                                         // 잘려서 친구들에게
            for i in 0..<count {
                let e = N1.ease((modeT - 2.0 - Double(i) * 0.08) / 0.55), x0 = -1 + 2 * Double(i) / Double(count), x1 = x0 + 2 / Double(count)
                guard e < 1 else { continue }
                let mid = cake.x + (x0 + x1) / 2 * cw / 2, f = face(i), sp = (modeT < 2 ? min(1, (modeT - 1.3) / 0.3) : 1) * (Double(i) - Double(count - 1) / 2) * 7
                var g = ctx; g.translateBy(x: sp + (f.x - mid) * e, y: (f.y + k * 0.3 - (cake.y - ch / 2)) * e - sin(e * .pi) * 40); g.translateBy(x: mid, y: cake.y - ch / 2); g.scaleBy(x: 1 - e * 0.55, y: 1 - e * 0.55); g.translateBy(x: -mid, y: -(cake.y - ch / 2))
                cakeDraw(g, clip: (x0, x1))
            }
        } else { cakeDraw(ctx, clip: nil) }
        if dim > 0.01 {                                                     // 어둑해진 방, 촛불만 환하다
            ctx.fill(Path(CGRect(x: -BLEED, y: -BLEED, width: W + BLEED * 2, height: H + BLEED * 2)), with: .color(N1.c(0x1f2a4d, 0.42 * dim)))
            for c in candles where c.lit { let w = wick(c); flame(ctx, w, T + Double(c.slot), wind: min(1, wind / 0.55)); ctx.fill(ellipsePath(w.x, w.y - 8, cw * 0.3, cw * 0.3), with: .radialGradient(Gradient(colors: [N1.c(0xffd98a, 0.4 * dim), N1.c(0xffd98a, 0)]), center: CGPoint(x: w.x, y: w.y - 8), startRadius: 2, endRadius: cw * 0.3)) }
        }
        if mode == 2 {                                                      // 후 불라는 귀띔: 옆으로 흐르는 바람 줄
            let ph = (T * 0.8).truncatingRemainder(dividingBy: 1), y = top.y - cw * 0.2
            for j in 0..<3 { let x = cake.x - cw * 0.6 + ph * cw * 1.2 - Double(j) * 26; var p = Path(); p.move(to: CGPoint(x: x, y: y + Double(j - 1) * 14)); p.addQuadCurve(to: CGPoint(x: x + 40, y: y + Double(j - 1) * 14), control: CGPoint(x: x + 20, y: y + Double(j - 1) * 14 - 8)); ctx.stroke(p, with: .color(.white.opacity(0.75 * sin(ph * .pi))), style: StrokeStyle(lineWidth: 6, lineCap: .round)) }
        }
        for c in carries.values where c.moved || c.tool == 9 {
            let q = CGPoint(x: c.p.x, y: c.p.y - cellW * 0.5)
            switch c.tool {
            case 9: match(ctx, CGPoint(x: c.p.x, y: c.p.y - 34), lit: true)
            case 8: candle(ctx, CGPoint(x: q.x, y: q.y + 20), Candle(slot: 0, col: candles.count), T)
            case 5...7: if c.fromItem { deco(ctx, c.tool - 5, q.x, q.y, cw * 0.06, 1.2) }
            case 4: bag(ctx, CGPoint(x: c.p.x + 10, y: c.p.y - cellW * 0.42), tilt: 2.6)
            default: if c.fromItem { spatula(ctx, q, c.tool) }
            }
        }
        sparks.draw(ctx)
    }
    private func hat(_ ctx: GraphicsContext, _ i: Int) {
        let f = face(i), d = ctx.pen(f.x + friends[i].look.x * k * 0.03, f.y - k * 0.5 + friends[i].hop.x * k * 0.1, k: k), c = [Color.coral, .sky, .mustard, .sage, .plum][i % 5]
        let h = d.turned(0.05, 0, 0.12)
        h.p([(-0.26, 0), (0.26, 0), (0, -0.72)], c); h.p([(-0.19, -0.2), (0.19, -0.2), (0.13, -0.36), (-0.13, -0.36)], .white.opacity(0.7)); h.e(0, -0.74, 0.09, 0.09, .white)
    }
    private func stand(_ ctx: GraphicsContext) {
        let c = cake, w = cw
        N1.shadow(ctx, c.x, c.y + w * 0.26, w * 0.4)
        var g = ctx; g.translateBy(x: c.x, y: c.y)
        g.volume(CGRect(x: -w * 0.7, y: 0, width: w * 1.4, height: w * 0.3)) { l in
            let d = Pen(g: l, k: w)
            d.p([(-0.1, 0.06), (0.1, 0.06), (0.16, 0.24), (-0.16, 0.24)], N1.c(0xe9a0a8)); d.e(0, 0.24, 0.24, 0.045, N1.c(0xe9a0a8))
            d.e(0, 0.075, 0.62, 0.115, N1.c(0xe9a0a8)); d.e(0, 0.045, 0.62, 0.105, N1.c(0xfbdde0)); d.e(0, 0.04, 0.5, 0.07, N1.c(0xf7c6cc))
        }
    }
    /// 케이크(옆에서 본 원통). clip이 있으면 그 세로 조각만
    private func cakeDraw(_ ctx: GraphicsContext, clip: (Double, Double)?) {
        let w = cw, h = ch, ry = ry, t = top, base = cake.y, T = clock.T, sq = drop.x * 0.03
        var g = ctx; g.translateBy(x: t.x, y: base); g.scaleBy(x: 1 + sq, y: 1 - sq); g.translateBy(x: -t.x, y: -base)
        g.volume(CGRect(x: t.x - w / 2, y: t.y - ry, width: w, height: h + ry * 2)) { l in
            if let c = clip { l.clip(to: Path(roundedRect: CGRect(x: t.x + c.0 * w / 2, y: t.y - ry - w * 0.4, width: (c.1 - c.0) * w / 2, height: h + ry * 2 + w * 0.4 + 4), cornerRadius: 3)) }
            let sp: [UInt32] = [0xf3d9a0, 0xb07a52, 0xf7c6cc], spD: [UInt32] = [0xe2c07c, 0x94603f, 0xe9a0a8]
            var side = Path(); side.addRect(CGRect(x: t.x - w / 2, y: t.y, width: w, height: h)); side.addEllipse(in: CGRect(x: t.x - w / 2, y: base - ry, width: w, height: ry * 2))
            l.fill(side, with: .color(N1.c(sp[sponge])))
            var sd = l; sd.clip(to: side)
            sd.fill(Path(CGRect(x: t.x - w / 2, y: t.y + h * 0.52, width: w, height: h * 0.11)), with: .color(.white.opacity(0.75)))
            sd.fill(Path(CGRect(x: t.x + w * 0.3, y: t.y, width: w * 0.2, height: h + ry)), with: .color(N1.c(spD[sponge], 0.5)))
            if clip != nil { l.fill(Path(CGRect(x: t.x + (clip?.0 ?? 0) * w / 2, y: t.y, width: 5, height: h + ry)), with: .color(N1.c(spD[sponge]))) }
            l.fill(ellipsePath(t.x, t.y, w / 2, ry), with: .color(N1.c(spD[sponge])))
            let sw = w / 12                                                 // 흘러내린 크림
            for i in 0..<12 where amt[i] > 0.03 {
                let x = t.x - w / 2 + Double(i) * sw, edge = (1 - pow((Double(i) + 0.5) / 6 - 1, 2)).squareRoot() * ry
                let len = edge + amt[i] * h * (0.5 + 0.22 * sin(Double(i) * 2.3))
                l.fill(Path(roundedRect: CGRect(x: x - 0.5, y: t.y - 2, width: sw + 1, height: len + 2), cornerRadius: sw / 2), with: .color(N1.c(Self.frost[col[i]])))
                var e = l; e.clip(to: ellipsePath(t.x, t.y, w / 2, ry)); e.fill(Path(CGRect(x: x - 0.5, y: t.y - ry, width: sw + 1, height: ry * 2)), with: .color(N1.c(Self.frost[col[i]], min(1, amt[i] * 2))))
            }
            if frosted { l.fill(ellipsePath(t.x - w * 0.15, t.y - ry * 0.3, w * 0.2, ry * 0.25), with: .color(.white.opacity(0.3))) }
            for d in decor where d.y > 1 { self.deco(l, d.kind, t.x + d.x * w / 2, t.y + (d.y - 1) * h, w * 0.055 * (1 + d.pop.x * 0.2), 1) }
            for d in decor.filter({ $0.y <= 1 }).sorted(by: { $0.y < $1.y }) { self.deco(l, d.kind, t.x + d.x * w / 2, t.y + d.y * ry - w * 0.02, w * 0.055 * (1 + d.pop.x * 0.2), 1) }
            for c in candles.sorted(by: { $0.slot % 2 > $1.slot % 2 }) { self.candle(l, CGPoint(x: self.wick(c).x, y: t.y + (c.slot % 2 == 0 ? -0.2 : 0.25) * ry + self.drop.x * 4), c, T) }
            for d in dots {                                                 // 가장자리에 짠 크림 방울
                let x = t.x + d.x * w / 2, y = t.y + (1 - d.x * d.x).squareRoot() * ry, s = w * 0.042 * N1.pop(d.pop, 0.25)
                l.fill(ellipsePath(x, y, s, s * 0.8), with: .color(N1.c(0xeedfc4))); l.fill(ellipsePath(x, y - s * 0.2, s * 0.9, s * 0.72), with: .color(.white)); l.fill(ellipsePath(x, y - s * 0.75, s * 0.55, s * 0.5), with: .color(.white)); l.fill(ellipsePath(x, y - s * 1.2, s * 0.25, s * 0.28), with: .color(.white))
            }
        }
    }
    private func candle(_ ctx: GraphicsContext, _ foot: CGPoint, _ c: Candle, _ T: Double) {
        let h = cw * 0.17 * (1 + c.pop.x * 0.1), wd = max(9, cw * 0.036), colr = [Color.coral, .sky, .mustard, .sage, .plum, .coral][c.col % 6]
        var g = ctx; g.translateBy(x: foot.x, y: foot.y)
        g.fill(Path(roundedRect: CGRect(x: -wd / 2, y: -h + 6, width: wd, height: h - 6), cornerRadius: wd / 2), with: .color(colr))
        var s = g; s.clip(to: Path(roundedRect: CGRect(x: -wd / 2, y: -h + 6, width: wd, height: h - 6), cornerRadius: wd / 2))
        for j in 0..<5 { var st = Path(); st.move(to: CGPoint(x: -wd, y: -h + 14 + Double(j) * 12)); st.addLine(to: CGPoint(x: wd, y: -h + 6 + Double(j) * 12)); s.stroke(st, with: .color(.white.opacity(0.75)), lineWidth: 3.5) }
        g.fill(Path(roundedRect: CGRect(x: -1.5, y: -h, width: 3, height: 8), cornerRadius: 1.5), with: .color(.ink))
        if c.lit, dim < 0.5 { flame(ctx, CGPoint(x: foot.x, y: foot.y - h), T + Double(c.slot), wind: min(1, wind / 0.55)) }
    }
    /// wind(0…1): 입김에 불꽃이 옆으로 눕고 작아지며 파르르 떤다
    private func flame(_ ctx: GraphicsContext, _ w: CGPoint, _ t: Double, wind: Double = 0) {
        let s = max(8, cw * 0.034), f = (1 + sin(t * 13) * 0.1) * (1 - 0.3 * wind) + sin(t * 41) * 0.12 * wind, sway = sin(t * 7) * 1.5 + wind * s * (1.5 + 0.6 * sin(t * 29))
        ctx.fill(ellipsePath(w.x, w.y - s * 0.9, s * 2.2, s * 2.2), with: .radialGradient(Gradient(colors: [N1.c(0xffd98a, 0.5), N1.c(0xffd98a, 0)]), center: CGPoint(x: w.x, y: w.y - s * 0.9), startRadius: 1, endRadius: s * 2.2))
        var p = Path(); p.move(to: CGPoint(x: w.x + sway, y: w.y - s * 2.3 * f)); p.addQuadCurve(to: CGPoint(x: w.x, y: w.y + 2), control: CGPoint(x: w.x + s * 1.3, y: w.y - s * 0.3)); p.addQuadCurve(to: CGPoint(x: w.x + sway, y: w.y - s * 2.3 * f), control: CGPoint(x: w.x - s * 1.3, y: w.y - s * 0.3))
        ctx.fill(p, with: .color(N1.c(0xff9a3a))); ctx.fill(ellipsePath(w.x + sway * 0.3, w.y - s * 0.55, s * 0.42, s * 0.7 * f), with: .color(N1.c(0xffe58a)))
    }
    /// 장식: 0 딸기, 1 별사탕, 2 초콜릿
    private func deco(_ ctx: GraphicsContext, _ kind: Int, _ x: Double, _ y: Double, _ q: Double, _ sc: Double) {
        var g = ctx; g.translateBy(x: x, y: y); g.scaleBy(x: sc, y: sc)
        let d = Pen(g: g, k: q)
        switch kind {
        case 0: d.e(0, -0.2, 0.9, 0.8, N1.c(0xdc3545)); d.p([(-0.86, -0.1), (0.86, -0.1), (0, 1.0)], N1.c(0xdc3545)); for (px, py) in [(-0.3, -0.2), (0.3, -0.1), (0, 0.35)] { d.e(px, py, 0.08, 0.1, N1.c(0xfbe08a)) }; d.star(0, -0.9, 0.5, N1.c(0x5fbf7a))
        case 1: d.star(0, 0, 1.15, .mustard); d.star(0, 0, 0.55, N1.c(0xfbe08a))
        default: d.e(0, 0.2, 0.9, 0.6, N1.c(0x74482d)); d.e(0, 0, 0.85, 0.62, N1.c(0x94603f)); d.p([(-0.4, -0.4), (0.4, -0.4), (0.1, -1.05)], N1.c(0x94603f)); d.e(-0.3, -0.15, 0.2, 0.1, .white.opacity(0.3), -0.5)
        }
    }
    private func spatula(_ ctx: GraphicsContext, _ p: CGPoint, _ c: Int) {
        var g = ctx; g.translateBy(x: p.x, y: p.y); g.rotate(by: .radians(-0.4))
        g.volume(CGRect(x: -30, y: -60, width: 60, height: 90)) { l in
            N1.rr(l, -5, -62, 10, 50, 5, N1.c(0xc99a62)); N1.rr(l, -15, -18, 30, 44, 12, N1.c(0xe3eaee)); N1.rr(l, -15, 2, 30, 24, 12, N1.c(Self.frost[c]))
        }
    }
    private func bag(_ ctx: GraphicsContext, _ p: CGPoint, tilt: Double) {
        let s = cellW * 0.8
        var g = ctx; g.translateBy(x: p.x, y: p.y); g.rotate(by: .radians(tilt))
        g.volume(CGRect(x: -s / 2, y: -s / 2, width: s, height: s)) { l in
            let d = Pen(g: l, k: s)
            d.p([(-0.3, 0.2), (0.3, 0.2), (0.06, -0.42), (-0.06, -0.42)], .white); d.e(0, 0.2, 0.3, 0.16, .white); d.p([(-0.2, 0.3), (0.2, 0.3), (0.06, 0.52), (-0.06, 0.52)], N1.c(0xe3eaee)); d.r(-0.1, 0.44, 0.2, 0.08, 0.03, .coral)
            d.p([(-0.06, -0.38), (0.06, -0.38), (0, -0.56)], N1.c(0xaebbc2)); d.e(-0.1, 0.05, 0.05, 0.14, N1.c(0xe3eaee), 0.3)
        }
    }
    private func match(_ ctx: GraphicsContext, _ tip: CGPoint, lit: Bool) {
        var g = ctx; g.translateBy(x: tip.x, y: tip.y); g.rotate(by: .radians(0.5))
        g.fill(Path(roundedRect: CGRect(x: -3, y: 0, width: 6, height: 62), cornerRadius: 3), with: .color(N1.c(0xddb987))); g.fill(ellipsePath(0, 2, 5.5, 7), with: .color(.coral))
        if lit { flame(ctx, CGPoint(x: tip.x, y: tip.y - 2), clock.T * 1.3) }
    }
    private func itemDraw(_ ctx: GraphicsContext, _ i: Int) {
        let c = item(i), s = cellW * 0.82, on = tool == i && mode == 0, T = clock.T
        let lift = (on ? 5.0 : 0) + (toolPop[i] < 0.4 ? sin(toolPop[i] / 0.4 * .pi) * 12 : 0)
        if on { N1.glow(ctx, c.x, c.y + s * 0.1, s * 0.8, t: T, col: .white) }
        N1.shadow(ctx, c.x, c.y + s * 0.42, s * 0.42)
        let away = carries.values.contains { $0.tool == i && ($0.moved || i == 9) && $0.fromItem }
        var g = ctx; g.translateBy(x: c.x, y: c.y - lift)
        switch i {
        case 0...3:
            g.volume(CGRect(x: -s / 2, y: -s / 2, width: s, height: s)) { l in
                let d = Pen(g: l, k: s)
                d.p([(-0.4, -0.12), (0.4, -0.12), (0.32, 0.4), (-0.32, 0.4)], N1.c(0xe3eaee)); d.p([(-0.4, -0.12), (0.26, -0.12), (0.2, 0.4), (-0.32, 0.4)], .white); d.r(-0.36, 0.06, 0.72, 0.14, 0, N1.c(Self.frostD[i]))
                d.e(0, -0.12, 0.4, 0.13, N1.c(Self.frostD[i])); d.e(0, -0.16, 0.36, 0.13, N1.c(Self.frost[i])); d.e(0.04, -0.26, 0.2, 0.1, N1.c(Self.frost[i])); d.e(0.06, -0.34, 0.09, 0.06, N1.c(Self.frost[i]))
            }
        case 4: if !away { bag(ctx, CGPoint(x: c.x, y: c.y - lift), tilt: 0.5) }
        case 5...7:
            N1.plate(g, 0, s * 0.2, s * 0.46, col: N1.c(0xfbdde0))
            for (j, q) in [(-0.18, 0.1), (0.16, 0.12), (0.0, -0.06)].enumerated() { deco(g, i - 5, q.0 * s, q.1 * s, s * 0.14, 1 + sin(T * 1.5 + Double(j)) * 0.03) }
        case 8:
            g.volume(CGRect(x: -s / 2, y: -s / 2, width: s, height: s)) { l in
                for j in 0..<4 { self.candle(l, CGPoint(x: (Double(j) - 1.5) * s * 0.17, y: s * 0.28 - Double(j % 2) * 5), Candle(slot: 9, col: j), 0) }
                N1.rr(l, -s * 0.42, s * 0.08, s * 0.84, s * 0.34, 8, N1.c(0x8fc7e0)); N1.rr(l, -s * 0.42, s * 0.08, s * 0.84, 7, 3, N1.c(0xb4dcee)); Pen(g: l, k: s).star(0, 0.27, 0.1, .white)
            }
        default:
            g.volume(CGRect(x: -s / 2, y: -s / 2, width: s, height: s)) { l in
                N1.rr(l, -s * 0.4, -s * 0.1, s * 0.8, s * 0.46, 7, N1.c(0x4a6fa5)); N1.rr(l, -s * 0.4, -s * 0.1, s * 0.8, s * 0.12, 4, N1.c(0x35548a)); N1.rr(l, -s * 0.3, s * 0.12, s * 0.6, s * 0.16, 4, N1.c(0xfbe08a))
                var f = Path(); f.move(to: CGPoint(x: 0, y: s * 0.13)); f.addQuadCurve(to: CGPoint(x: 0, y: s * 0.27), control: CGPoint(x: s * 0.1, y: s * 0.22)); f.addQuadCurve(to: CGPoint(x: 0, y: s * 0.13), control: CGPoint(x: -s * 0.1, y: s * 0.22)); l.fill(f, with: .color(.coral))
            }
            if !away { match(ctx, CGPoint(x: c.x + s * 0.12, y: c.y - lift - s * 0.5), lit: false) }
        }
    }

    // MARK: 손
    func touch(_ id: Int, _ ph: TouchPhase, _ p: CGPoint) {
        switch ph {
        case .began:
            if mode == 1 || mode == 2 {
                if let c = candles.first(where: { $0.lit && hypot(p.x - wick($0).x, p.y - wick($0).y + 10) < 34 }) { blow(wick(c).x); if mode == 1 { mode = 2; modeT = 0 }; return }
                carries[id] = Carry(tool: -1, p: p, start: p, last: p, t0: clock.T); S.tick(2); Haptic.buzz(3); return
            }
            guard mode == 0 else { tapFriend(p); return }
            for i in 0..<10 where hypot(p.x - item(i).x, p.y - item(i).y) < cellW * 0.56 {
                tool = i; toolPop[i] = 0; led = 9
                carries[id] = Carry(tool: i, p: p, start: p, last: p, fromItem: true)
                if i < 4 { S.wood(PENTA[3 + i], 0.5); S.squish(0.3) } else if i == 9 { S.cymbal(0.08); S.tick(4) } else { S.glass(PENTA[i], 0.5) }; S.click(false); Haptic.buzz(6); return
            }
            if onCake(p) {
                if candles.contains(where: { $0.lit }), let c = candles.first(where: { $0.lit && hypot(p.x - wick($0).x, p.y - wick($0).y + 10) < 26 }), tool != 9 { blow(wick(c).x); return }
                carries[id] = Carry(tool: tool, p: p, start: p, last: p, t0: clock.T); apply(tool, p, dist: 0, tap: true); return
            }
            tapFriend(p)
        case .moved:
            guard var c = carries[id] else { return }
            let dist = hypot(p.x - c.last.x, p.y - c.last.y)
            if hypot(p.x - c.start.x, p.y - c.start.y) > 12 { c.moved = true }
            if c.tool == -1 {                                               // 휙 쓸면 후
                let speed = hypot(p.x - c.start.x, p.y - c.start.y) / max(0.02, clock.T - c.t0)
                if speed > 420, abs(p.x - c.start.x) > 40, abs(p.y - (top.y - cw * 0.1)) < cw * 0.5 { blow(p.x); if mode == 1 { mode = 2; modeT = 0 } }
            }
            c.p = p; c.last = p; carries[id] = c
            if c.tool >= 0, c.tool <= 7, !c.fromItem || c.tool <= 4 { apply(c.tool, c.fromItem ? CGPoint(x: p.x, y: p.y - cellW * 0.4) : p, dist: dist, tap: false) }
        case .ended:
            guard let c = carries.removeValue(forKey: id) else { return }
            let lifted = CGPoint(x: p.x, y: p.y - cellW * 0.5)
            if c.tool >= 5, c.tool <= 7, c.fromItem, c.moved { apply(c.tool, lifted, dist: 0, tap: true) }
            if c.tool == 8, c.fromItem { if !c.moved || onCake(lifted, 40) { addCandle() } }
            if c.tool == 9, !c.moved, c.fromItem, candles.contains(where: { !$0.lit }) { autoLight = 0.2 }   // 성냥갑을 톡: 차례로 붙여 준다
        }
    }
    private func tapFriend(_ p: CGPoint) {
        for i in 0..<count where hypot(p.x - face(i).x, p.y - face(i).y) < k * 1.1 { friends[i].hop.kick(-2.5); friends[i].joy = 0.6; N1.voice(friends[i].kind); Haptic.buzz(5); return }
        N1.poke(&sparks, p)
    }
}

extension Play {
    static let birthday = Play(id: "birthday", name: "생일 케이크", hint: "케이크를 꾸미고 촛불을 켜요.", make: { BirthdayPlay() }) { g, t in
        let d = g.pen(50, 86, k: 34)
        d.p([(-0.12, -0.3), (0.12, -0.3), (0.2, 0), (-0.2, 0)], Color(hex: 0xe9a0a8)); d.e(0, -0.32, 0.92, 0.12, Color(hex: 0xfbdde0))
        d.r(-0.72, -1.05, 1.44, 0.7, 0.1, Color(hex: 0xf3d9a0)); d.e(0, -0.36, 0.72, 0.1, Color(hex: 0xf3d9a0)); d.r(-0.72, -0.76, 1.44, 0.08, 0, .white)
        for i in 0..<6 { d.r(-0.72 + Double(i) * 0.24, -1.08, 0.245, 0.24 + 0.12 * abs(sin(Double(i) * 2.3)), 0.12, Color(hex: 0xf7a3b5)) }
        d.e(0, -1.06, 0.72, 0.11, Color(hex: 0xf7a3b5))
        for (i, x) in [-0.42, 0.0, 0.42].enumerated() {
            d.r(x - 0.05, -1.5, 0.1, 0.44, 0.05, [Color.sky, .mustard, .sage][i])
            let f = 1 + sin(t * 9 + Double(i) * 2) * 0.15
            d.e(x, -1.64, 0.09, 0.15 * f, Color(hex: 0xff9a3a)); d.e(x, -1.6, 0.045, 0.08 * f, Color(hex: 0xffe58a))
        }
        for x in [-0.56, -0.2, 0.2, 0.56] { d.e(x, -0.98, 0.08, 0.07, .white) }
    }
}
