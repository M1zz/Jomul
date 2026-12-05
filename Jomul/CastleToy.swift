import SwiftUI

// 성 — 벽을 떼어 낸 인형의 집. 왕·왕비·아이·요리사·고양이가 아침·낮·저녁·밤을 따라 하루를 산다.
// 해(달)를 누르면 때가 바뀌고, 식구들은 사다리를 타고 제 할 일을 하러 간다.
// 인형은 집어서 아무 방에나 내려놓을 수 있고, 방마다 만지면 대답하는 물건이 있다.

private func box(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ r: Double = 0) -> Path {
    Path(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerRadius: r)
}
private func seg(_ x0: Double, _ y0: Double, _ x1: Double, _ y1: Double) -> Path {
    var p = Path(); p.move(to: CGPoint(x: x0, y: y0)); p.addLine(to: CGPoint(x: x1, y: y1)); return p
}
private func shapeOf(_ pts: [(Double, Double)]) -> Path {
    var p = Path()
    for (i, q) in pts.enumerated() { if i == 0 { p.move(to: CGPoint(x: q.0, y: q.1)) } else { p.addLine(to: CGPoint(x: q.0, y: q.1)) } }
    p.closeSubpath()
    return p
}
private func blend(_ a: UInt32, _ b: UInt32, _ t: Double) -> Color {
    func ch(_ s: UInt32) -> Double { let x = Double((a >> s) & 0xff), y = Double((b >> s) & 0xff); return (x + (y - x) * t) / 255 }
    return Color(.sRGB, red: ch(16), green: ch(8), blue: ch(0), opacity: 1)
}

final class CastleModel: ObservableObject, ToyModel {
    // 방: 0 왕좌의 방, 1 서재, 2 침실, 3 욕실, 4 부엌, 5 식당
    private enum Pose { case stand, throne, read, play, sleep, bathe, stir, nap, eat }
    private struct Spot { let fx: Double; let pose: Pose }
    private struct Goal { var room: Int; var fx: Double; var pose: Pose; var spot: Int? }
    private struct Doll {
        let kind: Int                  // 0 왕, 1 왕비, 2 아이, 3 요리사, 4 고양이
        var x = 0.0, y = 0.0, vy = 0.0
        var goal: Goal
        var moving = false, falling = false, face = 1.0
        var hop = 9.0, awake = 0.0, zz = 0.0, roam = 3.0
        var held: Int?, grabDX = 0.0, grabDY = 0.0, dragged = 0.0, heldAt = 0.0
    }
    private struct Bit { var kind: Int; var x: Double, y: Double, vx: Double, vy: Double; var t = 0.0; var life: Double; var size: Double; var lo = -Double.infinity, hi = Double.infinity }

    private let spots: [[Spot]] = [
        [Spot(fx: 0.5, pose: .throne), Spot(fx: 0.24, pose: .stand), Spot(fx: 0.76, pose: .stand)],
        [Spot(fx: 0.8, pose: .read), Spot(fx: 0.38, pose: .play), Spot(fx: 0.6, pose: .stand)],
        [Spot(fx: 0.2, pose: .sleep), Spot(fx: 0.5, pose: .sleep), Spot(fx: 0.8, pose: .sleep)],
        [Spot(fx: 0.4, pose: .bathe), Spot(fx: 0.82, pose: .stand)],
        [Spot(fx: 0.47, pose: .stir), Spot(fx: 0.8, pose: .stand), Spot(fx: 0.64, pose: .nap)],
        [Spot(fx: 0.24, pose: .eat), Spot(fx: 0.5, pose: .eat), Spot(fx: 0.76, pose: .eat)],
    ]
    /// 때(아침·낮·저녁·밤)마다 식구가 가 있을 방과 자리. 고양이는 자리 대신 방 안 어디쯤(fx).
    private let plan: [[(Int, Int)]] = [
        [(5, 1), (5, 0), (5, 2), (4, 0)],
        [(0, 0), (1, 0), (1, 1), (4, 1)],
        [(1, 0), (3, 1), (3, 0), (5, 1)],
        [(2, 0), (2, 1), (2, 2), (4, 2)],
    ]
    private let catPlan: [(Int, Double)] = [(4, 0.92), (0, 0.3), (1, 0.52), (2, 0.66)]
    private let wallpaper: [UInt32] = [0xeccfbd, 0xd3dcc6, 0xcbd7e3, 0xcfe6e3, 0xf2e3c4, 0xedd6c4]
    private let windowX = [0.14, 0.86, 0.5, 0.68, 0.52, 0.18]
    private let lampX = [0.74, 0.64, 0.8, 0.52, 0.3, 0.5]
    private let robes: [UInt32] = [0xd0694f, 0xa08bb8, 0x5fa8dc, 0xf4ecdc]
    private let voices = [196.0, 329.63, 523.25, 261.63]

    private var dolls: [Doll] = []
    private var bits: [Bit] = []
    private var phase = 0, clock = 0.0, turns = 0, auto = 0.0
    private var skip = Int(ProcessInfo.processInfo.environment["JOMUL_CASTLE"] ?? "") ?? 0   // (확인용) 처음에 넘길 때의 수
    private var lit = [Bool](repeating: false, count: 6)
    private var W = 0.0, H = 0.0, T = 0.0
    private var lastDate: Date?
    // 방 물건
    private var books = [Double](repeating: 9, count: 10), globe = 0.0, globeV = 0.4
    private var toot = 9.0, curtains = false, shower = false, showerAcc = 0.0, duck = 9.0
    private var pot = 9.0, oven = false, ovenK = 0.0, pans = [Double](repeating: 9, count: 3)
    private var plates = [1, 2, 3], clink = [Double](repeating: 9, count: 3)
    private var mouse = -6.0          // 생쥐: 음수면 숨어 있는 시간, 0…3 은 내다보는 중
    private var arrived: [Int] = []
    private var bell = 9.0, flagKick = 0.0, guardX = 0.3, guardDir = 1.0, salute = 9.0, steamAcc = 0.0

    init() {
        dolls = (0..<5).map { Doll(kind: $0, goal: Goal(room: 0, fx: 0.5, pose: .stand, spot: nil)) }
        for i in dolls.indices { dolls[i].goal = planned(i) }
    }

    // MARK: 자리

    private var wide: Bool { W > H }
    private var cols: Int { wide ? 3 : 2 }
    private var rows: Int { wide ? 2 : 3 }
    private var u: Double { min(W, H) }
    private var order: [Int] { wide ? [2, 0, 1, 3, 4, 5] : [0, 1, 2, 3, 4, 5] }
    private var bx: Double { W * (wide ? 0.1 : 0.06) }
    private var bw: Double { W - bx * 2 }
    private var top: Double { H * (wide ? 0.3 : 0.25) }
    private var bottom: Double { H * 0.955 }
    private var shaftW: Double { clamp(u * 0.085, 30, 54) }
    private let wallT = 6.0, slab = 9.0
    private var rw: Double { (bw - shaftW - (cols == 3 ? wallT : 0)) / Double(cols) }
    private var rh: Double { (bottom - top) / Double(rows) }
    private var m: Double { min(rw, rh - slab) }
    private var shaftX: Double { bx + rw + shaftW / 2 }

    /// 방 안쪽 네모(바닥 판은 빼고)
    private func rect(_ room: Int) -> CGRect {
        let i = order.firstIndex(of: room) ?? 0, c = i % cols, r = i / cols
        let x = bx + Double(c) * rw + (c >= 1 ? shaftW : 0) + (c >= 2 ? wallT : 0)
        return CGRect(x: x, y: top + Double(r) * rh, width: rw, height: rh - slab)
    }
    private func roomAt(_ x: Double, _ y: Double) -> Int {
        var best = 0, bd = Double.infinity
        for k in 0..<6 {
            let r = rect(k)
            let dx = max(Double(r.minX) - x, 0, x - Double(r.maxX)), dy = max(Double(r.minY) - y, 0, y - Double(r.maxY) - slab)
            if dx + dy < bd { bd = dx + dy; best = k }
        }
        return best
    }
    private func height(_ kind: Int) -> Double { m * [0.44, 0.42, 0.31, 0.4, 0.15][kind] }
    private func goalPoint(_ g: Goal) -> (x: Double, y: Double) {
        let r = rect(g.room)
        return (Double(r.minX) + g.fx * Double(r.width), Double(r.maxY))
    }
    private func planned(_ i: Int) -> Goal {
        if i == 4 { let c = catPlan[phase]; return Goal(room: c.0, fx: c.1, pose: phase == 3 ? .sleep : .stand, spot: nil) }
        let p = plan[phase][i]
        return Goal(room: p.0, fx: spots[p.0][p.1].fx, pose: spots[p.0][p.1].pose, spot: p.1)
    }
    /// 머리만 내놓는 자세(잠·목욕)일 때 머리 중심
    private func headPoint(_ d: Doll) -> (x: Double, y: Double) {
        let h = height(d.kind)
        if d.kind == 4 { return (d.x, d.y - h * 0.5) }
        if !d.moving, !d.falling, d.held == nil {
            if d.goal.pose == .sleep { return (d.x, d.y - m * 0.25 - h * 0.21 * 0.6) }
            if d.goal.pose == .bathe { return (d.x, d.y - m * 0.3 - h * 0.21 * 0.75) }
        }
        return (d.x, d.y - h * 0.6)
    }
    /// 해(달)의 자리. 아침엔 왼쪽, 낮엔 가운데, 저녁엔 오른쪽. 밤과 낮이 바뀔 때는 가라앉았다가 떠오른다.
    private var sun: (x: Double, y: Double, r: Double, moon: Bool, show: Double) {
        let c = clock.truncatingRemainder(dividingBy: 4), k = Int(c) % 4, f = c - Double(Int(c)), n = (k + 1) % 4
        let keys = [0.2, 0.5, 0.8, 0.5], span = wide ? 0.5 : 0.56
        let swap = k >= 2                                   // 저녁→밤, 밤→아침
        let show = swap ? abs(f - 0.5) * 2 : 1.0
        let p = swap ? (f < 0.5 ? keys[k] : keys[n]) : keys[k] + (keys[n] - keys[k]) * f
        let moon = (k == 2 && f >= 0.5) || (k == 3 && f < 0.5)
        let y = top * (wide ? 0.46 : 0.36) - sin(p * .pi) * top * 0.16 + (1 - show) * top * 0.5
        return (W * (0.5 - span / 2 + span * p), y, clamp(u * 0.06, 20, 32), moon, show)
    }
    private var towerW: Double { clamp(u * 0.18, 56, 96) }
    private var towerH: Double { min(H * 0.1, top * 0.4) }
    private var bellAt: (x: Double, y: Double) { (bx + bw - towerW / 2 + 6, top - towerH * 0.45) }

    // MARK: 하루

    private func advance() {
        turns += 1; phase = turns % 4; auto = 0
        for i in dolls.indices where dolls[i].held == nil { dolls[i].goal = planned(i); dolls[i].awake = 0 }
        // 저녁엔 불을 켜고, 밤엔 끄고, 아침엔 커튼을 걷는다
        lit = [Bool](repeating: phase == 2, count: 6)
        if phase == 0 { curtains = false }
        if phase == 3 { curtains = true; shower = false }
        let tune: [[Int]] = [[0, 2, 4, 7], [4, 5, 7], [7, 5, 4, 2], [4, 2, 0]]
        for (k, n) in tune[phase].enumerated() {
            DispatchQueue.main.asyncAfter(deadline: .now() + Double(k) * 0.13) { S.glass(PENTA[n], 0.5) }
        }
        Haptic.buzz(8)
    }

    private func emit(_ kind: Int, _ x: Double, _ y: Double, vx: Double = 0, vy: Double = 0, life: Double = 1, size: Double = 6) {
        guard bits.count < 160 else { return }
        var b = Bit(kind: kind, x: x, y: y, vx: vx, vy: vy, life: life, size: size)
        // 방 안에서 생긴 김·거품·물방울은 그 방 천장과 바닥을 넘지 않는다
        for room in 0..<6 {
            let r = rect(room)
            if r.contains(CGPoint(x: x, y: y)) { b.lo = Double(r.minY) + size; b.hi = Double(r.maxY) - (kind == 2 ? m * 0.3 : size) }   // 물방울은 욕조 물 높이까지
        }
        bits.append(b)
    }

    func tick(_ date: Date, _ size: CGSize) {
        let w = Double(size.width), h = Double(size.height)
        let resized = w != W || h != H
        W = w; H = h
        let dt = min(lastDate.map { date.timeIntervalSince($0) } ?? 1 / 60, 1 / 30)
        lastDate = date
        guard dt > 0, W > 0 else { return }
        while skip > 0 { skip -= 1; advance(); clock = Double(turns) }
        if resized || T == 0 { for i in dolls.indices { let p = goalPoint(dolls[i].goal); dolls[i].x = p.x; dolls[i].y = p.y; dolls[i].moving = false; dolls[i].falling = false } }
        T += dt
        clock += (Double(turns) - clock) * min(1, dt * 2.2)
        auto += dt
        if auto > 50, !dolls.contains(where: { $0.held != nil }) { advance() }

        arrived = []
        for i in dolls.indices { stepDoll(i, dt) }
        // 방에 들어서면 먼저 와 있던 식구와 폴짝 인사한다
        for i in arrived where dolls[i].kind != 4 && dolls[i].goal.pose != .sleep {
            var met = false
            for j in dolls.indices where j != i && dolls[j].kind != 4 && dolls[j].goal.room == dolls[i].goal.room
                && !dolls[j].moving && !dolls[j].falling && dolls[j].held == nil && dolls[j].goal.pose != .sleep && dolls[j].goal.pose != .nap {
                dolls[j].hop = 0; met = true
            }
            if met { dolls[i].hop = 0; S.boing(voices[dolls[i].kind], 0.3) }
        }
        // 부엌 구석 쥐구멍의 생쥐: 가끔 내다보고, 밤에는 더 자주
        mouse += dt
        if mouse > 3 { mouse = -Double.random(in: phase == 3 ? 4...8 : 8...15) }

        // 방 물건들의 시간
        for i in books.indices { books[i] += dt }
        for i in pans.indices { pans[i] += dt }
        for i in clink.indices { clink[i] += dt }
        toot += dt; duck += dt; pot += dt; bell += dt; salute += dt
        globe += globeV * dt; globeV += (0.4 - globeV) * min(1, dt * 0.8)
        ovenK += ((oven ? 1 : 0) - ovenK) * min(1, dt * 9)
        flagKick *= pow(0.3, dt)
        if salute > 1.2 {
            guardX += guardDir * dt * 0.05
            if guardX > 0.72 { guardDir = -1 } else if guardX < 0.28 { guardDir = 1 }
        }
        if shower {
            showerAcc += dt * 40
            let r = rect(3), fl = Double(r.maxY)
            while showerAcc > 1 {
                showerAcc -= 1
                emit(2, Double(r.minX) + Double(r.width) * 0.4 - m * 0.26 + Double.random(in: -0.06...0.06) * m, fl - m * 0.72, vx: Double.random(in: -10...10), vy: 120, life: 0.55, size: 2.2)
            }
        }
        // 냄비 김: 요리사가 젓고 있거나 방금 뚜껑을 건드렸을 때
        let cooking = dolls[3].goal.room == 4 && dolls[3].goal.pose == .stir && !dolls[3].moving && dolls[3].held == nil
        if cooking || pot < 1.2 {
            steamAcc += dt * (pot < 1.2 ? 9 : 3)
            if steamAcc > 1 {
                steamAcc = 0
                let r = rect(4)
                emit(0, Double(r.minX) + Double(r.width) * 0.26 + Double.random(in: -6...6), Double(r.maxY) - m * 0.48, vx: Double.random(in: -8...8), vy: -28, life: 1.5, size: m * 0.035)
            }
        }
        for i in bits.indices {
            bits[i].t += dt
            if bits[i].kind == 2 { bits[i].vy += 900 * dt }
            if bits[i].kind == 1 { bits[i].vx += sin(T * 4 + Double(i)) * 30 * dt }
            bits[i].x += bits[i].vx * dt; bits[i].y += bits[i].vy * dt
        }
        bits.removeAll { $0.t > $0.life || $0.y < $0.lo || $0.y > $0.hi }
    }

    private func stepDoll(_ i: Int, _ dt: Double) {
        var d = dolls[i]
        d.hop += dt
        d.awake = max(0, d.awake - dt)
        defer { dolls[i] = d }
        guard d.held == nil else { return }
        let g = goalPoint(d.goal)
        if d.falling {
            d.vy += 2400 * dt; d.y += d.vy * dt
            if d.y >= g.y {
                d.y = g.y; d.falling = false; d.hop = 0.22
                if d.kind == 4 { S.tick(3) } else { S.knock(.wood, clamp(d.vy / 2600, 0.1, 0.5)) }
                Haptic.buzz(5)
            }
            return
        }
        // 고양이는 깨어 있으면 방 안을 어슬렁거린다
        if d.kind == 4, d.goal.pose == .stand, !d.moving {
            d.roam -= dt
            if d.roam < 0 { d.roam = Double.random(in: 3...7); d.goal.fx = Double.random(in: 0.12...0.9) }
        }
        let speed = m * (d.kind == 4 ? 0.9 : 1.15)
        func toward(_ v: Double, _ t: Double) -> Double { abs(t - v) <= speed * dt ? t : v + (t > v ? 1 : -1) * speed * dt }
        if abs(d.y - g.y) > 1 {
            // 다른 층이면 사다리로 가서 오르내린다
            d.moving = true
            if abs(d.x - shaftX) > 1 { let nx = toward(d.x, shaftX); d.face = nx >= d.x ? 1 : -1; d.x = nx }
            else { d.y = toward(d.y, g.y) }
        } else if abs(d.x - g.x) > 1 {
            d.moving = true; d.y = g.y
            let nx = toward(d.x, g.x); d.face = nx >= d.x ? 1 : -1; d.x = nx
        } else {
            if d.moving, d.goal.pose == .bathe { S.splash(0.4); for _ in 0..<5 { bubble(d.x, d.y - m * 0.3) } }
            if d.moving { arrived.append(i) }
            d.moving = false; d.x = g.x; d.y = g.y
            let asleep = (d.goal.pose == .sleep || d.goal.pose == .nap) && d.awake <= 0
            if asleep {
                d.zz += dt
                if d.zz > 1.5 { d.zz = 0; let hp = headPoint(d); emit(4, hp.x + m * 0.08, hp.y - m * 0.1, vx: 9, vy: -20, life: 1.6, size: m * 0.035) }
            }
            if d.goal.pose == .bathe, Int(T * 60) % 50 == i { bubble(d.x + Double.random(in: -0.2...0.2) * m, d.y - m * 0.3) }
        }
    }

    private func bubble(_ x: Double, _ y: Double) {
        emit(1, x, y, vx: Double.random(in: -14...14), vy: Double.random(in: -60 ... -30), life: Double.random(in: 0.9...1.7), size: Double.random(in: 0.022...0.045) * m)
    }

    // MARK: 그리기

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        let c = clock.truncatingRemainder(dividingBy: 4), k = Int(c) % 4, f = c - Double(Int(c)), n = (k + 1) % 4
        let skyTop: [UInt32] = [0xbfdde0, 0xbcdde6, 0x8d8fbb, 0x1f2a4d], skyLow: [UInt32] = [0xf7dcc0, 0xf4ecdc, 0xf2b48a, 0x4a4f7a]
        let darks = [0.04, 0.0, 0.42, 1.0], dark = darks[k] + (darks[n] - darks[k]) * f
        let sky0 = blend(skyTop[k], skyTop[n], f), sky1 = blend(skyLow[k], skyLow[n], f)
        ctx.fill(Path(CGRect(x: -BLEED, y: -BLEED, width: W + BLEED * 2, height: H + BLEED * 2)), with: .linearGradient(
            Gradient(colors: [sky0, sky1]), startPoint: CGPoint(x: 0, y: -40), endPoint: CGPoint(x: 0, y: wide ? H * 0.9 : top * 1.5)))
        drawSky(ctx, dark)

        // 땅
        ctx.fill(Path(CGRect(x: -BLEED, y: bottom - 4, width: W + BLEED * 2, height: H - bottom + BLEED)), with: .color(Color(hex: 0x8fd3a0)))
        ctx.fill(Path(CGRect(x: -BLEED, y: bottom - 4, width: W + BLEED * 2, height: 5)), with: .color(Color(hex: 0xa8dfb4)))
        drawOutside(ctx, dark)

        for room in 0..<6 { drawRoom(ctx, room, front: false, sky: sky1) }
        drawShaft(ctx)
        let behind: (Doll) -> Bool = { d in
            !d.moving && !d.falling && d.held == nil && d.kind != 4 && (d.goal.pose == .eat || d.goal.pose == .sleep || d.goal.pose == .bathe)
        }
        for d in dolls where behind(d) { drawDoll(ctx, d) }
        for room in 0..<6 { drawRoom(ctx, room, front: true, sky: sky1) }
        for d in dolls where !behind(d) && d.held == nil { drawDoll(ctx, d) }

        // 어둠과 불빛
        for room in 0..<6 {
            let r = rect(room)
            let shade = dark * (lit[room] ? 0.1 : 0.5)
            if shade > 0.01 { ctx.fill(Path(r.insetBy(dx: 0, dy: 0)), with: .color(Color(hex: 0x1b2647, opacity: shade))) }
            if lit[room] {
                let lx = Double(r.minX) + lampX[room] * Double(r.width), ly = Double(r.minY) + Double(r.height) * 0.1 + m * 0.1
                ctx.fill(ellipsePath(lx, ly, m * 0.55, m * 0.55), with: .radialGradient(
                    Gradient(colors: [Color(hex: 0xffe08a, opacity: 0.2 + 0.35 * dark), Color(hex: 0xffe08a, opacity: 0)]),
                    center: CGPoint(x: lx, y: ly), startRadius: 2, endRadius: m * 0.55))
            }
        }
        if dark > 0.01 {
            ctx.fill(Path(CGRect(x: shaftX - shaftW / 2, y: top, width: shaftW, height: bottom - top)), with: .color(Color(hex: 0x1b2647, opacity: dark * 0.4)))
        }
        drawBits(ctx)
        for d in dolls where d.held != nil { drawDoll(ctx, d) }
    }

    private func drawSky(_ ctx: GraphicsContext, _ dark: Double) {
        let night = clamp((dark - 0.45) / 0.55, 0, 1)
        if night > 0.02 {
            for i in 0..<26 {
                let fx = (Double(i) * 0.6180339).truncatingRemainder(dividingBy: 1), fy = (Double(i) * 0.3819 + 0.2).truncatingRemainder(dividingBy: 1)
                let tw = 0.55 + 0.45 * sin(T * 1.7 + Double(i) * 2.1), r = 1.2 + Double(i % 3) * 0.6
                ctx.fill(ellipsePath(W * fx, top * fy * 0.95 - 20, r, r), with: .color(Color(hex: 0xfff3c4, opacity: night * tw)))
            }
        }
        // 구름
        for (i, cl) in [(0.16, 9.0, 1.0), (0.42, 5.0, 0.7)].enumerated() {
            let x = (T * cl.1 + Double(i) * W * 0.6).truncatingRemainder(dividingBy: W + 200) - 100, y = top * cl.0, kk = u * 0.045 * cl.2
            for (dx, r) in [(-1.2, 0.8), (0.0, 1.2), (1.3, 0.9)] {
                ctx.fill(ellipsePath(x + dx * kk, y + (1.2 - r) * kk * 0.6, r * kk * 1.1, r * kk * 0.8), with: .color(Color(hex: 0xfbf6ea, opacity: 0.9 - night * 0.6)))
            }
        }
        // 해와 달: 누르면 다음 때로 넘어간다
        let s = sun, isMoon = s.moon
        var g = ctx
        g.opacity = s.show
        g.translateBy(x: s.x, y: s.y)
        if isMoon {
            g.fill(ellipsePath(0, 0, s.r * 1.6, s.r * 1.6), with: .color(Color(hex: 0xfff3c4, opacity: 0.16)))
            g.fill(ellipsePath(0, 0, s.r, s.r), with: .color(Color(hex: 0xfbf3d4)))
            for (x, y, r) in [(-0.32, -0.28, 0.2), (0.36, 0.16, 0.14), (-0.12, 0.44, 0.11)] { g.fill(ellipsePath(s.r * x, s.r * y, s.r * r, s.r * r), with: .color(Color(hex: 0xe6d9ac))) }
            for sgn in [-1.0, 1.0] {
                var e = Path(); e.addArc(center: CGPoint(x: sgn * s.r * 0.3, y: 0), radius: s.r * 0.1, startAngle: .radians(0), endAngle: .radians(.pi), clockwise: false)
                g.stroke(e, with: .color(.ink.opacity(0.7)), style: StrokeStyle(lineWidth: 2, lineCap: .round))
            }
        } else {
            g.fill(ellipsePath(0, 0, s.r * 1.75, s.r * 1.75), with: .color(Color(hex: 0xdba63f, opacity: 0.2)))
            // 눌러 보라고 가끔 번지는 고리
            let ping = (T * 0.4).truncatingRemainder(dividingBy: 1)
            if auto > 4 { g.stroke(ellipsePath(0, 0, s.r * (1.2 + ping * 1.4), s.r * (1.2 + ping * 1.4)), with: .color(Color(hex: 0xdba63f, opacity: 0.5 * (1 - ping))), lineWidth: 2.5) }
            var rays = g
            rays.rotate(by: .radians(T * 0.25))
            for i in 0..<10 { var r = rays; r.rotate(by: .radians(Double(i) * TAU / 10)); r.fill(box(-s.r * 0.1, -s.r * 1.6, s.r * 0.2, s.r * 0.4, s.r * 0.1), with: .color(.mustard)) }
            g.fill(ellipsePath(0, 0, s.r, s.r), with: .color(phase == 2 ? Color(hex: 0xe89a4a) : .mustard))
            for sgn in [-1.0, 1.0] { g.fill(ellipsePath(sgn * s.r * 0.32, -s.r * 0.12, s.r * 0.09, s.r * 0.11), with: .color(.ink)) }
            var smile = Path()
            smile.addArc(center: CGPoint(x: 0, y: s.r * 0.12), radius: s.r * 0.28, startAngle: .radians(0.4), endAngle: .radians(.pi - 0.4), clockwise: false)
            g.stroke(smile, with: .color(.ink), style: StrokeStyle(lineWidth: 2, lineCap: .round))
        }
    }

    /// 성의 겉모습: 탑·깃발·종·성벽 위 보초·돌벽
    private func drawOutside(_ ctx: GraphicsContext, _ dark: Double) {
        let stone = Color(hex: 0xe3d8c4), stoneDark = Color(hex: 0xcbbda3), tw = towerW, th = towerH
        let cone = min(tw * 0.8, top * 0.4)
        for side in [0.0, 1.0] {
            let x = side == 0 ? bx - 8 : bx + bw - tw + 8
            ctx.fill(box(x, top - th, tw, th + 20, 4), with: .color(stone))
            ctx.fill(box(x - 4, top - th - 6, tw + 8, 10, 4), with: .color(stoneDark))
            ctx.fill(shapeOf([(x - 8, top - th - 4), (x + tw / 2, top - th - cone), (x + tw + 8, top - th - 4)]), with: .color(.coral))
            ctx.fill(shapeOf([(x + tw / 2, top - th - cone), (x + tw + 8, top - th - 4), (x + tw * 0.62, top - th - 4)]), with: .color(Color(hex: 0xa84a36, opacity: 0.45)))
            // 탑 창(오른쪽 탑에는 종)
            let ax = x + tw / 2, ay = top - th * 0.5, aw = tw * 0.3, ah = th * 0.62
            var arch = Path()
            arch.move(to: CGPoint(x: ax - aw, y: ay + ah / 2)); arch.addLine(to: CGPoint(x: ax - aw, y: ay - ah * 0.1))
            arch.addQuadCurve(to: CGPoint(x: ax + aw, y: ay - ah * 0.1), control: CGPoint(x: ax, y: ay - ah * 0.9))
            arch.addLine(to: CGPoint(x: ax + aw, y: ay + ah / 2)); arch.closeSubpath()
            ctx.fill(arch, with: .color(Color(hex: 0x5a3d26, opacity: 0.75)))
            if side == 0 { ctx.fill(arch, with: .color(Color(hex: 0xffe08a, opacity: 0.75 * dark))) }
            // 깃발
            let px = x + tw / 2, py = top - th - cone, fl = tw * 0.42, wave = sin(T * (3 + flagKick * 9) + side * 2) * fl * (0.12 + flagKick * 0.2)
            ctx.stroke(seg(px, py + 2, px, py - fl * 0.9), with: .color(.walnut), style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
            var flag = Path()
            flag.move(to: CGPoint(x: px, y: py - fl * 0.9))
            flag.addQuadCurve(to: CGPoint(x: px + fl, y: py - fl * 0.66 + wave), control: CGPoint(x: px + fl * 0.5, y: py - fl * 0.95 - wave))
            flag.addQuadCurve(to: CGPoint(x: px, y: py - fl * 0.42), control: CGPoint(x: px + fl * 0.5, y: py - fl * 0.5 + wave))
            flag.closeSubpath()
            ctx.fill(flag, with: .color(side == 0 ? Color.mustard : Color.sky))
        }
        // 종
        let b = bellAt, swing = bell < 1.6 ? sin(bell * 13) * exp(-bell * 2.4) * 0.5 : 0, bs = th * 0.26
        var bg = ctx
        bg.translateBy(x: b.x, y: b.y - bs * 1.1); bg.rotate(by: .radians(swing))
        bg.fill(shapeOf([(-bs * 0.5, bs * 0.3), (bs * 0.5, bs * 0.3), (bs * 0.9, bs * 1.7), (-bs * 0.9, bs * 1.7)]), with: .color(.mustard))
        bg.fill(ellipsePath(0, bs * 0.35, bs * 0.5, bs * 0.4), with: .color(.mustard))
        bg.fill(ellipsePath(0, bs * 1.85, bs * 0.22, bs * 0.22), with: .color(Color(hex: 0xa87a22)))

        // 보초(성벽 뒤에 서 있어 허리 위만 보인다)
        let gx = bx + bw * guardX, gh = min(m * 0.36, top * 0.36)
        drawFigure(ctx, kind: 5, x: gx, feet: top + gh * 0.28, h: gh, pose: .stand, moving: salute > 1.2, face: guardDir, hop: salute, shut: false, held: false, t: T + 5)
        if dark > 0.4 {   // 밤에는 등불을 든다
            ctx.fill(ellipsePath(gx - gh * 0.36, top - gh * 0.3, gh * 0.5, gh * 0.5), with: .radialGradient(
                Gradient(colors: [Color(hex: 0xffe08a, opacity: 0.55 * dark), Color(hex: 0xffe08a, opacity: 0)]), center: CGPoint(x: gx - gh * 0.36, y: top - gh * 0.3), startRadius: 1, endRadius: gh * 0.5))
            ctx.fill(box(gx - gh * 0.42, top - gh * 0.36, gh * 0.12, gh * 0.16, 2), with: .color(Color(hex: 0xffe08a)))
        }
        // 돌벽과 톱니 모양 성가퀴
        ctx.fill(box(bx - 10, top - 4, bw + 20, bottom - top + 6, 6), with: .color(stone))
        let mw = clamp(u * 0.045, 14, 22)
        var x = bx - 10
        var i = 0
        while x < bx + bw + 10 - mw * 0.5 {
            if i % 2 == 0 { ctx.fill(box(x, top - mw * 0.75, mw, mw * 0.8, 3), with: .color(stone)) }
            x += mw; i += 1
        }
        ctx.fill(box(bx - 10, top - 4, bw + 20, 5, 2), with: .color(stoneDark))
        // 돌 무늬
        for (fx, fy) in [(0.02, 0.2), (0.98, 0.45), (0.02, 0.7), (0.98, 0.86)] {
            ctx.fill(box(bx - 8 + (bw + 6) * fx - 5, top + (bottom - top) * fy, 10, 5, 2), with: .color(stoneDark.opacity(0.7)))
        }
    }

    private func drawShaft(_ ctx: GraphicsContext) {
        let x0 = shaftX - shaftW / 2
        ctx.fill(Path(CGRect(x: x0, y: top, width: shaftW, height: bottom - top)), with: .color(Color(hex: 0xb9a98c)))
        ctx.fill(Path(CGRect(x: x0, y: top, width: 4, height: bottom - top)), with: .color(Color(hex: 0x8f7f66, opacity: 0.35)))
        let lw = shaftW * 0.46
        for sgn in [-1.0, 1.0] {
            ctx.stroke(seg(shaftX + sgn * lw / 2, top + 6, shaftX + sgn * lw / 2, bottom - 2), with: .color(.walnut), style: StrokeStyle(lineWidth: 3.5, lineCap: .round))
        }
        var y = top + 14
        while y < bottom - 6 { ctx.stroke(seg(shaftX - lw / 2, y, shaftX + lw / 2, y), with: .color(.beech), style: StrokeStyle(lineWidth: 3.5, lineCap: .round)); y += 13 }
    }

    /// 방 하나. front가 false면 벽과 뒤쪽 가구, true면 인형 앞을 가리는 가구.
    private func drawRoom(_ ctx: GraphicsContext, _ room: Int, front: Bool, sky: Color) {
        let r = rect(room), w = Double(r.width), h = Double(r.height), m = self.m
        var g = ctx
        g.translateBy(x: r.minX, y: r.minY)
        if !front {
            g.fill(Path(CGRect(x: 0, y: 0, width: w, height: h)), with: .color(Color(hex: wallpaper[room])))
            g.fill(Path(CGRect(x: 0, y: h * 0.7, width: w, height: h * 0.3)), with: .color(.black.opacity(0.05)))
            g.fill(Path(CGRect(x: 0, y: h * 0.7, width: w, height: 3)), with: .color(.white.opacity(0.35)))
            // 바닥 판
            g.fill(Path(CGRect(x: 0, y: h, width: w, height: slab)), with: .color(.beech))
            g.fill(Path(CGRect(x: 0, y: h, width: w, height: 2.5)), with: .color(Color(hex: 0xf0dfbf)))
            // 사다리로 나가는 문
            let i = order.firstIndex(of: room) ?? 0, c = i % cols, dh = m * 0.5
            let edges: [Double] = c == 0 ? [w] : (c == 1 && cols == 3 ? [0, w] : [0])
            for edge in edges {
                g.fill(box(edge - 7, h - dh, 14, dh, 7), with: .color(Color(hex: 0x5a3d26, opacity: 0.3)))
            }
            // 창: 바깥 하늘빛이 비친다
            let wx = windowX[room] * w, wy = h * 0.3, ww = m * 0.085, wh = m * 0.2
            var win = Path()
            win.move(to: CGPoint(x: wx - ww, y: wy + wh / 2)); win.addLine(to: CGPoint(x: wx - ww, y: wy - wh * 0.15))
            win.addQuadCurve(to: CGPoint(x: wx + ww, y: wy - wh * 0.15), control: CGPoint(x: wx, y: wy - wh * 0.85))
            win.addLine(to: CGPoint(x: wx + ww, y: wy + wh / 2)); win.closeSubpath()
            g.fill(win, with: .color(sky))
            if room == 2 {   // 침실 커튼
                var cg = g
                cg.clip(to: win)
                let k = curtains ? 1.0 : 0.3
                for sgn in [-1.0, 1.0] { cg.fill(box(wx + (sgn < 0 ? -ww : ww - ww * k), wy - wh, ww * k, wh * 2), with: .color(Color(hex: 0x6f8fb8))) }
            }
            g.stroke(win, with: .color(Color(hex: 0xfbf6ea)), lineWidth: 3)
            g.stroke(seg(wx, wy - wh * 0.5, wx, wy + wh / 2), with: .color(Color(hex: 0xfbf6ea)), lineWidth: 2)
            // 매달린 등
            let lx = lampX[room] * w, ly = h * 0.1
            g.stroke(seg(lx, 0, lx, ly), with: .color(.walnut), lineWidth: 1.5)
            g.fill(ellipsePath(lx, ly + m * 0.075, m * 0.03, m * 0.03), with: .color(lit[room] ? Color(hex: 0xfff3c4) : Color(hex: 0xcdb48c)))
            g.fill(shapeOf([(lx - m * 0.03, ly), (lx + m * 0.03, ly), (lx + m * 0.075, ly + m * 0.07), (lx - m * 0.075, ly + m * 0.07)]), with: .color(room == 3 ? .sage : .coral))
        }
        switch room {
        case 0: throneRoom(g, w, h, m, front)
        case 1: library(g, w, h, m, front)
        case 2: bedroom(g, w, h, m, front)
        case 3: bath(g, w, h, m, front)
        case 4: kitchen(g, w, h, m, front)
        default: dining(g, w, h, m, front)
        }
    }

    private func throneRoom(_ g: GraphicsContext, _ w: Double, _ h: Double, _ m: Double, _ front: Bool) {
        guard !front else { return }
        // 붉은 융단과 단
        g.fill(box(w * 0.12, h - 4, w * 0.76, 4, 2), with: .color(.coral))
        g.fill(box(w * 0.5 - m * 0.26, h - m * 0.07, m * 0.52, m * 0.07, 3), with: .color(Color(hex: 0xc99a62)))
        // 왕좌
        let x = w * 0.5
        g.fill(box(x - m * 0.17, h - m * 0.66, m * 0.34, m * 0.6, m * 0.12), with: .color(Color(hex: 0xa84a36)))
        g.fill(box(x - m * 0.13, h - m * 0.61, m * 0.26, m * 0.5, m * 0.09), with: .color(.coral))
        g.fill(ellipsePath(x, h - m * 0.66, m * 0.05, m * 0.05), with: .color(.mustard))
        for sgn in [-1.0, 1.0] { g.fill(box(x + sgn * m * 0.2 - m * 0.035, h - m * 0.3, m * 0.07, m * 0.24, m * 0.03), with: .color(.mustard)) }
        g.fill(box(x - m * 0.2, h - m * 0.16, m * 0.4, m * 0.1, m * 0.03), with: .color(Color(hex: 0xa84a36)))
        // 벽에 건 나팔
        let k = toot < 0.5 ? 1 + sin(toot / 0.5 * .pi) * 0.25 : 1
        var t = g
        t.translateBy(x: w * 0.88, y: h - m * 0.44); t.rotate(by: .radians(-0.5)); t.scaleBy(x: k, y: k)
        t.fill(box(-m * 0.13, -m * 0.014, m * 0.18, m * 0.028, m * 0.014), with: .color(.mustard))
        t.fill(shapeOf([(m * 0.03, -m * 0.014), (m * 0.13, -m * 0.07), (m * 0.13, m * 0.07), (m * 0.03, m * 0.014)]), with: .color(.mustard))
        t.fill(ellipsePath(m * 0.13, 0, m * 0.02, m * 0.07), with: .color(Color(hex: 0xa87a22)))
        // 방패 장식
        let sx = w * 0.3, sy = h * 0.34
        g.fill(shapeOf([(sx - m * 0.07, sy - m * 0.08), (sx + m * 0.07, sy - m * 0.08), (sx + m * 0.07, sy + m * 0.02), (sx, sy + m * 0.1), (sx - m * 0.07, sy + m * 0.02)]), with: .color(.sky))
        g.fill(ellipsePath(sx, sy - m * 0.01, m * 0.03, m * 0.03), with: .color(.mustard))
    }

    private func library(_ g: GraphicsContext, _ w: Double, _ h: Double, _ m: Double, _ front: Bool) {
        guard !front else { return }
        // 책장: 책마다 다른 소리가 난다
        let s = shelf(w, h, m)
        g.fill(box(s.x0 - 5, s.top - 5, s.x1 - s.x0 + 10, h - s.top + 5, 4), with: .color(.walnut))
        g.fill(box(s.x0, s.top, s.x1 - s.x0, h - s.top - 4, 2), with: .color(Color(hex: 0x7a5636)))
        let tints: [Color] = [.coral, .mustard, .sage, .sky, .plum]
        for row in 0..<2 {
            let base = s.top + s.rowH * Double(row + 1)
            g.fill(box(s.x0, base, s.x1 - s.x0, 4), with: .color(.walnut))
            for k in 0..<5 {
                let i = row * 5 + k, bh = s.rowH * (0.62 + 0.09 * Double((i * 3) % 4)), bx = s.x0 + s.bw * Double(k) + 2
                let lift = books[i] < 0.35 ? sin(books[i] / 0.35 * .pi) * s.rowH * 0.3 : 0
                g.fill(box(bx, base - bh - lift, s.bw - 4, bh, 2), with: .color(tints[(i + row) % 5]))
                g.fill(box(bx, base - bh * 0.72 - lift, s.bw - 4, 3), with: .color(.cream.opacity(0.8)))
            }
        }
        // 안락의자
        let cx = w * 0.8
        g.fill(box(cx - m * 0.16, h - m * 0.44, m * 0.32, m * 0.4, m * 0.1), with: .color(Color(hex: 0x6f9a7e)))
        g.fill(box(cx - m * 0.19, h - m * 0.2, m * 0.38, m * 0.17, m * 0.06), with: .color(.sage))
        for sgn in [-1.0, 1.0] { g.fill(box(cx + sgn * m * 0.15 - 2, h - m * 0.05, 4, m * 0.05), with: .color(.walnut)) }
        // 지구본
        let gx = w * 0.61, gy = h - m * 0.22, gr = m * 0.08
        g.fill(box(gx - 2, gy, 4, m * 0.2), with: .color(.walnut))
        g.fill(box(gx - gr * 0.8, h - 5, gr * 1.6, 5, 2), with: .color(.walnut))
        let ball = ellipsePath(gx, gy, gr, gr)
        g.fill(ball, with: .color(.sky))
        var land = g
        land.clip(to: ball)
        for i in 0..<4 {
            let ph = (globe + Double(i) * 0.9).truncatingRemainder(dividingBy: 3.6) / 3.6
            land.fill(ellipsePath(gx - gr * 1.4 + ph * gr * 2.8, gy + (Double(i % 2) - 0.5) * gr * 0.8, gr * 0.36, gr * 0.26), with: .color(.sage))
        }
        g.stroke(ball, with: .color(.walnut.opacity(0.5)), lineWidth: 1.5)
    }
    private func shelf(_ w: Double, _ h: Double, _ m: Double) -> (x0: Double, x1: Double, top: Double, rowH: Double, bw: Double) {
        let x0 = w * 0.07, x1 = w * 0.5, top = max(h * 0.2, h - m * 0.72), rowH = (h - 4 - top) / 2
        return (x0, x1, top, rowH, (x1 - x0) / 5)
    }

    private func bedroom(_ g: GraphicsContext, _ w: Double, _ h: Double, _ m: Double, _ front: Bool) {
        let bedW = min(w * 0.27, m * 0.42), quilt: [Color] = [.coral, .plum, .sky]
        for (i, s) in spots[2].enumerated() {
            let x = w * s.fx
            if !front {
                let top = m * (i == 2 ? 0.4 : 0.46)
                g.fill(box(x - bedW / 2, h - top, bedW, top - m * 0.03, m * 0.06), with: .color(.walnut))
                for sgn in [-1.0, 1.0] { g.fill(box(x + sgn * (bedW / 2 - m * 0.035) - m * 0.02, h - m * 0.06, m * 0.04, m * 0.06, 2), with: .color(.walnut)) }   // 다리
                g.fill(ellipsePath(x, h - m * 0.29, bedW * 0.4, m * 0.07), with: .color(Color(hex: 0xfbf6ea)))
            } else {
                g.fill(box(x - bedW / 2, h - m * 0.25, bedW, m * 0.22, m * 0.05), with: .color(quilt[i]))
                g.fill(box(x - bedW / 2, h - m * 0.25, bedW, m * 0.06, m * 0.03), with: .color(Color(hex: 0xfbf6ea)))
                for sgn in [-1.0, 1.0] { g.fill(ellipsePath(x + sgn * bedW * 0.22, h - m * 0.1, m * 0.025, m * 0.025), with: .color(.white.opacity(0.35))) }
            }
        }
    }

    private func bath(_ g: GraphicsContext, _ w: Double, _ h: Double, _ m: Double, _ front: Bool) {
        let x = w * 0.4, tw = m * 0.3, rim = h - m * 0.3
        if !front {
            // 타일
            var y = h * 0.72
            while y < h - 2 { g.stroke(seg(0, y, w, y), with: .color(.white.opacity(0.4)), lineWidth: 1); y += m * 0.07 }
            // 샤워기
            let px = x - tw - m * 0.06
            g.stroke(seg(px, h, px, h - m * 0.8), with: .color(Color(hex: 0x9aa3ab)), style: StrokeStyle(lineWidth: 4, lineCap: .round))
            g.stroke(seg(px, h - m * 0.8, px + m * 0.14, h - m * 0.8), with: .color(Color(hex: 0x9aa3ab)), style: StrokeStyle(lineWidth: 4, lineCap: .round))
            g.fill(shapeOf([(px + m * 0.1, h - m * 0.8), (px + m * 0.18, h - m * 0.8), (px + m * 0.21, h - m * 0.74), (px + m * 0.07, h - m * 0.74)]), with: .color(shower ? Color.sky : Color(hex: 0x9aa3ab)))
            // 수건과 거울
            let tx = w * 0.84
            g.fill(ellipsePath(tx, h * 0.34, m * 0.08, m * 0.1), with: .color(Color(hex: 0xe6f1f0)))
            g.stroke(ellipsePath(tx, h * 0.34, m * 0.08, m * 0.1), with: .color(.mustard), lineWidth: 3)
            g.stroke(seg(tx - m * 0.1, h - m * 0.34, tx + m * 0.1, h - m * 0.34), with: .color(.walnut), style: StrokeStyle(lineWidth: 3, lineCap: .round))
            g.fill(box(tx - m * 0.07, h - m * 0.34, m * 0.14, m * 0.2, 3), with: .color(.coral))
            g.fill(box(tx - m * 0.07, h - m * 0.19, m * 0.14, m * 0.03), with: .color(.cream))
            // 욕조 안쪽 물
            g.fill(ellipsePath(x, rim, tw, m * 0.035), with: .color(Color(hex: 0x9fcfd0)))
        } else {
            for sgn in [-1.0, 1.0] { g.fill(ellipsePath(x + sgn * tw * 0.7, h - m * 0.02, m * 0.03, m * 0.03), with: .color(.mustard)) }
            var tub = Path()
            tub.move(to: CGPoint(x: x - tw, y: rim))
            tub.addLine(to: CGPoint(x: x + tw, y: rim))
            tub.addQuadCurve(to: CGPoint(x: x + tw * 0.78, y: h - m * 0.03), control: CGPoint(x: x + tw, y: h - m * 0.03))
            tub.addLine(to: CGPoint(x: x - tw * 0.78, y: h - m * 0.03))
            tub.addQuadCurve(to: CGPoint(x: x - tw, y: rim), control: CGPoint(x: x - tw, y: h - m * 0.03))
            g.fill(tub, with: .color(Color(hex: 0xfbf6ea)))
            g.fill(box(x - tw - 4, rim - 4, tw * 2 + 8, 8, 4), with: .color(.white))
            // 거품과 오리
            for (dx, rr) in [(-0.7, 0.05), (-0.45, 0.04), (0.5, 0.045), (0.75, 0.035), (0.2, 0.03)] {
                g.fill(ellipsePath(x + tw * dx, rim - m * rr * 0.5, m * rr, m * rr), with: .color(.white.opacity(0.92)))
            }
            let dx = x + tw * 0.56, jump = duck < 0.4 ? sin(duck / 0.4 * .pi) * m * 0.12 : 0, dy = rim - m * 0.045 - jump + sin(T * 2) * 1.5
            g.fill(ellipsePath(dx, dy, m * 0.055, m * 0.04), with: .color(Color(hex: 0xf2c94c)))
            g.fill(ellipsePath(dx + m * 0.04, dy - m * 0.045, m * 0.032, m * 0.032), with: .color(Color(hex: 0xf2c94c)))
            g.fill(shapeOf([(dx + m * 0.065, dy - m * 0.05), (dx + m * 0.1, dy - m * 0.04), (dx + m * 0.065, dy - m * 0.03)]), with: .color(Color(hex: 0xf28a3a)))
            g.fill(ellipsePath(dx + m * 0.047, dy - m * 0.052, m * 0.007, m * 0.007), with: .color(.ink))
        }
    }

    private func kitchen(_ g: GraphicsContext, _ w: Double, _ h: Double, _ m: Double, _ front: Bool) {
        guard !front else { return }
        let x = w * 0.26, sw = m * 0.36, sh = m * 0.3, iron = Color(hex: 0x5c6167)
        // 화덕과 오븐
        g.fill(box(x - sw / 2, h - sh, sw, sh, 5), with: .color(iron))
        g.fill(box(x - sw / 2 - 3, h - sh - 4, sw + 6, 7, 3), with: .color(Color(hex: 0x3f4347)))
        g.fill(box(x - sw * 0.36, h - sh * 0.78, sw * 0.72, sh * 0.62, 4), with: .color(Color(hex: 0x2c2f33)))
        g.fill(box(x - sw * 0.3, h - sh * 0.7, sw * 0.6, sh * 0.46, 3), with: .color(Color(hex: 0xe89a4a, opacity: 0.35 + 0.6 * ovenK)))
        // 빵: 오븐을 열면 고개를 내민다
        if ovenK > 0.05 {
            g.fill(ellipsePath(x, h - sh * 0.42, sw * 0.2, sh * 0.16), with: .color(Color(hex: 0xd9a05a)))
            for d in [-0.5, 0.0, 0.5] { g.stroke(seg(x + sw * 0.1 * d - 3, h - sh * 0.5, x + sw * 0.1 * d + 3, h - sh * 0.4), with: .color(Color(hex: 0xb07a3c)), lineWidth: 2) }
        }
        var door = g
        door.translateBy(x: x, y: h - sh * 0.16); door.scaleBy(x: 1, y: 1 - ovenK * 0.8)
        door.fill(box(-sw * 0.36, -sh * 0.62, sw * 0.72, sh * 0.62, 4), with: .color(Color(hex: 0x50555b, opacity: 1 - ovenK * 0.25)))
        door.fill(box(-sw * 0.2, -sh * 0.56, sw * 0.4, 4, 2), with: .color(Color(hex: 0xcfcac0)))
        // 냄비: 뚜껑이 달그락
        let py = h - sh - 4, pw = sw * 0.3, rattle = pot < 0.5 ? abs(sin(pot * 30)) * m * 0.03 * (1 - pot * 2) : 0
        g.fill(box(x - pw, py - m * 0.13, pw * 2, m * 0.13, 5), with: .color(.coral))
        for sgn in [-1.0, 1.0] { g.fill(box(x + sgn * (pw + 3) - 4, py - m * 0.1, 8, 5, 2), with: .color(Color(hex: 0xa84a36))) }
        g.fill(box(x - pw - 2, py - m * 0.15 - rattle, pw * 2 + 4, 6, 3), with: .color(Color(hex: 0xa84a36)))
        g.fill(ellipsePath(x, py - m * 0.165 - rattle, 4, 4), with: .color(.mustard))
        // 매달린 냄비·국자
        let rail = h * 0.2
        g.stroke(seg(w * 0.62, rail, w * 0.96, rail), with: .color(.walnut), style: StrokeStyle(lineWidth: 3, lineCap: .round))
        for i in 0..<3 {
            let px = w * (0.67 + 0.12 * Double(i)), sw2 = pans[i] < 1.2 ? sin(pans[i] * 12) * exp(-pans[i] * 3) * 0.5 : 0, pr = m * (0.055 - 0.008 * Double(i))
            var p = g
            p.translateBy(x: px, y: rail); p.rotate(by: .radians(sw2))
            p.stroke(seg(0, 0, 0, m * 0.1), with: .color(Color(hex: 0x3f4347)), style: StrokeStyle(lineWidth: 3, lineCap: .round))
            p.fill(ellipsePath(0, m * 0.1 + pr, pr, pr), with: .color(i == 1 ? Color(hex: 0xb9783c) : iron))
            p.fill(ellipsePath(-pr * 0.3, m * 0.1 + pr * 0.7, pr * 0.3, pr * 0.2, -0.5), with: .color(.white.opacity(0.25)))
        }
        // 조리대: 빵과 채소
        let tx = w * 0.82, tw = m * 0.34, ty = h - m * tableH + 5
        for sgn in [-1.0, 1.0] { g.fill(box(tx + sgn * tw * 0.4 - 3, ty, 6, m * tableH - 5), with: .color(Color(hex: 0xb58a58))) }
        g.fill(box(tx - tw / 2, ty - 5, tw, 8, 4), with: .color(.beech))
        g.fill(ellipsePath(tx - tw * 0.22, ty - 5 - m * 0.035, m * 0.06, m * 0.035), with: .color(Color(hex: 0xd9a05a)))
        g.fill(ellipsePath(tx + tw * 0.12, ty - 5 - m * 0.03, m * 0.03, m * 0.03), with: .color(.coral))
        g.fill(ellipsePath(tx + tw * 0.3, ty - 5 - m * 0.02, m * 0.045, m * 0.02, -0.3), with: .color(Color(hex: 0xf28a3a)))
        // 쥐구멍과 생쥐
        let hx = w - m * 0.07, out = mouse < 0 ? 0 : sin(clamp(mouse / 3, 0, 1) * .pi)
        if out > 0.02 {
            let mx = hx - out * m * 0.11, my = h - m * 0.035
            g.fill(ellipsePath(mx + m * 0.02, my, m * 0.06, m * 0.035), with: .color(Color(hex: 0xa9a39a)))
            g.fill(ellipsePath(mx - m * 0.03, my - m * 0.012, m * 0.035, m * 0.03), with: .color(Color(hex: 0xb8b2a8)))
            g.fill(ellipsePath(mx - m * 0.02, my - m * 0.045, m * 0.022, m * 0.022), with: .color(Color(hex: 0xe9b3a6)))
            g.fill(ellipsePath(mx - m * 0.045, my - m * 0.018, m * 0.007, m * 0.007), with: .color(.ink))
            g.fill(ellipsePath(mx - m * 0.066, my - m * 0.006, m * 0.008, m * 0.008), with: .color(Color(hex: 0xe9867a)))
        }
        g.fill(shapeOf([(hx - m * 0.05, h), (hx - m * 0.05, h - m * 0.04), (hx, h - m * 0.085), (hx + m * 0.05, h - m * 0.04), (hx + m * 0.05, h)]), with: .color(Color(hex: 0x3a2a1a)))
        // 걸상(밤에 요리사가 조는 자리)
        let cx = w * 0.64
        g.fill(box(cx - m * 0.07, h - m * 0.1, m * 0.14, 5, 2), with: .color(.beech))
        for sgn in [-1.0, 1.0] { g.fill(box(cx + sgn * m * 0.05 - 2, h - m * 0.1, 4, m * 0.1), with: .color(Color(hex: 0xb58a58))) }
    }

    /// 식탁·조리대·화덕 윗면 높이(m의 배수). 어느 방이든 같다.
    private let tableH = 0.3

    private func dining(_ g: GraphicsContext, _ w: Double, _ h: Double, _ m: Double, _ front: Bool) {
        let ty = h - m * tableH
        if !front {
            for s in spots[5] {   // 의자: 등받이와 다리가 바닥까지
                g.fill(box(w * s.fx - m * 0.09, h - m * 0.5, m * 0.18, m * 0.34, m * 0.05), with: .color(Color(hex: 0x8a5c36)))
                for sgn in [-1.0, 1.0] { g.fill(box(w * s.fx + sgn * m * 0.07 - 2.5, h - m * 0.2, 5, m * 0.2), with: .color(Color(hex: 0x8a5c36))) }
            }
            return
        }
        g.fill(box(w * 0.12 + 4, ty, 7, m * tableH), with: .color(Color(hex: 0xb58a58)))
        g.fill(box(w * 0.88 - 11, ty, 7, m * tableH), with: .color(Color(hex: 0xb58a58)))
        g.fill(box(w * 0.1, ty - 4, w * 0.8, 9, 4), with: .color(.beech))
        // 식탁보
        g.fill(box(w * 0.14, ty - 4, w * 0.72, m * 0.09, 3), with: .color(Color(hex: 0xfbf6ea)))
        let n = max(6, Int(w * 0.72 / 14))
        for i in 0..<n { g.fill(ellipsePath(w * 0.14 + w * 0.72 * (Double(i) + 0.5) / Double(n), ty - 4 + m * 0.09, w * 0.36 / Double(n), 4), with: .color(Color(hex: 0xfbf6ea))) }
        for (i, s) in spots[5].enumerated() {
            let x = w * s.fx, hopY = clink[i] < 0.3 ? -sin(clink[i] / 0.3 * .pi) * m * 0.05 : 0, py = ty - 6 + hopY
            g.fill(ellipsePath(x, py, m * 0.075, m * 0.02), with: .color(.white))
            g.stroke(ellipsePath(x, py, m * 0.075, m * 0.02), with: .color(Color(hex: 0xcfc6b4)), lineWidth: 1)
            switch plates[i] {
            case 1:   // 수프
                g.fill(box(x - m * 0.05, py - m * 0.045, m * 0.1, m * 0.045, m * 0.02), with: .color(.sky))
                g.fill(ellipsePath(x, py - m * 0.045, m * 0.05, m * 0.012), with: .color(Color(hex: 0xe89a4a)))
            case 2:   // 빵
                g.fill(ellipsePath(x, py - m * 0.03, m * 0.055, m * 0.035), with: .color(Color(hex: 0xd9a05a)))
            case 3:   // 사과
                g.fill(ellipsePath(x, py - m * 0.035, m * 0.035, m * 0.037), with: .color(.coral))
                g.fill(ellipsePath(x + m * 0.02, py - m * 0.075, m * 0.02, m * 0.01, -0.5), with: .color(.sage))
            default: break
            }
            g.fill(box(x + m * 0.1, py - m * 0.05, m * 0.035, m * 0.05, 2), with: .color(.mustard))   // 잔
        }
    }

    // MARK: 인형

    private func drawDoll(_ ctx: GraphicsContext, _ d: Doll) {
        let h = height(d.kind), settled = !d.moving && !d.falling && d.held == nil
        if d.kind == 4 { drawCat(ctx, d, h); return }
        let pose = settled ? d.goal.pose : Pose.stand
        let shut = settled && (pose == .sleep || pose == .nap) && d.awake <= 0
        if settled, pose == .sleep || pose == .bathe {
            // 이불(욕조) 밖으로 머리만 보인다
            let hp = headPoint(d)
            var g = ctx
            g.translateBy(x: hp.x, y: hp.y - (d.hop < 0.4 ? sin(d.hop / 0.4 * .pi) * h * 0.14 : 0))
            if pose == .sleep { g.rotate(by: .radians(shut ? 0.22 : 0)) }
            head(g, d.kind, r: h * 0.21, shut: shut, look: 0, hat: pose == .sleep)
            if pose == .bathe {
                for (dx, dy, rr) in [(-0.5, -0.9, 0.4), (0.1, -1.15, 0.5), (0.6, -0.85, 0.36)] {
                    g.fill(ellipsePath(h * 0.21 * dx, h * 0.21 * dy, h * 0.21 * rr, h * 0.21 * rr), with: .color(.white.opacity(0.95)))
                }
            }
            return
        }
        var lift = settled && pose == .throne ? m * 0.12 : (settled && pose == .read ? m * 0.07 : 0)
        if settled, pose == .eat { lift = max(0, m * tableH - h * 0.22) }
        var ctx = ctx
        if settled, pose == .eat {   // 식탁 윗면 아래로는 보이지 않는다(의자에 앉은 몸이 식탁 밑으로 비치지 않게)
            ctx.clip(to: Path(CGRect(x: d.x - m, y: d.y - m * 2, width: m * 2, height: m * (2 - tableH) + 2)))
        }
        drawFigure(ctx, kind: d.kind, x: d.x, feet: d.y - lift, h: h, pose: pose, moving: d.moving, face: d.face, hop: d.hop, shut: shut, held: d.held != nil, t: T + Double(d.kind) * 1.7)
    }

    /// 나무 인형 하나(발끝 기준). kind 5는 보초.
    private func drawFigure(_ ctx: GraphicsContext, kind: Int, x: Double, feet: Double, h: Double, pose: Pose, moving: Bool, face: Double, hop: Double, shut: Bool, held: Bool, t: Double) {
        ctx.volume(CGRect(x: x - h * 0.6, y: feet - h * 1.3, width: h * 1.2, height: h * 1.4), light: 0.7) { l in
            drawFigureFlat(l, kind: kind, x: x, feet: feet, h: h, pose: pose, moving: moving, face: face, hop: hop, shut: shut, held: held, t: t)
        }
    }
    private func drawFigureFlat(_ ctx: GraphicsContext, kind: Int, x: Double, feet: Double, h: Double, pose: Pose, moving: Bool, face: Double, hop: Double, shut: Bool, held: Bool, t: Double) {
        var g = ctx
        let jump = hop < 0.4 ? sin(hop / 0.4 * .pi) * h * 0.22 : 0
        let bob = moving ? abs(sin(t * 10)) * h * 0.04 : sin(t * 2) * h * 0.008
        g.translateBy(x: x, y: feet - jump - bob)
        if moving { g.rotate(by: .radians(face * 0.07 + sin(t * 10) * 0.04)) }
        if held { g.rotate(by: .radians(sin(t * 6) * 0.12)) }
        let robe = kind == 5 ? Color(hex: 0x6f8fb8) : Color(hex: robes[kind]), skin = Color(hex: 0xf0d9b5)
        let bwid = h * 0.25, twid = h * 0.14, ty = -h * 0.56
        var body = Path()
        body.move(to: CGPoint(x: -bwid, y: 0)); body.addLine(to: CGPoint(x: -twid, y: ty + h * 0.06))
        body.addQuadCurve(to: CGPoint(x: twid, y: ty + h * 0.06), control: CGPoint(x: 0, y: ty - h * 0.06))
        body.addLine(to: CGPoint(x: bwid, y: 0)); body.closeSubpath()
        if held { g.fill(ellipsePath(0, h * 0.12, bwid * 0.9, h * 0.05), with: .color(.black.opacity(0.12))) }
        g.fill(body, with: .color(robe))
        var trim = g
        trim.clip(to: body)
        switch kind {
        case 0: trim.fill(box(-bwid, -h * 0.07, bwid * 2, h * 0.07), with: .color(Color(hex: 0xfbf6ea))); trim.fill(box(-h * 0.03, ty, h * 0.06, h * 0.56), with: .color(.mustard))
        case 1: trim.fill(box(-bwid, -h * 0.06, bwid * 2, h * 0.06), with: .color(.mustard))
        case 2: for yy in [-0.14, -0.3] { trim.fill(box(-bwid, h * yy, bwid * 2, h * 0.05), with: .color(.white.opacity(0.4))) }
        case 3: trim.fill(box(-h * 0.11, -h * 0.4, h * 0.22, h * 0.4, h * 0.04), with: .color(.sage))
        default: trim.fill(box(-bwid, -h * 0.3, bwid * 2, h * 0.05), with: .color(.mustard))
        }
        // 손
        let hy = ty + h * 0.2
        var hands: [(Double, Double)] = [(-twid - h * 0.08, hy), (twid + h * 0.08, hy)]
        switch pose {
        case .stir:
            let hx = -twid - h * 0.2 + cos(t * 5) * h * 0.05, yy = ty + h * 0.14 + sin(t * 5) * h * 0.02
            hands[0] = (hx, yy)
            g.stroke(seg(hx, yy, hx - h * 0.2, yy + h * 0.16), with: .color(Color(hex: 0xb58a58)), style: StrokeStyle(lineWidth: h * 0.035, lineCap: .round))
        case .eat:
            let up = abs(sin(t * 2.6)) * h * 0.13
            hands[1] = (twid + h * 0.07, ty + h * 0.2 - up)
            g.stroke(seg(hands[1].0, hands[1].1, hands[1].0 - h * 0.05, hands[1].1 - h * 0.1), with: .color(Color(hex: 0xcfcac0)), style: StrokeStyle(lineWidth: h * 0.03, lineCap: .round))
        case .read:
            g.fill(box(-h * 0.17, ty + h * 0.14, h * 0.34, h * 0.2, 3), with: .color(.coral))
            g.fill(box(-h * 0.15, ty + h * 0.155, h * 0.3, h * 0.15, 2), with: .color(Color(hex: 0xfbf6ea)))
            g.stroke(seg(0, ty + h * 0.15, 0, ty + h * 0.32), with: .color(.coral), lineWidth: 1.5)
            hands = [(-h * 0.19, ty + h * 0.26), (h * 0.19, ty + h * 0.26)]
        case .play:
            let by = -h * 0.12 - abs(sin(t * 4)) * h * 0.5
            g.fill(ellipsePath(h * 0.42, by, h * 0.11, h * 0.11), with: .color(.coral))
            g.fill(ellipsePath(h * 0.39, by - h * 0.04, h * 0.035, h * 0.025), with: .color(.white.opacity(0.5)))
            hands[1] = (twid + h * 0.12, ty + h * 0.12)
        default: break
        }
        if held { hands = [(-twid - h * 0.12, ty - h * 0.02), (twid + h * 0.12, ty - h * 0.02)] }
        else if hop < 0.7 { hands[1] = (twid + h * 0.14, ty - h * 0.04 + sin(t * 16) * h * 0.03) }   // 손 흔들기
        if kind == 5 {   // 창
            let sx = twid + h * 0.12
            g.stroke(seg(sx, h * 0.1, sx, -h * 1.12), with: .color(.walnut), style: StrokeStyle(lineWidth: h * 0.04, lineCap: .round))
            g.fill(shapeOf([(sx - h * 0.06, -h * 1.1), (sx, -h * 1.3), (sx + h * 0.06, -h * 1.1)]), with: .color(Color(hex: 0xcfcac0)))
            hands[1] = (sx, ty + h * 0.16)
        }
        for p in hands { g.fill(ellipsePath(p.0, p.1, h * 0.06, h * 0.06), with: .color(skin)) }
        var hg = g
        hg.translateBy(x: 0, y: -h * 0.74)
        head(hg, kind, r: h * 0.21, shut: shut, look: pose == .read ? 1 : 0, hat: true)
    }

    private func head(_ g: GraphicsContext, _ kind: Int, r: Double, shut: Bool, look: Double, hat: Bool) {
        let skin = Color(hex: 0xf0d9b5)
        if kind == 1 {   // 왕비의 머리
            g.fill(ellipsePath(0, r * 0.1, r * 1.16, r * 1.2), with: .color(Color(hex: 0x8a5c36)))
            g.fill(ellipsePath(0, -r * 1.05, r * 0.42, r * 0.36), with: .color(Color(hex: 0x8a5c36)))
        }
        g.fill(ellipsePath(0, 0, r, r), with: .color(skin))
        if kind == 2 {
            var cap = g
            cap.clip(to: ellipsePath(0, 0, r, r))
            cap.fill(ellipsePath(0, -r * 0.75, r * 1.1, r * 0.6), with: .color(Color(hex: 0x6e4a2e)))
            g.fill(ellipsePath(r * 0.1, -r * 1.02, r * 0.16, r * 0.2, 0.4), with: .color(Color(hex: 0x6e4a2e)))
        }
        if hat {
            switch kind {
            case 0, 1:
                let k = kind == 0 ? 1.0 : 0.62, by = kind == 0 ? -r * 0.72 : -r * 1.28
                g.fill(shapeOf([(-r * 0.72 * k, by), (-r * 0.72 * k, by - r * 0.7 * k), (-r * 0.36 * k, by - r * 0.32 * k), (0, by - r * 0.8 * k),
                                (r * 0.36 * k, by - r * 0.32 * k), (r * 0.72 * k, by - r * 0.7 * k), (r * 0.72 * k, by)]), with: .color(.mustard))
                g.fill(ellipsePath(0, by - r * 0.18 * k, r * 0.11 * k, r * 0.11 * k), with: .color(kind == 0 ? .coral : .sky))
            case 3:
                g.fill(box(-r * 0.62, -r * 1.42, r * 1.24, r * 0.75, r * 0.12), with: .color(Color(hex: 0xfbf6ea)))
                g.fill(ellipsePath(0, -r * 1.48, r * 0.82, r * 0.42), with: .color(Color(hex: 0xfbf6ea)))
                g.fill(box(-r * 0.66, -r * 0.82, r * 1.32, r * 0.16, r * 0.06), with: .color(Color(hex: 0xe6dcc8)))
            case 5:
                var helm = g
                helm.clip(to: box(-r * 1.2, -r * 1.4, r * 2.4, r * 1.25))
                helm.fill(ellipsePath(0, -r * 0.1, r * 1.1, r * 1.12), with: .color(Color(hex: 0x9aa3ab)))
                g.fill(box(-r * 1.15, -r * 0.3, r * 2.3, r * 0.2, r * 0.08), with: .color(Color(hex: 0x7d868e)))
                g.fill(ellipsePath(0, -r * 1.35, r * 0.16, r * 0.34), with: .color(.coral))
            default: break
            }
        }
        let ey = r * 0.05 + look * r * 0.12
        for sgn in [-1.0, 1.0] {
            g.fill(ellipsePath(sgn * r * 0.62, ey + r * 0.32, r * 0.18, r * 0.12), with: .color(Color(hex: 0xd0694f, opacity: 0.4)))
            if shut {
                var e = Path(); e.addArc(center: CGPoint(x: sgn * r * 0.38, y: ey - r * 0.04), radius: r * 0.12, startAngle: .radians(0.2), endAngle: .radians(.pi - 0.2), clockwise: false)
                g.stroke(e, with: .color(.ink), style: StrokeStyle(lineWidth: max(1, r * 0.09), lineCap: .round))
            } else {
                g.fill(ellipsePath(sgn * r * 0.38, ey, r * 0.11, r * 0.14), with: .color(.ink))
            }
        }
        var smile = Path()
        smile.addArc(center: CGPoint(x: 0, y: ey + r * 0.22), radius: r * 0.24, startAngle: .radians(0.5), endAngle: .radians(.pi - 0.5), clockwise: false)
        g.stroke(smile, with: .color(.ink), style: StrokeStyle(lineWidth: max(1, r * 0.08), lineCap: .round))
    }

    private func drawCat(_ ctx: GraphicsContext, _ d: Doll, _ c: Double) {
        let fur = Color(hex: 0xe8a76f), settled = !d.moving && !d.falling && d.held == nil
        let asleep = settled && d.goal.pose == .sleep && d.awake <= 0
        var g = ctx
        let jump = d.hop < 0.4 ? sin(d.hop / 0.4 * .pi) * c * 1.2 : 0
        g.translateBy(x: d.x, y: d.y - jump)
        if asleep {
            g.fill(ellipsePath(0, -c * 0.42, c * 1.05, c * 0.44), with: .color(fur))
            g.fill(ellipsePath(-c * 0.62, -c * 0.4, c * 0.42, c * 0.36), with: .color(fur))
            for sgn in [-1.0, 1.0] {
                g.fill(shapeOf([(-c * 0.62 + sgn * c * 0.34, -c * 0.6), (-c * 0.62 + sgn * c * 0.3, -c * 0.95), (-c * 0.62 + sgn * c * 0.08, -c * 0.72)]), with: .color(fur))
                var e = Path(); e.addArc(center: CGPoint(x: -c * 0.62 + sgn * c * 0.16, y: -c * 0.42), radius: c * 0.07, startAngle: .radians(0.2), endAngle: .radians(.pi - 0.2), clockwise: false)
                g.stroke(e, with: .color(.ink), style: StrokeStyle(lineWidth: 1.2, lineCap: .round))
            }
            var tail = Path(); tail.move(to: CGPoint(x: c * 0.9, y: -c * 0.3)); tail.addQuadCurve(to: CGPoint(x: 0, y: -c * 0.04), control: CGPoint(x: c * 0.9, y: c * 0.1))
            g.stroke(tail, with: .color(Color(hex: 0xc9864c)), style: StrokeStyle(lineWidth: c * 0.2, lineCap: .round))
            return
        }
        g.scaleBy(x: d.face, y: 1)
        if d.held != nil { g.rotate(by: .radians(sin(T * 6) * 0.15)) }
        let step = d.moving ? sin(T * 14) * c * 0.12 : 0
        for (lx, ph) in [(-0.55, 1.0), (-0.3, -1.0), (0.3, 1.0), (0.55, -1.0)] {
            g.stroke(seg(c * lx, -c * 0.3, c * lx + step * ph, 0), with: .color(Color(hex: 0xc9864c)), style: StrokeStyle(lineWidth: c * 0.16, lineCap: .round))
        }
        var tail = Path()
        tail.move(to: CGPoint(x: -c * 0.85, y: -c * 0.6))
        tail.addQuadCurve(to: CGPoint(x: -c * 1.25 + sin(T * 2.4) * c * 0.2, y: -c * 1.45), control: CGPoint(x: -c * 1.5, y: -c * 0.9))
        g.stroke(tail, with: .color(Color(hex: 0xc9864c)), style: StrokeStyle(lineWidth: c * 0.18, lineCap: .round))
        g.fill(ellipsePath(0, -c * 0.62, c * 0.95, c * 0.46), with: .color(fur))
        g.fill(ellipsePath(c * 0.78, -c * 1.05, c * 0.46, c * 0.42), with: .color(fur))
        for sgn in [-1.0, 1.0] {
            g.fill(shapeOf([(c * 0.78 + sgn * c * 0.4, -c * 1.25), (c * 0.78 + sgn * c * 0.36, -c * 1.7), (c * 0.78 + sgn * c * 0.08, -c * 1.4)]), with: .color(fur))
            g.fill(ellipsePath(c * 0.78 + sgn * c * 0.17, -c * 1.08, c * 0.055, c * 0.075), with: .color(.ink))
        }
        g.fill(ellipsePath(c * 0.78, -c * 0.93, c * 0.05, c * 0.035), with: .color(Color(hex: 0xe9867a)))
    }

    private func drawBits(_ ctx: GraphicsContext) {
        for b in bits {
            let k = b.t / b.life, o = clamp(1 - k, 0, 1)
            switch b.kind {
            case 0:
                ctx.fill(ellipsePath(b.x, b.y, b.size * (1 + k * 1.6), b.size * (1 + k * 1.6)), with: .color(.white.opacity(0.55 * o)))
            case 1:
                ctx.stroke(ellipsePath(b.x, b.y, b.size, b.size), with: .color(.white.opacity(0.9 * min(1, o * 3))), lineWidth: 1.5)
                ctx.fill(ellipsePath(b.x - b.size * 0.3, b.y - b.size * 0.3, b.size * 0.25, b.size * 0.25), with: .color(.white.opacity(0.8 * min(1, o * 3))))
            case 2:
                ctx.fill(ellipsePath(b.x, b.y, b.size, b.size * 1.8), with: .color(Color(hex: 0x5fa8dc, opacity: 0.9)))
            case 3:
                var g = ctx
                g.translateBy(x: b.x, y: b.y); g.opacity = o
                g.fill(ellipsePath(0, 0, b.size, b.size * 0.8, -0.4), with: .color(.ink))
                g.stroke(seg(b.size * 0.85, 0, b.size * 0.85, -b.size * 3), with: .color(.ink), style: StrokeStyle(lineWidth: b.size * 0.4, lineCap: .round))
                g.stroke(seg(b.size * 0.85, -b.size * 3, b.size * 2, -b.size * 2.2), with: .color(.ink), style: StrokeStyle(lineWidth: b.size * 0.4, lineCap: .round))
            case 4:
                let s = b.size * (0.7 + k * 0.6)
                var z = Path()
                z.move(to: CGPoint(x: b.x - s, y: b.y - s)); z.addLine(to: CGPoint(x: b.x + s, y: b.y - s))
                z.addLine(to: CGPoint(x: b.x - s, y: b.y + s)); z.addLine(to: CGPoint(x: b.x + s, y: b.y + s))
                ctx.stroke(z, with: .color(Color(hex: 0xfbf6ea, opacity: o)), style: StrokeStyle(lineWidth: max(1.5, s * 0.35), lineCap: .round, lineJoin: .round))
            default:
                var star = Path()
                for i in 0..<8 {
                    let a = Double(i) * .pi / 4 + b.t * 3, rr = b.size * (i % 2 == 0 ? 1 : 0.4)
                    let pt = CGPoint(x: b.x + cos(a) * rr, y: b.y + sin(a) * rr)
                    if i == 0 { star.move(to: pt) } else { star.addLine(to: pt) }
                }
                star.closeSubpath()
                ctx.fill(star, with: .color(Color(hex: 0xdba63f, opacity: o)))
            }
        }
    }

    // MARK: 손가락

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        let x = Double(p.x), y = Double(p.y), now = CACurrentMediaTime()
        switch phase {
        case .began:
            // 인형 집기(작은 것·앞에 있는 것 먼저)
            var hit: Int?
            for i in dolls.indices.reversed() where dolls[i].held == nil {
                let hp = headPoint(dolls[i]), h = height(dolls[i].kind)
                let rx = max(h * 0.4, 24), ry = dolls[i].kind == 4 ? max(h * 0.9, 24) : max(h * 0.62, 26)
                if abs(x - hp.x) < rx, abs(y - (dolls[i].kind == 4 ? dolls[i].y - h * 0.6 : dolls[i].y - h * 0.5)) < ry || abs(y - hp.y) < 24 { hit = i; break }
            }
            if let i = hit {
                dolls[i].held = id; dolls[i].grabDX = dolls[i].x - x; dolls[i].grabDY = dolls[i].y - y
                dolls[i].dragged = 0; dolls[i].heldAt = now; dolls[i].moving = false; dolls[i].falling = false
                Haptic.buzz(4)
                return
            }
            let s = sun
            if hypot(x - s.x, y - s.y) < s.r * 1.8 { advance(); return }
            let b = bellAt
            if hypot(x - b.x, y - b.y) < towerW * 0.5 {
                bell = 0; S.bell(659.25, 0.9); Haptic.buzz(10)
                emit(3, b.x, b.y - 10, vx: 14, vy: -40, life: 1.2, size: 4)
                return
            }
            if y < top + 4 {
                if abs(x - (bx + bw * guardX)) < 34, y > top - m * 0.5 {   // 보초가 경례
                    salute = 0; S.tick(2); S.wood(392, 0.5); Haptic.buzz(6)
                } else if y < top - towerH * 0.7, x < bx + towerW || x > bx + bw - towerW {
                    flagKick = 1; S.squish(0.5); Haptic.buzz(4)
                }
                return
            }
            tapRoom(roomAt(x, y), x, y)
        case .moved:
            guard let i = dolls.firstIndex(where: { $0.held == id }) else { return }
            let nx = x + dolls[i].grabDX, ny = y + dolls[i].grabDY
            dolls[i].dragged += hypot(nx - dolls[i].x, ny - dolls[i].y)
            if dolls[i].dragged > 8 { dolls[i].x = nx; dolls[i].y = ny }
        case .ended:
            guard let i = dolls.firstIndex(where: { $0.held == id }) else { return }
            dolls[i].held = nil
            let kind = dolls[i].kind
            if dolls[i].dragged <= 8, now - dolls[i].heldAt < 0.5 {
                // 톡: 폴짝 뛰며 대답한다. 자던 인형은 잠깐 깬다.
                dolls[i].hop = 0; dolls[i].awake = 3
                if kind == 4 { S.mew() } else { S.boing(voices[kind], 0.6) }
                Haptic.buzz(6)
                return
            }
            auto = 0
            let room = roomAt(dolls[i].x, dolls[i].y - height(kind) * 0.4), r = rect(room)
            let fx = clamp((dolls[i].x - Double(r.minX)) / Double(r.width), 0.08, 0.92)
            var goal = Goal(room: room, fx: fx, pose: .stand, spot: nil)
            if kind != 4 {
                // 가까운 빈자리(왕좌·침대·욕조·식탁…)가 있으면 거기 앉힌다
                let taken = Set(dolls.indices.filter { $0 != i && dolls[$0].goal.room == room }.compactMap { dolls[$0].goal.spot })
                let free = spots[room].indices.filter { !taken.contains($0) && abs(spots[room][$0].fx - fx) < 0.2 }
                if let s = free.min(by: { abs(spots[room][$0].fx - fx) < abs(spots[room][$1].fx - fx) }) {
                    goal = Goal(room: room, fx: spots[room][s].fx, pose: spots[room][s].pose, spot: s)
                }
            }
            dolls[i].goal = goal
            dolls[i].x = Double(r.minX) + fx * Double(r.width)
            dolls[i].y = min(dolls[i].y, Double(r.maxY))
            dolls[i].vy = 0; dolls[i].falling = true; dolls[i].moving = true
        }
    }

    private func tapRoom(_ room: Int, _ x: Double, _ y: Double) {
        let r = rect(room), w = Double(r.width), h = Double(r.height), m = self.m
        let lx = x - Double(r.minX), ly = y - Double(r.minY), up = h - ly
        guard lx >= -4, lx <= w + 4, ly >= -4, ly <= h + slab else { return }
        // 등
        if abs(lx - lampX[room] * w) < max(m * 0.14, 24), ly < h * 0.1 + m * 0.2 {
            lit[room].toggle(); S.click(lit[room]); Haptic.buzz(6)
            if lit[room] { S.glass(PENTA[room + 2], 0.4) }
            return
        }
        func sparkle(_ n: Int = 4) { for _ in 0..<n { emit(5, x + Double.random(in: -14...14), y + Double.random(in: -14...14), vy: -20, life: 0.6, size: 5) } }
        switch room {
        case 0:
            if hypot(lx - w * 0.88, up - m * 0.44) < max(m * 0.2, 30) {
                toot = 0; Haptic.buzz(8)
                for (k, f) in [392.0, 523.25, 659.25, 783.99].enumerated() {
                    DispatchQueue.main.asyncAfter(deadline: .now() + Double(k) * 0.11) { S.pluck(f, 0.7) }
                }
                for k in 0..<3 { emit(3, x - 10, y - 10, vx: -30 + Double(k) * 14, vy: -50 - Double(k) * 12, life: 1.1, size: 4) }
            } else if abs(lx - w * 0.5) < m * 0.2, up > m * 0.5, up < m * 0.8 {
                sparkle(6); S.glass(1318.5, 0.5); Haptic.buzz(4)
            }
        case 1:
            let s = shelf(w, h, m)
            if lx >= s.x0, lx <= s.x1, ly >= s.top {
                let k = clamp(Int((lx - s.x0) / s.bw), 0, 4), row = ly < s.top + s.rowH ? 0 : 1, i = row * 5 + k
                books[i] = 0; S.wood(PENTA[(1 - row) * 5 + k], 0.8); Haptic.buzz(5)
            } else if hypot(lx - w * 0.61, up - m * 0.22) < max(m * 0.14, 26) {
                globeV = 7; S.tick(4); Haptic.buzz(4)
            }
        case 2:
            if hypot(lx - windowX[2] * w, ly - h * 0.3) < max(m * 0.16, 26) {
                curtains.toggle(); S.squish(0.5); Haptic.buzz(4)
            } else if up < m * 0.3 { S.squish(0.4) }   // 폭신한 이불
        case 3:
            let tx = w * 0.4, tw = m * 0.3
            if hypot(lx - (tx + tw * 0.56), up - m * 0.36) < max(m * 0.1, 22) {
                duck = 0; S.boing(880, 0.45); Haptic.buzz(5)
            } else if lx < tx - tw * 0.3, up > m * 0.55 || lx < tx - tw - m * 0.01 {
                shower.toggle(); S.click(shower); Haptic.buzz(6)
            } else if abs(lx - tx) < tw * 1.1, up < m * 0.5 {
                for _ in 0..<5 { bubble(x + Double.random(in: -16...16), y) }
                S.drop(PENTA[Int.random(in: 4...8)] * 2, 0.3); Haptic.buzz(4)
            }
        case 4:
            let sx = w * 0.26, sw = m * 0.36, sh = m * 0.3
            if mouse >= 0, lx > w - m * 0.3, up < m * 0.2 {   // 생쥐: 찍! 하고 숨는다
                mouse = 3.1; S.animal(0); Haptic.buzz(4)
                emit(5, x, y - 8, vy: -30, life: 0.6, size: 5)
            } else if abs(lx - sx) < sw * 0.6, up > sh - 4, up < sh + m * 0.26 {
                pot = 0; S.knock(.iron, 0.3); S.drop(700, 0.3); Haptic.buzz(6)
            } else if abs(lx - sx) < sw * 0.6, up <= sh - 4 {
                oven.toggle(); S.click(oven); Haptic.buzz(8)
                if oven { S.pop() }
            } else if ly < h * 0.2 + m * 0.26, lx > w * 0.58 {
                let i = clamp(Int(((lx / w - 0.67) / 0.12).rounded()), 0, 2)
                pans[i] = 0; S.knock(.iron, 0.6 - Double(i) * 0.12); S.glass(PENTA[2 + i * 2], 0.3); Haptic.buzz(7)
            }
        default:
            if up > m * 0.2, up < m * 0.42, let i = spots[5].indices.min(by: { abs(spots[5][$0].fx * w - lx) < abs(spots[5][$1].fx * w - lx) }), abs(spots[5][i].fx * w - lx) < m * 0.16 {
                plates[i] = (plates[i] + 1) % 4; clink[i] = 0
                S.glass(PENTA[5 + i], 0.5); Haptic.buzz(4)
            }
        }
    }
}

struct CastleToy: View {
    let model: CastleModel
    var body: some View {
        ToyCanvas(model: model)
            .background(Color(hex: 0xbcdde6))
            .accessibilityElement()
            .accessibilityLabel("성. 해를 눌러 아침, 낮, 저녁, 밤을 바꾸고 식구들이 사는 모습을 들여다보세요.")
    }
}
