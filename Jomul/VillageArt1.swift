import SwiftUI

// 아기 방: 솜사탕 언덕의 꿈나라 뜰. 한가운데 모빌 회전목마가 돌고, 놀이는 구름 방석·누비 깔개·아기 울타리에 놓여 있다.
enum NurseryArt {
    private static let cl1 = VBase(kind: .cloud, a: 0xf2a6b8, v: 1), cl2 = VBase(kind: .cloud, a: 0xa58fd8), cl3 = VBase(kind: .cloud, a: 0x6fb6d8, v: 1)
    private static let pn1 = VBase(kind: .pen, a: 0xfbe2a8, b: 0xf08fa6), pn2 = VBase(kind: .pen, a: 0xcfe8e0, b: 0x7fc8b8)
    private static let mt1 = VBase(kind: .mat, a: 0xc4b4ea, b: 0xfffaf0, v: 1), mt2 = VBase(kind: .mat, a: 0xfbd08a, b: 0xfffaf0), mt3 = VBase(kind: .mat, a: 0x9fd8c8, b: 0xfffaf0, v: 1)

    static let portrait = VLayout(
        hz: 246,
        spots: [sp(195, 236, 78, cl1), sp(82, 324, 80, pn1), sp(308, 324, 80, mt1), sp(70, 560, 84, mt2), sp(320, 560, 84, cl2),
                sp(195, 622, 88, pn2), sp(104, 742, 90, cl3), sp(286, 742, 90, mt3), sp(195, 752, 72, mt2)],
        areas: [VArea(0, VKit.round((195, 478), 128, 104, seed: 1)), VArea(1, VKit.round((60, 690), 70, 34, seed: 2)), VArea(1, VKit.round((340, 450), 60, 30, seed: 4))],
        paths: [VPath(0, [(195, 385), (270, 410), (300, 474), (268, 536), (195, 560), (122, 536), (90, 474), (120, 410)], closed: true),
                VPath(0, [(240, 880), (236, 800), (196, 690), (195, 560)])],
        props: [pr(.thing(.rainbow), 290, 240, 44), pr(.mark(0), 195, 512, 60), pr(.mark(1), 338, 462, 26), pr(.tree(2), 22, 300, 44), pr(.tree(2), 372, 262, 36),
                pr(.thing(.balloon), 62, 196, 15), pr(.cloud, 320, 160, 30), pr(.cloud, 150, 150, 20), pr(.thing(.chick), 36, 470, 9), pr(.thing(.egg), 52, 478, 8),
                pr(.flower(0), 150, 356, 15), pr(.flower(2), 240, 350, 14), pr(.thing(.butterfly), 262, 300, 9), pr(.bush(2), 372, 640, 30), pr(.flower(4), 22, 640, 16),
                prf(.tree(2), 372, 850, 58), prf(.flower(0), 30, 846, 20), prf(.flower(2), 52, 850, 16), prf(.thing(.chick), 330, 846, 11)])

    static let landscape = VLayout(
        hz: 118,
        spots: [sp(196, 150, 72, cl1), sp(652, 150, 72, mt1), sp(172, 264, 82, pn1), sp(672, 264, 82, cl2), sp(300, 304, 84, mt2),
                sp(544, 304, 84, pn2), sp(310, 126, 70, mt3), sp(534, 126, 70, cl3), sp(422, 302, 80, cl1)],
        areas: [VArea(0, VKit.round((422, 222), 150, 66, seed: 1)), VArea(1, VKit.round((90, 330), 80, 30, seed: 2)), VArea(1, VKit.round((770, 300), 70, 30, seed: 4))],
        paths: [VPath(0, [(422, 158), (530, 176), (566, 224), (530, 268), (422, 284), (314, 268), (278, 224), (314, 176)], closed: true), VPath(0, [(470, 420), (462, 350), (422, 284)])],
        props: [pr(.thing(.rainbow), 620, 112, 36), pr(.mark(0), 422, 250, 52), pr(.mark(1), 770, 240, 24), pr(.tree(2), 40, 150, 40), pr(.tree(2), 806, 140, 38),
                pr(.thing(.balloon), 300, 62, 13), pr(.cloud, 480, 50, 26), pr(.cloud, 130, 70, 18), pr(.thing(.chick), 70, 250, 9), pr(.thing(.egg), 86, 256, 8),
                pr(.flower(0), 240, 210, 14), pr(.flower(2), 610, 220, 14), pr(.thing(.butterfly), 590, 190, 8), pr(.bush(2), 760, 356, 26),
                prf(.tree(2), 20, 396, 50), prf(.flower(0), 100, 390, 18), prf(.flower(2), 740, 392, 18), prf(.thing(.chick), 800, 388, 10)])

    static let pad = VLayout(
        hz: 190,
        spots: [sp(250, 236, 96, cl1), sp(470, 236, 96, mt1), sp(118, 336, 96, pn1), sp(602, 336, 96, cl2), sp(104, 506, 100, mt2),
                sp(616, 506, 100, pn2), sp(218, 626, 100, cl3), sp(502, 626, 100, mt3), sp(360, 642, 100, cl1)],
        areas: [VArea(0, VKit.round((360, 420), 170, 120, seed: 1)), VArea(1, VKit.round((40, 640), 90, 40, seed: 2)), VArea(1, VKit.round((700, 420), 80, 36, seed: 4)), VArea(1, VKit.round((-80, 380), 80, 40, seed: 6))],
        paths: [VPath(0, [(360, 318), (470, 346), (512, 420), (470, 492), (360, 520), (250, 492), (208, 420), (250, 346)], closed: true), VPath(0, [(420, 900), (410, 760), (364, 600), (360, 520)]),
                VPath(0, [(512, 420), (640, 400), (800, 430), (960, 400)]), VPath(0, [(208, 420), (80, 410), (-80, 440), (-240, 410)])],
        props: [pr(.thing(.rainbow), 560, 186, 60), pr(.mark(0), 360, 452, 76), pr(.mark(1), 700, 412, 32), pr(.mark(1), -90, 372, 30, flip: true), pr(.tree(2), 20, 240, 56), pr(.tree(2), 700, 230, 50),
                pr(.tree(2), -110, 250, 44), pr(.tree(2), 830, 260, 48), pr(.thing(.balloon), 130, 130, 18), pr(.thing(.balloon), 800, 110, 14), pr(.cloud, 420, 100, 36), pr(.cloud, 40, 70, 24), pr(.cloud, 660, 60, 28),
                pr(.thing(.chick), 30, 440, 11), pr(.thing(.egg), 52, 448, 10), pr(.thing(.chick), 690, 600, 11), pr(.thing(.sheep), 800, 520, 16), pr(.thing(.sheep), -100, 560, 16, flip: true),
                pr(.flower(0), 300, 330, 17), pr(.flower(2), 430, 326, 16), pr(.flower(4), 186, 440, 16), pr(.thing(.butterfly), 530, 330, 10), pr(.bush(2), 700, 660, 34), pr(.bush(2), -60, 680, 30),
                pr(.cottage(5), -140, 470, 60), pr(.cottage(4), 860, 400, 56),
                prf(.tree(2), 700, 730, 70), prf(.flower(0), 40, 722, 24), prf(.flower(2), 70, 728, 20), prf(.thing(.chick), 600, 722, 13), prf(.flower(4), 300, 726, 20)])

    static let theme = VTheme(layouts: [portrait, landscape, pad], land: land, area: area, path: path, mark: mark, live: live, filler: 2, sparkle: 0xf7b22a)

    private static func land(_ v: V, _ lay: VLayout) {
        VKit.outdoor(v, lay, sky: (0xf7c6d4, 0xfff3ee), far: (0xfff4f1, 0xfbdde5), ground: (0xf8c9d3, 0xf5b9c7, 0xf0a9bb), seed: 1.3)
        // 낮에 뜬 별과 달: 꿈나라
        for i in 0..<14 {
            let x = v.st.left + (v.st.right - v.st.left) * vrand(i, 1), y = v.st.top + (lay.hz - 60 - v.st.top) * vrand(i, 2)
            Pen(g: v.at(x, y), k: 3 + vrand(i, 3) * 3).star(0, 0, 1, vc(0xffffff, 0.55 + 0.35 * sin(v.t * 1.5 + Double(i))), 0.2)
        }
        VKit.clouds(v, [(lay.hz - 150, 30, 5), (lay.hz - 96, 20, 3)])
    }
    private static func area(_ v: V, _ a: VArea) {
        if a.kind == 0 { VKit.blob(v, a.pts, fill: vc(0xfde3e8), rim: vc(0xffffff, 0.55), rimW: 5) }   // 회전목마 마당
        else { VKit.blob(v, a.pts, fill: vc(0xffffff, 0.28)) }
    }
    private static func path(_ v: V, _ p: VPath, _ path: Path) {
        // 무지개 길
        for (i, c) in [0xf2a6b8, 0xfbd08a, 0xfdf0b0, 0xb9e3c8, 0xa9d4f0, 0xcdbdf0].enumerated() { v.stroke(path, vc(UInt32(c)), 24 - Double(i) * 4) }
    }
    private static func mark(_ v: V, _ kind: Int, _ g: GraphicsContext, _ k: Double, _ id: Int) {
        let d = Pen(g: g, k: k), t = v.t, a = v.a(id, 1.6), kick = sin(a * .pi)
        switch kind {
        case 0:   // 둥지 집: 새 식구가 사는 큰 나무(가지에는 둥지와 모빌)
            VKit.shadow(g, k * 1.1)
            let bark = vc(0xa9794e), barkD = vc(0x8a5f3c), sway = sin(t * 1.1) * 0.015 + kick * 0.06 * sin(a * 16)
            // 가지: 오른쪽에 둥지, 왼쪽에 별과 달 모빌
            d.l([(0.3, -0.98), (1.02, -1.18)], bark, 0.16); d.l([(-0.3, -1.25), (-1.0, -1.46)], bark, 0.14)
            for (i, x) in [-0.92, -0.66].enumerated() {
                let len = 0.3 + Double(i) * 0.1, mp = d.turned(x, -1.4, sin(t * 1.6 + Double(i) * 2) * 0.16 + kick * 0.5 * sin(a * 12))
                mp.l([(0, 0), (0, len)], vc(0xf5c93a), 0.025)
                if i == 0 { mp.star(0, len + 0.1, 0.13, vc(0xf5c93a), t * 0.8) } else { mp.e(0, len + 0.1, 0.11, 0.11, vc(0xfffaf0)); mp.e(0.05, len + 0.07, 0.09, 0.09, vc(0xa9d4f0)) }
            }
            let peep = abs(sin(t * 2.4)) * 0.05 + kick * 0.12
            for (x, c) in [(0.72, 0xf5a3b5), (0.96, 0xf7d35c)] as [(Double, UInt32)] {   // 둥지 속 아기 새 둘
                d.e(x, -1.4 - peep, 0.13, 0.14, vc(c)); d.e(x + 0.04, -1.44 - peep, 0.022, 0.028, .ink); d.p([(x + 0.1, -1.44 - peep), (x + 0.22, -1.4 - peep), (x + 0.1, -1.35 - peep)], vc(0xf5a03a))
            }
            d.dome(0.84, -1.16, 0.34, -0.16, vc(0xc09458)); d.r(0.5, -1.34, 0.68, 0.18, 0.06, vc(0xc09458)); d.r(0.48, -1.37, 0.72, 0.07, 0.03, vc(0xdcb87c))
            for i in 0..<5 { let x = 0.56 + Double(i) * 0.14; d.l([(x - 0.04, -1.2), (x + 0.04, -1.3)], barkD, 0.025) }
            // 줄기와 뿌리, 동그란 창으로 내다보는 엄마 새
            d.p([(-0.62, 0), (-0.46, -0.5), (-0.4, -1.6), (0.4, -1.6), (0.46, -0.5), (0.62, 0)], bark)
            for s in [-1.0, 1.0] { d.p([(s * 0.56, 0.02), (s * 0.94, 0.04), (s * 0.48, -0.34)], bark); d.l([(s * 0.3, -0.34), (s * 0.3, -0.7)], barkD, 0.035) }
            d.e(0, -1.26, 0.25, 0.26, vc(0xdcb87c)); d.e(0, -1.26, 0.2, 0.21, vc(0x5a3d26))
            d.e(0, -1.2, 0.15, 0.15, vc(0xe07a63)); d.e(0.03, -1.14, 0.09, 0.08, vc(0xfbe6d2)); d.e(0.05, -1.24, 0.022, 0.028, .ink)
            d.p([(0.12, -1.25), (0.25, -1.2), (0.12, -1.15)], vc(0xf5a03a)); d.e(-0.06, -1.36, 0.045, 0.045, vc(0xfffaf0))
            // 나무갓과 분홍 꽃
            for (x, y, rx, ry, c) in [(-0.62, -1.92, 0.62, 0.46, 0x6dbb80), (0.62, -1.92, 0.62, 0.46, 0x7cc58c), (0.0, -2.0, 0.9, 0.56, 0x86cf95), (0.0, -2.3, 0.62, 0.36, 0x9bdaa6)] as [(Double, Double, Double, Double, UInt32)] {
                d.e(x + sway * (y < -2 ? 1.6 : 1), y, rx, ry, vc(c))
            }
            for (x, y) in [(-0.7, -1.9), (-0.25, -2.3), (0.3, -2.05), (0.75, -1.84), (0.1, -1.76), (-0.4, -1.74)] {
                for i in 0..<5 { let q = Double(i) * TAU / 5; d.e(x + sway + cos(q) * 0.06, y + sin(q) * 0.06, 0.05, 0.05, vc(0xf9c9d4)) }
                d.e(x + sway, y, 0.04, 0.04, vc(0xf5c93a))
            }
        case 1:   // 흔들 목마
            VKit.shadow(g, k * 0.8)
            let r = d.turned(0, 0, sin(t * 1.8) * 0.07 + kick * 0.25 * sin(a * 14))
            var arc = Path(); arc.move(to: CGPoint(x: -0.9 * k, y: -0.16 * k)); arc.addQuadCurve(to: CGPoint(x: 0.9 * k, y: -0.16 * k), control: CGPoint(x: 0, y: 0.2 * k))
            r.g.stroke(arc, with: .color(vc(0xc99a62)), style: StrokeStyle(lineWidth: 0.12 * k, lineCap: .round))
            for x in [-0.4, 0.4] { r.l([(x, -0.6), (x * 1.25, -0.02)], vc(0xf3dcb8), 0.14) }
            r.e(0, -0.74, 0.56, 0.3, vc(0xfffaf0)); r.l([(0.4, -0.8), (0.62, -1.24)], vc(0xfffaf0), 0.26); r.e(0.72, -1.3, 0.24, 0.17, vc(0xfffaf0), 0.3)
            r.p([(0.5, -1.46), (0.56, -1.62), (0.66, -1.44)], vc(0xfffaf0)); r.l([(0.36, -0.86), (0.5, -1.38)], vc(0xf08fa6), 0.1)
            r.e(0.76, -1.34, 0.03, 0.04, .ink); r.e(0.64, -1.24, 0.06, 0.04, vc(0xe9867a, 0.5))
            r.l([(-0.54, -0.8), (-0.78, -0.56)], vc(0xf08fa6), 0.1); r.r(-0.2, -1.04, 0.42, 0.26, 0.1, vc(0x6fb6d8)); r.e(0.0, -0.64, 0.06, 0.06, vc(0xf5c93a))
        default:  // 빈 자리: 쌓아 둔 큰 선물 블록
            VKit.shadow(g, k * 0.6)
            d.r(-0.42, -0.5, 0.84, 0.5, 0.08, vc(0xa9d4f0)); d.r(-0.3, -0.92 - kick * 0.1, 0.6, 0.44, 0.08, vc(0xfbd08a)); d.star(0, -0.25, 0.14, vc(0xfffaf0)); d.e(0, -0.7 - kick * 0.1, 0.1, 0.1, vc(0xfffaf0))
        }
    }
    private static func live(_ v: V, _ lay: VLayout, _ paths: [Path]) {
        if paths.count > 1 { VKit.walkers(v, paths[1], lay, styles: [5, 3], k: 14, seed: 1) }
        if let ring = paths.first {   // 아장아장 병아리 한 줄
            for i in 0..<3 {
                let f = (v.t * 0.02 + Double(i) * 0.03).truncatingRemainder(dividingBy: 1), (p, ang) = v.along(ring, f)
                var g = v.on(p, v.depth(Double(p.y), lay.hz)); if cos(ang) > 0 { g.scaleBy(x: -1, y: 1) }
                g.translateBy(x: 0, y: -abs(sin(v.t * 7 + Double(i))) * 2)
                Things.draw(g, .chick, k: i == 0 ? 10 : 7.5, a: 0, on: false, t: v.t)
            }
        }
    }
}

// 배움 마당: 종탑 달린 학교와 둥근 모래 놀이터. 교문에서 학교까지 길이 이어지고, 놀이는 작은 교실·텃밭·가판에 있다.
enum SchoolArt {
    private static let h1 = VBase(kind: .house, a: 0xe8604a, b: 0xfbe9c4), h2 = VBase(kind: .house, a: 0x4fa3dc, b: 0xfdf3d8), h3 = VBase(kind: .house, a: 0xf5b93a, b: 0xfff4dc)
    private static let p1 = VBase(kind: .plot, a: 0x8fd39a, v: 1), p2 = VBase(kind: .plot, a: 0x9fdca8), b1 = VBase(kind: .booth, a: 0x4fb8a0, b: 0xfbf3e2), b2 = VBase(kind: .booth, a: 0xe8604a, b: 0xfbf3e2)
    private static let dk = VBase(kind: .deck, a: 0xf5c93a, b: 0x4fa3dc)

    static let portrait = VLayout(
        hz: 236,
        spots: [sp(76, 318, 78, h1), sp(314, 318, 78, h2), sp(84, 526, 84, p1), sp(306, 520, 84, b1), sp(195, 630, 86, dk),
                sp(84, 734, 92, b2), sp(306, 734, 92, h3), sp(268, 420, 74, p2), sp(195, 752, 68, p2)],
        areas: [VArea(0, VKit.round((142, 436), 70, 46, seed: 1))],
        paths: [VPath(0, [(195, 880), (200, 800), (150, 700), (196, 600), (282, 470), (250, 372), (195, 300)]),
                VPath(1, [(196, 600), (150, 520), (142, 470)]), VPath(1, [(-40, 610), (60, 628), (150, 700)])],
        props: [pr(.mark(0), 195, 300, 66), pr(.mark(1), 110, 250, 30), pr(.tree(0), 30, 262, 46), pr(.tree(6), 362, 258, 44), pr(.pine(1), 268, 246, 34), pr(.thing(.swing), 120, 446, 17), pr(.thing(.slide), 170, 442, 15),
                pr(.thing(.bus), 40, 652, 15), pr(.tree(0), 364, 430, 40), pr(.bush(0), 22, 430, 26), pr(.flower(1), 240, 690, 14), pr(.flower(3), 150, 596, 13), pr(.tree(6), 372, 630, 44),
                pr(.fence(0), 60, 822, 110), pr(.fence(0), 330, 822, 110), pr(.mark(2), 195, 826, 44),
                prf(.bush(0), 16, 850, 40), prf(.flower(1), 60, 848, 18), prf(.tree(0), 374, 852, 56), prf(.flower(3), 330, 848, 17)])

    static let landscape = VLayout(
        hz: 116,
        spots: [sp(200, 152, 72, h1), sp(644, 152, 72, h2), sp(160, 268, 82, p1), sp(686, 266, 82, b1), sp(292, 300, 84, b2),
                sp(552, 300, 84, h3), sp(310, 136, 70, dk), sp(536, 136, 70, p2), sp(422, 306, 76, p2)],
        areas: [VArea(0, VKit.round((422, 226), 92, 40, seed: 1))],
        paths: [VPath(0, [(470, 430), (460, 350), (500, 270), (540, 210), (480, 160), (422, 136)]), VPath(1, [(500, 270), (360, 262), (320, 200), (380, 152), (422, 136)]), VPath(1, [(-40, 330), (120, 340), (300, 360), (460, 350)])],
        props: [pr(.mark(0), 422, 140, 54), pr(.mark(1), 110, 120, 26), pr(.tree(0), 60, 150, 42), pr(.tree(6), 780, 144, 42), pr(.pine(1), 728, 124, 30), pr(.thing(.swing), 396, 236, 15), pr(.thing(.slide), 446, 232, 14),
                pr(.thing(.bus), 100, 352, 13), pr(.tree(0), 800, 280, 40), pr(.bush(0), 240, 216, 22), pr(.flower(1), 610, 232, 13), pr(.flower(3), 230, 330, 13),
                prf(.fence(0), 250, 386, 150), prf(.fence(0), 640, 386, 150), prf(.bush(0), 30, 394, 36), prf(.tree(0), 812, 398, 50), prf(.flower(1), 760, 392, 16)])

    static let pad = VLayout(
        hz: 196,
        spots: [sp(130, 300, 96, h1), sp(590, 300, 96, h2), sp(100, 480, 98, p1), sp(620, 478, 98, b1), sp(360, 590, 98, dk),
                sp(178, 640, 100, b2), sp(542, 640, 100, h3), sp(246, 420, 92, p2), sp(474, 420, 92, b1)],
        areas: [VArea(0, VKit.round((360, 452), 76, 50, seed: 1))],
        paths: [VPath(0, [(380, 900), (370, 760), (362, 690), (300, 540), (260, 520), (300, 360), (360, 286)]), VPath(1, [(362, 690), (430, 540), (470, 520), (420, 360), (360, 286)]),
                VPath(1, [(-300, 560), (-60, 560), (60, 575), (300, 540)]), VPath(1, [(430, 540), (680, 570), (860, 550), (1040, 560)])],
        props: [pr(.mark(0), 360, 280, 84), pr(.mark(1), 250, 216, 36), pr(.tree(0), 30, 240, 56), pr(.tree(6), 690, 236, 54), pr(.pine(1), 480, 206, 40), pr(.pine(1), -60, 220, 44), pr(.tree(0), 800, 250, 50),
                pr(.thing(.swing), 336, 470, 20), pr(.thing(.slide), 394, 462, 18), pr(.thing(.bus), -40, 590, 19), pr(.thing(.car), 760, 590, 15), pr(.tree(0), 700, 390, 48), pr(.bush(0), 20, 390, 30),
                pr(.cottage(0), -130, 400, 64), pr(.cottage(2), 850, 390, 60), pr(.tree(6), -150, 620, 52), pr(.tree(0), 860, 640, 56), pr(.thing(.windmill), -110, 250, 24),
                pr(.flower(1), 290, 690, 16), pr(.flower(3), 440, 700, 15), pr(.flower(0), 60, 620, 15), pr(.bush(0), 690, 600, 28),
                pr(.fence(0), 150, 716, 230), pr(.fence(0), 570, 716, 230), pr(.mark(2), 366, 720, 54),
                prf(.bush(0), 20, 726, 46), prf(.flower(1), 80, 724, 22), prf(.tree(0), 704, 730, 66), prf(.flower(3), 620, 724, 20)])

    static let theme = VTheme(layouts: [portrait, landscape, pad], land: land, area: area, path: path, mark: mark, live: live, filler: 3)

    private static func land(_ v: V, _ lay: VLayout) {
        VKit.outdoor(v, lay, sky: (0xbfe3f2, 0xeef8fb), far: (0xcfe9dc, 0xb7dfc4), ground: (0xb4e3b0, 0xa6dca6, 0x98d49c), seed: 0.4)
        let g = v.at(v.st.dw * 0.64, max(lay.hz - 150, v.st.top + 44))
        g.fill(ellipsePath(0, 0, 30, 30), with: .color(vc(0xfff3c4, 0.5))); g.fill(ellipsePath(0, 0, 20, 20), with: .color(vc(0xf9dd7a)))
        VKit.clouds(v, [(lay.hz - 130, 30, 6), (lay.hz - 80, 20, 3.5)])
        VKit.birds(v, n: 2, y: lay.hz - 100)
    }
    private static func area(_ v: V, _ a: VArea) { VKit.blob(v, a.pts, fill: vc(0xf6e6b8), rim: vc(0xe3c98c), lift: 3); VKit.blob(v, a.pts.map { ($0.0 * 0.8 + a.pts[0].0 * 0.2 - 14, $0.1 * 0.7 + a.pts[0].1 * 0.3 - 3) }, fill: vc(0xfdf3d4, 0.6)) }
    private static func path(_ v: V, _ p: VPath, _ path: Path) {
        if p.kind == 0 { VKit.road(v, path, w: 22, edge: vc(0xa8b8c8), fill: vc(0xdde6ee), dash: vc(0xffffff, 0.9)) }
        else { VKit.road(v, path, w: 13, edge: vc(0xd9c08a), fill: vc(0xf6e6b8)) }
    }
    private static func mark(_ v: V, _ kind: Int, _ g: GraphicsContext, _ k: Double, _ id: Int) {
        let d = Pen(g: g, k: k), t = v.t, a = v.a(id, 1.2), kick = sin(a * .pi), cream = vc(0xfffaf0)
        switch kind {
        case 0:   // 학교: 종탑, 시계, 깃발
            VKit.shadow(g, k * 1.3)
            d.r(-1.2, -0.84, 2.4, 0.84, 0.05, cream); d.r(-1.2, -0.14, 2.4, 0.14, 0.03, vc(0xf3dcb8))
            d.p([(-1.34, -0.8), (-1.1, -1.2), (1.1, -1.2), (1.34, -0.8)], vc(0xe8604a)); d.p([(-1.34, -0.8), (-1.1, -1.2), (-0.3, -1.2), (-0.5, -0.8)], vc(0xf08a76))
            d.r(-0.4, -1.5, 0.8, 1.5, 0.05, cream)
            d.r(-0.3, -1.98, 0.6, 0.5, 0.04, cream); d.r(-0.2, -1.9, 0.4, 0.38, 0.2, vc(0x9fd0e8))
            let bell = d.turned(0, -1.88, sin(t * 2.2) * 0.12 + kick * sin(a * 20) * 0.7)
            bell.dome(0, 0.3, 0.14, 0.2, vc(0xf5c93a)); bell.r(-0.17, 0.27, 0.34, 0.06, 0.03, vc(0xf5c93a)); bell.e(0, 0.35, 0.04, 0.04, vc(0xc99a2e))
            d.p([(-0.46, -1.48), (0, -1.86), (0.46, -1.48)], vc(0xe8604a)); d.p([(-0.4, -1.96), (0, -2.36), (0.4, -1.96)], vc(0xe8604a)); d.p([(-0.4, -1.96), (0, -2.36), (-0.14, -1.96)], vc(0xf08a76))
            d.l([(0, -2.36), (0, -2.74)], vc(0x8a6238), 0.03); d.p([(0, -2.74), (0.3, -2.66 + sin(t * 3) * 0.02), (0, -2.56)], vc(0x4fa3dc))
            d.e(0, -1.16, 0.2, 0.2, vc(0x2f3b55)); d.e(0, -1.16, 0.16, 0.16, cream)
            d.turned(0, -1.16, t * 0.3 + a * 12).r(-0.012, -0.13, 0.024, 0.13, 0.01, .ink); d.turned(0, -1.16, t * 0.025 + a).r(-0.016, -0.09, 0.032, 0.09, 0.01, vc(0xe8604a))
            d.r(-0.2, -0.6, 0.4, 0.6, 0.2, vc(0x8a6238)); d.r(-0.2, -0.3, 0.4, 0.3, 0, vc(0x8a6238)); d.r(-0.01, -0.58, 0.02, 0.58, 0, vc(0x6b4a34)); d.r(-0.32, -0.05, 0.64, 0.07, 0.02, vc(0xd9d3c8))
            for x in [-0.96, -0.66, 0.66, 0.96] { d.r(x - 0.1, -0.62, 0.2, 0.3, 0.03, vc(0x9fd0e8)); d.r(x - 0.12, -0.32, 0.24, 0.045, 0.02, vc(0xe8604a)) }
        case 1:   // 깃대
            VKit.shadow(g, k * 0.24)
            d.r(-0.03, -2.2, 0.06, 2.2, 0.02, vc(0xb8c0c6)); d.e(0, -2.22, 0.06, 0.06, vc(0xf5c93a))
            let f = sin(t * 3) * 0.04
            d.p([(0.03, -2.16), (0.4, -2.1 + f), (0.78 + kick * 0.1, -2.14 - f), (0.78 + kick * 0.1, -1.72 - f), (0.4, -1.68 + f), (0.03, -1.74)], vc(0xe8604a))
            d.e(0.4, -1.92, 0.1, 0.1, cream)
        case 2:   // 교문
            for s in [-1.0, 1.0] { d.r(s * 0.62 - 0.11, -1.0, 0.22, 1.0, 0.04, vc(0xf3dcb8)); d.r(s * 0.62 - 0.15, -1.1, 0.3, 0.12, 0.04, vc(0xe8604a)); d.e(s * 0.62, -1.18, 0.09, 0.09, vc(0xf5c93a)) }
            var arc = Path(); arc.move(to: CGPoint(x: -0.62 * k, y: -1.06 * k)); arc.addQuadCurve(to: CGPoint(x: 0.62 * k, y: -1.06 * k), control: CGPoint(x: 0, y: (-1.72 - kick * 0.1) * k))
            g.stroke(arc, with: .color(vc(0x4fa3dc)), style: StrokeStyle(lineWidth: 0.13 * k, lineCap: .round))
            for (i, c) in [0xe8604a, 0xf5c93a, 0x4fb8a0].enumerated() { d.e(-0.3 + Double(i) * 0.3, -1.36 - (i == 1 ? 0.07 : 0) - kick * 0.06, 0.09, 0.09, vc(UInt32(c))) }
        default:  // 빈 자리: 칠판 이젤
            VKit.shadow(g, k * 0.5)
            d.l([(-0.4, 0), (-0.26, -1.0)], vc(0xc99a62), 0.07); d.l([(0.4, 0), (0.26, -1.0)], vc(0xc99a62), 0.07)
            d.r(-0.5, -1.0, 1.0, 0.7, 0.05, vc(0xc99a62)); d.r(-0.43, -0.94, 0.86, 0.58, 0.03, vc(0x4f8a72))
            d.e(-0.2, -0.66, 0.11, 0.11, cream.opacity(0.9)); d.p([(0.02, -0.56), (0.14, -0.78), (0.26, -0.56)], vc(0xf9dd7a)); d.star(0.0, -0.5 - kick * 0.1, 0.07, vc(0xf2a6b8))
        }
    }
    private static func live(_ v: V, _ lay: VLayout, _ paths: [Path]) {
        if let p = paths.first { VKit.walkers(v, p, lay, styles: [0, 1, 3], k: 15) }
        if paths.count > 1 { VKit.walkers(v, paths[1], lay, styles: [4, 6], k: 13, speed: 0.05, seed: 2) }
    }
}

// 소리 공방: 보랏빛 언덕 꼭대기의 오르골 탑에서 음표가 흘러나온다. 구불구불한 언덕길을 따라 무대·공방·탁자가 층층이 놓였다.
enum SoundArt {
    private static let s1 = VBase(kind: .shell, a: 0xb49be0, b: 0xf5c93a), s2 = VBase(kind: .shell, a: 0xf2a6b8, b: 0x4fb8a0), s3 = VBase(kind: .shell, a: 0x8fc0e8, b: 0xe8604a)
    private static let h1 = VBase(kind: .house, a: 0x7a62b8, b: 0xf1e6fb), h2 = VBase(kind: .house, a: 0xe8604a, b: 0xfbeedd), h3 = VBase(kind: .house, a: 0x4fb8a0, b: 0xf3f6e4)
    private static let t1 = VBase(kind: .table, a: 0xf5c93a, b: 0xfbf3e2), t2 = VBase(kind: .table, a: 0x4fa3dc, b: 0xfbf3e2), dk = VBase(kind: .deck, a: 0xe8604a, b: 0xf5c93a)

    static let portrait = VLayout(
        hz: 250,
        spots: [sp(92, 334, 78, h1), sp(304, 300, 76, s1), sp(196, 424, 82, t1), sp(302, 534, 84, h2), sp(86, 540, 84, s2),
                sp(196, 640, 86, dk), sp(88, 742, 92, t2), sp(302, 742, 92, s3), sp(196, 754, 66, t1)],
        areas: [VArea(0, VKit.round((250, 214), 150, 70, seed: 2)), VArea(1, VKit.round((120, 420), 190, 86, seed: 3)), VArea(1, VKit.round((250, 640), 230, 100, seed: 5))],
        paths: [VPath(0, [(170, 880), (180, 810), (250, 720), (140, 640), (100, 620), (250, 500), (300, 440), (150, 390), (130, 300), (200, 250), (240, 228)])],
        props: [pr(.mark(0), 214, 258, 54), pr(.mark(1), 356, 420, 30), pr(.tree(4), 30, 270, 44), pr(.tree(4), 366, 236, 36), pr(.pine(4), 150, 262, 32), pr(.thing(.clock), 30, 452, 15),
                pr(.lamp, 250, 596, 30), pr(.lamp, 142, 474, 26), pr(.bush(4), 364, 640, 28), pr(.flower(4), 24, 640, 16), pr(.flower(1), 250, 370, 14), pr(.thing(.bird), 330, 190, 10),
                pr(.tree(4), 20, 760, 50), prf(.bush(4), 370, 852, 44), prf(.flower(4), 30, 848, 20), prf(.flower(1), 330, 850, 17), prf(.lamp, 130, 850, 40)])

    static let landscape = VLayout(
        hz: 124,
        spots: [sp(190, 152, 72, h1), sp(660, 150, 72, s1), sp(166, 268, 82, s2), sp(684, 266, 82, h2), sp(298, 300, 84, t1),
                sp(552, 300, 84, dk), sp(310, 150, 70, t2), sp(540, 216, 72, s3), sp(424, 306, 76, t1)],
        areas: [VArea(0, VKit.round((430, 100), 190, 56, seed: 2)), VArea(1, VKit.round((300, 230), 330, 60, seed: 3)), VArea(1, VKit.round((500, 330), 420, 60, seed: 5))],
        paths: [VPath(0, [(380, 430), (370, 360), (480, 340), (620, 300), (600, 250), (460, 240), (250, 240), (230, 190), (380, 170), (440, 130)])],
        props: [pr(.mark(0), 426, 150, 50), pr(.mark(1), 782, 250, 26), pr(.tree(4), 60, 160, 42), pr(.tree(4), 780, 150, 38), pr(.pine(4), 600, 130, 28), pr(.thing(.clock), 80, 262, 13),
                pr(.lamp, 410, 262, 24), pr(.lamp, 250, 330, 28), pr(.bush(4), 740, 340, 24), pr(.flower(4), 620, 190, 14), pr(.thing(.bird), 250, 70, 9),
                prf(.bush(4), 30, 394, 40), prf(.flower(4), 110, 390, 18), prf(.tree(4), 810, 398, 52), prf(.lamp, 640, 394, 36)])

    static let pad = VLayout(
        hz: 210,
        spots: [sp(150, 318, 94, h1), sp(540, 292, 94, s1), sp(360, 420, 96, t1), sp(580, 500, 98, h2), sp(130, 510, 98, s2),
                sp(360, 600, 98, dk), sp(170, 650, 100, t2), sp(556, 650, 100, s3), sp(628, 400, 86, h3)],
        areas: [VArea(0, VKit.round((390, 170), 260, 90, seed: 2)), VArea(1, VKit.round((240, 420), 420, 110, seed: 3)), VArea(1, VKit.round((460, 650), 520, 130, seed: 5))],
        paths: [VPath(0, [(330, 900), (340, 760), (460, 690), (260, 620), (240, 540), (470, 500), (480, 440), (250, 380), (250, 300), (350, 250), (380, 210)]),
                VPath(0, [(470, 500), (700, 560), (860, 520), (1040, 540)]), VPath(0, [(240, 540), (20, 600), (-140, 560), (-320, 580)])],
        props: [pr(.mark(0), 372, 246, 70), pr(.mark(1), 250, 470, 34), pr(.mark(1), 790, 480, 34), pr(.tree(4), 40, 260, 54), pr(.tree(4), 690, 240, 50), pr(.pine(4), 250, 232, 40), pr(.pine(4), 480, 226, 36),
                pr(.thing(.clock), 30, 610, 18), pr(.lamp, 440, 560, 34), pr(.lamp, 280, 350, 30), pr(.lamp, 700, 620, 34), pr(.bush(4), 690, 690, 30), pr(.flower(4), 30, 450, 18), pr(.flower(1), 470, 370, 16),
                pr(.thing(.bird), 600, 130, 12), pr(.cottage(4), -120, 420, 64), pr(.cottage(5), 850, 380, 60), pr(.tree(4), -150, 300, 50), pr(.tree(4), 840, 270, 46), pr(.tree(4), -100, 660, 56), pr(.pine(4), 880, 640, 50),
                pr(.thing(.balloon), 110, 120, 16), pr(.cottage(1), -60, 250, 44),
                prf(.bush(4), 700, 730, 50), prf(.flower(4), 40, 724, 24), prf(.flower(1), 80, 728, 20), prf(.lamp, 300, 730, 46)])

    static let theme = VTheme(layouts: [portrait, landscape, pad], land: land, area: area, path: path, mark: mark, live: live, filler: 2, sparkle: 0xf7c22a)

    private static func land(_ v: V, _ lay: VLayout) {
        VKit.outdoor(v, lay, sky: (0xcfc2f0, 0xf6effc), far: (0xe3d9f7, 0xd3c5f0), ground: (0xc9b8ec, 0xbda9e6, 0xb09ae0), seed: 2.6)
        VKit.clouds(v, [(lay.hz - 140, 28, 5), (lay.hz - 84, 20, 3)], vc(0xfffaff))
    }
    private static func area(_ v: V, _ a: VArea) {
        // 층층이 솟은 언덕: 꼭대기는 밝게
        if a.kind == 0 { VKit.blob(v, a.pts, fill: vc(0xd9cdf4), rim: vc(0xb09ae0), lift: 5) } else { VKit.blob(v, a.pts, fill: vc(0xd3c5f2, 0.55), rim: vc(0xa58fd8, 0.5), lift: 4) }
    }
    private static func path(_ v: V, _ p: VPath, _ path: Path) {
        VKit.road(v, path, w: 20, edge: vc(0x8f7ac8), fill: vc(0xf6efe0))
        // 피아노 건반 같은 디딤줄
        v.g.stroke(path, with: .color(vc(0x5a4a8a, 0.5)), style: StrokeStyle(lineWidth: 10 * v.st.u, lineCap: .butt, dash: [2.4 * v.st.u, 11 * v.st.u]))
    }
    private static func mark(_ v: V, _ kind: Int, _ g: GraphicsContext, _ k: Double, _ id: Int) {
        let d = Pen(g: g, k: k), t = v.t, a = v.a(id, 1.4), kick = sin(a * .pi), cream = vc(0xfffaf0)
        switch kind {
        case 0:   // 오르골 탑: 태엽이 돌고 나팔에서 음표가 나온다
            VKit.shadow(g, k * 1.0)
            d.r(-0.72, -0.5, 1.44, 0.5, 0.08, vc(0x7a62b8)); d.r(-0.72, -0.5, 1.44, 0.1, 0.05, vc(0x9a84d0))
            for i in 0..<6 { d.e(-0.55 + Double(i) * 0.22, -0.22, 0.06, 0.06, vc(0xf5c93a)) }
            d.r(-0.5, -1.7, 1.0, 1.24, 0.08, cream); d.r(-0.5, -1.7, 0.3, 1.24, 0.08, vc(0xffffff))
            for (i, y) in [-1.04, -0.92].enumerated() { d.r(-0.36, y, 0.72, 0.07, 0.035, [vc(0xf2a6b8), vc(0x8fc0e8)][i]) }
            d.r(-0.16, -0.82, 0.32, 0.34, 0.16, vc(0x7a62b8))
            // 큰 시계: 바늘이 천천히 돈다
            d.e(0, -1.36, 0.3, 0.3, vc(0xc99a2e)); d.e(0, -1.36, 0.27, 0.27, vc(0xf5c93a)); d.e(0, -1.36, 0.23, 0.23, vc(0xfffdf6))
            for i in 0..<4 { let q = Double(i) * .pi / 2; d.e(sin(q) * 0.18, -1.36 - cos(q) * 0.18, 0.025, 0.025, vc(0x7a62b8)) }
            d.turned(0, -1.36, t * 0.05).r(-0.022, -0.12, 0.044, 0.14, 0.02, vc(0x2f3b55)); d.turned(0, -1.36, t * 0.6 + a * 12).r(-0.014, -0.19, 0.028, 0.21, 0.014, vc(0xe8604a))
            d.e(0, -1.36, 0.03, 0.03, vc(0xc99a2e))
            d.dome(0, -1.68, 0.62, 0.5, vc(0xe8604a)); d.dome(0, -1.68, 0.36, 0.5, vc(0xf08a76)); d.r(-0.66, -1.72, 1.32, 0.1, 0.05, vc(0xc9503c))
            d.e(0, -2.22, 0.09, 0.09, vc(0xf5c93a))
            // 나팔
            let horn = d.turned(0.1, -2.2, -0.5 + sin(t * 1.4) * 0.04 - kick * 0.2)
            horn.p([(0, -0.05), (0.5, -0.3), (0.5, 0.3), (0, 0.05)], vc(0xf5c93a)); horn.e(0.52, 0, 0.1, 0.32, vc(0xf9dd7a))
            // 태엽
            let key = d.turned(-0.72, -0.9, 0)
            key.r(-0.26, -0.03, 0.26, 0.06, 0.02, vc(0xc99a2e))
            let w = cos(t * 2.4 + a * 20)
            key.e(-0.32, -0.14 * w, 0.1, 0.12 * abs(w) + 0.03, vc(0xf5c93a)); key.e(-0.32, 0.14 * w, 0.1, 0.12 * abs(w) + 0.03, vc(0xf5c93a))
            // 음표
            for i in 0..<3 {
                let f = (t * 0.22 + Double(i) / 3).truncatingRemainder(dividingBy: 1), x = 0.62 + f * 0.9 + sin(f * 6 + Double(i)) * 0.1, y = -2.56 - f * 0.9
                let o = sin(f * .pi), c = [vc(0x7a62b8, o), vc(0xe8604a, o), vc(0x4fa3dc, o)][i]
                d.e(x, y, 0.09, 0.07, c, -0.4); d.r(x + 0.06, y - 0.26, 0.03, 0.26, 0, c); d.p([(x + 0.06, y - 0.26), (x + 0.2, y - 0.2), (x + 0.06, y - 0.14)], c)
            }
        case 1:   // 바람 종
            VKit.shadow(g, k * 0.3)
            d.r(-0.04, -1.5, 0.08, 1.5, 0.03, vc(0x8a6238)); d.r(-0.04, -1.5, 0.62, 0.07, 0.03, vc(0x8a6238))
            for (i, c) in [0xf5c93a, 0xf2a6b8, 0x8fc0e8].enumerated() {
                let b = d.turned(0.16 + Double(i) * 0.19, -1.44, sin(t * 2 + Double(i) * 1.3) * 0.12 + kick * sin(a * 18 + Double(i)) * 0.6)
                b.r(-0.01, 0, 0.02, 0.2 + Double(i) * 0.08, 0, vc(0x8a6238)); b.r(-0.06, 0.2 + Double(i) * 0.08, 0.12, 0.36, 0.05, vc(UInt32(c)))
            }
        default:  // 빈 자리: 큰 북
            VKit.shadow(g, k * 0.6)
            d.r(-0.5, -0.6, 1.0, 0.5, 0.1, vc(0xe8604a)); d.e(0, -0.1, 0.5, 0.14, vc(0xc9503c)); d.e(0, -0.6 + kick * 0.05, 0.5, 0.14, cream)
            for i in 0..<5 { d.l([(-0.4 + Double(i) * 0.2, -0.5), (-0.3 + Double(i) * 0.2, -0.08)], vc(0xf5c93a), 0.03) }
        }
    }
    private static func live(_ v: V, _ lay: VLayout, _ paths: [Path]) {
        if let p = paths.first { VKit.walkers(v, p, lay, styles: [2, 3, 5], k: 15) }
        VKit.birds(v, n: 2, y: lay.hz - 120, speed: 16)
    }
}
