import SwiftUI
import QuartzCore

private func C(_ h: UInt32, _ o: Double = 1) -> Color { Color(hex: h, opacity: o) }

/// 우리 집 — 아기 곰과 함께하는 하루의 기본. 이 닦기, 세수, 머리 빗기, 옷 입기, 밥 먹기, 손 씻기, 장난감 정리, 목욕, 잠자기.
/// 문지르는 일(칫솔·스펀지·빗…)과 가져다 놓는 일(옷·음식·장난감…) 두 가지 손놀림으로 이루어진다.
/// 하나를 마치면 반짝이고 다음 일로 넘어간다. 아래 화살표로 골라 갈 수도 있다.
/// 곰은 어느 일에서나 같은 얼굴(RoutineArt.swift의 Bear)이고, 일마다 그 일에 맞는 방(욕실·침실·부엌·놀이방)에 있다.
final class RoutineModel: ObservableObject, ToyModel {
    enum Act: Int, CaseIterable { case teeth, face, hair, dress, eat, hands, tidy, bath, sleep }
    private struct Spot { var x: Double, y: Double; var amt = 1.0; var seed: Double }
    /// 도구(문지르는 일) 또는 물건(가져다 놓는 일). t는 제자리에 놓인 뒤 지난 시간, (fx, fy)는 손을 뗀 곳
    private struct Piece { var kind: Int; var x = 0.0, y = 0.0, hx = 0.0, hy = 0.0, tx = 0.0, ty = 0.0; var done = false; var t = 9.0, fx = 0.0, fy = 0.0 }
    private struct Grab { var i: Int; var dx: Double, dy: Double; var last: CGPoint }

    private(set) var act = Act.teeth
    private var phase = 0
    private var spots: [Spot] = []
    private var pieces: [Piece] = []
    private var sparks = Sparks()
    private var grabs: [Int: Grab] = [:]
    private var W = 0.0, H = 0.0, T = 0.0, last = 0.0
    private var doneT = -1.0, scrubAcc = 0.0, chew = 9.0, giggle = 9.0, cheer = 9.0
    private var gaze = CGPoint.zero
    private var laid = CGSize.zero
    /// 골라 둔 도구: 쟁반에서 톡 누르면 손에 들고, 다시 누르면 내려놓는다. 든 채로 곰을 문지르면 된다(끌어다 써도 된다).
    private var picked: Int?
    private var trayTaps: [Int: (start: CGPoint, was: Bool)] = [:]
    private var rolls = Rolls()   // 화면이 돌면 화살표 단추와 도구 · 물건이 굴러서 제자리를 찾는다
    private static let env = ProcessInfo.processInfo.environment

    // MARK: 자리 잡기

    private var u: Double { min(W, H) }
    private var wide: Bool { W > H }
    private var trayH: Double { clamp(u * 0.2, 84, 130) }
    /// 쟁반은 손이 닿는 폭까지만(아이패드에서 끝에서 끝까지 늘어나지 않게)
    /// (가로로 든 전화에서는 쟁반 오른쪽에 쪽 점을 세로로 세울 자리를 남긴다)
    private var trayW: Double { min(W - (low ? 76 : 20), 720) }
    /// 놀이 칸의 위·아래 끝. 가로로 든 전화는 홈 손잡이가 왼쪽에 있어 위를 비울 필요가 없고, 낮은 화면을 아껴 쓴다.
    private var low: Bool { wide && H < 500 }
    private var top: Double { low ? 8 : max(H * 0.09, 34) }
    private var bot: Double { H - trayH - 20 }
    private var SH: Double { bot - top }
    /// 일마다 그림이 차지하는 틀: 가로 몫, 기준점 위·아래 길이(R 단위), 크기 한도(아이패드에서도 손에 맞는 크기)
    private var frame: (w: Double, up: Double, down: Double, cap: Double) {
        switch act {
        case .teeth, .face: return (0.4, 1.15, low ? 1.42 : 1.75, 200)
        case .eat: return (0.4, 1.15, low ? 1.62 : 1.75, 200)
        case .hair: return (0.39, 1.42, low ? 1.3 : 1.6, 195)
        case .hands: return (0.31, 1.5, 1.6, 185)
        case .dress: return (0.38, 3.1, 0.4, 175)
        case .bath: return (0.26, 1.35, 2.05, 160)
        case .sleep: return (0.275, 1.65, 2.15, 160)
        case .tidy: return (0.2, 1, 1, 130)
        }
    }
    private var R: Double { let f = frame; return min(W * f.w, SH / (f.up + f.down), f.cap) }
    private var ax: Double { W / 2 }
    private var ay: Double { let f = frame; return top + (SH - (f.up + f.down) * R) * (act == .hands ? 0.6 : 0.72) + f.up * R }
    /// 문지르는 일에서 얼굴이 놓인 곳(R 단위)과 크기. 자국 자리는 얼굴 단위로 적는다.
    private var headC: (y: Double, s: Double) {
        switch act {
        case .hair: return (0.12, 0.95)
        case .bath: return (-0.45, 0.8)
        case .hands: return (0, 1)
        default: return (0, 1)
        }
    }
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
    // 놀이방(정리): 바닥이 시작되는 높이, 놀이 폭, 상자 크기
    private var tidyFloor: Double { top + SH * 0.4 }
    private var tidyW: Double { min(W, 860) }
    private var boxK: Double { clamp(u * 0.2, 74, 120) }

    func go(_ d: Int) {
        let n = Act.allCases.count
        act = Act(rawValue: (act.rawValue + d + n) % n) ?? .teeth
        setup(); S.tick(act.rawValue); Haptic.buzz(5)
    }

    private func arrow(_ d: Double) -> CGPoint { CGPoint(x: W / 2 + d * (trayW / 2 - 28), y: H - trayH / 2) }
    private func slot(_ i: Int, _ n: Int) -> (Double, Double) {
        let x0 = W / 2 - trayW / 2 + 74, x1 = W / 2 + trayW / 2 - 74
        return (x0 + (x1 - x0) * (Double(i) + 0.5) / Double(n), H - trayH / 2)
    }
    private func spotPt(_ s: Spot) -> CGPoint {
        let h = headC
        return CGPoint(x: ax + s.x * h.s * R, y: ay + (h.y + s.y * h.s) * R)
    }

    private func setup() {
        phase = 0; doneT = -1; sparks = Sparks(); grabs = [:]; chew = 9; picked = nil; trayTaps = [:]; giggle = 9; cheer = 9
        func sp(_ pts: [(Double, Double)]) -> [Spot] { pts.enumerated().map { Spot(x: $1.0, y: $1.1, seed: Double($0) * 1.7 + 0.4) } }
        switch act {
        case .teeth: spots = sp([(-0.375, 0.27), (-0.125, 0.27), (0.125, 0.27), (0.375, 0.27), (-0.315, 0.61), (-0.105, 0.61), (0.105, 0.61), (0.315, 0.61)])
        case .face: spots = sp([(-0.5, -0.54), (0.42, -0.58), (-0.72, 0.2), (0.72, 0.14), (0.0, -0.6), (-0.1, 0.66)])
        case .hair: spots = sp((0..<7).map { let a = -0.72 + Double($0) * 0.24; return (sin(a) * 0.92, -cos(a) * 0.84) })
        case .hands: spots = sp([(-0.98, -0.12), (-0.56, -0.16), (-0.76, 0.34), (-0.74, 0.68), (0.98, -0.12), (0.56, -0.16), (0.76, 0.34), (0.74, 0.68)])
        case .bath: spots = sp([(0.0, -0.66), (-0.66, 0.18), (0.68, 0.14), (0.0, 1.08), (-1.31, 1.78), (1.31, 1.78), (0.5, 0.95)])
        default: spots = []
        }
        // 물건: (종류, 가야 할 곳) — 곳은 기준점에서 R 단위
        var items: [(Int, Double, Double)] = []
        switch act {
        case .dress: items = [(10, 0, -2.6), (11, 0, -1.1), (12, 0, -0.55), (13, 0, -0.1)]                 // 모자, 윗옷, 바지, 신발
        case .eat: items = [(20, 0, 0.42), (21, 0, 0.42), (22, 0, 0.42), (23, 0, 0.42), (24, 0, 0.42)]     // 빵, 당근, 브로콜리, 사과, 우유
        case .tidy: items = [(30, 0, 0), (31, 0, 0), (32, 0, 0), (33, 0, 0), (34, 0, 0)]                    // 공, 블록, 자동차, 오리, 별
        case .sleep: items = [(40, 0, -0.75), (41, 0.82, 0.6), (42, 0, 1.2)]                                // 잠옷 모자, 토끼 인형, 이불
        default: break
        }
        let kinds = scrubs ? tools : items.map { $0.0 }
        pieces = kinds.enumerated().map { i, kd in
            var p = Piece(kind: kd)
            let h = slot(i, kinds.count)
            p.hx = h.0; p.hy = h.1
            if act == .tidy {   // 장난감은 바닥에 흩어져 있고, 상자로 간다
                let f = [(0.1, 0.62), (0.3, 0.86), (0.5, 0.56), (0.32, 0.36), (0.56, 0.9)][i]
                let fh = bot - tidyFloor
                p.hx = W / 2 + (f.0 - 0.5) * tidyW; p.hy = tidyFloor + fh * f.1
                p.tx = min(W / 2 + 0.31 * tidyW, W - boxK * 1.12); p.ty = tidyFloor + fh * 0.42
            } else if !scrubs { p.tx = ax + items[i].1 * R; p.ty = ay + items[i].2 * R }
            p.x = p.hx; p.y = p.hy
            return p
        }
    }

    func tick(_ date: Date, _ size: CGSize) {
        W = Double(size.width); H = Double(size.height)
        if laid != size {
            laid = size
            if pieces.isEmpty, let a = Int(Self.env["JOMUL_HOME"] ?? ""), let v = Act(rawValue: a) { act = v }
            setup()
            if Self.env["JOMUL_HOME_DONE"] != nil { for i in spots.indices { spots[i].amt = 0 }; for i in pieces.indices where !scrubs { pieces[i].done = true }; phase = max(0, tools.count - 1); doneT = 0.5 }
            // (확인용) JOMUL_HOME_STEP=a 하다 만 모습, b 두 번째 도구로 넘어간 모습
            if let st = Self.env["JOMUL_HOME_STEP"] {
                if scrubs {
                    if st == "b", tools.count > 1 { phase = 1; for i in spots.indices { spots[i].amt = i % 3 == 0 ? 0.4 : 1 } } else { for i in spots.indices { spots[i].amt = [1, 0.55, 0.15, 0, 0.8][i % 5] } }
                    picked = phase; pieces[phase].x = ax + R * 0.7; pieces[phase].y = ay + R * 0.3; giggle = st == "b" ? 9 : 0.1
                } else {
                    let n = pieces.count / 2
                    for i in 0..<n { pieces[i].done = true }
                    if st == "a" { grabs[-1] = Grab(i: n, dx: 0, dy: 0, last: .zero); pieces[n].x = pieces[n].tx + R * 0.5; pieces[n].y = pieces[n].ty + R * 0.1 }
                }
            }
        }
        let now = date.timeIntervalSinceReferenceDate, dt = last == 0 ? 0 : min(0.04, now - last)
        last = now; T += dt; chew += dt; cheer += dt
        rolls.track(size, dt, [arrow(-1), arrow(1)] + pieces.map { CGPoint(x: $0.x, y: $0.y) }, r: clamp(trayH * 0.34, 28, 46))
        if Self.env["JOMUL_HOME_STEP"] == nil { giggle += dt }
        sparks.tick(dt)
        for i in pieces.indices {
            pieces[i].t += dt
            if !grabs.values.contains(where: { $0.i == i }) && !pieces[i].done && picked != i {
                pieces[i].x += (pieces[i].hx - pieces[i].x) * min(1, dt * 12); pieces[i].y += (pieces[i].hy - pieces[i].y) * min(1, dt * 12)
            }
        }
        // 곰은 손에 든 것을 눈으로 따라간다
        var want = CGPoint.zero
        if let i = held, doneT < 0 {
            let p = pieces[i], hy = act == .dress ? ay - 2 * R : act == .tidy ? tidyFloor : ay
            let hx = act == .tidy ? W / 2 - 0.3 * tidyW : ax
            if p.y < H - trayH || picked != i || !grabs.isEmpty { want = CGPoint(x: clamp((p.x - hx) / (R * 1.6), -1, 1), y: clamp((p.y - hy) / (R * 1.6), -1, 1)) }
        }
        gaze.x += (want.x - gaze.x) * min(1, dt * 6); gaze.y += (want.y - gaze.y) * min(1, dt * 6)
        // 샤워기를 들고 있으면 물줄기가 쏟아진다
        if act == .bath, phase == 1, doneT < 0, let g = grabs.values.first, Int(T * 30) != Int((T - dt) * 30) {
            let p = pieces[g.i]
            sparks.add(3, p.x - 14 + Double.random(in: -10...10), p.y + 16, vx: Double.random(in: -50...10), vy: 120, life: 0.55, c: C(0x6fbfe6), size: 0.9)
        }
        if doneT >= 0 {
            doneT += dt
            if Int(doneT * 5) != Int((doneT - dt) * 5), doneT < 2.2 {
                let c = cheerAt
                sparks.add(0, c.x + Double.random(in: -1.4...1.4) * R, c.y + Double.random(in: -1.2...0.6) * R, vy: -40, life: 0.9, c: [Color.mustard, .coral, .sky, .white][Int.random(in: 0...3)], size: 1.2)
            }
            if doneT > 3.4, Self.env["JOMUL_HOME_DONE"] == nil { go(1) }   // 다음 일로
        }
    }

    /// 지금 손에 든 조각
    private var held: Int? { grabs.values.first?.i ?? picked }
    private var cheerAt: CGPoint {
        switch act {
        case .dress: return CGPoint(x: ax, y: ay - 1.6 * R)
        case .tidy: return CGPoint(x: pieces.first?.tx ?? ax, y: (pieces.first?.ty ?? ay) - boxK)
        default: return CGPoint(x: ax, y: ay)
        }
    }

    private func finish() {
        guard doneT < 0 else { return }
        doneT = 0
        let c = cheerAt
        Cheer.win(&sparks, c.x, c.y - R * 0.3, xp: 10)
    }

    // MARK: 표정과 몸짓

    /// 지금 곰의 표정: 가만히 있을 땐 깜빡이고 귀를 쫑긋, 문지르면 간지러워하고, 마치면 활짝 웃는다
    private func face(_ mouth: Int = 0) -> BearLook {
        var f = BearLook()
        f.mouth = mouth; f.look = gaze
        let c = (T + 2).truncatingRemainder(dividingBy: 5.3)
        f.ear = c < 0.5 ? sin(c * 26) * (1 - c / 0.5) : 0
        if doneT >= 0 { f.eyes = 1; f.brow = 1; f.ear = sin(doneT * 14) * max(0, 1 - doneT / 1.5); if mouth == 0 { f.mouth = 1 } }
        else if giggle < 0.4 { f.eyes = 2; f.brow = 0.5; if mouth == 0 { f.mouth = 1 } }
        else if (T + 1.5).truncatingRemainder(dividingBy: 3.7) < 0.13 { f.eyes = 3 }
        return f
    }
    /// 숨 쉬며 오르내림 + 마쳤을 때 폴짝(R 단위)
    private var bob: Double { sin(T * 1.8) * 0.012 - (doneT >= 0 ? abs(sin(doneT * 7)) * 0.09 * max(0, 1 - doneT / 2) : 0) }
    private var breathe: Double { 1 + sin(T * 1.8) * 0.012 }
    /// 도구 쪽으로 갸웃 + 간지러워 까딱까딱
    private var tilt: Double { Double(gaze.x) * 0.06 + (giggle < 0.4 && doneT < 0 ? sin(giggle * 40) * 0.035 : 0) + (doneT >= 0 ? sin(doneT * 7) * 0.05 * max(0, 1 - doneT / 2) : 0) }

    // MARK: 그리기

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        room(ctx)
        var g = ctx
        g.translateBy(x: ax, y: ay)
        switch act {
        case .teeth: teeth(g)
        case .face: washFace(g)
        case .hair: hair(g)
        case .hands: hands(g)
        case .bath: bath(g)
        case .dress: dress(g)
        case .eat: eat(g)
        case .tidy: tidy(ctx)
        case .sleep: sleep(g)
        }

        // 아래 쟁반과 화살표
        let ty = H - trayH, tx = W / 2 - trayW / 2
        ctx.fill(Path(roundedRect: CGRect(x: tx, y: ty + 9, width: trayW, height: trayH - 16), cornerRadius: 22), with: .color(C(0xb58a58)))
        ctx.fill(Path(roundedRect: CGRect(x: tx, y: ty + 4, width: trayW, height: trayH - 16), cornerRadius: 22), with: .color(.maple))
        ctx.fill(Path(roundedRect: CGRect(x: tx + 8, y: ty + 9, width: trayW - 16, height: 5), cornerRadius: 2.5), with: .color(.white.opacity(0.35)))
        for s in [-1.0, 1.0] {
            let c = arrow(s), ctx = rolls.on(ctx, s < 0 ? 0 : 1)
            ctx.fill(ellipsePath(c.x, c.y + 3, 24, 24), with: .color(C(0xb58a58))); ctx.fill(ellipsePath(c.x, c.y, 24, 24), with: .color(.cream))
            var ch = Path(); ch.move(to: CGPoint(x: c.x - s * 4, y: c.y - 9)); ch.addLine(to: CGPoint(x: c.x + s * 6, y: c.y)); ch.addLine(to: CGPoint(x: c.x - s * 4, y: c.y + 9))
            ctx.stroke(ch, with: .color(.ink.opacity(0.75)), style: StrokeStyle(lineWidth: 4.5, lineCap: .round, lineJoin: .round))
        }
        // 지금 몇 번째 일인지
        let n = Act.allCases.count
        for i in 0..<n {
            // 가로로 든 전화는 쟁반 위가 곧 그림(접시·욕조 발)이라, 점을 쟁반 오른쪽 옆에 세로로 세운다
            let on = i == act.rawValue, off = Double(i) - Double(n - 1) / 2
            let x = low ? tx + trayW + (W - tx - trayW) / 2 : W / 2 + off * 16, y = low ? H - trayH / 2 - 2 + off * min(8.6, (trayH - 14) / Double(n)) : ty - 10, k = low ? 0.82 : 1.0
            ctx.fill(ellipsePath(x, y, (on ? 6.5 : 4.2) * k, (on ? 6.5 : 4.2) * k), with: .color(.white.opacity(0.75)))
            ctx.fill(ellipsePath(x, y, (on ? 5 : 3.2) * k, (on ? 5 : 3.2) * k), with: .color(on ? Color.coral : .ink.opacity(0.35)))
        }

        // 도구·물건
        let ps = clamp(trayH * 0.34, 28, 46)
        for (i, p) in pieces.enumerated() where !p.done {
            let held = grabs.values.contains { $0.i == i } || picked == i
            if picked == i {   // 고른 도구의 빈 자리(여기를 누르면 내려놓는다): 은은히 빛나는 자리
                let r = ps * (1.15 + 0.1 * sin(T * 5))
                ctx.fill(ellipsePath(p.hx, p.hy, r, r), with: .radialGradient(Gradient(colors: [.white.opacity(0.85), .white.opacity(0)]), center: CGPoint(x: p.hx, y: p.hy), startRadius: r * 0.35, endRadius: r))
            }
            let dim = scrubs && i != phase && doneT < 0
            var c = held ? ctx : rolls.on(ctx, i + 2)             // 손에 든 것은 구르지 않는다
            c.translateBy(x: p.x, y: p.y)
            if dim { c.opacity = 0.35 }
            if !held, !dim, doneT < 0 { c.translateBy(x: 0, y: -abs(sin(T * 3 + Double(i) * 0.9)) * (act == .tidy ? 5 : 3)) }
            if held, scrubs, giggle < 0.3 { c.rotate(by: .radians(sin(T * 30) * 0.12)) }
            let k = ps * (held ? 1.2 : 1)
            if act == .tidy, !held { c.fill(ellipsePath(0, k * 0.85, k * 0.8, k * 0.16), with: .color(.black.opacity(0.12))) }
            c.volume(CGRect(x: -ps * 1.3, y: -ps * 1.3, width: ps * 2.6, height: ps * 2.6), soft: 0.5) { RoutineIcon.draw($0, p.kind, k, t: T) }
        }
        sparks.draw(ctx)
    }

    private func box(_ r: Double) -> CGRect { CGRect(x: -R * r, y: -R * r, width: R * r * 2, height: R * r * 2) }

    // MARK: 방

    /// 벽에 거는 것들이 들어갈 칸: 주인공 양옆과 머리 위의 빈 벽을 나눈다. 넓은 화면일수록 칸이 많아 방이 풍성해진다.
    private func wallCells(half: Double, heroTop: Double, wallBot: Double) -> [CGRect] {
        var cells: [CGRect] = []
        let side = ax - half - 16
        if side >= 120 {
            let cols = max(1, min(2, Int(side / 230))), rows = max(1, min(3, Int((wallBot - top) / 250)))
            let cw = side / Double(cols), chh = (wallBot - top) / Double(rows)
            for r in 0..<rows { for c in 0..<cols { for s in [-1.0, 1.0] {
                let x = s < 0 ? ax - half - 16 - Double(c + 1) * cw : ax + half + 16 + Double(c) * cw
                cells.append(CGRect(x: x, y: top + Double(r) * chh, width: cw, height: chh))
            } } }
            if heroTop - top >= 150 { cells.append(CGRect(x: ax - half, y: top, width: half * 2, height: heroTop - top)) }
        } else if heroTop - top >= 70 {
            for i in 0..<2 { cells.append(CGRect(x: Double(i) * W / 2, y: top, width: W / 2, height: heroTop - top)) }
        }
        return cells
    }
    /// 칸마다 소품 하나씩: 0 창, 1 선반(욕실), 2 수건, 3 거울, 4 액자(해), 5 액자(꽃), 6 액자(무지개), 7 시계, 8 선반(부엌), 9 선반(놀이방), 10 밤 창
    private func hang(_ ctx: GraphicsContext, _ cells: [CGRect], _ items: [Int]) {
        for (i, r) in cells.enumerated() where i < items.count {
            let s = clamp(min(r.width, r.height) * 0.27, 20, 62)
            ctx.volume(r, soft: 0.4) { l in
                let d = Pen(g: l.shiftedBy(r.midX, r.midY), k: s)
                switch items[i] {
                case 0: Prop.window(d, night: false, t: T, curtain: act == .eat ? .coral : act == .tidy ? .mustard : nil)
                case 10: Prop.window(d, night: true, t: T, curtain: .plum)
                case 1: Prop.shelf(d.moved(0, 0.3), 0)
                case 2: Prop.towel(d.moved(0, -0.75), act == .bath ? .mustard : .coral)
                case 3: Prop.mirror(d)
                case 4, 5, 6: Prop.picture(d.moved(0, 0, 1.2), items[i] - 4)
                case 7: Prop.clock(d.moved(0, 0, 1.1), T)
                case 8: Prop.shelf(d.moved(0, 0.3), 1)
                case 99: break
                default: Prop.shelf(d.moved(0, 0.3), 2)
                }
            }
        }
    }

    private func room(_ ctx: GraphicsContext) {
        let all = CGRect(x: -BLEED, y: -BLEED, width: W + BLEED * 2, height: H + BLEED * 2)
        let step = clamp(u * 0.11, 40, 64)
        switch act {
        case .teeth, .face, .hair, .hands:
            let cy = ay + (act == .hands ? 1.12 : 1.3) * R
            let wainY = min(cy - R * 0.9, top + (cy - top) * 0.62)
            Prop.tiles(ctx, W, wainY: wainY, toY: cy, step: step)
            hang(ctx, wallCells(half: R * 1.25, heroTop: ay - frame.up * R, wallBot: wainY - top > 300 ? wainY - step * 0.3 : cy - R * 0.2), act == .hands ? [3, 2, 1, 0, 5, 4] : act == .hair ? [0, 1, 2, 4, 3, 6] : [1, 2, 0, 3, 5, 4])
        case .bath:
            let fy = ay + 1.55 * R
            Prop.tiles(ctx, W, wainY: top + (fy - top) * 0.42, toY: fy, step: step)
            ctx.fill(Path(CGRect(x: -BLEED, y: fy, width: W + BLEED * 2, height: H + BLEED - fy)), with: .color(C(0x8fc8c6)))
            var x = -BLEED, col = 0
            while x < W + BLEED {   // 바닥 타일: 엇갈린 두 줄
                for row in 0..<8 where (row + col) % 2 == 0 { ctx.fill(Path(CGRect(x: x, y: fy + Double(row) * step * 0.5, width: step, height: step * 0.5)), with: .color(C(0xa2d4d2))) }
                x += step; col += 1
            }
            ctx.fill(Path(CGRect(x: -BLEED, y: fy, width: W + BLEED * 2, height: 5)), with: .color(.white.opacity(0.5)))
            hang(ctx, wallCells(half: R * 1.75, heroTop: ay - frame.up * R, wallBot: fy - R * 0.3), [0, 2, 1, 3, 6, 4])
        case .eat:
            ctx.fill(Path(all), with: .color(C(0xfbe7bd)))
            Prop.stripes(ctx, W, y0: -BLEED, y1: H, step: step * 0.9, c: C(0xffffff, 0.28))
            hang(ctx, wallCells(half: R * 1.25, heroTop: ay - frame.up * R, wallBot: ay + R), [0, 8, 7, 5, 4, 6])
        case .dress:
            let fy = ay - 0.42 * R
            ctx.fill(Path(all), with: .color(C(0xf7e3cf)))
            Prop.dots(ctx, W, y0: -BLEED * 0.3, y1: fy, step: step * 0.9, c: C(0xffffff, 0.6))
            ctx.fill(Path(CGRect(x: -BLEED, y: fy - step * 0.3, width: W + BLEED * 2, height: step * 0.3)), with: .color(.white))
            Prop.planks(ctx, W, H, y: fy, step: step * 0.55, base: C(0xdcb786), line: C(0xc99a62, 0.6))
            let closet = ax - R * 1.3 > 200, ck = clamp(R * 0.7, 60, 120)
            hang(ctx, wallCells(half: R * 1.15, heroTop: ay - frame.up * R, wallBot: fy - step * 0.5), closet ? [0, 6, 99, 7, 99, 9] : [0, 6, 5, 7, 4, 9])
            let rw = min(R * 1.6, W * 0.46)
            ctx.fill(ellipsePath(ax, ay, rw, R * 0.34), with: .color(C(0xc94a38))); ctx.fill(ellipsePath(ax, ay - 3, rw, R * 0.33), with: .color(.coral))
            ctx.stroke(ellipsePath(ax, ay - 3, rw * 0.82, R * 0.25), with: .color(.cream), style: StrokeStyle(lineWidth: R * 0.045, dash: [R * 0.12, R * 0.1]))
            if closet { wardrobe(ctx, max(ck * 1.5 + (low ? 70 : 12), ax - R * 1.3 - min(ax - R * 1.3, 420) * 0.5), fy + R * 0.12, ck) }
        case .tidy:
            let fy = tidyFloor
            ctx.fill(Path(all), with: .color(C(0xd3ebf3)))
            Prop.dots(ctx, W, y0: -BLEED * 0.3, y1: fy, step: step * 0.9, c: C(0xffffff, 0.65))
            ctx.fill(Path(CGRect(x: -BLEED, y: fy - step * 0.3, width: W + BLEED * 2, height: step * 0.3)), with: .color(.white))
            Prop.planks(ctx, W, H, y: fy, step: step * 0.55, base: C(0xe6c48f), line: C(0xc99a62, 0.55))
            Prop.bunting(ctx, -20, W + 20, top + 6, sag: clamp(SH * 0.03, 8, 30), n: max(7, Int(W / 60)), s: clamp(u * 0.06, 22, 36), t: T)
            let wallH = fy - step * 0.3 - top - 30, n = max(2, min(5, Int(W / 250)))
            var cells: [CGRect] = []
            for i in 0..<n { cells.append(CGRect(x: W * Double(i) / Double(n), y: top + 30, width: W / Double(n), height: wallH)) }
            hang(ctx, cells, [9, 0, 6, 5, 7])
            let rw = min(tidyW * 0.46, 420), rc = CGPoint(x: W / 2 - tidyW * 0.08, y: fy + (bot - fy) * 0.62)
            ctx.fill(ellipsePath(rc.x, rc.y + 4, rw, (bot - fy) * 0.36), with: .color(C(0x3a9a84))); ctx.fill(ellipsePath(rc.x, rc.y, rw, (bot - fy) * 0.36), with: .color(.sage))
            ctx.stroke(ellipsePath(rc.x, rc.y, rw * 0.8, (bot - fy) * 0.27), with: .color(C(0xf4ecdc, 0.8)), style: StrokeStyle(lineWidth: 5, dash: [14, 10]))
            ctx.fill(ellipsePath(rc.x, rc.y, rw * 0.45, (bot - fy) * 0.14), with: .color(C(0xffffff, 0.16)))
        case .sleep:
            let fy = ay + 0.7 * R
            ctx.fill(Path(all), with: .color(C(0x7f88bf)))
            Prop.dots(ctx, W, y0: -BLEED * 0.3, y1: fy, step: step * 0.9, c: C(0xffffff, 0.16))
            ctx.fill(Path(CGRect(x: -BLEED, y: fy - step * 0.3, width: W + BLEED * 2, height: step * 0.3)), with: .color(C(0xdfe2f2)))
            Prop.planks(ctx, W, H, y: fy, step: step * 0.55, base: C(0xb89468), line: C(0x9a7850, 0.6))
            hang(ctx, wallCells(half: R * 1.7, heroTop: ay - frame.up * R, wallBot: fy - step * 0.4), ax - R * 1.9 > 150 ? [10, 6, 5, 99, 4] : [99, 10])
            ctx.fill(ellipsePath(ax, ay + 2.0 * R, R * 2.1, R * 0.42), with: .color(C(0x8a70c0))); ctx.fill(ellipsePath(ax, ay + 2.0 * R - 3, R * 2.1, R * 0.41), with: .color(.plum))
        }
    }

    /// 세면대 장(앞쪽): 흰 상판과 서랍, 그 위의 작은 살림
    private func vanity(_ ctx: GraphicsContext, _ cy: Double, props: Bool = true) {
        ctx.fill(Path(CGRect(x: -BLEED, y: cy, width: W + BLEED * 2, height: H + BLEED - cy)), with: .color(C(0x5fb0a4)))
        let dw = clamp(R * 1.2, 120, 230)
        var x = ax - dw * 4.5
        while x < W + BLEED {
            ctx.fill(Path(roundedRect: CGRect(x: x + 9, y: cy + R * 0.34, width: dw - 18, height: H), cornerRadius: 12), with: .color(C(0x6fbdb1)))
            ctx.fill(ellipsePath(x + dw / 2, cy + R * 0.34 + 26, 7, 7), with: .color(.cream))
            x += dw
        }
        ctx.fill(Path(CGRect(x: -BLEED, y: cy + R * 0.16, width: W + BLEED * 2, height: R * 0.07)), with: .color(C(0x3a9a84, 0.55)))
        ctx.fill(Path(CGRect(x: -BLEED, y: cy - R * 0.02, width: W + BLEED * 2, height: R * 0.2)), with: .color(C(0xfbf6ea)))
        ctx.fill(Path(CGRect(x: -BLEED, y: cy - R * 0.02, width: W + BLEED * 2, height: R * 0.05)), with: .color(.white))
        guard props else { return }
        // 상판 위: 양치 컵, 비누, (넓으면) 오리와 화분
        let off = min(W / 2 - R * 0.34, R * 1.62), k = R * 0.2
        ctx.volume(CGRect(x: 0, y: cy - R, width: W, height: R), soft: 0.4) { l in
            let a = Pen(g: l.shiftedBy(ax - off, cy - R * 0.02), k: k)
            a.l([(-0.2, -1.0), (-0.42, -1.9)], .coral, 0.16); a.l([(0.2, -1.0), (0.46, -1.8)], .sage, 0.16); a.r(-0.6, -2.12, 0.3, 0.36, 0.08, .white)
            a.p([(-0.6, -1.3), (0.6, -1.3), (0.5, 0), (-0.5, 0)], .mustard); a.r(-0.6, -0.72, 1.2, 0.2, 0, C(0xffffff, 0.6))
            let b = Pen(g: l.shiftedBy(ax + off, cy - R * 0.02), k: k)
            b.r(-0.7, -0.22, 1.4, 0.22, 0.1, .sky); b.r(-0.5, -0.62, 1.0, 0.46, 0.2, C(0xf6b4c4)); b.e(-0.15, -0.5, 0.2, 0.06, C(0xffffff, 0.7))
            if W / 2 > R * 2.6 {
                Prop.duck(Pen(g: l.shiftedBy(ax + R * 2.3, cy - R * 0.02), k: k * 1.1))
                Prop.plant(Pen(g: l.shiftedBy(ax - R * 2.35, cy - R * 0.02), k: k * 1.5))
            }
        }
    }

    /// 옷장(넓은 화면의 침실)
    private func wardrobe(_ ctx: GraphicsContext, _ x: Double, _ y: Double, _ k: Double) {
        Backdrops.shadow(ctx, x, y, k * 1.3)
        ctx.volume(CGRect(x: x - k * 1.3, y: y - k * 3.4, width: k * 2.6, height: k * 3.4), soft: 0.4) { l in
            let d = Pen(g: l.shiftedBy(x, y), k: k)
            for s in [-1.0, 1.0] { d.r(s * 0.95 - 0.1, -0.2, 0.2, 0.2, 0.05, .walnut) }
            d.r(-1.15, -3.2, 2.3, 3.05, 0.14, C(0xc99a62)); d.r(-1.22, -3.3, 2.44, 0.22, 0.08, .beech)
            d.r(-1.02, -3.0, 0.98, 1.9, 0.08, C(0x8a6238)); d.r(0.04, -3.0, 0.98, 1.9, 0.08, .beech)
            d.l([(-0.95, -2.8), (-0.1, -2.8)], .walnut, 0.05)
            for (j, c) in [Color.coral, .mustard, .sky].enumerated() { let hx = -0.8 + Double(j) * 0.28; d.r(hx - 0.11, -2.78, 0.22, 1.1 + Double(j % 2) * 0.25, 0.06, c) }
            d.e(0.2, -2.05, 0.06, 0.06, .walnut)
            d.r(-1.02, -0.98, 2.0, 0.7, 0.08, .beech); d.e(-0.3, -0.63, 0.06, 0.06, .walnut); d.e(0.3, -0.63, 0.06, 0.06, .walnut)
        }
    }

    // MARK: 문지르는 일

    /// 얼굴 붓(갸웃·까딱이 들어간)
    private func headPen(_ l: GraphicsContext) -> Pen {
        let h = headC
        return Pen(g: Pen(g: l, k: R).turned(0, h.y + bob, tilt).g, k: R * h.s)
    }
    /// 자국 하나의 지금 모습: 처음 도구에서는 때가 줄고 거품이 늘고, 다음 도구에서는 거품이 준다
    private func state(_ s: Spot) -> (dirt: Double, foam: Double) {
        if doneT >= 0 { return (0, 0) }
        if tools.count == 1 { return (s.amt, 0) }
        return phase == 0 ? (s.amt, 1 - s.amt) : (0, s.amt)
    }

    private func teeth(_ g: GraphicsContext) {
        var f = face(3); f.big = true
        g.volume(box(2.2), light: 0.8, soft: 0.3) { l in
            Bear.bust(Pen(g: l, k: R), breathe: breathe)
            let d = headPen(l)
            Bear.head(d, f)
            // 활짝 벌린 입: 윗니 넷, 아랫니 넷, 분홍 혀
            let k = d.k, w = 0.6, y0 = 0.1, y1 = 0.8
            var m = Path()
            m.move(to: CGPoint(x: (-w + 0.1) * k, y: y0 * k)); m.addLine(to: CGPoint(x: (w - 0.1) * k, y: y0 * k))
            m.addQuadCurve(to: CGPoint(x: w * k, y: (y0 + 0.1) * k), control: CGPoint(x: w * k, y: y0 * k))
            m.addCurve(to: CGPoint(x: 0, y: y1 * k), control1: CGPoint(x: w * k, y: (y0 + 0.52) * k), control2: CGPoint(x: 0.44 * k, y: y1 * k))
            m.addCurve(to: CGPoint(x: -w * k, y: (y0 + 0.1) * k), control1: CGPoint(x: -0.44 * k, y: y1 * k), control2: CGPoint(x: -w * k, y: (y0 + 0.52) * k))
            m.addQuadCurve(to: CGPoint(x: (-w + 0.1) * k, y: y0 * k), control: CGPoint(x: -w * k, y: y0 * k))
            d.g.stroke(m, with: .color(Bear.tanD), lineWidth: 0.07 * k)
            d.g.fill(m, with: .color(C(0xa8404c)))
            let c = d.clipped(m)
            c.e(0, 0.42, 0.46, 0.2, C(0x8a2f3e)); c.e(0, 0.66, 0.42, 0.26, C(0xf58f8f)); c.e(0, 0.56, 0.24, 0.08, C(0xf9a8a4))
            for (i, s) in spots.enumerated() {
                let st = state(s), topRow = i < 4
                let tw = topRow ? 0.235 : 0.2, th = topRow ? 0.27 : 0.34, tyy = topRow ? 0.13 : 0.53
                let col = Color(red: 1 - 0.02 * st.dirt, green: 1 - 0.07 * st.dirt, blue: 1 - 0.3 * st.dirt)
                c.r(s.x - tw / 2, tyy + 0.02, tw, th, 0.085, C(0xd8dfe6)); c.r(s.x - tw / 2, tyy, tw, th - 0.02, 0.085, col)
                if st.dirt > 0.05 {
                    c.e(s.x - 0.02 + sin(s.seed) * 0.03, tyy + 0.13, 0.055 * st.dirt, 0.04 * st.dirt, C(0xe6c45a, 0.6), s.seed)
                } else { c.r(s.x - tw * 0.3, tyy + 0.06, tw * 0.16, th * 0.4, 0.03, C(0xffffff, 0.9)) }
            }
            c.r(-w, y0 - 0.02, w * 2, 0.1, 0.04, C(0xf2a0a0))
            if doneT >= 0 {   // 깨끗해진 이를 훑고 지나가는 빛
                let sw = (doneT * 0.9).truncatingRemainder(dividingBy: 1.6) * 2.2 - 1.2
                c.p([(sw, 0), (sw + 0.16, 0), (sw - 0.1, 0.9), (sw - 0.26, 0.9)], C(0xffffff, 0.7))
            }
            for (i, s) in spots.enumerated() {
                let st = state(s), yy = i < 4 ? 0.27 : 0.6
                if (i == 1 || i == 6), st.dirt > 0.02 { d.germ(s.x, yy - 0.02, 0.085 * min(1, st.dirt * 2.5), i == 1 ? C(0x8fcf6a) : .plum, T + s.seed) }
                d.foam(s.x, yy, 0.085 * st.foam, s.seed)
            }
            if doneT >= 0 { for (i, s) in spots.enumerated() where i % 3 == 0 { d.twinkle(s.x + 0.05, (i < 4 ? 0.24 : 0.58), 0.09 + 0.04 * sin(T * 6 + s.seed), .white, T) } }
        }
        vanity(g.shiftedBy(-ax, -ay), ay + 1.3 * R)
        floaters(g)
    }

    /// 문지르는 동안 둥실 떠오르는 비눗방울(거품이 많을수록 많다)
    private func floaters(_ g: GraphicsContext) {
        guard doneT < 0, !spots.isEmpty else { return }
        let lvl = spots.reduce(0) { $0 + state($1).foam } / Double(spots.count)
        let d = Pen(g: g, k: R), n = Int(lvl * 9)
        for j in 0..<n {
            let ph = (T * 0.22 + Double(j) * 0.37).truncatingRemainder(dividingBy: 1)
            let s = spots[j % spots.count], p = spotPt(s)
            d.bubble((p.x - ax) / R + sin(T * 1.3 + Double(j) * 2) * 0.12 + (Double(j % 3) - 1) * 0.2, (p.y - ay) / R - ph * 1.1, 0.05 + 0.035 * Double(j % 3), sin(ph * .pi))
        }
    }

    private func washFace(_ g: GraphicsContext) {
        var f = face()
        let dirty = phase == 0 && doneT < 0 && spots.contains { $0.amt > 0.5 }
        if dirty, giggle >= 0.4 { f.brow = -0.8 }
        g.volume(box(2.2), light: 0.8, soft: 0.3) { l in
            Bear.bust(Pen(g: l, k: R), breathe: breathe)
            let d = headPen(l)
            Bear.head(d, f)
            for s in spots { let st = state(s); d.mud(s.x, s.y, 0.17 * st.dirt, s.seed) }
            for s in spots { let st = state(s); d.foam(s.x, s.y, 0.15 * st.foam, s.seed) }
            if doneT >= 0 { for s in [-1.0, 1.0] { d.twinkle(s * 0.72, -0.1 + s * 0.2, 0.12 + 0.04 * sin(T * 6 + s), .white, T) } }
        }
        vanity(g.shiftedBy(-ax, -ay), ay + 1.3 * R)
        floaters(g)
    }

    private func hair(_ g: GraphicsContext) {
        let f = face()
        g.volume(box(2.2), light: 0.8, soft: 0.3) { l in
            Bear.bust(Pen(g: l, k: R), breathe: breathe)
            let d = headPen(l)
            // 뒤쪽 머리털(얼굴 뒤로 삐죽)
            for s in spots { tuft(d, s, back: true) }
            Bear.head(d, f)
            for s in spots { tuft(d, s, back: false) }
            if doneT >= 0 { d.twinkle(0.5, -1.0, 0.13 + 0.04 * sin(T * 6), .white, T); d.twinkle(-0.62, -0.86, 0.09 + 0.03 * sin(T * 5 + 1), .white, -T) }
        }
        vanity(g.shiftedBy(-ax, -ay), ay + 1.3 * R)
    }
    /// 머리털 한 가닥: 헝클어졌을 땐 제멋대로 길게 뻗고, 빗으면 한쪽으로 가지런히 눕는다
    private func tuft(_ d: Pen, _ s: Spot, back: Bool) {
        let mess = doneT >= 0 ? 0 : s.amt
        let base = atan2(s.x, -s.y), wild = sin(s.seed * 3 + 1) * 0.9 + sin(T * 2 + s.seed) * 0.05 * mess
        let ang = base * (0.4 + 0.6 * mess) + wild * mess + (1 - mess) * 0.75
        let len = 0.3 + 0.26 * mess, bx = s.x * (0.8 + 0.1 * mess), by = s.y * (0.96 + 0.06 * mess) + 0.04
        let b = d.turned(bx, by, ang), bend = 0.08 + 0.1 * mess * sin(s.seed * 5)
        if back { b.blob([(-0.16, 0.14), (-0.15, -len * 0.6), (bend - 0.08, -len * 1.18), (bend + 0.08, -len * 1.18), (0.15, -len * 0.6), (0.16, 0.14)], C(0x6a4424)) }
        else {
            b.blob([(-0.14, 0.12), (-0.13, -len * 0.5), (bend - 0.07, -len), (bend + 0.07, -len), (0.13, -len * 0.5), (0.14, 0.12)], C(0x85552f))
            b.q((-0.03, 0.0), (-0.05, -len * 0.5), (bend - 0.02, -len * 0.82), C(0xa9764a), 0.035)
        }
    }

    private func hands(_ g: GraphicsContext) {
        var f = face()
        let germy = phase == 0 && doneT < 0 && spots.contains { $0.amt > 0.5 }
        if germy, giggle >= 0.4 { f.brow = -0.7 }
        let wave = doneT >= 0 ? sin(doneT * 9) * 0.25 * max(0, 1 - doneT / 2.4) : 0
        let cy = 1.12
        g.volume(box(2.2), light: 0.8, soft: 0.3) { l in
            let d = Pen(g: l, k: R)
            d.e(0, 0.9, 0.78 * breathe, 1.05, Bear.furD); d.e(0, 0.86, 0.78 * breathe, 1.05, Bear.fur); d.e(0, 1.0, 0.48, 0.75, Bear.tan)
            Bear.head(Pen(g: d.turned(0, -0.82 + bob, tilt).g, k: R * 0.62), f)
            for s in [-1.0, 1.0] {
                d.l([(s * 0.98, 1.3), (s * 0.84, 0.66)], Bear.furD, 0.34); d.l([(s * 0.98, 1.28), (s * 0.84, 0.64)], Bear.fur, 0.3)
                Bear.paw(Pen(g: d.turned(s * 0.76, 0.26 + bob * 0.5, s * (0.1 + wave)).g, k: R * 0.46))
            }
        }
        // 세면대: 흰 대야와 수도꼭지. 헹굴 때는 물이 흐른다
        let d = Pen(g: g, k: R), run = phase == 1 || doneT >= 0
        vanity(g.shiftedBy(-ax, -ay), ay + (cy + 0.08) * R, props: false)
        g.volume(box(2.2), soft: 0.3) { l in
            let p = Pen(g: l, k: R)
            p.e(0, cy + 0.2, 1.3, 0.3, C(0xdfe9ee)); p.e(0, cy + 0.16, 1.3, 0.28, .white); p.e(0, cy + 0.18, 1.1, 0.2, C(0xdcecf2))
            if run { p.e(0, cy + 0.2, 0.98, 0.16, C(0x9fd6f0)); p.e(sin(T * 2) * 0.1, cy + 0.2, 0.5 + 0.1 * sin(T * 5), 0.07, C(0xcfeaf8)) }
            if run {
                let wob = sin(T * 18) * 0.012
                p.r(-0.055 + wob, cy - 0.26, 0.11, 0.48, 0.05, C(0x6fbfe6)); p.r(-0.02 + wob, cy - 0.26, 0.035, 0.46, 0.02, C(0xcfeaf8))
            }
            p.r(-0.09, cy - 0.3, 0.18, 0.42, 0.06, C(0x9aa8b2)); p.e(0, cy - 0.34, 0.2, 0.13, C(0xb8c4cc)); p.e(0, cy - 0.3, 0.08, 0.04, C(0x7f8a92)); p.e(-0.07, cy - 0.38, 0.06, 0.03, C(0xffffff, 0.7))
            for (s, c) in [(-1.0, Color.coral), (1.0, Color.sky)] { p.r(s * 0.36 - 0.05, cy - 0.04, 0.1, 0.16, 0.03, C(0x9aa8b2)); p.e(s * 0.36, cy - 0.07, 0.11, 0.08, c) }
        }
        let cols: [Color] = [C(0x8fcf6a), .plum, .mustard, .sky]
        for (i, s) in spots.enumerated() { let st = state(s); d.germ(s.x, s.y, 0.11 * min(1, st.dirt * 2), cols[i % 4], T + s.seed) }
        for s in spots { let st = state(s); d.foam(s.x, s.y, 0.16 * st.foam, s.seed) }
        if doneT >= 0 { for s in [-1.0, 1.0] { d.twinkle(s * 1.15, -0.25, 0.13 + 0.04 * sin(T * 6 + s), .white, T); d.twinkle(s * 0.5, 0.7, 0.08 + 0.03 * sin(T * 5 + s), .white, -T) } }
        floaters(g)
    }

    private func bath(_ g: GraphicsContext) {
        let d = Pen(g: g, k: R), f = face(), h = headC
        let lvl = doneT >= 0 ? 1.0 : phase == 1 ? 1.0 : spots.reduce(0) { $0 + (1 - $1.amt) } / Double(max(1, spots.count))
        let ry = 0.82
        // 발판과 욕조 그림자, 뒤쪽 테두리와 물
        d.r(-1.3, 1.98, 2.6, 0.26, 0.12, C(0xf6b4c4)); d.r(-1.3, 1.98, 2.6, 0.08, 0.04, C(0xfad0da))
        d.e(0, 2.0, 1.75, 0.13, .black.opacity(0.12))
        for s in [-1.0, 1.0] { d.e(s * 1.12, 1.9, 0.2, 0.17, C(0xe0a81e)); d.e(s * 1.12, 1.87, 0.2, 0.16, .mustard) }
        d.e(0, ry, 1.76, 0.25, .white); d.e(0, ry + 0.01, 1.6, 0.17, C(0xcfdfe6)); d.e(0, ry + 0.05, 1.56, 0.13, C(0x8fd0ee))
        // 김
        for j in 0..<5 {
            let ph = (T * 0.16 + Double(j) * 0.21).truncatingRemainder(dividingBy: 1), x = [-1.35, 1.3, -1.0, 1.05, 1.5][j]
            d.e(x + sin(T * 0.9 + Double(j)) * 0.1, 0.6 - ph * 1.5, 0.14 + ph * 0.16, 0.12 + ph * 0.14, C(0xffffff, 0.42 * sin(ph * .pi)))
        }
        g.volume(box(2.2), light: 0.8, soft: 0.3) { l in
            let p = Pen(g: l, k: R)
            p.e(0, 0.74, 0.92 * breathe, 0.8, Bear.furD); p.e(0, 0.7, 0.92 * breathe, 0.8, Bear.fur); p.e(0, 0.86, 0.56, 0.6, Bear.tan)
            Bear.head(Pen(g: p.turned(0, h.y + bob, tilt).g, k: R * h.s), f)
        }
        let hd = Pen(g: d.turned(0, h.y + bob, tilt).g, k: R * h.s)
        for s in spots where s.y < 0.9 { hd.mud(s.x, s.y, 0.18 * state(s).dirt, s.seed) }
        for s in spots where s.y < 0.9 { hd.foam(s.x, s.y, 0.21 * state(s).foam, s.seed) }
        if doneT < 0, tools[phase] == 7 || lvl > 0.5 { hd.foam(0.1, -0.98, 0.2 * (phase == 1 ? spots[0].amt : lvl), 0.7) }   // 머리 위 거품 모자
        // 앞쪽: 물, 욕조 몸통, 테두리
        let water = d.clipped(d.rectPath(-2, ry + 0.02, 4, 1)), inner = d.ellPath(0, ry + 0.05, 1.56, 0.13)
        water.g.fill(inner, with: .color(C(0x8fd0ee, 0.92))); water.e(sin(T * 1.2) * 0.2, ry + 0.1, 0.7, 0.03, C(0xffffff, 0.5))
        g.volume(box(2.4), soft: 0.4) { l in
            let p = Pen(g: l, k: R), k = R
            var tub = Path()
            tub.move(to: CGPoint(x: -1.74 * k, y: ry * k))
            tub.addCurve(to: CGPoint(x: 1.74 * k, y: ry * k), control1: CGPoint(x: -1.66 * k, y: 2.32 * k), control2: CGPoint(x: 1.66 * k, y: 2.32 * k))
            tub.addQuadCurve(to: CGPoint(x: -1.74 * k, y: ry * k), control: CGPoint(x: 0, y: (ry + 0.5) * k))
            l.fill(tub, with: .color(.white))
            let c = p.clipped(tub)
            c.e(0, 2.2, 1.9, 0.56, C(0xdce8ee)); c.r(-2, 1.26, 4, 0.16, 0, .sky); c.r(-2, 1.46, 4, 0.05, 0, .sky)
            var rim = Path()
            rim.addEllipse(in: CGRect(x: -1.78 * k, y: (ry - 0.26) * k, width: 3.56 * k, height: 0.52 * k)); rim.addEllipse(in: CGRect(x: -1.57 * k, y: (ry - 0.1) * k, width: 3.14 * k, height: 0.3 * k))
            var fr = l; fr.clip(to: Path(CGRect(x: -2 * k, y: (ry + 0.02) * k, width: 4 * k, height: k)))
            fr.fill(rim, with: .color(C(0xf4f8fa)), style: FillStyle(eoFill: true))
        }
        // 테두리에 올린 두 손, 수도꼭지
        g.volume(box(2.4), soft: 0.3) { l in
            let p = Pen(g: l, k: R)
            for s in [-1.0, 1.0] {
                let up = doneT >= 0 ? abs(sin(doneT * 8)) * 0.2 * max(0, 1 - doneT / 2.2) : 0
                p.e(s * 1.05, 1.0 - up, 0.26, 0.21, Bear.furD); p.e(s * 1.05, 0.97 - up, 0.26, 0.2, Bear.fur)
                for j in [-1.0, 0.0, 1.0] { p.e(s * 1.05 + j * 0.13, 1.08 - up, 0.05, 0.045, Bear.furD) }
            }
            p.r(-1.72, 0.4, 0.16, 0.5, 0.06, C(0x9aa8b2)); p.r(-1.72, 0.36, 0.44, 0.16, 0.08, C(0xb8c4cc)); p.r(-1.4, 0.4, 0.12, 0.2, 0.05, C(0x9aa8b2)); p.e(-1.64, 0.3, 0.1, 0.08, .coral)
        }
        let drip = (T * 0.7).truncatingRemainder(dividingBy: 1)
        d.e(-1.34, 0.62 + drip * 0.3, 0.035, 0.05, C(0x6fbfe6, 1 - drip))
        // 손등·어깨의 자국(욕조 앞)
        for s in spots where s.y >= 0.9 { hd.mud(s.x, s.y, 0.16 * state(s).dirt, s.seed) }
        for s in spots where s.y >= 0.9 { hd.foam(s.x, s.y, 0.19 * state(s).foam, s.seed) }
        // 물 위 거품과 오리
        for (j, x) in [-1.25, -0.82, -0.4, 0.05, 0.9, 1.3].enumerated() { d.foam(x, ry + 0.16 + sin(T * 1.5 + Double(j)) * 0.01, (0.1 + 0.05 * Double(j % 2)) * (0.35 + 0.65 * lvl), Double(j) * 1.3) }
        Prop.duck(Pen(g: d.turned(0.52, ry + 0.2 + sin(T * 2.2) * 0.015, sin(T * 1.6) * 0.08).g, k: R * 0.26))
        for j in 0..<Int(2 + lvl * 7) {
            let ph = (T * 0.2 + Double(j) * 0.29).truncatingRemainder(dividingBy: 1)
            d.bubble(-1.5 + Double(j) * 0.37 + sin(T * 1.1 + Double(j) * 2) * 0.1, 0.7 - ph * (1.0 + Double(j % 3) * 0.3), 0.05 + 0.03 * Double(j % 3), sin(ph * .pi))
        }
        if doneT >= 0 { for s in [-1.0, 1.0] { d.twinkle(s * 0.95, -0.5 + s * 0.15, 0.12 + 0.04 * sin(T * 6 + s), .white, T) } }
    }

    // MARK: 가져다 놓는 일

    /// 손에 든(없으면 다음에 놓을) 물건이 갈 자리
    private var hint: Int? {
        if doneT >= 0 { return nil }
        if let g = grabs.values.first, !pieces[g.i].done { return g.i }
        return pieces.firstIndex { !$0.done }
    }
    private var pulse: Double { 0.3 + 0.14 * sin(T * 4) }

    private func dress(_ g: GraphicsContext) {
        let worn = Set(pieces.filter { $0.done }.map { $0.kind }), won = doneT >= 0
        let arm = won ? 0.42 + 2.15 * min(1, doneT * 4) + sin(doneT * 10) * 0.15 : 0.42 + sin(T * 1.8) * 0.02
        var gg = g
        gg.translateBy(x: 0, y: bob * R * 1.4)
        gg.volume(CGRect(x: -R * 1.4, y: -R * 3.2, width: R * 2.8, height: R * 3.3), light: 0.8, soft: 0.3) { l in
            Bear.standing(Pen(g: l, k: R), face(), worn: worn, arm: arm, breathe: breathe, tilt: tilt)
        }
        // 어디에 입히는지: 옷 모양이 은은하게 비친다
        if let i = hint {
            var c = gg; c.opacity = pulse + 0.1
            c.drawLayer { l in
                let d = Pen(g: l, k: R)
                Bear.garment(d, pieces[i].kind)
                if pieces[i].kind == 11 { for s in [-1.0, 1.0] { Bear.garment(d.turned(s * 0.62, -1.4, s * -arm), 14) } }
            }
        }
        // 방금 입은 옷에서 반짝
        let d = Pen(g: gg, k: R)
        for p in pieces where p.done && p.t < 0.5 { d.twinkle((p.tx - ax) / R + 0.5, (p.ty - ay) / R - 0.2, 0.2 * sin(p.t / 0.5 * .pi), .white, p.t * 4) }
    }

    private func eat(_ g: GraphicsContext) {
        let near = pieces.enumerated().contains { i, p in grabs.values.contains { $0.i == i } && hypot(p.x - p.tx, p.y - p.ty) < R * 1.2 }
        var f = face()
        if chew < 0.9, doneT < 0.2 { f.eyes = 1; f.mouth = 2; f.open = abs(sin(chew * 13)) * 0.22; f.puff = 0.6 + 0.4 * abs(sin(chew * 13)) }
        else if near { f.mouth = 2; f.open = 1; f.brow = 0.8 }
        let ty = 1.3
        g.volume(box(2.2), light: 0.8, soft: 0.3) { l in
            let d = Pen(g: l, k: R)
            Bear.bust(d, breathe: breathe)
            // 턱받이
            d.blob([(-0.58, 0.74), (0.58, 0.74), (0.74, 1.3), (0, 1.74), (-0.74, 1.3)], .coral)
            d.blob([(-0.5, 0.76), (0.5, 0.76), (0.63, 1.28), (0, 1.64), (-0.63, 1.28)], .cream)
            RoutineIcon.draw(Pen(g: l, k: R).moved(0, 1.08).g, 21, R * 0.14)
            Bear.head(headPen(l), f)
        }
        // 식탁: 체크무늬 식탁보, 접시, 숟가락과 포크를 쥔 두 손
        let d = Pen(g: g, k: R)
        g.fill(Path(CGRect(x: -W, y: ty * R, width: W * 2, height: H)), with: .color(C(0xfbf6ea)))
        var cl = g
        cl.clip(to: Path(CGRect(x: -W, y: ty * R, width: W * 2, height: H)))
        let st = R * 0.26
        var x = -ceil(W / st) * st
        while x < W { cl.fill(Path(CGRect(x: x, y: ty * R, width: st / 2, height: H)), with: .color(C(0xe8604a, 0.32))); x += st }
        var y = ty * R
        while y < H { cl.fill(Path(CGRect(x: -W, y: y, width: W * 2, height: st / 2)), with: .color(C(0xe8604a, 0.32))); y += st }
        g.fill(Path(CGRect(x: -W, y: ty * R, width: W * 2, height: R * 0.05)), with: .color(.white.opacity(0.7)))
        g.volume(box(2.2), soft: 0.4) { l in
            let p = Pen(g: l, k: R)
            p.e(0, ty + 0.3, 0.78, 0.2, C(0xd8dfe6)); p.e(0, ty + 0.27, 0.78, 0.2, .white); p.e(0, ty + 0.27, 0.56, 0.13, C(0xeef3f6))
            p.g.stroke(p.ellPath(0, ty + 0.27, 0.67, 0.165), with: .color(.sky.opacity(0.55)), lineWidth: R * 0.025)
            if W / 2 > R * 2.5 {   // 넓은 식탁: 꽃병과 컵도 놓인다
                Prop.plant(p.moved(-2.05, ty + 0.4, 0.5))
                p.r(1.85, ty + 0.02, 0.36, 0.42, 0.08, .mustard); p.r(1.85, ty + 0.02, 0.36, 0.1, 0.05, C(0xfff0b8)); p.g.stroke(p.ellPath(2.26, ty + 0.22, 0.1, 0.12), with: .color(.mustard), lineWidth: R * 0.06)
            }
            let eaten = pieces.filter { $0.done }.count
            for j in 0..<min(eaten * 2, 8) { p.e(-0.3 + Double(j) * 0.09, ty + 0.27 + sin(Double(j) * 2.3) * 0.05, 0.03, 0.02, [C(0xe6b876), C(0xf28a3a), .sage][j % 3]) }
            for s in [-1.0, 1.0] {
                let lift = doneT >= 0 ? abs(sin(doneT * 8 + s)) * 0.12 * max(0, 1 - doneT / 2.2) : 0
                let hx = s * min(1.02, (W / 2 / R) - 0.3), hy = ty + 0.08 - lift
                if s < 0 { p.l([(hx, hy), (hx, hy - 0.55)], C(0xb8c4cc), 0.07); p.e(hx, hy - 0.66, 0.11, 0.15, C(0xb8c4cc)); p.e(hx - 0.02, hy - 0.69, 0.05, 0.08, C(0xffffff, 0.5)) }
                else { p.l([(hx, hy), (hx, hy - 0.5)], C(0xb8c4cc), 0.07); for j in [-1.0, 0.0, 1.0] { p.l([(hx + j * 0.07, hy - 0.5), (hx + j * 0.07, hy - 0.76)], C(0xb8c4cc), 0.045) }; p.l([(hx - 0.07, hy - 0.5), (hx + 0.07, hy - 0.5)], C(0xb8c4cc), 0.07) }
                p.e(hx, hy + 0.03, 0.24, 0.2, Bear.furD); p.e(hx, hy, 0.24, 0.19, Bear.fur)
                for j in [-1.0, 0.0, 1.0] { p.e(hx + j * 0.12, hy + 0.1, 0.045, 0.04, Bear.furD) }
            }
        }
        if doneT >= 0 { for s in [-1.0, 1.0] { d.twinkle(s * 1.2, -0.7, 0.12 + 0.04 * sin(T * 6 + s), .white, T) } }
    }

    private func tidy(_ ctx: GraphicsContext) {
        guard let t = pieces.first else { return }
        let bw = boxK, fy = tidyFloor, fh = bot - fy
        // 뒤에 앉아서 지켜보는 곰: 장난감이 들어가면 손뼉
        let bk = clamp(u * 0.15, 54, 96), bx = W / 2 - 0.3 * tidyW, by = fy + fh * 0.2
        var f = face()
        let clap = cheer < 0.9 ? abs(sin(cheer * 14)) : doneT >= 0 ? abs(sin(doneT * 12)) * max(0, 1 - doneT / 2.4) : 0
        if cheer < 0.9 { f.eyes = 1; f.mouth = 1 }
        Backdrops.shadow(ctx, bx, by, bk * 1.0)
        var bg = ctx
        bg.translateBy(x: bx, y: by + bob * bk * 1.5)
        bg.volume(CGRect(x: -bk * 1.3, y: -bk * 2.8, width: bk * 2.6, height: bk * 2.9), light: 0.8, soft: 0.3) { l in
            Bear.sitting(Pen(g: l, k: bk), f, clap: clap, tilt: tilt)
        }
        // 장난감 상자: 열린 뚜껑, 안쪽, (폴짝 들어가는 장난감), 앞판
        var g = ctx
        g.translateBy(x: t.tx, y: t.ty)
        Backdrops.shadow(ctx, t.tx, t.ty + bw * 0.72, bw * 1.15)
        let ps = clamp(trayH * 0.34, 28, 46)
        if doneT < 0 {   // 여기에 넣어요: 상자 입구가 은은히 빛난다
            let r = bw * (1.0 + 0.08 * sin(T * 4))
            ctx.fill(ellipsePath(t.tx, t.ty - bw * 0.5, r, r * 0.6), with: .radialGradient(Gradient(colors: [Color.mustard.opacity(0.55 + 0.2 * sin(T * 4)), Color.mustard.opacity(0)]), center: CGPoint(x: t.tx, y: t.ty - bw * 0.5), startRadius: r * 0.15, endRadius: r))
        }
        g.volume(CGRect(x: -bw * 1.2, y: -bw * 1.9, width: bw * 2.4, height: bw * 2.7), soft: 0.4) { l in
            let d = Pen(g: l, k: bw)
            let lid = d.turned(0, -0.5, -0.12 + (cheer < 0.4 ? sin(cheer / 0.4 * .pi) * 0.08 : 0))
            lid.r(-0.92, -1.12, 1.84, 0.98, 0.14, C(0x3a86bd)); lid.r(-0.82, -1.02, 1.64, 0.78, 0.1, .sky); lid.star(0, -0.63, 0.2, C(0xffffff, 0.5))
            d.r(-0.86, -0.56, 1.72, 0.5, 0.06, C(0x2f6f9e))
        }
        var inside = g
        inside.clip(to: Path(CGRect(x: -bw * 3, y: -bw * 6, width: bw * 6, height: bw * 6 - bw * 0.12)))
        for (i, p) in pieces.enumerated() where p.done {
            if p.t < 0.5 {   // 포물선으로 폴짝
                let q = p.t / 0.5, x = p.fx + (p.tx - p.fx) * q, y = p.fy + (p.ty - bw * 0.3 - p.fy) * q - sin(q * .pi) * bw * 0.9
                var c = inside; c.translateBy(x: x - t.tx, y: y - t.ty); c.rotate(by: .radians(q * 2.5 * (i % 2 == 0 ? 1 : -1)))
                RoutineIcon.draw(c, p.kind, ps * 1.1, t: T)
            } else {
                let n = pieces.count, x = (Double(i) - Double(n - 1) / 2) * bw * 0.32
                let pk = min(1, (p.t - 0.5) * 5), hop = doneT >= 0 ? abs(sin(doneT * 8 + Double(i))) * bw * 0.12 * max(0, 1 - doneT / 2.4) : 0
                var c = inside; c.translateBy(x: x, y: -bw * (0.26 + 0.14 * pk + (i % 2 == 0 ? 0.08 : 0)) - hop); c.rotate(by: .radians((Double(i) - 2) * 0.14))
                RoutineIcon.draw(c, p.kind, ps * 0.78, t: T)
            }
        }
        g.volume(CGRect(x: -bw * 1.2, y: -bw * 0.4, width: bw * 2.4, height: bw * 1.3), soft: 0.4) { l in
            let d = Pen(g: l, k: bw)
            d.r(-0.92, -0.14, 1.84, 0.9, 0.12, C(0x3a86bd)); d.r(-0.92, -0.2, 1.84, 0.88, 0.12, .sky); d.r(-0.92, -0.2, 1.84, 0.2, 0.1, C(0x7fbfe8))
            d.star(0, 0.3, 0.26, .mustard); d.eyes(0, 0.27, 0.09, 0.03)
            for s in [-1.0, 1.0] { d.e(s * 0.66, 0.3, 0.08, 0.08, C(0x3a86bd)) }
        }
    }

    private func sleep(_ g: GraphicsContext) {
        let asleep = doneT >= 0, d = Pen(g: g, k: R)
        let has = Set(pieces.filter { $0.done }.map { $0.kind }), drowsy = has.count >= 2
        var f = face()
        if asleep { f.eyes = 3; f.mouth = 0; f.brow = 0; f.ear = 0; f.look = .zero } else if drowsy, (T + 2).truncatingRemainder(dividingBy: 3.7) < 1.2 { f.eyes = 3 }
        let br = asleep ? sin(T * 1.5) : sin(T * 1.8) * 0.4
        // 등불(넓으면 협탁 위, 좁으면 벽등)과 불빛
        let glow = asleep ? max(0.12, 1 - doneT * 0.8) : 1.0
        let lp = ax - R * 1.9 > 150 ? CGPoint(x: 2.45, y: 0.1) : CGPoint(x: -1.05, y: -1.75)
        g.fill(ellipsePath(lp.x * R, (lp.y - 0.5) * R, R * 1.5, R * 1.5), with: .radialGradient(Gradient(colors: [C(0xfff0b8, 0.55 * glow), C(0xfff0b8, 0)]), center: CGPoint(x: lp.x * R, y: (lp.y - 0.5) * R), startRadius: R * 0.1, endRadius: R * 1.5))
        g.volume(box(3.2), soft: 0.4) { l in
            let p = Pen(g: l, k: R).moved(lp.x, lp.y)
            if lp.x > 0 { p.r(-0.5, 0, 1.0, 0.95, 0.08, C(0xc99a62)); p.r(-0.58, -0.06, 1.16, 0.14, 0.05, .beech); p.r(-0.38, 0.22, 0.76, 0.3, 0.05, .beech); p.e(0, 0.37, 0.05, 0.05, .walnut); p.r(-0.06, -0.4, 0.12, 0.36, 0.03, .walnut); p.e(0, -0.06, 0.2, 0.06, .walnut) }
            else { p.r(-0.025, -9, 0.05, 8.2, 0, .walnut); p.e(0, -0.3, 0.1, 0.1, C(0xfff0b8)) }
            p.p([(-0.2, -0.86), (0.2, -0.86), (0.36, -0.34), (-0.36, -0.34)], asleep ? C(0xe8b52e) : .mustard); p.r(-0.36, -0.4, 0.72, 0.07, 0.03, C(0xffffff, 0.5))
        }
        // 침대: 머리판, 요, 베개
        g.volume(box(2.6), soft: 0.4) { l in
            let p = Pen(g: l, k: R)
            for s in [-1.0, 1.0] { p.r(s * 1.5 - 0.1, 1.9, 0.2, 0.36, 0.06, .walnut) }
            p.r(-1.66, -1.5, 3.32, 1.9, 0.6, C(0xb07f48)); p.r(-1.66, -1.56, 3.32, 1.9, 0.6, C(0xc99a62)); p.r(-1.36, -1.3, 2.72, 1.4, 0.44, .beech)
            p.star(0, -0.98, 0.18, C(0xfff0b8))
            p.r(-1.56, -0.62, 3.12, 2.66, 0.2, C(0xdcd3c0)); p.r(-1.56, -0.66, 3.12, 2.6, 0.2, C(0xfbf6ea))
            p.blob([(-1.2, -0.62), (0, -0.74), (1.2, -0.62), (1.3, 0.1), (0, 0.5), (-1.3, 0.1)], C(0xdfe6ee))
            p.blob([(-1.2, -0.66), (0, -0.78), (1.2, -0.66), (1.28, 0.04), (0, 0.42), (-1.28, 0.04)], .white)
        }
        // 누운 곰
        g.volume(box(2.6), light: 0.8, soft: 0.3) { l in
            let p = Pen(g: l, k: R)
            for s in [-1.0, 1.0] { p.e(s * 0.36, 1.66, 0.26, 0.2, Bear.furD); p.e(s * 0.36, 1.64, 0.14, 0.1, Bear.tan); p.e(s * 0.78, 0.86, 0.2, 0.42, Bear.fur, s * -0.2) }
            p.e(0, 1.0, 0.74, 0.76 + br * 0.012, Bear.furD); p.e(0, 0.97, 0.74, 0.75 + br * 0.012, Bear.fur); p.e(0, 1.02, 0.46, 0.5, Bear.tan)
            if has.contains(41) { RoutineIcon.bunny(p.turned(0.82, 0.62, 0.25).moved(0, 0, 0.42)); p.e(0.66, 0.9, 0.2, 0.3, Bear.fur, 0.9) }
            let hp = Pen(g: p.turned(0, -0.12, asleep ? 0.06 : tilt).g, k: R * 0.78)
            Bear.head(hp, f)
            if has.contains(40) { self.nightcap(hp) }
        }
        // 이불: 별 무늬, 숨 쉴 때마다 오르내린다
        if has.contains(42) {
            g.volume(box(2.6), soft: 0.4) { l in
                let p = Pen(g: l, k: R), rise = br * 0.015
                let shape = p.blobPath([(-1.62, 0.5 - rise), (-0.8, 0.4 - rise), (0, 0.36 - rise * 2), (0.8, 0.4 - rise), (1.62, 0.5 - rise), (1.72, 1.2), (1.6, 2.02), (0, 2.1), (-1.6, 2.02), (-1.72, 1.2)])
                l.fill(shape, with: .color(.sky))
                let c = p.clipped(shape)
                c.e(0, 1.1, 0.86, 0.6 + rise * 2, C(0x6fb8e8)); c.e(0, 2.25, 2.0, 0.4, C(0x3a86bd))
                for (j, s) in [(-1.15, 1.0), (-0.55, 1.6), (0.1, 1.15), (0.7, 1.7), (1.2, 1.05), (-0.1, 1.9), (1.3, 1.75), (-1.3, 1.75)].enumerated() { c.star(s.0, s.1, 0.11, j % 3 == 0 ? .cream : .mustard, Double(j)) }
                c.r(-2, 0.2, 4, 0.48 - rise, 0, .cream); c.r(-2, 0.66 - rise, 4, 0.05, 0, C(0xe0d4bc))
                for s in [-1.0, 1.0] { if !(s > 0 && has.contains(41)) { p.e(s * 0.62, 0.52 - rise, 0.2, 0.15, Bear.furD); p.e(s * 0.62, 0.5 - rise, 0.2, 0.14, Bear.fur) } }
                if has.contains(41) { RoutineIcon.bunny(p.turned(0.86, 0.34 - rise, 0.25).moved(0, 0, 0.42)); p.e(0.6, 0.56 - rise, 0.2, 0.14, Bear.fur) }
            }
        }
        g.volume(box(2.6), soft: 0.4) { l in let p = Pen(g: l, k: R); p.r(-1.66, 1.82, 3.32, 0.34, 0.16, C(0xb07f48)); p.r(-1.66, 1.78, 3.32, 0.32, 0.16, C(0xc99a62)) }
        // 놓을 자리: 물건 모양이 은은하게 비친다
        if let i = hint {
            var c = g; c.opacity = pulse
            c.drawLayer { l in
                let p = Pen(g: l, k: R)
                switch pieces[i].kind {
                case 40: self.nightcap(Pen(g: p.turned(0, -0.12, 0).g, k: R * 0.78), ghost: true)
                case 41: p.e(0.84, 0.5, 0.3, 0.42, .white)
                default: l.fill(p.blobPath([(-1.62, 0.5), (0, 0.36), (1.62, 0.5), (1.72, 1.2), (1.6, 2.02), (0, 2.1), (-1.6, 2.02), (-1.72, 1.2)]), with: .color(.white))
                }
            }
        }
        if asleep {
            g.fill(Path(CGRect(x: -W - BLEED, y: -H - BLEED, width: (W + BLEED) * 2, height: (H + BLEED) * 2)), with: .color(C(0x1b2647, min(0.5, doneT * 0.4))))
            for j in 0..<3 {   // 새근새근
                let k = (T * 0.3 + Double(j) * 0.33).truncatingRemainder(dividingBy: 1), s = 0.1 + k * 0.12, x = 0.75 + k * 0.7 + sin(k * 6) * 0.06, y = -0.75 - k * 1.0
                d.l([(x - s, y - s), (x + s, y - s), (x - s, y + s), (x + s, y + s)], C(0xffffff, sin(k * .pi)), 0.05)
            }
        }
    }
    /// 잠옷 모자(얼굴 붓으로 그린다)
    private func nightcap(_ d: Pen, ghost: Bool = false) {
        let droop = sin(T * 1.6) * 0.03
        let pts: [(Double, Double)] = [(-0.86, -0.52), (-0.62, -1.05), (0.1, -1.3), (0.9, -1.16), (1.3, -0.72 + droop), (1.12, -0.62 + droop), (0.8, -0.9), (0.86, -0.52)]
        d.blob(pts, ghost ? .white : .plum)
        if !ghost { let c = d.clipped(d.blobPath(pts)); for (x, y) in [(-0.4, -0.84), (0.1, -1.02), (0.5, -0.8), (-0.1, -0.7), (0.86, -0.98)] { c.e(x, y, 0.06, 0.06, C(0xffffff, 0.7)) } }
        d.r(-0.94, -0.72, 1.88, 0.28, 0.14, ghost ? .white : .cream); d.e(1.24, -0.62 + droop, 0.16, 0.16, ghost ? .white : .cream)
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
            guard hypot(p.x - p.tx, p.y - p.ty) < (act == .tidy ? boxK * 1.25 : R * 0.75) else { return }
            pieces[g.i].done = true; pieces[g.i].t = 0; pieces[g.i].fx = p.x; pieces[g.i].fy = p.y
            pieces[g.i].x = p.tx; pieces[g.i].y = p.ty
            if act == .eat {
                chew = 0; S.crunch(0.8)
                for j in 0..<6 { sparks.add(3, p.tx + Double(j - 3) * 6, p.ty, vx: Double(j - 3) * 45 + 20, vy: -130, life: 0.6, c: [C(0xe6b876), C(0xf28a3a), Color.sage][j % 3], size: 0.8) }
            } else {
                S.pop(); S.wood(PENTA[(g.i * 2 + 3) % PENTA.count], 0.7)
                if act == .tidy { cheer = 0; S.boing(PENTA[(g.i + 4) % PENTA.count], 0.4) }
                else { sparks.burst(p.tx, p.ty, n: 7, kind: 0, speed: 150) }
            }
            Haptic.buzz(8)
            if pieces.allSatisfy({ $0.done }) { finish() }
        }
    }

    /// 도구를 문지른 만큼 가까운 자리가 깨끗해진다
    private func scrub(_ x: Double, _ y: Double, _ moved: Double) {
        guard doneT < 0, moved > 0 else { return }
        var any = false
        for i in spots.indices where spots[i].amt > 0 {
            let s = spotPt(spots[i])
            guard hypot(x - s.x, y - s.y) < R * 0.36 else { continue }
            spots[i].amt = max(0, spots[i].amt - moved / (R * 2.2)); any = true
            if spots[i].amt == 0 {
                S.glass(PENTA[(i + 3) % PENTA.count] * 2, 0.35); Haptic.buzz(5)
                if phase == 0, act == .hands || (act == .teeth && (i == 1 || i == 6)) { sparks.burst(s.x, s.y, n: 6, kind: 0, speed: 130, colors: [C(0x8fcf6a), .plum, .mustard]); S.pop() }   // 세균이 뿅
                else { sparks.add(0, s.x, s.y, vy: -60, life: 0.7, c: .white, size: 1.1) }
            }
        }
        guard any else { return }
        giggle = 0
        scrubAcc += moved
        if scrubAcc > 26 {
            scrubAcc = 0
            let wet = tools[phase] == 1 || tools[phase] == 6 || tools[phase] == 7
            if wet { S.drop(900 + Double.random(in: 0...500), 0.25) } else { S.squish(0.25) }
            sparks.add(wet ? 3 : 2, x + Double.random(in: -12...12), y + Double.random(in: -12...12), vx: Double.random(in: -40...40), vy: wet ? 40 : -50, life: wet ? 0.6 : 1.1, c: C(0x6fbfe6), size: wet ? 1 : Double.random(in: 0.8...1.5))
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
    func shiftedBy(_ x: Double, _ y: Double) -> GraphicsContext { var c = self; c.translateBy(x: x, y: y); return c }
}

struct RoutineToy: View {
    @ObservedObject var model: RoutineModel

    var body: some View {
        ToyCanvas(model: model)
            .accessibilityElement()
            .accessibilityLabel("우리 집. 이 닦기, 세수, 옷 입기 같은 하루 일을 아기 곰과 함께 해요.")
    }
}
