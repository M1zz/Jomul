import SwiftUI

/// 2. 통통 나무 — 실로폰. 손가락으로 죽 그으면 차례로 울린다. 가운데를 칠수록 크게 울린다.
/// 빈 바탕 위에 실로폰만 놓여 있다.
/// 세로 전화에서는 막대가 아래에서 위로 쌓이고(긴 막대가 아래), 가로 전화와 아이패드에서는 왼쪽에서 오른쪽으로 놓인다.
final class WoodModel: ObservableObject, ToyModel {
    private static let colors: [UInt32] = [0xe8604a, 0xf28a3a, 0xf5c93a, 0x8fbf7a, 0x4fb8a0, 0x4fa3dc, 0x6f8fd0, 0x9a7fd0]
    private var W = 0.0, H = 0.0
    private var form = OtForm.tall
    private var lastDate: Date?
    private var dip = [QbSpring](repeating: QbSpring(), count: 8)
    private var hit = [Double](repeating: 9, count: 8), at = [CGPoint](repeating: .zero, count: 8)
    private var last: [Int: Int] = [:]   // 손가락 → 지금 닿은 막대(-1은 빈 곳)
    private var sparks = Sparks()
    private var demoT = 0.0, demoN = 0
    private var rolls = Rolls()

    private var wallY: Double { form == .pad ? H * 0.25 : (form == .tall ? H * 0.215 : H * 0.24) }

    /// 막대 여덟 개의 자리(화면 좌표)
    private func bars() -> [CGRect] {
        if form == .tall {
            let y0 = wallY + H * 0.045, y1 = H * 0.965, pitch = (y1 - y0) / 8, th = pitch - 9
            return (0..<8).map { i in
                let w = W * (0.9 - 0.045 * Double(i))
                return CGRect(x: W / 2 - w / 2, y: y1 - pitch * Double(i + 1) + 4.5, width: w, height: th)
            }
        }
        let pitch = min(W * 0.86 / 8, 96), th = pitch - 10, x0 = W / 2 - pitch * 4
        let cy = form == .pad ? H * 0.62 : wallY + (H - wallY) * 0.52, long = min((H - wallY) * 0.84, 540)
        return (0..<8).map { i in
            let h = long * (1 - 0.058 * Double(i))
            return CGRect(x: x0 + pitch * Double(i) + 5, y: cy - h / 2, width: th, height: h)
        }
    }

    func tick(_ date: Date, _ size: CGSize) {
        W = Double(size.width); H = Double(size.height); form = Ot.form(W, H)
        let dt = min(lastDate.map { date.timeIntervalSince($0) } ?? 1 / 60, 1 / 30)
        lastDate = date
        sparks.tick(dt)
        rolls.track(size, dt, bars().map { CGPoint(x: $0.midX, y: $0.midY) }, r: 60, lean: false)
        for i in 0..<8 { dip[i].step(0, dt, k: 260, c: 14); hit[i] += dt }
        if Ot.demo > 0 {                                         // (확인용) 차례로 두드린다
            demoT += dt
            if demoT > 0.5 + Double(demoN) * 0.2, demoN < 16 { let b = bars()[demoN % 8]; play(demoN % 8, at: CGPoint(x: b.midX, y: b.midY)); demoN += 1 }
        }
    }

    private func play(_ i: Int, at p: CGPoint) {
        let b = bars()[i], tall = form == .tall
        // 가운데를 칠수록 크게 울린다
        let f = tall ? Double((p.x - b.minX) / b.width) : Double((p.y - b.minY) / b.height)
        S.wood(PENTA[i], clamp(1 - abs(f - 0.5) * 0.9, 0.35, 1))
        Haptic.buzz(5)
        dip[i].v += 9; hit[i] = 0; at[i] = p
        sparks.add(5, p.x, p.y - 12, vx: Double.random(in: -30...30), vy: -80, life: 1.0)
        for k in 0..<3 { sparks.add(0, p.x, p.y, vx: Double(k - 1) * 100, vy: -180, life: 0.55, c: Qb.c(Self.colors[i]), size: 0.7) }
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        let bs = bars(), tall = form == .tall
        Backdrops.plain(ctx, W, H, 0xf3dfbd)
        // 받침대 두 줄: 막대가 짧아지는 쪽으로 모인다
        for s in [-1.0, 1.0] {
            var rail = Path()
            if tall {
                rail.move(to: CGPoint(x: W / 2 + s * bs[0].width * 0.31, y: bs[0].maxY + 6)); rail.addLine(to: CGPoint(x: W / 2 + s * bs[7].width * 0.31, y: bs[7].minY - 6))
            } else {
                rail.move(to: CGPoint(x: bs[0].minX - 6, y: bs[0].midY + s * bs[0].height * 0.31)); rail.addLine(to: CGPoint(x: bs[7].maxX + 6, y: bs[7].midY + s * bs[7].height * 0.31))
            }
            ctx.stroke(rail.offsetBy(dx: 0, dy: 6), with: .color(Qb.c(0x3a2640, 0.14)), style: StrokeStyle(lineWidth: 18, lineCap: .round))
            ctx.stroke(rail.offsetBy(dx: 0, dy: 3), with: .color(Qb.dark(Qb.beech, 0.3)), style: StrokeStyle(lineWidth: 18, lineCap: .round))
            ctx.stroke(rail, with: .color(Qb.c(Qb.beech)), style: StrokeStyle(lineWidth: 18, lineCap: .round))
        }
        // 막대
        for i in 0..<8 {
            let ctx = rolls.on(ctx, i)
            let d = dip[i].x, age = hit[i], jig = sin(age * 70) * exp(-age * 9) * 2.2
            let r = bs[i].offsetBy(dx: tall ? 0 : jig, dy: d * 5 + (tall ? jig : 0)), hex = Self.colors[i]
            let path = Path(roundedRect: r, cornerRadius: 15)
            ctx.fill(path.offsetBy(dx: 0, dy: 9 - d * 5), with: .color(Qb.c(0x3a2640, 0.2)))
            ctx.fill(path.offsetBy(dx: 0, dy: 6 - d * 4), with: .color(Qb.dark(hex, 0.34)))
            Qb.solid(ctx, path, hex, grain: !tall, shade: 0.7)
            var c = ctx
            c.clip(to: path)
            if tall { for k in [0.3, 0.62] { c.fill(Path(CGRect(x: r.minX, y: r.minY + r.height * k, width: r.width, height: 2.5)), with: .color(Qb.dark(hex, 0.35).opacity(0.18))) } }
            if age < 0.3 { c.fill(path, with: .color(.white.opacity(0.4 * (1 - age / 0.3)))) }
            for s in [-1.0, 1.0] {                               // 못
                let px = tall ? r.midX + s * r.width * 0.31 : r.midX, py = tall ? r.midY : r.midY + s * r.height * 0.31
                ctx.fill(ellipsePath(px, py + 1.5, 6.5, 6.5), with: .color(.white.opacity(0.35)))
                ctx.fill(ellipsePath(px, py, 6, 6), with: .color(Qb.c(0x4a3120)))
                ctx.fill(ellipsePath(px - 1.5, py - 1.5, 2, 2), with: .color(.white.opacity(0.4)))
            }
            Ot.ring(ctx, at[i].x, at[i].y, age: age)
        }
        sparks.draw(ctx)
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        let bs = bars()
        func bar(_ p: CGPoint) -> Int { bs.firstIndex { $0.insetBy(dx: -4, dy: -4).contains(p) } ?? -1 }
        switch phase {
        case .began:
            let b = bar(p)
            last[id] = b
            if b >= 0 { play(b, at: p) }
            else if p.y > wallY { S.knock(.wood, 0.12) }
        case .moved:
            guard let prev = last[id] else { return }
            let b = bar(p)
            if b != prev { last[id] = b; if b >= 0 { play(b, at: p) } }
        case .ended:
            last[id] = nil
        }
    }
}

struct WoodToy: View {
    @StateObject private var model = WoodModel()
    var body: some View {
        ToyCanvas(model: model)
            .background(Color(hex: 0xf3dfbd))
            .accessibilityElement()
            .accessibilityLabel("통통 나무 실로폰")
    }
}

/// 손가락이 닿은 자리에서 퍼지는 하얀 고리
struct RingView: View {
    let p: CGPoint
    @State private var grown = false

    var body: some View {
        Circle().stroke(Color.white, lineWidth: 3)
            .frame(width: 20, height: 20)
            .scaleEffect(grown ? 3.2 : 0.4)
            .opacity(grown ? 0 : 0.9)
            .position(p)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            .onAppear { withAnimation(.easeOut(duration: 0.42)) { grown = true } }
    }
}
