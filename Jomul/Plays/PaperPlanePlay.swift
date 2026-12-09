import SwiftUI

/// 종이비행기 — 색종이 한 장을 접어서 날린다. 화면에는 종이(비행기)와 바닥 띠, 거리 말뚝뿐.
/// (1) 접기: 깜빡이는 귀퉁이를 잡아 점선 쪽으로 끌면 끄는 만큼 종이가 접힌다(뒷면의 무늬가 드러난다).
///     반 넘게 접고 놓으면 착 붙고, 덜 접으면 도로 펴진다. 네 번 접으면 비행기.
/// (2) 날리기: 비행기를 잡고 휙 놓으면 손가락 빠르기와 방향대로 난다. 빠를수록 날개가 바람을 받아 솟고 멀리 미끄러지며,
///     살살 놓으면 곤두박질친다. 내려앉으면 간 거리만큼 별(1~3). 세 번 날리면 환호하고 새 색종이가 온다.
/// (확인용) JOMUL_DEMO=1 처음부터 스스로 접고 날린다 · 2 접기를 건너뛰고 날리기 · 3 마지막 한 번(환호, 새 색종이) · 4 두 번 접고 손을 기다리는 모습
final class PaperPlanePlay: ToyModel {
    /// 종이 한 겹: 지금 모양(종이 좌표), 처음 종이에서 여기까지의 변환(무늬용), 무늬 면이 위인가, 접힌 자리(그늘이 시작되는 선과 방향)
    private struct Sheet { var pts: [CGPoint]; var m = CGAffineTransform.identity; var front = false; var crease: (CGPoint, CGPoint)? = nil }
    struct Paper { let hi: UInt32, lo: UInt32, back: UInt32, ink: UInt32, kind: Int }
    private enum Phase { case fold, morph, hold, fly, land, back, away }

    // 종이 좌표: 너비가 1, x는 -0.5…0.5, y는 0(코)…L. 접는 선은 모두 코(0,0)를 지난다.
    private static let L = 1.3, kink = 0.5 / tan(Double.pi / 8)
    private static let folds: [(b: CGPoint, grab: CGPoint)] = [
        (CGPoint(x: -0.5, y: 0.5), CGPoint(x: -0.5, y: 0)), (CGPoint(x: 0.5, y: 0.5), CGPoint(x: 0.5, y: 0)),
        (CGPoint(x: -0.5, y: kink), CGPoint(x: -0.5, y: 0.5)), (CGPoint(x: 0.5, y: kink), CGPoint(x: 0.5, y: 0.5))]
    static let papers: [Paper] = [
        Paper(hi: 0xe8604a, lo: 0xc4452e, back: 0xfbdcd3, ink: 0xffffff, kind: 0), Paper(hi: 0x4fa3dc, lo: 0x2f7fb8, back: 0xdcedf9, ink: 0xffffff, kind: 1),
        Paper(hi: 0xf5c93a, lo: 0xd59f14, back: 0xfdf2c8, ink: 0xe8604a, kind: 2), Paper(hi: 0x4fb8a0, lo: 0x2f927b, back: 0xd6f0e9, ink: 0xfff2b0, kind: 1),
        Paper(hi: 0x9a7fd0, lo: 0x7658b0, back: 0xe8e0f6, ink: 0xffffff, kind: 0)]

    private var clock = Clock(), sparks = Sparks()
    private var W = 0.0, H = 0.0
    private var u: Double { Qe.unit(W, H) }
    private var wide: Bool { W > H * 1.1 }
    private var k: Double { clamp(u * 0.135, 48, 76) }                                     // 비행기 크기(길이의 반쯤)
    private var gy: Double { H * 0.86 }                                                    // 바닥 높이(화면)
    private var home: (x: Double, h: Double) { (W * (wide ? 0.22 : 0.3), min(H * 0.42, 340)) }
    private var pw: Double { wide ? min(H * 0.6, W * 0.56 / Self.L, 380) : min(W * 0.68, H * 0.62 / Self.L, 420) }
    private var pp: Paper { Self.papers[paper % Self.papers.count] }

    private var phase = Phase.fold, pt = 0.0, paper = Int.random(in: 0..<5), idle = 0.0, wig = 9.0
    // 접기
    private var sheets: [Sheet] = [], step = 0, s = 0.0, sv = 0.0, goal: Double?, enter = 0.0, rustle = 0.0, snap = 9.0
    private var held: Int?, off = CGPoint.zero
    // 날리기: 세상 좌표 x는 오른쪽, h는 바닥에서 위로
    private var px = 0.0, ph = 0.0, vx = 0.0, vh = 0.0, ang = -0.1, face = 1.0, camX = 0.0, camY = 0.0, x0 = 0.0, reach = 0.0
    private var fv = (x: 0.0, y: 0.0), fAt = 0.0, fLast = CGPoint.zero
    private var trail: [(x: Double, h: Double)] = [], crash = false, from = (x: 0.0, h: 0.0, a: 0.0)
    private var grip = 1.0                                                                 // 날개가 바람을 잡은 정도: 살살 놓으면 못 잡고 곤두박질친다
    private var marks = [600.0, 1500]                                                      // 별 둘·셋이 되는 거리(화면 크기마다 다시 잰다)
    private var throwsDone = 0, stars = 0, starSaid = 0, auto = Qe.demo > 0 && Qe.demo < 4
    private var rolls = Rolls()   // 화면이 돌면 접는 종이와 비행기가 굴러서 제자리를 찾는다(손에 든 것은 손가락 아래)

    private func reset() {
        sheets = [Sheet(pts: [CGPoint(x: -0.5, y: 0), CGPoint(x: 0.5, y: 0), CGPoint(x: 0.5, y: Self.L), CGPoint(x: -0.5, y: Self.L)])]
        step = 0; s = 0; sv = 0; goal = nil; enter = 0; throwsDone = 0; stars = 0; phase = .fold; pt = 0; camX = 0; camY = 0; held = nil
    }

    // MARK: 접기 셈
    private func normal(_ i: Int) -> CGPoint {       // 접는 선에 수직이고 잡는 귀퉁이 쪽을 보는 단위 벡터
        let f = Self.folds[i], l = hypot(f.b.x, f.b.y), n = CGPoint(x: -f.b.y / l, y: f.b.x / l)
        return n.x * f.grab.x + n.y * f.grab.y > 0 ? n : CGPoint(x: -n.x, y: -n.y)
    }
    /// 선을 넘어 접히는 변환. k는 0(그대로)…2(완전히 뒤집힘): 선에서 잰 거리가 1-k배가 된다(세워지는 종이를 위에서 본 모습)
    private func mirror(_ n: CGPoint, _ k: Double) -> CGAffineTransform {
        CGAffineTransform(a: 1 - k * n.x * n.x, b: -k * n.x * n.y, c: -k * n.x * n.y, d: 1 - k * n.y * n.y, tx: 0, ty: 0)
    }
    private func clip(_ pts: [CGPoint], _ n: CGPoint, _ sign: Double) -> [CGPoint] {
        var out: [CGPoint] = [], area = 0.0
        for i in pts.indices {
            let a = pts[i], b = pts[(i + 1) % pts.count], da = (a.x * n.x + a.y * n.y) * sign, db = (b.x * n.x + b.y * n.y) * sign
            if da >= 0 { out.append(a) }
            if (da > 0 && db < 0) || (da < 0 && db > 0) { let q = da / (da - db); out.append(CGPoint(x: a.x + (b.x - a.x) * q, y: a.y + (b.y - a.y) * q)) }
        }
        for i in out.indices { let a = out[i], b = out[(i + 1) % out.count]; area += a.x * b.y - b.x * a.y }
        return abs(area) > 2e-4 ? out : []
    }
    private func split() -> (stay: [Sheet], move: [Sheet], n: CGPoint) {
        let n = normal(min(step, 3)); var stay: [Sheet] = [], move: [Sheet] = []
        for q in sheets {
            let a = clip(q.pts, n, -1), b = clip(q.pts, n, 1)
            if !a.isEmpty { var c = q; c.pts = a; stay.append(c) }
            if !b.isEmpty { var c = q; c.pts = b; move.append(c) }
        }
        return (stay, move, n)
    }
    private func folded(_ move: [Sheet], _ n: CGPoint, _ s: Double) -> [Sheet] {
        let r = mirror(n, 2 * s), over = s > 0.5
        let out = move.map { q -> Sheet in
            var c = q; c.pts = q.pts.map { $0.applying(r) }; c.m = q.m.concatenating(r)
            if over { c.front.toggle() }
            if let cr = q.crease { c.crease = (cr.0.applying(r), cr.1.applying(r)) }
            return c
        }
        return over ? Array(out.reversed()) : out
    }
    private var target: CGPoint { Self.folds[min(step, 3)].grab.applying(mirror(normal(min(step, 3)), 2)) }
    private func corner(_ s: Double) -> CGPoint { let g = Self.folds[min(step, 3)].grab, t = target; return CGPoint(x: g.x + (t.x - g.x) * s, y: g.y + (t.y - g.y) * s) }
    private func commit() {
        let sp = split(), c = toScreen(target)
        sheets = sp.stay + folded(sp.move, sp.n, 1).map { q in var q = q; q.crease = (.zero, CGPoint(x: -sp.n.x, y: -sp.n.y)); return q }
        step += 1; s = 0; sv = 0; goal = nil; snap = 0; idle = 0
        Cheer.good(step); S.crunch(0.5)
        sparks.burst(c.x, c.y, n: 6, speed: 130, colors: [Color(hex: pp.hi), .white, .mustard])
        if step == 4 { phase = .morph; pt = 0 }
    }

    // 종이가 놓인 자리: e는 비행기로 바뀌는 정도(0 접는 중 … 1 손에 든 비행기)
    private func place(_ e: Double) -> (x: Double, y: Double, rot: Double, sc: Double, thin: Double) {
        let y0 = H * 0.52 + (1 - Qe.back(enter)) * H, r0 = wide ? Double.pi / 2 : 0
        return (W / 2 + (home.x - W / 2) * e, y0 + (gy - home.h - y0) * e, r0 + (Double.pi / 2 - 0.1 - r0) * e, pw + (k * 2.15 / Self.L - pw) * e, 1 - 0.72 * e)
    }
    private func toScreen(_ q: CGPoint) -> CGPoint {
        let p = place(0), x = q.x * p.sc, y = (q.y - Self.L / 2) * p.sc
        return CGPoint(x: p.x + x * cos(p.rot) - y * sin(p.rot), y: p.y + x * sin(p.rot) + y * cos(p.rot))
    }
    private func toPaper(_ c: CGPoint) -> CGPoint {
        let p = place(0), dx = c.x - p.x, dy = c.y - p.y
        return CGPoint(x: (dx * cos(p.rot) + dy * sin(p.rot)) / p.sc, y: (-dx * sin(p.rot) + dy * cos(p.rot)) / p.sc + Self.L / 2)
    }

    // MARK: 흐름
    func tick(_ date: Date, _ size: CGSize) {
        let fresh = W == 0, resized = abs(W - size.width) > 1 || abs(H - size.height) > 1
        W = size.width; H = size.height
        if resized { marks = [glide(470), glide(880)] }                 // 보통으로 던지면 별 둘, 세게 던져야 별 셋
        if fresh {
            reset()
            if Qe.demo == 4 { commit(); commit(); enter = 1; idle = 3.2 }                                              // (확인용) 두 번 접고 손을 기다리는 모습
            else if Qe.demo >= 2 { for _ in 0..<4 { commit() }; enter = 1; pt = 9; if Qe.demo == 3 { throwsDone = 2 } }   // (확인용) 접기를 건너뛴다
        }
        let dt = clock.step(date), T = clock.T
        sparks.tick(dt); pt += dt; idle += dt; wig += dt; snap += dt
        switch phase {
        case .fold:
            enter = min(1, enter + dt * 1.6)
            if auto, enter >= 1 {                                        // (확인용) 스스로 접는다
                s = Qe.ease((pt - 0.5) / 1.0)
                if pt > 1.7 { commit(); pt = 0 }
            } else if held == nil, let g = goal {                        // 놓으면: 착 붙거나 도로 펴진다
                sv += ((g - s) * 240 - sv * 21) * dt; s += sv * dt
                if g == 1, s >= 1 { commit() } else if s < 0 { s = 0; sv = -sv * 0.3 } else if g == 0, s < 0.004, abs(sv) < 0.05 { s = 0; goal = nil }
            }
        case .morph:
            if pt > 0.8 {
                phase = .hold; pt = 0; idle = 0; px = home.x; ph = home.h; ang = -0.1; face = 1; x0 = px; trail = []
                Cheer.good(5); sparks.burst(px, gy - ph, n: 12, speed: 200, colors: [Color(hex: pp.hi), .white, .mustard])
            }
        case .hold:
            if held == nil {
                px += (home.x - px) * min(1, dt * 8); ph += (home.h + sin(T * 2.2) * 5 - ph) * min(1, dt * 8)
                ang = turn(ang, -0.1 + sin(T * 2.2 + 1) * 0.05, min(1, dt * 8))
                if auto, pt > 1.0 { let v = [(250.0, 40.0), (620, -300), (1300, -600)][throwsDone % 3]; launch(v.0, -v.1) }
            }
            camX += (0 - camX) * min(1, dt * 6); camY += (0 - camY) * min(1, dt * 6)
        case .fly:
            for _ in 0..<2 {
                let h = dt / 2, v = hypot(vx, vh)
                grip = min(1, grip + 0.12 * h)
                let a = Self.push(vx, vh, v, face * grip)
                vx += a.x * h; vh += a.h * h; px += vx * h; ph += vh * h
            }
            if hypot(vx, vh) > 40 { ang = turn(ang, atan2(-vh, vx), min(1, dt * 12)) }
            trail.append((px, ph)); if trail.count > 16 { trail.removeFirst() }
            let d = abs(px - x0)
            for (i, m) in marks.enumerated() where reach < m && d >= m { S.glass(PENTA[5 + i * 2], 0.5); Haptic.buzz(5) }
            if Int(d / 300) > Int(reach / 300) { S.tick(Int(d / 300) % 5) }
            reach = max(reach, d)
            if ph <= k * 0.42, vh < 0 {                                   // 내려앉는다: 가파르면 콕 박히고, 아니면 스르륵 미끄러진다
                ph = k * 0.42; crash = -vh > abs(vx) * 0.8
                if crash { vx *= 0.12; S.boing(PENTA[1], 0.5); Haptic.buzz(9); for j in 0..<4 { sparks.add(6, px + Double(j) * 8 - 12, gy - 6, vx: Double(j - 2) * 30, vy: -40, life: 0.7) } }
                else { S.knock(.cork, 0.5); S.crunch(0.25); Haptic.buzz(5) }
                phase = .land; pt = 0; stars = 0; starSaid = 0
            }
            follow(dt)
        case .land:
            px += vx * dt; vx *= exp(-dt * 4)
            let flat = face > 0 ? 0.0 : Double.pi
            if !crash || pt > 0.45 { ang = turn(ang, flat + (crash ? sin(pt * 18) * exp(-pt * 3) * 0.5 : 0), min(1, dt * 9)) }
            trail.removeAll()
            if stars == 0, pt > 0.6 {
                let d = abs(px - x0); stars = d > marks[1] ? 3 : d > marks[0] ? 2 : 1; throwsDone += 1
                if throwsDone >= 3 { Cheer.win(&sparks, px - camX, gy - ph + camY - k) } else { World.shared.add(2) }
            }
            if stars > 0, starSaid < stars, pt > 0.6 + Double(starSaid) * 0.28 { S.glass(PENTA[4 + starSaid * 2], 0.55); Haptic.buzz(6); starSaid += 1 }
            if throwsDone >= 3 { if pt > 3.2 { phase = .away; pt = 0; vx = 0 } } else if pt > (auto ? 2.2 : 3.6) { goBack() }
            follow(dt)
        case .back:                                                      // 폴짝 손으로 돌아온다
            let e = Qe.ease(pt / 0.7)
            px = from.x + (home.x - from.x) * e; ph = from.h + (home.h - from.h) * e + sin(e * .pi) * H * 0.12; ang = from.a + (-0.1 - from.a) * e
            camX += (0 - camX) * min(1, dt * 9); camY += (0 - camY) * min(1, dt * 6)
            if pt > 0.7 { phase = .hold; pt = 0; idle = 0; x0 = home.x; camX = 0 }
        case .away:                                                      // 다 논 비행기는 휙 날아가고 새 색종이가 온다
            vx += 2600 * dt * face; px += vx * dt; ph += abs(vx) * 0.45 * dt; ang = turn(ang, face > 0 ? -0.42 : .pi + 0.42, min(1, dt * 8))
            if pt > 0.9 { paper += 1 + Int.random(in: 0...1); reset() }
        }
        let sheetAt = place(phase == .morph ? Qe.ease(pt / 0.8) : 0)
        rolls.track(size, dt, [CGPoint(x: sheetAt.x, y: sheetAt.y), CGPoint(x: px - camX, y: gy - ph + camY)], r: k)
    }
    /// 날개: 빠를수록 세게 받쳐 올린다(가는 쪽에 수직), 공기는 빠를수록 세게 붙든다. lift는 날개가 바람을 잡은 정도(왼쪽을 보면 음수)
    private static func push(_ vx: Double, _ vh: Double, _ v: Double, _ lift: Double) -> (x: Double, h: Double) {
        guard v > 1 else { return (0, -900) }
        let dx = vx / v, dh = vh / v, up = min(0.0045 * v * v, 2600) * lift, drag = 0.0008 * v * v + 0.12 * v
        return (-dh * up - dx * drag, dx * up - dh * drag - 900)
    }
    private static func hold(_ speed: Double) -> Double { clamp(pow(min(speed, 1500) / 620, 2), 0.12, 1) }
    /// 손 자리에서 이 빠르기로(살짝 위로) 던지면 얼마나 가는가: 별 깃대 자리를 화면마다 이것으로 정해, 어디서든 같은 손놀림이 같은 별이 된다
    private func glide(_ speed: Double) -> Double {
        var x = 0.0, h = home.h, vx = speed * cos(0.26), vh = speed * sin(0.26), g = Self.hold(speed), t = 0.0
        while t < 20, h > k * 0.42 || vh >= 0 {
            g = min(1, g + 0.12 * 0.008)
            let a = Self.push(vx, vh, hypot(vx, vh), g)
            vx += a.x * 0.008; vh += a.h * 0.008; x += vx * 0.008; h += vh * 0.008; t += 0.008
        }
        return x
    }
    private func turn(_ a: Double, _ b: Double, _ k: Double) -> Double { a + (b - a).remainder(dividingBy: TAU) * k }
    private func follow(_ dt: Double) {
        camX += (px - W * (face > 0 ? 0.38 : 0.62) - camX) * min(1, dt * 6)
        camY += (max(0, ph - (gy - H * 0.24)) - camY) * min(1, dt * 7)
    }
    private func launch(_ x: Double, _ h: Double) {
        let sp = hypot(x, h), q = sp > 1500 ? 1500 / sp : 1
        vx = x * q; vh = h * q; grip = Self.hold(sp); face = vx < -60 ? -1 : 1; x0 = px; reach = 0; trail = []; phase = .fly; pt = 0; held = nil
        if sp > 140 { S.cymbal(clamp(sp / 4000, 0.06, 0.3)); S.drop(PENTA[clamp(Int(sp / 250), 1, 7)], 0.45); Haptic.buzz(sp > 800 ? 11 : 7) } else { S.tick(1) }
        World.shared.add(1)
    }
    private func goBack() { from = (px, ph, face > 0 ? ang : ang - .pi); face = 1; phase = .back; pt = 0; S.pop(); Haptic.buzz(4) }

    // MARK: 그리기
    static func pattern(_ g: GraphicsContext, _ pp: Paper) {      // 종이 좌표(너비 1) 위에 무늬
        let c = Color(hex: pp.ink).opacity(0.6)
        for j in 0..<9 {
            for i in 0..<6 {
                let x = -0.5 + Double(i) * 0.2 + (j % 2 == 0 ? 0 : 0.1), y = 0.02 + Double(j) * 0.17
                if pp.kind == 0 { g.fill(ellipsePath(x, y, 0.04, 0.04), with: .color(c)) }
                else if pp.kind == 2 { Pen(g: g, k: 1).star(x, y, 0.055, c, Double(i + j)) }
            }
            if pp.kind == 1 { var l = Path(); l.move(to: CGPoint(x: -0.6, y: Double(j) * 0.26 - 0.7)); l.addLine(to: CGPoint(x: 0.6, y: Double(j) * 0.26 + 0.1)); g.stroke(l, with: .color(c), lineWidth: 0.055) }
        }
    }
    private func sheet(_ g: GraphicsContext, _ q: Sheet, px: Double, dim: Double = 0) {
        var path = Path(); path.addLines(q.pts); path.closeSubpath()
        g.fill(path, with: .color(Color(hex: q.front ? pp.hi : pp.back)))
        var c = g; c.clip(to: path)
        if q.front { var d = c; d.concatenate(q.m); Self.pattern(d, pp) }
        if let cr = q.crease {                                           // 접힌 자리의 그늘
            c.fill(path, with: .linearGradient(Gradient(colors: [.black.opacity(0.2), .black.opacity(0)]), startPoint: cr.0, endPoint: CGPoint(x: cr.0.x + cr.1.x * 0.22, y: cr.0.y + cr.1.y * 0.22)))
        }
        if dim > 0 { c.fill(path, with: .color(.black.opacity(dim))) }
        g.stroke(path, with: .color(Color(hex: pp.lo).opacity(0.5)), style: StrokeStyle(lineWidth: 1.3 * px, lineJoin: .round))
    }
    private func shade(_ g: GraphicsContext, _ q: Sheet, _ dn: CGPoint, _ o: Double) {
        var path = Path(); path.addLines(q.pts.map { CGPoint(x: $0.x + dn.x, y: $0.y + dn.y) }); path.closeSubpath()
        g.fill(path, with: .color(.black.opacity(o)))
    }
    private func drawPaper(_ ctx: GraphicsContext, _ e: Double) {
        let T = clock.T, p = place(e), px = 1 / p.sc
        var g = ctx
        g.translateBy(x: p.x, y: p.y); g.rotate(by: .radians(p.rot)); g.scaleBy(x: p.sc * p.thin, y: p.sc); g.translateBy(x: 0, y: -Self.L / 2)
        g.opacity = 1 - clamp((e - 0.45) / 0.45, 0, 1)
        let dn = CGPoint(x: sin(p.rot) * px, y: cos(p.rot) * px)       // 화면 아래쪽 1pt(종이 좌표)
        guard step < 4 else {
            for q in sheets.prefix(1) { shade(g, q, CGPoint(x: dn.x * 6, y: dn.y * 6), 0.13) }
            for (i, q) in sheets.enumerated() { if i > 0 { shade(g, q, CGPoint(x: dn.x * 2, y: dn.y * 2), 0.1) }; sheet(g, q, px: px) }
            return
        }
        let sp = split(), calling = held == nil && goal == nil && !auto
        let flutter = wig < 1 ? abs(sin(wig * 22)) * exp(-wig * 5) * 0.1 : 0
        let ss = calling ? max(s, 0.035 * (1 + sin(T * 3.6)) + flutter) : s
        let lift = sqrt(max(0, 1 - (1 - 2 * ss) * (1 - 2 * ss)))                                          // 세워진 정도
        for q in sp.stay.prefix(1) { shade(g, q, CGPoint(x: dn.x * 6, y: dn.y * 6), 0.13) }
        for (i, q) in sp.stay.enumerated() { if i > 0 { shade(g, q, CGPoint(x: dn.x * 2, y: dn.y * 2), 0.1) }; sheet(g, q, px: px) }
        let f = Self.folds[step], lo = Color(hex: pp.lo)
        var line = Path(); line.move(to: .zero); line.addLine(to: f.b)                                    // 접는 선
        g.stroke(line, with: .color(lo.opacity(0.85)), style: StrokeStyle(lineWidth: 2.6 * px, lineCap: .round, dash: [7 * px, 8 * px]))
        if snap < 0.5, step > 0 { var l = Path(); l.move(to: .zero); l.addLine(to: Self.folds[step - 1].b); g.stroke(l, with: .color(.white.opacity(1 - snap * 2)), style: StrokeStyle(lineWidth: 7 * px, lineCap: .round)) }
        let tg = target, cn = corner(ss)
        let ring = 0.075 * (1 + sin(T * 3.6) * 0.08), ro = 1 - ss                                         // 닿을 자리: 흰 바탕에 진한 점선 동그라미
        g.fill(ellipsePath(tg.x, tg.y, ring, ring), with: .color(.white.opacity(0.75 * ro)))
        g.stroke(ellipsePath(tg.x, tg.y, ring, ring), with: .color(lo.opacity(ro)), style: StrokeStyle(lineWidth: 3.2 * px, lineCap: .round, dash: [6 * px, 7 * px]))
        g.fill(ellipsePath(tg.x, tg.y, 0.016, 0.016), with: .color(lo.opacity(ro)))
        let mv = folded(sp.move, sp.n, ss)
        for q in mv { shade(g, q, CGPoint(x: dn.x * (3 + lift * 12), y: dn.y * (3 + lift * 12)), 0.1 + lift * 0.06) }
        for q in mv { sheet(g, q, px: px, dim: lift * (ss > 0.5 ? 0.1 : 0.2)) }
        if calling || held != nil {                                                                        // 부르는 귀퉁이
            let shake = wig < 1 ? sin(wig * 40) * exp(-wig * 6) * 0.03 : 0
            Qe.glow(g, cn.x + shake, cn.y, 0.17, Color(hex: 0xfff6c0), t: T, o: held == nil ? 0.95 : 0.5)
            g.fill(ellipsePath(cn.x + shake, cn.y, 0.035, 0.035), with: .color(.white.opacity(0.9)))
        }
        if calling, idle > 2.5 {                                                                           // 가만히 있으면: 끌고 갈 길을 빛이 먼저 가 본다
            let h = ((idle - 2.5) / 1.8).truncatingRemainder(dividingBy: 1), q = Qe.ease(h / 0.7), o = sin(min(1, h / 0.7) * .pi)
            if h < 0.7 { let gp = Self.folds[step].grab; Qe.glow(g, gp.x + (tg.x - gp.x) * q, gp.y + (tg.y - gp.y) * q, 0.1, .white, t: T, o: 0.95 * o) }
        }
    }

    /// 접은 비행기(옆에서 살짝 내려다본 모습). 코가 +x, 원점이 가운데.
    static func plane(_ ctx: GraphicsContext, _ x: Double, _ y: Double, ang: Double, face: Double = 1, k: Double, _ pp: Paper, alpha: Double = 1, flap: Double = 0) {
        var g = ctx
        g.translateBy(x: x, y: y); g.rotate(by: .radians(ang)); g.scaleBy(x: 1, y: face); g.opacity = alpha
        let d = Pen(g: g, k: k), hi = Color(hex: pp.hi), lo = Color(hex: pp.lo)
        let nose = (1.15, 0.05), tail = (-0.86, -0.03), far = (-0.9, -0.5 - flap), near = (-1.12, 0.3 + flap), keel = (-0.55, 0.52)
        d.p([nose, far, tail], lo)                                                             // 먼 쪽 날개
        d.p([nose, far, (-0.5, -0.33 - flap * 0.6)], .white.opacity(0.16))
        d.p([nose, tail, (-0.87, -0.15)], Color(hex: pp.back))                                 // 접힌 속(뒷면)
        d.p([nose, tail, keel], lo); d.p([nose, tail, keel], .black.opacity(0.16))             // 아래로 접힌 몸통
        let wing = d.path([nose, tail, near])                                                  // 가까운 날개(무늬)
        g.fill(wing, with: .color(hi))
        var c = g; c.clip(to: wing); if pp.kind == 1 { c.scaleBy(x: k * 2.4, y: k * 2.4); c.translateBy(x: 0, y: -0.65); pattern(c, pp) }
        else { c.scaleBy(x: k * 1.5, y: k * 1.5); for sx in [-0.55, 0.65] { var e = c; e.translateBy(x: sx, y: -0.59); pattern(e, pp) } }   // 점·별은 잘게: 좁은 날개에서도 온전히 보인다
        d.l([nose, (-1.0, 0.13 + flap * 0.5)], lo.opacity(0.55), 0.025)                        // 접은 자국
        d.l([nose, tail], .white.opacity(0.75), 0.035)
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        let T = clock.T
        Backdrops.plain(ctx, W, H, 0xb9d3e0)
        let morph = phase == .morph ? Qe.ease(pt / 0.8) : 0
        let fl = phase == .fold ? 0 : phase == .morph ? morph : phase == .away ? 1 - clamp(pt / 0.8, 0, 1) : 1.0      // 바닥은 날릴 때만
        let floorY = gy + camY
        if fl > 0 {
            var f = ctx; f.opacity = fl
            f.fill(Path(CGRect(x: -BLEED, y: floorY, width: W + BLEED * 2, height: H + BLEED * 2)), with: .color(Color(hex: 0x9cc0d2)))
            f.fill(Path(CGRect(x: -BLEED, y: floorY, width: W + BLEED * 2, height: 5)), with: .color(.white.opacity(0.4)))
            // 거리 말뚝: 300마다 하나, 별이 걸린 자리(marks)는 별 깃대
            let lo = Int(floor((camX - 40 - x0) * face / 300)), hi = Int(ceil((camX + W + 40 - x0) * face / 300))
            for i in min(lo, hi)...max(lo, hi) where i > 0 {
                let x = x0 + face * Double(i) * 300 - camX
                f.fill(Path(roundedRect: CGRect(x: x - 3.5, y: floorY - 12, width: 7, height: 16), cornerRadius: 3.5), with: .color(.white.opacity(0.75)))
            }
            for (i, m) in marks.enumerated() {
                let x = x0 + face * m - camX, lit = reach >= m && phase != .hold
                guard x > -60, x < W + 60 else { continue }
                f.fill(Path(roundedRect: CGRect(x: x - 3.5, y: floorY - k * 1.1, width: 7, height: k * 1.1 + 4), cornerRadius: 3.5), with: .color(.white.opacity(0.9)))
                for j in 0...(i + 1) { Pen(g: f, k: k * 0.3).star((x + (Double(j) - Double(i + 1) / 2) * k * 0.62) / (k * 0.3), (floorY - k * 1.4) / (k * 0.3), lit ? 1.15 : 1, lit ? .mustard : .white.opacity(0.85), lit ? sin(T * 3) * 0.2 : 0) }
            }
        }
        if phase == .fold || phase == .morph { drawPaper(held == nil ? rolls.on(ctx, 0) : ctx, morph) }
        let pc = held == nil ? rolls.on(ctx, 1) : ctx                     // 비행기와 그 그림자 · 별
        if phase != .fold {
            let sx = px - camX, sy = gy - ph + camY, a = phase == .morph ? clamp((morph - 0.4) / 0.5, 0, 1) : 1.0
            let hgt = clamp(ph / 700, 0, 1)
            pc.fill(ellipsePath(sx, floorY + 5, k * (1.0 - 0.5 * hgt), k * 0.16 * (1.0 - 0.5 * hgt)), with: .color(.black.opacity((0.17 - 0.1 * hgt) * a * fl)))
            if trail.count > 1 {                                                               // 지나온 길
                for i in 1..<trail.count {
                    var l = Path(); l.move(to: CGPoint(x: trail[i - 1].x - camX, y: gy - trail[i - 1].h + camY)); l.addLine(to: CGPoint(x: trail[i].x - camX, y: gy - trail[i].h + camY))
                    ctx.stroke(l, with: .color(.white.opacity(0.6 * Double(i) / Double(trail.count))), style: StrokeStyle(lineWidth: 1.5 + 3 * Double(i) / Double(trail.count), lineCap: .round))
                }
            }
            if phase == .hold, held == nil, idle > 3 {                                         // 가만히 있으면: 휙 던져 보라는 빛줄기
                let h = ((idle - 3) / 2.2).truncatingRemainder(dividingBy: 1), o = sin(min(1, h / 0.6) * .pi)
                if h < 0.6 {
                    var l = Path(); let q = h / 0.6
                    for j in 0...8 { let e = q * Double(j) / 8, pnt = CGPoint(x: sx + k + e * W * 0.42, y: sy - k * 0.2 - sin(e * 2.2) * H * 0.09); if j == 0 { l.move(to: pnt) } else { l.addLine(to: pnt) } }
                    ctx.stroke(l, with: .color(.white.opacity(0.7 * o)), style: StrokeStyle(lineWidth: k * 0.12, lineCap: .round, lineJoin: .round))
                    Qe.glow(ctx, sx + k + q * W * 0.42, sy - k * 0.2 - sin(q * 2.2) * H * 0.09, k * 0.4, .white, t: T, o: 0.9 * o)
                }
            }
            let speed = phase == .fly ? hypot(vx, vh) : 0
            let shake = phase == .hold && wig < 1 ? sin(wig * 30) * exp(-wig * 5) * 0.25 : 0
            if phase == .hold, held == nil { Qe.glow(pc, sx, sy, k * 1.5, .white, t: T, o: 0.35) }
            Self.plane(pc, sx, sy, ang: ang + shake, face: face, k: k * (held != nil ? 1.08 : 1), pp, alpha: a, flap: sin(T * 30) * clamp(speed / 1500, 0, 1) * 0.03)
            if phase == .land, stars > 0 {                                                     // 간 거리만큼 별
                for i in 0..<stars {
                    let e = Qe.back((pt - 0.6 - Double(i) * 0.28) / 0.3); guard pt > 0.6 + Double(i) * 0.28 else { continue }
                    let x = clamp(sx, k * 2, W - k * 2) + (Double(i) - Double(stars - 1) / 2) * k * 1.05, y = sy - k * 1.7 + sin(T * 3 + Double(i)) * 3
                    let d = pc.pen(x, y, k: k * 0.5 * e)
                    d.star(0, 0.08, 1.12, Color(hex: 0xc98a14).opacity(0.5)); d.star(0, 0, 1.1, .white); d.star(0, 0, 0.88, .mustard)
                }
            }
        }
        sparks.draw(ctx)
    }

    // MARK: 손
    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        let now = Date().timeIntervalSinceReferenceDate
        if auto { return }
        idle = 0
        switch (self.phase, phase) {
        case (.fold, .began):
            guard held == nil, step < 4, enter >= 1, goal != 1 else { return }
            let q = toPaper(p), c = corner(s), cs = toScreen(c), sp = split()
            let inFlap = folded(sp.move, sp.n, s).contains { var path = Path(); path.addLines($0.pts); path.closeSubpath(); return path.contains(q) }
            if hypot(cs.x - p.x, cs.y - p.y) < max(66, pw * 0.34) || inFlap {
                held = id; off = CGPoint(x: q.x - c.x, y: q.y - c.y); goal = nil; sv = 0; rustle = s
                S.crunch(0.3); Haptic.buzz(5)
            } else { wig = 0; S.tick(2); Haptic.buzz(3) }                // 다른 데를 누르면: 귀퉁이가 살짝 떤다
        case (.fold, .moved):
            guard held == id else { return }
            let q = toPaper(p), g = Self.folds[step].grab, t = target, dx = t.x - g.x, dy = t.y - g.y
            s = clamp(((q.x - off.x - g.x) * dx + (q.y - off.y - g.y) * dy) / (dx * dx + dy * dy), 0, 1)
            if abs(s - rustle) > 0.13 { rustle = s; S.crunch(0.2); Haptic.buzz(3) }
        case (.fold, .ended):
            guard held == id else { return }
            held = nil; goal = s > 0.5 ? 1 : 0
            if goal == 0, s > 0.06 { S.boing(PENTA[2], 0.25) }
        case (.hold, .began):
            guard held == nil else { return }
            let sx = px - camX, sy = gy - ph + camY
            if hypot(sx - p.x, sy - p.y) < max(78, k * 1.8) {
                held = id; off = CGPoint(x: sx - p.x, y: sy - p.y); fv = (0, 0); fAt = now; fLast = p
                S.tick(3); Haptic.buzz(5)
            } else { wig = 0; S.tick(1); Haptic.buzz(3) }
        case (.hold, .moved):
            guard held == id else { return }
            let dtm = max(0.004, now - fAt)
            fv = (fv.x * 0.45 + (p.x - fLast.x) / dtm * 0.55, fv.y * 0.45 + (p.y - fLast.y) / dtm * 0.55)
            fLast = p; fAt = now
            px = p.x + off.x + camX; ph = max(k * 0.42, gy - (p.y + off.y) + camY)
            if hypot(fv.x, fv.y) > 160 { if abs(fv.x) > 90 { face = fv.x < 0 ? -1 : 1 }; ang = turn(ang, atan2(fv.y, fv.x), 0.35) }
        case (.hold, .ended):
            guard held == id else { return }
            if now - fAt > 0.11 { fv = (0, 0) }                           // 멈췄다 놓으면 그냥 떨어진다
            launch(fv.x * 1.05, -fv.y * 1.05)
        case (.land, .began):
            if stars > 0, pt > 1.0, throwsDone < 3 { goBack() }           // 내려앉은 비행기를 톡: 주워 온다
        default:
            if phase == .ended, held == id { held = nil }
        }
    }
}

extension Play {
    static let paperplane = Play(id: "paperplane", name: "종이비행기", hint: "종이를 접어서 휙 날려요.", make: { QeHost.make { PaperPlanePlay() } }) { g, t in
        // 까딱까딱 미끄러지는 종이비행기와 지나온 길
        let x = 54 + sin(t * 1.1) * 5, y = 46 + sin(t * 2.0) * 6, a = -0.32 + cos(t * 2.0) * 0.16
        var l = Path()
        l.move(to: CGPoint(x: 8, y: 84)); l.addQuadCurve(to: CGPoint(x: x - 26, y: y + 12), control: CGPoint(x: 24, y: 86))
        g.stroke(l, with: .color(.white.opacity(0.9)), style: StrokeStyle(lineWidth: 3, lineCap: .round, dash: [5, 7], dashPhase: -t * 14))
        PaperPlanePlay.plane(g, x, y, ang: a, k: 27, PaperPlanePlay.papers[0])
    }
}
