import SwiftUI

/// 딸랑이: 놀이 깔개 위 받침에 꽂힌 속이 비치는 큰 딸랑이 둘. 잡고 빠르게 흔들면 안의 구슬이 관성으로 날아가 벽에 부딪히고,
/// 부딪힐 때마다 세기만큼 큰 소리가 난다(하나는 사각사각 마라카스, 하나는 맑은 방울). 세게 흔들수록 방석에 앉은 아기 펭귄이 신나게 춤춘다.
final class RattlePlay: ToyModel {
    private struct Bead { var x: Double, y: Double; var vx = 0.0, vy = 0.0; var c: UInt32 }
    private struct Rattle {
        var x = 0.0, y = 0.0, px = 0.0, py = 0.0          // 머리 가운데와 직전 자리
        var vx = 0.0, vy = 0.0, sx = 0.0, sy = 0.0        // 머리 속도, 놓았을 때 용수철 속도
        var lean = 0.0, vlean = 0.0, quiet = 0.0, flash = 9.0, lift = 0.0
        var held: Int?; var grab = CGPoint.zero
        var beads: [Bead] = []
    }
    private static let beadC: [UInt32] = [Qb.coral, Qb.mustard, Qb.sky, Qb.sage, Qb.plum, Qb.orange]
    private static let tint: [UInt32] = [Qb.coral, Qb.sky, Qb.sage]

    private var clock = Clock(), sparks = Sparks()
    private var W = 0.0, H = 0.0
    private var u: Double { Qb.unit(W, H) }
    private var big: Bool { Qb.big(W, H) }
    private var R: Double { min(W * 0.2, H * 0.2, 100) }          // 머리 반지름(아이패드에서도 손에 쥘 만한 크기)
    private var n: Int { big ? 3 : 2 }                            // 넓은 화면에는 딸랑이 셋, 친구 둘
    private var rattles: [Rattle] = []
    private var energy = 0.0, dance = 0.0, noteT = 0.0, poke = 9.0, pokeWho = 0, gaze = QbGaze()
    private let demo = ProcessInfo.processInfo.environment["JOMUL_DEMO"] != nil

    private var floorY: Double { H * (big ? 0.58 : 0.6) }
    private var matY: Double { H * (big ? 0.82 : W > H ? 0.9 : 0.87) }           // 받침이 놓인 높이
    private var palR: Double { min(u * 0.125, H * 0.1) }
    private var gap: Double { big ? min(W * 0.3, 330) : W * 0.25 }
    private var palY: Double { H * (big ? 0.66 : W > H ? 0.8 : 0.645) }
    /// 친구 발밑(0 펭귄, 1 병아리)
    private func pal(_ j: Int) -> CGPoint { CGPoint(x: big ? W / 2 + (j == 0 ? -0.5 : 0.5) * gap : W / 2, y: palY) }
    private var pals: Int { big ? 2 : 1 }
    private func home(_ i: Int) -> CGPoint { CGPoint(x: W / 2 + (big ? Double(i - 1) : (i == 0 ? -1 : 1)) * gap, y: matY - R * 2.56) }
    private func beadR(_ i: Int) -> Double { R * [0.115, 0.175, 0.145][i] }

    private func place() {
        rattles = (0..<n).map { _ in Rattle() }
        for i in 0..<n {
            let h = home(i)
            rattles[i] = Rattle(x: h.x, y: h.y, px: h.x, py: h.y)
            rattles[i].beads = (0..<[9, 5, 7][i]).map { j in
                let a = Double.random(in: 0..<TAU), d = Double.random(in: 0...0.6) * R
                return Bead(x: cos(a) * d, y: sin(a) * d, c: Self.beadC[(j + i) % 6])
            }
        }
    }

    func tick(_ date: Date, _ size: CGSize) {
        let fresh = W != size.width || H != size.height
        W = size.width; H = size.height
        let dt = clock.step(date); sparks.tick(dt); poke += dt
        if fresh { place() }
        guard dt > 0 else { return }
        if demo, clock.T > 0.6, !rattles.isEmpty {                           // (확인용) 왼쪽 딸랑이를 들고 흔든다
            let h = home(0), T = clock.T
            rattles[0].held = -1
            rattles[0].x = h.x + W * 0.1 + sin(T * 17) * R * 0.5; rattles[0].y = h.y - H * 0.12 + cos(T * 13) * R * 0.25
        }
        for i in rattles.indices {
            var r = rattles[i]
            if r.held == nil {                             // 놓으면 받침으로 출렁 돌아간다
                let h = home(i)
                r.sx += ((h.x - r.x) * 110 - r.sx * 11) * dt; r.sy += ((h.y - r.y) * 110 - r.sy * 11) * dt
                r.x += r.sx * dt; r.y += r.sy * dt
            }
            r.lift += ((r.held == nil ? 0 : 1) - r.lift) * min(1, dt * 12)
            let nvx = (r.x - r.px) / dt, nvy = (r.y - r.py) / dt
            let ax = nvx - r.vx, ay = nvy - r.vy            // 머리가 얻은 속도만큼 구슬은 뒤에 남는다
            r.vx = nvx; r.vy = nvy; r.px = r.x; r.py = r.y
            // 손잡이는 한 박자 늦게 따라오고, 멈추면 흔들리다 선다
            r.vlean += ((clamp(-nvx * 0.0009, -0.6, 0.6) - r.lean) * 90 - r.vlean * 9) * dt; r.lean += r.vlean * dt
            r.quiet -= dt; r.flash += dt
            let br = beadR(i), lim = R * 0.9 - br
            for j in r.beads.indices {
                var b = r.beads[j]
                b.vx -= ax; b.vy += H * 2.4 * dt - ay
                let sp = hypot(b.vx, b.vy)
                if sp > 3200 { b.vx *= 3200 / sp; b.vy *= 3200 / sp }
                b.vx *= exp(-dt * 0.8); b.vy *= exp(-dt * 0.8)
                b.x += b.vx * dt; b.y += b.vy * dt
                let d = hypot(b.x, b.y)
                if d > lim {
                    let nx = b.x / d, ny = b.y / d, vn = b.vx * nx + b.vy * ny
                    b.x = nx * lim; b.y = ny * lim
                    if vn > 0 {
                        b.vx -= 1.55 * vn * nx; b.vy -= 1.55 * vn * ny
                        if vn > 90, r.quiet <= 0 {         // 벽에 부딪힌 세기만큼 큰 소리(촘촘히 겹치지 않게 띄운다)
                            let v = clamp(vn / 1500, 0.08, 1)
                            if i == 0 { S.crunch(v * 0.8); if v > 0.5 { S.tick(Int.random(in: 0...3)) } }
                            else if i == 2 { S.wood(PENTA[Int.random(in: 3...7)] * 2, 0.15 + v * 0.35) }
                            else { S.glass(PENTA[Int.random(in: 5...9)] * (Bool.random() ? 1 : 2), 0.12 + v * 0.3); S.tick(Int.random(in: 3...6)) }
                            if v > 0.4 {
                                Haptic.buzz(3 + v * 5); r.flash = 0
                                sparks.add(0, r.x + nx * R, r.y + ny * R, vx: nx * 120, vy: ny * 120 - 60, life: 0.5, c: Qb.c(b.c), size: 0.55)
                            }
                            r.quiet = 0.065 + Double.random(in: 0...0.02); energy = min(1, energy + v * 0.16)
                        }
                    }
                }
                r.beads[j] = b
            }
            for a in r.beads.indices { for c in (a + 1)..<max(a + 1, r.beads.count) {       // 구슬끼리는 서로 밀어낸다
                let dx = r.beads[c].x - r.beads[a].x, dy = r.beads[c].y - r.beads[a].y, d = max(0.01, hypot(dx, dy))
                guard d < br * 2 else { continue }
                let nx = dx / d, ny = dy / d, push = (br * 2 - d) / 2
                r.beads[a].x -= nx * push; r.beads[a].y -= ny * push; r.beads[c].x += nx * push; r.beads[c].y += ny * push
                let rel = (r.beads[c].vx - r.beads[a].vx) * nx + (r.beads[c].vy - r.beads[a].vy) * ny
                if rel < 0 { r.beads[a].vx += rel * nx; r.beads[a].vy += rel * ny; r.beads[c].vx -= rel * nx; r.beads[c].vy -= rel * ny }
            } }
            rattles[i] = r
        }
        energy *= exp(-dt * 1.1)
        dance += dt * (2.2 + energy * 9)
        noteT -= dt
        let head = CGPoint(x: W / 2, y: palY - palR * 2)
        if energy > 0.45, noteT <= 0 { noteT = 0.34; let q = pal(Int.random(in: 0..<pals)); sparks.add(5, q.x + Double.random(in: -1...1) * palR * 1.4, head.y - palR * 1.1, vy: -60, life: 1.1) }
        if let i = rattles.firstIndex(where: { $0.held != nil }) { gaze.at(CGPoint(x: rattles[i].x, y: rattles[i].y), from: head, reach: u * 0.35, hold: 0.5) }
        gaze.tick(dt)
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0, rattles.count == n else { return }
        let T = clock.T, u = u, land = W > H
        Qb.room(ctx, W, H, wall: 0xfbe6cf, floor: 0xe4c49b, floorY: floorY, pattern: 2)
        // 벽: 깃발 줄과 액자(넓은 화면에는 창과 선반까지)
        Qb.bunting(ctx, CGPoint(x: -20, y: H * 0.115), CGPoint(x: W + 20, y: H * 0.115), sag: u * 0.07, n: big ? (land ? 17 : 13) : land ? 11 : 7, size: u * 0.085, T: T)
        let ps = u * 0.2
        if big {
            let ww = u * 0.42
            Qb.window(ctx, CGRect(x: W / 2 - ww / 2, y: floorY - ww * 1.75, width: ww, height: ww * 1.1), T: T, curtain: 0x9fd9c8)
            Qb.picture(ctx, CGRect(x: W * 0.14 - ps / 2, y: floorY - ps * 3.3, width: ps, height: ps * 1.15), 4, T: T)
            Qb.picture(ctx, CGRect(x: W * 0.86 - ps * 0.55, y: floorY - ps * 3.6, width: ps * 1.1, height: ps * 0.9), 5, frame: 0xfffaf0, T: T)
            let sx = W * 0.86, sy = floorY - ps * 1.9
            Qb.shelf(ctx, x: sx, y: sy, w: u * 0.4, th: u * 0.028)
            Qb.knick(ctx, 1, sx - u * 0.08, sy, k: u * 0.09); Qb.knick(ctx, 0, sx + u * 0.09, sy, k: u * 0.14)
            Qb.plant(ctx, W * 0.1, floorY + u * 0.06, k: u * 0.2, T: T)
            Qb.knick(ctx, 2, W * 0.9, floorY + u * 0.08, k: u * 0.16)
        } else {
            Qb.picture(ctx, CGRect(x: W * (land ? 0.42 : 0.12) - ps / 2 + (land ? 0 : ps * 0.3), y: H * (land ? 0.25 : 0.27), width: ps, height: ps * 1.15), 4, T: T)
            Qb.picture(ctx, CGRect(x: W * (land ? 0.58 : 0.88) - ps / 2 - (land ? 0 : ps * 0.3), y: H * (land ? 0.28 : 0.29), width: ps * 1.1, height: ps * 0.9), 5, frame: 0xfffaf0, T: T)
        }
        // 깔개와 방석
        Qb.rug(ctx, W / 2, matY - (matY - floorY) * 0.34, big ? gap * 1.75 : max(W * 0.56, u * 0.9), big ? (matY - floorY) * 0.9 : (H - floorY) * 0.46, 0x9fd9c8)
        // 친구들: 흔드는 만큼 신나게
        let e = energy, giggle = poke < 0.5 ? sin(poke / 0.5 * .pi) : 0, holding = rattles.contains { $0.held != nil }
        for j in 0..<pals {
            let q = pal(j), beat = sin(dance + Double(j) * 1.3)
            Qb.cushion(ctx, q.x, q.y + palR * 0.42, w: palR * 3.6, h: palR * 0.95, j == 0 ? 0xf3a6b4 : 0xf6d27a)
            let hop = abs(beat) * palR * (0.03 + 0.55 * e) + (pokeWho == j ? giggle * palR * 0.3 : 0)
            let sq = 1 + (abs(beat) - 0.5) * 0.1 * (0.2 + e)
            Qb.friend(ctx, j == 0 ? 5 : 6, x: q.x, ground: q.y, R: palR, T: T, mood: e > 0.25 || (poke < 0.8 && pokeWho == j) ? .happy : holding ? .wow : .calm,
                      look: CGPoint(x: clamp(gaze.x + (j == 0 && big ? 0.3 : j == 1 ? -0.3 : 0), -1, 1), y: gaze.y),
                      hop: hop, armL: e > 0.12 ? 1.2 + beat * 1.1 * min(1, e * 2) : 0.1 + giggle, armR: e > 0.12 ? 1.2 - beat * 1.1 * min(1, e * 2) : 0.1 + giggle,
                      tilt: beat * 0.1 * min(1, e * 2.5), sx: 2 - sq, sy: sq, seed: 2 + Double(j) * 3)
        }
        // 받침
        for i in rattles.indices { drawStand(ctx, i, back: true) }
        for i in rattles.indices where rattles[i].held == nil { drawRattle(ctx, i) }
        for i in rattles.indices { drawStand(ctx, i, back: false) }
        for i in rattles.indices where rattles[i].held != nil { drawRattle(ctx, i) }
        sparks.draw(ctx)
    }

    /// 딸랑이를 꽂아 두는 나무 받침(구멍 뒤쪽 / 앞쪽)
    private func drawStand(_ ctx: GraphicsContext, _ i: Int, back: Bool) {
        let h = home(i), R = self.R, y = matY
        if back {
            Qb.shadow(ctx, h.x, y + R * 0.05, R * 0.75)
            ctx.fill(ellipsePath(h.x, y - R * 0.34, R * 0.26, R * 0.09), with: .color(Qb.dark(Qb.oak, 0.45)))
            // 들려 있는 딸랑이의 그림자
            let r = rattles[i]
            if r.lift > 0.05 { Qb.shadow(ctx, r.x, y + R * 0.1, R * 0.7 * (1 - 0.3 * r.lift), o: 0.12 * r.lift) }
            return
        }
        var p = Path()
        p.move(to: CGPoint(x: h.x - R * 0.62, y: y)); p.addQuadCurve(to: CGPoint(x: h.x - R * 0.28, y: y - R * 0.34), control: CGPoint(x: h.x - R * 0.6, y: y - R * 0.32))
        p.addQuadCurve(to: CGPoint(x: h.x + R * 0.28, y: y - R * 0.34), control: CGPoint(x: h.x, y: y - R * 0.22))
        p.addQuadCurve(to: CGPoint(x: h.x + R * 0.62, y: y), control: CGPoint(x: h.x + R * 0.6, y: y - R * 0.32)); p.closeSubpath()
        ctx.volume(p.boundingRect) { l in
            Qb.solid(l, p, Qb.beech, grain: true)
            l.fill(Path(roundedRect: CGRect(x: h.x - R * 0.5, y: y - R * 0.13, width: R, height: R * 0.07), cornerRadius: R * 0.035), with: .color(Qb.c(Self.tint[i], 0.85)))
        }
    }

    private func drawRattle(_ ctx: GraphicsContext, _ i: Int) {
        let r = rattles[i], hex = Self.tint[i], c = Qb.c(hex), br = beadR(i), R = self.R
        var g = ctx
        g.translateBy(x: r.x, y: r.y); g.scaleBy(x: 1 + r.lift * 0.05, y: 1 + r.lift * 0.05)
        var hg = g
        hg.rotate(by: .radians(r.lean))
        hg.volume(CGRect(x: -R, y: 0, width: R * 2, height: R * 2.5)) { l in
            // 손잡이: 나무 자루, 색 띠, 끝의 고리
            l.stroke(ellipsePath(0, R * 2.2, R * 0.19, R * 0.19), with: .color(Qb.dark(hex, 0.15)), lineWidth: R * 0.11)
            l.stroke(ellipsePath(-R * 0.012, R * 2.19, R * 0.19, R * 0.19), with: .color(c), lineWidth: R * 0.075)
            Qb.box(l, CGRect(x: -R * 0.14, y: R * 0.8, width: R * 0.28, height: R * 1.28), R * 0.14, Qb.beech, grain: false)
            l.fill(Path(roundedRect: CGRect(x: -R * 0.08, y: R * 1.0, width: R * 0.05, height: R * 0.95), cornerRadius: R * 0.025), with: .color(.white.opacity(0.3)))
            for (j, yy) in [1.5, 1.68].enumerated() { l.fill(Path(CGRect(x: -R * 0.14, y: R * yy, width: R * 0.28, height: R * 0.075)), with: .color(Qb.c(j == 0 ? hex : Qb.mustard))) }
            Qb.box(l, CGRect(x: -R * 0.24, y: R * 0.84, width: R * 0.48, height: R * 0.2), R * 0.1, hex)
        }
        // 속이 비치는 머리
        g.fill(ellipsePath(0, 0, R * 0.95, R * 0.95), with: .color(Qb.c(0xfffdf8, 0.72)))
        g.fill(ellipsePath(0, 0, R * 0.95, R * 0.95), with: .radialGradient(Gradient(colors: [c.opacity(0.06), c.opacity(0.3)]), center: .zero, startRadius: R * 0.3, endRadius: R))
        for b in r.beads {
            g.fill(ellipsePath(b.x + br * 0.1, b.y + br * 0.18, br, br), with: .color(Qb.c(0x3a2640, 0.12)))
            Qb.ball(g, b.x, b.y, br, b.c)
        }
        let flash = r.flash < 0.18 ? 1 - r.flash / 0.18 : 0
        g.volume(CGRect(x: -R, y: -R, width: R * 2, height: R * 2)) { l in
            l.stroke(ellipsePath(0, 0, R * 0.95, R * 0.95), with: .color(Qb.dark(hex, 0.2)), lineWidth: R * 0.12)
            l.stroke(ellipsePath(-R * 0.012, -R * 0.016, R * 0.95, R * 0.95), with: .color(Qb.c(Qb.mixHex(hex, 0xffffff, flash * 0.35))), lineWidth: R * 0.085)
            // 테두리 장식: 하나는 흰 물방울, 하나는 노란 별
            for j in 0..<8 {
                let a = Double(j) / 8 * TAU + (i == 0 ? 0 : TAU / 16)
                if i == 2 { l.fill(Path(roundedRect: CGRect(x: cos(a) * R * 0.95 - R * 0.03, y: sin(a) * R * 0.95 - R * 0.03, width: R * 0.06, height: R * 0.06), cornerRadius: R * 0.015), with: .color(Qb.c(0xfff0a8))) }
                else if i == 0 { l.fill(ellipsePath(cos(a) * R * 0.95, sin(a) * R * 0.95, R * 0.028, R * 0.028), with: .color(.white.opacity(0.9))) }
                else if j % 2 == 0 { l.pen(cos(a) * R * 0.95, sin(a) * R * 0.95, k: R * 0.05).star(0, 0, 1, Qb.c(0xfff0a8), a) }
            }
        }
        var shine = Path()
        shine.addArc(center: .zero, radius: R * 0.7, startAngle: .degrees(198), endAngle: .degrees(252), clockwise: false)
        g.stroke(shine, with: .color(.white.opacity(0.75)), style: StrokeStyle(lineWidth: R * 0.08, lineCap: .round))
        g.fill(ellipsePath(-R * 0.2, -R * 0.68, R * 0.045, R * 0.045), with: .color(.white.opacity(0.75)))
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        guard W > 0, rattles.count == n else { return }
        switch phase {
        case .began:
            let hit = rattles.indices.first { i in
                let r = rattles[i]
                return r.held == nil && (hypot(p.x - r.x, p.y - r.y) < R * 1.25 || (abs(p.x - r.x) < R * 0.5 && p.y > r.y && p.y < r.y + R * 2.5))
            }
            if let i = hit {
                rattles[i].held = id; rattles[i].grab = CGPoint(x: rattles[i].x - p.x, y: rattles[i].y - p.y)
                for j in rattles[i].beads.indices { rattles[i].beads[j].vx += .random(in: -500...500); rattles[i].beads[j].vy -= .random(in: 200...600) }   // 잡는 순간 달그락
                S.pop(); S.tick(i * 3); Haptic.buzz(5); rattles[i].flash = 0
            } else if let j = (0..<pals).first(where: { hypot(p.x - pal($0).x, p.y - (palY - palR * 1.5)) < palR * 1.9 }) {
                poke = 0; pokeWho = j; energy = min(1, energy + 0.2); S.boing(PENTA[6 + j], 0.4); Haptic.buzz(5)       // 친구를 간질이면 까르르
                sparks.hearts(pal(j).x, palY - palR * 3.2, n: 2)
            } else {
                energy = min(1, energy + 0.08); S.tick(2); Haptic.buzz(3); sparks.add(0, p.x, p.y, vy: -120, life: 0.6, size: 0.7)
                gaze.at(p, from: CGPoint(x: W / 2, y: palY - palR * 2), reach: u * 0.35)
            }
        case .moved:
            guard let i = rattles.firstIndex(where: { $0.held == id }) else { return }
            rattles[i].x = clamp(p.x + rattles[i].grab.x, R * 0.6, W - R * 0.6)
            rattles[i].y = clamp(p.y + rattles[i].grab.y, H * 0.08 + R, H - R * 0.6)
        case .ended:
            guard let i = rattles.firstIndex(where: { $0.held == id }) else { return }
            rattles[i].held = nil; rattles[i].sx = clamp(rattles[i].vx, -1500, 1500); rattles[i].sy = clamp(rattles[i].vy, -1500, 1500)
            S.thock()
        }
    }
}

extension Play {
    static let rattle = Play(id: "rattle", name: "딸랑이", hint: "딸랑이를 잡고 흔들어요.", make: { RattlePlay() }) { g, t in
        // 까딱까딱 흔들리는 딸랑이와 속에서 구르는 구슬
        let a = sin(t * 5) * 0.24
        var h = g
        h.translateBy(x: 50, y: 86); h.rotate(by: .radians(a))
        h.stroke(ellipsePath(0, -5, 5, 5), with: .color(.coral), lineWidth: 3)
        Qb.box(h, CGRect(x: -4.5, y: -40, width: 9, height: 32), 4.5, Qb.beech)
        Qb.box(h, CGRect(x: -7, y: -40, width: 14, height: 6), 3, Qb.coral)
        h.fill(ellipsePath(0, -58, 23, 23), with: .color(Color(hex: 0xfffdf8, opacity: 0.85)))
        h.fill(ellipsePath(0, -58, 23, 23), with: .color(Color.coral.opacity(0.18)))
        for (i, c) in [Qb.mustard, Qb.sky, Qb.sage, Qb.plum].enumerated() {
            let bx = (Double(i) - 1.5) * 8.5 - a * 22, by = -45 - Double(i % 2) * 7 - abs(a) * 26 * Double((i + 1) % 2)
            Qb.ball(h, clamp(bx, -14, 14), by, 5, c)
        }
        h.stroke(ellipsePath(0, -58, 23, 23), with: .color(Qb.dark(Qb.coral, 0.15)), lineWidth: 6)
        h.stroke(ellipsePath(-0.4, -58.5, 23, 23), with: .color(.coral), lineWidth: 4.2)
        h.stroke(Path { $0.addArc(center: CGPoint(x: 0, y: -58), radius: 16, startAngle: .degrees(200), endAngle: .degrees(250), clockwise: false) }, with: .color(.white.opacity(0.8)), style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
    }
}
