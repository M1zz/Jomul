import SwiftUI

// 처음 만든 장난감들(음악회 악기·작업실 장난감·텃밭·연못)을 마을 놀이와 같은 결로 맞추는 붓.
// 방·친구·재질은 Qb·Qe의 것을 그대로 쓰고, 여기에는 이 장난감들에만 필요한 것(화면 갈래, 재료 토막, 위에서 본 마루와 깔개, 작업대)을 둔다.
// 크기는 모두 pt로 받는다.

/// 화면 갈래: 세로로 든 전화, 가로로 든 전화, 아이패드. 장난감마다 이 셋을 따로 짠다.
enum OtForm { case tall, wide, pad }

enum Ot {
    /// (확인용) JOMUL_DEMO=1…: 손가락 없이도 장난감이 움직이는 장면을 찍을 수 있게 스스로 논다
    static var demo: Int { Qe.demo }
    static func form(_ W: Double, _ H: Double) -> OtForm { min(W, H) > 700 ? .pad : (W > H * 1.1 ? .wide : .tall) }

    private static func hex(_ m: Material) -> UInt32 {
        switch m {
        case .cork: return 0xd6b384
        case .wood: return 0xf3dba6
        case .stone: return 0xa8aab0
        case .iron: return 0x566074
        }
    }
    private static let specks: [(Double, Double)] = [(-0.5, -0.3), (0.2, -0.55), (0.55, 0.1), (-0.15, 0.25), (0.3, 0.55), (-0.55, 0.5), (0.05, -0.1), (-0.3, -0.65), (0.6, -0.45)]

    /// 재료가 눈으로 구별되는 통통한 토막·공: 코르크는 숭숭 뚫린 점, 나무는 나이테, 돌은 얼룩, 쇠는 짙고 반짝인다.
    /// angle은 무늬만 돌린다(빛은 늘 위에서 든다). grow는 집었을 때 살짝 커지는 정도.
    static func thing(_ ctx: GraphicsContext, _ mat: Material, round: Bool, x: Double, y: Double, half: Double, angle: Double = 0) {
        let h = hex(mat), rect = CGRect(x: x - half, y: y - half, width: half * 2, height: half * 2)
        let shape = round ? Path(ellipseIn: rect) : Path(roundedRect: rect, cornerRadius: half * 0.3)
        ctx.volume(rect) { l in
            if round { Qb.ball(l, x, y, half, h, shine: false) } else { Qb.solid(l, shape, h) }
            var d = l
            d.clip(to: shape); d.translateBy(x: x, y: y); d.rotate(by: .radians(angle))
            switch mat {
            case .wood:
                if round {
                    for k in [0.72, 0.46, 0.2] { d.stroke(ellipsePath(half * 0.1, half * 0.08, half * k, half * k * 0.8), with: .color(Qb.dark(h, 0.4).opacity(0.3)), lineWidth: max(1.5, half * 0.06)) }
                } else {
                    for k in [-0.45, 0.0, 0.45] {
                        var p = Path()
                        p.move(to: CGPoint(x: -half, y: half * k)); p.addQuadCurve(to: CGPoint(x: half, y: half * (k + 0.1)), control: CGPoint(x: 0, y: half * (k - 0.22)))
                        d.stroke(p, with: .color(Qb.dark(h, 0.4).opacity(0.3)), lineWidth: max(1.5, half * 0.06))
                    }
                }
            case .cork:
                for (i, s) in specks.enumerated() { d.fill(ellipsePath(half * s.0, half * s.1, half * (i % 2 == 0 ? 0.1 : 0.07), half * 0.07), with: .color(Qb.dark(h, 0.5).opacity(0.5))) }
            case .stone:
                for (i, s) in specks.enumerated() { d.fill(ellipsePath(half * s.0, half * s.1, half * 0.1, half * 0.08, Double(i)), with: .color(i % 2 == 0 ? .white.opacity(0.4) : Qb.dark(h, 0.5).opacity(0.35))) }
            case .iron:
                d.stroke(ellipsePath(0, 0, half * 0.62, half * 0.62), with: .color(.white.opacity(0.14)), lineWidth: max(2, half * 0.1))
                d.fill(ellipsePath(half * 0.55, 0, half * 0.13, half * 0.13), with: .color(Qb.c(Qb.mustard)))
            }
            l.fill(ellipsePath(x - half * 0.38, y - half * 0.44, half * 0.24, half * 0.13, -0.6), with: .color(.white.opacity(mat == .iron ? 0.7 : 0.5)))
        }
    }

    /// 위에서 내려다본 마루: 가로 널빤지와 엇갈린 이음. 화면 끝 너머까지 칠한다.
    static func floorTop(_ ctx: GraphicsContext, _ W: Double, _ H: Double, from top: Double = -BLEED, base: UInt32 = 0xe9d2a8, step: Double = 72) {
        ctx.fill(Path(CGRect(x: -BLEED, y: top, width: W + BLEED * 2, height: H + BLEED - top)), with: .color(Qb.c(base)))
        var seams = Path(), y = top, row = 0
        while y < H + BLEED {
            if row % 2 == 1 { ctx.fill(Path(CGRect(x: -BLEED, y: y, width: W + BLEED * 2, height: step)), with: .color(.white.opacity(0.07))) }
            seams.addRect(CGRect(x: -BLEED, y: y, width: W + BLEED * 2, height: 2.5))
            var x = -BLEED + Qg.rnd(row, 0.37) * 280
            while x < W + BLEED { seams.addRect(CGRect(x: x, y: y, width: 2.5, height: step)); x += 330 }
            y += step; row += 1
        }
        ctx.fill(seams, with: .color(Qb.dark(base, 0.35).opacity(0.28)))
    }

    /// 위에서 본 네모 깔개: 테두리 두 줄, 짧은 쪽 끝에 술
    static func mat(_ ctx: GraphicsContext, _ r: CGRect, _ h: UInt32, band: UInt32 = 0xfffaf0, rad: Double = 30) {
        let wide = r.width >= r.height, n = 9
        for i in 0..<n {                                         // 술
            let f = (Double(i) + 0.5) / Double(n)
            for s in [0.0, 1.0] {
                let p = wide ? CGRect(x: s == 0 ? r.minX - 11 : r.maxX - 3, y: r.minY + r.height * (0.1 + 0.8 * f) - 3, width: 14, height: 6)
                             : CGRect(x: r.minX + r.width * (0.1 + 0.8 * f) - 3, y: s == 0 ? r.minY - 11 : r.maxY - 3, width: 6, height: 14)
                ctx.fill(Path(roundedRect: p, cornerRadius: 3), with: .color(Qb.c(band)))
            }
        }
        ctx.fill(Path(roundedRect: r.offsetBy(dx: 0, dy: 5), cornerRadius: rad), with: .color(Qb.c(0x3a2640, 0.13)))
        ctx.fill(Path(roundedRect: r, cornerRadius: rad), with: .color(Qb.c(h)))
        ctx.stroke(Path(roundedRect: r.insetBy(dx: 15, dy: 15), cornerRadius: max(6, rad - 10)), with: .color(Qb.c(band, 0.75)), lineWidth: 5)
        ctx.stroke(Path(roundedRect: r.insetBy(dx: 27, dy: 27), cornerRadius: max(4, rad - 18)), with: .color(Qb.lite(h, 0.28)), lineWidth: 3)
    }

    /// 벽(물방울 무늬)과 그 앞의 작업대: 상판은 y에서 시작하고 그 아래 앞판이 화면 끝까지 내려간다
    static func bench(_ ctx: GraphicsContext, _ W: Double, _ H: Double, y: Double, top: UInt32 = 0xddb987, front: UInt32 = 0xc99a62, slab: Double = 22) {
        ctx.fill(Path(CGRect(x: -BLEED, y: y + slab, width: W + BLEED * 2, height: H + BLEED - y)), with: .color(Qb.c(front)))
        var x = -BLEED + 40.0
        let dh = min(64.0, H - y - slab - 36)                    // 서랍(자리가 있을 때만)
        while x < W + BLEED {
            ctx.fill(Path(CGRect(x: x, y: y + slab, width: 3, height: H + BLEED)), with: .color(Qb.dark(front, 0.3).opacity(0.25)))
            if dh > 34 {
                let r = CGRect(x: x + 16, y: y + slab + 20, width: 150 - 29, height: dh)
                ctx.fill(Path(roundedRect: r.offsetBy(dx: 0, dy: 3), cornerRadius: 10), with: .color(Qb.dark(front, 0.3).opacity(0.3)))
                ctx.fill(Path(roundedRect: r, cornerRadius: 10), with: .color(Qb.lite(front, 0.14)))
                Qb.ball(ctx, Double(r.midX), Double(r.midY), 8, Qb.cream, shine: false)
            }
            x += 150
        }
        ctx.fill(Path(CGRect(x: -BLEED, y: y + slab, width: W + BLEED * 2, height: 12)), with: .linearGradient(
            Gradient(colors: [Qb.c(0x3a2640, 0.2), Qb.c(0x3a2640, 0)]), startPoint: CGPoint(x: 0, y: y + slab), endPoint: CGPoint(x: 0, y: y + slab + 12)))
        ctx.fill(Path(CGRect(x: -BLEED, y: y, width: W + BLEED * 2, height: slab)), with: .color(Qb.c(top)))
        ctx.fill(Path(CGRect(x: -BLEED, y: y, width: W + BLEED * 2, height: 5)), with: .color(.white.opacity(0.38)))
        ctx.fill(Path(CGRect(x: -BLEED, y: y + slab - 5, width: W + BLEED * 2, height: 5)), with: .color(Qb.dark(top, 0.3).opacity(0.45)))
    }
    /// 벽: 바탕색과 물방울 무늬
    static func wall(_ ctx: GraphicsContext, _ W: Double, _ H: Double, _ h: UInt32, to y: Double, kind: Int = 0, step: Double = 56) {
        ctx.fill(Path(Qe.full(W, H)), with: .color(Qb.c(h)))
        Qe.wallpaper(ctx, W, -BLEED, y, kind: kind, c: .white, o: 0.3, step: step)
    }

    /// 병(선반 위 소품): 색 구슬이 든 유리병
    static func jar(_ ctx: GraphicsContext, _ x: Double, _ y: Double, k: Double, _ h: UInt32) {
        let r = CGRect(x: x - k * 0.34, y: y - k * 0.86, width: k * 0.68, height: k * 0.86)
        ctx.fill(Path(roundedRect: r, cornerRadius: k * 0.16), with: .color(.white.opacity(0.55)))
        var g = ctx; g.clip(to: Path(roundedRect: r, cornerRadius: k * 0.16))
        g.fill(Path(CGRect(x: r.minX, y: r.minY + r.height * 0.4, width: r.width, height: r.height)), with: .color(Qb.c(h)))
        g.fill(Path(CGRect(x: r.minX + k * 0.08, y: r.minY, width: k * 0.08, height: r.height)), with: .color(.white.opacity(0.5)))
        ctx.fill(Path(roundedRect: CGRect(x: x - k * 0.27, y: y - k, width: k * 0.54, height: k * 0.18), cornerRadius: k * 0.05), with: .color(Qb.c(Qb.oak)))
    }

    /// 눌린 자리에서 번지는 굵고 부드러운 고리(닿았다는 대답)
    static func ring(_ ctx: GraphicsContext, _ x: Double, _ y: Double, age: Double, r: Double = 46, _ c: Color = .white) {
        guard age < 0.5 else { return }
        let f = age / 0.5, q = r * (0.3 + 0.7 * Qe.ease(f))
        ctx.stroke(ellipsePath(x, y, q, q), with: .color(c.opacity(0.75 * (1 - f))), lineWidth: 6 * (1 - f) + 1.5)
    }
}
