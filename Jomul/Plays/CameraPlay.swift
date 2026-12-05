import SwiftUI

/// 찰칵 사진기: 뜰에서 동물들이 저마다 제멋대로인 때에 무언가를 한다(개구리가 뛰고, 새가 울타리에 내려앉고, 고양이가 하품하고,
/// 토끼가 덤불에서 솟고, 곰이 나무 뒤에서 손을 흔든다). 네모난 찾기 창이 손가락을 따라다니고, 큰 셔터 단추를 누르면 번쩍·찰칵,
/// 창에 담긴 그 순간이 작은 사진으로 인화되어 사진첩 줄로 미끄러져 들어간다. 사진을 누르면 크게 보인다.
/// 동물이 한창 움직이는 순간을 담으면 사진에 별이 붙지만, 어떤 사진이든 다 간직된다. 동물을 톡 치면 곧 재주를 보여 준다.
final class CameraPlay: ToyModel {
    private struct Snap { var T: Double; var acts: [Double]; var pose: [Double] }
    private struct Photo { var snap: Snap; var frame: CGRect; var size: CGSize; var stars: Int; var t = 0.0; var from = CGPoint.zero }
    private static let dur = [0.9, 3.2, 1.9, 1.7, 2.1]                   // 0 개구리 1 새 2 고양이 3 토끼 4 곰
    private static let spots: [(Double, Double)] = [(0.28, 0.86), (0.8, 0.47), (0.7, 0.82), (0.5, 0.63), (0.17, 0.66)]

    private var clock = Clock(), sparks = Sparks()
    private var W = 0.0, H = 0.0
    private var acts = [Double](repeating: -1, count: 5), next = [1.2, 2.6, 4.0, 5.2, 6.4], pose = [Double](repeating: 9, count: 5)
    private var finder = CGPoint.zero, target = CGPoint.zero, finderId: Int?, flash = 9.0, press = 9.0
    private var photos: [Photo] = [], viewing: Int?, viewT = 0.0, starred = 0

    private var wide: Bool { W > H * 1.15 }
    private var strip: Double { wide ? clamp(W * 0.12, 84, 130) : clamp(H * 0.125, 80, 130) }
    private var sw: Double { wide ? W - strip : W }
    private var sh: Double { wide ? H : H - strip }
    private var fw: Double { clamp(min(sw, sh) * 0.52, 150, 290) }
    private var fh: Double { fw * 0.76 }
    private var frame: CGRect { CGRect(x: finder.x - fw / 2, y: finder.y - fh / 2, width: fw, height: fh) }
    private var shutter: (c: CGPoint, r: Double) { let r = clamp(min(sw, sh) * 0.1, 36, 50); return (CGPoint(x: sw - r - 16, y: sh - r - 14), r) }
    private var slots: Int { max(3, Int((wide ? H * 0.9 : W - 16) / (strip * (wide ? 0.8 : 0.98)))) }
    private func slot(_ j: Int) -> CGRect {                               // j = 0이 가장 새 사진
        let s = strip, w = s * 0.84, h = w * 0.86
        if wide { let step = min(h + 8, (H * 0.9 - h) / Double(max(1, slots - 1))); return CGRect(x: sw + (s - w) / 2, y: H - 10 - h - Double(j) * step, width: w, height: h) }
        let step = min(w + 8, (W - 16 - w) / Double(max(1, slots - 1))); return CGRect(x: W - 8 - w - Double(j) * step, y: sh + (s - h) / 2 - 2, width: w, height: h)
    }
    private static func rad(_ w: Double, _ h: Double) -> Double { clamp(min(w, h) * 0.06, 20, 34) }
    private static func at(_ i: Int, _ w: Double, _ h: Double) -> CGPoint { CGPoint(x: spots[i].0 * w, y: spots[i].1 * h) }
    /// 재주가 한창일 때의 몸 가운데(찾기 창에 담겼는지 볼 때 쓴다)
    private static func body(_ i: Int, _ p: Double, _ w: Double, _ h: Double) -> CGPoint {
        let a = at(i, w, h), r = rad(w, h)
        switch i {
        case 0: return CGPoint(x: a.x + (p - 0.5) * r * 1.2, y: a.y - r * 1.2 - sin(p * .pi) * r * 3.6)
        case 1: return CGPoint(x: a.x, y: a.y - r * 1.2)
        case 2: return CGPoint(x: a.x, y: a.y - r * 1.4)
        case 3: return CGPoint(x: a.x, y: a.y - r * 1.2 - sin(p * .pi) * r * 1.6)
        default: return CGPoint(x: a.x + r * 1.3, y: a.y - r * 2.6)
        }
    }
    private func start(_ i: Int) {
        guard acts[i] < 0 else { return }
        acts[i] = 0
        switch i { case 0: N2.voice(3, 1, 0.5); case 1: S.glass(PENTA[8] * 2, 0.3); case 2: S.mew(); case 3: S.pop(); default: S.boing(110, 0.4) }
    }
    private func shoot() {
        press = 0; flash = 0
        S.click(true); S.cymbal(0.1); S.thock(); Haptic.buzz(11)
        let f = frame, hit = (0..<5).filter { acts[$0] > 0.08 && acts[$0] < 0.92 && f.insetBy(dx: -6, dy: -6).contains(Self.body($0, acts[$0], sw, sh)) }
        for i in 0..<5 where f.contains(Self.body(i, max(0, acts[i]), sw, sh)) { pose[i] = 0 }
        photos.insert(Photo(snap: Snap(T: clock.T, acts: acts, pose: pose), frame: f, size: CGSize(width: sw, height: sh), stars: min(3, hit.count), from: CGPoint(x: f.midX, y: f.midY)), at: 0)
        if photos.count > 14 { photos.removeLast() }
        if !hit.isEmpty {
            starred += hit.count
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { [weak self] in guard let self else { return }
                if hit.count > 1 || self.starred % 5 == 0 { Cheer.win(&self.sparks, f.midX, f.midY) } else { Cheer.good(self.starred); self.sparks.burst(f.midX, f.midY, n: 10, speed: 190) } }
        } else { DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { S.glass(PENTA[5], 0.35) } }
    }

    func tick(_ date: Date, _ size: CGSize) {
        let first = W == 0, changed = abs(W - size.width) > 1 || abs(H - size.height) > 1
        W = size.width; H = size.height
        if changed { finder = CGPoint(x: sw / 2, y: sh * 0.55); target = finder }
        let dt = clock.step(date); sparks.tick(dt)
        if first, N2.demo > 0, N2.demo < 90 {                             // (확인용) 사진 석 장과 뛰는 개구리
            for (j, i) in [2, 3, 0].enumerated() { acts = [-1, -1, -1, -1, -1]; acts[i] = 0.5; let b = Self.body(i, 0.5, sw, sh); finder = CGPoint(x: b.x + (j == 1 ? fw * 0.7 : 0), y: b.y); shoot() }
            for i in photos.indices { photos[i].t = 1 }
            acts = [0.45, 0.5, -1, -1, -1]; next = [99, 99, 99, 99, 99]; target = finder; flash = 9
            if N2.demo == 2 { photos[0].t = 0.3; flash = 0.1 }
            if N2.demo == 3 { viewing = 0; viewT = 1 }
        }
        flash += dt; press += dt; viewT += dt
        for i in 0..<5 {
            pose[i] += dt
            if acts[i] >= 0 { if N2.demo == 0 { acts[i] += dt / Self.dur[i] }
                if i == 0, acts[i] >= 1 { S.splash(0.3) }
                if i == 1, acts[i] > 0.3, acts[i] < 0.75, Int(acts[i] * 14) != Int((acts[i] - dt / Self.dur[i]) * 14), Int(acts[i] * 14) % 3 == 0 { S.glass(PENTA[[7, 9, 8][Int(acts[i] * 14) % 3]] * 2, 0.2) }
                if acts[i] >= 1 { acts[i] = -1; next[i] = Double.random(in: 3.5...9) } }
            else { next[i] -= dt; if next[i] <= 0 { start(i) } }
        }
        let q = min(1, dt * (finderId != nil ? 22 : 10))
        finder.x += (clamp(target.x, fw / 2 + 4, sw - fw / 2 - 4) - finder.x) * q; finder.y += (clamp(target.y, H * 0.085 + fh / 2, sh - fh / 2 - 4) - finder.y) * q
        for i in photos.indices where photos[i].t < 1 { photos[i].t = min(1, photos[i].t + dt / 0.95) }
    }

    // MARK: 그림

    /// 뜰 풍경. 시간 T와 동물들의 재주 진행(acts)만으로 그려지므로, 사진은 찍힌 순간의 값으로 다시 그린다.
    private static func scene(_ ctx: GraphicsContext, _ w: Double, _ h: Double, _ s: Snap) {
        let T = s.T, r = rad(w, h), hz = h * 0.42
        Backdrops.outdoor(ctx, w, h, sky: (0xbfe3f2, 0xf3f8ec), ground: (0xb7e2a4, 0x98d291), hz: 0.42, t: T)
        Qe.sun(ctx, w * 0.82, h * 0.14, r * 0.95, t: T)
        // 하늘과 지평선을 채우는 먼 것들: 구름 둑, 아득한 산, 깊이가 다른 구름, 열기구, 새 떼
        Fx.bank(ctx, w, y: hz - r * 2.4, k: r * 2.2, t: T, o: 0.55)
        Qe.hill(ctx, w, hz, y: hz - r * 1.5, amp: r * 1.5, len: w * 0.21, phase: 0.8, Color(hex: 0xcfe6dc))
        Qe.hill(ctx, w, hz, y: hz - r * 0.5, amp: r * 0.9, len: w * 0.3, phase: 3.3, Color(hex: 0xbfe2c4))
        Fx.clouds(ctx, w, top: h * 0.1, bottom: h * 0.27, k: r * 1.5, t: T, n: 4, seed: 11, o: 0.75)
        Fx.balloon(ctx, w * 0.3, h * 0.2, r * 1.0, t: T, c: 0xf2a550)
        Fx.flock(ctx, w, y: h * 0.3, s: r * 0.34, t: T, n: 3)
        for (j, x) in [0.15, 0.55].enumerated() { let cx = (x * w + T * (7 + Double(j) * 4)).truncatingRemainder(dividingBy: w + 160) - 80; for q in [(-0.8, 0.0, 0.6), (0.0, -0.3, 0.85), (0.9, 0.0, 0.65)] { ctx.fill(ellipsePath(cx + q.0 * r, h * (0.17 + Double(j) * 0.09) + q.1 * r, q.2 * r, q.2 * r * 0.75), with: .color(.white.opacity(0.92))) } }
        for j in 0..<Int(w / 150) + 2 { ctx.thing(.pine, Double(j) * 150 + 60, hz + 4, k: r * 0.55, t: T + Double(j), shadow: false) }
        // 울타리와 새
        let fy = h * spots[1].1, fx0 = w * 0.56
        for j in 0..<Int((w - fx0) / (r * 1.5)) + 2 { let x = fx0 + Double(j) * r * 1.5; ctx.fill(Path(roundedRect: CGRect(x: x - r * 0.22, y: fy, width: r * 0.44, height: r * 2.2), cornerRadius: r * 0.2), with: .color(Color(hex: 0xfbf6ec))) }
        for q in [0.5, 1.4] { ctx.fill(Path(roundedRect: CGRect(x: fx0 - r * 0.5, y: fy + r * q, width: w, height: r * 0.3), cornerRadius: r * 0.1), with: .color(Color(hex: 0xf0e6d2))) }
        // 나무와 그 뒤의 곰
        let tp = at(4, w, h), bp = s.acts[4], out = bp >= 0 ? sin(min(1, bp * 1.15) * .pi) : 0
        do {
            var g = ctx; g.translateBy(x: tp.x + r * (0.1 + out * 1.3), y: tp.y - r * 0.1); g.rotate(by: .radians(out * 0.28))
            N2.buddy(g, 0, 0, 0, r: r, T: T, mouth: out > 0.5 ? 0.7 : 0, joy: out > 0.5 ? 1 : 0, wave: out > 0.4 ? 1 : 0, seed: 4, shadow: false)
        }
        ctx.fill(Path(roundedRect: CGRect(x: tp.x - r * 0.62, y: tp.y - r * 4.4, width: r * 1.24, height: r * 4.5), cornerRadius: r * 0.3), with: .color(Color(hex: 0x9a6a44)))
        ctx.fill(Path(roundedRect: CGRect(x: tp.x - r * 0.62, y: tp.y - r * 4.4, width: r * 0.36, height: r * 4.5), cornerRadius: r * 0.18), with: .color(Color(hex: 0xb58a58)))
        for (x, y, q) in [(0.0, -5.6, 2.3), (-1.6, -4.6, 1.6), (1.7, -4.7, 1.7), (0.3, -4.0, 1.5)] { ctx.fill(ellipsePath(tp.x + x * r + sin(T * 1.1 + x) * 1.5, tp.y + y * r, q * r, q * r * 0.86), with: .color(Color(hex: x == 0 ? 0x6cc27c : 0x5ab56e))) }
        for (x, y) in [(-0.8, -5.5), (1.2, -5.0), (0.2, -4.4)] { ctx.fill(ellipsePath(tp.x + x * r, tp.y + y * r, r * 0.26, r * 0.26), with: .color(.coral)) }
        // 새: 날아와 앉았다가 날아간다
        if s.acts[1] >= 0 {
            let p = s.acts[1], a = at(1, w, h), perch = CGPoint(x: a.x, y: a.y - r * 0.55)
            var x = perch.x, y = perch.y, flap = 0.0
            if p < 0.3 { let e = N2.ease(p / 0.3); x = perch.x + (1 - e) * r * 7; y = perch.y - (1 - e) * r * 5 - sin(e * .pi) * r; flap = 1 }
            else if p > 0.75 { let e = N2.ease((p - 0.75) / 0.25); x = perch.x - e * r * 8; y = perch.y - e * r * 6; flap = 1 }
            else { y -= abs(sin(p * 40)) * r * 0.16 }
            var g = ctx; g.translateBy(x: x, y: y - r * 0.6); let d = Pen(g: g, k: r * 0.8)
            d.p([(0.5, 0.1), (1.3, -0.2), (1.2, 0.34)], Color(hex: 0xd9584a)); d.e(0, 0, 0.82, 0.76, .coral); d.e(-0.12, 0.26, 0.5, 0.4, Color(hex: 0xfbf3e2))
            d.turned(0.25, -0.1, flap > 0 ? sin(T * 30) * 1.1 - 0.6 : 0).e(0.24, 0.08, 0.5, 0.28, Color(hex: 0xc94f3c))
            let sing = flap == 0 ? abs(sin(p * 40)) : 0
            d.p([(-0.72, -0.14), (-1.14, -0.02 - sing * 0.1), (-0.72, 0.06)], .mustard); if sing > 0.2 { d.p([(-0.72, 0.04), (-1.04, 0.1 + sing * 0.16), (-0.72, 0.2)], Color(hex: 0xd9a82a)) }
            d.e(-0.36, -0.2, 0.11, 0.13 * (1 - N2.blink(T, 1.4) * 0.85), .ink); d.e(-0.4, -0.25, 0.04, 0.04, .white); d.e(-0.42, 0.1, 0.14, 0.08, Color(hex: 0xe9867a, opacity: 0.5))
            if flap == 0 { for sg in [-0.2, 0.2] { d.l([(sg, 0.7), (sg, 0.9)], .mustard, 0.08) } }
        }
        // 덤불과 토끼
        let up = at(3, w, h), bu = s.acts[3] >= 0 ? sin(s.acts[3] * .pi) : 0
        var bc = ctx; bc.clip(to: Path(CGRect(x: up.x - r * 3, y: up.y - r * 8, width: r * 6, height: r * 8 - r * 0.2)))
        N2.buddy(bc, 1, up.x, up.y + r * 2.6 - bu * r * 2.9, r: r, T: T, mouth: bu > 0.7 ? 0.6 : 0, joy: s.pose[3] < 0.8 ? 1 : 0, wave: bu > 0.6 ? 1 : 0, seed: 3, shadow: false)
        for (x, y, q) in [(-1.5, -0.5, 1.1), (0.0, -0.8, 1.4), (1.5, -0.5, 1.15), (-0.6, -0.2, 1.0), (0.8, -0.2, 1.0)] { ctx.fill(ellipsePath(up.x + x * r, up.y + y * r + (x == 0 ? -bu * 2 : 0), q * r, q * r * 0.8), with: .color(Color(hex: y < -0.6 ? 0x5ab56e : 0x4fa873))) }
        for (x, y) in [(-1.3, -0.9), (0.4, -1.4), (1.5, -0.7)] { for j in 0..<5 { let a = Double(j) * TAU / 5; ctx.fill(ellipsePath(up.x + x * r + cos(a) * r * 0.16, up.y + y * r + sin(a) * r * 0.16, r * 0.13, r * 0.13), with: .color(Color(hex: 0xf5aab6))) }; ctx.fill(ellipsePath(up.x + x * r, up.y + y * r, r * 0.1, r * 0.1), with: .color(.mustard)) }
        // 방석 위의 고양이: 자다가 하품하며 기지개
        let cp = at(2, w, h), ya = s.acts[2] >= 0 ? sin(s.acts[2] * .pi) : 0
        ctx.fill(ellipsePath(cp.x, cp.y + r * 0.1, r * 2.1, r * 0.6), with: .color(Color(hex: 0xc94f3c))); ctx.fill(ellipsePath(cp.x, cp.y - r * 0.05, r * 2.1, r * 0.6), with: .color(.coral))
        var cg = ctx; cg.translateBy(x: cp.x, y: cp.y - r * 0.15)
        let cd = Pen(g: cg, k: r), fur = Color(hex: N2.furs[2])
        cd.l([(0.9, -0.3), (1.7, -0.5 - ya * 0.9), (1.5, -1.0 - ya * 1.2)], shade(N2.furs[2], -0.16), 0.3)
        cd.e(0.3, -0.5 - ya * 0.1, 1.15 + ya * 0.2, 0.62 - ya * 0.08, fur); for q in [0.2, 0.6, 1.0] { cd.l([(q, -1.06), (q + 0.05, -0.7)], shade(N2.furs[2], -0.16), 0.1) }
        for sg in [-0.5, 0.3] { cd.e(-0.6 + sg - ya * 0.5, -0.12, 0.34, 0.16, shade(N2.furs[2], -0.1)) }
        N2.head(cg, 2, -r * (0.75 + ya * 0.15), -r * (1.0 + ya * 0.5), r: r * 0.86, T: T, mouth: ya * 1.3, joy: 0, tilt: -ya * 0.3, seed: 2, shut: s.pose[2] < 0.8 && ya < 0.25 ? 0 : 1)
        if ya < 0.1, s.pose[2] > 0.8 { for j in 0..<2 { let e = (T * 0.4 + Double(j) * 0.5).truncatingRemainder(dividingBy: 1); cd.l([(-0.1 + e * 0.8, -1.9 - e * 1.2), (0.2 + e * 0.8, -1.9 - e * 1.2), (-0.1 + e * 0.8, -1.6 - e * 1.2), (0.2 + e * 0.8, -1.6 - e * 1.2)], Color(hex: 0x2f3b55, opacity: 0.5 * (1 - e)), 0.06) } }
        // 연못과 개구리
        let pp = at(0, w, h), fp = s.acts[0]
        ctx.fill(ellipsePath(pp.x, pp.y + 3, r * 3.3, r * 1.15), with: .color(Color(hex: 0x86bf88))); ctx.fill(ellipsePath(pp.x, pp.y, r * 3.1, r * 1.05), with: .color(Color(hex: 0x8ecdea)))
        ctx.fill(ellipsePath(pp.x - r * 0.9, pp.y - r * 0.3 + sin(T * 1.2) * 1.5, r * 1.1, r * 0.16), with: .color(.white.opacity(0.5)))
        for (x, y, q) in [(-0.2, 0.1, 1.15), (1.9, -0.2, 0.6)] { ctx.fill(ellipsePath(pp.x + x * r, pp.y + y * r, q * r, q * r * 0.36), with: .color(Color(hex: 0x4fa873))) }
        for a in [-0.7, 0.0, 0.7] { ctx.fill(ellipsePath(pp.x + r * 1.9 + sin(a) * r * 0.2, pp.y - r * 0.4 - cos(a) * r * 0.16, r * 0.14, r * 0.3, a), with: .color(Color(hex: 0xf5aab6))) }
        if fp >= 0 {
            let b = body(0, fp, w, h)
            if fp > 0.85 || fp < 0.12 { for sg in [-1.0, 1.0] { ctx.stroke(ellipsePath(pp.x - r * 0.2, pp.y + r * 0.1, r * (1.3 + sg * 0.3), r * 0.4), with: .color(.white.opacity(0.7)), lineWidth: 2.5) } }
            var g = ctx; g.translateBy(x: b.x, y: b.y + r * 1.2); let d = Pen(g: g, k: r)
            for sg in [-1.0, 1.0] { d.l([(sg * 0.4, -0.5), (sg * 0.9, 0.2 + sin(fp * .pi) * 0.5), (sg * 0.7, 0.7 + sin(fp * .pi) * 0.7)], Color(hex: 0x5aa86a), 0.24) }
            N2.buddy(g, 3, 0, 0, r: r, T: T, mouth: 0.8, joy: 1, wave: 1, squash: -sin(fp * .pi) * 0.5, seed: 0, shadow: false)
        } else { N2.buddy(ctx, 3, pp.x - r * 0.2, pp.y + r * 0.1, r: r, T: T, joy: s.pose[0] < 0.8 ? 1 : 0, squash: sin(T * 2) * 0.08, seed: 0, shadow: false) }
        for j in 0..<Int(w / 110) + 1 { ctx.thing(.flower, Double(j) * 110 + 40 + Double((j * 37) % 30), h * (0.94 + Double(j % 2) * 0.04), k: r * 0.42, t: T + Double(j), shadow: false) }
        for j in 0..<2 { let a = T * 0.7 + Double(j) * 3, x = w * (0.45 + Double(j) * 0.2) + cos(a) * r * 2.5, y = h * 0.5 + sin(a * 1.6) * r * 1.2, f = abs(sin(T * 12 + Double(j))) * 0.8 + 0.2
            for sg in [-1.0, 1.0] { ctx.fill(ellipsePath(x + sg * r * 0.2 * f, y, r * 0.24 * f, r * 0.3, sg * 0.3), with: .color(Color(hex: j == 0 ? 0x9a7fd0 : 0xf5c93a))) }; ctx.fill(Path(roundedRect: CGRect(x: x - 1.5, y: y - r * 0.26, width: 3, height: r * 0.5), cornerRadius: 1.5), with: .color(.ink)) }
    }

    private func photoArt(_ ctx: GraphicsContext, _ ph: Photo, _ rc: CGRect, tilt: Double = 0) {
        var g = ctx; g.translateBy(x: rc.midX, y: rc.midY); g.rotate(by: .radians(tilt)); g.translateBy(x: -rc.midX, y: -rc.midY)
        let b = max(3, rc.width * 0.055), inner = CGRect(x: rc.minX + b, y: rc.minY + b, width: rc.width - b * 2, height: rc.height - b * 2.2)
        g.fill(Path(roundedRect: rc.offsetBy(dx: 0, dy: max(2, rc.width * 0.012)), cornerRadius: b * 0.7), with: .color(Color(hex: 0x2f3b55, opacity: 0.2)))
        g.fill(Path(roundedRect: rc, cornerRadius: b * 0.7), with: .color(Color(hex: 0xfdfaf2)))
        var c = g; c.clip(to: Path(roundedRect: inner, cornerRadius: b * 0.4))
        let sc = max(inner.width / ph.frame.width, inner.height / ph.frame.height)
        c.translateBy(x: inner.midX - ph.frame.midX * sc, y: inner.midY - ph.frame.midY * sc); c.scaleBy(x: sc, y: sc)
        Self.scene(c, ph.size.width, ph.size.height, ph.snap)
        for j in 0..<ph.stars { let k = max(7, rc.width * 0.085); var sg = g; sg.translateBy(x: rc.maxX - k * 1.3 - Double(j) * k * 1.7, y: rc.minY + k * 1.3); Pen(g: sg, k: k * 1.3).star(0, 0, 1, .white, 0.1); Pen(g: sg, k: k).star(0, 0, 1, .mustard, 0.1 + sin(clock.T * 3 + Double(j)) * 0.15) }
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        let T = clock.T, f = frame, sb = shutter
        Self.scene(ctx, sw, sh, Snap(T: T, acts: acts, pose: pose))
        // 찾기 창: 밖은 살짝 어둡고, 모서리 꺾쇠가 손가락을 따라온다
        var dim = Path(CGRect(x: -BLEED, y: -BLEED, width: W + BLEED * 2, height: H + BLEED * 2)); dim.addPath(Path(roundedRect: f, cornerRadius: 14))
        ctx.fill(dim, with: .color(Color(hex: 0x2f3b55, opacity: 0.1)), style: FillStyle(eoFill: true))
        let hot = (0..<5).contains { acts[$0] > 0.08 && acts[$0] < 0.92 && f.contains(Self.body($0, acts[$0], sw, sh)) }
        let bc = hot ? Color.mustard : Color.white, L = fw * 0.16 * (hot ? 1 + sin(T * 12) * 0.08 : 1), pr = press < 0.2 ? (1 - press / 0.2) * 6 : 0
        for (sx, sy) in [(-1.0, -1.0), (1.0, -1.0), (-1.0, 1.0), (1.0, 1.0)] {
            let c = CGPoint(x: f.midX + sx * (fw / 2 - pr), y: f.midY + sy * (fh / 2 - pr))
            var p = Path(); p.move(to: CGPoint(x: c.x - sx * L, y: c.y)); p.addQuadCurve(to: CGPoint(x: c.x, y: c.y - sy * L), control: c)
            ctx.stroke(p, with: .color(Color(hex: 0x2f3b55, opacity: 0.25)), style: StrokeStyle(lineWidth: 9, lineCap: .round)); ctx.stroke(p, with: .color(bc), style: StrokeStyle(lineWidth: 6, lineCap: .round))
        }
        ctx.fill(ellipsePath(f.midX, f.midY, 4, 4), with: .color(bc.opacity(0.8)))
        // 사진첩 줄
        let sr = wide ? CGRect(x: sw, y: -BLEED, width: strip + BLEED, height: H + BLEED * 2) : CGRect(x: -BLEED, y: sh, width: W + BLEED * 2, height: strip + BLEED)
        ctx.fill(Path(sr), with: .color(Color(hex: 0xd9ae72)))
        ctx.fill(Path(wide ? CGRect(x: sw, y: -BLEED, width: 5, height: H + BLEED * 2) : CGRect(x: -BLEED, y: sh, width: W + BLEED * 2, height: 5)), with: .color(.white.opacity(0.35)))
        for j in 0..<slots { let rc = slot(j); ctx.fill(Path(roundedRect: rc.insetBy(dx: 3, dy: 3), cornerRadius: 6), with: .color(Color(hex: 0xc49a62, opacity: 0.6))) }
        for (i, ph) in photos.enumerated().reversed() where i < slots && i != viewing {
            let rc = slot(i), e = N2.ease(max(0, (ph.t - 0.35) / 0.65))
            if ph.t >= 1 { let prev = i > 0 && photos[0].t < 1 ? N2.ease(max(0, (photos[0].t - 0.35) / 0.65)) : 1.0, from = i > 0 ? slot(i - 1) : rc   // 새 사진이 올 때 한 칸씩 밀린다
                photoArt(ctx, ph, CGRect(x: from.minX + (rc.minX - from.minX) * prev, y: from.minY + (rc.minY - from.minY) * prev, width: rc.width, height: rc.height), tilt: sin(Double(i) * 2.3) * 0.04) }
            else {                                                       // 인화: 창 자리에서 쑥 나와 사진첩으로 날아간다
                let big = CGRect(x: ph.from.x - fw * 0.5, y: ph.from.y - fh * 0.56, width: fw, height: fw * 0.86), pop = N2.back(min(1, ph.t / 0.3))
                let w = (big.width + (rc.width - big.width) * e) * pop, h = (big.height + (rc.height - big.height) * e) * pop
                let cx = big.midX + (rc.midX - big.midX) * e, cy = big.midY + (rc.midY - big.midY) * e - sin(e * .pi) * 30
                photoArt(ctx, ph, CGRect(x: cx - w / 2, y: cy - h / 2, width: w, height: h), tilt: (1 - e) * -0.06)
            }
        }
        // 셔터 단추
        let dn = press < 0.18 ? 1 - press / 0.18 : 0
        N2.shadow(ctx, sb.c.x, sb.c.y + sb.r + 3, sb.r * 0.9, 0.16)
        ctx.fill(ellipsePath(sb.c.x, sb.c.y + 5, sb.r, sb.r), with: .color(Color(hex: 0xb9483a)))
        ctx.fill(ellipsePath(sb.c.x, sb.c.y + dn * 4, sb.r, sb.r), with: .color(.coral)); ctx.stroke(ellipsePath(sb.c.x, sb.c.y + dn * 4, sb.r * 0.74, sb.r * 0.74), with: .color(.white), lineWidth: sb.r * 0.1)
        ctx.fill(ellipsePath(sb.c.x, sb.c.y + dn * 4, sb.r * 0.5, sb.r * 0.5), with: .color(.white.opacity(hot ? 0.9 : 0.55))); ctx.fill(ellipsePath(sb.c.x - sb.r * 0.36, sb.c.y - sb.r * 0.42 + dn * 4, sb.r * 0.2, sb.r * 0.12, -0.6), with: .color(.white.opacity(0.6)))
        if flash < 0.3 { ctx.fill(Path(CGRect(x: -BLEED, y: -BLEED, width: W + BLEED * 2, height: H + BLEED * 2)), with: .color(.white.opacity(0.85 * (1 - flash / 0.3)))) }
        if let v = viewing, v < photos.count {                            // 크게 보기
            let e = N2.back(min(1, viewT / 0.3)), from = slot(v), w = min(sw * 0.86, sh * 0.9, 560), big = CGRect(x: sw / 2 - w / 2, y: sh / 2 - w * 0.43, width: w, height: w * 0.86)
            ctx.fill(Path(CGRect(x: -BLEED, y: -BLEED, width: W + BLEED * 2, height: H + BLEED * 2)), with: .color(Color(hex: 0x2f3b55, opacity: 0.4 * min(1, viewT / 0.3))))
            photoArt(ctx, photos[v], CGRect(x: from.minX + (big.minX - from.minX) * e, y: from.minY + (big.minY - from.minY) * e, width: from.width + (big.width - from.width) * e, height: from.height + (big.height - from.height) * e), tilt: -0.03 * e)
        }
        sparks.draw(ctx)
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        switch phase {
        case .began:
            if viewing != nil { viewing = nil; S.wood(330, 0.3); Haptic.buzz(4); return }
            if hypot(p.x - shutter.c.x, p.y - shutter.c.y) < shutter.r * 1.3 { shoot(); return }
            for j in 0..<min(slots, photos.count) where slot(j).insetBy(dx: -4, dy: -4).contains(p) && photos[j].t >= 1 {
                viewing = j; viewT = 0; S.pop(); S.glass(PENTA[6], 0.4); Haptic.buzz(6); if photos[j].stars > 0 { sparks.burst(sw / 2, sh / 2, n: 8, speed: 160) }
                return
            }
            guard p.x < sw, p.y < sh else { S.wood(262, 0.3); Haptic.buzz(3); return }
            for i in 0..<5 where hypot(p.x - Self.body(i, 0, sw, sh).x, p.y - Self.body(i, 0, sw, sh).y) < Self.rad(sw, sh) * 1.9 && acts[i] < 0 { next[i] = 0.35; pose[i] = 0; S.pop(); break }   // 톡 치면 곧 재주를 부린다
            finderId = id; target = p; S.tick(1); Haptic.buzz(3)
        case .moved: if finderId == id { target = p }
        case .ended: if finderId == id { finderId = nil }
        }
    }
}

extension Play {
    static let camera = Play(id: "camera", name: "찰칵 사진기", hint: "동물이 움직일 때 찰칵 찍어요.", make: { CameraPlay() }) { g, t in
        let fl = max(0, sin(t * 1.6)), d = g.pen(46, 84, k: 30)
        d.r(-0.56, -1.34, 0.4, 0.2, 0.06, .coral); d.r(-1.0, -1.2, 2.0, 1.2, 0.2, .sky); d.r(-1.0, -1.2, 2.0, 0.26, 0.1, Color(hex: 0x86c6e8)); d.r(-1.0, -0.4, 2.0, 0.16, 0, .mustard)
        d.e(0, -0.56, 0.5, 0.5, Color(hex: 0xfbf3e2)); d.e(0, -0.56, 0.38, 0.38, Color(hex: 0x3a4a5a)); d.e(-0.1, -0.68, 0.11, 0.11, .white.opacity(0.7))
        d.r(0.5, -1.08, 0.34, 0.2, 0.06, Color(hex: 0xfbf3e2))
        if fl > 0.9 { Pen(g: g, k: 9).star(66 / 9.0, 52 / 9.0, 1.2, .white, t) }
        var p = g; p.translateBy(x: 80, y: 66 - fl * 8); p.rotate(by: .radians(0.2))
        p.fill(Path(roundedRect: CGRect(x: -11, y: -10, width: 22, height: 21), cornerRadius: 2), with: .color(Color(hex: 0xfdfaf2))); p.fill(Path(roundedRect: CGRect(x: -9, y: -8, width: 18, height: 14), cornerRadius: 1.5), with: .color(Color(hex: 0xbfe3f2)))
        p.fill(ellipsePath(0, 1, 5, 4), with: .color(Color(hex: 0x70c282))); for s in [-1.0, 1.0] { p.fill(ellipsePath(s * 2.6, -3, 2, 2), with: .color(Color(hex: 0x70c282))); p.fill(ellipsePath(s * 2.6, -3.2, 0.9, 0.9), with: .color(.ink)) }
        Pen(g: p, k: 3.4).star(2.4, -2.3, 1, .mustard, t)
    }
}
