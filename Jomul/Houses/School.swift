import SwiftUI

// 종탑 학교 — "배움 마당" 마을의 건물 놀이.
// 부엉이 선생님·토끼·여우·곰·두더지 수위(종지기이자 급식 담당)·참새가 아침·낮·저녁·밤을 산다.
// 방: 0 종탑, 1 교실, 2 미술실, 3 급식실, 4 도서실, 5 운동장(왼쪽은 현관, 오른쪽은 마당)
// 확인용: JOMUL_PLAY=school, JOMUL_HOUSE=0…3(때),
//   (곁에 놓기 sticker·clap·hug·snack은 마당이 빈 낮 JOMUL_HOUSE=1에서 본다)
//   JOMUL_HOUSE_STORY=bell|lunch|gym|home|paint|book|board|globe|milk|soup|taste|swing|ball|broom|door|flag|sticker|clap|hug|snack|pet

extension Play {
    static let school = Play(id: "school", name: "종탑 학교", hint: "종이 울리면 학교의 하루가 시작돼요.",
                             make: { SchoolModel() }, icon: SchoolModel.icon)
}

final class SchoolModel: HouseModel {
    // 등장인물과 방 번호
    private let owl = 0, rabbit = 1, fox = 2, bear = 3, mole = 4, bird = 5
    private let belfry = 0, classroom = 1, art = 2, cafeteria = 3, library = 4, yard = 5
    private let kids = [1, 2, 3]
    private let desks = [0.6, 0.75, 0.9], seats = [0.39, 0.56, 0.73, 0.9], mats = [0.46, 0.66, 0.86], frameFx = [0.18, 0.5, 0.82]
    private let swingFx = 0.68, rope = 0.54, porch = 0.34   // 그네 자리, 그넷줄 길이, 현관 너비
    private static let tints: [UInt32] = [0xe8604a, 0xf5c93a, 0x4fa3dc]
    private static let bagTint: [UInt32] = [0xf2a6b8, 0x4fa3dc, 0xf5c93a]

    // 물건들(숫자는 누른 뒤 지난 시간. 9는 가만히 있는 상태)
    private var bellK = 9.0, clockK = 9.0, clockA = 0.0, flagK = 9.0
    private var boardN = 0, boardK = 1.0, chalkAcc = 0.0, globeA = 0.0, globeV = 0.3, deskK = [9.0, 9.0, 9.0]
    private var potK = [9.0, 9.0, 9.0], paintP = -1.0, paintCode = 0, pics = 0, frames = [4, -1, -1], frameK = [9.0, 9.0, 9.0], brushAcc = 0.0
    private var lunchK = 9.0, stirK = 9.0, smell = 0.0, acc = 0.0, bowls = [0, 0, 0, 0], clink = [9.0, 9.0, 9.0, 9.0], milkK = 9.0, milkN = 0, munchAcc = 0.0   // 그릇: 0 빈 그릇, 1 국, 2 빵, 3 우유
    private var bookOut = -1, bookK = 9.0, bookT = 0.0, listener = -1, listenT = 0.0, listenMat = 0, matK = [9.0, 9.0, 9.0]
    private var whistleK = 9.0, swingAmp = 0.0, swingPh = 0.0, seatA = 0.0, ballK = 9.0, bagsOut = false, bagK = 9.0, doorK = 9.0, sweepAcc = 0.0
    private var patrolT = 4.0, patrolN = 0

    // MARK: 등장인물·방·하루

    override func build() {
        let navy = vc(0x2f3b55)
        cast = [
            // 부엉이 선생님: 초록 조끼, 귀깃, 동그란 눈자위, 학사모
            .person(tall: 0.42, voice: 196, HLook(
                robe: 0x4f8a6e, skin: 0xb98a5a,
                trim: { g, h in
                    g.fill(ellipsePath(0, -h * 0.26, h * 0.12, h * 0.2), with: .color(vc(0xf6e6b8)))
                    for y in [-0.34, -0.24, -0.14] { g.fill(ellipsePath(0, h * y, h * 0.035, h * 0.014), with: .color(vc(0xb98a5a))) }
                    g.fill(hbox(-h * 0.25, -h * 0.05, h * 0.5, h * 0.05), with: .color(vc(0x3a6a52)))
                },
                back: { g, r in
                    for s in [-1.0, 1.0] { g.fill(hpoly([(s * r * 0.3, -r * 0.86), (s * r * 1.0, -r * 1.3), (s * r * 0.92, -r * 0.4)]), with: .color(vc(0x8a6238))) }
                },
                top: { g, r in for s in [-1.0, 1.0] { g.fill(ellipsePath(s * r * 0.4, r * 0.03, r * 0.37, r * 0.39), with: .color(vc(0xf6e6b8))) } },
                hat: { g, r in
                    g.fill(hbox(-r * 0.56, -r * 1.06, r * 1.12, r * 0.34, r * 0.08), with: .color(navy))
                    g.fill(hpoly([(-r * 1.15, -r * 1.1), (0, -r * 1.36), (r * 1.15, -r * 1.1), (0, -r * 0.88)]), with: .color(vc(0x3f4c6c)))
                    g.stroke(hseg(0, -r * 1.12, r * 0.86, -r * 1.02), with: .color(.mustard), style: StrokeStyle(lineWidth: r * 0.08, lineCap: .round))
                    g.stroke(hseg(r * 0.86, -r * 1.02, r * 0.86, -r * 0.62), with: .color(.mustard), style: StrokeStyle(lineWidth: r * 0.1, lineCap: .round))
                },
                face: { g, r in g.fill(hpoly([(-r * 0.19, r * 0.14), (r * 0.19, r * 0.14), (0, r * 0.62)]), with: .color(vc(0xf2a03a))) })),
            // 토끼: 분홍 원피스, 긴 귀
            .person(tall: 0.3, voice: 587.33, HLook(
                robe: 0xf2a6b8, skin: 0xece6f4,
                trim: { g, h in
                    g.fill(ellipsePath(0, -h * 0.5, h * 0.13, h * 0.05), with: .color(vc(0xfbf6ea)))
                    g.fill(hbox(-h * 0.25, -h * 0.06, h * 0.5, h * 0.06), with: .color(vc(0xe58aa0)))
                },
                back: { g, r in
                    for s in [-1.0, 1.0] {
                        g.fill(ellipsePath(s * r * 0.42, -r * 1.4, r * 0.25, r * 0.78, s * 0.14), with: .color(vc(0xece6f4)))
                        g.fill(ellipsePath(s * r * 0.42, -r * 1.42, r * 0.11, r * 0.52, s * 0.14), with: .color(vc(0xf2a6b8)))
                    }
                },
                face: { g, r in g.fill(ellipsePath(0, r * 0.2, r * 0.09, r * 0.065), with: .color(vc(0xe58aa0))) })),
            // 여우: 파란 옷에 노란 줄, 뾰족한 귀와 흰 볼
            .person(tall: 0.31, voice: 523.25, HLook(
                robe: 0x4fa3dc, skin: 0xf28a3a,
                trim: { g, h in
                    g.fill(hbox(-h * 0.25, -h * 0.32, h * 0.5, h * 0.07), with: .color(.mustard))
                    g.fill(hbox(-h * 0.25, -h * 0.06, h * 0.5, h * 0.06), with: .color(navy))
                },
                back: { g, r in
                    for s in [-1.0, 1.0] {
                        g.fill(hpoly([(s * r * 0.3, -r * 0.8), (s * r * 0.98, -r * 1.5), (s * r * 1.0, -r * 0.4)]), with: .color(vc(0xf28a3a)))
                        g.fill(hpoly([(s * r * 0.8, -r * 1.28), (s * r * 0.98, -r * 1.5), (s * r * 0.99, -r * 1.12)]), with: .color(vc(0x5a3d26)))
                    }
                },
                top: { g, r in
                    var c = g; c.clip(to: ellipsePath(0, 0, r, r))
                    for s in [-1.0, 1.0] { c.fill(ellipsePath(s * r * 0.62, r * 0.66, r * 0.6, r * 0.5), with: .color(vc(0xfbf6ea))) }
                },
                face: { g, r in g.fill(ellipsePath(0, r * 0.18, r * 0.1, r * 0.075), with: .color(.ink)) })),
            // 곰: 노란 멜빵바지, 둥근 귀와 밝은 주둥이
            .person(tall: 0.33, voice: 392, HLook(
                robe: 0xf5c93a, skin: 0xa9744a,
                trim: { g, h in
                    g.fill(hbox(-h * 0.09, -h * 0.34, h * 0.18, h * 0.13, h * 0.03), with: .color(vc(0xe0a52a)))
                    for s in [-1.0, 1.0] { g.fill(hbox(s * h * 0.09 - h * 0.015, -h * 0.56, h * 0.03, h * 0.24), with: .color(vc(0xe0a52a))) }
                },
                back: { g, r in
                    for s in [-1.0, 1.0] {
                        g.fill(ellipsePath(s * r * 0.74, -r * 0.72, r * 0.36, r * 0.36), with: .color(vc(0xa9744a)))
                        g.fill(ellipsePath(s * r * 0.74, -r * 0.72, r * 0.19, r * 0.19), with: .color(vc(0xd9a878)))
                    }
                },
                top: { g, r in g.fill(ellipsePath(0, r * 0.34, r * 0.44, r * 0.34), with: .color(vc(0xe2bb8c))) },
                face: { g, r in g.fill(ellipsePath(0, r * 0.16, r * 0.12, r * 0.085), with: .color(.ink)) })),
            // 두더지 수위: 남색 멜빵 작업복, 등 달린 노란 안전모, 분홍 코
            .person(tall: 0.27, voice: 261.63, HLook(
                robe: 0x3f5f8f, skin: 0x9a95a6,
                trim: { g, h in
                    g.fill(hbox(-h * 0.1, -h * 0.46, h * 0.2, h * 0.3, h * 0.03), with: .color(vc(0x6f96c8)))
                    for s in [-1.0, 1.0] { g.fill(ellipsePath(s * h * 0.07, -h * 0.42, h * 0.022, h * 0.022), with: .color(.mustard)) }
                },
                hat: { g, r in
                    var c = g; c.clip(to: hbox(-r * 2, -r * 2, r * 4, r * 1.56))
                    c.fill(ellipsePath(0, -r * 0.5, r * 1.02, r * 0.72), with: .color(.mustard))
                    g.fill(hbox(-r * 1.14, -r * 0.56, r * 2.28, r * 0.2, r * 0.1), with: .color(vc(0xe0b02a)))
                    g.fill(ellipsePath(0, -r * 0.88, r * 0.2, r * 0.2), with: .color(vc(0xfffbe6)))
                },
                face: { g, r in
                    g.fill(ellipsePath(0, r * 0.16, r * 0.2, r * 0.15), with: .color(vc(0xf2a6b8)))
                    for s in [-1.0, 1.0] { g.stroke(hseg(s * r * 0.3, r * 0.2, s * r * 0.7, r * 0.12), with: .color(vc(0x2f3b55, 0.5)), lineWidth: max(1, r * 0.05)) }
                })),
            // 종탑에 사는 참새
            .animal(size: 0.1, speed: 1.7, flies: true,
                    say: { S.glass(1568, 0.3); DispatchQueue.main.asyncAfter(deadline: .now() + 0.14) { S.glass(1975.5, 0.28) } }, paint: SchoolModel.paintBird),
        ]
        rooms = [
            // 0 종탑: 하늘이 보이는 아치 창에 큰 종. 왼쪽 벽에 시계
            HRoom(wall: 0xd6e6ee, spots: [HSpot(0.36, .busy(0)), HSpot(0.8, lift: 0.38, only: [bird]), HSpot(0.8, .sleep, lift: 0.38, only: [bird]), HSpot(0.16, .nap)]),
            // 1 교실: 칠판, 지구본, 책상 셋. 창턱은 참새 자리
            HRoom(wall: 0xf6ecd0, window: 0.68, lamp: 0.84, lampTint: .sage,
                  spots: [HSpot(0.36, .busy(1))] + desks.map { HSpot($0, .eat) } + [HSpot(0.68, lift: 0.6, only: [bird])]),
            // 2 미술실: 이젤, 물감 통, 벽의 액자
            HRoom(wall: 0xf7dfe4, lamp: 0.34, lampTint: .plum, spots: [HSpot(0.56, .busy(2))]),
            // 3 급식실: 국솥과 종, 긴 식탁
            HRoom(wall: 0xfde6c8, window: 0.87, lamp: 0.4, lampTint: .mustard, spots: [HSpot(0.2, .busy(3))] + seats.map { HSpot($0, .eat) }),
            // 4 도서실: 읽어 주는 의자, 책꽂이, 낮잠 깔개 셋
            HRoom(wall: 0xdfe8d0, window: 0.16, lamp: 0.3, lampTint: .sky, spots: [HSpot(0.16, .sit, lift: 0.14)] + mats.map { HSpot($0, .sleep, lift: 0.1) }),
            // 5 운동장: 왼쪽은 현관(문·가방걸이·호루라기), 오른쪽은 그네와 공이 있는 마당
            HRoom(wall: nil, shade: 0...porch, walk: 0.05...0.95,
                  spots: [HSpot(swingFx, .sit, lift: 0.18), HSpot(0.86, .busy(5)), HSpot(swingFx, lift: 0.74, only: [bird])]),
        ]
        // 세로: 종탑과 미술실이 맨 위, 넓은 교실, 도서실과 급식실, 맨 아래 운동장. 가로: 왼쪽 종탑 옆으로 교실과 미술실
        layTall = HLayout(grid: [[0, 2], [1, 1], [4, 3], [5, 5]], shaft: 1, top: 0.2, bottom: 0.93)
        layWide = HLayout(grid: [[0, 1, 2], [4, 3, 5]], shaft: 1, side: 0.1, top: 0.27, bottom: 0.9)
        plan = [
            // 아침: 선생님은 칠판을 준비하고, 아이들은 마당에서 놀고, 두더지는 마당을 쓴다
            [.spot(classroom, 0), .spot(yard, 0), .spot(yard, 1), .at(yard, 0.22), .at(yard, 0.4, .busy(6)), .spot(belfry, 1)],
            // 낮: 수업 시간. 두더지는 급식실에서 국을 끓인다
            [.spot(classroom, 0), .spot(classroom, 1), .spot(classroom, 2), .spot(classroom, 3), .spot(cafeteria, 0), .spot(classroom, 4)],
            // 저녁: 선생님은 책을 읽고, 토끼는 그림, 여우는 공놀이, 곰은 간식, 두더지는 저녁 종 앞에
            [.spot(library, 0), .spot(art, 0), .spot(yard, 1), .spot(cafeteria, 4), .spot(belfry, 0), .spot(yard, 2)],
            // 밤: 아이들은 도서실 깔개에서 자고 선생님은 종탑에서 존다. 두더지만 등불을 들고 돈다
            [.spot(belfry, 3), .spot(library, 1), .spot(library, 2), .spot(library, 3), .at(yard, 0.2), .spot(belfry, 2)],
        ]
        pairs = kids.map { k in HPair(owl, k) { [unowned self] a, b in sticker(a, b) } }                    // 선생님과 학생: 칭찬 별
        pairs += [
            HPair(rabbit, fox, snug: 0.36) { [unowned self] a, b in dance(a, b, [5, 7, 5, 7, 8, 9, 8]) },    // 토끼와 여우: 손뼉 놀이
            HPair(bear, rabbit) { [unowned self] a, b in hug(a, b) },                                       // 곰과 친구: 꼭 안아 준다
            HPair(bear, fox) { [unowned self] a, b in hug(a, b) },
            HPair(mole, nil) { [unowned self] a, b in                                                        // 두더지와 누구든: 빵을 건넨다
                guard cast[dolls[b].kind].isPerson else { pet(b, a); return }
                give(a, b, 2) { [unowned self] in fed(b) }
            },
            HPair(bird, nil) { [unowned self] a, b in pet(a, b) },                                          // 참새와 누구든
        ]
    }

    override func phaseChanged() {
        bowls = phase == 2 ? [0, 0, 0, 2] : [0, 0, 0, 0]
        listener = -1; bookOut = -1; bagsOut = false; smell = 0
        patrolT = 4; patrolN = 0
        if phase == 2, paintP < 0 { startPicture(pics % 3) }   // 저녁의 토끼는 혼자서도 한 장 그린다
    }
    override var busyNow: Bool { (paintP >= 0 && paintP < 1 && painter != nil) || listener >= 0 || boardK < 1 }

    // MARK: 이야기

    /// 큰 종: 두더지가 줄을 당기고, 모두 교실 책상에 앉아 수업이 시작된다. 선생님이 칠판에 도형을 그리면 학생들이 손을 든다
    private func ringBell() {
        bellK = 0; Haptic.buzz(9)
        notes([659.25, 523.25, 587.33, 392], gap: 0.34) { S.bell($0, 0.5) }
        let p = at(belfry, 0.6, up: 0.72)
        tune(p.x, p.y)
        if here(bird, belfry) { play(bird, .startle); hop(bird) }
        guard !telling("class") else { return }
        begin(HTale(id: "class", room: classroom,
                    places: [mole: .spot(belfry, 0), owl: .spot(classroom, 0), rabbit: .spot(classroom, 1), fox: .spot(classroom, 2), bear: .spot(classroom, 3), bird: .spot(classroom, 4)],
                    lead: mole, sleepy: true, beats: [
            HBeat(.there(mole, 5)) { [unowned self] in     // 두더지가 줄을 당긴다
                guard here(mole, belfry) else { return }
                bellK = 0; hop(mole); Haptic.buzz(6)
                notes([659.25, 523.25], gap: 0.3) { S.bell($0, 0.45) }
            },
            HBeat(.gathered(10)) { [unowned self] in       // 다 앉았다: 안녕하세요
                for i in present(classroom) { hop(i, delay: Double(i) * 0.07) }
                S.boing(523.25, 0.4)
            },
            HBeat(.after(1.2)) { [unowned self] in draw() },
            HBeat(.after(4)) { [unowned self] in answer() },
            HBeat(.after(1.8)) { [unowned self] in draw() },
            HBeat(.after(4)) { [unowned self] in answer() },
            HBeat(.after(2.2)) {},
        ]))
        for i in kids { dolls[i].still = true }   // 수업 중에는 연필을 내려놓고 듣는다
    }
    /// 칠판에 새 도형을 그리기 시작한다(다 그려지면 step이 손을 들게 한다)
    private func draw() { boardN += 1; boardK = 0; S.tick(2) }
    private func raiseHands() {
        for i in kids where here(i, classroom) && !isAsleep(i) { play(i, .cheer); hop(i, delay: Double(i) * 0.08) }
        S.pop(); Haptic.buzz(5)
    }
    /// 한 학생이 맞히고 선생님이 기뻐한다
    private func answer() {
        let who = kids[boardN % 3]
        if here(who, classroom) { hop(who); say(who); let p = above(who); stars(p.x, p.y, 5) }
        if here(owl, classroom) { play(owl, .cheer) }
        notes([PENTA[5], PENTA[7], PENTA[9]], gap: 0.09) { S.glass($0, 0.45) }
    }
    /// 칠판: 선생님이 와서 도형을 하나 그린다
    private func tapBoard() {
        Haptic.buzz(4)
        guard !telling("class") else { S.tick(2); return }
        if here(owl, classroom), dolls[owl].goal.spot == 0 { draw(); hop(owl); stay(owl, 6); return }
        S.tick(2)
        send(owl, .spot(classroom, 0), stay: 7, pace: 1.3, then: { [unowned self] in draw() })
    }

    /// 급식 종: 두더지가 종을 흔들고 국을 떠 주면 모두 급식실 식탁에 모여 먹는다(참새도 창턱에 온다)
    private func ringLunch() {
        lunchK = 0; S.bell(1760, 0.45); Haptic.buzz(8)
        let p = potPoint
        emit(.note, p.x + 8, p.y - m * 0.3, vx: 16, vy: -36, life: 1.1, size: 3.5)
        guard !telling("lunch") else { return }
        bowls = [0, 0, 0, 0]
        begin(HTale(id: "lunch", room: cafeteria,
                    places: [mole: .spot(cafeteria, 0), owl: .spot(cafeteria, 1), rabbit: .spot(cafeteria, 2), fox: .spot(cafeteria, 3), bear: .spot(cafeteria, 4), bird: .at(cafeteria, 0.87, lift: 0.6)],
                    lead: mole, sleepy: true, beats: [
            HBeat(.there(mole, 6)) { [unowned self] in     // 종 앞에 닿아 흔든다
                guard here(mole, cafeteria) else { return }
                lunchK = 0; play(mole, .ring); hop(mole); Haptic.buzz(6)
                notes([1760, 1760, 1760], gap: 0.16) { S.bell($0, 0.4) }
            },
            HBeat(.gathered(10)) { [unowned self] in stirK = 0; S.squish(0.5) },   // 다 앉았다: 국을 젓는다
            HBeat(.after(0.6)) { [unowned self] in serve(0) },
            HBeat(.after(0.35)) { [unowned self] in serve(1) },
            HBeat(.after(0.35)) { [unowned self] in serve(2) },
            HBeat(.after(0.35)) { [unowned self] in serve(3) },
            HBeat(.after(1)) { [unowned self] in           // 잘 먹겠습니다
                for i in dolls.indices { dolls[i].still = false }
                notes([PENTA[5], PENTA[7], PENTA[8]], gap: 0.1) { S.glass($0, 0.4) }
            },
            HBeat(.after(2.5)) { [unowned self] in         // 참새가 조르고, 두더지가 빵 부스러기를 던져 준다
                guard here(bird, cafeteria) else { return }
                hop(bird); say(bird)
                toss(2, from: potPoint, toDoll: bird, dur: 0.8) { [unowned self] in fed(bird) }
            },
            HBeat(.after(5.5)) { [unowned self] in         // 다 먹었다
                for d in dolls where d.settled && d.goal.room == cafeteria && d.goal.pose == .eat {
                    if let s = d.goal.spot, s >= 1 { bowls[s - 1] = 0; clink[s - 1] = 0 }
                }
                for i in present(cafeteria) { hop(i, delay: Double(i) * 0.05) }
                S.boing(523.25, 0.4); S.glass(PENTA[9], 0.4)
            },
        ]))
        for i in [owl] + kids { dolls[i].still = true }   // 국이 다 놓일 때까지 수저를 들지 않는다
    }
    private func serve(_ k: Int) {
        S.drop(PENTA[4 + k], 0.4)
        toss(0, from: potPoint, to: at(cafeteria, seats[k], up: 0.36), dur: 0.5, spin: 0) { [unowned self] in
            bowls[k] = 1; clink[k] = 0; S.glass(PENTA[5 + k], 0.5); Haptic.buzz(4)
        }
    }
    private func fed(_ i: Int) {
        hop(i); play(i, .munch); Haptic.buzz(4)
        let p = above(i)
        hearts(p.x, p.y, 1)
    }

    /// 호루라기: 두더지가 삑 불면 모두 운동장에 줄을 서서 체조를 한다
    private func blowWhistle() {
        whistleK = 0; Haptic.buzz(8)
        notes([2093, 2093], gap: 0.2) { S.glass($0, 0.4) }
        guard !telling("gym") else { return }
        let all: (HAct) -> Void = { [unowned self] a in for i in present(yard) where cast[i].isPerson { play(i, a) } }
        begin(HTale(id: "gym", room: yard,
                    places: [mole: .at(yard, 0.38), owl: .at(yard, 0.47), rabbit: .at(yard, 0.6), fox: .at(yard, 0.72), bear: .at(yard, 0.84), bird: .spot(yard, 2)],
                    pace: 1.25, lead: mole, sleepy: true, beats: [
            HBeat(.there(mole, 6)) { [unowned self] in     // 앞에 서서 한 번 더 분다
                guard here(mole, yard) else { return }
                whistleK = 0; play(mole, .ring); hop(mole)
                notes([2093, 2093, 2093], gap: 0.18) { S.glass($0, 0.4) }
            },
            HBeat(.gathered(11)) { all(.stretch); S.boing(261.63, 0.4) },                      // 하나: 쭉 편다
            HBeat(.after(1.3)) { [unowned self] in                                             // 둘: 만세
                all(.cheer); S.boing(329.63, 0.4)
                for i in present(yard) { hop(i) }
            },
            HBeat(.after(1.5)) { all(.stretch); S.boing(392, 0.4) },                           // 셋
            HBeat(.after(1.3)) { [unowned self] in                                             // 넷: 흔들흔들
                all(.dance)
                notes([5, 7, 8, 7, 5, 7, 9].map { PENTA[$0] }, gap: 0.26) { S.pluck($0, 0.45) }
                let p = at(yard, 0.6, up: 0.6); tune(p.x, p.y)
            },
            HBeat(.after(3.3)) { [unowned self] in                                             // 끝: 차례로 폴짝
                for i in present(yard) { hop(i, delay: Double(i) * 0.12); play(i, .cheer) }
                let p = at(yard, 0.66, up: 0.6); stars(p.x, p.y, 6)
                notes([PENTA[5], PENTA[7], PENTA[9]], gap: 0.08) { S.glass($0, 0.45) }; Haptic.buzz(6)
            },
            HBeat(.after(1.8)) {},
        ]))
    }

    /// 벽시계(하교 종): 아이들이 현관 앞에 모여 가방을 메고 선생님께 인사한다
    private func strikeClock() {
        clockK = 0; Haptic.buzz(8)
        notes([392, 329.63, 261.63], gap: 0.4) { S.bell($0, 0.5) }
        guard !telling("home") else { return }
        begin(HTale(id: "home", room: yard,
                    places: [owl: .at(yard, 0.14), rabbit: .at(yard, 0.44), fox: .at(yard, 0.58), bear: .at(yard, 0.72), mole: .at(yard, 0.9), bird: .spot(yard, 2)],
                    sleepy: true, beats: [
            HBeat(.gathered(12)) { [unowned self] in       // 가방이 걸이에서 날아와 손에 들린다
                bagsOut = true; bagK = 0; S.pop()
                for (k, i) in kids.enumerated() where here(i, yard) {
                    toss(5 + k, from: hook(k), toDoll: i, dur: 0.6, spin: 0) { [unowned self] in
                        if free(i) { dolls[i].prop = 3 + k }
                        hop(i)
                    }
                }
            },
            HBeat(.after(1.4)) { [unowned self] in         // 안녕히 계세요
                for (k, i) in kids.enumerated() where here(i, yard) { hop(i, delay: Double(k) * 0.18); dolls[i].face = -1 }
                notes(kids.map { cast[$0].voice }, gap: 0.18) { S.boing($0, 0.4) }
            },
            HBeat(.after(1.5)) { [unowned self] in         // 선생님과 두더지가 손을 흔든다
                for i in [owl, mole] where here(i, yard) { play(i, .cheer); hop(i) }
                let p = above(owl); hearts(p.x, p.y, 3)
                say(owl)
            },
            HBeat(.after(1.5)) { [unowned self] in
                for i in present(yard) { hop(i, delay: Double(i) * 0.06) }
                notes([PENTA[7], PENTA[5], PENTA[4], PENTA[2]], gap: 0.14) { S.glass($0, 0.45) }
            },
            HBeat(.after(2.4)) {},
        ]))
    }

    /// 물감 통: 한 학생이 이젤로 와서 그 색으로 그림을 그리고, 다 그리면 벽 액자에 걸린다
    private func tapPaint(_ c: Int) {
        potK[c] = 0; S.drop(PENTA[3 + c * 2], 0.45); Haptic.buzz(5)
        let e = at(art, 0.86, up: 0.36)
        for _ in 0..<3 { emit(.drop, e.x + (Double(c) - 1) * m * 0.09, e.y, vx: Double.random(in: -30...30), vy: Double.random(in: -150 ... -90), life: 0.5, size: 2) }
        if paintP < 0 { startPicture(c) } else if paintP < 0.4 { paintCode = paintCode / 3 * 3 + c }
        if let who = painter { hop(who); stay(who, 8); return }
        guard !dolls.contains(where: { $0.goal.room == art && $0.goal.spot == 0 }) else { return }
        let order = (0..<3).map { kids[($0 + pics) % 3] }
        for wake in [false, true] {
            for k in order where dolls[k].errand <= 0 && (wake || !isAsleep(k)) {
                if send(k, .spot(art, 0), stay: 9, pace: 1.5, then: { [unowned self] in hop(k); say(k) }) { return }
            }
        }
    }
    private func startPicture(_ c: Int) { paintP = 0; paintCode = (pics % 4) * 3 + c; pics += 1 }
    /// 이젤 앞에서 붓을 든 인형
    private var painter: Int? { dolls.indices.first { cast[$0].isPerson && here($0, art) && dolls[$0].goal.spot == 0 } }
    private func hangPicture(_ who: Int) {
        let code = paintCode, slot = frames.firstIndex(of: -1) ?? (pics % 3)
        paintP = -1
        play(who, .cheer); hop(who); S.pop(); Haptic.buzz(6)
        toss(20 + code, from: easelPoint, to: at(art, frameFx[slot], up: 0.76), dur: 0.8, spin: 0) { [unowned self] in
            frames[slot] = code; frameK[slot] = 0
            S.glass(PENTA[6 + slot], 0.5)
            let p = at(art, frameFx[slot], up: 0.76); stars(p.x, p.y, 5)
        }
    }

    /// 책꽂이의 책: 선생님이 의자에 앉아 읽어 주고, 한 학생이 깔개에 앉아 듣다가 스르르 잠든다
    private func pullBook(_ i: Int) {
        bookK = 0; S.wood(PENTA[2 + i], 0.45); Haptic.buzz(5)
        if bookOut >= 0 {   // 벌써 읽는 중
            if here(owl, library) { hop(owl); stay(owl, 8); bookT = max(bookT, 8) }
            return
        }
        bookOut = i; bookT = 30
        let from = bookPoint(i)
        let read: () -> Void = { [unowned self] in
            bookT = 14
            toss(4, from: from, toDoll: owl, dur: 0.6) { [unowned self] in
                hop(owl); say(owl)
                let p = above(owl); tune(p.x, p.y, 2)
            }
        }
        if here(owl, library), dolls[owl].goal.spot == 0 { stay(owl, 14); read() }
        else if !send(owl, .spot(library, 0), stay: 14, pace: 1.3, then: read) { bookOut = -1; return }
        // 들으러 오는 학생
        guard listener < 0, let mat = (0..<3).first(where: { s in !dolls.contains { $0.goal.room == library && $0.goal.spot == s + 1 } }) else { return }
        for k in [bear, rabbit, fox] where dolls[k].errand <= 0 && !isAsleep(k) && dolls[k].goal.room != library {
            if send(k, .at(library, mats[mat], .sit, lift: 0.1), stay: 14, pace: 1.3, wait: 0.8, then: { [unowned self] in
                hop(k); listener = k; listenT = 5; listenMat = mat
            }) { break }
        }
    }

    /// 지구본: 빙그르르 돌면 여우가 달려와 들여다본다
    private func spinGlobe() {
        globeV = 16; S.tick(4); S.wood(PENTA[6], 0.4); Haptic.buzz(5)
        if here(fox, classroom), abs(dolls[fox].goal.fx - 0.45) < 0.01 { stay(fox, 5); hop(fox); return }
        send(fox, .at(classroom, 0.45), stay: 5, pace: 1.6, then: { [unowned self] in
            hop(fox); play(fox, .look); say(fox)
            let p = at(classroom, 0.42, up: 0.78); stars(p.x, p.y, 4)
        })
    }

    /// 우유: 두더지가 와서 우유를 한 학생에게 던져 준다
    private func tapMilk() {
        milkK = 0; S.glass(PENTA[7], 0.4); Haptic.buzz(5)
        let pour: () -> Void = { [unowned self] in
            hop(mole)
            let order = (0..<3).map { kids[($0 + milkN) % 3] }
            milkN += 1
            let who = order.first { !isAsleep($0) && dolls[$0].held == nil && !dolls[$0].falling } ?? owl
            toss(1, from: at(cafeteria, 0.62, up: 0.72), toDoll: who, dur: 0.8, spin: 0) { [unowned self] in fed(who) }
        }
        if here(mole, cafeteria), dolls[mole].goal.spot == 0 { stay(mole, 4); pour(); return }
        send(mole, .spot(cafeteria, 0), stay: 5, pace: 1.4, then: pour)
    }

    /// 국솥: 두더지가 와서 젓고, 냄새를 맡은 곰과 참새가 기웃거린다. 한 번 더 누르면 곁에 선 식구가 빵을 얻어먹는다
    private func tapSoup() {
        stirK = 0; S.squish(0.5); Haptic.buzz(6)
        let p = potPoint
        for _ in 0..<3 { emit(.steam, p.x + Double.random(in: -0.05...0.05) * m, p.y - m * 0.04, vx: Double.random(in: -8...8), vy: -30, life: 1.2, size: m * 0.03) }
        if let e = [bear, rabbit, fox, owl, bird].first(where: { here($0, cafeteria) && dolls[$0].goal.pose == .stand && dolls[$0].act != .munch }) {
            toss(2, from: p, toDoll: e) { [unowned self] in fed(e) }
            stay(e, 4.5); S.pop()
            return
        }
        if !(dolls[mole].goal.room == cafeteria && dolls[mole].goal.spot == 0) { send(mole, .spot(cafeteria, 0), stay: 9, pace: 1.3) } else { stay(mole, 9) }
        smell = 4
        send(bear, .at(cafeteria, 0.31), stay: 7, pace: 1.4, wait: 1.4, then: { [unowned self] in play(bear, .look); say(bear) })
        if send(bird, .at(cafeteria, 0.87, lift: 0.6), stay: 7, wait: 0.8, then: { [unowned self] in hop(bird); say(bird) }) { play(bird, .startle) }
    }

    /// 그네: 밀면 타고 있던 식구가 신나 하고, 비어 있으면 한 학생이 달려와 탄다
    private func pushSwing() {
        swingAmp = max(swingAmp, 0.36); S.wood(PENTA[1], 0.4); S.tick(1); Haptic.buzz(5)
        if let r = rider { play(r, .cheer); say(r); stay(r, 8); return }
        guard !dolls.contains(where: { $0.goal.room == yard && $0.goal.spot == 0 }) else { return }
        for k in [rabbit, bear, fox] where dolls[k].errand <= 0 && !isAsleep(k) {
            if send(k, .spot(yard, 0), stay: 10, pace: 1.6, then: { [unowned self] in swingAmp = 0.36; say(k); play(k, .cheer) }) { break }
        }
    }
    private var rider: Int? { dolls.indices.first { dolls[$0].settled && dolls[$0].goal.room == yard && dolls[$0].goal.spot == 0 } }

    /// 공: 통통 튀기면 한 학생이 달려와 공놀이를 한다
    private func kickBall() {
        ballK = 0; S.boing(PENTA[4], 0.4); Haptic.buzz(5)
        if let i = dolls.indices.first(where: { dolls[$0].goal.room == yard && dolls[$0].goal.spot == 1 }) { hop(i); stay(i, 7); return }
        for k in [fox, bear, rabbit] where dolls[k].errand <= 0 && !isAsleep(k) {
            if send(k, .spot(yard, 1), stay: 9, pace: 1.6, then: { [unowned self] in hop(k); say(k) }) { break }
        }
    }

    /// 빗자루: 두더지가 와서 마당을 쓴다
    private func tapBroom() {
        S.wood(PENTA[0], 0.4); Haptic.buzz(4)
        if here(mole, yard), dolls[mole].goal.pose == .busy(6) { hop(mole); stay(mole, 6); S.squish(0.3); return }
        send(mole, .at(yard, 0.4, .busy(6)), stay: 7, pace: 1.3, then: { [unowned self] in hop(mole); S.squish(0.3) })
    }

    /// 현관문: 똑똑 두드리면 선생님이 마중 나와 손을 흔든다
    private func knockDoor() {
        doorK = 0; S.knock(.wood, 0.4); Haptic.buzz(5)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) { S.knock(.wood, 0.3) }
        if here(owl, yard), dolls[owl].errand > 0 { stay(owl, 4); hop(owl); return }
        send(owl, .at(yard, 0.16), stay: 4.5, pace: 1.4, wait: 0.4, then: { [unowned self] in
            doorK = 0; play(owl, .cheer); hop(owl); say(owl)
            let p = above(owl); hearts(p.x, p.y, 2)
        })
    }

    /// 지붕 깃발: 펄럭이면 놀란 참새가 그네 위까지 한 바퀴 날아갔다 온다
    private func waveFlag() {
        flagK = 0; S.tick(3); S.wood(PENTA[8], 0.4); Haptic.buzz(5)
        if send(bird, .spot(yard, 2), stay: 3.5, pace: 1.3, wait: 0.2, then: { [unowned self] in hop(bird); say(bird) }) { play(bird, .startle); hop(bird) }
    }

    /// 선생님이 학생에게 칭찬 별을 건넨다
    private func sticker(_ a: Int, _ b: Int) {
        give(a, b, 3) { [unowned self] in
            hop(b); play(b, .cheer)
            let p = above(b); stars(p.x, p.y, 5); S.glass(PENTA[8], 0.5)
        }
    }

    // MARK: 누르기

    override func tap(_ room: Int, _ p: HTap) {
        switch room {
        case belfry:
            if p.wall(0.16, 0.26, r: 0.17) { strikeClock() }
            else if p.hit(0.6, up: 0.6, r: 0.3) || abs(p.lx - (p.w * 0.36 + m * 0.12)) < max(m * 0.1, 22) { ringBell() }
        case classroom:
            if p.wall(0.42, 0.3, r: 0.15) { spinGlobe() }
            else if p.band(0.03, 0.33, up: 0.4, 0.88) { tapBoard() }
            else if p.up < m * 0.46, let i = desks.indices.min(by: { abs(desks[$0] * p.w - p.lx) < abs(desks[$1] * p.w - p.lx) }), abs(desks[i] * p.w - p.lx) < max(m * 0.16, 22) {
                deskK[i] = 0; S.wood(PENTA[4 + i], 0.4); Haptic.buzz(4)   // 책상을 톡: 그 자리 학생이 대답한다
                for j in present(classroom) where dolls[j].goal.spot == i + 1 { hop(j); say(j, 0.35) }
            }
        case art:
            let px = p.w * 0.86
            if hypot(p.lx - px, p.up - m * 0.3) < max(m * 0.2, 28) { tapPaint(clamp(Int(((p.lx - px) / (m * 0.09)).rounded()) + 1, 0, 2)) }
            else if p.ly < p.h * 0.42, let i = frameFx.indices.min(by: { abs(frameFx[$0] * p.w - p.lx) < abs(frameFx[$1] * p.w - p.lx) }), abs(frameFx[i] * p.w - p.lx) < max(m * 0.14, 24) {
                frameK[i] = 0; S.glass(PENTA[3 + i * 2], 0.4); Haptic.buzz(4)
            } else if hypot(p.x - easelPoint.x, p.y - easelPoint.y) < max(m * 0.22, 28) { S.knock(.wood, 0.3); Haptic.buzz(3) }
        case cafeteria:
            let px = p.w * 0.2 - m * 0.15
            if hypot(p.lx - px, p.up - m * 0.68) < max(m * 0.15, 24) { ringLunch() }
            else if hypot(p.lx - px, p.up - m * 0.3) < max(m * 0.17, 26) { tapSoup() }
            else if p.wall(0.62, 0.3, r: 0.17) { tapMilk() }
            else if p.up > m * 0.2, p.up < m * 0.46, let i = seats.indices.min(by: { abs(seats[$0] * p.w - p.lx) < abs(seats[$1] * p.w - p.lx) }), abs(seats[i] * p.w - p.lx) < m * 0.14 {
                bowls[i] = (bowls[i] + 1) % 4; clink[i] = 0
                S.glass(PENTA[5 + i], 0.5); Haptic.buzz(4)
                for j in present(cafeteria) where bowls[i] != 0 && dolls[j].goal.spot == i + 1 { hop(j); S.crunch(0.2) }
            }
        case library:
            if p.band(0.36, 0.96, up: 0.5, 0.84) { pullBook(clamp(Int((p.lx / p.w - 0.38) / 0.56 * 6), 0, 5)) }
            else if p.up < m * 0.2, p.lx > p.w * 0.34 {      // 폭신한 깔개
                let i = mats.indices.min(by: { abs(mats[$0] * p.w - p.lx) < abs(mats[$1] * p.w - p.lx) }) ?? 0
                matK[i] = 0; S.squish(0.4); Haptic.buzz(3)
            } else if p.hit(0.16, up: 0.25, r: 0.18) { S.squish(0.3); Haptic.buzz(3) }
        default:
            let wx = p.w * porch + m * 0.08, bx = p.w * 0.86 + m * 0.16
            if hypot(p.lx - wx, p.up - m * 0.46) < max(m * 0.15, 24) { blowWhistle() }
            else if abs(p.lx - (p.w * porch - m * 0.1)) < max(m * 0.1, 20), p.up < m * 0.4 { tapBroom() }
            else if hypot(p.lx - m * 0.15, p.up - m * 0.28) < max(m * 0.2, 28) { knockDoor() }
            else if hypot(p.lx - (p.w * porch - m * 0.21), p.up - m * 0.42) < max(m * 0.16, 24) { bagK = 0; notes([PENTA[4], PENTA[6], PENTA[8]], gap: 0.07) { S.pluck($0, 0.35) }; Haptic.buzz(4) }
            else if p.hit(swingFx, up: 0.34, r: 0.3) { pushSwing() }
            else if abs(p.lx - bx) < max(m * 0.2, 28), p.up < m * 0.5 { kickBall() }
            else if p.lx > p.w * porch { S.knock(.cork, 0.3); Haptic.buzz(3) }
        }
    }
    override func tapOutside(_ x: Double, _ y: Double) -> Bool {
        let v = roofTip
        if hypot(x - v.x - m * 0.08, y - (v.y - m * 0.08)) < max(m * 0.26, 30) { waveFlag(); return true }
        return false
    }

    /// (확인용) JOMUL_HOUSE_STORY=<이름>: 시작 2초 뒤 손 없이 벌어진다
    override func demo(_ name: String) -> [(Double, () -> Void)] {
        func go(_ f: @escaping (SchoolModel) -> Void) -> () -> Void { { [unowned self] in f(self) } }
        switch name {
        case "bell": return [(2, go { $0.ringBell() })]
        case "lunch": return [(2, go { $0.ringLunch() })]
        case "gym": return [(2, go { $0.blowWhistle() })]
        case "home": return [(2, go { $0.strikeClock() })]
        case "paint": return [(2, go { $0.tapPaint(2) })]
        case "book": return [(2, go { $0.pullBook(3) })]
        case "board": return [(2, go { $0.tapBoard() })]
        case "globe": return [(2, go { $0.spinGlobe() })]
        case "milk": return [(2, go { $0.tapMilk() })]
        case "soup": return [(2, go { $0.tapSoup() })]
        case "taste": return [(2, go { $0.tapSoup() }), (9.5, go { $0.tapSoup() })]
        case "swing": return [(2, go { $0.pushSwing() })]
        case "ball": return [(2, go { $0.kickBall() })]
        case "broom": return [(2, go { $0.tapBroom() })]
        case "door": return [(2, go { $0.knockDoor() })]
        case "flag": return [(2, go { $0.waveFlag() })]
        case "sticker": return [(2, go { $0.place($0.rabbit, $0.yard, 0.2) }), (3.2, go { $0.place($0.owl, $0.yard, 0.26) })]
        case "clap": return [(2, go { $0.place($0.rabbit, $0.yard, 0.2) }), (3.2, go { $0.place($0.fox, $0.yard, 0.26) })]
        case "hug": return [(2, go { $0.place($0.fox, $0.yard, 0.2) }), (3.2, go { $0.place($0.bear, $0.yard, 0.26) })]
        case "snack": return [(2, go { $0.place($0.bear, $0.yard, 0.2) }), (3.2, go { $0.place($0.mole, $0.yard, 0.26) })]
        case "pet": return [(2, go { $0.place($0.fox, $0.belfry, 0.66) })]
        default: return []
        }
    }

    // MARK: 물건들의 시간

    /// 국솥 위(화면 좌표)
    private var potPoint: (x: Double, y: Double) { let r = rect(cafeteria); return (Double(r.minX) + Double(r.width) * 0.2 - m * 0.15, Double(r.maxY) - m * 0.4) }
    /// 이젤 도화지 가운데
    private var easelPoint: (x: Double, y: Double) { let r = rect(art); return (Double(r.minX) + Double(r.width) * 0.56 - m * 0.3, Double(r.maxY) - m * 0.44) }
    private func bookPoint(_ i: Int) -> (x: Double, y: Double) { at(library, 0.38 + 0.56 * (Double(i) + 0.5) / 6, up: 0.66) }
    /// 가방걸이의 k번째 가방
    private func hook(_ k: Int) -> (x: Double, y: Double) { let p = at(yard, porch, up: 0.4); return (p.x + (Double(k) - 1 - 2.2) * m * 0.095, p.y) }
    /// 종탑 지붕 꼭대기
    private var roofTip: (x: Double, y: Double) {
        let r = rect(belfry)
        return (Double(r.midX), top - min(m * 0.36, max(8, top - 14)))
    }

    override func step(_ dt: Double) {
        bellK += dt; clockK += dt; flagK += dt; lunchK += dt; stirK += dt; milkK += dt; bookK += dt; whistleK += dt; ballK += dt; bagK += dt; doorK += dt
        for i in 0..<3 { deskK[i] += dt; potK[i] += dt; frameK[i] += dt; matK[i] += dt }
        for i in clink.indices { clink[i] += dt }
        clockA += dt * (clockK < 2.4 ? 9 : 0.05)
        globeA += globeV * dt; globeV += (0.3 - globeV) * min(1, dt * 0.8)
        // 칠판: 분필이 사각사각, 다 그려지면 학생들이 손을 든다
        if boardK < 1 {
            boardK += dt / 2.2; chalkAcc += dt
            if chalkAcc > 0.22 { chalkAcc = 0; S.tick(1) }
            if boardK >= 1 { boardK = 1; raiseHands() }
        }
        // 그림: 이젤 앞에 누가 있어야 그려진다
        if paintP >= 0, paintP < 1, let who = painter {
            paintP += dt / 4.5; brushAcc += dt
            if brushAcc > 0.5 { brushAcc = 0; S.squish(0.14) }
            if paintP >= 1 { hangPicture(who) }
        }
        // 책: 듣던 학생은 하품하다가 깔개에 누워 잠든다
        if bookOut >= 0 { bookT -= dt; if bookT <= 0 || (bookT < 13 && dolls[owl].goal.room != library) { bookOut = -1 } }
        if listener >= 0 {
            let k = listener
            if dolls[k].errand <= 0 || dolls[k].goal.room != library || dolls[k].held != nil { listener = -1 }
            else if dolls[k].settled {
                let was = listenT
                listenT -= dt
                if was > 1.4, listenT <= 1.4 { play(k, .yawn) }
                if listenT <= 0 { dolls[k].goal = goal(.spot(library, listenMat + 1)); dolls[k].awake = 0; listener = -1; S.squish(0.3) }
            }
        }
        // 선생님이 읽는 의자에 앉으면 책을 편다. 밤의 두더지는 등불을 든다
        if here(owl, library), dolls[owl].goal.spot == 0 { dolls[owl].prop = 2 }
        // 국솥의 김과 냄새
        let pot = potPoint
        if stirK < 2.5 || smell > 0 {
            acc += dt * 5
            if acc > 1 {
                acc = 0
                if smell > 0 { emit(.smell, pot.x + Double.random(in: -0.06...0.06) * m, pot.y - m * 0.06, vx: Double.random(in: -0.1...0.1) * m, vy: -m * Double.random(in: 0.3...0.45), life: 2.4, size: m * 0.04) }
                else { emit(.steam, pot.x + Double.random(in: -0.05...0.05) * m, pot.y - m * 0.03, vx: Double.random(in: -8...8), vy: -26, life: 1.2, size: m * 0.028) }
            }
        }
        smell = max(0, smell - dt)
        // 식사 중: 냠냠
        if telling("lunch"), stage >= 7 {
            munchAcc += dt
            if munchAcc > 0.5, dolls.contains(where: { $0.settled && $0.goal.room == cafeteria && $0.goal.pose == .eat }) { munchAcc = 0; S.crunch(0.16 + Double.random(in: 0...0.08)) }
        }
        if bagsOut, !telling("home") { bagsOut = false; bagK = 0 }
        // 그네: 탄 인형은 자리째 흔들린다(한 번에 1pt 미만으로 움직여 걷는 것으로 치지 않게)
        let on = rider
        swingAmp += ((on != nil ? 0.22 : 0) - swingAmp) * min(1, dt * 0.45)
        swingPh += dt * 2.7
        seatA = swingAmp * sin(swingPh)
        if let i = on {
            let wpx = max(1, Double(rect(yard).width)), lim = 0.9 / wpx
            dolls[i].goal.fx += clamp(swingFx + sin(seatA) * rope * m / wpx - dolls[i].goal.fx, -lim, lim)
            seatA = asin(clamp((dolls[i].goal.fx - swingFx) * wpx / (rope * m), -1, 1))
            dolls[i].goal.lift = 0.18 + (1 - cos(seatA)) * rope
        }
        // 비질: 먼지가 폴폴
        if here(mole, yard), dolls[mole].goal.pose == .busy(6) {
            sweepAcc += dt
            if sweepAcc > 0.55 {
                sweepAcc = 0
                emit(.steam, dolls[mole].x + m * 0.2, dolls[mole].y - m * 0.03, vx: 26, vy: -14, life: 0.7, size: m * 0.022, free: true)
                if dolls[mole].errand > 0 { S.squish(0.12) }
            }
        }
        // 밤 순찰: 두더지가 등불을 들고 방마다 들여다본다(심부름이 아니라 제 걸음이라 밤은 제때 지나간다)
        if phase == 3, tale == nil, dolls[mole].held == nil, dolls[mole].errand <= 0, !dolls[mole].falling {
            if dolls[mole].goal.pose == .stand { dolls[mole].prop = 1 }
            if dolls[mole].settled {
                patrolT -= dt
                if patrolT <= 0 {
                    let stops: [HPlace] = [.at(yard, 0.72), .at(cafeteria, 0.24), .at(library, 0.31), .at(classroom, 0.47), .at(yard, 0.2)]
                    dolls[mole].goal = goal(stops[patrolN % stops.count]); dolls[mole].pace = 0.8
                    patrolN += 1; patrolT = 4.5
                    play(mole, .look)
                }
            }
        }
    }

    // MARK: 건물 겉과 마당

    override func paintGround(_ ctx: GraphicsContext) {
        let y = bottom - slab, d = Pen(g: ctx, k: m), far = vmix(0xc4e8cc, 0x33466e, dark * 0.85), bush = vmix(0x7fcf9a, 0x2a4860, dark * 0.85)
        d.dome(W * 0.12 / m, y / m + 0.02, 1.5, 0.62, far); d.dome(W * 0.86 / m, y / m + 0.02, 1.7, 0.5, far)
        var x = -0.2, i = 0
        while x * m < W + m * 0.3 {   // 울타리 나무
            d.dome(x, y / m + 0.02, 0.26, 0.3 + vrand(i, 3) * 0.16, bush)
            x += 0.36; i += 1
        }
        ctx.fill(Path(CGRect(x: -BLEED, y: y, width: W + BLEED * 2, height: H - y + BLEED)), with: .color(vmix(0xa8dfb4, 0x2c4a58, dark * 0.8)))
        ctx.fill(Path(CGRect(x: -BLEED, y: y, width: W + BLEED * 2, height: 4)), with: .color(vmix(0xc2ecc8, 0x3a5c68, dark * 0.8)))
    }

    override func paintShell(_ ctx: GraphicsContext) {
        let cream = vc(0xfbf3e2), red = Color.coral, redD = vc(0xb8452f)
        let inside = [belfry, classroom, art, cafeteria, library]
        for room in inside {
            let r = rect(room)
            ctx.fill(hbox(Double(r.minX) - 10, Double(r.minY) - slab, Double(r.width) + 20, Double(r.height) + slab * 2, 4), with: .color(cream))
        }
        // 운동장 칸: 현관 쪽 벽과, 위층을 받치는 기둥
        let r5 = rect(yard), w5 = Double(r5.width)
        ctx.fill(hbox(Double(r5.minX) - 10, Double(r5.minY) - 2, w5 * porch + 10, Double(r5.height) + slab + 2, 4), with: .color(cream))
        ctx.fill(hbox(Double(r5.maxX) - 3, Double(r5.minY) - 2, 13, Double(r5.height) + slab + 2, 3), with: .color(cream))
        ctx.fill(hbox(Double(r5.maxX) - 5, Double(r5.maxY) - 4, 17, slab + 4, 2), with: .color(vc(0xe3d2b4)))
        // 지붕: 종탑은 뾰족지붕에 깃발, 나머지는 낮은 빨간 지붕
        for room in inside where Double(rect(room).minY) < top + 1 {
            let r = rect(room), x0 = Double(r.minX), x1 = Double(r.maxX)
            if room == belfry {
                let tip = roofTip, cx = tip.x
                ctx.fill(hpoly([(x0 - 16, top - 2), (cx, tip.y), (x1 + 16, top - 2)]), with: .color(red))
                ctx.fill(hpoly([(cx, tip.y), (x1 + 16, top - 2), (cx + (x1 - cx) * 0.35, top - 2)]), with: .color(vc(0xa84a36, 0.45)))
                ctx.fill(hbox(x0 - 16, top - 5, x1 - x0 + 32, 6, 2), with: .color(redD))
                ctx.stroke(hseg(cx, tip.y + 2, cx, tip.y - m * 0.17), with: .color(vc(0x8a6238)), style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                let wv = sin(T * 3) * m * 0.012 + (flagK < 1.2 ? sin(flagK * 20) * exp(-flagK * 2.5) * m * 0.05 : 0)
                ctx.fill(hpoly([(cx, tip.y - m * 0.17), (cx + m * 0.17, tip.y - m * 0.12 + wv), (cx, tip.y - m * 0.07)]), with: .color(.sky))
                ctx.fill(ellipsePath(cx, tip.y - m * 0.17, m * 0.02, m * 0.02), with: .color(.mustard))
            } else {
                let rf = min(m * 0.2, top * 0.3)
                ctx.fill(hpoly([(x0 - 14, top - 2), (x0 + 6, top - rf), (x1 - 6, top - rf), (x1 + 14, top - 2)]), with: .color(red))
                ctx.fill(hbox(x0 - 14, top - 5, x1 - x0 + 28, 6, 2), with: .color(redD))
            }
        }
    }

    override func paintOver(_ ctx: GraphicsContext) {
        // 순찰하는 두더지의 등불
        let d = dolls[mole]
        if d.prop == 1, d.held == nil {
            let h = height(mole), x = d.x + d.face * h * 0.44, y = d.y - d.up - h * 0.62
            ctx.fill(ellipsePath(x, y, m * 0.6, m * 0.6), with: .radialGradient(
                Gradient(colors: [vc(0xffe08a, 0.2 + 0.3 * dark), vc(0xffe08a, 0)]), center: CGPoint(x: x, y: y), startRadius: 2, endRadius: m * 0.6))
        }
    }

    // MARK: 방

    override func paintRoom(_ g: GraphicsContext, _ room: Int, _ w: Double, _ h: Double, front: Bool) {
        let d = Pen(g: g, k: m)
        switch room {
        case belfry: paintBelfry(d, w / m, h / m, front)
        case classroom: paintClass(d, w / m, h / m, front)
        case art: paintArt(d, w / m, h / m, front)
        case cafeteria: paintCafeteria(d, w / m, h / m, front)
        case library: paintLibrary(d, w / m, h / m, front)
        default: paintYard(d, w / m, h / m, front)
        }
    }
    // 아래 그림들은 m을 1로 보는 붓(Pen)으로 그린다: w는 방 너비, Y는 바닥 높이(둘 다 m의 배수)

    private func paintBelfry(_ d: Pen, _ w: Double, _ Y: Double, _ front: Bool) {
        guard !front else { return }
        let ax = w * 0.6, hw = min(w * 0.27, 0.45), sill = Y - 0.38, cream = vc(0xfbf3e2)
        // 하늘이 보이는 아치 창
        var arch = Path()
        arch.move(to: CGPoint(x: (ax - hw) * m, y: sill * m)); arch.addLine(to: CGPoint(x: (ax - hw) * m, y: (Y - 0.72) * m))
        arch.addQuadCurve(to: CGPoint(x: (ax + hw) * m, y: (Y - 0.72) * m), control: CGPoint(x: ax * m, y: (Y - 1.08) * m))
        arch.addLine(to: CGPoint(x: (ax + hw) * m, y: sill * m)); arch.closeSubpath()
        d.g.fill(arch, with: .color(skyLow))
        d.g.stroke(arch, with: .color(cream), style: StrokeStyle(lineWidth: 4, lineJoin: .round))
        d.r(ax - hw - 0.04, sill, hw * 2 + 0.08, 0.04, 0.015, cream)
        d.e(w * 0.8 - 0.01, sill - 0.012, 0.075, 0.028, vc(0xc9a36a)); d.e(w * 0.8 - 0.01, sill - 0.02, 0.05, 0.016, vc(0xa8823f))   // 참새 둥지
        // 큰 종: 누르면 수업이 시작된다
        let sway = bellK < 3.2 ? sin(bellK * 7) * exp(-bellK * 0.9) * 0.5 : 0
        d.r(ax - 0.1, Y - 0.9, 0.2, 0.035, 0.012, .walnut)
        let bp = d.turned(ax, Y - 0.88, sway)
        bp.r(-0.014, 0, 0.028, 0.1, 0, .walnut)
        bp.dome(0, 0.33, 0.15, 0.24, .mustard); bp.r(-0.18, 0.31, 0.36, 0.05, 0.025, vc(0xe0b02a)); bp.e(-0.06, 0.2, 0.025, 0.06, vc(0xffffff, 0.45), 0.3)
        let cp = d.turned(ax, Y - 0.62, -sway * 1.6)
        cp.l([(0, 0.06), (0, 0.14)], vc(0x8a6238), 0.02); cp.e(0, 0.15, 0.035, 0.035, vc(0xa87a22))
        // 종 줄
        let rx = w * 0.36 + 0.12, pull = bellK < 1.5 ? sin(bellK * 9) * exp(-bellK * 1.5) * 0.06 : 0
        d.l([(ax - 0.1, Y - 0.86), (rx, Y - 0.7), (rx, Y - 0.24 + pull)], vc(0xc9a36a), 0.02); d.e(rx, Y - 0.22 + pull, 0.03, 0.045, .coral)
        // 벽시계: 누르면 바늘이 돌고 하교 종이 울린다
        let cx = w * 0.16, cy = Y * 0.26, shake = clockK < 0.6 ? sin(clockK * 40) * 0.008 : 0
        d.e(cx + shake, cy, 0.125, 0.125, .ink); d.e(cx + shake, cy, 0.1, 0.1, vc(0xfffaf0))
        for i in 0..<4 { let a = Double(i) * .pi / 2; d.e(cx + shake + cos(a) * 0.08, cy + sin(a) * 0.08, 0.01, 0.01, .ink) }
        d.turned(cx + shake, cy, clockA).r(-0.008, -0.08, 0.016, 0.08, 0.006, .ink)
        d.turned(cx + shake, cy, clockA / 12 + 2.2).r(-0.011, -0.055, 0.022, 0.055, 0.008, .coral)
        d.e(cx + shake, cy, 0.014, 0.014, .ink)
        // 선생님이 밤에 조는 걸상
        let sx = w * 0.16
        for s in [-1.0, 1.0] { d.r(sx + s * 0.07 - 0.012, Y - 0.1, 0.024, 0.1, 0, vc(0xb58a58)) }
        d.r(sx - 0.1, Y - 0.115, 0.2, 0.035, 0.015, .beech)
    }

    /// 칠판에 그리는 도형(화면 단위)
    private func chalk(_ kind: Int, _ cx: Double, _ cy: Double, _ s: Double) -> Path {
        switch kind {
        case 0: return ellipsePath(cx, cy, s, s)
        case 1: return hpoly([(cx, cy - s), (cx + s, cy + s * 0.8), (cx - s, cy + s * 0.8)])
        case 2: return hpoly([(cx - s * 0.85, cy - s * 0.85), (cx + s * 0.85, cy - s * 0.85), (cx + s * 0.85, cy + s * 0.85), (cx - s * 0.85, cy + s * 0.85)])
        default:
            var pts: [(Double, Double)] = []
            for i in 0..<10 { let a = Double(i) * .pi / 5 - .pi / 2, q = i % 2 == 0 ? s * 1.1 : s * 0.5; pts.append((cx + cos(a) * q, cy + sin(a) * q)) }
            return hpoly(pts)
        }
    }

    private func paintClass(_ d: Pen, _ w: Double, _ Y: Double, _ front: Bool) {
        if front {   // 책상(앉은 학생의 몸을 가린다)
            for (i, fx) in desks.enumerated() {
                let x = w * fx, ty = Y - 0.3
                for s in [-1.0, 1.0] { d.r(x + s * 0.1 - 0.012, ty, 0.024, 0.3, 0, vc(0xb58a58)) }
                d.r(x - 0.115, ty + 0.02, 0.23, 0.14, 0.02, vc(0xc99a62)); d.r(x - 0.13, ty - 0.02, 0.26, 0.045, 0.015, .beech)
                let hopY = deskK[i] < 0.3 ? sin(deskK[i] / 0.3 * .pi) * 0.05 : 0
                d.r(x - 0.06, ty - 0.035 - hopY, 0.08, 0.018, 0.004, vc(0xfffaf0)); d.r(x - 0.06, ty - 0.035 - hopY, 0.08, 0.006, 0, Color(hex: Self.bagTint[i]))
            }
            return
        }
        for fx in desks { d.r(w * fx - 0.08, Y - 0.5, 0.16, 0.34, 0.04, vc(0x7fb0c8)) }   // 의자 등받이
        // 칠판: 누르면 선생님이 도형을 그린다
        let bw = min(w * 0.26, 0.62), bx = w * 0.05, by = Y * 0.16, bh = 0.4
        d.r(bx - 0.02, by - 0.02, bw + 0.04, bh + 0.04, 0.02, vc(0x8a6238)); d.r(bx, by, bw, bh, 0.01, vc(0x3f6f5c))
        d.r(bx - 0.02, by + bh + 0.02, bw + 0.04, 0.025, 0.01, .beech)
        d.r(bx + bw * 0.7, by + bh + 0.006, 0.05, 0.016, 0.005, vc(0xfffaf0)); d.r(bx + bw * 0.82, by + bh + 0.004, 0.06, 0.02, 0.005, vc(0xf2a6b8))
        let chalks: [Color] = [vc(0xfffaf0), vc(0xfde68a), vc(0xf9c9d4), vc(0xbfe3f2)]
        if boardN > 0 {
            let line = StrokeStyle(lineWidth: max(2, m * 0.022), lineCap: .round, lineJoin: .round), k = (boardN - 1) % 4
            d.g.stroke(chalk(k, (bx + bw * 0.5) * m, (by + bh * 0.42) * m, m * 0.11).trimmedPath(from: 0, to: clamp(boardK, 0.01, 1)), with: .color(chalks[k]), style: line)
            for j in max(0, boardN - 4)..<(boardN - 1) {   // 앞서 배운 도형들
                let q = j % 4, n = Double(j - max(0, boardN - 4))
                d.g.stroke(chalk(q, (bx + 0.07 + n * 0.1) * m, (by + bh - 0.06) * m, m * 0.03), with: .color(chalks[q].opacity(0.8)), style: StrokeStyle(lineWidth: max(1.2, m * 0.012), lineCap: .round, lineJoin: .round))
            }
        } else {
            for i in 0..<3 { d.l([(bx + 0.06, by + 0.1 + Double(i) * 0.09), (bx + bw - 0.06 - Double(i) * 0.08, by + 0.1 + Double(i) * 0.09)], vc(0xffffff, 0.22), 0.014) }
        }
        // 지구본: 누르면 돌고 여우가 달려온다
        let gx = w * 0.42, gy = Y * 0.38
        d.r(gx - 0.1, gy, 0.2, 0.025, 0.01, .beech); d.r(gx - 0.05, gy - 0.02, 0.1, 0.02, 0.008, .walnut); d.r(gx - 0.01, gy - 0.05, 0.02, 0.04, 0, .walnut)
        d.e(gx, gy - 0.125, 0.085, 0.085, .sky)
        var gg = d.g; gg.clip(to: ellipsePath(gx * m, (gy - 0.125) * m, 0.085 * m, 0.085 * m))
        let gp = Pen(g: gg, k: m)
        for i in 0..<4 {
            let ph = (globeA * 0.35 + Double(i) * 0.5).truncatingRemainder(dividingBy: 2) - 1
            gp.e(gx + ph * 0.13, gy - 0.125 + (i % 2 == 0 ? -0.03 : 0.035), 0.04, 0.03 + Double(i % 3) * 0.008, .sage)
        }
        Pen(g: d.turned(gx, gy - 0.125, -0.5 + .pi / 2).g, k: m).arc(0, 0, 0.1, .walnut, 0.014)
    }

    private func paintArt(_ d: Pen, _ w: Double, _ Y: Double, _ front: Bool) {
        guard !front else { return }
        // 벽의 액자 셋: 다 그린 그림이 걸린다
        for (i, fx) in frameFx.enumerated() {
            let sw = frameK[i] < 1.4 ? sin(frameK[i] * 13) * exp(-frameK[i] * 2.6) * 0.3 : 0
            let f = d.turned(w * fx, Y * 0.24 - 0.11, sw)
            f.l([(-0.05, 0.03), (0, 0), (0.05, 0.03)], vc(0x8a6238, 0.6), 0.008)
            f.r(-0.1, 0.02, 0.2, 0.18, 0.012, .walnut); f.r(-0.085, 0.035, 0.17, 0.15, 0.006, vc(0xfffaf0))
            if frames[i] >= 0 { Self.pic(f, 0, 0.11, 0.058, frames[i]) }
        }
        // 이젤과 그리는 중인 그림
        let ex = w * 0.56 - 0.3
        d.l([(ex - 0.13, Y), (ex - 0.03, Y - 0.64)], vc(0xb58a58), 0.025); d.l([(ex + 0.13, Y), (ex + 0.03, Y - 0.64)], vc(0xb58a58), 0.025)
        d.r(ex - 0.15, Y - 0.6, 0.3, 0.32, 0.01, vc(0xfffaf0)); d.r(ex - 0.17, Y - 0.28, 0.34, 0.03, 0.01, .beech)
        if paintP >= 0 {
            var c = d.g
            c.clip(to: hbox((ex - 0.15) * m, (Y - 0.6) * m, 0.3 * m * clamp(paintP, 0, 1), 0.32 * m))
            Self.pic(Pen(g: c, k: m), ex, Y - 0.44, 0.1, paintCode)
        }
        // 물감 통 셋: 누른 색으로 그린다
        let px = w * 0.86
        for s in [-1.0, 1.0] { d.r(px + s * 0.12 - 0.012, Y - 0.22, 0.024, 0.22, 0, vc(0xb58a58)) }
        d.r(px - 0.15, Y - 0.24, 0.3, 0.035, 0.012, .beech)
        for i in 0..<3 {
            let x = px + (Double(i) - 1) * 0.09, hopY = potK[i] < 0.3 ? sin(potK[i] / 0.3 * .pi) * 0.05 : 0, c = Color(hex: Self.tints[i])
            d.r(x - 0.035, Y - 0.32 - hopY, 0.07, 0.08, 0.015, vc(0xfffaf0)); d.r(x - 0.035, Y - 0.3 - hopY, 0.07, 0.035, 0, c)
            d.e(x, Y - 0.32 - hopY, 0.035, 0.012, c)
        }
        d.l([(px + 0.03, Y - 0.33), (px + 0.1, Y - 0.45)], vc(0x8a6238), 0.014); d.e(px + 0.1, Y - 0.45, 0.014, 0.02, .ink, 0.5)
    }

    /// 그림 한 장(해·꽃·물고기·하트 × 세 가지 색). 원점은 그림 가운데, s는 크기
    private static func pic(_ d: Pen, _ x: Double, _ y: Double, _ s: Double, _ code: Int) {
        let c = Color(hex: tints[code % 3])
        switch code / 3 % 4 {
        case 0:   // 해
            d.e(x, y, s * 0.5, s * 0.5, c)
            for i in 0..<8 { let a = Double(i) * .pi / 4; d.l([(x + cos(a) * s * 0.68, y + sin(a) * s * 0.68), (x + cos(a) * s * 0.98, y + sin(a) * s * 0.98)], c, s * 0.13) }
        case 1:   // 꽃
            d.l([(x, y + s * 0.1), (x, y + s)], .sage, s * 0.13); d.e(x + s * 0.28, y + s * 0.66, s * 0.26, s * 0.11, .sage, -0.5)
            for i in 0..<5 { let a = Double(i) * TAU / 5 - .pi / 2; d.e(x + cos(a) * s * 0.4, y - s * 0.2 + sin(a) * s * 0.4, s * 0.27, s * 0.27, c) }
            d.e(x, y - s * 0.2, s * 0.2, s * 0.2, vc(0xfffaf0))
        case 2:   // 물고기
            d.e(x + s * 0.12, y, s * 0.62, s * 0.4, c); d.p([(x - s * 0.4, y), (x - s, y - s * 0.42), (x - s, y + s * 0.42)], c)
            d.e(x + s * 0.42, y - s * 0.08, s * 0.08, s * 0.08, .ink)
            for j in 0..<2 { d.e(x + s * 0.86, y - s * 0.4 - Double(j) * s * 0.34, s * 0.08, s * 0.08, vc(0x9fd0e8)) }
        default:  // 하트
            for sgn in [-1.0, 1.0] { d.e(x + sgn * s * 0.36, y - s * 0.22, s * 0.44, s * 0.44, c) }
            d.p([(x - s * 0.77, y - s * 0.04), (x + s * 0.77, y - s * 0.04), (x, y + s * 0.82)], c)
        }
    }

    private func paintCafeteria(_ d: Pen, _ w: Double, _ Y: Double, _ front: Bool) {
        let ty = Y - 0.3, x0 = w * 0.3, x1 = w * 0.97
        if front {   // 긴 식탁과 그릇
            d.r(x0 + 0.03, ty, 0.045, 0.3, 0, vc(0xb58a58)); d.r(x1 - 0.075, ty, 0.045, 0.3, 0, vc(0xb58a58))
            d.r(x0, ty - 0.03, x1 - x0, 0.06, 0.03, .beech)
            d.r(x0 + 0.03, ty - 0.03, x1 - x0 - 0.06, 0.075, 0.02, vc(0xfbf6ea))
            let n = max(6, Int((x1 - x0) / 0.11))
            for i in 0..<n where i % 2 == 0 { d.r(x0 + 0.03 + (x1 - x0 - 0.06) * Double(i) / Double(n), ty - 0.03, (x1 - x0 - 0.06) / Double(n), 0.075, 0, vc(0x4fb8a0, 0.45)) }
            for (i, fx) in seats.enumerated() {
                let x = w * fx, hopY = clink[i] < 0.3 ? -sin(clink[i] / 0.3 * .pi) * 0.05 : 0, py = ty - 0.04 + hopY
                d.e(x, py, 0.07, 0.018, .white)
                switch bowls[i] {
                case 1: d.r(x - 0.048, py - 0.045, 0.096, 0.045, 0.02, .sky); d.e(x, py - 0.045, 0.048, 0.012, vc(0xf5c26a))
                case 2: d.e(x, py - 0.03, 0.055, 0.036, vc(0xd9a05a)); d.l([(x - 0.02, py - 0.05), (x + 0.02, py - 0.04)], vc(0xb8803a), 0.008)
                case 3: Self.milk(d, x, py - 0.04, 0.04)
                default: break
                }
            }
            return
        }
        for fx in seats {   // 의자
            d.r(w * fx - 0.08, Y - 0.5, 0.16, 0.34, 0.05, vc(0xe89a6a))
        }
        // 국솥: 누르면 두더지가 와서 젓는다
        let px = w * 0.2 - 0.15, wob = stirK < 1.2 ? sin(stirK * 30) * 0.005 : 0
        d.r(px - 0.08, Y - 0.24, 0.16, 0.24, 0.02, vc(0x7d8a96)); d.r(px - 0.09, Y - 0.26, 0.18, 0.035, 0.012, vc(0x5c6167))
        d.r(px - 0.05, Y - 0.17, 0.1, 0.09, 0.015, vc(0xe89a4a, 0.55 + 0.3 * sin(T * 6)))
        d.r(px - 0.075 + wob, Y - 0.38, 0.15, 0.12, 0.03, .coral); d.r(px - 0.095 + wob, Y - 0.385, 0.19, 0.03, 0.014, vc(0xb8452f))
        d.e(px + wob, Y - 0.385, 0.07, 0.014, vc(0xf5c26a))
        // 급식 종: 누르면 두더지가 흔들고 모두 모인다
        let by = Y - 0.76, sway = lunchK < 2 ? sin(lunchK * 17) * exp(-lunchK * 2.2) * 0.5 : 0
        d.r(px - 0.06, by - 0.01, 0.12, 0.022, 0.01, .walnut); d.r(px - 0.01, by, 0.02, 0.04, 0, .walnut)
        let bp = d.turned(px, by + 0.03, sway)
        bp.p([(-0.03, 0.02), (0.03, 0.02), (0.065, 0.12), (-0.065, 0.12)], .mustard); bp.e(0, 0.03, 0.032, 0.028, .mustard); bp.r(-0.075, 0.11, 0.15, 0.02, 0.01, vc(0xd9a441))
        let cp = d.turned(px, by + 0.07, -sway * 1.5)
        cp.l([(0, 0.07), (0, 0.13)], .coral, 0.012); cp.e(0, 0.14, 0.016, 0.016, .coral)
        // 우유 선반
        let mx = w * 0.62, my = Y * 0.36
        d.r(mx - 0.14, my, 0.28, 0.025, 0.01, .beech)
        for i in 0..<3 {
            let hopY = milkK < 0.4 ? sin(milkK / 0.4 * .pi) * 0.03 * (i == 1 ? 1.6 : 1) : 0
            Self.milk(d, mx + (Double(i) - 1) * 0.085, my - 0.05 - hopY, 0.05)
        }
    }
    private static func milk(_ d: Pen, _ x: Double, _ y: Double, _ s: Double) {
        d.r(x - s * 0.6, y - s * 0.7, s * 1.2, s * 1.7, s * 0.12, vc(0xfffaf0))
        d.p([(x - s * 0.6, y - s * 0.66), (x, y - s * 1.3), (x + s * 0.6, y - s * 0.66)], vc(0xfffaf0)); d.r(x - s * 0.6, y - s * 0.1, s * 1.2, s * 0.5, 0, .sky)
    }

    private func paintLibrary(_ d: Pen, _ w: Double, _ Y: Double, _ front: Bool) {
        let quilt: [Color] = [vc(0xf2a6b8), vc(0x6fb0e0), vc(0xf5c93a)]
        if front {   // 깔개 위 이불(자는 아이는 머리만 내놓는다)
            for (i, fx) in mats.enumerated() {
                let x = w * fx, sq = matK[i] < 0.3 ? sin(matK[i] / 0.3 * .pi) * 0.02 : 0
                d.r(x - 0.1, Y - 0.1 + sq, 0.2, 0.1 - sq, 0.045, quilt[i]); d.r(x - 0.1, Y - 0.1 + sq, 0.2, 0.03, 0.015, vc(0xfbf6ea))
                d.star(x, Y - 0.04 + sq * 0.5, 0.022, vc(0xffffff, 0.6))
            }
            return
        }
        for fx in mats {
            let x = w * fx
            d.r(x - 0.11, Y - 0.03, 0.22, 0.03, 0.012, vc(0x9fc7a0)); d.e(x, Y - 0.115, 0.08, 0.04, vc(0xfbf6ea))
        }
        // 읽어 주는 의자
        let cx = w * 0.16, plum = vc(0x8f7fc0)
        for s in [-1.0, 1.0] { d.r(cx + s * 0.11 - 0.012, Y - 0.05, 0.024, 0.05, 0, .walnut) }
        d.r(cx - 0.13, Y - 0.48, 0.26, 0.44, 0.07, plum); d.r(cx - 0.15, Y - 0.17, 0.3, 0.13, 0.04, vc(0xa594d6))
        for s in [-1.0, 1.0] { d.r(cx + s * 0.15 - 0.03, Y - 0.26, 0.06, 0.22, 0.03, plum) }
        // 책꽂이: 책을 뽑으면 선생님이 읽어 준다
        let x0 = w * 0.38, sw = w * 0.56, sy = Y * 0.44
        d.r(x0 - 0.03, sy - 0.22, sw + 0.06, 0.25, 0.015, .walnut); d.r(x0 - 0.015, sy - 0.205, sw + 0.03, 0.2, 0.008, vc(0x7a5636))
        let cols: [Color] = [.coral, .mustard, .sage, .sky, .plum, vc(0xf28a3a)]
        for i in 0..<6 {
            guard i != bookOut else { continue }
            let hopY = bookK < 0.3 && abs(i - bookOut) == 1 ? sin(bookK / 0.3 * .pi) * 0.02 : 0
            let bw = sw / 6, hgt = 0.15 + Double((i * 7) % 4) * 0.012, x = x0 + bw * Double(i)
            d.r(x + bw * 0.1, sy - hgt - hopY, bw * 0.8, hgt, 0.008, cols[i]); d.r(x + bw * 0.1, sy - hgt * 0.72, bw * 0.8, 0.014, 0, vc(0xffffff, 0.5))
        }
    }

    private func paintYard(_ d: Pen, _ w: Double, _ Y: Double, _ front: Bool) {
        guard !front else { return }
        let px = w * porch, sand = vmix(0xf0dcae, 0x4a5272, dark * 0.75), white = vmix(0xfffaf0, 0x7f88a8, dark * 0.7)
        // 마당: 흙바닥과 흰 울타리
        d.r(px, Y, w - px + 0.04, slab / m, 0, sand); d.r(px, Y, w - px + 0.04, 0.018, 0, vmix(0xfbeccb, 0x5a648a, dark * 0.75))
        d.r(px, Y - 0.17, w - px, 0.025, 0.01, white); d.r(px, Y - 0.09, w - px, 0.025, 0.01, white)
        var fx = px + 0.07
        while fx < w - 0.02 { d.r(fx - 0.018, Y - 0.24, 0.036, 0.24, 0.015, white); fx += 0.13 }
        // 현관: 벽, 문, 가방걸이
        d.r(0, 0, px, Y, 0, vc(0xf6e9cf)); d.r(0, Y * 0.7, px, Y * 0.3, 0, vc(0x000000, 0.05)); d.r(0, Y * 0.7, px, 0.02, 0, vc(0xffffff, 0.35))
        let dx = 0.15, open = doorK < 2.4 ? sin(clamp(doorK / 2.4, 0, 1) * .pi) : 0
        d.r(dx - 0.14, Y - 0.56, 0.28, 0.56, 0.14, vc(0x8a5c36)); d.r(dx - 0.125, Y - 0.535, 0.25, 0.535, 0.125, vc(0xffd978))
        d.r(dx - 0.125, Y - 0.535, 0.25 * (1 - open * 0.7), 0.535, 0.125, .sage); d.r(dx - 0.125, Y - 0.2, 0.25 * (1 - open * 0.7), 0.2, 0, .sage)
        d.e(dx - 0.125 + 0.25 * (1 - open * 0.7) - 0.035, Y - 0.26, 0.016, 0.016, .mustard)
        d.e(dx - 0.125 + 0.125 * (1 - open * 0.7), Y - 0.4, 0.05 * (1 - open * 0.7), 0.05, vc(0xfffaf0, 0.6))
        let hx = px - 0.21
        d.r(hx - 0.14, Y - 0.53, 0.28, 0.03, 0.012, .walnut)
        for k in 0..<3 {
            let x = hx + (Double(k) - 1) * 0.095
            d.e(x, Y - 0.5, 0.014, 0.014, .mustard)
            guard !bagsOut else { continue }
            let sw = bagK < 1.2 ? sin(bagK * 14 + Double(k)) * exp(-bagK * 3) * 0.4 : 0
            Self.bag(d.turned(x, Y - 0.5, sw), 0, 0.02, 0.075, k)
        }
        d.r(0, Y, px + 0.04, slab / m, 0.01, .beech); d.r(0, Y, px + 0.04, 0.018, 0, vc(0xf0dfbf))
        // 현관 기둥에 걸린 호루라기와, 기대어 놓은 빗자루
        d.r(px - 0.03, 0, 0.06, Y, 0, vc(0xe3d2b4))
        let wsw = whistleK < 1.5 ? sin(whistleK * 16) * exp(-whistleK * 2.5) * 0.7 : sin(T * 1.3) * 0.05
        d.r(px, Y - 0.6, 0.1, 0.02, 0.008, .walnut)
        let wp = d.turned(px + 0.08, Y - 0.59, wsw)
        wp.l([(0, 0), (0, 0.1)], .coral, 0.012); wp.r(-0.05, 0.1, 0.085, 0.05, 0.02, vc(0xb9c2cc)); wp.e(0.03, 0.125, 0.036, 0.036, vc(0xb9c2cc)); wp.e(0.03, 0.125, 0.014, 0.014, .ink)
        if !(here(mole, yard) && dolls[mole].goal.pose == .busy(6)) {
            d.l([(px - 0.06, Y - 0.5), (px - 0.13, Y - 0.08)], vc(0x8a6238), 0.02)
            d.p([(px - 0.17, Y - 0.1), (px - 0.09, Y - 0.1), (px - 0.07, Y), (px - 0.2, Y)], vc(0xe0b02a))
        }
        // 그네: 누르면 흔들린다. 인형을 올려놓으면 탄다
        let sx = w * swingFx, top = Y - 0.72, wood = vc(0xb9783c)
        d.l([(sx - 0.27, Y), (sx - 0.22, top)], wood, 0.03); d.l([(sx + 0.27, Y), (sx + 0.22, top)], wood, 0.03)
        d.r(sx - 0.26, top - 0.02, 0.52, 0.04, 0.02, vc(0x8a5c36))
        let sp = d.turned(sx, top, -seatA)
        for s in [-1.0, 1.0] { sp.l([(s * 0.08, 0), (s * 0.08, rope)], vc(0x5c6167), 0.012) }
        sp.r(-0.11, rope - 0.012, 0.22, 0.035, 0.012, .coral)
        // 공(누가 갖고 놀지 않을 때)
        if !dolls.contains(where: { $0.settled && $0.goal.room == yard && $0.goal.spot == 1 }) {
            let bx = w * 0.86 + 0.16, by = Y - 0.07 - (ballK < 1.6 ? abs(sin(ballK * 6)) * exp(-ballK * 2) * 0.3 : 0)
            d.e(bx, by, 0.07, 0.07, .sky); d.r(bx - 0.07, by - 0.014, 0.14, 0.028, 0, vc(0xfbf6ea))
        }
    }

    /// 가방(끈 끝이 원점 가까이)
    private static func bag(_ d: Pen, _ x: Double, _ y: Double, _ s: Double, _ k: Int) {
        let c = Color(hex: bagTint[k % 3])
        d.arc(x, y + s * 0.2, s * 0.32, vc(0x8a6238), s * 0.12)
        d.r(x - s * 0.6, y + s * 0.2, s * 1.2, s * 1.3, s * 0.3, c)
        d.r(x - s * 0.6, y + s * 0.2, s * 1.2, s * 0.5, s * 0.25, vc(0xffffff, 0.3)); d.r(x - s * 0.4, y + s * 0.85, s * 0.8, s * 0.45, s * 0.12, vc(0x2f3b55, 0.18))
        d.e(x, y + s * 0.7, s * 0.1, s * 0.1, .mustard)
    }

    // MARK: 손에 든 것, 하는 일, 날아가는 것

    override func busy(_ g: GraphicsContext, _ n: Int, _ h: Double, _ t: Double, _ hands: inout [(Double, Double)]) {
        let twid = h * 0.14, ty = -h * 0.56
        switch n {
        case 0:   // 종 줄 당기기
            let pull = bellK < 1.5 ? sin(bellK * 9) * exp(-bellK * 1.5) * m * 0.06 : 0
            hands = [(m * 0.12 - h * 0.05, -m * 0.3 + pull), (m * 0.12 + h * 0.05, -m * 0.36 + pull)]
        case 1:   // 칠판에 분필로 그리기
            let go = boardK < 1 ? 1.0 : 0.15
            let hx = -twid - h * 0.2 + cos(t * 6) * h * 0.06 * go, hy = ty - h * 0.12 + sin(t * 6) * h * 0.06 * go
            g.fill(hbox(hx - h * 0.1, hy - h * 0.02, h * 0.1, h * 0.04, h * 0.015), with: .color(vc(0xfffaf0)))
            hands[0] = (hx, hy)
        case 2:   // 붓으로 그리기
            let go = paintP >= 0 ? 1.0 : 0.2
            let hx = -twid - h * 0.16 + cos(t * 5) * h * 0.06 * go, hy = ty + h * 0.02 + sin(t * 5) * h * 0.08 * go
            g.stroke(hseg(hx, hy, hx - h * 0.3, hy - h * 0.1), with: .color(vc(0x8a6238)), style: StrokeStyle(lineWidth: h * 0.035, lineCap: .round))
            g.fill(ellipsePath(hx - h * 0.32, hy - h * 0.11, h * 0.045, h * 0.035), with: .color(Color(hex: Self.tints[paintCode % 3])))
            hands[0] = (hx, hy)
        case 3:   // 국 젓기
            let hx = -twid - h * 0.16 + cos(t * 4) * h * 0.07, hy = ty - h * 0.1 + sin(t * 4) * h * 0.03
            g.stroke(hseg(hx, hy, hx - m * 0.06, -m * 0.37), with: .color(vc(0xb58a58)), style: StrokeStyle(lineWidth: h * 0.04, lineCap: .round))
            hands[0] = (hx, hy)
        case 6:   // 비질
            let s = sin(t * 5) * h * 0.12, hx = twid + h * 0.12 + s * 0.5
            g.stroke(hseg(hx - h * 0.06, ty - h * 0.02, hx + h * 0.4 + s, -h * 0.1), with: .color(vc(0x8a6238)), style: StrokeStyle(lineWidth: h * 0.045, lineCap: .round))
            g.fill(hpoly([(hx + h * 0.3 + s, -h * 0.16), (hx + h * 0.52 + s, -h * 0.12), (hx + h * 0.62 + s, 0), (hx + h * 0.28 + s, 0)]), with: .color(vc(0xe0b02a)))
            hands = [(hx - h * 0.04, ty + h * 0.02), (hx + h * 0.1 + s * 0.3, ty + h * 0.2)]
        default:  // 공놀이
            let by = -h * 0.12 - abs(sin(t * 4)) * h * 0.5
            g.fill(ellipsePath(h * 0.5, by, h * 0.12, h * 0.12), with: .color(.sky))
            g.fill(hbox(h * 0.38, by - h * 0.024, h * 0.24, h * 0.048), with: .color(vc(0xfbf6ea)))
            hands[1] = (twid + h * 0.12, ty + h * 0.12)
        }
    }

    override func carry(_ g: GraphicsContext, _ prop: Int, _ h: Double) {
        let d = Pen(g: g, k: h)
        switch prop {
        case 1:   // 순찰 등불
            d.arc(0, 0.04, 0.07, vc(0x5c6167), 0.025)
            d.r(-0.1, 0.03, 0.2, 0.05, 0.02, vc(0x5c6167)); d.r(-0.085, 0.07, 0.17, 0.22, 0.03, vc(0xffe08a)); d.r(-0.1, 0.28, 0.2, 0.05, 0.02, vc(0x5c6167))
            d.e(0, 0.18, 0.045, 0.07 + sin(T * 9) * 0.01, vc(0xfffbe6)); d.e(0, 0.18, 0.3, 0.3, vc(0xffe08a, 0.22))
        case 2:   // 펼친 책
            d.p([(-0.24, -0.1), (0, -0.04), (0, 0.14), (-0.24, 0.08)], .coral); d.p([(0.24, -0.1), (0, -0.04), (0, 0.14), (0.24, 0.08)], vc(0xb8452f))
            d.p([(-0.21, -0.11), (0, -0.06), (0, 0.1), (-0.21, 0.05)], vc(0xfffaf0)); d.p([(0.21, -0.11), (0, -0.06), (0, 0.1), (0.21, 0.05)], vc(0xf3ead6))
            for i in 0..<2 { d.l([(-0.17, -0.05 + Double(i) * 0.05), (-0.04, -0.02 + Double(i) * 0.05)], vc(0x2f3b55, 0.35), 0.012) }
        default:  // 가방
            Self.bag(d, 0, -0.02, 0.3, prop - 3)
        }
    }

    override func paintToss(_ g: GraphicsContext, _ kind: Int) {
        let d = Pen(g: g, k: m)
        switch kind {
        case 0: d.r(-0.048, -0.02, 0.096, 0.045, 0.02, .sky); d.e(0, -0.02, 0.048, 0.012, vc(0xf5c26a))   // 국그릇
        case 1: Self.milk(d, 0, 0, 0.045)                                                                   // 우유
        case 2: d.e(0, 0, 0.055, 0.038, vc(0xd9a05a)); d.l([(-0.02, -0.015), (0.02, -0.005)], vc(0xb8803a), 0.008)   // 빵
        case 3: d.star(0, 0, 0.065, .mustard); d.star(0, 0, 0.03, vc(0xfffbe6))                              // 칭찬 별
        case 4: d.r(-0.06, -0.045, 0.12, 0.09, 0.012, .coral); d.r(-0.045, -0.045, 0.012, 0.09, 0, vc(0xfffaf0))   // 책
        case 5, 6, 7: Self.bag(d, 0, -0.07, 0.085, kind - 5)                                                // 가방
        default:                                                                                            // 다 그린 그림
            d.r(-0.085, -0.075, 0.17, 0.15, 0.006, vc(0xfffaf0)); Self.pic(d, 0, 0, 0.058, kind - 20)
        }
    }

    // MARK: 참새(발밑이 원점, 오른쪽을 본다)

    private static func paintBird(_ g: GraphicsContext, _ v: HView) {
        let c = v.c, brown = vc(0x9a6a44), dusk = vc(0x6f4a2e), cream = vc(0xf6e6b8), d = Pen(g: g, k: c)
        if v.asleep {   // 동그랗게 부풀어 잔다
            d.e(0, -0.46, 0.7, 0.48, brown); d.e(0.12, -0.36, 0.48, 0.32, cream); d.e(-0.2, -0.56, 0.4, 0.26, dusk, 0.2)
            var e = Path(); e.addArc(center: CGPoint(x: c * 0.36, y: -c * 0.62), radius: c * 0.08, startAngle: .radians(0.2), endAngle: .radians(.pi - 0.2), clockwise: false)
            g.stroke(e, with: .color(.ink), style: StrokeStyle(lineWidth: 1.2, lineCap: .round))
            d.p([(0.6, -0.56), (0.78, -0.5), (0.6, -0.44)], .mustard)
            return
        }
        let fly = v.moving || v.held
        if !fly { for x in [-0.1, 0.16] { d.l([(x, -0.3), (x, 0), (x + 0.12, 0)], vc(0xf28a3a), 0.07) } }
        d.p([(-0.45, -0.7), (-1.1, -0.95), (-1.0, -0.5)], dusk)
        d.e(0, -0.64, 0.66, 0.44, brown); d.e(0.14, -0.5, 0.46, 0.3, cream)
        if fly {   // 날갯짓
            let f = sin(v.t * 18)
            d.p([(-0.36, -0.72), (0.26, -0.72), (-0.2, -0.72 - 1.0 * f)], dusk)
        } else { d.e(-0.16, -0.68, 0.44, 0.24, dusk, 0.2) }
        var hg = g
        hg.translateBy(x: c * 0.5, y: -c * 1.06)
        if v.act == .tilt { hg.rotate(by: .radians(sin(v.actT * 3.4) * 0.42 * min(1, (2.6 - v.actT) / 0.4))) }
        let hd = Pen(g: hg, k: c), open = v.act == .munch ? abs(sin(v.actT * 9)) * 0.14 : (v.act == .startle ? 0.12 : 0)
        hd.e(0, 0, 0.36, 0.34, brown); hd.e(0.1, 0.1, 0.22, 0.17, cream); hd.e(-0.04, -0.2, 0.26, 0.12, dusk)
        hd.p([(0.28, -0.08 - open * 0.4), (0.62, 0.0 - open), (0.3, 0.05)], .mustard); hd.p([(0.28, 0.03), (0.58, 0.04 + open), (0.3, 0.13)], vc(0xe0a52a))
        let eye = v.act == .startle ? 1.5 : 1.0
        hd.e(0.1, -0.05, 0.06 * eye, 0.075 * eye, .ink)
    }

    // MARK: 마을에 놓이는 그림(문 앞에서 손 흔드는 식구들. 100×100 칸, 땅은 y≈86)

    static func icon(_ g: GraphicsContext, _ t: Double) {
        let d = Pen(g: g, k: 1), tan = vc(0xb98a5a), cream = vc(0xf6e6b8), navy = vc(0x2f3b55), fur = vc(0xece6f4)
        // 부엉이 선생님
        let b = abs(sin(t * 2.2)) * 2
        d.e(15, 89, 11, 2.4, vc(0x2f3b55, 0.12))
        d.p([(5, 88), (9, 66 - b), (21, 66 - b), (25, 88)], vc(0x4f8a6e)); d.e(15, 78 - b, 4.4, 7, cream)
        for s in [-1.0, 1.0] { d.p([(15 + s * 2.4, 54 - b), (15 + s * 7.6, 50.4 - b), (15 + s * 7, 57.6 - b)], vc(0x8a6238)) }
        d.e(15, 60 - b, 7.6, 7.6, tan)
        for s in [-1.0, 1.0] { d.e(15 + s * 3, 60 - b, 2.9, 3.1, cream); d.e(15 + s * 3, 60 - b, 0.95, 1.25, .ink) }
        d.p([(13.4, 61.4 - b), (16.6, 61.4 - b), (15, 65.4 - b)], vc(0xf2a03a))
        d.p([(6, 51.6 - b), (15, 49.4 - b), (24, 51.6 - b), (15, 53.6 - b)], navy); d.l([(15, 51.4 - b), (22, 52.4 - b), (22, 55.6 - b)], .mustard, 0.8)
        d.e(27, 70 - b + sin(t * 9) * 1.6, 2.2, 2.2, tan)
        // 폴짝거리는 토끼
        let h = abs(sin(t * 2.6 + 1)) * 6
        d.e(84, 89, 9, 2, vc(0x2f3b55, 0.12))
        for s in [-1.0, 1.0] { d.e(84 + s * 2.6, 58 - h, 1.6, 5, fur, s * 0.14); d.e(84 + s * 2.6, 58 - h, 0.7, 3.4, vc(0xf2a6b8), s * 0.14) }
        d.p([(76, 88 - h), (79, 73 - h), (89, 73 - h), (92, 88 - h)], vc(0xf2a6b8)); d.e(84, 68 - h, 6.2, 6.2, fur)
        for s in [-1.0, 1.0] { d.e(84 + s * 2.3, 68.4 - h, 0.8, 1.05, .ink) }
        d.e(84, 70 - h, 0.7, 0.5, vc(0xe58aa0))
        d.e(73, 74 - h + sin(t * 11) * 1.6, 1.9, 1.9, fur)
        // 문 위를 맴도는 참새
        let gx = 50 + sin(t * 0.9) * 16, gy = 26 + cos(t * 1.8) * 4, f = sin(t * 9) * 5
        d.e(gx, gy, 4.6, 3, vc(0x9a6a44)); d.e(gx + 1, gy + 1, 3, 1.8, cream)
        d.p([(gx - 3, gy - 1), (gx + 2, gy - 1), (gx - 2, gy - 6 - f)], vc(0x6f4a2e)); d.p([(gx + 4, gy - 1), (gx + 7.4, gy), (gx + 4, gy + 1)], .mustard)
        d.e(gx + 2.6, gy - 0.8, 0.6, 0.7, .ink)
    }
}
