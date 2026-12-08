import SwiftUI

/// 아이의 나이. 부모가 한 번 알려 주면 그 나이에 맞는 놀이만 이웃 마을에 놓인다.
/// 달수로 기억하므로 아이가 자라면 칸도 저절로 넘어간다.
///
/// 칸(band): 0 = 18개월~두 돌 전, 1 = 두 돌, 2 = 세 돌, 3 = 네 돌부터.
/// 18개월 전은 칸이 없다 — 미국소아과학회(AAP, 2016 Media and Young Minds)가 18개월 전에는
/// 영상 통화 말고는 화면을 권하지 않고, 18~24개월은 부모와 함께 볼 때만 권하기 때문이다.
final class Child: ObservableObject {
    static let shared = Child()
    /// 지금 칸. nil이면 아직 정하지 않았다(모든 놀이가 보인다).
    @Published private(set) var band: Int?
    /// 나이를 물어봤는지("나중에"도 물어본 것이다)
    @Published private(set) var asked: Bool
    /// 부모가 마을을 전부 열어 두었는지. 꺼져 있으면 마을은 하나씩 생긴다(Trips.open).
    @Published var openAll: Bool { didSet { d.set(openAll, forKey: "jomul-open-all") } }
    /// 이웃 마을이 놓이는 차례(Plays.villages의 번호). 이 나이에 맞는 놀이가 많은 마을부터, 하나도 없는 마을은 뺀다.
    private(set) var order: [Int] = Child.base

    /// 나이를 정하지 않았을 때의 차례:
    /// 장난감 방·소꿉 마을·물과 바람 → 배움 마당 → 악기 마을 → 놀이 마당 → 아기 방 → 만들기 공방 → 돌봄 마을 → 장난감 가게 → 별밤 마을
    static let base = [0, 8, 4, 2, 10, 6, 1, 3, 5, 9, 7]
    /// 칸마다 고를 때 적어 두는 달수
    static let months = [18, 24, 36, 48]

    private let d = UserDefaults.standard
    private static let env = ProcessInfo.processInfo.environment
    /// (확인용) JOMUL_ 환경 변수로 화면을 바로 열 때는 나이를 묻지 않는다. JOMUL_AGE=ask 면 묻는다.
    static let debugging = env.keys.contains { $0.hasPrefix("JOMUL_") } && env["JOMUL_AGE"] != "ask"

    private init() {
        asked = d.bool(forKey: "jomul-age-asked")
        openAll = d.bool(forKey: "jomul-open-all")
        band = Self.band(months: d.object(forKey: "jomul-age-months") as? Int, since: d.object(forKey: "jomul-age-at") as? Date)
        // (확인용) JOMUL_AGE=0…3 으로 칸을 정해서 시작
        if let b = Int(Self.env["JOMUL_AGE"] ?? "") { band = clamp(b, 0, 3) }
        order = Self.order(band)
    }

    /// 부모가 칸을 고른다. nil이면 "나중에"
    func set(_ b: Int?) {
        if let b {
            d.set(Self.months[clamp(b, 0, 3)], forKey: "jomul-age-months")
            d.set(Date(), forKey: "jomul-age-at")
        } else {
            d.removeObject(forKey: "jomul-age-months"); d.removeObject(forKey: "jomul-age-at")
        }
        d.set(true, forKey: "jomul-age-asked")
        order = Self.order(b)
        band = b; asked = true
    }

    /// 고른 날의 달수에 그 뒤로 지난 달을 더해 지금의 칸을 낸다
    private static func band(months: Int?, since: Date?) -> Int? {
        guard let months else { return nil }
        let grown = Calendar(identifier: .gregorian).dateComponents([.month], from: since ?? Date(), to: Date()).month ?? 0
        let now = months + max(0, grown)
        return now < 24 ? 0 : now < 36 ? 1 : now < 48 ? 2 : 3
    }

    private static func order(_ band: Int?) -> [Int] {
        guard let band else { return base }
        let count = { (v: Int) in Plays.villages[v].all.filter { Ages.fits($0, band) }.count }
        // 맞는 놀이가 많은 마을부터. 같으면 원래 차례를 지킨다.
        return base.filter { count($0) > 0 }.enumerated().sorted { a, b in
            let ca = count(a.element), cb = count(b.element)
            return ca != cb ? ca > cb : a.offset < b.offset
        }.map { $0.element }
    }
}

/// 놀이마다 맞는 나이 칸. 한 곳에 모아 두어 여기만 고치면 된다. 적지 않은 놀이는 모든 나이에 보인다.
///
/// 나누는 기준(근거):
/// - 손놀림 — Nácher 외(2015, Int. J. Human-Computer Studies), 2~3세의 터치 동작: 두 살은 톡 치기·끌기·휙 쓸기는 잘하고,
///   끌어다 놓기·벌리기·꾹 누르기·두 손가락 돌리기는 서툴다. 그래서 0칸은 톡·문지르기·흔들기, 1칸부터 끌기, 2칸부터 끌어다 맞추기·돌리기.
/// - 할 줄 아는 것 — 미국 CDC 발달 이정표(Milestone Moments):
///   18개월: 전화기·빗이 무엇에 쓰는지 안다, 몸 한 곳을 가리킨다, 인형에게 먹이는 흉내, 혼자 끄적인다, 한 마디 말을 따른다, 장난감을 끌고 다닌다
///   두 돌: 모양·색을 나누기 시작, 블록 네 개 쌓기, 간단한 흉내 놀이, 두 가지를 잇는 말을 따른다, 그림책 속 이름을 말한다, 덮개 아래 숨은 것을 찾는다
///   세 돌: 단추·손잡이·움직이는 부분이 있는 장난감을 다룬다, 인형·동물·사람으로 흉내 놀이, 서너 조각 퍼즐, "둘"을 안다, 뚜껑을 돌려 연다
///   네 돌: 색과 숫자 몇 개의 이름, 세는 것을 안다, 같다·다르다를 안다, 카드·판 놀이, 사람을 몸 두세 군데로 그린다, 붓고 자른다
/// 실제로 아이가 해 보면 달라질 수 있다. 어긋난 놀이는 이 표에서 고친다.
enum Ages {
    static let table: [String: ClosedRange<Int>] = [
        // 누르면 대답하는 것(톡·문지르기·흔들기)
        "mobile": 0...1, "rattle": 0...1, "peekaboo": 0...1, "body": 0...1,
        "popup": 0...2, "knock": 0...2, "bus": 0...2, "words": 0...2, "piano": 0...2, "hammer": 0...2,
        "pullduck": 0...2, "phone": 0...2, "goodnight": 0...2, "pump": 0...2,
        "kaleido": 0...3, "harp": 0...3, "shakers": 0...3, "choir": 0...3, "bubbles": 0...3, "drawing": 0...3,
        // 끌기·쓸기, 넣고 쌓기, 간단한 흉내(두 돌부터)
        "jack": 1...2, "beads": 1...2, "coinbox": 1...2, "rings": 1...2, "nest": 1...2, "shapes": 1...2,
        "top": 1...3, "fireworks": 1...3, "blocks": 1...3, "junction": 1...3, "pullback": 1...3, "whosound": 1...3,
        "freeze": 1...3, "mimic": 1...3, "dough": 1...3, "kite": 1...3, "weather": 1...3, "frogs": 1...3,
        "puppy": 1...3, "harvest": 1...3, "seek": 1...3, "tug": 1...3, "world": 1...3, "flashlight": 1...3,
        "dressup": 1...3, "icecream": 1...3, "cutting": 1...3, "birthday": 1...3, "babydoll": 1...3, "sandbox": 1...3,
        "violin": 1...3, "glasses": 1...3,
        // 들여다보는 집(인형·사람으로 하는 흉내 놀이)
        "dollhouse": 1...3, "treehouse": 1...3, "school": 1...3, "tower": 1...3, "lighthouse": 1...3, "vet": 1...3,
        "circus": 1...3, "observatory": 1...3, "bakery": 1...3, "toyshop": 1...3, "hall": 1...3,
        // 끌어다 맞추기·돌리기, 차례가 있는 일, 역할 놀이(세 돌부터)
        "dolls": 2...3, "lacing": 2...3, "colors": 2...3, "count": 2...3, "opposites": 2...3, "robot": 2...3,
        "tools": 2...3, "puzzle": 2...3, "faces": 2...3, "coloring": 2...3, "pour": 2...3, "fishing": 2...3,
        "snowman": 2...3, "dig": 2...3, "carwash": 2...3, "doctor": 2...3, "salon": 2...3, "laundry": 2...3,
        "fire": 2...3, "post": 2...3, "sheep": 2...3, "butterfly": 2...3, "beepath": 2...3, "dragonfly": 2...3,
        "stars": 2...3, "sweetpotato": 2...3, "pizza": 2...3, "tea": 2...3, "pancake": 2...3, "garage": 2...3,
        "capsule": 2...3, "camera": 2...3, "yoyo": 2...3, "accordion": 2...3, "musicbox": 2...3,
        // 규칙·기억·셈이 있는 놀이(네 돌부터)
        "track": 3...3, "paperplane": 3...3, "cups": 3...3, "memory": 3...3, "stones": 3...3, "market": 3...3, "ocarina": 3...3,
    ]

    static func fits(_ p: Play, _ band: Int?) -> Bool {
        guard let band else { return true }
        return (table[p.id] ?? 0...3).contains(band)
    }
    static func fits(_ p: Play) -> Bool { fits(p, Child.shared.band) }
}

extension PlayVillage {
    /// 놀이와 가운데 건물을 한 줄로
    var all: [Play] { plays + (house.map { [$0] } ?? []) }
    /// 지금 아이 나이에 맞는 놀이
    var suited: [Play] { plays.filter { Ages.fits($0) } }
    var suitedHouse: Play? { house.flatMap { Ages.fits($0) ? $0 : nil } }
}
