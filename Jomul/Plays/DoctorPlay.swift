import SwiftUI

/// 병원 놀이 — 진료실 침대에 앉은 인형 환자. 쟁반의 도구를 집어(누른 채 끌어도 되고, 톡 눌러 골라도 된다) 환자에게 가져간다.
/// 청진기를 가슴에 대고 있으면 심장이 쿵쿵(심장에 가까울수록 빠르게), 체온계는 대고 있으면 빨간 기둥이 오르고 딩,
/// 반창고는 아야 한 곳마다 톡, 다 하면 막대사탕을 건넨다. 시무룩하던 얼굴이 조금씩 웃고, 손가락을 눈으로 좇는다.
final class DoctorPlay: ToyModel {
    private var clock = Clock(), sparks = Sparks(), nurse = QeFriend(.bunny), gaze = QbGaze()
    private var W = 0.0, H = 0.0
    private var u: Double { Qe.unit(W, H) }
    private var kind = 0, fur: UInt32 = 0xd9a066, started = false
    private var tool: Int?, finger: (id: Int, x: Double, y: Double)?
    private var done = [false, false, false, false]
    private var beats = 0, beatT = 0.0, pulse = 9.0, temp = 0.0, tickT = 0.0
    private var ouch: [(x: Double, y: Double, fixed: Bool, t: Double)] = []
    private var wobble = 9.0, pick = 9.0, pickI = 0, winT = -1.0, roundT = 0.0, joy = 9.0, heartT = 0.0

    private var wide: Bool { Qg.wide(W, H) }
    private var pad: Bool { Qe.pad(W, H) }
    private var side: Bool { wide && !pad }                    // 가로 폰: 도구가 오른쪽에 2×2로 놓인다
    private var k: Double { min(W * (wide ? 0.105 : 0.2), H * (wide ? 0.19 : 0.15), 112) }   // 환자 크기(키는 2.8k쯤)
    private var px: Double { side ? W * 0.36 : W / 2 }
    private var py: Double { H * (side ? 0.71 : (pad ? 0.55 : 0.58)) }
    private var floorY: Double { py + k * 0.25 }
    private var trayY: Double { H * (pad ? 0.84 : 0.875) }
    private var ts: Double { clamp(u * 0.1, 34, 52) }          // 도구 반 크기
    private func toolP(_ i: Int) -> (x: Double, y: Double) {
        if side { let d = ts * 1.4; return (W * 0.79 + (i % 2 == 0 ? -d : d), H * 0.53 + (i < 2 ? -d : d)) }
        return (W / 2 + (Double(i) - 1.5) * min(W * 0.235, ts * 3.1), trayY)
    }
    private var mood: Double { Double(done.filter { $0 }.count) / 4 }
    private var ready: Bool { done[0] && done[1] && done[2] }
    private func onPatient(_ x: Double, _ y: Double) -> Bool { abs(x - px) < k * 1.2 && y > py - k * 2.9 && y < py + k * 0.35 }
    /// 손에 든 도구가 있는 자리(손가락보다 조금 위)
    private func tip(_ f: (id: Int, x: Double, y: Double)) -> (x: Double, y: Double) { (f.x, f.y - ts * 0.95) }
    private var chest: (x: Double, y: Double) { (px - 0.18 * k, py - 0.98 * k) }

    private func newRound() {
        kind = Int.random(in: 0..<3)
        fur = [UInt32(0xd9a066), 0xf1e2cc, 0xeaa9b4, 0xb9c6dc, 0xf2b05e].randomElement() ?? 0xd9a066
        done = [false, false, false, false]; beats = 0; temp = 0; tool = nil; winT = -1; roundT = 0
        let spots: [(Double, Double)] = [(-0.86, -0.95), (0.5, -0.22), (0.3, -2.42), (0.86, -0.9), (-0.48, -0.22)]
        ouch = spots.shuffled().prefix(Int.random(in: 2...3)).map { (x: $0.0, y: $0.1, fixed: false, t: 9.0) }
    }

    private func finish(_ i: Int) {
        done[i] = true; Cheer.good(i); joy = 0; nurse.cheer()
        sparks.burst(px, py - k * 1.9, n: 8, speed: 170)
        if ready { pick = 0; pickI = 3; S.glass(PENTA[7], 0.5) }       // 사탕이 반짝: 이제 줄 수 있어요
    }

    func tick(_ date: Date, _ size: CGSize) {
        W = Double(size.width); H = Double(size.height)
        if !started {
            started = true; newRound()
            if Qe.demo == 1 { done[0] = true; tool = 1; temp = 0.55; finger = (-9, px + 0.2 * k, py - 0.65 * k); ouch[0].fixed = true }   // (확인용) 체온 재는 중
            if Qe.demo == 2 { done = [true, true, true, true]; for i in ouch.indices { ouch[i].fixed = true }; winT = 0.2; joy = 0 }  // (확인용) 다 나았다
        }
        let dt = clock.step(date); sparks.tick(dt); nurse.tick(dt); gaze.tick(dt)
        pulse += dt; wobble += dt; pick += dt; roundT += dt; joy += dt
        for i in ouch.indices { ouch[i].t += dt }
        if let f = finger { gaze.at(CGPoint(x: f.x, y: f.y - ts), from: CGPoint(x: px, y: py - k * 2), reach: k * 3) }
        if winT >= 0 {
            winT += dt; heartT += dt
            if heartT > 0.28, winT < 2.2 { heartT = 0; sparks.add(1, px + Double.random(in: -1.4...1.4) * k, py - k * Double.random(in: 1...2.6), vy: -70, life: 1.3, c: [.coral, Color(hex: 0xf29cb8)][Int.random(in: 0...1)], size: 0.9) }
            if winT > 2.8, Qe.demo != 2 { newRound() }
        }
        guard let f = finger, let tl = tool, onPatient(tip(f).x, tip(f).y) || onPatient(f.x, f.y) else { beatT = 9; return }
        if tl == 0 {
            // 심장에 가까울수록 빨리 뛴다
            let d = hypot(tip(f).x - chest.x, tip(f).y - chest.y) / k
            beatT += dt
            if beatT > 0.32 + min(1, d / 1.4) * 0.6 {
                beatT = 0; pulse = 0; beats += 1
                S.drum(72, 0.8); Haptic.buzz(9)
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.13) { S.drum(58, 0.45) }
                if beats >= 6, !done[0] { finish(0) }
            }
        } else if tl == 1, !done[1] {
            temp = min(1, temp + dt / 2.4); tickT += dt
            if tickT > 0.28 { tickT = 0; S.tick(Int(temp * 6)) }
            if temp >= 1 { S.bell(1568, 0.8); finish(1) }
        }
    }

    // MARK: 그리기

    private func bandage(_ ctx: GraphicsContext, _ x: Double, _ y: Double, _ s: Double, rot: Double = -0.5) {
        let q = ctx.pen(x, y, k: s).turned(0, 0, rot)
        Qe.solid(q.g, Path(roundedRect: CGRect(x: -0.9 * s, y: -0.32 * s, width: 1.8 * s, height: 0.64 * s), cornerRadius: 0.32 * s), Color(hex: 0xf2c493), under: s * 0.08, shade: 0.14)
        q.r(-0.3, -0.26, 0.6, 0.52, 0.1, Color(hex: 0xfdeeda))
        for sg in [-1.0, 1.0] { for yy in [-0.11, 0.11] { q.e(sg * 0.6, yy, 0.045, 0.045, Color(hex: 0xcf9a62)) } }
        q.r(-0.7, -0.26, 1.4, 0.08, 0.04, .white.opacity(0.3))
    }

    /// 도구: 0 청진기, 1 체온계, 2 반창고, 3 막대사탕. (x, y)가 가운데, s가 반 크기
    private func drawTool(_ ctx: GraphicsContext, _ i: Int, _ x: Double, _ y: Double, _ s: Double) {
        let d = ctx.pen(x, y, k: s)
        switch i {
        case 0:
            let tube = Color(hex: 0x56688c)
            var p = Path()
            p.move(to: CGPoint(x: -0.52 * s, y: -0.82 * s))
            p.addCurve(to: CGPoint(x: 0.52 * s, y: -0.82 * s), control1: CGPoint(x: -0.5 * s, y: 0.4 * s), control2: CGPoint(x: 0.5 * s, y: 0.4 * s))
            d.g.stroke(p, with: .color(tube), style: StrokeStyle(lineWidth: 0.17 * s, lineCap: .round))
            d.l([(0, 0.08), (0, 0.42)], tube, 0.17)
            for sg in [-1.0, 1.0] { d.e(sg * 0.52, -0.86, 0.15, 0.15, .coral); d.e(sg * 0.52 - 0.04, -0.9, 0.05, 0.05, .white.opacity(0.5)) }
            let b = pulse < 0.25 ? 1 + sin(pulse / 0.25 * .pi) * 0.14 : 1.0
            d.e(0, 0.58, 0.42 * b, 0.42 * b, Color(hex: 0x8d98a8)); d.e(0, 0.55, 0.4 * b, 0.4 * b, Color(hex: 0xc3ccd6)); d.e(0, 0.55, 0.27 * b, 0.27 * b, Color(hex: 0xf4f7fa))
            d.e(-0.1, 0.46, 0.1, 0.06, .white, -0.5)
        case 1:
            var body = Path(roundedRect: CGRect(x: -0.24 * s, y: -0.98 * s, width: 0.48 * s, height: 1.66 * s), cornerRadius: 0.24 * s)
            body.addEllipse(in: CGRect(x: -0.37 * s, y: 0.26 * s, width: 0.74 * s, height: 0.74 * s))
            Qe.solid(d.g, body, Color(hex: 0xfdfdfb), under: s * 0.07, shade: 0.14)
            d.r(-0.09, -0.8, 0.18, 1.4, 0.09, Color(hex: 0xe3e9ee))
            let h = 0.12 + 1.2 * temp
            d.r(-0.09, 0.56 - h, 0.18, h, 0.09, .coral); d.e(0, 0.63, 0.26, 0.26, .coral); d.e(-0.08, 0.56, 0.08, 0.06, .white.opacity(0.6), -0.5)
            for j in 0..<4 { d.r(0.11, -0.66 + Double(j) * 0.28, 0.1, 0.05, 0.02, Color(hex: 0x8a93a8, opacity: 0.6)) }
        case 2: bandage(ctx, x, y, s * 0.95)
        default:
            d.l([(0, 0.2), (0, 0.98)], Color(hex: 0xfdfdfb), 0.15); d.l([(0.05, 0.3), (0.05, 0.98)], .black.opacity(0.08), 0.05)
            Qe.solid(d.g, ellipsePath(0, -0.24 * s, 0.64 * s, 0.64 * s), .coral, under: s * 0.08)
            var sw = Path()
            for j in 0...40 { let a = Double(j) / 40 * TAU * 2.1 + clock.T * 0.6, r = 0.52 * s * Double(j) / 40; let q = CGPoint(x: cos(a) * r, y: -0.24 * s + sin(a) * r); if j == 0 { sw.move(to: q) } else { sw.addLine(to: q) } }
            d.g.stroke(sw, with: .color(Color(hex: 0xfdf3e2)), style: StrokeStyle(lineWidth: 0.13 * s, lineCap: .round, lineJoin: .round))
            d.e(-0.26, -0.5, 0.15, 0.08, .white.opacity(0.7), -0.6)
        }
    }

    private func drawPatient(_ g: GraphicsContext) {
        let d = Pen(g: g, k: k), F = Color(hex: fur), D = Qb.dark(fur, 0.16), N = Color(hex: 0xfdf3e0), T = clock.T
        let happy = done[3], cheer = winT >= 0
        for s in [-1.0, 1.0] { d.e(s * 0.46, -0.16, 0.36, 0.26, D); d.e(s * 0.5, -0.13, 0.2, 0.14, N) }           // 앞으로 뻗은 다리
        for s in [-1.0, 1.0] {                                                                                     // 팔
            let up = cheer ? 2.3 + sin(winT * 9 + s) * 0.2 : (happy && s > 0 ? 1.5 : 0)
            let a = d.turned(s * 0.6, -1.25, -s * (0.34 + up))
            a.e(0, 0.36, 0.2, 0.46, D); a.e(0, 0.74, 0.19, 0.17, F)
        }
        Qe.solid(g, ellipsePath(0, -0.8 * k, 0.7 * k * (1 + sin(T * 1.8) * 0.012), 0.76 * k), F, under: k * 0.07, shade: 0.12)
        d.e(0, -0.7, 0.44, 0.48, N)
        let hx = gaze.x * 0.05, hy = gaze.y * 0.03
        let h = Pen(g: d.turned(hx, hy, gaze.x * 0.04 + (cheer ? sin(winT * 9) * 0.05 : 0)).g, k: k)
        for s in [-1.0, 1.0] {
            switch kind {
            case 0: h.e(s * 0.56, -2.48, 0.25, 0.25, F); h.e(s * 0.56, -2.48, 0.13, 0.13, N)
            case 1: h.e(s * 0.32, -2.92, 0.17, 0.5, F, s * 0.14); h.e(s * 0.32, -2.9, 0.08, 0.34, Color(hex: 0xf3b8c2), s * 0.14)
            default: h.p([(s * 0.7, -2.2), (s * 0.6, -2.84), (s * 0.14, -2.5)], F); h.p([(s * 0.6, -2.3), (s * 0.56, -2.66), (s * 0.3, -2.46)], Color(hex: 0xf3b8c2))
            }
        }
        Qe.solid(h.g, ellipsePath(0, -1.95 * k, 0.76 * k, 0.66 * k), F, under: k * 0.06, shade: 0.1)
        h.e(-0.34, -2.34, 0.22, 0.1, .white.opacity(0.2), -0.4)
        h.e(0, -1.76, 0.32, 0.24, N); h.e(0, -1.87, 0.1, 0.07, Color(hex: 0x4a3a2e)); h.e(-0.03, -1.89, 0.03, 0.02, .white.opacity(0.6))
        let ex = 0.3, ey = -2.06, blink = T.truncatingRemainder(dividingBy: 3.7) < 0.12
        if happy { for s in [-1.0, 1.0] { h.l([(s * ex - 0.1, ey + 0.03), (s * ex, ey - 0.07), (s * ex + 0.1, ey + 0.03)], .ink, 0.055) } }
        else if blink { for s in [-1.0, 1.0] { h.l([(s * ex - 0.1, ey), (s * ex + 0.1, ey)], .ink, 0.05) } }
        else {
            for s in [-1.0, 1.0] {
                h.e(s * ex + gaze.x * 0.035, ey + gaze.y * 0.03, 0.1, 0.115, .ink)
                h.e(s * ex - 0.03 + gaze.x * 0.05, ey - 0.04 + gaze.y * 0.04, 0.038, 0.038, .white)
            }
            let sad = 1 - mood * 1.4                                                                               // 아플수록 처진 눈썹
            if sad > 0 { for s in [-1.0, 1.0] { h.l([(s * 0.44, ey - 0.17), (s * 0.2, ey - 0.17 - 0.1 * sad)], Color.ink.opacity(0.75), 0.045) } }
            if mood < 0.3 { let f = (T * 0.5).truncatingRemainder(dividingBy: 1); h.e(-ex - 0.14, ey + 0.16 + f * 0.2, 0.05, 0.07, Color(hex: 0x8ecbe8, opacity: 1 - f)) }   // 눈물 한 방울
        }
        h.blush(0, -1.84, 0.5)
        var m = Path()                                                                                             // 입: 시무룩 → 방긋
        m.move(to: CGPoint(x: -0.12 * k, y: -1.66 * k))
        m.addQuadCurve(to: CGPoint(x: 0.12 * k, y: -1.66 * k), control: CGPoint(x: 0, y: (-1.66 - 0.1 + 0.3 * mood) * k))
        h.g.stroke(m, with: .color(.ink), style: StrokeStyle(lineWidth: 0.05 * k, lineCap: .round))
        if tool == 1, let f = finger, onPatient(tip(f).x, tip(f).y), !done[1] { for s in [-1.0, 1.0] { h.e(s * 0.5, -1.84, 0.16, 0.1, Color.coral.opacity(0.25 + temp * 0.3)) } }
        for o in ouch {
            if o.fixed { bandage(g, o.x * k, o.y * k, k * 0.24 * (o.t < 0.4 ? Qg.pop(o.t, 0.4) : 1), rot: -0.5 + o.x) }
            else {
                let q = 1 + sin(T * 5 + o.x * 9) * 0.12
                d.e(o.x, o.y, 0.19 * q, 0.15 * q, Color.coral.opacity(0.55)); d.e(o.x, o.y, 0.1 * q, 0.08 * q, Color.coral.opacity(0.8))
                for j in [-1.0, 1.0] { d.l([(o.x + j * 0.24, o.y - 0.2), (o.x + j * 0.32, o.y - 0.3)], .coral, 0.04) }
            }
        }
        if happy {                                                                                                  // 손에 쥔 사탕
            let up = cheer ? 2.3 + sin(winT * 9 + 1) * 0.2 : 1.5, a = 0.34 + up
            drawTool(g, 3, (0.6 + sin(a) * 0.8) * k, (-1.25 + cos(a) * 0.8) * k - k * 0.3, k * 0.36)
        }
    }

    private func drawRoom(_ ctx: GraphicsContext) {
        let T = clock.T, fy = floorY
        Qe.room(ctx, W, H, floorY: fy, wall: 0xdcefe8, floor: 0xead9bb, plank: clamp(u * 0.16, 52, 80))
        Qe.wallpaper(ctx, W, -BLEED, fy - 14, kind: 0, c: .white, o: 0.4, step: clamp(u * 0.15, 50, 70))
        let wh = side ? H * 0.34 : min(H * 0.17, 250), ww = side ? W * 0.15 : min(W * 0.34, 300)
        let wx = side ? W * 0.045 : (pad ? W * 0.1 : W * 0.07), wy = side ? H * 0.16 : H * (pad ? 0.13 : 0.125)
        Qe.window(ctx, CGRect(x: wx, y: wy, width: ww, height: wh), t: T, curtain: Color(hex: 0x9ed3c6))
        // 벽의 초록 십자 간판
        let cx = side ? W * 0.79 : W * (pad ? 0.8 : 0.79), cy = side ? H * 0.17 : H * (pad ? 0.2 : 0.2), cr = clamp(u * 0.075, 26, 44)
        ctx.volume(Qe.box(cx, cy, cr * 2.4, cr * 2.4)) { l in
            Qe.solid(l, ellipsePath(cx, cy, cr, cr), Color(hex: 0xfdfdfb), under: 4, shade: 0.1)
            let c = l.pen(cx, cy, k: cr); c.r(-0.2, -0.58, 0.4, 1.16, 0.1, .sage); c.r(-0.58, -0.2, 1.16, 0.4, 0.1, .sage)
            c.e(0, -0.4, 0.08, 0.04, .white.opacity(0.4))
        }
        if pad {
            let sy = H * 0.3
            Qe.shelf(ctx, W * 0.8, sy, 220)
            Qb.knick(ctx, 1, W * 0.8 - 58, sy, k: 48, T: T); Qb.knick(ctx, 5, W * 0.8 + 52, sy, k: 62, T: T)
            Qe.picture(ctx, CGRect(x: W * 0.46 - 60, y: H * 0.13, width: 120, height: 120), .rainbow, t: T)
            Qe.plant(ctx, W * 0.1, fy + 70, 46, t: T, pot: Color(hex: 0x9ed3c6))
        }
        Qe.rug(ctx, px, fy + (trayY - fy) * (side ? 0.6 : 0.5), min(k * 2.7, W * 0.42), clamp((trayY - fy) * 0.16, 16, 54), Color(hex: 0xa9dccf))
    }

    private func drawBed(_ ctx: GraphicsContext) {
        ctx.fill(ellipsePath(px, py + k * 0.78, k * 2.35, k * 0.13), with: .color(.black.opacity(0.1)))
        ctx.volume(CGRect(x: px - k * 2.4, y: py - k * 1.6, width: k * 4.8, height: k * 2.4)) { l in
            let b = l.pen(px, py, k: k)
            for x in [-2.2, 2.2] { b.r(x - 0.12, 0.3, 0.24, 0.48, 0.08, Color(hex: 0xb58a58)) }
            Qe.wood(l, CGRect(x: px - k * 2.42, y: py - k * 1.5, width: k * 0.42, height: k * 2.0), radius: k * 0.18, .beech, under: 5)
            Qe.wood(l, CGRect(x: px + k * 2.0, y: py - k * 0.62, width: k * 0.4, height: k * 1.12), radius: k * 0.16, .beech, under: 5)
            Qg.heart(l, px - k * 2.21, py - k * 1.1, k * 0.1, Color(hex: 0xc99a62))
            Qe.solid(l, Path(roundedRect: CGRect(x: px - k * 2.05, y: py - k * 0.14, width: k * 4.1, height: k * 0.6), cornerRadius: k * 0.2), Color(hex: 0xfdfdfb), under: k * 0.08, shade: 0.1)
            Qe.solid(l, ellipsePath(px - k * 1.38, py - k * 0.3, k * 0.6, k * 0.27), Color(hex: 0xfdf3e0), under: k * 0.07, shade: 0.1)
            Qe.solid(l, Path(roundedRect: CGRect(x: px - k * 0.75, y: py + k * 0.08, width: k * 2.8, height: k * 0.46), cornerRadius: k * 0.14), Color(hex: 0x8ecbe8), under: k * 0.08, shade: 0.14)
            b.r(-0.75, 0.08, 2.8, 0.12, 0.06, Color(hex: 0xd3ecf5))
            for j in 0..<5 { b.e(-0.4 + Double(j) * 0.55, 0.34, 0.05, 0.05, .white.opacity(0.6)) }
        }
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        let T = clock.T
        drawRoom(ctx)
        if pad { nurse.draw(ctx, px + k * 3.3, floorY + k * 0.7, k: k * 0.62, armL: winT >= 0 ? 2.6 : 0.42, armR: winT >= 0 ? 2.6 : 0.42) }
        drawBed(ctx)
        // 여기야 하고 알려 주는 빛: 고른 도구가 갈 자리
        if let tl = tool, finger == nil, winT < 0 {
            switch tl {
            case 0: Qe.glow(ctx, chest.x, chest.y, k * 0.55, .coral, t: T, o: 0.5)
            case 1: Qe.glow(ctx, px, py - k * 1.7, k * 0.5, .mustard, t: T, o: 0.6)
            case 2: for o in ouch where !o.fixed { Qe.glow(ctx, px + o.x * k, py + o.y * k, k * 0.5, .mustard, t: T, o: 0.7) }
            default: Qe.glow(ctx, px + k * 0.9, py - k * 1.2, k * 0.55, .mustard, t: T, o: 0.7)
            }
        }
        // 환자(누르면 말랑하게 흔들, 나으면 폴짝)
        let wb = Qg.wob(wobble, 0.07, speed: 18, fade: 5), inn = roundT < 0.5 ? Qg.pop(roundT, 0.5) : 1
        let hop = (winT >= 0 ? abs(sin(winT * 7)) * exp(-winT * 0.7) * k * 0.3 : 0) + (joy < 0.6 ? sin(joy / 0.6 * .pi) * k * 0.16 : 0)
        var g = ctx
        g.translateBy(x: px, y: py - hop); g.scaleBy(x: (1 + wb) * inn, y: (1 - wb) * inn)
        g.volume(CGRect(x: -k * 1.3, y: -k * 3.4, width: k * 2.6, height: k * 3.6)) { l in drawPatient(l) }
        // 뛰는 심장
        if let f = finger, tool == 0, onPatient(tip(f).x, tip(f).y) {
            let b = max(0, 0.3 - pulse) / 0.3
            ctx.stroke(ellipsePath(chest.x, chest.y, k * (0.3 + (1 - b) * 0.4), k * (0.3 + (1 - b) * 0.4)), with: .color(Color.coral.opacity(0.5 * b)), lineWidth: 4)
            Qg.heart(ctx, chest.x, chest.y - k * 0.08, k * (0.17 + b * 0.1), .coral)
        }
        // 쟁반과 도구
        let p0 = toolP(0), p3 = toolP(3), seat = ts * 1.08
        let r = CGRect(x: p0.x - seat * 1.3, y: p0.y - seat * 1.25, width: p3.x - p0.x + seat * 2.6, height: p3.y - p0.y + seat * 2.5)
        Qg.tray(ctx, r, seats: (0..<4).map { toolP($0) }, seat: seat, on: tool, t: T)
        for i in 0..<4 {
            let sel = tool == i, p = toolP(i)
            if sel, finger != nil { continue }
            let wig = pickI == i ? Qg.wob(pick, 0.3, speed: 22, fade: 5) : 0, locked = i == 3 && !ready
            let pulse3 = i == 3 && ready && !sel ? 1 + sin(T * 5) * 0.07 : 1.0
            var c = ctx
            c.translateBy(x: p.x, y: p.y - (sel ? ts * 0.14 : 0) + sin(T * 1.6 + Double(i)) * 1.2); c.rotate(by: .radians(wig)); c.scaleBy(x: pulse3, y: pulse3)
            if locked { c.opacity = 0.4 }
            c.volume(CGRect(x: -ts, y: -ts, width: ts * 2, height: ts * 2)) { l in drawTool(l, i, 0, 0, ts * 0.86) }
            if i < 3, done[i] { Qg.twinkle(ctx, p.x + seat * 0.7, p.y - seat * 0.7, ts * 0.3, .mustard, t: T) }
        }
        // 손에 든 도구(손가락 위로 띄우고 조금 키운다)
        if let f = finger, let tl = tool {
            let q = tip(f)
            Qe.shadow(ctx, q.x, q.y + ts * 1.5, ts * 0.7, o: 0.08)
            var c = ctx
            c.translateBy(x: q.x, y: q.y); c.rotate(by: .radians(Qg.wob(pick, 0.25, speed: 20, fade: 6))); c.scaleBy(x: 1.15, y: 1.15)
            c.volume(CGRect(x: -ts, y: -ts, width: ts * 2, height: ts * 2)) { l in drawTool(l, tl, 0, 0, ts) }
        }
        sparks.draw(ctx)
    }

    /// 손에 든 도구로 환자를 돌본다. tap이면 방금 닿은 것(끌고 있을 때는 맞았을 때만 반응한다)
    private func act(_ x: Double, _ y: Double, tap: Bool) {
        guard winT < 0, let f = finger else { return }
        let q = tip(f)
        guard onPatient(x, y) || (tool != nil && onPatient(q.x, q.y)) else {
            if tap { S.pop(); sparks.add(0, x, y, vy: -120, life: 0.6, size: 0.7) }
            return
        }
        switch tool {
        case 0: if tap { S.pop(); beatT = 9 }
        case 1: if tap { S.tick(0); Haptic.buzz(4) }
        case 2:
            let r = max(44, k * 0.6)
            func far(_ j: Int) -> Double { min(hypot(x - px - ouch[j].x * k, y - py - ouch[j].y * k), hypot(q.x - px - ouch[j].x * k, q.y - py - ouch[j].y * k)) }
            if let j = ouch.indices.filter({ !ouch[$0].fixed }).min(by: { far($0) < far($1) }), far(j) < r {
                ouch[j].fixed = true; ouch[j].t = 0; S.squish(0.7); wobble = 0
                sparks.hearts(px + ouch[j].x * k, py + ouch[j].y * k, n: 1)
                if ouch.allSatisfy({ $0.fixed }) { finish(2) } else { Cheer.good(j); joy = 0 }
            } else if tap { wobble = 0; S.squish(0.5); Haptic.buzz(3) }
        case 3:
            done[3] = true; tool = nil; winT = 0; joy = 0; nurse.cheer()
            Cheer.win(&sparks, px, py - k * 1.6); sparks.hearts(px, py - k * 2.6)
        default: if tap { wobble = 0; S.squish(0.6); Haptic.buzz(4); sparks.add(1, x, y - 20, vy: -60, life: 0.8, c: .coral, size: 0.7) }       // 맨손: 간질간질
        }
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        let x = Double(p.x), y = Double(p.y)
        switch phase {
        case .began:
            if let i = (0..<4).first(where: { hypot(x - toolP($0).x, y - toolP($0).y) < ts * 1.4 }) {
                pick = 0; pickI = i
                if i == 3, !ready { Cheer.nope(); return }
                guard winT < 0 else { S.pop(); return }
                tool = i; if finger == nil { finger = (id, x, y) }
                S.thock(); Haptic.buzz(5); return
            }
            if finger == nil { finger = (id, x, y) }
            guard finger?.id == id else { S.pop(); sparks.add(0, x, y, vy: -120, life: 0.6, size: 0.7); return }
            if winT >= 0 { S.pop(); sparks.hearts(x, y, n: 1); return }
            act(x, y, tap: true)
        case .moved: if finger?.id == id { finger = (id, x, y); act(x, y, tap: false) }
        case .ended: if finger?.id == id { finger = nil }
        }
    }
}

extension Play {
    static let doctor = Play(id: "doctor", name: "병원 놀이", hint: "도구를 골라 인형 환자를 낫게 해 줘요.", make: { QeHost.make { DoctorPlay() } }) { g, t in
        let fur = Color(hex: 0xd9a066), dark = Color(hex: 0xb9844e), tan = Color(hex: 0xfdf3e0)
        let d = g.pen(42, 86, k: 21)
        for s in [-1.0, 1.0] { d.e(s * 0.46, -0.14, 0.34, 0.22, dark); d.e(s * 0.66, -0.9, 0.2, 0.42, dark, s * -0.3) }
        d.e(0, -0.76, 0.66, 0.7, fur); d.e(0, -0.66, 0.4, 0.44, tan)
        for s in [-1.0, 1.0] { d.e(s * 0.5, -2.2, 0.22, 0.22, fur); d.e(s * 0.5, -2.2, 0.11, 0.11, tan) }
        d.e(0, -1.76, 0.68, 0.6, fur); d.e(0, -1.6, 0.28, 0.2, tan); d.e(0, -1.69, 0.08, 0.06, .ink)
        d.eyes(0, -1.86, 0.27, 0.085); d.smile(0, -1.52, 0.11); d.blush(0, -1.66, 0.46)
        let bd = d.turned(0.34, -2.2, -0.5)                                   // 머리의 반창고
        bd.r(-0.34, -0.12, 0.68, 0.24, 0.12, Color(hex: 0xf2c493)); bd.r(-0.11, -0.1, 0.22, 0.2, 0.04, Color(hex: 0xfdeeda))
        let b = 1 + max(0, sin(t * 5)) * 0.25                                 // 뛰는 심장
        d.p([(-0.24 * b, -0.78), (0.24 * b, -0.78), (0, -0.78 + 0.3 * b)], .coral)
        d.e(-0.12 * b, -0.83, 0.14 * b, 0.14 * b, .coral); d.e(0.12 * b, -0.83, 0.14 * b, 0.14 * b, .coral)
        let c = g.pen(80, 86, k: 15)                                          // 구급 가방
        c.arc(0, -1.2, 0.3, Color(hex: 0xb58a58), 0.14)
        c.r(-0.9, -1.2, 1.8, 1.2, 0.2, Color(hex: 0xfdfdfb)); c.r(-0.9, -0.3, 1.8, 0.3, 0.14, .black.opacity(0.08))
        c.r(-0.14, -0.98, 0.28, 0.76, 0.05, .sage); c.r(-0.38, -0.74, 0.76, 0.28, 0.05, .sage)
    }
}
