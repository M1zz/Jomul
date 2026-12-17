import SwiftUI

// 소꿉놀이(옷 입히기·아이스크림·썰기·피자·차·가게·팬케이크·생일·아기 돌보기)가 함께 쓰는 도구.
// 손님·친구 얼굴, 용수철, 방 배경(벽·창·선반·탁자), 생각 풍선, 몇 가지 소리 묶음.

/// 소꿉 마을에 놓일 놀이들(마을에 등록할 때 이 차례로 쓴다)
enum N1Plays {
    static var all: [Play] { [.dressup, .icecream, .cutting, .pizza, .tea, .market, .pancake, .birthday, .babydoll] }
}

/// 용수철: to를 향해 넘쳤다가 돌아온다
struct N1Spring {
    var x = 0.0, v = 0.0, to = 0.0
    init(_ x: Double = 0) { self.x = x; to = x }
    mutating func step(_ dt: Double, k: Double = 170, d: Double = 13) { v += ((to - x) * k - v * d) * dt; x += v * dt }
    mutating func kick(_ a: Double) { v += a }
}

/// 탁자 건너편에 앉은 친구(윗몸만 보인다). 0 곰, 1 토끼, 2 고양이, 3 돼지, 4 개구리, 5 병아리, 6 여우
struct N1Friend {
    var kind: Int
    var seed = Double.random(in: 0...10)
    var look = CGPoint.zero, lookTo = CGPoint.zero, lookHold = 0.0
    var open = 0.0, openTo = 0.0
    var chew = 0.0, joy = 0.0, sad = 0.0, wave = 0.0
    var hop = N1Spring(), lean = N1Spring()
    private var chewTick = 0.0

    init(_ kind: Int) { self.kind = kind }

    mutating func tick(_ dt: Double) {
        lookHold -= dt
        if lookHold <= 0 { lookTo = .zero }
        look.x += (lookTo.x - look.x) * min(1, dt * 8); look.y += (lookTo.y - look.y) * min(1, dt * 8)
        open += (openTo - open) * min(1, dt * 14)
        joy = max(0, joy - dt); sad = max(0, sad - dt); wave = max(0, wave - dt)
        hop.step(dt, k: 220, d: 11); lean.step(dt, k: 120, d: 9)
        if chew > 0 {
            chew -= dt; chewTick -= dt
            if chewTick <= 0 { chewTick = 0.27; S.crunch(0.22 + Double.random(in: 0...0.08)) }
        }
    }
    /// 좋아서 폴짝
    mutating func cheer(_ s: Double = 1) { joy = 1.4 * s; hop.kick(-4.2 * s); wave = 1.1 * s }
    /// 손가락(또는 물건)을 바라본다. c는 내 얼굴 자리
    mutating func watch(_ p: CGPoint, from c: CGPoint, hold: Double = 1.2) {
        let dx = p.x - c.x, dy = p.y - c.y, m = max(60, hypot(dx, dy))
        lookTo = CGPoint(x: dx / m, y: dy / m); lookHold = hold
    }
    mutating func munch(_ dur: Double = 1.4) { chew = dur; openTo = 0; chewTick = 0 }

    /// (x, y)는 탁자 선(윗몸의 아래 끝). k는 머리 크기 단위(머리 폭 ≈ 1.3k, 전체 키 ≈ 2.3k)
    func draw(_ ctx: GraphicsContext, _ x: Double, _ y: Double, k: Double, t: Double, body: Bool = true) {
        let pal = N1.pal(kind), up = hop.x * k * 0.1
        var g = ctx
        g.translateBy(x: x, y: y + up); g.rotate(by: .radians(lean.x * 0.12 + sin(t * 1.4 + seed) * 0.012))
        g.volume(CGRect(x: -k * 1.2, y: -k * 2.6, width: k * 2.4, height: k * 2.6)) { l in
            let d = Pen(g: l, k: k), br = 1 + sin(t * 1.9 + seed) * 0.014
            if body {
                if wave > 0 {                                             // 두 팔을 번쩍 흔든다
                    for s in [-1.0, 1.0] {
                        let a = d.turned(s * 0.5, -0.7, s * (2.3 + sin(t * 16 + s) * 0.28))
                        a.e(0, 0.34, 0.17, 0.4, pal.dark); a.e(0, 0.7, 0.16, 0.15, pal.main)
                    }
                }
                d.e(0, -0.32, 0.66 * br, 0.78, pal.main); d.e(0, -0.2, 0.4 * br, 0.5, pal.belly)
            }
            let hd = d.turned(look.x * 0.03, -1.42 + look.y * 0.02, look.x * 0.05)
            N1.head(hd, kind: kind, t: t + seed, look: look, open: open, joy: joy > 0, chew: chew > 0 ? t : -1, sad: sad > 0)
        }
    }
}

/// 손 안내: 아이가 잠시 멈춰 있으면 하얀 장갑이 나타나 다음 손놀림을 보여 준다. 화면에 손이 닿으면 사라진다.
struct N1Guide {
    enum Move { case tap(CGPoint), rub(CGPoint, Double), drag(CGPoint, CGPoint) }
    private var idle = 1.6, down = Set<Int>()        // 처음에는 조금 일찍 나온다

    mutating func tick(_ dt: Double) { idle = down.isEmpty ? idle + dt : 0 }
    mutating func touch(_ id: Int, _ phase: TouchPhase) {
        idle = 0
        if phase == .ended { down.remove(id) } else { down.insert(id) }
    }
    func draw(_ ctx: GraphicsContext, _ move: Move?, k: Double) {
        guard let move, idle > 3, N1.demo == 0 else { return }
        let t = idle - 3, show = min(1, t / 0.3)
        switch move {
        case .tap(let p):
            let c = t.truncatingRemainder(dividingBy: 1.3) / 1.3, press = max(0, sin(c * TAU)), ring = clamp((c - 0.25) / 0.6, 0, 1)
            if ring > 0 { ctx.stroke(ellipsePath(p.x, p.y, k * (0.3 + ring * 0.7), k * (0.3 + ring * 0.7)), with: .color(.coral.opacity((1 - ring) * show)), lineWidth: 5) }
            glove(ctx, CGPoint(x: p.x, y: p.y + (1 - press) * k * 0.35), k, show)
        case .rub(let p, let r):
            glove(ctx, CGPoint(x: p.x + sin(t * 3.4) * r, y: p.y + sin(t * 1.7) * r * 0.5), k, show)
        case .drag(let a, let b):
            let c = t.truncatingRemainder(dividingBy: 2.2) / 2.2, e = N1.ease((c - 0.15) / 0.6)
            let o = min(1, c / 0.1) * min(1, (1 - c) / 0.15)
            var line = Path(); line.move(to: a); line.addLine(to: b)
            ctx.stroke(line, with: .color(.coral.opacity(0.45 * show)), style: StrokeStyle(lineWidth: 7, lineCap: .round, dash: [1, 17]))
            glove(ctx, CGPoint(x: a.x + (b.x - a.x) * e, y: a.y + (b.y - a.y) * e), k, show * o)
        }
    }
    /// p는 검지 끝
    private func glove(_ ctx: GraphicsContext, _ p: CGPoint, _ k: Double, _ o: Double) {
        var g = ctx; g.opacity = o; g.translateBy(x: p.x, y: p.y); g.rotate(by: .radians(-0.35))
        g.addFilter(.shadow(color: .black.opacity(0.3), radius: 3, x: 0, y: 2))
        g.drawLayer { l in
            let d = Pen(g: l, k: k), line = N1.c(0xd8cfc4)
            d.turned(-0.3, 1.05, -0.6).r(-0.14, -0.5, 0.28, 0.66, 0.14, .white)
            d.r(-0.16, 0, 0.32, 1.0, 0.16, .white)
            d.r(-0.36, 0.66, 0.98, 0.74, 0.28, .white)
            for x in [0.2, 0.42] { d.r(x - 0.015, 0.74, 0.03, 0.26, 0.015, line) }
            d.r(-0.3, 1.36, 0.86, 0.26, 0.1, .coral)
        }
    }
}

enum N1 {
    static let demo = Int(ProcessInfo.processInfo.environment["JOMUL_DEMO"] ?? "") ?? 0   // (확인용) 장면 건너뛰기
    static func c(_ h: UInt32, _ o: Double = 1) -> Color { Color(hex: h, opacity: o) }
    /// 장난감의 손 크기 단위: 아이패드에서도 커지지 않게 막는다
    static func unit(_ W: Double, _ H: Double, cap: Double = 540) -> Double { min(W, H, cap) }
    static func pad(_ W: Double, _ H: Double) -> Bool { min(W, H) > 640 }
    static func ease(_ x: Double) -> Double { let v = clamp(x, 0, 1); return v * v * (3 - 2 * v) }
    /// 살짝 넘쳤다 돌아오는 0→1
    static func back(_ x: Double) -> Double { let v = clamp(x, 0, 1) - 1; return 1 + 2.7 * v * v * v + 1.7 * v * v }
    /// 뿅 나타났다 가라앉는 크기(0→1.15→1)
    static func pop(_ age: Double, _ dur: Double = 0.3) -> Double { age >= dur ? 1 : back(age / dur) }

    // MARK: 친구 얼굴
    struct Pal { let main: Color, dark: Color, belly: Color, inner: Color }
    static func pal(_ kind: Int) -> Pal {
        switch kind {
        case 1: return Pal(main: c(0xf7f0e6), dark: c(0xe2d6c4), belly: .white, inner: c(0xf3b6bd))
        case 2: return Pal(main: c(0xf2a65a), dark: c(0xd98a3e), belly: c(0xfde6c8), inner: c(0xf3b6bd))
        case 3: return Pal(main: c(0xf5b5c0), dark: c(0xe592a3), belly: c(0xfbd3da), inner: c(0xe592a3))
        case 4: return Pal(main: c(0x7fc97a), dark: c(0x5fae62), belly: c(0xd9f0b8), inner: c(0x5fae62))
        case 5: return Pal(main: c(0xf8d65e), dark: c(0xe9b93a), belly: c(0xfdeeb0), inner: c(0xf28a3a))
        case 6: return Pal(main: c(0xee8a4a), dark: c(0xcf6c32), belly: .white, inner: c(0x4a3a2e))
        default: return Pal(main: c(0xa9764a), dark: c(0x8a5c38), belly: c(0xe6c79c), inner: c(0xe6c79c))
        }
    }
    /// 머리. 붓의 원점이 얼굴 가운데, 머리 반지름 ≈ 0.64
    static func head(_ d: Pen, kind: Int, t: Double, look: CGPoint = .zero, open: Double = 0, joy: Bool = false, chew: Double = -1, sad: Bool = false, sleep: Bool = false) {
        let p = pal(kind), dark = c(0x4a3a2e)
        let ch = chew >= 0 ? sin(chew * 15) : 0
        switch kind {                                                    // 귀
        case 1: for s in [-1.0, 1.0] { let e = d.turned(s * 0.3, -0.42, s * (0.16 + sin(t * 1.3) * 0.03)); e.e(0, -0.52, 0.17, 0.56, p.main); e.e(0, -0.5, 0.08, 0.4, p.inner) }
        case 2, 6: for s in [-1.0, 1.0] { d.p([(s * 0.2, -0.46), (s * 0.56, -0.86), (s * 0.62, -0.26)], p.main); d.p([(s * 0.32, -0.46), (s * 0.52, -0.72), (s * 0.56, -0.36)], p.inner) }
        case 3: for s in [-1.0, 1.0] { d.p([(s * 0.24, -0.46), (s * 0.66, -0.74), (s * 0.6, -0.24)], p.dark) }
        case 4: for s in [-1.0, 1.0] { d.e(s * 0.32, -0.5, 0.24, 0.24, p.main) }
        case 5: d.l([(0, -0.5), (-0.1, -0.78)], p.dark, 0.09); d.l([(0.02, -0.5), (0.12, -0.74)], p.dark, 0.09)
        default: for s in [-1.0, 1.0] { d.e(s * 0.48, -0.46, 0.22, 0.22, p.main); d.e(s * 0.48, -0.46, 0.11, 0.11, p.inner) }
        }
        d.e(0, 0, 0.66 * (1 + ch * 0.025), 0.58 * (1 - ch * 0.03), p.main)
        if kind == 2 { for x in [-0.14, 0.0, 0.14] { d.l([(x, -0.52), (x * 0.9, -0.4)], p.dark, 0.06) } }
        if kind == 6 { for s in [-1.0, 1.0] { d.e(s * 0.36, 0.2, 0.3, 0.28, p.belly) } }
        let ey = kind == 4 ? -0.48 : -0.1, ex = kind == 4 ? 0.32 : 0.27
        if kind == 4 { for s in [-1.0, 1.0] { d.e(s * ex, ey, 0.17, 0.17, .white) } }
        let blink = t.truncatingRemainder(dividingBy: 3.7) < 0.13
        for s in [-1.0, 1.0] {                                           // 눈
            let x = s * ex + look.x * 0.045, y = ey + look.y * 0.035
            if joy { d.l([(x - 0.09, y + 0.03), (x, y - 0.06), (x + 0.09, y + 0.03)], .ink, 0.055) }
            else if sleep { d.l([(x - 0.09, y - 0.01), (x, y + 0.05), (x + 0.09, y - 0.01)], .ink, 0.05) }
            else if blink { d.l([(x - 0.08, y), (x + 0.08, y)], .ink, 0.05) }
            else { d.e(x, y, 0.082, 0.095, .ink); d.e(x - 0.028 + look.x * 0.01, y - 0.035, 0.03, 0.03, .white) }
            if sad { d.l([(x - s * 0.1, y - 0.2), (x + s * 0.08, y - 0.15)], .ink, 0.04) }
        }
        d.blush(0, kind == 4 ? 0.02 : 0.1, 0.44)
        let my = 0.24 + ch * 0.015                                      // 주둥이·코
        switch kind {
        case 3: d.e(0, 0.14, 0.2, 0.15, p.dark); for s in [-1.0, 1.0] { d.e(s * 0.07, 0.14, 0.03, 0.045, c(0xb86a7a)) }
        case 4: break
        case 5: d.p([(-0.13, 0.08), (0.13, 0.08), (0, 0.24 + open * 0.05)], c(0xf28a3a)); if open > 0.1 { d.p([(-0.1, 0.2), (0.1, 0.2), (0, 0.2 + open * 0.2)], c(0xd96a2a)) }
        default:
            if kind != 6 { d.e(0, 0.18, 0.27, 0.2, p.belly) }
            d.e(0, 0.09, 0.075, 0.055, dark); d.e(-0.02, 0.075, 0.022, 0.015, .white.opacity(0.6))
            if kind == 2 { for s in [-1.0, 1.0] { for a in [-0.06, 0.06] { d.l([(s * 0.34, 0.16), (s * 0.62, 0.16 + a)], .white.opacity(0.85), 0.025) } } }
        }
        guard kind != 5 else { return }
        let mouthY = kind == 3 ? 0.34 : (kind == 4 ? 0.12 : my), mw = kind == 4 ? 0.26 : 0.1
        if open > 0.08 { d.e(0, mouthY + open * 0.05, mw * 0.9 + open * 0.05, open * 0.15, dark); d.e(0, mouthY + open * 0.12, mw * 0.5, open * 0.06, .coral) }
        else if chew >= 0 { d.e(0, mouthY + 0.02, 0.07 + ch * 0.02, 0.035 - ch * 0.012, dark) }
        else if sad { d.l([(-mw * 0.8, mouthY + 0.06), (0, mouthY + 0.01), (mw * 0.8, mouthY + 0.06)], .ink, 0.045) }
        else { d.smile(0, mouthY - 0.02, joy ? mw * 1.3 : mw) }
    }
    /// 친구 목소리
    static func voice(_ kind: Int) {
        switch kind {
        case 1: S.animal(0)
        case 2, 6: S.mew()
        case 3: S.animal(3)
        case 4: S.boing(PENTA[2], 0.5); DispatchQueue.main.asyncAfter(deadline: .now() + 0.16) { S.boing(PENTA[4], 0.5) }
        case 5: S.glass(PENTA[9] * 2, 0.5); DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) { S.glass(PENTA[8] * 2, 0.4) }
        default: S.boing(98, 0.7); S.drum(80, 0.3)
        }
    }

    // MARK: 소리 묶음
    /// PENTA 번호와 박(초)으로 짧은 가락을 울린다. kind: 0 유리, 1 종, 2 뜯기, 3 나무
    static func tune(_ notes: [(Int, Double)], kind: Int = 0, v: Double = 0.5, oct: Double = 1) {
        for (n, at) in notes {
            DispatchQueue.main.asyncAfter(deadline: .now() + at) {
                let f = PENTA[clamp(n, 0, 9)] * oct
                switch kind { case 1: S.bell(f, v); case 2: S.pluck(f, v); case 3: S.wood(f, v); default: S.glass(f, v) }
            }
        }
    }
    static func kaching() { S.click(true); S.bell(2093, 0.5); DispatchQueue.main.asyncAfter(deadline: .now() + 0.09) { S.bell(2637, 0.6) }; Haptic.buzz(12) }
    static func coin() { S.knock(.iron, 0.5); S.glass(PENTA[9] * 2, 0.4); Haptic.buzz(7) }
    /// 빈 데를 눌렀을 때의 작은 대답
    static func poke(_ sparks: inout Sparks, _ p: CGPoint) {
        S.tick(Int.random(in: 0...4)); Haptic.buzz(3)
        sparks.add(0, p.x, p.y, vy: -90, life: 0.55, c: [Color.mustard, .coral, .sky, .sage].randomElement() ?? .mustard, size: 0.8)
    }

    // MARK: 방과 가구
    static func fill(_ ctx: GraphicsContext, _ r: CGRect, _ col: Color) { ctx.fill(Path(r), with: .color(col)) }
    static func rr(_ ctx: GraphicsContext, _ x: Double, _ y: Double, _ w: Double, _ h: Double, _ rad: Double, _ col: Color) {
        ctx.fill(Path(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerRadius: min(rad, w / 2, h / 2)), with: .color(col))
    }
    /// 벽과 바닥. pattern: 0 민무늬, 1 세로 줄무늬, 2 물방울, 3 타일. floorY는 바닥이 시작되는 높이(pt)
    static func room(_ ctx: GraphicsContext, _ W: Double, _ H: Double, floorY: Double, wall: UInt32, tint: UInt32, floor: UInt32, pattern: Int = 0, plank: Bool = true) {
        fill(ctx, CGRect(x: -BLEED, y: -BLEED, width: W + BLEED * 2, height: H + BLEED * 2), c(wall))
        let col = c(tint, 0.5)
        switch pattern {
        case 1: var x = -BLEED + 14.0; while x < W + BLEED { fill(ctx, CGRect(x: x, y: -BLEED, width: 30, height: floorY + BLEED), col); x += 76 }
        case 2:
            var row = 0, y = floorY - 34.0
            while y > -BLEED { var x = -BLEED + (row % 2 == 0 ? 0.0 : 42.0); while x < W + BLEED { ctx.fill(ellipsePath(x, y, 6, 6), with: .color(col)); x += 84 }; y -= 64; row += 1 }
        case 3:
            var y = floorY - 58.0
            while y > -BLEED { fill(ctx, CGRect(x: -BLEED, y: y, width: W + BLEED * 2, height: 4), col); y -= 58 }
            var x = -BLEED + 20.0; while x < W + BLEED { fill(ctx, CGRect(x: x, y: -BLEED, width: 4, height: floorY + BLEED), col); x += 58 }
        default: break
        }
        fill(ctx, CGRect(x: -BLEED, y: floorY - 12, width: W + BLEED * 2, height: 12), c(0xffffff, 0.55))          // 걸레받이
        fill(ctx, CGRect(x: -BLEED, y: floorY, width: W + BLEED * 2, height: H - floorY + BLEED), c(floor))
        fill(ctx, CGRect(x: -BLEED, y: floorY, width: W + BLEED * 2, height: 7), .black.opacity(0.07))
        if plank { var y = floorY + 46.0; while y < H + BLEED { fill(ctx, CGRect(x: -BLEED, y: y, width: W + BLEED * 2, height: 3), .black.opacity(0.05)); y += 46 } }
    }
    /// 나무토막(위가 밝고 아래가 어둡다, 결 몇 줄)
    static func wood(_ ctx: GraphicsContext, _ r: CGRect, radius: Double = 14, col: Color = .beech, edge: Double = 7, grain: Bool = true) {
        ctx.fill(Path(roundedRect: r.offsetBy(dx: 0, dy: edge), cornerRadius: radius), with: .color(.black.opacity(0.1)))
        ctx.fill(Path(roundedRect: r.offsetBy(dx: 0, dy: edge * 0.7), cornerRadius: radius), with: .color(col))
        ctx.fill(Path(roundedRect: r.offsetBy(dx: 0, dy: edge * 0.7), cornerRadius: radius), with: .color(.black.opacity(0.16)))
        ctx.fill(Path(roundedRect: r, cornerRadius: radius), with: .color(col))
        guard grain, r.height > 24 else { return }
        var g = ctx; g.clip(to: Path(roundedRect: r, cornerRadius: radius))
        let n = max(1, Int(r.height / 34))
        for i in 0..<n {
            let y = r.minY + r.height * (Double(i) + 0.6) / Double(n)
            var p = Path(); p.move(to: CGPoint(x: r.minX, y: y))
            p.addCurve(to: CGPoint(x: r.maxX, y: y + 3), control1: CGPoint(x: r.minX + r.width * 0.3, y: y - 7), control2: CGPoint(x: r.minX + r.width * 0.7, y: y + 9))
            g.stroke(p, with: .color(c(0x7a4a1e, 0.1)), lineWidth: 3)
        }
        g.fill(Path(CGRect(x: r.minX, y: r.minY, width: r.width, height: 4)), with: .color(.white.opacity(0.3)))
    }
    /// 창문. sky 두 색, mode: 0 맑음(해·구름), 1 비, 2 눈, 3 밤(달·별)
    static func window(_ ctx: GraphicsContext, _ r: CGRect, sky: (UInt32, UInt32) = (0xbfe3f2, 0xeaf5fa), mode: Int = 0, t: Double = 0) {
        let rad = min(r.width, r.height) * 0.12, w = Double(r.width), h = Double(r.height), x = Double(r.minX), y = Double(r.minY)
        ctx.fill(Path(roundedRect: r.insetBy(dx: -9, dy: -9), cornerRadius: rad + 6), with: .color(.white))
        var g = ctx; g.clip(to: Path(roundedRect: r, cornerRadius: rad))
        g.fill(Path(r), with: .linearGradient(Gradient(colors: [c(sky.0), c(sky.1)]), startPoint: CGPoint(x: 0, y: y), endPoint: CGPoint(x: 0, y: y + h)))
        switch mode {
        case 1, 2:
            for i in 0..<14 {
                let fx = (Double(i) * 0.618).truncatingRemainder(dividingBy: 1), sp = mode == 1 ? 0.9 : 0.22
                let fy = (Double(i) * 0.371 + t * sp).truncatingRemainder(dividingBy: 1)
                if mode == 1 { g.fill(Path(roundedRect: CGRect(x: x + fx * w, y: y + fy * h, width: 3, height: 12), cornerRadius: 1.5), with: .color(.white.opacity(0.7))) }
                else { g.fill(ellipsePath(x + fx * w + sin(t + Double(i)) * 5, y + fy * h, 3.5, 3.5), with: .color(.white.opacity(0.9))) }
            }
        case 3:
            g.fill(ellipsePath(x + w * 0.7, y + h * 0.3, h * 0.13, h * 0.13), with: .color(c(0xfdf3c4)))
            for i in 0..<7 { let fx = (Double(i) * 0.618 + 0.1).truncatingRemainder(dividingBy: 1), fy = (Double(i) * 0.371).truncatingRemainder(dividingBy: 0.8); g.fill(ellipsePath(x + fx * w, y + fy * h, 2.2, 2.2), with: .color(.white.opacity(0.5 + 0.4 * sin(t * 2 + Double(i))))) }
        default:
            g.fill(ellipsePath(x + w * 0.74, y + h * 0.28, h * 0.12, h * 0.12), with: .color(c(0xfbe08a)))
            let cx = x + w * (0.3 + sin(t * 0.15) * 0.12)
            for (dx, rr) in [(-0.1, 0.09), (0.0, 0.12), (0.11, 0.08)] { g.fill(ellipsePath(cx + dx * w, y + h * 0.5, rr * w, rr * w * 0.8), with: .color(.white.opacity(0.9))) }
            g.fill(ellipsePath(x + w * 0.5, y + h * 1.25, w * 0.8, h * 0.45), with: .color(c(0xa8dfb4)))
        }
        ctx.fill(Path(CGRect(x: r.midX - 3.5, y: r.minY, width: 7, height: r.height)), with: .color(.white))
        ctx.fill(Path(CGRect(x: r.minX, y: r.midY - 3.5, width: r.width, height: 7)), with: .color(.white))
        ctx.fill(Path(roundedRect: CGRect(x: r.minX - 16, y: r.maxY + 5, width: r.width + 32, height: 11), cornerRadius: 5), with: .color(.white))
        ctx.fill(Path(roundedRect: CGRect(x: r.minX - 16, y: r.maxY + 12, width: r.width + 32, height: 4), cornerRadius: 2), with: .color(.black.opacity(0.08)))
    }
    /// 세모 깃발 줄
    static func bunting(_ ctx: GraphicsContext, from a: CGPoint, to b: CGPoint, sag: Double, n: Int, t: Double, size: Double = 22) {
        let cols: [Color] = [.coral, .mustard, .sage, .sky, .plum]
        func pt(_ f: Double) -> CGPoint { CGPoint(x: a.x + (b.x - a.x) * f, y: a.y + (b.y - a.y) * f + sin(f * .pi) * sag) }
        var line = Path(); line.move(to: a)
        for i in 1...24 { line.addLine(to: pt(Double(i) / 24)) }
        ctx.stroke(line, with: .color(c(0xffffff, 0.9)), style: StrokeStyle(lineWidth: 3, lineCap: .round))
        for i in 0..<n {
            let q = pt((Double(i) + 0.5) / Double(n))
            var g = ctx; g.translateBy(x: q.x, y: q.y); g.rotate(by: .radians(sin(t * 1.6 + Double(i)) * 0.1))
            var p = Path(); p.move(to: CGPoint(x: -size * 0.5, y: 0)); p.addLine(to: CGPoint(x: size * 0.5, y: 0)); p.addLine(to: CGPoint(x: 0, y: size * 1.1)); p.closeSubpath()
            g.fill(p, with: .color(cols[i % cols.count]))
        }
    }
    /// 화분
    static func plant(_ ctx: GraphicsContext, _ x: Double, _ y: Double, k: Double, t: Double) {
        let d = ctx.pen(x, y, k: k)
        for (i, a) in [-0.7, -0.25, 0.2, 0.65].enumerated() {
            let l = d.turned(0, -0.7, a + sin(t * 1.1 + Double(i)) * 0.04)
            l.e(0, -0.6, 0.2, 0.62, c(i % 2 == 0 ? 0x5fbf7a : 0x4fa870))
        }
        d.p([(-0.42, -0.8), (0.42, -0.8), (0.32, 0), (-0.32, 0)], c(0xd98a5a)); d.r(-0.48, -0.86, 0.96, 0.18, 0.06, c(0xe59a6a))
    }
    /// 벽 선반
    static func shelf(_ ctx: GraphicsContext, _ x: Double, _ y: Double, _ w: Double) {
        rr(ctx, x, y + 6, w, 7, 3, .black.opacity(0.08)); rr(ctx, x, y, w, 10, 4, c(0xddb987)); rr(ctx, x, y, w, 3, 2, .white.opacity(0.3))
    }
    /// 액자(안에 작은 그림 하나)
    static func frame(_ ctx: GraphicsContext, _ x: Double, _ y: Double, _ s: Double, _ kind: K, t: Double) {
        rr(ctx, x - s / 2, y - s / 2, s, s, 8, c(0xddb987)); rr(ctx, x - s / 2 + 6, y - s / 2 + 6, s - 12, s - 12, 4, c(0xfffaf0))
        ctx.thing(kind, x, y + s * 0.3, k: s * 0.24, t: t, shadow: false)
    }
    /// 은은히 숨 쉬는 빛(여기야 하는 귀띔)
    static func glow(_ ctx: GraphicsContext, _ x: Double, _ y: Double, _ r: Double, t: Double, col: Color = .mustard) {
        let q = r * (1.05 + sin(t * 3.4) * 0.1)
        ctx.fill(ellipsePath(x, y, q, q), with: .radialGradient(Gradient(colors: [col.opacity(0.5), col.opacity(0)]), center: CGPoint(x: x, y: y), startRadius: q * 0.3, endRadius: q))
    }
    static func shadow(_ ctx: GraphicsContext, _ x: Double, _ y: Double, _ rx: Double, _ o: Double = 0.13) { ctx.fill(ellipsePath(x, y, rx, max(3, rx * 0.2)), with: .color(.black.opacity(o))) }
    /// 생각 풍선. (x, y)가 풍선 가운데, tail 쪽으로 작은 동그라미 둘. 안의 그림은 부르는 쪽이 그린다
    static func bubble(_ ctx: GraphicsContext, _ x: Double, _ y: Double, _ r: Double, tail: CGPoint, t: Double) {
        let dx = tail.x - x, dy = tail.y - y, m = max(1, hypot(dx, dy)), bob = sin(t * 2) * 2
        var g = ctx; g.addFilter(.shadow(color: .black.opacity(0.1), radius: 2, x: 0, y: 2))
        g.drawLayer { l in
            for (f, q) in [(1.28, 0.16), (1.62, 0.1)] { l.fill(ellipsePath(x + dx / m * r * f, y + dy / m * r * f, r * q, r * q), with: .color(.white)) }
            l.fill(Path(roundedRect: CGRect(x: x - r, y: y - r * 0.86 + bob, width: r * 2, height: r * 1.72), cornerRadius: r * 0.7), with: .color(.white))
        }
    }
    /// 동전
    static func coin(_ ctx: GraphicsContext, _ x: Double, _ y: Double, _ r: Double, squash: Double = 1) {
        ctx.fill(ellipsePath(x, y + r * 0.12, r * squash, r), with: .color(c(0xc9962a)))
        ctx.fill(ellipsePath(x, y, r * squash, r), with: .color(c(0xf5c93a)))
        ctx.fill(ellipsePath(x, y, r * 0.7 * squash, r * 0.7), with: .color(c(0xfbe08a)))
        Pen(g: ctx, k: r).star(x / r, y / r, 0.4 * min(1, squash + 0.2), c(0xf5c93a))
    }
    /// 둥근 접시
    static func plate(_ ctx: GraphicsContext, _ x: Double, _ y: Double, _ rx: Double, col: Color = .white) {
        ctx.fill(ellipsePath(x, y + rx * 0.07, rx, rx * 0.3), with: .color(.black.opacity(0.1)))
        ctx.fill(ellipsePath(x, y, rx, rx * 0.3), with: .color(col))
        ctx.fill(ellipsePath(x, y - rx * 0.02, rx * 0.7, rx * 0.19), with: .color(.black.opacity(0.05)))
    }
}
