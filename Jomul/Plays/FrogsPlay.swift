import SwiftUI

/// 개구리 잡기: 연못 연잎 위로 개구리가 폴짝 올라와 개굴 운다. 톡 치면 포물선을 그리며 물가의 나무통으로 뛰어든다.
/// 놓친 개구리는 풍덩 들어갔다가 다른 연잎으로 다시 나온다(잃는 것은 없다). 통이 가득 차면 다 같이 손을 흔들고
/// 차례로 연못에 돌아가 새 판이 열린다. 물을 치면 물결, 빈 연잎은 출렁, 통을 두드리면 안의 개구리가 폴짝, 잠자리는 휙 달아난다.
final class FrogsPlay: ToyModel {
    /// st: 0 물속, 1 연잎으로 올라오는 중, 2 앉아 있음, 3 풍덩, 4 통으로 뛰는 중, 5 통 안, 6 연못으로 돌아가는 중
    private struct Frog {
        var c: Int
        var st = 0, pad = -1, slot = -1
        var t = 0.0, wait = 0.0, stay = 4.0, side = 1.0, seed = 0.0, poke = 9.0, croak = 9.0, s0 = 1.0
        var flip = false
        var from = CGPoint.zero, to = CGPoint.zero
    }
    private struct Pad { var x: Double, y: Double, s: Double, rot: Double; var bob = 9.0 }
    private struct Ring { var x: Double, y: Double; var t = 0.0, s = 1.0 }
    private struct Pose { var x = 0.0, y = 0.0, r = 1.0, sx = 1.0, sy = 1.0, rot = 0.0, ext = 0.0; var clip: Double?; var top = false, show = true }
    /// 몸 색과 배 색: 연잎(청록)에 묻히지 않게 밝고 따뜻한 쪽으로
    static let skins: [(UInt32, UInt32)] = [(0x9ed24f, 0xf3f7c4), (0x6cc46a, 0xe2f3bf), (0xf2b23e, 0xfdeebc), (0xb49ce8, 0xece4fb), (0xef8fa8, 0xfde0e6), (0xc7d94a, 0xf8f8c8), (0xf28a4a, 0xfde2c4)]

    private var clock = Clock(), sparks = Sparks()
    private var W = 0.0, H = 0.0
    private var frogs: [Frog] = [], pads: [Pad] = [], rings: [Ring] = [], lilies: [CGPoint] = []
    private var party = -1.0, round = 0, caught = 0, bucketWob = 9.0, netWob = 9.0, bushWob = 9.0
    private var fingers: [Int: CGPoint] = [:]
    private var flyOff = [CGPoint](repeating: .zero, count: 2)
    private let demo = Int(ProcessInfo.processInfo.environment["JOMUL_DEMO"] ?? "") ?? 0
    private var demoDone = false

    // MARK: 자리

    private var wide: Bool { W > H * 1.15 }
    private var big: Bool { Qb.big(W, H) }
    private var fr: Double { clamp(min(W, H) * 0.09, 32, 50) }            // 개구리 몸 반지름
    private var pr: Double { fr * 1.5 }                                   // 연잎 반지름
    private var cap: Int { big ? 7 : 5 }                                  // 통에 들어가는 수
    private var maxOut: Int { big ? 4 : 3 }                               // 한꺼번에 나와 있는 수
    private var horizon: Double { H * (wide && !big ? 0.2 : 0.15) }
    private var bankW: Double { wide ? max(fr * 6.6, W * 0.27) : 0 }
    private var bankH: Double { wide ? 0 : max(fr * 4.9, H * 0.23) }
    private var bw: Double { fr * (big ? 7.2 : 5.7) }
    private var bh: Double { fr * 2.6 }
    private var base: CGPoint {
        if wide { return CGPoint(x: W - bankW * 0.52, y: H * (big ? 0.8 : 0.94)) }
        return CGPoint(x: W * (big ? 0.56 : 0.6), y: H - bankH * (big ? 0.3 : 0.17))
    }
    private var rimY: Double { base.y - bh }
    private func slotPos(_ j: Int) -> CGPoint {
        let n1 = (cap + 1) / 2, back = j < n1, n = back ? n1 : cap - n1, k = back ? j : j - n1
        return CGPoint(x: base.x + (Double(k) - Double(n - 1) / 2) * fr * 1.58, y: rimY + (back ? -fr * 0.56 : fr * 0.04))
    }
    private func sit(_ pd: Pad) -> CGPoint { CGPoint(x: pd.x, y: pd.y - fr * pd.s * 0.7 + abs(N2.wob(pd.bob, 0.6, 16)) * 4) }
    private func hash(_ i: Int) -> Double { let v = sin(Double(i) * 12.9898 + 4.1) * 43758.5453; return v - floor(v) }
    private func flyPos(_ i: Int, _ T: Double) -> CGPoint {
        let a = T * 0.33 + Double(i) * 2.6, cx = (W - bankW) * 0.5, cy = horizon + (H - bankH - horizon) * (i == 0 ? 0.3 : 0.62)
        return CGPoint(x: cx + cos(a) * (W - bankW) * 0.36 + cos(a * 2.7) * 18 + flyOff[i].x, y: cy + sin(a * 1.7) * fr * 1.5 + sin(T * 5 + Double(i)) * 3 + flyOff[i].y)
    }

    /// 연잎을 엇갈린 줄로 놓는다(먼 줄은 조금 작게). 판마다 조금씩 자리가 다르다.
    private func layout() {
        let x0 = pr + 12, x1 = W - bankW - pr - (wide ? 34 : 12)
        let y0 = horizon + fr * 2.7, y1 = wide ? H - pr * 0.6 - 8 : H - bankH - pr * 0.85
        let n = clamp(Int((x1 - x0) / (pr * 2.35)) + 1, 2, 5), rows = clamp(Int((y1 - y0) / (fr * 3.1)) + 1, 2, 4)
        pads = []; lilies = []
        for r in 0..<rows {
            let odd = r % 2 == 1, m = odd ? n - 1 : n, fy = Double(r) / Double(rows - 1)
            if odd {                                                     // 엇갈린 줄의 빈 끝자리에는 연꽃
                let yy = y0 + (y1 - y0) * fy
                if big || r % 4 == 1 { lilies.append(CGPoint(x: x0 - pr * 0.1, y: yy + fr * 0.3)) }
                if big || r % 4 == 3 || rows < 4 { lilies.append(CGPoint(x: x1 + pr * 0.1, y: yy - fr * 0.2)) }
            }
            for j in 0..<m {
                let fx = (Double(j) + (odd ? 0.5 : 0)) / Double(n - 1), h1 = hash(r * 7 + j + round * 13), h2 = hash(r * 11 + j * 3 + round * 5 + 2)
                pads.append(Pad(x: x0 + (x1 - x0) * fx + (h1 - 0.5) * pr * 0.3, y: y0 + (y1 - y0) * fy + (h2 - 0.5) * fr * 0.5, s: 0.86 + 0.14 * fy, rot: 0.6 + h1 * 2.2))
            }
        }
        for i in frogs.indices where frogs[i].st != 0 && frogs[i].st != 5 {
            if frogs[i].st == 4 { frogs[i].st = 5; frogs[i].t = 1 } else { frogs[i].st = 0; frogs[i].wait = Double.random(in: 0.2...1.2); frogs[i].slot = -1 }
            frogs[i].pad = -1
        }
        rings = []
    }
    private func fresh() {
        let order = Array(0..<Self.skins.count).shuffled()
        frogs = (0..<cap).map { Frog(c: order[$0 % order.count], wait: 0.3 + Double($0) * 0.45, seed: Double($0) * 1.7 + Double(round)) }
        caught = 0
    }

    // MARK: 흐름

    func tick(_ date: Date, _ size: CGSize) {
        let changed = size.width != W || size.height != H
        W = size.width; H = size.height
        guard W > 0 else { return }
        if frogs.count != cap { fresh() }
        if changed { layout() }
        let dt = clock.step(date); sparks.tick(dt)
        bucketWob += dt; netWob += dt; bushWob += dt
        for i in pads.indices { pads[i].bob += dt }
        for i in rings.indices { rings[i].t += dt }
        rings.removeAll { $0.t > 1.3 }
        for i in 0..<2 { let k = exp(-dt * 1.4); flyOff[i] = CGPoint(x: flyOff[i].x * k, y: flyOff[i].y * k) }
        if demo > 0, !demoDone, clock.T > 0.3 { demoDone = true; stage() }
        var out = frogs.filter { $0.st == 1 || $0.st == 2 }.count
        for i in frogs.indices {
            if demo != 4, demo == 0 || frogs[i].st != 4, demo == 0 || frogs[i].st != 6 || frogs[i].t < frogs[i].wait + 0.1 + Double(i % 3) * 0.2 { frogs[i].t += dt }
            frogs[i].poke += dt; frogs[i].croak += dt
            let f = frogs[i]
            switch f.st {
            case 0:
                frogs[i].wait -= dt
                guard frogs[i].wait <= 0, party < 0, out < maxOut, demo == 0 else { break }
                let free = pads.indices.filter { p in !frogs.contains { $0.pad == p } }
                guard let p = free.randomElement() else { break }
                out += 1
                frogs[i].st = 1; frogs[i].t = 0; frogs[i].pad = p; frogs[i].side = Bool.random() ? 1 : -1
                let pd = pads[p]
                ripple(pd.x + frogs[i].side * pr * pd.s * 0.45, pd.y - pr * pd.s * 0.22, 0.7)
                S.drop(PENTA[Int.random(in: 4...8)], 0.22)
            case 1:
                if f.t >= 0.42 {
                    frogs[i].st = 2; frogs[i].t = 0; frogs[i].stay = Double.random(in: 3.8...6.5); frogs[i].croak = 0
                    pads[f.pad].bob = 0; ripple(pads[f.pad].x, pads[f.pad].y, 1.3); ribbit(f.c, 0.4); S.knock(.cork, 0.4)
                }
            case 2:
                if f.croak > 2.6 + f.seed.truncatingRemainder(dividingBy: 2.1), demo == 0 { frogs[i].croak = 0; ribbit(f.c, 0.16) }
                if f.t > f.stay, demo == 0 { frogs[i].st = 3; frogs[i].t = 0; frogs[i].side = Bool.random() ? 1 : -1; S.boing(PENTA[2], 0.14) }
            case 3:
                if f.t >= 0.52 {
                    let pd = pads[f.pad], x = pd.x + f.side * pr * pd.s * 0.9, y = pd.y + pr * pd.s * 0.5
                    splash(x, y, 0.6)
                    frogs[i].st = 0; frogs[i].pad = -1; frogs[i].wait = Double.random(in: 0.7...2.0)
                }
            case 4:
                if f.t >= 0.74 {
                    frogs[i].st = 5; frogs[i].t = 0; bucketWob = 0; caught += 1
                    Cheer.good(caught); S.knock(.wood, 0.5)
                    sparks.burst(f.to.x, rimY, n: 7, speed: 150)
                    if frogs.allSatisfy({ $0.st == 5 }) { party = 0; Cheer.win(&sparks, base.x, rimY - fr) }
                }
            case 6:
                let tt = f.t - f.wait
                if tt >= 0, tt - dt < 0 { S.boing(PENTA[(f.slot * 2 + 3) % 10], 0.4); bucketWob = 0.15 }
                if tt >= 0.72 { splash(f.to.x, f.to.y, 0.8); frogs[i].st = 0; frogs[i].slot = -1; frogs[i].wait = 9 }
            default: break
            }
        }
        guard party >= 0 else { return }
        if demo != 2 { party += dt }
        if party < 2.6, Int(party / 0.32) != Int((party - dt) / 0.32) { let k = Int(party / 0.32); ribbit(k, 0.3); frogs[k % frogs.count].croak = 0 }
        if party >= 2.6, party - dt < 2.6 {                       // 차례로 연못에 돌아간다
            for i in frogs.indices {
                let pd = pads[(i * 3 + round) % pads.count], side = i % 2 == 0 ? 1.0 : -1.0
                frogs[i].st = 6; frogs[i].t = 0; frogs[i].wait = 0.15 + Double(frogs[i].slot) * 0.17; frogs[i].flip = i % 2 == 1
                frogs[i].from = slotPos(frogs[i].slot); frogs[i].to = CGPoint(x: pd.x + side * pr * pd.s * 0.3, y: pd.y + pr * pd.s * 0.52)
            }
        }
        if party > 3, frogs.allSatisfy({ $0.st == 0 }) {                     // 새 판: 색도 연잎 자리도 바뀐다
            party = -1; round += 1; fresh(); layout()
            S.glass(PENTA[5], 0.3)
        }
    }

    /// (확인용) 1: 놀이 한가운데(통에 둘, 연잎에 셋, 하나는 날아가는 중) 2: 통이 가득 차 손 흔들기 3: 연못으로 돌아가는 중
    private func stage() {
        if demo == 4 {                                                       // 4: 솟아오르는 중·풍덩 하는 중(물에 잠긴 데가 잘리는지)
            for (i, q) in [(1, 0.12), (1, 0.3), (3, 0.3), (3, 0.44)].enumerated() where i < frogs.count { frogs[i].st = q.0; frogs[i].t = q.1; frogs[i].pad = i * 2 % pads.count; frogs[i].side = i % 2 == 0 ? 1 : -1 }
            return
        }
        for i in frogs.indices {
            if demo >= 2 || i < 2 { frogs[i].st = 5; frogs[i].slot = i; frogs[i].t = 2 }
            else if i < 4, i < pads.count { frogs[i].st = 2; frogs[i].pad = [1, pads.count - 2, 3][i - 2]; frogs[i].t = 1; frogs[i].croak = i == 2 ? 0.25 : 9 }
        }
        if demo == 1, let i = frogs.indices.last {
            let pd = pads[pads.count / 2]
            frogs[i].st = 4; frogs[i].slot = 2; frogs[i].from = sit(pd); frogs[i].to = CGPoint(x: slotPos(2).x, y: slotPos(2).y - fr * 1.2); frogs[i].s0 = pd.s; frogs[i].t = 0.4
        }
        if demo >= 2 { party = demo == 2 ? 1.0 : 2.55 }
    }

    private func ripple(_ x: Double, _ y: Double, _ s: Double) { rings.append(Ring(x: x, y: y, s: s)); if rings.count > 40 { rings.removeFirst() } }
    private func splash(_ x: Double, _ y: Double, _ v: Double) {
        ripple(x, y, 1.4 * v + 0.4); S.splash(0.22 * v); S.drop(PENTA[Int.random(in: 1...4)], 0.25 * v)
        for j in 0..<7 { sparks.add(3, x, y, vx: (Double(j) - 3) * 28 * v, vy: -150 * v - Double(j % 3) * 50, life: 0.6, c: .white.opacity(0.9), size: 0.9) }
    }
    /// 개굴: 낮게 두 번 튕기는 소리(색마다 높이가 다르다)
    private func ribbit(_ c: Int, _ v: Double) {
        let f = [98.0, 110, 123.5, 130.8, 146.8, 165, 174.6][abs(c) % 7]
        S.boing(f, v); S.squish(v * 0.5)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.14) { S.boing(f * 1.26, v * 0.8) }
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        guard W > 0 else { return }
        if phase == .ended { fingers[id] = nil; return }
        fingers[id] = p
        guard phase == .began else { return }
        // 개구리: 넉넉하게 잡힌다
        var best = -1, bd = max(40, fr * 1.5)
        for i in frogs.indices where frogs[i].st == 1 || frogs[i].st == 2 || (frogs[i].st == 3 && frogs[i].t < 0.2) {
            let s = sit(pads[frogs[i].pad]), d = hypot(p.x - s.x, p.y - s.y)
            if d < bd { bd = d; best = i }
        }
        if best >= 0 { leap(best); return }
        // 통과 그 안의 개구리
        if abs(p.x - base.x) < bw * 0.6, p.y > rimY - fr * 1.5, p.y < base.y + 14 {
            bucketWob = 0; S.knock(.wood, 0.6); S.wood(PENTA[1] * 0.5, 0.3); Haptic.buzz(6)
            var k = 0
            for i in frogs.indices where frogs[i].st == 5 { frogs[i].poke = Double(k) * -0.07; k += 1 }
            if k > 0 { ribbit(Int.random(in: 0..<7), 0.35); sparks.hearts(base.x, rimY - fr * 1.6, n: 1) }
            return
        }
        for i in 0..<(big ? 2 : 1) {                                         // 잠자리
            let q = flyPos(i, clock.T)
            if hypot(p.x - q.x, p.y - q.y) < 52 {
                let d = max(1, hypot(q.x - p.x, q.y - p.y) + 1), a = Double.random(in: -0.6...0.6)
                flyOff[i] = CGPoint(x: (q.x - p.x) / d * 60 + cos(a) * 110 * (Bool.random() ? 1 : -1), y: -90 + sin(a) * 40)
                S.glass(PENTA[8] * 2, 0.3); S.tick(4); Haptic.buzz(4); sparks.add(0, q.x, q.y, vy: -60, life: 0.5, c: .white, size: 0.6)
                return
            }
        }
        if let i = pads.indices.first(where: { abs(p.x - pads[$0].x) < pr * pads[$0].s && abs(p.y - pads[$0].y) < pr * pads[$0].s * 0.55 }) {   // 빈 연잎: 출렁
            pads[i].bob = 0; ripple(pads[i].x, pads[i].y, 1.3); S.wood(PENTA[i % 10], 0.3); S.drop(PENTA[3], 0.15); Haptic.buzz(4)
            return
        }
        let inWater = wide ? (p.x < W - bankW && p.y > horizon) : (p.y > horizon && p.y < H - bankH)
        if inWater {
            ripple(p.x, p.y, 1); S.drop(PENTA[Int.random(in: 3...8)], 0.32); Haptic.buzz(4)
            for j in 0..<4 { sparks.add(3, p.x, p.y, vx: (Double(j) - 1.5) * 34, vy: -120 - Double(j % 2) * 40, life: 0.5, c: .white.opacity(0.9), size: 0.8) }
        } else {
            if p.y > horizon { netWob = 0 } else { bushWob = 0 }
            S.tick(Int.random(in: 0...4)); S.crunch(0.12); Haptic.buzz(3)
            sparks.add(0, p.x, p.y, vy: -80, life: 0.5, c: Qb.c(0xfff3a8), size: 0.6)
        }
    }

    private func leap(_ i: Int) {
        guard frogs[i].pad >= 0 else { return }
        let pd = pads[frogs[i].pad], q = pose(frogs[i]), slot = frogs.filter { $0.st == 4 || $0.st == 5 }.count
        guard slot < cap else { return }
        pads[frogs[i].pad].bob = 0; ripple(pd.x, pd.y, 1.5)
        frogs[i].from = CGPoint(x: q.x, y: q.y); frogs[i].s0 = pd.s
        frogs[i].slot = slot; frogs[i].to = CGPoint(x: slotPos(slot).x, y: slotPos(slot).y - fr * 1.2)
        frogs[i].st = 4; frogs[i].t = 0; frogs[i].pad = -1; frogs[i].flip = slot % 3 == 2; frogs[i].croak = 9
        S.pop(); S.boing(PENTA[4 + slot % 5], 0.5); Haptic.buzz(8)
        sparks.burst(q.x, q.y, n: 6, speed: 130, colors: [.white, Qb.c(0xfff3a8)])
    }

    /// 개구리가 지금 있는 자리와 몸짓
    private func pose(_ f: Frog) -> Pose {
        var q = Pose(); q.r = fr
        switch f.st {
        case 1, 2, 3:
            guard pads.indices.contains(f.pad) else { q.show = false; return q }
            let pd = pads[f.pad], s = sit(pd); q.r = fr * pd.s
            if f.st == 2 {
                let w = N2.wob(f.t, 0.45, 20) * 0.2 + N2.wob(f.poke, 0.4, 24) * 0.15
                q.x = s.x; q.y = s.y; q.sy = 1 - w + sin(clock.T * 2.2 + f.seed) * 0.02; q.sx = 1 + w * 0.7
            } else if f.st == 1 {                                            // 연잎 뒤 물에서 솟아 폴짝
                let e = min(1, f.t / 0.42), wl = pd.y - pr * pd.s * 0.22, y0 = wl + q.r
                q.x = s.x + f.side * pr * pd.s * 0.45 * (1 - e); q.y = y0 + (s.y - y0) * e - sin(e * .pi) * q.r * 1.5
                q.ext = sin(e * .pi); q.sy = 1 + 0.18 * sin(e * .pi); q.sx = 1 - 0.1 * sin(e * .pi)
                if e < 0.5 { q.clip = wl }
            } else {                                                         // 움츠렸다가 머리부터 풍덩
                let a = min(1, f.t / 0.12), e = clamp((f.t - 0.12) / 0.4, 0, 1), wl = pd.y + pr * pd.s * 0.5, y1 = wl + q.r
                q.x = s.x + f.side * pr * pd.s * 0.9 * e; q.y = s.y + (y1 - s.y) * e * e - sin(e * .pi) * q.r * 1.1
                q.sy = e > 0 ? 1 + 0.2 * sin(e * .pi) : 1 - 0.25 * a; q.sx = e > 0 ? 1 : 1 + 0.15 * a
                q.rot = f.side * e * 1.9; q.ext = e
                if e > 0.45 { q.clip = wl }
            }
        case 4:
            let a = min(1, f.t / 0.12), e = clamp((f.t - 0.12) / 0.62, 0, 1), dir = f.to.x >= f.from.x ? 1.0 : -1.0
            let dist = hypot(f.to.x - f.from.x, f.to.y - f.from.y), h = max(fr * 2.6, dist * 0.32)
            q.x = f.from.x + (f.to.x - f.from.x) * e; q.y = f.from.y + (f.to.y - f.from.y) * e - 4 * h * e * (1 - e)
            q.r = fr * (f.s0 + (0.78 - f.s0) * e)
            q.sy = e > 0 ? 1 + 0.22 * sin(e * .pi) : 1 - 0.3 * a; q.sx = e > 0 ? 1 - 0.1 * sin(e * .pi) : 1 + 0.2 * a
            q.rot = e > 0 ? (f.flip ? dir * e * TAU : dir * 0.55 * cos(e * .pi)) : 0
            q.ext = sin(e * .pi); q.top = true
        case 5, 6:
            let s = slotPos(f.slot), tt = f.t - f.wait
            q.r = fr * 0.78
            if f.st == 6, tt >= 0 {
                let e = min(1, tt / 0.72), dir = f.to.x >= s.x ? 1.0 : -1.0, y1 = f.to.y + fr, dist = hypot(f.to.x - s.x, y1 - s.y), h = max(fr * 3, dist * 0.3)
                q.x = s.x + (f.to.x - s.x) * e; q.y = s.y + (y1 - s.y) * e - 4 * h * e * (1 - e)
                q.r = fr * (0.78 + 0.2 * e); q.sy = 1 + 0.22 * sin(e * .pi); q.sx = 1 - 0.1 * sin(e * .pi)
                q.rot = f.flip ? dir * e * TAU : dir * (0.5 - e) * 1.2 + dir * e * e * 2.2
                q.ext = sin(min(1, e * 1.4) * .pi * 0.5); q.top = true
                if e > 0.6 { q.clip = f.to.y }
            } else {
                let drop = f.st == 5 ? max(0, 1 - f.t / 0.16) : 0, a = f.st == 6 ? clamp((tt + 0.14) / 0.14, 0, 1) : 0
                let w = (f.st == 5 ? N2.wob(f.t - 0.16, 0.5, 20) * 0.22 : 0) + N2.wob(f.poke, 0.45, 22) * 0.2 + a * 0.3
                var hop = abs(N2.wob(f.poke, 0.45, 11)) * fr * 0.55
                if party >= 0, party < 2.6 { hop += abs(sin((party * 2.1 + Double(f.slot) * 0.3) * .pi)) * fr * 0.4 }
                q.x = s.x; q.y = s.y - drop * fr * 1.2 - hop; q.sy = 1 - w; q.sx = 1 + w * 0.7
            }
        default: q.show = false
        }
        return q
    }

    // MARK: 그림

    /// 개구리 한 마리. (x, y)는 몸 가운데, r은 몸 반지름. 발바닥(y + 0.9r)을 축으로 눌리고 늘어난다.
    static func art(_ ctx: GraphicsContext, _ x: Double, _ y: Double, _ r: Double, skin: Int, sx: Double = 1, sy: Double = 1, rot: Double = 0, ext: Double = 0,
                    puff: Double = 0, open: Double = 0, wave: Double = 0, look: CGPoint = .zero, shut: Double = 0, joy: Bool = false) {
        let hex = skins[abs(skin) % skins.count]
        var g = ctx
        g.translateBy(x: x, y: y); g.rotate(by: .radians(rot))
        g.translateBy(x: 0, y: r * 0.9); g.scaleBy(x: sx, y: sy); g.translateBy(x: 0, y: -r * 0.9)
        g.volume(CGRect(x: -r * 1.5, y: -r * 1.2, width: r * 3, height: r * 3)) { l in
            let d = Pen(g: l, k: r), body = Qb.c(hex.0), dk = Qb.dark(hex.0, 0.2), lt = Qb.lite(hex.0, 0.3), belly = Qb.c(hex.1)
            for s in [-1.0, 1.0] {                                           // 뒷다리: 앉으면 접히고 뛰면 쭉 뻗는다
                if ext > 0.05 {
                    d.l([(s * 0.55, 0.55), (s * 0.82, 0.85 + ext * 0.3), (s * 0.55, 1.05 + ext * 0.7)], dk, 0.3)
                    d.e(s * 0.55, 1.1 + ext * 0.7, 0.3, 0.15, lt)
                } else {
                    d.e(s * 0.8, 0.52, 0.42, 0.36, dk, s * 0.35)
                    d.e(s * 0.95, 0.86, 0.38, 0.13, body)
                    for j in 0..<3 { d.e(s * (0.72 + Double(j) * 0.22), 0.93, 0.1, 0.07, lt) }
                }
            }
            Qb.solid(l, ellipsePath(0, r * 0.18, r, r * 0.8), hex.0, shade: 0.8)
            d.e(-0.76, 0.02, 0.1, 0.07, dk, 0.5); d.e(0.74, -0.06, 0.08, 0.06, dk, -0.5); d.e(0.86, 0.14, 0.06, 0.05, dk)
            d.e(0, 0.5, 0.64, 0.45, belly)
            if puff > 0.03 {                                                 // 울음주머니
                d.e(0, 0.52, 0.4 + puff * 0.34, 0.24 + puff * 0.3, belly)
                d.e(-0.14 - puff * 0.1, 0.42 - puff * 0.08, 0.1 + puff * 0.06, 0.05 + puff * 0.04, .white.opacity(0.75), -0.5)
            }
            for s in [-1.0, 1.0] {                                           // 툭 튀어나온 눈
                let ex = s * 0.5, ey = -0.46
                d.e(ex, ey + 0.03, 0.4, 0.4, dk); d.e(ex, ey, 0.39, 0.39, body)
                if joy { d.l([(ex - 0.2, ey + 0.08), (ex, ey - 0.1), (ex + 0.2, ey + 0.08)], .ink, 0.08); continue }
                d.e(ex, ey, 0.28, 0.29, .white)
                let px = ex + look.x * 0.1, py = ey + look.y * 0.09
                d.e(px, py, 0.16, 0.18, .ink); d.e(px - 0.06, py - 0.07, 0.06, 0.06, .white)
                if shut > 0.05 {
                    var k = l; k.clip(to: ellipsePath(ex * r, ey * r, r * 0.3, r * 0.31))
                    k.fill(Path(CGRect(x: (ex - 0.32) * r, y: (ey - 0.32) * r, width: r * 0.64, height: r * 0.64 * shut)), with: .color(body))
                }
            }
            for s in [-1.0, 1.0] { d.e(s * 0.09, -0.1, 0.035, 0.03, dk); d.e(s * 0.74, 0.17, 0.13, 0.08, Qb.c(0xf0807a, 0.5)) }
            if open > 0.05 {
                d.e(0, 0.17, 0.34, 0.08 + open * 0.24, Qb.c(0x7a2a3a)); d.e(0, 0.17 + open * 0.14, 0.2, 0.04 + open * 0.08, Qb.c(0xf0879a))
            } else {
                var m = Path(); m.move(to: CGPoint(x: -0.52 * r, y: 0.06 * r)); m.addQuadCurve(to: CGPoint(x: 0.52 * r, y: 0.06 * r), control: CGPoint(x: 0, y: 0.42 * r))
                l.stroke(m, with: .color(Qb.dark(hex.0, 0.6)), style: StrokeStyle(lineWidth: max(2, r * 0.07), lineCap: .round))
            }
            for s in [-1.0, 1.0] {                                           // 앞발: 손 흔들기 / 뛸 때 벌리기 / 가지런히
                if wave > 0 {
                    let a = sin(wave * 11 + s) * 0.14
                    d.l([(s * 0.8, 0.3), (s * (1.16 + a), -0.3)], dk, 0.2); d.e(s * (1.2 + a), -0.4, 0.2, 0.2, lt)
                    for j in -1...1 { d.e(s * (1.2 + a) + Double(j) * 0.14, -0.56, 0.07, 0.08, lt) }
                } else if ext > 0.05 {
                    d.l([(s * 0.62, 0.3), (s * 0.98, 0.12 - ext * 0.45)], dk, 0.18); d.e(s * 1.0, 0.06 - ext * 0.45, 0.15, 0.15, lt)
                } else {
                    d.e(s * 0.4, 0.9, 0.2, 0.11, lt); for j in -1...1 { d.e(s * 0.4 + Double(j) * 0.13, 0.96, 0.07, 0.06, lt) }
                }
            }
        }
    }

    private func drawFrog(_ ctx: GraphicsContext, _ f: Frog, _ T: Double) {
        let q = pose(f)
        guard q.show else { return }
        var g = ctx
        if let wl = q.clip { g.clip(to: Path(CGRect(x: -BLEED, y: -BLEED, width: W + BLEED * 2, height: wl + BLEED))) }
        var puff = 0.3 * pow(max(0, sin(T * 1.4 + f.seed * 2)), 2), open = 0.0
        if f.croak < 0.55 { let c = sin(f.croak / 0.55 * .pi); puff = max(puff, c); open = c * 0.45 }
        let waving = party >= 0 && party < 2.6 && f.st == 5, flying = q.top
        if waving { open = 0.55 + 0.3 * sin(party * 9 + f.seed) }
        if flying { open = 0.8; puff = 0 }
        var target = fingers.values.min { hypot($0.x - q.x, $0.y - q.y) < hypot($1.x - q.x, $1.y - q.y) }
        if target == nil { target = flyPos(0, T) }
        let happy = waving || f.poke < 0.5 || (f.st == 5 && f.t < 0.7)
        Self.art(g, q.x, q.y, q.r, skin: f.c, sx: q.sx, sy: q.sy, rot: q.rot, ext: q.ext, puff: f.st == 2 || f.st == 5 ? puff : 0, open: open,
                 wave: waving ? party + 0.01 : 0, look: N2.look(CGPoint(x: q.x, y: q.y), target, reach: 220), shut: N2.blink(T, f.seed + 1), joy: happy)
    }

    private func reeds(_ ctx: GraphicsContext, _ x: Double, _ y: Double, _ k: Double, _ T: Double, n: Int = 3, seed: Int = 0, wob: Double = 0) {
        for j in 0..<n {
            let h = hash(seed * 9 + j), sway = sin(T * 0.9 + h * 6) * k * 0.07 + wob * k * 0.14
            let bx = x + (Double(j) - Double(n - 1) / 2) * k * 0.2, top = CGPoint(x: bx + sway + (h - 0.5) * k * 0.3, y: y - k * (0.7 + h * 0.5))
            var p = Path(); p.move(to: CGPoint(x: bx, y: y)); p.addQuadCurve(to: top, control: CGPoint(x: bx, y: y - k * 0.5))
            ctx.stroke(p, with: .color(Qb.c(j % 2 == 0 ? 0x6fae6a : 0x8cc47c)), style: StrokeStyle(lineWidth: max(3, k * 0.06), lineCap: .round))
            guard j % 2 == 0 else { continue }
            var g = ctx; g.translateBy(x: top.x, y: top.y); g.rotate(by: .radians(sway / k * 2))
            g.fill(Path(roundedRect: CGRect(x: -k * 0.06, y: -k * 0.04, width: k * 0.12, height: k * 0.3), cornerRadius: k * 0.06), with: .color(Qb.c(0x9a6a48)))
            g.fill(Path(roundedRect: CGRect(x: -k * 0.04, y: -k * 0.02, width: k * 0.035, height: k * 0.24), cornerRadius: k * 0.02), with: .color(.white.opacity(0.25)))
        }
    }
    private func flower(_ ctx: GraphicsContext, _ x: Double, _ y: Double, _ k: Double, _ hex: UInt32, _ T: Double) {
        let sway = sin(T * 1.2 + x) * k * 0.08
        var st = Path(); st.move(to: CGPoint(x: x, y: y)); st.addQuadCurve(to: CGPoint(x: x + sway, y: y - k), control: CGPoint(x: x, y: y - k * 0.5))
        ctx.stroke(st, with: .color(Qb.c(0x6fae6a)), style: StrokeStyle(lineWidth: max(2.5, k * 0.1), lineCap: .round))
        ctx.fill(ellipsePath(x + k * 0.2, y - k * 0.35, k * 0.22, k * 0.1, -0.5), with: .color(Qb.c(0x7cbc74)))
        for j in 0..<5 { let a = Double(j) * TAU / 5 + T * 0.2; ctx.fill(ellipsePath(x + sway + cos(a) * k * 0.2, y - k + sin(a) * k * 0.2, k * 0.16, k * 0.16), with: .color(Qb.c(hex))) }
        ctx.fill(ellipsePath(x + sway, y - k, k * 0.13, k * 0.13), with: .color(Qb.c(0xfbe08a)))
    }
    /// 물 위에 뜬 연꽃
    private func lotus(_ ctx: GraphicsContext, _ x: Double, _ y: Double, _ k: Double, _ T: Double) {
        let yy = y + sin(T * 1.1 + x * 0.05) * 1.5
        ctx.fill(ellipsePath(x, yy + k * 0.2, k * 1.05, k * 0.42), with: .color(Qb.c(0x2f7f9a, 0.2)))
        ctx.fill(ellipsePath(x, yy + k * 0.1, k, k * 0.4), with: .color(Qb.c(0x58ad8c)))
        for (a, c) in [(-1.1, 0xf6b6c8), (1.1, 0xf6b6c8), (-0.55, 0xf9c9d6), (0.55, 0xf9c9d6), (0.0, 0xfde0e8)] as [(Double, UInt32)] {
            var g = ctx; g.translateBy(x: x, y: yy); g.rotate(by: .radians(a))
            g.fill(ellipsePath(0, -k * 0.42, k * 0.22, k * 0.46), with: .color(Qb.c(c)))
        }
        ctx.fill(ellipsePath(x, yy - k * 0.04, k * 0.16, k * 0.1), with: .color(Qb.c(0xfbe08a)))
    }
    private func padArt(_ ctx: GraphicsContext, _ pd: Pad, _ T: Double) {
        let rx = pr * pd.s, dip = abs(N2.wob(pd.bob, 0.6, 16)) * 4, y = pd.y + sin(T * 1.1 + pd.rot * 5) * 1.5 + dip
        ctx.fill(ellipsePath(pd.x, y + rx * 0.1, rx * 1.05, rx * 0.44), with: .color(Qb.c(0x2f7f9a, 0.22)))
        var g = ctx; g.translateBy(x: pd.x, y: y); g.scaleBy(x: 1, y: 0.42); g.rotate(by: .radians(pd.rot))
        func leaf(_ r: Double) -> Path { var p = Path(); p.move(to: .zero); p.addArc(center: .zero, radius: r, startAngle: .radians(0.2), endAngle: .radians(TAU - 0.2), clockwise: false); p.closeSubpath(); return p }
        var under = g; under.translateBy(x: 0, y: rx * 0.14)
        under.fill(leaf(rx), with: .color(Qb.c(0x3f9478)))
        g.fill(leaf(rx), with: .color(Qb.c(0x58ad8c)))
        g.fill(leaf(rx * 0.9), with: .color(Qb.c(0x6cbd98)))
        for j in 1..<7 { let a = 0.2 + Double(j) * (TAU - 0.4) / 7; g.stroke(Path { $0.move(to: CGPoint(x: cos(a) * rx * 0.14, y: sin(a) * rx * 0.14)); $0.addLine(to: CGPoint(x: cos(a) * rx * 0.78, y: sin(a) * rx * 0.78)) }, with: .color(Qb.c(0x4a9e80, 0.6)), style: StrokeStyle(lineWidth: max(2, rx * 0.045), lineCap: .round)) }
        g.fill(ellipsePath(-rx * 0.35, -rx * 0.45, rx * 0.3, rx * 0.16, -0.5), with: .color(.white.opacity(0.18)))
    }
    private func dragonfly(_ ctx: GraphicsContext, _ i: Int, _ T: Double) {
        let p = flyPos(i, T), p0 = flyPos(i, T - 0.05), dir = p.x >= p0.x ? 1.0 : -1.0, k = clamp(fr * 0.42, 14, 20)
        ctx.fill(ellipsePath(p.x, p.y + fr * 1.3, k * 0.9, k * 0.18), with: .color(Qb.c(0x2f7f9a, 0.14)))
        var g = ctx; g.translateBy(x: p.x, y: p.y); g.scaleBy(x: dir, y: 1); g.rotate(by: .radians(-0.12))
        let flap = sin(T * 46 + Double(i))
        for s in [-1.0, 1.0] { for w in [0.0, 1.0] {
            var q = g; q.translateBy(x: k * (0.15 - w * 0.45), y: 0); q.rotate(by: .radians(s * (0.9 + flap * 0.35) + w * s * 0.25)); q.scaleBy(x: 1, y: s)
            q.fill(ellipsePath(0, -k * 0.75, k * 0.24, k * 0.75), with: .color(.white.opacity(0.7)))
            q.stroke(ellipsePath(0, -k * 0.75, k * 0.24, k * 0.75), with: .color(Qb.c(0x8fd0e0, 0.9)), lineWidth: 1.5)
        } }
        let col: UInt32 = i == 0 ? 0xe8604a : 0x4fa3dc
        g.stroke(Path { $0.move(to: CGPoint(x: -k * 0.2, y: 0)); $0.addLine(to: CGPoint(x: -k * 1.7, y: k * 0.12)) }, with: .color(Qb.c(col)), style: StrokeStyle(lineWidth: k * 0.2, lineCap: .round))
        g.fill(ellipsePath(0, 0, k * 0.4, k * 0.27), with: .color(Qb.dark(col, 0.1)))
        g.fill(ellipsePath(k * 0.5, -k * 0.03, k * 0.27, k * 0.26), with: .color(Qb.c(col)))
        g.fill(ellipsePath(k * 0.6, -k * 0.1, k * 0.1, k * 0.11), with: .color(.ink)); g.fill(ellipsePath(k * 0.57, -k * 0.14, k * 0.04, k * 0.04), with: .color(.white))
    }

    private func bankPath(_ off: Double) -> Path {
        var p = Path()
        if wide {
            let xb = W - bankW - off
            p.move(to: CGPoint(x: xb + 34, y: horizon - 8)); p.addQuadCurve(to: CGPoint(x: xb + 6, y: H + BLEED), control: CGPoint(x: xb - 44, y: horizon + (H - horizon) * 0.55))
            p.addLine(to: CGPoint(x: W + BLEED, y: H + BLEED)); p.addLine(to: CGPoint(x: W + BLEED, y: horizon - 8))
        } else {
            let yb = H - bankH - off
            p.move(to: CGPoint(x: -BLEED, y: yb + 16)); p.addQuadCurve(to: CGPoint(x: W + BLEED, y: yb + 10), control: CGPoint(x: W * 0.4, y: yb - 30))
            p.addLine(to: CGPoint(x: W + BLEED, y: H + BLEED)); p.addLine(to: CGPoint(x: -BLEED, y: H + BLEED))
        }
        p.closeSubpath(); return p
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0, !pads.isEmpty else { return }
        let T = clock.T, hz = horizon, fr = fr, full = CGRect(x: -BLEED, y: -BLEED, width: W + BLEED * 2, height: H + BLEED * 2)
        // 하늘과 먼 숲
        ctx.fill(Path(full), with: .linearGradient(Gradient(colors: [Qb.c(0xcdeaf3), Qb.c(0xf4f9e8)]), startPoint: CGPoint(x: 0, y: -BLEED * 0.2), endPoint: CGPoint(x: 0, y: hz)))
        for j in 0..<3 { let x = W * (0.2 + 0.3 * Double(j)) + (W * 0.7) * ((T * 0.004 + Double(j) * 0.37).truncatingRemainder(dividingBy: 1)) - W * 0.3, y = hz * (0.42 + 0.14 * Double(j % 2)), k = fr * 0.5
            for (dx, dy, rr) in [(-1.0, 0.1, 0.8), (0.0, -0.25, 1.0), (1.0, 0.1, 0.75)] { ctx.fill(ellipsePath(x + dx * k, y + dy * k, k * rr, k * rr * 0.7), with: .color(.white.opacity(0.75))) } }
        var x = -BLEED, j = 0
        while x < W + BLEED { let h = hash(j + 40), rr = fr * (1.3 + h * 1.5); ctx.fill(ellipsePath(x, hz - rr * 0.25, rr, rr * 0.9), with: .color(Qb.c(j % 2 == 0 ? 0xbfe2bc : 0xcbe9c4))); x += rr * 1.15; j += 1 }
        x = -BLEED; j = 0
        while x < W + BLEED { let h = hash(j + 90), rr = fr * (0.7 + h * 0.7); ctx.fill(ellipsePath(x, hz + 2, rr, rr * 0.75), with: .color(Qb.c(j % 2 == 0 ? 0xa3d49e : 0x97cc96))); x += rr * 1.3; j += 1 }
        // 물
        ctx.fill(Path(CGRect(x: -BLEED, y: hz, width: W + BLEED * 2, height: H - hz + BLEED)), with: .linearGradient(
            Gradient(colors: [Qb.c(0xb9e6ec), Qb.c(0x7fcadd), Qb.c(0x5eb2d2)]), startPoint: CGPoint(x: 0, y: hz), endPoint: CGPoint(x: 0, y: H)))
        ctx.fill(Path(CGRect(x: -BLEED, y: hz, width: W + BLEED * 2, height: fr * 0.5)), with: .linearGradient(
            Gradient(colors: [Qb.c(0x6fae9a, 0.4), Qb.c(0x6fae9a, 0)]), startPoint: CGPoint(x: 0, y: hz), endPoint: CGPoint(x: 0, y: hz + fr * 0.5)))
        let nGl = clamp(Int(W * H / 8000), 24, 110)
        for i in 0..<nGl {
            let hx = hash(i * 3), hy = hash(i * 3 + 1), y = hz + 12 + (H - hz) * hy, w = (12 + 26 * hash(i * 3 + 2)) * (0.5 + hy)
            let gx = -40 + (W + 80) * (hx + T * 0.006 * (1 + hy)).truncatingRemainder(dividingBy: 1)
            ctx.fill(Path(roundedRect: CGRect(x: gx - w / 2, y: y, width: w, height: 2.5 + 2 * hy), cornerRadius: 2), with: .color(.white.opacity(0.2 + 0.12 * sin(T * 1.3 + Double(i)))))
        }
        for i in 0..<(big ? 4 : 2) {                                         // 물속을 지나가는 물고기 그림자
            let dir = i % 2 == 0 ? 1.0 : -1.0, e = (T * 0.022 * (1 + Double(i) * 0.3) + hash(i + 7)).truncatingRemainder(dividingBy: 1)
            let fx = dir > 0 ? -80 + (W - bankW + 160) * e : W - bankW + 80 - (W - bankW + 160) * e, fy = hz + (H - bankH - hz) * (0.25 + 0.6 * hash(i + 3)) + sin(T + Double(i)) * 6
            var g = ctx; g.translateBy(x: fx, y: fy); g.scaleBy(x: dir, y: 1)
            g.fill(ellipsePath(0, 0, fr * 0.6, fr * 0.2), with: .color(Qb.c(0x2f6f8f, 0.16)))
            g.fill(Pen(g: g, k: fr).path([(-0.5, 0), (-0.95, -0.2 + sin(T * 6) * 0.06), (-0.95, 0.2 + sin(T * 6) * 0.06)]), with: .color(Qb.c(0x2f6f8f, 0.16)))
        }
        // 먼 물가의 부들과 연꽃
        let nR = max(3, Int((W - bankW) / (fr * 4.2)))
        for i in 0..<nR { let h = hash(i + 20); reeds(ctx, (W - bankW) * (Double(i) + 0.2 + h * 0.6) / Double(nR), hz + fr * 0.25, fr * (1.5 + h * 0.5), T, n: 3 + i % 2, seed: i, wob: N2.wob(bushWob, 0.7, 14)) }
        for (i, p) in lilies.enumerated() { lotus(ctx, p.x, p.y, fr * (0.52 + 0.1 * Double(i % 2)), T) }
        for r in rings {
            for k in 0..<2 {
                let t = r.t - Double(k) * 0.22; guard t > 0 else { continue }
                let rx = (10 + t * 62) * r.s, o = max(0, 1 - t / 1.05)
                ctx.stroke(ellipsePath(r.x, r.y, rx, rx * 0.4), with: .color(.white.opacity(0.65 * o)), lineWidth: 2.5 + 1.5 * o)
            }
        }
        // 연잎과 그 위의 개구리(먼 것부터)
        for i in pads.indices.sorted(by: { pads[$0].y < pads[$1].y }) {
            for f in frogs where f.pad == i && f.st == 1 && f.t < 0.21 { drawFrog(ctx, f, T) }
            padArt(ctx, pads[i], T)
            for f in frogs where f.pad == i && !(f.st == 1 && f.t < 0.21) { drawFrog(ctx, f, T) }
        }
        // 물가: 모래 띠, 풀밭, 풀과 꽃
        ctx.fill(bankPath(12), with: .color(.white.opacity(0.4)))
        ctx.fill(bankPath(7), with: .color(Qb.c(0xf0e2b6)))
        ctx.fill(bankPath(0), with: .linearGradient(Gradient(colors: [Qb.c(0xa9d88e), Qb.c(0x86c47a)]), startPoint: CGPoint(x: 0, y: wide ? hz : H - bankH), endPoint: CGPoint(x: 0, y: H)))
        let b = base, rx = bw / 2, ry = bw * 0.1, nw = N2.wob(netWob, 0.7, 13)
        let gx0 = wide ? W - bankW + 20 : 0.0, gx1 = W, gy0 = wide ? hz + 20 : H - bankH + 26, gy1 = H - 6
        for i in 0..<(big ? 26 : 12) {
            let tx = gx0 + (gx1 - gx0) * hash(i * 5 + 1), ty = gy0 + (gy1 - gy0) * hash(i * 5 + 2)
            if abs(tx - b.x) < rx + 10, ty > rimY - 10, ty < b.y + 6 { continue }
            for q in -1...1 { ctx.stroke(Path { $0.move(to: CGPoint(x: tx + Double(q) * 4, y: ty)); $0.addLine(to: CGPoint(x: tx + Double(q) * 9 + nw * 3, y: ty - 11 + Double(abs(q)) * 3)) }, with: .color(Qb.c(0x74b56e, 0.9)), style: StrokeStyle(lineWidth: 3, lineCap: .round)) }
        }
        let cols: [UInt32] = [0xfffaf0, 0xf6b6c8, 0xfbe08a, 0xc9b8f0]
        if wide {
            let bx = W - bankW * 0.5
            for s in [-1.0, 0.0, 1.0] { ctx.fill(ellipsePath(bx + s * fr * 1.3 + bankW * 0.12, hz + fr * 0.9 - abs(s) * fr * 0.2, fr * 1.3, fr * 1.05), with: .color(Qb.c(s == 0 ? 0x8cc884 : 0x7cbc7a))) }   // 덤불
            for (i, q) in [(-0.3, 0.42), (0.28, 0.5), (0.4, 0.36), (-0.12, 0.52)].enumerated() { flower(ctx, bx + bankW * q.0, hz + (rimY - hz) * q.1 + fr * 1.2, fr * 0.8, cols[i % 4], T) }
            reeds(ctx, W - fr * 0.5, rimY + fr * 0.6, fr * 2.4, T, n: 4, seed: 31, wob: nw)
            reeds(ctx, W - bankW + fr * 0.9, H - fr * 0.1, fr * 1.5, T, n: 3, seed: 37, wob: nw)
            if big { net(ctx, bx - bankW * 0.22, b.y + fr * 1.6, fr * 2.4, nw); reeds(ctx, W - bankW * 0.3, H - fr * 0.6, fr * 2.2, T, n: 5, seed: 41, wob: nw); flower(ctx, bx + bankW * 0.3, b.y + fr * 1.8, fr * 0.9, cols[1], T); flower(ctx, bx - bankW * 0.05, b.y + fr * 2.6, fr * 0.8, cols[2], T) }
        } else {
            let left = b.x - rx
            reeds(ctx, fr * 0.6, H - bankH * 0.42, fr * 2.5, T, n: 4, seed: 31, wob: nw)
            net(ctx, left * 0.62, b.y + fr * 0.2, min(fr * 2.5, left * 0.9), nw)
            flower(ctx, left * 0.2 + fr * 0.6, b.y + fr * 0.1, fr * 0.8, cols[1], T); flower(ctx, W - fr * 0.5, b.y - fr * 0.5, fr * 0.9, cols[0], T)
            if big {
                reeds(ctx, W - fr * 1.2, H - bankH * 0.5, fr * 2.6, T, n: 5, seed: 37, wob: nw)
                for (i, q) in [(0.12, 0.6), (0.24, 0.86), (0.8, 0.82), (0.9, 0.62), (0.7, 0.55), (0.36, 0.5)].enumerated() { flower(ctx, W * q.0, H - bankH + bankH * q.1, fr * (0.75 + 0.1 * Double(i % 3)), cols[i % 4], T) }
            }
        }
        // 나무통: 뒤 안쪽, 개구리, 앞
        let bwob = N2.wob(bucketWob, 0.5, 20)
        Qb.shadow(ctx, b.x, b.y - ry * 0.3, rx * 1.05, o: 0.2, flat: 0.2)
        var bg = ctx; bg.translateBy(x: b.x, y: b.y); bg.rotate(by: .radians(bwob * 0.035)); bg.scaleBy(x: 1 + bwob * 0.03, y: 1 - bwob * 0.04); bg.translateBy(x: -b.x, y: -b.y)
        bg.fill(ellipsePath(b.x, rimY, rx, ry), with: .color(Qb.c(0x8a6444)))
        bg.fill(ellipsePath(b.x, rimY + ry * 0.35, rx * 0.93, ry * 0.75), with: .color(Qb.c(0x6f4f38)))
        for f in frogs.filter({ $0.st == 5 || ($0.st == 6 && $0.t < $0.wait) }).sorted(by: { $0.slot < $1.slot }) { drawFrog(bg, f, T) }
        var front = Path()
        front.move(to: CGPoint(x: b.x - rx, y: rimY)); front.addQuadCurve(to: CGPoint(x: b.x + rx, y: rimY), control: CGPoint(x: b.x, y: rimY + ry * 2))
        front.addLine(to: CGPoint(x: b.x + rx * 0.84, y: b.y - ry * 0.8)); front.addQuadCurve(to: CGPoint(x: b.x - rx * 0.84, y: b.y - ry * 0.8), control: CGPoint(x: b.x, y: b.y + ry * 0.9)); front.closeSubpath()
        bg.volume(front.boundingRect) { l in
            Qb.solid(l, front, Qb.beech, shade: 0.9)
            var k = l; k.clip(to: front)
            for j in 1..<7 { let fx = b.x - rx + bw * Double(j) / 7, lean = (fx - b.x) / rx * rx * 0.16      // 널빤지 이음
                k.stroke(Path { $0.move(to: CGPoint(x: fx, y: rimY)); $0.addLine(to: CGPoint(x: fx - lean, y: b.y + ry)) }, with: .color(Qb.dark(Qb.beech, 0.4).opacity(0.4)), lineWidth: max(1.5, fr * 0.05)) }
            for (q, wd) in [(0.26, 0.2), (0.76, 0.18)] {                     // 띠 두 줄
                let yy = rimY + bh * q, inset = rx * 0.16 * q
                k.stroke(Path { $0.move(to: CGPoint(x: b.x - rx + inset - 4, y: yy)); $0.addQuadCurve(to: CGPoint(x: b.x + rx - inset + 4, y: yy), control: CGPoint(x: b.x, y: yy + ry * 2)) }, with: .color(Qb.c(Qb.coral)), lineWidth: fr * wd)
                k.stroke(Path { $0.move(to: CGPoint(x: b.x - rx + inset - 4, y: yy - fr * wd * 0.3)); $0.addQuadCurve(to: CGPoint(x: b.x + rx - inset + 4, y: yy - fr * wd * 0.3), control: CGPoint(x: b.x, y: yy + ry * 2 - fr * wd * 0.3)) }, with: .color(.white.opacity(0.25)), lineWidth: fr * wd * 0.25)
            }
            l.stroke(Path { $0.move(to: CGPoint(x: b.x - rx, y: rimY)); $0.addQuadCurve(to: CGPoint(x: b.x + rx, y: rimY), control: CGPoint(x: b.x, y: rimY + ry * 2)) }, with: .color(Qb.lite(Qb.beech, 0.45)), style: StrokeStyle(lineWidth: max(3, fr * 0.12), lineCap: .round))
        }
        // 날아가는 개구리와 잠자리
        for f in frogs where f.st == 4 || (f.st == 6 && f.t >= f.wait) { drawFrog(ctx, f, T) }
        for i in 0..<(big ? 2 : 1) { dragonfly(ctx, i, T) }
        if demo == 9 { var g = ctx; g.translateBy(x: W / 2 - 150, y: H / 2 - 150); g.scaleBy(x: 3, y: 3); g.fill(ellipsePath(50, 90, 46, 10), with: .color(Qb.c(0x8fc67c))); Play.frogs.icon(g, T) }
        sparks.draw(ctx)
    }

    /// 풀밭에 기대어 놓은 잠자리채
    private func net(_ ctx: GraphicsContext, _ x: Double, _ y: Double, _ k: Double, _ wob: Double) {
        var g = ctx; g.translateBy(x: x, y: y); g.rotate(by: .radians(-0.5 + wob * 0.08))
        g.volume(CGRect(x: -k * 0.6, y: -k * 1.5, width: k * 1.2, height: k * 1.5)) { l in
            l.stroke(Path { $0.move(to: .zero); $0.addLine(to: CGPoint(x: 0, y: -k * 0.75)) }, with: .color(Qb.c(Qb.oak)), style: StrokeStyle(lineWidth: max(5, k * 0.09), lineCap: .round))
            l.fill(ellipsePath(0, -k * 1.02, k * 0.36, k * 0.3), with: .color(.white.opacity(0.45)))
            var m = l; m.clip(to: ellipsePath(0, -k * 1.02, k * 0.36, k * 0.3))
            for j in -3...3 { m.stroke(Path { $0.move(to: CGPoint(x: Double(j) * k * 0.12, y: -k * 1.4)); $0.addLine(to: CGPoint(x: Double(j) * k * 0.12, y: -k * 0.6)) }, with: .color(.white.opacity(0.7)), lineWidth: 1.5)
                m.stroke(Path { $0.move(to: CGPoint(x: -k * 0.4, y: -k * 1.02 + Double(j) * k * 0.11)); $0.addLine(to: CGPoint(x: k * 0.4, y: -k * 1.02 + Double(j) * k * 0.11)) }, with: .color(.white.opacity(0.7)), lineWidth: 1.5) }
            l.stroke(ellipsePath(0, -k * 1.02, k * 0.36, k * 0.3), with: .color(Qb.c(Qb.sky)), lineWidth: max(4, k * 0.07))
        }
    }
}

extension Play {
    static let frogs = Play(id: "frogs", name: "개구리 잡기", hint: "연잎에 올라온 개구리를 톡 쳐서 통에 모아요.", make: { FrogsPlay() }) { g, t in
        // 연잎 위에서 폴짝 뛰며 우는 개구리와 물결
        let e = (t * 0.55).truncatingRemainder(dividingBy: 1), hop = e < 0.3 ? sin(e / 0.3 * .pi) : 0, croak = e > 0.45 && e < 0.85 ? sin((e - 0.45) / 0.4 * .pi) : 0
        g.fill(ellipsePath(50, 84, 44, 12), with: .color(Color(hex: 0x7fcadd)))
        let ring = (t * 0.55 + 0.7).truncatingRemainder(dividingBy: 1)
        g.stroke(ellipsePath(50, 84, 24 + ring * 20, 6 + ring * 5), with: .color(.white.opacity(0.7 * (1 - ring))), lineWidth: 2)
        g.fill(ellipsePath(50, 85, 30, 8.5), with: .color(Color(hex: 0x3f9478))); g.fill(ellipsePath(50, 83, 30, 8.5), with: .color(Color(hex: 0x6cbd98)))
        g.fill(Pen(g: g, k: 1).path([(50, 83), (80, 79), (80, 87)]), with: .color(Color(hex: 0x7fcadd)))
        FrogsPlay.art(g, 50, 60 - hop * 22, 23, skin: 0, sx: 1 - hop * 0.08, sy: 1 + hop * 0.15 - (e > 0.3 && e < 0.4 ? sin((e - 0.3) * 10 * .pi) * 0.12 : 0), ext: hop, puff: croak, open: croak * 0.4, shut: N2.blink(t, 2))
        let fx = 80 + sin(t * 1.3) * 6, fy = 22 + cos(t * 1.9) * 5
        for s in [-1.0, 1.0] { g.fill(ellipsePath(fx - 1, fy - s * 4, 2.2, 5, s * (0.5 + sin(t * 30) * 0.3)), with: .color(.white.opacity(0.85))) }
        g.stroke(Path { $0.move(to: CGPoint(x: fx - 9, y: fy + 1)); $0.addLine(to: CGPoint(x: fx + 2, y: fy)) }, with: .color(.coral), style: StrokeStyle(lineWidth: 2.4, lineCap: .round))
        g.fill(ellipsePath(fx + 4, fy, 2.6, 2.6), with: .color(.coral))
    }
}
