import SwiftUI

/// 빵빵 버스: 마을을 달리는 버스를 옆에서 본다. 버스의 곳곳이 저마다 무언가를 한다.
/// 바퀴(더 빨리 돌며 부릉), 와이퍼(끌면 쓱쓱 빗방울을 닦는다), 나팔(빵빵), 문(열리고 손님이 타거나 내린다),
/// 창문(손님이 손을 흔든다), 전조등(켜면 마을에 저녁이 온다). 정류장 표지판이 지나갈 때 누르면 버스가 서고 기다리던 동물들이 탄다.
final class BusPlay: ToyModel {
    private struct Hop { var kind: K; var from: CGPoint, to: CGPoint; var board: Bool; var seat: Int; var t = 0.0 }
    private static let riders: [K] = [.chick, .frog, .penguin, .bear, .owl, .duck, .sheep, .squirrel]
    private static let town: [K] = [.house, .tree, .cabin, .pine, .house, .stall, .tree, .windmill]
    private static let winX = [-0.88, -0.47, -0.06], winY = -1.16, winW = 0.36, winH = 0.46
    private static let light = CGPoint(x: 0.955, y: -0.4), wiperAt = CGPoint(x: 0.815, y: -0.67)

    private var clock = Clock(), sparks = Sparks(), taps = QcTaps()
    private var W = 0.0, H = 0.0
    private var scroll = 0.0, speed = 0.0, boost = 0.0, wheelA = 0.0, putt = 0.0, puff = 0.0
    private var seats: [K?] = [.chick, nil, nil], wave = [9.0, 9.0, 9.0]
    private var door = QcSpring(), doorTo = 0.0, halt = 0.0, doorJob = -1.0
    private var signW = 0.0, waiting: [K] = [.frog, .penguin], stopping = false, atStop = false, used = false, boardIn = 0.0, signWig = 9.0
    private var hops: [Hop] = [], strays: [(kind: K, wx: Double)] = []
    private var lights = false, dusk = 0.0, honk = 9.0, honk2 = -1.0, susp = QcSpring(), pitch = QcSpring(), wheelPop = [9.0, 9.0], lightPop = 9.0, sunPop = 9.0
    private var wiper = -0.55, wiperId: Int?, wipeDir = 0.0, wet = 1.0, lastWipe = 0.0

    private var big: Bool { Qc.big(W, H) }
    private var wide: Bool { W > H * 1.15 && !big }
    private var u: Double { Qc.unit(W, H) }
    private var k: Double { min(W * 0.36, H * (wide ? 0.4 : 0.3), 250) }   // 버스 길이의 반
    private var cx: Double { W * (wide ? 0.46 : 0.44) }                    // 정류장 표지판이 설 자리를 앞쪽에 남긴다
    private var ry: Double { wide ? H * 0.76 : H * (big ? (H > W ? 0.7 : 0.64) : 0.66) }   // 바퀴가 닿는 길
    private var hz: Double { ry - k * (wide ? 1.2 : 1.55) }                // 먼 마을이 선 언덕
    private var walkY: Double { ry + k * 0.42 }                            // 앞쪽 보도(동물들이 서는 곳)
    private var ak: Double { k * 0.2 }                                     // 동물 크기
    private var doorPt: CGPoint { CGPoint(x: cx + k * 0.49, y: ry - k * 0.3) }
    private var signPt: CGPoint { CGPoint(x: signW - scroll, y: walkY - k * 1.0) }
    private var signStop: Double { cx + k * 1.2 }                          // 버스가 섰을 때 표지판 자리(버스 코앞)
    private func waitAt(_ j: Int) -> CGPoint { CGPoint(x: signPt.x - k * (0.24 + 0.3 * Double(j)), y: walkY) }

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
            hops.append(Hop(kind: Self.riders.filter { r in !seats.contains { $0 == r } }.randomElement() ?? .chick, from: from, to: doorPt, board: true, seat: s))
        } else { alight() }
    }

    func tick(_ date: Date, _ size: CGSize) {
        let first = W == 0
        W = Double(size.width); H = Double(size.height)
        if first {
            signW = W * 1.3
            if Qc.demo == 1 { signW = signStop; atStop = true; doorTo = 1; door.x = 1; boardIn = 99; seats = [.chick, .owl, nil] }     // (확인용) 정류장에 선 모습
            if Qc.demo == 2 { lights = true; dusk = 1; seats = [.chick, .frog, .penguin]; wave = [0.2, 0.3, 9]; honk = 0.1; wet = 0.2; wiper = 0.3 }   // (확인용) 저녁
        }
        let dt = clock.step(date); sparks.tick(dt); taps.tick(dt)
        honk += dt; signWig += dt; lightPop += dt; sunPop += dt; wet = min(1, wet + dt / 6); boost = max(0, boost - dt / 3)
        if Qc.demo == 2 { honk = 0.1; wet = 0.2 }
        dusk += ((lights ? 1 : 0) - dusk) * min(1, dt * 2)
        door.step(doorTo, dt, k: 160, c: 14); susp.step(0, dt, k: 220, c: 9)
        for i in 0..<3 { wave[i] += dt }
        for i in 0..<2 { wheelPop[i] += dt }
        if honk2 > 0 { honk2 -= dt; if honk2 <= 0 { S.boing(PENTA[3], 0.8); honk = 0; susp.kick(-40) } }
        let before = scroll, cruise = k * 0.55, v0 = speed
        if stopping {                                                    // 표지판이 버스 코앞에 오도록 살살 선다
            let target = signW - signStop
            let step = (target - scroll) * min(1, dt * 2.5); scroll += step; speed = step / max(dt, 0.001)
            if abs(target - scroll) < 3 { stopping = false; atStop = true; doorTo = 1; boardIn = 0.7; speed = 0; S.squish(0.7); S.thock(); pitch.kick(-0.5) }
        } else {
            let want = atStop || halt > 0 ? 0 : cruise * (1 + 1.6 * boost)
            speed += (want - speed) * min(1, dt * (want == 0 ? 5 : 1.5))
            scroll += speed * dt
        }
        pitch.step(clamp((v0 - speed) / max(dt, 0.001) / (k * 60), -0.03, 0.03), dt, k: 90, c: 9)      // 서면 앞으로, 떠나면 뒤로 살짝 기운다
        wheelA += (scroll - before) / (k * 0.22)
        putt += abs(scroll - before) / (k * 0.3)
        if putt > 1 { putt = 0; S.drum(52, 0.06 + boost * 0.16) }         // 엔진 소리
        puff += dt * (0.6 + speed / max(1, cruise) * 2 + boost * 4)
        if puff > 1 { puff = 0; sparks.add(6, cx - k * 1.04, ry - k * 0.26, vx: -50 - boost * 120, vy: -24, life: 0.8, size: 0.5 + boost * 0.5) }   // 배기 연기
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
        for i in hops.indices { hops[i].t += dt / 0.6 }
        for h in hops where h.t >= 1 {
            if h.board { seats[h.seat] = h.kind; wave[h.seat] = 0; susp.kick(60); Cheer.good(h.seat) } else { strays.append((h.kind, h.to.x + scroll)); S.pop() }
        }
        hops.removeAll { $0.t >= 1 }
        strays.removeAll { $0.wx - scroll < -100 }
        if signPt.x < -k * 0.4, !stopping, !atStop {                      // 다음 정류장
            signW = scroll + W * Double.random(in: 1.3...1.9); used = false
            waiting = Array(Self.riders.filter { r in !seats.contains { $0 == r } }.shuffled().prefix(Int.random(in: 1...(big ? 3 : 2))))
        }
    }

    /// 하늘·먼 마을·찻길·보도
    private func street(_ ctx: GraphicsContext, _ T: Double) {
        let k = k, night = dusk > 0.5
        ctx.fill(Path(CGRect(x: -BLEED, y: -BLEED, width: W + BLEED * 2, height: H + BLEED * 2)), with: .linearGradient(
            Gradient(colors: [Color(hex: 0xb4dcf0), Color(hex: 0xf1f7ee)]), startPoint: CGPoint(x: 0, y: -BLEED * 0.3), endPoint: CGPoint(x: 0, y: hz)))
        let sunP = CGPoint(x: W * 0.2, y: wide ? H * 0.2 : H * 0.17), sr = u * 0.055
        if night { for i in 0..<(big ? 60 : 30) { ctx.fill(ellipsePath((Double(i) * 0.618).truncatingRemainder(dividingBy: 1) * W, (Double(i) * 0.371).truncatingRemainder(dividingBy: 1) * hz, 2, 2), with: .color(.white.opacity((0.4 + 0.5 * abs(sin(T + Double(i)))) * dusk))) } }
        Qc.sun(ctx, sunP.x, sunP.y + dusk * (hz - sunP.y + sr * 2), sr * (1 + Qc.wobble(sunPop, dur: 0.5, freq: 22) * 0.12), t: T)                 // 저녁이면 해가 언덕 뒤로
        for i in 0..<(big ? 5 : 3) {
            let sp = W + 360, x = sp - (T * (5 + Double(i) * 3) + scroll * 0.06 + Double(i) * sp * 0.37).truncatingRemainder(dividingBy: sp) - 180
            Qc.cloud(ctx, x, H * (wide ? 0.13 : 0.12) + (hz - H * 0.14) * 0.3 * Double(i % 3) + Double(i / 3) * 30, u * (0.05 - 0.008 * Double(i % 3)), 0.9)
        }
        Qc.hill(ctx, W, H, y: hz + 6, amp: u * 0.15, phase: 1.3 + scroll * 0.0006, Color(hex: 0xc6e9c8), bumps: 1.3)
        Qc.hill(ctx, W, H, y: hz + 6, amp: u * 0.07, phase: 4.1 + scroll * 0.0012, Color(hex: 0xaee0b4), bumps: 2.4)
        ctx.fill(Path(CGRect(x: -BLEED, y: hz, width: W + BLEED * 2, height: ry - hz)), with: .linearGradient(Gradient(colors: [Color(hex: 0xa5dcab), Color(hex: 0x93d4a0)]), startPoint: CGPoint(x: 0, y: hz), endPoint: CGPoint(x: 0, y: ry)))
        let gap = max(150, k * 0.95), sk = min(k * (wide ? 0.26 : 0.36), 84), back = scroll * 0.45    // 먼 마을은 천천히 지나간다
        for i in Int((back - 160) / gap)...Int((back + W + 160) / gap) + 1 {
            let kind = Self.town[((i * 5 + 3) % 8 + 8) % 8], x = Double(i) * gap - back
            Qc.contact(ctx, x, hz + k * 0.05, sk * 0.9, 0.16)
            ctx.thing(kind, x, hz + k * 0.04, k: sk * (kind == .house || kind == .cabin ? 1 : 0.82), t: T, on: night, shadow: false)
        }
        let mid = scroll * 0.75, mgap = max(120, k * 0.8), my = ry - k * 0.36                          // 길 건너편: 낮은 울타리와 가로등, 덤불
        Qc.fence(ctx, -BLEED, W + BLEED, my + 2, min(k * 0.2, 40))
        for i in Int((mid - 100) / mgap)...Int((mid + W + 100) / mgap) + 1 {
            let x = Double(i) * mgap - mid
            if (i % 3 + 3) % 3 == 0 {                                    // 가로등
                ctx.fill(Qc.rrect(x - k * 0.018, my - k * 0.78, k * 0.036, k * 0.78, 2), with: .color(Color(hex: 0x6b7480)))
                if dusk > 0.1 { Qc.glow(ctx, x, my - k * 0.8, k * 0.34, Color(hex: 0xfff3a0), dusk * 0.8) }
                ctx.fill(ellipsePath(x, my - k * 0.8, k * 0.075, k * 0.075), with: .color(Color(hex: night ? 0xfff3a0 : 0xfbf6ea)))
                ctx.fill(Qc.rrect(x - k * 0.09, my - k * 0.9, k * 0.18, k * 0.045, 2), with: .color(Color(hex: 0x6b7480)))
            } else {
                for q in [(-0.12, 0.13), (0.1, 0.16), (0.0, 0.2)] { ctx.fill(ellipsePath(x + q.0 * k, my - q.1 * k * 0.6, k * q.1, k * q.1 * 0.8), with: .color(Color(hex: (i % 2 == 0) ? 0x6fc088 : 0x5fb57a))) }
            }
        }
        ctx.fill(Path(CGRect(x: -BLEED, y: -BLEED, width: W + BLEED * 2, height: H + BLEED * 2)), with: .color(Color(hex: 0x24304f, opacity: dusk * 0.5)))
        // 찻길
        ctx.fill(Path(CGRect(x: -BLEED, y: my, width: W + BLEED * 2, height: k * 0.07)), with: .color(Color(hex: night ? 0x9d9484 : 0xd9ceb4)))
        ctx.fill(Path(CGRect(x: -BLEED, y: my + k * 0.06, width: W + BLEED * 2, height: ry + k * 0.22 - my - k * 0.06)), with: .color(Color(hex: 0x8a8f99)))
        ctx.fill(Path(CGRect(x: -BLEED, y: my + k * 0.06, width: W + BLEED * 2, height: k * 0.05)), with: .color(Color(hex: 0x2f3b55, opacity: 0.12)))
        for i in 0..<10 {                                                // 길 위의 점선
            let span = W + 240, x = span - (scroll + Double(i) * span / 10).truncatingRemainder(dividingBy: span) - 120
            ctx.fill(Qc.rrect(x, ry - k * 0.04, k * 0.22, k * 0.04, 3), with: .color(.white.opacity(0.7)))
        }
        // 앞쪽 보도: 연석, 깔린 돌, 화단
        let sy = ry + k * 0.22, stone = night ? UInt32(0xb8ad94) : 0xeadfc6
        ctx.fill(Path(CGRect(x: -BLEED, y: sy, width: W + BLEED * 2, height: H - sy + BLEED)), with: .color(Qc.c(stone)))
        ctx.fill(Path(CGRect(x: -BLEED, y: sy, width: W + BLEED * 2, height: k * 0.06)), with: .color(Qc.tone(stone, 1.3)))
        ctx.fill(Path(CGRect(x: -BLEED, y: sy + k * 0.06, width: W + BLEED * 2, height: 3)), with: .color(Qc.tone(stone, 0.86)))
        let tile = max(70, k * 0.5)
        var rowY = sy + k * 0.06 + tile * 0.55, r = 0
        while rowY < H + BLEED {
            ctx.fill(Path(CGRect(x: -BLEED, y: rowY, width: W + BLEED * 2, height: 2.5)), with: .color(Qc.tone(stone, 0.93)))
            let prev = r == 0 ? sy + k * 0.06 : rowY - tile * 0.55
            for i in Int((scroll - 20) / tile) - 1...Int((scroll + W + 20) / tile) + 1 { ctx.fill(Path(CGRect(x: (Double(i) + (r % 2 == 0 ? 0 : 0.5)) * tile - scroll, y: prev, width: 2.5, height: rowY - prev)), with: .color(Qc.tone(stone, 0.9))) }
            rowY += tile * 0.55; r += 1
        }
        let py = walkY + k * 0.62                                        // 화단(자리가 있을 때만)
        if H - py > k * 0.1 {
            let pg = max(260, k * 1.7)
            for i in Int((scroll - 200) / pg)...Int((scroll + W + 200) / pg) + 1 {
                let x = (Double(i) + 0.4) * pg - scroll, w = min(k * 0.5, 110)
                Qc.contact(ctx, x, py + 3, w * 1.1, 0.2)
                for j in 0..<3 { Qc.flower(ctx, x + Double(j - 1) * w * 0.55, py - w * 0.3, w * 0.38, [Color(hex: 0xf0a9b4), Color(hex: 0xf9d862), .white, Color(hex: 0xc9b6f0)][((i + j) % 4 + 4) % 4], t: T) }
                ctx.fill(Qc.rrect(x - w, py - w * 0.42, w * 2, w * 0.46, w * 0.1), with: .color(Qc.tone(0xc99a62, 0.84))); ctx.fill(Qc.rrect(x - w, py - w * 0.42, w * 2, w * 0.4, w * 0.1), with: .color(Qc.c(0xc99a62)))
                Qc.grain(ctx, CGRect(x: x - w, y: py - w * 0.42, width: w * 2, height: w * 0.4), n: 2, seed: i, o: 0.1)
            }
        }
    }

    private func drawBus(_ ctx: GraphicsContext, _ T: Double) {
        let k = k, night = dusk > 0.5
        if lights {                                                      // 전조등 불빛
            var beam = Path(); beam.move(to: CGPoint(x: cx + k * 0.98, y: ry - k * 0.42)); beam.addLine(to: CGPoint(x: cx + k * 2.8, y: ry - k * 0.8)); beam.addLine(to: CGPoint(x: cx + k * 2.8, y: ry + k * 0.12)); beam.closeSubpath()
            ctx.fill(beam, with: .linearGradient(Gradient(colors: [Color(hex: 0xfff3a0, opacity: 0.55), Color(hex: 0xfff3a0, opacity: 0)]), startPoint: CGPoint(x: cx + k, y: 0), endPoint: CGPoint(x: cx + k * 2.8, y: 0)))
        }
        let bounce = susp.x + sin(wheelA * 0.5) * k * 0.005 * min(1, speed / max(1, k * 0.3))
        Qc.contact(ctx, cx, ry + k * 0.03, k * 1.25, 0.3)
        var g = ctx
        g.translateBy(x: cx, y: ry + bounce * 0.06); g.rotate(by: .radians(pitch.x))
        g.volume(CGRect(x: -k * 1.1, y: -k * 1.6, width: k * 2.2, height: k * 1.6)) { l in
            let d = Pen(g: l, k: k), glass = Color(hex: night ? 0xfff3c4 : 0xcfe9f2), glassD = Color(hex: night ? 0xf3dc9a : 0xb4d8e6)
            let yellow = Color(hex: 0xf7cc3e), yellowD = Color(hex: 0xe0ac24), hk = honk < 0.3 ? 1 - honk / 0.3 : 0
            let horn = Pen(g: d.turned(0.24, -1.33, -0.2 - hk * 0.12).g, k: k * 0.74)             // 지붕 위 나팔
            horn.r(-0.02, -0.07, 0.2, 0.09, 0.03, Color(hex: 0xc9a23a)); horn.p([(0.14, -0.08), (0.34 + hk * 0.06, -0.19 - hk * 0.05), (0.34 + hk * 0.06, 0.13 + hk * 0.05), (0.14, 0.02)], Color(hex: 0xe8604a))
            horn.e(0.34 + hk * 0.06, -0.03, 0.045, 0.16 + hk * 0.05, Color(hex: 0xb8442f)); horn.e(-0.04, -0.03, 0.07, 0.07, .ink)
            d.r(-1, -1.33, 2, 1.15, 0.2, yellowD); d.r(-1, -1.33, 2, 1.1, 0.2, yellow)                         // 차체
            d.r(-0.92, -1.3, 1.84, 0.1, 0.05, Color(hex: 0xfbe08a))                                              // 지붕 빛
            d.r(-1, -0.6, 2, 0.1, 0, .coral); d.r(-1, -0.5, 2, 0.03, 0, Color(hex: 0xb8442f, opacity: 0.4))    // 띠
            d.r(-1.03, -0.3, 2.06, 0.13, 0.06, Color(hex: 0x9aa3ab)); d.r(-1.03, -0.3, 2.06, 0.05, 0.03, Color(hex: 0xc3cad0))   // 범퍼
            for (i, x) in Self.winX.enumerated() {                       // 창문과 손님
                let r = CGRect(x: x * k, y: Self.winY * k, width: Self.winW * k, height: Self.winH * k), rp = Path(roundedRect: r, cornerRadius: k * 0.07)
                l.fill(Path(roundedRect: r.insetBy(dx: -k * 0.025, dy: -k * 0.025), cornerRadius: k * 0.09), with: .color(yellowD))
                l.fill(rp, with: .color(glass))
                var w = l; w.clip(to: rp)
                w.fill(Path(CGRect(x: r.minX, y: r.maxY - k * 0.1, width: r.width, height: k * 0.1)), with: .color(glassD))   // 좌석 등받이
                if let kd = seats[i] {
                    let a = wave[i] < 0.7 ? wave[i] / 0.7 : 0, cxw = (x + Self.winW / 2) * k
                    w.thing(kd, cxw, (Self.winY + Self.winH + 0.06 - abs(sin(a * TAU)) * 0.07) * k + sin(T * 2 + Double(i)) * 1.5, k: k * 0.2, t: T, a: a, shadow: false)
                    if a > 0 { let hx = cxw + k * 0.13, hy = (Self.winY + 0.14 + sin(a * 20) * 0.04) * k; w.fill(ellipsePath(hx, hy, k * 0.045, k * 0.055, sin(a * 20) * 0.5), with: .color(.cream)) }   // 흔드는 손
                }
                w.fill(Path { p in p.move(to: CGPoint(x: r.minX + r.width * 0.1, y: r.maxY)); p.addLine(to: CGPoint(x: r.minX + r.width * 0.45, y: r.minY)); p.addLine(to: CGPoint(x: r.minX + r.width * 0.62, y: r.minY)); p.addLine(to: CGPoint(x: r.minX + r.width * 0.27, y: r.maxY)) }, with: .color(.white.opacity(0.22)))
            }
            d.r(0.34, -1.19, 0.3, 1.0, 0.05, yellowD); d.r(0.36, -1.16, 0.26, 0.96, 0.03, Color(hex: 0x3a4a5a))    // 문틀과 안쪽
            if door.x > 0.3 { d.r(0.36, -0.34, 0.26, 0.07, 0, Color(hex: 0x6b7480)); d.r(0.36, -0.27, 0.26, 0.07, 0, Color(hex: 0x56606c)) }   // 계단
            let o = clamp(door.x, 0, 1.05)
            for s in [0.0, 1.0] {                                        // 양쪽으로 접히는 문짝
                let w = 0.13 * (1 - o * 0.82), x = s == 0 ? 0.36 : 0.62 - w
                d.r(x, -1.16, w, 0.96, 0.02, Color(hex: 0xe8b030)); d.r(x + w * 0.16, -1.1, w * 0.68, 0.42, 0.02, glass); d.r(x + w * 0.16, -0.6, w * 0.68, 0.3, 0.02, Color(hex: 0xd9a22a))
            }
            let wr = CGRect(x: 0.66 * k, y: Self.winY * k, width: 0.305 * k, height: 0.52 * k)                  // 앞 유리, 운전하는 곰, 와이퍼
            var wp = Path(); wp.addRoundedRect(in: wr, cornerSize: CGSize(width: k * 0.08, height: k * 0.08))
            l.fill(Path(roundedRect: wr.insetBy(dx: -k * 0.025, dy: -k * 0.025), cornerRadius: k * 0.1), with: .color(yellowD))
            l.fill(wp, with: .color(glass))
            var w = l; w.clip(to: wp)
            var driver = QcBear(); driver.shut = Qc.blink(T, 6); driver.happy = honk < 0.6; driver.look = CGPoint(x: 0.8, y: 0); driver.armR = -0.6; driver.armL = -0.6
            driver.draw(Pen(g: { var q = w; q.translateBy(x: 0.8 * k, y: (-0.52 - abs(sin(wheelA * 0.5)) * 0.01) * k); return q }(), k: k * 0.2))
            w.fill(ellipsePath(0.93 * k, -0.7 * k, k * 0.09, k * 0.09), with: .color(Color(hex: 0x3a4a5a))); w.fill(ellipsePath(0.93 * k, -0.7 * k, k * 0.055, k * 0.055), with: .color(glass))   // 운전대
            for q in [(0.7, -1.06), (0.86, -1.0), (0.76, -0.9), (0.9, -0.84), (0.7, -0.78), (0.82, -1.1), (0.92, -1.08)] { w.fill(ellipsePath(q.0 * k, q.1 * k, k * 0.017, k * 0.026), with: .color(Color.sky.opacity(wet * 0.85))) }
            let wa = Self.wiperAt
            d.l([(wa.x, wa.y), (wa.x + sin(wiper) * 0.42, wa.y - cos(wiper) * 0.42)], .ink, 0.035); d.e(wa.x, wa.y, 0.03, 0.03, .ink)
            let lp = Qc.wobble(lightPop, dur: 0.4) * 0.2                  // 전조등
            d.e(Self.light.x, Self.light.y, 0.085 * (1 + lp), 0.11 * (1 + lp), Color(hex: 0x9aa3ab)); d.e(Self.light.x, Self.light.y, 0.065 * (1 + lp), 0.09 * (1 + lp), lights ? Color(hex: 0xfff3a0) : .cream)
            d.e(-0.985, -0.42, 0.03, 0.07, .coral)                        // 꼬리등
            for (i, wx) in [-0.58, 0.58].enumerated() {                  // 바퀴
                let pop = Qc.wobble(wheelPop[i], dur: 0.4, freq: 30) * 0.08, r = 0.22 * (1 + pop)
                d.dome(wx, -0.2, 0.29, 0.3, Color(hex: 0x3a4a5a))          // 바퀴집
                d.e(wx, -0.22, r, r * (1 - 0.03), .ink)
                let wh = d.turned(wx, -0.22, wheelA)
                wh.e(0, 0, 0.13, 0.13, Color(hex: 0xcfd6da)); wh.e(0, 0, 0.05, 0.05, Color(hex: 0x8a8f99))
                for j in 0..<5 { let s = wh.turned(0, 0, Double(j) * TAU / 5); s.e(0, -0.09, 0.022, 0.03, Color(hex: 0x8a8f99)) }
            }
        }
        if lights { Qc.glow(ctx, cx + k * Self.light.x, ry + k * Self.light.y, k * 0.3, Color(hex: 0xfff3a0), 0.7) }
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        let T = clock.T, k = k
        street(ctx, T)
        taps.draw(ctx)
        drawBus(ctx, T)
        for st in strays {                                               // 내려서 걸어가는 손님
            let a = (T * 1.5 + st.wx * 0.01).truncatingRemainder(dividingBy: 1)
            Qc.contact(ctx, st.wx - scroll, walkY + 2, ak * 0.9, 0.2)
            ctx.thing(st.kind, st.wx - scroll, walkY - abs(sin(a * .pi)) * ak * 0.2, k: ak, t: T, a: a, flip: true, shadow: false)
        }
        let s = signPt, wig = Qc.wobble(signWig, dur: 0.5, freq: 30) * 0.18, sr = max(26, k * 0.17)   // 정류장 표지판(앞쪽 보도에 선다)
        Qc.contact(ctx, s.x, walkY + 2, sr * 0.7, 0.24)
        ctx.fill(Qc.rrect(s.x - 3.5, s.y, 7, walkY - s.y, 3.5), with: .color(Color(hex: 0x6b7480))); ctx.fill(Qc.rrect(s.x + 0.5, s.y, 3, walkY - s.y, 1.5), with: .color(Color(hex: 0x56606c)))
        ctx.fill(Qc.rrect(s.x - sr * 0.3, walkY - 5, sr * 0.6, 7, 3), with: .color(Color(hex: 0x56606c)))
        if !used, !atStop, !stopping { Qc.glow(ctx, s.x, s.y, sr * (2.0 + sin(T * 4) * 0.2), .white, 0.85) }   // 눌러 보라는 빛
        var sg = ctx
        sg.translateBy(x: s.x, y: s.y); sg.rotate(by: .radians(wig))
        sg.volume(CGRect(x: -sr, y: -sr, width: sr * 2, height: sr * 2)) { l in
            l.fill(ellipsePath(0, sr * 0.07, sr, sr), with: .color(Qc.tone(0x4fa3dc, 0.75)))
            l.fill(ellipsePath(0, 0, sr, sr), with: .color(used ? Color(hex: 0x8fb4cf) : .sky)); l.stroke(ellipsePath(0, 0, sr * 0.84, sr * 0.84), with: .color(.white), lineWidth: max(2.5, sr * 0.08))
            let sd = Pen(g: l, k: sr)
            sd.r(-0.52, -0.36, 1.04, 0.56, 0.14, .white); sd.e(-0.28, 0.22, 0.13, 0.13, .white); sd.e(0.28, 0.22, 0.13, 0.13, .white)
            for x in [-0.4, -0.08, 0.24] { sd.r(x, -0.26, 0.22, 0.2, 0.04, used ? Color(hex: 0x8fb4cf) : .sky) }
        }
        for (j, kd) in waiting.enumerated() {                            // 기다리는 손님(버스가 오면 폴짝폴짝)
            let p = waitAt(j), ex = stopping || atStop ? 0.14 : 0.04, up = abs(sin(T * (stopping || atStop ? 6 : 3) + Double(j))) * k * ex
            Qc.contact(ctx, p.x, p.y + 2, ak * (0.95 - up / ak * 0.4), 0.22)
            ctx.thing(kd, p.x, p.y - up, k: ak, t: T, flip: true, shadow: false)
        }
        for h in hops {                                                  // 폴짝 타고 내리는 손님
            let e = h.t, sc = h.board ? 1 - Qc.smooth(e) * 0.2 : 0.8 + Qc.smooth(e) * 0.2, st = 1 + sin(e * .pi) * 0.15
            ctx.thing(h.kind, h.from.x + (h.to.x - h.from.x) * Qc.smooth(e), h.from.y + (h.to.y - h.from.y) * e - sin(e * .pi) * k * 0.34, k: ak * sc, t: T, a: e, flip: h.board, sx: 2 - st, sy: st, shadow: false)
        }
        sparks.draw(ctx)
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        let k = k, ux = (p.x - cx) / k, uy = (p.y - ry) / k, L = Self.light, wa = Self.wiperAt
        if phase == .ended { if wiperId == id { wiperId = nil }; return }
        let onGlass = ux > 0.62 && ux < 1.0 && uy > -1.24 && uy < -0.6 && hypot(ux - L.x, uy - L.y) >= 0.2
        if phase == .moved || onGlass {                                  // 와이퍼를 끈다
            if phase == .began { wiperId = id; S.squish(0.5); Haptic.buzz(4) }
            guard wiperId == id else { return }
            let a = clamp(atan2(ux - wa.x, -(uy - wa.y)), -0.75, 0.62), dir = a > wiper + 0.02 ? 1.0 : (a < wiper - 0.02 ? -1.0 : wipeDir)
            if dir != wipeDir, clock.T - lastWipe > 0.07 { wipeDir = dir; lastWipe = clock.T; S.squish(0.4 + Double.random(in: 0...0.1)); Haptic.buzz(3) }
            if abs(a - wiper) > 0.03, wet > 0.2 { sparks.add(3, p.x, p.y, vx: dir * 90, vy: -120, life: 0.5, c: .sky) }
            if abs(a - wiper) > 0.01 { wet = max(0, wet - abs(a - wiper) * 1.2) }
            wiper = a
            return
        }
        let sr = max(26, k * 0.17)
        if hypot(p.x - signPt.x, p.y - signPt.y) < max(48, sr * 1.7) || (abs(p.x - signPt.x) < 26 && p.y > signPt.y && p.y < walkY + 10) {    // 정류장 표지판: 버스가 선다
            signWig = 0; S.bell(PENTA[7] * 2, 0.5); Haptic.buzz(8)
            if !used, !stopping, !atStop, halt <= 0, signW - scroll > signStop - 10 { stopping = true; boost = 0 }
            return
        }
        for j in waiting.indices where hypot(p.x - waitAt(j).x, p.y - (waitAt(j).y - ak)) < max(40, ak * 1.3) { S.pop(); S.boing(PENTA[5 + j], 0.4); sparks.hearts(waitAt(j).x, waitAt(j).y - ak * 2.2, n: 1); Haptic.buzz(4); return }
        for (i, wx) in [-0.58, 0.58].enumerated() where hypot(ux - wx, uy + 0.22) < 0.34 {     // 바퀴: 부릉
            boost = 1; wheelPop[i] = 0; S.drum(70, 0.7); S.boing(98, 0.5); Haptic.buzz(9); susp.kick(-50)
            for j in 0..<4 { sparks.add(6, cx + wx * k - 10, ry - 6, vx: -80 - Double(j) * 30, vy: -20, life: 0.7, size: 0.7) }
            return
        }
        if hypot(ux - L.x, uy - L.y) < 0.2 { lights.toggle(); lightPop = 0; S.click(lights); S.glass(PENTA[lights ? 8 : 4], 0.5); Haptic.buzz(7); return }   // 전조등
        if ux > 0.3, ux < 0.64, uy > -1.22, uy < -0.14 {                  // 문
            S.thock(); Haptic.buzz(7); door.kick(doorTo > 0.5 ? -2 : 2)
            if !stopping, !atStop { doorTo = 1; halt = max(halt, 2.0); if doorJob <= 0, hops.isEmpty { doorJob = door.x > 0.5 ? 0.15 : 0.7 } }
            return
        }
        for (i, x) in Self.winX.enumerated() where ux > x - 0.03 && ux < x + Self.winW + 0.03 && uy > Self.winY - 0.05 && uy < Self.winY + Self.winH + 0.05 {   // 창문
            wave[i] = 0; Haptic.buzz(5)
            if seats[i] != nil { S.pop(); S.glass(PENTA[5 + i], 0.5); sparks.hearts(p.x, p.y - k * 0.2, n: 1) } else { S.glass(PENTA[8], 0.3); taps.add(p) }
            return
        }
        if ux > 0.12, ux < 0.8, uy > -1.75, uy < -1.3 {                   // 나팔: 빵빵
            honk = 0; honk2 = 0.17; S.boing(PENTA[3], 0.8); Haptic.buzz(10); susp.kick(-40)
            for j in 0..<2 { sparks.add(5, cx + k * 0.7 + Double(j) * 16, ry - k * 1.55, vx: 40, vy: -70, life: 1.0) }
            return
        }
        if abs(ux) < 1.03, uy > -1.36, uy < 0.02 { susp.kick(90); S.knock(.wood, 0.6); S.boing(PENTA[0], 0.3); Haptic.buzz(5); return }   // 차체: 덜컹
        let sunP = CGPoint(x: W * 0.2, y: wide ? H * 0.2 : H * 0.17)
        if dusk < 0.5, hypot(p.x - sunP.x, p.y - sunP.y) < max(44, u * 0.1) { sunPop = 0; S.glass(PENTA[7], 0.5); S.glass(PENTA[9], 0.3); Haptic.buzz(5); sparks.burst(sunP.x, sunP.y, n: 8, speed: 150, colors: [.mustard, .white]); return }
        taps.add(p, .white); S.tick(Int.random(in: 0...4)); sparks.add(0, p.x, p.y, vy: -90, life: 0.6, c: p.y < hz ? .white : .mustard); Haptic.buzz(3)
    }
}

extension Play {
    static let bus = Play(id: "bus", name: "빵빵 버스", hint: "버스 바퀴, 문, 나팔을 눌러 봐요.", make: { BusPlay() }) { g, t in
        for i in 0..<3 { let x = 110 - (t * 30 + Double(i) * 40).truncatingRemainder(dividingBy: 120); g.fill(Qc.rrect(x, 88, 14, 2.5, 1.2), with: .color(.white.opacity(0.8))) }   // 지나가는 길
        let d = g.pen(50, 86 - abs(sin(t * 6)) * 1.0, k: 36), yellow = Color(hex: 0xf7cc3e), glass = Color(hex: 0xcfe9f2)
        d.r(-1, -1.3, 2, 1.12, 0.2, Color(hex: 0xe0ac24)); d.r(-1, -1.3, 2, 1.07, 0.2, yellow); d.r(-1, -0.6, 2, 0.1, 0, .coral)
        for (i, x) in [-0.88, -0.47, -0.06].enumerated() {
            d.r(x, -1.14, 0.36, 0.44, 0.07, glass)
            if i == 1 { var c = d.g; c.clip(to: Qc.rrect(x * 36, -1.14 * 36, 0.36 * 36, 0.44 * 36, 2.5)); c.thing(.chick, (x + 0.18) * 36, -0.66 * 36 - abs(sin(t * 3)) * 1.5, k: 7, t: t, shadow: false) }
        }
        d.r(0.36, -1.14, 0.26, 0.92, 0.03, Color(hex: 0xe8b030)); d.r(0.4, -1.08, 0.18, 0.4, 0.02, glass)
        d.r(0.66, -1.14, 0.3, 0.5, 0.07, glass); d.e(0.955, -0.4, 0.065, 0.09, .cream)
        d.r(-1.03, -0.3, 2.06, 0.12, 0.06, Color(hex: 0x9aa3ab))
        for wx in [-0.58, 0.58] { d.e(wx, -0.22, 0.23, 0.23, .ink); let w = d.turned(wx, -0.22, t * 5); w.e(0, 0, 0.12, 0.12, Color(hex: 0xcfd6da)); for j in 0..<3 { w.turned(0, 0, Double(j) * TAU / 3).e(0, -0.08, 0.025, 0.03, Color(hex: 0x8a8f99)) } }
        let pf = (t * 1.5).truncatingRemainder(dividingBy: 1); g.fill(ellipsePath(10 - pf * 8, 74 - pf * 6, 3 + pf * 3, 3 + pf * 3), with: .color(.white.opacity(0.7 * (1 - pf))))
    }
}
