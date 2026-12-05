import SwiftUI

/// 미용실 — 머리카락이 가닥가닥인 덥수룩한 친구. 가위로 가닥을 가로질러 쓸면 그 자리에서 싹둑 잘려 떨어지고(천천히 다시 자란다),
/// 분무기로 톡 누르면 그 둘레가 물들고, 드라이기를 대고 있으면 가닥이 바람에 밀려나고, 리본은 누른 자리에 달린다.
/// 거울 단추를 누르면 친구가 거울을 보며 좋아하고 새 머리로 돌아온다.
final class SalonPlay: ToyModel {
    private struct Strand { var a: Double, maxLen: Double, len: Double; var c: Color; var bx = 0.0, by = 0.0, vx = 0.0, vy = 0.0 }
    private struct Piece { var x: Double, y: Double, dx: Double, dy: Double, vx: Double, vy: Double; var c: Color; var rot = 0.0, t = 0.0 }
    private struct Bow { var x: Double, y: Double; var c: Color; var t = 0.0 }      // 머리 가운데 기준, R 단위

    private var clock = Clock(), sparks = Sparks(), pal = QeFriend(.cat, tint: .plum, scarf: true), gaze = QbGaze()
    private var W = 0.0, H = 0.0
    private var u: Double { Qe.unit(W, H) }
    private var strands: [Strand] = [], pieces: [Piece] = [], bows: [Bow] = []
    private var tool = 0, dye = 0, bowC = 0, fingers: [Int: CGPoint] = [:]
    private var snip = 9.0, pick = 9.0, humT = 0.0, mirrorT = -1.0, poke = 9.0, giggle = 9.0, demoed = false
    private let dyes: [Color] = [.coral, .mustard, .sky, .sage, .plum, Color(hex: 0xf29cb8)]
    private let naturals: [Color] = [Color(hex: 0x9a5a2e), Color(hex: 0x6a4a3a), Color(hex: 0xd9862e), Color(hex: 0xc9644f)]

    private var wide: Bool { Qg.wide(W, H) }
    private var pad: Bool { Qe.pad(W, H) }
    private var side: Bool { wide && !pad }                    // 가로 폰: 도구가 오른쪽에 2×2로 놓인다
    private var R: Double { min(W * (wide ? 0.12 : 0.2), H * (wide ? 0.17 : 0.135), 105) }
    private var floorY: Double { H * (side ? 0.86 : (pad ? 0.64 : 0.7)) }
    private var cx: Double { side ? W * 0.37 : W / 2 }
    private var cy: Double { floorY - R * 3.3 }
    private var trayY: Double { H * (pad ? 0.84 : 0.875) }
    private var ts: Double { clamp(u * 0.1, 34, 52) }
    private func toolP(_ i: Int) -> (x: Double, y: Double) {
        if side { let d = ts * 1.4; return (W * 0.8 + (i % 2 == 0 ? -d : d), H * 0.56 + (i < 2 ? -d : d)) }
        return (W / 2 + (Double(i) - 1.5) * min(W * 0.235, ts * 3.1), trayY)
    }
    private var mirror: CGPoint { side ? CGPoint(x: W * 0.605, y: H * 0.28) : CGPoint(x: W - max(u * 0.16, 58) - (pad ? W * 0.1 : 0), y: H * (pad ? 0.26 : 0.2)) }
    private var mirrorR: Double { clamp(u * 0.095, 34, 52) }

    private func fresh() {
        let base = naturals.randomElement() ?? .walnut, n = 28
        strands = (0..<n).map { i in
            let a = Double.pi - 0.3 + (Double.pi + 0.6) * Double(i) / Double(n - 1)
            let m = abs(cos(a)) > 0.5 ? Double.random(in: 2.0...2.6) : Double.random(in: 0.4...0.55)   // 옆머리는 길게, 앞머리는 짧게
            return Strand(a: a, maxLen: m, len: m, c: base)
        }
        bows = []; pieces = []
    }

    /// 가닥 하나의 뿌리·굽은 점·끝
    private func shape(_ s: Strand) -> (CGPoint, CGPoint, CGPoint) {
        let L = s.len * R, ax = cx + cos(s.a) * R * 0.92, ay = cy + sin(s.a) * R * 0.92
        let sway = sin(clock.T * 1.5 + s.a * 3) * 0.05 * L
        let tip = CGPoint(x: ax + cos(s.a) * 0.35 * L + s.bx * L + sway, y: ay + L * (1 - min(0.8, abs(s.bx)) * 0.4) + s.by * L)
        return (CGPoint(x: ax, y: ay), CGPoint(x: ax + cos(s.a) * 0.6 * L + s.bx * L * 0.3, y: ay + L * 0.25), tip)
    }
    private func along(_ q: (CGPoint, CGPoint, CGPoint), _ t: Double) -> CGPoint {
        let a = (1 - t) * (1 - t), b = 2 * t * (1 - t), c = t * t
        return CGPoint(x: a * q.0.x + b * q.1.x + c * q.2.x, y: a * q.0.y + b * q.1.y + c * q.2.y)
    }
    private func crosses(_ a: CGPoint, _ b: CGPoint, _ c: CGPoint, _ d: CGPoint) -> Bool {
        func side(_ p: CGPoint, _ q: CGPoint, _ r: CGPoint) -> Double { Double((q.x - p.x) * (r.y - p.y) - (q.y - p.y) * (r.x - p.x)) }
        return side(a, b, c) * side(a, b, d) < 0 && side(c, d, a) * side(c, d, b) < 0
    }

    /// 손가락이 지나간 선(a→b)에 걸린 가닥을 그 자리에서 자른다
    private func cut(_ a: CGPoint, _ b: CGPoint) {
        var n = 0
        for i in strands.indices {
            let q = shape(strands[i])
            for j in 0..<6 where crosses(a, b, along(q, Double(j) / 6), along(q, Double(j + 1) / 6)) {
                let f = max(0.12, (Double(j) + 0.5) / 6), at = along(q, f)
                guard strands[i].len * f > 0.14, strands[i].len * (1 - f) > 0.05 else { break }
                pieces.append(Piece(x: Double(at.x), y: Double(at.y), dx: Double(q.2.x - at.x), dy: Double(q.2.y - at.y),
                                    vx: Double.random(in: -40...40), vy: -60, c: strands[i].c))
                strands[i].len *= f; n += 1
                break
            }
        }
        if n > 0 { S.click(true); S.tick(n); Haptic.buzz(6); snip = 0 }
        if pieces.count > 60 { pieces.removeFirst(pieces.count - 60) }
    }

    private func spray(_ p: CGPoint, sound: Bool) {
        let c = dyes[dye % dyes.count]
        for i in strands.indices {
            let q = shape(strands[i])
            if [0.1, 0.5, 0.95].contains(where: { let m = along(q, $0); return hypot(Double(m.x - p.x), Double(m.y - p.y)) < R * 0.7 }) { strands[i].c = c }
        }
        for _ in 0..<5 { sparks.add(3, Double(p.x), Double(p.y), vx: Double.random(in: -90...90), vy: Double.random(in: -160...(-20)), life: 0.6, c: c) }
        if sound { S.splash(0.35); Haptic.buzz(5) }
    }

    func tick(_ date: Date, _ size: CGSize) {
        W = Double(size.width); H = Double(size.height)
        if strands.isEmpty { fresh() }
        if !demoed {
            demoed = true
            if Qe.demo == 1 {                                   // (확인용) 자르고 물들이고 리본 달고 말리는 중
                for i in strands.indices { if i % 3 == 0 { strands[i].len *= 0.45 }; if i > 17 { strands[i].c = .sky } else if i < 6 { strands[i].c = .coral } }
                bows = [Bow(x: -0.5, y: -0.9, c: .coral, t: 1), Bow(x: 0.6, y: -0.8, c: .mustard, t: 1)]; tool = 2; fingers[-9] = CGPoint(x: cx - R * 2.3, y: cy + R * 1.2)
            }
            if Qe.demo == 2 { for i in strands.indices { strands[i].len *= i % 2 == 0 ? 0.5 : 0.8; strands[i].c = dyes[i / 6 % dyes.count] }; bows = [Bow(x: 0.55, y: -0.85, c: .coral, t: 1)]; mirrorT = 0 }
        }
        let dt = clock.step(date); sparks.tick(dt); pal.tick(dt); gaze.tick(dt)
        snip += dt; pick += dt; poke += dt; giggle += dt
        if let f = fingers.values.first { gaze.at(f, from: CGPoint(x: cx, y: cy), reach: R * 3); pal.watch(f.x, f.y, from: palAt.x, palAt.y, k: palK) }
        let blow = tool == 2 ? fingers.values.first : nil
        if blow != nil { humT += dt; giggle = min(giggle, 0.2); if humT > 0.11 { humT = 0; S.squish(0.2 + Double.random(in: 0...0.05)) } }
        for i in strands.indices {
            strands[i].len = min(strands[i].maxLen, strands[i].len + strands[i].maxLen * dt / 26)     // 천천히 다시 자란다
            var fx = 0.0, fy = 0.0
            if let b = blow {
                let tip = shape(strands[i]).2, dx = Double(tip.x - b.x), dy = Double(tip.y - b.y) + ts, d = max(1, hypot(dx, dy))
                let f = 16 / (1 + pow(d / (R * 1.3), 2))
                fx = dx / d * f; fy = dy / d * f - f * 0.3
            }
            strands[i].vx += (fx - 30 * strands[i].bx - 5 * strands[i].vx) * dt; strands[i].vy += (fy - 30 * strands[i].by - 5 * strands[i].vy) * dt
            strands[i].bx = clamp(strands[i].bx + strands[i].vx * dt, -1.2, 1.2); strands[i].by = clamp(strands[i].by + strands[i].vy * dt, -1.2, 0.3)
        }
        for i in pieces.indices { pieces[i].t += dt; pieces[i].vy += 700 * dt; pieces[i].x += pieces[i].vx * dt; pieces[i].y += pieces[i].vy * dt; pieces[i].rot += dt * 3 }
        pieces.removeAll { $0.y > H + 80 }
        for i in bows.indices { bows[i].t += dt }
        if mirrorT >= 0 {
            mirrorT += dt
            if Int(mirrorT * 5) != Int((mirrorT - dt) * 5) { sparks.add(0, cx + Double.random(in: -2...2) * R, cy + Double.random(in: -1.5...1.5) * R, vy: -60, life: 0.8, c: .white) }
            if mirrorT > 2.6, Qe.demo != 2 { mirrorT = -1; fresh(); S.pop() }
        }
    }

    // MARK: 그리기

    private var palK: Double { clamp(u * 0.075, 30, 50) }
    private var palAt: (x: Double, y: Double) { side ? (W * 0.61, floorY + palK * 0.3) : (pad ? (W * 0.15, floorY + palK * 1.8) : (W * 0.1, floorY + palK * 1.1)) }

    private func drawBow(_ ctx: GraphicsContext, _ x: Double, _ y: Double, _ s: Double, _ c: Color) {
        let d = ctx.pen(x, y, k: s)
        for sg in [-1.0, 1.0] {
            d.p([(sg * 0.15, 0.1), (sg * 0.6, 1.05), (sg * 0.05, 0.8)], c); d.p([(sg * 0.15, 0.1), (sg * 0.6, 1.05), (sg * 0.3, 0.9)], .black.opacity(0.12))
            Qe.solid(d.g, d.path([(0, 0), (sg * 1.05, -0.66), (sg * 1.05, 0.66)]), c, under: s * 0.14, shade: 0.14)
            d.e(sg * 0.7, -0.24, 0.16, 0.1, .white.opacity(0.35), sg * 0.5)
        }
        d.e(0, 0, 0.3, 0.3, Color(hex: 0xfdf3e2)); d.e(-0.07, -0.08, 0.1, 0.07, .white.opacity(0.8))
    }

    /// 0 가위, 1 분무기, 2 드라이기, 3 리본. (x, y)가 가운데, s가 반 크기
    private func drawTool(_ ctx: GraphicsContext, _ i: Int, _ x: Double, _ y: Double, _ s: Double) {
        let d = ctx.pen(x, y, k: s), steel = Color(hex: 0xaab4be)
        switch i {
        case 0:
            let o = 0.42 + (snip < 0.2 ? -0.36 * sin(snip / 0.2 * .pi) : sin(clock.T * 3) * 0.04)
            for sg in [-1.0, 1.0] {
                let b = d.turned(0, 0.1, sg * o)
                b.l([(0, 0.25), (0, -0.98)], Color(hex: 0x8792a0), 0.2); b.l([(-sg * 0.03, 0.2), (-sg * 0.03, -0.92)], steel, 0.12)
                b.g.stroke(ellipsePath(sg * 0.12 * s, 0.6 * s, 0.25 * s, 0.3 * s), with: .color(.coral), lineWidth: 0.18 * s)
                b.g.stroke(ellipsePath(sg * 0.12 * s, 0.58 * s, 0.25 * s, 0.3 * s), with: .color(.white.opacity(0.25)), lineWidth: 0.05 * s)
            }
            d.e(0, 0.1, 0.1, 0.1, .ink); d.e(-0.02, 0.08, 0.04, 0.04, .white.opacity(0.5))
        case 1:
            let c = dyes[dye % dyes.count]
            d.r(-0.14, -0.52, 0.28, 0.46, 0.05, Color(hex: 0xfdfdfb))
            Qe.solid(d.g, Path(roundedRect: CGRect(x: -0.46 * s, y: -0.18 * s, width: 0.92 * s, height: 1.16 * s), cornerRadius: 0.26 * s), c, under: s * 0.1)
            d.r(-0.46, 0.22, 0.92, 0.24, 0, .white.opacity(0.4)); d.e(-0.24, 0.0, 0.08, 0.14, .white.opacity(0.5))
            d.r(-0.6, -0.9, 0.9, 0.4, 0.14, Color(hex: 0xfdfdfb)); d.r(-0.6, -0.62, 0.9, 0.12, 0.06, .black.opacity(0.1)); d.r(0.2, -0.56, 0.16, 0.42, 0.06, Color(hex: 0xe3e9ee))
            d.e(-0.6, -0.72, 0.08, 0.12, c)
        case 2:
            d.r(0.08, -0.1, 0.4, 1.06, 0.16, Color(hex: 0x7a62b0)); d.r(0.08, 0.5, 0.4, 0.12, 0, .white.opacity(0.25))
            d.p([(-0.2, -0.8), (-1.02, -0.66), (-1.02, -0.16), (-0.2, -0.02)], .plum)
            Qe.solid(d.g, ellipsePath(0.15 * s, -0.42 * s, 0.62 * s, 0.52 * s), .plum, under: s * 0.1)
            d.r(-1.1, -0.72, 0.18, 0.62, 0.06, Color(hex: 0x56688c))
            d.e(0.22, -0.42, 0.24, 0.24, Color(hex: 0xfdf3e2)); d.e(0.22, -0.42, 0.12, 0.12, Color(hex: 0x7a62b0)); d.e(-0.1, -0.7, 0.2, 0.08, .white.opacity(0.35), -0.3)
        default: drawBow(ctx, x, y - s * 0.15, s * 0.72, dyes[bowC % dyes.count])
        }
    }

    /// 이발소 표시등: 비스듬한 줄무늬가 돌아 올라간다
    private func drawPole(_ ctx: GraphicsContext, _ x: Double, _ y: Double, _ w: Double, _ h: Double) {
        let r = CGRect(x: x - w / 2, y: y, width: w, height: h), body = Path(roundedRect: r, cornerRadius: w * 0.2)
        ctx.volume(r.insetBy(dx: -w * 0.3, dy: -w * 0.5)) { l in
            l.fill(body, with: .color(Color(hex: 0xfdfdfb)))
            var c = l; c.clip(to: body)
            let step = w * 1.1, off = (clock.T * 14).truncatingRemainder(dividingBy: step * 2)
            for j in -2..<Int(h / step) + 3 {
                let yy = y + Double(j) * step - off
                var p = Path(); p.move(to: CGPoint(x: x - w / 2, y: yy + w * 0.9)); p.addLine(to: CGPoint(x: x + w / 2, y: yy)); p.addLine(to: CGPoint(x: x + w / 2, y: yy + step * 0.5)); p.addLine(to: CGPoint(x: x - w / 2, y: yy + w * 0.9 + step * 0.5)); p.closeSubpath()
                c.fill(p, with: .color(j % 2 == 0 ? .coral : .sky))
            }
            c.fill(Path(CGRect(x: x + w * 0.2, y: y, width: w * 0.3, height: h)), with: .color(.black.opacity(0.08)))
            c.fill(Path(CGRect(x: x - w * 0.36, y: y, width: w * 0.14, height: h)), with: .color(.white.opacity(0.5)))
            for yy in [y - w * 0.3, y + h - w * 0.1] { l.fill(Path(roundedRect: CGRect(x: x - w * 0.66, y: yy, width: w * 1.32, height: w * 0.4), cornerRadius: w * 0.14), with: .color(Color(hex: 0xaab4be))) }
            l.fill(ellipsePath(x, y - w * 0.5, w * 0.36, w * 0.36), with: .color(Color(hex: 0xc3ccd6)))
        }
    }

    private func drawRoom(_ ctx: GraphicsContext) {
        let T = clock.T, fy = floorY
        Qe.room(ctx, W, H, floorY: fy, wall: 0xf7e2dc, floor: 0xdcc3a0, plank: clamp(u * 0.16, 52, 80))
        Qe.wallpaper(ctx, W, -BLEED, fy - 14, kind: 1, c: .white, o: 0.26, step: clamp(u * 0.15, 50, 68))
        // 선반과 물약 병
        let sx = side ? W * 0.8 : W * (pad ? 0.2 : 0.21), sy = side ? H * 0.2 : H * (pad ? 0.3 : 0.185), sw = clamp(u * 0.36, 120, 200), bk = sw * 0.11
        Qe.shelf(ctx, sx, sy, sw)
        for (j, c) in [Color.sage, .coral, .sky, .mustard].enumerated() {
            let b = ctx.pen(sx + (Double(j) - 1.5) * sw * 0.22, sy, k: bk), tall = j % 2 == 0 ? 1.9 : 1.4
            b.r(-0.2, -tall - 0.5, 0.4, 0.5, 0.08, Color(hex: 0xfdfdfb)); b.r(-0.28, -tall - 0.66, 0.56, 0.26, 0.1, Color(hex: 0x8792a0))
            Qe.solid(b.g, Path(roundedRect: CGRect(x: -0.6 * bk, y: -tall * bk, width: 1.2 * bk, height: tall * bk), cornerRadius: 0.3 * bk), c, under: bk * 0.2)
            b.r(-0.6, -tall * 0.62, 1.2, tall * 0.3, 0, .white.opacity(0.45)); b.e(-0.3, -tall + 0.4, 0.1, 0.22, .white.opacity(0.5))
        }
        if side || pad { drawPole(ctx, side ? W * 0.075 : W * 0.085, side ? H * 0.2 : H * 0.14, clamp(u * 0.07, 24, 40), side ? H * 0.34 : 220) }
        if pad { Qe.picture(ctx, CGRect(x: W * 0.36, y: H * 0.1, width: 120, height: 120), .star, t: T); Qe.picture(ctx, CGRect(x: W * 0.52, y: H * 0.115, width: 104, height: 104), .rainbow, t: T) }
        if !side { Qe.plant(ctx, W * (pad ? 0.88 : 0.9), fy + palK * (pad ? 1.6 : 1.0), palK * 0.8, t: T, pot: Color(hex: 0xd9cdf0)) }
        Qe.rug(ctx, cx, fy + (side ? H * 0.07 : (trayY - fy) * 0.42), min(R * 2.6, W * 0.42), clamp((H - fy) * 0.12, 12, 50), Color(hex: 0xf2c4c9))
    }

    /// 거울 단추(벽에 걸린 손거울). 은은히 빛나며 눌러 보라고 한다
    private func drawMirror(_ ctx: GraphicsContext) {
        let mp = mirror, mr = mirrorR, x = Double(mp.x), y = Double(mp.y), T = clock.T
        Qe.glow(ctx, x, y, mr * 1.7, .white, t: T, o: 0.8)
        var g = ctx
        g.translateBy(x: x, y: y); g.rotate(by: .radians(sin(T * 1.3) * 0.05)); g.scaleBy(x: 1 + sin(T * 2.2) * 0.02, y: 1 + sin(T * 2.2) * 0.02)
        g.volume(CGRect(x: -mr, y: -mr * 1.2, width: mr * 2, height: mr * 3)) { l in
            Qe.wood(l, CGRect(x: -mr * 0.17, y: mr * 0.8, width: mr * 0.34, height: mr * 0.9), radius: mr * 0.17, .beech, grain: false, under: 3)
            Qe.solid(l, ellipsePath(0, 0, mr * 0.9, mr), .mustard, under: mr * 0.09)
            l.fill(ellipsePath(0, 0, mr * 0.7, mr * 0.8), with: .linearGradient(Gradient(colors: [Color(hex: 0xe6f5fa), Color(hex: 0xbfe3f2)]), startPoint: CGPoint(x: 0, y: -mr), endPoint: CGPoint(x: 0, y: mr)))
            l.fill(ellipsePath(-mr * 0.26, -mr * 0.3, mr * 0.1, mr * 0.32, 0.5), with: .color(.white.opacity(0.8)))
            l.fill(ellipsePath(-mr * 0.02, -mr * 0.12, mr * 0.05, mr * 0.16, 0.5), with: .color(.white.opacity(0.6)))
        }
        Qg.twinkle(ctx, x + mr * 0.75, y - mr * 0.8, mr * 0.24, .white, t: T)
    }

    /// 의자에 앉은 손님: 가운, 귀, 얼굴(머리카락은 따로 얹는다)
    private func drawGuest(_ l: GraphicsContext, looking: Bool) {
        let d = l.pen(cx, cy, k: R), T = clock.T, fur = Color(hex: 0xf8d488), dark = Color(hex: 0xe0b35e), tan = Color(hex: 0xfdf3e0), steel = Color(hex: 0xaab4be)
        let sq = Qg.wob(poke, 0.06, speed: 18, fade: 5)
        d.r(-0.16, 2.5, 0.32, 0.72, 0.05, steel); d.r(-0.16, 2.5, 0.1, 0.72, 0, .white.opacity(0.3)); d.e(0, 3.24, 0.9, 0.17, Color(hex: 0x8792a0)); d.e(0, 3.2, 0.9, 0.15, steel)
        Qe.wood(l, CGRect(x: cx - R * 1.15, y: cy + R * 0.35, width: R * 2.3, height: R * 2.1), radius: R * 0.34, .beech, under: 5)
        Qe.solid(d.g, d.path([(-0.6, 0.7), (0.6, 0.7), (1.72, 2.46), (1.6, 2.72), (-1.6, 2.72), (-1.72, 2.46)]), Color(hex: 0xdcd2f2), under: R * 0.1, shade: 0.12)
        for j in 0..<7 { let fx = Double(j % 4) * 0.62 - 0.93 + (j > 3 ? 0.3 : 0), fy = j > 3 ? 2.3 : 1.7; d.star(fx, fy, 0.1, .white.opacity(0.7), Double(j)) }
        d.r(-0.7, 0.66, 1.4, 0.24, 0.12, Color(hex: 0xfdfdfb))
        let h = Pen(g: d.turned(gaze.x * 0.04, gaze.y * 0.03, gaze.x * 0.03).g, k: R)
        for s in [-1.0, 1.0] { h.e(s * 0.76, -0.66, 0.3, 0.3, dark); h.e(s * 0.76, -0.66, 0.16, 0.16, Color(hex: 0xf3b8c2)) }
        Qe.solid(h.g, ellipsePath(0, 0, R * (1 + sq), R * (1 - sq)), fur, under: R * 0.07, shade: 0.1)
        h.e(0, 0.36, 0.42, 0.3, tan); h.e(0, 0.24, 0.13, 0.09, Color(hex: 0x6a4a3a)); h.e(-0.04, 0.21, 0.04, 0.025, .white.opacity(0.6))
        let ex = 0.36, ey = 0.02, happy = looking || giggle < 0.7, wow = snip < 0.25
        if happy { for s in [-1.0, 1.0] { h.l([(s * ex - 0.13, ey + 0.05), (s * ex, ey - 0.07), (s * ex + 0.13, ey + 0.05)], .ink, 0.055) } }
        else if T.truncatingRemainder(dividingBy: 3.9) < 0.12, !wow { for s in [-1.0, 1.0] { h.l([(s * ex - 0.12, ey), (s * ex + 0.12, ey)], .ink, 0.05) } }
        else {
            let er = wow ? 0.13 : 0.105
            for s in [-1.0, 1.0] { h.e(s * ex + gaze.x * 0.04, ey + gaze.y * 0.035, er, er * 1.15, .ink); h.e(s * ex - 0.03 + gaze.x * 0.06, ey - 0.045 + gaze.y * 0.05, 0.04, 0.04, .white) }
        }
        h.blush(0, 0.3, 0.62)
        if happy { h.dome(0, 0.44, 0.17, -0.18, Color(hex: 0x6a4a3a)); h.e(0, 0.55, 0.09, 0.05, .coral) }
        else if wow { h.e(0, 0.5, 0.07, 0.09, Color(hex: 0x6a4a3a)) }
        else { h.smile(0, 0.44, 0.13) }
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        let T = clock.T, looking = mirrorT >= 0
        drawRoom(ctx)
        // 볼 때는 큰 거울이 손님 뒤로 선다(둘레의 전구가 반짝)
        if looking {
            let g = Qe.back(mirrorT * 3) * min(1, W * 0.47 / (R * 3.0)), my = cy + R * 0.6
            ctx.volume(Qe.box(cx, my, R * 6.4, R * 7)) { l in
                Qe.solid(l, ellipsePath(cx, my, R * 3.0 * g, R * 3.3 * g), .mustard, under: R * 0.14)
                l.fill(ellipsePath(cx, my, R * 2.72 * g, R * 3.02 * g), with: .linearGradient(Gradient(colors: [Color(hex: 0xe6f5fa), Color(hex: 0xbfe3f2)]), startPoint: CGPoint(x: cx, y: my - R * 3), endPoint: CGPoint(x: cx, y: my + R * 3)))
                l.fill(ellipsePath(cx - R * 1.5 * g, my - R * 1.6 * g, R * 0.24 * g, R * 0.9 * g, 0.55), with: .color(.white.opacity(0.6)))
            }
            for j in 0..<10 { let a = Double(j) / 10 * TAU + 0.3; Qb.ball(ctx, cx + cos(a) * R * 2.86 * g, my + sin(a) * R * 3.16 * g, R * 0.13, sin(T * 6 + Double(j) * 1.9) > 0 ? 0xfff3b8 : 0xf5c93a) }
        } else { drawMirror(ctx) }
        pal.draw(ctx, palAt.x, palAt.y, k: palK, armL: looking ? 2.6 : 0.42, armR: looking ? 2.6 : 0.42)
        // 손님
        let hop = looking ? abs(sin(mirrorT * 6)) * R * 0.12 : 0
        Qe.shadow(ctx, cx, cy + R * 3.3, R * 1.3)
        var g = ctx
        g.translateBy(x: 0, y: -hop)
        g.volume(CGRect(x: cx - R * 2, y: cy - R * 1.2, width: R * 4, height: R * 4.6)) { l in drawGuest(l, looking: looking) }
        // 머리카락(아래쪽에 짙은 결, 위쪽에 윤기)
        for s in strands {
            let q = shape(s)
            var p = Path(); p.move(to: q.0); p.addQuadCurve(to: q.2, control: q.1)
            g.stroke(p.offsetBy(dx: R * 0.02, dy: R * 0.03), with: .color(.black.opacity(0.14)), style: StrokeStyle(lineWidth: R * 0.2, lineCap: .round))
            g.stroke(p, with: .color(s.c), style: StrokeStyle(lineWidth: R * 0.2, lineCap: .round))
            g.stroke(p.offsetBy(dx: -R * 0.03, dy: -R * 0.01), with: .color(.white.opacity(0.2)), style: StrokeStyle(lineWidth: R * 0.05, lineCap: .round))
        }
        for b in bows { drawBow(g, cx + b.x * R, cy + b.y * R, R * 0.28 * (b.t < 0.4 ? Qg.pop(b.t, 0.4) : 1), b.c) }
        for pc in pieces {
            var p = Path(); p.move(to: CGPoint(x: pc.x, y: pc.y)); p.addLine(to: CGPoint(x: pc.x + pc.dx * cos(pc.rot), y: pc.y + pc.dy * cos(pc.rot)))
            ctx.stroke(p, with: .color(pc.c), style: StrokeStyle(lineWidth: R * 0.2, lineCap: .round))
        }
        // 쟁반과 도구
        let p0 = toolP(0), p3 = toolP(3), seat = ts * 1.08
        let r = CGRect(x: p0.x - seat * 1.3, y: p0.y - seat * 1.25, width: p3.x - p0.x + seat * 2.6, height: p3.y - p0.y + seat * 2.5)
        Qg.tray(ctx, r, seats: (0..<4).map { toolP($0) }, seat: seat, on: tool, t: T)
        for i in 0..<4 {
            let sel = tool == i, p = toolP(i)
            if sel, !fingers.isEmpty { continue }
            let up = sel ? ts * 0.14 : 0.0, wig = sel ? Qg.wob(pick, 0.3, speed: 20, fade: 6) : 0
            var c = ctx
            c.translateBy(x: p.x, y: p.y - up + sin(T * 1.6 + Double(i)) * 1.2); c.rotate(by: .radians(wig))
            c.volume(CGRect(x: -ts, y: -ts, width: ts * 2, height: ts * 2)) { l in drawTool(l, i, 0, 0, ts * 0.8) }
        }
        for p in fingers.values {
            let x = Double(p.x), y = Double(p.y) - ts * 1.1, flip = tool == 2 && x < cx
            Qe.shadow(ctx, x, y + ts * 1.7, ts * 0.7, o: 0.08)
            var c = ctx
            c.translateBy(x: x, y: y); c.scaleBy(x: flip ? -1.15 : 1.15, y: 1.15)
            c.volume(CGRect(x: -ts, y: -ts, width: ts * 2, height: ts * 2)) { l in drawTool(l, tool, 0, 0, ts) }
            if tool == 2 {                                              // 바람
                for j in 0..<3 {
                    let f = (T * 2.4 + Double(j) / 3).truncatingRemainder(dividingBy: 1)
                    c.fill(Path(roundedRect: CGRect(x: -ts * (1.3 + f * 1.3), y: -ts * (0.62 - Double(j) * 0.2), width: ts * 0.42, height: ts * 0.12), cornerRadius: ts * 0.06), with: .color(.white.opacity(0.85 * (1 - f))))
                }
            }
        }
        sparks.draw(ctx)
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        let x = Double(p.x), y = Double(p.y)
        switch phase {
        case .began:
            if let i = (0..<4).first(where: { hypot(x - toolP($0).x, y - toolP($0).y) < ts * 1.4 }) {
                if i == tool { if i == 1 { dye += 1 } else if i == 3 { bowC += 1 } }       // 다시 누르면 색이 바뀐다
                tool = i; pick = 0; S.thock(); Haptic.buzz(5); return
            }
            if hypot(x - Double(mirror.x), y - Double(mirror.y)) < mirrorR * 1.4 {
                guard mirrorT < 0 else { S.pop(); return }
                mirrorT = 0; pal.cheer(); Cheer.win(&sparks, cx, cy); sparks.hearts(cx, cy - R * 1.4)
                return
            }
            guard mirrorT < 0 else { S.pop(); sparks.hearts(x, y, n: 1); return }
            fingers[id] = p
            switch tool {
            case 0: snip = 0; S.click(false); cut(CGPoint(x: x - 16, y: y), CGPoint(x: x + 16, y: y))
            case 1: spray(p, sound: true); giggle = 0
            case 2: S.squish(0.5); Haptic.buzz(4)
            default:
                guard hypot(x - cx, y - cy - R * 0.6) < R * 3 else { S.pop(); return }
                bows.append(Bow(x: (x - cx) / R, y: (y - cy) / R, c: dyes[bowC % dyes.count])); bowC += 1
                if bows.count > 7 { bows.removeFirst() }
                Cheer.good(bows.count); poke = 0; giggle = 0; pal.cheer()
                fingers[id] = nil
            }
        case .moved:
            guard let prev = fingers[id] else { return }
            fingers[id] = p
            if tool == 0 { cut(prev, p) } else if tool == 1, hypot(x - Double(prev.x), y - Double(prev.y)) > 6 { spray(p, sound: false) }
        case .ended: fingers[id] = nil
        }
    }
}

extension Play {
    static let salon = Play(id: "salon", name: "미용실", hint: "머리를 자르고 물들이고 리본을 달아요.", make: { QeHost.make { SalonPlay() } }) { g, t in
        let d = g.pen(44, 50, k: 23), fur = Color(hex: 0xf8d488)
        for s in [-1.0, 1.0] { d.e(s * 0.76, -0.66, 0.3, 0.3, Color(hex: 0xe0b35e)) }
        d.p([(-0.6, 0.7), (0.6, 0.7), (1.1, 1.52), (-1.1, 1.52)], Color(hex: 0xdcd2f2))
        d.e(0, 0, 1, 0.98, fur); d.e(0, 0.36, 0.42, 0.3, Color(hex: 0xfdf3e0)); d.e(0, 0.24, 0.13, 0.09, Color(hex: 0x6a4a3a))
        d.eyes(0, 0.02, 0.36, 0.1); d.smile(0, 0.44, 0.13); d.blush(0, 0.3, 0.62)
        for i in 0..<11 {                                                     // 알록달록 머리 가닥
            let a = Double.pi - 0.3 + (Double.pi + 0.6) * Double(i) / 10, long = abs(cos(a)) > 0.5 ? 1.25 : 0.38
            d.l([(cos(a) * 0.92, sin(a) * 0.92), (cos(a) * 1.16 + sin(t * 2 + Double(i)) * 0.05, sin(a) * 0.92 + long)], [Color(hex: 0x9a5a2e), .coral, .sky][i % 3], 0.26)
        }
        d.p([(0.5, -0.86), (0.2, -1.1), (0.2, -0.62)], .coral); d.p([(0.5, -0.86), (0.8, -1.1), (0.8, -0.62)], .coral); d.e(0.5, -0.86, 0.1, 0.1, .cream)
        let o = 0.32 + sin(t * 4) * 0.22, sc = g.pen(80, 62, k: 17)           // 싹둑거리는 가위
        for sg in [-1.0, 1.0] {
            let b = sc.turned(0, 0.1, sg * o)
            b.l([(0, 0.25), (0, -0.95)], Color(hex: 0xaab4be), 0.2)
            b.g.stroke(ellipsePath(sg * 0.2 * 17, 0.62 * 17, 0.26 * 17, 0.3 * 17), with: .color(.coral), lineWidth: 0.17 * 17)
        }
        sc.e(0, 0.1, 0.1, 0.1, .ink)
    }
}
