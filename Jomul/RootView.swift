import SwiftUI
import UIKit
import Combine

enum Toy: String, CaseIterable, Identifiable {
    case jelly, pond, garden, farm, castle        // 마을에서 바로 가는 곳
    case wood, guitar, drum, bells                // 음악회의 악기
    case scale, ramp, tilt, float, gears, click   // 작업실: 세상이 움직이는 법을 알아 가는 장난감
    case home                                     // 우리 집: 이 닦기 같은 하루의 기본
    case trip                                     // 여행지(작은 무대). 어느 곳인지는 DioramaModel이 안다
    var id: String { rawValue }
    var title: LocalizedStringKey {
        switch self {
        case .jelly: return "말랑 젤리"
        case .wood: return "통통 나무"
        case .click: return "딸깍 판"
        case .pond: return "퐁당 연못"
        case .scale: return "기우뚱 저울"
        case .ramp: return "데굴 비탈길"
        case .tilt: return "흔들 구슬판"
        case .float: return "동동 물통"
        case .guitar: return "띠링 기타"
        case .drum: return "둥둥 북"
        case .bells: return "딩동 종"
        case .gears: return "빙글 톱니"
        case .garden: return "텃밭"
        case .farm: return "냠냠 목장"
        case .castle: return "성"
        case .trip: return "여행"
        case .home: return "우리 집"
        }
    }
}

/// 세상이 자라는 정도. 처음에는 목장 하나만 가까이 보이고(0), 놀다 보면 세 곳짜리 집(1),
/// 마을(2), 언덕 위 성까지(3) 시야가 넓어진다. 장난감 안에서 논 시간과 목장에서 먹인 끼니가 경험이 된다.
final class World: ObservableObject {
    static let shared = World()
    @Published private(set) var stage: Int
    @Published private(set) var seen: Set<Int>   // 가 본 곳: 0 음악회, 1 작업실, 2 연못, 3 젤리, 4 텃밭, 5 목장, 6 성, 7 여행 표지판
    private var xp: Double
    private let goals = [40.0, 150, 330]   // 다음 단계로 넘어가는 경험(대략 초)
    private let d = UserDefaults.standard

    private init() {
        stage = clamp(d.integer(forKey: "jomul-stage"), 0, 3)
        xp = d.double(forKey: "jomul-xp")
        seen = Set(d.array(forKey: "jomul-seen") as? [Int] ?? [])
        // (확인용) JOMUL_STAGE=0…3 으로 단계를 정해서 시작, JOMUL_XP 로 경험을 채워서 시작
        let env = ProcessInfo.processInfo.environment
        if let s = Int(env["JOMUL_STAGE"] ?? "") { stage = clamp(s, 0, 3) }
        if let x = Double(env["JOMUL_XP"] ?? "") { xp = x }
    }

    func add(_ v: Double) {
        guard stage < 3 else { return }
        xp += v
        d.set(xp, forKey: "jomul-xp")
    }

    /// 다음 단계까지 얼마나 왔는지(0…1). 마을의 안개가 이만큼 미리 옅어진다.
    var progress: Double {
        guard stage < 3 else { return 1 }
        let lo = stage == 0 ? 0 : goals[stage - 1]
        return clamp((xp - lo) / (goals[stage] - lo), 0, 1)
    }

    func visit(_ spot: Int) {
        guard !seen.contains(spot) else { return }
        seen.insert(spot)
        d.set(Array(seen), forKey: "jomul-seen")
    }

    /// 처음부터 다시(목장 하나만 보이던 때로)
    func reset() {
        stage = 0; xp = 0; seen = []
        for k in ["jomul-stage", "jomul-xp", "jomul-seen"] { d.removeObject(forKey: k) }
    }

    /// 경험이 찼으면 한 단계 자란다(한 번에 한 단계씩만)
    func growIfReady() {
        guard stage < 3, xp >= goals[stage] else { return }
        stage += 1
        d.set(stage, forKey: "jomul-stage")
    }
}

/// 큰 그림 한 장(마을)에서 시작해 안으로 들어간다: 마을 → 음악회·작업실 → 악기·장난감.
/// 연못과 젤리는 마을에서 바로 열린다. 장난감은 화면 전체를 차지한다.
/// 다이나믹 아일랜드를 감싼 나무 손잡이(없는 기기는 위쪽 가운데 손잡이)를 누르면 한 단계 밖으로 나온다.
/// 가장자리 쓸기로는 나오지 않는다 — 아이가 화면 끝에서 끌며 놀다가 놀이가 닫히면 안 된다.
struct RootView: View {
    /// 스크린샷·확인용: 환경 변수 JOMUL_PLACE=concert|workshop, JOMUL_TOY=jelly|… 로 바로 그 화면에서 시작
    private static let env = ProcessInfo.processInfo.environment
    @State private var place = Place(rawValue: env["JOMUL_PLACE"] ?? "")
    @State private var placeOpen = Place(rawValue: env["JOMUL_PLACE"] ?? "") != nil
    @State private var playing = env["JOMUL_PLAY"] != nil ? Toy.trip : Toy(rawValue: env["JOMUL_TOY"] ?? "")
    @State private var isOpen = env["JOMUL_PLAY"] != nil || Toy(rawValue: env["JOMUL_TOY"] ?? "") != nil
    @AppStorage("jomul-muted") private var muted = false
    @ObservedObject private var world = World.shared
    // 단추와 제목은 잠깐 보였다가 스르르 사라진다. 그 자리를 누르면 다시 나타난다.
    @State private var shownAt = Date()
    @State private var faded = false
    private let second = Timer.publish(every: 1, on: .main, in: .common).autoconnect()
    @StateObject private var jelly = JellyModel()
    @StateObject private var pond = PondModel()
    @StateObject private var scale = ScaleModel()
    @StateObject private var ramp = RampModel()
    @StateObject private var tilt = TiltModel()
    @StateObject private var float = FloatModel()
    @StateObject private var guitar = GuitarModel()
    @StateObject private var drum = DrumModel()
    @StateObject private var bells = BellsModel()
    @StateObject private var gears = GearsModel()
    @StateObject private var garden = GardenModel()
    @StateObject private var farm = FarmModel()
    @StateObject private var castle = CastleModel()
    @StateObject private var box = PlayBox()
    /// 옆으로 쓸어 넘겨 보는 마을: 0 우리 마을, 1… 이웃 마을
    @State private var page = (Int(ProcessInfo.processInfo.environment["JOMUL_VILLAGE"] ?? "").map { Seasons.slot(of: $0) + 1 }) ?? 0
    @State private var slide: CGFloat = 0
    @State private var pinchedAt = Date.distantPast
    @ObservedObject private var trips = Trips.shared
    @ObservedObject private var parents = Parents.shared
    @ObservedObject private var store = Store.shared
    @ObservedObject private var wishes = Wishes.shared
    @ObservedObject private var mine = Mine.shared
    /// 마을 위에 뜨는 종이: 부모 확인 → 부모님 화면, 아이가 선물을 눌렀을 때의 조르는 그림 → 부모 확인 → 결제 화면
    private enum Paper { case gate, panel, wish(Play), shopGate(Play?), shop(Play?) }
    // (확인용) JOMUL_PAPER=gate|panel|shop 으로 바로 띄운다. JOMUL_WISH=<id> 는 그 장난감의 조르는 그림(shop 과 함께면 그 장난감을 조른 결제 화면)
    @State private var paper: Paper? = {
        let wished = env["JOMUL_WISH"].flatMap { Plays.find($0)?.play }
        switch env["JOMUL_PAPER"] {
        case "gate": return .gate
        case "panel": return .panel
        case "shop": return .shop(wished)
        default: return wished.map { .wish($0) }
        }
    }()
    /// 우리 마을 + 아이가 만난 이웃 마을(시즌 차례대로) + 다 만났으면 다음 시즌의 잠든 마을 한 장
    private var pages: Int { 1 + trips.open + (teaser == nil ? 0 : 1) }
    private var teaser: Int? { trips.open >= Seasons.released ? Seasons.next : nil }
    @StateObject private var routine = RoutineModel()
    @State private var beside = 0   // 마을을 넘기는 중(옆 마을이 서 있어야 하는 동안)

    var body: some View {
        GeometryReader { geo in
            let full = geo.size.width + geo.safeAreaInsets.leading + geo.safeAreaInsets.trailing
            let inVillage = !placeOpen && !isOpen
            let keep = Self.keepout(geo.safeAreaInsets)
            // 옆 마을은 넘길 때만 서 있다. 늘 세워 두면 화면을 돌릴 때 화면 밖에 있던 옆 마을이 함께 비친다
            let alone = slide == 0 && beside == 0
            ZStack {
                VillageScene(active: inVillage, stage: world.stage, seen: world.seen, progress: world.progress,
                             visitor: Seasons.visitor(reached: trips.open), onVisit: { p in
                                 if store.locked(p) { wishes.hosted(p) }   // 놀러 온 날은 마음껏 논다. 나중에 "저번에 그거"가 된다
                                 box.load(p); open(.trip)
                             }, past: store.owned ? nil : wishes.past, onPast: { wish($0) },
                             mine: mine.toys, onMine: { box.load($0); open(.trip) }) { spot in
                    switch spot {
                    case .concert: world.visit(0); enter(.concert)
                    case .workshop: world.visit(1); enter(.workshop)
                    case .pond: world.visit(2); open(.pond)
                    case .jelly: world.visit(3); open(.jelly)
                    case .garden: world.visit(4); open(.garden)
                    case .farm: world.visit(5); open(.farm)
                    case .castle: world.visit(6); open(.castle)
                    case .home: world.visit(8); open(.home)
                    }
                }
                .offset(x: -CGFloat(page) * full + slide).opacity(alone && page != 0 ? 0 : 1)
                .allowsHitTesting(inVillage && page == 0).accessibilityHidden(!inVillage || page != 0)
                ForEach([page - 1, page, page + 1].filter { $0 >= 1 && $0 < pages }, id: \.self) { p in
                    if p > trips.open, let next = teaser {
                        SeasonTeaser(village: next).offset(x: CGFloat(p - page) * full + slide).opacity(alone && p != page ? 0 : 1).accessibilityHidden(!inVillage || p != page)
                    } else {
                        OutVillageScene(index: Seasons.village(at: p - 1), active: inVillage && p == page) { p in
                            if store.locked(p) { wish(p) } else { box.load(p); Trips.shared.visit(Plays.index(p)); open(.trip) }
                        }
                            .offset(x: CGFloat(p - page) * full + slide).opacity(alone && p != page ? 0 : 1)
                            .allowsHitTesting(inVillage && p == page).accessibilityHidden(!inVillage || p != page)
                    }
                }
                pager.allowsHitTesting(inVillage).accessibilityHidden(!inVillage).opacity(inVillage ? 1 : 0)
                header(min(geo.size.width, geo.size.height), room: geo.size.width)
                    .allowsHitTesting(inVillage).accessibilityHidden(!inVillage)
                ZStack {
                    if place == .concert { ConcertScene(active: placeOpen && !isOpen) { open($0) } }
                    if place == .workshop { WorkshopScene { open($0) } }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .environment(\.playInset, keep.inset)
                .offset(x: placeOpen ? 0 : full + 40)
                .allowsHitTesting(placeOpen && !isOpen).accessibilityHidden(!placeOpen || isOpen)
                ZStack { toys(keep.inset, geo.safeAreaInsets) }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .environment(\.playInset, keep.inset)
                    .offset(x: isOpen ? 0 : full + 40)
                    .accessibilityAction(.escape) { close() }
                homeTab(insets: geo.safeAreaInsets)
                // 음악회 악기: 손잡이 끝에 합주 단추
                // 악기 마을의 악기도 마찬가지: 음악회 악단 넷이 모두 받쳐 주는 연주회가 된다
                let concert = playing == .trip && box.play.map { Self.concert.contains($0.id) } == true
                if let t = playing, Band.parts.contains(t) || concert {
                    let phone = keep.wraps, tall = keep.ori.isPortrait
                    BandChip(toy: concert ? nil : t, long: phone ? (keep.cut >= 51 ? 204 : 262) : 76, thick: phone ? keep.cut + 2 : 44,
                             vertical: phone && !tall, leading: keep.ori == .landscapeRight, wraps: phone, faded: faded, reveal: reveal)
                        .opacity(isOpen ? 1 : 0).allowsHitTesting(isOpen)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)   // 무엇이 넘쳐도 화면이 옆으로 밀리지 않게
            // 마을에서 옆으로 쓸면 이웃 마을로 넘어간다. 화면 어디서 시작해도(놀이터 그림 위에서도) 되도록
            // 창에 직접 붙인 인식기로 받는다. 쓸기로 인정되면 눌리던 단추는 취소된다.
            // 화면이 도는 동안에는 그림이 화면을 다 덮지 못한다. 그 자리가 하얗게 비지 않게 창 바탕을 마을의 땅 빛깔로 둔다
            .background(PageSwipe(enabled: inVillage && paper == nil,
                                  ground: page >= 1 && page <= trips.open ? VillageArt.ground(Seasons.village(at: page - 1)) : 0xf6ead2,
                                  onChange: { dx in
                                      guard Date().timeIntervalSince(pinchedAt) > 0.5 else { return }
                                      let edge = (dx > 0 && page == 0) || (dx < 0 && page == pages - 1)
                                      slide = edge ? dx * 0.25 : dx
                                  },
                                  onEnd: { dx, v in
                                      let go = Date().timeIntervalSince(pinchedAt) > 0.5
                                      let to = !go ? 0 : (dx < -full * 0.18 || v < -500) ? 1 : (dx > full * 0.18 || v > 500) ? -1 : 0
                                      let next = clamp(page + to, 0, pages - 1)
                                      if next != page { S.wood(to > 0 ? 262 : 196, 0.5); Haptic.buzz(5) }
                                      stand()   // 제자리로 돌아갈 때도 옆 마을이 끝까지 보인다
                                      withAnimation(.spring(response: 0.32, dampingFraction: 0.86)) { page = next; slide = 0 }
                                  }))
            .simultaneousGesture(MagnificationGesture().onChanged { _ in pinchedAt = Date() }, including: inVillage ? .all : .subviews)
        }
        .onReceive(second) { _ in
            if isOpen {
                world.add(1)   // 장난감 안에서 논 시간이 경험이 된다
                // 어느 장난감에서 놀았는지도 적어 둔다(부모님 화면의 "아이가 좋아한 장난감")
                if let t = playing, let key = t == .trip ? box.play?.id : "toy-" + t.rawValue { Played.shared.tick(key) }
                if playing == .trip, let p = box.play { mine.played(p) }   // 오래 논 장난감은 우리 집 마당에 자리를 잡는다
            }
            if !faded, Date().timeIntervalSince(shownAt) > 6, !UIAccessibility.isVoiceOverRunning {
                withAnimation(.easeInOut(duration: 1.2)) { faded = true }
            }
        }
        .onChange(of: isOpen) { reveal(); tuneIn() }
        .onChange(of: placeOpen) { reveal(); tuneIn() }
        .onChange(of: page) { reveal(); tuneIn() }
        .onChange(of: world.stage) { reveal() }
        .onChange(of: parents.openAll) { page = min(page, pages - 1) }
        .onChange(of: page) { stand() }
        .overlay {
            switch paper {
            case .gate: ParentGate(onPass: { close(paper: .panel) }, onClose: { close(paper: nil) })
            case .panel: ParentPanel(onShop: { close(paper: .shop(nil)) }, onOpen: { go($0) }) { close(paper: nil) }
            case .wish(let p): WishCard(play: p, onParent: { close(paper: .shopGate(p)) }, onClose: { close(paper: nil) })
            case .shopGate(let p): ParentGate(onPass: { close(paper: .shop(p)) }, onClose: { close(paper: nil) })
            case .shop(let p): Shop(wished: p) { bought in
                close(paper: nil)
            }
            case nil: EmptyView()
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .onAppear {
            S.muted = muted
            tuneIn()
            growSoon()   // 지난번에 장난감 안에서 앱을 닫았더라도, 찬 경험만큼 넓어진다
            // (확인용) JOMUL_LANDSCAPE=1 이면 가로로 돌려서 시작, 2 면 돌렸다가 되돌린다
            // (확인용) JOMUL_BAND=1 이면 악기 화면에서 합주를 켠 채로 시작
            if Self.env["JOMUL_BAND"] != nil, let t = playing, Band.parts.contains(t) { Band.shared.start(t) }
            if let turn = Self.env["JOMUL_LANDSCAPE"], let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene {
                // 2 면 잠시 뒤에 가로로 돌렸다가 다시 세로로 돌린다(도는 모습을 찍을 때). 3 이면 반대쪽 가로로
                let wait = turn == "1" ? 0 : 3.0, side: UIInterfaceOrientation = turn == "3" ? .landscapeLeft : .landscapeRight
                let go: (UIInterfaceOrientation) -> Void = { o in
                    if Turn.own { Turn.shared.face(o) }
                    else { scene.requestGeometryUpdate(.iOS(interfaceOrientations: o == .portrait ? .portrait : o == .landscapeLeft ? .landscapeLeft : .landscapeRight)) }
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + wait) { go(side) }
                if turn != "1" { DispatchQueue.main.asyncAfter(deadline: .now() + 6) { go(.portrait) } }
            }
        }
        .defersSystemGestures(on: isOpen ? .all : [])   // 놀이 중에는 화면 끝에서 끌어도 시스템 손짓이 바로 나오지 않는다
    }

    /// 마을이 넘어가는 동안만 옆 마을을 세워 둔다
    private func stand() {
        beside += 1
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { beside -= 1 }
    }

    /// 악기를 연주하거나 노래·목소리를 듣는 놀이: 배경음악이 쉰다
    private static let listening: Set<String> = ["piano", "harp", "musicbox", "glasses", "hammer", "choir", "violin", "shakers", "accordion", "ocarina",
                                                 "mobile", "jack", "rattle", "freeze", "goodnight", "birthday", "phone", "whosound", "words", "count", "hall"]
    /// 악기를 연주하는 놀이: 합주 단추가 붙는다. 악기 마을의 악기 말고도, 다른 마을에 떨어져 있는 악기(망치 실로폰, 종 모빌, 딸랑이, 깜짝 상자의 손잡이 노래)도
    /// 혼자 연주하는 곳 없이 음악회 넷이 받쳐 준다
    private static let concert = Set(QiPlays.all.map { $0.id }).union(["hammer", "mobile", "rattle", "jack"])
    /// 지금 있는 곳의 배경음악으로 바꾼다(악기를 연주하는 곳에서는 쉰다)
    private func tuneIn() {
        // 이웃 마을의 가락은 마을 번호(Plays.villages)를 따른다. 잠든 다음 시즌 마을에서는 쉰다.
        var key: String? = page == 0 ? "village" : (page > trips.open ? nil : "trip-\(Seasons.village(at: page - 1))")
        if isOpen, let t = playing {
            if Band.parts.contains(t) { key = nil }
            else if t == .trip {
                let id = box.play?.id ?? ""
                let home = Plays.villages.firstIndex { v in v.plays.contains { $0.id == id } || v.house?.id == id } ?? 0   // 놀러 온 놀이도 제 마을의 가락으로
                key = Self.listening.contains(id) ? nil : "trip-\(home)"
            }
            else { key = t.rawValue }
        } else if placeOpen, let p = place {
            switch p {
            case .concert: key = nil
            case .workshop: key = "workshop"
            }
        }
        Ambience.shared.play(key)
    }

    /// 옆 마을로 넘어간다
    private func turn(_ d: Int) {
        let to = clamp(page + d, 0, pages - 1)
        guard to != page else { return }
        S.wood(d > 0 ? 262 : 196, 0.5); Haptic.buzz(5)
        withAnimation(.spring(response: 0.32, dampingFraction: 0.86)) { page = to }
    }

    /// 마을 넘기기: 양옆 화살표와 아래 점(지금 몇 번째 마을인지)
    private var pager: some View {
        ZStack {
            HStack {
                if page > 0 {
                    Button { turn(-1) } label: { Image(systemName: "chevron.left").font(.title3.weight(.bold)).frame(width: 46, height: 46) }
                        .buttonStyle(WoodStyle(radius: 23, lip: 4)).accessibilityLabel(Text("이전 마을")).tumbling()
                }
                Spacer()
                if page < pages - 1 {
                    Button { turn(1) } label: { Image(systemName: "chevron.right").font(.title3.weight(.bold)).frame(width: 46, height: 46) }
                        .buttonStyle(WoodStyle(radius: 23, lip: 4)).accessibilityLabel(Text("다음 마을")).tumbling()
                }
            }
            .padding(.horizontal, 10)
            .opacity(faded ? 0.45 : 1)
            VStack {
                Spacer()
                HStack(spacing: 7) {
                    ForEach(0..<pages, id: \.self) { i in
                        Circle().fill(Color.ink.opacity(i == page ? 0.65 : 0.22)).frame(width: i == page ? 9 : 6, height: i == page ? 9 : 6)
                    }
                }
                .padding(.bottom, 6)
            }
            .allowsHitTesting(false).accessibilityHidden(true)
        }
    }

    /// 아이가 잠긴 장난감을 눌렀다: 누를 때마다 "엄마 아빠랑 같이 열어요" 그림을 띄운다(소리만 나고 아무 일도 없으면 고장 난 줄 안다).
    private func wish(_ p: Play) {
        wishes.want(p)
        S.wood(262, 0.5)
        withAnimation(.easeOut(duration: 0.2)) { paper = .wish(p) }
    }

    /// 부모님 화면에서 고른 장난감으로 바로 간다. 잠긴 놀이는 여는 화면으로
    private func go(_ pick: ParentPanel.Pick) {
        switch pick {
        case .toy(let t): close(paper: nil); open(t)
        case .play(let p):
            if store.locked(p) { close(paper: .shop(p)); return }
            close(paper: nil); box.load(p); open(.trip)
        }
    }

    private func close(paper next: Paper?) {
        withAnimation(.easeOut(duration: 0.2)) { paper = next }
        reveal()
    }

    /// 사라졌던 단추와 제목을 다시 보여 준다
    private func reveal() {
        shownAt = Date()
        if faded { withAnimation(.easeOut(duration: 0.25)) { faded = false } }
    }

    private func enter(_ p: Place) {
        S.wood(196, 0.6)
        place = p
        withAnimation(.easeOut(duration: 0.28)) { placeOpen = true }
    }

    private func open(_ t: Toy) {
        S.wood(196, 0.6)
        if t == .jelly { jelly.shuffle() }   // 올 때마다 새 말랑이들
        playing = t
        withAnimation(.easeOut(duration: 0.28)) { isOpen = true }
    }

    /// 한 단계 밖으로: 장난감 → (음악회·작업실) → 마을
    private func close() {
        if isOpen {
            S.tick(2)
            Band.shared.stop()
            withAnimation(.easeOut(duration: 0.25)) { isOpen = false }
            // 다 밀려 나간 뒤에 내려놓는다(젤리·연못은 그때 멈춘다)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { if !isOpen { playing = nil } }
            growSoon()
        } else if placeOpen {
            S.tick(2)
            withAnimation(.easeOut(duration: 0.25)) { placeOpen = false }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { if !placeOpen { place = nil } }
            growSoon()
        }
    }

    /// 마을로 돌아와 한숨 돌렸을 때, 경험이 찼으면 세상이 한 단계 넓어진다
    private func growSoon() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.55) { if !isOpen, !placeOpen { world.growIfReady() } }
    }

    // MARK: 장난감(화면 전체)

    @ViewBuilder
    private func toys(_ keep: EdgeInsets, _ safe: EdgeInsets) -> some View {
        // 실로폰과 딸깍 판은 상태(켜 둔 불, 다이얼)가 남도록 늘 살려 둔다
        WoodToy()
            .ignoresSafeArea()   // 그림을 화면 끝까지 칠한다(손잡이 자리는 놀이 칸 여백으로 비킨다)
            .opacity(playing == .wood ? 1 : 0).allowsHitTesting(playing == .wood).accessibilityHidden(playing != .wood)
        ClickToy()
            .ignoresSafeArea()
            .opacity(playing == .click ? 1 : 0).allowsHitTesting(playing == .click).accessibilityHidden(playing != .click)
        if playing == .jelly { JellyToy(model: jelly).ignoresSafeArea() }
        if playing == .pond { PondToy(model: pond).ignoresSafeArea() }
        if playing == .scale { ScaleToy(model: scale).ignoresSafeArea() }
        if playing == .ramp { RampToy(model: ramp).ignoresSafeArea() }
        if playing == .tilt { TiltToy(model: tilt).ignoresSafeArea() }
        if playing == .float { FloatToy(model: float).ignoresSafeArea() }
        if playing == .guitar { GuitarToy(model: guitar).ignoresSafeArea() }
        if playing == .drum { DrumToy(model: drum).ignoresSafeArea() }
        if playing == .bells { BellsToy(model: bells).ignoresSafeArea() }
        if playing == .gears { GearsToy(model: gears).ignoresSafeArea() }
        if playing == .garden { GardenToy(model: garden).ignoresSafeArea() }
        if playing == .farm { FarmToy(model: farm).ignoresSafeArea() }
        if playing == .castle { CastleToy(model: castle).ignoresSafeArea() }
        if playing == .trip { PlayToy(box: box).ignoresSafeArea() }
        if playing == .home { RoutineToy(model: routine).ignoresSafeArea() }
    }

    /// 홈으로 가는 나무 손잡이.
    /// 다이나믹 아일랜드(노치)가 있는 아이폰에서는 그 둘레를 감싸서, 아일랜드를 누르듯 누르면 된다.
    /// 그런 게 없는 기기(아이패드 등)에서는 위쪽 가운데에 작은 손잡이가 내려와 있다.
    private func homeTab(insets ins: EdgeInsets) -> some View {
        let k = Self.keepout(ins)
        let ori = k.ori, cut = k.cut, wraps = k.wraps
        let long: CGFloat = cut >= 51 ? 204 : 262, thick = cut + 2
        return GeometryReader { g in
            Group {
                if wraps, ori.isPortrait {
                    tabFace(width: long, height: thick, vertical: false, centered: false)
                        .position(x: g.size.width / 2, y: thick / 2 - 4)
                } else if wraps {
                    tabFace(width: thick, height: long, vertical: true, centered: false)
                        .position(x: ori == .landscapeRight ? thick / 2 - 4 : g.size.width - thick / 2 + 4, y: g.size.height / 2)
                } else {
                    tabFace(width: 76, height: 42, vertical: false, centered: true)
                        .position(x: g.size.width / 2, y: 14)
                }
            }
            .opacity(isOpen || placeOpen ? (faded ? 0.28 : 1) : 0)   // 집으로 가는 길이라 흐릿하게는 남긴다
        }
        .ignoresSafeArea()
        .allowsHitTesting(isOpen || placeOpen)
    }

    /// 손잡이가 놓이는 자리와, 장난감이 화면 끝·손잡이를 비키려고 들여야 하는 여백(화면 전체 기준)
    private static func keepout(_ ins: EdgeInsets) -> (inset: EdgeInsets, ori: UIInterfaceOrientation, cut: CGFloat, wraps: Bool) {
        let ori = Turn.now
        let cut = ori.isPortrait ? ins.top : max(ins.leading, ins.trailing)
        let wraps = UIDevice.current.userInterfaceIdiom == .phone && cut >= 44
        // 네 가장자리 모두 세이프 에리어에서 조금 더 안쪽: 둥근 모서리·홈 막대·노치에 장난감이 걸리지 않는다
        let m: CGFloat = 12
        var e = EdgeInsets(top: ins.top + m, leading: ins.leading + m, bottom: ins.bottom + m, trailing: ins.trailing + m)
        // 손잡이가 놓인 쪽은 손잡이만큼 더 비킨다
        if !wraps { e.top = max(e.top, 44 + m) }
        else if ori.isPortrait { e.top = max(e.top, cut + 6 + m) }
        else if ori == .landscapeRight { e.leading = max(e.leading, cut + 6 + m) }
        else { e.trailing = max(e.trailing, cut + 6 + m) }
        return (e, ori, cut, wraps)
    }

    private func tabFace(width: CGFloat, height: CGFloat, vertical: Bool, centered: Bool) -> some View {
        let icon = Image(systemName: "house.fill").font(.body.weight(.bold)).foregroundColor(.ink.opacity(0.8))
        return Group {
            if centered { icon.padding(.top, 6) }
            else if vertical { VStack { icon; Spacer(minLength: 0) }.padding(.top, 13) }
            else { HStack { icon; Spacer(minLength: 0) }.padding(.leading, 11).padding(.top, 4) }
        }
        .frame(width: width, height: height)
        .woodBlock(radius: min(width, height) / 2, lip: 3)
        .contentShape(Rectangle().inset(by: -8))
        .onTapGesture { close() }
        .accessibilityElement()
        .accessibilityLabel("장난감 고르기")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { close() }
    }

    // MARK: 마을 위에 얹는 제목·소리 단추

    private func header(_ vmin: CGFloat, room: CGFloat) -> some View {
        HStack(alignment: .top, spacing: 12) {
            // 제목은 단추 둘 옆에 남는 자리에 맞춘다(영어처럼 이름이 길면 블록이 작아진다). 넘치면 화면 전체가 옆으로 밀린다
            title(clamp(vmin * 0.075, 24, 46), fit: room - 32 - 12 * 3 - 46 * 2)
            Spacer(minLength: 0)
            parentButton.tumbling()
            muteButton.tumbling()
        }
        .opacity(faded ? 0 : 1)
        .overlay { if faded { Color.clear.contentShape(Rectangle()).onTapGesture { reveal() } } }   // 사라진 자리를 누르면 먼저 나타나기만 한다
        .padding(.horizontal, 16).padding(.top, 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    /// 글자마다 하나씩, 칠한 글자가 찍힌 나무 블록
    private func title(_ base: CGFloat, fit: CGFloat) -> some View {
        let name = String(localized: "조물조물")
        let n = CGFloat(name.count)
        // 블록 하나가 size×1.3, 사이가 size×0.14 → 모두 fit 안에 들어가는 가장 큰 size
        let size = max(10, min(name.count > 5 ? max(base * 0.6, 17) : base, fit / (n * 1.3 + (n - 1) * 0.14)))
        let paints: [Color] = [.coral, Color(hex: 0x4f8298), Color(hex: 0x5f8050), Color(hex: 0x7a6496)]
        let tilt: [Double] = [-4, 3, -2, 4, -3, 2]
        return HStack(spacing: size * 0.14) {
            ForEach(Array(name.enumerated()), id: \.offset) { i, ch in
                if ch == " " {
                    Color.clear.frame(width: size * 0.3, height: 1)
                } else {
                    Text(String(ch))
                        .font(Theme.display(size))
                        .foregroundColor(paints[i % paints.count])
                        .frame(width: size * 1.3, height: size * 1.3)
                        .woodBlock(radius: size * 0.22, lip: max(3, size * 0.1))
                        .rotationEffect(.degrees(tilt[i % tilt.count]))
                        .offset(y: i % 2 == 0 ? -2 : 2)
                        .tumbling()
                }
            }
        }
        .fixedSize()
        // 제목을 4초 꾹 누르면 세상이 처음(목장 하나)으로 돌아간다. 모은 선물은 그대로.
        .onLongPressGesture(minimumDuration: 4) {
            world.reset(); farm.restart(); Trips.shared.reset(); page = 0
            S.thock(); S.glass(PENTA[0], 0.5); Haptic.buzz(12)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("조물조물"))
        .accessibilityAddTraits(.isHeader)
    }

    /// 부모님 화면으로: 부모 확인을 먼저 지난다
    private var parentButton: some View {
        Button {
            reveal(); S.tick(2)
            withAnimation(.easeOut(duration: 0.2)) { paper = .gate }
        } label: {
            Image(systemName: "figure.and.child.holdinghands")
                .font(.title3.weight(.semibold))
                .frame(width: 50, height: 50)
        }
        .buttonStyle(WoodStyle(radius: 25, lip: 4))
        .accessibilityLabel(Text("부모님 화면"))
    }

    /// 소리 켜기·끄기: 글자 없는 둥근 나무 단추
    private var muteButton: some View {
        Button {
            reveal()
            muted.toggle()
            S.muted = muted
            if !muted { S.pop() }
        } label: {
            Image(systemName: muted ? "speaker.slash.fill" : "speaker.wave.2.fill")
                .font(.title3.weight(.semibold))
                .frame(width: 50, height: 50)
        }
        .buttonStyle(WoodStyle(radius: 25, lip: 4, dim: muted))
        .accessibilityLabel(muted ? Text("소리 꺼짐") : Text("소리 켜짐"))
    }
}

extension View {
    /// 결이 보이고 모서리를 굴린 나무 토막. 아래로 두께(lip)가 보인다.
    func woodBlock(radius: CGFloat, lip: CGFloat, tone: Color = .maple, pressed: Bool = false) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        return self
            .background(shape.fill(tone).grain(Tex.woodH, opacity: 0.38)
                .overlay(LinearGradient(colors: [.white.opacity(0.28), .clear, Color(hex: 0x4a2d12, opacity: 0.1)], startPoint: .top, endPoint: .bottom))
                .clipShape(shape)
                .overlay(shape.strokeBorder(Color.white.opacity(0.35), lineWidth: 1.5)))
            .offset(y: pressed ? lip * 0.65 : 0)
            .background(shape.fill(Color(hex: 0xb58a58)).grain(Tex.woodH, opacity: 0.5).clipShape(shape).offset(y: lip)
                .shadow(color: Color(hex: 0x4a2d12, opacity: 0.35), radius: pressed ? 2 : 6, y: pressed ? 1 : 5))
    }
}

/// 누르면 살짝 내려앉는 나무 단추
struct WoodStyle: ButtonStyle {
    var radius: CGFloat = 18
    var lip: CGFloat = 6
    var dim = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundColor(.ink.opacity(dim ? 0.45 : 1))
            .woodBlock(radius: radius, lip: lip, tone: dim ? Color(hex: 0xdcc9a6) : .maple, pressed: configuration.isPressed)
            .animation(.easeOut(duration: 0.08), value: configuration.isPressed)
    }
}

/// 선반 단추에 올리는 작은 그림(40×40 눈금)
struct ToyIcon: View {
    let toy: Toy

    var body: some View {
        Canvas { ctx, size in
            var g = ctx
            g.scaleBy(x: size.width / 40, y: size.height / 40)
            func rr(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ r: Double) -> Path {
                Path(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerRadius: r)
            }
            switch toy {
            case .jelly:
                g.fill(ellipsePath(20, 23, 15, 13), with: .color(.coral))
                g.fill(ellipsePath(14, 17, 5, 3, -25 * .pi / 180), with: .color(.white.opacity(0.45)))
                g.fill(ellipsePath(15, 25, 2, 2), with: .color(.ink))
                g.fill(ellipsePath(25, 25, 2, 2), with: .color(.ink))
            case .wood:
                g.fill(rr(4, 5, 7, 30, 3), with: .color(Color(hex: 0xc9644f)))
                g.fill(rr(13, 8, 7, 24, 3), with: .color(Color(hex: 0xdba63f)))
                g.fill(rr(22, 11, 7, 18, 3), with: .color(Color(hex: 0x4fb8a0)))
                g.fill(rr(31, 14, 6, 12, 3), with: .color(Color(hex: 0x6f8fb8)))
            case .click:
                g.fill(rr(5, 8, 13, 24, 4), with: .color(.walnut))
                g.fill(rr(7.5, 10.5, 8, 19, 3), with: .color(.cream))
                g.fill(ellipsePath(28, 20, 9, 9), with: .color(.beech))
                g.fill(rr(26.8, 12.5, 2.4, 7, 1.2), with: .color(.ink))
            case .pond:
                g.fill(ellipsePath(20, 20, 16, 16), with: .color(Color(hex: 0x5fb0dc)))
                g.stroke(ellipsePath(20, 20, 10, 10), with: .color(.white.opacity(0.7)), lineWidth: 2)
                g.stroke(ellipsePath(20, 20, 4, 4), with: .color(.white), lineWidth: 2)
            case .guitar:
                g.fill(ellipsePath(16, 26, 11, 9), with: .color(.beech))
                g.fill(rr(22, 12, 15, 4, 2).applying(CGAffineTransform(rotationAngle: -0.5)), with: .color(.walnut))
            case .drum:
                g.fill(rr(8, 16, 24, 18, 5), with: .color(.coral))
                g.fill(ellipsePath(20, 16, 12, 4), with: .color(.cream))
            case .bells:
                g.fill(rr(4, 8, 32, 4, 2), with: .color(.walnut))
                g.fill(ellipsePath(13, 22, 7, 8), with: .color(.coral)); g.fill(ellipsePath(28, 20, 5.5, 6.5), with: .color(.mustard))
            case .garden:
                g.fill(ellipsePath(20, 33, 15, 4), with: .color(Color(hex: 0xa57c50)))
                g.fill(rr(19, 14, 2, 19, 1), with: .color(Color(hex: 0x4fa873)))
                g.fill(ellipsePath(20, 12, 7, 7), with: .color(.coral)); g.fill(ellipsePath(20, 12, 2.6, 2.6), with: .color(.walnut))
            case .farm:
                g.fill(ellipsePath(20, 22, 6, 13, 0.5), with: .color(Color(hex: 0xf28a3a)))
                g.fill(ellipsePath(27, 9, 3, 6, 0.9), with: .color(Color(hex: 0x5fbf7a)))
            case .castle:
                g.fill(rr(9, 16, 22, 20, 2), with: .color(Color(hex: 0xe3d8c4)))
                g.fill(rr(4, 10, 8, 26, 2), with: .color(Color(hex: 0xd6c9b0))); g.fill(rr(28, 10, 8, 26, 2), with: .color(Color(hex: 0xd6c9b0)))
                g.fill(rr(16, 26, 8, 10, 4), with: .color(.walnut))
                g.fill(ellipsePath(8, 9, 5, 3), with: .color(.coral)); g.fill(ellipsePath(32, 9, 5, 3), with: .color(.coral))
            case .home:
                g.fill(rr(9, 18, 22, 17, 2), with: .color(.cream)); g.fill(rr(17, 25, 6, 10, 2), with: .color(.walnut))
                var roof = Path(); roof.move(to: CGPoint(x: 5, y: 19)); roof.addLine(to: CGPoint(x: 20, y: 6)); roof.addLine(to: CGPoint(x: 35, y: 19)); roof.closeSubpath()
                g.fill(roof, with: .color(.sky))
            case .trip:
                g.fill(rr(18.5, 8, 3, 28, 1.5), with: .color(.walnut))
                g.fill(rr(8, 9, 20, 7, 2), with: .color(.coral)); g.fill(rr(14, 19, 20, 7, 2), with: .color(.sky))
            case .gears:
                for (cx, cy, r, n, col) in [(15.0, 23.0, 9.5, 10, Color.mustard), (29.5, 13.5, 6.0, 7, Color.coral)] {
                    for t in 0..<n {
                        let a = Double(t) / Double(n) * TAU
                        g.fill(ellipsePath(cx + cos(a) * (r + 1.2), cy + sin(a) * (r + 1.2), 2, 2), with: .color(col))
                    }
                    g.fill(ellipsePath(cx, cy, r, r), with: .color(col))
                    g.fill(ellipsePath(cx, cy, r * 0.3, r * 0.3), with: .color(.walnut))
                }
            case .scale:
                g.fill(rr(18.5, 12, 3, 22, 1.5), with: .color(.walnut))
                g.fill(rr(12, 32, 16, 4, 2), with: .color(.walnut))
                var beam = g
                beam.translateBy(x: 20, y: 13); beam.rotate(by: .degrees(14))
                beam.fill(rr(-17, -2, 34, 4, 2), with: .color(.beech))
                g.fill(rr(1, 4, 8, 8, 2), with: .color(.sage))
                g.fill(ellipsePath(34, 13, 4.5, 4.5), with: .color(Color(hex: 0x50555b)))
            case .ramp:
                var w = Path()
                w.move(to: CGPoint(x: 4, y: 34)); w.addLine(to: CGPoint(x: 4, y: 14)); w.addLine(to: CGPoint(x: 36, y: 34)); w.closeSubpath()
                g.fill(w, with: .color(.beech))
                g.fill(ellipsePath(15, 13.5, 6, 6), with: .color(.coral))
            case .tilt:
                var tray = g
                tray.translateBy(x: 20, y: 20); tray.rotate(by: .degrees(-10))
                tray.fill(rr(-16, -13, 32, 26, 5), with: .color(.walnut))
                tray.fill(rr(-13, -10, 26, 20, 3), with: .color(.maple))
                tray.fill(ellipsePath(-6, 3, 5, 5), with: .color(Color(hex: 0x50555b)))
                tray.fill(ellipsePath(4, 5, 4, 4), with: .color(.coral))
                tray.fill(ellipsePath(7, -4, 3, 3), with: .color(.mustard))
            case .float:
                g.fill(rr(11, 12, 10, 10, 2.5), with: .color(.beech))
                g.fill(ellipsePath(28, 30, 4, 4), with: .color(Color(hex: 0x50555b)))
                g.fill(rr(4, 18, 32, 18, 4), with: .color(Color(hex: 0x5fb0dc, opacity: 0.75)))
            }
        }
        .accessibilityHidden(true)
    }
}
