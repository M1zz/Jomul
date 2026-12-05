import SwiftUI

/// 동물 피아노: 아래에 흰 건반 여덟 개(도레미파솔라시도). 여러 손가락으로 함께 누를 수 있고, 손가락을 밀면 주르륵 이어진다.
/// 건반마다 위에 앉은 동물이 소리에 맞춰 폴짝 뛴다. 둥근 단추를 누르면 소리가 피아노 → 종 → 동물 합창으로 바뀐다.
final class PianoPlay: ToyModel {
    private static let notes = [261.63, 293.66, 329.63, 349.23, 392.0, 440.0, 493.88, 523.25]
    private static let pals: [K] = [.chick, .frog, .bear, .penguin, .duck, .sheep, .squirrel, .owl]
    private static let caps: [UInt32] = [0xe8604a, 0xf28a3a, 0xf5c93a, 0x8fbf7a, 0x4fb8a0, 0x4fa3dc, 0x9a7fd0, 0xe8604a]
    private var clock = Clock(), sparks = Sparks()
    private var W = 0.0, H = 0.0
    private var u: Double { min(W, H) }
    private var mode = 0, btnT = 9.0
    private var hit = [Double](repeating: 9, count: 8)
    private var fingers: [Int: Int] = [:]
    // 건반 자리
    private var x0: Double { W * 0.03 }
    private var kw: Double { W * 0.94 / 8 }
    private var y0: Double { H * (W > H ? 0.5 : 0.56) }
    private var y1: Double { H * 0.95 }
    private var btn: (x: Double, y: Double, r: Double) { (u * 0.17, H * 0.2, max(30, u * 0.085)) }

    func tick(_ date: Date, _ size: CGSize) {
        W = size.width; H = size.height
        let dt = clock.step(date); sparks.tick(dt); btnT += dt
        for i in 0..<8 { hit[i] += dt }
    }

    private func play(_ i: Int) {
        let f = Self.notes[i]
        switch mode {
        case 1: S.bell(f * 2, 0.55)
        case 2: S.boing(f, 0.75)
        default: S.pluck(f, 0.75); S.glass(f * 2, 0.25)
        }
        hit[i] = 0; Haptic.buzz(4)
        sparks.add(5, x0 + kw * (Double(i) + 0.5), y0 - u * 0.2, vx: Double.random(in: -20...20), vy: -70, life: 1.0, size: 0.9)
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        let key = clamp(Int((p.x - x0) / kw), 0, 7)
        switch phase {
        case .began:
            let b = btn
            if hypot(p.x - b.x, p.y - b.y) < b.r * 1.3 { mode = (mode + 1) % 3; btnT = 0; S.pop(); play(7); return }
            fingers[id] = key; play(key)
        case .moved:
            guard let old = fingers[id], old != key else { return }
            fingers[id] = key; play(key)           // 밀면 주르륵
        case .ended: fingers[id] = nil
        }
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        let T = clock.T
        Backdrops.room(ctx, W, H, wall: [0xeaf3f8, 0xfbefd0, 0xe3f2e0][mode], floor: 0xe9d3ad, floorY: 0.9)
        // 몸통과 건반
        let top = y0 - u * 0.035
        ctx.volume(CGRect(x: 0, y: top, width: W, height: H - top)) { l in
            l.fill(Path(roundedRect: CGRect(x: x0 - 8, y: top, width: kw * 8 + 16, height: y1 - top + 10), cornerRadius: 14), with: .color(.walnut))
            l.fill(Path(roundedRect: CGRect(x: x0 - 8, y: top, width: kw * 8 + 16, height: u * 0.03), cornerRadius: 6), with: .color(.beech))
        }
        let held = Set(fingers.values)
        for i in 0..<8 {
            let down = held.contains(i) || hit[i] < 0.12, dy = down ? 5.0 : 0
            let r = CGRect(x: x0 + kw * Double(i) + 2, y: y0 + dy, width: kw - 4, height: y1 - y0 - 5)
            let cap = Color(hex: Self.caps[i])
            ctx.fill(Path(roundedRect: r.offsetBy(dx: 0, dy: 5 - dy), cornerRadius: 9), with: .color(Color(hex: 0xcbbfa6)))
            ctx.fill(Path(roundedRect: r, cornerRadius: 9), with: .color(.cream))
            if down { ctx.fill(Path(roundedRect: r, cornerRadius: 9), with: .color(cap.opacity(0.3))) }
            ctx.fill(ellipsePath(r.midX, r.maxY - kw * 0.42, kw * 0.24, kw * 0.24), with: .color(cap))
        }
        // 건반 위 동물
        let k = min(kw * 0.42, u * 0.075)
        for i in 0..<8 {
            let a = min(1, hit[i] / 0.38), up = sin(.pi * a) * k * (mode == 2 ? 1.1 : 0.7)
            let x = x0 + kw * (Double(i) + 0.5)
            ctx.thing(Self.pals[i], x, top - up + sin(T * 2 + Double(i)) * k * 0.03, k: k, t: T, a: a < 1 ? a : 0, sy: 1 + (a < 1 ? sin(.pi * a) * 0.08 : 0), shadow: false)
        }
        // 소리 바꾸는 단추
        let b = btn, s = 1 + 0.15 * sin(.pi * min(1, btnT / 0.3)) + 0.02 * sin(T * 2.2)
        var g = ctx; g.translateBy(x: b.x, y: b.y); g.scaleBy(x: s, y: s)
        g.volume(CGRect(x: -b.r, y: -b.r, width: b.r * 2, height: b.r * 2)) { l in
            let d = Pen(g: l, k: b.r)
            d.e(0, 0.08, 1, 1, Color(hex: 0xb58a58)); d.e(0, 0, 1, 1, .maple)
            switch mode {
            case 1: d.dome(0, 0.3, 0.5, 0.75, .mustard); d.r(-0.6, 0.24, 1.2, 0.16, 0.08, .mustard); d.e(0, 0.5, 0.13, 0.13, .coral)
            case 2: d.e(0, 0.05, 0.55, 0.55, .mustard); d.eyes(0, -0.08, 0.2, 0.07); d.p([(-0.12, 0.1), (0.12, 0.1), (0, 0.3)], Color(hex: 0xf28a3a))
            default:
                for j in 0..<3 { d.r(-0.6 + Double(j) * 0.41, -0.45, 0.38, 0.9, 0.06, .cream) }
                for j in 0..<2 { d.r(-0.33 + Double(j) * 0.41, -0.45, 0.25, 0.52, 0.04, .ink) }
            }
        }
        sparks.draw(ctx)
    }
}

extension Play {
    static let piano = Play(id: "piano", name: "동물 피아노", hint: "건반을 누르면 동물이 폴짝 뛰어요.", make: { PianoPlay() }) { g, t in
        let d = g.pen(50, 86, k: 10), n = Int(t * 2) % 4
        d.r(-3.6, -3.4, 7.2, 3.4, 0.4, .walnut)
        for i in 0..<4 { d.r(-3.3 + Double(i) * 1.65, -3.0 + (i == n ? 0.2 : 0), 1.5, 2.8, 0.25, .cream) }
        g.thing(.chick, 25.3 + Double(n) * 16.5, 52 - abs(sin(t * .pi * 2)) * 8, k: 11, t: t, shadow: false)
    }
}
