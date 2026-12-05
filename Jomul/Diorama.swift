import SwiftUI
import QuartzCore

/// 여행지 — 마을 밖의 작은 무대들. 무대마다 하늘·땅과 물건 몇 개가 놓여 있고,
/// 물건은 누르면 저마다 반응하고(뛰고, 켜지고, 뿜고, 돌고) 집어서 옮길 수 있다.
/// 새 무대는 아래 목록에 한 줄을 더하면 된다.
struct Stage {
    let name: String                       // String Catalog 열쇠(한국어)
    let sky: (UInt32, UInt32)
    let ground: (UInt32, UInt32)            // 땅 윗선, 땅
    var mode = 0                            // 0 뭍, 1 바닷속, 2 우주
    var weather = 0                         // 0 없음, 1 눈, 2 거품, 3 비, 4 꽃잎
    var night = false
    let props: [Put]
}
struct Put { let kind: K; let x: Double, y: Double, size: Double }
private func P(_ k: K, _ x: Double, _ y: Double, _ s: Double = 1) -> Put { Put(kind: k, x: x, y: y, size: s) }

enum Stages {
    /// 손으로 놓은 24곳 뒤에, 주제별로 엮어 낸 곳들이 이어진다
    static let all: [Stage] = crafted + woven

    /// 위계: 성(왕국 지도) → 마을 → 집(무대) → 놀이. 마을마다 집이 네댓 채씩 있다.
    struct Village { let name: String; let homes: Range<Int> }
    static let villages: [Village] = {
        var out: [Village] = [], at = 0
        for n in ["바닷가 마을", "숲 마을", "눈 마을", "시내 마을", "하늘 마을", "우주 마을"] { out.append(Village(name: n, homes: at..<at + 4)); at += 4 }
        let titles = ["사막 마을", "공룡 마을", "섬 마을", "우리 동네", "과자 마을", "로봇 마을", "유령 마을", "시골 마을", "바닷속 마을", "겨울 마을", "별나라 마을", "깊은 숲 마을"]
        for (i, th) in themes.enumerated() { out.append(Village(name: titles[i], homes: at..<at + th.places.count)); at += th.places.count }
        return out
    }()

    /// 주제: 이름마다 한 곳. 그 이름에 꼭 있어야 하는 것(must)을 먼저 놓고, 나머지는 주제 꾸러미에서 채운다(늘 같은 결과).
    private struct Theme {
        let places: [(String, [K])]
        let sky: (UInt32, UInt32), ground: (UInt32, UInt32)
        var mode = 0, weather = 0, night = false
        let land: [K], air: [K]
    }
    private static let tall: Set<K> = [.tree, .pine, .palm, .house, .windmill, .lighthouse, .cabin, .stall, .igloo, .tent, .rocket, .clock, .cactus, .slide, .swing, .oven, .bus, .volcano, .cave]
    /// 이름에 따라 땅 빛깔이 달라지는 곳
    private static let soil: [String: (UInt32, UInt32)] = ["붉은 별": (0xd98a6c, 0xc9785c), "얼음 별": (0xdff0f5, 0xc9e3ec), "외계 정원": (0xb49ccc, 0x9b7fb8), "가을 들판": (0xd9b86a, 0xc9a85a), "오아시스": (0xe8d09a, 0xdcc088)]
    private static let themes: [Theme] = [
        Theme(places: [("선인장 사막", [.cactus, .cactus, .cactus]), ("오아시스", [.pond, .palm, .palm]), ("사막의 밤", [.tent, .fire, .cactus]), ("모래 언덕", [.rock, .cactus, .snail]), ("사막 캠프", [.tent, .tent, .fire, .flag]), ("거북이 길", [.turtle, .turtle, .turtle])],
              sky: (0xf2d9a8, 0xf7ecd0), ground: (0xe8c88a, 0xdcb878), land: [.cactus, .rock, .turtle, .snail, .flag], air: [.bird, .cloud, .balloon]),
        Theme(places: [("공룡 들판", [.dino, .dino, .flower]), ("공룡 숲", [.dino, .tree, .pine, .palm]), ("화산 아래", [.volcano, .dino, .rock]), ("공룡 둥지", [.egg, .egg, .dino, .egg]), ("아기 공룡", [.dino, .egg, .mushroom]), ("공룡의 밤", [.dino, .fire, .volcano])],
              sky: (0xcfe3c8, 0xf7ecd0), ground: (0x8fd39a, 0x8ab072), land: [.palm, .rock, .mushroom, .tree, .turtle], air: [.bird, .cloud, .butterfly]),
        Theme(places: [("야자수 섬", [.palm, .palm, .palm]), ("거북이 해변", [.turtle, .turtle, .palm]), ("조개 해변", [.shell, .shell, .shell, .starfish]), ("노을 섬", [.palm, .boat, .crab]), ("보물 섬", [.chest, .palm, .flag]), ("섬의 밤", [.palm, .fire, .tent])],
              sky: (0xbfe3ea, 0xf4ecdc), ground: (0xf0dcae, 0xe8cf9a), land: [.crab, .shell, .sandcastle, .starfish, .umbrella, .ball], air: [.bird, .cloud, .kite]),
        Theme(places: [("우리 동네", [.house, .house, .tree]), ("버스 정류장", [.bus, .clock, .flag]), ("자동차 길", [.car, .car, .bus]), ("골목길", [.house, .house, .lantern, .duck]), ("저녁 동네", [.house, .house, .lantern]), ("공항 옆", [.plane, .plane, .flag, .car]), ("꽃집 앞", [.stall, .flower, .flower, .flower])],
              sky: (0xcde2df, 0xf4ecdc), ground: (0xb8b0a0, 0xa8a090), land: [.tree, .car, .flower, .duck, .clock, .ball], air: [.cloud, .bird, .balloon]),
        Theme(places: [("과자 나라", [.icecream, .donut, .cake]), ("아이스크림 언덕", [.icecream, .icecream, .icecream]), ("도넛 마을", [.donut, .donut, .house]), ("생일 잔치", [.cake, .gift, .gift, .balloon]), ("선물 가게", [.stall, .gift, .gift, .gift]), ("달콤한 밤", [.cake, .lantern, .icecream])],
              sky: (0xf7d9e0, 0xfbf1dc), ground: (0xf4c9d2, 0xf0b8c4), land: [.mushroom, .bread, .donut, .pumpkin, .icecream], air: [.cloud, .rainbow, .star]),
        Theme(places: [("로봇 공장", [.robot, .robot, .oven]), ("로봇 놀이터", [.robot, .swing, .slide]), ("발명가의 방", [.robot, .telescope, .clock, .rocket]), ("로봇의 밤", [.robot, .robot, .lantern]), ("시계탑", [.clock, .clock, .clock, .robot])],
              sky: (0xcfd9e0, 0xeef0ea), ground: (0xb0b8bc, 0x9fa8ae), land: [.rover, .flag, .car, .ball, .robot], air: [.ufo, .star, .plane]),
        Theme(places: [("꼬마 유령 숲", [.ghost, .ghost, .ghost, .pine]), ("호박 밭", [.pumpkin, .pumpkin, .pumpkin, .pumpkin]), ("부엉이 숲", [.owl, .owl, .tree, .pine]), ("등불 축제", [.lantern, .lantern, .lantern, .stall]), ("달빛 오두막", [.cabin, .owl, .fire])],
              sky: (0x2a2550, 0x6a5a8a), ground: (0x5a6a5a, 0x4a5a4c), night: true, land: [.pine, .mushroom, .pumpkin, .tree, .tent], air: [.ghost, .star, .lantern]),
        Theme(places: [("양 떼 언덕", [.sheep, .sheep, .sheep]), ("병아리 마당", [.chick, .chick, .chick, .house]), ("과수원", [.tree, .tree, .tree]), ("가을 들판", [.pumpkin, .windmill, .sheep]), ("풍차 마을", [.windmill, .house, .house]), ("시골 저녁", [.house, .sheep, .lantern])],
              sky: (0xbfdde0, 0xf7e9c8), ground: (0xa8c88a, 0x98b87a), land: [.flower, .chick, .duck, .hive, .pumpkin, .sheep], air: [.bird, .cloud, .butterfly]),
        Theme(places: [("산호 정원", [.coral, .coral, .coral, .coral]), ("해파리 바다", [.jellyfish, .jellyfish, .jellyfish]), ("문어 동굴", [.cave, .octopus, .octopus]), ("거북이 바다", [.turtle, .turtle, .coral]), ("깊은 바다", [.chest, .octopus, .sub]), ("잠수함 길", [.sub, .sub, .rock])],
              sky: (0x7fc0cf, 0x3f7f9f), ground: (0xe8cf9a, 0xdcc089), mode: 1, weather: 2, land: [.shell, .starfish, .crab, .rock, .coral], air: [.fish, .jellyfish, .fish]),
        Theme(places: [("눈 오는 숲", [.pine, .pine, .pine, .deer]), ("썰매 언덕", [.sled, .sled, .snowman]), ("선물 오는 밤", [.gift, .gift, .cabin, .pine]), ("사슴 숲", [.deer, .deer, .pine]), ("얼음 마을", [.igloo, .igloo, .penguin])],
              sky: (0xcfe0ea, 0xf4f1ea), ground: (0xffffff, 0xeaf0f3), weather: 1, land: [.snowman, .penguin, .sled, .ball, .deer], air: [.cloud, .bird, .star]),
        Theme(places: [("붉은 별", [.rover, .rock, .volcano]), ("얼음 별", [.igloo, .penguin, .alien]), ("외계 정원", [.alien, .mushroom, .coral, .flower]), ("우주 정거장", [.rocket, .robot, .ufo, .flag]), ("별똥별 밤", [.comet, .comet, .telescope]), ("로켓 놀이터", [.rocket, .rocket, .slide])],
              sky: (0x0f1630, 0x3a2f60), ground: (0xc9c5bc, 0xb3afa6), mode: 2, land: [.rock, .alien, .flag, .rover, .robot], air: [.planet, .star, .ufo]),
        Theme(places: [("곰의 숲", [.bear, .bear, .hive]), ("다람쥐 나무", [.squirrel, .squirrel, .tree]), ("개구리 연못", [.pond, .frog, .frog]), ("달팽이 길", [.snail, .snail, .snail, .mushroom]), ("숲속 아침", [.deer, .bird, .flower, .tree])],
              sky: (0xcfe3c8, 0xf4ecdc), ground: (0x7fcf94, 0x5fb884), weather: 4, land: [.tree, .pine, .mushroom, .flower, .squirrel, .snail], air: [.butterfly, .bee, .cloud]),
    ]

    private static let woven: [Stage] = themes.enumerated().flatMap { ti, th in
        th.places.enumerated().map { j, place -> Stage in
            let (name, must) = place
            var seed = UInt64(ti * 131 + j * 17 + 7)
            func rnd() -> Double { seed = seed &* 6364136223846793005 &+ 1442695040888963407; return Double((seed >> 33) % 10000) / 10000 }
            let dusk = name.contains("저녁") || name.contains("노을"), night = th.night || name.contains("밤") || name.contains("달빛")
            // 꼭 있어야 하는 것 먼저, 모자라면 꾸러미에서 채운다
            var land = must.filter { !$0.floats }, air = must.filter { $0.floats }
            var n = j
            while land.count < 6 { land.append(th.land[n % th.land.count]); n += 1 }
            if night, !air.contains(.moon) { air.append(.moon) }
            while air.count < 3 { air.append(th.air[n % th.air.count]); n += 1 }
            var props: [Put] = []
            // 키 큰 것은 뒷줄에 크게, 작은 것은 앞줄에. 줄마다 고르게 벌려서 겹치지 않게 한다.
            let back = land.filter { tall.contains($0) }, front = land.filter { !tall.contains($0) }
            for (i, kd) in back.enumerated() {
                let x = 0.12 + 0.76 * (Double(i) + 0.5) / Double(back.count)
                props.append(Put(kind: kd, x: x + (rnd() - 0.5) * 0.04, y: 0.04 + rnd() * 0.12, size: (back.count > 3 ? 1.05 : back.count > 2 ? 1.2 : 1.4) + rnd() * 0.15))
            }
            for (i, kd) in front.enumerated() {
                let x = 0.1 + 0.8 * (Double(i) + 0.5) / Double(front.count)
                let big = kd == .volcano || kd == .dino || kd == .pond
                props.append(Put(kind: kd, x: x + (rnd() - 0.5) * 0.04, y: (i % 2 == 0 ? 0.5 : 0.82) + (rnd() - 0.5) * 0.12, size: (big ? 1.25 : front.count > 4 ? 0.85 : 1.0) + rnd() * 0.12))
            }
            for (i, kd) in air.enumerated() {
                let x = 0.12 + 0.76 * (Double(i) + 0.5) / Double(air.count)
                props.append(Put(kind: kd, x: x + (rnd() - 0.5) * 0.06, y: (i % 2 == 0 ? 0.22 : 0.5) + (rnd() - 0.5) * 0.12, size: 0.75 + rnd() * 0.3))
            }
            let sky: (UInt32, UInt32) = th.mode == 0 ? (night ? (0x1f2a4d, 0x4a4f7a) : dusk ? (0x8d8fbb, 0xf2b48a) : th.sky) : th.sky
            var ground = soil[name] ?? th.ground
            if night, th.mode == 0, !th.night { ground = (0x6a7a6a, 0x5a6a5c) }
            return Stage(name: name, sky: sky, ground: ground, mode: th.mode, weather: th.weather, night: night || dusk, props: props)
        }
    }

    /// 지역: 바닷가, 숲, 눈 나라, 시내, 하늘, 우주 — 지역마다 네 곳
    private static let crafted: [Stage] = [
        Stage(name: "모래사장", sky: (0xbfe3ea, 0xf4ecdc), ground: (0xf0dcae, 0xe8cf9a),
              props: [P(.sandcastle, 0.3, 0.25, 1.4), P(.umbrella, 0.76, 0.2, 1.3), P(.crab, 0.62, 0.7), P(.shell, 0.2, 0.8, 0.8), P(.ball, 0.45, 0.55, 0.9), P(.starfish, 0.84, 0.82, 0.8), P(.bird, 0.3, 0.3, 0.8), P(.cloud, 0.72, 0.2)]),
        Stage(name: "등대 바다", sky: (0x9fd0de, 0xf7dcc0), ground: (0x8fc4d0, 0x6faebf),
              props: [P(.lighthouse, 0.22, 0.12, 1.6), P(.rock, 0.2, 0.2, 1.6), P(.boat, 0.66, 0.4, 1.2), P(.whale, 0.5, 0.82, 1.2), P(.bird, 0.55, 0.25, 0.8), P(.bird, 0.8, 0.42, 0.7), P(.cloud, 0.7, 0.16)]),
        Stage(name: "바닷속", sky: (0x7fc0cf, 0x3f7f9f), ground: (0xe8cf9a, 0xdcc089), mode: 1, weather: 2,
              props: [P(.coral, 0.18, 0.3, 1.3), P(.coral, 0.85, 0.5, 1.1), P(.octopus, 0.62, 0.4, 1.1), P(.shell, 0.38, 0.6, 0.8), P(.starfish, 0.75, 0.9, 0.7), P(.fish, 0.25, 0.3), P(.fish, 0.7, 0.2, 0.8), P(.jellyfish, 0.45, 0.5), P(.sub, 0.72, 0.62, 1.2)]),
        Stage(name: "항구", sky: (0xcde2df, 0xf4ecdc), ground: (0x8fc4d0, 0x6faebf),
              props: [P(.boat, 0.25, 0.3, 1.3), P(.boat, 0.72, 0.55, 1.0), P(.duck, 0.5, 0.75, 0.8), P(.duck, 0.62, 0.9, 0.6), P(.rock, 0.9, 0.2, 1.3), P(.flag, 0.9, 0.12, 1.1), P(.bird, 0.4, 0.3, 0.8), P(.balloon, 0.7, 0.25, 0.9)]),

        Stage(name: "버섯 숲", sky: (0xcfe3c8, 0xf4ecdc), ground: (0x7fcf94, 0x5fb884),
              props: [P(.pine, 0.1, 0.1, 1.7), P(.tree, 0.88, 0.12, 1.6), P(.mushroom, 0.3, 0.5, 1.2), P(.mushroom, 0.48, 0.7, 0.8), P(.mushroom, 0.7, 0.5, 1.0), P(.snail, 0.6, 0.9, 0.8), P(.squirrel, 0.82, 0.7, 0.9), P(.butterfly, 0.5, 0.5, 0.7)]),
        Stage(name: "캠핑장", sky: (0x1f2a4d, 0x4a4f7a), ground: (0x5f8060, 0x4f7052), night: true,
              props: [P(.pine, 0.08, 0.1, 1.8), P(.pine, 0.92, 0.15, 1.5), P(.tent, 0.3, 0.3, 1.4), P(.fire, 0.6, 0.6, 1.1), P(.owl, 0.86, 0.6, 0.9), P(.bear, 0.75, 0.8, 0.9), P(.moon, 0.75, 0.25, 1.1), P(.star, 0.3, 0.3, 0.6), P(.star, 0.5, 0.15, 0.5)]),
        Stage(name: "개울가", sky: (0xcde2df, 0xf4ecdc), ground: (0x9fd0d6, 0x5fb0dc),
              props: [P(.tree, 0.12, 0.08, 1.6), P(.rock, 0.3, 0.4, 1.2), P(.frog, 0.3, 0.3, 0.9), P(.duck, 0.6, 0.55), P(.duck, 0.74, 0.7, 0.7), P(.frog, 0.82, 0.3, 0.8), P(.flower, 0.92, 0.12, 1.1), P(.butterfly, 0.6, 0.4, 0.7), P(.snail, 0.5, 0.9, 0.7)]),
        Stage(name: "꿀벌 꽃밭", sky: (0xbfdde0, 0xf7e9c8), ground: (0x8fd39a, 0x7fcf94), weather: 4,
              props: [P(.tree, 0.15, 0.1, 1.7), P(.hive, 0.2, 0.52, 0.9), P(.flower, 0.4, 0.4, 1.1), P(.flower, 0.55, 0.7, 1.0), P(.flower, 0.72, 0.4, 1.2), P(.flower, 0.88, 0.75, 0.9), P(.bear, 0.3, 0.8, 0.9), P(.bee, 0.5, 0.55, 0.6), P(.bee, 0.68, 0.35, 0.5), P(.butterfly, 0.85, 0.5, 0.7)]),

        Stage(name: "눈사람 언덕", sky: (0xcfe0ea, 0xf4f1ea), ground: (0xffffff, 0xeef3f5), weather: 1,
              props: [P(.pine, 0.1, 0.1, 1.7), P(.pine, 0.9, 0.2, 1.4), P(.snowman, 0.35, 0.4, 1.3), P(.sled, 0.68, 0.6, 1.1), P(.ball, 0.5, 0.85, 0.6), P(.deer, 0.82, 0.45), P(.cloud, 0.3, 0.2), P(.bird, 0.7, 0.3, 0.7)]),
        Stage(name: "얼음 호수", sky: (0xbfdde8, 0xeaf3f5), ground: (0xdff0f5, 0xc9e3ec),
              props: [P(.igloo, 0.24, 0.15, 1.4), P(.penguin, 0.5, 0.4), P(.penguin, 0.64, 0.55, 0.8), P(.penguin, 0.78, 0.4, 0.9), P(.sled, 0.4, 0.85, 0.8), P(.rock, 0.9, 0.75, 0.9), P(.flag, 0.1, 0.5, 0.9), P(.cloud, 0.7, 0.2)]),
        Stage(name: "별밤 산장", sky: (0x1f2a4d, 0x54588a), ground: (0xdfe6f0, 0xc9d3e3), weather: 1, night: true,
              props: [P(.cabin, 0.32, 0.2, 1.5), P(.pine, 0.08, 0.3, 1.5), P(.pine, 0.9, 0.15, 1.7), P(.snowman, 0.66, 0.6), P(.deer, 0.8, 0.8, 0.9), P(.sled, 0.4, 0.85, 0.8), P(.moon, 0.78, 0.22, 1.1), P(.star, 0.25, 0.25, 0.6), P(.star, 0.52, 0.12, 0.5)]),
        Stage(name: "펭귄 마을", sky: (0xcfe0ea, 0xf7e6d8), ground: (0xffffff, 0xe6eef2),
              props: [P(.igloo, 0.2, 0.2, 1.2), P(.igloo, 0.78, 0.12, 1.0), P(.penguin, 0.4, 0.6, 1.1), P(.penguin, 0.56, 0.8, 0.7), P(.snowman, 0.86, 0.6, 0.9), P(.sled, 0.3, 0.9, 0.8), P(.balloon, 0.5, 0.25, 0.9), P(.kite, 0.82, 0.3, 0.8)]),

        Stage(name: "빵집", sky: (0xf4ecdc, 0xf7dcc0), ground: (0xc9a678, 0xdcb98a),
              props: [P(.oven, 0.2, 0.15, 1.4), P(.stall, 0.66, 0.2, 1.5), P(.cake, 0.4, 0.6, 1.0), P(.bread, 0.6, 0.8, 0.9), P(.bread, 0.8, 0.65, 0.7), P(.pumpkin, 0.2, 0.8, 0.8), P(.clock, 0.9, 0.12, 1.1)]),
        Stage(name: "기차역", sky: (0xcde2df, 0xf4ecdc), ground: (0xb8ab98, 0xa89b88),
              props: [P(.clock, 0.14, 0.1, 1.4), P(.tree, 0.9, 0.1, 1.5), P(.train, 0.42, 0.45, 1.6), P(.flag, 0.74, 0.3, 1.0), P(.ball, 0.78, 0.82, 0.6), P(.duck, 0.22, 0.85, 0.6), P(.bird, 0.6, 0.3, 0.7), P(.cloud, 0.3, 0.18), P(.balloon, 0.8, 0.3, 0.8)]),
        Stage(name: "놀이터", sky: (0xbfdde0, 0xf4ecdc), ground: (0x8fd3a0, 0x8fae7a),
              props: [P(.swing, 0.25, 0.25, 1.4), P(.slide, 0.7, 0.3, 1.4), P(.ball, 0.48, 0.7, 0.8), P(.pinwheel, 0.9, 0.7, 0.9), P(.tree, 0.06, 0.08, 1.6), P(.kite, 0.6, 0.25), P(.cloud, 0.3, 0.15), P(.squirrel, 0.14, 0.85, 0.7)]),
        Stage(name: "시장", sky: (0xf7e9c8, 0xf4ecdc), ground: (0xcfb588, 0xc3a878),
              props: [P(.stall, 0.26, 0.15, 1.5), P(.stall, 0.74, 0.25, 1.3), P(.pumpkin, 0.45, 0.6, 1.0), P(.pumpkin, 0.58, 0.8, 0.7), P(.bread, 0.3, 0.85, 0.7), P(.flower, 0.9, 0.7, 0.9), P(.duck, 0.14, 0.7, 0.7), P(.bird, 0.5, 0.3, 0.7)]),

        Stage(name: "열기구 하늘", sky: (0x9fd0e8, 0xeaf3f5), ground: (0xffffff, 0xf4f8fa),
              props: [P(.balloon, 0.25, 0.4, 1.4), P(.balloon, 0.72, 0.25, 1.0), P(.cloud, 0.5, 0.6, 1.3), P(.cloud, 0.85, 0.7), P(.cloud, 0.15, 0.82, 0.9), P(.bird, 0.45, 0.2, 0.8), P(.kite, 0.6, 0.72, 0.9), P(.rainbow, 0.5, 0.98, 1.6)]),
        Stage(name: "비 오는 날", sky: (0xa9bcc8, 0xd9e3e6), ground: (0x8fae8a, 0x7f9f7a), weather: 3,
              props: [P(.cloud, 0.3, 0.2, 1.3), P(.cloud, 0.7, 0.28, 1.1), P(.umbrella, 0.3, 0.3, 1.3), P(.frog, 0.55, 0.6), P(.snail, 0.75, 0.8, 0.9), P(.duck, 0.2, 0.8, 0.8), P(.mushroom, 0.88, 0.4), P(.rainbow, 0.6, 0.9, 1.4)]),
        Stage(name: "바람 언덕", sky: (0xbfe3ea, 0xf7f1dc), ground: (0xa8dfb4, 0x8fd3a0), weather: 4,
              props: [P(.windmill, 0.24, 0.12, 1.6), P(.pinwheel, 0.5, 0.5, 1.0), P(.pinwheel, 0.64, 0.75, 0.8), P(.flower, 0.82, 0.5), P(.kite, 0.6, 0.3, 1.1), P(.kite, 0.82, 0.45, 0.8), P(.cloud, 0.4, 0.15), P(.deer, 0.86, 0.2, 0.9), P(.butterfly, 0.4, 0.65, 0.7)]),
        Stage(name: "별 보는 언덕", sky: (0x1b2647, 0x4a4f7a), ground: (0x5f7f6a, 0x4f6f5c), night: true,
              props: [P(.telescope, 0.35, 0.4, 1.3), P(.tent, 0.74, 0.25, 1.2), P(.owl, 0.12, 0.6, 0.9), P(.tree, 0.92, 0.1, 1.5), P(.moon, 0.22, 0.25, 1.2), P(.star, 0.45, 0.2, 0.8), P(.star, 0.62, 0.45, 0.6), P(.star, 0.82, 0.22, 0.7), P(.star, 0.55, 0.7, 0.5)]),

        Stage(name: "로켓 발사대", sky: (0x2a3560, 0xe8a88a), ground: (0xb8ab98, 0xa89b88),
              props: [P(.rocket, 0.4, 0.3, 1.7), P(.flag, 0.16, 0.4, 1.0), P(.telescope, 0.74, 0.6, 1.0), P(.rover, 0.7, 0.9, 0.9), P(.clock, 0.9, 0.2, 1.1), P(.moon, 0.78, 0.22, 0.9), P(.star, 0.2, 0.2, 0.6), P(.star, 0.6, 0.12, 0.5), P(.bird, 0.2, 0.6, 0.6)]),
        Stage(name: "달나라", sky: (0x0f1630, 0x2a3560), ground: (0xd9d5cc, 0xc3bfb6), mode: 2,
              props: [P(.rover, 0.34, 0.5, 1.3), P(.flag, 0.6, 0.3, 1.2), P(.rocket, 0.84, 0.3, 1.3), P(.rock, 0.16, 0.8, 0.9), P(.alien, 0.56, 0.8, 0.9), P(.planet, 0.25, 0.3, 1.2), P(.ufo, 0.66, 0.4, 1.0), P(.star, 0.45, 0.15, 0.6), P(.star, 0.86, 0.2, 0.5)]),
        Stage(name: "별자리", sky: (0x0f1630, 0x3a2f60), ground: (0x2a2a4a, 0x22223c), mode: 2,
              props: [P(.star, 0.15, 0.3, 0.8), P(.star, 0.32, 0.6, 0.6), P(.star, 0.48, 0.25, 1.0), P(.star, 0.62, 0.7, 0.7), P(.star, 0.78, 0.4, 0.9), P(.star, 0.9, 0.8, 0.6), P(.star, 0.25, 0.9, 0.7), P(.moon, 0.84, 0.15, 1.0), P(.planet, 0.5, 0.95, 1.0), P(.telescope, 0.5, 0.5, 1.2)]),
        Stage(name: "외계 마을", sky: (0x2a1f4d, 0x7a5a9a), ground: (0xe6b8a0, 0xd9a68c), mode: 2,
              props: [P(.igloo, 0.22, 0.2, 1.2), P(.alien, 0.42, 0.5, 1.1), P(.alien, 0.6, 0.75, 0.8), P(.alien, 0.78, 0.45, 0.9), P(.mushroom, 0.9, 0.8, 0.9), P(.coral, 0.1, 0.7, 0.9), P(.ufo, 0.35, 0.4, 1.1), P(.planet, 0.75, 0.25, 1.3), P(.star, 0.55, 0.12, 0.5)]),
    ]
}

/// 가 본 여행지. 새 곳을 다녀올 때마다 다음 곳이 지도에 나타난다.
final class Trips: ObservableObject {
    static let shared = Trips()
    @Published private(set) var visited: Set<Int>
    private let all = ProcessInfo.processInfo.environment["JOMUL_TRIPS"] != nil     // (확인용) 전부 열어 둔다
    private init() { visited = Set(UserDefaults.standard.array(forKey: "jomul-trips") as? [Int] ?? []) }
    /// 왕국 지도에서 열려 있는 마을 수: 처음 두 마을 + 집 두 채를 다녀올 때마다 한 마을씩
    var open: Int { all ? Stages.villages.count : min(Stages.villages.count, 2 + visited.count / 2) }
    func visit(_ i: Int) {
        guard !visited.contains(i) else { return }
        visited.insert(i)
        UserDefaults.standard.set(Array(visited), forKey: "jomul-trips")
    }
    func reset() { visited = []; UserDefaults.standard.removeObject(forKey: "jomul-trips") }
}

final class DioramaModel: ObservableObject, ToyModel {
    private struct Prop {
        let kind: K, size: Double
        var fx: Double, fy: Double            // 놓인 자리(가로 0…1, 세로는 하늘 또는 땅 안에서 0…1)
        var lift = 0.0, vy = 0.0              // 땅 위로 뜬 높이(떨어지는 중)
        var sq = 0.0, sqv = 0.0               // 말랑한 출렁임
        var on = false
        var act = -1.0                        // 누른 뒤 지난 시간(음수면 가만히)
        var ph = Double.random(in: 0...6)
        var goal: Double? = nil               // 걸어가는 곳(가로 0…1)
        var wait = Double.random(in: 1...5)   // 다음 산책까지
        var flip = false                      // 오른쪽을 본다
    }
    /// 빈 땅·빈 하늘을 누르면 돋아나는 것(들꽃, 조개, 별…)
    private struct Sprout { let x: Double, y: Double; let sky: Bool; let seed: Int; var t = 0.0 }
    private enum Soil { case grass, sand, snow, road, water, sea, space, candy }
    /// 스스로 돌아다니는 것과 그 빠르기(1초에 화면 너비의 몇 배)
    private static let pace: [K: Double] = [.snail: 0.008, .turtle: 0.015, .crab: 0.05, .squirrel: 0.07, .frog: 0.05, .duck: 0.03, .bear: 0.025, .penguin: 0.03, .deer: 0.04, .sheep: 0.025,
                                            .chick: 0.05, .dino: 0.03, .robot: 0.03, .alien: 0.03, .whale: 0.02, .octopus: 0.02, .boat: 0.015, .car: 0.3, .bus: 0.3, .train: 0.3, .rover: 0.3, .sled: 0.3]
    /// 탈것: 누르면 길 건너편까지 달린다
    private static let rides: Set<K> = [.car, .bus, .train, .rover, .sled]
    private static let glide: Set<K> = [.snail, .turtle, .whale, .boat, .octopus, .robot]
    private static let hoppy: Set<K> = [.frog, .chick, .squirrel]
    /// 하늘·물속을 가로질러 다니는 것
    private static let wing: [K: Double] = [.bird: 0.05, .butterfly: 0.02, .bee: 0.03, .fish: 0.04, .plane: 0.07, .ufo: 0.02, .ghost: 0.012, .comet: 0.09, .cloud: 0.006, .balloon: 0.008, .sub: 0.015]
    private static let lit: Set<K> = [.house, .cabin, .igloo, .tent, .lantern, .lighthouse, .moon, .bus]
    private struct Bit { var kind: Int; var x: Double, y: Double, vx: Double, vy: Double; var t = 0.0; var life: Double; var c: Color }
    private struct Grab { var i: Int; var start: CGPoint; var at: Double; var moved = false; var dx: Double, dy: Double }

    private(set) var index = 0
    private var stage = Stages.all[0]
    private var props: [Prop] = []
    private var bits: [Bit] = []
    private var grabs: [Int: Grab] = [:]
    private var W = 0.0, H = 0.0, T = 0.0, last = 0.0
    private var sprouts: [Sprout] = []
    private var taps: [Int: CGPoint] = [:]
    private var night = false, shade = 0.0      // 해를 눌러 밤으로 바꾼 정도
    private var soil = Soil.grass

    func load(_ i: Int) {
        index = clamp(i, 0, Stages.all.count - 1)
        stage = Stages.all[index]
        props = stage.props.map { Prop(kind: $0.kind, size: $0.size, fx: $0.x, fy: $0.y, on: (stage.night && Self.lit.contains($0.kind)) || (stage.name == "과수원" && $0.kind == .tree)) }
        bits = []; grabs = [:]; sprouts = []; taps = [:]; night = false; shade = 0
        if stage.mode == 0, !stage.night { for i in props.indices where props[i].kind.floats && props[i].fx > 0.62 && props[i].fy < 0.42 { props[i].fx -= 0.34 } }   // 해 자리는 비워 둔다
        if ProcessInfo.processInfo.environment["JOMUL_NIGHT"] != nil, stage.mode == 0, !stage.night { night = true; shade = 1; for i in props.indices where Self.lit.contains(props[i].kind) { props[i].on = true } }   // (확인용)
        soil = {
            if stage.mode == 1 { return .sea }
            if stage.mode == 2 { return .space }
            let c = stage.ground.1, r = Int((c >> 16) & 0xff), g = Int((c >> 8) & 0xff), b = Int(c & 0xff)
            if b > r + 20, b >= g, r < 0xb0 { return .water }
            if min(r, g, b) > 0xc0 { return .snow }
            if g > r + 12, g > b { return .grass }
            if abs(r - g) < 0x14, abs(g - b) < 0x24 { return .road }
            if r > g + 0x20, b > g { return .candy }
            return .sand
        }()
    }

    /// 해를 눌러 낮밤을 바꿀 수 있는 곳(뭍의 낮 무대)
    private var sunny: Bool { stage.mode == 0 && !stage.night }
    private var orb: CGPoint { CGPoint(x: W * 0.84, y: u * 0.17) }
    private func rf(_ i: Int, _ salt: Double) -> Double { let v = sin(Double(index * 37 + i) * 12.9898 + salt * 78.233) * 43758.5453; return v - floor(v) }
    private func mix(_ a: UInt32, _ b: UInt32, _ t: Double) -> Color {
        func ch(_ sh: UInt32) -> Double { (Double((a >> sh) & 0xff) * (1 - t) + Double((b >> sh) & 0xff) * t) / 255 }
        return Color(.sRGB, red: ch(16), green: ch(8), blue: ch(0), opacity: 1)
    }

    private var u: Double { min(W, H) }
    private var horizon: Double { H * [0.6, 0.84, 0.72][stage.mode] }
    private func k(_ p: Prop) -> Double { u * 0.105 * p.size * (p.kind.floats ? 1 : 0.85 + 0.3 * p.fy) }
    private func base(_ p: Prop) -> CGPoint {
        let x = p.fx * W
        if p.kind.floats { return CGPoint(x: x, y: H * 0.06 + p.fy * (horizon - H * 0.1) + sin(T * 1.3 + p.ph) * u * 0.008) }
        return CGPoint(x: x, y: horizon + (0.06 + p.fy * 0.86) * (H - horizon) - p.lift)
    }

    func tick(_ date: Date, _ size: CGSize) {
        W = Double(size.width); H = Double(size.height)
        if props.isEmpty { load(Int(ProcessInfo.processInfo.environment["JOMUL_TRIP"] ?? "") ?? index) }
        let now = date.timeIntervalSinceReferenceDate, dt = last == 0 ? 0 : min(0.04, now - last)
        last = now; T += dt
        shade += ((night ? 1 : 0) - shade) * min(1, dt * 3)
        for i in sprouts.indices { sprouts[i].t += dt }
        for i in props.indices {
            var p = props[i]
            let held = grabs.values.contains { $0.i == i }
            if !held, p.lift <= 0 {
                if let sp = Self.pace[p.kind] {
                    if let gx = p.goal {   // 걸어가는 중
                        let d = gx - p.fx, step = sp * dt
                        if abs(d) <= step { p.fx = gx; p.goal = nil; p.wait = Double.random(in: 2...7) }
                        else { p.fx += d > 0 ? step : -step; p.flip = d > 0 }
                    } else if !Self.rides.contains(p.kind) {
                        p.wait -= dt
                        if p.wait <= 0 { p.goal = clamp(p.fx + Double.random(in: -0.24...0.24), 0.08, 0.92) }
                    }
                } else if let sp = Self.wing[p.kind] {
                    let dir = p.ph > 3 ? 1.0 : -1.0
                    p.fx += dir * sp * dt; p.flip = dir > 0
                    if p.fx > 1.14 { p.fx = -0.14 } else if p.fx < -0.14 { p.fx = 1.14 }
                }
            }
            if p.act >= 0 { p.act += dt / 1.3; if p.act >= 1 { p.act = -1 } }
            p.sqv += (-p.sq * 130 - p.sqv * 9) * dt; p.sq += p.sqv * dt
            if p.lift > 0, !grabs.values.contains(where: { $0.i == i }) {
                p.vy += 2200 * dt; p.lift -= p.vy * dt
                if p.lift <= 0 { p.lift = 0; p.sqv = min(3, p.vy / 400); p.vy = 0; S.knock(.wood, 0.5); Haptic.buzz(5) }
            }
            props[i] = p
        }
        for i in bits.indices {
            bits[i].t += dt
            let kd = bits[i].kind
            if kd == 1 || kd == 0 { bits[i].vy += 700 * dt }
            if kd == 3 || kd == 4 { bits[i].vx += sin(T * 3 + Double(i)) * 60 * dt; bits[i].vy = min(bits[i].vy + 200 * dt, 60) }
            bits[i].x += bits[i].vx * dt; bits[i].y += bits[i].vy * dt
        }
        bits.removeAll { $0.t > $0.life }
    }

    // MARK: 그리기

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        let hz = horizon
        ctx.fill(Path(CGRect(x: -BLEED, y: -BLEED, width: W + BLEED * 2, height: H + BLEED * 2)), with: .linearGradient(
            Gradient(colors: [mix(stage.sky.0, 0x1f2a4d, shade), mix(stage.sky.1, 0x4a4f7a, shade)]), startPoint: CGPoint(x: 0, y: -BLEED), endPoint: CGPoint(x: 0, y: hz)))
        let starry = stage.night || stage.mode == 2 ? 1 : shade
        if stage.mode == 2 {   // 우주: 먼 성운과 가끔 지나가는 별똥별
            for (i, c) in [Color.plum, .sky, .coral].enumerated() {
                ctx.fill(ellipsePath(W * (0.2 + 0.3 * Double(i)) + sin(T * 0.1 + Double(i)) * 20, hz * (0.3 + 0.2 * rf(i, 5)), W * 0.4, hz * 0.16, Double(i) * 0.6), with: .color(c.opacity(0.09)))
            }
            let q = (T + rf(0, 9) * 9).truncatingRemainder(dividingBy: 9) / 0.7
            if q < 1 {
                var sl = Path(); sl.move(to: CGPoint(x: W * (0.9 - q * 0.6), y: hz * (0.1 + q * 0.3))); sl.addLine(to: CGPoint(x: W * (0.9 - q * 0.6) + 46, y: hz * (0.1 + q * 0.3) - 23))
                ctx.stroke(sl, with: .color(.white.opacity(0.8 * sin(q * .pi))), style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
            }
        }
        if starry > 0.02 {
            for i in 0..<46 {
                let x = (Double(i) * 0.618).truncatingRemainder(dividingBy: 1) * (W + BLEED) - BLEED / 2, y = (Double(i) * 0.371).truncatingRemainder(dividingBy: 1) * hz - 20
                let tw = 0.45 + 0.55 * abs(sin(T * 1.1 + Double(i)))
                ctx.fill(ellipsePath(x, y, 1.8, 1.8), with: .color(.white.opacity(0.75 * tw * starry)))
            }
        }
        if sunny {   // 해(누르면 밤이 되고 달이 뜬다)
            let o = orb, r = u * 0.062
            if shade < 0.98 {
                var rays = Path()
                for j in 0..<10 { let a = Double(j) / 10 * TAU + T * 0.15; rays.move(to: CGPoint(x: o.x + cos(a) * r * 1.3, y: o.y + sin(a) * r * 1.3)); rays.addLine(to: CGPoint(x: o.x + cos(a) * r * 1.62, y: o.y + sin(a) * r * 1.62)) }
                ctx.stroke(rays, with: .color(Color.mustard.opacity(1 - shade)), style: StrokeStyle(lineWidth: r * 0.2, lineCap: .round))
                ctx.fill(ellipsePath(o.x, o.y, r, r), with: .color(Color.mustard.opacity(1 - shade)))
            }
            if shade > 0.02 {
                ctx.fill(ellipsePath(o.x, o.y, r * 1.5, r * 1.5), with: .color(Color(hex: 0xf4ecc8, opacity: 0.16 * shade)))
                ctx.fill(ellipsePath(o.x, o.y, r, r), with: .color(Color(hex: 0xf4ecc8, opacity: shade)))
                ctx.fill(ellipsePath(o.x - r * 0.3, o.y - r * 0.2, r * 0.2, r * 0.2), with: .color(Color(hex: 0xd9cfa8, opacity: shade)))
                ctx.fill(ellipsePath(o.x + r * 0.3, o.y + r * 0.35, r * 0.13, r * 0.13), with: .color(Color(hex: 0xd9cfa8, opacity: shade)))
            }
            var fc = ctx; fc.translateBy(x: o.x, y: o.y)
            let face = Pen(g: fc, k: r)
            if shade < 0.5 { face.eyes(0, -0.1, 0.34, 0.09); face.smile(0, 0.18, 0.2) }
            else { for sg in [-1.0, 1.0] { face.l([(sg * 0.34 - 0.12, -0.08), (sg * 0.34, -0.02), (sg * 0.34 + 0.12, -0.08)], .ink.opacity(0.7), 0.06) }; face.smile(0, 0.2, 0.14) }
        }
        if stage.mode == 1 {   // 바닷속: 비쳐 드는 빛줄기
            for i in 0..<5 {
                let x = W * (0.1 + 0.2 * Double(i)) + sin(T * 0.4 + Double(i)) * 20
                var ray = Path()
                ray.move(to: CGPoint(x: x, y: -BLEED)); ray.addLine(to: CGPoint(x: x + 50, y: -BLEED)); ray.addLine(to: CGPoint(x: x - 60, y: hz)); ray.addLine(to: CGPoint(x: x - 160, y: hz)); ray.closeSubpath()
                ctx.fill(ray, with: .color(.white.opacity(0.07)))
            }
        } else if stage.mode == 0 {   // 뭍: 먼 언덕
            var hill = Path()
            hill.move(to: CGPoint(x: -BLEED, y: hz - H * 0.05))
            hill.addQuadCurve(to: CGPoint(x: W * 0.55, y: hz - H * 0.06), control: CGPoint(x: W * 0.25, y: hz - H * 0.2))
            hill.addQuadCurve(to: CGPoint(x: W + BLEED, y: hz - H * 0.09), control: CGPoint(x: W * 0.8, y: hz - H * 0.17))
            hill.addLine(to: CGPoint(x: W + BLEED, y: hz + 4)); hill.addLine(to: CGPoint(x: -BLEED, y: hz + 4)); hill.closeSubpath()
            ctx.fill(hill, with: .color(Color(hex: stage.ground.1, opacity: stage.night ? 0.55 : 0.5)))
            // 지평선에 선 먼 것들: 숲은 작은 나무, 동네는 건물, 눈 나라는 전나무
            if soil == .grass || soil == .snow {
                for i in 0..<11 {
                    let x = (Double(i) + rf(i, 3)) / 11 * (W + 80) - 40, hh = H * (0.03 + 0.04 * rf(i, 4))
                    var tr = Path(); tr.move(to: CGPoint(x: x, y: hz - hh)); tr.addLine(to: CGPoint(x: x + hh * 0.45, y: hz + 4)); tr.addLine(to: CGPoint(x: x - hh * 0.45, y: hz + 4)); tr.closeSubpath()
                    if soil == .grass, i % 3 == 1 { ctx.fill(ellipsePath(x, hz - hh * 0.5, hh * 0.5, hh * 0.55), with: .color(Color(hex: 0x4fb8a0, opacity: 0.55))) }
                    else { ctx.fill(tr, with: .color(Color(hex: 0x3fa08c, opacity: 0.5))) }
                }
            } else if soil == .road {
                for i in 0..<8 {
                    let w = W * 0.1, x = Double(i) / 8 * (W + 60) - 30 + rf(i, 3) * 14, hh = H * (0.05 + 0.1 * rf(i, 4))
                    ctx.fill(Path(roundedRect: CGRect(x: x, y: hz - hh, width: w, height: hh + 6), cornerRadius: 3), with: .color(mix(0xdfe6ee, 0x3a4468, max(shade, stage.night ? 1 : 0))))
                    for wy in 0..<Int(hh / 16) { for wx in 0..<2 {
                        ctx.fill(Path(roundedRect: CGRect(x: x + w * (0.2 + 0.4 * Double(wx)), y: hz - hh + 7 + Double(wy) * 16, width: w * 0.2, height: 7), cornerRadius: 1.5),
                                 with: .color(mix(0xbfd3e6, 0xffe08a, max(shade, stage.night ? 1 : 0)).opacity((wx + wy + i) % 3 == 0 ? 0.5 : 1)))
                    } }
                }
            }
        }
        // 땅
        var land = Path()
        land.move(to: CGPoint(x: -BLEED, y: hz + 6))
        land.addQuadCurve(to: CGPoint(x: W + BLEED, y: hz + 6), control: CGPoint(x: W / 2, y: hz - u * 0.035))
        land.addLine(to: CGPoint(x: W + BLEED, y: H + BLEED)); land.addLine(to: CGPoint(x: -BLEED, y: H + BLEED)); land.closeSubpath()
        ctx.fill(land, with: .linearGradient(Gradient(colors: [Color(hex: stage.ground.0), Color(hex: stage.ground.1)]),
                                             startPoint: CGPoint(x: 0, y: hz), endPoint: CGPoint(x: 0, y: hz + (H - hz) * 0.5)))
        if stage.mode == 2 {   // 달 표면의 구덩이
            for i in 0..<6 {
                let x = W * (0.08 + 0.17 * Double(i)), y = hz + (H - hz) * (0.3 + 0.5 * (Double(i) * 0.618).truncatingRemainder(dividingBy: 1))
                ctx.fill(ellipsePath(x, y, u * 0.05, u * 0.016), with: .color(.black.opacity(0.1)))
            }
        }
        scenery(ctx)
        // 눌러서 돋아난 것들
        for sp in sprouts {
            let q = min(1, sp.t * 4), pop = q + sin(q * .pi) * 0.3
            var g = ctx
            if sp.sky {
                g.translateBy(x: sp.x * W, y: sp.y * hz)
                Pen(g: g, k: u * 0.022 * pop * (0.8 + 0.25 * sin(T * 3 + Double(sp.seed)))).star(0, 0, 1, Color(hex: 0xfff3c0), Double(sp.seed))
                continue
            }
            g.translateBy(x: sp.x * W, y: hz + sp.y * (H - hz))
            let d = Pen(g: g, k: u * 0.05 * (0.7 + 0.5 * sp.y) * pop), tint = [Color.coral, .mustard, .plum, .sky, Color(hex: 0xf7a8c0)][sp.seed % 5]
            switch soil {
            case .grass:
                d.l([(0, 0), (sin(T * 2 + Double(sp.seed)) * 0.06, -0.8)], Color(hex: 0x3fa08c), 0.09)
                for j in 0..<5 { let a = Double(j) / 5 * TAU; d.e(cos(a) * 0.24 + sin(T * 2 + Double(sp.seed)) * 0.06, -0.85 + sin(a) * 0.24, 0.17, 0.17, tint) }
                d.e(sin(T * 2 + Double(sp.seed)) * 0.06, -0.85, 0.13, 0.13, Color(hex: 0xfff3c0))
            case .sand: d.dome(0, 0, 0.5, 0.46, tint); for x in [-0.25, 0.0, 0.25] { d.l([(x * 0.3, -0.04), (x, -0.36)], .white.opacity(0.7), 0.05) }
            case .snow: d.e(0, -0.3, 0.42, 0.38, Color(hex: 0xdfeaf2)); d.e(-0.08, -0.38, 0.3, 0.26, .white)
            case .candy: d.p([(-0.7, -0.5), (-0.3, -0.3), (-0.7, -0.1)], tint); d.p([(0.7, -0.5), (0.3, -0.3), (0.7, -0.1)], tint); d.e(0, -0.3, 0.36, 0.3, tint); d.e(0, -0.3, 0.2, 0.16, .white.opacity(0.7))
            case .road: d.g.stroke(d.path((0..<10).map { let a = Double($0) * .pi / 5 - .pi / 2, r = $0 % 2 == 0 ? 0.5 : 0.24; return (cos(a) * r, sin(a) * r * 0.5 - 0.1) }), with: .color(.white.opacity(0.85)), style: StrokeStyle(lineWidth: 2.5, lineJoin: .round))
            case .sea: for a in [-0.4, 0.0, 0.4] { d.l([(0, 0), (a + sin(T * 1.5 + Double(sp.seed)) * 0.1, -0.5), (a * 1.4 + sin(T * 1.5 + Double(sp.seed) + 1) * 0.16, -1.0)], Color(hex: 0x3fa08c), 0.11) }
            case .space: d.p([(0, -0.9), (0.28, -0.4), (0, 0), (-0.28, -0.4)], tint); d.p([(0, -0.9), (0.28, -0.4), (0, -0.4)], .white.opacity(0.4))
            case .water: break
            }
        }
        // 날씨(뒤)
        weather(ctx, front: false)
        // 물건: 뒤에서 앞으로
        let order = props.indices.sorted { a, b in
            let fa = props[a].kind.floats, fb = props[b].kind.floats
            if fa != fb { return fa }
            return base(props[a]).y < base(props[b]).y
        }
        for i in order {
            let p = props[i], c = base(p), kk = k(p), held = grabs.values.contains { $0.i == i }
            if !p.kind.floats {
                let sh = max(0.3, 1 - p.lift / (kk * 4))
                ctx.fill(ellipsePath(c.x, Double(c.y) + p.lift + kk * 0.04, kk * 0.8 * sh, kk * 0.16 * sh), with: .color(.black.opacity(0.14)))
            }
            var g = ctx
            var hop = p.act >= 0 && !p.kind.floats ? -sin(min(1, p.act * 2.4) * .pi) * kk * 0.35 : 0
            if p.goal != nil, p.lift <= 0, !held, !Self.rides.contains(p.kind), !Self.glide.contains(p.kind) {   // 걸음마다 통통
                let hp = Self.hoppy.contains(p.kind)
                hop -= abs(sin(T * (hp ? 6 : 9) + p.ph)) * kk * (hp ? 0.3 : 0.07)
            }
            g.translateBy(x: c.x, y: Double(c.y) + hop)
            g.scaleBy(x: (p.flip ? -1 : 1) * (1 + p.sq * 0.5) * (held ? 1.08 : 1), y: (1 - p.sq * 0.5) * (held ? 1.08 : 1))
            g.volume(CGRect(x: -kk * 1.3, y: -kk * 2.3, width: kk * 2.6, height: kk * 2.6), light: stage.night ? 0.6 : 1, soft: 0.5) { l in
                Things.draw(l, p.kind, k: kk, a: max(0, p.act), on: p.on, t: T + p.ph)
            }
        }
        let dusk = stage.night ? 0.22 : shade * 0.3
        if dusk > 0.01 { ctx.fill(Path(CGRect(x: -BLEED, y: hz - 10, width: W + BLEED * 2, height: H + BLEED)), with: .color(Color(hex: 0x1b2647, opacity: dusk))) }
        for b in bits {
            let o = clamp(1 - b.t / b.life, 0, 1)
            switch b.kind {
            case 2: ctx.stroke(ellipsePath(b.x, b.y, 6, 6), with: .color(.white.opacity(0.9 * o)), lineWidth: 1.5)
            case 5: ctx.fill(ellipsePath(b.x, b.y, 7 + b.t * 10, 7 + b.t * 10), with: .color(.white.opacity(0.5 * o)))
            case 6:
                ctx.fill(ellipsePath(b.x, b.y, 5, 4, -0.4), with: .color(.ink.opacity(o)))
                var st = Path(); st.move(to: CGPoint(x: b.x + 4.5, y: b.y)); st.addLine(to: CGPoint(x: b.x + 4.5, y: b.y - 15))
                ctx.stroke(st, with: .color(.ink.opacity(o)), lineWidth: 2)
            case 3: ctx.fill(ellipsePath(b.x, b.y, 6, 3.5, b.t * 5), with: .color(b.c.opacity(o)))
            case 7:   // 하트
                let s = 7.0 + min(1, b.t * 5) * 4
                var h = Path(); h.move(to: CGPoint(x: b.x - s, y: b.y + s * 0.2)); h.addLine(to: CGPoint(x: b.x + s, y: b.y + s * 0.2)); h.addLine(to: CGPoint(x: b.x, y: b.y + s * 1.3)); h.closeSubpath()
                ctx.fill(h, with: .color(b.c.opacity(o)))
                for sg in [-1.0, 1.0] { ctx.fill(ellipsePath(b.x + sg * s * 0.5, b.y, s * 0.56, s * 0.56), with: .color(b.c.opacity(o))) }
            case 8: ctx.stroke(ellipsePath(b.x, b.y, 8 + b.t * 46, 3 + b.t * 14), with: .color(.white.opacity(0.8 * o)), lineWidth: 2)
            default: ctx.fill(ellipsePath(b.x, b.y, 4, 4), with: .color(b.c.opacity(o)))
            }
        }
        weather(ctx, front: true)
    }

    /// 땅의 결: 풀밭엔 풀포기와 들꽃, 모래엔 물결무늬와 조약돌, 눈밭엔 눈 둔덕, 동네엔 찻길, 물엔 잔물결, 바닷속엔 물풀과 물고기 떼
    private func scenery(_ ctx: GraphicsContext) {
        let hz = horizon, gh = H - hz
        func at(_ i: Int) -> (Double, Double, Double) { let fy = rf(i, 1); return ((rf(i, 2) * 1.2 - 0.1) * W, hz + (0.08 + fy * 0.9) * gh, u * 0.012 * (0.7 + fy)) }
        switch soil {
        case .grass:
            for i in 0..<30 {
                let (x, y, s) = at(i)
                if i % 5 == 0 {
                    ctx.fill(ellipsePath(x, y, s * 0.6, s * 0.6), with: .color([Color.white, Color(hex: 0xfff3c0), Color(hex: 0xf7c9d4)][i % 3].opacity(0.9)))
                    ctx.fill(ellipsePath(x, y, s * 0.22, s * 0.22), with: .color(.mustard))
                } else {
                    var t = Path()
                    for dx in [-1.0, 0, 1] { t.move(to: CGPoint(x: x + dx * s * 0.5, y: y)); t.addLine(to: CGPoint(x: x + dx * s + sin(T * 1.5 + Double(i)) * s * 0.3, y: y - s * (dx == 0 ? 1.7 : 1.1))) }
                    ctx.stroke(t, with: .color(.black.opacity(0.13)), style: StrokeStyle(lineWidth: max(1.5, s * 0.28), lineCap: .round))
                }
            }
        case .sand:
            for i in 0..<20 {
                let (x, y, s) = at(i)
                if i % 3 == 0 { ctx.fill(ellipsePath(x, y, s, s * 0.6), with: .color(.black.opacity(0.1))) }
                else {
                    var a = Path(); a.move(to: CGPoint(x: x - s * 3, y: y)); a.addQuadCurve(to: CGPoint(x: x + s * 3, y: y), control: CGPoint(x: x, y: y - s * 1.3))
                    ctx.stroke(a, with: .color(.white.opacity(0.4)), style: StrokeStyle(lineWidth: max(1.5, s * 0.3), lineCap: .round))
                }
            }
        case .snow:
            for i in 0..<12 {
                let (x, y, s) = at(i)
                ctx.fill(ellipsePath(x, y, s * 7, s * 1.5), with: .color(Color(hex: 0x8fb0cc, opacity: 0.13)))
                ctx.fill(ellipsePath(x + s * 3, y - s * 3, 1.6, 1.6), with: .color(Color(hex: 0x5fa8dc, opacity: 0.5 * abs(sin(T * 2 + Double(i))))))
            }
        case .candy:
            for i in 0..<26 {
                let (x, y, s) = at(i), a = rf(i, 6) * 3
                var l = Path(); l.move(to: CGPoint(x: x - cos(a) * s * 0.7, y: y - sin(a) * s * 0.4)); l.addLine(to: CGPoint(x: x + cos(a) * s * 0.7, y: y + sin(a) * s * 0.4))
                ctx.stroke(l, with: .color([Color.coral, .mustard, .sky, .sage, .white][i % 5].opacity(0.85)), style: StrokeStyle(lineWidth: max(2.5, s * 0.5), lineCap: .round))
            }
        case .road:
            let y0 = hz + gh * 0.36, hh = gh * 0.32
            ctx.fill(Path(CGRect(x: -BLEED, y: y0, width: W + BLEED * 2, height: hh)), with: .color(Color(hex: 0x2f3b55, opacity: 0.3)))
            for y in [y0, y0 + hh] { ctx.fill(Path(CGRect(x: -BLEED, y: y - 2, width: W + BLEED * 2, height: 4)), with: .color(.white.opacity(0.55))) }
            var x = -BLEED
            while x < W + BLEED { ctx.fill(Path(roundedRect: CGRect(x: x, y: y0 + hh / 2 - 3, width: u * 0.07, height: 6), cornerRadius: 3), with: .color(.white.opacity(0.75))); x += u * 0.13 }
        case .water:
            for i in 0..<18 {
                let fy = rf(i, 1), s = u * 0.02 * (0.6 + fy), y = hz + (0.06 + fy * 0.9) * gh
                let x = ((rf(i, 2) + T * 0.012 * (0.5 + fy)).truncatingRemainder(dividingBy: 1) * 1.3 - 0.15) * W
                var a = Path(); a.move(to: CGPoint(x: x - s * 2, y: y)); a.addQuadCurve(to: CGPoint(x: x, y: y), control: CGPoint(x: x - s, y: y - s * 0.8)); a.addQuadCurve(to: CGPoint(x: x + s * 2, y: y), control: CGPoint(x: x + s, y: y - s * 0.8))
                ctx.stroke(a, with: .color(.white.opacity(0.5)), style: StrokeStyle(lineWidth: max(2, s * 0.22), lineCap: .round))
            }
        case .sea:
            for i in 0..<7 {   // 멀리 지나가는 물고기 떼
                let x = ((rf(i, 2) * 0.3 + T * 0.02).truncatingRemainder(dividingBy: 1.3) - 0.15) * W, y = hz * (0.28 + rf(i, 1) * 0.16), s = u * 0.016
                ctx.fill(ellipsePath(x, y, s, s * 0.5), with: .color(.white.opacity(0.2)))
                var tl = Path(); tl.move(to: CGPoint(x: x - s * 0.8, y: y)); tl.addLine(to: CGPoint(x: x - s * 1.6, y: y - s * 0.5)); tl.addLine(to: CGPoint(x: x - s * 1.6, y: y + s * 0.5)); tl.closeSubpath()
                ctx.fill(tl, with: .color(.white.opacity(0.2)))
            }
            for i in 0..<10 {   // 흔들리는 물풀
                let x = (Double(i) + rf(i, 2)) / 10 * W, y = hz + gh * 0.5 * rf(i, 1), hh = u * (0.1 + 0.12 * rf(i, 3))
                var w = Path(); w.move(to: CGPoint(x: x, y: y))
                for j in 1...6 { let f = Double(j) / 6; w.addLine(to: CGPoint(x: x + sin(T * 1.2 + Double(i) + f * 4) * u * 0.02 * f, y: y - hh * f)) }
                ctx.stroke(w, with: .color(Color(hex: i % 2 == 0 ? 0x3fa08c : 0x4fb8a0, opacity: 0.6)), style: StrokeStyle(lineWidth: u * 0.014, lineCap: .round, lineJoin: .round))
            }
        case .space:
            for i in 0..<8 { let (x, y, s) = at(i); ctx.fill(ellipsePath(x, y, s * 0.5, s * 0.3), with: .color(.white.opacity(0.25))) }
        }
    }

    /// 무대에 늘 흐르는 것(눈, 거품, 비, 꽃잎). 상태 없이 시간으로만 그린다.
    private func weather(_ ctx: GraphicsContext, front: Bool) {
        guard stage.weather > 0 else { return }
        let n = front ? 12 : 22
        for i in 0..<n {
            let s = Double(i) + (front ? 100 : 0), f1 = (s * 0.618).truncatingRemainder(dividingBy: 1), f2 = (s * 0.371).truncatingRemainder(dividingBy: 1)
            let size = front ? 1.5 : 1.0
            switch stage.weather {
            case 1:
                let y = ((T * (0.05 + f2 * 0.05) + f1).truncatingRemainder(dividingBy: 1)) * (H + 40) - 20, x = f2 * W + sin(T * 0.8 + s) * 14
                ctx.fill(ellipsePath(x, y, 3 * size, 3 * size), with: .color(.white.opacity(0.9)))
            case 2:
                let y = (1 - (T * (0.04 + f2 * 0.05) + f1).truncatingRemainder(dividingBy: 1)) * (H + 40) - 20, x = f2 * W + sin(T * 1.2 + s) * 10
                ctx.stroke(ellipsePath(x, y, 4 * size, 4 * size), with: .color(.white.opacity(0.55)), lineWidth: 1.2)
            case 3:
                let y = ((T * (0.7 + f2 * 0.3) + f1).truncatingRemainder(dividingBy: 1)) * (H + 40) - 20, x = f2 * (W + 60) - 30
                var d = Path(); d.move(to: CGPoint(x: x, y: y)); d.addLine(to: CGPoint(x: x - 3, y: y + 13 * size))
                ctx.stroke(d, with: .color(Color(hex: 0x5fa8dc, opacity: 0.7)), style: StrokeStyle(lineWidth: 2, lineCap: .round))
            default:
                let y = ((T * (0.03 + f2 * 0.03) + f1).truncatingRemainder(dividingBy: 1)) * (H + 40) - 20, x = f2 * W + sin(T * 0.6 + s) * 30
                ctx.fill(ellipsePath(x, y, 5 * size, 3 * size, T + s), with: .color(Color(hex: i % 2 == 0 ? 0xf0b8c4 : 0xfbe9b8, opacity: 0.85)))
            }
        }
    }

    // MARK: 손가락

    private func hit(_ pt: CGPoint) -> Int? {
        var best: Int?, bestD = Double.infinity
        for i in props.indices {
            let p = props[i], c = base(p), kk = k(p)
            let d = hypot(Double(pt.x - c.x), Double(pt.y) - (Double(c.y) - kk * 0.8))
            if d < max(44, kk * 1.25), d < bestD { best = i; bestD = d }
        }
        return best
    }

    private func act(_ i: Int) {
        var p = props[i]
        let c = base(p), kk = k(p), feel = p.kind.feel
        p.act = 0; p.sqv += 2.2
        if p.kind.toggles { p.on.toggle() }
        if Self.rides.contains(p.kind) { p.goal = p.fx < 0.5 ? 0.92 : 0.08 } else { p.goal = nil; p.wait = 3 }   // 탈것은 달려가고, 동물은 멈춰서 본다
        props[i] = p
        let note = PENTA[(i * 3 + (p.on ? 2 : 0)) % PENTA.count]
        switch feel.sound {
        case 1: S.bell(note * 2, 0.6)
        case 2: S.wood(note, 0.8)
        case 3: S.drop(note * 2, 0.6); S.splash(0.25)
        case 4: S.pop(); S.glass(note, 0.4)
        case 5: S.glass(note * 2, 0.7)
        default: S.boing(note, 0.6)
        }
        if p.kind == .duck || p.kind == .frog || p.kind == .bird || p.kind == .owl { S.animal(0) }
        if p.kind == .train { S.thock(); S.tick(4) }
        Haptic.buzz(7)
        let tints: [Color] = [.mustard, .coral, .sky, .cream]
        for j in 0..<9 {
            let a = Double(j) / 9 * TAU, top = Double(c.y) - kk * 1.2
            switch feel.bit {
            case 1: bits.append(Bit(kind: 1, x: c.x, y: top, vx: cos(a) * 120, vy: -260 - Double(j % 3) * 60, life: 0.8, c: Color(hex: 0x9fd0e0)))
            case 2: bits.append(Bit(kind: 2, x: Double(c.x) + cos(a) * kk * 0.5, y: top, vx: cos(a) * 20, vy: -70 - Double(j) * 9, life: 1.4, c: .white))
            case 3: bits.append(Bit(kind: 3, x: c.x, y: top, vx: cos(a) * 150, vy: sin(a) * 150 - 120, life: 1.3, c: Color(hex: j % 2 == 0 ? 0xf0b8c4 : 0x8fd39a)))
            case 4: bits.append(Bit(kind: 4, x: c.x, y: top, vx: cos(a) * 130, vy: sin(a) * 130 - 140, life: 1.2, c: .white))
            case 5: if j < 4 { bits.append(Bit(kind: 5, x: Double(c.x) + Double(j - 2) * 8, y: top - kk * 0.4, vx: Double(j - 2) * 6, vy: -40, life: 1.3, c: .white)) }
            case 6: if j < 3 { bits.append(Bit(kind: 6, x: Double(c.x) + Double(j - 1) * kk * 0.6, y: top, vx: Double(j - 1) * 30, vy: -80, life: 1.1, c: .ink)) }
            default: bits.append(Bit(kind: 0, x: c.x, y: top, vx: cos(a) * 190, vy: sin(a) * 190 - 160, life: 0.7, c: tints[j % 4]))
            }
        }
        if bits.count > 140 { bits.removeFirst(bits.count - 140) }
    }

    /// 옮겨 놓은 동물 곁에 다른 동물이 있으면 서로 마주 보고 반긴다
    private func greet(_ i: Int) {
        func animal(_ p: Prop) -> Bool { Self.pace[p.kind] != nil && !Self.rides.contains(p.kind) && p.kind != .boat }
        guard animal(props[i]) else { return }
        let a = base(props[i])
        var best: Int?, bd = u * 0.26
        for j in props.indices where j != i && animal(props[j]) {
            let b = base(props[j]), d = hypot(Double(a.x - b.x), Double(a.y - b.y) + props[i].lift)
            if d < bd { bd = d; best = j }
        }
        guard let j = best else { return }
        let b = base(props[j])
        props[i].flip = b.x > a.x; props[j].flip = a.x > b.x
        for n in [i, j] { props[n].act = 0; props[n].goal = nil; props[n].wait = 4 }
        for n in 0..<3 { bits.append(Bit(kind: 7, x: Double(a.x + b.x) / 2 + Double(n - 1) * 16, y: Double(min(a.y, b.y)) + props[i].lift - k(props[j]) * 1.6, vx: Double(n - 1) * 14, vy: -46 - Double(n) * 10, life: 1.5, c: .coral)) }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { S.glass(PENTA[4], 0.5) }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.34) { S.glass(PENTA[7], 0.5) }
        World.shared.add(2)
    }

    /// 빈 곳을 누르면: 해는 낮밤을 바꾸고, 땅에는 무언가 돋아나고, 하늘에는 별이나 구름이 생긴다
    private func poke(_ pt: CGPoint) {
        let x = Double(pt.x), y = Double(pt.y), hz = horizon
        guard x > 0, x < W, y > 0, y < H else { return }
        if sunny, hypot(x - Double(orb.x), y - Double(orb.y)) < max(44, u * 0.1) {
            night.toggle()
            for i in props.indices where Self.lit.contains(props[i].kind) { props[i].on = night }
            if night { S.bell(PENTA[2], 0.5); S.glass(PENTA[5], 0.4) } else { S.glass(PENTA[4] * 2, 0.5); S.animal(0) }
            Haptic.buzz(8)
            return
        }
        let seed = Int(x * 7 + y * 13)
        if y > hz + 8 {
            if soil == .water {
                bits.append(Bit(kind: 8, x: x, y: y, vx: 0, vy: 0, life: 1.0, c: .white))
                for j in 0..<5 { bits.append(Bit(kind: 1, x: x, y: y, vx: Double(j - 2) * 40, vy: -220 - Double(j % 2) * 60, life: 0.7, c: Color(hex: 0xdff0f5))) }
                S.drop(PENTA[seed % PENTA.count] * 2, 0.6); S.splash(0.2)
            } else {
                sprouts.append(Sprout(x: x / W, y: (y - hz) / (H - hz), sky: false, seed: seed))
                if soil == .sea { for j in 0..<4 { bits.append(Bit(kind: 2, x: x + Double(j - 2) * 6, y: y, vx: 0, vy: -60 - Double(j) * 14, life: 1.3, c: .white)) } }
                S.pop(); S.glass(PENTA[seed % PENTA.count], 0.4)
            }
        } else if stage.night || stage.mode == 2 || night {
            sprouts.append(Sprout(x: x / W, y: y / hz, sky: true, seed: seed))
            S.glass(PENTA[seed % PENTA.count] * 2, 0.5)
        } else {
            for j in 0..<4 { bits.append(Bit(kind: stage.mode == 1 ? 2 : 5, x: x + Double(j - 2) * 12, y: y + Double(j % 2) * 8, vx: Double(j - 2) * 10, vy: -16, life: 1.4, c: .white)) }
            S.glass(PENTA[seed % PENTA.count], 0.3)
        }
        if sprouts.count > 22 { sprouts.removeFirst(sprouts.count - 22) }
        Haptic.buzz(4)
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ pt: CGPoint) {
        switch phase {
        case .began:
            guard let i = hit(pt) else { taps[id] = pt; return }
            guard !grabs.values.contains(where: { $0.i == i }) else { return }
            let c = base(props[i])
            grabs[id] = Grab(i: i, start: pt, at: CACurrentMediaTime(), dx: Double(c.x - pt.x), dy: Double(c.y - pt.y))
        case .moved:
            if let s = taps[id], hypot(pt.x - s.x, pt.y - s.y) > 14 { taps[id] = nil }
            guard var g = grabs[id] else { return }
            if !g.moved, hypot(pt.x - g.start.x, pt.y - g.start.y) > 12 { g.moved = true; S.tick(3); Haptic.buzz(4) }
            grabs[id] = g
            guard g.moved else { return }
            var p = props[g.i]
            let x = Double(pt.x) + g.dx, y = Double(pt.y) + g.dy
            p.fx = clamp(x / W, 0.04, 0.96)
            if p.kind.floats {
                p.fy = clamp((y - H * 0.06) / (horizon - H * 0.1), 0, 1.25)
            } else {
                let fy = (y - horizon) / (H - horizon), ground = clamp((fy - 0.06) / 0.86, 0, 1)
                p.fy = ground; p.vy = 0
                p.lift = max(0, horizon + (0.06 + ground * 0.86) * (H - horizon) - y)   // 땅 위로 들어 올린 만큼
            }
            props[g.i] = p
        case .ended:
            if let s = taps.removeValue(forKey: id) { poke(s); return }
            guard let g = grabs.removeValue(forKey: id) else { return }
            if !g.moved { act(g.i) } else if props[g.i].kind.floats { props[g.i].sqv += 1.5; S.pop() }
            else { props[g.i].goal = nil; props[g.i].wait = 4; greet(g.i) }
        }
    }
}

struct DioramaToy: View {
    @ObservedObject var model: DioramaModel

    var body: some View {
        ToyCanvas(model: model)
            .accessibilityElement()
            .accessibilityLabel(Text(LocalizedStringKey(Stages.all[model.index].name)))
            .accessibilityHint(Text("물건을 누르거나 옮겨 보세요."))
    }
}

/// 모험 지도 — 위계를 따라 들어간다: 성(왕국 지도) → 마을 → 집 → 놀이.
/// village가 nil이면 성에서 내려다본 왕국(마을들), 아니면 그 마을 안(집들)을 보여 준다.
struct TravelScene: View {
    @Binding var village: Int?
    var onPick: (Int) -> Void
    @ObservedObject private var trips = Trips.shared
    @Environment(\.playInset) private var inset

    var body: some View {
        GeometryReader { geo in
            let W = geo.size.width
            ZStack {
                if let v = village {
                    inside(v, W).transition(.asymmetric(insertion: .scale(scale: 0.6).combined(with: .opacity), removal: .opacity))
                } else {
                    kingdom(W).transition(.asymmetric(insertion: .opacity, removal: .scale(scale: 1.6).combined(with: .opacity)))
                }
            }
        }
        .background(LinearGradient(colors: [Color(hex: 0xd6ecf7), Color(hex: 0xfdfcf6)], startPoint: .top, endPoint: .bottom).ignoresSafeArea())
    }

    /// 줄마다 지그재그로 놓는 자리
    private func spot(_ i: Int, cols: Int, W: CGFloat, d: CGFloat, top: CGFloat) -> CGPoint {
        let r = i / cols, c0 = i % cols, c = r % 2 == 0 ? c0 : cols - 1 - c0
        let x = inset.leading + (W - inset.leading - inset.trailing) * (CGFloat(c) + 0.5) / CGFloat(cols)
        return CGPoint(x: x, y: top + CGFloat(r) * d * 1.42 + (c % 2 == 1 ? d * 0.16 : 0))
    }

    private func road(_ pts: [CGPoint]) -> some View {
        Canvas { ctx, _ in
            var p = Path()
            for (i, q) in pts.enumerated() { if i == 0 { p.move(to: q) } else { p.addLine(to: q) } }
            ctx.stroke(p, with: .color(Color(hex: 0xc7d5e2)), style: StrokeStyle(lineWidth: 24, lineCap: .round, lineJoin: .round))
            ctx.stroke(p, with: .color(.white.opacity(0.8)), style: StrokeStyle(lineWidth: 2.5, lineCap: .round, dash: [10, 10]))
        }
    }

    /// 성에서 내려다본 왕국: 꼭대기에 성, 그 아래로 길을 따라 마을들
    private func kingdom(_ W: CGFloat) -> some View {
        let all = Stages.villages, open = trips.open, shown = min(all.count, open + 2)
        let cols = max(2, Int(W / 210)), d = min(150, (W - 40) / CGFloat(cols) * 0.74)
        let castleY = inset.top + 70, top = castleY + 70 + d * 0.75
        let pts = (0..<shown).map { spot($0, cols: cols, W: W, d: d, top: top) }
        let rows = (shown + cols - 1) / cols
        return ScrollView(.vertical, showsIndicators: false) {
            ZStack(alignment: .topLeading) {
                road([CGPoint(x: W / 2, y: castleY)] + pts)
                Canvas { ctx, sz in   // 성
                    var g = ctx; g.translateBy(x: sz.width / 2, y: sz.height * 0.92)
                    g.volume(CGRect(x: -60, y: -110, width: 120, height: 120)) { Things.draw($0, .sandcastle, k: 44, a: 0, on: false, t: 0) }
                }
                .frame(width: 140, height: 120).position(x: W / 2, y: castleY).accessibilityHidden(true)
                ForEach(0..<shown, id: \.self) { i in
                    let locked = i >= open, fresh = !locked && !all[i].homes.contains { trips.visited.contains($0) }
                    VStack(spacing: 6) {
                        Window(stage: all[i].homes.lowerBound, size: d, locked: locked, fresh: fresh, homes: all[i].homes.count) {
                            S.wood(262, 0.6); withAnimation(.easeOut(duration: 0.28)) { village = i }
                        }
                        Text(LocalizedStringKey(all[i].name)).font(Theme.display(18)).foregroundColor(.ink.opacity(locked ? 0.3 : 0.85))
                    }
                    .position(pts[i])
                }
            }
            .frame(width: W, height: top + CGFloat(rows) * d * 1.42 + 60, alignment: .topLeading)
        }
    }

    /// 마을 안: 집들이 길을 따라 서 있다
    private func inside(_ v: Int, _ W: CGFloat) -> some View {
        let vil = Stages.villages[clamp(v, 0, Stages.villages.count - 1)], ids = Array(vil.homes)
        let cols = max(2, Int(W / 210)), d = min(150, (W - 40) / CGFloat(cols) * 0.72)
        let titleY = inset.top + 44, top = titleY + 60 + d * 0.8
        let pts = ids.indices.map { spot($0, cols: cols, W: W, d: d, top: top) }
        let rows = (ids.count + cols - 1) / cols
        return ScrollView(.vertical, showsIndicators: false) {
            ZStack(alignment: .topLeading) {
                road([CGPoint(x: W / 2, y: titleY + 30)] + pts)
                HStack(spacing: 12) {
                    Button { S.tick(2); withAnimation(.easeOut(duration: 0.25)) { village = nil } } label: {
                        Image(systemName: "chevron.up").font(.title3.weight(.bold)).frame(width: 48, height: 48)
                    }
                    .buttonStyle(WoodStyle(radius: 24, lip: 4))
                    .accessibilityLabel(Text("왕국 지도로"))
                    Text(LocalizedStringKey(vil.name)).font(Theme.display(26)).foregroundColor(.ink.opacity(0.85))
                }
                .position(x: W / 2, y: titleY)
                ForEach(ids.indices, id: \.self) { i in
                    VStack(spacing: 4) {
                        House(stage: ids[i], size: d, fresh: !trips.visited.contains(ids[i])) { onPick(ids[i]) }
                        Text(LocalizedStringKey(Stages.all[ids[i]].name)).font(Theme.display(17)).foregroundColor(.ink.opacity(0.8))
                    }
                    .position(pts[i])
                }
            }
            .frame(width: W, height: top + CGFloat(rows) * d * 1.42 + 60, alignment: .topLeading)
        }
    }
}

/// 무대 한 곳의 풍경을 작게 그린 그림(하늘·땅·대표 물건)
private func miniature(_ ctx: GraphicsContext, _ st: Stage, _ w: Double, _ h: Double, seed: Double) {
    ctx.fill(Path(CGRect(x: 0, y: 0, width: w, height: h)), with: .linearGradient(
        Gradient(colors: [Color(hex: st.sky.0), Color(hex: st.sky.1)]), startPoint: .zero, endPoint: CGPoint(x: 0, y: h * 0.7)))
    ctx.fill(ellipsePath(w / 2, h * 1.02, w * 0.8, h * 0.34), with: .color(Color(hex: st.ground.0)))
    if let f = st.props.first(where: { $0.kind.floats }) {
        var g = ctx; g.translateBy(x: w * 0.72, y: h * 0.42)
        g.volume(CGRect(x: -w * 0.2, y: -w * 0.3, width: w * 0.4, height: w * 0.4)) { Things.draw($0, f.kind, k: w * 0.11, a: 0, on: st.night, t: seed) }
    }
    if let p = st.props.first(where: { !$0.kind.floats }) {
        var g = ctx; g.translateBy(x: w * 0.42, y: h * 0.84)
        g.volume(CGRect(x: -w * 0.3, y: -w * 0.6, width: w * 0.6, height: w * 0.6)) { Things.draw($0, p.kind, k: w * 0.2, a: 0, on: st.night, t: seed) }
    }
}

/// 왕국 지도 위의 마을: 둥근 창으로 그 마을 풍경이 보이고, 둘레에 집 지붕이 집 수만큼 솟아 있다
private struct Window: View {
    let stage: Int, size: CGFloat, locked: Bool, fresh: Bool, homes: Int
    let action: () -> Void

    var body: some View {
        Button(action: { if !locked { action() } }) {
            ZStack {
                Canvas { ctx, sz in   // 집 지붕들
                    let w = Double(sz.width)
                    for i in 0..<homes {
                        let a = -Double.pi * (0.18 + 0.64 * (Double(i) + 0.5) / Double(homes)), x = w / 2 + cos(a) * w * 0.47, y = w * 0.56 + sin(a) * w * 0.47, k = w * 0.085
                        ctx.fill(Path(roundedRect: CGRect(x: x - k * 0.7, y: y - k * 0.5, width: k * 1.4, height: k * 1.3), cornerRadius: 2), with: .color(.white))
                        var roof = Path(); roof.move(to: CGPoint(x: x - k, y: y - k * 0.4)); roof.addLine(to: CGPoint(x: x, y: y - k * 1.3)); roof.addLine(to: CGPoint(x: x + k, y: y - k * 0.4)); roof.closeSubpath()
                        ctx.fill(roof, with: .color([Color.coral, .sky, .mustard, .sage, .plum][i % 5]))
                    }
                }
                .frame(width: size * 1.2, height: size * 1.2)
                Canvas { ctx, sz in miniature(ctx, Stages.all[stage], Double(sz.width), Double(sz.height), seed: Double(stage)) }
                    .frame(width: size * 0.86, height: size * 0.86)
                    .clipShape(Circle())
                    .overlay(Circle().strokeBorder(Color.white, lineWidth: size * 0.05))
                    .offset(y: size * 0.08)
            }
            .frame(width: size, height: size)
            .opacity(locked ? 0.3 : 1)                       // 아직 못 가는 마을은 안개 속
            .shadow(color: Color(hex: 0x2f3b55, opacity: 0.18), radius: 3, y: 3)
            .overlay(alignment: .topTrailing) {
                if fresh { Image(systemName: "sparkle").font(.title2.weight(.bold)).foregroundColor(Color(hex: 0xf5c93a)).shadow(color: .white, radius: 2) }
            }
        }
        .buttonStyle(.plain)
        .disabled(locked)
    }
}

/// 마을 안의 집 한 채: 지붕 아래 창으로 그 집의 놀이가 들여다보인다
private struct House: View {
    let stage: Int, size: CGFloat, fresh: Bool
    let action: () -> Void

    var body: some View {
        let tint = [Color.coral, .sky, .mustard, .sage, .plum][stage % 5]
        Button(action: action) {
            ZStack(alignment: .bottom) {
                RoundedRectangle(cornerRadius: size * 0.08).fill(Color.white).frame(width: size * 0.92, height: size * 0.72)
                Canvas { ctx, sz in miniature(ctx, Stages.all[stage], Double(sz.width), Double(sz.height), seed: Double(stage)) }
                    .frame(width: size * 0.76, height: size * 0.56)
                    .clipShape(RoundedRectangle(cornerRadius: size * 0.06))
                    .padding(.bottom, size * 0.08)
                Canvas { ctx, sz in
                    let w = Double(sz.width), h = Double(sz.height)
                    var roof = Path(); roof.move(to: CGPoint(x: 0, y: h * 0.36)); roof.addLine(to: CGPoint(x: w / 2, y: 0)); roof.addLine(to: CGPoint(x: w, y: h * 0.36)); roof.closeSubpath()
                    ctx.fill(roof, with: .color(tint))
                    ctx.fill(Path(roundedRect: CGRect(x: w * 0.7, y: h * 0.03, width: w * 0.09, height: h * 0.2), cornerRadius: 2), with: .color(tint.opacity(0.8)))
                }
                .frame(width: size * 1.08, height: size)
            }
            .frame(width: size * 1.08, height: size)
            .shadow(color: Color(hex: 0x2f3b55, opacity: 0.18), radius: 3, y: 3)
            .overlay(alignment: .topTrailing) {
                if fresh { Image(systemName: "sparkle").font(.title2.weight(.bold)).foregroundColor(Color(hex: 0xf5c93a)).shadow(color: .white, radius: 2) }
            }
        }
        .buttonStyle(.plain)
    }
}
