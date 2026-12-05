import SwiftUI

/// 빙글 톱니 — 하나를 돌리면 맞물린 톱니가 반대로 돈다. 작은 톱니일수록 빨리 돈다.
final class GearsModel: ObservableObject, ToyModel {
    private let teeth = [22, 13, 9, 16]
    private let dirs = [-0.85, 0.55, -1.0]          // 다음 톱니가 붙는 방향
    private let tints: [Color] = [Color(hex: 0xdba63f), Color(hex: 0xd0694f), Color(hex: 0x5fa8dc), Color(hex: 0x8fae7e)]
    private var cx = [Double](repeating: 0, count: 4), cy = [Double](repeating: 0, count: 4)
    private var k = [1.0, 0, 0, 0], c = [0.0, 0, 0, 0]   // 톱니 i의 각도 = c + k × 기준 각도
    private var m = 4.0                                 // 이 하나의 크기
    private var a = 0.0, w = 0.0
    private var holds: [Int: (gear: Int, ang: Double, at: Double)] = [:]
    private var lastTooth = 0, lastTick = 0.0
    private var W = 0.0, H = 0.0
    private var lastDate: Date?

    private func r(_ i: Int) -> Double { Double(teeth[i]) * m }

    private func layout(_ size: CGSize) {
        let w = Double(size.width), h = Double(size.height)
        guard w > 0, h > 0, w != W || h != H else { return }
        W = w; H = h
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
        m = min(W * 0.92 / (x1 - x0), H * 0.82 / (y1 - y0))
        for i in 0..<4 { cx[i] = W / 2 + (px[i] - (x0 + x1) / 2) * m; cy[i] = H * 0.52 + (py[i] - (y0 + y1) / 2) * m }
    }

    func tick(_ date: Date, _ size: CGSize) {
        layout(size)
        let dt = min(lastDate.map { date.timeIntervalSince($0) } ?? 1 / 60, 1 / 30)
        lastDate = date
        guard dt > 0 else { return }
        if holds.isEmpty { a += w * dt; w *= pow(0.3, dt) }
        // 이 하나 넘어갈 때마다 딸깍
        let tooth = Int((a / (TAU / Double(teeth[0]))).rounded(.down)), now = CACurrentMediaTime()
        if tooth != lastTooth {
            lastTooth = tooth
            if now - lastTick > 0.035 { lastTick = now; S.tick(abs(tooth) % 5); Haptic.buzz(4) }
        }
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        for i in 0..<4 {
            let n = teeth[i], rad = r(i), ang = c[i] + k[i] * a, pitch = TAU / Double(n)
            var g = ctx
            g.translateBy(x: cx[i], y: cy[i])
            var sh = g
            sh.translateBy(x: 3, y: 6)
            sh.fill(ellipsePath(0, 0, rad + m * 0.6, rad + m * 0.6), with: .color(Color(hex: 0x4a2d12, opacity: 0.18)))
            g.rotate(by: .radians(ang))
            var p = Path()
            for t in 0..<n {
                let mid = Double(t) * pitch
                let pts = [(rad - m, mid - pitch * 0.27), (rad + m, mid - pitch * 0.13), (rad + m, mid + pitch * 0.13), (rad - m, mid + pitch * 0.27)]
                for (j, q) in pts.enumerated() {
                    let pt = CGPoint(x: cos(q.1) * q.0, y: sin(q.1) * q.0)
                    if t == 0, j == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
                }
            }
            p.closeSubpath()
            g.fill(p, with: .color(tints[i]))
            g.fill(ellipsePath(0, 0, rad - m * 1.6, rad - m * 1.6), with: .color(.white.opacity(0.16)))
            let holes = i == 2 ? 3 : 5
            for hk in 0..<holes {
                let ha = Double(hk) / Double(holes) * TAU
                g.fill(ellipsePath(cos(ha) * rad * 0.52, sin(ha) * rad * 0.52, rad * 0.17, rad * 0.17), with: .color(Color(hex: 0x4a2d12, opacity: 0.28)))
            }
            // 도는 게 보이도록 찍어 둔 점
            g.fill(ellipsePath(rad * 0.52, 0, rad * 0.17, rad * 0.17), with: .color(.cream))
            g.fill(ellipsePath(0, 0, rad * 0.2, rad * 0.2), with: .color(.walnut))
            g.fill(ellipsePath(0, 0, rad * 0.08, rad * 0.08), with: .color(Color(hex: 0xc8962d)))
        }
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        let x = Double(p.x), y = Double(p.y), now = CACurrentMediaTime()
        switch phase {
        case .began:
            guard let i = (0..<4).first(where: { hypot(x - cx[$0], y - cy[$0]) < r($0) + m + 8 }) else { return }
            holds[id] = (i, atan2(y - cy[i], x - cx[i]), now)
            w = 0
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
        }
    }
}

struct GearsToy: View {
    let model: GearsModel
    var body: some View {
        ToyCanvas(model: model)
            .background(Color.maple.grain(Tex.woodH, opacity: 0.35))
            .accessibilityElement()
            .accessibilityLabel("빙글 톱니. 톱니를 돌려 보세요.")
    }
}

/// 딩동 종 — 큰 종은 낮게, 작은 종은 높게 운다. 손가락으로 죽 훑으면 차례로 울린다.
final class BellsModel: ObservableObject, ToyModel {
    private var ang = [Double](repeating: 0, count: 5), vel = [Double](repeating: 0, count: 5)
    private var last: [Int: Int] = [:]
    private var W = 0.0, H = 0.0
    private var lastDate: Date?
    private let tints: [Color] = [Color(hex: 0xc9644f), Color(hex: 0xdba63f), Color(hex: 0x4fb8a0), Color(hex: 0x6f8fb8), Color(hex: 0x8f7aa6)]

    private var beamY: Double { H * 0.2 }
    private func x(_ i: Int) -> Double { W * (Double(i) + 0.5) / 5 }
    private func size(_ i: Int) -> Double { min(W / 5 * 0.86, H * 0.3) * (1 - Double(i) * 0.09) }
    private func rope(_ i: Int) -> Double { H * 0.1 + Double(i) * H * 0.012 }

    func tick(_ date: Date, _ size: CGSize) {
        W = Double(size.width); H = Double(size.height)
        let dt = min(lastDate.map { date.timeIntervalSince($0) } ?? 1 / 60, 1 / 30)
        lastDate = date
        for i in 0..<5 { vel[i] += (-70 * ang[i] - 2.4 * vel[i]) * dt; ang[i] += vel[i] * dt }
    }

    private func ring(_ i: Int, _ dir: Double) {
        vel[i] += dir * 5
        S.bell(PENTA[i] * 2, 0.9)
        Haptic.buzz(i < 2 ? 10 : 6)
    }

    private func bell(at p: CGPoint) -> Int? {
        (0..<5).first { abs(Double(p.x) - x($0)) < size($0) * 0.62 && Double(p.y) > beamY && Double(p.y) < beamY + rope($0) + size($0) * 1.35 }
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        ctx.fill(Path(roundedRect: CGRect(x: -BLEED, y: beamY - 9, width: W + BLEED * 2, height: 18), cornerRadius: 9), with: .color(.beech))
        ctx.fill(Path(CGRect(x: -BLEED, y: beamY + 3, width: W + BLEED * 2, height: 6)), with: .color(Color(hex: 0xb58a58)))
        for i in 0..<5 {
            let w = size(i), h = w * 1.05, y0 = rope(i), y1 = y0 + h
            var g = ctx
            g.translateBy(x: x(i), y: beamY); g.rotate(by: .radians(ang[i]))
            var cord = Path(); cord.move(to: .zero); cord.addLine(to: CGPoint(x: 0, y: y0 + 4))
            g.stroke(cord, with: .color(Color(hex: 0x8a6a45)), lineWidth: 3)
            // 추는 종보다 한 박자 늦게 흔들린다
            var cl = g
            cl.translateBy(x: 0, y: y0 + h * 0.3); cl.rotate(by: .radians(-ang[i] * 1.8))
            cl.fill(ellipsePath(0, h * 0.82, w * 0.11, w * 0.11), with: .color(Color(hex: 0xc8962d)))
            var b = Path()
            b.move(to: CGPoint(x: -w * 0.42, y: y1))
            b.addCurve(to: CGPoint(x: 0, y: y0), control1: CGPoint(x: -w * 0.42, y: y0 + h * 0.3), control2: CGPoint(x: -w * 0.28, y: y0))
            b.addCurve(to: CGPoint(x: w * 0.42, y: y1), control1: CGPoint(x: w * 0.28, y: y0), control2: CGPoint(x: w * 0.42, y: y0 + h * 0.3))
            b.addLine(to: CGPoint(x: w * 0.52, y: y1 + h * 0.1)); b.addLine(to: CGPoint(x: -w * 0.52, y: y1 + h * 0.1)); b.closeSubpath()
            g.fill(b, with: .color(tints[i]))
            var band = g
            band.clip(to: b)
            band.fill(Path(CGRect(x: -w, y: y1 - h * 0.08, width: w * 2, height: h * 0.1)), with: .color(.cream))
            band.fill(ellipsePath(-w * 0.18, y0 + h * 0.35, w * 0.09, h * 0.22, 0.25), with: .color(.white.opacity(0.35)))
            g.fill(ellipsePath(0, y0, w * 0.09, w * 0.09), with: .color(.walnut))
        }
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        switch phase {
        case .began:
            let b = bell(at: p)
            last[id] = b ?? -1
            if let b { ring(b, Double(p.x) < x(b) ? 1 : -1) }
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
            .background(Backdrop(plank: 0.14))
            .accessibilityElement()
            .accessibilityLabel("딩동 종. 종을 쳐 보세요.")
    }
}
