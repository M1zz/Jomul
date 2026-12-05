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

    private var form = OtForm.tall
    private var pal = QeFriend(.fox, tint: .sage, scarf: true), pal2 = QeFriend(.bunny)
    private var sparks = Sparks()
    private var T = 0.0, hitAge = 9.0, idle = 0.0, demoT = 0.0

    // 길 전체 너비: 아이패드에서도 손에 맞게 묶고 가운데에 놓는다
    private var span: Double { min(W * 0.94, 840) }
    private var x0: Double { (W - span) / 2 + 28 }
    private var bx: Double { span * 0.4 }
    private var x1: Double { x0 + bx }
    private var floorY: Double { form == .tall ? H * 0.7 : (form == .wide ? H * 0.78 : H * 0.66) }
    private var maxH: Double { min(bx * 0.95, H * 0.46, 330) }
    private var shelfY: Double { form == .tall ? H * 0.385 : (form == .wide ? H * 0.3 : floorY - 370) }
    private var rug: CGPoint { CGPoint(x: form == .wide ? x1 + (wall - x1) * 0.5 : W / 2, y: floorY + (H - floorY) * (form == .wide ? 0.5 : 0.56)) }
    private var palK: Double { form == .pad ? 46 : (form == .tall ? 32 : 28) }
    /// 친구 자리(발밑): 세로·아이패드는 길 앞 깔개 위, 가로 전화는 공 선반 끝
    private var palX: Double { form == .wide ? tray(2).0 + u * 2.7 : rug.x + (form == .pad ? 120 : 60) }
    private var palY: Double { form == .wide ? shelfY : rug.y + 8 }
    private var h: Double { hk * maxH }
    private var ang: Double { atan2(h, bx) }
    private var Lr: Double { hypot(bx, h) }
    private var bw: Double { u * 1.4 }
    private var blockStart: Double { x1 + span * 0.1 }
    private var wall: Double { (W + span) / 2 - 18 }
    private func r(_ i: Int) -> Double { u * balls[i].rk }
    /// 공이 비탈과 바닥에 동시에 닿는 지점까지의 거리
    private func corner(_ r: Double) -> Double { Lr - r * tan(ang / 2) }
    private func center(_ d: Double, _ r: Double) -> (Double, Double) {
        let dc = corner(r)
        if d <= dc { return (x0 + cos(ang) * d + sin(ang) * r, floorY - h + sin(ang) * d - cos(ang) * r) }
        return (x1 + r * tan(ang / 2) + (d - dc), floorY - r)
    }
    private func tray(_ i: Int) -> (Double, Double) { (x1 + (wall - x1) * 0.52 + (Double(i) - 1) * u * 2.5, shelfY - r(i)) }

    private func layout(_ size: CGSize) {
        let w = Double(size.width), hh = Double(size.height)
        guard w > 0, hh > 0, w != W || hh != H else { return }
        let first = W == 0, kx = first ? 1 : w / W
        W = w; H = hh; form = Ot.form(W, H); u = clamp(min(W, H) * 0.085, 26, 46)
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
        T += dt; hitAge += dt; idle += dt; pal.tick(dt); pal2.tick(dt); sparks.tick(dt)
        if Ot.demo > 0 {                                         // (확인용) 쇠구슬을 비탈 꼭대기에 놓는다
            let was = demoT; demoT += dt
            if was < 0.4, demoT >= 0.4 { hk = 0.9; active = 2; d = 0; v = 0; rest = 0; rolled = 0 }
        }
        if let i = active { pal.watch(balls[i].x, balls[i].y, from: palX, palY, k: palK); pal2.watch(balls[i].x, balls[i].y, from: rug.x - 120, palY, k: palK) }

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
                        hitAge = 0; pal.gasp(); pal2.gasp()
                        for k in 0..<Int(clamp(punch / 300, 3, 9)) { sparks.add(0, xb, floorY - bw * 0.5, vx: Double.random(in: -60...220), vy: -Double.random(in: 120...320), life: 0.7, c: [.mustard, .coral, .sky][k % 3], size: 0.8) }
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
                if xb - blockStart > 3 {
                    balls[i].mark = xb + bw / 2
                    S.glass(PENTA[clamp(Int((xb - blockStart) / max(1, wall - bw - blockStart) * 8), 0, 9)], 0.5)
                    if xb - blockStart > (wall - bw - blockStart) * 0.45 { pal.cheer(); pal2.cheer() }
                }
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
                if vb > 80 { S.knock(.wood, vb / 800); Haptic.buzz(10); hitAge = 0; sparks.burst(wall, floorY - bw * 0.5, n: 8, speed: 180) }
                vb = 0
            }
        }

        for i in balls.indices where i != active && !held.values.contains(i) {
            let t = tray(i), k = min(1, dt * 10)
            balls[i].x += (t.0 - balls[i].x) * k; balls[i].y += (t.1 - balls[i].y) * k
        }
    }

    // MARK: 그림

    private func room(_ ctx: GraphicsContext) {
        Qb.room(ctx, W, H, wall: 0xf6e3c3, floor: 0xe6c79a, floorY: floorY - 34, pattern: 2)
        let rugW = min(span * (form == .tall ? 0.8 : 0.62), 560.0)
        Qb.rug(ctx, rug.x, rug.y, rugW / 2, min((H - floorY) * 0.3, rugW * 0.17), Qb.sage)
        switch form {
        case .tall:
            Qb.window(ctx, CGRect(x: W * 0.1, y: H * 0.11, width: W * 0.36, height: H * 0.17), T: T, curtain: Qb.mustard)
            Qb.picture(ctx, CGRect(x: W * 0.62, y: H * 0.1, width: W * 0.24, height: W * 0.2), 4, T: T)
        case .wide:
            Qb.window(ctx, CGRect(x: W * 0.32, y: H * 0.08, width: W * 0.17, height: H * 0.34), T: T, curtain: Qb.mustard)
            Qb.picture(ctx, CGRect(x: W * 0.16, y: H * 0.1, width: 78, height: 64), 4, T: T)
        case .pad:
            Qb.window(ctx, CGRect(x: W * 0.5 - 170, y: H * 0.08, width: 340, height: 260), T: T, curtain: Qb.mustard)
            Qb.bunting(ctx, CGPoint(x: -20, y: H * 0.05), CGPoint(x: W + 20, y: H * 0.05), sag: 50, n: 15, size: 30, T: T)
            Qb.picture(ctx, CGRect(x: W * 0.1, y: H * 0.14, width: 150, height: 122), 4, T: T)
            Qb.picture(ctx, CGRect(x: W * 0.76, y: H * 0.12, width: 130, height: 150), 5, T: T)
            Qb.plant(ctx, W * 0.06, floorY - 6, k: 80, T: T)
            Qb.knick(ctx, 2, W * 0.92, floorY + 120, k: 64, T: T); Qb.knick(ctx, 3, W * 0.08, floorY + 170, k: 54, T: T); Qb.knick(ctx, 0, W * 0.9, floorY + 330, k: 76, T: T)
        }
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        room(ctx)
        let top = CGPoint(x: x0, y: floorY - h)
        // 친구들(길 뒤에 서서 구경한다)
        // 달리는 길: 칸칸이 색이 바뀌는 나무 길(얼마나 멀리 밀었는지 견줄 수 있다)
        let lane = CGRect(x: x0 - 26, y: floorY, width: wall - x0 + 34, height: 16)
        Qb.shadow(ctx, lane.midX, floorY + 18, lane.width * 0.5, o: 0.1, flat: 0.03)
        ctx.volume(lane) { l in
            Qb.box(l, lane, 8, Qb.beech)
            var tx = self.blockStart, n = 0
            while tx < self.wall - 4 {
                let w = min(self.u * 0.9, self.wall - 4 - tx)
                if n % 2 == 0 { l.fill(Path(roundedRect: CGRect(x: tx + 2, y: self.floorY + 4, width: w - 4, height: 7), cornerRadius: 3.5), with: .color(Qb.c([Qb.coral, Qb.mustard, Qb.sage, Qb.sky][(n / 2) % 4], 0.85))) }
                tx += self.u * 0.9; n += 1
            }
        }
        // 멈춤 벽
        let stop = CGRect(x: wall, y: floorY - u * 1.9, width: 14, height: u * 1.9 + 8)
        ctx.volume(stop) { l in Qb.box(l, stop, 6, Qb.oak, grain: true) }
        // 공이 밀어 놓은 자리에 꽂힌 깃발
        for b in balls {
            guard let m = b.mark else { continue }
            let fy = floorY + 2
            ctx.fill(Path(roundedRect: CGRect(x: m - 2.5, y: fy - 44, width: 5, height: 46), cornerRadius: 2.5), with: .color(Qb.c(Qb.walnut)))
            var flag = Path()
            flag.move(to: CGPoint(x: m + 2, y: fy - 44)); flag.addLine(to: CGPoint(x: m + 26 + sin(T * 3 + m) * 2, y: fy - 35)); flag.addLine(to: CGPoint(x: m + 2, y: fy - 25)); flag.closeSubpath()
            ctx.fill(flag, with: .color(b.mat == .cork ? Color(hex: 0xd6b384) : (b.mat == .wood ? Color.mustard : Color(hex: 0x566074))))
        }
        // 기둥(높이 눈금)
        let pole = CGRect(x: x0 - 9, y: floorY - maxH - 30, width: 18, height: maxH + 34)
        ctx.volume(pole) { l in
            Qb.box(l, pole, 9, Qb.oak)
            for k in 1...4 { l.fill(ellipsePath(self.x0, self.floorY - self.maxH * Double(k) / 4.4, 3.5, 3.5), with: .color(Qb.dark(Qb.oak, 0.5).opacity(0.5))) }
        }
        // 비탈
        var wedge = Path()
        wedge.move(to: top); wedge.addLine(to: CGPoint(x: x1, y: floorY)); wedge.addLine(to: CGPoint(x: x0, y: floorY)); wedge.closeSubpath()
        ctx.volume(wedge.boundingRect) { l in
            l.fill(wedge, with: .linearGradient(Gradient(colors: [Qb.c(0xf3dfbd), Qb.c(0xd9b582)]), startPoint: CGPoint(x: self.x0, y: self.floorY - self.h), endPoint: CGPoint(x: self.x0, y: self.floorY)))
            var c = l; c.clip(to: wedge)
            for k in 1...3 {                                     // 비탈을 받친 버팀목
                let fx = self.x0 + self.bx * Double(k) / 4.2
                c.fill(Path(CGRect(x: fx - 4, y: self.floorY - self.maxH, width: 8, height: self.maxH)), with: .color(Qb.dark(0xd9b582, 0.3).opacity(0.3)))
            }
        }
        var slope = Path(); slope.move(to: top); slope.addLine(to: CGPoint(x: x1, y: floorY))
        ctx.stroke(slope.offsetBy(dx: 0, dy: 3), with: .color(Qb.dark(Qb.beech, 0.3)), style: StrokeStyle(lineWidth: 10, lineCap: .round))
        ctx.stroke(slope, with: .color(Qb.c(0xfbeed2)), style: StrokeStyle(lineWidth: 10, lineCap: .round))
        // 공 놓는 선반
        let t0 = tray(0), t2 = tray(2)
        let sx0 = t0.0 - u * 1.6, sx1 = form == .wide ? palX + palK * 1.5 : t2.0 + u * 1.6
        Qb.shelf(ctx, x: (sx0 + sx1) / 2, y: shelfY, w: sx1 - sx0, th: 12)
        pal.draw(ctx, palX, palY, k: palK, shadow: form != .wide)
        if form == .pad { pal2.draw(ctx, rug.x - 120, palY, k: palK * 0.92) }
        // 나무토막
        let sq = Qe.squash(hitAge, amp: 0.12)
        var bg = ctx
        bg.translateBy(x: xb + bw / 2, y: floorY); bg.scaleBy(x: 1 - sq, y: 1 + sq)
        Ot.thing(bg, .wood, round: false, x: 0, y: -bw / 2, half: bw / 2)
        let face = bg.pen(0, -bw / 2, k: bw / 2)                // 토막의 얼굴: 부딪히면 놀란다
        if hitAge < 0.5 { for s in [-1.0, 1.0] { face.e(s * 0.32, -0.08, 0.13, 0.15, .ink) }; face.e(0, 0.3, 0.12, 0.14, .ink) }
        else { face.eyes(0, -0.08, 0.32, 0.1); face.smile(0, 0.2, 0.16) }
        face.blush(0, 0.14, 0.56)
        // 공(칠한 점이 돌아서 구르는 게 보인다)
        for (i, b) in balls.enumerated() {
            let r = r(i), up = held.values.contains(i)
            if !up, b.y > floorY - r * 2.5 { Qb.shadow(ctx, b.x, floorY + 3, r * 0.9, o: 0.1) }
            Ot.thing(ctx, b.mat, round: true, x: b.x, y: b.y - (up ? 8 : 0), half: r * (up ? 1.1 : 1), angle: b.rot)
            if b.mat != .iron { ctx.fill(ellipsePath(b.x + cos(b.rot) * r * 0.55, b.y - (up ? 8 : 0) + sin(b.rot) * r * 0.55, r * 0.16, r * 0.16), with: .color(.coral)) }
        }
        // 손잡이: 가만히 두면 은은히 빛나서 여기를 잡으라고 알려 준다
        if handleTouch == nil, idle > 5 { Qe.glow(ctx, top.x, top.y, 38, .white, t: T, o: 0.7) }
        let kr = handleTouch == nil ? 19.0 : 22.0
        ctx.volume(CGRect(x: top.x - kr, y: top.y - kr, width: kr * 2, height: kr * 2)) { l in Qb.ball(l, top.x, top.y, kr, Qb.coral) }
        for s in [-1.0, 1.0] {
            var tri = Path()
            tri.move(to: CGPoint(x: top.x - 6, y: top.y + s * 4)); tri.addLine(to: CGPoint(x: top.x + 6, y: top.y + s * 4)); tri.addLine(to: CGPoint(x: top.x, y: top.y + s * 11)); tri.closeSubpath()
            ctx.fill(tri, with: .color(.white.opacity(0.85)))
        }
        sparks.draw(ctx)
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        let x = Double(p.x), y = Double(p.y)
        idle = 0
        if active == nil { pal.watch(x, y, from: palX, palY, k: palK) }
        switch phase {
        case .began:
            if hypot(x - x0, y - (floorY - h)) < 40 { handleTouch = id; S.tick(2); Haptic.buzz(4); return }
            var hit: Int?
            for i in balls.indices where !held.values.contains(i) && hypot(x - balls[i].x, y - balls[i].y) < max(r(i) * 1.5, 30) { hit = i }
            guard let i = hit else {
                // 친구나 나무토막을 누르면 대답한다
                if hypot(x - palX, y - (palY - palK * 1.2)) < palK * 1.7 { pal.cheer(); S.boing(PENTA[5], 0.4); Haptic.buzz(5) }
                else if abs(x - (xb + bw / 2)) < bw, abs(y - (floorY - bw / 2)) < bw { hitAge = 0; S.knock(.wood, 0.3); Haptic.buzz(5) }
                return
            }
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
            .background(Color(hex: 0xf6e3c3))
            .accessibilityElement()
            .accessibilityLabel("데굴 비탈길. 공을 비탈에 올려 굴려 보세요.")
    }
}
