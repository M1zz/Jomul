import SwiftUI

/// 인형 옷 입히기(자석 옷 입히기 인형): 곰 인형이 서 있고 아래 옷장 서랍에 모자·윗옷·아래옷·신발·소품이 다섯 가지씩 있다.
/// 옷을 끌어 곰 가까이 가져가면 자석처럼 끌려가 착 붙는다(있던 옷은 서랍으로 돌아간다). 곰에게서 끌어내면 벗겨진다. 톡 누르기만 해도 날아가 붙는다.
/// 해 단추를 누르면 바깥이 맑음·비·눈·잔치로 바뀌고, 곰은 차림에 따라 떨거나(눈밭의 수영복) 빙그르 돌거나(발레 치마) 춤춘다.
/// 사진기 단추를 누르면 곰이 자세를 잡고 번쩍, 사진 한 장이 걸린다. 틀린 차림은 없다.
final class DressupPlay: ToyModel {
    private struct Drag { var slot: Int, item: Int; var p: CGPoint, start: CGPoint; var fromDoll: Bool; var moved = false; var near = false; var vx = 0.0 }
    private struct Fly { var slot: Int, item: Int; var a: CGPoint, b: CGPoint; var s0: Double, s1: Double; var t = 0.0; var wear: Bool }
    private struct Pose { var armL = 0.42, armR = 0.42, sx = 1.0, squash = 0.0, jump = 0.0, rot = 0.0, joy = false, cold = false, look = CGPoint.zero, T = 0.0 }

    private var clock = Clock(), sparks = Sparks()
    private var W = 0.0, H = 0.0
    private var worn = [Int](repeating: -1, count: 5)                 // 모자, 윗옷, 아래옷, 신발, 소품
    private var tab = 0, tabAge = 9.0
    private var scene = 0, prevScene = 0, fade = 1.0
    private var drags: [Int: Drag] = [:], flies: [Fly] = []
    private var squash = N1Spring(), armL = N1Spring(0.42), armR = N1Spring(0.42)
    private var spinT = 9.0, heroT = 9.0, nodT = 9.0, camT = 9.0, giggle = 9.0, flash = 0.0, beat = 0.0, fx = 0.0, hopT = 9.0
    private var photo: (worn: [Int], scene: Int)?, photoAge = 9.0
    private var press = [9.0, 9.0], look = CGPoint.zero, started = false

    // MARK: 자리
    private var tall: Bool { H > W * 1.05 }
    private var pad: Bool { N1.pad(W, H) }
    private var panel: CGRect {
        if tall { let pw = min(W - 16, 640), ph = min(H * 0.3, pad ? 300 : 250); return CGRect(x: (W - pw) / 2, y: H - ph - (pad ? H * 0.1 : 10), width: pw, height: ph) }
        let pw = min(W * 0.46, 560), ph = min(H - 20, 520)
        return CGRect(x: W - pw - (pad ? W * 0.06 : 10), y: (H - ph) / 2 + (pad ? 20 : 4), width: pw, height: ph)
    }
    private var feet: CGPoint { tall ? CGPoint(x: W / 2, y: panel.minY - 34) : CGPoint(x: panel.minX / 2, y: H * (pad ? 0.74 : 0.9)) }
    private var k: Double { min((feet.y - H * 0.09) / 3.9, (tall ? W : panel.minX) / 3.3, 165) }
    private var tabH: Double { clamp(panel.height * 0.27, 52, 76) }
    private var cols: Int { panel.width / (panel.height - tabH) > 1.8 ? 5 : 3 }
    private var cell: Double { let rows = cols == 5 ? 1.0 : 2.0; return min((panel.width - 16) / Double(cols), (panel.height - tabH - 14) / rows) }
    private func cellAt(_ i: Int) -> CGPoint {
        let p = panel, top = p.minY + tabH + 4, ah = p.height - tabH - 14
        if cols == 5 { return CGPoint(x: p.midX + (Double(i) - 2) * cell, y: top + ah / 2) }
        let row = i / 3, n = row == 0 ? 3.0 : 2.0, c = Double(i % 3)
        return CGPoint(x: p.midX + (c - (n - 1) / 2) * cell, y: top + ah / 2 + (Double(row) - 0.5) * cell)
    }
    private func tabAt(_ i: Int) -> CGPoint { CGPoint(x: panel.minX + panel.width * (Double(i) + 0.5) / 5, y: panel.minY + tabH / 2) }
    private func button(_ i: Int) -> CGPoint { let dx = min(feet.x - 44, k * 1.5 + 14); return CGPoint(x: feet.x + (i == 0 ? -dx : dx), y: feet.y - 34) }
    /// 따로 놓인 옷 한 벌이 차지하는 네모(인형 단위): 가운데와 크기
    private static func box(_ slot: Int, _ i: Int) -> (x: Double, y: Double, ext: Double) {
        let hats: [(Double, Double, Double)] = [(0, -2.62, 1.9), (0.05, -3.02, 1.15), (0.2, -2.86, 1.6), (0, -2.74, 1.5), (0, -2.8, 1.15)]
        let accs: [(Double, Double, Double)] = [(-0.75, -0.95, 2.5), (0.15, -1.1, 2.3), (0.05, -1.4, 1.3), (0, -1.0, 2.3), (0, -2.15, 1.0)]
        switch slot {
        case 0: return hats[i]
        case 1: return (0, -1.12, 2.1)
        case 2: return i == 1 ? (0, -0.6, 2.0) : (0, -0.5, 1.5)
        case 3: return i == 4 ? (0, -0.12, 2.0) : (0, -0.26, 1.5)
        default: return accs[i]
        }
    }
    private static let hand = (x: 1.18, y: -1.97)
    /// 인형 몸에서 그 옷이 붙는 자리(화면 좌표)
    private func anchor(_ slot: Int, _ i: Int) -> CGPoint {
        var b = Self.box(slot, i)
        if slot == 4, i == 0 { b.x += Self.hand.x; b.y += Self.hand.y } else if slot == 4, i == 1 { b.x += 1.37; b.y += -1.55 }
        return CGPoint(x: feet.x + b.x * k, y: feet.y + b.y * k)
    }

    // MARK: 흐름
    func tick(_ date: Date, _ size: CGSize) {
        W = size.width; H = size.height
        if !started {
            started = true
            switch N1.demo {
            case 1: worn = [1, 1, 1, 1, 1]; scene = 3; tab = 2
            case 2: worn = [-1, -1, 0, 4, -1]; scene = 2; tab = 3
            case 3: worn = [0, 0, 4, 0, 0]; scene = 1; tab = 4; camT = -1.2
            case 4: worn = [3, 3, 3, 3, 2]; scene = 2; tab = 1
            case 5: worn = [4, 4, 4, 1, 3]; scene = 0; tab = 4; heroT = -1.6
            default: break
            }
            prevScene = scene
        }
        let dt = clock.step(date), T = clock.T
        sparks.tick(dt); tabAge += dt; photoAge += dt; giggle += dt; hopT += dt
        fade = min(1, fade + dt * 2.2); flash = max(0, flash - dt * 2.6)
        for i in 0..<2 { press[i] += dt }
        look.x *= 1 - min(1, dt * 1.2); look.y *= 1 - min(1, dt * 1.2)
        let wasHero = heroT, wasCam = camT
        spinT += dt; heroT += dt; nodT += dt; camT += dt
        if wasCam < 0.25, camT >= 0.25 { snap() }
        if wasHero < 0, heroT >= 0 { S.boing(PENTA[3], 0.6); S.cymbal(0.1) }
        // 팔: 들고 있는 것·자세에 따라
        let posing = camT >= 0 && camT < 1.4, hero = heroT >= 0 && heroT < 1.1
        armR.to = posing ? 2.5 : hero ? 2.9 : worn[4] == 0 ? 2.35 : worn[4] == 1 ? 1.7 : 0.42
        armL.to = posing ? 2.5 : hero ? 0.9 : 0.42
        if dancing { armL.to += sin(T * TAU) * 0.5 + 0.5; if worn[4] != 0, worn[4] != 1 { armR.to += 0.5 - sin(T * TAU) * 0.5 } }
        armL.step(dt, k: 150, d: 11); armR.step(dt, k: 150, d: 11); squash.step(dt, k: 260, d: 10)
        // 날아가는 옷
        for i in flies.indices { flies[i].t += dt * 4.2 }
        for f in flies where f.t >= 1 {
            if f.wear { worn[f.slot] = f.item; attach(f.slot, f.item) } else { S.wood(PENTA[4], 0.25); Haptic.buzz(3) }
        }
        flies.removeAll { $0.t >= 1 }
        weather(dt)
    }
    private var warm: Int { [worn[0] == 3, worn[1] == 3, worn[2] == 3, worn[3] == 3, worn[4] == 2].filter { $0 }.count }
    private var cold: Bool { scene == 2 && warm < 2 }
    private var covered: Bool { worn[4] == 0 || worn[0] == 0 || worn[1] == 0 }
    private var dancing: Bool { scene == 3 && (worn[0] == 1 || worn[0] == 4 || worn[4] == 1 || worn[2] == 1) && drags.isEmpty }

    /// 날씨와 차림에 따른 잔잔한 반응
    private func weather(_ dt: Double) {
        let T = clock.T, f = feet, k = k
        fx -= dt; beat -= dt
        if dancing, beat <= 0 {
            beat = 0.5
            let n = [0, 2, 4, 2, 5, 4, 2, 0][Int(T * 2) % 8]
            S.pluck(PENTA[n], 0.16)
            if Int(T * 2) % 4 == 0 { sparks.add(5, f.x + Double.random(in: -1...1) * k, f.y - k * 2.6, vy: -50, life: 1.2) }
        }
        guard fx <= 0 else { return }
        switch scene {
        case 2:
            if cold { fx = 0.55; S.tick(4); Haptic.buzz(2); if Int(T) % 3 == 0 { sparks.add(6, f.x + k * 0.3, f.y - k * 1.85, vx: 20, vy: -26, life: 1, size: 0.7) } }
            else { fx = 3.2; sparks.hearts(f.x, f.y - k * 3, n: 1) }
        case 1:
            if worn[4] == 0 {
                fx = 0.3; let a = anchor(4, 0)
                sparks.add(3, a.x + Double.random(in: -1...1) * k, a.y - k * 0.75, vx: Double.random(in: -60...60), vy: -120, life: 0.45, c: .white, size: 0.7)
            } else if !covered {
                fx = 0.6; S.drop(PENTA[Int.random(in: 5...8)], 0.14)
                for s in [-1.0, 1.0] { sparks.add(3, f.x + Double.random(in: -0.5...0.5) * k, f.y - k * 2.7, vx: s * 60, vy: -110, life: 0.45, c: .white, size: 0.7) }
            } else { fx = 0.6 }
            if worn[3] == 0, hopT > 4, drags.isEmpty {                 // 장화를 신으면 물웅덩이에서 첨벙
                hopT = 0; S.splash(0.3); Haptic.buzz(6)
                for j in 0..<8 { sparks.add(3, f.x + Double(j - 4) * 9, f.y, vx: Double(j - 4) * 34 + 17, vy: -230, life: 0.6, c: N1.c(0xdff1fa)) }
            }
        case 0:
            if warm >= 3 { fx = 1.1; sparks.add(3, f.x + k * 0.62, f.y - k * 2.3, vx: 24, vy: -20, life: 0.7, c: N1.c(0x9fd8f0), size: 0.9) }
            else { fx = 4; if worn[4] == 4 { sparks.add(0, f.x + k * 0.5, f.y - k * 2.4, vy: -40, life: 0.7, c: .white, size: 0.8) } }
        default: fx = 1
        }
    }
    /// 옷이 착 붙었다
    private func attach(_ slot: Int, _ i: Int) {
        let a = anchor(slot, i)
        S.click(true); S.knock(.wood, 0.5); S.glass(PENTA[slot + 3], 0.4); Haptic.buzz(10)
        squash.kick(1.6)
        for j in 0..<6 { let ang = Double(j) / 6 * TAU; sparks.add(0, a.x, a.y, vx: cos(ang) * 120, vy: sin(ang) * 120 - 60, life: 0.5, c: j % 2 == 0 ? .mustard : .white, size: 0.7) }
        if slot == 2, i == 1 { spinT = 0; N1.tune([(3, 0), (5, 0.12), (7, 0.24), (9, 0.36)]) }
        else if slot == 4, i == 3 { heroT = -0.15 }
        else if slot == 4, i == 4 { nodT = 0; N1.tune([(4, 0.05), (7, 0.2)], kind: 2) }
        else if slot == 0, i == 4 { sparks.burst(a.x, a.y, n: 8, speed: 150) }
        World.shared.add(2)
    }
    /// 찰칵
    private func snap() {
        flash = 1; S.click(false); S.tick(4); S.glass(PENTA[9], 0.5); Haptic.buzz(12)
        photo = (worn, scene); photoAge = 0
        sparks.burst(feet.x, feet.y - k * 1.6, n: 12, speed: 260)
        World.shared.add(4)
    }
    private func pose() -> Pose {
        let T = clock.T
        var p = Pose(armL: armL.x, armR: armR.x, T: T)
        p.squash = squash.x * 0.05; p.look = look
        if spinT < 0.8 { p.sx = cos(N1.ease(spinT / 0.8) * TAU) }
        if heroT >= 0, heroT < 1.1 { p.jump = sin(heroT / 1.1 * .pi) * 0.55; p.joy = true } else if heroT < 0, heroT > -0.15 { p.squash += 0.08 * (1 + heroT / 0.15) }
        if nodT < 0.7 { p.rot = sin(nodT * 18) * 0.07 * (1 - nodT / 0.7) }
        if camT >= 0, camT < 0.25 { p.squash += 0.07 * sin(camT / 0.25 * .pi) }
        if camT >= 0.25, camT < 1.4 { p.joy = true; p.jump = max(p.jump, sin(min(1, (camT - 0.25) * 3) * .pi) * 0.12) }
        if giggle < 0.5 { p.rot += sin(giggle * 40) * 0.035 * (1 - giggle / 0.5); p.joy = true }
        if hopT < 0.5 { p.jump = max(p.jump, sin(hopT / 0.5 * .pi) * 0.22) }
        if dancing { p.rot += sin(T * TAU) * 0.07; p.jump = max(p.jump, abs(sin(T * TAU)) * 0.07); p.joy = Int(T * 2) % 4 == 0 }
        if cold { p.cold = true; p.rot += sin(T * 41) * 0.012 }
        return p
    }

    // MARK: 그리기
    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        let T = clock.T, f = feet, k = k
        if fade < 1 { scenery(ctx, prevScene) }
        var sc = ctx; sc.opacity = fade; scenery(sc, scene)
        if let ph = photo { polaroid(ctx, ph.worn, ph.scene) }
        // 붙을 자리의 은은한 빛
        for d in drags.values where d.near { let a = anchor(d.slot, d.item); N1.glow(ctx, a.x, a.y, k * 0.75, t: T, col: .white) }
        let p = pose()
        N1.shadow(ctx, f.x, f.y + k * 0.04, k * (0.95 - p.jump * 0.5))
        doll(ctx, f.x, f.y, k: k, worn: worn, pose: p)
        precipitation(ctx)
        chest(ctx)
        for i in 0..<2 { knob(ctx, i) }
        for fl in flies {
            let e = N1.ease(fl.t), x = fl.a.x + (fl.b.x - fl.a.x) * e, y = fl.a.y + (fl.b.y - fl.a.y) * e - sin(e * .pi) * 30
            piece(ctx, fl.slot, fl.item, at: CGPoint(x: x, y: y), size: fl.s0 + (fl.s1 - fl.s0) * e, tilt: 0)
        }
        for d in drags.values {
            let q = held(d)
            N1.shadow(ctx, q.x, q.y + cell * 0.62, cell * 0.36, 0.1)
            piece(ctx, d.slot, d.item, at: q, size: d.near ? Self.box(d.slot, d.item).ext * k : cell * 1.2, tilt: clamp(d.vx * 0.0006, -0.25, 0.25))
        }
        sparks.draw(ctx)
        if flash > 0 { ctx.fill(Path(CGRect(x: -BLEED, y: -BLEED, width: W + BLEED * 2, height: H + BLEED * 2)), with: .color(.white.opacity(flash * 0.85))) }
    }
    /// 끌고 있는 옷의 자리: 손가락 조금 위, 인형 가까이에선 자석처럼 붙을 자리로 끌려간다
    private func held(_ d: Drag) -> CGPoint {
        let a = anchor(d.slot, d.item), raw = CGPoint(x: d.p.x, y: d.p.y - cell * 0.45)
        guard d.near else { return raw }
        return CGPoint(x: raw.x + (a.x - raw.x) * 0.55, y: raw.y + (a.y - raw.y) * 0.55)
    }
    private func nearDoll(_ p: CGPoint) -> Bool { abs(p.x - feet.x) < k * 1.55 && p.y > feet.y - k * 3.7 && p.y < feet.y + k * 0.35 && !panel.contains(p) }

    private func scenery(_ g: GraphicsContext, _ s: Int) {
        let T = clock.T, f = feet, k = k, hz = (f.y - k * 0.32) / H, u = min(k, 130)
        let left = f.x - k * 1.95, right = tall ? f.x + k * 1.95 : min(f.x + k * 1.95, panel.minX - k * 0.5), wide = left > k * 1.6
        switch s {
        case 1:
            Backdrops.outdoor(g, W, H, sky: (0x9db3c7, 0xd3dee6), ground: (0x8fc9a2, 0x74b08a), hz: hz)
            for (i, fx) in [0.16, 0.5, 0.84].enumerated() {
                let x = W * fx + sin(T * 0.2 + Double(i)) * 14, y = H * (0.1 + 0.05 * Double(i % 2)), r = u * 0.42
                for (dx, q) in [(-0.9, 0.62), (0.0, 0.9), (0.9, 0.66)] { g.fill(ellipsePath(x + dx * r, y, r * q, r * q * 0.72), with: .color(N1.c(0xeef2f5, 0.9))) }
            }
            for (dx, w) in [(-1.25, 0.8), (1.2, 0.6)] {                // 물웅덩이
                let x = f.x + dx * k, y = f.y + k * 0.16, rip = (T * 0.6 + dx).truncatingRemainder(dividingBy: 1)
                g.fill(ellipsePath(x, y, k * w, k * w * 0.2), with: .color(N1.c(0xcfe6f2, 0.9)))
                g.stroke(ellipsePath(x, y, k * w * rip, k * w * 0.2 * rip), with: .color(.white.opacity(0.7 * (1 - rip))), lineWidth: 2.5)
            }
            g.thing(.frog, left + u * 0.2, f.y + u * 0.2, k: u * 0.26, t: T); g.thing(.mushroom, right, f.y - u * 0.05, k: u * 0.3, t: T)
            if wide { g.thing(.tree, left - k * 1.3, f.y - k * 0.1, k: u * 0.9, t: T); g.thing(.snail, right + k * 1.2, f.y + u * 0.3, k: u * 0.24, t: T) }
        case 2:
            Backdrops.outdoor(g, W, H, sky: (0xc6ddef, 0xf1f7fb), ground: (0xffffff, 0xdfeaf3), hz: hz)
            g.thing(.pine, left, f.y - k * 0.12, k: u * 0.75, t: T); g.thing(.snowman, right, f.y + u * 0.1, k: u * 0.42, t: T)
            if wide { g.thing(.igloo, left - k * 1.5, f.y, k: u * 0.6, t: T); g.thing(.pine, right + k * 1.4, f.y - k * 0.2, k: u * 0.95, t: T); g.thing(.penguin, right + k * 0.6, f.y + u * 0.4, k: u * 0.3, t: T) }
        case 3:
            Backdrops.outdoor(g, W, H, sky: (0xf7b9c6, 0xfdebd9), ground: (0xf6dc96, 0xeec56c), hz: hz)
            N1.bunting(g, from: CGPoint(x: -20, y: H * 0.1), to: CGPoint(x: W + 20, y: H * 0.1), sag: H * 0.07, n: max(7, Int(W / 56)), t: T, size: min(30, u * 0.26))
            for (i, dx) in [-1.0, 1.0].enumerated() {
                let x = dx < 0 ? left : right
                for j in 0..<3 { g.thing(.balloon, x + Double(j - 1) * u * 0.34, f.y - k * (1.5 + Double((j + i) % 2) * 0.4) + sin(T * 1.2 + Double(j + i * 2)) * 5, k: u * 0.3, t: T + Double(j), shadow: false) }
            }
            g.thing(.gift, left, f.y + u * 0.14, k: u * 0.3, t: T); g.thing(.cake, right, f.y + u * 0.14, k: u * 0.32, t: T, on: true)
            if wide { g.thing(.tent, left - k * 1.5, f.y - k * 0.05, k: u * 0.8, t: T); g.thing(.gift, right + k * 1.2, f.y + u * 0.3, k: u * 0.4, t: T) }
        default:
            Backdrops.outdoor(g, W, H, hz: hz)
            let sx = W * 0.82, sy = H * 0.13, sr = u * 0.3
            for i in 0..<10 { let a = Double(i) / 10 * TAU + T * 0.2; g.fill(ellipsePath(sx + cos(a) * sr * 1.5, sy + sin(a) * sr * 1.5, sr * 0.2, sr * 0.09, a), with: .color(N1.c(0xfbe08a))) }
            g.fill(ellipsePath(sx, sy, sr, sr), with: .color(N1.c(0xf9d65a)))
            g.thing(.cloud, W * 0.2 + sin(T * 0.12) * 30, H * 0.17, k: u * 0.4, t: T, shadow: false)
            g.thing(.tree, left - u * 0.1, f.y - k * 0.14, k: u * 0.85, t: T)
            for (i, dx) in [-1.1, 1.25, 1.75, -0.55].enumerated() { g.thing(.flower, f.x + dx * k * (tall ? 1 : 0.92), f.y + u * (0.14 + 0.1 * Double(i % 2)), k: u * 0.2, t: T + Double(i)) }
            g.thing(.butterfly, right - u * 0.1 + sin(T * 0.7) * 20, f.y - k * 1.4 + sin(T * 1.3) * 14, k: u * 0.2, t: T, shadow: false)
            if wide { g.thing(.house, left - k * 1.7, f.y - k * 0.2, k: u * 0.85, t: T); g.thing(.duck, right + k * 1.1, f.y + u * 0.3, k: u * 0.28, t: T) }
        }
    }
    private func precipitation(_ ctx: GraphicsContext) {
        guard scene == 1 || scene == 2 else { return }
        let T = clock.T, n = Int(W / 14), fall = feet.y + 30 + BLEED * 0.3
        for i in 0..<n {
            let fx = (Double(i) * 0.618).truncatingRemainder(dividingBy: 1), sp = scene == 1 ? 1.5 : 0.16 + Double(i % 3) * 0.04
            let fy = (Double(i) * 0.371 + T * sp).truncatingRemainder(dividingBy: 1), x = fx * (W + 80) - 40, y = fy * fall - BLEED * 0.3
            if scene == 1 { ctx.fill(Path(roundedRect: CGRect(x: x, y: y, width: 3.5, height: 16), cornerRadius: 2), with: .color(.white.opacity(0.55 * fade))) }
            else { let r = 3.0 + Double(i % 3); ctx.fill(ellipsePath(x + sin(T * 0.9 + Double(i)) * 12, y, r, r), with: .color(.white.opacity(0.92 * fade))) }
        }
    }

    /// 옷장 서랍: 위에 갈래 단추 다섯, 아래에 옷 다섯 벌
    private func chest(_ ctx: GraphicsContext) {
        let p = panel, T = clock.T
        N1.shadow(ctx, p.midX, p.maxY + 8, p.width * 0.5, 0.1)
        N1.wood(ctx, p, radius: 22, col: N1.c(0xe7c592), edge: 8)
        let tray = CGRect(x: p.minX + 8, y: p.minY + tabH, width: p.width - 16, height: p.height - tabH - 8)
        ctx.fill(Path(roundedRect: tray, cornerRadius: 16), with: .color(N1.c(0xc9a06c)))
        ctx.fill(Path(roundedRect: tray.insetBy(dx: 0, dy: 2).offsetBy(dx: 0, dy: 2), cornerRadius: 16), with: .color(N1.c(0xf6e6c8)))
        for i in 0..<5 {
            let c = tabAt(i), on = i == tab, w = p.width / 5 - 8, h = tabH - 12
            let lift = on ? -3.0 * N1.pop(tabAge, 0.25) : 0
            N1.rr(ctx, c.x - w / 2, c.y - h / 2 + 4, w, h, 14, .black.opacity(0.12))
            N1.rr(ctx, c.x - w / 2, c.y - h / 2 + lift, w, h + (on ? 14 : 0), 14, on ? N1.c(0xf6e6c8) : N1.c(0xd9b27c))
            piece(ctx, i, [1, 1, 4, 1, 1][i], at: CGPoint(x: c.x, y: c.y + lift), size: min(w, h) * 0.86, tilt: 0, flat: true)
        }
        for i in 0..<5 {
            let c = cellAt(i), s = cell
            ctx.fill(ellipsePath(c.x, c.y + s * 0.3, s * 0.36, s * 0.09), with: .color(N1.c(0xb58a58, 0.28)))
            let away = worn[tab] == i || drags.values.contains { $0.slot == tab && $0.item == i } || flies.contains { $0.slot == tab && $0.item == i }
            guard !away else { continue }
            let sc = N1.pop(tabAge - Double(i) * 0.05, 0.28), bob = sin(T * 1.6 + Double(i) * 1.3) * 1.5
            if sc > 0.02 { piece(ctx, tab, i, at: CGPoint(x: c.x, y: c.y + bob), size: s * 0.84 * sc, tilt: sin(T * 1.1 + Double(i)) * 0.03) }
        }
    }
    /// 둥근 나무 단추 둘: 0 날씨 바꾸기, 1 사진기
    private func knob(_ ctx: GraphicsContext, _ i: Int) {
        let c = button(i), r = 33.0 * (press[i] < 0.25 ? 0.88 + 0.12 * N1.back(press[i] / 0.25) : 1), T = clock.T
        ctx.fill(ellipsePath(c.x, c.y + 6, r, r), with: .color(.black.opacity(0.14)))
        ctx.fill(ellipsePath(c.x, c.y + 4, r, r), with: .color(N1.c(0xc9a06c)))
        ctx.fill(ellipsePath(c.x, c.y, r, r), with: .color(N1.c(0xf6e6c8)))
        let d = ctx.pen(c.x, c.y, k: r)
        if i == 1 {
            d.r(-0.56, -0.34, 1.12, 0.76, 0.16, .ink); d.r(-0.3, -0.5, 0.36, 0.22, 0.06, .ink)
            d.e(0, 0.04, 0.27, 0.27, .cream); d.e(0, 0.04, 0.17, 0.17, .sky); d.e(-0.05, -0.02, 0.06, 0.06, .white); d.e(0.4, -0.2, 0.06, 0.06, .coral)
            return
        }
        switch (scene + 1) % 4 {                                        // 다음에 올 날씨
        case 1: for (x, q) in [(-0.25, 0.24), (0.05, 0.32), (0.32, 0.22)] { d.e(x, -0.14, q, q * 0.85, N1.c(0x9db3c7)) }; for x in [-0.25, 0.05, 0.33] { d.l([(x, 0.22), (x - 0.06, 0.46)], .sky, 0.09) }
        case 2: for j in 0..<3 { let a = Double(j) * .pi / 3 + T * 0.4; d.l([(cos(a) * 0.5, sin(a) * 0.5), (-cos(a) * 0.5, -sin(a) * 0.5)], N1.c(0x7fb6dc), 0.11) }; d.e(0, 0, 0.12, 0.12, .white)
        case 3: d.l([(0.05, 0.1), (0, 0.6)], .ink.opacity(0.5), 0.04); d.e(0.05, -0.14, 0.34, 0.4, .coral); d.e(-0.06, -0.26, 0.09, 0.12, .white.opacity(0.5))
        default: for j in 0..<8 { let a = Double(j) / 8 * TAU + T * 0.3; d.e(cos(a) * 0.52, sin(a) * 0.52, 0.1, 0.05, .mustard, a) }; d.e(0, 0, 0.32, 0.32, .mustard)
        }
    }
    /// 걸어 둔 사진 한 장
    private func polaroid(_ ctx: GraphicsContext, _ w: [Int], _ s: Int) {
        let k = k, c = CGPoint(x: max(k * 0.62, feet.x - k * 1.5), y: feet.y - k * 2.75), sc = N1.pop(photoAge - 0.25, 0.35)
        guard sc > 0.02 else { return }
        var g = ctx; g.translateBy(x: c.x, y: c.y); g.rotate(by: .radians(-0.1 + sin(clock.T * 1.2) * 0.015)); g.scaleBy(x: sc, y: sc)
        let pw = k * 0.96, ph = k * 1.16
        g.volume(CGRect(x: -pw / 2, y: -ph / 2, width: pw, height: ph)) { l in
            N1.rr(l, -pw / 2, -ph / 2, pw, ph, 6, .white)
            let inner = CGRect(x: -pw / 2 + 6, y: -ph / 2 + 6, width: pw - 12, height: ph - 26)
            var q = l; q.clip(to: Path(roundedRect: inner, cornerRadius: 3))
            let sky: [UInt32] = [0xbfe3f2, 0xb4c6d6, 0xd6e7f3, 0xf9cdd4], land: [UInt32] = [0xa8dfb4, 0x8fc9a2, 0xffffff, 0xf6dc96]
            q.fill(Path(inner), with: .color(N1.c(sky[s]))); q.fill(Path(CGRect(x: inner.minX, y: inner.maxY - ph * 0.2, width: inner.width, height: ph * 0.2)), with: .color(N1.c(land[s])))
            var ps = Pose(armL: 2.5, armR: 2.5); ps.joy = true
            doll(q, 0, inner.maxY - ph * 0.08, k: ph * 0.19, worn: w, pose: ps, plain: true)
        }
        g.fill(ellipsePath(0, -ph / 2 + 1, 6, 6), with: .color(.coral))
    }

    // MARK: 인형과 옷
    private func doll(_ ctx: GraphicsContext, _ x: Double, _ y: Double, k: Double, worn: [Int], pose p: Pose, plain: Bool = false) {
        var g = ctx
        g.translateBy(x: x, y: y - p.jump * k); g.rotate(by: .radians(p.rot)); g.scaleBy(x: p.sx * (1 + p.squash * 0.6), y: 1 - p.squash)
        let body: (inout GraphicsContext) -> Void = { l in
            let d = Pen(g: l, k: k), T = p.T, c = N1.pal(0), br = 1 + sin(T * 1.8) * 0.012
            if worn[4] == 3 { Self.acc(d, 3, T, hand: Self.hand, lift: p.jump) }
            for s in [-1.0, 1.0] {
                let arm = d.turned(s * 0.6, -1.45, -s * (s < 0 ? p.armL : p.armR))
                arm.e(0, 0.36, 0.2, 0.46, c.main); arm.e(0, 0.74, 0.19, 0.17, c.dark); arm.e(0, 0.76, 0.1, 0.08, c.belly)
                if worn[1] >= 0 { Self.sleeve(arm, worn[1]) }
            }
            for s in [-1.0, 1.0] { d.r(s * 0.32 - 0.19, -0.6, 0.38, 0.5, 0.16, c.main); d.e(s * 0.34, -0.1, 0.3, 0.16, c.dark); d.e(s * 0.34, -0.08, 0.16, 0.08, c.belly) }
            d.e(0, -1.05, 0.7 * br, 0.72, c.main); d.e(0, -0.98, 0.44, 0.46, c.belly)
            if worn[2] >= 0, worn[2] != 1 { Self.bottom(d, worn[2], T) }
            if worn[3] >= 0 { Self.shoes(d, worn[3]) }
            if worn[1] >= 0 { Self.top(d, worn[1]) }
            if worn[2] == 1 { Self.bottom(d, 1, T, flare: abs(p.sx) < 0.98 ? 0.25 : 0) }
            if worn[4] == 2 { Self.acc(d, 2, T, hand: Self.hand) }
            if worn[4] == 3 { d.r(-0.4, -1.76, 0.8, 0.16, 0.08, .coral); d.e(0, -1.66, 0.1, 0.1, .mustard) }
            var hg = l; hg.translateBy(x: 0, y: -2.05 * k)
            N1.head(Pen(g: hg, k: k * 1.05), kind: 0, t: T, look: p.look, open: p.cold ? 0 : (p.joy ? 0.5 : 0), joy: p.joy, sad: false)
            if p.cold {                                                 // 덜덜: 파래진 볼과 떨리는 입
                d.e(-0.46, -1.94, 0.12, 0.07, N1.c(0x9fd0f0, 0.7)); d.e(0.46, -1.94, 0.12, 0.07, N1.c(0x9fd0f0, 0.7))
                d.r(-0.13, -1.82, 0.26, 0.1, 0.03, .white); for x in [-0.045, 0.045] { d.l([(x, -1.82), (x, -1.72)], .ink.opacity(0.5), 0.02) }
            }
            if worn[0] >= 0 { Self.hat(d, worn[0], T) }
            if worn[4] == 4 { Self.acc(d, 4, T, hand: Self.hand) }
            if worn[4] == 0 || worn[4] == 1 {                           // 손에 든 것은 손을 따라간다
                let a = -p.armR
                Self.acc(d, worn[4], T, hand: (0.6 - 0.78 * sin(a), -1.45 + 0.78 * cos(a)))
            }
        }
        if plain { body(&g) } else { g.volume(CGRect(x: -k * 1.9, y: -k * 4, width: k * 3.8, height: k * 4.2), body) }
    }
    /// 따로 놓인 옷 한 벌(서랍·끌기). at이 가운데, size가 긴 쪽 길이
    private func piece(_ ctx: GraphicsContext, _ slot: Int, _ i: Int, at: CGPoint, size: Double, tilt: Double, flat: Bool = false) {
        let b = Self.box(slot, i), kk = size / b.ext, T = clock.T
        var g = ctx; g.translateBy(x: at.x, y: at.y); g.rotate(by: .radians(tilt)); g.translateBy(x: -b.x * kk, y: -b.y * kk)
        let body: (inout GraphicsContext) -> Void = { l in
            let d = Pen(g: l, k: kk)
            switch slot {
            case 0: Self.hat(d, i, T)
            case 1: for s in [-1.0, 1.0] { Self.sleeve(d.turned(s * 0.6, -1.45, -s * 0.5), i) }; Self.top(d, i)
            case 2: Self.bottom(d, i, T)
            case 3: Self.shoes(d, i)
            default: Self.acc(d, i, T, hand: (0, 0))
            }
        }
        if flat { body(&g) } else { g.volume(CGRect(x: (b.x - b.ext / 2) * kk, y: (b.y - b.ext / 2) * kk, width: b.ext * kk, height: b.ext * kk), body) }
    }
    private static func clipped(_ d: Pen, top: Double, bottom: Double, grow: Double = 0.05) -> Pen {
        var c = d.g
        let k = d.k
        c.clip(to: ellipsePath(0, -1.05 * k, (0.7 + grow) * k, (0.72 + grow) * k)); c.clip(to: Path(CGRect(x: -k, y: top * k, width: 2 * k, height: (bottom - top) * k)))
        return Pen(g: c, k: k)
    }
    private static let topCol: [UInt32] = [0xf7cf3a, 0xfbf6ea, 0x9cc9ee, 0xe8604a, 0x3f7fd0]
    private static func sleeve(_ a: Pen, _ i: Int) {
        let col = N1.c(topCol[i])
        if i == 1 { a.e(0, 0.14, 0.25, 0.3, col); a.r(-0.23, 0.26, 0.46, 0.09, 0.04, .coral); return }
        a.e(0, 0.3, 0.25, 0.46, col)
        a.r(-0.21, 0.56, 0.42, 0.12, 0.05, [N1.c(0xe0b528), .coral, .white, .cream, .mustard][i])
    }
    private static func top(_ d: Pen, _ i: Int) {
        let hem = i == 0 ? -0.4 : -0.58, q = clipped(d, top: -1.9, bottom: hem), col = N1.c(topCol[i])
        q.r(-1, -1.9, 2, 1.6, 0, col)
        switch i {
        case 0: q.r(-0.025, -1.9, 0.05, 1.6, 0, N1.c(0xe0b528)); for y in [-1.4, -1.1, -0.8] { q.e(0.12, y, 0.055, 0.055, .ink) }; q.r(-0.5, -0.86, 0.3, 0.06, 0.03, N1.c(0xe0b528)); q.r(-1, -1.78, 2, 0.14, 0, N1.c(0xe0b528))
        case 1: for j in 0..<6 { q.r(-1, -1.62 + Double(j) * 0.22, 2, 0.1, 0, .coral) }
        case 2: for j in 0..<12 { q.e(-0.5 + Double(j % 4) * 0.33 + (j / 4 % 2 == 0 ? 0 : 0.16), -1.45 + Double(j / 4) * 0.32, 0.05, 0.05, .white) }; for y in [-1.35, -1.05, -0.78] { q.e(0, y, 0.045, 0.045, N1.c(0x5f93c4)) }
        case 3:
            var z: [(Double, Double)] = []; for j in 0...10 { z.append((-0.8 + Double(j) * 0.16, j % 2 == 0 ? -1.08 : -1.26)) }
            q.l(z, .cream, 0.07); q.r(-1, -0.72, 2, 0.14, 0, N1.c(0xc94a38)); q.r(-1, -1.78, 2, 0.16, 0, .cream)
        default: q.star(0, -1.14, 0.3, .mustard); q.r(-1, -0.72, 2, 0.14, 0, .mustard); q.e(0, -0.65, 0.09, 0.07, .coral)
        }
    }
    private static func bottom(_ d: Pen, _ i: Int, _ T: Double, flare: Double = 0) {
        if i == 1 {                                                     // 발레 치마
            let w = 0.92 + flare
            for (j, col) in [N1.c(0xf48fb1), N1.c(0xfbc3d6)].enumerated() {
                let y = -0.5 + Double(j) * -0.1, ww = w - Double(j) * 0.1
                d.p([(-0.42, -0.84), (0.42, -0.84), (ww, y), (-ww, y)], col)
                for n in 0..<7 { d.e(-ww + ww * 2 * (Double(n) + 0.5) / 7, y, ww / 6.4, 0.1 + sin(T * 3 + Double(n)) * 0.01, col) }
            }
            d.r(-0.46, -0.9, 0.92, 0.14, 0.07, .coral); d.e(0.3, -0.83, 0.07, 0.07, .mustard)
            return
        }
        let col = [N1.c(0x4fb8a0), .clear, N1.c(0x9cc9ee), N1.c(0x9a7fd0), N1.c(0x4a6fa5)][i], len = i == 0 ? -0.36 : -0.17
        for s in [-1.0, 1.0] { d.r(s * 0.32 - 0.22, -0.66, 0.44, len + 0.66, 0.13, col) }
        let q = clipped(d, top: -0.82, bottom: -0.2, grow: 0.04)
        q.r(-1, -0.82, 2, 0.7, 0, col)
        switch i {
        case 0: for (x, y) in [(-0.4, -0.6), (0.0, -0.7), (0.38, -0.56), (-0.3, -0.42), (0.3, -0.44)] { d.e(x, y, 0.055, 0.055, .white) }; q.r(-1, -0.82, 2, 0.09, 0, .white)
        case 2: for (x, y) in [(-0.4, -0.62), (0.0, -0.7), (0.4, -0.6), (-0.32, -0.36), (0.32, -0.34)] { d.e(x, y, 0.05, 0.05, .white) }; q.r(-1, -0.82, 2, 0.08, 0, .white)
        case 3: for y in [-0.6, -0.42, -0.26] { d.r(-0.54, y, 0.44, 0.035, 0.015, N1.c(0x7f63b8)); d.r(0.1, y, 0.44, 0.035, 0.015, N1.c(0x7f63b8)) }; q.r(-1, -0.82, 2, 0.1, 0, N1.c(0x7f63b8))
        default: for s in [-1.0, 1.0] { d.r(s * 0.32 - 0.22, -0.29, 0.44, 0.12, 0.05, N1.c(0x8fb0dc)) }; q.r(-1, -0.82, 2, 0.09, 0, N1.c(0x35548a)); d.e(0, -0.71, 0.05, 0.05, .mustard)
        }
    }
    private static func shoes(_ d: Pen, _ i: Int) {
        for s in [-1.0, 1.0] {
            let x = s * 0.34
            switch i {
            case 0: d.r(x - 0.23, -0.54, 0.46, 0.5, 0.1, N1.c(0xf7cf3a)); d.e(x + s * 0.07, -0.1, 0.34, 0.17, N1.c(0xf7cf3a)); d.r(x - 0.23, -0.54, 0.46, 0.1, 0.05, N1.c(0xe0b528)); d.r(x - 0.27 + s * 0.07, -0.02, 0.68, 0.07, 0.03, N1.c(0xe0b528))
            case 1: d.e(x + s * 0.05, -0.1, 0.33, 0.18, .coral); d.r(x - 0.2, -0.27, 0.4, 0.09, 0.04, .coral); d.e(x + s * 0.12, -0.225, 0.05, 0.05, .white); d.e(x + s * 0.14, -0.13, 0.1, 0.04, .white.opacity(0.4))
            case 2:
                for e in [-0.1, 0.1] { d.e(x + e, -0.34, 0.07, 0.16, .white, e * 2); d.e(x + e, -0.33, 0.03, 0.1, N1.c(0xf3b6bd), e * 2) }
                d.e(x, -0.1, 0.34, 0.2, .white); d.eyes(x, -0.14, 0.1, 0.03); d.e(x, -0.07, 0.035, 0.025, N1.c(0xf3b6bd))
            case 3: d.r(x - 0.23, -0.46, 0.46, 0.42, 0.1, N1.c(0x9a6a44)); d.e(x + s * 0.07, -0.1, 0.34, 0.17, N1.c(0x9a6a44)); d.r(x - 0.28, -0.56, 0.56, 0.18, 0.09, .cream)
            default: d.e(x + s * 0.3, -0.08, 0.52, 0.16, N1.c(0x4fb8a0), s * 0.12); d.e(x, -0.14, 0.26, 0.17, N1.c(0x3d9c86)); for e in [0.3, 0.5] { d.l([(x + s * e, -0.14), (x + s * (e + 0.22), -0.03)], N1.c(0x3d9c86), 0.035) }
            }
        }
    }
    private static func hat(_ d: Pen, _ i: Int, _ T: Double) {
        switch i {
        case 0: d.dome(0, -2.4, 0.64, 0.46, N1.c(0xf7cf3a)); d.e(0, -2.4, 0.92, 0.15, N1.c(0xe0b528)); d.e(0, -2.44, 0.62, 0.09, N1.c(0xf7cf3a))
        case 1:
            let c = d.turned(0.05, -2.56, 0.1)
            c.p([(-0.32, 0), (0.32, 0), (0, -0.9)], .coral); c.p([(-0.25, -0.2), (0.25, -0.2), (0.18, -0.4), (-0.18, -0.4)], .mustard); c.p([(-0.11, -0.6), (0.11, -0.6), (0.05, -0.76), (-0.05, -0.76)], .mustard)
            c.e(0, 0, 0.33, 0.07, .cream); c.e(0, -0.92, 0.12, 0.12, .cream)
        case 2:
            let sway = sin(T * 1.7) * 0.05
            d.p([(-0.5, -2.56), (0.5, -2.56), (0.72, -2.92 + sway), (0.86, -2.78 + sway), (0.3, -3.16), (-0.2, -3.02)], .plum)
            for (x, y) in [(-0.2, -2.74), (0.14, -2.86), (0.42, -2.74)] { d.e(x, y, 0.045, 0.045, .white) }
            d.r(-0.56, -2.64, 1.12, 0.2, 0.1, .white); d.e(0.86, -2.72 + sway, 0.14, 0.14, .white)
        case 3:
            d.dome(0, -2.46, 0.64, 0.5, .coral); for x in [-0.36, 0.0, 0.36] { d.r(x - 0.05, -2.9, 0.1, 0.36, 0.04, N1.c(0xc94a38)) }
            d.r(-0.68, -2.6, 1.36, 0.22, 0.11, .cream); d.e(0, -3.0, 0.16, 0.16, .cream)
        default:
            d.p([(-0.42, -2.56), (-0.5, -3.02), (-0.22, -2.82), (0, -3.1), (0.22, -2.82), (0.5, -3.02), (0.42, -2.56)], .mustard)
            d.r(-0.44, -2.68, 0.88, 0.15, 0.05, N1.c(0xe0b528)); for (x, c) in [(-0.26, Color.coral), (0.0, .sky), (0.26, .sage)] { d.e(x, -2.605, 0.055, 0.055, c) }
            for x in [-0.5, 0.0, 0.5] { d.e(x, x == 0 ? -3.1 : -3.02, 0.06, 0.06, .coral) }
        }
    }
    private static func acc(_ d: Pen, _ i: Int, _ T: Double, hand h: (x: Double, y: Double), lift: Double = 0) {
        switch i {
        case 0:
            let cx = h.x - 0.75, cy = h.y - 1.2
            d.l([(h.x, h.y + 0.08), (cx, cy)], .walnut, 0.07); d.l([(h.x, h.y + 0.08), (h.x + 0.12, h.y + 0.2), (h.x + 0.22, h.y + 0.1)], .walnut, 0.07)
            d.dome(cx, cy, 1.15, 0.62, .coral)
            for (x, w) in [(-0.58, 0.3), (0.58, 0.3)] { d.dome(cx + x, cy, w, 0.5, N1.c(0xf28a72)) }
            for j in 0..<4 { d.e(cx - 0.86 + Double(j) * 0.575, cy, 0.29, 0.07, N1.c(0xc94a38)) }
            d.e(cx, cy - 0.64, 0.05, 0.08, .walnut)
        case 1:
            let sway = sin(T * 1.4) * 0.08, bx = h.x + 0.15 + sway, by = h.y - 1.25
            d.l([(h.x, h.y), (h.x + 0.1 + sway * 0.4, h.y - 0.6), (bx, by)], .white, 0.03)
            d.p([(bx - 0.07, by + 0.08), (bx + 0.07, by + 0.08), (bx, by - 0.04)], N1.c(0x3d8cc4)); d.e(bx, by - 0.42, 0.4, 0.48, .sky); d.e(bx - 0.14, by - 0.6, 0.09, 0.14, .white.opacity(0.5), 0.4)
        case 2:
            let sw = sin(T * 1.5) * 0.03
            d.r(0.14 + sw, -1.66, 0.26, 0.66, 0.08, .mustard); for y in [-1.34, -1.18] { d.r(0.14 + sw, y, 0.26, 0.07, 0, .sage) }
            d.r(-0.48, -1.78, 0.96, 0.24, 0.12, .mustard); for x in [-0.3, -0.06, 0.18] { d.r(x, -1.78, 0.09, 0.24, 0, .sage) }
        case 3:
            let f = sin(T * 3) * 0.05 + lift * 0.5
            d.p([(-0.45, -1.7), (0.45, -1.7), (1.0 + f, -0.42 - lift * 0.5), (0.5, -0.3 + f), (0, -0.4), (-0.5, -0.3 - f), (-1.0 - f, -0.42 - lift * 0.5)], .coral)
            d.p([(-0.2, -1.6), (0.2, -1.6), (0.3, -0.42), (0, -0.4), (-0.3, -0.42)], N1.c(0xc94a38)); d.e(0, -1.66, 0.1, 0.1, .mustard)
        default:
            for s in [-1.0, 1.0] { d.r(s * 0.285 - 0.19, -2.3, 0.38, 0.28, 0.11, .ink); d.l([(s * 0.285 - 0.1, -2.24), (s * 0.285 + 0.02, -2.24)], .white.opacity(0.55), 0.035) }
            d.r(-0.12, -2.22, 0.24, 0.06, 0.03, .ink)
        }
    }

    // MARK: 손
    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        let f = feet, k = k
        switch phase {
        case .began:
            look = CGPoint(x: clamp((p.x - f.x) / (k * 2), -1, 1), y: clamp((p.y - f.y + k * 2) / (k * 2), -1, 1))
            for i in 0..<2 where hypot(p.x - button(i).x, p.y - button(i).y) < 44 {
                press[i] = 0; Haptic.buzz(8)
                if i == 0 { prevScene = scene; scene = (scene + 1) % 4; fade = 0; fx = 0.3; S.thock(); N1.tune([(scene + 2, 0), (scene + 4, 0.1)], kind: 1, v: 0.3); squash.kick(0.8) }
                else if camT > 1.6 { camT = 0; S.tick(2) }
                return
            }
            if panel.contains(p) {
                if p.y < panel.minY + tabH {
                    let i = clamp(Int((p.x - panel.minX) / (panel.width / 5)), 0, 4)
                    if i != tab { tab = i; tabAge = 0 }
                    S.wood(PENTA[i + 2], 0.5); S.click(false); Haptic.buzz(6); return
                }
                var best = -1, bd = cell * 0.75
                for i in 0..<5 { let c = cellAt(i), q = hypot(p.x - c.x, p.y - c.y); if q < bd { bd = q; best = i } }
                let busy = best >= 0 && (worn[tab] == best || drags.values.contains { $0.slot == tab && $0.item == best } || flies.contains { $0.slot == tab && $0.item == best })
                if best >= 0, !busy { drags[id] = Drag(slot: tab, item: best, p: p, start: p, fromDoll: false); S.pop(); Haptic.buzz(6) }
                else { S.wood(PENTA[1], 0.3); Haptic.buzz(3) }
                return
            }
            if nearDoll(p), let s = slotAt((p.x - f.x) / k, (p.y - f.y) / k) {     // 입은 옷을 집는다
                drags[id] = Drag(slot: s, item: worn[s], p: p, start: p, fromDoll: true, near: true)
                worn[s] = -1; S.click(false); S.squish(0.4); Haptic.buzz(7); squash.kick(-0.9)
            } else if nearDoll(p) {
                giggle = 0; S.boing(PENTA[5], 0.4); S.tick(3); Haptic.buzz(5); sparks.hearts(p.x, p.y - 20, n: 1)
            } else { N1.poke(&sparks, p) }
        case .moved:
            guard var d = drags[id] else { return }
            d.vx = d.vx * 0.7 + (p.x - d.p.x) * 60 * 0.3; d.p = p
            if hypot(p.x - d.start.x, p.y - d.start.y) > 14 { d.moved = true }
            let n = nearDoll(CGPoint(x: p.x, y: p.y - cell * 0.45)) || nearDoll(p)
            if n != d.near, d.moved { d.near = n; if n { S.tick(3); Haptic.buzz(5) } }
            drags[id] = d
            look = CGPoint(x: clamp((p.x - f.x) / (k * 2), -1, 1), y: clamp((p.y - f.y + k * 2) / (k * 2), -1, 1))
        case .ended:
            guard let d = drags.removeValue(forKey: id) else { return }
            let from = held(d), on = d.fromDoll ? (d.near && d.moved) : (d.near || !d.moved)
            if on {
                if worn[d.slot] >= 0 { sendHome(d.slot, worn[d.slot], from: anchor(d.slot, worn[d.slot])); worn[d.slot] = -1 }
                flies.removeAll { $0.slot == d.slot && $0.wear }
                flies.append(Fly(slot: d.slot, item: d.item, a: from, b: anchor(d.slot, d.item), s0: d.near ? Self.box(d.slot, d.item).ext * k : cell * 1.2, s1: Self.box(d.slot, d.item).ext * k, t: d.near ? 0.55 : 0, wear: true))
            } else {
                sendHome(d.slot, d.item, from: from); S.pop()
                if d.fromDoll { sparks.add(0, from.x, from.y, vy: -80, life: 0.5, c: .white) }
            }
        }
    }
    private func sendHome(_ slot: Int, _ item: Int, from: CGPoint) {
        let to = slot == tab ? cellAt(item) : tabAt(slot)
        flies.append(Fly(slot: slot, item: item, a: from, b: to, s0: cell * 1.1, s1: slot == tab ? cell * 0.84 : cell * 0.3, wear: false))
    }
    /// 인형의 어디를 눌렀나 → 거기 입은 옷의 갈래(없으면 nil)
    private func slotAt(_ x: Double, _ y: Double) -> Int? {
        let a = worn[4]
        if (a == 0 || a == 1), x > 0.62, y < -1.6 { return 4 }
        if a == 0, y < -3.1 { return 4 }
        if a == 4, abs(x) < 0.6, y > -2.4, y < -1.95 { return 4 }
        if worn[0] >= 0, y < -2.35, abs(x) < 1.0 { return 0 }
        if a == 2, y > -1.85, y < -1.4, abs(x) < 0.6 { return 4 }
        if worn[3] >= 0, y > -0.42 { return 3 }
        if worn[2] >= 0, y > -0.9, y < -0.1 { return 2 }
        if worn[1] >= 0, y > -1.8, y < -0.45 { return 1 }
        if a == 3, y > -1.8, y < -0.2 { return 4 }
        return nil
    }
}

extension Play {
    static let dressup = Play(id: "dressup", name: "인형 옷 입히기", hint: "옷을 끌어다 곰 인형에게 입혀요.", make: { DressupPlay() }) { g, t in
        let d = g.pen(46, 86, k: 20), c = N1.pal(0), n = Int(t / 1.6) % 3, pop = min(1, t.truncatingRemainder(dividingBy: 1.6) * 5)
        for s in [-1.0, 1.0] { let a = d.turned(s * 0.6, -1.45, -s * (0.5 + (s > 0 ? abs(sin(t * 2)) * 1.6 : 0))); a.e(0, 0.36, 0.2, 0.46, c.main) }
        for s in [-1.0, 1.0] { d.e(s * 0.34, -0.1, 0.3, 0.16, .coral) }
        d.e(0, -1.05, 0.7, 0.72, c.main)
        d.p([(-0.42, -0.84), (0.42, -0.84), (0.95, -0.42), (-0.95, -0.42)], Color(hex: 0xf48fb1)); d.r(-0.46, -0.9, 0.92, 0.14, 0.07, .coral)
        N1.head(Pen(g: d.g, k: 21).turned(0, -2.0, 0), kind: 0, t: t)
        let h = d.turned(0, (1 - pop) * -0.5, 0)                         // 모자가 바뀌어 내려앉는다
        switch n {
        case 0: h.p([(-0.32, -2.5), (0.32, -2.5), (0, -3.4)], .coral); h.e(0, -3.42, 0.12, 0.12, .cream); h.p([(-0.24, -2.72), (0.24, -2.72), (0.17, -2.92), (-0.17, -2.92)], .mustard)
        case 1: h.dome(0, -2.4, 0.64, 0.46, .mustard); h.e(0, -2.4, 0.92, 0.15, Color(hex: 0xe0b528))
        default: h.p([(-0.42, -2.5), (-0.5, -2.96), (-0.22, -2.76), (0, -3.04), (0.22, -2.76), (0.5, -2.96), (0.42, -2.5)], .mustard); h.e(0, -2.6, 0.06, 0.06, .coral)
        }
        let r = g.pen(84, 60, k: 9)                                       // 옷걸이에 걸린 윗옷
        r.l([(-1, -1.2), (0, -1.8), (1, -1.2)], .walnut, 0.16); r.l([(0, -1.8), (0, -2.2)], .walnut, 0.16)
        r.p([(-1.1, -1.2), (1.1, -1.2), (1.5, -0.4), (0.9, -0.2), (0.9, 1.0 + sin(t * 2) * 0.06), (-0.9, 1.0), (-0.9, -0.2), (-1.5, -0.4)], .sky); r.star(0, 0.1, 0.45, .mustard)
    }
}
