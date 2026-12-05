import SwiftUI

// 장난감 방: 마룻바닥에 펼쳐 놓은 나무 기찻길(8자)과 블록 성. 놀이는 깔개·블록·작은 탁자 위에 놓인 장난감들이다.
enum ToyRoomArt {
    private static let mat1 = VBase(kind: .mat, a: 0x4fb8a0, b: 0xfbf3e2), mat2 = VBase(kind: .mat, a: 0xe8604a, b: 0xfbf3e2, v: 1)
    private static let mat3 = VBase(kind: .mat, a: 0x4fa3dc, b: 0xfbf3e2, v: 1), mat4 = VBase(kind: .mat, a: 0xf5c93a, b: 0xfbf3e2)
    private static let blk = VBase(kind: .block), tb1 = VBase(kind: .table, a: 0xf2a6b8, b: 0xfbf3e2), tb2 = VBase(kind: .table, a: 0x9a7fd0, b: 0xfbf3e2)

    static let portrait = VLayout(
        hz: 262,
        spots: [VSpot(195, 405, 88, mat1), VSpot(195, 610, 92, mat2), VSpot(72, 302, 78, blk), VSpot(318, 302, 78, tb1),
                VSpot(80, 512, 82, tb2), VSpot(310, 512, 82, blk), VSpot(72, 722, 94, mat4), VSpot(318, 722, 94, mat3), VSpot(195, 750, 74, blk)],
        areas: [VArea(0, [(195, 508), (168, 232)]), VArea(1, [(-10, 128), (150, 150)]), VArea(1, [(240, 150), (400, 126)])],
        paths: [VPath(0, [(195, 323), (262, 352), (277, 415), (195, 508), (118, 575), (120, 650), (195, 698), (270, 650), (272, 575), (195, 508), (113, 415), (128, 352)], closed: true)],
        props: [VProp(.mark(0), 195, 270, 56), VProp(.mark(1), 78, 232, 62), VProp(.mark(2), 318, 196, 50), VProp(.mark(3), 318, 236, 24),
                VProp(.mark(4), 150, 520, 26), VProp(.mark(6), 356, 628, 26), VProp(.thing(.ball), 30, 618, 13), VProp(.thing(.duck), 28, 372, 12, flip: true),
                VProp(.thing(.dino), 140, 782, 15), VProp(.thing(.car), 252, 790, 13), VProp(.thing(.robot), 362, 400, 13),
                VProp(.mark(5), 44, 842, 60, front: true, ay: 1), VProp(.mark(7), 150, 838, 30, front: true, ay: 1), VProp(.thing(.gift), 350, 840, 20, front: true, ay: 1),
                VProp(.thing(.rocket), 300, 842, 15, front: true, ay: 1)])

    static let landscape = VLayout(
        hz: 120,
        spots: [VSpot(286, 222, 84, mat1), VSpot(558, 222, 84, mat2), VSpot(150, 152, 72, blk), VSpot(694, 152, 72, tb1),
                VSpot(140, 306, 84, mat4), VSpot(704, 306, 84, mat3), VSpot(422, 300, 78, blk), VSpot(422, 142, 72, tb2), VSpot(558, 104, 66, blk)],
        areas: [VArea(0, [(422, 226), (318, 118)]), VArea(1, [(250, 30), (420, 44)]), VArea(1, [(424, 44), (600, 30)])],
        paths: [VPath(0, [(286, 142), (350, 165), (422, 222), (494, 280), (558, 302), (625, 275), (642, 222), (625, 168), (558, 142), (494, 165), (422, 222), (350, 280), (286, 302), (219, 275), (202, 222), (219, 168)], closed: true)],
        props: [VProp(.mark(0), 286, 136, 42), VProp(.mark(1), 422, 100, 40), VProp(.mark(2), 660, 84, 40), VProp(.mark(3), 180, 86, 22),
                VProp(.mark(4), 380, 240, 24), VProp(.mark(6), 790, 250, 24), VProp(.thing(.ball), 60, 260, 12), VProp(.thing(.duck), 226, 340, 11),
                VProp(.thing(.dino), 610, 352, 14), VProp(.thing(.car), 330, 352, 12), VProp(.thing(.robot), 780, 150, 12),
                VProp(.mark(5), 40, 392, 52, front: true, ay: 1), VProp(.mark(7), 520, 388, 26, front: true, ay: 1), VProp(.thing(.gift), 806, 388, 18, front: true, ay: 1)])

    static let pad = VLayout(
        hz: 196,
        spots: [VSpot(236, 410, 102, mat1), VSpot(484, 410, 102, mat2), VSpot(96, 280, 96, blk), VSpot(624, 280, 96, tb1),
                VSpot(84, 600, 100, mat4), VSpot(636, 600, 100, mat3), VSpot(238, 652, 100, tb2), VSpot(482, 652, 100, blk), VSpot(360, 566, 92, tb1)],
        areas: [VArea(0, [(360, 430), (320, 180)]), VArea(1, [(40, 40), (250, 60)]), VArea(1, [(254, 60), (466, 60)]), VArea(1, [(470, 60), (680, 40)])],
        paths: [VPath(0, [(236, 306), (318, 336), (360, 410), (402, 484), (484, 514), (566, 484), (590, 410), (566, 336), (484, 306), (402, 336), (360, 410), (318, 484), (236, 514), (154, 484), (130, 410), (154, 336)], closed: true)],
        props: [VProp(.mark(1), 200, 176, 76), VProp(.mark(2), 520, 124, 60), VProp(.mark(3), 440, 150, 28), VProp(.mark(2), 0, 130, 52), VProp(.mark(1), 716, 170, 64),
                VProp(.mark(0), 360, 262, 70),
                VProp(.mark(4), 318, 428, 28), VProp(.mark(6), 690, 440, 30), VProp(.thing(.ball), 36, 440, 15), VProp(.thing(.duck), 170, 560, 13),
                VProp(.thing(.dino), 560, 560, 17), VProp(.thing(.car), 420, 540, 14), VProp(.thing(.robot), 690, 300, 15), VProp(.thing(.tent), 20, 300, 34),
                VProp(.thing(.bear), 30, 690, 22), VProp(.thing(.train), 700, 700, 18), VProp(.thing(.plane), 600, 150, 14),
                VProp(.mark(6), -70, 560, 30), VProp(.thing(.rocket), 790, 560, 18), VProp(.thing(.balloon), -60, 200, 16),
                VProp(.mark(5), 60, 722, 70, front: true, ay: 1), VProp(.mark(7), 300, 716, 34, front: true, ay: 1), VProp(.thing(.gift), 650, 720, 24, front: true, ay: 1),
                VProp(.thing(.ball), 520, 722, 17, front: true, ay: 1)])

    static let theme = VTheme(layouts: [portrait, landscape, pad], land: land, area: area, path: path, mark: mark, live: live, filler: 6, sparkle: 0xf5c93a)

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

    private static func path(_ v: V, _ p: VPath, _ path: Path) {
        v.stroke(path, vc(0xb58a58, 0.5), 23)
        v.stroke(path, vc(0xe9c890), 20)
        v.g.stroke(path, with: .color(vc(0xc09458)), style: StrokeStyle(lineWidth: 17 * v.st.u, lineCap: .butt, dash: [3.2 * v.st.u, 6.4 * v.st.u]))
        v.stroke(path, vc(0x8a6238), 11.5)
        v.stroke(path, vc(0xe9c890), 8)
        v.g.stroke(path, with: .color(vc(0xc09458)), style: StrokeStyle(lineWidth: 8 * v.st.u, lineCap: .butt, dash: [3.2 * v.st.u, 6.4 * v.st.u]))
    }

    private static func mark(_ v: V, _ kind: Int, _ g: GraphicsContext, _ k: Double, _ id: Int) {
        let d = Pen(g: g, k: k), t = v.t, a = v.a(id), kick = sin(a * .pi)
        let wood = vc(0xf0dfbf), cream = vc(0xfffaf0)
        switch kind {
        case 0:   // 블록 성
            VKit.shadow(g, k * 1.0)
            d.r(-0.88, -1.0, 0.52, 1.0, 0.04, vc(0xf5c93a)); d.r(0.36, -1.0, 0.52, 1.0, 0.04, vc(0x4fa3dc))
            d.r(-0.4, -0.78, 0.8, 0.78, 0.04, wood); d.r(-0.3, -1.22, 0.6, 0.46, 0.04, vc(0xe8604a))
            for (x, c) in [(-0.88, 0xf9dd7a), (0.36, 0x7fbde8)] { d.r(x, -1.0, 0.52, 0.08, 0.03, vc(UInt32(c))) }
            d.r(-0.4, -0.78, 0.8, 0.07, 0.03, cream); d.r(-0.3, -1.22, 0.6, 0.07, 0.03, vc(0xf08a76))
            d.r(-0.17, -0.44, 0.34, 0.44, 0.17, vc(0x8a6238)); d.r(-0.17, -0.2, 0.34, 0.2, 0, vc(0x8a6238))
            for x in [-0.62, 0.62] { d.r(x - 0.08, -0.74, 0.16, 0.24, 0.08, vc(0x2f3b55, 0.55)) }
            d.e(0, -1.0, 0.09, 0.09, cream)
            d.p([(-0.94, -1.0), (-0.62, -1.42 - kick * 0.1), (-0.3, -1.0)], vc(0xe8604a)); d.p([(0.3, -1.0), (0.62, -1.42 - kick * 0.1), (0.94, -1.0)], vc(0x4fb8a0))
            d.p([(-0.36, -1.22), (0, -1.72 - kick * 0.14), (0.36, -1.22)], vc(0x9a7fd0)); d.p([(-0.36, -1.22), (0, -1.72 - kick * 0.14), (-0.16, -1.22)], vc(0xb49be0))
            d.l([(0, -1.72 - kick * 0.14), (0, -2.02 - kick * 0.14)], vc(0x8a6238), 0.03)
            d.p([(0, -2.02 - kick * 0.14), (0.26, -1.95 - kick * 0.14 + sin(t * 3) * 0.02), (0, -1.86 - kick * 0.14)], vc(0xf5c93a))
        case 1:   // 창문: 바깥 하늘과 커튼
            d.r(-0.62, -1.22, 1.24, 1.22, 0.08, cream); d.r(-0.52, -1.12, 1.04, 0.98, 0.05, vc(0xbfe3f2))
            d.e(0.24, -0.86, 0.15, 0.15, vc(0xf9dd7a))
            let cx = sin(t * 0.2) * 0.12
            for (x, y, r) in [(-0.2, -0.62, 0.13), (-0.05, -0.68, 0.17), (0.1, -0.62, 0.12)] { d.e(x + cx, y, r, r * 0.8, vc(0xffffff)) }
            d.p([(-0.52, -0.14), (-0.2, -0.36), (0.1, -0.24), (0.52, -0.42), (0.52, -0.14)], vc(0x9fd8a8))
            d.r(-0.03, -1.12, 0.06, 0.98, 0, cream); d.r(-0.52, -0.66, 1.04, 0.06, 0, cream)
            for s in [-1.0, 1.0] { d.p([(s * 0.66, -1.24), (s * 0.2, -1.24), (s * (0.44 + kick * 0.08), -0.8), (s * 0.6, -0.5), (s * 0.66, -0.1)], vc(0xf2a6b8)); d.e(s * 0.56, -0.62, 0.07, 0.05, vc(0xe8604a)) }
            d.r(-0.72, -1.3, 1.44, 0.09, 0.04, vc(0xc99a62)); d.r(-0.7, -0.12, 1.4, 0.1, 0.04, cream)
            d.r(0.3, -0.3, 0.16, 0.18, 0.03, vc(0xe8604a)); VKit.flower(Pen(g: g, k: k).turned(0.38, -0.28, 0).g, k * 0.34, 1, t)
        case 2:   // 선반: 책, 곰 인형, 공
            d.r(-0.9, -0.06, 1.8, 0.11, 0.04, vc(0xc99a62)); for x in [-0.6, 0.6] { d.p([(x - 0.05, 0.05), (x + 0.05, 0.05), (x, 0.3)], vc(0xb58a58)) }
            for (i, c) in [0xe8604a, 0x4fa3dc, 0xf5c93a, 0x4fb8a0].enumerated() { d.r(-0.84 + Double(i) * 0.15, -0.6 + Double(i % 2) * 0.08, 0.13, 0.54 - Double(i % 2) * 0.08, 0.02, vc(UInt32(c))) }
            let b = Pen(g: g, k: k).turned(-0.18, -0.06, -0.3); b.r(0, -0.5, 0.13, 0.5, 0.02, vc(0x9a7fd0))
            Things.draw(d.turned(0.22, -0.06 - kick * 0.12, 0).g, .bear, k: k * 0.3, a: a, on: false, t: t)
            Things.draw(d.turned(0.68, -0.06, kick * 0.6).g, .ball, k: k * 0.22, a: 0, on: false, t: t)
        case 3:   // 액자
            d.r(-0.6, -1.2, 1.2, 1.2, 0.1, vc(0xc99a62)); d.r(-0.46, -1.06, 0.92, 0.92, 0.05, cream)
            d.star(0, -0.6, 0.3 + kick * 0.08, vc(0xf5c93a), sin(t) * 0.1 + a * 3)
        case 4:   // 건널목 신호
            VKit.shadow(g, k * 0.3)
            d.r(-0.05, -1.0, 0.1, 1.0, 0.04, vc(0x5a6a7a))
            let x1 = Pen(g: g, k: k).turned(0, -0.95, 0.6), x2 = Pen(g: g, k: k).turned(0, -0.95, -0.6)
            x1.r(-0.42, -0.06, 0.84, 0.12, 0.04, cream); x2.r(-0.42, -0.06, 0.84, 0.12, 0.04, cream)
            let bl = Int(t * 2.5) % 2 == 0
            d.e(-0.16, -0.56, 0.1, 0.1, vc(0xe8604a, bl || a > 0 ? 1 : 0.35)); d.e(0.16, -0.56, 0.1, 0.1, vc(0xe8604a, !bl || a > 0 ? 1 : 0.35))
        case 5:   // 장난감 상자와 곰 인형
            VKit.shadow(g, k * 0.8)
            d.r(-0.62, -1.2, 1.24, 0.5, 0.08, vc(0xc9503c))
            Things.draw(d.turned(-0.12, -0.52 - kick * 0.25, sin(t * 1.2) * 0.04).g, .bear, k: k * 0.42, a: a, on: false, t: t)
            Things.draw(d.turned(0.36, -0.6, 0.2).g, .rocket, k: k * 0.2, a: 0, on: false, t: t)
            d.r(-0.66, -0.66, 1.32, 0.66, 0.08, vc(0xe8604a)); d.r(-0.66, -0.66, 1.32, 0.1, 0.04, vc(0xf08a76))
            d.r(-0.09, -0.5, 0.18, 0.2, 0.04, vc(0xf5c93a)); for x in [-0.42, 0.42] { d.star(x, -0.3, 0.1, vc(0xfbf3e2)) }
        case 6:   // 쌓아 둔 블록
            VKit.shadow(g, k * 0.7)
            d.r(-0.62, -0.5, 0.56, 0.5, 0.06, vc(0x4fa3dc)); d.r(0.0, -0.5, 0.56, 0.5, 0.06, vc(0xf5c93a)); d.r(-0.3 + kick * 0.06, -1.0, 0.56, 0.5, 0.06, vc(0xe8604a))
            d.p([(-0.3 + kick * 0.1, -1.0), (-0.02 + kick * 0.1, -1.44), (0.26 + kick * 0.1, -1.0)], vc(0x4fb8a0))
            for (x, y, c) in [(-0.62, -0.5, 0x7fbde8), (0.0, -0.5, 0xf9dd7a), (-0.3 + kick * 0.06, -1.0, 0xf08a76)] { d.r(x, y, 0.56, 0.07, 0.03, vc(UInt32(c))) }
            d.e(-0.34, -0.24, 0.12, 0.12, cream); d.star(0.28, -0.24, 0.14, cream)
        default:  // 크레용
            for (i, c) in [0xe8604a, 0x4fa3dc, 0xf5c93a].enumerated() {
                let p = Pen(g: g, k: k).turned(-0.4 + Double(i) * 0.4, -0.25 - Double(i % 2) * 0.1, -0.5 + Double(i) * 0.45 + kick * 0.3)
                p.r(-0.5, -0.09, 0.8, 0.18, 0.04, vc(UInt32(c))); p.p([(0.3, -0.09), (0.56, 0), (0.3, 0.09)], vc(UInt32(c))); p.r(-0.3, -0.09, 0.3, 0.18, 0, vc(0xffffff, 0.35))
            }
        }
    }

    private static func live(_ v: V, _ lay: VLayout, _ paths: [Path]) {
        guard let track = paths.first else { return }
        // 나무 기차: 기관차와 화차 둘이 기찻길을 돈다
        let f0 = (v.t * 0.028).truncatingRemainder(dividingBy: 1)
        for i in (0..<3).reversed() {
            var f = f0 - Double(i) * 0.042; if f < 0 { f += 1 }
            let (p, ang) = v.along(track, f)
            var g = v.on(p, 1.35); g.rotate(by: .radians(ang))
            g.fill(Path(roundedRect: CGRect(x: -10, y: -5.5, width: 20, height: 14), cornerRadius: 4), with: .color(vc(0x2f3b55, 0.16)))
            let body: [UInt32] = [0xe8604a, 0x4fa3dc, 0xf5c93a]
            g.fill(Path(roundedRect: CGRect(x: -10, y: -7.5, width: 20, height: 14), cornerRadius: 4), with: .color(vc(body[i])))
            g.fill(Path(roundedRect: CGRect(x: -10, y: -7.5, width: 20, height: 4), cornerRadius: 2), with: .color(vc(0xffffff, 0.25)))
            if i == 0 {
                g.fill(Path(roundedRect: CGRect(x: -9, y: -6.5, width: 9, height: 12), cornerRadius: 3), with: .color(vc(0x2f3b55)))
                g.fill(ellipsePath(5, -0.5, 3.2, 3.2), with: .color(vc(0x2f3b55))); g.fill(ellipsePath(5, -0.5, 1.6, 1.6), with: .color(vc(0xfbf3e2)))
                for j in 0..<3 { let q = (v.t * 0.9 + Double(j) / 3).truncatingRemainder(dividingBy: 1); g.fill(ellipsePath(5 - q * 16, -0.5 - q * 9, 2.5 + q * 4, 2.5 + q * 4), with: .color(vc(0xffffff, 0.6 * (1 - q)))) }
            } else {
                for x in [-4.5, 4.5] { g.fill(ellipsePath(x, -0.5, 3.4, 3.4), with: .color(i == 1 ? vc(0xf5c93a) : vc(0x4fb8a0))) }
            }
            g.fill(Path(CGRect(x: -13.5, y: -1.2, width: 4, height: 1.6)), with: .color(vc(0x8a6238)))
        }
    }
}
