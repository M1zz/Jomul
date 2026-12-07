import SwiftUI

// 장난감 가게 이층집 — "장난감 가게" 마을의 건물 놀이.
// 가게 주인 할아버지·손녀와, 진열된 장난감 셋(곰 인형·장난감 기관사·스프링 강아지).
// 낮에는 장난감들이 선반에 굳은 채 서 있고(톡 치면 윙크만), 밤에 할아버지가 잠들면 살아나 돌아다닌다.
// 할아버지가 깨거나 할아버지 방 등이 켜지면 얼른 제자리로 달려가 굳는다.
// 방: 0 지붕 간판 위(바깥), 1 다락 창고, 2 할아버지 방, 3 수리 작업실, 4 진열창, 5 가게
// 확인용: JOMUL_PLAY=toyshop, JOMUL_HOUSE=0…3(때), JOMUL_HOUSE_STORY=bell|fix|ball|train|freeze|jack|till|alarm|cookie|horse|carousel|key|sign|balloon|blocks|hug|teddy|pup|ride|polish|toys
// (밤 이야기는 JOMUL_HOUSE=3과 함께: ball·train·jack·fix·cookie·horse·carousel·till·sign·key·freeze·toys)

extension Play {
    static let toyshop = Play(id: "toyshop", name: "장난감 가게 이층집", hint: "밤이 되면 장난감들이 살아나요.",
                              make: { ToyShopModel() }, icon: ToyShopModel.icon)
}

final class ToyShopModel: HouseModel {
    // 등장인물과 방 번호
    private let grandpa = 0, kid = 1, bear = 2, engineer = 3, dog = 4
    private let roof = 0, attic = 1, bedroom = 2, workshop = 3, window = 4, shop = 5
    private let shelfUp = 0.42                       // 선반 높이
    private let hues: [UInt32] = [0x4fa3dc, 0xe8604a, 0xf5c93a, 0x4fb8a0, 0x9a7fd0]

    // 장난감의 밤: alive면 살아 움직인다. scurry는 제자리로 달려가는 중, rest는 굳어 있을 자리
    private var alive = false, spell = 0.0, toyTale = false, idle = 4.0
    private var scurry = [false, false, false], wink = [9.0, 9.0, 9.0], rest: [HGoal] = []
    private var wound = 9.0, dogK = 9.0, shine = 9.0, chuff = 0.0

    // 물건들(숫자는 누른 뒤 지난 시간. 9는 가만히 있는 상태)
    private var bellK = 9.0, switchOn = false, boxK = 9.0, ballK = 9.0, tillK = 9.0, wrapK = 9.0
    private var spin = 0.0, spinV = 0.35, blocks = 2, toppleK = 9.0, planeK = 9.0
    private var robot = 0, fixT = 0.0, robotK = 9.0, hue = 0, paintK = 9.0, toolK = [9.0, 9.0, 9.0], smoke = 0.0   // robot: 0 고장, 1 고치는 중, 2 다 고침
    private var clockK = 9.0, ringAcc = 0.0, jarK = 9.0
    private var jackK = 0.0, jackTo = 0.0, jackT = 9.0, crankK = 9.0, rockK = 9.0, clop = 0.0, drumK = 9.0
    private var signK = 9.0, balloonK = 9.0, floating = false

    private var toys: [Int] { [bear, engineer, dog] }

    // MARK: 등장인물·방·하루

    override func build() {
        let white = vc(0xfbf6ea)
        cast = [
            // 가게 주인 할아버지: 청록 조끼에 흰 앞치마, 빨간 나비넥타이, 동그란 안경, 흰 콧수염과 옆머리
            .person(tall: 0.44, voice: 174.6, HLook(
                robe: 0x3f9a88,
                trim: { g, h in
                    g.fill(hbox(-h * 0.13, -h * 0.4, h * 0.26, h * 0.4, h * 0.03), with: .color(white))
                    g.fill(hbox(-h * 0.06, -h * 0.22, h * 0.12, h * 0.09, h * 0.02), with: .color(.mustard))
                    for s in [-1.0, 1.0] { g.fill(hpoly([(0, -h * 0.47), (s * h * 0.07, -h * 0.51), (s * h * 0.07, -h * 0.43)]), with: .color(.coral)) }
                },
                top: { g, r in
                    for s in [-1.0, 1.0] { g.fill(ellipsePath(s * r * 0.92, -r * 0.12, r * 0.3, r * 0.44), with: .color(white)) }
                },
                beard: { g, r in
                    for s in [-1.0, 1.0] { g.fill(ellipsePath(s * r * 0.24, r * 0.34, r * 0.3, r * 0.14, s * 0.3), with: .color(white)) }
                },
                face: { g, r in
                    for s in [-1.0, 1.0] { g.stroke(ellipsePath(s * r * 0.38, r * 0.02, r * 0.27, r * 0.27), with: .color(vc(0x8a5c36)), lineWidth: max(1, r * 0.09)) }
                    g.stroke(hseg(-r * 0.11, r * 0.02, r * 0.11, r * 0.02), with: .color(vc(0x8a5c36)), lineWidth: max(1, r * 0.09))
                })),
            // 손녀: 주홍 물방울 원피스, 갈색 양갈래 머리에 노란 방울
            .person(tall: 0.3, voice: 523.25, HLook(
                robe: 0xe8604a,
                trim: { g, h in
                    for (x, y) in [(-0.1, -0.1), (0.08, -0.16), (-0.02, -0.3), (0.12, -0.36), (-0.14, -0.4), (0.0, -0.04)] {
                        g.fill(ellipsePath(h * x, h * y, h * 0.03, h * 0.03), with: .color(white))
                    }
                    g.fill(hbox(-h * 0.25, -h * 0.05, h * 0.5, h * 0.05), with: .color(white))
                },
                back: { g, r in
                    for s in [-1.0, 1.0] { g.fill(ellipsePath(s * r * 1.08, r * 0.3, r * 0.3, r * 0.44), with: .color(vc(0x7a4a2a))) }
                },
                top: { g, r in
                    var c = g; c.clip(to: ellipsePath(0, 0, r, r))
                    c.fill(ellipsePath(0, -r * 0.8, r * 1.1, r * 0.6), with: .color(vc(0x7a4a2a)))
                    for s in [-1.0, 1.0] { g.fill(ellipsePath(s * r * 0.98, -r * 0.1, r * 0.17, r * 0.17), with: .color(.mustard)) }
                })),
            // 진열된 장난감 셋
            .animal(size: 0.16, speed: 0.8, say: { [unowned self] in toySay(0) }, paint: { [unowned self] g, v in paintBear(g, v) }),
            .animal(size: 0.15, speed: 1.3, say: { [unowned self] in toySay(1) }, paint: { [unowned self] g, v in paintEngine(g, v) }),
            .animal(size: 0.13, speed: 1.1, say: { [unowned self] in toySay(2) }, paint: { [unowned self] g, v in paintDog(g, v) }),
        ]
        rooms = [
            // 0 지붕 간판 위: 벽 없이 하늘이 보인다. 풍선 자리에 올려놓으면 풍선을 잡고 둥실 뜬다
            HRoom(wall: nil, shade: nil, walk: 0.2...0.9, spots: [HSpot(0.88, .busy(3), lift: 0.24)]),
            // 1 다락 창고: 깜짝 상자, 흔들 목마, 북
            HRoom(wall: 0xdcc8a6, lamp: 0.5, lampTint: .mustard, spots: [HSpot(0.7, .sit, lift: 0.3)]),
            // 2 할아버지 방
            HRoom(wall: 0xd9d3ea, window: 0.46, lamp: 0.14, lampTint: .plum, spots: [HSpot(0.27, .sleep), HSpot(0.63, .sleep)]),
            // 3 수리 작업실
            HRoom(wall: 0xcfe3ea, lamp: 0.66, lampTint: .sage, spots: [HSpot(0.64, .busy(1))]),
            // 4 진열창
            HRoom(wall: 0xf7dfd0, lamp: 0.5, lampTint: .coral),
            // 5 가게: 계산대(0), 선반 먼지떨이(1), 선반 위 장난감 자리(2 곰, 3 기관사, 4 강아지)
            HRoom(wall: 0xf6ecd2, lamp: 0.72, lampTint: .mustard,
                  spots: [HSpot(0.78, .busy(2)), HSpot(0.52, .busy(0)),
                          HSpot(0.42, lift: shelfUp, only: [bear]), HSpot(0.305, lift: shelfUp, only: [engineer]), HSpot(0.195, lift: shelfUp, only: [dog])]),
        ]
        // 세로: 네 층(지붕과 가게는 넓게). 가로: 왼쪽 위는 지붕 마당, 오른쪽 아래가 가게
        layTall = HLayout(grid: [[0, 0], [1, 2], [3, 4], [5, 5]], shaft: 1, top: 0.2, bottom: 0.9)
        layWide = HLayout(grid: [[0, 0, 1, 2], [3, 4, 5, 5]], shaft: 2, side: 0.08, top: 0.27, bottom: 0.89)
        plan = [
            // 아침: 할아버지는 선반 먼지를 털고, 아이는 진열창에서 회전목마를 구경한다(장난감 칸은 쓰이지 않는다: planned가 따로 정한다)
            [.spot(shop, 1), .at(window, 0.58), .spot(shop, 2), .spot(shop, 3), .spot(shop, 4)],
            // 낮: 할아버지는 계산대, 아이는 선반 앞에서 장난감을 고른다
            [.spot(shop, 0), .at(shop, 0.535), .spot(shop, 2), .spot(shop, 3), .spot(shop, 4)],
            // 저녁: 할아버지는 작업실에서 장난감을 고치고, 아이는 다락에서 목마를 탄다
            [.spot(workshop, 0), .spot(attic, 0), .spot(shop, 2), .spot(shop, 3), .spot(shop, 4)],
            // 밤: 둘 다 잠든다. 그러면 장난감들이 살아난다
            [.spot(bedroom, 0), .spot(bedroom, 1), .at(shop, 0.36), .at(shop, 0.64), .at(window, 0.5)],
        ]
        rest = (0..<3).map { goal(.spot(shop, 2 + $0)) }
        pairs = [
            HPair(grandpa, kid) { [unowned self] a, b in hug(a, b) },                         // 할아버지와 아이: 꼭 안아 준다
            HPair(kid, bear) { [unowned self] a, b in cuddle(a, b) },                         // 아이와 곰 인형: 끌어안는다
            HPair(kid, dog) { [unowned self] a, b in dogK = 0; S.boing(330, 0.3); pet(b, a) },   // 아이와 강아지: 쓰다듬으면 스프링이 출렁
            HPair(kid, engineer) { [unowned self] a, b in                                     // 아이와 기관사: 뿌뿌 인사
                toot(); hop(a); play(a, .cheer); wink[1] = 0
                let p = above(b); stars(p.x, p.y, 4)
            },
            HPair(grandpa, nil) { [unowned self] a, b in polish(a, b) },                      // 할아버지와 장난감: 반짝반짝 닦아 준다
            HPair(bear, nil) { [unowned self] a, b in clack(a, b) },                          // 장난감끼리: 밤이면 춤, 낮이면 딱
            HPair(dog, nil) { [unowned self] a, b in clack(a, b) },
        ]
    }

    /// 장난감은 살아 있을 때만 밤 자리로 가고, 굳어 있을 때는 놓인 자리(rest)에 그대로 있다
    override func planned(_ i: Int) -> HGoal {
        guard i >= bear, i - bear < rest.count else { return super.planned(i) }
        return alive ? super.planned(i) : rest[i - bear]
    }

    override func phaseChanged() {
        if phase == 0 { robot = 0; blocks = 2 }   // 아침마다 새로 고칠 장난감이 들어온다
        jackTo = 0; clockK = 9; wrapK = 9; toyTale = false; spell = 0
        if alive { freezeToys() }
    }
    override var busyNow: Bool { robot == 1 || wrapK < 3 || (clockK < 7 && phase != 3) }

    // MARK: 장난감의 밤

    private func vivid(_ i: Int) -> Bool { alive || scurry[i - bear] }

    /// 할아버지가 잠들었다: 장난감들이 기지개를 켜고 선반에서 내려온다
    private func wakeToys() {
        alive = true; idle = 3
        rest = (0..<3).map { goal(.spot(shop, 2 + $0)) }
        notes([4, 6, 7, 9].map { PENTA[$0] * 2 }, gap: 0.14) { S.glass($0, 0.3) }
        Haptic.buzz(6)
        for (k, i) in toys.enumerated() {
            cast[i].roams = true; scurry[k] = false
            guard dolls[i].held == nil else { continue }
            dolls[i].goal = planned(i); dolls[i].wait = 0.5 + Double(k) * 0.4; dolls[i].roam = 4 + Double(k)
            play(i, .stretch); hop(i, delay: Double(k) * 0.3)
            let p = above(i); stars(p.x, p.y, 4)
        }
    }

    /// 들킬라: 하던 일을 접고 제자리로 달려가 굳는다(얼음땡)
    private func freezeToys() {
        if toyTale { toyTale = false; endTale() }
        alive = false; spell = 0
        notes([PENTA[9], PENTA[7], PENTA[5]], gap: 0.07) { S.wood($0 * 2, 0.4) }
        Haptic.buzz(8)
        for (k, i) in toys.enumerated() {
            cast[i].roams = false
            guard dolls[i].held == nil else { continue }
            dolls[i].errand = 0; dolls[i].then = nil; dolls[i].done = nil; dolls[i].prop = 0
            dolls[i].goal = rest[k]; dolls[i].pace = 2.6; dolls[i].wait = 0.22
            play(i, .startle); scurry[k] = true
        }
    }

    private func toySay(_ k: Int) {
        guard alive || scurry[k] else { S.tick(1); S.glass(PENTA[7 + k] * 2, 0.18); return }   // 굳어 있을 때는 딸깍 윙크만
        switch k {
        case 0: S.boing(207.65, 0.45); DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { S.boing(233.08, 0.4) }
        case 1: toot()
        default: S.boing(740, 0.32); DispatchQueue.main.asyncAfter(deadline: .now() + 0.14) { S.boing(880, 0.3) }
        }
    }
    private func toot() {
        notes([880, 880], gap: 0.17) { S.boing($0, 0.32) }
        let d = dolls[engineer], c = height(engineer)
        for _ in 0..<3 { emit(.steam, d.x + d.face * c * 0.6, d.y - d.up - c * 1.5, vx: Double.random(in: -8...8), vy: -34, life: 1.0, size: c * 0.14, free: true) }
    }

    /// 여러 곳을 차례로 들른다(기차가 가게를 한 바퀴)
    private func route(_ i: Int, _ stops: [HPlace], pace: Double, wait: Double = 0, each: (() -> Void)? = nil) {
        guard let first = stops.first else { return }
        let more = Array(stops.dropFirst())
        send(i, first, stay: more.isEmpty ? 0.4 : 30, pace: pace, wait: wait, then: { [unowned self] in
            each?()
            if !more.isEmpty { route(i, more, pace: pace, each: each) }
        })
    }
    private func wallPoint(_ room: Int, _ fx: Double, _ fy: Double) -> (x: Double, y: Double) {
        let r = rect(room)
        return (Double(r.minX) + Double(r.width) * fx, Double(r.minY) + Double(r.height) * fy)
    }

    // MARK: 이야기

    /// 가게 문 종: 아이가 선반 앞에서 장난감을 고르고, 할아버지가 계산대에서 포장해 건넨다
    private func ringDoor() {
        bellK = 0; Haptic.buzz(7)
        notes([1568, 2093], gap: 0.16) { S.bell($0, 0.4) }
        let p = at(shop, 0.055, up: 0.8)
        emit(.note, p.x + 10, p.y, vx: 18, vy: -34, life: 1.1, size: 3.5)
        if alive {   // 밤: 누가 왔나? 장난감들이 깜짝 놀라 문 쪽을 본다
            for (k, i) in toys.enumerated() where dolls[i].settled { play(i, .startle); hop(i, delay: Double(k) * 0.08); dolls[i].face = -1 }
            return
        }
        guard phase != 3, !telling("shop") else { return }
        wrapK = 9
        begin(HTale(id: "shop", room: shop, places: [kid: .at(shop, 0.535), grandpa: .spot(shop, 0)], pace: 1.25, lead: kid, beats: [
            HBeat(.there(kid, 7)) { [unowned self] in        // 이거 주세요
                guard here(kid, shop) else { return }
                play(kid, .cheer); hop(kid); say(kid)
                let s = at(shop, 0.36, up: 0.16); stars(s.x, s.y, 4); ballK = 0; S.boing(392, 0.3)
            },
            HBeat(.there(grandpa, 8)) { [unowned self] in    // 포장 시작
                wrapK = 0
                notes([0, 1, 2, 3, 4].map { PENTA[$0 + 3] }, gap: 0.38) { _ in S.tick(2) }
            },
            HBeat(.after(2.3)) { [unowned self] in           // 딸깍 짤랑, 선물을 건넨다
                ringTill(); wrapK = 9
                if here(kid, shop) {
                    toss(0, from: at(shop, 0.86, up: 0.44), toDoll: kid, dur: 0.75, spin: 0) { [unowned self] in
                        dolls[kid].prop = 1; play(kid, .cheer); hop(kid); S.pop()
                        let q = above(kid); hearts(q.x, q.y, 3)
                    }
                }
            },
            HBeat(.after(1.4)) { [unowned self] in if here(grandpa, shop) { hop(grandpa); say(grandpa) } },
            HBeat(.after(3.2)) { [unowned self] in bellK = 0; S.bell(1568, 0.3) },
        ]))
    }

    /// 계산대: 딸깍 짤랑. 낮에는 할아버지가 오고, 밤에는 강아지가 소리를 듣고 달려온다
    private func ringTill() {
        tillK = 0; S.click(true); Haptic.buzz(7)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.14) { S.bell(2093, 0.45) }
        let p = at(shop, 0.91, up: 0.52)
        toss(2, from: p, to: (p.x - m * 0.03, p.y + m * 0.1), dur: 0.55) { S.glass(PENTA[9] * 2, 0.3) }
    }
    private func tapTill() {
        ringTill()
        guard tale == nil else { return }
        if alive {
            send(dog, .at(shop, 0.8), stay: 3.5, pace: 1.6, then: { [unowned self] in dogK = 0; play(dog, .tilt); say(dog) })
        } else if phase != 3 {
            if here(grandpa, shop), dolls[grandpa].goal.spot == 0 { hop(grandpa); say(grandpa); stay(grandpa, 4) }
            else { send(grandpa, .spot(shop, 0), stay: 4.5, pace: 1.3, then: { [unowned self] in hop(grandpa); say(grandpa) }) }
        }
    }

    /// 오르골: 낮에는 할아버지와 아이가, 밤에는 장난감들이 모여 무도회를 연다
    private func tapBox() {
        boxK = 0; Haptic.buzz(5)
        notes([5, 7, 9, 7].map { PENTA[$0] }, gap: 0.3) { S.glass($0, 0.4) }
        let p = at(shop, 0.22, up: 0.3)
        tune(p.x, p.y)
        guard !telling("ball") else { return }
        let places: [Int: HPlace] = alive ? [bear: .at(shop, 0.34), engineer: .at(shop, 0.5), dog: .at(shop, 0.66)]
            : (phase == 3 ? [:] : [grandpa: .at(shop, 0.78), kid: .at(shop, 0.67)])
        guard !places.isEmpty else { return }
        toyTale = alive
        let who = Array(places.keys)
        let swing: ([Int]) -> Void = { [unowned self] song in
            boxK = 0
            notes(song.map { PENTA[$0] }, gap: 0.36) { S.glass($0, 0.4) }
            for i in who where here(i, shop) { play(i, .dance); hop(i, delay: Double(i) * 0.07) }
            let q = at(shop, 0.22, up: 0.3); tune(q.x, q.y, 2)
        }
        begin(HTale(id: "ball", room: shop, places: places, pace: 1.3, beats: [
            HBeat(.gathered(8)) { swing([5, 7, 9, 7, 8, 7, 5, 4]) },
            HBeat(.after(3.1)) { swing([5, 7, 9, 7, 8, 9, 7, 5]) },
            HBeat(.after(3.1)) { swing([9, 8, 7, 5, 7, 8, 9, 9]) },
            HBeat(.after(3.1)) { [unowned self] in           // 인사
                for i in who where here(i, shop) { play(i, .cheer); hop(i, delay: Double(i) * 0.06) }
                let q = at(shop, 0.5, up: 0.7); stars(q.x, q.y, 7)
                notes([PENTA[5], PENTA[7], PENTA[9]], gap: 0.1) { S.glass($0, 0.45) }
                Haptic.buzz(6)
            },
            HBeat(.after(1.8)) { [unowned self] in toyTale = false },
        ]))
    }

    /// 기차 스위치: 기관사가 뿌뿌 하며 가게를 한 바퀴 돈다. 밤이면 곰과 강아지가 뒤따라 행진한다
    private func tapSwitch() {
        switchOn.toggle(); S.click(switchOn); Haptic.buzz(6)
        guard tale == nil, dolls[engineer].held == nil else { return }
        toot()
        let stops: [HPlace] = [.at(shop, 0.93), .at(shop, 0.1)], v = cast[engineer].speed * 1.25
        route(engineer, stops, pace: 1.25) { [unowned self] in toot() }
        guard alive else { return }
        route(bear, stops, pace: v / cast[bear].speed, wait: 0.55) { [unowned self] in hop(bear) }
        route(dog, stops, pace: v / cast[dog].speed, wait: 1.0) { [unowned self] in hop(dog); dogK = 0 }
    }

    /// 태엽 열쇠: 낮에는 장난감들이 태엽 감긴 듯 달달 떨고, 밤에는 신나서 춤춘다
    private func tapKey() {
        wound = 0; Haptic.buzz(6)
        notes([0, 1, 2, 3, 4, 5].map { Double($0) }, gap: 0.09) { _ in S.tick(3) }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { S.boing(293.66, 0.35) }
        if alive { for (k, i) in toys.enumerated() where dolls[i].settled { play(i, .dance); hop(i, delay: Double(k) * 0.1) } }
        else { dogK = 0.0 }
    }

    /// 수리대의 고장 난 로봇: 할아버지(밤에는 곰)가 와서 뚝딱뚝딱 고친다. 다 고치면 아이(밤에는 강아지)가 구경 온다
    private func tapRobot() {
        Haptic.buzz(6)
        switch robot {
        case 0:
            S.boing(146.83, 0.4); robotK = 0
            guard tale == nil else { return }
            if alive {
                if dolls[bear].goal.room == workshop, dolls[bear].errand > 0 { stay(bear, 6); return }
                send(bear, .at(workshop, 0.64, .busy(1)), stay: 6, pace: 1.5, then: { [unowned self] in dolls[bear].face = -1; robot = 1; fixT = 0 })
            } else if phase != 3 {
                if here(grandpa, workshop), dolls[grandpa].goal.spot == 0 { stay(grandpa, 6); robot = 1; fixT = 0; return }
                send(grandpa, .spot(workshop, 0), stay: 6, pace: 1.3, then: { [unowned self] in robot = 1; fixT = 0 })
            }
        case 1: S.tick(2)
        default:   // 다 고친 로봇: 삐빅 춤
            robotK = 0
            notes([7, 9, 7, 9].map { PENTA[$0] }, gap: 0.12) { S.glass($0, 0.35) }
        }
    }
    private func fixed() {
        robot = 2; robotK = 0; Haptic.buzz(9)
        notes([5, 7, 9, 9].map { PENTA[$0] }, gap: 0.12) { S.glass($0, 0.45) }
        let p = at(workshop, 0.3, up: 0.6)
        stars(p.x, p.y, 7)
        let who = alive ? bear : grandpa, fan = alive ? dog : kid
        if here(who, workshop) { play(who, .cheer); hop(who) }
        guard tale == nil, !isAsleep(fan) else { return }
        send(fan, .at(workshop, 0.88), stay: 4, pace: 1.6, then: { [unowned self] in play(fan, .cheer); hop(fan); say(fan); robotK = 0 })
    }

    /// 다락의 깜짝 상자: 손잡이가 돌다가 삐에로가 튀어나와 모두 깜짝
    private func tapChest() {
        crankK = 0; Haptic.buzz(6)
        guard !telling("jack") else { S.tick(2); return }
        if jackTo == 1 { jackTo = 0; S.squish(0.5); S.click(false); return }   // 도로 눌러 넣는다
        notes([0, 2, 4, 5, 4, 2].map { PENTA[$0] }, gap: 0.2) { S.pluck($0, 0.4) }
        let places: [Int: HPlace] = alive ? [bear: .at(attic, 0.56), dog: .at(attic, 0.72), engineer: .at(attic, 0.88)]
            : (phase == 3 ? [:] : [grandpa: .at(attic, 0.58), kid: .at(attic, 0.76)])
        guard !places.isEmpty else {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) { [weak self] in self?.popJack() }
            return
        }
        toyTale = alive
        let who = Array(places.keys)
        begin(HTale(id: "jack", room: attic, places: places, pace: 1.3, beats: [
            HBeat(.gathered(9)) { [unowned self] in          // 다 모였다: 손잡이를 돌린다
                crankK = 0
                notes([0, 2, 4, 5, 7, 5, 7, 9].map { PENTA[$0] }, gap: 0.2) { S.pluck($0, 0.45) }
                for i in who where here(i, attic) { play(i, .look) }
            },
            HBeat(.after(1.9)) { [unowned self] in popJack() },
            HBeat(.after(1.3)) { [unowned self] in           // 깔깔
                for i in who where here(i, attic) { play(i, .cheer); hop(i, delay: Double(i) * 0.07) }
                let q = at(attic, 0.6, up: 0.6); hearts(q.x, q.y, 3)
                notes([PENTA[5], PENTA[7], PENTA[9]], gap: 0.1) { S.glass($0, 0.4) }
            },
            HBeat(.after(2.2)) { [unowned self] in jackT = 0; S.boing(523.25, 0.4); for i in who where here(i, attic) { hop(i) } },
            HBeat(.after(1.6)) { [unowned self] in toyTale = false },
        ]))
    }
    private func popJack() {
        jackTo = 1; jackT = 0; S.boing(392, 0.7); S.cymbal(0.35); Haptic.buzz(10)
        let p = at(attic, 0.27, up: 0.7)
        stars(p.x, p.y, 6)
        for i in present(attic) { play(i, .startle); hop(i) }
    }

    /// 흔들 목마: 아이(밤에는 곰)가 달려와 올라탄다
    private func tapHorse() {
        rockK = 0; Haptic.buzz(5)
        notes([PENTA[2], PENTA[4], PENTA[2], PENTA[4]], gap: 0.16) { S.wood($0, 0.4) }
        guard tale == nil else { return }
        if let r = rider { hop(r); stay(r, 7); return }
        if alive {
            send(bear, .at(attic, 0.7, .sit, lift: 0.3), stay: 7, pace: 1.5, then: { [unowned self] in play(bear, .cheer); rockK = 0 })
        } else if phase != 3 {
            send(kid, .spot(attic, 0), stay: 7, pace: 1.5, then: { [unowned self] in play(kid, .cheer); say(kid); rockK = 0 })
        }
    }
    /// 목마에 올라탄 인형
    private var rider: Int? {
        dolls.indices.first { dolls[$0].settled && dolls[$0].goal.room == attic && dolls[$0].goal.pose == .sit }
    }

    /// 자명종: 따르릉. 자던 식구가 깬다(그러면 장난감들은 얼음). 낮에는 할아버지가 달려와 끈다
    private func tapClock() {
        clockK = 0; ringAcc = 1; Haptic.buzz(8)
        for i in present(bedroom) where isAsleep(i) { dolls[i].awake = 6; play(i, .startle); hop(i) }
        guard phase != 3, tale == nil else { return }
        send(grandpa, .at(bedroom, 0.76), stay: 2.5, pace: 1.6, then: { [unowned self] in
            clockK = 9; S.click(false); hop(grandpa); play(grandpa, .stretch)
        })
    }

    /// 과자 단지: 할아버지가 와서 아이에게 과자를 건넨다. 밤에는 강아지가 살금살금 와서 하나 물고 간다
    private func tapJar() {
        jarK = 0; S.glass(PENTA[6], 0.45); Haptic.buzz(5)
        let jar = wallPoint(bedroom, 0.86, 0.26)
        guard tale == nil else { return }
        if alive {
            send(dog, .at(bedroom, 0.8), stay: 3, pace: 0.5, then: { [unowned self] in
                jarK = 0
                toss(1, from: jar, toDoll: dog, dur: 0.6) { [unowned self] in play(dog, .munch); hop(dog); dogK = 0 }
            })
        } else if phase != 3 {
            if dolls[kid].goal.room != bedroom { send(kid, .at(bedroom, 0.48), stay: 6, pace: 1.7) }   // 아이도 과자 소리에 달려온다
            send(grandpa, .at(bedroom, 0.74), stay: 5, pace: 1.2, then: { [unowned self] in
                hop(grandpa); jarK = 0; S.glass(PENTA[8], 0.4)
                let who = [kid].first { !isAsleep($0) && dolls[$0].held == nil } ?? grandpa
                toss(1, from: jar, toDoll: who, dur: 0.8) { [unowned self] in
                    hop(who); play(who, .munch)
                    let q = above(who); hearts(q.x, q.y, 1)
                }
            })
        }
    }

    /// 회전목마: 빙글빙글 돌면 아이(밤에는 강아지)가 구경하러 달려온다
    private func tapCarousel() {
        spinV = 7; Haptic.buzz(5)
        notes([5, 7, 9, 8, 7, 5, 7, 9].map { PENTA[$0] }, gap: 0.2) { S.pluck($0, 0.4) }
        let p = at(window, 0.28, up: 0.66)
        tune(p.x, p.y, 2)
        for i in present(window) { hop(i) }
        guard tale == nil else { return }
        let fan = alive ? dog : kid
        guard alive || phase != 3 else { return }
        if dolls[fan].goal.room == window, dolls[fan].errand > 0 || planned(fan).room == window { stay(fan, 6); play(fan, .dance); return }
        send(fan, .at(window, 0.6), stay: 6, pace: 1.6, then: { [unowned self] in play(fan, alive ? .dance : .cheer); hop(fan); say(fan) })
    }

    /// 블록 쌓기: 누를 때마다 한 칸씩 높아지다가 와르르
    private func tapBlocks() {
        Haptic.buzz(5)
        guard blocks > 0 else { return }
        if blocks < 5 { blocks += 1; S.wood(PENTA[blocks + 1], 0.5); return }
        blocks = 0; toppleK = 0
        notes([0, 1, 2, 3].map { Double($0) }, gap: 0.09) { _ in S.knock(.wood, 0.4) }
        for i in present(window) { play(i, .startle); hop(i) }
    }

    /// 지붕 간판: 전구가 차례로 반짝인다. 밤이면 강아지가 올라와 달을 보고 운다
    private func tapSign() {
        signK = 0; Haptic.buzz(6)
        notes([5, 7, 9, 7, 9].map { PENTA[$0] }, gap: 0.12) { S.glass($0, 0.4) }
        for i in present(roof) { play(i, .cheer); hop(i, delay: Double(i) * 0.06) }
        guard alive, tale == nil else { return }
        send(dog, .at(roof, 0.3), stay: 5, pace: 1.6, then: { [unowned self] in
            play(dog, .tilt); dogK = 0
            notes([440, 587.33, 783.99], gap: 0.22) { S.boing($0, 0.4) }
        })
    }
    /// 풍선: 아이가 지붕으로 올라와 풍선을 잡고 둥실 뜬다
    private func tapBalloons() {
        balloonK = 0; S.boing(523.25, 0.35); Haptic.buzz(5)
        if let i = dolls.indices.first(where: { here($0, roof) && dolls[$0].goal.spot == 0 }) { hop(i); stay(i, 7); return }
        guard phase != 3, tale == nil else { return }
        send(kid, .spot(roof, 0), stay: 8, pace: 1.6)
    }
    private func puff() {
        S.squish(0.35); Haptic.buzz(4)
        let p = at(roof, 0.1, up: 0.5)
        for k in 0..<5 { emit(.steam, p.x + Double.random(in: -6...6), p.y - Double(k) * 5, vx: Double.random(in: 4...14), vy: -32 - Double(k) * 6, life: 1.6, size: m * 0.045, free: true) }
    }

    // MARK: 곁에 놓았을 때

    private func cuddle(_ a: Int, _ b: Int) {
        dolls[a].lean = dolls[a].x >= dolls[b].x ? -1 : 1
        play(a, .hug)
        if vivid(b) { play(b, .tilt); say(b) } else { wink[0] = 0; S.squish(0.3) }
        let p = above(a), q = above(b)
        hearts((p.x + q.x) / 2, min(p.y, q.y))
        notes([PENTA[7], PENTA[9]], gap: 0.16) { S.glass($0, 0.45) }
    }
    private func polish(_ a: Int, _ b: Int) {
        guard b >= bear else { return }
        hop(a); play(a, .look); shine = 0; wink[b - bear] = 0.15
        let p = above(b)
        stars(p.x, p.y + m * 0.1, 6)
        notes([PENTA[7], PENTA[8], PENTA[9]].map { $0 * 2 }, gap: 0.1) { S.glass($0, 0.3) }
    }
    private func clack(_ a: Int, _ b: Int) {
        guard a >= bear, b >= bear else { return }
        if alive { dance(a, b, [5, 7, 9, 7, 8, 7, 5]); hop(a); hop(b); return }
        S.wood(PENTA[6], 0.5); S.tick(2)
        wink[a - bear] = 0; wink[b - bear] = 0.12; dogK = 0
        let p = above(a), q = above(b)
        stars((p.x + q.x) / 2, max(p.y, q.y) + m * 0.1, 3)
    }

    // MARK: 누르기

    override func tap(_ room: Int, _ p: HTap) {
        switch room {
        case roof:
            if p.hit(0.88, up: 0.66, r: 0.2) { tapBalloons() }
            else if p.hit(0.1, up: 0.36, r: 0.18) { puff() }
            else if abs(p.lx - p.w * 0.5) < m * 0.66, p.up > m * 0.22, p.up < m * 0.86 { tapSign() }
        case attic:
            if p.hit(0.27, up: 0.2, r: 0.22) || (jackK > 0.5 && p.hit(0.27, up: 0.62, r: 0.18)) { tapChest() }
            else if p.hit(0.7, up: 0.2, r: 0.2) { tapHorse() }
            else if p.wall(0.88, 0.3, r: 0.16) {
                drumK = 0; S.drum(98, 0.8); Haptic.buzz(7)
                for i in present(attic) { hop(i) }
            }
        case bedroom:
            if p.hit(0.9, up: 0.38, r: 0.15) { tapClock() }
            else if p.wall(0.86, 0.26, r: 0.15) { tapJar() }
            else if p.up < m * 0.3 { S.squish(0.4); Haptic.buzz(3) }   // 폭신한 이불
        case workshop:
            if p.hit(0.3, up: 0.47, r: 0.18) { tapRobot() }
            else if p.wall(0.84, 0.4, r: 0.17) {   // 물감 통: 로봇 색이 바뀐다
                hue = (hue + 1) % hues.count; paintK = 0
                S.drop(PENTA[hue + 3], 0.5); Haptic.buzz(5)
                let q = at(workshop, 0.3, up: 0.5); stars(q.x, q.y, 3)
                for i in present(workshop) { play(i, .look) }
            } else if p.ly < p.h * 0.36, p.lx < p.w * 0.58 {   // 벽에 건 연장 셋
                let i = clamp(Int(((p.lx / p.w - 0.16) / 0.14).rounded()), 0, 2)
                toolK[i] = 0; Haptic.buzz(5)
                switch i {
                case 0: S.knock(.iron, 0.5)
                case 1: S.squish(0.5); DispatchQueue.main.asyncAfter(deadline: .now() + 0.16) { S.squish(0.45) }
                default: S.tick(4); S.knock(.iron, 0.25)
                }
            }
        case window:
            if p.hit(0.28, up: 0.3, r: 0.22) { tapCarousel() }
            else if p.hit(0.76, up: 0.22, r: 0.2) { tapBlocks() }
            else if p.wall(0.8, 0.2, r: 0.16) { planeK = 0; Haptic.buzz(5); notes([392, 523.25, 659.25], gap: 0.14) { S.boing($0, 0.3) } }
        default:
            if p.hit(0.055, up: 0.76, r: 0.17) { ringDoor() }
            else if p.hit(0.055, up: 0.3, r: 0.18) { S.knock(.wood, 0.4); Haptic.buzz(4) }
            else if p.hit(0.655, up: 0.2, r: 0.16) { tapSwitch() }
            else if p.hit(0.22, up: 0.1, r: 0.15) { tapBox() }
            else if p.hit(0.36, up: 0.1, r: 0.13) { ballK = 0; S.boing(392, 0.4); Haptic.buzz(5) }
            else if p.hit(0.3, up: 0.88, r: 0.14) { tapKey() }
            else if p.hit(0.91, up: 0.46, r: 0.17) { tapTill() }
        }
    }

    /// (확인용) JOMUL_HOUSE_STORY=<이름>: 시작 3초 뒤 손 없이 벌어진다
    override func demo(_ name: String) -> [(Double, () -> Void)] {
        func go(_ f: @escaping (ToyShopModel) -> Void) -> () -> Void { { [unowned self] in f(self) } }
        switch name {
        case "bell": return [(3, go { $0.ringDoor() })]
        case "fix": return [(3, go { $0.tapRobot() })]
        case "ball": return [(3, go { $0.tapBox() })]
        case "train": return [(3, go { $0.tapSwitch() })]
        case "freeze": return [(3, go { $0.tapSwitch() }), (4.2, go { $0.toggleLamp($0.bedroom) })]
        case "jack": return [(3, go { $0.tapChest() })]
        case "till": return [(3, go { $0.tapTill() })]
        case "alarm": return [(3, go { $0.tapClock() })]
        case "cookie": return [(3, go { $0.tapJar() })]
        case "horse": return [(3, go { $0.tapHorse() })]
        case "carousel": return [(3, go { $0.tapCarousel() })]
        case "key": return [(3, go { $0.tapKey() })]
        case "sign": return [(3, go { $0.tapSign() })]
        case "balloon": return [(3, go { $0.tapBalloons() })]
        case "blocks": return (0..<5).map { (3 + Double($0) * 0.5, go { $0.tapBlocks() }) }
        case "hug": return [(3, go { $0.beside($0.kid, $0.grandpa) })]
        case "teddy": return [(3, go { $0.beside($0.kid, $0.bear) })]
        case "pup": return [(3, go { $0.place($0.kid, $0.shop, 0.13) })]
        case "ride": return [(3, go { $0.place($0.kid, $0.shop, 0.27) })]
        case "polish": return [(3, go { $0.place($0.grandpa, $0.shop, 0.48) })]
        case "toys": return [(3, go { $0.place($0.dog, $0.shop, 0.36) })]
        default: return []
        }
    }

    // MARK: 물건들의 시간

    override func step(_ dt: Double) {
        bellK += dt; boxK += dt; ballK += dt; wound += dt; tillK += dt; wrapK += dt; toppleK += dt; planeK += dt; robotK += dt; paintK += dt
        clockK += dt; jarK += dt; jackT += dt; crankK += dt; rockK += dt; drumK += dt; signK += dt; balloonK += dt; dogK += dt; shine += dt
        for i in 0..<3 { wink[i] += dt; toolK[i] += dt }
        spin += spinV * dt; spinV += (0.35 - spinV) * min(1, dt * 0.7)
        jackK += (jackTo - jackK) * min(1, dt * 10)
        if blocks == 0, toppleK > 1.6 { blocks = 1; S.wood(PENTA[2], 0.3) }

        // 할아버지가 불 꺼진 방에서 잠들어 있어야 장난감들이 살아난다
        let hush = phase == 3 && lit.indices.contains(bedroom) && !lit[bedroom] && isAsleep(grandpa)
        spell = hush ? spell + dt : 0
        if !alive, spell > 1.5 { wakeToys() }
        if alive, !hush { freezeToys() }

        for (k, i) in toys.enumerated() {
            let d = dolls[i]
            if scurry[k], d.settled {   // 제자리에 닿아 딱 굳었다
                scurry[k] = false; S.wood(PENTA[4 + k * 2] * 2, 0.35); dolls[i].act = .none; dolls[i].face = 1; wink[k] = 9
            }
            guard !vivid(i) else { continue }
            if d.hop < 0.4 { dolls[i].hop = 9; if wink[k] > 0.6 { wink[k] = 0 } }   // 굳은 장난감은 뛰지 않고 윙크만 한다
            // 아이가 옮겨 놓은 자리가 새 제자리가 된다
            if d.held == nil, d.settled, d.errand <= 0, d.goal.room != rest[k].room || abs(d.goal.fx - rest[k].fx) > 0.004 || d.goal.spot != rest[k].spot { rest[k] = d.goal }
        }
        // 밤의 장난감들: 가끔 저희끼리 논다
        if alive, tale == nil {
            idle -= dt
            if idle < 0 {
                idle = Double.random(in: 2.5...5)
                if let i = toys.filter({ dolls[$0].settled && dolls[$0].errand <= 0 && dolls[$0].act == .none }).randomElement() {
                    hop(i); say(i); play(i, [.dance, .tilt, .cheer][Int.random(in: 0...2)])
                    if i == dog { dogK = 0 }
                    let p = above(i); stars(p.x, p.y + m * 0.06, 2)
                }
            }
        }
        // 달리는 기차: 칙칙폭폭
        let e = dolls[engineer]
        if e.moving, e.errand > 0, e.held == nil {
            chuff += dt
            if chuff > 0.24 {
                chuff = 0; S.tick(1)
                let c = height(engineer)
                emit(.steam, e.x + e.face * c * 0.6, e.y - e.up - c * 1.5, vx: -e.face * 14, vy: -26, life: 0.8, size: c * 0.1, free: true)
            }
        }
        // 고치는 중: 뚝딱뚝딱
        if robot == 1 {
            let who = alive ? bear : grandpa
            if !(here(who, workshop) && dolls[who].errand > 0) { robot = 0 }
            else {
                let was = fixT
                fixT += dt
                if Int(fixT / 0.42) != Int(was / 0.42) {
                    S.knock(.wood, 0.45); S.tick(2); Haptic.buzz(3)
                    let p = at(workshop, 0.3, up: 0.55); stars(p.x + Double.random(in: -8...8), p.y, 1)
                }
                if fixT > 2.7 { fixed() }
            }
        } else if robot == 0 {   // 고장 난 로봇에서 연기가 폴폴
            smoke += dt
            if smoke > 1.4 { smoke = 0; let p = at(workshop, 0.3, up: 0.64); emit(.steam, p.x + m * 0.03, p.y, vx: 5, vy: -18, life: 1.2, size: m * 0.022) }
        }
        // 자명종
        if clockK < (phase == 3 ? 2.4 : 7) {
            ringAcc += dt
            if ringAcc > 0.2 { ringAcc = 0; S.bell(Int(clockK / 0.2) % 2 == 0 ? 1760 : 2093, 0.3) }
        }
        // 목마 타는 중: 따그닥
        if rider != nil {
            clop += dt
            if clop > 0.5 { clop = 0; S.wood(PENTA[Int(T * 2) % 2 == 0 ? 2 : 4], 0.25) }
        }
        // 풍선을 잡고 떠오르는 순간
        let up = dolls.indices.contains { here($0, roof) && dolls[$0].goal.spot == 0 }
        if up, !floating, let i = dolls.indices.first(where: { here($0, roof) && dolls[$0].goal.spot == 0 }) {
            balloonK = 0; S.boing(659.25, 0.4); play(i, .cheer)
            let p = above(i); stars(p.x, p.y, 5)
        }
        floating = up
    }

    // MARK: 건물 겉

    override func paintGround(_ ctx: GraphicsContext) {
        ctx.fill(Path(CGRect(x: -BLEED, y: bottom - 4, width: W + BLEED * 2, height: H - bottom + BLEED)), with: .color(vmix(0xb5e1d3, 0x3d5f6a, dark * 0.7)))
        ctx.fill(Path(CGRect(x: -BLEED, y: bottom - 4, width: W + BLEED * 2, height: 5)), with: .color(vmix(0xcfeee4, 0x4f7480, dark * 0.7)))
        // 문 앞 붉은 양탄자 길
        ctx.fill(hbox(bx - 10, bottom + 1, bw + 20, max(6, (H - bottom) * 0.3), 3), with: .color(vc(0xe8604a, 0.9 - 0.4 * dark)))
        ctx.fill(hbox(bx - 10, bottom + 1, bw + 20, 2.5, 1), with: .color(vc(0xf5c93a, 0.9 - 0.4 * dark)))
    }

    override func paintShell(_ ctx: GraphicsContext) {
        let cream = vc(0xfffaf0), teal = vc(0x4fb8a0), tealDk = vc(0x3f9a88)
        for room in 1..<rooms.count {
            let r = rect(room)
            ctx.fill(hbox(Double(r.minX) - 10, Double(r.minY) - slab, Double(r.width) + 20, Double(r.height) + slab * 2, 4), with: .color(cream))
        }
        for room in 1..<rooms.count {
            let r = rect(room)
            if Double(r.maxY) > bottom - slab - 2 {   // 맨 아래층 받침
                ctx.fill(hbox(Double(r.minX) - 12, Double(r.maxY), Double(r.width) + 24, slab + 2, 2), with: .color(vc(0xe9dcc4)))
            }
            if Double(r.minY) < top + 1 {   // 맨 위층 방 위의 청록 지붕(가로 화면)
                let rf = min(m * 0.22, top * 0.3)
                ctx.fill(hpoly([(Double(r.minX) - 16, top), (Double(r.minX) + 6, top - rf), (Double(r.maxX) - 6, top - rf), (Double(r.maxX) + 16, top)]), with: .color(teal))
                ctx.fill(hbox(Double(r.minX) - 16, top - 4, Double(r.width) + 32, 6, 2), with: .color(tealDk))
            }
        }
    }

    override func paintOver(_ ctx: GraphicsContext) {
        // 살아난 장난감은 어둠 속에서 은은히 빛난다
        for (k, i) in toys.enumerated() where vivid(i) && dark > 0.2 {
            let d = dolls[i], c = height(i), y = d.y - d.up - c * 0.9, r = c * 2.4
            ctx.fill(ellipsePath(d.x, y, r, r), with: .radialGradient(
                Gradient(colors: [vc(0xfff3c4, 0.42 * dark), vc(0xfff3c4, 0)]), center: CGPoint(x: d.x, y: y), startRadius: 2, endRadius: r))
            let f = (T * 0.6 + Double(k) * 0.37).truncatingRemainder(dividingBy: 1)
            Pen(g: ctx, k: 1).star(d.x + sin(T * 1.3 + Double(k) * 2) * c * 1.1, y - c * 0.6 - f * c * 1.2, 3.2 * (1 - f) + 1, vc(0xfff3c4, (1 - f) * dark), T + Double(k))
        }
        // 간판 전구의 불빛
        let on = signK < 4 || dark > 0.3
        if on {
            let p = at(roof, 0.5, up: 0.55)
            ctx.fill(ellipsePath(p.x, p.y, m * 0.9, m * 0.5), with: .radialGradient(
                Gradient(colors: [vc(0xffe08a, 0.12 + 0.2 * dark), vc(0xffe08a, 0)]), center: CGPoint(x: p.x, y: p.y), startRadius: 2, endRadius: m * 0.9))
        }
    }

    // MARK: 방

    override func paintRoom(_ g: GraphicsContext, _ room: Int, _ w: Double, _ h: Double, front: Bool) {
        let d = Pen(g: g, k: m)
        switch room {
        case roof: paintRoof(d, w / m, h / m, front)
        case attic: paintAttic(d, w / m, h / m, front)
        case bedroom: paintBedroom(d, w / m, h / m, front)
        case workshop: paintWorkshop(d, w / m, h / m, front)
        case window: paintWindow(d, w / m, h / m, front)
        default: paintShop(d, w / m, h / m, front)
        }
    }
    // 아래 그림들은 m을 1로 보는 붓(Pen)으로 그린다: w는 방 너비, Y는 바닥 높이(둘 다 m의 배수)

    private func paintRoof(_ d: Pen, _ w: Double, _ Y: Double, _ front: Bool) {
        guard !front else { return }
        let cx = w * 0.5, teal = vc(0x4fb8a0), cream = vc(0xfffaf0), s = slab / m
        // 굴뚝
        let kx = w * 0.1
        d.r(kx - 0.1, Y - 0.34, 0.2, 0.34, 0.01, vc(0xc8553d)); d.r(kx - 0.13, Y - 0.39, 0.26, 0.07, 0.02, cream)
        for (x, y) in [(-0.06, -0.12), (0.03, -0.22), (-0.03, -0.3)] { d.r(kx + x, Y + y, 0.07, 0.025, 0.005, vc(0xa84a36)) }
        // 양 끝 깃발
        for (i, x) in [0.02, w - 0.02].enumerated() {
            d.l([(x, Y), (x, Y - 0.5)], vc(0x8a6238), 0.025)
            let sgn = i == 0 ? 1.0 : -1.0
            d.p([(x, Y - 0.5), (x + sgn * 0.2, Y - 0.44 + sin(T * 3 + Double(i)) * 0.015), (x, Y - 0.36)], i == 0 ? .coral : .sky)
        }
        // 간판: 전구 테두리 안에 별과 공과 블록(글자는 없다)
        for x in [-0.45, 0.45] { d.r(cx + x - 0.025, Y - 0.3, 0.05, 0.3, 0, vc(0x8a6238)) }
        d.r(cx - 0.66, Y - 0.84, 1.32, 0.58, 0.08, .coral); d.r(cx - 0.6, Y - 0.78, 1.2, 0.46, 0.05, cream)
        let twirl = signK < 4 ? signK * 3 : sin(T) * 0.15, pop = signK < 0.5 ? sin(signK / 0.5 * .pi) * 0.04 : 0
        d.star(cx, Y - 0.55, 0.17 + pop, .mustard, twirl)
        d.e(cx - 0.38, Y - 0.55, 0.1, 0.1, .sky); d.r(cx - 0.48, Y - 0.57, 0.2, 0.04, 0, cream); d.e(cx - 0.38, Y - 0.55, 0.03, 0.03, .coral)
        d.r(cx + 0.29, Y - 0.64, 0.18, 0.18, 0.02, teal); d.star(cx + 0.38, Y - 0.55, 0.055, cream)
        let glow = signK < 4 || dark > 0.3
        for i in 0..<11 {
            for (row, y) in [Y - 0.81, Y - 0.29].enumerated() {
                let n = i + row * 5, lit = signK < 4 ? (Int(signK * 9) + n) % 3 == 0 : (glow ? sin(T * 2 + Double(n) * 1.3) > -0.3 : false)
                let c: [UInt32] = [0xf5c93a, 0xfffaf0, 0x4fa3dc]
                if lit { d.e(cx - 0.6 + Double(i) * 0.12, y, 0.045, 0.045, vc(0xffe08a, 0.45)) }
                d.e(cx - 0.6 + Double(i) * 0.12, y, 0.026, 0.026, vc(c[n % 3], lit ? 1 : 0.5))
            }
        }
        // 풍선 다발(누가 잡고 있지 않을 때는 기둥에 묶여 있다)
        let held = dolls.contains { $0.settled && $0.goal.room == roof && $0.goal.spot == 0 }
        if !held {
            let x = w * 0.88, sway = balloonK < 1.5 ? sin(balloonK * 12) * exp(-balloonK * 2.5) * 0.12 : 0
            d.r(x - 0.015, Y - 0.24, 0.03, 0.24, 0.01, vc(0x8a6238))
            balloons(d, x, Y - 0.24, sway)
        }
        // 지붕 바닥과 줄무늬 차양
        d.r(-0.08, Y, w + 0.16, s + 0.01, 0.02, teal); d.r(-0.08, Y, w + 0.16, 0.022, 0, vc(0x7fd0bc))
        let n = max(8, Int(w / 0.16)), sw = (w + 0.1) / Double(n)
        for i in 0..<n {
            let c = i % 2 == 0 ? Color.coral : cream, x = -0.05 + sw * Double(i)
            d.r(x, Y + s, sw, 0.045, 0, c); d.e(x + sw / 2, Y + s + 0.045, sw / 2, 0.03, c)
        }
    }
    /// 풍선 셋. (x, y)는 줄을 묶은 곳
    private func balloons(_ d: Pen, _ x: Double, _ y: Double, _ sway: Double) {
        for (i, c) in [Color.coral, .mustard, .sky].enumerated() {
            let bx = x + (Double(i) - 1) * 0.13 + sin(T * 1.3 + Double(i)) * 0.02 + sway * (1 + Double(i) * 0.3), by = y - 0.42 - (i == 1 ? 0.1 : 0)
            d.l([(x, y), (bx, by + 0.1)], vc(0x8a6238, 0.6), 0.008)
            d.e(bx, by, 0.085, 0.105, c); d.e(bx - 0.03, by - 0.04, 0.022, 0.03, vc(0xffffff, 0.5)); d.p([(bx - 0.015, by + 0.115), (bx + 0.015, by + 0.115), (bx, by + 0.095)], c)
        }
    }

    private func paintAttic(_ d: Pen, _ w: Double, _ Y: Double, _ front: Bool) {
        guard !front else { return }
        // 비스듬한 들보와 거미줄
        d.p([(0, 0), (0.3, 0), (0, 0.3)], vc(0xb9a078)); d.p([(w, 0), (w - 0.3, 0), (w, 0.3)], vc(0xb9a078))
        for a in [0.25, 0.7, 1.15] { d.l([(0.04, 0.04), (0.04 + cos(a) * 0.2, 0.04 + sin(a) * 0.2)], vc(0xffffff, 0.6), 0.006) }
        d.l([(0.16, 0.07), (0.12, 0.13), (0.07, 0.16)], vc(0xffffff, 0.6), 0.006)
        // 깜짝 상자
        let x = w * 0.27, plum = vc(0x9a7fd0)
        let cr = d.turned(x + 0.21, Y - 0.13, crankK < 2 ? crankK * 9 : 0)
        d.e(x + 0.21, Y - 0.13, 0.025, 0.025, .walnut); cr.l([(0, 0), (0.06, 0)], .walnut, 0.02); cr.e(0.06, 0, 0.022, 0.022, .mustard)
        if jackK > 0.03 {   // 튀어나온 삐에로
            let hgt = jackK * 0.4, wob = sin(jackT * 13) * exp(-jackT * 1.8) * 0.3
            let j = d.turned(x, Y - 0.26, wob)
            var pts: [(Double, Double)] = []
            for i in 0...8 { pts.append(((i % 2 == 0 ? -0.05 : 0.05) * (i == 0 || i == 8 ? 0 : 1), -hgt * Double(i) / 8)) }
            j.l(pts, vc(0x9aa7b4), 0.018)
            for i in 0..<5 { j.e(-0.1 + Double(i) * 0.05, -hgt - 0.005, 0.03, 0.022, .white) }   // 주름 깃
            j.e(0, -hgt - 0.1, 0.1, 0.1, vc(0xfbf6ea))
            j.p([(-0.085, -hgt - 0.15), (0.085, -hgt - 0.15), (0.03, -hgt - 0.34)], .sky); j.e(0.03, -hgt - 0.34, 0.03, 0.03, .mustard)
            for s in [-1.0, 1.0] { j.e(s * 0.04, -hgt - 0.115, 0.014, 0.018, .ink); j.e(s * 0.065, -hgt - 0.075, 0.02, 0.014, vc(0xe9867a, 0.7)) }
            j.e(0, -hgt - 0.085, 0.022, 0.022, .coral)
            j.l([(-0.035, -hgt - 0.055), (0, -hgt - 0.035), (0.035, -hgt - 0.055)], .ink, 0.01)
            let lid = d.turned(x - 0.2, Y - 0.26, -1.25)
            lid.r(0, -0.05, 0.4, 0.06, 0.02, vc(0x7c62b5))
        } else { d.r(x - 0.21, Y - 0.315, 0.42, 0.07, 0.03, vc(0x7c62b5)) }
        d.r(x - 0.2, Y - 0.26, 0.4, 0.26, 0.03, plum)
        d.r(x - 0.2, Y - 0.2, 0.4, 0.03, 0, .mustard); d.r(x - 0.2, Y - 0.07, 0.4, 0.03, 0, .mustard)
        d.star(x, Y - 0.125, 0.05, vc(0xfffaf0), crankK < 2 ? crankK * 3 : 0)
        // 흔들 목마
        let riding = rider != nil
        let rock = (rockK < 4 ? sin(rockK * 6) * exp(-rockK * 0.7) * 0.2 : 0) + (riding ? sin(T * 6.3) * 0.09 : 0)
        let hp = d.turned(w * 0.7, Y, rock), wood = vc(0xfbf6ea)
        var arc: [(Double, Double)] = []
        for i in 0...10 { let a = -1.0 + Double(i) * 0.2; arc.append((sin(a) * 0.3, -(1 - cos(a)) * 0.26 - 0.012)) }
        hp.l(arc, .coral, 0.035)
        hp.l([(-0.13, -0.03), (-0.1, -0.2)], wood, 0.035); hp.l([(0.13, -0.03), (0.1, -0.2)], wood, 0.035)
        hp.l([(-0.17, -0.25), (-0.26, -0.14)], .mustard, 0.03)
        hp.e(0, -0.24, 0.17, 0.075, wood)
        hp.p([(0.08, -0.26), (0.19, -0.47), (0.27, -0.42), (0.17, -0.22)], wood); hp.e(0.25, -0.45, 0.075, 0.045, wood, 0.5)
        hp.l([(0.1, -0.3), (0.17, -0.46)], .mustard, 0.03); hp.e(0.25, -0.46, 0.012, 0.014, .ink); hp.p([(0.17, -0.49), (0.2, -0.55), (0.22, -0.48)], wood)
        hp.r(-0.08, -0.325, 0.16, 0.045, 0.02, .sky)
        for (ex, ey) in [(-0.09, -0.22), (0.04, -0.2)] { hp.e(ex, ey, 0.022, 0.022, vc(0xe8604a, 0.7)) }
        // 벽에 걸린 북
        let dx = w * 0.88, dy = Y * 0.3 - (drumK < 0.25 ? sin(drumK / 0.25 * .pi) * 0.02 : 0)
        d.l([(dx - 0.09, dy - 0.02), (dx + 0.02, dy - 0.12), (dx + 0.09, dy - 0.02)], vc(0x8a6238), 0.012)
        d.r(dx - 0.09, dy - 0.03, 0.18, 0.12, 0.01, .coral)
        d.l([(dx - 0.09, dy + 0.07), (dx - 0.045, dy - 0.01), (dx, dy + 0.07), (dx + 0.045, dy - 0.01), (dx + 0.09, dy + 0.07)], vc(0xfffaf0), 0.012)
        d.r(dx - 0.1, dy - 0.045, 0.2, 0.03, 0.01, .mustard); d.r(dx - 0.1, dy + 0.075, 0.2, 0.03, 0.01, .mustard)
    }

    private func paintBedroom(_ d: Pen, _ w: Double, _ Y: Double, _ front: Bool) {
        let bedW = min(w * 0.3, 0.42), quilt: [Color] = [vc(0x3f9a88), .coral]
        for (i, s) in rooms[bedroom].spots.enumerated() {
            let x = w * s.fx
            if !front {
                let top = i == 0 ? 0.46 : 0.4
                d.r(x - bedW / 2, Y - top, bedW, top - 0.03, 0.06, .walnut)
                for sgn in [-1.0, 1.0] { d.r(x + sgn * (bedW / 2 - 0.035) - 0.02, Y - 0.06, 0.04, 0.06, 0.01, .walnut) }
                d.e(x, Y - 0.29, bedW * 0.4, 0.07, vc(0xfbf6ea))
            } else {
                d.r(x - bedW / 2, Y - 0.25, bedW, 0.22, 0.05, quilt[i]); d.r(x - bedW / 2, Y - 0.25, bedW, 0.06, 0.03, vc(0xfbf6ea))
                d.star(x, Y - 0.115, 0.045, vc(0xffffff, 0.5))   // 이불 무늬: 별
            }
        }
        guard !front else { return }
        // 협탁과 자명종: 누르면 따르릉
        let x = w * 0.9, ring = clockK < (phase == 3 ? 2.4 : 7), jx = ring ? sin(T * 55) * 0.008 : 0
        d.r(x - 0.09, Y - 0.26, 0.18, 0.26, 0.02, .beech); d.r(x - 0.1, Y - 0.28, 0.2, 0.035, 0.012, vc(0xc99a62)); d.e(x, Y - 0.13, 0.016, 0.016, .walnut)
        for s in [-1.0, 1.0] { d.e(x + jx + s * 0.045, Y - 0.415, 0.03, 0.025, .mustard); d.l([(x + jx + s * 0.04, Y - 0.29), (x + jx + s * 0.055, Y - 0.28)], .walnut, 0.014) }
        d.e(x + jx, Y - 0.35, 0.07, 0.07, .coral); d.e(x + jx, Y - 0.35, 0.052, 0.052, vc(0xfffaf0))
        d.l([(x + jx, Y - 0.35), (x + jx, Y - 0.39)], .ink, 0.01); d.l([(x + jx, Y - 0.35), (x + jx + 0.025, Y - 0.34)], .ink, 0.01)
        // 벽 선반의 과자 단지
        let sx = w * 0.86, sy = Y * 0.26, lid = jarK < 0.4 ? sin(jarK / 0.4 * .pi) * 0.04 : 0
        d.r(sx - 0.11, sy + 0.07, 0.22, 0.022, 0.008, .beech)
        d.r(sx - 0.06, sy - 0.05, 0.12, 0.12, 0.03, vc(0xdff3fa, 0.85))
        for (cx, cy) in [(-0.025, 0.04), (0.02, 0.045), (0.0, 0.01), (-0.02, -0.015)] { d.e(sx + cx, sy + cy, 0.028, 0.018, vc(0xd9a05a)) }
        d.r(sx - 0.05, sy - 0.075 - lid, 0.1, 0.03, 0.01, .coral); d.e(sx, sy - 0.085 - lid, 0.016, 0.016, .mustard)
    }

    private func paintWorkshop(_ d: Pen, _ w: Double, _ Y: Double, _ front: Bool) {
        guard !front else { return }
        let gray = vc(0x8d98a4)
        // 연장 판: 망치, 톱, 스패너
        d.r(w * 0.06, Y * 0.1, w * 0.5, Y * 0.24, 0.02, vc(0xdcc8a6))
        for i in 0..<3 {
            let sw = toolK[i] < 1.4 ? sin(toolK[i] * 13) * exp(-toolK[i] * 2.6) * 0.6 : 0
            d.e(w * (0.16 + 0.14 * Double(i)), Y * 0.14, 0.012, 0.012, .walnut)
            let t = d.turned(w * (0.16 + 0.14 * Double(i)), Y * 0.14, sw)
            switch i {
            case 0: t.r(-0.012, 0.0, 0.024, 0.15, 0.008, .walnut); t.r(-0.05, -0.01, 0.1, 0.045, 0.01, gray)
            case 1: t.p([(-0.02, 0.04), (0.045, 0.04), (0.02, 0.17), (-0.02, 0.17)], vc(0xc5ced6)); t.r(-0.04, 0.0, 0.09, 0.05, 0.015, .coral)
            default: t.l([(0, 0.03), (0, 0.15)], gray, 0.028); t.e(0, 0.02, 0.035, 0.035, gray); t.e(0, 0.005, 0.014, 0.02, vc(0xdcc8a6))
            }
        }
        // 수리대
        let bx = w * 0.3, hb = min(0.26, w * 0.25)
        for s in [-1.0, 1.0] { d.r(bx + s * (hb - 0.04) - 0.02, Y - 0.3, 0.04, 0.3, 0, vc(0xb58a58)) }
        d.r(bx - hb + 0.02, Y - 0.12, hb * 2 - 0.04, 0.022, 0, vc(0xb58a58))
        d.r(bx - hb - 0.02, Y - 0.33, hb * 2 + 0.04, 0.05, 0.015, .beech)
        d.r(bx - hb + 0.05, Y - 0.19, 0.1, 0.07, 0.01, .coral); d.r(bx - hb + 0.07, Y - 0.21, 0.06, 0.02, 0.01, vc(0xb8452f))   // 연장 통
        robotArt(d, bx + (robot == 1 ? sin(T * 34) * 0.005 : 0), Y - 0.33)
        // 물감 통 셋
        let px = w * 0.84, sy = Y * 0.4 + 0.07
        d.r(px - 0.15, sy, 0.3, 0.025, 0.008, .beech)
        for i in 0..<3 {
            let x = px - 0.13 + Double(i) * 0.09, c = vc(hues[(hue + i) % hues.count])
            let hopY = i == 0 && paintK < 0.3 ? sin(paintK / 0.3 * .pi) * 0.03 : 0
            d.r(x, sy - 0.085 - hopY, 0.075, 0.085, 0.012, vc(0xe9e4da)); d.r(x, sy - 0.06 - hopY, 0.075, 0.035, 0, c); d.e(x + 0.0375, sy - 0.085 - hopY, 0.0375, 0.012, c)
        }
        d.l([(px - 0.09, sy - 0.09), (px - 0.05, sy - 0.2)], .walnut, 0.014); d.e(px - 0.05, sy - 0.2, 0.014, 0.02, vc(hues[hue]))
    }
    /// 수리대 위의 로봇. (x, y)는 발밑
    private func robotArt(_ d: Pen, _ x: Double, _ y: Double) {
        let c = vc(hues[hue]), gray = vc(0x8d98a4), ok = robot == 2
        let wave = ok && robotK < 3 ? sin(robotK * 11) * 0.7 : 0, bob = ok && robotK < 3 ? abs(sin(robotK * 11)) * 0.015 : 0
        for s in [-1.0, 1.0] { d.r(x + s * 0.035 - 0.02, y - 0.05, 0.04, 0.05, 0.008, gray) }
        d.r(x - 0.075, y - 0.17 - bob, 0.15, 0.125, 0.02, c)
        d.e(x, y - 0.11 - bob, 0.03, 0.03, vc(0xfffaf0)); d.e(x, y - 0.11 - bob, 0.014, 0.014, ok ? .mustard : gray)
        // 팔: 고장 났을 때는 한쪽이 빠져 옆에 놓여 있고 용수철이 삐져나와 있다
        let la = d.turned(x - 0.085, y - 0.15 - bob, ok ? 0.3 + wave : 0.2)
        la.r(-0.02, 0, 0.04, 0.1, 0.015, gray)
        if robot == 0 {
            d.l([(x + 0.075, y - 0.15), (x + 0.1, y - 0.17), (x + 0.11, y - 0.14), (x + 0.135, y - 0.165), (x + 0.15, y - 0.13)], vc(0x5c6167), 0.012)
            d.r(x + 0.13, y - 0.035, 0.1, 0.035, 0.012, gray)
        } else {
            let ra = d.turned(x + 0.085, y - 0.15 - bob, ok ? -0.3 + wave : -0.2)
            ra.r(-0.02, 0, 0.04, 0.1, 0.015, gray)
        }
        // 머리
        let hd = d.turned(x, y - 0.17 - bob, robot == 0 ? 0.22 : 0)
        hd.r(-0.065, -0.105, 0.13, 0.095, 0.02, c); hd.r(-0.065, -0.105, 0.13, 0.03, 0.015, vc(0xffffff, 0.25))
        hd.l([(0, -0.105), (robot == 0 ? 0.03 : 0, -0.15)], gray, 0.012)
        hd.e(robot == 0 ? 0.03 : 0, -0.155, 0.018, 0.018, ok && Int(T * 4) % 2 == 0 ? .mustard : .coral)
        for s in [-1.0, 1.0] {
            if robot == 0 {
                hd.l([(s * 0.03 - 0.014, -0.075), (s * 0.03 + 0.014, -0.047)], .ink, 0.01); hd.l([(s * 0.03 + 0.014, -0.075), (s * 0.03 - 0.014, -0.047)], .ink, 0.01)
            } else { hd.e(s * 0.03, -0.06, 0.018, 0.018, ok ? vc(0xfff3c4) : .ink); if ok { hd.e(s * 0.03, -0.06, 0.008, 0.008, .ink) } }
        }
        hd.r(-0.03, -0.032, 0.06, 0.012, 0.004, .ink)
    }

    private func paintWindow(_ d: Pen, _ w: Double, _ Y: Double, _ front: Bool) {
        guard !front else { return }
        let cream = vc(0xfffaf0)
        // 큰 진열 유리: 바깥 하늘과 건너편 집들이 비친다
        let gx = w * 0.08, gw = w * 0.84, gy = Y * 0.16, gh = Y * 0.42
        d.r(gx - 0.025, gy - 0.025, gw + 0.05, gh + 0.05, 0.03, cream)
        d.g.fill(hbox(gx * m, gy * m, gw * m, gh * m, 0.015 * m), with: .color(skyLow))
        for (i, hx) in [0.14, 0.4, 0.66].enumerated() {
            let x = gx + gw * hx, hw = gw * 0.2, hh = 0.1 + Double(i % 2) * 0.05, c = vmix([0xf2c9a0, 0xbfe0d6, 0xf2b8b0][i], 0x2f3b55, dark * 0.75)
            d.r(x, gy + gh - hh, hw, hh, 0, c); d.p([(x - 0.01, gy + gh - hh), (x + hw / 2, gy + gh - hh - 0.07), (x + hw + 0.01, gy + gh - hh)], vmix(0xe8604a, 0x2f3b55, dark * 0.75))
            d.r(x + hw * 0.35, gy + gh - hh * 0.7, hw * 0.3, hh * 0.35, 0.005, dark > 0.3 ? vc(0xffe08a) : vc(0xfffaf0, 0.8))
        }
        d.r(gx + gw / 2 - 0.012, gy, 0.024, gh, 0, cream)
        d.p([(gx + 0.03, gy + 0.03), (gx + 0.1, gy + 0.03), (gx + 0.04, gy + 0.14)], vc(0xffffff, 0.35))
        d.r(gx - 0.05, gy + gh + 0.02, gw + 0.1, 0.035, 0.012, .beech)
        let n = 8, sw = (gw + 0.05) / Double(n)
        for i in 0..<n { let c = i % 2 == 0 ? Color.coral : cream; d.r(gx - 0.025 + sw * Double(i), gy - 0.06, sw, 0.05, 0, c); d.e(gx - 0.025 + sw * (Double(i) + 0.5), gy - 0.01, sw / 2, 0.025, c) }
        // 매달린 장난감 비행기: 누르면 한 바퀴
        let loop = planeK < 1.6 ? planeK / 1.6 * TAU : 0, px = w * 0.8 + sin(loop) * 0.1 + sin(T * 1.2) * 0.01, py = Y * 0.2 - (1 - cos(loop)) * 0.06
        d.l([(w * 0.8, 0), (px, py - 0.03)], vc(0x8a6238, 0.6), 0.007)
        let pl = d.turned(px, py, planeK < 1.6 ? sin(loop) * 0.5 : sin(T * 1.2) * 0.08)
        pl.e(0, 0, 0.09, 0.032, .coral); pl.p([(-0.02, -0.01), (0.03, -0.01), (0.0, -0.075), (-0.04, -0.075)], .mustard); pl.p([(-0.09, 0), (-0.11, -0.05), (-0.06, -0.01)], .mustard)
        pl.e(0.03, -0.008, 0.018, 0.014, vc(0xdff3fa)); pl.r(0.085, -0.045 * abs(cos(T * 20)), 0.012, 0.09 * abs(cos(T * 20)), 0.005, .walnut)
        // 회전목마
        let x = w * 0.28
        d.r(x - 0.19, Y - 0.05, 0.38, 0.05, 0.02, .coral); d.e(x, Y - 0.05, 0.19, 0.03, vc(0xf28a70))
        d.r(x - 0.014, Y - 0.5, 0.028, 0.45, 0, .mustard)
        let order = (0..<3).sorted { sin(spin + Double($0) * TAU / 3) < sin(spin + Double($1) * TAU / 3) }
        for i in order {
            let a = spin + Double(i) * TAU / 3, hx = x + cos(a) * 0.14, depth = sin(a), k = 0.85 + 0.15 * depth, hy = Y - 0.2 + sin(a * 2 + Double(i)) * 0.025
            let c: [Color] = [.sky, cream, vc(0x9a7fd0)], dir = -sin(a) >= 0 ? 1.0 : -1.0
            d.l([(hx, Y - 0.44), (hx, Y - 0.06)], vc(0xd9a441, 0.9), 0.01)
            d.e(hx, hy, 0.06 * k, 0.032 * k, c[i]); d.e(hx + dir * 0.06 * k, hy - 0.04 * k, 0.03 * k, 0.022 * k, c[i], dir * 0.6)
            d.l([(hx - 0.03 * k, hy + 0.02), (hx - 0.035 * k, hy + 0.06 * k)], c[i], 0.012); d.l([(hx + 0.03 * k, hy + 0.02), (hx + 0.035 * k, hy + 0.06 * k)], c[i], 0.012)
            d.r(hx - 0.02 * k, hy - 0.04 * k, 0.04 * k, 0.02 * k, 0.005, .coral)
        }
        d.p([(x - 0.23, Y - 0.44), (x, Y - 0.62), (x + 0.23, Y - 0.44)], .coral)
        d.p([(x - 0.08, Y - 0.44), (x, Y - 0.62), (x + 0.08, Y - 0.44)], cream)
        for i in 0..<6 { d.e(x - 0.19 + Double(i) * 0.076, Y - 0.44, 0.038, 0.028, i % 2 == 0 ? .coral : cream) }
        d.e(x, Y - 0.63, 0.025, 0.025, .mustard)
        // 블록 탑
        let tx = w * 0.76, cols: [Color] = [.sky, .mustard, .coral, vc(0x4fb8a0), vc(0x9a7fd0)], off = [0.0, 0.014, -0.012, 0.01, -0.004]
        if blocks == 0 {   // 와르르
            let k = min(1, toppleK * 3)
            for i in 0..<5 {
                let b = d.turned(tx + (Double(i) - 2) * 0.1 * k, Y - 0.055 - max(0, 0.12 * Double(i) * (1 - k)), Double(i) * 0.7 * k)
                b.r(-0.055, -0.055, 0.11, 0.11, 0.015, cols[i])
            }
        } else {
            for i in 0..<blocks {
                d.r(tx - 0.055 + off[i], Y - 0.11 * Double(i + 1), 0.11, 0.11, 0.015, cols[i])
                d.e(tx + off[i], Y - 0.11 * Double(i) - 0.055, 0.022, 0.022, vc(0xffffff, 0.5))
            }
        }
    }

    private func paintShop(_ d: Pen, _ w: Double, _ Y: Double, _ front: Bool) {
        guard !front else { return }
        let cream = vc(0xfffaf0), teal = vc(0x3f9a88)
        // 장난감 기찻길
        d.r(w * 0.04, Y - 0.014, w * 0.94, 0.014, 0, vc(0x8a6a44, 0.55))
        var tx = w * 0.05
        while tx < w * 0.97 { d.r(tx, Y - 0.02, 0.014, 0.02, 0, vc(0x8a6a44, 0.4)); tx += 0.08 }
        // 가게 문과 종
        let dx = w * 0.055, sw = bellK < 2 ? sin(bellK * 17) * exp(-bellK * 2.2) * 0.55 : 0
        d.r(dx - 0.16, Y - 0.64, 0.32, 0.64, 0.04, teal); d.r(dx - 0.11, Y - 0.58, 0.22, 0.3, 0.03, vmix(0xdff3fa, 0x3a4a78, dark * 0.8))
        d.p([(dx - 0.09, Y - 0.56), (dx - 0.03, Y - 0.56), (dx - 0.09, Y - 0.46)], vc(0xffffff, 0.35))
        d.e(dx + 0.11, Y - 0.22, 0.022, 0.022, .mustard)
        d.l([(dx - 0.12, Y - 0.86), (dx + 0.02, Y - 0.86)], .walnut, 0.02)
        let bp = d.turned(dx + 0.02, Y - 0.86, sw)
        bp.p([(-0.032, 0.02), (0.032, 0.02), (0.065, 0.12), (-0.065, 0.12)], .mustard); bp.e(0, 0.03, 0.034, 0.028, .mustard); bp.r(-0.075, 0.11, 0.15, 0.02, 0.01, vc(0xd9a441))
        let cp = d.turned(dx + 0.02, Y - 0.82, -sw * 1.5)
        cp.e(0, 0.14, 0.017, 0.017, .coral)
        // 기차 스위치
        let sx = w * 0.655
        d.r(sx - 0.07, Y - 0.1, 0.14, 0.1, 0.02, vc(0x4a5568)); d.r(sx - 0.07, Y - 0.1, 0.14, 0.025, 0.01, vc(0x6a7588))
        let lv = d.turned(sx, Y - 0.08, switchOn ? 0.5 : -0.5)
        lv.l([(0, 0), (0, -0.2)], vc(0xcfc6b4), 0.026); lv.e(0, -0.22, 0.042, 0.042, switchOn ? vc(0x4fb8a0) : .coral)
        // 선반과 그 아래 오르골·공·블록
        let x0 = w * 0.13, x1 = w * 0.465
        d.r(x0, Y - shelfUp - 0.3, x1 - x0, 0.3, 0.02, vc(0xeadfbf))
        for x in [x0 + 0.01, x1 - 0.04] { d.r(x, Y - shelfUp, 0.03, shelfUp, 0, vc(0xc99a62)) }
        d.r(x0 - 0.02, Y - shelfUp, x1 - x0 + 0.04, 0.035, 0.012, .beech)
        for s in rooms[shop].spots where s.only != nil { d.e(w * s.fx, Y - shelfUp - 0.004, 0.11, 0.012, vc(0x8a6238, 0.22)) }
        // 태엽 열쇠
        let kx = w * 0.3, ky = Y - 0.88
        d.e(kx, ky, 0.035, 0.035, .walnut)
        let kp = d.turned(kx, ky, wound < 3 ? wound * 7 : 0)
        kp.r(-0.012, -0.03, 0.024, 0.06, 0, vc(0xd9a441))
        for s in [-1.0, 1.0] { kp.e(s * 0.055, 0, 0.05, 0.06, .mustard); kp.e(s * 0.055, 0, 0.022, 0.03, vc(0xf6ecd2)) }
        // 오르골: 누르면 뚜껑이 열리고 춤추는 인형이 돈다
        let ox = w * 0.22, on = telling("ball") || boxK < 2.4
        d.r(ox - 0.1, Y - 0.11, 0.2, 0.11, 0.02, vc(0x9a7fd0)); d.r(ox - 0.1, Y - 0.065, 0.2, 0.018, 0, .mustard)
        d.e(ox + 0.115, Y - 0.05, 0.02, 0.02, .mustard)
        if on {
            let lid = d.turned(ox - 0.1, Y - 0.11, -1.1)
            lid.r(0, -0.022, 0.2, 0.026, 0.01, vc(0x7c62b5))
            let k = cos(T * 5)
            d.r(ox - 0.006, Y - 0.19, 0.012, 0.08, 0, cream)
            d.p([(ox - 0.045 * k, Y - 0.15), (ox + 0.045 * k, Y - 0.15), (ox, Y - 0.2)], vc(0xf2a6b8)); d.e(ox, Y - 0.215, 0.022, 0.022, vc(0xf0d9b5))
        } else { d.r(ox - 0.105, Y - 0.13, 0.21, 0.03, 0.012, vc(0x7c62b5)) }
        d.r(w * 0.295 - 0.05, Y - 0.1, 0.1, 0.1, 0.012, .sky); d.r(w * 0.295 - 0.02, Y - 0.19, 0.09, 0.09, 0.012, .mustard)
        let by = ballK < 1.4 ? abs(sin(ballK * 8)) * exp(-ballK * 2.4) * 0.26 : 0, bx = w * 0.36
        d.e(bx, Y - 0.075 - by, 0.075, 0.075, .coral); d.e(bx, Y - 0.075 - by, 0.075, 0.022, cream); d.e(bx - 0.025, Y - 0.105 - by, 0.02, 0.014, vc(0xffffff, 0.5))
        // 계산대와 금전 등록기
        let c0 = w * 0.84, cw = w * 0.14
        d.r(c0, Y - 0.32, cw, 0.32, 0.02, vc(0xc99a62)); d.r(c0, Y - 0.2, cw, 0.05, 0, teal); d.r(c0 - 0.02, Y - 0.34, cw + 0.04, 0.045, 0.015, .beech)
        let rx = w * 0.91, ry = Y - 0.34, out = tillK < 1.4 ? sin(min(1, tillK / 0.2) * .pi / 2) * (tillK > 1.0 ? (1.4 - tillK) / 0.4 : 1) * 0.07 : 0
        d.r(rx - 0.09 - out, ry - 0.045, 0.18, 0.04, 0.01, vc(0xb8452f)); d.e(rx - 0.09 - out, ry - 0.025, 0.012, 0.012, .mustard)
        d.r(rx - 0.09, ry - 0.15, 0.18, 0.11, 0.02, .coral); d.r(rx - 0.065, ry - 0.215, 0.13, 0.075, 0.015, cream)
        d.r(rx - 0.045, ry - 0.2, 0.09, 0.03, 0.006, tillK < 1.4 ? .mustard : vc(0x9bb5a8))
        for i in 0..<3 { d.e(rx - 0.045 + Double(i) * 0.045, ry - 0.095, 0.014, 0.014, cream) }
        d.l([(rx + 0.09, ry - 0.1), (rx + 0.13, ry - 0.16 + (tillK < 0.3 ? 0.05 : 0))], vc(0x5c6167), 0.014); d.e(rx + 0.13, ry - 0.16 + (tillK < 0.3 ? 0.05 : 0), 0.018, 0.018, .mustard)
        if wrapK < 3 {   // 포장 중인 선물
            let gx = w * 0.86, tie = clamp((wrapK - 0.8) / 1.2, 0, 1)
            d.r(gx - 0.055, ry - 0.1, 0.11, 0.1, 0.012, .sky)
            d.r(gx - 0.012, ry - 0.1, 0.024, 0.1 * tie, 0, .mustard); d.r(gx - 0.055, ry - 0.06, 0.11 * tie, 0.022, 0, .mustard)
            if tie >= 1 { for s in [-1.0, 1.0] { d.e(gx + s * 0.03, ry - 0.115, 0.03, 0.018, .mustard, s * -0.5) } }
        }
    }

    // MARK: 손에 든 것, 하는 일, 날아가는 것

    override func busy(_ g: GraphicsContext, _ n: Int, _ h: Double, _ t: Double, _ hands: inout [(Double, Double)]) {
        let twid = h * 0.14, ty = -h * 0.56
        switch n {
        case 0:   // 먼지떨이로 선반 털기
            let hx = -twid - h * 0.2 + cos(t * 6) * h * 0.04, hy = ty - h * 0.08 + sin(t * 6) * h * 0.05
            g.stroke(hseg(hx, hy, hx - h * 0.16, hy - h * 0.14), with: .color(.walnut), style: StrokeStyle(lineWidth: h * 0.03, lineCap: .round))
            for (dx, c) in [(-0.2, Color.coral), (-0.24, .mustard), (-0.17, .sky)] { g.fill(ellipsePath(hx + h * dx, hy - h * 0.2 + h * (dx + 0.2) * 0.6, h * 0.05, h * 0.09, -0.8), with: .color(c)) }
            hands[0] = (hx, hy)
        case 1:   // 망치질
            let a = abs(sin(t * 5.5)), hx = -twid - h * 0.14, hy = ty + h * 0.08 - a * h * 0.1
            var q = g
            q.translateBy(x: hx, y: hy); q.rotate(by: .radians(-(1.5 - a * 1.0)))
            q.fill(hbox(-h * 0.018, -h * 0.26, h * 0.036, h * 0.28, h * 0.01), with: .color(.walnut))
            q.fill(hbox(-h * 0.08, -h * 0.32, h * 0.16, h * 0.08, h * 0.015), with: .color(vc(0x8d98a4)))
            hands[0] = (hx, hy)
        case 2:   // 계산대에서 포장하기
            let s = wrapK < 3 ? sin(t * 8) * h * 0.035 : sin(t * 2) * h * 0.01
            hands = [(twid + h * 0.04, ty - h * 0.12 + s), (twid + h * 0.2, ty - h * 0.14 - s)]
        default:  // 풍선을 잡고 둥실
            let hx = twid + h * 0.1, hy = ty - h * 0.34
            balloons(Pen(g: g, k: m), hx / m, hy / m, balloonK < 1.5 ? sin(balloonK * 12) * exp(-balloonK * 2.5) * 0.1 : 0)
            hands[1] = (hx, hy)
        }
    }

    override func carry(_ g: GraphicsContext, _ prop: Int, _ h: Double) {
        gift(Pen(g: g, k: h), 0.15)   // 선물 상자
    }
    private func gift(_ d: Pen, _ s: Double) {
        d.r(-s, -s, s * 2, s * 1.8, s * 0.15, .sky); d.r(-s * 0.2, -s, s * 0.4, s * 1.8, 0, .mustard); d.r(-s, -s * 0.3, s * 2, s * 0.4, 0, .mustard)
        for sg in [-1.0, 1.0] { d.e(sg * s * 0.45, -s * 1.2, s * 0.5, s * 0.3, .mustard, sg * -0.5) }
    }

    override func paintToss(_ g: GraphicsContext, _ kind: Int) {
        let d = Pen(g: g, k: m)
        switch kind {
        case 0: gift(d, 0.06)
        case 1: d.e(0, 0, 0.045, 0.04, vc(0xd9a05a)); for (x, y) in [(-0.015, -0.01), (0.015, 0.005), (0, 0.02)] { d.e(x, y, 0.008, 0.008, vc(0x6e4a2e)) }   // 과자
        default: d.e(0, 0, 0.035, 0.035, .mustard); d.e(0, 0, 0.022, 0.022, vc(0xe0b02a))   // 동전
        }
    }

    // MARK: 장난감 셋(발밑이 원점, 오른쪽을 본다). 굳어 있을 때는 납작한 단추 눈, 살아나면 눈이 반짝이고 몸을 움직인다

    /// 몸 전체의 흔들림을 얹고, 살아 있는지를 알려 준다
    private func stance(_ g: GraphicsContext, _ v: HView, _ k: Int) -> (GraphicsContext, Bool) {
        var q = g
        let live = alive || scurry[k]
        if live {
            if v.act == .dance { q.rotate(by: .radians(sin(v.actT * 7) * 0.2)) }
            else if v.act == .stretch { q.scaleBy(x: 1, y: 1 + 0.12 * sin(clamp(v.actT / 1.1, 0, 1) * .pi)) }
            else if !v.moving, !v.held { q.translateBy(x: 0, y: -abs(sin(v.t * 2.6)) * v.c * 0.07) }
        } else if wound < 3 { q.rotate(by: .radians(sin(wound * 17) * 0.2 * (1 - wound / 3))) }       // 태엽 감긴 듯 달달
        else if telling("ball"), stage >= 1 { q.rotate(by: .radians(sin(T * 4.4) * 0.1)) }             // 오르골에 맞춰 까딱까딱
        return (q, live)
    }
    private func eye(_ d: Pen, _ x: Double, _ y: Double, _ r: Double, live: Bool, shut: Bool, wide: Bool = false) {
        if shut { d.l([(x - r, y - r * 0.2), (x, y + r * 0.5), (x + r, y - r * 0.2)], .ink, r * 0.5); return }
        let k = wide ? 1.45 : 1.0
        d.e(x, y, r * k, r * 1.15 * k, .ink)
        if live { d.e(x - r * 0.3, y - r * 0.4, r * 0.4, r * 0.4, .white) }
    }
    /// 눈을 감을 때: 살아 있으면 가끔 깜빡, 굳어 있으면 톡 쳤을 때 한쪽만 찡긋
    private func lids(_ v: HView, _ k: Int, _ live: Bool) -> (near: Bool, far: Bool) {
        if live { let b = (v.t * 0.37).truncatingRemainder(dividingBy: 1) > 0.94 || v.act == .hug; return (b, b) }
        return (wink[k] < 0.55, false)
    }

    private func paintBear(_ g: GraphicsContext, _ v: HView) {
        let (q, live) = stance(g, v, 0)
        let d = Pen(g: q, k: v.c), fur = vc(0xb9783c), dk = vc(0x8f5a2c), lt = vc(0xf3dcb8)
        let up = live && (v.act == .cheer || v.act == .startle || v.act == .stretch || v.held)
        let walk = v.moving ? sin(v.t * 12) * 0.1 : 0
        let wave = live && !v.moving && v.act == .none ? sin(v.t * 2.6) * 0.25 : 0
        d.e(-0.27 + walk, -0.13, 0.23, 0.15, dk); d.e(0.27 - walk, -0.13, 0.23, 0.15, dk)
        d.e(-0.5, up ? -1.02 : -0.7, 0.15, 0.3, dk, up ? 0.5 : -0.35)
        d.e(0, -0.62, 0.5, 0.52, fur); d.e(0.05, -0.55, 0.3, 0.33, lt)
        if v.pose == .busy(1), !v.moving, !v.held {   // 망치질
            let a = abs(sin(v.t * 5.5))
            d.e(0.5, -0.82, 0.15, 0.3, dk, -0.7)
            let hp = d.turned(0.66, -1.0, 0.2 + a * 1.1)
            hp.r(-0.035, -0.55, 0.07, 0.55, 0.02, .walnut); hp.r(-0.16, -0.68, 0.32, 0.16, 0.03, vc(0x8d98a4))
        } else { d.e(0.5, up ? -1.02 : -0.7 - abs(wave) * 0.3, 0.15, 0.3, dk, up ? -0.5 : 0.35 + wave) }
        let tilt = live && v.act == .tilt ? sin(v.actT * 3.4) * 0.3 : 0
        let hd = d.turned(0, -1.3, tilt)
        for s in [-1.0, 1.0] { hd.e(s * 0.34, -0.34, 0.18, 0.18, fur); hd.e(s * 0.34, -0.34, 0.09, 0.09, lt) }
        hd.e(0, 0, 0.47, 0.42, fur); hd.e(0.1, 0.13, 0.23, 0.17, lt); hd.e(0.14, 0.07, 0.075, 0.055, .ink)
        let shut = lids(v, 0, live), wide = live && v.act == .startle
        eye(hd, -0.1, -0.08, 0.06, live: live, shut: shut.far, wide: wide); eye(hd, 0.3, -0.08, 0.06, live: live, shut: shut.near, wide: wide)
        if live { hd.l([(0.05, 0.19), (0.14, 0.24), (0.23, 0.19)], .ink, 0.035) }
        if shine < 1.2 { hd.star(0.36, -0.3, 0.12 * sin(shine / 1.2 * .pi), .white, shine * 3) }
        d.p([(0.04, -0.95), (-0.2, -1.07), (-0.2, -0.83)], .coral); d.p([(0.04, -0.95), (0.28, -1.07), (0.28, -0.83)], .coral); d.e(0.04, -0.95, 0.065, 0.065, vc(0xb8452f))
    }

    private func paintEngine(_ g: GraphicsContext, _ v: HView) {
        let (q, live) = stance(g, v, 1)
        let d = Pen(g: q, k: v.c), ink = vc(0x2f3b55), skin = vc(0xf0d9b5), cream = vc(0xfffaf0)
        let roll = v.moving ? v.t * 11 : 0
        if live || v.moving {   // 굴뚝 연기
            for i in 0..<3 { let f = (v.t * 0.7 + Double(i) / 3).truncatingRemainder(dividingBy: 1); d.e(0.66 - f * 0.3, -1.5 - f * 0.6, 0.09 + f * 0.1, 0.09 + f * 0.1, vc(0xffffff, 0.7 * (1 - f))) }
        }
        d.r(-1.0, -0.52, 1.95, 0.22, 0.06, ink); d.p([(0.95, -0.5), (1.22, -0.22), (0.95, -0.22)], .mustard)
        d.r(-0.1, -1.0, 1.0, 0.5, 0.22, .coral); d.r(0.42, -1.0, 0.08, 0.5, 0, .mustard); d.e(0.9, -0.75, 0.07, 0.2, vc(0xb8452f))
        d.r(0.56, -1.36, 0.2, 0.4, 0.03, ink); d.r(0.5, -1.42, 0.32, 0.1, 0.04, .mustard); d.e(0.2, -1.02, 0.11, 0.09, .mustard)
        // 기관사: 줄무늬 작업복, 빨간 목수건, 줄무늬 모자
        d.p([(-0.86, -1.0), (-0.76, -1.36), (-0.38, -1.36), (-0.28, -1.0)], vc(0x34507c))
        for x in [-0.68, -0.5] { d.r(x, -1.36, 0.045, 0.36, 0, cream) }
        d.p([(-0.74, -1.38), (-0.4, -1.38), (-0.57, -1.2)], .coral)
        let up = live && (v.act == .cheer || v.act == .startle || v.held), wave = live && v.act != .startle ? abs(sin(v.t * 4)) * 0.22 : 0
        d.e(-0.2, up ? -1.6 : -1.24 - wave, 0.1, 0.1, skin)
        d.r(-1.0, -1.04, 0.86, 0.54, 0.06, .sky); d.r(-1.0, -1.04, 0.86, 0.1, 0.04, vc(0x2f6f9f)); d.e(-0.57, -0.74, 0.12, 0.12, .mustard)
        let tilt = live && v.act == .tilt ? sin(v.actT * 3.4) * 0.3 : 0
        let hd = d.turned(-0.57, -1.66, tilt)
        hd.e(0, 0, 0.33, 0.33, skin)
        hd.dome(0, -0.1, 0.35, 0.34, vc(0x4fa3dc)); for x in [-0.16, 0.0, 0.16] { hd.l([(x, -0.14), (x * 0.7, -0.4)], cream, 0.04) }
        hd.r(-0.02, -0.17, 0.52, 0.09, 0.04, vc(0x2f6f9f))
        let shut = lids(v, 1, live), wide = live && v.act == .startle
        eye(hd, -0.04, 0.03, 0.05, live: live, shut: shut.far, wide: wide); eye(hd, 0.2, 0.03, 0.05, live: live, shut: shut.near, wide: wide)
        hd.e(0.2, 0.15, 0.06, 0.04, vc(0xe9867a, 0.6))
        if live { hd.l([(0.02, 0.17), (0.09, 0.21), (0.16, 0.17)], .ink, 0.03) }
        if shine < 1.2 { d.star(0.3, -1.1, 0.14 * sin(shine / 1.2 * .pi), .white, shine * 3) }
        for x in [-0.66, 0.0, 0.62] {
            d.e(x, -0.22, 0.22, 0.22, ink); d.e(x, -0.22, 0.11, 0.11, .mustard)
            d.l([(x - cos(roll) * 0.17, -0.22 - sin(roll) * 0.17), (x + cos(roll) * 0.17, -0.22 + sin(roll) * 0.17)], cream, 0.04)
        }
    }

    private func paintDog(_ g: GraphicsContext, _ v: HView) {
        let (q, live) = stance(g, v, 2)
        let c = v.c, d = Pen(g: q, k: c), tan = vc(0xe0a85a), dk = vc(0x8a5630), lt = vc(0xf6e2bd)
        // 스프링: 걸으면 늘었다 줄고, 건드리면 출렁인다
        let boing = dogK < 1.4 ? sin(dogK * 17) * exp(-dogK * 2.6) * 0.3 : 0
        let s = (v.moving ? sin(v.t * 9) * 0.22 : (live ? sin(v.t * 2.2) * 0.04 : 0)) + boing
        let xr = -0.62 - s * 0.5, xf = 0.5 + s * 0.5
        let wag = live ? sin(v.t * (v.act == .none ? 6 : 14)) * 0.4 : 0
        let tl = d.turned(xr - 0.2, -0.66, -0.5 + wag)
        tl.l([(0, 0), (0, -0.34)], vc(0x9aa7b4), 0.05); tl.e(0, -0.38, 0.08, 0.08, dk)
        for x in [xr - 0.12, xr + 0.12] { d.r(x - 0.07, -0.3, 0.14, 0.3, 0.05, dk) }
        d.e(xr, -0.52, 0.34, 0.34, tan)
        for j in 0..<6 {
            let x = xr + 0.3 + (xf - xr - 0.56) * Double(j) / 5
            q.stroke(ellipsePath(x * c, -0.5 * c, 0.08 * c, 0.29 * c), with: .color(vc(0x9aa7b4)), lineWidth: max(1.2, 0.06 * c))
        }
        for x in [xf - 0.1, xf + 0.14] { d.r(x - 0.07, -0.3, 0.14, 0.3, 0.05, dk) }
        d.e(xf, -0.52, 0.32, 0.34, tan); d.r(xf - 0.02, -0.86, 0.3, 0.1, 0.04, .coral); d.e(xf + 0.13, -0.76, 0.045, 0.045, .mustard)
        let tilt = live && v.act == .tilt ? sin(v.actT * 3.4) * 0.35 : (live && v.act == .munch ? sin(v.actT * 9) * 0.12 : 0)
        let hd = d.turned(xf + 0.14, -1.12, tilt)
        hd.e(0, 0, 0.38, 0.34, tan); hd.e(0.3, 0.09, 0.24, 0.17, lt); hd.e(0.5, 0.03, 0.075, 0.06, .ink)
        hd.e(-0.24, 0.08, 0.14, 0.3, dk, 0.25)
        let shut = lids(v, 2, live)
        eye(hd, 0.1, -0.08, 0.06, live: live, shut: shut.near, wide: live && v.act == .startle)
        if live, v.act != .startle { hd.e(0.36, 0.23, 0.06, 0.08, .coral) }   // 혀
        if shine < 1.2 { hd.star(0.2, -0.36, 0.12 * sin(shine / 1.2 * .pi), .white, shine * 3) }
    }

    // MARK: 마을에 놓이는 그림(문 앞에서 손 흔드는 식구들. 100×100 칸, 땅은 y≈86)

    static func icon(_ g: GraphicsContext, _ t: Double) {
        let d = Pen(g: g, k: 1), skin = vc(0xf0d9b5), white = vc(0xfbf6ea)
        // 가게 주인 할아버지
        let b = abs(sin(t * 2.2)) * 2
        d.e(14, 89, 11, 2.4, vc(0x2f3b55, 0.12))
        d.p([(4, 88), (8, 66 - b), (20, 66 - b), (24, 88)], vc(0x3f9a88)); d.p([(9, 88), (10.5, 72 - b), (17.5, 72 - b), (19, 88)], white)
        d.r(12, 78 - b, 4, 3, 0.8, .mustard)
        d.e(14, 60 - b, 7.6, 7.6, skin)
        for s in [-1.0, 1.0] { d.e(14 + s * 7, 59 - b, 2.2, 3.2, white); d.e(14 + s * 1.9, 63 - b, 2.4, 1.1, white); d.e(14 + s * 2.9, 60 - b, 0.9, 1.2, .ink) }
        for s in [-1.0, 1.0] { g.stroke(ellipsePath(14 + s * 2.9, 60 - b, 2.1, 2.1), with: .color(vc(0x8a5c36)), lineWidth: 0.7) }
        d.p([(14, 67.5 - b), (11.5, 66 - b), (11.5, 69 - b)], .coral); d.p([(14, 67.5 - b), (16.5, 66 - b), (16.5, 69 - b)], .coral)
        d.e(26, 70 - b + sin(t * 9) * 1.6, 2.2, 2.2, skin)
        // 폴짝거리는 손녀
        let h = abs(sin(t * 2.6 + 1)) * 6
        d.e(80, 89, 9, 2, vc(0x2f3b55, 0.12))
        for s in [-1.0, 1.0] { d.e(80 + s * 6.8, 70 - h, 2, 3, vc(0x7a4a2a)) }
        d.p([(72, 88 - h), (75, 73 - h), (85, 73 - h), (88, 88 - h)], .coral)
        for (x, y) in [(77.0, 80.0), (82.0, 77.0), (84.0, 84.0), (78.0, 85.0)] { d.e(x, y - h, 0.9, 0.9, white) }
        d.e(80, 68 - h, 6.2, 6.2, skin); d.dome(80, 66 - h, 6.4, 5.2, vc(0x7a4a2a))
        for s in [-1.0, 1.0] { d.e(80 + s * 6.2, 66.5 - h, 1.3, 1.3, .mustard); d.e(80 + s * 2.3, 68.8 - h, 0.8, 1.05, .ink) }
        d.e(69, 74 - h + sin(t * 11) * 1.6, 1.9, 1.9, skin)
        // 곰 인형: 문간에서 빼꼼 내다보다가 가끔 찡긋
        let fur = vc(0xb9783c), lt = vc(0xf3dcb8), winks = (t * 0.25).truncatingRemainder(dividingBy: 1) > 0.9, bx = 56.0
        d.e(bx, 82, 5.4, 5.6, fur); d.e(bx + 0.4, 83, 3.2, 3.4, lt)
        for s in [-1.0, 1.0] { d.e(bx + s * 3.4, 70.6, 1.9, 1.9, fur); d.e(bx + s * 3, 87.4, 2.4, 1.6, vc(0x8f5a2c)) }
        d.e(bx, 74, 4.8, 4.4, fur); d.e(bx + 0.8, 75.4, 2.3, 1.7, lt); d.e(bx + 1.2, 74.8, 0.8, 0.6, .ink)
        d.e(bx - 1.4, 73.2, 0.65, 0.8, .ink)
        if winks { d.l([(bx + 2, 73), (bx + 2.7, 73.6), (bx + 3.4, 73)], .ink, 0.4) } else { d.e(bx + 2.6, 73.2, 0.65, 0.8, .ink) }
        d.p([(bx + 0.4, 78.4), (bx - 2, 77.2), (bx - 2, 79.6)], .coral); d.p([(bx + 0.4, 78.4), (bx + 2.8, 77.2), (bx + 2.8, 79.6)], .coral)
    }
}
