import SwiftUI

/// 빙글 톱니 — 하나를 돌리면 맞물린 톱니가 반대로 돈다. 작은 톱니일수록 빨리 돈다.
/// 작업실 벽의 나무판에 톱니 넷이 박혀 있다. 톱니 가운데 얼굴은 돌지 않고 도는 쪽을 보다가, 빨리 돌면 신이 난다. 작업대의 고양이가 구경한다.
final class GearsModel: ObservableObject, ToyModel {
    private let teeth = [22, 13, 9, 16]
    private let dirs = [-0.85, 0.55, -1.0]          // 다음 톱니가 붙는 방향
    private let tints: [UInt32] = [0xf5c93a, 0xe8604a, 0x4fa3dc, 0x4fb8a0]
    private var cx = [Double](repeating: 0, count: 4), cy = [Double](repeating: 0, count: 4)
    private var k = [1.0, 0, 0, 0], c = [0.0, 0, 0, 0]   // 톱니 i의 각도 = c + k × 기준 각도
    private var m = 4.0                                 // 이 하나의 크기
    private var a = 0.0, w = 0.0
    private var holds: [Int: (gear: Int, ang: Double, at: Double)] = [:]
    private var lastTooth = 0, lastTick = 0.0
    private var W = 0.0, H = 0.0, T = 0.0, speed = 0.0, lastA = 0.0, fizz = 0.0
    private var form = OtForm.tall
    private var board = CGRect.zero
    private var lastDate: Date?
    private var pal = QeFriend(.cat, tint: .coral, scarf: true), pal2 = QeFriend(.bear, hat: 4, tint: .sky)
    private var sparks = Sparks()

    private func r(_ i: Int) -> Double { Double(teeth[i]) * m }
    private var benchY: Double { form == .pad ? H * 0.8 : (form == .tall ? H * 0.86 : H * 0.84) }
    private var palK: Double { form == .pad ? 46 : (form == .tall ? 30 : 30) }
    private var palX: Double { form == .tall ? W * 0.8 : (form == .pad ? W * 0.78 : W * 0.9) }

    private func layout(_ size: CGSize) {
        let w = Double(size.width), h = Double(size.height)
        guard w > 0, h > 0, w != W || h != H else { return }
        W = w; H = h; form = Ot.form(W, H)
        let turn = H > W ? Double.pi / 2 : 0
        var px = [0.0], py = [0.0]
        for i in 0..<3 {
            let d = Double(teeth[i] + teeth[i + 1]), phi = dirs[i] + turn
            px.append(px[i] + cos(phi) * d); py.append(py[i] + sin(phi) * d)
            let ratio = Double(teeth[i]) / Double(teeth[i + 1])
            k[i + 1] = -ratio * k[i]
            c[i + 1] = phi + .pi + .pi / Double(teeth[i + 1]) - ratio * (c[i] - phi)
        }
        var x0 = Double.infinity, x1 = -Double.infinity, y0 = Double.infinity, y1 = -Double.infinity
        for i in 0..<4 {
            let rr = Double(teeth[i]) + 1.5
            x0 = min(x0, px[i] - rr); x1 = max(x1, px[i] + rr); y0 = min(y0, py[i] - rr); y1 = max(y1, py[i] + rr)
        }
        // 톱니가 들어갈 칸: 아래 작업대와 친구 자리를 비운다. 아이패드에서는 이 하나의 크기를 묶어 손에 맞춘다
        let area: CGRect
        switch form {
        case .tall: area = CGRect(x: W * 0.05, y: H * 0.09, width: W * 0.9, height: H * 0.66)
        case .wide: area = CGRect(x: W * 0.04, y: H * 0.05, width: W * 0.76, height: H * 0.74)
        case .pad: area = CGRect(x: W * 0.08, y: H * 0.14, width: W * 0.84, height: H * 0.56)
        }
        m = min(area.width / (x1 - x0), area.height / (y1 - y0), 7.4)
        for i in 0..<4 { cx[i] = area.midX + (px[i] - (x0 + x1) / 2) * m; cy[i] = area.midY + (py[i] - (y0 + y1) / 2) * m }
        board = CGRect(x: area.midX - (x1 - x0) * m / 2, y: area.midY - (y1 - y0) * m / 2, width: (x1 - x0) * m, height: (y1 - y0) * m).insetBy(dx: -m * 2.4, dy: -m * 2.4)
    }

    func tick(_ date: Date, _ size: CGSize) {
        layout(size)
        let dt = min(lastDate.map { date.timeIntervalSince($0) } ?? 1 / 60, 1 / 30)
        lastDate = date
        guard dt > 0 else { return }
        T += dt; pal.tick(dt); pal2.tick(dt); sparks.tick(dt)
        if Ot.demo > 0, T > 0.5, T < 0.6 { w = 9 }               // (확인용) 휙 돌린다
        if holds.isEmpty { a += w * dt; w *= pow(0.3, dt) }
        speed += ((a - lastA) / dt - speed) * min(1, dt * 12); lastA = a
        // 이 하나 넘어갈 때마다 딸깍
        let tooth = Int((a / (TAU / Double(teeth[0]))).rounded(.down)), now = CACurrentMediaTime()
        if tooth != lastTooth {
            lastTooth = tooth
            if now - lastTick > 0.035 { lastTick = now; S.tick(abs(tooth) % 5); Haptic.buzz(4) }
        }
        // 빨리 돌면 맞물린 자리에서 별이 튄다
        if abs(speed) > 4 {
            fizz += dt * abs(speed)
            if fizz > 1.6 {
                fizz = 0
                let i = Int.random(in: 0..<3), f = Double(teeth[i]) / Double(teeth[i] + teeth[i + 1])
                sparks.add(0, cx[i] + (cx[i + 1] - cx[i]) * f, cy[i] + (cy[i + 1] - cy[i]) * f, vx: Double.random(in: -120...120), vy: -Double.random(in: 80...220), life: 0.6, c: [.mustard, .white, .coral][Int.random(in: 0..<3)], size: 0.7)
            }
        }
    }

    private func room(_ ctx: GraphicsContext) {
        Ot.wall(ctx, W, H, 0xd5e2ee, to: benchY)
        switch form {
        case .tall: break
        case .wide:
            Qb.shelf(ctx, x: W * 0.9, y: H * 0.36, w: W * 0.16, th: 10)
            Ot.jar(ctx, W * 0.86, H * 0.36, k: 40, Qb.coral); Ot.jar(ctx, W * 0.93, H * 0.36, k: 32, Qb.mustard)
        case .pad:
            Qb.bunting(ctx, CGPoint(x: -20, y: H * 0.05), CGPoint(x: W + 20, y: H * 0.05), sag: 46, n: 15, size: 30, T: T)
            Qb.window(ctx, CGRect(x: W * 0.06, y: H * 0.09, width: 200, height: 170), T: T, curtain: Qb.mustard)
            Qb.shelf(ctx, x: W * 0.83, y: H * 0.19, w: 230, th: 13)
            Ot.jar(ctx, W * 0.83 - 60, H * 0.19, k: 60, Qb.coral); Ot.jar(ctx, W * 0.83 + 4, H * 0.19, k: 48, Qb.mustard); Qb.knick(ctx, 1, W * 0.83 + 70, H * 0.19, k: 44, T: T)
        }
        Ot.bench(ctx, W, H, y: benchY)
    }

    private func gearPath(_ i: Int, _ ang: Double) -> Path {
        let n = teeth[i], rad = r(i), pitch = TAU / Double(n)
        var p = Path()
        for t in 0..<n {
            let mid = Double(t) * pitch + ang
            let pts = [(rad - m, mid - pitch * 0.27), (rad + m, mid - pitch * 0.13), (rad + m, mid + pitch * 0.13), (rad - m, mid + pitch * 0.27)]
            for (j, q) in pts.enumerated() {
                let pt = CGPoint(x: cx[i] + cos(q.1) * q.0, y: cy[i] + sin(q.1) * q.0)
                if t == 0, j == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
            }
        }
        p.closeSubpath()
        return p
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        room(ctx)
        // 톱니가 박힌 나무판
        ctx.fill(Path(roundedRect: board.offsetBy(dx: 0, dy: 8), cornerRadius: 30), with: .color(Qb.c(0x3a2640, 0.14)))
        Qe.wood(ctx, board, radius: 30, Color(hex: 0xf3dfbd), under: 7)
        for (sx, sy) in [(0.0, 0.0), (1.0, 0.0), (0.0, 1.0), (1.0, 1.0)] {
            Qb.ball(ctx, board.minX + 22 + (board.width - 44) * sx, board.minY + 22 + (board.height - 44) * sy, 7, 0xb9c0c8, shine: false)
        }
        pal.draw(ctx, palX, benchY, k: palK)
        if form == .pad { pal2.draw(ctx, W * 0.2, benchY, k: palK) }
        for i in 0..<4 {
            let rad = r(i), ang = c[i] + k[i] * a, tint = tints[i], path = gearPath(i, ang)
            ctx.fill(path.offsetBy(dx: 4, dy: 8), with: .color(Qb.c(0x3a2640, 0.18)))
            ctx.fill(path.offsetBy(dx: 0, dy: 4), with: .color(Qb.dark(tint, 0.34)))
            ctx.fill(path, with: .color(Qb.c(tint)))
            ctx.fill(ellipsePath(cx[i], cy[i], rad - m * 1.7, rad - m * 1.7), with: .color(Qb.lite(tint, 0.2)))
            ctx.fill(ellipsePath(cx[i] - rad * 0.36, cy[i] - rad * 0.5, rad * 0.3, rad * 0.14, -0.6), with: .color(.white.opacity(0.3)))
            // 구멍과, 도는 게 보이도록 찍어 둔 별
            let holes = i == 2 ? 3 : 5, hub = max(rad * 0.3, 17)
            for hk in 0..<holes {
                let ha = Double(hk) / Double(holes) * TAU + ang, hx = cx[i] + cos(ha) * rad * 0.62, hy = cy[i] + sin(ha) * rad * 0.62, hr = min(rad * 0.15, (rad - m * 1.7 - hub) * 0.4)
                if hk == 0 { ctx.pen(hx, hy, k: hr * 1.25).star(0, 0, 1, Qb.c(Qb.cream), ang) }
                else { ctx.fill(ellipsePath(hx, hy, hr, hr), with: .color(Qb.dark(tint, 0.36))); ctx.fill(ellipsePath(hx, hy + hr * 0.22, hr * 0.84, hr * 0.8), with: .color(Qb.c(0xe6cfa8))) }
            }
            // 가운데 얼굴: 돌지 않고, 도는 쪽을 본다
            let sp = k[i] * speed, fast = abs(sp) > 5
            ctx.fill(ellipsePath(cx[i], cy[i] + 3, hub, hub), with: .color(Qb.dark(tint, 0.4)))
            Qb.ball(ctx, cx[i], cy[i], hub, Qb.cream, shine: false)
            let d = ctx.pen(cx[i], cy[i], k: hub), lx = clamp(sp / 5, -1, 1) * 0.1
            if fast { for s in [-1.0, 1.0] { d.l([(s * 0.36 - 0.14, -0.06), (s * 0.36, -0.2), (s * 0.36 + 0.14, -0.06)], .ink, 0.09) }; d.e(0, 0.3, 0.16, 0.2, Qb.c(0x4a2a34)) }
            else { for s in [-1.0, 1.0] { d.e(s * 0.36 + lx, -0.1, 0.13, 0.15, .ink); d.e(s * 0.36 + lx - 0.04, -0.15, 0.045, 0.045, .white) }; d.smile(0, 0.22, 0.2) }
            for s in [-1.0, 1.0] { d.e(s * 0.62, 0.2, 0.14, 0.09, Qb.c(0xee8478, 0.55)) }
        }
        sparks.draw(ctx)
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        let x = Double(p.x), y = Double(p.y), now = CACurrentMediaTime()
        pal.watch(x, y, from: palX, benchY, k: palK); pal2.watch(x, y, from: W * 0.2, benchY, k: palK)
        switch phase {
        case .began:
            guard let i = (0..<4).first(where: { hypot(x - cx[$0], y - cy[$0]) < r($0) + m + 10 }) else {
                if hypot(x - palX, y - (benchY - palK * 1.3)) < palK * 1.7 { pal.cheer(); S.mew(); Haptic.buzz(5) }
                return
            }
            holds[id] = (i, atan2(y - cy[i], x - cx[i]), now)
            w = 0
            S.tick(i); Haptic.buzz(4)
        case .moved:
            guard let h = holds[id] else { return }
            let ang = atan2(y - cy[h.gear], x - cx[h.gear])
            var d = ang - h.ang
            while d > .pi { d -= TAU }
            while d < -.pi { d += TAU }
            let da = d / k[h.gear]
            a += da
            w = w * 0.6 + da / max(now - h.at, 0.004) * 0.4
            holds[id] = (h.gear, ang, now)
        case .ended:
            if let h = holds.removeValue(forKey: id), now - h.at > 0.1 { w = 0 }
            w = clamp(w, -14, 14)
            if abs(w) > 7 { pal.cheer(); pal2.cheer() }
        }
    }
}

struct GearsToy: View {
    let model: GearsModel
    var body: some View {
        ToyCanvas(model: model)
            .background(Color(hex: 0xd5e2ee))
            .accessibilityElement()
            .accessibilityLabel("빙글 톱니. 톱니를 돌려 보세요.")
    }
}

/// 딩동 종 — 큰 종은 낮게, 작은 종은 높게 운다. 손가락으로 죽 훑으면 차례로 울린다.
/// 음악 방의 나무 틀에 색색 종이 걸려 있고, 아래에서 토끼가 듣다가 여러 개를 잇달아 울리면 폴짝 뛴다.
final class BellsModel: ObservableObject, ToyModel {
    private var ang = [Double](repeating: 0, count: 8), vel = [Double](repeating: 0, count: 8), hit = [Double](repeating: 9, count: 8)
    private var last: [Int: Int] = [:]
    private var W = 0.0, H = 0.0, T = 0.0
    private var form = OtForm.tall
    private var lastDate: Date?
    private let tints: [UInt32] = [0xe8604a, 0xf28a3a, 0xf5c93a, 0x4fb8a0, 0x4fa3dc, 0x9a7fd0, 0xef9fb8, 0x8fbf7a]
    private var pal = QeFriend(.bunny, tint: .plum, scarf: true), pal2 = QeFriend(.cat, tint: .sage, scarf: true)
    private var sparks = Sparks()
    private var run = 0.0, demoT = 0.0, demoN = 0

    // 틀과 종의 자리: 세로 전화는 두 단(3+2), 가로 전화는 한 줄, 아이패드는 두 단(4+4)에 여덟 개
    private var n: Int { form == .pad ? 8 : 5 }
    private var cols: [Int] { form == .tall ? [3, 2] : (form == .pad ? [4, 4] : [5]) }
    private var rackW: Double { form == .pad ? min(W * 0.72, 700) : W * 0.92 }
    private var rx0: Double { (W - rackW) / 2 }
    private var floorY: Double { form == .wide ? H * 0.8 : H * 0.82 }
    private func spot(_ i: Int) -> (row: Int, col: Int) { i < cols[0] ? (0, i) : (1, i - cols[0]) }
    private func beamY(_ row: Int) -> Double { form == .wide ? H * 0.11 : (form == .pad ? [H * 0.2, H * 0.48][row] : [H * 0.155, H * 0.46][row]) }
    private func x(_ i: Int) -> Double { let s = spot(i); return rx0 + 16 + (rackW - 32) * (Double(s.col) + 0.5) / Double(cols[s.row]) }
    private func size(_ i: Int) -> Double { min((rackW - 32) / Double(cols[0]) * 0.8, H * 0.24, 132) * (1 - Double(i) * (form == .pad ? 0.04 : 0.065)) }
    private func rope(_ i: Int) -> Double { min(H * 0.04, 40) + Double(spot(i).col) * min(H * 0.014, 12) }
    private var palK: Double { form == .pad ? 46 : (form == .wide ? 27 : 34) }
    private var palX: Double { form == .pad ? W / 2 - 110 : W / 2 }
    private var palY: Double { floorY + (H - floorY) * (form == .wide ? 0.7 : 0.5) }

    func tick(_ date: Date, _ size: CGSize) {
        W = Double(size.width); H = Double(size.height); form = Ot.form(W, H)
        let dt = min(lastDate.map { date.timeIntervalSince($0) } ?? 1 / 60, 1 / 30)
        lastDate = date
        T += dt; pal.tick(dt); pal2.tick(dt); sparks.tick(dt); run = max(0, run - dt * 1.6)
        for i in 0..<8 { vel[i] += (-70 * ang[i] - 2.4 * vel[i]) * dt; ang[i] += vel[i] * dt; hit[i] += dt }
        if Ot.demo > 0 {                                         // (확인용) 차례로 울린다
            demoT += dt
            if demoT > 0.5 + Double(demoN) * 0.28, demoN < n * 2 { ring(demoN % n, 1); demoN += 1 }
        }
    }

    private func ring(_ i: Int, _ dir: Double) {
        vel[i] += dir * 5; hit[i] = 0
        S.bell(PENTA[i] * 2, 0.9)
        Haptic.buzz(i < 2 ? 10 : 6)
        let y = beamY(spot(i).row) + rope(i) + size(i) * 0.5
        sparks.add(5, x(i) + Double.random(in: -10...10), y - size(i) * 0.5, vx: Double.random(in: -30...30), vy: -70, life: 1.2)
        for k in 0..<3 { sparks.add(0, x(i), y, vx: Double(k - 1) * 110, vy: -170 - Double(k % 2) * 60, life: 0.7, c: Qb.c(tints[i]), size: 0.75) }
        pal.watch(x(i), y, from: palX, palY, k: palK); pal2.watch(x(i), y, from: W / 2 + 110, palY, k: palK)
        run += 1
        if run > 4.5 { run = 0; pal.cheer(); pal2.cheer() }
    }

    private func bell(at p: CGPoint) -> Int? {
        (0..<n).first { let b = beamY(spot($0).row); return abs(Double(p.x) - x($0)) < size($0) * 0.62 && Double(p.y) > b && Double(p.y) < b + rope($0) + size($0) * 1.35 }
    }

    private func room(_ ctx: GraphicsContext) {
        Qb.room(ctx, W, H, wall: 0xdde8f6, floor: 0xe9d3ad, floorY: floorY, pattern: 4)
        Qb.rug(ctx, W / 2, floorY + (H - floorY) * 0.55, min(rackW * 0.46, 330), (H - floorY) * 0.34, Qb.pink)
        if form == .pad {
            Qb.bunting(ctx, CGPoint(x: -20, y: H * 0.06), CGPoint(x: W + 20, y: H * 0.06), sag: 46, n: 15, size: 30, T: T)
            Qb.picture(ctx, CGRect(x: W * 0.02, y: H * 0.22, width: 110, height: 140), 5, T: T)
            Qb.picture(ctx, CGRect(x: W * 0.025, y: H * 0.4, width: 104, height: 90), 4, T: T)
            Qb.picture(ctx, CGRect(x: W * 0.88, y: H * 0.24, width: 104, height: 130), 0, T: T)
            Qb.picture(ctx, CGRect(x: W * 0.875, y: H * 0.42, width: 110, height: 92), 2, T: T)
            Qb.plant(ctx, W * 0.07, floorY + 30, k: 86, T: T)
            Qb.knick(ctx, 5, W * 0.93, floorY + 60, k: 70, T: T)
        } else if form == .wide {
            Qb.plant(ctx, W * 0.1, floorY + 16, k: 44, T: T); Qb.knick(ctx, 5, W * 0.9, floorY + 30, k: 40, T: T)
        } else {
            Qb.plant(ctx, W * 0.13, floorY + 24, k: 50, T: T); Qb.knick(ctx, 5, W * 0.86, floorY + 34, k: 46, T: T)
        }
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        room(ctx)
        // 나무 틀: 양쪽 기둥과 단마다 가로대
        let px = [rx0 + 8, rx0 + rackW - 8], topY = beamY(0) - 26
        for x in px {
            let post = CGRect(x: x - 9, y: topY, width: 18, height: floorY + 10 - topY)
            Qb.shadow(ctx, x, floorY + 12, 34, o: 0.12)
            ctx.volume(post.insetBy(dx: -22, dy: 0)) { l in
                Qb.box(l, post, 9, Qb.oak)
                Qb.box(l, CGRect(x: x - 30, y: self.floorY - 2, width: 60, height: 18), 9, Qb.oak)
                Qb.ball(l, x, topY, 13, Qb.mustard)
            }
        }
        for row in cols.indices {
            let bar = CGRect(x: rx0 - 6, y: beamY(row) - 11, width: rackW + 12, height: 22)
            ctx.volume(bar) { l in Qb.box(l, bar, 11, Qb.beech, grain: true) }
        }
        for i in 0..<n {
            let w = size(i), h = w * 1.05, y0 = rope(i), y1 = y0 + h, age = hit[i], tint = tints[i]
            if age < 0.6 { Qb.glow(ctx, x(i), beamY(spot(i).row) + y0 + h * 0.55, w * 1.15, .white, 0.55 * (1 - age / 0.6)) }
            var g = ctx
            g.translateBy(x: x(i), y: beamY(spot(i).row)); g.rotate(by: .radians(ang[i]))
            var cord = Path(); cord.move(to: CGPoint(x: 0, y: -4)); cord.addLine(to: CGPoint(x: 0, y: y0 + 6))
            g.stroke(cord, with: .color(Qb.c(Qb.walnut)), style: StrokeStyle(lineWidth: 5, lineCap: .round))
            g.fill(ellipsePath(0, 0, 7, 7), with: .color(Qb.c(Qb.walnut)))
            // 추는 종보다 한 박자 늦게 흔들린다
            var cl = g
            cl.translateBy(x: 0, y: y0 + h * 0.3); cl.rotate(by: .radians(-ang[i] * 1.8))
            Qb.ball(cl, 0, h * 0.86, w * 0.13, Qb.mustard)
            let sq = Qe.squash(age, amp: 0.07)
            var bg = g
            bg.translateBy(x: 0, y: y0); bg.scaleBy(x: 1 - sq, y: 1 + sq); bg.translateBy(x: 0, y: -y0)
            var b = Path()
            b.move(to: CGPoint(x: -w * 0.43, y: y1))
            b.addCurve(to: CGPoint(x: 0, y: y0), control1: CGPoint(x: -w * 0.43, y: y0 + h * 0.3), control2: CGPoint(x: -w * 0.3, y: y0))
            b.addCurve(to: CGPoint(x: w * 0.43, y: y1), control1: CGPoint(x: w * 0.3, y: y0), control2: CGPoint(x: w * 0.43, y: y0 + h * 0.3))
            b.addQuadCurve(to: CGPoint(x: w * 0.54, y: y1 + h * 0.1), control: CGPoint(x: w * 0.46, y: y1 + h * 0.08))
            b.addLine(to: CGPoint(x: -w * 0.54, y: y1 + h * 0.1)); b.addQuadCurve(to: CGPoint(x: -w * 0.43, y: y1), control: CGPoint(x: -w * 0.46, y: y1 + h * 0.08)); b.closeSubpath()
            bg.volume(b.boundingRect) { l in
                Qb.solid(l, b, tint)
                var band = l
                band.clip(to: b)
                band.fill(Path(CGRect(x: -w, y: y1 - h * 0.1, width: w * 2, height: h * 0.1)), with: .color(Qb.c(Qb.cream, 0.95)))
                band.fill(ellipsePath(-w * 0.2, y0 + h * 0.3, w * 0.08, h * 0.17, 0.25), with: .color(.white.opacity(0.45)))
                l.fill(ellipsePath(0, y0 + 1, w * 0.1, w * 0.1), with: .color(Qb.dark(tint, 0.3)))
                // 얼굴: 울릴 때는 눈을 감고 웃는다
                let d = Pen(g: l, k: w * 0.5).turned(0, (y0 + h * 0.56) / (w * 0.5), 0)
                if age < 0.7 { for s in [-1.0, 1.0] { d.l([(s * 0.3 - 0.1, 0.0), (s * 0.3, -0.09), (s * 0.3 + 0.1, 0.0)], .ink, 0.055) }; d.e(0, 0.2, 0.1, 0.12, Qb.c(0x4a2a34)) }
                else { d.eyes(0, 0, 0.3, 0.085); d.smile(0, 0.16, 0.12) }
                d.blush(0, 0.14, 0.5)
            }
        }
        pal.draw(ctx, palX, palY, k: palK)
        if form == .pad { pal2.draw(ctx, W / 2 + 110, palY, k: palK) }
        sparks.draw(ctx)
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        switch phase {
        case .began:
            let b = bell(at: p)
            last[id] = b ?? -1
            if let b { ring(b, Double(p.x) < x(b) ? 1 : -1) }
            else if hypot(Double(p.x) - palX, Double(p.y) - (palY - palK * 1.3)) < palK * 1.8 { pal.cheer(); S.boing(PENTA[6], 0.4); Haptic.buzz(5) }
            else { pal.watch(Double(p.x), Double(p.y), from: palX, palY, k: palK) }
        case .moved:
            guard let prev = last[id] else { return }
            let b = bell(at: p) ?? -1
            if b != prev { last[id] = b; if b >= 0 { ring(b, b > prev ? -1 : 1) } }
        case .ended:
            last[id] = nil
        }
    }
}

struct BellsToy: View {
    let model: BellsModel
    var body: some View {
        ToyCanvas(model: model)
            .background(Color(hex: 0xdde8f6))
            .accessibilityElement()
            .accessibilityLabel("딩동 종. 종을 쳐 보세요.")
    }
}
