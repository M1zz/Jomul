import SwiftUI

// 별밤 마을: 언덕 위 천문대, 얼굴 있는 달, 별자리. 등불 길이 언덕을 오르고, 등 켜진 작은 광장과 풀언덕에 밤 놀이가 있다.
enum NightArt {
    private static let pz1 = VBase(kind: .plaza, a: 0x5a6aa8), pz2 = VBase(kind: .plaza, a: 0x6a62a8), kn1 = VBase(kind: .knoll, a: 0x5f86b8, b: 0xfff3a0), kn2 = VBase(kind: .knoll, a: 0x5a94a4, b: 0xfff3a0)
    private static let cl = VBase(kind: .cloud, a: 0x8f9fd8, v: 1)

    static let portrait = VLayout(
        hz: 300,
        spots: [sp(108, 516, 96, pz1), sp(288, 640, 98, kn1), sp(104, 738, 98, kn2), sp(284, 404, 88, pz2), sp(96, 360, 70, cl),
                sp(298, 772, 80, pz1), sp(204, 704, 68, cl), sp(200, 470, 70, kn1), sp(306, 520, 68, pz2)],
        areas: [VArea(0, VKit.round((190, 372), 150, 62, seed: 2)), VArea(1, VKit.round((40, 640), 60, 24, seed: 4))],
        paths: [VPath(0, [(200, 890), (215, 800), (180, 690), (200, 580), (170, 470), (236, 400), (195, 340)])],
        props: [pr(.mark(1), 300, 196, 34), pr(.mark(0), 190, 340, 46), pr(.pine(5), 40, 318, 44), pr(.pine(5), 76, 300, 34), pr(.pine(5), 350, 326, 40), pr(.cottage(6), 330, 300, 30), pr(.cottage(6), 30, 450, 34),
                pr(.thing(.telescope), 250, 348, 11), pr(.thing(.owl), 360, 480, 10), pr(.thing(.fire), 190, 610, 9), pr(.thing(.tent), 36, 640, 15), pr(.thing(.deer), 360, 690, 12), pr(.pine(5), 364, 590, 40),
                pr(.thing(.star), 70, 190, 11), pr(.thing(.comet), 150, 170, 12), pr(.thing(.lantern), 240, 250, 9), pr(.lamp, 150, 650, 28), pr(.lamp, 240, 520, 26), pr(.pine(5), 20, 800, 46),
                prf(.pine(5), 372, 856, 64), prf(.pine(5), 20, 858, 56), prf(.lamp, 150, 852, 40), prf(.thing(.owl), 330, 848, 12)])

    static let landscape = VLayout(
        hz: 136,
        spots: [sp(200, 262, 92, pz1), sp(644, 262, 92, kn1), sp(316, 166, 82, kn2), sp(528, 166, 82, pz2), sp(422, 300, 80, cl),
                sp(152, 142, 64, cl), sp(694, 142, 64, pz1), sp(312, 308, 74, pz2), sp(532, 308, 74, kn1)],
        areas: [VArea(0, VKit.round((422, 186), 200, 46, seed: 2)), VArea(1, VKit.round((760, 330), 70, 22, seed: 4))],
        paths: [VPath(0, [(470, 430), (460, 350), (420, 250), (470, 220), (422, 180)])],
        props: [pr(.mark(1), 640, 86, 28), pr(.mark(0), 422, 180, 42), pr(.pine(5), 60, 170, 42), pr(.pine(5), 100, 156, 32), pr(.pine(5), 780, 170, 40), pr(.cottage(6), 750, 150, 28), pr(.cottage(6), 70, 260, 30),
                pr(.thing(.telescope), 478, 188, 10), pr(.thing(.owl), 110, 330, 10), pr(.thing(.fire), 420, 236, 8), pr(.thing(.tent), 770, 250, 14), pr(.thing(.deer), 740, 330, 11),
                pr(.thing(.star), 280, 60, 10), pr(.thing(.comet), 500, 50, 11), pr(.lamp, 380, 330, 24), pr(.lamp, 250, 200, 22),
                prf(.pine(5), 20, 400, 56), prf(.pine(5), 820, 400, 56), prf(.lamp, 620, 394, 34), prf(.thing(.owl), 90, 390, 11)])

    static let pad = VLayout(
        hz: 250,
        spots: [sp(170, 404, 104, pz1), sp(550, 404, 104, kn1), sp(250, 604, 106, kn2), sp(470, 604, 106, pz2), sp(360, 474, 84, cl),
                sp(108, 590, 84, cl), sp(612, 590, 84, pz1), sp(124, 276, 80, kn1), sp(596, 276, 80, pz2)],
        areas: [VArea(0, VKit.round((360, 330), 230, 80, seed: 2)), VArea(1, VKit.round((800, 600), 90, 30, seed: 4)), VArea(1, VKit.round((-90, 480), 70, 26, seed: 5))],
        paths: [VPath(0, [(380, 900), (370, 760), (360, 690), (330, 560), (360, 420), (400, 360), (360, 306)]), VPath(0, [(330, 560), (100, 680), (-100, 640), (-300, 660)]), VPath(0, [(360, 690), (640, 690), (860, 660), (1040, 680)])],
        props: [pr(.mark(1), 560, 136, 46), pr(.mark(0), 360, 308, 64), pr(.pine(5), 40, 330, 56), pr(.pine(5), 86, 310, 44), pr(.pine(5), 690, 330, 52), pr(.cottage(6), 640, 250, 36), pr(.cottage(6), 30, 480, 42),
                pr(.thing(.telescope), 450, 320, 14), pr(.thing(.owl), 700, 470, 12), pr(.thing(.fire), 360, 560, 11), pr(.thing(.tent), 20, 680, 20), pr(.thing(.deer), 700, 680, 15), pr(.pine(5), 690, 560, 48),
                pr(.thing(.star), 120, 130, 13), pr(.thing(.comet), 300, 110, 15), pr(.thing(.lantern), 470, 200, 11), pr(.lamp, 300, 690, 32), pr(.lamp, 430, 530, 30),
                pr(.cottage(6), -120, 380, 56), pr(.cottage(6), 840, 420, 54), pr(.pine(5), -160, 300, 60), pr(.pine(5), 880, 320, 60), pr(.pine(5), -60, 300, 40), pr(.pine(5), 800, 300, 44),
                pr(.thing(.tent), 830, 560, 20), pr(.thing(.fire), 790, 580, 10), pr(.thing(.deer), -90, 560, 15, flip: true), pr(.pine(5), -150, 640, 60), pr(.pine(5), 890, 700, 60), pr(.lamp, -40, 660, 30),
                pr(.thing(.star), 700, 90, 10), pr(.thing(.planet), -60, 110, 14),
                prf(.pine(5), 704, 736, 76), prf(.pine(5), 20, 736, 66), prf(.lamp, 300, 730, 46), prf(.thing(.owl), 620, 722, 14)])

    static let theme = VTheme(night: true, layouts: [portrait, landscape, pad], land: land, area: area, path: path, mark: mark, live: live, filler: 2, sparkle: 0xffe08a)

    private static let stars: [[(Double, Double)]] = [[(0.08, 0.5), (0.16, 0.32), (0.26, 0.4), (0.34, 0.2), (0.42, 0.3)], [(0.56, 0.62), (0.62, 0.44), (0.72, 0.5), (0.7, 0.7), (0.56, 0.62)], [(0.84, 0.3), (0.9, 0.48), (0.96, 0.36)]]
    private static func land(_ v: V, _ lay: VLayout) {
        let st = v.st
        VKit.outdoor(v, lay, sky: (0x141d3d, 0x3d4d8a), far: (0x2c3a70, 0x34447e), ground: (0x44589a, 0x3d5092, 0x364888), seed: 6.1)
        var sky = v.g; sky.clip(to: Path(CGRect(x: 0, y: 0, width: st.W, height: st.y(lay.hz - 20))))
        for i in 0..<60 {
            let x = st.W * vrand(i, 1), y = st.y(lay.hz - 30) * vrand(i, 2), r = (0.8 + vrand(i, 3) * 1.3) * st.u
            sky.fill(ellipsePath(x, y, r, r), with: .color(vc(0xfff3c4, 0.45 + 0.45 * sin(v.t * (1 + vrand(i, 4)) + Double(i)))))
        }
        // 별자리
        let top = max(st.y(st.top), 60 * st.u), h = st.y(lay.hz - 70) - top
        for (ci, con) in stars.enumerated() {
            let pts = con.map { CGPoint(x: st.W * $0.0, y: top + h * $0.1) }
            var line = Path(); line.addLines(pts)
            sky.stroke(line, with: .color(vc(0xfff3c4, 0.22)), lineWidth: 1.1 * st.u)
            for (i, p) in pts.enumerated() { var g = sky; g.translateBy(x: p.x, y: p.y); Pen(g: g, k: (3.6 + sin(v.t * 2 + Double(i + ci * 3)) * 1.0) * st.u).star(0, 0, 1, vc(0xfff3c4, 0.95), 0.2) }
        }
        // 별똥별
        let f = (v.t * 0.12).truncatingRemainder(dividingBy: 1)
        if f < 0.16 {
            let q = f / 0.16, x = st.W * (0.25 + 0.4 * q), y = top + h * (0.1 + 0.3 * q)
            var tail = Path(); tail.move(to: CGPoint(x: x, y: y)); tail.addLine(to: CGPoint(x: x - 46 * st.u, y: y - 22 * st.u))
            sky.stroke(tail, with: .linearGradient(Gradient(colors: [vc(0xffffff, 0.9 * sin(q * .pi)), vc(0xffffff, 0)]), startPoint: CGPoint(x: x, y: y), endPoint: CGPoint(x: x - 46 * st.u, y: y - 22 * st.u)), style: StrokeStyle(lineWidth: 2 * st.u, lineCap: .round))
        }
    }
    private static func area(_ v: V, _ a: VArea) {
        if a.kind == 0 { VKit.blob(v, a.pts, fill: vc(0x5068ac), rim: vc(0x2c3a70), lift: 5); VKit.blob(v, a.pts.map { ($0.0 * 0.7 + a.pts[0].0 * 0.3 - 40, $0.1 * 0.5 + a.pts[0].1 * 0.5 - 14) }, fill: vc(0x5c76b8, 0.6)) }
        else { VKit.blob(v, a.pts, fill: vc(0x2a3a78), rim: vc(0x6f86c8, 0.5), rimW: 3); VKit.shimmer(v, [(a.pts[0].0 - 40, a.pts[0].1), (a.pts[0].0 - 70, a.pts[0].1 + 8)], vc(0xfff3c4, 0.5)) }
    }
    private static func path(_ v: V, _ p: VPath, _ path: Path) {
        VKit.road(v, path, w: 16, edge: vc(0x2c3a70), fill: vc(0x7083c4))
        v.g.stroke(path, with: .color(vc(0xffe08a, 0.25)), style: StrokeStyle(lineWidth: 12 * v.st.u, lineCap: .round, dash: [0.1, 30 * v.st.u]))
        v.g.stroke(path, with: .color(vc(0xffe9a8, 0.7 + 0.25 * sin(v.t * 2))), style: StrokeStyle(lineWidth: 4.4 * v.st.u, lineCap: .round, dash: [0.1, 30 * v.st.u]))
    }
    private static func mark(_ v: V, _ kind: Int, _ g: GraphicsContext, _ k: Double, _ id: Int) {
        let d = Pen(g: g, k: k), t = v.t, a = v.a(id, 1.6), kick = sin(a * .pi)
        switch kind {
        case 0:   // 천문대
            VKit.shadow(g, k * 1.0, 0.2)
            d.e(0, -1.0, 1.5, 1.3, vc(0xfff3c4, 0.06))
            d.r(-0.8, -0.9, 1.6, 0.9, 0.06, vc(0xcfd8f0)); d.r(-0.8, -0.9, 0.5, 0.9, 0.06, vc(0xe3e9f8)); d.r(-0.86, -0.98, 1.72, 0.14, 0.06, vc(0x9aa8d0))
            d.dome(0, -0.96, 0.78, 0.82, vc(0xe9eefa)); d.dome(0, -0.96, 0.78 * 0.5, 0.82, vc(0xf6f8fd))
            let sx = sin(t * 0.2 + a * 5) * 0.3
            d.p([(sx - 0.13, -0.98), (sx * 0.7 - 0.1, -1.72), (sx * 0.7 + 0.1, -1.72), (sx + 0.13, -0.98)], vc(0x1f2a4d))
            let tb = d.turned(sx * 0.8, -1.5, -0.5 + sx)
            tb.r(0, -0.07, 0.56 + kick * 0.1, 0.14, 0.04, vc(0x4f8298)); tb.r(0.5 + kick * 0.1, -0.1, 0.12, 0.2, 0.04, vc(0xf5c93a))
            d.r(-0.14, -0.5, 0.28, 0.5, 0.14, vc(0x3a4a80)); d.r(-0.14, -0.2, 0.28, 0.2, 0, vc(0x3a4a80))
            for x in [-0.5, 0.5] { d.e(x, -0.52, 0.12, 0.12, vc(0xffe08a)); d.e(x, -0.52, 0.2, 0.2, vc(0xffe08a, 0.25)) }
            d.e(0, -1.8, 0.05, 0.05, vc(0xe8604a, 0.6 + 0.4 * sin(t * 3)))
        case 1:   // 달
            d.e(0, -1, 1.7 + sin(t) * 0.05, 1.7 + sin(t) * 0.05, vc(0xfff3c4, 0.08)); d.e(0, -1, 1.3, 1.3, vc(0xfff3c4, 0.12))
            d.e(0, -1, 1, 1, vc(0xfff0b8)); d.e(-0.4, -1.4, 0.2, 0.16, vc(0xf5dc90)); d.e(0.46, -0.5, 0.15, 0.12, vc(0xf5dc90)); d.e(0.5, -1.44, 0.1, 0.08, vc(0xf5dc90))
            if a > 0 { d.eyes(0, -1.08, 0.36, 0.1) } else { for s in [-1.0, 1.0] { var p = Path(); p.move(to: CGPoint(x: (s * 0.36 - 0.13) * k, y: -1.08 * k)); p.addQuadCurve(to: CGPoint(x: (s * 0.36 + 0.13) * k, y: -1.08 * k), control: CGPoint(x: s * 0.36 * k, y: -0.94 * k)); g.stroke(p, with: .color(.ink), style: StrokeStyle(lineWidth: 0.06 * k, lineCap: .round)) } }
            d.smile(0, -0.82, 0.16 + kick * 0.08); d.blush(0, -0.86, 0.6)
        default:  // 빈 자리: 불 켜진 오두막과 소나무
            var p = g; p.translateBy(x: -k * 0.42, y: -k * 0.04); VKit.pine(p, k * 0.8, 5, t)
            var c = g; c.translateBy(x: k * 0.12, y: 0); VKit.cottage(c, k * 0.62, 6, v.lit(id), t)
        }
    }
    private static func live(_ v: V, _ lay: VLayout, _ paths: [Path]) {
        if let p = paths.first { VKit.walkers(v, p, lay, styles: [3, 5], k: 14, speed: 0.025) }
        // 반딧불이
        for i in 0..<14 {
            let x = v.st.left + (v.st.right - v.st.left) * vrand(i, 7) + sin(v.t * 0.5 + Double(i)) * 14, y = lay.hz + 40 + (v.st.bottom - lay.hz - 60) * vrand(i, 8) + cos(v.t * 0.7 + Double(i) * 2) * 10
            let o = 0.5 + 0.5 * sin(v.t * 2.2 + Double(i) * 1.9), g = v.at(x, y)
            g.fill(ellipsePath(0, 0, 5, 5), with: .color(vc(0xfff3a0, 0.18 * o))); g.fill(ellipsePath(0, 0, 1.7, 1.7), with: .color(vc(0xfff3a0, 0.4 + 0.6 * o)))
        }
    }
}

// 소꿉 마을: 김 나는 주전자 찻집을 둘러싼 먹거리 장터. 줄무늬 차양 가게들이 마당을 빙 두르고, 가운데엔 파라솔 탁자가 놓였다.
enum MarketArt {
    private static let b1 = VBase(kind: .booth, a: 0xe8604a, b: 0xfbf3e2), b2 = VBase(kind: .booth, a: 0x4fb8a0, b: 0xfbf3e2), b3 = VBase(kind: .booth, a: 0xf2a6b8, b: 0xfbf3e2)
    private static let b4 = VBase(kind: .booth, a: 0x4fa3dc, b: 0xfbf3e2), b5 = VBase(kind: .booth, a: 0xf5b93a, b: 0xfbf3e2), b6 = VBase(kind: .booth, a: 0x9a7fd0, b: 0xfbf3e2)
    private static let t1 = VBase(kind: .table, a: 0xf2a6b8, b: 0xfffaf0), t2 = VBase(kind: .table, a: 0x8fd0c0, b: 0xfffaf0), h1 = VBase(kind: .house, a: 0xe8604a, b: 0xfdeedd)

    static let portrait = VLayout(
        hz: 232,
        spots: [sp(78, 322, 76, b1), sp(312, 322, 76, b2), sp(132, 442, 76, t1), sp(258, 442, 76, t2), sp(74, 552, 80, b3),
                sp(316, 552, 80, b4), sp(195, 604, 82, h1), sp(98, 734, 90, b5), sp(292, 734, 90, b6)],
        areas: [VArea(0, VKit.round((195, 520), 150, 190, seed: 1)), VArea(1, [(20, 244), (150, 250)]), VArea(1, [(240, 250), (370, 244)]), VArea(1, [(40, 490), (350, 490)]), VArea(1, [(50, 670), (340, 670)])],
        paths: [VPath(0, [(196, 890), (198, 800), (192, 690), (150, 520), (195, 380), (195, 320)])],
        props: [pr(.mark(0), 195, 310, 50), pr(.tree(3), 24, 262, 40), pr(.tree(3), 368, 260, 38), pr(.mark(1), 195, 500, 24), pr(.thing(.icecream), 30, 640, 10), pr(.thing(.donut), 362, 640, 10),
                pr(.thing(.bread), 366, 440, 9), pr(.flower(3), 24, 440, 13), pr(.lamp, 150, 380, 24), pr(.lamp, 240, 380, 24), pr(.thing(.cake), 196, 720, 9), pr(.bush(3), 20, 780, 24),
                prf(.mark(2), 44, 850, 44), prf(.flower(3), 110, 848, 18), prf(.bush(3), 372, 852, 40), prf(.thing(.icecream), 320, 846, 12)])

    static let landscape = VLayout(
        hz: 112,
        spots: [sp(200, 152, 72, b1), sp(644, 152, 72, b2), sp(310, 138, 70, b3), sp(534, 138, 70, b4), sp(176, 266, 82, b5),
                sp(668, 266, 82, b6), sp(298, 304, 84, t1), sp(546, 304, 84, t2), sp(422, 300, 78, h1)],
        areas: [VArea(0, VKit.round((422, 240), 330, 100, seed: 1)), VArea(1, [(250, 40), (420, 50)]), VArea(1, [(424, 50), (600, 40)]), VArea(1, [(230, 216), (400, 226)]), VArea(1, [(444, 226), (614, 216)])],
        paths: [VPath(0, [(470, 430), (466, 360), (480, 250), (422, 200), (422, 160)])],
        props: [pr(.mark(0), 422, 172, 44), pr(.tree(3), 70, 150, 40), pr(.tree(3), 776, 146, 40), pr(.mark(1), 422, 244, 20), pr(.thing(.icecream), 90, 300, 10), pr(.thing(.donut), 760, 300, 10),
                pr(.thing(.bread), 250, 230, 8), pr(.lamp, 366, 190, 22), pr(.lamp, 478, 190, 22), pr(.thing(.cake), 600, 240, 8), pr(.bush(3), 800, 240, 22),
                prf(.mark(2), 50, 396, 40), prf(.flower(3), 120, 390, 16), prf(.bush(3), 810, 396, 38), prf(.thing(.icecream), 740, 390, 11)])

    static let pad = VLayout(
        hz: 196,
        spots: [sp(150, 304, 94, b1), sp(570, 304, 94, b2), sp(246, 440, 90, t1), sp(474, 440, 90, t2), sp(106, 520, 98, b3),
                sp(614, 520, 98, b4), sp(360, 566, 92, h1), sp(206, 652, 100, b5), sp(514, 652, 100, b6)],
        areas: [VArea(0, VKit.round((360, 500), 330, 200, seed: 1)), VArea(1, [(40, 160), (250, 180)]), VArea(1, [(254, 180), (466, 180)]), VArea(1, [(470, 180), (690, 160)]), VArea(1, [(120, 400), (600, 400)])],
        paths: [VPath(0, [(380, 900), (370, 760), (364, 680), (310, 520), (360, 400), (360, 300)]), VPath(0, [(310, 520), (60, 600), (-120, 580), (-320, 600)]), VPath(0, [(364, 680), (680, 600), (860, 580), (1040, 600)])],
        props: [pr(.mark(0), 360, 296, 74), pr(.tree(3), 40, 240, 52), pr(.tree(3), 690, 236, 50), pr(.mark(1), 360, 470, 30), pr(.thing(.icecream), 30, 620, 13), pr(.thing(.donut), 690, 620, 13),
                pr(.thing(.bread), 690, 420, 11), pr(.flower(3), 30, 420, 16), pr(.lamp, 280, 370, 30), pr(.lamp, 440, 370, 30), pr(.thing(.cake), 360, 690, 11), pr(.bush(3), 690, 700, 28),
                pr(.thing(.stall), -90, 420, 26), pr(.thing(.stall), 830, 440, 26), pr(.cottage(0), -120, 300, 60), pr(.cottage(5), 850, 300, 58), pr(.mark(1), -70, 640, 28), pr(.mark(1), 800, 660, 28),
                pr(.tree(3), -160, 520, 52), pr(.tree(3), 890, 540, 52), pr(.mark(2), 770, 540, 34), pr(.thing(.oven), -30, 540, 14), pr(.cottage(2), 770, 230, 42), pr(.cottage(3), -40, 230, 42),
                prf(.mark(2), 50, 728, 54), prf(.flower(3), 130, 724, 22), prf(.bush(3), 700, 730, 46), prf(.thing(.icecream), 620, 722, 14)])

    static let theme = VTheme(layouts: [portrait, landscape, pad], land: land, area: area, path: path, mark: mark, live: live, filler: 2)

    private static func land(_ v: V, _ lay: VLayout) {
        VKit.outdoor(v, lay, sky: (0xfbd3bc, 0xfff5e8), far: (0xfde8da, 0xf9d6c4), ground: (0xf7dcb8, 0xf4d2a8, 0xf0c898), seed: 7.3)
        VKit.clouds(v, [(lay.hz - 130, 28, 5), (lay.hz - 84, 18, 3)], vc(0xfffaf4))
    }
    private static func area(_ v: V, _ a: VArea) {
        if a.kind == 1 { VKit.bunting(v, a.pts[0], a.pts[1], sag: 9, colors: [0xfff0a8, 0xf2a6b8, 0x9fd8e8, 0xfffaf0]); return }
        // 장터 마당: 크림색 돌바닥
        VKit.blob(v, a.pts, fill: vc(0xfff4e0), rim: vc(0xe3bb8a, 0.7), lift: 3)
        var g = v.g; g.clip(to: v.smooth(a.pts, closed: true))
        let x0 = a.pts.map { $0.0 }.min() ?? 0, x1 = a.pts.map { $0.0 }.max() ?? 0, y0 = a.pts.map { $0.1 }.min() ?? 0, y1 = a.pts.map { $0.1 }.max() ?? 0
        var y = y0, row = 0
        while y < y1 { var x = x0 + (row % 2 == 0 ? 0 : 17); while x < x1 { g.fill(ellipsePath(v.st.x(x), v.st.y(y), 9 * v.st.u, 4 * v.st.u), with: .color(vc(0xf7dcb8, 0.5))); x += 34 }; y += 17; row += 1 }
    }
    private static func path(_ v: V, _ p: VPath, _ path: Path) { VKit.road(v, path, w: 20, edge: vc(0xdba878), fill: vc(0xfbe6c8), dash: vc(0xffffff, 0.9)) }
    private static func mark(_ v: V, _ kind: Int, _ g: GraphicsContext, _ k: Double, _ id: Int) {
        let d = Pen(g: g, k: k), t = v.t, a = v.a(id, 1.4), kick = sin(a * .pi), cream = vc(0xfffaf0)
        switch kind {
        case 0:   // 빵집: 굴뚝에서 김이 오르고, 지붕 위에 큰 빵 간판이 섰다
            VKit.shadow(g, k * 1.3)
            d.e(0, -0.04, 1.3, 0.18, vc(0xf3dcb8))
            // 굴뚝과 연기
            d.r(0.62, -1.62, 0.26, 0.5, 0.03, vc(0xc9705a)); d.r(0.58, -1.68, 0.34, 0.1, 0.03, vc(0x8f4a3a))
            for i in 0..<3 { let f = (t * 0.3 + Double(i) / 3).truncatingRemainder(dividingBy: 1); d.e(0.75 + sin(f * 6) * 0.08, -1.74 - f * (0.6 + kick * 0.5), 0.09 + f * 0.12, 0.09 + f * 0.12, vc(0xffffff, 0.7 * (1 - f))) }
            // 벽과 기와지붕
            d.r(-1.12, -1.1, 2.24, 1.1, 0.05, cream); d.r(-1.12, -0.12, 2.24, 0.12, 0.03, vc(0xe9dcc4))
            d.p([(-1.3, -1.04), (-0.92, -1.48), (0.92, -1.48), (1.3, -1.04)], vc(0xe8604a)); d.r(-1.3, -1.1, 2.6, 0.1, 0.04, vc(0xc9503c))
            for x in [-0.6, 0.0, 0.6] { d.e(x, -1.26, 0.16, 0.05, vc(0xf28a6e, 0.7)) }
            // 지붕 위 빵 간판
            let sy = -1.52 - kick * 0.14
            d.e(0, sy, 0.46, 0.3, vc(0xd9953f)); d.e(-0.14, sy - 0.12, 0.2, 0.07, vc(0xf2c988), -0.2)
            for x in [-0.18, 0.0, 0.18] { d.l([(x - 0.04, sy - 0.02), (x + 0.04, sy + 0.12)], vc(0xf2c988), 0.05) }
            // 빵이 놓인 진열창
            for s in [-1.0, 1.0] {
                d.r(s * 0.72 - 0.3, -0.8, 0.6, 0.5, 0.05, vc(0xbfe6f4)); d.r(s * 0.72 - 0.3, -0.8, 0.6, 0.08, 0.04, vc(0xdff3fa)); d.r(s * 0.72 - 0.34, -0.33, 0.68, 0.07, 0.03, vc(0xc99a62))
                for (i, x) in [-0.15, 0.03, 0.18].enumerated() { d.e(s * 0.72 + x, -0.4 - Double(i % 2) * 0.02, 0.085, 0.065, vc(i == 1 ? 0xe6ad5c : 0xd9953f)) }
            }
            d.r(-0.2, -0.56, 0.4, 0.5, 0.2, vc(0x8a6238)); d.r(-0.2, -0.3, 0.4, 0.26, 0, vc(0x8a6238)); d.e(0.1, -0.26, 0.03, 0.03, vc(0xf5c93a))
            awn(d, -1.12, 1.12, -0.98, 0.14)
        case 1:   // 파라솔 탁자
            VKit.shadow(g, k * 0.8, 0.09)
            for s in [-1.0, 1.0] { d.r(s * 0.66 - 0.12, -0.3, 0.24, 0.3, 0.06, vc(0xc99a62)); d.e(s * 0.66, -0.3, 0.16, 0.06, vc(0xe6c48f)) }
            d.r(-0.05, -0.5, 0.1, 0.5, 0.03, vc(0xc99a62)); d.e(0, -0.5, 0.42, 0.1, vc(0xfffaf0)); d.e(0.1, -0.56, 0.06, 0.05, vc(0xf2a6b8))
            d.r(-0.025, -1.5, 0.05, 1.0, 0.02, vc(0x8a6238))
            let top = d.turned(0, -1.3, sin(t * 1.3) * 0.03 + kick * sin(a * 14) * 0.3)
            top.dome(0, 0, 0.82, 0.4, vc(0xe8604a)); top.dome(0, 0, 0.5, 0.4, cream); top.dome(0, 0, 0.18, 0.4, vc(0xe8604a)); top.e(0, -0.42, 0.05, 0.05, vc(0xf5c93a))
        default:  // 과일 수레
            VKit.shadow(g, k * 0.9)
            for x in [-0.5, 0.5] { d.r(x - 0.03, -1.3, 0.06, 1.0, 0.02, vc(0x8a6238)) }
            d.r(-0.7, -0.62, 1.4, 0.44, 0.06, vc(0xddb987)); d.r(-0.74, -0.68, 1.48, 0.1, 0.04, vc(0xc99a62))
            for (i, c) in [0xe8604a, 0xf5c93a, 0x8fd39a, 0xf28a3a, 0xe8604a].enumerated() { d.e(-0.5 + Double(i) * 0.25, -0.76 - Double(i % 2) * 0.05 - kick * 0.1 * Double(i % 2), 0.13, 0.12, vc(UInt32(c))) }
            awn(d, -0.74, 0.74, -1.42, 0.18)
            for x in [-0.4, 0.4] { d.e(x, -0.14, 0.17, 0.17, vc(0x8a6238)); d.e(x, -0.14, 0.07, 0.07, vc(0xf5c93a)) }
        }
    }
    private static func awn(_ d: Pen, _ x0: Double, _ x1: Double, _ y: Double, _ h: Double) {
        let n = 6, w = (x1 - x0) / Double(n)
        for i in 0..<n { let c = i % 2 == 0 ? vc(0xe8604a) : vc(0xfffaf0); d.r(x0 + w * Double(i), y, w, h, 0, c); d.e(x0 + w * (Double(i) + 0.5), y + h, w / 2, w * 0.36, c) }
    }
    private static func live(_ v: V, _ lay: VLayout, _ paths: [Path]) {
        if let p = paths.first { VKit.walkers(v, p, lay, styles: [5, 0, 6, 2], k: 15, speed: 0.03) }
        if paths.count > 1 { VKit.walkers(v, paths[1], lay, styles: [1, 3], k: 15, seed: 4) }
        VKit.birds(v, n: 2, y: lay.hz - 100)
    }
}

// 장난감 가게: 줄무늬 차양과 진열창이 있는 가게 앞마당. 붉은 양탄자가 문까지 이어지고, 진열장·탁자·깔개 위에 새 장난감이 놓여 있다.
enum ToyShopArt {
    private static let s1 = VBase(kind: .shelf, a: 0xe8604a, b: 0xfdeedd), s2 = VBase(kind: .shelf, a: 0x4fa3dc, b: 0xeaf5fb), s3 = VBase(kind: .shelf, a: 0x4fb8a0, b: 0xeef8ee), s4 = VBase(kind: .shelf, a: 0x9a7fd0, b: 0xf4eefb)
    private static let m1 = VBase(kind: .mat, a: 0xf5c93a, b: 0xfffaf0, v: 1), m2 = VBase(kind: .mat, a: 0xf2a6b8, b: 0xfffaf0), tb = VBase(kind: .table, a: 0x4fa3dc, b: 0xfffaf0), tb2 = VBase(kind: .table, a: 0xe8604a, b: 0xfffaf0), bl = VBase(kind: .block)

    static let portrait = VLayout(
        hz: 236,
        spots: [sp(104, 430, 76, s1), sp(286, 430, 76, s2), sp(72, 546, 82, m1), sp(318, 546, 82, tb), sp(195, 556, 80, bl),
                sp(110, 652, 86, s3), sp(280, 652, 86, m2), sp(76, 756, 88, tb2), sp(314, 756, 88, s4)],
        areas: [VArea(0, VKit.round((195, 600), 230, 250, seed: 1)), VArea(1, [(10, 150), (190, 170)]), VArea(1, [(200, 170), (380, 150)])],
        paths: [VPath(0, [(195, 890), (195, 760), (195, 600), (195, 470), (195, 350)])],
        props: [pr(.mark(0), 195, 350, 66), pr(.mark(1), 132, 366, 22), pr(.mark(1), 258, 366, 22, flip: true), pr(.mark(3), 30, 400, 30), pr(.mark(3), 362, 400, 30), pr(.tree(1), 24, 300, 40), pr(.tree(1), 368, 300, 40),
                pr(.thing(.robot), 196, 690, 12), pr(.thing(.ball), 22, 640, 11), pr(.thing(.car), 366, 640, 11), pr(.thing(.duck), 196, 800, 10),
                prf(.mark(2), 40, 850, 40), prf(.thing(.rocket), 110, 848, 16), prf(.mark(2), 356, 852, 36, flip: true), prf(.thing(.balloon), 300, 800, 14)])

    static let landscape = VLayout(
        hz: 118,
        spots: [sp(200, 154, 72, s1), sp(644, 154, 72, s2), sp(170, 266, 82, m1), sp(674, 266, 82, tb), sp(278, 306, 82, s3),
                sp(566, 306, 82, bl), sp(422, 304, 76, m2), sp(294, 216, 66, tb2), sp(550, 216, 66, s4)],
        areas: [VArea(0, VKit.round((422, 290), 420, 130, seed: 1)), VArea(1, [(250, 30), (420, 42)]), VArea(1, [(424, 42), (600, 30)])],
        paths: [VPath(0, [(422, 430), (422, 330), (422, 250), (422, 180)])],
        props: [pr(.mark(0), 422, 182, 50), pr(.mark(1), 372, 196, 18), pr(.mark(1), 472, 196, 18, flip: true), pr(.mark(3), 110, 150, 26), pr(.mark(3), 736, 150, 26), pr(.tree(1), 60, 160, 40), pr(.tree(1), 790, 160, 40),
                pr(.thing(.robot), 100, 300, 11), pr(.thing(.ball), 250, 340, 10), pr(.thing(.car), 610, 344, 10), pr(.thing(.duck), 760, 320, 10),
                prf(.mark(2), 46, 396, 38), prf(.thing(.rocket), 130, 392, 15), prf(.mark(2), 800, 396, 36, flip: true)])

    static let pad = VLayout(
        hz: 206,
        spots: [sp(118, 340, 92, s1), sp(602, 340, 92, s2), sp(230, 462, 92, m1), sp(490, 462, 92, tb), sp(360, 528, 90, bl),
                sp(100, 528, 98, tb2), sp(620, 528, 98, s3), sp(210, 652, 100, s4), sp(510, 652, 100, m2)],
        areas: [VArea(0, VKit.round((360, 560), 460, 260, seed: 1)), VArea(1, [(40, 110), (250, 136)]), VArea(1, [(254, 136), (466, 136)]), VArea(1, [(470, 136), (690, 110)])],
        paths: [VPath(0, [(360, 900), (360, 760), (360, 600), (360, 460), (360, 340)])],
        props: [pr(.mark(0), 360, 340, 92), pr(.mark(1), 276, 366, 28), pr(.mark(1), 444, 366, 28, flip: true), pr(.mark(3), 24, 420, 36), pr(.mark(3), 700, 420, 36), pr(.tree(1), 30, 270, 50), pr(.tree(1), 694, 270, 50),
                pr(.thing(.robot), 360, 680, 15), pr(.thing(.ball), 30, 630, 14), pr(.thing(.car), 700, 630, 14), pr(.thing(.duck), 300, 590, 12), pr(.thing(.dino), 430, 596, 14),
                pr(.cottage(1), -130, 330, 70), pr(.cottage(4), 850, 330, 70), pr(.cottage(2), -40, 260, 46), pr(.cottage(0), 780, 256, 46), pr(.mark(2), -80, 520, 40), pr(.mark(2), 810, 540, 40, flip: true),
                pr(.thing(.train), -90, 650, 18), pr(.thing(.bear), 800, 660, 18), pr(.lamp, -20, 420, 32), pr(.lamp, 750, 430, 32), pr(.tree(1), -170, 460, 52), pr(.tree(1), 890, 470, 52), pr(.thing(.plane), 130, 150, 15),
                prf(.mark(2), 50, 728, 50), prf(.thing(.rocket), 140, 724, 20), prf(.mark(2), 690, 730, 46, flip: true), prf(.thing(.balloon), 600, 660, 17)])

    static let theme = VTheme(layouts: [portrait, landscape, pad], land: land, area: area, path: path, mark: mark, live: live, filler: 2)

    private static func land(_ v: V, _ lay: VLayout) {
        VKit.outdoor(v, lay, sky: (0xb9e3ee, 0xf2fbf8), far: (0xd6eeec, 0xc2e4e2), ground: (0xcfeee4, 0xc2e8dc, 0xb5e1d3), seed: 8.4)
        VKit.clouds(v, [(lay.hz - 150, 28, 5), (lay.hz - 100, 18, 3)])
    }
    private static func area(_ v: V, _ a: VArea) {
        if a.kind == 1 { VKit.bunting(v, a.pts[0], a.pts[1], sag: 10); return }
        // 바둑판 앞마당
        VKit.blob(v, a.pts, fill: vc(0xfffaf0), rim: vc(0x8fc8bc, 0.7), lift: 3)
        var g = v.g; g.clip(to: v.smooth(a.pts, closed: true))
        let x0 = a.pts.map { $0.0 }.min() ?? 0, x1 = a.pts.map { $0.0 }.max() ?? 0, y0 = a.pts.map { $0.1 }.min() ?? 0, y1 = a.pts.map { $0.1 }.max() ?? 0
        var y = y0, row = 0
        while y < y1 {
            var x = x0 + (row % 2 == 0 ? 0 : 30)
            while x < x1 { g.fill(Pen(g: g, k: 1).path([(v.st.x(x), v.st.y(y - 11)), (v.st.x(x + 30), v.st.y(y)), (v.st.x(x), v.st.y(y + 11)), (v.st.x(x - 30), v.st.y(y))]), with: .color(vc(0xfbe3d6, 0.75))); x += 60 }
            y += 11; row += 1
        }
    }
    private static func path(_ v: V, _ p: VPath, _ path: Path) {
        v.stroke(path.offsetBy(dx: 0, dy: 2 * v.st.u), vc(0xb8402e), 31); v.stroke(path, vc(0xf5c93a), 30); v.stroke(path, vc(0xe8604a), 24)
    }
    private static func mark(_ v: V, _ kind: Int, _ g: GraphicsContext, _ k: Double, _ id: Int) {
        let d = Pen(g: g, k: k), t = v.t, a = v.a(id, 1.4), kick = sin(a * .pi), cream = vc(0xfffaf0)
        switch kind {
        case 0:   // 장난감 가게
            VKit.shadow(g, k * 2.0)
            d.r(-1.9, -1.3, 3.8, 1.3, 0.05, cream); d.r(-1.9, -0.14, 3.8, 0.14, 0.03, vc(0xe9dcc4))
            d.r(-2.0, -1.84, 4.0, 0.56, 0.1, vc(0x4fb8a0)); d.r(-2.0, -1.84, 4.0, 0.12, 0.06, vc(0x7fd0bc))
            d.dome(0, -1.8, 0.66, 0.5 + kick * 0.06, vc(0xe8604a)); d.dome(0, -1.8, 0.52, 0.38 + kick * 0.06, cream); d.star(0, -1.98 - kick * 0.04, 0.2, vc(0xf5c93a), sin(t) * 0.15 + a * 6)
            for (x, c) in [(-1.3, 0xf5c93a), (-0.9, 0xfffaf0), (0.9, 0xfffaf0), (1.3, 0xf5c93a)] { d.star(x, -1.55, 0.11, vc(UInt32(c))) }
            for i in 0..<16 { let on = (Int(t * 2) + i) % 3 == 0; d.e(-1.86 + Double(i) * 0.248, -1.26, 0.045, 0.045, vc([0xf5c93a, 0xe8604a, 0x4fa3dc][i % 3], on ? 1 : 0.45)) }
            // 진열창과 그 안의 장난감
            for s in [-1.0, 1.0] {
                d.r(s * 1.14 - 0.56, -0.94, 1.12, 0.72, 0.06, vc(0xbfe6f4)); d.r(s * 1.14 - 0.56, -0.94, 1.12, 0.1, 0.04, vc(0xdff3fa))
                d.r(s * 1.14 - 0.62, -0.24, 1.24, 0.08, 0.03, vc(0xc99a62))
            }
            Things.draw(d.turned(-1.36, -0.24, 0).g, .bear, k: k * 0.22, a: a, on: false, t: t); Things.draw(d.turned(-0.9, -0.24, 0).g, .rocket, k: k * 0.2, a: 0, on: false, t: t)
            Things.draw(d.turned(0.92, -0.24, 0).g, .robot, k: k * 0.22, a: a, on: true, t: t); Things.draw(d.turned(1.38, -0.24, 0).g, .ball, k: k * 0.2, a: 0, on: false, t: t)
            awn(d, -1.9, 1.9, -1.24, 0.2, 12)
            d.r(-0.36, -0.9, 0.72, 0.9, 0.3, vc(0x3f9a88)); d.r(-0.36, -0.4, 0.72, 0.4, 0, vc(0x3f9a88)); d.e(0, -0.58, 0.17, 0.17, vc(0xdff3fa)); d.e(0.24, -0.3, 0.035, 0.035, vc(0xf5c93a))
            for s in [-1.0, 1.0] { d.l([(s * 1.9, -1.84), (s * 1.9, -2.2)], vc(0x8a6238), 0.03); d.p([(s * 1.9, -2.2), (s * 1.9 + 0.26, -2.13 + sin(t * 3) * 0.02), (s * 1.9, -2.04)], vc(s < 0 ? 0xe8604a : 0x4fa3dc)) }
        case 1:   // 장난감 병정
            VKit.shadow(g, k * 0.4)
            let hop = abs(kick) * 0.2
            d.r(-0.24, -0.4 - hop, 0.2, 0.4, 0.05, vc(0x2f3b55)); d.r(0.04, -0.4 - hop, 0.2, 0.4, 0.05, vc(0x2f3b55))
            d.r(-0.3, -1.0 - hop, 0.6, 0.64, 0.1, vc(0xe8604a)); d.r(-0.3, -0.52 - hop, 0.6, 0.08, 0.02, cream); for y in [-0.9, -0.74] { d.e(0, y - hop, 0.04, 0.04, vc(0xf5c93a)) }
            d.l([(0.3, -0.92 - hop), (0.44, -0.6 - hop)], vc(0xe8604a), 0.12); d.l([(-0.3, -0.92 - hop), (-0.42, -1.2 - hop - kick * 0.2)], vc(0xe8604a), 0.12)
            d.e(0, -1.2 - hop, 0.25, 0.24, vc(0xf3dcb8)); d.r(-0.24, -1.86 - hop, 0.48, 0.56, 0.12, vc(0x2f3b55)); d.r(-0.27, -1.38 - hop, 0.54, 0.08, 0.03, vc(0xf5c93a))
            for s in [-1.0, 1.0] { d.e(s * 0.09, -1.2 - hop, 0.03, 0.04, .ink); d.e(s * 0.16, -1.12 - hop, 0.05, 0.035, vc(0xe9867a, 0.6)) }
        case 2:   // 선물 더미
            VKit.shadow(g, k * 0.9)
            Things.draw(d.turned(-0.3, 0, 0).g, .gift, k: k * 0.56, a: a, on: false, t: t)
            var h = d.turned(0.42, 0, 0).g; h.scaleBy(x: 0.8, y: 0.8)
            let dd = Pen(g: h, k: k)
            dd.r(-0.4, -0.6, 0.8, 0.6, 0.05, vc(0xf5c93a)); dd.r(-0.45, -0.72, 0.9, 0.16, 0.04, vc(0xe9b83a)); dd.r(-0.07, -0.72, 0.14, 0.72, 0, vc(0x9a7fd0)); for s in [-1.0, 1.0] { dd.e(s * 0.14, -0.82, 0.15, 0.09, vc(0x9a7fd0), s * -0.4) }
        default:  // 풍선 다발
            VKit.shadow(g, k * 0.3)
            d.r(-0.03, -0.8, 0.06, 0.8, 0.02, vc(0x8a6238))
            for (i, c) in [0xe8604a, 0xf5c93a, 0x4fa3dc, 0xf2a6b8, 0x4fb8a0].enumerated() {
                let x = -0.4 + Double(i) * 0.2 + sin(t * 1.3 + Double(i)) * 0.04, y = -1.5 - (i % 2 == 0 ? 0.0 : 0.26) - kick * 0.2
                d.l([(0, -0.8), (x, y + 0.24)], vc(0x8a6238, 0.5), 0.015); d.e(x, y, 0.2, 0.25, vc(UInt32(c))); d.e(x - 0.06, y - 0.08, 0.05, 0.07, vc(0xffffff, 0.5))
            }
        }
    }
    private static func awn(_ d: Pen, _ x0: Double, _ x1: Double, _ y: Double, _ h: Double, _ n: Int) {
        let w = (x1 - x0) / Double(n)
        for i in 0..<n { let c = i % 2 == 0 ? vc(0xe8604a) : vc(0xfffaf0); d.p([(x0 + w * Double(i) + 0.03, y), (x0 + w * Double(i + 1) + 0.03, y), (x0 + w * Double(i + 1), y + h), (x0 + w * Double(i), y + h)], c); d.e(x0 + w * (Double(i) + 0.5), y + h, w / 2, w * 0.34, c) }
    }
    private static func live(_ v: V, _ lay: VLayout, _ paths: [Path]) {
        if let p = paths.first { VKit.walkers(v, p, lay, styles: [0, 5, 1, 6], k: 15, speed: 0.03) }
        VKit.birds(v, n: 2, y: lay.hz - 120)
    }
}
