import SwiftUI

/// 띠링 기타 — 줄을 튕기거나 손가락으로 죽 훑는다. 굵은 줄일수록 낮고 느리게 떤다.
/// 빈 바탕 위에 통통한 기타만 통째로 누워 있다.
final class GuitarModel: ObservableObject, ToyModel {
    private let notes = [130.81, 164.81, 196.0, 220.0, 261.63, 329.63]   // 도 미 솔 라 도 미: 아무렇게나 훑어도 어울린다
    private var amp = [Double](repeating: 0, count: 6)
    private var hitAt = [Double](repeating: 0, count: 6)
    private var prev: [Int: CGPoint] = [:]
    private var W = 0.0, H = 0.0, tall = false
    private var now = 0.0, demoT = 0.0, demoN = 0
    private var lastDate: Date?
    private var sparks = Sparks()
    private var rolls = Rolls()   // 화면이 돌면 기타가 제자리에서 한 바퀴 빙글 돈다(세로에서는 그림째 돌려 그리니 눕지 않는다)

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
    func tick(_ date: Date, _ size: CGSize) {
        W = Double(size.width); H = Double(size.height); tall = H > W
        now = CACurrentMediaTime()
        let dt = min(lastDate.map { date.timeIntervalSince($0) } ?? 1 / 60, 1 / 30)
        lastDate = date
        rolls.track(size, dt, [CGPoint(x: W / 2, y: H / 2)], r: min(W, H) / 2, lean: false)
        sparks.tick(dt)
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
    }

    private func ell(_ x: Double, _ y: Double, _ rx: Double, _ ry: Double, _ rot: Double = 0) -> Path { ellipsePath(x, y, rx, ry, rot).applying(xf) }
    private func box(_ x: Double, _ y: Double, _ bw: Double, _ bh: Double, _ r: Double) -> Path { Path(roundedRect: CGRect(x: x, y: y, width: bw, height: bh), cornerRadius: r).applying(xf) }

    func draw(_ base: GraphicsContext) {
        guard W > 0 else { return }
        Backdrops.plain(base, W, H, 0xe9d2a8)
        let ctx = rolls.on(base, 0)   // 기타 통째로 한 붓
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
        sparks.draw(base)
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        let q = local(p)
        let onGuitar = q.x > gx0 - gap && q.x < tail + gap
        switch phase {
        case .began:
            prev[id] = q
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
/// 빈 바탕 위에 북과 심벌만 놓여 있다. 아이패드에서는 북과 심벌이 하나씩 더 있다.
final class DrumModel: ObservableObject, ToyModel {
    /// kind: 0 큰 북, 1 작은 북, 2 심벌, 3 탐탐, 4 하이햇
    private struct Pad { let kind: Int; var x = 0.0, y = 0.0, r = 0.0, kick = 0.0, hx = 0.0, hy = 0.0, age = 9.0 }
    private var pads = [Pad(kind: 0), Pad(kind: 1), Pad(kind: 2)]
    private var W = 0.0, H = 0.0
    private var lastDate: Date?
    private var sparks = Sparks()
    private var demoT = 0.0, demoN = 0
    private var floorY = 0.0
    private var rolls = Rolls()

    private func ry(_ p: Pad) -> Double { p.r * (p.kind == 2 || p.kind == 4 ? 0.6 : 0.8) }
    private func shell(_ p: Pad) -> Double { p.r * (p.kind == 0 ? 0.6 : 0.78) }

    func tick(_ date: Date, _ size: CGSize) {
        let w = Double(size.width), h = Double(size.height)
        if w != W || h != H {
            W = w; H = h
            let u = min(W, H)
            switch Ot.form(W, H) {
            case .tall:
                pads = [Pad(kind: 0, x: W * 0.5, y: H * 0.68, r: u * 0.36), Pad(kind: 1, x: W * 0.22, y: H * 0.45, r: u * 0.19), Pad(kind: 2, x: W * 0.79, y: H * 0.4, r: u * 0.185)]
                floorY = H * 0.33
            case .wide:
                pads = [Pad(kind: 0, x: W * 0.3, y: H * 0.5, r: u * 0.31), Pad(kind: 1, x: W * 0.6, y: H * 0.6, r: u * 0.215), Pad(kind: 2, x: W * 0.84, y: H * 0.4, r: u * 0.2)]
                floorY = H * 0.28
            case .pad:
                let cx = W / 2, by = H * 0.67
                pads = [Pad(kind: 0, x: cx, y: by + 40, r: 168), Pad(kind: 1, x: cx - 250, y: by - 130, r: 112), Pad(kind: 3, x: cx + 250, y: by - 130, r: 104),
                        Pad(kind: 2, x: cx - 330, y: by - 400, r: 100), Pad(kind: 4, x: cx + 330, y: by - 390, r: 88)]
                floorY = by - 330
            }
        }
        let dt = min(lastDate.map { date.timeIntervalSince($0) } ?? 1 / 60, 1 / 30)
        lastDate = date
        sparks.tick(dt)
        rolls.track(size, dt, pads.map { CGPoint(x: $0.x, y: $0.y) }, r: pads.first?.r ?? 60)
        for i in pads.indices { pads[i].kick *= pow(0.004, dt); pads[i].age += dt }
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
        Backdrops.plain(ctx, W, H, 0xf8e0d2)
        for i in pads.indices.sorted(by: { pads[$0].y + shell(pads[$0]) < pads[$1].y + shell(pads[$1]) }) {
            let p = pads[i], g = rolls.on(ctx, i)
            if p.kind == 2 || p.kind == 4 { cymbal(g, p) } else { drum(g, p) }
        }
        sparks.draw(ctx)
    }

    private func strike(_ i: Int, _ x: Double, _ y: Double) {
        let q = hypot((x - pads[i].x) / pads[i].r, (y - pads[i].y) / ry(pads[i]))
        pads[i].kick = 1; pads[i].age = 0; pads[i].hx = x; pads[i].hy = y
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
