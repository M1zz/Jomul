import SwiftUI

/// 과일 썰기(찍찍이로 붙은 나무 과일): 도마 위에 통과일·채소·빵이 놓여 있다. 나무칼로 쓱 그으면 찌지직 뜯기며 벌어져 반쪽이 되고 속이 보인다.
/// 반쪽을 또 그으면 네 쪽이 된다. 조각을 끌어 제 짝에 대면 찍 하고 다시 붙고, 접시에 담을 수도 있다.
/// 접시를 친구에게 끌어다 주면(또는 조각을 입에 바로 주면) 아삭아삭 먹는다. 통과일을 톡 누르기만 해도 칼이 와서 썰어 준다.
final class CuttingPlay: ToyModel {
    private struct Piece {
        var id: Int, inst: Int, food: Int
        var x0 = -1.0, x1 = 1.0, y0 = -1.0, y1 = 1.0
        var pos: CGPoint, vx = 0.0, vy = 0.0, rot = 0.0, spin = 0.0
        var cut = 0.0, auto = false, touched = -9.0, plate = false, off = CGPoint.zero, pop = N1Spring(), fly = 1.0, from = CGPoint.zero
        var area: Double { (x1 - x0) * (y1 - y0) }
    }
    private static let asp: [(w: Double, h: Double)] = [(0.98, 0.95), (0.92, 0.92), (1.2, 0.95), (0.78, 1.0), (1.0, 0.82), (0.76, 0.98), (1.55, 0.85)]
    private static let flesh: [UInt32] = [0xfdf3d6, 0xf8ae48, 0xf0566a, 0xcfe08a, 0x9ccc4a, 0xf5c93a, 0xfbeed2]

    private var clock = Clock(), sparks = Sparks()
    private var W = 0.0, H = 0.0, started = false
    private var pieces: [Piece] = [], nextId = 0, nextInst = 0, spawnIn = 0.0
    private var grabs: [Int: (piece: Int, dx: Double, dy: Double, start: CGPoint, moved: Bool)] = [:]
    private var knife = CGPoint.zero, knifeFinger: Int?, knifeP = CGPoint.zero, saw = 0.0, grain = 0.0, chop: (piece: Int, t: Double)?
    private var plate = CGPoint.zero, plateDrag: (id: Int, p: CGPoint, start: CGPoint)?, serving = -9.0, biteT = 0.0, ate = 0, ateWish = false
    private var friend = N1Friend(1), buddy = N1Friend(3), wish = 0, wishAge = 0.0, hintT = 0.0

    // MARK: 자리
    private var u: Double { N1.unit(W, H) }
    private var tall: Bool { H > W }
    private var pad: Bool { N1.pad(W, H) }
    private var R: Double { clamp(u * 0.125, 40, 62) }
    private var plateR: Double { min(u * 0.2, 104) }
    private var counterY: Double { H * 0.42 }
    private var k: Double { min(u * 0.18, (counterY - H * 0.1) / 2.45, 96) }
    private var board: CGRect {
        if tall { let w = min(W - 28, 640), top = counterY + 40, bot = H - plateR * 2 - 46 - (pad ? H * 0.06 : 0); return CGRect(x: (W - w) / 2, y: top, width: w, height: min(bot - top, 360)) }
        let right = plateR * 2 + 56, w = min(W - right - 28, 700), h = min(H - counterY - 44, 380)
        return CGRect(x: max(14, (W - right - w) / 2), y: counterY + 28 + (H - counterY - 44 - h) / 2, width: w, height: h)
    }
    private var plateHome: CGPoint { tall ? CGPoint(x: board.minX + plateR + 8, y: board.maxY + plateR + 22) : CGPoint(x: board.maxX + 32 + plateR, y: H - plateR - 16 - (pad ? H * 0.1 : 0)) }
    private var knifeHome: CGPoint { tall ? CGPoint(x: board.maxX - R * 1.5, y: board.maxY + plateR + 22) : CGPoint(x: board.maxX + 32 + plateR, y: board.minY + R * 0.6) }
    private var seat: CGPoint { CGPoint(x: tall ? W / 2 + min(W, 640) * 0.08 : board.midX + board.width * 0.2, y: counterY) }
    private var face: CGPoint { CGPoint(x: seat.x, y: seat.y - k * 1.42) }
    private var basket: CGPoint { CGPoint(x: board.minX + R * 1.3, y: counterY + R * 0.3) }
    private func half(_ p: Piece) -> (w: Double, h: Double) { let a = Self.asp[p.food]; return ((p.x1 - p.x0) / 2 * a.w * R, (p.y1 - p.y0) / 2 * a.h * R) }
    private func splitsX(_ p: Piece) -> Bool { p.area > 3 || p.food == 6 }
    private func index(_ id: Int) -> Int? { pieces.firstIndex { $0.id == id } }

    // MARK: 흐름
    private func spawn(at: CGPoint? = nil, food: Int? = nil) {
        let here = Set(pieces.map { $0.food })
        var f = food ?? Int.random(in: 0..<7); var tries = 0
        while food == nil, here.contains(f), tries < 8 { f = (f + 1) % 7; tries += 1 }
        var spot = CGPoint(x: board.midX, y: board.midY), best = -1.0
        for _ in 0..<14 {                                                // 다른 조각에서 가장 먼 자리
            let c = CGPoint(x: Double.random(in: board.minX + R * 1.5...board.maxX - R * 1.5), y: Double.random(in: board.minY + R * 1.1...board.maxY - R * 1.1))
            let near = pieces.filter { !$0.plate }.map { hypot($0.pos.x - c.x, $0.pos.y - c.y) }.min() ?? 999
            if near > best { best = near; spot = c }
        }
        var p = Piece(id: nextId, inst: nextInst, food: f, pos: at ?? spot)
        if at == nil { p.fly = 0; p.from = basket; S.pop() }
        nextId += 1; nextInst += 1; pieces.append(p)
    }
    private var want: Int { pad ? 5 : 3 }
    func tick(_ date: Date, _ size: CGSize) {
        let first = !started, turned = size.width != W
        W = size.width; H = size.height
        if first {
            started = true; plate = plateHome; knife = knifeHome; wish = Int.random(in: 0..<7)
            let b = board
            for i in 0..<want { spawn(at: CGPoint(x: b.minX + b.width * (Double(i % 3) + 0.5) / 3, y: b.minY + b.height * (want > 3 ? (i < 3 ? 0.3 : 0.74) : (i == 1 ? 0.6 : 0.42))), food: i == 0 ? wish : nil) }
            if N1.demo > 0 {
                pieces[0].cut = 0.55; pieces[0].touched = 1e9; knifeFinger = -1; knifeP = CGPoint(x: pieces[0].pos.x + 6, y: pieces[0].pos.y + 4)
                split(1); split(2); split(3); split(4)
                if N1.demo == 2 { for i in pieces.indices where pieces[i].inst > 0 { pieces[i].plate = true; pieces[i].off = CGPoint(x: Double(i % 3 - 1) * plateR * 0.4, y: Double(i % 2) * plateR * 0.3 - plateR * 0.15) }; serving = -0.8 }
            }
        } else if turned { plate = plateHome; knife = knifeHome; let b = board; for i in pieces.indices where !pieces[i].plate { pieces[i].pos = CGPoint(x: clamp(pieces[i].pos.x, b.minX + R, b.maxX - R), y: clamp(pieces[i].pos.y, b.minY + R, b.maxY - R)) } }
        let dt = clock.step(date), T = clock.T
        sparks.tick(dt); friend.tick(dt); buddy.tick(dt); wishAge += dt; hintT += dt
        // 조각
        let held = Set(grabs.values.map { $0.piece })
        for i in pieces.indices {
            var p = pieces[i]
            p.pop.step(dt, k: 300, d: 12)
            if p.fly < 1 { p.fly = min(1, p.fly + dt * 2.4); if p.fly >= 1 { p.pop.kick(3); S.wood(PENTA[2], 0.5); Haptic.buzz(6) } }
            if p.plate { p.pos = CGPoint(x: plate.x + p.off.x, y: plate.y + p.off.y) }
            else if !held.contains(p.id) {
                p.pos.x += p.vx * dt; p.pos.y += p.vy * dt; p.rot += p.spin * dt
                let f = exp(-7 * dt); p.vx *= f; p.vy *= f; p.spin *= f
                let h = half(p)
                p.pos.x += (clamp(p.pos.x, h.w + 4, W - h.w - 4) - p.pos.x) * min(1, dt * 10)
                p.pos.y += (clamp(p.pos.y, counterY + h.h + 8, H - h.h - 4) - p.pos.y) * min(1, dt * 10)
            }
            if p.auto {
                p.cut += dt * 3.4; grain -= dt
                if grain <= 0 { grain = 0.07; S.crunch(0.16 + Double.random(in: 0...0.1)); Haptic.buzz(3) }
            } else if p.cut > 0, T - p.touched > 0.18 { p.cut = max(0, p.cut - dt * 2.5) }
            pieces[i] = p
        }
        if let i = pieces.firstIndex(where: { $0.cut >= 1 }) { split(i) }
        // 칼
        if var c = chop {
            c.t += dt; chop = c
            if c.t > 0.16, let i = index(c.piece), !pieces[i].auto, pieces[i].area > 1 { pieces[i].auto = true }
            if c.t > 0.75 || index(c.piece) == nil && c.t > 0.3 { chop = nil }
        }
        var to = knifeHome
        if knifeFinger != nil { to = knifeP } else if let c = chop, let i = index(c.piece) { to = CGPoint(x: pieces[i].pos.x, y: pieces[i].pos.y - (1 - min(1, c.t / 0.16)) * R) }
        let f = min(1, dt * (knifeFinger != nil ? 26 : 12))
        knife.x += (to.x - knife.x) * f; knife.y += (to.y - knife.y) * f
        saw = max(0, saw - dt * 3)
        // 접시와 친구
        if serving >= 0 { serve(dt) } else {
            if serving > -9, serving < -0.01 { serving += dt; if serving >= -0.01 { serving = 0; biteT = 0; ate = 0; ateWish = false; S.wood(PENTA[4], 0.5) } }
            let pt = plateDrag.map { CGPoint(x: $0.p.x, y: $0.p.y - plateR * 0.3) } ?? plateHome
            plate.x += (pt.x - plate.x) * min(1, dt * 14); plate.y += (pt.y - plate.y) * min(1, dt * 14)
            if let g = grabs.values.first, let i = index(g.piece) { friend.watch(pieces[i].pos, from: face); buddy.watch(pieces[i].pos, from: face) }
            else if knifeFinger != nil || chop != nil { friend.watch(knife, from: face); buddy.watch(knife, from: face) }
            if hintT > 8, pieces.contains(where: { $0.plate }) { hintT = 0; friend.openTo = 0.7; friend.hop.kick(-1.5); S.glass(PENTA[6], 0.25) } else if hintT > 0.9, plateDrag == nil, grabs.isEmpty { friend.openTo = 0 }
        }
        // 다 먹었으면 새 과일이 바구니에서 굴러 나온다
        spawnIn -= dt
        if spawnIn <= 0, serving < 0, Set(pieces.map { $0.inst }).count < want { spawn(); spawnIn = 0.7 }
    }
    private func serve(_ dt: Double) {
        let to = CGPoint(x: face.x, y: counterY + plateR * 0.5)
        plate.x += (to.x - plate.x) * min(1, dt * 9); plate.y += (to.y - plate.y) * min(1, dt * 9)
        serving += dt; biteT -= dt
        guard serving > 0.35, biteT <= 0 else { return }
        if let i = pieces.lastIndex(where: { $0.plate }) {
            biteT = 0.38; if pieces[i].food == wish { ateWish = true }
            munch(pieces[i]); pieces.remove(at: i); ate += 1
        } else {
            serving = -9; friend.cheer(ateWish ? 1.2 : 0.9); N1.voice(friend.kind); buddy.cheer(0.6)
            if ateWish || ate >= 4 { Cheer.win(&sparks, face.x, face.y - k) } else { Cheer.good(ate); sparks.hearts(face.x, face.y - k) }
            if ateWish { var w = Int.random(in: 0..<7); if w == wish { w = (w + 2) % 7 }; wish = w; wishAge = -1.2 }
            spawnIn = 0.8
        }
    }
    private func munch(_ p: Piece) {
        friend.munch(0.9); friend.hop.kick(-1.4); friend.openTo = 0
        S.crunch(0.7); Haptic.buzz(6)
        for j in 0..<5 { sparks.add(3, face.x + Double(j - 2) * 8, face.y + k * 0.3, vx: Double(j - 2) * 40, vy: -80, life: 0.5, c: N1.c(Self.flesh[p.food]), size: 0.8) }
        World.shared.add(2)
    }
    /// 뜯어져 두 쪽이 된다
    private func split(_ i: Int) {
        guard pieces.indices.contains(i), pieces[i].area > 1 else { return }
        let p = pieces[i], x = splitsX(p), h = half(p)
        var a = p, b = p
        a.id = nextId; b.id = nextId + 1; nextId += 2
        if x { let m = (p.x0 + p.x1) / 2; a.x1 = m; b.x0 = m } else { let m = (p.y0 + p.y1) / 2; a.y1 = m; b.y0 = m }
        for (n, s) in [-1.0, 1.0].enumerated() {
            var q = n == 0 ? a : b
            let ox = x ? s * h.w / 2 : 0, oy = x ? 0 : s * h.h / 2, c = cos(p.rot), sn = sin(p.rot)
            q.pos = CGPoint(x: p.pos.x + ox * c - oy * sn + (x ? s * 5 : 0), y: p.pos.y + ox * sn + oy * c + (x ? 0 : s * 5))
            q.vx = (x ? s : Double.random(in: -0.3...0.3)) * 150; q.vy = (x ? Double.random(in: -0.3...0.3) : s) * 150
            q.spin = s * Double.random(in: 0.5...1.4) * (x ? 1 : -1); q.cut = 0; q.auto = false; q.pop.kick(2.5)
            if n == 0 { a = q } else { b = q }
        }
        pieces.remove(at: i); pieces.append(a); pieces.append(b)
        S.thock(); S.crunch(0.8); S.wood(PENTA[p.area > 3 ? 3 : 6], 0.5); Haptic.buzz(11)
        let col = N1.c(Self.flesh[p.food])
        for _ in 0..<8 { sparks.add(3, p.pos.x, p.pos.y, vx: Double.random(in: -150...150), vy: Double.random(in: -220 ... -60), life: 0.5, c: col, size: 0.8) }
        friend.hop.kick(-1.6); friend.joy = max(friend.joy, 0.5); saw = 1; hintT = 0
        World.shared.add(2)
    }
    /// 끌던 조각을 놓았다: 짝에 붙이거나, 접시에 담거나, 입에 넣거나
    private func drop(_ id: Int) {
        guard let i = index(id) else { return }
        let p = pieces[i]
        if serving < 0, hypot(p.pos.x - face.x, p.pos.y - (face.y + k * 0.2)) < k * 1.1 {
            let ok = p.food == wish
            munch(p); pieces.remove(at: i); friend.joy = 0.9
            if ok { friend.cheer(1); N1.voice(friend.kind) }
            return
        }
        for j in pieces.indices where j != i && pieces[j].inst == p.inst && !pieces[j].plate && pieces[j].cut < 0.05 {
            let q = pieces[j]
            let sx = p.y0 == q.y0 && p.y1 == q.y1 && (p.x1 == q.x0 || q.x1 == p.x0), sy = p.x0 == q.x0 && p.x1 == q.x1 && (p.y1 == q.y0 || q.y1 == p.y0)
            guard sx || sy, hypot(p.pos.x - q.pos.x, p.pos.y - q.pos.y) < R * 1.5 else { continue }
            var m = q                                                    // 찍! 다시 붙는다
            m.x0 = min(p.x0, q.x0); m.x1 = max(p.x1, q.x1); m.y0 = min(p.y0, q.y0); m.y1 = max(p.y1, q.y1)
            m.pos = CGPoint(x: (p.pos.x + q.pos.x) / 2, y: (p.pos.y + q.pos.y) / 2); m.rot = 0; m.spin = 0; m.vx = 0; m.vy = 0; m.id = nextId; nextId += 1; m.pop.kick(4)
            pieces.remove(at: max(i, j)); pieces.remove(at: min(i, j)); pieces.append(m)
            S.crunch(0.5); S.click(true); S.squish(0.5); Haptic.buzz(10)
            for a in 0..<6 { let an = Double(a) / 6 * TAU; sparks.add(0, m.pos.x, m.pos.y, vx: cos(an) * 110, vy: sin(an) * 110 - 50, life: 0.45, c: .white, size: 0.7) }
            return
        }
        if serving < 0, hypot(p.pos.x - plate.x, p.pos.y - plate.y) < plateR * 1.15 {
            let d = max(1, hypot(p.pos.x - plate.x, p.pos.y - plate.y)), lim = min(d, plateR * 0.5)
            pieces[i].plate = true; pieces[i].off = CGPoint(x: (p.pos.x - plate.x) / d * lim, y: (p.pos.y - plate.y) / d * lim * 0.6 - 4); pieces[i].pop.kick(3); pieces[i].rot = 0
            S.glass(PENTA[4 + pieces.filter { $0.plate }.count % 5], 0.4); S.wood(PENTA[5], 0.3); Haptic.buzz(7); hintT = 3
            return
        }
        pieces[i].pop.kick(1.5); S.wood(PENTA[1], 0.35); Haptic.buzz(4)
    }

    // MARK: 그리기
    func draw(_ ctx: GraphicsContext) {
        guard W > 0, started else { return }
        let T = clock.T, k = k, R = R, b = board, cy = counterY
        kitchen(ctx)
        if pad { buddy.draw(ctx, seat.x - k * 2.5, cy, k: k * 0.85, t: T) }
        if plateDrag != nil || grabs.values.contains(where: { $0.moved }) { N1.glow(ctx, face.x, face.y, k * 1.3, t: T, col: .white) }
        friend.draw(ctx, seat.x, cy, k: k, t: T)
        // 조리대
        N1.fill(ctx, CGRect(x: -BLEED, y: cy, width: W + BLEED * 2, height: H - cy + BLEED), N1.c(0xd9c2a0))
        N1.fill(ctx, CGRect(x: -BLEED, y: cy, width: W + BLEED * 2, height: 8), N1.c(0xeedcc0)); N1.fill(ctx, CGRect(x: -BLEED, y: cy + 8, width: W + BLEED * 2, height: 5), .black.opacity(0.06))
        // 바구니
        let bk = basket, bw = R * 1.5
        for (i, dx) in [-0.5, 0.5, 0.0].enumerated() { var g = ctx; g.translateBy(x: bk.x + dx * bw * 0.7, y: bk.y - R * 1.15 - Double(i / 2) * R * 0.3); g.scaleBy(x: 0.55, y: 0.55); food(Pen(g: g, k: R), [2, 1, 0][i], open: false) }
        N1.shadow(ctx, bk.x, bk.y + 4, bw * 0.9)
        ctx.fill(Pen(g: ctx, k: bw).path([(bk.x / bw - 0.95, bk.y / bw - 0.8), (bk.x / bw + 0.95, bk.y / bw - 0.8), (bk.x / bw + 0.72, bk.y / bw), (bk.x / bw - 0.72, bk.y / bw)]), with: .color(N1.c(0xc9975a)))
        for j in 0..<3 { N1.rr(ctx, bk.x - bw * 0.9 + Double(j) * 3, bk.y - R * 1.02 + Double(j) * R * 0.34, bw * 1.8 - Double(j) * 6, 5, 2.5, N1.c(0xa97a44, 0.7)) }
        N1.rr(ctx, bk.x - bw, bk.y - R * 1.3, bw * 2, R * 0.2, R * 0.1, N1.c(0xddb07a))
        // 도마
        N1.shadow(ctx, b.midX, b.maxY + 6, b.width * 0.5, 0.1)
        N1.wood(ctx, b, radius: 26, col: N1.c(0xf2dfb8), edge: 9)
        ctx.fill(ellipsePath(b.maxX - 28, b.minY + 28, 11, 11), with: .color(N1.c(0xd9c2a0)))
        // 칼 받침
        let kh = knifeHome
        N1.rr(ctx, kh.x - R * 0.9, kh.y + 2, R * 1.8, R * 0.34, R * 0.14, N1.c(0xb58a58)); N1.rr(ctx, kh.x - R * 0.9, kh.y - 2, R * 1.8, R * 0.3, R * 0.14, N1.c(0xddb987))
        if knifeFinger == nil, chop == nil, T.truncatingRemainder(dividingBy: 7) > 5.5, serving < 0 { N1.glow(ctx, kh.x, kh.y - R * 0.3, R * 1.3, t: T, col: .white) }
        // 접시
        if hintT > 6.5, pieces.contains(where: { $0.plate }), plateDrag == nil, serving < 0 { N1.glow(ctx, plate.x, plate.y, plateR * 1.3, t: T, col: .white) }
        N1.shadow(ctx, plate.x, plate.y + plateR * 0.36, plateR * (plateDrag == nil ? 0.9 : 1.05), plateDrag == nil ? 0.12 : 0.08)
        ctx.fill(ellipsePath(plate.x, plate.y + 5, plateR, plateR * 0.62), with: .color(N1.c(0x6fb3cf)))
        ctx.fill(ellipsePath(plate.x, plate.y, plateR, plateR * 0.62), with: .color(N1.c(0x9fd3e8)))
        ctx.fill(ellipsePath(plate.x, plate.y + 2, plateR * 0.72, plateR * 0.42), with: .color(N1.c(0xc6e6f2)))
        ctx.fill(ellipsePath(plate.x - plateR * 0.5, plate.y - plateR * 0.3, plateR * 0.2, plateR * 0.06, -0.5), with: .color(.white.opacity(0.5)))
        // 조각: 접시 위 → 도마 위 → 들린 것
        let held = Set(grabs.values.map { $0.piece })
        for p in pieces where p.plate && !held.contains(p.id) { pieceDraw(ctx, p, lift: false) }
        for p in pieces where !p.plate && !held.contains(p.id) { pieceDraw(ctx, p, lift: false) }
        if serving < 0 { bubble(ctx) }
        for p in pieces where held.contains(p.id) { pieceDraw(ctx, p, lift: true) }
        knifeDraw(ctx)
        sparks.draw(ctx)
    }
    private func kitchen(_ ctx: GraphicsContext) {
        let T = clock.T, cy = counterY, u = u
        N1.room(ctx, W, H, floorY: cy + 30, wall: 0xeaf4f1, tint: 0xffffff, floor: 0xd9c2a0, pattern: 3, plank: false)
        let wx = tall ? W * 0.06 : W * 0.04, ww = min(u * 0.34, 190), wy = max(H * 0.1, cy - k * 2.9)
        N1.window(ctx, CGRect(x: wx + 10, y: wy, width: ww, height: min(ww * 0.9, cy - wy - R * 1.7)), t: T)
        let sx = W - ww - (tall ? 24 : W * 0.05), sy = wy + ww * 0.42
        if sx > seat.x + k * 3.2 {
            N1.shelf(ctx, sx, sy, ww)
            for (i, c) in [Color.coral, .mustard, .sage].enumerated() { let x = sx + ww * (0.2 + 0.3 * Double(i)), q = min(26.0, ww * 0.13); N1.rr(ctx, x - q * 0.7, sy - q * 2, q * 1.4, q * 2, q * 0.35, .white.opacity(0.75)); N1.rr(ctx, x - q * 0.7, sy - q * 1.3, q * 1.4, q * 1.3, q * 0.35, c.opacity(0.8)); N1.rr(ctx, x - q * 0.8, sy - q * 2.25, q * 1.6, q * 0.4, q * 0.15, N1.c(0xddb987)) }
        }
        if pad { N1.plant(ctx, W - 90, cy, k: 64, t: T); N1.frame(ctx, W / 2, wy + 20, 110, .pumpkin, t: T) }
    }
    private func bubble(_ ctx: GraphicsContext) {
        let k = k, br = k * 0.62, sc = N1.pop(wishAge - 0.4, 0.3)
        guard sc > 0.02 else { return }
        let c = CGPoint(x: min(W - br - 6, face.x + k * 1.15 + br * 0.6), y: max(H * 0.09 + br, face.y - k * 0.75))
        var g = ctx; g.translateBy(x: c.x, y: c.y); g.scaleBy(x: sc, y: sc); g.translateBy(x: -c.x, y: -c.y)
        N1.bubble(g, c.x, c.y, br, tail: face, t: clock.T)
        var f = g; f.translateBy(x: c.x, y: c.y + sin(clock.T * 2) * 2); f.scaleBy(x: br * 0.5 / R, y: br * 0.5 / R)
        food(Pen(g: f, k: R), wish, open: false)
    }
    private func pieceDraw(_ ctx: GraphicsContext, _ p: Piece, lift: Bool) {
        let R = R, a = Self.asp[p.food], open = p.area < 3.9
        var pos = p.pos
        if p.fly < 1 { let e = N1.ease(p.fly); pos = CGPoint(x: p.from.x + (p.pos.x - p.from.x) * e, y: p.from.y + (p.pos.y - p.from.y) * e - sin(e * .pi) * R * 1.6) }
        let h = half(p), sc = (lift ? 1.1 : 1) * (1 + p.pop.x * 0.05)
        N1.shadow(ctx, pos.x, pos.y + h.h * 0.9 + (lift ? 12 : 2), h.w * (lift ? 1.0 : 0.9), lift ? 0.08 : 0.12)
        var g = ctx; g.translateBy(x: pos.x, y: pos.y - (lift ? 8 : 0)); g.rotate(by: .radians(p.rot + (p.fly < 1 ? p.fly * TAU : 0))); g.scaleBy(x: sc * (1 + p.pop.x * 0.04), y: sc * (1 - p.pop.x * 0.04))
        g.translateBy(x: -(p.x0 + p.x1) / 2 * a.w * R, y: -(p.y0 + p.y1) / 2 * a.h * R)
        func part(_ x0: Double, _ x1: Double, _ y0: Double, _ y1: Double, dx: Double, dy: Double, open: Bool) {
            var q = g; q.translateBy(x: dx, y: dy)
            q.volume(CGRect(x: x0 * a.w * R, y: y0 * a.h * R, width: (x1 - x0) * a.w * R, height: (y1 - y0) * a.h * R)) { l in
                if x1 - x0 < 1.99 || y1 - y0 < 1.99 { l.clip(to: Path(roundedRect: CGRect(x: x0 * a.w * R, y: y0 * a.h * R - (y0 <= -1 ? R : 0), width: (x1 - x0) * a.w * R, height: (y1 - y0) * a.h * R + (y0 <= -1 ? R : 0)), cornerRadius: 3)) }
                self.food(Pen(g: l, k: R), p.food, open: open)
            }
        }
        if p.cut > 0.01, p.area > 1 {                                    // 뜯어지는 중: 벌어진 틈으로 속이 보인다
            let gap = p.cut * R * 0.11, x = splitsX(p), mx = (p.x0 + p.x1) / 2, my = (p.y0 + p.y1) / 2
            if !open { let fw = x ? gap * 2 + 4 : h.w * 1.7, fh = x ? h.h * 1.7 : gap * 2 + 4; N1.rr(g, mx * a.w * R - fw / 2, my * a.h * R - fh / 2, fw, fh, 3, N1.c(Self.flesh[p.food])) }
            if x { part(p.x0, mx, p.y0, p.y1, dx: -gap, dy: 0, open: open); part(mx, p.x1, p.y0, p.y1, dx: gap, dy: 0, open: open) }
            else { part(p.x0, p.x1, p.y0, my, dx: 0, dy: -gap, open: open); part(p.x0, p.x1, my, p.y1, dx: 0, dy: gap, open: open) }
        } else { part(p.x0, p.x1, p.y0, p.y1, dx: 0, dy: 0, open: open) }
    }
    /// 먹을거리 하나(붓의 원점이 가운데, 단위 R). open이면 자른 속
    private func food(_ d: Pen, _ i: Int, open: Bool) {
        switch i {
        case 0:
            let red = N1.c(0xe2463f)
            for s in [-1.0, 1.0] { d.e(s * 0.3, 0.03, 0.68, 0.92, red) }
            if open { for s in [-1.0, 1.0] { d.e(s * 0.27, 0.03, 0.58, 0.8, N1.c(0xfdf3d6)) }; d.e(0, 0.06, 0.22, 0.38, N1.c(0xf5e3ad)); for s in [-1.0, 1.0] { d.e(s * 0.09, 0.06, 0.055, 0.11, .walnut, s * 0.3) } }
            else { d.e(-0.48, -0.36, 0.15, 0.28, .white.opacity(0.35), 0.4); d.l([(0, -0.74), (0.1, -1.16)], .walnut, 0.1); d.e(0.36, -1.06, 0.27, 0.12, N1.c(0x5fbf7a), -0.5) }
        case 1:
            d.e(0, 0, 0.92, 0.92, N1.c(0xf59a2e))
            if open {
                d.e(0, 0, 0.8, 0.8, N1.c(0xfde6b8))
                for j in 0..<8 { let a = Double(j) / 8 * TAU + 0.39; d.p([(cos(a) * 0.1, sin(a) * 0.1), (cos(a - 0.3) * 0.72, sin(a - 0.3) * 0.72), (cos(a) * 0.76, sin(a) * 0.76), (cos(a + 0.3) * 0.72, sin(a + 0.3) * 0.72)], N1.c(0xf8ae48)) }
            } else { d.e(-0.36, -0.4, 0.2, 0.13, .white.opacity(0.35), -0.6); for (x, y) in [(0.3, 0.2), (-0.2, 0.42), (0.42, -0.2), (0.05, 0.6)] { d.e(x, y, 0.035, 0.035, N1.c(0xe0851f)) }; d.star(0, -0.74, 0.14, N1.c(0x5fbf7a)) }
        case 2:
            d.e(0, 0, 1.2, 0.95, N1.c(0x4fa35a))
            if open { d.e(0, 0, 1.08, 0.84, N1.c(0xe9f4d2)); d.e(0, 0, 0.98, 0.75, N1.c(0xf0566a)); for (x, y) in [(-0.6, -0.2), (-0.3, 0.3), (0.0, -0.36), (0.32, 0.26), (0.62, -0.16), (-0.1, 0.05), (0.2, -0.05)] { d.e(x, y, 0.045, 0.075, .ink, x) } }
            else { for x in [-0.8, -0.4, 0.0, 0.4, 0.8] { d.e(x, 0, 0.09, 0.93 * (1 - x * x / 1.44).squareRoot(), N1.c(0x2f7d45)) }; d.e(-0.6, -0.5, 0.22, 0.1, .white.opacity(0.3), -0.5) }
        case 3:
            let skin = N1.c(0x3f6b3a)
            d.e(0, 0.14, 0.78, 0.84, skin); d.e(0, -0.42, 0.5, 0.56, skin)
            if open { d.e(0, 0.14, 0.66, 0.72, N1.c(0xc6da7c)); d.e(0, -0.4, 0.39, 0.45, N1.c(0xc6da7c)); d.e(0, 0.1, 0.5, 0.58, N1.c(0xe6ec9e)); d.e(0, 0.2, 0.3, 0.32, N1.c(0x8a5a3c)); d.e(-0.08, 0.1, 0.1, 0.08, N1.c(0xb07a52)) }
            else { for (x, y) in [(-0.3, 0.3), (0.25, 0.1), (0.1, 0.55), (-0.1, -0.4), (0.4, 0.5)] { d.e(x, y, 0.05, 0.04, N1.c(0x2f5530)) }; d.e(-0.25, -0.6, 0.1, 0.2, .white.opacity(0.25), 0.3) }
        case 4:
            d.e(0, 0, 1.0, 0.82, N1.c(0x9a7a4a))
            if open { d.e(0, 0, 0.9, 0.72, N1.c(0x9ccc4a)); d.e(0, 0, 0.72, 0.56, N1.c(0xb2da5e)); d.e(0, 0, 0.3, 0.2, N1.c(0xf2f6d6)); for j in 0..<12 { let a = Double(j) / 12 * TAU; d.e(cos(a) * 0.5, sin(a) * 0.36, 0.035, 0.055, .ink, a + 1.57) } }
            else { for (x, y) in [(-0.5, 0.2), (0.3, 0.3), (0.0, -0.4), (0.55, -0.1), (-0.2, 0.5), (-0.6, -0.25)] { d.l([(x, y), (x + 0.06, y - 0.07)], N1.c(0x7a5d34), 0.04) }; d.e(-0.4, -0.42, 0.2, 0.09, .white.opacity(0.25), -0.5) }
        case 5:
            let shell = N1.c(0xf3dfc0)
            d.e(0, 0.12, 0.76, 0.86, shell); d.e(0, -0.3, 0.56, 0.68, shell)
            if open { d.e(0, 0.12, 0.69, 0.79, .white); d.e(0, -0.3, 0.49, 0.61, .white); d.e(0, 0.16, 0.37, 0.38, .mustard); d.e(-0.1, 0.06, 0.13, 0.1, N1.c(0xfbe08a)) }
            else { for (x, y) in [(-0.3, 0.3), (0.3, 0.0), (0.0, 0.6), (-0.1, -0.4)] { d.e(x, y, 0.045, 0.04, N1.c(0xd9b98a)) }; d.e(-0.25, -0.5, 0.1, 0.2, .white.opacity(0.5), 0.3) }
        default:
            d.r(-1.55, -0.66, 3.1, 1.5, 0.62, N1.c(0xc98a4a))
            if open { d.r(-1.42, -0.56, 2.84, 1.28, 0.52, N1.c(0xfbeed2)); for (x, y) in [(-1.0, 0.1), (-0.5, -0.2), (0.0, 0.3), (0.45, -0.1), (0.95, 0.2), (-0.2, -0.3), (0.7, 0.42)] { d.e(x, y, 0.07, 0.05, N1.c(0xefd9ae)) } }
            else { d.r(-1.45, -0.74, 2.9, 0.9, 0.45, N1.c(0xdda35f)); for x in [-0.8, 0.0, 0.8] { d.l([(x - 0.2, -0.1), (x + 0.2, -0.56)], N1.c(0xf7e2bc), 0.1) } }
        }
    }
    private func knifeDraw(_ ctx: GraphicsContext) {
        let R = R, on = knifeFinger != nil || chop != nil, T = clock.T
        var a = on ? -0.5 : 0.0, dy = 0.0
        if let c = chop { let e = min(1, c.t / 0.16); a = -0.9 + e * 0.6; dy = c.t > 0.16 ? sin(T * 34) * 3 : 0 }
        if on { N1.shadow(ctx, knife.x + R * 0.5, knife.y + R * 0.7, R * 1.1, 0.1) }
        var g = ctx; g.translateBy(x: knife.x + sin(T * 40) * saw * 2.5, y: knife.y + dy - (on ? 0 : R * 0.2)); g.rotate(by: .radians(a + sin(T * 34) * saw * 0.06))
        g.volume(CGRect(x: -R * 1.2, y: -R, width: R * 3.4, height: R * 1.4)) { l in
            let d = Pen(g: l, k: R)
            var blade = Path()                                           // 날: 아래가 반듯하고 끝이 둥글다
            blade.move(to: CGPoint(x: -1.1 * R, y: 0)); blade.addLine(to: CGPoint(x: 0.9 * R, y: 0)); blade.addLine(to: CGPoint(x: 0.9 * R, y: -0.52 * R))
            blade.addQuadCurve(to: CGPoint(x: -1.1 * R, y: 0), control: CGPoint(x: -0.9 * R, y: -0.62 * R))
            l.fill(blade, with: .color(N1.c(0xf6ead2))); d.r(-1.0, -0.09, 1.9, 0.09, 0.03, N1.c(0xdcc8a2))
            d.r(0.82, -0.56, 1.3, 0.5, 0.2, N1.c(0xc98f55)); d.r(0.82, -0.56, 1.3, 0.16, 0.08, N1.c(0xdca870)); for x in [1.2, 1.7] { d.e(x, -0.3, 0.07, 0.07, N1.c(0x8a5c38)) }
        }
    }

    // MARK: 손
    private func hit(_ p: CGPoint) -> Int? {
        for i in pieces.indices.reversed() where pieces[i].fly >= 1 {
            let h = half(pieces[i]); if abs(p.x - pieces[i].pos.x) < max(h.w, 26) + 6, abs(p.y - pieces[i].pos.y) < max(h.h, 26) + 6 { return i }
        }
        return nil
    }
    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        switch phase {
        case .began:
            hintT = min(hintT, 5)
            if serving >= 0 { friend.hop.kick(-1); N1.poke(&sparks, p); return }
            if knifeFinger == nil, hypot(p.x - knife.x, p.y - knife.y) < R * 1.3, chop == nil { knifeFinger = id; knifeP = p; S.wood(PENTA[6], 0.5); Haptic.buzz(6); return }
            if let i = hit(p), !grabs.values.contains(where: { $0.piece == pieces[i].id }) {
                grabs[id] = (pieces[i].id, pieces[i].pos.x - p.x, pieces[i].pos.y - p.y, p, false)
                pieces[i].plate = false; pieces[i].vx = 0; pieces[i].vy = 0; pieces[i].spin = 0; pieces[i].pop.kick(2)
                let pc = pieces.remove(at: i); pieces.append(pc)
                S.pop(); S.wood(PENTA[3 + pc.food % 5], 0.3); Haptic.buzz(6); return
            }
            if hypot(p.x - plate.x, p.y - plate.y) < plateR * 1.05, plateDrag == nil { plateDrag = (id, p, p); S.glass(PENTA[5], 0.4); Haptic.buzz(5); return }
            if hypot(p.x - face.x, p.y - face.y) < k * 1.1 {
                if pieces.contains(where: { $0.plate }) { serving = -0.02 } else { friend.hop.kick(-2.5); friend.joy = 0.6; N1.voice(friend.kind); Haptic.buzz(5) }
                return
            }
            if knifeFinger == nil, chop == nil, p.y > counterY { knifeFinger = id; knifeP = p; S.wood(PENTA[6], 0.4); Haptic.buzz(4); return }   // 빈 데: 칼이 달려온다
            N1.poke(&sparks, p)
        case .moved:
            if plateDrag?.id == id { plateDrag?.p = p; return }
            if var g = grabs[id], let i = index(g.piece) {
                if hypot(p.x - g.start.x, p.y - g.start.y) > 12 { g.moved = true; grabs[id] = g }
                pieces[i].pos = CGPoint(x: p.x + g.dx, y: p.y + g.dy - (g.moved ? R * 0.35 : 0)); return
            }
            guard knifeFinger == id else { return }
            let dist = hypot(p.x - knifeP.x, p.y - knifeP.y)
            knifeP = p
            guard let i = hit(p), pieces[i].area > 1, !pieces[i].plate, !pieces[i].auto else { return }
            let h = half(pieces[i])                                      // 칼이 지나간 만큼 뜯어진다
            pieces[i].cut += dist / (min(h.w, h.h) * 1.7); pieces[i].touched = clock.T; saw = 1; grain += dist
            if grain > 13 { grain = 0; S.crunch(0.13 + min(0.15, dist * 0.02)); Haptic.buzz(3) }
        case .ended:
            if let d = plateDrag, d.id == id {
                plateDrag = nil
                let tap = hypot(p.x - d.start.x, p.y - d.start.y) < 14, has = pieces.contains { $0.plate }
                if has, tap || p.y < counterY + plateR * 0.4 || hypot(p.x - face.x, p.y - face.y) < k * 2.3 { serving = -0.02 }
                else { S.glass(PENTA[3], 0.3); Haptic.buzz(3) }
                return
            }
            if let g = grabs.removeValue(forKey: id) {
                if !g.moved, let i = index(g.piece), pieces[i].area > 1, chop == nil, knifeFinger == nil { chop = (g.piece, 0); S.tick(2) }   // 톡: 칼이 와서 썰어 준다
                else { drop(g.piece) }
                return
            }
            if knifeFinger == id {
                knifeFinger = nil
                for i in pieces.indices where pieces[i].cut > 0.4 && pieces[i].area > 1 { pieces[i].auto = true }
            }
        }
    }
}

extension Play {
    static let cutting = Play(id: "cutting", name: "과일 썰기", hint: "나무칼로 과일을 쓱 썰어요.", make: { CuttingPlay() }) { g, t in
        let gap = (sin(t * 1.6) * 0.5 + 0.5) * 7, wood = Color(hex: 0xf2dfb8)
        g.fill(Path(roundedRect: CGRect(x: 10, y: 74, width: 80, height: 13), cornerRadius: 6), with: .color(Color(hex: 0xcfae7c)))
        g.fill(Path(roundedRect: CGRect(x: 10, y: 71, width: 80, height: 12), cornerRadius: 6), with: .color(wood))
        for s in [-1.0, 1.0] {                                            // 벌어졌다 붙는 사과
            var c = g; c.translateBy(x: 46 + s * gap, y: 50); c.rotate(by: .radians(s * gap * 0.02))
            c.clip(to: Path(CGRect(x: s < 0 ? -30 : 0, y: -34, width: 30, height: 64)))
            let d = Pen(g: c, k: 22)
            for q in [-1.0, 1.0] { d.e(q * 0.3, 0.03, 0.68, 0.92, Color(hex: 0xe2463f)) }
            if gap > 1.5 { for q in [-1.0, 1.0] { d.e(q * 0.27, 0.03, 0.58, 0.8, Color(hex: 0xfdf3d6)) }; d.e(s * 0.09, 0.06, 0.055, 0.11, .walnut) }
            else { d.e(-0.48, -0.36, 0.15, 0.28, .white.opacity(0.35), 0.4) }
            if s > 0, gap <= 1.5 { d.e(0.36, -1.06, 0.27, 0.12, Color(hex: 0x5fbf7a), -0.5) }
        }
        var k = g; k.translateBy(x: 60, y: 30 + gap * 1.5); k.rotate(by: .radians(-0.9))
        let d = Pen(g: k, k: 13)
        d.p([(-1.3, 0), (0.7, 0), (0.7, -0.5), (-0.9, -0.5)], Color(hex: 0xf6ead2)); d.r(0.62, -0.55, 1.3, 0.5, 0.2, Color(hex: 0xc98f55))
    }
}
