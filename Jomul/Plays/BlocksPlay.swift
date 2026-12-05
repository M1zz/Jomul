import SwiftUI

/// 블록 쌓기: 벽 선반에서 나무 블록을 끌어다 놓으면 떨어져 쌓인다. 무게중심이 받침 밖으로 나가면 미끄러져 떨어지고,
/// 세모 위에는 아무것도 못 얹는다. 바닥의 큰 공을 누르면 공이 굴러 와 탑을 와르르 무너뜨린다. 키 재기 판의 별 높이까지 쌓으면 환호.
/// 높이 쌓을수록 놓이는 소리가 높아지고, 곁의 친구가 블록을 눈으로 쫓으며 놀라고 좋아한다.
final class BlocksPlay: ToyModel {
    /// state: 0 손에 들림, 1 떨어짐, 2 놓임, 3 미끄러짐, 4 맞아서 날아감
    private struct Block { var id: Int; var kind: Int; var hex: UInt32; var x: Double, y: Double; var vx = 0.0, vy = 0.0, a = 0.0, spin = 0.0; var state = 0; var dir = 1.0, t = 0.0; var bounces = 0; var sq = QbSpring(1); var lift = 0.0 }
    private static let paints: [UInt32] = [Qb.coral, Qb.mustard, Qb.sky, Qb.sage, Qb.plum, 0xf0dfbf]

    private var clock = Clock(), sparks = Sparks()
    private var W = 0.0, H = 0.0
    private var u: Double { Qb.unit(W, H) }
    private var big: Bool { Qb.big(W, H) }
    private var b: Double { min(W * 0.148, H * 0.15, 96) }   // 블록 한 칸(아이패드에서도 손에 쥘 만한 크기)
    private var floorY: Double { H * 0.8 }
    private var shelfY: Double { max(H * 0.17 + b * 0.5, floorY - b * 6.4) }
    private var blocks: [Block] = []
    private var held: [Int: Int] = [:]                       // 손가락 → 블록 id
    private var nextID = 0, shelfC = [0, 1, 2, 3], shelfPop = [QbSpring](repeating: QbSpring(1), count: 4)
    private var ballX: Double?, lastKnock = 0.0
    private var ballT = 9.0, ballIn = 9.0                    // 공: 누른 뒤 지난 시간(움찔 → 뒤로 빠짐), 새 공이 굴러 들어온 뒤 지난 시간
    private var round = 0, cheered = false, cheerT = 9.0
    private var gaze = QbGaze(), gasp = 9.0, nod = 9.0, poke = 9.0
    private let demo = Int(ProcessInfo.processInfo.environment["JOMUL_DEMO"] ?? "") ?? 0
    private var demoStep = 0

    private var ballR: Double { min(b * 0.62, (H - floorY) * 0.42) }
    private var ballHome: CGPoint { CGPoint(x: max(ballR + 14, W * (big ? 0.1 : 0.13)), y: H - max(ballR + 8, (H - floorY) * 0.5)) }
    private var palR: Double { min(u * 0.085, (H - floorY) * 0.4, b * 0.75) }
    private var pal: CGPoint { CGPoint(x: W - max(palR * 1.5, W * (big ? 0.09 : 0.1)), y: H - max(8, (H - floorY) * 0.14)) }
    private var markY: Double { floorY - min((3.4 + Double(round % 3) * 0.7) * b, (floorY - shelfY) * 0.8) }

    private func dims(_ kind: Int) -> (Double, Double) {
        switch kind { case 1: return (b * 2, b * 0.5); case 2: return (b, b * 0.9); case 3: return (b * 1.5, b); default: return (b, b) }
    }
    private func shelfSpot(_ k: Int) -> CGPoint {
        let ws = [1.0, 2.0, 1.0, 1.5], gap = 0.3
        var x = (W - (5.5 + gap * 3) * b) / 2
        for j in 0..<k { x += (ws[j] + gap) * b }
        return CGPoint(x: x + ws[k] * b / 2, y: shelfY - dims(k).1 / 2)
    }
    /// i 블록 바로 밑에서 받치고 있는 블록들
    private func supports(_ i: Int, margin: Double) -> [Int] {
        let k = blocks[i], (w, h) = dims(k.kind)
        return blocks.indices.filter { j in
            guard j != i, blocks[j].state == 2 else { return false }
            let o = blocks[j], (ow, oh) = dims(o.kind)
            return abs(o.y - oh / 2 - (k.y + h / 2)) < 1.5 && abs(o.x - k.x) < (w + ow) / 2 - margin
        }
    }
    /// 부딪히는 소리: 높이 쌓인 블록일수록 높은 음(촘촘히 겹치지 않게 띄운다)
    private func clatter(_ v: Double, at y: Double) {
        guard clock.T - lastKnock > 0.065 else { return }
        lastKnock = clock.T
        let level = clamp(Int(((floorY - y) / b).rounded()), 0, 9)
        S.wood(PENTA[level] * (0.98 + Double.random(in: 0...0.04)), 0.3 + v * 0.5); Haptic.buzz(4 + v * 6)
    }
    private func fling(_ i: Int, _ power: Double) {
        blocks[i].state = 4; blocks[i].t = 0; blocks[i].bounces = 0
        blocks[i].vx = b * (4 + Double.random(in: 0...7)) * power
        blocks[i].vy = -b * Double.random(in: 6...13) * power
        blocks[i].spin = Double.random(in: -9...9)
    }
    /// 맞은 블록은 날아가고, 그 위에 얹혀 있던 것들도 줄줄이 튄다
    private func knock(_ i: Int, _ power: Double) {
        guard (1...3).contains(blocks[i].state) else { return }
        let above = blocks.indices.filter { blocks[$0].state == 2 && supports($0, margin: 3).contains(i) }
        fling(i, power); clatter(0.9, at: blocks[i].y); gasp = 0
        for j in above { knock(j, power * 0.92) }
    }
    /// (x)에 w 너비의 블록을 놓으면 닿을 높이(밑면 y)
    private func landing(_ x: Double, _ w: Double, below y: Double, skip: Int) -> Double {
        var top = floorY
        for o in blocks where o.id != skip && o.state == 2 {
            let (ow, oh) = dims(o.kind)
            if abs(o.x - x) < (w + ow) / 2 - 3, o.y - oh / 2 >= y - 2 { top = min(top, o.y - oh / 2) }
        }
        return top
    }

    func tick(_ date: Date, _ size: CGSize) {
        if W != size.width || H != size.height { blocks = []; held = [:]; ballX = nil; cheered = false }
        W = size.width; H = size.height
        let dt = clock.step(date); sparks.tick(dt); cheerT += dt; gasp += dt; nod += dt; poke += dt; ballT += dt; ballIn += dt
        gaze.tick(dt)
        for k in 0..<4 { shelfPop[k].step(1, dt, k: 240, c: 12) }
        if demo > 0 { runDemo() }
        let grav = H * 2.6
        for i in blocks.indices {
            var k = blocks[i]; let (w, h) = dims(k.kind)
            k.t += dt
            k.sq.step(1, dt, k: 300, c: 13)
            k.lift += ((k.state == 0 ? 1 : 0) - k.lift) * min(1, dt * 14)
            switch k.state {
            case 1:
                let before = k.y + h / 2
                k.vy += grav * dt; k.y += k.vy * dt; k.a += k.dir * dt * 3 * (k.a == 0 ? 0 : 1)
                var top = floorY
                for j in blocks.indices where j != i && blocks[j].state == 2 {
                    let o = blocks[j], (ow, oh) = dims(o.kind)
                    if abs(o.x - k.x) < (w + ow) / 2 - 3, o.y - oh / 2 >= before - 2 { top = min(top, o.y - oh / 2) }
                }
                if k.y + h / 2 >= top {
                    let v = clamp(k.vy / (H * 1.2), 0.2, 1)
                    clatter(v, at: top - h / 2)
                    k.sq.v = -2.2 * v; nod = 0                                // 쿵 내려앉으며 납작
                    if v > 0.35 { for s in [-1.0, 1.0] { sparks.add(6, k.x + s * w * 0.45, top - 3, vx: s * 40, vy: -12, life: 0.45, size: 0.5) } }
                    k.y = top - h / 2; k.vy = 0; k.state = 2; k.t = 0
                    blocks[i] = k
                    if top < floorY {
                        // 받침의 양 끝(세모는 꼭짓점뿐) 밖으로 무게중심이 나가면 기운다
                        var lo = Double.infinity, hi = -Double.infinity
                        for j in supports(i, margin: 3) {
                            let o = blocks[j], half = o.kind == 2 ? b * 0.1 : dims(o.kind).0 / 2
                            lo = min(lo, o.x - half); hi = max(hi, o.x + half)
                        }
                        if k.x < lo || k.x > hi { k.state = 3; k.dir = k.x < lo ? -1 : 1; gasp = 0; S.boing(PENTA[1], 0.25) }
                    }
                }
            case 2:
                k.a *= exp(-dt * 12)
                if k.y + h / 2 < floorY - 1.5, supports(i, margin: 3).isEmpty { k.state = 1; k.vy = 0; k.a = 0 }
            case 3:
                k.x += k.dir * b * 3.5 * dt; k.a = clamp(k.a + k.dir * dt * 2.5, -0.7, 0.7)
                blocks[i] = k
                if k.x < w / 2 || k.x > W - w / 2 { k.state = 2 }            // 벽에 닿으면 거기서 멈춘다
                else if supports(i, margin: 0).isEmpty { k.state = 1; k.vy = 0 }
            case 4:
                k.vy += grav * dt; k.x += k.vx * dt; k.y += k.vy * dt; k.a += k.spin * dt
                if k.y + h / 2 > floorY, k.vy > 0 {
                    k.bounces += 1; k.y = floorY - h / 2; k.vy *= -0.42; k.vx *= 0.7; k.spin *= 0.6
                    clatter(clamp(0.9 - Double(k.bounces) * 0.25, 0.2, 1), at: floorY - b * Double(3 - k.bounces))
                    if k.bounces >= 3 { k.t = 99; sparks.add(6, k.x, k.y, vy: -30, life: 0.7); sparks.add(0, k.x, k.y, vy: -90, life: 0.5, c: Qb.c(k.hex), size: 0.6) }
                }
            default: k.a = sin(clock.T * 9) * 0.04
            }
            blocks[i] = k
        }
        blocks.removeAll { $0.state == 4 && ($0.t > 6 || $0.x > W + BLEED) }
        // 공: 움찔했다가 뒤로 빠져서, 블록 줄 왼쪽에서 굴러 들어온다
        if ballT > 0.34, ballT < 9, ballX == nil { ballX = -b; ballIn = 99 }
        if let x = ballX {
            let r = b * 0.5, nx = x + W * 1.0 * dt, cy = floorY - r
            for i in blocks.indices where (1...3).contains(blocks[i].state) {
                let k = blocks[i], (w, h) = dims(k.kind)
                let qx = clamp(nx, k.x - w / 2, k.x + w / 2), qy = clamp(cy, k.y - h / 2, k.y + h / 2)
                if hypot(nx - qx, cy - qy) < r { knock(i, 1); sparks.burst(qx, qy, n: 5, speed: 150) }
            }
            gaze.at(CGPoint(x: nx, y: cy), from: CGPoint(x: pal.x, y: pal.y - palR * 2), reach: u * 0.4, hold: 0.3)
            if nx > W + r + 60 { ballX = nil; ballIn = 0; ballT = 9; S.drop(PENTA[2], 0.3) } else { ballX = nx }
        }
        // 손에 든 블록을 친구가 눈으로 쫓는다
        if let bid = held.values.first, let k = blocks.first(where: { $0.id == bid }) { gaze.at(CGPoint(x: k.x, y: k.y), from: CGPoint(x: pal.x, y: pal.y - palR * 2), reach: u * 0.5, hold: 0.4) }
        // 별 높이
        let tall = blocks.contains { $0.state == 2 && $0.t > 0.35 && $0.y - dims($0.kind).1 / 2 <= markY + 1 }
        if tall, !cheered { cheered = true; cheerT = 0; Cheer.win(&sparks, W / 2, markY) }
        if cheered, cheerT > 2.5, !blocks.contains(where: { $0.state == 2 && $0.y - dims($0.kind).1 / 2 < markY + b * 0.5 }) { cheered = false; round += 1 }
        // 너무 많아지면 가장 오래된 바닥 블록이 톡 빠진다
        if blocks.filter({ $0.state == 2 }).count > 16, let i = blocks.firstIndex(where: { $0.state == 2 }) { fling(i, 0.6) }
    }

    /// (확인용) 1: 탑 쌓는 중(하나는 손에), 2: 별까지 쌓아 환호, 3: 공으로 무너뜨리는 중
    private func runDemo() {
        let T = clock.T, plan: [(Int, Double)] = [(0, -0.5), (0, 0.55), (1, 0), (3, 0), (0, 0.1), (2, 0.1)]
        let n = demo == 1 ? 3 : plan.count
        if demoStep < n, T > 0.3 + Double(demoStep) * 0.22 {
            let (kind, off) = plan[demoStep]; nextID += 1
            var k = Block(id: nextID, kind: kind, hex: Self.paints[(demoStep * 2 + kind) % 6], x: W / 2 + off * b, y: shelfY + b)
            k.state = 1; blocks.append(k); demoStep += 1
        }
        if demo == 1, demoStep == 3 {
            demoStep = 4; nextID += 1
            blocks.append(Block(id: nextID, kind: 3, hex: Qb.plum, x: W / 2 + b * 0.3, y: floorY - b * 3.6)); held[-1] = nextID
        }
        if demo == 3, T > 2.4, demoStep == plan.count { demoStep += 1; ballT = 0 }
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        let T = clock.T, u = u, b = b, land = W > H
        Qb.room(ctx, W, H, wall: 0xdfeaf4, floor: 0xe8cfa6, floorY: floorY, pattern: 5)
        // 벽
        let first = shelfSpot(0), lastSpot = shelfSpot(3), sw = lastSpot.x - first.x + b * 2.3, sx = (first.x - b * 0.5 + lastSpot.x + b * 0.75) / 2
        if big {
            let ww = u * 0.36, wy = max(H * 0.07, shelfY - b * 1.3 - ww * 1.05)
            Qb.bunting(ctx, CGPoint(x: -20, y: H * 0.06), CGPoint(x: W + 20, y: H * 0.06), sag: u * 0.04, n: land ? 17 : 13, size: u * 0.07, T: T)
            Qb.window(ctx, CGRect(x: W * 0.8 - ww / 2, y: max(H * 0.1, wy), width: ww, height: ww * 0.9), T: T, curtain: 0xf6d27a)
            Qb.picture(ctx, CGRect(x: W * 0.2 - u * 0.1, y: max(H * 0.11, wy + u * 0.04), width: u * 0.2, height: u * 0.24), 5, T: T)
            Qb.picture(ctx, CGRect(x: W * 0.5 - u * 0.09, y: max(H * 0.1, wy), width: u * 0.18, height: u * 0.18), 0, frame: 0xfffaf0, T: T)
        } else if land {
            Qb.picture(ctx, CGRect(x: W * 0.9 - u * 0.11, y: H * 0.3, width: u * 0.22, height: u * 0.26), 0, T: T)
        } else {
            Qb.picture(ctx, CGRect(x: W * 0.82 - u * 0.09, y: shelfY + b * 0.9, width: u * 0.18, height: u * 0.2), 0, T: T)
        }
        if big {   // 큰 화면: 빈 벽에 허리 판벽과 구름 무늬, 벽 앞에 낮은 장난감장과 화분
            let wy0 = floorY - b * 2.3
            ctx.fill(Path(CGRect(x: -BLEED, y: wy0, width: W + BLEED * 2, height: floorY - wy0)), with: .color(.white.opacity(0.32)))
            var gx = -BLEED + 20.0
            while gx < W + BLEED { ctx.fill(Path(CGRect(x: gx, y: wy0 + 12, width: 3, height: floorY - wy0 - 12)), with: .color(Qb.c(0x8fa3b8, 0.16))); gx += 74 }
            ctx.fill(Path(CGRect(x: -BLEED, y: wy0 + 5, width: W + BLEED * 2, height: 4)), with: .color(Qb.c(0x8fa3b8, 0.16)))
            ctx.fill(Path(roundedRect: CGRect(x: -BLEED, y: wy0 - 6, width: W + BLEED * 2, height: 12), cornerRadius: 6), with: .color(Qb.c(0xfffaf0)))
            for (fx, fy, fk) in [(0.4, 0.38, 1.0), (0.64, 0.62, 0.75), (0.9, 0.5, 0.9), (0.08, 0.66, 0.7)] { Qe.cloud(ctx, W * fx + sin(T * 0.2 + fx * 9) * 4, shelfY + (wy0 - shelfY) * fy, u * 0.075 * fk, o: 0.55) }
            let cw = b * 2.7, chh = b * 1.75, cab = CGRect(x: W * (land ? 0.9 : 0.84) - cw / 2, y: floorY - chh, width: cw, height: chh)
            ctx.fill(ellipsePath(Double(cab.midX), floorY + 3, cw * 0.56, 7), with: .color(.black.opacity(0.08)))
            Qe.wood(ctx, cab, radius: 12, .beech, under: 0)
            for j in 0..<2 {
                let cub = CGRect(x: Double(cab.minX) + 12 + Double(j) * (cw - 12) / 2, y: Double(cab.minY) + 14, width: (cw - 36) / 2, height: chh - 28)
                ctx.fill(Path(roundedRect: cub, cornerRadius: 8), with: .color(Qb.c(0xb98d5a))); ctx.fill(Path(roundedRect: cub.insetBy(dx: 0, dy: 0).offsetBy(dx: 0, dy: 5), cornerRadius: 8), with: .color(Qb.c(0xc79f6a)))
                Qb.knick(ctx, j == 0 ? 1 : 3, Double(cub.midX), Double(cub.maxY) - 2, k: (chh - 28) * (j == 0 ? 0.62 : 0.6), T: T)
            }
            Qb.knick(ctx, 0, Double(cab.minX) + cw * 0.28, Double(cab.minY), k: b * 0.95, T: T); Qb.knick(ctx, 4, Double(cab.minX) + cw * 0.72, Double(cab.minY), k: b * 0.6, T: T)
            Qb.plant(ctx, W * (land ? 0.04 : 0.055), floorY, k: b * 1.15, T: T)
        }
        // 깔개
        Qb.rug(ctx, W / 2, floorY + (H - floorY) * 0.42, min(W * 0.62, b * 5.2), (H - floorY) * 0.36, 0xbfe0d6)
        drawChart(ctx, T)
        // 선반과 블록
        Qb.shelf(ctx, x: sx, y: shelfY, w: sw, th: max(8, b * 0.17))
        for k in 0..<4 {
            let s = shelfSpot(k), (w, h) = dims(k)
            drawBlock(ctx, k, Self.paints[shelfC[k] % 6], s.x, s.y, sin(T * 1.6 + Double(k) * 1.7) * 0.02, sq: shelfPop[k].x, w: w, h: h)
        }
        // 친구
        let R = palR, cheer = cheerT < 2.2, shock = gasp < 0.9
        let hop = cheer ? abs(sin(cheerT * 8)) * R * 0.5 : poke < 0.4 ? sin(poke / 0.4 * .pi) * R * 0.3 : nod < 0.25 ? -sin(nod / 0.25 * .pi) * R * 0.04 : 0
        let arms = cheer ? 2.0 + sin(cheerT * 16) * 0.4 : shock ? 1.7 * (1 - gasp / 0.9) + 0.3 : 0.1
        Qb.friend(ctx, 6, x: pal.x, ground: pal.y, R: R, T: T, mood: cheer || poke < 0.8 ? .happy : shock ? .wow : .calm, look: gaze.p, hop: max(0, hop),
                  armL: arms, armR: arms, tilt: cheer ? sin(cheerT * 8) * 0.1 : 0, sy: 1 + min(0, hop) / R, seed: 6)
        if big { Qb.friend(ctx, 0, x: pal.x - R * 3.6, ground: pal.y - R * 0.3, R: R * 1.08, T: T, mood: cheer ? .happy : shock ? .wow : .calm, look: gaze.p,
                           hop: cheer ? abs(sin(cheerT * 8 + 1)) * R * 0.45 : 0, armL: arms * 0.9, armR: arms * 0.9, seed: 9) }
        // 놓인 블록, 구르는 공, 손에 든 블록
        for k in blocks where k.state != 0 { drawBlock(ctx, k) }
        if let x = ballX { let br = b * 0.5; Qb.shadow(ctx, x, floorY, br * 0.9); drawBall(ctx, x, floorY - br, br, x / br, 1, 1) }
        drawHomeBall(ctx, T)
        for k in blocks where k.state == 0 {                           // 놓으면 닿을 자리에 그림자가 먼저 진다
            let (w, h) = dims(k.kind), top = landing(k.x, w, below: k.y + h / 2, skip: k.id)
            ctx.fill(Path(roundedRect: CGRect(x: k.x - w * 0.46, y: top - b * 0.045, width: w * 0.92, height: b * 0.09), cornerRadius: b * 0.045), with: .color(Qb.c(0x3a2640, 0.2)))
            drawBlock(ctx, k)
        }
        sparks.draw(ctx)
    }

    /// 키 재기 판: 눈금마다 블록 한 칸. 별이 이번 판의 높이를 가리킨다.
    private func drawChart(_ ctx: GraphicsContext, _ T: Double) {
        let b = b, x = max(b * 0.42, W * (big ? 0.2 : 0.07)), top = shelfY + b * 0.6, cw = b * 0.44
        let r = CGRect(x: x - cw / 2, y: top, width: cw, height: floorY - top - b * 0.05)
        ctx.volume(r) { l in
            l.fill(Path(roundedRect: r, cornerRadius: cw * 0.3), with: .color(Qb.c(0xfbf0d4)))
            var n = 1
            while floorY - Double(n) * b > top + b * 0.2 {
                let y = floorY - Double(n) * b
                l.fill(Path(roundedRect: CGRect(x: x - cw / 2, y: y - 1.5, width: cw * (n % 2 == 0 ? 0.6 : 0.4), height: 3), cornerRadius: 1.5), with: .color(Qb.c(Self.paints[n % 5], 0.8)))
                n += 1
            }
        }
        // 별 높이: 벽을 가로지르는 은은한 빛줄기와 별
        let glowC = cheered ? Color.mustard : Color.white
        ctx.fill(Path(CGRect(x: x, y: markY - b * 0.06, width: W - x, height: b * 0.12)), with: .linearGradient(
            Gradient(colors: [glowC.opacity(cheered ? 0.7 : 0.6), glowC.opacity(0.0)]), startPoint: CGPoint(x: x, y: 0), endPoint: CGPoint(x: W * 0.92, y: 0)))
        let pulse = 1 + 0.1 * sin(T * 3), k = b * 0.36 * pulse * (cheerT < 0.5 ? 1 + sin(cheerT / 0.5 * .pi) * 0.5 : 1)
        Qb.glow(ctx, x, markY, k * 2.2, Qb.c(0xfff0a8), cheered ? 0.9 : 0.5)
        ctx.volume(CGRect(x: x - k, y: markY - k, width: k * 2, height: k * 2)) { l in
            let d = l.pen(x, markY, k: k)
            d.star(0, 0.03, 1.15, Qb.dark(Qb.mustard, 0.25), cheered ? T * 2 : sin(T * 1.2) * 0.12)
            d.star(0, 0, 1.1, cheered ? Qb.c(Qb.mustard) : Qb.c(0xfbe08a), cheered ? T * 2 : sin(T * 1.2) * 0.12)
            d.eyes(0, -0.02, 0.26, 0.09); d.smile(0, 0.2, 0.14)
        }
    }

    /// 바닥에서 기다리는 큰 공: 가만히 숨 쉬다가, 누르면 움찔 눌렸다 뒤로 빠진다. 새 공은 통통 굴러 들어온다.
    private func drawHomeBall(_ ctx: GraphicsContext, _ T: Double) {
        let q = ballHome, r = ballR
        var x = q.x, y = q.y, sx = 1.0, sy = 1.0, rot = sin(T * 0.8) * 0.12
        if ballT < 0.34 {                                                 // 움찔(납작) → 왼쪽으로 쌩
            let t = ballT / 0.34
            if t < 0.4 { sy = 1 - sin(t / 0.4 * .pi) * 0.22; sx = 2 - sy } else { let m = (t - 0.4) / 0.6; x = q.x - m * m * (q.x + r * 2); rot -= m * 4 }
        } else if ballX != nil || ballT < 9 { return }
        else if ballIn < 0.7 {                                            // 굴러 들어와 통통
            let m = ballIn / 0.7, e = 1 - (1 - m) * (1 - m)
            x = -r * 2 + (q.x + r * 2) * e; rot = (1 - e) * -6; y = q.y - abs(sin(m * .pi * 2)) * r * 0.5 * (1 - m)
        } else {
            let inv = cheered ? abs(sin(T * 4)) * r * 0.2 : 0             // 다 쌓으면 "이제 나를 굴려 봐" 하고 통통
            y -= inv; sy = 1 + sin(T * 2) * 0.02; sx = 2 - sy
        }
        if cheered, ballT > 9 { Qb.glow(ctx, x, y - r, r * 2.1, Qb.c(0xfff0a8), 0.55 + 0.2 * sin(T * 4)) }
        Qb.shadow(ctx, x, q.y, r * 0.95)
        drawBall(ctx, x, y - r, r, rot, sx, sy)
    }

    private func drawBall(_ ctx: GraphicsContext, _ x: Double, _ y: Double, _ r: Double, _ a: Double, _ sx: Double, _ sy: Double) {
        var g = ctx; g.translateBy(x: x, y: y + r); g.scaleBy(x: sx, y: sy); g.translateBy(x: 0, y: -r)
        Qb.ball(g, 0, 0, r, Qb.coral, shine: false)
        var k = g; k.clip(to: ellipsePath(0, 0, r, r)); k.rotate(by: .radians(a))
        k.fill(ellipsePath(0, 0, r * 1.1, r * 0.28), with: .color(Qb.c(0xfff6e2, 0.95)))
        k.fill(ellipsePath(0, 0, r * 0.3, r * 0.3), with: .color(Qb.c(Qb.sky)))
        k.pen(0, 0, k: r * 0.17).star(0, 0, 1, Qb.c(0xfff6e2), 0)
        g.fill(ellipsePath(-r * 0.38, -r * 0.44, r * 0.2, r * 0.11, -0.6), with: .color(.white.opacity(0.6)))
    }

    private func drawBlock(_ ctx: GraphicsContext, _ k: Block) {
        let (w, h) = dims(k.kind)
        drawBlock(ctx, k.kind, k.hex, k.x, k.y - k.lift * b * 0.06, k.a, sq: k.sq.x, w: w, h: h, lift: k.lift)
    }

    private func drawBlock(_ ctx: GraphicsContext, _ kind: Int, _ hex: UInt32, _ x: Double, _ y: Double, _ a: Double, sq: Double, w: Double, h: Double, lift: Double = 0) {
        let unit = b
        var g = ctx; g.translateBy(x: x, y: y + h / 2); g.scaleBy(x: (2 - sq) * (1 + lift * 0.06), y: sq * (1 + lift * 0.06)); g.translateBy(x: 0, y: -h / 2); g.rotate(by: .radians(a))
        let r = CGRect(x: -w / 2, y: -h / 2, width: w, height: h)
        if lift > 0.05 { g.fill(Path(roundedRect: r.offsetBy(dx: 0, dy: unit * 0.1 * lift), cornerRadius: unit * 0.12), with: .color(Qb.c(0x3a2640, 0.14 * lift))) }
        g.volume(r) { l in
            var p = Path(roundedRect: r, cornerRadius: unit * 0.12)
            if kind == 2 {
                p = Path(); p.move(to: CGPoint(x: -w / 2 + unit * 0.06, y: h / 2)); p.addLine(to: CGPoint(x: -unit * 0.07, y: -h / 2 + unit * 0.06))
                p.addQuadCurve(to: CGPoint(x: unit * 0.07, y: -h / 2 + unit * 0.06), control: CGPoint(x: 0, y: -h / 2 - unit * 0.03))
                p.addLine(to: CGPoint(x: w / 2 - unit * 0.06, y: h / 2)); p.closeSubpath()
            } else if kind == 3 {
                p = Path(); p.move(to: CGPoint(x: -w / 2, y: h / 2))
                p.addArc(tangent1End: CGPoint(x: -w / 2, y: -h / 2), tangent2End: CGPoint(x: 0, y: -h / 2), radius: unit * 0.12)
                p.addArc(tangent1End: CGPoint(x: w / 2, y: -h / 2), tangent2End: CGPoint(x: w / 2, y: h / 2), radius: unit * 0.12)
                p.addLine(to: CGPoint(x: w / 2, y: h / 2))
                for i in 0...12 { let t = Double.pi * Double(i) / 12; p.addLine(to: CGPoint(x: cos(t) * w * 0.27, y: h / 2 - sin(t) * w * 0.27)) }
                p.closeSubpath()
            }
            Qb.solid(l, p, hex, grain: true, shade: 0.75)
            // 블록마다 새긴 무늬
            let ink = Qb.lite(hex, 0.42), e = l.pen(0, kind == 3 ? -h * 0.24 : kind == 2 ? h * 0.16 : 0, k: unit * (kind == 1 ? 0.11 : 0.2))
            switch kind {
            case 0: e.star(0, 0.04, 1, ink)
            case 1: for j in -2...2 { e.e(Double(j) * 2.6, 0, 0.5, 0.5, ink) }
            case 2: e.e(0, 0, 0.62, 0.62, ink)
            default: for s in [-1.0, 1.0] { e.e(s * 2.1, 0, 0.42, 0.42, ink) }
            }
            if kind != 2 { l.fill(Path(roundedRect: CGRect(x: -w / 2 + unit * 0.12, y: -h / 2 + unit * 0.07, width: w - unit * 0.24, height: unit * 0.055), cornerRadius: unit * 0.03), with: .color(.white.opacity(0.4))) }
        }
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        guard W > 0 else { return }
        switch phase {
        case .began:
            if hypot(p.x - ballHome.x, p.y - (ballHome.y - ballR)) < max(44, ballR * 1.35) {
                if ballX == nil, ballT > 9, ballIn > 0.7 { ballT = 0; S.boing(PENTA[2], 0.5); S.thock(); Haptic.buzz(8) } else { S.tick(2) }
                return
            }
            if hypot(p.x - pal.x, p.y - (pal.y - palR * 1.5)) < max(44, palR * 1.8) {
                poke = 0; S.glass(1568, 0.4); DispatchQueue.main.asyncAfter(deadline: .now() + 0.13) { S.glass(1760, 0.4) }       // 삐약
                Haptic.buzz(5); sparks.hearts(pal.x, pal.y - palR * 3.2, n: 2)
                return
            }
            for k in 0..<4 {
                let s = shelfSpot(k), (w, h) = dims(k)
                if abs(p.x - s.x) < max(30, w / 2 + b * 0.14), abs(p.y - s.y) < max(34, h / 2 + b * 0.3) {
                    nextID += 1
                    blocks.append(Block(id: nextID, kind: k, hex: Self.paints[shelfC[k] % 6], x: s.x, y: s.y))
                    held[id] = nextID; shelfC[k] += 1 + k; shelfPop[k] = QbSpring(0.3)      // 선반에는 새 블록이 통 하고 돋아난다
                    S.pop(); S.wood(PENTA[k + 3], 0.3); Haptic.buzz(5); move(id, p)
                    return
                }
            }
            if let i = blocks.lastIndex(where: { k in let (w, h) = dims(k.kind); return (1...3).contains(k.state) && abs(p.x - k.x) < w / 2 + 10 && abs(p.y - k.y) < h / 2 + 10 }) {
                blocks[i].state = 0; held[id] = blocks[i].id
                S.tick(3); Haptic.buzz(4); move(id, p)
            } else { S.tick(1); Haptic.buzz(3); sparks.add(0, p.x, p.y, vy: -120, life: 0.6, size: 0.7); gaze.at(p, from: CGPoint(x: pal.x, y: pal.y - palR * 2), reach: u * 0.5) }
        case .moved: move(id, p)
        case .ended:
            guard let bid = held.removeValue(forKey: id), let i = blocks.firstIndex(where: { $0.id == bid }) else { return }
            var k = blocks[i]; let (w, h) = dims(k.kind)
            for _ in 0..<8 {                           // 다른 블록 속에 놓았으면 그 위로 올린다
                for o in blocks where o.state == 2 {
                    let (ow, oh) = dims(o.kind)
                    if abs(o.x - k.x) < (w + ow) / 2 - 3, abs(o.y - k.y) < (h + oh) / 2 { k.y = o.y - oh / 2 - h / 2 - 0.5 }
                }
            }
            k.state = 1; k.vy = 0; k.a = 0; k.t = 0
            blocks[i] = k
        }
    }
    /// 든 블록은 손가락보다 조금 위에 뜬다
    private func move(_ id: Int, _ p: CGPoint) {
        guard let bid = held[id], let i = blocks.firstIndex(where: { $0.id == bid }) else { return }
        let (w, h) = dims(blocks[i].kind)
        blocks[i].x = clamp(p.x, w / 2, W - w / 2)
        blocks[i].y = min(p.y - h / 2 - b * 0.35, floorY - h / 2)
    }
}

extension Play {
    static let blocks = Play(id: "blocks", name: "블록 쌓기", hint: "블록을 쌓고 공으로 무너뜨려요.", make: { BlocksPlay() }) { g, t in
        // 쌓인 나무 블록 위에서 까딱이는 세모 지붕, 곁에서 통통 튀는 공
        Qb.box(g, CGRect(x: 26, y: 63, width: 22, height: 22), 4, Qb.sky, grain: true)
        Qb.box(g, CGRect(x: 51, y: 63, width: 22, height: 22), 4, Qb.mustard, grain: true)
        Qb.box(g, CGRect(x: 24, y: 50, width: 51, height: 12), 4, Qb.sage, grain: true)
        g.pen(37, 74, k: 5).star(0, 0, 1, Qb.lite(Qb.sky, 0.45)); g.fill(ellipsePath(62, 74, 4, 4), with: .color(Qb.lite(Qb.mustard, 0.45)))
        var r = g; r.translateBy(x: 50, y: 49); r.rotate(by: .radians(sin(t * 2) * 0.09))
        var tri = Path(); tri.move(to: CGPoint(x: -15, y: 0)); tri.addLine(to: CGPoint(x: 0, y: -22)); tri.addLine(to: CGPoint(x: 15, y: 0)); tri.closeSubpath()
        Qb.solid(r, tri, Qb.coral)
        let by = 85 - 9 - abs(sin(t * 3)) * 9
        Qb.ball(g, 87, by, 8, Qb.plum)
    }
}
