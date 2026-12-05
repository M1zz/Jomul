import SwiftUI

/// 작은 무대(여행지)에 놓이는 물건·동물. 한 번 그려 두면 여러 무대에서 다시 쓴다.
enum K: String {
    case sandcastle, crab, shell, ball, umbrella, starfish, lighthouse, boat, bird, rock, whale, fish, octopus, sub, coral, jellyfish
    case mushroom, snail, squirrel, pine, tree, tent, fire, owl, moon, frog, duck, hive, bee, flower, butterfly, bear
    case snowman, sled, penguin, igloo, deer, star, cabin
    case bread, cake, oven, train, clock, swing, slide, kite, stall, pumpkin
    case balloon, cloud, rainbow, windmill, pinwheel, telescope
    case rocket, rover, flag, ufo, planet, alien
    case cactus, palm, dino, house, car, bus, plane, icecream, donut, robot, ghost, gift, lantern, turtle, sheep, chick
    case volcano, egg, chest, pond, comet, cave

    /// 땅에 서 있지 않고 떠 있는 것
    var floats: Bool {
        switch self {
        case .bird, .fish, .jellyfish, .sub, .bee, .butterfly, .star, .moon, .cloud, .balloon, .kite, .rainbow, .ufo, .planet, .plane, .ghost, .lantern, .comet: return true
        default: return false
        }
    }
    /// 누르면 켜지고 꺼지는 것(불, 빛)
    var toggles: Bool {
        switch self {
        case .lighthouse, .tent, .moon, .igloo, .star, .cabin, .cake, .ufo, .umbrella, .shell, .tree, .rainbow, .house, .lantern, .robot, .bus, .chest: return true
        default: return false
        }
    }
    /// 누를 때 나는 소리(0 통통, 1 종, 2 나무, 3 물, 4 뽁, 5 유리)와 흩어지는 조각(0 반짝, 1 물방울, 2 거품, 3 꽃잎, 4 눈, 5 김, 6 음표)
    var feel: (sound: Int, bit: Int) {
        switch self {
        case .whale, .fish, .duck, .frog, .boat, .cloud: return (3, 1)
        case .octopus, .sub, .coral, .jellyfish, .shell, .starfish, .crab: return (3, 2)
        case .star, .moon, .rocket, .ufo, .planet, .alien, .telescope, .lighthouse, .rainbow, .rover, .flag: return (5, 0)
        case .flower, .tree, .hive, .bee, .butterfly, .mushroom, .pumpkin, .pine: return (4, 3)
        case .snowman, .penguin, .igloo, .sled, .deer: return (0, 4)
        case .bread, .cake, .oven, .fire, .cabin, .train, .tent: return (2, 5)
        case .clock, .bird, .owl, .kite, .balloon, .pinwheel, .windmill, .chick, .sheep, .plane, .lantern: return (1, 6)
        case .turtle, .pond, .cave: return (3, 2)
        case .volcano: return (2, 0)
        case .comet, .chest: return (5, 0)
        case .egg: return (4, 0)
        case .cactus, .palm: return (4, 3)
        case .robot, .ghost: return (5, 0)
        case .icecream, .donut, .house, .car, .bus: return (2, 5)
        default: return (0, 0)
        }
    }
}

private func C(_ h: UInt32, _ o: Double = 1) -> Color { Color(hex: h, opacity: o) }

/// 물건 크기(k)를 단위로 그리는 붓. 원점은 발밑 가운데, 위쪽이 음수.
struct Pen {
    var g: GraphicsContext
    let k: Double
    func e(_ x: Double, _ y: Double, _ rx: Double, _ ry: Double, _ c: Color, _ rot: Double = 0) {
        g.fill(ellipsePath(x * k, y * k, rx * k, ry * k, rot), with: .color(c))
    }
    func r(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ rad: Double, _ c: Color) {
        g.fill(Path(roundedRect: CGRect(x: x * k, y: y * k, width: w * k, height: h * k), cornerRadius: rad * k), with: .color(c))
    }
    func path(_ pts: [(Double, Double)], close: Bool = true) -> Path {
        var p = Path()
        for (i, q) in pts.enumerated() {
            let c = CGPoint(x: q.0 * k, y: q.1 * k)
            if i == 0 { p.move(to: c) } else { p.addLine(to: c) }
        }
        if close { p.closeSubpath() }
        return p
    }
    func p(_ pts: [(Double, Double)], _ c: Color) { g.fill(path(pts), with: .color(c)) }
    func l(_ pts: [(Double, Double)], _ c: Color, _ w: Double) {
        g.stroke(path(pts, close: false), with: .color(c), style: StrokeStyle(lineWidth: w * k, lineCap: .round, lineJoin: .round))
    }
    /// 위쪽 반만 있는 둥근 지붕
    func dome(_ x: Double, _ y: Double, _ rx: Double, _ ry: Double, _ c: Color) {
        var pts: [(Double, Double)] = []
        for i in 0...16 { let a = Double.pi * Double(i) / 16; pts.append((x - cos(a) * rx, y - sin(a) * ry)) }
        p(pts, c)
    }
    /// 무지개 같은 반원 띠
    func arc(_ x: Double, _ y: Double, _ rad: Double, _ c: Color, _ w: Double) {
        var pts: [(Double, Double)] = []
        for i in 0...20 { let a = Double.pi * Double(i) / 20; pts.append((x - cos(a) * rad, y - sin(a) * rad)) }
        l(pts, c, w)
    }
    func star(_ x: Double, _ y: Double, _ rad: Double, _ c: Color, _ spin: Double = 0) {
        var pts: [(Double, Double)] = []
        for i in 0..<10 { let a = Double(i) * .pi / 5 - .pi / 2 + spin, q = i % 2 == 0 ? rad : rad * 0.48; pts.append((x + cos(a) * q, y + sin(a) * q)) }
        p(pts, c)
    }
    func eyes(_ x: Double, _ y: Double, _ dx: Double, _ rad: Double = 0.075) {
        for s in [-1.0, 1.0] {
            e(x + s * dx, y, rad, rad * 1.15, .ink)
            e(x + s * dx - rad * 0.3, y - rad * 0.4, rad * 0.32, rad * 0.32, .white)
        }
    }
    func smile(_ x: Double, _ y: Double, _ w: Double) {
        var pth = Path()
        pth.move(to: CGPoint(x: (x - w) * k, y: y * k))
        pth.addQuadCurve(to: CGPoint(x: (x + w) * k, y: y * k), control: CGPoint(x: x * k, y: (y + w * 0.9) * k))
        g.stroke(pth, with: .color(.ink), style: StrokeStyle(lineWidth: 0.045 * k, lineCap: .round))
    }
    func blush(_ x: Double, _ y: Double, _ dx: Double) { for s in [-1.0, 1.0] { e(x + s * dx, y, 0.1, 0.06, C(0xe9867a, 0.45)) } }
    /// (x, y)를 축으로 돌린 붓
    func turned(_ x: Double, _ y: Double, _ ang: Double) -> Pen {
        var c = g
        c.translateBy(x: x * k, y: y * k); c.rotate(by: .radians(ang))
        return Pen(g: c, k: k)
    }
}

enum Things {
    /// a: 누른 뒤 지난 정도(0…1, 가만히 있을 땐 0). on: 켜진 상태. t: 흐르는 시간.
    static func draw(_ g: GraphicsContext, _ kind: K, k: Double, a: Double, on: Bool, t: Double) {
        let d = Pen(g: g, k: k)
        let kick = sin(a * .pi)                      // 눌렀을 때 한 번 솟았다 돌아오는 값
        let sand = C(0xe8cf9a), sandD = C(0xcfb07a), white = C(0xfbf6ea), gray = C(0x9aa3ab), dark = C(0x4a3a2e)
        let green = C(0x5fbf7a), greenD = C(0x3fa08c), brown = C(0x9a6a44), orange = C(0xf28a3a), pink = C(0xe9a6b0), blue = C(0x6f9fc0)
        switch kind {
        case .sandcastle:
            d.r(-0.85, -0.9, 1.7, 0.9, 0.06, sand)
            for s in [-1.0, 1.0] { d.r(s * 0.72 - 0.25, -1.4, 0.5, 1.4, 0.06, sand); d.r(s * 0.72 - 0.3, -1.5, 0.6, 0.18, 0.04, sandD) }
            d.r(-0.3, -1.75, 0.6, 0.9, 0.06, sand); d.r(-0.36, -1.85, 0.72, 0.18, 0.04, sandD)
            d.r(-0.2, -0.5, 0.4, 0.5, 0.2, sandD)
            d.l([(0, -1.85), (0, -2.45)], .walnut, 0.05)
            d.p([(0, -2.45), (0.45, -2.3 + kick * 0.1), (0, -2.15)], .coral)
        case .crab:
            for s in [-1.0, 1.0] {
                for j in 0..<3 { d.l([(s * 0.45, -0.3), (s * (0.85 + Double(j) * 0.08), -0.05 - Double(j) * 0.14 + sin(t * 8 + Double(j)) * 0.03)], C(0xc9644f), 0.09) }
                d.l([(s * 0.5, -0.6), (s * 0.9, -0.95 - kick * 0.3)], C(0xc9644f), 0.1)
                d.e(s * 0.95, -1.05 - kick * 0.3, 0.26, 0.2, .coral, s * 0.5)
                d.l([(s * 0.22, -0.8), (s * 0.26, -1.08)], .coral, 0.06); d.e(s * 0.26, -1.12, 0.09, 0.09, .ink)
            }
            d.e(0, -0.45, 0.68, 0.45, .coral); d.smile(0, -0.4, 0.14); d.blush(0, -0.42, 0.36)
        case .shell:
            d.dome(0, -0.1, 0.7, 0.75, pink)
            for a2 in [-0.9, -0.45, 0.0, 0.45, 0.9] { d.l([(0, -0.1), (sin(a2) * 0.66, -0.1 - cos(a2) * 0.7)], C(0xd98a96), 0.04) }
            d.r(-0.3, -0.16, 0.6, 0.16, 0.08, C(0xd98a96))
            if on { d.e(0, -0.36, 0.17, 0.17, white); d.e(-0.05, -0.41, 0.05, 0.05, .white) }
        case .ball:
            d.e(0, -0.6, 0.6, 0.6, white)
            d.e(-0.36, -0.6, 0.2, 0.5, .coral, 0.2); d.e(0.36, -0.6, 0.2, 0.5, .sky, -0.2); d.e(0, -0.6, 0.16, 0.6, .mustard)
            d.e(-0.2, -0.86, 0.14, 0.08, C(0xffffff, 0.5), -0.5)
        case .umbrella:
            let o = on ? 0.45 : 1.0
            d.r(-0.04, -1.9, 0.08, 1.9, 0.04, .walnut)
            d.dome(0, -1.35, 1.25 * o, 0.7, .coral); d.dome(0, -1.35, 0.75 * o, 0.7, white); d.dome(0, -1.35, 0.28 * o, 0.7, .coral)
            d.e(0, -2.05, 0.07, 0.07, .mustard)
        case .starfish:
            d.star(0, -0.55, 0.7, C(0xe8a04a), sin(t * 1.5) * 0.08 + kick * 0.6)
            d.eyes(0, -0.6, 0.14, 0.055); d.smile(0, -0.48, 0.09)
        case .lighthouse:
            if on { for s in [-1.0, 1.0] { d.p([(s * 0.2, -2.25), (s * 2.6, -2.9), (s * 2.6, -1.7)], C(0xffe08a, 0.4)) } }
            d.p([(-0.55, 0), (-0.36, -2.0), (0.36, -2.0), (0.55, 0)], white)
            d.p([(-0.5, -0.55), (-0.45, -1.05), (0.45, -1.05), (0.5, -0.55)], .coral)
            d.p([(-0.41, -1.5), (-0.37, -1.95), (0.37, -1.95), (0.41, -1.5)], .coral)
            d.r(-0.45, -2.1, 0.9, 0.12, 0.04, dark)
            d.r(-0.3, -2.5, 0.6, 0.42, 0.05, on ? C(0xffe08a) : C(0xcfe3e6))
            d.p([(-0.42, -2.5), (0, -2.95), (0.42, -2.5)], .coral)
            d.r(-0.14, -0.4, 0.28, 0.4, 0.14, dark)
        case .boat:
            let b = d.turned(0, -0.2, sin(t * 1.6) * 0.06 + kick * 0.15)
            b.r(-0.04, -1.9, 0.08, 1.5, 0.03, .walnut)
            b.p([(0.08, -1.85), (0.9, -0.6), (0.08, -0.6)], white); b.p([(-0.08, -1.6), (-0.65, -0.6), (-0.08, -0.6)], .mustard)
            b.p([(-1.0, -0.5), (1.0, -0.5), (0.7, 0.05), (-0.7, 0.05)], .coral)
            b.r(-1.0, -0.56, 2.0, 0.14, 0.06, C(0xa84a36))
        case .bird:
            let f = sin(t * 9) * 0.25 + kick * 0.3
            d.l([(-0.75, -0.75 - f), (-0.3, -0.62), (0, -0.5)], white, 0.14); d.l([(0.75, -0.75 - f), (0.3, -0.62), (0, -0.5)], white, 0.14)
            d.e(0, -0.45, 0.34, 0.24, white); d.e(0.26, -0.55, 0.17, 0.16, white)
            d.p([(0.4, -0.58), (0.62, -0.52), (0.4, -0.47)], orange); d.e(0.3, -0.58, 0.035, 0.035, .ink)
        case .rock:
            d.e(0, -0.35, 0.8, 0.42, C(0x8f8a84)); d.e(-0.2, -0.5, 0.42, 0.24, C(0xa8a39c)); d.e(0.45, -0.2, 0.3, 0.2, C(0x7f7a74))
        case .whale:
            if a > 0 { for s in [-1.0, 0.0, 1.0] { d.l([(-0.3, -1.25), (-0.3 + s * 0.3 * a, -1.25 - (0.9 - abs(s) * 0.25) * kick)], C(0xbfe3ea), 0.09) } }
            d.p([(0.95, -0.7), (1.55, -1.25), (1.45, -0.7), (1.6, -0.25)], blue)
            d.e(0, -0.62, 1.2, 0.66, blue); d.dome(0, -0.02, 0.95, -0.3, white)
            d.eyes(-0.62, -0.62, 0.0, 0.07); d.smile(-0.8, -0.38, 0.14); d.e(-0.3, -1.26, 0.07, 0.04, C(0x4f7f9f))
        case .fish:
            let w = sin(t * 6) * 0.15
            d.p([(0.45, -0.5), (0.95, -0.85 + w), (0.95, -0.15 + w)], C(0xe87a2a))
            d.e(0, -0.5, 0.6, 0.4, orange); d.e(0.05, -0.5, 0.12, 0.38, white); d.p([(-0.1, -0.85), (0.2, -1.1), (0.3, -0.82)], C(0xe87a2a))
            d.eyes(-0.34, -0.56, 0.0, 0.07)
        case .octopus:
            for j in 0..<5 {
                let x0 = -0.5 + Double(j) * 0.25, w = sin(t * 3 + Double(j)) * 0.12 + kick * 0.2 * (Double(j) - 2)
                d.l([(x0, -0.7), (x0 * 1.5 + w, -0.3), (x0 * 1.9 - w, 0)], C(0x8a6fa8), 0.17)
            }
            d.e(0, -1.05, 0.68, 0.62, C(0x9b7fb8)); d.eyes(0, -1.0, 0.24, 0.085); d.smile(0, -0.82, 0.12); d.blush(0, -0.88, 0.42)
        case .sub:
            d.r(-0.08, -1.5, 0.16, 0.5, 0.05, C(0xc9a02e)); d.r(-0.08, -1.55, 0.4, 0.14, 0.05, C(0xc9a02e))
            d.r(-1.0, -1.05, 2.0, 0.9, 0.45, C(0xf2c94c))
            for x in [-0.45, 0.1] { d.e(x, -0.6, 0.2, 0.2, C(0x4f7f9f)); d.e(x, -0.6, 0.14, 0.14, C(0xbfe3ea)) }
            let pr = d.turned(1.05, -0.6, t * 9 + a * 20)
            pr.e(0, 0, 0.07, 0.34, .coral); pr.e(0, 0, 0.34, 0.07, .coral)
        case .coral:
            for (x, h, c) in [(-0.4, 1.0, 0xe9867a), (0.0, 1.4, 0xd98a96), (0.4, 0.9, 0xe9867a)] {
                let sw = sin(t * 1.4 + x * 4) * 0.08 + kick * 0.12
                d.l([(x, 0), (x + sw, -h * 0.6), (x - 0.2 + sw, -h)], C(UInt32(c)), 0.2)
                d.l([(x + sw, -h * 0.6), (x + 0.25 + sw, -h * 0.9)], C(UInt32(c)), 0.16)
            }
        case .jellyfish:
            for j in 0..<4 {
                let x0 = -0.36 + Double(j) * 0.24, w = sin(t * 3 + Double(j) * 1.3) * 0.1
                d.l([(x0, -0.7), (x0 + w, -0.3), (x0 - w, 0.05 + kick * 0.2)], C(0xe9a6b0, 0.8), 0.07)
            }
            d.dome(0, -0.65, 0.62, 0.62 + kick * 0.1, C(0xf0b8c4, 0.92)); d.eyes(0, -0.9, 0.18, 0.06); d.smile(0, -0.8, 0.08)
        case .mushroom:
            d.r(-0.22, -0.8, 0.44, 0.8, 0.16, white)
            d.dome(0, -0.7, 0.85, 0.75 + kick * 0.12, .coral)
            for (x, y, s) in [(-0.4, -0.95, 0.13), (0.1, -1.18, 0.16), (0.48, -0.9, 0.1)] { d.e(x, y, s, s * 0.8, white) }
            d.eyes(0, -0.42, 0.1, 0.045)
        case .snail:
            d.r(-0.85, -0.3, 1.5, 0.3, 0.15, C(0xe6d9a8))
            for s in [0.0, 1.0] { d.l([(-0.7 - s * 0.14, -0.25), (-0.78 - s * 0.16, -0.7 - kick * 0.15)], C(0xe6d9a8), 0.07); d.e(-0.78 - s * 0.16, -0.74 - kick * 0.15, 0.07, 0.07, .ink) }
            d.e(0.1, -0.72, 0.6, 0.56, .mustard); d.e(0.1, -0.72, 0.38, 0.35, C(0xc9952e)); d.e(0.1, -0.72, 0.17, 0.16, .mustard)
        case .squirrel:
            d.e(0.5, -0.95, 0.4, 0.75, C(0xb9783c), 0.35 + kick * 0.3)
            d.e(0, -0.5, 0.42, 0.5, brown); d.e(0, -0.4, 0.24, 0.32, white)
            for s in [-1.0, 1.0] { d.p([(s * 0.3, -1.3), (s * 0.2, -1.62), (s * 0.06, -1.36)], brown) }
            d.e(0, -1.1, 0.38, 0.34, brown); d.eyes(0, -1.13, 0.16, 0.06); d.e(0, -1.0, 0.05, 0.04, .ink)
        case .pine:
            d.r(-0.12, -0.5, 0.24, 0.5, 0.04, .walnut)
            for (y, w) in [(-0.35, 0.9), (-0.95, 0.72), (-1.5, 0.52)] { d.p([(-w, y), (0, y - 0.95), (w, y)], y < -1 ? C(0x4fb8a0) : greenD) }
        case .tree:
            d.r(-0.14, -0.9, 0.28, 0.9, 0.05, .walnut)
            d.e(0, -1.5, 0.85, 0.8, green); d.e(-0.3, -1.75, 0.4, 0.34, C(0x8fd39a))
            if on { for (x, y) in [(-0.4, -1.3), (0.35, -1.6), (0.1, -1.1)] { d.e(x, y, 0.13, 0.13, .coral) } }
        case .tent:
            d.p([(-1.0, 0), (0, -1.5), (1.0, 0)], .coral); d.p([(-1.0, 0), (0, -1.5), (-0.35, 0)], C(0xc9644f))
            d.p([(-0.3, 0), (0, -0.9), (0.3, 0)], on ? C(0xffe08a) : dark)
            d.l([(0, -1.5), (0, -1.72)], .walnut, 0.05)
        case .fire:
            for s in [-1.0, 1.0] { let lg = d.turned(0, -0.1, s * 0.35); lg.r(-0.6, -0.1, 1.2, 0.2, 0.1, .walnut) }
            let f1 = 1.0 + sin(t * 11) * 0.12 + kick * 0.6, f2 = 0.6 + sin(t * 13 + 1) * 0.1 + kick * 0.3
            d.p([(-0.4, -0.15), (-0.15, -0.6 * f1), (0, -1.2 * f1), (0.2, -0.55 * f1), (0.4, -0.15)], orange)
            d.p([(-0.22, -0.15), (0, -1.1 * f2), (0.22, -0.15)], C(0xf2c94c))
        case .owl:
            d.e(0, -0.75, 0.55, 0.72, brown); d.e(0, -0.55, 0.34, 0.42, C(0xe6d2b0))
            for s in [-1.0, 1.0] { d.p([(s * 0.5, -1.25), (s * 0.42, -1.6), (s * 0.15, -1.38)], brown); d.e(s * 0.24, -1.05, 0.22, 0.22, white) }
            if a > 0, a < 0.5 { for s in [-1.0, 1.0] { d.l([(s * 0.24 - 0.12, -1.05), (s * 0.24 + 0.12, -1.05)], .ink, 0.05) } }
            else { d.eyes(0, -1.05, 0.24, 0.1) }
            d.p([(-0.07, -0.92), (0.07, -0.92), (0, -0.78)], orange)
        case .moon:
            if on { d.e(0, -0.7, 1.05, 1.05, C(0xfff3c4, 0.3)) }
            d.e(0, -0.7, 0.7, 0.7, C(0xf4ecc8))
            for (x, y, s) in [(-0.3, -0.9, 0.12), (0.3, -0.5, 0.1), (0.2, -1.0, 0.07)] { d.e(x, y, s, s, C(0xe2d7a8)) }
            for s in [-1.0, 1.0] { d.l([(s * 0.2 - 0.08, -0.68), (s * 0.2 + 0.08, -0.68)], .ink, 0.04) }
            d.smile(0, -0.55, 0.1)
        case .frog:
            for s in [-1.0, 1.0] { d.e(s * 0.5, -0.12, 0.32, 0.14, C(0x4fa873)); d.e(s * 0.3, -0.95, 0.2, 0.2, green); d.e(s * 0.3, -0.98, 0.1, 0.1, .ink) }
            d.e(0, -0.5, 0.62, 0.5, green); d.e(0, -0.35, 0.4, 0.3, C(0xcfe3b0)); d.smile(0, -0.55, 0.22); d.blush(0, -0.5, 0.42)
        case .duck:
            d.e(0, -0.4, 0.62, 0.42, C(0xf2c94c)); d.p([(0.45, -0.5), (0.85, -0.75), (0.6, -0.3)], C(0xe0b63c))
            d.e(-0.35, -0.95, 0.32, 0.3, C(0xf2c94c)); d.p([(-0.62, -0.95), (-0.95, -0.88), (-0.62, -0.8)], orange); d.e(-0.42, -1.0, 0.05, 0.05, .ink)
        case .hive:
            d.l([(0, -1.7), (0, -2.0)], .walnut, 0.06)
            for (y, w) in [(-0.25, 0.5), (-0.6, 0.66), (-0.98, 0.66), (-1.34, 0.5), (-1.62, 0.28)] { d.e(0, y, w, 0.24, y.truncatingRemainder(dividingBy: 0.5) < -0.3 ? .mustard : C(0xe8b94f)) }
            d.e(0, -0.6, 0.16, 0.2, dark)
        case .bee:
            let f = sin(t * 30) * 0.2
            for s in [-1.0, 1.0] { d.e(s * 0.2, -0.85, 0.2, 0.3, C(0xffffff, 0.75), s * (0.5 + f)) }
            d.e(0, -0.5, 0.42, 0.32, C(0xf2c94c)); d.r(-0.1, -0.8, 0.12, 0.6, 0.05, .ink); d.r(0.14, -0.76, 0.1, 0.52, 0.05, .ink)
            d.eyes(-0.26, -0.55, 0.0, 0.05)
        case .flower:
            let sw = sin(t * 1.5) * 0.06 + kick * 0.2
            d.l([(0, 0), (sw * 0.5, -0.7), (sw, -1.3)], C(0x4fa873), 0.09); d.e(0.25, -0.5, 0.26, 0.11, green, -0.5); d.e(-0.25, -0.75, 0.26, 0.11, green, 0.5)
            for j in 0..<6 { let b = Double(j) * .pi / 3 + t * 0.3; d.e(sw + cos(b) * 0.3, -1.3 + sin(b) * 0.3, 0.24, 0.15, pink, b) }
            d.e(sw, -1.3, 0.17, 0.17, .mustard)
        case .butterfly:
            let f = abs(sin(t * 7)) * 0.7 + 0.3
            for s in [-1.0, 1.0] { d.e(s * 0.3 * f, -0.75, 0.34 * f, 0.4, .plum, s * 0.3); d.e(s * 0.24 * f, -0.38, 0.24 * f, 0.26, pink, s * -0.3) }
            d.r(-0.045, -0.9, 0.09, 0.7, 0.045, .ink)
        case .bear:
            for s in [-1.0, 1.0] { d.e(s * 0.42, -1.6, 0.17, 0.17, brown); d.e(s * 0.45, -0.12, 0.26, 0.14, C(0x855a38)) }
            d.e(0, -0.6, 0.62, 0.62, brown); d.e(0, -0.5, 0.36, 0.4, C(0xd9b68a))
            d.e(0, -1.25, 0.5, 0.45, brown); d.e(0, -1.12, 0.22, 0.17, C(0xd9b68a)); d.e(0, -1.18, 0.07, 0.05, .ink)
            d.eyes(0, -1.33, 0.2, 0.055); d.blush(0, -1.2, 0.34)
        case .snowman:
            d.e(0, -0.5, 0.62, 0.55, white); d.e(0, -1.3, 0.42, 0.4, white)
            for s in [-1.0, 1.0] { d.l([(s * 0.5, -0.75), (s * 0.95, -1.1 - kick * 0.3)], .walnut, 0.05) }
            d.r(-0.38, -1.72 - kick * 0.15, 0.76, 0.1, 0.04, dark); d.r(-0.24, -2.1 - kick * 0.15, 0.48, 0.4, 0.05, dark)
            d.eyes(0, -1.38, 0.15, 0.05); d.p([(0, -1.3), (0.34, -1.24), (0, -1.2)], orange)
            for y in [-0.75, -0.5, -0.25] { d.e(0, y, 0.05, 0.05, .ink) }
            d.r(-0.4, -1.0, 0.8, 0.14, 0.06, .coral)
        case .sled:
            for s in [-1.0, 1.0] { d.l([(-0.9, -0.5), (-1.0, -0.2), (-0.7, -0.05 + s * 0.03), (0.9, -0.05 + s * 0.03)], .walnut, 0.07) }
            d.r(-0.7, -0.5, 1.5, 0.2, 0.08, .coral); for x in [-0.4, 0.5] { d.r(x - 0.04, -0.32, 0.08, 0.28, 0.02, .walnut) }
        case .penguin:
            for s in [-1.0, 1.0] { d.e(s * 0.2, -0.05, 0.2, 0.09, orange); d.e(s * 0.52, -0.7, 0.14, 0.38, .ink, s * (-0.3 - kick * 0.8)) }
            d.e(0, -0.75, 0.5, 0.72, .ink); d.e(0, -0.62, 0.34, 0.54, white)
            d.eyes(0, -1.12, 0.15, 0.055); d.p([(-0.08, -1.02), (0.08, -1.02), (0, -0.9)], orange); d.blush(0, -0.98, 0.26)
        case .igloo:
            d.dome(0, 0, 1.1, 1.15, white)
            for y in [-0.35, -0.7] { d.l([(-1.0 + abs(y) * 0.3, y), (1.0 - abs(y) * 0.3, y)], C(0xc9d9e0), 0.035) }
            for x in [-0.5, 0.5] { d.l([(x, -0.35), (x, -0.7)], C(0xc9d9e0), 0.035) }
            d.dome(0, 0, 0.42, 0.55, C(0xdfe9ec)); d.dome(0, 0, 0.3, 0.42, on ? C(0xffe08a) : dark)
        case .deer:
            for x in [-0.4, -0.2, 0.3, 0.5] { d.r(x - 0.05, -0.6, 0.1, 0.6, 0.04, C(0x855a38)) }
            d.e(0.05, -0.75, 0.65, 0.34, brown); d.e(0.72, -0.8, 0.1, 0.1, white)
            d.r(-0.62, -1.4, 0.24, 0.7, 0.1, brown); d.e(-0.6, -1.45, 0.3, 0.24, brown)
            for s in [-1.0, 1.0] { d.l([(-0.6 + s * 0.12, -1.65), (-0.6 + s * 0.28, -2.05), (-0.6 + s * 0.5, -2.1)], C(0xb99a72), 0.05); d.l([(-0.6 + s * 0.28, -2.05), (-0.6 + s * 0.2, -2.3)], C(0xb99a72), 0.05) }
            d.eyes(-0.66, -1.5, 0.12, 0.045); d.e(-0.86, -1.4, 0.06, 0.05, on || a > 0 ? .coral : .ink)
        case .star:
            if on { d.e(0, -0.6, 0.95, 0.95, C(0xfff3c4, 0.35)) }
            d.star(0, -0.6, 0.62 + kick * 0.15, C(0xf2c94c), sin(t * 1.2) * 0.1)
            d.eyes(0, -0.62, 0.12, 0.045); d.smile(0, -0.52, 0.07)
        case .cabin:
            d.r(0.3, -1.75, 0.24, 0.5, 0.03, C(0x8f6a52))
            d.r(-0.85, -1.0, 1.7, 1.0, 0.05, brown)
            for y in [-0.75, -0.5, -0.25] { d.l([(-0.85, y), (0.85, y)], C(0x855a38), 0.03) }
            d.p([(-1.05, -0.95), (0, -1.75), (1.05, -0.95)], C(0x6b4a34)); d.p([(-1.05, -0.95), (0, -1.75), (1.05, -0.95), (0.85, -1.0), (0, -1.6), (-0.85, -1.0)], white)
            d.r(-0.6, -0.72, 0.42, 0.4, 0.04, on ? C(0xffe08a) : C(0xcfe3e6)); d.r(0.15, -0.6, 0.36, 0.6, 0.04, dark)
        case .bread:
            d.e(0, -0.4, 0.8, 0.42, C(0xd9a05a)); d.e(-0.1, -0.5, 0.6, 0.26, C(0xe6b876))
            for x in [-0.4, 0.0, 0.4] { d.l([(x - 0.1, -0.7), (x + 0.1, -0.4)], C(0xb07a3c), 0.06) }
        case .cake:
            d.r(-0.8, -0.6, 1.6, 0.6, 0.08, C(0xe9a6b0)); d.r(-0.55, -1.1, 1.1, 0.5, 0.08, white)
            for x in [-0.6, -0.2, 0.2, 0.6] { d.e(x, -0.6, 0.2, 0.14, white) }
            d.r(-0.04, -1.5, 0.08, 0.4, 0.02, .sky); d.e(0, -1.12, 0.12, 0.1, .coral)
            if on { d.e(0, -1.62, 0.09, 0.14 + sin(t * 12) * 0.02, C(0xf2c94c)) }
        case .oven:
            d.r(-0.75, -1.3, 1.5, 1.3, 0.1, C(0x5c6167)); d.r(-0.8, -1.38, 1.6, 0.14, 0.05, C(0x3f4347))
            d.r(-0.52, -1.0, 1.04, 0.75, 0.06, C(0x2c2f33)); d.r(-0.44, -0.92, 0.88, 0.6, 0.05, C(0xe89a4a, 0.4 + kick * 0.6))
            if a > 0 { d.e(0, -0.55, 0.3, 0.18, C(0xd9a05a)) }
            d.r(-0.52, -1.0, 1.04, 0.75 * (1 - kick * 0.75), 0.06, C(0x50555b, 1 - kick * 0.3)); d.r(-0.3, -0.92, 0.6, 0.07, 0.03, C(0xcfcac0))
        case .train:
            let x = sin(a * .pi) * 0.5
            let b = d.turned(x, 0, 0)
            b.r(-1.0, -0.9, 1.3, 0.65, 0.12, .coral); b.r(0.2, -1.4, 0.75, 1.15, 0.1, C(0x4f8298)); b.r(0.36, -1.22, 0.42, 0.4, 0.05, C(0xcfe3e6))
            b.r(-0.8, -1.35, 0.26, 0.5, 0.04, dark); b.r(-0.88, -1.45, 0.42, 0.14, 0.05, dark)
            b.r(-1.05, -0.35, 2.05, 0.16, 0.06, dark)
            for wx in [-0.65, -0.1, 0.6] { let w = b.turned(wx, -0.2, t * 2 + a * 12); w.e(0, 0, 0.24, 0.24, .ink); w.e(0, 0, 0.1, 0.1, .mustard); w.r(-0.02, -0.22, 0.04, 0.22, 0.01, .mustard) }
        case .clock:
            d.r(-0.07, -1.2, 0.14, 1.2, 0.05, dark); d.r(-0.3, -0.12, 0.6, 0.12, 0.05, dark)
            d.e(0, -1.6, 0.56, 0.56, dark); d.e(0, -1.6, 0.46, 0.46, white)
            let h1 = d.turned(0, -1.6, t * 0.5 + a * 12.6), h2 = d.turned(0, -1.6, t * 0.04 + a * 1.05)
            h1.r(-0.025, -0.38, 0.05, 0.38, 0.02, .ink); h2.r(-0.035, -0.24, 0.07, 0.24, 0.03, .coral); d.e(0, -1.6, 0.05, 0.05, .ink)
        case .swing:
            d.l([(-0.9, 0), (-0.6, -1.9), (0.6, -1.9), (0.9, 0)], .walnut, 0.1)
            let s = d.turned(0, -1.9, sin(t * 2.2) * (0.18 + (a > 0 ? (1 - a) * 0.6 : 0)))
            for x in [-0.3, 0.3] { s.l([(x, 0), (x, 1.35)], C(0xb99a72), 0.04) }
            s.r(-0.42, 1.32, 0.84, 0.14, 0.05, .coral)
        case .slide:
            d.l([(-0.7, 0), (-0.7, -1.6)], .walnut, 0.09); d.l([(-0.35, 0), (-0.35, -1.6)], .walnut, 0.09)
            for y in [-0.35, -0.7, -1.05, -1.4] { d.l([(-0.7, y), (-0.35, y)], .walnut, 0.06) }
            d.p([(-0.35, -1.6), (-0.35, -1.42), (1.0, -0.05), (1.15, -0.05), (1.15, -0.2)], .mustard)
            d.r(-0.8, -1.72, 0.55, 0.14, 0.05, .coral)
        case .kite:
            let sw = sin(t * 2) * 0.12
            d.l([(0, -0.2), (-0.15 + sw, 0.4), (0.15 - sw, 0.9), (-0.1 + sw, 1.4)], C(0xb99a72), 0.035)
            for (y, s) in [(0.4, -1.0), (0.9, 1.0)] { d.p([(s * (0.15 - sw) - 0.12, y - 0.08), (s * (0.15 - sw) + 0.12, y + 0.08), (s * (0.15 - sw) + 0.12, y - 0.08), (s * (0.15 - sw) - 0.12, y + 0.08)], .coral) }
            let kb = d.turned(0, -0.8, sw + kick * 0.5)
            kb.p([(0, -0.8), (0.55, 0), (0, 0.6), (-0.55, 0)], .sky); kb.p([(0, -0.8), (0.55, 0), (0, 0)], C(0x4f8298)); kb.p([(0, 0.6), (-0.55, 0), (0, 0)], .mustard)
        case .stall:
            for x in [-0.85, 0.75] { d.r(x, -1.5, 0.1, 1.5, 0.03, .walnut) }
            d.r(-0.95, -0.7, 1.9, 0.7, 0.05, .beech); d.r(-1.0, -0.78, 2.0, 0.14, 0.05, C(0xb58a58))
            for (x, c) in [(-0.55, Color.coral), (-0.1, Color.mustard), (0.4, green)] { d.e(x, -0.92, 0.2, 0.17, c); d.e(x + 0.2, -0.88, 0.16, 0.14, c) }
            for j in 0..<5 { d.r(-1.0 + Double(j) * 0.4, -1.85, 0.4, 0.42, 0.04, j % 2 == 0 ? .coral : white); d.e(-0.8 + Double(j) * 0.4, -1.43, 0.2, 0.1, j % 2 == 0 ? .coral : white) }
        case .pumpkin:
            d.r(-0.06, -1.05, 0.12, 0.25, 0.04, C(0x4fa873))
            for (x, w, c) in [(-0.4, 0.34, 0xe87a2a), (0.4, 0.34, 0xe87a2a), (0.0, 0.42, 0xe89040)] { d.e(x, -0.42, w, 0.46, C(UInt32(c))) }
            if a > 0 { d.eyes(0, -0.5, 0.2, 0.06); d.smile(0, -0.35, 0.12) }
        case .balloon:
            d.l([(-0.3, -0.75), (-0.18, -0.2)], C(0xb99a72), 0.03); d.l([(0.3, -0.75), (0.18, -0.2)], C(0xb99a72), 0.03)
            d.e(0, -1.4, 0.75, 0.82, .coral); d.e(0, -1.4, 0.45, 0.82, .mustard); d.e(0, -1.4, 0.16, 0.82, white)
            d.r(-0.22, -0.28, 0.44, 0.32, 0.06, .beech)
            if a > 0 { d.p([(-0.08, -0.5), (0, -0.5 - kick * 0.3), (0.08, -0.5)], orange) }
        case .cloud:
            for (x, y, s) in [(-0.55, -0.4, 0.4), (0.0, -0.58, 0.55), (0.55, -0.4, 0.42), (0.0, -0.3, 0.5)] { d.e(x, y, s * 1.1, s * 0.8, white) }
            d.eyes(0, -0.5, 0.2, 0.05); d.smile(0, -0.38, 0.08); d.blush(0, -0.4, 0.34)
        case .rainbow:
            for (j, c) in [0xd97a6c, 0xe8a04a, 0xf2c94c, 0x8fbf7a, 0x5fa8dc, 0x9b7fb8].enumerated() {
                d.arc(0, 0, 1.5 - Double(j) * 0.16, C(UInt32(c), on ? 1 : 0.55), 0.16)
            }
            for s in [-1.0, 1.0] { d.e(s * 1.1, -0.05, 0.42, 0.26, white); d.e(s * 1.4, 0.0, 0.3, 0.2, white) }
        case .windmill:
            d.p([(-0.5, 0), (-0.28, -1.7), (0.28, -1.7), (0.5, 0)], white); d.p([(-0.36, -1.7), (0, -2.1), (0.36, -1.7)], .coral)
            d.r(-0.13, -0.45, 0.26, 0.45, 0.13, .walnut); d.r(-0.1, -1.2, 0.2, 0.2, 0.03, .sky)
            let s = d.turned(0, -1.65, t * 0.8 + a * 9)
            for _ in 0..<2 { s.r(-0.04, -1.2, 0.08, 2.4, 0.03, .walnut); s.r(0.04, -1.15, 0.3, 0.7, 0.03, C(0xf4ecdc)); s.r(-0.34, 0.45, 0.3, 0.7, 0.03, C(0xf4ecdc)) }
            let s2 = d.turned(0, -1.65, t * 0.8 + a * 9 + .pi / 2)
            s2.r(-0.04, -1.2, 0.08, 2.4, 0.03, .walnut); s2.r(0.04, -1.15, 0.3, 0.7, 0.03, C(0xf4ecdc)); s2.r(-0.34, 0.45, 0.3, 0.7, 0.03, C(0xf4ecdc))
            d.e(0, -1.65, 0.1, 0.1, .mustard)
        case .pinwheel:
            d.r(-0.04, -1.3, 0.08, 1.3, 0.03, .walnut)
            let s = d.turned(0, -1.3, t * 2 + a * 25)
            for (j, c) in [Color.coral, Color.mustard, Color.sky, green].enumerated() {
                let q = s.turned(0, 0, Double(j) * .pi / 2)
                q.p([(0, 0), (0.6, -0.1), (0.3, -0.5)], c)
            }
            d.e(0, -1.3, 0.08, 0.08, white)
        case .telescope:
            d.l([(-0.5, 0), (0, -0.9), (0.5, 0)], .walnut, 0.08); d.l([(0, -0.9), (0, 0)], .walnut, 0.08)
            let tb = d.turned(0, -0.95, -0.55 - kick * 0.3)
            tb.r(-0.6, -0.17, 1.2, 0.34, 0.08, C(0x4f8298)); tb.r(0.5, -0.22, 0.3, 0.44, 0.06, .mustard); tb.r(-0.75, -0.11, 0.2, 0.22, 0.05, dark)
        case .rocket:
            let up = kick * 1.6
            let rk = d.turned(0, -up, 0)
            if a > 0 { rk.p([(-0.22, -0.2), (0, 0.5 + sin(t * 30) * 0.15), (0.22, -0.2)], orange); rk.p([(-0.11, -0.2), (0, 0.2), (0.11, -0.2)], C(0xf2c94c)) }
            for s in [-1.0, 1.0] { rk.p([(s * 0.3, -0.75), (s * 0.72, -0.1), (s * 0.3, -0.25)], .coral) }
            rk.r(-0.36, -1.75, 0.72, 1.55, 0.3, white); rk.dome(0, -1.45, 0.36, 0.75, .coral)
            rk.e(0, -1.1, 0.2, 0.2, C(0x4f8298)); rk.e(0, -1.1, 0.14, 0.14, C(0xbfe3ea)); rk.r(-0.36, -0.5, 0.72, 0.12, 0.03, gray)
        case .rover:
            let b = d.turned(sin(a * .pi) * 0.4, 0, 0)
            b.l([(0.3, -0.75), (0.45, -1.3)], gray, 0.04); b.e(0.45, -1.35, 0.14, 0.07, gray)
            b.r(-0.75, -0.8, 1.5, 0.45, 0.1, white); b.r(-0.5, -1.0, 0.6, 0.26, 0.08, C(0x4f8298))
            for wx in [-0.6, 0.0, 0.6] { let w = b.turned(wx, -0.22, t + a * 10); w.e(0, 0, 0.24, 0.24, dark); w.e(0, 0, 0.1, 0.1, gray); w.r(-0.02, -0.22, 0.04, 0.44, 0.01, gray) }
        case .flag:
            d.r(-0.04, -1.8, 0.08, 1.8, 0.03, gray)
            d.p([(0.04, -1.8), (0.85, -1.62 + sin(t * 3) * 0.06 + kick * 0.15), (0.04, -1.25)], .coral); d.e(0, -1.84, 0.07, 0.07, .mustard)
        case .ufo:
            if on { d.p([(-0.3, -0.35), (0.3, -0.35), (0.75, 1.2), (-0.75, 1.2)], C(0xbfe3ea, 0.35)) }
            d.dome(0, -0.55, 0.45, 0.5, C(0xbfe3ea)); d.e(0, -0.5, 1.05, 0.3, gray); d.e(0, -0.55, 1.05, 0.22, C(0xb8c0c6))
            for (j, x) in [-0.7, -0.35, 0.0, 0.35, 0.7].enumerated() { d.e(x, -0.42, 0.07, 0.07, (Int(t * 4) + j) % 2 == 0 ? .mustard : .coral) }
        case .planet:
            d.e(0, -0.7, 1.05, 0.26, C(0xe6d2b0, 0.9), -0.3)
            d.e(0, -0.7, 0.62, 0.62, .plum); d.e(-0.15, -0.9, 0.3, 0.12, C(0xb49ccc), -0.3); d.e(0.15, -0.5, 0.36, 0.1, C(0x7a6496), -0.3)
            d.dome(0, -0.7, 1.05, -0.26, C(0xe6d2b0, 0.9))
        case .cactus:
            d.r(-0.24, -1.7, 0.48, 1.7, 0.24, green)
            d.l([(-0.24, -0.8), (-0.7, -0.8), (-0.7, -1.25 - kick * 0.15)], green, 0.26); d.l([(0.24, -0.6), (0.68, -0.6), (0.68, -1.0 - kick * 0.15)], green, 0.24)
            for y in [-0.4, -0.9, -1.4] { d.l([(-0.06, y), (0.06, y - 0.1)], C(0x5f8a5a), 0.035) }
            d.e(0.05, -1.72, 0.14, 0.12, pink); d.eyes(0, -1.2, 0.1, 0.045); d.smile(0, -1.08, 0.07)
        case .palm:
            d.l([(0.1, 0), (-0.05, -0.9), (0.1, -1.8)], C(0x9a7a54), 0.2)
            for (j, b) in [-2.6, -2.0, -1.2, -0.5, 0.3].enumerated() {
                let sw = sin(t * 1.3 + Double(j)) * 0.06 + kick * 0.12
                d.l([(0.1, -1.8), (0.1 + cos(b) * 0.5, -1.9 + sin(b) * 0.3 - 0.2), (0.1 + cos(b) * 1.0, -1.8 + sin(b) * 0.4 + 0.15 + sw)], j % 2 == 0 ? green : greenD, 0.2)
            }
            for x in [-0.05, 0.22] { d.e(x, -1.68, 0.13, 0.13, brown) }
        case .dino:
            d.p([(0.5, -0.5), (1.3, -0.25 + kick * 0.2), (0.5, -0.15)], C(0x7fb08a))
            for x in [-0.3, 0.25] { d.r(x - 0.12, -0.45, 0.24, 0.45, 0.1, C(0x6a9a76)) }
            d.e(0.05, -0.7, 0.7, 0.45, C(0x7fb08a)); d.e(0.05, -0.55, 0.45, 0.25, C(0xcfe3b0))
            d.l([(-0.45, -0.85), (-0.6, -1.5)], C(0x7fb08a), 0.3); d.e(-0.72, -1.6, 0.34, 0.26, C(0x7fb08a))
            for x in [-0.2, 0.1, 0.4] { d.p([(x - 0.12, -1.08), (x, -1.32), (x + 0.12, -1.08)], .coral) }
            d.eyes(-0.78, -1.66, 0.0, 0.055); d.smile(-0.88, -1.5, 0.08); d.blush(-0.7, -1.54, 0.0)
        case .house:
            d.r(0.35, -1.8, 0.2, 0.5, 0.03, C(0xa84a36))
            d.r(-0.8, -1.05, 1.6, 1.05, 0.05, white); d.p([(-1.0, -1.0), (0, -1.8), (1.0, -1.0)], .coral)
            d.r(-0.6, -0.78, 0.42, 0.4, 0.05, on ? C(0xffe08a) : C(0xbfe3ea)); d.r(0.12, -0.65, 0.38, 0.65, 0.05, .walnut); d.e(0.42, -0.32, 0.04, 0.04, .mustard)
        case .car:
            let b = d.turned(sin(a * .pi) * 0.5, 0, 0)
            b.r(-0.55, -1.0, 1.0, 0.5, 0.2, .sky); b.r(-0.42, -0.9, 0.34, 0.3, 0.06, C(0xcfe3e6)); b.r(0.0, -0.9, 0.34, 0.3, 0.06, C(0xcfe3e6))
            b.r(-0.95, -0.65, 1.9, 0.5, 0.2, .sky); b.e(0.88, -0.45, 0.07, 0.07, C(0xfbe9b8))
            for wx in [-0.52, 0.52] { let w = b.turned(wx, -0.2, t + a * 12); w.e(0, 0, 0.22, 0.22, .ink); w.e(0, 0, 0.09, 0.09, gray); w.r(-0.02, -0.2, 0.04, 0.2, 0.01, gray) }
        case .bus:
            let b = d.turned(sin(a * .pi) * 0.4, 0, 0)
            b.r(-1.1, -1.25, 2.2, 1.1, 0.16, .mustard); b.r(-1.1, -0.55, 2.2, 0.12, 0.02, C(0xc9952e))
            for x in [-0.9, -0.4, 0.1, 0.6] { b.r(x, -1.1, 0.38, 0.4, 0.05, on ? C(0xfff3c4) : C(0xcfe3e6)) }
            for wx in [-0.65, 0.65] { let w = b.turned(wx, -0.2, t + a * 10); w.e(0, 0, 0.23, 0.23, .ink); w.e(0, 0, 0.09, 0.09, gray); w.r(-0.02, -0.2, 0.04, 0.2, 0.01, gray) }
        case .plane:
            let b = d.turned(0, -0.6, sin(t * 1.2) * 0.06 - kick * 0.3)
            b.p([(0.5, -0.1), (1.0, -0.6), (0.85, 0.0)], .coral); b.r(-0.9, -0.22, 1.8, 0.44, 0.22, white)
            b.p([(-0.2, 0), (0.25, 0), (0.5, 0.55), (0.2, 0.55)], .coral); b.p([(-0.2, -0.1), (0.2, -0.1), (0.35, -0.5), (0.15, -0.5)], C(0xc9644f))
            for x in [-0.55, -0.25, 0.05] { b.e(x, -0.02, 0.08, 0.08, .sky) }
            let pr = b.turned(-0.92, 0, t * 20); pr.r(-0.03, -0.3, 0.06, 0.6, 0.03, dark)
        case .icecream:
            d.p([(-0.36, -0.8), (0.36, -0.8), (0, 0)], C(0xd9a05a))
            for (x, y) in [(-0.12, -0.6), (0.1, -0.4)] { d.l([(x - 0.12, y), (x + 0.12, y - 0.14)], C(0xb07a3c), 0.03) }
            d.e(0, -1.0, 0.46, 0.38, pink); d.e(0, -1.45 - kick * 0.12, 0.36, 0.32, white); d.e(0, -1.78 - kick * 0.12, 0.09, 0.09, .coral)
            d.eyes(0, -1.02, 0.14, 0.045); d.smile(0, -0.92, 0.07)
        case .donut:
            d.e(0, -0.45, 0.72, 0.45, C(0xd9a05a)); d.e(0, -0.52, 0.66, 0.36, pink); d.e(0, -0.5, 0.2, 0.12, C(0xb07a3c))
            for (j, q) in [(-0.4, -0.6), (0.36, -0.66), (-0.1, -0.78), (0.45, -0.4), (-0.42, -0.36), (0.05, -0.3)].enumerated() { d.r(q.0, q.1, 0.12, 0.045, 0.02, [Color.sky, .mustard, .cream][j % 3]) }
        case .robot:
            for x in [-0.3, 0.3] { d.r(x - 0.1, -0.3, 0.2, 0.3, 0.05, gray) }
            for s in [-1.0, 1.0] { d.l([(s * 0.5, -0.95), (s * 0.8, -0.6 - kick * 0.5)], gray, 0.1); d.e(s * 0.8, -0.56 - kick * 0.5, 0.1, 0.1, .coral) }
            d.r(-0.5, -1.15, 1.0, 0.9, 0.1, C(0xb8c0c6)); d.r(-0.28, -0.95, 0.56, 0.34, 0.05, on ? C(0xffe08a) : C(0x4f8298))
            d.r(-0.42, -1.8, 0.84, 0.62, 0.12, C(0xcfd6da)); d.l([(0, -1.8), (0, -2.05)], gray, 0.05); d.e(0, -2.1, 0.08, 0.08, on ? .mustard : .coral)
            d.eyes(0, -1.52, 0.18, 0.07); d.r(-0.14, -1.34, 0.28, 0.05, 0.02, .ink)
        case .ghost:
            let w = sin(t * 2) * 0.05
            d.dome(0, -0.5, 0.55, 0.75, C(0xfbf6ea, 0.95)); d.r(-0.55, -0.52, 1.1, 0.4, 0, C(0xfbf6ea, 0.95))
            for x in [-0.37, 0.0, 0.37] { d.e(x + w, -0.12, 0.19, 0.16, C(0xfbf6ea, 0.95)) }
            if a > 0 { d.e(0, -0.62, 0.12, 0.14, .ink) } else { d.smile(0, -0.66, 0.1) }
            d.eyes(0, -0.85, 0.18, 0.07); d.blush(0, -0.72, 0.34)
        case .gift:
            d.r(-0.6, -0.9, 1.2, 0.9, 0.06, .sky); d.r(-0.68, -1.1 - kick * 0.25, 1.36, 0.26, 0.05, C(0x4f8298))
            d.r(-0.1, -1.1 - kick * 0.25, 0.2, 1.1 + kick * 0.25, 0, .coral)
            for s in [-1.0, 1.0] { d.e(s * 0.22, -1.25 - kick * 0.25, 0.22, 0.13, .coral, s * -0.4) }
        case .lantern:
            d.l([(0, -1.5), (0, -1.15)], dark, 0.035); d.r(-0.22, -1.2, 0.44, 0.1, 0.03, dark)
            if on { d.e(0, -0.75, 0.75, 0.75, C(0xffe08a, 0.3)) }
            d.e(0, -0.75, 0.42, 0.48, on ? C(0xffc85a) : .coral); for x in [-0.2, 0.0, 0.2] { d.l([(x, -1.15), (x * 1.6, -0.75), (x, -0.32)], C(0xa84a36, 0.6), 0.025) }
            d.r(-0.22, -0.36, 0.44, 0.1, 0.03, dark); d.l([(0, -0.26), (0, 0.0 + sin(t * 2) * 0.03)], .mustard, 0.05)
        case .turtle:
            for x in [-0.45, 0.4] { d.e(x, -0.1, 0.2, 0.12, C(0x8fbf7a)) }
            d.e(-0.8 - kick * 0.15, -0.42, 0.26, 0.22, C(0x8fbf7a)); d.eyes(-0.88 - kick * 0.15, -0.46, 0.0, 0.045)
            d.dome(0, -0.15, 0.7, 0.7, C(0x4fa873)); for (x, y) in [(0.0, -0.5), (-0.36, -0.32), (0.36, -0.32)] { d.e(x, y, 0.17, 0.13, C(0x8fbf7a)) }
        case .sheep:
            for x in [-0.3, 0.3] { d.r(x - 0.07, -0.35, 0.14, 0.35, 0.05, dark) }
            for (x, y, s) in [(-0.4, -0.7, 0.36), (0.0, -0.85, 0.42), (0.4, -0.7, 0.36), (0.0, -0.55, 0.45)] { d.e(x, y, s * (1 + kick * 0.15), s * 0.85, white) }
            d.e(-0.62, -0.9, 0.26, 0.24, dark); d.e(-0.62, -1.08, 0.2, 0.12, white)
            for s in [-1.0, 1.0] { d.e(-0.62 + s * 0.09, -0.92, 0.04, 0.05, .white) }
        case .chick:
            for s in [-1.0, 1.0] { d.l([(s * 0.12, -0.2), (s * 0.14, 0)], orange, 0.05); d.e(s * 0.42, -0.5, 0.14, 0.22, C(0xe8b94f), s * (0.4 + kick)) }
            d.e(0, -0.55, 0.42, 0.42, C(0xf2c94c)); d.eyes(0, -0.66, 0.14, 0.05); d.p([(-0.07, -0.56), (0.07, -0.56), (0, -0.44)], orange); d.blush(0, -0.52, 0.26)
        case .volcano:
            if a > 0 { for s in [-1.0, 0.0, 1.0] { d.l([(s * 0.1, -1.9), (s * 0.5 * a, -1.9 - (1.0 - abs(s) * 0.3) * kick)], orange, 0.14) } }
            d.p([(-1.4, 0), (-0.4, -1.9), (0.4, -1.9), (1.4, 0)], C(0x8f6a52)); d.p([(-0.9, 0), (-0.2, -1.5), (0.1, -0.6), (0.5, 0)], C(0x7f5a44))
            d.p([(-0.4, -1.9), (-0.5, -1.45), (-0.25, -1.6), (-0.05, -1.3), (0.15, -1.62), (0.35, -1.4), (0.4, -1.9)], orange)
            d.e(0, -1.9, 0.4, 0.1, C(0xf2c94c)); d.e(0, -2.2 - sin(t) * 0.05, 0.3, 0.2, C(0xffffff, 0.5))
        case .egg:
            let e2 = d.turned(0, 0, sin(t * 2) * 0.05 + sin(a * 20) * 0.12 * (a > 0 ? 1 : 0))
            e2.e(0, -0.55, 0.42, 0.55, white)
            for (x, y, s) in [(-0.15, -0.75, 0.09), (0.18, -0.5, 0.11), (-0.1, -0.3, 0.07)] { e2.e(x, y, s, s, C(0x8fd39a)) }
            if a > 0 { e2.l([(-0.3, -0.6), (-0.1, -0.7), (0.05, -0.58), (0.25, -0.7)], dark, 0.035) }
        case .chest:
            d.r(-0.7, -0.7, 1.4, 0.7, 0.06, brown); d.r(-0.1, -0.5, 0.2, 0.24, 0.04, .mustard)
            if on {
                for (x, y) in [(-0.35, -0.82), (0.0, -0.9), (0.35, -0.82)] { d.e(x, y, 0.2, 0.16, C(0xf2c94c)) }
                d.star(0.1, -1.3 - sin(t * 3) * 0.05, 0.14, .white)
                let lid = d.turned(-0.7, -0.7, -1.0); lid.r(0, -0.4, 1.4, 0.4, 0.2, C(0x855a38))
            } else { d.r(-0.74, -1.1, 1.48, 0.44, 0.2, C(0x855a38)); d.r(-0.74, -0.76, 1.48, 0.1, 0.02, .mustard) }
        case .pond:
            d.e(0, -0.12, 1.3, 0.32, C(0x8fc4d0)); d.e(0, -0.1, 1.1, 0.24, C(0x7fb5c4))
            let rp = (t * 0.5).truncatingRemainder(dividingBy: 1)
            d.g.stroke(ellipsePath(0.2 * k, -0.1 * k, k * (0.2 + rp * 0.5 + kick * 0.3), k * (0.05 + rp * 0.12 + kick * 0.07)), with: .color(.white.opacity(0.7 * (1 - rp))), lineWidth: 1.5)
            d.e(-0.6, -0.16, 0.2, 0.07, green)
        case .comet:
            let c = d.turned(0, -0.6, -0.5)
            c.p([(0, -0.22), (1.5 + kick * 0.5, 0), (0, 0.22)], C(0xfff3c4, 0.55)); c.p([(0, -0.12), (1.0 + kick * 0.4, 0), (0, 0.12)], C(0xfff3c4, 0.8))
            c.star(-0.1, 0, 0.36, C(0xf2c94c), t * 2)
        case .cave:
            d.dome(0, 0, 1.3, 1.5, C(0x7f8a8f)); d.dome(-0.3, 0, 0.8, 1.2, C(0x8f9a9f)); d.dome(0, 0, 0.75, 0.95, C(0x2a3a4a))
            if a > 0 { d.eyes(0, -0.45, 0.2, 0.08) }
        case .alien:
            for s in [-1.0, 1.0] { d.l([(s * 0.2, -1.2), (s * 0.4, -1.6 - kick * 0.2)], green, 0.06); d.e(s * 0.4, -1.65 - kick * 0.2, 0.09, 0.09, .mustard); d.e(s * 0.3, -0.08, 0.2, 0.1, C(0x4fa873)) }
            d.e(0, -0.65, 0.5, 0.65, green); d.e(0, -0.85, 0.24, 0.24, white); d.e(0, -0.85, 0.12, 0.13, .ink); d.e(-0.04, -0.9, 0.04, 0.04, .white)
            d.smile(0, -0.48, 0.14); d.blush(0, -0.55, 0.32)
        }
    }
}
