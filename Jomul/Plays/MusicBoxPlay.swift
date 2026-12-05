import SwiftUI

/// 오르골: 뚜껑을 연 나무 상자 안에서 놋쇠 원통이 쉬지 않고 돈다(여덟 박 × 다섯 음). 원통을 누르면 그 자리에 핀이 꽂히거나 빠지고(밀면 이어서 꽂힌다),
/// 핀이 빗살에 닿을 때마다 빗살이 튕기며 소리가 난다. 손잡이 바퀴를 누르면 빠르기가 세 가지로 바뀌고, 빗자루 단추는 핀을 모두 쓸어 낸다.
/// 뚜껑 거울 앞에서는 발레리나가 노래에 맞춰 빙글빙글 돈다.
final class MusicBoxPlay: ToyModel {
    private static let tints: [UInt32] = [0xe8604a, 0xf5c93a, 0x4fb8a0, 0x4fa3dc, 0x9a7fd0]
    private static let speeds = [1.6, 2.6, 4.0]    // 1초에 지나가는 박
    private var clock = Clock(), sparks = Sparks()
    private var W = 0.0, H = 0.0
    private var big: Bool { Qd.big(W, H) }
    /// 장난감 칸: 아이패드에서는 상자가 손 크기 그대로 가운데 놓이고, 남는 자리는 방이 된다
    private var R: CGRect { big ? Qd.stage(W, H, maxW: 520, maxH: 860, at: 0.62) : CGRect(x: 0, y: 0, width: W, height: H) }
    private var u: Double { min(R.width, R.height) }
    private var tall: Bool { H > W || big }
    private func X(_ f: Double) -> Double { R.minX + R.width * f }
    private func Y(_ f: Double) -> Double { R.minY + R.height * f }
    private func rc(_ x: Double, _ y: Double, _ w: Double, _ h: Double) -> CGRect { CGRect(x: X(x), y: Y(y), width: R.width * w, height: R.height * h) }
    private var pins = [Bool](repeating: false, count: 40), hitT = [Double](repeating: 9, count: 40)
    private var flick = [Double](repeating: 9, count: 5)
    private var ph = 0.0, speed = 0, crankA = 0.0, spin = 0.0, crankT = 9.0, broomT = 9.0, twirl = 9.0, empty = 0.0
    private var fingers: [Int: (on: Bool, cell: Int, at: CGPoint)] = [:]
    // 자리: 상자, 원통(칸), 빗, 옆 단추들, 발레리나
    private var box: CGRect { tall ? rc(0.04, 0.385, 0.92, 0.56) : rc(0.2, 0.15, 0.775, 0.79) }
    private var G: CGRect { tall ? rc(0.1, 0.43, 0.61, 0.385) : rc(0.235, 0.215, 0.5, 0.66) }
    private var cw: Double { G.width / (tall ? 5 : 8) }
    private var ch: Double { G.height / (tall ? 8 : 5) }
    private var comb: Double { tall ? R.height * 0.085 : R.width * 0.07 }
    private var side: Double { tall ? X(0.845) : X(0.9) }
    private var crank: (y: Double, r: Double) { (tall ? G.midY : Y(0.38), min(u * 0.1, 44)) }
    private var broom: (y: Double, r: Double) { (tall ? G.minY + u * 0.09 : Y(0.74), clamp(u * 0.08, 30, 38)) }
    private var doll: (x: Double, y: Double, k: Double) { tall ? (X(0.5), Y(0.375), min(u * 0.16, R.height * 0.1)) : (X(0.1), Y(0.8), min(u * 0.15, R.width * 0.07)) }
    private var lid: CGRect { tall ? rc(0.07, 0.1, 0.86, 0.32) : rc(0.022, 0.16, 0.156, 0.56) }

    init() {
        for s in 0..<8 where s % 2 == 0 || Int.random(in: 0..<3) == 0 { pins[s * 5 + Int.random(in: 0..<5)] = true }   // 처음부터 노래가 흐르게
    }
    /// 박 s가 지금 원통에서 굴러간 만큼(0…8). 8에 닿는 순간 빗살을 튕긴다.
    private func roll(_ s: Int) -> Double { let q = (ph - Double(s) - 0.5).truncatingRemainder(dividingBy: 8); return q < 0 ? q + 8 : q }
    private func center(_ s: Int, _ p: Int) -> CGPoint {
        let q = roll(s)
        return tall ? CGPoint(x: G.minX + (Double(p) + 0.5) * cw, y: G.minY + q * ch) : CGPoint(x: G.minX + q * cw, y: G.minY + (Double(4 - p) + 0.5) * ch)
    }
    private func cell(_ pt: CGPoint) -> Int? {
        guard G.insetBy(dx: -8, dy: -8).contains(pt) else { return nil }
        let q = tall ? (pt.y - G.minY) / ch : (pt.x - G.minX) / cw
        let p = clamp(tall ? Int((pt.x - G.minX) / cw) : 4 - Int((pt.y - G.minY) / ch), 0, 4)
        let s = ((Int((ph - q - 0.5).rounded()) % 8) + 8) % 8
        return s * 5 + p
    }

    func tick(_ date: Date, _ size: CGSize) {
        W = size.width; H = size.height
        let dt = clock.step(date); sparks.tick(dt); crankT += dt; broomT += dt; twirl += dt
        for i in 0..<40 { hitT[i] += dt }
        for i in 0..<5 { flick[i] += dt }
        let any = pins.contains(true)
        empty = any ? 0 : empty + dt
        let v = Self.speeds[speed], before = ph
        ph += dt * v; crankA += dt * v * 1.4; spin += dt * v * (any ? 1.0 : 0.2) + (twirl < 0.8 ? dt * 14 * (1 - twirl / 0.8) : 0)
        for s in 0..<8 where before < Double(s) + 0.5 && ph >= Double(s) + 0.5 {
            for p in 0..<5 where pins[s * 5 + p] {
                S.glass(PENTA[p] * 2, 0.6); hitT[s * 5 + p] = 0; flick[p] = 0
                let t = toothTip(p)
                sparks.add(5, t.x, t.y, vx: Double.random(in: -20...20), vy: tall ? 30 : -50, life: 0.9, size: 0.8)
            }
        }
        if ph >= 8 { ph -= 8 }
    }
    private func toothTip(_ p: Int) -> CGPoint {
        tall ? CGPoint(x: G.minX + (Double(p) + 0.5) * cw, y: G.maxY + comb * 0.5) : CGPoint(x: G.maxX + comb * 0.5, y: G.minY + (Double(4 - p) + 0.5) * ch)
    }

    private func set(_ c: Int, _ on: Bool, _ at: CGPoint) {
        pins[c] = on; Haptic.buzz(4)
        if on { S.glass(PENTA[c % 5] * 2, 0.6); S.tick(c % 5); hitT[c] = 0; sparks.add(0, at.x, at.y, vy: -120, life: 0.5, c: Color(hex: Self.tints[c % 5]), size: 0.6) }
        else { S.thock(); sparks.add(6, at.x, at.y, vy: -30, life: 0.4, size: 0.6) }
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        switch phase {
        case .began:
            if hypot(p.x - side, p.y - broom.y) < broom.r * 1.3 {          // 빗자루: 모두 쓸어 내기
                broomT = 0; S.crunch(0.4); Haptic.buzz(7)
                for c in 0..<40 where pins[c] { let q = center(c / 5, c % 5); sparks.add(0, q.x, q.y, vx: Double.random(in: -160...160), vy: -220, c: Color(hex: Self.tints[c % 5])) }
                pins = [Bool](repeating: false, count: 40)
            } else if hypot(p.x - side, p.y - crank.y) < crank.r * 1.35 {  // 손잡이: 빠르기
                speed = (speed + 1) % 3; crankT = 0; S.click(true); Haptic.buzz(7)
                for j in 0...speed { DispatchQueue.main.asyncAfter(deadline: .now() + Double(j) * 0.09) { S.tick(j * 2) } }
            } else if let c = cell(p) { let on = !pins[c]; fingers[id] = (on, c, p); set(c, on, p) }
            else if lid.insetBy(dx: -10, dy: -10).contains(p) || hypot(p.x - doll.x, p.y - doll.y + doll.k) < doll.k * 1.6 {   // 발레리나: 팽그르르
                twirl = 0; S.bell(PENTA[7] * 2, 0.3); Haptic.buzz(5); sparks.burst(doll.x, doll.y - doll.k * 1.2, n: 8, speed: 120, colors: [.white, Qd.C(0xf0b8c4), .mustard])
            } else { S.tick(Int.random(in: 0..<6)); Haptic.buzz(3); sparks.add(0, p.x, p.y, vy: -80, life: 0.5, c: .white, size: 0.6) }
        case .moved:
            guard let f = fingers[id], hypot(p.x - f.at.x, p.y - f.at.y) > min(cw, ch) * 0.5, let c = cell(p), c != f.cell else { return }
            fingers[id] = (f.on, c, p)
            if pins[c] != f.on { set(c, f.on, p) }
        case .ended: fingers[id] = nil
        }
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        let T = clock.T, g = G, m = min(cw, ch), bx = box
        // 화장대 위: 물방울 벽지, 레이스 받침
        let fl = big ? (bx.maxY - 60) / H : (tall ? 0.9 : 0.86)
        Qd.room(ctx, W, H, wall: 0xf9ebee, tint: 0xf3d9e0, floor: 0xe6cba0, floorY: fl, pattern: 2)
        if big {                                                           // 넓은 방: 창과 액자, 화장대 위의 화분·시계·인형
            let sideW = R.minX, ww = min(sideW * 0.6, 250), ty = H * fl
            Qd.window(ctx, CGRect(x: sideW * 0.5 - ww / 2, y: H * 0.2, width: ww, height: ww * 1.25), t: T, curtain: 0xe9a6b0, arch: true)
            Qd.picture(ctx, CGRect(x: W - sideW * 0.5 - 80, y: H * 0.2, width: 160, height: 190), kind: 1, tilt: 0.04)
            Qd.picture(ctx, CGRect(x: W - sideW * 0.5 - 55, y: H * 0.2 + 215, width: 110, height: 100), kind: 2, tilt: -0.05)
            Qd.bunting(ctx, from: CGPoint(x: -20, y: H * 0.09), to: CGPoint(x: W + 20, y: H * 0.09), sag: 44, n: 17, t: T, colors: [0xe9a6b0, 0xf5c93a, 0xfbf6ea, 0x9a7fd0])
            Qd.plant(ctx, sideW * 0.35, ty + 70, k: 70, t: T, pot: 0xe9a6b0)
            ctx.thing(.clock, W - sideW * 0.62, ty + 60, k: 52, t: T); ctx.thing(.chick, W - sideW * 0.22, ty + 120, k: 44, t: T); ctx.thing(.gift, sideW * 0.78, ty + 150, k: 40, t: T)
        }
        let dy = bx.maxY - u * 0.01
        for j in 0..<22 { let a = Double(j) / 22 * TAU; ctx.fill(ellipsePath(bx.midX + cos(a) * bx.width * 0.56, dy + sin(a) * u * 0.06, u * 0.03, u * 0.018), with: .color(.white.opacity(0.9))) }
        ctx.fill(ellipsePath(bx.midX, dy, bx.width * 0.56, u * 0.06), with: .color(.white.opacity(0.9)))
        drawLid(ctx, T)
        // 상자 몸통과 우묵한 속
        ctx.volume(bx) { l in
            l.fill(Path(roundedRect: bx.offsetBy(dx: 0, dy: 7), cornerRadius: 22), with: .color(Qd.C(0xa9774a)))
            l.fill(Path(roundedRect: bx, cornerRadius: 22), with: .color(.wood))
            l.fill(Path(roundedRect: CGRect(x: bx.minX, y: bx.minY, width: bx.width, height: 12), cornerRadius: 6), with: .color(Qd.C(0xe0b98a)))
        }
        let well = tall ? CGRect(x: g.minX - 12, y: g.minY - 12, width: g.width + 24, height: g.height + comb + 24) : CGRect(x: g.minX - 12, y: g.minY - 12, width: g.width + comb + 24, height: g.height + 24)
        ctx.fill(Path(roundedRect: well, cornerRadius: 16), with: .color(Qd.C(0x7c4458)))
        ctx.fill(Path(roundedRect: CGRect(x: well.minX, y: well.minY, width: well.width, height: 8), cornerRadius: 4), with: .color(.black.opacity(0.18)))
        // 굴대 끝(원통을 받치는 놋쇠 마개)
        if tall { for x in [g.minX - 7, g.maxX + 7] { ctx.fill(Path(roundedRect: CGRect(x: x - 6, y: g.midY - 16, width: 12, height: 32), cornerRadius: 5), with: .color(Qd.C(0xb8923e))) } }
        else { for y in [g.minY - 7, g.maxY + 7] { ctx.fill(Path(roundedRect: CGRect(x: g.midX - 16, y: y - 6, width: 32, height: 12), cornerRadius: 5), with: .color(Qd.C(0xb8923e))) } }
        // 원통
        let drum = Path(roundedRect: g, cornerRadius: 12)
        ctx.fill(drum, with: .color(Qd.C(0xedcf78)))
        var c = ctx; c.clip(to: drum)
        for s in 0..<8 {                                                   // 박마다 홈(원통과 함께 굴러간다)
            let q = roll(s) - 0.5
            for qq in [q, q + 8, q - 8] where qq > -1 && qq < 8 {
                let r = tall ? CGRect(x: g.minX, y: g.minY + qq * ch, width: g.width, height: ch) : CGRect(x: g.minX + qq * cw, y: g.minY, width: cw, height: g.height)
                if s % 2 == 1 { c.fill(Path(r), with: .color(Qd.C(0xd9b65a, 0.5))) }
                c.fill(Path(tall ? CGRect(x: g.minX, y: r.minY - 1.5, width: g.width, height: 3) : CGRect(x: r.minX - 1.5, y: g.minY, width: 3, height: g.height)), with: .color(Qd.C(0xb8923e, s == 0 ? 0.9 : 0.35)))
            }
        }
        for cidx in 0..<40 {
            let q0 = center(cidx / 5, cidx % 5), tint = Color(hex: Self.tints[cidx % 5])
            for wrap in [0.0, -8.0] {
                let q = CGPoint(x: q0.x + (tall ? 0 : wrap * cw), y: q0.y + (tall ? wrap * ch : 0))
                let along = tall ? (q.y - g.minY) / g.height : (q.x - g.minX) / g.width
                guard along > -0.1, along < 1.1 else { continue }
                let round = 0.72 + 0.28 * sin(clamp(along, 0, 1) * .pi)   // 가장자리로 갈수록 살짝 작아 보인다(둥근 통)
                if pins[cidx] {
                    let r = min(m * 0.42, cw * 0.3) * round * (1 + 0.5 * max(0, 1 - hitT[cidx] * 5))
                    c.fill(ellipsePath(q.x + 1.5, q.y + 3, r, r), with: .color(.black.opacity(0.22)))
                    c.fill(ellipsePath(q.x, q.y, r, r), with: .color(tint))
                    c.fill(ellipsePath(q.x - r * 0.28, q.y - r * 0.32, r * 0.32, r * 0.2, -0.6), with: .color(.white.opacity(0.65)))
                } else { c.fill(ellipsePath(q.x, q.y, m * 0.075 * round, m * 0.075 * round), with: .color(Qd.C(0x9a7630, 0.55))) }
            }
        }
        if empty > 3 { let q = CGPoint(x: g.midX, y: g.midY); Qd.glow(c, q.x, q.y, m * (0.8 + 0.15 * sin(T * 3)), .white, 0.6) }   // 텅 비면: 여기를 눌러 보라는 눈짓
        // 둥근 통의 빛과 그늘
        let st = [Gradient.Stop(color: .black.opacity(0.3), location: 0), .init(color: .black.opacity(0), location: 0.16), .init(color: .white.opacity(0.32), location: 0.36),
                  .init(color: .white.opacity(0), location: 0.56), .init(color: .black.opacity(0), location: 0.8), .init(color: .black.opacity(0.34), location: 1)]
        c.fill(Path(g), with: .linearGradient(Gradient(stops: st), startPoint: CGPoint(x: g.minX, y: g.minY), endPoint: tall ? CGPoint(x: g.minX, y: g.maxY) : CGPoint(x: g.maxX, y: g.minY)))
        // 빗: 쇠 바탕과 길이가 다른 빗살 다섯(낮은 음일수록 길다)
        let steel = Qd.C(0xc5ced4), steelD = Qd.C(0x8f9aa3)
        for p in 0..<5 {
            let k = sin(flick[p] * 60) * 4 * max(0, 1 - flick[p] * 4), len = comb * (0.78 - Double(p) * 0.07), wd = (tall ? cw : ch) * 0.56, lit = flick[p] < 0.15
            let tip = toothTip(p)
            let r = tall ? CGRect(x: tip.x - wd / 2 + k, y: g.maxY + 3, width: wd, height: len) : CGRect(x: g.maxX + 3, y: tip.y - wd / 2 + k, width: len, height: wd)
            let base = tall ? CGRect(x: tip.x - cw / 2, y: g.maxY + 3 + len - 4, width: cw, height: comb - len + 4) : CGRect(x: g.maxX + 3 + len - 4, y: tip.y - ch / 2, width: comb - len + 4, height: ch)
            ctx.fill(Path(roundedRect: base, cornerRadius: 3), with: .color(steelD))
            ctx.fill(Path(roundedRect: r.offsetBy(dx: 0, dy: 2), cornerRadius: wd * 0.25), with: .color(.black.opacity(0.2)))
            ctx.fill(Path(roundedRect: r, cornerRadius: wd * 0.25), with: .color(lit ? .white : steel))
            let dot = tall ? CGPoint(x: r.midX, y: r.minY + wd * 0.5) : CGPoint(x: r.minX + wd * 0.5, y: r.midY)
            if lit { Qd.glow(ctx, dot.x, dot.y, wd * 1.2, Color(hex: Self.tints[p]), 0.7) }
            ctx.fill(ellipsePath(dot.x, dot.y, wd * 0.24, wd * 0.24), with: .color(Color(hex: Self.tints[p])))
        }
        for j in 0..<2 {                                                   // 빗을 죄는 나사
            let f = 0.2 + Double(j) * 0.6
            let q = tall ? CGPoint(x: g.minX + g.width * f, y: g.maxY + comb - 6) : CGPoint(x: g.maxX + comb - 6, y: g.minY + g.height * f)
            ctx.fill(ellipsePath(q.x, q.y, 5, 5), with: .color(Qd.C(0x5f6a73))); ctx.fill(ellipsePath(q.x - 1, q.y - 1, 2, 2), with: .color(.white.opacity(0.5)))
        }
        // 손잡이 바퀴(굴대로 원통과 이어진다)와 빠르기 징
        let cr = crank, cs = 1 + 0.14 * sin(.pi * min(1, crankT / 0.3))
        if tall { ctx.fill(Path(roundedRect: CGRect(x: g.maxX + 10, y: cr.y - 5, width: side - g.maxX - 10, height: 10), cornerRadius: 5), with: .color(Qd.C(0xb8923e))) }
        ctx.fill(ellipsePath(side, cr.y + cr.r * 0.14, cr.r, cr.r), with: .color(.black.opacity(0.16)))
        var cg = ctx; cg.translateBy(x: side, y: cr.y); cg.scaleBy(x: cs, y: cs)
        let cd = Pen(g: cg, k: cr.r)
        cd.e(0, 0.07, 1, 1, Qd.C(0xb58a58)); cd.e(0, 0, 1, 1, .beech); cd.e(0, 0, 0.8, 0.8, .maple)
        for j in 0..<8 { let a = Double(j) / 8 * TAU + crankA; cd.e(cos(a) * 0.9, sin(a) * 0.9, 0.06, 0.06, Qd.C(0xb58a58)) }
        let arm = cd.turned(0, 0, crankA)
        arm.r(-0.11, -0.62, 0.22, 0.72, 0.11, .walnut); arm.e(0, -0.62, 0.3, 0.3, Qd.C(0xc9483a)); arm.e(0, -0.66, 0.26, 0.26, .coral); arm.e(-0.08, -0.74, 0.09, 0.06, .white.opacity(0.5))
        cd.e(0, 0, 0.17, 0.17, .walnut)
        for j in 0..<3 {
            let on = j <= speed
            ctx.fill(ellipsePath(side + (Double(j) - 1) * cr.r * 0.5, cr.y + cr.r * 1.42 - (on ? abs(sin(T * 4 + Double(j))) * 2 : 0), cr.r * 0.14, cr.r * 0.14), with: .color(on ? .mustard : Qd.C(0x9a6f45)))
        }
        // 빗자루 단추
        let br = broom
        Qd.button(ctx, side, br.y, r: br.r, since: broomT, t: T) { d in
            let s = d.turned(0, 0, 0.6 + sin(self.broomT * 25) * 0.4 * max(0, 1 - self.broomT * 2))
            s.r(-0.06, -0.72, 0.12, 0.85, 0.06, .walnut); s.p([(-0.28, 0.08), (0.28, 0.08), (0.42, 0.64), (-0.42, 0.64)], .mustard); s.r(-0.3, 0.02, 0.6, 0.15, 0.05, .coral)
            for x in [-0.2, 0.0, 0.2] { s.l([(x, 0.26), (x * 1.4, 0.58)], Qd.C(0xc9a02e), 0.04) }
        }
        drawDoll(ctx, T)
        sparks.draw(ctx)
    }

    /// 열린 뚜껑과 타원 거울
    private func drawLid(_ ctx: GraphicsContext, _ T: Double) {
        let r = lid
        ctx.volume(r) { l in
            l.fill(Path(roundedRect: r, cornerRadius: 20), with: .color(Qd.C(0xb9875a)))
            l.fill(Path(roundedRect: r.insetBy(dx: 8, dy: 8), cornerRadius: 14), with: .color(Qd.C(0xf3cbd5)))
        }
        let mw = min(r.width * 0.36, r.height * 0.36), mh = min(r.height * 0.4, mw * 1.35), mc = CGPoint(x: r.midX, y: r.minY + r.height * (tall ? 0.44 : 0.46))
        ctx.fill(ellipsePath(mc.x, mc.y, mw + 6, mh + 6), with: .color(Qd.C(0xe6bc45)))
        ctx.fill(ellipsePath(mc.x, mc.y, mw, mh), with: .color(Qd.C(0xdff0f5)))
        var c = ctx; c.clip(to: ellipsePath(mc.x, mc.y, mw, mh))
        for (o, wd) in [(-0.2, 0.22), (0.25, 0.1)] {
            var p = Path(); p.move(to: CGPoint(x: mc.x + mw * (o + 0.5), y: mc.y - mh)); p.addLine(to: CGPoint(x: mc.x + mw * (o + 0.5 + wd), y: mc.y - mh)); p.addLine(to: CGPoint(x: mc.x + mw * (o - 0.5 + wd), y: mc.y + mh)); p.addLine(to: CGPoint(x: mc.x + mw * (o - 0.5), y: mc.y + mh)); p.closeSubpath()
            c.fill(p, with: .color(.white.opacity(0.55)))
        }
        // 뚜껑 안쪽의 작은 하트와 별
        for (j, q) in [(0.14, 0.24), (0.86, 0.22), (0.12, 0.72), (0.88, 0.7)].enumerated() {
            let d = ctx.pen(r.minX + r.width * q.0, r.minY + r.height * q.1, k: min(r.width, r.height) * 0.05 * (1 + 0.1 * sin(T * 2 + Double(j))))
            if j % 2 == 0 { d.star(0, 0, 1, .white.opacity(0.85), sin(T + Double(j)) * 0.2) }
            else { for s in [-1.0, 1.0] { d.e(s * 0.45, -0.3, 0.52, 0.52, .white.opacity(0.85)) }; d.p([(-0.9, -0.05), (0.9, -0.05), (0, 1.0)], .white.opacity(0.85)) }
        }
        if tall { for s in [-1.0, 1.0] { ctx.fill(Path(roundedRect: CGRect(x: r.midX + s * r.width * 0.3 - 12, y: r.maxY - 12, width: 24, height: 16), cornerRadius: 4), with: .color(Qd.C(0xe6bc45))) } }   // 경첩
    }

    /// 발레리나: 옆으로 납작해졌다 펴지며 도는 것처럼 보인다
    private func drawDoll(_ ctx: GraphicsContext, _ T: Double) {
        let dl = doll, k = dl.k, skin = Qd.C(0xf6d2b4), pink = Qd.C(0xf0a8ba), pinkL = Qd.C(0xf8cdd7)
        let hop = twirl < 0.8 ? sin(twirl / 0.8 * .pi) * k * 0.3 : 0
        // 돌림판
        let st = Pen(g: ctx, k: k)
        var sg = ctx; sg.translateBy(x: dl.x, y: dl.y)
        let sd = Pen(g: sg, k: k)
        sd.e(0, 0.14, 0.95, 0.24, .black.opacity(0.14)); sd.e(0, 0.08, 0.9, 0.22, Qd.C(0xc9952e)); sd.e(0, 0, 0.9, 0.22, Qd.C(0xe6bc45))
        for j in 0..<6 { let a = Double(j) / 6 * TAU + spin; if sin(a) > -0.2 { sd.e(cos(a) * 0.7, sin(a) * 0.16, 0.07, 0.035, .white.opacity(0.7)) } }
        sd.e(0, 0.02, 0.4 * (1 - hop / k * 0.6), 0.07, .black.opacity(0.18))
        _ = st
        var b = ctx; b.translateBy(x: dl.x, y: dl.y - hop)
        let cs = cos(spin); b.scaleBy(x: abs(cs) < 0.18 ? (cs < 0 ? -0.18 : 0.18) : cs, y: 1)
        b.volume(CGRect(x: -k, y: -k * 2.5, width: k * 2, height: k * 2.6)) { l in
            let d = Pen(g: l, k: k)
            d.l([(0, -0.05), (0, -1.0)], skin, 0.13); d.e(0, -0.03, 0.1, 0.08, pink)                            // 선 다리와 토슈즈
            d.l([(0.02, -0.95), (0.42, -0.6), (0.12, -0.42)], skin, 0.12); d.e(0.12, -0.4, 0.09, 0.07, pink)      // 접은 다리
            for (j, w) in [(0, 0.78), (1, 0.62)].enumerated() { d.e(0, -1.0 - Double(j) * 0.07, w.1, 0.2, j == 0 ? pink : pinkL) }   // 치마
            for x in [-0.5, -0.25, 0.0, 0.25, 0.5] { d.e(x, -0.92, 0.1, 0.06, pinkL) }
            d.r(-0.2, -1.62, 0.4, 0.62, 0.14, pink); d.e(0, -1.36, 0.08, 0.05, .white.opacity(0.6))               // 몸
            let sway = sin(T * 2) * 0.05
            for s in [-1.0, 1.0] {                                                                                // 머리 위로 둥글게 올린 팔
                var p = Path(); p.move(to: CGPoint(x: s * 0.17 * k, y: -1.52 * k)); p.addQuadCurve(to: CGPoint(x: (s * 0.1 + sway) * k, y: -2.5 * k), control: CGPoint(x: s * 0.7 * k, y: -2.15 * k))
                l.stroke(p, with: .color(skin), style: StrokeStyle(lineWidth: 0.11 * k, lineCap: .round))
            }
            d.r(-0.06, -1.74, 0.12, 0.16, 0.04, skin)
            d.e(0, -1.96, 0.3, 0.29, skin); d.dome(0, -2.0, 0.31, 0.27, .walnut); d.e(0, -2.3, 0.14, 0.13, .walnut); d.e(0, -2.2, 0.16, 0.05, pink)   // 얼굴, 머리, 쪽
            let blink = T.truncatingRemainder(dividingBy: 3.7) < 0.12
            if blink { for s in [-1.0, 1.0] { d.l([(s * 0.12 - 0.05, -1.92), (s * 0.12 + 0.05, -1.92)], .ink, 0.035) } } else { d.eyes(0, -1.93, 0.12, 0.045) }
            d.smile(0, -1.84, 0.07); d.blush(0, -1.85, 0.2)
        }
    }
}

extension Play {
    static let musicbox = Play(id: "musicbox", name: "오르골", hint: "칸을 눌러 핀을 꽂으면 노래가 돼요.", make: { MusicBoxPlay() }) { g, t in
        let d = g.pen(46, 88, k: 10), tints: [Color] = [.coral, .mustard, .sage, .sky, .plum]
        d.r(-3.0, -7.4, 6.0, 3.6, 0.5, Qd.C(0xb9875a)); d.r(-2.6, -7.0, 5.2, 3.0, 0.3, Qd.C(0xf3cbd5)); d.e(0, -5.6, 1.0, 1.25, Qd.C(0xdff0f5))   // 뚜껑과 거울
        d.r(-3.6, -4.0, 7.2, 4.0, 0.5, .wood); d.r(-3.0, -3.4, 6.0, 2.9, 0.3, Qd.C(0x7c4458)); d.r(-2.7, -3.2, 5.4, 1.9, 0.3, Qd.C(0xedcf78))
        for i in 0..<5 { let y = ((t * 0.9 + Double(i) * 0.37).truncatingRemainder(dividingBy: 1)) * 1.5 - 3.0; d.e(-2.16 + Double(i) * 1.08, y, 0.3, 0.3, tints[i]) }
        for i in 0..<5 { d.r(-2.5 + Double(i) * 1.08, -1.25, 0.68, 0.6 - Double(i) * 0.06, 0.12, Qd.C(0xc5ced4)) }
        let c = d.turned(4.3, -2.2, t * 3); d.e(4.3, -2.2, 0.75, 0.75, .beech); c.r(-0.12, -0.6, 0.24, 0.6, 0.1, .walnut); c.e(0, -0.6, 0.3, 0.3, .coral)
        var b = g; b.translateBy(x: 46, y: 48); b.scaleBy(x: cos(t * 2.4), y: 1)
        let p = Pen(g: b, k: 9)
        p.l([(0, 0), (0, -1.0)], Qd.C(0xf6d2b4), 0.16); p.e(0, -1.0, 0.8, 0.24, Qd.C(0xf0a8ba)); p.r(-0.2, -1.6, 0.4, 0.6, 0.12, Qd.C(0xf0a8ba))
        p.e(0, -1.9, 0.3, 0.3, Qd.C(0xf6d2b4)); p.dome(0, -1.95, 0.31, 0.26, .walnut)
    }
}
