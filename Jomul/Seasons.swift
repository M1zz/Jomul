import SwiftUI

/// 시즌 — 이웃 마을은 한꺼번에 열리지 않는다. 출시 때 세 곳이 열려 있고, 그 뒤로 한 달에 한 곳씩 새 시즌으로 열린다.
/// 열린 시즌 안에서도 아이는 한 마을씩 만난다: 처음 한 마을, 그 마을에서 놀이 세 가지를 해 보면 다음 마을이 생긴다(Trips).
/// 아직 만나지 못한 마을의 놀이는 하루에 하나씩 우리 마을로 놀러 온다(오늘 놀러 온 놀이).
///
/// 결제(Store.swift): 우리 마을, 마을마다 장난감 하나, 오늘 놀러 온 놀이는 무료. 나머지는 온 마을 평생권 하나로 연다.
enum Seasons {
    /// 출시할 때 true로 바꾸고 start에 출시일을 넣는다. false인 동안(만드는 중)은 모든 시즌이 열려 있어 전부 놀아 볼 수 있다.
    static let live = false
    /// 첫 시즌이 시작되는 날(출시일)
    static let start = DateComponents(calendar: Calendar(identifier: .gregorian), year: 2027, month: 1, day: 1).date ?? .distantPast

    /// 마을이 열리는 차례(Plays.villages의 번호). 앞의 launch 곳은 출시 때부터 열려 있고, 그 뒤는 시즌마다 하나씩.
    /// 장난감 방·소꿉 마을·물과 바람 → 배움 마당 → 악기 마을 → 놀이 마당 → 아기 방 → 만들기 공방 → 돌봄 마을 → 장난감 가게 → 별밤 마을
    static let order = [0, 8, 4, 2, 10, 6, 1, 3, 5, 9, 7]
    static let launch = 3

    /// (확인용) JOMUL_SEASON=0… : 출시한 것으로 치고 그만큼의 시즌이 지난 상태로 본다
    private static let forced = Int(ProcessInfo.processInfo.environment["JOMUL_SEASON"] ?? "")
    /// (확인용) JOMUL_DAY=0… : 오늘이 며칠째인지(오늘 놀러 온 놀이를 바꿔 본다)
    private static let forcedDay = Int(ProcessInfo.processInfo.environment["JOMUL_DAY"] ?? "")

    /// 출시 뒤 지나간 시즌 수(달마다 하나). 출시 전이면 0.
    static var passed: Int {
        if let forced { return max(0, forced) }
        let months = Calendar(identifier: .gregorian).dateComponents([.month], from: start, to: Date()).month ?? 0
        return max(0, months)
    }
    /// 이번 시즌까지 열린 마을 수
    static var released: Int {
        guard live || forced != nil else { return order.count }
        return min(order.count, launch + passed)
    }
    /// 다음 시즌에 열릴 마을(Plays.villages의 번호). 다 열렸으면 nil
    static var next: Int? { released < order.count ? order[released] : nil }

    /// 왼쪽에서 slot번째로 놓이는 마을(Plays.villages의 번호)
    static func village(at slot: Int) -> Int { order[clamp(slot, 0, order.count - 1)] }
    /// 그 마을이 놓이는 차례
    static func slot(of village: Int) -> Int { order.firstIndex(of: village) ?? 0 }

    /// 오늘이 며칠째인지(기기 시간으로 자정마다 바뀐다)
    static var day: Int {
        if let forcedDay { return forcedDay }
        let cal = Calendar.current
        return cal.dateComponents([.day], from: Date(timeIntervalSinceReferenceDate: 0), to: cal.startOfDay(for: Date())).day ?? 0
    }
    /// 오늘 놀러 온 놀이: 아이가 아직 만나지 못한 마을(reached번째 뒤)의 놀이 가운데 하나. 다 만났으면 모든 놀이 가운데 하나.
    /// 날마다 다른 마을에서 오도록 마을을 돌아가며 고른다.
    static func visitor(reached: Int) -> Play? {
        let store = Store.shared
        // 아직 온 마을을 열지 않았으면: 잠긴 장난감이 하루에 하나씩 놀러 온다(그날은 마음껏 논다)
        var homes = store.owned ? order.dropFirst(max(0, reached)).map { Plays.villages[$0].plays }.filter { !$0.isEmpty }
                                : order.map { Plays.villages[$0].plays.filter { store.locked($0) } }.filter { !$0.isEmpty }
        if homes.isEmpty { homes = Plays.villages.map { $0.plays }.filter { !$0.isEmpty } }
        guard !homes.isEmpty else { return nil }
        let d = max(0, day), from = homes[d % homes.count]
        return from[(d / homes.count) % from.count]
    }
}

/// 다음 시즌에 열릴 마을: 불이 꺼지고 잠들어 있다. 만질 수는 없고, 곧 열린다는 것만 보여 준다.
struct SeasonTeaser: View {
    let village: Int
    var body: some View {
        ZStack {
            OutVillageScene(index: village, active: false) { _ in }
                .allowsHitTesting(false)
            Color(hex: 0x1b2647).opacity(0.62).ignoresSafeArea()
            VStack(spacing: 18) {
                Image(systemName: "moon.zzz.fill").font(.system(size: 76)).foregroundStyle(Color(hex: 0xfbe9a8))
                Text("다음 달에 열려요").font(.title2.weight(.bold)).foregroundStyle(.white)
            }
            .accessibilityElement(children: .combine)
        }
    }
}
