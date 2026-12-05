import SwiftUI

/// 눈사람: 눈밭에서 작은 눈덩이를 땅을 따라 끌면 데굴데굴 구르며 커지고(뽀드득 소리, 눈 위에 자국) ,
/// 다른 눈덩이 위에 놓으면 쌓인다(큰 것이 아래면 든든하고, 아니면 흔들흔들 — 그래도 된다).
/// 셋을 쌓으면 당근 코·모자·목도리·나뭇가지 팔이 나오고, 다 달아 주면 눈을 뜨고 손을 흔든다.
final class SnowmanPlay: ToyModel {
    private struct Ball { var x: Double; var r: Double; var y = 0.0; var rot = 0.0; var on = -1; var wob = 9.0 }   // on: 밑에 깔린 눈덩이(-1은 땅)
    private struct Item { var kind: Int; var x = 0.0, y = 0.0; var done = false; var t = 9.0 }                                   // 0 당근, 1 모자, 2 목도리, 3·4 팔
    private struct Grab { var ball = -1; var item = -1; var step = 0.0; var track = -1 }

    private var clock = Clock(), sparks = Sparks(), bunny = QeFriend(.bunny, hat: 2, tint: .coral, scarf: true)
    private var W = 0.0, H = 0.0
    private var u: Double { Qe.unit(W, H) }
    private var wide: Bool { W > H * 1.1 }
    private var fk: Double { clamp(u * 0.1, 36, 56) }
    private var bunnyAt: (x: Double, y: Double) { (W * (wide ? 0.9 : 0.84), gy - (wide ? H * 0.2 : H * 0.15)) }
    private var smoke = 0.0, shake = 9.0
    private var balls: [Ball] = [], items: [Item] = [], snow: [Int] = []   // snow: 아래·가운데·위
    private var tracks: [(x0: Double, x1: Double, w: Double)] = []
    private var grabs: [Int: Grab] = [:]
    private var phase = 0, doneT = -1.0, hat = Color.coral

    private var gy: Double { H * (wide ? 0.79 : 0.8) }
    private var rmax: Double { min(u * 0.2, H * (wide ? 0.125 : 0.118)) }
    private var r0: Double { rmax * 0.5 }
    private var ps: Double { clamp(u * 0.085, 30, 46) }
    private func home(_ i: Int) -> (x: Double, y: Double) { (W / 2 + Double(i - 2) * min(W * 0.17, ps * 2.5), H * (wide ? 0.925 : 0.93)) }
    private func covered(_ i: Int) -> Bool { balls.contains { $0.on == i } }
    private func held(_ i: Int) -> Bool { grabs.values.contains { $0.ball == i } }

    private func fresh() {
        let xs = [0.2, 0.5, 0.8].shuffled()
        balls = (0..<3).map { Ball(x: W * (xs[$0] + Double.random(in: -0.05...0.05)), r: r0 * Double.random(in: 0.9...1.1), y: gy - r0) }
        items = []; snow = []; tracks = []; grabs = [:]; phase = 0; doneT = -1
        hat = [Color.coral, .sky, .plum, .sage].randomElement() ?? .coral
    }

    func tick(_ date: Date, _ size: CGSize) {
        if balls.isEmpty || abs(W - size.width) > 1 || abs(H - size.height) > 1 {
            W = size.width; H = size.height; fresh()
            if Qe.demo > 0 {   // (확인용) 1: 셋을 쌓고 꾸미는 중, 2: 다 꾸민 눈사람
                balls = [Ball(x: W / 2, r: rmax, y: gy - rmax), Ball(x: W / 2, r: rmax * 0.8, y: gy - rmax * 2.4, on: 0), Ball(x: W / 2, r: rmax * 0.62, y: gy - rmax * 3.5, on: 1)]
                snow = [0, 1, 2]; phase = Qe.demo; items = (0..<5).map { Item(kind: $0, x: home($0).x, y: home($0).y, done: Qe.demo == 2 || $0 < 2) }
                if Qe.demo == 2 { doneT = 0.6; bunny.cheer() }
            }
        }
        let dt = clock.step(date); sparks.tick(dt); bunny.tick(dt); shake += dt
        if Qe.demo == 2 { doneT = min(doneT, 1.5) }
        for i in items.indices { items[i].t += dt }
        if let g = grabs.values.first { let p = g.ball >= 0 ? (balls[g.ball].x, balls[g.ball].y) : (items[g.item].x, items[g.item].y); bunny.watch(p.0, p.1, from: bunnyAt.x, bunnyAt.y, k: fk) }
        smoke += dt
        if smoke > 0.9 { smoke = 0; let c = cabin; sparks.add(6, c.x + c.k * 0.55, c.y - c.k * 2.3, vx: 8, vy: -26, life: 2.2, size: 0.8) }   // 굴뚝 연기
        for _ in 0..<2 {
            for i in balls.indices where !held(i) {
                let b = balls[i].on
                if b >= 0 { balls[i].x = balls[b].x }
                let ty = b >= 0 ? balls[b].y - (balls[b].r + balls[i].r) * 0.8 : gy - balls[i].r
                balls[i].y += (ty - balls[i].y) * min(1, dt * 9)
            }
        }
        for i in balls.indices { balls[i].wob += dt }
        for i in items.indices where !items[i].done && !grabs.values.contains(where: { $0.item == i }) {
            let h = home(i)
            items[i].x += (h.x - items[i].x) * min(1, dt * 10); items[i].y += (h.y - items[i].y) * min(1, dt * 10)
        }
        if doneT >= 0 { doneT += dt; if doneT > 3 { fresh() } }
    }

    /// 눈사람에 달리는 자리와 크기
    private func spot(_ kind: Int) -> (x: Double, y: Double, k: Double) {
        let m = balls[snow[1]], t = balls[snow[2]]
        switch kind {
        case 0: return (t.x + t.r * 0.3, t.y + t.r * 0.12, t.r * 0.55)
        case 1: return (t.x, t.y - t.r * 0.95, t.r * 0.8)
        case 2: return (t.x, t.y + t.r * 0.85, t.r * 0.85)
        default: return (m.x + (kind == 3 ? -1.4 : 1.4) * m.r, m.y - m.r * 0.25, m.r * 0.9)
        }
    }

    private var cabin: (x: Double, y: Double, k: Double) { let q = clamp(u * 0.11, 40, 64); return (W * (wide ? 0.2 : 0.2), H * 0.56 + q * 0.5, q * 0.62) }

    // MARK: 그리기
    private func piece(_ d: Pen, _ kind: Int) {
        switch kind {
        case 0: d.p([(-0.55, -0.28), (0.85, 0), (-0.55, 0.28)], Color(hex: 0xf28a3a)); d.l([(-0.2, -0.16), (-0.1, 0.12)], Color(hex: 0xd9702a), 0.05)
        case 1: d.r(-0.62, -0.95, 1.24, 1.0, 0.12, .ink); d.r(-0.62, -0.3, 1.24, 0.24, 0.02, hat); d.r(-1.0, -0.08, 2.0, 0.26, 0.12, .ink)
        case 2: d.r(0.25, -0.05, 0.4, 1.05, 0.12, hat); d.r(-0.95, -0.24, 1.9, 0.46, 0.22, hat); for x in [-0.5, 0.0] { d.r(x, -0.24, 0.16, 0.46, 0, .white.opacity(0.5)) }
        default:
            let s = kind == 3 ? 1.0 : -1.0
            d.l([(s * 0.65, 0.35), (-s * 0.55, -0.4)], .walnut, 0.11); d.l([(-s * 0.25, -0.2), (-s * 0.3, -0.6)], .walnut, 0.08); d.l([(-s * 0.55, -0.4), (-s * 0.85, -0.3)], .walnut, 0.08)
        }
    }
    private func ball(_ ctx: GraphicsContext, _ i: Int) {
        let b = balls[i], r = b.r, T = clock.T, lifted = held(i)
        var dx = b.wob < 0.4 ? sin(b.wob * 40) * 4 : 0
        if b.on >= 0, r > balls[b.on].r * 1.05 { dx += sin(T * 3 + Double(i)) * r * 0.07 }   // 작은 것 위의 큰 것은 흔들흔들
        let sq = Qe.squash(b.wob, amp: 0.1)
        var g = ctx
        g.translateBy(x: b.x + dx, y: b.y + r); g.scaleBy(x: (1 - sq) * (lifted ? 1.04 : 1), y: (1 + sq) * (lifted ? 1.04 : 1)); g.translateBy(x: 0, y: -r)
        let round = ellipsePath(0, 0, r, r)
        g.fill(round, with: .color(Color(hex: 0xcfdfec)))                                     // 밑면의 푸른 그늘
        var c = g
        c.clip(to: round)
        c.fill(ellipsePath(-r * 0.08, -r * 0.14, r * 1.0, r * 0.98), with: .color(Color(hex: 0xf1f7fb)))
        c.fill(ellipsePath(-r * 0.16, -r * 0.24, r * 0.84, r * 0.8), with: .color(.white))
        for j in 0..<4 { let a = b.rot + Double(j) * 1.6; c.fill(ellipsePath(cos(a) * r * 0.56, sin(a) * r * 0.56, r * 0.12, r * 0.07, a), with: .color(Color(hex: 0xc9dae8, opacity: 0.8))) }   // 구르는 게 보이는 눈 자국
        Qe.shine(g, -r * 0.36, -r * 0.46, r * 0.22, r * 0.11, o: 0.9)
        guard phase > 0, snow.count == 3 else {
            if phase == 0, !lifted, b.on < 0, !covered(i), r < r0 * 1.25 {                   // 아직 작은 눈덩이: 꾸벅꾸벅 조는 얼굴(굴리면 깬다)
                let d = Pen(g: g, k: r)
                for s in [-1.0, 1.0] { d.l([(s * 0.3 - 0.1, -0.05), (s * 0.3, 0.0), (s * 0.3 + 0.1, -0.05)], Color(hex: 0x9fb4c6), 0.06) }
            }
            return
        }
        let d = Pen(g: g, k: r)
        if i == snow[1] { for y in [-0.35, 0.1] { d.e(0, y, 0.1, 0.1, .ink); d.e(-0.03, y - 0.03, 0.03, 0.03, .white.opacity(0.6)) } }
        if i == snow[2] {
            if phase == 2, T.truncatingRemainder(dividingBy: 3.4) > 0.12 { d.eyes(0, -0.22, 0.34, 0.11); d.dome(0, 0.36, 0.2, -0.2, .ink); d.blush(0, 0.3, 0.62) }
            else { for s in [-1.0, 1.0] { d.l([(s * 0.34 - 0.12, -0.2), (s * 0.34, -0.13), (s * 0.34 + 0.12, -0.2)], .ink, 0.055) }; if phase == 2 { d.smile(0, 0.4, 0.2) } }
        }
    }

    /// 눈 내린 언덕: 먼 산, 눈 얹은 전나무, 불 켜진 오두막, 눈 둔덕
    private func drawSnowland(_ ctx: GraphicsContext) {
        let T = clock.T, q = clamp(u * 0.11, 40, 64) * (wide ? 1 : 1.3), pad = Qe.pad(W, H), hz = H * 0.56
        Qe.sky(ctx, W, H, 0xa9cfea, 0xe9f3f9, to: hz)
        ctx.fill(ellipsePath(W * 0.8, H * (wide ? 0.2 : 0.15), q * 0.5, q * 0.5), with: .color(Color(hex: 0xfdf6d8, opacity: 0.9)))                  // 겨울 해
        ctx.fill(ellipsePath(W * 0.8, H * (wide ? 0.2 : 0.15), q * 0.95, q * 0.95), with: .color(Color(hex: 0xfdf6d8, opacity: 0.25)))
        Qe.cloud(ctx, (W * 0.3 + T * 4).truncatingRemainder(dividingBy: W + 300) - 150, H * 0.24, q * 0.6, o: 0.8); Qe.cloud(ctx, (W * 0.9 + T * 2.5).truncatingRemainder(dividingBy: W + 300) - 150, H * 0.36, q * 0.4, o: 0.6)
        var mt = Path()                                                                      // 먼 산
        mt.move(to: CGPoint(x: -BLEED, y: hz + 20)); mt.addLine(to: CGPoint(x: W * 0.02, y: hz - q * 1.5)); mt.addLine(to: CGPoint(x: W * 0.3, y: hz - q * 3.0)); mt.addLine(to: CGPoint(x: W * 0.52, y: hz - q * 1.5))
        mt.addLine(to: CGPoint(x: W * 0.72, y: hz - q * 2.5)); mt.addLine(to: CGPoint(x: W * 1.02, y: hz - q * 0.9)); mt.addLine(to: CGPoint(x: W + BLEED, y: hz + 20)); mt.closeSubpath()
        ctx.fill(mt, with: .color(Color(hex: 0xc3d9ea)))
        for (px, ph) in [(0.3, 3.0), (0.72, 2.5)] {
            var cap = Path(); let x = W * px, y = hz - q * ph
            cap.move(to: CGPoint(x: x, y: y)); cap.addLine(to: CGPoint(x: x + q * 0.75, y: y + q * 0.72)); cap.addLine(to: CGPoint(x: x + q * 0.28, y: y + q * 0.56)); cap.addLine(to: CGPoint(x: x, y: y + q * 0.8))
            cap.addLine(to: CGPoint(x: x - q * 0.3, y: y + q * 0.56)); cap.addLine(to: CGPoint(x: x - q * 0.78, y: y + q * 0.72)); cap.closeSubpath()
            ctx.fill(cap, with: .color(.white))
        }
        Qe.hill(ctx, W, H, y: hz, amp: q * 0.4, len: W * 0.3, phase: 2, Color(hex: 0xe3eef6))
        for (i, x) in (pad ? [0.05, 0.36, 0.5, 0.64, 0.95] : [0.5, 0.66]).enumerated() { Qe.pine(ctx, W * x, hz + q * 0.2, q * (0.5 + 0.1 * Double(i % 2)), t: T, snow: true, c: 0x6fb3a0, shadow: false) }
        // 오두막: 창에 불이 켜져 있고 굴뚝에서 연기가 난다
        let c = cabin, d = ctx.pen(c.x, c.y, k: c.k)
        d.r(0.38, -2.3, 0.34, 0.8, 0.04, Color(hex: 0x9a6a44)); d.r(-1.1, -1.25, 2.2, 1.25, 0.08, Color(hex: 0xc48a5a))
        for y in [-0.95, -0.62, -0.3] { d.r(-1.1, y, 2.2, 0.06, 0, .black.opacity(0.1)) }
        d.p([(-1.4, -1.15), (0, -2.25), (1.4, -1.15)], Color(hex: 0x9a5a44)); d.p([(-1.4, -1.15), (0, -2.25), (1.4, -1.15), (1.1, -1.15), (0, -1.98), (-1.1, -1.15)], .white)
        d.r(0.32, -2.42, 0.46, 0.16, 0.08, .white)
        d.r(-0.8, -0.95, 0.62, 0.56, 0.08, Color(hex: 0xffe08a)); d.r(-0.52, -0.95, 0.06, 0.56, 0, Color(hex: 0x9a6a44)); d.r(-0.8, -0.7, 0.62, 0.06, 0, Color(hex: 0x9a6a44))
        d.r(0.2, -0.86, 0.5, 0.86, 0.08, Color(hex: 0x8a5a3c)); d.e(0.58, -0.42, 0.05, 0.05, .mustard)
        ctx.fill(ellipsePath(c.x - c.k * 0.5, c.y - c.k * 0.66, c.k * 0.75, c.k * 0.6), with: .color(Color(hex: 0xffe08a, opacity: 0.16 + 0.05 * sin(T * 2.3))))
        // 가까운 눈밭과 둔덕, 눈 얹은 전나무
        Qe.hill(ctx, W, H, y: hz + q * 0.75, amp: q * 0.22, len: W * 0.42, phase: 4.2, Color(hex: 0xf3f8fc), Color(hex: 0xe1ecf4))
        Qe.pine(ctx, W * (wide ? 0.06 : 0.05), hz + q * 1.7, q * 0.95 * (1 + Qe.squash(shake, amp: 0.05)), t: T + (shake < 0.8 ? sin(shake * 20) * 3 : 0), snow: shake > 0.8)
        Qe.pine(ctx, W * (wide ? 0.97 : 0.99), hz + q * 1.3, q * 0.8, t: T + 1, snow: true)
        if pad || wide { Qe.pine(ctx, W * 0.33, hz + q * 1.1, q * 0.62, t: T + 2, snow: true) }
        for i in 0..<5 { let f = Double(i); ctx.fill(ellipsePath(W * (0.1 + 0.2 * f) + sin(f * 3) * 30, gy + (H - gy) * (0.2 + 0.5 * (f * 0.618).truncatingRemainder(dividingBy: 1)), q * (0.9 + 0.3 * sin(f)), q * 0.16), with: .color(Color(hex: 0xd3e2ee, opacity: 0.6))) }
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0, !balls.isEmpty else { return }
        let T = clock.T
        drawSnowland(ctx)
        for t in tracks {   // 굴린 자국
            let h = min(t.w * 0.45, 22)
            ctx.fill(Path(roundedRect: CGRect(x: t.x0 - t.w * 0.5, y: gy - h * 0.55, width: t.x1 - t.x0 + t.w, height: h), cornerRadius: h / 2), with: .color(Color(hex: 0xd3e2ee)))
            ctx.fill(Path(roundedRect: CGRect(x: t.x0 - t.w * 0.5, y: gy - h * 0.55, width: t.x1 - t.x0 + t.w, height: h * 0.3), cornerRadius: h * 0.15), with: .color(Color(hex: 0xc3d5e3, opacity: 0.7)))
        }
        // 지켜보는 토끼
        let cheer = bunny.joy < 1.1 || phase == 2
        bunny.draw(ctx, bunnyAt.x, bunnyAt.y, k: fk, armL: cheer ? 2.6 + sin(T * 9) * 0.15 : 0.42, armR: cheer ? 2.6 - sin(T * 9) * 0.15 : 0.42)
        for i in balls.indices where balls[i].on < 0 { Qe.shadow(ctx, balls[i].x, gy + 2, balls[i].r * (held(i) ? 0.7 : 1.0), o: held(i) ? 0.05 : 0.09) }
        if phase == 0, let g = grabs.values.first(where: { $0.ball >= 0 }), balls[g.ball].r >= r0 * 1.25 {   // 든 눈덩이를 올릴 수 있는 자리가 빛난다
            for j in balls.indices where j != g.ball && !covered(j) && balls[j].r >= r0 * 1.25 { Qe.glow(ctx, balls[j].x, balls[j].y - balls[j].r * 1.1, balls[j].r * 0.9, .mustard, t: T, o: 0.6) }
        }
        let order = balls.indices.sorted { (held($0) ? 1 : 0, -balls[$0].y) < (held($1) ? 1 : 0, -balls[$1].y) }
        for i in order { ball(ctx, i) }
        // 꾸밀 것: 썰매에서 기다리거나 눈사람에 달려 있다
        if phase > 0 {
            let a = home(0), b = home(4), sl = CGRect(x: a.x - ps * 1.5, y: a.y - ps * 0.5, width: b.x - a.x + ps * 3, height: ps * 1.15)
            Qe.shadow(ctx, sl.midX, sl.maxY + ps * 0.42, sl.width * 0.5, o: 0.07)
            for s in [0.22, 0.78] { ctx.fill(Path(roundedRect: CGRect(x: sl.minX + sl.width * s - 5, y: sl.maxY - 4, width: 10, height: ps * 0.44), cornerRadius: 4), with: .color(Color(hex: 0x8a6238))) }
            var run = Path(); run.move(to: CGPoint(x: sl.minX - ps * 0.5, y: sl.maxY - ps * 0.3)); run.addQuadCurve(to: CGPoint(x: sl.minX + ps * 0.1, y: sl.maxY + ps * 0.4), control: CGPoint(x: sl.minX - ps * 0.6, y: sl.maxY + ps * 0.4)); run.addLine(to: CGPoint(x: sl.maxX + ps * 0.3, y: sl.maxY + ps * 0.4))
            ctx.stroke(run, with: .color(Color(hex: 0x8a6238)), style: StrokeStyle(lineWidth: 7, lineCap: .round, lineJoin: .round))
            Qe.wood(ctx, sl, radius: ps * 0.3, .coral, grain: false, under: 6)
            for f in [0.33, 0.66] { ctx.fill(Path(CGRect(x: sl.minX, y: sl.minY + sl.height * f - 1.5, width: sl.width, height: 3)), with: .color(.black.opacity(0.1))) }
        }
        for (i, it) in items.enumerated() {
            let lifted = grabs.values.contains { $0.item == i }
            let q = it.done ? spot(it.kind) : (x: it.x, y: it.y - ps * 0.5 + (lifted ? 0 : sin(T * 3 + Double(i)) * 2.5), k: ps * (lifted ? 1.25 : 1))
            if !it.done, !lifted, phase == 1, grabs.isEmpty, i == items.firstIndex(where: { !$0.done }) { Qe.glow(ctx, q.x, q.y, ps * 1.3, .mustard, t: T, o: 0.5) }
            let pop = it.done ? Qe.squash(it.t, amp: 0.25) : 0
            var g = ctx
            g.translateBy(x: q.x, y: q.y); g.scaleBy(x: 1 + pop, y: 1 - pop)
            if lifted { g.rotate(by: .radians(sin(T * 9) * 0.06)) }
            if it.done, it.kind == 4, phase == 2 { g.rotate(by: .radians(sin(doneT * 8) * 0.35 - 0.2)) }   // 손 흔들기
            if it.done, it.kind == 1, phase == 2 { g.rotate(by: .radians(sin(doneT * 4) * 0.08)); g.translateBy(x: 0, y: -abs(sin(doneT * 4)) * q.k * 0.12) }   // 모자가 들썩
            g.volume(CGRect(x: -q.k * 1.1, y: -q.k * 1.1, width: q.k * 2.2, height: q.k * 2.2)) { l in piece(Pen(g: l, k: q.k), it.kind) }
        }
        // 내리는 눈(화면 맨 앞)
        for i in 0..<(Qe.pad(W, H) ? 34 : 20) {
            let f = Double(i), x = (f * 0.618 + sin(T * 0.4 + f) * 0.025).truncatingRemainder(dividingBy: 1) * W
            let y = (f * 0.37 + T * 0.035 * (1 + f.truncatingRemainder(dividingBy: 3))).truncatingRemainder(dividingBy: 1) * H * 0.98, r = 2.5 + f.truncatingRemainder(dividingBy: 3) * 1.2
            ctx.fill(ellipsePath(x, y, r, r), with: .color(.white.opacity(0.9)))
        }
        sparks.draw(ctx)
    }

    // MARK: 손
    private func puff(_ x: Double, _ y: Double, _ n: Int = 3) {
        for _ in 0..<n { sparks.add(6, x + Double.random(in: -12...12), y, vx: Double.random(in: -40...40), vy: -50, life: 0.6, size: 0.6) }
    }
    private func drop(_ i: Int) {
        let b = balls[i], grown = b.r >= r0 * 1.25
        let near = balls.indices.filter { $0 != i && !covered($0) && abs(b.x - balls[$0].x) < balls[$0].r + b.r * 0.6 }.min { abs(b.x - balls[$0].x) < abs(b.x - balls[$1].x) }
        guard let j = near else { S.crunch(0.3); return }
        guard grown, balls[j].r >= r0 * 1.25 else { balls[i].wob = 0; balls[j].wob = 0; Cheer.nope(); return }   // 아직 작다: 더 굴리자
        balls[i].on = j; balls[i].x = balls[j].x
        S.thock(); S.crunch(0.5); puff(balls[j].x, balls[j].y - balls[j].r, 5)
        guard balls[j].on >= 0 else { Cheer.good(0); return }
        snow = [balls[j].on, j, i]; phase = 1   // 셋이 쌓였다
        items = (0..<5).map { Item(kind: $0, x: home($0).x, y: H + ps * 2) }
        Cheer.good(2); bunny.cheer(); sparks.burst(b.x, balls[j].y, n: 10, colors: [.white, .sky])
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        let x = Double(p.x), y = Double(p.y)
        switch phase {
        case .began:
            if let i = items.indices.first(where: { !items[$0].done && hypot(x - items[$0].x, y - items[$0].y) < max(40, ps * 1.3) }), doneT < 0 {
                grabs[id] = Grab(item: i); S.pop(); Haptic.buzz(5); return
            }
            let hit = balls.indices.filter { hypot(x - balls[$0].x, y - balls[$0].y) < max(balls[$0].r * 1.3, 38) }
                .min { hypot(x - balls[$0].x, y - balls[$0].y) < hypot(x - balls[$1].x, y - balls[$1].y) }
            guard let i = hit else {
                let q = clamp(u * 0.11, 40, 64)
                if hypot(x - bunnyAt.x, y - (bunnyAt.y - fk * 1.5)) < fk * 1.3 { bunny.cheer(); S.boing(PENTA[6], 0.4); Haptic.buzz(5); sparks.hearts(x, y - 24, n: 1) }   // 토끼: 간질간질
                else if hypot(x - W * (wide ? 0.06 : 0.05), y - (H * 0.56 + q * 0.4)) < q * 1.4 { shake = 0; S.crunch(0.5); Haptic.buzz(5); for _ in 0..<8 { sparks.add(3, x + Double.random(in: -30...30), y - 20, vx: Double.random(in: -30...30), vy: -20, life: 0.9, c: .white, size: 1.2) } }   // 전나무: 눈이 후두둑
                else { S.crunch(0.25); puff(x, y); if y > H * 0.6 { sparks.add(3, x, y, vy: -90, life: 0.5, c: .white, size: 1.3) } }
                return
            }
            if self.phase > 0 || covered(i) || held(i) {   // 쌓인 눈덩이는 흔들리기만
                for j in balls.indices where self.phase > 0 || j == i { balls[j].wob = 0 }
                S.crunch(0.4); Haptic.buzz(4)
                if self.phase == 2 { S.pop(); sparks.hearts(x, y - 20, n: 1) }
                return
            }
            balls[i].on = -1
            grabs[id] = Grab(ball: i); S.crunch(0.4); Haptic.buzz(5)
        case .moved:
            guard var g = grabs[id] else { return }
            if g.item >= 0 { items[g.item].x = x; items[g.item].y = y - 30; return }
            let i = g.ball, nx = clamp(x, balls[i].r, W - balls[i].r)
            if y > gy - rmax * 2.6 {   // 땅 위: 구르면서 커진다
                let d = nx - balls[i].x
                balls[i].rot += d / balls[i].r
                balls[i].r = min(rmax, balls[i].r + abs(d) * (rmax - r0) / 650)
                balls[i].y = gy - balls[i].r
                g.step += abs(d)
                if g.track < 0, tracks.count < 14 { tracks.append((nx, nx, balls[i].r)); g.track = tracks.count - 1 }
                if g.track >= 0 { tracks[g.track].x0 = min(tracks[g.track].x0, nx); tracks[g.track].x1 = max(tracks[g.track].x1, nx); tracks[g.track].w = max(tracks[g.track].w, balls[i].r) }
                if g.step > 26 { g.step = 0; S.crunch(0.35); Haptic.buzz(4); puff(nx, gy, 1) }
            } else { balls[i].y = y - balls[i].r - 24; g.track = -1 }   // 들어 올렸다
            balls[i].x = nx
            grabs[id] = g
        case .ended:
            guard let g = grabs.removeValue(forKey: id) else { return }
            if g.ball >= 0 { drop(g.ball); return }
            let it = items[g.item], m = balls[snow[1]], t = balls[snow[2]]
            guard abs(it.x - m.x) < m.r * 2.5 + 30, it.y > t.y - t.r * 2 - 40, it.y < gy + 20 else { Cheer.nope(); return }   // 쟁반으로 돌아간다
            items[g.item].done = true; items[g.item].t = 0
            for j in balls.indices { balls[j].wob = 0 }
            let n = items.filter { $0.done }.count
            Cheer.good(n); puff(it.x, it.y); bunny.cheer()
            if n == 5 { self.phase = 2; doneT = 0; Cheer.win(&sparks, t.x, t.y) }
        }
    }
}

extension Play {
    static let snowman = Play(id: "snowman", name: "눈사람", hint: "눈덩이를 굴려 키우고 쌓아서 꾸며요.", make: { QeHost.make { SnowmanPlay() } }) { g, t in
        let d = g.pen(40, 86, k: 20), x = sin(t * 1.2) * 0.9, white = Color(hex: 0xfbfdff), shade = Color(hex: 0xcfdfec), wave = sin(t * 5) * 0.2
        d.e(0, -0.75, 0.8, 0.78, shade); d.e(-0.04, -0.8, 0.76, 0.72, white); d.e(0, -1.9, 0.55, 0.53, shade); d.e(-0.03, -1.94, 0.52, 0.49, white)
        d.l([(0.6, -1.0), (1.2, -1.5 + wave)], .walnut, 0.09); d.l([(-0.6, -1.0), (-1.15, -1.3)], .walnut, 0.09)        // 나뭇가지 팔(한쪽은 흔든다)
        d.r(-0.52, -1.5, 1.04, 0.24, 0.1, .coral); d.r(0.14, -1.45, 0.24, 0.6, 0.08, .coral)                          // 목도리
        d.r(-0.36, -3.0, 0.72, 0.62, 0.08, .ink); d.r(-0.6, -2.46, 1.2, 0.16, 0.07, .ink); d.r(-0.36, -2.62, 0.72, 0.14, 0, .coral)   // 모자
        d.eyes(0, -2.0, 0.2, 0.07); d.p([(0, -1.9), (0.5, -1.82), (0, -1.74)], Color(hex: 0xf28a3a)); for y in [-1.0, -0.6] { d.e(0, y, 0.07, 0.07, .ink) }
        let bx = 1.9 + x * 0.3                                                                                            // 굴러다니는 작은 눈덩이
        d.e(bx, -0.4, 0.42, 0.42, shade); d.e(bx - 0.03, -0.44, 0.39, 0.37, white); d.e(bx + cos(x * 3) * 0.2, -0.42 + sin(x * 3) * 0.2, 0.07, 0.05, shade)
    }
}
