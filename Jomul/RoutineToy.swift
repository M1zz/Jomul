import SwiftUI
import QuartzCore

private func C(_ h: UInt32, _ o: Double = 1) -> Color { Color(hex: h, opacity: o) }

/// 우리 집 — 아기 곰과 함께하는 하루의 기본. 이 닦기, 세수, 머리 빗기, 옷 입기, 밥 먹기, 손 씻기, 장난감 정리, 목욕, 잠자기.
/// 문지르는 일(칫솔·스펀지·빗…)과 가져다 놓는 일(옷·음식·장난감…) 두 가지 손놀림으로 이루어진다.
/// 하나를 마치면 반짝이고 다음 일로 넘어간다. 아래 화살표로 골라 갈 수도 있다.
final class RoutineModel: ObservableObject, ToyModel {
    enum Act: Int, CaseIterable { case teeth, face, hair, dress, eat, hands, tidy, bath, sleep }
    private struct Spot { var x: Double, y: Double; var amt = 1.0; var seed: Double }
    /// 도구(문지르는 일) 또는 물건(가져다 놓는 일)
    private struct Piece { var kind: Int; var x = 0.0, y = 0.0, hx = 0.0, hy = 0.0, tx = 0.0, ty = 0.0; var done = false }
    private struct Bit { var kind: Int; var x: Double, y: Double, vx: Double, vy: Double; var t = 0.0; var life: Double; var c: Color }
    private struct Grab { var i: Int; var dx: Double, dy: Double; var last: CGPoint }

    private(set) var act = Act.teeth
    private var phase = 0
    private var spots: [Spot] = []
    private var pieces: [Piece] = []
    private var bits: [Bit] = []
    private var grabs: [Int: Grab] = [:]
    private var W = 0.0, H = 0.0, T = 0.0, last = 0.0
    private var doneT = -1.0, scrubAcc = 0.0, chew = 9.0, joy = 0.0
    private var laid = CGSize.zero
    /// 골라 둔 도구: 쟁반에서 톡 누르면 손에 들고, 다시 누르면 내려놓는다. 든 채로 곰을 문지르면 된다(끌어다 써도 된다).
    private var picked: Int?
    private var trayTaps: [Int: (start: CGPoint, was: Bool)] = [:]

    private var u: Double { min(W, H) }
    private var wide: Bool { W > H }
    private var trayH: Double { clamp(u * 0.2, 84, 130) }
    private var R: Double { min(W * (wide ? 0.2 : 0.36), (H - trayH) * 0.3) }
    private var ax: Double { W / 2 }
    private var ay: Double { (H - trayH) * (act == .dress ? 0.5 : act == .hands ? 0.5 : 0.48) }
    private var scrubs: Bool { [.teeth, .face, .hair, .hands, .bath].contains(act) }
    /// 일마다 쓰는 도구(차례대로): 0 칫솔, 1 컵, 2 스펀지, 3 수건, 4 빗, 5 비누, 6 물, 7 샤워기
    private var tools: [Int] {
        switch act {
        case .teeth: return [0, 1]
        case .face: return [2, 3]
        case .hair: return [4]
        case .hands: return [5, 6]
        case .bath: return [2, 7]
        default: return []
        }
    }

    func go(_ d: Int) {
        let n = Act.allCases.count
        act = Act(rawValue: (act.rawValue + d + n) % n) ?? .teeth
        setup(); S.tick(act.rawValue); Haptic.buzz(5)
    }

    private func arrow(_ d: Double) -> CGPoint { CGPoint(x: d < 0 ? 38 : W - 38, y: H - trayH / 2) }
    private func slot(_ i: Int, _ n: Int) -> (Double, Double) {
        let x0 = 84.0, x1 = W - 84
        return (x0 + (x1 - x0) * (Double(i) + 0.5) / Double(n), H - trayH / 2)
    }

    private func setup() {
        phase = 0; doneT = -1; bits = []; grabs = [:]; chew = 9; picked = nil; trayTaps = [:]
        func sp(_ pts: [(Double, Double)]) -> [Spot] { pts.enumerated().map { Spot(x: $1.0, y: $1.1, seed: Double($0) * 1.7) } }
        switch act {
        case .teeth: spots = sp([(-0.36, 0.3), (-0.12, 0.3), (0.12, 0.3), (0.36, 0.3), (-0.36, 0.58), (-0.12, 0.58), (0.12, 0.58), (0.36, 0.58)])
        case .face: spots = sp([(-0.55, -0.45), (0.5, -0.5), (0.0, -0.62), (-0.62, 0.3), (0.62, 0.25), (0.0, 0.0)])
        case .hair: spots = sp((0..<7).map { let a = -1.0 + Double($0) / 3; return (sin(a) * 0.9, -cos(a) * 0.88) })
        case .hands: spots = sp([(-0.85, -0.2), (-0.5, 0.25), (-0.75, 0.5), (-0.4, -0.3), (0.85, -0.2), (0.5, 0.25), (0.75, 0.5), (0.4, -0.3)])
        case .bath: spots = sp([(-0.5, -0.45), (0.5, -0.4), (0.0, -0.65), (-0.95, 0.75), (0.95, 0.75), (0.0, 0.2), (0.55, 0.35)])
        default: spots = []
        }
        // 물건: (종류, 가야 할 곳) — 곳은 곰 기준 R 단위
        var items: [(Int, Double, Double)] = []
        switch act {
        case .dress: items = [(10, 0, -1.42), (11, 0, -0.1), (12, 0, 0.62), (13, 0, 1.2)]                 // 모자, 윗옷, 바지, 신발
        case .eat: items = [(20, 0, 0.45), (21, 0, 0.45), (22, 0, 0.45), (23, 0, 0.45), (24, 0, 0.45)]     // 빵, 당근, 브로콜리, 사과, 우유
        case .tidy: items = [(30, 0, 0), (31, 0, 0), (32, 0, 0), (33, 0, 0), (34, 0, 0)]                    // 공, 블록, 자동차, 오리, 별
        case .sleep: items = [(40, -0.75, -0.62), (41, 0.02, -0.12), (42, 0.55, 0.12)]                      // 잠옷 모자, 곰 인형, 이불
        default: break
        }
        let kinds = scrubs ? tools : items.map { $0.0 }
        pieces = kinds.enumerated().map { i, kd in
            var p = Piece(kind: kd)
            let h = slot(i, kinds.count)
            p.hx = h.0; p.hy = h.1
            if act == .tidy {   // 장난감은 바닥에 흩어져 있고, 상자로 간다
                let f = [(0.16, 0.74), (0.34, 0.9), (0.5, 0.7), (0.3, 0.56), (0.55, 0.9)][i]
                p.hx = W * f.0; p.hy = (H - trayH) * f.1
                p.tx = W * 0.8; p.ty = (H - trayH) * 0.66
            } else if !scrubs { p.tx = ax + items[i].1 * R; p.ty = ay + items[i].2 * R }
            p.x = p.hx; p.y = p.hy
            return p
        }
    }

    func tick(_ date: Date, _ size: CGSize) {
        W = Double(size.width); H = Double(size.height)
        if laid != size {
            laid = size
            if pieces.isEmpty, let a = Int(ProcessInfo.processInfo.environment["JOMUL_HOME"] ?? ""), let v = Act(rawValue: a) { act = v }
            setup()
            if ProcessInfo.processInfo.environment["JOMUL_HOME_DONE"] != nil { for i in spots.indices { spots[i].amt = 0 }; for i in pieces.indices where !scrubs { pieces[i].done = true }; phase = max(0, tools.count - 1); doneT = 0.5 }
        }
        let now = date.timeIntervalSinceReferenceDate, dt = last == 0 ? 0 : min(0.04, now - last)
        last = now; T += dt; chew += dt; joy += dt
        for i in pieces.indices where !grabs.values.contains(where: { $0.i == i }) && !pieces[i].done && picked != i {
            pieces[i].x += (pieces[i].hx - pieces[i].x) * min(1, dt * 12); pieces[i].y += (pieces[i].hy - pieces[i].y) * min(1, dt * 12)
        }
        for i in bits.indices {
            bits[i].t += dt
            if bits[i].kind == 0 { bits[i].vy += 500 * dt } else if bits[i].kind == 1 { bits[i].vy -= 30 * dt }
            bits[i].x += bits[i].vx * dt; bits[i].y += bits[i].vy * dt
        }
        bits.removeAll { $0.t > $0.life }
        if doneT >= 0 {
            doneT += dt
            if Int(doneT * 6) != Int((doneT - dt) * 6), doneT < 2 {
                bits.append(Bit(kind: 2, x: ax + Double.random(in: -1.3...1.3) * R, y: ay + Double.random(in: -1.3...0.8) * R, vx: 0, vy: -20, life: 0.9, c: [C(0xf2c94c), .coral, .sky][Int.random(in: 0...2)]))
            }
            if doneT > 3.2, ProcessInfo.processInfo.environment["JOMUL_HOME_DONE"] == nil { go(1) }   // 다음 일로
        }
    }

    private func finish() {
        guard doneT < 0 else { return }
        doneT = 0; joy = 0
        for (i, n) in [0, 2, 4, 7, 9].enumerated() { DispatchQueue.main.asyncAfter(deadline: .now() + Double(i) * 0.11) { S.glass(PENTA[n], 0.6) } }
        Haptic.buzz(12)
        World.shared.add(10)
    }

    // MARK: 그리기

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        let floorY = (H - trayH) * 0.8
        let bathroom = act == .teeth || act == .face || act == .hair || act == .hands || act == .bath
        // 벽과 바닥
        ctx.fill(Path(CGRect(x: -BLEED, y: -BLEED, width: W + BLEED * 2, height: H + BLEED * 2)), with: .color(bathroom ? C(0xdcecee) : act == .sleep ? C(0xcfd3e6) : C(0xf4ecdc)))
        if bathroom {
            var y = 0.0
            while y < floorY { var l = Path(); l.move(to: CGPoint(x: -BLEED, y: y)); l.addLine(to: CGPoint(x: W + BLEED, y: y)); ctx.stroke(l, with: .color(.white.opacity(0.55)), lineWidth: 2); y += u * 0.11 }
            var x = -BLEED
            while x < W + BLEED { var l = Path(); l.move(to: CGPoint(x: x, y: -BLEED)); l.addLine(to: CGPoint(x: x, y: floorY)); ctx.stroke(l, with: .color(.white.opacity(0.55)), lineWidth: 2); x += u * 0.11 }
        } else {
            // 창문
            let wx = W * 0.8, wy = (H - trayH) * 0.2, ws = u * 0.11
            ctx.fill(Path(roundedRect: CGRect(x: wx - ws, y: wy - ws, width: ws * 2, height: ws * 2), cornerRadius: 8), with: .color(.white))
            ctx.fill(Path(roundedRect: CGRect(x: wx - ws + 6, y: wy - ws + 6, width: ws * 2 - 12, height: ws * 2 - 12), cornerRadius: 4), with: .color(act == .sleep ? C(0x2a3560) : C(0xbfe3ea)))
            if act == .sleep { ctx.fill(ellipsePath(wx + ws * 0.3, wy - ws * 0.3, ws * 0.28, ws * 0.28), with: .color(C(0xf4ecc8))) }
            var cr = Path(); cr.move(to: CGPoint(x: wx, y: wy - ws)); cr.addLine(to: CGPoint(x: wx, y: wy + ws)); cr.move(to: CGPoint(x: wx - ws, y: wy)); cr.addLine(to: CGPoint(x: wx + ws, y: wy))
            ctx.stroke(cr, with: .color(.white), lineWidth: 5)
        }
        ctx.fill(Path(CGRect(x: -BLEED, y: floorY, width: W + BLEED * 2, height: H + BLEED)), with: .color(bathroom ? C(0xb8d4d8) : C(0xd9b98a)))
        ctx.fill(Path(CGRect(x: -BLEED, y: floorY, width: W + BLEED * 2, height: 6)), with: .color(.white.opacity(0.35)))

        var g = ctx
        g.translateBy(x: ax, y: ay)
        let d = Pen(g: g, k: R)
        let happy = doneT >= 0, bob = happy ? -abs(sin(doneT * 7)) * 0.06 * max(0, 1 - doneT / 2) : 0
        switch act {
        case .teeth: g.volume(box(1.5), light: 0.8, soft: 0.3) { head(Pen(g: $0, k: R), 0, -0.15 + bob, 1.12, mouth: -1, shut: happy) }; teeth(d, bob)
        case .face: g.volume(box(1.5), light: 0.8, soft: 0.3) { head(Pen(g: $0, k: R), 0, bob, 1.0, mouth: 0, shut: phase == 0 && !happy || happy) }; dirt(d, mud: true)
        case .hair: g.volume(box(1.5), light: 0.8, soft: 0.3) { head(Pen(g: $0, k: R), 0, 0.1 + bob, 0.95, mouth: 0, shut: happy) }; hair(d, bob)
        case .hands: hands(g)
        case .bath: bath(g, bob)
        case .dress: dress(g, bob)
        case .eat: eat(g, bob)
        case .tidy: tidy(ctx)
        case .sleep: sleep(g)
        }

        // 아래 쟁반과 화살표
        let ty = H - trayH
        ctx.fill(Path(roundedRect: CGRect(x: 10, y: ty + 8, width: W - 20, height: trayH - 16), cornerRadius: 20), with: .color(C(0xb58a58)))
        ctx.fill(Path(roundedRect: CGRect(x: 10, y: ty + 4, width: W - 20, height: trayH - 16), cornerRadius: 20), with: .color(.maple))
        for s in [-1.0, 1.0] {
            let c = arrow(s)
            ctx.fill(ellipsePath(c.x, c.y + 3, 24, 24), with: .color(C(0xb58a58))); ctx.fill(ellipsePath(c.x, c.y, 24, 24), with: .color(.cream))
            var ch = Path(); ch.move(to: CGPoint(x: c.x - s * 4, y: c.y - 9)); ch.addLine(to: CGPoint(x: c.x + s * 6, y: c.y)); ch.addLine(to: CGPoint(x: c.x - s * 4, y: c.y + 9))
            ctx.stroke(ch, with: .color(.ink.opacity(0.75)), style: StrokeStyle(lineWidth: 4.5, lineCap: .round, lineJoin: .round))
        }
        // 지금 몇 번째 일인지
        let n = Act.allCases.count
        for i in 0..<n { ctx.fill(ellipsePath(W / 2 + (Double(i) - Double(n - 1) / 2) * 16, ty - 10, i == act.rawValue ? 5 : 3.2, i == act.rawValue ? 5 : 3.2), with: .color(.ink.opacity(i == act.rawValue ? 0.6 : 0.25))) }

        // 도구·물건
        let ps = clamp(trayH * 0.34, 28, 46)
        for (i, p) in pieces.enumerated() where !(p.done && (act == .eat || act == .tidy)) {
            let held = grabs.values.contains { $0.i == i } || picked == i
            if picked == i {   // 고른 도구의 빈 자리(여기를 누르면 내려놓는다)
                ctx.stroke(ellipsePath(p.hx, p.hy, ps * 0.95, ps * 0.95), with: .color(.white.opacity(0.7 + 0.3 * sin(T * 5))), style: StrokeStyle(lineWidth: 3.5, dash: [7, 7]))
            }
            let dim = scrubs && i != phase && doneT < 0
            guard !(p.done && act != .eat && act != .tidy) else { continue }   // 입힌 옷·덮은 이불은 곰 쪽에서 그린다
            var c = ctx
            c.translateBy(x: p.x, y: p.y)
            if dim { c.opacity = 0.35 }
            if !held, !dim, doneT < 0, (scrubs || act != .tidy) { c.translateBy(x: 0, y: sin(T * 3 + Double(i)) * 2.5) }
            c.volume(CGRect(x: -ps * 1.2, y: -ps * 1.2, width: ps * 2.4, height: ps * 2.4), soft: 0.5) { piece($0, p.kind, ps * (held ? 1.2 : 1)) }
        }
        for b in bits {
            let o = clamp(1 - b.t / b.life, 0, 1)
            switch b.kind {
            case 1: ctx.fill(ellipsePath(b.x, b.y, 7, 7), with: .color(.white.opacity(0.9 * o))); ctx.stroke(ellipsePath(b.x, b.y, 7, 7), with: .color(C(0xbfe3ea, o)), lineWidth: 1)
            case 2: var s = ctx; s.translateBy(x: b.x, y: b.y); Pen(g: s, k: 12 + b.t * 10).star(0, 0, 1, b.c.opacity(o), b.t * 3)
            default: ctx.fill(ellipsePath(b.x, b.y, 4, 5), with: .color(b.c.opacity(o)))
            }
        }
    }

    private func box(_ r: Double) -> CGRect { CGRect(x: -R * r, y: -R * r, width: R * r * 2, height: R * r * 2) }

    /// 아기 곰 얼굴. mouth: -1 그리지 않음, 0 다문 입, 0…1 벌린 입
    private func head(_ d: Pen, _ x: Double, _ y: Double, _ s: Double, mouth: Double, shut: Bool) {
        let fur = C(0xb9865a), tan = C(0xe6cba8)
        for sg in [-1.0, 1.0] { d.e(x + sg * 0.72 * s, y - 0.72 * s, 0.3 * s, 0.3 * s, fur); d.e(x + sg * 0.72 * s, y - 0.72 * s, 0.16 * s, 0.16 * s, C(0xe9a6a0)) }
        d.e(x, y, s, 0.92 * s, fur)
        if mouth >= 0 { d.e(x, y + 0.36 * s, 0.48 * s, 0.38 * s, tan) }
        d.e(x, y + (mouth < 0 ? -0.02 : 0.16) * s, 0.13 * s, 0.09 * s, .ink)
        let ey = y + (mouth < 0 ? -0.36 : -0.16) * s
        for sg in [-1.0, 1.0] {
            if shut { d.l([(x + sg * 0.38 * s - 0.1 * s, ey), (x + sg * 0.38 * s, ey - 0.07 * s), (x + sg * 0.38 * s + 0.1 * s, ey)], .ink, 0.045 * s) }
            else { d.e(x + sg * 0.38 * s, ey, 0.085 * s, 0.1 * s, .ink); d.e(x + sg * 0.38 * s - 0.03 * s, ey - 0.04 * s, 0.03 * s, 0.03 * s, .white) }
            d.e(x + sg * 0.6 * s, ey + 0.2 * s, 0.13 * s, 0.08 * s, C(0xe9867a, 0.45))
        }
        if mouth > 0 { d.e(x, y + 0.5 * s, 0.2 * s, (0.06 + 0.16 * mouth) * s, C(0x8a2f2f)) } else if mouth == 0 { d.smile(x, y + 0.42 * s, 0.14 * s) }
    }

    private func teeth(_ d: Pen, _ bob: Double) {
        d.r(-0.6, 0.12 + bob, 1.2, 0.66, 0.26, C(0x8a2f2f)); d.e(0, 0.7 + bob, 0.34, 0.1, C(0xe9867a))
        for s in spots {
            let dirty = phase == 0 ? s.amt : 0
            d.r(s.x - 0.105, s.y - 0.12 + bob, 0.21, 0.24, 0.06, Color(red: 0.99 - 0.08 * dirty, green: 0.97 - 0.2 * dirty, blue: 0.93 - 0.5 * dirty))
            if dirty > 0.05 { d.e(s.x + 0.03, s.y + bob, 0.05 * dirty, 0.04 * dirty, C(0x9a8a3a, 0.7)) }
            if phase == 1, s.amt > 0.05 { for j in 0..<3 { d.e(s.x + Double(j - 1) * 0.07, s.y + sin(s.seed + Double(j)) * 0.05 + bob, 0.08 * s.amt, 0.08 * s.amt, C(0xffffff, 0.92)) } }
            if doneT >= 0 { d.star(s.x + 0.06, s.y - 0.06 + bob, 0.05 + 0.03 * sin(T * 6 + s.seed), .white, T) }
        }
    }

    /// 얼굴·몸에 묻은 것: 처음엔 흙(또는 세균), 다음엔 거품
    private func dirt(_ d: Pen, mud: Bool) {
        for s in spots where s.amt > 0.03 {
            if phase == 0 {
                if mud { d.e(s.x, s.y, 0.2 * s.amt, 0.15 * s.amt, C(0x6a4a30, 0.85), s.seed); d.e(s.x + 0.12, s.y + 0.1, 0.08 * s.amt, 0.06 * s.amt, C(0x6a4a30, 0.85)) }
                else {   // 세균: 꼬물거리는 초록 녀석
                    let w = sin(T * 5 + s.seed) * 0.03
                    d.e(s.x + w, s.y, 0.15 * s.amt, 0.13 * s.amt, C(0x8fbf5a)); d.eyes(s.x + w, s.y - 0.02, 0.05 * s.amt, 0.03 * s.amt)
                    for a in [0.5, 2.0, 3.6, 5.2] { d.l([(s.x + w + cos(a) * 0.14 * s.amt, s.y + sin(a) * 0.12 * s.amt), (s.x + w + cos(a) * 0.22 * s.amt, s.y + sin(a) * 0.2 * s.amt)], C(0x6f9a4a), 0.03) }
                }
            } else {
                for j in 0..<4 { let a = Double(j) * 1.6 + s.seed; d.e(s.x + cos(a) * 0.1, s.y + sin(a) * 0.08, 0.11 * s.amt, 0.11 * s.amt, C(0xffffff, 0.92)) }
            }
        }
    }

    private func hair(_ d: Pen, _ bob: Double) {
        for s in spots {
            let a = atan2(s.x, -s.y), mess = s.amt * sin(s.seed * 3 + 1) * 1.1
            let b = d.turned(s.x, s.y + 0.1 + bob, a + mess)
            b.e(0, -0.18, 0.1, 0.24 + 0.06 * s.amt, C(0x8a5a36)); b.e(0.03, -0.24, 0.04, 0.12, C(0xa8744a))
        }
    }

    private func hands(_ g: GraphicsContext) {
        let fur = C(0xb9865a), pad = C(0xe9a6a0)
        g.volume(box(1.6), light: 0.8, soft: 0.3) { l in
            let d = Pen(g: l, k: R)
            for sg in [-1.0, 1.0] {
                d.r(sg * 0.62 - 0.26, 0.5, 0.52, 1.4, 0.2, fur)
                d.e(sg * 0.62, 0.1, 0.52, 0.5, fur)
                for (fx, fy) in [(-0.34, -0.36), (-0.12, -0.48), (0.12, -0.48), (0.34, -0.36)] { d.e(sg * 0.62 + fx, 0.1 + fy, 0.15, 0.17, fur); d.e(sg * 0.62 + fx, 0.1 + fy, 0.08, 0.09, pad) }
                d.e(sg * 0.62, 0.18, 0.26, 0.22, pad)
            }
        }
        dirt(Pen(g: g, k: R), mud: false)
        if doneT >= 0 { let d = Pen(g: g, k: R); for sg in [-1.0, 1.0] { d.star(sg * 0.9, -0.5, 0.1 + 0.03 * sin(T * 6), .white, T) } }
    }

    private func bath(_ g: GraphicsContext, _ bob: Double) {
        let d = Pen(g: g, k: R)
        g.volume(box(1.7), light: 0.8, soft: 0.3) { l in
            let p = Pen(g: l, k: R)
            p.e(0, 0.95, 1.05, 0.6, C(0xb9865a))
            for sg in [-1.0, 1.0] { p.e(sg * 0.95, 0.72, 0.24, 0.3, C(0xb9865a)) }
            head(p, 0, -0.15 + bob, 0.85, mouth: 0, shut: doneT >= 0)
        }
        dirt(d, mud: true)
        // 욕조(앞)
        d.r(-1.55, 0.95, 3.1, 1.0, 0.4, .white); d.r(-1.65, 0.86, 3.3, 0.2, 0.1, C(0xf4f8fa))
        for (x, s) in [(-1.2, 0.2), (-0.85, 0.15), (1.15, 0.18), (0.8, 0.13), (0.3, 0.12)] { d.e(x, 0.86, s, s, C(0xffffff, 0.95)) }
        d.e(1.2, 0.72, 0.16, 0.12, C(0xf2c94c)); d.e(1.32, 0.6, 0.09, 0.09, C(0xf2c94c)); d.p([(1.4, 0.6), (1.5, 0.63), (1.4, 0.66)], C(0xf28a3a))
    }

    private func dress(_ g: GraphicsContext, _ bob: Double) {
        g.volume(box(1.9), light: 0.8, soft: 0.3) { l in
            let d = Pen(g: l, k: R)
            let fur = C(0xb9865a)
            for sg in [-1.0, 1.0] { d.r(sg * 0.2 - 0.14, 0.5, 0.28, 0.75, 0.12, fur); d.e(sg * 0.2, 1.24, 0.2, 0.1, C(0x9a6a44)); d.r(sg * 0.52 - 0.1, -0.4, 0.2, 0.7, 0.1, fur) }
            d.e(0, 0.1, 0.48, 0.6, fur); d.e(0, 0.18, 0.28, 0.36, C(0xe6cba8))
            head(d, 0, -0.95 + bob, 0.5, mouth: 0, shut: doneT >= 0)
            for p in pieces where p.done { wear(d, p.kind, bob) }
        }
        // 어디에 입히는지 알려 주는 점선 자리
        let d = Pen(g: g, k: R)
        for p in pieces where !p.done { d.g.stroke(ellipsePath(p.tx - ax, p.ty - ay, R * 0.2, R * 0.2), with: .color(.white.opacity(0.5 + 0.3 * sin(T * 4))), style: StrokeStyle(lineWidth: 2.5, dash: [6, 6])) }
    }

    private func wear(_ d: Pen, _ kind: Int, _ bob: Double) {
        switch kind {
        case 10: d.dome(0, -1.3 + bob, 0.4, 0.34, .coral); d.r(-0.5, -1.34 + bob, 0.7, 0.1, 0.05, C(0xc9644f)); d.e(0, -1.64 + bob, 0.07, 0.07, .cream)
        case 11:
            d.r(-0.5, -0.42, 1.0, 0.72, 0.16, .sky)
            for sg in [-1.0, 1.0] { d.r(sg * 0.52 - 0.13, -0.42, 0.26, 0.42, 0.1, .sky) }
            d.star(0, -0.08, 0.14, C(0xf2c94c))
        case 12: d.r(-0.4, 0.26, 0.8, 0.4, 0.1, C(0x5f8050)); for sg in [-1.0, 1.0] { d.r(sg * 0.2 - 0.17, 0.5, 0.34, 0.5, 0.08, C(0x5f8050)) }
        default: for sg in [-1.0, 1.0] { d.r(sg * 0.22 - 0.2, 1.12, 0.42, 0.22, 0.1, .coral); d.r(sg * 0.22 - 0.2, 1.26, 0.42, 0.08, 0.03, .cream) }
        }
    }

    private func eat(_ g: GraphicsContext, _ bob: Double) {
        let near = pieces.enumerated().contains { i, p in grabs.values.contains { $0.i == i } && hypot(p.x - p.tx, p.y - p.ty) < R * 1.1 }
        let open = chew < 0.6 ? abs(sin(chew * 16)) * 0.5 : near ? 1 : 0
        g.volume(box(1.6), light: 0.8, soft: 0.3) { l in
            let d = Pen(g: l, k: R)
            d.e(0, 1.25, 0.9, 0.6, C(0xb9865a)); d.p([(-0.5, 0.85), (0.5, 0.85), (0.36, 1.5), (-0.36, 1.5)], .cream); d.e(0, 1.15, 0.12, 0.12, .coral)
            head(d, 0, bob, 1.0, mouth: open, shut: chew < 0.6 || doneT >= 0)
        }
        let d = Pen(g: g, k: R)
        d.r(-2.2, 1.45, 4.4, 0.2, 0.08, C(0xb58a58)); d.e(0, 1.42, 0.7, 0.12, .white); d.e(0, 1.42, 0.5, 0.07, C(0xeef3f5))
    }

    private func tidy(_ ctx: GraphicsContext) {
        guard let t = pieces.first else { return }
        let bw = u * 0.2, n = pieces.filter { $0.done }.count
        var g = ctx
        g.translateBy(x: t.tx, y: t.ty)
        // 깔개
        ctx.fill(ellipsePath(W * 0.36, (H - trayH) * 0.78, W * 0.34, (H - trayH) * 0.1), with: .color(C(0xe9a6a0, 0.5)))
        g.volume(CGRect(x: -bw * 1.2, y: -bw * 1.2, width: bw * 2.4, height: bw * 2.4), soft: 0.4) { l in
            let d = Pen(g: l, k: bw)
            d.r(-0.8, -0.35, 1.6, 1.05, 0.1, .sky); d.r(-0.9, -0.45, 1.8, 0.24, 0.08, C(0x4f8298))
            for i in 0..<n { d.e(-0.5 + Double(i) * 0.25, -0.52, 0.16, 0.14, [Color.coral, .mustard, .sage, .cream, .plum][i]) }   // 담긴 장난감이 살짝 보인다
            d.star(0, 0.2, 0.26, C(0xf2c94c))
        }
        if doneT < 0 { ctx.stroke(ellipsePath(t.tx, t.ty - bw * 0.6, bw * 0.55, bw * 0.2), with: .color(.white.opacity(0.5 + 0.3 * sin(T * 4))), style: StrokeStyle(lineWidth: 2.5, dash: [6, 6])) }
    }

    private func sleep(_ g: GraphicsContext) {
        let asleep = doneT >= 0, d0 = Pen(g: g, k: R)
        d0.r(-1.55, 0.25, 3.1, 0.5, 0.1, C(0x8a5c36)); d0.r(-1.65, -0.75, 0.3, 1.5, 0.1, C(0x8a5c36)); d0.r(1.35, -0.1, 0.3, 0.85, 0.1, C(0x8a5c36))
        d0.r(-1.4, -0.02, 2.8, 0.36, 0.14, C(0xfbf6ea)); d0.e(-0.75, -0.1, 0.5, 0.2, .white)
        g.volume(box(1.8), light: 0.8, soft: 0.3) { l in
            let d = Pen(g: l, k: R)
            d.e(0.35, -0.02, 0.85, 0.3, C(0xb9865a))
            head(d, -0.75, -0.35, 0.42, mouth: 0, shut: asleep || pieces.filter { $0.done }.count >= 2)
            for p in pieces where p.done {
                switch p.kind {
                case 40: d.p([(-1.1, -0.66), (-0.4, -0.66), (-0.5, -1.1 + sin(T * 2) * 0.02)], .plum); d.e(-0.5, -1.1, 0.07, 0.07, .cream); d.r(-1.12, -0.7, 0.74, 0.1, 0.05, .cream)
                case 41: d.e(0.02, -0.22, 0.2, 0.22, C(0xd9b68a)); d.e(0.02, -0.5, 0.16, 0.15, C(0xd9b68a)); for s in [-1.0, 1.0] { d.e(0.02 + s * 0.13, -0.62, 0.06, 0.06, C(0xd9b68a)) }; d.eyes(0.02, -0.52, 0.06, 0.02)
                default: d.r(-0.35, -0.3, 1.7, 0.62, 0.2, .sky); d.r(-0.35, -0.3, 1.7, 0.16, 0.08, .cream); for (x, y) in [(0.1, 0.0), (0.6, 0.12), (1.0, -0.02)] { d.star(x, y, 0.09, C(0xf2c94c)) }
                }
            }
        }
        for p in pieces where !p.done { g.stroke(ellipsePath(p.tx - ax, p.ty - ay, R * 0.2, R * 0.2), with: .color(.white.opacity(0.5 + 0.3 * sin(T * 4))), style: StrokeStyle(lineWidth: 2.5, dash: [6, 6])) }
        if asleep {
            let dark = min(0.5, doneT * 0.4)
            g.fill(Path(CGRect(x: -W, y: -H, width: W * 2, height: H * 2)), with: .color(C(0x1b2647, dark)))
            for j in 0..<3 { let k = (T * 0.4 + Double(j) * 0.33).truncatingRemainder(dividingBy: 1); d0.l([(-0.5 + k * 0.5, -0.9 - k * 0.8), (-0.3 + k * 0.5, -0.9 - k * 0.8), (-0.5 + k * 0.5, -0.7 - k * 0.8), (-0.3 + k * 0.5, -0.7 - k * 0.8)], C(0xffffff, 1 - k), 0.04) }
        }
    }

    /// 도구와 물건(쟁반 위, 손에 든 것)
    private func piece(_ g: GraphicsContext, _ kind: Int, _ k: Double) {
        let d = Pen(g: g, k: k)
        switch kind {
        case 0: let b = d.turned(0, 0, -0.6); b.r(-1.0, -0.1, 1.5, 0.2, 0.1, .sky); b.r(0.4, -0.16, 0.6, 0.32, 0.08, .white); for x in [0.48, 0.62, 0.76, 0.9] { b.r(x - 0.04, -0.44, 0.08, 0.3, 0.03, C(0xbfe3ea)) }
        case 1: d.p([(-0.5, -0.7), (0.5, -0.7), (0.4, 0.7), (-0.4, 0.7)], C(0xbfe3ea)); d.p([(-0.46, -0.3), (0.46, -0.3), (0.4, 0.7), (-0.4, 0.7)], C(0x7fb5c4)); d.e(0, -0.7, 0.5, 0.1, .white)
        case 2: d.r(-0.8, -0.5, 1.6, 1.0, 0.3, C(0xf2c94c)); for (x, y) in [(-0.4, -0.2), (0.2, -0.25), (0.45, 0.2), (-0.2, 0.2)] { d.e(x, y, 0.1, 0.08, C(0xd9a92e)) }
        case 3: d.r(-0.7, -0.8, 1.4, 1.6, 0.12, .coral); for y in [-0.5, 0.45] { d.r(-0.7, y, 1.4, 0.14, 0, .cream) }
        case 4: d.r(-0.9, -0.5, 1.8, 0.3, 0.1, .plum); for j in 0..<8 { d.r(-0.82 + Double(j) * 0.22, -0.25, 0.1, 0.7, 0.04, .plum) }
        case 5: d.r(-0.75, -0.4, 1.5, 0.8, 0.36, C(0xf0b8c4)); d.e(-0.25, -0.15, 0.3, 0.1, C(0xffffff, 0.6)); d.e(0.6, -0.5, 0.16, 0.16, C(0xffffff, 0.9)); d.e(0.82, -0.3, 0.1, 0.1, C(0xffffff, 0.9))
        case 6: d.r(-0.2, -1.0, 0.4, 0.5, 0.08, C(0x9aa3ab)); d.r(-0.6, -1.0, 0.6, 0.24, 0.1, C(0x9aa3ab)); d.p([(-0.12, -0.45), (0.12, -0.45), (0.2, 0.9), (-0.2, 0.9)], C(0x7fc0e0, 0.85))
        case 7: d.l([(0.6, 0.8), (0.6, -0.5), (0.0, -0.7)], C(0x9aa3ab), 0.16); d.p([(-0.5, -0.5), (0.3, -0.9), (0.4, -0.6), (-0.3, -0.2)], C(0x7f8a92)); for j in 0..<3 { d.l([(-0.3 + Double(j) * 0.2, -0.3), (-0.5 + Double(j) * 0.2, 0.5)], C(0x7fc0e0), 0.06) }
        case 10: d.dome(0, 0.3, 0.8, 0.7, .coral); d.r(-1.0, 0.22, 1.4, 0.2, 0.1, C(0xc9644f)); d.e(0, -0.4, 0.14, 0.14, .cream)
        case 11: d.r(-0.6, -0.6, 1.2, 1.2, 0.16, .sky); for s in [-1.0, 1.0] { d.r(s * 0.75 - 0.22, -0.6, 0.44, 0.6, 0.12, .sky) }; d.star(0, 0, 0.3, C(0xf2c94c))
        case 12: d.r(-0.6, -0.7, 1.2, 0.6, 0.1, C(0x5f8050)); for s in [-1.0, 1.0] { d.r(s * 0.32 - 0.26, -0.3, 0.52, 1.0, 0.1, C(0x5f8050)) }
        case 13: for s in [-1.0, 1.0] { d.r(s * 0.5 - 0.42, -0.2, 0.84, 0.5, 0.2, .coral); d.r(s * 0.5 - 0.42, 0.16, 0.84, 0.16, 0.05, .cream) }
        case 20: d.e(0, 0, 0.85, 0.5, C(0xd9a05a)); d.e(-0.1, -0.1, 0.62, 0.3, C(0xe6b876)); for x in [-0.4, 0.0, 0.4] { d.l([(x - 0.1, -0.3), (x + 0.1, 0.05)], C(0xb07a3c), 0.07) }
        case 21: d.p([(-0.3, -0.5), (0.3, -0.5), (0, 0.9)], C(0xf28a3a)); for a in [-0.4, 0.0, 0.4] { d.e(sin(a) * 0.3, -0.75, 0.11, 0.3, C(0x5fbf7a), a) }
        case 22: d.r(-0.14, 0, 0.28, 0.8, 0.08, C(0x8fd39a)); for (x, y, s) in [(-0.4, -0.2, 0.36), (0.4, -0.2, 0.36), (0.0, -0.5, 0.44), (0.0, -0.1, 0.36)] { d.e(x, y, s, s * 0.9, C(0x4fa873)) }
        case 23: d.e(-0.2, 0.05, 0.5, 0.62, .coral); d.e(0.2, 0.05, 0.5, 0.62, .coral); d.l([(0, -0.45), (0.06, -0.85)], .walnut, 0.08); d.e(0.3, -0.75, 0.24, 0.11, C(0x5fbf7a), -0.5)
        case 24: d.p([(-0.45, -0.6), (0.45, -0.6), (0.38, 0.8), (-0.38, 0.8)], C(0xcfe3e6)); d.p([(-0.43, -0.3), (0.43, -0.3), (0.38, 0.8), (-0.38, 0.8)], .white); d.e(0, -0.6, 0.45, 0.09, .white)
        case 30: Things.draw(g.shifted(0, k * 0.6), .ball, k: k, a: 0, on: false, t: 0)
        case 31: d.r(-0.7, -0.7, 1.4, 1.4, 0.14, C(0x8fbf7a)); d.r(-0.7, -0.7, 1.4, 0.3, 0.14, C(0xa8d090)); d.star(0, 0.1, 0.3, .cream)
        case 32: Things.draw(g.shifted(0, k * 0.6), .car, k: k * 0.85, a: 0, on: false, t: 0)
        case 33: Things.draw(g.shifted(0, k * 0.5), .duck, k: k, a: 0, on: false, t: 0)
        case 34: d.star(0, 0, 0.85, C(0xf2c94c)); d.eyes(0, -0.05, 0.18, 0.07); d.smile(0, 0.12, 0.1)
        case 40: d.p([(-0.7, 0.5), (0.7, 0.5), (0.3, -0.8)], .plum); d.r(-0.8, 0.4, 1.6, 0.24, 0.1, .cream); d.e(0.3, -0.8, 0.16, 0.16, .cream)
        case 41: d.e(0, 0.3, 0.5, 0.55, C(0xd9b68a)); d.e(0, -0.4, 0.42, 0.4, C(0xd9b68a)); for s in [-1.0, 1.0] { d.e(s * 0.34, -0.72, 0.15, 0.15, C(0xd9b68a)) }; d.eyes(0, -0.45, 0.15, 0.05); d.e(0, -0.3, 0.06, 0.05, .ink)
        default: d.r(-0.95, -0.6, 1.9, 1.2, 0.2, .sky); d.r(-0.95, -0.6, 1.9, 0.3, 0.14, .cream); for (x, y) in [(-0.4, 0.1), (0.3, 0.25), (0.5, -0.1)] { d.star(x, y, 0.16, C(0xf2c94c)) }
        }
    }

    // MARK: 손가락

    func touch(_ id: Int, _ phase: TouchPhase, _ pt: CGPoint) {
        switch phase {
        case .began:
            if let s = [-1.0, 1.0].first(where: { hypot(pt.x - arrow($0).x, pt.y - arrow($0).y) < 40 }) { go(Int(s)); return }
            guard doneT < 0 else { return }
            if scrubs, self.phase < pieces.count {
                let i = self.phase, p = pieces[i]
                if hypot(Double(pt.x) - p.hx, Double(pt.y) - p.hy) < 56 {   // 쟁반의 도구 자리: 고르기/내려놓기(끌면 그대로 쓴다)
                    trayTaps[id] = (pt, picked == i)
                    picked = i
                    grabs[id] = Grab(i: i, dx: 0, dy: -26, last: pt)
                    S.tick(3); Haptic.buzz(4)
                    return
                }
                if picked == i, Double(pt.y) < H - trayH {   // 든 도구로 바로 문지른다
                    grabs[id] = Grab(i: i, dx: 0, dy: -26, last: pt)
                    pieces[i].x = Double(pt.x); pieces[i].y = Double(pt.y) - 26
                    return
                }
            }
            var best: Int?, bd = 70.0
            for (i, p) in pieces.enumerated() where !p.done && !(scrubs && i != self.phase) && !grabs.values.contains(where: { $0.i == i }) {
                let dd = hypot(Double(pt.x) - p.x, Double(pt.y) - p.y)
                if dd < bd { bd = dd; best = i }
            }
            guard let i = best else { return }
            grabs[id] = Grab(i: i, dx: pieces[i].x - Double(pt.x), dy: pieces[i].y - Double(pt.y) - 26, last: pt)   // 손가락에 가리지 않게 조금 위로
            S.tick(3); Haptic.buzz(4)
        case .moved:
            guard var g = grabs[id] else { return }
            if let t = trayTaps[id], hypot(pt.x - t.start.x, pt.y - t.start.y) > 14 { trayTaps[id] = nil }
            let moved = hypot(Double(pt.x - g.last.x), Double(pt.y - g.last.y))
            g.last = pt; grabs[id] = g
            pieces[g.i].x = Double(pt.x) + g.dx; pieces[g.i].y = Double(pt.y) + g.dy
            if scrubs { scrub(pieces[g.i].x, pieces[g.i].y, moved) }
        case .ended:
            if let t = trayTaps.removeValue(forKey: id), t.was { picked = nil; S.pop() }   // 든 도구를 다시 톡: 내려놓기
            guard let g = grabs.removeValue(forKey: id), !scrubs else { return }
            let p = pieces[g.i]
            guard hypot(p.x - p.tx, p.y - p.ty) < R * (act == .tidy ? 0.9 : 0.75) else { return }
            pieces[g.i].done = true; pieces[g.i].x = p.tx; pieces[g.i].y = p.ty
            if act == .eat { chew = 0; S.crunch(0.8); for j in 0..<5 { bits.append(Bit(kind: 0, x: p.tx, y: p.ty, vx: Double(j - 2) * 50, vy: -120, life: 0.5, c: C(0xe6b876))) } }
            else { S.pop(); S.wood(PENTA[(g.i * 2 + 3) % PENTA.count], 0.7) }
            Haptic.buzz(8)
            if pieces.allSatisfy({ $0.done }) { finish() }
        }
    }

    /// 도구를 문지른 만큼 가까운 자리가 깨끗해진다
    private func scrub(_ x: Double, _ y: Double, _ moved: Double) {
        guard doneT < 0, moved > 0 else { return }
        var any = false
        for i in spots.indices where spots[i].amt > 0 {
            let sx = ax + spots[i].x * R, sy = ay + spots[i].y * R
            guard hypot(x - sx, y - sy) < R * 0.36 else { continue }
            spots[i].amt = max(0, spots[i].amt - moved / (R * 2.2)); any = true
            if spots[i].amt == 0 { S.glass(PENTA[(i + 3) % PENTA.count] * 2, 0.35); Haptic.buzz(5) }
        }
        guard any else { return }
        scrubAcc += moved
        if scrubAcc > 26 {
            scrubAcc = 0
            let wet = tools[phase] == 1 || tools[phase] == 6 || tools[phase] == 7
            if wet { S.drop(900 + Double.random(in: 0...500), 0.25) } else { S.squish(0.25) }
            bits.append(Bit(kind: wet ? 0 : 1, x: x + Double.random(in: -12...12), y: y + Double.random(in: -12...12), vx: Double.random(in: -40...40), vy: wet ? 40 : -30, life: wet ? 0.6 : 1.0, c: C(0x7fc0e0)))
        }
        if spots.allSatisfy({ $0.amt <= 0 }) {
            if phase + 1 < tools.count {   // 다음 도구로: 비눗거품을 헹군다
                phase += 1; grabs = [:]; picked = nil; trayTaps = [:]
                for i in spots.indices { spots[i].amt = 1 }
                S.pop(); S.glass(PENTA[5], 0.5)
            } else { finish() }
        }
    }
}

private extension GraphicsContext {
    func shifted(_ x: Double, _ y: Double) -> GraphicsContext { var c = self; c.translateBy(x: x, y: y); return c }
}

struct RoutineToy: View {
    @ObservedObject var model: RoutineModel

    var body: some View {
        ToyCanvas(model: model)
            .accessibilityElement()
            .accessibilityLabel("우리 집. 이 닦기, 세수, 옷 입기 같은 하루 일을 아기 곰과 함께 해요.")
    }
}
