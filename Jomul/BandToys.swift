import SwiftUI

/// 띠링 기타 — 줄을 튕기거나 손가락으로 죽 훑는다. 굵은 줄일수록 낮고 느리게 떤다.
/// 음악 방 깔개 위에 통통한 기타가 통째로 누워 있고, 곁에 앉은 고양이가 손가락을 따라 보다가 주르륵 훑으면 폴짝 뛴다.
final class GuitarModel: ObservableObject, ToyModel {
    private let notes = [130.81, 164.81, 196.0, 220.0, 261.63, 329.63]   // 도 미 솔 라 도 미: 아무렇게나 훑어도 어울린다
    private var amp = [Double](repeating: 0, count: 6)
    private var hitAt = [Double](repeating: 0, count: 6)
    private var prev: [Int: CGPoint] = [:]
    private var W = 0.0, H = 0.0, tall = false
    private var form = OtForm.tall
    private var now = 0.0, T = 0.0, run = 0.0, demoT = 0.0, demoN = 0
    private var lastDate: Date?
    private var pal = QeFriend(.cat, tint: .sky, scarf: true), pal2 = QeFriend(.bear, tint: .coral, scarf: true)
    private var sparks = Sparks()

    // 세로로 들면 그림 전체를 90도 돌려서 줄이 길게 놓이게 한다(빛과 그림자는 돌리지 않으려고, 길을 화면 좌표로 옮겨서 그린다)
    private var w: Double { tall ? H : W }
    private var h: Double { tall ? W : H }
    private var gap: Double { clamp(h * 0.082, 28, 46) }                 // 줄 사이. 아이패드에서도 손가락 너비를 넘지 않는다
    private var len: Double { min(w * 0.96, gap * 25) }
    private var gx0: Double { (w - len) / 2 }
    private var tail: Double { gx0 + len }
    private var mid: Double { h / 2 }
    private var cxL: Double { tail - gap * 4.7 }                         // 아래 울림통 가운데
    private var cxU: Double { cxL - gap * 5.3 }                          // 위 울림통 가운데
    private var nutX: Double { gx0 + gap * 3.3 }
    private var holeX: Double { cxL - gap * 3.0 }
    private var bridgeX: Double { cxL + gap * 1.6 }
    private func stringY(_ i: Int) -> Double { mid + (Double(i) - 2.5) * gap }
    private func local(_ p: CGPoint) -> CGPoint { tall ? CGPoint(x: p.y, y: W - p.x) : p }
    private func screen(_ x: Double, _ y: Double) -> CGPoint { tall ? CGPoint(x: W - y, y: x) : CGPoint(x: x, y: y) }
    private var xf: CGAffineTransform { tall ? CGAffineTransform(a: 0, b: 1, c: -1, d: 0, tx: W, ty: 0) : .identity }
    private var palK: Double { form == .pad ? 46 : gap * 0.95 }
    /// 친구가 앉는 자리(화면 좌표의 발밑): 목 옆 빈 곳
    private var palAt: CGPoint {
        switch form {
        case .wide: return CGPoint(x: nutX + gap * 2.4, y: H - 10)
        case .tall: return CGPoint(x: gap * 1.55, y: nutX + gap * 4.6)
        case .pad: return tall ? CGPoint(x: W / 2 - gap * 3.1 - 150, y: nutX + gap * 4.5) : CGPoint(x: nutX + gap * 3, y: mid + gap * 3.1 + 190)
        }
    }
    private var pal2At: CGPoint { tall ? CGPoint(x: W - palAt.x, y: palAt.y + 170) : CGPoint(x: palAt.x + 200, y: mid - gap * 3.1 - 40) }

    func tick(_ date: Date, _ size: CGSize) {
        W = Double(size.width); H = Double(size.height); tall = H > W; form = Ot.form(W, H)
        now = CACurrentMediaTime()
        let dt = min(lastDate.map { date.timeIntervalSince($0) } ?? 1 / 60, 1 / 30)
        lastDate = date
        T += dt; pal.tick(dt); pal2.tick(dt); sparks.tick(dt); run = max(0, run - dt * 2.5)
        if Ot.demo > 0 {                                         // (확인용) 줄을 차례로 튕긴다
            demoT += dt
            if demoT > 0.6 + Double(demoN) * 0.16, demoN < 18 { pluck(demoN % 6, 0.9); demoN += 1 }
        }
    }

    private func pluck(_ i: Int, _ v: Double) {
        guard now - hitAt[i] > 0.04 else { return }
        amp[i] = clamp(v, 0.25, 1); hitAt[i] = now
        S.pluck(notes[i], clamp(v, 0.25, 1))
        Haptic.buzz(i < 2 ? 8 : 4)
        let s = screen(holeX + Double.random(in: -gap...gap), stringY(i))
        sparks.add(5, s.x, s.y, vx: Double.random(in: -40...40), vy: -80, life: 1.1)
        run += 1
        if run > 5.5 { run = 0; pal.cheer(); pal2.cheer() }
    }

    private func ell(_ x: Double, _ y: Double, _ rx: Double, _ ry: Double, _ rot: Double = 0) -> Path { ellipsePath(x, y, rx, ry, rot).applying(xf) }
    private func box(_ x: Double, _ y: Double, _ bw: Double, _ bh: Double, _ r: Double) -> Path { Path(roundedRect: CGRect(x: x, y: y, width: bw, height: bh), cornerRadius: r).applying(xf) }

    private func room(_ ctx: GraphicsContext) {
        Ot.floorTop(ctx, W, H, base: 0xe9d2a8, step: form == .pad ? 86 : 70)
        let half = min(h * 0.47, gap * 5.3 + 86)
        Ot.mat(ctx, CGRect(x: gx0 + gap * 1.6, y: mid - half, width: len - gap * 1.0, height: half * 2).applying(xf), 0x7fb3cf)
        // 악보와 마라카스(목 건너편)
        let s = tall ? CGPoint(x: W - palAt.x - (form == .pad ? 30 : 0), y: palAt.y - gap * 2.2) : CGPoint(x: palAt.x + gap * 0.4, y: mid - gap * 3.1 - (form == .pad ? 120 : gap * 1.5))
        var sheet = ctx
        sheet.translateBy(x: s.x, y: s.y); sheet.rotate(by: .radians(tall ? 0.12 : -0.08))
        let pk = form == .pad ? 1.5 : 1.0, page = CGRect(x: -30 * pk, y: -38 * pk, width: 60 * pk, height: 76 * pk)
        sheet.volume(page) { l in
            l.fill(Path(roundedRect: page, cornerRadius: 5), with: .color(Qb.c(0xfffaf0)))
            for j in 0..<4 { l.fill(Path(roundedRect: CGRect(x: -22 * pk, y: (-26 + Double(j) * 15) * pk, width: 44 * pk, height: 3), cornerRadius: 1.5), with: .color(Qb.c(Qb.ink, 0.18))) }
            for (j, q) in [(-12.0, -22.0), (4.0, -9.0), (-4.0, 8.0), (12.0, 20.0)].enumerated() { l.fill(ellipsePath(q.0 * pk, q.1 * pk, 5 * pk, 4 * pk, -0.4), with: .color(Qb.c([Qb.coral, Qb.sky, Qb.sage, Qb.plum][j]))) }
        }
        if form == .pad {
            let c = tall ? [CGPoint(x: W * 0.12, y: H * 0.86), CGPoint(x: W * 0.88, y: H * 0.8)] : [CGPoint(x: W * 0.9, y: H * 0.16), CGPoint(x: W * 0.93, y: H * 0.9)]
            Qb.knick(ctx, 2, c[0].x, c[0].y, k: 66, T: T); Qb.knick(ctx, 3, c[1].x, c[1].y, k: 54, T: T)
        }
        if form != .wide {
            let m = form == .pad ? CGPoint(x: palAt.x + (tall ? -10 : 150), y: palAt.y + (tall ? 110 : -20)) : CGPoint(x: s.x + 4, y: s.y + 96)
            for (j, a) in [-0.5, 0.45].enumerated() {
                var g = ctx
                g.translateBy(x: m.x + Double(j) * 22 * pk, y: m.y); g.rotate(by: .radians(a))
                g.volume(CGRect(x: -16 * pk, y: -30 * pk, width: 32 * pk, height: 70 * pk)) { l in
                    l.fill(Path(roundedRect: CGRect(x: -3.5 * pk, y: 0, width: 7 * pk, height: 36 * pk), cornerRadius: 3.5 * pk), with: .color(Qb.c(Qb.beech)))
                    Qb.ball(l, 0, -10 * pk, 15 * pk, j == 0 ? Qb.coral : Qb.mustard)
                    l.fill(Path(CGRect(x: -15 * pk, y: -12 * pk, width: 30 * pk, height: 4 * pk)), with: .color(.white.opacity(0.6)))
                }
            }
        }
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        room(ctx)
        let neckH = gap * 6.0
        // 몸통 길(위·아래 울림통과 허리)
        var body = Path()
        body.addPath(ellipsePath(cxU, mid, gap * 3.7, gap * 4.3)); body.addPath(ellipsePath(cxL, mid, gap * 4.7, gap * 5.3)); body.addPath(ellipsePath((cxU + cxL) / 2, mid, gap * 3.0, gap * 3.7))
        body = body.applying(xf)
        let neck = box(nutX - gap * 0.3, mid - neckH / 2, cxU - nutX + gap * 1.2, neckH, gap * 0.3)
        var headP = Path()
        headP.move(to: CGPoint(x: nutX, y: mid - neckH / 2)); headP.addLine(to: CGPoint(x: gx0 + gap * 0.6, y: mid - gap * 3.3))
        headP.addQuadCurve(to: CGPoint(x: gx0 + gap * 0.6, y: mid + gap * 3.3), control: CGPoint(x: gx0 - gap * 0.6, y: mid))
        headP.addLine(to: CGPoint(x: nutX, y: mid + neckH / 2)); headP.closeSubpath()
        let head = headP.applying(xf)
        // 바닥에 지는 그림자
        for p in [body, neck, head] { ctx.fill(p.offsetBy(dx: 5, dy: 9), with: .color(Qb.c(0x3a2640, 0.16))) }
        // 줄감개
        for j in 0..<3 {
            for s in [-1.0, 1.0] {
                let px = gx0 + gap * (0.85 + Double(j) * 0.88), py = mid + s * gap * 3.72
                ctx.fill(box(px - gap * 0.12, min(py, py - s * gap * 0.5), gap * 0.24, gap * 0.5, 2), with: .color(Qb.c(0xb9c0c8)))
                let knob = ell(px, py + s * gap * 0.12, gap * 0.3, gap * 0.25)
                ctx.fill(knob.offsetBy(dx: 0, dy: 3), with: .color(Qb.dark(Qb.cream, 0.35))); ctx.fill(knob, with: .color(Qb.c(Qb.cream)))
            }
        }
        Qb.solid(ctx, head, 0x8a5f3c)
        for j in 0..<6 { ctx.fill(ell(gx0 + gap * (0.85 + Double(j < 3 ? j : 5 - j) * 0.88), stringY(j) * 0.8 + mid * 0.2, gap * 0.15, gap * 0.15), with: .color(Qb.c(0xd9dde2))) }
        // 목과 프렛
        Qb.solid(ctx, neck, 0x6e4a30, shade: 0.6)
        var fx = nutX + gap * 1.5, step = gap * 1.5, k = 0
        while fx < cxU - gap * 3.2 {
            ctx.fill(box(fx - 2.5, mid - neckH / 2 + 2, 5, neckH - 4, 2.5), with: .color(Qb.c(0xe9dcc0)))
            if k % 2 == 0 { ctx.fill(ell(fx - step / 2, mid, gap * 0.2, gap * 0.2), with: .color(Qb.c(0xf3e6c8, 0.9))) }
            step *= 0.93; fx += step; k += 1
        }
        ctx.fill(box(nutX - gap * 0.16, mid - neckH / 2 - 2, gap * 0.32, neckH + 4, 4), with: .color(Qb.c(Qb.cream)))
        // 몸통
        ctx.stroke(body, with: .color(Qb.c(0xb9804a)), lineWidth: 9)
        Qb.solid(ctx, body, 0xecc487, shade: 0.7)
        var inb = ctx
        inb.clip(to: body)
        for j in 0..<5 {                                         // 나뭇결
            let y = mid + (Double(j) - 2) * gap * 2.1
            var p = Path()
            p.move(to: CGPoint(x: cxU - gap * 4, y: y)); p.addQuadCurve(to: CGPoint(x: tail, y: y + gap * 0.3), control: CGPoint(x: cxL - gap * 2, y: y - gap * 0.5))
            inb.stroke(p.applying(xf), with: .color(Qb.c(0xb9804a, 0.16)), lineWidth: 3)
        }
        ctx.fill(ell(holeX + gap * 1.5, mid + gap * 2.5, gap * 2.0, gap * 1.15, 0.5), with: .color(Qb.c(Qb.coral, 0.92)))
        ctx.stroke(ell(holeX, mid, gap * 2.05, gap * 2.05), with: .color(Qb.c(Qb.coral)), lineWidth: 6)
        ctx.stroke(ell(holeX, mid, gap * 2.3, gap * 2.3), with: .color(Qb.c(Qb.cream, 0.8)), lineWidth: 2.5)
        let hole = ell(holeX, mid, gap * 1.75, gap * 1.75)
        ctx.fill(hole, with: .color(Qb.c(0x4a3120)))
        var hc = ctx; hc.clip(to: hole)
        hc.fill(hole.offsetBy(dx: 0, dy: 8), with: .color(Qb.c(0x6e4a30)))
        Qb.solid(ctx, box(bridgeX - gap * 0.4, mid - gap * 3.1, gap * 0.8, gap * 6.2, gap * 0.3), 0x6e4a30)
        for i in 0..<6 { ctx.fill(ell(bridgeX + gap * 0.12, stringY(i), 3.5, 3.5), with: .color(Qb.c(Qb.cream))) }
        // 줄: 튕긴 세기만큼 떨다가 잦아든다
        for i in 0..<6 {
            let age = now - hitAt[i], a = amp[i] * exp(-age * 3.2) * gap * 0.3
            let wob = a * sin(age * (60 - Double(i) * 6))
            let y = stringY(i), thick = 5.6 - Double(i) * 0.62
            func line(_ off: Double) -> Path {
                var p = Path()
                p.move(to: CGPoint(x: nutX, y: y))
                p.addQuadCurve(to: CGPoint(x: bridgeX, y: y), control: CGPoint(x: (nutX + bridgeX) / 2, y: y + off * 2))
                return p.applying(xf)
            }
            let c = i < 3 ? Color(hex: 0xe2b867) : Color(hex: 0xfbf6ea)
            if a > 0.6 { for s in [-1.0, 1.0] { ctx.stroke(line(a * s), with: .color(c.opacity(0.28)), style: StrokeStyle(lineWidth: thick, lineCap: .round)) } }
            ctx.stroke(line(wob).offsetBy(dx: 2, dy: 4), with: .color(Qb.c(0x3a2640, 0.2)), style: StrokeStyle(lineWidth: thick, lineCap: .round))
            ctx.stroke(line(wob), with: .color(c), style: StrokeStyle(lineWidth: thick, lineCap: .round))
            ctx.stroke(line(wob).offsetBy(dx: tall ? -1 : 0, dy: tall ? 0 : -1), with: .color(.white.opacity(0.45)), style: StrokeStyle(lineWidth: thick * 0.3, lineCap: .round))
        }
        // 친구: 방석에 앉아 듣는다
        let p = palAt
        Qb.rug(ctx, p.x, p.y - palK * 0.05, palK * 1.35, palK * 0.42, Qb.coral)
        pal.draw(ctx, p.x, p.y - palK * 0.1, k: palK, shadow: false)
        if form == .pad {
            let q = pal2At
            Qb.rug(ctx, q.x, q.y - palK * 0.05, palK * 1.35, palK * 0.42, Qb.sage)
            pal2.draw(ctx, q.x, q.y - palK * 0.1, k: palK, shadow: false)
        }
        sparks.draw(ctx)
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        let q = local(p)
        pal.watch(p.x, p.y, from: palAt.x, palAt.y, k: palK); pal2.watch(p.x, p.y, from: pal2At.x, pal2At.y, k: palK)
        let onGuitar = q.x > gx0 - gap && q.x < tail + gap
        switch phase {
        case .began:
            prev[id] = q
            if hypot(p.x - palAt.x, p.y - (palAt.y - palK * 1.3)) < palK * 1.7 { pal.cheer(); S.mew(); Haptic.buzz(5); return }
            let i = Int(((q.y - h / 2) / gap + 2.5).rounded())
            if onGuitar, i >= 0, i < 6, abs(q.y - stringY(i)) < gap * 0.48 { pluck(i, 0.8) }
        case .moved:
            guard let last = prev[id] else { return }
            prev[id] = q
            guard onGuitar else { return }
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
            .background(Color(hex: 0xe9d2a8))
            .accessibilityElement()
            .accessibilityLabel("띠링 기타. 줄을 튕겨 보세요.")
    }
}

/// 둥둥 북 — 큰 북은 낮게, 작은 북은 높게 운다. 가운데와 가장자리 소리도 다르다.
/// 음악 방 깔개 위에 북과 심벌이 놓여 있고, 뒤에 앉은 곰이 북채를 들고 박자에 맞춰 들썩인다. 아이패드에서는 북과 심벌이 하나씩 더 있다.
final class DrumModel: ObservableObject, ToyModel {
    /// kind: 0 큰 북, 1 작은 북, 2 심벌, 3 탐탐, 4 하이햇
    private struct Pad { let kind: Int; var x = 0.0, y = 0.0, r = 0.0, kick = 0.0, hx = 0.0, hy = 0.0, age = 9.0 }
    private var pads = [Pad(kind: 0), Pad(kind: 1), Pad(kind: 2)]
    private var W = 0.0, H = 0.0, T = 0.0
    private var form = OtForm.tall
    private var lastDate: Date?
    private var pal = QeFriend(.bear, tint: .sky, scarf: true), pal2 = QeFriend(.bunny, tint: .coral, scarf: true)
    private var sparks = Sparks()
    private var beat = [0.0, 0.0], demoT = 0.0, demoN = 0
    private var floorY = 0.0, palAt = CGPoint.zero, palK = 30.0

    private func ry(_ p: Pad) -> Double { p.r * (p.kind == 2 || p.kind == 4 ? 0.6 : 0.8) }
    private func shell(_ p: Pad) -> Double { p.r * (p.kind == 0 ? 0.6 : 0.78) }

    func tick(_ date: Date, _ size: CGSize) {
        let w = Double(size.width), h = Double(size.height)
        if w != W || h != H {
            W = w; H = h; form = Ot.form(W, H)
            let u = min(W, H)
            switch form {
            case .tall:
                pads = [Pad(kind: 0, x: W * 0.5, y: H * 0.68, r: u * 0.36), Pad(kind: 1, x: W * 0.22, y: H * 0.45, r: u * 0.19), Pad(kind: 2, x: W * 0.79, y: H * 0.4, r: u * 0.185)]
                floorY = H * 0.33; palAt = CGPoint(x: W * 0.5, y: H * 0.43); palK = 32
            case .wide:
                pads = [Pad(kind: 0, x: W * 0.3, y: H * 0.5, r: u * 0.31), Pad(kind: 1, x: W * 0.6, y: H * 0.6, r: u * 0.215), Pad(kind: 2, x: W * 0.84, y: H * 0.4, r: u * 0.2)]
                floorY = H * 0.28; palAt = CGPoint(x: W * 0.56, y: H * 0.4); palK = 30
            case .pad:
                let cx = W / 2, by = H * 0.67
                pads = [Pad(kind: 0, x: cx, y: by + 40, r: 168), Pad(kind: 1, x: cx - 250, y: by - 130, r: 112), Pad(kind: 3, x: cx + 250, y: by - 130, r: 104),
                        Pad(kind: 2, x: cx - 330, y: by - 400, r: 100), Pad(kind: 4, x: cx + 330, y: by - 390, r: 88)]
                floorY = by - 330; palAt = CGPoint(x: cx, y: by - 215); palK = 48
            }
        }
        let dt = min(lastDate.map { date.timeIntervalSince($0) } ?? 1 / 60, 1 / 30)
        lastDate = date
        T += dt; pal.tick(dt); pal2.tick(dt); sparks.tick(dt)
        for i in pads.indices { pads[i].kick *= pow(0.004, dt); pads[i].age += dt }
        for i in 0..<2 { beat[i] *= pow(0.02, dt) }
        if Ot.demo > 0 {                                         // (확인용) 차례로 두드린다
            demoT += dt
            if demoT > 0.5 + Double(demoN) * 0.3, demoN < 14 { let p = pads[demoN % pads.count]; strike(demoN % pads.count, p.x + p.r * 0.2, p.y); demoN += 1 }
        }
    }

    private func bowl(_ x: Double, _ y: Double, _ r: Double, _ ry: Double, _ hs: Double) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: x - r, y: y)); p.addLine(to: CGPoint(x: x - r, y: y + hs))
        for j in 1...16 { let a = Double.pi * (1 - Double(j) / 16); p.addLine(to: CGPoint(x: x + cos(a) * r, y: y + hs + sin(a) * ry)) }
        p.addLine(to: CGPoint(x: x + r, y: y)); p.closeSubpath()
        return p
    }

    private func room(_ ctx: GraphicsContext) {
        Qb.room(ctx, W, H, wall: 0xf8e0d2, floor: 0xe6c79a, floorY: floorY, pattern: 3)
        switch form {
        case .tall:
            Qb.bunting(ctx, CGPoint(x: -10, y: H * 0.1), CGPoint(x: W + 10, y: H * 0.1), sag: 26, n: 9, size: 24, T: T)
            Qb.window(ctx, CGRect(x: W * 0.1, y: H * 0.15, width: W * 0.3, height: H * 0.13), T: T, curtain: Qb.sage)
            Qb.picture(ctx, CGRect(x: W * 0.66, y: H * 0.16, width: W * 0.22, height: W * 0.19), 0, T: T)
        case .wide:
            Qb.bunting(ctx, CGPoint(x: -10, y: 4), CGPoint(x: W + 10, y: 4), sag: 22, n: 13, size: 22, T: T)
            Qb.window(ctx, CGRect(x: W * 0.52, y: H * 0.07, width: W * 0.1, height: H * 0.17), T: T, curtain: Qb.sage)
        case .pad:
            Qb.bunting(ctx, CGPoint(x: -20, y: H * 0.05), CGPoint(x: W + 20, y: H * 0.05), sag: 48, n: 15, size: 30, T: T)
            Qb.window(ctx, CGRect(x: W * 0.5 - 150, y: H * 0.09, width: 300, height: 220), T: T, curtain: Qb.sage)
            Qb.picture(ctx, CGRect(x: W * 0.08, y: H * 0.1, width: 130, height: 110), 0, T: T)
            Qb.picture(ctx, CGRect(x: W * 0.8, y: H * 0.1, width: 120, height: 140), 4, T: T)
            Qb.plant(ctx, W * 0.06, floorY + 80, k: 84, T: T)
        }
        // 깔개: 북이 놓인 자리를 다 덮는다
        var x0 = W, x1 = 0.0, y0 = H, y1 = 0.0
        for p in pads where p.kind != 2 && p.kind != 4 { x0 = min(x0, p.x - p.r); x1 = max(x1, p.x + p.r); y0 = min(y0, p.y + shell(p) * 0.4); y1 = max(y1, p.y + shell(p) + ry(p)) }
        Qb.rug(ctx, (x0 + x1) / 2, (y0 + y1) / 2 + 14, (x1 - x0) * 0.6, (y1 - y0) * 0.56, Qb.plum)
    }

    private func drum(_ ctx: GraphicsContext, _ p: Pad) {
        let r = p.r, ey = ry(p), hs = shell(p), tint = [Qb.coral, Qb.sky, 0, Qb.sage][min(p.kind, 3)]
        Qb.shadow(ctx, p.x, p.y + hs + ey * 0.82, r * 1.12, o: 0.2)
        var g = ctx
        let sq = Qe.squash(p.age, amp: 0.05), base = p.y + hs + ey
        g.translateBy(x: p.x, y: base); g.scaleBy(x: 1 - sq, y: 1 + sq); g.translateBy(x: -p.x, y: -base)
        let side = bowl(p.x, p.y, r, ey, hs)
        g.volume(side.boundingRect.insetBy(dx: 0, dy: -ey)) { l in
            Qb.solid(l, side, tint)
            var c = l
            c.clip(to: side)
            for a in [-1.15, -0.6, 0.0, 0.6, 1.15] {            // 조임쇠
                let lx = p.x + sin(a) * r * 0.97, ly = p.y + cos(a) * ey
                c.fill(Path(roundedRect: CGRect(x: lx - 5, y: ly + hs * 0.2, width: 10, height: hs * 0.62), cornerRadius: 5), with: .color(Qb.c(Qb.cream, 0.95)))
            }
            c.stroke(bowl(p.x, p.y - 6, r, ey, hs), with: .color(Qb.dark(tint, 0.3)), lineWidth: 12)
            l.fill(ellipsePath(p.x, p.y, r, ey), with: .color(Qb.dark(tint, 0.26)))
            l.fill(ellipsePath(p.x, p.y - 2, r * 0.985, ey * 0.97), with: .color(Qb.lite(tint, 0.22)))
            let sr = r * 0.9 * (1 - p.kick * 0.03), skin = ellipsePath(p.x, p.y - 1, sr, sr * ey / r)
            l.fill(skin, with: .radialGradient(Gradient(colors: [Color(hex: 0xfffaf0), Color(hex: 0xf1e3c6)]), center: CGPoint(x: p.x - sr * 0.2, y: p.y - sr * 0.3), startRadius: 0, endRadius: sr * 1.2))
            var s = l
            s.clip(to: skin)
            s.fill(ellipsePath(p.x, p.y + 4, sr * 0.34, sr * 0.34 * ey / r), with: .color(Qb.c(0xe6d3ae, 0.5 + p.kick * 0.4)))
            // 친 자리에서 가죽이 떨리며 퍼지는 물결
            if p.age < 0.7 {
                for k in 0..<3 {
                    let rad = (p.age - Double(k) * 0.07) * r * 2.4
                    if rad > 0 { s.stroke(ellipsePath(p.hx, p.hy, rad, rad * ey / r), with: .color(Color(hex: 0x9a744a, opacity: 0.4 * (1 - p.age / 0.7))), lineWidth: 4) }
                }
            }
        }
    }

    private func cymbal(_ ctx: GraphicsContext, _ p: Pad) {
        let r = p.r, ey = ry(p), foot = max(p.y + r * 1.7, floorY + r * 0.5)
        Qb.shadow(ctx, p.x, foot + 4, r * 0.7, o: 0.14)
        var legs = Path()
        for s in [-1.0, 1.0] { legs.move(to: CGPoint(x: p.x, y: foot - r * 0.45)); legs.addLine(to: CGPoint(x: p.x + s * r * 0.55, y: foot)) }
        ctx.stroke(legs, with: .color(Qb.c(0x9aa3ab)), style: StrokeStyle(lineWidth: 6, lineCap: .round))
        ctx.fill(Path(roundedRect: CGRect(x: p.x - 3.5, y: p.y, width: 7, height: foot - p.y - 4), cornerRadius: 3.5), with: .color(Qb.c(0xb9c0c8)))
        let wob = sin(p.age * 26) * p.kick * 0.12
        for layer in 0..<(p.kind == 4 ? 2 : 1) {
            var g = ctx
            let dy = p.kind == 4 ? (layer == 0 ? ey * 0.34 * (1 - p.kick * 0.5) : 0) : 0
            g.translateBy(x: p.x, y: p.y + dy); g.rotate(by: .radians(layer == 0 ? wob : -wob * 0.6)); g.scaleBy(x: 1, y: 1 - p.kick * 0.08 * abs(sin(p.age * 26)))
            g.volume(CGRect(x: -r, y: -ey, width: r * 2, height: ey * 2)) { l in
                l.fill(ellipsePath(0, 5, r, ey), with: .color(Qb.c(0xb98a2a)))
                l.fill(ellipsePath(0, 0, r, ey), with: .radialGradient(Gradient(colors: [Color(hex: 0xfff0b8), Color(hex: 0xf0c552), Color(hex: 0xd9a436)]),
                                                                    center: CGPoint(x: -r * 0.3, y: -ey * 0.4), startRadius: r * 0.05, endRadius: r * 1.3))
                for k in [0.8, 0.58] { l.stroke(ellipsePath(0, 0, r * k, ey * k), with: .color(Qb.c(0xb98a2a, 0.3)), lineWidth: 3) }
                l.fill(ellipsePath(0, -ey * 0.06, r * 0.24, ey * 0.26), with: .color(Qb.c(0xe2b040)))
                l.fill(ellipsePath(-r * 0.4, -ey * 0.45, r * 0.26, ey * 0.12, -0.2), with: .color(.white.opacity(0.5)))
                Qb.ball(l, 0, -ey * 0.2, r * 0.075, Qb.coral, shine: false)
            }
        }
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        room(ctx)
        // 북 치는 곰: 손에 북채를 들고, 치는 쪽 팔을 번쩍 든다
        let aL = 0.9 + beat[0] * 1.3, aR = 0.9 + beat[1] * 1.3
        Qb.cushion(ctx, palAt.x, palAt.y + palK * 0.2, w: palK * 2.6, h: palK * 0.7, Qb.mustard)
        for (s, a) in [(-1.0, aL), (1.0, aR)] {
            let hnd = pal.hand(s, raise: a, at: palAt.x, palAt.y, k: palK)
            var st = ctx
            st.translateBy(x: hnd.x, y: hnd.y); st.rotate(by: .radians(s * (1.2 - a * 0.75)))
            st.fill(Path(roundedRect: CGRect(x: -3, y: -palK * 1.25, width: 6, height: palK * 1.45), cornerRadius: 3), with: .color(Qb.c(Qb.beech)))
            Qb.ball(st, 0, -palK * 1.25, palK * 0.17, Qb.cream, shine: false)
        }
        pal.draw(ctx, palAt.x, palAt.y, k: palK, armL: aL, armR: aR, shadow: false)
        if form == .pad { pal2.draw(ctx, W * 0.88, pads[0].y + 250, k: 42) }
        for p in pads.sorted(by: { $0.y + shell($0) < $1.y + shell($1) }) {
            if p.kind == 2 || p.kind == 4 { cymbal(ctx, p) } else { drum(ctx, p) }
        }
        sparks.draw(ctx)
    }

    private func strike(_ i: Int, _ x: Double, _ y: Double) {
        let q = hypot((x - pads[i].x) / pads[i].r, (y - pads[i].y) / ry(pads[i]))
        pads[i].kick = 1; pads[i].age = 0; pads[i].hx = x; pads[i].hy = y
        beat[x < palAt.x ? 0 : 1] = 1
        pal.watch(x, y, from: palAt.x, palAt.y, k: palK); pal2.cheer()
        let tint: [Color] = [.coral, .sky, .mustard, .sage, .mustard]
        for k in 0..<4 { sparks.add(0, x, y, vx: Double(k) * 90 - 135, vy: -200 - Double(k % 2) * 70, life: 0.6, c: tint[pads[i].kind], size: 0.8) }
        switch pads[i].kind {
        case 2: S.cymbal(0.9); Haptic.buzz(6)
        case 4: S.cymbal(0.45); S.tick(4); Haptic.buzz(5)
        default:
            if q > 0.86 { S.click(true); Haptic.buzz(4) }                       // 테두리: 딱
            else { S.drum([82.0, 165, 0, 123][pads[i].kind] * (1 + q * 0.45), 1); Haptic.buzz(pads[i].kind == 0 ? 12 : 8) }
        }
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        guard phase == .began else { return }
        let x = Double(p.x), y = Double(p.y)
        // 앞에 놓인 것부터 맞춰 본다
        for i in pads.indices.sorted(by: { pads[$0].y + shell(pads[$0]) > pads[$1].y + shell(pads[$1]) }) {
            let q = hypot((x - pads[i].x) / pads[i].r, (y - pads[i].y) / ry(pads[i]))
            guard q <= 1.04 else { continue }
            strike(i, x, y)
            return
        }
        if hypot(x - palAt.x, y - (palAt.y - palK * 1.3)) < palK * 1.7 { pal.cheer(); beat = [1, 1]; S.boing(PENTA[3], 0.4); Haptic.buzz(5) }
    }
}

struct DrumToy: View {
    let model: DrumModel
    var body: some View {
        ToyCanvas(model: model)
            .background(Color(hex: 0xf8e0d2))
            .accessibilityElement()
            .accessibilityLabel("둥둥 북. 북과 심벌을 두드려 보세요.")
    }
}
