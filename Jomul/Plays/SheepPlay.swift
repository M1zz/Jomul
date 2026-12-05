import SwiftUI

/// 양 몰이: 손가락이 양치기 개다. 양은 손가락에서 달아나고(서로 조금 떨어지고, 개가 멀어지면 느려져 풀을 뜯는다),
/// 열린 문으로 몰아넣으면 매애 울고 울타리 등이 하나씩 켜진다. 다섯 마리가 다 들어가면 문이 닫히고 잠들었다가,
/// 우르르 뛰쳐나오고 우리는 맞은편으로 옮겨 간다.
final class SheepPlay: ToyModel {
    private struct Sheep { var x = 0.0, y = 0.0, vx = 0.0, vy = 0.0; var slot = -1; var flip = false; var ph = Double.random(in: 0...6); var joy = 9.0 }
    private var clock = Clock(), sparks = Sparks()
    private var W = 0.0, H = 0.0
    private var u: Double { Qe.unit(W, H) }
    private var wide: Bool { Qg.wide(W, H) }
    private var pad: Bool { Qe.pad(W, H) }
    private var k: Double { clamp(u * 0.078, 27, 47) }
    private var hz: Double { H * (wide ? 0.16 : 0.13) }                    // 풀밭이 시작되는 높이(그 위는 먼 하늘과 언덕)
    private var top: Double { hz + k * 2.4 }
    private var demoed = false
    private var flock: [Sheep] = []
    private var fingers: [Int: CGPoint] = [:]
    private var dog = CGPoint.zero, dogFlip = false, bark = 9.0
    private var pen = CGRect.zero, gate = CGPoint.zero, inward = (0.0, 0.0), gw = 0.0
    private var round = 0, doneT = -1.0, gateA = 1.0, count = 0, puff = 0.0

    /// 우리 자리: 세로 화면은 위/아래, 가로 화면은 오른쪽/왼쪽을 판마다 번갈아
    private func layout() {
        let odd = round % 2 == 1
        if H >= W {
            let w = min(W * 0.64, 520), h = min(H * 0.2, 280)
            pen = CGRect(x: (W - w) / 2, y: odd ? H * 0.95 - h : hz + k * 1.6, width: w, height: h)
            gate = CGPoint(x: W / 2, y: odd ? pen.minY : pen.maxY); inward = (0, odd ? 1 : -1)
        } else {
            let w = min(W * 0.22, 300), h = min(H * 0.56, 500), y = hz + (H - hz - h) * 0.55
            pen = CGRect(x: odd ? W * 0.05 : W * 0.95 - w, y: y, width: w, height: h)
            gate = CGPoint(x: odd ? pen.maxX : pen.minX, y: pen.midY); inward = (odd ? -1 : 1, 0)
        }
        gw = clamp(u * 0.14, 50, 80)
    }
    private func scatter() {
        flock = []; count = 0; doneT = -1; gateA = 1
        let keep = pen.insetBy(dx: -k * 2, dy: -k * 2)
        while flock.count < 5 {
            let p = CGPoint(x: Double.random(in: k * 2...(W - k * 2)), y: Double.random(in: top...(H - k)))
            if !keep.contains(p) { flock.append(Sheep(x: p.x, y: p.y)) }
        }
        dog = CGPoint(x: W / 2, y: H / 2)
    }
    private func slot(_ i: Int) -> CGPoint {
        let cols = pen.width > pen.height ? 3 : 2, rows = cols == 3 ? 2 : 3
        return CGPoint(x: pen.minX + pen.width * (Double(i % cols) + 0.5 + (i / cols == rows - 1 && cols == 3 ? 0.5 : 0)) / Double(cols),
                       y: pen.minY + pen.height * (Double(i / cols) + 0.92) / Double(rows))
    }

    func tick(_ date: Date, _ size: CGSize) {
        let fresh = W != Double(size.width) || H != Double(size.height)
        W = Double(size.width); H = Double(size.height)
        let dt = clock.step(date); sparks.tick(dt); bark += dt
        if fresh { layout(); scatter() }
        if !demoed {
            demoed = true
            if Qe.demo == 1 { for i in 0..<3 { flock[i].slot = i; let q = slot(i); flock[i].x = q.x; flock[i].y = q.y }; count = 3; fingers[-9] = CGPoint(x: W * 0.6, y: H * 0.62); dog = CGPoint(x: W * 0.6, y: H * 0.6) }   // (확인용) 셋은 들어갔고 둘을 모는 중
            if Qe.demo == 2 { for i in 0..<5 { flock[i].slot = i; let q = slot(i); flock[i].x = q.x; flock[i].y = q.y }; count = 5; doneT = 1.0 }   // (확인용) 다 들어가 잠들었다
        }
        if Qe.demo == 2 { doneT = min(doneT, 2.5) }
        gateA += ((doneT >= 0 ? 0 : 1) - gateA) * min(1, dt * 5)
        if doneT >= 0 {
            doneT += dt; puff += dt
            if puff > 0.55, doneT > 0.8 { puff = 0; let q = slot(Int.random(in: 0..<5)); sparks.add(6, q.x, q.y - k * 1.6, vy: -30, life: 1.3, size: 0.6) }
            if doneT > 3.4 {   // 우르르 뛰쳐나온다. 우리는 맞은편으로
                for i in flock.indices {
                    let a = Double.random(in: 0...TAU)
                    flock[i].slot = -1; flock[i].joy = 0
                    flock[i].vx = -inward.0 * u * 0.9 + cos(a) * u * 0.5; flock[i].vy = -inward.1 * u * 0.9 + sin(a) * u * 0.5
                }
                sparks.burst(pen.midX, pen.midY, n: 10, kind: 4); S.animal(1); S.boing(PENTA[4], 0.5)
                round += 1; count = 0; doneT = -1; layout()
            }
        }
        let R = u * 0.42, dogs = fingers.filter { $0.key != -9 }.values.map { CGPoint(x: $0.x, y: $0.y - u * 0.05) }
        for i in flock.indices {
            var s = flock[i]; s.joy += dt
            if s.slot >= 0 {
                let q = slot(s.slot); s.x += (q.x - s.x) * min(1, dt * 5); s.y += (q.y - s.y) * min(1, dt * 5)
                flock[i] = s; continue
            }
            var ax = 0.0, ay = 0.0
            for d in dogs {   // 개에게서 달아난다(가까울수록 세게)
                let dx = s.x - d.x, dy = s.y - d.y, r = max(1, hypot(dx, dy))
                if r < R { let f = (1 - r / R) * u * 7; ax += dx / r * f; ay += dy / r * f }
            }
            for j in flock.indices where j != i && flock[j].slot < 0 {   // 서로 조금 떨어진다
                let dx = s.x - flock[j].x, dy = s.y - flock[j].y, r = max(1, hypot(dx, dy))
                if r < k * 2.6 { let f = (1 - r / (k * 2.6)) * u * 3; ax += dx / r * f; ay += dy / r * f }
            }
            let gx = gate.x - s.x, gy = gate.y - s.y, gr = max(1, hypot(gx, gy))
            if !dogs.isEmpty, gr < gw * 1.6, hypot(s.vx, s.vy) > u * 0.05 {   // 문 앞에서는 살짝 빨려 든다
                ax += (gx / gr + inward.0) * u * 1.6; ay += (gy / gr + inward.1) * u * 1.6
            }
            ax += cos(clock.T * 0.4 + s.ph * 3) * u * 0.05; ay += sin(clock.T * 0.33 + s.ph * 5) * u * 0.05   // 풀 뜯으며 어슬렁
            let damp = exp(-2.6 * dt)
            s.vx = (s.vx + ax * dt) * damp; s.vy = (s.vy + ay * dt) * damp
            let sp = hypot(s.vx, s.vy), cap = u * 0.85
            if sp > cap { s.vx *= cap / sp; s.vy *= cap / sp }
            let px = s.x, py = s.y
            s.x = clamp(s.x + s.vx * dt, k * 1.4, W - k * 1.4); s.y = clamp(s.y + s.vy * dt, top, H - k * 0.5)
            if abs(s.vx) > u * 0.04 { s.flip = s.vx > 0 }
            if pen.contains(CGPoint(x: s.x, y: s.y)) {
                let along = inward.0 == 0 ? abs(s.x - gate.x) : abs(s.y - gate.y)
                let depth = (s.x - gate.x) * inward.0 + (s.y - gate.y) * inward.1
                if doneT < 0, along < gw * 0.95, depth < k * 2 {   // 문으로 들어왔다
                    s.slot = count; s.joy = 0; count += 1
                    S.animal(1); Cheer.good(count); sparks.hearts(s.x, s.y - k * 2, n: 1)
                    if count == flock.count { doneT = 0; puff = 0; Cheer.win(&sparks, pen.midX, pen.midY); S.knock(.wood, 0.6) }
                } else if !pen.contains(CGPoint(x: s.x, y: py)) { s.y = py; s.vy *= -0.4 }   // 울타리에 막히면 따라 미끄러진다
                else if !pen.contains(CGPoint(x: px, y: s.y)) { s.x = px; s.vx *= -0.4 }
                else { s.x = px; s.y = py; s.vx *= -0.4; s.vy *= -0.4 }
            }
            flock[i] = s
        }
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        switch phase {
        case .began:
            fingers[id] = p; bark = 0
            S.drum(PENTA[2] * 0.6, 0.45); Haptic.buzz(4)
            for j in 0..<4 { sparks.add(3, p.x, p.y, vx: Double(j - 2) * 50 + 25, vy: -160, life: 0.5, c: Color(hex: 0x6fc98a)) }
        case .moved: fingers[id] = p
        case .ended: fingers[id] = nil
        }
        if phase != .ended {
            let q = CGPoint(x: p.x, y: clamp(p.y - u * 0.05, top, H))
            if abs(q.x - dog.x) > 3 { dogFlip = q.x > dog.x }
            dog = q
        }
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        let T = clock.T, s = u
        // 먼 하늘과 언덕, 헛간. 그 아래로는 내려다본 풀밭
        Qg.skyHills(ctx, W, H, hz: hz, t: T, clouds: false)
        let bk = clamp(s * 0.1, 34, 56), bx = W * (wide ? 0.5 : 0.84)
        Qg.cottage(ctx, bx, hz + bk * 0.1, bk, wall: 0xd9705a, roof: 0x8a5c4a, t: T, smoke: false)
        let bd = ctx.pen(bx, hz + bk * 0.1, k: bk); bd.r(-0.2, -0.5, 0.4, 0.5, 0.04, Color(hex: 0xfdf3e0)); bd.l([(-0.18, -0.46), (0.18, -0.04)], Color(hex: 0xd9705a), 0.05); bd.l([(0.18, -0.46), (-0.18, -0.04)], Color(hex: 0xd9705a), 0.05)
        Qe.tree(ctx, bx - bk * 1.5, hz + bk * 0.14, bk * 0.6, t: T, shadow: false); Qe.tree(ctx, W * (wide ? 0.2 : 0.1), hz + bk * 0.12, bk * 0.7, t: T, leaf: 0x7ccf9f, shadow: false)
        Qg.meadow(ctx, W, H, top: hz + bk * 0.1, t: T, tufts: pad ? 34 : 20)
        // 우리: 짚 바닥, 울타리, 문, 등
        let straw = Path(roundedRect: pen.insetBy(dx: -k * 0.2, dy: -k * 0.2), cornerRadius: k * 0.6)
        ctx.fill(straw.offsetBy(dx: 0, dy: 3), with: .color(.black.opacity(0.06)))
        ctx.fill(straw, with: .color(Color(hex: 0xf0dcae)))
        for i in 0..<18 {
            let x = pen.minX + Qg.rnd(i, 0.618) * pen.width, y = pen.minY + Qg.rnd(i, 0.371) * pen.height, a = Qg.rnd(i, 0.27) * 3
            var p = Path(); p.move(to: CGPoint(x: x - cos(a) * k * 0.3, y: y - sin(a) * k * 0.12)); p.addLine(to: CGPoint(x: x + cos(a) * k * 0.3, y: y + sin(a) * k * 0.12))
            ctx.stroke(p, with: .color(Color(hex: i % 2 == 0 ? 0xd9bf82 : 0xfbeccb)), style: StrokeStyle(lineWidth: 3, lineCap: .round))
        }
        let tan = (-inward.1, inward.0), c = [CGPoint(x: pen.minX, y: pen.minY), CGPoint(x: pen.maxX, y: pen.minY), CGPoint(x: pen.maxX, y: pen.maxY), CGPoint(x: pen.minX, y: pen.maxY)]
        let g0 = CGPoint(x: gate.x - tan.0 * gw, y: gate.y - tan.1 * gw), g1 = CGPoint(x: gate.x + tan.0 * gw, y: gate.y + tan.1 * gw)
        if doneT < 0, !fingers.isEmpty { Qe.glow(ctx, gate.x, gate.y, gw * 1.3, .white, t: T, o: 0.6) }                 // 문은 여기
        var rails = Path()
        for i in 0..<4 {
            let a = c[i], b = c[(i + 1) % 4]
            if abs((b.x - a.x) * (gate.y - a.y) - (b.y - a.y) * (gate.x - a.x)) < 1 {
                let near0 = hypot(a.x - g0.x, a.y - g0.y) < hypot(a.x - g1.x, a.y - g1.y)
                rails.move(to: a); rails.addLine(to: near0 ? g0 : g1); rails.move(to: near0 ? g1 : g0); rails.addLine(to: b)
            } else { rails.move(to: a); rails.addLine(to: b) }
        }
        let rw = clamp(k * 0.34, 9, 14)
        func post(_ l: GraphicsContext, _ q: CGPoint, _ col: Color = .beech) {
            l.fill(Path(roundedRect: CGRect(x: q.x - rw * 0.75, y: q.y - rw * 2.3, width: rw * 1.5, height: rw * 3.1), cornerRadius: rw * 0.6), with: .color(Color(hex: 0x9a744a)))
            l.fill(Path(roundedRect: CGRect(x: q.x - rw * 0.75, y: q.y - rw * 2.6, width: rw * 1.5, height: rw * 3.1), cornerRadius: rw * 0.6), with: .color(col))
            l.fill(ellipsePath(q.x - rw * 0.2, q.y - rw * 2.2, rw * 0.3, rw * 0.2), with: .color(.white.opacity(0.35)))
        }
        ctx.volume(pen.insetBy(dx: -rw * 2, dy: -rw * 3)) { l in
            for (dy, col, w) in [(rw * 0.5, Color(hex: 0x9a744a), rw), (-rw * 0.1, Color.beech, rw), (-rw * 0.3, Color.white.opacity(0.3), rw * 0.25)] {
                l.stroke(rails.offsetBy(dx: 0, dy: dy - rw * 0.6), with: .color(col), style: StrokeStyle(lineWidth: w, lineCap: .round))
            }
            var x = pen.minX + gw; while x < pen.maxX - gw * 0.5 { for y in [pen.minY, pen.maxY] where !(inward.0 == 0 && abs(y - gate.y) < 1 && abs(x - gate.x) < gw * 1.2) { post(l, CGPoint(x: x, y: y)) }; x += gw * 1.1 }
            var y = pen.minY + gw; while y < pen.maxY - gw * 0.5 { for x in [pen.minX, pen.maxX] where !(inward.1 == 0 && abs(x - gate.x) < 1 && abs(y - gate.y) < gw * 1.2) { post(l, CGPoint(x: x, y: y)) }; y += gw * 1.1 }
            for q in c { post(l, q) }
            for q in [g0, g1] { post(l, q, Color(hex: 0xc99a62)) }
            // 문: 두 기둥에서 바깥으로 팔 벌리듯 젖혀진 나무 문짝 한 쌍(세로 널 셋, 가로대 둘, 빗장대, 경첩과 고리)
            let a = gateA * 2.1, gh = rw * 3.1   // 직각을 넘겨 바깥으로 활짝(깔때기 모양으로 양을 맞는다)
            func bar(_ p0: CGPoint, _ p1: CGPoint, _ w: Double, _ c: UInt32, _ under: UInt32) {
                var b = Path(); b.move(to: p0); b.addLine(to: p1)
                l.stroke(b.offsetBy(dx: 0, dy: w * 0.3), with: .color(Color(hex: under)), style: StrokeStyle(lineWidth: w, lineCap: .round))
                l.stroke(b, with: .color(Color(hex: c)), style: StrokeStyle(lineWidth: w, lineCap: .round))
                l.stroke(b.offsetBy(dx: 0, dy: -w * 0.22), with: .color(.white.opacity(0.28)), style: StrokeStyle(lineWidth: w * 0.22, lineCap: .round))
            }
            for (hinge, sg) in [(g0, 1.0), (g1, -1.0)] {
                let dx = sg * tan.0 * cos(a) - inward.0 * sin(a), dy = sg * tan.1 * cos(a) - inward.1 * sin(a), len = gw * 0.97
                func gp(_ f: Double, _ h: Double) -> CGPoint { CGPoint(x: hinge.x + dx * len * f, y: hinge.y + dy * len * f - gh * h) }
                var sh = Path(); sh.move(to: gp(0.1, 0)); sh.addLine(to: gp(1, 0))
                l.stroke(sh.offsetBy(dx: rw * 0.35, dy: rw * 0.55), with: .color(.black.opacity(0.1)), style: StrokeStyle(lineWidth: rw * 1.1, lineCap: .round))
                for j in 0..<3 {
                    let f = 0.24 + Double(j) * 0.27, w = 0.11
                    var pk = Path(); pk.move(to: gp(f - w, 0.04)); pk.addLine(to: gp(f - w, 0.9)); pk.addQuadCurve(to: gp(f + w, 0.9), control: gp(f, 1.14)); pk.addLine(to: gp(f + w, 0.04)); pk.closeSubpath()
                    l.fill(pk.offsetBy(dx: rw * 0.12, dy: rw * 0.14), with: .color(Color(hex: 0xa97a48)))
                    l.fill(pk, with: .color(Color(hex: j % 2 == 0 ? 0xf2d09a : 0xe8bf82)))
                }
                bar(gp(0.04, 0.26), gp(0.99, 0.26), rw * 0.6, 0xd9a868, 0xa97a48); bar(gp(0.04, 0.72), gp(0.99, 0.72), rw * 0.6, 0xd9a868, 0xa97a48)
                bar(gp(0.1, 0.3), gp(0.92, 0.68), rw * 0.4, 0xc99458, 0x9a6e40)
                bar(gp(1, 0.04), gp(1, 0.96), rw * 0.72, 0xd9a868, 0xa97a48)
                for h in [0.26, 0.72] { l.fill(Path(roundedRect: Qe.box(gp(0.06, h).x, gp(0.06, h).y, rw * 0.8, rw * 0.46), cornerRadius: rw * 0.15), with: .color(Color(hex: 0x6b5a4c))) }   // 경첩
                if sg > 0 { l.stroke(ellipsePath(gp(1, 0.52).x, gp(1, 0.52).y + rw * 0.3, rw * 0.3, rw * 0.36), with: .color(Color(hex: 0x6b5a4c)), lineWidth: max(2.2, rw * 0.2)) }       // 고리
            }
        }
        let depth = inward.0 == 0 ? pen.height : pen.width, span = (inward.0 == 0 ? pen.width : pen.height) / 5.6
        for i in 0..<5 {                                                                                                // 들어온 수만큼 켜지는 등
            let x = gate.x + inward.0 * depth + tan.0 * Double(i - 2) * span, y = gate.y + inward.1 * depth + tan.1 * Double(i - 2) * span - rw * 2.8
            let lit = i < count, lr = clamp(k * 0.42, 11, 17)
            if lit { Qe.glow(ctx, x, y, lr * 2.6, .mustard, t: T + Double(i), o: 0.75) }
            ctx.fill(Path(roundedRect: CGRect(x: x - 2, y: y, width: 4, height: rw * 1.6), cornerRadius: 2), with: .color(Color(hex: 0x9a744a)))
            Qb.ball(ctx, x, y, lr * (lit ? 1 + sin(T * 4 + Double(i)) * 0.06 : 1), lit ? Qb.mustard : 0xf3ead8)
        }
        // 양과 개(아래쪽에 있는 것이 앞)
        let asleep = doneT > 0.8
        for sh in flock.sorted(by: { $0.y < $1.y }) {
            let run = hypot(sh.vx, sh.vy) / s, hop = sh.slot < 0 ? abs(sin(T * 14 + sh.ph)) * min(1, run * 3) * k * 0.35 : (sh.joy < 0.5 ? sin(sh.joy / 0.5 * .pi) * k * 0.5 : 0)
            let breathe = asleep && sh.slot >= 0 ? 0.82 + sin(T * 2 + sh.ph) * 0.04 : 1 + sin(T * 2.2 + sh.ph) * 0.03
            ctx.thing(.sheep, sh.x, sh.y - hop, k: k, t: T, a: sh.joy < 0.5 ? sh.joy / 0.5 : 0, flip: sh.flip, sx: 2 - breathe, sy: breathe)
            if asleep, sh.slot >= 0 { let f = (T * 0.5 + sh.ph).truncatingRemainder(dividingBy: 1); Qg.twinkle(ctx, sh.x + k * (0.6 + f * 0.4), sh.y - k * (1.5 + f), 3 + k * 0.12 * (1 - f), .white.opacity(1 - f)) }
        }
        drawDog(ctx)
        sparks.draw(ctx)
    }

    /// 양치기 개(손가락 바로 위에서 뛴다): 흰 몸에 검은 얼룩, 짖을 때 폴짝
    private func drawDog(_ ctx: GraphicsContext) {
        let dk = k * 1.25, T = clock.T, busy = !fingers.isEmpty
        let hop = bark < 0.25 ? sin(bark / 0.25 * .pi) * dk * 0.5 : (busy ? abs(sin(T * 12)) * dk * 0.12 : 0), y = dog.y + dk * 0.4 - hop
        Qe.shadow(ctx, dog.x, dog.y + dk * 0.45, dk * 0.85, o: 0.12)
        var g = ctx; g.translateBy(x: dog.x, y: y); g.scaleBy(x: dogFlip ? -1 : 1, y: 1)
        g.volume(CGRect(x: -dk * 1.4, y: -dk * 2, width: dk * 2.8, height: dk * 2.2)) { l in
            let d = Pen(g: l, k: dk), wag = sin(T * (busy ? 16 : 5)) * 0.3, W0 = Color(hex: 0xfdfaf2), B = Color(hex: 0x3a4055)
            d.turned(0.56, -0.74, wag).l([(0, 0), (0.34, -0.42)], B, 0.17); d.turned(0.56, -0.74, wag).e(0.38, -0.47, 0.1, 0.1, W0)
            for (i, x) in [-0.36, -0.12, 0.2, 0.42].enumerated() { let sw = busy ? sin(T * 18 + Double(i) * 1.6) * 0.14 : 0; d.l([(x, -0.42), (x + sw, -0.06)], i % 2 == 0 ? B : W0, 0.18); d.e(x + sw - 0.03, -0.03, 0.12, 0.07, W0) }
            Qe.solid(l, ellipsePath(0.06 * dk, -0.62 * dk, 0.66 * dk, 0.42 * dk), W0, under: dk * 0.07, shade: 0.12)
            d.e(0.32, -0.72, 0.36, 0.3, B); d.e(-0.24, -0.5, 0.12, 0.1, B)
            Qe.solid(l, ellipsePath(-0.52 * dk, -1.06 * dk, 0.4 * dk, 0.36 * dk), W0, under: dk * 0.05, shade: 0.1)
            d.e(-0.3, -1.24, 0.2, 0.3, B, 0.5); d.e(-0.36, -1.1, 0.2, 0.2, B)
            d.e(-0.82, -0.98, 0.2, 0.15, W0); d.e(-0.96, -1.02, 0.08, 0.065, B)
            d.e(-0.58, -1.12, 0.07, 0.08, B); d.e(-0.6, -1.15, 0.026, 0.026, .white); d.e(-0.4, -1.12, 0.065, 0.075, W0); d.e(-0.4, -1.12, 0.045, 0.05, B)
            d.e(-0.56, -0.92, 0.09, 0.06, Color(hex: 0xe9867a, opacity: 0.5))
            if bark < 0.3 || busy { d.e(-0.78, -0.82, 0.08, 0.12, Color(hex: 0xee7f8f)) } else { d.smile(-0.76, -0.88, 0.09) }
            d.e(-0.2, -0.9, 0.1, 0.2, .coral, -0.5)
        }
    }
}

extension Play {
    static let sheep = Play(id: "sheep", name: "양 몰이", hint: "양을 살살 몰아 우리에 넣어요.", make: { QeHost.make { SheepPlay() } }) { g, t in
        g.fill(Path(roundedRect: CGRect(x: 52, y: 62, width: 44, height: 26), cornerRadius: 6), with: .color(Color(hex: 0xf0dcae)))
        let d = g.pen(74, 86, k: 16)                                               // 울타리와 켜진 등
        for y in [-0.5, -1.0] { d.r(-1.3, y - 0.09, 2.6, 0.18, 0.08, .beech) }
        for x in [-1.25, -0.42, 0.42, 1.25] { d.r(x - 0.13, -1.4, 0.26, 1.4, 0.1, Color(hex: 0xc99a62)) }
        d.e(0, -1.72, 0.2, 0.2, .mustard); d.e(0, -1.72, 0.34, 0.34, Color.mustard.opacity(0.3 + 0.2 * sin(t * 4)))
        g.thing(.sheep, 34 + sin(t * 1.4) * 5, 86 - abs(sin(t * 5.6)) * 3, k: 16, t: t, flip: true, shadow: false)
        g.thing(.sheep, 76, 80, k: 11, t: t, shadow: false)
    }
}
