import SwiftUI

/// 풍선 펌프: 손잡이를 아래로 꾹 누르면(끄는 만큼 묵직하게 내려간다) 공기가 호스를 불룩 타고 가서 풍선이 그만큼 부푼다.
/// 손을 떼면 손잡이가 스프링처럼 가볍게 올라온다. 풍선은 부풀수록 옅어지고 팽팽해져 떨리고, 다 차면 매듭이 지어지며
/// 모양 풍선(하트·별·꽃·강아지·토끼·고래)이 되어 둥실 떠올라 위쪽에 줄을 달고 모인다. 너무 넣으면 삐익 하고 바람이 조금 샌다.
/// 대여섯 개가 모이면 환호와 함께 다발이 날아가고 다른 색·모양으로 다시 시작한다.
final class PumpPlay: ToyModel {
    private struct Floaty { var kind: Int, hex: UInt32, x: Double, y: Double, seed: Double; var t = 0.0, vy = 0.0; var ox = N2.Spring(), oy = N2.Spring() }
    private struct Bulge { var amt: Double; var t = 0.0 }

    private static let hexes: [UInt32] = [0xe8604a, 0x4fa3dc, 0xf5c93a, 0x4fb8a0, 0x9a7fd0, 0xf28fa8, 0xf2a550]
    private static let perStroke = 0.27                                  // 끝까지 한 번 누르면 차는 양

    private var clock = Clock(), sparks = Sparks()
    private var W = 0.0, H = 0.0, ready = false
    private var h = 0.0, hv = 0.0, tgt = 0.0                             // 손잡이: 0 위 … 1 끝까지 내려감
    private var grab: Int?, absGrab = false, y0 = 0.0, h0 = 0.0
    private var pending = 0.0, travel = 0.0, bottomed = false, lastPuff = 0.0, lastNote = 0.0
    private var bulges: [Bulge] = []
    private var fill = 0.0, fullT = 0.0, rs = N2.Spring(), wob = N2.Spring()
    private var tieT = -1.0, spawnT = 0.0, winT = -1.0, flyT = -1.0
    private var floats: [Floaty] = [], kinds: [Int] = [], colors: [UInt32] = [], count = 6
    private var idle = 0.0, hintT = 0.0, autoT = 0.0
    private var rolls = Rolls()   // 화면이 돌면 펌프(호스 · 받침 · 풍선까지 한 덩이)와 떠 있는 모양 풍선들이 굴러서 제자리를 찾는다

    // MARK: 자리 (세로: 아래에 펌프, 위에 풍선 / 가로: 왼쪽에 펌프, 오른쪽에 풍선)
    private var wide: Bool { W > H * 1.15 }
    private var u: Double { N2.unit(W, H) }
    private var st: Double { clamp(u * (wide ? 0.27 : 0.32), 80, 150) }                   // 손잡이가 오르내리는 길이
    private var gy: Double { H * 0.9 }                                   // 펌프가 딛고 선 바닥
    private var px: Double { wide ? W * 0.17 : W / 2 - min(W * 0.23, u * 0.32) }
    private var nx: Double { wide ? W * 0.43 : W / 2 + min(W * 0.18, u * 0.26) }
    private var noz: CGPoint { CGPoint(x: nx, y: gy - st * 0.44) }        // 풍선 주둥이가 물린 자리
    private var rMax: Double { u * (wide ? 0.19 : 0.21) }
    private var rf: Double { u * 0.115 }                                 // 떠 있는 모양 풍선 크기
    private var handleY: Double { gy - st * 1.47 - (1 - h) * st }
    private var onNozzle: Bool { spawnT <= 0 && winT < 0 && flyT < 0 }
    private var canPump: Bool { onNozzle && tieT < 0 }
    private var hex: UInt32 { colors.isEmpty ? 0xe8604a : colors[floats.count % colors.count] }
    private func radius(_ f: Double) -> Double { rMax * (0.24 + 0.76 * pow(clamp(f, 0, 1.2), 0.62)) }
    private var center: CGPoint { CGPoint(x: noz.x, y: noz.y - rMax * 1.2) }

    private func slot(_ i: Int) -> CGPoint {
        let row = i / 3, col = i % 3, inRow = row == 0 ? min(3, count) : count - 3
        let sp = wide ? min(W * 0.125, u * 0.3) : min(W * 0.29, u * 0.34)
        let cx = wide ? W * 0.77 : W / 2, top = H * (wide ? 0.02 : 0.04)
        let x = cx + (Double(col) - Double(inRow - 1) / 2) * sp
        return CGPoint(x: x, y: top + rf * 1.3 + Double(row) * rf * (wide ? 2.7 : 3.4) + (col == 1 ? rf * 0.3 : 0))
    }

    private func newRound() {
        kinds = Array(0..<6).shuffled(); colors = Self.hexes.shuffled(); count = Int.random(in: 5...6)
        floats = []; fill = 0; fullT = 0; tieT = -1; winT = -1; flyT = -1; spawnT = 0
        rs = N2.Spring(radius(0)); wob = N2.Spring(); wob.v = 6
    }

    // MARK: 흐름
    func tick(_ date: Date, _ size: CGSize) {
        let flip = W > 0 && (W > H) != (size.width > size.height)
        W = size.width; H = size.height
        if !ready {
            ready = true; newRound()
            if N2.demo == 2 || N2.demo == 3 {                            // (확인용) 2: 마지막 풍선만 남음, 3: 반쯤 모였고 곧 매듭
                let n = N2.demo == 2 ? count - 1 : 3
                for i in 0..<n { let s = slot(i); floats.append(Floaty(kind: kinds[i], hex: colors[i % colors.count], x: s.x, y: s.y, seed: Double(i) * 1.7, t: 5)) }
                fill = N2.demo == 2 ? 0.7 : 0.9; rs = N2.Spring(radius(fill))
            }
        }
        let dt = clock.step(date), T = clock.T
        sparks.tick(dt)
        guard dt > 0 else { roll(size, dt); return }
        idle += dt
        if N2.demo > 0, N2.demo < 90 { autoT += dt; grab = -1; tgt = 0.5 - 0.5 * cos(autoT * 4.4); idle = 0 }   // (확인용) 혼자 펌프질한다

        // 손잡이: 내릴 때는 풍선이 찰수록 묵직하게 따라오고, 올릴 때는 가볍다. 놓으면 스프링으로 튀어 오른다
        let old = h
        if grab != nil {
            let rate = tgt > h ? 10 - 5 * min(1, fill) : 26
            h += (tgt - h) * min(1, dt * rate); hv = 0
        } else {
            hv += (-h * 240 - hv * 15) * dt; h += hv * dt
            if h < 0 { if hv < -1.0 { S.wood(PENTA[2], 0.22); Haptic.buzz(3) }; h = 0; hv = -hv * 0.25 }
            h = min(h, 1)
        }
        let dh = h - old
        if grab != nil, dh > 0 {
            pending += dh * Self.perStroke; travel += dh
            if travel > 0.14 { travel = 0; Haptic.buzz(4 + min(1, fill) * 5) }
            if h > 0.985, !bottomed { bottomed = true; S.thock(); Haptic.buzz(9) }
        }
        if h < 0.8 { bottomed = false }
        if pending >= 0.04 || (pending > 0.004 && dh <= 0) {             // 공기 한 덩이가 호스로 들어간다
            let amt = pending; pending = 0
            bulges.append(Bulge(amt: amt)); if bulges.count > 24 { bulges.removeFirst() }
            if T - lastPuff > 0.09 { lastPuff = T; S.squish(clamp(0.3 + amt * 6, 0.3, 0.8)); S.cymbal(0.035) }
        }
        for i in bulges.indices { bulges[i].t += dt / 0.32 }
        for b in bulges where b.t >= 1 { arrive(b.amt, T) }
        bulges.removeAll { $0.t >= 1 }

        // 풍선
        rs.to = radius(fill); rs.step(dt, k: 210, d: 12); wob.step(dt, k: 300, d: 9)
        if canPump, fill >= 1 {
            fullT += dt
            if grab == nil || fullT > 0.8 { tieT = 0; S.tick(2); Haptic.buzz(6) }
        }
        if tieT >= 0 {
            let before = tieT; tieT += dt
            if before < 0.28, tieT >= 0.28 {                             // 매듭 → 모양 풍선으로
                Cheer.good(floats.count); sparks.burst(center.x, center.y, n: 10, speed: 190, colors: [Color(hex: hex), .white, .mustard])
            }
            if tieT > 0.8 {
                let i = floats.count
                floats.append(Floaty(kind: kinds[i % kinds.count], hex: hex, x: center.x, y: center.y, seed: Double.random(in: 0...6)))
                S.glass(PENTA[5], 0.35); DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) { S.glass(PENTA[8], 0.3) }
                tieT = -1; fill = 0; fullT = 0; rs = N2.Spring(0)
                if floats.count >= count { winT = 0 } else { spawnT = 0.7 }
            }
        }
        if spawnT > 0 { spawnT -= dt; if spawnT <= 0 { S.pop(); wob.v = 7; rs = N2.Spring(0) } }

        // 한 판 끝: 다발이 날아간다
        if winT >= 0 {
            winT += dt
            if winT > 1.3 {
                winT = -1; flyT = 0
                let c = slot(1); Cheer.win(&sparks, c.x, c.y + rf); sparks.hearts(c.x, c.y - rf)
            }
        }
        if flyT >= 0 { flyT += dt; if flyT > 2.6 { newRound() } }

        for i in floats.indices {
            floats[i].t += dt
            let s = slot(i), sd = floats[i].seed
            if flyT >= 0 {
                floats[i].vy -= (260 + Double(i) * 50) * dt
                floats[i].y += floats[i].vy * dt; floats[i].x += sin(T * 2 + sd) * 14 * dt
            } else {
                let tx = s.x + sin(T * 0.9 + sd) * rf * 0.1, ty = s.y + sin(T * 1.3 + sd * 2) * rf * 0.09
                if flip { floats[i].x = tx; floats[i].y = ty }           // 화면이 돌면 새 자리에 바로 두고 구르기만 보인다
                floats[i].x += (tx - floats[i].x) * min(1, dt * 1.7); floats[i].y += (ty - floats[i].y) * min(1, dt * 1.7)
            }
            floats[i].ox.step(dt, k: 70, d: 4); floats[i].oy.step(dt, k: 90, d: 5)
        }
        // 가만히 두면 손잡이가 혼자 살짝 들썩인다
        if grab == nil, idle > 3.5 { hintT += dt; if hintT > 2.4 { hintT = 0; hv = 2.6 } } else { hintT = 1.6 }
        roll(size, dt)
    }
    private func roll(_ size: CGSize, _ dt: Double) {
        let set = CGPoint(x: (px + nx) / 2, y: gy - st * 0.7)
        rolls.track(size, dt, [set] + floats.map { CGPoint(x: $0.x, y: $0.y) }, r: st * 0.8)
    }

    /// 공기 한 덩이가 풍선에 닿았다
    private func arrive(_ amt: Double, _ T: Double) {
        guard canPump else { sparks.add(6, noz.x, noz.y - 6, vx: Double.random(in: -20...20), vy: -70, life: 0.7, size: 0.8); return }
        fill += amt; rs.v += amt * rMax * 14; wob.v += amt * 20
        if T - lastNote > 0.1 { lastNote = T; S.glass(PENTA[min(9, Int(fill * 9))], 0.3) }
        if fill > 1.16 {                                                 // 너무 넣었다: 터지지 않고 삐익, 바람이 조금 샌다
            fill = 1.0; wob.v += 9; S.drop(900, 0.45); S.squish(0.5); Haptic.buzz(6)
            for s in [-1.0, 1.0] { for j in 0..<3 { sparks.add(6, noz.x + s * 8, noz.y - 4, vx: s * (60 + Double(j) * 30), vy: -20 - Double(j) * 14, life: 0.7, size: 0.8) } }
        }
    }

    // MARK: 그림
    private func hosePoint(_ t: Double) -> CGPoint {
        let a = CGPoint(x: px + st * 0.3, y: gy - st * 0.15), d = CGPoint(x: nx - st * 0.25, y: gy - st * 0.11), w = d.x - a.x
        let b = CGPoint(x: a.x + w * 0.4, y: gy + st * 0.02), c = CGPoint(x: d.x - w * 0.4, y: gy - st * 0.34), m = 1 - t
        let x = m * m * m * a.x + 3 * m * m * t * b.x + 3 * m * t * t * c.x + t * t * t * d.x
        let y = m * m * m * a.y + 3 * m * m * t * b.y + 3 * m * t * t * c.y + t * t * t * d.y
        return CGPoint(x: x, y: y)
    }

    /// 모양 풍선. (x, y)가 가운데, r이 크기. 돌려주는 값은 매듭(줄이 달리는 곳)의 높이(r 단위)
    @discardableResult
    static func shape(_ g0: GraphicsContext, _ kind: Int, _ x: Double, _ y: Double, r: Double, hex: UInt32, rot: Double = 0, T: Double = 0, seed: Double = 0) -> Double {
        var g = g0; g.translateBy(x: x, y: y); g.rotate(by: .radians(rot))
        let d = Pen(g: g, k: r), c = Color(hex: hex), dk = shade(hex, -0.14), lt = shade(hex, 0.45)
        let knots = [1.0, 0.66, 1.0, 0.86, 0.95, 0.78], kb = knots[kind % 6]
        d.p([(0, kb - 0.06), (0.15, kb + 0.17), (-0.15, kb + 0.17)], dk)
        let shut = N2.blink(T, seed) > 0.5
        func face(_ ex: Double, _ ey: Double, _ dx: Double, _ my: Double) {
            if shut { for s in [-1.0, 1.0] { d.l([(ex + s * dx - 0.08, ey), (ex + s * dx + 0.08, ey)], .ink, 0.045) } } else { d.eyes(ex, ey, dx, 0.085) }
            d.smile(ex, my, 0.13); d.blush(ex, my - 0.02, dx + 0.2)
        }
        switch kind % 6 {
        case 0:                                                          // 하트
            var p = Path(); p.move(to: CGPoint(x: 0, y: r))
            p.addCurve(to: CGPoint(x: -1.05 * r, y: -0.35 * r), control1: CGPoint(x: -0.6 * r, y: 0.55 * r), control2: CGPoint(x: -1.05 * r, y: 0.1 * r))
            p.addCurve(to: CGPoint(x: 0, y: -0.5 * r), control1: CGPoint(x: -1.05 * r, y: -0.9 * r), control2: CGPoint(x: -0.3 * r, y: -1.05 * r))
            p.addCurve(to: CGPoint(x: 1.05 * r, y: -0.35 * r), control1: CGPoint(x: 0.3 * r, y: -1.05 * r), control2: CGPoint(x: 1.05 * r, y: -0.9 * r))
            p.addCurve(to: CGPoint(x: 0, y: r), control1: CGPoint(x: 1.05 * r, y: 0.1 * r), control2: CGPoint(x: 0.6 * r, y: 0.55 * r))
            g.fill(p, with: .color(c)); face(0, -0.08, 0.3, 0.16)
        case 1:                                                          // 별
            var pts: [(Double, Double)] = []
            for i in 0..<10 { let a = Double(i) * .pi / 5 - .pi / 2, q = i % 2 == 0 ? 0.95 : 0.5; pts.append((cos(a) * q, sin(a) * q)) }
            let sp = d.path(pts)
            g.fill(sp, with: .color(c)); g.stroke(sp, with: .color(c), style: StrokeStyle(lineWidth: r * 0.24, lineJoin: .round))
            face(0, -0.02, 0.24, 0.2)
        case 2:                                                          // 꽃
            for i in 0..<6 { let a = Double(i) * TAU / 6 + .pi / 2; d.e(cos(a) * 0.6, sin(a) * 0.6, 0.42, 0.42, i % 2 == 0 ? c : dk) }
            d.e(0, 0, 0.46, 0.46, hex == 0xf5c93a ? .white : Color(hex: 0xfbe38a)); face(0, -0.08, 0.17, 0.1)
        case 3:                                                          // 강아지
            for s in [-1.0, 1.0] { d.e(s * 0.86, -0.08, 0.27, 0.56, dk, s * -0.22) }
            d.e(0, 0.03, 0.84, 0.8, c); d.e(0, 0.34, 0.42, 0.3, lt)
            face(0, -0.14, 0.34, 0.36); d.e(0, 0.2, 0.12, 0.085, .ink)
        case 4:                                                          // 토끼
            for s in [-1.0, 1.0] { let e = d.turned(s * 0.3, -0.3, s * 0.14); e.e(0, -0.42, 0.2, 0.5, c); e.e(0, -0.4, 0.09, 0.34, lt) }
            d.e(0, 0.3, 0.74, 0.66, c); face(0, 0.2, 0.28, 0.46); d.e(0, 0.37, 0.07, 0.05, lt)
        default:                                                         // 고래
            for s in [-1.0, 1.0] { d.e(0.98, -0.42 + s * 0.02, 0.3, 0.15, dk, 0.5 + s * 0.75) }
            d.e(0.72, -0.12, 0.34, 0.2, c, -0.6)
            d.e(-0.1, 0.1, 0.95, 0.68, c); d.e(-0.2, 0.44, 0.66, 0.3, lt)
            for s in [-1.0, 1.0] { d.l([(-0.2, -0.62), (-0.2 + s * 0.2, -0.86), (-0.2 + s * 0.36, -0.78)], lt, 0.07) }
            d.e(-0.52, 0.0, 0.085, 0.1, .ink); d.e(-0.545, -0.035, 0.03, 0.03, .white); d.smile(-0.6, 0.2, 0.12)
        }
        d.e(-0.42, -0.42, 0.17, 0.09, .white.opacity(0.55), -0.6)
        return kb + 0.17
    }

    private func floaty(_ ctx: GraphicsContext, _ i: Int, _ T: Double) {
        let f = floats[i], r = rf + (rMax * 0.8 - rf) * exp(-f.t * 2.2), x = f.x + f.ox.x, y = f.y + f.oy.x
        let rot = clamp(f.ox.x / r * 0.5, -0.5, 0.5) + sin(T * 1.1 + f.seed) * 0.05
        let kb = r * [1.17, 0.83, 1.17, 1.03, 1.12, 0.95][f.kind % 6], L = u * 0.22 * min(1, f.t * 1.5)
        let k0 = CGPoint(x: x - sin(rot) * kb, y: y + cos(rot) * kb)
        let end = CGPoint(x: f.x + sin(T * 1.4 + f.seed) * 5, y: k0.y + L)
        var s = Path(); s.move(to: k0)
        s.addQuadCurve(to: end, control: CGPoint(x: (k0.x + end.x) / 2 + sin(T * 1.1 + f.seed) * 9 - f.ox.v * 0.04, y: k0.y + L * 0.5))
        ctx.stroke(s, with: .color(Color(hex: 0x8a93a6)), style: StrokeStyle(lineWidth: 1.8, lineCap: .round))
        let sq = clamp(f.oy.x / r * 0.3, -0.15, 0.15)
        var g = ctx; g.translateBy(x: x, y: y); g.scaleBy(x: 1 + sq, y: 1 - sq)
        Self.shape(g, f.kind, 0, 0, r: r, hex: f.hex, rot: rot, T: T, seed: f.seed)
    }

    private func balloon(_ ctx: GraphicsContext, _ T: Double) {
        let n = noz
        if tieT >= 0.28 {                                                // 매듭이 지어지고 모양이 톡 나타난다
            let r = rMax * 0.8 * N2.back((tieT - 0.28) / 0.32)
            Self.shape(ctx, kinds[floats.count % kinds.count], center.x, center.y, r: max(1, r), hex: hex, T: T)
            return
        }
        let R = max(2, rs.x), limp = 1 - clamp(fill / 0.18, 0, 1), trem = max(0, fill - 0.72)
        var g = ctx
        g.translateBy(x: n.x + sin(T * 53) * trem * u * 0.012, y: n.y)
        g.rotate(by: .radians(limp * 1.15 + wob.x * 0.12 + sin(T * 1.7) * 0.03 * (1 - limp)))
        let pinch = tieT >= 0 ? sin(tieT / 0.28 * .pi) * 0.08 : 0
        let sx = 1 + wob.x * 0.1 + sin(T * 41) * trem * 0.035 - pinch, sy = 1 - wob.x * 0.1 + pinch
        let nk = R * 0.3, cy = -(nk + R * sy * 0.92), pale = clamp(fill, 0, 1.1) * 0.28
        let c = shade(hex, pale), lipC = shade(hex, -0.12)
        var neck = Path()
        neck.move(to: CGPoint(x: -R * 0.4 * sx, y: cy + R * 0.78 * sy)); neck.addLine(to: CGPoint(x: R * 0.4 * sx, y: cy + R * 0.78 * sy))
        neck.addLine(to: CGPoint(x: st * 0.05, y: 0)); neck.addLine(to: CGPoint(x: -st * 0.05, y: 0)); neck.closeSubpath()
        g.fill(neck, with: .color(c))
        g.fill(ellipsePath(0, cy, R * 0.9 * sx, R * sy), with: .color(c))
        g.fill(ellipsePath(R * 0.12 * sx, cy + R * 0.14 * sy, R * 0.66 * sx, R * 0.72 * sy), with: .color(.white.opacity(0.1 + pale * 0.25)))   // 얇아진 가운데
        g.fill(ellipsePath(-R * 0.4 * sx, cy - R * 0.44 * sy, R * 0.2, R * 0.11, -0.7), with: .color(.white.opacity(0.4 + fill * 0.3)))
        g.fill(ellipsePath(0, 0, st * 0.075, st * 0.032), with: .color(lipC))
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0, ready else { return }
        let T = clock.T
        Backdrops.plain(ctx, W, H, 0xfdebd2, floor: 0xf2cc9c, floorY: (gy - st * 0.2) / H)
        for i in floats.indices { floaty(rolls.on(ctx, i + 1), i, T) }
        let pc = rolls.on(ctx, 0)                                         // 펌프 · 호스 · 받침 · 풍선은 한 덩이로 구른다
        // 호스: 공기 덩이가 불룩 지나간다
        var hose = Path(); hose.move(to: hosePoint(0))
        for j in 1...20 { hose.addLine(to: hosePoint(Double(j) / 20)) }
        let hoseC = Color(hex: 0x6d7c96)
        pc.stroke(hose, with: .color(hoseC), style: StrokeStyle(lineWidth: st * 0.085, lineCap: .round, lineJoin: .round))
        for b in bulges {
            let p = hosePoint(N2.ease(b.t)), r = st * (0.062 + min(0.055, b.amt * 1.0)) * (0.7 + 0.3 * sin(b.t * .pi))
            pc.fill(ellipsePath(p.x, p.y, r * 1.35, r), with: .color(hoseC)); pc.fill(ellipsePath(p.x - r * 0.3, p.y - r * 0.4, r * 0.5, r * 0.22), with: .color(.white.opacity(0.35)))
        }
        // 풍선 받침
        N2.shadow(pc, nx, gy + 1, st * 0.36)
        let q = pc.pen(nx, gy, k: st)
        q.r(-0.27, -0.2, 0.54, 0.2, 0.06, .beech); q.r(-0.27, -0.2, 0.54, 0.04, 0.02, .white.opacity(0.3))
        q.r(-0.045, -0.42, 0.09, 0.24, 0.03, Color(hex: 0xc3ccd6)); q.r(-0.08, -0.455, 0.16, 0.06, 0.03, Color(hex: 0x9aa5b0))
        if onNozzle { balloon(pc, T) }
        // 펌프
        N2.shadow(pc, px, gy + 1, st * 0.6)
        let p = pc.pen(px, gy, k: st), hy = -1.47 - (1 - h), press = grab != nil ? 0.03 * clamp(tgt - h, 0, 1) : 0
        p.r(-0.5, -0.11, 1.0, 0.13, 0.05, Color(hex: 0xb9483a)); p.r(-0.5, -0.11, 1.0, 0.03, 0.015, .white.opacity(0.25))
        p.r(0.15, -0.21, 0.18, 0.11, 0.03, Color(hex: 0x9aa5b0))
        p.r(-0.035, hy, 0.07, -1.2 - hy, 0.02, Color(hex: 0xc3ccd6)); p.r(-0.035, hy, 0.025, -1.2 - hy, 0.01, .white.opacity(0.5))
        p.r(-0.19 - press, -1.25, 0.38 + press * 2, 1.17, 0.07, .sky); p.r(0.04, -1.25, 0.15 + press, 1.17, 0.07, Color(hex: 0x3f8fc8))
        p.r(-0.13 - press, -1.14, 0.05, 0.92, 0.025, .white.opacity(0.4))
        p.r(-0.23, -1.31, 0.46, 0.12, 0.05, Color(hex: 0x2f6fa8)); p.r(-0.23, -0.24, 0.46, 0.13, 0.05, Color(hex: 0x2f6fa8))
        if grab == nil, idle > 2.5 { N2.glow(pc, px, handleY, st * 0.62, T) }
        p.r(-0.36, hy - 0.08, 0.72, 0.16, 0.08, .mustard); p.r(-0.36, hy - 0.08, 0.72, 0.045, 0.02, .white.opacity(0.35))
        for s in [-1.0, 1.0] { p.r(s * 0.37 - 0.13, hy - 0.105, 0.26, 0.21, 0.1, .coral); p.r(s * 0.37 - 0.1, hy - 0.08, 0.2, 0.045, 0.02, .white.opacity(0.3)) }
        sparks.draw(ctx)
    }

    // MARK: 손
    private func setTarget(_ p: CGPoint) {
        tgt = absGrab ? 1 - (gy - st * 1.47 - Double(p.y)) / st : h0 + (Double(p.y) - y0) / st
        tgt = clamp(tgt, 0, 1)
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        idle = 0
        let x = Double(p.x), y = Double(p.y)
        switch phase {
        case .began:
            if flyT < 0 {                                                // 떠 있는 풍선을 톡 치면 통통 흔들린다
                for i in floats.indices.reversed() where hypot(x - floats[i].x, y - floats[i].y) < max(36, rf * 1.15) {
                    let dx = floats[i].x - x, dy = floats[i].y - y, d = max(1, hypot(dx, dy))
                    for j in floats.indices {
                        let near = hypot(floats[j].x - floats[i].x, floats[j].y - floats[i].y), kf = j == i ? 1.0 : (near < rf * 3 ? 0.35 : 0)
                        floats[j].ox.v += (dx / d * 260 + (j == i ? 0 : (floats[j].x - floats[i].x) * 1.2)) * kf; floats[j].oy.v += (dy / d * 200 - 120) * kf
                    }
                    S.boing(PENTA[(i + 3) % PENTA.count], 0.4); Haptic.buzz(5); sparks.add(0, x, y, vy: -90, life: 0.6, c: Color(hex: floats[i].hex), size: 0.7)
                    return
                }
            }
            let R = max(30, rs.x)
            if onNozzle, tieT < 0, abs(x - px) > st * 0.6, hypot(x - noz.x, y - (noz.y - R * 1.2)) < max(40, R * 1.1) {   // 부푸는 풍선을 만지면 말랑
                wob.v += 9; S.boing(PENTA[4], 0.35); Haptic.buzz(5); return
            }
            if grab == nil {                                             // 그 밖에는 어디를 잡아도 손잡이를 쥔다
                grab = id; absGrab = abs(x - px) < max(70, st * 0.8); y0 = y; h0 = h
                setTarget(p); S.tick(3); Haptic.buzz(5)
            }
        case .moved:
            if grab == id { setTarget(p) }
        case .ended:
            if grab == id { grab = nil; travel = 0 }
        }
    }
}

extension Play {
    static let pump = Play(id: "pump", name: "풍선 펌프", hint: "펌프를 꾹꾹 눌러 풍선을 불어요.", make: { PumpPlay() }) { g, t in
        let ph = t * 2.6, hh = 0.5 - 0.5 * cos(ph), big = 0.5 - 0.5 * cos(ph * 0.25)
        var hose = Path(); hose.move(to: CGPoint(x: 36, y: 84)); hose.addQuadCurve(to: CGPoint(x: 64, y: 84), control: CGPoint(x: 50, y: 92))
        g.stroke(hose, with: .color(Color(hex: 0x6d7c96)), style: StrokeStyle(lineWidth: 3, lineCap: .round))
        let q = g.pen(70, 88, k: 28)
        q.r(-0.27, -0.2, 0.54, 0.2, 0.06, .beech); q.r(-0.045, -0.42, 0.09, 0.24, 0.03, Color(hex: 0xc3ccd6))
        let R = 0.5 + big * 0.42, cy = -0.44 - 0.15 - R * 0.92
        q.p([(-R * 0.4, cy + R * 0.78), (R * 0.4, cy + R * 0.78), (0.05, -0.44), (-0.05, -0.44)], shade(0xe8604a, big * 0.25))
        q.e(0, cy, R * 0.9, R, shade(0xe8604a, big * 0.25)); q.e(-R * 0.36, cy - R * 0.4, R * 0.2, R * 0.11, .white.opacity(0.55), -0.7)
        let p = g.pen(28, 88, k: 28), hy = -1.47 - (1 - hh) * 0.75
        p.r(-0.5, -0.11, 1.0, 0.13, 0.05, Color(hex: 0xb9483a))
        p.r(-0.035, hy, 0.07, -1.2 - hy, 0.02, Color(hex: 0xc3ccd6))
        p.r(-0.19, -1.25, 0.38, 1.17, 0.07, .sky); p.r(0.04, -1.25, 0.15, 1.17, 0.07, Color(hex: 0x3f8fc8))
        p.r(-0.23, -1.31, 0.46, 0.12, 0.05, Color(hex: 0x2f6fa8)); p.r(-0.23, -0.24, 0.46, 0.13, 0.05, Color(hex: 0x2f6fa8))
        p.r(-0.36, hy - 0.08, 0.72, 0.16, 0.08, .mustard); for s in [-1.0, 1.0] { p.r(s * 0.37 - 0.13, hy - 0.105, 0.26, 0.21, 0.1, .coral) }
    }
}
