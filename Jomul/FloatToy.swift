import SwiftUI

/// 8. 동동 물통 — 뜨고 가라앉기. 코르크와 나무는 뜨고 돌과 쇠는 가라앉는다.
/// 물건이 물에 잠긴 만큼 물높이가 올라간다. 뜨는 것을 눌러 넣으면 도로 솟아오른다.
final class FloatModel: ObservableObject, ToyModel {
    private struct Body { var t: Thing; var held = false, dx = 0.0, dy = 0.0, wet = true }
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

    private var baseLevel: Double { H * 0.44 }
    private var bottom: Double { H * 0.95 }
    private func half(_ i: Int) -> Double { u * items[i].t.size / 2 }
    /// 물에 잠긴 비율(0…1)
    private func sunk(_ i: Int) -> Double { clamp((items[i].t.y + half(i) - surface) / (half(i) * 2), 0, 1) }

    private func layout(_ size: CGSize) {
        let w = Double(size.width), h = Double(size.height)
        guard w > 0, h > 0, w != W || h != H else { return }
        let first = W == 0, kx = first ? 1 : w / W, ky = first ? 1 : h / H
        W = w; H = h; u = clamp(min(W, H) * 0.115, 32, 70)
        if first { surface = baseLevel }
        for i in items.indices {
            if first {
                items[i].t.x = W * (Double(i) + 0.5) / Double(items.count)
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

        var displaced = 0.0
        for i in items.indices {
            let h = half(i), f = sunk(i)
            displaced += f * h * h * 4
            if items[i].held { items[i].wet = f > 0; continue }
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
            }
            items[i].wet = f > 0
            if t.y + h > bottom {
                t.y = bottom - h
                if t.vy > 90 { S.knock(t.mat, clamp(t.vy * t.mass / 2500, 0.05, 0.35)) }
                t.vy = 0
            }
            if t.x - h < 6 { t.x = 6 + h; t.vx = abs(t.vx) * 0.3 }
            if t.x + h > W - 6 { t.x = W - 6 - h; t.vx = -abs(t.vx) * 0.3 }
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
        surface += (baseLevel - displaced / W - surface) * min(1, dt * 8)
        for i in rings.indices { rings[i].t += dt }
        rings.removeAll { $0.t > 1.4 }
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        for pass in 0..<2 {
            for i in items.indices where items[i].held == (pass == 1) {
                drawThing(ctx, items[i].t.mat, round: items[i].t.round, x: items[i].t.x, y: items[i].t.y, half: half(i))
            }
        }
        // 물(물건 위에 덮어서 잠긴 부분이 물빛으로 보인다)
        var water = Path()
        water.move(to: CGPoint(x: -BLEED, y: H))
        let amp = 1.5 + wave
        var x = -BLEED
        while x <= W + BLEED {
            water.addLine(to: CGPoint(x: x, y: surface + sin(x / 34 + T * 2.2) * amp + sin(x / 13 - T * 3.1) * amp * 0.35))
            x += 8
        }
        water.addLine(to: CGPoint(x: W + BLEED, y: H)); water.closeSubpath()
        ctx.fill(water, with: .linearGradient(Gradient(colors: [Color(hex: 0x9fcfd0, opacity: 0.5), Color(hex: 0x5a949c, opacity: 0.62)]),
                                              startPoint: CGPoint(x: 0, y: surface), endPoint: CGPoint(x: 0, y: H)))
        var top = Path()
        x = -BLEED
        while x <= W + BLEED {
            let p = CGPoint(x: x, y: surface + sin(x / 34 + T * 2.2) * amp + sin(x / 13 - T * 3.1) * amp * 0.35)
            if x == -BLEED { top.move(to: p) } else { top.addLine(to: p) }
            x += 8
        }
        ctx.stroke(top, with: .color(.white.opacity(0.65)), style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
        for r in rings {
            let a = clamp(1 - r.t / 1.4, 0, 1) * r.v, rad = r.t * u * 2.4
            ctx.stroke(ellipsePath(r.x, surface, rad, rad * 0.16), with: .color(.white.opacity(a * 0.8)), lineWidth: 2.5)
        }
        // 바닥
        ctx.fill(Path(CGRect(x: -BLEED, y: bottom, width: W + BLEED * 2, height: H - bottom + BLEED)), with: .color(Color(hex: 0xb58a58)))
        // 물높이 눈금: 빈 물통일 때 높이에 굵은 금
        var marks = Path()
        for k in -3...3 {
            let y = baseLevel + Double(k) * u * 0.25
            marks.move(to: CGPoint(x: 6, y: y)); marks.addLine(to: CGPoint(x: k == 0 ? 30 : 18, y: y))
        }
        ctx.stroke(marks, with: .color(Color(hex: 0x6e4a2e, opacity: 0.55)), style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        let x = Double(p.x), y = Double(p.y)
        switch phase {
        case .began:
            var hit: Int?
            for i in items.indices where !items[i].held {
                let h = max(half(i) * 1.25, 28)
                if abs(x - items[i].t.x) < h, abs(y - items[i].t.y) < h { hit = i }
            }
            guard let i = hit else { return }
            items[i].held = true; items[i].dx = x - items[i].t.x; items[i].dy = y - items[i].t.y
            items[i].t.vx = 0; items[i].t.vy = 0
            holds[id] = i
            Haptic.buzz(items[i].t.mass > 1.2 ? 10 : 4)
        case .moved:
            if let i = holds[id] {
                items[i].t.x = clamp(x - items[i].dx, half(i) + 6, W - half(i) - 6)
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
            .background(Color.linen.grain(Tex.speckle, opacity: 0.3))
            .accessibilityElement()
            .accessibilityLabel("동동 물통. 물건을 물에 넣어 뜨는지 가라앉는지 보세요.")
    }
}
