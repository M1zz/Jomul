import SwiftUI

// 물과 바람: 등대가 지키는 작은 만. 풍차 언덕과 모래밭이 있는 뭍, 바다 위 섬과 나무 부두에 놀이가 흩어져 있고 돛단배가 오간다.
enum BayArt {
    private static let be1 = VBase(kind: .beach, a: 0xe8604a, b: 0xfbf3e2), be2 = VBase(kind: .beach, a: 0x4fa3dc, b: 0xfbf3e2), be3 = VBase(kind: .beach, a: 0xf5c93a, b: 0xfbf3e2)
    private static let pl = VBase(kind: .plot, a: 0x9fdca8), is1 = VBase(kind: .island, a: 0x9fdca8), is2 = VBase(kind: .island, a: 0xb4e3b0), pi = VBase(kind: .pier)

    static let portrait = VLayout(
        hz: 232,
        spots: [sp(88, 334, 78, be1), sp(212, 318, 76, pl), sp(314, 354, 74, is1), sp(104, 522, 82, be2), sp(238, 476, 80, pi),
                sp(316, 566, 82, is2), sp(84, 738, 92, is1), sp(300, 738, 92, pi), sp(194, 632, 84, is2)],
        areas: [VArea(0, [(-60, 244), (120, 236), (262, 262), (292, 336), (226, 420), (160, 474), (150, 560), (70, 624), (-60, 640)]), VArea(2, VKit.round((340, 264), 44, 22, seed: 1))],
        paths: [VPath(0, [(224, 440), (180, 404), (130, 400), (96, 440), (60, 420), (56, 320)]), VPath(1, [(460, 470), (380, 452), (300, 462), (262, 640), (200, 710), (110, 660), (-60, 700)])],
        props: [pr(.thing(.windmill), 40, 300, 22), pr(.mark(0), 344, 268, 32), pr(.thing(.palm), 150, 300, 20), pr(.thing(.palm), 26, 560, 22), pr(.tree(0), 110, 258, 34), pr(.bush(0), 250, 268, 22),
                pr(.thing(.shell), 150, 590, 8), pr(.thing(.starfish), 44, 598, 8), pr(.thing(.crab), 190, 420, 8), pr(.mark(1), 364, 670, 20), pr(.thing(.whale), 366, 470, 13),
                pr(.thing(.kite), 80, 170, 14), pr(.cloud, 280, 150, 26), pr(.flower(1), 76, 430, 13), pr(.thing(.sandcastle), 40, 490, 11),
                prf(.rock, 30, 850, 50), prf(.thing(.palm), 366, 852, 32), prf(.thing(.shell), 76, 846, 11), prf(.thing(.starfish), 320, 846, 11)])

    static let landscape = VLayout(
        hz: 112,
        spots: [sp(190, 160, 72, be1), sp(330, 150, 70, pl), sp(470, 160, 72, be3), sp(170, 270, 82, be2), sp(420, 268, 80, pi),
                sp(560, 298, 84, is1), sp(690, 236, 78, is2), sp(300, 306, 80, pi), sp(740, 318, 72, is1)],
        areas: [VArea(0, [(-80, 124), (300, 112), (520, 124), (592, 172), (520, 220), (380, 240), (310, 280), (190, 334), (-80, 344)]), VArea(2, VKit.round((760, 140), 50, 20, seed: 1))],
        paths: [VPath(0, [(400, 240), (330, 210), (250, 214), (120, 220), (80, 150)]), VPath(1, [(900, 200), (760, 196), (620, 190), (490, 300), (400, 350), (300, 364), (100, 380)])],
        props: [pr(.thing(.windmill), 70, 150, 20), pr(.mark(0), 764, 144, 30), pr(.thing(.palm), 260, 150, 18), pr(.thing(.palm), 60, 300, 20), pr(.tree(0), 400, 140, 30), pr(.bush(0), 540, 150, 20),
                pr(.thing(.shell), 250, 300, 8), pr(.thing(.starfish), 100, 320, 8), pr(.thing(.crab), 340, 230, 8), pr(.mark(1), 640, 340, 18), pr(.thing(.whale), 620, 160, 12),
                pr(.thing(.kite), 300, 60, 12), pr(.cloud, 520, 50, 24), pr(.thing(.sandcastle), 110, 250, 10),
                prf(.rock, 40, 394, 44), prf(.thing(.palm), 812, 398, 30), prf(.thing(.shell), 96, 390, 10)])

    static let pad = VLayout(
        hz: 196,
        spots: [sp(110, 300, 94, be1), sp(296, 286, 92, pl), sp(130, 470, 96, be2), sp(330, 404, 90, be3), sp(408, 524, 96, pi),
                sp(584, 430, 96, is1), sp(560, 624, 100, is2), sp(150, 634, 98, be1), sp(360, 644, 96, is1)],
        areas: [VArea(0, [(-300, 214), (200, 196), (420, 226), (500, 320), (430, 430), (310, 478), (250, 570), (230, 700), (120, 760), (-300, 760)]), VArea(2, VKit.round((660, 250), 60, 26, seed: 1)), VArea(1, VKit.round((830, 600), 90, 40, seed: 3))],
        paths: [VPath(0, [(390, 480), (300, 470), (220, 400), (200, 300), (60, 360), (20, 250)]), VPath(1, [(500, 340), (760, 360), (700, 530), (470, 590), (280, 730), (100, 820)])],
        props: [pr(.thing(.windmill), 10, 250, 30), pr(.mark(0), 664, 256, 40), pr(.thing(.palm), 210, 250, 26), pr(.thing(.palm), 30, 560, 28), pr(.tree(0), 400, 240, 44), pr(.bush(0), 120, 226, 28), pr(.tree(0), -90, 280, 50),
                pr(.thing(.shell), 250, 520, 10), pr(.thing(.starfish), 50, 610, 10), pr(.thing(.crab), 260, 350, 10), pr(.mark(1), 680, 560, 24), pr(.thing(.whale), 760, 420, 18), pr(.mark(2), 830, 300, 30),
                pr(.thing(.kite), 120, 110, 17), pr(.cloud, 420, 90, 34), pr(.cloud, 760, 130, 26), pr(.thing(.sandcastle), 230, 590, 14), pr(.cottage(1), -110, 440, 60), pr(.cottage(0), -40, 640, 56),
                pr(.thing(.palm), 840, 590, 26), pr(.thing(.crab), 800, 600, 9), pr(.flower(1), 60, 420, 16), pr(.thing(.umbrella), -60, 560, 20),
                prf(.rock, 30, 726, 60), prf(.thing(.palm), 700, 734, 40), prf(.thing(.shell), 100, 722, 13), prf(.thing(.starfish), 620, 722, 13)])

    static let theme = VTheme(layouts: [portrait, landscape, pad], land: land, area: area, path: path, mark: mark, live: live, filler: 2)

    private static func land(_ v: V, _ lay: VLayout) {
        VKit.outdoor(v, lay, sky: (0xbfe3f2, 0xf0f9fb), far: (0xcfe6ee, 0xb9dcd6), ground: (0xa9deec, 0x97d4e8, 0x86c9e2), seed: 3.1, farH: 0.55)
        let g = v.at(v.st.dw * 0.44, max(lay.hz - 140, v.st.top + 44))
        g.fill(ellipsePath(0, 0, 32, 32), with: .color(vc(0xfff3c4, 0.5))); g.fill(ellipsePath(0, 0, 21, 21), with: .color(vc(0xf9dd7a)))
        VKit.clouds(v, [(lay.hz - 120, 28, 6), (lay.hz - 70, 18, 4)])
        // 물비늘
        var pts: [(Double, Double)] = []
        for i in 0..<26 { pts.append((v.st.left + (v.st.right - v.st.left) * vrand(i, 5), lay.hz + 30 + (v.st.bottom - lay.hz - 30) * vrand(i, 6))) }
        VKit.shimmer(v, pts, vc(0xffffff, 0.45))
    }
    private static func area(_ v: V, _ a: VArea) {
        switch a.kind {
        case 0:   // 뭍: 물가 거품, 모래, 풀밭
            VKit.blob(v, a.pts, fill: vc(0xf6e6b8), rim: vc(0xffffff, 0.55), rimW: 5 + sin(v.t * 1.2) * 1.5)
            let c = a.pts.reduce((0.0, 0.0)) { ($0.0 + $1.0 / Double(a.pts.count), $0.1 + $1.1 / Double(a.pts.count)) }
            VKit.blob(v, a.pts.map { (c.0 + ($0.0 - c.0) * 0.86 - 14, c.1 + ($0.1 - c.1) * 0.76 - 8) }, fill: vc(0xb4e3b0))
            VKit.blob(v, a.pts.map { (c.0 + ($0.0 - c.0) * 0.6 - 30, c.1 + ($0.1 - c.1) * 0.5 - 24) }, fill: vc(0xc4eabc, 0.7))
        case 1: VKit.blob(v, a.pts, fill: vc(0xf6e6b8), rim: vc(0xffffff, 0.5), rimW: 5)
        default: VKit.blob(v, a.pts, fill: vc(0xb8b3ab), rim: vc(0xffffff, 0.5), rimW: 4); VKit.blob(v, a.pts.map { ($0.0 - 4, $0.1 - 5) }, fill: vc(0xcbc6be))
        }
    }
    private static func path(_ v: V, _ p: VPath, _ path: Path) {
        if p.kind == 0 { VKit.road(v, path, w: 13, edge: vc(0xd9c08a), fill: vc(0xfdf3d4)) }
        else { v.stroke(path, vc(0xffffff, 0.4), 2, dash: [3, 12]) }
    }
    private static func mark(_ v: V, _ kind: Int, _ g: GraphicsContext, _ k: Double, _ id: Int) {
        let d = Pen(g: g, k: k), t = v.t, a = v.a(id, 1.4), kick = sin(a * .pi)
        switch kind {
        case 0:   // 등대: 빛줄기가 천천히 돈다
            let on = v.lit(id) || a > 0
            let sweep = sin(t * 0.5) * 0.5
            for s in [-1.0, 1.0] {
                let b = d.turned(0, -2.25, sweep * s * 0.3)
                b.p([(s * 0.2, -0.08), (s * 3.2, -0.6), (s * 3.2, 0.5), (s * 0.2, 0.08)], vc(0xfff3c4, on ? 0.5 : 0.22))
            }
            Things.draw(g, .lighthouse, k: k, a: a, on: false, t: t)
            d.r(-0.3, -2.5, 0.6, 0.42, 0.05, vc(0xffe08a)); d.e(0, -2.29, 0.14 + kick * 0.05, 0.14 + kick * 0.05, vc(0xffffff, 0.9))
            d.p([(-0.42, -2.5), (0, -2.95), (0.42, -2.5)], .coral)
        case 1:   // 부표
            let b = d.turned(0, 0, sin(t * 1.5) * 0.14 + kick * sin(a * 16) * 0.5)
            d.e(0, 0.02, 0.7, 0.14, vc(0xffffff, 0.45))
            b.p([(-0.4, 0), (-0.26, -0.56), (0.26, -0.56), (0.4, 0)], vc(0xe8604a)); b.r(-0.33, -0.34, 0.66, 0.12, 0, vc(0xfbf6ea))
            b.r(-0.04, -1.0, 0.08, 0.46, 0.02, vc(0x5a6a7a)); b.e(0, -1.06, 0.11, 0.11, vc(0xf5c93a))
        default:  // 돛단배
            d.e(0, 0.04, 0.9, 0.16, vc(0xffffff, 0.4))
            Things.draw(d.turned(0, -0.04, 0).g, .boat, k: k * 0.5, a: a, on: false, t: t)
        }
    }
    private static func live(_ v: V, _ lay: VLayout, _ paths: [Path]) {
        if let p = paths.first { VKit.walkers(v, p, lay, styles: [1, 6], k: 14) }
        if paths.count > 1 {   // 뱃길을 오가는 돛단배
            for i in 0..<2 {
                let ph = v.t * 0.03 + Double(i) * 2.6, (p, _) = v.along(paths[1], 0.5 + 0.46 * sin(ph))
                var g = v.on(p, v.depth(Double(p.y), lay.hz)); if cos(ph) > 0 { g.scaleBy(x: -1, y: 1) }
                g.fill(ellipsePath(0, 1, 15, 3), with: .color(vc(0xffffff, 0.4)))
                Things.draw(g, .boat, k: 10, a: 0, on: false, t: v.t + Double(i))
            }
        }
        VKit.birds(v, n: 3, y: lay.hz - 90, speed: 24)
    }
}

// 돌봄 마을: 시계탑 마을 회관에서 내려오는 큰길과 분수 광장. 길 양쪽에 가게들(병원·미용실·우체국·소방서…)이 늘어서 있다.
enum CareArt {
    private static let h1 = VBase(kind: .house, a: 0xe8604a, b: 0xfdf3e0), h2 = VBase(kind: .house, a: 0x4fa3dc, b: 0xf3f8fb), h3 = VBase(kind: .house, a: 0x4fb8a0, b: 0xf6f8ea), h4 = VBase(kind: .house, a: 0x9a7fd0, b: 0xf6f0fb)
    private static let b1 = VBase(kind: .booth, a: 0xf2a6b8, b: 0xfbf3e2), b2 = VBase(kind: .booth, a: 0xf5b93a, b: 0xfbf3e2), p1 = VBase(kind: .plot, a: 0x9fdca8, v: 1), p2 = VBase(kind: .plot, a: 0xa8e0b0)

    static let portrait = VLayout(
        hz: 228,
        spots: [sp(76, 318, 78, h1), sp(314, 318, 78, b1), sp(108, 436, 76, h2), sp(282, 436, 76, h1), sp(80, 560, 82, b2),
                sp(310, 560, 82, h3), sp(86, 742, 92, p1), sp(304, 742, 92, p2), sp(195, 668, 82, h4)],
        areas: [VArea(0, VKit.round((195, 546), 62, 40, seed: 1))],
        paths: [VPath(0, [(196, 880), (200, 780), (190, 700), (195, 546), (198, 420), (195, 310)]), VPath(0, [(-40, 648), (80, 640), (190, 660), (300, 642), (430, 652)])],
        props: [pr(.mark(0), 195, 304, 54), pr(.mark(1), 195, 556, 30), pr(.tree(0), 26, 258, 44), pr(.tree(6), 366, 254, 42), pr(.pine(1), 120, 246, 30), pr(.pine(1), 276, 244, 28),
                pr(.lamp, 150, 500, 28), pr(.lamp, 240, 600, 30), pr(.mark(3), 240, 716, 18), pr(.mark(2), 144, 628, 20), pr(.tree(0), 22, 660, 44), pr(.tree(6), 368, 656, 44),
                pr(.flower(0), 150, 380, 13), pr(.flower(1), 242, 384, 13), pr(.bush(0), 360, 480, 24), pr(.thing(.car), 60, 660, 12), pr(.thing(.bee), 150, 700, 8),
                prf(.bush(0), 18, 850, 40), prf(.flower(0), 56, 848, 18), prf(.tree(0), 374, 854, 56), prf(.flower(1), 324, 848, 18), prf(.lamp, 140, 852, 40)])

    static let landscape = VLayout(
        hz: 112,
        spots: [sp(200, 152, 72, h1), sp(644, 152, 72, b1), sp(310, 138, 70, h2), sp(534, 138, 70, h1), sp(176, 266, 82, b2),
                sp(668, 266, 82, h3), sp(298, 304, 84, p1), sp(546, 304, 84, p2), sp(422, 308, 74, h4)],
        areas: [VArea(0, VKit.round((422, 232), 70, 30, seed: 1))],
        paths: [VPath(0, [(424, 430), (420, 300), (422, 232), (422, 130)]), VPath(0, [(-40, 236), (120, 228), (300, 236), (422, 232), (560, 236), (740, 228), (890, 236)])],
        props: [pr(.mark(0), 422, 150, 46), pr(.mark(1), 422, 244, 26), pr(.tree(0), 70, 150, 40), pr(.tree(6), 776, 146, 40), pr(.pine(1), 130, 120, 26), pr(.pine(1), 720, 122, 26),
                pr(.lamp, 366, 216, 24), pr(.lamp, 478, 216, 24), pr(.mark(3), 480, 276, 16), pr(.mark(2), 600, 216, 18), pr(.tree(0), 60, 330, 40), pr(.tree(6), 790, 330, 40),
                pr(.flower(0), 250, 220, 12), pr(.thing(.car), 250, 250, 11), pr(.bush(0), 110, 290, 22),
                prf(.bush(0), 30, 394, 36), prf(.flower(0), 100, 390, 16), prf(.tree(0), 810, 398, 50), prf(.lamp, 640, 394, 34)])

    static let pad = VLayout(
        hz: 196,
        spots: [sp(150, 304, 94, h1), sp(570, 304, 94, b1), sp(240, 436, 92, h2), sp(480, 436, 92, h1), sp(108, 524, 98, b2),
                sp(612, 524, 98, h3), sp(200, 652, 100, p1), sp(520, 652, 100, p2), sp(360, 640, 96, h4)],
        areas: [VArea(0, VKit.round((360, 500), 74, 46, seed: 1))],
        paths: [VPath(0, [(364, 900), (360, 760), (360, 500), (362, 400), (360, 290)]), VPath(0, [(-320, 590), (-80, 580), (150, 596), (360, 580), (570, 596), (800, 580), (1040, 590)])],
        props: [pr(.mark(0), 360, 286, 76), pr(.mark(1), 360, 514, 38), pr(.tree(0), 40, 240, 54), pr(.tree(6), 690, 236, 52), pr(.pine(1), 250, 222, 38), pr(.pine(1), 470, 220, 36),
                pr(.lamp, 290, 470, 30), pr(.lamp, 430, 560, 32), pr(.mark(3), 440, 690, 22), pr(.mark(2), 280, 560, 24), pr(.tree(0), 30, 640, 54), pr(.tree(6), 696, 640, 54),
                pr(.flower(0), 300, 360, 15), pr(.flower(1), 424, 364, 15), pr(.bush(0), 690, 420, 28), pr(.thing(.car), -40, 600, 15), pr(.thing(.bus), 800, 606, 18), pr(.thing(.bee), 300, 700, 9),
                pr(.cottage(0), -120, 400, 66), pr(.cottage(1), 850, 400, 62), pr(.cottage(3), -50, 250, 46), pr(.cottage(4), 790, 256, 44), pr(.tree(0), -160, 520, 50), pr(.tree(6), 880, 530, 52),
                pr(.mark(2), -90, 520, 24), pr(.lamp, 760, 520, 30), pr(.thing(.sheep), -100, 690, 15), pr(.fence(0), -100, 716, 160),
                prf(.bush(0), 20, 726, 46), prf(.flower(0), 80, 724, 22), prf(.tree(0), 704, 732, 66), prf(.flower(1), 620, 724, 20), prf(.lamp, 300, 730, 46)])

    static let theme = VTheme(layouts: [portrait, landscape, pad], land: land, area: area, path: path, mark: mark, live: live, filler: 4)

    private static func land(_ v: V, _ lay: VLayout) {
        VKit.outdoor(v, lay, sky: (0xc4ebd8, 0xf2fbf4), far: (0xd4eedc, 0xbfe5c8), ground: (0xb6e4b4, 0xa9dea9, 0x9cd69f), seed: 5.2)
        VKit.clouds(v, [(lay.hz - 130, 30, 5), (lay.hz - 80, 20, 3.5)])
    }
    private static func area(_ v: V, _ a: VArea) {
        VKit.blob(v, a.pts, fill: vc(0xe6edf2), rim: vc(0xa8b8c8), lift: 3)
        VKit.blob(v, a.pts.map { ($0.0 * 0.78 + a.pts[0].0 * 0.22 - 14, $0.1 * 0.7 + a.pts[0].1 * 0.3) }, fill: vc(0xf4f7f9, 0.8))
    }
    private static func path(_ v: V, _ p: VPath, _ path: Path) {
        VKit.road(v, path, w: 22, edge: vc(0xa8b8c8), fill: vc(0xdde6ee))
        v.g.stroke(path, with: .color(vc(0xffffff, 0.75)), style: StrokeStyle(lineWidth: 15 * v.st.u, lineCap: .butt, dash: [1.6 * v.st.u, 9 * v.st.u]))
        v.stroke(path, vc(0xdde6ee), 5)
    }
    private static func mark(_ v: V, _ kind: Int, _ g: GraphicsContext, _ k: Double, _ id: Int) {
        let d = Pen(g: g, k: k), t = v.t, a = v.a(id, 1.4), kick = sin(a * .pi), cream = vc(0xfffaf0)
        switch kind {
        case 0:   // 동물 병원: 시계탑 아래 초록 십자 간판, 지붕의 발자국, 하트 깃발
            VKit.shadow(g, k * 1.3)
            d.r(-1.15, -0.9, 2.3, 0.9, 0.05, cream); d.r(-1.15, -0.14, 2.3, 0.14, 0.03, vc(0xe9eef2))
            d.p([(-1.3, -0.86), (-1.05, -1.22), (1.05, -1.22), (1.3, -0.86)], vc(0x4fb8a0)); d.p([(-1.3, -0.86), (-1.05, -1.22), (-0.3, -1.22), (-0.5, -0.86)], vc(0x7fd0bc))
            d.r(-0.36, -1.9, 0.72, 1.9, 0.05, cream); d.r(-0.36, -1.9, 0.2, 1.9, 0.05, vc(0xffffff))
            d.p([(-0.46, -1.88), (0, -2.42), (0.46, -1.88)], vc(0xe8604a)); d.p([(-0.46, -1.88), (0, -2.42), (-0.16, -1.88)], vc(0xf08a76)); d.e(0, -2.44, 0.07, 0.07, vc(0xf5c93a))
            d.e(0, -1.5, 0.26, 0.26, vc(0x2f3b55)); d.e(0, -1.5, 0.21, 0.21, cream)
            for i in 0..<4 { let q = Double(i) * .pi / 2; d.e(cos(q) * 0.16, -1.5 + sin(q) * 0.16, 0.022, 0.022, .ink) }
            d.turned(0, -1.5, t * 0.3 + a * 12.6).r(-0.014, -0.17, 0.028, 0.17, 0.01, .ink); d.turned(0, -1.5, t * 0.025 + a * 1.05).r(-0.02, -0.11, 0.04, 0.11, 0.01, vc(0xe8604a))
            d.r(-0.22, -0.66, 0.44, 0.66, 0.22, vc(0x8a6238)); d.r(-0.22, -0.3, 0.44, 0.3, 0, vc(0x8a6238)); d.r(-0.36, -0.05, 0.72, 0.07, 0.02, vc(0xd9d3c8))
            for x in [-0.92, -0.62, 0.62, 0.92] { d.r(x - 0.1, -0.66, 0.2, 0.32, 0.1, vc(0x9fd0e8)); d.r(x - 0.13, -0.3, 0.26, 0.07, 0.02, vc(0xe8604a)); d.e(x - 0.06, -0.33, 0.04, 0.04, vc(0xf5c93a)); d.e(x + 0.06, -0.33, 0.04, 0.04, vc(0xf2a6b8)) }
            // 초록 십자 간판(탑)과 지붕의 발자국
            d.e(0, -0.96, 0.2, 0.2, vc(0x4fb8a0)); d.e(0, -0.96, 0.16, 0.16, cream)
            d.r(-0.04, -1.08, 0.08, 0.24, 0.015, vc(0x4fb8a0)); d.r(-0.12, -1.0, 0.24, 0.08, 0.015, vc(0x4fb8a0))
            for x in [-0.82, 0.82] {
                d.e(x, -1.0, 0.075, 0.06, cream)
                for (dx, dy) in [(-0.085, -0.06), (-0.03, -0.115), (0.03, -0.115), (0.085, -0.06)] { d.e(x + dx, -1.0 + dy, 0.028, 0.034, cream) }
            }
            // 하트 깃발
            d.l([(0.7, -1.2), (0.7, -1.62)], vc(0x8a6238), 0.03); d.p([(0.7, -1.62), (1.0, -1.54 + sin(t * 3) * 0.02), (0.7, -1.44)], cream)
            for s in [-1.0, 1.0] { d.e(0.8 + s * 0.026, -1.555, 0.032, 0.032, vc(0xe8604a)) }
            d.p([(0.745, -1.55), (0.855, -1.55), (0.8, -1.48)], vc(0xe8604a))
        case 1:   // 분수
            d.e(0, 0.04, 1.06, 0.34, vc(0x2f3b55, 0.1)); d.e(0, 0, 1.0, 0.32, vc(0xc9d3dc)); d.e(0, -0.08, 1.0, 0.3, vc(0xe6edf2)); d.e(0, -0.1, 0.84, 0.23, vc(0x8fd0e8)); d.e(-0.2, -0.14, 0.4, 0.08, vc(0xbfe6f4))
            d.r(-0.08, -0.7, 0.16, 0.6, 0.04, vc(0xe6edf2)); d.e(0, -0.7, 0.36, 0.1, vc(0xc9d3dc)); d.e(0, -0.74, 0.36, 0.09, vc(0xe6edf2)); d.e(0, -0.75, 0.27, 0.06, vc(0x8fd0e8))
            let h = 0.5 + sin(t * 2) * 0.05 + kick * 0.5
            for s in [-1.0, 0.0, 1.0] {
                var p = Path(); p.move(to: CGPoint(x: 0, y: -0.76 * k)); p.addQuadCurve(to: CGPoint(x: s * 0.46 * k, y: -0.16 * k), control: CGPoint(x: s * 0.3 * k, y: (-0.8 - h * 1.2) * k))
                g.stroke(p, with: .color(vc(0xffffff, 0.85)), style: StrokeStyle(lineWidth: 0.05 * k, lineCap: .round))
            }
            d.l([(0, -0.76), (0, -0.8 - h * 0.7)], vc(0xffffff, 0.9), 0.06)
            for i in 0..<3 { let f = (t * 0.7 + Double(i) / 3).truncatingRemainder(dividingBy: 1); g.stroke(ellipsePath((Double(i) - 1) * 0.46 * k, -0.14 * k, f * 0.2 * k, f * 0.06 * k), with: .color(vc(0xffffff, 0.8 * (1 - f))), lineWidth: 0.025 * k) }
        case 2:   // 벤치
            VKit.shadow(g, k * 0.8, 0.08)
            for x in [-0.6, 0.6] { d.r(x - 0.05, -0.4, 0.1, 0.4, 0.03, vc(0x5a6a7a)) }
            d.r(-0.8, -0.48, 1.6, 0.12, 0.05, vc(0xc99a62)); d.r(-0.8, -0.92, 1.6, 0.1, 0.05, vc(0xc99a62)); d.r(-0.8, -0.74, 1.6, 0.1, 0.05, vc(0xddb987))
            for x in [-0.7, 0.7] { d.r(x - 0.04, -0.95, 0.08, 0.5, 0.03, vc(0x5a6a7a)) }
        case 3:   // 우체통
            VKit.shadow(g, k * 0.5, 0.1)
            d.r(-0.1, -0.5, 0.2, 0.5, 0.04, vc(0xc9503c)); d.r(-0.4, -1.3 - kick * 0.08, 0.8, 0.86, 0.3, vc(0xe8604a)); d.r(-0.4, -0.86 - kick * 0.08, 0.8, 0.42, 0.06, vc(0xe8604a))
            d.r(-0.26, -1.02 - kick * 0.08, 0.52, 0.08, 0.04, vc(0x2f3b55)); d.r(-0.2, -0.82 - kick * 0.08, 0.4, 0.24, 0.03, cream); d.p([(-0.2, -0.82 - kick * 0.08), (0, -0.68 - kick * 0.08), (0.2, -0.82 - kick * 0.08)], vc(0xe9d9c0))
        default:  // 빈 자리: 작은 공원
            // 길 한가운데의 둥근 꽃밭
            d.e(0, 0.02, 0.62, 0.2, vc(0xa8b8c8)); d.e(0, -0.03, 0.62, 0.19, vc(0xf4f7f9)); d.e(0, -0.05, 0.5, 0.14, vc(0x8fd39a))
            for (i, x) in [-0.34, -0.12, 0.14, 0.36].enumerated() { var f = g; f.translateBy(x: x * k, y: (-0.02 - Double(i % 2) * 0.05) * k); VKit.flower(f, k * (0.26 + kick * 0.06), i + 1, t + Double(i)) }
            var tr = g; tr.translateBy(x: 0, y: -0.08 * k); VKit.tree(tr, k * 0.62, 0, t)
        }
    }
    private static func live(_ v: V, _ lay: VLayout, _ paths: [Path]) {
        if let p = paths.first { VKit.walkers(v, p, lay, styles: [0, 2, 5], k: 15) }
        if paths.count > 1 { VKit.walkers(v, paths[1], lay, styles: [1, 4, 7], k: 15, speed: 0.03, seed: 3) }
        VKit.birds(v, n: 2, y: lay.hz - 100)
    }
}

// 놀이 마당: 한가운데 큰 천막, 멀리 도는 대관람차, 깃발 줄이 걸린 장터. 천막과 가판, 나무 무대에서 놀이가 열린다.
enum FairArt {
    private static let t1 = VBase(kind: .tent, a: 0xe8604a, b: 0xfbf3e2), t2 = VBase(kind: .tent, a: 0x4fa3dc, b: 0xfbf3e2), t3 = VBase(kind: .tent, a: 0x4fb8a0, b: 0xfbf3e2)
    private static let b1 = VBase(kind: .booth, a: 0x9a7fd0, b: 0xfbf3e2), b2 = VBase(kind: .booth, a: 0xe8604a, b: 0xfbf3e2), d1 = VBase(kind: .deck, a: 0x4fa3dc, b: 0xe8604a), d2 = VBase(kind: .deck, a: 0x4fb8a0, b: 0xf2a6b8)

    static let portrait = VLayout(
        hz: 232,
        spots: [sp(84, 310, 78, t1), sp(310, 356, 74, d1), sp(80, 552, 84, b1), sp(312, 552, 84, t2), sp(86, 742, 92, t3),
                sp(304, 742, 92, b2), sp(196, 282, 72, b2), sp(195, 640, 84, d2), sp(195, 752, 64, d1)],
        areas: [VArea(0, VKit.round((195, 470), 120, 96, seed: 1)), VArea(1, [(20, 236), (190, 244)]), VArea(1, [(120, 600), (270, 600)])],
        paths: [VPath(0, [(195, 372), (286, 406), (310, 474), (280, 540), (195, 566), (110, 540), (80, 474), (104, 406)], closed: true), VPath(0, [(196, 890), (200, 800), (190, 700), (195, 566)])],
        props: [pr(.mark(1), 318, 300, 44), pr(.mark(0), 195, 510, 58), pr(.tree(7), 24, 262, 40), pr(.thing(.balloon), 110, 176, 15), pr(.thing(.swing), 30, 452, 14), pr(.thing(.slide), 362, 660, 15),
                pr(.thing(.icecream), 150, 610, 9), pr(.thing(.pinwheel), 248, 600, 12), pr(.bush(7), 22, 650, 26), pr(.thing(.pinwheel), 142, 390, 11), pr(.flower(3), 250, 380, 13), pr(.tree(7), 370, 470, 36),
                prf(.mark(2), 195, 850, 54), prf(.thing(.pinwheel), 40, 850, 20), prf(.bush(7), 370, 852, 40), prf(.thing(.icecream), 330, 846, 12)])

    static let landscape = VLayout(
        hz: 110,
        spots: [sp(172, 266, 82, b1), sp(672, 266, 82, t2), sp(298, 304, 84, t3), sp(546, 304, 84, b2), sp(196, 150, 72, t1),
                sp(630, 150, 72, d1), sp(318, 136, 70, b2), sp(540, 136, 70, d2), sp(776, 300, 72, d1)],
        areas: [VArea(0, VKit.round((422, 226), 130, 60, seed: 1)), VArea(1, [(250, 40), (420, 50)]), VArea(1, [(424, 50), (600, 40)])],
        paths: [VPath(0, [(422, 166), (530, 180), (568, 228), (530, 270), (422, 286), (314, 270), (276, 228), (314, 180)], closed: true), VPath(0, [(470, 430), (460, 350), (422, 286)])],
        props: [pr(.mark(1), 752, 150, 40), pr(.mark(0), 422, 254, 52), pr(.tree(7), 60, 150, 40), pr(.thing(.balloon), 110, 80, 13), pr(.thing(.swing), 80, 300, 13), pr(.thing(.slide), 800, 230, 13),
                pr(.thing(.icecream), 250, 220, 8), pr(.thing(.pinwheel), 600, 232, 11), pr(.bush(7), 720, 360, 22), pr(.flower(3), 380, 330, 12),
                prf(.thing(.pinwheel), 40, 394, 18), prf(.bush(7), 810, 396, 38), prf(.thing(.icecream), 130, 390, 11)])

    static let pad = VLayout(
        hz: 196,
        spots: [sp(140, 304, 94, t1), sp(604, 340, 92, d1), sp(104, 480, 98, b1), sp(616, 500, 98, t2), sp(200, 650, 100, t3),
                sp(520, 650, 100, b2), sp(330, 246, 88, b2), sp(360, 626, 94, d2), sp(476, 256, 86, d1)],
        areas: [VArea(0, VKit.round((360, 430), 190, 130, seed: 1)), VArea(1, [(40, 150), (250, 170)]), VArea(1, [(254, 170), (466, 170)]), VArea(1, [(470, 170), (690, 150)])],
        paths: [VPath(0, [(360, 300), (480, 340), (530, 430), (480, 520), (360, 556), (240, 520), (190, 430), (240, 340)], closed: true), VPath(0, [(380, 900), (370, 760), (362, 660), (360, 556)]),
                VPath(0, [(530, 430), (700, 440), (860, 420), (1040, 440)]), VPath(0, [(190, 430), (20, 440), (-140, 420), (-320, 440)])],
        props: [pr(.mark(1), 690, 290, 58), pr(.mark(0), 360, 480, 80), pr(.tree(7), 30, 250, 52), pr(.thing(.balloon), 150, 120, 18), pr(.thing(.balloon), 560, 100, 14), pr(.thing(.swing), 30, 600, 18), pr(.thing(.slide), 700, 630, 19),
                pr(.thing(.icecream), 260, 590, 11), pr(.thing(.pinwheel), 470, 590, 14), pr(.bush(7), 30, 400, 30), pr(.thing(.pinwheel), 250, 330, 14), pr(.flower(3), 470, 350, 15),
                pr(.mark(3), -60, 420, 34), pr(.mark(3), 800, 520, 34), pr(.thing(.tent), -120, 300, 36), pr(.thing(.tent), 850, 320, 32), pr(.tree(7), -150, 600, 54), pr(.tree(7), 870, 660, 54),
                pr(.thing(.stall), -90, 640, 22), pr(.thing(.pinwheel), 780, 400, 14), pr(.cottage(2), -40, 240, 44),
                prf(.mark(2), 362, 730, 66), prf(.thing(.pinwheel), 60, 726, 24), prf(.bush(7), 700, 730, 46), prf(.thing(.icecream), 620, 722, 14)])

    static let theme = VTheme(layouts: [portrait, landscape, pad], land: land, area: area, path: path, mark: mark, live: live, filler: 3, sparkle: 0xffffff)

    private static func land(_ v: V, _ lay: VLayout) {
        VKit.outdoor(v, lay, sky: (0xfbdc9a, 0xfff6dc), far: (0xfbe9b4, 0xf7dc94), ground: (0xf7d774, 0xf5cf5e, 0xf2c64c), seed: 4.4)
        VKit.clouds(v, [(lay.hz - 130, 28, 5)], vc(0xfffaf0))
    }
    private static func area(_ v: V, _ a: VArea) {
        if a.kind == 1 { VKit.bunting(v, a.pts[0], a.pts[1], sag: 10); return }
        VKit.blob(v, a.pts, fill: vc(0xfbe9a8), rim: vc(0xe9b83a, 0.6), lift: 3)
    }
    private static func path(_ v: V, _ p: VPath, _ path: Path) { VKit.road(v, path, w: 20, edge: vc(0xd9a02e, 0.7), fill: vc(0xfff4d0), dash: vc(0xf2a6b8)) }
    private static func mark(_ v: V, _ kind: Int, _ g: GraphicsContext, _ k: Double, _ id: Int) {
        let d = Pen(g: g, k: k), t = v.t, a = v.a(id, 1.6), kick = sin(a * .pi), cream = vc(0xfffaf0)
        switch kind {
        case 0:   // 큰 천막
            VKit.shadow(g, k * 1.4)
            d.r(-1.2, -0.8, 2.4, 0.8, 0.04, cream)
            for i in 0..<8 where i % 2 == 0 { d.r(-1.2 + Double(i) * 0.3, -0.8, 0.3, 0.8, 0, vc(0xe8604a)) }
            d.p([(-0.26, 0), (-0.2, -0.56), (0, -0.7), (0.2, -0.56), (0.26, 0)], vc(0x7a3a2e)); d.p([(-0.26, 0), (-0.2, -0.56), (0, -0.7), (-0.06, -0.3)], vc(0xf5c93a)); d.p([(0.26, 0), (0.2, -0.56), (0, -0.7), (0.06, -0.3)], vc(0xf5c93a))
            let n = 8, w = 2.6 / Double(n)
            for i in 0..<n {
                let x0 = -1.3 + w * Double(i), x1 = x0 + w, c = i % 2 == 0 ? vc(0xe8604a) : cream
                d.p([(x0 * 0.1, -1.7 - kick * 0.06), (x1 * 0.1, -1.7 - kick * 0.06), (x1, -0.8), (x0, -0.8)], c); d.e((x0 + x1) / 2, -0.8, w / 2, 0.1, c)
            }
            d.l([(0, -1.7 - kick * 0.06), (0, -2.1 - kick * 0.06)], vc(0x8a6238), 0.035)
            d.p([(0, -2.1 - kick * 0.06), (0.36, -2.02 - kick * 0.06 + sin(t * 3) * 0.02), (0, -1.92 - kick * 0.06)], vc(0x4fa3dc))
            for s in [-1.0, 1.0] { d.l([(s * 1.26, -0.86), (s * 1.26, -1.3)], vc(0x8a6238), 0.03); d.p([(s * 1.26, -1.3), (s * 1.26 + 0.24, -1.24), (s * 1.26, -1.16)], vc(0xf5c93a)) }
        case 1:   // 대관람차
            VKit.shadow(g, k * 0.8)
            d.l([(-0.6, 0), (0, -1.3), (0.6, 0)], vc(0x8f7ac8), 0.09)
            let spin = t * 0.25 + a * a * 5
            var ring = g; ring.translateBy(x: 0, y: -1.3 * k)
            ring.stroke(ellipsePath(0, 0, k, k), with: .color(vc(0xe8604a)), lineWidth: 0.07 * k); ring.stroke(ellipsePath(0, 0, k * 0.62, k * 0.62), with: .color(vc(0xf5c93a)), lineWidth: 0.04 * k)
            for i in 0..<8 { let q = spin + Double(i) * .pi / 4; var l = Path(); l.move(to: .zero); l.addLine(to: CGPoint(x: cos(q) * k, y: sin(q) * k)); ring.stroke(l, with: .color(vc(0xfffaf0, 0.9)), lineWidth: 0.03 * k) }
            for (i, c) in [0xe8604a, 0x4fa3dc, 0xf5c93a, 0x4fb8a0, 0xf2a6b8, 0x9a7fd0, 0xf28a3a, 0x6fb6d8].enumerated() {
                let q = spin + Double(i) * .pi / 4, x = cos(q), y = -1.3 + sin(q)
                d.dome(x, y + 0.06, 0.15, 0.13, vc(UInt32(c))); d.r(x - 0.15, y + 0.06, 0.3, 0.14, 0.05, vc(UInt32(c))); d.r(x - 0.1, y + 0.02, 0.2, 0.06, 0.02, cream)
            }
            d.e(0, -1.3, 0.14, 0.14, vc(0xf5c93a)); d.e(0, -1.3, 0.06, 0.06, cream)
        case 2:   // 들어가는 문
            for s in [-1.0, 1.0] { d.r(s * 0.8 - 0.1, -1.2, 0.2, 1.2, 0.04, cream); for j in 0..<3 { d.r(s * 0.8 - 0.1, -1.1 + Double(j) * 0.4, 0.2, 0.2, 0, vc(0xe8604a)) }; d.e(s * 0.8, -1.26, 0.13, 0.13, vc(0xf5c93a)) }
            var arc = Path(); arc.move(to: CGPoint(x: -0.8 * k, y: -1.2 * k)); arc.addQuadCurve(to: CGPoint(x: 0.8 * k, y: -1.2 * k), control: CGPoint(x: 0, y: (-1.9 - kick * 0.1) * k))
            g.stroke(arc, with: .color(vc(0x4fa3dc)), style: StrokeStyle(lineWidth: 0.2 * k, lineCap: .round))
            for i in 0..<5 { let f = (Double(i) + 0.5) / 5, m = 1 - f; d.star(-0.8 * m * m + 0.8 * f * f, -1.2 * m * m - (1.9 + kick * 0.1) * 2 * m * f - 1.2 * f * f, 0.07, vc(0xf9dd7a), t + Double(i)) }
        default:  // 풍선 수레
            VKit.shadow(g, k * 0.6)
            for (i, c) in [0xe8604a, 0x4fa3dc, 0xf5c93a, 0x4fb8a0].enumerated() {
                let x = -0.3 + Double(i) * 0.2 + sin(t * 1.4 + Double(i)) * 0.03, y = -1.5 - Double(i % 2) * 0.22 - kick * 0.2
                d.l([(0, -0.6), (x, y + 0.2)], vc(0x8a6238, 0.6), 0.015); d.e(x, y, 0.19, 0.23, vc(UInt32(c))); d.e(x - 0.06, y - 0.08, 0.05, 0.07, vc(0xffffff, 0.5))
            }
            d.r(-0.44, -0.62, 0.88, 0.42, 0.06, vc(0xf2a6b8)); d.r(-0.48, -0.68, 0.96, 0.1, 0.04, cream)
            for x in [-0.28, 0.28] { d.e(x, -0.14, 0.15, 0.15, vc(0x8a6238)); d.e(x, -0.14, 0.06, 0.06, vc(0xf5c93a)) }
        }
    }
    private static func live(_ v: V, _ lay: VLayout, _ paths: [Path]) {
        if let p = paths.first { VKit.walkers(v, p, lay, styles: [0, 1, 4, 5], k: 15, speed: 0.03) }
        if paths.count > 1 { VKit.walkers(v, paths[1], lay, styles: [2, 6], k: 15, seed: 2) }
        // 하늘로 날아가는 풍선
        for i in 0..<3 {
            let f = (v.t * 0.02 + Double(i) * 0.37).truncatingRemainder(dividingBy: 1)
            let g = v.at(v.st.left + (v.st.right - v.st.left) * vrand(i, 9) + sin(v.t * 0.6 + Double(i)) * 10, lay.hz - 20 - f * (lay.hz - v.st.top + 20))
            let c: [UInt32] = [0xe8604a, 0x4fa3dc, 0x4fb8a0]
            g.fill(ellipsePath(0, 0, 7, 8.5), with: .color(vc(c[i]))); g.fill(ellipsePath(-2, -3, 2, 2.6), with: .color(vc(0xffffff, 0.5)))
            g.stroke(Pen(g: g, k: 1).path([(0, 8.5), (1.5, 14), (-1, 20)], close: false), with: .color(vc(0x8a6238, 0.6)), lineWidth: 0.7)
        }
    }
}
