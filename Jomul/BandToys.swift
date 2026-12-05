import SwiftUI

/// 띠링 기타 — 줄을 튕기거나 손가락으로 죽 훑는다. 굵은 줄일수록 낮고 느리게 떤다.
final class GuitarModel: ObservableObject, ToyModel {
    private let notes = [130.81, 164.81, 196.0, 220.0, 261.63, 329.63]   // 도 미 솔 라 도 미: 아무렇게나 훑어도 어울린다
    private var amp = [Double](repeating: 0, count: 6)
    private var hitAt = [Double](repeating: 0, count: 6)
    private var prev: [Int: CGPoint] = [:]
    private var W = 0.0, H = 0.0, tall = false
    private var now = 0.0

    // 세로로 들면 그림 전체를 90도 돌려서 줄이 길게 놓이게 한다
    private var w: Double { tall ? H : W }
    private var h: Double { tall ? W : H }
    private var gap: Double { clamp(h * 0.095, 26, 64) }
    private func stringY(_ i: Int) -> Double { h / 2 + (Double(i) - 2.5) * gap }
    private var bridgeX: Double { w * 0.88 }
    private func local(_ p: CGPoint) -> CGPoint { tall ? CGPoint(x: p.y, y: W - p.x) : p }

    func tick(_ date: Date, _ size: CGSize) {
        W = Double(size.width); H = Double(size.height); tall = H > W
        now = CACurrentMediaTime()
    }

    private func pluck(_ i: Int, _ v: Double) {
        guard now - hitAt[i] > 0.04 else { return }
        amp[i] = clamp(v, 0.25, 1); hitAt[i] = now
        S.pluck(notes[i], clamp(v, 0.25, 1))
        Haptic.buzz(i < 2 ? 8 : 4)
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        var g = ctx
        if tall { g.translateBy(x: W, y: 0); g.rotate(by: .degrees(90)) }
        let mid = h / 2, R = min(h * 0.46, w * 0.3), cx = w * 0.66
        // 목
        let neckH = gap * 6.2
        g.fill(Path(CGRect(x: -BLEED, y: mid - neckH / 2, width: cx + BLEED, height: neckH)), with: .color(.walnut))
        var fx = w * 0.07
        var step = w * 0.085
        while fx < cx - R * 0.7 { g.fill(Path(CGRect(x: fx, y: mid - neckH / 2, width: 4, height: neckH)), with: .color(Color(hex: 0xddc59c))); fx += step; step *= 0.93 }
        // 몸통
        g.fill(ellipsePath(cx - R * 0.75, mid, R * 0.72, R * 0.78), with: .color(Color(hex: 0xcfa878)))
        g.fill(ellipsePath(cx + R * 0.12, mid, R, R), with: .color(Color(hex: 0xcfa878)))
        g.fill(ellipsePath(cx - R * 0.75, mid, R * 0.66, R * 0.72), with: .color(.beech))
        g.fill(ellipsePath(cx + R * 0.12, mid, R * 0.94, R * 0.94), with: .color(.beech))
        g.stroke(ellipsePath(cx - R * 0.18, mid, R * 0.42, R * 0.42), with: .color(.coral), lineWidth: 5)
        g.fill(ellipsePath(cx - R * 0.18, mid, R * 0.36, R * 0.36), with: .color(Color(hex: 0x4a3120)))
        g.fill(Path(roundedRect: CGRect(x: bridgeX - 7, y: mid - neckH / 2 - 6, width: 14, height: neckH + 12), cornerRadius: 6), with: .color(.walnut))
        // 줄: 튕긴 세기만큼 떨다가 잦아든다
        for i in 0..<6 {
            let age = now - hitAt[i], a = amp[i] * exp(-age * 3.2) * gap * 0.32
            let wob = a * sin(age * (60 - Double(i) * 6))
            let y = stringY(i)
            var p = Path()
            p.move(to: CGPoint(x: -BLEED, y: y))
            p.addQuadCurve(to: CGPoint(x: bridgeX, y: y), control: CGPoint(x: bridgeX * 0.5, y: y + wob * 2))
            let thick = 4.2 - Double(i) * 0.5
            g.stroke(p, with: .color(.black.opacity(0.2)), style: StrokeStyle(lineWidth: thick, lineCap: .round))
            g.stroke(p.applying(CGAffineTransform(translationX: 0, y: -1.5)), with: .color(i < 3 ? Color(hex: 0xd9b46a) : Color(hex: 0xf6eedc)),
                     style: StrokeStyle(lineWidth: thick, lineCap: .round))
        }
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        let q = local(p)
        switch phase {
        case .began:
            prev[id] = q
            let i = Int(((q.y - h / 2) / gap + 2.5).rounded())
            if i >= 0, i < 6, abs(q.y - stringY(i)) < gap * 0.48 { pluck(i, 0.8) }
        case .moved:
            guard let last = prev[id] else { return }
            prev[id] = q
            for i in 0..<6 where (last.y - stringY(i)) * (q.y - stringY(i)) < 0 { pluck(i, abs(q.y - last.y) / 22 + 0.3) }
        case .ended:
            prev[id] = nil
        }
    }
}

struct GuitarToy: View {
    let model: GuitarModel
    var body: some View {
        ToyCanvas(model: model)
            .background(Color.linen.grain(Tex.speckle, opacity: 0.3))
            .accessibilityElement()
            .accessibilityLabel("띠링 기타. 줄을 튕겨 보세요.")
    }
}

/// 둥둥 북 — 큰 북은 낮게, 작은 북은 높게 운다. 가운데와 가장자리 소리도 다르다.
final class DrumModel: ObservableObject, ToyModel {
    private struct Pad { let kind: Int; var x = 0.0, y = 0.0, r = 0.0, kick = 0.0, hx = 0.0, hy = 0.0, age = 9.0 }
    private var pads = [Pad(kind: 0), Pad(kind: 1), Pad(kind: 2)]   // 큰 북, 작은 북, 심벌
    private var W = 0.0, H = 0.0
    private var lastDate: Date?

    func tick(_ date: Date, _ size: CGSize) {
        let w = Double(size.width), h = Double(size.height)
        if w != W || h != H {
            W = w; H = h
            let u = min(W, H), wide = W > H
            let f: [(Double, Double, Double)] = wide ? [(0.3, 0.54, 0.38), (0.62, 0.64, 0.25), (0.84, 0.36, 0.22)] : [(0.5, 0.67, 0.36), (0.27, 0.3, 0.21), (0.74, 0.3, 0.2)]
            for i in 0..<3 { pads[i].x = W * f[i].0; pads[i].y = H * f[i].1; pads[i].r = u * f[i].2 }
        }
        let dt = min(lastDate.map { date.timeIntervalSince($0) } ?? 1 / 60, 1 / 30)
        lastDate = date
        for i in 0..<3 { pads[i].kick *= pow(0.004, dt); pads[i].age += dt }
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        for p in pads {
            ctx.fill(ellipsePath(p.x + 4, p.y + p.r * 0.1 + 6, p.r, p.r), with: .color(Color(hex: 0x4a2d12, opacity: 0.22)))
            if p.kind == 2 {
                var g = ctx
                g.translateBy(x: p.x, y: p.y)
                g.rotate(by: .radians(sin(p.age * 26) * p.kick * 0.1))
                g.scaleBy(x: 1, y: 1 - p.kick * 0.1 * abs(sin(p.age * 26)))
                g.fill(ellipsePath(0, 0, p.r, p.r), with: .radialGradient(Gradient(colors: [Color(hex: 0xfff0b8), Color(hex: 0xe0b548), Color(hex: 0xa87a1e)]),
                                                                           center: CGPoint(x: -p.r * 0.3, y: -p.r * 0.35), startRadius: p.r * 0.05, endRadius: p.r * 1.4))
                for k in [0.82, 0.64, 0.46] { g.stroke(ellipsePath(0, 0, p.r * k, p.r * k), with: .color(Color(hex: 0x8a6420, opacity: 0.35)), lineWidth: 1.5) }
                g.fill(ellipsePath(0, 0, p.r * 0.2, p.r * 0.2), with: .color(Color(hex: 0xc8962d)))
                g.fill(ellipsePath(0, 0, p.r * 0.06, p.r * 0.06), with: .color(.walnut))
                continue
            }
            let shell: Color = p.kind == 0 ? .coral : .sky
            ctx.fill(ellipsePath(p.x, p.y, p.r, p.r), with: .color(.walnut))
            ctx.fill(ellipsePath(p.x, p.y, p.r * 0.95, p.r * 0.95), with: .color(shell))
            for k in 0..<8 {
                let a = Double(k) * .pi / 4 + 0.3
                ctx.fill(ellipsePath(p.x + cos(a) * p.r * 0.9, p.y + sin(a) * p.r * 0.9, p.r * 0.035, p.r * 0.035), with: .color(Color(hex: 0xfff3c4)))
            }
            let sr = p.r * 0.84 * (1 - p.kick * 0.035), skin = ellipsePath(p.x, p.y, sr, sr)
            ctx.fill(skin, with: .radialGradient(Gradient(colors: [Color(hex: 0xfdf8ea), Color(hex: 0xefe2c4)]),
                                                 center: CGPoint(x: p.x - sr * 0.2, y: p.y - sr * 0.25), startRadius: 0, endRadius: sr * 1.2))
            // 친 자리에서 가죽이 떨리며 퍼지는 물결
            if p.age < 0.7 {
                var c = ctx
                c.clip(to: skin)
                for k in 0..<3 {
                    let rad = (p.age - Double(k) * 0.07) * p.r * 2.4
                    if rad > 0 { c.stroke(ellipsePath(p.hx, p.hy, rad, rad), with: .color(Color(hex: 0x6e4a2e, opacity: 0.3 * (1 - p.age / 0.7))), lineWidth: 2.5) }
                }
            }
        }
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        guard phase == .began else { return }
        let x = Double(p.x), y = Double(p.y)
        for i in pads.indices {
            let q = hypot(x - pads[i].x, y - pads[i].y) / pads[i].r
            guard q <= 1 else { continue }
            pads[i].kick = 1; pads[i].age = 0; pads[i].hx = x; pads[i].hy = y
            switch pads[i].kind {
            case 2: S.cymbal(0.9); Haptic.buzz(6)
            default:
                if q > 0.86 { S.click(true); Haptic.buzz(4) }                       // 테두리: 딱
                else { S.drum((pads[i].kind == 0 ? 82 : 165) * (1 + q * 0.45), 1); Haptic.buzz(pads[i].kind == 0 ? 12 : 8) }
            }
            return
        }
    }
}

struct DrumToy: View {
    let model: DrumModel
    var body: some View {
        ToyCanvas(model: model)
            .background(Backdrop(plank: 0.3))
            .accessibilityElement()
            .accessibilityLabel("둥둥 북. 북과 심벌을 두드려 보세요.")
    }
}
