import SwiftUI

/// 부모에게 보이는 화면: 처음 켰을 때 나이를 묻고(first), 나중에는 부모 확인을 지나 나이와 마을 열기를 바꾼다.
/// 아이는 글을 읽지 않으므로 글은 모두 부모에게 하는 말이다.
struct ParentPanel: View {
    /// 처음 묻는 것이면 true: 닫기 대신 "나중에", 마을 열기 스위치는 보이지 않는다
    let first: Bool
    var onDone: () -> Void
    @ObservedObject private var child = Child.shared

    private static let names: [LocalizedStringKey] = ["18개월부터", "두 돌", "세 돌", "네 돌부터"]

    var body: some View {
        ParentCard {
            Text(first ? "아이가 몇 살인가요?" : "부모님 화면").font(Theme.display(26)).foregroundColor(.ink)
                .accessibilityAddTraits(.isHeader)
            Text("나이에 맞는 놀이만 마을에 놓을게요. 아이가 자라면 놀이도 함께 바뀌어요.")
                .font(.body).foregroundColor(.ink.opacity(0.8)).multilineTextAlignment(.center)
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible())], spacing: 14) {
                ForEach(0..<4, id: \.self) { b in
                    Button {
                        S.wood(262, 0.5); child.set(b)
                        if first { onDone() }
                    } label: {
                        Text(Self.names[b]).font(Theme.display(20)).frame(maxWidth: .infinity, minHeight: 52)
                    }
                    .buttonStyle(WoodStyle(radius: 16, lip: 5, dim: !first && child.band != b))
                    .accessibilityAddTraits(child.band == b ? .isSelected : [])
                }
            }
            Text("18개월 전에는 화면보다 손에 쥐는 장난감이 좋아요. 두 돌 전에는 곁에서 함께 놀아 주세요.")
                .font(.footnote).foregroundColor(.ink.opacity(0.65)).multilineTextAlignment(.center)
            if !first {
                Toggle(isOn: $child.openAll) {
                    Text("마을 전부 열어 두기").font(.body.weight(.semibold)).foregroundColor(.ink)
                }
                .tint(.sage).padding(.top, 4)
                Text("꺼 두면 한 마을에서 놀이 세 가지를 해 볼 때마다 다음 마을이 생겨요. 한 번에 보이는 장난감이 적을수록 아이는 하나를 더 오래, 더 여러 가지로 갖고 놉니다.")
                    .font(.footnote).foregroundColor(.ink.opacity(0.65)).frame(maxWidth: .infinity, alignment: .leading)
            }
            Button {
                S.tick(2)
                if first { child.set(nil) }
                onDone()
            } label: {
                Text(first ? "나중에 정할게요" : "닫기").font(.body.weight(.semibold)).foregroundColor(.ink.opacity(0.7))
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
        }
    }
}

/// 부모 확인: 아이가 우연히 지나가지 못하게 곱셈 하나를 묻는다. 틀리면 그냥 닫힌다.
struct ParentGate: View {
    var onPass: () -> Void
    var onClose: () -> Void
    @State private var a = Int.random(in: 6...9)
    @State private var b = Int.random(in: 6...9)
    @State private var choices: [Int] = []

    var body: some View {
        ParentCard {
            Text("부모님 확인").font(Theme.display(26)).foregroundColor(.ink).accessibilityAddTraits(.isHeader)
            Text(verbatim: "\(a) × \(b) = ?").font(Theme.display(34)).foregroundColor(.ink)
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12), GridItem(.flexible())], spacing: 14) {
                ForEach(choices, id: \.self) { n in
                    Button {
                        if n == a * b { S.wood(262, 0.5); onPass() } else { S.tick(2); onClose() }
                    } label: {
                        Text(verbatim: "\(n)").font(Theme.display(22)).frame(maxWidth: .infinity, minHeight: 52)
                    }
                    .buttonStyle(WoodStyle(radius: 16, lip: 5))
                }
            }
            Button { S.tick(2); onClose() } label: {
                Text("닫기").font(.body.weight(.semibold)).foregroundColor(.ink.opacity(0.7)).frame(maxWidth: .infinity, minHeight: 44)
            }
        }
        .onAppear {
            // 답 하나와 그럴듯한 오답 다섯
            var set: Set<Int> = [a * b]
            while set.count < 6 { set.insert(max(12, a * b + Int.random(in: -14...14))) }
            choices = set.shuffled()
        }
    }
}

/// 마을 위에 뜨는 종이 한 장. 뒤는 어둡게 가리고, 화면이 낮으면(가로 전화) 안에서 굴린다.
private struct ParentCard<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        ZStack {
            Color.ink.opacity(0.5).ignoresSafeArea()
            ScrollView {
                VStack(spacing: 16) { content }
                    .padding(24)
                    .frame(maxWidth: 440)
                    .background(RoundedRectangle(cornerRadius: 28, style: .continuous).fill(Color.cream)
                        .shadow(color: .black.opacity(0.25), radius: 18, y: 8))
                    .padding(20)
                    .frame(maxWidth: .infinity)
            }
            .scrollBounceBehavior(.basedOnSize)
            .frame(maxHeight: .infinity)
        }
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }
}
