import SwiftUI

private func C(_ h: UInt32, _ o: Double = 1) -> Color { Color(hex: h, opacity: o) }

// 우리 집(RoutineToy)의 그림: 아기 곰(아홉 가지 일에서 늘 같은 얼굴), 방과 가구, 쟁반 위 도구와 물건.
// 색종이를 오려 붙인 결: 둥근 납작한 면, 아래쪽에 한 톤 어두운 면을 살짝 받쳐 두 톤으로.

extension Pen {
    /// 점들을 둥글게 이은 닫힌 덩어리(흙 자국·거품·머리털)
    func blobPath(_ pts: [(Double, Double)]) -> Path {
        var p = Path()
        let n = pts.count
        guard n > 2 else { return p }
        func m(_ a: (Double, Double), _ b: (Double, Double)) -> CGPoint { CGPoint(x: (a.0 + b.0) / 2 * k, y: (a.1 + b.1) / 2 * k) }
        p.move(to: m(pts[n - 1], pts[0]))
        for i in 0..<n { p.addQuadCurve(to: m(pts[i], pts[(i + 1) % n]), control: CGPoint(x: pts[i].0 * k, y: pts[i].1 * k)) }
        p.closeSubpath()
        return p
    }
    func blob(_ pts: [(Double, Double)], _ c: Color) { g.fill(blobPath(pts), with: .color(c)) }
    /// 휘어진 선 한 가닥
    func q(_ a: (Double, Double), _ ctl: (Double, Double), _ b: (Double, Double), _ c: Color, _ w: Double) {
        var p = Path()
        p.move(to: CGPoint(x: a.0 * k, y: a.1 * k)); p.addQuadCurve(to: CGPoint(x: b.0 * k, y: b.1 * k), control: CGPoint(x: ctl.0 * k, y: ctl.1 * k))
        g.stroke(p, with: .color(c), style: StrokeStyle(lineWidth: w * k, lineCap: .round))
    }
    func ellPath(_ x: Double, _ y: Double, _ rx: Double, _ ry: Double, _ rot: Double = 0) -> Path { ellipsePath(x * k, y * k, rx * k, ry * k, rot) }
    func rectPath(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ rad: Double = 0) -> Path {
        Path(roundedRect: CGRect(x: x * k, y: y * k, width: w * k, height: h * k), cornerRadius: rad * k)
    }
    /// 이 길 안에만 그려지는 붓
    func clipped(_ p: Path) -> Pen { var c = g; c.clip(to: p); return Pen(g: c, k: k) }
    func moved(_ x: Double, _ y: Double, _ s: Double = 1) -> Pen { var c = g; c.translateBy(x: x * k, y: y * k); return Pen(g: c, k: k * s) }
    func faded(_ o: Double) -> Pen { var c = g; c.opacity = o; return Pen(g: c, k: k) }
    /// 네 갈래 반짝이
    func twinkle(_ x: Double, _ y: Double, _ r: Double, _ c: Color, _ spin: Double = 0) {
        var pts: [(Double, Double)] = []
        for i in 0..<8 { let a = Double(i) * .pi / 4 + spin, rr = i % 2 == 0 ? r : r * 0.3; pts.append((x + cos(a) * rr, y + sin(a) * rr)) }
        blob(pts, c); p(pts, c)
    }
    /// 비누 거품 한 송이: 흰 방울 여럿 + 아래쪽 푸르스름한 그늘 + 반짝
    func foam(_ x: Double, _ y: Double, _ s: Double, _ seed: Double) {
        guard s > 0.01 else { return }
        let n = 5
        for j in 0..<n {
            let a = Double(j) * 1.257 + seed, rr = s * (0.62 + 0.3 * sin(seed * 3 + Double(j) * 2.1))
            e(x + cos(a) * s * 0.7, y + sin(a) * s * 0.5 + rr * 0.12, rr, rr, C(0xcfe4f2))
        }
        for j in 0..<n {
            let a = Double(j) * 1.257 + seed, rr = s * (0.62 + 0.3 * sin(seed * 3 + Double(j) * 2.1))
            e(x + cos(a) * s * 0.7, y + sin(a) * s * 0.5, rr, rr, .white)
        }
        e(x, y, s * 0.8, s * 0.7, .white)
        e(x - s * 0.3, y - s * 0.3, s * 0.22, s * 0.14, C(0xdff0fa), -0.5)
    }
    /// 떠다니는 비눗방울
    func bubble(_ x: Double, _ y: Double, _ r: Double, _ o: Double = 1) {
        e(x, y, r, r, C(0xffffff, 0.35 * o))
        g.stroke(ellPath(x, y, r, r), with: .color(C(0xffffff, 0.95 * o)), lineWidth: max(1, 0.12 * r * k))
        e(x - r * 0.35, y - r * 0.38, r * 0.26, r * 0.16, C(0xffffff, 0.95 * o), -0.6)
    }
    /// 진흙 자국: 잿빛 도는 흙색의 철퍽 자국 + 사방으로 튄 방울 + 젖은 윤기와 모래알(초콜릿처럼 보이지 않게)
    func mud(_ x: Double, _ y: Double, _ s: Double, _ seed: Double) {
        guard s > 0.01 else { return }
        let c = C(0x8f7d68), sh = C(0x6c5d4d), wet = C(0xa89a85), grit = C(0x5e5144, 0.75)
        var lobes: [(Double, Double, Double)] = [(0, 0, 1.0)]
        for j in 0..<5 { let a = seed * 3 + Double(j) * 1.26, r = 0.5 + 0.14 * sin(seed * 7 + Double(j) * 3); lobes.append((cos(a) * 0.72, sin(a) * 0.55, r)) }
        // 튄 방울: 가운데에서 바깥으로 길쭉하게, 멀수록 작게
        for j in 0..<7 {
            let a = seed * 2 + Double(j) * 0.93 + sin(seed * 5 + Double(j)) * 0.3, far = 1.45 + 0.75 * abs(sin(seed * 11 + Double(j) * 2.3)), r = s * (0.2 - 0.06 * (far - 1.45) / 0.75) * (j % 3 == 0 ? 1.2 : 0.8)
            let px = x + cos(a) * s * far, py = y + sin(a) * s * far * 0.82
            e(px, py + r * 0.3, r * 1.35, r * 0.8, sh, atan2(sin(a) * 0.82, cos(a))); e(px, py, r * 1.35, r * 0.8, c, atan2(sin(a) * 0.82, cos(a)))
            if j % 2 == 0 { e(px + cos(a) * r * 2.1, py + sin(a) * r * 1.8, r * 0.42, r * 0.36, c) }
            e(px - r * 0.3, py - r * 0.25, r * 0.4, r * 0.18, C(0xffffff, 0.5), -0.5)
        }
        for l in lobes { e(x + l.0 * s, y + l.1 * s + s * 0.09, l.2 * s, l.2 * s * 0.86, sh) }
        for l in lobes { e(x + l.0 * s, y + l.1 * s, l.2 * s, l.2 * s * 0.86, c) }
        e(x + s * 0.12, y + s * 0.1, s * 0.62, s * 0.4, wet, 0.2)                                  // 물기 어린 가운데
        for j in 0..<5 { let a = seed * 4 + Double(j) * 1.9, d = 0.25 + 0.5 * abs(sin(seed * 9 + Double(j))); e(x + cos(a) * s * d, y + sin(a) * s * d * 0.8, s * 0.055, s * 0.05, grit) }   // 모래알
        e(x - s * 0.34, y - s * 0.38, s * 0.36, s * 0.13, C(0xffffff, 0.6), -0.5); e(x + s * 0.08, y - s * 0.52, s * 0.09, s * 0.07, C(0xffffff, 0.6))
        e(x + s * 0.42, y + s * 0.28, s * 0.16, s * 0.07, C(0xffffff, 0.35), -0.4)
    }
    /// 작은 세균: 통통한 몸, 뿔 세 개, 심술 난 눈썹. 무섭지 않게 동글동글
    func germ(_ x: Double, _ y: Double, _ s: Double, _ c: Color, _ t: Double) {
        guard s > 0.01 else { return }
        let w = sin(t * 5) * s * 0.12, d = moved(x + w, y + abs(sin(t * 6)) * -s * 0.12, 1)
        for a in [-2.3, -1.57, -0.84, 0.3, 2.84] {
            d.l([(cos(a) * s * 0.8, sin(a) * s * 0.75), (cos(a) * s * 1.25, sin(a) * s * 1.2)], c, s * 0.2)
            d.e(cos(a) * s * 1.3, sin(a) * s * 1.25, s * 0.17, s * 0.17, c)
        }
        d.e(0, 0, s, s * 0.92, c); d.e(-s * 0.3, -s * 0.4, s * 0.3, s * 0.16, C(0xffffff, 0.3), -0.5)
        for sg in [-1.0, 1.0] {
            d.e(sg * s * 0.36, -s * 0.05, s * 0.2, s * 0.22, .white); d.e(sg * s * 0.33, 0, s * 0.1, s * 0.11, .ink)
            d.l([(sg * s * 0.62, -s * 0.42), (sg * s * 0.14, -s * 0.24)], .ink, s * 0.11)
        }
        d.q((-s * 0.26, s * 0.5), (0, s * 0.3), (s * 0.26, s * 0.5), .ink, s * 0.1)
    }
}

/// 곰의 표정
struct BearLook {
    /// 0 뜬 눈, 1 웃는 눈, 2 꼭 감은 눈(간지러워!), 3 감은 눈(깜빡·잠)
    var eyes = 0
    /// 0 미소, 1 활짝 웃음, 2 벌린 입(open 0…1), 3 그리지 않음
    var mouth = 0
    var open = 0.0
    /// 귀 쫑긋(-1…1), 눈썹(-1 걱정 … 1 신남), 볼 부풀리기(0…1)
    var ear = 0.0, brow = 0.0, puff = 0.0
    /// 눈길(-1…1)
    var look = CGPoint.zero
    /// 이 닦기: 주둥이를 크게, 눈과 코는 위로(입은 따로 그린다)
    var big = false
}

/// 아기 곰. 몸 놀이(BodyPlay)의 곰과 같은 색·같은 비례.
enum Bear {
    static let fur = C(0xa9764a), furD = C(0x8a5c38), tan = C(0xe6c79c), tanD = C(0xd0aa7c), dark = C(0x4a3a2e), pink = C(0xeeaa9c)

    /// 얼굴. 붓의 원점은 얼굴 한가운데, 단위는 얼굴 반지름.
    static func head(_ d: Pen, _ f: BearLook) {
        for s in [-1.0, 1.0] {
            let wg = f.ear * (s > 0 ? 1 : -0.5)
            let x = s * 0.72 + wg * 0.07, y = -0.66 - abs(wg) * 0.08
            d.e(x, y + 0.04, 0.34, 0.34, furD); d.e(x, y, 0.34, 0.325, fur); d.e(x, y + 0.03, 0.19, 0.18, pink)
        }
        d.e(0, 0.04, 1.0, 0.9, furD); d.e(0, 0, 1.0, 0.87, fur)
        let ey = f.big ? -0.42 : -0.17, ex = f.big ? 0.45 : 0.39, ny = f.big ? -0.14 : 0.1
        if f.puff > 0.01 { for s in [-1.0, 1.0] { d.e(s * 0.7, 0.34, 0.3 + 0.1 * f.puff, 0.27 + 0.07 * f.puff, fur) } }
        if f.big { d.e(0, 0.36, 0.82, 0.52, tanD); d.e(0, 0.33, 0.82, 0.52, tan) } else { d.e(0, 0.33, 0.47, 0.37, tanD); d.e(0, 0.3, 0.47, 0.36, tan) }
        for s in [-1.0, 1.0] { d.e(s * (f.big ? 0.8 : 0.68), ey + (f.big ? 0.22 : 0.3), 0.16, 0.1, C(0xe8604a, 0.32)) }
        // 눈
        let lx = Double(f.look.x) * 0.035, ly = Double(f.look.y) * 0.03
        for s in [-1.0, 1.0] {
            let x = s * ex
            switch f.eyes {
            case 1: d.q((x - 0.14, ey + 0.05), (x, ey - 0.2), (x + 0.14, ey + 0.05), dark, 0.065)
            case 2: d.l([(x + s * 0.13, ey - 0.1), (x - s * 0.08, ey), (x + s * 0.13, ey + 0.1)], dark, 0.065)
            case 3: d.q((x - 0.14, ey - 0.02), (x, ey + 0.14), (x + 0.14, ey - 0.02), dark, 0.06)
            default:
                d.e(x + lx, ey + ly, 0.13, 0.15, .ink)
                d.e(x + lx * 1.8 - 0.04, ey + ly * 1.8 - 0.06, 0.05, 0.05, .white); d.e(x + lx + 0.05, ey + ly + 0.06, 0.025, 0.025, C(0xffffff, 0.7))
            }
            // 눈썹
            let by = ey - 0.3 - max(0, f.brow) * 0.06, tilt = f.brow < 0 ? f.brow * 0.09 : 0
            d.q((x - s * 0.13, by + 0.035 + tilt), (x, by - 0.07 + tilt * 0.4), (x + s * 0.13, by + 0.035 - tilt * 0.6), furD, 0.05)
        }
        // 코
        d.e(0, ny, 0.15, 0.105, dark); d.e(-0.045, ny - 0.035, 0.045, 0.025, C(0xffffff, 0.55))
        guard !f.big else { return }
        let my = 0.38
        switch f.mouth {
        case 1:
            var m = Path()
            m.move(to: CGPoint(x: -0.2 * d.k, y: my * d.k)); m.addLine(to: CGPoint(x: 0.2 * d.k, y: my * d.k))
            m.addCurve(to: CGPoint(x: -0.2 * d.k, y: my * d.k), control1: CGPoint(x: 0.2 * d.k, y: (my + 0.3) * d.k), control2: CGPoint(x: -0.2 * d.k, y: (my + 0.3) * d.k))
            d.g.fill(m, with: .color(C(0x7a2f3a))); d.clipped(m).e(0, my + 0.24, 0.13, 0.1, C(0xf08a8a))
            d.g.stroke(m, with: .color(dark), style: StrokeStyle(lineWidth: 0.035 * d.k, lineJoin: .round))
        case 2:
            let o = clamp(f.open, 0, 1)
            let m = d.ellPath(0, my + 0.07, 0.13 + 0.07 * o, 0.035 + 0.17 * o)
            d.g.fill(m, with: .color(C(0x7a2f3a))); d.clipped(m).e(0, my + 0.07 + 0.17 * o, 0.12, 0.1 * o, C(0xf08a8a))
        case 3: break
        default:
            d.l([(0, ny + 0.1), (0, my - 0.02)], dark, 0.04)
            d.q((-0.16, my - 0.04), (-0.07, my + 0.1), (0, my - 0.02), dark, 0.045); d.q((0.16, my - 0.04), (0.07, my + 0.1), (0, my - 0.02), dark, 0.045)
        }
    }

    /// 탁자·세면대 뒤에 선 윗몸. 원점은 얼굴 한가운데(얼굴 단위).
    static func bust(_ d: Pen, breathe: Double = 1) {
        d.e(0, 1.68, 1.08 * breathe, 0.98, furD); d.e(0, 1.64, 1.08 * breathe, 0.98, fur)
        d.e(0, 1.82, 0.64 * breathe, 0.72, tan)
    }

    /// 우리 쪽으로 펴 보인 손바닥. 원점은 손바닥 가운데, 단위는 손 반지름.
    static func paw(_ d: Pen) {
        for (a, r) in [(-2.25, 0.3), (-1.8, 0.33), (-1.34, 0.33), (-0.89, 0.3)] {
            let x = cos(a) * 0.88, y = sin(a) * 0.86
            d.e(x, y + 0.03, r, r * 1.08, furD, a + .pi / 2); d.e(x, y, r, r * 1.05, fur, a + .pi / 2)
        }
        d.e(0, 0.05, 1.0, 0.96, furD); d.e(0, 0, 1.0, 0.94, fur)
        for a in [-2.25, -1.8, -1.34, -0.89] { d.e(cos(a) * 0.9, sin(a) * 0.9, 0.16, 0.19, pink, a + .pi / 2) }
        d.blob([(-0.55, 0.0), (-0.3, -0.34), (0, -0.2), (0.3, -0.34), (0.55, 0.0), (0.42, 0.5), (0, 0.6), (-0.42, 0.5)], pink)
        d.e(-0.2, -0.02, 0.16, 0.08, C(0xffffff, 0.25), -0.4)
    }

    /// 옷: 서 있는 곰(발밑 원점, 몸 놀이와 같은 단위)에 꼭 맞는 모양. 10 모자, 11 윗옷, 12 바지, 13 신발
    static func garment(_ d: Pen, _ kind: Int, arm: Double = 0.42) {
        switch kind {
        case 10:
            d.dome(0, -2.42, 0.47, 0.42, .coral); d.dome(0, -2.42, 0.16, 0.42, C(0xf28a70))
            d.r(-0.5, -2.5, 1.0, 0.13, 0.06, C(0xc94a38)); d.e(0.62, -2.42, 0.3, 0.085, C(0xc94a38)); d.e(0, -2.86, 0.09, 0.09, .cream)
        case 11:
            let body = d.ellPath(0, -0.92, 0.79, 0.83), c = d.clipped(d.rectPath(-1, -1.8, 2, 1.06))
            c.g.fill(body, with: .color(.sky))
            for y in [-1.34, -1.08, -0.84] { c.clipped(body).r(-1, y, 2, 0.09, 0, C(0xfbf6ea, 0.85)) }
            c.clipped(body).r(-1, -0.82, 2, 0.1, 0, C(0x3a86bd))
            d.blob([(-0.3, -1.76), (0.3, -1.76), (0.14, -1.5), (-0.14, -1.5)], C(0x3a86bd))
            d.star(0, -1.2, 0.17, .mustard)
        case 12:
            let body = d.ellPath(0, -0.92, 0.79, 0.83), c = d.clipped(d.rectPath(-1, -0.8, 2, 0.8))
            c.g.fill(body, with: .color(.sage))
            for s in [-1.0, 1.0] { d.r(s * 0.4 - 0.3, -0.5, 0.6, 0.26, 0.12, .sage); d.r(s * 0.4 - 0.3, -0.31, 0.6, 0.08, 0.04, C(0x3a9a84)) }
            c.clipped(body).r(-1, -0.8, 2, 0.09, 0, C(0x3a9a84)); d.e(0, -0.6, 0.045, 0.045, .mustard)
        case 14:   // 소매(팔 붓으로 그린다)
            d.r(-0.24, -0.08, 0.48, 0.56, 0.2, .sky); d.r(-0.24, 0.38, 0.48, 0.1, 0.04, C(0x3a86bd))
        default:
            for s in [-1.0, 1.0] {
                d.e(s * 0.44, -0.1, 0.38, 0.2, C(0xc94a38)); d.e(s * 0.44, -0.13, 0.38, 0.19, .coral); d.r(s * 0.44 - 0.36, -0.02, 0.72, 0.1, 0.05, .cream)
                for j in [-0.05, 0.05] { d.l([(s * 0.44 - 0.09, -0.22 + j), (s * 0.44 + 0.09, -0.22 + j)], .cream, 0.045) }
            }
        }
    }

    /// 우리를 보고 선 곰. 원점은 발밑, 단위는 몸 놀이의 k. worn: 입은 옷, arms: 양팔 벌린 각도, hop: 뛰어오르는 다리
    static func standing(_ d: Pen, _ f: BearLook, worn: Set<Int>, arm: Double = 0.42, breathe: Double = 1, tilt: Double = 0) {
        for s in [-1.0, 1.0] { d.e(s * 0.42, -0.12, 0.32, 0.18, furD); d.e(s * 0.42, -0.1, 0.17, 0.09, tan) }
        for s in [-1.0, 1.0] {
            let a = d.turned(s * 0.62, -1.4, s * -arm)
            a.e(0, 0.36, 0.2, 0.46, fur); a.e(0, 0.74, 0.19, 0.17, furD); a.e(0, 0.76, 0.1, 0.08, tan)
            if worn.contains(11) { garment(a, 14) }
        }
        d.e(0, -0.9, 0.76 * breathe, 0.8, furD); d.e(0, -0.93, 0.76 * breathe, 0.79, fur)
        d.e(0, -0.86, 0.47 * breathe, 0.5, tan); d.e(0, -0.62, 0.04, 0.03, furD)
        if worn.contains(12) { garment(d, 12) }
        if worn.contains(13) { garment(d, 13) }
        if worn.contains(11) { garment(d, 11) }
        let h = d.turned(0, -1.98, tilt)
        head(Pen(g: h.g, k: d.k * 0.7), f)
        if worn.contains(10) { garment(d.turned(0, -1.98, tilt).moved(0, 1.98), 10) }
    }

    /// 바닥에 앉은 곰(발바닥이 우리 쪽). 원점은 엉덩이 밑, clap 0…1 손뼉
    static func sitting(_ d: Pen, _ f: BearLook, clap: Double = 0, tilt: Double = 0) {
        d.e(0, -0.74, 0.74, 0.76, furD); d.e(0, -0.77, 0.74, 0.75, fur); d.e(0, -0.7, 0.46, 0.5, tan)
        for s in [-1.0, 1.0] {
            d.e(s * 0.56, -0.16, 0.3, 0.32, furD); d.e(s * 0.56, -0.19, 0.3, 0.31, fur); d.e(s * 0.56, -0.15, 0.17, 0.19, pink)
            for j in [-1.0, 0.0, 1.0] { d.e(s * 0.56 + j * 0.13, -0.42, 0.055, 0.06, pink) }
            let a = d.turned(s * 0.6, -1.2, s * (-0.5 + clap * 1.75))
            a.e(0, 0.3, 0.18, 0.4, fur); a.e(0, 0.64, 0.17, 0.16, furD); a.e(0, 0.66, 0.09, 0.07, tan)
        }
        head(Pen(g: d.turned(0, -1.8, tilt).g, k: d.k * 0.68), f)
    }
}

/// 방에 놓는 가구와 소품
enum Prop {
    /// 창문. 원점은 창 한가운데, 창 반폭이 1
    static func window(_ d: Pen, night: Bool, t: Double, curtain: Color? = nil) {
        d.r(-1.12, -1.3, 2.24, 2.6, 0.2, .white)
        let pane = d.rectPath(-0.96, -1.14, 1.92, 2.28, 0.1), c = d.clipped(pane)
        d.g.fill(pane, with: .color(night ? C(0x27335f) : C(0xa9daf0)))
        if night {
            let stars: [(Double, Double)] = [(-0.7, -0.8), (-0.3, 0.2), (0.1, -0.9), (-0.75, 0.6), (0.5, 0.7), (0.75, -0.2), (-0.1, 0.85)]
            for (i, s) in stars.enumerated() { c.twinkle(s.0, s.1, 0.09 + 0.04 * sin(t * 2 + Double(i) * 1.7), C(0xfff3c4)) }
            c.e(0.38, -0.5, 0.42, 0.42, C(0xfff0b8, 0.25)); c.e(0.38, -0.5, 0.32, 0.32, C(0xfff0b8)); c.e(0.52, -0.6, 0.27, 0.27, C(0x27335f))
        } else {
            c.e(0.45, -0.6, 0.3, 0.3, C(0xfff0b8))
            for (x, y, s) in [(-0.4 + sin(t * 0.2) * 0.15, -0.25, 0.3), (0.5 + sin(t * 0.15 + 2) * 0.15, 0.25, 0.24)] { c.e(x, y, s * 1.5, s * 0.7, .white); c.e(x - s * 0.5, y - s * 0.4, s * 0.8, s * 0.6, .white) }
            c.e(0, 1.5, 1.6, 0.8, C(0x8fd3a0)); c.e(-0.9, 1.4, 0.9, 0.6, C(0x6fc08a))
        }
        d.r(-0.045, -1.14, 0.09, 2.28, 0, .white); d.r(-0.96, -0.045, 1.92, 0.09, 0, .white)
        d.r(-1.26, 1.22, 2.52, 0.2, 0.08, C(0xf1e6d2))
        if let cu = curtain {
            d.r(-1.4, -1.5, 2.8, 0.12, 0.06, .beech)
            for s in [-1.0, 1.0] {
                d.blob([(s * 1.36, -1.42), (s * 0.5, -1.42), (s * 0.62, -0.6), (s * 0.95, 0.2), (s * 0.86, 0.5), (s * 1.36, 0.5)], cu)
                d.r(s * 1.1 - 0.27, 0.36, 0.54, 0.12, 0.05, C(0xffffff, 0.6))
            }
        }
    }
    /// 벽 선반. 원점은 선반 판 가운데 위, 반폭 1.4. kind 0 욕실(병·화분), 1 부엌(그릇·병), 2 놀이방(책·장난감)
    static func shelf(_ d: Pen, _ kind: Int) {
        d.r(-1.45, 0, 2.9, 0.16, 0.06, .beech); d.r(-1.45, 0.12, 2.9, 0.06, 0.03, C(0xc99a62))
        for x in [-1.05, 1.05] { d.p([(x - 0.07, 0.16), (x + 0.07, 0.16), (x, 0.5)], C(0xc99a62)) }
        switch kind {
        case 0:
            d.r(-1.2, -0.72, 0.34, 0.72, 0.1, .sky); d.r(-1.11, -0.9, 0.16, 0.2, 0.04, .white); d.r(-1.2, -0.45, 0.34, 0.18, 0, C(0xffffff, 0.7))
            d.r(-0.7, -0.5, 0.4, 0.5, 0.12, C(0xf0b8c4)); d.r(-0.6, -0.62, 0.2, 0.14, 0.04, .coral)
            plant(d.moved(0.75, 0, 0.9))
            d.r(-0.12, -0.3, 0.5, 0.3, 0.06, .cream); d.r(-0.12, -0.2, 0.5, 0.06, 0, .mustard)
        case 1:
            d.r(-1.25, -0.62, 0.46, 0.62, 0.1, C(0xcfe8ee)); d.r(-1.25, -0.4, 0.46, 0.4, 0.08, .coral); d.r(-1.28, -0.7, 0.52, 0.12, 0.05, .walnut)
            d.r(-0.62, -0.52, 0.42, 0.52, 0.1, C(0xcfe8ee)); d.r(-0.62, -0.3, 0.42, 0.3, 0.08, .mustard); d.r(-0.65, -0.6, 0.48, 0.12, 0.05, .walnut)
            d.dome(0.25, 0, 0.36, 0.34, .sky); d.r(-0.14, -0.06, 0.78, 0.06, 0.03, C(0x3a86bd))
            d.r(0.8, -0.44, 0.4, 0.44, 0.08, .cream); d.g.stroke(d.ellPath(1.22, -0.22, 0.12, 0.13), with: .color(.cream), lineWidth: 0.07 * d.k); d.e(1.0, -0.22, 0.09, 0.09, .coral)
        default:
            let cols: [Color] = [.coral, .sky, .mustard, .sage, .plum]
            for i in 0..<5 { d.r(-1.3 + Double(i) * 0.24, -0.66 + (i % 2 == 0 ? 0 : 0.1), 0.2, 0.66 - (i % 2 == 0 ? 0 : 0.1), 0.03, cols[i]) }
            d.e(0.3, -0.3, 0.3, 0.3, .cream); d.e(0.3, -0.3, 0.1, 0.3, .coral)
            for (j, c) in [Color.sky, .mustard, .coral].enumerated() { d.r(0.82 - Double(j) * 0.04, -0.22 * Double(j + 1), 0.5 - Double(j) * 0.1 + 0.08, 0.22, 0.04, c) }
        }
    }
    /// 화분. 원점은 화분 밑
    static func plant(_ d: Pen) {
        for (a, l) in [(-0.7, 0.62), (-0.25, 0.8), (0.25, 0.78), (0.7, 0.6)] {
            d.e(sin(a) * l * 0.6, -0.42 - cos(a) * l * 0.6, 0.15, l * 0.55, a < 0 ? C(0x4fb8a0) : C(0x3fa08c), a)
        }
        d.p([(-0.3, -0.46), (0.3, -0.46), (0.22, 0), (-0.22, 0)], C(0xe08a5a)); d.r(-0.34, -0.52, 0.68, 0.14, 0.05, C(0xc9744a))
    }
    /// 수건걸이와 수건. 원점은 봉 가운데
    static func towel(_ d: Pen, _ c: Color) {
        d.r(-0.95, -0.06, 1.9, 0.12, 0.06, C(0xb8c4cc)); for x in [-0.95, 0.95] { d.e(x, 0, 0.11, 0.11, C(0x9aa8b2)) }
        d.r(-0.62, -0.02, 1.24, 1.5, 0.1, c); d.r(-0.62, 1.0, 1.24, 0.14, 0, C(0xffffff, 0.75)); d.r(-0.62, 1.22, 1.24, 0.07, 0, C(0xffffff, 0.75))
        d.r(-0.62, -0.02, 1.24, 0.2, 0.08, C(0xffffff, 0.18))
    }
    /// 둥근 거울. 원점은 거울 한가운데
    static func mirror(_ d: Pen) {
        d.e(0, 0, 1.0, 1.1, .beech); d.e(0, 0, 0.86, 0.96, C(0xd8eef4))
        let c = d.clipped(d.ellPath(0, 0, 0.86, 0.96))
        c.p([(-0.9, 0.3), (-0.2, -1.0), (0.1, -1.0), (-0.6, 0.3)], C(0xffffff, 0.6)); c.p([(-0.3, 0.6), (0.4, -0.8), (0.52, -0.8), (-0.18, 0.6)], C(0xffffff, 0.45))
    }
    /// 액자. 원점은 한가운데. 0 해, 1 꽃, 2 무지개
    static func picture(_ d: Pen, _ kind: Int) {
        d.r(-0.8, -0.66, 1.6, 1.32, 0.08, .beech); d.r(-0.66, -0.52, 1.32, 1.04, 0.04, .cream)
        switch kind {
        case 0: d.e(0, 0, 0.3, 0.3, .mustard); for i in 0..<8 { let a = Double(i) * .pi / 4; d.l([(cos(a) * 0.4, sin(a) * 0.4), (cos(a) * 0.48, sin(a) * 0.48)], .mustard, 0.07) }
        case 1: for i in 0..<5 { let a = Double(i) * TAU / 5; d.e(cos(a) * 0.2, -0.08 + sin(a) * 0.2, 0.15, 0.15, .coral) }; d.e(0, -0.08, 0.12, 0.12, .mustard); d.l([(0, 0.14), (0, 0.46)], .sage, 0.06)
        default: for (j, c) in [Color.coral, .mustard, .sage, .sky].enumerated() { d.arc(0, 0.34, 0.5 - Double(j) * 0.1, c, 0.1) }
        }
    }
    /// 벽시계. 원점은 한가운데
    static func clock(_ d: Pen, _ t: Double) {
        d.e(0, 0.04, 0.8, 0.8, C(0xc94a38)); d.e(0, 0, 0.8, 0.8, .coral); d.e(0, 0, 0.62, 0.62, .cream)
        for i in 0..<12 { let a = Double(i) * .pi / 6; d.e(cos(a) * 0.5, sin(a) * 0.5, i % 3 == 0 ? 0.05 : 0.025, i % 3 == 0 ? 0.05 : 0.025, .ink.opacity(0.6)) }
        d.l([(0, 0), (0.22, -0.2)], .ink, 0.07); d.l([(0, 0), (sin(t * 0.3) * 0.4, -cos(t * 0.3) * 0.4)], .ink, 0.045); d.e(0, 0, 0.06, 0.06, .coral)
    }
    /// 세모 깃발 줄
    static func bunting(_ ctx: GraphicsContext, _ x0: Double, _ x1: Double, _ y: Double, sag: Double, n: Int, s: Double, t: Double) {
        var line = Path()
        line.move(to: CGPoint(x: x0, y: y)); line.addQuadCurve(to: CGPoint(x: x1, y: y), control: CGPoint(x: (x0 + x1) / 2, y: y + sag * 2))
        ctx.stroke(line, with: .color(C(0xb99a72)), lineWidth: 2)
        let cols: [Color] = [.coral, .mustard, .sky, .sage, .plum]
        for i in 0..<n {
            let f = (Double(i) + 0.5) / Double(n), x = x0 + (x1 - x0) * f, yy = y + sag * 4 * f * (1 - f), sw = sin(t * 1.5 + Double(i)) * s * 0.08
            var p = Path()
            p.move(to: CGPoint(x: x - s * 0.5, y: yy)); p.addLine(to: CGPoint(x: x + s * 0.5, y: yy)); p.addLine(to: CGPoint(x: x + sw, y: yy + s)); p.closeSubpath()
            ctx.fill(p, with: .color(cols[i % cols.count]))
        }
    }
    /// 고무 오리(오른쪽을 본다). 원점은 물에 닿는 자리
    static func duck(_ d: Pen) {
        d.e(0, -0.3, 0.62, 0.4, C(0xe8b52e)); d.e(0, -0.34, 0.62, 0.38, .mustard); d.p([(-0.45, -0.5), (-0.85, -0.78), (-0.55, -0.25)], C(0xe8b52e))
        d.e(0.36, -0.82, 0.33, 0.31, .mustard); d.blob([(0.6, -0.86), (0.98, -0.8), (0.62, -0.66)], C(0xf28a3a))
        d.e(0.44, -0.9, 0.055, 0.065, .ink); d.e(0.3, -0.72, 0.09, 0.05, C(0xe8604a, 0.4)); d.e(-0.05, -0.32, 0.26, 0.15, C(0xe8b52e), 0.2)
    }
    /// 물방울무늬 벽지
    static func dots(_ ctx: GraphicsContext, _ W: Double, y0: Double, y1: Double, step: Double, c: Color) {
        var y = y0, row = 0
        while y < y1 {
            var x = -BLEED + (row % 2 == 0 ? 0 : step / 2)
            while x < W + BLEED { ctx.fill(ellipsePath(x, y, step * 0.07, step * 0.07), with: .color(c)); x += step }
            y += step * 0.8; row += 1
        }
    }
    /// 세로 줄무늬 벽지
    static func stripes(_ ctx: GraphicsContext, _ W: Double, y0: Double, y1: Double, step: Double, c: Color) {
        var x = -BLEED
        while x < W + BLEED { ctx.fill(Path(CGRect(x: x, y: y0, width: step / 2, height: y1 - y0)), with: .color(c)); x += step }
    }
    /// 나무 바닥(널 이음매)
    static func planks(_ ctx: GraphicsContext, _ W: Double, _ H: Double, y: Double, step: Double, base: Color, line: Color) {
        ctx.fill(Path(CGRect(x: -BLEED, y: y, width: W + BLEED * 2, height: H + BLEED - y)), with: .color(base))
        var yy = y + step, row = 0
        while yy < H + BLEED {
            ctx.fill(Path(CGRect(x: -BLEED, y: yy, width: W + BLEED * 2, height: 2)), with: .color(line))
            var x = -BLEED + (row % 2 == 0 ? 0 : step * 1.7)
            while x < W + BLEED { ctx.fill(Path(CGRect(x: x, y: yy - step, width: 2, height: step)), with: .color(line)); x += step * 3.4 }
            yy += step; row += 1
        }
        ctx.fill(Path(CGRect(x: -BLEED, y: y, width: W + BLEED * 2, height: 5)), with: .color(.white.opacity(0.3)))
    }
    /// 욕실 벽: 위는 칠한 벽, 아래는 타일 허리벽
    static func tiles(_ ctx: GraphicsContext, _ W: Double, wainY: Double, toY: Double, step: Double) {
        ctx.fill(Path(CGRect(x: -BLEED, y: -BLEED, width: W + BLEED * 2, height: wainY + BLEED)), with: .color(C(0xeaf5f1)))
        dots(ctx, W, y0: -BLEED * 0.2, y1: wainY - step * 0.3, step: step * 1.1, c: C(0xffffff, 0.75))
        ctx.fill(Path(CGRect(x: -BLEED, y: wainY, width: W + BLEED * 2, height: toY - wainY)), with: .color(C(0xa9d8d6)))
        var y = wainY, row = 0
        while y < toY {
            var x = -BLEED + (row % 2 == 0 ? 0 : step / 2)
            while x < W + BLEED {
                ctx.fill(Path(roundedRect: CGRect(x: x + 2, y: y + 2, width: step - 4, height: step * 0.62 - 4), cornerRadius: 3), with: .color(C(0xbfe3e0)))
                x += step
            }
            y += step * 0.62; row += 1
        }
        ctx.fill(Path(CGRect(x: -BLEED, y: wainY - step * 0.16, width: W + BLEED * 2, height: step * 0.16)), with: .color(.white))
        ctx.fill(Path(CGRect(x: -BLEED, y: wainY, width: W + BLEED * 2, height: 3)), with: .color(C(0x8fc4c2, 0.6)))
    }
}

/// 쟁반 위 도구와 물건(손에 든 것도 같은 그림). 원점은 한가운데, 단위 k는 반쯤 크기.
enum RoutineIcon {
    static func draw(_ g: GraphicsContext, _ kind: Int, _ k: Double, t: Double = 0) {
        let d = Pen(g: g, k: k)
        switch kind {
        case 0:   // 칫솔(치약 묻음)
            let b = d.turned(0, 0, -0.62)
            b.r(-1.15, -0.13, 1.7, 0.26, 0.13, .sky); b.r(-1.15, -0.13, 0.5, 0.26, 0.13, C(0x3a86bd)); b.r(0.42, -0.2, 0.74, 0.34, 0.1, .white)
            for x in [0.5, 0.66, 0.82, 0.98] { b.r(x - 0.06, -0.5, 0.13, 0.34, 0.05, C(0xcfe8f4)) }
            b.blob([(0.46, -0.52), (0.7, -0.74), (1.0, -0.6), (1.12, -0.5)], .sage); b.e(0.7, -0.63, 0.1, 0.04, C(0xffffff, 0.6), -0.2)
        case 1:   // 물컵
            d.p([(-0.58, -0.75), (0.58, -0.75), (0.44, 0.8), (-0.44, 0.8)], C(0xd8eef4)); d.p([(-0.53, -0.3), (0.53, -0.3), (0.44, 0.8), (-0.44, 0.8)], C(0x6fbfe6))
            d.e(0, -0.3, 0.53, 0.09, C(0x9fd6f0)); d.e(0, -0.75, 0.58, 0.1, C(0xeef8fb)); d.r(-0.4, -0.55, 0.1, 1.1, 0.05, C(0xffffff, 0.6))
        case 2:   // 스펀지(거품)
            d.r(-0.85, -0.42, 1.7, 0.95, 0.3, C(0xe8b52e)); d.r(-0.85, -0.5, 1.7, 0.92, 0.3, .mustard)
            for (x, y) in [(-0.45, -0.2), (0.15, -0.26), (0.5, 0.12), (-0.2, 0.14), (-0.6, 0.18)] { d.e(x, y, 0.1, 0.08, C(0xe0a81e)) }
            d.foam(0.45, -0.52, 0.26, 1); d.foam(-0.3, -0.56, 0.18, 2.4)
        case 3:   // 수건
            d.r(-0.72, -0.8, 1.44, 1.66, 0.14, C(0xc94a38)); d.r(-0.72, -0.85, 1.44, 1.62, 0.14, .coral)
            for y in [-0.55, 0.36] { d.r(-0.72, y, 1.44, 0.13, 0, .cream) }
            d.r(-0.72, 0.56, 1.44, 0.06, 0, .cream); d.r(-0.72, -0.85, 0.3, 1.62, 0.14, C(0xffffff, 0.14))
        case 4:   // 빗
            let b = d.turned(0, 0, -0.25)
            for j in 0..<7 { b.r(-0.86 + Double(j) * 0.26, -0.2, 0.14, 0.8, 0.06, C(0x7f62b8)) }
            b.r(-0.98, -0.62, 1.96, 0.52, 0.2, .plum); b.r(-0.8, -0.54, 1.3, 0.1, 0.05, C(0xffffff, 0.3))
        case 5:   // 비누
            d.r(-0.8, -0.34, 1.6, 0.84, 0.36, C(0xe08aa0)); d.r(-0.8, -0.44, 1.6, 0.84, 0.36, C(0xf6b4c4))
            d.r(-0.42, -0.24, 0.84, 0.36, 0.18, C(0xfad0da)); d.e(-0.4, -0.3, 0.2, 0.07, C(0xffffff, 0.7))
            d.bubble(0.62, -0.62, 0.2); d.bubble(0.9, -0.3, 0.12); d.bubble(0.3, -0.8, 0.1)
        case 6:   // 물방울
            var p = Path()
            p.move(to: CGPoint(x: 0, y: -1.0 * k))
            p.addCurve(to: CGPoint(x: 0, y: 0.9 * k), control1: CGPoint(x: 0.5 * k, y: -0.3 * k), control2: CGPoint(x: 0.95 * k, y: 0.9 * k))
            p.addCurve(to: CGPoint(x: 0, y: -1.0 * k), control1: CGPoint(x: -0.95 * k, y: 0.9 * k), control2: CGPoint(x: -0.5 * k, y: -0.3 * k))
            g.fill(p.applying(CGAffineTransform(translationX: 0, y: 0.06 * k)), with: .color(C(0x3a86bd))); g.fill(p, with: .color(C(0x6fbfe6)))
            d.e(-0.24, 0.2, 0.14, 0.26, C(0xffffff, 0.75), 0.3); d.eyes(0.06, 0.2, 0.2, 0.06); d.smile(0.06, 0.38, 0.1)
        case 7:   // 샤워기
            d.l([(0.72, 0.9), (0.72, -0.4), (0.1, -0.62)], C(0x9aa8b2), 0.2); d.l([(0.72, 0.9), (0.72, 0.3)], .sky, 0.3)
            d.blob([(-0.7, -0.5), (0.2, -1.0), (0.5, -0.6), (-0.3, -0.05)], C(0xb8c4cc)); d.blob([(-0.64, -0.36), (-0.3, -0.05), (0.1, -0.3)], C(0x8f9da8))
            for j in 0..<3 { let x = -0.5 + Double(j) * 0.26, y = -0.1 + Double(j) * 0.13; d.l([(x, y + 0.14), (x - 0.16, y + 0.5)], C(0x6fbfe6), 0.09); d.e(x - 0.24, y + 0.76, 0.06, 0.08, C(0x6fbfe6)) }
        case 10: Bear.garment(d.moved(0, 3.1, 1.25), 10)
        case 11:
            let d = d.moved(0, 0, 0.82)
            for s in [-1.0, 1.0] { d.turned(s * 0.62, -0.5, s * -0.9).r(-0.26, -0.1, 0.52, 0.72, 0.16, .sky); d.turned(s * 0.62, -0.5, s * -0.9).r(-0.26, 0.46, 0.52, 0.14, 0.04, C(0x3a86bd)) }
            d.r(-0.68, -0.72, 1.36, 1.5, 0.2, .sky)
            for y in [-0.28, 0.04, 0.36] { d.r(-0.68, y, 1.36, 0.11, 0, C(0xfbf6ea, 0.85)) }
            d.r(-0.68, 0.62, 1.36, 0.16, 0.06, C(0x3a86bd)); d.blob([(-0.3, -0.74), (0.3, -0.74), (0.14, -0.46), (-0.14, -0.46)], C(0x3a86bd)); d.star(0, -0.12, 0.2, .mustard)
        case 12:
            d.r(-0.72, -0.7, 1.44, 0.8, 0.14, .sage); for s in [-1.0, 1.0] { d.r(s * 0.38 - 0.34, -0.2, 0.68, 0.86, 0.14, .sage); d.r(s * 0.38 - 0.34, 0.54, 0.68, 0.12, 0.05, C(0x3a9a84)) }
            d.r(-0.72, -0.7, 1.44, 0.16, 0.06, C(0x3a9a84)); d.e(0, -0.4, 0.06, 0.06, .mustard)
        case 13:
            for s in [-1.0, 1.0] {
                let b = d.moved(s * 0.52, s * 0.12)
                b.e(0, 0, 0.5, 0.34, .coral); b.r(-0.5, 0.1, 1.0, 0.16, 0.07, .cream); for j in [-0.07, 0.07] { b.l([(-0.13, -0.12 + j), (0.13, -0.12 + j)], .cream, 0.06) }
            }
        case 20:  // 빵(잼)
            d.blob([(-0.8, -0.5), (-0.3, -0.85), (0.3, -0.85), (0.8, -0.5), (0.8, 0.7), (-0.8, 0.7)], C(0xc98a48))
            d.blob([(-0.66, -0.44), (-0.26, -0.7), (0.26, -0.7), (0.66, -0.44), (0.66, 0.56), (-0.66, 0.56)], C(0xf6dca6))
            d.blob([(-0.42, -0.3), (0.3, -0.42), (0.46, 0.1), (0.1, 0.36), (-0.4, 0.24)], .coral); d.e(-0.1, -0.16, 0.14, 0.06, C(0xffffff, 0.45), -0.3)
        case 21:  // 당근
            for a in [-0.5, 0.0, 0.5] { d.e(sin(a) * 0.36, -0.82, 0.12, 0.3, a == 0 ? C(0x4fb8a0) : C(0x3fa08c), a) }
            d.blob([(-0.42, -0.56), (0.42, -0.56), (0.3, 0.2), (0, 1.1), (-0.3, 0.2)], C(0xf28a3a))
            for (x, y) in [(-0.14, -0.26), (0.1, 0.02), (-0.06, 0.34)] { d.l([(x - 0.1, y), (x + 0.1, y)], C(0xd9722a), 0.06) }
            d.e(-0.16, -0.36, 0.07, 0.16, C(0xffffff, 0.35))
        case 22:  // 브로콜리
            d.r(-0.17, -0.05, 0.34, 0.9, 0.12, C(0x8fd39a)); d.r(-0.17, -0.05, 0.12, 0.9, 0.06, C(0xa8e0b0))
            for (x, y, s) in [(-0.46, -0.2, 0.36), (0.46, -0.2, 0.36), (0.0, -0.1, 0.36)] { d.e(x, y, s, s * 0.9, C(0x3fa08c)) }
            for (x, y, s) in [(-0.4, -0.36, 0.34), (0.4, -0.36, 0.34), (0.0, -0.56, 0.42)] { d.e(x, y, s, s * 0.9, .sage) }
            d.eyes(0, -0.32, 0.16, 0.05); d.smile(0, -0.2, 0.07)
        case 23:  // 사과
            d.l([(0, -0.5), (0.08, -0.92)], .walnut, 0.09); d.e(0.32, -0.8, 0.26, 0.12, .sage, -0.5)
            d.e(-0.24, 0.1, 0.56, 0.66, C(0xc94a38)); d.e(0.24, 0.1, 0.56, 0.66, C(0xc94a38)); d.e(-0.24, 0.06, 0.55, 0.64, .coral); d.e(0.24, 0.06, 0.55, 0.64, .coral)
            d.e(-0.38, -0.16, 0.14, 0.26, C(0xffffff, 0.4), 0.4)
        case 24:  // 우유
            d.p([(-0.5, -0.66), (0.5, -0.66), (0.4, 0.84), (-0.4, 0.84)], C(0xd8eef4)); d.p([(-0.46, -0.3), (0.46, -0.3), (0.4, 0.84), (-0.4, 0.84)], .white)
            d.e(0, -0.3, 0.46, 0.08, C(0xf4f8fa)); d.e(0, -0.66, 0.5, 0.09, C(0xeef8fb)); d.r(-0.34, -0.5, 0.09, 1.1, 0.04, C(0xffffff, 0.7))
            d.l([(0.2, -0.3), (0.5, -1.05)], .coral, 0.11)
        case 30:  // 공
            d.e(0, 0.04, 0.82, 0.82, C(0xd9cdb8)); d.e(0, 0, 0.82, 0.82, .cream)
            let c = d.clipped(d.ellPath(0, 0, 0.82, 0.82))
            c.e(-0.75, 0, 0.4, 0.9, .coral); c.e(0.75, 0, 0.4, 0.9, .sky); c.r(-0.9, -0.95, 1.8, 0.4, 0, .mustard)
            d.eyes(0, -0.05, 0.2, 0.065); d.smile(0, 0.14, 0.1); d.blush(0, 0.12, 0.36)
        case 31:  // 블록
            d.r(-0.72, -0.62, 1.44, 1.4, 0.16, C(0x7f62b8)); d.r(-0.72, -0.72, 1.44, 1.4, 0.16, .plum); d.r(-0.6, -0.6, 1.2, 0.2, 0.1, C(0xffffff, 0.22))
            d.eyes(0, -0.08, 0.22, 0.065); d.smile(0, 0.12, 0.1); d.blush(0, 0.1, 0.4)
        case 32:  // 자동차
            d.r(-0.6, -0.72, 1.1, 0.6, 0.24, .coral); d.r(-0.44, -0.6, 0.36, 0.3, 0.08, C(0xd8eef4)); d.r(0.02, -0.6, 0.36, 0.3, 0.08, C(0xd8eef4))
            d.r(-1.0, -0.3, 2.0, 0.6, 0.24, C(0xc94a38)); d.r(-1.0, -0.36, 2.0, 0.6, 0.24, .coral)
            for x in [-0.55, 0.55] { d.e(x, 0.32, 0.26, 0.26, .ink); d.e(x, 0.32, 0.1, 0.1, .cream) }
            d.eyes(0.5, -0.1, 0.16, 0.055); d.smile(0.5, 0.04, 0.07); d.e(0.94, -0.06, 0.07, 0.09, .mustard)
        case 33: Prop.duck(d.moved(0, 0.62, 1.05))
        case 34:  // 별
            d.star(0, 0.06, 0.95, C(0xe8b52e)); d.star(0, 0, 0.95, .mustard); d.eyes(0, -0.05, 0.2, 0.065); d.smile(0, 0.14, 0.1); d.blush(0, 0.12, 0.36)
        case 40:  // 잠옷 모자
            d.blob([(-0.7, 0.4), (0.7, 0.4), (0.5, -0.2), (0.74, -0.86), (0.2, -0.5), (-0.4, -0.3)], .plum)
            for (x, y) in [(-0.2, 0.0), (0.26, -0.1), (0.0, -0.3), (0.42, -0.5)] { d.e(x, y, 0.07, 0.07, C(0xffffff, 0.7)) }
            d.r(-0.85, 0.3, 1.7, 0.3, 0.14, .cream); d.e(0.76, -0.84, 0.2, 0.2, .cream)
        case 41:  // 토끼 인형
            Self.bunny(d.moved(0, 0.1))
        default:  // 이불(개어 놓은)
            d.r(-0.95, -0.56, 1.9, 1.24, 0.24, C(0x3a86bd)); d.r(-0.95, -0.64, 1.9, 1.24, 0.24, .sky)
            let c = d.clipped(d.rectPath(-0.95, -0.64, 1.9, 1.24, 0.24))
            for (x, y) in [(-0.5, 0.0), (0.2, 0.2), (0.55, -0.12), (-0.1, 0.42)] { c.star(x, y, 0.15, .mustard) }
            c.r(-1, -0.64, 2, 0.34, 0, .cream); c.r(-1, -0.34, 2, 0.06, 0, C(0xe0d4bc))
        }
    }
    /// 토끼 인형(곰의 잠 친구). 원점은 몸 가운데
    static func bunny(_ d: Pen) {
        let w = C(0xfbf6ea), sh = C(0xe0d4bc)
        for s in [-1.0, 1.0] { d.e(s * 0.2, -0.98, 0.13, 0.36, w, s * 0.16); d.e(s * 0.2, -0.96, 0.06, 0.24, C(0xf0b8c4), s * 0.16) }
        d.e(0, 0.44, 0.46, 0.5, sh); d.e(0, 0.4, 0.46, 0.5, w); d.e(0, 0.5, 0.24, 0.26, C(0xf6dfe4))
        d.e(0, -0.36, 0.44, 0.4, sh); d.e(0, -0.4, 0.44, 0.4, w)
        d.eyes(0, -0.44, 0.17, 0.05); d.e(0, -0.3, 0.05, 0.035, C(0xe9867a)); d.blush(0, -0.3, 0.3)
    }
}
