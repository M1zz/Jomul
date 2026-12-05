import SwiftUI

/// 6. 데굴 비탈길 — 가속도와 힘. 높은 데서 굴릴수록 빨라지고, 무거운 공일수록 나무토막을 멀리 민다.
/// 왼쪽 손잡이를 위아래로 끌면 비탈이 가팔라진다. 공을 비탈 어디에든 내려놓으면 거기서부터 구른다.
final class RampModel: ObservableObject, ToyModel {
    private struct Ball { let mat: Material; let rk: Double; let mass: Double; var x = 0.0, y = 0.0, rot = 0.0; var mark: Double? }

    private var balls = [Ball(mat: .cork, rk: 0.85, mass: 0.5), Ball(mat: .wood, rk: 1.0, mass: 1.6), Ball(mat: .iron, rk: 0.8, mass: 6)]
    private var active: Int?                 // 지금 길 위에 있는 공
    private var d = 0.0, v = 0.0             // 비탈 꼭대기부터 잰 거리, 빠르기
    private var rest = 0.0, rolled = 0.0
    private var held: [Int: Int] = [:]
    private var handleTouch: Int?
    private var hk = 0.5                     // 비탈 높이(0.12…1)
    private var xb = 0.0, vb = 0.0, blockHome = true
    private var W = 0.0, H = 0.0, u = 30.0
    private var lastDate: Date?
    private let G = 1700.0, blockMass = 4.0

    private var x0: Double { W * 0.07 }
    private var bx: Double { W * 0.4 }
    private var x1: Double { x0 + bx }
    private var floorY: Double { H * 0.8 }
    private var maxH: Double { min(bx * 0.95, H * 0.48) }
    private var h: Double { hk * maxH }
    private var ang: Double { atan2(h, bx) }
    private var Lr: Double { hypot(bx, h) }
    private var bw: Double { u * 1.4 }
    private var blockStart: Double { x1 + W * 0.1 }
    private var wall: Double { W - 8 }
    private func r(_ i: Int) -> Double { u * balls[i].rk }
    /// 공이 비탈과 바닥에 동시에 닿는 지점까지의 거리
    private func corner(_ r: Double) -> Double { Lr - r * tan(ang / 2) }
    private func center(_ d: Double, _ r: Double) -> (Double, Double) {
        let dc = corner(r)
        if d <= dc { return (x0 + cos(ang) * d + sin(ang) * r, floorY - h + sin(ang) * d - cos(ang) * r) }
        return (x1 + r * tan(ang / 2) + (d - dc), floorY - r)
    }
    private func tray(_ i: Int) -> (Double, Double) { (W * (0.58 + 0.14 * Double(i)), H * 0.17 - r(i)) }

    private func layout(_ size: CGSize) {
        let w = Double(size.width), hh = Double(size.height)
        guard w > 0, hh > 0, w != W || hh != H else { return }
        let first = W == 0, kx = first ? 1 : w / W
        W = w; H = hh; u = clamp(min(W, H) * 0.07, 22, 46)
        if first {
            xb = blockStart
            for i in balls.indices { (balls[i].x, balls[i].y) = tray(i) }
        } else {
            xb = clamp(xb * kx, blockStart, wall - bw); d *= kx
            for i in balls.indices { balls[i].mark = balls[i].mark.map { $0 * kx } }
        }
    }

    func tick(_ date: Date, _ size: CGSize) {
        layout(size)
        let dt = min(lastDate.map { date.timeIntervalSince($0) } ?? 1 / 60, 1 / 30)
        lastDate = date
        guard dt > 0, W > 0 else { return }

        if let i = active {
            let r = r(i), dc = corner(r), wasOnRamp = d < dc
            // 비탈에서는 기울기만큼 계속 빨라진다. 바닥에서는 조금씩 느려진다.
            if wasOnRamp { v += G * (sin(ang) - 0.03 * cos(ang)) * dt }
            else if v != 0 { let nv = v - (v > 0 ? 1.0 : -1.0) * 0.05 * G * dt; v = nv * v < 0 ? 0 : nv }
            let step = v * dt
            d += step; rolled += abs(step); balls[i].rot += step / r
            if d < 0 { d = 0; if v < 0 { v = 0 } }
            if wasOnRamp, d >= dc { v *= 0.9 + 0.1 * cos(ang) }
            if d >= dc, !blockHome {
                let x = x1 + r * tan(ang / 2) + (d - dc)
                if x + r >= xb, v > vb {
                    // 부딪힘: 무겁고 빠를수록 많이 밀어 준다. 가벼운 공은 도로 튕겨 나온다.
                    let m1 = balls[i].mass, m2 = blockMass, e = 0.25, rel = v - vb
                    let nv1 = (m1 * v + m2 * vb - m2 * e * rel) / (m1 + m2)
                    let nv2 = (m1 * v + m2 * vb + m1 * e * rel) / (m1 + m2)
                    let punch = m1 * rel
                    v = nv1; vb = nv2
                    d = dc + (xb - r - x1 - r * tan(ang / 2))
                    if rel > 40 {
                        S.knock(balls[i].mat, punch / 2200); S.knock(.wood, punch / 3000)
                        Haptic.buzz(punch > 1500 ? 12 : (punch > 400 ? 8 : 4))
                    }
                }
            }
            if rolled > .pi * r * 1.3 {
                rolled = 0
                if abs(v) > 70 { S.knock(balls[i].mat, clamp(abs(v) / 5000, 0.03, 0.16)) }
            }
            (balls[i].x, balls[i].y) = center(d, r)
            // 다 멈추면 나무토막이 간 자리에 표시를 남기고 공은 제자리로
            if abs(v) < 8, vb == 0, d >= dc { rest += dt } else { rest = 0 }
            if rest > 0.9 {
                if xb - blockStart > 3 { balls[i].mark = xb + bw / 2 }
                active = nil
            }
        }

        if blockHome {
            xb += (blockStart - xb) * min(1, dt * 10); vb = 0
            if abs(xb - blockStart) < 0.5 { xb = blockStart; blockHome = false }
        } else if vb > 0 {
            vb = max(0, vb - G * dt)       // 바닥에 쓸리며 멈춘다
            xb += vb * dt
            if xb + bw > wall {
                xb = wall - bw
                if vb > 80 { S.knock(.wood, vb / 800); Haptic.buzz(10) }
                vb = 0
            }
        }

        for i in balls.indices where i != active && !held.values.contains(i) {
            let t = tray(i), k = min(1, dt * 10)
            balls[i].x += (t.0 - balls[i].x) * k; balls[i].y += (t.1 - balls[i].y) * k
        }
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        let top = CGPoint(x: x0, y: floorY - h)
        // 눈금: 얼마나 멀리 밀었는지 견줄 수 있게
        var ticks = Path()
        var tx = blockStart
        while tx < wall { ticks.move(to: CGPoint(x: tx, y: floorY + 5)); ticks.addLine(to: CGPoint(x: tx, y: floorY + 13)); tx += u * 0.9 }
        ctx.stroke(ticks, with: .color(Color(hex: 0x6e4a2e, opacity: 0.45)), style: StrokeStyle(lineWidth: 2, lineCap: .round))
        for b in balls {
            guard let m = b.mark else { continue }
            var peg = Path(); peg.move(to: CGPoint(x: m, y: floorY + 4)); peg.addLine(to: CGPoint(x: m, y: floorY + 20))
            ctx.stroke(peg, with: .color(.walnut), style: StrokeStyle(lineWidth: 3, lineCap: .round))
            drawThing(ctx, b.mat, round: true, x: m, y: floorY + 25, half: 7)
        }
        // 기둥
        ctx.fill(Path(roundedRect: CGRect(x: x0 - 7, y: floorY - maxH - 26, width: 14, height: maxH + 26), cornerRadius: 6), with: .color(.walnut))
        // 비탈
        var wedge = Path()
        wedge.move(to: top); wedge.addLine(to: CGPoint(x: x1, y: floorY)); wedge.addLine(to: CGPoint(x: x0, y: floorY)); wedge.closeSubpath()
        ctx.fill(wedge, with: .color(Color(hex: 0xd1ab78)))
        var slope = Path(); slope.move(to: top); slope.addLine(to: CGPoint(x: x1, y: floorY))
        ctx.stroke(slope, with: .color(.maple), style: StrokeStyle(lineWidth: 7, lineCap: .round))
        // 공 놓는 선반
        let t0 = tray(0), t2 = tray(2), shelfY = H * 0.17
        ctx.fill(Path(roundedRect: CGRect(x: t0.0 - u * 1.3, y: shelfY, width: t2.0 - t0.0 + u * 2.6, height: 9), cornerRadius: 4.5), with: .color(.beech))
        // 나무토막
        drawThing(ctx, .wood, round: false, x: xb + bw / 2, y: floorY - bw / 2, half: bw / 2)
        ctx.fill(ellipsePath(xb + bw / 2, floorY - bw / 2, bw * 0.2, bw * 0.2), with: .color(.sage))
        // 공(칠한 점이 돌아서 구르는 게 보인다)
        for (i, b) in balls.enumerated() {
            let r = r(i)
            drawThing(ctx, b.mat, round: true, x: b.x, y: b.y, half: r, angle: b.rot)
            ctx.fill(ellipsePath(b.x + cos(b.rot) * r * 0.55, b.y + sin(b.rot) * r * 0.55, r * 0.15, r * 0.15), with: .color(.coral))
        }
        // 손잡이
        ctx.fill(ellipsePath(top.x, top.y + 3, 17, 17), with: .color(Color(hex: 0x8a3c2c)))
        ctx.fill(ellipsePath(top.x, top.y, 17, 17), with: .color(.coral))
        ctx.fill(ellipsePath(top.x - 5, top.y - 6, 6, 4, -0.5), with: .color(.white.opacity(0.4)))
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        let x = Double(p.x), y = Double(p.y)
        switch phase {
        case .began:
            if hypot(x - x0, y - (floorY - h)) < 36 { handleTouch = id; return }
            var hit: Int?
            for i in balls.indices where !held.values.contains(i) && hypot(x - balls[i].x, y - balls[i].y) < max(r(i) * 1.5, 30) { hit = i }
            guard let i = hit else { return }
            held[id] = i
            if active == i { active = nil }
            S.knock(balls[i].mat, 0.12); Haptic.buzz(balls[i].mass > 3 ? 10 : 4)
        case .moved:
            if handleTouch == id {
                let nk = clamp((floorY - y) / maxH, 0.12, 1)
                if Int(nk * 10) != Int(hk * 10) { S.tick(Int(nk * 10)); Haptic.buzz(4) }
                // 공이 비탈 위에 있으면 같은 자리 비율을 지킨다
                var frac: Double?
                if let i = active, d < corner(r(i)) { frac = d / corner(r(i)) }
                hk = nk
                if let i = active, let f = frac { d = f * corner(r(i)) }
            } else if let i = held[id] {
                balls[i].x = x; balls[i].y = y
            }
        case .ended:
            if handleTouch == id { handleTouch = nil; return }
            guard let i = held.removeValue(forKey: id) else { return }
            let r = r(i), dc = corner(r)
            if x >= x0 - r, x <= x1 {
                active = i; d = clamp((x - x0 - sin(ang) * r) / cos(ang), 0, dc); v = 0; rest = 0; rolled = 0
                if abs(xb - blockStart) > 0.5 { blockHome = true }
                S.knock(balls[i].mat, 0.25)
            } else if x > x1, x < xb - r {
                active = i; d = dc + max(0, x - x1 - r * tan(ang / 2)); v = 0; rest = 0
                S.knock(balls[i].mat, 0.25)
            }
        }
    }
}

struct RampToy: View {
    let model: RampModel

    var body: some View {
        ToyCanvas(model: model)
            .background(Backdrop(plank: 0.2))
            .accessibilityElement()
            .accessibilityLabel("데굴 비탈길. 공을 비탈에 올려 굴려 보세요.")
    }
}
