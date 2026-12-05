import SwiftUI

/// 기찻길 잇기: 네모난 나무 길 조각(곧은 길·굽은 길)이 끊어진 고리 모양으로 놓여 있다. 조각을 누르면 90°씩 돈다.
/// 꼬마 기차는 길이 이어진 데까지 칙칙폭폭 달리다가 끊어진 곳에서 멈춰 되돌아온다.
/// 고리가 다 이어지면 기적을 울리며 빙빙 돈다. 판마다 길 모양이 새로 놓이고, 늘 풀 수 있다.
final class TrackPlay: ToyModel {
    private static let dx = [0.0, 1, 0, -1], dy = [-1.0, 0, 1, 0]   // 0 위, 1 오른쪽, 2 아래, 3 왼쪽
    private var clock = Clock(), sparks = Sparks(), bear = QeFriend(.bear, hat: 4, tint: .sky)
    private var W = 0.0, H = 0.0
    private var cols = 0, rows = 0, builtWide = false
    private var turnT: [Double] = []     // 돌린 뒤 지난 시간(살짝 지나쳤다 돌아온다)
    private var bonk = 9.0, look = CGPoint.zero
    private var mask: [Int] = []          // 칸마다 길이 난 방향(비트). 0은 풀밭
    private var spin: [Double] = []       // 도는 중인 각도(0으로 잦아든다)
    private var wig: [Double] = []
    private var pending: Set<Int> = []    // 기차가 지나간 뒤에 돌릴 칸
    private var station = 0, stationOut = 0
    private var cell = 0, inDir = 0, outDir = 0, prog = 0.5, wait = 0.0, moving = false, hop = 9.0
    private var doneT = -1.0, round = 0

    private var wide: Bool { W > H }
    private var pad: Bool { Qe.pad(W, H) }
    private var wallY: Double { wide ? 0 : H * 0.2 }      // 세로 화면 위쪽의 벽(가로 화면은 왼쪽에 친구 자리를 둔다)
    private var sideW: Double { wide ? min(W * 0.2, 230) : 0 }
    private var s: Double { min((W - sideW) * 0.9 / Double(cols), (H - wallY) * (wide ? 0.84 : 0.8) / Double(rows), 150) }
    private var mid: (x: Double, y: Double) { (sideW + (W - sideW) / 2, wide ? H * 0.53 : wallY + (H - wallY) * 0.5) }
    private var bk: Double { clamp(Qe.unit(W, H) * 0.1, 36, 58) }
    private var bearAt: (x: Double, y: Double) { wide ? (sideW * 0.5 + 6, H * 0.62) : (W * 0.2, wallY + bk * 0.9) }   // 곰의 발밑
    private func center(_ i: Int) -> (x: Double, y: Double) {
        (mid.x + (Double(i % cols) + 0.5 - Double(cols) / 2) * s, mid.y + (Double(i / cols) + 0.5 - Double(rows) / 2) * s)
    }
    private func neighbor(_ i: Int, _ d: Int) -> Int? {
        let c = i % cols + Int(Self.dx[d]), r = i / cols + Int(Self.dy[d])
        return c >= 0 && c < cols && r >= 0 && r < rows ? r * cols + c : nil
    }
    private func has(_ i: Int, _ d: Int) -> Bool { mask[i] & (1 << d) != 0 }
    private func other(_ i: Int, _ d: Int) -> Int { (0..<4).first { has(i, $0) && $0 != d } ?? d }
    private func turned(_ m: Int) -> Int { ((m << 1) | (m >> 3)) & 15 }

    /// 새 판: 칸 사이의 '네모'를 몇 개 이어 고르고 그 둘레를 길로 삼는다 → 늘 닫힌 고리 하나. 그다음 몇 조각을 돌려 놓는다.
    private func build() {
        builtWide = wide
        if pad { cols = wide ? 5 : 4; rows = wide ? 4 : 5 } else { cols = wide ? 4 : 3; rows = wide ? 3 : 4 }   // 큰 화면에는 조각을 더 놓는다
        let cells = cols * rows
        let fc = cols - 1, fr = rows - 1
        var faces: Set<Int> = [Int.random(in: 0..<(fc * fr))]
        let want = Int.random(in: 2...min(fc * fr, pad ? 7 : 6))
        while faces.count < want {
            let f = faces.randomElement() ?? 0, d = Int.random(in: 0..<4)
            let x = f % fc + Int(Self.dx[d]), y = f / fc + Int(Self.dy[d])
            if x >= 0, x < fc, y >= 0, y < fr { faces.insert(y * fc + x) }
        }
        func inside(_ x: Int, _ y: Int) -> Bool { x >= 0 && x < fc && y >= 0 && y < fr && faces.contains(y * fc + x) }
        mask = [Int](repeating: 0, count: cells); spin = [Double](repeating: 0, count: cells); wig = [Double](repeating: 9, count: cells); turnT = [Double](repeating: 9, count: cells)
        for r in 0..<rows {
            for c in 0..<cols {
                let i = r * cols + c
                if c + 1 < cols, inside(c, r - 1) != inside(c, r) { mask[i] |= 2; mask[i + 1] |= 8 }
                if r + 1 < rows, inside(c - 1, r) != inside(c, r) { mask[i] |= 4; mask[i + cols] |= 1 }
            }
        }
        let loop = mask.indices.filter { mask[$0] != 0 }
        station = loop.filter { mask[$0] == 5 || mask[$0] == 10 }.randomElement() ?? loop[0]
        stationOut = (0..<4).first { has(station, $0) } ?? 0
        cell = station; outDir = stationOut; inDir = other(station, outDir); prog = 0.5; wait = 0
        guard Qe.demo != 1 else { pending = []; doneT = 0; bear.cheer(); return }   // (확인용) 다 이어진 모습
        for i in loop.filter({ $0 != station }).shuffled().prefix(3 + round) {   // 판이 갈수록 더 많이 흐트러진다
            let straight = mask[i] == 5 || mask[i] == 10
            for _ in 0..<(straight ? 1 : Int.random(in: 1...3)) { mask[i] = turned(mask[i]) }
        }
        pending = []; doneT = -1
    }

    /// 역에서 출발해 한 바퀴 돌아올 수 있는가
    private func closed() -> Bool {
        var c = station, d = stationOut
        for _ in 0...mask.count {
            guard let n = neighbor(c, d), has(n, (d + 2) % 4) else { return false }
            if n == station { return true }
            d = other(n, (d + 2) % 4); c = n
        }
        return false
    }

    /// 칸 가운데를 원점으로, 들어온 쪽에서 나가는 쪽으로 t(0…1)만큼 간 자리와 향하는 각도
    private func along(_ a: Int, _ b: Int, _ t: Double) -> (x: Double, y: Double, ang: Double) {
        let h = s / 2, ax = Self.dx[a], ay = Self.dy[a], bx = Self.dx[b], by = Self.dy[b]
        if (a + 2) % 4 == b { return ((ax + (bx - ax) * t) * h, (ay + (by - ay) * t) * h, atan2(by, bx)) }
        let a0 = atan2(-by, -bx)
        var d = atan2(-ay, -ax) - a0
        if d > .pi { d -= TAU } else if d < -.pi { d += TAU }
        let ang = a0 + d * t
        return ((ax + bx + cos(ang)) * h, (ay + by + sin(ang)) * h, ang + (d > 0 ? .pi / 2 : -.pi / 2))
    }
    private var train: (x: Double, y: Double, ang: Double) {
        let c = center(cell), q = along(inDir, outDir, prog)
        return (c.x + q.x, c.y + q.y, q.ang)
    }
    private func ahead() -> Int? {
        guard let n = neighbor(cell, outDir), has(n, (outDir + 2) % 4), abs(spin[n]) < 0.3 else { return nil }
        return n
    }

    func tick(_ date: Date, _ size: CGSize) {
        W = size.width; H = size.height
        if mask.isEmpty || wide != builtWide || cols * rows != mask.count || (pad ? 20 : 12) != mask.count { build() }
        let dt = clock.step(date); sparks.tick(dt); bear.tick(dt)
        hop += dt; bonk += dt
        for i in spin.indices { turnT[i] += dt; spin[i] = turnT[i] < 0.6 ? -.pi / 2 * exp(-turnT[i] * 9) * cos(turnT[i] * 13) : 0; wig[i] += dt }
        let tp = train
        if moving || doneT >= 0 { bear.watch(tp.x, tp.y, from: bearAt.x, bearAt.y, k: bk) }
        for i in pending where i != cell { pending.remove(i); rotate(i) }
        // 기차: 앞이 이어져 있으면 달리고, 끊겼으면 잠깐 섰다가 되돌아간다
        let next = ahead(), before = prog
        prog = min(next == nil ? 0.8 : 2, prog + (doneT >= 0 ? 2.6 : 1.4) * dt)
        moving = prog > before
        if moving, Int(before * 3) != Int(prog * 3) {
            let p = train
            S.drum(110 + Double.random(in: -6...6), 0.1); sparks.add(6, p.x - cos(p.ang) * s * 0.1, p.y - s * 0.16, vx: -cos(p.ang) * 24, vy: -46, life: 0.8, size: 0.8)
        }
        if prog >= 1, let n = next {
            cell = n; inDir = (outDir + 2) % 4; outDir = other(n, inDir); prog -= 1
            S.knock(.wood, 0.35); Haptic.buzz(4)
        } else if !moving {
            wait += dt
            if wait == dt { bonk = 0; S.knock(.wood, 0.25) }                                    // 끊긴 데서 콩 하고 멈춘다
            if wait > 0.7 { wait = 0; swap(&inDir, &outDir); prog = 1 - prog; S.tick(4) }
        }
        if moving { wait = 0 }
        if doneT >= 0 {
            doneT += dt
            if doneT > 4.4 { round += 1; build() }
        }
    }

    // MARK: 그리기
    private func rail(_ m: Int) -> Path {
        let ds = (0..<4).filter { m & (1 << $0) != 0 }
        var p = Path()
        guard ds.count == 2 else { return p }
        for j in 0...12 {
            let q = along(ds[0], ds[1], Double(j) / 12), pt = CGPoint(x: q.x, y: q.y)
            if j == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
        }
        return p
    }

    /// 놀이방 바닥과 깔개, 구석의 장난감들
    private func drawRoom(_ ctx: GraphicsContext) {
        let T = clock.T, q = bk
        if wide {
            ctx.fill(Path(Qe.full(W, H)), with: .color(Color(hex: 0xe6cfa6)))
            var y = -BLEED, row = 0
            while y < H + BLEED {
                ctx.fill(Path(CGRect(x: -BLEED, y: y, width: W + BLEED * 2, height: 2.5)), with: .color(.black.opacity(0.06)))
                var x = -BLEED + Double(row % 3) * 90
                while x < W + BLEED { ctx.fill(Path(CGRect(x: x, y: y, width: 2.5, height: 62)), with: .color(.black.opacity(0.045))); x += 270 }
                y += 62; row += 1
            }
        } else {
            Qe.room(ctx, W, H, floorY: wallY, wall: 0xe4eef3, floor: 0xe6cfa6, plank: 62)
            Qe.wallpaper(ctx, W, -BLEED, wallY - 14, kind: 1, c: .white, o: 0.4, step: 48)
            let wx = W * 0.77, ww = min(W * 0.3, q * 3.2), wh = min(wallY * 0.5, q * 1.9)
            Qe.window(ctx, CGRect(x: wx - ww / 2, y: wallY - 34 - wh, width: ww, height: wh), t: T, curtain: .mustard)
        }
        // 깔개
        let bw = Double(cols) * s, bh = Double(rows) * s, m = min(s * 0.16, 20), rug = Qe.box(mid.x, mid.y, bw + m * 2, bh + m * 2)
        ctx.fill(Path(roundedRect: rug.offsetBy(dx: 0, dy: 5), cornerRadius: s * 0.24), with: .color(.black.opacity(0.1)))
        ctx.fill(Path(roundedRect: rug, cornerRadius: s * 0.24), with: .color(Color(hex: 0x9fd8ac)))
        ctx.fill(Path(roundedRect: rug.insetBy(dx: m * 0.55, dy: m * 0.55), cornerRadius: s * 0.19), with: .color(Color(hex: 0xb4e2bd)))
        ctx.stroke(Path(roundedRect: rug.insetBy(dx: m * 0.3, dy: m * 0.3), cornerRadius: s * 0.21), with: .color(.white.opacity(0.7)), style: StrokeStyle(lineWidth: 3, lineCap: .round, dash: [7, 9]))
        if pad, !wide, Double(rug.minX) > q * 2.6 {                           // 큰 화면: 깔개 양옆 바닥에 장난감, 벽에 액자
            let lx = Double(rug.minX) * 0.5, rx = W - lx
            Qb.knick(ctx, 1, lx, mid.y - bh * 0.2, k: q * 1.3, T: T); Qb.knick(ctx, 0, lx + q * 0.2, mid.y + bh * 0.22, k: q * 1.7, T: T)
            Qb.knick(ctx, 4, rx, mid.y - bh * 0.28, k: q * 1.1, T: T); Qb.knick(ctx, 5, rx - q * 0.1, mid.y + bh * 0.12, k: q * 1.9, T: T)
            Qe.picture(ctx, CGRect(x: W * 0.4, y: wallY * 0.34, width: q * 1.9, height: q * 1.6), .train, t: T)
            Qe.picture(ctx, CGRect(x: W * 0.4 + q * 2.3, y: wallY * 0.42, width: q * 1.3, height: q * 1.3), .star, t: T, frame: .maple)
        }
        var g = ctx
        g.clip(to: Path(roundedRect: rug.insetBy(dx: m * 0.55, dy: m * 0.55), cornerRadius: s * 0.19))
        for i in 0..<(cols * rows) {                                         // 풀밭의 잔무늬
            let c = center(i), f = Double(i)
            g.fill(ellipsePath(c.x + sin(f * 2.3) * s * 0.3, c.y + cos(f * 1.7) * s * 0.3, s * 0.2, s * 0.14, f), with: .color(.white.opacity(0.16)))
            Qe.tuft(g, c.x - sin(f * 1.3) * s * 0.34, c.y + cos(f * 2.9) * s * 0.36, s * 0.07, c: Color(hex: 0x86c896), t: T)
        }
        // 구석 장난감: 쌓기 블록과 공, 남는 길 조각
        let lowY = wide ? H * 0.9 : min(H - q * 0.45, rug.maxY + (H - rug.maxY) * 0.62)
        if wide || H - rug.maxY > q * 1.2 {
            let bx = wide ? bearAt.x - q * 0.3 : W * 0.16
            Qe.shadow(ctx, bx + q * 0.3, lowY + q * 0.36, q * 1.0)
            Qe.wood(ctx, Qe.box(bx, lowY, q * 0.72, q * 0.72), radius: 7, .coral, grain: false, under: 5)
            Qe.wood(ctx, Qe.box(bx + q * 0.8, lowY, q * 0.72, q * 0.72), radius: 7, .sky, grain: false, under: 5)
            if wide || pad { Qe.wood(ctx, Qe.box(bx + q * 0.4, lowY - q * 0.74, q * 0.72, q * 0.72), radius: 7, .mustard, grain: false, under: 5) }
            if !wide {
                let ex = W * 0.8
                Qe.shadow(ctx, ex, lowY + q * 0.34, q * 0.5); Qe.solid(ctx, ellipsePath(ex, lowY, q * 0.4, q * 0.4), .plum, under: q * 0.1); ctx.fill(ellipsePath(ex, lowY - q * 0.02, q * 0.4, q * 0.13), with: .color(.white.opacity(0.5))); Qe.shine(ctx, ex - q * 0.14, lowY - q * 0.2, q * 0.1, q * 0.05)
            }
        }
        if wide {
            let ex = bearAt.x + q * 0.5, ey = H * 0.2
            Qe.shadow(ctx, ex, ey + q * 0.36, q * 0.5); Qe.solid(ctx, ellipsePath(ex, ey, q * 0.42, q * 0.42), .plum, under: q * 0.1); ctx.fill(ellipsePath(ex, ey - q * 0.02, q * 0.42, q * 0.13), with: .color(.white.opacity(0.5)))
        }
    }

    /// 나무 길 조각 하나(칸 가운데가 원점)
    private func drawTile(_ ctx: GraphicsContext, _ i: Int, hint: Bool) {
        let c = center(i), h = s * 0.47, T = clock.T, lift = turnT[i] < 0.3 ? sin(turnT[i] / 0.3 * .pi) : 0
        if hint { Qe.glow(ctx, c.x, c.y, s * 0.78, .mustard, t: T, o: 0.6) }
        ctx.fill(Path(roundedRect: Qe.box(c.x, c.y + 5 + lift * 6, h * 2, h * 2), cornerRadius: s * 0.12), with: .color(.black.opacity(0.13)))
        var g = ctx
        g.translateBy(x: c.x, y: c.y - lift * 5); g.rotate(by: .radians(spin[i] + (hint ? sin(T * 5) * 0.025 : 0))); g.scaleBy(x: 1 + lift * 0.07, y: 1 + lift * 0.07)
        let box = CGRect(x: -h, y: -h, width: h * 2, height: h * 2), plate = Path(roundedRect: box, cornerRadius: s * 0.12)
        g.fill(Path(roundedRect: box.offsetBy(dx: 0, dy: 5), cornerRadius: s * 0.12), with: .color(Color(hex: 0xb99363)))
        g.fill(plate, with: .color(hint ? Color(hex: 0xfaf0d2) : Color(hex: 0xf3e3c3)))
        var t = g
        t.clip(to: plate)
        for j in 0..<3 {                                                     // 나뭇결
            var l = Path(); let y = -h + h * 2 * (Double(j) + 0.5) / 3
            l.move(to: CGPoint(x: -h, y: y)); l.addQuadCurve(to: CGPoint(x: h, y: y + 4), control: CGPoint(x: 0, y: y - 9 + Double((i + j) % 3) * 7))
            t.stroke(l, with: .color(Color(hex: 0x8a6238, opacity: 0.1)), lineWidth: 2)
        }
        let r = rail(mask[i])
        t.stroke(r, with: .color(Color(hex: 0xd9b784)), lineWidth: s * 0.4)
        t.stroke(r, with: .color(Color(hex: 0x9a6f42)), lineWidth: s * 0.26)
        t.stroke(r, with: .color(Color(hex: 0xe6c898)), lineWidth: s * 0.17)
        t.fill(Path(CGRect(x: -h, y: -h, width: h * 2, height: 4)), with: .color(.white.opacity(0.35)))
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0, !mask.isEmpty else { return }
        let T = clock.T
        drawRoom(ctx)
        // 지켜보는 곰
        let cheer = bear.joy < 1.2 || doneT >= 0
        bear.draw(ctx, bearAt.x, bearAt.y, k: bk, armL: cheer ? 2.6 + sin(T * 9) * 0.2 : 0.42, armR: cheer ? 2.6 - sin(T * 9) * 0.2 : 0.42)
        let blocked = doneT < 0 && !moving ? neighbor(cell, outDir) : nil
        for i in mask.indices where mask[i] == 0 {   // 풀밭의 나무·꽃·집
            let c = center(i), a = wig[i] < 0.5 ? wig[i] * 2 : 0, kinds: [K] = [.tree, .flower, .mushroom, .pine, .house, .sheep, .duck]
            let kind = kinds[(i * 3 + round) % kinds.count], big = kind == .tree || kind == .pine || kind == .house
            for j in 0..<3 {                                                 // 빈 풀밭 칸의 풀과 꽃(칸이 휑하지 않게)
                let fx = c.x + (Qg.rnd(i * 3 + j, 0.618) - 0.5) * s * 0.74, fy = c.y + (Qg.rnd(i * 3 + j, 0.371) - 0.5) * s * 0.7
                if j == 0 { Qe.flower(ctx, fx, fy, s * 0.085, c: [Color.white, Color(hex: 0xf7a1b6), Color(hex: 0xfbe07a)][i % 3], t: T + Double(i)) } else { Qe.tuft(ctx, fx, fy, s * 0.09, c: Color(hex: 0x7cc790), t: T + Double(j)) }
            }
            ctx.thing(kind, c.x + sin(wig[i] * 30) * (a > 0 ? 3 : 0), c.y + s * (big ? 0.34 : 0.22), k: s * (big ? 0.28 : 0.21), t: T + Double(i), a: a, sy: 1 + Qe.squash(wig[i], amp: 0.12))
        }
        for i in mask.indices where mask[i] != 0 && turnT[i] >= 0.6 { drawTile(ctx, i, hint: i == blocked) }
        for i in mask.indices where mask[i] != 0 && turnT[i] < 0.6 { drawTile(ctx, i, hint: false) }       // 도는 조각은 맨 위에
        // 역: 길 옆의 작은 집과 깃발
        do {
            let c = center(station), side = has(station, 0) ? (s * 0.34, s * 0.3) : (0.0, -s * 0.12)
            let d = ctx.pen(c.x + side.0, c.y + side.1, k: s * 0.15), up = hop < 0.3 ? sin(hop / 0.3 * .pi) * 0.2 : 0
            d.e(0, 0.05, 1.1, 0.22, .black.opacity(0.1))
            d.r(-0.85, -1.05, 1.7, 1.05, 0.12, Color(hex: 0xfbf6ea)); d.r(-0.85, -0.25, 1.7, 0.25, 0.1, .black.opacity(0.08))
            d.p([(-1.15, -0.95), (0, -1.9 - up), (1.15, -0.95)], .coral); d.p([(0, -1.9 - up), (1.15, -0.95), (0.2, -0.95)], .black.opacity(0.1))
            d.r(-0.25, -0.62, 0.5, 0.62, 0.1, .sky); d.e(0, -1.25, 0.2, 0.2, Color(hex: 0xfbf6ea)); d.l([(0, -1.25), (0.09, -1.33)], .ink, 0.05)
            d.l([(0.75, -1.2), (0.75, -2.3)], .walnut, 0.07); d.p([(0.75, -2.3), (1.35, -2.12 + sin(T * 4) * 0.06), (0.75, -1.92)], .mustard)
        }
        // 기차: 통통한 나무 기관차. 멈추면 콩 하고 찌그러지고, 달릴 땐 살짝 길어진다
        let p = train, k = s * 0.36, bob = moving ? 0 : sin(T * 4) * 1.5, up = hop < 0.3 ? sin(hop / 0.3 * .pi) * s * 0.12 : 0
        let sq = bonk < 0.5 ? Qe.squash(bonk, amp: 0.16, speed: 20, fade: 8) : (moving ? -0.04 : 0)
        var sh = ctx
        sh.translateBy(x: p.x, y: p.y + 6 + up * 0.5); sh.rotate(by: .radians(p.ang))
        sh.fill(Path(roundedRect: CGRect(x: -k, y: -k * 0.52, width: k * 2, height: k * 1.04), cornerRadius: k * 0.3), with: .color(.black.opacity(0.14)))
        var g = ctx
        g.translateBy(x: p.x, y: p.y + bob - up); g.rotate(by: .radians(p.ang)); g.scaleBy(x: 1 + sq, y: 1 - sq)
        let d = Pen(g: g, k: k)
        for sg in [-1.0, 1.0] { for x in [-0.55, 0.05, 0.6] { d.e(x, sg * 0.5, 0.21, 0.11, .ink) } }
        d.r(-0.98, -0.5, 1.96, 1.0, 0.28, Color(hex: 0xb9483a)); d.r(-0.98, -0.54, 1.96, 1.0, 0.28, .coral)             // 몸통
        d.r(-0.98, -0.5, 0.8, 0.96, 0.22, Color(hex: 0x3f86bd)); d.r(-0.98, -0.54, 0.8, 0.96, 0.22, .sky)                // 운전실 지붕
        d.r(-0.8, -0.36, 0.44, 0.6, 0.12, .white.opacity(0.25))
        d.e(0.3, -0.02, 0.27, 0.27, Color(hex: 0x4a3a2e)); d.e(0.3, -0.04, 0.2, 0.2, .mustard); d.e(0.3, -0.04, 0.1, 0.1, Color(hex: 0x4a3a2e))   // 굴뚝
        d.r(0.72, -0.4, 0.2, 0.8, 0.1, .cream)                                                                          // 앞 범퍼
        let blink = T.truncatingRemainder(dividingBy: 3.3) < 0.12
        for sg in [-1.0, 1.0] {
            if blink { d.l([(0.82, sg * 0.22 - 0.07), (0.82, sg * 0.22 + 0.07)], .ink, 0.05) }
            else { d.e(0.82, sg * 0.22, 0.1, 0.1, .ink); d.e(0.85, sg * 0.22 - 0.03, 0.035, 0.035, .white) }
        }
        d.e(-0.3, -0.36, 0.3, 0.06, .white.opacity(0.4))
        sparks.draw(ctx)
    }

    // MARK: 손
    private func rotate(_ i: Int) {
        mask[i] = turned(mask[i]); spin[i] = -.pi / 2; turnT[i] = 0
        S.tick(i % 5); S.wood(PENTA[i % 8 + 1], 0.55); Haptic.buzz(6)
        if doneT < 0, closed() {   // 다 이어졌다: 뿌뿌
            doneT = 0; bear.cheer()
            let p = center(station)
            Cheer.win(&sparks, p.x, p.y)
            for (j, f) in [PENTA[7], PENTA[9]].enumerated() { DispatchQueue.main.asyncAfter(deadline: .now() + 0.6 + Double(j) * 0.25) { S.glass(f * 2, 0.5) } }
        }
    }
    private func toot() { hop = 0; S.glass(PENTA[7] * 2, 0.4); S.glass(PENTA[5] * 2, 0.3); Haptic.buzz(6) }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        guard phase == .began, !mask.isEmpty else { return }
        let x = Double(p.x), y = Double(p.y), o = center(0)
        let c = Int(floor((x - o.x) / s + 0.5)), r = Int(floor((y - o.y) / s + 0.5))
        guard c >= 0, c < cols, r >= 0, r < rows else {
            if hypot(x - bearAt.x, y - (bearAt.y - bk * 1.5)) < bk * 1.6 { bear.cheer(); S.boing(PENTA[5], 0.4); Haptic.buzz(5); sparks.hearts(x, y - 24, n: 1) }   // 곰: 간질간질
            else { S.tick(2); S.wood(PENTA[Int(x / max(1, W) * 5) + 2], 0.25); Haptic.buzz(3); sparks.add(0, x, y, vy: -60, life: 0.5, size: 0.6) }
            return
        }
        let i = r * cols + c
        if mask[i] == 0 {   // 풀밭: 바스락
            wig[i] = 0; S.pluck(PENTA[i % 5 + 3], 0.4); Haptic.buzz(4)
            sparks.burst(x, y, n: 5, kind: 4, speed: 110, colors: [.sage, .mustard])
        } else if i == station || doneT >= 0 { toot() }
        else if i == cell { pending.insert(i); hop = 0; S.tick(1); Haptic.buzz(4) }   // 기차가 비키면 돈다
        else { rotate(i) }
    }
}

extension Play {
    static let track = Play(id: "track", name: "기찻길 잇기", hint: "길 조각을 눌러 돌려서 기찻길을 이어요.", make: { QeHost.make { TrackPlay() } }) { g, t in
        g.fill(ellipsePath(50, 78, 40, 13), with: .color(Color(hex: 0x9fd8ac)))                                   // 깔개
        let ring = ellipsePath(50, 74, 30, 9.5)
        g.stroke(ring, with: .color(Color(hex: 0xd9b784)), lineWidth: 9); g.stroke(ring, with: .color(Color(hex: 0x9a6f42)), lineWidth: 5.6); g.stroke(ring, with: .color(Color(hex: 0xe6c898)), lineWidth: 3.4)
        g.thing(.tree, 50, 74, k: 9, t: t, shadow: false)
        let a = t * 1.1, x = 50 + cos(a) * 30, y = 74 + sin(a) * 9.5, front = sin(a) > 0                             // 고리를 도는 기관차
        let d = g.pen(x, y - 2, k: 13)
        if !front { g.thing(.tree, 50, 74, k: 9, t: t, shadow: false) }
        d.r(-0.6, -0.72, 1.2, 0.72, 0.16, .coral); d.r(cos(a) > 0 ? -0.6 : 0.05, -1.08, 0.55, 0.5, 0.12, .sky)
        d.r(cos(a) > 0 ? 0.2 : -0.4, -1.0, 0.2, 0.32, 0.05, .ink)
        for sx in [-0.32, 0.32] { d.e(sx, -0.02, 0.2, 0.2, .ink); d.e(sx, -0.02, 0.08, 0.08, .cream) }
        g.fill(ellipsePath(x + (cos(a) > 0 ? 4 : -4), y - 20 - (t * 12).truncatingRemainder(dividingBy: 8), 3, 3), with: .color(.white.opacity(0.8)))
    }
}
