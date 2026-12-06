import SwiftUI

// 인형의 집 — "장난감 방" 마을의 건물 놀이.
// 장난감 병정·발레리나 인형·곰 인형·양철 로봇·태엽 생쥐가 아침·낮·저녁·밤을 산다.
// 방: 0 지붕 위 발코니(바깥 자리), 1 다락 장난감 상자 방, 2 인형 침실, 3 소꿉 부엌, 4 블록 놀이방, 5 무도회 방
// 확인용: JOMUL_PLAY=dollhouse, JOMUL_HOUSE=0…3(때),
// JOMUL_HOUSE_STORY=ball|drum|tea|jack|horse|top|lullaby|alarm|cookie|blocks|wind|train|bubbles|balloon|mirror|piano|waltz|salute|hug|flower|windmouse|sentry

extension Play {
    static let dollhouse = Play(id: "dollhouse", name: "인형의 집", hint: "장난감 식구들이 사는 집을 들여다봐요.",
                                make: { DollhouseModel() }, icon: DollhouseModel.icon)
}

final class DollhouseModel: HouseModel {
    // 등장인물과 방 번호
    private let soldier = 0, dancer = 1, bear = 2, robot = 3, mouse = 4
    private let roof = 0, attic = 1, bedroom = 2, kitchen = 3, blocks = 4, ball = 5
    private let seats = [0.24, 0.48, 0.72]
    private let line = [0.38, 0.5, 0.62, 0.72]                                               // 행진할 때 늘어서는 자리
    private let beds: [(fx: Double, lift: Double)] = [(0.26, 0.25), (0.26, 0.62), (0.78, 0.25)]   // 이층 선반 침대 아래·위, 혼자 쓰는 침대
    private let balloonAt: [(Double, Double)] = [(-0.09, 0.62), (0.02, 0.76), (0.11, 0.6)]
    private let blockC: [Color] = [.sky, .coral, .mustard, .sage, .plum]
    private let waltz = [5, 7, 7, 4, 7, 7, 5, 8, 8, 7, 9, 9, 8, 7, 5, 4, 5, 7, 5, -1, -1]
    private let fife = [5, 5, 7, 5, 8, 7, 5, 4]

    // 물건들(숫자는 누른 뒤 지난 시간. 9는 가만히 있는 상태)
    private var drumK = 9.0, marchT = 0.0, marchN = 0, bubT = 0.0, bubAcc = 0.0, balloons = [9.0, 9.0, 9.0]
    private var patrol = [Double](repeating: 2, count: 5)
    private var jackUp = false, jackK = 9.0, horseK = 9.0, topV = 0.0, topA = 0.0
    private var clockK = 9.0, mobileK = 9.0
    private var potK = 9.0, potOut = false, jarK = 9.0, cups = [0, 0, 0], plates = [2, 1, 3], clink = [9.0, 9.0, 9.0], munchAcc = 0.0   // 접시: 0 빈 접시, 1 과자, 2 컵케이크, 3 딸기
    private var stack = 5, fallK = 9.0, stackAcc = 0.0, windK = 9.0, keyA = 0.0, trainK = 9.0, puff = 0.0
    private var crankA = 0.0, spinA = 0.0, spinT = 0.0, songT = 0.0, songN = 0, mirrorK = 9.0, pianoK = 9.0
    private var zoom = 0.0

    private var waltzing: Bool { telling("ball") && stage >= 1 && stage < 4 }
    private var twirling: Bool { spinT > 0 || waltzing }

    // MARK: 등장인물·방·하루

    override func build() {
        cast = [
            // 장난감 병정: 빨간 윗도리에 흰 어깨띠, 높은 검은 모자. 나무로 깎아 턱과 허리에 이음매가 있다
            .person(tall: 0.42, voice: 196, HLook(robe: 0xd9473c, skin: 0xe8c491, trim: DollhouseModel.soldierTrim, hat: DollhouseModel.soldierHat, face: DollhouseModel.soldierFace)),
            // 발레리나 인형: 분홍 튀튀와 올림머리. 오르골 인형이라 금빛 받침 위에 서 있다
            .person(tall: 0.36, voice: 587.33, HLook(robe: 0xfbd3de, skin: 0xfbe6d8, trim: DollhouseModel.dancerTrim,
                                                     back: { [unowned self] g, r in dancerTutu(g, r) }, top: { [unowned self] g, r in dancerHair(g, r) })),
            // 곰 인형: 기운 헝겊과 바늘땀, 빨간 리본
            .person(tall: 0.4, voice: 146.83, HLook(robe: 0xc48a52, skin: 0xc48a52, trim: DollhouseModel.bearTrim, back: DollhouseModel.bearEars,
                                                    beard: { g, r in g.fill(ellipsePath(0, r * 0.38, r * 0.46, r * 0.36), with: .color(vc(0xf0d2a4))) }, face: DollhouseModel.bearFace)),
            // 양철 로봇: 네모난 머리와 안테나, 옆구리의 태엽 열쇠
            HActor(tall: 0.38, voice: 110, say: { S.glass(880, 0.3); DispatchQueue.main.asyncAfter(deadline: .now() + 0.14) { S.glass(660, 0.3) } }, speed: 0.95,
                   look: HLook(robe: 0x8fb2c4, skin: 0xaecbd8, trim: { [unowned self] g, h in robotTrim(g, h) }, back: { [unowned self] g, r in robotKey(g, r) },
                               top: DollhouseModel.robotHead, hat: { [unowned self] g, r in robotAntenna(g, r) }, face: DollhouseModel.robotFace)),
            // 태엽 생쥐: 바퀴로 굴러다니고 등에 열쇠가 꽂혀 있다
            .animal(size: 0.12, speed: 1.5, roams: true,
                    say: { S.boing(1320, 0.22); DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) { S.boing(1568, 0.2) } }, paint: DollhouseModel.paintMouse),
        ]
        rooms = [
            // 0 지붕 위 발코니: 벽 없이 하늘이 보인다. 올려놓은 인형은 보초처럼 왔다 갔다 한다
            HRoom(wall: nil, shade: nil, walk: 0.08...0.92, spots: [HSpot(0.2, .busy(0))]),
            // 1 다락 장난감 상자 방: 깜짝 상자, 흔들 목마, 팽이, 생쥐의 성냥갑 침대
            HRoom(wall: 0xead9b8, window: 0.5, lamp: 0.28, lampTint: .mustard, spots: [HSpot(0.66, .busy(1), lift: 0.2), HSpot(0.4, .nap, lift: 0.03, only: [mouse])]),
            // 2 인형 침실
            HRoom(wall: 0xd8d6f0, window: 0.56, lamp: 0.72, lampTint: .plum, spots: beds.map { HSpot($0.fx, .sleep, lift: $0.lift) }),
            // 3 소꿉 부엌
            HRoom(wall: 0xfbe7c6, window: 0.5, lamp: 0.3, spots: seats.map { HSpot($0, .eat) }),
            // 4 블록 놀이방: 블록 탑, 기차 선반, 로봇의 태엽 자리
            HRoom(wall: 0xcfe8dc, lamp: 0.82, lampTint: .sage, spots: [HSpot(0.5, .busy(2)), HSpot(0.82, .nap, lift: 0.04, only: [robot])]),
            // 5 무도회 방: 오르골 무대, 거울과 연습 봉, 장난감 피아노
            HRoom(wall: 0xf3d6e4, window: 0.9, lamp: 0.62, lampTint: .mustard, spots: [HSpot(0.36, .busy(3), lift: 0.09), HSpot(0.2, .busy(4)), HSpot(0.72, .busy(5))]),
        ]
        layTall = HLayout(grid: [[0, 0], [1, 2], [3, 4], [5, 5]], shaft: 1, top: 0.22, bottom: 0.945)
        layWide = HLayout(grid: [[0, 1, 2], [3, 4, 5]], shaft: 1, side: 0.1, top: 0.32, bottom: 0.93)
        plan = [
            // 아침: 병정은 발코니에서 보초, 발레리나는 연습 봉, 곰은 아침밥, 로봇은 블록 쌓기, 생쥐는 부엌을 돌아다닌다
            [.at(roof, 0.34), .spot(ball, 1), .spot(kitchen, 1), .spot(blocks, 0), .at(kitchen, 0.6)],
            // 낮: 병정은 목마를 타고, 곰이 피아노를 치면 발레리나가 무대에서 춤춘다. 로봇은 발코니 산책
            [.spot(attic, 0), .spot(ball, 0), .spot(ball, 2), .at(roof, 0.66), .at(blocks, 0.3)],
            // 저녁: 병정과 발레리나는 차를 마시고, 곰은 블록을 쌓고, 로봇은 제자리에서 쉰다
            [.spot(kitchen, 2), .spot(kitchen, 0), .spot(blocks, 0), .at(blocks, 0.82), .at(attic, 0.5)],
            // 밤: 모두 선반 침대로. 로봇은 태엽 자리에 서서, 생쥐는 성냥갑에서 잔다
            [.spot(bedroom, 2), .spot(bedroom, 1), .spot(bedroom, 0), .spot(blocks, 1), .spot(attic, 1)],
        ]
        pairs = [
            HPair(soldier, dancer, snug: 0.34) { [unowned self] a, b in                       // 병정과 발레리나: 왈츠
                dance(a, b, [5, 7, 7, 8, 9, 8, 7]); spinT = 3
                let p = above(b); hearts(p.x, p.y, 2)
            },
            HPair(robot, mouse) { [unowned self] a, b in windMouse(a, b) },                    // 로봇과 생쥐: 열쇠를 감아 주면 쌩쌩 달린다
            HPair(robot, dancer) { [unowned self] a, b in                                       // 로봇과 발레리나: 꽃을 건넨다
                give(a, b, 1) { [unowned self] in hop(b); play(b, .dance); spinT = 3; let p = above(b); stars(p.x, p.y, 5); S.glass(PENTA[8], 0.5) }
            },
            HPair(soldier, robot, snug: 0.4) { [unowned self] a, b in salute(a, b) },          // 병정과 로봇: 발맞춰 경례
            HPair(mouse, nil) { [unowned self] a, b in pet(a, b) },                             // 생쥐와 누구든: 쓰다듬는다
            HPair(bear, nil) { [unowned self] a, b in hug(a, b) },                              // 곰과 누구든: 꼭 안아 준다
        ]
    }

    override func phaseChanged() {
        jackUp = false; bubT = 0; spinT = 0; zoom = 0
        if phase == 0 { plates = [2, 1, 3] }
        cups = phase == 2 ? [1, 0, 1] : [0, 0, 0]   // 저녁에는 찻잔에 김이 오른다
    }
    override var busyNow: Bool { (stack < 5 && builder != nil) || bubT > 0 || trainK < 4 }

    /// 블록 탑 옆에 와서 쌓고 있는 인형
    private var builder: Int? { dolls.indices.first { cast[$0].isPerson && here($0, blocks) && dolls[$0].goal.spot == 0 } }
    /// 방 안 자리 fx에서 옆으로 d(m의 배수)만큼 비킨 곳의 fx
    private func off(_ room: Int, _ fx: Double, _ d: Double) -> Double { let w = Double(rect(room).width); return w > 0 ? fx + d * m / w : fx }
    /// 벽 기준 자리(화면 좌표)
    private func onWall(_ room: Int, _ fx: Double, _ fy: Double) -> (x: Double, y: Double) {
        let r = rect(room)
        return (Double(r.minX) + fx * Double(r.width), Double(r.minY) + fy * Double(r.height))
    }

    // MARK: 이야기 — 온 식구

    /// 오르골: 손잡이를 돌리면 발레리나가 무대에 올라 빙글빙글 춤추고, 곰은 피아노를 치고, 모두 무도회 방에 모여 춤춘다
    private func startBall() {
        crankA += 2; S.tick(3); S.click(true); Haptic.buzz(7)
        let p = at(ball, 0.36, up: 0.3)
        tune(p.x, p.y)
        guard !telling("ball") else { return }
        songN = 0; songT = 0.2
        begin(HTale(id: "ball", room: ball,
                    places: [dancer: .spot(ball, 0), soldier: .at(ball, 0.14), bear: .spot(ball, 2), robot: .at(ball, 0.56), mouse: .at(ball, 0.47)],
                    pace: 1.25, lead: dancer, sleepy: true, beats: [
            HBeat(.there(dancer, 9)) { [unowned self] in     // 무대에 올랐다: 음악이 흐르기 시작한다
                guard here(dancer, ball) else { return }
                play(dancer, .dance); hop(dancer)
                let q = above(dancer); stars(q.x, q.y, 5)
            },
            HBeat(.gathered(9)) { [unowned self] in          // 다 모였다: 저마다 춤춘다
                for i in present(ball) where i != dancer { play(i, .dance); hop(i, delay: Double(i) * 0.07) }
            },
            HBeat(.after(3.3)) { [unowned self] in           // 한 바퀴 더
                for i in present(ball) { play(i, .dance) }
                mirrorK = 0
                let q = above(dancer); hearts(q.x, q.y, 3)
            },
            HBeat(.after(3.3)) { [unowned self] in           // 인사
                for i in present(ball) { hop(i, delay: Double(i) * 0.08); play(i, .cheer) }
                let q = at(ball, 0.36, up: 0.7)
                stars(q.x, q.y, 7); notes([PENTA[5], PENTA[7], PENTA[9]], gap: 0.09) { S.glass($0, 0.5) }
                Haptic.buzz(6)
            },
            HBeat(.after(2.2)) {},
        ]))
    }

    /// 병정의 북: 병정이 북 앞에 서서 치면 모두 발코니에 줄 맞춰 서서 행진한다
    private func beatDrum() {
        drumK = 0; S.drum(98, 0.8); Haptic.buzz(8)
        guard !telling("parade") else { return }
        marchT = 0; marchN = 0
        begin(HTale(id: "parade", room: roof,
                    places: [soldier: .spot(roof, 0), dancer: .at(roof, line[0]), bear: .at(roof, line[1]), robot: .at(roof, line[2]), mouse: .at(roof, line[3])],
                    pace: 1.3, lead: soldier, sleepy: true, beats: [
            HBeat(.there(soldier, 9)) { [unowned self] in    // 북 앞에 섰다: 두구두구
                guard here(soldier, roof) else { return }
                hop(soldier)
                notes([98, 98, 98, 98, 130.81], gap: 0.11) { [unowned self] in S.drum($0, 0.6); drumK = 0 }
            },
            HBeat(.gathered(10)) { [unowned self] in march(0.2) },     // 줄을 맞췄다: 앞으로 가
            HBeat(.after(3.4)) { [unowned self] in march(0) },         // 뒤로 돌아
            HBeat(.after(3.4)) { [unowned self] in                     // 제자리에 서: 경례
                S.cymbal(0.5); Haptic.buzz(7)
                for i in present(roof) { hop(i, delay: Double(i) * 0.06); play(i, .cheer) }
                let q = at(roof, 0.5, up: 0.8); stars(q.x, q.y, 7)
            },
            HBeat(.after(2.2)) {},
        ]))
    }
    private func march(_ dx: Double) {
        for (k, i) in [dancer, bear, robot, mouse].enumerated() {
            move(i, .at(roof, line[k] + dx))
            if here(i, roof) || dolls[i].goal.room == roof { dolls[i].pace = cast[i].isPerson ? 0.42 : 0.3 }
        }
    }

    /// 찻주전자: 곰이 주전자를 들고 와 차를 따르고, 로봇이 과자를 돌리고, 모두 식탁에 모여 다과회를 한다
    private func teaTime() {
        potK = 0; Haptic.buzz(7)
        notes([1568, 1760, 1975.5], gap: 0.12) { S.glass($0, 0.35) }
        guard !telling("tea") else { return }
        cups = [0, 0, 0]; plates = [0, 0, 0]; potOut = false
        begin(HTale(id: "tea", room: kitchen,
                    places: [bear: .at(kitchen, 0.07), dancer: .spot(kitchen, 0), soldier: .spot(kitchen, 2), robot: .at(kitchen, 0.9), mouse: .at(kitchen, 0.36)],
                    lead: bear, sleepy: true, beats: [
            HBeat(.there(bear, 5)) { [unowned self] in       // 선반 앞에 닿아 주전자를 내린다
                guard here(bear, kitchen) else { return }
                potK = 0; play(bear, .ring); hop(bear); S.glass(PENTA[6], 0.4)
            },
            HBeat(.after(1.0)) { [unowned self] in           // 주전자를 들고 식탁으로
                move(bear, .spot(kitchen, 1))
                if free(bear) { dolls[bear].prop = 1; potOut = true }
            },
            HBeat(.there(bear, 9)) { [unowned self] in pour(0) },
            HBeat(.after(0.35)) { [unowned self] in pour(1) },
            HBeat(.after(0.35)) { [unowned self] in pour(2); dolls[bear].prop = 0 },
            HBeat(.after(0.5)) { [unowned self] in           // 로봇이 과자를 접시마다 던져 놓는다
                guard here(robot, kitchen) else { plates = [1, 1, 1]; return }
                play(robot, .cheer); say(robot)
                for k in 0..<3 {
                    toss(0, from: (dolls[robot].x, dolls[robot].y - height(robot) * 0.8), to: at(kitchen, seats[k], up: 0.36), dur: 0.5 + Double(2 - k) * 0.18) { [unowned self] in
                        plates[k] = 1; clink[k] = 0; S.glass(PENTA[5 + k], 0.45)
                    }
                }
            },
            HBeat(.after(1.4)) { [unowned self] in           // 잘 먹겠습니다
                for i in dolls.indices { dolls[i].still = false }
                notes([PENTA[5], PENTA[7], PENTA[8]], gap: 0.1) { S.glass($0, 0.4) }
            },
            HBeat(.after(2.5)) { [unowned self] in           // 부스러기를 기다리던 생쥐에게도 하나
                guard here(mouse, kitchen) else { return }
                toss(0, from: at(kitchen, seats[1], up: 0.36), toDoll: mouse, dur: 0.5) { [unowned self] in fed(mouse); say(mouse) }
            },
            HBeat(.after(5.5)) { [unowned self] in           // 다 먹었다
                plates = [0, 0, 0]; cups = [0, 0, 0]
                for k in 0..<3 { clink[k] = 0 }
                for i in present(kitchen) { hop(i, delay: Double(i) * 0.05) }
                S.boing(523.25, 0.4); S.glass(PENTA[9], 0.4)
            },
        ]))
        for i in [soldier, dancer, bear] { dolls[i].still = true }   // 차를 다 따를 때까지 기다린다
    }
    private func pour(_ k: Int) {
        cups[k] = 1; clink[k] = 0
        S.drop(520 + Double(k) * 90, 0.45); Haptic.buzz(4)
        let p = at(kitchen, seats[k], up: 0.42)
        emit(.steam, p.x + m * 0.08, p.y, vy: -28, life: 1.1, size: m * 0.025)
    }
    private func fed(_ i: Int) {
        hop(i); play(i, .munch); Haptic.buzz(4)
        let p = above(i)
        hearts(p.x, p.y, 1)
    }

    // MARK: 이야기 — 방마다

    /// 비눗방울 기계: 방울이 날리면 생쥐가 쫓아와 폴짝폴짝 터뜨린다
    private func blowBubbles() {
        bubT = 5.5; S.pop(); Haptic.buzz(5)
        notes([PENTA[7], PENTA[9]], gap: 0.1) { S.glass($0, 0.4) }
        for i in present(roof) where i != mouse { play(i, .look) }
        if here(mouse, roof) { stay(mouse, 6); hop(mouse); return }
        send(mouse, .at(roof, 0.8), stay: 6, pace: 1.5, wait: 0.3, then: { [unowned self] in hop(mouse); play(mouse, .tilt); say(mouse) })
    }
    /// 풍선: 펑 터지면 발코니 식구가 깜짝 놀라고, 새 풍선이 다시 부푼다
    private func popBalloon(_ i: Int) {
        guard balloons[i] > 1.6 else { return }
        balloons[i] = 0; S.pop(); S.knock(.cork, 0.5); Haptic.buzz(9)
        let p = at(roof, off(roof, 0.8, balloonAt[i].0), up: balloonAt[i].1)
        stars(p.x, p.y, 5)
        for j in present(roof) { hop(j, delay: 0.05); play(j, .startle) }
    }

    /// 깜짝 상자: 인형이 튀어나오면 다락 식구는 깜짝 놀라고, 생쥐는 옆방 침대 밑으로 달아난다. 한 번 더 누르면 닫힌다
    private func tapJack() {
        jackUp.toggle(); jackK = 0; Haptic.buzz(9)
        guard jackUp else { S.click(false); S.knock(.wood, 0.3); return }
        S.boing(330, 0.7); S.pop()
        notes([PENTA[5], PENTA[9]], gap: 0.09) { S.glass($0, 0.4) }
        let p = at(attic, 0.16, up: 0.55)
        stars(p.x, p.y, 5)
        for i in present(attic) where i != mouse {
            if isAsleep(i) { dolls[i].awake = 4 }
            hop(i); play(i, .startle)
        }
        guard dolls[mouse].goal.room == attic, dolls[mouse].held == nil else { return }
        if send(mouse, .at(bedroom, 0.56), stay: 6, pace: 2.4, then: { [unowned self] in play(mouse, .tilt); say(mouse) }) {
            play(mouse, .startle); hop(mouse); say(mouse)
        }
    }
    /// 흔들 목마: 삐걱삐걱 흔들리면 병정이 달려와 올라탄다
    private func rockHorse() {
        horseK = 0; Haptic.buzz(6)
        notes([PENTA[1], PENTA[3], PENTA[1], PENTA[3]], gap: 0.17) { S.wood($0, 0.45) }
        if let r = dolls.indices.first(where: { dolls[$0].goal.room == attic && dolls[$0].goal.spot == 0 && dolls[$0].held == nil }) {   // 벌써 누가 타고 있다
            stay(r, 7)
            if dolls[r].settled { hop(r); play(r, .cheer) }
            return
        }
        send(soldier, .spot(attic, 0), stay: 8, pace: 1.5, then: { [unowned self] in
            hop(soldier); play(soldier, .cheer); say(soldier); horseK = 0
            notes([PENTA[1], PENTA[3], PENTA[1], PENTA[3], PENTA[1], PENTA[3]], gap: 0.17) { S.wood($0, 0.45) }
        })
    }
    /// 팽이: 윙 하고 돌면 생쥐가 구경하러 온다
    private func spinTop() {
        topV = 26; S.tick(4); S.wood(PENTA[8], 0.4); Haptic.buzz(5)
        if here(mouse, attic), dolls[mouse].errand > 0 { stay(mouse, 4.5); hop(mouse); return }
        send(mouse, .at(attic, 0.84), stay: 4.5, pace: 1.4, wait: 0.3, then: { [unowned self] in dolls[mouse].face = 1; play(mouse, .tilt); hop(mouse); say(mouse) })
    }

    /// 달님 모빌: 자장가가 흐르면 침실에 있던 식구는 하품하고, 곰은 제 침대로 가서 눕는다
    private func lullaby() {
        mobileK = 0; Haptic.buzz(5)
        notes([7, 5, 4, 5, 7, 9, 7, 4].map { PENTA[$0] }, gap: 0.42) { S.glass($0, 0.4) }
        let p = onWall(bedroom, 0.9, 0.3)
        tune(p.x, p.y, 2)
        for i in present(bedroom) where cast[i].isPerson && dolls[i].goal.pose != .sleep { play(i, .yawn); dolls[i].drowsy = 3 }
        guard !(dolls[bear].goal.room == bedroom && dolls[bear].goal.pose == .sleep) else { return }
        guard let bed = ([0, 2, 1] as [Int]).first(where: { s in !dolls.contains { $0.kind != bear && $0.goal.room == bedroom && $0.goal.spot == s } }) else { return }
        if send(bear, .spot(bedroom, bed), stay: 12, wait: 1.2) { play(bear, .yawn); dolls[bear].drowsy = 6 }
    }
    /// 자명종: 따르릉 울리면 자던 식구가 모두 깨어 기지개를 켜고, 병정은 벌떡 일어나 경례한다
    private func ringClock() {
        clockK = 0; Haptic.buzz(9)
        notes([Double](repeating: 1760, count: 6), gap: 0.09) { S.bell($0, 0.32) }
        let up = isAsleep(soldier) && dolls[soldier].goal.room == bedroom
        for i in dolls.indices where dolls[i].held == nil {
            if isAsleep(i) { dolls[i].awake = 6; dolls[i].zz = 0; hop(i, delay: Double(i) * 0.08); play(i, cast[i].isPerson ? .stretch : .startle) }
            else if here(i, bedroom) { hop(i); play(i, .startle) }
        }
        if up { send(soldier, .at(bedroom, 0.42), stay: 3.5, pace: 1.5, wait: 0.9, then: { [unowned self] in hop(soldier); play(soldier, .cheer); say(soldier) }) }
    }

    /// 과자 단지: 뚜껑이 열리고 과자가 부엌에 있는 식구에게 날아간다. 아무도 없으면 곰이 받으러 온다. 생쥐는 부스러기를 노린다
    private func tapJar() {
        jarK = 0; S.pop(); S.glass(PENTA[6], 0.4); Haptic.buzz(6)
        let from = jarPoint
        if !here(mouse, kitchen) { send(mouse, .at(kitchen, 0.62), stay: 5, pace: 1.6, wait: 0.5, then: { [unowned self] in hop(mouse); say(mouse) }) }
        if let e = [bear, dancer, soldier, robot].first(where: { here($0, kitchen) && !isAsleep($0) }) {
            toss(0, from: from, toDoll: e) { [unowned self] in fed(e) }
            stay(e, 4.5)
        } else {
            send(bear, .at(kitchen, 0.9), stay: 5, pace: 1.4, then: { [unowned self] in
                jarK = 0; S.pop()
                toss(0, from: jarPoint, toDoll: bear, dur: 0.5) { [unowned self] in fed(bear) }
            })
        }
    }
    private var jarPoint: (x: Double, y: Double) { let p = onWall(kitchen, 0.86, 0.42); return (p.x, p.y - m * 0.16) }

    /// 블록 탑: 와르르 무너지면 곰이 와서 하나씩 다시 쌓는다(누구든 탑 옆에 놓으면 쌓는다)
    private func tapTower() {
        Haptic.buzz(8)
        if stack == 5 {
            stack = 0; fallK = 0; stackAcc = -0.6
            notes([PENTA[6], PENTA[4], PENTA[2], PENTA[1], PENTA[0]], gap: 0.07) { S.wood($0, 0.6) }
            S.knock(.wood, 0.6)
            for i in present(blocks) {
                if isAsleep(i) { dolls[i].awake = 4 }
                hop(i, delay: 0.1); play(i, .startle)
            }
        } else { S.wood(PENTA[stack], 0.5) }
        if let b = dolls.indices.first(where: { cast[$0].isPerson && dolls[$0].goal.room == blocks && dolls[$0].goal.spot == 0 && dolls[$0].held == nil }) { stay(b, 8); return }
        send(bear, .spot(blocks, 0), stay: 8, pace: 1.4, wait: 0.6, then: { [unowned self] in hop(bear); say(bear) })
    }
    /// 태엽 열쇠: 드르륵 감으면 로봇이 부엌에서 과자를 꺼내 식구에게 가져다준다
    private func windUp() {
        windK = 0; S.click(true); Haptic.buzz(7)
        notes([0, 1, 2, 3, 4], gap: 0.11) { _ in S.tick(2) }
        guard !(dolls[robot].errand > 0 && dolls[robot].prop == 2) else { return }
        let ok = send(robot, .at(kitchen, 0.9), stay: 1.3, pace: 1.3, wait: 0.9, then: { [unowned self] in
            jarK = 0; S.pop(); hop(robot); dolls[robot].prop = 2
        }, done: { [unowned self] in deliver() })
        if ok { play(robot, .startle); hop(robot); say(robot) }
    }
    private func deliver() {
        guard let who = [bear, dancer, soldier].first(where: { !isAsleep($0) && dolls[$0].held == nil && !dolls[$0].falling }) else { return }
        let g = dolls[who].goal, to = clamp(off(g.room, g.fx, g.fx > 0.5 ? -0.3 : 0.3), 0.06, 0.94)
        let ok = send(robot, .at(g.room, to), stay: 3.5, pace: 1.3, then: { [unowned self] in
            dolls[robot].prop = 0; hop(robot); say(robot)
            toss(0, from: (dolls[robot].x, dolls[robot].y - height(robot) * 0.8), toDoll: who, dur: 0.5) { [unowned self] in
                fed(who)
                let p = above(who); hearts(p.x, p.y, 2)
            }
        })
        if ok { dolls[robot].prop = 2 }
    }
    /// 장난감 기차: 칙칙폭폭 선반 위를 다녀온다
    private func runTrain() {
        guard trainK > 4 else { return }
        trainK = 0; Haptic.buzz(6)
        notes([440, 440], gap: 0.26) { S.boing($0, 0.5) }
        for i in present(blocks) where !isAsleep(i) { play(i, .look); hop(i, delay: 0.2) }
    }

    /// 거울: 반짝하면 발레리나가 와서 자세를 잡는다
    private func tapMirror() {
        mirrorK = 0; Haptic.buzz(5)
        notes([PENTA[8], PENTA[9]], gap: 0.1) { S.glass($0, 0.45) }
        if dolls[dancer].goal.room == ball, dolls[dancer].held == nil {
            stay(dancer, 6)
            if dolls[dancer].settled { hop(dancer); play(dancer, .dance); spinT = 3 }
            return
        }
        send(dancer, .spot(ball, 1), stay: 6, pace: 1.5, then: { [unowned self] in
            hop(dancer); play(dancer, .dance); spinT = 3
            let p = above(dancer); stars(p.x, p.y, 4)
        })
    }
    /// 장난감 피아노: 곰이 와서 치고, 방에 있던 식구는 춤춘다
    private func tapPiano() {
        pianoK = 0; Haptic.buzz(5)
        notes([5, 7, 8, 7, 5].map { PENTA[$0] }, gap: 0.2) { S.pluck($0, 0.45) }
        let p = at(ball, off(ball, 0.72, 0.27), up: 0.5)
        tune(p.x, p.y)
        for i in present(ball) { play(i, .dance) }
        if here(dancer, ball) { spinT = 3 }
        if dolls[bear].goal.room == ball, dolls[bear].goal.spot == 2 { stay(bear, 7); return }
        send(bear, .spot(ball, 2), stay: 7, pace: 1.4, then: { [unowned self] in
            pianoK = 0; hop(bear)
            notes([5, 7, 8, 9, 8, 7, 5].map { PENTA[$0] }, gap: 0.2) { S.pluck($0, 0.45) }
            for i in present(ball) where i != bear { play(i, .dance) }
            if here(dancer, ball) { spinT = 3 }
        })
    }

    /// 로봇이 생쥐의 열쇠를 감아 준다: 생쥐가 한동안 쌩쌩 달린다
    private func windMouse(_ a: Int, _ b: Int) {
        play(a, .ring); hop(a); zoom = 5
        notes([0, 1, 2, 3], gap: 0.1) { _ in S.tick(2) }
        dolls[b].awake = 6; hop(b, delay: 0.4); say(b)
        let p = above(b); stars(p.x, p.y, 4)
    }
    /// 병정과 로봇: 마주 보고 경례
    private func salute(_ a: Int, _ b: Int) {
        play(a, .cheer); play(b, .cheer); hop(a); hop(b, delay: 0.15)
        notes([98, 98, 130.81], gap: 0.18) { S.drum($0, 0.55) }
        let p = above(a); stars(p.x, p.y, 4)
    }

    // MARK: 누르기

    override func tap(_ room: Int, _ p: HTap) {
        switch room {
        case roof:
            if let i = balloonAt.indices.first(where: { p.hit(off(roof, 0.8, balloonAt[$0].0), up: balloonAt[$0].1, r: 0.1) }) { popBalloon(i) }
            else if p.hit(off(roof, 0.2, -0.26), up: 0.14, r: 0.2) { beatDrum() }
            else if p.hit(0.92, up: 0.16, r: 0.18) { blowBubbles() }
            else if p.hit(0.5, up: 0.3, r: 0.18) { S.glass(PENTA[Int.random(in: 5...9)], 0.4); Haptic.buzz(4); let q = at(roof, 0.5, up: 0.3); hearts(q.x, q.y, 1) }   // 하트 창
        case attic:
            if p.band(0.02, 0.3, up: 0, jackUp ? 0.8 : 0.3) { tapJack() }
            else if p.wall(0.88, 0.38, r: 0.17) { spinTop() }
            else if p.hit(0.66, up: 0.22, r: 0.22) { rockHorse() }
        case bedroom:
            if p.wall(0.9, 0.28, r: 0.17) { lullaby() }
            else if p.hit(0.53, up: 0.28, r: 0.15) { ringClock() }
            else if p.up < m * 0.3 || (abs(p.lx - p.w * beds[1].fx) < m * 0.22 && p.up > m * 0.46 && p.up < m * 0.66) { S.squish(0.4); Haptic.buzz(3) }   // 폭신한 이불
        case kitchen:
            if p.wall(0.14, 0.36, r: 0.17) { teaTime() }
            else if p.wall(0.86, 0.36, r: 0.17) { tapJar() }
            else if p.up > m * 0.2, p.up < m * 0.46, let i = seats.indices.min(by: { abs(seats[$0] * p.w - p.lx) < abs(seats[$1] * p.w - p.lx) }), abs(seats[i] * p.w - p.lx) < m * 0.15 {
                plates[i] = (plates[i] + 1) % 4; clink[i] = 0
                S.glass(PENTA[5 + i], 0.5); Haptic.buzz(4)
                for j in present(kitchen) where plates[i] != 0 && dolls[j].goal.spot == i { hop(j); S.crunch(0.2) }   // 그 자리 식구가 새 간식을 반긴다
            }
        case blocks:
            if p.hit(0.82, up: 0.56, r: 0.15) { windUp() }
            else if p.lx < p.w * 0.66, p.ly > p.h * 0.36 - m * 0.2, p.ly < p.h * 0.36 + m * 0.06 { runTrain() }
            else if p.hit(off(blocks, 0.5, -0.3), up: 0.25, r: 0.27) { tapTower() }
        default:
            if p.hit(off(ball, 0.36, 0.3), up: 0.06, r: 0.15) || (abs(p.lx - p.w * 0.36) < m * 0.27 && p.up < m * 0.16) { startBall() }
            else if abs(p.lx - max(m * 0.16, p.w * 0.2 - m * 0.26)) < max(m * 0.17, 26), p.up > m * 0.08, p.up < m * 0.7 { tapMirror() }
            else if p.hit(off(ball, 0.72, 0.27), up: 0.22, r: 0.22) { tapPiano() }
        }
    }

    /// (확인용) JOMUL_HOUSE_STORY=<이름>: 시작 2초 뒤 손 없이 벌어진다
    override func demo(_ name: String) -> [(Double, () -> Void)] {
        func go(_ f: @escaping (DollhouseModel) -> Void) -> () -> Void { { [unowned self] in f(self) } }
        switch name {
        case "ball": return [(2, go { $0.startBall() })]
        case "drum": return [(2, go { $0.beatDrum() })]
        case "tea": return [(2, go { $0.teaTime() })]
        case "jack": return [(1.5, go { $0.place($0.mouse, $0.attic, 0.42) }), (3.5, go { $0.tapJack() })]
        case "horse": return [(2, go { $0.rockHorse() })]
        case "top": return [(2, go { $0.spinTop() })]
        case "lullaby": return [(2, go { $0.lullaby() })]
        case "alarm": return [(2, go { $0.ringClock() })]
        case "cookie": return [(2, go { $0.tapJar() })]
        case "blocks": return [(2, go { $0.tapTower() })]
        case "wind": return [(2, go { $0.windUp() })]
        case "train": return [(2, go { $0.runTrain() })]
        case "bubbles": return [(2, go { $0.blowBubbles() })]
        case "balloon": return [(2, go { $0.popBalloon(1) })]
        case "mirror": return [(2, go { $0.tapMirror() })]
        case "piano": return [(2, go { $0.tapPiano() })]
        case "waltz": return [(2, go { $0.beside($0.soldier, $0.dancer) })]
        case "salute": return [(2, go { $0.beside($0.soldier, $0.robot) })]
        case "hug": return [(2, go { $0.beside($0.dancer, $0.bear) })]
        case "flower": return [(2, go { $0.beside($0.robot, $0.dancer) })]
        case "windmouse": return [(2, go { $0.place($0.mouse, $0.blocks, 0.7) })]
        case "sentry": return [(2, go { $0.place($0.bear, $0.roof, 0.6) })]
        default: return []
        }
    }

    // MARK: 물건들의 시간

    /// 선반 위 기차의 자리(방 안 좌표, m의 배수): 기관차 가운데와 선로 높이
    private func trainAt(_ w: Double, _ Y: Double) -> (x: Double, y: Double) {
        let x0 = 0.04, x1 = w * 0.62, f = trainK < 4 ? (1 - cos(trainK / 4 * TAU)) / 2 : 0
        return (x0 + 0.26 + (x1 - x0 - 0.36) * f, Y * 0.36 - 0.008)
    }

    override func step(_ dt: Double) {
        drumK += dt; jackK += dt; horseK += dt; clockK += dt; mobileK += dt; potK += dt; jarK += dt
        fallK += dt; windK += dt; trainK += dt; mirrorK += dt; pianoK += dt
        for i in 0..<3 { clink[i] += dt; balloons[i] += dt }
        topA += topV * dt; topV = max(0, topV - dt * 4.5)
        if dolls[robot].moving || windK < 1.6 { keyA += dt * 7 }
        if !telling("tea") { potOut = false }

        // 행진: 북소리에 발을 맞춘다
        if telling("parade"), stage >= 2, stage < 4 {
            marchT += dt
            if marchT > 0.42 {
                marchT = 0; marchN += 1; drumK = 0
                S.drum(marchN % 2 == 0 ? 98 : 130.81, 0.55)
                if marchN % 2 == 0 { S.pluck(PENTA[fife[(marchN / 2) % fife.count]] * 2, 0.3) }
                for i in dolls.indices where dolls[i].held == nil && dolls[i].goal.room == roof && (i + marchN) % 2 == 0 { hop(i) }
            }
        }
        // 무도회: 오르골이 돌고 발레리나는 쉬지 않고 춤춘다
        if waltzing {
            songT += dt; crankA += dt * 5
            if songT > 0.36 {
                songT = 0
                let n = waltz[songN % waltz.count]
                if n >= 0 { S.glass(PENTA[n], 0.4) }
                if songN % 3 == 0, here(bear, ball) { S.pluck(PENTA[[0, 3, 2, 4][(songN / 3) % 4]] / 2, 0.4); pianoK = 0 }
                if songN % 4 == 0 { let p = at(ball, 0.36, up: 0.75); emit(.note, p.x + Double.random(in: -0.2...0.2) * m, p.y, vx: Double.random(in: -14...14), vy: -34, life: 1.2, size: 3.5) }
                songN += 1
            }
            if dolls[dancer].act == .none, here(dancer, ball) { play(dancer, .dance) }
        }
        if twirling { spinA += dt * 6 }
        spinT = max(0, spinT - dt)
        // 다과회: 냠냠
        if telling("tea"), stage >= 7 {
            munchAcc += dt
            if munchAcc > 0.5, dolls.contains(where: { $0.settled && $0.goal.room == kitchen && $0.goal.pose == .eat }) { munchAcc = 0; S.crunch(0.16 + Double.random(in: 0...0.08)) }
        }
        // 찻잔과 주전자의 김
        if Int(T * 60) % 26 == 0 {
            for k in 0..<3 where cups[k] == 1 { let p = at(kitchen, seats[k], up: 0.4); emit(.steam, p.x + m * 0.085, p.y, vx: Double.random(in: -4...4), vy: -22, life: 1.1, size: m * 0.02) }
        }
        if potK < 2, !potOut, Int(T * 60) % 6 == 0 {
            let p = onWall(kitchen, 0.14, 0.42)
            emit(.steam, p.x + m * 0.1, p.y - m * 0.12, vx: Double.random(in: 4...16), vy: -32, life: 1.0, size: m * 0.024)
        }
        // 블록 다시 쌓기
        if stack < 5, let b = builder {
            stackAcc += dt
            if stackAcc > 0.75 {
                stackAcc = 0; stack += 1
                S.wood(PENTA[stack + 2], 0.5); Haptic.buzz(4)
                if stack == 5 {
                    play(b, .cheer); hop(b)
                    let p = at(blocks, off(blocks, 0.5, -0.3), up: 0.62)
                    stars(p.x, p.y, 6); S.glass(PENTA[9], 0.5)
                    if dolls[b].errand > 1.6 { dolls[b].errand = 1.6 }
                }
            }
        }
        // 비눗방울
        if bubT > 0 {
            let was = bubT
            bubT -= dt; bubAcc += dt
            if bubAcc > 0.11 {
                bubAcc = 0
                let p = at(roof, 0.92, up: 0.26)
                emit(.bubble, p.x, p.y, vx: Double.random(in: -60...6), vy: Double.random(in: -64 ... -24), life: Double.random(in: 1.2...2.6), size: Double.random(in: 0.025...0.05) * m, free: true)
            }
            if here(mouse, roof), Int(bubT * 1.4) != Int(was * 1.4) { hop(mouse); S.drop(PENTA[Int.random(in: 6...9)] * 2, 0.25) }
        }
        // 기차 연기
        if trainK < 4 {
            puff += dt
            if puff > 0.28 {
                puff = 0; S.tick(1)
                let r = rect(blocks), q = trainAt(Double(r.width) / m, Double(r.height) / m)
                emit(.steam, Double(r.minX) + (q.x + 0.04) * m, Double(r.minY) + (q.y - 0.13) * m, vy: -22, life: 0.9, size: m * 0.02)
            }
        }
        // 발코니에 선 인형은 보초처럼 난간을 따라 왔다 갔다 한다
        for i in dolls.indices where cast[i].isPerson {
            let d = dolls[i]
            guard tale == nil, d.settled, d.errand <= 0, d.goal.room == roof, d.goal.pose == .stand, d.goal.spot == nil else { continue }
            patrol[i] -= dt
            if patrol[i] < 0 {
                patrol[i] = 1.5 + Double(i) * 0.3
                dolls[i].goal.fx = d.goal.fx < 0.5 ? 0.68 + Double(i) * 0.04 : 0.28 + Double(i) * 0.04
                dolls[i].pace = 0.5; play(i, .look)
            }
        }
        // 태엽을 감은 생쥐는 쌩쌩 달린다
        if zoom > 0 {
            zoom -= dt
            let d = dolls[mouse]
            if tale == nil, d.held == nil, d.errand <= 0, !d.falling, d.goal.pose == .stand, d.goal.spot == nil {
                dolls[mouse].pace = 2.6
                if !d.moving { dolls[mouse].roam = 0 }
            }
        }
    }

    // MARK: 건물 겉

    override func paintGround(_ ctx: GraphicsContext) {
        // 장난감 방의 마룻바닥과 둥근 깔개
        let y = bottom - 4
        ctx.fill(Path(CGRect(x: -BLEED, y: y, width: W + BLEED * 2, height: H - y + BLEED)), with: .color(vmix(0xe9bd7c, 0x5a5578, dark * 0.6)))
        ctx.fill(Path(CGRect(x: -BLEED, y: y, width: W + BLEED * 2, height: 4)), with: .color(vmix(0xf6d9a6, 0x6f6a90, dark * 0.6)))
        var x = -BLEED
        while x < W + BLEED { ctx.fill(Path(CGRect(x: x, y: y + 4, width: 1.5, height: H - y + BLEED)), with: .color(vc(0x8a5c36, 0.14))); x += 64 }
        ctx.fill(ellipsePath(W / 2, bottom + 10, bw * 0.6, 13), with: .color(vmix(0xf48fb1, 0x6a5a8a, dark * 0.6, 0.75)))
        ctx.stroke(ellipsePath(W / 2, bottom + 10, bw * 0.6 - 6, 9), with: .color(vc(0xfffaf0, 0.6)), style: StrokeStyle(lineWidth: 2, dash: [5, 6]))
    }

    override func paintShell(_ ctx: GraphicsContext) {
        let wallC = vc(0xf9d9d2), rasp = vc(0xd9566e), white = vc(0xfffaf0)
        let walled = [attic, bedroom, kitchen, blocks, ball]
        ctx.fill(hbox(bx - 18, bottom - 3, bw + 36, 10, 4), with: .color(rasp))   // 받침
        for room in walled {
            let r = rect(room)
            ctx.fill(hbox(Double(r.minX) - 10, Double(r.minY) - slab, Double(r.width) + 20, Double(r.height) + slab * 2, 5), with: .color(wallC))
        }
        // 맨 윗줄 방들 위의 지붕(가로 화면)과 물결 처마
        let tops = walled.filter { Double(rect($0).minY) < top + 1 }
        if let a = tops.map({ Double(rect($0).minX) }).min(), let b = tops.map({ Double(rect($0).maxX) }).max() {
            let x0 = a - shaftW - 12, x1 = b + 16, rf = min(m * 0.26, top * 0.34)
            ctx.fill(hbox(x0 + 6, top - slab, a - x0, slab + 4), with: .color(wallC))
            ctx.fill(hbox(b - rf * 1.6, top - rf * 1.35, rf * 0.5, rf * 0.9, 2), with: .color(vc(0xb8a8a0)))   // 굴뚝
            ctx.fill(hpoly([(x0, top - slab + 2), (x0 + rf * 0.9, top - rf - slab), (x1 - rf * 0.9, top - rf - slab), (x1, top - slab + 2)]), with: .color(rasp))
            ctx.fill(hpoly([(x1 - rf * 0.9, top - rf - slab), (x1, top - slab + 2), (x1 - rf * 1.5, top - slab + 2)]), with: .color(vc(0xa83a52, 0.4)))
            scallops(ctx, x0, x1, top - slab + 2, white)
        }
        // 발코니 바닥 아래 물결 처마
        let r0 = rect(roof)
        scallops(ctx, Double(r0.minX) - 12, Double(r0.maxX) + 12, Double(r0.maxY) + slab, white)
    }
    private func scallops(_ ctx: GraphicsContext, _ x0: Double, _ x1: Double, _ y: Double, _ c: Color) {
        let n = max(3, Int((x1 - x0) / 15)), s = (x1 - x0) / Double(n)
        for i in 0..<n { ctx.fill(ellipsePath(x0 + (Double(i) + 0.5) * s, y, s / 2, 5.5), with: .color(c)) }
    }

    override func paintOver(_ ctx: GraphicsContext) {
        guard dark > 0.25 else { return }
        // 밤에도 켜져 있는 것: 다락 하트 창과 침실 달님 모빌
        let a = at(roof, 0.5, up: 0.27), b = onWall(bedroom, 0.9, 0.3)
        for (p, r, o) in [(a, 0.36, 0.34), (b, 0.3, 0.3)] {
            ctx.fill(ellipsePath(p.x, p.y, m * r, m * r), with: .radialGradient(
                Gradient(colors: [vc(0xffe08a, o * dark), vc(0xffe08a, 0)]), center: CGPoint(x: p.x, y: p.y), startRadius: 2, endRadius: m * r))
        }
    }

    // MARK: 방

    override func paintRoom(_ g: GraphicsContext, _ room: Int, _ w: Double, _ h: Double, front: Bool) {
        let d = Pen(g: g, k: m)
        switch room {
        case roof: paintRoof(d, w / m, h / m, front)
        case attic: paintAttic(d, w / m, h / m, front)
        case bedroom: paintBedroom(d, w / m, h / m, front)
        case kitchen: paintKitchen(d, w / m, h / m, front)
        case blocks: paintBlocks(d, w / m, h / m, front)
        default: paintBall(d, w / m, h / m, front)
        }
    }
    // 아래 그림들은 m을 1로 보는 붓(Pen)으로 그린다: w는 방 너비, Y는 바닥 높이(둘 다 m의 배수)

    private func ring(_ d: Pen, _ x: Double, _ y: Double, _ rx: Double, _ ry: Double, _ c: Color, _ lw: Double) {
        d.g.stroke(ellipsePath(x * d.k, y * d.k, rx * d.k, ry * d.k), with: .color(c), lineWidth: lw * d.k)
    }

    private func paintRoof(_ d: Pen, _ w: Double, _ Y: Double, _ front: Bool) {
        guard !front else { return }
        let cx = w * 0.5, gw = min(w * 0.42, 0.9), half = gw / 2, white = vc(0xfffaf0), rasp = vc(0xd9566e)
        // 뒤쪽 박공: 하트 창이 난 작은 다락 지붕
        let eave = Y - 0.5, peak = max(0.04, Y - 0.94)
        d.r(cx - half, eave, gw, 0.5, 0, vc(0xf9d9d2))
        d.r(cx + half * 0.5, peak + (eave - peak) * 0.45, 0.07, 0.2, 0.01, vc(0xb8a8a0))
        d.p([(cx - half - 0.1, eave + 0.02), (cx, peak), (cx + half + 0.1, eave + 0.02)], rasp)
        d.p([(cx, peak), (cx + half + 0.1, eave + 0.02), (cx + half * 0.3, eave + 0.02)], vc(0xa83a52, 0.4))
        let n = max(4, Int(gw / 0.11))
        for i in 0..<n { d.e(cx - half + (Double(i) + 0.5) * gw / Double(n), eave + 0.02, gw / Double(n) / 2, 0.035, white) }
        let glow = dark > 0.25 ? vc(0xffe08a) : vmix(0xfff3c4, 0xbfe3f2, 0.6)
        for s in [-1.0, 1.0] { d.e(cx + s * 0.052, Y - 0.31, 0.062, 0.062, glow) }
        d.p([(cx - 0.11, Y - 0.285), (cx + 0.11, Y - 0.285), (cx, Y - 0.15)], glow)
        // 흰 난간
        for sideN in 0..<2 {
            let x0 = sideN == 0 ? 0 : cx + half, x1 = sideN == 0 ? cx - half : w
            guard x1 - x0 > 0.06 else { continue }
            d.r(x0, Y - 0.3, x1 - x0, 0.035, 0.015, white)
            let k = max(1, Int((x1 - x0) / 0.12))
            for i in 0...k { d.r(x0 + (x1 - x0 - 0.035) * Double(i) / Double(k), Y - 0.35, 0.035, 0.35, 0.017, white) }
        }
        d.r(-0.06, Y, w + 0.12, slab / m, 0.02, rasp); d.r(-0.06, Y, w + 0.12, 0.022, 0, vc(0xf08aa0))
        // 병정의 북: 누르면 모두 줄 맞춰 행진한다
        let dx = w * 0.2 - 0.26, sq = drumK < 0.18 ? sin(drumK / 0.18 * .pi) * 0.02 : 0
        d.r(dx - 0.12, Y - 0.21 + sq, 0.24, 0.21 - sq, 0.02, .coral)
        for i in 0..<4 { let x0 = dx - 0.12 + 0.06 * Double(i); d.l([(x0, Y - 0.17 + sq), (x0 + 0.03, Y - 0.045), (x0 + 0.06, Y - 0.17 + sq)], white, 0.012) }
        d.r(dx - 0.13, Y - 0.225 + sq, 0.26, 0.045, 0.02, .mustard); d.r(dx - 0.13, Y - 0.04, 0.26, 0.04, 0.015, .mustard)
        d.e(dx, Y - 0.225 + sq, 0.12, 0.022, vc(0xfbf6ea))
        if !dolls.contains(where: { $0.settled && $0.goal.room == roof && $0.goal.spot == 0 }) {   // 북채는 북 위에 얹혀 있다
            d.l([(dx - 0.09, Y - 0.26), (dx + 0.07, Y - 0.23)], .beech, 0.022); d.l([(dx + 0.09, Y - 0.26), (dx - 0.07, Y - 0.23)], .beech, 0.022)
            d.e(dx - 0.09, Y - 0.26, 0.02, 0.02, .walnut); d.e(dx + 0.09, Y - 0.26, 0.02, 0.02, .walnut)
        }
        // 난간에 묶은 풍선 셋: 누르면 펑
        let bxm = w * 0.8, bc: [Color] = [.coral, .sky, .mustard]
        for i in 0..<3 {
            let k = balloons[i] < 1.6 ? clamp((balloons[i] - 0.4) / 1.2, 0, 1) : 1.0
            let x = bxm + balloonAt[i].0 + sin(T * 1.3 + Double(i) * 2) * 0.015, y = Y - balloonAt[i].1
            d.l([(bxm, Y - 0.3), (x, y + 0.09 * k)], vc(0x2f3b55, 0.4), 0.008)
            guard k > 0 else { continue }
            d.e(x, y, 0.078 * k, 0.092 * k, bc[i]); d.p([(x - 0.015 * k, y + 0.11 * k), (x + 0.015 * k, y + 0.11 * k), (x, y + 0.085 * k)], bc[i])
            d.e(x - 0.026 * k, y - 0.036 * k, 0.017 * k, 0.026 * k, vc(0xffffff, 0.5), -0.5)
        }
        // 비눗방울 기계: 누르면 방울이 날리고 생쥐가 쫓아온다
        let mx = w * 0.92
        d.r(mx - 0.085, Y - 0.15, 0.17, 0.15, 0.03, .sage); d.r(mx - 0.095, Y - 0.03, 0.19, 0.03, 0.01, vc(0x2f6f62))
        d.e(mx, Y - 0.085, 0.034, 0.034, bubT > 0 ? .mustard : vc(0xfbf6ea))
        d.r(mx - 0.01, Y - 0.21, 0.02, 0.07, 0, .mustard)
        if bubT > 0 { d.e(mx, Y - 0.26, 0.045, 0.045, vc(0xffffff, 0.45)) }
        ring(d, mx, Y - 0.26, 0.052, 0.052, .mustard, 0.02)
    }

    private func paintAttic(_ d: Pen, _ w: Double, _ Y: Double, _ front: Bool) {
        guard !front else { return }
        let white = vc(0xfbf6ea), steel = vc(0x7d8a96)
        // 서까래
        d.p([(0, 0), (0.36, 0), (0, 0.3)], vc(0x8a6238, 0.3)); d.p([(w, 0), (w - 0.36, 0), (w, 0.3)], vc(0x8a6238, 0.3))
        // 깜짝 상자: 누르면 용수철 인형이 튀어나온다
        let jx = w * 0.16
        if jackUp {
            let up = min(1, jackK / 0.16), wob = sin(jackK * 13) * exp(-jackK * 1.6) * 0.3 + sin(T * 2.2) * 0.05, hgt = 0.26 * up
            d.turned(jx - 0.12, Y - 0.2, -1.4).r(0, -0.035, 0.25, 0.035, 0.012, vc(0x3a82b8))
            var pts: [(Double, Double)] = []
            for k in 0...6 { let f = Double(k) / 6; pts.append((jx + (k % 2 == 0 ? -0.035 : 0.035) + wob * 0.12 * f, Y - 0.2 - hgt * f)) }
            d.l(pts, steel, 0.014)
            let hp = d.turned(jx + wob * 0.12, Y - 0.2 - hgt, wob)
            hp.p([(-0.1, 0.01), (0.1, 0.01), (0.05, -0.05), (-0.05, -0.05)], .mustard)
            for x in [-0.07, 0.0, 0.07] { hp.e(x, 0.01, 0.03, 0.022, .mustard) }
            hp.p([(-0.065, -0.14), (0.065, -0.14), (0.02, -0.31)], .coral); hp.e(0.02, -0.31, 0.024, 0.024, .mustard)
            hp.e(0, -0.1, 0.072, 0.072, white)
            for s in [-1.0, 1.0] { hp.e(s * 0.028, -0.115, 0.011, 0.014, .ink); hp.e(s * 0.045, -0.085, 0.014, 0.01, vc(0xe8604a, 0.5)) }
            hp.e(0, -0.092, 0.017, 0.017, .coral)
            hp.g.stroke(Path { q in q.addArc(center: CGPoint(x: 0, y: -0.078 * m), radius: 0.03 * m, startAngle: .radians(0.5), endAngle: .radians(.pi - 0.5), clockwise: false) },
                        with: .color(.ink), style: StrokeStyle(lineWidth: max(1, 0.01 * m), lineCap: .round))
        }
        d.r(jx - 0.12, Y - 0.2, 0.24, 0.2, 0.02, .sky); d.r(jx - 0.12, Y - 0.2, 0.24, 0.03, 0.01, vc(0x3a82b8))
        d.star(jx, Y - 0.09, 0.055, .mustard)
        if !jackUp { d.r(jx - 0.13, Y - 0.235 - (jackK < 0.2 ? sin(jackK / 0.2 * .pi) * 0.015 : 0), 0.26, 0.04, 0.015, vc(0x3a82b8)) }
        d.l([(jx + 0.12, Y - 0.1), (jx + 0.16, Y - 0.1), (jx + 0.16, Y - 0.14)], steel, 0.016); d.e(jx + 0.16, Y - 0.15, 0.017, 0.017, .coral)
        // 생쥐의 성냥갑 침대
        let mx = w * 0.4
        d.r(mx - 0.11, Y - 0.05, 0.22, 0.05, 0.008, .mustard); d.r(mx - 0.11, Y - 0.05, 0.05, 0.05, 0.008, vc(0x3a82b8))
        d.e(mx + 0.07, Y - 0.052, 0.035, 0.012, white)
        // 흔들 목마: 누르면 병정이 달려와 탄다
        let hx = w * 0.66, ridden = dolls.contains { $0.settled && $0.goal.room == attic && $0.goal.spot == 0 }
        let rock = (horseK < 3 ? sin(horseK * 7) * exp(-horseK * 1.0) * 0.16 : 0) + (ridden ? sin(T * 2.6) * 0.035 : 0)
        let hp = d.turned(hx, Y, rock)
        var arc: [(Double, Double)] = []
        for k in 0...10 { let a = -1.0 + 2.0 * Double(k) / 10; arc.append((sin(a) * 0.27, -(1 - cos(a)) * 0.16 - 0.012)) }
        hp.l(arc, .coral, 0.035)
        hp.l([(-0.1, -0.17), (-0.14, -0.04)], white, 0.04); hp.l([(0.1, -0.17), (0.15, -0.04)], white, 0.04)
        hp.l([(-0.17, -0.23), (-0.25, -0.13)], .mustard, 0.035)
        hp.e(0, -0.21, 0.17, 0.078, white)
        hp.p([(0.09, -0.25), (0.17, -0.41), (0.25, -0.37), (0.19, -0.18)], white); hp.e(0.235, -0.4, 0.075, 0.045, white, 0.5)
        hp.p([(0.165, -0.44), (0.185, -0.51), (0.21, -0.43)], white)
        hp.l([(0.135, -0.44), (0.085, -0.29)], .mustard, 0.03)
        hp.e(0.245, -0.415, 0.012, 0.014, .ink)
        for (x, y) in [(-0.07, -0.19), (0.02, -0.17)] { hp.e(x, y, 0.028, 0.022, vc(0xe3d2b4)) }
        hp.r(-0.075, -0.3, 0.15, 0.045, 0.02, .coral); hp.r(-0.075, -0.275, 0.15, 0.012, 0, .mustard)
        // 선반 위 팽이: 누르면 윙 돈다
        let sx = w * 0.88, sy = Y * 0.44, spin = topV > 0.3
        d.r(sx - 0.11, sy, 0.22, 0.025, 0.01, .beech)
        let tp = d.turned(sx, sy, spin ? sin(T * 3) * 0.1 * (1 - min(1, topV / 8)) : 0.5)
        tp.p([(-0.075, -0.11), (0.075, -0.11), (0, 0)], .sage); tp.p([(-0.075, -0.11), (0.075, -0.11), (0.048, -0.07), (-0.048, -0.07)], .mustard)
        if spin { tp.r(sin(topA) * 0.05 - 0.012, -0.108, 0.024, 0.035, 0, vc(0xffffff, 0.7)) } else { tp.e(0.02, -0.09, 0.012, 0.012, .coral) }
        tp.r(-0.012, -0.17, 0.024, 0.06, 0.01, .coral); tp.e(0, -0.172, 0.02, 0.02, .coral)
    }

    private func paintBedroom(_ d: Pen, _ w: Double, _ Y: Double, _ front: Bool) {
        let bw = min(w * 0.36, 0.44), white = vc(0xfffaf0), bunk = w * beds[0].fx, single = w * beds[2].fx
        let quilt: [Color] = [vc(0xe8a04a), vc(0xf48fb1), vc(0xd9473c)]
        if front {
            // 이불: 아래층(곰), 위층(발레리나), 혼자 쓰는 침대(병정)
            for (i, x) in [bunk, bunk, single].enumerated() {
                let up = beds[i].lift, tall = i == 1 ? 0.15 : 0.22
                d.r(x - bw / 2, Y - up, bw, tall, 0.05, quilt[i]); d.r(x - bw / 2, Y - up, bw, 0.06, 0.03, white)
                if i == 1 { d.e(x, Y - up + 0.1, 0.03, 0.03, vc(0xffffff, 0.5)) } else { d.star(x, Y - up + 0.13, 0.045, vc(0xffffff, 0.5)) }
            }
            // 위층으로 오르는 사다리
            let lx = bunk + bw / 2 - 0.085
            for s in [0.0, 0.07] { d.r(lx + s - 0.01, Y - 0.5, 0.02, 0.5, 0.008, .beech) }
            for k in 0..<4 { d.r(lx, Y - 0.1 - 0.11 * Double(k), 0.07, 0.018, 0.006, .beech) }
            return
        }
        // 이층 선반 침대
        for s in [-1.0, 1.0] { d.r(bunk + s * (bw / 2 + 0.005) - 0.02, Y - 0.8, 0.04, 0.8, 0.015, white); d.e(bunk + s * (bw / 2 + 0.005), Y - 0.8, 0.03, 0.03, .coral) }
        d.r(bunk - bw / 2, Y - 0.2, bw, 0.17, 0.03, .beech); d.r(bunk - bw / 2, Y - 0.5, bw, 0.05, 0.02, .beech)
        d.e(bunk, Y - 0.29, bw * 0.36, 0.06, white); d.e(bunk, Y - 0.66, bw * 0.36, 0.06, white)
        // 혼자 쓰는 침대
        d.r(single - bw / 2, Y - 0.46, bw, 0.43, 0.06, vc(0x6f8fc4))
        for s in [-1.0, 1.0] { d.r(single + s * (bw / 2 - 0.035) - 0.02, Y - 0.06, 0.04, 0.06, 0.01, vc(0x6f8fc4)) }
        d.star(single, Y - 0.39, 0.04, .mustard); d.e(single, Y - 0.29, bw * 0.36, 0.06, white)
        // 협탁과 자명종: 누르면 따르릉, 모두 깬다
        let nx = w * 0.53, sh = clockK < 1.4 ? sin(clockK * 50) * 0.008 : 0
        d.r(nx - 0.085, Y - 0.2, 0.17, 0.2, 0.02, .beech); d.r(nx - 0.06, Y - 0.15, 0.12, 0.05, 0.01, vc(0xc99a62)); d.e(nx, Y - 0.125, 0.012, 0.012, .walnut)
        for s in [-1.0, 1.0] { d.e(nx + s * 0.042 + sh, Y - 0.335, 0.026, 0.02, .mustard); d.l([(nx + s * 0.03, Y - 0.2), (nx + s * 0.045, Y - 0.215)], .coral, 0.016) }
        d.e(nx + sh, Y - 0.272, 0.066, 0.066, .coral); d.e(nx + sh, Y - 0.272, 0.049, 0.049, white)
        d.l([(nx + sh, Y - 0.272), (nx + sh, Y - 0.308)], .ink, 0.01); d.l([(nx + sh, Y - 0.272), (nx + sh + 0.024, Y - 0.262)], .ink, 0.01)
        // 달님 모빌: 누르면 자장가
        let hx = w * 0.9, on = mobileK < 4
        let sw = sin(T * 1.1) * 0.06 + (on ? sin(mobileK * 5) * exp(-mobileK * 0.6) * 0.3 : 0)
        d.l([(hx, 0), (hx, Y * 0.16)], .walnut, 0.008)
        let mp = d.turned(hx, Y * 0.16, sw)
        mp.l([(-0.1, 0), (0.1, 0)], .walnut, 0.014)
        mp.l([(-0.09, 0), (-0.09, 0.07)], vc(0x5a3d26, 0.6), 0.006); mp.star(-0.09, 0.105, 0.036, .mustard, on ? mobileK * 2 : 0)
        mp.l([(0.09, 0), (0.09, 0.05)], vc(0x5a3d26, 0.6), 0.006); mp.star(0.09, 0.082, 0.03, vc(0xf48fb1), on ? -mobileK * 2 : 0)
        mp.l([(0, 0), (0, 0.11)], vc(0x5a3d26, 0.6), 0.006)
        mp.e(0, 0.165, 0.052, 0.052, vc(0xfff3c4)); mp.e(0.024, 0.153, 0.042, 0.042, vc(0xd8d6f0))
    }

    private func paintKitchen(_ d: Pen, _ w: Double, _ Y: Double, _ front: Bool) {
        let ty = Y - 0.3, white = vc(0xfffaf0)
        if !front {
            for fx in seats {   // 하트 등받이 의자
                d.r(w * fx - 0.09, Y - 0.5, 0.18, 0.34, 0.05, vc(0xf48fb1))
                for s in [-1.0, 1.0] { d.r(w * fx + s * 0.07 - 0.018, Y - 0.2, 0.036, 0.2, 0, vc(0xf48fb1)) }
            }
            // 찻주전자 선반: 누르면 다과회
            let sx = w * 0.14, sy = Y * 0.42, shake = potK < 1.4 ? sin(potK * 40) * 0.006 : 0
            d.r(sx - 0.12, sy, 0.24, 0.025, 0.01, .beech)
            if !potOut { Self.teapot(d, sx + shake, sy - 0.07, 1) }
            // 과자 단지: 누르면 과자가 튀어나온다
            let jx = w * 0.86, lid = jarK < 0.35 ? sin(jarK / 0.35 * .pi) * 0.06 : 0
            d.r(jx - 0.12, sy, 0.24, 0.025, 0.01, .beech)
            d.r(jx - 0.07, sy - 0.14, 0.14, 0.14, 0.03, vc(0xdff1f2, 0.9))
            for (x, y) in [(-0.03, -0.035), (0.03, -0.04), (0.0, -0.085), (-0.035, -0.11)] { Self.cookie(d, jx + x, sy + y, 0.032) }
            d.r(jx - 0.08, sy - 0.165 - lid, 0.16, 0.035, 0.015, .coral); d.e(jx, sy - 0.175 - lid, 0.02, 0.02, .coral)
            return
        }
        // 소꿉 식탁과 줄무늬 식탁보
        d.r(w * 0.1 + 0.03, ty, 0.05, 0.3, 0, vc(0xe3c08e)); d.r(w * 0.86 - 0.08, ty, 0.05, 0.3, 0, vc(0xe3c08e))
        d.r(w * 0.1, ty - 0.03, w * 0.76, 0.065, 0.03, .beech)
        d.r(w * 0.13, ty - 0.03, w * 0.7, 0.085, 0.02, white)
        let n = max(6, Int(w * 0.7 / 0.11))
        for i in 0..<n where i % 2 == 0 { d.r(w * 0.13 + w * 0.7 * Double(i) / Double(n), ty - 0.03, w * 0.7 / Double(n), 0.085, 0, vc(0xf48fb1, 0.45)) }
        for (i, fx) in seats.enumerated() {
            let x = w * fx, py = ty - 0.045 - (clink[i] < 0.3 ? sin(clink[i] / 0.3 * .pi) * 0.05 : 0)
            d.e(x - 0.03, py, 0.07, 0.018, white); ring(d, x - 0.03, py, 0.07, 0.018, vc(0xd9c8b8), 0.006)
            switch plates[i] {
            case 1: Self.cookie(d, x - 0.03, py - 0.022, 0.045)
            case 2:   // 컵케이크
                d.p([(x - 0.065, py - 0.045), (x + 0.005, py - 0.045), (x - 0.005, py), (x - 0.055, py)], .mustard)
                d.e(x - 0.03, py - 0.055, 0.045, 0.03, vc(0xf48fb1)); d.e(x - 0.03, py - 0.088, 0.014, 0.014, .coral)
            case 3:   // 딸기
                d.p([(x - 0.07, py - 0.06), (x + 0.01, py - 0.06), (x - 0.03, py)], .coral); d.e(x - 0.03, py - 0.058, 0.04, 0.022, .coral)
                d.p([(x - 0.055, py - 0.075), (x - 0.005, py - 0.075), (x - 0.03, py - 0.055)], .sage)
            default: break
            }
            // 찻잔
            d.r(x + 0.06, py - 0.05, 0.055, 0.05, 0.014, white); d.r(x + 0.06, py - 0.05, 0.055, 0.014, 0, cups[i] == 1 ? vc(0xc9824a) : vc(0xf48fb1, 0.6))
            ring(d, x + 0.122, py - 0.028, 0.012, 0.014, white, 0.008)
        }
        if potOut, dolls[bear].prop == 0 { Self.teapot(d, w * 0.6, ty - 0.1, 0.9) }   // 다 따른 주전자는 식탁 위에
    }

    private func paintBlocks(_ d: Pen, _ w: Double, _ Y: Double, _ front: Bool) {
        guard !front else { return }
        let steel = vc(0x7d8a96), white = vc(0xfbf6ea)
        // 기차 선반: 누르면 칙칙폭폭 다녀온다
        let x0 = 0.04, x1 = w * 0.62, sy = Y * 0.36, q = trainAt(w, Y), tx = q.x, by = q.y
        d.r(x0, sy, x1 - x0, 0.025, 0.01, .beech)
        for x in [x0 + 0.06, x1 - 0.08] { d.p([(x, sy + 0.025), (x + 0.02, sy + 0.025), (x, sy + 0.08)], vc(0xc99a62)) }
        d.r(x0 + 0.01, sy - 0.008, x1 - x0 - 0.02, 0.008, 0, steel)
        let bob = trainK < 4 ? sin(trainK * 30) * 0.003 : 0
        d.l([(tx - 0.1, by - 0.03), (tx - 0.07, by - 0.03)], steel, 0.01)
        d.r(tx - 0.21, by - 0.075 + bob, 0.11, 0.055, 0.01, .mustard); d.e(tx - 0.155, by - 0.078 + bob, 0.035, 0.02, vc(0x8a5c36))
        d.r(tx - 0.08, by - 0.08, 0.15, 0.06, 0.012, .coral); d.r(tx - 0.08, by - 0.13, 0.065, 0.06, 0.01, .sky); d.r(tx - 0.065, by - 0.115, 0.035, 0.03, 0.005, white)
        d.r(tx + 0.025, by - 0.12, 0.026, 0.045, 0.004, .ink); d.r(tx + 0.018, by - 0.128, 0.04, 0.014, 0.004, .ink)
        d.p([(tx + 0.07, by - 0.05), (tx + 0.1, by - 0.02), (tx + 0.07, by - 0.02)], .mustard)
        for x in [-0.185, -0.125, -0.05, 0.035] { d.e(tx + x, by - 0.022, 0.022, 0.022, .ink); d.e(tx + x, by - 0.022, 0.008, 0.008, .mustard) }
        // 블록 탑: 누르면 와르르, 곰이 와서 다시 쌓는다
        let bx0 = w * 0.5 - 0.3, s = 0.11, offs = [0.0, 0.025, -0.02, 0.015, 0.0]
        let lie: [(Double, Double, Double)] = [(-0.2, 0, 0.2), (0.17, 0, -0.3), (-0.07, 0, -0.1), (0.05, 0, 0.35), (-0.01, 1, 0.6)]
        for b in 0..<5 {
            var x = bx0 + offs[b], y = Y - s * Double(b) - s / 2, rot = 0.0
            if b >= stack {
                let f = clamp(fallK / 0.45, 0, 1), L = lie[b]
                x += (bx0 + L.0 - x) * f; y += (Y - s / 2 - L.1 * s * 0.85 - y) * f * f; rot = L.2 * f
            }
            let bp = d.turned(x, y, rot)
            if b == 4 { bp.p([(-s / 2, s / 2), (s / 2, s / 2), (0, -s / 2)], blockC[b]); continue }
            bp.r(-s / 2, -s / 2, s, s, 0.012, blockC[b])
            switch b {
            case 0: bp.e(0, 0, 0.03, 0.03, vc(0xffffff, 0.65))
            case 1: bp.star(0, 0.003, 0.036, vc(0xffffff, 0.7))
            case 2: bp.p([(-0.03, 0.025), (0.03, 0.025), (0, -0.03)], vc(0xffffff, 0.7))
            default: bp.r(-0.026, -0.026, 0.052, 0.052, 0.006, vc(0xffffff, 0.65))
            }
        }
        // 로봇의 태엽 자리: 위의 큰 열쇠를 감으면 로봇이 심부름을 간다
        let sx = w * 0.82, home = dolls[robot].settled && dolls[robot].goal.room == blocks && abs(dolls[robot].goal.fx - 0.82) < 0.02
        d.r(sx - 0.16, Y - 0.47, 0.32, 0.47, 0.04, vc(0x5f7f94)); d.r(sx - 0.13, Y - 0.44, 0.26, 0.4, 0.03, vc(0x3f5568))
        for (x, y) in [(-0.145, -0.455), (0.145, -0.455), (-0.145, -0.06), (0.145, -0.06)] { d.e(sx + x, Y + y, 0.01, 0.01, vc(0xdfeaf0)) }
        d.star(sx, Y - 0.26, 0.07, vc(0xf5c93a, home ? 0.35 : 0.85))
        d.r(sx - 0.18, Y - 0.04, 0.36, 0.04, 0.012, steel)
        d.e(sx + 0.115, Y - 0.415, 0.014, 0.014, home ? vc(0x8fe06a) : vc(0xe8604a))
        let k = windK < 1.6 ? abs(cos(windK * 8)) : 1.0
        d.r(sx - 0.014, Y - 0.56, 0.028, 0.1, 0.01, steel)
        for sg in [-1.0, 1.0] { ring(d, sx + sg * 0.05 * k, Y - 0.6, 0.042 * k + 0.006, 0.04, .mustard, 0.018) }
    }

    private func paintBall(_ d: Pen, _ w: Double, _ Y: Double, _ front: Bool) {
        guard !front else { return }
        let white = vc(0xfffaf0), steel = vc(0x7d8a96)
        // 천장의 세모 깃발 줄
        let n = max(6, Int(w / 0.17)), fc: [Color] = [.coral, .mustard, .sage, .sky]
        for i in 0..<n {
            let f = (Double(i) + 0.5) / Double(n), x = w * f, y0 = 0.03 + sin(f * .pi) * 0.05
            d.p([(x - 0.05, y0), (x + 0.05, y0), (x, y0 + 0.085)], fc[i % 4])
        }
        // 거울과 연습 봉: 누르면 발레리나가 와서 자세를 잡는다
        let mx = max(0.16, w * 0.2 - 0.26)
        d.l([(mx - 0.09, Y), (mx, Y - 0.12), (mx + 0.09, Y)], .mustard, 0.025)
        d.e(mx, Y - 0.38, 0.13, 0.27, .mustard); d.e(mx, Y - 0.38, 0.105, 0.24, vmix(0xd6ecf2, 0x6a7fae, dark * 0.6))
        let r = rect(ball), sxm = Double(r.minX) + mx * m
        if let who = dolls.first(where: { $0.held == nil && !$0.falling && $0.goal.room == ball && abs($0.x - sxm) < m * 0.42 }), let look = cast[who.kind].look {   // 거울에 비친 모습
            d.p([(mx - 0.06, Y - 0.22), (mx - 0.035, Y - 0.38), (mx + 0.035, Y - 0.38), (mx + 0.06, Y - 0.22)], vc(look.robe, 0.55))
            d.e(mx, Y - 0.43, 0.045, 0.045, vc(look.skin, 0.7))
        }
        d.l([(mx - 0.055, Y - 0.5), (mx - 0.015, Y - 0.56)], vc(0xffffff, 0.75), 0.014); d.l([(mx - 0.03, Y - 0.46), (mx + 0.01, Y - 0.52)], vc(0xffffff, 0.75), 0.014)
        if mirrorK < 1.2 { d.star(mx + 0.05, Y - 0.52, 0.07 * sin(mirrorK / 1.2 * .pi), white, mirrorK * 4) }
        let b0 = mx + 0.15, b1 = w * 0.2 + 0.16
        d.r(b0, Y - 0.215, b1 - b0, 0.025, 0.012, .beech); d.r(b1 - 0.02, Y - 0.2, 0.02, 0.2, 0, .beech)
        // 오르골 무대: 손잡이를 돌리면 무도회가 열린다
        let sx = w * 0.36
        d.r(sx - 0.25, Y - 0.09, 0.5, 0.09, 0.025, .plum); d.r(sx - 0.25, Y - 0.032, 0.5, 0.012, 0, .mustard)
        for i in 0..<5 { d.e(sx - 0.18 + 0.09 * Double(i), Y - 0.058, 0.012, 0.012, vc(0xfff3c4)) }
        d.e(sx, Y - 0.09, 0.2, 0.028, vc(0xc9b6ee))
        for k in 0..<4 { let a = spinA + Double(k) * .pi / 2; d.e(sx + cos(a) * 0.16, Y - 0.09 + sin(a) * 0.02, 0.013, 0.009, .mustard) }
        let cxk = sx + 0.25, cyk = Y - 0.05, ky = cyk + sin(crankA) * 0.035
        d.e(cxk, cyk, 0.022, 0.022, steel); d.l([(cxk, cyk), (cxk + 0.05, cyk), (cxk + 0.05, ky)], steel, 0.014); d.e(cxk + 0.05, ky, 0.02, 0.02, .coral)
        // 장난감 피아노: 누르면 곰이 와서 친다
        let px = w * 0.72 + 0.27, playing = pianoK < 1.6
        for x in [-0.15, 0.115] { d.r(px + x, Y - 0.08, 0.035, 0.08, 0, vc(0xb8452f)) }
        d.r(px - 0.16, Y - 0.38, 0.32, 0.31, 0.025, .coral); d.r(px - 0.16, Y - 0.38, 0.32, 0.05, 0.02, vc(0xb8452f))
        d.star(px, Y - 0.285, 0.035, .mustard)
        d.r(px - 0.18, Y - 0.215, 0.36, 0.06, 0.012, vc(0xb8452f))
        for k in 0..<7 {
            let down = playing && Int(pianoK * 9) % 7 == k
            d.r(px - 0.175 + 0.05 * Double(k), Y - 0.21 + (down ? 0.008 : 0), 0.046, 0.05, 0.005, down ? vc(0xfff3c4) : white)
        }
        for k in [0, 1, 3, 4, 5] { d.r(px - 0.139 + 0.05 * Double(k), Y - 0.21, 0.024, 0.03, 0.003, .ink) }
    }

    // MARK: 손에 든 것, 하는 일, 날아가는 것

    private static func teapot(_ d: Pen, _ x: Double, _ y: Double, _ s: Double) {
        let white = vc(0xfffaf0), pink = vc(0xf48fb1)
        d.p([(x + 0.06 * s, y - 0.01 * s), (x + 0.14 * s, y - 0.06 * s), (x + 0.14 * s, y - 0.03 * s), (x + 0.07 * s, y + 0.035 * s)], white)
        Pen(g: d.turned(x - 0.075 * s, y, -.pi / 2).g, k: d.k).arc(0, 0, 0.04 * s, white, 0.018 * s)
        d.e(x, y, 0.085 * s, 0.068 * s, white); d.r(x - 0.055 * s, y + 0.05 * s, 0.11 * s, 0.022 * s, 0.008 * s, pink)
        d.r(x - 0.05 * s, y - 0.075 * s, 0.1 * s, 0.02 * s, 0.01 * s, pink); d.e(x, y - 0.088 * s, 0.018 * s, 0.018 * s, pink)
        for (dx, dy) in [(-0.03, 0.0), (0.03, 0.005)] { d.e(x + dx * s, y + dy * s, 0.018 * s, 0.018 * s, pink); d.e(x + dx * s, y + dy * s, 0.007 * s, 0.007 * s, .mustard) }
    }
    private static func cookie(_ d: Pen, _ x: Double, _ y: Double, _ r: Double) {
        d.e(x, y, r, r * 0.8, vc(0xd9a05a))
        for (dx, dy) in [(-0.4, -0.2), (0.3, 0.1), (0.0, 0.35), (0.35, -0.35)] { d.e(x + dx * r, y + dy * r, r * 0.16, r * 0.14, vc(0x6e4a2e)) }
    }

    override func busy(_ g: GraphicsContext, _ n: Int, _ h: Double, _ t: Double, _ hands: inout [(Double, Double)]) {
        let twid = h * 0.14, ty = -h * 0.56
        switch n {
        case 0:   // 북 치기: 북채 둘을 번갈아 내리친다
            let a = drumK < 0.5 || telling("parade") ? sin(T * 15) * h * 0.06 : 0
            let l = (-h * 0.25, ty + h * 0.03 + a), r = (-h * 0.1, ty + h * 0.1 - a)
            for (p, q) in [(l, (l.0 - h * 0.26, l.1 + h * 0.07 + a * 0.6)), (r, (r.0 - h * 0.32, r.1 - a * 0.6))] {
                g.stroke(hseg(p.0, p.1, q.0, q.1), with: .color(.beech), style: StrokeStyle(lineWidth: h * 0.035, lineCap: .round))
                g.fill(ellipsePath(q.0, q.1, h * 0.035, h * 0.035), with: .color(.walnut))
            }
            hands = [l, r]
        case 1:   // 목마 타기: 고삐를 쥔다
            hands = [(h * 0.1, ty + h * 0.16), (h * 0.24, ty + h * 0.14)]
            g.stroke(hseg(hands[1].0, hands[1].1, h * 0.5, -h * 0.4), with: .color(.coral), style: StrokeStyle(lineWidth: h * 0.022, lineCap: .round))
        case 2:   // 블록 쌓기: 다음 블록을 들어 올린다
            let up = stack < 5 ? abs(sin(t * 4)) * h * 0.14 : 0
            hands[0] = (-twid - h * 0.14, ty + h * 0.16 - up)
            if stack < 5 { g.fill(hbox(hands[0].0 - h * 0.09, hands[0].1 - h * 0.2, h * 0.16, h * 0.16, 2), with: .color(blockC[stack])) }
        case 3:   // 무대 위: 두 팔을 머리 위로
            hands = [(-h * 0.25, -h * 0.9 + sin(t * 3) * h * 0.025), (h * 0.25, -h * 0.9 - sin(t * 3) * h * 0.025)]
        case 4:   // 연습 봉: 한 손은 봉을 잡고 한 팔은 둥글게
            hands = [(-twid - h * 0.12, -h * 0.57), (twid + h * 0.14, ty - h * 0.18 + sin(t * 1.8) * h * 0.13)]
        default:  // 피아노 치기
            let a = pianoK < 2 || waltzing ? sin(t * 9) : 0
            hands = [(h * 0.25, -h * 0.5 + max(0, a) * h * 0.06), (h * 0.39, -h * 0.5 + max(0, -a) * h * 0.06)]
        }
    }

    override func carry(_ g: GraphicsContext, _ prop: Int, _ h: Double) {
        let d = Pen(g: g, k: h)
        if prop == 1 { Self.teapot(d, 0, -0.08, 1.7) }   // 찻주전자
        else {                                            // 과자 접시
            d.e(0, 0, 0.17, 0.035, vc(0xfffaf0)); Self.cookie(d, -0.04, -0.045, 0.085); Self.cookie(d, 0.06, -0.07, 0.07)
        }
    }

    override func paintToss(_ g: GraphicsContext, _ kind: Int) {
        let d = Pen(g: g, k: m)
        if kind == 0 { Self.cookie(d, 0, 0, 0.05); return }
        // 꽃 한 송이
        d.l([(0, 0.01), (0.01, 0.09)], .sage, 0.014)
        for i in 0..<5 { let a = Double(i) * TAU / 5; d.e(cos(a) * 0.035, sin(a) * 0.035, 0.026, 0.026, vc(0xf48fb1)) }
        d.e(0, 0, 0.02, 0.02, .mustard)
    }

    // MARK: 장난감 식구들의 생김새(사람이 아니라 장난감이라는 것이 보이게)

    /// 병정 옷: 파란 바지, 흰 어깨띠, 금빛 허리띠 — 허리 아래에는 다리를 이은 나무못
    private static func soldierTrim(_ g: GraphicsContext, _ h: Double) {
        g.fill(hbox(-h * 0.3, -h * 0.2, h * 0.6, h * 0.2), with: .color(vc(0x2f4a7c)))
        for s in [-1.0, 1.0] { g.stroke(hseg(s * h * 0.15, -h * 0.56, -s * h * 0.13, -h * 0.22), with: .color(vc(0xfbf6ea)), style: StrokeStyle(lineWidth: h * 0.04, lineCap: .round)) }
        g.fill(hbox(-h * 0.3, -h * 0.25, h * 0.6, h * 0.055), with: .color(.mustard))
        g.fill(hbox(-h * 0.035, -h * 0.265, h * 0.07, h * 0.085, h * 0.015), with: .color(vc(0xfbf6ea)))
        g.fill(hbox(-h * 0.01, -h * 0.19, h * 0.02, h * 0.19), with: .color(vc(0x1f2a4d, 0.55)))
        for s in [-1.0, 1.0] { g.fill(ellipsePath(s * h * 0.17, -h * 0.14, h * 0.024, h * 0.024), with: .color(vc(0xe8c491))) }
    }
    private static func soldierHat(_ g: GraphicsContext, _ r: Double) {
        g.fill(ellipsePath(0, -r * 2.12, r * 0.2, r * 0.27), with: .color(.coral))
        g.fill(hbox(-r * 0.72, -r * 2.0, r * 1.44, r * 1.3, r * 0.16), with: .color(vc(0x2b2f45)))
        g.fill(hbox(-r * 0.72, -r * 1.02, r * 1.44, r * 0.17), with: .color(.mustard))
        g.fill(ellipsePath(0, -r * 1.42, r * 0.2, r * 0.2), with: .color(.mustard))
        g.fill(hbox(-r * 0.98, -r * 0.8, r * 1.96, r * 0.2, r * 0.1), with: .color(vc(0x1c1f30)))
    }
    /// 나무로 깎은 얼굴: 동그랗게 칠한 볼과 호두까기 턱 이음매
    private static func soldierFace(_ g: GraphicsContext, _ r: Double) {
        for s in [-1.0, 1.0] {
            g.fill(ellipsePath(s * r * 0.62, r * 0.37, r * 0.17, r * 0.17), with: .color(vc(0xe8604a, 0.6)))
            g.stroke(hseg(s * r * 0.4, r * 0.56, s * r * 0.4, r * 0.9), with: .color(vc(0x8a5c36, 0.75)), style: StrokeStyle(lineWidth: max(1, r * 0.07), lineCap: .round))
        }
    }

    /// 발레리나 옷: 진분홍 윗옷, 발밑의 금빛 오르골 받침
    private static func dancerTrim(_ g: GraphicsContext, _ h: Double) {
        g.fill(hbox(-h * 0.3, -h * 0.62, h * 0.6, h * 0.3), with: .color(vc(0xe86f9a)))
        for x in [-0.05, 0.0, 0.05] { g.fill(ellipsePath(h * x, -h * 0.5, h * 0.014, h * 0.014), with: .color(vc(0xfffaf0))) }
        g.fill(hbox(-h * 0.3, -h * 0.06, h * 0.6, h * 0.06), with: .color(.mustard))
        g.fill(hbox(-h * 0.3, -h * 0.06, h * 0.6, h * 0.015), with: .color(vc(0xd9a441)))
    }
    /// 튀튀: 몸 가운데에 걸친 겹치마(머리 중심 기준). 이불 속에서는 그리지 않는다
    private func dancerTutu(_ g: GraphicsContext, _ r: Double) {
        let me = dolls[dancer]
        if me.settled, me.goal.pose == .sleep { return }
        let y = r * 2.25, flare = twirling ? 1.12 + sin(spinA * 2) * 0.06 : 1.0
        g.fill(ellipsePath(0, y + r * 0.14, r * 1.75 * flare, r * 0.4), with: .color(vc(0xf06f9c)))
        g.fill(ellipsePath(0, y, r * 1.6 * flare, r * 0.34), with: .color(vc(0xfbc4d6)))
        for k in 0..<5 {
            let a = Double(k) * TAU / 5 + (twirling ? spinA : 0), x = cos(a) * r * 1.3 * flare
            if sin(a) > -0.2 { g.fill(ellipsePath(x, y + sin(a) * r * 0.16, r * 0.09, r * 0.07), with: .color(vc(0xfffaf0))) }
        }
    }
    /// 올림머리: 돌 때는 머리 뒤에서 옆으로 돌아 나온다
    private func dancerHair(_ g: GraphicsContext, _ r: Double) {
        let bx = twirling ? sin(spinA) * r * 0.6 : 0
        g.fill(ellipsePath(bx, -r * 1.06, r * 0.36, r * 0.32), with: .color(vc(0x7a4a2a)))
        g.fill(hbox(bx - r * 0.22, -r * 0.86, r * 0.44, r * 0.12, r * 0.05), with: .color(vc(0xe86f9a)))
        var c = g
        c.clip(to: ellipsePath(0, 0, r, r))
        c.fill(ellipsePath(0, -r * 0.8, r * 1.1, r * 0.56), with: .color(vc(0x7a4a2a)))
        g.fill(hpoly([(-r * 0.2, -r * 0.5), (0, -r * 0.82), (r * 0.2, -r * 0.5)]), with: .color(.mustard))
    }

    /// 곰 인형 몸: 밝은 배, 기운 헝겊 조각과 바늘땀, 빨간 리본
    private static func bearTrim(_ g: GraphicsContext, _ h: Double) {
        let thread = vc(0x6e4a2e)
        g.fill(ellipsePath(0, -h * 0.2, h * 0.15, h * 0.18), with: .color(vc(0xf0d2a4)))
        for k in 0..<4 { g.fill(hbox(-h * 0.008, -h * (0.07 + 0.075 * Double(k)), h * 0.016, h * 0.045), with: .color(thread.opacity(0.8))) }   // 가운데 봉제선
        g.fill(hbox(h * 0.07, -h * 0.17, h * 0.11, h * 0.11, h * 0.012), with: .color(vc(0x5f8fc4)))
        for (x, y) in [(0.07, -0.17), (0.18, -0.17), (0.07, -0.06), (0.18, -0.06)] {
            g.stroke(hseg(h * (x - 0.015), h * (y - 0.015), h * (x + 0.015), h * (y + 0.015)), with: .color(thread), lineWidth: max(1, h * 0.012))
            g.stroke(hseg(h * (x + 0.015), h * (y - 0.015), h * (x - 0.015), h * (y + 0.015)), with: .color(thread), lineWidth: max(1, h * 0.012))
        }
        for s in [-1.0, 1.0] { g.fill(hpoly([(0, -h * 0.49), (s * h * 0.12, -h * 0.56), (s * h * 0.12, -h * 0.42)]), with: .color(.coral)) }
        g.fill(ellipsePath(0, -h * 0.49, h * 0.03, h * 0.03), with: .color(vc(0xb8452f)))
    }
    private static func bearEars(_ g: GraphicsContext, _ r: Double) {
        for s in [-1.0, 1.0] {
            g.fill(ellipsePath(s * r * 0.74, -r * 0.74, r * 0.38, r * 0.38), with: .color(vc(0xb07840)))
            g.fill(ellipsePath(s * r * 0.74, -r * 0.72, r * 0.2, r * 0.2), with: .color(vc(0xf0d2a4)))
        }
    }
    /// 코와 이마의 바늘땀
    private static func bearFace(_ g: GraphicsContext, _ r: Double) {
        g.fill(ellipsePath(0, r * 0.2, r * 0.16, r * 0.11), with: .color(vc(0x5a3d26)))
        g.stroke(hseg(0, -r * 0.95, 0, -r * 0.48), with: .color(vc(0x6e4a2e, 0.8)), lineWidth: max(1, r * 0.05))
        for k in 0..<3 { let y = -r * (0.86 - 0.16 * Double(k)); g.stroke(hseg(-r * 0.09, y, r * 0.09, y), with: .color(vc(0x6e4a2e, 0.8)), lineWidth: max(1, r * 0.05)) }
    }

    /// 로봇 몸: 가슴판의 깜빡이는 불과 스피커 줄, 양철 이음매와 못
    private func robotTrim(_ g: GraphicsContext, _ h: Double) {
        g.fill(hbox(-h * 0.3, -h * 0.08, h * 0.6, h * 0.08), with: .color(vc(0x5f7f94)))
        for x in [-0.17, 0.0, 0.17] { g.fill(ellipsePath(h * x, -h * 0.04, h * 0.017, h * 0.017), with: .color(vc(0xdfeaf0))) }
        g.fill(hbox(-h * 0.105, -h * 0.47, h * 0.21, h * 0.22, h * 0.025), with: .color(vc(0x3f5568)))
        let on = sin(T * 4) > 0, napping = isAsleep(robot)
        g.fill(ellipsePath(-h * 0.048, -h * 0.41, h * 0.03, h * 0.03), with: .color(on && !napping ? .coral : vc(0x8a4a44)))
        g.fill(ellipsePath(h * 0.048, -h * 0.41, h * 0.03, h * 0.03), with: .color(!on && !napping ? vc(0x8fe06a) : vc(0x5a7a4a)))
        for k in 0..<3 { g.fill(hbox(-h * 0.07, -h * (0.345 - 0.032 * Double(k)), h * 0.14, h * 0.013), with: .color(vc(0xdfeaf0, 0.85))) }
        g.fill(hbox(-h * 0.3, -h * 0.225, h * 0.6, h * 0.012), with: .color(vc(0x5f7f94)))
    }
    private static func robotHead(_ g: GraphicsContext, _ r: Double) {
        for s in [-1.0, 1.0] { g.fill(ellipsePath(s * r * 1.06, r * 0.05, r * 0.15, r * 0.22), with: .color(.coral)) }
        g.fill(hbox(-r * 1.02, -r * 0.98, r * 2.04, r * 1.98, r * 0.24), with: .color(vc(0xaecbd8)))
        g.fill(hbox(-r * 1.02, -r * 0.98, r * 2.04, r * 0.3, r * 0.15), with: .color(vc(0x8fb2c4)))
        for (x, y) in [(-0.8, -0.82), (0.8, -0.82), (-0.8, 0.78), (0.8, 0.78)] { g.fill(ellipsePath(r * x, r * y, r * 0.07, r * 0.07), with: .color(vc(0x5f7f94))) }
    }
    private func robotAntenna(_ g: GraphicsContext, _ r: Double) {
        g.stroke(hseg(0, -r * 0.98, 0, -r * 1.42), with: .color(vc(0x5f7f94)), style: StrokeStyle(lineWidth: max(1.5, r * 0.1), lineCap: .round))
        g.fill(ellipsePath(0, -r * 1.52, r * 0.17, r * 0.17), with: .color(sin(T * 4) > 0 && !isAsleep(robot) ? .mustard : .coral))
    }
    private static func robotFace(_ g: GraphicsContext, _ r: Double) {
        for s in [-1.0, 1.0] { g.stroke(ellipsePath(s * r * 0.38, r * 0.04, r * 0.23, r * 0.25), with: .color(.mustard), lineWidth: max(1, r * 0.08)) }
    }
    /// 옆구리의 태엽 열쇠(머리 중심 기준): 걷는 동안 돌아간다
    private func robotKey(_ g: GraphicsContext, _ r: Double) {
        let y = r * 2.15, k = abs(cos(keyA))
        g.fill(hbox(-r * 1.75, y - r * 0.07, r * 0.95, r * 0.14, r * 0.05), with: .color(vc(0x7d8a96)))
        for s in [-1.0, 1.0] { g.stroke(ellipsePath(-r * 1.95, y + s * r * 0.3 * k, r * 0.22, r * 0.26 * k + r * 0.04), with: .color(.mustard), lineWidth: max(1.5, r * 0.11)) }
    }

    /// 태엽 생쥐(발밑이 원점, 오른쪽을 본다): 바퀴로 굴러다니고 등의 열쇠가 돌아간다
    private static func paintMouse(_ g: GraphicsContext, _ v: HView) {
        let c = v.c, gray = vc(0x9aa0ab), pink = vc(0xf2a6b8)
        var q = g
        if v.act == .tilt { q.rotate(by: .radians(sin(v.actT * 9) * 0.12)) }
        let d = Pen(g: q, k: c), go = v.moving || v.held
        d.l([(-0.75, -0.34), (-1.1, -0.38), (-1.32, -0.66 + (go ? sin(v.t * 20) * 0.06 : 0))], pink, 0.07)
        let k = go || v.act == .tilt ? abs(cos(v.t * 9)) : 1.0
        d.r(-0.22, -1.2, 0.09, 0.4, 0.03, vc(0x7d8a96))
        for s in [-1.0, 1.0] { q.stroke(ellipsePath((-0.175 + s * 0.17 * k) * c, -1.28 * c, (0.14 * k + 0.03) * c, 0.15 * c), with: .color(.mustard), lineWidth: max(1.2, 0.07 * c)) }
        d.e(0, -0.5, 0.85, 0.42, gray); d.p([(0.45, -0.84), (1.15, -0.44), (0.45, -0.14)], gray)
        d.e(0.05, -0.34, 0.6, 0.2, vc(0xc3c8d0))
        for x in [-0.42, 0.42] { d.e(x, -0.15, 0.16, 0.16, vc(0x3f4656)); d.e(x, -0.15, 0.055, 0.055, vc(0xdfeaf0)) }
        d.e(0.28, -0.94, 0.25, 0.27, gray); d.e(0.3, -0.92, 0.15, 0.17, pink)
        d.e(1.13, -0.45, 0.085, 0.085, pink)
        for dy in [-0.06, 0.06] { d.l([(0.95, -0.42), (1.32, -0.44 + dy * 2.2)], vc(0x2f3b55, 0.4), 0.02) }
        if v.asleep {
            var e = Path(); e.addArc(center: CGPoint(x: c * 0.72, y: -c * 0.6), radius: c * 0.07, startAngle: .radians(0.2), endAngle: .radians(.pi - 0.2), clockwise: false)
            q.stroke(e, with: .color(.ink), style: StrokeStyle(lineWidth: 1.2, lineCap: .round))
        } else {
            let big = v.act == .startle ? 1.5 : 1.0
            d.e(0.72, -0.58, 0.065 * big, 0.08 * big, .ink); d.e(0.7, -0.61, 0.02, 0.02, .white)
        }
    }

    // MARK: 마을에 놓이는 그림(문 앞의 식구들. 100×100 칸, 땅은 y≈86)

    static func icon(_ g: GraphicsContext, _ t: Double) {
        let d = Pen(g: g, k: 1), woodC = vc(0xe8c491), brown = vc(0xc48a52), cream = vc(0xf0d2a4), shadow = vc(0x2f3b55, 0.12)
        // 차렷 자세로 문을 지키는 장난감 병정
        let b = abs(sin(t * 2.2)) * 1.5
        d.e(15, 89, 10, 2.2, shadow)
        d.p([(6, 88), (10, 66 - b), (20, 66 - b), (24, 88)], vc(0xd9473c)); d.p([(6.8, 83), (23.2, 83), (24, 88), (6, 88)], vc(0x2f4a7c))
        d.r(7.2, 80.6, 15.6, 2.4, 0, .mustard)
        d.l([(11, 67 - b), (19, 80)], vc(0xfbf6ea), 1.6); d.l([(19, 67 - b), (11, 80)], vc(0xfbf6ea), 1.6)
        d.e(15, 60 - b, 7, 7, woodC)
        d.e(15, 39.6 - b, 1.7, 2.3, .coral); d.r(9.6, 41 - b, 10.8, 13.4, 1.4, vc(0x2b2f45)); d.r(9.6, 50.4 - b, 10.8, 1.6, 0, .mustard); d.r(7.8, 53.6 - b, 14.4, 1.9, 0.9, vc(0x1c1f30))
        for s in [-1.0, 1.0] { d.e(15 + s * 2.6, 59.8 - b, 0.85, 1.1, .ink); d.e(15 + s * 4.3, 62.6 - b, 1.3, 1.3, vc(0xe8604a, 0.6)) }
        d.e(5.6, 73 - b, 2, 2, woodC); d.e(24.4, 73 - b, 2, 2, woodC)
        // 손 흔드는 곰 인형
        let h = abs(sin(t * 2.6 + 1)) * 4
        d.e(84, 89, 10, 2.2, shadow)
        d.p([(75, 88 - h), (79, 68 - h), (89, 68 - h), (93, 88 - h)], brown); d.e(84, 80 - h, 5, 5.6, cream)
        for s in [-1.0, 1.0] { d.e(84 + s * 5.6, 56.4 - h, 3, 3, vc(0xb07840)); d.e(84 + s * 5.6, 56.6 - h, 1.5, 1.5, cream) }
        d.e(84, 62 - h, 7.4, 7.4, brown); d.e(84, 64.8 - h, 3.5, 2.8, cream); d.e(84, 63.6 - h, 1.3, 0.9, .walnut)
        for s in [-1.0, 1.0] { d.e(84 + s * 2.8, 61.2 - h, 0.85, 1.1, .ink); d.p([(84, 69.6 - h), (84 + s * 3.4, 67.8 - h), (84 + s * 3.4, 71.4 - h)], .coral) }
        d.e(73.4, 72 - h + sin(t * 10) * 1.6, 2.2, 2.2, brown); d.e(94.4, 76 - h, 2.2, 2.2, brown)
        // 문 앞을 왔다 갔다 하는 태엽 생쥐
        let mx = 50 + sin(t * 1.2) * 15, dir = cos(t * 1.2) >= 0 ? 1.0 : -1.0
        d.r(mx - dir * 1.6 - 0.45, 86.2, 0.9, 3.4, 0.3, vc(0x7d8a96)); d.e(mx - dir * 1.6, 86, 1.5 * abs(cos(t * 8)) + 0.4, 1.3, .mustard)
        d.e(mx, 92.2, 5, 2.7, vc(0x9aa0ab)); d.e(mx + dir * 2, 89.8, 1.7, 1.8, vc(0x9aa0ab)); d.e(mx + dir * 2.1, 89.9, 0.9, 1, vc(0xf2a6b8))
        d.e(mx + dir * 4.8, 92.6, 1.1, 1.1, vc(0xf2a6b8)); d.e(mx + dir * 3.2, 91.6, 0.55, 0.65, .ink)
        for x in [-2.6, 2.6] { d.e(mx + x, 94.4, 1.2, 1.2, vc(0x3f4656)) }
    }
}
