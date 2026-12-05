import SwiftUI

/// 인형 속 인형: 서랍장 위의 큰 인형을 누르면 뽁 열리고 안에서 더 작은 인형이 나온다(다섯 개).
/// 처음엔 인형 하나를 가까이서 보고, 식구가 늘수록 눈이 뒤로 물러난다.
/// 다 나오면 흩어져 선 인형을 끌어 키 순서로 줄 세운다. 줄이 맞으면 올라가는 음계를 부르고 다시 서로의 안으로 쏙 들어간다.
final class DollsPlay: ToyModel {
    private struct Doll { var x = 0.0, y = 0.0; var slot = 0; var lid = QbSpring(); var hop = 9.0; var out = false; var sq = QbSpring(1); var lean = QbSpring(); var lift = 0.0 }
    private static let paints: [UInt32] = [Qb.coral, Qb.sky, Qb.mustard, Qb.sage, Qb.plum, Qb.orange, 0xe98fb0]
    private static let scale = [1.0, 0.85, 0.7, 0.56, 0.44]

    private var clock = Clock(), sparks = Sparks()
    private var W = 0.0, H = 0.0
    private var u: Double { Qb.unit(W, H) }
    private var big: Bool { Qb.big(W, H) }
    private var base: Double { min(W * 0.395, H * 0.5, 250) }     // 가장 큰 인형의 키
    private var floorY: Double { H * (big ? 0.68 : W > H ? 0.8 : 0.7) }      // 인형이 서는 높이(서랍장 위)
    private var dolls = [Doll](repeating: Doll(), count: 5)
    private var held: [Int: Int] = [:]                       // 손가락 → 인형
    private var phase = 0                                    // 0 열기, 1 줄 세우기, 2 노래하고 들어가기
    private var current = 0, openT = -1.0, pt = 0.0, sung = 0, won = false, hue = 0
    private var zoom = QbSpring(1), gaze = QbGaze(), idle = 0.0
    private let demo = Int(ProcessInfo.processInfo.environment["JOMUL_DEMO"] ?? "") ?? 0
    private var demoDone = false

    private func hgt(_ i: Int) -> Double { base * Self.scale[i] }
    private func wid(_ i: Int) -> Double { hgt(i) * 0.66 }
    private func note(_ i: Int) -> Double { PENTA[i * 2] }
    /// 자리(왼쪽부터)마다의 가운데 x: 지금 서 있는 인형들의 너비만큼 붙여 세운다
    private var centers: [Double] {
        var order = [Int](repeating: 0, count: 5)
        for i in 0..<5 { order[dolls[i].slot] = i }
        let gap = base * 0.012, total = (0..<5).reduce(0) { $0 + wid($1) } + gap * 4
        var x = W / 2 - total / 2, out: [Double] = []
        for s in 0..<5 { let w = wid(order[s]); out.append(x + w / 2); x += w + gap }
        return out
    }
    /// 가까이 당겨 보는 정도: 처음엔 인형 하나가 화면 가득, 다 나오면 1
    private var zoomTo: Double {
        let z0 = clamp(min(W * 0.56 / wid(0), H * 0.46 / base), 1, big ? 1.45 : 2.2)   // 큰 화면에서는 덜 당겨서 인형은 손 크기로, 벽의 창·선반·액자가 함께 보이게
        return phase == 0 ? 1 + (z0 - 1) * (1 - Double(current) / 4) : 1
    }
    private func world(_ p: CGPoint) -> CGPoint { CGPoint(x: (p.x - W / 2) / zoom.x + W / 2, y: (p.y - floorY) / zoom.x + floorY) }

    private func newRound() {
        let spots = [0, 1, 3, 4].shuffled()                  // 막내는 늘 가운데에 남으므로 처음부터 줄이 맞을 수는 없다
        for i in 0..<5 { dolls[i] = Doll(x: W / 2, y: floorY, slot: i < 4 ? spots[i] : 2) }
        phase = 0; current = 0; openT = -1; pt = 0; sung = 0; won = false; held = [:]; idle = 0
    }

    func tick(_ date: Date, _ size: CGSize) {
        let fresh = W != size.width || H != size.height
        W = size.width; H = size.height
        let dt = clock.step(date); sparks.tick(dt); gaze.tick(dt)
        if fresh { newRound(); zoom = QbSpring(zoomTo) }
        if demo > 0, !demoDone, clock.T > 0.3 {               // (확인용) 1: 다 나와 흩어짐, 2: 줄 맞춰 노래, 3: 둘째가 나오는 중
            demoDone = true
            if demo == 3 { openT = 0.2 }
            else { for i in 0..<5 { dolls[i].out = true }; current = 4; phase = 1; if demo == 2 { for i in 0..<5 { dolls[i].slot = i }; phase = 2 } }
        }
        zoom.step(zoomTo, dt, k: 30, c: 9)
        idle += dt
        if openT >= 0 {
            openT += dt
            if demo == 3 { openT = min(openT, 0.42) }
            if openT > 0.55 {                                // 뚜껑이 열린 채 옆으로 비켜서고, 속 인형이 주인공이 된다
                dolls[current].out = true; current += 1; openT = -1
                dolls[current].hop = 0; dolls[current].sq.v = 2.5; S.wood(note(current), 0.6)
                if current == 4 { phase = 1; dolls[4].out = true }
            }
        }
        if phase == 0, openT < 0, idle > 3.5 { idle = 0; dolls[current].hop = 0.12; dolls[current].sq.v = 1.6 }   // "나를 열어 봐" 하고 가끔 들썩인다
        if phase == 2 {
            pt += dt
            if sung < 5, pt > 0.3 + 0.28 * Double(sung) {
                dolls[sung].hop = 0; dolls[sung].sq.v = 2.5; S.glass(note(sung), 0.7); Haptic.buzz(4)
                sparks.add(5, dolls[sung].x, floorY - hgt(sung) * 1.05, vy: -70); sung += 1
            }
            if pt > 2.7, !won { won = true; S.thock(); Cheer.win(&sparks, W / 2, floorY - base * 0.6) }
            if pt > (demo == 2 ? 99 : 5.3) { hue += 1; newRound(); S.pop() }
        }
        let nesting = phase == 2 && pt > 2.0
        let cs = centers
        for i in 0..<5 {
            var d = dolls[i]
            d.hop += dt
            let opening = (i == current && openT >= 0.1) || (i == 0 && nesting && pt < 2.6)
            d.lid.step(opening ? 1 : 0, dt, k: 200, c: opening ? 12 : 20)
            d.sq.step(1, dt, k: 260, c: 11)
            let isHeld = held.values.contains(i)
            d.lift += ((isHeld ? 1 : 0) - d.lift) * min(1, dt * 14)
            var vx = 0.0
            if !isHeld {
                let tx = d.out && !nesting ? cs[d.slot] : W / 2, before = d.x
                d.x += (tx - d.x) * min(1, dt * 8); d.y += (floorY - d.y) * min(1, dt * 12)
                vx = dt > 0 ? (d.x - before) / dt : 0
            }
            d.lean.step(clamp(vx * 0.0006, -0.25, 0.25), dt, k: 120, c: 10)      // 옮겨 가는 쪽으로 기울었다가 흔들 서기
            dolls[i] = d
        }
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        var g = ctx
        g.translateBy(x: W / 2, y: floorY); g.scaleBy(x: zoom.x, y: zoom.x); g.translateBy(x: -W / 2, y: -floorY)
        drawRoom(g)
        if phase == 0 {
            for i in 0..<current { drawDoll(g, i) }
            if openT >= 0, current < 4 { drawDoll(g, current + 1, peek: clamp((openT - 0.1) / 0.3, 0, 1)) }
            drawDoll(g, current)
        } else {
            for i in (0..<5).reversed() where !held.values.contains(i) { drawDoll(g, i) }
            for i in held.values.sorted() { drawDoll(g, i) }
        }
        sparks.draw(g)
    }

    /// 서랍장 위: 벽에는 선반과 액자, 발밑에는 레이스 깔개
    private func drawRoom(_ ctx: GraphicsContext) {
        let u = u, T = clock.T, land = W > H, back = floorY - u * 0.1, edge = floorY + u * 0.11
        Qb.room(ctx, W, H, wall: 0xf8e9c2, floor: 0xe2bf8f, floorY: back, pattern: 1, trim: 0xfbf0d4)
        // 벽
        let sy = max(H * 0.14, floorY - base * 1.55 - u * 0.2)
        if !land || big {
            let sx = W * (big ? 0.26 : 0.3)
            Qb.shelf(ctx, x: sx, y: sy + u * 0.2, w: u * 0.5, th: u * 0.028)
            Qb.knick(ctx, 1, sx - u * 0.1, sy + u * 0.2, k: u * 0.09); Qb.plant(ctx, sx + u * 0.12, sy + u * 0.2, k: u * 0.13, T: T)
            Qb.picture(ctx, CGRect(x: W * (big ? 0.7 : 0.72) - u * 0.1, y: sy, width: u * 0.22, height: u * 0.26), 1, T: T)
        } else {
            Qb.picture(ctx, CGRect(x: W * 0.12 - u * 0.1, y: H * 0.16, width: u * 0.24, height: u * 0.28), 1, T: T)
            Qb.picture(ctx, CGRect(x: W * 0.88 - u * 0.13, y: H * 0.2, width: u * 0.26, height: u * 0.2), 5, frame: 0xfffaf0, T: T)
        }
        if big {
            let ww = u * 0.4
            Qb.window(ctx, CGRect(x: W * 0.5 - ww / 2, y: sy - u * 0.12, width: ww, height: ww * 0.95), T: T, curtain: 0xf3b9a6)
            Qb.picture(ctx, CGRect(x: W * 0.88 - u * 0.1, y: sy + u * 0.12, width: u * 0.18, height: u * 0.18), 0, frame: 0xfffaf0, T: T)
            Qb.knick(ctx, 5, W * 0.5 - base * 1.75, floorY + u * 0.02, k: u * 0.26, T: T)
            Qb.knick(ctx, 0, W * 0.5 + base * 1.75, floorY + u * 0.03, k: u * 0.2)
        }
        // 서랍장 앞면
        let front = CGRect(x: -BLEED, y: edge, width: W + BLEED * 2, height: H + BLEED - edge)
        ctx.fill(Path(front), with: .color(Qb.c(0xd4ab78)))
        ctx.fill(Path(CGRect(x: -BLEED, y: edge, width: W + BLEED * 2, height: u * 0.035)), with: .linearGradient(Gradient(colors: [Qb.c(0x3a2640, 0.22), Qb.c(0x3a2640, 0)]), startPoint: CGPoint(x: 0, y: edge), endPoint: CGPoint(x: 0, y: edge + u * 0.035)))
        let lip = CGRect(x: -BLEED, y: edge - u * 0.03, width: W + BLEED * 2, height: u * 0.045)
        ctx.fill(Path(lip), with: .color(Qb.c(0xebcb9c))); ctx.fill(Path(CGRect(x: -BLEED, y: lip.maxY - u * 0.012, width: W + BLEED * 2, height: u * 0.012)), with: .color(Qb.c(0xc79a66)))
        let dwid = min(W * 0.46, u * 0.75), dh = u * 0.26
        var row = 0, y = edge + u * 0.07
        while y < H + 40 {
            var x = W / 2 - dwid * (row % 2 == 0 ? 1.0 : 1.5) - dwid * 2
            while x < W + BLEED {
                let r = CGRect(x: x + u * 0.02, y: y, width: dwid - u * 0.04, height: dh)
                ctx.fill(Path(roundedRect: r, cornerRadius: u * 0.03), with: .color(Qb.c(0xc79a66)))
                ctx.fill(Path(roundedRect: r.insetBy(dx: u * 0.012, dy: u * 0.012).offsetBy(dx: 0, dy: -u * 0.004), cornerRadius: u * 0.022), with: .color(Qb.c(0xddb783)))
                Qb.ball(ctx, Double(r.midX), Double(r.midY), u * 0.028, 0xfbf0d4)
                x += dwid
            }
            y += dh + u * 0.04; row += 1
        }
        // 레이스 깔개
        let rx = base * 1.5, ry = u * 0.085
        for j in 0..<28 { let a = Double(j) / 28 * TAU; ctx.fill(ellipsePath(W / 2 + cos(a) * rx, floorY + u * 0.005 + sin(a) * ry, u * 0.02, u * 0.014), with: .color(Qb.c(0xfffaf0))) }
        ctx.fill(ellipsePath(W / 2, floorY + u * 0.005, rx, ry), with: .color(Qb.c(0xfffaf0)))
        ctx.stroke(ellipsePath(W / 2, floorY + u * 0.005, rx * 0.86, ry * 0.8), with: .color(Qb.c(0xf3b9a6, 0.7)), lineWidth: max(1.5, u * 0.006))
    }

    private func silhouette(_ h: Double) -> Path {
        var p = ellipsePath(0, -0.36 * h, 0.33 * h, 0.37 * h)
        p.addPath(ellipsePath(0, -0.775 * h, 0.225 * h, 0.225 * h))
        p.addPath(Path(roundedRect: CGRect(x: -0.2 * h, y: -0.74 * h, width: 0.4 * h, height: 0.22 * h), cornerRadius: 0.05 * h))
        p.addPath(Path(roundedRect: CGRect(x: -0.21 * h, y: -0.07 * h, width: 0.42 * h, height: 0.07 * h), cornerRadius: 0.03 * h))
        return p
    }

    /// 칠한 인형 하나(발밑이 원점)
    private func paint(_ l: GraphicsContext, _ i: Int, _ h: Double, mood: QbMood) {
        let hex = Self.paints[(i + hue) % Self.paints.count], trim = Self.paints[(i + hue + 2) % Self.paints.count]
        let sil = silhouette(h), p = Pen(g: l, k: h), T = clock.T
        Qb.solid(l, sil, hex, shade: 0.8)
        var k = l; k.clip(to: sil)
        let kp = Pen(g: k, k: h)
        kp.r(-0.4, -0.115, 0.8, 0.065, 0, Qb.c(trim))                                        // 치맛단
        for j in -3...3 { kp.e(Double(j) * 0.085, -0.082, 0.014, 0.014, Qb.c(0xfffaf0)) }
        // 앞치마와 그림
        p.e(0, -0.285, 0.2, 0.2, Qb.dark(hex, 0.16)); p.e(0, -0.29, 0.19, 0.19, Qb.c(0xfff6e2))
        let e = l.pen(0, -0.29 * h, k: h * 0.085)
        switch i {
        case 0: for j in 0..<5 { let a = Double(j) / 5 * TAU - .pi / 2; e.e(cos(a) * 0.75, sin(a) * 0.75, 0.52, 0.52, Qb.c(trim)) }; e.e(0, 0, 0.42, 0.42, Qb.c(Qb.mustard))
            for s in [-1.0, 1.0] { e.e(s * 1.45, 0.9, 0.42, 0.2, Qb.c(0x5bb98a), s * 0.6) }
        case 1: e.p([(-1.0, -0.15), (1.0, -0.15), (0, 1.1)], Qb.c(trim)); for s in [-1.0, 1.0] { e.e(s * 0.5, -0.36, 0.56, 0.56, Qb.c(trim)) }
        case 2: e.star(0, 0, 1.2, Qb.c(trim), sin(T) * 0.1)
        case 3: for j in 0..<6 { let a = Double(j) / 6 * TAU; e.e(cos(a) * 0.8, sin(a) * 0.8, 0.3, 0.3, Qb.c(trim)) }; e.e(0, 0, 0.36, 0.36, Qb.c(trim))
        default: e.e(0, 0, 0.8, 0.8, Qb.c(trim)); e.e(0, 0, 0.36, 0.36, Qb.c(0xfff6e2))
        }
        // 얼굴: 가르마 탄 머리, 깜빡이는 눈, 볼
        p.e(0, -0.775, 0.172, 0.172, Qb.dark(hex, 0.18)); p.e(0, -0.775, 0.16, 0.16, Qb.c(0xfde3c8))
        var f = l; f.clip(to: ellipsePath(0, -0.775 * h, 0.16 * h, 0.16 * h))
        let fp = Pen(g: f, k: h)
        for s in [-1.0, 1.0] { fp.e(s * 0.1, -0.915, 0.13, 0.095, Qb.c(0x8a5a3c), s * 0.35) }
        let ex = 0.066, ey = -0.775, er = 0.021, lx = gaze.x * 0.008, ly = gaze.y * 0.006
        for s in [-1.0, 1.0] {
            if mood == .happy || Qb.blink(T, Double(i) * 1.3) {
                var q = Path()
                let up = mood == .happy ? -1.0 : 1.0
                q.move(to: CGPoint(x: (s * ex - 0.024) * h, y: ey * h)); q.addQuadCurve(to: CGPoint(x: (s * ex + 0.024) * h, y: ey * h), control: CGPoint(x: s * ex * h, y: (ey + up * 0.026) * h))
                l.stroke(q, with: .color(.ink), style: StrokeStyle(lineWidth: max(1.2, 0.012 * h), lineCap: .round))
            } else {
                p.e(s * ex + lx, ey + ly, er, er * 1.15, .ink); p.e(s * ex + lx - er * 0.3, ey + ly - er * 0.4, er * 0.36, er * 0.36, .white)
            }
            p.e(s * 0.108, -0.735, 0.03, 0.02, Qb.c(0xee8478, 0.6))
        }
        if mood == .wow { p.e(0, -0.715, 0.018, 0.024, Qb.c(0x4a2a34)) }
        else {
            var m = Path(); let mw = mood == .happy ? 0.036 : 0.026
            m.move(to: CGPoint(x: -mw * h, y: -0.722 * h)); m.addQuadCurve(to: CGPoint(x: mw * h, y: -0.722 * h), control: CGPoint(x: 0, y: (-0.722 + mw * 1.1) * h))
            l.stroke(m, with: .color(Qb.c(0xb8433b)), style: StrokeStyle(lineWidth: max(1.2, 0.012 * h), lineCap: .round))
        }
        // 턱 밑 매듭, 이음매, 윤기
        for s in [-1.0, 1.0] { p.e(s * 0.045, -0.59, 0.05, 0.03, Qb.c(trim), s * 0.5) }
        p.e(0, -0.595, 0.022, 0.022, Qb.dark(trim, 0.15))
        kp.r(-0.4, -0.508, 0.8, 0.012, 0, Qb.dark(hex, 0.3).opacity(0.5)); kp.r(-0.4, -0.496, 0.8, 0.008, 0, .white.opacity(0.25))
        p.e(-0.215, -0.4, 0.028, 0.13, .white.opacity(0.32), 0.12); p.e(-0.13, -0.9, 0.03, 0.045, .white.opacity(0.3), 0.6)
    }

    private func drawDoll(_ ctx: GraphicsContext, _ i: Int, peek: Double = 1) {
        let d = dolls[i], h = hgt(i), T = clock.T
        let hop = d.hop < 0.4 ? sin(d.hop / 0.4 * .pi) * h * 0.16 : 0, up = d.lift * h * 0.06
        Qb.shadow(ctx, d.x, floorY + h * 0.012, h * 0.34 * (1 - d.lift * 0.15) , o: 0.16 + d.lift * 0.06)
        var g = ctx
        g.translateBy(x: d.x, y: d.y - hop - up - (1 - peek) * h * -0.12)
        g.rotate(by: .radians(sin(T * 1.6 + Double(i) * 1.3) * 0.025 + d.lean.x))
        let sc = 1 + d.lift * 0.07
        g.scaleBy(x: (2 - d.sq.x) * sc, y: d.sq.x * sc)
        let opening = i == current && openT >= 0
        let mood: QbMood = d.hop < 0.5 || (phase == 2 && pt > 0.3) ? .happy : opening || d.lift > 0.5 ? .wow : .calm
        g.volume(CGRect(x: -h * 0.35, y: -h, width: h * 0.7, height: h)) { l in
            if d.lid.x < 0.01 { paint(l, i, h, mood: mood); return }
            var low = l                                      // 아래 반쪽(속이 보인다)
            low.clip(to: Path(CGRect(x: -h, y: -h * 0.5, width: h * 2, height: h)))
            paint(low, i, h, mood: mood)
            l.fill(ellipsePath(0, -h * 0.5, h * 0.3, h * 0.05), with: .color(Qb.dark(Self.paints[(i + hue) % Self.paints.count], 0.45)))
            var top = l                                      // 들린 뚜껑
            top.translateBy(x: d.lid.x * h * 0.1, y: -d.lid.x * h * 0.56)
            top.rotate(by: .radians(d.lid.x * 0.2))
            top.clip(to: Path(CGRect(x: -h, y: -h * 1.5, width: h * 2, height: h)))
            paint(top, i, h, mood: mood)
        }
    }

    /// (p)에 서 있는 인형: 밖에 나와 있는 것 가운데 가장 가까운 것
    private func dollAt(_ p: CGPoint) -> Int? {
        guard p.y > floorY - base * 1.3, p.y < floorY + 60 else { return nil }
        let near = (0..<5).filter { dolls[$0].out && abs(dolls[$0].x - p.x) < max(32, wid($0) * 0.5 + 10) }
        return near.min { abs(dolls[$0].x - p.x) < abs(dolls[$1].x - p.x) }
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ raw: CGPoint) {
        guard W > 0 else { return }
        let p = world(raw)
        gaze.at(p, from: CGPoint(x: W / 2, y: floorY - base * 0.7), reach: base * 1.5)
        switch phase {
        case .began:
            idle = 0
            if self.phase == 0 {
                let onMe = abs(p.x - W / 2) < max(34 / zoom.x, hgt(current) * 0.42) && p.y > floorY - hgt(current) * 1.25 && p.y < floorY + 50
                if onMe, openT < 0, current < 4 {
                    openT = 0; dolls[current].sq.v = -3.2                      // 움찔 눌렸다가 뽁
                    S.pop(); S.wood(note(current) * 0.5, 0.4); Haptic.buzz(8)
                    sparks.burst(W / 2, floorY - hgt(current) * 0.5, n: 8, speed: 170 / zoom.x)
                }
                else if !onMe, let i = dollAt(p) { dolls[i].hop = 0; dolls[i].sq.v = 2; S.wood(note(i), 0.6); Haptic.buzz(4) }
                else { dolls[current].hop = 0; dolls[current].sq.v = 1.5; S.tick(current); Haptic.buzz(3); sparks.add(0, p.x, p.y, vy: -90, life: 0.5, size: 0.6) }       // 딴 데를 눌러도 인형이 여기라고 폴짝
            } else if self.phase == 1, let i = dollAt(p), !held.values.contains(i) {
                held[id] = i; dolls[i].sq.v = 2; S.pop(); S.wood(note(i), 0.6); Haptic.buzz(5)
            } else {
                let i = (0..<5).min { abs(dolls[$0].x - p.x) < abs(dolls[$1].x - p.x) } ?? 0
                dolls[i].hop = 0; dolls[i].sq.v = 1.5; S.tick(i); Haptic.buzz(3)
            }
        case .moved:
            guard let i = held[id] else { return }
            let nx = clamp(p.x, W * 0.06, W * 0.94)
            dolls[i].lean.v += (nx - dolls[i].x) * 0.02
            dolls[i].x = nx; dolls[i].y = min(floorY, p.y - 8)   // 인형은 손가락 위에 선다
            // 지나가는 자리의 인형이 미리 비켜 준다
            let cs = centers, s = (0..<5).min { abs(cs[$0] - nx) < abs(cs[$1] - nx) } ?? dolls[i].slot
            if s != dolls[i].slot, abs(cs[s] - nx) + base * 0.1 < abs(cs[dolls[i].slot] - nx), let j = dolls.firstIndex(where: { $0.slot == s }), j != i {
                dolls[j].slot = dolls[i].slot; dolls[i].slot = s; dolls[j].hop = 0.1; S.tick(j + 2); Haptic.buzz(3)
            }
        case .ended:
            guard let i = held.removeValue(forKey: id) else { return }
            dolls[i].sq.v = -2.4                                                // 쿵 내려앉는다
            S.thock(); S.wood(note(i), 0.35); Haptic.buzz(5)
            let asc = (0..<5).allSatisfy { dolls[$0].slot == $0 }, desc = (0..<5).allSatisfy { dolls[$0].slot == 4 - $0 }
            if (asc || desc), held.isEmpty { self.phase = 2; pt = 0; sung = 0; won = false }
        }
    }
}

extension Play {
    static let dolls = Play(id: "dolls", name: "인형 속 인형", hint: "인형을 열고 키 순서로 줄 세워요.", make: { DollsPlay() }) { g, t in
        // 큰 인형 곁에서 폴짝이는 작은 인형 둘
        for (j, (x, k, hex)) in [(34.0, 62.0, Qb.coral), (66.0, 42.0, Qb.sky), (86.0, 27.0, Qb.mustard)].enumerated() {
            let hop = j == 0 ? 0 : abs(sin(t * 2.6 + Double(j))) * 5
            let d = g.pen(x, 87 - hop, k: k)
            d.e(0, -0.345, 0.33, 0.37, Qb.dark(hex, 0.18)); d.e(0, -0.36, 0.33, 0.37, Qb.c(hex)); d.e(0, -0.775, 0.225, 0.225, Qb.c(hex))
            d.r(-0.2, -0.74, 0.4, 0.22, 0.05, Qb.c(hex))
            d.e(0, -0.29, 0.18, 0.18, Qb.c(0xfff6e2)); d.e(0, -0.29, 0.07, 0.07, Qb.c(j == 1 ? Qb.coral : Qb.sage))
            d.e(0, -0.775, 0.16, 0.16, Qb.c(0xfde3c8))
            for s in [-1.0, 1.0] { d.e(s * 0.066, -0.775, 0.024, 0.028, .ink); d.e(s * 0.108, -0.735, 0.03, 0.02, Qb.c(0xee8478, 0.6)) }
            d.e(-0.21, -0.4, 0.028, 0.12, .white.opacity(0.3))
        }
    }
}
