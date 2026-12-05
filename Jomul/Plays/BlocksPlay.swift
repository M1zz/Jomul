import SwiftUI

/// 블록 쌓기: 선반에서 나무 블록을 끌어다 놓으면 떨어져 쌓인다. 무게중심이 받침 밖으로 나가면 미끄러져 떨어지고,
/// 세모 위에는 아무것도 못 얹는다. 공 단추를 누르면 공이 굴러 와 탑을 와르르 무너뜨린다. 별 높이까지 쌓으면 환호.
final class BlocksPlay: ToyModel {
    /// state: 0 손에 들림, 1 떨어짐, 2 놓임, 3 미끄러짐, 4 맞아서 날아감
    private struct Block { var id: Int; var kind: Int; var c: Color; var x: Double, y: Double; var vx = 0.0, vy = 0.0, a = 0.0, spin = 0.0; var state = 0; var dir = 1.0, t = 0.0; var bounces = 0 }
    private static let paints: [Color] = [.coral, .mustard, .sky, .sage, .plum, .maple]

    private var clock = Clock(), sparks = Sparks()
    private var W = 0.0, H = 0.0
    private var u: Double { min(W, H) }
    private var b: Double { min(W * 0.13, H * 0.11) }        // 블록 한 칸
    private var floorY: Double { H * 0.8 }
    private var shelfY: Double { H * 0.17 + b * 0.5 }
    private var blocks: [Block] = []
    private var held: [Int: Int] = [:]                       // 손가락 → 블록 id
    private var nextID = 0, shelfC = [0, 1, 2, 3]
    private var ballX: Double?, lastKnock = 0.0
    private var round = 0, cheered = false, cheerT = 9.0
    private var btn: CGPoint { CGPoint(x: max(42, W * 0.1), y: H * 0.9) }
    private var btnR: Double { min(H * 0.085, 34) }
    private var markY: Double { floorY - min((3.4 + Double(round % 3) * 0.7) * b, (floorY - shelfY) * 0.8) }

    private func dims(_ kind: Int) -> (Double, Double) {
        switch kind { case 1: return (b * 2, b * 0.5); case 2: return (b, b * 0.9); case 3: return (b * 1.5, b); default: return (b, b) }
    }
    private func shelfSpot(_ k: Int) -> CGPoint {
        let ws = [1.0, 2.0, 1.0, 1.5], gap = 0.35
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
    private func clatter(_ v: Double) {
        guard clock.T - lastKnock > 0.06 else { return }
        lastKnock = clock.T; S.knock(.wood, v); Haptic.buzz(4 + v * 6)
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
        fling(i, power); clatter(0.9)
        for j in above { knock(j, power * 0.92) }
    }

    func tick(_ date: Date, _ size: CGSize) {
        if W != size.width || H != size.height { blocks = []; held = [:]; ballX = nil; cheered = false }
        W = size.width; H = size.height
        let dt = clock.step(date); sparks.tick(dt); cheerT += dt
        let grav = H * 2.6
        for i in blocks.indices {
            var k = blocks[i]; let (w, h) = dims(k.kind)
            k.t += dt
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
                    clatter(clamp(k.vy / (H * 1.2), 0.2, 1))
                    k.y = top - h / 2; k.vy = 0; k.state = 2; k.t = 0
                    blocks[i] = k
                    if top < floorY {
                        // 받침의 양 끝(세모는 꼭짓점뿐) 밖으로 무게중심이 나가면 기운다
                        var lo = Double.infinity, hi = -Double.infinity
                        for j in supports(i, margin: 3) {
                            let o = blocks[j], half = o.kind == 2 ? b * 0.1 : dims(o.kind).0 / 2
                            lo = min(lo, o.x - half); hi = max(hi, o.x + half)
                        }
                        if k.x < lo || k.x > hi { k.state = 3; k.dir = k.x < lo ? -1 : 1 }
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
                    clatter(clamp(0.9 - Double(k.bounces) * 0.25, 0.2, 1))
                    if k.bounces >= 3 { k.t = 99; sparks.add(6, k.x, k.y, vy: -30, life: 0.7) }
                }
            default: k.a = sin(clock.T * 9) * 0.05
            }
            blocks[i] = k
        }
        blocks.removeAll { $0.state == 4 && ($0.t > 6 || $0.x > W + BLEED) }
        // 공
        if let x = ballX {
            let r = b * 0.5, nx = x + W * 1.0 * dt, cy = floorY - r
            for i in blocks.indices where (1...3).contains(blocks[i].state) {
                let k = blocks[i], (w, h) = dims(k.kind)
                let qx = clamp(nx, k.x - w / 2, k.x + w / 2), qy = clamp(cy, k.y - h / 2, k.y + h / 2)
                if hypot(nx - qx, cy - qy) < r { knock(i, 1); sparks.burst(qx, qy, n: 5, speed: 150) }
            }
            ballX = nx > W + r + 60 ? nil : nx
        }
        // 별 높이
        let tall = blocks.contains { $0.state == 2 && $0.t > 0.35 && $0.y - dims($0.kind).1 / 2 <= markY + 1 }
        if tall, !cheered { cheered = true; cheerT = 0; Cheer.win(&sparks, W / 2, markY) }
        if cheered, cheerT > 2.5, !blocks.contains(where: { $0.state == 2 && $0.y - dims($0.kind).1 / 2 < markY + b * 0.5 }) { cheered = false; round += 1 }
        // 너무 많아지면 가장 오래된 바닥 블록이 톡 빠진다
        if blocks.filter({ $0.state == 2 }).count > 16, let i = blocks.firstIndex(where: { $0.state == 2 }) { fling(i, 0.6) }
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        Backdrops.room(ctx, W, H, floorY: 0.8)
        let T = clock.T
        // 별 높이 줄
        var dash = Path(); dash.move(to: CGPoint(x: W * 0.13, y: markY)); dash.addLine(to: CGPoint(x: W, y: markY))
        ctx.stroke(dash, with: .color(Color.ink.opacity(0.22)), style: StrokeStyle(lineWidth: 3, lineCap: .round, dash: [2, 12]))
        ctx.pen(W * 0.07, markY, k: u * 0.045 * (1 + 0.08 * sin(T * 3))).star(0, 0, 1, cheered ? .mustard : Color(hex: 0xd7dfe6), cheered ? T * 2 : 0)
        // 선반
        let first = shelfSpot(0), lastSpot = shelfSpot(3)
        ctx.fill(Path(roundedRect: CGRect(x: first.x - b * 0.9, y: shelfY, width: lastSpot.x - first.x + b * 2.05, height: b * 0.18), cornerRadius: b * 0.08), with: .color(.beech))
        for k in 0..<4 { let s = shelfSpot(k); drawBlock(ctx, k, Self.paints[shelfC[k] % 6], s.x, s.y, sin(T * 2 + Double(k)) * 0.025) }
        ctx.thing(.chick, W * 0.9, H * 0.93 - (cheerT < 2 ? abs(sin(cheerT * 8)) * u * 0.05 : 0), k: u * 0.075, t: T)
        // 공 단추
        let q = btn, r = btnR
        ctx.fill(ellipsePath(q.x, q.y + 3, r, r), with: .color(Color(hex: 0xb58a58)))
        ctx.fill(ellipsePath(q.x, q.y, r, r), with: .color(.maple))
        drawBall(ctx, q.x, q.y, r * (0.62 + 0.04 * sin(T * 3)), T * 0.6)
        for k in blocks where k.state != 0 { drawBlock(ctx, k.kind, k.c, k.x, k.y, k.a) }
        if let x = ballX { let br = b * 0.5; drawBall(ctx, x, floorY - br, br, x / br) }
        for k in blocks where k.state == 0 { drawBlock(ctx, k.kind, k.c, k.x, k.y, k.a) }
        sparks.draw(ctx)
    }

    private func drawBall(_ ctx: GraphicsContext, _ x: Double, _ y: Double, _ r: Double, _ a: Double) {
        var g = ctx; g.translateBy(x: x, y: y); g.rotate(by: .radians(a))
        g.fill(ellipsePath(0, 0, r, r), with: .color(.coral))
        g.fill(ellipsePath(0, 0, r, r * 0.3), with: .color(.cream))
        g.fill(ellipsePath(0, 0, r * 0.22, r * 0.22), with: .color(.sky))
    }

    private func drawBlock(_ ctx: GraphicsContext, _ kind: Int, _ c: Color, _ x: Double, _ y: Double, _ a: Double) {
        let (w, h) = dims(kind), unit = b
        var g = ctx; g.translateBy(x: x, y: y); g.rotate(by: .radians(a))
        let r = CGRect(x: -w / 2, y: -h / 2, width: w, height: h)
        g.volume(r) { l in
            var p = Path(roundedRect: r, cornerRadius: unit * 0.1)
            if kind == 2 {
                p = Path(); p.move(to: CGPoint(x: -w / 2, y: h / 2)); p.addLine(to: CGPoint(x: 0, y: -h / 2)); p.addLine(to: CGPoint(x: w / 2, y: h / 2)); p.closeSubpath()
            } else if kind == 3 {
                p = Path(); p.move(to: CGPoint(x: -w / 2, y: h / 2)); p.addLine(to: CGPoint(x: -w / 2, y: -h / 2)); p.addLine(to: CGPoint(x: w / 2, y: -h / 2)); p.addLine(to: CGPoint(x: w / 2, y: h / 2))
                for i in 0...12 { let t = Double.pi * Double(i) / 12; p.addLine(to: CGPoint(x: cos(t) * w * 0.27, y: h / 2 - sin(t) * w * 0.27)) }
                p.closeSubpath()
            }
            l.fill(p, with: .color(c))
            l.stroke(p, with: .color(.black.opacity(0.13)), lineWidth: 1.5)
            if kind != 2 { l.fill(Path(roundedRect: CGRect(x: -w / 2 + unit * 0.12, y: -h / 2 + unit * 0.09, width: w - unit * 0.24, height: unit * 0.07), cornerRadius: unit * 0.035), with: .color(.white.opacity(0.35))) }
        }
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        guard W > 0 else { return }
        switch phase {
        case .began:
            if hypot(p.x - btn.x, p.y - btn.y) < btnR * 1.3 {
                if ballX == nil { ballX = -b; S.thock(); Haptic.buzz(8) } else { S.tick(2) }
                return
            }
            for k in 0..<4 {
                let s = shelfSpot(k), (w, h) = dims(k)
                if abs(p.x - s.x) < max(26, w / 2 + b * 0.17), abs(p.y - s.y) < max(30, h / 2 + b * 0.3) {
                    nextID += 1
                    blocks.append(Block(id: nextID, kind: k, c: Self.paints[shelfC[k] % 6], x: s.x, y: s.y))
                    held[id] = nextID; shelfC[k] += 1 + k
                    S.pop(); Haptic.buzz(5); move(id, p)
                    return
                }
            }
            if let i = blocks.lastIndex(where: { k in let (w, h) = dims(k.kind); return (1...3).contains(k.state) && abs(p.x - k.x) < w / 2 + 10 && abs(p.y - k.y) < h / 2 + 10 }) {
                blocks[i].state = 0; held[id] = blocks[i].id
                S.tick(3); Haptic.buzz(4); move(id, p)
            } else { S.tick(1); sparks.add(0, p.x, p.y, vy: -120, life: 0.6, size: 0.7) }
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
        g.fill(Path(roundedRect: CGRect(x: 30, y: 62, width: 22, height: 22), cornerRadius: 3), with: .color(.sky))
        g.fill(Path(roundedRect: CGRect(x: 54, y: 62, width: 22, height: 22), cornerRadius: 3), with: .color(.mustard))
        g.fill(Path(roundedRect: CGRect(x: 28, y: 50, width: 50, height: 11), cornerRadius: 3), with: .color(.sage))
        let d = g.pen(53 + sin(t * 2) * 2, 49, k: 12)
        d.p([(-1, 0), (0, -1.6), (1, 0)], .coral)
    }
}
