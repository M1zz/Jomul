import SwiftUI

/// 빵빵 버스: 마을을 달리는 버스를 옆에서 본다. 버스의 곳곳이 저마다 무언가를 한다.
/// 바퀴(더 빨리 돌며 부릉), 와이퍼(끌면 쓱쓱 빗방울을 닦는다), 나팔(빵빵), 문(열리고 손님이 타거나 내린다),
/// 창문(손님이 손을 흔든다), 전조등(켜면 마을에 저녁이 온다). 정류장 표지판이 지나갈 때 누르면 버스가 서고 기다리던 동물들이 탄다.
final class BusPlay: ToyModel {
    private struct Hop { var kind: K; var from: CGPoint, to: CGPoint; var board: Bool; var seat: Int; var t = 0.0 }
    private static let riders: [K] = [.chick, .frog, .penguin, .bear, .owl, .duck, .sheep, .squirrel]
    private static let town: [K] = [.house, .tree, .cabin, .pine, .house, .stall, .tree, .pine]
    private static let winX = [-0.86, -0.46, -0.06]

    private var clock = Clock(), sparks = Sparks()
    private var W = 0.0, H = 0.0
    private var scroll = 0.0, speed = 0.0, boost = 0.0, wheelA = 0.0, putt = 0.0
    private var seats: [K?] = [.chick, nil, nil], wave = [9.0, 9.0, 9.0]
    private var door = 0.0, doorTo = 0.0, halt = 0.0, doorJob = -1.0
    private var signW = 0.0, waiting: [K] = [.frog, .penguin], stopping = false, atStop = false, used = false, boardIn = 0.0, signWig = 9.0
    private var hops: [Hop] = [], strays: [(kind: K, wx: Double)] = []
    private var lights = false, dusk = 0.0, honk = 9.0, honk2 = -1.0, jig = 9.0
    private var wiper = -0.55, wiperId: Int?, wipeDir = 0.0, wet = 1.0

    private var wide: Bool { W > H * 1.15 }
    private var k: Double { min(W * 0.43, H * 0.45) }                     // 버스 길이의 반
    private var cx: Double { W / 2 }
    private var ry: Double { wide ? H * 0.8 : H * 0.72 }                  // 바퀴가 닿는 길
    private var walkY: Double { ry + k * 0.24 }                           // 앞쪽 보도(동물들이 서는 곳)
    private var doorPt: CGPoint { CGPoint(x: cx + k * 0.47, y: ry - k * 0.2) }
    private var signPt: CGPoint { CGPoint(x: signW - scroll, y: ry - k * 1.32) }
    private func waitAt(_ j: Int) -> CGPoint { CGPoint(x: signPt.x + k * (0.3 + 0.32 * Double(j)), y: walkY) }

    private func alight() {
        guard let i = (0..<3).filter({ seats[$0] != nil }).randomElement(), let kd = seats[i] else { return }
        seats[i] = nil; S.boing(PENTA[4], 0.5)
        hops.append(Hop(kind: kd, from: doorPt, to: CGPoint(x: doorPt.x - k * Double.random(in: 0.5...0.9), y: walkY), board: false, seat: i))
    }
    /// 문만 눌렀을 때: 자리가 있으면 새 손님이 타고, 아니면 한 마리가 내린다
    private func doorAction() {
        if let s = seats.firstIndex(where: { $0 == nil }), seats.allSatisfy({ $0 == nil }) || Bool.random() {
            let from = CGPoint(x: doorPt.x + k * 0.5, y: walkY)
            sparks.burst(from.x, from.y - k * 0.15, n: 8, speed: 140); S.pop()
            hops.append(Hop(kind: Self.riders.randomElement() ?? .chick, from: from, to: doorPt, board: true, seat: s))
        } else { alight() }
    }

    func tick(_ date: Date, _ size: CGSize) {
        let first = W == 0
        W = Double(size.width); H = Double(size.height)
        if first { signW = W * 1.3 }
        let dt = clock.step(date); sparks.tick(dt)
        jig += dt; honk += dt; signWig += dt; wet = min(1, wet + dt / 6); boost = max(0, boost - dt / 3)
        dusk += ((lights ? 1 : 0) - dusk) * min(1, dt * 2)
        door += (doorTo - door) * min(1, dt * 8)
        for i in 0..<3 { wave[i] += dt }
        if honk2 > 0 { honk2 -= dt; if honk2 <= 0 { S.boing(PENTA[3], 0.8); honk = 0 } }
        let before = scroll, cruise = k * 0.55
        if stopping {                                                    // 표지판이 문 앞에 오도록 살살 선다
            let target = signW - doorPt.x
            scroll += (target - scroll) * min(1, dt * 2.5)
            if abs(target - scroll) < 3 { stopping = false; atStop = true; doorTo = 1; boardIn = 0.7; speed = 0; S.squish(0.7); S.thock() }
        } else {
            let want = atStop || halt > 0 ? 0 : cruise * (1 + 1.6 * boost)
            speed += (want - speed) * min(1, dt * (want == 0 ? 5 : 1.5))
            scroll += speed * dt
        }
        wheelA += (scroll - before) / (k * 0.2)
        putt += abs(scroll - before) / (k * 0.3)
        if putt > 1 { putt = 0; S.drum(52, 0.06 + boost * 0.16) }         // 엔진 소리
        if halt > 0, !atStop {
            halt -= dt
            if doorJob > 0 { doorJob -= dt; if doorJob <= 0 { doorAction() } }
            if halt <= 0 { if hops.isEmpty { doorTo = 0; S.knock(.wood, 0.4) } else { halt = 0.3 } }
        }
        if atStop {
            boardIn -= dt
            if boardIn <= 0, hops.isEmpty {
                if waiting.isEmpty { atStop = false; used = true; halt = 0.9; Cheer.win(&sparks, doorPt.x, ry - k) }
                else if let s = seats.firstIndex(where: { $0 == nil }) {
                    let from = waitAt(0), kd = waiting.removeFirst()
                    hops.append(Hop(kind: kd, from: from, to: doorPt, board: true, seat: s)); boardIn = 0.25; S.pop()
                } else { alight(); boardIn = 0.25 }                       // 자리가 없으면 한 마리가 먼저 내린다
            }
        }
        for i in hops.indices { hops[i].t += dt / 0.55 }
        for h in hops where h.t >= 1 {
            if h.board { seats[h.seat] = h.kind; wave[h.seat] = 0; Cheer.good(h.seat) } else { strays.append((h.kind, h.to.x + scroll)); S.pop() }
        }
        hops.removeAll { $0.t >= 1 }
        strays.removeAll { $0.wx - scroll < -100 }
        if signPt.x < -k * 0.4, !stopping, !atStop {                      // 다음 정류장
            signW = scroll + W * Double.random(in: 1.3...1.9); used = false
            waiting = Array(Self.riders.shuffled().prefix(Int.random(in: 1...2)))
        }
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        let T = clock.T, k = k, hz = ry - k
        Backdrops.outdoor(ctx, W, H, hz: hz / H, night: dusk > 0.5, t: T)
        if dusk > 0.5 { ctx.thing(.moon, W * 0.18, H * 0.2, k: min(W, H) * 0.05, t: T, on: true, shadow: false) }
        else { ctx.fill(ellipsePath(W * 0.18, H * 0.16 + dusk * H * 0.1, min(W, H) * 0.05, min(W, H) * 0.05), with: .color(.mustard)) }
        let gap = max(150, k * 0.9), sk = k * (wide ? 0.2 : 0.3), back = scroll * 0.5   // 먼 마을은 천천히 지나간다
        for i in Int((back - 120) / gap)...Int((back + W + 120) / gap) + 1 {
            let kind = Self.town[((i * 5 + 3) % 8 + 8) % 8]
            ctx.thing(kind, Double(i) * gap - back, hz + k * 0.03, k: sk * (kind == .house || kind == .cabin ? 1 : 0.8), t: T, on: dusk > 0.5)
        }
        ctx.fill(Path(CGRect(x: -BLEED, y: -BLEED, width: W + BLEED * 2, height: H + BLEED * 2)), with: .color(Color(hex: 0x24304f, opacity: dusk * 0.5)))
        ctx.fill(Path(CGRect(x: -BLEED, y: ry - k * 0.32, width: W + BLEED * 2, height: k * 0.44)), with: .color(Color(hex: 0x8a8f99)))
        ctx.fill(Path(CGRect(x: -BLEED, y: ry + k * 0.12, width: W + BLEED * 2, height: H - ry + BLEED)), with: .color(Color(hex: dusk > 0.5 ? 0xb8ad94 : 0xe9dcc0)))
        for i in 0..<8 {                                                 // 길 위의 점선
            let span = W + 200, x = span - (scroll + Double(i) * span / 8).truncatingRemainder(dividingBy: span) - 100
            ctx.fill(Path(roundedRect: CGRect(x: x, y: ry + k * 0.03, width: k * 0.22, height: k * 0.035), cornerRadius: 2), with: .color(.white.opacity(0.75)))
        }
        if lights { var beam = Path(); beam.move(to: CGPoint(x: cx + k * 0.98, y: ry - k * 0.32)); beam.addLine(to: CGPoint(x: cx + k * 2.6, y: ry - k * 0.7)); beam.addLine(to: CGPoint(x: cx + k * 2.6, y: ry + k * 0.1)); beam.closeSubpath()
            ctx.fill(beam, with: .color(Color(hex: 0xfff3a0, opacity: 0.4))) }
        let bounce = (jig < 0.4 ? abs(sin(jig * 20)) * k * 0.03 * (1 - jig / 0.4) : 0) + sin(wheelA * 0.5) * k * 0.006
        Backdrops.shadow(ctx, cx, ry + k * 0.02, k * 1.05)
        var g = ctx
        g.translateBy(x: cx, y: ry - bounce)
        g.volume(CGRect(x: -k * 1.1, y: -k * 1.2, width: k * 2.2, height: k * 1.2)) { l in
            let d = Pen(g: l, k: k), glass = Color(hex: dusk > 0.5 ? 0xfff3c4 : 0xcfe9f2), hk = honk < 0.3 ? 1 - honk / 0.3 : 0
            d.p([(0.02, -1.03), (0.2 + hk * 0.04, -1.03 - 0.04), (0.44 + hk * 0.08, -1.2 - hk * 0.06), (0.44 + hk * 0.08, -0.9)], .coral); d.e(0.06, -1.03, 0.08, 0.08, .ink)   // 나팔
            d.r(-1, -0.95, 2, 0.8, 0.14, .mustard); d.r(-1, -0.44, 2, 0.09, 0.02, Color(hex: 0xd9a82a)); d.r(-1.03, -0.22, 2.06, 0.09, 0.04, Color(hex: 0x9aa3ab))
            for (i, x) in Self.winX.enumerated() {                       // 창문과 손님
                let r = CGRect(x: x * k, y: -0.84 * k, width: 0.34 * k, height: 0.34 * k)
                l.fill(Path(roundedRect: r, cornerRadius: k * 0.05), with: .color(glass))
                if let kd = seats[i] {
                    var w = l; w.clip(to: Path(roundedRect: r, cornerRadius: k * 0.05))
                    let a = wave[i] < 0.7 ? wave[i] / 0.7 : 0
                    w.thing(kd, (x + 0.17) * k, (-0.46 - abs(sin(a * TAU)) * 0.06) * k + sin(T * 2 + Double(i)) * 1.5, k: k * 0.18, t: T, a: a, shadow: false)
                    if a > 0 { w.fill(ellipsePath((x + 0.29) * k, (-0.7 + sin(a * 20) * 0.04) * k, k * 0.04, k * 0.05), with: .color(.cream)) }   // 흔드는 손
                }
            }
            d.r(0.34, -0.84, 0.26, 0.67, 0.03, Color(hex: 0x3a4a5a))       // 문
            for s in [0.0, 1.0] {
                let w = 0.13 * (1 - door * 0.85), x = s == 0 ? 0.34 : 0.6 - w
                d.r(x, -0.84, w, 0.67, 0.02, Color(hex: 0xe8b030)); d.r(x + w * 0.15, -0.78, w * 0.7, 0.3, 0.02, glass)
            }
            let wr = CGRect(x: 0.64 * k, y: -0.84 * k, width: 0.32 * k, height: 0.39 * k)   // 앞 유리, 운전하는 곰, 와이퍼
            l.fill(Path(roundedRect: wr, cornerRadius: k * 0.05), with: .color(glass))
            var w = l; w.clip(to: Path(roundedRect: wr, cornerRadius: k * 0.05))
            w.thing(.bear, 0.78 * k, -0.4 * k, k: k * 0.16, t: T, shadow: false)
            for q in [(0.7, -0.74), (0.86, -0.7), (0.76, -0.6), (0.9, -0.56), (0.68, -0.52)] { w.fill(ellipsePath(q.0 * k, q.1 * k, k * 0.016, k * 0.024), with: .color(Color.sky.opacity(wet * 0.8))) }
            d.l([(0.8, -0.46), (0.8 + sin(wiper) * 0.33, -0.46 - cos(wiper) * 0.33)], .ink, 0.035)
            d.e(0.975, -0.32, 0.06, 0.09, lights ? Color(hex: 0xfff3a0) : .cream)   // 전조등
            for wx in [-0.6, 0.6] {                                      // 바퀴
                d.e(wx, -0.2, 0.2, 0.2, .ink)
                let wh = d.turned(wx, -0.2, wheelA); wh.e(0, 0, 0.1, 0.1, Color(hex: 0xcfd6da))
                for j in 0..<3 { let s = wh.turned(0, 0, Double(j) * TAU / 6); s.r(-0.015, -0.17, 0.03, 0.34, 0.01, Color(hex: 0xcfd6da)) }
            }
        }
        let s = signPt, wig = signWig < 0.5 ? sin(signWig * 30) * 0.15 * (1 - signWig / 0.5) : 0, sr = k * 0.17   // 정류장 표지판(버스 앞쪽 보도에 선다)
        ctx.fill(Path(roundedRect: CGRect(x: s.x - 3, y: s.y, width: 6, height: walkY - s.y), cornerRadius: 3), with: .color(Color(hex: 0x6b7480)))
        var sg = ctx
        sg.translateBy(x: s.x, y: s.y); sg.rotate(by: .radians(wig))
        if !used { sg.fill(ellipsePath(0, 0, sr * (1.25 + sin(T * 4) * 0.1), sr * (1.25 + sin(T * 4) * 0.1)), with: .color(.white.opacity(0.45))) }
        sg.fill(ellipsePath(0, 0, sr, sr), with: .color(used ? Color(hex: 0x8fb4cf) : .sky)); sg.stroke(ellipsePath(0, 0, sr * 0.86, sr * 0.86), with: .color(.white), lineWidth: 2.5)
        let sd = Pen(g: sg, k: sr)
        sd.r(-0.5, -0.32, 1, 0.5, 0.1, .white); sd.e(-0.26, 0.24, 0.12, 0.12, .white); sd.e(0.26, 0.24, 0.12, 0.12, .white)
        for (j, kd) in waiting.enumerated() { let p = waitAt(j); ctx.thing(kd, p.x, p.y - abs(sin(T * 3 + Double(j))) * k * 0.03, k: k * 0.17, t: T) }
        for st in strays { ctx.thing(st.kind, st.wx - scroll, walkY, k: k * 0.17, t: T, a: (T * 1.5).truncatingRemainder(dividingBy: 1), flip: true) }
        for h in hops {                                                  // 폴짝 타고 내리는 손님
            let e = h.t, sc = h.board ? 1 - e * 0.35 : 0.65 + e * 0.35
            ctx.thing(h.kind, h.from.x + (h.to.x - h.from.x) * e, h.from.y + (h.to.y - h.from.y) * e - sin(e * .pi) * k * 0.3, k: k * 0.17 * sc, t: T, a: e, shadow: false)
        }
        sparks.draw(ctx)
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        let k = k, ux = (p.x - cx) / k, uy = (p.y - ry) / k
        if phase == .ended { if wiperId == id { wiperId = nil }; return }
        if phase == .moved || (ux > 0.62 && ux < 1.0 && uy > -0.92 && uy < -0.44 && hypot(ux - 0.975, uy + 0.32) >= 0.2) {   // 와이퍼를 끈다
            if phase == .began { wiperId = id; S.squish(0.5); Haptic.buzz(4) }
            guard wiperId == id else { return }
            let a = clamp(atan2(ux - 0.8, -(uy + 0.46)), -0.62, 0.62), dir = a > wiper + 0.02 ? 1.0 : (a < wiper - 0.02 ? -1.0 : wipeDir)
            if dir != wipeDir { wipeDir = dir; S.squish(0.45); Haptic.buzz(3) }
            if abs(a - wiper) > 0.03, wet > 0.2 { sparks.add(3, p.x, p.y, vx: dir * 90, vy: -120, life: 0.5, c: .sky) }
            if abs(a - wiper) > 0.01 { wet = max(0, wet - abs(a - wiper) * 1.2) }
            wiper = a
            return
        }
        if hypot(p.x - signPt.x, p.y - signPt.y) < max(46, k * 0.32) {    // 정류장 표지판: 버스가 선다
            signWig = 0; S.bell(PENTA[7] * 2, 0.5); Haptic.buzz(8)
            if !used, !stopping, !atStop, halt <= 0 { stopping = true; boost = 0 }
            return
        }
        for j in waiting.indices where hypot(p.x - waitAt(j).x, p.y - (waitAt(j).y - k * 0.15)) < max(40, k * 0.2) { S.pop(); sparks.hearts(waitAt(j).x, waitAt(j).y - k * 0.4, n: 1); Haptic.buzz(4); return }
        for wx in [-0.6, 0.6] where hypot(ux - wx, uy + 0.2) < 0.32 {     // 바퀴: 부릉
            boost = 1; S.drum(70, 0.7); S.boing(98, 0.5); Haptic.buzz(9)
            for j in 0..<4 { sparks.add(6, p.x - 10, ry - 6, vx: -80 - Double(j) * 30, vy: -20, life: 0.7, size: 0.7) }
            return
        }
        if hypot(ux - 0.975, uy + 0.32) < 0.22 { lights.toggle(); S.click(lights); S.glass(PENTA[lights ? 8 : 4], 0.5); Haptic.buzz(7); return }   // 전조등
        if ux > 0.3, ux < 0.64, uy > -0.88, uy < -0.1 {                   // 문
            S.thock(); Haptic.buzz(7)
            if !stopping, !atStop { doorTo = 1; halt = max(halt, 2.0); if doorJob <= 0, hops.isEmpty { doorJob = door > 0.5 ? 0.15 : 0.7 } }
            return
        }
        for (i, x) in Self.winX.enumerated() where ux > x - 0.03 && ux < x + 0.37 && uy > -0.9 && uy < -0.46 {   // 창문
            wave[i] = 0; Haptic.buzz(5)
            if seats[i] != nil { S.pop(); S.glass(PENTA[5 + i], 0.5); sparks.hearts(p.x, p.y - k * 0.2, n: 1) } else { S.glass(PENTA[8], 0.3) }
            return
        }
        if ux > 0, ux < 0.58, uy > -1.32, uy < -0.86 {                    // 나팔: 빵빵
            honk = 0; honk2 = 0.17; S.boing(PENTA[3], 0.8); Haptic.buzz(10)
            for j in 0..<2 { sparks.add(5, p.x + Double(j) * 16, ry - k * 1.2, vx: 30, vy: -70, life: 1.0) }
            return
        }
        if abs(ux) < 1.03, uy > -0.96, uy < 0.02 { jig = 0; S.knock(.wood, 0.6); Haptic.buzz(5); return }   // 차체: 덜컹
        S.tick(Int.random(in: 0...4)); sparks.add(0, p.x, p.y, vy: -90, life: 0.6)
    }
}

extension Play {
    static let bus = Play(id: "bus", name: "빵빵 버스", hint: "버스 바퀴, 문, 나팔을 눌러 봐요.", make: { BusPlay() }) { g, t in
        let d = g.pen(50, 86 - abs(sin(t * 6)) * 1.2, k: 34)
        d.r(-1, -0.95, 2, 0.8, 0.14, .mustard)
        for x in [-0.84, -0.42, 0.0] { d.r(x, -0.84, 0.34, 0.32, 0.05, Color(hex: 0xcfe9f2)) }
        d.r(0.44, -0.84, 0.22, 0.62, 0.03, Color(hex: 0xe8b030)); d.r(0.72, -0.84, 0.24, 0.36, 0.05, Color(hex: 0xcfe9f2))
        for wx in [-0.6, 0.6] { d.e(wx, -0.2, 0.2, 0.2, .ink); let w = d.turned(wx, -0.2, t * 4); w.r(-0.02, -0.16, 0.04, 0.32, 0.01, .cream) }
    }
}
