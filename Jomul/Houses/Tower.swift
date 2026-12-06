import SwiftUI

// 오르골 탑 — "만들기 공방" 마을의 건물 놀이.
// 시계공 할아버지·손녀·태엽 로봇·오르골 발레리나·뻐꾸기가 아침·낮·저녁·밤을 산다.
// 방: 0 큰 시계와 종(시계판 앞 발코니, 트인 곳), 1 톱니바퀴 방, 2 작업실, 3 오르골 방, 4 침실, 5 부엌 겸 식탁
// 확인용: JOMUL_PLAY=tower, JOMUL_HOUSE=0…3(때), JOMUL_HOUSE_STORY=bell|waltz|horn|gears|make|plan|rundown|charge|toast|cocoa|soup|alarm|teddy|gram|cuckoo|pendulum|hug|wind|bolt|twirl|pet|march

extension Play {
    static let tower = Play(id: "tower", name: "오르골 탑", hint: "시계공 할아버지의 탑을 들여다봐요.",
                            make: { TowerModel() }, icon: TowerModel.icon)
}

final class TowerModel: HouseModel {
    // 등장인물과 방 번호
    private let gramps = 0, girl = 1, robot = 2, dancer = 3, cuckoo = 4
    private let belfry = 0, gears = 1, shop = 2, music = 3, bedroom = 4, kitchen = 5
    private let seats = [0.63, 0.76, 0.89]
    private let boxLen = 3.4        // 오르골 한 소절(초)

    // 물건들(숫자는 누른 뒤 지난 시간. 9는 가만히 있는 상태)
    private var hourK = 8.0, hourTo = 8.0, whirl = 0.0, bellK = 9.0, doorK = 9.0, hornK = 9.0
    private var gearA = 0.0, gearV = 0.5, squeak = 0.0, oilK = 9.0, pendK = 9.0, dockK = 9.0
    private var making = 0.0, makeWait = 0.0, nextToy = 2, made = [1, 4], shelfK = [Double](repeating: 9, count: 6), planK = 9.0, hammer = 0.0
    private var boxK = 9.0, windK = 9.0, cylA = 0.0, chime = [Double](repeating: 9, count: 5), gramK = 9.0
    private var alarmK = 9.0, teddyK = 9.0
    private var potK = 9.0, smell = 0.0, acc = 0.0, toastT = 0.0, toastK = 9.0, kettleK = 9.0
    private var bowls = [1, 3, 0], clink = [9.0, 9.0, 9.0], munchAcc = 0.0   // 그릇: 0 빈 그릇, 1 수프, 2 토스트, 3 과자, 4 나사(로봇 밥)
    // 로봇 태엽: spring이 다 풀리면 멈춰 서고(down), 누가 와서 감아 준다(rewind 0…1.1)
    private var spring = 1.0, down = false, downT = 0.0, rewind = 9.0
    private var bursts: [(x: Double, y: Double, t: Double, c: Int)] = []
    private var march = [Double](repeating: 0, count: 5)

    // MARK: 등장인물·방·하루

    override func build() {
        let white = vc(0xfbf6ea), metal = vc(0xc9d3da)
        ground = (0xbda9e6, 0xd3c5f2)
        cast = [
            // 시계공 할아버지: 보랏빛 옷에 가죽 앞치마, 옆머리만 남은 흰머리, 금테 안경, 흰 콧수염
            .person(tall: 0.44, voice: 174.6, HLook(
                robe: 0x6b5b95,
                trim: { g, h in
                    g.fill(hbox(-h * 0.13, -h * 0.46, h * 0.26, h * 0.46, h * 0.04), with: .color(vc(0xb9783c)))
                    g.fill(hbox(-h * 0.08, -h * 0.2, h * 0.16, h * 0.1, h * 0.02), with: .color(vc(0x9a6230)))
                    g.fill(ellipsePath(0, -h * 0.34, h * 0.035, h * 0.035), with: .color(.mustard))
                },
                back: { g, r in for s in [-1.0, 1.0] { g.fill(ellipsePath(s * r * 0.92, r * 0.02, r * 0.34, r * 0.46), with: .color(white)) } },
                beard: { g, r in for s in [-1.0, 1.0] { g.fill(ellipsePath(s * r * 0.26, r * 0.4, r * 0.32, r * 0.15, s * 0.3), with: .color(white)) } },
                face: { g, r in
                    for s in [-1.0, 1.0] { g.stroke(ellipsePath(s * r * 0.38, r * 0.05, r * 0.25, r * 0.25), with: .color(vc(0xc99a2e)), lineWidth: max(1.2, r * 0.09)) }
                    g.stroke(hseg(-r * 0.13, r * 0.03, r * 0.13, r * 0.03), with: .color(vc(0xc99a2e)), lineWidth: max(1.2, r * 0.09))
                })),
            // 손녀: 주홍 원피스에 흰 깃, 양 갈래 머리와 노란 리본
            .person(tall: 0.3, voice: 523.25, HLook(
                robe: 0xe8604a,
                trim: { g, h in
                    g.fill(ellipsePath(0, -h * 0.55, h * 0.13, h * 0.07), with: .color(white))
                    for (x, y) in [(-0.1, -0.12), (0.08, -0.22), (-0.02, -0.34), (0.13, -0.06)] { g.fill(ellipsePath(h * x, h * y, h * 0.022, h * 0.022), with: .color(vc(0xfbe3a6))) }
                },
                back: { g, r in for s in [-1.0, 1.0] { g.fill(ellipsePath(s * r * 1.08, r * 0.4, r * 0.3, r * 0.46, s * -0.25), with: .color(vc(0x8a5a2b))) } },
                top: { g, r in
                    var c = g; c.clip(to: ellipsePath(0, 0, r, r))
                    c.fill(ellipsePath(0, -r * 0.8, r * 1.1, r * 0.55), with: .color(vc(0x8a5a2b)))
                    for s in [-1.0, 1.0] { g.fill(hpoly([(s * r * 0.86, -r * 0.5), (s * r * 1.3, -r * 0.78), (s * r * 1.3, -r * 0.22)]), with: .color(.mustard)) }
                })),
            // 태엽 로봇: 네모난 쇠 머리, 머리 위에서 도는 태엽, 가슴에 눈금판
            HActor(tall: 0.38, voice: 330, say: { S.boing(660, 0.3); DispatchQueue.main.asyncAfter(deadline: .now() + 0.14) { S.boing(880, 0.3) } }, look: HLook(
                robe: 0x6f9fc4, skin: 0xc9d3da,
                trim: { g, h in
                    g.fill(hbox(-h * 0.1, -h * 0.44, h * 0.2, h * 0.2, h * 0.03), with: .color(white))
                    g.fill(ellipsePath(0, -h * 0.34, h * 0.06, h * 0.06), with: .color(.coral))
                    g.fill(hbox(-h * 0.25, -h * 0.08, h * 0.5, h * 0.08), with: .color(vc(0x4f7fa8)))
                    for x in [-0.12, 0.0, 0.12] { g.fill(ellipsePath(h * x, -h * 0.04, h * 0.02, h * 0.02), with: .color(.mustard)) }
                },
                top: { g, r in
                    for s in [-1.0, 1.0] { g.fill(hbox(s * r * 1.12 - r * 0.12, -r * 0.2, r * 0.24, r * 0.44, r * 0.06), with: .color(vc(0x8fa3b5))) }
                    g.fill(hbox(-r * 1.04, -r * 0.98, r * 2.08, r * 1.96, r * 0.34), with: .color(metal))
                    g.fill(hbox(-r * 0.8, -r * 0.3, r * 1.6, r * 0.62, r * 0.28), with: .color(vc(0xe6edf1)))
                },
                hat: { [unowned self] g, r in robotKey(g, r) })),
            // 오르골 발레리나와 뻐꾸기
            .animal(size: 0.125, speed: 0.95,
                    say: { S.glass(PENTA[8], 0.45); DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { S.glass(PENTA[9], 0.4) } },
                    paint: { [unowned self] g, v in paintDancer(g, v) }),
            .animal(size: 0.1, speed: 1.8, flies: true,
                    say: { S.boing(659.25, 0.4); DispatchQueue.main.asyncAfter(deadline: .now() + 0.24) { S.boing(523.25, 0.42) } }, paint: TowerModel.paintCuckoo),
        ]
        rooms = [
            // 0 큰 시계와 종, 시계판 앞 발코니. 벽 없이 하늘이 보인다. 여기 올려놓은 인형은 시계 인형처럼 왔다 갔다 한다
            HRoom(wall: nil, shade: nil, walk: 0.1...0.9,
                  spots: [HSpot(0.4, .busy(0)), HSpot(0.5, lift: 0.83, only: [cuckoo]), HSpot(0.5, .sleep, lift: 0.83, only: [cuckoo]), HSpot(0.1, lift: 0.3, only: [cuckoo])]),
            // 1 톱니바퀴 방(로봇의 충전 자리가 있다)
            HRoom(wall: 0xd9d6e6, lamp: 0.84, lampTint: .sage,
                  spots: [HSpot(0.3, .busy(1)), HSpot(0.86, .nap, lift: 0, only: [robot]), HSpot(0.62, lift: 0.86, only: [cuckoo])]),
            // 2 작업실
            HRoom(wall: 0xf3e3c8, lamp: 0.42, lampTint: .mustard, spots: [HSpot(0.36, .busy(2)), HSpot(0.64, .busy(3))]),
            // 3 오르골 방
            HRoom(wall: 0xf6d9e2, lamp: 0.46, lampTint: .plum,
                  spots: [HSpot(0.46, lift: 0.3, only: [dancer]), HSpot(0.46, .nap, lift: 0.3, only: [dancer]), HSpot(0.3, .busy(4))]),
            // 4 침실
            HRoom(wall: 0xd6dcf2, window: 0.84, lamp: 0.62, lampTint: .sky, spots: [HSpot(0.2, .sleep), HSpot(0.5, .sleep)]),
            // 5 부엌 겸 식탁: 왼쪽은 화덕과 조리대, 오른쪽은 식탁
            HRoom(wall: 0xf8ecd0, window: 0.93, lamp: 0.76, lampTint: .coral,
                  spots: seats.map { HSpot($0, .eat) } + [HSpot(0.21, .busy(5)), HSpot(0.36, lift: 0.62, only: [cuckoo])]),
        ]
        // 세로: 탑처럼 네 층(시계와 부엌은 넓게). 가로: 왼쪽에 시계탑, 옆에 공방
        layTall = HLayout(grid: [[0, 0], [1, 2], [3, 4], [5, 5]], shaft: 1, top: 0.25, bottom: 0.925)
        layWide = HLayout(grid: [[0, 1, 2], [3, 4, 5]], shaft: 1, side: 0.1, top: 0.3, bottom: 0.89)
        plan = [
            // 아침: 로봇이 아침을 짓고 할아버지와 손녀는 식탁에, 발레리나는 무대에, 뻐꾸기는 시계 문 앞에
            [.spot(kitchen, 0), .spot(kitchen, 1), .spot(kitchen, 3), .spot(music, 0), .spot(belfry, 1)],
            // 낮: 할아버지는 망치질, 손녀는 색칠, 로봇은 톱니에 기름칠, 뻐꾸기는 난간에
            [.spot(shop, 0), .spot(shop, 1), .spot(gears, 0), .spot(music, 0), .spot(belfry, 3)],
            // 저녁: 할아버지는 시계판을 닦고, 손녀는 종을 치며 놀고, 로봇이 저녁을 짓는다
            [.spot(belfry, 0), .spot(music, 2), .spot(kitchen, 3), .spot(music, 0), .spot(kitchen, 4)],
            // 밤: 모두 잠들고(로봇은 충전 자리에서) 시계만 째깍거린다
            [.spot(bedroom, 0), .spot(bedroom, 1), .spot(gears, 1), .spot(music, 1), .spot(belfry, 2)],
        ]
        pairs = [
            HPair(gramps, girl) { [unowned self] a, b in hug(a, b) },                    // 할아버지와 손녀: 꼭 안아 준다
            HPair(girl, robot) { [unowned self] a, _ in windUp(a) },                     // 손녀와 로봇: 태엽을 감아 준다
            HPair(gramps, robot) { [unowned self] a, b in                                // 할아버지와 로봇: 새 톱니를 끼워 준다
                give(a, b, 4) { [unowned self] in
                    if down { revive() } else { hop(b); play(b, .cheer); say(b) }
                    spring = 1; gearV = 8
                    let p = above(b); stars(p.x, p.y, 5); S.glass(PENTA[8], 0.5)
                }
            },
            HPair(dancer, nil) { [unowned self] a, b in twirl(a, b) },                   // 발레리나와 누구든: 빙그르르 돈다
            HPair(cuckoo, nil) { [unowned self] a, b in pet(a, b) },                     // 뻐꾸기와 누구든
        ]
    }

    override func phaseChanged() {
        hourTo += [10.0, 4, 6, 4][phase]            // 8시 → 12시 → 6시 → 10시
        if phase == 0 { bowls = [1, 3, 0] }
        down = false; spring = 1; rewind = 9; making = 0; toastT = 0; squeak = 0
    }
    override var busyNow: Bool { making > 0 || toastT > 0 || down || squeak > 0 || boxK < boxLen }

    // MARK: 온 식구 이야기

    /// 큰 종: 뻐꾸기가 나와 울고, 로봇이 냄비를 들고 식탁으로, 모두 모여 먹는다
    private func ringBell() {
        bellK = 0; Haptic.buzz(9)
        notes([392, 392, 392], gap: 0.42) { S.bell($0, 0.6) }
        let p = at(belfry, 0.86, up: 0.6)
        tune(p.x, p.y)
        if here(cuckoo, belfry) { hop(cuckoo); play(cuckoo, .startle); say(cuckoo) }
        guard !telling("meal") else { return }
        down = false
        bowls = [0, 0, 0]
        begin(HTale(id: "meal", room: kitchen,
                    places: [gramps: .spot(kitchen, 0), girl: .spot(kitchen, 1), robot: .spot(kitchen, 3), dancer: .at(kitchen, 0.46), cuckoo: .spot(kitchen, 4)],
                    lead: robot, sleepy: true, beats: [
            HBeat(.there(robot, 5)) { [unowned self] in     // 화덕 앞에 닿아 냄비를 젓는다
                guard here(robot, kitchen) else { return }
                potK = 0; hop(robot); S.squish(0.5); say(robot)
            },
            HBeat(.after(1.2)) { [unowned self] in          // 냄비를 들고 식탁으로
                move(robot, .spot(kitchen, 2))
                if free(robot) { dolls[robot].prop = 1 }
            },
            HBeat(.there(robot, 9)) { [unowned self] in dolls[robot].prop = 0; serve(0) },
            HBeat(.after(0.32)) { [unowned self] in serve(1) },
            HBeat(.after(0.32)) { [unowned self] in serve(2) },
            HBeat(.gathered(7)) { [unowned self] in         // 잘 먹겠습니다
                for i in dolls.indices { dolls[i].still = false }
                notes([PENTA[5], PENTA[7], PENTA[8]], gap: 0.1) { S.glass($0, 0.4) }
            },
            HBeat(.after(2.5)) { [unowned self] in          // 뻐꾸기는 부스러기를 노리고, 발레리나는 식탁 앞에서 돈다
                if here(cuckoo, kitchen) { hop(cuckoo); say(cuckoo) }
                if here(dancer, kitchen) { play(dancer, .tilt); say(dancer) }
            },
            HBeat(.after(6)) { [unowned self] in            // 다 먹었다: 그릇이 비고 모두 폴짝
                for (i, d) in dolls.enumerated() where d.settled && d.goal.room == kitchen && d.goal.pose == .eat && planned(i).pose != .eat {
                    if let s = d.goal.spot, s < 3 { bowls[s] = 0; clink[s] = 0 }
                }
                for i in present(kitchen) { hop(i, delay: Double(i) * 0.05) }
                S.boing(523.25, 0.4); S.glass(PENTA[9], 0.4)
            },
        ]))
        for i in [gramps, girl] { dolls[i].still = true }   // 음식이 다 차려질 때까지 수저를 들지 않는다
    }
    private func serve(_ k: Int) {
        bowls[k] = [1, 1, 4][k]; clink[k] = 0
        S.glass(PENTA[5 + k], 0.5); Haptic.buzz(4)
        let p = at(kitchen, seats[k], up: 0.38)
        stars(p.x, p.y, 2)
    }

    /// 오르골 태엽: 발레리나가 무대에 올라 돌고, 모두 오르골 방에 모여 구경하다 손뼉을 친다
    private func windBox() {
        windK = 0; Haptic.buzz(7)
        notes([0, 1, 2, 3, 4].map { Double($0) }, gap: 0.11) { _ in S.tick(2) }
        guard !telling("waltz") else { return }
        down = false
        begin(HTale(id: "waltz", room: music,
                    places: [dancer: .spot(music, 0), gramps: .at(music, 0.13), girl: .at(music, 0.27), robot: .at(music, 0.74), cuckoo: .at(music, 0.86, lift: 0.4)],
                    pace: 1.2, lead: dancer, sleepy: true, beats: [
            HBeat(.there(dancer, 6)) { [unowned self] in    // 무대에 올랐다: 첫 소절
                boxK = 0
                notes([7, 5, 4, 5, 7, 9, 8, 7].map { PENTA[$0] }, gap: 0.4) { S.glass($0, 0.45) }
                let p = at(music, 0.46, up: 0.7)
                tune(p.x, p.y, 2)
            },
            HBeat(.gathered(8)) { [unowned self] in
                for i in present(music) where i != dancer { play(i, .look) }
            },
            HBeat(.after(3.3)) { [unowned self] in          // 둘째 소절: 구경꾼도 몸을 흔든다
                boxK = 0
                notes([5, 7, 8, 9, 8, 7, 5, 5].map { PENTA[$0] }, gap: 0.4) { S.glass($0, 0.45) }
                for i in present(music) where i != dancer { play(i, .dance) }
                let p = at(music, 0.46, up: 0.7)
                tune(p.x, p.y)
            },
            HBeat(.after(3.5)) { [unowned self] in          // 끝: 발레리나가 인사하고 모두 손뼉
                boxK = 9
                for i in present(music) { hop(i, delay: Double(i) * 0.08); if i != dancer { play(i, .cheer) } }
                let p = at(music, 0.46, up: 0.66)
                stars(p.x, p.y, 6); hearts(p.x, p.y - m * 0.1, 2)
                notes([PENTA[5], PENTA[7], PENTA[9]], gap: 0.08) { S.glass($0, 0.45) }
                Haptic.buzz(6)
            },
            HBeat(.after(2.2)) {},
        ]))
    }

    /// 지붕 위 나팔: 팡파르가 울리면 모두 발코니로 나오고, 하늘에 별꽃이 터진다
    private func blowHorn() {
        hornK = 0; Haptic.buzz(8)
        notes([392, 523.25, 659.25, 783.99], gap: 0.13) { S.boing($0, 0.5) }
        let h = hornPoint
        tune(h.x + m * 0.1, h.y - m * 0.1)
        guard !telling("sky") else { return }
        down = false
        begin(HTale(id: "sky", room: belfry,
                    places: [gramps: .at(belfry, 0.2), girl: .at(belfry, 0.32), robot: .at(belfry, 0.7), dancer: .at(belfry, 0.82), cuckoo: .spot(belfry, 1)],
                    pace: 1.25, sleepy: true, beats: [
            HBeat(.gathered(10)) { [unowned self] in
                for i in present(belfry) { play(i, .look) }
                hornK = 0; notes([523.25, 783.99], gap: 0.13) { S.boing($0, 0.5) }
            },
            HBeat(.after(0.8)) { [unowned self] in burst(0) },
            HBeat(.after(0.8)) { [unowned self] in burst(1) },
            HBeat(.after(0.8)) { [unowned self] in          // 마지막 별꽃에 만세
                burst(2)
                for i in present(belfry) { hop(i, delay: Double(i) * 0.08); play(i, .cheer) }
                notes([PENTA[5], PENTA[7], PENTA[9]], gap: 0.08) { S.glass($0, 0.45) }
            },
            HBeat(.after(1.0)) { [unowned self] in burst(3) },
            HBeat(.after(2.2)) {},
        ]))
    }
    private func burst(_ k: Int) {
        let r = rect(belfry), cx = Double(r.midX), base = Double(r.maxY) - m * 1.02
        let dx = [-1.0, 1.05, -0.35, 0.7][k % 4], dy = [0.42, 0.5, 0.78, 0.2][k % 4]
        bursts.append((clamp(cx + dx * m, 30, W - 30), max(26, base - dy * m), 0, k))
        S.pop(); S.glass(PENTA[5 + k % 4], 0.5); Haptic.buzz(6)
    }

    // MARK: 심부름

    /// 로봇을 심부름 보낸다. 태엽이 풀려 서 있으면 못 가고, 감아 줄 사람을 부른다.
    @discardableResult
    private func robotGo(_ to: HPlace, stay: Double, pace: Double = 1.3, then: @escaping () -> Void) -> Bool {
        if down { callHelp(); return false }
        return send(robot, to, stay: stay, pace: pace, then: then)
    }
    /// 그 인형 바로 옆자리
    private func next(to j: Int) -> HPlace {
        let g = dolls[j].goal, wd = max(1, Double(rect(g.room).width)), k = rooms[g.room].walk
        return .at(g.room, clamp(g.fx + (g.fx > 0.5 ? -1 : 1) * m * 0.27 / wd, k.lowerBound, k.upperBound))
    }

    /// 톱니바퀴: 돌리면 탑의 장치가 다 같이 돌다가 삐걱거리고, 로봇이 기름통을 들고 달려와 기름칠한다
    private func spinGears() {
        gearV = 9; S.tick(1); S.wood(PENTA[3], 0.4); Haptic.buzz(6)
        notes([0, 1, 2, 3].map { Double($0) }, gap: 0.09) { _ in S.tick(3) }
        for i in present(gears) { hop(i, delay: 0.1) }
        if squeak <= 0, oilK > 5 { squeak = 1.3 }
    }
    private func creak() {
        notes([1318.5, 1174.7, 1318.5], gap: 0.13) { S.boing($0, 0.28) }
        Haptic.buzz(5)
        let p = at(gears, 0.3, up: 0.56)
        stars(p.x, p.y, 3)
        if here(robot, gears), dolls[robot].goal.spot == 0 { oil(); return }       // 벌써 와 있다
        if robotGo(.spot(gears, 0), stay: 5, pace: 1.7, then: { [unowned self] in oil() }) { dolls[robot].prop = 2 }
    }
    private func oil() {
        dolls[robot].prop = 0; oilK = 0; gearV = 12; spring -= 0.25
        hop(robot); play(robot, .cheer); say(robot)
        S.drop(620, 0.45); notes([PENTA[5], PENTA[7], PENTA[9]], gap: 0.1) { S.glass($0, 0.45) }
        let p = at(gears, 0.3, up: 0.6)
        stars(p.x, p.y, 5)
    }

    /// 시계추: 크게 흔들면 뻐꾸기가 날아와 추 위에 앉아 박자를 탄다
    private func swing() {
        pendK = 0; Haptic.buzz(5)
        notes([PENTA[4], PENTA[1], PENTA[4], PENTA[1]], gap: 0.36) { S.wood($0, 0.5) }
        if send(cuckoo, .spot(gears, 2), stay: 5, pace: 1.3, wait: 0.2, then: { [unowned self] in hop(cuckoo); play(cuckoo, .tilt); say(cuckoo) }) { play(cuckoo, .startle) }
    }

    /// 충전 자리: 로봇이 달려와 잠깐 눈을 붙이고 태엽을 가득 채운다
    private func charge() {
        dockK = 0; S.click(true); Haptic.buzz(5)
        if here(robot, gears), dolls[robot].goal.spot == 1 { dolls[robot].awake = 3; hop(robot); say(robot); spring = 1; return }
        robotGo(.spot(gears, 1), stay: 5, pace: 1.5) { [unowned self] in
            spring = 1; dockK = 0
            notes([PENTA[2], PENTA[4], PENTA[6], PENTA[8]], gap: 0.12) { S.glass($0, 0.4) }
            let p = above(robot); stars(p.x, p.y, 4)
        }
    }

    /// 부품 상자: 할아버지와 손녀가 작업대로 와서 뚝딱뚝딱 새 장난감을 만들어 선반에 놓는다
    private func tapParts() {
        S.knock(.wood, 0.4); S.tick(2); Haptic.buzz(6)
        if making > 0 { for i in present(shop) { hop(i) }; return }
        making = 0.01; makeWait = 0
        for (i, s) in [(gramps, 0), (girl, 1)] {
            if here(i, shop), dolls[i].goal.spot == s, dolls[i].errand <= 0 { hop(i) }
            send(i, .spot(shop, s), stay: 9, pace: i == girl ? 1.6 : 1.3, then: { [unowned self] in hop(i); say(i, 0.3) })
        }
    }
    private func finishToy() {
        let kind = nextToy, slot = made.count % 6
        making = 0; nextToy = (nextToy + 1) % 6; planK = 0
        S.pop(); Haptic.buzz(8)
        for i in [gramps, girl] where here(i, shop) { play(i, .cheer); hop(i); stay(i, 3) }
        let from = at(shop, 0.5, up: 0.6), to = slotPoint(slot)
        toss(10 + kind, from: from, to: (to.x, to.y - m * 0.05), dur: 0.9, spin: 0) { [unowned self] in
            if made.count >= 6 { made.removeAll() }      // 선반이 가득 차면 새 줄을 시작한다
            made.append(kind); shelfK[made.count - 1] = 0
            notes([PENTA[5], PENTA[7], PENTA[8], PENTA[9]], gap: 0.09) { S.glass($0, 0.45) }
            let q = slotPoint(made.count - 1)
            stars(q.x, q.y - m * 0.06, 5)
        }
    }
    /// 선반 칸(화면 좌표, 물건 밑바닥)
    private func slotPoint(_ k: Int) -> (x: Double, y: Double) { at(shop, 0.66 + 0.12 * Double(k % 3), up: k % 6 < 3 ? 0.78 : 0.54) }

    /// 설계도: 다음에 만들 장난감이 바뀌고, 할아버지가 와서 들여다본다
    private func tapPlan() {
        planK = 0; nextToy = (nextToy + 1) % 6
        S.pluck(PENTA[3 + nextToy], 0.4); Haptic.buzz(4)
        guard making <= 0 else { return }
        if here(gramps, shop), abs(dolls[gramps].goal.fx - 0.2) < 0.01 { stay(gramps, 5); hop(gramps); return }
        send(gramps, .at(shop, 0.2), stay: 5, then: { [unowned self] in
            play(gramps, .look); hop(gramps)
            let p = at(shop, 0.2, up: 0.9); stars(p.x, p.y, 3)
        })
    }

    /// 로봇 태엽이 다 풀렸다: 멈춰 서고, 손녀(없으면 할아버지)가 달려와 감아 준다
    private func runDown() {
        guard !down else { return }
        down = true; downT = 0; rewind = 9; dolls[robot].prop = 0
        notes([392, 329.63, 261.63, 196], gap: 0.17) { S.boing($0, 0.4) }
        Haptic.buzz(6)
        callHelp()
    }
    private func callHelp() {
        downT = 0
        guard rewind >= 9, let who = [girl, gramps].first(where: { dolls[$0].held == nil && !dolls[$0].falling }) else { return }
        send(who, next(to: robot), stay: 3.2, pace: 1.6, wait: 0.5, force: true, then: { [unowned self] in windUp(who) })
    }
    /// 태엽 감기: 드르륵드르륵 감으면 로봇이 번쩍 깨어난다(멀쩡할 때 감아 주면 신나서 춤춘다)
    private func windUp(_ by: Int) {
        guard rewind >= 9 else { return }
        rewind = 0
        dolls[by].face = dolls[robot].x >= dolls[by].x ? 1 : -1
        play(by, .ring); Haptic.buzz(5)
        notes([0, 1, 2, 3, 4, 5].map { Double($0) }, gap: 0.16) { _ in S.tick(2) }
    }
    private func revive() {
        let was = down
        down = false; spring = 1; rewind = 9
        dolls[robot].wait = 0; dolls[robot].drowsy = 0
        hop(robot); play(robot, was ? .cheer : .dance); say(robot)
        notes([196, 261.63, 329.63, 392, 523.25], gap: 0.09) { S.boing($0, 0.4) }
        let p = above(robot)
        stars(p.x, p.y, 5); if !was { tune(p.x, p.y) }
        for i in [girl, gramps] where dolls[i].errand > 0 && dolls[i].goal.room == dolls[robot].goal.room { hop(i, delay: 0.15); play(i, .cheer) }
        Haptic.buzz(7)
    }

    /// 축음기: 왈츠가 흐르면 할아버지와 손녀가 와서 춤추고, 발레리나도 돈다
    private func tapGram() {
        gramK = 0; Haptic.buzz(5)
        notes([5, 7, 8, 7, 5, 4, 5, 7].map { PENTA[$0] }, gap: 0.26) { S.pluck($0, 0.45) }
        let p = at(music, 0.8, up: 0.74)
        tune(p.x, p.y)
        for i in present(music) { play(i, i == dancer ? .tilt : .dance) }
        for (i, fx) in [(gramps, 0.16), (girl, 0.32)] where !(dolls[i].goal.room == music && dolls[i].errand > 0) {
            send(i, .at(music, fx), stay: 5, pace: 1.5, then: { [unowned self] in play(i, .dance); hop(i) })
        }
    }

    /// 뻐꾸기 문: 뻐꾸기가 돌아와 뻐꾹뻐꾹 울고, 손녀가 발코니로 올라와 구경한다
    private func callCuckoo() {
        doorK = 0; S.click(true); Haptic.buzz(5)
        let coo: () -> Void = { [unowned self] in
            hop(cuckoo); play(cuckoo, .startle); say(cuckoo)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) { [weak self] in guard let self else { return }; hop(cuckoo); say(cuckoo) }
        }
        if here(cuckoo, belfry), dolls[cuckoo].goal.spot == 1 { coo() } else { send(cuckoo, .spot(belfry, 1), stay: 6, pace: 1.6, then: coo) }
        send(girl, .at(belfry, 0.36), stay: 5, pace: 1.5, wait: 0.4, then: { [unowned self] in play(girl, .cheer); hop(girl); say(girl) })
    }

    /// 자명종: 자던 식구는 깜짝 깨고, 깨어 있을 때는 로봇이 달려와 꺼 준다
    private func ringAlarm() {
        alarmK = 0; Haptic.buzz(8)
        notes([Double](repeating: 1975.5, count: 8), gap: 0.1) { S.bell($0, 0.22) }
        let sleepers = present(bedroom).filter { isAsleep($0) }
        for i in sleepers { dolls[i].awake = 5; hop(i, delay: Double(i) * 0.1); play(i, .startle) }
        if sleepers.isEmpty {
            robotGo(.at(bedroom, 0.72), stay: 3, pace: 1.9) { [unowned self] in
                alarmK = 9; S.click(false); hop(robot); play(robot, .cheer); spring -= 0.2
                let p = at(bedroom, 0.84, up: 0.5); stars(p.x, p.y, 3)
            }
        } else {
            send(cuckoo, .at(bedroom, 0.84, lift: 0.52), stay: 4, pace: 1.4, wait: 0.3, then: { [unowned self] in hop(cuckoo); say(cuckoo) })
        }
    }

    /// 곰 인형: 삑 하고 울면 손녀가 달려와 받아 안는다
    private func tapTeddy() {
        teddyK = 0; S.squish(0.5); S.boing(700, 0.3); Haptic.buzz(4)
        guard !isAsleep(girl) else { return }
        if here(girl, bedroom), dolls[girl].errand > 0 { stay(girl, 4); hop(girl); return }
        send(girl, .at(bedroom, 0.35), stay: 5, pace: 1.6, then: { [unowned self] in
            toss(5, from: at(bedroom, 0.35, up: 0.7), toDoll: girl, dur: 0.5, spin: 0) { [unowned self] in
                play(girl, .hug); dolls[girl].lean = 0; hop(girl)
                let p = above(girl); hearts(p.x, p.y, 3); S.glass(PENTA[8], 0.4)
            }
        })
    }

    /// 토스터: 째깍째깍 하다 빵이 튀어 오르면, 달려온 손녀(또는 부엌에 있던 식구)가 받아먹는다
    private func tapToaster() {
        guard toastT <= 0 else { S.tick(2); return }
        toastT = 0.01; toastK = 9; S.click(true); Haptic.buzz(6)
        if dolls[girl].goal.room != kitchen { send(girl, .at(kitchen, 0.45), stay: 7, pace: 1.6) }
        if send(cuckoo, .spot(kitchen, 4), stay: 7, pace: 1.2, wait: 0.5) { play(cuckoo, .look) }
    }
    private func popToast() {
        toastT = 0; toastK = 0; S.pop(); S.bell(1568, 0.5); Haptic.buzz(8)
        let p = at(kitchen, 0.36, up: 0.5)
        let from = (x: p.x - m * 0.1, y: p.y)
        stars(from.x, from.y, 4)
        if let e = [girl, gramps, cuckoo, robot].first(where: { dolls[$0].held == nil && !dolls[$0].falling && !dolls[$0].moving && dolls[$0].goal.room == kitchen && !isAsleep($0) }) {
            toss(0, from: from, toDoll: e, dur: 0.8) { [unowned self] in fed(e); if e == cuckoo { say(e) } }
            stay(e, 4.5)
        } else {
            let k = bowls.firstIndex(of: 0) ?? 1
            toss(0, from: from, to: at(kitchen, seats[k], up: 0.36), dur: 0.95) { [unowned self] in
                bowls[k] = 2; clink[k] = 0; S.glass(PENTA[5 + k], 0.5); Haptic.buzz(4)
            }
        }
    }
    private func fed(_ i: Int) {
        hop(i); play(i, .munch); Haptic.buzz(4)
        let p = above(i)
        hearts(p.x, p.y, 1)
    }

    /// 주전자: 삐이 하고 끓으면 로봇이 코코아를 타서 할아버지(자고 있으면 손녀)에게 들고 간다
    private func tapKettle() {
        kettleK = 0; Haptic.buzz(6)
        notes([1568, 1760, 1975.5], gap: 0.12) { S.glass($0, 0.35) }
        robotGo(.at(kitchen, 0.3), stay: 4, pace: 1.4) { [unowned self] in
            hop(robot); S.drop(700, 0.4)
            guard let who = [gramps, girl].first(where: { !isAsleep($0) && dolls[$0].held == nil }) else { return }
            let handOver: () -> Void = { [unowned self] in
                dolls[robot].prop = 0; dolls[robot].face = dolls[who].x >= dolls[robot].x ? 1 : -1; spring -= 0.25
                toss(1, from: (dolls[robot].x, dolls[robot].y - height(robot) * 0.7), toDoll: who, dur: 0.5, spin: 0) { [unowned self] in fed(who) }
            }
            if send(robot, next(to: who), stay: 2.5, pace: 1.2, then: handOver) { dolls[robot].prop = 3 }
        }
    }

    /// 냄비: 로봇이 와서 젓고, 빈 그릇마다 수프를 떠 준다
    private func stirPot() {
        potK = 0; S.squish(0.5); Haptic.buzz(5)
        let pot = at(kitchen, 0.11, up: 0.5)
        for _ in 0..<3 { emit(.steam, pot.x + Double.random(in: -0.08...0.08) * m, pot.y, vx: Double.random(in: -8...8), vy: -30, life: 1.2, size: m * 0.03) }
        let ladle: () -> Void = { [unowned self] in
            hop(robot); potK = 0; smell = 3; spring -= 0.2
            for (n, k) in bowls.indices.filter({ bowls[$0] == 0 }).enumerated() {
                toss(2, from: at(kitchen, 0.11, up: 0.5), to: at(kitchen, seats[k], up: 0.36), dur: 0.8 + Double(n) * 0.2, spin: 0) { [unowned self] in
                    bowls[k] = 1; clink[k] = 0; S.glass(PENTA[5 + k], 0.45)
                }
            }
        }
        if here(robot, kitchen), dolls[robot].goal.spot == 3, !down { stay(robot, 5); ladle(); return }
        robotGo(.spot(kitchen, 3), stay: 6, pace: 1.4, then: ladle)
    }

    /// 발레리나를 누구 곁에 놓으면 빙그르르 돌아 보인다
    private func twirl(_ a: Int, _ b: Int) {
        play(a, .tilt); hop(b); say(a)
        if cast[b].isPerson { play(b, .cheer) }
        let p = above(a)
        hearts(p.x, p.y, 2); tune(p.x, p.y, 2)
        notes([PENTA[5], PENTA[7], PENTA[9], PENTA[7]], gap: 0.2) { S.glass($0, 0.4) }
    }

    // MARK: 누르기

    override func tap(_ room: Int, _ p: HTap) {
        switch room {
        case belfry:
            if p.hit(0.86, up: 0.56, r: 0.22) { ringBell() }
            else if abs(p.lx - p.w * 0.5) < max(m * 0.16, 24), p.up > m * 0.8 { callCuckoo() }
            else if hypot(p.lx - p.w * 0.5, p.up - m * 0.47) < m * 0.34 { S.tick(4); advance() }   // 시곗바늘: 때가 바뀐다
        case gears:
            if p.hit(0.62, up: 0.4, r: 0.13) { swing() }
            else if p.hit(0.86, up: 0.3, r: 0.18) { charge() }
            else if p.hit(0.3, up: 0.56, r: 0.3) { spinGears() }
        case shop:
            if p.lx > p.w * 0.58, p.up > m * 0.46 {   // 선반 위 장난감: 까딱
                let col = clamp(Int(((p.lx / p.w - 0.66) / 0.12).rounded()), 0, 2), k = col + (p.up > m * 0.72 ? 0 : 3)
                if k < made.count { shelfK[k] = 0; toySound(made[k]); Haptic.buzz(4) }
            }
            else if p.hit(0.2, up: 0.66, r: 0.2) { tapPlan() }
            else if p.hit(0.5, up: 0.4, r: 0.2) { tapParts() }
            else if p.up < m * 0.3 { S.knock(.wood, 0.3); Haptic.buzz(3) }
        case music:
            if p.hit(0.84, up: 0.46, r: 0.2) { tapGram() }
            else if p.up > m * 0.48, abs(p.lx - p.w * 0.2) < m * 0.2 {   // 벽에 걸린 종 다섯
                let i = clamp(Int(((p.lx - p.w * 0.2) / m / 0.07).rounded()) + 2, 0, 4)
                chime[i] = 0; S.glass(PENTA[3 + i] * 2, 0.5); Haptic.buzz(4)
                if here(girl, music), dolls[girl].goal.spot == 2 { hop(girl) }
            }
            else if hypot(p.lx - p.w * 0.46, p.up - m * 0.18) < m * 0.34 { windBox() }
        case bedroom:
            if p.hit(0.84, up: 0.38, r: 0.17) { ringAlarm() }
            else if p.hit(0.35, up: 0.7, r: 0.17) { tapTeddy() }
            else if p.up < m * 0.3 { S.squish(0.4); Haptic.buzz(3) }   // 폭신한 이불
        default:
            if p.hit(0.11, up: 0.42, r: 0.18) { stirPot() }
            else if abs(p.lx - p.w * 0.36) < m * 0.24, p.up > m * 0.2, p.up < m * 0.6 {
                if p.lx < p.w * 0.36 { tapToaster() } else { tapKettle() }
            }
            else if p.up > m * 0.2, p.up < m * 0.46, let i = seats.indices.min(by: { abs(seats[$0] * p.w - p.lx) < abs(seats[$1] * p.w - p.lx) }), abs(seats[i] * p.w - p.lx) < m * 0.16 {
                bowls[i] = (bowls[i] + 1) % 4; clink[i] = 0
                S.glass(PENTA[5 + i], 0.5); Haptic.buzz(4)
                for j in present(kitchen) where bowls[i] != 0 && dolls[j].goal.spot == i { hop(j); S.crunch(0.2) }   // 그 자리 식구가 새 음식을 반긴다
            }
        }
    }
    override func tapOutside(_ x: Double, _ y: Double) -> Bool {
        let h = hornPoint
        if hypot(x - h.x, y - h.y) < max(m * 0.26, 30) { blowHorn(); return true }
        return false
    }
    private func toySound(_ kind: Int) {
        switch kind {
        case 0: S.boing(330, 0.4)
        case 1: S.boing(880, 0.35); S.squish(0.3)
        case 2: S.tick(3); S.wood(PENTA[7], 0.4)
        case 3: notes([PENTA[4], PENTA[7], PENTA[9]], gap: 0.07) { S.glass($0, 0.35) }
        case 4: S.squish(0.5)
        default: S.drop(PENTA[6], 0.4)
        }
    }

    /// (확인용) JOMUL_HOUSE_STORY=<이름>: 시작 2초 뒤 손 없이 벌어진다
    override func demo(_ name: String) -> [(Double, () -> Void)] {
        func go(_ f: @escaping (TowerModel) -> Void) -> () -> Void { { [unowned self] in f(self) } }
        switch name {
        case "bell": return [(2, go { $0.ringBell() })]
        case "waltz": return [(2, go { $0.windBox() })]
        case "horn": return [(2, go { $0.blowHorn() })]
        case "gears": return [(2, go { $0.spinGears() })]
        case "make": return [(2, go { $0.tapParts() })]
        case "plan": return [(2, go { $0.tapPlan() })]
        case "rundown": return [(2, go { $0.runDown() })]
        case "charge": return [(2, go { $0.charge() })]
        case "toast": return [(2, go { $0.tapToaster() })]
        case "cocoa": return [(2, go { $0.tapKettle() })]
        case "soup": return [(2, go { $0.bowls = [0, 0, 0]; $0.stirPot() })]
        case "alarm": return [(2, go { $0.ringAlarm() })]
        case "teddy": return [(2, go { $0.tapTeddy() })]
        case "gram": return [(2, go { $0.tapGram() })]
        case "cuckoo": return [(2, go { $0.callCuckoo() })]
        case "pendulum": return [(2, go { $0.swing() })]
        case "hug": return [(2, go { $0.beside($0.girl, $0.gramps) })]
        case "wind": return [(2, go { $0.beside($0.girl, $0.robot) })]
        case "bolt": return [(2, go { $0.beside($0.gramps, $0.robot) })]
        case "twirl": return [(2, go { $0.beside($0.girl, $0.dancer) })]
        case "pet": return [(2, go { $0.place($0.girl, $0.belfry, 0.24) }), (4, go { $0.place($0.cuckoo, $0.belfry, 0.3) })]
        case "march": return [(2, go { $0.place($0.girl, $0.belfry, 0.3) }), (2.6, go { $0.place($0.robot, $0.belfry, 0.7) })]
        default: return []
        }
    }

    // MARK: 물건들의 시간

    /// 둥근 지붕이 얹히는 높이(화면 좌표)
    private var roofBase: Double { Double(rect(belfry).maxY) - m * 1.02 }
    /// 지붕 꼭대기 나팔의 입(화면 좌표)
    private var hornPoint: (x: Double, y: Double) { (Double(rect(belfry).midX) + m * 0.22, roofBase - m * 0.54) }

    override func step(_ dt: Double) {
        bellK += dt; doorK += dt; hornK += dt; oilK += dt; pendK += dt; dockK += dt; planK += dt
        boxK += dt; windK += dt; gramK += dt; alarmK += dt; teddyK += dt; potK += dt; toastK += dt; kettleK += dt
        for i in clink.indices { clink[i] += dt }
        for i in chime.indices { chime[i] += dt }
        for i in shelfK.indices { shelfK[i] += dt }
        for i in bursts.indices { bursts[i].t += dt }
        bursts.removeAll { $0.t > 1.5 }
        hourK += (hourTo - hourK) * min(1, dt * 1.6)
        // 톱니: 늘 천천히 돌고, 돌리면 한동안 빨라진다. 빨리 돌 때는 큰 시곗바늘도 오르골 원통도 같이 돈다
        gearA += gearV * dt; gearV += (0.5 - gearV) * min(1, dt * 0.7)
        if gearV > 1.5 { whirl += (gearV - 1.5) * dt * 0.8 }
        cylA += (boxK < boxLen ? 2.2 : 0) * dt + max(0, gearV - 1.5) * dt * 0.3
        if squeak > 0 { squeak -= dt; if squeak <= 0 { squeak = 0; creak() } }
        if oilK < 1.6, Int(T * 60) % 5 == 0 {   // 기름 방울
            let p = at(gears, 0.3, up: 0.5)
            emit(.drop, p.x + m * 0.1, p.y - m * 0.14, vx: Double.random(in: -10...10), vy: -30, life: 0.5, size: 2)
        }
        // 장난감 만들기: 작업대에 누가 와 있어야 망치질이 나아간다
        if making > 0 {
            let hands = [gramps, girl].filter { here($0, shop) && dolls[$0].goal.spot != nil && dolls[$0].errand > 0 }
            if hands.isEmpty {
                makeWait += dt
                if makeWait > 9 { making = 0 }
            } else {
                making += dt; hammer += dt
                if hammer > 0.38 {
                    hammer = 0; S.knock(.wood, 0.22 + Double.random(in: 0...0.1)); if Bool.random() { S.tick(2) }
                    let p = at(shop, 0.5, up: 0.46)
                    emit(.star, p.x + Double.random(in: -0.1...0.1) * m, p.y, vx: Double.random(in: -30...30), vy: -40, life: 0.5, size: 3.5)
                }
                if making > 3.6 { finishToy() }
            }
        }
        // 오르골이 도는 동안 무대의 발레리나 머리 위로 음표
        if boxK < boxLen, Int(T * 60) % 40 == 0 {
            let p = at(music, 0.46, up: 0.66)
            emit(.note, p.x + Double.random(in: -0.2...0.2) * m, p.y, vx: Double.random(in: -14...14), vy: -34, life: 1.2, size: 3.5)
        }
        // 토스터
        if toastT > 0 {
            let was = toastT
            toastT += dt
            if Int(toastT / 0.4) != Int(was / 0.4) { S.tick(Int(toastT / 0.4) % 2 == 0 ? 1 : 3) }
            if toastT > 2.8 { popToast() }
        }
        // 냄비 김과 수프 냄새
        let pot = at(kitchen, 0.11, up: 0.48)
        if (potK < 2.5 || phase == 0), Int(T * 60) % 9 == 0 {
            emit(.steam, pot.x + Double.random(in: -0.07...0.07) * m, pot.y, vx: Double.random(in: -6...6), vy: -24, life: 1.2, size: m * 0.026)
        }
        if smell > 0 {
            smell -= dt; acc += dt * 4
            if acc > 1 { acc = 0; emit(.smell, pot.x + Double.random(in: -0.1...0.1) * m, pot.y - m * 0.08, vx: Double.random(in: -0.1...0.1) * m, vy: -m * Double.random(in: 0.3...0.45), life: 2.4, size: m * 0.04) }
        }
        if kettleK < 2.2, Int(T * 60) % 6 == 0 {
            let k = at(kitchen, 0.36, up: 0.5)
            emit(.steam, k.x + m * 0.16, k.y - m * 0.02, vx: Double.random(in: 4...16), vy: -34, life: 1.1, size: m * 0.026)
        }
        // 식사 중: 냠냠
        if telling("meal"), stage >= 6 {
            munchAcc += dt
            if munchAcc > 0.5, dolls.contains(where: { $0.settled && $0.goal.room == kitchen && $0.goal.pose == .eat }) { munchAcc = 0; S.crunch(0.16 + Double.random(in: 0...0.08)) }
        }
        stepRobot(dt)
        stepMarch(dt)
    }

    /// 로봇 태엽: 깨어서 일하는 동안 조금씩 풀리고, 다 풀리면 그 자리에 멈춰 선다
    private func stepRobot(_ dt: Double) {
        if rewind < 9 {
            rewind += dt
            if rewind >= 1.1 { revive() }
        }
        let d = dolls[robot]
        if down {
            if tale != nil { down = false; return }
            dolls[robot].wait = max(d.wait, 0.4); dolls[robot].drowsy = 2.9; dolls[robot].act = .none
            downT += dt
            if downT > 7, !dolls.contains(where: { $0.kind != robot && $0.errand > 0 && $0.goal.room == d.goal.room }) { callHelp() }
            return
        }
        guard tale == nil, phase != 3, d.goal.pose != .nap, d.goal.pose != .sleep else { return }
        spring -= dt / 80
        if spring <= 0, d.settled, d.errand <= 0, d.goal.pose != .eat { runDown() }
    }

    /// 발코니에 올려놓은 인형은 시계 인형처럼 끝에서 끝으로 왔다 갔다 한다. 돌아설 때마다 땡
    private func stepMarch(_ dt: Double) {
        for i in [gramps, girl, robot, dancer] {
            let d = dolls[i]
            guard tale == nil, d.settled, d.errand <= 0, d.goal.room == belfry, d.goal.spot == nil, d.goal.pose == .stand, !(i == robot && down) else { march[i] = 0; continue }
            march[i] += dt
            guard march[i] > 0.8 else { continue }
            march[i] = 0
            dolls[i].goal.fx = d.goal.fx > 0.5 ? 0.14 + Double(i) * 0.03 : 0.86 - Double(i) * 0.03
            dolls[i].pace = 0.55
            S.glass(PENTA[4 + i], 0.25); S.tick(1)
        }
    }

    // MARK: 건물 겉

    override func paintGround(_ ctx: GraphicsContext) {
        let d = Pen(g: ctx, k: m), y = (bottom - 4) / m
        // 먼 보랏빛 언덕과 둥근 나무
        for (fx, rx, ry) in [(0.08, 0.9, 0.34), (0.94, 0.8, 0.28), (0.5, 1.4, 0.2)] { d.dome(W * fx / m, y + 0.02, rx, ry, vmix(0xd9cdf4, 0x39406e, dark * 0.9)) }
        for (i, fx) in [0.03, 0.97].enumerated() {
            let x = W * fx / m, s = i == 0 ? 1.0 : 0.8
            d.r(x - 0.03 * s, y - 0.3 * s, 0.06 * s, 0.32 * s, 0, vmix(0x8a6238, 0x2c3050, dark * 0.8))
            d.e(x, y - 0.42 * s, 0.2 * s, 0.22 * s, vmix(0x4fb8a0, 0x2a4a66, dark * 0.8)); d.e(x - 0.06 * s, y - 0.48 * s, 0.1 * s, 0.1 * s, vmix(0x7fd0bc, 0x33587a, dark * 0.8))
        }
        super.paintGround(ctx)
        // 건반 무늬 디딤돌
        for i in 0..<Int(W / 22) + 1 where i % 2 == 0 { ctx.fill(hbox(Double(i) * 22, bottom + m * 0.2, 12, 5, 2), with: .color(vc(0xfffaf0, 0.5 - 0.3 * dark))) }
    }

    override func paintShell(_ ctx: GraphicsContext) {
        let cream = vc(0xfffaf0), plum = vc(0x7a62b8), band: [Color] = [vc(0xf2a6b8), vc(0x8fc0e8), vc(0xf5c93a)]
        let walled = [gears, shop, music, bedroom, kitchen]
        // 받침
        ctx.fill(hbox(bx - 18, bottom - 2, bw + 36, m * 0.15, 5), with: .color(plum))
        ctx.fill(hbox(bx - 18, bottom - 2, bw + 36, m * 0.04, 2), with: .color(vc(0x9a84d0)))
        let n = max(4, Int(bw / 34))
        for i in 0...n { ctx.fill(ellipsePath(bx + bw * Double(i) / Double(n), bottom + m * 0.085, m * 0.025, m * 0.025), with: .color(.mustard)) }
        // 크림색 벽과 층마다 다른 색 띠
        for room in walled {
            let r = rect(room)
            ctx.fill(hbox(Double(r.minX) - 10, Double(r.minY) - slab, Double(r.width) + 20, Double(r.height) + slab * 2, 4), with: .color(cream))
        }
        for room in walled {
            let r = rect(room), row = Int(((Double(r.minY) - top) / max(1, rh)).rounded())
            ctx.fill(hbox(Double(r.minX) - 10, Double(r.maxY), Double(r.width) + 20, slab), with: .color(band[(row + 3) % 3]))
            if Double(r.minY) < top + 1 {   // 맨 위층 공방 지붕(가로 화면)
                let rf = min(m * 0.2, top * 0.3)
                ctx.fill(hpoly([(Double(r.minX) - 14, top), (Double(r.minX) + 6, top - rf), (Double(r.maxX) - 6, top - rf), (Double(r.maxX) + 14, top)]), with: .color(plum))
                ctx.fill(hbox(Double(r.minX) - 14, top - 3, Double(r.width) + 28, 5, 2), with: .color(vc(0x5a4a8a)))
            }
        }
        // 탑 옆구리의 큰 태엽(자리가 넉넉할 때만)
        if bx > 44 {
            let r = rect(music), kx = bx - 10, ky = Double(r.minY) + Double(r.height) * 0.45, k = cos(gearA * 1.6)
            ctx.fill(hbox(kx - m * 0.16, ky - m * 0.02, m * 0.16, m * 0.04, 2), with: .color(vc(0xc99a2e)))
            for s in [-1.0, 1.0] { ctx.fill(ellipsePath(kx - m * 0.19, ky + s * m * 0.07 * k, m * 0.05, m * 0.06 * abs(k) + m * 0.015), with: .color(.mustard)) }
        }
        // 시계탑 머리: 주홍 둥근 지붕, 금빛 공, 나팔
        let cx = Double(rect(belfry).midX) / m, by = roofBase / m, d = Pen(g: ctx, k: m)
        d.dome(cx, by, 0.6, 0.38, .coral); d.dome(cx - 0.08, by, 0.3, 0.38, vc(0xf08a76))
        d.r(cx - 0.64, by - 0.03, 1.28, 0.08, 0.04, vc(0xc9503c))
        d.r(cx - 0.012, by - 0.48, 0.024, 0.12, 0, vc(0xc99a2e)); d.e(cx, by - 0.4, 0.05, 0.05, .mustard)
        let toot = hornK < 0.7 ? sin(hornK / 0.7 * .pi) : 0
        var hg = ctx
        hg.translateBy(x: cx * m, y: (by - 0.44) * m); hg.rotate(by: .radians(-0.45 - toot * 0.15 + sin(T * 1.4) * 0.03)); hg.scaleBy(x: 1 + toot * 0.2, y: 1 + toot * 0.2)
        let hp = Pen(g: hg, k: m)
        hp.p([(0, -0.025), (0.26, -0.14), (0.26, 0.14), (0, 0.025)], .mustard); hp.e(0.27, 0, 0.05, 0.15, vc(0xf9dd7a)); hp.e(-0.02, 0, 0.03, 0.035, vc(0xc99a2e))
    }

    override func paintOver(_ ctx: GraphicsContext) {
        // 어두워지면 시계판이 달처럼 환하다
        if dark > 0.1 {
            let p = at(belfry, 0.5, up: 0.47)
            ctx.fill(ellipsePath(p.x, p.y, m * 0.3, m * 0.3), with: .color(vc(0xfff3c4, 0.22 * dark)))
            ctx.fill(ellipsePath(p.x, p.y, m * 0.62, m * 0.62), with: .radialGradient(
                Gradient(colors: [vc(0xffe08a, 0.3 * dark), vc(0xffe08a, 0)]), center: CGPoint(x: p.x, y: p.y), startRadius: m * 0.2, endRadius: m * 0.62))
        }
        // 별꽃
        let hues: [UInt32] = [0xf5c93a, 0xf2a6b8, 0x8fc0e8, 0xfffaf0]
        for b in bursts {
            let k = clamp(b.t / 1.2, 0, 1), out = 1 - (1 - k) * (1 - k), o = clamp(1.4 - b.t, 0, 1), d = Pen(g: ctx, k: m)
            for i in 0..<12 {
                let a = Double(i) * TAU / 12 + Double(b.c), rr = (i % 2 == 0 ? 0.36 : 0.22) * out
                let x = b.x / m + cos(a) * rr, y = b.y / m + sin(a) * rr + k * k * 0.08
                d.star(x, y, 0.05 * (1.2 - k * 0.6), vc(hues[(b.c + i) % 4], o), b.t * 3)
            }
            if b.t < 0.25 { ctx.fill(ellipsePath(b.x, b.y, m * 0.12, m * 0.12), with: .color(vc(0xfffaf0, 1 - b.t * 4))) }
        }
    }

    // MARK: 방

    override func paintRoom(_ g: GraphicsContext, _ room: Int, _ w: Double, _ h: Double, front: Bool) {
        let d = Pen(g: g, k: m)
        switch room {
        case belfry: paintBelfry(d, w / m, h / m, front)
        case gears: paintGears(d, w / m, h / m, front)
        case shop: paintShop(d, w / m, h / m, front)
        case music: paintMusic(d, w / m, h / m, front)
        case bedroom: paintBedroom(d, w / m, h / m, front)
        default: paintKitchen(d, w / m, h / m, front)
        }
    }
    // 아래 그림들은 m을 1로 보는 붓(Pen)으로 그린다: w는 방 너비, Y는 바닥 높이(둘 다 m의 배수)

    private func paintBelfry(_ d: Pen, _ w: Double, _ Y: Double, _ front: Bool) {
        guard !front else { return }
        let cx = w * 0.5, iron = vc(0x6b5b95), cream = vc(0xfffaf0)
        // 발코니 난간과 꽃 상자
        for side in 0..<2 {
            let x0 = side == 0 ? 0 : cx + 0.5, x1 = side == 0 ? cx - 0.5 : w
            guard x1 - x0 > 0.06 else { continue }
            d.r(x0, Y - 0.3, x1 - x0, 0.035, 0.015, iron)
            let n = max(1, Int((x1 - x0) / 0.14))
            for i in 0...n { d.r(x0 + (x1 - x0 - 0.03) * Double(i) / Double(n), Y - 0.3, 0.03, 0.3, 0.01, iron) }
        }
        let fb = (cx - 0.5) * 0.55
        for (i, c) in [Color.coral, .mustard, vc(0xf2a6b8)].enumerated() {
            let x = fb - 0.08 + Double(i) * 0.08, sw = sin(T * 1.5 + Double(i)) * 0.01
            d.l([(x, Y - 0.36), (x + sw, Y - 0.46)], .sage, 0.014); d.e(x + sw, Y - 0.48, 0.035, 0.035, c); d.e(x + sw, Y - 0.48, 0.014, 0.014, cream)
        }
        d.r(fb - 0.14, Y - 0.38, 0.28, 0.08, 0.02, vc(0xb9783c))
        // 시계 집
        d.r(cx - 0.5, Y - 1.03, 1.0, 1.03, 0.02, cream); d.r(cx - 0.5, Y - 1.03, 0.16, 1.03, 0.02, vc(0xffffff))
        d.r(cx - 0.5, Y - 0.09, 1.0, 0.09, 0, vc(0xf2a6b8)); d.r(cx - 0.5, Y - 0.99, 1.0, 0.05, 0, vc(0x8fc0e8, 0.7))
        // 시계판: 누르면 바늘이 돌고 때가 바뀐다
        let fy = Y - 0.47
        d.e(cx, fy, 0.345, 0.345, vc(0xc99a2e)); d.e(cx, fy, 0.32, 0.32, .mustard); d.e(cx, fy, 0.285, 0.285, vc(0xfffdf6))
        for i in 0..<12 {
            let a = Double(i) * TAU / 12, big = i % 3 == 0
            d.e(cx + sin(a) * 0.235, fy - cos(a) * 0.235, big ? 0.024 : 0.012, big ? 0.024 : 0.012, big ? vc(0x7a62b8) : vc(0x2f3b55, 0.6))
        }
        let hh = d.turned(cx, fy, hourK / 12 * TAU), mh = d.turned(cx, fy, hourK * TAU + whirl)
        hh.r(-0.022, -0.15, 0.044, 0.18, 0.02, .ink); mh.r(-0.013, -0.24, 0.026, 0.28, 0.013, .coral)
        d.e(cx, fy, 0.032, 0.032, vc(0xc99a2e))
        // 뻐꾸기 문과 횃대
        let py = Y - 0.83, home = dolls[cuckoo].goal.room == belfry && (dolls[cuckoo].goal.spot == 1 || dolls[cuckoo].goal.spot == 2)
        let open = home || doorK < 1.2
        d.r(cx - 0.08, py - 0.18, 0.16, 0.18, 0.07, vc(0x4a3423))
        if open {
            for s in [-1.0, 1.0] { d.p([(cx + s * 0.08, py - 0.16), (cx + s * 0.15, py - 0.14), (cx + s * 0.15, py + 0.0), (cx + s * 0.08, py - 0.01)], .sage) }
        } else {
            d.r(cx - 0.075, py - 0.175, 0.15, 0.17, 0.065, .sage); d.l([(cx, py - 0.17), (cx, py - 0.01)], vc(0x2f6f62), 0.008)
            for s in [-1.0, 1.0] { d.e(cx + s * 0.02, py - 0.08, 0.01, 0.01, .mustard) }
        }
        d.r(cx - 0.13, py, 0.26, 0.028, 0.012, .walnut)
        // 큰 종: 누르면 식사 시간
        let bxx = w * 0.86, sway = (bellK < 2.4 ? sin(bellK * 13) * exp(-bellK * 1.5) * 0.5 : 0) + (gearV > 3 ? sin(T * 7) * 0.06 : 0)
        d.r(bxx + 0.2, Y - 0.9, 0.045, 0.9, 0.01, .walnut); d.r(cx + 0.5, Y - 0.9, bxx + 0.245 - cx - 0.5, 0.045, 0.01, .walnut)
        d.l([(bxx + 0.2, Y - 0.72), (bxx + 0.08, Y - 0.88)], .walnut, 0.03)
        let bp = d.turned(bxx, Y - 0.86, sway)
        bp.r(-0.02, 0, 0.04, 0.08, 0, vc(0x8a6238)); bp.e(0, 0.12, 0.085, 0.07, .mustard)
        bp.p([(-0.08, 0.1), (0.08, 0.1), (0.17, 0.4), (-0.17, 0.4)], .mustard); bp.p([(0.0, 0.1), (0.08, 0.1), (0.17, 0.4), (0.06, 0.4)], vc(0xe0b02a))
        bp.r(-0.19, 0.38, 0.38, 0.05, 0.02, vc(0xd9a441))
        let cp = d.turned(bxx, Y - 0.6, -sway * 1.4)
        cp.l([(0, 0.1), (0, 0.2)], vc(0x8a6238), 0.016); cp.e(0, 0.22, 0.035, 0.035, vc(0xc99a2e))
        // 바닥
        d.r(-0.06, Y, w + 0.12, slab / m, 0.02, vc(0x7a62b8)); d.r(-0.06, Y, w + 0.12, 0.02, 0, vc(0x9a84d0))
    }

    private func gear(_ d: Pen, _ x: Double, _ y: Double, _ r: Double, _ n: Int, _ a: Double, _ c: Color, _ wall: Color) {
        var pts: [(Double, Double)] = []
        let st = TAU / Double(n)
        for i in 0..<n {
            let a0 = a + Double(i) * st
            for (da, rr) in [(-0.3, 0.84), (-0.2, 1.0), (0.2, 1.0), (0.3, 0.84)] { pts.append((x + cos(a0 + da * st) * r * rr, y + sin(a0 + da * st) * r * rr)) }
        }
        d.p(pts, c); d.e(x, y, r * 0.58, r * 0.58, wall)
        for i in 0..<4 { let b = a + Double(i) * TAU / 4; d.l([(x, y), (x + cos(b) * r * 0.66, y + sin(b) * r * 0.66)], c, r * 0.17) }
        d.e(x, y, r * 0.2, r * 0.2, c); d.e(x, y, r * 0.08, r * 0.08, wall)
    }

    private func paintGears(_ d: Pen, _ w: Double, _ Y: Double, _ front: Bool) {
        guard !front else { return }
        let wall = vc(0xd9d6e6), gx = w * 0.3, gy = Y - 0.56
        // 맞물린 톱니 셋: 큰 것을 누르면 탑의 장치가 다 같이 돈다
        gear(d, gx - 0.2, gy - 0.27, 0.11, 8, -gearA * 2 + 0.2, vc(0xf2a6b8), wall)
        gear(d, gx + 0.23, gy - 0.21, 0.09, 7, -gearA * 2.44 + 0.5, vc(0x8fc0e8), wall)
        gear(d, gx, gy, 0.22, 16, gearA, .mustard, wall)
        if squeak > 0 { d.star(gx + 0.2, gy - 0.05, 0.05, .coral, T * 6) }
        // 기름통(로봇이 들고 있지 않을 때는 바닥에)
        if dolls[robot].prop != 2, !(here(robot, gears) && dolls[robot].goal.spot == 0) { Self.oilCan(d, w * 0.08 + 0.02, Y - 0.07, 0.9) }
        // 시계추: 누르면 크게 흔들린다
        let px = w * 0.62, ang = sin(T * 2.4) * 0.16 + (pendK < 6 ? sin(pendK * 4.4) * exp(-pendK * 0.6) * 0.55 : 0)
        d.r(px - 0.1, Y - 0.88, 0.2, 0.03, 0.01, .walnut)
        for i in -2...2 { d.e(px + Double(i) * 0.1, Y - 0.22 - abs(Double(i)) * 0.02, 0.012, 0.012, vc(0x2f3b55, 0.35)) }
        let pp = d.turned(px, Y - 0.85, ang)
        pp.r(-0.012, 0, 0.024, 0.46, 0, vc(0x8a6238)); pp.e(0, 0.5, 0.085, 0.085, vc(0xc99a2e)); pp.e(0, 0.5, 0.065, 0.065, .mustard); pp.e(-0.02, 0.48, 0.02, 0.02, vc(0xfffaf0, 0.7))
        // 로봇의 충전 자리: 누르면 로봇이 와서 쉰다
        let dx = w * 0.86, on = here(robot, gears) && dolls[robot].goal.spot == 1, pulse = dockK < 1 ? sin(dockK * .pi) * 0.02 : 0
        d.r(dx - 0.12, Y - 0.52, 0.24, 0.5, 0.03, vc(0x8fa3b5)); d.r(dx - 0.09, Y - 0.49, 0.18, 0.2, 0.02, vc(0x5f7388))
        d.e(dx, Y - 0.39, 0.055 + pulse, 0.055 + pulse, on ? vmix(0x4fb8a0, 0xb8f0d8, 0.5 + 0.5 * sin(T * 5)) : vc(0xf5c93a))
        d.p([(dx + 0.01, Y - 0.44), (dx - 0.03, Y - 0.38), (dx, Y - 0.38), (dx - 0.01, Y - 0.34), (dx + 0.03, Y - 0.4), (dx, Y - 0.4)], vc(0xfffaf0))
        for i in 0..<3 { d.r(dx - 0.075 + Double(i) * 0.055, Y - 0.24, 0.04, 0.05, 0.01, i < Int(spring * 3 + 0.99) && !down ? .sage : vc(0x5f7388)) }
        d.r(dx - 0.15, Y - 0.03, 0.3, 0.03, 0.01, vc(0x5f7388))
    }

    private func paintShop(_ d: Pen, _ w: Double, _ Y: Double, _ front: Bool) {
        guard !front else { return }
        // 설계도: 다음에 만들 장난감이 그려져 있다
        let cx = w * 0.2, cy = Y - 0.68, flip = planK < 0.3 ? sin(planK / 0.3 * .pi) * 0.03 : 0
        d.r(cx - 0.17, cy - 0.15 - flip, 0.34, 0.3, 0.015, vc(0x4f7fb8))
        for i in 1..<4 { d.l([(cx - 0.17, cy - 0.15 - flip + Double(i) * 0.075), (cx + 0.17, cy - 0.15 - flip + Double(i) * 0.075)], vc(0xffffff, 0.18), 0.006) }
        for i in 1..<5 { d.l([(cx - 0.17 + Double(i) * 0.068, cy - 0.15 - flip), (cx - 0.17 + Double(i) * 0.068, cy + 0.15 - flip)], vc(0xffffff, 0.18), 0.006) }
        d.e(cx, cy + 0.02 - flip, 0.11, 0.11, vc(0xffffff, 0.22))
        Self.toy(d, nextToy, cx, cy + 0.09 - flip, 0.15)
        for s in [-1.0, 1.0] { d.e(cx + s * 0.14, cy - 0.13 - flip, 0.014, 0.014, .coral) }
        // 선반 두 줄: 만든 장난감이 쌓인다
        for up in [0.78, 0.54] { d.r(w * 0.58, Y - up, w * 0.4, 0.03, 0.01, .beech); d.r(w * 0.58, Y - up + 0.03, w * 0.4, 0.012, 0, vc(0xc99a62)) }
        for (k, kind) in made.enumerated() {
            let x = w * (0.66 + 0.12 * Double(k % 3)), y = Y - (k < 3 ? 0.78 : 0.54)
            let jig = shelfK[k] < 0.8 ? sin(shelfK[k] * 22) * exp(-shelfK[k] * 4) : 0
            let tp = d.turned(x, y, jig * 0.5)
            Self.toy(tp, kind, 0, -abs(jig) * 0.05, min(0.17, w * 0.11))
        }
        // 작업대와 바이스, 부품 상자
        let bx0 = w * 0.5, ty = Y - 0.3
        for s in [-1.0, 1.0] { d.r(bx0 + s * 0.27 - 0.025, ty, 0.05, 0.3, 0, vc(0xb58a58)) }
        d.r(bx0 - 0.27, ty + 0.14, 0.54, 0.03, 0, vc(0xb58a58))
        d.r(bx0 - 0.33, ty - 0.03, 0.66, 0.055, 0.02, .beech); d.r(bx0 - 0.33, ty - 0.03, 0.66, 0.015, 0.007, vc(0xf0dfbf))
        d.r(bx0 - 0.32, ty - 0.1, 0.07, 0.08, 0.01, vc(0x5c6167)); d.r(bx0 - 0.34, ty - 0.07, 0.11, 0.02, 0.01, vc(0x3f4347))
        let work = making > 0, jolt = work ? abs(sin(T * 16)) * 0.008 : 0
        d.r(bx0 - 0.11, ty - 0.14 - jolt, 0.22, 0.12, 0.015, vc(0xc99a62)); d.r(bx0 - 0.12, ty - 0.15 - jolt, 0.24, 0.03, 0.01, vc(0x8a6238))
        if work {       // 상자에서 새 장난감이 조금씩 올라온다
            let k = clamp(making / 3.6, 0, 1)
            Self.toy(d.turned(bx0, ty - 0.15 - k * 0.02, sin(T * 14) * 0.08), nextToy, 0, 0, 0.08 + 0.12 * k)
        } else {
            gear(d, bx0 - 0.04, ty - 0.17, 0.045, 6, T * 0.6, .mustard, vc(0xc99a62)); d.e(bx0 + 0.05, ty - 0.17, 0.03, 0.03, .coral); d.r(bx0 + 0.02, ty - 0.21, 0.014, 0.06, 0.005, vc(0x8fa3b5))
        }
        // 벽에 건 연장
        let hx = w * 0.42
        d.l([(hx - 0.04, Y - 0.62), (hx - 0.04, Y - 0.8)], vc(0x8a6238), 0.022); d.r(hx - 0.09, Y - 0.84, 0.1, 0.05, 0.01, vc(0x5c6167))
        d.l([(hx + 0.05, Y - 0.62), (hx + 0.05, Y - 0.78)], vc(0x8fa3b5), 0.022); d.e(hx + 0.05, Y - 0.81, 0.035, 0.035, vc(0x8fa3b5)); d.e(hx + 0.05, Y - 0.83, 0.016, 0.02, vc(0xf3e3c8))
    }

    private func paintMusic(_ d: Pen, _ w: Double, _ Y: Double, _ front: Bool) {
        guard !front else { return }
        // 벽에 걸린 종 다섯: 누르면 소리가 난다
        let cx0 = w * 0.2, cols: [Color] = [.coral, .mustard, .sage, .sky, .plum]
        d.r(cx0 - 0.19, Y - 0.9, 0.38, 0.03, 0.012, .walnut)
        for i in 0..<5 {
            let sw = chime[i] < 1.4 ? sin(chime[i] * 13) * exp(-chime[i] * 2.6) * 0.4 : 0
            let cp = d.turned(cx0 + Double(i - 2) * 0.07, Y - 0.88, sw), len = 0.14 + Double(i) * 0.035
            cp.l([(0, 0), (0, 0.05)], vc(0x8a6238), 0.008); cp.r(-0.022, 0.05, 0.044, len, 0.02, cols[i]); cp.r(-0.022, 0.05, 0.015, len, 0.008, vc(0xffffff, 0.3))
        }
        // 큰 오르골: 태엽을 감으면 원통이 돌고 무대가 돈다
        let cx = w * 0.46, on = boxK < boxLen, plum = vc(0x7a62b8)
        for s in [-1.0, 1.0] { d.e(cx + s * 0.2, Y - 0.02, 0.04, 0.03, vc(0xc99a2e)) }
        d.r(cx - 0.27, Y - 0.27, 0.54, 0.25, 0.03, plum); d.r(cx - 0.29, Y - 0.3, 0.58, 0.05, 0.02, vc(0x9a84d0))
        d.r(cx - 0.2, Y - 0.22, 0.4, 0.15, 0.02, vc(0x3d3160))
        d.r(cx - 0.17, Y - 0.19, 0.34, 0.07, 0.035, .mustard)
        for i in 0..<9 {      // 원통의 돌기
            let ph = cylA + Double(i) * 0.7, s = sin(ph)
            if cos(ph) > -0.2 { d.e(cx - 0.15 + vrand(i, 3) * 0.3, Y - 0.155 + s * 0.03, 0.011, 0.011, vc(0x8a6238)) }
        }
        for i in 0..<8 { d.r(cx - 0.16 + Double(i) * 0.042, Y - 0.115, 0.022, 0.035 + (on ? abs(sin(cylA * 2 + Double(i))) * 0.012 : 0), 0.005, vc(0xd3dbe2)) }
        for s in [-1.0, 1.0] { d.e(cx + s * 0.235, Y - 0.145, 0.014, 0.014, .mustard) }
        d.e(cx, Y - 0.305, 0.17, 0.03, vc(0xf2a6b8)); d.e(cx, Y - 0.31, 0.13, 0.02, vc(0xf9c9d4))
        if on { for i in 0..<3 { let a = cylA * 1.5 + Double(i) * TAU / 3; d.e(cx + cos(a) * 0.13, Y - 0.31 + sin(a) * 0.018, 0.012, 0.007, .mustard) } }
        let crank = d.turned(cx + 0.29, Y - 0.15, windK < 0.8 ? windK * 12 : cylA * 0.8)
        d.r(cx + 0.27, Y - 0.165, 0.05, 0.03, 0.01, vc(0xc99a2e))
        crank.l([(0.02, 0), (0.02, -0.08)], vc(0xc99a2e), 0.022); crank.e(0.02, -0.09, 0.03, 0.03, .coral)
        // 축음기
        let gx = w * 0.84, bump = gramK < 2.2 ? abs(sin(gramK * 9)) * 0.012 : 0
        for s in [-1.0, 1.0] { d.r(gx + s * 0.09 - 0.015, Y - 0.26, 0.03, 0.26, 0, vc(0xb58a58)) }
        d.r(gx - 0.13, Y - 0.28, 0.26, 0.035, 0.012, .beech)
        d.r(gx - 0.1, Y - 0.37, 0.2, 0.09, 0.02, vc(0x8a5a2b)); d.e(gx - 0.01, Y - 0.375, 0.085, 0.018, .ink); d.e(gx - 0.01, Y - 0.375, 0.025, 0.007, .coral)
        if gramK < 2.2 { d.e(gx - 0.01 + cos(gramK * 6) * 0.05, Y - 0.375 + sin(gramK * 6) * 0.01, 0.01, 0.004, vc(0xffffff, 0.6)) }
        let hn = d.turned(gx + 0.05, Y - 0.39, -2.0 - bump * 4)
        hn.l([(0, 0), (0.1, 0)], vc(0xc99a2e), 0.025)
        hn.p([(0.08, -0.025), (0.24 + bump, -0.12 - bump), (0.24 + bump, 0.12 + bump), (0.08, 0.025)], .coral); hn.e(0.24 + bump, 0, 0.04, 0.12 + bump, vc(0xf08a76))
    }

    private func paintBedroom(_ d: Pen, _ w: Double, _ Y: Double, _ front: Bool) {
        let bedW = min(w * 0.27, 0.42), quilt: [Color] = [vc(0x7a62b8), .coral]
        for (i, s) in rooms[bedroom].spots.enumerated() {
            let x = w * s.fx
            if !front {
                let tp = i == 0 ? 0.46 : 0.4
                d.r(x - bedW / 2, Y - tp, bedW, tp - 0.03, 0.06, .walnut)
                for sgn in [-1.0, 1.0] { d.r(x + sgn * (bedW / 2 - 0.035) - 0.02, Y - 0.06, 0.04, 0.06, 0.01, .walnut) }
                d.e(x, Y - 0.29, bedW * 0.4, 0.07, vc(0xfbf6ea))
            } else {
                d.r(x - bedW / 2, Y - 0.25, bedW, 0.22, 0.05, quilt[i]); d.r(x - bedW / 2, Y - 0.25, bedW, 0.06, 0.03, vc(0xfbf6ea))
                if i == 0 { gear(d, x, Y - 0.11, 0.05, 8, 0.2, vc(0xffffff, 0.4), quilt[i]) } else { d.star(x, Y - 0.11, 0.05, vc(0xffffff, 0.45)) }
            }
        }
        guard !front else { return }
        // 곰 인형이 앉은 선반: 누르면 삑, 손녀가 달려온다
        let sx = w * 0.35, sq = teddyK < 0.5 ? sin(teddyK / 0.5 * .pi) * 0.12 : 0
        d.r(sx - 0.13, Y - 0.62, 0.26, 0.028, 0.01, .beech)
        var tg = d.g
        tg.translateBy(x: sx * m, y: (Y - 0.62) * m); tg.scaleBy(x: 1 + sq, y: 1 - sq)
        Self.toy(Pen(g: tg, k: m), 4, 0, 0, 0.2)
        d.r(sx + 0.07, Y - 0.7, 0.03, 0.08, 0.005, .sky); d.r(sx + 0.1, Y - 0.72, 0.025, 0.1, 0.005, .mustard)
        // 협탁과 자명종
        let nx = w * 0.84, shake = alarmK < 1 ? sin(alarmK * 50) * 0.012 : 0
        d.r(nx - 0.11, Y - 0.27, 0.22, 0.27, 0.02, vc(0xb58a58)); d.r(nx - 0.13, Y - 0.3, 0.26, 0.04, 0.015, .beech); d.e(nx, Y - 0.14, 0.02, 0.02, .mustard)
        for s in [-1.0, 1.0] { d.e(nx + shake + s * 0.055, Y - 0.47, 0.035, 0.03, vc(0xc99a2e)); d.l([(nx + shake + s * 0.04, Y - 0.31), (nx + shake + s * 0.06, Y - 0.3)], .coral, 0.02) }
        d.e(nx + shake, Y - 0.39, 0.085, 0.085, .coral); d.e(nx + shake, Y - 0.39, 0.065, 0.065, vc(0xfffdf6))
        d.l([(nx + shake, Y - 0.39), (nx + shake, Y - 0.435)], .ink, 0.012); d.l([(nx + shake, Y - 0.39), (nx + shake + 0.03, Y - 0.38)], .ink, 0.012)
        if alarmK < 1 { for s in [-1.0, 1.0] { d.l([(nx + s * 0.12, Y - 0.46), (nx + s * 0.16, Y - 0.5)], vc(0xc99a2e), 0.012) } }
    }

    private func paintKitchen(_ d: Pen, _ w: Double, _ Y: Double, _ front: Bool) {
        let ty = Y - 0.3, x0 = w * 0.55, x1 = w * 0.97
        if front {
            // 식탁과 물방울무늬 식탁보
            d.r(x0 + 0.03, ty, 0.05, 0.3, 0, vc(0xb58a58)); d.r(x1 - 0.08, ty, 0.05, 0.3, 0, vc(0xb58a58))
            d.r(x0, ty - 0.03, x1 - x0, 0.065, 0.03, .beech)
            d.r(x0 + 0.03, ty - 0.03, x1 - x0 - 0.06, 0.085, 0.02, vc(0xfbf6ea))
            let n = max(5, Int((x1 - x0) / 0.1))
            for i in 0..<n { d.e(x0 + 0.08 + (x1 - x0 - 0.16) * Double(i) / Double(n - 1), ty + 0.025, 0.014, 0.014, vc(0x9a7fd0, 0.6)) }
            for (i, fx) in seats.enumerated() {
                let x = w * fx, hopY = clink[i] < 0.3 ? -sin(clink[i] / 0.3 * .pi) * 0.05 : 0, py = ty - 0.045 + hopY
                d.e(x, py, 0.075, 0.02, .white); d.e(x, py + 0.004, 0.05, 0.01, vc(0xcfc6b4, 0.6))
                switch bowls[i] {
                case 1:   // 수프
                    d.r(x - 0.05, py - 0.045, 0.1, 0.045, 0.02, vc(0x8fc0e8)); d.e(x, py - 0.045, 0.05, 0.012, vc(0xf5a05a))
                case 2: Self.toast(d, x, py - 0.04, 0.05)
                case 3: d.e(x, py - 0.022, 0.05, 0.022, vc(0xd9a05a)); for k in 0..<3 { d.e(x - 0.022 + Double(k) * 0.022, py - 0.028, 0.007, 0.006, vc(0x6e4a2e)) }
                case 4:   // 나사와 너트(로봇 밥)
                    d.r(x - 0.05, py - 0.04, 0.1, 0.04, 0.018, vc(0x8fa3b5))
                    for k in 0..<3 { d.e(x - 0.03 + Double(k) * 0.03, py - 0.048, 0.016, 0.013, .mustard); d.e(x - 0.03 + Double(k) * 0.03, py - 0.048, 0.006, 0.005, vc(0x8a6238)) }
                default: break
                }
                d.r(x + 0.1, py - 0.05, 0.035, 0.05, 0.008, i == 2 ? vc(0x8fa3b5) : .coral)   // 잔
            }
            return
        }
        for fx in seats {   // 의자
            d.r(w * fx - 0.09, Y - 0.5, 0.18, 0.34, 0.05, vc(0x8f7ac8))
            for sgn in [-1.0, 1.0] { d.r(w * fx + sgn * 0.07 - 0.018, Y - 0.2, 0.036, 0.2, 0, vc(0x8f7ac8)) }
        }
        // 화덕과 수프 냄비: 누르면 로봇이 와서 젓는다
        let sx = w * 0.11, iron = vc(0x5c6167), lid = potK < 0.6 ? sin(potK / 0.6 * .pi) * 0.03 : 0
        d.r(sx - 0.17, Y - 0.3, 0.34, 0.3, 0.04, iron); d.r(sx - 0.19, Y - 0.33, 0.38, 0.05, 0.02, vc(0x3f4347))
        d.r(sx - 0.11, Y - 0.22, 0.22, 0.15, 0.03, vc(0x2c2f33)); d.r(sx - 0.09, Y - 0.2, 0.18, 0.11, 0.02, vc(0xe89a4a, 0.5 + 0.3 * sin(T * 6)))
        d.r(sx - 0.11, Y - 0.46, 0.22, 0.13, 0.03, .coral); d.r(sx - 0.15, Y - 0.43, 0.3, 0.03, 0.015, vc(0xb8452f))
        d.r(sx - 0.12, Y - 0.485 - lid, 0.24, 0.03, 0.015, vc(0xb8452f)); d.e(sx, Y - 0.5 - lid, 0.025, 0.02, .mustard)
        // 조리대: 왼쪽 토스터, 오른쪽 주전자. 위 선반은 뻐꾸기 자리
        let tx = w * 0.36
        for s in [-1.0, 1.0] { d.r(tx + s * 0.15 - 0.02, ty, 0.04, 0.3, 0, vc(0xb58a58)) }
        d.r(tx - 0.2, ty - 0.03, 0.4, 0.05, 0.02, .beech)
        d.r(tx - 0.16, Y - 0.62, 0.32, 0.028, 0.01, .beech)
        for s in [-1.0, 1.0] { d.l([(tx + s * 0.13, Y - 0.6), (tx + s * 0.13, Y - 0.54), (tx + s * 0.16, Y - 0.6)], vc(0xb58a58), 0.014) }
        let ox = tx - 0.1, tick = toastT > 0 ? sin(toastT * 30) * 0.004 : 0, up = toastK < 0.4 ? sin(toastK / 0.4 * .pi) * 0.03 : 0
        if toastT > 0 { for s in [-1.0, 1.0] { Self.toast(d, ox + s * 0.028 + tick, ty - 0.115, 0.03) } }
        d.r(ox - 0.075 + tick, ty - 0.13 - up, 0.15, 0.1, 0.03, vc(0xd3dbe2)); d.r(ox - 0.055 + tick, ty - 0.135 - up, 0.11, 0.016, 0.008, vc(0x5c6167))
        d.r(ox + 0.07 + tick, ty - (toastT > 0 ? 0.07 : 0.11), 0.03, 0.02, 0.008, .coral)
        d.e(ox - 0.035 + tick, ty - 0.07 - up, 0.022, 0.022, .mustard)
        d.l([(ox - 0.035 + tick, ty - 0.07 - up), (ox - 0.035 + tick + sin(toastT * 2.2) * 0.016, ty - 0.07 - up - cos(toastT * 2.2) * 0.016)], .ink, 0.006)
        let kx = tx + 0.1, shake = kettleK < 1.6 ? sin(kettleK * 40) * 0.006 : 0
        d.e(kx + shake, ty - 0.1, 0.085, 0.075, .sage); d.r(kx - 0.055 + shake, ty - 0.05, 0.11, 0.025, 0.01, vc(0x2f8f7c))
        d.p([(kx + 0.065 + shake, ty - 0.11), (kx + 0.14 + shake, ty - 0.165), (kx + 0.14 + shake, ty - 0.14), (kx + 0.075 + shake, ty - 0.07)], .sage)
        d.e(kx + shake, ty - 0.18, 0.018, 0.018, .walnut)
        Pen(g: d.g, k: m).arc(kx + shake, ty - 0.155, 0.055, .walnut, 0.016)
    }

    // MARK: 손에 든 것, 하는 일, 날아가는 것

    private static func toast(_ d: Pen, _ x: Double, _ y: Double, _ s: Double) {
        d.r(x - s, y - s * 0.8, s * 2, s * 1.8, s * 0.35, vc(0xb9783c)); d.r(x - s * 0.76, y - s * 0.58, s * 1.52, s * 1.34, s * 0.25, vc(0xf0c988))
    }
    private static func oilCan(_ d: Pen, _ x: Double, _ y: Double, _ s: Double) {
        d.p([(x - 0.05 * s, y - 0.06 * s), (x + 0.05 * s, y - 0.06 * s), (x + 0.065 * s, y + 0.07 * s), (x - 0.065 * s, y + 0.07 * s)], .coral)
        d.l([(x + 0.03 * s, y - 0.05 * s), (x + 0.15 * s, y - 0.14 * s)], vc(0x8fa3b5), 0.02 * s); d.r(x - 0.03 * s, y - 0.09 * s, 0.06 * s, 0.035 * s, 0.01 * s, vc(0xb8452f))
        d.e(x, y + 0.01 * s, 0.025 * s, 0.03 * s, vc(0xfbf6ea))
    }
    /// 선반에 쌓이는 장난감(밑바닥 가운데가 원점, s는 크기): 0 자동차, 1 오리, 2 팽이, 3 로켓, 4 곰, 5 돛단배
    private static func toy(_ d: Pen, _ kind: Int, _ x: Double, _ y: Double, _ s: Double) {
        switch kind {
        case 0:
            d.r(x - s * 0.5, y - s * 0.42, s, s * 0.3, s * 0.1, .coral); d.r(x - s * 0.28, y - s * 0.66, s * 0.5, s * 0.3, s * 0.1, .coral)
            d.r(x - s * 0.2, y - s * 0.6, s * 0.34, s * 0.18, s * 0.05, vc(0xcfe8f5))
            for sg in [-1.0, 1.0] { d.e(x + sg * s * 0.28, y - s * 0.12, s * 0.13, s * 0.13, .ink); d.e(x + sg * s * 0.28, y - s * 0.12, s * 0.05, s * 0.05, .mustard) }
        case 1:
            d.e(x - s * 0.06, y - s * 0.26, s * 0.4, s * 0.26, .mustard); d.p([(x - s * 0.36, y - s * 0.3), (x - s * 0.56, y - s * 0.52), (x - s * 0.3, y - s * 0.44)], .mustard)
            d.e(x + s * 0.24, y - s * 0.56, s * 0.2, s * 0.2, .mustard); d.p([(x + s * 0.4, y - s * 0.6), (x + s * 0.6, y - s * 0.54), (x + s * 0.4, y - s * 0.48)], .coral)
            d.e(x + s * 0.28, y - s * 0.6, s * 0.04, s * 0.04, .ink); d.e(x - s * 0.08, y - s * 0.26, s * 0.2, s * 0.12, vc(0xe0b02a))
        case 2:
            d.p([(x - s * 0.4, y - s * 0.56), (x + s * 0.4, y - s * 0.56), (x, y)], .sage); d.r(x - s * 0.42, y - s * 0.66, s * 0.84, s * 0.14, s * 0.06, vc(0xfbf6ea))
            d.r(x - s * 0.34, y - s * 0.72, s * 0.68, s * 0.08, s * 0.04, .coral); d.r(x - s * 0.04, y - s * 0.94, s * 0.08, s * 0.24, s * 0.03, vc(0x8a6238))
        case 3:
            for sg in [-1.0, 1.0] { d.p([(x + sg * s * 0.14, y - s * 0.4), (x + sg * s * 0.36, y), (x + sg * s * 0.12, y - s * 0.08)], .coral) }
            d.r(x - s * 0.17, y - s * 0.78, s * 0.34, s * 0.74, s * 0.14, vc(0xfbf6ea)); d.p([(x - s * 0.17, y - s * 0.7), (x, y - s * 1.02), (x + s * 0.17, y - s * 0.7)], .coral)
            d.e(x, y - s * 0.5, s * 0.09, s * 0.09, .sky)
        case 4:
            let fur = vc(0xb9783c)
            for sg in [-1.0, 1.0] { d.e(x + sg * s * 0.24, y - s * 0.86, s * 0.1, s * 0.1, fur); d.e(x + sg * s * 0.28, y - s * 0.08, s * 0.12, s * 0.09, fur); d.e(x + sg * s * 0.3, y - s * 0.36, s * 0.09, s * 0.12, fur) }
            d.e(x, y - s * 0.28, s * 0.28, s * 0.28, fur); d.e(x, y - s * 0.24, s * 0.16, s * 0.17, vc(0xe6c89a))
            d.e(x, y - s * 0.66, s * 0.26, s * 0.24, fur); d.e(x, y - s * 0.6, s * 0.12, s * 0.09, vc(0xe6c89a))
            for sg in [-1.0, 1.0] { d.e(x + sg * s * 0.1, y - s * 0.72, s * 0.03, s * 0.035, .ink) }
            d.e(x, y - s * 0.63, s * 0.035, s * 0.025, .ink)
        default:
            d.p([(x - s * 0.5, y - s * 0.3), (x + s * 0.5, y - s * 0.3), (x + s * 0.34, y), (x - s * 0.34, y)], .sky); d.r(x - s * 0.5, y - s * 0.32, s, s * 0.07, s * 0.03, vc(0x3a82b8))
            d.r(x - s * 0.025, y - s * 0.95, s * 0.05, s * 0.65, 0, vc(0x8a6238)); d.p([(x + s * 0.04, y - s * 0.92), (x + s * 0.42, y - s * 0.4), (x + s * 0.04, y - s * 0.4)], vc(0xfbf6ea))
            d.p([(x - s * 0.04, y - s * 0.8), (x - s * 0.3, y - s * 0.4), (x - s * 0.04, y - s * 0.4)], .mustard)
        }
    }

    override func busy(_ g: GraphicsContext, _ n: Int, _ h: Double, _ t: Double, _ hands: inout [(Double, Double)]) {
        let twid = h * 0.14, ty = -h * 0.56
        switch n {
        case 0:   // 시계판 닦기
            let hx = twid + h * 0.22 + cos(t * 5) * h * 0.05, hy = ty - h * 0.06 + sin(t * 5) * h * 0.05
            g.fill(hbox(hx - h * 0.05, hy - h * 0.04, h * 0.12, h * 0.09, h * 0.02), with: .color(vc(0xfbf6ea)))
            hands[1] = (hx, hy)
        case 1:   // 기름칠: 기름통을 기울인다
            let hx = twid + h * 0.12, hy = ty - h * 0.02 + sin(t * 3) * h * 0.02
            var c = g
            c.translateBy(x: hx + h * 0.06, y: hy - h * 0.08); c.rotate(by: .radians(-0.5 + sin(t * 3) * 0.2))
            Self.oilCan(Pen(g: c, k: h), 0, 0, 1.5)
            hands[1] = (hx, hy)
        case 2:   // 망치질
            let k = abs(sin(t * 6)), hx = twid + h * 0.12, hy = ty + h * 0.08 - k * h * 0.14
            var c = g
            c.translateBy(x: hx, y: hy); c.rotate(by: .radians(0.5 - k * 0.9))
            c.stroke(hseg(0, 0, h * 0.02, -h * 0.24), with: .color(vc(0x8a6238)), style: StrokeStyle(lineWidth: h * 0.035, lineCap: .round))
            c.fill(hbox(-h * 0.08, -h * 0.3, h * 0.2, h * 0.09, h * 0.02), with: .color(vc(0x5c6167)))
            hands[1] = (hx, hy)
        case 3:   // 색칠: 붓을 살살
            let hx = -twid - h * 0.12 + cos(t * 4) * h * 0.04, hy = ty + h * 0.06 + sin(t * 4) * h * 0.04
            g.stroke(hseg(hx, hy, hx - h * 0.18, hy - h * 0.1), with: .color(vc(0x8a6238)), style: StrokeStyle(lineWidth: h * 0.03, lineCap: .round))
            g.fill(ellipsePath(hx - h * 0.2, hy - h * 0.11, h * 0.045, h * 0.035, 0.5), with: .color(.sky))
            hands[0] = (hx, hy)
        case 4:   // 종 치기: 작은 채를 톡톡
            let k = abs(sin(t * 4)), hx = -twid - h * 0.1, hy = ty - h * 0.1 - k * h * 0.08
            g.stroke(hseg(hx, hy, hx - h * 0.2, hy - h * 0.22 + k * h * 0.06), with: .color(vc(0x8a6238)), style: StrokeStyle(lineWidth: h * 0.03, lineCap: .round))
            g.fill(ellipsePath(hx - h * 0.2, hy - h * 0.22 + k * h * 0.06, h * 0.05, h * 0.05), with: .color(.coral))
            hands[0] = (hx, hy)
        default:  // 냄비 젓기
            let hx = -twid - h * 0.16 + cos(t * 5) * h * 0.05, hy = ty + h * 0.04 + sin(t * 5) * h * 0.02
            hands[0] = (hx, hy)
            g.stroke(hseg(hx, hy, hx - h * 0.14, hy + h * 0.2), with: .color(vc(0xb58a58)), style: StrokeStyle(lineWidth: h * 0.035, lineCap: .round))
        }
    }

    override func carry(_ g: GraphicsContext, _ prop: Int, _ h: Double) {
        switch prop {
        case 1:   // 김 나는 수프 냄비
            g.fill(hbox(-h * 0.15, -h * 0.11, h * 0.3, h * 0.14, h * 0.03), with: .color(.coral))
            g.fill(hbox(-h * 0.2, -h * 0.09, h * 0.4, h * 0.03, h * 0.015), with: .color(vc(0xb8452f)))
            g.fill(ellipsePath(0, -h * 0.11, h * 0.15, h * 0.03), with: .color(vc(0xf5a05a)))
            for i in 0..<2 { let f = (T * 0.8 + Double(i) * 0.5).truncatingRemainder(dividingBy: 1); g.fill(ellipsePath(Double(i) * h * 0.1 - h * 0.05, -h * 0.14 - f * h * 0.2, h * 0.03 + f * h * 0.03, h * 0.03 + f * h * 0.03), with: .color(.white.opacity(0.6 * (1 - f)))) }
        case 2: Self.oilCan(Pen(g: g, k: h), 0, -0.06, 1.6)
        default:  // 쟁반 위 코코아
            let d = Pen(g: g, k: h)
            d.r(-0.17, 0, 0.34, 0.03, 0.012, vc(0x8fa3b5)); d.r(-0.06, -0.11, 0.12, 0.11, 0.025, vc(0xfbf6ea)); d.r(-0.06, -0.11, 0.12, 0.03, 0.01, vc(0x8a5c36))
            let f = (T * 0.8).truncatingRemainder(dividingBy: 1)
            d.e(0, -0.15 - f * 0.16, 0.03 + f * 0.03, 0.03 + f * 0.03, vc(0xffffff, 0.6 * (1 - f)))
        }
    }

    override func paintToss(_ g: GraphicsContext, _ kind: Int) {
        let d = Pen(g: g, k: m)
        switch kind {
        case 0: Self.toast(d, 0, 0, 0.05)                     // 토스트
        case 1:                                               // 코코아 잔
            d.r(-0.035, -0.035, 0.07, 0.07, 0.015, vc(0xfbf6ea)); d.r(-0.035, -0.035, 0.07, 0.02, 0, vc(0x8a5c36))
            Pen(g: d.turned(0.035, 0, .pi / 2).g, k: m).arc(0, 0, 0.022, vc(0xfbf6ea), 0.012)
        case 2:                                               // 수프 한 국자
            d.e(0, 0, 0.04, 0.03, vc(0xf5a05a)); d.e(-0.012, -0.01, 0.012, 0.008, vc(0xffffff, 0.5))
        case 4: gear(d, 0, 0, 0.05, 7, T * 4, .mustard, vc(0xc99a2e))   // 새 톱니
        case 5: Self.toy(d, 4, 0, 0.08, 0.18)                 // 곰 인형
        default: Self.toy(d, max(0, kind - 10) % 6, 0, 0.07, 0.17)      // 갓 만든 장난감
        }
    }

    // MARK: 로봇 태엽, 발레리나, 뻐꾸기

    /// 로봇 머리 위 태엽: 멀쩡하면 천천히 돌고, 풀리면 멈추고, 감는 동안에는 빠르게 돈다
    private func robotKey(_ g: GraphicsContext, _ r: Double) {
        let a = rewind < 1.1 ? rewind * 16 : (down ? 1.1 : T * 2.6), k = cos(a)
        g.fill(hbox(-r * 0.07, -r * 1.42, r * 0.14, r * 0.48, r * 0.04), with: .color(vc(0xc99a2e)))
        for s in [-1.0, 1.0] { g.fill(ellipsePath(s * r * 0.3 * k, -r * 1.56, r * 0.26 * abs(k) + r * 0.07, r * 0.24), with: .color(.mustard)) }
        for s in [-1.0, 1.0] { g.fill(ellipsePath(s * r * 0.3 * k, -r * 1.56, r * 0.12 * abs(k), r * 0.11), with: .color(vc(0xc99a2e))) }
        if down { g.fill(ellipsePath(0, -r * 0.3, r * 0.5, r * 0.08), with: .color(vc(0x8fa3b5, 0.5))) }
    }

    /// 오르골 발레리나(발밑이 원점). 오르골이 울리거나 누가 반기면 팔을 올리고 빙그르르 돈다
    private func paintDancer(_ g: GraphicsContext, _ v: HView) {
        let pink = vc(0xf2a6b8), deep = vc(0xe0708f), skin = vc(0xf6dcc0), hair = vc(0x6e4a2e)
        let me = dolls[dancer]
        let onStage = me.goal.room == music && me.goal.spot == 0 && !v.moving && boxK < boxLen
        let spin = !v.held && !v.asleep && (v.act == .tilt || onStage)
        var q = g
        if spin { let s = cos(v.t * 6.5); q.scaleBy(x: abs(s) < 0.28 ? (s < 0 ? -0.28 : 0.28) : s, y: 1) }
        let d = Pen(g: q, k: v.c)
        if v.asleep {   // 주저앉아 고개를 숙였다
            d.e(0, -0.2, 0.7, 0.2, pink); d.e(0, -0.25, 0.46, 0.12, vc(0xf9c9d4))
            d.p([(-0.18, -0.24), (0.18, -0.24), (0.2, -0.72), (-0.1, -0.72)], deep)
            d.l([(-0.12, -0.66), (0.3, -0.34)], skin, 0.08)
            let hd = d.turned(0.16, -0.9, 0.5)
            hd.e(0, 0, 0.27, 0.27, skin); hd.dome(0, -0.04, 0.28, 0.26, hair); hd.e(0, -0.33, 0.12, 0.11, hair)
            for s in [-1.0, 1.0] { hd.l([(s * 0.1 - 0.035, 0.05), (s * 0.1 + 0.035, 0.05)], .ink, 0.025) }
            return
        }
        let tip = v.moving ? abs(sin(v.t * 13)) * 0.07 : 0, up = spin || v.held || v.act == .cheer || v.act == .startle
        // 다리와 토슈즈
        d.l([(-0.07, -0.72), (-0.05, -0.04 - tip)], skin, 0.09); d.e(-0.05, -0.04 - tip, 0.07, 0.05, deep)
        if up { d.l([(0.07, -0.72), (0.26, -0.5), (0.1, -0.3)], skin, 0.09); d.e(0.1, -0.29, 0.06, 0.05, deep) }
        else { d.l([(0.07, -0.72), (0.12, -0.04 - (v.moving ? 0.07 - tip : 0))], skin, 0.09); d.e(0.13, -0.04 - (v.moving ? 0.07 - tip : 0), 0.07, 0.05, deep) }
        // 튀튀와 몸
        d.e(0, -0.76, 0.62, 0.17 + (spin ? 0.04 : 0), pink); d.e(0, -0.8, 0.42, 0.1, vc(0xf9c9d4))
        d.p([(-0.19, -0.78), (0.19, -0.78), (0.15, -1.26), (-0.15, -1.26)], deep)
        for s in [-1.0, 1.0] {
            if up { d.l([(s * 0.15, -1.2), (s * 0.4, -1.56), (s * 0.1, -1.98)], skin, 0.07) }
            else { d.l([(s * 0.15, -1.2), (s * 0.42, -1.0), (s * 0.2, -0.84 + sin(v.t * 2 + s) * 0.02)], skin, 0.07) }
        }
        // 머리: 올림머리와 작은 왕관
        let nod = v.act == .munch ? sin(v.actT * 9) * 0.03 : 0
        d.e(0, -1.52 + nod, 0.27, 0.27, skin); d.dome(0, -1.57 + nod, 0.28, 0.25, hair); d.e(0, -1.87 + nod, 0.13, 0.12, hair)
        d.p([(-0.1, -1.74 + nod), (-0.06, -1.86 + nod), (0, -1.77 + nod), (0.06, -1.86 + nod), (0.1, -1.74 + nod)], .mustard)
        for s in [-1.0, 1.0] { d.e(s * 0.1, -1.5 + nod, 0.035, 0.045, .ink); d.e(s * 0.17, -1.42 + nod, 0.05, 0.03, vc(0xe9867a, 0.5)) }
        d.e(0, -1.39 + nod, 0.04, 0.02, vc(0xd0694f))
    }

    private static func paintCuckoo(_ g: GraphicsContext, _ v: HView) {
        let c = v.c, blue = vc(0x5f8fc8), deep = vc(0x3f6a9c), belly = vc(0xfbf6ea), d = Pen(g: g, k: c)
        if v.asleep {   // 웅크리고 부리를 파묻었다
            d.e(0, -0.42, 0.62, 0.44, blue); d.e(-0.1, -0.5, 0.42, 0.28, deep, 0.1); d.e(0.3, -0.7, 0.3, 0.27, blue)
            var e = Path(); e.addArc(center: CGPoint(x: c * 0.38, y: -c * 0.72), radius: c * 0.08, startAngle: .radians(0.2), endAngle: .radians(.pi - 0.2), clockwise: false)
            g.stroke(e, with: .color(.ink), style: StrokeStyle(lineWidth: 1.2, lineCap: .round))
            return
        }
        let fly = v.moving || v.held
        if !fly { for x in [-0.08, 0.14] { d.l([(x, -0.3), (x, 0), (x + 0.12, 0)], vc(0xf28a3a), 0.07) } }
        d.p([(-0.4, -0.7), (-1.0, -1.05), (-0.86, -0.56), (-0.5, -0.48)], deep)
        d.e(0, -0.62, 0.6, 0.42, blue); d.e(0.14, -0.5, 0.36, 0.26, belly)
        for i in 0..<3 { d.l([(0.0 + Double(i) * 0.12, -0.56 + Double(i) * 0.03), (0.08 + Double(i) * 0.12, -0.38 + Double(i) * 0.02)], vc(0x3f6a9c, 0.5), 0.03) }
        if fly {
            let f = sin(v.t * 18)
            d.p([(-0.3, -0.72), (0.26, -0.72), (-0.22, -0.72 - 0.95 * f)], deep)
        } else { d.e(-0.12, -0.66, 0.4, 0.22, deep, 0.2) }
        var hg = g
        hg.translateBy(x: c * 0.46, y: -c * 1.04)
        if v.act == .tilt { hg.rotate(by: .radians(sin(v.actT * 4.4) * 0.4 * min(1, (2.6 - v.actT) / 0.4))) }
        let hd = Pen(g: hg, k: c), open = v.act == .munch ? abs(sin(v.actT * 9)) * 0.14 : (v.act == .startle ? 0.16 : 0)
        hd.p([(-0.1, -0.24), (-0.02, -0.5), (0.1, -0.26)], .coral)
        hd.e(0, 0, 0.31, 0.29, blue)
        hd.p([(0.22, -0.08 - open * 0.4), (0.62, 0.0 - open), (0.24, 0.05)], .mustard); hd.p([(0.22, 0.03), (0.58, 0.04 + open), (0.24, 0.13)], vc(0xe0a52a))
        let eye = v.act == .startle ? 1.5 : 1.0
        hd.e(0.07, -0.06, 0.06 * eye, 0.075 * eye, .ink); hd.e(0.05, -0.09, 0.02, 0.02, .white)
    }

    // MARK: 마을에 놓이는 그림(문 앞에서 손 흔드는 식구들. 100×100 칸, 땅은 y≈86)

    static func icon(_ g: GraphicsContext, _ t: Double) {
        let d = Pen(g: g, k: 1), skin = vc(0xf0d9b5), white = vc(0xfbf6ea)
        // 시계공 할아버지
        let b = abs(sin(t * 2.2)) * 2
        d.e(15, 89, 11, 2.4, vc(0x2f3b55, 0.12))
        d.p([(5, 88), (9, 66 - b), (21, 66 - b), (25, 88)], vc(0x6b5b95)); d.r(11, 69 - b, 8, 19 + b, 1.5, vc(0xb9783c))
        for s in [-1.0, 1.0] { d.e(15 + s * 7, 60 - b, 2.6, 3.4, white) }
        d.e(15, 59 - b, 7.6, 7.6, skin)
        for s in [-1.0, 1.0] { d.e(15 + s * 2.2, 62.4 - b, 2.6, 1.2, white); d.e(15 + s * 2.9, 58.6 - b, 0.9, 1.2, .ink) }
        for s in [-1.0, 1.0] { g.stroke(ellipsePath(15 + s * 2.9, 58.8 - b, 2.1, 2.1), with: .color(vc(0xc99a2e)), lineWidth: 0.8) }
        d.e(27, 70 - b + sin(t * 9) * 1.6, 2.2, 2.2, skin)
        // 폴짝거리는 태엽 로봇
        let h = abs(sin(t * 2.6 + 1)) * 5, metal = vc(0xc9d3da), k = cos(t * 3)
        d.e(84, 89, 9, 2, vc(0x2f3b55, 0.12))
        d.p([(75, 88 - h), (78, 72 - h), (90, 72 - h), (93, 88 - h)], vc(0x6f9fc4)); d.r(80.5, 75 - h, 7, 6, 1, white); d.e(84, 78 - h, 1.8, 1.8, .coral)
        d.r(77.4, 59 - h, 13.2, 12.6, 2.6, metal)
        d.r(83.4, 53 - h, 1.2, 6, 0, vc(0xc99a2e))
        for s in [-1.0, 1.0] { d.e(84 + s * 2.2 * k, 52 - h, 2 * abs(k) + 0.6, 1.9, .mustard) }
        for s in [-1.0, 1.0] { d.e(84 + s * 2.6, 64.6 - h, 0.9, 1.15, .ink) }
        d.e(72, 76 - h + sin(t * 11) * 1.6, 1.9, 1.9, metal)
        // 문 위를 맴도는 뻐꾸기
        let gx = 50 + sin(t * 0.9) * 16, gy = 26 + cos(t * 1.8) * 4, f = sin(t * 9) * 5
        d.e(gx, gy, 5, 3, vc(0x5f8fc8)); d.e(gx + 4, gy - 2, 2.6, 2.4, vc(0x5f8fc8)); d.p([(gx - 3, gy - 1), (gx + 2, gy - 1), (gx - 2, gy - 1 - 6 - f)], vc(0x3f6a9c))
        d.p([(gx + 6, gy - 2.6), (gx + 9.6, gy - 2), (gx + 6, gy - 1.2)], .mustard); d.e(gx + 4.6, gy - 2.6, 0.5, 0.6, .ink)
    }
}
