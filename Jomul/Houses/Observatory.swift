import SwiftUI

// 천문대 — "별밤 마을"의 건물 놀이. 밤에 깨어 있고 낮에 자는 집.
// 천문학자 할머니·손주·로봇 조수·부엉이·고양이가 아침(밤샘 뒤 코코아)·낮(잠)·저녁(일어나 채비)·밤(별 보기)을 산다.
// 방: 0 망원경 방(둥근 지붕이 열린다), 1 별 지도 방, 2 로켓 작업실, 3 부엌, 4 침실, 5 지붕 위 별 보는 자리(바깥)
// 확인용: JOMUL_PLAY=observatory, JOMUL_HOUSE=0…3(때),
//   JOMUL_HOUSE_STORY=dome|wish|rocket|cocoa|map|hoot|sunrise|potato|feed|scope|lullaby|alarm|charge|bowl|globe|jar|orrery|roof|lantern|hug|toy|wind|friends|pet

extension Play {
    static let observatory = Play(id: "observatory", name: "천문대", hint: "별을 보는 식구들의 밤을 들여다봐요.",
                                  make: { ObservatoryModel() }, icon: ObservatoryModel.icon)
}

final class ObservatoryModel: HouseModel {
    // 등장인물과 방 번호
    private let granny = 0, kid = 1, robot = 2, owl = 3, cat = 4
    private let scopeRoom = 0, mapRoom = 1, shop = 2, kitchen = 3, bedroom = 4, roof = 5
    private let wallScope: UInt32 = 0xd5d9ee

    /// 하늘에 그려지는 별자리 한 자리(shape -1은 빈 자리, k는 그려진 만큼)
    private struct Con { var shape = -1; var k = 0.0; var age = 0.0 }
    /// 점을 이어 그리는 별자리 모양들(가운데가 0, 반지름 1): 별, 하트, 물고기, 로켓, 고양이, 국자, 왕관
    private static let shapes: [[(Double, Double)]] = [
        [(0, -1), (0.59, 0.81), (-0.95, -0.31), (0.95, -0.31), (-0.59, 0.81), (0, -1)],
        [(0, 0.9), (-0.9, -0.1), (-0.5, -0.8), (0, -0.35), (0.5, -0.8), (0.9, -0.1), (0, 0.9)],
        [(-1, -0.5), (-0.5, 0), (0.2, -0.6), (0.95, 0), (0.2, 0.6), (-0.5, 0), (-1, 0.5), (-1, -0.5)],
        [(0, -1), (0.45, -0.2), (0.45, 0.5), (0.85, 0.95), (-0.85, 0.95), (-0.45, 0.5), (-0.45, -0.2), (0, -1)],
        [(-0.8, -0.9), (-0.45, -0.35), (0.45, -0.35), (0.8, -0.9), (0.85, 0.3), (0, 0.9), (-0.85, 0.3), (-0.8, -0.9)],
        [(-1, -0.4), (-0.5, -0.55), (-0.05, -0.3), (0.3, 0), (0.35, 0.6), (0.95, 0.55), (0.9, -0.05), (0.3, 0)],
        [(-0.9, 0.6), (-0.9, -0.5), (-0.45, 0.05), (0, -0.8), (0.45, 0.05), (0.9, -0.5), (0.9, 0.6), (-0.9, 0.6)],
    ]

    // 물건들(숫자는 누른 뒤 지난 시간. 9는 가만히 있는 상태)
    private var domeK = 0.0, domeTo = 0.0, crankK = 9.0, crankA = 0.0, domeTick = 0.0
    private var scopeK = 9.0, planet = 99.0, orreryA = 0.0, orreryV = 0.3
    private var cons = [Con(), Con(), Con()], nextShape = 0
    private var mapShape = 5, mapK = 1.0, globeA = 0.0, globeV = 0.2, jarK = 9.0
    private var rocket = 0, rocketT = 0.0, btnK = 9.0, chargeLv = 0.3, tools = [9.0, 9.0]   // rocket: 0 받침대, 1 셋-둘-하나, 2 솟는 중, 3 낙하산
    private var kettleK = 9.0, pourT = 0.0, pourTo = 0
    private var roast = 0, roastT = 0.0, smell = 0.0, acc = 0.0     // roast: 0 빈 통, 1 굽는 중, 2 다 익음
    private var bowlFull = false, bowlK = 9.0, bowlEat = 0.0
    private var clockK = 9.0, projK = 99.0, curtain = 0.0, curtainTo = 0.0
    private var chimes = [9.0, 9.0, 9.0, 9.0], lanternOn = false, lanternK = 9.0
    private var shootT = 9.0, shootDur = 1.0, shootA = (x: 0.0, y: 0.0), shootB = (x: 0.0, y: 0.0)
    private var flareT = 9.0, flareP = (x: 0.0, y: 0.0), roofAcc = 0.0, wishing = false

    // MARK: 등장인물·방·하루

    override func build() {
        let cream = vc(0xfbf6ea), gray = vc(0xc9ccd6)
        // 로봇 조수: 네모난 쇠 머리에 더듬이, 가슴에 불 켜진 단추. 삑삑 하고 대답한다
        var bot = HActor.person(tall: 0.38, voice: 880, HLook(
            robe: 0x7d8a96, skin: 0xbfcad6,
            trim: { g, h in
                g.fill(hbox(-h * 0.1, -h * 0.4, h * 0.2, h * 0.2, h * 0.03), with: .color(vc(0x2f3b55)))
                for (i, c) in [Color.coral, .mustard, .sage].enumerated() { g.fill(ellipsePath(-h * 0.055 + Double(i) * h * 0.055, -h * 0.3, h * 0.02, h * 0.02), with: .color(c)) }
                g.fill(hbox(-h * 0.25, -h * 0.08, h * 0.5, h * 0.08), with: .color(vc(0x5c6773)))
            },
            back: { g, r in
                g.fill(hbox(-r * 1.08, -r * 1.02, r * 2.16, r * 2.04, r * 0.34), with: .color(vc(0xbfcad6)))
                for s in [-1.0, 1.0] { g.fill(hbox(s * r * 1.16 - r * 0.14, -r * 0.24, r * 0.28, r * 0.48, r * 0.1), with: .color(vc(0x7d8a96))) }
            },
            hat: { g, r in
                g.stroke(hseg(0, -r * 1.0, 0, -r * 1.5), with: .color(vc(0x5c6773)), style: StrokeStyle(lineWidth: max(1.5, r * 0.12), lineCap: .round))
                g.fill(ellipsePath(0, -r * 1.56, r * 0.2, r * 0.2), with: .color(.coral))
            }))
        bot.say = { S.glass(1318.5, 0.35); DispatchQueue.main.asyncAfter(deadline: .now() + 0.13) { S.glass(1760, 0.3) } }
        cast = [
            // 천문학자 할머니: 별무늬 보라 옷에 크림색 숄, 흰 쪽머리, 동그란 안경
            .person(tall: 0.44, voice: 196, HLook(
                robe: 0x6a5aa8,
                trim: { g, h in
                    for (x, y) in [(-0.1, -0.16), (0.08, -0.26), (-0.02, -0.06), (0.14, -0.1)] { Pen(g: g, k: h).star(x, y, 0.035, .mustard) }
                    g.fill(hpoly([(-h * 0.2, -h * 0.56), (h * 0.2, -h * 0.56), (h * 0.12, -h * 0.4), (0, -h * 0.34), (-h * 0.12, -h * 0.4)]), with: .color(cream))
                },
                back: { g, r in g.fill(ellipsePath(0, -r * 1.05, r * 0.46, r * 0.4), with: .color(gray)) },
                top: { g, r in
                    var c = g; c.clip(to: ellipsePath(0, 0, r, r))
                    c.fill(ellipsePath(0, -r * 0.82, r * 1.15, r * 0.6), with: .color(gray))
                },
                face: { g, r in
                    for s in [-1.0, 1.0] { g.stroke(ellipsePath(s * r * 0.38, r * 0.04, r * 0.27, r * 0.27), with: .color(vc(0x8a5c36)), lineWidth: max(1, r * 0.09)) }
                    g.stroke(hseg(-r * 0.11, r * 0.02, r * 0.11, r * 0.02), with: .color(vc(0x8a5c36)), lineWidth: max(1, r * 0.09))
                })),
            // 손주: 별무늬 하늘색 잠옷, 양 갈래 머리
            .person(tall: 0.3, voice: 587.33, HLook(
                robe: 0x4fa3dc,
                trim: { g, h in
                    for (x, y) in [(-0.08, -0.14), (0.09, -0.24), (0.02, -0.4)] { Pen(g: g, k: h).star(x, y, 0.045, vc(0xfff3c4)) }
                    g.fill(hbox(-h * 0.25, -h * 0.06, h * 0.5, h * 0.06), with: .color(vc(0x3a82b8)))
                },
                back: { g, r in
                    for s in [-1.0, 1.0] {
                        g.fill(ellipsePath(s * r * 1.12, r * 0.1, r * 0.34, r * 0.42), with: .color(vc(0x8a4a2e)))
                        g.fill(ellipsePath(s * r * 0.98, -r * 0.3, r * 0.13, r * 0.13), with: .color(.mustard))
                    }
                },
                top: { g, r in
                    var c = g; c.clip(to: ellipsePath(0, 0, r, r))
                    c.fill(ellipsePath(0, -r * 0.8, r * 1.12, r * 0.58), with: .color(vc(0x8a4a2e)))
                })),
            bot,
            // 부엉이(울면 고양이가 지붕으로 올라간다)와 고양이
            .animal(size: 0.13, speed: 1.6, flies: true, say: { [unowned self] in hoot() }, paint: ObservatoryModel.paintOwl),
            .animal(size: 0.13, speed: 1.3, roams: true, say: { S.mew() }, paint: ObservatoryModel.paintCat),
        ]
        rooms = [
            // 0 망원경 방: 접안렌즈 앞 자리, 부엉이 횃대(깨어서·자면서)
            HRoom(wall: wallScope, spots: [HSpot(0.68, .busy(0)), HSpot(0.9, lift: 0.62, only: [owl]), HSpot(0.9, .sleep, lift: 0.62, only: [owl])]),
            // 1 별 지도 방
            HRoom(wall: 0xd6e6dc, lamp: 0.7, lampTint: .sage, spots: [HSpot(0.5, .busy(1))]),
            // 2 로켓 작업실: 단추 판 앞, 로봇 충전 자리, 로켓 칠하는 자리
            HRoom(wall: 0xe9dcc6, lamp: 0.5, lampTint: .sky, spots: [HSpot(0.36, .busy(2)), HSpot(0.13, .nap, lift: 0.04, only: [robot]), HSpot(0.64, .busy(7))]),
            // 3 부엌
            HRoom(wall: 0xf3e0c0, window: 0.44, lamp: 0.62, lampTint: .mustard, spots: [HSpot(0.54, .busy(3))]),
            // 4 침실: 침대 둘과 고양이 방석
            HRoom(wall: 0xd9d3ea, window: 0.44, lamp: 0.64, lampTint: .plum, spots: [HSpot(0.24, .sleep), HSpot(0.62, .sleep), HSpot(0.9, .nap, lift: 0.05, only: [cat])]),
            // 5 지붕 위 별 보는 자리: 벽 없이 하늘이 보인다. 기둥 꼭대기는 부엉이 자리
            HRoom(wall: nil, shade: nil, walk: 0.2...0.8, spots: [HSpot(0.9, lift: 0.6, only: [owl])]),
        ]
        // 세로: 지붕 자리와 둥근 지붕이 맨 위. 가로: 왼쪽부터 지붕 자리·작업실·둥근 지붕
        layTall = HLayout(grid: [[5, 0], [1, 2], [3, 4]], shaft: 1, top: 0.3, bottom: 0.94)
        layWide = HLayout(grid: [[5, 2, 0], [1, 3, 4]], shaft: 1, side: 0.1, top: 0.3, bottom: 0.9)
        ground = (0x7fb6a6, 0x9fcdbf)
        plan = [
            // 아침: 밤샘을 마치고 할머니는 코코아를 젓고, 아이는 본 별을 지도에 잇고, 로봇은 작업실
            [.spot(kitchen, 0), .spot(mapRoom, 0), .spot(shop, 0), .spot(roof, 0), .at(kitchen, 0.3)],
            // 낮: 모두 잔다(로봇은 충전하며 존다)
            [.spot(bedroom, 0), .spot(bedroom, 1), .spot(shop, 1), .spot(scopeRoom, 2), .spot(bedroom, 2)],
            // 저녁: 일어나 채비 — 할머니는 별 지도, 아이는 로켓을 칠하고, 로봇이 코코아를 끓인다
            [.spot(mapRoom, 0), .spot(shop, 2), .spot(kitchen, 0), .spot(scopeRoom, 1), .at(kitchen, 0.3)],
            // 밤: 지붕이 열리고 할머니는 망원경, 아이는 지붕에서 별을 가리킨다
            [.spot(scopeRoom, 0), .at(roof, 0.42, .busy(4)), .spot(shop, 0), .spot(roof, 0), .at(roof, 0.66)],
        ]
        pairs = [
            HPair(granny, kid) { [unowned self] a, b in hug(a, b) },                                 // 할머니와 아이: 꼭 안아 준다
            HPair(robot, kid) { [unowned self] a, b in                                                // 로봇과 아이: 반짝이 별 장난감을 건넨다
                give(a, b, 2) { [unowned self] in hop(b); play(b, .cheer); let p = above(b); stars(p.x, p.y, 5); S.glass(PENTA[8], 0.5) }
            },
            HPair(granny, robot, snug: 0.36) { [unowned self] a, b in                                 // 할머니와 로봇: 태엽을 감아 주면 삑삑 춤
                dance(a, b, [5, 5, 8, 7, 8, 9, 8]); say(b)
            },
            HPair(owl, cat) { [unowned self] a, b in friends(a, b) },                                 // 부엉이와 고양이: 코 인사
            HPair(cat, nil) { [unowned self] a, b in pet(a, b) },                                     // 고양이와 누구든: 쓰다듬기
            HPair(owl, nil) { [unowned self] a, b in pet(a, b) },                                     // 부엉이와 누구든(부엉 하면 고양이가 지붕으로)
        ]
    }

    override func phaseChanged() {
        domeTo = phase == 3 ? 1 : (phase == 1 ? 0 : domeTo)
        lanternOn = phase >= 2
        curtainTo = phase == 1 ? 1 : 0
        if phase != 3 { planet = 99 }
        wishing = false
        switch phase {
        case 1:   // 해가 높이 떴다: 모두 하품하며 잠자리로
            for i in dolls.indices where dolls[i].held == nil {
                dolls[i].wait = 0.5 + Double(i) * 0.35
                if cast[i].isPerson { play(i, .yawn); dolls[i].drowsy = 8 }
            }
        case 2:   // 해 질 녘: 기지개를 켜며 일어난다
            for i in dolls.indices where dolls[i].held == nil && cast[i].isPerson { play(i, .stretch); dolls[i].wait = 0.7 + Double(i) * 0.2 }
        case 3:   // 이 집의 밤은 환하다(침실만 비어 어둡다)
            lit = rooms.indices.map { $0 != bedroom }
        default: break
        }
    }
    override var busyNow: Bool { roast == 1 || rocket != 0 || abs(domeK - domeTo) > 0.02 }

    // MARK: 이야기

    /// 낮(모두 자는 때)에 불려 나온 식구는 하품하며 졸면서 온다
    private func drowse(_ who: [Int]) {
        guard phase == 1 else { return }
        for i in who where dolls[i].held == nil && cast[i].isPerson { dolls[i].drowsy = 99; play(i, .yawn) }
    }

    /// 지붕 손잡이: 드르륵 돌리면 둥근 지붕이 열리고, 온 식구가 망원경 방에 모여 차례로 들여다본다. 볼 때마다 하늘에 별자리가 그려진다
    private func turnCrank() {
        crankK = 0; S.tick(4); S.wood(PENTA[3], 0.45); Haptic.buzz(7)
        for i in present(scopeRoom) { hop(i, delay: Double(i) * 0.05) }
        guard !telling("scope") else { return }
        domeTo = 1
        begin(HTale(id: "scope", room: scopeRoom,
                    places: [granny: .spot(scopeRoom, 0), kid: .at(scopeRoom, 0.2), robot: .at(scopeRoom, 0.9), owl: .spot(scopeRoom, 1), cat: .at(scopeRoom, 0.42)],
                    pace: 1.25, lead: granny, beats: [
            HBeat(.there(granny, 10)) { [unowned self] in peek(granny, 0) },            // 할머니 먼저
            HBeat(.after(3.6)) { [unowned self] in                                      // 아이 차례: 발판에 올라선다
                hop(granny); move(granny, .at(scopeRoom, 0.2)); move(kid, .at(scopeRoom, 0.68, .busy(0), lift: 0.1))
            },
            HBeat(.there(kid, 8)) { [unowned self] in peek(kid, 1) },
            HBeat(.after(3.6)) { [unowned self] in                                      // 로봇 차례
                hop(kid); move(kid, .at(scopeRoom, 0.9)); move(robot, .spot(scopeRoom, 0))
            },
            HBeat(.there(robot, 8)) { [unowned self] in peek(robot, 2) },
            HBeat(.after(3.4)) { [unowned self] in                                      // 다 봤다: 만세
                for i in present(scopeRoom) { hop(i, delay: Double(i) * 0.08); play(i, .cheer); dolls[i].drowsy = 0 }
                let p = at(scopeRoom, 0.5, up: 0.8)
                stars(p.x, p.y, 7); S.boing(523.25, 0.4); notes([PENTA[5], PENTA[7], PENTA[9]], gap: 0.08) { S.glass($0, 0.45) }
                Haptic.buzz(6)
            },
            HBeat(.after(2.4)) {},
        ]))
        drowse([granny, kid, robot])
    }
    /// 망원경을 들여다본 식구: 별자리 하나가 하늘에 그려진다
    private func peek(_ i: Int, _ slot: Int) {
        guard here(i, scopeRoom), domeTo == 1 else { return }
        scopeK = 0; dolls[i].drowsy = 0
        hop(i); say(i); Haptic.buzz(5)
        newCon(slot)
    }
    private func newCon(_ slot: Int) {
        cons[slot] = Con(shape: nextShape % Self.shapes.count, k: 0, age: 0)
        nextShape += 1
        if slot == 1 { planet = 99 }
    }

    /// 별똥별: 하늘을 누르면 별똥별이 지나가고, 온 식구가 지붕으로 올라와 두 손 모아 소원을 빈다
    private func wish(_ x: Double, _ y: Double) {
        shootStar(x, y, 1.1); Haptic.buzz(6)
        for i in present(roof) { hop(i, delay: Double(i) * 0.05) }
        guard tale == nil else { return }
        wishing = false
        begin(HTale(id: "wish", room: roof,
                    places: [granny: .at(roof, 0.3, .busy(4)), kid: .at(roof, 0.47, .busy(4)), robot: .at(roof, 0.64, .busy(4)), owl: .spot(roof, 0), cat: .at(roof, 0.78)],
                    pace: 1.35, beats: [
            HBeat(.gathered(11)) { [unowned self] in    // 다 모였다: 큰 별똥별이 천천히 지나가고 모두 눈을 감고 소원
                let s = slot(1)
                shootStar(s.x, s.y, 2.6)
                wishing = true
                for i in present(roof) where cast[i].isPerson { dolls[i].goal.pose = .busy(5); dolls[i].drowsy = 2.9 }
                notes([5, 7, 9, 7, 9].map { PENTA[$0] }, gap: 0.3) { S.glass($0, 0.4) }
            },
            HBeat(.after(3)) { [unowned self] in        // 소원 끝: 만세
                wishing = false
                for i in present(roof) {
                    if cast[i].isPerson { dolls[i].goal.pose = .busy(4); dolls[i].drowsy = 0; play(i, .cheer) } else { play(i, .tilt) }
                    hop(i, delay: Double(i) * 0.08)
                    let p = above(i); hearts(p.x, p.y, 1)
                }
                let p = at(roof, 0.5, up: 0.75)
                stars(p.x, p.y, 7); S.boing(523.25, 0.4); Haptic.buzz(6)
            },
            HBeat(.after(2.6)) {},
        ]))
        drowse([granny, kid, robot])
    }
    private func shootStar(_ x: Double, _ y: Double, _ dur: Double) {
        let s = x < W * 0.5 ? 1.0 : -1.0
        shootA = (x - s * u * 0.26, y - u * 0.1); shootB = (x + s * u * 0.3, y + u * 0.12)
        shootT = 0; shootDur = dur
        notes([9, 8, 7, 5].map { PENTA[$0] * 2 }, gap: dur * 0.09) { S.glass($0, 0.28) }
    }

    /// 로켓 단추: 로봇이 와서 누르면 불 셋이 차례로 켜지고(셋-둘-하나) 작은 로켓이 슝 솟았다가 낙하산을 타고 돌아온다. 아이도 구경 온다
    private func tapRocket() {
        btnK = 0; S.click(true); Haptic.buzz(6)
        guard rocket == 0 else { return }
        if !isAsleep(kid), dolls[kid].goal.room != shop {
            send(kid, .at(shop, 0.6), stay: 11, pace: 1.5, wait: 0.4, then: { [unowned self] in play(kid, .look); hop(kid) })
        }
        if here(robot, shop), dolls[robot].goal.spot == 0 { stay(robot, 10); countdown(); return }
        send(robot, .spot(shop, 0), stay: 10, pace: 1.3, then: { [unowned self] in countdown() })
    }
    private func countdown() {
        guard rocket == 0 else { return }
        rocket = 1; rocketT = 0; btnK = 0
        hop(robot); say(robot)
    }
    private var rocketBase: (x: Double, y: Double) { at(shop, 0.84, up: 0.06) }
    /// 날고 있는 로켓의 자리(화면 좌표)
    private var rocketPoint: (x: Double, y: Double) {
        let b = rocketBase, far = b.y + m * 0.5
        switch rocket {
        case 2: return (b.x, b.y - min(far, m * 2.4 * rocketT * rocketT))
        case 3: let q = clamp(rocketT / 3.6, 0, 1); return (b.x + sin(rocketT * 2.2) * m * 0.07 * (1 - q), b.y - far * (1 - q))
        default: return b
        }
    }

    /// 주전자: 삐이 끓으면 할머니가 와서 코코아를 타 아이(자고 있으면 로봇에겐 기름통)에게 건넨다
    private func tapKettle() {
        kettleK = 0; Haptic.buzz(6)
        notes([1568, 1760, 1975.5], gap: 0.12) { S.glass($0, 0.35) }
        if !isAsleep(kid), dolls[kid].goal.room != kitchen { send(kid, .at(kitchen, 0.38), stay: 8, pace: 1.4, wait: 0.5) }
        let taken = dolls.contains { $0.kind != granny && $0.goal.room == kitchen && $0.goal.spot == 0 }
        send(granny, taken ? .at(kitchen, 0.7, .busy(3)) : .spot(kitchen, 0), stay: 6, pace: 1.2, then: { [unowned self] in
            hop(granny); S.drop(700, 0.4)
            dolls[granny].prop = 1
            pourTo = [kid, robot].first { !isAsleep($0) && dolls[$0].held == nil } ?? granny
            pourT = 1.1
        })
    }
    private func fed(_ i: Int) {
        hop(i); play(i, .munch); Haptic.buzz(4)
        let p = above(i)
        hearts(p.x, p.y, 1)
    }

    /// 별 지도: 누르면 아이가 와서 분필로 별을 잇고, 그 별자리가 하늘에도 뜬다
    private func tapChart() {
        S.pluck(PENTA[4], 0.4); Haptic.buzz(4)
        if here(kid, mapRoom), dolls[kid].goal.spot == 0 { stay(kid, 6); hop(kid); drawChart(); return }
        let taken = dolls.contains { $0.kind != kid && $0.goal.room == mapRoom && $0.goal.spot == 0 }
        send(kid, taken ? .at(mapRoom, 0.24, .busy(1)) : .spot(mapRoom, 0), stay: 7, pace: 1.5, then: { [unowned self] in hop(kid); say(kid); drawChart() })
    }
    private func drawChart() {
        mapShape = nextShape % Self.shapes.count; mapK = 0
        newCon(0)
    }

    /// 부엉이가 울면 고양이가 지붕으로 올라가고, 부엉이도 지붕 기둥으로 날아가 앉는다
    private func hoot() {
        notes([392, 329.63], gap: 0.3) { S.boing($0, 0.42) }
        guard tale == nil, !dolls.isEmpty else { return }
        if isAsleep(cat) { dolls[cat].awake = 3; play(cat, .startle); return }
        if !(dolls[cat].goal.room == roof && dolls[cat].errand <= 0) {
            if send(cat, .at(roof, 0.74), stay: 7, pace: 1.5, wait: 0.5, then: { [unowned self] in dolls[cat].face = 1; play(cat, .tilt); hop(cat); S.mew() }) { play(cat, .startle); hop(cat) }
        } else { play(cat, .tilt); hop(cat, delay: 0.3) }
        if free(owl), !isAsleep(owl), dolls[owl].goal.room != roof { send(owl, .spot(roof, 0), stay: 8, pace: 1.2, wait: 0.4, then: { [unowned self] in play(owl, .tilt) }) }
    }
    private func friends(_ o: Int, _ c: Int) {
        dolls[c].face = dolls[o].x >= dolls[c].x ? 1 : -1
        play(o, .tilt); play(c, .tilt); hop(o); hop(c, delay: 0.2)
        notes([392, 329.63], gap: 0.3) { S.boing($0, 0.4) }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) { S.mew() }
        let p = above(c); hearts(p.x, p.y, 3)
    }

    /// 군고구마 통: 다 익으면 달콤한 냄새에 고양이와 부엉이가 몰려온다. 한 번 더 누르면 와 있는 식구가 받아먹는다
    private func tapRoaster() {
        let p = at(kitchen, 0.2, up: 0.38)
        switch roast {
        case 0:
            roast = 1; roastT = 0; S.click(true); S.knock(.iron, 0.3); Haptic.buzz(8)
            // 불을 봐 줄 사람이 없으면 로봇이 부채를 들고 온다
            if !dolls.contains(where: { $0.goal.room == kitchen && $0.settled && cast[$0.kind].isPerson }) { send(robot, .at(kitchen, 0.42, .busy(6)), stay: 8, pace: 1.3) }
        case 1:
            S.squish(0.4); S.tick(2); Haptic.buzz(4)
            for _ in 0..<3 { emit(.steam, p.x + Double.random(in: -0.1...0.1) * m, p.y - m * 0.04, vx: Double.random(in: -8...8), vy: -30, life: 1.2, size: m * 0.03) }
        default:
            roast = 0; smell = 0; S.pop(); Haptic.buzz(6)
            if let e = [cat, owl, kid, granny, robot].first(where: { dolls[$0].held == nil && !dolls[$0].falling && roomAt(dolls[$0].x, dolls[$0].y - 2) == kitchen }) {
                toss(1, from: p, toDoll: e) { [unowned self] in fed(e); if e == cat { S.mew() } }
                stay(e, 4.5)
            } else {
                let e = isAsleep(kid) ? granny : kid
                toss(1, from: p, toDoll: e, dur: 0.9) { [unowned self] in fed(e) }
            }
        }
    }

    /// 망원경: 할머니가 와서 들여다보면(지붕이 닫혀 있으면 열리고) 고리 달린 별이 하늘에 뜬다
    private func tapScope() {
        scopeK = 0; S.tick(4); S.wood(PENTA[6], 0.4); Haptic.buzz(5)
        guard !telling("scope") else { return }
        domeTo = 1
        let g = dolls[granny]
        if g.goal.room == scopeRoom, g.goal.spot == 0, g.held == nil {
            stay(granny, 6)
            if g.settled { hop(granny); showPlanet() }
            return
        }
        let taken = dolls.contains { $0.kind != granny && $0.goal.room == scopeRoom && $0.goal.spot == 0 }
        send(granny, taken ? .at(scopeRoom, 0.3) : .spot(scopeRoom, 0), stay: 7, pace: 1.3, then: { [unowned self] in
            hop(granny); play(granny, .cheer); say(granny); showPlanet()
        })
    }
    private func showPlanet() {
        planet = 0; cons[1].shape = -1
        notes([PENTA[4], PENTA[7], PENTA[9]], gap: 0.12) { S.glass($0, 0.45) }
    }

    /// 별 등: 천장에 별이 돌고 자장가가 흐른다. 침실에 있던 식구는 하품하고 아이는 제 침대로 가서 눕는다
    private func tapProjector() {
        projK = 0; Haptic.buzz(5)
        notes([7, 5, 4, 5, 7, 9, 7, 4].map { PENTA[$0] }, gap: 0.42) { S.glass($0, 0.4) }
        let p = at(bedroom, 0.84, up: 0.9)
        tune(p.x, p.y, 2)
        for i in present(bedroom) where cast[i].isPerson && dolls[i].goal.pose != .sleep { play(i, .yawn); dolls[i].drowsy = 3 }
        guard !(dolls[kid].goal.room == bedroom && dolls[kid].goal.pose == .sleep) else { return }
        guard let bed = ([1, 0] as [Int]).first(where: { s in !dolls.contains { $0.kind != kid && $0.goal.room == bedroom && $0.goal.spot == s } }) else { return }
        if send(kid, .spot(bedroom, bed), stay: 12, wait: 1.2) { play(kid, .yawn); dolls[kid].drowsy = 6 }
    }

    /// 자명종: 따르릉 울리면 자던 식구가 모두 깜짝 놀라 깬다
    private func ringClock() {
        clockK = 0; Haptic.buzz(9)
        notes([1760, 1568, 1760, 1568, 1760, 1568], gap: 0.09) { S.bell($0, 0.35) }
        for i in dolls.indices where dolls[i].held == nil {
            if isAsleep(i) { dolls[i].awake = 5; play(i, .startle); hop(i, delay: Double(i) * 0.07) }
            else if here(i, bedroom) { play(i, .startle); hop(i) }
        }
    }

    /// 충전기: 로봇이 와서 올라서면 건전지가 차오르고, 다 차면 기지개를 켠다
    private func tapCharger() {
        S.click(true); S.glass(PENTA[2], 0.3); Haptic.buzz(5)
        if dolls[robot].goal.room == shop, dolls[robot].goal.spot == 1 { dolls[robot].awake = 2; hop(robot); return }
        send(robot, .spot(shop, 1), stay: 6.5, pace: 1.2, then: { [unowned self] in
            notes([PENTA[2], PENTA[4], PENTA[5], PENTA[7]], gap: 0.5) { S.glass($0, 0.3) }
        }, done: { [unowned self] in hop(robot); play(robot, .stretch); say(robot); let p = above(robot); stars(p.x, p.y, 4) })
    }

    /// 고양이 밥그릇: 달그락 채우면 고양이가 달려와 먹는다
    private func tapBowl() {
        bowlFull = true; bowlK = 0; S.crunch(0.3); S.tick(2); Haptic.buzz(4)
        if here(cat, kitchen), dolls[cat].errand > 0 { stay(cat, 4); eatBowl(); return }
        if isAsleep(cat) { dolls[cat].awake = 2 }
        send(cat, .at(kitchen, 0.56), stay: 4.5, pace: 1.7, wait: 0.3, then: { [unowned self] in eatBowl() })
    }
    private func eatBowl() { dolls[cat].face = -1; dolls[cat].roam = 6; play(cat, .munch); bowlEat = 2.6 }

    /// 지구본: 빙글 돌리면 할머니가 와서 들여다본다
    private func spinGlobe() {
        globeV = 9; S.tick(3); S.wood(PENTA[5], 0.4); Haptic.buzz(5)
        for i in present(mapRoom) { play(i, .look) }
        if here(granny, mapRoom) { hop(granny); return }
        send(granny, .at(mapRoom, 0.62), stay: 5, then: { [unowned self] in
            play(granny, .look); hop(granny); say(granny)
            let p = at(mapRoom, 0.84, up: 0.5); stars(p.x, p.y, 3)
        })
    }
    /// 별 담은 병: 별이 톡톡 튀어 오르고 고양이가 잡으러 달려온다
    private func shakeJar() {
        jarK = 0; Haptic.buzz(5)
        notes([PENTA[7], PENTA[9], PENTA[8]].map { $0 * 2 }, gap: 0.1) { S.glass($0, 0.3) }
        let p = at(mapRoom, 0.86, up: 0.76)
        stars(p.x, p.y, 6)
        if isAsleep(cat) { return }
        send(cat, .at(mapRoom, 0.72), stay: 4, pace: 1.8, wait: 0.2, then: { [unowned self] in dolls[cat].face = 1; play(cat, .startle); hop(cat); S.mew() })
    }
    /// 매달린 행성 모형: 빙글빙글 돌면 부엉이가 날아와 횃대에서 고개를 갸웃거린다
    private func spinOrrery() {
        orreryV = 7; Haptic.buzz(5)
        notes([PENTA[5], PENTA[6], PENTA[8], PENTA[9]], gap: 0.14) { S.glass($0, 0.35) }
        if here(owl, scopeRoom) { dolls[owl].awake = 4; play(owl, .tilt); hop(owl); return }
        send(owl, .spot(scopeRoom, 1), stay: 5, pace: 1.3, wait: 0.2, then: { [unowned self] in play(owl, .tilt); hop(owl); S.boing(392, 0.35) })
    }
    /// 지붕 등불: 켜면 반딧불이가 모이고 지붕 식구가 폴짝
    private func tapLantern() {
        lanternOn.toggle(); lanternK = 0; S.click(lanternOn); Haptic.buzz(6)
        if lanternOn { S.glass(PENTA[6], 0.4); for i in present(roof) { hop(i, delay: Double(i) * 0.06) } }
    }

    // MARK: 누르기

    override func tap(_ room: Int, _ p: HTap) {
        switch room {
        case scopeRoom:
            let px = (p.w * 0.68 - m * 0.2) / p.w
            if p.hit(0.1, up: 0.42, r: 0.17) { turnCrank() }
            else if p.wall(0.84, 0.16, r: 0.2), p.lx > p.w * 0.7 { spinOrrery() }
            else if p.hit(px, up: 0.55, r: 0.3) || p.hit(px - 0.1, up: 0.9, r: 0.2) { tapScope() }
        case mapRoom:
            if p.hit(0.86, up: 0.76, r: 0.15) { shakeJar() }
            else if p.hit(0.84, up: 0.26, r: 0.2) { spinGlobe() }
            else if p.lx < p.w * 0.68, p.ly > p.h * 0.1, p.ly < p.h * 0.62 { tapChart() }
        case shop:
            if p.hit(0.5, up: 0.3, r: 0.16) || p.hit(0.84, up: 0.24, r: 0.18) { tapRocket() }
            else if p.hit(0.13, up: 0.62, r: 0.17) || p.band(0, 0.26, up: 0, 0.2) { tapCharger() }
            else if p.ly > p.h * 0.16, p.ly < p.h * 0.5, p.lx > p.w * 0.24, p.lx < p.w * 0.44 {   // 벽에 건 연장 둘
                let i = p.lx < p.w * 0.34 ? 0 : 1
                tools[i] = 0; S.knock(i == 0 ? .iron : .wood, 0.4); Haptic.buzz(5)
            }
        case kitchen:
            if p.hit(0.82, up: 0.42, r: 0.17) { tapKettle() }
            else if p.hit(0.2, up: 0.3, r: 0.2) { tapRoaster() }
            else if p.hit(0.46, up: 0.04, r: 0.14) { tapBowl() }
        case bedroom:
            if p.wall(0.16, 0.34, r: 0.15) { ringClock() }
            else if p.wall(0.86, 0.34, r: 0.16) { tapProjector() }
            else if p.wall(0.44, 0.3, r: 0.15) { curtainTo = curtainTo > 0.5 ? 0 : 1; S.squish(0.3); Haptic.buzz(4) }
            else if p.up < m * 0.3 { S.squish(0.4); Haptic.buzz(3) }   // 폭신한 이불
        default:
            if p.hit(0.14, up: 0.42, r: 0.16) { tapLantern() }
            else if p.band(0.2, 0.8, up: 0.4, 0.66), p.up < p.h - m * 0.1 {   // 줄에 매단 별 풍경
                let i = clamp(Int(((p.lx / p.w - 0.3) / 0.14).rounded()), 0, 3)
                chimes[i] = 0; S.glass(PENTA[[5, 7, 8, 9][i]] * 2, 0.45); Haptic.buzz(4)
            } else if p.up > m * 0.66 { wish(p.x, p.y) }
        }
    }
    override func tapOutside(_ x: Double, _ y: Double) -> Bool {
        guard y < top - 2 else { return false }
        let d = domeGeo
        // 둥근 지붕을 누르면 열리고 닫힌다
        if y > d.base - d.ry - 8, abs(x - d.cx) < d.rx + 6, pow((x - d.cx) / (d.rx + 8), 2) + pow((d.base - y) / (d.ry + 8), 2) < 1 {
            guard !telling("scope") else { return true }
            domeTo = domeTo > 0.5 ? 0 : 1; crankK = 0
            if domeTo == 0 { planet = 99 }
            S.knock(.iron, 0.3); Haptic.buzz(6)
            return true
        }
        guard abs(x - shaftX) > shaftW * 0.6 || y < top - m * 0.3 else { return false }
        wish(x, y)
        return true
    }

    /// (확인용) JOMUL_HOUSE_STORY=<이름>: 시작 2초 뒤 손 없이 벌어진다
    override func demo(_ name: String) -> [(Double, () -> Void)] {
        func go(_ f: @escaping (ObservatoryModel) -> Void) -> () -> Void { { [unowned self] in f(self) } }
        switch name {
        case "dome": return [(2, go { $0.turnCrank() })]
        case "wish": return [(2, go { let s = $0.slot(1); $0.wish(s.x, s.y) })]
        case "rocket": return [(2, go { $0.tapRocket() })]
        case "cocoa": return [(2, go { $0.tapKettle() })]
        case "map": return [(2, go { $0.tapChart() })]
        case "hoot": return [(2, go { $0.say($0.owl) })]
        case "sunrise": return [(2, go { $0.advance() })]
        case "potato": return [(2, go { $0.tapRoaster() })]
        case "feed": return [(2, go { $0.tapRoaster() }), (13, go { $0.tapRoaster() })]
        case "scope": return [(2, go { $0.tapScope() })]
        case "lullaby": return [(2, go { $0.tapProjector() })]
        case "alarm": return [(2, go { $0.ringClock() })]
        case "charge": return [(2, go { $0.tapCharger() })]
        case "bowl": return [(2, go { $0.tapBowl() })]
        case "globe": return [(2, go { $0.spinGlobe() })]
        case "jar": return [(2, go { $0.shakeJar() })]
        case "orrery": return [(2, go { $0.spinOrrery() })]
        case "roof": return [(2, go { $0.place($0.granny, $0.roof, 0.3) }), (3, go { $0.place($0.robot, $0.roof, 0.6) })]
        case "lantern": return [(2, go { $0.tapLantern() })]
        case "hug": return [(2, go { $0.beside($0.kid, $0.granny) })]
        case "toy": return [(2, go { $0.beside($0.kid, $0.robot) })]
        case "wind": return [(2, go { $0.beside($0.granny, $0.robot) })]
        case "friends": return [(2, go { $0.place($0.cat, $0.roof, 0.78) })]
        case "pet": return [(2, go { $0.beside($0.cat, $0.kid) })]
        default: return []
        }
    }

    // MARK: 자리와 물건들의 시간

    /// 둥근 지붕(화면 좌표): 가운데, 밑변 높이, 가로·세로 반지름
    private var domeGeo: (cx: Double, base: Double, rx: Double, ry: Double) {
        let r = rect(scopeRoom), rx = Double(r.width) / 2 + 8
        return (Double(r.midX), Double(r.minY), rx, min(rx * 0.8, top * (wide ? 0.55 : 0.3)))
    }
    /// 망원경이 얹힌 축(화면 좌표)과 향하는 쪽
    private var pivot: (x: Double, y: Double) { let r = rect(scopeRoom); return (Double(r.minX) + Double(r.width) * 0.68 - m * 0.2, Double(r.maxY) - m * 0.55) }
    private let aim = (x: -0.342, y: -0.94)
    /// 하늘의 별자리 자리 셋: 0 지붕 자리 위, 1 그 위 먼 하늘, 2 둥근 지붕 곁
    private func slot(_ i: Int) -> (x: Double, y: Double, r: Double) {
        let r5 = rect(roof), d = domeGeo
        if wide {
            let r = min(m * 0.32, top * 0.3)
            switch i {
            case 0: return (Double(r5.midX) + m * 0.5, top + m * 0.02, m * 0.34)
            case 1: return (Double(r5.minX) + m * 0.5, top * 0.56, r)
            default: return (Double(rect(shop).midX) + m * 0.62, top * 0.5, r)
            }
        }
        switch i {
        case 0: return (Double(r5.midX), Double(r5.minY) + m * 0.26, m * 0.28)
        case 1: return (Double(r5.midX) - m * 0.1, top - m * 0.62, m * 0.27)
        default: return (d.cx + m * 0.16, d.base - d.ry - m * 0.34, m * 0.25)
        }
    }

    override func step(_ dt: Double) {
        crankK += dt; scopeK += dt; planet += dt; jarK += dt; btnK += dt; kettleK += dt; bowlK += dt; clockK += dt; projK += dt; lanternK += dt
        shootT += dt; flareT += dt
        for i in chimes.indices { chimes[i] += dt }
        for i in tools.indices { tools[i] += dt }
        for i in cons.indices where cons[i].shape >= 0 {
            // 별이 하나씩 이어질 때마다 맑은 소리
            let n = Double(Self.shapes[cons[i].shape].count - 1), was = Int(cons[i].k * n)
            cons[i].k = min(1, cons[i].k + dt / 2.6); cons[i].age += dt
            let now = Int(cons[i].k * n)
            if now != was { S.glass(PENTA[min(9, 2 + now)] * 2, 0.26) }
            if cons[i].age > 55 { cons[i].shape = -1 }
        }
        mapK = min(1, mapK + dt / 2.6)
        orreryA += orreryV * dt; orreryV += (0.3 - orreryV) * min(1, dt * 0.7)
        globeA += globeV * dt; globeV += (0.2 - globeV) * min(1, dt * 0.8)
        curtain += (curtainTo - curtain) * min(1, dt * 4)
        // 둥근 지붕: 드르륵 열리고 닫힌다
        if domeK != domeTo {
            domeK = domeTo > domeK ? min(domeTo, domeK + dt / 2.2) : max(domeTo, domeK - dt / 2.2)
            crankA += dt * 5 * (domeTo > 0.5 ? 1 : -1)
            domeTick += dt
            if domeTick > 0.22 { domeTick = 0; S.tick(1) }
            if domeK == domeTo { S.knock(.iron, 0.25); Haptic.buzz(5) }
        }
        // 로켓
        if rocket > 0 {
            let was = rocketT
            rocketT += dt
            switch rocket {
            case 1:
                if Int(rocketT / 1.0) != Int(was / 1.0) || was == 0 { S.wood(PENTA[max(0, 6 - Int(rocketT / 1.0) * 2)], 0.5); Haptic.buzz(4) }
                if rocketT > 3.2 {
                    rocket = 2; rocketT = 0
                    notes([3, 5, 7, 9].map { PENTA[$0] }, gap: 0.09) { S.boing($0, 0.4) }
                    S.squish(0.7); Haptic.buzz(9)
                    for i in present(shop) { play(i, .look); hop(i, delay: Double(i) * 0.06) }
                }
            case 2:
                let p = rocketPoint
                if Int(T * 60) % 2 == 0 { emit(.steam, p.x + Double.random(in: -4...4), p.y + m * 0.06, vx: Double.random(in: -14...14), vy: 40, life: 0.8, size: m * 0.03, free: true) }
                if p.y < -m * 0.3 { rocket = 3; rocketT = 0; S.pop() }
            default:
                if rocketT > 3.6 {
                    rocket = 0
                    let b = rocketBase
                    S.knock(.wood, 0.3); S.glass(PENTA[9], 0.4); stars(b.x, b.y - m * 0.2, 6); Haptic.buzz(6)
                    for i in present(shop) { play(i, .cheer); hop(i, delay: Double(i) * 0.06) }
                    if here(robot, shop) { say(robot) }
                }
            }
        }
        // 충전
        let charging = here(robot, shop) && dolls[robot].goal.spot == 1
        chargeLv = charging ? min(1, chargeLv + dt / 5.5) : max(0.3, chargeLv - dt / 30)
        // 코코아를 다 탔다: 잔을 건넨다
        if pourT > 0 {
            pourT -= dt
            if pourT <= 0 {
                let from = at(kitchen, 0.76, up: 0.42), who = pourTo
                dolls[granny].prop = 0
                if who == granny { fed(granny) }
                else { toss(who == robot ? 3 : 0, from: from, toDoll: who, dur: 0.8, spin: 0) { [unowned self] in fed(who); say(who) } }
            }
        }
        // 주전자 김
        if kettleK < 2.2, Int(T * 60) % 6 == 0 {
            let k = at(kitchen, 0.82, up: 0.5)
            emit(.steam, k.x + m * 0.08, k.y, vx: Double.random(in: 4...16), vy: -34, life: 1.1, size: m * 0.026)
        }
        // 군고구마
        let drum = at(kitchen, 0.2, up: 0.36)
        if roast == 1 {
            let was = roastT
            roastT += dt
            if Int(roastT / 0.8) != Int(was / 0.8) { S.squish(0.18) }
            acc += dt * 4
            if acc > 1 { acc = 0; emit(.steam, drum.x + Double.random(in: -0.08...0.08) * m, drum.y - m * 0.03, vx: Double.random(in: -8...8), vy: -26, life: 1.3, size: m * 0.028) }
            if roastT > 5 {
                roast = 2; smell = 3.5
                S.bell(1568, 0.6); Haptic.buzz(9)
                stars(drum.x, drum.y - m * 0.1, 5)
                // 달콤한 냄새에 고양이와 부엉이가 몰려온다
                if !isAsleep(cat) { send(cat, .at(kitchen, 0.4), stay: 8, pace: 1.7, wait: 0.7, then: { [unowned self] in dolls[cat].face = -1; play(cat, .tilt); S.mew() }) }
                if !isAsleep(owl), send(owl, .at(kitchen, 0.6), stay: 8, pace: 1.2, wait: 1.1, then: { [unowned self] in hop(owl); play(owl, .tilt) }) { play(owl, .startle) }
            }
        } else if roast == 2 { roastT += dt }
        if smell > 0 {
            smell -= dt; acc += dt * 5
            if acc > 1 { acc = 0; emit(.smell, drum.x + Double.random(in: -0.1...0.1) * m, drum.y - m * 0.08, vx: Double.random(in: -0.12...0.12) * m, vy: -m * Double.random(in: 0.38...0.56), life: 3, size: m * 0.045, free: true) }
        }
        // 고양이 밥
        if bowlEat > 0 { bowlEat -= dt; if bowlEat <= 0 { bowlFull = false; bowlK = 0; if here(cat, kitchen) { hop(cat); S.mew(); let p = above(cat); hearts(p.x, p.y, 1) } } }
        // 지붕 위: 올라온 사람은 별을 가리킨다. 가리킨 별이 가끔 반짝 커진다
        var gazers: [Int] = []
        for i in dolls.indices where cast[i].isPerson && here(i, roof) {
            if dolls[i].goal.pose == .stand { dolls[i].goal.pose = wishing ? .busy(5) : .busy(4) }
            if dolls[i].goal.pose == .busy(4) { gazers.append(i) }
        }
        if gazers.isEmpty { roofAcc = 2.6 } else {
            roofAcc += dt
            if roofAcc > 4, tale == nil, let i = gazers.randomElement() {
                roofAcc = 0
                let d = dolls[i], h = height(i)
                flareP = (clamp(d.x - h * Double.random(in: 0.5...1.3), 12, W - 12), max(m * 0.3, d.y - h - m * Double.random(in: 0.45...0.8)))
                flareT = 0
                hop(i); play(i, .cheer); S.glass(PENTA[Int.random(in: 6...9)] * 2, 0.35); Haptic.buzz(3)
                if here(cat, roof) { play(cat, .tilt) }
            }
        }
    }

    // MARK: 하늘과 건물 겉

    private func domePath(_ cx: Double, _ base: Double, _ rx: Double, _ ry: Double) -> Path {
        var pts: [(Double, Double)] = []
        for i in 0...24 { let a = Double.pi * Double(i) / 24; pts.append((cx - cos(a) * rx, base - sin(a) * ry)) }
        return hpoly(pts)
    }

    /// 점을 이어 그린 별자리(k만큼만 그려진다)
    private func paintCon(_ ctx: GraphicsContext, _ shape: Int, _ cx: Double, _ cy: Double, _ r: Double, _ k: Double, _ o: Double, line: Color, star: Color, dot: Double) {
        let pts = Self.shapes[shape].map { (cx + $0.0 * r, cy + $0.1 * r) }
        let n = pts.count - 1, f = k * Double(n), full = Int(f)
        var p = Path()
        p.move(to: CGPoint(x: pts[0].0, y: pts[0].1))
        for i in 0..<n {
            if i < full { p.addLine(to: CGPoint(x: pts[i + 1].0, y: pts[i + 1].1)) }
            else if i == full { let q = f - Double(full); p.addLine(to: CGPoint(x: pts[i].0 + (pts[i + 1].0 - pts[i].0) * q, y: pts[i].1 + (pts[i + 1].1 - pts[i].1) * q)) }
        }
        var g = ctx
        g.opacity = o
        g.stroke(p, with: .color(line), style: StrokeStyle(lineWidth: max(1.4, dot * 0.32), lineCap: .round, lineJoin: .round))
        for i in 0...min(full, n) where i < n || pts[n].0 != pts[0].0 || pts[n].1 != pts[0].1 {
            let tw = 1 + 0.18 * sin(T * 2.4 + Double(i) * 1.7)
            var s = g; s.translateBy(x: pts[i].0, y: pts[i].1)
            Pen(g: s, k: dot * tw).star(0, 0, 1, star, 0.2)
        }
    }

    override func paintGround(_ ctx: GraphicsContext) {
        super.paintGround(ctx)
        let night = clamp(dark * 1.5, 0, 1)
        // 별자리
        for (i, c) in cons.enumerated() where c.shape >= 0 {
            let s = slot(i), fade = clamp((55 - c.age) / 4, 0, 1)
            paintCon(ctx, c.shape, s.x, s.y, s.r, c.k, (0.55 + 0.45 * night) * fade, line: vmix(0xffffff, 0xfff3c4, night, 0.75), star: vmix(0xffffff, 0xffe9a0, night), dot: clamp(m * 0.036, 4, 7))
            if c.k >= 1, c.age < 4 {   // 다 이어지면 한 번 환하게 번진다
                let q = clamp((c.age - 2.6) / 1.2, 0, 1)
                ctx.fill(ellipsePath(s.x, s.y, s.r * (1 + q * 0.5), s.r * (1 + q * 0.5)), with: .color(vc(0xfff3c4, 0.12 * (1 - q))))
            }
        }
        // 망원경으로 찾은 고리 달린 별
        if planet < 16 {
            let s = slot(1), pop = planet < 0.5 ? sin(planet / 0.5 * .pi * 0.5) * 1.15 : 1 + 0.03 * sin(T * 2), o = clamp((16 - planet) / 2, 0, 1)
            var g = ctx
            g.opacity = o; g.translateBy(x: s.x, y: s.y); g.rotate(by: .radians(-0.35)); g.scaleBy(x: pop, y: pop)
            let d = Pen(g: g, k: s.r)
            d.e(0, 0, 0.95, 0.95, vc(0xfff3c4, 0.14))
            g.stroke(ellipsePath(0, 0, s.r * 0.86, s.r * 0.24), with: .color(vc(0xf2a6b8)), lineWidth: max(2, s.r * 0.09))
            d.e(0, 0, 0.46, 0.46, .mustard); d.r(-0.44, -0.12, 0.88, 0.1, 0.05, vc(0xe0a52a, 0.7)); d.r(-0.36, 0.1, 0.72, 0.08, 0.04, vc(0xe0a52a, 0.5))
            var front = Path()
            front.addArc(center: .zero, radius: 1, startAngle: .radians(0.12), endAngle: .radians(.pi - 0.12), clockwise: false)
            g.stroke(front.applying(CGAffineTransform(scaleX: s.r * 0.86, y: s.r * 0.24)), with: .color(vc(0xf2a6b8)), lineWidth: max(2, s.r * 0.09))
            d.eyes(0, -0.06, 0.16, 0.05)
        }
    }

    override func paintShell(_ ctx: GraphicsContext) {
        let white = vc(0xe9eefa), band = vc(0x5068ac), edge = vc(0x9aa8d0)
        let inside = [scopeRoom, mapRoom, shop, kitchen, bedroom]
        for room in inside {
            let r = rect(room)
            ctx.fill(hbox(Double(r.minX) - 10, Double(r.minY) - slab, Double(r.width) + 20, Double(r.height) + slab * 2, 4), with: .color(white))
        }
        // 사다리 탑과 고깔
        ctx.fill(hbox(shaftX - shaftW / 2 - 4, top - slab, shaftW + 8, bottom - top + slab, 3), with: .color(white))
        ctx.fill(hpoly([(shaftX - shaftW / 2 - 8, top - slab + 1), (shaftX, top - slab - shaftW * 0.5), (shaftX + shaftW / 2 + 8, top - slab + 1)]), with: .color(band))
        for room in inside {
            let r = rect(room)
            ctx.fill(hbox(Double(r.minX) - 10, Double(r.maxY), Double(r.width) + 20, slab), with: .color(band))
            if Double(r.minY) < top + 1, room != scopeRoom {   // 맨 위층 납작 지붕(가로 화면의 작업실)
                ctx.fill(hbox(Double(r.minX) - 13, top - slab - 3, Double(r.width) + 26, slab + 3, 3), with: .color(band))
                ctx.fill(hbox(Double(r.minX) - 13, top - slab - 3, Double(r.width) + 26, 3, 1.5), with: .color(edge))
            }
        }
        // 둥근 지붕: 겉껍질, 안쪽 벽, 열린 틈
        let d = domeGeo, outer = domePath(d.cx, d.base, d.rx, d.ry)
        ctx.fill(outer, with: .color(white))
        var rib = ctx
        rib.clip(to: outer)
        for k in [0.34, 0.68] { rib.stroke(ellipsePath(d.cx, d.base, d.rx * k, d.ry), with: .color(edge.opacity(0.55)), lineWidth: 1.5) }
        ctx.fill(domePath(d.cx, d.base, d.rx - 7, d.ry - 7), with: .color(vmix(wallScope, 0x1b2647, dark * (lit[scopeRoom] ? 0.1 : 0.5))))
        if domeK > 0.01 {
            let p = pivot, hw = m * 0.15 * domeK, L = (d.rx + d.ry) * 2.5, nx = -aim.y, ny = aim.x
            var s = ctx
            s.clip(to: outer)
            s.fill(hpoly([(p.x + nx * hw, p.y + ny * hw), (p.x + aim.x * L + nx * hw * 2.4, p.y + aim.y * L + ny * hw * 2.4),
                          (p.x + aim.x * L - nx * hw * 2.4, p.y + aim.y * L - ny * hw * 2.4), (p.x - nx * hw, p.y - ny * hw)]), with: .color(vmix(0xbcdde6, 0x1f2a4d, clamp(dark * 1.2, 0, 1))))
            for sgn in [-1.0, 1.0] {
                s.stroke(hseg(p.x + sgn * nx * hw, p.y + sgn * ny * hw, p.x + aim.x * L + sgn * nx * hw * 2.4, p.y + aim.y * L + sgn * ny * hw * 2.4), with: .color(edge), lineWidth: 2.5)
            }
            if dark > 0.5 {
                for i in 0..<3 {
                    let q = 0.42 + Double(i) * 0.1, sx = p.x + aim.x * L * q * 0.4 + nx * hw * (Double(i) - 1) * 0.9, sy = p.y + aim.y * L * q * 0.4 + ny * hw * (Double(i) - 1) * 0.9
                    s.fill(ellipsePath(sx, sy, 1.6, 1.6), with: .color(vc(0xfff3c4, 0.6 + 0.4 * sin(T * 2 + Double(i)))))
                }
            }
        }
        for sgn in [-1.0, 1.0] { ctx.fill(hbox(d.cx + sgn * (d.rx - 3) - 8, d.base - 5, 16, 7, 3), with: .color(edge)) }
        ctx.stroke(hseg(d.cx, d.base - d.ry, d.cx, d.base - d.ry - m * 0.07), with: .color(vc(0x4a5568)), style: StrokeStyle(lineWidth: 2, lineCap: .round))
        ctx.fill(ellipsePath(d.cx, d.base - d.ry - m * 0.08, m * 0.022, m * 0.022), with: .color(vc(0xe8604a, 0.55 + 0.45 * sin(T * 3))))
    }

    override func paintOver(_ ctx: GraphicsContext) {
        // 지붕 등불 빛과 반딧불이
        if lanternOn {
            let p = at(roof, 0.14, up: 0.42)
            ctx.fill(ellipsePath(p.x, p.y, m * 0.42, m * 0.42), with: .radialGradient(
                Gradient(colors: [vc(0xffe08a, 0.22 + 0.3 * dark), vc(0xffe08a, 0)]), center: CGPoint(x: p.x, y: p.y), startRadius: 2, endRadius: m * 0.42))
            for i in 0..<5 {
                let a = T * (0.5 + vrand(i, 3) * 0.5) + Double(i) * 1.3, rr = m * (0.14 + 0.1 * vrand(i, 5))
                let fx = p.x + cos(a) * rr * 1.5, fy = p.y - m * 0.06 + sin(a * 1.3) * rr, o = 0.5 + 0.5 * sin(T * 3 + Double(i) * 2)
                ctx.fill(ellipsePath(fx, fy, 4.5, 4.5), with: .color(vc(0xfff3a0, 0.25 * o)))
                ctx.fill(ellipsePath(fx, fy, 1.8, 1.8), with: .color(vc(0xfffbe0, 0.4 + 0.6 * o)))
            }
        }
        // 가리킨 별이 반짝 커진다
        if flareT < 1.6 {
            let q = flareT / 1.6, s = sin(q * .pi)
            ctx.fill(ellipsePath(flareP.x, flareP.y, m * 0.12 * s, m * 0.12 * s), with: .color(vc(0xfff3c4, 0.3 * s)))
            var g = ctx; g.translateBy(x: flareP.x, y: flareP.y)
            Pen(g: g, k: clamp(m * 0.07, 7, 13) * s).star(0, 0, 1, vc(0xfffbe6), flareT * 2)
        }
        // 별똥별
        if shootT < shootDur {
            let q = shootT / shootDur, x = shootA.x + (shootB.x - shootA.x) * q, y = shootA.y + (shootB.y - shootA.y) * q
            let tx = x - (shootB.x - shootA.x) * 0.3, ty = y - (shootB.y - shootA.y) * 0.3, o = sin(q * .pi)
            ctx.stroke(hseg(x, y, tx, ty), with: .linearGradient(Gradient(colors: [vc(0xffffff, 0.95 * o), vc(0xfff3c4, 0)]), startPoint: CGPoint(x: x, y: y), endPoint: CGPoint(x: tx, y: ty)),
                       style: StrokeStyle(lineWidth: clamp(m * 0.03, 3, 6), lineCap: .round))
            var g = ctx; g.translateBy(x: x, y: y); g.opacity = min(1, o * 1.6)
            Pen(g: g, k: clamp(m * 0.06, 7, 12)).star(0, 0, 1, vc(0xfffbe6), T * 5)
            if Int(T * 60) % 5 == 0, o > 0.3 { emit(.star, x, y, vy: 14, life: 0.5, size: 3, free: true) }
        }
        // 솟는 로켓, 낙하산 타고 내려오는 로켓
        if rocket >= 2 {
            let p = rocketPoint
            var g = ctx; g.translateBy(x: p.x, y: p.y)
            if rocket == 3 { g.rotate(by: .radians(sin(rocketT * 2.2) * 0.12)) }
            Self.rocketShape(Pen(g: g, k: m), flame: rocket == 2 ? 1 : 0, chute: rocket == 3, t: T)
        }
    }

    // MARK: 방

    override func paintRoom(_ g: GraphicsContext, _ room: Int, _ w: Double, _ h: Double, front: Bool) {
        let d = Pen(g: g, k: m)
        switch room {
        case scopeRoom: paintScopeRoom(d, w / m, h / m, front)
        case mapRoom: paintMapRoom(g, d, w / m, h / m, front)
        case shop: paintShop(d, w / m, h / m, front)
        case kitchen: paintKitchen(d, w / m, h / m, front)
        case bedroom: paintBedroom(g, w, h, front)
        default: paintRoof(d, w / m, h / m, front)
        }
    }
    // 아래 그림들은 m을 1로 보는 붓(Pen)으로 그린다: w는 방 너비, Y는 바닥 높이(둘 다 m의 배수)

    private func paintScopeRoom(_ d: Pen, _ w: Double, _ Y: Double, _ front: Bool) {
        guard !front else { return }
        let iron = vc(0x4a5568)
        // 지붕 손잡이: 돌리면 지붕이 열리고 모두 모인다
        let cx = w * 0.1, cy = Y - 0.42, bump = crankK < 0.4 ? sin(crankK / 0.4 * .pi) * 0.012 : 0
        d.l([(cx, 0), (cx, cy)], vc(0x8a94a8), 0.016)
        d.r(cx - 0.05, cy - 0.05, 0.1, 0.16, 0.02, vc(0x7d8a96))
        let wh = d.turned(cx, cy, crankA)
        wh.e(0, 0, 0.1 + bump, 0.1 + bump, .walnut); wh.e(0, 0, 0.075, 0.075, vc(wallScope))
        for i in 0..<4 { let a = Double(i) * .pi / 2; wh.l([(0, 0), (cos(a) * 0.085, sin(a) * 0.085)], .walnut, 0.02) }
        wh.e(0.085, 0, 0.032, 0.032, .coral); wh.e(0, 0, 0.022, 0.022, .mustard)
        // 발판(아이는 여기 올라서서 본다)
        let sx = w * 0.68
        for s in [-1.0, 1.0] { d.r(sx + s * 0.07 - 0.012, Y - 0.1, 0.024, 0.1, 0, vc(0xb58a58)) }
        d.r(sx - 0.1, Y - 0.1, 0.2, 0.03, 0.01, .beech)
        // 매달린 행성 모형
        let ox = w * 0.84, oy = Y * 0.13
        d.l([(ox, 0), (ox, oy)], vc(0x8a94a8), 0.01)
        let orbits: [(Double, Double, Color, Double)] = [(0.07, 0.022, .coral, 2.3), (0.11, 0.03, .sky, 1.4), (0.145, 0.026, .sage, 1.0)]
        for (i, o) in orbits.enumerated() {
            let a = orreryA * o.3 + Double(i) * 2.1
            guard sin(a) < 0 else { continue }
            d.l([(ox, oy), (ox + cos(a) * o.0, oy + sin(a) * 0.02)], vc(0x8a94a8, 0.7), 0.008); d.e(ox + cos(a) * o.0, oy + sin(a) * 0.02, o.1, o.1, o.2)
        }
        d.e(ox, oy, 0.045, 0.045, .mustard); d.e(ox - 0.012, oy - 0.012, 0.016, 0.016, vc(0xfff3c4))
        for (i, o) in orbits.enumerated() {
            let a = orreryA * o.3 + Double(i) * 2.1
            guard sin(a) >= 0 else { continue }
            d.l([(ox, oy), (ox + cos(a) * o.0, oy + sin(a) * 0.02)], vc(0x8a94a8, 0.7), 0.008); d.e(ox + cos(a) * o.0, oy + sin(a) * 0.02, o.1, o.1, o.2)
        }
        // 부엉이 횃대
        d.r(w * 0.9 - 0.1, Y - 0.62, 0.2, 0.025, 0.012, .walnut); d.l([(w * 0.9 + 0.09, Y - 0.6), (w - 0.005, Y - 0.52)], .walnut, 0.018)
        // 큰 망원경: 지붕이 열리면 길게 뻗는다
        let px = w * 0.68 - 0.2, py = Y - 0.55
        d.l([(px, py), (px - 0.14, Y)], .walnut, 0.03); d.l([(px, py), (px + 0.1, Y)], .walnut, 0.03); d.l([(px, py + 0.04), (px, Y - 0.02)], vc(0x7a5636), 0.025)
        let sw = scopeK < 1.3 ? sin(scopeK * 9) * exp(-scopeK * 2.5) * 0.1 : 0
        let tp = d.turned(px, py, atan2(aim.y, aim.x) + sw), ext = domeK * 0.3
        tp.r(0.36, -0.05, 0.3 + ext, 0.1, 0.02, vc(0x6fa3b8))                        // 속 통
        tp.r(0.6 + ext, -0.065, 0.07, 0.13, 0.02, .mustard)
        tp.e(0.67 + ext, 0, 0.012, 0.05, vc(0xbfe6f2))
        tp.r(-0.14, -0.07, 0.56, 0.14, 0.03, vc(0x4f8298))                           // 겉 통
        tp.r(-0.14, -0.07, 0.56, 0.035, 0.015, vc(0xffffff, 0.2))
        tp.r(0.08, -0.08, 0.05, 0.16, 0.01, .mustard); tp.r(0.38, -0.08, 0.05, 0.16, 0.01, .mustard)
        tp.r(0.0, -0.12, 0.2, 0.04, 0.015, iron)                                     // 길잡이 망원경
        tp.r(-0.25, -0.035, 0.12, 0.07, 0.02, iron); tp.r(-0.28, -0.045, 0.04, 0.09, 0.015, .walnut)   // 접안렌즈
        d.e(px, py, 0.04, 0.04, .walnut); d.e(px, py, 0.018, 0.018, .mustard)
    }

    private func paintMapRoom(_ g: GraphicsContext, _ d: Pen, _ w: Double, _ Y: Double, _ front: Bool) {
        guard !front else { return }
        // 별 지도: 누르면 아이가 와서 별을 잇는다
        let cw = min(0.56, w * 0.56), cx = w * 0.06 + cw / 2, cy = Y * 0.34, ch = min(0.44, Y * 0.4)
        d.r(cx - cw / 2, cy - ch / 2, cw, ch, 0.025, .walnut); d.r(cx - cw / 2 + 0.025, cy - ch / 2 + 0.025, cw - 0.05, ch - 0.05, 0.012, vc(0x2f3b6a))
        for i in 0..<9 { d.e(cx + (vrand(i, 11) - 0.5) * (cw - 0.1), cy + (vrand(i, 12) - 0.5) * (ch - 0.1), 0.007, 0.007, vc(0xfff3c4, 0.45)) }
        paintCon(g, mapShape, cx * m, cy * m, min(cw, ch) * 0.36 * m, mapK, 1, line: vc(0xffffff, 0.85), star: .mustard, dot: clamp(m * 0.03, 3.5, 6))
        d.r(cx - cw / 2 + 0.03, cy + ch / 2, cw - 0.06, 0.022, 0.01, .beech); d.r(cx - 0.02, cy + ch / 2 - 0.012, 0.07, 0.018, 0.008, vc(0xfbf6ea))   // 분필 받침
        // 지구본: 빙글 돌리면 할머니가 온다
        let gx = w * 0.84, gy = Y - 0.27
        d.p([(gx - 0.07, Y), (gx + 0.07, Y), (gx + 0.03, Y - 0.05), (gx - 0.03, Y - 0.05)], .walnut); d.r(gx - 0.012, Y - 0.14, 0.024, 0.1, 0, .walnut)
        d.arc(gx, gy, 0.135, vc(0xd9a441), 0.02)
        d.e(gx, gy, 0.115, 0.115, .sky)
        var c = d.g
        c.clip(to: ellipsePath(gx * m, gy * m, 0.115 * m, 0.115 * m))
        let cp = Pen(g: c, k: m)
        for (i, y) in [-0.05, 0.03, -0.01, 0.06].enumerated() {
            let off = (globeA * 0.07 + Double(i) * 0.16).truncatingRemainder(dividingBy: 0.6) - 0.3
            cp.e(gx + off, gy + y, 0.05 + 0.012 * Double(i % 2), 0.032, .sage)
        }
        d.e(gx - 0.04, gy - 0.05, 0.03, 0.02, vc(0xffffff, 0.35), -0.5)
        // 별 담은 병: 흔들면 별이 튀어 오른다
        let jx = w * 0.86, jy = Y - 0.68, shake = jarK < 0.8 ? sin(jarK * 40) * 0.008 * (1 - jarK / 0.8) : 0
        d.r(jx - 0.1, jy, 0.2, 0.022, 0.01, .beech)
        d.r(jx - 0.055 + shake, jy - 0.15, 0.11, 0.15, 0.03, vc(0xffffff, 0.55)); d.r(jx - 0.04 + shake, jy - 0.17, 0.08, 0.03, 0.01, .coral)
        for i in 0..<3 {
            let hopY = jarK < 1 ? abs(sin(jarK * 9 + Double(i))) * 0.04 * (1 - jarK) : 0
            d.star(jx - 0.025 + Double(i) * 0.025 + shake, jy - 0.035 - Double(i % 2) * 0.045 - hopY, 0.022, .mustard, T * 0.6 + Double(i))
        }
    }

    private func paintShop(_ d: Pen, _ w: Double, _ Y: Double, _ front: Bool) {
        guard !front else { return }
        let steel = vc(0x5f7fa8), dk = vc(0x3f5a80)
        // 로봇 충전기: 바닥 판과 벽의 건전지
        let cx = w * 0.13, on = here(robot, shop) && dolls[robot].goal.spot == 1
        d.r(cx - 0.11, Y - 0.04, 0.22, 0.04, 0.015, dk); d.r(cx - 0.09, Y - 0.05, 0.18, 0.02, 0.01, on ? .sage : steel)
        d.l([(cx - 0.1, Y - 0.03), (cx - 0.12, Y - 0.4), (cx - 0.06, Y - 0.56)], dk, 0.014)
        d.r(cx - 0.065, Y - 0.72, 0.13, 0.2, 0.025, vc(0xfbf6ea)); d.r(cx - 0.025, Y - 0.745, 0.05, 0.03, 0.01, vc(0xfbf6ea))
        let lv = chargeLv, fill = lv > 0.8 ? Color.sage : (lv > 0.45 ? .mustard : .coral)
        d.r(cx - 0.05, Y - 0.535 - 0.17 * lv, 0.1, 0.17 * lv, 0.015, fill)
        if on { d.p([(cx + 0.012, Y - 0.69), (cx - 0.03, Y - 0.62), (cx, Y - 0.62), (cx - 0.012, Y - 0.555), (cx + 0.03, Y - 0.63), (cx, Y - 0.63)], vc(0xffffff, 0.6 + 0.4 * sin(T * 8))) }
        // 벽에 건 연장: 스패너와 망치
        for i in 0..<2 {
            let x = w * (0.29 + 0.1 * Double(i)), y = Y * 0.2, sw = tools[i] < 1.4 ? sin(tools[i] * 13) * exp(-tools[i] * 2.6) * 0.6 : 0
            d.e(x, y, 0.014, 0.014, dk)
            let tp = d.turned(x, y, sw)
            if i == 0 {
                tp.r(-0.013, 0, 0.026, 0.2, 0.01, steel); tp.e(0, 0.215, 0.035, 0.035, steel); tp.e(0, 0.23, 0.016, 0.022, vc(0xe9dcc6))
            } else {
                tp.r(-0.012, 0, 0.024, 0.19, 0.01, vc(0xb58a58)); tp.r(-0.05, 0.17, 0.1, 0.05, 0.012, dk)
            }
        }
        // 단추 판: 불 셋이 차례로 켜지면 발사
        let bx = w * 0.5, press = btnK < 0.25 ? 0.012 : 0.0, n = rocket == 1 ? min(3, Int(rocketT / 1.0) + 1) : (rocket >= 2 ? 3 : 0)
        d.p([(bx - 0.1, Y), (bx - 0.1, Y - 0.24), (bx + 0.1, Y - 0.3), (bx + 0.1, Y)], steel); d.p([(bx - 0.11, Y - 0.24), (bx + 0.11, Y - 0.3), (bx + 0.11, Y - 0.275), (bx - 0.11, Y - 0.215)], dk)
        for i in 0..<3 { d.e(bx - 0.055 + Double(i) * 0.055, Y - 0.14, 0.02, 0.02, i < n ? [Color.coral, .mustard, .sage][i] : vc(0x3f4a57)) }
        if n > 0 { d.e(bx - 0.055 + Double(n - 1) * 0.055, Y - 0.14, 0.04, 0.04, vc(0xfff3c4, 0.35)) }
        d.r(bx - 0.045, Y - 0.305, 0.09, 0.03, 0.01, vc(0x3f4a57)); d.dome(bx, Y - 0.3 + press, 0.038, 0.04 - press, .coral)
        // 발사대와 로켓
        let rx = w * 0.84
        d.r(rx - 0.11, Y - 0.05, 0.22, 0.05, 0.012, dk); d.r(rx - 0.085, Y - 0.07, 0.17, 0.03, 0.01, steel)
        d.l([(rx + 0.1, Y - 0.05), (rx + 0.1, Y - 0.4)], vc(0xd9a441), 0.016); d.l([(rx + 0.1, Y - 0.3), (rx + 0.05, Y - 0.3)], vc(0xd9a441), 0.014)
        if rocket < 2 {
            let shake = rocket == 1 ? sin(T * 44) * 0.004 * min(1, rocketT) : 0
            var g = d.g; g.translateBy(x: (rx + shake) * m, y: (Y - 0.06) * m)
            Self.rocketShape(Pen(g: g, k: m), flame: rocket == 1 ? rocketT / 6 : 0, chute: false, t: T)
        }
    }

    private func paintKitchen(_ d: Pen, _ w: Double, _ Y: Double, _ front: Bool) {
        guard !front else { return }
        let x = w * 0.2, iron = vc(0x5c6167)
        // 군고구마 통
        d.r(x + 0.07, 0, 0.05, Y - 0.3, 0, vc(0x3f4347))
        d.r(x - 0.16, Y - 0.34, 0.32, 0.3, 0.07, iron); d.r(x - 0.18, Y - 0.36, 0.36, 0.045, 0.02, vc(0x3f4347))
        for s in [-1.0, 1.0] { d.r(x + s * 0.11 - 0.015, Y - 0.05, 0.03, 0.05, 0, vc(0x3f4347)) }
        let hot = roast == 1 ? 0.7 + 0.3 * sin(T * 7) : (roast == 2 ? 0.5 : 0.2)
        d.r(x - 0.1, Y - 0.25, 0.2, 0.14, 0.03, vc(0x2c2f33)); d.r(x - 0.085, Y - 0.235, 0.17, 0.11, 0.02, vc(0xe89a4a, 0.25 + 0.65 * hot))
        d.e(x - 0.13, Y - 0.18, 0.012, 0.03, vc(0xd9d3c8))
        if roast > 0 {
            let done = roast == 2 ? 1.0 : clamp(roastT / 5, 0, 1), hopY = roast == 2 ? abs(sin(roastT * 2.5)) * 0.02 : 0
            for (i, o) in [(-0.07, 0.2), (0.06, -0.25)].enumerated() { Self.potato(d, x + o.0, Y - 0.385 - hopY * Double(1 - i), 0.065, done, o.1) }
        }
        // 고양이 밥그릇
        let bx = w * 0.46, bh = bowlK < 0.3 ? sin(bowlK / 0.3 * .pi) * 0.02 : 0
        d.p([(bx - 0.065, Y - 0.05 - bh), (bx + 0.065, Y - 0.05 - bh), (bx + 0.045, Y - bh), (bx - 0.045, Y - bh)], .coral)
        if bowlFull { d.dome(bx, Y - 0.05 - bh, 0.055, 0.03, vc(0xb58a58)) } else { d.e(bx, Y - 0.05 - bh, 0.055, 0.012, vc(0xb8452f)) }
        // 조리대와 주전자, 코코아 잔
        let tx = w * 0.82, ty = Y - 0.3
        for s in [-1.0, 1.0] { d.r(tx + s * 0.13 - 0.02, ty, 0.04, 0.3, 0, vc(0xb58a58)) }
        d.r(tx - 0.17, ty - 0.03, 0.34, 0.05, 0.02, .beech)
        let shake = kettleK < 1.6 ? sin(kettleK * 40) * 0.006 : 0
        d.e(tx + shake, ty - 0.1, 0.09, 0.08, .plum); d.r(tx - 0.06 + shake, ty - 0.05, 0.12, 0.025, 0.01, vc(0x6a5aa8))
        d.p([(tx + 0.07 + shake, ty - 0.11), (tx + 0.15 + shake, ty - 0.17), (tx + 0.15 + shake, ty - 0.14), (tx + 0.08 + shake, ty - 0.07)], .plum)
        d.e(tx + shake, ty - 0.185, 0.02, 0.02, .walnut)
        d.arc(tx + shake, ty - 0.16, 0.06, .walnut, 0.018)
        d.r(tx - 0.16, ty - 0.085, 0.05, 0.055, 0.01, .cream); d.r(tx - 0.16, ty - 0.085, 0.05, 0.015, 0, vc(0x8a5c36))
        // 벽 선반의 코코아 통과 쿠키 병
        let sy = Y * 0.34
        d.r(w * 0.72, sy, 0.24, 0.022, 0.01, .beech)
        d.r(w * 0.72 + 0.03, sy - 0.09, 0.07, 0.09, 0.012, vc(0x8a5c36)); d.r(w * 0.72 + 0.03, sy - 0.055, 0.07, 0.025, 0, .cream)
        d.r(w * 0.72 + 0.13, sy - 0.08, 0.075, 0.08, 0.02, vc(0xffffff, 0.55)); d.r(w * 0.72 + 0.14, sy - 0.095, 0.055, 0.02, 0.008, .mustard)
        d.e(w * 0.72 + 0.167, sy - 0.03, 0.022, 0.018, vc(0xd9a05a))
    }

    private func paintBedroom(_ g: GraphicsContext, _ w: Double, _ h: Double, _ front: Bool) {
        let m = self.m, bedW = min(w * 0.29, m * 0.42), quilt: [Color] = [vc(0x6a5aa8), vc(0x3f6fa8)]
        let d = Pen(g: g, k: m)
        for i in 0..<2 {
            let x = w * rooms[bedroom].spots[i].fx
            if !front {
                let top = m * (i == 0 ? 0.46 : 0.4)
                g.fill(hbox(x - bedW / 2, h - top, bedW, top - m * 0.03, m * 0.06), with: .color(.walnut))
                for sgn in [-1.0, 1.0] { g.fill(hbox(x + sgn * (bedW / 2 - m * 0.035) - m * 0.02, h - m * 0.06, m * 0.04, m * 0.06, 2), with: .color(.walnut)) }
                g.fill(ellipsePath(x, h - m * 0.29, bedW * 0.4, m * 0.07), with: .color(vc(0xfbf6ea)))
            } else {
                g.fill(hbox(x - bedW / 2, h - m * 0.25, bedW, m * 0.22, m * 0.05), with: .color(quilt[i]))
                g.fill(hbox(x - bedW / 2, h - m * 0.25, bedW, m * 0.06, m * 0.03), with: .color(vc(0xfbf6ea)))
                // 이불 무늬: 별과 달
                if i == 0 { d.star(x / m, h / m - 0.11, 0.045, vc(0xfff3c4, 0.8)) }
                else { d.e(x / m, h / m - 0.11, 0.04, 0.04, vc(0xfff3c4, 0.8)); d.e(x / m + 0.018, h / m - 0.12, 0.032, 0.032, quilt[i]) }
            }
        }
        guard !front else { return }
        // 고양이 방석
        d.e(w * 0.9 / m, h / m - 0.035, 0.105, 0.04, .coral); d.e(w * 0.9 / m, h / m - 0.045, 0.08, 0.025, vc(0xf28a7a))
        // 커튼: 낮에는 닫고 잔다. 누르면 열리고 닫힌다
        let wx = w * 0.44, wy = h * 0.3, ww = m * 0.085, wh = m * 0.2
        var c = g
        c.clip(to: windowPath(w, h, 0.44))
        for s in [-1.0, 1.0] {
            let cw = ww * (0.28 + 0.78 * curtain)
            c.fill(hbox(s < 0 ? wx - ww : wx + ww - cw, wy - wh, cw, wh * 1.6), with: .color(vc(0x6a5aa8)))
            for k in 1..<3 { let fx = (s < 0 ? wx - ww : wx + ww - cw) + cw * Double(k) / 3; c.stroke(hseg(fx, wy - wh, fx, wy + wh), with: .color(vc(0x54468c)), lineWidth: 1) }
        }
        g.stroke(hseg(wx - ww - 5, wy - wh * 0.62, wx + ww + 5, wy - wh * 0.62), with: .color(.walnut), style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
        // 자명종
        let kx = w * 0.16 / m, ky = h * 0.4 / m, ring = clockK < 1 ? sin(clockK * 60) * 0.012 : 0
        d.r(kx - 0.1, ky, 0.2, 0.022, 0.01, .beech)
        for s in [-1.0, 1.0] { d.e(kx + ring + s * 0.045, ky - 0.135, 0.03, 0.025, .mustard); d.l([(kx + ring + s * 0.03, ky - 0.03), (kx + ring + s * 0.05, ky)], vc(0xb8452f), 0.014) }
        d.r(kx + ring * 2.4 - 0.006, ky - 0.17, 0.012, 0.04, 0.004, vc(0x5c6167))
        d.e(kx + ring, ky - 0.075, 0.068, 0.068, .coral); d.e(kx + ring, ky - 0.075, 0.05, 0.05, .cream)
        d.l([(kx + ring, ky - 0.075), (kx + ring, ky - 0.11)], .ink, 0.01); d.l([(kx + ring, ky - 0.075), (kx + ring + 0.025, ky - 0.065)], .ink, 0.01)
        // 별 등: 누르면 벽에 별이 돌고 자장가가 흐른다
        let px = w * 0.86 / m, py = h * 0.4 / m, on = projK < 9
        d.r(px - 0.1, py, 0.2, 0.022, 0.01, .beech)
        d.r(px - 0.055, py - 0.03, 0.11, 0.03, 0.008, .walnut); d.dome(px, py - 0.03, 0.065, 0.08, on ? .mustard : .plum)
        for (x, y) in [(-0.03, -0.06), (0.02, -0.085), (0.035, -0.05)] { d.e(px + x, py + y, 0.008, 0.008, on ? vc(0xfffbe6) : vc(0xfff3c4, 0.7)) }
        if on {
            let o = clamp(min(projK / 0.6, (9 - projK) / 1.5), 0, 1)
            d.e(px, py - 0.07, 0.14, 0.12, vc(0xffe08a, 0.25 * o))
            for i in 0..<9 {
                let a = Double(i) * 0.7 + projK * 0.28
                let sx = w / m * (0.5 + 0.44 * cos(a)), sy = h / m * (0.24 + 0.16 * sin(a * 2 + Double(i)))
                d.star(sx, sy, 0.026 + 0.008 * sin(T * 3 + Double(i)), vc(0xfff3c4, 0.85 * o), a)
            }
        }
    }

    private func paintRoof(_ d: Pen, _ w: Double, _ Y: Double, _ front: Bool) {
        guard !front else { return }
        let iron = vc(0x4a5a8c), stone = vc(0x9aa8d0)
        // 난간
        d.r(0, Y - 0.26, w, 0.03, 0.012, iron)
        let n = max(2, Int(w / 0.13))
        for i in 0...n { d.r((w - 0.024) * Double(i) / Double(n), Y - 0.26, 0.024, 0.26, 0.008, iron) }
        // 바닥
        d.r(-0.07, Y, w + 0.07 + wallT / m, slab / m, 0.02, stone); d.r(-0.07, Y, w + 0.07 + wallT / m, 0.022, 0, vc(0xc3cce6))
        // 두 기둥과 별 풍경 줄
        let lx = w * 0.07, rx = w * 0.9
        d.r(lx - 0.016, Y - 0.62, 0.032, 0.62, 0.01, .walnut); d.r(rx - 0.016, Y - 0.6, 0.032, 0.6, 0.01, .walnut)
        d.r(rx - 0.09, Y - 0.61, 0.18, 0.028, 0.012, .walnut)
        d.l([(lx, Y - 0.6), (w * 0.5, Y - 0.57), (rx, Y - 0.6)], vc(0x8a6238), 0.01)
        for i in 0..<4 {
            let x = w * (0.3 + 0.14 * Double(i)), y = Y - 0.575 - abs(Double(i) - 1.5) * 0.008
            let sw = sin(T * 1.2 + Double(i)) * 0.06 + (chimes[i] < 1.4 ? sin(chimes[i] * 14) * exp(-chimes[i] * 2.4) * 0.7 : 0)
            let cp = d.turned(x, y, sw), c: [Color] = [.mustard, .coral, .sky, .sage]
            cp.l([(0, 0), (0, 0.07)], vc(0x8a6238), 0.008); cp.star(0, 0.115, 0.05, c[i], 0)
            if chimes[i] < 0.5 { cp.e(0, 0.115, 0.08, 0.08, vc(0xfff3c4, 0.4 * (1 - chimes[i] / 0.5))) }
        }
        // 등불
        let hx = w * 0.14, hy = Y - 0.42, bump = lanternK < 0.3 ? sin(lanternK / 0.3 * .pi) * 0.012 : 0
        d.l([(lx, Y - 0.56), (hx, Y - 0.56), (hx, hy - 0.08)], .walnut, 0.014)
        d.r(hx - 0.04, hy - 0.085, 0.08, 0.02, 0.008, iron); d.r(hx - 0.04, hy + 0.06, 0.08, 0.02, 0.008, iron)
        d.r(hx - 0.035 - bump, hy - 0.065, 0.07 + bump * 2, 0.125, 0.02, lanternOn ? vc(0xffd24a) : vc(0xcfd8e6))
        if lanternOn { d.e(hx, hy, 0.02, 0.035, vc(0xfffbe6)) }
        d.l([(hx, hy - 0.065), (hx, hy + 0.06)], iron.opacity(0.5), 0.008)
    }

    // MARK: 손에 든 것, 하는 일, 날아가는 것

    private static func potato(_ d: Pen, _ x: Double, _ y: Double, _ s: Double, _ done: Double, _ rot: Double) {
        d.e(x, y, s, s * 0.5, vmix(0x9a5a7a, 0x7a3f2a, done), rot)
        if done > 0.9 { d.e(x + s * 0.2, y - s * 0.05, s * 0.4, s * 0.22, vc(0xf5c93a), rot) }   // 갈라진 노란 속
    }
    /// 작은 로켓(원점은 꼬리 끝). flame은 불꽃 크기 0…1, chute면 낙하산
    private static func rocketShape(_ d: Pen, flame: Double, chute: Bool, t: Double) {
        if chute {
            for s in [-1.0, 0.0, 1.0] { d.l([(s * 0.04, -0.3), (s * 0.15, -0.5)], vc(0x8a6238, 0.7), 0.007) }
            d.dome(0, -0.5, 0.17, 0.13, .coral); d.dome(0, -0.5, 0.06, 0.13, vc(0xfbf6ea))
        }
        if flame > 0 {
            let f = flame * (0.8 + 0.2 * sin(t * 40))
            d.p([(-0.035, 0), (0, 0.2 * f), (0.035, 0)], .mustard); d.p([(-0.018, 0), (0, 0.11 * f), (0.018, 0)], vc(0xfffbe6))
        }
        d.p([(-0.045, -0.1), (-0.105, 0), (-0.045, -0.02)], .coral); d.p([(0.045, -0.1), (0.105, 0), (0.045, -0.02)], .coral)
        d.r(-0.05, -0.26, 0.1, 0.26, 0.03, vc(0xfbf6ea)); d.r(-0.05, -0.07, 0.1, 0.03, 0, .sky)
        d.p([(-0.05, -0.24), (0, -0.36), (0.05, -0.24)], .coral); d.e(0, -0.25, 0.05, 0.02, .coral)
        d.e(0, -0.17, 0.028, 0.028, .sky); d.e(-0.008, -0.178, 0.01, 0.01, vc(0xffffff, 0.7))
    }

    override func busy(_ g: GraphicsContext, _ n: Int, _ h: Double, _ t: Double, _ hands: inout [(Double, Double)]) {
        let twid = h * 0.14, ty = -h * 0.56
        switch n {
        case 0:   // 망원경 들여다보기
            hands = [(-h * 0.3, -h * 0.66), (-h * 0.17, -h * 0.58)]
        case 1:   // 분필로 별 잇기
            let hx = -twid - h * 0.15 + cos(t * 3) * h * 0.06, hy = ty - h * 0.3 + sin(t * 4) * h * 0.05
            g.stroke(hseg(hx, hy, hx - h * 0.06, hy - h * 0.1), with: .color(vc(0xfbf6ea)), style: StrokeStyle(lineWidth: h * 0.04, lineCap: .round))
            hands[0] = (hx, hy)
        case 2:   // 단추 판 만지기
            hands[1] = (twid + h * 0.17, ty + h * 0.2 + abs(sin(t * 3)) * h * 0.05)
        case 3:   // 코코아 젓기
            let cx = twid + h * 0.2, cy = ty + h * 0.2, hx = cx + cos(t * 6) * h * 0.035, hy = cy - h * 0.1 + sin(t * 6) * h * 0.012
            g.stroke(hseg(hx, hy, cx + cos(t * 6) * h * 0.02, cy + h * 0.04), with: .color(vc(0xcfcac0)), style: StrokeStyle(lineWidth: h * 0.028, lineCap: .round))
            g.fill(hbox(cx - h * 0.075, cy, h * 0.15, h * 0.14, h * 0.035), with: .color(.cream))
            g.fill(hbox(cx - h * 0.075, cy, h * 0.15, h * 0.035, h * 0.015), with: .color(vc(0x8a5c36)))
            hands[1] = (hx, hy)
        case 4:   // 별을 가리킨다
            hands[0] = (-twid - h * 0.13, ty - h * 0.4 + sin(t * 2) * h * 0.02)
        case 5:   // 두 손 모아 소원
            hands = [(-h * 0.04, ty + h * 0.13), (h * 0.04, ty + h * 0.13)]
        case 6:   // 부채질
            let hx = -twid - h * 0.12, hy = ty + h * 0.22
            var f = g
            f.translateBy(x: hx, y: hy); f.rotate(by: .radians(-0.9 + sin(t * 9) * 0.5))
            f.fill(hpoly([(0, 0), (-h * 0.26, -h * 0.12), (-h * 0.28, h * 0.02), (-h * 0.24, h * 0.14)]), with: .color(.mustard))
            f.stroke(hseg(0, 0, -h * 0.26, h * 0.02), with: .color(vc(0xd9a441)), lineWidth: 1)
            hands[0] = (hx, hy)
        default:  // 붓으로 로켓 칠하기
            let hx = twid + h * 0.16, hy = ty + h * 0.12 + sin(t * 4) * h * 0.09
            g.stroke(hseg(hx, hy, hx + h * 0.2, hy - h * 0.08), with: .color(vc(0xb58a58)), style: StrokeStyle(lineWidth: h * 0.035, lineCap: .round))
            g.fill(ellipsePath(hx + h * 0.22, hy - h * 0.09, h * 0.045, h * 0.035), with: .color(.coral))
            hands[1] = (hx, hy)
        }
    }

    override func carry(_ g: GraphicsContext, _ prop: Int, _ h: Double) {
        // 김 나는 코코아 잔
        g.fill(hbox(-h * 0.09, -h * 0.12, h * 0.18, h * 0.16, h * 0.04), with: .color(.cream))
        g.fill(hbox(-h * 0.09, -h * 0.12, h * 0.18, h * 0.04, h * 0.02), with: .color(vc(0x8a5c36)))
        g.fill(ellipsePath(h * 0.02, -h * 0.125, h * 0.035, h * 0.022), with: .color(.white))
        for i in 0..<2 { let f = (T * 0.8 + Double(i) * 0.5).truncatingRemainder(dividingBy: 1); g.fill(ellipsePath(Double(i) * h * 0.08 - h * 0.04, -h * 0.15 - f * h * 0.2, h * 0.03 + f * h * 0.03, h * 0.03 + f * h * 0.03), with: .color(.white.opacity(0.6 * (1 - f)))) }
    }

    override func paintToss(_ g: GraphicsContext, _ kind: Int) {
        let d = Pen(g: g, k: m)
        switch kind {
        case 0:                                               // 코코아 잔
            d.r(-0.035, -0.035, 0.07, 0.07, 0.015, .cream); d.r(-0.035, -0.035, 0.07, 0.02, 0, vc(0x8a5c36))
            Pen(g: d.turned(0.035, 0, .pi / 2).g, k: m).arc(0, 0, 0.022, .cream, 0.012)
        case 1: Self.potato(d, 0, 0, 0.07, 1, 0.2)            // 군고구마
        case 2: d.star(0, 0, 0.06, .mustard, 0); d.e(0, 0, 0.02, 0.02, vc(0xfffbe6))   // 별 장난감
        default:                                              // 기름통
            d.r(-0.04, -0.02, 0.08, 0.06, 0.015, .sage); d.l([(0.02, -0.02), (0.07, -0.06)], vc(0x3f8f7c), 0.014); d.e(-0.02, -0.03, 0.015, 0.012, vc(0x3f8f7c))
        }
    }

    // MARK: 부엉이와 고양이(발밑이 원점, 오른쪽을 본다)

    private static func paintOwl(_ g: GraphicsContext, _ v: HView) {
        let c = v.c, brown = vc(0x9a6f42), dk = vc(0x6a4a2a), belly = vc(0xf0dcb4), d = Pen(g: g, k: c)
        let fly = v.moving || v.held
        if fly {   // 날갯짓
            let f = sin(v.t * 15)
            for s in [-1.0, 1.0] { d.p([(s * 0.35, -1.0), (s * 1.45, -1.0 - 0.75 * f), (s * 1.2, -0.7 - 0.3 * f), (s * 0.4, -0.5)], dk) }
        } else { for x in [-0.22, 0.22] { d.e(x, -0.03, 0.13, 0.06, .mustard) } }
        d.e(0, -0.72, 0.6, 0.72, brown)
        d.e(0, -0.52, 0.4, 0.48, belly)
        for (x, y) in [(-0.15, -0.5), (0.15, -0.5), (0, -0.3)] { d.l([(x - 0.07, y - 0.04), (x, y + 0.03), (x + 0.07, y - 0.04)], vc(0xc9a56a), 0.035) }
        if !fly { for s in [-1.0, 1.0] { d.e(s * 0.54, -0.62, 0.17, 0.44, dk, s * 0.18) } }
        var hg = g
        hg.translateBy(x: 0, y: -c * 1.12)
        if v.act == .tilt { hg.rotate(by: .radians(sin(v.actT * 3.4) * 0.5 * min(1, (2.6 - v.actT) / 0.4))) }
        let hd = Pen(g: hg, k: c)
        for s in [-1.0, 1.0] { hd.p([(s * 0.52, -0.1), (s * 0.5, -0.56), (s * 0.14, -0.3)], dk) }
        hd.e(0, 0, 0.56, 0.44, brown)
        for s in [-1.0, 1.0] {
            hd.e(s * 0.25, 0.02, 0.24, 0.24, belly)
            if v.asleep {
                var e = Path(); e.addArc(center: CGPoint(x: s * c * 0.25, y: c * 0.0), radius: c * 0.12, startAngle: .radians(0.2), endAngle: .radians(.pi - 0.2), clockwise: false)
                hg.stroke(e, with: .color(.ink), style: StrokeStyle(lineWidth: 1.4, lineCap: .round))
            } else {
                let k = v.act == .startle ? 1.35 : 1.0
                hd.e(s * 0.25, 0.02, 0.13 * k, 0.14 * k, .ink); hd.e(s * 0.25 - 0.04, -0.03, 0.04, 0.04, .white)
            }
        }
        let open = v.act == .munch ? abs(sin(v.actT * 9)) * 0.08 : 0
        hd.p([(-0.08, 0.14), (0.08, 0.14), (0, 0.3 + open)], .mustard)
    }

    private static func paintCat(_ g: GraphicsContext, _ v: HView) {
        let c = v.c, fur = vc(0xfbf3e2), patch = vc(0xf2a25a), d = Pen(g: g, k: c)
        func head(_ p: Pen, shut: Bool) {
            for s in [-1.0, 1.0] { p.p([(s * 0.36, -0.14), (s * 0.34, -0.56), (s * 0.06, -0.3)], s < 0 ? patch : fur); p.p([(s * 0.3, -0.22), (s * 0.3, -0.44), (s * 0.14, -0.3)], vc(0xf2a6b8)) }
            p.e(0, 0, 0.42, 0.36, fur)
            var cg = p.g; cg.clip(to: ellipsePath(0, 0, 0.42 * c, 0.36 * c))
            Pen(g: cg, k: c).e(-0.3, -0.24, 0.3, 0.26, patch)
            for s in [-1.0, 1.0] {
                if shut {
                    var e = Path(); e.addArc(center: CGPoint(x: s * c * 0.17, y: -c * 0.02), radius: c * 0.08, startAngle: .radians(0.2), endAngle: .radians(.pi - 0.2), clockwise: false)
                    p.g.stroke(e, with: .color(.ink), style: StrokeStyle(lineWidth: 1.3, lineCap: .round))
                } else { let k = v.act == .startle ? 1.5 : 1.0; p.e(s * 0.17, -0.03, 0.06 * k, 0.085 * k, .ink) }
                p.l([(s * 0.26, 0.1), (s * 0.56, 0.06)], vc(0x2f3b55, 0.4), 0.02); p.l([(s * 0.26, 0.14), (s * 0.54, 0.18)], vc(0x2f3b55, 0.4), 0.02)
            }
            p.p([(-0.045, 0.07), (0.045, 0.07), (0, 0.13)], vc(0xe9867a))
            if v.act == .munch { p.e(0, 0.2, 0.06, 0.03 + 0.04 * abs(sin(v.actT * 9)), .ink) }
        }
        let wag = sin(v.t * 2.4) * 0.25
        if v.asleep {   // 동그랗게 말고 잔다
            d.l([(-0.6, -0.14), (-0.2, -0.03), (0.35, -0.05)], patch, 0.13)
            d.e(0, -0.32, 0.78, 0.34, fur); d.e(-0.3, -0.42, 0.36, 0.2, patch)
            head(d.turned(0.52, -0.34, 0.25), shut: true)
            return
        }
        if v.moving || v.held {   // 사뿐사뿐 걷는다
            let s = sin(v.t * 12)
            d.l([(-0.7, -0.6), (-1.0, -0.9 - wag * 0.3), (-0.9, -1.3)], patch, 0.12)
            for (i, x) in [-0.45, -0.25, 0.3, 0.5].enumerated() { let k = i % 2 == 0 ? s : -s; d.l([(x, -0.4), (x + k * 0.18, 0)], fur, 0.14) }
            d.e(0, -0.58, 0.76, 0.34, fur); d.e(-0.25, -0.68, 0.36, 0.2, patch)
            head(d.turned(0.72, -0.92, 0), shut: false)
            return
        }
        // 앉아서 꼬리를 살랑거린다
        d.l([(-0.4, -0.12), (-0.85, -0.2), (-1.0 - wag * 0.2, -0.62 - wag * 0.2)], patch, 0.13)
        d.e(-0.05, -0.5, 0.5, 0.52, fur); d.e(-0.25, -0.6, 0.26, 0.3, patch)
        for x in [0.12, 0.36] { d.r(x - 0.07, -0.42, 0.14, 0.42, 0.07, fur) }
        let tilt = v.act == .tilt ? sin(v.actT * 3.4) * 0.35 * min(1, (2.6 - v.actT) / 0.4) : (v.act == .munch ? 0.45 : 0)
        let bob = v.act == .munch ? abs(sin(v.actT * 9)) * 0.05 : 0
        head(d.turned(0.24, -1.08 + (v.act == .munch ? 0.3 : 0) + bob, tilt), shut: false)
    }

    // MARK: 마을에 놓이는 그림(문 앞에서 손 흔드는 식구들. 100×100 칸, 땅은 y≈86)

    static func icon(_ g: GraphicsContext, _ t: Double) {
        let d = Pen(g: g, k: 1), skin = vc(0xf0d9b5), gray = vc(0xc9ccd6)
        // 천문학자 할머니
        let b = abs(sin(t * 2.2)) * 2
        d.e(15, 89, 11, 2.4, vc(0x2f3b55, 0.12))
        d.p([(5, 88), (9, 66 - b), (21, 66 - b), (25, 88)], vc(0x6a5aa8)); d.star(12, 80, 1.8, .mustard); d.star(19, 75, 1.5, .mustard)
        d.p([(9.5, 66 - b), (20.5, 66 - b), (15, 72 - b)], vc(0xfbf6ea))
        d.e(15, 51.5 - b, 3.6, 3.2, gray); d.e(15, 60 - b, 7.6, 7.6, skin); d.dome(15, 57.5 - b, 7.6, 5.2, gray)
        for s in [-1.0, 1.0] { d.e(15 + s * 2.9, 60.5 - b, 0.9, 1.2, .ink); g.stroke(ellipsePath(15 + s * 2.9, 60.5 - b, 2.1, 2.1), with: .color(vc(0x8a5c36)), lineWidth: 0.8) }
        d.e(27, 70 - b + sin(t * 9) * 1.6, 2.2, 2.2, skin)
        // 폴짝거리는 손주
        let h = abs(sin(t * 2.6 + 1)) * 6
        d.e(84, 89, 9, 2, vc(0x2f3b55, 0.12))
        for s in [-1.0, 1.0] { d.e(84 + s * 7, 69 - h, 2.2, 2.8, vc(0x8a4a2e)) }
        d.p([(76, 88 - h), (79, 73 - h), (89, 73 - h), (92, 88 - h)], .sky); d.star(82, 83 - h, 1.6, vc(0xfff3c4)); d.star(87, 79 - h, 1.4, vc(0xfff3c4))
        d.e(84, 68 - h, 6.2, 6.2, skin); d.dome(84, 66 - h, 6.3, 4.4, vc(0x8a4a2e))
        for s in [-1.0, 1.0] { d.e(84 + s * 2.3, 68.6 - h, 0.8, 1.05, .ink) }
        d.e(73, 74 - h + sin(t * 11) * 1.6, 1.9, 1.9, skin)
        // 문 위를 맴도는 부엉이
        let gx = 50 + sin(t * 0.9) * 15, gy = 26 + cos(t * 1.8) * 4, f = sin(t * 9) * 4
        for s in [-1.0, 1.0] { d.p([(gx + s * 2, gy - 2), (gx + s * 9, gy - 3 - f), (gx + s * 3, gy + 2)], vc(0x6a4a2a)) }
        d.e(gx, gy, 4.2, 5, vc(0x9a6f42)); d.e(gx, gy + 1.4, 2.8, 3, vc(0xf0dcb4))
        for s in [-1.0, 1.0] { d.e(gx + s * 1.7, gy - 2, 1.6, 1.6, vc(0xf0dcb4)); d.e(gx + s * 1.7, gy - 2, 0.8, 0.9, .ink); d.p([(gx + s * 3.4, gy - 3), (gx + s * 3.4, gy - 6.4), (gx + s * 1, gy - 4.4)], vc(0x6a4a2a)) }
        d.p([(gx - 0.7, gy - 1), (gx + 0.7, gy - 1), (gx, gy + 0.6)], .mustard)
    }
}
