import SwiftUI

/// 물 붓기: 욕조 선반에 수도꼭지, 그릇 셋(컵, 구멍 난 컵, 깔때기), 물레방아가 있다.
/// 수도꼭지를 누르면 물이 나오고, 그릇을 끌어 밑에 대면 물이 찬다. 컵을 다른 그릇이나 물레방아 위로 가져가면 기울어 붓는다.
/// 구멍 난 컵은 비처럼 새고, 깔때기는 한 줄기로 흘려보내고, 물레방아는 물을 맞으면 돌며 종소리를 낸다. 물은 높이와 방울로만 흉내 낸다.
final class PourPlay: ToyModel {
    private struct Cup { var kind: Int; var x = 0.0, y = 0.0, tx = 0.0, ty = 0.0; var level = 0.0, tilt = 0.0, acc = 0.0; var held: Int?; var air = false }
    private struct Drop { var x: Double, y: Double, vx: Double, vy: Double; var src: Int }
    private static let paints: [Color] = [.coral, .mustard, .sage]
    private static let water = Color(hex: 0x4fb3e8)

    private var clock = Clock(), sparks = Sparks()
    private var W = 0.0, H = 0.0
    private var u: Double { min(W, H) }
    private var cw: Double { min(u * 0.17, W * 0.15) }
    private var ch: Double { cw * 1.18 }
    private var restY: Double { H * 0.84 }                   // 선반 윗면
    private var spout: CGPoint { CGPoint(x: W * 0.13, y: H * 0.26) }
    private var wr: Double { u * 0.125 }
    private var wheel: CGPoint { CGPoint(x: W * 0.86, y: restY - wr - u * 0.07) }
    private var cups = [Cup(kind: 0), Cup(kind: 1), Cup(kind: 2)]
    private var drops: [Drop] = []
    private var tapRun = 0.0, tapAcc = 0.0, tapFingers: Set<Int> = [], knob = 0.0
    private var wheelA = 0.0, wheelV = 0.0, wheelStep = 0, gurgle = 0.0

    private func amount(_ kind: Int) -> Double { kind == 2 ? 0.07 : 0.02 }     // 방울 하나가 채우는 높이(깔때기는 얕다)
    private func emit(_ x: Double, _ y: Double, _ vx: Double, _ vy: Double, _ src: Int) {
        drops.append(Drop(x: x, y: y, vx: vx, vy: vy, src: src))
        if drops.count > 320 { drops.removeFirst(drops.count - 320) }
    }

    func tick(_ date: Date, _ size: CGSize) {
        let fresh = W != size.width || H != size.height
        W = size.width; H = size.height
        let dt = clock.step(date); sparks.tick(dt)
        if fresh {
            for i in 0..<3 { cups[i].x = W * (0.27 + 0.165 * Double(i)); cups[i].y = restY - ch / 2; cups[i].held = nil; cups[i].tx = cups[i].x }
            drops = []
        }
        let grav = H * 2.2
        // 수도꼭지
        if !tapFingers.isEmpty { tapRun = max(tapRun, 1.5) }
        tapRun = max(0, tapRun - dt); knob += ((tapRun > 0 ? 1 : 0) - knob) * min(1, dt * 8)
        if tapRun > 0 { tapAcc += dt * 45; while tapAcc >= 1 { tapAcc -= 1; emit(spout.x + Double.random(in: -3...3), spout.y, 0, 140, -1) } }
        // 그릇
        for i in 0..<3 {
            var c = cups[i]
            var want = 0.0, aim = CGPoint.zero
            if c.held != nil {
                c.x += (c.tx - c.x) * min(1, dt * 20); c.y += (c.ty - c.y) * min(1, dt * 20)
                if c.kind == 0, c.level > 0 {                // 다른 그릇이나 물레방아 위에 들고 있으면 그쪽으로 기울인다
                    var spots = (0..<3).filter { $0 != i }.map { CGPoint(x: cups[$0].x, y: cups[$0].y - ch / 2) }
                    spots.append(CGPoint(x: wheel.x, y: wheel.y - wr))
                    let under = spots.filter { abs($0.x - c.x) < cw * 1.4 && c.y + ch / 2 < $0.y - 4 }
                    if let t = under.min(by: { abs($0.x - c.x) < abs($1.x - c.x) }) { aim = t; want = t.x >= c.x ? 1 : -1 }
                }
            } else {
                let rest = restY - ch / 2
                c.x += (clamp(c.x, cw * 0.6, wheel.x - wr - cw * 0.7) - c.x) * min(1, dt * 8)
                c.y += (rest - c.y) * min(1, dt * 9)
                if c.air, rest - c.y < 2 { c.air = false; S.knock(.wood, 0.3) }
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
            for i in 0..<3 where i != d.src && abs(cups[i].tilt) < 0.3 {
                let c = cups[i], mouth = c.y - ch / 2
                if abs(d.x - c.x) < cw * 0.58, d.y > mouth, d.y < mouth + ch * 0.6 {
                    gone = true
                    if c.level >= 1 { sparks.add(3, c.x + (d.x >= c.x ? 1 : -1) * cw * 0.5, mouth, vx: (d.x >= c.x ? 70 : -70), vy: -90, life: 0.6, c: Self.water, size: 0.7) }   // 넘친다
                    else { cups[i].level = min(1, c.level + amount(c.kind)) }
                    break
                }
            }
            if !gone, hypot(d.x - wheel.x, d.y - wheel.y) < wr {
                gone = true
                wheelV = clamp(wheelV + (d.x >= wheel.x - wr * 0.1 ? 0.3 : -0.3), -9, 9)
                if Int.random(in: 0..<3) == 0 { sparks.add(3, d.x, d.y, vx: wheelV * 25 + Double.random(in: -40...40), vy: -80, life: 0.5, c: Self.water, size: 0.6) }
            }
            if !gone, d.y > restY {
                gone = true
                if Int.random(in: 0..<5) == 0 { sparks.add(3, d.x, restY, vx: Double.random(in: -70...70), vy: -110, life: 0.45, c: Self.water, size: 0.5) }
            }
            if !gone { keep.append(d) }
        }
        drops = keep
        gurgle -= dt
        if !drops.isEmpty, gurgle <= 0 { gurgle = 0.2; S.drop(PENTA[Int.random(in: 4...9)], 0.1) }
        // 물레방아: 한 칸 돌 때마다 종소리
        wheelA += wheelV * dt; wheelV *= exp(-dt * 0.9)
        let step = Int((wheelA / (TAU / 8)).rounded(.down))
        if step != wheelStep { wheelStep = step; S.glass(PENTA[((step % 5) + 5) % 5 + 4], clamp(abs(wheelV) * 0.1, 0.12, 0.45)) }
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        Backdrops.room(ctx, W, H, wall: 0xe2f2f6, floor: 0x8fd0ea, floorY: 0.9)
        let T = clock.T
        for i in 0..<8 { ctx.fill(Path(CGRect(x: W * Double(i) / 7 - 1.5, y: -BLEED, width: 3, height: H * 0.9 + BLEED)), with: .color(.white.opacity(0.5))) }   // 타일 줄
        for i in 0..<6 { ctx.fill(ellipsePath(W * (0.1 + 0.17 * Double(i)) + sin(T + Double(i)) * 8, H * 0.95 + Double(i % 2) * H * 0.02, u * 0.06, 2.5), with: .color(.white.opacity(0.5))) }
        ctx.fill(Path(roundedRect: CGRect(x: -BLEED, y: restY + 5, width: W + BLEED * 2, height: H * 0.045), cornerRadius: 6), with: .color(Color(hex: 0xb58a58)))
        ctx.fill(Path(roundedRect: CGRect(x: -BLEED, y: restY, width: W + BLEED * 2, height: H * 0.045), cornerRadius: 6), with: .color(.maple))
        // 수도꼭지
        let s = spout, py = s.y - u * 0.1, pipe = StrokeStyle(lineWidth: u * 0.055, lineCap: .round, lineJoin: .round)
        var p = Path(); p.move(to: CGPoint(x: -BLEED, y: py)); p.addLine(to: CGPoint(x: s.x, y: py)); p.addLine(to: s)
        ctx.volume(CGRect(x: 0, y: py, width: s.x, height: u * 0.1)) { l in
            l.stroke(p, with: .color(Color(hex: 0xaab4bd)), style: pipe)
            var k = l; k.translateBy(x: s.x, y: py); k.rotate(by: .radians(knob * 1.2 + sin(T * 2) * 0.04))
            for a in [0.0, Double.pi / 2] { k.fill(Path(roundedRect: CGRect(x: -u * 0.06, y: -u * 0.016, width: u * 0.12, height: u * 0.032), cornerRadius: u * 0.016).applying(CGAffineTransform(rotationAngle: a)), with: .color(.coral)) }
            k.fill(ellipsePath(0, 0, u * 0.026, u * 0.026), with: .color(.cream))
        }
        // 물레방아
        let w = wheel
        for sg in [-1.0, 1.0] { ctx.stroke(Path { $0.move(to: w); $0.addLine(to: CGPoint(x: w.x + sg * wr * 0.6, y: restY)) }, with: .color(.walnut), style: StrokeStyle(lineWidth: 6, lineCap: .round)) }
        var g = ctx; g.translateBy(x: w.x, y: w.y); g.rotate(by: .radians(wheelA))
        g.volume(CGRect(x: -wr, y: -wr, width: wr * 2, height: wr * 2)) { l in
            l.stroke(ellipsePath(0, 0, wr * 0.62, wr * 0.62), with: .color(.beech), lineWidth: wr * 0.1)
            for i in 0..<8 {
                var b = l; b.rotate(by: .radians(Double(i) / 8 * TAU))
                b.fill(Path(roundedRect: CGRect(x: wr * 0.1, y: -wr * 0.04, width: wr * 0.6, height: wr * 0.08), cornerRadius: 2), with: .color(.beech))
                b.fill(Path(roundedRect: CGRect(x: wr * 0.66, y: -wr * 0.2, width: wr * 0.3, height: wr * 0.4), cornerRadius: wr * 0.08), with: .color([Color.coral, .mustard, .sky, .sage][i % 4]))
            }
            l.fill(ellipsePath(0, 0, wr * 0.2, wr * 0.2), with: .color(.mustard))
        }
        for i in 0..<3 where cups[i].held == nil { drawCup(ctx, cups[i]) }
        for i in 0..<3 where cups[i].held != nil { drawCup(ctx, cups[i]) }
        var rain = Path()
        for d in drops { rain.addEllipse(in: CGRect(x: d.x - 2.5, y: d.y - 5, width: 5, height: 10)) }
        ctx.fill(rain, with: .color(Self.water.opacity(0.9)))
        sparks.draw(ctx)
    }

    private func drawCup(_ ctx: GraphicsContext, _ c: Cup) {
        let cw = self.cw, ch = self.ch, col = Self.paints[c.kind]
        var g = ctx
        g.translateBy(x: c.x, y: c.y + (c.held == nil ? sin(clock.T * 1.7 + Double(c.kind) * 2) * 1.5 : 0))
        var pts: [(Double, Double)] = [(-0.5, -0.5), (0.5, -0.5), (0.39, 0.5), (-0.39, 0.5)]
        if c.kind == 2 { pts = [(-0.55, -0.5), (0.55, -0.5), (0.11, 0.08), (0.11, 0.5), (-0.11, 0.5), (-0.11, 0.08)] }
        var shape = Path()
        for (i, q) in pts.enumerated() { let pt = CGPoint(x: q.0 * cw, y: q.1 * ch); if i == 0 { shape.move(to: pt) } else { shape.addLine(to: pt) } }
        shape.closeSubpath()
        shape = shape.applying(CGAffineTransform(rotationAngle: c.tilt))
        g.volume(CGRect(x: -cw, y: -ch, width: cw * 2, height: ch * 2)) { l in
            l.fill(shape, with: .color(.white.opacity(0.6)))
            l.fill(shape, with: .color(col.opacity(0.3)))
            if c.level > 0.005 {                             // 물은 그릇이 기울어도 수평으로
                var wtr = l; wtr.clip(to: shape)
                let full = c.kind == 2 ? ch * 0.55 : ch
                wtr.fill(Path(CGRect(x: -cw * 2, y: ch / 2 - (c.kind == 2 ? ch * 0.45 : 0) - c.level * full * 0.92, width: cw * 4, height: ch * 3)), with: .color(Self.water.opacity(0.85)))
            }
            l.stroke(shape, with: .color(col), style: StrokeStyle(lineWidth: max(4, cw * 0.07), lineJoin: .round))
            var f = l; f.rotate(by: .radians(c.tilt))
            if c.kind == 1 { for x in [-0.24, 0.0, 0.24] { f.fill(ellipsePath(x * cw, ch * 0.4, cw * 0.045, cw * 0.045), with: .color(.ink)) } }
            if c.kind != 2 { let d = Pen(g: f, k: cw); d.eyes(0, -0.1, 0.16, 0.05); d.smile(0, 0.03, 0.08); d.blush(0, 0.02, 0.28) }
        }
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        guard W > 0 else { return }
        switch phase {
        case .began:
            if hypot(p.x - spout.x, p.y - (spout.y - u * 0.08)) < max(50, u * 0.17) {
                tapFingers.insert(id); tapRun = max(tapRun, 3.5); S.tick(3); Haptic.buzz(6)       // 한 번 눌러도 잠깐 흐르고, 누르고 있으면 계속 나온다
            } else if let i = (0..<3).filter({ cups[$0].held == nil && abs(p.x - cups[$0].x) < max(34, cw * 0.75) && abs(p.y - cups[$0].y) < max(40, ch * 0.75) }).min(by: { abs(cups[$0].x - p.x) < abs(cups[$1].x - p.x) }) {
                cups[i].held = id; S.pop(); Haptic.buzz(5); carry(i, p)
            } else if hypot(p.x - wheel.x, p.y - wheel.y) < max(44, wr * 1.2) {
                wheelV = clamp(wheelV + (p.x >= wheel.x ? 3 : -3), -9, 9); S.tick(5); Haptic.buzz(4)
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
    static let pour = Play(id: "pour", name: "물 붓기", hint: "물을 받아서 옮겨 부어요.", make: { PourPlay() }) { g, t in
        var c = g
        c.translateBy(x: 38, y: 46); c.rotate(by: .radians(0.8 + sin(t * 2) * 0.1))
        c.fill(Pen(g: c, k: 22).path([(-0.5, -0.5), (0.5, -0.5), (0.4, 0.5), (-0.4, 0.5)]), with: .color(.coral))
        for i in 0..<3 { g.fill(ellipsePath(58, 52 + (Double(i) * 11 + t * 30).truncatingRemainder(dividingBy: 33), 2.5, 4), with: .color(.sky)) }
        g.fill(Path(roundedRect: CGRect(x: 46, y: 70, width: 26, height: 16), cornerRadius: 3), with: .color(.mustard))
    }
}
