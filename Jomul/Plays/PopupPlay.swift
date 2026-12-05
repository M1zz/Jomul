import SwiftUI

/// 누르면 까꿍: 문 다섯 개짜리 상자. 문마다 밑에 다른 장치가 있다 — 누름 단추(톡), 미닫이(옆으로 밀기), 다이얼(빙 돌리기),
/// 똑딱이(위로 튕기기), 당김 손잡이(아래로 당기기). 장치를 움직이면 문이 젖혀지고 동물이 까꿍 나와 운다.
/// 문을 누르면 다시 닫힌다. 다섯이 모두 열리면 환호하고, 닫힌 뒤 장치와 동물 자리가 섞인다.
final class PopupPlay: ToyModel {
    private struct Finger { var col: Int; var start: CGPoint; var last: CGPoint; var travel = 0.0 }
    private static let pets: [K] = [.chick, .sheep, .frog, .duck, .owl]
    private static let tints: [Color] = [.coral, .sky, .sage, .plum, Color(hex: 0xf28a3a)]

    private var clock = Clock(), sparks = Sparks()
    private var W = 0.0, H = 0.0
    private var fingers: [Int: Finger] = [:]
    private var kind = [0, 1, 2, 3, 4]                       // 칸 → 장치(0 단추, 1 미닫이, 2 다이얼, 3 똑딱이, 4 당김)
    private var pet = [0, 1, 2, 3, 4]                        // 칸 → 동물
    private var open = [Bool](repeating: false, count: 5)
    private var lift = [Double](repeating: 0, count: 5)      // 문이 열린 정도
    private var val = [Double](repeating: 0, count: 5)       // 장치가 움직인 정도 0…1
    private var hint = [Double](repeating: 9, count: 5), bounce = [Double](repeating: 9, count: 5)
    private var doneT = -1.0

    private var cw: Double { W * 0.192 }
    private var hb: Double { min(H * 0.82, cw * 4.2) }
    private var top: Double { (H - hb) / 2 + H * 0.03 }
    private var y0: Double { top + hb * 0.15 }               // 문 위쪽
    private var dh: Double { min(cw * 1.05, hb * 0.37) }
    private var dw: Double { cw * 0.84 }
    private var cy: Double { top + hb * 0.76 }               // 장치 가운데
    private var cr: Double { min(cw * 0.36, hb * 0.15) }
    private func colX(_ c: Int) -> Double { W * (0.02 + 0.192 * (Double(c) + 0.5)) }

    func tick(_ date: Date, _ size: CGSize) {
        W = size.width; H = size.height
        let dt = clock.step(date); sparks.tick(dt)
        for c in 0..<5 {
            hint[c] += dt; bounce[c] += dt
            lift[c] += ((open[c] ? 1 : 0) - lift[c]) * min(1, dt * 10)
            if !fingers.values.contains(where: { $0.col == c }) {      // 손을 떼면: 열렸으면 끝까지, 아니면 제자리로(당김 손잡이는 늘 되돌아간다)
                val[c] += ((open[c] && kind[c] != 4 ? 1 : 0) - val[c]) * min(1, dt * 10)
            }
        }
        if doneT >= 0 {
            doneT += dt
            if doneT > 2.8 {
                doneT = -1; open = [Bool](repeating: false, count: 5)
                S.thock(); kind.shuffle(); pet.shuffle(); val = [Double](repeating: 0, count: 5)
            }
        }
    }

    private func voice(_ a: Int) {
        func twice(_ gap: Double, _ f: @escaping (Int) -> Void) { f(0); DispatchQueue.main.asyncAfter(deadline: .now() + gap) { f(1) } }
        switch a {
        case 0: twice(0.14) { S.glass($0 == 0 ? 1568 : 1760, 0.5) }           // 삐약
        case 1: S.animal(1)                                                   // 메에
        case 2: twice(0.2) { _ in S.boing(PENTA[0] * 0.5, 0.7) }              // 개굴
        case 3: twice(0.16) { _ in S.boing(PENTA[4], 0.55) }                  // 꽥
        default: twice(0.3) { S.drop($0 == 0 ? PENTA[2] : PENTA[0], 0.8) }    // 부엉
        }
    }

    private func activate(_ c: Int) {
        guard !open[c] else { return }
        open[c] = true; bounce[c] = 0
        S.pop(); Haptic.buzz(8)
        let a = pet[c]
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { [weak self] in self?.voice(a) }
        sparks.burst(colX(c), y0 + dh * 0.4, n: 8, speed: 170, colors: [Self.tints[c], .mustard, .white])
        World.shared.add(1)
        if open.allSatisfy({ $0 }), doneT < 0 { doneT = 0; Cheer.win(&sparks, W / 2, y0) }
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        Backdrops.room(ctx, W, H, wall: 0xe8f1ea, floor: 0xe9d3ad, floorY: 0.8)
        let box = CGRect(x: W * 0.02 - 6, y: top, width: W * 0.96 + 12, height: hb)
        ctx.volume(box) { l in
            l.fill(Path(roundedRect: box, cornerRadius: cw * 0.16), with: .color(.mustard))
            l.fill(Path(roundedRect: CGRect(x: box.minX, y: y0 + dh + hb * 0.06, width: box.width, height: 4), cornerRadius: 2), with: .color(.black.opacity(0.1)))
        }
        for c in 0..<5 { drawDoor(ctx, c); drawControl(ctx, c) }
        sparks.draw(ctx)
    }

    private func drawDoor(_ ctx: GraphicsContext, _ c: Int) {
        let x = colX(c), hole = CGRect(x: x - dw / 2, y: y0, width: dw, height: dh), rad = dw * 0.1
        ctx.fill(Path(roundedRect: hole, cornerRadius: rad), with: .color(Color(hex: 0x2f3b55)))
        if lift[c] > 0.03 {                                   // 구멍 속에서 솟아오르는 동물
            var g = ctx
            g.clip(to: Path(roundedRect: hole, cornerRadius: rad))
            let k = min(dw, dh) * (pet[c] == 0 ? 0.5 : 0.34)
            let hop = (bounce[c] < 0.5 ? abs(sin(bounce[c] / 0.5 * .pi * 2)) * (0.5 - bounce[c]) : 0) + (doneT >= 0 ? abs(sin(doneT * 8 + Double(c))) * 0.12 : 0)
            g.thing(Self.pets[pet[c]], x, hole.maxY - dh * 0.05 + (1 - lift[c]) * dh - hop * k * 1.6, k: k, t: clock.T, a: bounce[c] < 0.6 ? bounce[c] / 0.6 : 0, shadow: false)
        }
        // 문짝: 위쪽 경첩으로 젖혀진다(다 열리면 뒷면이 위로 접혀 보인다)
        let h = dh * cos(lift[c] * .pi * 0.6), tint = Self.tints[c]
        let panel = h >= 0 ? CGRect(x: hole.minX, y: y0, width: dw, height: max(1, h)) : CGRect(x: hole.minX, y: y0 + h, width: dw, height: -h)
        ctx.volume(panel) { l in
            l.fill(Path(roundedRect: panel, cornerRadius: min(rad, panel.height / 2)), with: .color(h >= 0 ? tint : Color.walnut.opacity(0.75)))
            if h > dh * 0.5 {
                let d = Pen(g: l, k: dw * 0.16)
                var s = d; s.g.translateBy(x: x, y: y0 + h * 0.5)
                s.star(0, 0, 1 + 0.06 * sin(clock.T * 2 + Double(c)), .cream)
                s.e(0, h * 0.36 / s.k, 0.28, 0.28, .white.opacity(0.7))
            }
        }
    }

    private func drawControl(_ ctx: GraphicsContext, _ c: Int) {
        let x = colX(c), r = cr, tint = Self.tints[c], held = fingers.values.contains { $0.col == c }
        let nudge = hint[c] < 0.6 ? sin(hint[c] / 0.6 * .pi * 2) * 0.22 * (1 - hint[c] / 0.6) : 0   // "이렇게 해 봐" 하고 살짝 움직여 보인다
        let v = clamp(val[c] + abs(nudge), 0, 1)
        var g = ctx; g.translateBy(x: x, y: cy)
        g.volume(CGRect(x: -r, y: -r, width: r * 2, height: r * 2)) { l in
            let cream = GraphicsContext.Shading.color(.cream), ink = GraphicsContext.Shading.color(Color.ink.opacity(0.25))
            switch kind[c] {
            case 0:     // 누름 단추
                let down = held || open[c] ? 0.02 : 0.16 - abs(nudge) * 0.5
                l.fill(ellipsePath(0, r * 0.1, r * 0.95, r * 0.95), with: cream)
                l.fill(ellipsePath(0, r * 0.1, r * 0.74, r * 0.74), with: .color(Color(hex: 0xb8433b)))
                l.fill(ellipsePath(0, r * (0.1 - down), r * 0.74, r * 0.74), with: .color(.coral))
                l.fill(ellipsePath(-r * 0.22, r * (-0.12 - down), r * 0.2, r * 0.12, -0.5), with: .color(.white.opacity(0.5)))
            case 1:     // 미닫이
                let half = cw * 0.36
                l.fill(Path(roundedRect: CGRect(x: -half, y: -r * 0.22, width: half * 2, height: r * 0.44), cornerRadius: r * 0.22), with: cream)
                l.fill(Path(roundedRect: CGRect(x: -half + r * 0.1, y: -r * 0.07, width: half * 2 - r * 0.2, height: r * 0.14), cornerRadius: r * 0.07), with: ink)
                let kx = -half + r * 0.4 + v * (half * 2 - r * 0.8)
                l.fill(ellipsePath(kx, 0, r * 0.5, r * 0.5), with: .color(tint))
                l.fill(ellipsePath(kx, 0, r * 0.2, r * 0.2), with: cream)
            case 2:     // 다이얼
                l.fill(ellipsePath(0, 0, r * 0.95, r * 0.95), with: cream)
                for j in 0..<8 { let a = Double(j) / 8 * TAU; l.fill(ellipsePath(cos(a) * r * 0.82, sin(a) * r * 0.82, r * 0.05, r * 0.05), with: ink) }
                var d = l; d.rotate(by: .radians(v * 2.6 - 1.3))
                d.fill(ellipsePath(0, 0, r * 0.66, r * 0.66), with: .color(tint))
                d.fill(Path(roundedRect: CGRect(x: -r * 0.09, y: -r * 0.62, width: r * 0.18, height: r * 0.5), cornerRadius: r * 0.09), with: cream)
            case 3:     // 똑딱이
                l.fill(Path(roundedRect: CGRect(x: -r * 0.55, y: -r * 0.95, width: r * 1.1, height: r * 1.9), cornerRadius: r * 0.3), with: cream)
                l.fill(Path(roundedRect: CGRect(x: -r * 0.2, y: -r * 0.6, width: r * 0.4, height: r * 1.2), cornerRadius: r * 0.2), with: ink)
                let ky = r * 0.42 - v * r * 0.84
                l.fill(Path(roundedRect: CGRect(x: -r * 0.42, y: ky - r * 0.3, width: r * 0.84, height: r * 0.6), cornerRadius: r * 0.2), with: .color(tint))
            default:    // 당김 손잡이
                let ky = -r * 0.35 + v * r * 1.0
                l.fill(Path(roundedRect: CGRect(x: -r * 0.5, y: -r * 0.95, width: r, height: r * 0.3), cornerRadius: r * 0.15), with: cream)
                l.stroke(Path { $0.move(to: CGPoint(x: 0, y: -r * 0.8)); $0.addLine(to: CGPoint(x: 0, y: ky)) }, with: .color(.walnut), style: StrokeStyle(lineWidth: r * 0.1, lineCap: .round))
                l.fill(ellipsePath(0, ky + r * 0.2, r * 0.42, r * 0.42), with: .color(tint))
                l.fill(ellipsePath(0, ky + r * 0.2, r * 0.16, r * 0.16), with: cream)
            }
        }
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        guard W > 0 else { return }
        switch phase {
        case .began:
            let c = Int(((p.x / W - 0.02) / 0.192).rounded(.down))
            guard (0..<5).contains(c), p.y > top, p.y < top + hb else {
                S.tick(0); sparks.add(0, p.x, p.y, vy: -120, life: 0.6, size: 0.7); return
            }
            if p.y < y0 + dh + hb * 0.06 {                   // 문
                if open[c] { open[c] = false; S.thock(); Haptic.buzz(6) }
                else { S.knock(.wood, 0.45); Haptic.buzz(4); hint[c] = 0 }     // 닫힌 문은 똑똑, 밑의 장치가 "여기야" 한다
                return
            }
            fingers[id] = Finger(col: c, start: p, last: p)
            S.tick(kind[c] + 1); Haptic.buzz(4)
            if open[c] { bounce[c] = 0; voice(pet[c]) }      // 이미 나와 있으면 한 번 더 폴짝 운다
            else if kind[c] == 0 { val[c] = 1; activate(c) }
        case .moved:
            guard var f = fingers[id] else { return }
            let c = f.col, x = colX(c), before = Int(val[c] * 6)
            f.travel += hypot(p.x - f.last.x, p.y - f.last.y)
            if !open[c] {
                switch kind[c] {
                case 1: val[c] = clamp(val[c] + (p.x - f.last.x) / (cw * 0.5), 0, 1)
                case 2:
                    if hypot(p.x - x, p.y - cy) > 10, hypot(f.last.x - x, f.last.y - cy) > 10 {
                        var da = atan2(p.y - cy, p.x - x) - atan2(f.last.y - cy, f.last.x - x)
                        if da > .pi { da -= TAU } else if da < -.pi { da += TAU }
                        val[c] = clamp(val[c] + abs(da) / 2.2, 0, 1)
                    }
                case 3: val[c] = clamp((f.start.y - p.y) / (cr * 0.8), 0, 1)
                case 4: val[c] = clamp((p.y - f.start.y) / (cr * 1.2), 0, 1)
                default: break
                }
                if Int(val[c] * 6) != before { S.tick(Int(val[c] * 6)) }
                if kind[c] != 0, val[c] >= (kind[c] == 1 ? 0.85 : 1) { activate(c) }
            }
            f.last = p; fingers[id] = f
        case .ended:
            guard let f = fingers.removeValue(forKey: id) else { return }
            if !open[f.col], f.travel < 8 { hint[f.col] = 0 }                 // 톡 치기만 했으면 어떻게 움직이는지 보여 준다
        }
    }
}

extension Play {
    static let popup = Play(id: "popup", name: "누르면 까꿍", hint: "누르고 밀고 돌리면 문이 열려요.", make: { PopupPlay() }) { g, t in
        g.fill(Path(roundedRect: CGRect(x: 18, y: 44, width: 64, height: 42), cornerRadius: 7), with: .color(.mustard))
        g.fill(Path(roundedRect: CGRect(x: 26, y: 50, width: 22, height: 20), cornerRadius: 3), with: .color(.ink))
        g.fill(Path(roundedRect: CGRect(x: 54, y: 50, width: 22, height: 20), cornerRadius: 3), with: .color(.sky))
        g.thing(.chick, 37, 69 - abs(sin(t * 2.5)) * 5, k: 11, t: t, shadow: false)
        g.fill(ellipsePath(37, 79, 4, 4), with: .color(.coral)); g.fill(ellipsePath(65, 79, 4, 4), with: .color(.cream))
    }
}
