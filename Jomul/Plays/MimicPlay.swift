import SwiftUI

/// 따라쟁이 고릴라: 숲속 빈터에 커다란 고릴라가 앉아 있다. 얼굴이 그려진 둥근 단추(기쁨·깜짝·화남·졸림·메롱·엉뚱·슬픔→포근·뽀뽀)를
/// 누르면 고릴라가 온몸으로 따라 한다(기쁘면 가슴을 둥둥, 졸리면 기지개와 하품, 슬프면 눈물 뒤에 제 몸을 꼭 안는다…).
/// 고릴라를 직접 만져도 된다: 배는 간질간질, 코는 뿅, 머리는 쓰담쓰담, 팔은 손뼉, 발은 꼼지락. 가만히 두면 숨 쉬고 깜빡이고 머리를 긁는다.
final class MimicPlay: ToyModel {
    /// 몸짓: 손 자리(단위는 R, 원점은 엉덩이 아래 땅), 폴짝, 눌림, 기울기, 고개
    struct Pose { var lx = -1.75, ly = -0.3, rx = 1.75, ry = -0.3, hop = 0.0, sy = 1.0, lean = 0.0, tilt = 0.0, nod = 0.0, belly = 0.0, toes = 0.0, fingers = 0.0 }
    /// 표정. arc: 0 뜬 눈 1 웃는 눈 2 감은 눈 / mouth: 0 미소 1 활짝 2 오 3 이 악물기 4 하품 5 시무룩 6 쪽 7 구불구불
    struct Face {
        var eye = 1.0, cross = 0.0, brow = 0.0, lift = 0.0, down = 0.0, up = 0.0, open = 0.0, tongue = 0.0, blush = 0.35, tear = 0.0, puff = 0.0, red = 0.0, bubble = 0.0, boop = 0.0
        var arc = 0, mouth = 0
        var wink = false, out = false, wide = false
    }
    static let fur: UInt32 = 0x5d6784, skin: UInt32 = 0xedc8a8
    private static let durs: [Double] = [2.7, 2.3, 2.9, 3.7, 2.6, 2.8, 3.5, 2.5, 1.2, 1.1, 1.4, 1.1, 1.1, 1.2, 2.2]
    private static let paints: [UInt32] = [0xf5c93a, 0x4fa3dc, 0xe8604a, 0x9a7fd0, 0xf28a3a, 0x4fb8a0, 0x6f9be0, 0xef9fb8]

    private var clock = Clock(), sparks = Sparks()
    private var W = 0.0, H = 0.0
    private var expr = -1, t = 0.0, from = Pose(), blend = 9.0, idle = 0.0, idleNext = 5.0
    private var pressT = [Double](repeating: 9, count: 8), held: [Int: Int] = [:]
    private var gaze = QbGaze(), rustle = [Double](repeating: 9, count: 3)
    private let demo = Int(ProcessInfo.processInfo.environment["JOMUL_DEMO"] ?? "") ?? 0
    private var demoDone = false

    // MARK: 자리

    private var wide: Bool { W > H * 1.15 }
    private var big: Bool { Qb.big(W, H) }
    private var btnR: Double { big ? 52 : wide ? clamp(H * 0.86 / 8 - 5, 30, 40) : clamp((W - 24) / 8 - 6, 34, 44) }
    private var pitch: Double { big ? min(126, (W - 70) / 8) : wide ? H * 0.86 / 4 : (W - 24) / 4 }
    private func btn(_ i: Int) -> CGPoint {
        let r = btnR
        if big { return CGPoint(x: W / 2 + (Double(i) - 3.5) * pitch, y: H - r - max(44, H * 0.045)) }
        if wide { return CGPoint(x: i < 4 ? r + 16 : W - r - 16, y: H * 0.115 + pitch * (Double(i % 4) + 0.5)) }
        return CGPoint(x: 12 + pitch * (Double(i % 4) + 0.5), y: H - 22 - r - (i < 4 ? pitch * 0.96 : 0))
    }
    private var board: [CGRect] {
        let r = btnR
        if big { return [CGRect(x: W / 2 - pitch * 4 - 16, y: btn(0).y - r - 20, width: pitch * 8 + 32, height: r * 2 + 40)] }
        if wide { return [0, 4].map { CGRect(x: btn($0).x - r - 10, y: btn($0).y - r - 10, width: r * 2 + 20, height: pitch * 3 + r * 2 + 20) } }
        return [CGRect(x: 6, y: btn(0).y - r - 14, width: W - 12, height: btn(4).y - btn(0).y + r * 2 + 28)]
    }
    private var top: Double { H * 0.09 }
    private var stageBottom: Double { wide && !big ? H * 0.96 : board[0].minY - 8 }
    private var R: Double {
        let w = wide && !big ? W - (btnR * 2 + 40) * 2 : W
        return min(w / 5.4, (stageBottom - top) / (wide && !big ? 5.75 : 5.35), big ? 108 : 96)
    }
    private var cx: Double { W / 2 }
    private var groundY: Double { stageBottom - max(R * 0.25, (stageBottom - top - R * 4.95) * (big ? 0.34 : 0.3)) }
    private func part(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: cx + x * R, y: groundY + y * R) }

    // MARK: 몸짓과 표정(시간 t만으로 정해진다)

    static func mix(_ a: Pose, _ b: Pose, _ k: Double) -> Pose {
        func m(_ x: Double, _ y: Double) -> Double { x + (y - x) * k }
        return Pose(lx: m(a.lx, b.lx), ly: m(a.ly, b.ly), rx: m(a.rx, b.rx), ry: m(a.ry, b.ry), hop: m(a.hop, b.hop), sy: m(a.sy, b.sy), lean: m(a.lean, b.lean),
                    tilt: m(a.tilt, b.tilt), nod: m(a.nod, b.nod), belly: m(a.belly, b.belly), toes: m(a.toes, b.toes), fingers: m(a.fingers, b.fingers))
    }
    static func act(_ e: Int, _ t: Double) -> (Pose, Face) {
        var p = Pose(), f = Face()
        func ez(_ a: Double, _ b: Double) -> Double { N2.ease((t - a) / (b - a)) }
        switch e {
        case 0:                                                              // 기쁨: 가슴을 둥둥 치고 만세
            if t < 1.9 {
                let s = sin(t * 20), l = max(0, s), r = max(0, -s)
                p.lx = -0.5 - l * 0.6; p.ly = -1.78 - l * 0.3; p.rx = 0.5 + r * 0.6; p.ry = -1.78 - r * 0.3
                p.hop = abs(sin(t * 10)) * 0.07; p.sy = 1.03; p.lean = s * 0.025
            } else {
                let w = sin(t * 13) * 0.12
                p.lx = -1.75 + w; p.ly = -4.35; p.rx = 1.75 + w; p.ry = -4.35; p.hop = abs(sin((t - 1.9) * 9)) * 0.3; p.sy = 1.05; p.fingers = 1
            }
            f.arc = 1; f.mouth = 1; f.open = 0.8 + 0.2 * sin(t * 20); f.blush = 0.9
        case 1:                                                              // 깜짝: 폴짝 뛰며 두 손을 볼에
            let j = sin(min(1, t / 0.45) * .pi)
            p.hop = j * 0.55; p.sy = 1 + j * 0.08; p.nod = -0.06
            p.lx = -1.02; p.ly = -3.0 + sin(t * 30) * 0.03; p.rx = 1.02; p.ry = -3.0 - sin(t * 30) * 0.03
            f.eye = 1.5; f.mouth = 2; f.open = 1; f.brow = 0.3; f.lift = 0.12
        case 2:                                                              // 화남: 허리에 손, 쿵쿵 구르다가 피식
            if t < 1.9 {
                let st = N2.wob(t - 0.3, 0.3, 26) + N2.wob(t - 0.85, 0.3, 26) + N2.wob(t - 1.4, 0.3, 26)
                p.lx = -1.5; p.ly = -1.25; p.rx = 1.5; p.ry = -1.25; p.sy = 1.02 - abs(st) * 0.07; p.lean = sin(t * 38) * 0.012; p.nod = 0.1
                f.brow = -1; f.mouth = 3; f.red = 0.75; f.puff = 0.5 + 0.5 * abs(sin(t * 5)); f.eye = 0.85; f.blush = 0
            } else {
                p.rx = 0.98 + sin(t * 16) * 0.06; p.ry = -4.5; p.tilt = 0.1
                f.arc = 1; f.mouth = 1; f.open = 0.5; f.blush = 1
            }
        case 3:                                                              // 졸림: 기지개와 하품, 그리고 꾸벅
            if t < 1.5 {
                let a = ez(0, 0.5), y = sin(clamp(t / 1.5, 0, 1) * .pi)
                p.lx = -1.75 - a * 0.3; p.ly = -0.3 - a * 4.1; p.rx = 1.75 + a * 0.3; p.ry = -0.3 - a * 4.0; p.sy = 1 + y * 0.06; p.nod = -0.12 * y; p.tilt = -0.05; p.fingers = a
                f.arc = 2; f.mouth = 4; f.open = y; f.brow = 0.3
            } else {
                let a = ez(1.5, 2.0), br = sin((t - 1.5) * 2.4)
                p.rx = 1.75 - a * 0.37; p.ry = -0.3 - a * 2.62; p.tilt = 0.26 * a; p.nod = 0.08 * a; p.sy = 0.98 + br * 0.015; p.lean = 0.03 * a
                f.arc = 2; f.mouth = 2; f.open = 0.25 + 0.2 * br; f.bubble = max(0, br) * a; f.blush = 0.6
            }
        case 4:                                                              // 메롱: 귀 옆에서 손을 흔들고 혀를 날름
            let w = sin(t * 15)
            p.lx = -1.62; p.ly = -3.72 + w * 0.12; p.rx = 1.62; p.ry = -3.72 - w * 0.12; p.lean = sin(t * 6.5) * 0.07; p.hop = abs(sin(t * 6.5)) * 0.08; p.fingers = 1
            f.wink = true; f.mouth = 1; f.open = 0.3; f.out = true; f.tongue = sin(t * 11); f.blush = 0.5
        case 5:                                                              // 엉뚱: 눈이 몰리고 팔이 흐느적
            p.tilt = sin(t * 7) * 0.22; p.lean = sin(t * 7 + 1) * 0.07; p.hop = abs(sin(t * 7)) * 0.1; p.fingers = 1
            p.lx = -2.0; p.ly = -2.5 + sin(t * 10) * 0.9; p.rx = 2.0; p.ry = -2.5 - sin(t * 10) * 0.9
            f.cross = 1; f.eye = 1.3; f.mouth = 7; f.out = true; f.tongue = 0.9; f.blush = 0.4; f.lift = 0.06
        case 6:                                                              // 슬픔: 눈물 한 방울, 그 뒤에 제 몸을 꼭 안고 방긋
            if t < 1.6 {
                let a = ez(0, 0.4)
                p.sy = 1 - 0.06 * a; p.nod = 0.2 * a; p.tilt = 0.06 * a; p.lx = -1.4; p.ly = -0.42; p.rx = 1.4; p.ry = -0.42
                f.brow = 1; f.mouth = 5; f.eye = 0.85; f.down = 1; f.tear = clamp((t - 0.3) / 1.1, 0, 1); f.blush = 0.2
            } else {
                let a = ez(1.6, 1.95)
                p.lx = -1.4 + a * 2.15; p.ly = -0.42 - a * 1.65; p.rx = 1.4 - a * 2.15; p.ry = -0.42 - a * 1.3
                p.lean = sin((t - 1.6) * 4.2) * 0.07 * a; p.tilt = -p.lean * 1.2; p.sy = 1.02
                f.arc = 1; f.mouth = 0; f.wide = true; f.blush = 1
            }
        case 7:                                                              // 뽀뽀: 손에 쪽 하고 멀리 날려 보낸다
            if t < 0.5 { let a = ez(0, 0.3); p.rx = 1.75 - a * 1.4; p.ry = -0.3 - a * 2.42; p.nod = 0.05 * a; f.arc = 2; f.mouth = 6; f.blush = 0.8 }
            else if t < 1.5 { let a = N2.back((t - 0.5) / 0.3); p.rx = 0.35 + a * 1.7; p.ry = -2.72 - a * 0.75; p.nod = -0.06; p.lean = 0.04; p.fingers = 1; f.wink = true; f.mouth = 6; f.blush = 1 }
            else { p.rx = 2.05; p.ry = -3.45 + sin(t * 12) * 0.1; p.fingers = 1; f.arc = 1; f.mouth = 1; f.open = 0.5; f.blush = 1 }
        case 8:                                                              // 배 간질간질
            let g = max(0, 1 - t / 1.2)
            p.belly = N2.wob(t, 1.0, 26); p.lx = -0.85; p.ly = -1.15; p.rx = 0.85; p.ry = -1.15; p.hop = abs(sin(t * 14)) * 0.08 * g; p.tilt = sin(t * 14) * 0.05 * g
            f.arc = 1; f.mouth = 1; f.open = 0.6 + 0.4 * abs(sin(t * 14)); f.blush = 1
        case 9:                                                              // 코 뿅
            p.nod = -0.1 * N2.wob(t, 0.5, 18) - 0.03; f.boop = N2.wob(t, 0.5, 22)
            if t < 0.55 { f.cross = 1; f.eye = 1.35; f.mouth = 2; f.open = 0.4; f.lift = 0.08 } else { f.arc = 1; f.mouth = 1; f.open = 0.4; f.blush = 0.9 }
        case 10:                                                             // 머리 쓰담쓰담
            p.nod = 0.1 + N2.wob(t, 0.5, 18) * 0.06; p.sy = 0.98; p.tilt = sin(t * 5) * 0.06
            f.arc = 1; f.mouth = 0; f.wide = true; f.blush = 1
        case 11, 12:                                                         // 손뼉: 만진 쪽 팔을 번쩍
            let a = N2.back(t / 0.22), s = e == 11 ? -1.0 : 1.0, hx = s * (1.75 + a * 0.4), hy = -0.3 - a * 3.4 + sin(t * 14) * 0.08
            if s < 0 { p.lx = hx; p.ly = hy } else { p.rx = hx; p.ry = hy }
            p.lean = -s * 0.05 * a; p.fingers = 1; f.arc = 1; f.mouth = 1; f.open = 0.5; f.blush = 0.7
        case 13:                                                             // 발 꼼지락
            p.toes = sin(t * 26); p.hop = abs(sin(t * 12)) * 0.1; p.lx = -1.6; p.ly = -2.2 + sin(t * 12) * 0.2; p.rx = 1.6; p.ry = -2.2 - sin(t * 12) * 0.2; p.fingers = 1
            f.arc = 1; f.mouth = 1; f.open = 0.7; f.blush = 1
        case 14:                                                             // 머리 긁적
            let a = ez(0, 0.4) * (1 - ez(1.8, 2.2)), w = sin(t * 15) * 0.13
            p.rx = 1.75 - a * 0.78 + w * a; p.ry = -0.3 - a * 4.2; p.tilt = -0.06 * a
            f.up = a; if a > 0.5 { f.mouth = 2; f.open = 0.12 }
        default: break
        }
        return (p, f)
    }

    private func start(_ e: Int) {
        from = current().0; blend = 0; expr = e; t = -0.0001; idle = 0
    }
    private func current() -> (Pose, Face) {
        let a = Self.act(expr, max(0, t))
        return (blend < 0.24 ? Self.mix(from, a.0, N2.back(blend / 0.24)) : a.0, a.1)
    }

    // MARK: 흐름

    func tick(_ date: Date, _ size: CGSize) {
        W = size.width; H = size.height
        guard W > 0 else { return }
        let dt = clock.step(date); sparks.tick(dt); gaze.tick(dt); blend += dt
        for i in 0..<8 { pressT[i] += dt }
        for i in 0..<3 { rustle[i] += dt }
        if demo > 0, !demoDone, clock.T > 0.3 {                              // (확인용) 1…8 표정, 11…18 그 표정의 뒷부분, 21…27 만졌을 때·긁적, 9·10 한눈에 보는 표
            demoDone = true
            if demo <= 8 { start(demo - 1); pressT[demo - 1] = 0 } else if demo > 10, demo <= 18 { start(demo - 11) } else if demo > 20, demo < 28 { start(demo - 13) }
        }
        if expr >= 0 {
            let a = t
            let hold: Double = demo > 20 ? 0.35 : demo > 10 ? [2.2, 1.5, 2.3, 2.7, 1.7, 1.9, 2.4, 1.0][max(0, min(7, demo - 11))] : [1.0, 0.25, 0.95, 0.75, 0.9, 0.95, 1.3, 0.3][max(0, min(7, demo - 1))]
            t = demo > 0 ? min(hold, t + dt) : t + dt
            cues(expr, a, t)
            if demo == 0, t > Self.durs[expr] { from = current().0; blend = 0; expr = -1; idle = 0; idleNext = Double.random(in: 5...9) }
        } else {
            idle += dt
            if idle > idleNext, held.isEmpty, demo == 0 { start(14) }
        }
    }

    /// 몸짓에 맞춘 소리와 조각들. a는 직전 시각, b는 지금 시각.
    private func cues(_ e: Int, _ a: Double, _ b: Double) {
        func every(_ step: Double, _ from: Double, _ to: Double) -> Int? {
            let k1 = Int(floor((b - from) / step)), k0 = Int(floor((a - from) / step))
            return k1 != k0 && k1 >= 0 && b < to ? k1 : nil
        }
        func at(_ x: Double) -> Bool { a < x && b >= x }
        let R = R, head = part(0, -3.5), mouth = part(0, -2.8)
        switch e {
        case 0:
            if let k = every(0.157, 0.1, 1.9) { S.drum(k % 2 == 0 ? 98 : 123.5, 0.75); Haptic.buzz(5) }
            if at(1.9) { S.boing(PENTA[5], 0.5); S.glass(PENTA[7], 0.4); S.glass(PENTA[9], 0.3); sparks.burst(head.x, head.y - R, n: 12, speed: 220); Haptic.buzz(9) }
        case 1:
            if at(0) { S.drop(PENTA[8], 0.5); S.glass(PENTA[9], 0.5); Haptic.buzz(9); sparks.burst(head.x, head.y - R * 0.6, n: 9, speed: 240, colors: [.mustard, .white]) }
            if at(0.22) { S.boing(PENTA[7], 0.35) }
        case 2:
            if at(0) { S.boing(73.4, 0.6) }
            for x in [0.3, 0.85, 1.4] where at(x) {
                S.drum(65, 0.9); S.knock(.cork, 0.8); Haptic.buzz(10)
                for s in [-1.0, 1.0] { sparks.add(6, head.x + s * R * 1.2, head.y - R * 0.8, vx: s * 50, vy: -90, life: 0.9, size: 1.3) }
            }
            if at(1.9) { S.squish(0.5); S.glass(PENTA[4], 0.4); S.glass(PENTA[6], 0.3) }
        case 3:
            if let k = every(0.34, 0, 1.3) { S.glass(PENTA[[8, 6, 4, 2][k % 4]] * 0.5, 0.4) }
            if every(0.95, 1.9, 3.6) != nil { S.squish(0.2); S.drop(PENTA[0] * 0.5, 0.25); sparks.add(2, mouth.x + R * 0.5, mouth.y - R * 0.5, vx: 14, vy: -42, life: 1.5, size: 1.7) }
        case 4:
            if let k = every(0.3, 0, 2.5) { S.boing(PENTA[[5, 3, 5, 3, 6, 3, 5, 3][k % 8]], 0.4); Haptic.buzz(4) }
        case 5:
            if let k = every(0.33, 0, 2.7) { S.boing(PENTA[Int.random(in: 2...9)], 0.35); if k % 2 == 0 { S.pop() }; Haptic.buzz(4) }
        case 6:
            for (i, x) in [0.0, 0.45, 0.9].enumerated() where at(x) { S.drop(PENTA[[4, 2, 1][i]], 0.45) }
            for (i, x) in [1.6, 1.8, 2.0].enumerated() where at(x) { S.glass(PENTA[[2, 4, 7][i]], 0.45) }
            for x in [1.7, 2.3, 2.9] where at(x) { sparks.hearts(head.x, head.y - R * 1.3, n: 3); Haptic.buzz(5) }
        case 7:
            if at(0.5) {
                S.pop(); S.tick(4); S.bell(PENTA[8] * 2, 0.22); Haptic.buzz(7)
                sparks.add(1, mouth.x + R * 0.6, mouth.y, vx: 70, vy: -130, life: 1.7, c: .coral, size: 2.4); sparks.hearts(mouth.x + R * 1.6, mouth.y - R * 0.6, n: 3)
            }
            if at(1.5) { S.glass(PENTA[7], 0.35) }
        case 8:
            if at(0) { S.boing(PENTA[3], 0.5); S.squish(0.4) }
            if let k = every(0.16, 0.12, 0.9) { S.boing(PENTA[6 + k % 3], 0.3) }
        case 9:
            if at(0) { S.boing(PENTA[9], 0.5); S.pop() }
            if at(0.55) { S.glass(PENTA[6], 0.3) }
        case 10:
            if at(0) { S.glass(PENTA[6], 0.4); S.glass(PENTA[8], 0.3); sparks.hearts(head.x, head.y - R * 1.4, n: 3) }
        case 11, 12:
            if at(0.15) { let h = part(e == 11 ? -2.15 : 2.15, -3.7); S.pop(); S.wood(PENTA[5], 0.5); Haptic.buzz(8); sparks.burst(h.x, h.y, n: 7, speed: 130) }
        case 13:
            if at(0) { S.boing(PENTA[7], 0.4) }
            if let k = every(0.14, 0.1, 0.9) { S.tick(k % 5); S.boing(PENTA[5 + k % 4], 0.22) }
        case 14:
            if let k = every(0.11, 0.4, 1.8) { S.tick(k % 3) }
        default: break
        }
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        guard W > 0 else { return }
        let R = R, head = part(0, -3.5)
        if phase == .ended { held[id] = nil; return }
        gaze.at(p, from: head, reach: R * 3, hold: 2.2)
        guard phase == .began else { return }
        idle = 0
        if let i = (0..<8).first(where: { hypot(p.x - btn($0).x, p.y - btn($0).y) < max(btnR * 1.12, pitch * 0.5) }) {   // 표정 단추
            held[id] = i; pressT[i] = 0; start(i)
            S.click(true); S.wood(PENTA[i], 0.25); Haptic.buzz(7)
            return
        }
        let ux = (p.x - cx) / R, uy = (p.y - groundY) / R, pose = current().0
        if hypot(ux, uy + 3.2) < 0.45 { start(9); Haptic.buzz(6); return }                                   // 코
        for (s, hx, hy) in [(-1.0, pose.lx, pose.ly), (1.0, pose.rx, pose.ry)] where hypot(ux - hx, uy - hy) < 0.7 || (abs(ux - s * 1.75) < 0.55 && uy > -2.6 && uy < -0.2) {   // 손과 팔
            start(s < 0 ? 11 : 12); S.tick(2); Haptic.buzz(5); return
        }
        if hypot(ux / 1.35, (uy + 3.6) / 1.3) < 1 { start(10); Haptic.buzz(5); return }                      // 머리
        if hypot(abs(ux) - 0.98, uy + 0.34) < 0.62 { start(13); Haptic.buzz(5); return }                     // 발
        if hypot(ux / 1.5, (uy + 1.6) / 1.5) < 1 { start(8); Haptic.buzz(7); return }                        // 배
        // 숲: 잎이 바스락
        rustle[p.y < top + R ? 2 : p.x < cx ? 0 : 1] = 0
        S.crunch(0.14); S.tick(Int.random(in: 0...4)); Haptic.buzz(3)
        for j in 0..<3 { sparks.add(4, p.x, p.y, vx: Double(j - 1) * 60, vy: -110, life: 0.8, c: Qb.c([0x8cc884, 0xb7dc94, 0x6fb07a][j]), size: 0.9) }
    }

    // MARK: 고릴라

    private static func curve(_ d: Pen, _ a: (Double, Double), _ b: (Double, Double), _ c: (Double, Double), _ col: Color, _ w: Double) {
        var p = Path(); p.move(to: CGPoint(x: a.0 * d.k, y: a.1 * d.k)); p.addQuadCurve(to: CGPoint(x: b.0 * d.k, y: b.1 * d.k), control: CGPoint(x: c.0 * d.k, y: c.1 * d.k))
        d.g.stroke(p, with: .color(col), style: StrokeStyle(lineWidth: w * d.k, lineCap: .round))
    }
    private static func heart(_ d: Pen, _ x: Double, _ y: Double, _ k: Double, _ c: Color) {
        d.p([(x - k, y - 0.08 * k), (x + k, y - 0.08 * k), (x, y + k)], c); for s in [-1.0, 1.0] { d.e(x + s * 0.5 * k, y - 0.3 * k, 0.56 * k, 0.56 * k, c) }
    }

    /// 고릴라 한 마리. (x, y)는 엉덩이 아래 땅, R은 몸의 단위(키는 약 4.9R, 팔을 내린 너비는 약 4.6R).
    static func gorilla(_ ctx: GraphicsContext, _ x: Double, _ y: Double, _ R: Double, _ p: Pose, _ f: Face, look: CGPoint = .zero, blink: Bool = false) {
        Qb.shadow(ctx, x, y + R * 0.06, R * 2.2 * (1 - p.hop * 0.4), o: 0.2, flat: 0.15)
        var g = ctx
        g.translateBy(x: x, y: y - p.hop * R); g.rotate(by: .radians(p.lean)); g.scaleBy(x: 1 + (1 - p.sy) * 0.6, y: p.sy)
        g.volume(CGRect(x: -R * 2.8, y: -R * 5.2, width: R * 5.6, height: R * 5.4)) { l in
            let d = Pen(g: l, k: R), furC = Qb.c(fur), dk = Qb.dark(fur, 0.28), lt = Qb.lite(fur, 0.16), ink = Qb.c(0x43303a)
            let skinHex = f.red > 0 ? Qb.mixHex(skin, 0xee7a62, f.red * 0.6) : skin, sk = Qb.c(skin), skD = Qb.dark(skin, 0.16), face = Qb.c(skinHex)
            for s in [-1.0, 1.0] { d.e(s * 0.95, -0.62, 0.8, 0.62, dk); d.e(s * 1.05, -2.25, 0.66, 0.62, furC) }
            Qb.solid(l, ellipsePath(0, -1.6 * R, 1.5 * R, 1.5 * R), fur, shade: 0.9)
            let bx = 1 + p.belly * 0.08, by = 1 - p.belly * 0.08                                             // 말랑한 배
            d.e(0, -1.15, 1.04 * bx, 0.94 * by, lt); d.e(0, -1.05, 0.8 * bx, 0.72 * by, Qb.lite(fur, 0.27))
            curve(d, (-0.1, -0.78), (0.1, -0.78), (0, -0.68), dk, 0.06)
            for s in [-1.0, 1.0] { d.e(s * 0.47, -2.0, 0.5, 0.37, skD); d.e(s * 0.47, -2.04, 0.5, 0.37, sk) }
            for s in [-1.0, 1.0] {                                                                           // 발바닥과 발가락
                let ft = d.turned(s * 0.98, -0.34, s * 0.22)
                ft.e(0, 0.05, 0.52, 0.44, skD); ft.e(0, 0, 0.52, 0.44, sk)
                for j in 0..<4 { let a = -.pi * 5 / 6 + Double(j) * TAU / 9, w = p.toes * 0.07 * (j % 2 == 0 ? 1 : -1); ft.e(cos(a) * 0.5, sin(a) * 0.44 + w, 0.16, 0.16, sk) }
                ft.e(0, 0.1, 0.28, 0.2, Qb.lite(skin, 0.35)); for j in -1...1 { ft.e(Double(j) * 0.17, -0.2, 0.07, 0.06, Qb.lite(skin, 0.35)) }
            }
            // 머리: 목(0, −2.7)을 축으로 갸웃, 끄덕
            let h = d.turned(0, -2.7 + p.nod, p.tilt)
            for s in [-1.0, 1.0] { h.e(s * 1.2, -0.75, 0.33, 0.35, dk); h.e(s * 1.25, -0.75, 0.19, 0.22, sk) }
            for j in -1...1 { h.e(Double(j) * 0.2, -2.06 + Double(abs(j)) * 0.07, 0.13, 0.24, furC, Double(j) * 0.45) }
            h.e(0, -1.64, 0.64, 0.5, furC)
            Qb.solid(h.g, ellipsePath(0, -0.78 * R, 1.22 * R, 1.08 * R), fur, shade: 0.7)
            let jaw = (f.mouth == 1 || f.mouth == 2 || f.mouth == 4) ? f.open : 0
            for s in [-1.0, 1.0] { h.e(s * 0.42, -0.95, 0.53, 0.49, face) }
            h.e(0, -0.3 + jaw * 0.1, 0.88 + f.puff * 0.1, 0.62 + jaw * 0.13, face)
            h.e(0, -0.5, 0.56, 0.26, Qb.lite(skinHex, 0.22))
            for s in [-1.0, 1.0] { h.e(s * 0.66, -0.3, 0.2, 0.12, Qb.c(0xe9685a, 0.12 + 0.36 * f.blush)) }
            let browC = Qb.dark(fur, 0.5)
            for s in [-1.0, 1.0] {                                                                           // 눈과 눈썹
                let ex = s * 0.42, ey = -0.93
                if f.arc == 1 || (f.wink && s > 0) { curve(h, (ex - 0.21, ey + 0.07), (ex + 0.21, ey + 0.07), (ex, ey - 0.26), ink, 0.085) }
                else if f.arc == 2 || blink { curve(h, (ex - 0.2, ey - 0.02), (ex + 0.2, ey - 0.02), (ex, ey + 0.2), ink, 0.08) }
                else {
                    h.e(ex, ey, 0.2 + 0.03 * (f.eye - 1), 0.25 * f.eye, .white)
                    var px = ex + look.x * 0.08, py = ey + look.y * 0.08 + f.down * 0.09 - f.up * 0.1
                    if f.cross > 0 { px = ex - s * 0.1 * f.cross; py = ey + 0.04 }
                    h.e(px, py, 0.115, 0.13, ink); h.e(px - 0.04, py - 0.05, 0.042, 0.042, .white)
                }
                let yb = -1.31 - f.lift - max(0, f.eye - 1) * 0.1
                h.l([(s * 0.16, yb - f.brow * 0.16), (s * 0.72, yb + f.brow * 0.13 + 0.03)], browC, 0.12)
            }
            for s in [-1.0, 1.0] { h.e(s * 0.15, -0.54 + abs(f.boop) * 0.05, 0.1 * (1 + f.boop * 0.25), 0.07, Qb.c(0x7a5048)) }
            let my = -0.08
            switch f.mouth {                                                                                 // 입
            case 1:
                var m = Path(); m.move(to: CGPoint(x: -0.5 * R, y: (my - 0.1) * R)); m.addLine(to: CGPoint(x: 0.5 * R, y: (my - 0.1) * R))
                m.addQuadCurve(to: CGPoint(x: -0.5 * R, y: (my - 0.1) * R), control: CGPoint(x: 0, y: (my + 0.25 + f.open * 0.6) * R))
                h.g.fill(m, with: .color(Qb.c(0x6a2434)))
                var k = h.g; k.clip(to: m)
                k.fill(ellipsePath(0, (my + 0.22 + f.open * 0.22) * R, 0.26 * R, 0.16 * R), with: .color(Qb.c(0xf08a9a)))
                k.fill(Path(roundedRect: CGRect(x: -0.4 * R, y: (my - 0.14) * R, width: 0.8 * R, height: 0.12 * R), cornerRadius: 0.04 * R), with: .color(.white))
            case 2: h.e(0, my + 0.04 + f.open * 0.06, 0.17 + f.open * 0.05, 0.14 + f.open * 0.16, Qb.c(0x6a2434))
            case 3:
                h.r(-0.44, my - 0.16, 0.88, 0.3, 0.12, ink); h.r(-0.39, my - 0.12, 0.78, 0.22, 0.08, .white)
                for j in -2...2 { h.l([(Double(j) * 0.15, my - 0.11), (Double(j) * 0.15, my + 0.09)], ink.opacity(0.5), 0.03) }
                h.l([(-0.39, my - 0.01), (0.39, my - 0.01)], ink.opacity(0.5), 0.03)
            case 4:
                h.e(0, my + 0.08, 0.36, 0.13 + f.open * 0.34, Qb.c(0x6a2434)); h.e(0, my + 0.14 + f.open * 0.2, 0.2, 0.05 + f.open * 0.1, Qb.c(0xf08a9a))
            case 5: curve(h, (-0.32, my + 0.08), (0.32, my + 0.08), (0, my - 0.2), ink, 0.075)
            case 6: h.e(0, my, 0.13, 0.16, Qb.c(0xe0566a)); h.e(-0.03, my - 0.04, 0.05, 0.06, .white.opacity(0.5))
            case 7:
                var zig: [(Double, Double)] = []
                for j in 0...8 { let dy: Double = j % 2 == 0 ? -0.06 : 0.06; zig.append((-0.4 + Double(j) * 0.1, my + dy)) }
                h.l(zig, ink, 0.07)
            default: curve(h, (f.wide ? -0.5 : -0.4, my - 0.08), (f.wide ? 0.5 : 0.4, my - 0.08), (0, my + (f.wide ? 0.42 : 0.3)), ink, 0.075)
            }
            if f.out {                                                                                       // 혀
                let tx = f.tongue * 0.24
                h.e(tx, my + 0.24, 0.2, 0.27, Qb.c(0xd9607a)); h.e(tx, my + 0.22, 0.19, 0.26, Qb.c(0xf08a9a)); h.l([(tx, my + 0.1), (tx, my + 0.32)], Qb.c(0xd9607a), 0.035)
            }
            if f.tear > 0 { let ty = -0.72 + f.tear * 0.42; h.p([(-0.5, ty - 0.2), (-0.59, ty), (-0.41, ty)], Qb.c(0x7cc4ee)); h.e(-0.5, ty, 0.09, 0.09, Qb.c(0x7cc4ee)); h.e(-0.53, ty - 0.02, 0.03, 0.03, .white) }
            if f.bubble > 0.02 { let r = 0.08 + 0.3 * f.bubble; h.e(0.2 + r, -0.56 - r * 0.4, r, r, .white.opacity(0.4)); h.g.stroke(ellipsePath((0.2 + r) * R, (-0.56 - r * 0.4) * R, r * R, r * R), with: .color(.white.opacity(0.9)), lineWidth: max(1.5, R * 0.03)) }
            // 팔: 어깨에서 손까지 둥글게 휘고, 팔꿈치는 바깥으로
            for s in [-1.0, 1.0] {
                let hx = s < 0 ? p.lx : p.rx, hy = s < 0 ? p.ly : p.ry, sx = s * 1.15, sy = -2.3
                let dist = max(0.05, hypot(hx - sx, hy - sy)), ux = (hx - sx) / dist, uy = (hy - sy) / dist, half = min(dist, 2.26) / 2
                let bend = sqrt(max(0, 1.277 - half * half))
                var nx = -uy, ny = ux
                if nx * s < 0 { nx = -nx; ny = -ny }
                let ex = (sx + hx) / 2 + nx * bend, ey = (sy + hy) / 2 + ny * bend
                var arm = Path(); arm.move(to: CGPoint(x: sx * R, y: sy * R))
                arm.addQuadCurve(to: CGPoint(x: hx * R, y: hy * R), control: CGPoint(x: (2 * ex - (sx + hx) / 2) * R, y: (2 * ey - (sy + hy) / 2) * R))
                l.stroke(arm, with: .color(dk), style: StrokeStyle(lineWidth: R * 0.72, lineCap: .round))
                l.stroke(arm, with: .color(furC), style: StrokeStyle(lineWidth: R * 0.58, lineCap: .round))
                let hd = d.turned(hx, hy, atan2(hy - ey, hx - ex))
                if p.fingers > 0.5 { for j in 0..<4 { let a = (Double(j) - 1.5) * 0.5; hd.e(0.08 + cos(a) * 0.46, sin(a) * 0.46, 0.2, 0.12, sk, a) } }
                hd.e(0.05, 0.04, 0.43, 0.42, skD); hd.e(0.05, 0, 0.43, 0.42, sk)
                if p.fingers <= 0.5 { for j in -1...1 { hd.e(0.34, Double(j) * 0.2, 0.12, 0.1, skD) } }
            }
        }
    }

    // MARK: 숲과 단추

    private func hash(_ i: Int) -> Double { let v = sin(Double(i) * 12.9898 + 1.7) * 43758.5453; return v - floor(v) }
    /// 잎 한 장: (x, y)에서 ang 쪽으로 뻗는다
    private func leaf(_ ctx: GraphicsContext, _ x: Double, _ y: Double, _ len: Double, _ ang: Double, _ hex: UInt32, fat: Double = 0.3) {
        var g = ctx; g.translateBy(x: x, y: y); g.rotate(by: .radians(ang))
        var p = Path(); p.move(to: .zero); p.addQuadCurve(to: CGPoint(x: len, y: 0), control: CGPoint(x: len * 0.45, y: -len * fat)); p.addQuadCurve(to: .zero, control: CGPoint(x: len * 0.45, y: len * fat))
        g.fill(p, with: .color(Qb.c(hex)))
        var lo = Path(); lo.move(to: .zero); lo.addQuadCurve(to: CGPoint(x: len, y: 0), control: CGPoint(x: len * 0.45, y: len * fat)); lo.closeSubpath()
        g.fill(lo, with: .color(Qb.dark(hex, 0.1)))
        g.stroke(Path { $0.move(to: CGPoint(x: len * 0.06, y: 0)); $0.addLine(to: CGPoint(x: len * 0.9, y: 0)) }, with: .color(Qb.lite(hex, 0.28)), style: StrokeStyle(lineWidth: max(2, len * 0.025), lineCap: .round))
    }
    /// 부채처럼 펼친 잎 더미
    private func fan(_ ctx: GraphicsContext, _ x: Double, _ y: Double, _ k: Double, from a0: Double, to a1: Double, n: Int, _ hex: UInt32, _ T: Double, wob: Double = 0, seed: Double = 0) {
        for j in 0..<n {
            let q = n > 1 ? Double(j) / Double(n - 1) : 0.5, a = a0 + (a1 - a0) * q + sin(T * 0.9 + Double(j) * 1.3 + seed) * 0.035 + wob * 0.12 * (j % 2 == 0 ? 1 : -1)
            leaf(ctx, x, y, k * (0.8 + 0.25 * sin(q * .pi)), a, j % 2 == 0 ? hex : Qb.liteHex(hex, 0.12))
        }
    }
    private func vine(_ ctx: GraphicsContext, _ x: Double, _ len: Double, _ k: Double, _ T: Double, seed: Double, wob: Double) {
        let sway = sin(T * 0.8 + seed) * k * 0.25 + wob * k * 0.5, end = CGPoint(x: x + sway, y: len)
        var p = Path(); p.move(to: CGPoint(x: x, y: -BLEED)); p.addQuadCurve(to: end, control: CGPoint(x: x - sway * 0.5, y: len * 0.5))
        ctx.stroke(p, with: .color(Qb.c(0x7fb47a)), style: StrokeStyle(lineWidth: max(3, k * 0.09), lineCap: .round))
        let n = max(2, Int(len / (k * 0.75)))
        for j in 0..<n { let q = (Double(j) + 0.6) / Double(n), s = j % 2 == 0 ? 1.0 : -1.0; leaf(ctx, x + sway * q * q, len * q, k * 0.55, s > 0 ? 0.5 : .pi - 0.5, j % 3 == 0 ? 0x8cc884 : 0x74b874, fat: 0.36) }
        leaf(ctx, end.x, end.y, k * 0.6, .pi / 2, 0x8cc884, fat: 0.36)
    }
    private func butterfly(_ ctx: GraphicsContext, _ i: Int, _ T: Double) {
        let a = T * 0.4 + Double(i) * 2.2, R = R
        let x = cx + cos(a) * W * 0.36 + cos(a * 2.3) * 20, y = top + R * (0.6 + Double(i) * 0.9) + sin(a * 1.7) * R * 0.5, k = clamp(R * 0.16, 9, 14), flap = abs(sin(T * 9 + Double(i)))
        var g = ctx; g.translateBy(x: x, y: y); g.rotate(by: .radians(sin(a * 1.7) * 0.3))
        for s in [-1.0, 1.0] { var w = g; w.scaleBy(x: s * (0.25 + 0.75 * flap), y: 1)
            w.fill(ellipsePath(k * 0.75, -k * 0.35, k * 0.75, k * 0.6, 0.4), with: .color(Qb.c(i == 0 ? 0xf5c93a : 0xef9fb8))); w.fill(ellipsePath(k * 0.6, k * 0.45, k * 0.5, k * 0.4, -0.4), with: .color(Qb.c(i == 0 ? 0xf28a3a : 0x9a7fd0))) }
        g.fill(Path(roundedRect: CGRect(x: -k * 0.12, y: -k * 0.7, width: k * 0.24, height: k * 1.4), cornerRadius: k * 0.12), with: .color(.ink))
    }
    private func toucan(_ ctx: GraphicsContext, _ x: Double, _ y: Double, _ k: Double, _ T: Double, flip: Bool) {
        var g = ctx; g.translateBy(x: x, y: y); g.scaleBy(x: flip ? -1 : 1, y: 1)
        g.stroke(Path { $0.move(to: CGPoint(x: -k * 3, y: k * 0.2)); $0.addQuadCurve(to: CGPoint(x: k * 1.6, y: -k * 0.1), control: CGPoint(x: -k * 0.5, y: k * 0.5)) }, with: .color(Qb.c(0xa8825e)), style: StrokeStyle(lineWidth: k * 0.32, lineCap: .round))
        leaf(g, k * 1.5, -k * 0.1, k * 0.9, -0.5, 0x8cc884, fat: 0.36)
        g.volume(CGRect(x: -k * 1.5, y: -k * 2.6, width: k * 3.2, height: k * 3)) { l in
            let d = Pen(g: l, k: k), bob = sin(T * 1.6) * 0.04
            d.p([(-0.5, -0.5), (-1.3, 0.75), (-0.75, 0.8), (-0.1, -0.2)], Qb.c(0x39405a))
            d.e(0, -0.85, 0.72, 0.95, Qb.c(0x39405a)); d.e(0.22, -0.95, 0.46, 0.62, Qb.c(0xfffaf0))
            d.e(0.15, -1.75 + bob, 0.52, 0.5, Qb.c(0x39405a)); d.e(0.3, -1.68 + bob, 0.3, 0.3, Qb.c(0xfffaf0))
            let bk = d.turned(0.5, -1.7 + bob, 0.12)
            bk.p([(0, -0.26), (1.0, -0.2), (1.32, 0.12), (0.9, 0.3), (0, 0.24)], Qb.c(0xf5a23a)); bk.p([(0, 0.02), (1.25, 0.1), (0.9, 0.3), (0, 0.24)], Qb.c(0xe8604a)); bk.e(1.1, -0.02, 0.12, 0.1, Qb.c(0x39405a))
            d.e(0.34, -1.8 + bob, 0.1, 0.11, .ink); d.e(0.31, -1.83 + bob, 0.035, 0.035, .white)
            for s in [-0.15, 0.2] { d.l([(s, 0.0), (s, 0.22)], Qb.c(0xf5a23a), 0.1) }
        }
    }
    private func bananas(_ ctx: GraphicsContext, _ x: Double, _ y: Double, _ k: Double) {
        Qb.shadow(ctx, x, y, k * 1.1, o: 0.14)
        ctx.volume(CGRect(x: x - k * 1.2, y: y - k * 1.3, width: k * 2.4, height: k * 1.4)) { l in
            for (j, a) in [-0.5, 0.0, 0.5].enumerated() {
                var g = l; g.translateBy(x: x + Double(j - 1) * k * 0.14, y: y - k * 0.95); g.rotate(by: .radians(a))
                var p = Path(); p.move(to: CGPoint(x: -k * 0.12, y: 0)); p.addQuadCurve(to: CGPoint(x: 0, y: k * 0.95), control: CGPoint(x: -k * 0.52, y: k * 0.55)); p.addQuadCurve(to: CGPoint(x: k * 0.12, y: 0), control: CGPoint(x: k * 0.3, y: k * 0.5)); p.closeSubpath()
                g.fill(p, with: .color(Qb.c(j == 1 ? 0xf7d24a : 0xf0c232))); g.fill(ellipsePath(0, k * 0.95, k * 0.06, k * 0.05), with: .color(Qb.c(0x8a6a4a)))
            }
            l.fill(Path(roundedRect: CGRect(x: x - k * 0.14, y: y - k * 1.1, width: k * 0.28, height: k * 0.22), cornerRadius: k * 0.06), with: .color(Qb.c(0x8a6a4a)))
        }
    }
    private func bloom(_ ctx: GraphicsContext, _ x: Double, _ y: Double, _ k: Double, _ hex: UInt32, _ T: Double) {
        let sw = sin(T * 1.2 + x) * k * 0.06
        ctx.stroke(Path { $0.move(to: CGPoint(x: x, y: y)); $0.addQuadCurve(to: CGPoint(x: x + sw, y: y - k), control: CGPoint(x: x, y: y - k * 0.5)) }, with: .color(Qb.c(0x6fae6a)), style: StrokeStyle(lineWidth: max(2.5, k * 0.1), lineCap: .round))
        leaf(ctx, x, y - k * 0.2, k * 0.5, -0.5, 0x7cbc74, fat: 0.36)
        for j in 0..<5 { let a = Double(j) * TAU / 5 - .pi / 2; ctx.fill(ellipsePath(x + sw + cos(a) * k * 0.22, y - k + sin(a) * k * 0.22, k * 0.18, k * 0.18), with: .color(Qb.c(hex))) }
        ctx.fill(ellipsePath(x + sw, y - k, k * 0.13, k * 0.13), with: .color(Qb.c(0xfbe08a)))
    }

    /// 단추 속 작은 얼굴(붓의 단위는 얼굴 반지름)
    private func miniFace(_ d: Pen, _ i: Int) {
        let ink = Qb.c(0x43303a), dark = Qb.c(0x6a2434), pink = Qb.c(0xf08a9a)
        d.e(0, 0, 1, 1, Qb.c(i == 2 ? 0xffd2c2 : 0xfff4de))
        for s in [-1.0, 1.0] { d.e(s * 0.62, 0.22, 0.17, 0.11, Qb.c(0xe9685a, i == 2 ? 0.5 : 0.3)) }
        func dots(_ r: Double = 0.105, y: Double = -0.16) { for s in [-1.0, 1.0] { d.e(s * 0.36, y, r, r * 1.15, ink) } }
        func arcs(_ up: Bool, y: Double = -0.14) { for s in [-1.0, 1.0] { Self.curve(d, (s * 0.36 - 0.18, y), (s * 0.36 + 0.18, y), (s * 0.36, y + (up ? -0.26 : 0.22)), ink, 0.095) } }
        func smile(_ w: Double = 0.36, y: Double = 0.26) { Self.curve(d, (-w, y), (w, y), (0, y + w * 0.9), ink, 0.095) }
        switch i {
        case 0:
            arcs(true)
            var m = Path(); m.move(to: CGPoint(x: -0.42 * d.k, y: 0.2 * d.k)); m.addLine(to: CGPoint(x: 0.42 * d.k, y: 0.2 * d.k)); m.addQuadCurve(to: CGPoint(x: -0.42 * d.k, y: 0.2 * d.k), control: CGPoint(x: 0, y: 1.05 * d.k))
            d.g.fill(m, with: .color(dark)); var k = d.g; k.clip(to: m); k.fill(ellipsePath(0, 0.62 * d.k, 0.22 * d.k, 0.14 * d.k), with: .color(pink))
        case 1:
            for s in [-1.0, 1.0] { d.e(s * 0.36, -0.2, 0.19, 0.22, .white); d.e(s * 0.36, -0.2, 0.1, 0.11, ink); Self.curve(d, (s * 0.2, -0.56), (s * 0.54, -0.54), (s * 0.38, -0.68), ink, 0.08) }
            d.e(0, 0.44, 0.17, 0.22, dark)
        case 2:
            dots(0.1, y: -0.08); for s in [-1.0, 1.0] { d.l([(s * 0.14, -0.26), (s * 0.58, -0.46)], ink, 0.11) }
            Self.curve(d, (-0.3, 0.5), (0.3, 0.5), (0, 0.24), ink, 0.095)
        case 3:
            arcs(false); d.e(0, 0.42, 0.11, 0.13, dark)
            d.e(0.56, -0.5, 0.2, 0.2, Qb.c(0xf5c93a)); d.e(0.66, -0.56, 0.17, 0.17, Qb.c(0xfff4de))
        case 4:
            d.e(-0.36, -0.16, 0.105, 0.12, ink); d.l([(0.2, -0.28), (0.5, -0.15), (0.2, -0.03)], ink, 0.09)
            smile(0.34, y: 0.2); d.e(0.04, 0.52, 0.17, 0.2, pink); d.l([(0.04, 0.4), (0.04, 0.58)], Qb.c(0xd9607a), 0.04)
        case 5:
            for s in [-1.0, 1.0] { d.e(s * 0.34, -0.16, 0.22, 0.24, .white); d.e(s * 0.22, -0.12, 0.1, 0.11, ink) }
            var zig: [(Double, Double)] = []
            for j in 0...6 { let dy: Double = j % 2 == 0 ? -0.06 : 0.06; zig.append((-0.36 + Double(j) * 0.12, 0.36 + dy)) }
            d.l(zig, ink, 0.085); d.e(0.3, 0.5, 0.13, 0.15, pink)
        case 6:
            dots(0.1, y: -0.1); for s in [-1.0, 1.0] { d.l([(s * 0.16, -0.44), (s * 0.56, -0.3)], ink, 0.09) }
            Self.curve(d, (-0.26, 0.48), (0.26, 0.48), (0, 0.28), ink, 0.095)
            d.p([(-0.4, 0.04), (-0.5, 0.26), (-0.3, 0.26)], Qb.c(0x7cc4ee)); d.e(-0.4, 0.27, 0.1, 0.1, Qb.c(0x7cc4ee))
            Self.heart(d, 0.56, -0.58, 0.2, Qb.c(0xe8604a))
        default:
            arcs(false, y: -0.18); d.e(0, 0.34, 0.12, 0.15, Qb.c(0xe0566a))
            Self.heart(d, 0.5, 0.02, 0.2, Qb.c(0xe8604a))
        }
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        let T = clock.T, R = R, gy = groundY, hz = gy - R * 1.35, u = Qb.unit(W, H, cap: 560)
        let full = CGRect(x: -BLEED, y: -BLEED, width: W + BLEED * 2, height: H + BLEED * 2)
        // 숲속 빛, 먼 줄기와 덤불
        ctx.fill(Path(full), with: .linearGradient(Gradient(colors: [Qb.c(0xd6ecc6), Qb.c(0xf6f6d8)]), startPoint: CGPoint(x: 0, y: -BLEED * 0.3), endPoint: CGPoint(x: 0, y: hz)))
        Qb.glow(ctx, cx, gy - R * 3.2, R * 5.2, Qb.c(0xfffde8), 0.8)
        var x = -BLEED + 30.0, j = 0
        while x < W + BLEED {
            let h = hash(j), w = u * (0.05 + h * 0.07)
            ctx.fill(Path(roundedRect: CGRect(x: x, y: -BLEED, width: w, height: hz + BLEED + 6), cornerRadius: 4), with: .color(Qb.c(j % 2 == 0 ? 0xcfe3ba : 0xc6ddb2)))
            ctx.fill(ellipsePath(x + w / 2, hz - u * 0.02, u * (0.16 + h * 0.1), u * (0.1 + h * 0.06)), with: .color(Qb.c(j % 2 == 0 ? 0xbddaa8 : 0xb3d4a2)))
            x += u * (0.24 + hash(j + 50) * 0.22); j += 1
        }
        x = -BLEED; j = 0
        while x < W + BLEED { let h = hash(j + 9), rr = u * (0.1 + h * 0.08); ctx.fill(ellipsePath(x, hz + rr * 0.2, rr * 1.3, rr), with: .color(Qb.c(j % 2 == 0 ? 0xa3d09a : 0x97c890))); x += rr * 1.7; j += 1 }
        // 땅과 빈터
        ctx.fill(Path(CGRect(x: -BLEED, y: hz, width: W + BLEED * 2, height: H - hz + BLEED)), with: .linearGradient(Gradient(colors: [Qb.c(0xb9dd96), Qb.c(0x98cb80)]), startPoint: CGPoint(x: 0, y: hz), endPoint: CGPoint(x: 0, y: H)))
        ctx.fill(Path(CGRect(x: -BLEED, y: hz, width: W + BLEED * 2, height: 5)), with: .color(.white.opacity(0.25)))
        ctx.fill(ellipsePath(cx, gy + R * 0.2, R * 3.5, R * 0.95), with: .color(Qb.c(0xe3cf9c)))
        ctx.fill(ellipsePath(cx, gy + R * 0.14, R * 3.4, R * 0.88), with: .color(Qb.c(0xf1e0b2)))
        for i in 0..<(big ? 30 : 14) {
            let tx = W * hash(i * 5 + 1), ty = hz + 14 + (H - hz - 14) * hash(i * 5 + 2)
            if hypot((tx - cx) / (R * 3.6), (ty - gy - R * 0.2) / (R * 1.05)) < 1 { continue }
            for q in -1...1 { ctx.stroke(Path { $0.move(to: CGPoint(x: tx + Double(q) * 4, y: ty)); $0.addLine(to: CGPoint(x: tx + Double(q) * 9, y: ty - 11 + Double(abs(q)) * 3)) }, with: .color(Qb.c(0x7fbb74)), style: StrokeStyle(lineWidth: 3, lineCap: .round)) }
        }
        // 양옆의 큰 잎과 꽃, 위에서 드리운 잎과 덩굴
        let wl = N2.wob(rustle[0], 0.7, 15), wr = N2.wob(rustle[1], 0.7, 15), wt = N2.wob(rustle[2], 0.7, 15), fk = clamp(u * 0.36, 120, 230)
        let sideY = wide && !big ? gy - R * 0.2 : gy - R * 0.5
        let lx = wide && !big ? board[0].maxX + fk * 0.1 : -fk * 0.12, rx2 = W - lx
        fan(ctx, lx, sideY, fk, from: -2.0, to: -0.35, n: 5, 0x6fb07a, T, wob: wl)
        fan(ctx, rx2, sideY, fk, from: -.pi + 0.35, to: -.pi + 2.0, n: 5, 0x66aa78, T, wob: wr, seed: 3)
        if big || wide {
            let side = cx - R * 2.8 - (wide && !big ? board[0].maxX : 0)
            if side > R * 1.2 {
                let low = big ? 0.5 : 0.08
                bananas(ctx, cx + R * 3.25, gy + R * low, clamp(R * 0.75, 44, 70))
                bloom(ctx, cx - R * 3.3, gy + R * (low + 0.05), R * 0.62, 0xf6a6b8, T); bloom(ctx, cx - R * 3.75, gy + R * (low - 0.25), R * 0.5, 0xfffaf0, T)
            }
            if big {
                fan(ctx, W * 0.16, gy - R * 0.9, fk * 0.8, from: -2.3, to: -0.8, n: 4, 0x86c486, T, wob: wl, seed: 5); fan(ctx, W * 0.86, gy - R * 0.9, fk * 0.8, from: -2.3, to: -0.8, n: 4, 0x86c486, T, wob: wr, seed: 7)
                for (i, q) in [(0.08, 0.5), (0.2, 0.8), (0.9, 0.55), (0.78, 0.85), (0.36, 0.9), (0.62, 0.86)].enumerated() { bloom(ctx, W * q.0, gy + (board[0].minY - gy) * q.1, R * 0.55, [0xf6a6b8, 0xfffaf0, 0xfbe08a, 0xc9b8f0][i % 4], T) }
                toucan(ctx, W * 0.2, top + (gy - R * 5 - top) * 0.75 + R * 0.6, clamp(R * 0.42, 34, 46), T, flip: false)
            }
        }
        let canopy = wide && !big ? fk * 0.7 : fk * 0.85
        fan(ctx, -10, -8, canopy, from: 0.15, to: 1.35, n: 4, 0x5fa878, T, wob: wt, seed: 11)
        fan(ctx, W + 10, -8, canopy, from: .pi - 1.35, to: .pi - 0.15, n: 4, 0x5fa878, T, wob: wt, seed: 13)
        let room = gy - R * 5 - top
        let vines: [(Double, Double)] = big ? [(0.1, 0.9), (0.34, 0.5), (0.63, 0.62), (0.9, 1.0), (0.78, 0.4)] : wide ? [(0.2, 0.42), (0.8, 0.5)] : [(0.1, 1.1), (0.9, 0.85), (0.72, 0.3)]
        for (i, v) in vines.enumerated() { vine(ctx, W * v.0, top + max(R * 0.7, room * v.1 + R * (wide && !big ? 1.2 : 0.6)), clamp(u * 0.11, 40, 62), T, seed: Double(i) * 2.1, wob: wt) }
        for i in 0..<(big ? 2 : 1) { butterfly(ctx, i, T) }
        // 고릴라
        var (p, f) = current()
        if expr < 0 || expr == 14 { p.sy += sin(T * 1.8) * 0.012 }
        if demo == 9 || demo == 10 { sheet(ctx, T) }
        else if demo == 30 { var g = ctx; g.translateBy(x: cx - 150, y: gy - 300); g.scaleBy(x: 3, y: 3); g.fill(ellipsePath(50, 90, 46, 10), with: .color(Qb.c(0x8fc67c))); Play.mimic.icon(g, T) }
        else { Self.gorilla(ctx, cx, gy, R, p, f, look: gaze.p, blink: Qb.blink(T, 2)) }
        // 단추가 놓인 나무판과 얼굴 단추
        for b in board { ctx.volume(b) { l in N2.plank(l, b, rad: min(34, btnR * 0.8), Qb.beech, thick: 6, grain: 0.5) } }
        let r = btnR
        for i in 0..<8 {
            let c = btn(i), col = Self.paints[i], down = held.values.contains(i) || pressT[i] < 0.14, on = expr == i
            let dy = down ? 5.0 : 0.0, pop = 1 + N2.wob(pressT[i] - 0.14, 0.4, 20) * 0.08 + (on ? sin(T * 5) * 0.02 : 0)
            if on { N2.glow(ctx, c.x, c.y, r * 1.5, T, Qb.c(0xfffbe0)) }
            ctx.fill(ellipsePath(c.x, c.y + 8, r * 0.98, r * 0.98), with: .color(Qb.c(0x3a2640, 0.16)))
            ctx.fill(ellipsePath(c.x, c.y + 6, r, r), with: .color(Qb.dark(col, 0.3)))
            var g = ctx; g.translateBy(x: c.x, y: c.y + dy); g.scaleBy(x: pop, y: pop)
            g.fill(ellipsePath(0, 0, r, r), with: .color(Qb.c(col)))
            g.fill(ellipsePath(0, -r * 0.05, r * 0.94, r * 0.92), with: .color(Qb.lite(col, 0.18)))
            g.fill(ellipsePath(0, r * 0.03, r * 0.8, r * 0.8), with: .color(Qb.dark(col, 0.18)))
            miniFace(Pen(g: g, k: r * 0.77), i)
            g.fill(ellipsePath(-r * 0.36, -r * 0.5, r * 0.2, r * 0.1, -0.6), with: .color(.white.opacity(0.55)))
        }
        sparks.draw(ctx)
    }

    /// (확인용) 표정과 몸짓을 한 화면에 늘어놓는다
    private func sheet(_ ctx: GraphicsContext, _ T: Double) {
        let list: [(Int, Double)] = demo == 9
            ? [(0, 1.0), (0, 2.2), (1, 0.25), (2, 0.95), (2, 2.3), (3, 0.75), (3, 2.7), (4, 0.9), (5, 0.95), (6, 1.3), (6, 2.4), (7, 0.3)]
            : [(7, 1.0), (7, 1.9), (8, 0.3), (9, 0.2), (10, 0.5), (11, 0.4), (12, 0.4), (13, 0.4), (14, 1.0), (-1, 0), (5, 1.3), (4, 1.1)]
        let cols = wide ? 6 : 3, rows = list.count / cols, cw = W / Double(cols), ch = (stageBottom - top) / Double(rows), r = min(cw / 5.3, ch / 5.4)
        for (i, q) in list.enumerated() {
            let a = Self.act(q.0, q.1)
            Self.gorilla(ctx, cw * (Double(i % cols) + 0.5), top + ch * (Double(i / cols) + 1) - r * 0.3, r, a.0, a.1)
        }
    }
}

extension Play {
    static let mimic = Play(id: "mimic", name: "따라쟁이 고릴라", hint: "표정 단추를 누르면 고릴라가 온몸으로 따라 해요.", make: { MimicPlay() }) { g, t in
        // 가슴을 치고, 메롱 하고, 깜짝 놀라는 작은 고릴라
        let k = Int(t / 2.2) % 3, tt = t.truncatingRemainder(dividingBy: 2.2), a = MimicPlay.act([0, 4, 1][k], k == 0 ? tt * 0.8 : tt)
        let rest = MimicPlay.act(-1, 0), e = min(1, tt / 0.2) * min(1, (2.2 - tt) / 0.2)
        MimicPlay.gorilla(g, 50, 87, 15.5, MimicPlay.mix(rest.0, a.0, e), e > 0.5 ? a.1 : rest.1)
    }
}
