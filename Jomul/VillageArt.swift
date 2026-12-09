import SwiftUI

// 이웃 마을 그림의 뼈대. 마을마다 손으로 놓은 배치(VLayout)가 화면 갈래별로 셋 있다:
// 세로 전화(390×844), 가로 전화(844×390), 패드(720×720 알맹이를 넓은 풍경 한가운데에).
// 자리는 설계 좌표로 적고 VStage가 실제 화면으로 옮긴다. 물건 크기는 손 크기를 지킨다(패드에서 커지지 않는다).

func vc(_ h: UInt32, _ o: Double = 1) -> Color { Color(hex: h, opacity: o) }
/// 두 색을 섞는다(t=0이면 a)
func vmix(_ a: UInt32, _ b: UInt32, _ t: Double, _ o: Double = 1) -> Color {
    func ch(_ sh: UInt32) -> Double { (Double((a >> sh) & 0xff) * (1 - t) + Double((b >> sh) & 0xff) * t) / 255 }
    return Color(.sRGB, red: ch(16), green: ch(8), blue: ch(0), opacity: o)
}
/// 흩뿌릴 때 쓰는 고정 난수(0…1)
func vrand(_ i: Int, _ salt: Double) -> Double { let v = sin(Double(i) * 12.9898 + salt * 78.233) * 43758.5453; return v - floor(v) }

/// 설계 좌표 → 화면 좌표
struct VStage {
    let W: Double, H: Double
    let kind: Int                 // 0 세로 전화, 1 가로 전화, 2 패드
    let dw: Double, dh: Double    // 설계 화면
    let u: Double                 // 설계 1의 실제 길이(물건 크기)
    let kx: Double, ky: Double    // 자리 벌림(남는 화면만큼 조금 더 벌린다)

    init(_ size: CGSize) {
        W = max(1, Double(size.width)); H = max(1, Double(size.height))
        let pad = min(W, H) >= 700, wide = W > H
        kind = pad ? 2 : (wide ? 1 : 0)
        dw = pad ? 720 : (wide ? 844 : 390); dh = pad ? 720 : (wide ? 390 : 844)
        let sx = W / dw, sy = H / dh
        u = pad ? clamp(min(sx, sy), 1.0, 1.45) : min(sx, sy)
        kx = max(u, (u * sx).squareRoot()); ky = max(u, (u * sy).squareRoot())
    }
    /// ax/ay: 0 가운데 기준, -1 왼쪽·위 가장자리에 붙임, 1 오른쪽·아래 가장자리에 붙임
    func x(_ v: Double, _ ax: Int = 0) -> Double { ax < 0 ? v * u : ax > 0 ? W - (dw - v) * u : W / 2 + (v - dw / 2) * kx }
    func y(_ v: Double, _ ay: Int = 0) -> Double { ay < 0 ? v * u : ay > 0 ? H - (dh - v) * u : H / 2 + (v - dh / 2) * ky }
    /// 화면 가장자리의 설계 좌표
    var left: Double { dw / 2 - W / 2 / kx }
    var right: Double { dw / 2 + W / 2 / kx }
    var top: Double { dh / 2 - H / 2 / ky }
    var bottom: Double { dh / 2 + H / 2 / ky }
}

// MARK: - 배치 자료

enum VBaseKind { case mat, block, table, cloud, pen, plot, booth, house, tent, deck, island, pier, beach, shell, plaza, knoll, shelf }
/// 놀이가 올라앉는 받침(가게·천막·깔개…). a, b는 색, v는 변주
struct VBase {
    var kind: VBaseKind
    var a: UInt32 = 0xf5c93a, b: UInt32 = 0xfbf3e2
    var v = 0
}
struct VSpot {
    let x: Double, y: Double, s: Double      // 아이콘 칸의 가운데와 한 변(설계 좌표)
    let base: VBase
    init(_ x: Double, _ y: Double, _ s: Double, _ base: VBase) { self.x = x; self.y = y; self.s = s; self.base = base }
}
enum VPK {
    case thing(K), tree(Int), pine(Int), bush(Int), flower(Int), tuft(Int), lamp, peg(Int), cottage(Int), cloud, rock, fence(Int), mark(Int)
}
/// 풍경에 놓는 것. 전부 누르면 반응한다. front면 놀이보다 앞(화면 맨 아래 앞줄)에 그린다.
struct VProp {
    let kind: VPK
    let x: Double, y: Double, k: Double
    var flip = false, front = false
    var ay = 0
    init(_ kind: VPK, _ x: Double, _ y: Double, _ k: Double, flip: Bool = false, front: Bool = false, ay: Int = 0) {
        self.kind = kind; self.x = x; self.y = y; self.k = k; self.flip = flip; self.front = front; self.ay = ay
    }
}
struct VArea { let kind: Int; let pts: [(Double, Double)]; init(_ kind: Int, _ pts: [(Double, Double)]) { self.kind = kind; self.pts = pts } }
struct VPath {
    let kind: Int; let pts: [(Double, Double)]; var closed = false
    init(_ kind: Int, _ pts: [(Double, Double)], closed: Bool = false) { self.kind = kind; self.pts = pts; self.closed = closed }
}
struct VLayout {
    let hz: Double                 // 땅이 시작되는 높이
    let spots: [VSpot]
    var areas: [VArea] = []
    var paths: [VPath] = []
    var props: [VProp] = []
    /// 그 마을만의 누르기(기차처럼 움직이는 것). 여기서 대답했으면 true
    var tap: ((VillageLife, CGPoint, VStage, VLayout) -> Bool)? = nil
}
/// 마을 하나의 그림체
struct VTheme {
    var night = false
    let layouts: [VLayout]                                   // 세로, 가로, 패드
    let land: (V, VLayout) -> Void                           // 하늘·먼 풍경·땅
    let area: (V, VArea) -> Void
    let path: (V, VPath, Path) -> Void
    let mark: (V, Int, GraphicsContext, Double, Int) -> Void // 그 마을만의 것(종류, 붓, 크기, 번호)
    let live: (V, VLayout, [Path]) -> Void                   // 길 위의 주민·탈것, 날아다니는 것
    var filler = 0                                           // 놀이가 모자라 빈 자리에 세우는 것(mark 종류)
    var sparkle: UInt32 = 0xf5c93a
}

// MARK: - 누르면 반응하기

final class VillageLife: ObservableObject {
    var taps: [Int: (at: Double, n: Int)] = [:]
    var sparks = Sparks()
    private var last = 0.0
    var now = 0.0
    /// 마을 그림이 적어 두는 것(기차가 어디쯤 왔는지 같은 것)
    var mem: [Int: Double] = [:]

    func tick(_ t: Double) {
        let dt = last == 0 ? 0 : min(0.05, t - last)
        last = t; now = t
        sparks.tick(dt)
    }
    func age(_ id: Int) -> Double { taps[id].map { now - $0.at } ?? 99 }
    func count(_ id: Int) -> Int { taps[id]?.n ?? 0 }

    /// 화면을 눌렀을 때: 가까운 물건이 있으면 그것이, 없으면 그 자리가 대답한다
    func tap(_ p: CGPoint, _ st: VStage, _ lay: VLayout, used: Int) {
        if let own = lay.tap, own(self, p, st, lay) { return }
        var best = -1, bd = Double.infinity
        for (i, pr) in lay.props.enumerated() {
            let x = st.x(pr.x), y = st.y(pr.y, pr.ay), r = max(30, VKit.reach(pr) * st.u)
            let d = hypot(Double(p.x) - x, Double(p.y) - (y - r * 0.6))
            if d < r * 1.15, d < bd { bd = d; best = i }
        }
        for i in used..<lay.spots.count {   // 빈 자리에 선 것
            let sp = lay.spots[i], d = hypot(Double(p.x) - st.x(sp.x), Double(p.y) - st.y(sp.y))
            if d < sp.s * st.u * 0.6, d < bd { bd = d; best = 1000 + i }
        }
        guard best >= 0 else {
            sparks.burst(Double(p.x), Double(p.y), n: 6, kind: 0, speed: 110)
            S.pop(); Haptic.buzz(3)
            return
        }
        let n = count(best) + 1
        taps[best] = (now, n)
        var feel = (sound: 2, bit: 0), top = 40.0, cx = Double(p.x), cy = Double(p.y)
        if best < 1000 {
            let pr = lay.props[best]
            cx = st.x(pr.x); cy = st.y(pr.y, pr.ay); top = VKit.reach(pr) * st.u * 1.2
            switch pr.kind {
            case .thing(let k): feel = k.feel
                if k == .duck || k == .frog || k == .bird || k == .owl || k == .chick { S.animal(0) }
            case .tree, .pine, .bush, .flower, .tuft: feel = (4, 3)
            case .lamp: feel = (5, 0)
            case .peg: feel = (0, 1)
            case .cloud: feel = (3, 1)
            case .cottage, .fence, .rock: feel = (2, 5)
            case .mark: feel = (1, 0)
            }
        } else { let sp = lay.spots[best - 1000]; cx = st.x(sp.x); cy = st.y(sp.y) + sp.s * st.u * 0.35; top = sp.s * st.u * 0.7 }
        let note = PENTA[(best * 3 + n) % PENTA.count]
        switch feel.sound {
        case 1: S.bell(note * 2, 0.5)
        case 2: S.wood(note, 0.7)
        case 3: S.drop(note * 2, 0.6)
        case 4: S.pop(); S.glass(note, 0.4)
        case 5: S.glass(note * 2, 0.6)
        default: S.boing(note, 0.5)
        }
        Haptic.buzz(6)
        let y0 = cy - top
        for j in 0..<7 {
            let a = Double(j) / 7 * TAU
            switch feel.bit {
            case 1: if j < 3 { sparks.add(1, cx + Double(j - 1) * 14, y0, vx: Double(j - 1) * 12, vy: -55, life: 1.2, c: .coral, size: 0.8) }
            case 2: sparks.add(2, cx + cos(a) * 12, y0, vx: cos(a) * 20, vy: -60 - Double(j) * 8, life: 1.3, c: .white)
            case 3: sparks.add(4, cx, y0, vx: cos(a) * 110, vy: sin(a) * 110 - 120, life: 1.1, c: vc(j % 2 == 0 ? 0xf0b8c4 : 0x8fd39a), size: 0.7)
            case 4: sparks.add(3, cx, y0, vx: cos(a) * 100, vy: sin(a) * 100 - 130, life: 1.0, c: .white, size: 0.8)
            case 5: if j < 3 { sparks.add(6, cx + Double(j - 1) * 8, y0, vx: Double(j - 1) * 8, vy: -45, life: 1.3, c: .white, size: 0.8) }
            case 6: if j < 3 { sparks.add(5, cx + Double(j - 1) * 16, y0, vx: Double(j - 1) * 26, vy: -70, life: 1.1, c: .ink, size: 0.9) }
            default: sparks.add(0, cx, y0, vx: cos(a) * 150, vy: sin(a) * 150 - 130, life: 0.7, c: [Color.mustard, .coral, .sky, .cream][j % 4], size: 0.8)
            }
        }
    }
}

// MARK: - 붓

/// 마을 그림을 그리는 동안 들고 다니는 것들
struct V {
    var g: GraphicsContext
    let st: VStage
    let t: Double
    let life: VillageLife?
    var night = false
    var used = 9                  // 놀이가 놓인 자리 수

    func pt(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: st.x(x), y: st.y(y)) }
    /// (x, y)에 놓고 설계 단위로 그리는 붓
    func at(_ x: Double, _ y: Double, _ s: Double = 1, ax: Int = 0, ay: Int = 0) -> GraphicsContext {
        var c = g; c.translateBy(x: st.x(x, ax), y: st.y(y, ay)); c.scaleBy(x: st.u * s, y: st.u * s); return c
    }
    func pen(_ x: Double, _ y: Double, _ k: Double, ay: Int = 0) -> Pen { Pen(g: at(x, y, 1, ay: ay), k: k) }
    /// 점들을 부드럽게 잇는 선(설계 좌표)
    func smooth(_ pts: [(Double, Double)], closed: Bool = false) -> Path {
        let q = pts.map { pt($0.0, $0.1) }, n = q.count
        var p = Path()
        guard n > 1 else { return p }
        func at(_ i: Int) -> CGPoint { closed ? q[(i % n + n) % n] : q[clamp(i, 0, n - 1)] }
        p.move(to: q[0])
        for i in 0..<(closed ? n : n - 1) {
            let p0 = at(i - 1), p1 = at(i), p2 = at(i + 1), p3 = at(i + 2)
            p.addCurve(to: p2, control1: CGPoint(x: p1.x + (p2.x - p0.x) / 6, y: p1.y + (p2.y - p0.y) / 6),
                       control2: CGPoint(x: p2.x - (p3.x - p1.x) / 6, y: p2.y - (p3.y - p1.y) / 6))
        }
        if closed { p.closeSubpath() }
        return p
    }
    /// 능선: 점들을 지나 화면 양 끝까지 이어지고 그 아래를 칠한다
    func ridge(_ pts: [(Double, Double)], _ c: Color) {
        guard let a = pts.first, let b = pts.last else { return }
        let all = [(min(st.left, a.0) - 80, a.1)] + pts + [(max(st.right, b.0) + 80, b.1)]
        var p = smooth(all)
        p.addLine(to: CGPoint(x: st.W + 200, y: st.H + 300)); p.addLine(to: CGPoint(x: -200, y: st.H + 300)); p.closeSubpath()
        g.fill(p, with: .color(c))
    }
    /// 화면을 가로지르는 띠(y0 아래 전부)
    func below(_ y: Double, _ c: Color) { g.fill(Path(CGRect(x: -300, y: st.y(y), width: st.W + 600, height: st.H + 600)), with: .color(c)) }
    func sky(_ a: UInt32, _ b: UInt32, to y: Double) {
        g.fill(Path(CGRect(x: -300, y: -300, width: st.W + 600, height: st.H + 600)), with: .linearGradient(
            Gradient(colors: [vc(a), vc(b)]), startPoint: CGPoint(x: 0, y: 0), endPoint: CGPoint(x: 0, y: st.y(y))))
    }
    func stroke(_ p: Path, _ c: Color, _ w: Double, dash: [Double] = []) {
        g.stroke(p, with: .color(c), style: StrokeStyle(lineWidth: w * st.u, lineCap: .round, lineJoin: .round, dash: dash.map { CGFloat($0 * st.u) }))
    }
    /// 길 위 f(0…1) 지점과 그 방향
    func along(_ p: Path, _ f: Double) -> (CGPoint, Double) {
        let f1 = clamp(f, 0.002, 0.999)
        let a = p.trimmedPath(from: 0, to: f1).currentPoint ?? .zero, b = p.trimmedPath(from: 0, to: max(0.001, f1 - 0.004)).currentPoint ?? a
        return (a, atan2(Double(a.y - b.y), Double(a.x - b.x)))
    }
    /// 화면 좌표에 놓는 붓(길 위의 것들)
    func on(_ p: CGPoint, _ s: Double = 1) -> GraphicsContext { var c = g; c.translateBy(x: p.x, y: p.y); c.scaleBy(x: st.u * s, y: st.u * s); return c }
    /// 멀수록 작게: 땅의 위쪽 0.72 → 아래쪽 1.1
    func depth(_ screenY: Double, _ hz: Double) -> Double { 0.72 + 0.38 * clamp((screenY - st.y(hz)) / max(1, st.H - st.y(hz)), 0, 1) }

    // 누른 뒤
    func age(_ id: Int) -> Double { life?.age(id) ?? 99 }
    /// 0→1로 한 번 지나간다(가만히 있을 땐 0)
    func a(_ id: Int, _ dur: Double = 0.7) -> Double { let v = age(id) / dur; return v >= 1 ? 0 : v }
    /// 출렁임(-1…1, 잦아든다)
    func wob(_ id: Int) -> Double { let v = age(id); return v > 1.4 ? 0 : exp(-v * 3.6) * sin(v * 17) }
    func lit(_ id: Int) -> Bool { ((life?.count(id) ?? 0) % 2 == 1) != night }
}

// MARK: - 두루 쓰는 작은 것들(발밑이 원점, 설계 단위)

enum VKit {
    static let leaves: [(UInt32, UInt32)] = [(0x5fbf7a, 0x8fd39a), (0x4fb8a0, 0x7fd0bc), (0xf2a6b8, 0xf9c9d4), (0xf0a04a, 0xf5c26a), (0xa58fd8, 0xc4b4ea),
                                             (0x2f4f7a, 0x3f6696), (0x8fcf8a, 0xb9e3a8), (0xf5c93a, 0xf9dd7a), (0x6fb6d8, 0x9fd0e8)]
    static let dolls: [UInt32] = [0xe8604a, 0x4fa3dc, 0x9a7fd0, 0xf5c93a, 0x4fb8a0, 0xf2a6b8, 0xf28a3a, 0x5f7fd0]

    /// 누를 수 있는 넓이(설계 단위)
    static func reach(_ p: VProp) -> Double {
        switch p.kind {
        case .thing: return p.k * 1.3
        case .tree, .pine: return p.k * 0.9
        case .cottage: return p.k * 0.8
        case .mark: return p.k * 0.7
        case .fence: return p.k * 0.5
        default: return p.k * 0.7
        }
    }
    static func shadow(_ g: GraphicsContext, _ rx: Double, _ o: Double = 0.12) { g.fill(ellipsePath(0, 0, rx, rx * 0.22), with: .color(vc(0x2f3b55, o))) }

    static func tree(_ g: GraphicsContext, _ k: Double, _ style: Int, _ t: Double) {
        let c = leaves[style % leaves.count], d = Pen(g: g, k: k), sw = sin(t * 1.1) * 0.02
        shadow(g, k * 0.5)
        d.r(-0.07, -0.55, 0.14, 0.57, 0.04, vc(0x8a6238))
        d.e(-0.24 + sw, -0.72, 0.3, 0.27, vc(c.0)); d.e(0.26 + sw, -0.7, 0.28, 0.26, vc(c.0)); d.e(0.02 + sw * 1.5, -0.98, 0.34, 0.32, vc(c.0))
        d.e(-0.1 + sw * 1.5, -1.08, 0.17, 0.13, vc(c.1)); d.e(-0.3 + sw, -0.78, 0.1, 0.08, vc(c.1))
        if style == 2 || style == 7 { for (x, y) in [(-0.2, -0.62), (0.3, -0.8), (0.05, -0.9), (0.2, -1.1)] { d.e(x + sw, y, 0.045, 0.045, vc(0xfbf6ea)) } }
        if style == 0 || style == 6 { for (x, y) in [(-0.25, -0.66), (0.28, -0.74), (0.1, -1.0)] { d.e(x + sw, y, 0.05, 0.05, vc(0xe8604a)) } }
    }
    static func pine(_ g: GraphicsContext, _ k: Double, _ style: Int, _ t: Double) {
        let c = leaves[style % leaves.count], d = Pen(g: g, k: k)
        shadow(g, k * 0.42)
        d.r(-0.06, -0.3, 0.12, 0.32, 0.03, vc(0x8a6238))
        for (i, y) in [-0.2, -0.55, -0.88].enumerated() {
            let w = 0.42 - Double(i) * 0.09
            d.p([(-w, y), (0, y - 0.52), (w, y)], vc(c.0)); d.p([(-w, y), (0, y - 0.52), (-w * 0.3, y)], vc(c.1))
        }
    }
    static func bush(_ g: GraphicsContext, _ k: Double, _ style: Int) {
        let c = leaves[style % leaves.count], d = Pen(g: g, k: k)
        shadow(g, k * 0.55, 0.09)
        d.e(-0.3, -0.2, 0.28, 0.24, vc(c.0)); d.e(0.3, -0.19, 0.27, 0.22, vc(c.0)); d.e(0, -0.34, 0.32, 0.3, vc(c.0)); d.e(-0.1, -0.44, 0.14, 0.1, vc(c.1))
    }
    static func flower(_ g: GraphicsContext, _ k: Double, _ style: Int, _ t: Double) {
        let cs: [UInt32] = [0xf2a6b8, 0xf5c93a, 0xfbf6ea, 0xe8604a, 0xa58fd8, 0x6fb6d8]
        let d = Pen(g: g, k: k), sw = sin(t * 1.6 + Double(style)) * 0.05
        d.l([(0, 0), (sw * 0.5, -0.35), (sw, -0.62)], vc(0x4fa873), 0.07); d.e(0.14, -0.22, 0.14, 0.06, vc(0x5fbf7a), -0.5)
        for j in 0..<5 { let b = Double(j) * TAU / 5 - 0.3; d.e(sw + cos(b) * 0.15, -0.66 + sin(b) * 0.15, 0.12, 0.12, vc(cs[style % cs.count])) }
        d.e(sw, -0.66, 0.085, 0.085, vc(style % cs.count == 1 ? 0xf28a3a : 0xf5c93a))
    }
    static func tuft(_ g: GraphicsContext, _ k: Double, _ style: Int) {
        let c = leaves[style % leaves.count], d = Pen(g: g, k: k)
        for (x, a) in [(-0.2, -0.5), (0.0, 0.0), (0.2, 0.5)] { d.p([(x - 0.08, 0), (x + sin(a) * 0.25, -0.42 + abs(a) * 0.2), (x + 0.08, 0)], vc(c.0)) }
    }
    static func lamp(_ g: GraphicsContext, _ k: Double, _ on: Bool, _ t: Double) {
        let d = Pen(g: g, k: k)
        shadow(g, k * 0.22)
        if on { d.e(0, -1.02, 0.5 + sin(t * 2.3) * 0.02, 0.5, vc(0xffe08a, 0.22)); d.e(0, -1.02, 0.3, 0.3, vc(0xffe08a, 0.3)) }
        d.r(-0.04, -0.9, 0.08, 0.9, 0.03, vc(0x4a5568)); d.r(-0.12, -0.06, 0.24, 0.06, 0.02, vc(0x4a5568))
        d.r(-0.13, -1.17, 0.26, 0.3, 0.07, on ? vc(0xffd978) : vc(0xe9eef2)); d.p([(-0.17, -1.15), (0, -1.32), (0.17, -1.15)], vc(0x4a5568)); d.r(-0.15, -0.9, 0.3, 0.05, 0.02, vc(0x4a5568))
    }
    /// 나무 인형 주민. hat: 0 없음, 1 모자, 2 머리띠
    static func peg(_ g: GraphicsContext, _ k: Double, _ style: Int, _ t: Double, walking: Bool = true) {
        let d = Pen(g: g, k: k), c = dolls[style % dolls.count], bob = walking ? abs(sin(t * 6 + Double(style))) * 0.08 : 0
        shadow(g, k * 0.42)
        var b = Path()
        b.move(to: CGPoint(x: -0.36 * k, y: 0)); b.addLine(to: CGPoint(x: -0.26 * k, y: (-0.62 - bob) * k))
        b.addQuadCurve(to: CGPoint(x: 0.26 * k, y: (-0.62 - bob) * k), control: CGPoint(x: 0, y: (-0.86 - bob) * k))
        b.addLine(to: CGPoint(x: 0.36 * k, y: 0)); b.addQuadCurve(to: CGPoint(x: -0.36 * k, y: 0), control: CGPoint(x: 0, y: 0.1 * k))
        g.fill(b, with: .color(vc(c)))
        d.r(-0.33, -0.3 - bob * 0.5, 0.66, 0.1, 0.03, vmix(c, 0xffffff, 0.45))
        d.e(0, -0.98 - bob, 0.3, 0.3, vc(0xf3dcb8))
        switch style % 4 {
        case 0: d.dome(0, -1.08 - bob, 0.31, 0.24, vc(0x6b4a34))
        case 1: d.dome(0, -1.1 - bob, 0.32, 0.26, vc(0x2f3b55)); d.e(0, -1.36 - bob, 0.09, 0.09, vc(0x2f3b55))
        case 2: d.dome(0, -1.12 - bob, 0.34, 0.22, vmix(c, 0x2f3b55, 0.3)); d.r(-0.42, -1.15 - bob, 0.84, 0.07, 0.03, vmix(c, 0x2f3b55, 0.3))
        default: d.dome(0, -1.08 - bob, 0.31, 0.24, vc(0xc98a4a)); for s in [-1.0, 1.0] { d.e(s * 0.3, -0.95 - bob, 0.09, 0.12, vc(0xc98a4a)) }
        }
        for s in [-1.0, 1.0] { d.e(s * 0.11, -0.96 - bob, 0.035, 0.045, .ink); d.e(s * 0.19, -0.87 - bob, 0.06, 0.04, vc(0xe9867a, 0.5)) }
    }
    static func cottage(_ g: GraphicsContext, _ k: Double, _ style: Int, _ lit: Bool, _ t: Double) {
        let roofs: [UInt32] = [0xe8604a, 0x4fa3dc, 0xf5c93a, 0x4fb8a0, 0x9a7fd0, 0xf2a6b8, 0x5a6fa8]
        let d = Pen(g: g, k: k), r = roofs[style % roofs.count]
        shadow(g, k * 0.6)
        d.r(0.2, -1.12, 0.14, 0.34, 0.02, vmix(r, 0x2f3b55, 0.35))
        for j in 0..<3 { let f = (t * 0.25 + Double(j) / 3).truncatingRemainder(dividingBy: 1); d.e(0.27 + sin(f * 5 + Double(style)) * 0.06, -1.16 - f * 0.5, 0.06 + f * 0.08, 0.06 + f * 0.08, vc(0xffffff, 0.55 * (1 - f))) }
        d.r(-0.48, -0.6, 0.96, 0.6, 0.04, vc(0xfbf6ea)); d.r(-0.48, -0.12, 0.96, 0.12, 0.03, vmix(0xfbf6ea, r, 0.25))
        d.p([(-0.62, -0.56), (0, -1.08), (0.62, -0.56)], vc(r)); d.p([(-0.62, -0.56), (0, -1.08), (-0.3, -0.56)], vmix(r, 0xffffff, 0.22))
        d.r(-0.1, -0.36, 0.2, 0.36, 0.1, vc(0x8a6238)); d.e(0.05, -0.17, 0.02, 0.02, vc(0xf5c93a))
        for s in [-1.0, 1.0] { d.r(s * 0.3 - 0.08, -0.42, 0.16, 0.16, 0.03, lit ? vc(0xffe08a) : vc(0x9fd0e8)) }
        d.e(0, -0.7, 0.07, 0.07, lit ? vc(0xffe08a) : vc(0xfbf6ea))
    }
    static func cloud(_ g: GraphicsContext, _ k: Double, _ c: Color = vc(0xfffdf6)) {
        let d = Pen(g: g, k: k)
        d.e(-0.42, -0.2, 0.32, 0.22, c); d.e(0.0, -0.34, 0.4, 0.32, c); d.e(0.44, -0.2, 0.34, 0.24, c); d.r(-0.6, -0.22, 1.2, 0.22, 0.11, c)
    }
    static func rock(_ g: GraphicsContext, _ k: Double) {
        let d = Pen(g: g, k: k)
        shadow(g, k * 0.5, 0.08)
        d.e(0, -0.2, 0.44, 0.24, vc(0xb8b3ab)); d.e(-0.12, -0.28, 0.24, 0.14, vc(0xd0cbc3)); d.e(0.26, -0.12, 0.18, 0.12, vc(0xa39e96))
    }
    /// 말뚝 울타리(길이 k, 가운데가 원점)
    static func fence(_ g: GraphicsContext, _ k: Double, _ style: Int) {
        let cs: [UInt32] = [0xfbf6ea, 0xc99a62, 0xf9c9d4, 0x7f8fc0]
        let c = vc(cs[style % cs.count]), n = max(3, Int(k / 9)), d = Pen(g: g, k: 1)
        d.r(-k / 2, -9, k, 2.4, 1, c); d.r(-k / 2, -4.5, k, 2.4, 1, c)
        for i in 0...n { let x = -k / 2 + k * Double(i) / Double(n); d.r(x - 1.6, -12, 3.2, 12, 1, c); d.p([(x - 1.6, -12), (x, -14.5), (x + 1.6, -12)], c) }
    }
    /// 줄에 매단 세모 깃발(화면 좌표의 두 끝)
    static func bunting(_ v: V, _ a: (Double, Double), _ b: (Double, Double), sag: Double = 14, colors: [UInt32] = [0xe8604a, 0xf5c93a, 0x4fa3dc, 0x4fb8a0, 0xf2a6b8], n: Int = 9, ay: Int = 0) {
        let p0 = CGPoint(x: v.st.x(a.0), y: v.st.y(a.1, ay)), p1 = CGPoint(x: v.st.x(b.0), y: v.st.y(b.1, ay)), u = v.st.u
        let c = CGPoint(x: (p0.x + p1.x) / 2, y: (p0.y + p1.y) / 2 + sag * u * 2)
        var line = Path(); line.move(to: p0); line.addQuadCurve(to: p1, control: c)
        v.g.stroke(line, with: .color(vc(0x8a6238, 0.7)), lineWidth: 1.2 * u)
        for i in 0..<n {
            let f = (Double(i) + 0.5) / Double(n), m = 1 - f
            let x = m * m * p0.x + 2 * m * f * c.x + f * f * p1.x, y = m * m * p0.y + 2 * m * f * c.y + f * f * p1.y
            var g = v.g; g.translateBy(x: x, y: y); g.rotate(by: .radians(sin(v.t * 2 + Double(i)) * 0.14))
            g.fill(Pen(g: g, k: u).path([(-4.5, 0), (4.5, 0), (0, 10)]), with: .color(vc(colors[i % colors.count])))
        }
    }
    /// 날갯짓하는 먼 새
    static func birds(_ v: V, n: Int, y: Double, speed: Double = 20) {
        let u = v.st.u
        for i in 0..<n {
            let bx = (v.t * speed + Double(i) * 90).truncatingRemainder(dividingBy: v.st.W + 160) - 80, by = v.st.y(y) + Double(i) * 16 * u + sin(v.t * 1.3 + Double(i)) * 6
            let flap = sin(v.t * 9 + Double(i) * 1.4) * 5 * u
            var w = Path()
            w.move(to: CGPoint(x: bx - 8 * u, y: by - flap)); w.addQuadCurve(to: CGPoint(x: bx, y: by), control: CGPoint(x: bx - 4 * u, y: by - 5 * u - flap))
            w.addQuadCurve(to: CGPoint(x: bx + 8 * u, y: by - flap), control: CGPoint(x: bx + 4 * u, y: by - 5 * u - flap))
            v.g.stroke(w, with: .color(v.night ? vc(0xfff3c4, 0.5) : vc(0x2f3b55, 0.5)), style: StrokeStyle(lineWidth: 1.8 * u, lineCap: .round, lineJoin: .round))
        }
    }
    /// 천천히 흘러가는 구름 몇 장
    static func clouds(_ v: V, _ rows: [(Double, Double, Double)], _ c: Color = vc(0xfffdf6)) {
        for (i, r) in rows.enumerated() {
            let x = (v.t * r.2 + Double(i) * v.st.W * 0.47 + 60).truncatingRemainder(dividingBy: v.st.W + 260) - 130
            var g = v.g; g.translateBy(x: x, y: v.st.y(r.0)); g.scaleBy(x: v.st.u, y: v.st.u)
            cloud(g, r.1, c)
        }
    }
    /// 길을 오가는 주민들
    static func walkers(_ v: V, _ path: Path, _ lay: VLayout, styles: [Int], k: Double = 15, speed: Double = 0.035, seed: Double = 0) {
        var list: [(CGPoint, Int, Bool)] = []
        for (i, s) in styles.enumerated() {
            let ph = v.t * (speed + Double(i) * 0.009) + Double(i) * 2.3 + seed
            let (p, _) = v.along(path, 0.5 + 0.46 * sin(ph))
            list.append((p, s, cos(ph) < 0))
        }
        for (p, s, back) in list.sorted(by: { $0.0.y < $1.0.y }) {
            var g = v.on(p, v.depth(Double(p.y), lay.hz)); if back { g.scaleBy(x: -1, y: 1) }
            peg(g, k, s, v.t)
        }
    }
    /// 반짝이는 물결 줄
    static func shimmer(_ v: V, _ pts: [(Double, Double)], _ c: Color = vc(0xffffff, 0.6)) {
        for (i, p) in pts.enumerated() {
            let w = 9 + 5 * sin(v.t * 1.4 + Double(i) * 1.7), g = v.at(p.0 + sin(v.t * 0.5 + Double(i)) * 4, p.1)
            g.fill(Path(roundedRect: CGRect(x: -w, y: -1.2, width: w * 2, height: 2.4), cornerRadius: 1.2), with: .color(c))
        }
    }

    /// 바깥 풍경: 하늘, 먼 능선 둘, 땅 띠 셋
    static func outdoor(_ v: V, _ lay: VLayout, sky: (UInt32, UInt32), far: (UInt32, UInt32), ground: (UInt32, UInt32, UInt32), seed: Double = 0, farH: Double = 1) {
        let st = v.st, hz = lay.hz, span = st.bottom - hz
        v.sky(sky.0, sky.1, to: hz)
        func wave(_ base: Double, _ amp: Double, _ step: Double, _ s: Double) -> [(Double, Double)] {
            var pts: [(Double, Double)] = []; var x = floor((st.left - 60) / step) * step
            while x <= st.right + step + 60 { pts.append((x, base - amp * (0.5 + 0.5 * sin(x / step * 1.9 + s)))); x += step }
            return pts
        }
        v.ridge(wave(hz - 26 * farH, 62 * farH, 120, seed), vc(far.0))
        v.ridge(wave(hz - 6 * farH, 40 * farH, 86, seed + 2.2), vc(far.1))
        v.ridge(wave(hz + 8, 14, 150, seed + 1), vc(ground.0))
        v.ridge(wave(hz + span * 0.36, 22, 210, seed + 3), vc(ground.1))
        v.ridge(wave(hz + span * 0.72, 24, 260, seed + 5), vc(ground.2))
    }
    /// 길: 가장자리 + 바닥 + (있으면) 가운데 점선
    static func road(_ v: V, _ p: Path, w: Double = 20, edge: Color, fill: Color, dash: Color? = nil, dots: Bool = false) {
        if dots {
            v.g.stroke(p, with: .color(edge), style: StrokeStyle(lineWidth: (w * 0.62 + 2) * v.st.u, lineCap: .round, dash: [0.1, w * 1.05 * v.st.u]))
            v.g.stroke(p.offsetBy(dx: 0, dy: -1.6 * v.st.u), with: .color(fill), style: StrokeStyle(lineWidth: w * 0.62 * v.st.u, lineCap: .round, dash: [0.1, w * 1.05 * v.st.u]))
            return
        }
        v.stroke(p.offsetBy(dx: 0, dy: 2 * v.st.u), edge, w + 1); v.stroke(p, fill, w)
        if let d = dash { v.stroke(p, d, 1.8, dash: [7, 9]) }
    }
    /// 부드러운 덩어리(연못·모래밭·광장)
    static func blob(_ v: V, _ pts: [(Double, Double)], fill: Color, rim: Color? = nil, rimW: Double = 6, lift: Double = 0) {
        let p = v.smooth(pts, closed: true)
        if lift != 0 { v.g.fill(p.offsetBy(dx: 0, dy: lift * v.st.u), with: .color(rim ?? fill)) }
        else if let r = rim { v.stroke(p, r, rimW * 2) }
        v.g.fill(p, with: .color(fill))
    }
    /// 가운데와 반지름으로 만드는 둥근 덩어리 점들
    static func round(_ c: (Double, Double), _ rx: Double, _ ry: Double, wob: Double = 0.06, seed: Double = 0) -> [(Double, Double)] {
        (0..<10).map { i in let a = Double(i) / 10 * TAU, k = 1 + wob * sin(Double(i) * 2.4 + seed); return (c.0 + cos(a) * rx * k, c.1 + sin(a) * ry * k) }
    }

    /// 풍경에 놓인 것 하나를 그린다
    static func draw(_ v: V, _ p: VProp, _ id: Int, _ theme: VTheme) {
        var g = v.at(p.x, p.y, 1, ay: p.ay)
        let w = v.wob(id)
        if w != 0 { g.scaleBy(x: 1 + w * 0.1, y: 1 - w * 0.13) }
        if p.flip { g.scaleBy(x: -1, y: 1) }
        switch p.kind {
        case .thing(let kind):
            if !kind.floats { shadow(g, p.k * 0.8) }
            Things.draw(g, kind, k: p.k, a: v.a(id), on: v.lit(id), t: v.t + p.x * 0.1)
        case .tree(let s): tree(g, p.k, s, v.t + p.x)
        case .pine(let s): pine(g, p.k, s, v.t)
        case .bush(let s): bush(g, p.k, s)
        case .flower(let s): flower(g, p.k, s, v.t + p.x)
        case .tuft(let s): tuft(g, p.k, s)
        case .lamp: lamp(g, p.k, v.lit(id), v.t)
        case .peg(let s): g.translateBy(x: 0, y: -abs(w) * p.k * 0.5); peg(g, p.k, s, v.t, walking: false)
        case .cottage(let s): cottage(g, p.k, s, v.lit(id), v.t)
        case .cloud: g.translateBy(x: sin(v.t * 0.3 + p.x) * 6, y: 0); cloud(g, p.k)
        case .rock: rock(g, p.k)
        case .fence(let s): fence(g, p.k, s)
        case .mark(let m): theme.mark(v, m, g, p.k, id)
        }
    }
}

// MARK: - 놀이 받침(아이콘 칸 100×100 눈금, 땅은 y≈86)

enum VBaseArt {
    private static func awning(_ d: Pen, _ x0: Double, _ x1: Double, _ y: Double, _ h: Double, _ a: Color, _ b: Color, n: Int = 6) {
        let w = (x1 - x0) / Double(n)
        for i in 0..<n {
            let x = x0 + w * Double(i), c = i % 2 == 0 ? a : b
            d.p([(x + w * 0.12, y), (x + w * 0.88 + w * 0.12, y), (x + w, y + h), (x, y + h)], c)
            d.e(x + w / 2, y + h, w / 2, w * 0.36, c)
        }
    }
    /// 아이콘 뒤에 깔리는 것
    static func back(_ g: GraphicsContext, _ b: VBase, _ t: Double, _ night: Bool) {
        let d = Pen(g: g, k: 1)
        let A = vc(b.a), B = vc(b.b), Ad = vmix(b.a, 0x2f3b55, 0.25), Al = vmix(b.a, 0xffffff, 0.35), cream = vc(0xfbf3e2)
        let wood = vc(0xe6c48f), woodD = vc(0xc99a62)
        d.e(50, 93, 58, 12, vc(0x2f3b55, 0.1))
        switch b.kind {
        case .mat:
            d.e(50, 88.6, 57, 13.6, Ad); d.e(50, 86.4, 57, 13, A); d.e(50, 86.4, 48, 10.4, B); d.e(50, 86.4, 42.5, 8.8, A)
            if b.v == 1 { for i in 0..<14 { let a = Double(i) / 14 * TAU; d.e(50 + cos(a) * 52, 86.4 + sin(a) * 11.6, 2.2, 1.6, B) } }
        case .block:
            d.r(-4, 88, 108, 20, 6, woodD); d.r(-4, 78, 108, 18, 6, wood); d.r(-4, 78, 108, 4, 2, vc(0xf3dcb0))
            d.e(16, 101, 4.4, 4.4, vc(0xe8604a)); d.p([(45, 105), (50, 96.5), (55, 105)], vc(0x4fa3dc)); d.r(79, 96.5, 8.6, 8.6, 1.5, vc(0x4fb8a0))
        case .table:
            d.e(50, 118, 26, 5, vc(0x2f3b55, 0.1))
            d.r(45, 94, 10, 22, 3, woodD); d.e(50, 116, 20, 4.4, woodD)
            d.e(50, 90, 56, 13, Ad); d.e(50, 86.4, 56, 12.6, A); d.e(50, 86.4, 47, 9.8, Al)
            for i in 0..<9 { d.e(4 + Double(i) * 11.5, 96.4 - abs(Double(i) - 4) * 1.1, 5.6, 4.4, i % 2 == 0 ? A : B) }
        case .cloud:
            let c = night ? vc(0xdfe6f7) : vc(0xffffff)
            d.e(50, 99, 50, 6, vc(0x2f3b55, 0.07))
            for (x, y, rx, ry) in [(12.0, 90.0, 17.0, 11.0), (36, 94, 22, 12), (64, 94, 22, 12), (88, 90, 17, 11)] { d.e(x, y, rx, ry, vmix(b.a, 0xffffff, 0.55)) }
            d.e(50, 86, 52, 10.5, c); d.e(20, 84, 16, 8, c); d.e(80, 84, 16, 8, c)
        case .pen:
            d.e(50, 88.6, 57, 13.4, Ad); d.e(50, 86.4, 57, 12.8, A)
            for i in 0..<5 { d.e(14 + Double(i) * 18, 86.4, 5, 2.6, B) }
            for i in 0...8 { d.r(1 + Double(i) * 12 - 1.5, 52, 3, 30, 1.5, vc(0xffffff, 0.75)) }
            d.r(-3, 48, 106, 6, 3, B); d.r(-3, 76, 106, 4, 2, vc(0xffffff, 0.75))
            for x in [-3.0, 103] { d.r(x - 2.5, 46, 5, 42, 2.5, B); d.e(x, 44, 4.4, 4.4, vc(0xf5c93a)) }
        case .plot:
            d.e(50, 88.4, 57, 13.6, Ad); d.e(50, 86.2, 57, 13, A); d.e(38, 83.5, 30, 5, vmix(b.a, 0xffffff, 0.18))
            if b.v == 1 { var f = g; f.translateBy(x: 50, y: 80); VKit.fence(f, 104, 0) }
        case .booth:
            d.r(-6, 86, 112, 20, 5, woodD); d.r(-6, 80, 112, 14, 5, wood)
            for i in 0..<7 { d.r(-4 + Double(i) * 16, 95, 12, 9, 2, i % 2 == 0 ? A : B) }
            d.r(-1, 8, 5, 76, 2, cream); d.r(96, 8, 5, 76, 2, cream)
            d.r(2, 12, 96, 70, 6, vmix(b.a, 0xffffff, 0.74))
            d.r(-8, -6, 116, 10, 4, Ad); awning(d, -8, 108, 2, 11, A, B, n: 7)
        case .house:
            d.r(-7, 84, 114, 12, 5, vc(0xd9d3c8)); d.r(-7, 84, 114, 4, 2, vc(0xebe6dc))
            d.r(64, -30, 12, 26, 2, Ad)
            for j in 0..<3 { let f = (t * 0.22 + Double(j) / 3).truncatingRemainder(dividingBy: 1); d.e(70 + sin(f * 5) * 4, -34 - f * 26, 4 + f * 5, 4 + f * 5, vc(0xffffff, 0.6 * (1 - f))) }
            d.r(-2, 10, 104, 78, 5, B)
            var room = g; room.clip(to: Path(CGRect(x: 0, y: 0, width: 100, height: 88)))
            room.fill(Path(roundedRect: CGRect(x: 7, y: 20, width: 86, height: 80), cornerRadius: 26), with: .color(vmix(b.a, 0xffffff, 0.72)))
            d.p([(-12, 14), (50, -30), (112, 14)], A); d.p([(-12, 14), (50, -30), (22, 14)], Al)
            d.r(-13, 10, 126, 7, 3.5, Ad)
            d.e(50, -6, 6.5, 6.5, vc(0xfffaf0))
        case .tent:
            d.e(50, 88.6, 60, 13.6, vmix(b.b, 0x2f3b55, 0.2)); d.e(50, 86.4, 60, 13, vmix(b.b, 0xffffff, 0.2))
            d.r(0, 20, 100, 66, 4, vmix(b.a, 0xffffff, 0.76))
            for s in [-1.0, 1.0] { d.p([(50 + s * 52, 22), (50 + s * 30, 22), (50 + s * 44, 52), (50 + s * 54, 88), (50 + s * 58, 88)], A) }
            let n = 7, w = 120.0 / Double(n)
            for i in 0..<n {
                let x0 = -10 + w * Double(i), x1 = x0 + w, c = i % 2 == 0 ? A : B
                d.p([(50 + (x0 - 50) * 0.06, -22), (50 + (x1 - 50) * 0.06, -22), (x1, 20), (x0, 20)], c); d.e((x0 + x1) / 2, 20, w / 2, 5.5, c)
            }
            d.r(49, -38, 2, 18, 1, vc(0x8a6238)); d.p([(51, -38), (66 + sin(t * 3) * 2, -34), (51, -29)], vc(0xe8604a))
        case .deck:
            d.p([(0, 78), (100, 78), (108, 94), (-8, 94)], wood); d.r(-8, 94, 116, 10, 3, woodD)
            for i in 1..<6 { let f = Double(i) / 6; d.l([(f * 100, 78), (-8 + f * 116, 94)], vc(0xc99a62, 0.6), 0.8) }
            for x in [-5.0, 105] { d.r(x - 1.6, 0, 3.2, 96, 1.6, cream); d.e(x, -1, 3.4, 3.4, A) }
            for i in 0..<6 {
                let f = (Double(i) + 0.5) / 6, x = -5 + 110 * f, y = 2 + sin(f * .pi) * 9
                d.p([(x - 5, y), (x + 5, y), (x, y + 10 + sin(t * 2 + Double(i)) * 0.8)], [A, B, vc(0xfbf3e2)][i % 3])
            }
        case .island:
            d.e(50, 91, 66, 16, vc(0xffffff, 0.3)); d.e(50, 90, 60, 14, vc(0xffffff, 0.35))
            d.e(50, 88.4, 56, 13, vc(0xf3dfae)); d.e(50, 85.4, 49, 10.6, A); d.e(38, 83, 26, 4.4, vmix(b.a, 0xffffff, 0.2))
        case .pier:
            for x in [0.0, 100] { d.r(x - 3, 86, 6, 26, 2, vc(0x9a7a54)); d.e(x, 112, 9, 2.6, vc(0xffffff, 0.45)) }
            d.p([(2, 78), (98, 78), (108, 95), (-8, 95)], wood); d.r(-8, 95, 116, 6, 2, woodD)
            for i in 1..<7 { let f = Double(i) / 7; d.l([(2 + f * 96, 78), (-8 + f * 116, 95)], vc(0xc99a62, 0.6), 0.8) }
            for x in [-6.0, 106] { d.r(x - 2.5, 66, 5, 30, 2, vc(0x9a7a54)); d.e(x, 65, 3.6, 3.6, cream) }
            d.e(106, 84, 7, 7, vc(0xe8604a)); d.e(106, 84, 3.4, 3.4, vc(0xfbf6ea))
        case .beach:
            d.e(50, 88.6, 58, 13.4, vc(0xe3c98c)); d.e(50, 86.4, 58, 12.8, vc(0xf6e6b8)); d.e(36, 84, 26, 4.4, vc(0xfdf3d4))
            let p = Pen(g: g, k: 1).turned(96, 86, 0.14)
            p.r(-1.3, -88, 2.6, 88, 1.3, vc(0x9a7a54))
            p.dome(0, -72, 38, 22, A); p.dome(0, -72, 23, 22, B); p.dome(0, -72, 8, 22, A); p.e(0, -95, 2.6, 2.6, vc(0xf5c93a))
        case .shell:
            d.dome(50, 88, 56, 104, A); d.dome(50, 88, 47, 90, Al); d.dome(50, 88, 38, 75, A); d.dome(50, 88, 29, 59, Al)
            d.r(-8, 86, 116, 16, 5, Ad); d.e(50, 86.4, 58, 12.6, cream)
            for i in 0..<8 { d.e(-1 + Double(i) * 14.6, 100.5, 7.3, 4.6, i % 2 == 0 ? B : cream) }
            Pen(g: g, k: 1).star(50, -20, 7, vc(0xf5c93a), sin(t) * 0.2)
        case .plaza:
            d.e(50, 89, 58, 13.8, vmix(b.a, 0x10182f, 0.35)); d.e(50, 86.6, 58, 13.2, A)
            for (i, q) in [(18.0, 84.0), (36, 80), (58, 79), (80, 83), (26, 92), (50, 94), (74, 92), (50, 86)].enumerated() { d.e(q.0, q.1, 8, 2.6, vmix(b.a, 0xffffff, i % 2 == 0 ? 0.14 : 0.07)) }
            d.e(50, 86, 46, 9.6, vc(0xffe08a, 0.16))
            for x in [-5.0, 105] {
                d.e(x, 48, 15, 15, vc(0xffe08a, 0.16 + 0.04 * sin(t * 2 + x))); d.r(x - 1.5, 52, 3, 38, 1.5, vc(0x1f2a4d))
                d.r(x - 4.5, 40, 9, 12, 3, vc(0xffd978)); d.p([(x - 6, 41), (x, 34), (x + 6, 41)], vc(0x1f2a4d))
            }
        case .knoll:
            var p = Path()
            p.move(to: CGPoint(x: -22, y: 106)); p.addCurve(to: CGPoint(x: 50, y: 76), control1: CGPoint(x: -4, y: 84), control2: CGPoint(x: 22, y: 76))
            p.addCurve(to: CGPoint(x: 122, y: 106), control1: CGPoint(x: 78, y: 76), control2: CGPoint(x: 104, y: 84)); p.closeSubpath()
            g.fill(p, with: .color(A)); d.e(40, 84, 30, 4.6, Al)
            for (i, q) in [(-6.0, 100.0), (14, 96), (92, 97), (108, 101)].enumerated() { d.e(q.0, q.1, 2.4, 2.4, [B, cream][i % 2]) }
        case .shelf:
            d.r(-8, 2, 116, 100, 7, woodD); d.r(-3, 7, 106, 80, 5, vmix(b.a, 0xffffff, 0.72))
            d.r(-8, 84, 116, 8, 3, wood); d.r(-8, 92, 116, 10, 3, woodD)
            d.r(-8, -4, 116, 10, 4, A); d.r(-8, 2, 116, 3, 1.5, Ad)
        }
    }
    /// 아이콘 앞에 살짝 걸치는 것(풀잎, 꽃, 물결)
    static func front(_ g: GraphicsContext, _ b: VBase, _ t: Double, _ night: Bool) {
        let d = Pen(g: g, k: 1)
        switch b.kind {
        case .plot:
            for (x, s) in [(-2.0, 0), (104.0, 2)] { var f = g; f.translateBy(x: x, y: 95); VKit.tuft(f, 16, 0); VKit.flower(f, 15, s + b.v, t) }
            var f = g; f.translateBy(x: 14, y: 99); VKit.flower(f, 12, 1, t + 2)
        case .island:
            for (i, x) in [-8.0, 106].enumerated() { var f = g; f.translateBy(x: x, y: 94); VKit.tuft(f, 20 - Double(i) * 4, 1) }
            d.e(50 + sin(t * 1.2) * 3, 102, 20, 1.6, vc(0xffffff, 0.5))
        case .knoll:
            for (i, x) in [2.0, 96].enumerated() { var f = g; f.translateBy(x: x, y: 97); VKit.tuft(f, 15, 5); if !night { VKit.flower(f, 13, i * 2, t) } }
            if night { for i in 0..<3 { let a = t * 0.8 + Double(i) * 2.1; d.e(50 + cos(a) * 54, 60 + sin(a * 1.3) * 18, 1.8, 1.8, vc(0xfff3a0, 0.5 + 0.5 * sin(t * 3 + Double(i)))) } }
        case .cloud:
            if b.v == 1 { for (i, x) in [4.0, 96].enumerated() { Pen(g: g, k: 1).star(x, 78 + sin(t * 2 + Double(i)) * 2, 5, vc(0xf5c93a), t * 0.5) } }
        case .booth, .shelf:
            d.r(-8, 84, 116, 3, 1.5, vc(0xffffff, 0.25))
        default: break
        }
    }
    /// 받침과 아이콘을 함께(아이콘 칸 눈금으로) 그린다
    static func paint(_ g: GraphicsContext, _ b: VBase, icon: (GraphicsContext, Double) -> Void, t: Double, night: Bool) {
        back(g, b, t, night)
        g.volume(CGRect(x: 0, y: 0, width: 100, height: 100)) { icon($0, t) }
        front(g, b, t, night)
    }
}

// MARK: - 마을 고르기와 그리기

enum VillageArt {
    static let themes: [VTheme] = [ToyRoomArt.theme, NurseryArt.theme, SchoolArt.theme, SoundArt.theme, BayArt.theme, CareArt.theme, FairArt.theme, NightArt.theme, MarketArt.theme, ToyShopArt.theme, ConcertArt.theme]

    /// 마을마다 땅 빛깔(themes 와 같은 차례). 화면을 돌리는 동안 그림이 닿지 않는 자리를 이 빛깔로 메운다
    static let grounds: [UInt32] = [0xf0d5a4, 0xf5b9c7, 0xa6dca6, 0xbda9e6, 0x97d4e8, 0xa9dea9, 0xf5cf5e, 0x3d5092, 0xf4d2a8, 0xc2e8dc, 0xffe7ae]
    static func ground(_ index: Int) -> UInt32 { grounds[((index % grounds.count) + grounds.count) % grounds.count] }
    static func theme(_ index: Int) -> VTheme { themes[((index % themes.count) + themes.count) % themes.count] }
    static func layout(_ index: Int, _ st: VStage) -> VLayout { let th = theme(index); return th.layouts[min(st.kind, th.layouts.count - 1)] }

    /// 놀이 뒤에 깔리는 풍경 전부
    static func back(_ ctx: GraphicsContext, _ st: VStage, _ t: Double, _ index: Int, used: Int, life: VillageLife?) {
        let th = theme(index), lay = layout(index, st)
        let v = V(g: ctx, st: st, t: t, life: life, night: th.night, used: used)
        th.land(v, lay)
        for a in lay.areas { th.area(v, a) }
        let paths = lay.paths.map { v.smooth($0.pts, closed: $0.closed) }
        for (i, p) in lay.paths.enumerated() { th.path(v, p, paths[i]) }
        th.live(v, lay, paths)   // 주민·탈것은 길 위에, 나무와 집보다 먼저(뒤에) 그린다
        // 멀리 있는 것부터
        var order: [(Double, Int)] = lay.props.enumerated().filter { !$0.element.front }.map { ($0.element.y, $0.offset) }
        for i in used..<max(used, lay.spots.count) { order.append((lay.spots[i].y + lay.spots[i].s * 0.36, 1000 + i)) }
        for (_, i) in order.sorted(by: { $0.0 < $1.0 }) {
            if i >= 1000 {
                let sp = lay.spots[i - 1000]
                var g = v.at(sp.x, sp.y + sp.s * 0.36); let w = v.wob(i); g.scaleBy(x: 1 + w * 0.1, y: 1 - w * 0.13)
                th.mark(v, th.filler, g, sp.s * 0.8, i)
            } else { VKit.draw(v, lay.props[i], i, th) }
        }
    }
    /// 놀이 앞: 앞줄 풍경, 아직 안 해 본 놀이의 반짝임, 눌러서 튄 조각들
    static func front(_ ctx: GraphicsContext, _ st: VStage, _ t: Double, _ index: Int, fresh: [Bool], life: VillageLife?) {
        let th = theme(index), lay = layout(index, st)
        let v = V(g: ctx, st: st, t: t, life: life, night: th.night, used: fresh.count)
        for (i, p) in lay.props.enumerated() where p.front { VKit.draw(v, p, i, th) }
        for (i, f) in fresh.enumerated() where f && i < lay.spots.count {
            let sp = lay.spots[i], r = sp.s * 0.56
            for j in 0..<3 {
                let a = t * 0.9 + Double(j) * TAU / 3 + Double(i) * 1.7, tw = 0.5 + 0.5 * sin(t * 3.4 + Double(j) * 2 + Double(i))
                let g = v.at(sp.x + cos(a) * r * 0.95, sp.y - sp.s * 0.12 + sin(a) * r * 0.62)
                Pen(g: g, k: 4.5 + tw * 3.5).star(0, 0, 1, vc(0xffffff, 0.9), t * 0.6)
                Pen(g: g, k: 3.2 + tw * 2.6).star(0, 0, 1, vc(th.sparkle, 0.75 + 0.25 * tw), t * 0.6)
            }
        }
        life?.sparks.draw(ctx)
    }
}

/// 누르면 살짝 움츠렸다 튀는 놀이터
private struct VSpotStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.9 : 1, anchor: UnitPoint(x: 0.5, y: 0.78))
            .animation(.spring(response: 0.26, dampingFraction: 0.5), value: configuration.isPressed)
    }
}

/// 놀이 하나: 받침 위에 아이콘. 누르는 자리는 아이콘 칸(64pt 이상)이고 그림은 그보다 넓게 그린다.
struct VSpotView: View {
    let play: Play
    let spot: VSpot
    let st: VStage
    let t: Double
    let night: Bool
    var locked = false   // 아직 열리지 않은 장난감: 리본을 두르고 자물쇠를 단 선물로 보인다
    let action: () -> Void
    // 그림 칸은 아이콘 칸(0…100)의 -32…132 × -48…124
    static let ox = 32.0, oy = 48.0, fw = 164.0, fh = 172.0

    var body: some View {
        let s = spot.s * st.u, k = s / 100, hit = max(s, 64)
        Button(action: action) {
            Canvas { ctx, _ in
                var g = ctx
                g.scaleBy(x: k, y: k); g.translateBy(x: Self.ox, y: Self.oy)
                VBaseArt.paint(g, spot.base, icon: play.icon, t: t, night: night)
                if locked { Gift.locked(g, t) }
            }
            .frame(width: Self.fw * k, height: Self.fh * k)
            .contentShape(Path(CGRect(x: (Self.ox + 50) * k - hit / 2, y: (Self.oy + 50) * k - hit / 2, width: hit, height: hit)))
        }
        .buttonStyle(VSpotStyle())
        .tumbling()
        .position(x: st.x(spot.x) + (Self.fw / 2 - Self.ox - 50) * k, y: st.y(spot.y) + (Self.fh / 2 - Self.oy - 50) * k)
        .accessibilityLabel(LocalizedStringKey(play.name))
    }
}

// 배치를 짧게 적기 위한 줄임
func sp(_ x: Double, _ y: Double, _ s: Double, _ b: VBase) -> VSpot { VSpot(x, y, s, b) }
func pr(_ k: VPK, _ x: Double, _ y: Double, _ size: Double, flip: Bool = false) -> VProp { VProp(k, x, y, size, flip: flip) }
/// 화면 아래 가장자리에 걸치는 앞줄
func prf(_ k: VPK, _ x: Double, _ y: Double, _ size: Double, flip: Bool = false) -> VProp { VProp(k, x, y, size, flip: flip, front: true, ay: 1) }
