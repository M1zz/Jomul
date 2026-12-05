import SwiftUI

// 큰 그림 한 장에서 세부로 들어간다: 마을 → 음악회·작업실 → 악기·장난감.
// 그림은 전부 코드로 그린 나무 장난감 풍이고, 글자는 쓰지 않는다.

enum Place: String { case concert, workshop }
enum Spot { case concert, workshop, pond, jelly, garden, farm, castle, home }

private func rr(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ r: Double) -> Path {
    Path(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerRadius: r)
}
private func poly(_ pts: [(Double, Double)]) -> Path {
    var p = Path()
    for (i, q) in pts.enumerated() { if i == 0 { p.move(to: CGPoint(x: q.0, y: q.1)) } else { p.addLine(to: CGPoint(x: q.0, y: q.1)) } }
    p.closeSubpath()
    return p
}
private func line(_ a: (Double, Double), _ b: (Double, Double)) -> Path {
    var p = Path(); p.move(to: CGPoint(x: a.0, y: a.1)); p.addLine(to: CGPoint(x: b.0, y: b.1)); return p
}
private let paints: [Color] = [Color(hex: 0xc9644f), Color(hex: 0xdba63f), Color(hex: 0x4fb8a0), Color(hex: 0x6f8fb8), Color(hex: 0x8f7aa6)]

/// 누르면 살짝 움츠러드는 그림 속 물건
private struct SpotStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.93 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.6), value: configuration.isPressed)
    }
}

/// 그림 위에 놓인, 누를 수 있는 물건(100×100 눈금으로 그린다)
private struct Hot: View {
    let label: LocalizedStringKey
    let at: CGPoint
    let size: CGFloat
    let action: () -> Void
    let draw: (GraphicsContext) -> Void

    var body: some View {
        Button(action: action) {
            Canvas { ctx, sz in
                var g = ctx
                g.scaleBy(x: sz.width / 100, y: sz.height / 100)
                g.volume(CGRect(x: 0, y: 0, width: 100, height: 100)) { draw($0) }
            }
            .frame(width: size, height: size)
            .contentShape(Rectangle())
        }
        .buttonStyle(SpotStyle())
        .position(at)
        .accessibilityLabel(label)
    }
}

private func blob(_ g: GraphicsContext, _ x: Double, _ y: Double, _ rx: Double, _ ry: Double, _ c: Color) {
    g.fill(ellipsePath(x, y, rx, ry), with: .color(c))
    g.fill(ellipsePath(x - rx * 0.35, y - ry * 0.45, rx * 0.28, ry * 0.16, -0.5), with: .color(.white.opacity(0.45)))
    for s in [-1.0, 1.0] { g.fill(ellipsePath(x + s * rx * 0.3, y + ry * 0.1, rx * 0.09, ry * 0.12), with: .color(.ink)) }
}

/// 나무 인형 연주자
private func doll(_ g: GraphicsContext, _ x: Double, _ y: Double, _ c: Color) {
    var body = Path()
    body.move(to: CGPoint(x: x - 12, y: y + 32))
    body.addLine(to: CGPoint(x: x - 8, y: y + 6))
    body.addQuadCurve(to: CGPoint(x: x + 8, y: y + 6), control: CGPoint(x: x, y: y - 2))
    body.addLine(to: CGPoint(x: x + 12, y: y + 32))
    body.closeSubpath()
    g.fill(body, with: .color(c))
    g.fill(ellipsePath(x, y - 5, 10, 10), with: .color(Color(hex: 0xf0d9b5)))
    for s in [-1.0, 1.0] {
        g.fill(ellipsePath(x + s * 3.6, y - 6, 1.2, 1.5), with: .color(.ink))
        g.fill(ellipsePath(x + s * 6.2, y - 2.5, 1.8, 1.2), with: .color(Color(hex: 0xd0694f, opacity: 0.45)))
    }
    var smile = Path()
    smile.addArc(center: CGPoint(x: x, y: y - 3.5), radius: 2.6, startAngle: .radians(0.5), endAngle: .radians(.pi - 0.5), clockwise: false)
    g.stroke(smile, with: .color(.ink), style: StrokeStyle(lineWidth: 0.9, lineCap: .round))
}

// MARK: - 마을(루트)

struct VillageScene: View {
    var active: Bool
    var stage: Int          // 세상이 자란 정도(World): 0 목장, 1 집(세 곳), 2 마을, 3 성
    var seen: Set<Int> = [] // 가 본 곳(자리 번호)
    var progress = 0.0      // 다음 단계까지 온 정도
    var onPick: (Spot) -> Void
    @State private var nightOn = false
    @State private var switched = Date.distantPast
    @State private var from: Int            // 넓어지기 전 단계
    @State private var grewAt = Date.distantPast
    // 두 손가락으로 오므리면 더 멀리서 본다. 세상이 넓어질수록 더 멀리 물러날 수 있다.
    @State private var zoom: CGFloat = CGFloat(Double(ProcessInfo.processInfo.environment["JOMUL_ZOOM"] ?? "") ?? 1)
    @GestureState private var pinch: CGFloat = 1
    /// 가장 멀리 본 배율(온 세상 기준). 처음부터 누구나 여기까지 물러날 수 있다.
    private let farWorld: CGFloat = 0.5

    init(active: Bool, stage: Int, seen: Set<Int>, progress: Double, onPick: @escaping (Spot) -> Void) {
        self.active = active; self.stage = stage; self.seen = seen; self.progress = progress; self.onPick = onPick
        _from = State(initialValue: stage)
    }

    /// 자리마다 보이기 시작하는 단계: 음악회·작업실·연못·젤리·텃밭·목장·성
    private static let need = [2, 2, 2, 1, 1, 0, 3, 3, 1]   // 마지막은 마을 밖으로 가는 여행 표지판

    /// 그 단계에서 보이는 곳들이 화면에 꽉 차도록 당겨 보는 눈. 화면 좌표 = 그림 좌표 × k + (x, y)
    private static func camera(_ stage: Int, _ pts: [CGPoint], _ s: CGFloat, _ size: CGSize) -> (k: CGFloat, x: CGFloat, y: CGFloat) {
        let seen = pts.indices.filter { need[$0] <= stage }.map { pts[$0] }
        guard stage < 3, let f = seen.first else { return (1, 0, 0) }
        var x0 = f.x, x1 = f.x, y0 = f.y, y1 = f.y
        for p in seen { x0 = min(x0, p.x); x1 = max(x1, p.x); y0 = min(y0, p.y); y1 = max(y1, p.y) }
        let bw = x1 - x0 + s * 1.3, bh = y1 - y0 + s * 1.5
        let k = clamp(min(size.width / bw, size.height / bh), 1, 2.3)
        let cx = (x0 + x1) / 2, cy = (y0 + y1) / 2 - s * 0.1
        // 그림 밖으로 너무 나가지 않게 가둔다(목장 하나만 볼 때는 가운데에 오도록 조금 더 풀어 준다)
        let slack: CGFloat = stage == 0 ? 0.3 : 0.04
        let x = clamp(size.width / 2 - cx * k, size.width - size.width * k - size.width * slack, size.width * slack)
        let y = clamp(size.height / 2 - cy * k, size.height - size.height * k - size.height * slack, 0)
        return (k, x, y)
    }

    var body: some View {
        GeometryReader { geo in
            let W = geo.size.width, H = geo.size.height, wide = W > H
            let s = wide ? min(clamp(H * 0.36, 100, 240), W * 0.165) : min(clamp(W * 0.4, 110, 250), H * 0.172)
            // 음악회·작업실·연못·젤리·텃밭·목장, 그리고 언덕 위의 성
            let f: [(Double, Double)] = wide
                ? [(0.2, 0.44), (0.1, 0.8), (0.8, 0.44), (0.36, 0.8), (0.64, 0.8), (0.9, 0.8), (0.5, 0.42), (0.68, 0.3), (0.5, 0.86)]
                : [(0.25, 0.52), (0.75, 0.52), (0.26, 0.7), (0.27, 0.88), (0.74, 0.7), (0.73, 0.88), (0.46, 0.31), (0.84, 0.36), (0.5, 0.79)]
            let pts = f.map { CGPoint(x: W * $0.0, y: H * $0.1) }
            let sun = CGPoint(x: W * (wide ? 0.35 : 0.7), y: H * (wide ? 0.17 : 0.16))
            TimelineView(.animation(minimumInterval: 1 / 30, paused: !active)) { tl in
                let t = tl.date.timeIntervalSinceReferenceDate
                let k = clamp(tl.date.timeIntervalSince(switched) / 0.9, 0, 1), night = nightOn ? k : 1 - k
                // 세상이 넓어지는 순간: 눈이 천천히 뒤로 물러나고, 새로 보이는 곳이 퐁 하고 돋아난다
                let z = clamp(tl.date.timeIntervalSince(grewAt) / 2.2, 0, 1), e = z * z * (3 - 2 * z)
                let a = Self.camera(from, pts, s, geo.size), b = Self.camera(stage, pts, s, geo.size)
                // 멀리 보기는 화면 아래쪽 가운데를 붙잡고 물러난다(하늘과 양옆 들판이 더 보인다)
                // 지금 단계의 눈(가까이)에서 시작해, 오므리면 온 세상이 보이는 눈(배율 1)을 지나 더 멀리까지 물러난다
                let k0 = a.k + (b.k - a.k) * e, x0 = a.x + (b.x - a.x) * e, y0 = a.y + (b.y - a.y) * e
                let uz = clamp(zoom * pinch, farWorld / k0 * 0.92, 1.5)
                let ck = k0 * uz
                let f = k0 > 1.001 ? clamp((k0 - ck) / (k0 - 1), 0, 1) : 1                 // 온 세상 눈에 얼마나 가까워졌나
                let wide0 = uz >= 1 || k0 <= 1.001
                let cx = wide0 ? W / 2 + (x0 - W / 2) * uz : (ck >= 1 ? x0 * (1 - f) : W / 2 * (1 - ck))
                let cy = wide0 ? H * 0.8 + (y0 - H * 0.8) * uz : (ck >= 1 ? y0 * (1 - f) : H * 0.8 * (1 - ck))
                let at: (Int) -> CGPoint = { CGPoint(x: pts[$0].x * ck + cx, y: pts[$0].y * ck + cy) }
                let pop: (Int) -> CGFloat = { i in
                    if Self.need[i] <= min(from, stage) { return 1 }
                    if Self.need[i] > stage {
                        // 아직 열리지 않은 곳도, 그곳이 보일 만큼 물러나면 돋아난다(가도 된다)
                        let kn = Self.camera(Self.need[i], pts, s, geo.size).k
                        return clamp((kn * 1.12 - ck) / (kn * 0.12), 0, 1)
                    }
                    let q = clamp((z - 0.5) / 0.4, 0, 1)
                    return CGFloat(q == 0 ? 0 : 1 + sin(q * .pi) * 0.22 * (1 - q) - pow(1 - q, 3))
                }
                ZStack {
                    Canvas { ctx, size in
                        var g = ctx
                        g.translateBy(x: cx, y: cy); g.scaleBy(x: ck, y: ck)
                        Self.land(g, size, t, pts, s, stage)
                    }
                    if pop(6) > 0.01 { Hot(label: "성", at: at(6), size: s * 1.32 * ck * pop(6), action: { onPick(.castle) }) { Self.castle($0, t, night) } }
                    if pop(8) > 0.01 { Hot(label: "우리 집", at: at(8), size: s * 0.62 * ck * pop(8), action: { onPick(.home) }) { Self.home($0, t, night) } }
                    if pop(0) > 0.01 { Hot(label: "음악회", at: at(0), size: s * ck * pop(0), action: { onPick(.concert) }) { Self.pavilion($0, t) } }
                    if pop(1) > 0.01 { Hot(label: "작업실", at: at(1), size: s * ck * pop(1), action: { onPick(.workshop) }) { Self.house($0, t, night) } }
                    if pop(2) > 0.01 { Hot(label: "퐁당 연못", at: at(2), size: s * ck * pop(2), action: { onPick(.pond) }) { Self.pond($0, t) } }
                    if pop(3) > 0.01 { Hot(label: "말랑 젤리", at: at(3), size: s * ck * pop(3), action: { onPick(.jelly) }) { Self.jellies($0, t) } }
                    if pop(4) > 0.01 { Hot(label: "텃밭", at: at(4), size: s * ck * pop(4), action: { onPick(.garden) }) { Self.garden($0, t) } }
                    Hot(label: "냠냠 목장", at: at(5), size: s * ck, action: { onPick(.farm) }) { Self.farm($0, t) }
                    // 아직 안 가 본 곳 위에서 반짝이는 별
                    Canvas { ctx, _ in
                        for i in 0..<9 where i != 7 && pop(i) > 0.9 && !seen.contains(i) {
                            let c = at(i), r = Double(s * ck) * (i == 6 ? 0.62 : 0.5)
                            for j in 0..<3 {
                                let a = t * 1.1 + Double(j) * TAU / 3, tw = 0.5 + 0.5 * sin(t * 4 + Double(j) * 2)
                                var star = Path()
                                for q in 0..<8 {
                                    let b = Double(q) * .pi / 4, rr = (q % 2 == 0 ? 9.0 : 3.4) * (0.6 + tw * 0.5)
                                    let pt = CGPoint(x: Double(c.x) + cos(a) * r + cos(b) * rr, y: Double(c.y) - r * 0.25 + sin(a) * r * 0.55 + sin(b) * rr)
                                    if q == 0 { star.move(to: pt) } else { star.addLine(to: pt) }
                                }
                                star.closeSubpath()
                                ctx.fill(star, with: .color(Color(hex: 0xfff3c4, opacity: 0.55 + 0.45 * tw)))
                                ctx.stroke(star, with: .color(Color(hex: 0xdba63f, opacity: 0.7)), lineWidth: 1)
                            }
                        }
                    }
                    .allowsHitTesting(false)
                    // 근시안: 세상이 좁을수록 가장자리가 뿌옇다. 넓어질 때마다 안개가 걷힌다.
                    // 다음 단계가 가까워질수록 미리 조금씩 옅어진다
                    let fog = [0.9, 0.6, 0.3, 0.0], ahead = stage < 3 ? (fog[stage] - fog[stage + 1]) * 0.6 * progress : 0
                    let fa = (fog[min(from, stage)] + (fog[stage] - ahead - fog[min(from, stage)]) * Double(e)) * (uz < 1 ? Double(1 - f) : 1)   // 물러나면 안개도 걷힌다
                    if fa > 0.01 {
                        RadialGradient(stops: [.init(color: Color(hex: 0xf6f0e2, opacity: 0), location: 0),
                                               .init(color: Color(hex: 0xf6f0e2, opacity: 0), location: 0.42 + 0.1 * (0.9 - fa)),
                                               .init(color: Color(hex: 0xf6f0e2, opacity: fa), location: 1)],
                                       center: .center, startRadius: 0, endRadius: max(W, H) * (0.56 + 0.2 * (0.9 - fa)))
                            .allowsHitTesting(false)
                    }
                    // 밤: 온 마을이 푸르스름하게 가라앉고 별이 뜬다
                    Color(hex: 0x1b2647).opacity(0.5 * night).blendMode(.multiply).allowsHitTesting(false)
                    Canvas { ctx, size in Self.stars(ctx, size, t, night) }.allowsHitTesting(false)
                    Hot(label: "해와 달", at: sun, size: s * 0.62, action: {
                        nightOn.toggle(); switched = Date()
                        S.glass(nightOn ? 659.25 : 880, 0.6); if nightOn { S.glass(987.77, 0.3) }
                    }) { Self.sunMoon($0, t, night) }
                }
            }
        }
        .ignoresSafeArea()
        .simultaneousGesture(MagnificationGesture()
            .updating($pinch) { v, st, _ in st = v }
            .onEnded { v in
                let to = clamp(zoom * v, 0.15, 1.5)
                withAnimation(.spring(response: 0.35, dampingFraction: 0.7)) { zoom = abs(to - 1) < 0.08 ? 1 : to }   // 거의 제자리면 딱 맞춘다
                S.tick(to < 1 ? 2 : 6); Haptic.buzz(4)
            })
        .onChange(of: stage) { new in
            zoom = 1
            guard new > from || grewAt != .distantPast else { from = new; return }
            if grewAt != .distantPast { from = max(from, new - 1) }
            grewAt = Date()
            // 넓어지는 소리: 올라가는 종소리, 새 곳이 돋을 때 퐁
            for (i, n) in [0, 2, 4, 5, 7, 9].enumerated() {
                DispatchQueue.main.asyncAfter(deadline: .now() + Double(i) * 0.16) { S.glass(PENTA[n], 0.5) }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.3) { S.pop(); S.bell(PENTA[7] * 2, 0.4); Haptic.buzz(10) }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.4) { from = new }
        }
    }

    private static func stars(_ ctx: GraphicsContext, _ size: CGSize, _ t: Double, _ night: Double) {
        guard night > 0.01 else { return }
        for i in 0..<34 {
            let fx = (Double(i) * 0.6180339).truncatingRemainder(dividingBy: 1), fy = (Double(i) * 0.3819 + 0.13).truncatingRemainder(dividingBy: 1) * 0.42
            let tw = 0.55 + 0.45 * sin(t * 1.7 + Double(i) * 2.1), r = 1.2 + Double(i % 3) * 0.7
            ctx.fill(ellipsePath(Double(size.width) * fx, Double(size.height) * fy, r, r), with: .color(Color(hex: 0xfff3c4, opacity: night * tw)))
        }
    }

    private static func sunMoon(_ g: GraphicsContext, _ t: Double, _ night: Double) {
        var sun = g
        sun.opacity = 1 - night
        sun.translateBy(x: 50, y: 50 + night * 30)
        sun.fill(ellipsePath(0, 0, 44, 44), with: .color(Color(hex: 0xdba63f, opacity: 0.2)))
        var rays = sun
        rays.rotate(by: .radians(t * 0.25))
        for i in 0..<10 { var r = rays; r.rotate(by: .radians(Double(i) * TAU / 10)); r.fill(rr(-2.5, -40, 5, 10, 2.5), with: .color(.mustard)) }
        sun.fill(ellipsePath(0, 0, 25, 25), with: .color(.mustard))
        for sgn in [-1.0, 1.0] { sun.fill(ellipsePath(sgn * 8, -3, 2.2, 2.8), with: .color(.ink)) }
        var smile = Path()
        smile.addArc(center: CGPoint(x: 0, y: 3), radius: 7, startAngle: .radians(0.4), endAngle: .radians(.pi - 0.4), clockwise: false)
        sun.stroke(smile, with: .color(.ink), style: StrokeStyle(lineWidth: 2, lineCap: .round))
        var moon = g
        moon.opacity = night
        moon.translateBy(x: 50, y: 50 - (1 - night) * 30)
        moon.fill(ellipsePath(0, 0, 40, 40), with: .color(Color(hex: 0xfff3c4, opacity: 0.16)))
        moon.fill(ellipsePath(0, 0, 25, 25), with: .color(Color(hex: 0xfbf3d4)))
        for (x, y, r) in [(-8.0, -7.0, 5.0), (9.0, 4.0, 3.5), (-3.0, 11.0, 2.8)] { moon.fill(ellipsePath(x, y, r, r), with: .color(Color(hex: 0xe6d9ac))) }
    }

    private static func castle(_ g: GraphicsContext, _ t: Double, _ night: Double) {
        let stone = Color(hex: 0xe3d8c4), shade = Color(hex: 0xcbbda3)
        g.fill(ellipsePath(50, 92, 46, 6), with: .color(.black.opacity(0.12)))
        // 가운데 높은 탑
        g.fill(rr(40, 22, 20, 40, 2), with: .color(stone))
        g.fill(poly([(36, 24), (50, 4), (64, 24)]), with: .color(.coral))
        // 몸채와 성가퀴
        g.fill(rr(18, 48, 64, 44, 3), with: .color(stone))
        for i in 0..<6 { g.fill(rr(18 + Double(i) * 11.2, 43, 7, 8, 1.5), with: .color(stone)) }
        g.fill(rr(18, 86, 64, 6, 3), with: .color(shade))
        // 양옆 탑
        for (x, c) in [(6.0, Color.sky), (76.0, Color.mustard)] {
            g.fill(rr(x, 36, 18, 56, 3), with: .color(stone))
            g.fill(rr(x, 86, 18, 6, 3), with: .color(shade))
            g.fill(poly([(x - 3, 38), (x + 9, 16), (x + 21, 38)]), with: .color(.coral))
            let wave = sin(t * 3 + x) * 1.6
            g.stroke(line((x + 9, 17), (x + 9, 6)), with: .color(.walnut), style: StrokeStyle(lineWidth: 1.4, lineCap: .round))
            g.fill(poly([(x + 9, 6), (x + 19, 9 + wave), (x + 9, 12)]), with: .color(c))
        }
        // 창: 밤이면 불이 켜진다
        for (x, y) in [(15.0, 52.0), (85.0, 52.0), (50.0, 36.0), (32.0, 62.0), (68.0, 62.0)] {
            let w = rr(x - 3.5, y - 5, 7, 11, 3.5)
            g.fill(w, with: .color(.walnut.opacity(0.75)))
            g.fill(w, with: .color(Color(hex: 0xffe08a, opacity: night)))
        }
        g.fill(rr(41, 68, 18, 24, 9), with: .color(.walnut))
        g.fill(rr(43.5, 70.5, 13, 21.5, 6.5), with: .color(Color(hex: 0x8a5c36)))
        g.fill(ellipsePath(53, 82, 1.3, 1.3), with: .color(.mustard))
        // 성문 앞에서 폴짝거리는 꼬마
        let hop = abs(sin(t * 2.6)) * 3
        g.fill(poly([(26, 92 - hop), (29, 82 - hop), (33, 82 - hop), (36, 92 - hop)]), with: .color(.sky))
        g.fill(ellipsePath(31, 79 - hop, 4, 4), with: .color(Color(hex: 0xf0d9b5)))
    }

    private static func farm(_ g: GraphicsContext, _ t: Double) {
        g.fill(ellipsePath(50, 90, 44, 6), with: .color(.black.opacity(0.12)))
        g.fill(rr(24, 40, 52, 48, 4), with: .color(.coral))
        g.fill(poly([(16, 42), (50, 14), (84, 42)]), with: .color(.walnut))
        g.fill(rr(38, 58, 24, 30, 3), with: .color(.cream))
        g.stroke(line((38, 58), (62, 88)), with: .color(.coral), lineWidth: 2); g.stroke(line((62, 58), (38, 88)), with: .color(.coral), lineWidth: 2)
        g.fill(ellipsePath(50, 32, 5, 5), with: .color(.cream))
        // 울타리 너머로 빼꼼 내다보는 토끼
        let bob = sin(t * 2.4) * 2
        for sgn in [-1.0, 1.0] { g.fill(ellipsePath(82 + sgn * 4, 54 + bob, 2.6, 8, sgn * 0.15), with: .color(Color(hex: 0xf1eadd))) }
        g.fill(ellipsePath(82, 68 + bob, 9, 8.5), with: .color(Color(hex: 0xf1eadd)))
        for sgn in [-1.0, 1.0] { g.fill(ellipsePath(82 + sgn * 3.4, 67 + bob, 1.1, 1.4), with: .color(.ink)) }
        g.fill(ellipsePath(82, 70.5 + bob, 1.2, 0.9), with: .color(Color(hex: 0xe9b3a6)))
        for x in [6.0, 20.0, 66.0, 80.0, 94.0] { g.fill(rr(x - 2, 70, 4, 20, 2), with: .color(Color(hex: 0xcfa878))) }
        g.fill(rr(2, 75, 22, 3.5, 1.7), with: .color(.beech)); g.fill(rr(62, 75, 36, 3.5, 1.7), with: .color(.beech))
    }

    private static func garden(_ g: GraphicsContext, _ t: Double) {
        g.fill(ellipsePath(50, 84, 44, 10), with: .color(Color(hex: 0x8a6238)))
        g.fill(ellipsePath(50, 81, 44, 9), with: .color(Color(hex: 0xa57c50)))
        for (i, f) in [(24.0, 34.0), (50.0, 46.0), (76.0, 30.0)].enumerated() {
            let lean = sin(t * 1.4 + Double(i) * 1.3) * 3, top = 80 - f.1
            var stem = Path()
            stem.move(to: CGPoint(x: f.0, y: 80)); stem.addQuadCurve(to: CGPoint(x: f.0 + lean, y: top), control: CGPoint(x: f.0 - 3, y: 80 - f.1 / 2))
            g.stroke(stem, with: .color(Color(hex: 0x4fa873)), style: StrokeStyle(lineWidth: 3, lineCap: .round))
            g.fill(ellipsePath(f.0 - 6, 80 - f.1 * 0.4, 6, 2.8, 0.5), with: .color(Color(hex: 0x5fbf7a)))
            for k in 0..<6 {
                let a = Double(k) / 6 * TAU
                g.fill(ellipsePath(f.0 + lean + cos(a) * 6.5, top + sin(a) * 6.5, 5.5, 3.2, a), with: .color(paints[[0, 1, 4][i]]))
            }
            g.fill(ellipsePath(f.0 + lean, top, 3.6, 3.6), with: .color(.walnut))
        }
    }

    private static func land(_ ctx: GraphicsContext, _ size: CGSize, _ t: Double, _ pts: [CGPoint], _ s: Double, _ life: Int) {
        let W = Double(size.width), H = Double(size.height), u = min(W, H)
        ctx.fill(Path(CGRect(x: -W, y: -H, width: W * 3, height: H * 3)), with: .linearGradient(
            Gradient(colors: [Color(hex: 0xd6ecf7), Color(hex: 0xeaf5fa)]), startPoint: .zero, endPoint: CGPoint(x: 0, y: H * 0.55)))
        for (i, c) in [(0.11, 7.0, 1.0), (0.22, 4.0, 0.7)].enumerated() {
            let x = (t * c.1 + Double(i) * W * 0.55).truncatingRemainder(dividingBy: W + 240) - 120, y = H * c.0, k = u * 0.05 * c.2
            for (dx, r) in [(-1.2, 0.8), (0.0, 1.2), (1.3, 0.9)] { ctx.fill(ellipsePath(x + dx * k, y + (1.2 - r) * k * 0.6, r * k * 1.1, r * k * 0.8), with: .color(Color(hex: 0xfbf6ea))) }
        }
        func hill(_ y0: Double, _ c1: (Double, Double), _ mid: (Double, Double), _ c2: (Double, Double), _ y1: Double, _ color: UInt32) {
            var p = Path()
            // 화면 밖으로도 넉넉히 이어 둔다(가까이 당겨 볼 때 가장자리가 비지 않게)
            p.move(to: CGPoint(x: -W, y: H * y0)); p.addLine(to: CGPoint(x: 0, y: H * y0))
            p.addQuadCurve(to: CGPoint(x: W * mid.0, y: H * mid.1), control: CGPoint(x: W * c1.0, y: H * c1.1))
            p.addQuadCurve(to: CGPoint(x: W, y: H * y1), control: CGPoint(x: W * c2.0, y: H * c2.1))
            p.addLine(to: CGPoint(x: W * 2, y: H * y1)); p.addLine(to: CGPoint(x: W * 2, y: H * 2)); p.addLine(to: CGPoint(x: -W, y: H * 2)); p.closeSubpath()
            ctx.fill(p, with: .color(Color(hex: color)))
        }
        // 멀리 물러나야 보이는 것들: 눈 덮인 산, 높은 구름, 열기구
        for (i, q) in [(-0.62, 0.9), (-0.28, 0.62), (1.3, 0.7), (1.66, 1.0), (-0.92, 0.6), (1.95, 0.66)].enumerated() {
            let x = W * q.0, base = H * 0.42, hgt = H * 0.3 * q.1, half = hgt * 0.95
            ctx.fill(poly([(x, base - hgt), (x + half, base), (x - half, base)]), with: .color(Color(hex: i % 2 == 0 ? 0xb9c9c2 : 0xc6d3cc)))
            ctx.fill(poly([(x, base - hgt), (x + half * 0.28, base - hgt * 0.72), (x + half * 0.1, base - hgt * 0.78), (x - half * 0.06, base - hgt * 0.68), (x - half * 0.28, base - hgt * 0.72)]), with: .color(Color(hex: 0xfbf6ea)))
        }
        for (i, q) in [(-0.5, -0.12, 1.5), (0.3, -0.3, 1.9), (1.25, -0.18, 1.6), (0.8, -0.55, 1.3), (-0.2, -0.62, 1.2)].enumerated() {
            let x = W * q.0 + sin(t * 0.05 + Double(i)) * W * 0.06, y = H * q.1, k = u * 0.05 * q.2
            for (dx, r) in [(-1.2, 0.8), (0.0, 1.2), (1.3, 0.9)] { ctx.fill(ellipsePath(x + dx * k, y + (1.2 - r) * k * 0.6, r * k * 1.1, r * k * 0.8), with: .color(Color(hex: 0xfbf6ea))) }
        }
        do {
            let x = W * (0.72 + 0.1 * sin(t * 0.07)), y = H * (-0.36 + 0.02 * sin(t * 0.6)), k = u * 0.09
            ctx.stroke(poly([(x - k * 0.5, y + k * 0.6), (x - k * 0.2, y + k * 1.5), (x + k * 0.2, y + k * 1.5), (x + k * 0.5, y + k * 0.6)]), with: .color(.walnut.opacity(0.6)), lineWidth: 1.5)
            ctx.fill(ellipsePath(x, y, k, k * 1.1), with: .color(.coral))
            for sgn in [-1.0, 1.0] { ctx.fill(ellipsePath(x + sgn * k * 0.5, y, k * 0.28, k * 1.05), with: .color(.mustard)) }
            ctx.fill(ellipsePath(x, y, k * 0.26, k * 1.1), with: .color(.cream))
            ctx.fill(rr(x - k * 0.24, y + k * 1.45, k * 0.48, k * 0.34, 3), with: .color(.beech))
        }
        hill(0.36, (0.25, 0.2), (0.5, 0.3), (0.8, 0.4), 0.33, 0xdff0e4)
        hill(0.54, (0.3, 0.42), (0.55, 0.5), (0.8, 0.58), 0.52, 0xf1f7ec)
        hill(0.8, (0.3, 0.7), (0.5, 0.76), (0.75, 0.8), 0.74, 0xfdfcf6)
        // 장소를 잇는 오솔길
        var road = Path()
        let order = pts.sorted { $0.x < $1.x }
        road.move(to: CGPoint(x: -W, y: order[0].y + s * 0.2))   // 길은 화면 밖 먼 곳에서 와서 먼 곳으로 간다
        road.addQuadCurve(to: CGPoint(x: -20, y: order[0].y + s * 0.5), control: CGPoint(x: -W * 0.5, y: order[0].y + s * 0.9))
        for p in order { road.addQuadCurve(to: CGPoint(x: p.x, y: p.y + s * 0.42), control: CGPoint(x: p.x - s * 0.5, y: p.y + s * 0.62)) }
        road.addQuadCurve(to: CGPoint(x: W + 20, y: order[order.count - 1].y + s * 0.3), control: CGPoint(x: W, y: order[order.count - 1].y + s * 0.6))
        road.addQuadCurve(to: CGPoint(x: W * 2, y: order[order.count - 1].y - s * 0.2), control: CGPoint(x: W * 1.5, y: order[order.count - 1].y - s * 0.4))
        ctx.stroke(road, with: .color(Color(hex: 0xc7d5e2)), style: StrokeStyle(lineWidth: u * 0.07, lineCap: .round, lineJoin: .round))
        ctx.stroke(road, with: .color(.white.opacity(0.75)), style: StrokeStyle(lineWidth: u * 0.006, lineCap: .round, lineJoin: .round, dash: [u * 0.03, u * 0.03]))
        // 길을 오가는 마을 사람들
        for (i, c) in [Color.coral, Color.sky, Color.plum].prefix(life).enumerated() {   // 세상이 넓어질수록 사람이 늘어난다
            let f = 0.5 + 0.44 * sin(t * (0.045 + Double(i) * 0.012) + Double(i) * 2.2)
            guard let p = road.trimmedPath(from: 0, to: f).currentPoint else { continue }
            let k = u * 0.021, bob = abs(sin(t * 6 + Double(i))) * k * 0.3, x = Double(p.x), y = Double(p.y) - bob
            ctx.fill(ellipsePath(x, Double(p.y) + k * 0.2, k * 1.1, k * 0.3), with: .color(.black.opacity(0.12)))
            ctx.fill(poly([(x - k, y), (x - k * 0.55, y - k * 2.2), (x + k * 0.55, y - k * 2.2), (x + k, y)]), with: .color(c))
            ctx.fill(ellipsePath(x, y - k * 2.9, k * 0.85, k * 0.85), with: .color(Color(hex: 0xf0d9b5)))
        }
        // 하늘을 가로지르는 새 두 마리
        for i in 0..<min(life, 2) {
            let bx = (t * 22 + Double(i) * 46).truncatingRemainder(dividingBy: W + 160) - 80, by = H * (0.2 + 0.03 * Double(i)) + sin(t * 1.3 + Double(i)) * 8
            let flap = sin(t * 9 + Double(i) * 1.4) * u * 0.012
            var wing = Path()
            wing.move(to: CGPoint(x: bx - u * 0.018, y: by - flap)); wing.addQuadCurve(to: CGPoint(x: bx, y: by), control: CGPoint(x: bx - u * 0.009, y: by - u * 0.012 - flap))
            wing.addQuadCurve(to: CGPoint(x: bx + u * 0.018, y: by - flap), control: CGPoint(x: bx + u * 0.009, y: by - u * 0.012 - flap))
            ctx.stroke(wing, with: .color(.ink.opacity(0.55)), style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
        }
        // 나무 장난감 나무들
        // 풍차(마을 오른쪽 먼 들판)
        do {
            let x = W * 1.42, y = H * 0.66, k = u * 0.1
            ctx.fill(ellipsePath(x, y, k * 0.7, k * 0.12), with: .color(.black.opacity(0.12)))
            ctx.fill(poly([(x - k * 0.42, y), (x - k * 0.24, y - k * 1.5), (x + k * 0.24, y - k * 1.5), (x + k * 0.42, y)]), with: .color(.cream))
            ctx.fill(poly([(x - k * 0.34, y - k * 1.5), (x, y - k * 1.95), (x + k * 0.34, y - k * 1.5)]), with: .color(.coral))
            ctx.fill(rr(x - k * 0.1, y - k * 0.4, k * 0.2, k * 0.4, 3), with: .color(.walnut))
            var sails = ctx
            sails.translateBy(x: x, y: y - k * 1.45); sails.rotate(by: .radians(t * 0.5))
            for _ in 0..<4 {
                sails.fill(rr(-k * 0.035, -k * 1.05, k * 0.07, k * 1.05, 2), with: .color(.walnut))
                sails.fill(rr(k * 0.035, -k * 1.0, k * 0.26, k * 0.62, 2), with: .color(Color(hex: 0xfbf6ea)))
                sails.rotate(by: .radians(.pi / 2))
            }
            ctx.fill(ellipsePath(x, y - k * 1.45, k * 0.08, k * 0.08), with: .color(.mustard))
        }
        // 이웃 오두막 두 채(왼쪽 먼 들판)
        for (i, q) in [(-0.34, 0.62, 0xdba63f), (-0.6, 0.86, 0x5fa8dc)].enumerated() {
            let x = W * q.0, y = H * q.1, k = u * 0.075
            ctx.fill(rr(x - k * 0.6, y - k * 0.8, k * 1.2, k * 0.8, 3), with: .color(.cream))
            ctx.fill(poly([(x - k * 0.78, y - k * 0.76), (x, y - k * 1.5), (x + k * 0.78, y - k * 0.76)]), with: .color(Color(hex: UInt32(q.2))))
            ctx.fill(rr(x - k * 0.14, y - k * 0.46, k * 0.28, k * 0.46, 3), with: .color(.walnut))
            ctx.fill(rr(x + (i == 0 ? 1 : -1) * k * 0.36 - k * 0.1, y - k * 0.58, k * 0.2, k * 0.2, 2), with: .color(.sky))
        }
        for (i, q) in [(0.06, 0.47), (0.94, 0.45), (0.52, 0.33), (0.08, 0.9), (0.93, 0.62), (0.5, 0.95), (0.9, 0.3), (0.2, 0.28),
                       (-0.14, 0.5), (-0.46, 0.44), (-0.8, 0.56), (-0.2, 0.92), (-0.75, 0.74), (1.16, 0.5), (1.7, 0.56), (1.22, 0.86), (1.62, 0.9), (1.9, 0.7)].enumerated() {
            let x = W * q.0, y = H * q.1, k = u * (0.05 + 0.012 * Double(i % 3))
            if pts.contains(where: { abs($0.x - x) < s * 0.55 && abs($0.y - y) < s * 0.55 }) { continue }
            ctx.fill(rr(x - k * 0.14, y, k * 0.28, k * 0.9, 2), with: .color(.walnut))
            if i % 2 == 0 { ctx.fill(ellipsePath(x, y - k * 0.4, k * 0.8, k * 0.9), with: .color(Color(hex: 0x4fb8a0))) }
            else { ctx.fill(poly([(x, y - k * 1.7), (x + k * 0.8, y + k * 0.2), (x - k * 0.8, y + k * 0.2)]), with: .color(Color(hex: 0x3fa08c))) }
        }
    }

    /// 우리 집: 이 닦고, 옷 입고, 밥 먹고, 자는 곳
    private static func home(_ g: GraphicsContext, _ t: Double, _ night: Double) {
        g.fill(ellipsePath(50, 90, 42, 6), with: .color(.black.opacity(0.12)))
        g.fill(rr(66, 14, 10, 22, 2), with: .color(Color(hex: 0xa84a36)))
        g.fill(rr(16, 44, 68, 46, 4), with: .color(Color(hex: 0xfbe9b8)))
        g.fill(poly([(6, 48), (50, 10), (94, 48)]), with: .color(.sky))
        g.fill(rr(42, 60, 18, 30, 5), with: .color(.walnut)); g.fill(ellipsePath(56, 76, 1.8, 1.8), with: .color(.mustard))
        for x in [22.0, 66.0] { g.fill(rr(x, 54, 14, 14, 3), with: .color(Color(hex: night > 0.5 ? 0xffe08a : 0xbfe3ea))) }
        g.fill(ellipsePath(50, 32, 6, 6), with: .color(.cream))
        // 굴뚝 연기
        for i in 0..<2 { let k = (t * 0.3 + Double(i) * 0.5).truncatingRemainder(dividingBy: 1); g.fill(ellipsePath(71 + sin(k * 5) * 3, 10 - k * 14, 3 + k * 3, 3 + k * 3), with: .color(.white.opacity(0.7 * (1 - k)))) }
    }

    private static func pavilion(_ g: GraphicsContext, _ t: Double) {
        g.fill(ellipsePath(50, 90, 44, 6), with: .color(.black.opacity(0.12)))
        g.fill(rr(8, 80, 84, 8, 4), with: .color(Color(hex: 0xb58a58)))
        g.fill(rr(8, 74, 84, 10, 4), with: .color(.beech))
        g.fill(rr(14, 36, 4, 40, 2), with: .color(.walnut)); g.fill(rr(82, 36, 4, 40, 2), with: .color(.walnut))
        var roof = Path()
        roof.move(to: CGPoint(x: 4, y: 40)); roof.addQuadCurve(to: CGPoint(x: 96, y: 40), control: CGPoint(x: 50, y: -8)); roof.closeSubpath()
        g.fill(roof, with: .color(.coral))
        for i in 0..<9 { g.fill(ellipsePath(10 + Double(i) * 10, 40, 5, 4), with: .color(i % 2 == 0 ? .cream : .mustard)) }
        // 통통 뛰는 음표
        for (i, n) in [(40.0, 62.0, 1.0), (62.0, 58.0, 0.75)].enumerated() {
            let y = n.1 + sin(t * 3 + Double(i) * 1.7) * 2.5, k = n.2
            g.fill(ellipsePath(n.0, y, 5 * k, 4 * k, -0.4), with: .color(.ink))
            g.stroke(line((n.0 + 4.3 * k, y), (n.0 + 4.3 * k, y - 15 * k)), with: .color(.ink), style: StrokeStyle(lineWidth: 2 * k, lineCap: .round))
            g.stroke(line((n.0 + 4.3 * k, y - 15 * k), (n.0 + 10 * k, y - 11 * k)), with: .color(.ink), style: StrokeStyle(lineWidth: 2 * k, lineCap: .round))
        }
    }

    private static func house(_ g: GraphicsContext, _ t: Double, _ night: Double) {
        g.fill(ellipsePath(50, 90, 40, 6), with: .color(.black.opacity(0.12)))
        for i in 0..<2 {   // 굴뚝 연기
            let ph = (t * 0.35 + Double(i) * 0.5).truncatingRemainder(dividingBy: 1)
            g.fill(ellipsePath(72 + sin(ph * 6) * 3, 16 - ph * 16, 3 + ph * 4, 3 + ph * 3), with: .color(Color(hex: 0xfbf6ea, opacity: 0.9 * (1 - ph))))
        }
        g.fill(rr(67, 18, 10, 20, 2), with: .color(Color(hex: 0xa84a36)))
        g.fill(rr(18, 44, 64, 46, 5), with: .color(.maple))
        g.fill(rr(18, 82, 64, 8, 4), with: .color(Color(hex: 0xddc59c)))
        g.fill(poly([(8, 46), (50, 12), (92, 46)]), with: .color(.walnut))
        g.fill(rr(43, 62, 15, 28, 4), with: .color(.coral))
        g.fill(ellipsePath(54, 77, 1.5, 1.5), with: .color(.mustard))
        for wx in [30.0, 70.0] {   // 밤이면 창에 불이 켜진다
            g.fill(ellipsePath(wx, 60, 7.5, 7.5), with: .color(.sky))
            g.fill(ellipsePath(wx, 60, 7.5, 7.5), with: .color(Color(hex: 0xffe08a, opacity: night)))
            g.stroke(ellipsePath(wx, 60, 7.5, 7.5), with: .color(.walnut), lineWidth: 2)
        }
        // 천천히 도는 톱니 간판
        var gear = g
        gear.translateBy(x: 50, y: 33); gear.rotate(by: .radians(t * 0.6))
        for i in 0..<8 { var tooth = gear; tooth.rotate(by: .radians(Double(i) * .pi / 4)); tooth.fill(rr(-1.6, -9, 3.2, 5, 1), with: .color(.mustard)) }
        gear.fill(ellipsePath(0, 0, 6.5, 6.5), with: .color(.mustard)); gear.fill(ellipsePath(0, 0, 2.4, 2.4), with: .color(.walnut))
    }

    private static func pond(_ g: GraphicsContext, _ t: Double) {
        g.fill(ellipsePath(50, 62, 47, 30), with: .color(Color(hex: 0x8aa877)))
        g.fill(ellipsePath(50, 62, 43, 26), with: .color(Color(hex: 0x5fb0dc)))
        let ph = (t * 0.45).truncatingRemainder(dividingBy: 1)
        g.stroke(ellipsePath(58, 60, 4 + ph * 16, 2.4 + ph * 9), with: .color(.white.opacity(0.75 * (1 - ph))), lineWidth: 1.5)
        for (x, y, r) in [(30.0, 56.0, 8.0), (72.0, 72.0, 6.5)] {
            var pad = Path()
            pad.move(to: CGPoint(x: x, y: y))
            pad.addArc(center: CGPoint(x: x, y: y), radius: r, startAngle: .radians(0.3), endAngle: .radians(TAU - 0.3), clockwise: false)
            pad.closeSubpath()
            g.fill(pad.applying(CGAffineTransform(translationX: 0, y: y * 0.4).scaledBy(x: 1, y: 0.6)), with: .color(Color(hex: 0x8fd39a)))
        }
        let fx = 50 + sin(t * 0.8) * 9, fy = 70 + cos(t * 0.8) * 3
        g.fill(ellipsePath(fx, fy, 6, 2.8), with: .color(Color(hex: 0xd98a4a)))
        g.fill(poly([(fx - 5, fy), (fx - 10, fy - 3), (fx - 10, fy + 3)]), with: .color(Color(hex: 0xd98a4a)))
        for (x, h) in [(12.0, 30.0), (17.0, 38.0), (88.0, 32.0)] {   // 부들
            g.stroke(line((x, 62), (x + sin(t + x) * 1.5, 62 - h)), with: .color(Color(hex: 0x6f8a5a)), style: StrokeStyle(lineWidth: 1.6, lineCap: .round))
            g.fill(rr(x + sin(t + x) * 1.5 - 1.8, 62 - h - 2, 3.6, 10, 1.8), with: .color(.walnut))
        }
    }

    private static func jellies(_ g: GraphicsContext, _ t: Double) {
        g.fill(ellipsePath(50, 86, 42, 8), with: .color(Color(hex: 0xb58a58)))
        g.fill(ellipsePath(50, 83, 42, 8), with: .color(.beech))
        let a = sin(t * 2.2) * 0.07, b = sin(t * 2.2 + 2) * 0.07, c = sin(t * 2.2 + 4) * 0.07
        blob(g, 22, 73 - 9 * (1 + c), 10 * (1 - c), 9 * (1 + c), .sky)
        blob(g, 46, 80 - 22 * (1 + a), 24 * (1 - a), 22 * (1 + a), .coral)
        blob(g, 76, 80 - 13 * (1 + b), 14 * (1 - b), 13 * (1 + b), .mustard)
    }
}

// MARK: - 음악회

/// 연주자들이 조용히 합주하고 있다. 악기를 누르면 그 악기를 직접 연주해 볼 수 있다.
struct ConcertScene: View {
    var active: Bool
    var onPick: (Toy) -> Void
    @StateObject private var band = Band()
    @Environment(\.playInset) private var inset

    /// 5음 음계로 도는 느린 합주. 누가 방금 소리를 냈는지 기억해 인형을 폴짝 뛰게 한다.
    final class Band: ObservableObject {
        private var timer: Timer?
        private var step = 0
        var last: [Double] = [0, 0, 0, 0]   // 실로폰·기타·북·종
        private let tune = [0, 2, 4, 2, 5, 4, 2, -1, 0, 2, 4, 5, 7, 5, 4, -1]

        func play(_ on: Bool) {
            timer?.invalidate(); timer = nil
            guard on else { return }
            timer = Timer.scheduledTimer(withTimeInterval: 0.42, repeats: true) { [weak self] _ in self?.beat() }
        }
        private func beat() {
            let now = CACurrentMediaTime(), n = tune[step % tune.count]
            if n >= 0 { S.wood(PENTA[n], 0.22); last[0] = now }
            if step % 4 == 0 { S.pluck([130.81, 196, 220, 196][(step / 4) % 4], 0.3); last[1] = now }
            if step % 4 == 2 { S.drum(190, 0.16); last[2] = now }
            if step % 8 == 7 { S.bell(PENTA[step % 16 == 7 ? 4 : 2] * 2, 0.14); last[3] = now }
            step += 1
        }
        func hop(_ i: Int) -> Double { max(0, 1 - (CACurrentMediaTime() - last[i]) / 0.3) }
    }

    var body: some View {
        GeometryReader { geo in
            let W = geo.size.width, H = geo.size.height, wide = W > H
            // 홈 손잡이가 옆에 붙는 가로 화면에서는 그만큼 안쪽에 선다
            let Wp = W - inset.leading - inset.trailing
            let s = wide ? min(clamp(H * 0.5, 120, 300), Wp * 0.23) : clamp(W * 0.46, 120, 300)
            let f: [(Double, Double)] = wide ? [(0.38, 0.6), (0.14, 0.56), (0.62, 0.6), (0.86, 0.56)] : [(0.28, 0.72), (0.27, 0.42), (0.73, 0.42), (0.72, 0.72)]
            let pts = f.map { CGPoint(x: inset.leading + Wp * $0.0, y: H * $0.1) }
            TimelineView(.animation(minimumInterval: 1 / 30, paused: !active)) { tl in
                players(tl.date.timeIntervalSinceReferenceDate, pts, s)
            }
        }
        .ignoresSafeArea()
        .onAppear { band.play(active) }
        .onChange(of: active) { band.play($0) }
        .onDisappear { band.play(false) }
    }

    private func players(_ t: Double, _ pts: [CGPoint], _ s: CGFloat) -> some View {
        let hops = (0..<4).map { band.hop($0) }
        return ZStack {
            Canvas { ctx, size in Self.stage(ctx, size, pts, Double(s)) }
            Hot(label: "통통 나무", at: pts[0], size: s, action: { onPick(.wood) }, draw: { Self.xylophonist($0, t, hops[0]) })
            Hot(label: "띠링 기타", at: pts[1], size: s, action: { onPick(.guitar) }, draw: { Self.guitarist($0, t, hops[1]) })
            Hot(label: "둥둥 북", at: pts[2], size: s, action: { onPick(.drum) }, draw: { Self.drummer($0, t, hops[2]) })
            Hot(label: "딩동 종", at: pts[3], size: s, action: { onPick(.bells) }, draw: { Self.ringer($0, t, hops[3]) })
        }
    }

    private static func ringer(_ g: GraphicsContext, _ t: Double, _ hop: Double) {
        doll(g, 50, 30 - hop * 5 + sin(t * 2 + 3) * 0.8, Color(hex: 0xa08bb8))
        g.fill(rr(16, 58, 68, 4, 2), with: .color(.walnut))
        g.fill(rr(18, 58, 3, 32, 1.5), with: .color(.walnut)); g.fill(rr(79, 58, 3, 32, 1.5), with: .color(.walnut))
        for i in 0..<3 {
            let x = 31 + Double(i) * 19, w = 15 - Double(i) * 2.5, sw = sin(t * 9 + Double(i)) * hop * 0.35
            var b = g
            b.translateBy(x: x, y: 62); b.rotate(by: .radians(sw))
            b.fill(poly([(-w * 0.3, 4), (w * 0.3, 4), (w * 0.55, 4 + w), (-w * 0.55, 4 + w)]), with: .color(paints[[0, 1, 3][i]]))
            b.fill(ellipsePath(0, 4, w * 0.3, w * 0.3), with: .color(paints[[0, 1, 3][i]]))
            b.fill(ellipsePath(0, 5 + w, 1.8, 1.8), with: .color(Color(hex: 0xc8962d)))
        }
    }

    private static func stage(_ ctx: GraphicsContext, _ size: CGSize, _ pts: [CGPoint], _ s: Double) {
        let W = Double(size.width), H = Double(size.height), u = min(W, H), floorY = H * 0.7
        ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Color(hex: 0xefe2c8)))
        var x = 0.0
        while x < W { ctx.fill(Path(CGRect(x: x, y: 0, width: u * 0.03, height: floorY)), with: .color(Color(hex: 0xe6d6b8))); x += u * 0.09 }
        ctx.fill(Path(CGRect(x: 0, y: floorY, width: W, height: H - floorY)), with: .color(.beech))
        var y = floorY
        var gap = 10.0
        while y < H { ctx.stroke(line((0, y), (W, y)), with: .color(Color(hex: 0xb58a58, opacity: 0.6)), lineWidth: 1.5); y += gap; gap *= 1.5 }
        for p in pts { ctx.fill(ellipsePath(p.x, p.y + s * 0.36, s * 0.46, s * 0.11), with: .color(Color(hex: 0xfbf3df, opacity: 0.55))) }
        // 양옆 막
        for side in [0.0, 1.0] {
            func fx(_ v: Double) -> Double { side == 0 ? W * v : W * (1 - v) }
            var c = Path()
            c.move(to: CGPoint(x: fx(0), y: 0)); c.addLine(to: CGPoint(x: fx(0.2), y: 0))
            c.addQuadCurve(to: CGPoint(x: fx(0.08), y: H * 0.8), control: CGPoint(x: fx(0.05), y: H * 0.4))
            c.addLine(to: CGPoint(x: fx(0), y: H * 0.8)); c.closeSubpath()
            ctx.fill(c, with: .color(.coral))
            var fold = Path()
            fold.move(to: CGPoint(x: fx(0.1), y: 0)); fold.addQuadCurve(to: CGPoint(x: fx(0.035), y: H * 0.8), control: CGPoint(x: fx(0.02), y: H * 0.4))
            ctx.stroke(fold, with: .color(Color(hex: 0xa84a36, opacity: 0.6)), lineWidth: 3)
        }
        ctx.fill(Path(CGRect(x: 0, y: 0, width: W, height: H * 0.07)), with: .color(Color(hex: 0xb8553f)))
        let n = Int(W / (u * 0.09)) + 1
        for i in 0..<n { ctx.fill(ellipsePath((Double(i) + 0.5) * W / Double(n), H * 0.07, W / Double(n) / 2, u * 0.03), with: .color(Color(hex: 0xb8553f))) }
        // 깃발 줄
        let m = max(6, Int(W / (u * 0.13)))
        for i in 0..<m {
            let fx = W * (Double(i) + 0.5) / Double(m), q = Double(i) / Double(m - 1) - 0.5, fy = H * 0.15 + (0.25 - q * q) * u * 0.16
            ctx.fill(poly([(fx - u * 0.03, fy), (fx + u * 0.03, fy), (fx, fy + u * 0.06)]), with: .color(paints[i % paints.count]))
        }
    }

    private static func xylophonist(_ g: GraphicsContext, _ t: Double, _ hop: Double) {
        doll(g, 50, 28 - hop * 5 + sin(t * 2) * 0.8, Color(hex: 0x8fae7e))
        g.fill(poly([(12, 74), (88, 70), (88, 76), (12, 80)]), with: .color(.walnut))
        for i in 0..<5 {
            let x = 17 + Double(i) * 14, h = 30 - Double(i) * 3.5
            g.fill(rr(x, 73 - h, 10, h, 3), with: .color(paints[i]))
        }
        for sgn in [-1.0, 1.0] {
            let ex = 50 + sgn * 18, ey = 52 + hop * 6 * (sgn > 0 ? 1 : 0.3)
            g.stroke(line((50 + sgn * 9, 44 - hop * 5), (ex, ey)), with: .color(.walnut), style: StrokeStyle(lineWidth: 1.6, lineCap: .round))
            g.fill(ellipsePath(ex, ey, 2.6, 2.6), with: .color(.cream))
        }
    }

    private static func guitarist(_ g: GraphicsContext, _ t: Double, _ hop: Double) {
        doll(g, 46, 34 - hop * 5 + sin(t * 2 + 1) * 0.8, Color(hex: 0x5fa8dc))
        g.stroke(line((58, 68), (90, 44)), with: .color(.walnut), style: StrokeStyle(lineWidth: 5.5, lineCap: .round))
        g.fill(ellipsePath(44, 76, 17, 13.5), with: .color(.beech)); g.fill(ellipsePath(58, 67, 11, 9.5), with: .color(.beech))
        g.fill(ellipsePath(49, 73, 4.6, 4.6), with: .color(.walnut))
        for k in [-1.2, 0.0, 1.2] {
            let w = sin(t * 40) * hop * 0.9
            g.stroke(line((36, 80 + k), (90 + k * 0.4, 44 + k + w)), with: .color(Color(hex: 0xfbf6ea)), lineWidth: 0.6)
        }
        g.fill(rr(86, 39, 9, 9, 2.5), with: .color(.walnut))
    }

    private static func drummer(_ g: GraphicsContext, _ t: Double, _ hop: Double) {
        doll(g, 50, 30 - hop * 5 + sin(t * 2 + 2) * 0.8, Color(hex: 0xdba63f))
        g.fill(rr(27, 64, 46, 26, 6), with: .color(.coral))
        var zig = Path()
        zig.move(to: CGPoint(x: 29, y: 70))
        for i in 1...8 { zig.addLine(to: CGPoint(x: 29 + Double(i) * 5.3, y: i % 2 == 0 ? 70 : 84)) }
        g.stroke(zig, with: .color(.cream), style: StrokeStyle(lineWidth: 1.3, lineJoin: .round))
        g.fill(ellipsePath(50, 64, 23, 6.5), with: .color(Color(hex: 0xfbf6ea)))
        g.stroke(ellipsePath(50, 64, 23, 6.5), with: .color(.walnut), lineWidth: 1.5)
        for sgn in [-1.0, 1.0] {
            let dip = hop * 7 * (sgn > 0 ? 1 : 0.4)
            g.stroke(line((50 + sgn * 9, 46 - hop * 5), (50 + sgn * 6, 56 + dip)), with: .color(.walnut), style: StrokeStyle(lineWidth: 1.8, lineCap: .round))
        }
    }
}

// MARK: - 작업실

/// 선반마다 세상을 알아보는 장난감이 하나씩 놓여 있다.
struct WorkshopScene: View {
    var onPick: (Toy) -> Void
    @Environment(\.playInset) private var inset

    var body: some View {
        GeometryReader { geo in
            let W = geo.size.width, H = geo.size.height, wide = W > H
            let Wp = W - inset.leading - inset.trailing, ox = Double(inset.leading)
            let s = wide ? clamp(H * 0.27, 90, 200) : clamp(W * 0.3, 96, 200)
            let items: [(Toy, Double, Double)] = wide
                ? [(.scale, 0.2, 0.3), (.gears, 0.5, 0.3), (.tilt, 0.8, 0.3), (.ramp, 0.2, 0.68), (.float, 0.5, 0.68), (.click, 0.8, 0.68)]
                : [(.scale, 0.28, 0.21), (.gears, 0.72, 0.21), (.ramp, 0.28, 0.45), (.float, 0.72, 0.45), (.tilt, 0.28, 0.69), (.click, 0.72, 0.69)]
            ZStack {
                Canvas { ctx, size in
                    let w = Double(size.width), h = Double(size.height), u = min(w, h)
                    ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(.linen))
                    // 구멍 뚫린 연장 판
                    var y = h * 0.06
                    while y < h * 0.86 {
                        var x = u * 0.04
                        while x < w { ctx.fill(ellipsePath(x, y, 1.6, 1.6), with: .color(Color(hex: 0x6e4a2e, opacity: 0.16))); x += u * 0.075 }
                        y += u * 0.075
                    }
                    ctx.fill(Path(CGRect(x: 0, y: h * 0.88, width: w, height: h * 0.12)), with: .color(.beech))
                    ctx.fill(Path(CGRect(x: 0, y: h * 0.88, width: w, height: 5)), with: .color(Color(hex: 0xead6ae)))
                    for it in items {
                        let cx = ox + Double(Wp) * it.1, top = h * it.2 + Double(s) * 0.46, half = Double(s) * 0.66
                        for sgn in [-1.0, 1.0] {
                            ctx.fill(poly([(cx + sgn * half * 0.7, top + 8), (cx + sgn * half * 0.7, top + 30), (cx + sgn * half * 0.45, top + 8)]), with: .color(.walnut))
                        }
                        ctx.fill(rr(cx - half, top + 5, half * 2, 8, 4), with: .color(Color(hex: 0xb58a58)))
                        ctx.fill(rr(cx - half, top, half * 2, 9, 4), with: .color(.beech))
                    }
                }
                ForEach(items, id: \.0) { it in
                    Button { onPick(it.0) } label: { ToyIcon(toy: it.0).frame(width: s, height: s).contentShape(Rectangle()) }
                        .buttonStyle(SpotStyle())
                        .position(x: inset.leading + Wp * it.1, y: H * it.2)
                        .accessibilityLabel(it.0.title)
                }
            }
        }
        .ignoresSafeArea()
    }
}

// MARK: - 이웃 마을(옆으로 쓸어 넘기면 나오는 마을들)

/// 우리 마을과 같은 결로 그린 이웃 마을. 마을마다 땅 빛깔과 풍경이 다르고, 길을 따라 놀이터(무대)들이 놓여 있다.
struct OutVillageScene: View {
    let index: Int
    var active: Bool
    var onPick: (Int) -> Void
    @ObservedObject private var trips = Trips.shared

    /// 마을 풍경에 흩어 놓을 만한 것들
    private static let scenic: Set<K> = [.tree, .pine, .palm, .cactus, .coral, .rock, .mushroom, .flower, .pumpkin, .shell, .starfish, .snowman, .flag, .lantern, .icecream, .donut, .egg, .hive]
    private static func tone(_ a: UInt32, _ b: UInt32, _ t: Double) -> Color {
        func ch(_ sh: UInt32) -> Double { (Double((a >> sh) & 0xff) * (1 - t) + Double((b >> sh) & 0xff) * t) / 255 }
        return Color(.sRGB, red: ch(16), green: ch(8), blue: ch(0), opacity: 1)
    }
    private static func rf(_ seed: Int, _ i: Int, _ salt: Double) -> Double { let v = sin(Double(seed * 53 + i) * 12.9898 + salt * 78.233) * 43758.5453; return v - floor(v) }

    var body: some View {
        GeometryReader { geo in
            let W = geo.size.width, H = geo.size.height, wide = W > H
            let vil = Stages.villages[clamp(index, 0, Stages.villages.count - 1)], ids = Array(vil.homes), n = ids.count
            let rows = wide ? 2 : (n + 1) / 2, cols = wide ? (n + 1) / 2 : 2
            let s = wide ? min(H * 0.32, W * 0.8 / CGFloat(cols)) : min(W * 0.38, H * 0.6 / CGFloat(rows))
            let pts: [CGPoint] = (0..<n).map { i in
                if wide {
                    let c = i / 2, r = i % 2, last = i == n - 1 && n % 2 == 1
                    return CGPoint(x: W * (0.12 + 0.76 * (CGFloat(c) + 0.5) / CGFloat(cols)) + (r == 1 ? W * 0.03 : 0), y: H * (last ? 0.66 : r == 0 ? 0.5 : 0.82))
                }
                let r = i / 2, c = i % 2, last = i == n - 1 && n % 2 == 1
                let y = 0.4 + 0.47 * (rows > 1 ? CGFloat(r) / CGFloat(rows - 1) : 0.5)
                return CGPoint(x: W * (last ? 0.5 : c == 0 ? 0.27 : 0.73), y: H * (y + (c == 1 ? 0.035 : 0)))
            }
            TimelineView(.animation(minimumInterval: 1 / 30, paused: !active)) { tl in
                let t = tl.date.timeIntervalSinceReferenceDate
                ZStack {
                    Canvas { ctx, size in Self.land(ctx, size, t, pts, Double(s), ids, index) }
                    ForEach(ids.indices, id: \.self) { i in
                        Hot(label: LocalizedStringKey(Stages.all[ids[i]].name), at: pts[i], size: s, action: { onPick(ids[i]) }) { Self.nook($0, Stages.all[ids[i]], t, ids[i]) }
                    }
                    // 아직 안 가 본 곳 위에서 반짝이는 별
                    Canvas { ctx, _ in
                        for i in ids.indices where !trips.visited.contains(ids[i]) {
                            let c = pts[i], r = Double(s) * 0.5
                            for j in 0..<3 {
                                let a = t * 1.1 + Double(j) * TAU / 3 + Double(i), tw = 0.5 + 0.5 * sin(t * 4 + Double(j) * 2)
                                var g = ctx; g.translateBy(x: Double(c.x) + cos(a) * r, y: Double(c.y) - r * 0.25 + sin(a) * r * 0.55)
                                Pen(g: g, k: 6 + tw * 5).star(0, 0, 1, Color(hex: 0xfff3c4, opacity: 0.6 + 0.4 * tw), t)
                            }
                        }
                    }
                    .allowsHitTesting(false)
                }
            }
        }
        .ignoresSafeArea()
        .accessibilityElement(children: .contain)
        .accessibilityLabel(LocalizedStringKey(Stages.villages[clamp(index, 0, Stages.villages.count - 1)].name))
    }

    /// 놀이터 한 곳: 작은 땅 위에 그곳의 주인공들이 서 있다(우리 마을의 연못·텃밭처럼)
    private static func nook(_ g: GraphicsContext, _ st: Stage, _ t: Double, _ id: Int) {
        let ph = Double(id) * 1.3
        if st.night || st.mode == 2 {   // 밤인 곳은 밤하늘 한 조각을 이고 있다
            g.fill(ellipsePath(50, 46, 45, 43), with: .color(Color(hex: st.sky.0, opacity: 0.92)))
            for i in 0..<7 { g.fill(ellipsePath(14 + rf(id, i, 1) * 72, 10 + rf(id, i, 2) * 40, 1, 1), with: .color(.white.opacity(0.5 + 0.5 * sin(t * 2 + Double(i))))) }
        } else if st.mode == 1 {
            g.fill(ellipsePath(50, 46, 45, 43), with: .color(Color(hex: st.sky.1, opacity: 0.85)))
        }
        g.fill(ellipsePath(50, 86, 46, 11), with: .color(tone(st.ground.1, 0x2f3b55, 0.25)))
        g.fill(ellipsePath(50, 83, 46, 10.5), with: .color(Color(hex: st.ground.0)))
        let land = st.props.filter { !$0.kind.floats }.sorted { $0.size > $1.size }
        var seen: [K] = [], pick: [K] = []
        for p in land where !seen.contains(p.kind) { seen.append(p.kind); pick.append(p.kind) }
        for p in land where pick.count < 3 { pick.append(p.kind) }
        let tallish: Set<K> = [.lighthouse, .rocket, .windmill, .clock, .palm, .pine, .tree, .cactus, .slide, .swing, .volcano]
        let slots: [(Double, Double, Double)] = [(40, 82, 25), (76, 88, 14), (15, 89, 11)]
        for (i, kd) in pick.prefix(3).enumerated().reversed() {
            var c = g
            let sl = slots[i], hop = i == 1 ? abs(sin(t * 2.4 + ph)) * 3 : 0
            c.translateBy(x: sl.0, y: sl.1 - hop)
            Things.draw(c, kd, k: sl.2 * (i == 0 && tallish.contains(kd) ? 0.8 : 1), a: 0, on: st.night, t: t + ph)
        }
        if let f = st.props.first(where: { $0.kind.floats }) {
            var c = g
            c.translateBy(x: 76, y: 34 + sin(t * 1.3 + ph) * 2.5)
            Things.draw(c, f.kind, k: 11, a: 0, on: st.night, t: t + ph)
        }
    }

    private static func land(_ ctx: GraphicsContext, _ size: CGSize, _ t: Double, _ pts: [CGPoint], _ s: Double, _ ids: [Int], _ index: Int) {
        let W = Double(size.width), H = Double(size.height), u = min(W, H)
        let st = Stages.all[ids[0]], dark = st.night || st.mode == 2
        ctx.fill(Path(CGRect(x: -W, y: -H, width: W * 3, height: H * 3)), with: .linearGradient(
            Gradient(colors: [Color(hex: st.sky.0), Color(hex: st.sky.1)]), startPoint: .zero, endPoint: CGPoint(x: 0, y: H * (st.mode == 1 ? 1 : 0.55))))
        if dark {
            for i in 0..<40 {
                let tw = 0.55 + 0.45 * sin(t * 1.7 + Double(i) * 2.1)
                ctx.fill(ellipsePath(W * rf(index, i, 1), H * 0.42 * rf(index, i, 2), 1.2 + Double(i % 3) * 0.7, 1.2 + Double(i % 3) * 0.7), with: .color(Color(hex: 0xfff3c4, opacity: tw)))
            }
        }
        if st.mode == 1 {   // 바닷속: 비쳐 드는 빛줄기와 올라가는 거품
            for i in 0..<5 {
                let x = W * (0.1 + 0.2 * Double(i)) + sin(t * 0.4 + Double(i)) * 20
                ctx.fill(poly([(x, -20), (x + 60, -20), (x - 80, H * 0.6), (x - 200, H * 0.6)]), with: .color(.white.opacity(0.07)))
            }
            for i in 0..<16 {
                let f = (t * (0.03 + rf(index, i, 3) * 0.04) + rf(index, i, 4)).truncatingRemainder(dividingBy: 1)
                ctx.stroke(ellipsePath(W * rf(index, i, 5) + sin(t + Double(i)) * 8, H * (1 - f), 4, 4), with: .color(.white.opacity(0.5)), lineWidth: 1.2)
            }
        } else if st.mode == 0 {
            // 먼 산과 구름
            for (i, q) in [(0.12, 0.7), (0.5, 1.0), (0.9, 0.8)].enumerated() {
                let x = W * q.0, base = H * 0.4, hgt = H * 0.2 * q.1, half = hgt * 1.1
                ctx.fill(poly([(x, base - hgt), (x + half, base), (x - half, base)]), with: .color(tone(st.ground.1, st.sky.1, i % 2 == 0 ? 0.55 : 0.65)))
            }
            if !st.night {
                for (i, c) in [(0.1, 7.0, 1.0), (0.2, 4.0, 0.7)].enumerated() {
                    let x = (t * c.1 + Double(i) * W * 0.55).truncatingRemainder(dividingBy: W + 240) - 120, y = H * c.0, k = u * 0.05 * c.2
                    for (dx, r) in [(-1.2, 0.8), (0.0, 1.2), (1.3, 0.9)] { ctx.fill(ellipsePath(x + dx * k, y + (1.2 - r) * k * 0.6, r * k * 1.1, r * k * 0.8), with: .color(Color(hex: 0xfbf6ea))) }
                }
            }
        }
        func hill(_ y0: Double, _ c1: (Double, Double), _ mid: (Double, Double), _ c2: (Double, Double), _ y1: Double, _ color: Color) {
            var p = Path()
            p.move(to: CGPoint(x: -W, y: H * y0)); p.addLine(to: CGPoint(x: 0, y: H * y0))
            p.addQuadCurve(to: CGPoint(x: W * mid.0, y: H * mid.1), control: CGPoint(x: W * c1.0, y: H * c1.1))
            p.addQuadCurve(to: CGPoint(x: W, y: H * y1), control: CGPoint(x: W * c2.0, y: H * c2.1))
            p.addLine(to: CGPoint(x: W * 2, y: H * y1)); p.addLine(to: CGPoint(x: W * 2, y: H * 2)); p.addLine(to: CGPoint(x: -W, y: H * 2)); p.closeSubpath()
            ctx.fill(p, with: .color(color))
        }
        // 마을마다 언덕 모양이 조금씩 다르다
        let j = rf(index, 0, 7) * 0.06 - 0.03
        hill(0.34 + j, (0.25, 0.2 - j), (0.5, 0.3), (0.8, 0.4 + j), 0.33 - j, tone(st.ground.0, st.sky.1, 0.5))
        hill(0.52 - j, (0.3, 0.42 + j), (0.55, 0.5), (0.8, 0.58 - j), 0.5 + j, tone(st.ground.0, st.sky.1, 0.25))
        hill(0.78 + j, (0.3, 0.68), (0.5, 0.74 - j), (0.75, 0.8), 0.72 - j, Color(hex: st.ground.0))
        // 놀이터를 잇는 길: 위에서 내려와 갈지자로 지나 아래로 나간다
        var road = Path()
        let order = pts.sorted { $0.y < $1.y }
        road.move(to: CGPoint(x: W * 0.5, y: H * 0.3))
        for p in order { road.addQuadCurve(to: CGPoint(x: p.x, y: p.y + s * 0.42), control: CGPoint(x: W * 0.5, y: p.y - s * 0.1)) }
        road.addQuadCurve(to: CGPoint(x: W * 0.5, y: H * 1.1), control: CGPoint(x: W * 0.5, y: H * 0.98))
        let bright = st.mode == 0 && !st.night
        ctx.stroke(road, with: .color(bright ? Color(hex: 0xc7d5e2) : .white.opacity(0.28)), style: StrokeStyle(lineWidth: u * 0.065, lineCap: .round, lineJoin: .round))
        ctx.stroke(road, with: .color(.white.opacity(0.75)), style: StrokeStyle(lineWidth: u * 0.006, lineCap: .round, lineJoin: .round, dash: [u * 0.03, u * 0.03]))
        // 길을 오가는 마을 사람들(뭍에서만)
        if st.mode == 0 {
            for (i, c) in [Color.coral, Color.sky, Color.plum].enumerated() {
                let f = 0.5 + 0.42 * sin(t * (0.04 + Double(i) * 0.012) + Double(i) * 2.2 + Double(index))
                guard let p = road.trimmedPath(from: 0, to: f).currentPoint else { continue }
                let k = u * 0.021, bob = abs(sin(t * 6 + Double(i))) * k * 0.3, x = Double(p.x), y = Double(p.y) - bob
                ctx.fill(ellipsePath(x, Double(p.y) + k * 0.2, k * 1.1, k * 0.3), with: .color(.black.opacity(0.12)))
                ctx.fill(poly([(x - k, y), (x - k * 0.55, y - k * 2.2), (x + k * 0.55, y - k * 2.2), (x + k, y)]), with: .color(c))
                ctx.fill(ellipsePath(x, y - k * 2.9, k * 0.85, k * 0.85), with: .color(Color(hex: 0xf0d9b5)))
            }
        }
        // 그 마을다운 것들을 여기저기에(나무, 선인장, 산호, 버섯…)
        var kinds: [K] = []
        for id in ids { for p in Stages.all[id].props where scenic.contains(p.kind) && !kinds.contains(p.kind) { kinds.append(p.kind) } }
        if kinds.isEmpty { kinds = [.rock] }
        var spots: [(Double, Double, K, Double)] = []
        for i in 0..<22 {
            let x = W * (rf(index, i, 11) * 1.1 - 0.05), y = H * (0.36 + rf(index, i, 12) * 0.62)
            if pts.contains(where: { abs(Double($0.x) - x) < s * 0.62 && abs(Double($0.y) - y) < s * 0.62 }) { continue }
            spots.append((x, y, kinds[i % kinds.count], u * (0.03 + 0.016 * rf(index, i, 13)) * (0.7 + 0.5 * y / H)))
        }
        for sp in spots.sorted(by: { $0.1 < $1.1 }) {
            ctx.fill(ellipsePath(sp.0, sp.1, sp.3 * 0.8, sp.3 * 0.16), with: .color(.black.opacity(0.1)))
            var g = ctx; g.translateBy(x: sp.0, y: sp.1)
            Things.draw(g, sp.2, k: sp.3, a: 0, on: st.night, t: t + sp.0)
        }
        // 하늘(물속)을 지나다니는 것들
        var fliers: [K] = []
        for id in ids { for p in Stages.all[id].props where [.bird, .fish, .butterfly, .ghost, .ufo, .jellyfish, .balloon, .plane, .comet].contains(p.kind) && !fliers.contains(p.kind) { fliers.append(p.kind) } }
        for (i, kd) in fliers.prefix(3).enumerated() {
            let x = (t * (14 + Double(i) * 7) + Double(i) * W * 0.4 + Double(index) * 50).truncatingRemainder(dividingBy: W + 160) - 80
            var g = ctx; g.translateBy(x: x, y: H * (0.2 + 0.05 * Double(i)) + sin(t * 1.3 + Double(i)) * 8); g.scaleBy(x: -1, y: 1)
            Things.draw(g, kd, k: u * 0.032, a: 0, on: st.night, t: t + Double(i))
        }
        if dark { ctx.fill(Path(CGRect(x: -W, y: H * 0.3, width: W * 3, height: H * 2)), with: .color(Color(hex: 0x1b2647, opacity: st.mode == 2 ? 0 : 0.2))) }
    }
}
