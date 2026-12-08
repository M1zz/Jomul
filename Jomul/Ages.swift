import SwiftUI

/// 장난감마다 몇 살부터 알맞은지. 부모님 화면의 "나이별 장난감"(Parents.swift)에만 쓰인다.
/// 아이가 노는 화면에는 나이가 보이지 않고, 나이로 장난감을 가리지도 않는다.
///
/// 칸: 0 = 18개월부터, 1 = 두 돌부터, 2 = 세 돌부터, 3 = 네 돌부터.
/// 18개월 전은 칸이 없다 — 미국소아과학회(AAP, 2016 Media and Young Minds)가 18개월 전에는
/// 영상 통화 말고는 화면을 권하지 않고, 18~24개월은 부모와 함께 볼 때만 권하기 때문이다.
///
/// 나누는 기준(근거):
/// - 손놀림 — Nácher 외(2015, Int. J. Human-Computer Studies), 2~3세의 터치 동작: 두 살은 톡 치기·끌기·휙 쓸기는 잘하고,
///   끌어다 놓기·벌리기·꾹 누르기·두 손가락 돌리기는 서툴다. 그래서 0칸은 톡·문지르기·흔들기, 1칸부터 끌기, 2칸부터 끌어다 맞추기·돌리기.
/// - 할 줄 아는 것 — 미국 CDC 발달 이정표(Milestone Moments):
///   18개월: 전화기·빗이 무엇에 쓰는지 안다, 몸 한 곳을 가리킨다, 인형에게 먹이는 흉내, 혼자 끄적인다, 한 마디 말을 따른다, 장난감을 끌고 다닌다
///   두 돌: 모양·색을 나누기 시작, 블록 네 개 쌓기, 간단한 흉내 놀이, 두 가지를 잇는 말을 따른다, 그림책 속 이름을 말한다, 덮개 아래 숨은 것을 찾는다
///   세 돌: 단추·손잡이·움직이는 부분이 있는 장난감을 다룬다, 인형·동물·사람으로 흉내 놀이, 서너 조각 퍼즐, "둘"을 안다, 뚜껑을 돌려 연다
///   네 돌: 색과 숫자 몇 개의 이름, 세는 것을 안다, 같다·다르다를 안다, 카드·판 놀이, 사람을 몸 두세 군데로 그린다, 붓고 자른다
/// 실제로 아이가 해 보면 달라질 수 있다. 어긋난 장난감은 여기서 줄을 옮긴다. 적지 않은 장난감은 18개월 칸에 들어간다.
enum Ages {
    /// 칸마다 그 나이부터 알맞은 장난감(Play.id)
    static let from: [[String]] = [
        // 18개월부터: 누르면 대답하는 것(톡·문지르기·흔들기)
        [
        "mobile", "rattle", "peekaboo", "body", "popup", "knock", "bus", "words", "piano", "hammer", "pullduck",
        "phone", "goodnight", "pump", "kaleido", "harp", "shakers", "choir", "bubbles", "drawing",
        ],
        // 두 돌부터: 끌기·쓸기, 넣고 쌓기, 간단한 흉내, 들여다보는 집
        [
        "jack", "beads", "coinbox", "rings", "nest", "shapes", "top", "fireworks", "blocks", "junction", "pullback",
        "whosound", "freeze", "mimic", "dough", "kite", "weather", "frogs", "puppy", "harvest", "seek", "tug",
        "world", "flashlight", "dressup", "icecream", "cutting", "birthday", "babydoll", "sandbox", "violin",
        "glasses", "dollhouse", "treehouse", "school", "tower", "lighthouse", "vet", "circus", "observatory",
        "bakery", "toyshop", "hall",
        ],
        // 세 돌부터: 끌어다 맞추기·돌리기, 차례가 있는 일, 역할 놀이
        [
        "dolls", "lacing", "colors", "count", "opposites", "robot", "tools", "puzzle", "faces", "coloring", "pour",
        "fishing", "snowman", "dig", "carwash", "doctor", "salon", "laundry", "fire", "post", "sheep", "butterfly",
        "beepath", "dragonfly", "stars", "sweetpotato", "pizza", "tea", "pancake", "garage", "capsule", "camera",
        "yoyo", "accordion", "musicbox",
        ],
        // 네 돌부터: 규칙·기억·셈이 있는 놀이
        [
        "track", "paperplane", "cups", "memory", "stones", "market", "ocarina",
        ],
    ]

    /// 그 칸의 장난감과 그것이 있는 마을. 마을 차례(Seasons.order)대로 늘어놓는다.
    static func toys(_ band: Int) -> [(play: Play, village: String)] {
        let ids = Set(from[band]), listed = Set(from.joined())
        return Seasons.order.flatMap { v in
            Plays.villages[v].all.filter { ids.contains($0.id) || (band == 0 && !listed.contains($0.id)) }.map { ($0, Plays.villages[v].name) }
        }
    }
}

extension PlayVillage {
    /// 놀이와 가운데 건물을 한 줄로
    var all: [Play] { plays + (house.map { [$0] } ?? []) }
}
