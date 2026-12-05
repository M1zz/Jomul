import SwiftUI

/// 공구 놀이: 작업대에서 새집을 차례차례 짓는다. 공구마다 진짜 손놀림이 다르다.
/// 톱(금을 따라 이리저리 끌면 톱밥이 날리고 금이 깊어진다) → 드라이버(나사 둘레로 손가락을 빙빙 돌리면 나사가 돌며 박힌다)
/// → 스패너(똑같이 돌리되 따각따각 걸리는 톱니) → 드릴(꾹 누르고 있으면 날이 돌며 구멍이 뚫린다) → 붓(물감 통을 고르고 문질러 칠한다).
/// 다 지으면 새가 이사 온다. 다음 판은 장난감 자동차(친구가 타고 달려간다), 그다음은 걸상(친구가 올라앉는다).
final class ToolsPlay: ToyModel {
    private static let paints: [UInt32] = [0xe8604a, 0xf5c93a, 0x4fa3dc, 0x4fb8a0]
    private static let screws: [[(Double, Double)]] = [[(-0.55, -0.22), (0.55, -0.22)], [(-0.88, -0.62), (0.88, -0.62)], [(-0.7, -1.36), (0.7, -1.36)]]
    private static let nuts: [[(Double, Double)]] = [[(0, -1.74)], [(-0.65, -0.3), (0.65, -0.3)], [(-0.82, -0.56), (0.82, -0.56)]]
    private static let holes: [(x: Double, y: Double, r: Double)] = [(0, -0.9, 0.3), (0, -1.2, 0.25), (0, -0.56, 0.1)]
    private static let gx = 14, gy = 14

    private var clock = Clock(), sparks = Sparks()
    private var W = 0.0, H = 0.0
    private var proj = 0, step = 0, target = 0, prog = 0.0, gap = -1.0, enter = 1.0, leave = -1.0, endT = -1.0
    private var built = N2.Spring(), sawOff = 0.0, sawLast: Double?, sawId: Int?, grain = 0.0, offcut = -1.0
    private var turn = N2.Turn(), turnId: Int?, handA = -0.6, spinA = [0.0, 0.0], ratchet = 0.0, clickAcc = 0.0, backAcc = 0.0
    private var drillId: Int?, drillSpin = 0.0, holeR = 0.0
    private var paint: [Int] = [], inside: [Bool] = [], color = 0, brush = CGPoint.zero, brushV = 0.0, brushId: Int?, fillT = -1.0
    private var pose: [(x: Double, y: Double, a: Double)] = [], poseS = [0.92, 0.92, 0.92, 0.92, 0.92], rackWig = [9.0, 9, 9, 9, 9], potWig = [9.0, 9, 9, 9]
    private var hop = N2.Spring(), joy = 9.0, eye: CGPoint?, friend = Int.random(in: 0..<N2.kinds), carX = 0.0

    private var wide: Bool { W > H * 1.15 }
    private var pad: Bool { N2.pad(W, H) }
    private var k: Double { wide ? min(H * 0.27, W * 0.13, 190) : min(W * 0.24, H * 0.165, 190) }
    private var by: Double { wide ? H * 0.84 : (pad ? H * 0.66 : H * 0.7) }
    private var px: Double { W / 2 + (max(0, leave) * max(0, leave) - enter * enter) * (W * 0.5 + k * 2) }
    private var tk: Double { wide ? clamp(H * 0.085, 26, 44) : clamp(W * 0.105, 34, 58) }
    private func rack(_ i: Int) -> CGPoint {
        if wide { let c = i % 3, r = i / 3, x0 = max(40, W * 0.04) + tk * 0.9; return CGPoint(x: x0 + Double(c) * tk * 1.7 + (r == 1 ? tk * 0.85 : 0), y: H * 0.3 + Double(r) * tk * 3.0) }
        return CGPoint(x: W / 2 + (Double(i) - 2) * min(W * 0.18, tk * 2.1), y: H * 0.115 + tk * 1.75)
    }
    private func pot(_ i: Int) -> (p: CGPoint, r: Double) {
        if wide { let r = clamp(H * 0.062, 22, 40); return (CGPoint(x: W - max(30, W * 0.03) - r - Double(3 - i) * r * 2.25, y: by - r * 0.9), r) }
        let r = clamp(W * 0.078, 28, 46)
        return (CGPoint(x: W / 2 + (Double(i) - 1.5) * min(W * 0.22, r * 3.0), y: by + (H - by) * 0.56), r)
    }
    private var buddyPt: CGPoint { CGPoint(x: wide ? min(W / 2 + k * 1.62, pot(0).p.x - pot(0).r * 1.2 - clamp(k * 0.2, 18, 34) * 1.3) : W / 2 + k * 1.56, y: by) }   // 가로에서는 물감 통을 가리지 않게
    private func at(_ q: (Double, Double)) -> CGPoint { CGPoint(x: px + q.0 * k, y: by + q.1 * k) }
    private var spots: [(Double, Double)] { step == 1 ? Self.screws[proj] : (step == 2 ? Self.nuts[proj] : [(Self.holes[proj].x, Self.holes[proj].y)]) }

    /// 칠할 수 있는 몸(단위 k)
    private func shape(_ k: Double) -> Path {
        func poly(_ pts: [(Double, Double)]) -> Path { var q = Path(); q.addLines(pts.map { CGPoint(x: $0.0 * k, y: $0.1 * k) }); q.closeSubpath(); return q }
        var p = Path()
        switch proj {
        case 0: p.addRoundedRect(in: CGRect(x: -0.75 * k, y: -1.45 * k, width: 1.5 * k, height: 1.45 * k), cornerSize: CGSize(width: 0.06 * k, height: 0.06 * k)); p.addPath(poly([(-1.02, -1.38), (0, -2.2), (1.02, -1.38)]))
        case 1: p.addRoundedRect(in: CGRect(x: -1.1 * k, y: -0.98 * k, width: 2.2 * k, height: 0.66 * k), cornerSize: CGSize(width: 0.22 * k, height: 0.22 * k)); p.addRoundedRect(in: CGRect(x: -0.55 * k, y: -1.55 * k, width: 1.05 * k, height: 0.75 * k), cornerSize: CGSize(width: 0.26 * k, height: 0.26 * k))
        default:
            p.addRoundedRect(in: CGRect(x: -1.02 * k, y: -1.52 * k, width: 2.04 * k, height: 0.32 * k), cornerSize: CGSize(width: 0.1 * k, height: 0.1 * k))
            for s in [-1.0, 1.0] { p.addPath(poly([(s * 0.62, -1.22), (s * 0.86, -1.22), (s * 1.0, 0), (s * 0.76, 0)])) }
            p.addRect(CGRect(x: -0.82 * k, y: -0.68 * k, width: 1.64 * k, height: 0.24 * k))
        }
        return p
    }

    private func reset() {
        step = 0; target = 0; prog = 0; gap = -1; endT = -1; leave = -1; enter = 1; offcut = -1; sawOff = 0; holeR = 0; spinA = [0, 0]; ratchet = 0; fillT = -1; carX = 0
        built = N2.Spring(); friend = Int.random(in: 0..<N2.kinds)
        let s = shape(1)
        inside = (0..<Self.gx * Self.gy).map { s.contains(cell($0, 1)) }
        paint = Array(repeating: -1, count: inside.count)
    }
    private func cell(_ i: Int, _ k: Double) -> CGPoint { CGPoint(x: (-1.2 + (Double(i % Self.gx) + 0.5) * 2.4 / Double(Self.gx)) * k, y: (-2.3 + (Double(i / Self.gx) + 0.5) * 2.35 / Double(Self.gy)) * k) }
    private func nextStep() {
        step += 1; target = 0; prog = 0; ratchet = 0; turnId = nil; drillId = nil; sawId = nil
        if step == 1 { built.x = 0.55; built.to = 1; built.v = 5 }
        if step == 5 { endT = 0; Cheer.win(&sparks, W / 2, by - k * 1.3) } else { for (j, n) in [3, 5, 7].enumerated() { DispatchQueue.main.asyncAfter(deadline: .now() + Double(j) * 0.09) { S.glass(PENTA[n], 0.4) } } }
        joy = 0; hop.v = -8
    }
    private func hit(_ i: Int) {                                         // 나사·너트·구멍 하나를 마쳤다
        let c = at(spots[i]); Cheer.good(i + step); sparks.burst(c.x, c.y, n: 8, speed: 150)
        target += 1; prog = 0; ratchet = 0
        if target >= spots.count { gap = 0.7 }
    }

    func tick(_ date: Date, _ size: CGSize) {
        W = size.width; H = size.height
        if inside.isEmpty {
            reset()
            if N2.demo > 0, N2.demo < 90 {                              // (확인용) 십의 자리 = 만들 것, 일의 자리 = 단계
                proj = (N2.demo / 10) % 3; reset(); enter = 0; step = N2.demo % 10; built.x = 1; built.to = 1
                if step == 0 { sawOff = 0.3; prog = 0.55 }
                if step == 1 { target = 1; prog = 0.4; turnId = -1 }
                if step == 2 { prog = 0.5; ratchet = 1; handA = 0.5 }
                if step == 3 { prog = 0.6; drillId = -1 }
                if step >= 4 { holeR = 1; for i in paint.indices where inside[i] && (step == 5 || i % Self.gx < 8) { paint[i] = step == 5 ? (i / Self.gx < 6 ? 0 : 2) : 1 } }
                if step == 4 { brush = CGPoint(x: W / 2 + k * 0.2, y: by - k * 0.8); brushId = -1 }
                if step == 5 { endT = 2.8 }
            }
            pose = (0..<5).map { (rack($0).x, rack($0).y, 0) }
        }
        let dt = clock.step(date), T = clock.T; sparks.tick(dt)
        joy += dt; grain += dt; hop.step(dt, k: 240, d: 10); built.step(dt, k: 200, d: 11)
        for i in 0..<5 { rackWig[i] += dt }; for i in 0..<4 { potWig[i] += dt }
        if enter > 0 { enter = max(0, enter - dt * 1.6); if enter == 0 { S.knock(.wood, 0.7); Haptic.buzz(6) } }
        if leave >= 0 { leave += dt * 1.3; if leave >= 1 { proj = (proj + 1) % 3; reset() } }
        if offcut >= 0 { offcut += dt }
        if gap > 0 { gap -= dt; if gap <= 0 { nextStep() } }
        if step == 3, drillId != nil, gap < 0 {                         // 드릴: 누르고 있는 동안 파고든다
            drillSpin += dt * 34; prog += dt / 1.5; holeR = prog
            if grain > 0.075 { grain = 0; S.drum(64 + Double.random(in: 0...10), 0.13); S.crunch(0.1); Haptic.buzz(4)
                let c = at(spots[0]); sparks.add(4, c.x, c.y, vx: Double.random(in: -120...120), vy: Double.random(in: -200 ... -60), life: 0.7, c: Color(hex: 0xe9c993), size: 0.7) }
            if prog >= 1 { holeR = 1; drillId = nil; hit(0) }
        }
        if fillT >= 0 {                                                 // 남은 틈으로 물감이 번진다
            fillT += dt
            for i in paint.indices where inside[i] && paint[i] < 0 && Double(i % 7) * 0.06 < fillT { paint[i] = color }
            if fillT > 0.5 { fillT = -1; gap = 0.5 }
        }
        if endT >= 0 {
            endT += dt
            if proj == 1, endT > 1.8 { carX += (endT - 1.8) * 900 * dt; if Int(endT * 9) != Int((endT - dt) * 9) { S.drum(58, 0.12) } }
            if endT > (proj == 1 ? 3.6 : 5.2), leave < 0, N2.demo == 0 { leave = 0; S.squish(0.5) }
        }
        // 공구는 쓰일 때 벽에서 내려와 일감에 붙고, 끝나면 돌아간다
        for i in 0..<5 {
            var ts = 0.92
            var t = (x: rack(i).x, y: rack(i).y, a: sin(T * 1.4 + Double(i)) * 0.03 + N2.wob(rackWig[i], 0.6, 20) * 0.3)
            if i == step, gap < 0, enter == 0, leave < 0, fillT < 0 {
                ts = max(1.05, k / tk * 0.42)
                switch i {
                case 0: t = (px + (0.45 + sawOff) * k, by - (0.42 - prog * 0.4) * k, .pi / 2)
                case 1, 2: let c = at(spots[min(target, spots.count - 1)]), up = i == 1 ? (1 - prog) * 0.24 * k : 0; t = (c.x, c.y - up, handA + .pi / 2)
                case 3: let c = at(spots[0]), j = drillId != nil ? sin(T * 60) * 1.5 : 0; t = (c.x + k * 0.04 + j, c.y - k * 0.04 * (1 - prog), 2.2)
                default: t = brushId != nil ? (brush.x, brush.y - 8, 0.5 + clamp(brushV * 0.004, -0.5, 0.5)) : (px + k * 1.2, by - k * 1.5 + sin(T * 2) * 4, 0.5)
                }
            }
            var da = t.a - pose[i].a; while da > .pi { da -= TAU }; while da < -.pi { da += TAU }
            let q = min(1, dt * (i == 4 && brushId != nil ? 30 : 11))
            poseS[i] += (ts - poseS[i]) * min(1, dt * 9)
            pose[i] = (pose[i].x + (t.x - pose[i].x) * q, pose[i].y + (t.y - pose[i].y) * q, pose[i].a + da * q)
        }
        brushV *= max(0, 1 - dt * 6)
    }

    // MARK: 그림

    private func tool(_ ctx: GraphicsContext, _ i: Int, _ p: (x: Double, y: Double, a: Double), _ tk: Double, spin: Double = 0) {
        var g = ctx; g.translateBy(x: p.x, y: p.y); g.rotate(by: .radians(p.a))
        g.volume(CGRect(x: -tk, y: -tk * 2.3, width: tk * 2, height: tk * 2.5)) { l in
            let d = Pen(g: l, k: tk), steel = Color(hex: 0xc9d1d8), steelD = Color(hex: 0x9aa5b0)
            switch i {
            case 0:                                                     // 톱(이가 +x 쪽)
                d.p([(-0.5, -0.9), (0, -0.9), (0, 0.9), (-0.3, 0.9)], steel); d.p([(-0.5, -0.9), (-0.4, -0.9), (-0.24, 0.9), (-0.3, 0.9)], .white.opacity(0.5))
                for j in 0..<9 { let y = -0.9 + Double(j) * 0.2; d.p([(0, y), (0.11, y + 0.1), (0, y + 0.2)], steelD) }
                d.r(-0.66, -1.72, 0.82, 0.92, 0.2, .coral); d.r(-0.44, -1.5, 0.38, 0.48, 0.14, Color(hex: 0xb9483a)); d.e(-0.25, -0.98, 0.05, 0.05, .cream)
            case 1:                                                     // 드라이버
                d.r(-0.075, -1.05, 0.15, 1.05, 0.03, steel); d.r(-0.11, -0.12, 0.22, 0.12, 0.03, steelD)
                d.r(-0.27, -2.2, 0.54, 1.22, 0.24, .sky); d.r(-0.2, -1.12, 0.4, 0.16, 0.05, Color(hex: 0x3a84b8))
                for j in 0..<4 { let a = spin + Double(j) * TAU / 4; if cos(a) > 0 { d.r(sin(a) * 0.22 - 0.035, -2.0, 0.07, 0.82, 0.03, .white.opacity(0.55 * cos(a))) } }
            case 2:                                                     // 스패너
                d.r(-0.15, -2.2, 0.3, 1.95, 0.14, steel); d.r(-0.15, -2.2, 0.1, 1.95, 0.05, .white.opacity(0.45)); d.e(0, -2.0, 0.09, 0.09, steelD)
                l.stroke(ellipsePath(0, 0, tk * 0.33, tk * 0.33), with: .color(steel), lineWidth: tk * 0.2)
                l.stroke(ellipsePath(0, 0, tk * 0.33, tk * 0.33), with: .color(steelD), lineWidth: tk * 0.05)
            case 3:                                                     // 드릴
                d.r(-0.07, -0.72, 0.14, 0.72, 0.03, steel)
                for j in 0..<4 { let y = -0.62 + (Double(j) * 0.17 + (spin / TAU).truncatingRemainder(dividingBy: 1) * 0.17); if y < -0.02 { d.l([(-0.07, y), (0.07, y - 0.08)], steelD, 0.04) } }
                d.p([(-0.14, -0.72), (0.14, -0.72), (0.24, -0.95), (-0.24, -0.95)], steelD)
                d.turned(0.08, -1.5, 1.25).r(-0.18, -0.2, 0.36, 0.95, 0.14, Color(hex: 0x3a4a5a))
                d.r(-0.38, -1.95, 0.76, 1.02, 0.2, .mustard); d.r(-0.38, -1.95, 0.76, 0.22, 0.1, Color(hex: 0xf7d968)); d.e(0.3, -1.12, 0.1, 0.13, .coral)
                for y in [-1.55, -1.38] { d.r(-0.22, y, 0.3, 0.07, 0.03, Color(hex: 0xd9a82a)) }
            default:                                                    // 붓
                let c = Color(hex: Self.paints[color])
                d.p([(-0.22, -0.56), (0.22, -0.56), (0.15, -0.06), (0, 0), (-0.15, -0.06)], c); d.p([(-0.22, -0.56), (-0.1, -0.56), (-0.08, -0.08), (-0.15, -0.06)], .white.opacity(0.3))
                d.r(-0.23, -0.8, 0.46, 0.27, 0.04, steel); d.r(-0.14, -2.15, 0.28, 1.4, 0.13, Color(hex: 0xddb987)); d.r(-0.14, -2.15, 0.28, 0.3, 0.13, .coral)
            }
        }
    }

    private func bird(_ ctx: GraphicsContext, _ x: Double, _ y: Double, _ r: Double, _ T: Double, flap: Double, look: CGPoint, mouth: Double) {
        var g = ctx; g.translateBy(x: x, y: y); let d = Pen(g: g, k: r)
        d.p([(0.5, 0.1), (1.25, -0.25), (1.2, 0.3)], Color(hex: 0x3a84b8)); d.e(0, 0, 0.82, 0.78, .sky); d.e(-0.12, 0.26, 0.5, 0.42, Color(hex: 0xfbf3e2))
        d.turned(0.3, -0.05, -flap * 1.3).e(0.22, 0.1, 0.42, 0.26, Color(hex: 0x3a84b8))
        d.p([(-0.72, -0.12), (-1.12, 0.0 - mouth * 0.1), (-0.72, 0.08)], .mustard); if mouth > 0.1 { d.p([(-0.72, 0.06), (-1.05, 0.12 + mouth * 0.14), (-0.72, 0.2)], Color(hex: 0xd9a82a)) }
        let cl = N2.blink(T, 2.2)
        d.e(-0.36 + look.x * 0.05, -0.2 + look.y * 0.05, 0.11, 0.13 * (1 - cl * 0.85), .ink); d.e(-0.4 + look.x * 0.05, -0.25, 0.04, 0.04, .white); d.e(-0.42, 0.08, 0.14, 0.08, Color(hex: 0xe9867a, opacity: 0.5))
        d.l([(-0.1, -0.74), (-0.02, -1.0), (0.1, -0.76)], Color(hex: 0x3a84b8), 0.1)
    }

    private func screwHead(_ g: GraphicsContext, _ c: CGPoint, _ up: Double, _ a: Double, _ k: Double) {
        if up > 1 {
            g.fill(Path(roundedRect: CGRect(x: c.x - k * 0.035, y: c.y - up, width: k * 0.07, height: up), cornerRadius: 1), with: .color(Color(hex: 0x9aa5b0)))
            for j in 0..<Int(up / 5) { g.fill(Path(CGRect(x: c.x - k * 0.05, y: c.y - 3 - Double(j) * 5, width: k * 0.1, height: 1.6)), with: .color(Color(hex: 0x7a8590))) }
        }
        g.fill(ellipsePath(c.x, c.y - up + 1.5, k * 0.095, k * 0.095), with: .color(Color(hex: 0x2f3b55, opacity: 0.25)))
        g.fill(ellipsePath(c.x, c.y - up, k * 0.09, k * 0.09), with: .color(Color(hex: 0xc9d1d8))); g.fill(ellipsePath(c.x - k * 0.02, c.y - up - k * 0.025, k * 0.05, k * 0.04), with: .color(.white.opacity(0.5)))
        for q in [0.0, .pi / 2] { var s = g; s.translateBy(x: c.x, y: c.y - up); s.rotate(by: .radians(a + q)); s.fill(Path(roundedRect: CGRect(x: -k * 0.065, y: -k * 0.014, width: k * 0.13, height: k * 0.028), cornerRadius: 1), with: .color(Color(hex: 0x6b7480))) }
    }

    private func project(_ ctx: GraphicsContext, _ T: Double) {
        let k = k
        var g = ctx; g.translateBy(x: px + carX, y: by)
        if step == 0 {                                                  // 통나무 판과 톱질 금
            let cut = 0.45 * k, depth = prog * 0.4 * k, fall = max(0, offcut)
            g.volume(CGRect(x: -1.3 * k, y: -0.4 * k, width: 2.6 * k, height: 0.4 * k)) { l in
                N2.plank(l, CGRect(x: -1.3 * k, y: -0.4 * k, width: 1.3 * k + cut - 2, height: 0.4 * k - 3), rad: 5, 0xe9c993, thick: 3)
                var o = l; o.translateBy(x: cut + 0.42 * k + fall * 60, y: -0.2 * k + fall * fall * 500); o.rotate(by: .radians(fall * 3))
                o.opacity = max(0, 1 - fall * 1.6)
                N2.plank(o, CGRect(x: -0.42 * k + 2, y: -0.2 * k, width: 0.84 * k, height: 0.4 * k - 3), rad: 5, 0xe9c993, thick: 3)
            }
            if offcut < 0 {
                g.fill(Path(CGRect(x: cut - 2.5, y: -0.4 * k, width: 5, height: depth)), with: .color(Color(hex: 0x8a6238)))
                g.stroke(Path { p in p.move(to: CGPoint(x: cut, y: -0.4 * k + depth)); p.addLine(to: CGPoint(x: cut, y: -3)) }, with: .color(Color(hex: 0xd9584a, opacity: 0.7)), style: StrokeStyle(lineWidth: 3, lineCap: .round, dash: [1, 8]))
            }
            return
        }
        let s = built.x, sh = shape(k), hole = Self.holes[proj], done = step > 3 || (step == 3 && target > 0)
        g.scaleBy(x: s, y: s)
        let d = Pen(g: g, k: k), wood = Color(hex: 0xe9c993), woodD = Color(hex: 0xd3ab6e)
        if proj == 1, step >= 2 {                                       // 바퀴(너트와 함께 돈다)
            for (j, q) in Self.nuts[1].enumerated() where step > 2 || j <= target {
                let w = d.turned(q.0, q.1, spinA[j] + carX / (0.32 * k))
                w.e(0, 0, 0.33, 0.33, Color(hex: 0x3a4a5a)); w.e(0, 0, 0.2, 0.2, Color(hex: 0xddb987)); for a in 0..<4 { w.turned(0, 0, Double(a) * .pi / 4).r(-0.19, -0.025, 0.38, 0.05, 0.02, woodD) }
            }
        }
        g.volume(CGRect(x: -1.2 * k, y: -2.3 * k, width: 2.4 * k, height: 2.4 * k)) { l in
            let e = Pen(g: l, k: k)
            if proj == 0 { e.r(-0.95, -0.02, 1.9, 0.13, 0.05, woodD) }
            l.fill(sh, with: .color(wood))
            var c = l; c.clip(to: sh)
            for j in 0..<9 { let y = (-2.2 + Double(j) * 0.27) * k; var p = Path(); p.move(to: CGPoint(x: -1.2 * k, y: y)); p.addQuadCurve(to: CGPoint(x: 1.2 * k, y: y + 4), control: CGPoint(x: 0, y: y - 9)); c.stroke(p, with: .color(woodD.opacity(0.5)), lineWidth: 2) }
            for i in paint.indices where paint[i] >= 0 { let q = cell(i, k); c.fill(ellipsePath(q.x, q.y, k * 0.16, k * 0.16), with: .color(Color(hex: Self.paints[paint[i]]))) }
            switch proj {                                               // 이음매 그늘
            case 0: c.fill(e.path([(-1.02, -1.38), (1.02, -1.38), (1.02, -1.28), (-1.02, -1.28)]), with: .color(.black.opacity(0.12))); c.fill(e.path([(-1.02, -1.38), (0, -2.2), (0.12, -2.1), (-0.86, -1.38)]), with: .color(.white.opacity(0.18)))
            case 1: c.fill(Path(CGRect(x: -1.1 * k, y: -0.46 * k, width: 2.2 * k, height: 0.2 * k)), with: .color(.black.opacity(0.1))); c.fill(Path(CGRect(x: -1.1 * k, y: -0.98 * k, width: 2.2 * k, height: 0.07 * k)), with: .color(.white.opacity(0.22)))
            default: c.fill(Path(CGRect(x: -1.02 * k, y: -1.52 * k, width: 2.04 * k, height: 0.07 * k)), with: .color(.white.opacity(0.25))); c.fill(Path(CGRect(x: -1.02 * k, y: -1.22 * k, width: 2.04 * k, height: 0.1 * k)), with: .color(.black.opacity(0.12)))
            }
        }
        if proj == 1 { d.e(1.04, -0.72, 0.08, 0.1, Color(hex: 0xfbf3c8)); d.r(-1.16, -0.5, 0.14, 0.12, 0.05, Color(hex: 0x9aa5b0)); d.r(1.02, -0.5, 0.14, 0.12, 0.05, Color(hex: 0x9aa5b0)) }
        let hr = hole.r * k * (done ? 1 : (step == 3 ? holeR : 0))        // 드릴 구멍
        if step == 3, !done { N2.glow(g, hole.x * k, hole.y * k, hole.r * k * 1.5, T) }
        if hr > 1 {
            let hp = ellipsePath(hole.x * k, hole.y * k, hr, hr)
            g.fill(hp, with: .color(Color(hex: proj == 1 ? 0xcfeaf7 : 0x5a3d26)))
            var c = g; c.clip(to: hp); c.fill(ellipsePath(hole.x * k, hole.y * k + hr * 0.3, hr, hr), with: .color(Color(hex: proj == 1 ? 0xe6f5fb : 0x3f2a1a)))
            if endT >= 0, proj == 1 { N2.head(c, friend, hole.x * k, hole.y * k + hr * (1.6 - N2.back(endT * 1.6) * 1.45), r: hr * 0.78, T: T, mouth: endT < 2 ? 0.7 : 0, joy: endT < 2 ? 1 : 0) }
            if endT > 2.6, proj == 0 { let pk = N2.back((endT - 2.6) * 2); bird(c, hole.x * k + hr * 0.15, hole.y * k + hr * (1.5 - pk * 1.3), hr * 0.8, T, flap: 0, look: .zero, mouth: abs(sin(endT * 6)) * (endT < 4 ? 1 : 0)) }
        }
        if proj == 0, step >= 4 { d.e(0, -0.4, 0.085, 0.085, woodD); d.e(0, -0.42, 0.075, 0.075, Color(hex: 0xf3dcae)) }   // 횃대
        if step >= 1 {                                                  // 나사
            for (j, q) in Self.screws[proj].enumerated() {
                let left = step > 1 || j < target ? 0 : (j == target ? 1 - prog : 1), c = CGPoint(x: q.0 * k, y: q.1 * k)
                if step == 1, j == target, gap < 0 { N2.glow(g, c.x, c.y - left * 0.24 * k, k * 0.26, T) }
                screwHead(g, c, left * 0.24 * k, step == 1 && j == target ? spinA[0] : Double(j) * 0.7, k)
            }
        }
        if step >= 2 {                                                  // 볼트와 너트
            for (j, q) in Self.nuts[proj].enumerated() where step > 2 || j <= target {
                let c = CGPoint(x: q.0 * k, y: q.1 * k), loose = step > 2 || j < target ? 0 : 1 - prog
                if step == 2, j == target, gap < 0 { N2.glow(g, c.x, c.y, k * 0.3, T) }
                g.fill(ellipsePath(c.x, c.y, k * 0.07, k * 0.07), with: .color(Color(hex: 0x7a8590)))
                var n = g; n.translateBy(x: c.x, y: c.y); n.rotate(by: .radians(spinA[min(1, j)])); n.scaleBy(x: 1 + loose * 0.22, y: 1 + loose * 0.22)
                let hex = Pen(g: n, k: k).path((0..<6).map { (cos(Double($0) * TAU / 6) * 0.15, sin(Double($0) * TAU / 6) * 0.15) })
                n.fill(hex.offsetBy(dx: 0, dy: 1.5 + loose * 4), with: .color(Color(hex: 0x2f3b55, opacity: 0.25))); n.fill(hex, with: .color(.mustard)); n.fill(ellipsePath(0, 0, k * 0.07, k * 0.07), with: .color(Color(hex: 0xd9a82a))); n.fill(ellipsePath(0, 0, k * 0.04, k * 0.04), with: .color(Color(hex: 0x9aa5b0)))
            }
        }
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0, !pose.isEmpty else { return }
        let T = clock.T, k = k, by = by, tk = tk
        // 작업실: 벽, 구멍 뚫린 공구 판, 창문, 작업대
        Backdrops.room(ctx, W, H, wall: 0xdfeae6, floor: 0xcdb58f, floorY: 0.93)
        for j in 0..<7 { ctx.fill(Path(CGRect(x: -BLEED + Double(j) * (W + BLEED * 2) / 7, y: -BLEED, width: 3, height: H + BLEED)), with: .color(Color(hex: 0xd2e0db))) }
        let r0 = rack(0), r4 = rack(wide ? 2 : 4)
        let board = wide ? CGRect(x: r0.x - tk * 1.0, y: r0.y - tk * 2.3, width: tk * 5.5, height: tk * 6.1) : CGRect(x: r0.x - tk * 1.0, y: r0.y - tk * 2.2, width: r4.x - r0.x + tk * 2.0, height: tk * 3.5)
        ctx.volume(board) { l in
            N2.plank(l, board, rad: 12, 0xc8b08a, thick: 4, grain: 0)
            let nx = Int(board.width / 22), ny = Int(board.height / 22)
            for a in 0..<nx { for b in 0..<ny { l.fill(ellipsePath(board.minX + (Double(a) + 0.5) * board.width / Double(nx), board.minY + (Double(b) + 0.5) * board.height / Double(ny), 2.2, 2.2), with: .color(Color(hex: 0xa48c66, opacity: 0.6))) } }
        }
        do {                                                            // 창문(세로 전화기에서는 공구 판과 작업대 사이 벽을 채우는 넓은 창)
            let top = board.maxY + 26, wr = wide ? CGRect(x: W * 0.74, y: H * 0.14, width: min(W * 0.2, 220), height: H * 0.34) : (pad ? CGRect(x: W * 0.68, y: H * 0.36, width: W * 0.24, height: H * 0.17) : CGRect(x: W * 0.17, y: top, width: W * 0.66, height: max(60, by - k * 0.72 - top)))
            N2.plank(ctx, wr.insetBy(dx: -8, dy: -8), rad: 10, 0xfbf6ec, thick: 3, grain: 0)
            ctx.fill(Path(roundedRect: wr, cornerRadius: 5), with: .color(Color(hex: 0xbfe3f2)))
            var c = ctx; c.clip(to: Path(roundedRect: wr, cornerRadius: 5))
            c.fill(ellipsePath(wr.midX, wr.maxY + wr.height * 0.2, wr.width * 0.8, wr.height * 0.5), with: .color(Color(hex: 0x9ed6a6)))
            if !pad, !wide {                                            // 넓은 창밖: 먼 언덕과 나무, 새
                c.fill(ellipsePath(wr.minX + wr.width * 0.1, wr.maxY + wr.height * 0.12, wr.width * 0.5, wr.height * 0.4), with: .color(Color(hex: 0xb7e2b9)))
                Qe.tree(c, wr.maxX - wr.width * 0.16, wr.maxY - wr.height * 0.2, wr.height * 0.2, t: T, shadow: false)
                Fx.flock(c, wr.width, y: wr.minY + wr.height * 0.3, s: 6, t: T, n: 3, speed: 9)
            }
            c.fill(ellipsePath(wr.minX + wr.width * 0.28, wr.minY + wr.height * 0.3, 14, 14), with: .color(Color(hex: 0xf7d354)))
            for q in [-1.0, 0, 1] { c.fill(ellipsePath(wr.maxX - wr.width * 0.3 + q * 13 + sin(T * 0.3) * 8, wr.minY + wr.height * 0.36 - (q == 0 ? 6 : 0), 12, 9), with: .color(.white)) }
            ctx.fill(Path(CGRect(x: wr.midX - 3, y: wr.minY, width: 6, height: wr.height)), with: .color(Color(hex: 0xfbf6ec)))
        }
        let front = CGRect(x: -BLEED, y: by, width: W + BLEED * 2, height: H - by + BLEED)
        ctx.fill(Path(CGRect(x: -BLEED, y: by - k * 0.2, width: W + BLEED * 2, height: k * 0.2)), with: .color(Color(hex: 0xe7c690)))   // 작업대 윗면
        ctx.fill(Path(CGRect(x: -BLEED, y: by - k * 0.2, width: W + BLEED * 2, height: 3)), with: .color(.white.opacity(0.35)))
        ctx.fill(Path(front), with: .color(Color(hex: 0xb98d5a)))
        ctx.fill(Path(CGRect(x: -BLEED, y: by, width: W + BLEED * 2, height: k * 0.16)), with: .color(Color(hex: 0xd0a56c)))
        ctx.fill(Path(CGRect(x: -BLEED, y: by + k * 0.16, width: W + BLEED * 2, height: 4)), with: .color(Color(hex: 0x8a6238, opacity: 0.4)))
        if !wide {                                                      // 물감 선반
            let p0 = pot(0), p3 = pot(3), sh = CGRect(x: p0.p.x - p0.r * 1.7, y: p0.p.y - p0.r * 1.9, width: p3.p.x - p0.p.x + p0.r * 3.4, height: p0.r * 3.2)
            ctx.fill(Path(roundedRect: sh, cornerRadius: 14), with: .color(Color(hex: 0x8a6238, opacity: 0.55)))
            ctx.fill(Path(roundedRect: CGRect(x: sh.minX, y: p0.p.y + p0.r * 0.95, width: sh.width, height: p0.r * 0.35), cornerRadius: 5), with: .color(Color(hex: 0xd0a56c)))
        }
        for i in 0..<4 {                                                // 물감 통
            let (p, r) = pot(i), c = Self.paints[i], sq = N2.wob(potWig[i], 0.4, 24) * 0.12, sel = i == color
            var g = ctx; g.translateBy(x: p.x, y: p.y + r); g.scaleBy(x: 1 + sq, y: 1 - sq); g.translateBy(x: 0, y: -r)
            if sel, step == 4 { N2.glow(g, 0, 0, r * 1.7, T) }
            g.volume(CGRect(x: -r, y: -r, width: r * 2, height: r * 2)) { l in
                let d = Pen(g: l, k: r)
                d.p([(-0.86, -0.6), (0.86, -0.6), (0.74, 0.95), (-0.74, 0.95)], Color(hex: 0xd9dfe4)); d.r(-0.8, -0.1, 1.6, 0.6, 0.06, Color(hex: c)); d.r(-0.8, -0.1, 0.3, 0.6, 0.06, .white.opacity(0.25))
                d.e(0, -0.6, 0.86, 0.3, Color(hex: 0xaab4bc)); d.e(0, -0.58 + sin(T * 2 + Double(i)) * 0.015, 0.74, 0.24, Color(hex: c)); d.e(-0.25, -0.64, 0.25, 0.07, .white.opacity(0.4))
                if sel { d.e(0, -0.95, 0.16, 0.16, .white); d.e(0, -0.95, 0.1, 0.1, Color(hex: c)) }
            }
        }
        let bp = buddyPt, br = clamp(k * 0.2, 18, 34), j = joy < 1.0                    // 구경하는 친구
        N2.buddy(ctx, 9, bp.x, bp.y - k * 0.06, r: br, T: T, look: N2.look(CGPoint(x: bp.x, y: bp.y - br * 2), eye ?? CGPoint(x: px, y: by - k), reach: 200), mouth: j ? 0.7 : 0, joy: j ? 1 : 0, wave: j ? 1 : 0, hop: max(0, -hop.x * 0.12))
        for i in 0..<5 where !(i == step && gap < 0 && enter == 0 && leave < 0) || step > 4 {   // 벽에 걸린 공구
            for s in [-1.0, 1.0] { ctx.fill(ellipsePath(rack(i).x + s * tk * 0.34, rack(i).y - tk * 0.95, 3.5, 3.5), with: .color(Color(hex: 0x7a8590))) }
            tool(ctx, i, pose[i], tk * poseS[i])
        }
        N2.shadow(ctx, px + carX, by + 2, k * (step == 0 ? 1.3 : 1.05), 0.13)
        project(ctx, T)
        if endT >= 0 {                                                  // 마무리: 새가 날아오고 / 친구가 올라앉는다
            if proj == 0, endT < 2.9 {
                let e = N2.ease(endT / 1.3), perch = CGPoint(x: px - k * 0.04, y: by - k * 0.62), sx = W + 40, sy = H * 0.12
                let into = endT > 2.3 ? N2.ease((endT - 2.3) / 0.5) : 0
                let x = sx + (perch.x - sx) * e, y = sy + (perch.y - sy) * e - sin(e * .pi) * k * 0.5 - into * k * 0.3 - (endT > 1.3 && endT < 2.3 ? abs(sin(endT * 9)) * 5 : 0)
                bird(ctx, x, y, k * 0.2 * (1 - into * 0.4), T, flap: endT < 1.3 ? sin(endT * 26) : 0, look: .zero, mouth: endT > 1.4 && endT < 2.2 ? abs(sin(endT * 12)) : 0)
            }
            if proj == 2 { let e = N2.ease(endT / 0.9), from = buddyPt.x - k * 0.9, r = k * 0.24
                N2.buddy(ctx, friend, from + (px - from) * e, by - k * 1.5 * e - sin(e * .pi) * k * 0.6, r: r, T: T, mouth: endT < 2.5 ? 0.7 : 0, joy: 1, wave: endT > 1 ? 1 : 0, squash: N2.wob(endT - 0.9, 0.4, 20) * 0.6, seed: 2, shadow: false) }
        }
        if step < 5, gap < 0, enter == 0, leave < 0 { tool(ctx, step, pose[step], tk * poseS[step], spin: step == 1 ? spinA[0] : drillSpin) }
        sparks.draw(ctx)
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        eye = phase == .ended ? nil : p
        if phase == .ended {
            if sawId == id { sawId = nil; sawLast = nil }; if turnId == id { turnId = nil }; if drillId == id { drillId = nil; S.thock() }; if brushId == id { brushId = nil }
            return
        }
        if phase == .began {
            for i in 0..<4 where hypot(p.x - pot(i).p.x, p.y - pot(i).p.y) < pot(i).r * 1.35 {   // 물감 통
                color = i; potWig[i] = 0; S.drop(PENTA[2 + i * 2], 0.6); Haptic.buzz(6)
                for _ in 0..<5 { sparks.add(3, p.x + Double.random(in: -12...12), pot(i).p.y - pot(i).r * 0.6, vx: Double.random(in: -60...60), vy: -160, life: 0.6, c: Color(hex: Self.paints[i])) }
                return
            }
            for i in 0..<5 where (i != step || gap >= 0) && abs(p.x - rack(i).x) < tk * 0.85 && abs(p.y - (rack(i).y - tk * 0.5)) < tk * 1.7 {   // 걸려 있는 공구: 달랑
                rackWig[i] = 0; Haptic.buzz(4)
                switch i { case 0: S.crunch(0.5); case 1: S.tick(3); case 2: S.knock(.iron, 0.4); case 3: S.drum(70, 0.4); default: S.squish(0.5) }
                return
            }
            if hypot(p.x - buddyPt.x, p.y - (buddyPt.y - k * 0.4)) < max(40, k * 0.5) { joy = 0; hop.v = -9; N2.voice(9); sparks.hearts(buddyPt.x, buddyPt.y - k * 0.9, n: 1); Haptic.buzz(6); return }
            if endT >= 0 { joy = 0; hop.v = -6; N2.voice(proj == 0 ? 4 : friend, 1.1); sparks.hearts(p.x, p.y - 20, n: 2); Haptic.buzz(6); return }
        }
        guard gap < 0, enter == 0, leave < 0, endT < 0, fillT < 0 else { if phase == .began { S.wood(220, 0.3); Haptic.buzz(3) }; return }
        switch step {
        case 0:                                                         // 톱질: 좌우로 끈 만큼 금이 깊어진다
            if phase == .began { sawId = id; sawLast = p.x; S.crunch(0.3); Haptic.buzz(4); return }
            guard sawId == id, let last = sawLast else { return }
            let dx = p.x - last; sawLast = p.x
            sawOff = clamp(sawOff + dx / k, -0.55, 0.55)
            prog += abs(dx) / (k * 7)
            if abs(dx) > 0.5, grain > 0.07 { grain = 0; S.crunch(clamp(abs(dx) / 14, 0.15, 0.6)); S.wood(Double.random(in: 105...135) * (dx > 0 ? 1 : 0.86), 0.08); Haptic.buzz(4)
                let c = CGPoint(x: px + 0.45 * k, y: by - (0.4 - prog * 0.4) * k)
                for _ in 0..<2 { sparks.add(4, c.x, c.y, vx: -dx * 14 + Double.random(in: -50...50), vy: Double.random(in: -170 ... -60), life: 0.7, c: Color(hex: 0xe9c993), size: 0.55) } }
            if prog >= 1 { prog = 1; offcut = 0; gap = 0.6; sawId = nil; S.knock(.wood, 1); S.thock(); Haptic.buzz(10); sparks.burst(px + 0.45 * k, by - k * 0.2, n: 10, kind: 4, speed: 160, colors: [Color(hex: 0xe9c993), Color(hex: 0xd3ab6e)]) }
        case 1, 2:                                                      // 돌리기
            guard target < spots.count else { return }
            let c = at(spots[target])
            if phase == .began { turnId = id; turn.begin(p, c); handA = turn.last; clickAcc = 0; S.tick(1); Haptic.buzz(3); return }
            guard turnId == id else { return }
            let d = turn.move(p, c); handA = turn.last
            if step == 1 {
                spinA[0] += d; prog += abs(d) / (TAU * 1.6); clickAcc += abs(d)
                if clickAcc > 0.5 { clickAcc = 0; S.tick(Int(prog * 4)); S.wood(300 + prog * 200, 0.12); Haptic.buzz(3) }
            } else {
                if ratchet == 0, abs(d) > 0.02 { ratchet = d > 0 ? 1 : -1 }
                if d * ratchet > 0 {
                    spinA[min(1, target)] += d; prog += abs(d) / (TAU * 1.3); clickAcc += abs(d)
                    if clickAcc > 0.52 { clickAcc = 0; S.click(true); S.knock(.iron, 0.12 + prog * 0.15); Haptic.buzz(7) }
                } else { backAcc += abs(d); if backAcc > 0.3 { backAcc = 0; S.tick(0); Haptic.buzz(2) } }   // 거꾸로는 헛돈다
            }
            if prog >= 1 { turnId = nil; if step == 1 { S.thock() } else { S.knock(.iron, 0.6) }; hit(target) }
        case 3:                                                         // 드릴: 누르고 있기
            if phase == .began { drillId = id; S.drum(80, 0.4); Haptic.buzz(6) }
        default:                                                        // 붓질
            if phase == .began { brushId = id; brush = p; S.squish(0.35) }
            guard brushId == id else { return }
            brushV = Double(p.x - brush.x) * 30; let moved = hypot(p.x - brush.x, p.y - brush.y); brush = p
            var hitAny = false
            for i in paint.indices where inside[i] && paint[i] != color { let q = cell(i, k); if hypot(px + q.x - p.x, by + q.y - (p.y - 8)) < k * 0.27 { paint[i] = color; hitAny = true } }
            if hitAny, grain > 0.09 { grain = 0; S.squish(clamp(moved / 20, 0.15, 0.4)); Haptic.buzz(3); sparks.add(3, p.x, p.y, vx: Double.random(in: -40...40), vy: 30, life: 0.5, c: Color(hex: Self.paints[color]), size: 0.8) }
            let total = inside.filter { $0 }.count, got = paint.indices.filter { inside[$0] && paint[$0] >= 0 }.count
            if got * 100 >= total * 80 { brushId = nil; fillT = 0; S.drop(PENTA[6], 0.5) }
        }
    }
}

extension Play {
    static let tools = Play(id: "tools", name: "공구 놀이", hint: "톱질하고 나사를 돌려 새집을 지어요.", make: { ToolsPlay() }) { g, t in
        let d = g.pen(42, 86, k: 26)
        d.r(-0.95, -0.02, 1.9, 0.14, 0.05, Color(hex: 0xd3ab6e)); d.r(-0.75, -1.45, 1.5, 1.45, 0.06, Color(hex: 0xe9c993))
        d.p([(-1.02, -1.38), (0, -2.2), (1.02, -1.38)], .coral); d.e(0, -0.9, 0.3, 0.3, Color(hex: 0x5a3d26))
        d.r(-0.05, -0.47, 0.1, 0.1, 0.05, Color(hex: 0xd3ab6e))
        var c = g; c.clip(to: ellipsePath(42, 86 - 0.9 * 26, 7.8, 7.8))
        let pk = max(0, sin(t * 1.3)); c.fill(ellipsePath(43, 86 - 0.9 * 26 + 12 - pk * 10, 6.5, 6.2), with: .color(.sky)); c.fill(ellipsePath(41, 86 - 0.9 * 26 + 10.5 - pk * 10, 1.1, 1.3), with: .color(.ink))
        c.fill(Pen(g: c, k: 1).path([(37.5, 75.5 - pk * 10), (33.5, 76.5 - pk * 10), (37.5, 78 - pk * 10)]), with: .color(.mustard))
        for q in [(-0.55, -0.22), (0.55, -0.22)] { d.e(q.0, q.1, 0.09, 0.09, Color(hex: 0xc9d1d8)) }
        var s = g; s.translateBy(x: 80, y: 62); s.rotate(by: .radians(0.5 + sin(t * 5) * 0.5))       // 돌아가는 스패너
        s.fill(Path(roundedRect: CGRect(x: -3, y: -30, width: 6, height: 28), cornerRadius: 3), with: .color(Color(hex: 0xb8c0c8)))
        s.stroke(ellipsePath(0, 0, 5.5, 5.5), with: .color(Color(hex: 0xb8c0c8)), lineWidth: 4); s.fill(ellipsePath(0, 0, 3, 3), with: .color(.mustard))
    }
}
