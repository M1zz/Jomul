import SwiftUI

/// 2. 통통 나무 — 실로폰. 손가락으로 죽 그으면 차례로 울린다.
struct WoodToy: View {
    private static let colors: [UInt32] = [0xc9644f, 0xd98a4a, 0xdba63f, 0xa3b46a, 0x4fb8a0, 0x5f9aa6, 0x6f8fb8, 0x8f7aa6]

    private struct Ring: Identifiable { let id = UUID(); let p: CGPoint }

    @State private var pressed: Set<Int> = []
    @State private var rings: [Ring] = []
    @State private var last: [Int: Int] = [:]   // 손가락 → 지금 닿은 막대(-1은 빈 곳)

    private func frames(_ size: CGSize) -> [CGRect] {
        let area = CGRect(origin: .zero, size: size).insetBy(dx: size.width * 0.04, dy: size.height * 0.05)
        let gap = clamp(min(size.width, size.height) * 0.02, 5, 12)
        let bw = (area.width - gap * 7) / 8
        return (0..<8).map { i in
            let h = area.height * (1 - 0.06 * CGFloat(i))
            return CGRect(x: area.minX + (bw + gap) * CGFloat(i), y: area.midY - h / 2, width: bw, height: h)
        }
    }

    var body: some View {
        GeometryReader { geo in
            let bars = frames(geo.size)
            ZStack(alignment: .topLeading) {
                // 막대를 받치는 끈 두 줄
                ForEach([-1.0, 1.0], id: \.self) { side in
                    Capsule().fill(Color.beech)
                        .frame(width: geo.size.width * 0.95, height: 7)
                        .shadow(color: .black.opacity(0.25), radius: 1.5, y: 2)
                        .rotationEffect(.degrees(2.2 * side))
                        .position(x: geo.size.width / 2, y: geo.size.height * (0.5 + side * 0.17))
                }
                ForEach(0..<8, id: \.self) { i in
                    Bar(color: Color(hex: Self.colors[i]), down: pressed.contains(i))
                        .frame(width: bars[i].width, height: bars[i].height)
                        .position(x: bars[i].midX, y: bars[i].midY)
                        .accessibilityElement()
                        .accessibilityLabel("나무 막대 \(i + 1)")
                        .accessibilityAddTraits(.isButton)
                        .accessibilityAction { play(i, at: nil, in: bars) }
                }
                ForEach(rings) { RingView(p: $0.p) }
                TouchSurface { id, phase, p in
                    switch phase {
                    case .began:
                        let b = bars.firstIndex { $0.contains(p) } ?? -1
                        last[id] = b
                        if b >= 0 { play(b, at: p, in: bars) }
                    case .moved:
                        guard let prev = last[id] else { return }
                        let b = bars.firstIndex { $0.contains(p) } ?? -1
                        if b != prev { last[id] = b; if b >= 0 { play(b, at: p, in: bars) } }
                    case .ended:
                        last[id] = nil
                    }
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("통통 나무 실로폰")
    }

    private func play(_ i: Int, at p: CGPoint?, in bars: [CGRect]) {
        var v = 1.0
        if let p {
            // 가운데를 칠수록 크게 울린다
            v = 1 - abs(Double((p.y - bars[i].minY) / bars[i].height) - 0.5) * 0.9
            let ring = Ring(p: p)
            rings.append(ring)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { rings.removeAll { $0.id == ring.id } }
        }
        S.wood(PENTA[i], clamp(v, 0.35, 1))
        Haptic.buzz(5)
        withAnimation(.easeOut(duration: 0.05)) { _ = pressed.insert(i) }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.06) {
            withAnimation(.spring(response: 0.26, dampingFraction: 0.42)) { _ = pressed.remove(i) }
        }
    }

    private struct Bar: View {
        let color: Color
        let down: Bool

        var body: some View {
            let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
            GeometryReader { geo in
                ZStack {
                    shape.fill(color).grain(Tex.woodV, opacity: 0.6)
                    VStack(spacing: 0) {
                        Color.white.opacity(0.35).frame(height: 3)
                        Spacer(minLength: 0)
                        Color.black.opacity(0.2).frame(height: 7)
                    }
                    ForEach([0.14, 0.86], id: \.self) { y in
                        Circle().fill(Color(hex: 0x3a2a1a))
                            .overlay(Circle().stroke(Color.white.opacity(0.35), lineWidth: 1).offset(y: 1).mask(Circle().padding(-2)))
                            .frame(width: 9, height: 9)
                            .position(x: geo.size.width / 2, y: geo.size.height * y)
                    }
                }
                .clipShape(shape)
            }
            .background(shape.fill(Color(.sRGB, red: 60 / 255, green: 35 / 255, blue: 10 / 255, opacity: 0.55)).offset(y: 7)
                .shadow(color: .black.opacity(0.25), radius: 7, y: 6))
            .brightness(down ? 0.1 : 0)
            .scaleEffect(x: down ? 0.96 : 1, y: 1)
            .offset(y: down ? 7 : 0)
        }
    }
}

/// 손가락이 닿은 자리에서 퍼지는 하얀 고리
struct RingView: View {
    let p: CGPoint
    @State private var grown = false

    var body: some View {
        Circle().stroke(Color.white, lineWidth: 3)
            .frame(width: 20, height: 20)
            .scaleEffect(grown ? 3.2 : 0.4)
            .opacity(grown ? 0 : 0.9)
            .position(p)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            .onAppear { withAnimation(.easeOut(duration: 0.42)) { grown = true } }
    }
}
