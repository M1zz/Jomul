import SwiftUI

/// 병원 놀이 — 침대에 앉은 인형 환자. 쟁반의 도구를 톡 눌러 고르고(다시 누르면 내려놓는다) 환자에게 가져간다.
/// 청진기를 가슴에 대고 있으면 심장이 쿵쿵(심장에 가까울수록 빠르게), 체온계는 대고 있으면 빨간 기둥이 오르고 딩,
/// 반창고는 아야 한 곳마다 톡, 다 하면 막대사탕을 건넨다. 시무룩하던 얼굴이 조금씩 웃는다.
final class DoctorPlay: ToyModel {
    private var clock = Clock(), sparks = Sparks()
    private var W = 0.0, H = 0.0
    private var u: Double { min(W, H) }
    private var kind = 0, fur = Color(hex: 0xd9a066), started = false
    private var tool: Int?, finger: (id: Int, x: Double, y: Double)?
    private var done = [false, false, false, false]
    private var beats = 0, beatT = 0.0, pulse = 9.0, temp = 0.0, tickT = 0.0
    private var ouch: [(x: Double, y: Double, fixed: Bool)] = []
    private var wobble = 9.0, pick = 9.0, pickI = 0, winT = -1.0

    private var k: Double { min(W * 0.2, H * 0.17) }          // 환자 크기
    private var px: Double { W / 2 }
    private var py: Double { H * 0.66 }
    private var trayY: Double { H * 0.875 }
    private var ts: Double { clamp(u * 0.085, 30, 44) }       // 도구 반 크기
    private func toolX(_ i: Int) -> Double { W / 2 + (Double(i) - 1.5) * min(W * 0.23, ts * 3) }
    private var mood: Double { Double(done.filter { $0 }.count) / 4 }
    private var ready: Bool { done[0] && done[1] && done[2] }
    private func onPatient(_ x: Double, _ y: Double) -> Bool { abs(x - px) < k * 1.15 && y > py - k * 2.7 && y < py + k * 0.35 }

    private func newRound() {
        kind = Int.random(in: 0..<3)
        fur = [Color(hex: 0xd9a066), Color(hex: 0xf1e6d2), Color(hex: 0xe9a6b0), Color(hex: 0xb9c4d6)].randomElement() ?? .beech
        done = [false, false, false, false]; beats = 0; temp = 0; tool = nil; winT = -1
        let spots: [(Double, Double)] = [(-0.74, -0.95), (0.45, -0.2), (0.22, -2.05), (0.74, -0.9), (-0.42, -0.22)]
        ouch = spots.shuffled().prefix(Int.random(in: 2...3)).map { (x: $0.0, y: $0.1, fixed: false) }
    }

    private func finish(_ i: Int) {
        done[i] = true; Cheer.good(i)
        sparks.burst(px, py - k * 1.8, n: 8, speed: 160)
        if ready { pick = 0; pickI = 3; S.glass(PENTA[7], 0.5) }       // 사탕이 반짝: 이제 줄 수 있어요
    }

    func tick(_ date: Date, _ size: CGSize) {
        W = Double(size.width); H = Double(size.height)
        if !started { started = true; newRound() }
        let dt = clock.step(date); sparks.tick(dt)
        pulse += dt; wobble += dt; pick += dt
        if winT >= 0 { winT += dt; if winT > 2.8 { newRound() } }
        guard let f = finger, let tl = tool, onPatient(f.x, f.y) else { beatT = 9; return }
        if tl == 0 {
            // 심장에 가까울수록 빨리 뛴다
            let d = hypot(f.x - (px - 0.2 * k), f.y - ts * 0.9 - (py - 0.9 * k)) / k
            beatT += dt
            if beatT > 0.32 + min(1, d / 1.4) * 0.6 {
                beatT = 0; pulse = 0; beats += 1
                S.drum(72, 0.8); Haptic.buzz(9)
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.13) { S.drum(58, 0.45) }
                if beats >= 6, !done[0] { finish(0) }
            }
        } else if tl == 1, !done[1] {
            temp = min(1, temp + dt / 2.4); tickT += dt
            if tickT > 0.28 { tickT = 0; S.tick(Int(temp * 6)) }
            if temp >= 1 { S.bell(1568, 0.8); finish(1) }
        }
    }

    // MARK: 그리기

    private func heart(_ ctx: GraphicsContext, _ x: Double, _ y: Double, _ s: Double, _ c: Color) {
        let d = ctx.pen(x, y, k: s)
        d.p([(-1, 0.1), (1, 0.1), (0, 1.2)], c); d.e(-0.5, -0.1, 0.56, 0.56, c); d.e(0.5, -0.1, 0.56, 0.56, c)
    }

    /// 도구: 0 청진기, 1 체온계, 2 반창고, 3 막대사탕
    private func drawTool(_ ctx: GraphicsContext, _ i: Int, _ x: Double, _ y: Double, _ s: Double) {
        let d = ctx.pen(x, y, k: s)
        switch i {
        case 0:
            var p = Path()
            p.move(to: CGPoint(x: -0.5 * s, y: -0.85 * s))
            p.addCurve(to: CGPoint(x: 0.5 * s, y: -0.85 * s), control1: CGPoint(x: -0.45 * s, y: 0.35 * s), control2: CGPoint(x: 0.45 * s, y: 0.35 * s))
            d.g.stroke(p, with: .color(.ink), style: StrokeStyle(lineWidth: 0.13 * s, lineCap: .round))
            d.l([(0, 0.05), (0, 0.5)], .ink, 0.13)
            d.e(-0.5, -0.88, 0.11, 0.11, .coral); d.e(0.5, -0.88, 0.11, 0.11, .coral)
            d.e(0, 0.62, 0.36, 0.36, Color(hex: 0x9aa3ab)); d.e(0, 0.62, 0.24, 0.24, .cream)
        case 1:
            d.r(-0.22, -0.95, 0.44, 1.6, 0.22, .white); d.e(0, 0.62, 0.32, 0.32, .white)
            let h = 0.15 + 1.2 * temp
            d.r(-0.08, 0.55 - h, 0.16, h, 0.08, .coral); d.e(0, 0.62, 0.22, 0.22, .coral)
            for j in 0..<4 { d.r(0.1, -0.7 + Double(j) * 0.28, 0.1, 0.04, 0, Color.ink.opacity(0.4)) }
        case 2:
            let q = d.turned(0, 0, -0.5)
            q.r(-0.85, -0.3, 1.7, 0.6, 0.3, Color(hex: 0xf0c08a)); q.r(-0.28, -0.24, 0.56, 0.48, 0.08, Color(hex: 0xfbe6cf))
            for sg in [-1.0, 1.0] { q.e(sg * 0.55, -0.1, 0.04, 0.04, Color(hex: 0xc9955e)); q.e(sg * 0.55, 0.1, 0.04, 0.04, Color(hex: 0xc9955e)) }
        default:
            d.l([(0, 0.1), (0, 0.95)], .white, 0.12)
            d.e(0, -0.25, 0.58, 0.58, .coral); d.e(0, -0.25, 0.4, 0.4, .cream); d.e(0, -0.25, 0.22, 0.22, .coral)
            d.e(-0.2, -0.48, 0.12, 0.07, .white.opacity(0.6), -0.5)
        }
    }

    private func drawPatient(_ g: GraphicsContext) {
        let d = Pen(g: g, k: k), belly = Color.cream
        for s in [-1.0, 1.0] { d.e(s * 0.4, -0.13, 0.32, 0.21, fur); d.e(s * 0.72, -0.92, 0.2, 0.42, fur, s * -0.3) }
        d.e(0, -0.75, 0.62, 0.7, fur); d.e(0, -0.62, 0.38, 0.42, belly)
        for s in [-1.0, 1.0] {
            switch kind {
            case 0: d.e(s * 0.48, -2.2, 0.2, 0.2, fur); d.e(s * 0.48, -2.2, 0.1, 0.1, belly)
            case 1: d.e(s * 0.3, -2.5, 0.14, 0.42, fur, s * 0.15); d.e(s * 0.3, -2.5, 0.06, 0.28, Color(hex: 0xf3c1c6), s * 0.15)
            default: d.p([(s * 0.56, -1.95), (s * 0.5, -2.45), (s * 0.15, -2.2)], fur)
            }
        }
        d.e(0, -1.75, 0.62, 0.55, fur); d.e(0, -1.6, 0.22, 0.16, belly); d.e(0, -1.67, 0.06, 0.045, .ink)
        // 눈: 다 나으면 웃는 눈
        if done[3] { for s in [-1.0, 1.0] { d.l([(s * 0.26 - 0.08, -1.84), (s * 0.26, -1.9), (s * 0.26 + 0.08, -1.84)], .ink, 0.045) } }
        else { d.eyes(0, -1.85, 0.26, 0.07) }
        d.blush(0, -1.68, 0.42)
        // 입: 시무룩 → 방긋
        var m = Path()
        m.move(to: CGPoint(x: -0.12 * k, y: -1.5 * k))
        m.addQuadCurve(to: CGPoint(x: 0.12 * k, y: -1.5 * k), control: CGPoint(x: 0, y: (-1.5 - 0.1 + 0.26 * mood) * k))
        g.stroke(m, with: .color(.ink), style: StrokeStyle(lineWidth: 0.045 * k, lineCap: .round))
        for o in ouch {
            if o.fixed { drawTool(g, 2, o.x * k, o.y * k, k * 0.2) }
            else { for j in [-1.0, 0.0, 1.0] { d.l([(o.x + j * 0.07 - 0.05, o.y - 0.08), (o.x + j * 0.07 + 0.05, o.y + 0.08)], .coral, 0.035) } }
        }
        if done[3] { drawTool(g, 3, 0.86 * k, -1.35 * k, k * 0.34) }
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        Backdrops.room(ctx, W, H, wall: 0xe4f1ee, floor: 0xd3e0e6, floorY: 0.74)
        // 벽의 초록 십자
        let cr = ctx.pen(W * 0.82, H * 0.24, k: u * 0.07)
        cr.e(0, 0, 1, 1, .white); cr.r(-0.2, -0.6, 0.4, 1.2, 0.08, .sage); cr.r(-0.6, -0.2, 1.2, 0.4, 0.08, .sage)
        // 침대
        ctx.volume(CGRect(x: px - k * 2.3, y: py - k * 1.4, width: k * 4.6, height: k * 2)) { l in
            let b = l.pen(px, py, k: k)
            b.r(-2.2, -1.35, 0.32, 1.95, 0.14, .beech); b.r(1.9, -0.6, 0.3, 1.2, 0.12, .beech)
            b.r(-2.0, -0.28, 4.0, 0.62, 0.2, .white); b.r(-2.0, 0.08, 4.0, 0.3, 0.1, .sky)
            b.e(-1.35, -0.42, 0.55, 0.26, .cream)
        }
        // 환자(누르면 말랑하게 흔들)
        let wb = sin(wobble * 18) * exp(-wobble * 5) * 0.07, hop = winT >= 0 ? abs(sin(winT * 7)) * exp(-winT) * k * 0.3 : 0
        var g = ctx
        g.translateBy(x: px, y: py - hop); g.scaleBy(x: 1 + wb, y: 1 - wb + sin(clock.T * 1.6) * 0.012)
        g.volume(CGRect(x: -k * 1.2, y: -k * 3, width: k * 2.4, height: k * 3.2)) { l in drawPatient(l) }
        // 뛰는 심장
        if let f = finger, tool == 0, onPatient(f.x, f.y) {
            heart(ctx, px - 0.2 * k, py - 1.0 * k, k * (0.16 + max(0, 0.3 - pulse) * 0.35), .coral)
        }
        // 쟁반과 도구
        let half = abs(toolX(3) - toolX(0)) / 2 + ts * 1.5
        Backdrops.tray(ctx, CGRect(x: W / 2 - half, y: trayY - ts * 1.25, width: half * 2, height: ts * 2.5))
        for i in 0..<4 {
            let sel = tool == i, x = toolX(i)
            if sel { ctx.fill(ellipsePath(x, trayY, ts * 1.15, ts * 1.15), with: .color(.white.opacity(0.75))) }
            if sel, finger != nil { continue }
            let wig = pickI == i ? sin(pick * 22) * exp(-pick * 5) * 0.25 : 0
            var c = ctx
            c.translateBy(x: x, y: trayY - (sel ? ts * 0.2 : 0)); c.rotate(by: .radians(wig))
            if i == 3, !ready { c.opacity = 0.35 }
            c.volume(CGRect(x: -ts, y: -ts, width: ts * 2, height: ts * 2)) { l in drawTool(l, i, 0, 0, ts * 0.85) }
            if i < 3, done[i] { Pen(g: c, k: ts * 0.3).star(2.4, -2.4, 1, .mustard, clock.T) }
        }
        // 손에 든 도구(손가락 위로 살짝 띄운다)
        if let f = finger, let tl = tool {
            ctx.volume(CGRect(x: f.x - ts, y: f.y - ts * 2, width: ts * 2, height: ts * 2)) { l in drawTool(l, tl, f.x, f.y - ts * 0.9, ts) }
        }
        sparks.draw(ctx)
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        let x = Double(p.x), y = Double(p.y)
        switch phase {
        case .began:
            if let i = (0..<4).first(where: { hypot(x - toolX($0), y - trayY) < ts * 1.3 }) {
                pick = 0; pickI = i
                if i == 3, !ready { Cheer.nope(); return }
                tool = tool == i ? nil : i; S.thock(); Haptic.buzz(5); return
            }
            finger = (id, x, y)
            guard winT < 0, onPatient(x, y) else { S.pop(); sparks.add(0, x, y, vy: -120, life: 0.6, size: 0.7); return }
            switch tool {
            case 0: S.pop(); beatT = 9
            case 1: S.tick(0); Haptic.buzz(4)
            case 2:
                let r = max(40, k * 0.55)
                if let j = ouch.indices.filter({ !ouch[$0].fixed }).min(by: { hypot(x - px - ouch[$0].x * k, y - py - ouch[$0].y * k) < hypot(x - px - ouch[$1].x * k, y - py - ouch[$1].y * k) }),
                   hypot(x - px - ouch[j].x * k, y - py - ouch[j].y * k) < r {
                    ouch[j].fixed = true; S.squish(0.7); wobble = 0
                    sparks.hearts(px + ouch[j].x * k, py + ouch[j].y * k, n: 1)
                    if ouch.allSatisfy({ $0.fixed }) { finish(2) } else { Cheer.good(j) }
                } else { wobble = 0; S.squish(0.5); Haptic.buzz(3) }
            case 3:
                done[3] = true; tool = nil; winT = 0
                Cheer.win(&sparks, px, py - k * 1.6); sparks.hearts(px, py - k * 2.4)
            default: wobble = 0; S.squish(0.6); Haptic.buzz(4)       // 맨손: 간질간질
            }
        case .moved: if finger?.id == id { finger = (id, x, y) }
        case .ended: if finger?.id == id { finger = nil }
        }
    }
}

extension Play {
    static let doctor = Play(id: "doctor", name: "병원 놀이", hint: "도구를 골라 인형 환자를 낫게 해 줘요.", make: { DoctorPlay() }) { g, t in
        let d = g.pen(50, 84, k: 22)
        d.e(0, -0.7, 0.6, 0.66, Color(hex: 0xd9a066)); d.e(0, -1.6, 0.58, 0.52, Color(hex: 0xd9a066))
        for s in [-1.0, 1.0] { d.e(s * 0.46, -2.02, 0.19, 0.19, Color(hex: 0xd9a066)) }
        d.eyes(0, -1.68, 0.24, 0.07); d.smile(0, -1.48, 0.12)
        let b = 1 + max(0, sin(t * 5)) * 0.25
        d.p([(-0.22 * b, -0.8), (0.22 * b, -0.8), (0, -0.8 + 0.3 * b)], .coral)
        d.e(-0.11 * b, -0.84, 0.13 * b, 0.13 * b, .coral); d.e(0.11 * b, -0.84, 0.13 * b, 0.13 * b, .coral)
        d.r(1.0, -1.5, 0.9, 0.9, 0.2, .white); d.r(1.35, -1.36, 0.2, 0.62, 0.04, .sage); d.r(1.14, -1.15, 0.62, 0.2, 0.04, .sage)
    }
}
