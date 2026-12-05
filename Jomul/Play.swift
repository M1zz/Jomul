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
                    plays: [.shapes, .rings, .nest, .hammer, .beads, .jack, .top, .coinbox]),
        PlayVillage(name: "아기 방", sky: (0xf9d5dc, 0xfff0f2), ground: (0xf5b8c4, 0xe89aab), decor: [.egg, .chick, .flower], fliers: [.butterfly, .balloon],
                    plays: [.mobile, .rattle, .popup, .peekaboo, .kaleido, .dolls, .lacing, .blocks]),
        PlayVillage(name: "배움 마당", sky: (0xbfe3f2, 0xeaf5fa), ground: (0xa8dfb4, 0x8fd3a0), decor: [.tree, .bus, .flower], fliers: [.bird, .cloud],
                    plays: [.whosound, .colors, .count, .words, .opposites, .body, .bus, .freeze]),
        PlayVillage(name: "소리 공방", sky: (0xd9d0f2, 0xf1ecfb), ground: (0xb9a6e6, 0x9a7fd0), decor: [.clock, .lantern, .cabin], fliers: [.bird],
                    plays: [.piano, .harp, .musicbox, .glasses, .drawing, .dough, .robot, .track]),
        PlayVillage(name: "물과 바람", sky: (0xbfe3f2, 0xeaf5fa), ground: (0x9fd8e8, 0x6fbfd8), decor: [.palm, .shell, .windmill], fliers: [.kite, .cloud, .bird],
                    plays: [.pour, .fishing, .bubbles, .kite, .snowman, .dig, .weather, .carwash]),
        PlayVillage(name: "돌봄 마을", sky: (0xcdeed9, 0xeefaf1), ground: (0xa8dfb4, 0x8fd3a0), decor: [.house, .tree, .flower], fliers: [.butterfly, .bee],
                    plays: [.doctor, .salon, .laundry, .fire, .post, .puppy, .sheep, .butterfly]),
        PlayVillage(name: "놀이 마당", sky: (0xfbe3a6, 0xfff5d6), ground: (0xf5c93a, 0xe0b02a), decor: [.tent, .swing, .slide], fliers: [.balloon, .bird],
                    plays: [.cups, .seek, .memory, .stones, .tug, .beepath, .world]),
        PlayVillage(name: "별밤 마을", sky: (0x1f2a4d, 0x3a4a80), ground: (0x4a5a94, 0x36457a), night: true, decor: [.cabin, .pine, .telescope], fliers: [.star, .comet, .lantern],
                    plays: [.goodnight, .fireworks, .stars, .flashlight]),
        // 아래 두 마을은 그림과 자리(아홉 곳)를 먼저 마련해 둔 것. 놀이는 임시로 채워 두었다(진짜 놀이로 바꿀 것).
        PlayVillage(name: "소꿉 마을", sky: (0xfbd3bc, 0xfff5e8), ground: (0xf7dcb8, 0xf0c898), decor: [.stall, .cake, .icecream], fliers: [.bird],
                    plays: [.world, .world, .world, .world, .world, .world, .world, .world, .world]),
        PlayVillage(name: "장난감 가게", sky: (0xb9e3ee, 0xf2fbf8), ground: (0xcfeee4, 0xb5e1d3), decor: [.gift, .robot, .ball], fliers: [.balloon],
                    plays: [.world, .world, .world, .world, .world, .world, .world, .world, .world]),
    ]
    static let all: [Play] = villages.flatMap { $0.plays }
    static func index(_ p: Play) -> Int { all.firstIndex { $0.id == p.id } ?? 0 }
}
