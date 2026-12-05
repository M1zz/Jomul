import SwiftUI

/// 코코코 몸 놀이: 아기 방 깔개 위에 우리를 보고 선 큰 곰. 눈·귀·코·입·배·손·발을 누르면 이름을 말해 주고 그 자리가 움직인다
/// (눈 깜빡, 귀 쫑긋, 코 빵, 입 아, 배 출렁, 손 흔들, 발 쿵 — 쿵 하면 바닥 장난감도 들썩). 곰의 눈은 손가락을 따라오고, 머리를 쓰다듬으면 좋아한다.
/// 가끔 곰이 "코코코 눈!" 하고 묻고 그 자리가 은은히 빛난다. 맞게 누르면 좋아하지만, 어디를 눌러도 늘 대답한다(틀림 없음).
final class BodyPlay: ToyModel {
    /// 0 눈, 1 귀, 2 코, 3 입, 4 배, 5 손, 6 발
    private static let names: [(ko: String, en: String, ask: String)] = [
        ("눈", "eyes", "Where are the eyes?"), ("귀", "ears", "Where are the ears?"), ("코", "nose", "Where is the nose?"), ("입", "mouth", "Where is the mouth?"),
        ("배", "tummy", "Where is the tummy?"), ("손", "hand", "Where are the hands?"), ("발", "foot", "Where are the feet?")]
    /// 누르는 자리(곰 단위 k, 발밑이 원점): 부위, x, y, 반지름
    private static let spots: [(part: Int, x: Double, y: Double, r: Double)] = [
        (0, -0.27, -2.12, 0.24), (0, 0.27, -2.12, 0.24), (1, -0.5, -2.5, 0.3), (1, 0.5, -2.5, 0.3), (2, 0, -1.93, 0.19), (3, 0, -1.68, 0.21),
        (4, 0, -0.9, 0.5), (5, -0.98, -0.78, 0.36), (5, 0.98, -0.78, 0.36), (6, -0.42, -0.1, 0.34), (6, 0.42, -0.1, 0.34)]

    private var clock = Clock(), sparks = Sparks(), taps = QcTaps(), props = QcProps(), laidFor = CGSize.zero
    private var W = 0.0, H = 0.0
    private var act = [Double](repeating: 9, count: 7), side = [Double](repeating: 1, count: 7)
    private var ask = -1, askIn = 6.0, askAge = 0.0, lastAsk = -1, hop = 9.0, giggle = 9.0, glad = 9.0, pet = 0.0, petSound = 0.0, cheek = 9.0
    private var look = CGPoint.zero, lookTo = CGPoint.zero, lookHold = 0.0, gaze = 4.0, quake = 9.0
    private var fingers: [Int: CGPoint] = [:]

    private var big: Bool { Qc.big(W, H) }
    private var wide: Bool { W > H * 1.15 && !big }
    private var u: Double { Qc.unit(W, H) }
    private var k: Double { min(W * 0.34, H * (wide ? 0.29 : 0.26), 172) }
    private var feet: CGPoint { CGPoint(x: W / 2, y: H * (wide ? 0.9 : (big ? 0.8 : 0.87))) }
    private var floorY: Double { feet.y - k * (wide ? 0.42 : 0.5) }

    /// 바닥의 장난감들(넓을수록 많이)
    private func layProps() {
        props = QcProps(); laidFor = CGSize(width: W, height: H)
        let f = feet, s = clamp(u * 0.07, 24, 40)
        if wide {
            props.add(.ball, f.x - k * 1.9, f.y - 4, s); props.add(.duck, f.x + k * 1.9, f.y, s * 0.9, flip: true)
            props.add(.train, f.x - k * 3.0, f.y - k * 0.12, s * 1.1); props.add(.robot, f.x + k * 2.9, f.y - k * 0.1, s * 1.1)
        } else if big {
            props.add(.train, W * 0.14, f.y - k * 0.1, 46); props.add(.ball, W * 0.24, f.y + 70, 34); props.add(.gift, W * 0.08, f.y + 120, 38)
            props.add(.robot, W * 0.86, f.y - k * 0.12, 48); props.add(.duck, W * 0.78, f.y + 80, 36, flip: true); props.add(.rocket, W * 0.93, f.y + 110, 38)
        } else {
            props.add(.ball, W * 0.1, f.y + k * 0.1, s); props.add(.duck, W * 0.9, f.y + k * 0.12, s * 0.9, flip: true)
        }
    }

    func tick(_ date: Date, _ size: CGSize) {
        let first = W == 0
        W = Double(size.width); H = Double(size.height)
        if laidFor != size { layProps() }
        if first, Qc.demo > 0 {                                          // (확인용) 1: 귀를 묻는 중, 2: 손 흔드는 중, 3: 맞혀서 좋아하는 중
            if Qc.demo == 1 { ask = 1; askAge = -99 }
            if Qc.demo == 2 { act[5] = 0.25; side[5] = 1; glad = 0.2; askIn = 99 }
            if Qc.demo == 3 { hop = 0.2; glad = 0.1; act[4] = 0.2; askIn = 99 }
        }
        let dt = clock.step(date); sparks.tick(dt); taps.tick(dt); props.tick(dt)
        if Qc.demo < 2 { for i in 0..<7 { act[i] += dt }; hop += dt; glad += dt }
        giggle += dt; cheek += dt; quake += dt; petSound += dt; pet = max(0, pet - dt * 0.8)
        lookHold -= dt; gaze -= dt
        if fingers.isEmpty, lookHold <= 0 {                              // 볼 손가락이 없으면 가끔 두리번
            lookTo = .zero
            if gaze <= 0 { gaze = Double.random(in: 3...6); lookHold = 1.1; lookTo = CGPoint(x: Double.random(in: -1...1), y: Double.random(in: -0.4...0.5)) }
        }
        look.x += (lookTo.x - look.x) * min(1, dt * 9); look.y += (lookTo.y - look.y) * min(1, dt * 9)
        if ask < 0 {
            askIn -= dt
            if askIn <= 0 { var a = Int.random(in: 0..<7); if a == lastAsk { a = (a + 1) % 7 }; ask = a; lastAsk = a; askAge = 0; call() }   // 곰이 묻는다
        } else { askAge += dt; if askAge > 9 { askAge = 0; call() } }      // 기다리다 한 번 더 불러 준다(재촉은 아님)
    }
    private func call() {
        let n = Self.names[ask]
        Say.it(ko: "코코코 \(n.ko)!", en: n.ask); S.glass(PENTA[6], 0.4)
    }

    private func react(_ part: Int, _ s: Double, _ p: CGPoint) {
        act[part] = 0; side[part] = s
        let n = Self.names[part]
        switch part {
        case 0: S.tick(4); S.glass(PENTA[7], 0.4)
        case 1: S.boing(PENTA[6], 0.5)
        case 2: S.boing(150, 0.9); S.squish(0.6)
        case 3: S.pop(); S.drop(PENTA[3], 0.5)
        case 4: S.drum(95, 0.8); S.boing(110, 0.4)
        case 5: S.glass(PENTA[5], 0.5); S.glass(PENTA[8], 0.3)
        default:                                                         // 발: 쿵 하면 방이 살짝 울리고 장난감이 들썩
            S.thock(); S.drum(70, 0.9); quake = 0
            for i in props.list.indices { props.list[i].age = -Double(i) * 0.05 }
            for j in 0..<4 { sparks.add(6, p.x + Double(j - 2) * 14, feet.y, vx: Double(j - 2) * 50 + 25, vy: -30, life: 0.6, size: 0.6) }
        }
        Haptic.buzz(part == 6 || part == 4 ? 10 : 6)
        taps.add(p, Color(hex: 0xfff3a0))
        if part == ask {                                                 // 물은 데를 눌렀다
            ask = -1; askIn = Double.random(in: 6...9); hop = 0; glad = 0
            Cheer.win(&sparks, p.x, p.y)
            Say.it(ko: "\(n.ko)! 잘했어요!", en: "\(n.en)! Well done!")
        } else {
            Say.it(ko: n.ko, en: n.en)
            sparks.add(part == 4 ? 1 : 0, p.x, p.y - 20, vy: -110, life: 0.8, c: [Color.mustard, .coral, .sky][part % 3])
        }
    }

    /// 아기 방: 별무늬 벽, 창문, 액자, 깃발 줄, 마루와 깔개
    private func setting(_ ctx: GraphicsContext, _ T: Double) {
        let f = feet, k = k, fy = floorY
        Qc.room(ctx, W, H, floorY: fy, wall: 0xfbe6d4, floor: 0xe2c095, pattern: 3)
        let headTop = f.y - k * 2.8
        if wide {
            Qc.window(ctx, CGRect(x: W * 0.1, y: H * 0.16, width: H * 0.34, height: H * 0.36), t: T, curtain: 0x9fd3c7)
            Qc.frame(ctx, W * 0.8, H * 0.3, H * 0.3, H * 0.24, tilt: 0.03) { d in d.r(-1, -1, 2, 2, 0, Color(hex: 0xcfe6f2)); d.e(0, 1.0, 1.3, 0.6, Color(hex: 0x8fd3a0)); d.arc(0, 0.5, 0.6, .coral, 0.12); d.arc(0, 0.5, 0.46, .mustard, 0.12); d.arc(0, 0.5, 0.32, .sky, 0.12) }
            Qc.frame(ctx, W * 0.92, H * 0.56, H * 0.15, H * 0.18, tilt: -0.04, wood: 0x4fb8a0) { d in d.r(-1, -1.3, 2, 2.6, 0, Color(hex: 0xfbe7a6)); d.star(0, 0, 0.6, .coral, 0.2) }
        } else {
            let ww = min(W * 0.3, 190), wy = max(H * 0.115, headTop - ww * 1.55 - (big ? 60 : 0))
            Qc.window(ctx, CGRect(x: W * (big ? 0.2 : 0.12), y: wy, width: ww, height: ww * 1.15), t: T, curtain: 0x9fd3c7)
            let fw = min(W * 0.26, 170)
            Qc.frame(ctx, W * (big ? 0.72 : 0.74), wy + fw * 0.42, fw, fw * 0.8, tilt: 0.03) { d in d.r(-1, -1, 2, 2, 0, Color(hex: 0xcfe6f2)); d.e(0, 1.0, 1.3, 0.6, Color(hex: 0x8fd3a0)); d.arc(0, 0.5, 0.6, .coral, 0.12); d.arc(0, 0.5, 0.46, .mustard, 0.12); d.arc(0, 0.5, 0.32, .sky, 0.12) }
            if big {
                Qc.frame(ctx, W * 0.88, wy + 150, 90, 110, tilt: -0.04, wood: 0x4fb8a0) { d in d.r(-1, -1.3, 2, 2.6, 0, Color(hex: 0xfbe7a6)); d.star(0, 0, 0.6, .coral, 0.2) }
                Qc.frame(ctx, W * 0.07, wy + 120, 84, 84, tilt: 0.05, wood: 0xe8604a) { d in d.r(-1, -1, 2, 2, 0, Color(hex: 0xe6dcf5)); d.e(0, 0.1, 0.55, 0.5, .plum); d.eyes(0, 0, 0.2, 0.07); d.smile(0, 0.2, 0.12) }
                Qc.plant(ctx, W * 0.93, fy + 24, 50, t: T, pot: 0x4fa3dc)
                // 낮은 선반과 그 위의 책
                let sx = W * 0.05, sw = 190.0, sy = fy + 16
                ctx.fill(Qc.rrect(sx, sy - 120, sw, 120, 10), with: .color(Qc.tone(0xddb987, 0.86))); ctx.fill(Qc.rrect(sx, sy - 120, sw, 112, 10), with: .color(Qc.c(0xddb987)))
                ctx.fill(Qc.rrect(sx + 12, sy - 108, sw - 24, 42, 5), with: .color(Qc.c(0xf3e8d2))); ctx.fill(Qc.rrect(sx + 12, sy - 56, sw - 24, 42, 5), with: .color(Qc.c(0xf3e8d2)))
                for (i, c) in [UInt32(0xe8604a), 0x4fb8a0, 0xf5c93a, 0x4fa3dc, 0x9a7fd0].enumerated() { ctx.fill(Qc.rrect(sx + 20 + Double(i) * 17, sy - 104 + Double(i % 2) * 4, 14, 38 - Double(i % 2) * 4, 3), with: .color(Qc.c(c))) }
                for (i, c) in [UInt32(0xf28a3a), 0x6fbf6a, 0xe98fa8].enumerated() { ctx.fill(Qc.rrect(sx + 90 + Double(i) * 20, sy - 50, 16, 36, 3), with: .color(Qc.c(c))) }
            }
        }
        Qc.bunting(ctx, CGPoint(x: -20, y: H * (wide ? 0.11 : 0.1)), CGPoint(x: W + 20, y: H * (wide ? 0.11 : 0.1)), sag: wide ? 16 : (big ? 46 : 26), n: wide || big ? 18 : 9, t: T, colors: [Color(hex: 0xf2a6a0), Color(hex: 0xf9d98a), Color(hex: 0x9fd3c7), Color(hex: 0xa9cdea)])
        Qc.rug(ctx, f.x, f.y + k * 0.02, min(k * (wide ? 2.6 : 1.75), W * 0.47), k * (wide ? 0.34 : 0.42), 0x8ecfc0)
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        let T = clock.T, f = feet, k = k
        var ctx = ctx
        if quake < 0.3 { ctx.translateBy(x: 0, y: sin(quake * 60) * 3 * (1 - quake / 0.3)) }                 // 쿵 하면 방이 살짝 울린다
        setting(ctx, T)
        props.draw(ctx, t: T)
        func a(_ i: Int) -> Double { act[i] >= 0 && act[i] < 0.7 ? act[i] / 0.7 : 0 }                          // 0…1로 지나가는 반응
        func kick(_ i: Int) -> Double { sin(a(i) * .pi) }
        let happy = glad < 1.4 || pet > 0.5
        let crouch = hop < 0.12 ? sin(hop / 0.12 * .pi) * 0.06 : 0                                           // 뛰기 전 움츠림
        let jump = hop >= 0.1 && hop < 1.3 ? abs(sin((hop - 0.1) * 7)) * k * 0.16 * (1 - (hop - 0.1) / 1.2) : 0
        let gig = Qc.wobble(giggle, dur: 0.5, freq: 40) * 0.035
        Qc.contact(ctx, f.x, f.y + k * 0.03, k * (1.25 - jump / k), 0.26)
        if ask >= 0 {                                                    // 물은 자리가 은은히 빛난다
            for s in Self.spots where s.part == ask { Qc.glow(ctx, f.x + s.x * k, f.y + s.y * k - jump, k * s.r * (2.0 + sin(T * 4) * 0.25), Color(hex: 0xfff0a0), 0.95) }
        }
        var bear = QcBear()
        bear.look = look; bear.happy = happy
        bear.shut = (a(0) > 0 && (a(0) < 0.3 || (a(0) > 0.5 && a(0) < 0.8))) || Qc.blink(T, 0) || a(2) > 0.05 && a(2) < 0.5
        bear.wide = a(0) > 0.8 ? 0.4 : (ask >= 0 && askAge < 0.8 && askAge >= 0 ? 0.3 : 0)
        bear.breathe = sin(T * 1.8) * 0.012
        bear.ear = a(1) > 0 ? sin(a(1) * 24) * 0.09 * (1 - a(1)) : 0; bear.earSide = a(1) > 0 ? side[1] : 0
        bear.nose = kick(2); bear.mouth = kick(3)
        bear.tummy = a(4) > 0 ? sin(a(4) * 26) * 0.1 * (1 - a(4)) : Qc.wobble(giggle, dur: 0.5, freq: 30) * 0.04
        bear.blush = 1 + (cheek < 1.2 ? (1 - cheek / 1.2) * 1.3 : 0) + (happy ? 0.5 : 0) + pet * 0.6
        bear.tilt = (ask >= 0 ? sin(T * 1.5) * 0.05 : 0) + gig * 1.5 + look.x * 0.03 + (pet > 0.2 ? sin(T * 5) * 0.03 * pet : 0)
        let wave = a(5) > 0 ? 1.9 * min(1, a(5) * 4) * min(1, (1 - a(5)) * 4) + sin(a(5) * 22) * 0.3 : 0     // 누른 쪽 손을 흔든다
        let cheerUp = hop < 1.2 && glad < 1.4 ? 1.6 + sin(hop * 14) * 0.25 : 0                                 // 맞히면 만세
        bear.armL = max(side[5] < 0 ? wave : 0, cheerUp) + sin(T * 1.8) * 0.02
        bear.armR = max(side[5] > 0 ? wave : 0, cheerUp) - sin(T * 1.8) * 0.02
        bear.footL = side[6] < 0 ? kick(6) * 0.3 : 0; bear.footR = side[6] > 0 ? kick(6) * 0.3 : 0
        var g = ctx
        g.translateBy(x: f.x, y: f.y - jump); g.rotate(by: .radians(gig + sin(T * 1.3) * 0.006)); g.scaleBy(x: 1 + crouch, y: 1 - crouch)
        g.volume(CGRect(x: -k * 1.5, y: -k * 2.9, width: k * 3, height: k * 2.9)) { l in bear.draw(Pen(g: l, k: k)) }
        taps.draw(ctx, r: 30)
        sparks.draw(ctx)
    }

    private func lookAt(_ p: CGPoint) {
        let f = feet, k = k
        lookTo = CGPoint(x: clamp((p.x - f.x) / (k * 1.2), -1, 1), y: clamp((p.y - (f.y - k * 2.1)) / (k * 1.2), -1, 1)); lookHold = 1.2
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        let f = feet, k = k
        let x = (p.x - f.x) / k, y = (p.y - f.y) / k
        if phase == .ended { fingers[id] = nil; return }
        lookAt(p)
        if phase == .moved {                                             // 머리를 쓰다듬는다
            let was = fingers[id] ?? p; fingers[id] = p
            if abs(x) < 0.75, y > -2.75, y < -2.2 {
                pet = min(1.6, pet + hypot(p.x - was.x, p.y - was.y) / k * 0.8)
                if pet > 0.6, petSound > 0.45 { petSound = 0; S.glass(PENTA[[5, 7, 8, 9].randomElement() ?? 5], 0.35); Haptic.buzz(3); sparks.hearts(p.x, p.y - 30, n: 1) }
            }
            return
        }
        fingers[id] = p
        var best = -1, score = 1.3                                       // 반지름에 견준 거리가 가장 가까운 부위(넉넉하게)
        for (i, s) in Self.spots.enumerated() {
            let q = hypot(x - s.x, y - s.y) / max(s.r, 30 / k)
            if q < score { score = q; best = i }
        }
        if best >= 0 { let s = Self.spots[best]; react(s.part, s.x < 0 ? -1 : 1, p); return }
        if abs(abs(x) - 0.47) < 0.2, abs(y + 1.93) < 0.18 {              // 볼: 발그레
            cheek = 0; giggle = 0; S.pop(); S.glass(PENTA[8], 0.35); Haptic.buzz(5); sparks.hearts(p.x, p.y - 20, n: 1); return
        }
        if abs(x) < 0.85, y > -2.75, y < 0.1 {                            // 곰의 다른 데: 간질간질
            giggle = 0; S.boing(PENTA[5], 0.4); S.tick(3); Haptic.buzz(5); sparks.hearts(p.x, p.y - 20, n: 1); taps.add(p, Color(hex: 0xfff3a0)); return
        }
        if props.tap(p, &sparks) { return }
        taps.add(p, .white); S.tick(Int.random(in: 0...4)); sparks.add(0, p.x, p.y, vy: -90, life: 0.6, c: p.y > floorY ? .mustard : .white); Haptic.buzz(3)
    }
}

extension Play {
    static let body = Play(id: "body", name: "코코코 몸 놀이", hint: "곰의 눈, 코, 입을 눌러 봐요.", make: { BodyPlay() }) { g, t in
        let cyc = t.truncatingRemainder(dividingBy: 6), part = Int(cyc / 2)   // 귀 쫑긋 → 코 빵 → 손 흔들
        let e = (cyc - Double(part) * 2) / 0.8, a = e < 1 ? e : 0
        var bear = QcBear(); bear.shut = Qc.blink(t, 2); bear.breathe = sin(t * 1.8) * 0.012
        if part == 0 { bear.ear = sin(a * 24) * 0.1 * (1 - a) } else if part == 1 { bear.nose = sin(a * .pi) } else { bear.armR = a > 0 ? 1.8 * min(1, a * 4) * min(1, (1 - a) * 4) + sin(a * 22) * 0.3 : 0; bear.happy = a > 0 }
        bear.draw(g.pen(50, 88, k: 27))
        if a > 0 { let p: (Double, Double) = [(63.5, 20), (50, 36), (79, 62)][part]; Qc.ripple(g, p.0, p.1, age: a * 0.45, r: 9, .mustard) }
    }
}
