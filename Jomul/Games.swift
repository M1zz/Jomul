import SwiftUI

/// 이웃 마을의 놀이 — 자유 놀이(무대) 말고도, 놀이터마다 다른 놀이가 있다.
/// 1 야바위(컵 섞기), 2 밥 주기(먹고 싶은 것 골라 주기), 3 따라 치는 악기, 4 숨바꼭질.
/// 주인공과 소품은 그 놀이터(무대)에서 가져오므로 마을마다 모습이 다르다. 틀려도 벌은 없고, 맞히면 다음 판이 조금 어려워진다.
final class GameModel: ObservableObject, ToyModel {
    /// 놀이터 번호 → 놀이 종류(0은 자유 놀이). 마을마다 시작이 달라 골고루 섞인다.
    static func kind(_ i: Int) -> Int {
        guard let vi = Stages.villages.firstIndex(where: { $0.homes.contains(i) }) else { return 0 }
        return (i - Stages.villages[vi].homes.lowerBound + vi) % 5
    }
    private static let animals: Set<K> = [.crab, .snail, .squirrel, .frog, .duck, .bear, .penguin, .deer, .turtle, .sheep, .chick, .dino, .robot, .alien, .owl, .octopus, .ghost, .snowman]
    private struct Bit { var kind: Int; var x: Double, y: Double, vx: Double, vy: Double; var t = 0.0; var life: Double; var c: Color }
    private struct Hider { var spot: Int; var found = false; var peek = 0.0; var x = 0.0, y = 0.0; var foundT = 0.0 }

    private(set) var index = 0
    private var stage = Stages.all[0]
    private var mode = 1, village = 0
    private var actor = K.chick
    private var decor: [K] = []
    private var bits: [Bit] = []
    private var W = 0.0, H = 0.0, T = 0.0, last = 0.0
    private var round = 0, doneT = -1.0
    // 야바위
    private var order = [0, 1, 2]                 // 자리 → 컵. 주인공은 늘 0번 컵 아래
    private var lift = [0.0, 0.0, 0.0], liftTo = [0.0, 0.0, 0.0], hold = [0.0, 0.0, 0.0]
    private var swaps: [(Int, Int)] = [], swapT = 0.0, swapD = 0.5, cphase = 0, ct = 0.0
    // 밥 주기
    private var tray: [K] = [], want = 0, fed = 0, chomp = 9.0, shake = 9.0
    private var fly: (i: Int, t: Double)?
    // 악기
    private var song: [Int] = [], pos = 0, hop = [9.0, 9.0, 9.0, 9.0, 9.0], dance = 9.0
    private var noteKind = K.star
    // 숨바꼭질
    private var spots: [K] = [], hiders: [Hider] = [], rustle = [9.0, 9.0, 9.0, 9.0, 9.0]

    init() { load(Int(ProcessInfo.processInfo.environment["JOMUL_TRIP"] ?? "") ?? 0) }

    private var u: Double { min(W, H) }
    private var hz: Double { H * 0.6 }

    func load(_ i: Int) {
        index = clamp(i, 0, Stages.all.count - 1)
        stage = Stages.all[index]
        mode = Self.kind(index)
        village = Stages.villages.firstIndex { $0.homes.contains(index) } ?? 0
        let land = stage.props.map { $0.kind }.filter { !$0.floats }
        let near = Stages.villages[village].homes.flatMap { Stages.all[$0].props.map { $0.kind } }
        actor = land.first { Self.animals.contains($0) } ?? near.first { Self.animals.contains($0) } ?? .chick
        var things: [K] = []
        for kd in land + near.filter({ !$0.floats }) where !Self.animals.contains(kd) && !things.contains(kd) && kd != .pond && kd != .cave { things.append(kd) }
        if things.isEmpty { things = [.rock, .tree] }
        decor = things
        let ringers: [K] = [.shell, .mushroom, .flower, .pumpkin, .egg, .donut, .icecream, .gift, .coral, .cactus, .igloo, .starfish]
        noteKind = ringers.first { things.contains($0) } ?? .mushroom
        round = 0; doneT = -1; bits = []
        newRound()
    }

    private func newRound() {
        switch mode {
        case 1:
            order = [0, 1, 2].shuffled(); lift = [0, 0, 0]; liftTo = [1, 0, 0]; hold = [0, 0, 0]; cphase = 0; ct = 0
            swapD = max(0.26, 0.56 - Double(round) * 0.05)
            swaps = (0..<min(8, 3 + round)).map { _ in let a = Int.random(in: 0...2); return (a, (a + Int.random(in: 1...2)) % 3) }
            swapT = 0
        case 2:
            var pool: [K] = [.bread, .donut, .icecream, .pumpkin, .mushroom, .cake, .egg, .flower]
            if stage.mode == 1 { pool += [.shell, .starfish] }
            tray = Array(pool.shuffled().prefix(4)); want = Int.random(in: 0..<4); fly = nil
        case 3:
            let songs = [[0, 1, 2, 3, 4, 3, 2, 1, 0, 2, 4], [2, 2, 3, 4, 4, 3, 2, 1, 0, 0, 1, 2], [4, 2, 3, 1, 2, 0, 1, 2, 3, 4], [0, 2, 1, 3, 2, 4, 3, 1, 0], [4, 4, 3, 2, 3, 4, 2, 0, 1, 2, 0]]
            song = songs[(round + index) % songs.count]; pos = 0
        default:
            spots = (0..<5).map { decor[$0 % min(decor.count, 3)] }
            let picks = Array((0..<5).shuffled().prefix(min(4, 2 + round)))
            hiders = picks.map { Hider(spot: $0) }
        }
    }

    private func celebrate() {
        guard doneT < 0 else { return }
        doneT = 0
        for (i, n) in [0, 2, 4, 7, 9].enumerated() { DispatchQueue.main.asyncAfter(deadline: .now() + Double(i) * 0.1) { S.glass(PENTA[n], 0.6) } }
        for j in 0..<16 { let a = Double(j) / 16 * TAU; bits.append(Bit(kind: 0, x: W / 2, y: H * 0.45, vx: cos(a) * 260, vy: sin(a) * 260 - 120, life: 1.3, c: [Color.mustard, .coral, .sky, .sage][j % 4])) }
        Haptic.buzz(12)
        World.shared.add(8)
    }

    func tick(_ date: Date, _ size: CGSize) {
        W = Double(size.width); H = Double(size.height)
        let now = date.timeIntervalSinceReferenceDate, dt = last == 0 ? 0 : min(0.04, now - last)
        last = now; T += dt
        for i in bits.indices { bits[i].t += dt; bits[i].vy += (bits[i].kind == 1 ? 0 : 500) * dt; bits[i].x += bits[i].vx * dt; bits[i].y += bits[i].vy * dt }
        bits.removeAll { $0.t > $0.life }
        if doneT >= 0 { doneT += dt; if doneT > 2.6 { doneT = -1; round += 1; newRound() } }
        chomp += dt; shake += dt; dance += dt
        for i in 0..<5 { hop[i] += dt; rustle[i] += dt }
        switch mode {
        case 1:
            for c in 0..<3 {
                lift[c] += (liftTo[c] - lift[c]) * min(1, dt * 9)
                if hold[c] > 0 { hold[c] -= dt; if hold[c] <= 0, c != 0 || doneT < 0 { liftTo[c] = 0 } }
            }
            ct += dt
            if cphase == 0, ct > 1.4 { liftTo[0] = 0; cphase = 1; ct = 0; S.knock(.wood, 0.4) }
            else if cphase == 1, ct > 0.5 { cphase = 2; swapT = 0 }
            else if cphase == 2 {
                if swaps.isEmpty { cphase = 3 }
                else {
                    swapT += dt / swapD
                    if swapT >= 1 { let s = swaps.removeFirst(); order.swapAt(s.0, s.1); swapT = 0; S.tick(order[s.0] + 2) }
                }
            }
        case 2:
            if var f = fly {
                f.t += dt / 0.36; fly = f
                if f.t >= 1 {
                    fly = nil; chomp = 0; fed += 1; S.crunch(0.8); Haptic.buzz(7)
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.22) { S.crunch(0.6) }
                    for j in 0..<3 { bits.append(Bit(kind: 1, x: W / 2 + Double(j - 1) * 22, y: H * 0.66 - u * 0.44, vx: Double(j - 1) * 16, vy: -50, life: 1.3, c: .coral)) }
                    World.shared.add(3)
                    if fed % 4 == 0 { celebrate() } else { var n = Int.random(in: 0..<4); if n == want { n = (n + 1) % 4 }; want = n }
                }
            }
        case 4:
            for i in hiders.indices {
                var h = hiders[i]
                if h.found {
                    h.foundT += dt
                    let tx = W * (0.5 + (Double(i) - Double(hiders.count - 1) / 2) * 0.2), ty = H * 0.93
                    h.x += (tx - h.x) * min(1, dt * 5); h.y += (ty - h.y) * min(1, dt * 5)
                } else {
                    let slow = 1.1 - min(0.5, Double(round) * 0.1)
                    h.peek += ((sin(T * slow + Double(i) * 2.1) > 0.55 ? 1 : 0) - h.peek) * min(1, dt * 6)
                }
                hiders[i] = h
            }
        default: break
        }
    }

    // MARK: 자리

    private func cupX(_ slot: Int) -> Double { W * (0.2 + 0.3 * Double(slot)) }
    private func cupAt(_ c: Int) -> CGPoint {
        let slot = order.firstIndex(of: c) ?? 0
        var x = cupX(slot), y = H * 0.7
        if cphase == 2, let s = swaps.first, slot == s.0 || slot == s.1 {
            let other = slot == s.0 ? s.1 : s.0, p = swapT * swapT * (3 - 2 * swapT)
            x += (cupX(other) - x) * p; y += (slot == s.0 ? -1 : 1) * sin(p * .pi) * u * 0.07
        }
        return CGPoint(x: x, y: y - lift[c] * u * 0.24)
    }
    private func trayAt(_ i: Int) -> CGPoint { CGPoint(x: W * (0.17 + 0.22 * Double(i)), y: H * 0.9) }
    private func noteAt(_ i: Int) -> CGPoint { CGPoint(x: W * (0.13 + 0.185 * Double(i)), y: H * (0.8 + (i % 2 == 0 ? 0 : 0.035))) }
    private func noteK(_ i: Int) -> Double { u * (0.095 - 0.009 * Double(i)) }
    private func spotAt(_ i: Int) -> CGPoint { CGPoint(x: W * (0.12 + 0.19 * Double(i)), y: hz + (H - hz) * (i % 2 == 0 ? 0.28 : 0.55)) }

    // MARK: 그리기

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        ctx.fill(Path(CGRect(x: -BLEED, y: -BLEED, width: W + BLEED * 2, height: H + BLEED * 2)), with: .linearGradient(
            Gradient(colors: [Color(hex: stage.sky.0), Color(hex: stage.sky.1)]), startPoint: CGPoint(x: 0, y: -BLEED), endPoint: CGPoint(x: 0, y: hz)))
        if stage.night || stage.mode == 2 {
            for i in 0..<40 { ctx.fill(ellipsePath((Double(i) * 0.618).truncatingRemainder(dividingBy: 1) * W, (Double(i) * 0.371).truncatingRemainder(dividingBy: 1) * hz, 1.8, 1.8), with: .color(.white.opacity(0.4 + 0.5 * abs(sin(T + Double(i)))))) }
        }
        var hill = Path()
        hill.move(to: CGPoint(x: -BLEED, y: hz)); hill.addQuadCurve(to: CGPoint(x: W + BLEED, y: hz - H * 0.04), control: CGPoint(x: W * 0.4, y: hz - H * 0.16))
        hill.addLine(to: CGPoint(x: W + BLEED, y: hz + 8)); hill.addLine(to: CGPoint(x: -BLEED, y: hz + 8)); hill.closeSubpath()
        ctx.fill(hill, with: .color(Color(hex: stage.ground.1, opacity: 0.5)))
        var land = Path()
        land.move(to: CGPoint(x: -BLEED, y: hz + 6)); land.addQuadCurve(to: CGPoint(x: W + BLEED, y: hz + 6), control: CGPoint(x: W / 2, y: hz - u * 0.035))
        land.addLine(to: CGPoint(x: W + BLEED, y: H + BLEED)); land.addLine(to: CGPoint(x: -BLEED, y: H + BLEED)); land.closeSubpath()
        ctx.fill(land, with: .color(Color(hex: stage.ground.0)))
        if mode != 4 {   // 뒤쪽 풍경
            for (i, x) in [0.1, 0.9, 0.3, 0.72].prefix(mode == 3 ? 2 : 4).enumerated() {
                thing(ctx, decor[i % decor.count], W * x, hz + (H - hz) * (i < 2 ? 0.1 : 0.03), u * (i < 2 ? 0.1 : 0.07), on: stage.night)
            }
        }
        switch mode {
        case 1: cups(ctx)
        case 2: feed(ctx)
        case 3: music(ctx)
        default: seek(ctx)
        }
        if stage.night { ctx.fill(Path(CGRect(x: -BLEED, y: hz - 10, width: W + BLEED * 2, height: H + BLEED)), with: .color(Color(hex: 0x1b2647, opacity: 0.16))) }
        for b in bits {
            let o = clamp(1 - b.t / b.life, 0, 1)
            var g = ctx; g.translateBy(x: b.x, y: b.y)
            if b.kind == 1 {
                let s = 8.0 + min(1, b.t * 5) * 4
                g.fill(Pen(g: g, k: s).path([(-1, 0.2), (1, 0.2), (0, 1.3)]), with: .color(b.c.opacity(o)))
                for sg in [-1.0, 1.0] { g.fill(ellipsePath(sg * s * 0.5, 0, s * 0.56, s * 0.56), with: .color(b.c.opacity(o))) }
            } else if b.kind == 2 { g.fill(ellipsePath(0, 0, 6, 3.5, b.t * 5), with: .color(b.c.opacity(o))) }
            else { Pen(g: g, k: 11).star(0, 0, 1, b.c.opacity(o), b.t * 4) }
        }
    }

    private func thing(_ ctx: GraphicsContext, _ kd: K, _ x: Double, _ y: Double, _ k: Double, a: Double = 0, on: Bool = false, flip: Bool = false, sx: Double = 1, sy: Double = 1) {
        ctx.fill(ellipsePath(x, y + k * 0.04, k * 0.8, k * 0.16), with: .color(.black.opacity(0.13)))
        var g = ctx
        g.translateBy(x: x, y: y); g.scaleBy(x: (flip ? -1 : 1) * sx, y: sy)
        g.volume(CGRect(x: -k * 1.3, y: -k * 2.3, width: k * 2.6, height: k * 2.6)) { Things.draw($0, kd, k: k, a: a, on: on, t: T) }
    }

    private func cups(_ ctx: GraphicsContext) {
        let ck = u * 0.14
        // 탁자
        ctx.fill(Path(roundedRect: CGRect(x: W * 0.04, y: H * 0.7 - ck * 0.25, width: W * 0.92, height: ck * 0.9), cornerRadius: ck * 0.3), with: .color(Color(hex: 0xb58a58)))
        ctx.fill(Path(roundedRect: CGRect(x: W * 0.04, y: H * 0.7 - ck * 0.35, width: W * 0.92, height: ck * 0.8), cornerRadius: ck * 0.3), with: .color(.maple))
        let win = doneT >= 0
        for c in [0, 1, 2].sorted(by: { cupAt($0).y + lift[$0] * u < cupAt($1).y + lift[$1] * u }) {
            let p = cupAt(c), gy = Double(p.y) + lift[c] * u * 0.24
            if c == 0, lift[0] > 0.03 {
                let hopY = win ? abs(sin(doneT * 9)) * u * 0.05 : 0
                thing(ctx, actor, p.x, gy + ck * 0.1 - hopY, u * 0.07)
            }
            ctx.fill(ellipsePath(p.x, gy + ck * 0.12, ck * 0.8 * (1 - lift[c] * 0.4), ck * 0.14), with: .color(.black.opacity(0.14)))
            var g = ctx; g.translateBy(x: p.x, y: Double(p.y) + ck * 0.12)
            if cphase == 3, !win { g.rotate(by: .radians(sin(T * 3 + Double(c) * 2) * 0.025)) }
            g.volume(CGRect(x: -ck, y: -ck * 1.8, width: ck * 2, height: ck * 2)) { l in
                let d = Pen(g: l, k: ck)
                d.p([(-0.78, 0), (0.78, 0), (0.56, -1.5), (-0.56, -1.5)], .coral)
                d.p([(-0.71, -0.45), (0.71, -0.45), (0.67, -0.72), (-0.67, -0.72)], .cream)
                d.e(0, -1.5, 0.56, 0.11, Color(hex: 0xc9503c)); d.e(0, 0, 0.78, 0.1, Color(hex: 0xc9503c))
                d.star(0, -1.05, 0.2, .mustard)
            }
        }
        if cphase == 3, !win {   // 골라 보라는 물음표 대신 통통 뛰는 별
            var g = ctx; g.translateBy(x: W / 2, y: H * 0.34 + sin(T * 4) * 6)
            Pen(g: g, k: u * 0.045).star(0, 0, 1, .mustard, sin(T * 2) * 0.3)
        }
    }

    private func feed(_ ctx: GraphicsContext) {
        let k = u * 0.2 * (1 + 0.025 * Double(fed % 4)), ax = W / 2 + (shake < 0.4 ? sin(shake * 34) * 9 : 0), ay = H * 0.7
        let bite = chomp < 0.55 ? sin(chomp * 22) * 0.07 : 0, joy = doneT >= 0 ? abs(sin(doneT * 8)) * u * 0.05 : 0
        thing(ctx, actor, ax, ay - joy, k, sx: 1 + bite, sy: 1 - bite)
        // 먹고 싶은 것(생각 풍선)
        if fly == nil, doneT < 0, chomp > 0.6 {
            let bx = W / 2 + k * 1.25, by = ay - k * 2.0, r = u * 0.085 * (1 + 0.04 * sin(T * 3))
            for (dx, dy, s) in [(-0.9, 1.25, 0.14), (-0.62, 0.95, 0.22)] { ctx.fill(ellipsePath(bx + dx * r, by + dy * r, r * s, r * s), with: .color(.white)) }
            ctx.fill(ellipsePath(bx, by, r, r * 0.92), with: .color(.white))
            var g = ctx; g.translateBy(x: bx, y: by + r * 0.5)
            Things.draw(g, tray[want], k: r * 0.5, a: 0, on: false, t: T)
        }
        // 밥상
        ctx.fill(Path(roundedRect: CGRect(x: W * 0.03, y: H * 0.9 - u * 0.11, width: W * 0.94, height: u * 0.17), cornerRadius: u * 0.05), with: .color(Color(hex: 0xb58a58)))
        ctx.fill(Path(roundedRect: CGRect(x: W * 0.03, y: H * 0.9 - u * 0.12, width: W * 0.94, height: u * 0.16), cornerRadius: u * 0.05), with: .color(.maple))
        for i in tray.indices {
            let p = trayAt(i), fk = u * 0.055
            ctx.fill(ellipsePath(p.x, p.y - fk * 0.3, fk * 1.25, fk * 0.5), with: .color(.white))
            if let f = fly, f.i == i {
                let q = f.t, x = Double(p.x) + (W / 2 - Double(p.x)) * q, y = Double(p.y) + (ay - k * 0.9 - Double(p.y)) * q - sin(q * .pi) * u * 0.12
                var g = ctx; g.translateBy(x: x, y: y)
                Things.draw(g, tray[i], k: fk * (1 - q * 0.3), a: 0, on: false, t: T)
            } else {
                var g = ctx; g.translateBy(x: p.x, y: Double(p.y) + sin(T * 3 + Double(i)) * 1.5)
                g.volume(CGRect(x: -fk * 1.3, y: -fk * 2.3, width: fk * 2.6, height: fk * 2.6)) { Things.draw($0, tray[i], k: fk, a: 0, on: false, t: T) }
            }
        }
    }

    private func music(_ ctx: GraphicsContext) {
        // 지휘하는 주인공: 음마다 폴짝
        let jump = dance < 0.3 ? sin(dance / 0.3 * .pi) * u * 0.06 : 0, joy = doneT >= 0 ? abs(sin(doneT * 8)) * u * 0.06 : 0
        thing(ctx, actor, W / 2, H * 0.6 - jump - joy, u * 0.12)
        // 남은 가락(점)
        for i in song.indices {
            let x = W / 2 + (Double(i) - Double(song.count - 1) / 2) * u * 0.045, done = i < pos
            ctx.fill(ellipsePath(x, H * 0.66 + u * 0.03, done ? 5 : 3.5, done ? 5 : 3.5), with: .color(done ? Color.mustard : Color.ink.opacity(0.25)))
        }
        // 받침 나무
        ctx.fill(Path(roundedRect: CGRect(x: W * 0.03, y: H * 0.8 - u * 0.01, width: W * 0.94, height: u * 0.09), cornerRadius: u * 0.03), with: .color(.beech))
        for i in 0..<5 {
            let p = noteAt(i), k = noteK(i), target = doneT < 0 && pos < song.count && song[pos] == i
            if target { ctx.fill(ellipsePath(p.x, Double(p.y) - k * 0.8, k * (1.35 + 0.12 * sin(T * 6)), k * (1.35 + 0.12 * sin(T * 6))), with: .color(.white.opacity(0.75))) }
            let h = hop[i] < 0.35 ? sin(hop[i] / 0.35 * .pi) : 0
            thing(ctx, noteKind, p.x, Double(p.y) - h * k * 0.5, k, a: hop[i] < 1 ? hop[i] : 0, on: target, sx: 1 + h * 0.1, sy: 1 - h * 0.1)
            ctx.fill(ellipsePath(p.x, Double(p.y) + u * 0.035, 6, 6), with: .color([Color.coral, .mustard, .sage, .sky, .plum][i]))
        }
    }

    private func seek(_ ctx: GraphicsContext) {
        for i in (0..<5).sorted(by: { spotAt($0).y < spotAt($1).y }) {
            let p = spotAt(i), k = u * 0.12
            for (n, h) in hiders.enumerated() where h.spot == i && !h.found {
                let side = n % 2 == 0 ? 1.0 : -1.0
                thing(ctx, actor, Double(p.x) + side * h.peek * k * 0.85, Double(p.y) - 2, u * 0.065, flip: side > 0)
            }
            let r = rustle[i] < 0.4 ? sin(rustle[i] * 40) * 0.06 * (1 - rustle[i] / 0.4) : 0
            thing(ctx, spots[i], p.x, p.y, k, sx: 1 + r, sy: 1 - r)
        }
        for h in hiders where h.found {
            thing(ctx, actor, h.x, h.y - abs(sin(h.foundT * 6)) * u * 0.03 * max(0.3, 1 - h.foundT / 3), u * 0.075)
        }
        // 아직 숨어 있는 친구 수
        let left = hiders.filter { !$0.found }.count
        for i in 0..<left { ctx.fill(ellipsePath(W / 2 + (Double(i) - Double(left - 1) / 2) * 20, hz - u * 0.3, 6, 6), with: .color(.white.opacity(0.85))) }
    }

    // MARK: 손가락

    func touch(_ id: Int, _ phase: TouchPhase, _ pt: CGPoint) {
        guard phase == .began, doneT < 0 else { return }
        let x = Double(pt.x), y = Double(pt.y)
        switch mode {
        case 1:
            guard cphase == 3 else { return }
            let ck = u * 0.14
            guard let c = (0..<3).min(by: { abs(Double(cupAt($0).x) - x) < abs(Double(cupAt($1).x) - x) }), abs(Double(cupAt(c).x) - x) < ck * 1.1, abs(y - (H * 0.7 - ck * 0.6)) < ck * 1.6 else { return }
            liftTo[c] = 1
            if c == 0 { S.pop(); S.animal(0); celebrate() }
            else { hold[c] = 0.8; S.boing(PENTA[2], 0.5); Haptic.buzz(4) }
        case 2:
            guard fly == nil, let i = tray.indices.first(where: { hypot(x - Double(trayAt($0).x), y - Double(trayAt($0).y) + u * 0.04) < u * 0.1 }) else { return }
            if i == want { fly = (i, 0); S.pop(); Haptic.buzz(5) }
            else { shake = 0; S.boing(PENTA[1], 0.5); Haptic.buzz(3) }
        case 3:
            guard let i = (0..<5).first(where: { hypot(x - Double(noteAt($0).x), y - Double(noteAt($0).y) + noteK($0) * 0.8) < max(44, noteK($0) * 1.3) }) else { return }
            hop[i] = 0; dance = 0
            let f = PENTA[i + 2]
            switch village % 4 { case 0: S.bell(f * 2, 0.6); case 1: S.wood(f, 0.9); case 2: S.pluck(f, 0.8); default: S.glass(f, 0.8) }
            Haptic.buzz(5)
            if pos < song.count, song[pos] == i { pos += 1; if pos == song.count { celebrate() } }
        default:
            guard let i = (0..<5).first(where: { hypot(x - Double(spotAt($0).x), y - Double(spotAt($0).y) + u * 0.1) < u * 0.13 }) else { return }
            let p = spotAt(i)
            if let n = hiders.firstIndex(where: { $0.spot == i && !$0.found }) {
                hiders[n].found = true; hiders[n].x = p.x; hiders[n].y = p.y
                S.pop(); S.animal(0); Haptic.buzz(8)
                for j in 0..<3 { bits.append(Bit(kind: 1, x: Double(p.x) + Double(j - 1) * 18, y: Double(p.y) - u * 0.22, vx: Double(j - 1) * 14, vy: -50, life: 1.2, c: .coral)) }
                World.shared.add(2)
                if hiders.allSatisfy({ $0.found }) { celebrate() }
            } else {
                rustle[i] = 0; S.squish(0.4); Haptic.buzz(3)
                for j in 0..<5 { bits.append(Bit(kind: 2, x: p.x, y: Double(p.y) - u * 0.14, vx: Double(j - 2) * 50, vy: -160, life: 0.8, c: Color(hex: 0x4fb8a0))) }
            }
        }
    }
}

struct GameToy: View {
    @ObservedObject var model: GameModel

    var body: some View {
        ToyCanvas(model: model)
            .accessibilityElement()
            .accessibilityLabel(Text(LocalizedStringKey(Stages.all[model.index].name)))
            .accessibilityHint(Text(LocalizedStringKey(["", "컵 아래 숨은 친구를 찾아요.", "먹고 싶어 하는 것을 골라 줘요.", "빛나는 것을 눌러 노래를 연주해요.", "숨은 친구를 찾아요."][GameModel.kind(model.index)])))
    }
}
