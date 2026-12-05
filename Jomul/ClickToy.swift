import SwiftUI

/// 3. 딸깍 판 — 스위치, 꾹 단추, 다이얼, 종, 구슬.
struct ClickToy: View {
    var body: some View {
        GeometryReader { geo in
            let u = min(geo.size.width, geo.size.height)
            let pad = clamp(u * 0.03, 10, 20), gap = clamp(u * 0.025, 8, 14)
            let w = geo.size.width - pad * 2, h = geo.size.height - pad * 2
            let wide = geo.size.width / max(geo.size.height, 1) >= 1.1
            let r = Self.rects(wide: wide, w: w, h: h, gap: gap, pad: pad)
            ZStack(alignment: .topLeading) {
                Plate { SwitchBank() }.place(r[0])
                Plate { Dome() }.place(r[1])
                Plate { Dial() }.place(r[2])
                Plate { Bell() }.place(r[3])
                Plate { BeadSlide() }.place(r[4])
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("딸깍 판")
    }

    /// 스위치·단추·다이얼·종·구슬 순서의 자리. 넓으면 3×2, 좁으면 2×3.
    private static func rects(wide: Bool, w: CGFloat, h: CGFloat, gap: CGFloat, pad: CGFloat) -> [CGRect] {
        func rect(_ x: CGFloat, _ y: CGFloat, _ cw: CGFloat, _ ch: CGFloat) -> CGRect { CGRect(x: pad + x, y: pad + y, width: cw, height: ch) }
        if wide {
            let cw = (w - gap * 2) / 3, ch = (h - gap) / 2
            return [rect(0, 0, cw * 2 + gap, ch), rect(0, ch + gap, cw, ch), rect(cw + gap, ch + gap, cw, ch),
                    rect((cw + gap) * 2, 0, cw, ch), rect((cw + gap) * 2, ch + gap, cw, ch)]
        }
        let cw = (w - gap) / 2, unit = (h - gap * 2) / 3.15
        let h1 = unit, h2 = unit * 1.15
        return [rect(0, 0, w, h1), rect(0, h1 + gap, cw, h2), rect(cw + gap, h1 + gap, cw, h2),
                rect(0, h1 + h2 + gap * 2, cw, h1), rect(cw + gap, h1 + h2 + gap * 2, cw, h1)]
    }
}

private extension View {
    func place(_ r: CGRect) -> some View {
        frame(width: max(r.width, 1), height: max(r.height, 1)).position(x: r.midX, y: r.midY)
    }
}

/// 나사 두 개로 박은 크림색 판
private struct Plate<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color.maple).grain(Tex.woodH, opacity: 0.32)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(Color.white.opacity(0.5), lineWidth: 1))
                .shadow(color: Color(.sRGB, red: 40 / 255, green: 20 / 255, blue: 0, opacity: 0.35), radius: 4, y: 4)
            content
        }
        .overlay(alignment: .topLeading) { screw.padding(8) }
        .overlay(alignment: .topTrailing) { screw.padding(8) }
    }

    private var screw: some View {
        Circle()
            .fill(RadialGradient(colors: [Color(hex: 0xfff3c4), Color(hex: 0xc8962d), Color(hex: 0x8a6420)],
                                 center: UnitPoint(x: 0.35, y: 0.3), startRadius: 0, endRadius: 5))
            .frame(width: 8, height: 8)
            .shadow(color: .black.opacity(0.4), radius: 0.5, y: 1)
            .accessibilityHidden(true)
    }
}

// MARK: 불 켜는 스위치 셋

private struct SwitchBank: View {
    @State private var on = [false, false, false]
    private let lamps: [UInt32] = [0xff7a5c, 0xffcf4a, 0x6fd6ff]
    private let notes = [523.25, 659.25, 783.99]
    private let names: [LocalizedStringKey] = ["빨간 불 스위치", "노란 불 스위치", "파란 불 스위치"]

    var body: some View {
        GeometryReader { geo in
            let sw = clamp(min(geo.size.width / 3 * 0.5, geo.size.height * 0.33), 34, 60)
            let lamp = clamp(sw * 0.42, 16, 26)
            HStack(spacing: clamp(geo.size.width * 0.08, 10, 34)) {
                ForEach(0..<3, id: \.self) { i in
                    VStack(spacing: 8) {
                        Lamp(color: Color(hex: lamps[i]), on: on[i]).frame(width: lamp, height: lamp)
                        Rocker(on: on[i])
                            .frame(width: sw, height: sw * 1.45)
                            .contentShape(Rectangle())
                            .onTapGesture { toggle(i) }
                            .accessibilityElement()
                            .accessibilityLabel(names[i])
                            .accessibilityValue(on[i] ? Text("켜짐") : Text("꺼짐"))
                            .accessibilityAddTraits(.isButton)
                            .accessibilityAction { toggle(i) }
                    }
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
    }

    private func toggle(_ i: Int) {
        let now = !on[i]
        withAnimation(.easeOut(duration: 0.08)) { on[i] = now }
        S.click(now); Haptic.buzz(10)
        if now {
            S.glass(notes[i], 0.7)
            // 셋 다 켜면 종이 울린다
            if on.allSatisfy({ $0 }) { DispatchQueue.main.asyncAfter(deadline: .now() + 0.14) { S.bell(1046.5) } }
        }
    }

    private struct Lamp: View {
        let color: Color
        let on: Bool
        var body: some View {
            GeometryReader { geo in
                Circle()
                    .fill(RadialGradient(colors: on ? [.white, color] : [Color(hex: 0xcdb48c), Color(hex: 0x9a7d55)],
                                         center: UnitPoint(x: 0.35, y: 0.3), startRadius: 0, endRadius: geo.size.width * (on ? 0.55 : 0.7)))
                    .overlay(Circle().stroke(Color(hex: 0x8a6a45), lineWidth: 3).padding(-1.5))
                    .shadow(color: on ? color : .clear, radius: on ? 9 : 0)
            }
            .accessibilityHidden(true)
        }
    }

    private struct Rocker: View {
        let on: Bool
        var body: some View {
            let cap: [Color] = [Color(hex: 0xf6e7c8), Color(hex: 0xe2c89c), Color(hex: 0xc4a274)]
            ZStack {
                RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.walnut)
                    .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Color.white.opacity(0.6), lineWidth: 1).offset(y: 1))
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(LinearGradient(colors: on ? cap.reversed() : cap, startPoint: .top, endPoint: .bottom))
                    .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).stroke(Color.black.opacity(0.3), lineWidth: 1))
                    .padding(6)
                    .rotation3DEffect(.degrees(on ? -24 : 24), axis: (x: 1, y: 0, z: 0), perspective: 0.7)
            }
        }
    }
}

// MARK: 꾹 누르는 단추

private struct Dome: View {
    @State private var held = false

    var body: some View {
        GeometryReader { geo in
            let d = min(geo.size.width * 0.62, geo.size.height * 0.74, 150)
            ZStack {
                Circle().fill(Color(hex: 0x4a3120))
                Circle().fill(Color.walnut).padding(d * 0.02)
                Circle().fill(Color(hex: 0x8a3c2c)).padding(d * 0.11).offset(y: 1)
                    .shadow(color: .black.opacity(0.5), radius: held ? 2 : 6, y: held ? 1 : 4)
                Circle()
                    .fill(RadialGradient(colors: [Color(hex: 0xe59a86), .coral, Color(hex: 0xa84a36)],
                                         center: UnitPoint(x: 0.34, y: 0.28), startRadius: 0, endRadius: d * 0.5))
                    .padding(d * 0.11)
                    .offset(y: held ? 0 : -8)
            }
            .frame(width: d, height: d)
            .contentShape(Circle())
            .gesture(DragGesture(minimumDistance: 0)
                .onChanged { _ in press() }
                .onEnded { _ in release() })
            .position(x: geo.size.width / 2, y: geo.size.height / 2 + 3)
            .accessibilityElement()
            .accessibilityLabel("꾹 누르는 단추")
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { press(); DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { release() } }
        }
    }

    private func press() {
        guard !held else { return }
        withAnimation(.easeOut(duration: 0.06)) { held = true }
        S.thock(); Haptic.buzz(12)
    }
    private func release() {
        guard held else { return }
        withAnimation(.easeOut(duration: 0.06)) { held = false }
        S.pop()
    }
}

// MARK: 드르륵 다이얼

private struct Dial: View {
    @State private var step = 0
    @State private var angle = 0.0   // 가까운 쪽으로만 돌도록 따로 쌓는 각도

    private static let ridges: Gradient = {
        var stops: [Gradient.Stop] = []
        let a = Color.beech, b = Color(hex: 0xc9a06c)
        for k in 0..<30 {
            let t = Double(k) / 30
            stops += [.init(color: a, location: t), .init(color: a, location: t + 1 / 60), .init(color: b, location: t + 1 / 60), .init(color: b, location: t + 1 / 30)]
        }
        return Gradient(stops: stops)
    }()

    var body: some View {
        GeometryReader { geo in
            let d = min(geo.size.width * 0.7, geo.size.height * 0.8, 160), k = d * 0.62
            ZStack {
                ForEach(0..<12, id: \.self) { i in
                    Circle().fill(i == step ? Color.mustard : Color(hex: 0xb5a887))
                        .frame(width: d * 0.09, height: d * 0.09)
                        .shadow(color: i == step ? .mustard : .clear, radius: 5)
                        .offset(y: -d * 0.455)
                        .rotationEffect(.degrees(Double(i) * 30))
                }
                Circle().fill(Color(hex: 0x8a6238)).frame(width: k, height: k).offset(y: 6)
                    .shadow(color: .black.opacity(0.45), radius: 6, y: 5)
                ZStack {
                    Circle().fill(AngularGradient(gradient: Self.ridges, center: .center))
                    Circle().fill(RadialGradient(colors: [Color(hex: 0xf6e7c8), .beech, Color(hex: 0xb98f5c)],
                                                 center: UnitPoint(x: 0.35, y: 0.3), startRadius: 0, endRadius: k * 0.45))
                        .padding(k * 0.09)
                    Capsule().fill(Color.ink).frame(width: k * 0.1, height: k * 0.26).offset(y: -k * 0.24)
                }
                .frame(width: k, height: k)
                .rotationEffect(.degrees(angle))
            }
            .frame(width: d, height: d)
            .contentShape(Circle().inset(by: -d * 0.05))
            .gesture(DragGesture(minimumDistance: 0).onChanged { v in
                let a = atan2(Double(v.location.y - d / 2), Double(v.location.x - d / 2)) * 180 / .pi + 90
                set(Int((a / 30).rounded()))
            })
            .position(x: geo.size.width / 2, y: geo.size.height / 2)
            .accessibilityElement()
            .accessibilityLabel("드르륵 다이얼")
            .accessibilityValue(Text(verbatim: "\(step + 1)"))
            .accessibilityAdjustableAction { set(step + ($0 == .increment ? 1 : -1)) }
        }
    }

    private func set(_ raw: Int) {
        let n = ((raw % 12) + 12) % 12
        guard n != step else { return }
        var delta = n - step
        if delta > 6 { delta -= 12 } else if delta < -6 { delta += 12 }
        step = n
        withAnimation(.easeOut(duration: 0.05)) { angle += Double(delta) * 30 }
        S.tick(n); Haptic.buzz(4)
    }
}

// MARK: 종

private struct Bell: View {
    @State private var swing = 0.0
    @State private var down = false

    var body: some View {
        GeometryReader { geo in
            let w = min(geo.size.width * 0.54, geo.size.height * 0.72, 130), h = w * 0.95
            ZStack(alignment: .top) {
                BellBody()
                    .fill(LinearGradient(stops: [.init(color: Color(hex: 0xb9831f), location: 0), .init(color: Color(hex: 0xffe9a3), location: 0.32),
                                                 .init(color: Color(hex: 0xe6b541), location: 0.52), .init(color: Color(hex: 0xa8741a), location: 0.9)],
                                         startPoint: .leading, endPoint: .trailing))
                    .overlay(alignment: .bottom) { BellBody().fill(Color.black.opacity(0.18)).mask(alignment: .bottom) { Rectangle().frame(height: h * 0.75 * 0.11) } }
                    .shadow(color: .black.opacity(0.35), radius: 4, y: 6)
                    .padding(EdgeInsets(top: h * 0.09, leading: w * 0.08, bottom: h * 0.16, trailing: w * 0.08))
                knob(w * 0.18, [Color(hex: 0xfff3c4), Color(hex: 0xa8741a)]).offset(y: h * 0.8)
                knob(w * 0.14, [Color(hex: 0xfff3c4), Color(hex: 0xc8962d)])
            }
            .frame(width: w, height: h)
            .modifier(Swing(t: swing))
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0)
                .onChanged { _ in if !down { down = true; ding() } }
                .onEnded { _ in down = false })
            .position(x: geo.size.width / 2, y: geo.size.height / 2)
            .accessibilityElement()
            .accessibilityLabel("종")
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { ding() }
        }
    }

    private func knob(_ size: CGFloat, _ colors: [Color]) -> some View {
        Circle().fill(RadialGradient(colors: colors, center: UnitPoint(x: 0.35, y: 0.3), startRadius: 0, endRadius: size * 0.6))
            .frame(width: size, height: size)
    }

    private func ding() {
        S.bell(); Haptic.buzz(8)
        withAnimation(.easeOut(duration: 0.9)) { swing = swing.rounded(.down) + 1 }
    }

    private struct BellBody: Shape {
        func path(in r: CGRect) -> Path {
            let c = r.height * 0.14, shoulder = r.minY + r.height * 0.78
            var p = Path()
            p.move(to: CGPoint(x: r.minX, y: r.maxY - c))
            p.addLine(to: CGPoint(x: r.minX, y: shoulder))
            p.addCurve(to: CGPoint(x: r.midX, y: r.minY),
                       control1: CGPoint(x: r.minX, y: r.minY + r.height * 0.78 * 0.45), control2: CGPoint(x: r.midX - r.width * 0.5 * 0.55, y: r.minY))
            p.addCurve(to: CGPoint(x: r.maxX, y: shoulder),
                       control1: CGPoint(x: r.midX + r.width * 0.5 * 0.55, y: r.minY), control2: CGPoint(x: r.maxX, y: r.minY + r.height * 0.78 * 0.45))
            p.addLine(to: CGPoint(x: r.maxX, y: r.maxY - c))
            p.addQuadCurve(to: CGPoint(x: r.maxX - c, y: r.maxY), control: CGPoint(x: r.maxX, y: r.maxY))
            p.addLine(to: CGPoint(x: r.minX + c, y: r.maxY))
            p.addQuadCurve(to: CGPoint(x: r.minX, y: r.maxY - c), control: CGPoint(x: r.minX, y: r.maxY))
            p.closeSubpath()
            return p
        }
    }

    /// 꼭지를 축으로 흔들리다 잦아든다
    private struct Swing: GeometryEffect {
        var t: Double
        var animatableData: Double {
            get { t }
            set { t = newValue }
        }
        func effectValue(size: CGSize) -> ProjectionTransform {
            let keys: [Double] = [0, 16, -12, 7, -3, 0]
            let x = (t - t.rounded(.down)) * 5, i = min(Int(x), 4)
            let a = (keys[i] + (keys[i + 1] - keys[i]) * (x - Double(i))) * .pi / 180
            return ProjectionTransform(CGAffineTransform(translationX: size.width / 2, y: 0).rotated(by: a).translatedBy(x: -size.width / 2, y: 0))
        }
    }
}

// MARK: 또르르 구슬

private struct BeadSlide: View {
    @State private var p = 0.0
    @State private var idx = 0

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width * 0.82, run = max(w - 44, 1)
            ZStack {
                Capsule().fill(Color.walnut).frame(width: w, height: 14)
                    .overlay(Capsule().stroke(Color.white.opacity(0.6), lineWidth: 1).offset(y: 1))
                    .position(x: w / 2, y: 22)
                ForEach(0..<8, id: \.self) { i in
                    Circle().fill(Color(hex: 0xb99a72)).frame(width: 6, height: 6)
                        .position(x: 22 + run * CGFloat(i) / 7, y: 22)
                }
                ZStack {
                    Circle().fill(Color(hex: 0x4f7f95)).offset(y: 5).shadow(color: .black.opacity(0.4), radius: 4, y: 3)
                    Circle().fill(RadialGradient(colors: [Color(hex: 0xbcd8e3), .sky, Color(hex: 0x5a8da3)],
                                                 center: UnitPoint(x: 0.34, y: 0.28), startRadius: 0, endRadius: 26))
                }
                .frame(width: 44, height: 44)
                .position(x: 22 + run * p, y: 22)
            }
            .frame(width: w, height: 44)
            .contentShape(Rectangle().inset(by: -10))
            .gesture(DragGesture(minimumDistance: 0)
                .onChanged { v in
                    p = clamp(Double((v.location.x - 22) / run), 0, 1)
                    set(Int((p * 7).rounded()))
                }
                .onEnded { _ in withAnimation(.easeOut(duration: 0.1)) { p = Double(idx) / 7 } })
            .position(x: geo.size.width / 2, y: geo.size.height / 2)
            .accessibilityElement()
            .accessibilityLabel("또르르 구슬")
            .accessibilityValue(Text(verbatim: "\(idx + 1)"))
            .accessibilityAdjustableAction { dir in
                set(idx + (dir == .increment ? 1 : -1))
                p = Double(idx) / 7
            }
        }
    }

    private func set(_ raw: Int) {
        let n = clamp(raw, 0, 7)
        guard n != idx else { return }
        idx = n
        S.tick(n); S.glass(PENTA[n] * 2, 0.6); Haptic.buzz(4)
    }
}
