import SwiftUI
import CoreMotion

/// 탬버린과 마라카스: 볕 좋은 잔치 마당. 토끼가 든 탬버린을 톡 치면 북소리와 함께 방울이 찰랑이며 금빛 조각이 튀고,
/// 잡고 이리저리 흔들면 흔드는 세기만큼 방울이 운다. 받침에 꽂힌 마라카스 둘은 집어서 흔들면 창 안의 구슬이
/// 벽에 부딪히는 만큼 차르르 소리가 난다(톡 치기만 해도 구슬이 튄다). 기기를 진짜로 흔들어도 셋 다 함께 울린다.
/// 병아리는 소리가 날 때마다 폴짝 춤춘다.
final class ShakersPlay: ToyModel {
    private struct Bead { var x: Double, y: Double; var vx = 0.0, vy = 0.0 }
    private struct Maraca { var x = QdSpring(), y = QdSpring(), a = QdSpring(); var lvx = 0.0, lvy = 0.0, grab: CGPoint?, off = CGPoint.zero, since = 9.0, beads: [Bead] = [] }
    private static let heads: [UInt32] = [0xe8604a, 0x4fa3dc]
    private static let beadC: [UInt32] = [0xf5c93a, 0xfbf3df, 0x4fb8a0, 0xf28a3a]
    private var clock = Clock(), sparks = Sparks()
    private var W = 0.0, H = 0.0
    private var mar = [Maraca(), Maraca()]
    private var tx = QdSpring(), ty = QdSpring(), tGrab: CGPoint?, tOff = CGPoint.zero, tlv = CGPoint.zero
    private var hit = 9.0, hitAt = CGPoint.zero, jig = [QdSpring](repeating: QdSpring(), count: 6), jingleT = 9.0
    private var fingers: [Int: Int] = [:]                                   // 손가락 → 0·1 마라카스, 2 탬버린
    private var dance = 0.0, hopT = 9.0, joy = 9.0, idle = 0.0, look: CGPoint?, placed = CGSize.zero
    private let motion = CMMotionManager()

    init() {
        guard motion.isDeviceMotionAvailable else { return }               // 시뮬레이터에는 없다
        motion.deviceMotionUpdateInterval = 1 / 60
        motion.startDeviceMotionUpdates()
    }
    deinit { motion.stopDeviceMotionUpdates() }

    // MARK: 자리

    private var pad: Bool { Qi.pad(W, H) }
    private var wide: Bool { Qi.wide(W, H) }
    private var R: Double { pad ? 180 : (wide ? min(H * 0.27, 150) : min(W * 0.33, 150)) }       // 탬버린 반지름
    private var hr: Double { pad ? 72 : (wide ? 44 : min(W * 0.135, 56)) }                       // 마라카스 머리 반지름
    private var len: Double { hr * 2 }
    private var tHome: CGPoint { CGPoint(x: W * (wide && !pad ? 0.3 : 0.5), y: H * (pad ? 0.38 : (wide ? 0.63 : 0.41))) }
    private func mHome(_ i: Int) -> CGPoint {
        if pad { return CGPoint(x: W * (i == 0 ? 0.3 : 0.7), y: H * 0.68) }
        return wide ? CGPoint(x: W * (i == 0 ? 0.62 : 0.84), y: H * 0.42) : CGPoint(x: W * (i == 0 ? 0.24 : 0.76), y: H * 0.7)
    }
    private var floorY: Double { mHome(0).y + hr * 0.8 + len + hr * 0.1 }
    private var chick: (x: Double, y: Double, k: Double) { ((mHome(0).x + mHome(1).x) / 2, floorY + hr * 0.15, pad ? 50 : (wide ? 30 : 34)) }
    private var rin: Double { hr * 0.6 }                                                         // 구슬이 구르는 창 반지름

    private func place() {
        let t = tHome; tx = QdSpring(x: t.x); ty = QdSpring(x: t.y)
        for i in 0..<2 {
            let h = mHome(i); mar[i].x = QdSpring(x: h.x); mar[i].y = QdSpring(x: h.y); mar[i].grab = nil
            mar[i].beads = (0..<9).map { j -> Bead in
                let col = Double(j % 4), row = Double(j / 4)
                return Bead(x: (col - 1.5) * hr * 0.24 + row * hr * 0.05, y: rin * 0.6 - row * hr * 0.22)
            }
        }
        fingers = [:]; tGrab = nil
    }

    // MARK: 흐름

    func tick(_ date: Date, _ size: CGSize) {
        W = size.width; H = size.height
        guard W > 0 else { return }
        if size != placed { placed = size; place() }
        let dt = clock.step(date); sparks.tick(dt)
        hit += dt; jingleT += dt; hopT += dt; joy += dt; idle += dt; dance *= exp(-dt * 1.6)
        guard dt > 0 else { return }
        var dev = CGPoint.zero                                             // 기기를 흔든 가속도(px/s²)
        if let m = motion.deviceMotion { dev = CGPoint(x: m.userAcceleration.x * 2600, y: -m.userAcceleration.y * 2600) }
        let demo = Qi.demo == 1
        // 마라카스: 손가락을 따라가고, 구슬은 머리가 움직이는 반대쪽으로 쏠려 벽에 부딪힌다
        for i in 0..<2 {
            let h = mHome(i), held = mar[i].grab != nil || (demo && i == 0)
            var to = h
            if let g = mar[i].grab { to = CGPoint(x: g.x + mar[i].off.x, y: g.y + mar[i].off.y) }
            if demo, i == 0 { to = CGPoint(x: h.x + sin(clock.T * 15) * hr * 0.9, y: h.y - hr * 1.2 + cos(clock.T * 11) * hr * 0.3) }
            mar[i].x.step(to.x, dt, k: held ? 700 : 150, c: held ? 40 : 13); mar[i].y.step(to.y, dt, k: held ? 700 : 150, c: held ? 40 : 13)
            mar[i].a.step(clamp(-mar[i].x.v * 0.0011, -0.6, 0.6), dt, k: 160, c: 12)
            let ax = clamp((mar[i].x.v - mar[i].lvx) / dt, -30000, 30000) + dev.x, ay = clamp((mar[i].y.v - mar[i].lvy) / dt, -30000, 30000) + dev.y
            mar[i].lvx = mar[i].x.v; mar[i].lvy = mar[i].y.v; mar[i].since += dt
            var impact = 0.0
            let lim = rin - hr * 0.11
            var bs = mar[i].beads
            let n = bs.count, two = hr * 0.22
            for j in 0..<n {
                bs[j].vx = (bs[j].vx - ax * 0.8 * dt) * exp(-dt * 2.2); bs[j].vy = (bs[j].vy + (1100 - ay * 0.8) * dt) * exp(-dt * 2.2)
                bs[j].x += bs[j].vx * dt; bs[j].y += bs[j].vy * dt
            }
            for a in 0..<n { for b in (a + 1)..<n {                         // 구슬끼리는 겹치지 않고 서로 밀어낸다
                let dx = bs[b].x - bs[a].x, dy = bs[b].y - bs[a].y, d = max(0.01, hypot(dx, dy))
                guard d < two else { continue }
                let nx = dx / d, ny = dy / d, push = (two - d) / 2, rv = (bs[b].vx - bs[a].vx) * nx + (bs[b].vy - bs[a].vy) * ny
                bs[a].x -= nx * push; bs[a].y -= ny * push; bs[b].x += nx * push; bs[b].y += ny * push
                if rv < 0 { bs[a].vx += nx * rv * 0.5; bs[a].vy += ny * rv * 0.5; bs[b].vx -= nx * rv * 0.5; bs[b].vy -= ny * rv * 0.5 }
            } }
            mar[i].beads = bs
            for j in mar[i].beads.indices {
                var b = mar[i].beads[j]
                let d = hypot(b.x, b.y)
                if d > lim {
                    let nx = b.x / d, ny = b.y / d, vn = b.vx * nx + b.vy * ny
                    b.x = nx * lim; b.y = ny * lim
                    if vn > 0 { b.vx -= 1.4 * vn * nx; b.vy -= 1.4 * vn * ny; impact += vn }
                }
                mar[i].beads[j] = b
            }
            if impact > 900, mar[i].since > 0.065 {                         // 차르르(촘촘해도 60ms는 띄운다)
                mar[i].since = 0
                let v = clamp(impact / 9000, 0.1, 0.75)
                S.crunch(v * (i == 0 ? 1 : 0.8)); S.tick(i == 0 ? Int.random(in: 0...2) : Int.random(in: 3...5))
                if v > 0.3 { Haptic.buzz(4) }
                dance = min(1.5, dance + v); idle = 0
                if hopT > 0.5, v > 0.25 { hopT = 0 }
            }
        }
        // 탬버린
        let th = tHome, tHeld = tGrab != nil
        var tt = th
        if let g = tGrab { tt = CGPoint(x: clamp(g.x + tOff.x, th.x - R * 0.6, th.x + R * 0.6), y: clamp(g.y + tOff.y, th.y - R * 0.5, th.y + R * 0.5)) }
        tx.step(tt.x, dt, k: tHeld ? 600 : 170, c: tHeld ? 36 : 12); ty.step(tt.y, dt, k: tHeld ? 600 : 170, c: tHeld ? 36 : 12)
        let acc = hypot((tx.v - tlv.x) / dt + dev.x, (ty.v - tlv.y) / dt + dev.y)
        tlv = CGPoint(x: tx.v, y: ty.v)
        if acc > 2600, jingleT > 0.075 { jingle(clamp(acc / 16000, 0.15, 0.8)) }
        if demo, hit > 0.55 { strike(CGPoint(x: th.x + R * 0.3, y: th.y - R * 0.1), 0.9) }
        for i in 0..<6 { jig[i].step(0, dt, k: 300, c: 5) }
    }

    /// 방울이 찰랑
    private func jingle(_ v: Double) {
        jingleT = 0; idle = 0
        S.glass(3300 + Double.random(in: -400...500), v * 0.5); S.tick(Int.random(in: 3...5)); S.crunch(v * 0.25)
        for i in 0..<6 { jig[i].v += Double.random(in: -1...1) * 26 * v }
        dance = min(1.5, dance + v * 0.7)
        if v > 0.35 { Haptic.buzz(4); if hopT > 0.5 { hopT = 0 } }
        let a = Double.random(in: 0...TAU)
        sparks.add(0, tx.x + cos(a) * R, ty.x + sin(a) * R, vx: cos(a) * 120, vy: sin(a) * 120 - 60, life: 0.5, c: Qi.C(Qi.goldL), size: 0.6)
    }
    /// 북 가죽을 톡: 북소리 + 방울 + 튀는 금빛 조각
    private func strike(_ p: CGPoint, _ v: Double) {
        hit = 0; hitAt = CGPoint(x: p.x - tx.x, y: p.y - ty.x)
        let edge = min(1, hypot(hitAt.x, hitAt.y) / R)
        S.drum(190 + edge * 90, v * (1 - edge * 0.5)); S.cymbal(0.16 * v); jingle(v)
        Haptic.buzz(8); hopT = 0
        for j in 0..<6 {
            let a = Double(j) / 6 * TAU + 0.5
            sparks.add(3, tx.x + cos(a) * R * 0.95, ty.x + sin(a) * R * 0.95, vx: cos(a) * 190, vy: sin(a) * 190 - 150, life: 0.7, c: Qi.C(j % 2 == 0 ? Qi.gold : Qi.goldL), size: 1.3)
        }
        sparks.add(0, p.x, p.y, vy: -120, life: 0.5, c: .white, size: 0.8)
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        guard W > 0 else { return }
        switch phase {
        case .began:
            look = p; idle = 0
            for i in 0..<2 {
                let x = mar[i].x.x, y = mar[i].y.x
                if abs(p.x - x) < max(44, hr * 1.25), p.y > y - hr * 1.35, p.y < y + hr * 0.8 + len + 12, !fingers.values.contains(i) {
                    fingers[id] = i; mar[i].grab = p; mar[i].off = CGPoint(x: x - p.x, y: y - p.y - hr * 0.25)      // 살짝 들린다
                    for j in mar[i].beads.indices { mar[i].beads[j].vx += Double.random(in: -1...1) * 520; mar[i].beads[j].vy -= Double.random(in: 300...700) }
                    S.wood(PENTA[i == 0 ? 3 : 5], 0.3); Haptic.buzz(5); return
                }
            }
            if hypot(p.x - tx.x, p.y - ty.x) < R * 1.12 {
                strike(p, 0.9)
                if !fingers.values.contains(2) { fingers[id] = 2; tGrab = p; tOff = CGPoint(x: tx.x - p.x, y: ty.x - p.y) }
                return
            }
            let c = chick
            if hypot(p.x - c.x, p.y - (c.y - c.k * 0.6)) < 50 { hopT = 0; dance = 1.5; S.pop(); S.glass(PENTA[8], 0.35); Haptic.buzz(5); sparks.hearts(c.x, c.y - c.k * 1.6, n: 1); return }
            if hypot(p.x - tx.x, p.y - (ty.x - R * 1.2)) < R * 0.5 { joy = 0; N2.voice(1, 1, 0.5); Haptic.buzz(5); sparks.hearts(tx.x, ty.x - R * 1.6, n: 2); return }
            S.tick(Int.random(in: 0...5)); Haptic.buzz(3); sparks.add(0, p.x, p.y, vy: -90, life: 0.6, c: .white, size: 0.7)
        case .moved:
            look = p
            guard let k = fingers[id] else { return }
            if k == 2 { tGrab = p } else { mar[k].grab = p }
        case .ended:
            if let k = fingers[id] { if k == 2 { tGrab = nil } else { mar[k].grab = nil } }
            fingers[id] = nil
            if fingers.isEmpty { look = nil }
        }
    }

    // MARK: 그림

    private func tambourine(_ ctx: GraphicsContext, _ T: Double) {
        let R = R, sq = Qi.wob(hit, speed: 30, fade: 8) * 0.06, hint = idle > 5 ? 0.5 + 0.5 * sin(T * 3) : 0
        var g = ctx; g.translateBy(x: tx.x, y: ty.x); g.rotate(by: .radians(clamp(tx.v * 0.0004, -0.3, 0.3) + sin(T * 1.2) * 0.02)); g.scaleBy(x: 1 + sq, y: 1 - sq)
        if hint > 0 { Qd.glow(g, 0, 0, R * 1.35, .white, 0.25 * hint) }
        g.volume(CGRect(x: -R, y: -R, width: R * 2, height: R * 2)) { l in
            Qb.solid(l, ellipsePath(0, 0, R, R), 0xd99a55, shade: 0.9)                               // 나무 테
            l.stroke(ellipsePath(0, 0, R * 0.93, R * 0.93), with: .color(Qi.C(0xf0c080, 0.6)), lineWidth: R * 0.03)
            for i in 0..<6 {                                                                         // 방울 자리와 방울 두 닢
                var s = l; s.rotate(by: .radians(Double(i) / 6 * TAU + 0.52)); s.translateBy(x: R * 0.9, y: 0)
                s.fill(Path(roundedRect: CGRect(x: -R * 0.07, y: -R * 0.19, width: R * 0.14, height: R * 0.38), cornerRadius: R * 0.06), with: .color(Qi.C(0x7a4f28)))
                let j = clamp(jig[i].x, -0.6, 0.6)
                for q in [-1.0, 1.0] {
                    let y = q * R * 0.085 + j * R * 0.07 * q
                    s.fill(ellipsePath(R * 0.008, y + R * 0.008, R * 0.064, R * 0.08, j * q), with: .color(Qi.C(Qi.goldD)))
                    s.fill(ellipsePath(0, y, R * 0.06, R * 0.076, j * q), with: .color(Qi.C(Qi.gold)))
                    s.fill(ellipsePath(-R * 0.015, y - R * 0.02, R * 0.025, R * 0.035, j * q), with: .color(Qi.C(Qi.goldL)))
                }
            }
        }
        // 북 가죽: 친 자리가 살짝 꺼졌다가 돌아온다
        let skin = ellipsePath(0, 0, R * 0.79, R * 0.79)
        g.fill(skin, with: .radialGradient(Gradient(colors: [Qi.C(0xfffaf0), Qi.C(0xf6e7cb)]), center: CGPoint(x: -R * 0.2, y: -R * 0.25), startRadius: R * 0.1, endRadius: R * 0.95))
        var k = g; k.clip(to: skin)
        k.stroke(ellipsePath(0, R * 0.03, R * 0.79, R * 0.79), with: .color(Qi.C(0x8a5a2c, 0.25)), lineWidth: R * 0.05)
        for i in 0..<8 {                                                                             // 가죽에 그린 해 무늬
            let a = Double(i) / 8 * TAU + 0.2
            k.fill(ellipsePath(cos(a) * R * 0.5, sin(a) * R * 0.5, R * 0.1, R * 0.045, a), with: .color(Qi.C([0xe8604a, 0xf5c93a, 0x4fb8a0, 0x4fa3dc][i % 4], 0.5)))
        }
        k.stroke(ellipsePath(0, 0, R * 0.3, R * 0.3), with: .color(Qi.C(0xe8604a, 0.4)), lineWidth: R * 0.035)
        if hit < 0.5 {
            let e = hit / 0.5
            k.fill(ellipsePath(hitAt.x, hitAt.y, R * 0.2 * (1 - e), R * 0.2 * (1 - e)), with: .color(Qi.C(0x8a5a2c, 0.18 * (1 - e))))
            k.stroke(ellipsePath(hitAt.x, hitAt.y, R * (0.15 + e * 0.6), R * (0.15 + e * 0.6)), with: .color(Qi.C(0xc99a62, 0.5 * (1 - e))), lineWidth: 3 + 3 * (1 - e))
        }
        k.fill(ellipsePath(-R * 0.3, -R * 0.42, R * 0.3, R * 0.12, -0.6), with: .color(.white.opacity(0.5)))
    }

    private func maraca(_ ctx: GraphicsContext, _ i: Int, _ T: Double) {
        let m = mar[i], hr = hr, len = len, hex = Self.heads[i], lift = m.grab != nil ? 1.06 : 1.0
        let hint = idle > 5 ? max(0, sin(T * 3 - Double(i) * 1.5)) : 0
        var g = ctx; g.translateBy(x: m.x.x, y: m.y.x); g.rotate(by: .radians(m.a.x + sin(T * 1.3 + Double(i) * 2) * 0.02 - hint * 0.06)); g.scaleBy(x: lift, y: lift)
        g.volume(CGRect(x: -hr * 1.1, y: -hr * 1.2, width: hr * 2.2, height: hr * 2 + len)) { l in
            Qb.box(l, CGRect(x: -hr * 0.19, y: hr * 0.7, width: hr * 0.38, height: len + hr * 0.1), hr * 0.19, 0xddb987, grain: true)   // 자루
            for q in [0.25, 0.42] { l.fill(Path(roundedRect: CGRect(x: -hr * 0.21, y: hr * 0.8 + len * q, width: hr * 0.42, height: hr * 0.1), cornerRadius: hr * 0.05), with: .color(Qi.C(hex))) }
            Qb.solid(l, ellipsePath(0, 0, hr, hr * 1.06), hex, shade: 0.9)                             // 머리
            var k = l; k.clip(to: ellipsePath(0, 0, hr, hr * 1.06))
            var zig = Path()
            for j in 0...12 { let x = -hr + Double(j) * hr / 6, y = hr * 0.8 + (j % 2 == 0 ? 0 : -hr * 0.13); if j == 0 { zig.move(to: CGPoint(x: x, y: y)) } else { zig.addLine(to: CGPoint(x: x, y: y)) } }
            k.stroke(zig, with: .color(Qi.C(0xfbf3df, 0.9)), style: StrokeStyle(lineWidth: hr * 0.07, lineJoin: .round))
            k.stroke(zig.offsetBy(dx: 0, dy: -hr * 1.56), with: .color(Qi.C(0xf5c93a, 0.9)), style: StrokeStyle(lineWidth: hr * 0.07, lineJoin: .round))
        }
        // 구슬이 보이는 둥근 창
        let win = ellipsePath(0, 0, rin, rin)
        g.fill(ellipsePath(0, 0, rin + hr * 0.06, rin + hr * 0.06), with: .color(Qb.dark(hex, 0.3)))
        g.fill(win, with: .color(Qi.C(0xfff6e0)))
        var w = g; w.clip(to: win)
        w.fill(ellipsePath(0, rin * 1.1, rin * 1.2, rin * 0.5), with: .color(Qi.C(0xe9d6ac)))
        for (j, b) in m.beads.enumerated() { Qb.ball(w, b.x, b.y, hr * 0.11, Self.beadC[j % 4]) }
        w.stroke(ellipsePath(0, hr * 0.03, rin, rin), with: .color(.black.opacity(0.12)), lineWidth: hr * 0.07)
        g.fill(ellipsePath(-rin * 0.42, -rin * 0.5, rin * 0.3, rin * 0.13, -0.6), with: .color(.white.opacity(0.7)))
        g.fill(ellipsePath(-hr * 0.62, -hr * 0.62, hr * 0.2, hr * 0.09, -0.8), with: .color(.white.opacity(0.4)))
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0, placed.width > 0 else { return }
        if Qi.demo == 99 { Qi.iconSheet(ctx, W, H, clock.T); return }
        let T = clock.T, R = R, hr = hr, fy = floorY, u = min(W, H, 600), hz = pad ? H * 0.5 : (wide ? H * 0.5 : H * 0.56)
        // 잔치 마당: 노을빛 하늘, 모래 언덕, 선인장, 종이 깃발
        Qe.sky(ctx, W, H, 0xfbd9b0, 0xfff1d6, to: hz)
        if pad || !wide { Qe.sun(ctx, W * 0.84, H * (pad ? 0.17 : 0.2), pad ? 44 : 26, t: T) }
        Qe.hill(ctx, W, H, y: hz - u * 0.04, amp: u * 0.05, len: u * 0.5, phase: 0.6, Qi.C(0xf6cf9c))
        Qe.hill(ctx, W, H, y: hz + u * 0.02, amp: u * 0.03, len: u * 0.34, phase: 3.2, Qi.C(0xf8dcae), Qi.C(0xf3cf98))
        for (i, q) in (pad ? [(0.08, 1.0), (0.93, 0.8), (0.2, 0.55)] : (wide ? [(0.05, 0.8), (0.52, 0.6)] : [(0.08, 0.8), (0.93, 0.65)])).enumerated() {
            ctx.thing(.cactus, W * q.0, hz + u * (0.05 + 0.02 * Double(i)), k: (pad ? 70 : 44) * q.1, t: T + Double(i))
        }
        Qb.bunting(ctx, CGPoint(x: -20, y: H * 0.085), CGPoint(x: W + 20, y: H * 0.085), sag: pad ? 46 : H * 0.03, n: pad ? 17 : (wide ? 15 : 9), size: pad ? 34 : 22, T: T, colors: [Qb.coral, Qb.mustard, Qb.sage, Qb.pink, Qb.sky])
        // 깔개와 마라카스 받침
        let mx = (mHome(0).x + mHome(1).x) / 2, span = mHome(1).x - mHome(0).x
        Qe.rug(ctx, mx, fy + hr * 0.5, span * 0.5 + hr * 2.1, hr * (pad ? 1.0 : 0.75), Qi.C(0xe8604a), Qi.C(0xfbe3b0))
        for i in 0..<2 {
            let h = mHome(i), base = CGRect(x: h.x - hr * 0.75, y: fy - hr * 0.2, width: hr * 1.5, height: hr * 0.45)
            Qe.shadow(ctx, h.x, base.maxY + 3, hr * 0.9, o: 0.1)
            Qe.wood(ctx, base, radius: hr * 0.14, .beech, under: 5)
            ctx.fill(ellipsePath(h.x, base.minY + hr * 0.1, hr * 0.3, hr * 0.08), with: .color(Qi.C(0x8a6238)))
        }
        // 병아리(넓은 화면에서는 친구들도): 소리가 나면 춤춘다
        let c = chick, d = min(1, dance), hp = Qd.hop(min(1, hopT / 0.45))
        ctx.thing(.chick, c.x + sin(T * 9) * d * c.k * 0.2, c.y - hp.up * c.k * 0.9 - abs(sin(T * 9)) * d * c.k * 0.2, k: c.k, t: T, sx: hp.sx, sy: hp.sy)
        if pad {
            for (j, q) in [(2, 0.14), (9, 0.86)].enumerated() {
                N2.buddy(ctx, q.0, W * q.1, fy + hr * 0.9, r: 44, T: T, look: N2.look(CGPoint(x: W * q.1, y: fy - 60), look, reach: 300), joy: d > 0.4 ? 1 : 0, wave: d > 0.5 ? 0.6 : 0,
                         hop: abs(sin(T * 8 + Double(j) * 1.6)) * d * 0.35, seed: Double(j) * 2 + 1)
            }
        }
        // 탬버린을 든 토끼
        let rr = R * 0.34, hx = tx.x, hy = ty.x - R * 1.1, bob = abs(sin(T * 9)) * d * rr * 0.12
        N2.head(ctx, 1, hx, hy - bob, r: rr, T: T, look: N2.look(CGPoint(x: hx, y: hy), look, reach: 240), mouth: joy < 0.5 || hit < 0.25 ? 0.6 : 0, joy: d > 0.45 || joy < 0.8 ? 1 : 0, tilt: clamp(tx.v * 0.0005, -0.25, 0.25) + sin(T * 7) * d * 0.05, seed: 3)
        tambourine(ctx, T)
        for s in [-1.0, 1.0] {                                               // 테를 잡은 앞발
            let a = -.pi / 2 + s * 0.62, px = tx.x + cos(a) * R * 0.98, py = ty.x + sin(a) * R * 0.98
            ctx.fill(ellipsePath(px, py + 2, rr * 0.34, rr * 0.27, s * 0.5), with: .color(shade(N2.furs[1], -0.16)))
            ctx.fill(ellipsePath(px, py, rr * 0.32, rr * 0.25, s * 0.5), with: .color(Color(hex: N2.furs[1])))
        }
        for i in 0..<2 { maraca(ctx, i, T) }
        sparks.draw(ctx)
    }
}

extension Play {
    static let shakers = Play(id: "shakers", name: "탬버린과 마라카스", hint: "탬버린을 치고 마라카스를 흔들어요.", make: { ShakersPlay() }) { g, t in
        // 찰랑이는 탬버린과 까딱이는 마라카스
        let j = sin(t * 9) * (sin(t * 1.5) > 0 ? 1.0 : 0.15)
        var m = g; m.translateBy(x: 74, y: 80); m.rotate(by: .radians(0.35 + j * 0.16))
        let q = Pen(g: m, k: 1)
        q.r(-2.4, -32, 4.8, 32, 2.4, .beech); q.e(0, -42, 13, 14, .sky); q.e(0, -42, 7.5, 7.5, Qi.C(0xfff6e0))
        for (i, c) in [Color.mustard, .coral, .sage].enumerated() { q.e(-3.5 + Double(i) * 3.5 + j * 2, -39 + Double(i % 2) * 1.5, 1.9, 1.9, c) }
        var b = g; b.translateBy(x: 38, y: 55); b.rotate(by: .radians(-0.2 + j * 0.07))
        let d = Pen(g: b, k: 1)
        d.e(0, 0, 29, 29, Qi.C(0xd99a55)); d.e(0, 0, 22.5, 22.5, Qi.C(0xfbf3df)); d.e(-7, -9, 8, 3.5, .white.opacity(0.6), -0.6)
        g.stroke(ellipsePath(38, 55, 9, 9), with: .color(Color.coral.opacity(0.45)), lineWidth: 1.6)
        for i in 0..<6 {
            let a = Double(i) / 6 * TAU + 0.5, w = j * 0.35 * (i % 2 == 0 ? 1 : -1)
            d.e(cos(a) * 25.8, sin(a) * 25.8, 3.6, 4.8, Qi.C(0x7a4f28), a); d.e(cos(a + w * 0.12) * 25.8, sin(a + w * 0.12) * 25.8, 2.6, 3.6, Qi.C(Qi.gold), a + w)
        }
    }
}
