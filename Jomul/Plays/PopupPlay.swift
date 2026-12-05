import SwiftUI

/// 누르면 까꿍: 문 다섯 개짜리 나무 집. 문마다 밑에 다른 장치가 있다 — 누름 단추(톡), 미닫이(옆으로 밀기), 다이얼(빙 돌리기),
/// 똑딱이(위로 튕기기), 당김 고리(아래로 당기기). 장치를 움직이면 문이 활짝 열리고 동물이 까꿍 나와 운다.
/// 문을 누르면 다시 닫힌다. 다섯이 모두 열리면 환호하고, 닫힌 뒤 장치와 동물 자리가 섞인다.
final class PopupPlay: ToyModel {
    private struct Finger { var col: Int; var start: CGPoint; var last: CGPoint; var travel = 0.0 }
    private static let pets: [K] = [.chick, .sheep, .frog, .duck, .owl]
    private static let tints: [UInt32] = [Qb.coral, Qb.sky, Qb.sage, Qb.plum, Qb.orange]

    private var clock = Clock(), sparks = Sparks()
    private var W = 0.0, H = 0.0
    private var u: Double { Qb.unit(W, H) }
    private var big: Bool { Qb.big(W, H) }
    private var fingers: [Int: Finger] = [:]
    private var kind = [0, 1, 2, 3, 4]                       // 칸 → 장치(0 단추, 1 미닫이, 2 다이얼, 3 똑딱이, 4 당김)
    private var pet = [0, 1, 2, 3, 4]                        // 칸 → 동물
    private var open = [Bool](repeating: false, count: 5)
    private var lift = [QbSpring](repeating: QbSpring(), count: 5)      // 문이 열린 정도
    private var val = [Double](repeating: 0, count: 5)       // 장치가 움직인 정도 0…1
    private var back = [QbSpring](repeating: QbSpring(), count: 5)      // 장치가 되돌아갈 때의 출렁임
    private var grow = [QbSpring](repeating: QbSpring(1), count: 5)     // 장치 크기(섞일 때 쏙 들어갔다 나온다)
    private var hint = [Double](repeating: 9, count: 5), bounce = [Double](repeating: 9, count: 5), knock = [Double](repeating: 9, count: 5)
    private var doneT = -1.0, shuffled = true, idle = 0.0
    private let demo = Int(ProcessInfo.processInfo.environment["JOMUL_DEMO"] ?? "") ?? 0

    // 자리 잡기: 세로 화면은 3 + 2 두 층, 가로 화면은 한 줄
    private var land: Bool { W > H }
    private var cols: Int { land ? 5 : 3 }
    private var rows: Int { land ? 1 : 2 }
    private var roofH: Double { u * (land ? 0.1 : 0.13) }
    private var pad: Double { u * 0.035 }
    private var cw: Double { min(W * 0.94 * 0.97 / Double(cols), 178) }     // 아이패드에서도 문과 장치는 손바닥 크기
    private var ch: Double { min((H * (land ? 0.86 : 0.83) - roofH - pad * 2) / Double(rows), cw * 2.4) }
    private var hb: Double { ch * Double(rows) + pad * 2 }
    private var top: Double { big ? H * (land ? 0.8 : 0.84) - hb : H * 0.095 + roofH + max(0, (H * (land ? 0.86 : 0.83) - roofH - hb) / 2) }
    private var boardR: CGRect { let bw = cw * Double(cols) / 0.97; return CGRect(x: W / 2 - bw / 2, y: top, width: bw, height: hb) }
    private var dh: Double { ch * 0.5 }
    private var dw: Double { min(cw * 0.82, dh * 1.02) }
    private var cr: Double { min(cw * 0.4, ch * 0.185) }
    private func cell(_ c: Int) -> (x: Double, y: Double) {             // 칸 가운데 x, 칸 위쪽 y
        let row = c < cols ? 0 : 1, n = row == 0 ? min(5, cols) : 5 - cols, j = row == 0 ? c : c - cols
        return (W / 2 + (Double(j) - Double(n - 1) / 2) * cw, top + pad + Double(row) * ch)
    }
    private func doorY(_ c: Int) -> Double { cell(c).y + ch * 0.045 }
    private func ctrlY(_ c: Int) -> Double { cell(c).y + ch * 0.79 }
    private func cellAt(_ p: CGPoint) -> Int? {
        (0..<5).first { c in let q = cell(c); return abs(p.x - q.x) < cw / 2 && p.y >= q.y - pad && p.y < q.y + ch + (c >= cols || rows == 1 ? pad : 0) }
    }

    func tick(_ date: Date, _ size: CGSize) {
        W = size.width; H = size.height
        let dt = clock.step(date); sparks.tick(dt)
        if demo > 0, clock.T > 0.5 {                                  // (확인용) 1: 셋 열림, 2: 모두 열려 환호
            for c in 0..<5 where !open[c] && (demo >= 2 || c % 2 == 0) && doneT < 0 { val[c] = 1; activate(c) }
        }
        for c in 0..<5 {
            hint[c] += dt; bounce[c] += dt; knock[c] += dt
            lift[c].step(open[c] ? 1 : 0, dt, k: open[c] ? 150 : 210, c: open[c] ? 11 : 22)
            grow[c].step(shuffled ? 1 : 0, dt, k: 260, c: 16)
            if !fingers.values.contains(where: { $0.col == c }) {      // 손을 떼면: 열렸으면 끝까지, 아니면 제자리로(당김 고리는 늘 되돌아간다)
                let to: Double = open[c] && kind[c] != 4 ? 1 : 0
                back[c].step(to - val[c], dt, k: 240, c: 13)
                val[c] += (to - val[c]) * min(1, dt * 12)
            } else { back[c] = QbSpring() }
        }
        idle += dt
        if idle > 3.6, doneT < 0, fingers.isEmpty {                    // 가만히 있으면 닫힌 칸의 장치 하나가 "나를 움직여 봐" 한다
            idle = 0
            if let c = (0..<5).filter({ !open[$0] }).randomElement() { hint[c] = 0 }
        }
        if doneT >= 0 {
            doneT += dt
            for c in 0..<5 where open[c] && doneT > 2.8 + Double(c) * 0.12 { open[c] = false; S.thock() }      // 차례로 닫히고
            if doneT > 3.7, shuffled { shuffled = false; S.squish(0.5) }                                        // 장치가 쏙 들어갔다가
            if doneT > 4.0 {                                                                                    // 섞여서 다시 나온다
                doneT = -1; shuffled = true; idle = 2
                kind.shuffle(); pet.shuffle(); val = [Double](repeating: 0, count: 5)
                S.pop(); for (i, n) in [3, 5, 7].enumerated() { DispatchQueue.main.asyncAfter(deadline: .now() + Double(i) * 0.07) { S.glass(PENTA[n], 0.3) } }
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
        guard !open[c], doneT < 0 else { return }
        open[c] = true; bounce[c] = 0; idle = 0
        S.pop(); S.wood(PENTA[c + 2], 0.35); Haptic.buzz(8)
        let a = pet[c]
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { [weak self] in self?.voice(a) }
        sparks.burst(cell(c).x, doorY(c) + dh * 0.45, n: 9, speed: 190, colors: [Qb.c(Self.tints[c]), .mustard, .white])
        World.shared.add(1)
        if open.allSatisfy({ $0 }) { doneT = 0; Cheer.win(&sparks, W / 2, top + hb * 0.3) }
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        let u = u, box = boardR, T = clock.T
        Qb.room(ctx, W, H, wall: 0xdfeee6, floor: 0xe6cba0, floorY: box.maxY - u * 0.015, pattern: 1)
        if big { drawNursery(ctx, box, T) }
        Qb.rug(ctx, W / 2, box.maxY + u * 0.03, box.width * 0.66, max(u * 0.07, min(u * 0.2, (H - box.maxY) * 0.75)), 0xf6c2b0)
        Qb.shadow(ctx, W / 2, box.maxY + u * 0.012, box.width * 0.53, o: 0.2, flat: 0.045)
        // 지붕
        var roof = Path()
        let ex = u * 0.03, ry = box.minY + u * 0.02
        roof.move(to: CGPoint(x: box.minX - ex, y: ry))
        roof.addQuadCurve(to: CGPoint(x: W / 2 - u * 0.06, y: ry - roofH * 0.92), control: CGPoint(x: box.minX + box.width * 0.2, y: ry - roofH * 0.5))
        roof.addQuadCurve(to: CGPoint(x: W / 2 + u * 0.06, y: ry - roofH * 0.92), control: CGPoint(x: W / 2, y: ry - roofH * 1.08))
        roof.addQuadCurve(to: CGPoint(x: box.maxX + ex, y: ry), control: CGPoint(x: box.maxX - box.width * 0.2, y: ry - roofH * 0.5))
        roof.addQuadCurve(to: CGPoint(x: box.minX - ex, y: ry), control: CGPoint(x: W / 2, y: ry + u * 0.03))
        ctx.volume(roof.boundingRect) { l in
            Qb.solid(l, roof, 0xdf6f5c)
            var k = l; k.clip(to: roof)
            let n = land ? 15 : 9, sw = (box.width + ex * 2) / Double(n)
            for row in 0..<3 { for j in 0...n {                       // 기와 비늘
                let x = box.minX - ex + (Double(j) + (row % 2 == 0 ? 0 : 0.5)) * sw, y = ry - roofH * (0.12 + 0.3 * Double(row))
                var arc = Path(); arc.addArc(center: CGPoint(x: x, y: y - sw * 0.2), radius: sw * 0.5, startAngle: .degrees(20), endAngle: .degrees(160), clockwise: false)
                k.stroke(arc, with: .color(Qb.lite(0xdf6f5c, 0.28).opacity(0.8)), style: StrokeStyle(lineWidth: max(2, u * 0.007), lineCap: .round))
            } }
        }
        // 몸통: 도톰한 나무 판
        ctx.volume(box) { l in
            let rad = u * 0.045
            l.fill(Path(roundedRect: box.offsetBy(dx: 0, dy: u * 0.018), cornerRadius: rad), with: .color(Qb.dark(Qb.beech, 0.28)))
            Qb.solid(l, Path(roundedRect: box, cornerRadius: rad), 0xf1dcb4, shade: 0.45)
            var k = l; k.clip(to: Path(roundedRect: box, cornerRadius: rad))
            for j in 0..<7 {                                           // 나뭇결
                let y = box.minY + box.height * (Double(j) + 0.5) / 7
                var p = Path(); p.move(to: CGPoint(x: box.minX, y: y)); p.addQuadCurve(to: CGPoint(x: box.maxX, y: y + (j % 2 == 0 ? 8 : -6)), control: CGPoint(x: box.midX, y: y + (j % 2 == 0 ? -10 : 12)))
                k.stroke(p, with: .color(Qb.c(0xb58a58, 0.13)), lineWidth: max(1.5, u * 0.006))
            }
        }
        for c in 0..<5 { drawDoor(ctx, c, T) }
        for c in 0..<5 { drawControl(ctx, c, T) }
        sparks.draw(ctx)
    }

    /// 넓은 화면의 남는 자리: 창, 액자, 선반, 화분, 바닥의 장난감
    private func drawNursery(_ ctx: GraphicsContext, _ box: CGRect, _ T: Double) {
        let u = u, fy = Double(box.maxY) - u * 0.015
        if land {
            let ww = u * 0.36
            Qb.window(ctx, CGRect(x: W * 0.2 - ww / 2, y: H * 0.1, width: ww, height: ww * 0.8), T: T, curtain: 0xf6c2b0)
            Qb.picture(ctx, CGRect(x: W * 0.5 - u * 0.1, y: H * 0.1, width: u * 0.2, height: u * 0.2), 1, T: T)
            Qb.shelf(ctx, x: W * 0.8, y: H * 0.26, w: u * 0.46, th: u * 0.028)
            Qb.knick(ctx, 0, W * 0.8 - u * 0.12, H * 0.26, k: u * 0.14); Qb.knick(ctx, 1, W * 0.8 + u * 0.08, H * 0.26, k: u * 0.09)
            Qb.plant(ctx, Double(box.minX) - u * 0.2, fy + u * 0.07, k: u * 0.24, T: T)
            Qb.knick(ctx, 5, Double(box.maxX) + u * 0.2, fy + u * 0.09, k: u * 0.3, T: T)
        } else {
            let side = (W - Double(box.width)) / 4, ww = min(u * 0.3, side * 1.25)
            Qb.window(ctx, CGRect(x: side - ww / 2, y: H * 0.2, width: ww, height: ww * 1.3), T: T, curtain: 0xf6c2b0)
            Qb.picture(ctx, CGRect(x: W - side - u * 0.13, y: H * 0.18, width: u * 0.22, height: u * 0.22), 1, T: T)
            Qb.picture(ctx, CGRect(x: W - side - u * 0.1, y: H * 0.38, width: u * 0.18, height: u * 0.22), 0, frame: 0xfffaf0, T: T)
            Qb.bunting(ctx, CGPoint(x: -20, y: H * 0.075), CGPoint(x: W + 20, y: H * 0.075), sag: u * 0.04, n: 13, size: u * 0.075, T: T)
            Qb.plant(ctx, side, fy + u * 0.07, k: u * 0.24, T: T)
            Qb.knick(ctx, 5, W - side, fy + u * 0.1, k: u * 0.3, T: T)
            Qb.knick(ctx, 3, side + u * 0.1, fy + u * 0.2, k: u * 0.11)
        }
    }

    /// 위가 둥근 문 모양
    private func arch(_ r: CGRect, _ rt: Double, _ rb: Double) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.minX, y: r.maxY - rb))
        p.addArc(tangent1End: CGPoint(x: r.minX, y: r.minY), tangent2End: CGPoint(x: r.midX, y: r.minY), radius: rt)
        p.addArc(tangent1End: CGPoint(x: r.maxX, y: r.minY), tangent2End: CGPoint(x: r.maxX, y: r.maxY), radius: rt)
        p.addArc(tangent1End: CGPoint(x: r.maxX, y: r.maxY), tangent2End: CGPoint(x: r.minX, y: r.maxY), radius: rb)
        p.addArc(tangent1End: CGPoint(x: r.minX, y: r.maxY), tangent2End: CGPoint(x: r.minX, y: r.minY), radius: rb)
        p.closeSubpath()
        return p
    }

    private func drawDoor(_ ctx: GraphicsContext, _ c: Int, _ T: Double) {
        let x = cell(c).x, y0 = doorY(c), dw = dw, dh = dh, hex = Self.tints[c]
        let hole = CGRect(x: x - dw / 2, y: y0, width: dw, height: dh), shape = arch(hole, dw * 0.42, dw * 0.06)
        let L = lift[c].x
        // 문틀
        let frame = arch(hole.insetBy(dx: -dw * 0.065, dy: -dw * 0.065), dw * 0.48, dw * 0.1)
        ctx.fill(frame.offsetBy(dx: 0, dy: dw * 0.02), with: .color(Qb.dark(Qb.beech, 0.3).opacity(0.6)))
        ctx.fill(frame, with: .color(Qb.c(0xfffaf0)))
        // 방 안: 아늑한 저녁빛
        ctx.fill(shape, with: .linearGradient(Gradient(colors: [Qb.c(0x4d4470), Qb.c(0x6c5f96)]), startPoint: CGPoint(x: x, y: y0), endPoint: CGPoint(x: x, y: y0 + dh)))
        var g = ctx; g.clip(to: shape)
        Qb.glow(g, x, y0 + dh * 0.55, dw * 0.6, Qb.c(0xffe9a8), 0.3 * clamp(L, 0, 1))
        g.fill(Path(CGRect(x: hole.minX, y: hole.maxY - dh * 0.13, width: dw, height: dh * 0.13)), with: .color(Qb.c(0x8f7fb8)))
        if L > 0.03 {                                         // 구멍 속에서 솟아오르는 동물
            let k = min(dw, dh) * (pet[c] == 0 ? 0.56 : 0.41)
            let b = bounce[c]
            let hop = (b < 0.6 ? abs(sin(b / 0.6 * .pi * 2)) * (0.6 - b) : 0) + (doneT >= 0 && doneT < 2.8 ? abs(sin(doneT * 8 + Double(c))) * 0.14 : 0)
            let st = b < 0.3 ? sin(b / 0.3 * .pi) * 0.22 : 0                                  // 솟을 때 길쭉, 내려앉으며 납작
            let bob = sin(T * 2.2 + Double(c) * 1.3) * 0.02
            g.thing(Self.pets[pet[c]], x, hole.maxY - dh * 0.07 + (1 - min(1, L)) * dh * 1.05 - hop * k * 1.5, k: k, t: T, a: b < 0.6 ? b / 0.6 : 0,
                    sx: 1 - st * 0.6 + bob, sy: 1 + st - bob, shadow: false)
        }
        g.fill(Path(CGRect(x: hole.minX, y: y0, width: dw, height: dh * 0.14)), with: .linearGradient(Gradient(colors: [Qb.c(0x2a2340, 0.35), Qb.c(0x2a2340, 0)]), startPoint: CGPoint(x: x, y: y0), endPoint: CGPoint(x: x, y: y0 + dh * 0.14)))
        // 문짝: 왼쪽 경첩으로 활짝 열린다(다 열리면 뒷면이 문틀 밖으로 젖혀진다). 똑똑 두드리면 살짝 떤다.
        let kn = knock[c] < 0.35 ? sin(knock[c] * 50) * 0.035 * (1 - knock[c] / 0.35) : 0
        let wf = cos(clamp(L, -0.1, 1.15) * 1.92) + kn
        var d = ctx
        d.translateBy(x: hole.minX, y: 0); d.scaleBy(x: abs(wf) < 0.03 ? 0.03 : wf, y: 1)
        let panel = CGRect(x: 0, y: y0, width: dw, height: dh), ps = arch(panel, dw * 0.42, dw * 0.06)
        d.volume(panel) { l in
            if wf >= 0 {
                Qb.solid(l, ps, hex)
                l.stroke(arch(panel.insetBy(dx: dw * 0.11, dy: dw * 0.11), dw * 0.32, dw * 0.04), with: .color(Qb.lite(hex, 0.3)), lineWidth: max(2, dw * 0.035))
                // 문마다 다른 그림
                let e = l.pen(dw * 0.5, y0 + dh * 0.46, k: dw * 0.17), cream = Qb.c(0xfff6e0)
                switch c {
                case 0: e.star(0, 0, 1.05, cream, sin(T * 1.5) * 0.08)
                case 1: e.p([(-0.95, -0.1), (0.95, -0.1), (0, 1.0)], cream); for s in [-1.0, 1.0] { e.e(s * 0.47, -0.3, 0.52, 0.52, cream) }
                case 2: for j in 0..<6 { let a = Double(j) / 6 * TAU; e.e(cos(a) * 0.62, sin(a) * 0.62, 0.4, 0.4, cream) }; e.e(0, 0, 0.36, 0.36, Qb.c(Qb.mustard))
                case 3: e.e(0, 0, 0.9, 0.9, cream); e.e(0.4, -0.2, 0.74, 0.74, Qb.c(hex))
                default: for j in 0..<8 { let a = Double(j) / 8 * TAU; e.l([(cos(a) * 0.75, sin(a) * 0.75), (cos(a) * 1.1, sin(a) * 1.1)], cream, 0.16) }; e.e(0, 0, 0.56, 0.56, cream)
                }
                Qb.ball(l, dw * 0.84, y0 + dh * 0.6, dw * 0.06, 0xfff1c9)                       // 문고리
                l.fill(ps, with: .color(Qb.c(0x2a2340, (1 - wf) * 0.3)))
            } else {
                Qb.solid(l, ps, Qb.darkHex(hex, 0.3))
                l.fill(Path(roundedRect: CGRect(x: dw * 0.12, y: y0 + dh * 0.2, width: dw * 0.76, height: dh * 0.7), cornerRadius: dw * 0.08), with: .color(Qb.dark(hex, 0.42)))
            }
        }
        // 경첩
        for yy in [0.3, 0.78] { ctx.fill(Path(roundedRect: CGRect(x: hole.minX - dw * 0.05, y: y0 + dh * yy, width: dw * 0.07, height: dh * 0.09), cornerRadius: dw * 0.02), with: .color(Qb.c(0xcfa96a))) }
    }

    private func drawControl(_ ctx: GraphicsContext, _ c: Int, _ T: Double) {
        let x = cell(c).x, cy = ctrlY(c), r = cr, hex = Self.tints[c], held = fingers.values.contains { $0.col == c }
        let nudge = hint[c] < 0.7 ? sin(hint[c] / 0.7 * .pi * 2) * 0.24 * (1 - hint[c] / 0.7) : 0   // "이렇게 해 봐" 하고 살짝 움직여 보인다
        let v = clamp(val[c] + abs(nudge) - back[c].x * (held ? 0 : 1), -0.12, 1.12)
        let s = max(0.01, grow[c].x) * (held ? 1.05 : 1) * (1 + (hint[c] < 0.7 ? sin(hint[c] / 0.7 * .pi) * 0.05 : 0))
        var g = ctx; g.translateBy(x: x, y: cy); g.scaleBy(x: s, y: s)
        let cream: UInt32 = 0xfff6e2, groove = Qb.c(0xcdb78f)
        // 받침판(나사 둘)
        let plate = CGRect(x: -r * 1.06, y: -r * 1.06, width: r * 2.12, height: r * 2.12)
        g.volume(plate) { l in
            l.fill(Path(roundedRect: plate.offsetBy(dx: 0, dy: r * 0.06), cornerRadius: r * 0.42), with: .color(Qb.c(0xb58a58, 0.55)))
            Qb.solid(l, Path(roundedRect: plate, cornerRadius: r * 0.42), cream, shade: 0.5)
            if hint[c] < 0.7 || held { l.stroke(Path(roundedRect: plate.insetBy(dx: r * 0.04, dy: r * 0.04), cornerRadius: r * 0.4), with: .color(Qb.c(hex, 0.55)), lineWidth: r * 0.07) }
        }
        g.volume(plate) { l in
            switch kind[c] {
            case 0:     // 누름 단추: 통통한 반구
                let down = held || open[c] ? 0.04 : 0.2 - abs(nudge) * 0.6
                l.fill(ellipsePath(0, r * 0.14, r * 0.8, r * 0.8), with: .color(Qb.dark(hex, 0.35)))
                Qb.ball(l, 0, r * (0.14 - down), r * 0.8, hex)
                l.fill(ellipsePath(0, r * (0.14 - down), r * 0.3, r * 0.3), with: .color(.white.opacity(0.18)))
            case 1:     // 미닫이: 긴 홈과 굴러가는 손잡이
                let half = r * 0.84
                l.fill(Path(roundedRect: CGRect(x: -half, y: -r * 0.2, width: half * 2, height: r * 0.4), cornerRadius: r * 0.2), with: .color(groove))
                for j in 0..<3 {                               // 가는 방향을 알려 주는 꺾쇠
                    let ax = -half * 0.1 + Double(j) * r * 0.34
                    l.stroke(Path { $0.move(to: CGPoint(x: ax, y: -r * 0.09)); $0.addLine(to: CGPoint(x: ax + r * 0.1, y: 0)); $0.addLine(to: CGPoint(x: ax, y: r * 0.09)) },
                             with: .color(.white.opacity(0.7)), style: StrokeStyle(lineWidth: r * 0.06, lineCap: .round, lineJoin: .round))
                }
                let kx = -half + r * 0.42 + v * (half * 2 - r * 0.84)
                l.fill(ellipsePath(kx, r * 0.07, r * 0.46, r * 0.46), with: .color(Qb.dark(hex, 0.35)))
                Qb.ball(l, kx, 0, r * 0.46, hex)
                l.fill(ellipsePath(kx, 0, r * 0.16, r * 0.16), with: .color(Qb.c(cream, 0.9)))
            case 2:     // 다이얼: 톱니 달린 손잡이와 눈금
                for j in 0..<10 { let a = Double(j) / 10 * TAU - .pi / 2; l.fill(ellipsePath(cos(a) * r * 0.9, sin(a) * r * 0.9, r * 0.045, r * 0.045), with: .color(j <= Int(v * 9.5) && v > 0.02 ? Qb.c(hex) : groove)) }
                var d = l; d.rotate(by: .radians(v * 2.6 - 1.3))
                for j in 0..<10 { let a = Double(j) / 10 * TAU; d.fill(ellipsePath(cos(a) * r * 0.62, sin(a) * r * 0.62 + r * 0.05, r * 0.15, r * 0.15), with: .color(Qb.dark(hex, 0.3))) }
                for j in 0..<10 { let a = Double(j) / 10 * TAU; d.fill(ellipsePath(cos(a) * r * 0.62, sin(a) * r * 0.62, r * 0.15, r * 0.15), with: .color(Qb.c(hex))) }
                Qb.ball(l, 0, 0, r * 0.64, hex, shine: false)
                d.fill(Path(roundedRect: CGRect(x: -r * 0.09, y: -r * 0.6, width: r * 0.18, height: r * 0.5), cornerRadius: r * 0.09), with: .color(Qb.c(cream)))
                d.fill(ellipsePath(0, 0, r * 0.12, r * 0.12), with: .color(Qb.c(cream, 0.9)))
            case 3:     // 똑딱이: 위로 젖히는 넓적한 손잡이
                l.fill(Path(roundedRect: CGRect(x: -r * 0.5, y: -r * 0.84, width: r, height: r * 1.68), cornerRadius: r * 0.3), with: .color(groove))
                l.fill(Pen(g: l, k: r).path([(-0.14, -0.6), (0, -0.74), (0.14, -0.6)]), with: .color(.white.opacity(0.75)))
                let ky = r * 0.36 - v * r * 0.72
                let knob = CGRect(x: -r * 0.6, y: ky - r * 0.36, width: r * 1.2, height: r * 0.72)
                l.fill(Path(roundedRect: knob.offsetBy(dx: 0, dy: r * 0.08), cornerRadius: r * 0.26), with: .color(Qb.dark(hex, 0.35)))
                Qb.box(l, knob, r * 0.26, hex)
                for j in -1...1 { l.fill(Path(roundedRect: CGRect(x: -r * 0.3, y: ky + Double(j) * r * 0.15 - r * 0.03, width: r * 0.6, height: r * 0.06), cornerRadius: r * 0.03), with: .color(.white.opacity(0.45))) }
            default:    // 당김 고리: 줄 끝에 달린 큰 고리
                let ky = -r * 0.12 + v * r * 0.6
                Qb.box(l, CGRect(x: -r * 0.42, y: -r * 0.9, width: r * 0.84, height: r * 0.26), r * 0.13, 0xcfa96a)
                l.stroke(Path { $0.move(to: CGPoint(x: 0, y: -r * 0.72)); $0.addLine(to: CGPoint(x: 0, y: ky - r * 0.1)) }, with: .color(Qb.c(0x8a6a4a)), style: StrokeStyle(lineWidth: r * 0.09, lineCap: .round))
                Qb.ball(l, 0, ky - r * 0.1, r * 0.11, Qb.mustard, shine: false)
                l.stroke(ellipsePath(0, ky + r * 0.36, r * 0.36, r * 0.36), with: .color(Qb.dark(hex, 0.3)), lineWidth: r * 0.2)
                l.stroke(ellipsePath(-r * 0.015, ky + r * 0.34, r * 0.36, r * 0.36), with: .color(Qb.c(hex)), lineWidth: r * 0.15)
                l.stroke(Path { $0.addArc(center: CGPoint(x: 0, y: ky + r * 0.34), radius: r * 0.38, startAngle: .degrees(205), endAngle: .degrees(250), clockwise: false) }, with: .color(.white.opacity(0.55)), style: StrokeStyle(lineWidth: r * 0.05, lineCap: .round))
            }
        }
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        guard W > 0 else { return }
        switch phase {
        case .began:
            idle = 0
            guard let c = cellAt(p), boardR.insetBy(dx: -8, dy: -8).contains(p) else {
                S.tick(0); Haptic.buzz(3); sparks.add(0, p.x, p.y, vy: -120, life: 0.6, size: 0.7); return
            }
            if p.y < cell(c).y + ch * 0.59 {                 // 문
                if open[c], doneT < 0 { open[c] = false; S.thock(); Haptic.buzz(6) }
                else { S.knock(.wood, 0.45); Haptic.buzz(4); hint[c] = 0; knock[c] = 0 }     // 닫힌 문은 똑똑, 밑의 장치가 "여기야" 한다
                return
            }
            guard shuffled else { return }
            fingers[id] = Finger(col: c, start: p, last: p)
            S.tick(kind[c] + 1); Haptic.buzz(4)
            if open[c] { bounce[c] = 0; voice(pet[c]); sparks.hearts(cell(c).x, doorY(c) + dh * 0.2, n: 1) }      // 이미 나와 있으면 한 번 더 폴짝 운다
            else if kind[c] == 0 { val[c] = 1; activate(c) }
        case .moved:
            guard var f = fingers[id] else { return }
            let c = f.col, x = cell(c).x, cy = ctrlY(c), before = Int(val[c] * 6)
            f.travel += hypot(p.x - f.last.x, p.y - f.last.y)
            if !open[c] {
                switch kind[c] {
                case 1: val[c] = clamp(val[c] + (p.x - f.last.x) / (cr * 1.0), 0, 1)
                case 2:
                    if hypot(p.x - x, p.y - cy) > 10, hypot(f.last.x - x, f.last.y - cy) > 10 {
                        var da = atan2(p.y - cy, p.x - x) - atan2(f.last.y - cy, f.last.x - x)
                        if da > .pi { da -= TAU } else if da < -.pi { da += TAU }
                        val[c] = clamp(val[c] + abs(da) / 2.2, 0, 1)
                    }
                case 3: val[c] = clamp((f.start.y - p.y) / (cr * 0.7), 0, 1)
                case 4: val[c] = clamp((p.y - f.start.y) / (cr * 0.9), 0, 1)
                default: break
                }
                if Int(val[c] * 6) != before { S.tick(Int(val[c] * 6)); if kind[c] == 2 { Haptic.buzz(3) } }
                if kind[c] != 0, val[c] >= (kind[c] == 1 ? 0.85 : 1) { activate(c) }
            }
            f.last = p; fingers[id] = f
        case .ended:
            guard let f = fingers.removeValue(forKey: id) else { return }
            if !open[f.col], f.travel < 8 { hint[f.col] = 0 }                 // 톡 치기만 했으면 어떻게 움직이는지 보여 준다
            else if !open[f.col], kind[f.col] != 0 { S.boing(PENTA[2], 0.25) }  // 다 못 움직이고 놓으면 통 하고 돌아간다
        }
    }
}

extension Play {
    static let popup = Play(id: "popup", name: "누르면 까꿍", hint: "누르고 밀고 돌리면 문이 열려요.", make: { PopupPlay() }) { g, t in
        // 지붕 얹은 작은 집: 한 칸은 열려 병아리가 까꿍, 밑에는 단추와 다이얼
        var roof = Path()
        roof.move(to: CGPoint(x: 10, y: 38)); roof.addQuadCurve(to: CGPoint(x: 50, y: 20), control: CGPoint(x: 30, y: 24)); roof.addQuadCurve(to: CGPoint(x: 90, y: 38), control: CGPoint(x: 70, y: 24)); roof.closeSubpath()
        Qb.solid(g, roof, 0xdf6f5c)
        g.fill(Path(roundedRect: CGRect(x: 15, y: 39, width: 70, height: 49), cornerRadius: 7), with: .color(Qb.dark(Qb.beech, 0.25)))
        Qb.box(g, CGRect(x: 15, y: 36, width: 70, height: 49), 7, 0xf1dcb4)
        let open = 0.5 - 0.5 * cos(t * 1.4)
        for (i, x) in [20.0, 53].enumerated() {
            let r = CGRect(x: x, y: 41, width: 27, height: 25)
            g.fill(Path(roundedRect: r.insetBy(dx: -1.5, dy: -1.5), cornerRadius: 8), with: .color(Qb.c(0xfffaf0)))
            if i == 1 { Qb.box(g, r, 7, Qb.sky); g.pen(66.5, 53, k: 5).star(0, 0, 1, Qb.c(0xfff6e0)); continue }
            g.fill(Path(roundedRect: r, cornerRadius: 7), with: .color(Qb.c(0x5a4f82)))
            var c = g; c.clip(to: Path(roundedRect: r, cornerRadius: 7))
            c.thing(.chick, 33.5, 66 + (1 - open) * 22 - abs(sin(t * 4)) * 3 * open, k: 11, t: t, shadow: false)
            let w = 27 * max(0.1, 1 - open * 0.9)
            Qb.box(g, CGRect(x: x, y: 41, width: w, height: 25), min(7, w / 2), Qb.coral)
        }
        Qb.ball(g, 33.5, 76, 5.5, Qb.coral)
        g.fill(ellipsePath(66.5, 76, 6, 6), with: .color(Qb.c(Qb.sky)))
        var d = g; d.translateBy(x: 66.5, y: 76); d.rotate(by: .radians(t * 1.2))
        d.fill(Path(roundedRect: CGRect(x: -1.2, y: -5.5, width: 2.4, height: 5), cornerRadius: 1.2), with: .color(.white))
    }
}
