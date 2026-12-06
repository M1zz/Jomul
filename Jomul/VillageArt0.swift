import SwiftUI

// 장난감 방: 마룻바닥에 펼쳐 놓은 나무 기찻길이 놀이들 사이를 누빈다(블록 터널, 오르막 다리, 작은 역, 건널목, 갈림길).
// 가운데 건물은 인형의 집. 놀이는 깔개·블록·작은 탁자 위에 놓인 장난감들이다.

/// 기찻길 한 줄(닫힌 고리)을 잘게 나눈 것. 점과 길이는 설계 좌표.
struct ToyRoute {
    let x: [Double], y: [Double], cum: [Double]
    let knot: [Double]            // 놓은 점마다 거기까지의 길이(끝에 전체 길이)
    let L: Double

    init(_ pts: [(Double, Double)]) {
        let n = pts.count, m = 14
        var xs: [Double] = [], ys: [Double] = [], cs: [Double] = [], len = 0.0
        func q(_ i: Int) -> (Double, Double) { pts[(i % n + n) % n] }
        for i in 0..<n {   // VStage.smooth와 같은 곡선
            let p0 = q(i - 1), p1 = q(i), p2 = q(i + 1), p3 = q(i + 2)
            let c1 = (p1.0 + (p2.0 - p0.0) / 6, p1.1 + (p2.1 - p0.1) / 6), c2 = (p2.0 - (p3.0 - p1.0) / 6, p2.1 - (p3.1 - p1.1) / 6)
            for j in 0..<m {
                let t = Double(j) / Double(m), w = 1 - t
                let bx = w * w * w * p1.0 + 3 * w * w * t * c1.0 + 3 * w * t * t * c2.0 + t * t * t * p2.0
                let by = w * w * w * p1.1 + 3 * w * w * t * c1.1 + 3 * w * t * t * c2.1 + t * t * t * p2.1
                if let lx = xs.last, let ly = ys.last { len += hypot(bx - lx, by - ly) }
                xs.append(bx); ys.append(by); cs.append(len)
            }
        }
        len += hypot(xs[0] - xs[xs.count - 1], ys[0] - ys[ys.count - 1])
        xs.append(xs[0]); ys.append(ys[0]); cs.append(len)
        x = xs; y = ys; cum = cs; L = len
        knot = (0...n).map { cs[$0 * m] }
    }
    /// 점 번호(소수 가능) → 길이
    func s(at idx: Double) -> Double {
        let i = clamp(Int(idx), 0, knot.count - 2)
        return knot[i] + (knot[i + 1] - knot[i]) * (idx - Double(i))
    }
    func pos(_ s0: Double) -> (Double, Double) {
        var s = s0.truncatingRemainder(dividingBy: L); if s < 0 { s += L }
        var lo = 0, hi = cum.count - 1
        while hi - lo > 1 { let mid = (lo + hi) / 2; if cum[mid] <= s { lo = mid } else { hi = mid } }
        let f = (s - cum[lo]) / max(0.0001, cum[hi] - cum[lo])
        return (x[lo] + (x[hi] - x[lo]) * f, y[lo] + (y[hi] - y[lo]) * f)
    }
    /// 가장 가까운 곳의 길이
    func nearest(_ p: (Double, Double)) -> Double {
        var best = 0, bd = Double.infinity
        for i in 0..<x.count { let d = hypot(x[i] - p.0, y[i] - p.1); if d < bd { bd = d; best = i } }
        return cum[best]
    }
}

/// 배치 하나의 기찻길: 큰 고리(main)와, 그중 몇 점을 다른 점들로 바꾼 갈림길(side)
struct ToyRail {
    static let gap = 30.0, cars = 4, lift = 22.0
    let routes: [ToyRoute]              // 0 큰 고리, 1 갈림길로 도는 고리
    let span: [(Double, Double)]        // 길마다 다리가 놓인 구간
    let stopS: [Double], gateS: [Double]
    let pick: Double                    // 갈림길을 고르는 곳(두 길이 아직 똑같은 데)
    let fork: (Double, Double)          // 갈림길(1)에서 큰 고리와 떨어져 있는 구간
    let road: [(Double, Double)]        // 건널목을 건너는 길의 두 끝
    let cross: Double                   // 길 위에서 기찻길과 만나는 곳(0…1)

    /// cut: main에서 갈림길이 대신하는 점 번호. bridge: 다리가 놓이는 main의 점 번호(소수 가능).
    /// stop: 역에서 기관차가 서는 자리(큰 고리, 갈림길). gate: 건널목.
    init(main: [(Double, Double)], cut: (Int, Int), side: [(Double, Double)], bridge: (Double, Double),
         stop: [(Double, Double)], gate: (Double, Double), road: [(Double, Double)]) {
        let alt = Array(main[..<cut.0]) + side + Array(main[(cut.1 + 1)...])
        let r0 = ToyRoute(main), r1 = ToyRoute(alt)
        let shift = Double(side.count - (cut.1 - cut.0 + 1))
        func moved(_ i: Double) -> Double { i > Double(cut.1) ? i + shift : i }
        routes = [r0, r1]
        span = [(r0.s(at: bridge.0), r0.s(at: bridge.1)), (r1.s(at: moved(bridge.0)), r1.s(at: moved(bridge.1)))]
        stopS = [r0.nearest(stop[0]), r1.nearest(stop[min(1, stop.count - 1)])]
        gateS = [r0.nearest(gate), r1.nearest(gate)]
        pick = r0.knot[cut.0 - 2]
        fork = (r1.knot[cut.0 - 1], r1.knot[cut.0 + side.count])
        self.road = road
        let dx = road[1].0 - road[0].0, dy = road[1].1 - road[0].1
        cross = clamp(((gate.0 - road[0].0) * dx + (gate.1 - road[0].1) * dy) / max(1, dx * dx + dy * dy), 0, 1)
    }
    /// 다리 위에서 떠 있는 높이
    func lift(_ ri: Int, _ s: Double) -> Double {
        let (a, b) = span[ri]
        guard s > a, s < b else { return 0 }
        let f = (s - a) / (b - a), e = clamp(min(f, 1 - f) / 0.34, 0, 1)
        return Self.lift * e * e * (3 - 2 * e)
    }
}

enum ToyRoomArt {
    private static let mat1 = VBase(kind: .mat, a: 0x4fb8a0, b: 0xfbf3e2), mat2 = VBase(kind: .mat, a: 0xe8604a, b: 0xfbf3e2, v: 1)
    private static let mat3 = VBase(kind: .mat, a: 0x4fa3dc, b: 0xfbf3e2, v: 1), mat4 = VBase(kind: .mat, a: 0xf5c93a, b: 0xfbf3e2)
    private static let blk = VBase(kind: .block), tb1 = VBase(kind: .table, a: 0xf2a6b8, b: 0xfbf3e2), tb2 = VBase(kind: .table, a: 0x9a7fd0, b: 0xfbf3e2)

    // mark: 0 인형의 집, 1 창문, 2 선반, 3 액자, 4 건널목 차단기, 5 장난감 상자, 6 블록, 7 크레용, 8 블록 터널, 9 작은 역, 10 선로 전환기

    static let portrait = VLayout(
        hz: 262,
        spots: [VSpot(195, 405, 88, mat1), VSpot(195, 610, 92, mat2), VSpot(72, 302, 78, blk), VSpot(318, 302, 78, tb1),
                VSpot(80, 512, 82, tb2), VSpot(310, 512, 82, blk), VSpot(72, 722, 94, mat4), VSpot(318, 722, 94, mat3), VSpot(195, 750, 74, blk)],
        areas: [VArea(0, [(195, 508), (168, 232)]), VArea(1, [(-10, 128), (150, 150)]), VArea(1, [(240, 150), (400, 126)])],
        props: [VProp(.mark(0), 195, 270, 56), VProp(.mark(1), 78, 232, 62), VProp(.mark(2), 318, 196, 50), VProp(.mark(3), 318, 236, 24),
                VProp(.mark(4), 224, 357, 24, flip: true), VProp(.mark(9), 306, 432, 27), VProp(.mark(8), 195, 704, 30), VProp(.mark(10), 86, 644, 18),
                VProp(.mark(6), 316, 642, 22), VProp(.thing(.duck), 70, 420, 12, flip: true), VProp(.thing(.robot), 18, 506, 12),
                VProp(.thing(.ball), 372, 548, 12), VProp(.thing(.dino), 112, 806, 14), VProp(.thing(.car), 296, 802, 13),
                VProp(.mark(5), 44, 842, 60, front: true, ay: 1), VProp(.mark(7), 118, 840, 26, front: true, ay: 1), VProp(.thing(.gift), 350, 840, 20, front: true, ay: 1),
                VProp(.thing(.rocket), 300, 842, 15, front: true, ay: 1)],
        tap: tap)

    static let landscape = VLayout(
        hz: 120,
        spots: [VSpot(286, 222, 84, mat1), VSpot(558, 222, 84, mat2), VSpot(150, 152, 72, blk), VSpot(694, 152, 72, tb1),
                VSpot(140, 306, 84, mat4), VSpot(704, 306, 84, mat3), VSpot(422, 300, 78, blk), VSpot(422, 142, 72, tb2), VSpot(558, 104, 66, blk)],
        areas: [VArea(0, [(422, 226), (318, 118)]), VArea(1, [(250, 30), (420, 44)]), VArea(1, [(424, 44), (600, 30)])],
        props: [VProp(.mark(0), 286, 136, 42), VProp(.mark(1), 422, 100, 40), VProp(.mark(2), 660, 84, 40), VProp(.mark(3), 180, 86, 22),
                VProp(.mark(4), 262, 311, 22), VProp(.mark(9), 160, 250, 22), VProp(.mark(8), 575, 334, 28), VProp(.mark(10), 652, 322, 16),
                VProp(.mark(6), 50, 204, 22), VProp(.thing(.ball), 60, 262, 12), VProp(.thing(.duck), 222, 354, 11),
                VProp(.thing(.dino), 520, 368, 14), VProp(.thing(.car), 340, 358, 12), VProp(.thing(.robot), 780, 150, 12),
                VProp(.mark(5), 40, 392, 52, front: true, ay: 1), VProp(.mark(7), 430, 388, 26, front: true, ay: 1), VProp(.thing(.gift), 118, 390, 18, front: true, ay: 1)],
        tap: tap)

    static let pad = VLayout(
        hz: 196,
        spots: [VSpot(236, 410, 102, mat1), VSpot(484, 410, 102, mat2), VSpot(96, 280, 96, blk), VSpot(624, 280, 96, tb1),
                VSpot(84, 600, 100, mat4), VSpot(636, 600, 100, mat3), VSpot(238, 652, 100, tb2), VSpot(482, 652, 100, blk), VSpot(360, 566, 92, tb1)],
        areas: [VArea(0, [(360, 430), (320, 180)]), VArea(1, [(40, 40), (250, 60)]), VArea(1, [(254, 60), (466, 60)]), VArea(1, [(470, 60), (680, 40)])],
        props: [VProp(.mark(1), 200, 176, 76), VProp(.mark(2), 520, 124, 60), VProp(.mark(3), 440, 150, 28), VProp(.mark(2), 0, 130, 52), VProp(.mark(1), 716, 170, 64),
                VProp(.mark(0), 360, 262, 70),
                VProp(.mark(4), 210, 493, 26), VProp(.mark(9), 640, 446, 28), VProp(.mark(8), 524, 514, 32), VProp(.mark(10), 592, 528, 18),
                VProp(.mark(6), 124, 446, 28), VProp(.thing(.ball), 36, 524, 15), VProp(.thing(.duck), 172, 566, 13),
                VProp(.thing(.dino), 440, 574, 16), VProp(.thing(.car), 310, 500, 14), VProp(.thing(.robot), 694, 306, 15), VProp(.thing(.tent), 20, 300, 34),
                VProp(.thing(.bear), 30, 690, 22), VProp(.thing(.train), 700, 700, 18), VProp(.thing(.plane), 600, 150, 14),
                VProp(.mark(6), -70, 560, 30), VProp(.thing(.rocket), 790, 560, 18), VProp(.thing(.balloon), -60, 200, 16),
                VProp(.mark(5), 60, 722, 70, front: true, ay: 1), VProp(.mark(7), 300, 716, 34, front: true, ay: 1), VProp(.thing(.gift), 650, 720, 24, front: true, ay: 1),
                VProp(.thing(.ball), 520, 722, 17, front: true, ay: 1)],
        tap: tap)

    // 기찻길(세로, 가로, 패드). 인형의 집 앞 건널목 → 역 → 다리 밑 → 갈림길 → 터널(또는 돌아가는 길) → 다리 위 → 다시 집 앞.
    static let rails: [ToyRail] = [
        ToyRail(main: [(195, 326), (245, 333), (292, 352), (340, 378), (362, 415), (345, 447), (295, 453), (252, 467), (200, 502), (160, 540),
                       (128, 572), (85, 596), (42, 618), (48, 652), (98, 664), (150, 684), (195, 690), (240, 684), (292, 664), (345, 650),
                       (358, 620), (335, 592), (295, 584), (252, 556), (232, 525), (195, 503), (158, 488), (134, 458), (92, 448), (42, 430),
                       (34, 392), (70, 366), (125, 352), (160, 333)],
                cut: (15, 17), side: [(132, 690), (141, 735), (150, 790), (195, 815), (240, 790), (249, 735), (258, 690)],
                bridge: (23.2, 26.8), stop: [(345, 447)], gate: (195, 326), road: [(195, 292), (195, 354)]),
        ToyRail(main: [(286, 160), (338, 168), (368, 198), (422, 222), (474, 246), (498, 285), (540, 318), (610, 318), (634, 280), (636, 222),
                       (628, 182), (596, 160), (540, 160), (492, 176), (458, 205), (422, 230), (386, 252), (356, 280), (320, 312), (286, 322),
                       (245, 316), (212, 285), (208, 228), (212, 185), (240, 162)],
                cut: (8, 9), side: [(645, 350), (700, 368), (760, 362), (795, 315), (790, 262), (760, 236), (705, 232), (662, 216)],
                bridge: (1.4, 4.6), stop: [(208, 228)], gate: (286, 322), road: [(286, 276), (286, 382)]),
        ToyRail(main: [(236, 322), (275, 345), (312, 392), (360, 410), (408, 428), (450, 478), (500, 498), (548, 496), (584, 450), (588, 392),
                       (548, 334), (484, 322), (440, 335), (392, 372), (358, 414), (326, 452), (280, 490), (236, 505), (180, 498), (118, 478),
                       (62, 440), (58, 385), (105, 352), (165, 335)],
                cut: (8, 9), side: [(610, 492), (668, 462), (692, 410), (665, 374), (606, 366)],
                bridge: (1.2, 4.8), stop: [(588, 400), (692, 410)], gate: (236, 505), road: [(236, 468), (236, 596)]),
    ]

    static let theme = VTheme(layouts: [portrait, landscape, pad], land: land, area: area, path: { _, _, _ in }, mark: mark, live: live, filler: 6, sparkle: 0xf5c93a)

    private static func land(_ v: V, _ lay: VLayout) {
        let st = v.st
        // 벽지: 따뜻한 크림색에 옅은 세로 줄
        v.sky(0xfdecc8, 0xfff6e0, to: lay.hz)
        var x = floor(st.left / 26) * 26
        while x < st.right + 26 { let g = v.at(x, 0); g.fill(Path(CGRect(x: -5, y: -2000, width: 10, height: 2000 + (lay.hz - 0) + 4000)), with: .color(vc(0xf9dfae, 0.38))); x += 26 }
        // 마루
        v.below(lay.hz, vc(0xf0d5a4))
        let rows = 12
        for i in 0..<rows {
            let f0 = Double(i) / Double(rows), f1 = Double(i + 1) / Double(rows)
            let y0 = lay.hz + (st.bottom + 40 - lay.hz) * f0 * f0 * 0.6 + (st.bottom + 40 - lay.hz) * f0 * 0.4
            let y1 = lay.hz + (st.bottom + 40 - lay.hz) * f1 * f1 * 0.6 + (st.bottom + 40 - lay.hz) * f1 * 0.4
            if i % 2 == 1 { v.g.fill(Path(CGRect(x: -300, y: st.y(y0), width: st.W + 600, height: st.y(y1) - st.y(y0))), with: .color(vc(0xebcb94, 0.55))) }
            v.g.fill(Path(CGRect(x: -300, y: st.y(y0), width: st.W + 600, height: 1.4 * st.u)), with: .color(vc(0xd2aa6c, 0.55)))
            var jx = floor(st.left / 140) * 140 + Double(i % 3) * 47
            while jx < st.right + 140 { v.g.fill(Path(CGRect(x: st.x(jx), y: st.y(y0), width: 1.4 * st.u, height: st.y(y1) - st.y(y0))), with: .color(vc(0xd2aa6c, 0.45))); jx += 140 }
        }
        // 걸레받이
        v.g.fill(Path(CGRect(x: -300, y: st.y(lay.hz) - 9 * st.u, width: st.W + 600, height: 10 * st.u)), with: .color(vc(0xfffaf0)))
        v.g.fill(Path(CGRect(x: -300, y: st.y(lay.hz), width: st.W + 600, height: 3 * st.u)), with: .color(vc(0xc99a62, 0.5)))
    }

    private static func area(_ v: V, _ a: VArea) {
        guard a.pts.count >= 2 else { return }
        if a.kind == 1 { VKit.bunting(v, a.pts[0], a.pts[1], sag: 10); return }
        // 큰 깔개: 가운데와 반지름
        let c = a.pts[0], r = a.pts[1]
        func ell(_ k: Double) -> Path { Path(ellipseIn: CGRect(x: v.st.x(c.0) - r.0 * k * v.st.kx, y: v.st.y(c.1) - r.1 * k * v.st.ky, width: r.0 * k * 2 * v.st.kx, height: r.1 * k * 2 * v.st.ky)) }
        v.g.fill(ell(1).offsetBy(dx: 0, dy: 3 * v.st.u), with: .color(vc(0xc99a62, 0.5)))
        v.g.fill(ell(1), with: .color(vc(0xfbf3e2)))
        v.g.stroke(ell(0.955), with: .color(vc(0x8fd0c0)), lineWidth: 7 * v.st.u)
        v.g.stroke(ell(0.9), with: .color(vc(0xf9c9b8)), lineWidth: 2.5 * v.st.u)
        v.g.fill(ell(0.86), with: .color(vc(0xdff0e8)))
    }

    private static func mark(_ v: V, _ kind: Int, _ g: GraphicsContext, _ k: Double, _ id: Int) {
        let d = Pen(g: g, k: k), t = v.t, a = v.a(id), kick = sin(a * .pi)
        let wood = vc(0xe6c48f), woodD = vc(0xc99a62), cream = vc(0xfffaf0), red = vc(0xe8604a), navy = vc(0x2f3b55)
        switch kind {
        case 0:   // 인형의 집: 앞이 열린 이층집. 아래층 가운데는 문 자리(틀이 문·불빛·식구를 덧그린다)
            let lit = v.lit(id), up = kick * 0.09
            VKit.shadow(g, k * 1.05)
            d.r(0.5, -1.98 - up, 0.18, 0.44, 0.03, vc(0xc9503c)); d.r(0.47, -2.02 - up, 0.24, 0.08, 0.03, cream)
            for j in 0..<3 { let f = (t * 0.25 + Double(j) / 3).truncatingRemainder(dividingBy: 1); d.e(0.59 + sin(f * 5) * 0.05, -2.06 - up - f * 0.4, 0.05 + f * 0.07, 0.05 + f * 0.07, vc(0xffffff, 0.6 * (1 - f))) }
            // 틀과 방마다 다른 벽지
            d.r(-0.94, -1.5, 1.88, 1.5, 0.04, wood)
            d.r(-0.86, -1.44, 0.82, 0.6, 0.02, vc(0xcfe6f2)); d.r(0.04, -1.44, 0.82, 0.6, 0.02, vc(0xf9d5dc))
            d.r(-0.86, -0.76, 0.44, 0.7, 0.02, vc(0xd5eedd)); d.r(0.42, -0.76, 0.44, 0.7, 0.02, vc(0xfdeeb5))
            d.r(-0.38, -0.76, 0.76, 0.7, 0.02, vc(0xffe2a8))
            // 위층 왼쪽: 침실(창, 침대)
            d.r(-0.78, -1.36, 0.24, 0.26, 0.03, cream); d.r(-0.75, -1.33, 0.18, 0.2, 0.02, lit ? vc(0xffe08a) : vc(0x9fd0e8))
            d.r(-0.67, -1.33, 0.02, 0.2, 0, cream); d.r(-0.75, -1.24, 0.18, 0.02, 0, cream)
            d.r(-0.44, -1.1, 0.07, 0.26, 0.02, woodD); d.r(-0.4, -0.98, 0.5, 0.14, 0.04, red); d.r(-0.4, -0.98, 0.5, 0.05, 0.02, vc(0xf08a76))
            d.e(-0.31, -1.0, 0.07, 0.04, cream); d.r(0.08, -0.94, 0.04, 0.1, 0.01, woodD)
            // 위층 오른쪽: 놀이방(등, 인형, 공)
            d.l([(0.45, -1.44), (0.45, -1.3)], navy, 0.02)
            if lit { d.e(0.45, -1.2, 0.26, 0.24, vc(0xffe08a, 0.4)) }
            d.dome(0.45, -1.2, 0.11, 0.11, lit ? vc(0xffd978) : vc(0xf5c93a))
            VKit.peg(d.turned(0.3, -0.845 - kick * 0.16, sin(a * TAU) * 0.2).g, k * 0.24, 5, t, walking: false)
            d.e(0.68, -0.91, 0.07, 0.07, vc(0x4fa3dc)); d.e(0.66, -0.93, 0.025, 0.025, cream)
            // 아래층 왼쪽: 부엌(창, 식탁)
            d.r(-0.8, -0.68, 0.2, 0.2, 0.03, cream); d.r(-0.77, -0.65, 0.14, 0.14, 0.02, lit ? vc(0xffe08a) : vc(0x9fd0e8))
            d.r(-0.82, -0.34, 0.3, 0.05, 0.02, woodD); d.r(-0.69, -0.3, 0.04, 0.24, 0.01, woodD); d.e(-0.68, -0.39, 0.07, 0.05, vc(0x4fa3dc))
            // 아래층 오른쪽: 난로와 냄비
            d.r(0.52, -0.42, 0.28, 0.36, 0.03, vc(0x5a6a7a)); d.r(0.5, -0.45, 0.32, 0.05, 0.02, navy)
            d.r(0.58, -0.27, 0.16, 0.16, 0.03, navy); d.e(0.66, -0.17, 0.05, 0.06 + sin(t * 9) * 0.012, vc(0xf28a3a)); d.e(0.66, -0.15, 0.025, 0.035, vc(0xf5c93a))
            d.r(0.58, -0.54, 0.16, 0.09, 0.02, red); d.r(0.76, -0.52, 0.06, 0.025, 0.01, red)
            d.r(0.5, -0.72, 0.2, 0.16, 0.02, cream); d.star(0.6, -0.64, 0.06, vc(0xf5c93a))
            // 바닥과 칸막이, 바깥 기둥
            d.r(-0.94, -0.84, 1.88, 0.08, 0.02, woodD); d.r(-0.94, -0.84, 1.88, 0.03, 0.01, vc(0xf3dcb0))
            d.r(-0.04, -1.44, 0.08, 0.6, 0, wood); d.r(-0.42, -0.76, 0.04, 0.72, 0, wood); d.r(0.38, -0.76, 0.04, 0.72, 0, wood)
            for x in [-0.98, 0.88] { d.r(x, -1.52, 0.1, 1.52, 0.03, cream) }
            d.r(-1.04, -0.06, 2.08, 0.1, 0.03, woodD)
            // 지붕(누르면 들썩)
            d.p([(-1.12, -1.48 - up), (0, -2.08 - up * 2), (1.12, -1.48 - up)], red); d.p([(-1.12, -1.48 - up), (0, -2.08 - up * 2), (-0.5, -1.48 - up)], vc(0xf08a76))
            for i in 0..<7 { d.e(-0.72 + Double(i) * 0.24, -1.57 - up, 0.1, 0.05, vc(0xc9503c, 0.7)) }
            d.r(-1.14, -1.54 - up, 2.28, 0.1, 0.04, vc(0xc9503c))
            d.e(0, -1.76 - up * 1.5, 0.15, 0.15, cream); d.e(0, -1.76 - up * 1.5, 0.1, 0.1, lit ? vc(0xffe08a) : vc(0x9fd0e8))
            d.r(-0.012, -1.86 - up * 1.5, 0.024, 0.2, 0, cream); d.r(-0.1, -1.772 - up * 1.5, 0.2, 0.024, 0, cream)
            d.star(0, -2.12 - up * 2, 0.09, vc(0xf5c93a), sin(t * 1.5) * 0.2 + a * TAU)
        case 1:   // 창문: 바깥 하늘과 커튼
            d.r(-0.62, -1.22, 1.24, 1.22, 0.08, cream); d.r(-0.52, -1.12, 1.04, 0.98, 0.05, vc(0xbfe3f2))
            d.e(0.24, -0.86, 0.15, 0.15, vc(0xf9dd7a))
            let cx = sin(t * 0.2) * 0.12
            for (x, y, r) in [(-0.2, -0.62, 0.13), (-0.05, -0.68, 0.17), (0.1, -0.62, 0.12)] { d.e(x + cx, y, r, r * 0.8, vc(0xffffff)) }
            d.p([(-0.52, -0.14), (-0.2, -0.36), (0.1, -0.24), (0.52, -0.42), (0.52, -0.14)], vc(0x9fd8a8))
            d.r(-0.03, -1.12, 0.06, 0.98, 0, cream); d.r(-0.52, -0.66, 1.04, 0.06, 0, cream)
            for s in [-1.0, 1.0] { d.p([(s * 0.66, -1.24), (s * 0.2, -1.24), (s * (0.44 + kick * 0.08), -0.8), (s * 0.6, -0.5), (s * 0.66, -0.1)], vc(0xf2a6b8)); d.e(s * 0.56, -0.62, 0.07, 0.05, red) }
            d.r(-0.72, -1.3, 1.44, 0.09, 0.04, woodD); d.r(-0.7, -0.12, 1.4, 0.1, 0.04, cream)
            d.r(0.3, -0.3, 0.16, 0.18, 0.03, red); VKit.flower(Pen(g: g, k: k).turned(0.38, -0.28, 0).g, k * 0.34, 1, t)
        case 2:   // 선반: 책, 곰 인형, 공
            d.r(-0.9, -0.06, 1.8, 0.11, 0.04, woodD); for x in [-0.6, 0.6] { d.p([(x - 0.05, 0.05), (x + 0.05, 0.05), (x, 0.3)], vc(0xb58a58)) }
            for (i, c) in [0xe8604a, 0x4fa3dc, 0xf5c93a, 0x4fb8a0].enumerated() { d.r(-0.84 + Double(i) * 0.15, -0.6 + Double(i % 2) * 0.08, 0.13, 0.54 - Double(i % 2) * 0.08, 0.02, vc(UInt32(c))) }
            let b = Pen(g: g, k: k).turned(-0.18, -0.06, -0.3); b.r(0, -0.5, 0.13, 0.5, 0.02, vc(0x9a7fd0))
            Things.draw(d.turned(0.22, -0.06 - kick * 0.12, 0).g, .bear, k: k * 0.3, a: a, on: false, t: t)
            Things.draw(d.turned(0.68, -0.06, kick * 0.6).g, .ball, k: k * 0.22, a: 0, on: false, t: t)
        case 3:   // 액자
            d.r(-0.6, -1.2, 1.2, 1.2, 0.1, woodD); d.r(-0.46, -1.06, 0.92, 0.92, 0.05, cream)
            d.star(0, -0.6, 0.3 + kick * 0.08, vc(0xf5c93a), sin(t) * 0.1 + a * 3)
        case 4:   // 건널목 차단기: 누르면 내려가고, 기차가 지나가면 올라간다
            let arm = v.life?.mem[M.arm] ?? 0, busy = arm > 0.04 || a > 0
            VKit.shadow(g, k * 0.3)
            d.r(-0.06, -1.1, 0.12, 1.1, 0.04, vc(0x5a6a7a)); d.r(-0.16, -0.1, 0.32, 0.1, 0.03, vc(0x5a6a7a))
            let x1 = Pen(g: g, k: k).turned(0, -1.08, 0.6), x2 = Pen(g: g, k: k).turned(0, -1.08, -0.6)
            x1.r(-0.4, -0.06, 0.8, 0.12, 0.04, cream); x2.r(-0.4, -0.06, 0.8, 0.12, 0.04, cream)
            let bl = Int(t * 3.2) % 2 == 0
            d.e(-0.17, -0.74, 0.1, 0.1, vc(0xe8604a, busy && bl ? 1 : 0.3)); d.e(0.17, -0.74, 0.1, 0.1, vc(0xe8604a, busy && !bl ? 1 : 0.3))
            if busy { d.e(bl ? -0.17 : 0.17, -0.74, 0.19, 0.19, vc(0xe8604a, 0.25)) }
            let ap = Pen(g: g, k: k).turned(0.04, -0.44, -(1 - arm) * 1.3)
            ap.r(-0.1, -0.07, 1.62, 0.14, 0.05, cream)
            for i in 0..<4 { ap.r(0.14 + Double(i) * 0.38, -0.07, 0.19, 0.14, 0, red) }
            ap.e(1.52, 0, 0.09, 0.09, red); ap.r(-0.3, -0.1, 0.22, 0.2, 0.04, vc(0x5a6a7a))
            d.e(0.04, -0.44, 0.09, 0.09, navy)
        case 5:   // 장난감 상자와 곰 인형
            VKit.shadow(g, k * 0.8)
            d.r(-0.62, -1.2, 1.24, 0.5, 0.08, vc(0xc9503c))
            Things.draw(d.turned(-0.12, -0.52 - kick * 0.25, sin(t * 1.2) * 0.04).g, .bear, k: k * 0.42, a: a, on: false, t: t)
            Things.draw(d.turned(0.36, -0.6, 0.2).g, .rocket, k: k * 0.2, a: 0, on: false, t: t)
            d.r(-0.66, -0.66, 1.32, 0.66, 0.08, red); d.r(-0.66, -0.66, 1.32, 0.1, 0.04, vc(0xf08a76))
            d.r(-0.09, -0.5, 0.18, 0.2, 0.04, vc(0xf5c93a)); for x in [-0.42, 0.42] { d.star(x, -0.3, 0.1, vc(0xfbf3e2)) }
        case 6:   // 쌓아 둔 블록
            VKit.shadow(g, k * 0.7)
            d.r(-0.62, -0.5, 0.56, 0.5, 0.06, vc(0x4fa3dc)); d.r(0.0, -0.5, 0.56, 0.5, 0.06, vc(0xf5c93a)); d.r(-0.3 + kick * 0.06, -1.0, 0.56, 0.5, 0.06, red)
            d.p([(-0.3 + kick * 0.1, -1.0), (-0.02 + kick * 0.1, -1.44), (0.26 + kick * 0.1, -1.0)], vc(0x4fb8a0))
            for (x, y, c) in [(-0.62, -0.5, 0x7fbde8), (0.0, -0.5, 0xf9dd7a), (-0.3 + kick * 0.06, -1.0, 0xf08a76)] { d.r(x, y, 0.56, 0.07, 0.03, vc(UInt32(c))) }
            d.e(-0.34, -0.24, 0.12, 0.12, cream); d.star(0.28, -0.24, 0.14, cream)
        case 8:   // 블록 터널: 기차가 들어가면 가려졌다가 반대편으로 나온다. 누르면 위에 쌓은 블록이 흔들
            let w = v.wob(id), hop = kick * 0.16
            VKit.shadow(g, k * 1.1)
            // 위에 쌓은 블록
            let b1 = Pen(g: g, k: k).turned(-0.5, -0.98, w * 0.22), b2 = Pen(g: g, k: k).turned(0.08, -0.98 - hop, -w * 0.3), b3 = Pen(g: g, k: k).turned(0.62, -0.98, w * 0.18)
            b1.r(-0.22, -0.4, 0.44, 0.4, 0.05, vc(0xf5c93a)); b1.r(-0.22, -0.4, 0.44, 0.07, 0.03, vc(0xf9dd7a)); b1.e(0, -0.19, 0.09, 0.09, cream)
            b2.p([(-0.3, 0), (0, -0.46), (0.3, 0)], vc(0x4fb8a0)); b2.p([(-0.3, 0), (0, -0.46), (-0.1, 0)], vc(0x7fd0bc))
            b3.r(-0.19, -0.34, 0.38, 0.34, 0.17, vc(0x9a7fd0)); b3.r(-0.19, -0.2, 0.38, 0.2, 0.04, vc(0x9a7fd0)); b3.e(0, -0.2, 0.07, 0.07, cream)
            // 몸통: 빨간 아치 블록
            d.r(-1.02, -0.98, 2.04, 0.98, 0.1, red); d.r(-1.02, -0.98, 2.04, 0.1, 0.05, vc(0xf08a76))
            d.r(-1.02, -0.1, 2.04, 0.1, 0.04, vc(0xc9503c))
            for x in [-0.36, 0.0, 0.36] { d.star(x, -0.5, 0.11, vc(0xfbf3e2, 0.9), x * 2) }
            // 양쪽 굴 입구
            for s in [-1.0, 1.0] {
                d.e(s * 0.86, -0.46, 0.2, 0.42, vc(0xf5c93a)); d.e(s * 0.88, -0.46, 0.14, 0.34, vc(0x1f2a4d))
                d.r(s * 0.86 - 0.2, -0.1, 0.4, 0.1, 0, vc(0xc9503c))
            }
        case 9:   // 작은 역: 기차가 서면 종이 땡땡
            let ring = v.t - (v.life?.mem[M.ring] ?? -99), sw = (ring < 1.6 ? exp(-ring * 2) * sin(ring * 16) * 0.7 : 0) + sin(a * TAU * 2) * (1 - a) * 0.6
            VKit.shadow(g, k * 1.0)
            d.r(-1.04, -0.14, 2.08, 0.14, 0.04, vc(0xd9d3c8)); d.r(-1.04, -0.14, 2.08, 0.045, 0.02, vc(0xf5c93a))
            d.r(-0.52, -0.82, 1.04, 0.68, 0.04, cream); d.r(-0.52, -0.3, 1.04, 0.16, 0, vc(0xbfe3f2, 0.6))
            d.r(-0.13, -0.52, 0.26, 0.38, 0.13, vc(0x8a6238)); d.r(-0.13, -0.3, 0.26, 0.16, 0, vc(0x8a6238))
            for x in [-0.36, 0.36] { d.r(x - 0.1, -0.64, 0.2, 0.2, 0.03, vc(0x9fd0e8)) }
            d.p([(-0.74, -0.8), (-0.5, -1.16), (0.5, -1.16), (0.74, -0.8)], vc(0x4fa3dc)); d.p([(-0.74, -0.8), (-0.5, -1.16), (-0.2, -1.16), (-0.44, -0.8)], vc(0x7fbde8))
            d.r(-0.78, -0.84, 1.56, 0.08, 0.03, vc(0x3a82b8))
            d.e(0, -1.2, 0.17, 0.17, cream); d.e(0, -1.2, 0.12, 0.12, vc(0xfbf3e2)); d.l([(0, -1.2), (0, -1.29)], navy, 0.025); d.l([(0, -1.2), (0.06, -1.17)], navy, 0.025)
            // 종 기둥
            d.r(0.84, -1.1, 0.06, 0.98, 0.02, vc(0x8a6238)); d.r(0.68, -1.12, 0.24, 0.05, 0.02, vc(0x8a6238))
            let bell = Pen(g: g, k: k).turned(0.72, -1.08, sw)
            bell.dome(0, 0.2, 0.12, 0.17, vc(0xf5c93a)); bell.r(-0.14, 0.18, 0.28, 0.045, 0.02, vc(0xf0a04a)); bell.e(0, 0.25, 0.035, 0.035, navy)
            // 기다리는 손님
            VKit.peg(d.turned(-0.82, -0.14 - kick * 0.2, 0).g, k * 0.3, 2, t, walking: false)
        case 10:  // 선로 전환기: 누르면 기차가 다른 길로 간다
            let on = (v.life?.mem[M.lever] ?? 0) > 0, tilt = (on ? 1.0 : -1.0) * (0.55 - (a > 0 ? (1 - a) * 1.1 * exp(-a * 3) : 0))
            VKit.shadow(g, k * 0.6)
            d.r(-0.5, -0.3, 1.0, 0.3, 0.08, vc(0x5a6a7a)); d.r(-0.5, -0.3, 1.0, 0.08, 0.04, vc(0x7f8c9a))
            let lv = Pen(g: g, k: k).turned(0, -0.24, tilt)
            lv.r(-0.06, -1.0, 0.12, 1.0, 0.05, vc(0x8a6238)); lv.e(0, -1.04, 0.2, 0.2, on ? vc(0xf5c93a) : vc(0x4fb8a0)); lv.e(-0.06, -1.1, 0.07, 0.06, vc(0xffffff, 0.6))
            d.e(0, -0.24, 0.12, 0.12, navy)
        default:  // 크레용
            for (i, c) in [0xe8604a, 0x4fa3dc, 0xf5c93a].enumerated() {
                let p = Pen(g: g, k: k).turned(-0.4 + Double(i) * 0.4, -0.25 - Double(i % 2) * 0.1, -0.5 + Double(i) * 0.45 + kick * 0.3)
                p.r(-0.5, -0.09, 0.8, 0.18, 0.04, vc(UInt32(c))); p.p([(0.3, -0.09), (0.56, 0), (0.3, 0.09)], vc(UInt32(c))); p.r(-0.3, -0.09, 0.3, 0.18, 0, vc(0xffffff, 0.35))
            }
        }
    }

    // MARK: - 기차

    /// VillageLife.mem에 적어 두는 것들
    private enum M {
        static let t = 0, s = 1, route = 2, lever = 3, boost = 4, halt = 5, armed = 6, go = 7, hold = 8, arm = 9
        static let was = 10, down = 11, walk = 12, dir = 13, still = 14, toot = 15, ring = 16
        static let bellAt = 17, bellF = 18, glassAt = 19, glassF = 20
        static let car = 30   // 칸마다 화면 자리(x, y)
    }
    private static let trainLen = ToyRail.gap * Double(ToyRail.cars - 1) + 14

    /// 한 박자: 기차가 나아가고, 역에 서고, 차단기와 길 건너는 인형이 움직인다
    private static func run(_ life: VillageLife, _ rail: ToyRail) {
        func m(_ k: Int, _ d: Double = 0) -> Double { life.mem[k] ?? d }
        let now = life.now
        guard let last = life.mem[M.t] else {
            life.mem[M.t] = now; life.mem[M.s] = rail.stopS[0] + 120; life.mem[M.walk] = 0.1; life.mem[M.dir] = 1; life.mem[M.go] = now - 9
            return
        }
        let dt = clamp(now - last, 0, 0.05)
        guard dt > 0 else { return }
        life.mem[M.t] = now
        // 조금 뒤에 이어 울릴 소리(땡-땡, 뿌-뿌)
        if let at = life.mem[M.bellAt], now >= at { S.bell(m(M.bellF, 784), 0.26); life.mem[M.bellAt] = nil }
        if let at = life.mem[M.glassAt], now >= at { S.glass(m(M.glassF, 659), 0.7); life.mem[M.glassAt] = nil }

        var ri = clamp(Int(m(M.route)), 0, 1), s = m(M.s)
        let L = rail.routes[ri].L, hold = m(M.hold) > 0
        var vel = 50.0, boost = m(M.boost)
        if boost > 0 { vel *= 1 + 1.3 * min(1, boost); boost = max(0, boost - dt); life.mem[M.boost] = boost }
        if hold { vel *= 2.0 }
        // 역
        var halt = m(M.halt), armed = m(M.armed) > 0
        var ahead = (rail.stopS[ri] - s).truncatingRemainder(dividingBy: L); if ahead < 0 { ahead += L }
        if halt > 0 {
            halt -= dt; vel = 0
            if halt <= 0 { life.mem[M.go] = now }
        } else {
            vel *= clamp((now - m(M.go, -9)) / 1.4, 0.18, 1)
            if !armed, ahead > 80, ahead < L - 40 { armed = true }
            if armed, !hold, ahead < 54 {
                vel *= max(0.22, ahead / 54)
                if ahead <= vel * dt + 0.5 {   // 도착: 종이 땡땡
                    vel = ahead / dt; halt = 2.8; armed = false
                    S.bell(PENTA[8], 0.3); life.mem[M.bellAt] = now + 0.34; life.mem[M.bellF] = PENTA[7]; life.mem[M.ring] = now
                }
            }
        }
        life.mem[M.halt] = max(0, halt); life.mem[M.armed] = armed ? 1 : 0
        let s0 = s
        s += vel * dt
        // 갈림길: 전환기가 가리키는 길로
        let lever = clamp(Int(m(M.lever)), 0, 1)
        if s0 < rail.pick, s >= rail.pick, lever != ri { ri = lever; S.tick(lever * 3) }
        if s >= rail.routes[ri].L { s -= rail.routes[ri].L }
        life.mem[M.s] = s; life.mem[M.route] = Double(ri)

        // 건널목: 기차가 다가오면(또는 누르면) 내려가고, 마지막 칸이 지나가면 올라간다
        let L2 = rail.routes[ri].L
        var toGate = (rail.gateS[ri] - s).truncatingRemainder(dividingBy: L2); if toGate < 0 { toGate += L2 }
        let passing = toGate > L2 - (trainLen + 16)
        if m(M.was) > 0, !passing { life.mem[M.hold] = 0 }
        life.mem[M.was] = passing ? 1 : 0
        let down = passing || toGate < 96 || m(M.hold) > 0
        if down, m(M.down) == 0, m(M.hold) == 0 { S.bell(PENTA[9], 0.12) }
        life.mem[M.down] = down ? 1 : 0
        let arm = m(M.arm) + clamp((down ? 1.0 : 0.0) - m(M.arm), -dt * 2.6, dt * 2.6)
        life.mem[M.arm] = arm

        // 길을 건너는 인형: 차단기가 내려와 있으면 기다리고, 건너던 중이면 서둘러 빠져나온다
        let len = max(1, hypot(rail.road[1].0 - rail.road[0].0, rail.road[1].1 - rail.road[0].1)), zone = 15 / len
        var w = m(M.walk), dir = m(M.dir, 1)
        let off = abs(w - rail.cross), inside = off < zone
        let toward = (rail.cross - w) * dir > 0
        let still = arm > 0.2 && !inside && toward && off < zone + 7 / len
        if !still { w += dir * (inside && arm > 0.2 ? 34 : 15) / len * dt }
        if w >= 1 { w = 1; dir = -1 } else if w <= 0 { w = 0; dir = 1 }
        life.mem[M.walk] = w; life.mem[M.dir] = dir; life.mem[M.still] = still ? 1 : 0
    }

    /// 누른 곳이 기차·차단기·역·터널·전환기면 여기서 대답한다
    private static func tap(_ life: VillageLife, _ p: CGPoint, _ st: VStage, _ lay: VLayout) -> Bool {
        let now = life.now
        for i in 0..<ToyRail.cars {
            guard let x = life.mem[M.car + i * 2], let y = life.mem[M.car + i * 2 + 1], hypot(Double(p.x) - x, Double(p.y) - y) < max(30, 24 * st.u) else { continue }
            // 기적을 울리며 잠깐 빨라진다
            life.mem[M.boost] = 2.6; life.mem[M.toot] = now
            S.glass(PENTA[5], 0.7); life.mem[M.glassAt] = now + 0.17; life.mem[M.glassF] = PENTA[7]; Haptic.buzz(8)
            if let ex = life.mem[M.car], let ey = life.mem[M.car + 1] {
                for j in 0..<5 { life.sparks.add(6, ex + Double(j) * 4 - 8, ey - 12 * st.u, vx: Double(j) * 16 - 32, vy: -84, life: 1.0, c: .white, size: 1.2) }
            }
            return true
        }
        var best = -1, bd = Double.infinity
        for (i, pr) in lay.props.enumerated() {
            let x = st.x(pr.x), y = st.y(pr.y, pr.ay), r = max(30, VKit.reach(pr) * st.u)
            let d = hypot(Double(p.x) - x, Double(p.y) - (y - r * 0.6))
            if d < r * 1.15, d < bd { bd = d; best = i }
        }
        guard best >= 0, case .mark(let kind) = lay.props[best].kind, [4, 8, 9, 10].contains(kind) else { return false }
        let pr = lay.props[best], n = life.count(best) + 1, cx = st.x(pr.x), cy = st.y(pr.y, pr.ay) - pr.k * st.u
        life.taps[best] = (now, n)
        switch kind {
        case 4:    // 차단기: 땡땡 내려가고 기차가 서둘러 온다
            life.mem[M.hold] = 1
            S.bell(PENTA[9], 0.32); life.mem[M.bellAt] = now + 0.26; life.mem[M.bellF] = PENTA[9]
            for j in 0..<3 { life.sparks.add(1, cx + Double(j - 1) * 14, cy, vx: Double(j - 1) * 12, vy: -55, life: 1.2, c: .coral, size: 0.8) }
        case 9:    // 역 종
            S.bell(PENTA[8], 0.5); life.mem[M.bellAt] = now + 0.3; life.mem[M.bellF] = PENTA[7]
            for j in 0..<3 { life.sparks.add(1, cx + pr.k * st.u * 0.7 + Double(j - 1) * 12, cy, vx: Double(j - 1) * 14, vy: -60, life: 1.2, c: .mustard, size: 0.8) }
        case 10:   // 전환기
            let on = (life.mem[M.lever] ?? 0) > 0
            life.mem[M.lever] = on ? 0 : 1
            S.click(!on); S.wood(PENTA[on ? 3 : 6], 0.5)
            life.sparks.burst(cx, cy, n: 6, kind: 0, speed: 110, colors: [.mustard, .white])
        default:   // 터널 위 블록
            S.wood(PENTA[(n * 2) % 5 + 2], 0.7); S.thock()
            life.sparks.burst(cx, cy - 8 * st.u, n: 6, kind: 0, speed: 120)
        }
        Haptic.buzz(6)
        return true
    }

    /// 길 위 s 지점의 화면 자리(다리 위에서는 떠 있다)
    private static func spot(_ v: V, _ rail: ToyRail, _ ri: Int, _ s: Double, flat: Bool = false) -> CGPoint {
        let p = rail.routes[ri].pos(s)
        return CGPoint(x: v.st.x(p.0), y: v.st.y(p.1) - (flat ? 0 : rail.lift(ri, s) * v.st.u))
    }
    private static func line(_ v: V, _ rail: ToyRail, _ ri: Int, _ a: Double, _ b: Double, flat: Bool = false) -> Path {
        var p = Path(), s = a
        p.move(to: spot(v, rail, ri, a, flat: flat))
        while s < b { s = min(b, s + 4); p.addLine(to: spot(v, rail, ri, s, flat: flat)) }
        return p
    }
    /// 나무 선로(홈 두 줄)
    private static func wood(_ v: V, _ ps: [Path], edge: Color = vc(0xb58a58, 0.5), cap: CGLineCap = .round) {
        let u = v.st.u
        func run(_ c: Color, _ w: Double, dash: Bool = false) {
            for p in ps { v.g.stroke(p, with: .color(c), style: StrokeStyle(lineWidth: w * u, lineCap: dash ? .butt : cap, lineJoin: .round, dash: dash ? [3.2 * u, 6.4 * u] : [])) }
        }
        run(edge, 23); run(vc(0xe9c890), 20); run(vc(0xc09458), 17, dash: true)
        run(vc(0x8a6238), 11.5); run(vc(0xe9c890), 8); run(vc(0xc09458), 8, dash: true)
    }

    private static func live(_ v: V, _ lay: VLayout, _ paths: [Path]) {
        let rail = rails[min(v.st.kind, rails.count - 1)], u = v.st.u
        var ri = 0, s = 0.0, lever = 0, walk = 0.12, dir = 1.0, still = false, halted = false, toot = 99.0
        if let life = v.life {
            run(life, rail)
            ri = clamp(Int(life.mem[M.route] ?? 0), 0, 1); s = life.mem[M.s] ?? 0; lever = clamp(Int(life.mem[M.lever] ?? 0), 0, 1)
            walk = life.mem[M.walk] ?? walk; dir = life.mem[M.dir] ?? 1; still = (life.mem[M.still] ?? 0) > 0
            halted = (life.mem[M.halt] ?? 0) > 0; toot = life.now - (life.mem[M.toot] ?? -99)
        } else {
            s = (v.t * 50).truncatingRemainder(dividingBy: rail.routes[0].L)
        }
        let r0 = rail.routes[0], (ba, bb) = rail.span[ri]

        // 건널목을 건너는 길
        var road = Path(); road.move(to: v.pt(rail.road[0].0, rail.road[0].1)); road.addLine(to: v.pt(rail.road[1].0, rail.road[1].1))
        v.stroke(road, vc(0x7f8c9a, 0.55), 21); v.stroke(road, vc(0xa9b4c0), 18); v.stroke(road, vc(0xffffff, 0.85), 1.8, dash: [5, 6])

        // 바닥에 깔린 선로(다리 구간은 뺀다)와 갈림길
        let (ma, mb) = rail.span[0]
        let ground = line(v, rail, 0, mb, ma + r0.L, flat: true), side = line(v, rail, 1, rail.fork.0, rail.fork.1, flat: true)
        wood(v, [side, ground])
        // 전환기가 가리키는 쪽에 노란 화살
        let fk = rail.fork.0 + 16
        for j in 0..<3 {
            let a0 = spot(v, rail, lever, fk + Double(j) * 9), a1 = spot(v, rail, lever, fk + Double(j) * 9 + 3)
            var g = v.on(a1, 1); g.rotate(by: .radians(atan2(Double(a1.y - a0.y), Double(a1.x - a0.x))))
            let pulse = 0.55 + 0.45 * sin(v.t * 5 - Double(j) * 1.1)
            g.fill(Pen(g: g, k: 1).path([(-2.5, -4), (2.5, 0), (-2.5, 4), (-0.8, 0)]), with: .color(vc(0xf5c93a, pulse)))
        }
        // 다리 그림자
        v.stroke(line(v, rail, ri, ba + 10, bb - 10, flat: true).offsetBy(dx: 0, dy: 3 * u), vc(0x2f3b55, 0.12), 22)

        // 기차: 다리 밑(바닥) 칸 → 다리 → 다리 위 칸
        let L = rail.routes[ri].L
        var low: [(Int, Double)] = [], high: [(Int, Double)] = []
        for i in 0..<ToyRail.cars {
            var cs = s - Double(i) * ToyRail.gap; if cs < 0 { cs += L }
            if cs > ba - 13, cs < bb + 13 { high.append((i, cs)) } else { low.append((i, cs)) }
        }
        func draw(_ list: [(Int, Double)]) {
            for (i, cs) in list.reversed() {
                let p = spot(v, rail, ri, cs), a = spot(v, rail, ri, cs - 4), b = spot(v, rail, ri, cs + 4)
                let ang = atan2(Double(b.y - a.y), Double(b.x - a.x)), h = rail.lift(ri, cs) / ToyRail.lift
                let hop = toot < 0.5 ? sin(toot / 0.5 * .pi) * 0.14 * (i == 0 ? 1 : 0.5) : 0
                var g = v.on(p, 1.25 * (1 + h * 0.14 + hop)); g.rotate(by: .radians(ang))
                car(g, i, v.t)
                v.life?.mem[M.car + i * 2] = Double(p.x); v.life?.mem[M.car + i * 2 + 1] = Double(p.y)
                if i == 0 {   // 굴뚝의 김: 서 있을 때는 느긋하게, 기적을 울리면 뭉게뭉게
                    let cx = Double(p.x) + cos(ang) * 6.5 * u, cy = Double(p.y) + sin(ang) * 6.5 * u, rate = halted ? 0.45 : 1.0, big = toot < 1.2 ? 1.6 : 1.0
                    for j in 0..<3 {
                        let q = (v.t * rate + Double(j) / 3).truncatingRemainder(dividingBy: 1)
                        let px = cx - cos(ang) * q * (halted ? 2 : 12) * u + sin(q * 5 + Double(j) * 2) * 2 * u, py = cy - sin(ang) * q * (halted ? 2 : 12) * u - q * 17 * u
                        v.g.fill(ellipsePath(px, py, (2.6 + q * 4.6) * u * big, (2.6 + q * 4.6) * u * big), with: .color(vc(0xffffff, 0.7 * (1 - q))))
                    }
                }
            }
        }
        draw(low)
        // 다리: 블록을 쌓아 올린 오르막(가운데는 뚫려 있어 아래로 다른 길이 지나간다)과 빨간 난간
        let cols: [UInt32] = [0xf5c93a, 0x4fa3dc, 0x4fb8a0, 0x9a7fd0]
        for (j, f) in [(0.05, 0.2), (0.2, 0.355), (0.645, 0.8), (0.8, 0.95)].enumerated() {
            let s0 = ba + (bb - ba) * f.0, s1 = ba + (bb - ba) * f.1, n = 6
            var wall = Path(), top = Path()
            for i in 0...n { let q = spot(v, rail, ri, s0 + (s1 - s0) * Double(i) / Double(n)), c = CGPoint(x: q.x, y: q.y + 6 * u); if i == 0 { wall.move(to: c); top.move(to: CGPoint(x: q.x, y: q.y + 12.5 * u)) } else { wall.addLine(to: c); top.addLine(to: CGPoint(x: q.x, y: q.y + 12.5 * u)) } }
            for i in (0...n).reversed() { let q = spot(v, rail, ri, s0 + (s1 - s0) * Double(i) / Double(n), flat: true); wall.addLine(to: CGPoint(x: q.x, y: q.y + 12 * u)) }
            wall.closeSubpath()
            v.g.fill(wall, with: .color(vc(cols[j])))
            v.g.stroke(wall, with: .color(vc(0x2f3b55, 0.16)), lineWidth: 1 * u)
            v.g.stroke(top, with: .color(vc(0xffffff, 0.3)), style: StrokeStyle(lineWidth: 2.4 * u, lineCap: .butt))
        }
        let deck = line(v, rail, ri, ba, bb), rim = line(v, rail, ri, ba + 5, bb - 5)
        v.g.stroke(rim.offsetBy(dx: 0, dy: 3.5 * u), with: .color(vc(0xb5463a)), style: StrokeStyle(lineWidth: 25 * u, lineCap: .butt, lineJoin: .round))
        v.g.stroke(rim, with: .color(vc(0xe8604a)), style: StrokeStyle(lineWidth: 26 * u, lineCap: .butt, lineJoin: .round))
        wood(v, [deck], edge: vc(0xe8604a, 0), cap: .butt)
        draw(high)

        // 길을 건너는 인형
        let wp = (rail.road[0].0 + (rail.road[1].0 - rail.road[0].0) * walk, rail.road[0].1 + (rail.road[1].1 - rail.road[0].1) * walk)
        var wg = v.at(wp.0, wp.1 + 4)
        if rail.road[1].0 != rail.road[0].0, dir < 0 { wg.scaleBy(x: -1, y: 1) }
        VKit.peg(wg, 13, 4, v.t, walking: !still)
    }

    /// 위에서 본 나무 기차 한 칸(앞이 +x). 0 기관차, 1 손님 칸, 2 짐 칸, 3 꼬리 칸
    private static func car(_ g: GraphicsContext, _ i: Int, _ t: Double) {
        func rr(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ r: Double, _ c: Color) { g.fill(Path(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerRadius: r), with: .color(c)) }
        rr(-13.5, -1.1, 5, 2.2, 1, vc(0x8a6238))
        rr(-10, -5.2, 20, 14, 4, vc(0x2f3b55, 0.18))
        switch i {
        case 0:
            rr(-10, -7, 20, 14, 4, vc(0xe8604a)); rr(-10, -7, 20, 4, 2, vc(0xffffff, 0.22))
            rr(0, -4.6, 9.4, 9.2, 4.6, vc(0xc9503c)); rr(8.2, -6.2, 2.6, 12.4, 1.2, vc(0xf5c93a))
            rr(-9.4, -6.4, 9, 12.8, 3, vc(0x2f3b55)); rr(-8, -5, 6.2, 4, 2, vc(0x4a5a80))
            g.fill(ellipsePath(5.2, 0, 3.3, 3.3), with: .color(vc(0x2f3b55))); g.fill(ellipsePath(5.2, 0, 1.8, 1.8), with: .color(vc(0x10182f)))
        case 1:
            rr(-10, -7, 20, 14, 4, vc(0x4fa3dc)); rr(-8, -5, 16, 10, 3, vc(0x3a82b8))
            for (x, c) in [(-4.2, 0xf5c93a), (4.2, 0xf2a6b8)] {
                g.fill(ellipsePath(x, 0, 3.7, 3.7), with: .color(vc(0xf3dcb8))); g.fill(ellipsePath(x - 0.5, 0, 2.7, 3.0), with: .color(vc(UInt32(c))))
            }
        case 2:
            rr(-10, -7, 20, 14, 4, vc(0x4fb8a0)); rr(-8, -5, 16, 10, 3, vc(0x3a9482))
            rr(-6.6, -3.6, 6.4, 6.4, 1.2, vc(0xe8604a)); g.fill(ellipsePath(4, 0.4, 3.3, 3.3), with: .color(vc(0xf5c93a))); g.fill(ellipsePath(4, 0.4, 1.3, 1.3), with: .color(vc(0xfbf3e2)))
        default:
            rr(-10, -7, 20, 14, 4, vc(0xf5c93a)); rr(-10, -7, 20, 4, 2, vc(0xffffff, 0.3))
            rr(-6.5, -4.6, 13, 9.2, 2.4, vc(0xe8604a)); rr(-2, -2, 4, 4, 1, vc(0xfbf3e2))
        }
    }
}
