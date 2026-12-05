import SwiftUI

/// 가게 놀이(계산대 장난감): 선반의 먹을거리를 끌어 바구니에 담고, 하나씩 찍개 위로 지나가게 하면 삑 하고 빨간 빛이 번쩍, 계산기 화면에 그림이 쌓인다.
/// 봉투에 넣고 큰 단추를 누르면 서랍이 철컥 튀어나오며 짤랑. 손님이 내놓은 동전을 서랍에 끌어 넣으면 서랍이 닫히고 손님은 봉투를 들고 간다.
/// 모양이 그려진 큼직한 글쇠는 누를 때마다 딸깍 소리가 난다. 손님이 사고 싶은 것은 풍선에 그림으로 보이지만 무엇을 팔아도 좋아한다.
final class MarketPlay: ToyModel {
    private struct Item { var id: Int, kind: Int; var pos: CGPoint; var scanned = false; var place = 0; var finger: Int?; var start = CGPoint.zero, moved = false   // place: 0 손, 1 바구니, 2 계산대 위, 3 날아감
        var a = CGPoint.zero, b = CGPoint.zero, t = 0.0, goal = 0, via = false, pop = N1Spring() }                                   // goal: 0 바구니, 1 봉투, 2 선반으로
    private struct Coin { var pos: CGPoint; var state = 0; var t = 0.0; var a = CGPoint.zero, b = CGPoint.zero; var finger: Int?; var well = 0 }   // 0 날아옴, 1 접시, 2 손, 3 서랍으로, 4 서랍 안

    private var clock = Clock(), sparks = Sparks()
    private var W = 0.0, H = 0.0, started = false
    private var items: [Item] = [], nextId = 0, shelfPop = [Double](repeating: 9, count: 8)
    private var tally: [Int] = [], tallyAge = 9.0, lights: [(shape: Int, age: Double)] = [], bagged = 0, bagBump = N1Spring()
    private var scanFlash = 9.0, keyAge = [Double](repeating: 9, count: 7), drawer = N1Spring(), isOpen = false
    private var coins: [Coin] = [], phase = 0, phaseT = 0.0, endT = -1.0, bagFly = -1.0
    private var friend = N1Friend(2), wish: [Int] = [], served = 0

    // MARK: 자리
    private var u: Double { N1.unit(W, H) }
    private var tall: Bool { H > W || H > 700 }
    private var pad: Bool { N1.pad(W, H) }
    private var counterY: Double { H * (tall ? 0.44 : 0.42) }
    private var q: Double { tall ? clamp(u * 0.1, 34, 48) : 34 }
    private var kinds: Int { pad ? 8 : 6 }
    private var k: Double { min(u * 0.15, (counterY - H * 0.12) / 2.5, 84) }
    private var seat: CGPoint { CGPoint(x: tall ? (pad ? W / 2 - 290 : W * 0.19) : W * 0.47, y: counterY) }
    private var slide: Double {
        if phase == 0 { return -(1 - N1.back(phaseT / 0.7)) * (seat.x + k * 2.2) }
        if phase == 3 { return -N1.ease((phaseT - 0.4) / 0.7) * (seat.x + k * 2.2) }
        return 0
    }
    private var face: CGPoint { CGPoint(x: seat.x + slide, y: counterY - k * 1.42) }
    private func shelf(_ i: Int) -> CGPoint {
        if tall {
            let cols = pad ? 4 : 3, x0 = pad ? W / 2 - 150 : W * 0.36, x1 = pad ? W / 2 + 330 : W - 6, cwid = (x1 - x0) / Double(cols)
            return CGPoint(x: x0 + (Double(i % cols) + 0.5) * cwid, y: counterY - 30 - q - Double(1 - i / cols) * q * 2.55)
        }
        return CGPoint(x: 18 + q + Double(i % 2) * (q * 2 + 12), y: H * (0.3 + 0.27 * Double(i / 2)) - 6)
    }
    private var beltY: Double { tall ? counterY + q * 1.65 : counterY + 72 }
    private var basket: CGPoint { CGPoint(x: tall ? W / 2 - min(W * 0.32, 200) : W * 0.32, y: beltY) }
    private var scanner: CGPoint { CGPoint(x: tall ? W / 2 : W * 0.47, y: beltY + 4) }
    private var bag: CGPoint { CGPoint(x: tall ? W / 2 + min(W * 0.32, 200) : W * 0.615, y: beltY) }
    private var reg: CGRect {
        if tall { let rw = min(W * 0.62, 300), top = beltY + q * 1.5 + 12, rh = min(H - top - 72 - (pad ? H * 0.08 : 0), 230); return CGRect(x: W / 2 + rw * 0.14 - rw / 2, y: top, width: rw, height: rh) }
        let rw = min(W * 0.3, 300), top = counterY + 18
        return CGRect(x: W - rw - 14, y: top, width: rw, height: H - top - 14)
    }
    private var drawerRect: CGRect {
        let r = reg, o = clamp(drawer.x, -0.05, 1.1)
        if tall { let dh = 62.0; return CGRect(x: r.minX + 8, y: r.maxY - dh + 14 + o * (dh - 20), width: r.width - 16, height: dh) }
        let dw = 84.0, dh = min(120, r.height * 0.62)
        return CGRect(x: r.minX - 14 - o * (dw - 22), y: r.maxY - dh - 8, width: dw, height: dh)
    }
    private func well(_ j: Int) -> CGPoint { let d = drawerRect; return tall ? CGPoint(x: d.minX + d.width * (Double(j) + 0.5) / 5, y: d.midY + 6) : CGPoint(x: d.midX - 6, y: d.minY + d.height * (Double(j) + 0.5) / 5) }
    private func tray(_ j: Int) -> CGPoint { tall ? CGPoint(x: reg.minX - 50, y: reg.midY + (Double(j) - 2) * 36) : CGPoint(x: W * 0.46 + (Double(j) - 2) * 42, y: H - 36) }
    private var display: CGRect { let r = reg; return CGRect(x: r.minX + 10, y: r.minY + 10, width: r.width - 20, height: r.height * 0.24) }
    private func key(_ i: Int) -> CGRect {
        let r = reg, top = display.maxY + 8, h = r.maxY - (tall ? 18 : 10) - top, w = r.width - 20
        if i == 6 { return CGRect(x: r.minX + 10 + w * 0.7, y: top, width: w * 0.3, height: h).insetBy(dx: 3, dy: 3) }
        return CGRect(x: r.minX + 10 + w * 0.7 / 3 * Double(i % 3), y: top + h / 2 * Double(i / 3), width: w * 0.7 / 3, height: h / 2).insetBy(dx: 3, dy: 3)
    }
    private func basketSlot(_ n: Int) -> CGPoint { CGPoint(x: basket.x + (Double(n % 3) - 1) * q * 0.62 + (n >= 3 ? q * 0.3 : 0), y: basket.y - q * 0.45 - Double(n / 3) * q * 0.5) }
    private func near(_ p: CGPoint, _ c: CGPoint, _ r: Double) -> Bool { hypot(p.x - c.x, p.y - c.y) < r }

    // MARK: 흐름
    private func newCustomer() {
        var kd = Int.random(in: 0...6); if kd == friend.kind { kd = (kd + 2) % 7 }
        friend = N1Friend(kd); phase = 0; phaseT = 0; endT = -1; bagFly = -1; bagged = 0; tally = []; coins = []
        wish = Array((0..<kinds).shuffled().prefix(served < 2 ? 2 : 3))
        for i in items.indices where items[i].place != 0 { send(i, goal: 2) }
    }
    func tick(_ date: Date, _ size: CGSize) {
        W = size.width; H = size.height
        if !started {
            started = true; newCustomer()
            if N1.demo > 0 {
                phase = 1; phaseT = 2
                for (n, kd) in [0, 3, 4].enumerated() { items.append(Item(id: n, kind: kd, pos: basketSlot(n), place: 1)) }
                nextId = 3; tally = [1, 2]; bagged = 2; wish = [1, 3, 0]
                var it = Item(id: 9, kind: 5, pos: CGPoint(x: scanner.x + 6, y: scanner.y - q * 0.9), scanned: true); it.finger = -1; it.moved = true; items.append(it); scanFlash = 0.05; tally.append(5); tallyAge = 0.1
                if N1.demo == 2 { phase = 2; isOpen = true; drawer.to = 1; drawer.x = 1; items.removeLast(); for j in 0..<3 { var c = Coin(pos: tray(j)); c.state = j == 0 ? 4 : 1; c.well = 0; if j == 0 { c.pos = well(0) }; coins.append(c) } }
            }
        }
        let dt = clock.step(date)
        sparks.tick(dt); friend.tick(dt); phaseT += dt; scanFlash += dt; tallyAge += dt
        drawer.step(dt, k: 260, d: 13); bagBump.step(dt, k: 300, d: 11)
        for i in 0..<8 { shelfPop[i] += dt }
        for i in 0..<7 { keyAge[i] += dt }
        for i in lights.indices { lights[i].age += dt }
        lights.removeAll { $0.age > 2.5 }
        if phase == 0, phaseT > 0.7 { phase = 1; phaseT = 0; N1.voice(friend.kind); friend.hop.kick(-2) }
        if phase == 3, phaseT > 1.2 { newCustomer() }
        // 물건
        for i in items.indices {
            items[i].pop.step(dt, k: 300, d: 12)
            guard items[i].place == 3 else { if items[i].finger != nil, phase == 1 { friend.watch(items[i].pos, from: face) }; continue }
            let was = items[i].t
            items[i].t += dt * (items[i].via ? 2.6 : 3.2)
            let it = items[i], legs = it.via ? 2.0 : 1.0
            if it.via, was < 1, it.t >= 1, !it.scanned { scan(i) }
            let mid = scanner, e = N1.ease(min(1, it.t - (it.via && it.t >= 1 ? 1 : 0)))
            let from = it.via && it.t >= 1 ? CGPoint(x: mid.x, y: mid.y - q * 0.7) : it.a, to = it.via && it.t < 1 ? CGPoint(x: mid.x, y: mid.y - q * 0.7) : it.b
            items[i].pos = CGPoint(x: from.x + (to.x - from.x) * e, y: from.y + (to.y - from.y) * e - sin(e * .pi) * q * 0.9)
            if it.t >= legs { arrive(i) }
        }
        items.removeAll { $0.place == 9 }
        // 동전
        for i in coins.indices {
            var c = coins[i]
            if c.state == 0 || c.state == 3 {
                c.t += dt * 2.6
                if c.t >= 0 { let e = N1.ease(min(1, c.t)); c.pos = CGPoint(x: c.a.x + (c.b.x - c.a.x) * e, y: c.a.y + (c.b.y - c.a.y) * e - sin(e * .pi) * 50) }
                if c.t >= 1 { c.state = c.state == 0 ? 1 : 4; N1.coin(); if c.state == 4 { World.shared.add(2); sparks.add(0, c.pos.x, c.pos.y - 10, vy: -90, life: 0.5, c: .mustard, size: 0.7) } }
            } else if c.state == 4 { c.pos = well(c.well) }
            coins[i] = c
        }
        // 다 받았으면 서랍이 닫히고 손님이 봉투를 들고 간다
        if phase == 2, endT < 0, !coins.isEmpty, coins.allSatisfy({ $0.state == 4 }) { endT = 0 }
        if endT >= 0 {
            let was = endT; endT += dt
            if was < 0.5, endT >= 0.5 { isOpen = false; drawer.to = 0; S.thock(); S.click(false); Haptic.buzz(8); for i in items.indices where items[i].place == 2 || items[i].place == 1 { send(i, goal: 1) } }
            if was < 1.2, endT >= 1.2 { bagFly = 0; S.crunch(0.4); S.pop() }
            if was < 1.8, endT >= 1.8 {
                let ok = wish.allSatisfy { tally.contains($0) }
                friend.cheer(ok ? 1.2 : 0.9); N1.voice(friend.kind); served += 1
                if ok { Cheer.win(&sparks, face.x, face.y - k) } else { Cheer.good(served); sparks.hearts(face.x, face.y - k) }
            }
            if endT > 2.6 { endT = -1; phase = 3; phaseT = 0; coins = [] }
        }
        if bagFly >= 0 { bagFly = min(1, bagFly + dt * 2.2) }
    }
    private func scan(_ i: Int) {
        items[i].scanned = true; items[i].pop.kick(2.5); scanFlash = 0; tally.append(items[i].kind); tallyAge = 0
        if tally.count > 10 { tally.removeFirst() }
        S.glass(1760, 0.55); S.tick(4); Haptic.buzz(9)
        if wish.contains(items[i].kind) { friend.hop.kick(-2.4); friend.joy = 0.8 }
        World.shared.add(2)
    }
    private func send(_ i: Int, goal: Int, via: Bool = false) {
        items[i].a = items[i].pos; items[i].t = 0; items[i].goal = goal; items[i].place = 3; items[i].finger = nil; items[i].via = via && !items[i].scanned
        items[i].b = goal == 0 ? basketSlot(items.filter { $0.place == 1 }.count) : goal == 1 ? CGPoint(x: bag.x, y: bag.y - q * 0.9) : shelf(items[i].kind)
    }
    private func arrive(_ i: Int) {
        switch items[i].goal {
        case 0: items[i].place = 1; items[i].pop.kick(2); S.wood(PENTA[3 + items[i].kind % 5], 0.4); Haptic.buzz(5)
        case 1:
            if !items[i].scanned { scan(i) }
            items[i].place = 9; bagged += 1; bagBump.kick(3); S.crunch(0.35); S.drop(PENTA[2], 0.4); Haptic.buzz(6)
        default: items[i].place = 9; shelfPop[items[i].kind] = 0
        }
    }
    private func pay() {
        keyAge[6] = 0; S.click(true)
        if isOpen, phase != 2 { isOpen = false; drawer.to = 0; S.thock(); return }
        isOpen = true; drawer.to = 1; drawer.kick(6); N1.kaching()
        guard phase == 1, !tally.isEmpty else { friend.joy = 0.6; friend.hop.kick(-1.5); return }
        phase = 2; phaseT = 0
        let n = clamp(tally.count, 1, 5)
        for j in 0..<n { var c = Coin(pos: face); c.a = CGPoint(x: face.x, y: counterY - k * 0.3); c.b = tray(j + (5 - n) / 2); c.t = -Double(j) * 0.4 - 0.5; c.well = j; coins.append(c) }
        friend.wave = 1
    }

    // MARK: 그리기
    func draw(_ ctx: GraphicsContext) {
        guard W > 0, started else { return }
        let T = clock.T, cy = counterY, k = k, q = q
        N1.room(ctx, W, H, floorY: cy + 30, wall: 0xeef4e6, tint: 0xdfeacf, floor: 0xcfb58c, pattern: 1, plank: false)
        // 차양과 선반
        let aw = (W + 60) / Double(max(6, Int(W / 64) | 1))
        var ax = -30.0, ai = 0
        while ax < W + 30 { let c = ai % 2 == 0 ? N1.c(0x6fbf9a) : Color.white; N1.fill(ctx, CGRect(x: ax, y: -BLEED, width: aw + 1, height: BLEED + H * 0.075), c); ctx.fill(ellipsePath(ax + aw / 2, H * 0.075, aw / 2, aw * 0.28), with: .color(c)); ax += aw; ai += 1 }
        if tall {
            let cols = pad ? 4 : 3, a = shelf(0), b = shelf(cols - 1)
            for r in 0..<2 { let y = shelf(r * cols).y + q + 2; N1.shelf(ctx, a.x - q * 1.35, y, b.x - a.x + q * 2.7) }
            if pad { N1.plant(ctx, W / 2 + 430, cy, k: 62, t: T); N1.frame(ctx, W / 2 - 300, H * 0.16, 110, .stall, t: T) }
        } else {
            let r = CGRect(x: 8, y: H * 0.14, width: q * 4 + 32, height: H * 0.86 - 10)
            N1.wood(ctx, r, radius: 12, col: N1.c(0xe7c592), edge: 5)
            for row in 0..<3 { N1.rr(ctx, r.minX + 6, shelf(row * 2).y + q + 1, r.width - 12, 8, 3, N1.c(0xc9a06c)) }
        }
        for i in 0..<kinds { let s = shelf(i); grocery(ctx, i, s.x, s.y + sin(T * 1.4 + Double(i)) * 1.2, q * 0.92 * N1.pop(shelfPop[i], 0.3), 0) }
        if !tall { counter(ctx) }
        if coins.contains(where: { $0.finger != nil }) == false, phase == 1, tally.isEmpty == false, endT < 0, T.truncatingRemainder(dividingBy: 6) > 4.6 { let r = key(6); N1.glow(ctx, r.midX, r.midY, r.height * 0.7, t: T, col: .white) }
        friend.draw(ctx, seat.x + slide, cy, k: k, t: T)
        if tall { counter(ctx) }
        if phase == 1 { bubble(ctx) }
        // 띠: 바구니, 찍개, 봉투
        let bk = basket, sc = scanner, bg = bag
        N1.shadow(ctx, bk.x, bk.y + q * 0.75, q * 1.25)
        N1.rr(ctx, bk.x - q * 1.2, bk.y - q * 0.5, q * 2.4, q * 1.2, q * 0.3, N1.c(0xc94a38))
        for it in items where it.place == 1 { grocery(ctx, it.kind, it.pos.x, it.pos.y, q * 0.78 * (1 + it.pop.x * 0.05), Double(it.id % 3 - 1) * 0.15) }
        ctx.stroke(Path { $0.addArc(center: CGPoint(x: bk.x, y: bk.y - q * 0.3), radius: q * 1.05, startAngle: .radians(.pi), endAngle: .radians(0), clockwise: false) }, with: .color(N1.c(0xc94a38)), style: StrokeStyle(lineWidth: 7, lineCap: .round))
        var bkg = ctx; bkg.translateBy(x: bk.x, y: bk.y)
        bkg.volume(CGRect(x: -q * 1.3, y: -q * 0.3, width: q * 2.6, height: q * 1.2)) { l in
            let d = Pen(g: l, k: q)
            d.p([(-1.3, -0.25), (1.3, -0.25), (1.1, 0.75), (-1.1, 0.75)], .coral); d.r(-1.36, -0.34, 2.72, 0.24, 0.12, N1.c(0xf28a72))
            for x in [-0.8, -0.4, 0.0, 0.4, 0.8] { d.r(x - 0.07, 0.0, 0.14, 0.6, 0.07, N1.c(0xc94a38)) }
        }
        let fl = scanFlash < 0.35 ? 1 - scanFlash / 0.35 : 0                                           // 찍개
        N1.rr(ctx, sc.x - q * 1.3, sc.y - q * 0.62 + 5, q * 2.6, q * 1.4, 14, N1.c(0x9aa8b2)); N1.rr(ctx, sc.x - q * 1.3, sc.y - q * 0.62, q * 2.6, q * 1.4, 14, N1.c(0xdfe7ea))
        N1.rr(ctx, sc.x - q * 1.05, sc.y - q * 0.42, q * 2.1, q * 1.0, 9, N1.c(0x3a4658))
        if fl > 0 { ctx.fill(ellipsePath(sc.x, sc.y, q * 2.4 * fl + q, q * 1.4 * fl + q * 0.6), with: .radialGradient(Gradient(colors: [N1.c(0xff4a3a, 0.7 * fl), N1.c(0xff4a3a, 0)]), center: sc, startRadius: 2, endRadius: q * 2.4)) }
        for a in [0.5, -0.5] { var l = ctx; l.translateBy(x: sc.x, y: sc.y + q * 0.08); l.rotate(by: .radians(a)); l.fill(Path(roundedRect: CGRect(x: -q * 0.8, y: -2.5, width: q * 1.6, height: 5), cornerRadius: 2.5), with: .color(N1.c(0xff5a4a, 0.55 + 0.25 * sin(T * 5) + fl * 0.2))) }
        ctx.fill(ellipsePath(sc.x + q * 1.08, sc.y - q * 0.44, 5, 5), with: .color(fl > 0 ? N1.c(0x5fdf7a) : N1.c(0xff5a4a)))
        if bagFly < 0 { bagDraw(ctx, bg, 1) } else { let e = N1.ease(bagFly), to = CGPoint(x: face.x - k * 0.1, y: counterY - q * 0.2); bagDraw(ctx, CGPoint(x: bg.x + (to.x - bg.x) * e, y: bg.y + (to.y - bg.y) * e - sin(e * .pi) * 40), 1 - e * 0.25) }
        register(ctx)
        for it in items where it.place == 2 { N1.shadow(ctx, it.pos.x, it.pos.y + q * 0.8, q * 0.7); grocery(ctx, it.kind, it.pos.x, it.pos.y, q * 0.9 * (1 + it.pop.x * 0.05), 0, tag: true) }
        for c in coins where c.state == 1 || (c.state == 0 && c.t >= 0) { N1.shadow(ctx, c.pos.x, c.pos.y + 18, 16, 0.1); N1.coin(ctx, c.pos.x, c.pos.y, 19, squash: c.state == 0 ? abs(cos(c.t * 8)) : 1) }
        for it in items where it.place == 3 || it.place == 0 {
            if it.place == 0 { N1.shadow(ctx, it.pos.x, it.pos.y + q * 1.5, q * 0.7, 0.08) }
            grocery(ctx, it.kind, it.pos.x, it.pos.y, q * (it.place == 0 ? 1.1 : 0.95) * (1 + it.pop.x * 0.06), it.place == 0 ? 0.08 : 0, tag: it.scanned)
        }
        for c in coins where c.state == 2 || c.state == 3 { N1.coin(ctx, c.pos.x, c.pos.y - (c.state == 2 ? 26 : 0), 22, squash: c.state == 3 ? abs(cos(c.t * 8)) : 1) }
        sparks.draw(ctx)
    }
    private func counter(_ ctx: GraphicsContext) {
        let cy = counterY
        N1.fill(ctx, CGRect(x: -BLEED, y: cy, width: W + BLEED * 2, height: H - cy + BLEED), N1.c(0xf3e6cc))
        N1.fill(ctx, CGRect(x: -BLEED, y: cy, width: W + BLEED * 2, height: 9), N1.c(0xfff7e6)); N1.fill(ctx, CGRect(x: -BLEED, y: cy + 9, width: W + BLEED * 2, height: 5), N1.c(0x6fbf9a, 0.5))
        let b = basket, e = bag                                                                         // 물건이 지나가는 띠
        N1.rr(ctx, b.x - q * 1.7, beltY - q * 0.9, e.x - b.x + q * 3.4, q * 2.1, q * 0.5, N1.c(0xe2d2b2))
        for j in 0..<5 { let t = tray(j); ctx.fill(ellipsePath(t.x, t.y + 3, 22, 20), with: .color(N1.c(0xe2d2b2))) }
    }
    private func bubble(_ ctx: GraphicsContext) {
        let n = Double(wish.count), bh = k * 0.46, bw = bh * (n * 0.92 + 0.3), sc = N1.pop(phaseT - 0.1, 0.3), T = clock.T
        guard sc > 0.02 else { return }
        let c = tall ? CGPoint(x: clamp(face.x + k * 0.2, bw + 6, W - bw - 6), y: max(H * 0.1 + bh, face.y - k * 1.05 - bh)) : CGPoint(x: face.x + k * 1.1 + bw, y: face.y - k * 0.2)
        var g = ctx; g.translateBy(x: c.x, y: c.y); g.scaleBy(x: sc, y: sc); g.translateBy(x: -c.x, y: -c.y)
        var s = g; s.addFilter(.shadow(color: .black.opacity(0.1), radius: 2, x: 0, y: 2))
        s.drawLayer { l in
            let dx = face.x - c.x, dy = face.y - c.y, m = max(1, hypot(dx, dy))
            for (f, r) in [(1.25, 0.2), (1.6, 0.12)] { l.fill(ellipsePath(c.x + dx / m * bh * f, c.y + dy / m * bh * f, bh * r, bh * r), with: .color(.white)) }
            l.fill(Path(roundedRect: CGRect(x: c.x - bw, y: c.y - bh, width: bw * 2, height: bh * 2), cornerRadius: bh * 0.8), with: .color(.white))
        }
        for (i, w) in wish.enumerated() {
            let x = c.x + (Double(i) - (n - 1) / 2) * bh * 1.8, got = tally.contains(w)
            grocery(g, w, x, c.y + sin(T * 2 + Double(i)) * 1.5, bh * 0.66, 0, flat: true)
            if got { Pen(g: g, k: bh * 0.34).star((x + bh * 0.5) / (bh * 0.34), (c.y - bh * 0.5) / (bh * 0.34), 1, .mustard, T) }
        }
    }
    private func bagDraw(_ ctx: GraphicsContext, _ c: CGPoint, _ s: Double) {
        let q = q * s
        N1.shadow(ctx, c.x, c.y + q * 0.9, q * 1.1)
        var g = ctx; g.translateBy(x: c.x, y: c.y); g.scaleBy(x: 1 + bagBump.x * 0.04, y: 1 - bagBump.x * 0.04)
        g.volume(CGRect(x: -q * 1.2, y: -q * 1.6, width: q * 2.4, height: q * 2.6)) { l in
            let d = Pen(g: l, k: q)
            d.p([(-0.95, -1.05), (0.95, -1.05), (0.85, -0.7), (-0.85, -0.7)], N1.c(0xb58a58))
            for n in 0..<min(self.bagged, 3) { d.e(-0.45 + Double(n) * 0.45, -1.0, 0.3, 0.3, [Color.coral, .sage, .mustard][n]) }
            d.p([(-1.0, -0.9), (1.0, -0.9), (0.86, 0.9), (-0.86, 0.9)], N1.c(0xd9b07c)); d.p([(0.3, -0.9), (1.0, -0.9), (0.86, 0.9), (0.42, 0.9)], N1.c(0xcda46e))
            for j in 0..<5 { d.p([(-1.0 + Double(j) * 0.4, -0.9), (-0.8 + Double(j) * 0.4, -1.08), (-0.6 + Double(j) * 0.4, -0.9)], N1.c(0xd9b07c)) }
            d.e(-0.2, 0.05, 0.3, 0.27, N1.c(0xfff7e6, 0.8)); d.star(-0.2, 0.05, 0.2, N1.c(0x6fbf9a))
        }
    }
    private func register(_ ctx: GraphicsContext) {
        let r = reg, T = clock.T, d = drawerRect
        N1.shadow(ctx, r.midX, r.maxY + 10, r.width * 0.52)
        // 서랍(몸통 밑에서 튀어나온다)
        var dg = ctx; dg.addFilter(.shadow(color: .black.opacity(0.15), radius: 2, x: 0, y: 3))
        dg.drawLayer { l in
            l.fill(Path(roundedRect: d, cornerRadius: 10), with: .color(N1.c(0x4a5a78)))
            for j in 0..<5 { let w = self.well(j); l.fill(ellipsePath(w.x, w.y, 21, 19), with: .color(N1.c(0x35435e))) }
            let lip = self.tall ? CGRect(x: d.minX, y: d.maxY - 16, width: d.width, height: 16) : CGRect(x: d.minX, y: d.minY, width: 16, height: d.height)
            l.fill(Path(roundedRect: lip, cornerRadius: 7), with: .color(.mustard)); l.fill(Path(roundedRect: lip.insetBy(dx: lip.width * 0.34, dy: lip.height * 0.3), cornerRadius: 3), with: .color(N1.c(0xc9962a)))
        }
        for c in coins where c.state == 4 { N1.coin(ctx, c.pos.x, c.pos.y, 17) }
        if phase == 2, coins.contains(where: { $0.state == 1 }), T.truncatingRemainder(dividingBy: 4) > 2.8 { N1.glow(ctx, d.midX, d.midY, 60, t: T, col: .white) }
        var g = ctx; g.addFilter(.shadow(color: .black.opacity(0.12), radius: 1, x: 0, y: 2))
        g.drawLayer { l in
            l.fill(Path(roundedRect: r.offsetBy(dx: 0, dy: 6), cornerRadius: 22), with: .color(N1.c(0x3d8cc4)))
            l.fill(Path(roundedRect: r, cornerRadius: 22), with: .color(.sky)); l.fill(Path(roundedRect: CGRect(x: r.minX + 12, y: r.minY + 4, width: r.width - 24, height: 5), cornerRadius: 2.5), with: .color(.white.opacity(0.3)))
        }
        let ds = display
        N1.rr(ctx, ds.minX, ds.minY, ds.width, ds.height, 12, N1.c(0x2f3b55)); N1.rr(ctx, ds.minX + 4, ds.minY + 4, ds.width - 8, ds.height - 8, 9, N1.c(0xdff3d6))
        let iq = min(ds.height * 0.3, (ds.width - 16) / 14), show = Array(tally.suffix(6))                  // 화면: 찍은 물건 그림
        for (i, kd) in show.enumerated() { let last = i == show.count - 1; grocery(ctx, kd, ds.minX + 12 + iq + Double(i) * iq * 2.25, ds.midY + 2, iq * (last ? N1.pop(tallyAge, 0.25) : 1), 0, flat: true) }
        for (i, li) in lights.suffix(8).enumerated() { mark(ctx, li.shape, ds.maxX - 14 - Double(i) * 15, ds.minY + 12, 5, [Color.coral, .mustard, .sage, .sky, .plum, .coral][li.shape].opacity(max(0, 1 - li.age / 2.5))) }
        for i in 0..<7 {                                                                                   // 글쇠
            let kr = key(i), dn = keyAge[i] < 0.14 ? 4.0 : 0, big = i == 6
            let col = big ? N1.c(0x5fbf7a) : .cream, dk = big ? N1.c(0x3f9a5c) : N1.c(0xcfc4ac)
            ctx.fill(Path(roundedRect: kr.offsetBy(dx: 0, dy: 5), cornerRadius: 12), with: .color(dk))
            ctx.fill(Path(roundedRect: kr.offsetBy(dx: 0, dy: dn), cornerRadius: 12), with: .color(col))
            ctx.fill(Path(roundedRect: CGRect(x: kr.minX + 6, y: kr.minY + dn + 3, width: kr.width - 12, height: 4), cornerRadius: 2), with: .color(.white.opacity(0.45)))
            if big { N1.coin(ctx, kr.midX, kr.midY + dn, min(kr.width, kr.height) * 0.28) }
            else { mark(ctx, i, kr.midX, kr.midY + dn, min(kr.width, kr.height) * 0.24, [Color.coral, .mustard, .sage, .sky, .plum, .coral][i]) }
        }
    }
    /// 글쇠에 그려진 모양: 동그라미, 세모, 네모, 별, 하트, 달
    private func mark(_ ctx: GraphicsContext, _ s: Int, _ x: Double, _ y: Double, _ r: Double, _ c: Color) {
        let d = ctx.pen(x, y, k: r)
        switch s {
        case 0: d.e(0, 0, 1, 1, c)
        case 1: d.p([(0, -1), (1, 0.8), (-1, 0.8)], c)
        case 2: d.r(-0.85, -0.85, 1.7, 1.7, 0.25, c)
        case 3: d.star(0, 0, 1.15, c)
        case 4: d.p([(-1, -0.2), (1, -0.2), (0, 1)], c); d.e(-0.5, -0.35, 0.55, 0.55, c); d.e(0.5, -0.35, 0.55, 0.55, c)
        default: d.e(0, 0, 1, 1, c); d.e(0.45, -0.3, 0.8, 0.8, .cream)
        }
    }
    /// 먹을거리: 0 우유, 1 사과, 2 빵, 3 치즈, 4 당근, 5 바나나, 6 잼, 7 주스. q는 반 크기
    private func grocery(_ ctx: GraphicsContext, _ kind: Int, _ x: Double, _ y: Double, _ q: Double, _ rot: Double, tag: Bool = false, flat: Bool = false) {
        guard q > 0.5 else { return }
        var g = ctx; g.translateBy(x: x, y: y); g.rotate(by: .radians(rot))
        let body: (inout GraphicsContext) -> Void = { l in
            let d = Pen(g: l, k: q)
            switch kind {
            case 0: d.r(-0.52, -0.5, 1.04, 1.5, 0.1, .white); d.p([(-0.52, -0.46), (0.52, -0.46), (0.34, -0.9), (-0.34, -0.9)], N1.c(0xe3eaee)); d.r(-0.36, -1.0, 0.72, 0.14, 0.05, .sky); d.r(-0.52, 0.1, 1.04, 0.5, 0, .sky); d.e(0, 0.34, 0.2, 0.17, .white); d.e(-0.25, -0.2, 0.1, 0.12, .ink.opacity(0.7)); d.e(0.2, -0.12, 0.14, 0.1, .ink.opacity(0.7))
            case 1: for s in [-1.0, 1.0] { d.e(s * 0.3, 0.12, 0.66, 0.84, N1.c(0xe2463f)) }; d.e(-0.46, -0.22, 0.14, 0.26, .white.opacity(0.35), 0.4); d.l([(0, -0.6), (0.1, -0.98)], .walnut, 0.1); d.e(0.36, -0.9, 0.26, 0.12, N1.c(0x5fbf7a), -0.5)
            case 2: d.r(-1.0, -0.4, 2.0, 1.2, 0.5, N1.c(0xc98a4a)); d.r(-0.94, -0.5, 1.88, 0.78, 0.38, N1.c(0xdda35f)); for x in [-0.5, 0.0, 0.5] { d.l([(x - 0.14, 0.0), (x + 0.14, -0.36)], N1.c(0xf7e2bc), 0.1) }
            case 3: d.p([(-0.95, 0.7), (0.95, 0.7), (0.95, -0.1), (-0.95, -0.1)], N1.c(0xf5c93a)); d.p([(-0.95, -0.1), (0.95, -0.1), (0.5, -0.66)], N1.c(0xfbe08a)); for (px, py, r) in [(-0.5, 0.3, 0.16), (0.1, 0.42, 0.11), (0.55, 0.2, 0.14), (-0.1, 0.1, 0.08)] { d.e(px, py, r, r, N1.c(0xe0b02a)) }
            case 4: for a in [-0.5, 0.0, 0.5] { let t = d.turned(0, -0.5, a); t.e(0, -0.4, 0.14, 0.42, N1.c(0x5fbf7a)) }; d.p([(-0.4, -0.5), (0.4, -0.5), (0.06, 1.0), (-0.06, 1.0)], N1.c(0xf28a3a)); d.e(0, -0.5, 0.4, 0.14, N1.c(0xf28a3a)); for yy in [-0.2, 0.2, 0.55] { d.l([(-0.18, yy), (0.05, yy + 0.04)], N1.c(0xd96a2a), 0.05) }
            case 5:
                l.stroke(Path { $0.addArc(center: CGPoint(x: 0, y: -0.9 * q), radius: 1.3 * q, startAngle: .radians(0.5), endAngle: .radians(2.64), clockwise: false) }, with: .color(.mustard), style: StrokeStyle(lineWidth: 0.5 * q, lineCap: .round))
                l.stroke(Path { $0.addArc(center: CGPoint(x: 0, y: -0.9 * q), radius: 1.42 * q, startAngle: .radians(1.0), endAngle: .radians(2.1), clockwise: false) }, with: .color(N1.c(0xfbe08a)), style: StrokeStyle(lineWidth: 0.12 * q, lineCap: .round))
                d.e(1.14, -0.28, 0.1, 0.12, .walnut); d.e(-1.14, -0.28, 0.09, 0.1, .walnut)
            case 6: d.r(-0.6, -0.4, 1.2, 1.4, 0.3, N1.c(0xd9445a)); d.r(-0.6, -0.4, 0.34, 1.4, 0.16, N1.c(0xe8707f)); d.r(-0.4, 0.0, 0.8, 0.6, 0.1, .cream); d.e(0, 0.3, 0.17, 0.2, N1.c(0xd9445a)); d.r(-0.68, -0.72, 1.36, 0.4, 0.12, .cream); for x in [-0.4, 0.0, 0.4] { d.r(x - 0.1, -0.72, 0.2, 0.4, 0, .coral) }
            default: d.l([(0.2, -0.7), (0.34, -1.1)], .coral, 0.1); d.r(-0.56, -0.74, 1.12, 1.74, 0.12, N1.c(0xf59a2e)); d.r(-0.56, -0.74, 1.12, 0.3, 0.1, N1.c(0xfbc27a)); d.e(0, 0.24, 0.36, 0.36, N1.c(0xfde3b0)); d.e(0, 0.24, 0.27, 0.27, N1.c(0xf8ae48)); d.e(0.2, 0.0, 0.14, 0.07, N1.c(0x5fbf7a), -0.5)
            }
            if tag { d.e(0.6, 0.62, 0.3, 0.3, .white); d.l([(0.46, 0.62), (0.57, 0.74), (0.76, 0.5)], N1.c(0x3f9a5c), 0.09) }
        }
        if flat { body(&g) } else { g.volume(CGRect(x: -q * 1.2, y: -q * 1.2, width: q * 2.4, height: q * 2.4), body) }
    }

    // MARK: 손
    func touch(_ id: Int, _ ph: TouchPhase, _ p: CGPoint) {
        switch ph {
        case .began:
            for i in 0..<7 where key(i).insetBy(dx: -3, dy: -3).contains(p) {
                if i == 6 { pay(); return }
                keyAge[i] = 0; S.click(i % 2 == 0); S.wood(PENTA[i + 3], 0.5); Haptic.buzz(7); lights.append((i, 0)); return
            }
            if let j = coins.indices.reversed().first(where: { coins[$0].state == 1 && near(p, coins[$0].pos, 34) }) { coins[j].state = 2; coins[j].finger = id; coins[j].a = p; N1.coin(); return }
            if near(p, CGPoint(x: drawerRect.midX, y: drawerRect.midY), 50), drawer.x > 0.5 || !reg.contains(p), near(p, CGPoint(x: drawerRect.midX, y: drawerRect.midY), 44) { pay(); return }
            if let i = items.indices.reversed().first(where: { (items[$0].place == 1 || items[$0].place == 2) && near(p, items[$0].pos, q * 1.05) }) {
                items[i].place = 0; items[i].finger = id; items[i].start = p; items[i].moved = false; items[i].pop.kick(2)
                let it = items.remove(at: i); items.append(it); S.pop(); Haptic.buzz(6); return
            }
            for i in 0..<kinds where near(p, shelf(i), q * 1.15) && endT < 0 {
                var it = Item(id: nextId, kind: i, pos: shelf(i)); it.finger = id; it.start = p; it.pop.kick(2); nextId += 1
                items.append(it); shelfPop[i] = -0.25; S.pop(); S.wood(PENTA[2 + i % 6], 0.4); Haptic.buzz(6); return
            }
            if near(p, bag, q * 1.3) { bagBump.kick(3); S.crunch(0.3); Haptic.buzz(4); return }
            if near(p, scanner, q * 1.3) { scanFlash = 0.1; S.glass(1760, 0.3); Haptic.buzz(4); return }
            if near(p, face, k * 1.1) { friend.hop.kick(-2.5); friend.joy = 0.6; N1.voice(friend.kind); Haptic.buzz(5); return }
            N1.poke(&sparks, p)
        case .moved:
            if let j = coins.firstIndex(where: { $0.finger == id }) { coins[j].pos = p; return }
            guard let i = items.firstIndex(where: { $0.finger == id }) else { return }
            if hypot(p.x - items[i].start.x, p.y - items[i].start.y) > 12 { items[i].moved = true }
            guard items[i].moved else { return }
            items[i].pos = CGPoint(x: p.x, y: p.y - q * 1.1)
            if !items[i].scanned, abs(items[i].pos.x - scanner.x) < q * 1.4, abs(items[i].pos.y - scanner.y + q * 0.5) < q * 1.5 { scan(i) }   // 찍개 위를 지나가면 삑
        case .ended:
            if let j = coins.firstIndex(where: { $0.finger == id }) {
                coins[j].finger = nil
                let tap = hypot(p.x - coins[j].a.x, p.y - coins[j].a.y) < 14, d = drawerRect
                if tap || d.insetBy(dx: -36, dy: -36).contains(p) || reg.contains(p) {
                    if !isOpen { isOpen = true; drawer.to = 1; drawer.kick(6); N1.kaching() }
                    coins[j].state = 3; coins[j].t = 0; coins[j].a = CGPoint(x: p.x, y: p.y - (tap ? 0 : 26)); coins[j].b = well(coins[j].well)
                } else { coins[j].state = 0; coins[j].t = 0.3; coins[j].a = CGPoint(x: p.x, y: p.y - 26); coins[j].b = tray(coins[j].well + (5 - coins.count) / 2) }
                return
            }
            guard let i = items.firstIndex(where: { $0.finger == id }) else { return }
            items[i].finger = nil
            let it = items[i], inBasket = items.filter { $0.place == 1 }.count
            if !it.moved {                                                                   // 톡: 선반 → 바구니, 바구니 → 찍고 봉투로
                let fromShelf = near(it.pos, shelf(it.kind), 3)
                if fromShelf, inBasket < 5 { send(i, goal: 0) } else { send(i, goal: 1, via: true) }
            } else if near(it.pos, CGPoint(x: bag.x, y: bag.y - q * 0.4), q * 1.7) { send(i, goal: 1) }
            else if near(it.pos, CGPoint(x: basket.x, y: basket.y - q * 0.3), q * 1.7), inBasket < 5 { send(i, goal: 0) }
            else if it.scanned, it.pos.y > counterY - q { items[i].place = 2; items[i].pos.y = max(it.pos.y, counterY + q * 0.6); items[i].pop.kick(2); S.wood(PENTA[1], 0.35); Haptic.buzz(4) }
            else if it.pos.y > counterY, inBasket < 5 { send(i, goal: 0) }
            else { send(i, goal: 2); S.pop() }
        }
    }
}

extension Play {
    static let market = Play(id: "market", name: "가게 놀이", hint: "물건을 찍고 계산해요.", make: { MarketPlay() }) { g, t in
        let open = max(0, sin(t * 1.5)) * 9, d = g.pen(50, 86, k: 10)
        g.fill(Path(roundedRect: CGRect(x: 24, y: 70 + open, width: 52, height: 15), cornerRadius: 4), with: .color(Color(hex: 0x4a5a78)))
        g.fill(Path(roundedRect: CGRect(x: 24, y: 80 + open, width: 52, height: 6), cornerRadius: 3), with: .color(.mustard))
        if open > 3 { for x in [36.0, 50, 64] { g.fill(ellipsePath(x, 74 + open, 4.5, 3.5), with: .color(.mustard)) } }
        d.r(-3.0, -4.2, 6.0, 3.6, 0.7, .sky); d.r(-2.5, -5.6, 5.0, 1.8, 0.5, Color(hex: 0x3d8cc4)); d.r(-2.1, -5.3, 4.2, 1.2, 0.3, Color(hex: 0xdff3d6))
        d.e(-1.3, -4.7, 0.4, 0.4, .coral); d.r(-0.5, -5.05, 0.7, 0.7, 0.1, .mustard); d.p([(0.9, -4.3), (1.7, -4.3), (1.3, -5.1)], .sage)
        for i in 0..<6 { let dn = Int(t * 3) % 6 == i ? 0.12 : 0; d.r(-2.5 + Double(i % 3) * 1.25, -3.7 + Double(i / 3) * 1.35 + dn, 1.0, 1.0, 0.25, .cream) }
        d.r(1.4, -3.7, 1.2, 2.35, 0.3, Color(hex: 0x5fbf7a))
        let cy = 30 - abs(sin(t * 1.5)) * 8
        g.fill(ellipsePath(80, cy, 7, 7), with: .color(Color(hex: 0xc9962a))); g.fill(ellipsePath(80, cy - 1, 7, 7), with: .color(.mustard)); g.fill(ellipsePath(80, cy - 1, 4, 4), with: .color(Color(hex: 0xfbe08a)))
    }
}
