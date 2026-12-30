import SwiftUI
import StoreKit
import LeeoKit

/// 온 마을 열기: 평생권 하나, 또는 월간 · 연간 구독. 무엇이든 이웃 마을의 장난감이 전부 열린다.
/// 구독 값은 평생권이 가장 이득으로 보이게 둔다(월 9,900원 × 10 = 평생권, 연 59,000원도 2년이면 넘는다).
///
/// 무료: 우리 마을 전부 + 이웃 마을마다 장난감 하나(free) + 날마다 수레를 타고 놀러 오는 장난감 하나(Seasons.visitor).
/// 요금제가 들어오기 전부터 놀던 사람(창단 가족)은 사지 않아도 전부 열려 있다.
final class Store: ObservableObject {
    static let shared = Store()
    static let productID = "com.leeo.jomul.all"
    /// 월간 · 연간 구독(같은 구독 그룹). 구독은 기기에 영영 적어 두지 않고, 끝나는 날까지만 열어 둔다.
    static let monthlyID = "com.leeo.jomul.monthly", yearlyID = "com.leeo.jomul.yearly"
    enum Plan: CaseIterable { case lifetime, yearly, monthly
        var id: String { switch self { case .lifetime: Store.productID; case .yearly: Store.yearlyID; case .monthly: Store.monthlyID } }
    }
    /// 요금제가 처음 들어간 빌드 번호. 이보다 앞선 빌드로 처음 받은 사람은 창단 가족이다(지웠다 다시 깔아도).
    /// ⚠️ 요금제 없는 빌드가 이 번호 이상으로 나가면 안 된다. 배포할 때 실제 빌드 번호와 맞는지 본다.
    static let firstPaidBuild = 3.0
    /// 이웃 마을마다 늘 무료인 장난감 하나:
    /// 장난감 방·아기 방·배움 마당·만들기 공방·물과 바람·돌봄 마을·놀이 마당·별밤 마을·소꿉 마을·장난감 가게·악기 마을
    static let free: Set<String> = ["shapes", "peekaboo", "whosound", "drawing", "bubbles", "doctor", "seek", "fireworks", "icecream", "pullduck", "choir"]

    /// 온 마을이 열려 있다(샀거나 창단 가족)
    @Published private(set) var owned: Bool
    @Published private(set) var founder: Bool
    /// 스토어가 알려 준 값(그 나라 돈으로). 아직 못 받았으면 nil
    @Published private(set) var price: String?
    /// 구독 값(그 나라 돈으로)
    @Published private(set) var prices: [Plan: String] = [:]
    /// 지금 구독 중이면 끝나는 날(자동 갱신이면 다음 결제일)
    @Published private(set) var subUntil: Date?
    @Published private(set) var busy = false
    @Published var failed = false
    private var products: [String: Product] = [:]
    private var updates: Task<Void, Never>?
    private let d = UserDefaults.standard

    private init() {
        let d = UserDefaults.standard
        // 창단 가족: 이 버전을 처음 켠 순간에 전에 놀던 흔적이 있으면. 한 번 정하면 바뀌지 않는다.
        if d.object(forKey: "jomul-founder") == nil {
            let before = ["jomul-xp", "jomul-stage", "jomul-seen", "jomul-trips", "jomul-played", "jomul-muted"].contains { d.object(forKey: $0) != nil }
            d.set(before, forKey: "jomul-founder")
        }
        founder = d.bool(forKey: "jomul-founder")
        let until = (d.object(forKey: "jomul-sub-until") as? Date).flatMap { $0 > Date() ? $0 : nil }
        subUntil = until
        owned = d.bool(forKey: "jomul-founder") || d.bool(forKey: "jomul-all") || until != nil
        // (확인용) JOMUL_OWNED=0|1 로 잠긴 모습·열린 모습을 본다, JOMUL_PRICE 로 값이 온 것처럼.
        // JOMUL_OWNED=buy 는 개발 빌드에서도 출시판처럼(잠긴 채로 스토어에 물어) — 샌드박스에서 사 볼 때
        let env = ProcessInfo.processInfo.environment
        let look = env["JOMUL_OWNED"]
        #if DEBUG
        // 개발 빌드(Xcode 로 깐 것)는 온 마을이 그냥 열려 있다. 기기에 적어 두지는 않는다.
        if look == nil { founder = true; owned = true }
        #endif
        if let look, look != "buy" { founder = false; owned = look == "1" }
        price = env["JOMUL_PRICE"]
        guard look == nil || look == "buy" else { return }
        updates = Task { [weak self] in
            for await _ in Transaction.updates { await self?.refresh() }   // 다른 기기에서 샀거나 환불됐을 때
        }
        Task { await refresh() }
    }

    func locked(_ p: Play) -> Bool { !owned && !Self.free.contains(p.id) }
    /// 사면 열리는 장난감 수
    var lockedCount: Int { Plays.all.filter { !Self.free.contains($0.id) }.count }

    /// 값과 권한을 스토어에서 다시 읽는다. 산 것은 기기에 적어 두고(인터넷이 없어도 열려 있게), 환불이 확인됐을 때만 내린다.
    @MainActor func refresh() async {
        if products.count < Plan.allCases.count, let ps = try? await Product.products(for: Plan.allCases.map(\.id)) {
            for p in ps { products[p.id] = p }
            price = products[Self.productID]?.displayPrice
            prices = Dictionary(uniqueKeysWithValues: Plan.allCases.compactMap { pl in products[pl.id].map { (pl, $0.displayPrice) } })
        }
        var has = false, until: Date?
        for await r in Transaction.currentEntitlements {
            guard case .verified(let t) = r, t.revocationDate == nil else { continue }
            if t.productID == Self.productID { has = true }
            if [Self.monthlyID, Self.yearlyID].contains(t.productID), let e = t.expirationDate, e > Date() { until = max(until ?? e, e) }
        }
        subscribed(until)
        if has { bought(true) } else if d.bool(forKey: "jomul-all") {
            for await r in Transaction.all {
                if case .verified(let t) = r, t.productID == Self.productID, t.revocationDate != nil { bought(false) }
            }
        }
        // 회원 카드: 실제로 산 것만 적는다(창단 가족 · 개발 빌드의 열림은 산 게 아니다). 온 마을 열기는 한 칸이라 Pro 다.
        if has || until != nil {
            LeeoCelebration.shared.noteOwned(tierID: "pro", tierName: "Pro", justNow: false)
        } else {
            LeeoMembership.shared.notePlan(id: nil, name: nil)
        }
        // 지웠다 다시 깐 창단 가족: 처음 받은 빌드가 요금제보다 앞이면(심사·시험 환경은 늘 1.0 이라 빼고 본다)
        if !founder, let r = try? await AppTransaction.shared, case .verified(let app) = r, app.environment == .production,
           let first = Double(app.originalAppVersion), first < Self.firstPaidBuild {
            d.set(true, forKey: "jomul-founder")
            founder = true; owned = true
        }
    }

    @MainActor private func bought(_ on: Bool) {
        d.set(on, forKey: "jomul-all")
        owned = founder || on || subUntil != nil
    }

    /// 구독이 끝나는 날을 적는다(인터넷이 없어도 그날까지는 열려 있게). nil 이면 구독이 없다.
    @MainActor private func subscribed(_ until: Date?) {
        d.set(until, forKey: "jomul-sub-until")
        subUntil = until
        owned = founder || d.bool(forKey: "jomul-all") || until != nil
    }

    /// 산다. 끝까지 사면 true
    @MainActor func buy(_ plan: Plan = .lifetime) async -> Bool {
        if products[plan.id] == nil { await refresh() }
        guard let product = products[plan.id], !busy else { failed = products[plan.id] == nil; return false }
        busy = true; failed = false
        defer { busy = false }
        do {
            if case .success(let v) = try await product.purchase(), case .verified(let t) = v {
                await t.finish()
                if plan == .lifetime { bought(true) } else { await refresh() }
                LeeoCelebration.shared.noteOwned(tierID: "pro", tierName: "Pro", justNow: true)
                return true
            }
        } catch { failed = true }
        return false
    }

    @MainActor func restore() async {
        busy = true; defer { busy = false }
        try? await AppStore.sync()
        await refresh()
    }
}

/// 아이가 갖고 싶어 한 장난감: 선물 상자를 누른 횟수와, 수레를 타고 놀러 와서 놀아 본 장난감. 기기에만 남는다.
final class Wishes: ObservableObject {
    static let shared = Wishes()
    /// 장난감(Play.id)마다 선물 상자를 누른 횟수
    @Published private(set) var counts: [String: Int]
    /// 놀러 와서 놀아 본 장난감과 그날(Seasons.day)
    private var guests: [String: Int]
    private let d = UserDefaults.standard

    private init() {
        counts = d.dictionary(forKey: "jomul-wishes") as? [String: Int] ?? [:]
        guests = d.dictionary(forKey: "jomul-guests") as? [String: Int] ?? [:]
        // (확인용) JOMUL_GUEST=<id> : 그 장난감이 어제 놀러 왔던 것처럼, JOMUL_WISHES=1 : 조른 기록이 있는 것처럼
        let env = ProcessInfo.processInfo.environment
        if let g = env["JOMUL_GUEST"] { guests = [g: Seasons.day - 1] }
        if env["JOMUL_WISHES"] != nil { counts = ["salon": 4, "pizza": 3, "fishing": 1] }
    }

    /// 선물 상자를 눌렀다
    func want(_ p: Play) {
        counts[p.id, default: 0] += 1
        d.set(counts, forKey: "jomul-wishes")
    }
    /// 오늘 놀러 온 장난감과 놀았다
    func hosted(_ p: Play) {
        guests[p.id] = Seasons.day
        d.set(guests, forKey: "jomul-guests")
    }
    /// 저번에 놀러 왔던 장난감: 오늘보다 앞선 날 가운데 가장 최근에 놀아 본, 아직 잠긴 장난감
    var past: Play? {
        let today = Seasons.day
        return guests.filter { $0.value < today }.sorted { $0.value != $1.value ? $0.value > $1.value : $0.key < $1.key }
            .lazy.compactMap { Plays.find($0.key)?.play }.first { Store.shared.locked($0) }
    }

    /// 많이 조른 차례대로
    var ranked: [(play: Play, village: String, count: Int)] {
        counts.sorted { $0.value != $1.value ? $0.value > $1.value : $0.key < $1.key }.compactMap { id, n in
            Plays.find(id).map { ($0.play, $0.village, n) }
        }
    }
}

extension Plays {
    /// 그 이름표(id)의 장난감과 그것이 있는 마을
    static func find(_ id: String) -> (play: Play, village: String)? {
        for v in villages { if let p = v.all.first(where: { $0.id == id }) { return (p, v.name) } }
        return nil
    }
}

/// 선물 포장: 잠긴 장난감은 자물쇠가 아니라 리본을 두른 선물로 보인다.
enum Gift {
    private static let band = Color(hex: 0xe8604a), bow = Color(hex: 0xf28b78)

    /// 잠긴 장난감: 선물 매듭과, 오른쪽 아래의 금빛 자물쇠. 장난감이 무엇인지는 그대로 보인다.
    static func locked(_ g: GraphicsContext, _ t: Double) {
        ribbon(g, t)
        lock(g, 80, 82, 1)
    }

    /// 자물쇠(가운데 x, y, 크기 k). 아이콘 칸 기준으로 지름 40쯤
    static func lock(_ g: GraphicsContext, _ x: Double, _ y: Double, _ k: Double) {
        let gold = Color(hex: 0xf5c93a), deep = Color(hex: 0xc8952a), ink = Color(hex: 0x3a2f2a)
        // 흰 테두리 동그라미 위에 얹어 어느 그림 위에서도 보이게
        g.fill(ellipsePath(x, y + 2 * k, 21 * k, 21 * k), with: .color(.black.opacity(0.18)))
        g.fill(ellipsePath(x, y, 21 * k, 21 * k), with: .color(Color(hex: 0xfffaf0)))
        var shackle = Path()
        shackle.addArc(center: CGPoint(x: x, y: y - 3 * k), radius: 7.5 * k, startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false)
        shackle.move(to: CGPoint(x: x - 7.5 * k, y: y - 3 * k)); shackle.addLine(to: CGPoint(x: x - 7.5 * k, y: y + 1 * k))
        shackle.move(to: CGPoint(x: x + 7.5 * k, y: y - 3 * k)); shackle.addLine(to: CGPoint(x: x + 7.5 * k, y: y + 1 * k))
        g.stroke(shackle, with: .color(Color(hex: 0x9aa3ab)), style: StrokeStyle(lineWidth: 3.6 * k, lineCap: .round))
        let body = Path(roundedRect: CGRect(x: x - 11 * k, y: y - 1 * k, width: 22 * k, height: 17 * k), cornerRadius: 4 * k)
        g.fill(body.offsetBy(dx: 0, dy: 1.5 * k), with: .color(deep))
        g.fill(body, with: .color(gold))
        g.fill(ellipsePath(x, y + 6 * k, 2.6 * k, 2.6 * k), with: .color(ink))
        g.fill(Path(roundedRect: CGRect(x: x - 1.1 * k, y: y + 6 * k, width: 2.2 * k, height: 6 * k), cornerRadius: 1.1 * k), with: .color(ink))
    }

    /// 아이콘 칸(0…100) 위에 선물 매듭을 얹는다. 장난감이 무엇인지는 그대로 보인다.
    static func ribbon(_ g: GraphicsContext, _ t: Double) {
        // 매듭에서 늘어진 두 가닥
        for dx in [-1.0, 1.0] {
            var tail = Path(); tail.move(to: CGPoint(x: 50, y: 12))
            tail.addQuadCurve(to: CGPoint(x: 50 + dx * 13, y: 34 + sin(t * 2.2 + dx) * 1.5), control: CGPoint(x: 50 + dx * 12, y: 16))
            g.stroke(tail, with: .color(band), style: StrokeStyle(lineWidth: 5.5, lineCap: .round))
        }
        knot(g, 50, 10, 1.25, t)
    }

    private static func knot(_ g: GraphicsContext, _ x: Double, _ y: Double, _ k: Double, _ t: Double) {
        let w = sin(t * 2.2) * 0.08
        g.fill(ellipsePath(x - 11 * k, y - 2 * k, 11 * k, 7 * k, -0.45 - w), with: .color(bow))
        g.fill(ellipsePath(x + 11 * k, y - 2 * k, 11 * k, 7 * k, 0.45 + w), with: .color(bow))
        g.fill(ellipsePath(x, y, 5.5 * k, 5.5 * k), with: .color(band))
    }

    /// 선물 상자에서 고개를 내민 장난감(100×100)
    static func box(_ g: GraphicsContext, _ t: Double, _ play: Play) {
        var toy = g
        toy.translateBy(x: 19, y: 2 + sin(t * 2) * 1.5); toy.scaleBy(x: 0.62, y: 0.62)
        play.icon(toy, t)
        g.fill(Path(roundedRect: CGRect(x: 16, y: 56, width: 68, height: 38), cornerRadius: 6), with: .color(Color(hex: 0xf5c93a)))
        g.fill(Path(roundedRect: CGRect(x: 12, y: 50, width: 76, height: 13), cornerRadius: 5), with: .color(Color(hex: 0xf8d866)))
        g.fill(Path(CGRect(x: 44, y: 50, width: 12, height: 44)), with: .color(band))
        knot(g, 50, 50, 0.8, t)
    }

    /// 풍선에 매달려 떠 있는 선물(100×100): 저번에 놀러 왔던 장난감
    static func balloon(_ g: GraphicsContext, _ t: Double, _ play: Play) {
        let sway = sin(t * 1.3) * 2
        var line = Path(); line.move(to: CGPoint(x: 70 + sway, y: 34)); line.addQuadCurve(to: CGPoint(x: 62, y: 58), control: CGPoint(x: 62 + sway, y: 46))
        g.stroke(line, with: .color(.ink.opacity(0.55)), lineWidth: 1.4)
        g.fill(ellipsePath(70 + sway, 18, 14, 17), with: .color(Color(hex: 0x4fa3dc)))
        g.fill(ellipsePath(65 + sway, 12, 4, 6, -0.4), with: .color(.white.opacity(0.45)))
        var hang = g
        hang.translateBy(x: 14, y: 30 + sin(t * 1.3 + 1) * 1.5); hang.scaleBy(x: 0.68, y: 0.68)
        box(hang, t, play)
    }
}

/// 조르는 그림: 아이가 선물 상자를 눌렀을 때. 글 없이 그림만 — 상자 속 장난감과, 어른을 데려오라는 단추.
/// 어른 단추를 누르면 부모 확인을 지나 결제 화면으로 간다. 다른 곳을 누르면 닫힌다.
struct WishCard: View {
    let play: Play
    var onParent: () -> Void
    var onClose: () -> Void
    @State private var pulse = false

    var body: some View {
        ZStack {
            Rectangle().fill(.ultraThinMaterial).overlay(Color.ink.opacity(0.5)).ignoresSafeArea().contentShape(Rectangle()).onTapGesture { S.tick(2); onClose() }
                .accessibilityLabel(Text("닫기")).accessibilityAddTraits(.isButton)
            VStack(spacing: 22) {
                TimelineView(.animation(minimumInterval: 1 / 30)) { tl in
                    Canvas { ctx, size in
                        var g = ctx; g.scaleBy(x: size.width / 100, y: size.height / 100)
                        Gift.box(g, tl.date.timeIntervalSinceReferenceDate, play)
                    }
                }
                .frame(width: 210, height: 210)
                .accessibilityLabel(LocalizedStringKey(play.name))
                Button { S.wood(262, 0.5); onParent() } label: {
                    Image(systemName: "figure.and.child.holdinghands").font(.system(size: 40, weight: .semibold)).frame(width: 104, height: 104)
                }
                .buttonStyle(WoodStyle(radius: 52, lip: 6))
                .scaleEffect(pulse ? 1.08 : 1)
                .accessibilityLabel(Text("엄마 아빠랑 같이 열어요"))
            }
            .padding(30)
            .background(RoundedRectangle(cornerRadius: 36, style: .continuous).fill(Color.cream).shadow(color: .black.opacity(0.25), radius: 18, y: 8))
        }
        .onAppear {
            withAnimation(.easeInOut(duration: 0.8).repeatForever(autoreverses: true)) { pulse = true }
            Say.it(ko: "엄마 아빠랑 같이 열어 볼까?", en: "Shall we open it with a grown-up?")
        }
    }
}

/// 결제 화면(부모 확인을 지나서 온다): 아이가 방금 조른 장난감, 그동안 갖고 싶어 한 것들, 무엇이 열리는지, 값.
struct Shop: View {
    /// 아이가 방금 누른 선물(부모님 화면에서 왔으면 nil)
    let wished: Play?
    /// 닫힐 때. 샀으면 true
    var onDone: (Bool) -> Void
    @ObservedObject private var store = Store.shared
    @ObservedObject private var wishes = Wishes.shared

    var body: some View {
        ParentCard {
            Text("온 마을 열기").font(Theme.display(26)).foregroundColor(.ink).accessibilityAddTraits(.isHeader)
                .leeoStagger(0)   // 컷의 호흡: 제목 → 아이가 조른 장난감 → 무엇이 열리는지. 값과 단추는 늦추지 않는다
            if let p = wished {
                VStack(spacing: 6) {
                    ToyFace(play: p, size: 84)
                    Text(LocalizedStringKey(p.name)).font(Theme.display(20)).foregroundColor(.ink)
                    Text("아이가 방금 더 하고 싶어 했어요").font(.subheadline).foregroundColor(.ink.opacity(0.75))
                }
                .leeoStagger(1)
            }
            WishList(skip: wished?.id).leeoStagger(2)
            VStack(alignment: .leading, spacing: 8) {
                point("gift.fill", "이웃 마을의 장난감 \(store.lockedCount)가지와 앞으로 생기는 마을까지 전부 열려요.")
                point("checkmark.seal.fill", "평생권은 한 번만 사면 끝이에요. 다시 결제하지 않아요.")
                point("person.3.fill", "가족 공유로 온 가족이 함께 써요.")
            }
            .leeoStagger(3)
            if !store.owned {   // 회원 카드에서 다시 열었으면 더 팔 것이 없다
                Button { buy(.lifetime) } label: {
                    VStack(spacing: 2) {
                        if store.busy { ProgressView() }
                        else if let price = store.price { Text("평생권 \(price)") }
                        else { Text("평생권으로 열기") }
                        Text("가장 이득이에요").font(.footnote.weight(.semibold)).opacity(0.75)
                    }
                    .font(Theme.display(22)).frame(maxWidth: .infinity, minHeight: 64)
                }
                .buttonStyle(WoodStyle(radius: 18, lip: 6))
                .disabled(store.busy)
                .leeoShake(trigger: store.failed, when: store.failed)   // 결제를 마치지 못하면 살짝 흔든다
                // 구독 값이 스토어에서 오기 전에는 구독 단추를 보이지 않는다(빈 값 단추를 누르게 하지 않게)
                if store.subUntil == nil, store.prices[.yearly] != nil, store.prices[.monthly] != nil {
                    HStack(spacing: 10) {
                        plan(.yearly, "1년", store.prices[.yearly])
                        plan(.monthly, "1달", store.prices[.monthly])
                    }
                    .disabled(store.busy)
                    Text("구독은 기간이 끝나기 24시간 전까지 끄지 않으면 같은 값으로 저절로 이어져요. App Store 계정 설정에서 언제든 끌 수 있어요.")
                        .font(.caption).foregroundColor(.ink.opacity(0.6)).multilineTextAlignment(.center)
                    HStack(spacing: 16) {
                        Link("이용약관", destination: URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!)
                        Link("개인정보처리방침", destination: URL(string: String(localized: "https://m1zz.github.io/Jomul/privacy.html"))!)
                    }
                    .font(.caption.weight(.semibold)).foregroundColor(.ink.opacity(0.7))
                }
            }
            if store.failed {
                Text("결제를 마치지 못했어요. 인터넷 연결을 확인하고 다시 눌러 주세요.").font(.footnote).foregroundColor(.coral).multilineTextAlignment(.center)
            }
            HStack {
                Button { Task { await store.restore(); if store.owned { onDone(true) } } } label: {
                    Text("구매 복원").font(.body.weight(.semibold)).foregroundColor(.ink.opacity(0.7)).frame(maxWidth: .infinity, minHeight: 44)
                }
                Button { S.tick(2); onDone(false) } label: {
                    Text("닫기").font(.body.weight(.semibold)).foregroundColor(.ink.opacity(0.7)).frame(maxWidth: .infinity, minHeight: 44)
                }
            }
        }
    }

    private func buy(_ p: Store.Plan) {
        Task { if await store.buy(p) { S.glass(PENTA[4], 0.5); S.glass(PENTA[7], 0.5); onDone(true) } }
    }

    /// 구독 단추: 기간과 값
    private func plan(_ p: Store.Plan, _ term: LocalizedStringKey, _ price: String?) -> some View {
        Button { buy(p) } label: {
            VStack(spacing: 2) {
                Text(term).font(.subheadline.weight(.semibold)).opacity(0.75)
                Text(price ?? "—").font(Theme.display(17))
            }
            .frame(maxWidth: .infinity, minHeight: 52)
        }
        .buttonStyle(WoodStyle(radius: 14, lip: 4))
        .accessibilityLabel(Text(term) + Text(" ") + Text(price ?? ""))
    }

    private func point(_ icon: String, _ text: LocalizedStringKey) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Image(systemName: icon).foregroundColor(.sage).frame(width: 24)
            Text(text).font(.subheadline).foregroundColor(.ink).frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

/// 아이가 갖고 싶어 한 장난감(선물 상자를 누른 횟수). 결제 화면과 부모님 화면에 함께 쓴다.
struct WishList: View {
    var skip: String? = nil
    @ObservedObject private var wishes = Wishes.shared

    var body: some View {
        let all = wishes.ranked.filter { $0.play.id != skip && Store.shared.locked($0.play) }.prefix(5)
        if !all.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Text("아이가 갖고 싶어 한 장난감").font(.subheadline.weight(.semibold)).foregroundColor(.ink.opacity(0.75))
                ForEach(Array(all), id: \.play.id) { w in
                    HStack(spacing: 10) {
                        ToyFace(play: w.play, size: 40)
                        Text(LocalizedStringKey(w.play.name)).font(.subheadline.weight(.semibold)).foregroundColor(.ink)
                        Text(LocalizedStringKey(w.village)).font(.caption).foregroundColor(.ink.opacity(0.6))
                        Spacer(minLength: 4)
                        Text("\(w.count)번").font(.subheadline.weight(.semibold)).foregroundColor(.ink).monospacedDigit()
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

/// 장난감 그림 한 칸(마을에 놓이는 그 그림)
struct ToyFace: View {
    let play: Play
    let size: CGFloat
    var body: some View {
        Canvas { ctx, sz in
            var g = ctx; g.scaleBy(x: sz.width / 100, y: sz.height / 100)
            play.icon(g, 0)
        }
        .frame(width: size, height: size).accessibilityHidden(true)
    }
}

// MARK: - 회원 카드 화면에 넘길 지금 요금제 (→ LeeoPlanLink)

extension LeeoPlan {
    /// 결제 화면의 줄과 같은 말. 한 칸이라 늘 Pro 다.
    static var wholeVillage: LeeoPlan {
        LeeoPlan(id: "pro", name: "Pro", summary: String(localized: "온 마을이 열려 있어요."), features: [
            .init(icon: "gift.fill", title: String(localized: "이웃 마을의 장난감 \(Store.shared.lockedCount)가지와 앞으로 생기는 마을까지 전부 열려요.")),
            .init(icon: "person.3.fill", title: String(localized: "가족 공유로 온 가족이 함께 써요.")),
        ])
    }
}

/// 회원 카드의 '요금제 보기'. 결제 화면은 닫기를 주인에게 맡기므로, 시트로 띄울 때는 여기서 닫는다.
struct ShopSheet: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View { Shop(wished: nil) { _ in dismiss() } }
}
