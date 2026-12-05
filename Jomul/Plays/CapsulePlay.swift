import SwiftUI

/// 뽑기 기계: 유리 공 안에 알록달록한 캡슐이 가득하다. 동전을 끌어 구멍에 넣으면 짤랑, 큰 손잡이를 한 바퀴 돌리면
/// 따각따각 걸리며 안의 캡슐들이 뒤섞였다 가라앉고(서로 밀치는 공으로 흉내 낸다), 캡슐 하나가 통로를 달그락 내려와 굴러 나온다.
/// 캡슐을 톡 치면 뽁 갈라지며 작은 친구가 튀어나와 재주를 부리고 진열장 제자리로 올라간다. 열 친구를 다 모으면 잔치가 열린다.
/// 동전 없이 손잡이를 돌리면 덜컥 걸릴 뿐이고, 유리를 두드리면 캡슐이 통통 튄다.
final class CapsulePlay: ToyModel {
    private struct Ball { var x: Double, y: Double, vx = 0.0, vy = 0.0, a = 0.0; var c: Int }
    private struct Drop { var c: Int, kind: Int, spot: Int; var t = 0.0, phase = 0, x = 0.0, y = 0.0, a = 0.0, wig = 9.0 }   // 0 통로 1 굴러 나옴 2 기다림 3 열림
    private struct Toy { var kind: Int; var from: CGPoint; var t = 0.0 }
    private static let caps: [UInt32] = [0xe8604a, 0xf5c93a, 0x4fa3dc, 0x4fb8a0, 0x9a7fd0, 0xf5aab6]
    private static let br = 0.175

    private var clock = Clock(), sparks = Sparks()
    private var W = 0.0, H = 0.0
    private var balls: [Ball] = [], drops: [Drop] = [], toys: [Toy] = [], refill = 0, refillT = 0.0
    private var have = [Bool](repeating: false, count: 10), shelfT = [Double](repeating: 9, count: 10), order = Array(0..<10).shuffled(), party = -1.0
    private var credit = 0, coin: (id: Int, p: CGPoint)?, coinFly: (from: CGPoint, t: Double)?, coinBack: (p: CGPoint, t: Double)?, dishWig = 9.0, slotWig = 9.0
    private var turn = N2.Turn(), knobId: Int?, knobA = 0.0, knobTo = 0.0, turned = 0.0, dir = 0.0, clickAcc = 0.0, nudged = false
    private var jig = 9.0, flap = N2.Spring(), eye: CGPoint?, idle = 0.0

    private var wide: Bool { W > H * 1.15 }
    private var pad: Bool { N2.pad(W, H) }
    private var m: Double { wide ? min(W * 0.2, H * 0.2, 130) : min(W * 0.25, H * 0.118, 130) }                // 유리 공 반지름
    private var floorY: Double { wide ? H * (pad ? 0.84 : 0.93) : H * (pad ? 0.8 : 0.88) }
    private var cx: Double { wide ? W * 0.36 : W * 0.5 - (pad ? 0 : m * 0.1) }
    private var globe: CGPoint { CGPoint(x: cx, y: floorY - m * 3.06) }
    private var knob: (c: CGPoint, r: Double) { (CGPoint(x: cx + m * 0.32, y: floorY - m * 1.42), max(38, m * 0.43)) }
    private var slotPt: CGPoint { CGPoint(x: cx - m * 0.52, y: floorY - m * 1.5) }
    private var door: CGRect { CGRect(x: cx - m * 0.5, y: floorY - m * 0.8, width: m * 1.0, height: m * 0.56) }
    private var dish: CGPoint { wide ? CGPoint(x: max(m * 0.7 + 10, cx - m * 2.3), y: floorY - m * 0.34) : CGPoint(x: min(W - m * 0.55 - 6, cx + m * 1.66), y: floorY - m * 0.34) }
    private var capR: Double { max(31, m * 0.36) }
    private func spot(_ j: Int) -> CGPoint {
        if wide { return CGPoint(x: cx + m * 1.3 + Double(j) * capR * 2.15, y: floorY - capR * 0.7) }
        return [CGPoint(x: cx - m * 1.35, y: floorY + capR * 0.3), CGPoint(x: cx - m * 0.48, y: floorY + capR * 0.75), CGPoint(x: cx + m * 0.42, y: floorY + capR * 0.6)][j % 3]
    }
    private func shelf(_ i: Int) -> (p: CGPoint, s: Double) {
        if wide { let s = clamp(min((W - cx - m * 1.3 - 20) / 5.2, H * 0.19), 52, 104), x0 = W - 14 - s * 5.1; return (CGPoint(x: x0 + (Double(i % 5) + 0.5) * s * 1.02, y: H * 0.13 + s * 0.95 + Double(i / 5) * s * 1.22), s) }
        let s = clamp((W - 24) / 5.1, 56, 104), top = pad ? H * 0.13 : H * 0.095
        return (CGPoint(x: W / 2 + (Double(i % 5) - 2) * s * 1.02, y: top + s * 0.95 + Double(i / 5) * s * 1.2), s)
    }

    private func fill(_ n: Int) { for _ in 0..<n { balls.append(Ball(x: Double.random(in: -0.6...0.6), y: Double.random(in: -0.6...0.5), c: Int.random(in: 0..<6))) } }
    private func dispense() {
        guard let i = balls.indices.max(by: { balls[$0].y < balls[$1].y }) else { return }
        let c = balls[i].c; balls.remove(at: i)
        let kind = order.first { k in !have[k] && !drops.contains { $0.kind == k } && !toys.contains { $0.kind == k } } ?? Int.random(in: 0..<10)
        let used = Set(drops.map { $0.spot }), sp = (0..<3).first { !used.contains($0) } ?? 0
        if drops.count >= 3, let j = drops.firstIndex(where: { $0.phase == 2 }) { open(j) }
        drops.append(Drop(c: c, kind: kind, spot: sp))
        credit -= 1; S.bell(PENTA[6] * 2, 0.4); Haptic.buzz(9)
        if balls.count < 11 { refill = 9; refillT = 1.2 }
    }
    private func open(_ j: Int) {
        guard drops[j].phase == 2 else { return }
        drops[j].phase = 3; drops[j].t = 0
        let p = CGPoint(x: drops[j].x, y: drops[j].y)
        toys.append(Toy(kind: drops[j].kind, from: p))
        S.pop(); S.cymbal(0.12); Haptic.buzz(10); sparks.burst(p.x, p.y, n: 12, speed: 200); sparks.burst(p.x, p.y, n: 8, kind: 4, speed: 260)
        let k = drops[j].kind; DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { N2.voice(k) }
    }

    func tick(_ date: Date, _ size: CGSize) {
        W = size.width; H = size.height
        if balls.isEmpty, refill == 0 {
            fill(22)
            if N2.demo > 0, N2.demo < 90 {
                for i in 0..<(N2.demo == 3 ? 10 : 4) { have[order[i]] = true }
                credit = 2; drops = [Drop(c: 2, kind: order[5], spot: 0, t: 1, phase: 2, x: spot(0).x, y: spot(0).y), Drop(c: 0, kind: order[6], spot: 1, t: 1, phase: 2, x: spot(1).x, y: spot(1).y)]
                if N2.demo == 1 { knobId = -1; turned = 3.2; knobA = 3.2; dir = 1 }
                if N2.demo == 2 { open(0); toys[0].t = 0.5; drops[0].t = 0.25 }
                if N2.demo == 3 { party = 0.6 }
            }
        }
        let dt = clock.step(date); sparks.tick(dt)
        jig += dt; dishWig += dt; slotWig += dt; idle += dt; flap.step(dt, k: 110, d: 6)
        for i in 0..<10 { shelfT[i] += dt }
        // 캡슐 공들: 중력, 서로 밀치기, 유리 벽
        let r = Self.br, churn = N2.demo == 1 ? 1.4 : 0.0
        for _ in 0..<2 {
            let h = dt / 2
            for i in balls.indices {
                balls[i].vy += 7.5 * h
                if churn > 0 { balls[i].vx += -balls[i].y * churn * h * 6; balls[i].vy += balls[i].x * churn * h * 6 - 5 * h }
                balls[i].x += balls[i].vx * h; balls[i].y += balls[i].vy * h; balls[i].a += balls[i].vx * h / r
                let d = hypot(balls[i].x, balls[i].y)
                if d > 1 - r { let nx = balls[i].x / d, ny = balls[i].y / d, vn = balls[i].vx * nx + balls[i].vy * ny
                    balls[i].x = nx * (1 - r); balls[i].y = ny * (1 - r)
                    if vn > 0 { balls[i].vx -= vn * nx * 1.3; balls[i].vy -= vn * ny * 1.3 }; balls[i].vx *= 0.985; balls[i].vy *= 0.985 }
            }
            for i in balls.indices { for j in balls.indices where j > i {
                let dx = balls[j].x - balls[i].x, dy = balls[j].y - balls[i].y, d = max(0.0001, hypot(dx, dy))
                if d < r * 2 { let nx = dx / d, ny = dy / d, push = (r * 2 - d) / 2
                    balls[i].x -= nx * push; balls[i].y -= ny * push; balls[j].x += nx * push; balls[j].y += ny * push
                    let rv = (balls[j].vx - balls[i].vx) * nx + (balls[j].vy - balls[i].vy) * ny
                    if rv < 0 { balls[i].vx += rv * nx * 0.6; balls[i].vy += rv * ny * 0.6; balls[j].vx -= rv * nx * 0.6; balls[j].vy -= rv * ny * 0.6 } }
            } }
        }
        if refill > 0 { refillT -= dt; if refillT <= 0 { refillT = 0.11; refill -= 1; balls.append(Ball(x: Double.random(in: -0.3...0.3), y: -0.75, vy: 1, c: Int.random(in: 0..<6))); S.tick(refill % 5); S.wood(PENTA[refill % 10] * 2, 0.12) } }
        // 손잡이: 손을 떼면 제자리 눈금으로 돌아간다
        if knobId == nil { knobA += (knobTo - knobA) * min(1, dt * 10) }
        // 나오는 캡슐
        let dr = door, cr = capR
        for j in drops.indices {
            drops[j].t += dt; drops[j].wig += dt
            let s = spot(drops[j].spot)
            switch drops[j].phase {
            case 0:
                if Int(drops[j].t / 0.11) != Int((drops[j].t - dt) / 0.11) { S.wood(PENTA[9 - Int(drops[j].t / 0.11) % 6] , 0.3); S.tick(Int(drops[j].t * 9) % 4); Haptic.buzz(3); jig = 0.3 }
                if drops[j].t > 0.62 { drops[j].phase = 1; drops[j].t = 0; flap.v = 8; S.thock(); drops[j].x = dr.midX; drops[j].y = dr.maxY - cr * 0.3 }
            case 1:
                let e = min(1, drops[j].t / 0.7), ex = N2.ease(e), px = drops[j].x
                drops[j].x = dr.midX + (s.x - dr.midX) * ex; drops[j].y = dr.maxY - cr * 0.3 + (s.y - dr.maxY + cr * 0.3) * ex - abs(sin(e * .pi * 2.5)) * cr * 0.7 * (1 - e)
                drops[j].a += (drops[j].x - px) / cr + dt * 3 * (1 - e)
                if Int(e * 2.5) != Int(max(0, e - dt / 0.7) * 2.5), e < 1 { S.knock(.cork, 0.7 - e * 0.4); Haptic.buzz(5) }
                if e >= 1 { drops[j].phase = 2; drops[j].t = 0; drops[j].wig = 0 }
            case 2: drops[j].x = s.x; drops[j].y = s.y
            default: break
            }
        }
        drops.removeAll { $0.phase == 3 && $0.t > 0.6 }
        // 튀어나온 친구: 재주를 부리고 진열장으로
        for j in toys.indices { toys[j].t += dt }
        for ty in toys where ty.t >= 2.3 { have[ty.kind] = true; shelfT[ty.kind] = 0; Cheer.good(ty.kind); let s = shelf(ty.kind); sparks.burst(s.p.x, s.p.y - s.s * 0.3, n: 8, speed: 130)
            if have.allSatisfy({ $0 }) { party = 0; Cheer.win(&sparks, W / 2, shelf(2).p.y) } }
        toys.removeAll { $0.t >= 2.3 }
        if party >= 0 {
            party += dt
            if Int(party / 0.3) != Int((party - dt) / 0.3), party < 4 { let i = Int(party / 0.3) % 10; shelfT[i] = 0; N2.voice(i, 1, 0.4) }
            if party > 4.8, N2.demo == 0 { party = -1; have = Array(repeating: false, count: 10); order.shuffle(); S.squish(0.5) }
        }
        if let f = coinFly { coinFly = (f.from, f.t + dt / 0.22); if f.t >= 1 { coinFly = nil; credit = min(3, credit + 1); slotWig = 0; S.knock(.iron, 0.7); S.bell(PENTA[8] * 2, 0.4); Haptic.buzz(9); DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) { S.knock(.iron, 0.3) } } }
        if let b = coinBack { coinBack = (b.p, b.t + dt / 0.3); if b.t >= 1 { coinBack = nil; dishWig = 0; S.knock(.iron, 0.3) } }
        if idle > 7, credit == 0, drops.isEmpty, coin == nil { idle = 3; dishWig = 0; S.glass(PENTA[7], 0.2) }
    }

    // MARK: 그림

    private func capsule(_ ctx: GraphicsContext, _ x: Double, _ y: Double, _ r: Double, _ a: Double, _ c: Int, split: Double = 0) {
        var g = ctx; g.translateBy(x: x, y: y); g.rotate(by: .radians(a))
        let col = Color(hex: Self.caps[c % 6])
        var top = Path(); top.addArc(center: CGPoint(x: 0, y: -split * r), radius: r, startAngle: .radians(.pi), endAngle: .radians(0), clockwise: false); top.closeSubpath()
        var bot = Path(); bot.addArc(center: CGPoint(x: 0, y: split * r), radius: r, startAngle: .radians(0), endAngle: .radians(.pi), clockwise: false); bot.closeSubpath()
        g.opacity = 1 - min(1, split * 0.9)
        g.fill(bot, with: .color(Color(hex: 0xf8efdc))); g.fill(top, with: .color(col))
        var low = Path(); low.addArc(center: CGPoint(x: 0, y: split * r), radius: r, startAngle: .radians(0.35), endAngle: .radians(.pi - 0.35), clockwise: false); low.closeSubpath()
        g.fill(low, with: .color(Color(hex: 0xd9c7a6, opacity: 0.55)))                       // 아래쪽 그늘: 유리 속에서도 공 하나하나가 읽히게
        if split < 0.02 { g.stroke(ellipsePath(0, 0, r, r), with: .color(Color(hex: 0x7a6650, opacity: 0.32)), lineWidth: max(1, r * 0.07)) }
        g.fill(Path(roundedRect: CGRect(x: -r, y: -split * r - r * 0.09, width: r * 2, height: r * 0.18), cornerRadius: r * 0.06), with: .color(shade(Self.caps[c % 6], -0.15)))
        g.fill(ellipsePath(-r * 0.36, -split * r - r * 0.5, r * 0.26, r * 0.15, -0.6), with: .color(.white.opacity(0.6)))
    }
    private func trick(_ kind: Int, _ t: Double) -> (hop: Double, rot: Double, sx: Double, wave: Double, mouth: Double) {
        guard t >= 0, t < 1.3 else { return (0, 0, 1, 0, 0) }
        let e = t / 1.3
        switch kind % 5 {
        case 0: return (abs(sin(e * .pi)) * 0.6, 0, cos(e * TAU * 2), 0, 0.6)
        case 1: return (abs(sin(e * .pi * 3)) * 1.5, 0, 1, 0, 0.8)
        case 2: return (0, sin(e * TAU * 3) * 0.12, 1, 1, abs(sin(e * 14)))
        case 3: return (abs(sin(e * .pi * 6)) * 0.35, sin(e * TAU * 3) * 0.35, 1, 0, 0.5)
        default: return (sin(e * .pi) * 1.8, e * TAU, 1, 0, 0.8)
        }
    }
    private func friend(_ ctx: GraphicsContext, _ kind: Int, _ p: CGPoint, _ r: Double, _ T: Double, _ tt: Double, shadow: Bool = true) {
        let tr = trick(kind, tt)
        if shadow { N2.shadow(ctx, p.x, p.y, r * 0.9, 0.13) }
        var g = ctx; g.translateBy(x: p.x, y: p.y - tr.hop * r - r * 1.6); g.rotate(by: .radians(tr.rot)); g.scaleBy(x: abs(tr.sx) < 0.15 ? 0.15 : tr.sx, y: 1); g.translateBy(x: 0, y: r * 1.6)
        g.volume(CGRect(x: -r * 1.4, y: -r * 3.3, width: r * 2.8, height: r * 3.4)) { l in N2.buddy(l, kind, 0, 0, r: r, T: T, look: N2.look(p, eye, reach: 260), mouth: tr.mouth, joy: tt < 1.3 ? 1 : 0, wave: tr.wave, seed: Double(kind) * 1.3, shadow: false) }
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        let T = clock.T, m = m, fy = floorY, gc = globe
        // 장난감 가게: 줄무늬 벽, 바둑판 바닥, 깃발 줄
        Backdrops.room(ctx, W, H, wall: 0xfdf1dc, floor: 0xf2d9b0, floorY: (fy - m * 0.5) / H)
        for j in 0..<Int((W + BLEED * 2) / 56) + 1 where j % 2 == 0 { ctx.fill(Path(CGRect(x: -BLEED + Double(j) * 56, y: -BLEED, width: 56, height: fy - m * 0.5 + BLEED)), with: .color(Color(hex: 0xfbe6c4))) }
        ctx.fill(Path(CGRect(x: -BLEED, y: fy - m * 0.5 - 10, width: W + BLEED * 2, height: 10)), with: .color(Color(hex: 0xfbf6ec)))
        for j in 0..<Int((W + BLEED * 2) / 64) + 1 { for q in 0..<5 where (j + q) % 2 == 0 { let y0 = fy - m * 0.5 + Double(q) * 34; ctx.fill(Path(CGRect(x: -BLEED + Double(j) * 64, y: y0, width: 64, height: 34)), with: .color(Color(hex: 0xe9c998, opacity: 0.55))) } }
        if pad || wide { let by = pad ? H * 0.075 : H * 0.1; var rope = Path(); rope.move(to: CGPoint(x: -20, y: by)); rope.addQuadCurve(to: CGPoint(x: (wide ? cx + m * 1.2 : W + 20), y: by), control: CGPoint(x: (wide ? cx * 0.5 : W / 2), y: by + 46)); ctx.stroke(rope, with: .color(Color(hex: 0xc99a62)), lineWidth: 2.5)
            let n = wide ? 6 : 9; for j in 0..<n { let t = (Double(j) + 0.5) / Double(n), ex = (wide ? cx + m * 1.2 : W + 20) + 20, x = -20 + ex * t, y = by + 46 * 2 * t * (1 - t) + 2; var g = ctx; g.translateBy(x: x, y: y); g.rotate(by: .radians(sin(T * 2 + Double(j)) * 0.08)); g.fill(Pen(g: g, k: 1).path([(-11, 0), (11, 0), (0, 24)]), with: .color(Color(hex: Self.caps[j % 6]))) } }
        // 진열장
        let s0 = shelf(0), s4 = shelf(4), s9 = shelf(9), sl = s0.s
        let frame = CGRect(x: s0.p.x - sl * 0.62, y: s0.p.y - sl * 0.98, width: s4.p.x - s0.p.x + sl * 1.24, height: s9.p.y - s0.p.y + sl * 1.2)
        ctx.volume(frame) { l in
            N2.plank(l, frame, rad: 14, 0xddb987, thick: 5, grain: 0.4)
            l.fill(Path(roundedRect: frame.insetBy(dx: 8, dy: 8), cornerRadius: 9), with: .color(Color(hex: 0xfdf3e0)))
            for row in 0..<2 { let y = shelf(row * 5).p.y + 3; N2.plank(l, CGRect(x: frame.minX + 4, y: y, width: frame.width - 8, height: 9), rad: 4, 0xc99a62, thick: 3, grain: 0) }
        }
        for i in 0..<10 {
            let s = shelf(i)
            if have[i] { friend(ctx, i, s.p, sl * 0.2, T, shelfT[i]) }
            else { ctx.fill(ellipsePath(s.p.x, s.p.y - sl * 0.4, sl * 0.2, sl * 0.2), with: .color(Color(hex: 0xe9d9bc))); ctx.fill(ellipsePath(s.p.x, s.p.y - sl * 0.13, sl * 0.14, sl * 0.13), with: .color(Color(hex: 0xe9d9bc))); ctx.fill(ellipsePath(s.p.x, s.p.y - sl * 0.4, sl * 0.05, sl * 0.05), with: .color(Color(hex: 0xfdf3e0))) }
        }
        // 동전 접시
        let dp = dish, dw = N2.wob(dishWig, 0.5, 22), cr0 = max(24, m * 0.27)
        if credit == 0, coin == nil, coinFly == nil { N2.glow(ctx, dp.x, dp.y - cr0 * 0.4, cr0 * 2.3, T) }
        N2.shadow(ctx, dp.x, dp.y + cr0 * 1.3, cr0 * 1.5, 0.12)
        ctx.volume(CGRect(x: dp.x - cr0 * 2, y: dp.y - cr0 * 2, width: cr0 * 4, height: cr0 * 4)) { l in
            let d = Pen(g: l, k: cr0).turned(dp.x / cr0, dp.y / cr0, 0)
            d.p([(-1.5, 0.5), (1.5, 0.5), (1.1, 1.3), (-1.1, 1.3)], Color(hex: 0x4fb8a0)); d.e(0, 0.5, 1.5, 0.42, Color(hex: 0x7fd0bb)); d.e(0, 0.55, 1.25, 0.3, Color(hex: 0x3fa08c))
            for (j, q) in [(-0.6, 0.38, -0.25), (0.55, 0.36, 0.2), (0.0, 0.1, 0.0)].enumerated() { let cc = d.turned(q.0, q.1 - abs(dw) * 0.5 * Double(j), q.2 + dw * 0.3); cc.e(0, 0.08, 0.84, 0.5, Color(hex: 0xd9a82a)); cc.e(0, 0, 0.84, 0.5, .mustard); cc.e(0, 0, 0.56, 0.32, Color(hex: 0xf7d968)); cc.star(0, 0, 0.28, Color(hex: 0xd9a82a)) }
        }
        // 기계
        let jx = N2.wob(jig, 0.4, 44) * 3, near = coin.map { hypot($0.p.x - slotPt.x, $0.p.y - slotPt.y) < m * 1.1 } ?? false
        N2.shadow(ctx, cx, fy + 4, m * 1.2, 0.15)
        var g = ctx; g.translateBy(x: cx + jx, y: fy)
        g.volume(CGRect(x: -m * 1.2, y: -m * 4.4, width: m * 2.4, height: m * 4.4)) { l in
            let d = Pen(g: l, k: m), red: UInt32 = 0xe8604a
            for s in [-1.0, 1.0] { d.r(s * 0.72 - 0.14, -0.14, 0.28, 0.14, 0.05, Color(hex: 0x3a4a5a)) }
            d.p([(-0.86, -2.08), (0.86, -2.08), (1.0, -0.1), (-1.0, -0.1)], Color(hex: red)); d.p([(0.5, -2.08), (0.86, -2.08), (1.0, -0.1), (0.62, -0.1)], shade(red, -0.12))
            d.r(-1.04, -0.3, 2.08, 0.22, 0.1, shade(red, -0.2)); d.r(-0.74, -2.0, 0.14, 1.6, 0.07, .white.opacity(0.22))
            d.r(-0.62, -2.3, 1.24, 0.3, 0.1, Color(hex: 0xf5c93a)); d.r(-0.62, -2.3, 1.24, 0.08, 0.04, .white.opacity(0.35))
            d.e(0, -4.02, 0.5, 0.14, shade(red, -0.15)); d.r(-0.42, -4.16, 0.84, 0.16, 0.08, Color(hex: red)); d.e(0, -4.2, 0.12, 0.1, .mustard)
        }
        // 유리 공과 캡슐
        var gg = ctx; gg.translateBy(x: gc.x + jx, y: gc.y)
        gg.fill(ellipsePath(0, 0, m, m), with: .color(Color(hex: 0xdff1f7)))
        var bc = gg; bc.clip(to: ellipsePath(0, 0, m * 0.985, m * 0.985))
        for b in balls { capsule(bc, b.x * m, b.y * m, Self.br * m, b.a, b.c) }
        gg.stroke(ellipsePath(0, 0, m * 0.985, m * 0.985), with: .color(.white.opacity(0.9)), lineWidth: max(3, m * 0.035))
        gg.stroke(Path { p in p.addArc(center: .zero, radius: m * 0.8, startAngle: .radians(3.5), endAngle: .radians(4.4), clockwise: false) }, with: .color(.white.opacity(0.75)), style: StrokeStyle(lineWidth: m * 0.07, lineCap: .round))
        gg.stroke(Path { p in p.addArc(center: .zero, radius: m * 0.8, startAngle: .radians(4.6), endAngle: .radians(4.75), clockwise: false) }, with: .color(.white.opacity(0.75)), style: StrokeStyle(lineWidth: m * 0.07, lineCap: .round))
        let d = Pen(g: g, k: m)
        // 동전 구멍과 불빛
        let sw = N2.wob(slotWig, 0.4, 30) * 0.05
        if near || (coin != nil) { N2.glow(ctx, slotPt.x, slotPt.y, m * 0.55, T, .mustard) }
        d.r(-0.72 - sw, -1.78, 0.4, 0.56, 0.1, Color(hex: 0xc9d1d8)); d.r(-0.56 - sw, -1.7, 0.08, 0.4, 0.04, Color(hex: 0x3a4a5a)); d.r(-0.7 - sw, -1.76, 0.1, 0.5, 0.05, .white.opacity(0.4))
        for j in 0..<3 { d.e(-0.66 + Double(j) * 0.14, -1.08, 0.05, 0.05, j < credit ? Color(hex: 0xfbe38a) : Color(hex: 0x9a3a2c)); if j < credit { d.e(-0.66 + Double(j) * 0.14, -1.08, 0.08, 0.08, Color(hex: 0xfbe38a, opacity: 0.35 + 0.2 * sin(T * 6))) } }
        // 손잡이
        let kn = knob
        if credit > 0, knobId == nil { N2.glow(ctx, kn.c.x, kn.c.y, kn.r * 1.7, T) }
        var kg = ctx; kg.translateBy(x: kn.c.x + jx, y: kn.c.y)
        kg.fill(ellipsePath(0, 3, kn.r * 1.08, kn.r * 1.08), with: .color(Color(hex: 0x2f3b55, opacity: 0.2))); kg.fill(ellipsePath(0, 0, kn.r * 1.08, kn.r * 1.08), with: .color(Color(hex: 0xc9d1d8)))
        for j in 0..<12 { let a = Double(j) * TAU / 12; kg.fill(ellipsePath(cos(a) * kn.r * 0.94, sin(a) * kn.r * 0.94, 2.2, 2.2), with: .color(Color(hex: 0x7a8590))) }
        kg.rotate(by: .radians(knobA))
        kg.fill(ellipsePath(0, 0, kn.r * 0.8, kn.r * 0.8), with: .color(Color(hex: 0xf7d968))); kg.fill(ellipsePath(0, 0, kn.r * 0.62, kn.r * 0.62), with: .color(.mustard.opacity(0.5)))
        kg.fill(Path(roundedRect: CGRect(x: -kn.r * 0.98, y: -kn.r * 0.24, width: kn.r * 1.96, height: kn.r * 0.48), cornerRadius: kn.r * 0.24), with: .color(Color(hex: 0xfbf6ec)))
        kg.fill(Path(roundedRect: CGRect(x: -kn.r * 0.9, y: -kn.r * 0.19, width: kn.r * 1.8, height: kn.r * 0.12), cornerRadius: kn.r * 0.06), with: .color(.white))
        kg.fill(ellipsePath(kn.r * 0.7, 0, kn.r * 0.12, kn.r * 0.12), with: .color(.coral))
        // 나오는 문
        let dr = door.offsetBy(dx: jx, dy: 0)
        ctx.fill(Path(roundedRect: dr.insetBy(dx: -5, dy: -5), cornerRadius: 12), with: .color(Color(hex: 0xc9d1d8)))
        ctx.fill(Path(roundedRect: dr, cornerRadius: 8), with: .color(Color(hex: 0x3a2a2a)))
        for dp in drops where dp.phase == 1 && dp.t < 0.25 { var c = ctx; c.clip(to: Path(roundedRect: dr, cornerRadius: 8)); capsule(c, dp.x, dp.y, capR * 0.7, dp.a, dp.c) }
        var fg = ctx; fg.translateBy(x: dr.midX, y: dr.minY); fg.scaleBy(x: 1, y: max(0.2, 1 - abs(flap.x) * 0.5))
        fg.fill(Path(roundedRect: CGRect(x: -dr.width / 2, y: 0, width: dr.width, height: dr.height * 0.62), cornerRadius: 8), with: .color(Color(hex: 0xcfeaf7, opacity: 0.75)))
        fg.fill(Path(roundedRect: CGRect(x: -dr.width / 2 + 6, y: 5, width: dr.width - 12, height: 5), cornerRadius: 2.5), with: .color(.white.opacity(0.7)))
        // 굴러 나온 캡슐
        for dp in drops where dp.phase > 0 && !(dp.phase == 1 && dp.t < 0.25) {
            let cr = capR * (dp.phase == 1 ? 0.7 + 0.3 * min(1, dp.t / 0.7) : 1)
            if dp.phase == 3 { capsule(ctx, dp.x - dp.t * 60, dp.y - dp.t * 150 + dp.t * dp.t * 260, cr, -dp.t * 5, dp.c, split: min(1, dp.t * 4)) ; continue }
            N2.shadow(ctx, dp.x, dp.y + cr, cr * 0.9, 0.14)
            if dp.phase == 2 { N2.glow(ctx, dp.x, dp.y, cr * 1.8, T + Double(dp.spot)) }
            capsule(ctx, dp.x, dp.y - (dp.phase == 2 ? abs(sin(T * 2.4 + Double(dp.spot))) * 4 : 0), cr, dp.a + N2.wob(dp.wig, 0.6, 20) * 0.4 + (dp.phase == 2 ? sin(T * 2.4 + Double(dp.spot)) * 0.12 : 0), dp.c)
        }
        // 재주 부리는 친구
        for ty in toys {
            let s = shelf(ty.kind), r0 = max(22, m * 0.3)
            if ty.t < 1.6 { let e = N2.back(min(1, ty.t / 0.3)); friend(ctx, ty.kind, CGPoint(x: ty.from.x, y: ty.from.y + capR * 0.8), r0 * e, T, ty.t - 0.3) }
            else { let e = N2.ease((ty.t - 1.6) / 0.7), x = ty.from.x + (s.p.x - ty.from.x) * e, y = ty.from.y + capR * 0.8 + (s.p.y - ty.from.y - capR * 0.8) * e - sin(e * .pi) * m * 1.2
                friend(ctx, ty.kind, CGPoint(x: x, y: y), r0 + (sl * 0.2 - r0) * e, T, 9, shadow: false) }
        }
        // 동전(손에 든 것, 날아드는 것, 돌아가는 것)
        func coinArt(_ p: CGPoint, _ sc: Double, _ spin: Double) { var c = ctx; c.translateBy(x: p.x, y: p.y); c.scaleBy(x: sc * max(0.2, abs(cos(spin))), y: sc); c.fill(ellipsePath(0, 2, cr0, cr0), with: .color(Color(hex: 0xd9a82a))); c.fill(ellipsePath(0, 0, cr0, cr0), with: .color(.mustard)); c.fill(ellipsePath(0, 0, cr0 * 0.72, cr0 * 0.72), with: .color(Color(hex: 0xf7d968))); Pen(g: c, k: cr0).star(0, 0, 0.42, Color(hex: 0xd9a82a)) }
        if let c = coin { N2.shadow(ctx, c.p.x, c.p.y + cr0 * 1.8, cr0 * 0.8, 0.1); coinArt(CGPoint(x: c.p.x, y: c.p.y - cr0 * 0.9), 1.1, 0) }
        if let f = coinFly { let e = N2.ease(f.t); coinArt(CGPoint(x: f.from.x + (slotPt.x - f.from.x) * e, y: f.from.y + (slotPt.y - f.from.y) * e), 1.1 - e * 0.6, e * 4) }
        if let b = coinBack { let e = N2.ease(b.t); coinArt(CGPoint(x: b.p.x + (dp.x - b.p.x) * e, y: b.p.y + (dp.y - b.p.y) * e - sin(e * .pi) * 30), 1.1 - e * 0.3, e * 3) }
        sparks.draw(ctx)
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        eye = phase == .ended ? nil : p; idle = 0
        let kn = knob, m = m
        switch phase {
        case .began:
            if let j = drops.indices.reversed().first(where: { drops[$0].phase == 2 && hypot(drops[$0].x - p.x, drops[$0].y - p.y) < capR * 1.35 }) { open(j); return }   // 캡슐: 뽁
            if hypot(p.x - kn.c.x, p.y - kn.c.y) < kn.r * 1.5 { knobId = id; turn.begin(p, kn.c); turned = 0; dir = 0; nudged = false; S.click(false); Haptic.buzz(4); return }
            if coin == nil, coinFly == nil, hypot(p.x - dish.x, p.y - dish.y) < max(46, m * 0.75) { coin = (id, p); dishWig = 0; S.knock(.iron, 0.4); S.glass(PENTA[8] * 2, 0.25); Haptic.buzz(5); return }
            for i in 0..<10 where hypot(p.x - shelf(i).p.x, p.y - (shelf(i).p.y - shelf(i).s * 0.4)) < shelf(i).s * 0.52 {
                Haptic.buzz(5)
                if have[i] { shelfT[i] = 0; N2.voice(i); sparks.hearts(shelf(i).p.x, shelf(i).p.y - shelf(i).s * 0.8, n: 1) } else { S.wood(PENTA[i], 0.3) }
                return
            }
            if hypot(p.x - globe.x, p.y - globe.y) < m * 1.05 {           // 유리를 두드리면 캡슐이 튄다
                let ux = (p.x - globe.x) / m, uy = (p.y - globe.y) / m
                for i in balls.indices { let d = max(0.2, hypot(balls[i].x - ux, balls[i].y - uy)); balls[i].vx += (balls[i].x - ux) / d * 1.6 / d * 0.4 + Double.random(in: -0.5...0.5); balls[i].vy -= 2.4 / (d + 0.4) }
                jig = 0; S.glass(PENTA[Int.random(in: 5...9)] * 2, 0.4); S.knock(.cork, 0.4); Haptic.buzz(6); sparks.add(0, p.x, p.y, vy: -80, life: 0.5, size: 0.7)
                return
            }
            if door.insetBy(dx: -10, dy: -10).contains(p) { flap.v = 7; S.knock(.wood, 0.5); S.tick(1); Haptic.buzz(4); return }
            if abs(p.x - cx) < m * 1.05, p.y > globe.y, p.y < floorY { jig = 0; S.knock(.iron, 0.35); S.wood(196, 0.3); Haptic.buzz(5); for i in balls.indices { balls[i].vy -= Double.random(in: 0.3...1.2) }; return }
            S.tick(Int.random(in: 0...4)); Haptic.buzz(3); sparks.add(0, p.x, p.y, vy: -80, life: 0.5, size: 0.6)
        case .moved:
            if coin?.id == id { coin = (id, p) }
            guard knobId == id else { return }
            let d = turn.move(p, kn.c)
            if credit == 0 {                                             // 동전이 없으면 덜컥 걸린다
                knobA = clamp(knobA + d, knobTo - 0.25, knobTo + 0.25)
                if !nudged, abs(knobA - knobTo) > 0.2 { nudged = true; Cheer.nope(); dishWig = 0; jig = 0.2 }
                return
            }
            if dir == 0, abs(d) > 0.01 { dir = d > 0 ? 1 : -1 }
            guard d * dir > 0 else { return }
            knobA += d; turned += abs(d); clickAcc += abs(d)
            for i in balls.indices { balls[i].vx += -balls[i].y * d * 3.4 + Double.random(in: -0.4...0.4) * abs(d) * 4; balls[i].vy += balls[i].x * d * 3.4 - abs(d) * 2.6 }   // 뒤섞인다
            if clickAcc > 0.52 { clickAcc = 0; S.click(true); S.knock(.iron, 0.14 + turned / TAU * 0.2); S.wood(PENTA[Int(turned / 0.52) % 10], 0.2); Haptic.buzz(7) }
            if turned >= TAU { knobTo += dir * TAU; knobA = knobTo; turned = 0; dir = 0; knobId = nil; dispense() }
        case .ended:
            if knobId == id { knobId = nil; if turned > 0.3 { S.tick(0) }; turned = 0; dir = 0 }
            if let c = coin, c.id == id {
                coin = nil
                if hypot(c.p.x - slotPt.x, c.p.y - 20 - slotPt.y) < m * 1.15, credit < 3 { coinFly = (CGPoint(x: c.p.x, y: c.p.y - 20), 0) }
                else { coinBack = (CGPoint(x: c.p.x, y: c.p.y - 20), 0); S.wood(294, 0.25) }
            }
        }
    }
}

extension Play {
    static let capsule = Play(id: "capsule", name: "뽑기 기계", hint: "동전을 넣고 손잡이를 돌려 캡슐을 뽑아요.", make: { CapsulePlay() }) { g, t in
        let d = g.pen(46, 86, k: 17)
        d.p([(-0.86, -2.08), (0.86, -2.08), (1.0, 0), (-1.0, 0)], .coral); d.r(-0.62, -2.3, 1.24, 0.3, 0.1, .mustard)
        d.e(0, -3.1, 1.0, 1.0, Color(hex: 0xdff1f7))
        let cols: [Color] = [.coral, .mustard, .sky, .sage, .plum]
        for (j, q) in [(-0.5, -2.6), (0.0, -2.45), (0.5, -2.6), (-0.3, -3.0), (0.3, -3.0), (0.0, -3.4), (-0.6, -3.2), (0.6, -3.25)].enumerated() { let w = sin(t * 3 + Double(j)) * 0.04; d.e(q.0 + w, q.1 - abs(w), 0.26, 0.26, .cream); d.dome(q.0 + w, q.1 - abs(w), 0.26, 0.26, cols[j % 5]) }
        g.stroke(ellipsePath(46, 86 - 3.1 * 17, 17, 17), with: .color(.white.opacity(0.9)), lineWidth: 1.5)
        d.r(-0.4, -4.24, 0.8, 0.2, 0.08, .coral); d.r(-0.4, -0.8, 0.8, 0.5, 0.1, Color(hex: 0x3a2a2a))
        d.e(0.3, -1.5, 0.36, 0.36, Color(hex: 0xc9d1d8)); d.turned(0.3, -1.5, t * 2.5).r(-0.34, -0.09, 0.68, 0.18, 0.09, .cream)
        let e = (t * 0.5).truncatingRemainder(dividingBy: 1), x = 60 + e * 26, y = 80 - abs(sin(e * 9)) * 6 * (1 - e)
        var c = g; c.translateBy(x: x, y: y); c.rotate(by: .radians(e * 9)); let p = Pen(g: c, k: 6.5); p.e(0, 0, 1, 1, .cream); p.dome(0, 0, 1, 1, .sky)
    }
}
