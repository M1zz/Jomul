import SwiftUI

/// 놀이 하나. 이웃 마을의 놀이터마다 하나씩 놓인다. 놀이마다 손놀림이 다르다(그림만 바꾼 같은 놀이를 두지 않는다).
struct Play {
    let id: String
    let name: String                                 // String Catalog 열쇠(한국어)
    let hint: String                                 // 무엇을 하는 놀이인지 한 문장(String Catalog 열쇠)
    let make: () -> any ToyModel
    let icon: (GraphicsContext, Double) -> Void      // 마을에 놓이는 그림: 100×100 칸, 시간 t
}

/// 이웃 마을: 놀이의 갈래별로 묶는다
struct PlayVillage {
    let name: String
    let sky: (UInt32, UInt32), ground: (UInt32, UInt32)
    var night = false
    let decor: [K], fliers: [K]
    let plays: [Play]
    /// 마을 가운데 건물: 들어가서 식구들과 노는 인형의 집(HouseKit.swift, Houses/). 아직 없는 마을은 그림만 서 있다.
    var house: Play? = nil
    /// 그 건물이 마을 그림(VillageArt*.swift)에서 몇 번 mark인지. 마을마다 가운데 건물은 mark(0)이다.
    var landmark = 0
    /// 다른 파일에서 만든 마을에 건물을 단다
    func housed(_ p: Play, landmark: Int = 0) -> PlayVillage { var v = self; v.house = p; v.landmark = landmark; return v }
}

/// 지금 열려 있는 놀이를 담는 그릇(RootView는 이것 하나만 안다)
final class PlayBox: ObservableObject, ToyModel {
    private(set) var play: Play?
    private var model: (any ToyModel)?
    func load(_ p: Play) { play = p; model = p.make() }
    func unload() { model = nil }
    func tick(_ date: Date, _ size: CGSize) {
        if model == nil, let id = ProcessInfo.processInfo.environment["JOMUL_PLAY"], let p = Plays.all.first(where: { $0.id == id }) { load(p) }   // (확인용)
        model?.tick(date, size)
    }
    func draw(_ ctx: GraphicsContext) { model?.draw(ctx) }
    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) { model?.touch(id, phase, p) }
}

/// 내 장난감: 아이가 오래 논 이웃 마을 장난감 셋이 우리 집 마당에 나와 있다. 앱을 열면 바로 손이 닿는다.
/// 아이가 고르지 않는다(두세 살은 "담기"를 못 한다). 논 시간(Played)으로 저절로 정해진다.
/// 자리는 바뀌지 않는다: 한 번 놓인 장난감은 그 자리에 있고, 더 오래 논 장난감이 생겼을 때만 가장 덜 논 하나가 바뀐다.
/// 제 마을에서도 사라지지 않는다. 잠긴 장난감은 놓지 않는다(조르게 만드는 자리가 아니다).
final class Mine: ObservableObject {
    static let shared = Mine()
    static let room = 3
    /// 이만큼(초)은 놀아야 내 장난감이 된다. 한 번 눌러 본 것은 올라오지 않는다.
    static let enough = 60
    /// 자리마다 놓인 장난감(Play.id). 빈 자리는 ""
    @Published private(set) var ids: [String]
    private init() {
        ids = UserDefaults.standard.stringArray(forKey: "jomul-mine") ?? []
        // (확인용) JOMUL_MINE=pizza,bubbles,doctor 로 마당에 놓고 시작
        if let m = ProcessInfo.processInfo.environment["JOMUL_MINE"] { ids = m.split(separator: ",").map(String.init) }
        ids = Array((ids + Array(repeating: "", count: Self.room)).prefix(Self.room))
    }
    /// 마당에 나와 있는 장난감(자리 번호와 함께). 지금 열려 있는 것만.
    var toys: [(slot: Int, play: Play)] {
        ids.enumerated().compactMap { i, id in Plays.all.first { $0.id == id }.flatMap { Store.shared.locked($0) ? nil : (i, $0) } }
    }
    /// 그 장난감에서 놀고 있다(1초마다). 오래 놀았으면 마당에 자리를 잡는다.
    func played(_ p: Play) {
        let sec = Played.shared.seconds
        guard !ids.contains(p.id), !Store.shared.locked(p), let mine = sec[p.id], mine >= Self.enough else { return }
        let slot = ids.firstIndex(of: "") ?? ids.indices.min { sec[ids[$0], default: 0] < sec[ids[$1], default: 0] } ?? 0
        guard ids[slot].isEmpty || sec[ids[slot], default: 0] < mine else { return }
        ids[slot] = p.id
        UserDefaults.standard.set(ids, forKey: "jomul-mine")
    }
}

struct PlayToy: View {
    @ObservedObject var box: PlayBox
    var body: some View {
        ToyCanvas(model: box)
            .accessibilityElement()
            .accessibilityLabel(Text(LocalizedStringKey(box.play?.name ?? "")))
            .accessibilityHint(Text(LocalizedStringKey(box.play?.hint ?? "")))
    }
}

extension Play {
    static let cups = Play(id: "cups", name: "야바위", hint: "컵 아래 숨은 친구를 찾아요.", make: { GameModel(mode: 1, stage: 15) }) { g, t in
        for (i, x) in [24.0, 50, 76].enumerated() {
            let d = g.pen(x, 80 - (i == 1 ? abs(sin(t * 2)) * 14 : 0), k: 15)
            if i == 1 { g.thing(.chick, x, 80, k: 8, t: t, shadow: false) }
            d.p([(-0.78, 0), (0.78, 0), (0.56, -1.5), (-0.56, -1.5)], .coral); d.p([(-0.71, -0.45), (0.71, -0.45), (0.67, -0.72), (-0.67, -0.72)], .cream)
        }
    }
    static let seek = Play(id: "seek", name: "숨바꼭질", hint: "숨은 친구를 찾아요.", make: { GameModel(mode: 4, stage: 4) }) { g, t in
        g.thing(.squirrel, 62 + sin(t * 1.5) * 9, 80, k: 9, t: t, shadow: false)
        g.thing(.tree, 44, 82, k: 22, t: t); g.thing(.mushroom, 80, 86, k: 9, t: t)
    }
    static let world = Play(id: "world", name: "작은 세상", hint: "물건을 누르거나 옮겨 보세요.", make: { let m = DioramaModel(); m.load(Int.random(in: 0..<24)); return m }) { g, t in
        g.thing(.sandcastle, 36, 82, k: 18, t: t); g.thing(.crab, 72, 86, k: 9, t: t)
        g.thing(.balloon, 74, 40 + sin(t) * 3, k: 10, t: t, shadow: false)
    }
}

enum Plays {
    /// 마을은 풍경이 아니라 놀이 갈래로 묶는다. 같은 손놀림의 놀이는 한 번만 나온다.
    static let villages: [PlayVillage] = [
        PlayVillage(name: "장난감 방", sky: (0xfde9c4, 0xfff6e2), ground: (0xf2c98a, 0xe0b06c), decor: [.gift, .ball, .robot], fliers: [.balloon],
                    plays: [.shapes, .rings, .nest, .hammer, .beads, .jack, .top, .coinbox, .junction], house: .dollhouse),
        PlayVillage(name: "아기 방", sky: (0xf9d5dc, 0xfff0f2), ground: (0xf5b8c4, 0xe89aab), decor: [.egg, .chick, .flower], fliers: [.butterfly, .balloon],
                    plays: [.mobile, .rattle, .popup, .peekaboo, .kaleido, .dolls, .lacing, .blocks, .knock], house: .treehouse),
        PlayVillage(name: "배움 마당", sky: (0xbfe3f2, 0xeaf5fa), ground: (0xa8dfb4, 0x8fd3a0), decor: [.tree, .bus, .flower], fliers: [.bird, .cloud],
                    plays: [.whosound, .colors, .count, .words, .opposites, .body, .bus, .freeze, .mimic], house: .school),
        PlayVillage(name: "만들기 공방", sky: (0xd9d0f2, 0xf1ecfb), ground: (0xb9a6e6, 0x9a7fd0), decor: [.clock, .lantern, .cabin], fliers: [.bird],
                    plays: [.drawing, .dough, .robot, .track, .tools, .puzzle, .faces, .coloring, .paperplane], house: .tower),
        PlayVillage(name: "물과 바람", sky: (0xbfe3f2, 0xeaf5fa), ground: (0x9fd8e8, 0x6fbfd8), decor: [.palm, .shell, .windmill], fliers: [.kite, .cloud, .bird],
                    plays: [.pour, .fishing, .bubbles, .kite, .snowman, .dig, .weather, .carwash, .frogs], house: .lighthouse),
        PlayVillage(name: "돌봄 마을", sky: (0xcdeed9, 0xeefaf1), ground: (0xa8dfb4, 0x8fd3a0), decor: [.house, .tree, .flower], fliers: [.butterfly, .bee],
                    plays: [.doctor, .salon, .laundry, .fire, .post, .puppy, .sheep, .butterfly, .harvest], house: .vet),
        PlayVillage(name: "놀이 마당", sky: (0xfbe3a6, 0xfff5d6), ground: (0xf5c93a, 0xe0b02a), decor: [.tent, .swing, .slide], fliers: [.balloon, .bird],
                    plays: [.cups, .seek, .memory, .stones, .tug, .beepath, .world, .dragonfly], house: .circus),
        PlayVillage(name: "별밤 마을", sky: (0x1f2a4d, 0x3a4a80), ground: (0x4a5a94, 0x36457a), night: true, decor: [.cabin, .pine, .telescope], fliers: [.star, .comet, .lantern],
                    plays: [.goodnight, .fireworks, .stars, .flashlight, .sweetpotato], house: .observatory),
        PlayVillage(name: "소꿉 마을", sky: (0xfbd3bc, 0xfff5e8), ground: (0xf7dcb8, 0xf0c898), decor: [.stall, .cake, .icecream], fliers: [.bird],
                    plays: [.dressup, .icecream, .cutting, .pizza, .tea, .market, .pancake, .birthday, .babydoll], house: .bakery),
        N2Plays.village.housed(.toyshop),
        QiPlays.village.housed(.hall),
    ]
    /// 건물은 맨 뒤에 붙인다(다녀온 놀이를 번호로 기억하므로 앞 번호가 바뀌면 안 된다)
    static let all: [Play] = villages.flatMap { $0.plays } + villages.compactMap { $0.house }
    static func index(_ p: Play) -> Int { all.firstIndex { $0.id == p.id } ?? 0 }
}
