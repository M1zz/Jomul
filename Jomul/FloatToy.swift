import SwiftUI

/// 8. 동동 물통 — 뜨고 가라앉기. 코르크와 나무는 뜨고 돌과 쇠는 가라앉는다.
/// 물건이 물에 잠긴 만큼 물높이가 올라간다. 뜨는 것을 눌러 넣으면 도로 솟아오른다.
final class FloatModel: ObservableObject, ToyModel {
    private struct Body { var t: Thing; var held = false, dx = 0.0, dy = 0.0, wet = true, land = 9.0, lift = 0.0, deep = false, fizz = 0.0 }
    private struct Ring { var x: Double, t = 0.0, v: Double }

    private var items: [Body] = [
        (Material.cork, 1.35, false), (.wood, 0.8, false), (.wood, 1.05, false), (.wood, 1.35, false), (.stone, 0.85, true), (.iron, 0.7, true),
    ].map { Body(t: Thing(mat: $0.0, size: $0.1, round: $0.2)) }
    private var holds: [Int: Int] = [:]
    private var rings: [Ring] = []
    private var W = 0.0, H = 0.0, u = 40.0, T = 0.0
    private var surface = 0.0, wave = 0.0
    private var lastDate: Date?
    private let G = 2200.0

    private var form = OtForm.tall
    private var pal = QeFriend(.bear), pal2 = QeFriend(.bunny)
    private var sparks = Sparks(), bub = Sparks()
    private var demoT = 0.0

    // 물통: 아이패드에서도 손에 맞는 크기로 가운데에 놓인다
    private var tx0: Double { (W - min(W - 20, 760)) / 2 }
    private var tx1: Double { W - tx0 }
    private var bottom: Double { form == .pad ? H * 0.8 : H * 0.9 }
    private var baseLevel: Double { form == .pad ? bottom - 430 : H * 0.47 }
    private var rimY: Double { baseLevel - u * (form == .wide ? 1.15 : 1.9) }
    private var shelfY: Double { form == .pad ? H * 0.25 : (form == .tall ? H * 0.255 : H * 0.265) }
    private var palK: Double { form == .pad ? 44 : (form == .tall ? 30 : 25) }
    private func half(_ i: Int) -> Double { u * items[i].t.size / 2 }
    /// 물에 잠긴 비율(0…1)
    private func sunk(_ i: Int) -> Double { clamp((items[i].t.y + half(i) - surface) / (half(i) * 2), 0, 1) }

    private func layout(_ size: CGSize) {
        let w = Double(size.width), h = Double(size.height)
        guard w > 0, h > 0, w != W || h != H else { return }
        let first = W == 0, kx = first ? 1 : w / W, ky = first ? 1 : h / H
        W = w; H = h; form = Ot.form(W, H); u = clamp(min(W, H) * 0.135, 36, 72)
        if first { surface = baseLevel }
        for i in items.indices {
            if first {
                items[i].t.x = tx0 + (tx1 - tx0) * (Double(i) + 0.5) / Double(items.count)
                // 처음부터 제자리에: 뜨는 것은 밀도만큼만 잠겨서, 가라앉는 것은 바닥에
                let d = items[i].t.mat.density
                items[i].t.y = d > 1 ? bottom - half(i) : baseLevel + half(i) * (2 * d - 1)
            } else { items[i].t.x *= kx; items[i].t.y *= ky }
        }
    }

    func tick(_ date: Date, _ size: CGSize) {
        layout(size)
        let dt = min(lastDate.map { date.timeIntervalSince($0) } ?? 1 / 60, 1 / 30)
        lastDate = date
        guard dt > 0, W > 0 else { return }
        T += dt
        wave *= pow(0.25, dt)
        pal.tick(dt); pal2.tick(dt); sparks.tick(dt); bub.tick(dt)
        if Ot.demo > 0 { demo(dt) }

        var displaced = 0.0
        for i in items.indices {
            let h = half(i), f = sunk(i)
            displaced += f * h * h * 4
            items[i].land += dt
            items[i].lift += ((items[i].held ? 1 : 0) - items[i].lift) * min(1, dt * 14)
            if items[i].held {
                if f >= 1, items[i].t.mat.density < 1 { items[i].deep = true }
                items[i].wet = f > 0; continue
            }
            // 눌러 넣은 것이 솟아오르면 물방울이 튀고 친구가 좋아한다
            if items[i].deep, f < 0.75 {
                items[i].deep = false; pal.cheer(); pal2.cheer(); S.pop()
                for k in 0..<6 { sparks.add(3, items[i].t.x + Double(k - 3) * 6, surface - 4, vx: Double(k - 3) * 40, vy: -260 - Double(k % 3) * 60, life: 0.7, c: Color(hex: 0x8fd3ea)) }
            }
            // 가라앉는 것은 보글보글
            if f >= 1, items[i].t.vy > 60 {
                items[i].fizz += dt
                if items[i].fizz > 0.09 { items[i].fizz = 0; bub.add(2, items[i].t.x + Double.random(in: -h...h) * 0.6, items[i].t.y - h, vx: 0, vy: -110, life: 0.9, size: Double.random(in: 0.6...1.2)) }
            }
            var t = items[i].t
            // 아래로 중력, 위로는 밀어낸 물의 무게만큼 뜨는 힘
            t.vy += G * (1 - f / t.mat.density) * dt
            let drag = pow(0.02, (f > 0 ? max(f, 0.4) : 0) * dt)   // 물에 닿으면 물살이 붙잡는다
            t.vy *= drag; t.vx *= drag * pow(0.3, dt)
            t.x += t.vx * dt; t.y += t.vy * dt
            if f > 0, !items[i].wet, t.vy > 160 {
                let power = clamp(t.vy * sqrt(t.mass) / 1500, 0.1, 1)
                S.splash(power); Haptic.buzz(power > 0.6 ? 10 : 5)
                rings.append(Ring(x: t.x, v: power)); wave = min(12, wave + power * 9)
                for _ in 0..<Int(4 + power * 8) { sparks.add(3, t.x + Double.random(in: -h...h), surface - 2, vx: Double.random(in: -150...150), vy: -Double.random(in: 180...420) * (0.5 + power * 0.5), life: 0.7, c: Color(hex: 0x8fd3ea)) }
                items[i].land = 0
                if power > 0.5 { pal.gasp(); pal2.gasp() }
            }
            items[i].wet = f > 0
            if t.y + h > bottom {
                t.y = bottom - h
                if t.vy > 90 { S.knock(t.mat, clamp(t.vy * t.mass / 2500, 0.05, 0.35)) }
                t.vy = 0
            }
            if t.x - h < tx0 + 10 { t.x = tx0 + 10 + h; t.vx = abs(t.vx) * 0.3 }
            if t.x + h > tx1 - 10 { t.x = tx1 - 10 - h; t.vx = -abs(t.vx) * 0.3 }
            items[i].t = t
        }
        // 서로 밀어내기: 가벼운 쪽이 더 밀린다
        for i in items.indices {
            for j in (i + 1)..<items.count {
                let a = items[i].t, b = items[j].t
                let dx = b.x - a.x, dy = b.y - a.y, dist = max(hypot(dx, dy), 0.01), o = (half(i) + half(j)) * 1.02 - dist
                if o <= 0 { continue }
                let ia = items[i].held ? 0 : 1 / a.mass, ib = items[j].held ? 0 : 1 / b.mass
                guard ia + ib > 0 else { continue }
                let nx = dx / dist, ny = dy / dist
                items[i].t.x -= nx * o * ia / (ia + ib); items[i].t.y -= ny * o * ia / (ia + ib)
                items[j].t.x += nx * o * ib / (ia + ib); items[j].t.y += ny * o * ib / (ia + ib)
                let rel = (b.vx - a.vx) * nx + (b.vy - a.vy) * ny
                if rel < 0 {
                    let jmp = -1.2 * rel / (ia + ib)
                    items[i].t.vx -= jmp * ia * nx; items[i].t.vy -= jmp * ia * ny
                    items[j].t.vx += jmp * ib * nx; items[j].t.vy += jmp * ib * ny
                }
            }
        }
        // 잠긴 부피만큼 물이 차오른다
        surface += (baseLevel - displaced / (tx1 - tx0) - surface) * min(1, dt * 8)
        for i in rings.indices { rings[i].t += dt }
        rings.removeAll { $0.t > 1.4 }
    }

    // MARK: 그림

    private func room(_ ctx: GraphicsContext) {
        Prop.tiles(ctx, W, wainY: form == .pad ? H * 0.3 : H * 0.36, toY: bottom + 12, step: form == .pad ? 86 : 64)
        let sy = shelfY
        switch form {
        case .tall:
            Qb.window(ctx, CGRect(x: W * 0.08, y: H * 0.1, width: W * 0.34, height: H * 0.16), T: T, curtain: Qb.sky)
            Qb.shelf(ctx, x: W * 0.74, y: sy, w: W * 0.4, th: 11)
            Prop.duck(ctx.pen(W * 0.62, sy, k: 24))
        case .wide:
            Qb.window(ctx, CGRect(x: W * 0.05, y: H * 0.07, width: W * 0.16, height: H * 0.22), T: T, curtain: Qb.sky)
            Qb.shelf(ctx, x: W * 0.84, y: sy, w: W * 0.26, th: 10)
            Prop.duck(ctx.pen(W * 0.76, sy, k: 20))
            Prop.towel(ctx.pen(W * 0.42, H * 0.08, k: 30), .coral)
        case .pad:
            Qb.window(ctx, CGRect(x: W * 0.5 - 150, y: H * 0.07, width: 300, height: 210), T: T, curtain: Qb.sky)
            Qb.shelf(ctx, x: W * 0.82, y: sy, w: 250, th: 13); Prop.duck(ctx.pen(W * 0.82 - 70, sy, k: 34)); Ot.jar(ctx, W * 0.82 + 10, sy, k: 56, Qb.pink); Ot.jar(ctx, W * 0.82 + 72, sy, k: 44, Qb.sage)
            Prop.towel(ctx.pen(W * 0.17, H * 0.1, k: 60), .coral)
            Qb.picture(ctx, CGRect(x: W * 0.17 - 60, y: H * 0.19, width: 120, height: 100), 3, T: T)
        }
    }

    private func wavy(_ x: Double) -> Double { let amp = 1.5 + wave; return surface + sin(x / 34 + T * 2.2) * amp + sin(x / 13 - T * 3.1) * amp * 0.35 }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        room(ctx)
        if form == .pad {
            pal.draw(ctx, tx1 + 74, bottom + 34, k: palK); pal2.draw(ctx, tx0 - 74, bottom + 34, k: palK)
        } else { pal.draw(ctx, W * (form == .tall ? 0.8 : 0.88), shelfY, k: palK, shadow: false) }
        // 받침대(물통이 놓인 선반)
        Ot.bench(ctx, W, H, y: bottom + 12, top: 0xf3dfbd, front: 0xddb987, slab: 18)
        // 물통: 유리 뒤판
        let top = rimY, tank = CGRect(x: tx0, y: top, width: tx1 - tx0, height: bottom + 8 - top)
        Qb.shadow(ctx, (tx0 + tx1) / 2, bottom + 14, (tx1 - tx0) * 0.52, o: 0.1, flat: 0.03)
        ctx.fill(Path(roundedRect: tank, cornerRadius: 14), with: .color(.white.opacity(0.32)))
        for pass in 0..<2 {
            for i in items.indices where items[i].held == (pass == 1) {
                let it = items[i], h = half(i), sq = Qe.squash(it.land, amp: 0.1), k = 1 + it.lift * 0.08
                var g = ctx
                g.translateBy(x: it.t.x, y: it.t.y + h); g.scaleBy(x: (1 - sq) * k, y: (1 + sq) * k)
                Ot.thing(g, it.t.mat, round: it.t.round, x: 0, y: -h, half: h)
            }
        }
        // 물(물건 위에 덮어서 잠긴 부분이 물빛으로 보인다)
        var inside = ctx
        inside.clip(to: Path(roundedRect: tank.insetBy(dx: 7, dy: 0), cornerRadius: 10))
        var water = Path()
        water.move(to: CGPoint(x: tx0, y: bottom + 8))
        var x = tx0
        while x <= tx1 + 8 { water.addLine(to: CGPoint(x: x, y: wavy(x))); x += 8 }
        water.addLine(to: CGPoint(x: tx1 + 8, y: bottom + 8)); water.closeSubpath()
        inside.fill(water, with: .linearGradient(Gradient(colors: [Color(hex: 0x9fdcea, opacity: 0.5), Color(hex: 0x4fa3dc, opacity: 0.62)]),
                                                 startPoint: CGPoint(x: 0, y: surface), endPoint: CGPoint(x: 0, y: bottom)))
        var deep = inside
        deep.clip(to: water)
        for i in 0..<4 {                                         // 물속으로 드는 빛줄기
            let bx = tx0 + (tx1 - tx0) * (0.12 + 0.24 * Double(i)) + sin(T * 0.5 + Double(i)) * 12, bw = 34.0 + Double(i % 2) * 22
            var ray = Path()
            ray.move(to: CGPoint(x: bx, y: surface - 10)); ray.addLine(to: CGPoint(x: bx + bw, y: surface - 10))
            ray.addLine(to: CGPoint(x: bx + bw - 70, y: bottom + 8)); ray.addLine(to: CGPoint(x: bx - 100, y: bottom + 8)); ray.closeSubpath()
            deep.fill(ray, with: .color(.white.opacity(0.07)))
        }
        bub.draw(deep)
        var crest = Path()
        x = tx0
        while x <= tx1 + 8 { let p = CGPoint(x: x, y: wavy(x)); if x == tx0 { crest.move(to: p) } else { crest.addLine(to: p) }; x += 8 }
        inside.stroke(crest.offsetBy(dx: 0, dy: 5), with: .color(.white.opacity(0.22)), style: StrokeStyle(lineWidth: 5, lineCap: .round))
        inside.stroke(crest, with: .color(.white.opacity(0.85)), style: StrokeStyle(lineWidth: 3.5, lineCap: .round))
        for r in rings {
            let a = clamp(1 - r.t / 1.4, 0, 1) * r.v, rad = r.t * u * 2.4
            inside.stroke(ellipsePath(r.x, surface, rad, rad * 0.16), with: .color(.white.opacity(a * 0.8)), lineWidth: 3.5)
        }
        // 유리벽과 테두리
        for sx in [tx0, tx1 - 8] {
            ctx.fill(Path(roundedRect: CGRect(x: sx, y: top, width: 8, height: bottom + 8 - top), cornerRadius: 4), with: .color(Color(hex: 0xeaf7fa, opacity: 0.9)))
            ctx.fill(Path(roundedRect: CGRect(x: sx + 5, y: top, width: 3, height: bottom + 8 - top), cornerRadius: 1.5), with: .color(Color(hex: 0x8fc4d6, opacity: 0.55)))
        }
        ctx.fill(Path(roundedRect: CGRect(x: tx0, y: bottom, width: tx1 - tx0, height: 12), cornerRadius: 5), with: .color(Color(hex: 0xdff1f5)))
        ctx.fill(Path(roundedRect: CGRect(x: tx0, y: bottom + 7, width: tx1 - tx0, height: 5), cornerRadius: 2.5), with: .color(Color(hex: 0x8fc4d6, opacity: 0.6)))
        ctx.fill(Path(roundedRect: CGRect(x: tx0 + 22, y: top + 16, width: 9, height: min(90, (bottom - top) * 0.2)), cornerRadius: 4.5), with: .color(.white.opacity(0.55)))
        // 물높이 눈금: 빈 물통일 때 높이에 굵은 금
        for k in -3...3 {
            let y = baseLevel + Double(k) * u * 0.25
            ctx.fill(Path(roundedRect: CGRect(x: tx0 + 9, y: y - 2.5, width: k == 0 ? 30 : 16, height: 5), cornerRadius: 2.5), with: .color(k == 0 ? Color.coral : .white.opacity(0.85)))
        }
        sparks.draw(ctx)
    }

    /// (확인용) 코르크를 눌러 넣었다 놓고, 쇠구슬을 위에서 떨어뜨린다
    private func demo(_ dt: Double) {
        let was = demoT; demoT += dt
        if demoT < 1.2 { items[0].held = true; items[0].t.y = min(bottom - half(0), surface + half(0) * 1.6 + demoT * 90); items[0].t.vy = 0 }
        else if was < 1.2 { items[0].held = false }
        if was < 0.3, demoT >= 0.3 { items[5].t.y = rimY - 40; items[5].t.vy = 0; items[5].wet = false }
        if was < 2.2, demoT >= 2.2 { items[4].t.y = rimY - 40; items[4].t.vy = 0; items[4].wet = false }
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        let x = Double(p.x), y = Double(p.y)
        pal.watch(x, y, from: form == .pad ? tx1 + 74 : W * 0.8, form == .pad ? bottom : shelfY, k: palK)
        pal2.watch(x, y, from: tx0 - 74, bottom, k: palK)
        switch phase {
        case .began:
            var hit: Int?
            for i in items.indices where !items[i].held {
                let h = max(half(i) * 1.25, 30)
                if abs(x - items[i].t.x) < h, abs(y - items[i].t.y) < h { hit = i }
            }
            guard let i = hit else {
                // 빈 물을 톡 치면 물결이 인다
                if x > tx0, x < tx1, y > surface - 20, y < bottom { rings.append(Ring(x: x, v: 0.5)); wave = min(12, wave + 3); S.drop(PENTA[clamp(Int((x - tx0) / (tx1 - tx0) * 8), 0, 9)], 0.5); Haptic.buzz(4) }
                return
            }
            items[i].held = true; items[i].dx = x - items[i].t.x; items[i].dy = y - items[i].t.y
            items[i].t.vx = 0; items[i].t.vy = 0
            holds[id] = i
            Haptic.buzz(items[i].t.mass > 1.2 ? 10 : 4)
        case .moved:
            if let i = holds[id] {
                items[i].t.x = clamp(x - items[i].dx, tx0 + half(i) + 10, tx1 - half(i) - 10)
                items[i].t.y = min(y - items[i].dy, bottom - half(i))
            }
        case .ended:
            if let i = holds.removeValue(forKey: id) { items[i].held = false }
        }
    }
}

struct FloatToy: View {
    let model: FloatModel

    var body: some View {
        ToyCanvas(model: model)
            .background(Color(hex: 0xeaf5f1))
            .accessibilityElement()
            .accessibilityLabel("동동 물통. 물건을 물에 넣어 뜨는지 가라앉는지 보세요.")
    }
}
