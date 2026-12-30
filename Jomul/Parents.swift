import SwiftUI
import LeeoKit

/// 부모가 정해 두는 것
final class Parents: ObservableObject {
    static let shared = Parents()
    /// 이웃 마을을 전부 열어 두었는지. 꺼져 있으면 마을은 하나씩 생긴다(Trips.open).
    @Published var openAll = UserDefaults.standard.bool(forKey: "jomul-open-all") {
        didSet { UserDefaults.standard.set(openAll, forKey: "jomul-open-all") }
    }
}

/// 장난감마다 논 시간(초). 기기에만 남는다. 부모님 화면의 "아이가 좋아한 장난감"에 쓰인다.
/// 열쇠: 이웃 마을 놀이는 Play.id, 우리 마을 장난감은 "toy-" + Toy.rawValue.
final class Played: ObservableObject {
    static let shared = Played()
    @Published private(set) var seconds: [String: Int]
    private init() {
        seconds = UserDefaults.standard.dictionary(forKey: "jomul-played") as? [String: Int] ?? [:]
        // (확인용) JOMUL_PLAYED=1 이면 기록이 있는 것처럼 채운다
        if ProcessInfo.processInfo.environment["JOMUL_PLAYED"] != nil {
            seconds = ["toy-wood": 1560, "bubbles": 1130, "toy-farm": 845, "doctor": 610, "peekaboo": 320, "pizza": 250, "toy-castle": 95, "hammer": 40]
        }
    }
    /// 그 장난감 안에서 1초 놀았다
    func tick(_ key: String) {
        seconds[key, default: 0] += 1
        UserDefaults.standard.set(seconds, forKey: "jomul-played")
    }

    struct Entry: Identifiable {
        let id: String, name: LocalizedStringKey, place: LocalizedStringKey, seconds: Int
        let play: Play?, toy: Toy?
    }
    /// 오래 논 차례대로
    var ranked: [Entry] {
        seconds.sorted { $0.value != $1.value ? $0.value > $1.value : $0.key < $1.key }.compactMap { key, sec in
            if key.hasPrefix("toy-"), let t = Toy(rawValue: String(key.dropFirst(4))) {
                return Entry(id: key, name: t.title, place: "우리 마을", seconds: sec, play: nil, toy: t)
            }
            guard let v = Plays.villages.first(where: { $0.all.contains { $0.id == key } }), let p = v.all.first(where: { $0.id == key }) else { return nil }
            return Entry(id: key, name: LocalizedStringKey(p.name), place: LocalizedStringKey(v.name), seconds: sec, play: p, toy: nil)
        }
    }
    static func time(_ s: Int) -> String {
        let m = s / 60
        if m < 1 { return String(localized: "1분 미만") }
        if m < 60 { return String(localized: "\(m)분") }
        return String(localized: "\(m / 60)시간 \(m % 60)분")
    }
}

/// 부모님 화면: 부모 확인을 지나서 온다. 아이가 좋아한 장난감(논 시간), 마을 열기 스위치,
/// 어느 장난감이 몇 살부터 알맞은지 모은 "나이별 장난감".
/// 아이는 글을 읽지 않으므로 글은 모두 부모에게 하는 말이다. 나이는 여기에서만 보인다.
struct ParentPanel: View {
    enum Pick { case toy(Toy), play(Play) }
    var onShop: () -> Void
    var onOpen: (Pick) -> Void = { _ in }
    var onDone: () -> Void
    @ObservedObject private var parents = Parents.shared
    @ObservedObject private var played = Played.shared
    @ObservedObject private var store = Store.shared
    @State private var showAll = false
    @State private var shelf: Int?   // 바로 가기에서 펼친 마을(-1 은 우리 마을)
    @State private var behind = false   // 줄에서 연 시트가 떠 있는 동안: 종이의 내용이 뒤로 물러난다(피사계 심도)

    private static let bands: [(name: LocalizedStringKey, note: LocalizedStringKey)] = [
        ("18개월부터", "톡 치고 문지르면 대답하는 아기 장난감이에요. 곁에서 함께 놀아 주세요."),
        ("두 돌부터", "끌고, 넣고, 쌓는 장난감과 간단한 흉내 놀이예요."),
        ("세 돌부터", "끌어다 맞추고 돌리는 장난감, 차례가 있는 일, 역할 놀이예요."),
        ("네 돌부터", "규칙과 기억, 셈이 있는 놀이예요."),
    ]

    var body: some View {
        let behind = $behind
        ParentCard(behind: self.behind) {
            Text("부모님 화면").font(Theme.display(26)).foregroundColor(.ink).accessibilityAddTraits(.isHeader)
            // 요금제와 응원이 맨 위: 온 마을 열기 → 내 회원 카드 → 개발자 응원하기 → 선물하기
            town
            MemberCardRow()
            TipRow()
            GiftRow()
            Divider()
            favorites
            Divider()
            shortcuts
            Divider()
            FamilyRow()
            ShareRow()
            DataPromiseRow()
            Divider()
            Toggle(isOn: $parents.openAll) {
                Text("마을 전부 열어 두기").font(.body.weight(.semibold)).foregroundColor(.ink)
            }
            .tint(.sage)
            note("꺼 두면 이웃 마을은 하나씩 생겨요. 가장 새 마을에서 놀이 세 가지를 해 보면 다음 마을이 나타납니다. 한 번에 보이는 장난감이 적을수록 아이는 하나를 더 오래, 더 여러 가지로 갖고 놉니다.")
            Divider()
            Text("나이별 장난감").font(Theme.display(22)).foregroundColor(.ink).frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityAddTraits(.isHeader)
            note("어느 장난감이 몇 살부터 알맞은지 모았어요. 아이 화면에는 나이가 보이지 않아요.")
            ForEach(0..<Self.bands.count, id: \.self) { b in
                VStack(alignment: .leading, spacing: 8) {
                    Text(Self.bands[b].name).font(Theme.display(20)).foregroundColor(.coral).accessibilityAddTraits(.isHeader)
                    note(Self.bands[b].note)
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 10, alignment: .leading)], alignment: .leading, spacing: 10) {
                        ForEach(Ages.toys(b), id: \.play.id) { toy in
                            HStack(spacing: 8) {
                                Canvas { ctx, size in
                                    var g = ctx; g.scaleBy(x: size.width / 100, y: size.height / 100)
                                    toy.play.icon(g, 0)
                                }
                                .frame(width: 40, height: 40).accessibilityHidden(true)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(LocalizedStringKey(toy.play.name)).font(.subheadline.weight(.semibold)).foregroundColor(.ink)
                                    Text(LocalizedStringKey(toy.village)).font(.caption).foregroundColor(.ink.opacity(0.6))
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .accessibilityElement(children: .combine)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, 6)
            }
            note("18개월 전에는 화면보다 손에 쥐는 장난감이 좋아요. 두 돌 전에는 곁에서 함께 놀아 주세요.")
            Button { S.tick(2); onDone() } label: {
                Text("닫기").font(.body.weight(.semibold)).foregroundColor(.ink.opacity(0.7)).frame(maxWidth: .infinity, minHeight: 44)
            }
        }
        .onPreferenceChange(SheetUp.self) { behind.wrappedValue = $0 }
    }

    /// 장난감 바로 가기: 마을을 고르면 그 마을의 장난감이 펼쳐지고, 누르면 그 장난감으로 바로 간다
    @ViewBuilder private var shortcuts: some View {
        Text("장난감 바로 가기").font(Theme.display(22)).foregroundColor(.ink).frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityAddTraits(.isHeader)
        note("아이가 찾는 장난감을 눌러 바로 열어 주세요.")
        VStack(spacing: 6) {
            shelfRow(-1, "우리 마을") {
                ForEach(Toy.allCases.filter { $0 != .trip }) { t in
                    pickButton(name: t.title, locked: false, action: { onOpen(.toy(t)) }) { ToyIcon(toy: t) }
                }
            }
            ForEach(Plays.villages.indices, id: \.self) { i in
                let v = Plays.villages[i]
                shelfRow(i, LocalizedStringKey(v.name)) {
                    ForEach(v.all, id: \.id) { p in
                        pickButton(name: LocalizedStringKey(p.name), locked: store.locked(p), action: { onOpen(.play(p)) }) {
                            Canvas { ctx, size in
                                var g = ctx; g.scaleBy(x: size.width / 100, y: size.height / 100)
                                p.icon(g, 0)
                            }
                        }
                    }
                }
            }
        }
    }

    /// 마을 한 줄: 누르면 펼쳐지고 접힌다
    private func shelfRow<Items: View>(_ i: Int, _ name: LocalizedStringKey, @ViewBuilder items: () -> Items) -> some View {
        VStack(spacing: 8) {
            Button {
                S.tick(2)
                withAnimation(.easeOut(duration: 0.2)) { shelf = shelf == i ? nil : i }
            } label: {
                HStack {
                    Text(name).font(.subheadline.weight(.semibold)).foregroundColor(.ink)
                    Spacer()
                    Image(systemName: "chevron.down").font(.footnote.weight(.bold)).foregroundColor(.ink.opacity(0.5))
                        .rotationEffect(.degrees(shelf == i ? 180 : 0))
                }
                .frame(minHeight: 40).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityValue(shelf == i ? Text("펼침") : Text("접힘"))
            if shelf == i {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 130), spacing: 8, alignment: .leading)], alignment: .leading, spacing: 8) { items() }
                    .padding(.bottom, 6)
            }
        }
        .padding(.horizontal, 12)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.ink.opacity(0.05)))
    }

    private func pickButton<Icon: View>(name: LocalizedStringKey, locked: Bool, action: @escaping () -> Void, @ViewBuilder icon: () -> Icon) -> some View {
        Button(action: action) {
            HStack(spacing: 8) {
                icon().frame(width: 36, height: 36).accessibilityHidden(true)
                Text(name).font(.subheadline).foregroundColor(.ink).lineLimit(2).multilineTextAlignment(.leading)
                if locked { Image(systemName: "lock.fill").font(.caption2).foregroundColor(.ink.opacity(0.4)).accessibilityLabel(Text("잠김")) }
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    /// 요금제와 응원의 첫 줄, 온 마을: 열려 있는지, 아니면 아이가 갖고 싶어 한 장난감과 여는 단추
    @ViewBuilder private var town: some View {
        Text(LeeoTipText.planSection).font(Theme.display(22)).foregroundColor(.ink).frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityAddTraits(.isHeader)
        if store.owned {
            note(store.founder ? "처음부터 함께해 주셔서 온 마을이 열려 있어요. 고맙습니다." : "온 마을이 열려 있어요.")
        } else {
            note("우리 마을과 마을마다 장난감 하나는 늘 무료예요. 날마다 다른 장난감이 수레를 타고 놀러 와요.")
            WishList()
            Button { S.wood(262, 0.5); onShop() } label: {
                Text("온 마을 열기").font(Theme.display(20)).frame(maxWidth: .infinity, minHeight: 52)
            }
            .buttonStyle(WoodStyle(radius: 16, lip: 5))
        }
    }

    /// 아이가 좋아한 장난감: 오래 논 다섯 가지(모두 보기를 누르면 전부). 막대는 가장 오래 논 것에 견준 길이.
    @ViewBuilder private var favorites: some View {
        let all = played.ranked, top = max(all.first?.seconds ?? 1, 1)
        Text("아이가 좋아한 장난감").font(Theme.display(22)).foregroundColor(.ink).frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityAddTraits(.isHeader)
        if all.isEmpty {
            note("아직 기록이 없어요. 아이가 놀고 나면 오래 논 장난감이 여기에 보여요.")
        } else {
            note("모두 \(Played.time(all.reduce(0) { $0 + $1.seconds })) 놀았어요. 놀이 시간은 이 기기에만 남아요.")
            ForEach(showAll ? all : Array(all.prefix(5))) { e in
                HStack(spacing: 10) {
                    Group {
                        if let toy = e.toy { ToyIcon(toy: toy) }
                        else if let play = e.play {
                            Canvas { ctx, size in
                                var g = ctx; g.scaleBy(x: size.width / 100, y: size.height / 100)
                                play.icon(g, 0)
                            }
                        }
                    }
                    .frame(width: 40, height: 40).accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(alignment: .firstTextBaseline) {
                            Text(e.name).font(.subheadline.weight(.semibold)).foregroundColor(.ink)
                            Text(e.place).font(.caption).foregroundColor(.ink.opacity(0.6))
                            Spacer(minLength: 4)
                            Text(verbatim: Played.time(e.seconds)).font(.subheadline.weight(.semibold)).foregroundColor(.ink).monospacedDigit()
                        }
                        GeometryReader { g in
                            Capsule().fill(Color.ink.opacity(0.1))
                            Capsule().fill(Color.coral).frame(width: max(6, g.size.width * CGFloat(e.seconds) / CGFloat(top)))
                        }
                        .frame(height: 6)
                    }
                }
                .accessibilityElement(children: .combine)
            }
            if all.count > 5 {
                Button { S.tick(2); withAnimation(.easeOut(duration: 0.2)) { showAll.toggle() } } label: {
                    Text(showAll ? "접기" : "모두 보기").font(.footnote.weight(.semibold)).foregroundColor(.ink.opacity(0.7)).frame(maxWidth: .infinity, minHeight: 36)
                }
            }
        }
    }

    private func note(_ text: LocalizedStringKey) -> some View {
        Text(text).font(.footnote).foregroundColor(.ink.opacity(0.65)).frame(maxWidth: .infinity, alignment: .leading)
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
struct ParentCard<Content: View>: View {
    var behind = false   // 이 종이 위로 시트가 떠 있는가
    @ViewBuilder var content: Content
    var body: some View {
        let paper = RoundedRectangle(cornerRadius: 28, style: .continuous)
        ZStack {
            Rectangle().fill(.ultraThinMaterial).overlay(Color.ink.opacity(0.5)).ignoresSafeArea()   // 흐릿하게, 색은 앱의 남색 그대로
            ScrollView {
                VStack(spacing: 16) { content }
                    .padding(24)
                    .frame(maxWidth: 440)
                    .leeoDepth(behind).clipShape(paper)   // 종이는 그대로, 적힌 것만 물러난다
                    .background(paper.fill(Color.cream)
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

/// 부모님 화면의 줄이 시트를 띄웠는지 종이에게 알린다(하나라도 떠 있으면 참)
struct SheetUp: PreferenceKey {
    static let defaultValue = false
    static func reduce(value: inout Bool, nextValue: () -> Bool) { value = value || nextValue() }
}
