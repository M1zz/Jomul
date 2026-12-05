import SwiftUI

/// 잠자리 잡기 — 부들 우거진 연못가 풀밭 위를 잠자리들이 맴돌다 휙휙 옮겨 다닌다. 손가락을 대면 잠자리채가 따라오고,
/// 채 테두리를 잠자리 위로 씌우면 그물 속에 쏙 잡힌다. 그대로 끌어 채집통에 가져가면 통 안으로 폴짝.
/// 통 뚜껑을 톡 치면 모은 잠자리가 한꺼번에 날아오른다. 다 모아서 날려 보내면 해가 기울고 잠자리가 한 마리 는다.
final class DragonflyPlay: ToyModel {
    private struct Fly { var x: Double, y: Double, tx: Double, ty: Double, ph: Double, c: Int
        var a = 0.0, wait = 0.5, st = 0, t = 0.0, fx = 0.0, fy = 0.0 }          // st: 0 날아다님, 1 그물 속, 2 통으로 폴짝, 3 통 속, 4 풀려나 날아오름
    private static let skies: [(sky: (UInt32, UInt32), far: UInt32, near: UInt32, c0: UInt32, c1: UInt32, water: UInt32)] = [
        ((0xbfe3f2, 0xf4f6e4), 0xcbe8c4, 0xb2deaa, 0xbde6ae, 0x96d69c, 0x9fd8e8),
        ((0xf7c9a4, 0xfdeccb), 0xe3d2a8, 0xc9d79a, 0xcfe2a0, 0xa6cf8e, 0xbcd3ea),
        ((0x55639c, 0xd9b9d0), 0x8f9cc0, 0x7fa9a0, 0x8cc4a0, 0x6aa88c, 0x8f9fd0)]
    private var clock = Clock(), sparks = Sparks(), pal = QeFriend(.bunny, hat: 3, tint: .sage)
    private var W = 0.0, H = 0.0, started = false
    private var flies: [Fly] = [], round = 0, winT = -1.0
    private var nx = QbSpring(), ny = QbSpring(), bx = QbSpring(), by = QbSpring(), swing = QbSpring(0.3), lid = QbSpring()
    private var finger: Int?, used = false, to = CGPoint.zero, swoosh = 0.0, lidT = 9.0, boxT = 9.0, netT = 9.0, idle = 0.0

    private var u: Double { Qe.unit(W, H) }
    private var wide: Bool { Qg.wide(W, H) }
    private var pad: Bool { Qe.pad(W, H) }
    private var hz: Double { H * (wide ? 0.34 : 0.3) }
    private var R: Double { clamp(u * 0.115, 44, 62) }                       // 잠자리채 테두리
    private var fs: Double { clamp(u * 0.062, 24, 32) }                      // 잠자리 크기
    private var zone: CGRect { CGRect(x: W * 0.1, y: H * 0.15, width: W * 0.8, height: H * (wide ? 0.4 : 0.5)) }
    private var box: (x: Double, y: Double, w: Double, h: Double) { let w = clamp(u * 0.32, 124, 176); return (wide ? W * 0.86 : W * 0.7, H * (wide ? 0.93 : 0.93), w, w * 0.74) }
    private var k: Double { clamp(u * 0.09, 30, 44) }
    private var palAt: (x: Double, y: Double) { (box.x - box.w * 0.5 - k * 1.5, H * 0.965) }
    private var rest: CGPoint { wide ? CGPoint(x: W * 0.5, y: H * 0.5) : CGPoint(x: W * (pad ? 0.2 : 0.17), y: H * (pad ? 0.74 : 0.7)) }   // 처음에 채가 꽂혀 있는 자리
    private var full: Bool { !flies.isEmpty && flies.allSatisfy { $0.st == 3 } }

    private func perch() -> (Double, Double) { let z = zone; return (Double.random(in: Double(z.minX)...Double(z.maxX)), Double.random(in: Double(z.minY)...Double(z.maxY))) }
    private func spawn(_ i: Int, edge: Bool) {
        let p = perch()
        flies.append(Fly(x: edge ? -60 : p.0, y: p.1, tx: p.0, ty: p.1, ph: Double(i) * 1.7, c: i % 5, wait: Double(i) * 0.3))
    }
    private func inBox(_ f: Fly, _ T: Double) -> CGPoint {
        let b = box, i = Int((f.ph / 1.7).rounded()), col = Double(i % 3) - 1, row = Double((i / 3) % 3) - (flies.count > 3 ? 0.5 : 0)
        return CGPoint(x: b.x + col * b.w * 0.24 + sin(T * 1.3 + f.ph) * b.w * 0.05, y: b.y - b.h * 0.52 + row * b.h * 0.26 + cos(T * 1.9 + f.ph * 2) * b.h * 0.05)
    }
    /// 뚜껑을 열어 모두 날려 보낸다
    private func release() {
        let n = flies.filter { $0.st == 3 }.count, b = box
        lid.v = -9; lidT = 0; boxT = 0; Haptic.buzz(n > 0 ? 10 : 4); S.click(true)
        guard n > 0 else { S.wood(PENTA[4], 0.4); return }
        let all = full
        var j = 0
        for i in flies.indices where flies[i].st == 3 {
            let p = perch(), q = inBox(flies[i], clock.T)
            flies[i].st = 4; flies[i].t = -Double(j) * 0.07; flies[i].fx = Double(q.x); flies[i].fy = Double(q.y); flies[i].tx = p.0; flies[i].ty = p.1
            let note = PENTA[min(9, 2 + j)]; DispatchQueue.main.asyncAfter(deadline: .now() + Double(j) * 0.07) { S.glass(note, 0.5) }
            j += 1
        }
        pal.gasp(); sparks.burst(b.x, b.y - b.h, n: 12, kind: 0, speed: 260)
        if all { winT = 0; Cheer.win(&sparks, b.x, b.y - b.h * 1.2); pal.cheer() }
    }

    func tick(_ date: Date, _ size: CGSize) {
        W = Double(size.width); H = Double(size.height)
        if !started {
            started = true
            for i in 0..<(pad ? 6 : 4) { spawn(i, edge: false) }
                        if Qe.demo == 1 { used = true; flies[0].st = 1; flies[1].st = 3; to = CGPoint(x: W * 0.52, y: H * 0.5); nx.x = W * 0.52; ny.x = H * 0.5; finger = -9; swing.x = -0.2 }   // (확인용) 한 마리 잡아 옮기는 중
            if Qe.demo == 2 { for i in flies.indices { flies[i].st = 3 } }                                                                  // (확인용) 통이 가득
            if Qe.demo == 3 { round = 1; for i in flies.indices { flies[i].st = 3 }; release() }                                             // (확인용) 날려 보내는 중
        }
        let dt = clock.step(date), T = clock.T; sparks.tick(dt); pal.tick(dt)
        lidT += dt; boxT += dt; netT += dt; swoosh += dt; idle += dt
        if Qe.demo == 3 { for i in flies.indices where flies[i].st == 4 { flies[i].t = min(flies[i].t, 0.45) }; lidT = min(lidT, 0.4) }
        // 잠자리채: 손가락을 살짝 늦게 따라오고, 그물 자루는 더 늦게 따라와 출렁인다
        if !used { to = rest; if nx.x == 0 { nx.x = Double(to.x); ny.x = Double(to.y) } }
        to.x = clamp(to.x, 0, W); to.y = clamp(to.y, 0, H)
        nx.step(Double(to.x), dt, k: 420, c: 32); ny.step(Double(to.y), dt, k: 420, c: 32)
        let sp = hypot(nx.v, ny.v)
        swing.step(finger != nil ? clamp(nx.v / 2600, -0.5, 0.5) : 0.3, dt, k: 90, c: 10)
        bx.step(clamp(-nx.v * 0.06, -R, R), dt, k: 110, c: 9); by.step(clamp(-ny.v * 0.05, -R * 0.6, R * 0.5), dt, k: 110, c: 9)
        if sp > 520, swoosh > 0.14 { swoosh = 0; S.squish(min(0.3, sp / 6000)) }
        lid.step(lidT < 1.1 ? 1 : 0, dt, k: 150, c: 11)
        let hx = nx.x, hy = ny.x, b = box, holding = flies.contains { $0.st == 1 }
        pal.watch(finger != nil ? hx : b.x, finger != nil ? hy : b.y - b.h, from: palAt.x, palAt.y, k: k)
        for i in flies.indices {
            switch flies[i].st {
            case 0:
                flies[i].wait -= dt
                if flies[i].wait <= 0 {                                   // 휙, 다른 자리로
                    let p = perch(); flies[i].tx = p.0; flies[i].ty = p.1; flies[i].wait = Double.random(in: 1.4...3.6)
                }
                let dx = flies[i].tx - flies[i].x, dy = flies[i].ty - flies[i].y, d = hypot(dx, dy)
                flies[i].x += dx * min(1, dt * 5); flies[i].y += dy * min(1, dt * 5)
                if d > 12 { var da = atan2(dy, dx) - flies[i].a; while da > .pi { da -= TAU }; while da < -.pi { da += TAU }; flies[i].a += da * min(1, dt * 12) }
                if !holding, finger != nil, winT < 0, hypot(flies[i].x - hx, flies[i].y - hy) < R * 1.05, !flies.contains(where: { $0.st == 1 }) {   // 잡았다
                    flies[i].st = 1; netT = 0; idle = 0; S.pop(); S.glass(PENTA[4 + flies[i].c], 0.6); Haptic.buzz(9); pal.cheer()
                    sparks.burst(hx, hy, n: 8, kind: 0, speed: 150, colors: [.white, Color(hex: 0xfbe07a)])
                }
            case 1:
                flies[i].x = hx + bx.x * 0.5 + sin(T * 17 + flies[i].ph) * 3; flies[i].y = hy + R * 0.62 + by.x * 0.5 + cos(T * 13) * 2; flies[i].a = -Double.pi / 2 + sin(T * 5) * 0.5
                if abs(hx - b.x) < b.w * 0.5 + R * 0.5, hy > b.y - b.h - R * 1.5 { flies[i].st = 2; flies[i].t = 0; flies[i].fx = flies[i].x; flies[i].fy = flies[i].y; lidT = 0.5; S.boing(PENTA[6], 0.35) }
            case 2:                                                      // 그물에서 통으로 폴짝
                flies[i].t += dt / 0.42
                let e = Qe.ease(flies[i].t), q = inBox(flies[i], T)
                flies[i].x = flies[i].fx + (Double(q.x) - flies[i].fx) * e; flies[i].y = flies[i].fy + (Double(q.y) - flies[i].fy) * e - sin(e * .pi) * R * 0.9; flies[i].a = Double.pi / 2
                if flies[i].t >= 1 {
                    flies[i].st = 3; boxT = 0; let n = flies.filter { $0.st == 3 }.count
                    Cheer.good(n); pal.cheer(); sparks.burst(b.x, b.y - b.h * 0.6, n: 6, kind: 0, speed: 130)
                    if full { S.bell(PENTA[9], 0.4); idle = 0 }
                }
            case 3: let q = inBox(flies[i], T); flies[i].a = cos(T * 1.3 + flies[i].ph) > 0 ? 0 : .pi; flies[i].x = Double(q.x); flies[i].y = Double(q.y)
            default:
                flies[i].t += dt / 0.8
                let e = Qe.back(max(0, flies[i].t))
                flies[i].x = flies[i].fx + (flies[i].tx - flies[i].fx) * e; flies[i].y = flies[i].fy + (flies[i].ty - flies[i].fy) * e - sin(clamp(flies[i].t, 0, 1) * .pi) * u * 0.12
                flies[i].a = atan2(flies[i].ty - flies[i].fy - u * 0.2, flies[i].tx - flies[i].fx)
                if flies[i].t >= 1 { flies[i].st = 0; flies[i].wait = Double.random(in: 0.8...2.5) }
            }
        }
        if winT >= 0 {
            winT += dt
            if winT > 2.6, Qe.demo != 3 { winT = -1; round += 1; if flies.count < (pad ? 9 : 6) { spawn(flies.count, edge: true) } }
        }
    }

    // MARK: 그리기

    private func reeds(_ ctx: GraphicsContext, _ x: Double, _ y: Double, _ h: Double, n: Int, seed: Int, dark: Bool = false) {
        let T = clock.T
        for j in 0..<n {
            let f = Qg.rnd(seed * 7 + j, 0.618), ox = (f - 0.5) * h * 0.5, hh = h * (0.6 + Qg.rnd(seed + j, 0.37) * 0.4), sw = sin(T * 1.2 + x * 0.02 + Double(j)) * hh * 0.05, lean = (f - 0.5) * hh * 0.3
            var blade = Path()
            blade.move(to: CGPoint(x: x + ox - 4.5, y: y)); blade.addQuadCurve(to: CGPoint(x: x + ox + lean + sw, y: y - hh), control: CGPoint(x: x + ox - 3 + lean * 0.3, y: y - hh * 0.5))
            blade.addQuadCurve(to: CGPoint(x: x + ox + 4.5, y: y), control: CGPoint(x: x + ox + 5 + lean * 0.3, y: y - hh * 0.5)); blade.closeSubpath()
            ctx.fill(blade, with: .color(Color(hex: dark ? (j % 2 == 0 ? 0x3f9a70 : 0x4aa888) : (j % 2 == 0 ? 0x5fbf7a : 0x74cb8c))))
            if j % 3 == 0 {                                               // 부들 이삭
                let cx = x + ox + lean * 0.7 + sw * 0.8, cy = y - hh * 0.92, cw = clamp(h * 0.06, 7, 11)
                ctx.fill(Path(roundedRect: CGRect(x: cx - 1.5, y: cy - cw * 2.6, width: 3, height: cw * 1.4), cornerRadius: 1.5), with: .color(Color(hex: 0x8a6238)))
                Qe.solid(ctx, Path(roundedRect: CGRect(x: cx - cw / 2, y: cy - cw * 1.5, width: cw, height: cw * 3), cornerRadius: cw / 2), Color(hex: 0x9a6a44), under: 3)
            }
        }
    }

    private func drawScene(_ ctx: GraphicsContext) {
        let T = clock.T, s = u, p = Self.skies[round % 3], ph = round % 3
        Qg.skyHills(ctx, W, H, hz: hz, t: T, sky: p.sky, far: p.far, near: p.near)
        Qe.sun(ctx, W * (wide ? 0.8 : 0.78), hz * (0.42 + Double(ph) * 0.2), clamp(s * 0.065, 24, 40), t: T, face: ph < 2)
        Qg.meadow(ctx, W, H, top: hz, t: T, c0: p.c0, c1: p.c1, tufts: pad ? 26 : 14, flowers: [.white, Color(hex: 0xf7b9c8)])
        // 연못
        let py = hz + H * (wide ? 0.1 : 0.075), prx = min(W * 0.56, 620), pry = H * (wide ? 0.075 : 0.052)
        ctx.fill(ellipsePath(W / 2, py + 4, prx + 6, pry + 5), with: .color(Qb.dark(p.c1, 0.14)))
        ctx.fill(ellipsePath(W / 2, py, prx, pry), with: .linearGradient(Gradient(colors: [Qb.lite(p.water, 0.25), Qb.c(p.water)]), startPoint: CGPoint(x: 0, y: py - pry), endPoint: CGPoint(x: 0, y: py + pry)))
        var g = ctx; g.clip(to: ellipsePath(W / 2, py, prx, pry))
        for i in 0..<4 { let f = (T * 0.12 + Double(i) * 0.25).truncatingRemainder(dividingBy: 1); g.fill(Path(roundedRect: CGRect(x: W / 2 - prx + f * prx * 2, y: py - pry * 0.5 + Double(i) * pry * 0.33, width: prx * 0.22, height: 4), cornerRadius: 2), with: .color(.white.opacity(0.4 * sin(f * .pi)))) }
        for (fx, fy, r) in [(-0.55, 0.25, 0.1), (0.3, -0.2, 0.08), (0.62, 0.35, 0.09)] {
            let d = ctx.pen(W / 2 + fx * prx, py + fy * pry + sin(T + fx * 9) * 1.5, k: prx * r)
            d.e(0, 0, 1, 0.42, Color(hex: 0x4aa888)); d.e(0, -0.04, 0.9, 0.36, Color(hex: 0x62c184)); d.p([(0, 0), (1.05, -0.2), (1.05, 0.2)], Qb.c(p.water))
            if fx > 0.5 { d.e(-0.2, -0.24, 0.24, 0.2, Color(hex: 0xf7b9c8)); d.e(-0.2, -0.3, 0.12, 0.1, Color(hex: 0xfbe07a)) }
        }
        ctx.thing(.frog, W / 2 - prx * 0.55, py + pry * 0.22, k: clamp(s * 0.04, 15, 22), t: T, flip: true, shadow: false)
        if pad { Qe.bush(ctx, W * 0.9, H * 0.66, 46, c: 0x74cb8c, dark: 0x5fbf7a); ctx.thing(.mushroom, W * 0.12, H * 0.62, k: 20, t: T); ctx.thing(.snail, W * 0.82, H * 0.8, k: 16, t: T); Qe.flower(ctx, W * 0.3, H * 0.86, 20, c: .coral, t: T); Qe.flower(ctx, W * 0.62, H * 0.6, 18, c: Color(hex: 0xfbe07a), t: T) }
        // 연못가 부들
        let rh = clamp(s * 0.3, 110, 180)
        for (i, f) in [-0.98, -0.72, 0.52, 0.86, 1.02].enumerated() { reeds(ctx, W / 2 + f * prx, py + pry * (abs(f) > 0.9 ? 0.5 : 0.95), rh * (0.8 + Qg.rnd(i, 0.4) * 0.3), n: 5, seed: i) }
        if ph == 2 { for i in 0..<9 { let x = Qg.rnd(i, 0.618) * W, y = H * (0.2 + Qg.rnd(i, 0.37) * 0.5) + sin(T + Double(i)) * 8; Qb.glow(ctx, x, y, 12, Color(hex: 0xfff3a0), 0.35 + 0.35 * sin(T * 2 + Double(i) * 1.3)); ctx.fill(ellipsePath(x, y, 2.5, 2.5), with: .color(Color(hex: 0xfffbd0))) } }
    }

    private func drawFly(_ ctx: GraphicsContext, _ f: Fly, scale: Double = 1) {
        let T = clock.T, s = fs * scale, hex = Qb.paints[f.c % 5], hover = f.st == 0 || f.st == 3
        let x = f.x + (hover ? sin(T * 7 + f.ph) * 2.5 : 0), y = f.y + (hover ? cos(T * 5.3 + f.ph) * 2.5 : 0)
        if f.st == 0 || f.st == 4 { ctx.fill(ellipsePath(x + 8, y + s * 2.2, s * 0.7, s * 0.14), with: .color(.black.opacity(0.07))) }
        var g = ctx; g.translateBy(x: x, y: y); g.rotate(by: .radians(f.a))
        let d = Pen(g: g, k: s), flap = sin(T * 48 + f.ph) * 0.22
        for (i, wx) in [0.12, -0.12].enumerated() { for sg in [-1.0, 1.0] {                // 날개 넉 장
            let w = d.turned(wx, 0, sg * (1.5 + Double(i) * 0.34 + flap * (i == 0 ? 1 : -1)))
            w.e(0.62, 0, 0.62, 0.17, .white.opacity(0.62)); w.e(0.7, 0, 0.44, 0.09, Color(hex: 0xbfe3f2, opacity: 0.6)); w.e(1.08, 0, 0.09, 0.07, Qb.c(hex, 0.7))
        } }
        g.drawLayer { l in
            let q = Pen(g: l, k: s)
            for j in 0..<6 { q.e(-0.34 - Double(j) * 0.25, sin(T * 6 + f.ph + Double(j) * 0.5) * 0.03, 0.17 - Double(j) * 0.014, 0.11 - Double(j) * 0.008, j % 2 == 0 ? Qb.c(hex) : Qb.dark(hex, 0.22)) }
            q.e(-0.02, 0, 0.3, 0.2, Qb.c(hex)); q.e(-0.06, -0.06, 0.16, 0.07, .white.opacity(0.3))
            q.e(0.36, 0, 0.2, 0.2, Qb.dark(hex, 0.12))
            for sg in [-1.0, 1.0] { q.e(0.44, sg * 0.14, 0.13, 0.13, Color(hex: 0xfdfdfb)); q.e(0.47, sg * 0.15, 0.085, 0.085, .ink); q.e(0.45, sg * 0.15 - 0.03, 0.03, 0.03, .white) }
        }
    }

    private func drawBox(_ ctx: GraphicsContext) {
        let T = clock.T, b = box, sq = Qe.squash(boxT, amp: 0.07), w = b.w * (1 - sq * 0.5), h = b.h * (1 + sq), x0 = b.x - w / 2, y0 = b.y - h
        if full { Qe.glow(ctx, b.x, y0 - 6, w * 0.7, .mustard, t: T, o: 0.75) }
        Qe.shadow(ctx, b.x, b.y + 3, w * 0.62)
        let win = CGRect(x: x0 + 12, y: y0 + 12, width: w - 24, height: h - 24)
        ctx.volume(CGRect(x: x0, y: y0, width: w, height: h)) { l in
            for sx in [0.14, 0.86] { l.fill(Path(roundedRect: CGRect(x: x0 + w * sx - 7, y: b.y - 6, width: 14, height: 12), cornerRadius: 5), with: .color(Color(hex: 0x9a744a))) }
            Qe.wood(l, CGRect(x: x0, y: y0, width: w, height: h), radius: 14, .beech, under: 6)
            l.fill(Path(roundedRect: win, cornerRadius: 9), with: .linearGradient(Gradient(colors: [Color(hex: 0xf2f9e6), Color(hex: 0xdcefd0)]), startPoint: CGPoint(x: 0, y: win.minY), endPoint: CGPoint(x: 0, y: win.maxY)))
        }
        var g = ctx; g.clip(to: Path(roundedRect: win, cornerRadius: 9))
        let lf = g.pen(Double(win.minX) + 14, Double(win.maxY), k: h * 0.36)                 // 통 속 풀잎
        for a in [-0.4, 0.1, 0.6] { lf.turned(0, 0, a + sin(T * 1.4) * 0.04).e(0, -0.6, 0.16, 0.62, Color(hex: 0x74cb8c)) }
        for f in flies where f.st == 3 { drawFly(g, f, scale: 0.72) }
        var mesh = Path()                                                                    // 촘촘한 그물 창
        var mx = Double(win.minX) + 11; while mx < Double(win.maxX) - 4 { mesh.addRect(CGRect(x: mx, y: Double(win.minY), width: 2, height: Double(win.height))); mx += 11 }
        var my = Double(win.minY) + 11; while my < Double(win.maxY) - 4 { mesh.addRect(CGRect(x: Double(win.minX), y: my, width: Double(win.width), height: 2)); my += 11 }
        g.fill(mesh, with: .color(.white.opacity(0.55)))
        g.fill(Path(CGRect(x: win.minX, y: win.minY, width: win.width, height: 6)), with: .color(.black.opacity(0.07)))
        // 뚜껑: 왼쪽 경첩을 축으로 열린다
        var lg = ctx; lg.translateBy(x: x0 - 6, y: y0 + 2); lg.rotate(by: .radians(-lid.x * 0.75))
        let lw = w + 12, bounce = full ? abs(sin(T * 4)) * 4 : 0
        lg.volume(CGRect(x: 0, y: -30, width: lw, height: 34)) { l in
            Qe.wood(l, CGRect(x: 0, y: -16 - bounce, width: lw, height: 16), radius: 8, Color(hex: 0xc99a62), grain: false, under: 4)
            Qb.ball(l, lw / 2, -24 - bounce, 11, full ? Qb.mustard : Qb.coral)
        }
    }

    private func drawNet(_ ctx: GraphicsContext) {
        let x = nx.x, y = ny.x, r = R * (1 + Qe.squash(netT, amp: 0.1)), a = swing.x, T = clock.T
        let tip = CGPoint(x: x + bx.x, y: y + r * 1.55 + by.x), grip = CGPoint(x: x + sin(a) * r * 3.3, y: y + cos(a) * r * 3.3), neck = CGPoint(x: x + sin(a) * r * 0.78, y: y + cos(a) * r * 0.78)
        if finger == nil { Qe.shadow(ctx, Double(grip.x) - r * 0.2, Double(grip.y), r * 0.7, o: 0.08) }
        var handle = Path(); handle.move(to: neck); handle.addLine(to: grip)
        ctx.stroke(handle.offsetBy(dx: 0, dy: 3), with: .color(.black.opacity(0.12)), style: StrokeStyle(lineWidth: 11, lineCap: .round))
        ctx.stroke(handle, with: .color(Color(hex: 0xc99a62)), style: StrokeStyle(lineWidth: 11, lineCap: .round))
        ctx.stroke(handle.offsetBy(dx: -2.5, dy: 0), with: .color(.white.opacity(0.25)), style: StrokeStyle(lineWidth: 3, lineCap: .round))
        var bag = Path()
        bag.move(to: CGPoint(x: x - r, y: y)); bag.addQuadCurve(to: tip, control: CGPoint(x: x - r * 0.95 + bx.x * 0.5, y: y + r * 1.25)); bag.addQuadCurve(to: CGPoint(x: x + r, y: y), control: CGPoint(x: x + r * 0.95 + bx.x * 0.5, y: y + r * 1.25)); bag.closeSubpath()
        ctx.fill(ellipsePath(x, y, r, r * 0.8), with: .color(.white.opacity(0.2)))
        ctx.fill(bag, with: .color(.white.opacity(0.42)))
        for f in flies where f.st == 1 { drawFly(ctx, f, scale: 0.9) }
        var mesh = Path()
        for j in 1..<6 { let q = Double(j) / 6; mesh.move(to: CGPoint(x: x - r + q * r * 2, y: y + sin(q * .pi) * r * 0.2)); mesh.addQuadCurve(to: tip, control: CGPoint(x: x + (q - 0.5) * r * 1.7 + bx.x * 0.5, y: y + r * 1.1)) }
        for q in [0.4, 0.75] { mesh.move(to: CGPoint(x: x - r * (1 - q * 0.6) + bx.x * q * 0.5, y: y + r * q * 1.1)); mesh.addQuadCurve(to: CGPoint(x: x + r * (1 - q * 0.6) + bx.x * q * 0.5, y: y + r * q * 1.1), control: CGPoint(x: x + bx.x * q, y: y + r * (q * 1.1 + 0.34))) }
        ctx.stroke(mesh, with: .color(.white.opacity(0.75)), style: StrokeStyle(lineWidth: 2, lineCap: .round))
        ctx.stroke(ellipsePath(x, y + 3, r, r * 0.8), with: .color(.black.opacity(0.1)), lineWidth: 8)
        ctx.stroke(ellipsePath(x, y, r, r * 0.8), with: .color(.sage), lineWidth: 8)
        ctx.stroke(ellipsePath(x, y - 1.5, r, r * 0.8), with: .color(.white.opacity(0.3)), lineWidth: 2.5)
        if idle > 6, finger == nil, !full { Qe.glow(ctx, x, y, r * 1.5, .white, t: T, o: 0.5) }
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        drawScene(ctx)
        pal.draw(ctx, palAt.x, palAt.y, k: k, armL: winT >= 0 ? 2.6 : 0.42, armR: winT >= 0 ? 2.6 : full ? 1.9 + sin(clock.T * 5) * 0.2 : 0.42)
        drawBox(ctx)
        for f in flies where f.st == 0 || f.st == 4 || f.st == 2 { drawFly(ctx, f) }
        drawNet(ctx)
        reeds(ctx, W * 0.02, H + 16, clamp(u * 0.42, 150, 260), n: 6, seed: 11, dark: true)                                   // 앞쪽 갈대 숲
        if !wide || pad { reeds(ctx, W * 0.99, H + 16, clamp(u * 0.36, 130, 230), n: 5, seed: 17, dark: true) }
        sparks.draw(ctx)
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        let x = Double(p.x), y = Double(p.y), b = box
        switch phase {
        case .began:
            idle = 0
            if abs(x - b.x) < b.w * 0.5 + 14, y > b.y - b.h - 44, y < b.y + 10, !flies.contains(where: { $0.st == 1 }) || finger != nil { release(); return }   // 통 뚜껑
            if hypot(x - palAt.x, y - (palAt.y - k * 1.4)) < k * 1.6 { pal.cheer(); S.animal(0); Haptic.buzz(5); sparks.hearts(x, y - k, n: 2); return }
            guard finger == nil || finger == -9 else {                    // 다른 손가락: 풀이 사각
                S.squish(0.2); S.glass(PENTA[Int(x / 43) % 5 + 5], 0.2); Haptic.buzz(3)
                sparks.burst(x, y, n: 4, kind: 0, speed: 90, colors: [.white, Color(hex: 0xfbe07a)]); return
            }
            finger = id; used = true; to = CGPoint(x: x, y: y - R * 0.75); S.tick(2); Haptic.buzz(4)
        case .moved: if finger == id { to = CGPoint(x: x, y: y - R * 0.75) }
        case .ended: if finger == id { finger = nil }
        }
    }
}

extension Play {
    static let dragonfly = Play(id: "dragonfly", name: "잠자리 잡기", hint: "잠자리채로 잠자리를 잡아 채집통에 넣어요.", make: { QeHost.make { DragonflyPlay() } }) { g, t in
        for (x, h) in [(12.0, 34.0), (20, 46), (27, 30)] {                         // 부들
            var b = Path(); b.move(to: CGPoint(x: x - 2.5, y: 86)); b.addLine(to: CGPoint(x: x + sin(t + x) * 1.5, y: 86 - h)); b.addLine(to: CGPoint(x: x + 2.5, y: 86)); b.closeSubpath()
            g.fill(b, with: .color(Color(hex: 0x5fbf7a)))
        }
        g.fill(Path(roundedRect: CGRect(x: 17.5 + sin(t + 20) * 1.2, y: 38, width: 5, height: 13), cornerRadius: 2.5), with: .color(Color(hex: 0x9a6a44)))
        var hd = Path(); hd.move(to: CGPoint(x: 62, y: 58)); hd.addLine(to: CGPoint(x: 86, y: 86))                                 // 잠자리채
        g.stroke(hd, with: .color(Color(hex: 0xc99a62)), style: StrokeStyle(lineWidth: 5, lineCap: .round))
        var bag = Path(); bag.move(to: CGPoint(x: 36, y: 46)); bag.addQuadCurve(to: CGPoint(x: 66, y: 46), control: CGPoint(x: 51 + sin(t * 2) * 3, y: 82)); bag.closeSubpath()
        g.fill(bag, with: .color(.white.opacity(0.6))); g.stroke(ellipsePath(51, 46, 16, 9), with: .color(.sage), lineWidth: 4)
        let d = g.pen(50 + sin(t * 1.3) * 16, 26 + cos(t * 1.7) * 6, k: 13), fl = sin(t * 30) * 0.2                                // 잠자리
        for sg in [-1.0, 1.0] { d.e(0.1, sg * 0.45, 0.2, 0.55, .white.opacity(0.8), sg * (0.25 + fl)); d.e(-0.2, sg * 0.4, 0.17, 0.48, .white.opacity(0.7), -sg * (0.3 + fl)) }
        for j in 0..<5 { d.e(-0.4 - Double(j) * 0.26, 0, 0.16, 0.1, j % 2 == 0 ? .coral : Color(hex: 0xc94e3a)) }
        d.e(0, 0, 0.3, 0.2, .coral); d.e(0.38, 0, 0.2, 0.2, Color(hex: 0xc94e3a)); d.eyes(0.46, 0, 0.0, 0.09)
    }
}
