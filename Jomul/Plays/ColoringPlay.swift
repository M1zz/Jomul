import SwiftUI

/// 색칠 놀이 — 흰 종이에 굵은 선 그림(물고기·집·나비·자동차·꽃·돛단배). 물감을 톡 눌러 고르고, 그림의 칸을 톡 치면
/// 누른 자리에서 색이 물들 듯 번져 칸을 채운다. 칠한 칸도 다른 색으로 다시 칠할 수 있고 정답 색은 없다(종이 바탕도 옅게 물든다).
/// 칸을 모두 채우면 그림이 살아나 움직이고(헤엄·폴짝·팔랑·부릉·빙글·출렁) 환호한 뒤 다음 그림이 나온다.
final class ColoringPlay: ToyModel {
    /// 칸 하나: 그림 좌표(가운데가 0, 한 변 100)로 된 닫힌 모양. motion은 다 칠했을 때의 움직임
    /// (1 살랑 꼬리, 2 팔랑 날개, 3 빙글 바퀴, 4 동동, 5 두근, 6 꽃잎 흔들), white·ink·line은 칸 위에 얹는 눈·바큇살 같은 선.
    /// still인 칸(땅·길·바다·해·물방울)은 그림이 살아나도 주인공을 따라 움직이지 않고 제자리에 있다.
    struct Cell { var path: Path; var motion = 0; var pivot = CGPoint.zero; var white: Path? = nil; var ink: Path? = nil; var line: Path? = nil; var still = false }
    private struct Fill { var c = -1, prev = -1; var o = CGPoint.zero; var t = 9.0, bump = 9.0 }
    static let hexes: [UInt32] = [0xe8604a, 0xf5c93a, 0x4fb8a0, 0x4fa3dc, 0x9a7fd0, 0xee8fa8]
    private static let dur = 0.6

    private var clock = Clock(), sparks = Sparks()
    private var W = 0.0, H = 0.0
    private var rolls = Rolls()                    // 화면이 돌면 물감 여섯이 굴러서 제자리를 찾는다
    private var pic = 0, fills: [Fill] = []          // fills의 마지막 하나는 종이 바탕
    private var sel = 0, selT = 9.0, idleT = 0.0, hop = 9.0
    private var wait = 0.0, doneT = -1.0, swapT = -1.0, alive = 0.0, spin = 0.0, autoT = 0.0
    private var last: [Int: Int] = [:]
    private var frozen: Bool { Qa.demo >= 10 }

    // 자리: 종이와 물감 쟁반. 세로는 종이 아래, 가로는 종이 옆. 아이패드는 손 크기로 묶어 가운데.
    private var F: CGRect {
        if Qa.pad(W, H) { return Qd.stage(W, H, maxW: W > H ? 1040 : 760, maxH: W > H ? 700 : 980) }
        return CGRect(x: W * 0.035, y: H * 0.06, width: W * 0.93, height: H * 0.9)
    }
    private var wide: Bool { F.width > F.height * 1.1 }
    private var band: Double { wide ? clamp(F.width * 0.24, 130, 210) : clamp(F.height * 0.25, 150, 230) }
    private var P: CGRect {
        let f = F, gap = 14.0
        if wide { let w = min(f.width - band - gap, f.height * 1.3); return CGRect(x: f.midX - (w + gap + band) / 2, y: f.minY, width: w, height: f.height) }
        let h = min(f.height - band - gap, f.width * 1.12)
        return CGRect(x: f.minX, y: f.midY - (h + gap + band) / 2, width: f.width, height: h)
    }
    private var tray: CGRect {
        let p = P
        return wide ? CGRect(x: p.maxX + 14, y: p.minY, width: band, height: p.height) : CGRect(x: p.minX, y: p.maxY + 14, width: p.width, height: band)
    }
    private var cols: Int { wide ? 2 : 3 }
    private func pot(_ j: Int) -> CGPoint {
        let t = tray, rows = 6 / cols
        return CGPoint(x: t.minX + t.width * (Double(j % cols) + 0.5) / Double(cols), y: t.minY + t.height * (Double(j / cols) + 0.5) / Double(rows))
    }
    private var potR: Double { min(48, min(tray.width / Double(cols), tray.height / Double(6 / cols)) * 0.33) }
    private var unit: Double { min(P.width, P.height) / 100 }
    private func screen(_ u: CGPoint) -> CGPoint { CGPoint(x: P.midX + u.x * unit, y: P.midY + u.y * unit) }
    private func color(_ c: Int, tint: Bool = false) -> Color { c < 0 ? .white : Color(hex: tint ? Qa.mix(Self.hexes[c], 0xffffff, 0.6) : Self.hexes[c]) }

    private func load(_ k: Int) {
        pic = k; fills = Array(repeating: Fill(), count: Self.pics[k].count + 1)
        doneT = -1; wait = 0; idleT = 0; autoT = 0; last = [:]
    }

    func tick(_ date: Date, _ size: CGSize) {
        let fresh = W == 0
        W = size.width; H = size.height
        let dt = clock.step(date); sparks.tick(dt)
        rolls.track(size, dt, (0..<6).map { pot($0) }, r: potR)
        if fresh {
            let d = Qa.demo
            load(d >= 10 ? d % 10 % Self.pics.count : d > 0 ? 0 : Int.random(in: 0..<Self.pics.count))
            sel = d > 0 ? 0 : Int.random(in: 0..<6)
            if d >= 10, d < 20 {                                        // (확인용) 1N: N번 그림을 다 칠해 살아난 모습
                for i in 0..<fills.count - 1 { fills[i].c = (i * 5 + pic * 2 + 1) % 6 }
                doneT = 0; Cheer.win(&sparks, P.midX, P.midY)
            }
        }
        selT += dt; idleT += dt; hop += dt
        for i in fills.indices { fills[i].t += dt; fills[i].bump += dt }
        alive += ((doneT >= 0 ? 1 : 0) - alive) * min(1, dt * 5); spin += dt * 5.5 * alive
        if Qa.demo == 1, doneT < 0, swapT < 0, wait <= 0 {              // (확인용) 1: 손가락 없이 한 칸씩 칠해 나간다
            autoT += dt
            if autoT > 0.6, let i = fills.indices.dropLast().first(where: { fills[$0].c < 0 }) {
                autoT = 0; sel = (i * 5 + pic * 2 + 1) % 6; selT = 0
                let b = Self.pics[pic][i].path.boundingRect
                paint(i, screen(CGPoint(x: b.midX, y: b.midY)))
            }
        }
        if wait > 0 { wait -= dt; if wait <= 0 { doneT = 0; Cheer.win(&sparks, P.midX, P.midY) } }
        if doneT >= 0 {
            let b = doneT; doneT += dt
            for at in [0.8, 2.0] where b < at && doneT >= at { voice(); sparks.hearts(P.midX, P.midY - unit * 30) }
            if doneT > 3.6, !frozen { swapT = 0; doneT = -1; S.tick(2) }
        }
        if swapT >= 0 {
            let b = swapT; swapT += dt
            if b < 0.35, swapT >= 0.35 { load((pic + 1) % Self.pics.count); S.pop() }
            if swapT > 0.9 { swapT = -1 }
        }
    }

    /// 살아난 그림이 내는 소리: 물고기 뽀글, 집 똑똑, 나비 반짝, 자동차 빵빵, 꽃 딩, 배 찰랑
    private func voice() {
        switch pic {
        case 0: S.drop(PENTA[5], 0.5); S.drop(PENTA[7], 0.4)
        case 1: S.wood(PENTA[4], 0.6); S.wood(PENTA[5], 0.5)
        case 2: S.glass(PENTA[8], 0.4); S.glass(PENTA[9], 0.3)
        case 3: S.boing(PENTA[2], 0.5); S.boing(PENTA[2], 0.4)
        case 4: S.bell(PENTA[7], 0.3)
        default: S.splash(0.4)
        }
    }

    /// 칸 i를 지금 고른 색으로 칠한다. 누른 자리 p에서 번지기 시작한다.
    private func paint(_ i: Int, _ p: CGPoint) {
        let n = fills.count - 1
        if fills[i].c == sel { fills[i].bump = 0; S.tick(sel); Haptic.buzz(3); return }
        let first = fills[i].c < 0
        fills[i].prev = fills[i].c; fills[i].c = sel; fills[i].t = 0; fills[i].bump = 0
        fills[i].o = i == n ? CGPoint(x: (p.x - P.minX) / P.width, y: (p.y - P.minY) / P.height) : CGPoint(x: (p.x - P.midX) / unit, y: (p.y - P.midY) / unit)
        S.drop(PENTA[sel + 2], 0.7); Haptic.buzz(6)
        for j in 0..<6 { let a = Double(j) / 6 * TAU + Double(i); sparks.add(3, p.x, p.y, vx: cos(a) * 120, vy: sin(a) * 120 - 100, life: 0.55, c: color(sel), size: 0.9) }
        guard i < n, first else { return }
        World.shared.add(0.8)
        if doneT < 0, fills.dropLast().allSatisfy({ $0.c >= 0 }) { wait = 0.7 }
    }

    /// p 아래의 칸(위에 그려진 것부터). slop이면 선 위나 살짝 빗나간 손가락도 가까운 칸으로 받아 준다. 칸이 아니면 종이(마지막 번호).
    private func hit(_ p: CGPoint, slop: Bool) -> Int? {
        let cells = Self.pics[pic], u = CGPoint(x: (p.x - P.midX) / unit, y: (p.y - P.midY) / unit)
        func at(_ q: CGPoint) -> Int? { cells.indices.reversed().first { cells[$0].path.contains(q) } }
        if let i = at(u) { return i }
        if slop { for k in 0..<8 { let a = Double(k) / 8 * TAU; if let i = at(CGPoint(x: u.x + cos(a) * 4, y: u.y + sin(a) * 4)) { return i } } }
        return P.contains(p) ? cells.count : nil
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        switch phase {
        case .began:
            idleT = 0
            if let j = (0..<6).first(where: { hypot(p.x - pot($0).x, p.y - pot($0).y) < max(32, potR * 1.3) }) {
                sel = j; selT = 0; S.pop(); S.glass(PENTA[j + 2], 0.4); Haptic.buzz(5)
            } else if swapT >= 0 { return }
            else if doneT >= 0, P.contains(p) {                          // 살아난 그림을 치면 폴짝
                hop = 0; S.boing(PENTA[Int.random(in: 2...5)], 0.4); Haptic.buzz(5); sparks.hearts(p.x, p.y, n: 2)
            } else if doneT < 0, let i = hit(p, slop: true) { last[id] = i; paint(i, p) }
            else { S.tick(Int.random(in: 0...4)); Haptic.buzz(3); sparks.add(0, p.x, p.y, vy: -120, life: 0.5, c: color(sel), size: 0.7) }
        case .moved:                                                    // 손가락이 옆 칸으로 넘어가면 그 칸도 물든다
            guard doneT < 0, swapT < 0, let l = last[id], let i = hit(p, slop: false), i != l else { return }
            last[id] = i; idleT = 0
            if i < fills.count - 1, fills[i].c != sel { paint(i, p) }
        case .ended: last[id] = nil
        }
    }

    /// 물감 얼룩: 가장자리가 울퉁불퉁한 동그라미
    private static func blob(_ o: CGPoint, _ r: Double, _ seed: Double) -> Path {
        var p = Path()
        for k in 0..<28 {
            let a = Double(k) / 28 * TAU, q = r * (1 + 0.1 * sin(a * 3 + seed) + 0.06 * sin(a * 7 - seed * 2))
            let pt = CGPoint(x: o.x + cos(a) * q, y: o.y + sin(a) * q)
            if k == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
        }
        p.closeSubpath(); return p
    }

    /// 칸을 칠한다: 바닥은 전 색, 그 위로 새 색이 o에서부터 번진다
    private func wash(_ g: GraphicsContext, _ path: Path, _ f: Fill, _ o: CGPoint, tint: Bool = false) {
        let spreading = f.t < Self.dur && f.c >= 0
        g.fill(path, with: .color(color(spreading ? f.prev : f.c, tint: tint)))
        guard spreading else { return }
        let b = path.boundingRect
        let far = max(hypot(o.x - b.minX, o.y - b.minY), hypot(o.x - b.maxX, o.y - b.minY), hypot(o.x - b.minX, o.y - b.maxY), hypot(o.x - b.maxX, o.y - b.maxY))
        let e = 1 - pow(1 - f.t / Self.dur, 3), r = far * 1.25 * e, seed = Double(f.c) + o.x
        var c = g; c.clip(to: path)
        c.fill(Self.blob(o, r + far * 0.1, seed + 1), with: .color(color(f.c, tint: tint).opacity(0.4)))
        c.fill(Self.blob(o, r, seed), with: .color(color(f.c, tint: tint)))
    }

    /// 살아난 그림 전체의 움직임(그림 좌표): 옮김과 (px, py)를 축으로 한 기울임
    private func live(_ T: Double) -> (dx: Double, dy: Double, rot: Double, py: Double) {
        let a = alive
        switch pic {
        case 0: return (sin(T * 1.7) * 3 * a, sin(T * 3.4) * 2 * a, sin(T * 3.4) * 0.06 * a, 0)
        case 1: return (0, -abs(sin(T * 4.5)) * 5 * a, sin(T * 4.5) * 0.03 * a, 34)
        case 2: return (sin(T * 1.5) * 5 * a, sin(T * 3) * 4 * a, sin(T * 1.5) * 0.12 * a, 0)
        case 3: return (sin(T * 1.5) * 3 * a, -abs(sin(T * 11)) * 0.9 * a, sin(T * 3) * 0.015 * a, 28)
        case 4: return (0, 0, sin(T * 2.2) * 0.09 * a, 42)
        default: return (sin(T * 1.1) * 2.5 * a, sin(T * 2.2 + 1) * 1.5 * a, sin(T * 2.2) * 0.08 * a, 30)
        }
    }

    /// 그림을 그린다. g는 이미 그림 좌표(가운데 0, 한 변 100)에 맞춰져 있다.
    static func art(_ g: GraphicsContext, still: GraphicsContext? = nil, _ cells: [Cell], T: Double, alive: Double = 0, spin: Double = 0, body: (GraphicsContext, Int, Cell) -> Void) {
        for (i, cell) in cells.enumerated() {
            var c = cell.still ? still ?? g : g
            if alive > 0.001, cell.motion > 0 {
                let pv = cell.pivot, ph = Double(i)
                c.translateBy(x: pv.x, y: pv.y)
                switch cell.motion {
                case 1: c.rotate(by: .radians(sin(T * 9) * 0.26 * alive))
                case 2: c.scaleBy(x: 1 - alive * 0.32 * (0.5 + 0.5 * sin(T * 11)), y: 1)
                case 3: c.rotate(by: .radians(spin))
                case 4: c.translateBy(x: 0, y: sin(T * 4 + ph) * 3 * alive)
                case 5: let k = 1 + sin(T * 5) * 0.1 * alive; c.scaleBy(x: k, y: k)
                default: c.rotate(by: .radians(sin(T * 3) * 0.5 * alive))
                }
                c.translateBy(x: -pv.x, y: -pv.y)
            }
            body(c, i, cell)
            c.stroke(cell.path, with: .color(.ink), style: StrokeStyle(lineWidth: 2.2, lineCap: .round, lineJoin: .round))
            if let w = cell.white { c.fill(w, with: .color(.white)); c.stroke(w, with: .color(.ink), lineWidth: 1.2) }
            if let k = cell.ink { c.fill(k, with: .color(.ink)) }
            if let l = cell.line { c.stroke(l, with: .color(.ink), style: StrokeStyle(lineWidth: 1.7, lineCap: .round, lineJoin: .round)) }
        }
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0, !fills.isEmpty else { return }
        let T = clock.T, p = P, s = unit, cells = Self.pics[pic], n = cells.count
        Backdrops.plain(ctx, W, H, 0xe6e0f2)
        // 종이(바탕도 옅게 물든다)
        let sheet = Path(roundedRect: p, cornerRadius: 22, style: .continuous)
        ctx.fill(sheet.offsetBy(dx: 0, dy: 6), with: .color(Color(hex: 0x6a5a9a, opacity: 0.22)))
        wash(ctx, sheet, fills[n], CGPoint(x: p.minX + fills[n].o.x * p.width, y: p.minY + fills[n].o.y * p.height), tint: true)
        // 그림
        let empties = (0..<n).filter { fills[$0].c < 0 }
        let call = idleT > 4 && doneT < 0 && swapT < 0 && !empties.isEmpty ? empties[Int((idleT - 4) / 1.1) % empties.count] : -1
        let m = live(T), grow = swapT < 0 ? 1 : swapT < 0.35 ? 1 - Qa.smooth(swapT / 0.35) : Qa.back((swapT - 0.35) / 0.5)
        let k = s * max(0.001, grow) * (1 + Qa.jelly(hop, 0.5, 18) * 0.08 - alive * 0.1)
        var g = ctx; g.clip(to: sheet)
        g.translateBy(x: p.midX, y: p.midY); g.scaleBy(x: k, y: k)
        let ground = g                                                  // 땅·길·바다는 이 자리에 그대로
        g.translateBy(x: m.dx, y: m.dy + m.py); g.rotate(by: .radians(m.rot)); g.translateBy(x: 0, y: -m.py)
        Self.art(g, still: ground, cells, T: T, alive: alive, spin: spin) { c0, i, cell in
            var c = c0
            let f = self.fills[i], j = Qa.jelly(f.bump, 0.45, 20) * 0.07, b = cell.path.boundingRect
            if j != 0 { c.translateBy(x: b.midX, y: b.midY); c.scaleBy(x: 1 + j, y: 1 + j); c.translateBy(x: -b.midX, y: -b.midY) }
            self.wash(c, cell.path, f, f.o)
            if i == call { c.fill(cell.path, with: .color(self.color(self.sel).opacity(0.34 * sin(((self.idleT - 4) / 1.1).truncatingRemainder(dividingBy: 1) * .pi)))) }
        }
        // 물감 쟁반: 고른 물감은 통 튀어 올라 고리를 두른다
        Backdrops.tray(ctx, tray, radius: 26)
        for j in 0..<6 {
            let ctx = rolls.on(ctx, j)
            let on = j == sel, c = pot(j), nudge = on && idleT > 4 ? sin(T * 5) * 0.04 : 0
            let r = potR * (on ? 1.14 : 0.94) * (1 + (on ? Qa.jelly(selT, 0.5, 20) * 0.22 : 0) + nudge)
            let y = c.y - (on ? potR * 0.08 + abs(Qa.jelly(selT, 0.45, 12)) * potR * 0.4 : 0)
            ctx.fill(ellipsePath(c.x, c.y + potR * 0.16, r * 1.02, r * 1.02), with: .color(.black.opacity(0.14)))
            ctx.fill(ellipsePath(c.x, y, r, r), with: .color(Color(hex: Qa.mix(Self.hexes[j], 0x3a2030, 0.3))))
            ctx.fill(ellipsePath(c.x, y - r * 0.05, r * 0.86, r * 0.86), with: .color(color(j)))
            ctx.fill(ellipsePath(c.x - r * 0.3, y - r * 0.4, r * 0.26, r * 0.15, -0.5), with: .color(.white.opacity(0.45)))
            if on { ctx.stroke(ellipsePath(c.x, y, r + 6, r + 6), with: .color(.white), lineWidth: 5); ctx.stroke(ellipsePath(c.x, y, r + 10, r + 10), with: .color(.ink), lineWidth: 3) }
        }
        sparks.draw(ctx)
    }
}

// MARK: 그림 여섯 장(그림 좌표: 가운데 0, −46…46)
extension ColoringPlay {
    private static func E(_ x: Double, _ y: Double, _ rx: Double, _ ry: Double, _ rot: Double = 0) -> Path { ellipsePath(x, y, rx, ry, rot) }
    private static func L(_ segs: [[(Double, Double)]]) -> Path {
        var p = Path()
        for s in segs { for (i, q) in s.enumerated() { if i == 0 { p.move(to: CGPoint(x: q.0, y: q.1)) } else { p.addLine(to: CGPoint(x: q.0, y: q.1)) } } }
        return p
    }
    private static func arc(_ x: Double, _ y: Double, _ w: Double, _ dip: Double) -> Path {      // 웃는 입
        var p = Path(); p.move(to: CGPoint(x: x - w, y: y)); p.addQuadCurve(to: CGPoint(x: x + w, y: y), control: CGPoint(x: x, y: y + dip)); return p
    }
    private static func dots(_ pts: [(Double, Double)], _ r: Double) -> Path {
        var p = Path(); for q in pts { p.addEllipse(in: CGRect(x: q.0 - r, y: q.1 - r, width: r * 2, height: r * 2)) }; return p
    }
    /// 타원을 세로로 자른 토막(x0…x1)
    private static func slice(_ cx: Double, _ cy: Double, _ rx: Double, _ ry: Double, _ x0: Double, _ x1: Double) -> Path {
        let t0 = acos(clamp((x0 - cx) / rx, -1, 1)), t1 = acos(clamp((x1 - cx) / rx, -1, 1))
        let ts = (0...16).map { t0 + (t1 - t0) * Double($0) / 16 }
        return Qa.poly(ts.map { (cx + rx * cos($0), cy - ry * sin($0)) } + ts.reversed().map { (cx + rx * cos($0), cy + ry * sin($0)) })
    }
    private static func face(_ x: Double, _ y: Double, _ k: Double) -> (Path, Path) { (dots([(x - k, y - k * 0.3), (x + k, y - k * 0.3)], k * 0.42), arc(x, y + k * 0.5, k * 0.8, k * 0.8)) }

    static let pics: [[Cell]] = [fish, house, butterfly, car, flower, boat]

    private static var fish: [Cell] {
        [Cell(path: Qa.poly([(-20, 0), (-45, -19), (-41, 0), (-45, 19)]), motion: 1, pivot: CGPoint(x: -22, y: 0)),
         Cell(path: Qa.poly([(-12, -14), (0, -38), (18, -14)])), Cell(path: Qa.poly([(-10, 14), (3, 37), (16, 14)])),
         Cell(path: slice(4, 0, 28, 19, -24, -7)), Cell(path: slice(4, 0, 28, 19, -7, 12)),
         Cell(path: slice(4, 0, 28, 19, 12, 32), white: E(22, -5, 4.4, 4.4), ink: E(23, -5, 2.2, 2.2), line: arc(26, 5, 4, 3)),
         Cell(path: E(39, -21, 7, 7), motion: 4, still: true), Cell(path: E(28, -37, 7, 7), motion: 4, still: true)]
    }
    private static var house: [Cell] {
        [Cell(path: Qa.rr(-46, 29, 92, 17, 6), still: true), Cell(path: Qa.rr(13, -43, 15, 28, 2)),
         Cell(path: Qa.rr(-27, -10, 54, 43, 2)), Cell(path: Qa.poly([(-37, -8), (0, -41), (37, -8)])),
         Cell(path: Qa.rr(6, 6, 16, 27, 8), ink: E(18.5, 22, 1.4, 1.4)),
         Cell(path: Qa.rr(-22, -1, 19, 19, 3), line: L([[(-12.5, -1), (-12.5, 18)], [(-22, 8.5), (-3, 8.5)]])),
         Cell(path: E(0, -21, 7, 7), motion: 5, pivot: CGPoint(x: 0, y: -21))]
    }
    private static var butterfly: [Cell] {
        let f = face(0, -25, 2.8)
        var cells: [Cell] = []
        for s in [-1.0, 1.0] { cells.append(Cell(path: E(s * 18, 17, 15, 14, s * 0.3), motion: 2)) }
        for s in [-1.0, 1.0] { cells.append(Cell(path: E(s * 22, -13, 22, 19.5, s * 0.4), motion: 2)) }
        for s in [-1.0, 1.0] { cells.append(Cell(path: E(s * 25, -13, 7, 7), motion: 2)) }
        cells.append(Cell(path: Qa.rr(-7, -20, 14, 45, 7)))
        var feel = Path()
        for s in [-1.0, 1.0] { feel.move(to: CGPoint(x: s * 3, y: -32)); feel.addQuadCurve(to: CGPoint(x: s * 11, y: -43), control: CGPoint(x: s * 4, y: -41)) }
        feel.addPath(f.1)
        cells.append(Cell(path: E(0, -25, 8, 8), ink: f.0, line: feel))
        return cells
    }
    private static var car: [Cell] {
        // 지붕 틀은 가늘어 따로 칸으로 두지 않고 차 몸통과 한 칸이다
        var shell = Qa.poly([(-30, -6), (-22, -33), (19, -33), (32, -6)])
        shell.addPath(Qa.rr(-43, -6, 86, 25, 10))
        var cells = [Cell(path: Qa.rr(-46, 27, 92, 18, 6), still: true),
                     Cell(path: shell, white: E(37.5, 3, 3, 4), line: L([[(-12, 1), (-6, 1)]])),
                     Cell(path: Qa.poly([(-24, -9), (-18.5, -29), (-2, -29), (-2, -9)])), Cell(path: Qa.poly([(2, -9), (2, -29), (16, -29), (26, -9)]))]
        for x in [-23.0, 23.0] {
            cells.append(Cell(path: E(x, 19, 11, 11), motion: 3, pivot: CGPoint(x: x, y: 19), white: E(x, 19, 4.4, 4.4), line: L([[(x - 4.4, 19), (x + 4.4, 19)], [(x, 14.6), (x, 23.4)]])))
        }
        return cells
    }
    private static var flower: [Cell] {
        let f = face(0, -14, 3.2)
        var cells = [Cell(path: Qa.rr(-7, -6, 14, 51, 7))]
        for s in [-1.0, 1.0] { cells.append(Cell(path: E(s * 22, 25, 15, 8.5, -s * 0.5))) }
        for k in 0..<6 { let a = Double(k) / 6 * TAU - .pi / 2; cells.append(Cell(path: E(cos(a) * 17, -14 + sin(a) * 17, 11.5, 11.5), motion: 6, pivot: CGPoint(x: 0, y: -14))) }
        cells.append(Cell(path: E(0, -14, 10.5, 10.5), ink: f.0, line: f.1))
        return cells
    }
    private static var boat: [Cell] {
        var sea = Path()
        sea.move(to: CGPoint(x: -46, y: 32.5))
        for k in 0..<4 { let x = -46 + Double(k) * 23; sea.addQuadCurve(to: CGPoint(x: x + 23, y: 32.5), control: CGPoint(x: x + 11.5, y: 27.5)) }
        sea.addLine(to: CGPoint(x: 46, y: 46)); sea.addLine(to: CGPoint(x: -46, y: 46)); sea.closeSubpath()
        return [Cell(path: E(-33, -31, 10.5, 10.5), motion: 5, pivot: CGPoint(x: -33, y: -31), still: true),
                Cell(path: Qa.poly([(-4, -30), (-4, -2), (-30, -2)])), Cell(path: Qa.poly([(4, -43), (4, -2), (36, -2)])),
                Cell(path: Qa.poly([(-39, 2), (39, 2), (28, 38), (-28, 38)]), line: L([[(0, -45), (0, 2)]])),
                Cell(path: Qa.poly([(-39, 2), (39, 2), (34.7, 16), (-34.7, 16)])), Cell(path: sea, still: true)]
    }
}

extension Play {
    static let coloring = Play(id: "coloring", name: "색칠 놀이", hint: "색을 골라 그림의 칸을 톡톡 채워요.", make: { Qa.toy(ColoringPlay()) }) { g, t in
        // 종이 위 물고기가 한 칸씩 물들고, 아래 물감 셋 가운데 하나가 통통 뛴다
        let sheet = Qa.rr(10, 10, 80, 66, 9), cells = ColoringPlay.pics[0]
        g.fill(sheet.offsetBy(dx: 0, dy: 3), with: .color(.black.opacity(0.14))); g.fill(sheet, with: .color(.white))
        let step = (t * 1.6).truncatingRemainder(dividingBy: Double(cells.count + 4)), n = Int(step)
        var c = g; c.translateBy(x: 50, y: 44); c.scaleBy(x: 0.66, y: 0.66)
        ColoringPlay.art(c, cells, T: t, alive: n >= cells.count ? 1 : 0) { l, i, cell in
            guard i <= n else { l.fill(cell.path, with: .color(.white)); return }
            let col = Color(hex: ColoringPlay.hexes[(i * 5 + 1) % 6])
            l.fill(cell.path, with: .color(i < n ? col : .white))
            if i == n { var k = l; k.clip(to: cell.path); let b = cell.path.boundingRect; k.fill(ellipsePath(b.midX, b.midY, 40 * (step - Double(n)), 40 * (step - Double(n))), with: .color(col)) }
        }
        for (j, x) in [28.0, 50, 72].enumerated() {
            let y = 89 - (j == n % 3 ? abs(sin(t * 5)) * 4 : 0)
            g.fill(ellipsePath(x, y, 8, 8), with: .color(Color(hex: Qa.mix(ColoringPlay.hexes[j * 2], 0x3a2030, 0.3))))
            g.fill(ellipsePath(x, y - 0.5, 6.6, 6.6), with: .color(Color(hex: ColoringPlay.hexes[j * 2])))
        }
    }
}
