import SwiftUI

/// 5. 기우뚱 저울 — 무게. 물건을 접시에 올리면 무거운 쪽이 내려간다.
/// 크다고 무거운 게 아니다: 작은 쇠구슬이 큰 코르크보다 무겁다.
final class ScaleModel: ObservableObject, ToyModel {
    private enum Place: Equatable { case table, held, falling, pan(Int) }
    private struct Item { var t: Thing; var place = Place.table; var dx = 0.0, dy = 0.0 }

    private var items: [Item] = [
        (Material.cork, 1.35, false), (.wood, 0.8, false), (.wood, 1.05, false), (.wood, 1.35, false), (.stone, 0.85, true), (.iron, 0.7, true),
    ].map { Item(t: Thing(mat: $0.0, size: $0.1, round: $0.2)) }
    private var pans: [[Int]] = [[], []]     // 왼쪽·오른쪽 접시에 놓인 순서
    private var holds: [Int: Int] = [:]
    private var W = 0.0, H = 0.0, u = 40.0
    private var theta = 0.0, omega = 0.0     // 저울대 기울기(오른쪽이 내려가면 +)
    private var lastDate: Date?
    private let G = 2400.0

    private var cx: Double { W / 2 }
    private var beamY: Double { H * 0.34 }
    private var L: Double { min(W * 0.3, H * 0.42) }
    private var pw: Double { L * 0.58 }
    private var rope: Double { H * 0.15 }
    private var floor: Double { H * 0.88 }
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
        W = w; H = h; u = clamp(min(W, H) * 0.105, 30, 64)
        for i in items.indices {
            if first { items[i].t.x = W * (Double(i) + 0.5) / Double(items.count) } else { items[i].t.x *= kx }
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

        // 저울대: 무거운 쪽으로 기운다. 많이 실을수록 천천히 움직인다(관성).
        let mL = panMass(0), mR = panMass(1), inertia = 1 + (mL + mR) * 0.45
        let target = 0.34 * tanh((mR - mL) / 1.1)
        omega += ((target - theta) * 26 - omega * 3.2) / inertia * dt
        theta += omega * dt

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
                    pans[p].append(i); items[i].place = .pan(p); items[i].t.vy = 0
                    omega += (p == 1 ? 1 : -1) * m * vy * 0.0005 / inertia   // 쿵 떨어지면 접시가 출렁
                    S.knock(items[i].t.mat, m * vy / 2600)
                    Haptic.buzz(m > 1.2 ? 12 : 6)
                    landed = true
                    break
                }
            }
            if !landed, items[i].t.y + h >= floor {
                items[i].t.y = floor - h; items[i].t.vy = 0; items[i].place = .table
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

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        let walnut = Color.walnut
        // 기둥과 받침
        ctx.fill(Path(roundedRect: CGRect(x: cx - u * 0.9, y: floor - 12, width: u * 1.8, height: 12), cornerRadius: 5), with: .color(walnut))
        ctx.fill(Path(roundedRect: CGRect(x: cx - u * 0.13, y: beamY - 4, width: u * 0.26, height: floor - beamY), cornerRadius: 4), with: .color(walnut))
        // 접시와 줄
        for p in 0..<2 {
            let c = panCenter(p), s = p == 0 ? -1.0 : 1.0
            let end = CGPoint(x: cx + s * L * cos(theta), y: beamY + s * L * sin(theta))
            var ropes = Path()
            for k in [-0.9, 0.9] { ropes.move(to: end); ropes.addLine(to: CGPoint(x: c.x + pw * k, y: c.y + 2)) }
            ctx.stroke(ropes, with: .color(Color(hex: 0x8a6a45)), style: StrokeStyle(lineWidth: 2, lineCap: .round))
            ctx.fill(Path(roundedRect: CGRect(x: c.x - pw, y: c.y, width: pw * 2, height: 10), cornerRadius: 5), with: .color(Color(hex: 0xb58a58)))
            ctx.fill(Path(roundedRect: CGRect(x: c.x - pw, y: c.y, width: pw * 2, height: 6), cornerRadius: 3), with: .color(.maple))
        }
        // 저울대
        var b = ctx
        b.translateBy(x: cx, y: beamY); b.rotate(by: .radians(theta))
        b.fill(Path(roundedRect: CGRect(x: -L - 12, y: -7, width: L * 2 + 24, height: 14), cornerRadius: 7), with: .color(.beech))
        b.fill(Path(roundedRect: CGRect(x: -L - 12, y: 2, width: L * 2 + 24, height: 5), cornerRadius: 2.5), with: .color(Color(hex: 0xb58a58)))
        ctx.fill(ellipsePath(cx, beamY, 8, 8), with: .color(Color(hex: 0xc8962d)))
        ctx.fill(ellipsePath(cx - 2, beamY - 2, 3, 3), with: .color(Color(hex: 0xfff3c4)))
        // 물건: 놓인 것 먼저, 들고 있거나 떨어지는 것은 맨 위에
        for pass in 0..<2 {
            for i in items.indices {
                let top = items[i].place == .held || items[i].place == .falling
                if top != (pass == 1) { continue }
                drawThing(ctx, items[i].t.mat, round: items[i].t.round, x: items[i].t.x, y: items[i].t.y, half: half(i))
            }
        }
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        let x = Double(p.x), y = Double(p.y)
        switch phase {
        case .began:
            var hit: Int?
            for i in items.indices where items[i].place != .held {
                let h = max(half(i) * 1.25, 26)
                if abs(x - items[i].t.x) < h, abs(y - items[i].t.y) < h { hit = i }
            }
            guard let i = hit else { return }
            if case .pan(let pn) = items[i].place { pans[pn].removeAll { $0 == i } }
            items[i].place = .held; items[i].dx = x - items[i].t.x; items[i].dy = y - items[i].t.y
            holds[id] = i
            S.knock(items[i].t.mat, 0.12)
            Haptic.buzz(items[i].t.mass > 1.2 ? 10 : 4)   // 무거운 건 손에 묵직하게
        case .moved:
            if let i = holds[id] { items[i].t.x = x - items[i].dx; items[i].t.y = y - items[i].dy }
        case .ended:
            if let i = holds.removeValue(forKey: id) { items[i].place = .falling; items[i].t.vy = 0 }
        }
    }
}

struct ScaleToy: View {
    let model: ScaleModel

    var body: some View {
        ToyCanvas(model: model)
            .background(Backdrop(plank: 0.12))
            .accessibilityElement()
            .accessibilityLabel("기우뚱 저울. 물건을 접시에 올려 무게를 견주어 보세요.")
    }
}
