import SwiftUI

// 악기 마을: 해 질 녘 공원 음악회. 언덕 위 조개 무대에서 꼬마 악단이 연주하고, 오선지 길이 음표를 태운 채 잔디밭 사이로 굽이쳐 내려온다.
// 개구리 합창단이 사는 연못, 줄줄이 켜진 알전구, 음표 꽃, 긴 의자에 앉은 구경꾼들이 있다.
enum ConcertArt {
    private static let isl = VBase(kind: .island, a: 0x9fdc9a), dk = VBase(kind: .deck, a: 0xe8604a, b: 0xf5c93a), sh = VBase(kind: .shell, a: 0x3fa7a0, b: 0xf5c93a)
    private static let tn = VBase(kind: .tent, a: 0xf28a3a, b: 0xfff4dc), pl = VBase(kind: .plot, a: 0xc4eaa6, v: 1), mt = VBase(kind: .mat, a: 0xf2a6b8, b: 0xfffaf0, v: 1)

    static let portrait = VLayout(
        hz: 250,
        spots: [sp(86, 566, 84, isl), sp(290, 446, 78, dk), sp(104, 446, 76, sh), sp(300, 612, 84, tn), sp(192, 712, 80, pl),
                sp(86, 746, 84, mt), sp(306, 752, 70, mt), sp(96, 664, 58, mt), sp(216, 540, 54, mt)],
        areas: [VArea(0, VKit.round((195, 372), 176, 56, seed: 2)), VArea(0, VKit.round((262, 690), 150, 112, seed: 5)), VArea(2, VKit.round((66, 590), 104, 56, seed: 4)),
                VArea(1, [(10, 262), (124, 296)]), VArea(1, [(266, 296), (380, 262)])],
        paths: [VPath(0, [(262, 890), (258, 800), (250, 720), (190, 640), (158, 570), (162, 500), (196, 430), (195, 356)])],
        props: [pr(.mark(0), 195, 346, 50), pr(.tree(0), 26, 296, 44), pr(.tree(3), 92, 300, 32), pr(.tree(3), 366, 300, 40), pr(.tree(0), 300, 298, 32),
                pr(.mark(6), 138, 392, 19), pr(.mark(6), 254, 392, 19), pr(.mark(4), 20, 562, 18), pr(.mark(4), 152, 610, 17), pr(.thing(.duck), 24, 630, 8),
                pr(.mark(5), 364, 544, 24), pr(.mark(1), 24, 704, 16), pr(.mark(1), 366, 690, 15), pr(.mark(1), 28, 386, 14), pr(.mark(1), 362, 388, 14),
                pr(.mark(3), 140, 700, 26), pr(.mark(3), 258, 500, 24), pr(.bush(0), 368, 800, 26), pr(.thing(.squirrel), 366, 626, 8), pr(.thing(.bird), 120, 196, 9), pr(.tuft(0), 160, 640, 14),
                prf(.bush(0), 372, 852, 42), prf(.mark(1), 36, 850, 20), prf(.mark(1), 336, 850, 17), prf(.mark(3), 88, 852, 38)])

    static let landscape = VLayout(
        hz: 120,
        spots: [sp(170, 286, 80, isl), sp(630, 160, 72, dk), sp(214, 160, 72, sh), sp(664, 284, 80, tn), sp(548, 304, 76, pl),
                sp(316, 304, 78, mt), sp(526, 204, 56, mt), sp(306, 196, 56, mt), sp(752, 322, 56, mt)],
        areas: [VArea(0, VKit.round((422, 202), 236, 50, seed: 2)), VArea(0, VKit.round((610, 306), 200, 60, seed: 5)), VArea(2, VKit.round((150, 306), 124, 44, seed: 4)),
                VArea(1, [(236, 66), (372, 104)]), VArea(1, [(472, 104), (608, 66)])],
        paths: [VPath(0, [(470, 430), (452, 352), (400, 292), (440, 240), (422, 190)])],
        props: [pr(.mark(0), 422, 178, 46), pr(.tree(0), 70, 152, 40), pr(.tree(3), 112, 140, 30), pr(.tree(3), 778, 152, 38), pr(.tree(0), 730, 140, 28),
                pr(.mark(6), 364, 218, 17), pr(.mark(4), 66, 312, 17), pr(.mark(4), 250, 322, 15), pr(.thing(.duck), 108, 334, 8),
                pr(.mark(5), 806, 262, 22), pr(.mark(1), 96, 232, 14), pr(.mark(1), 616, 358, 13), pr(.mark(1), 372, 266, 12), pr(.mark(1), 596, 196, 13),
                pr(.mark(3), 492, 268, 22), pr(.mark(3), 380, 336, 24), pr(.thing(.squirrel), 600, 236, 8), pr(.thing(.bird), 300, 60, 9),
                prf(.bush(0), 30, 396, 40), prf(.mark(1), 110, 392, 18), prf(.tree(0), 812, 398, 50), prf(.mark(1), 640, 392, 16)])

    static let pad = VLayout(
        hz: 210,
        spots: [sp(140, 520, 100, isl), sp(566, 338, 92, dk), sp(152, 338, 90, sh), sp(584, 510, 98, tn), sp(474, 650, 96, pl),
                sp(246, 650, 98, mt), sp(626, 664, 78, mt), sp(84, 672, 72, mt), sp(404, 500, 64, mt)],
        areas: [VArea(0, VKit.round((360, 350), 310, 86, seed: 2)), VArea(0, VKit.round((520, 610), 270, 130, seed: 5)), VArea(2, VKit.round((112, 548), 174, 74, seed: 4)),
                VArea(1, [(60, 168), (252, 212)]), VArea(1, [(468, 212), (660, 168)]), VArea(1, [(-160, 190), (56, 168)]), VArea(1, [(664, 168), (880, 190)])],
        paths: [VPath(0, [(350, 900), (350, 770), (360, 700), (330, 590), (300, 500), (360, 420), (360, 330)]),
                VPath(1, [(360, 700), (520, 744), (700, 716), (900, 736), (1040, 720)]), VPath(1, [(350, 770), (200, 760), (40, 776), (-160, 756), (-320, 770)])],
        props: [pr(.mark(0), 360, 312, 78), pr(.tree(0), 40, 270, 54), pr(.tree(3), 98, 250, 40), pr(.tree(3), 690, 266, 50), pr(.tree(0), 634, 246, 38),
                pr(.mark(6), 252, 404, 27), pr(.mark(6), 468, 404, 27), pr(.mark(4), 16, 566, 24), pr(.mark(4), 252, 572, 22), pr(.thing(.duck), 56, 606, 11),
                pr(.mark(5), 692, 430, 34), pr(.mark(1), 30, 424, 18), pr(.mark(1), 696, 604, 18), pr(.mark(1), 478, 486, 16), pr(.mark(1), 24, 706, 18), pr(.mark(1), 330, 470, 15),
                pr(.mark(3), 284, 566, 32), pr(.mark(3), 420, 722, 32), pr(.bush(0), 702, 704, 30), pr(.thing(.squirrel), 700, 524, 11), pr(.thing(.butterfly), 430, 590, 9),
                pr(.thing(.bird), 600, 130, 11), pr(.thing(.balloon), 110, 120, 16), pr(.tuft(0), 300, 612, 18),
                pr(.tree(0), -60, 300, 54), pr(.tree(3), 786, 316, 54), pr(.mark(6), -44, 470, 27), pr(.mark(2), 786, 500, 44), pr(.mark(3), -30, 650, 32), pr(.tree(0), 790, 650, 56),
                pr(.tree(3), -150, 420, 56), pr(.tree(0), 880, 440, 56), pr(.mark(1), 770, 590, 18), pr(.mark(1), -70, 590, 18),
                prf(.bush(0), 704, 732, 48), prf(.mark(1), 40, 724, 24), prf(.mark(1), 98, 728, 20), prf(.mark(3), 190, 730, 44)])

    static let theme = VTheme(layouts: [portrait, landscape, pad], land: land, area: area, path: path, mark: mark, live: live, filler: 2, sparkle: 0xffd24a)

    private static let coral: UInt32 = 0xe8604a, cream: UInt32 = 0xfff4dc, gold: UInt32 = 0xf5c93a, teal: UInt32 = 0x2f8f8a

    // MARK: 땅

    private static func land(_ v: V, _ lay: VLayout) {
        let st = v.st, hz = lay.hz, span = st.bottom - hz, u = st.u
        // 노을 하늘(세 겹)
        v.g.fill(Path(CGRect(x: -300, y: -300, width: st.W + 600, height: st.H + 600)), with: .linearGradient(
            Gradient(stops: [.init(color: vc(0xf2909a), location: 0), .init(color: vc(0xf9ad8a), location: 0.45), .init(color: vc(0xffe7ae), location: 1)]),
            startPoint: CGPoint(x: 0, y: 0), endPoint: CGPoint(x: 0, y: st.y(hz))))
        // 먼 언덕 뒤로 지는 해
        let sx = st.W * (st.kind == 0 ? 0.6 : 0.72), sy = st.y(hz - 62), g = v.g
        for i in 0..<10 {
            let a = Double(i) / 10 * TAU + v.t * 0.05
            var ray = Path(); ray.move(to: CGPoint(x: sx, y: sy)); ray.addLine(to: CGPoint(x: sx + cos(a - 0.09) * 120 * u, y: sy + sin(a - 0.09) * 120 * u)); ray.addLine(to: CGPoint(x: sx + cos(a + 0.09) * 120 * u, y: sy + sin(a + 0.09) * 120 * u)); ray.closeSubpath()
            g.fill(ray, with: .radialGradient(Gradient(colors: [vc(0xfff3c4, 0.3), vc(0xfff3c4, 0)]), center: CGPoint(x: sx, y: sy), startRadius: 30 * u, endRadius: 120 * u))
        }
        let pulse = 1 + sin(v.t * 0.8) * 0.02
        g.fill(ellipsePath(sx, sy, 54 * u * pulse, 54 * u * pulse), with: .color(vc(0xfff3c4, 0.28)))
        g.fill(ellipsePath(sx, sy, 40 * u, 40 * u), with: .color(vc(0xffd978))); g.fill(ellipsePath(sx - 8 * u, sy - 10 * u, 22 * u, 20 * u), with: .color(vc(0xffe7a0, 0.8)))
        VKit.clouds(v, [(hz - 158, 26, 4), (hz - 112, 18, 3)], vc(0xfff1e4, 0.92))
        func wave(_ base: Double, _ amp: Double, _ step: Double, _ s: Double) -> [(Double, Double)] {
            var pts: [(Double, Double)] = []; var x = floor((st.left - 60) / step) * step
            while x <= st.right + step + 60 { pts.append((x, base - amp * (0.5 + 0.5 * sin(x / step * 1.9 + s)))); x += step }
            return pts
        }
        v.ridge(wave(hz - 26, 56, 120, 9.7), vc(0xf2b48e)); v.ridge(wave(hz - 6, 40, 86, 11.9), vc(0xa9d6a4))
        v.ridge(wave(hz + 8, 14, 150, 10.7), vc(0x8fd6a0)); v.ridge(wave(hz + span * 0.36, 22, 210, 12.7), vc(0x80ce96)); v.ridge(wave(hz + span * 0.72, 24, 260, 14.7), vc(0x72c58c))
        // 잔디에 핀 작은 꽃들
        for i in 0..<46 {
            let x = st.left + (st.right - st.left) * vrand(i, 11), y = hz + 34 + (span - 40) * vrand(i, 12), c = v.at(x, y)
            if i % 3 == 0 { c.fill(ellipsePath(0, 0, 2.2, 2.2), with: .color(vc(0xfffaf0, 0.9))); c.fill(ellipsePath(0, 0, 0.9, 0.9), with: .color(vc(gold))) }
            else { c.fill(ellipsePath(0, 0, 3.4, 1.3), with: .color(vc(i % 3 == 1 ? 0xa9e4ad : 0x62b880, 0.55))) }
        }
    }

    private static func area(_ v: V, _ a: VArea) {
        if a.kind == 1 { lights(v, a.pts[0], a.pts[1]); return }
        let xs = a.pts.map { $0.0 }, ys = a.pts.map { $0.1 }
        let x0 = xs.min() ?? 0, x1 = xs.max() ?? 0, y0 = ys.min() ?? 0, y1 = ys.max() ?? 0, cx = (x0 + x1) / 2, cy = (y0 + y1) / 2, rx = (x1 - x0) / 2, ry = (y1 - y0) / 2
        if a.kind == 0 {   // 줄무늬로 깎은 잔디밭
            VKit.blob(v, a.pts, fill: vc(0xa6e0a6), rim: vc(0x5cb07c), lift: 4)
            var g = v.g; g.clip(to: v.smooth(a.pts, closed: true))
            var x = x0 - 20
            while x < x1 + (y1 - y0) * 0.5 {
                var s = Path(); s.addLines([v.pt(x, y0 - 6), v.pt(x + 17, y0 - 6), v.pt(x + 17 - (y1 - y0) * 0.5, y1 + 6), v.pt(x - (y1 - y0) * 0.5, y1 + 6)]); s.closeSubpath()
                g.fill(s, with: .color(vc(0xbcebb6, 0.6))); x += 34
            }
            return
        }
        // 개구리 연못
        VKit.blob(v, a.pts, fill: vc(0x78cbdc), rim: vc(0xf6e8b8), rimW: 4)
        VKit.blob(v, a.pts.map { (cx + ($0.0 - cx) * 0.72 - rx * 0.06, cy + ($0.1 - cy) * 0.62 - ry * 0.12) }, fill: vc(0x9bdcea, 0.6))
        for i in 0..<2 {
            let f = (v.t * 0.3 + Double(i) * 0.5).truncatingRemainder(dividingBy: 1), g = v.at(cx + (i == 0 ? -0.42 : 0.5) * rx, cy + (i == 0 ? 0.42 : -0.3) * ry)
            g.stroke(ellipsePath(0, 0, 6 + f * 22, 2 + f * 7), with: .color(vc(0xffffff, 0.65 * (1 - f))), lineWidth: 1.3)
        }
        VKit.shimmer(v, [(cx + rx * 0.3, cy - ry * 0.5), (cx - rx * 0.2, cy + ry * 0.62)], vc(0xffffff, 0.55))
        for (i, q) in [(0.56, 0.36), (-0.62, -0.34), (0.2, -0.6), (0.74, -0.08)].enumerated() {
            let g = v.at(cx + q.0 * rx, cy + q.1 * ry + sin(v.t * 1.1 + Double(i)) * 0.8), d = Pen(g: g, k: 9 - Double(i % 2) * 2)
            d.e(0, 0, 1, 0.42, vc(0x4fae78)); d.e(-0.1, -0.04, 0.72, 0.28, vc(0x6cc48a)); d.p([(0, 0), (1.05, -0.2), (1.05, 0.2)], vc(0x78cbdc))
            if i % 2 == 0 { for j in 0..<5 { let b = Double(j) / 5 * TAU; d.e(-0.2 + cos(b) * 0.2, -0.16 + sin(b) * 0.1, 0.17, 0.11, vc(0xfbd0dc)) }; d.e(-0.2, -0.18, 0.1, 0.07, vc(gold)) }
        }
    }

    /// 줄에 매단 알전구
    private static func lights(_ v: V, _ a: (Double, Double), _ b: (Double, Double)) {
        let p0 = v.pt(a.0, a.1), p1 = v.pt(b.0, b.1), u = v.st.u, c = CGPoint(x: (p0.x + p1.x) / 2, y: (p0.y + p1.y) / 2 + 22 * u)
        var line = Path(); line.move(to: p0); line.addQuadCurve(to: p1, control: c)
        v.g.stroke(line, with: .color(vc(0x6a4a3a, 0.65)), lineWidth: 1.2 * u)
        let n = max(6, Int(hypot(Double(p1.x - p0.x), Double(p1.y - p0.y)) / (15 * u))), cs: [UInt32] = [0xfff0a0, 0xff8f78, 0x8fe6d6, 0xfffaf0]
        for i in 0..<n {
            let f = (Double(i) + 0.5) / Double(n), m = 1 - f, tw = 0.5 + 0.5 * sin(v.t * 2.6 + Double(i) * 1.9)
            let x = m * m * p0.x + 2 * m * f * c.x + f * f * p1.x, y = m * m * p0.y + 2 * m * f * c.y + f * f * p1.y + 3.4 * u
            v.g.fill(ellipsePath(x, y, 7.5 * u, 7.5 * u), with: .color(vc(0xfff3c4, 0.14 + 0.2 * tw)))
            v.g.fill(ellipsePath(x, y, 3.1 * u, 3.6 * u), with: .color(vc(cs[i % cs.count]))); v.g.fill(ellipsePath(x - 0.9 * u, y - 1.1 * u, 1 * u, 1.1 * u), with: .color(vc(0xffffff, 0.7)))
        }
    }

    // MARK: 오선지 길

    private static func path(_ v: V, _ p: VPath, _ path: Path) {
        let u = v.st.u, line = vc(0x8a6248, 0.62)
        VKit.road(v, path, w: 23, edge: vc(0x4f9f72), fill: vc(0xfff6e2))
        v.stroke(path, line, 16.2); v.stroke(path, vc(0xfff6e2), 14.4); v.stroke(path, line, 8.6); v.stroke(path, vc(0xfff6e2), 6.8); v.stroke(path, line, 0.9)
        // 길을 따라 놓인 음표: 가락이 무대에서 흘러 내려오듯 하나씩 통통 커진다
        let n = p.kind == 0 ? max(8, Int(Double(path.boundingRect.height + path.boundingRect.width) / (34 * u))) : 7, cs: [UInt32] = [coral, teal, 0x3a4a6a, 0xf28a3a]
        let offs = [-5.7, 1.9, -1.9, 5.7, 0, -3.8, 3.8], head = 1 - (v.t * 0.16).truncatingRemainder(dividingBy: 1)
        for i in 0..<n {
            let f = (Double(i) + 0.6) / Double(n) * 0.94 + 0.02, (q, ang) = v.along(path, f), o = offs[(i * 3 + p.pts.count) % offs.count] * u
            var d0 = abs(f - head); d0 = min(d0, 1 - d0)
            let s = 1 + 0.55 * max(0, 1 - d0 * 9), c = vc(cs[i % cs.count])
            var g = v.g; g.translateBy(x: Double(q.x) - sin(ang) * o, y: Double(q.y) + cos(ang) * o - (s - 1) * 6 * u); g.scaleBy(x: u * s, y: u * s)
            g.fill(ellipsePath(0, 0, 3.7, 2.8, -0.4), with: .color(c)); g.fill(Path(CGRect(x: 2.5, y: -11, width: 1.2, height: 11)), with: .color(c))
            if i % 2 == 0 { var fl = Path(); fl.addLines([CGPoint(x: 3.7, y: -11), CGPoint(x: 8, y: -7.6), CGPoint(x: 3.7, y: -6)]); fl.closeSubpath(); g.fill(fl, with: .color(c)) }
        }
    }

    // MARK: 이 마을만의 것

    private static func note(_ d: Pen, _ x: Double, _ y: Double, _ s: Double, _ c: Color) {
        d.e(x, y, 0.1 * s, 0.075 * s, c, -0.4); d.r(x + 0.065 * s, y - 0.3 * s, 0.035 * s, 0.3 * s, 0, c); d.p([(x + 0.065 * s, y - 0.3 * s), (x + 0.23 * s, y - 0.2 * s), (x + 0.1 * s, y - 0.15 * s)], c)
    }
    /// 점들을 부드럽게 잇는 선(붓 단위)
    private static func curve(_ pts: [(Double, Double)], _ k: Double) -> Path {
        let q = pts.map { CGPoint(x: $0.0 * k, y: $0.1 * k) }, n = q.count
        var p = Path(); p.move(to: q[0])
        for i in 0..<(n - 1) {
            let p0 = q[max(0, i - 1)], p1 = q[i], p2 = q[i + 1], p3 = q[min(n - 1, i + 2)]
            p.addCurve(to: p2, control1: CGPoint(x: p1.x + (p2.x - p0.x) / 6, y: p1.y + (p2.y - p0.y) / 6), control2: CGPoint(x: p2.x - (p3.x - p1.x) / 6, y: p2.y - (p3.y - p1.y) / 6))
        }
        return p
    }
    private static func thing(_ d: Pen, _ kind: K, _ x: Double, _ y: Double, _ s: Double, _ a: Double, _ t: Double) {
        Things.draw(d.turned(x, y, 0).g, kind, k: d.k * s, a: a, on: false, t: t)
    }

    private static func mark(_ v: V, _ kind: Int, _ g: GraphicsContext, _ k: Double, _ id: Int) {
        let d = Pen(g: g, k: k), t = v.t, a = v.a(id, 1.4), kick = sin(a * .pi)
        switch kind {
        case 0:   // 조개 무대: 꼬마 악단이 연주하고 알전구가 깜빡인다
            VKit.shadow(g, k * 1.8)
            d.r(-1.64, -0.34, 3.28, 0.34, 0.07, vc(0xc99a62)); d.r(-1.64, -0.34, 3.28, 0.1, 0.05, vc(0xe6c48f))
            for i in 0..<9 { d.e(-1.44 + Double(i) * 0.36, -0.22, 0.18, 0.11, vc(i % 2 == 0 ? coral : cream)) }
            d.r(-0.3, -0.1, 0.6, 0.1, 0.03, vc(0xf3dcb0)); d.r(-0.22, -0.19, 0.44, 0.09, 0.03, vc(0xe6c48f))
            let up = kick * 0.07
            for (i, b) in [(1.5, 1.62, coral), (1.3, 1.4, cream), (1.1, 1.18, 0xf5a84a), (0.9, 0.96, cream), (0.72, 0.76, teal)].enumerated() { d.dome(0, -0.34, b.0, b.1 + up * (1 - Double(i) * 0.15), vc(b.2)) }
            d.dome(0, -0.34, 0.5, 0.56 + up * 0.3, vc(0x3fa7a0))
            for (x, y) in [(-0.4, -0.78), (0.42, -0.74), (0.0, -0.98), (-0.2, -0.56), (0.24, -0.5)] { d.star(x, y, 0.045, vc(0xfff3c4, 0.6 + 0.4 * sin(t * 2 + x * 9))) }
            d.e(0, -0.35, 1.5, 0.13, vc(0xf3dcb0)); d.e(0, -0.37, 1.36, 0.09, vc(0xfff4dc))
            // 악단
            for (i, m) in [(K.chick, -0.42, 0.17), (K.bear, 0.0, 0.2), (K.frog, 0.42, 0.18)].enumerated() {
                let hop = abs(sin(t * 3 + Double(i) * 1.2)) * 0.035 + kick * 0.12 * (i == 1 ? 1 : 0.6)
                thing(d, m.0, m.1, -0.37 - hop, m.2, a, t)
            }
            let baton = d.turned(0.16, -0.66 - kick * 0.12, sin(t * 6) * 0.5 - 0.6); baton.r(0, -0.012, 0.3, 0.024, 0.01, vc(0xfffaf0))
            // 조개 테두리의 알전구
            for i in 0..<11 {
                let an = Double.pi * (Double(i) + 0.5) / 11, x = -cos(an) * 1.5, y = -0.34 - sin(an) * (1.62 + up), on = (Int(t * 2.5) + i) % 3 == 0 || a > 0
                if on { d.e(x, y, 0.15, 0.15, vc(0xfff3c4, 0.4)) }
                d.e(x, y, 0.07, 0.07, vc([0xfff0a0, 0xfffaf0, 0x8fe6d6][i % 3], on ? 1 : 0.75))
            }
            d.star(0, -2.14 - up, 0.2, vc(gold), sin(t) * 0.15 + a * 6); d.star(0, -2.14 - up, 0.09, vc(0xfff3c4), sin(t) * 0.15 + a * 6)
            for s in [-1.0, 1.0] { d.l([(s * 1.58, -0.34), (s * 1.58, -1.0)], vc(0x8a6238), 0.035); d.p([(s * 1.58, -1.0), (s * 1.58 + 0.28, -0.92 + sin(t * 3 + s) * 0.02), (s * 1.58, -0.82)], vc(s < 0 ? gold : teal)) }
            for i in 0..<4 {
                let f = (t * 0.2 + Double(i) / 4).truncatingRemainder(dividingBy: 1), s = i % 2 == 0 ? 1.0 : -1.0
                note(d, s * (0.9 + f * 0.8) + sin(f * 6 + Double(i)) * 0.1, -1.7 - f * (0.9 + kick * 0.4), 1.25, vc([coral, teal, 0xf28a3a, 0x3a4a6a][i], sin(f * .pi)))
            }
        case 1:   // 음표 꽃
            let sw = sin(t * 1.5 + Double(id)) * 0.05 + kick * sin(a * 16) * 0.12, c = vc([coral, gold, 0xf2a6b8, 0xfffaf0, 0xf28a3a][id % 5]), hop = kick * 0.14
            d.l([(0, 0), (sw * 0.5, -0.3), (sw, -0.52 - hop)], vc(0x3f9a6a), 0.07); d.e(0.15, -0.16, 0.15, 0.065, vc(0x4fae78), -0.5); d.e(-0.15, -0.22, 0.14, 0.06, vc(0x62b880), 0.5)
            d.e(sw - 0.02, -0.62 - hop, 0.2, 0.15, c, -0.4); d.e(sw - 0.06, -0.66 - hop, 0.08, 0.05, vc(0xffffff, 0.45), -0.4)
            d.r(sw + 0.12, -1.22 - hop, 0.06, 0.6, 0.02, c); d.p([(sw + 0.12, -1.22 - hop), (sw + 0.42, -1.04 - hop), (sw + 0.18, -0.94 - hop)], c)
        case 3:   // 알전구 가로등
            VKit.shadow(g, k * 0.24)
            let gl = 0.26 + 0.06 * sin(t * 2.2 + Double(id)) + kick * 0.3
            for s in [-1.0, 1.0] { d.e(s * 0.26, -1.08, 0.36, 0.36, vc(0xfff3c4, gl * 0.6)); d.e(s * 0.26, -1.08, 0.22, 0.22, vc(0xfff3c4, gl)) }
            d.r(-0.04, -1.1, 0.08, 1.1, 0.03, vc(0x3f6f6a)); d.r(-0.13, -0.07, 0.26, 0.07, 0.02, vc(0x3f6f6a)); d.r(-0.3, -0.96, 0.6, 0.05, 0.02, vc(0x3f6f6a))
            for s in [-1.0, 1.0] { d.e(s * 0.26, -1.08, 0.14, 0.14, vc(0xfff0a0)); d.e(s * 0.26 - 0.04, -1.12, 0.045, 0.045, vc(0xffffff, 0.8)) }
            d.e(0, -1.14, 0.06, 0.06, vc(gold))
        case 4:   // 연잎 위의 개구리 가수
            d.e(0, 0.02, 1.0, 0.34, vc(0x4fae78)); d.e(-0.1, -0.02, 0.76, 0.24, vc(0x6cc48a)); d.p([(0, 0.02), (1.06, 0.26), (0.8, 0.4)], vc(0x78cbdc))
            let hop = abs(kick) * 0.5 + max(0, sin(t * 2 + Double(id) * 1.7)) * 0.05
            thing(d, .frog, 0, -0.02 - hop, 0.62, a, t)
            let f = (t * 0.36 + Double(id) * 0.37).truncatingRemainder(dividingBy: 1)
            note(d, 0.6 + f * 0.3 + sin(f * 7) * 0.08, -0.9 - f * 0.9, 1.5, vc(id % 2 == 0 ? coral : 0x3a4a6a, sin(f * .pi)))
        case 5:   // 높은음자리표 동상
            VKit.shadow(g, k * 0.5)
            d.r(-0.4, -0.2, 0.8, 0.2, 0.05, vc(0xd9cdb8)); d.r(-0.3, -0.32, 0.6, 0.14, 0.04, vc(0xebe3d2)); d.r(-0.4, -0.2, 0.8, 0.05, 0.02, vc(0xebe3d2))
            var c = g; c.translateBy(x: 0, y: (-0.3 - kick * 0.16) * k); c.rotate(by: .radians(kick * sin(a * 14) * 0.25))
            let clef = curve([(-0.2, -0.16), (-0.1, -0.04), (0.08, -0.1), (0.08, -0.5), (0.0, -1.1), (-0.02, -1.5), (0.08, -1.72), (0.2, -1.6), (0.14, -1.34), (-0.12, -1.06),
                              (-0.3, -0.78), (-0.2, -0.5), (0.04, -0.42), (0.26, -0.56), (0.26, -0.78), (0.1, -0.9), (-0.06, -0.8), (-0.04, -0.66)], k)
            c.stroke(clef.offsetBy(dx: 0, dy: 0.03 * k), with: .color(vc(0xb8862a)), style: StrokeStyle(lineWidth: 0.13 * k, lineCap: .round, lineJoin: .round))
            c.stroke(clef, with: .color(vc(gold)), style: StrokeStyle(lineWidth: 0.11 * k, lineCap: .round, lineJoin: .round))
            c.fill(ellipsePath(-0.2 * k, -0.18 * k, 0.1 * k, 0.1 * k), with: .color(vc(gold)))
            Pen(g: c, k: k).star(0.34, -1.5, 0.07 + 0.02 * sin(t * 3), vc(0xfffaf0, 0.9), t)
        case 6: bench(v, d, id, a, kick)
        default:  // 빈 자리: 축음기, 구경꾼 의자, 큰 북
            switch id % 3 {
            case 0:   // 축음기
                VKit.shadow(g, k * 0.6)
                for s in [-1.0, 1.0] { d.l([(s * 0.3, -0.4), (s * 0.4, 0)], vc(0xc99a62), 0.07) }
                d.e(0, -0.4, 0.56, 0.12, vc(0xc99a62)); d.e(0, -0.43, 0.56, 0.11, vc(0xe6c48f))
                d.r(-0.34, -0.74, 0.68, 0.3, 0.05, vc(coral)); d.r(-0.34, -0.74, 0.68, 0.08, 0.04, vc(0xf08a76)); d.e(-0.08, -0.76, 0.26, 0.07, vc(0x3a4a6a)); d.e(-0.08, -0.76, 0.08, 0.025, vc(gold))
                let crank = d.turned(0.34, -0.58, t * 3 + a * 12); crank.r(0, -0.015, 0.14, 0.03, 0.01, vc(0x8a6238)); crank.e(0.14, 0, 0.04, 0.04, vc(gold))
                d.l([(0.14, -0.76), (0.2, -0.98)], vc(0xc99a2e), 0.07)
                let horn = d.turned(0.2, -0.98, -1.05 + sin(t * 1.6) * 0.04 - kick * 0.16)
                horn.p([(0, -0.05), (0.52, -0.38 - kick * 0.05), (0.52, 0.38 + kick * 0.05), (0, 0.05)], vc(gold)); horn.e(0.54, 0, 0.13, 0.4 + kick * 0.05, vc(0xf9dd7a)); horn.e(0.56, 0, 0.07, 0.24, vc(0xe0a83a))
                for i in 0..<3 {
                    let f = (t * 0.26 + Double(i) / 3).truncatingRemainder(dividingBy: 1)
                    note(d, 0.56 + f * 0.36 + sin(f * 6 + Double(i)) * 0.07, -1.5 - f * 0.6, 0.9, vc([coral, teal, 0x3a4a6a][i], sin(f * .pi)))
                }
            case 1: bench(v, Pen(g: g, k: k * 0.66), id, a, kick)
            default:  // 큰 북
                VKit.shadow(g, k * 0.6)
                d.e(0, -0.1, 0.5, 0.15, vc(0xc9503c)); d.r(-0.5, -0.56, 1.0, 0.46, 0, vc(coral))
                for i in 0..<4 { let x = -0.5 + Double(i) * 0.25; d.l([(x, -0.52), (x + 0.125, -0.14), (x + 0.25, -0.52)], vc(0xfff4dc), 0.03) }
                d.r(-0.5, -0.6, 1.0, 0.08, 0, vc(gold)); d.e(0, -0.58, 0.5, 0.15, vc(gold)); d.e(0, -0.6, 0.44, 0.12 - kick * 0.03, vc(0xfffaf0))
                for s in [-1.0, 1.0] {
                    let st = d.turned(s * 0.62, -1.04, s * (0.5 + 0.3 * max(0, sin(t * 5 + s * 1.57))) + s * kick * 0.3)
                    st.r(-0.02, 0, 0.04, 0.5, 0.02, vc(0xc99a62)); st.e(0, 0.5, 0.06, 0.06, vc(0xfffaf0))
                }
            }
        }
    }

    /// 긴 의자에 앉은 구경꾼 둘
    private static func bench(_ v: V, _ d: Pen, _ id: Int, _ a: Double, _ kick: Double) {
        let wood = vc(0xe6c48f), woodD = vc(0xb98a56), pairs: [(K, K)] = [(.bear, .chick), (.frog, .duck), (.owl, .sheep)], who = pairs[id % pairs.count]
        VKit.shadow(d.g, d.k * 0.95)
        for x in [-0.72, 0.72] { d.r(x - 0.04, -0.92, 0.08, 0.92, 0.02, woodD) }
        d.r(-0.86, -0.92, 1.72, 0.13, 0.04, wood); d.r(-0.86, -0.72, 1.72, 0.13, 0.04, wood)
        d.r(-0.9, -0.42, 1.8, 0.12, 0.04, wood); d.r(-0.9, -0.33, 1.8, 0.05, 0.02, woodD)
        for (i, m) in [who.0, who.1].enumerated() {
            let hop = abs(sin(v.t * 3 + Double(i) * 1.6 + Double(id))) * 0.03 + kick * 0.22 * (i == 0 ? 1 : 0.7)
            thing(d, m, i == 0 ? -0.4 : 0.42, -0.42 - hop, 0.36, a, v.t)
        }
        for x in [-0.78, 0.78] { d.r(x - 0.04, -0.33, 0.08, 0.33, 0.02, woodD) }
    }

    private static func live(_ v: V, _ lay: VLayout, _ paths: [Path]) {
        if let p = paths.first { VKit.walkers(v, p, lay, styles: [4, 0, 6, 3], k: 15, speed: 0.03) }
        if paths.count > 1 { VKit.walkers(v, paths[1], lay, styles: [1, 5], k: 15, seed: 4) }
        VKit.birds(v, n: 3, y: lay.hz - 126)
        // 저녁 반딧불이
        for i in 0..<9 {
            let x = v.st.left + (v.st.right - v.st.left) * vrand(i, 17) + sin(v.t * 0.5 + Double(i)) * 14, y = lay.hz + 50 + (v.st.bottom - lay.hz - 70) * vrand(i, 18) + cos(v.t * 0.7 + Double(i) * 2) * 10
            let o = 0.5 + 0.5 * sin(v.t * 2.2 + Double(i) * 1.9), g = v.at(x, y)
            g.fill(ellipsePath(0, 0, 5, 5), with: .color(vc(0xfffbd0, 0.2 * o))); g.fill(ellipsePath(0, 0, 1.6, 1.6), with: .color(vc(0xfffbd0, 0.35 + 0.6 * o)))
        }
    }
}
