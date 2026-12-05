import SwiftUI

/// 동물 피아노: 아래에 흰 건반 여덟 개(도레미파솔라시도). 여러 손가락으로 함께 누를 수 있고, 손가락을 밀면 주르륵 이어진다.
/// 피아노 뚜껑 위에는 건반과 같은 색 받침에 올라선 동물 합창단. 제 건반이 울리면 웅크렸다 폴짝 뛰고, 동물을 직접 눌러도 노래한다.
/// 둥근 단추를 누르면 소리가 피아노 → 종 → 동물 합창으로 바뀐다.
final class PianoPlay: ToyModel {
    private static let notes = [261.63, 293.66, 329.63, 349.23, 392.0, 440.0, 493.88, 523.25]
    private static let pals: [K] = [.chick, .frog, .bear, .penguin, .duck, .sheep, .squirrel, .owl]
    private static let caps: [UInt32] = [0xe8604a, 0xf28a3a, 0xf5c93a, 0x8fbf7a, 0x4fb8a0, 0x4fa3dc, 0x9a7fd0, 0xe8604a]
    private static let capsD: [UInt32] = [0xc9483a, 0xd4732a, 0xd9ad26, 0x74a662, 0x3a9a86, 0x3a88be, 0x7f66b4, 0xc9483a]
    private var clock = Clock(), sparks = Sparks()
    private var W = 0.0, H = 0.0
    private var u: Double { min(W, H) }
    private var tall: Bool { H > W }
    private var mode = 0, btnT = 9.0, idle = 0.0, demoT = 0.0, demoN = 0
    private var hit = [Double](repeating: 9, count: 8)
    private var dip = [QdSpring](repeating: QdSpring(), count: 8)        // 건반이 눌린 깊이(0…1)
    private var fingers: [Int: Int] = [:]
    // 건반과 몸통 자리
    private var big: Bool { Qd.big(W, H) }                               // 아이패드: 피아노는 손 크기 그대로, 방이 넓어진다
    private var kw: Double { min(W * 0.94 / 8, 96) }
    private var x0: Double { (W - kw * 8) / 2 }
    private var y1: Double { H * (big ? 0.86 : 0.965) }
    private var y0: Double { y1 - min(H * (tall ? 0.295 : 0.365), 290) }
    private var strip: Double { clamp(H * 0.085, 64, 84) }               // 건반 위 덮개 띠(단추가 놓인다)
    private var top: Double { y0 - strip }
    private var btn: (x: Double, y: Double, r: Double) { (x0 + kw * 8 - strip * 0.62, top + strip * 0.52, strip * 0.4) }
    // 합창단 자리: 앞줄(짝수 건반)과 한 단 높은 뒷줄(홀수 건반)
    private var rise: Double { tall ? 1.25 : 0.6 }
    private var k: Double { min(kw * 1.36, (top - H * 0.1) / (rise + 2.45), 86) }
    private func seat(_ i: Int) -> (x: Double, y: Double) {
        (x0 + kw * 8 * (0.085 + 0.83 * Double(i) / 7), top - k * (i % 2 == 1 ? rise + 0.16 : 0.16))
    }

    func tick(_ date: Date, _ size: CGSize) {
        W = size.width; H = size.height
        let dt = clock.step(date); sparks.tick(dt); btnT += dt; idle += dt
        let held = Set(fingers.values)
        for i in 0..<8 { hit[i] += dt; dip[i].step(held.contains(i) || hit[i] < 0.09 ? 1 : 0, dt, k: 520, c: 24) }
        if Qd.demo > 0 {                                                  // (확인용) 혼자 치는 음계
            demoT += dt
            if demoT > 0.2 { demoT = 0; if Qd.demo == 2, demoN == 0 { mode = 1 }; play([0, 2, 4, 7, 5, 3, 1, 6][demoN % 8]); demoN += 1 }
        }
    }

    private func play(_ i: Int) {
        let f = Self.notes[i]
        switch mode {
        case 1: S.bell(f * 2, 0.55)
        case 2: S.boing(f, 0.75)
        default: S.pluck(f, 0.75); S.glass(f * 2, 0.25)
        }
        hit[i] = 0; idle = 0; Haptic.buzz(4)
        let s = seat(i)
        sparks.add(5, s.x + k * 0.5, s.y - k * 1.7, vx: Double.random(in: -10...30), vy: -80, life: 1.1, size: max(1, k / 34))
        sparks.add(0, x0 + kw * (Double(i) + 0.5), y0 + 6, vx: Double.random(in: -50...50), vy: -170, life: 0.6, c: Color(hex: Self.caps[i]), size: 0.7)
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        let key = clamp(Int((p.x - x0) / kw), 0, 7)
        switch phase {
        case .began:
            let b = btn
            if hypot(p.x - b.x, p.y - b.y) < b.r * 1.35 {                 // 소리 바꾸기
                mode = (mode + 1) % 3; btnT = 0; S.pop(); Haptic.buzz(7)
                for (j, n) in [0, 4, 7].enumerated() { DispatchQueue.main.asyncAfter(deadline: .now() + 0.08 + Double(j) * 0.1) { [weak self] in self?.play(n) } }
                return
            }
            if p.y < top {                                                // 동물을 직접 누르면 그 친구가 노래한다
                let near = (0..<8).min { hypot(seat($0).x - p.x, seat($0).y - k * 0.8 - p.y) < hypot(seat($1).x - p.x, seat($1).y - k * 0.8 - p.y) } ?? 0
                if hypot(seat(near).x - p.x, seat(near).y - k * 0.8 - p.y) < max(48, k * 1.3) { play(near) }
                else { S.tick(Int.random(in: 0...5)); Haptic.buzz(3); sparks.add(0, p.x, p.y, vy: -90, life: 0.6, c: .white, size: 0.7) }
                return
            }
            fingers[id] = key; play(key)
        case .moved:
            guard let old = fingers[id], old != key else { return }
            fingers[id] = key; play(key)                                  // 밀면 주르륵
        case .ended: fingers[id] = nil
        }
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        let T = clock.T, k = k
        // 음악실: 벽지, 아치 창, 깃발 줄
        let fy = big ? 0.8 : 0.94, pw = kw * 8
        Qd.room(ctx, W, H, wall: [0xf6ecd9, 0xe8f1f6, 0xe9f3e2][mode], tint: [0xf1e2c6, 0xdbe9f1, 0xdcecd2][mode], floor: 0xd9b98a, floorY: fy, pattern: 1)
        let ww = big ? 300.0 : (tall ? W * 0.44 : min(W * 0.2, (top - H * 0.16) * 0.8)), wy = H * (tall ? 0.17 : 0.14)
        let wh = big ? min(ww * 1.2, top - k * (rise + 1.0) - wy) : (tall ? min(ww * 1.25, top - H * 0.26) : ww * 1.05)
        Qd.window(ctx, CGRect(x: W / 2 - ww / 2, y: wy, width: ww, height: wh), t: T, curtain: [0xe9a6b0, 0x9fc4dc, 0xa8d49a][mode], arch: true)
        if big {
            Qd.bunting(ctx, from: CGPoint(x: -20, y: H * 0.09), to: CGPoint(x: W + 20, y: H * 0.09), sag: 44, n: 17, t: T)
            Qd.picture(ctx, CGRect(x: W * 0.13 - 75, y: H * 0.22, width: 150, height: 180), kind: 2, tilt: -0.04)
            Qd.picture(ctx, CGRect(x: W * 0.87 - 70, y: H * 0.2, width: 140, height: 140), kind: 1, tilt: 0.05)
            Qd.picture(ctx, CGRect(x: W * 0.87 - 60, y: H * 0.2 + 170, width: 120, height: 100), kind: 3, tilt: -0.03)
            Qd.rug(ctx, W / 2, y1 + H * 0.045, pw * 0.72, H * 0.07, 0xe9a6b0, 0xf6e7c8)
            // 방 구석의 화분과 장난감
            let gy = H * fy + H * 0.05, side = (W - pw) / 2
            Qd.plant(ctx, side * 0.42, gy, k: 74, t: T, pot: 0x4fa3dc)
            ctx.thing(.gift, W - side * 0.55, gy + 10, k: 46, t: T); ctx.thing(.ball, W - side * 0.2, gy + 50, k: 40, t: T); ctx.thing(.robot, side * 0.8, gy + 70, k: 40, t: T)
            for s in [-1.0, 1.0] { ctx.fill(Path(roundedRect: CGRect(x: W / 2 + s * pw * 0.42 - 16, y: y1, width: 32, height: H * 0.045), cornerRadius: 10), with: .color(Qd.C(0x3a2618))) }   // 피아노 다리
        } else if tall {
            Qd.bunting(ctx, from: CGPoint(x: -20, y: H * 0.1), to: CGPoint(x: W + 20, y: H * 0.1), sag: H * 0.035, n: 9, t: T)
            Qd.picture(ctx, CGRect(x: W * 0.06, y: H * 0.24, width: W * 0.17, height: W * 0.2), kind: 2, tilt: -0.04)
            Qd.picture(ctx, CGRect(x: W * 0.78, y: H * 0.22, width: W * 0.16, height: W * 0.16), kind: 1, tilt: 0.05)
        } else {
            Qd.picture(ctx, CGRect(x: W * 0.14, y: H * 0.14, width: H * 0.2, height: H * 0.24), kind: 2, tilt: -0.04)
            Qd.picture(ctx, CGRect(x: W * 0.78, y: H * 0.15, width: H * 0.2, height: H * 0.2), kind: 1, tilt: 0.05)
        }
        // 받침(건반과 같은 색)과 합창단: 뒷줄 먼저
        for i in [1, 3, 5, 7, 0, 2, 4, 6] {
            let s = seat(i), cap = Color(hex: Self.caps[i]), capD = Color(hex: Self.capsD[i]), pw = k * 0.62   // 받침 반폭
            let a = min(1, hit[i] / 0.5), j = Qd.hop(a), land = a > 0.78 && a < 1 ? sin((a - 0.78) / 0.22 * .pi) * 3 : 0
            let col = CGRect(x: s.x - pw, y: s.y + land, width: pw * 2, height: top - s.y + 8)
            ctx.volume(col) { l in
                l.fill(Path(roundedRect: col, cornerRadius: pw * 0.3), with: .color(capD))
                l.fill(Path(roundedRect: CGRect(x: col.minX, y: col.minY, width: pw * 2, height: min(col.height, k * 0.2)), cornerRadius: pw * 0.25), with: .color(cap))
                l.fill(Path(roundedRect: CGRect(x: col.minX + pw * 0.2, y: col.minY + k * 0.04, width: pw * 0.9, height: k * 0.05), cornerRadius: k * 0.025), with: .color(.white.opacity(0.35)))
            }
            if a < 1 { Qd.glow(ctx, s.x, s.y - k * 0.8, k * 1.5, cap, 0.35 * (1 - a)) }
            let up = j.up * k * (mode == 2 ? 0.75 : 0.5), breathe = 1 + sin(T * 1.9 + Double(i) * 1.3) * 0.015
            ctx.fill(ellipsePath(s.x, s.y + land + k * 0.02, k * 0.5 * (1 - j.up * 0.3), k * 0.08), with: .color(.black.opacity(0.16)))
            ctx.thing(Self.pals[i], s.x, s.y + land - up, k: k, t: T + Double(i), a: a < 1 ? a : 0, sx: j.sx, sy: j.sy * breathe, shadow: false)
        }
        // 피아노 몸통과 덮개 띠
        let body = CGRect(x: x0 - 10, y: top, width: kw * 8 + 20, height: y1 - top + 14)
        ctx.volume(body) { l in
            l.fill(Path(roundedRect: body, cornerRadius: 18), with: .color(Qd.C(0x4a3120)))
            l.fill(Path(roundedRect: CGRect(x: body.minX, y: top, width: body.width, height: strip + 10), cornerRadius: 18), with: .color(.walnut))
            l.fill(Path(roundedRect: CGRect(x: body.minX, y: top, width: body.width, height: strip * 0.2), cornerRadius: strip * 0.1), with: .color(Qd.C(0x7a5536)))
            l.fill(Path(roundedRect: CGRect(x: body.minX + 14, y: y0 - 9, width: body.width - 28, height: 4), cornerRadius: 2), with: .color(Qd.C(0xe0b63c)))
        }
        // 소리 등 세 개(지금 소리에 불이 켜진다)
        for j in 0..<3 {
            let lx = x0 + strip * 0.5 + Double(j) * strip * 0.5, ly = top + strip * 0.54, on = j == mode
            ctx.fill(ellipsePath(lx, ly, strip * 0.14, strip * 0.14), with: .color(Qd.C(0x3a2618)))
            if on { Qd.glow(ctx, lx, ly, strip * 0.4, .mustard, 0.5 + 0.1 * sin(T * 3)) }
            ctx.fill(ellipsePath(lx, ly, strip * 0.1, strip * 0.1), with: .color(on ? Qd.C(0xffe08a) : Qd.C(0x7a5536)))
        }
        // 건반
        for i in 0..<8 {
            let d = clamp(dip[i].x, -0.3, 1.3), dy = d * 7
            let wave = idle > 5 ? max(0, sin(T * 2.4 - Double(i) * 0.7)) : 0          // 한동안 안 치면 건반 색 딱지가 차례로 반짝
            let r = CGRect(x: x0 + kw * Double(i) + 2.5, y: y0 + dy, width: kw - 5, height: y1 - y0 - 8)
            let cap = Color(hex: Self.caps[i])
            ctx.fill(Path(roundedRect: CGRect(x: r.minX, y: y0 + 8, width: r.width, height: r.height), cornerRadius: 10), with: .color(Qd.C(0xc4b596)))
            ctx.fill(Path(roundedRect: r, cornerRadius: 10), with: .color(Qd.C(0xfbf6ea)))
            ctx.fill(Path(roundedRect: r, cornerRadius: 10), with: .color(cap.opacity(0.1 + 0.3 * clamp(d, 0, 1))))
            ctx.fill(Path(CGRect(x: r.minX, y: r.minY, width: r.width, height: 14)), with: .linearGradient(Gradient(colors: [.black.opacity(0.16), .black.opacity(0)]), startPoint: CGPoint(x: 0, y: r.minY), endPoint: CGPoint(x: 0, y: r.minY + 14)))
            let cr = kw * (0.3 + 0.04 * wave), cy = r.maxY - kw * 0.5
            ctx.fill(ellipsePath(r.midX, cy + 2.5, cr, cr), with: .color(Color(hex: Self.capsD[i])))
            ctx.fill(ellipsePath(r.midX, cy, cr, cr), with: .color(cap))
            ctx.fill(ellipsePath(r.midX - cr * 0.3, cy - cr * 0.38, cr * 0.3, cr * 0.16, -0.5), with: .color(.white.opacity(0.4 + 0.4 * wave)))
        }
        // 소리 바꾸는 단추
        let b = btn
        Qd.button(ctx, b.x, b.y, r: b.r, since: btnT, t: T) { d in
            switch self.mode {
            case 1: d.dome(0, 0.3, 0.48, 0.72, .mustard); d.r(-0.6, 0.24, 1.2, 0.16, 0.08, .mustard); d.e(0, 0.5, 0.13, 0.13, .coral)
            case 2: d.e(0, 0.05, 0.55, 0.55, .mustard); d.eyes(0, -0.08, 0.2, 0.07); d.p([(-0.12, 0.1), (0.12, 0.1), (0, 0.3)], Qd.C(0xf28a3a)); d.blush(0, 0.12, 0.36)
            default:
                for j in 0..<3 { d.r(-0.6 + Double(j) * 0.41, -0.45, 0.38, 0.9, 0.06, .white) }
                for j in 0..<2 { d.r(-0.33 + Double(j) * 0.41, -0.45, 0.25, 0.52, 0.04, .ink) }
            }
        }
        sparks.draw(ctx)
    }
}

extension Play {
    static let piano = Play(id: "piano", name: "동물 피아노", hint: "건반을 누르면 동물이 폴짝 뛰어요.", make: { PianoPlay() }) { g, t in
        let d = g.pen(50, 88, k: 10), n = Int(t * 2.2) % 4, caps: [Color] = [.coral, .mustard, .sage, .sky]
        d.r(-3.9, -4.3, 7.8, 4.3, 0.5, .walnut); d.r(-3.9, -4.3, 7.8, 0.5, 0.25, Qd.C(0x7a5536))
        for i in 0..<4 {
            let y = -3.2 + (i == n ? 0.18 : 0)
            d.r(-3.5 + Double(i) * 1.77, y, 1.6, 2.9, 0.3, Qd.C(0xfbf6ea)); d.e(-2.7 + Double(i) * 1.77, y + 2.2, 0.42, 0.42, caps[i])
        }
        let a = (t * 2.2).truncatingRemainder(dividingBy: 1), j = Qd.hop(a)
        for (i, kind) in [K.chick, .frog, .bear, .penguin].enumerated() {
            let me = i == n
            g.thing(kind, 23.5 + Double(i) * 17.7, 45 - (me ? j.up * 9 : 0), k: i == 2 ? 8.5 : 10.5, t: t, sx: me ? j.sx : 1, sy: me ? j.sy : 1, shadow: false)
        }
    }
}
