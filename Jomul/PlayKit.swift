import SwiftUI
import AVFoundation

// 놀이(Play)들이 함께 쓰는 도구. 놀이 하나는 ToyModel 하나이고, 아래 도구로 배경·조각·환호·말소리를 같은 결로 맞춘다.

/// 이름이나 숫자를 소리 내어 말해 준다(기기 언어에 따라 한국어/영어). 소리 끔이면 말하지 않는다.
enum Say {
    private static let synth = AVSpeechSynthesizer()
    static var korean: Bool { (Locale.preferredLanguages.first ?? "ko").hasPrefix("ko") }
    static func it(ko: String, en: String) {
        guard !S.muted else { return }
        let u = AVSpeechUtterance(string: korean ? ko : en)
        u.voice = AVSpeechSynthesisVoice(language: korean ? "ko-KR" : "en-US")
        u.rate = 0.42; u.pitchMultiplier = 1.25; u.volume = 0.9
        synth.stopSpeaking(at: .immediate)
        synth.speak(u)
    }
}

/// 프레임 사이 시간. var clock = Clock(); let dt = clock.step(date); 지난 시간은 clock.T
struct Clock {
    private(set) var T = 0.0
    private var last = 0.0
    mutating func step(_ date: Date) -> Double {
        let now = date.timeIntervalSinceReferenceDate, dt = last == 0 ? 0 : min(0.04, now - last)
        last = now; T += dt
        return dt
    }
}

/// 흩어지는 조각들: 0 별, 1 하트(떠오름), 2 거품(떠오름), 3 물방울, 4 색종이, 5 음표(떠오름), 6 김·연기(떠오름)
struct Sparks {
    struct Bit { var kind: Int; var x: Double, y: Double, vx: Double, vy: Double; var t = 0.0; var life: Double; var c: Color; var size = 1.0 }
    var bits: [Bit] = []

    mutating func add(_ kind: Int, _ x: Double, _ y: Double, vx: Double = 0, vy: Double = 0, life: Double = 1.1, c: Color = .mustard, size: Double = 1) {
        bits.append(Bit(kind: kind, x: x, y: y, vx: vx, vy: vy, life: life, c: c, size: size))
        if bits.count > 220 { bits.removeFirst(bits.count - 220) }
    }
    /// 사방으로 터진다
    mutating func burst(_ x: Double, _ y: Double, n: Int = 14, kind: Int = 0, speed: Double = 240, colors: [Color] = [.mustard, .coral, .sky, .sage]) {
        for j in 0..<n { let a = Double(j) / Double(n) * TAU + Double.random(in: -0.2...0.2); add(kind, x, y, vx: cos(a) * speed, vy: sin(a) * speed - speed * 0.4, life: 1.2, c: colors[j % colors.count]) }
    }
    mutating func hearts(_ x: Double, _ y: Double, n: Int = 3) {
        for j in 0..<n { add(1, x + (Double(j) - Double(n - 1) / 2) * 20, y, vx: (Double(j) - Double(n - 1) / 2) * 14, vy: -50 - Double(j) * 8, life: 1.4, c: .coral) }
    }
    mutating func tick(_ dt: Double) {
        for i in bits.indices {
            bits[i].t += dt
            switch bits[i].kind { case 0, 3, 4: bits[i].vy += 520 * dt; case 2, 6: bits[i].vx += sin(bits[i].t * 5 + Double(i)) * 40 * dt; default: break }
            bits[i].x += bits[i].vx * dt; bits[i].y += bits[i].vy * dt
        }
        bits.removeAll { $0.t > $0.life }
    }
    func draw(_ ctx: GraphicsContext) {
        for b in bits {
            let o = clamp(1 - b.t / b.life, 0, 1), s = b.size
            var g = ctx; g.translateBy(x: b.x, y: b.y)
            switch b.kind {
            case 1:
                let k = (8 + min(1, b.t * 5) * 4) * s
                g.fill(Pen(g: g, k: k).path([(-1, 0.2), (1, 0.2), (0, 1.3)]), with: .color(b.c.opacity(o)))
                for sg in [-1.0, 1.0] { g.fill(ellipsePath(sg * k * 0.5, 0, k * 0.56, k * 0.56), with: .color(b.c.opacity(o))) }
            case 2: g.stroke(ellipsePath(0, 0, 6 * s, 6 * s), with: .color(.white.opacity(0.9 * o)), lineWidth: 1.5)
            case 3: g.fill(ellipsePath(0, 0, 4 * s, 5 * s), with: .color(b.c.opacity(o)))
            case 4: g.rotate(by: .radians(b.t * 7)); g.fill(Path(roundedRect: CGRect(x: -5 * s, y: -3 * s, width: 10 * s, height: 6 * s), cornerRadius: 1.5), with: .color(b.c.opacity(o)))
            case 5:
                g.fill(ellipsePath(0, 0, 5 * s, 4 * s, -0.4), with: .color(Color.ink.opacity(o)))
                g.fill(Path(CGRect(x: 3.5 * s, y: -15 * s, width: 2 * s, height: 15 * s)), with: .color(Color.ink.opacity(o)))
            case 6: g.fill(ellipsePath(0, 0, (7 + b.t * 10) * s, (7 + b.t * 10) * s), with: .color(.white.opacity(0.5 * o)))
            default: Pen(g: g, k: 11 * s).star(0, 0, 1, b.c.opacity(o), b.t * 4)
            }
        }
    }
}

/// 잘했을 때: 올라가는 소리 + 떨림 + 별. 한 판을 마칠 때 한 번 부른다.
enum Cheer {
    static func win(_ sparks: inout Sparks, _ x: Double, _ y: Double, xp: Double = 8) {
        for (i, n) in [0, 2, 4, 7, 9].enumerated() { DispatchQueue.main.asyncAfter(deadline: .now() + Double(i) * 0.1) { S.glass(PENTA[n], 0.6) } }
        sparks.burst(x, y, n: 18, kind: 0); sparks.burst(x, y, n: 10, kind: 4, speed: 320)
        Haptic.buzz(12)
        World.shared.add(xp)
    }
    /// 작은 성공(한 조각 맞춤)
    static func good(_ i: Int = 0) { S.pop(); S.glass(PENTA[(i * 2 + 3) % PENTA.count], 0.5); Haptic.buzz(7) }
    /// 아직 아니야(벌은 없다): 말랑한 소리만
    static func nope() { S.boing(PENTA[1], 0.45); Haptic.buzz(3) }
}

/// 배경: 놀이 칸 밖(BLEED)까지 넉넉히 칠한다
enum Backdrops {
    /// 빈 바탕: 조용한 한 가지 색. 놀이에는 손으로 만지는 것만 남기고 그 뒤는 이것으로 칠한다.
    /// 물건이 바닥에 서거나 떨어져 닿아야 하는 놀이만 floor(바닥 색)를 준다. floorY는 바닥이 시작되는 높이(0…1).
    static func plain(_ ctx: GraphicsContext, _ W: Double, _ H: Double, _ hex: UInt32, floor: UInt32? = nil, floorY: Double = 0.72) {
        ctx.fill(Path(CGRect(x: -BLEED, y: -BLEED, width: W + BLEED * 2, height: H + BLEED * 2)), with: .color(Color(hex: hex)))
        if let floor { ctx.fill(Path(CGRect(x: -BLEED, y: H * floorY, width: W + BLEED * 2, height: H + BLEED)), with: .color(Color(hex: floor))) }
    }
    /// 방 안: 벽과 바닥
    static func room(_ ctx: GraphicsContext, _ W: Double, _ H: Double, wall: UInt32 = 0xeaf3f8, floor: UInt32 = 0xe9d3ad, floorY: Double = 0.72) {
        ctx.fill(Path(CGRect(x: -BLEED, y: -BLEED, width: W + BLEED * 2, height: H + BLEED * 2)), with: .color(Color(hex: wall)))
        ctx.fill(Path(CGRect(x: -BLEED, y: H * floorY, width: W + BLEED * 2, height: H + BLEED)), with: .color(Color(hex: floor)))
        ctx.fill(Path(CGRect(x: -BLEED, y: H * floorY, width: W + BLEED * 2, height: 5)), with: .color(.white.opacity(0.4)))
    }
    /// 바깥: 하늘, 먼 언덕, 땅. hz는 땅이 시작되는 높이(0…1)
    static func outdoor(_ ctx: GraphicsContext, _ W: Double, _ H: Double, sky: (UInt32, UInt32) = (0xbfe3f2, 0xeaf5fa), ground: (UInt32, UInt32) = (0xa8dfb4, 0x8fd3a0), hz: Double = 0.62, night: Bool = false, t: Double = 0) {
        let y = H * hz, u = min(W, H)
        ctx.fill(Path(CGRect(x: -BLEED, y: -BLEED, width: W + BLEED * 2, height: H + BLEED * 2)), with: .linearGradient(
            Gradient(colors: [Color(hex: sky.0), Color(hex: sky.1)]), startPoint: CGPoint(x: 0, y: -BLEED), endPoint: CGPoint(x: 0, y: y)))
        if night { for i in 0..<40 { ctx.fill(ellipsePath((Double(i) * 0.618).truncatingRemainder(dividingBy: 1) * W, (Double(i) * 0.371).truncatingRemainder(dividingBy: 1) * y, 1.8, 1.8), with: .color(.white.opacity(0.4 + 0.5 * abs(sin(t + Double(i)))))) } }
        var hill = Path()
        hill.move(to: CGPoint(x: -BLEED, y: y)); hill.addQuadCurve(to: CGPoint(x: W + BLEED, y: y - H * 0.04), control: CGPoint(x: W * 0.4, y: y - H * 0.16))
        hill.addLine(to: CGPoint(x: W + BLEED, y: y + 8)); hill.addLine(to: CGPoint(x: -BLEED, y: y + 8)); hill.closeSubpath()
        ctx.fill(hill, with: .color(Color(hex: ground.1, opacity: 0.5)))
        var land = Path()
        land.move(to: CGPoint(x: -BLEED, y: y + 6)); land.addQuadCurve(to: CGPoint(x: W + BLEED, y: y + 6), control: CGPoint(x: W / 2, y: y - u * 0.035))
        land.addLine(to: CGPoint(x: W + BLEED, y: H + BLEED)); land.addLine(to: CGPoint(x: -BLEED, y: H + BLEED)); land.closeSubpath()
        ctx.fill(land, with: .linearGradient(Gradient(colors: [Color(hex: ground.0), Color(hex: ground.1)]), startPoint: CGPoint(x: 0, y: y), endPoint: CGPoint(x: 0, y: H)))
    }
    /// 나무 쟁반·탁자(둥근 네모)
    static func tray(_ ctx: GraphicsContext, _ r: CGRect, radius: Double = 20) {
        ctx.fill(Path(roundedRect: r.offsetBy(dx: 0, dy: 5), cornerRadius: radius), with: .color(Color(hex: 0xb58a58)))
        ctx.fill(Path(roundedRect: r, cornerRadius: radius), with: .color(.maple))
    }
    /// 발밑 그림자
    static func shadow(_ ctx: GraphicsContext, _ x: Double, _ y: Double, _ r: Double) { ctx.fill(ellipsePath(x, y, r, r * 0.2), with: .color(.black.opacity(0.13))) }
}

extension GraphicsContext {
    /// (x, y)에 발을 딛고 선 물건·동물(Things)을 그린다. flip이면 오른쪽을 본다.
    func thing(_ kind: K, _ x: Double, _ y: Double, k: Double, t: Double = 0, a: Double = 0, on: Bool = false, flip: Bool = false, sx: Double = 1, sy: Double = 1, shadow: Bool = true) {
        if shadow { Backdrops.shadow(self, x, y + k * 0.04, k * 0.8) }
        var g = self
        g.translateBy(x: x, y: y); g.scaleBy(x: (flip ? -1 : 1) * sx, y: sy)
        g.volume(CGRect(x: -k * 1.3, y: -k * 2.3, width: k * 2.6, height: k * 2.6)) { Things.draw($0, kind, k: k, a: a, on: on, t: t) }
    }
    /// (x, y)를 원점으로 하고 k를 단위로 하는 붓
    func pen(_ x: Double, _ y: Double, k: Double) -> Pen { var g = self; g.translateBy(x: x, y: y); return Pen(g: g, k: k) }
}
