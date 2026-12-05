import SwiftUI

/// 5. 기우뚱 저울 — 무게. 물건을 접시에 올리면 무거운 쪽이 내려간다.
/// 크다고 무거운 게 아니다: 작은 쇠구슬이 큰 코르크보다 무겁다.
/// 작업대 뒤의 곰이 무거운 쪽을 따라 보고, 두 접시가 딱 맞으면 좋아서 뛴다.
final class ScaleModel: ObservableObject, ToyModel {
    private enum Place: Equatable { case table, held, falling, pan(Int) }
    private struct Item { var t: Thing; var place = Place.table; var dx = 0.0, dy = 0.0, land = 9.0, lift = 0.0 }

    private var items: [Item] = [
        (Material.cork, 1.35, false), (.wood, 0.8, false), (.wood, 1.05, false), (.wood, 1.35, false), (.stone, 0.85, true), (.iron, 0.7, true),
    ].map { Item(t: Thing(mat: $0.0, size: $0.1, round: $0.2)) }
    private var pans: [[Int]] = [[], []]     // 왼쪽·오른쪽 접시에 놓인 순서
    private var holds: [Int: Int] = [:]
    private var W = 0.0, H = 0.0, u = 40.0, T = 0.0
    private var form = OtForm.tall
    private var theta = 0.0, omega = 0.0     // 저울대 기울기(오른쪽이 내려가면 +)
    private var lastDate: Date?
    private let G = 2400.0
    private var pal = QeFriend(.bear, tint: .coral, scarf: true), pal2 = QeFriend(.bunny, tint: .sky, scarf: true)
    private var sparks = Sparks()
    private var level = 0.0, cheered = false, demoT = 0.0, demoN = 0

    private var cx: Double { W / 2 }
    private var floor: Double { form == .pad ? H * 0.76 : H * 0.8 }
    private var L: Double { min(W * 0.3, H * 0.42, 250) }
    private var pw: Double { L * 0.58 }
    private var rope: Double { min(H * 0.15, 150) }
    private var beamY: Double { form == .wide ? H * 0.2 : (form == .pad ? floor - 500 : H * 0.37) }
    private var palX: Double { form == .tall ? W * 0.78 : (form == .pad ? cx + L + pw * 0.2 : cx + L + pw + min(W * 0.1, 110)) }
    private var palK: Double { form == .pad ? 50 : (form == .wide ? 32 : 40) }
    private func half(_ i: Int) -> Double { u * items[i].t.size / 2 }
    private func panCenter(_ p: Int) -> (x: Double, y: Double) {
        let s = p == 0 ? -1.0 : 1.0
        return (cx + s * L * cos(theta), beamY + s * L * sin(theta) + rope)
    }
    private func panMass(_ p: Int) -> Double { pans[p].reduce(0) { $0 + items[$1].t.mass } }

    private func layout(_ size: CGSize) {
        let w = Double(size.width), h = Double(size.height)
        guard w > 0, h > 0, w != W || h != H else { return }
        let first = W == 0, kx = first ? 1 : w / W
        W = w; H = h; form = Ot.form(W, H); u = clamp(min(W, H) * 0.125, 34, 64)
        if first, form == .pad {             // 넓은 탁자에는 물건을 더 놓는다
            for (m, s, r) in [(Material.cork, 0.9, true), (.stone, 1.15, false)] { items.append(Item(t: Thing(mat: m, size: s, round: r))) }
        }
        let span = min(W * 0.94, Double(items.count) * u * 1.55)
        for i in items.indices {
            if first { items[i].t.x = cx - span / 2 + span * (Double(i) + 0.5) / Double(items.count) } else { items[i].t.x *= kx }
            if items[i].place == .table { items[i].t.y = floor - half(i) }
        }
    }

    /// 접시 위 물건을 줄 맞춰 놓는다(넘치면 위로 쌓는다)
    private func seat(_ p: Int) {
        let c = panCenter(p)
        var rows: [[Int]] = [[]], w = 0.0
        for i in pans[p] {
            let s = half(i) * 2
            if w + s > pw * 2 - 6, !rows[rows.count - 1].isEmpty { rows.append([]); w = 0 }
            rows[rows.count - 1].append(i); w += s + 2
        }
        var base = c.y
        for row in rows {
            let total = row.reduce(0.0) { $0 + half($1) * 2 + 2 } - 2
            var x = c.x - total / 2, tallest = 0.0
            for i in row {
                let h = half(i)
                items[i].t.x = x + h; items[i].t.y = base - h
                x += h * 2 + 2; tallest = max(tallest, h * 2)
            }
            base -= tallest
        }
    }

    func tick(_ date: Date, _ size: CGSize) {
        layout(size)
        let dt = min(lastDate.map { date.timeIntervalSince($0) } ?? 1 / 60, 1 / 30)
        lastDate = date
        guard dt > 0, W > 0 else { return }
        T += dt; pal.tick(dt); pal2.tick(dt); sparks.tick(dt)
        for i in items.indices {
            items[i].land += dt
            items[i].lift += ((items[i].place == .held ? 1 : 0) - items[i].lift) * min(1, dt * 14)
        }
        if Ot.demo > 0 { demo(dt) }

        // 저울대: 무거운 쪽으로 기운다. 많이 실을수록 천천히 움직인다(관성).
        let mL = panMass(0), mR = panMass(1), inertia = 1 + (mL + mR) * 0.45
        let target = 0.34 * tanh((mR - mL) / 1.1)
        omega += ((target - theta) * 26 - omega * 3.2) / inertia * dt
        theta += omega * dt
        // 두 접시가 딱 맞으면 작은 환호
        let loaded = !pans[0].isEmpty && !pans[1].isEmpty
        if loaded, abs(theta) < 0.045, abs(omega) < 0.06 { level += dt } else { level = 0; if !loaded || abs(theta) > 0.09 { cheered = false } }
        if level > 0.6, !cheered {
            cheered = true; Cheer.good(2); pal.cheer(); pal2.cheer()
            sparks.burst(cx, beamY - 20, n: 12, speed: 200)
        }

        for i in items.indices where items[i].place == .falling {
            // 떨어지는 빠르기는 무게와 상관없이 같다
            items[i].t.vy += G * dt
            items[i].t.y += items[i].t.vy * dt
            let h = half(i), m = items[i].t.mass, vy = items[i].t.vy
            var landed = false
            for p in 0..<2 {
                let c = panCenter(p)
                guard abs(items[i].t.x - c.x) < pw - h * 0.3 else { continue }
                var top = c.y
                for j in pans[p] where abs(items[j].t.x - items[i].t.x) < half(j) + h { top = min(top, items[j].t.y - half(j)) }
                if items[i].t.y + h >= top, items[i].t.y - h < c.y {
                    pans[p].append(i); items[i].place = .pan(p); items[i].t.vy = 0; items[i].land = 0
                    omega += (p == 1 ? 1 : -1) * m * vy * 0.0005 / inertia   // 쿵 떨어지면 접시가 출렁
                    S.knock(items[i].t.mat, m * vy / 2600)
                    Haptic.buzz(m > 1.2 ? 12 : 6)
                    if m > 1.2 { pal.gasp(); pal2.gasp() }
                    pal.watch(c.x, c.y, from: palX, floor, k: palK)
                    landed = true
                    break
                }
            }
            if !landed, items[i].t.y + h >= floor {
                items[i].t.y = floor - h; items[i].t.vy = 0; items[i].place = .table; items[i].land = 0
                S.knock(items[i].t.mat, m * vy / 2600)
                if m > 1.2 { Haptic.buzz(10) }
            }
        }
        seat(0); seat(1)

        // 탁자 위 물건끼리 겹치지 않게 살짝 밀어낸다
        for i in items.indices where items[i].place == .table {
            for j in items.indices where j > i && items[j].place == .table {
                let o = half(i) + half(j) + 3 - abs(items[j].t.x - items[i].t.x)
                if o > 0 {
                    let s = items[j].t.x >= items[i].t.x ? 1.0 : -1.0
                    items[i].t.x -= s * o * 0.25; items[j].t.x += s * o * 0.25
                }
            }
            let away = half(i) + u * 0.95 - abs(items[i].t.x - cx)   // 기둥 받침 비켜 서기
            if away > 0 { items[i].t.x += (items[i].t.x >= cx ? 1 : -1) * away * 0.3 }
            items[i].t.x = clamp(items[i].t.x, half(i) + 4, max(half(i) + 4, W - half(i) - 4))
        }
    }

    /// (확인용) 물건을 하나씩 접시에 떨어뜨린다
    private func demo(_ dt: Double) {
        demoT += dt
        let plan: [(Int, Int)] = Ot.demo == 2 ? [(0, 0), (2, 1)] : [(5, 1), (0, 0), (1, 0)]
        guard demoN < plan.count, demoT > 0.5 + Double(demoN) * 0.7 else { return }
        let (i, p) = plan[demoN]; demoN += 1
        items[i].t.x = panCenter(p).x; items[i].t.y = beamY - 20; items[i].t.vy = 0; items[i].place = .falling
    }

    // MARK: 그림

    private func room(_ ctx: GraphicsContext) {
        Ot.wall(ctx, W, H, 0xcfe6df, to: floor)
        switch form {
        case .tall:
            Qb.window(ctx, CGRect(x: W * 0.09, y: H * 0.1, width: W * 0.36, height: H * 0.17), T: T, curtain: Qb.pink)
            Qb.shelf(ctx, x: W * 0.74, y: H * 0.235, w: W * 0.38, th: 11)
            Ot.jar(ctx, W * 0.64, H * 0.235, k: 44, Qb.mustard); Ot.jar(ctx, W * 0.74, H * 0.235, k: 36, Qb.coral); Qb.knick(ctx, 1, W * 0.86, H * 0.235, k: 34, T: T)
        case .wide:
            Qb.window(ctx, CGRect(x: W * 0.035, y: H * 0.12, width: W * 0.13, height: H * 0.36), T: T, curtain: Qb.pink)
            Qb.shelf(ctx, x: W * 0.9, y: H * 0.33, w: W * 0.15, th: 10)
            Ot.jar(ctx, W * 0.86, H * 0.33, k: 40, Qb.mustard); Ot.jar(ctx, W * 0.93, H * 0.33, k: 32, Qb.coral)
        case .pad:
            Qb.window(ctx, CGRect(x: cx - 170, y: H * 0.07, width: 340, height: 250), T: T, curtain: Qb.pink)
            Qb.bunting(ctx, CGPoint(x: -20, y: H * 0.05), CGPoint(x: W + 20, y: H * 0.05), sag: 46, n: 15, size: 30, T: T)
            for s in [-1.0, 1.0] {
                let x = cx + s * W * 0.36
                Qb.shelf(ctx, x: x, y: H * 0.24, w: 220, th: 13)
                Ot.jar(ctx, x - 62, H * 0.24, k: 62, s < 0 ? Qb.mustard : Qb.sky); Ot.jar(ctx, x, H * 0.24, k: 50, s < 0 ? Qb.coral : Qb.sage)
                Qb.knick(ctx, s < 0 ? 1 : 2, x + 66, H * 0.24, k: 48, T: T)
                Qb.picture(ctx, CGRect(x: x - 60, y: H * 0.3, width: 120, height: 100), s < 0 ? 0 : 5, T: T)
            }
        }
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        room(ctx)
        // 작업대 뒤에 선 친구(허리 위만 보인다)
        pal.draw(ctx, palX, floor + palK * 0.42, k: palK, shadow: false, feet: false)
        if form == .pad { pal2.draw(ctx, cx - (palX - cx), floor + palK * 0.42, k: palK, shadow: false, feet: false) }
        Ot.bench(ctx, W, H, y: floor)
        // 받침과 기둥
        let post = CGRect(x: cx - u * 0.15, y: beamY - 6, width: u * 0.3, height: floor - beamY + 2)
        Qb.shadow(ctx, cx, floor + 3, u * 1.25, o: 0.14)
        ctx.volume(post.insetBy(dx: -u, dy: 0)) { l in
            Qb.box(l, post, u * 0.15, Qb.oak, grain: false)
            var foot = Path()
            foot.move(to: CGPoint(x: cx - u * 1.05, y: floor)); foot.addQuadCurve(to: CGPoint(x: cx - u * 0.3, y: floor - u * 0.5), control: CGPoint(x: cx - u * 0.95, y: floor - u * 0.48))
            foot.addLine(to: CGPoint(x: cx + u * 0.3, y: floor - u * 0.5)); foot.addQuadCurve(to: CGPoint(x: cx + u * 1.05, y: floor), control: CGPoint(x: cx + u * 0.95, y: floor - u * 0.48)); foot.closeSubpath()
            Qb.solid(l, foot, Qb.oak)
        }
        // 눈금판과 바늘: 얼마나 기울었는지
        let gr = u * 0.62, gy = beamY + gr * 1.5
        ctx.volume(CGRect(x: cx - gr, y: gy - gr, width: gr * 2, height: gr * 2)) { l in
            Qb.ball(l, self.cx, gy, gr, Qb.cream, shine: false)
            for k in -2...2 { let a = Double(k) * 0.42; l.fill(ellipsePath(self.cx + sin(a) * gr * 0.7, gy - cos(a) * gr * 0.7, k == 0 ? 4.5 : 3, k == 0 ? 4.5 : 3), with: .color(k == 0 ? Qb.c(Qb.sage) : Qb.c(Qb.ink, 0.3))) }
        }
        var nd = ctx
        nd.translateBy(x: cx, y: gy); nd.rotate(by: .radians(theta * 2.2))
        nd.fill(Path(roundedRect: CGRect(x: -3, y: -gr * 0.72, width: 6, height: gr * 0.8), cornerRadius: 3), with: .color(.coral))
        ctx.fill(ellipsePath(cx, gy, 6, 6), with: .color(Qb.c(Qb.ink)))
        // 접시와 줄
        for p in 0..<2 {
            let c = panCenter(p), s = p == 0 ? -1.0 : 1.0
            let end = CGPoint(x: cx + s * L * cos(theta), y: beamY + s * L * sin(theta))
            var ropes = Path()
            for k in [-0.86, 0.86] { ropes.move(to: end); ropes.addLine(to: CGPoint(x: c.x + pw * k, y: c.y + 3)) }
            ctx.stroke(ropes, with: .color(Qb.c(Qb.walnut)), style: StrokeStyle(lineWidth: 3.5, lineCap: .round))
            var dish = Path()
            let d = pw * 0.24
            dish.move(to: CGPoint(x: c.x - pw - 4, y: c.y)); dish.addLine(to: CGPoint(x: c.x + pw + 4, y: c.y))
            dish.addQuadCurve(to: CGPoint(x: c.x + pw * 0.45, y: c.y + d), control: CGPoint(x: c.x + pw * 0.9, y: c.y + d))
            dish.addLine(to: CGPoint(x: c.x - pw * 0.45, y: c.y + d)); dish.addQuadCurve(to: CGPoint(x: c.x - pw - 4, y: c.y), control: CGPoint(x: c.x - pw * 0.9, y: c.y + d)); dish.closeSubpath()
            ctx.volume(dish.boundingRect) { l in
                Qb.solid(l, dish, p == 0 ? Qb.sky : Qb.coral)
                l.fill(Path(roundedRect: CGRect(x: c.x - pw - 6, y: c.y - 3, width: pw * 2 + 12, height: 8), cornerRadius: 4), with: .color(Qb.lite(p == 0 ? Qb.sky : Qb.coral, 0.35)))
            }
        }
        // 저울대
        var b = ctx
        b.translateBy(x: cx, y: beamY); b.rotate(by: .radians(theta))
        let bar = CGRect(x: -L - 16, y: -10, width: L * 2 + 32, height: 20)
        b.volume(bar) { l in
            Qb.box(l, bar, 10, Qb.beech, grain: true)
            for s in [-1.0, 1.0] { l.fill(ellipsePath(s * self.L, 0, 5.5, 5.5), with: .color(Qb.c(Qb.walnut))) }
        }
        ctx.volume(CGRect(x: cx - 13, y: beamY - 13, width: 26, height: 26)) { l in Qb.ball(l, self.cx, self.beamY, 12, Qb.mustard) }
        // 물건: 놓인 것 먼저, 들고 있거나 떨어지는 것은 맨 위에
        for pass in 0..<2 {
            for i in items.indices {
                let top = items[i].place == .held || items[i].place == .falling
                if top != (pass == 1) { continue }
                let it = items[i], h = half(i), sq = Qe.squash(it.land, amp: 0.14)
                if it.place == .table { Qb.shadow(ctx, it.t.x, floor + 2, h * 0.95, o: 0.12) }
                var g = ctx
                g.translateBy(x: it.t.x, y: it.t.y + h - it.lift * 10); g.scaleBy(x: (1 - sq) * (1 + it.lift * 0.1), y: (1 + sq) * (1 + it.lift * 0.1)); g.rotate(by: .radians(it.lift * 0.06))
                Ot.thing(g, it.t.mat, round: it.t.round, x: 0, y: -h, half: h)
            }
        }
        sparks.draw(ctx)
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        let x = Double(p.x), y = Double(p.y)
        pal.watch(x, y, from: palX, floor, k: palK); pal2.watch(x, y, from: cx - (palX - cx), floor, k: palK)
        switch phase {
        case .began:
            var hit: Int?
            for i in items.indices where items[i].place != .held {
                let h = max(half(i) * 1.25, 30)
                if abs(x - items[i].t.x) < h, abs(y - items[i].t.y) < h { hit = i }
            }
            guard let i = hit else {
                // 빈 곳: 저울대를 톡 건드리면 출렁, 친구를 누르면 폴짝
                if hypot(x - palX, y - (floor - palK)) < palK * 1.6 { pal.cheer(); S.boing(PENTA[4], 0.4); Haptic.buzz(5) }
                else if abs(y - beamY) < 50, abs(x - cx) < L + 30 { omega += (x < cx ? -1 : 1) * 0.6; S.tick(3); Haptic.buzz(4) }
                return
            }
            if case .pan(let pn) = items[i].place { pans[pn].removeAll { $0 == i } }
            items[i].place = .held; items[i].dx = x - items[i].t.x; items[i].dy = y - items[i].t.y
            holds[id] = i
            S.knock(items[i].t.mat, 0.12)
            Haptic.buzz(items[i].t.mass > 1.2 ? 10 : 4)   // 무거운 건 손에 묵직하게
        case .moved:
            if let i = holds[id] { items[i].t.x = x - items[i].dx; items[i].t.y = min(y - items[i].dy, floor - half(i)) }
        case .ended:
            if let i = holds.removeValue(forKey: id) { items[i].place = .falling; items[i].t.vy = 0 }
        }
    }
}

struct ScaleToy: View {
    let model: ScaleModel

    var body: some View {
        ToyCanvas(model: model)
            .background(Color(hex: 0xcfe6df))
            .accessibilityElement()
            .accessibilityLabel("기우뚱 저울. 물건을 접시에 올려 무게를 견주어 보세요.")
    }
}
