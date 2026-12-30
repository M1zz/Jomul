import SwiftUI
import LeeoKit

/// LeeoKit 이 요구하는 앱 계약. 조물조물은 LeeoKit 에서 **개발자 응원하기(팁)** 하나만 쓴다.
///
/// 유아 앱이라 LeeoKit 이 저절로 띄우는 것(부탁 카드 · 축하 · 리뷰 요청 · 공지)은 켜지 않는다 — 아이 화면에
/// 결제나 바깥 링크로 이어지는 것이 뜨면 안 된다. 팁은 부모 확인을 지난 부모님 화면 안에서만 보인다.
/// 결제(평생권 · 구독)는 LeeoKit 이 아니라 Store.swift 가 맡는다.
enum JomulSpec: LeeoAppSpec {
    static let appName = "Jomul"
    static let developerEmail = "leeo@kakao.com"
    /// 팁 장부(응원 단계)는 리이오의 모든 앱이 함께 쓰는 이 컨테이너의 개인 DB 에 남는다
    static let feedback = LeeoFeedbackConfig(containerIdentifier: "iCloud.com.Ysoup.FeedbackHub", appIdentifier: "com.leeo.jomul")
    static let legal = LeeoLegalConfig(
        privacyURL: URL(string: "https://m1zz.github.io/Jomul/privacy.html")!,
        supportURL: URL(string: "https://m1zz.github.io/Jomul/support.html")!,
        termsURL: eula)
    /// 무료로 받고 온 마을을 평생권 · 연간 · 월간 구독으로 연다(Store.swift). 팁 상품은 여기 넣지 않는다 — 넣으면 팁을 낸 사람에게 온 마을이 열린다.
    static let monetization = LeeoMonetization.freemiumSubscription(
        LeeoSubscriptionConfig(productIDs: [Store.productID, Store.yearlyID, Store.monthlyID], termsURL: eula, autoLoad: false))
    static var appStoreID: String? { "6843884335" }

    static let eula = URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!
}

/// 개발자 응원하기: 소모성 팁 셋. 아무것도 열지 않는다.
@MainActor
enum JomulTip {
    static let tipJar = LeeoTipJar(config: LeeoTipJarConfig(productIDs: [
        "com.leeo.jomul.tip.small",
        "com.leeo.jomul.tip.medium",
        "com.leeo.jomul.tip.large",
    ]))
}

/// 온 마을 열기 1개월 · 1년 구독 선물. 받는 사람에게 그 구독의 무료 기간이 App Store 오퍼 코드로 간다.
/// 값은 같은 구독보다 20% 싸다(2026-12-15 결정). 묶음 열쇠는 저절로 "<번들>#<구독 상품 ID>" 다.
/// ⚠️ 선물 상품은 `Store.Plan` 에 넣지 않는다 — 넣으면 선물을 산 사람이 열린다.
@MainActor
enum JomulGift {
    static let gifts: [LeeoGiftStore] = [
        ("com.leeo.jomul.gift.monthly", Store.monthlyID, LeeoGiftTerm.month),
        ("com.leeo.jomul.gift.yearly", Store.yearlyID, .year),
    ].map { productID, grants, term in
        LeeoGiftStore(config: LeeoGiftConfig(productID: productID, grantsProductID: grants,
                                             containerIdentifier: "iCloud.com.Ysoup.FeedbackHub",
                                             sellsGifts: true, term: term))
    }

    /// 선물 상품을 불러오고, 결제는 됐는데 코드를 못 받은 선물을 마저 처리한다.
    static func start() async {
        for gift in gifts {
            await gift.loadProduct()
            await gift.resumePending()
            await gift.refresh()
        }
    }
}

/// 부모님 화면의 선물하기 줄. 1개월 · 1년 중 골라 선물하는 화면(`LeeoGiftPickerView`)이 시트로 뜬다.
/// ⚠️ 상품이 App Store 에서 와야 줄이 선다. 이미 보냈거나 결제만 되고 코드를 못 받은 선물이 있으면 늘 선다.
/// ⚠️ 상품은 적힌 순서대로 오므로 첫 선물과 마지막 선물을 지켜본다. 문구는 모두 LeeoKit 카탈로그(`LeeoGiftText`)에 있다.
struct GiftRow: View {
    @ObservedObject private var first = JomulGift.gifts[0]
    @ObservedObject private var last = JomulGift.gifts[JomulGift.gifts.count - 1]
    @State private var open = false
    @State private var showSupport = false

    private var senders: [LeeoGiftStore] {
        JomulGift.gifts.filter { $0.isAvailable || $0.pendingCount > 0 || !$0.sentGifts.isEmpty }
    }

    var body: some View {
        let senders = self.senders
        if !senders.isEmpty {
            Button { S.tick(2); open = true } label: {
                HStack(spacing: 10) {
                    Image(systemName: "gift.fill").foregroundColor(.coral).frame(width: 24)
                    Text(LeeoGiftText.sendEntry).font(.body.weight(.semibold)).foregroundColor(.ink)
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundColor(.ink.opacity(0.4))
                }
                .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .preference(key: SheetUp.self, value: open)
            .sheet(isPresented: $open) {
                NavigationStack {
                    LeeoGiftPickerView<JomulSpec>(gifts: senders, showsRedeemLink: false,
                                                  onContactSupport: { showSupport = true })
                        .toolbar { ToolbarItem(placement: .confirmationAction) { Button { open = false } label: { Text("닫기") } } }
                        .sheet(isPresented: $showSupport) {
                            NavigationStack {
                                LeeoFeedbackView<JomulSpec>(initialType: .bug,
                                                            extraInfo: JomulGift.gifts.flatMap(\.supportLines),
                                                            initialCategory: .purchase)
                            }
                        }
                }
            }
        }
    }
}

/// 부모님 화면의 '개발자 응원하기' 줄. 누르면 LeeoKit 의 팁 화면이 시트로 뜬다. 팔 팁이 없으면 줄도 없다.
/// 부모님 화면의 '함께 쓰는 앱' 줄. 같은 사람이 만든 다른 앱을 시트로 보인다(LeeoKit).
/// 부모님 문(ParentGate) 안에만 있어서, App Store 로 나가는 길이 아이 화면에는 없다.
struct FamilyRow: View {
    @State private var open = false

    var body: some View {
        Button { S.tick(2); open = true } label: {
            HStack(spacing: 10) {
                Image(systemName: "square.grid.2x2.fill").foregroundColor(.coral).frame(width: 24)
                Text(LeeoFamilyText.entry).font(.body.weight(.semibold)).foregroundColor(.ink)
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundColor(.ink.opacity(0.4))
            }
            .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .preference(key: SheetUp.self, value: open)
        .sheet(isPresented: $open) {
            NavigationStack {
                LeeoFamilyView<JomulSpec>()
                    .toolbar { ToolbarItem(placement: .confirmationAction) { Button { open = false } label: { Text("닫기") } } }
            }
        }
    }
}

/// 부모님 화면의 '내 데이터는 어디에' 줄. 무엇이 어디에 있는지와 개발자에게 보내는 것을 끄는 스위치를 시트로 보인다(LeeoKit).
struct DataPromiseRow: View {
    @State private var open = false

    var body: some View {
        Button { S.tick(2); open = true } label: {
            HStack(spacing: 10) {
                Image(systemName: "lock.shield.fill").foregroundColor(.coral).frame(width: 24)
                Text(LeeoDataPromiseText.entry).font(.body.weight(.semibold)).foregroundColor(.ink)
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundColor(.ink.opacity(0.4))
            }
            .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .preference(key: SheetUp.self, value: open)
        .sheet(isPresented: $open) {
            NavigationStack {
                LeeoDataPromiseView<JomulSpec>()
                    .toolbar { ToolbarItem(placement: .confirmationAction) { Button { open = false } label: { Text("닫기") } } }
            }
        }
    }
}

/// 부모님 화면의 '친구에게 소개하기' 줄. 이것도 부모님 문 안에만 있다.
struct ShareRow: View {
    var body: some View {
        if let url = LeeoShareText.appStoreURL(appStoreID: JomulSpec.appStoreID) {
            ShareLink(item: url, message: Text(LeeoShareText.message(appName: JomulSpec.displayName))) {
                HStack(spacing: 10) {
                    Image(systemName: "square.and.arrow.up").foregroundColor(.coral).frame(width: 24)
                    Text(LeeoShareText.entry).font(.body.weight(.semibold)).foregroundColor(.ink)
                    Spacer(minLength: 0)
                }
                .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
    }
}

/// 부모님 화면의 '내 회원 카드' 줄. 요금제를 산 사람에게만 선다(LeeoKit).
struct MemberCardRow: View {
    @ObservedObject private var membership = LeeoMembership.shared
    @State private var open = false

    var body: some View {
        if let grade = membership.grade {
            Button { S.tick(2); open = true } label: {
                HStack(spacing: 10) {
                    Image(systemName: "creditcard.fill").foregroundColor(grade.tint).frame(width: 24)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(membership.cardTitle).font(.body.weight(.semibold)).foregroundColor(.ink)
                        Text(LeeoMemberCardText.entry).font(.body).foregroundColor(.ink.opacity(0.7))
                    }
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundColor(.ink.opacity(0.4))
                }
                .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .preference(key: SheetUp.self, value: open)
            .sheet(isPresented: $open) {
                NavigationStack {
                    LeeoMemberCardView<JomulSpec>(.wholeVillage) { ShopSheet() }
                        .toolbar { ToolbarItem(placement: .confirmationAction) { Button { open = false } label: { Text("닫기") } } }
                }
            }
        }
    }
}

struct TipRow: View {
    @ObservedObject private var tipJar = JomulTip.tipJar
    @State private var open = ProcessInfo.processInfo.environment["JOMUL_TIP"] != nil   // (확인용) JOMUL_TIP=1 이면 팁 화면을 바로 연다

    var body: some View {
        if tipJar.isAvailable {
            Button { S.tick(2); open = true } label: {
                HStack(spacing: 10) {
                    Image(systemName: "heart.fill").foregroundColor(.coral).frame(width: 24)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(LeeoTipText.entry).font(.body.weight(.semibold)).foregroundColor(.ink)
                        if tipJar.level != nil { LeeoSupporterBadge(tipJar: tipJar) }
                        else { Text(LeeoTipText.entrySubtitle).font(.subheadline).foregroundColor(.ink.opacity(0.7)) }
                    }
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundColor(.ink.opacity(0.4))
                }
                .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .preference(key: SheetUp.self, value: open)
            .sheet(isPresented: $open) {
                NavigationStack {
                    LeeoTipJarView<JomulSpec>(tipJar: tipJar)
                        .toolbar { ToolbarItem(placement: .confirmationAction) { Button { open = false } label: { Text("닫기") } } }
                }
            }
            .task { await tipJar.syncSupporter(containerIdentifier: JomulSpec.feedback.containerIdentifier) }
        }
    }
}
