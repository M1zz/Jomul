import SwiftUI

/// 피자 만들기(나무 피자 놀이 세트): 주걱 위의 도우를 문지르면 토마토소스가 발리고, 치즈 통을 위에서 끌면 치즈가 솔솔 내리고,
/// 그릇을 톡 누르면 고명이 하나씩 올라간다(끌어다 놓아도 된다). 주걱 손잡이를 누르거나 화덕으로 밀어 넣으면
/// 치즈가 보글보글 녹고 땡 하고 종이 울리며 나온다. 칼바퀴를 쓱쓱 세 번 굴리면 여섯 조각. 조각을 친구들에게 끌어다 주면 냠냠.
/// 굽는 동안 화덕을 누르면 불이 화르르 일고, 조각을 당기면 치즈가 쭈욱 늘어나다 툭 끊어진다.
/// 친구마다 좋아하는 고명이 풍선에 보이지만, 어떤 피자든 맛있게 먹는다.
final class PizzaPlay: ToyModel {
    private struct Top { var kind: Int; var x: Double, y: Double, rot: Double; var pop = N1Spring() }
    private struct Slice { var gone = false, snapped = false; var off = CGPoint.zero; var finger: Int?; var start = CGPoint.zero; var to = -1; var t = 0.0; var from = CGPoint.zero }
    private struct Carry { var tool: Int; var p: CGPoint, start: CGPoint; var moved = false; var last: CGPoint }

    private var clock = Clock(), sparks = Sparks()
    private var W = 0.0, H = 0.0, started = false
    private var phase = 0, phaseT = 0.0                               // 0 만들기, 1 들어감, 2 굽기, 3 나옴, 4 자르기, 5 나누기, 6 끝
    private var blobs: [CGPoint] = [], grid = Set<Int>(), sauceFull = false
    private var shreds: [(x: Double, y: Double, r: Double)] = [], tops: [Top] = []
    private var tool = 0, toolPop = [Double](repeating: 9, count: 7)
    private var carries: [Int: Carry] = [:], grain = 0.0
    private var slideS = 0.0, slideDrag: (id: Int, start: CGPoint)?, bake = 0.0, drop = N1Spring()
    private var cuts: [Double] = [], cutAge = 9.0, stroke: (id: Int, last: CGPoint, travel: Double, near: Bool, done: Bool, dx: Double, dy: Double)?, autoCut = 9.0, gap = N1Spring()
    private var slices = [Slice](repeating: Slice(), count: 6)
    private var friends: [N1Friend] = [], favs: [Int] = [], fed: [Int] = [], round = 0
    private var guide = N1Guide(), blaze = 0.0, arrive = 0.0                        // blaze: 화덕을 눌러 일어난 불
    private var rolls = Rolls()   // 화면이 돌면 냄비, 치즈 통, 고명 그릇, 칼바퀴가 굴러서 제자리를 찾는다

    // MARK: 자리
    private var u: Double { N1.unit(W, H) }
    private var tall: Bool { H > W }
    private var pad: Bool { N1.pad(W, H) }
    private var counterY: Double { H * (tall ? 0.4 : 0.42) }
    private var PR: Double { tall ? min(u * 0.3, 165) : min(u * 0.3, (H - counterY - 36) / 2, 165) }
    private var home: CGPoint { tall ? CGPoint(x: W / 2, y: counterY + PR + max(34, H * 0.05)) : CGPoint(x: max(PR + 74, W * 0.2), y: counterY + (H - counterY) / 2 + 8) }
    private var k: Double { min(u * 0.15, (counterY - H * 0.12) / 2.6, 84) }
    private var ovenW: Double { PR * 1.25 + 40 }
    private var mouth: CGPoint { CGPoint(x: home.x, y: counterY - PR * 0.2) }
    private var count: Int { pad ? 4 : (tall ? 2 : 3) }
    private func seat(_ i: Int) -> CGPoint {
        if tall { let s = i % 2 == 0 ? -1.0 : 1.0; return CGPoint(x: W / 2 + s * (ovenW / 2 + k * 1.15 + Double(i / 2) * k * 2.3), y: counterY) }
        let x0 = home.x + ovenW / 2 + k * 1.3, x1 = W - k * 1.3 - (pad ? W * 0.04 : 0)
        return CGPoint(x: x0 + (x1 - x0) * (count > 1 ? Double(i) / Double(count - 1) : 0.5), y: counterY)
    }
    /// 걸어 들어오고(0→1) 다 먹으면 걸어 나간다(1→0). 왼쪽 친구는 왼쪽으로, 오른쪽 친구는 오른쪽으로
    private func here(_ i: Int) -> Double { let d = Double(i) * 0.15; return phase == 6 ? 1 - N1.ease((phaseT - 2.2 - d) / 1.0) : N1.ease((arrive - d) / 0.8) }
    private func spotX(_ i: Int) -> Double { let x = seat(i).x; return x + (1 - here(i)) * (x < home.x ? -(x + k * 2.2) : W - x + k * 2.2) }
    private func face(_ i: Int) -> CGPoint { CGPoint(x: spotX(i), y: counterY - k * 1.42) }
    /// 0 소스 냄비, 1 치즈 통, 2…5 고명 그릇, 6 칼바퀴
    private func item(_ i: Int) -> CGPoint {
        if tall {
            let side = PR + min(48, (W / 2 - PR) / 2 + 6), bw = min(W / 4, 124)
            switch i {
            case 0: return CGPoint(x: W / 2 - side, y: home.y - PR * 0.42)
            case 1: return CGPoint(x: W / 2 - side, y: home.y + PR * 0.42)
            case 6: return CGPoint(x: W / 2 + side, y: home.y)
            default: return CGPoint(x: W / 2 + (Double(i - 2) - 1.5) * bw, y: min(H - 50 - (pad ? H * 0.05 : 0), home.y + PR + 150))
            }
        }
        let x0 = home.x + PR + 34, cw = (W - 16 - x0 - (pad ? W * 0.04 : 0)) / 4, h = H - counterY
        if i >= 2, i <= 5 { return CGPoint(x: x0 + (Double(i - 2) + 0.5) * cw, y: counterY + h * 0.36) }
        return CGPoint(x: x0 + (Double([0, 1, 0, 0, 0, 0, 2][i]) + 1) * cw, y: counterY + h * 0.79)
    }
    private var cell: Double { tall ? min(W / 4, 124) * 0.8 : min((W - home.x - PR - 50) / 4, 124) * 0.8 }
    private var handle: CGPoint { tall ? CGPoint(x: 0, y: 1) : CGPoint(x: -1, y: 0) }
    private var grip: CGPoint { let c = pizzaAt; return CGPoint(x: c.x + handle.x * (PR + 44) * scale.x, y: c.y + handle.y * (PR + 44) * scale.y) }
    private var pizzaAt: CGPoint { let e = N1.ease(slideS); return CGPoint(x: home.x + (mouth.x - home.x) * e, y: home.y + (mouth.y - home.y) * e) }
    private var scale: (x: Double, y: Double) { let e = N1.ease(slideS); return (1 - e * 0.56, 1 - e * 0.76) }
    private func onPizza(_ p: CGPoint, _ f: Double = 1) -> Bool { slideS < 0.05 && hypot(p.x - home.x, p.y - home.y) < PR * f }

    /// 구울 만한 피자인가(빈 도우만 굽지 않게)
    private var ready: Bool { sauceFull || shreds.count >= 30 || !tops.isEmpty }
    private var eater: Int { (0..<count).min { fed[$0] < fed[$1] } ?? 0 }      // 덜 먹은 친구
    /// 톡 눌렀을 때 저절로 올라갈 자리: 소스는 아직 안 발린 곳, 나머지는 가운데부터 골고루
    private func spot(_ t: Int) -> CGPoint {
        func at(_ n: Int, _ of: Int) -> CGPoint { let a = Double(n) * 2.4, q = ((Double(n % of) + 0.5) / Double(of)).squareRoot() * 0.62; return CGPoint(x: cos(a) * q, y: sin(a) * q) }
        func key(_ p: CGPoint) -> Int { Int(((p.x + 1) * 4.5).rounded(.down)) * 16 + Int(((p.y + 1) * 4.5).rounded(.down)) }
        let c = t == 0 ? (0..<24).map { at($0, 24) }.first { !grid.contains(key($0)) } ?? .zero : at(t == 1 ? shreds.count / 8 : tops.count, 12)
        return CGPoint(x: home.x + c.x * PR, y: home.y + c.y * PR)
    }
    /// 다음에 할 손놀림: 소스 → 치즈 → 고명 몇 개 → 화덕 → 자르기 → 나누기
    private var nextMove: N1Guide.Move? {
        switch phase {
        case 0:
            if !sauceFull { return tool == 0 ? .rub(home, PR * 0.5) : .tap(item(0)) }
            if shreds.count < 30 { return tool == 1 ? .rub(home, PR * 0.5) : .tap(item(1)) }
            if tops.count < 5 { return .tap(item(2 + favs[tops.count % count])) }
            return .drag(grip, mouth)
        case 4:
            let a = nextCut * .pi / 180, d = CGPoint(x: cos(a) * PR * 0.9, y: sin(a) * PR * 0.9)
            return .drag(CGPoint(x: home.x - d.x, y: home.y - d.y), CGPoint(x: home.x + d.x, y: home.y + d.y))
        case 5:
            guard let i = slices.firstIndex(where: { !$0.gone && $0.to < 0 }) else { return nil }
            let a = (60.0 + 60 * Double(i)) * .pi / 180
            return .drag(CGPoint(x: home.x + cos(a) * PR * 0.6, y: home.y + sin(a) * PR * 0.6), face(eater))
        default: return nil
        }
    }
    /// 조각이 제자리에서 얼마나 당겨졌나(1이면 치즈가 끊어진다)
    private func pull(_ i: Int) -> Double { let c = sliceAt(i); return hypot(c.x - home.x, c.y - home.y) / (PR * 1.5) }

    // MARK: 흐름
    private func reset() {
        phase = 0; phaseT = 0; blobs = []; grid = []; sauceFull = false; shreds = []; tops = []; tool = 0
        arrive = 0; slideS = 0; bake = 0; cuts = []; slices = [Slice](repeating: Slice(), count: 6); gap = N1Spring(); drop.x = 1; drop.v = 0; toolPop[0] = 0
        var kinds = Array(0...6).shuffled()
        friends = (0..<4).map { _ in N1Friend(kinds.removeLast()) }
        favs = (0..<4).map { ($0 + round) % 4 }; fed = [0, 0, 0, 0]; round += 1
    }
    func tick(_ date: Date, _ size: CGSize) {
        W = size.width; H = size.height
        if !started {
            started = true; reset()
            if N1.demo > 0 {
                sauceFull = true
                for j in 0..<60 { let a = Double(j) * 2.4, q = (Double(j) / 60).squareRoot() * 0.72; shreds.append((cos(a) * q, sin(a) * q, Double(j))) }
                for j in 0..<12 { let a = Double(j) * 2.1, q = 0.2 + Double(j % 3) * 0.24; tops.append(Top(kind: j % 4, x: cos(a) * q, y: sin(a) * q, rot: a)) }
                tool = 3; arrive = 9
                if N1.demo == 2 { phase = 2; slideS = 1; phaseT = 2.2; bake = 0.5 }
                if N1.demo >= 3 { phase = 5; bake = 1; cuts = [90, 30, 150]; gap.to = 1; slices[1].gone = true; slices[4].off = CGPoint(x: PR * 0.5, y: -PR * 0.9); slices[4].finger = -1 }
            }
        }
        let dt = clock.step(date), T = clock.T
        rolls.track(size, dt, (0..<7).map(item), r: cell * 0.5)
        sparks.tick(dt); guide.tick(dt); arrive += dt; blaze = max(0, blaze - dt * 2); phaseT += dt; cutAge += dt; autoCut += dt
        for i in 0..<7 { toolPop[i] += dt }
        for i in friends.indices { friends[i].tick(dt) }
        for i in tops.indices { tops[i].pop.step(dt, k: 320, d: 12) }
        drop.step(dt, k: 240, d: 11); gap.step(dt, k: 160, d: 10)
        if let p = carries.values.first?.p ?? stroke?.last { for i in 0..<count { friends[i].watch(p, from: face(i)) } }
        switch phase {
        case 0:
            if slideDrag == nil, slideS > 0 { slideS = max(0, slideS - dt * 3) }
        case 1:
            slideS = min(1, slideS + dt * 2.2)
            if slideS >= 1 { phase = 2; phaseT = 0; S.thock(); S.cymbal(0.1); Haptic.buzz(8) }
        case 2:
            bake = min(1, phaseT / 4.2)
            if Int(phaseT * 2) != Int((phaseT - dt) * 2) { S.tick(Int(phaseT * 2) % 2 * 3) }
            if Int(phaseT * 3.3) != Int((phaseT - dt) * 3.3), phaseT > 0.8 { S.drop(PENTA[Int.random(in: 2...6)], 0.16) }   // 보글보글
            if phaseT > 4.4 {
                phase = 3; phaseT = 0; S.bell(1568, 0.7); Haptic.buzz(12)
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) { S.bell(2093, 0.6) }
                for i in 0..<count { friends[i].cheer(0.8) }
            }
        case 3:
            slideS = max(0, slideS - dt * 1.8)
            if Int(T * 8) != Int((T - dt) * 8) { sparks.add(6, pizzaAt.x + Double.random(in: -0.5...0.5) * PR * scale.x, pizzaAt.y - 10, vy: -50, life: 1.1) }
            if slideS <= 0 { phase = 4; phaseT = 0; tool = 6; toolPop[6] = 0; drop.kick(2); S.wood(PENTA[2], 0.5) }
        case 4:
            if Int(T * 2.5) != Int((T - dt) * 2.5) { sparks.add(6, home.x + Double.random(in: -0.6...0.6) * PR, home.y - PR * 0.3, vy: -40, life: 1.2, size: 0.8) }
            if autoCut < 0.3, autoCut + dt >= 0.3 { addCut(nil) }
        case 5:
            for i in 0..<6 where !slices[i].snapped && !shreds.isEmpty && pull(i) >= 1 {       // 치즈가 툭
                slices[i].snapped = true; S.boing(PENTA[6], 0.6); Haptic.buzz(9); drop.kick(1.5)
                let c = sliceAt(i)
                for _ in 0..<6 { sparks.add(4, (c.x + home.x) / 2, (c.y + home.y) / 2, vx: Double.random(in: -90...90), vy: -60, life: 0.5, c: N1.c(0xfbd35e), size: 0.9) }
            }
            for i in 0..<6 where slices[i].to >= 0 && !slices[i].gone {
                slices[i].t += dt * 3
                if slices[i].t >= 1 { slices[i].gone = true; eat(i) }
            }
            if slices.allSatisfy({ $0.gone }) { phase = 6; phaseT = 0 }
        default:
            if phaseT > 1.3, phaseT - dt <= 1.3 { Cheer.win(&sparks, home.x, home.y - PR * 0.4); for i in 0..<count { friends[i].cheer(1.1) } }
            if phaseT > 2.0, phaseT - dt <= 2.0 {                        // 잘 먹었어, 안녕!
                for i in 0..<count { friends[i].wave = 2; friends[i].joy = 2; sparks.hearts(face(i).x, face(i).y - k) }
                N1.voice(friends[0].kind)
            }
            if phaseT > 3.9 { reset() }
        }
    }
    private func eat(_ i: Int) {
        let j = slices[i].to, a0 = (30.0 + 60 * Double(i)) * .pi / 180
        let yum = tops.contains { t in t.kind == favs[j] && { var a = atan2(t.y, t.x) - a0; while a < 0 { a += TAU }; return a < TAU / 6 }() }
        friends[j].munch(1.1); fed[j] += 1
        S.crunch(0.7); Haptic.buzz(7)
        if yum { friends[j].cheer(1); N1.voice(friends[j].kind); sparks.hearts(face(j).x, face(j).y - k) } else { friends[j].hop.kick(-2); friends[j].joy = 0.8 }
        World.shared.add(3)
    }
    /// 소스·치즈·고명을 p 자리에 올린다. dist는 손가락이 움직인 거리
    private func apply(_ t: Int, _ p: CGPoint, dist: Double, from shaker: Bool = false) {
        let x = (p.x - home.x) / PR, y = (p.y - home.y) / PR, d = hypot(x, y)
        guard phase == 0, slideS < 0.05, d < 1.05 else { return }
        grain += dist
        switch t {
        case 0:
            guard !sauceFull else { if grain > 26 { grain = 0; S.squish(0.12) }; return }
            if blobs.last.map({ hypot($0.x - x, $0.y - y) > 0.09 }) ?? true { blobs.append(CGPoint(x: x, y: y)) }
            for dx in -2...2 { for dy in -2...2 { let gx = Int(((x + 1) * 4.5).rounded(.down)) + dx, gy = Int(((y + 1) * 4.5).rounded(.down)) + dy; let cx = (Double(gx) + 0.5) / 4.5 - 1, cy = (Double(gy) + 0.5) / 4.5 - 1; if hypot(cx, cy) < 0.8, hypot(cx - x, cy - y) < 0.45 { grid.insert(gx * 16 + gy) } } }
            if grain > 20 { grain = 0; S.squish(0.2 + Double.random(in: 0...0.1)); Haptic.buzz(3) }
            if grid.count >= 28 {                                       // 다 발렸다 → 치즈 차례
                sauceFull = true; blobs = []; drop.kick(1.5); N1.tune([(2, 0), (4, 0.1), (7, 0.2)]); Haptic.buzz(9)
                if tool == 0 { tool = shreds.count < 30 ? 1 : 2 + favs[0]; toolPop[tool] = 0 }
                World.shared.add(2)
            }
        case 1:
            guard grain > 9 || dist == 0 else { return }
            grain = 0
            let before = shreds.count, wide = dist == 0 ? 0.36 : 0.22
            for _ in 0..<(dist == 0 ? 8 : 3) where shreds.count < 90 {
                let a = Double.random(in: 0...TAU), q = Double.random(in: 0...wide), sx = x + cos(a) * q, sy = y + sin(a) * q
                if hypot(sx, sy) < 0.78 { shreds.append((sx, sy, a)) }
                sparks.add(4, p.x + cos(a) * q * PR, p.y - (shaker ? cell * 0.4 : 30), vy: 160, life: 0.22, c: N1.c(0xfbe08a), size: 0.45)
            }
            S.tick(Int.random(in: 2...4)); Haptic.buzz(2)
            if before < 30, shreds.count >= 30, tool == 1 { tool = sauceFull ? 2 + favs[0] : 0; toolPop[tool] = 0; S.glass(PENTA[6], 0.4) }
        default:
            guard d < 0.8, tops.count < 28, dist == 0 || grain > PR * 0.34 else { return }
            grain = 0
            var tp = Top(kind: t - 2, x: x, y: y, rot: Double.random(in: 0...TAU)); tp.pop.x = 1.6; tops.append(tp)
            S.pop(); S.wood(PENTA[t + 1], 0.35); Haptic.buzz(6)
            for i in 0..<count where favs[i] == t - 2 { friends[i].hop.kick(-2.2); friends[i].joy = 0.7 }
            World.shared.add(1)
        }
    }
    private func addCut(_ dir: Double?) {
        let left = [90.0, 30, 150].filter { !cuts.contains($0) }
        guard phase == 4, !left.isEmpty else { return }
        var best = left[0]
        if let d = dir { var deg = d * 180 / .pi; while deg < 0 { deg += 180 }; while deg >= 180 { deg -= 180 }; best = left.min { min(abs($0 - deg), 180 - abs($0 - deg)) < min(abs($1 - deg), 180 - abs($1 - deg)) } ?? left[0] }
        cuts.append(best); cutAge = 0; drop.kick(1.6)
        S.crunch(0.6); S.thock(); S.glass(PENTA[cuts.count + 3], 0.4); Haptic.buzz(10)
        for s in [-1.0, 1.0] { let a = best * .pi / 180; sparks.add(0, home.x + cos(a) * PR * s, home.y + sin(a) * PR * s, vx: cos(a) * 80 * s, vy: sin(a) * 80 * s - 60, life: 0.5, c: .white, size: 0.7) }
        if cuts.count == 3 { phase = 5; phaseT = 0; gap.to = 1; N1.tune([(4, 0.15), (6, 0.27), (8, 0.39)]); for i in 0..<count { friends[i].openTo = 0.6; friends[i].hop.kick(-2) } }
        World.shared.add(2)
    }

    // MARK: 그리기
    func draw(_ ctx: GraphicsContext) {
        guard W > 0, started else { return }
        let T = clock.T, cy = counterY, k = k, PR = PR
        Backdrops.plain(ctx, W, H, 0xfbefd9)
        for i in 0..<count {                                             // 친구들과 좋아하는 고명
            let f = face(i), br = k * 0.44, h = here(i), step = h > 0 && h < 1 ? abs(sin(T * 11)) * k * 0.1 : 0
            if phase == 5, slices.contains(where: { $0.finger != nil }) { N1.glow(ctx, f.x, f.y, k * 1.2, t: T + Double(i), col: .white) }
            friends[i].draw(ctx, f.x, counterY - step, k: k, t: T)
            guard phase < 6 else { continue }                            // 다 먹었으면 풍선은 없다
            let c = CGPoint(x: f.x + (tall ? (i % 2 == 0 ? -1 : 1) * k * 0.2 : k * 0.5), y: max(H * 0.1 + br, f.y - k * 1.0 - br))
            N1.bubble(ctx, c.x, c.y, br, tail: f, t: T + Double(i))
            topping(ctx, favs[i], c.x, c.y + sin(T * 2 + Double(i)) * 2, br * 0.5, 0, 1)
        }
        oven(ctx)
        N1.fill(ctx, CGRect(x: -BLEED, y: cy, width: W + BLEED * 2, height: H - cy + BLEED), N1.c(0xe2c08e))
        N1.fill(ctx, CGRect(x: -BLEED, y: cy, width: W + BLEED * 2, height: 8), N1.c(0xf2dab0)); N1.fill(ctx, CGRect(x: -BLEED, y: cy + 8, width: W + BLEED * 2, height: 5), .black.opacity(0.06))
        if slideS > 0.6 { oven(ctx, front: true) }
        for i in 0..<7 { itemDraw(rolls.on(ctx, i), i) }
        peel(ctx)
        if phase < 5 { pie(ctx, pizzaAt, sx: scale.x, sy: scale.y, slice: nil) }
        else {
            for i in 0..<6 where !slices[i].gone && slices[i].finger == nil && slices[i].to < 0 { pie(ctx, sliceAt(i), sx: 1, sy: 1, slice: i) }
            for i in 0..<6 where !slices[i].gone && !slices[i].snapped && !shreds.isEmpty { cheese(ctx, i) }
            for i in 0..<6 where !slices[i].gone && (slices[i].finger != nil || slices[i].to >= 0) { pie(ctx, sliceAt(i), sx: 1.06, sy: 1.06, slice: i) }
        }
        if slideS > 0.6 { oven(ctx, front: true, lip: true) }
        if phase == 0, slideDrag == nil, tops.count >= 5, T.truncatingRemainder(dividingBy: 5) > 3.6 { N1.glow(ctx, grip.x, grip.y, 50, t: T, col: .white) }
        // 손에 든 것
        for c in carries.values where c.moved {
            let q = CGPoint(x: c.p.x, y: c.p.y - cell * 0.5)
            N1.shadow(ctx, c.p.x, c.p.y + 8, cell * 0.3, 0.1)
            if c.tool == 0 { ladle(ctx, q) } else if c.tool == 1 { shaker(ctx, q, tilt: onPizza(c.p, 1.05) ? 2.5 : 0) } else { topping(ctx, c.tool - 2, q.x, q.y, PR * 0.14, 0.3, 1.2) }
        }
        if let s = stroke { cutter(ctx, CGPoint(x: s.last.x, y: s.last.y - 4), roll: s.travel / 20, ang: atan2(s.dy, s.dx)) }
        else if autoCut < 0.5 { let a = nextCut * .pi / 180, e = N1.ease(autoCut / 0.3) * 2 - 1; cutter(ctx, CGPoint(x: home.x + cos(a) * PR * e, y: home.y + sin(a) * PR * e), roll: e * 6, ang: a) }
        sparks.draw(ctx)
        guide.draw(ctx, nextMove, k: cell * 0.6)
    }
    private var nextCut: Double { [90.0, 30, 150].first { !cuts.contains($0) } ?? cuts.last ?? 90 }
    /// 조각과 피자 사이에 늘어난 치즈
    private func cheese(_ ctx: GraphicsContext, _ i: Int) {
        let s = pull(i), c = sliceAt(i), a = (60.0 + 60 * Double(i)) * .pi / 180
        guard s > 0.08, s < 1 else { return }
        for j in -2...2 {
            let b = a + Double(j) * 0.2, q = PR * (0.45 + 0.08 * Double(abs(j))), e = CGPoint(x: cos(b) * q, y: sin(b) * q)
            var p = Path(); p.move(to: CGPoint(x: home.x + e.x * 0.6, y: home.y + e.y * 0.6))
            p.addQuadCurve(to: CGPoint(x: c.x + e.x, y: c.y + e.y - 10), control: CGPoint(x: (home.x + c.x) / 2 + e.x, y: (home.y + c.y) / 2 + e.y + PR * 0.3 * (1 - s) + sin(clock.T * 9 + Double(j)) * 4))
            ctx.stroke(p, with: .color(N1.c(j % 2 == 0 ? 0xfbd35e : 0xfde38c)), style: StrokeStyle(lineWidth: 3 + (1 - s) * PR * 0.08, lineCap: .round))
        }
    }
    private func sliceAt(_ i: Int) -> CGPoint {
        let a = (60.0 + 60 * Double(i)) * .pi / 180, s = slices[i], g = gap.x * PR * 0.05
        var c = CGPoint(x: home.x + cos(a) * g + s.off.x, y: home.y + sin(a) * g + s.off.y)
        if s.to >= 0 {
            let e = N1.ease(s.t), f = face(s.to), to = CGPoint(x: f.x - cos(a) * PR * 0.55, y: f.y + k * 0.3 - sin(a) * PR * 0.55)
            c = CGPoint(x: s.from.x + (to.x - s.from.x) * e, y: s.from.y + (to.y - s.from.y) * e - sin(e * .pi) * 30)
        }
        return c
    }
    private func mix(_ a: UInt32, _ b: UInt32, _ t: Double) -> Color {
        func ch(_ s: UInt32) -> Double { let x = Double((a >> s) & 0xff), y = Double((b >> s) & 0xff); return (x + (y - x) * t) / 255 }
        return Color(.sRGB, red: ch(16), green: ch(8), blue: ch(0), opacity: 1)
    }
    /// 피자 한 판(또는 한 조각)
    private func pie(_ ctx: GraphicsContext, _ c: CGPoint, sx: Double, sy: Double, slice: Int?) {
        let R = PR, T = clock.T, sq = drop.x * 0.03, lifted = slice != nil && sx > 1
        if lifted { N1.shadow(ctx, c.x, c.y + R * 0.7, R * 0.5, 0.08) }
        var g = ctx; g.translateBy(x: c.x, y: c.y - (lifted ? 10 : 0)); g.scaleBy(x: sx * (1 + sq), y: sy * (1 - sq))
        g.volume(CGRect(x: -R, y: -R, width: R * 2, height: R * 2)) { l in
            if let s = slice {
                let a0 = (30.0 + 60 * Double(s)) * .pi / 180
                var w = Path(); w.move(to: .zero); w.addArc(center: .zero, radius: R * 1.1, startAngle: .radians(a0), endAngle: .radians(a0 + TAU / 6), clockwise: false); w.closeSubpath()
                l.clip(to: w)
            }
            l.fill(ellipsePath(0, 0, R, R), with: .color(mix(0xe9c98f, 0xd39a4e, bake)))
            l.fill(ellipsePath(0, 0, R * 0.95, R * 0.95), with: .color(mix(0xf3d9a6, 0xe2b064, bake)))
            l.fill(ellipsePath(0, 0, R * 0.85, R * 0.85), with: .color(mix(0xf9e9c4, 0xf0d294, bake)))
            var q = l; q.clip(to: ellipsePath(0, 0, R * 0.84, R * 0.84))
            let red = mix(0xe0503a, 0xc8402c, bake)
            if sauceFull { q.fill(ellipsePath(0, 0, R * 0.82, R * 0.82), with: .color(red)); q.fill(ellipsePath(-R * 0.2, -R * 0.25, R * 0.4, R * 0.3, -0.5), with: .color(.white.opacity(0.08))) }
            else { for b in blobs { q.fill(ellipsePath(b.x * R, b.y * R, R * 0.34, R * 0.34), with: .color(red)) } }
            if bake > 0 { q.fill(ellipsePath(0, 0, R * 0.79, R * 0.79), with: .color(N1.c(0xfbd35e, min(1, bake * 1.6) * min(1, Double(shreds.count) / 30)))) }
            for s in shreds {
                var sg = q; sg.translateBy(x: s.x * R, y: s.y * R); sg.rotate(by: .radians(s.r))
                sg.fill(Path(roundedRect: CGRect(x: -R * 0.075, y: -R * 0.02, width: R * 0.15, height: R * 0.04), cornerRadius: R * 0.02), with: .color(N1.c(0xfdeaa0, 1 - bake * 0.75)))
            }
            if bake > 0.1, !shreds.isEmpty {                              // 보글거리는 방울과 노릇한 자국
                for j in 0..<9 {
                    let a = Double(j) * 2.4, r = (0.2 + Double(j % 4) * 0.17) * R, ph = (T * 1.3 + Double(j) * 0.37).truncatingRemainder(dividingBy: 1)
                    if phase == 2 { q.fill(ellipsePath(cos(a) * r, sin(a) * r, R * 0.07 * ph, R * 0.07 * ph), with: .color(N1.c(0xfff0b0, 0.9 * (1 - ph)))) }
                    q.fill(ellipsePath(cos(a + 1) * r, sin(a + 1) * r, R * 0.06, R * 0.045, a), with: .color(N1.c(0xd9882e, 0.45 * bake)))
                }
            }
            for t in tops { self.topping(l, t.kind, t.x * R, t.y * R, R * 0.13 * (1 + t.pop.x * 0.2), t.rot, 1) }
            l.fill(ellipsePath(-R * 0.62, -R * 0.66, R * 0.2, R * 0.05, -0.75), with: .color(.white.opacity(0.35)))
        }
        guard slice == nil, !cuts.isEmpty else { return }
        for (n, deg) in cuts.enumerated() {                              // 칼바퀴가 지나간 자리
            let a = deg * .pi / 180, e = n == cuts.count - 1 ? min(1, cutAge / 0.18) : 1
            var p = Path(); p.move(to: CGPoint(x: -cos(a) * PR, y: -sin(a) * PR)); p.addLine(to: CGPoint(x: cos(a) * PR * (e * 2 - 1), y: sin(a) * PR * (e * 2 - 1)))
            g.stroke(p, with: .color(N1.c(0x8a5a2c, 0.55)), style: StrokeStyle(lineWidth: 4, lineCap: .round))
        }
    }
    /// 고명: 0 페퍼로니, 1 버섯, 2 올리브, 3 피망
    private func topping(_ g: GraphicsContext, _ kind: Int, _ x: Double, _ y: Double, _ q: Double, _ rot: Double, _ sc: Double) {
        var c = g; c.translateBy(x: x, y: y); c.rotate(by: .radians(rot)); c.scaleBy(x: sc, y: sc)
        let d = Pen(g: c, k: q), dim = bake * 0.12
        switch kind {
        case 0: d.e(0, 0.06, 1, 1, N1.c(0xa8321f)); d.e(0, 0, 1, 1, N1.c(0xcf4630)); for (px, py) in [(-0.4, -0.2), (0.3, -0.4), (0.2, 0.4), (-0.3, 0.45)] { d.e(px, py, 0.14, 0.14, N1.c(0xa8321f)) }; d.e(-0.4, -0.5, 0.25, 0.1, .white.opacity(0.3), -0.6)
        case 1: d.r(-0.3, -0.1, 0.6, 0.95, 0.22, N1.c(0xe9d6b4)); d.dome(0, 0.1, 1.0, 0.95, N1.c(0xf6ead2)); d.e(0, 0.08, 0.95, 0.14, N1.c(0xd9c29c))
        case 2: d.e(0, 0, 0.8, 0.8, N1.c(0x33333d)); d.e(0, 0, 0.36, 0.36, N1.c(0xf4c95c)); d.e(-0.4, -0.4, 0.16, 0.08, .white.opacity(0.35), -0.6)
        default:
            c.stroke(Path { $0.addArc(center: .zero, radius: q * 0.72, startAngle: .radians(0.5), endAngle: .radians(5.6), clockwise: false) }, with: .color(N1.c(0x58a844)), style: StrokeStyle(lineWidth: q * 0.42, lineCap: .round))
            c.stroke(Path { $0.addArc(center: .zero, radius: q * 0.84, startAngle: .radians(3.4), endAngle: .radians(4.6), clockwise: false) }, with: .color(.white.opacity(0.35)), style: StrokeStyle(lineWidth: q * 0.1, lineCap: .round))
        }
        if dim > 0.01 { c.fill(ellipsePath(0, 0, q * 0.8, q * 0.8), with: .color(N1.c(0x7a3a10, dim))) }
    }
    private func peel(_ ctx: GraphicsContext) {
        let c = pizzaAt, s = scale, R = PR, h = handle
        N1.shadow(ctx, c.x, c.y + R * s.y * 0.92, R * s.x * 1.02, 0.12)
        var g = ctx; g.translateBy(x: c.x, y: c.y); g.scaleBy(x: s.x, y: s.y)
        g.volume(CGRect(x: -R * 1.6, y: -R * 1.1, width: R * 3.2, height: R * 2.8)) { l in
            let hw = 34.0, len = R + 78
            let hr = h.y > 0 ? CGRect(x: -hw / 2, y: R * 0.6, width: hw, height: len - R * 0.6) : CGRect(x: -len, y: -hw / 2, width: len - R * 0.6, height: hw)
            l.fill(Path(roundedRect: hr, cornerRadius: hw / 2), with: .color(N1.c(0xc99a62)))
            l.fill(ellipsePath(0, 0, R * 1.07, R * 1.07), with: .color(N1.c(0xddb987))); l.fill(ellipsePath(0, 0, R * 1.07, R * 1.07 - 3), with: .color(N1.c(0xe8c99a)))
            l.fill(ellipsePath(h.x * (len - 20), h.y * (len - 20), 22, 22), with: .color(N1.c(0xb58a58))); l.fill(ellipsePath(h.x * (len - 20), h.y * (len - 20) - 2, 20, 20), with: .color(.coral))
        }
    }
    private func oven(_ ctx: GraphicsContext, front: Bool = false, lip: Bool = false) {
        let cy = counterY, x = home.x, w = ovenW, top = max(H * 0.1, cy - w * 0.95), T = clock.T, mw = PR * 0.56 + 12, mh = min(cy - top - 34, PR * 0.62)
        let arch = { (ww: Double, hh: Double) -> Path in var p = Path(); p.move(to: CGPoint(x: x - ww, y: cy)); p.addLine(to: CGPoint(x: x - ww, y: cy - hh * 0.45)); p.addQuadCurve(to: CGPoint(x: x, y: cy - hh), control: CGPoint(x: x - ww, y: cy - hh)); p.addQuadCurve(to: CGPoint(x: x + ww, y: cy - hh * 0.45), control: CGPoint(x: x + ww, y: cy - hh)); p.addLine(to: CGPoint(x: x + ww, y: cy)); p.closeSubpath(); return p }
        if lip {                                                         // 입구 앞턱(피자 뒤쪽이 가려진다)
            return
        }
        if front {                                                       // 안에서 타는 불빛
            let glow = 0.5 + 0.2 * sin(T * 9)
            ctx.fill(arch(mw, mh), with: .radialGradient(Gradient(colors: [N1.c(0xffb44a, glow), N1.c(0xff7a2a, 0)]), center: CGPoint(x: x, y: cy), startRadius: 4, endRadius: mw * 1.2))
            return
        }
        ctx.fill(Path(roundedRect: CGRect(x: x - w * 0.14, y: -BLEED, width: w * 0.28, height: top + BLEED + 30), cornerRadius: 6), with: .color(N1.c(0xb9694a)))
        var g = ctx; g.addFilter(.shadow(color: .black.opacity(0.12), radius: 1, x: 0, y: 2))
        g.drawLayer { l in
            l.fill(arch(w / 2, cy - top), with: .color(N1.c(0xd98a66)))
            var b = l; b.clip(to: arch(w / 2, cy - top))
            var row = 0, y = cy - 20.0
            while y > top - 10 { var bx = x - w / 2 - (row % 2 == 0 ? 0.0 : 23.0); while bx < x + w / 2 { b.fill(Path(roundedRect: CGRect(x: bx + 3, y: y, width: 40, height: 15), cornerRadius: 4), with: .color(N1.c(row % 3 == 0 ? 0xcf7b58 : 0xe39a76))); bx += 46 }; y -= 21; row += 1 }
            l.fill(arch(mw + 10, mh + 10), with: .color(N1.c(0xb9694a)))
            l.fill(arch(mw, mh), with: .color(N1.c(0x4a2f2a)))
        }
        var f = ctx; f.clip(to: arch(mw, mh))
        let hot = (phase == 2 ? 1.0 : 0.55) + blaze * 0.6
        for j in 0..<7 {                                                 // 장작불
            let fx = x + (Double(j) - 3) * mw * 0.27, fh = mh * (0.5 + 0.22 * sin(T * 7 + Double(j) * 1.7)) * hot
            f.fill(ellipsePath(fx, cy - fh * 0.4, mw * 0.17, fh * 0.75), with: .color(N1.c(j % 2 == 0 ? 0xff9a3a : 0xffc04a, 0.9)))
            f.fill(ellipsePath(fx, cy - fh * 0.2, mw * 0.09, fh * 0.42), with: .color(N1.c(0xffe58a, 0.9)))
        }
        // 굽는 시계
        let dc = CGPoint(x: x, y: top + (cy - top - mh) * 0.42), dr = min(20.0, (cy - top - mh) * 0.3)
        if dr > 9 {
            ctx.fill(ellipsePath(dc.x, dc.y, dr + 4, dr + 4), with: .color(N1.c(0xb9694a))); ctx.fill(ellipsePath(dc.x, dc.y, dr, dr), with: .color(.cream))
            let a = -Double.pi / 2 + (phase == 2 ? bake : (phase == 3 ? 1 : 0)) * TAU * 0.92
            var hand = Path(); hand.move(to: dc); hand.addLine(to: CGPoint(x: dc.x + cos(a) * dr * 0.72, y: dc.y + sin(a) * dr * 0.72))
            ctx.stroke(hand, with: .color(.coral), style: StrokeStyle(lineWidth: 4, lineCap: .round)); ctx.fill(ellipsePath(dc.x, dc.y, 3.5, 3.5), with: .color(.ink))
        }
    }
    private func itemDraw(_ ctx: GraphicsContext, _ i: Int) {
        let c = item(i), s = cell, on = tool == i, T = clock.T
        let lift = (on ? 5.0 : 0) + (toolPop[i] < 0.4 ? sin(toolPop[i] / 0.4 * .pi) * 12 : 0)
        if on { N1.glow(ctx, c.x, c.y + s * 0.1, s * 0.8, t: T, col: .white) }
        N1.shadow(ctx, c.x, c.y + s * 0.42, s * 0.44)
        let away = carries.values.contains { $0.tool == i && $0.moved }
        var g = ctx; g.translateBy(x: c.x, y: c.y - lift)
        switch i {
        case 0:
            g.volume(CGRect(x: -s / 2, y: -s / 2, width: s, height: s)) { l in
                let d = Pen(g: l, k: s)
                d.r(-0.44, -0.16, 0.88, 0.56, 0.16, N1.c(0xc94a38)); d.r(-0.56, -0.08, 1.12, 0.12, 0.06, N1.c(0xa8321f)); d.e(0, -0.16, 0.44, 0.13, N1.c(0xa8321f)); d.e(0, -0.17, 0.38, 0.1, N1.c(0xe0503a))
                d.e(-0.12, -0.19, 0.1, 0.03, .white.opacity(0.3))
            }
            if !away { ladle(ctx, CGPoint(x: c.x + s * 0.2, y: c.y - s * 0.3 - lift), rest: true) }
        case 1: if !away { shaker(ctx, CGPoint(x: c.x, y: c.y - lift), tilt: 0) }
        case 6:
            if stroke == nil, autoCut > 0.5 { cutter(ctx, CGPoint(x: c.x, y: c.y - lift), roll: 0, ang: tall ? .pi / 2 : 0, rest: true) }
        default:
            g.volume(CGRect(x: -s / 2, y: -s / 2, width: s, height: s)) { l in
                let d = Pen(g: l, k: s), col: [UInt32] = [0x8fc7e0, 0xf2c078, 0xb9a6e6, 0xf2a6a0], dk: [UInt32] = [0x6fa9c4, 0xd9a25a, 0x9a84cc, 0xdb8880]
                d.e(0, 0.14, 0.5, 0.3, N1.c(dk[i - 2])); d.e(0, 0.04, 0.5, 0.26, N1.c(col[i - 2])); d.e(0, 0.03, 0.42, 0.2, N1.c(dk[i - 2]))
                for (px, py) in [(-0.2, 0.02), (0.18, 0.04), (0.0, -0.06), (-0.08, 0.1), (0.24, -0.06)] { self.topping(l, i - 2, px * s, py * s, s * 0.12, px * 9, 1) }
            }
        }
    }
    private func ladle(_ ctx: GraphicsContext, _ p: CGPoint, rest: Bool = false) {
        let s = cell
        var g = ctx; g.translateBy(x: p.x, y: p.y); g.rotate(by: .radians(rest ? 0.5 : -0.3))
        g.volume(CGRect(x: -s / 2, y: -s, width: s, height: s * 1.4)) { l in
            let d = Pen(g: l, k: s)
            d.r(-0.05, -0.85, 0.1, 0.8, 0.05, N1.c(0xc99a62)); d.e(0, -0.86, 0.08, 0.08, N1.c(0xb58a58))
            if !rest { d.e(0, 0.06, 0.26, 0.2, N1.c(0xddb987)); d.e(0, 0.04, 0.2, 0.14, N1.c(0xe0503a)) }
        }
    }
    private func shaker(_ ctx: GraphicsContext, _ p: CGPoint, tilt: Double) {
        let s = cell
        var g = ctx; g.translateBy(x: p.x, y: p.y + (tilt > 0 ? sin(clock.T * 30) * 2 : 0)); g.rotate(by: .radians(tilt))
        g.volume(CGRect(x: -s / 2, y: -s / 2, width: s, height: s)) { l in
            let d = Pen(g: l, k: s)
            d.r(-0.24, -0.2, 0.48, 0.66, 0.12, N1.c(0xf4f8fa)); d.r(-0.2, 0.0, 0.4, 0.42, 0.09, N1.c(0xfbe08a))
            for j in 0..<6 { d.r(-0.14 + Double(j % 3) * 0.1, 0.08 + Double(j / 3) * 0.14, 0.09, 0.03, 0.015, N1.c(0xf5c93a)) }
            d.r(-0.27, -0.38, 0.54, 0.22, 0.09, N1.c(0xd9442e)); for x in [-0.1, 0.0, 0.1] { d.e(x, -0.3, 0.025, 0.025, .white.opacity(0.7)) }
        }
    }
    private func cutter(_ ctx: GraphicsContext, _ p: CGPoint, roll: Double, ang: Double, rest: Bool = false) {
        let s = cell * 0.5
        var g = ctx; g.translateBy(x: p.x, y: p.y)
        g.volume(CGRect(x: -s * 2, y: -s * 3, width: s * 4, height: s * 4)) { l in
            var hg = l; hg.rotate(by: .radians(rest ? -0.5 : ang + .pi / 2 + 0.25))
            let h = Pen(g: hg, k: s)
            h.r(-0.12, -1.0, 0.24, 1.0, 0.1, N1.c(0xaebbc2)); h.r(-0.26, -2.5, 0.52, 1.6, 0.26, .coral); h.r(-0.26, -2.5, 0.18, 1.6, 0.09, N1.c(0xf28a72))
            let d = Pen(g: l, k: s)
            d.e(0, 0, 0.92, 0.92, N1.c(0xaebbc2)); d.e(0, 0, 0.8, 0.8, N1.c(0xe3eaee))
            for j in 0..<4 { let a = roll + Double(j) * .pi / 2; d.e(cos(a) * 0.48, sin(a) * 0.48, 0.1, 0.1, N1.c(0xaebbc2)) }
            d.e(0, 0, 0.2, 0.2, .coral)
        }
    }

    // MARK: 손
    func touch(_ id: Int, _ ph: TouchPhase, _ p: CGPoint) {
        guide.touch(id, ph)
        switch ph {
        case .began:
            if phase == 5 {
                let dx = p.x - home.x, dy = p.y - home.y
                if hypot(dx, dy) < PR * 1.08 {
                    var a = atan2(dy, dx) * 180 / .pi - 30; while a < 0 { a += 360 }
                    func far(_ i: Int) -> Double { let d = abs(Double(i) * 60 + 30 - a); return min(d, 360 - d) }
                    // 빈 자리를 눌러도 가장 가까운 남은 조각이 집힌다
                    if let i = slices.indices.filter({ !slices[$0].gone && slices[$0].to < 0 && slices[$0].finger == nil }).min(by: { far($0) < far($1) }) { slices[i].finger = id; slices[i].start = p; S.pop(); Haptic.buzz(6); return }
                }
                if let j = friend(at: p), let i = slices.firstIndex(where: { !$0.gone && $0.to < 0 && $0.finger == nil }) { serve(i, to: j) } else { tapFriend(p) }
                return
            }
            if phase == 4 {
                if hypot(p.x - item(6).x, p.y - item(6).y) < cell * 0.7 || hypot(p.x - home.x, p.y - home.y) < PR * 1.6, stroke == nil {
                    stroke = (id, p, 0, false, false, 0, 1); S.knock(.iron, 0.25); Haptic.buzz(5)
                } else { tapFriend(p) }
                return
            }
            guard phase == 0 else { if hypot(p.x - mouth.x, p.y - mouth.y) < ovenW * 0.6 {
                S.knock(.stone, 0.4); Haptic.buzz(6)
                if phase == 2 {                                          // 화르르: 누를수록 빨리 구워진다
                    blaze = 1; phaseT = min(4.3, phaseT + 0.35); S.crunch(0.25)
                    for j in 0..<7 { sparks.add(0, mouth.x + Double(j - 3) * 12, mouth.y - 10, vx: Double(j - 3) * 35, vy: -150, life: 0.6, c: j % 2 == 0 ? .coral : .mustard, size: 0.8) }
                }
            } else { tapFriend(p) }; return }
            if hypot(p.x - grip.x, p.y - grip.y) < 64, !onPizza(p, 1.04), slideDrag == nil { slideDrag = (id, p); S.wood(PENTA[2], 0.5); Haptic.buzz(7); return }
            for i in 0..<6 where hypot(p.x - item(i).x, p.y - item(i).y) < cell * 0.62 {
                tool = i; toolPop[i] = 0
                carries[id] = Carry(tool: i, p: p, start: p, last: p)
                if i < 2 { S.wood(PENTA[4 + i], 0.5) } else { S.glass(PENTA[i + 2], 0.5) }; S.click(false); Haptic.buzz(6); return
            }
            if onPizza(p, 1.04) { carries[id] = Carry(tool: tool, p: p, start: p, moved: false, last: p); apply(tool == 6 ? 0 : tool, p, dist: 0); if tool == 0 { S.squish(0.3) }; return }
            if p.y < counterY, abs(p.x - home.x) < ovenW / 2 { if ready { phase = 1 } else { drop.kick(2) }; S.wood(PENTA[2], 0.5); Haptic.buzz(7); return }   // 화덕을 누르면 주걱이 스르르
            tapFriend(p)
        case .moved:
            if let d = slideDrag, d.id == id {
                let vx = mouth.x - home.x, vy = mouth.y - home.y, len = max(1, hypot(vx, vy))
                slideS = clamp(((p.x - d.start.x) * vx + (p.y - d.start.y) * vy) / (len * len) * 1.15, 0, 1); return
            }
            if var s = stroke, s.id == id {
                let dx = p.x - s.last.x, dy = p.y - s.last.y, dist = hypot(dx, dy)
                guard dist > 1 else { return }
                s.dx = s.dx * 0.6 + dx * 0.4; s.dy = s.dy * 0.6 + dy * 0.4; s.last = p
                if hypot(p.x - home.x, p.y - home.y) < PR * 1.05 { s.travel += dist; grain += dist; if grain > 16 { grain = 0; S.tick(1); S.crunch(0.08); Haptic.buzz(2) } }
                if hypot(p.x - home.x, p.y - home.y) < PR * 0.6 { s.near = true }
                if s.travel > PR * 0.8, s.near { addCut(atan2(s.dy, s.dx)); s.done = true; s.travel = 0; s.near = false }
                stroke = phase == 4 ? s : nil; return
            }
            if let i = slices.firstIndex(where: { $0.finger == id }) { slices[i].off = CGPoint(x: p.x - slices[i].start.x, y: p.y - slices[i].start.y - 12); return }
            guard var c = carries[id] else { return }
            let dist = hypot(p.x - c.last.x, p.y - c.last.y)
            if hypot(p.x - c.start.x, p.y - c.start.y) > 12 { c.moved = true }
            let fromItem = !onPizza(c.start, 1.04)
            if !fromItem { c.tool = tool }                              // 손을 안 떼고 계속 문질러도 소스 다음에 치즈가 나온다
            c.p = p; c.last = p; carries[id] = c
            if c.tool < 2 || !fromItem { apply(c.tool == 6 ? 0 : c.tool, p, dist: dist, from: fromItem && c.tool == 1) }
        case .ended:
            if let d = slideDrag, d.id == id { slideDrag = nil; if slideS > 0.2 || (ready && hypot(p.x - d.start.x, p.y - d.start.y) < 14) { phase = 1; S.pop() } else { drop.kick(2); S.wood(PENTA[1], 0.3) }; return }
            if let s = stroke, s.id == id {
                stroke = nil
                if !s.done, autoCut > 0.6 { autoCut = 0; S.tick(2) }       // 톡 누르거나 짧게 그어도 저절로 한 줄
                return
            }
            if let i = slices.firstIndex(where: { $0.finger == id }) {
                slices[i].finger = nil
                let c = sliceAt(i), a = (60.0 + 60 * Double(i)) * .pi / 180, tip = CGPoint(x: c.x + cos(a) * PR * 0.55, y: c.y + sin(a) * PR * 0.55)
                // 톡 누르면 덜 먹은 친구에게, 끌다 놓으면 어디서든 가장 가까운 친구에게
                let tap = hypot(p.x - slices[i].start.x, p.y - slices[i].start.y) < 14
                serve(i, to: tap ? eater : (0..<count).min { hypot(face($0).x - tip.x, face($0).y - tip.y) < hypot(face($1).x - tip.x, face($1).y - tip.y) } ?? 0)
                return
            }
            guard let c = carries.removeValue(forKey: id) else { return }
            guard c.tool <= 5, !onPizza(c.start, 1.04) else { return }
            if !c.moved { apply(c.tool, spot(c.tool), dist: 0); if c.tool == 0 { S.squish(0.3) } }      // 톡: 저절로 한 번
            else if c.tool >= 2 { let q = CGPoint(x: p.x, y: p.y - cell * 0.5); apply(c.tool, onPizza(q, 0.8) ? q : spot(c.tool), dist: 0) }
        }
    }
    private func serve(_ i: Int, to j: Int) {
        slices[i].from = sliceAt(i); slices[i].off = .zero; slices[i].to = j; slices[i].t = 0
        friends[j].openTo = 0.9; S.pop(); Haptic.buzz(6)
    }
    private func friend(at p: CGPoint) -> Int? { (0..<count).first { hypot(p.x - face($0).x, p.y - face($0).y) < k * 1.1 } }
    private func tapFriend(_ p: CGPoint) {
        if let i = friend(at: p) { friends[i].hop.kick(-2.5); friends[i].joy = 0.6; N1.voice(friends[i].kind); Haptic.buzz(5); return }
        N1.poke(&sparks, p)
    }
}

extension Play {
    static let pizza = Play(id: "pizza", name: "피자 만들기", hint: "소스를 바르고 고명을 올려 피자를 구워요.", make: { PizzaPlay() }) { g, t in
        let d = g.pen(50, 60, k: 30), out = (sin(t * 1.4) * 0.5 + 0.5) * 0.22
        g.fill(Path(roundedRect: CGRect(x: 44, y: 60, width: 12, height: 30), cornerRadius: 6), with: .color(Color(hex: 0xc99a62)))
        d.e(0, 0, 1.08, 1.08, Color(hex: 0xddb987))
        for i in 0..<6 {
            let a = Double(i) * TAU / 6 + 0.52, m = a + TAU / 12, o = i == 0 ? out : 0.03
            var s = g; s.translateBy(x: 50 + cos(m) * o * 30, y: 60 + sin(m) * o * 30)
            var w = Path(); w.move(to: .zero); w.addArc(center: .zero, radius: 30, startAngle: .radians(a), endAngle: .radians(a + TAU / 6), clockwise: false); w.closeSubpath()
            s.fill(w, with: .color(Color(hex: 0xd39a4e)))
            var c = s; c.clip(to: w)
            c.fill(ellipsePath(0, 0, 25.5, 25.5), with: .color(Color(hex: 0xfbd35e)))
            c.fill(ellipsePath(cos(m) * 15, sin(m) * 15, 5, 5), with: .color(Color(hex: 0xcf4630)))
            c.fill(ellipsePath(cos(m + 0.3) * 8, sin(m + 0.3) * 8, 2.6, 2.6), with: .color(Color(hex: 0x58a844)))
        }
        for j in 0..<2 { let ph = (t * 0.5 + Double(j) * 0.5).truncatingRemainder(dividingBy: 1); g.fill(ellipsePath(42 + Double(j) * 16 + sin(t * 2 + Double(j)) * 2, 28 - ph * 14, 3 + ph * 3, 3 + ph * 3), with: .color(.white.opacity(0.6 * (1 - ph)))) }
    }
}
