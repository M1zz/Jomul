import SwiftUI

/// 눈사람: 눈밭에서 작은 눈덩이를 땅을 따라 끌면 데굴데굴 구르며 커지고(뽀드득 소리, 눈 위에 자국) ,
/// 다른 눈덩이 위에 놓으면 쌓인다(큰 것이 아래면 든든하고, 아니면 흔들흔들 — 그래도 된다).
/// 셋을 쌓으면 당근 코·모자·목도리·나뭇가지 팔이 나오고, 다 달아 주면 눈을 뜨고 손을 흔든다.
final class SnowmanPlay: ToyModel {
    private struct Ball { var x: Double; var r: Double; var y = 0.0; var rot = 0.0; var on = -1; var wob = 9.0 }   // on: 밑에 깔린 눈덩이(-1은 땅)
    private struct Item { var kind: Int; var x = 0.0, y = 0.0; var done = false }                                   // 0 당근, 1 모자, 2 목도리, 3·4 팔
    private struct Grab { var ball = -1; var item = -1; var step = 0.0; var track = -1 }

    private var clock = Clock(), sparks = Sparks()
    private var W = 0.0, H = 0.0
    private var u: Double { min(W, H) }
    private var balls: [Ball] = [], items: [Item] = [], snow: [Int] = []   // snow: 아래·가운데·위
    private var tracks: [(x0: Double, x1: Double, w: Double)] = []
    private var grabs: [Int: Grab] = [:]
    private var phase = 0, doneT = -1.0, hat = Color.coral

    private var gy: Double { H * 0.8 }
    private var rmax: Double { min(u * 0.16, H * 0.1) }
    private var r0: Double { rmax * 0.42 }
    private var ps: Double { clamp(u * 0.07, 24, 40) }
    private func home(_ i: Int) -> (x: Double, y: Double) { (W * (0.5 + Double(i - 2) * 0.17), H * 0.93) }
    private func covered(_ i: Int) -> Bool { balls.contains { $0.on == i } }
    private func held(_ i: Int) -> Bool { grabs.values.contains { $0.ball == i } }

    private func fresh() {
        let xs = [0.2, 0.5, 0.8].shuffled()
        balls = (0..<3).map { Ball(x: W * (xs[$0] + Double.random(in: -0.05...0.05)), r: r0 * Double.random(in: 0.9...1.1), y: gy - r0) }
        items = []; snow = []; tracks = []; grabs = [:]; phase = 0; doneT = -1
        hat = [Color.coral, .sky, .plum, .sage].randomElement() ?? .coral
    }

    func tick(_ date: Date, _ size: CGSize) {
        if balls.isEmpty || abs(W - size.width) > 1 || abs(H - size.height) > 1 { W = size.width; H = size.height; fresh() }
        let dt = clock.step(date); sparks.tick(dt)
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
        let b = balls[i], r = b.r, T = clock.T
        var dx = b.wob < 0.4 ? sin(b.wob * 40) * 4 : 0
        if b.on >= 0, r > balls[b.on].r * 1.05 { dx += sin(T * 3 + Double(i)) * r * 0.07 }   // 작은 것 위의 큰 것은 흔들흔들
        var g = ctx
        g.translateBy(x: b.x + dx, y: b.y)
        let round = ellipsePath(0, 0, r, r)
        g.volume(CGRect(x: -r, y: -r, width: r * 2, height: r * 2)) { l in
            l.fill(round, with: .color(Color(hex: 0xd6e4ef)))
            var c = l
            c.clip(to: round)
            c.fill(ellipsePath(-r * 0.1, -r * 0.16, r, r), with: .color(.white))
            for j in 0..<3 { let a = b.rot + Double(j) * 2.1; c.fill(ellipsePath(cos(a) * r * 0.55, sin(a) * r * 0.55, r * 0.09, r * 0.07, a), with: .color(Color(hex: 0xc4d6e4))) }
        }
        g.stroke(round, with: .color(Color(hex: 0xb4c8d8)), lineWidth: 1.5)
        guard phase > 0, snow.count == 3 else { return }
        let d = Pen(g: g, k: r)
        if i == snow[1] { for y in [-0.35, 0.1] { d.e(0, y, 0.09, 0.09, .ink) } }
        if i == snow[2] {
            if phase == 2, sin(T * 1.7) < 0.96 { d.eyes(0, -0.22, 0.34, 0.1); d.smile(0, 0.42, 0.22); d.blush(0, 0.3, 0.6) }
            else { for s in [-1.0, 1.0] { d.l([(s * 0.34 - 0.12, -0.2), (s * 0.34, -0.13), (s * 0.34 + 0.12, -0.2)], .ink, 0.05) } }
        }
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0, !balls.isEmpty else { return }
        let T = clock.T
        Backdrops.outdoor(ctx, W, H, sky: (0xb4d6ee, 0xe6f1f8), ground: (0xf6fafd, 0xe2edf5), hz: 0.56)
        for (x, kk) in [(0.1, 0.07), (0.9, 0.085), (0.72, 0.05)] { ctx.thing(.pine, W * x, H * 0.6, k: u * kk, t: T) }
        for i in 0..<16 {   // 내리는 눈
            let f = Double(i), x = (f * 0.618 + sin(T * 0.4 + f) * 0.02).truncatingRemainder(dividingBy: 1) * W
            let y = (f * 0.37 + T * 0.04 * (1 + f.truncatingRemainder(dividingBy: 3))).truncatingRemainder(dividingBy: 1) * H * 0.85
            ctx.fill(ellipsePath(x, y, 3, 3), with: .color(.white.opacity(0.85)))
        }
        for t in tracks {   // 굴린 자국
            let h = min(t.w * 0.5, 14)
            ctx.fill(Path(roundedRect: CGRect(x: t.x0 - t.w * 0.5, y: gy - h * 0.6, width: t.x1 - t.x0 + t.w, height: h), cornerRadius: h / 2), with: .color(Color(hex: 0xd3e2ee)))
        }
        for i in balls.indices where balls[i].on < 0 && !held(i) { Backdrops.shadow(ctx, balls[i].x, gy, balls[i].r) }
        let order = balls.indices.sorted { (held($0) ? 1 : 0, -balls[$0].y) < (held($1) ? 1 : 0, -balls[$1].y) }
        for i in order { ball(ctx, i) }
        // 꾸밀 것: 쟁반에서 기다리거나 눈사람에 달려 있다
        if phase > 0 { Backdrops.tray(ctx, CGRect(x: home(0).x - ps * 1.4, y: home(0).y - ps * 1.0, width: home(4).x - home(0).x + ps * 2.8, height: ps * 2.0), radius: ps * 0.6) }
        for (i, it) in items.enumerated() {
            let lifted = grabs.values.contains { $0.item == i }
            let q = it.done ? spot(it.kind) : (x: it.x, y: it.y + (lifted ? 0 : sin(T * 3 + Double(i)) * 2.5), k: ps * (lifted ? 1.25 : 1))
            var g = ctx
            g.translateBy(x: q.x, y: q.y)
            if it.done, it.kind == 4, phase == 2 { g.rotate(by: .radians(sin(doneT * 8) * 0.35 - 0.2)) }   // 손 흔들기
            g.volume(CGRect(x: -q.k * 1.1, y: -q.k * 1.1, width: q.k * 2.2, height: q.k * 2.2)) { l in piece(Pen(g: l, k: q.k), it.kind) }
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
        Cheer.good(2); sparks.burst(b.x, balls[j].y, n: 10, colors: [.white, .sky])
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
            guard let i = hit else { S.crunch(0.25); puff(x, y); return }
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
            if g.item >= 0 { items[g.item].x = x; items[g.item].y = y - 34; return }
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
            items[g.item].done = true
            let n = items.filter { $0.done }.count
            Cheer.good(n); puff(it.x, it.y)
            if n == 5 { self.phase = 2; doneT = 0; Cheer.win(&sparks, t.x, t.y) }
        }
    }
}

extension Play {
    static let snowman = Play(id: "snowman", name: "눈사람", hint: "눈덩이를 굴려 키우고 쌓아서 꾸며요.", make: { SnowmanPlay() }) { g, t in
        let d = g.pen(50, 86, k: 20), x = sin(t * 1.2) * 0.9
        d.e(-0.5, -0.75, 0.75, 0.75, .white); d.e(-0.5, -1.9, 0.5, 0.5, .white); d.eyes(-0.5, -1.98, 0.18, 0.06)
        d.p([(-0.5, -1.86), (-0.05, -1.78), (-0.5, -1.72)], Color(hex: 0xf28a3a))
        d.e(1.1 + x * 0.3, -0.36, 0.36, 0.36, .white); d.e(1.1 + x * 0.3 + cos(x * 3) * 0.18, -0.36 + sin(x * 3) * 0.18, 0.06, 0.06, Color(hex: 0xc4d6e4))
    }
}
