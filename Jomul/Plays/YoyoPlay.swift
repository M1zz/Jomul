import SwiftUI

/// 요요: 화면 위쪽 고리(손)에 줄로 매달린 요요. 화면 어디든 손가락을 대고 움직이면 고리가 그만큼 따라 움직인다.
/// 손을 아래로 탁 내리면 요요가 줄을 풀며 내려가 줄 끝에서 빙글빙글 돌고(잠자기), 위로 채 올리면 줄을 감으며 올라와 고리에 탁 붙는다.
/// 박자가 맞을수록 줄이 길어지고 빨라지며 빛나고, 붙을 때 소리가 한 음씩 올라간다. 늦으면 힘없이 돌 뿐이고 살짝 들면 천천히 올라온다.
/// 옆으로 흔들면 진자처럼 흔들리고 크게 휘두르면 한 바퀴 돈다. 잠자는 요요를 톡 치면 반짝이. 여덟 번 오르내리면 환호하고 무늬가 바뀐다.
final class YoyoPlay: ToyModel {
    private enum Mode { case held, down, sleep, up }
    private static let skins: [(QaPaint, QaPaint)] = [(.coral, .mustard), (.sky, .coral), (.sage, .plum), (.plum, .mustard)]
    private static let G = 3000.0

    private var clock = Clock(), sparks = Sparks()
    private var W = 0.0, H = 0.0
    private var gx = 0.0, gy = 0.0, hx = 0.0, hy = 0.0          // 손가락이 옮긴 고리 자리, 흔들림까지 더한 고리 자리
    private var px = 0.0, py = 0.0, vx = 0.0, vy = 0.0          // 요요
    private var L = 0.0, lv = 0.0, reach = 0.0                  // 풀린 줄 길이와 풀리는 빠르기, 이번에 풀릴 길이
    private var spin = 0.0, ang = 0.0, span = 0.0, slack = 0.0
    private var mode = Mode.held, modeT = 0.0, deadT = 0.0
    private var combo = 0, trips = 0, look = 0, good = true, live = true
    private var stretch = N2.Spring(), dip = N2.Spring(), squash = N2.Spring()
    private var ctl: Int?, last = CGPoint.zero, ax = 0.0, ay = 0.0, fx = 0.0, fy = 0.0     // 손가락: 이번 프레임에 움직인 만큼과 빠르기
    private var wantUp = 0.0, lastA = 0.0, phi = 0.0, looping = 0.0, loopT = 0.0
    private var idle = 0.0, nudge = 0.0, hum = 0.0, winT = 9.0, kicked = false
    private var amp = 0.0, trim = 0.0, ox = 0.0, oy = 0.0, over = 0.0      // 흔들린 폭, 화면에 맞추려 잠깐 감은 줄, 한 바퀴 돌 때 고리가 비켜 주는 만큼, 범위 끝에서 더 끌려간 만큼
    private var rolls = Rolls()   // 화면이 돌면 고리에 매달린 요요가 줄째 굴러서 제자리를 찾는다

    private var wide: Bool { W > H * 1.15 }
    private var u: Double { N2.unit(W, H) }
    private var small: Bool { wide && !N2.pad(W, H) }           // 가로 전화: 손이 움직일 높이를 벌려고 요요와 줄을 조금 줄인다
    private var R: Double { clamp(u * (small ? 0.11 : wide ? 0.13 : 0.15), 40, 78) }
    private var rr: Double { clamp(u * 0.055, 20, 30) }
    private var gap: Double { rr + R * 1.02 }                   // 고리에 붙었을 때 고리와 요요 사이
    private var axle: Double { R * 0.22 }
    private var home: (x: Double, y: Double) { (W / 2, H * (wide ? 0.13 : 0.15)) }
    private var full: Double { min(H * (small ? 0.36 : wide ? 0.42 : 0.46), 620) }
    private var maxY: Double { max(home.y + 24, H - full - gap - R * 1.15) }
    private var minY: Double { H * 0.05 + rr }
    private var mult: Double { 1 + Double(min(combo, 6)) * 0.1 }

    private func reset() {
        gx = home.x; gy = home.y; hx = gx; hy = gy; px = hx; py = hy + gap; vx = 0; vy = 0
        mode = .held; modeT = 0; L = 0; lv = 0; spin = 0; ctl = nil; looping = 0; amp = 0; trim = 0; ox = 0; oy = 0; over = 0
        if N2.demo == 5 { look = 2 } else if N2.demo >= 6, N2.demo <= 8 { look = 3 }      // (확인용) 소용돌이·얼굴 무늬
        if N2.demo == 2 { trips = 6; combo = 5 }                // (확인용) 곧 여덟 번을 채운다
    }

    // MARK: 움직임

    func tick(_ date: Date, _ size: CGSize) {
        if W != size.width || H != size.height { W = size.width; H = size.height; reset() }
        let dt = clock.step(date); sparks.tick(dt)
        rolls.track(size, dt, [CGPoint(x: hx, y: (hy + py) / 2)], r: R)
        guard dt > 0 else { return }
        if N2.demo > 0, N2.demo < 90 { auto(dt) }
        fx = fx * 0.55 + ax / dt * 0.45; fy = fy * 0.55 + ay / dt * 0.45; ax = 0; ay = 0
        if ctl == nil { gx += (home.x - gx) * min(1, dt * 5); gy += (home.y - gy) * min(1, dt * 5) }
        dip.step(dt, k: 260, d: 16); stretch.step(dt, k: 420, d: 14); squash.step(dt, k: 300, d: 12)
        // 한 바퀴 도는 동안에는 고리가 화면 안쪽으로 비켜 주고 줄을 짧게 감아 요요가 화면 밖으로 나가지 않게 한다
        let loopR = max(gap, min(W / 2 - R - 8, (H - R * 2 - 12) / 2))
        let on = looping != 0, k = min(1, dt * (on ? 12 : 4))
        ox += ((on ? clamp(gx, loopR + R + 8, W - loopR - R - 8) - gx : 0) - ox) * k
        oy += ((on ? clamp(gy, loopR + R + 6, H - loopR - R - 6) - gy : 0) - oy) * k
        over *= exp(-dt * 5)
        hx = gx + ox; hy = gy + dip.x + over + oy
        modeT += dt; wantUp -= dt; winT += dt
        idle = ctl == nil && mode == .held ? idle + dt : 0
        let vertical = abs(fy) > abs(fx) * 1.2
        if fy < -220, vertical, mode != .held { wantUp = 0.3 }

        switch mode {
        case .held:
            let e = idle > 3.5 ? ((idle - 3.5) / 3.0).truncatingRemainder(dividingBy: 1) : 1      // 가만히 두면 혼자 살짝 내려갔다 올라온다
            nudge = e < 0.4 ? sin(e / 0.4 * .pi) * R * 1.2 : 0
            px = hx; py = hy + gap + nudge; vx = 0; vy = 0; phi = 0; lastA = 0; slack = 0; span = gap + nudge; amp = 0; trim = 0
            let near = (ang / TAU).rounded() * TAU
            ang += (near - ang) * min(1, dt * 10)
            if ctl != nil, modeT > 0.1, fy > 260, vertical { toss(fy) }
            return
        case .down:
            lv += 950 * mult * dt; L += lv * dt; spin = lv / axle
            if L >= reach { land() } else if wantUp > 0, L > reach * 0.45 { rise() }
        case .sleep:
            if N2.demo == 4 { spin = max(spin, 40) }
            spin = max(1.4, spin - (spin * 0.5 + 6) * dt)
            if spin <= 7 { deadT += dt }
            let calm = abs(lastA) < 0.7 && hypot(vx, vy) < 700 && looping == 0
            if (wantUp > 0 && calm) || (spin <= 7 && fy < -60 && ctl != nil) || (ctl == nil && (modeT > 1.6 || deadT > 1.2)) { rise() }
        case .up:
            lv = min(lv + 260 * dt, -240); L += lv * dt; spin = -lv / axle
            if L <= 0 { grab(); return }
        }
        ang += spin * dt
        if spin > 7 { hum -= dt; if hum <= 0 { hum = 0.3; S.glass(PENTA[min(9, combo)] * 0.5, 0.05 + min(0.1, spin / 600)) } }      // 윙

        // 줄에 매인 요요: 풀리고 감길 때는 줄이 팽팽하고, 줄 끝에서 돌 때는 줄보다 멀리만 못 간다(가까우면 줄이 늘어진다)
        // 옆으로 흔들리는 폭이 커지면 화면 폭에 맞게 줄을 감았다가(바로) 잦아들면 다시 풀어 준다(천천히)
        let G = Self.G, raw = gap + L + (mode == .sleep ? max(-R * 0.3, stretch.x) : 0)
        vy += G * dt; vx *= exp(-dt * 0.5); vy *= exp(-dt * 0.5)
        var nx = px + vx * dt, ny = py + vy * dt
        if mode == .sleep { ny = max(ny, R) }
        if N2.demo == 8, mode == .sleep { nx = hx + raw * 0.2; ny = hy + raw * 0.4 }      // (확인용) 늘어진 줄
        amp = max(abs(atan2(nx - hx, ny - hy)), amp - 0.6 * dt)
        let room = max(gap, min(hx, W - hx) - R - 8), cap = on ? loopR : amp > 0.05 ? room / sin(min(amp, .pi / 2)) : raw
        let want = max(0, raw - max(gap, cap))
        trim = on ? trim + (want - trim) * min(1, dt * 12) : max(want, trim + (want - trim) * min(1, dt * 3))
        let D = max(min(raw, gap), raw - trim)
        span = D
        let dx = nx - hx, dy = ny - hy, dist = max(0.001, hypot(dx, dy))
        if mode != .sleep || looping != 0 || dist > D { nx = hx + dx / dist * D; ny = hy + dy / dist * D; slack = 0 } else { slack = D - dist }
        vx = (nx - px) / dt; vy = (ny - py) / dt; px = nx; py = ny
        // 흔들린 각도(0이 바로 아래). 한 바퀴를 넘기면 세계 일주
        let a = atan2(px - hx, py - hy)
        var da = a - lastA
        while da > .pi { da -= TAU }; while da < -.pi { da += TAU }
        lastA = a; phi += da
        if abs(a) < 0.25, abs(phi) < 2 { phi = a }
        let w = da / dt
        if mode == .sleep, looping == 0, slack == 0, abs(a) > 1.1, w * a > 0, abs(w) * D > 0.55 * sqrt(2 * G * D) { looping = a > 0 ? 1 : -1; loopT = 0; S.cymbal(0.07) }
        if looping != 0 {                                        // 크게 휘둘렀으면 끝까지 돌도록 받쳐 준다
            loopT += dt
            let need = 1.3 * sqrt(G * D), tx = cos(a) * looping, ty = -sin(a) * looping, vt = vx * tx + vy * ty
            if vt < need { vx += tx * (need - vt); vy += ty * (need - vt) }
            if mode != .sleep || loopT > 1.5 { looping = 0 }
        }
        if abs(phi) > TAU * 0.96 {
            phi -= (phi > 0 ? 1 : -1) * TAU; looping = 0; amp = abs(a); spin = min(80, spin + 14); deadT = 0
            S.glass(PENTA[6], 0.4); DispatchQueue.main.asyncAfter(deadline: .now() + 0.13) { S.glass(PENTA[9], 0.4) }
            Haptic.buzz(10); World.shared.add(2)
            for j in 0..<14 { let b = Double(j) / 14 * TAU; sparks.add(0, hx + sin(b) * D, hy + cos(b) * D, vx: sin(b) * 60, vy: cos(b) * 60 - 60, life: 0.9, c: [Color.mustard, .coral, .sky][j % 3]) }
        }
    }

    private func toss(_ speed: Double) {
        good = modeT < 1.0 || combo == 0
        if !good { combo = max(0, combo - 2) }
        reach = full * (0.6 + 0.4 * min(1, Double(combo) / 5))
        mode = .down; modeT = 0; deadT = 0; L = 0; lv = clamp(speed * 0.55, 320, 1000) * mult; kicked = false
        S.cymbal(0.05); S.tick(2); Haptic.buzz(4)
    }
    /// 줄 끝에 닿았다: 줄이 출렁 늘어났다 돌아오고 손이 살짝 끌려 내려간다
    private func land() {
        L = reach; mode = .sleep; modeT = 0; spin = lv / axle
        stretch.x = 0; stretch.v = lv * 0.3; dip.v += lv * 0.25; lv = 0
        S.pluck(PENTA[0], 0.45); Haptic.buzz(7)
    }
    private func rise() {
        live = spin > 7
        good = good && live && (mode == .down || modeT < 0.8)
        lv = live ? -clamp(spin * axle * 0.85 + abs(fy) * 0.3, 420, 1300) : -260
        mode = .up; modeT = 0; wantUp = 0; looping = 0
        S.tick(live ? 3 : 0); Haptic.buzz(4)
    }
    /// 고리에 탁 붙었다
    private func grab() {
        mode = .held; modeT = 0; L = 0; lv = 0; spin = 0; vx = 0; vy = 0
        squash.v = live ? 5 : 2; dip.v -= live ? 180 : 60
        px = hx; py = hy + gap
        guard live else { combo = 0; S.thock(); Haptic.buzz(4); return }
        trips += 1
        if good { combo = min(9, combo + 1) }
        let n = PENTA[min(9, combo)], skin = Self.skins[look]
        S.wood(n, 0.55); S.glass(n, 0.45); Haptic.buzz(9); World.shared.add(1.5)
        sparks.burst(px, py, n: 4 + combo, speed: 120 + Double(combo) * 14, colors: [skin.0.c, skin.1.c, .white])
        if trips >= 8 {                                          // 여덟 번: 환호하고 다른 무늬로
            Cheer.win(&sparks, px, py); sparks.hearts(px, py - R * 1.3)
            look = (look + 1) % 4; trips = 0; combo = 2; winT = 0; squash.v = 9
        }
    }
    private func drag(_ dx: Double, _ dy: Double) {
        let to = gy + dy, lim = small ? 40.0 : 28.0
        gx = clamp(gx + dx, R, W - R); gy = clamp(to, minY, maxY)
        over = lim * tanh((over + (to - gy) * 0.6) / lim)      // 범위 끝에서는 고무줄처럼 조금 더 끌려갔다 돌아온다
        ax += dx; ay += dy
    }
    /// (확인용) 1 박자 맞춰 혼자 오르내린다 · 2 곧 환호 · 3 세계 일주 · 4 줄 끝에서 계속 돈다 · 5 소용돌이 무늬 · 6 얼굴 무늬 · 7 힘없이 도는 얼굴 · 8 늘어진 줄
    private func auto(_ dt: Double) {
        if ctl == nil { ctl = -1 }
        guard ctl == -1 else { return }
        let stay = [4, 7, 8].contains(N2.demo) ? 999.0 : N2.demo == 3 ? 2.4 : 0.2
        let low = mode == .held ? modeT > 0.3 : mode == .down || (mode == .sleep && modeT < stay)
        drag(0, clamp((low ? min(maxY, home.y + 90) : max(minY, home.y - 10)) - gy, -1000 * dt, 1000 * dt))
        if N2.demo == 3, mode == .sleep, !kicked, modeT > 0.3 { kicked = true; vx = sqrt(2 * Self.G * span) }
    }

    // MARK: 그림

    /// 요요(앞에서 본 모습, 가운데가 원점): 색 테두리에 불 들어오는 단추 여덟, 안쪽 무늬는 ang만큼 돈다. fast면 무늬가 고리로 번진다.
    static func toy(_ g: GraphicsContext, R: Double, ang: Double, look: Int, lit: Int, fast: Double, T: Double, mood: Int = 0) {
        let (body, ink) = skins[look % 4], inner = ellipsePath(0, 0, R * 0.76, R * 0.76)
        Qa.lifted(g, 0.25) { l in
            Qa.ball(l, 0, 0, R, body)
            l.fill(inner, with: .color(QaPaint.cream.c))
            var d = l
            d.clip(to: inner); d.rotate(by: .radians(ang))
            let pen = Pen(g: d, k: R)
            switch look % 4 {
            case 0: pen.star(0, 0, 0.62, ink.c); pen.e(0, 0, 0.15, 0.15, body.c)
            case 1: for k in -2...2 { pen.r(-1, Double(k) * 0.32 - 0.1, 2, 0.2, 0, k % 2 == 0 ? ink.c : body.c) }
            case 2:
                for k in 0..<3 {
                    var s = Path()
                    s.move(to: .zero)
                    for j in 1...12 { let f = Double(j) / 12, a = Double(k) * TAU / 3 + f * 2.6; s.addLine(to: CGPoint(x: cos(a) * f * R * 0.7, y: sin(a) * f * R * 0.7)) }
                    d.stroke(s, with: .color([ink.c, body.c, QaPaint.mustard.c][k]), style: StrokeStyle(lineWidth: R * 0.17, lineCap: .round, lineJoin: .round))
                }
            default: Qa.face(d, 0, R * 0.02, k: R * 0.62, t: T, mood: mood)
            }
            if fast > 0 {
                for (k, f) in [0.76, 0.54, 0.3].enumerated() { d.fill(ellipsePath(0, 0, R * f, R * f), with: .color([ink.c, QaPaint.cream.c, body.c][k].opacity(fast * 0.85))) }
                for k in 0..<3 {
                    var arc = Path()
                    let a0 = Double(k) * 2.1 - ang * 0.77
                    arc.addArc(center: .zero, radius: R * (0.65 - Double(k) * 0.22), startAngle: .radians(a0), endAngle: .radians(a0 + 1.0), clockwise: false)
                    d.stroke(arc, with: .color(.white.opacity(0.6 * fast)), style: StrokeStyle(lineWidth: R * 0.07, lineCap: .round))
                }
            }
            for k in 0..<8 {                                     // 테두리 단추: 오르내린 만큼 불이 들어온다
                let a = ang + Double(k) / 8 * TAU - .pi / 2, on = k < lit
                l.fill(ellipsePath(cos(a) * R * 0.88, sin(a) * R * 0.88, R * (on ? 0.085 : 0.065), R * (on ? 0.085 : 0.065)), with: .color(on ? Color(hex: 0xfff8d0) : body.deep.opacity(0.5)))
            }
            if look % 4 != 3 { l.fill(ellipsePath(0, 0, R * 0.08, R * 0.08), with: .color(body.deep)) }
        }
    }

    func draw(_ base: GraphicsContext) {
        guard W > 0 else { return }
        let T = clock.T, skin = Self.skins[look]
        Backdrops.plain(base, W, H, 0xfdebd0)
        let ctx = ctl == nil ? rolls.on(base, 0) : base                    // 고리 · 줄 · 요요는 한 붓으로(손가락이 쥔 동안은 그대로)
        // 줄: 팽팽하면 곧게(막 당겨졌을 땐 파르르), 느슨하면 아래로 늘어진다
        let mx = (hx + px) / 2, my = (hy + py) / 2, dist = max(1, hypot(px - hx, py - hy))
        var line = Path()
        let knot = rr * 0.8 * min(1, dist / gap)                 // 줄은 고리에서 요요 쪽 가장자리에 묶여 있다
        line.move(to: slack > 1 ? CGPoint(x: hx, y: hy + knot) : CGPoint(x: hx + (px - hx) / dist * knot, y: hy + (py - hy) / dist * knot))
        if slack > 1 {                                           // 남는 줄은 아래쪽 옆으로 배가 불룩하게 처진다(요요 뒤에 숨지 않게)
            let ux = (px - hx) / dist, uy = (py - hy) / dist, sd = ux >= 0 ? 1.0 : -1.0, nx = -uy * sd, ny = ux * sd
            let belly = min(sqrt(0.375 * dist * slack), span * 0.5) / 0.75
            line.addCurve(to: CGPoint(x: px, y: py), control1: CGPoint(x: hx + ux * dist * 0.25 + nx * belly, y: hy + uy * dist * 0.25 + ny * belly + slack * 0.15),
                          control2: CGPoint(x: hx + ux * dist * 0.8 + nx * belly, y: hy + uy * dist * 0.8 + ny * belly + slack * 0.15))
        } else {
            let q = sin(T * 70) * clamp(stretch.v * 0.012, -5, 5)
            line.addQuadCurve(to: CGPoint(x: px, y: py), control: CGPoint(x: mx - (py - hy) / dist * q * 2, y: my + (px - hx) / dist * q * 2))
        }
        ctx.stroke(line, with: .color(Color(hex: 0xfffaf0)), style: StrokeStyle(lineWidth: 4.5, lineCap: .round))
        ctx.stroke(line, with: .color(Color(hex: 0x9a7350)), style: StrokeStyle(lineWidth: 2.2, lineCap: .round))
        // 고리(손)
        let pulse = ctl == nil ? 1 + sin(T * 3) * 0.05 : 1.1
        if idle > 2 { N2.glow(ctx, hx, hy, rr * 2.4, T) }
        ctx.stroke(ellipsePath(hx, hy + 3, rr * pulse, rr * pulse), with: .color(Color(hex: 0x2f3b55, opacity: 0.16)), lineWidth: rr * 0.42)
        ctx.stroke(ellipsePath(hx, hy, rr * pulse, rr * pulse), with: .color(.sage), lineWidth: rr * 0.42)
        ctx.stroke(Path { p in p.addArc(center: CGPoint(x: hx, y: hy), radius: rr * pulse, startAngle: .radians(3.4), endAngle: .radians(4.6), clockwise: false) }, with: .color(.white.opacity(0.5)), style: StrokeStyle(lineWidth: rr * 0.14, lineCap: .round))
        // 요요
        let fast = clamp((spin - 14) / 20, 0, 1), glowing = mode == .held ? 0 : Double(combo)
        if glowing > 0 { Qa.glow(ctx, px, py, R * (1.7 + 0.1 * glowing), T, skin.0.hi, min(0.8, 0.16 * glowing)) }
        let sq = clamp(squash.x * 0.04, -0.2, 0.2) + N2.wob(winT, 0.7, 18) * 0.14, sp = clamp(abs(lv) / 16000, 0, 0.06)
        var g = ctx
        g.translateBy(x: px, y: py); g.scaleBy(x: 1 + sq - sp, y: 1 - sq + sp)
        let mood = winT < 1.5 ? 3 : mode == .sleep && spin <= 7 ? 4 : mode == .held ? 0 : 2
        Self.toy(g, R: R, ang: ang + nudge / (R * 0.5), look: look, lit: winT < 1.2 ? 8 : trips, fast: fast, T: T, mood: mood)
        sparks.draw(base)
    }

    // MARK: 손

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        let x = Double(p.x), y = Double(p.y)
        switch phase {
        case .began:
            let near = hypot(x - px, y - py) < max(48, R * 1.25)
            if near, mode == .sleep {                            // 잠자는 요요를 톡: 반짝이를 뿌리고 다시 힘차게 돈다
                let skin = Self.skins[look]
                sparks.burst(px, py, n: 12, speed: 260, colors: [skin.0.c, skin.1.c, .white, .mustard])
                spin = min(80, max(spin, 7) + 16); deadT = 0; squash.v = 5
                S.pop(); S.glass(PENTA[Int.random(in: 5...8)], 0.45); Haptic.buzz(6); World.shared.add(0.5)
            } else if near, mode == .held { squash.v = 6; S.boing(PENTA[4], 0.35); Haptic.buzz(5) }
            else { S.tick(1); Haptic.buzz(3) }
            if ctl == nil || ctl == -1 { ctl = id; last = p }
        case .moved:
            if ctl == id { drag(x - Double(last.x), y - Double(last.y)); last = p }
        case .ended:
            if ctl == id { ctl = nil }
        }
    }
}

extension Play {
    static let yoyo = Play(id: "yoyo", name: "요요", hint: "손가락을 아래위로 움직여 요요를 굴려요.", make: { YoyoPlay() }) { g, t in
        // 고리에 매달려 빙글 돌며 오르내리는 요요
        let y = 58 + sin(t * 2.2) * 15
        var s = Path(); s.move(to: CGPoint(x: 50, y: 17)); s.addLine(to: CGPoint(x: 50, y: y))
        g.stroke(s, with: .color(Color(hex: 0x9a7350)), style: StrokeStyle(lineWidth: 2, lineCap: .round))
        g.stroke(ellipsePath(50, 11, 6.5, 6.5), with: .color(.sage), lineWidth: 3.5)
        var c = g; c.translateBy(x: 50, y: y)
        YoyoPlay.toy(c, R: 25, ang: (y - 58) / 6, look: 0, lit: 8, fast: 0, T: t)
    }
}
