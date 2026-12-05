import SwiftUI

/// 전화 놀이: 얼굴과 바퀴가 달린 통통한 장난감 전화기. 숫자 대신 동물 그림 단추 아홉 개가 있다.
/// 단추를 누르면 저마다의 음이 나고 따르릉 그 친구에게 전화가 간다. 친구가 말풍선 화면에 나타나 제 목소리로 받는다.
/// 수화기를 톡톡 치면 내가 말한 만큼 친구가 따라 옹알옹알 대답하고(주고받기), 수화기를 끌어 걸이에 내려놓으면 딸깍 끊긴다.
/// 전화기 몸통을 잡고 끌면 바퀴가 구르며 눈알이 데굴데굴 돈다. 가만히 두면 가끔 친구가 먼저 걸어 온다.
final class PhonePlay: ToyModel {
    private static let pads: [UInt32] = [0xf6b26b, 0xf5aab6, 0x8ecdea, 0xfbe38a, 0xb7a5e6, 0x9bd8b4, 0xf7d6a0, 0xf2948a, 0x9fd8d0]

    private var clock = Clock(), sparks = Sparks()
    private var W = 0.0, H = 0.0
    private var state = 0, callee = 0, stateT = 0.0, idle = 0.0, press = [Double](repeating: 9, count: 9)
    private var onHook = true, recv = CGPoint.zero, recvV = CGVector.zero, recvA = 0.0, recvId: Int?, recvTap = 9.0, recvGrab = CGPoint.zero, recvMoved = 0.0
    private var said = 0, saidT = 9.0, reply = 0, replyT = 0.0, mouth = 9.0, bye = -1.0, bubble = N2.Spring()
    private var roll = 0.0, rollV = 0.0, rollId: Int?, rollLast = 0.0, rollAcc = 0.0, shake = 9.0, eye: CGPoint?, jump = N2.Spring()

    private var wide: Bool { W > H * 1.15 }
    private var pad: Bool { N2.pad(W, H) }
    private var s: Double { wide ? min(W * 0.3, H * 0.56, 440) : min(W * 0.74, H * (pad ? 0.34 : 0.38), 440) }      // 몸통 너비
    private var floorY: Double { H * (pad ? (wide ? 0.86 : 0.78) : 0.93) }
    private var cx: Double { (wide ? W * 0.4 : W * 0.5) + roll }
    private var rollMax: Double { max(0, min(s * 0.7, (wide ? W * 0.4 : W * 0.5) - s * 0.5 - 14)) }
    private var cradle: CGPoint { CGPoint(x: cx, y: floorY - s * 1.385 + min(0, jump.x) * 4) }
    private var ear: CGPoint { CGPoint(x: cx - s * 0.2, y: floorY - s * 1.63 + sin(clock.T * 2.4) * 4) }
    private var bub: (c: CGPoint, r: Double) {
        if wide { let r = min(s * 0.42, W * 0.14, 150); return (CGPoint(x: min(W - r - 16, W * 0.4 + s * 0.62 + r * 1.25), y: max(H * 0.1 + r, floorY - s * 0.95)), r) }
        let r = min(s * 0.3, 140); return (CGPoint(x: min(W - r - 10, W * 0.5 + s * 0.34), y: max(H * 0.09 + r, floorY - s * 1.5 - r * (pad ? 1.3 : 0.7))), r)
    }
    private func button(_ i: Int) -> CGRect {
        let w = s * 0.25, h = s * 0.235
        return CGRect(x: cx + (Double(i % 3) - 1) * s * 0.28 - w / 2, y: floorY - s * 0.86 + Double(i / 3) * s * 0.255, width: w, height: h)
    }

    private func dial(_ i: Int, incoming: Bool = false) {
        callee = i; state = incoming ? 3 : 1; stateT = 0; bye = -1; said = 0; reply = 0; bubble.to = 0.62; shake = 0
    }
    private func connect() {
        state = 2; stateT = 0; bubble.to = 1; bubble.v = 3; mouth = 0; jump.v = -7
        if onHook { onHook = false; recvV = CGVector(dx: -80, dy: -420) }
        N2.voice(callee); Cheer.good(callee)
        let b = bub; sparks.hearts(b.c.x, b.c.y - b.r, n: 3)
    }
    private func hangUp() {
        onHook = true; S.thock(); S.knock(.wood, 0.6); Haptic.buzz(9); jump.v = 5
        if state == 2 { bye = 0; N2.voice(callee, 1.25, 0.5); S.bell(PENTA[7] * 2, 0.3) } else if state != 0 { state = 0; bubble.to = 0 }
    }

    func tick(_ date: Date, _ size: CGSize) {
        let first = W == 0
        W = size.width; H = size.height
        if first {
            recv = cradle
            if N2.demo == 1 { dial(0) }
            if N2.demo == 2 { dial(6); connect(); bubble.x = 1; recv = ear; reply = 3; replyT = 0.3 }
            if N2.demo == 3 { roll = rollMax * 0.8; rollV = 300 }
        }
        let dt = clock.step(date); sparks.tick(dt)
        stateT += dt; idle += dt; recvTap += dt; saidT += dt; mouth += dt; shake += dt
        for i in 0..<9 { press[i] += dt }
        bubble.step(dt, k: 200, d: 15); jump.step(dt, k: 260, d: 13)
        roll = clamp(roll, -rollMax, rollMax)
        if rollId == nil { roll = clamp(roll + rollV * dt, -rollMax, rollMax); rollV *= max(0, 1 - dt * 3.5) }
        switch state {
        case 1, 3:                                                      // 따르릉
            let period = 0.62, n = Int(stateT / period)
            if n != Int((stateT - dt) / period) || stateT == dt { shake = 0; S.bell(PENTA[8] * 2, 0.32); DispatchQueue.main.asyncAfter(deadline: .now() + 0.09) { S.bell(PENTA[9] * 2, 0.26) }; Haptic.buzz(5) }
            if state == 1, stateT > 1.5, N2.demo != 1 { connect() }
            if state == 3, stateT > 7 { state = 0; bubble.to = 0 }
        case 2:
            if said > 0, saidT > 0.75, reply == 0 { reply = min(5, said); said = 0; replyT = 0 }   // 내가 말한 만큼 대답한다
            if reply > 0 {
                replyT -= dt
                if replyT <= 0 {
                    reply -= 1; replyT = 0.24; mouth = 0
                    N2.voice(callee, [1, 1.12, 1.26, 1.5, 0.89][Int.random(in: 0...4)], 0.6)
                    let b = bub; sparks.add(5, b.c.x + Double.random(in: -20...20), b.c.y - b.r * 0.9, vx: Double.random(in: -30...30), vy: -80, life: 0.9, size: 0.9)
                }
            }
            if bye >= 0 { bye += dt; if bye > 0.8 { state = 0; bubble.to = 0; bye = -1 } }
        default:
            if idle > 13, onHook, recvId == nil, rollId == nil, N2.demo == 0 { idle = 0; dial(Int.random(in: 0..<9), incoming: true) }   // 친구가 먼저 건다
        }
        // 수화기: 걸이 위 / 귀 옆에 떠 있음 / 손가락
        if recvId == nil {
            let t = onHook ? cradle : ear
            recvV.dx += ((t.x - recv.x) * 190 - recvV.dx * 17) * dt; recvV.dy += ((t.y - recv.y) * 190 - recvV.dy * 17) * dt
            recv.x += recvV.dx * dt; recv.y += recvV.dy * dt
        }
        let ta = onHook && recvId == nil ? 0 : (recvId != nil ? clamp(Double(recvV.dx) * 0.0006, -0.4, 0.4) - 0.2 : -0.42 + sin(clock.T * 1.7) * 0.04)
        recvA += (ta - recvA) * min(1, dt * 9)
    }

    // MARK: 그림

    private func handset(_ ctx: GraphicsContext, _ T: Double) {
        let s = s, tap = recvTap < 0.3 ? sin(recvTap / 0.3 * .pi) : 0, lift = recvId != nil ? 1.0 : 0
        // 꼬불꼬불 줄
        let a = CGPoint(x: cx - s * 0.5, y: floorY - s * 0.72), b = CGPoint(x: recv.x - cos(recvA) * s * 0.4, y: recv.y - sin(recvA) * s * 0.4 + s * 0.08)
        let c = CGPoint(x: min(a.x, b.x) - s * 0.2, y: (a.y + b.y) / 2 + s * 0.1), n = 44
        var p = Path()
        for j in 0...n {
            let t = Double(j) / Double(n), mx = (1 - t) * (1 - t) * a.x + 2 * t * (1 - t) * c.x + t * t * b.x, my = (1 - t) * (1 - t) * a.y + 2 * t * (1 - t) * c.y + t * t * b.y
            let dx = 2 * (1 - t) * (c.x - a.x) + 2 * t * (b.x - c.x), dy = 2 * (1 - t) * (c.y - a.y) + 2 * t * (b.y - c.y), l = max(1, hypot(dx, dy)), w = sin(t * 34) * s * 0.022 * sin(t * .pi)
            let q = CGPoint(x: mx - dy / l * w, y: my + dx / l * w)
            if j == 0 { p.move(to: q) } else { p.addLine(to: q) }
        }
        ctx.stroke(p, with: .color(Color(hex: 0xd9584a)), style: StrokeStyle(lineWidth: max(3, s * 0.014), lineCap: .round, lineJoin: .round))
        if !onHook || recvId != nil { N2.shadow(ctx, recv.x, cradle.y + s * 0.07, s * 0.36 * (1 - lift * 0.2), 0.1) }
        var g = ctx; g.translateBy(x: recv.x, y: recv.y - lift * 8); g.rotate(by: .radians(recvA)); g.scaleBy(x: 1 + tap * 0.06 + lift * 0.05, y: 1 - tap * 0.1 + lift * 0.05)
        g.volume(CGRect(x: -s * 0.55, y: -s * 0.15, width: s * 1.1, height: s * 0.4)) { l in
            let d = Pen(g: l, k: s), red: UInt32 = 0xe8604a
            for sg in [-1.0, 1.0] { d.r(sg * 0.4 - 0.13, -0.02, 0.26, 0.2, 0.09, shade(red, -0.14)); d.e(sg * 0.4, 0.17, 0.1, 0.03, Color(hex: 0xfbf3e2)) }
            d.r(-0.5, -0.09, 1.0, 0.15, 0.075, Color(hex: red)); d.r(-0.44, -0.075, 0.88, 0.035, 0.017, .white.opacity(0.32))
            for sg in [-1.0, 1.0] { d.e(sg * 0.4, 0.02, 0.135, 0.11, Color(hex: red)) }
        }
        if state == 2, !onHook, recvId == nil, reply == 0, said == 0 { N2.glow(ctx, recv.x, recv.y, s * 0.3, T) }
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        let T = clock.T, s = s, fy = floorY
        // 아이 방: 물방울 벽지, 창문, 마룻바닥과 깔개
        let wallY = pad ? fy - s * 0.42 : fy - s * 0.16
        Backdrops.room(ctx, W, H, wall: 0xf8e4dc, floor: 0xe6cba0, floorY: wallY / H)
        for j in 0..<60 { let x = (Double(j) * 0.618).truncatingRemainder(dividingBy: 1) * (W + 200) - 100, y = (Double(j) * 0.377).truncatingRemainder(dividingBy: 1) * wallY; ctx.fill(ellipsePath(x, y, 5, 5), with: .color(Color(hex: 0xfbf0ea))) }
        ctx.fill(Path(CGRect(x: -BLEED, y: wallY - 10, width: W + BLEED * 2, height: 10)), with: .color(Color(hex: 0xfbf6ec)))
        let wr = wide ? CGRect(x: W * 0.05, y: H * 0.16, width: min(W * 0.16, 200), height: min(H * 0.34, 240)) : CGRect(x: W * 0.07, y: H * 0.1, width: min(W * 0.3, 240), height: min(H * 0.16, 260))
        N2.plank(ctx, wr.insetBy(dx: -7, dy: -7), rad: 12, 0xfbf6ec, thick: 3, grain: 0)
        ctx.fill(Path(roundedRect: wr, cornerRadius: 7), with: .color(Color(hex: 0xbfe3f2)))
        var wc = ctx; wc.clip(to: Path(roundedRect: wr, cornerRadius: 7))
        wc.fill(ellipsePath(wr.midX, wr.maxY + wr.height * 0.15, wr.width, wr.height * 0.4), with: .color(Color(hex: 0x9ed6a6)))
        for q in [(-12.0, 0.0, 11.0), (0, -5, 14), (14, 0, 11)] { wc.fill(ellipsePath(wr.minX + (T * 5).truncatingRemainder(dividingBy: wr.width + 60) - 30 + q.0, wr.minY + wr.height * 0.3 + q.1, q.2, q.2 * 0.75), with: .color(.white)) }
        ctx.fill(Path(CGRect(x: wr.midX - 3, y: wr.minY, width: 6, height: wr.height)), with: .color(Color(hex: 0xfbf6ec)))
        let home = wide ? W * 0.4 : W * 0.5
        ctx.fill(ellipsePath(home, fy + s * 0.02, min(W * 0.7, s * 1.25), s * (pad ? 0.2 : 0.11)), with: .color(Color(hex: 0xf2b8a8)))
        ctx.stroke(ellipsePath(home, fy + s * 0.02, min(W * 0.7, s * 1.25) * 0.88, s * (pad ? 0.2 : 0.11) * 0.8), with: .color(Color(hex: 0xfbf0ea, opacity: 0.8)), style: StrokeStyle(lineWidth: 4, lineCap: .round, dash: [2, 13]))
        // 말풍선 화면
        let b = bub, bs = max(0, bubble.x), ring = state == 1 || state == 3
        if bs > 0.02 {
            let from = CGPoint(x: cx + s * 0.36, y: fy - s * 1.3)
            for j in 1...3 { let t = Double(j) / 4.2, r = (5 + Double(j) * 4) * min(1, bs * 1.6); ctx.fill(ellipsePath(from.x + (b.c.x - from.x) * t, from.y + (b.c.y + b.r * 0.7 - from.y) * t - sin(t * .pi) * 10, r, r), with: .color(.white)) }
            var g = ctx; g.translateBy(x: b.c.x, y: b.c.y); g.scaleBy(x: bs, y: bs); g.rotate(by: .radians(ring ? N2.wob(shake, 0.4, 40) * 0.08 : 0))
            let r = b.r
            g.volume(CGRect(x: -r, y: -r, width: r * 2, height: r * 2)) { l in
                l.fill(ellipsePath(0, 0, r, r), with: .color(.white)); l.fill(ellipsePath(0, 0, r * 0.9, r * 0.9), with: .color(shade(Self.pads[callee], 0.35)))
            }
            var c = g; c.clip(to: ellipsePath(0, 0, r * 0.9, r * 0.9))
            let talking = mouth < 0.2, wave = state == 2 && (stateT < 1.2 || bye >= 0)
            N2.buddy(c, callee, 0, r * 1.25 + (ring ? 0 : -sin(min(1, stateT * 3) * .pi) * r * 0.1), r: r * 0.42, T: T, look: N2.look(b.c, eye, reach: 260), mouth: talking ? 0.9 : (wave ? 0.5 : 0), joy: state == 2 && (talking || wave) ? 1 : 0, wave: wave ? 1 : 0, seed: Double(callee), shadow: false)
            if ring { for j in 0..<3 { let e = (stateT * 1.6 + Double(j) / 3).truncatingRemainder(dividingBy: 1); g.stroke(ellipsePath(0, 0, r * (1.02 + e * 0.3), r * (1.02 + e * 0.3)), with: .color(Color(hex: Self.pads[callee], opacity: 0.9 * (1 - e))), lineWidth: 4) } }
        }
        // 전화기
        let jx = N2.wob(shake, 0.45, 46) * s * 0.012 * (ring ? 1 : 0.4), br = sin(T * 1.8) * 0.006
        N2.shadow(ctx, cx, fy + 3, s * 0.56, 0.14)
        var g = ctx; g.translateBy(x: cx + jx, y: fy + min(0, jump.x) * 4); g.scaleBy(x: 1 + br, y: 1 - br)
        let d0 = Pen(g: g, k: s), wa = roll / (s * 0.09)
        for sg in [-1.0, 1.0] {                                         // 바퀴
            d0.e(sg * 0.34, -0.085, 0.095, 0.095, Color(hex: 0x3a4a5a)); let w = d0.turned(sg * 0.34, -0.085, wa)
            w.e(0, 0, 0.055, 0.055, .mustard); for q in 0..<2 { w.turned(0, 0, Double(q) * .pi / 2).r(-0.05, -0.012, 0.1, 0.024, 0.01, Color(hex: 0xd9a82a)) }
        }
        g.volume(CGRect(x: -s * 0.55, y: -s * 1.45, width: s * 1.1, height: s * 1.45)) { l in
            let d = Pen(g: l, k: s), body: UInt32 = 0x6fb8e6
            for sg in [-1.0, 1.0] { d.r(sg * 0.3 - 0.06, -1.37, 0.12, 0.16, 0.05, shade(body, -0.18)); d.r(sg * 0.3 - 0.1, -1.4, 0.2, 0.07, 0.035, shade(body, -0.1)) }   // 걸이
            d.r(-0.5, -1.27 + 0.03, 1.0, 1.2, 0.17, shade(body, -0.2)); d.r(-0.5, -1.27, 1.0, 1.19, 0.17, Color(hex: body))
            d.r(-0.44, -1.235, 0.88, 0.05, 0.025, .white.opacity(0.3))
            d.r(-0.44, -0.9, 0.88, 0.8, 0.1, Color(hex: 0xfbf3e2)); d.r(-0.44, -0.9, 0.88, 0.03, 0.015, Color(hex: 0x2f3b55, opacity: 0.08))
            d.e(0.4, -1.2, 0.022, 0.022, state == 2 ? Color(hex: 0x7be08a) : (ring && Int(stateT * 6) % 2 == 0 ? .coral : shade(body, -0.25)))
        }
        let rolling = abs(rollV) > 20 || rollId != nil                    // 얼굴: 구르면 눈알이 돈다
        let look = rolling ? CGPoint(x: cos(wa * 1.0), y: sin(wa * 1.0)) : N2.look(CGPoint(x: cx, y: fy - s * 1.08), eye ?? (bs > 0.3 ? b.c : nil), reach: 220)
        for sg in [-1.0, 1.0] { N2.eye(g, sg * s * 0.19, -s * 1.09, s * 0.085, look: look, blink: 0); if N2.blink(T, 4) > 0.3 && !rolling { g.fill(ellipsePath(sg * s * 0.19, -s * 1.09, s * 0.088, s * 0.088), with: .color(Color(hex: 0x6fb8e6))); Pen(g: g, k: s).l([(sg * 0.19 - 0.06, -1.085), (sg * 0.19 + 0.06, -1.085)], .ink, 0.014) } }
        let fd = Pen(g: g, k: s)
        if ring { fd.e(0, -1.0, 0.045, 0.05, Color(hex: 0x7a3440)) } else if state == 2 { fd.e(0, -1.01, 0.08, 0.05, Color(hex: 0x7a3440)); fd.r(-0.09, -1.07, 0.18, 0.055, 0, Color(hex: 0x6fb8e6)) } else { fd.smile(0, -1.03, 0.06) }
        for sg in [-1.0, 1.0] { fd.e(sg * 0.33, -0.99, 0.045, 0.028, Color(hex: 0xe9867a, opacity: 0.55)) }
        for i in 0..<9 {                                                // 동물 단추
            let r = button(i).offsetBy(dx: -cx, dy: -fy), pr = press[i] < 0.22 ? 1 - press[i] / 0.22 : 0, on = state != 0 && callee == i
            g.fill(Path(roundedRect: r.offsetBy(dx: 0, dy: s * 0.016), cornerRadius: s * 0.06), with: .color(shade(Self.pads[i], -0.25)))
            let face = r.offsetBy(dx: 0, dy: pr * s * 0.014)
            g.fill(Path(roundedRect: face, cornerRadius: s * 0.06), with: .color(shade(Self.pads[i], on ? 0.25 : 0)))
            g.fill(Path(roundedRect: CGRect(x: face.minX + s * 0.02, y: face.minY + s * 0.012, width: face.width - s * 0.04, height: s * 0.022), cornerRadius: s * 0.011), with: .color(.white.opacity(0.35)))
            if on { g.stroke(Path(roundedRect: face.insetBy(dx: -2, dy: -2), cornerRadius: s * 0.065), with: .color(.white.opacity(0.7 + sin(T * 8) * 0.3)), lineWidth: 3) }
            N2.head(g, i, face.midX, face.midY + s * 0.018, r: s * 0.074, T: T, look: N2.look(CGPoint(x: face.midX + cx, y: face.midY + fy), eye, reach: 300), mouth: pr > 0 || (on && mouth < 0.2) ? 0.8 : 0, joy: pr > 0 ? 1 : 0, seed: Double(i) * 1.9)
        }
        handset(ctx, T)
        sparks.draw(ctx)
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        eye = phase == .ended ? nil : p; idle = 0
        let s = s
        switch phase {
        case .began:
            if recvId == nil, abs(p.x - recv.x) < s * 0.56, abs(p.y - recv.y - s * 0.03) < max(34, s * 0.17) {   // 수화기
                recvId = id; recvGrab = CGPoint(x: recv.x - p.x, y: recv.y - p.y); recvMoved = 0; recvTap = 0; Haptic.buzz(5); S.tick(2)
                if state == 3 { connect() }
                return
            }
            for i in 0..<9 where button(i).insetBy(dx: -s * 0.012, dy: -s * 0.01).contains(p) {                   // 단추: 음 + 전화 걸기
                press[i] = 0; S.pluck(PENTA[i], 0.7); S.glass(PENTA[i] * 2, 0.3); S.click(false); Haptic.buzz(7)
                let r = button(i); sparks.add(5, r.midX, r.minY, vx: Double.random(in: -20...20), vy: -90, life: 0.7, size: 0.8)
                dial(i)
                return
            }
            let b = bub
            if bubble.x > 0.4, hypot(p.x - b.c.x, p.y - b.c.y) < b.r * 1.05 {                                    // 말풍선 속 친구
                if state == 3 { connect() } else { mouth = 0; N2.voice(callee, 1.12); sparks.hearts(b.c.x, b.c.y - b.r * 0.8, n: 1); Haptic.buzz(6) }
                return
            }
            if abs(p.x - cx) < s * 0.56, p.y > floorY - s * 1.3, p.y < floorY + 20 {                             // 몸통: 잡고 굴린다
                rollId = id; rollLast = p.x; rollV = 0; jump.v = -3; S.knock(.cork, 0.5); Haptic.buzz(4)
                return
            }
            S.glass(PENTA[clamp(Int(p.y / max(1, H) * 9), 0, 9)], 0.25); sparks.add(0, p.x, p.y, vy: -90, life: 0.5, size: 0.6); Haptic.buzz(3)
        case .moved:
            if recvId == id {
                let nx = p.x + recvGrab.x, ny = p.y + recvGrab.y - min(recvMoved, 26)
                recvMoved += hypot(nx - recv.x, ny - recv.y) * 0.5
                recvV = CGVector(dx: (nx - recv.x) * 60, dy: (ny - recv.y) * 60); recv = CGPoint(x: nx, y: ny)
                if onHook, hypot(recv.x - cradle.x, recv.y - cradle.y) > s * 0.16 { onHook = false; S.click(true); Haptic.buzz(5) }   // 들었다
            } else if rollId == id {
                let dx = p.x - rollLast; rollLast = p.x
                let before = roll; roll = clamp(roll + dx, -rollMax, rollMax); rollV = (roll - before) * 60
                rollAcc += abs(roll - before)
                if rollAcc > 26 { rollAcc = 0; S.tick(Int.random(in: 0...2)); S.wood(196, 0.12); Haptic.buzz(3) }
                if abs(dx) > 1, roll == before { jump.v = -2 }
            }
        case .ended:
            if recvId == id {
                recvId = nil
                let near = hypot(recv.x - cradle.x, recv.y - cradle.y) < s * 0.34
                if recvMoved < 8 {                                       // 톡 쳤다
                    if state == 2, !onHook { said += 1; saidT = 0; S.boing(PENTA[Int.random(in: 2...5)], 0.5); Haptic.buzz(6)
                        for j in 0..<2 { sparks.add(2, recv.x + s * 0.4, recv.y + Double(j) * 8, vx: 60, vy: -40, life: 0.6) } }
                    else if state == 1 || state == 3 { connect() }
                    else { S.bell(PENTA[6] * 2, 0.3); jump.v = -4 }
                } else if near || state != 2 { if !onHook || state != 0 { hangUp() } else { S.thock() } }       // 걸이에 내려놓기(통화 중이 아니면 어디서 놓아도 돌아간다)
                else { S.pop() }
            }
            if rollId == id { rollId = nil }
        }
    }
}

extension Play {
    static let phone = Play(id: "phone", name: "전화 놀이", hint: "동물 단추를 눌러 친구에게 전화해요.", make: { PhonePlay() }) { g, t in
        let ring = max(0, sin(t * 2.2)) * sin(t * 40) * 1.6
        let d = g.pen(50 + ring, 86, k: 56)
        for s in [-1.0, 1.0] { d.e(s * 0.3, -0.07, 0.085, 0.085, Color(hex: 0x3a4a5a)); d.e(s * 0.3, -0.07, 0.04, 0.04, .mustard) }
        d.r(-0.44, -1.0, 0.88, 0.93, 0.15, Color(hex: 0x6fb8e6)); d.r(-0.37, -0.66, 0.74, 0.52, 0.08, Color(hex: 0xfbf3e2))
        for i in 0..<6 { d.r(-0.33 + Double(i % 3) * 0.235, -0.61 + Double(i / 3) * 0.225, 0.19, 0.19, 0.05, Color(hex: [0xf6b26b, 0xf5aab6, 0x8ecdea, 0xfbe38a, 0xb7a5e6, 0x9bd8b4][i])) }
        for s in [-1.0, 1.0] { d.e(s * 0.17, -0.83, 0.075, 0.075, .white); d.e(s * 0.17 + cos(t * 3) * 0.025, -0.83 + sin(t * 3) * 0.025, 0.04, 0.04, .ink) }
        let h = g.pen(50 + ring, 86 - 56 * 1.1 - max(0, sin(t * 2.2)) * 3, k: 56)
        for s in [-1.0, 1.0] { h.r(s * 0.34 - 0.11, -0.02, 0.22, 0.16, 0.07, Color(hex: 0xc94f3c)) }
        h.r(-0.45, -0.08, 0.9, 0.14, 0.07, .coral)
    }
}
