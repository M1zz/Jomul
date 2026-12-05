import SwiftUI

/// 물 붓기: 욕실. 욕조에 걸친 나무 선반 위에 그릇들(컵, 구멍 난 컵, 깔때기)이 있고, 벽에는 큰 수도꼭지와 물레방아가 달려 있다.
/// 수도꼭지를 누르면 물이 나오고, 그릇을 끌어 밑에 대면 물이 찬다. 컵을 다른 그릇이나 물레방아 위로 가져가면 기울어 붓는다.
/// 구멍 난 컵은 비처럼 새고, 깔때기는 한 줄기로 흘려보내고, 물레방아는 물을 맞으면 돌며 종소리를 내고 물을 아래로 흘려보낸다.
/// 욕조에 뜬 오리가 지켜본다. 물은 높이와 방울로만 흉내 낸다.
final class PourPlay: ToyModel {
    private struct Cup { var kind: Int; var paint: Int; var x = 0.0, y = 0.0, tx = 0.0, ty = 0.0; var level = 0.0, tilt = 0.0, acc = 0.0; var held: Int?; var air = false; var land = 9.0, joy = 9.0 }
    private struct Drop { var x: Double, y: Double, vx: Double, vy: Double; var src: Int }   // src: 나온 그릇(-1 수도꼭지·손끝, -2 물레방아를 지난 물)
    private static let paints: [Color] = [.coral, .mustard, .sage, .plum]
    private static let water = Color(hex: 0x4fb3e8)

    private var clock = Clock(), sparks = Sparks()
    private var W = 0.0, H = 0.0
    private var u: Double { Qe.unit(W, H) }
    private var wide: Bool { W > H * 1.1 }
    private var span: Double { min(W, wide ? 1000 : 880) }
    private func fx(_ f: Double) -> Double { W / 2 + (f - 0.5) * span }
    private var cw: Double { min(u * 0.21, span * 0.2, 112) }
    private var ch: Double { cw * 1.18 }
    private var restY: Double { H * (wide ? 0.8 : 0.79) }      // 선반 윗면
    private var waterY: Double { restY + (H - restY) * 0.5 }   // 욕조 물 높이
    private func home(_ i: Int) -> Double { wide ? fx(0.27 + (cups.count > 3 ? 0.15 : 0.17) * Double(i)) : fx(0.2 + 0.6 * Double(i) / Double(max(1, cups.count - 1))) }
    private var spout: CGPoint { CGPoint(x: wide ? fx(0.1) : home(0), y: H * (wide ? 0.41 : 0.31)) }
    private var pipeY: Double { spout.y - u * (wide ? 0.13 : 0.2) }
    private var knobAt: CGPoint { CGPoint(x: spout.x, y: pipeY - clamp(u * 0.095, 36, 52) * 0.8) }
    private var wr: Double { min(u * 0.14, 84) }
    private var wheel: CGPoint { wide ? CGPoint(x: fx(0.89), y: restY - wr - u * 0.07) : CGPoint(x: fx(0.79), y: H * 0.53) }
    private var duck: CGPoint { CGPoint(x: fx(wide ? 0.55 : 0.6) + sin(clock.T * 0.5) * u * 0.05, y: waterY + 6 + sin(clock.T * 1.7) * 3) }
    private var cups: [Cup] = []
    private var drops: [Drop] = []
    private var tapRun = 0.0, tapAcc = 0.0, tapFingers: Set<Int> = [], knob = 0.0, knobTap = 9.0
    private var wheelA = 0.0, wheelV = 0.0, wheelStep = 0, gurgle = 0.0, quack = 9.0, played = false

    private func amount(_ kind: Int) -> Double { kind == 2 ? 0.07 : 0.02 }     // 방울 하나가 채우는 높이(깔때기는 얕다)
    private func emit(_ x: Double, _ y: Double, _ vx: Double, _ vy: Double, _ src: Int) {
        drops.append(Drop(x: x, y: y, vx: vx, vy: vy, src: src))
        if drops.count > 340 { drops.removeFirst(drops.count - 340) }
    }

    func tick(_ date: Date, _ size: CGSize) {
        let fresh = W != size.width || H != size.height
        W = size.width; H = size.height
        let dt = clock.step(date); sparks.tick(dt)
        if fresh {
            let n = Qe.pad(W, H) ? 4 : 3
            if cups.count != n { cups = (0..<n).map { Cup(kind: [0, 1, 2, 0][$0], paint: $0) } }
            for i in cups.indices { cups[i].x = home(i); cups[i].y = restY - ch / 2; cups[i].held = nil; cups[i].tx = cups[i].x }
            drops = []
            if Qe.demo == 1 { tapRun = 99; cups[0].level = 0.55; cups[1].level = 0.8; played = true }                 // (확인용) 물 받는 중
            if Qe.demo == 2 { cups[0].level = 1; cups[0].held = -99; cups[0].tx = wheel.x - cw * 0.5; cups[0].ty = wheel.y - wr - ch * 1.0; cups[0].x = cups[0].tx; cups[0].y = cups[0].ty; played = true }   // 물레방아에 붓는 중
        }
        if Qe.demo == 2 { cups[0].level = max(cups[0].level, 0.5) }
        let grav = H * 2.2
        knobTap += dt; quack += dt
        // 수도꼭지
        if !tapFingers.isEmpty { tapRun = max(tapRun, 1.5) }
        tapRun = max(0, tapRun - dt); knob += ((tapRun > 0 ? 1 : 0) - knob) * min(1, dt * 8)
        if tapRun > 0 { tapAcc += dt * 48; while tapAcc >= 1 { tapAcc -= 1; emit(spout.x + Double.random(in: -3...3), spout.y, 0, 140, -1) } }
        // 그릇
        for i in cups.indices {
            var c = cups[i]
            var want = 0.0, aim = CGPoint.zero
            c.land += dt; c.joy += dt
            if c.held != nil {
                c.x += (c.tx - c.x) * min(1, dt * 20); c.y += (c.ty - c.y) * min(1, dt * 20)
                if c.kind == 0, c.level > 0 {                // 다른 그릇이나 물레방아 위에 들고 있으면 그쪽으로 기울인다
                    var spots = cups.indices.filter { $0 != i }.map { CGPoint(x: cups[$0].x, y: cups[$0].y - ch / 2) }
                    spots.append(CGPoint(x: wheel.x, y: wheel.y - wr))
                    let under = spots.filter { abs($0.x - c.x) < cw * 1.4 && c.y + ch / 2 < $0.y - 4 }
                    if let t = under.min(by: { abs($0.x - c.x) < abs($1.x - c.x) }) { aim = t; want = t.x >= c.x ? 1 : -1 }
                }
            } else {
                let rest = restY - ch / 2
                c.x += (clamp(c.x, cw * 0.6, wide ? wheel.x - wr - cw * 0.7 : W - cw * 0.6) - c.x) * min(1, dt * 8)
                c.y += (rest - c.y) * min(1, dt * 11)
                if c.air, rest - c.y < 2 { c.air = false; c.land = 0; S.knock(.wood, 0.3); Haptic.buzz(4) }
            }
            c.tilt += (want - c.tilt) * min(1, dt * 7)
            if c.level <= 0 { c.acc = 0 }
            else if c.kind == 0, abs(c.tilt) > 0.6 {
                c.acc += dt * 40
                let dir = c.tilt > 0 ? 1.0 : -1.0, lx = dir * cw * 0.5, ly = -ch * 0.5
                let lip = CGPoint(x: c.x + lx * cos(c.tilt) - ly * sin(c.tilt), y: c.y + lx * sin(c.tilt) + ly * cos(c.tilt))
                let fall = sqrt(2 * max(10, aim.y - lip.y) / grav)          // 받는 곳 한가운데에 떨어지게 겨눈다
                while c.acc >= 1, c.level > 0 { c.acc -= 1; c.level = max(0, c.level - 0.02); emit(lip.x, lip.y, clamp((aim.x - lip.x) / fall, -400, 400) + Double.random(in: -8...8), 0, i) }
            } else if c.kind == 1 {                          // 구멍 셋으로 비처럼 샌다
                c.acc += dt * 24
                while c.acc >= 1, c.level > 0 { c.acc -= 1; c.level = max(0, c.level - 0.02); emit(c.x + Double(Int.random(in: -1...1)) * cw * 0.24, c.y + ch / 2 + 2, 0, 60, i) }
            } else if c.kind == 2 {                          // 깔때기는 받은 대로 한 줄기로 흘린다
                c.acc += dt * 50
                while c.acc >= 1, c.level > 0 { c.acc -= 1; c.level = max(0, c.level - 0.07); emit(c.x + Double.random(in: -2...2), c.y + ch / 2 + 2, 0, 80, i) }
            }
            cups[i] = c
        }
        // 물방울
        var keep: [Drop] = []
        keep.reserveCapacity(drops.count)
        for var d in drops {
            d.vy += grav * dt; d.x += d.vx * dt; d.y += d.vy * dt
            var gone = false
            for i in cups.indices where i != d.src && abs(cups[i].tilt) < 0.3 {
                let c = cups[i], mouth = c.y - ch / 2
                if abs(d.x - c.x) < cw * 0.58, d.y > mouth, d.y < mouth + ch * 0.6 {
                    gone = true
                    if c.level >= 1 {                        // 넘친다
                        sparks.add(3, c.x + (d.x >= c.x ? 1 : -1) * cw * 0.5, mouth, vx: (d.x >= c.x ? 70 : -70), vy: -90, life: 0.6, c: Self.water, size: 0.7)
                    } else {
                        cups[i].level = min(1, c.level + amount(c.kind))
                        if cups[i].level >= 1, c.kind != 2 { cups[i].joy = 0; S.glass(PENTA[6 + i], 0.4); Haptic.buzz(6); sparks.burst(c.x, mouth, n: 6, kind: 3, speed: 120, colors: [.white, Self.water]) }   // 가득!
                    }
                    break
                }
            }
            if !gone, d.src != -2, hypot(d.x - wheel.x, d.y - wheel.y) < wr {
                gone = true
                wheelV = clamp(wheelV + (d.x >= wheel.x - wr * 0.1 ? 0.3 : -0.3), -9, 9)
                if Int.random(in: 0..<3) == 0 { sparks.add(3, d.x, d.y, vx: wheelV * 25 + Double.random(in: -40...40), vy: -80, life: 0.5, c: Self.water, size: 0.6) }
                else if !wide { emit(wheel.x + Double.random(in: -0.5...0.5) * wr + wheelV * 3, wheel.y + wr * 0.9, wheelV * 8, 40, -2) }   // 물레방아를 지나 아래로 떨어진다
            }
            if !gone, d.y > restY {
                gone = true
                if Int.random(in: 0..<5) == 0 { sparks.add(3, d.x, restY, vx: Double.random(in: -70...70), vy: -110, life: 0.45, c: Self.water, size: 0.5) }
            }
            if !gone { keep.append(d) }
        }
        drops = keep
        gurgle -= dt
        if !drops.isEmpty, gurgle <= 0 { gurgle = Double.random(in: 0.16...0.24); S.drop(PENTA[Int.random(in: 4...9)], clamp(Double(drops.count) * 0.003, 0.05, 0.13)) }
        // 물레방아: 한 칸 돌 때마다 종소리
        wheelA += wheelV * dt; wheelV *= exp(-dt * 0.9)
        let step = Int((wheelA / (TAU / 8)).rounded(.down))
        if step != wheelStep { wheelStep = step; S.glass(PENTA[((step % 5) + 5) % 5 + 4], clamp(abs(wheelV) * 0.1, 0.12, 0.45)) }
    }

    // MARK: 그리기

    /// 욕실: 타일 벽, 창, 욕조와 물, 나무 선반
    private func drawRoom(_ ctx: GraphicsContext) {
        let T = clock.T, pad = Qe.pad(W, H), ts = clamp(u * 0.16, 62, 92)
        ctx.fill(Path(Qe.full(W, H)), with: .color(Color(hex: 0xdcedf2)))
        var tint = Path(), grout = Path(), x0 = fx(0.5) - ceil((fx(0.5) + BLEED) / ts) * ts, row = 0, y = restY - ceil((restY + BLEED) / ts) * ts
        while y < restY {                                           // 타일: 줄눈과 드문드문 물든 타일
            var x = x0 + (row % 2 == 0 ? 0 : ts / 2), col = 0
            while x < W + BLEED {
                if (row * 7 + col * 3) % 11 == 0 { tint.addRoundedRect(in: CGRect(x: x + 3, y: y + 3, width: ts - 6, height: ts - 6), cornerSize: CGSize(width: 8, height: 8)) }
                grout.addRect(CGRect(x: x - 1.5, y: y, width: 3, height: ts)); x += ts; col += 1
            }
            grout.addRect(CGRect(x: -BLEED, y: y - 1.5, width: W + BLEED * 2, height: 3)); y += ts; row += 1
        }
        ctx.fill(tint, with: .color(Color(hex: 0xc3e2ea, opacity: 0.8))); ctx.fill(grout, with: .color(.white.opacity(0.55)))
        // 창과 수건(넓은 화면에는 선반과 화분도)
        let wy = H * (wide ? 0.12 : 0.13), wh = min(H * (wide ? 0.26 : 0.17), ts * 2.2), ww = min(span * (wide ? 0.2 : 0.34), ts * 2.6)
        let wx = wide ? fx(0.52) : fx(0.7)
        Qe.window(ctx, CGRect(x: wx - ww / 2, y: wy, width: ww, height: wh), t: T, curtain: Color(hex: 0xf2a0b0))
        if pad || wide {
            let sx = wide ? fx(0.3) : fx(0.28), sy = wy + wh * 0.8
            Qe.shelf(ctx, sx, sy, ts * 1.9)
            Qe.plant(ctx, sx - ts * 0.5, sy, ts * 0.26, t: T, pot: .mustard)
            let b = ctx.pen(sx + ts * 0.42, sy, k: ts * 0.3)                    // 비누 병
            b.r(-0.42, -1.3, 0.84, 1.3, 0.22, Color(hex: 0xf2a0b0)); b.r(-0.14, -1.7, 0.28, 0.45, 0.08, .cream); b.r(-0.14, -1.75, 0.6, 0.16, 0.08, .cream); b.e(-0.2, -1.0, 0.07, 0.2, .white.opacity(0.5))
        }
        if pad {                                                      // 수건걸이
            let tx = wide ? fx(0.74) : fx(0.2), ty = wide ? wy + wh * 0.5 : H * 0.56, tw = ts * 1.1
            ctx.fill(Path(roundedRect: CGRect(x: tx - tw * 0.7, y: ty - 5, width: tw * 1.4, height: 10), cornerRadius: 5), with: .color(Color(hex: 0xaab4bd)))
            var towel = Path()
            towel.move(to: CGPoint(x: tx - tw * 0.5, y: ty - 6)); towel.addLine(to: CGPoint(x: tx + tw * 0.5, y: ty - 6)); towel.addLine(to: CGPoint(x: tx + tw * 0.5 + sin(T * 1.2) * 2, y: ty + tw * 1.25))
            towel.addLine(to: CGPoint(x: tx - tw * 0.5 + sin(T * 1.2) * 2, y: ty + tw * 1.25)); towel.closeSubpath()
            Qe.solid(ctx, towel, Color(hex: 0xfbe07a), under: 5)
            for f in [0.72, 0.84] { ctx.fill(Path(CGRect(x: tx - tw * 0.5, y: ty + tw * 1.25 * f, width: tw, height: tw * 0.07)), with: .color(.white.opacity(0.7))) }
        }
        // 욕조 안쪽과 물
        ctx.fill(Path(CGRect(x: -BLEED, y: restY, width: W + BLEED * 2, height: H - restY + BLEED)), with: .color(Color(hex: 0xf6fbfc)))
        ctx.fill(Path(CGRect(x: -BLEED, y: restY, width: W + BLEED * 2, height: (waterY - restY) * 0.9)), with: .linearGradient(Gradient(colors: [.black.opacity(0.1), .black.opacity(0.02)]), startPoint: CGPoint(x: 0, y: restY), endPoint: CGPoint(x: 0, y: waterY)))
        var wave = Path()
        wave.move(to: CGPoint(x: -BLEED, y: H + BLEED))
        var x = -BLEED
        while x <= W + BLEED + 14 { wave.addLine(to: CGPoint(x: x, y: waterY + sin(x * 0.028 + T * 1.6) * 3.5 + sin(x * 0.011 - T) * 2)); x += 14 }
        wave.addLine(to: CGPoint(x: W + BLEED, y: H + BLEED)); wave.closeSubpath()
        ctx.fill(wave, with: .linearGradient(Gradient(colors: [Color(hex: 0x9ad6ee), Color(hex: 0x6dbde2)]), startPoint: CGPoint(x: 0, y: waterY), endPoint: CGPoint(x: 0, y: H)))
        for i in 0..<7 { let f = Double(i); ctx.fill(ellipsePath(fx(0.08 + 0.14 * f) + sin(T * 0.8 + f) * 10, waterY + (H - waterY) * (0.35 + 0.3 * (f * 0.618).truncatingRemainder(dividingBy: 1)), u * 0.055, 2.5), with: .color(.white.opacity(0.45))) }
        // 물에 뜬 오리와 거품
        let dk = duck, hop = quack < 0.5 ? abs(sin(quack * 12)) * 12 * (1 - quack / 0.5) : 0, k = clamp(u * 0.07, 28, 40)
        ctx.fill(ellipsePath(dk.x, dk.y + 3, k * 1.3, k * 0.22), with: .color(.white.opacity(0.5)))
        ctx.thing(.duck, dk.x, dk.y + k * 0.25 - hop, k: k, t: T, a: quack < 0.5 ? quack * 2 : 0, flip: !played || tapRun > 0 ? false : sin(T * 0.25) > 0, sy: 1 + Qe.squash(quack, amp: 0.14), shadow: false)
        for i in 0..<5 {
            let f = Double(i), bx = fx(wide ? 0.18 : 0.14) + f * k * 0.5 + sin(T + f) * 3, by = waterY + 2 + sin(T * 1.7 + f * 2) * 2.5, r = k * (0.2 + 0.08 * sin(f * 2.2))
            ctx.fill(ellipsePath(bx, by - r * 0.5, r, r), with: .color(.white.opacity(0.85))); ctx.fill(ellipsePath(bx - r * 0.3, by - r * 0.8, r * 0.25, r * 0.15), with: .color(.white))
        }
        // 선반(욕조에 걸친 나무 널)
        let th = clamp(H * 0.04, 22, 34)
        ctx.fill(Path(CGRect(x: -BLEED, y: restY + th, width: W + BLEED * 2, height: 9)), with: .color(.black.opacity(0.1)))
        Qe.wood(ctx, CGRect(x: -BLEED, y: restY, width: W + BLEED * 2, height: th), radius: 0, .maple, under: 6)
    }

    private func drawTap(_ ctx: GraphicsContext) {
        let T = clock.T, s = spout, py = pipeY, pw = clamp(u * 0.085, 30, 46), metal = Color(hex: 0xb4c0cb), kr = clamp(u * 0.095, 36, 52)
        let idle = tapRun <= 0 && !played
        if idle { Qe.glow(ctx, knobAt.x, knobAt.y, kr * 1.9, .mustard, t: T, o: 0.55) }
        var p = Path(); p.move(to: CGPoint(x: -BLEED, y: py)); p.addLine(to: CGPoint(x: s.x - pw * 0.2, y: py))
        p.addQuadCurve(to: CGPoint(x: s.x, y: py + pw * 0.4), control: CGPoint(x: s.x, y: py)); p.addLine(to: CGPoint(x: s.x, y: s.y - pw * 0.4))
        ctx.stroke(p, with: .color(.black.opacity(0.08)), style: StrokeStyle(lineWidth: pw + 6, lineCap: .butt, lineJoin: .round))
        ctx.stroke(p, with: .color(Color(hex: 0x93a1ae)), style: StrokeStyle(lineWidth: pw, lineCap: .butt, lineJoin: .round))
        var hi = Path(); hi.move(to: CGPoint(x: -BLEED, y: py - pw * 0.12)); hi.addLine(to: CGPoint(x: s.x - pw * 0.3, y: py - pw * 0.12))
        ctx.stroke(p.applying(CGAffineTransform(translationX: -pw * 0.1, y: -pw * 0.1)), with: .color(metal), style: StrokeStyle(lineWidth: pw * 0.78, lineCap: .butt, lineJoin: .round))
        ctx.stroke(hi, with: .color(.white.opacity(0.5)), style: StrokeStyle(lineWidth: pw * 0.14, lineCap: .round))
        ctx.fill(Path(roundedRect: Qe.box(s.x, s.y - pw * 0.28, pw * 1.36, pw * 0.56), cornerRadius: pw * 0.2), with: .color(Color(hex: 0x93a1ae)))   // 물 나오는 주둥이
        ctx.fill(Path(roundedRect: Qe.box(s.x, s.y - pw * 0.36, pw * 1.36, pw * 0.36), cornerRadius: pw * 0.16), with: .color(metal))
        ctx.fill(Path(roundedRect: Qe.box(knobAt.x, (knobAt.y + py) / 2, pw * 0.42, py - knobAt.y + 4), cornerRadius: 4), with: .color(Color(hex: 0x93a1ae)))   // 손잡이 대
        // 꽃 모양 손잡이: 물이 나오면 돌아간다
        let sq = Qe.squash(knobTap, amp: 0.14)
        var k = ctx; k.translateBy(x: knobAt.x, y: knobAt.y); k.rotate(by: .radians(knob * 1.2 + sin(T * 2) * 0.04 + (idle ? sin(T * 3.2) * 0.08 : 0))); k.scaleBy(x: 1 + sq, y: 1 - sq)
        var lobes = Path()
        for i in 0..<4 { let a = Double(i) / 4 * TAU; lobes.addEllipse(in: CGRect(x: cos(a) * kr * 0.56 - kr * 0.48, y: sin(a) * kr * 0.56 - kr * 0.48, width: kr * 0.96, height: kr * 0.96)) }
        k.fill(lobes.applying(CGAffineTransform(translationX: 0, y: 5)), with: .color(Color(hex: 0xb9483a)))
        k.fill(lobes, with: .color(.coral))
        for i in 0..<4 { let a = Double(i) / 4 * TAU; k.fill(ellipsePath(cos(a) * kr * 0.62 - kr * 0.1, sin(a) * kr * 0.62 - kr * 0.14, kr * 0.14, kr * 0.07, -0.5), with: .color(.white.opacity(0.35))) }
        k.fill(ellipsePath(0, 0, kr * 0.36, kr * 0.36), with: .color(.cream)); k.fill(ellipsePath(0, 0, kr * 0.16, kr * 0.16), with: .color(Color(hex: 0x4fa3dc)))
    }

    private func drawWheel(_ ctx: GraphicsContext) {
        let w = wheel, wr = self.wr
        if wide {
            for sg in [-1.0, 1.0] { ctx.stroke(Path { $0.move(to: w); $0.addLine(to: CGPoint(x: w.x + sg * wr * 0.62, y: restY)) }, with: .color(Color(hex: 0xb58a58)), style: StrokeStyle(lineWidth: max(8, wr * 0.13), lineCap: .round)) }
        } else {                                                    // 벽에 붙은 받침
            ctx.fill(Path(roundedRect: CGRect(x: w.x - wr * 0.16, y: w.y - wr * 0.1, width: W + BLEED - w.x, height: wr * 0.2), cornerRadius: wr * 0.1), with: .color(Color(hex: 0xb58a58)))
            ctx.fill(Path(roundedRect: CGRect(x: w.x - wr * 0.16, y: w.y - wr * 0.1, width: W + BLEED - w.x, height: wr * 0.07), cornerRadius: wr * 0.03), with: .color(.white.opacity(0.25)))
        }
        ctx.fill(ellipsePath(w.x + 3, w.y + 7, wr, wr), with: .color(.black.opacity(0.08)))
        var g = ctx; g.translateBy(x: w.x, y: w.y); g.rotate(by: .radians(wheelA))
        g.stroke(ellipsePath(0, 0, wr * 0.62, wr * 0.62), with: .color(Color(hex: 0xc9a06c)), lineWidth: wr * 0.13)
        g.stroke(ellipsePath(0, -2, wr * 0.62, wr * 0.62), with: .color(.beech), lineWidth: wr * 0.1)
        for i in 0..<8 {
            var b = g; b.rotate(by: .radians(Double(i) / 8 * TAU))
            b.fill(Path(roundedRect: CGRect(x: wr * 0.1, y: -wr * 0.05, width: wr * 0.6, height: wr * 0.1), cornerRadius: 3), with: .color(.beech))
            let c = [Color.coral, .mustard, .sky, .sage][i % 4], cup = Path(roundedRect: CGRect(x: wr * 0.64, y: -wr * 0.22, width: wr * 0.34, height: wr * 0.44), cornerRadius: wr * 0.1)
            b.fill(cup, with: .color(c)); b.fill(Path(roundedRect: CGRect(x: wr * 0.86, y: -wr * 0.22, width: wr * 0.12, height: wr * 0.44), cornerRadius: wr * 0.06), with: .color(.black.opacity(0.14)))
        }
        g.fill(ellipsePath(0, 0, wr * 0.22, wr * 0.22), with: .color(Color(hex: 0xd9a92a))); g.fill(ellipsePath(0, 0, wr * 0.2, wr * 0.2), with: .color(.mustard))
        let f = Pen(g: ctx.pen(w.x, w.y, k: wr * 0.2).g, k: wr * 0.2)          // 가운데의 얼굴은 돌지 않는다
        f.eyes(0, -0.12, 0.34, 0.11); f.smile(0, 0.2, 0.22)
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0, !cups.isEmpty else { return }
        drawRoom(ctx)
        drawTap(ctx)
        drawWheel(ctx)
        for i in cups.indices where cups[i].held == nil { drawCup(ctx, cups[i]) }
        for i in cups.indices where cups[i].held != nil { drawCup(ctx, cups[i]) }
        var rain = Path(), glint = Path()
        for d in drops { rain.addEllipse(in: CGRect(x: d.x - 3.5, y: d.y - 7, width: 7, height: 13)); glint.addEllipse(in: CGRect(x: d.x - 2, y: d.y - 4.5, width: 2.2, height: 4)) }
        ctx.fill(rain, with: .color(Self.water.opacity(0.92))); ctx.fill(glint, with: .color(.white.opacity(0.7)))
        sparks.draw(ctx)
    }

    private func drawCup(_ ctx: GraphicsContext, _ c: Cup) {
        let cw = self.cw, ch = self.ch, col = Self.paints[c.paint], T = clock.T, lifted = c.held != nil
        if !lifted || restY - c.y < ch * 3 { Qe.shadow(ctx, c.x, restY + 2, cw * (lifted ? 0.42 : 0.55), o: lifted ? 0.06 : 0.12) }
        let sq = Qe.squash(c.land, amp: 0.12) + (c.joy < 0.6 ? -sin(c.joy / 0.6 * .pi) * 0.06 : 0)
        var g = ctx
        g.translateBy(x: c.x, y: c.y + ch / 2 + (lifted ? 0 : sin(T * 1.7 + Double(c.paint) * 2) * 1.2)); g.scaleBy(x: (1 - sq) * (lifted ? 1.06 : 1), y: (1 + sq) * (lifted ? 1.06 : 1)); g.translateBy(x: 0, y: -ch / 2)
        var pts: [(Double, Double)] = [(-0.5, -0.5), (0.5, -0.5), (0.4, 0.5), (-0.4, 0.5)]
        if c.kind == 2 { pts = [(-0.56, -0.5), (0.56, -0.5), (0.13, 0.08), (0.13, 0.5), (-0.13, 0.5), (-0.13, 0.08)] }
        var shape = Path()
        for (i, q) in pts.enumerated() { let pt = CGPoint(x: q.0 * cw, y: q.1 * ch); if i == 0 { shape.move(to: pt) } else { shape.addLine(to: pt) } }
        shape.closeSubpath()
        shape = shape.applying(CGAffineTransform(rotationAngle: c.tilt))
        g.fill(shape, with: .color(.white.opacity(0.72)))
        g.fill(shape, with: .color(col.opacity(0.22)))
        if c.level > 0.005 {                             // 물은 그릇이 기울어도 수평으로
            var wtr = g; wtr.clip(to: shape)
            let full = c.kind == 2 ? ch * 0.55 : ch, top = ch / 2 - (c.kind == 2 ? ch * 0.45 : 0) - c.level * full * 0.92 + sin(T * 5 + c.x * 0.1) * (lifted ? 2.5 : 0.8)
            wtr.fill(Path(CGRect(x: -cw * 2, y: top, width: cw * 4, height: ch * 3)), with: .color(Self.water.opacity(0.88)))
            wtr.fill(Path(CGRect(x: -cw * 2, y: top, width: cw * 4, height: 5)), with: .color(.white.opacity(0.4)))
        }
        var f = g; f.rotate(by: .radians(c.tilt))
        var shade = f; shade.clip(to: shape.applying(CGAffineTransform(rotationAngle: -c.tilt)))
        shade.fill(Path(CGRect(x: cw * 0.22, y: -ch, width: cw, height: ch * 2)), with: .color(col.opacity(0.14)))                      // 오른쪽 그늘
        shade.fill(Path(roundedRect: CGRect(x: -cw * 0.36, y: -ch * 0.36, width: cw * 0.09, height: ch * (c.kind == 2 ? 0.24 : 0.6)), cornerRadius: cw * 0.045), with: .color(.white.opacity(0.75)))   // 윤기
        g.stroke(shape, with: .color(col), style: StrokeStyle(lineWidth: max(5, cw * 0.075), lineJoin: .round))
        f.fill(Path(roundedRect: CGRect(x: -cw * (c.kind == 2 ? 0.62 : 0.56), y: -ch * 0.5 - cw * 0.06, width: cw * (c.kind == 2 ? 1.24 : 1.12), height: cw * 0.13), cornerRadius: cw * 0.065), with: .color(col))   // 도톰한 테두리
        if c.kind == 1 { for x in [-0.24, 0.0, 0.24] { f.fill(ellipsePath(x * cw, ch * 0.42, cw * 0.05, cw * 0.05), with: .color(Color(hex: 0x4a3a2e))) } }
        if c.kind != 2 {
            let d = Pen(g: f, k: cw), happy = c.joy < 1.2 || c.level >= 1
            if happy { for s in [-1.0, 1.0] { d.l([(s * 0.17 - 0.06, -0.06), (s * 0.17, -0.12), (s * 0.17 + 0.06, -0.06)], .ink, 0.035) } }
            else if (T + Double(c.paint) * 1.3).truncatingRemainder(dividingBy: 3.9) < 0.12 { for s in [-1.0, 1.0] { d.l([(s * 0.17 - 0.06, -0.08), (s * 0.17 + 0.06, -0.08)], .ink, 0.035) } }
            else { d.eyes(0, -0.08, 0.17, 0.058) }
            d.smile(0, 0.05, happy ? 0.1 : 0.08); d.blush(0, 0.05, 0.3)
        } else {
            let d = Pen(g: f, k: cw); d.eyes(0, -0.3, 0.15, 0.05); d.smile(0, -0.2, 0.06)
        }
    }

    // MARK: 손
    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        guard W > 0 else { return }
        switch phase {
        case .began:
            if hypot(p.x - spout.x, p.y - (pipeY + u * 0.02)) < max(66, u * 0.24) {
                tapFingers.insert(id); tapRun = max(tapRun, 3.5); knobTap = 0; played = true; S.tick(3); S.wood(PENTA[4], 0.3); Haptic.buzz(6)       // 한 번 눌러도 잠깐 흐르고, 누르고 있으면 계속 나온다
            } else if let i = cups.indices.filter({ cups[$0].held == nil && abs(p.x - cups[$0].x) < max(36, cw * 0.72) && abs(p.y - cups[$0].y) < max(42, ch * 0.72) }).min(by: { abs(cups[$0].x - p.x) < abs(cups[$1].x - p.x) }) {
                cups[i].held = id; cups[i].land = 0.05; S.pop(); Haptic.buzz(5); carry(i, p)
            } else if hypot(p.x - wheel.x, p.y - wheel.y) < max(48, wr * 1.2) {
                wheelV = clamp(wheelV + (p.x >= wheel.x ? 3 : -3), -9, 9); S.tick(5); Haptic.buzz(4)
            } else if hypot(p.x - duck.x, p.y - (duck.y - u * 0.04)) < max(44, u * 0.1) {       // 오리: 꽥
                quack = 0; S.boing(PENTA[7], 0.5); S.boing(PENTA[5], 0.3); Haptic.buzz(6)
                for j in 0..<5 { sparks.add(3, duck.x + Double(j - 2) * 9, waterY, vx: Double(j - 2) * 30, vy: -130, life: 0.5, c: .white, size: 0.7) }
            } else {                                         // 빈 곳을 누르면 손끝에서 물방울이 똑똑
                for _ in 0..<6 { emit(p.x + Double.random(in: -8...8), p.y - u * 0.05, Double.random(in: -40...40), Double.random(in: -160...(-40)), -1) }
                S.drop(PENTA[6], 0.3); Haptic.buzz(3)
            }
        case .moved:
            if let i = cups.firstIndex(where: { $0.held == id }) { carry(i, p) }
        case .ended:
            tapFingers.remove(id)
            if let i = cups.firstIndex(where: { $0.held == id }) { cups[i].held = nil; cups[i].air = true }
        }
    }
    /// 든 그릇은 손가락보다 조금 위에
    private func carry(_ i: Int, _ p: CGPoint) {
        cups[i].tx = clamp(p.x, cw * 0.6, W - cw * 0.6)
        cups[i].ty = clamp(p.y - ch * 0.6, H * 0.1 + ch / 2, restY - ch / 2)
    }
}

extension Play {
    static let pour = Play(id: "pour", name: "물 붓기", hint: "물을 받아서 옮겨 부어요.", make: { QeHost.make { PourPlay() } }) { g, t in
        let tilt = 0.85 + sin(t * 2) * 0.12, water = Color(hex: 0x4fb3e8)
        let low = g.pen(60, 86, k: 26)                                                                                  // 받는 컵(얼굴)
        low.p([(-0.5, -1.05), (0.5, -1.05), (0.4, 0), (-0.4, 0)], .white.opacity(0.85))
        let lv = 0.3 + (t * 0.25).truncatingRemainder(dividingBy: 1) * 0.55
        low.p([(-0.4 - lv * 0.1, -lv * 1.0), (0.4 + lv * 0.1, -lv * 1.0), (0.4, 0), (-0.4, 0)], water)
        low.l([(-0.5, -1.05), (-0.4, 0), (0.4, 0), (0.5, -1.05)], .mustard, 0.1); low.eyes(0, -0.62, 0.17, 0.06); low.smile(0, -0.48, 0.08)
        for i in 0..<4 { let f = (Double(i) * 0.25 + t * 1.3).truncatingRemainder(dividingBy: 1); g.fill(ellipsePath(58 + f * 2, 38 + f * 26, 2.6, 4.2), with: .color(water)) }
        var c = g                                                                                                       // 기울인 컵
        c.translateBy(x: 36, y: 34); c.rotate(by: .radians(tilt))
        let up = Pen(g: c, k: 24)
        up.p([(-0.5, -0.5), (0.5, -0.5), (0.4, 0.5), (-0.4, 0.5)], .white.opacity(0.85)); up.p([(0.1, -0.5), (0.5, -0.5), (0.4, 0.5), (0.3, 0.5)], water)
        up.l([(-0.5, -0.5), (-0.4, 0.5), (0.4, 0.5), (0.5, -0.5)], .coral, 0.1)
    }
}
