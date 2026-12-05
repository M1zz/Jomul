import SwiftUI

/// 기찻길 잇기: 네모난 나무 길 조각(곧은 길·굽은 길)이 끊어진 고리 모양으로 놓여 있다. 조각을 누르면 90°씩 돈다.
/// 꼬마 기차는 길이 이어진 데까지 칙칙폭폭 달리다가 끊어진 곳에서 멈춰 되돌아온다.
/// 고리가 다 이어지면 기적을 울리며 빙빙 돈다. 판마다 길 모양이 새로 놓이고, 늘 풀 수 있다.
final class TrackPlay: ToyModel {
    private static let dx = [0.0, 1, 0, -1], dy = [-1.0, 0, 1, 0]   // 0 위, 1 오른쪽, 2 아래, 3 왼쪽
    private var clock = Clock(), sparks = Sparks()
    private var W = 0.0, H = 0.0
    private var cols = 0, rows = 0
    private var mask: [Int] = []          // 칸마다 길이 난 방향(비트). 0은 풀밭
    private var spin: [Double] = []       // 도는 중인 각도(0으로 잦아든다)
    private var wig: [Double] = []
    private var pending: Set<Int> = []    // 기차가 지나간 뒤에 돌릴 칸
    private var station = 0, stationOut = 0
    private var cell = 0, inDir = 0, outDir = 0, prog = 0.5, wait = 0.0, moving = false, hop = 9.0
    private var doneT = -1.0, round = 0

    private var s: Double { min(W * 0.92 / Double(cols), H * (cols == 4 ? 0.7 : 0.63) / Double(rows)) }
    private func center(_ i: Int) -> (x: Double, y: Double) {
        (W / 2 + (Double(i % cols) + 0.5 - Double(cols) / 2) * s, H * 0.54 + (Double(i / cols) + 0.5 - Double(rows) / 2) * s)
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
        cols = W > H ? 4 : 3; rows = 12 / cols
        let fc = cols - 1, fr = rows - 1
        var faces: Set<Int> = [Int.random(in: 0..<(fc * fr))]
        let want = Int.random(in: 2...(fc * fr))
        while faces.count < want {
            let f = faces.randomElement() ?? 0, d = Int.random(in: 0..<4)
            let x = f % fc + Int(Self.dx[d]), y = f / fc + Int(Self.dy[d])
            if x >= 0, x < fc, y >= 0, y < fr { faces.insert(y * fc + x) }
        }
        func inside(_ x: Int, _ y: Int) -> Bool { x >= 0 && x < fc && y >= 0 && y < fr && faces.contains(y * fc + x) }
        mask = [Int](repeating: 0, count: 12); spin = [Double](repeating: 0, count: 12); wig = [Double](repeating: 9, count: 12)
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
        for i in loop.filter({ $0 != station }).shuffled().prefix(3 + round) {   // 판이 갈수록 더 많이 흐트러진다
            let straight = mask[i] == 5 || mask[i] == 10
            for _ in 0..<(straight ? 1 : Int.random(in: 1...3)) { mask[i] = turned(mask[i]) }
        }
        pending = []; doneT = -1
    }

    /// 역에서 출발해 한 바퀴 돌아올 수 있는가
    private func closed() -> Bool {
        var c = station, d = stationOut
        for _ in 0..<13 {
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
        if mask.isEmpty || (W > H) != (cols == 4) { build() }
        let dt = clock.step(date); sparks.tick(dt)
        hop += dt
        for i in spin.indices { spin[i] *= exp(-dt * 14); wig[i] += dt }
        for i in pending where i != cell { pending.remove(i); rotate(i) }
        // 기차: 앞이 이어져 있으면 달리고, 끊겼으면 잠깐 섰다가 되돌아간다
        let next = ahead(), before = prog
        prog = min(next == nil ? 0.8 : 2, prog + (doneT >= 0 ? 2.6 : 1.4) * dt)
        moving = prog > before
        if moving, Int(before * 3) != Int(prog * 3) {
            let p = train
            S.drum(120, 0.1); sparks.add(6, p.x, p.y - s * 0.1, vy: -40, life: 0.7, size: 0.7)
        }
        if prog >= 1, let n = next {
            cell = n; inDir = (outDir + 2) % 4; outDir = other(n, inDir); prog -= 1
            S.knock(.wood, 0.35); Haptic.buzz(4)
        } else if !moving {
            wait += dt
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

    func draw(_ ctx: GraphicsContext) {
        guard W > 0, !mask.isEmpty else { return }
        ctx.fill(Path(CGRect(x: -BLEED, y: -BLEED, width: W + BLEED * 2, height: H + BLEED * 2)), with: .color(Color(hex: 0xa8dfb4)))
        let blocked = doneT < 0 && !moving ? neighbor(cell, outDir) : nil
        for i in mask.indices {
            let c = center(i), h = s * 0.47
            var g = ctx
            g.translateBy(x: c.x, y: c.y)
            let plate = Path(roundedRect: CGRect(x: -h, y: -h, width: h * 2, height: h * 2), cornerRadius: s * 0.1)
            if mask[i] == 0 {   // 풀밭
                g.fill(plate, with: .color(Color(hex: 0x8fd3a0)))
                let a = wig[i] < 0.5 ? wig[i] * 2 : 0
                g.thing([K.tree, .flower, .mushroom, .pine][(i + round) % 4], sin(wig[i] * 30) * (a > 0 ? 3 : 0), s * 0.3, k: s * 0.2, t: clock.T + Double(i), a: a)
                continue
            }
            g.rotate(by: .radians(spin[i]))
            g.volume(CGRect(x: -h, y: -h, width: h * 2, height: h * 2)) { l in
                l.fill(plate, with: .color(i == blocked ? Color(hex: 0xfff6d8) : .cream))
                var t = l
                t.clip(to: plate)
                let r = rail(mask[i])
                t.stroke(r, with: .color(.beech), lineWidth: s * 0.36)
                t.stroke(r, with: .color(Color(hex: 0x8a6238)), lineWidth: s * 0.22)
                t.stroke(r, with: .color(.beech), lineWidth: s * 0.15)
            }
            if i == blocked { g.stroke(plate, with: .color(.mustard.opacity(0.5 + 0.5 * sin(clock.T * 6))), lineWidth: 4) }
            if i == station {   // 역: 길 옆의 작은 집
                let side = has(i, 0) ? (s * 0.33, 0.0) : (0.0, -s * 0.3)
                let d = g.pen(side.0, side.1 + s * 0.12, k: s * 0.13)
                d.r(-0.8, -1.0, 1.6, 1.0, 0.1, .white); d.p([(-1.05, -0.95), (0, -1.8), (1.05, -0.95)], .coral); d.r(-0.25, -0.6, 0.5, 0.6, 0.08, .sky)
            }
        }
        // 기차
        let p = train, k = s * 0.3, bob = moving ? 0 : sin(clock.T * 4) * 1.5, up = hop < 0.3 ? sin(hop / 0.3 * .pi) * s * 0.12 : 0
        var g = ctx
        g.translateBy(x: p.x, y: p.y + bob - up); g.rotate(by: .radians(p.ang))
        g.volume(CGRect(x: -k * 1.2, y: -k * 1.2, width: k * 2.4, height: k * 2.4)) { l in
            let d = Pen(g: l, k: k)
            for sg in [-1.0, 1.0] { for x in [-0.5, 0.1, 0.6] { d.e(x, sg * 0.5, 0.2, 0.1, .ink) } }
            d.r(-0.95, -0.48, 1.9, 0.96, 0.25, .coral); d.r(-0.95, -0.48, 0.75, 0.96, 0.2, .sky)
            d.e(0.4, 0, 0.25, 0.25, .ink); d.e(0.4, 0, 0.13, 0.13, .mustard)
            for sg in [-1.0, 1.0] { d.e(0.82, sg * 0.24, 0.1, 0.1, .white); d.e(0.85, sg * 0.24, 0.05, 0.05, .ink) }
        }
        sparks.draw(ctx)
    }

    // MARK: 손
    private func rotate(_ i: Int) {
        mask[i] = turned(mask[i]); spin[i] = -.pi / 2
        S.tick(i % 5); S.wood(PENTA[i % 8 + 1], 0.55); Haptic.buzz(6)
        if doneT < 0, closed() {   // 다 이어졌다: 뿌뿌
            doneT = 0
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
        guard c >= 0, c < cols, r >= 0, r < rows else { S.tick(2); sparks.add(0, x, y, vy: -60, life: 0.5, size: 0.6); return }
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
    static let track = Play(id: "track", name: "기찻길 잇기", hint: "길 조각을 눌러 돌려서 기찻길을 이어요.", make: { TrackPlay() }) { g, t in
        let d = g.pen(50, 84, k: 20)
        d.arc(0, 0, 1.5, .beech, 0.42); d.arc(0, 0, 1.5, Color(hex: 0x8a6238), 0.24); d.arc(0, 0, 1.5, .beech, 0.14)
        let a = Double.pi * (0.5 + 0.35 * sin(t)), c = d.turned(-cos(a) * 1.5, -sin(a) * 1.5, a - .pi / 2)
        c.r(-0.5, -0.3, 1.0, 0.6, 0.15, .coral); c.r(-0.5, -0.3, 0.4, 0.6, 0.12, .sky); c.e(0.2, 0, 0.14, 0.14, .ink)
    }
}
