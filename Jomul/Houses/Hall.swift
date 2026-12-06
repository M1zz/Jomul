import SwiftUI

// 음악당 — "악기 마을"의 건물 놀이. 조개 무대가 있는 작은 연주회장.
// 지휘자·가수·첼로 연주자·북 치는 아이·무대 고양이가 아침·낮·저녁·밤을 산다.
// 방: 0 조명 다리(바깥), 1 무대, 2 첼로 연습실, 3 북 연습실, 4 분장실, 5 식당, 6 숙소
// 연주회: 무대 왼쪽 보면대를 누르면 모두 악기를 들고 모여 한 곡(네 마디 돌림 가락 두 바퀴)을 연주한다.
//         연주 중에 연주자를 톡 치면 독주, 무대에서 집어내면 그 악기 소리가 빠진다. 곡은 셋, 켤 때마다 바뀐다.
// 확인용: JOMUL_PLAY=hall, JOMUL_HOUSE=0…3(때),
//         JOMUL_HOUSE_STORY=concert|solo|pick|bow|snack|metro|cello|drum|horn|tamb|mirror|puff|flower|piano|jar|lullaby|lights|poster|bridge|gift|hug|waltz|duet|pet

extension Play {
    static let hall = Play(id: "hall", name: "음악당", hint: "연주자들이 모여 연주회를 열어요.",
                           make: { HallModel() }, icon: HallModel.icon)
}

final class HallModel: HouseModel {
    // 등장인물과 방 번호
    private let conductor = 0, singer = 1, cellist = 2, drummer = 3, cat = 4
    private let bridge = 0, boards = 1, practiceA = 2, practiceB = 3, dressing = 4, dining = 5, bedroom = 6
    private let seats = [0.3, 0.48, 0.66, 0.84], beds = [0.13, 0.37, 0.63, 0.87], lampFx = [0.2, 0.5, 0.8]
    private let hues: [UInt32] = [0xffe08a, 0xf7a6c0, 0x9bdcf0, 0xb7f0b0, 0xd8b8ff]
    private var folk: [Int] { [conductor, singer, cellist, drummer] }

    // 연주회
    private struct Song {
        let tempo: Double                 // 분당 박
        let chords: [Int]                 // 마디마다 화음(0 도, 1 라, 2 파, 3 솔)
        let tune: [[Int]]                 // 마디마다 여덟 박, PENTA 번호(-1은 쉼)
        let kick: [Int], snare: [Int]
    }
    private let songs = [
        Song(tempo: 104, chords: [0, 1, 2, 3],
             tune: [[5, -1, 7, 5, 8, -1, 7, -1], [4, -1, 5, 7, 4, -1, -1, -1], [5, 7, 8, -1, 7, 5, 4, -1], [6, -1, 3, 6, 8, -1, -1, -1]],
             kick: [0, 4], snare: [2, 6]),
        Song(tempo: 116, chords: [0, 2, 3, 0],
             tune: [[7, 7, 8, -1, 7, -1, 5, -1], [5, 5, 7, -1, 5, -1, 4, -1], [6, -1, 8, 6, 3, -1, 6, -1], [5, -1, -1, 7, 5, -1, -1, -1]],
             kick: [0, 3, 4], snare: [2, 6]),
        Song(tempo: 92, chords: [1, 2, 0, 3],
             tune: [[4, -1, 5, -1, 7, -1, 5, 4], [5, -1, -1, 4, 2, -1, -1, -1], [2, 3, 5, -1, 7, -1, 5, -1], [6, -1, 3, -1, 6, -1, -1, -1]],
             kick: [0, 5], snare: [4]),
    ]
    private let bass = [130.81, 110.0, 87.31, 98.0]
    private let tones: [[Double]] = [[261.63, 329.63, 392], [220, 261.63, 329.63], [174.61, 220, 261.63], [196, 246.94, 293.66]]
    private var playing = false, tick8 = -9, song = 0, soloist = -1, soloLeft = 0
    private var timer: Timer?
    private var lastStep = 0.0                                   // 화면이 살아 있는지(닫히면 연주를 멈춘다)
    private var pulse = [Double](repeating: 9, count: 5)         // 연주자마다 마지막으로 소리 낸 뒤 지난 시간
    private var beatK = 9.0, quarter = 0.6                       // 지휘봉: 지난 박에서 지난 시간, 한 박의 길이

    // 물건들(숫자는 누른 뒤 지난 시간. 9는 가만히 있는 상태)
    private var standK = 9.0, clapK = 9.0, pianoK = 9.0, catWalk = 0.0, catAcc = 0.0, catOn = false
    private var celloK = 9.0, posterK = 9.0, metroN = 0, metroT = 0.0, metroK = 9.0
    private var drumK = 9.0, hornK = 9.0, tambK = 9.0
    private var mirrorK = 9.0, puffK = 9.0, vaseK = 9.0
    private var triK = 9.0, jarK = 9.0, plates = [1, 2, 0, 1], clink = [9.0, 9.0, 9.0, 9.0], munchAcc = 0.0   // 접시: 0 빈 접시, 1 과자, 2 케이크
    private var boxK = 9.0, lightsK = 9.0, hue = 0, humAcc = 0.0
    private var wasOn: Set<Int> = []

    deinit { timer?.invalidate() }

    // MARK: 등장인물·방·하루

    override func build() {
        let white = vc(0xfbf6ea)
        cast = [
            // 지휘자: 검은 연미복에 빨간 나비넥타이, 부스스한 흰 머리, 콧수염
            .person(tall: 0.44, voice: 196, HLook(
                robe: 0x2f3442,
                trim: { g, h in
                    g.fill(hpoly([(-h * 0.07, -h * 0.56), (h * 0.07, -h * 0.56), (0, -h * 0.2)]), with: .color(white))
                    for s in [-1.0, 1.0] { g.fill(hpoly([(0, -h * 0.47), (s * h * 0.07, -h * 0.51), (s * h * 0.07, -h * 0.43)]), with: .color(.coral)) }
                    for y in [-0.3, -0.38] { g.fill(ellipsePath(0, h * y, h * 0.014, h * 0.014), with: .color(vc(0x2f3442))) }
                },
                back: { g, r in for s in [-1.0, 1.0] { g.fill(ellipsePath(s * r * 0.86, -r * 0.2, r * 0.46, r * 0.6), with: .color(white)) } },
                top: { g, r in
                    var c = g; c.clip(to: ellipsePath(0, 0, r, r))
                    c.fill(ellipsePath(0, -r * 0.92, r * 1.1, r * 0.5), with: .color(white))
                },
                face: { g, r in for s in [-1.0, 1.0] { g.fill(ellipsePath(s * r * 0.2, r * 0.42, r * 0.24, r * 0.1, s * 0.3), with: .color(vc(0xd9d3c8))) } })),
            // 가수: 장밋빛 드레스에 금빛 반짝이, 긴 갈색 머리에 꽃
            .person(tall: 0.4, voice: 523.25, HLook(
                robe: 0xd94f6a,
                trim: { g, h in
                    for (x, y) in [(-0.1, -0.1), (0.08, -0.2), (-0.03, -0.32), (0.14, -0.06), (-0.16, -0.24)] { g.fill(ellipsePath(h * x, h * y, h * 0.018, h * 0.018), with: .color(.mustard)) }
                    g.fill(hbox(-h * 0.25, -h * 0.06, h * 0.5, h * 0.06), with: .color(vc(0xb83a56)))
                    g.fill(ellipsePath(0, -h * 0.57, h * 0.13, h * 0.05), with: .color(white))
                },
                back: { g, r in
                    g.fill(ellipsePath(0, -r * 0.1, r * 1.14, r * 1.1), with: .color(vc(0x6e4a2e)))
                    for s in [-1.0, 1.0] { g.fill(ellipsePath(s * r * 0.92, r * 0.7, r * 0.34, r * 0.9), with: .color(vc(0x6e4a2e))) }
                },
                top: { g, r in
                    var c = g; c.clip(to: ellipsePath(0, 0, r, r))
                    c.fill(ellipsePath(-r * 0.3, -r * 0.82, r * 1.2, r * 0.6, -0.2), with: .color(vc(0x6e4a2e)))
                },
                hat: { g, r in
                    for k in 0..<5 { let a = Double(k) * TAU / 5; g.fill(ellipsePath(r * 0.72 + cos(a) * r * 0.2, -r * 0.62 + sin(a) * r * 0.2, r * 0.16, r * 0.16), with: .color(.mustard)) }
                    g.fill(ellipsePath(r * 0.72, -r * 0.62, r * 0.13, r * 0.13), with: .color(white))
                })),
            // 첼로 연주자: 초록 옷에 갈색 조끼, 보라 베레모, 동그란 안경, 갈색 수염
            .person(tall: 0.42, voice: 130.81, HLook(
                robe: 0x3f8f7c,
                trim: { g, h in
                    for s in [-1.0, 1.0] { g.fill(hpoly([(s * h * 0.03, -h * 0.56), (s * h * 0.16, -h * 0.56), (s * h * 0.2, -h * 0.12), (s * h * 0.03, -h * 0.12)]), with: .color(vc(0x8a5c36))) }
                    for y in [-0.2, -0.3, -0.4] { g.fill(ellipsePath(h * 0.05, h * y, h * 0.014, h * 0.014), with: .color(.mustard)) }
                },
                hat: { g, r in
                    g.fill(ellipsePath(-r * 0.1, -r * 0.84, r * 1.05, r * 0.42, -0.12), with: .color(.plum))
                    g.fill(ellipsePath(-r * 0.1, -r * 1.24, r * 0.1, r * 0.1), with: .color(vc(0x7a5fb0)))
                },
                beard: { g, r in g.fill(ellipsePath(0, r * 0.7, r * 0.72, r * 0.42), with: .color(vc(0x8a5c36))) },
                face: { g, r in
                    for s in [-1.0, 1.0] { g.stroke(ellipsePath(s * r * 0.38, r * 0.05, r * 0.24, r * 0.24), with: .color(.ink), lineWidth: max(1, r * 0.07)) }
                    g.stroke(hseg(-r * 0.14, r * 0.05, r * 0.14, r * 0.05), with: .color(.ink), lineWidth: max(1, r * 0.07))
                })),
            // 북 치는 아이: 파란 줄무늬 노란 옷, 빨간 챙 모자
            .person(tall: 0.3, voice: 392, HLook(
                robe: 0xf5c93a,
                trim: { g, h in for y in [-0.14, -0.3, -0.46] { g.fill(hbox(-h * 0.25, h * y, h * 0.5, h * 0.07), with: .color(.sky)) } },
                top: { g, r in
                    var c = g; c.clip(to: ellipsePath(0, 0, r, r))
                    c.fill(ellipsePath(0, -r * 0.8, r * 1.1, r * 0.5), with: .color(vc(0x4a2f25)))
                },
                hat: { g, r in
                    g.fill(ellipsePath(0, -r * 0.7, r * 0.96, r * 0.56), with: .color(.coral))
                    g.fill(hbox(r * 0.1, -r * 0.6, r * 1.2, r * 0.2, r * 0.1), with: .color(vc(0xb8452f)))
                    g.fill(ellipsePath(0, -r * 1.22, r * 0.12, r * 0.12), with: .color(white))
                })),
            // 무대 고양이
            .animal(size: 0.12, speed: 1.2, roams: true, say: { S.mew() }, paint: HallModel.paintCat),
        ]
        rooms = [
            // 0 조명 다리: 무대 위에 걸린 트인 다리. 올라선 인형이 무대로 조명을 비춘다
            HRoom(wall: nil, shade: nil, walk: 0.1...0.9),
            // 1 무대: 조개 모양 뒷벽, 왼쪽에 보면대, 오른쪽에 피아노(건반 위·뚜껑 위는 고양이 자리)
            HRoom(wall: 0xf6e7c8, walk: 0.14...0.74,
                  spots: [HSpot(0.87, lift: 0.3, only: [cat]), HSpot(0.87, .nap, lift: 0.54, only: [cat])]),
            // 2 첼로 연습실
            HRoom(wall: 0xdbe8d0, lamp: 0.5, lampTint: .sage, spots: [HSpot(0.46, .busy(2))]),
            // 3 북 연습실(악기 선반)
            HRoom(wall: 0xf3dcc0, lamp: 0.5, lampTint: .mustard, spots: [HSpot(0.46, .busy(3))]),
            // 4 분장실
            HRoom(wall: 0xf4d6de, lamp: 0.58, lampTint: .plum, spots: [HSpot(0.5, .busy(4))]),
            // 5 식당
            HRoom(wall: 0xf2e3c4, lamp: 0.34, spots: seats.map { HSpot($0, .eat) }),
            // 6 숙소
            HRoom(wall: 0xd9d3ea, window: 0.25, lamp: 0.75, lampTint: .sky, spots: beds.map { HSpot($0, .sleep) }),
        ]
        // 세로: 왼쪽 계단 탑 옆으로 다섯 층(조명 다리·무대·숙소는 넓게). 가로: 왼쪽에 무대, 오른쪽에 방들
        layTall = HLayout(grid: [[0, 0], [1, 1], [2, 3], [4, 5], [6, 6]], shaft: 0, top: 0.2, bottom: 0.95)
        layWide = HLayout(grid: [[0, 0, 2, 3, 4], [1, 1, 5, 6, 6]], shaft: 2, side: 0.1, top: 0.29, bottom: 0.9)
        plan = [
            // 아침: 지휘자·가수·아이는 아침을 먹고, 첼로 연주자는 일찍부터 연습, 고양이는 식탁 밑
            [.spot(dining, 0), .spot(dining, 1), .spot(practiceA, 0), .spot(dining, 3), .at(dining, 0.14)],
            // 낮: 지휘자는 빈 무대에서 지휘 연습, 가수는 분장실, 첼로와 북은 저마다 연습실
            [.at(boards, 0.2, .busy(0)), .spot(dressing, 0), .spot(practiceA, 0), .spot(practiceB, 0), .at(practiceB, 0.74)],
            // 저녁: 지휘자가 다리에서 조명을 비추고 가수가 무대에서 노래, 둘은 저녁을 먹는다
            [.at(bridge, 0.36), .at(boards, 0.36, .busy(1)), .spot(dining, 2), .spot(dining, 3), .at(boards, 0.6)],
            // 밤: 악기는 케이스에, 모두 숙소에서 자고 고양이는 피아노 위에서 낮잠
            [.spot(bedroom, 0), .spot(bedroom, 1), .spot(bedroom, 2), .spot(bedroom, 3), .spot(boards, 1)],
        ]
        pairs = [
            HPair(conductor, singer) { [unowned self] a, b in                                                  // 지휘자와 가수: 꽃다발을 건넨다
                give(a, b, 0) { [unowned self] in hop(b); play(b, .cheer); let p = above(b); hearts(p.x, p.y, 3); S.glass(PENTA[8], 0.5) }
            },
            HPair(singer, drummer) { [unowned self] a, b in hug(a, b) },                                       // 가수와 아이: 꼭 안아 준다
            HPair(conductor, cellist, snug: 0.36) { [unowned self] a, b in dance(a, b, [5, 7, 8, 7, 5, 4, 5]) },   // 지휘자와 첼로 연주자: 왈츠
            HPair(cellist, drummer, snug: 0.3) { [unowned self] a, b in duet(a, b) },                          // 첼로 연주자와 아이: 손뼉 장단 맞추기
            HPair(cat, nil) { [unowned self] a, b in pet(a, b) },                                              // 고양이와 누구든: 쓰다듬는다
        ]
        ground = (0x8fd6a0, 0xa9e4ad)
    }

    override func phaseChanged() {
        stopBand(); metroN = 0; catWalk = 0
        if phase == 0 { plates = [1, 2, 0, 1] }
    }
    override var busyNow: Bool { playing || metroN > 0 || catWalk > 0 }

    // MARK: 연주회

    private var band: [Int: HPlace] {
        [conductor: .at(boards, 0.2, .busy(0)), singer: .at(boards, 0.36, .busy(1)), cellist: .at(boards, 0.48, .busy(2)), drummer: .at(boards, 0.61, .busy(3)), cat: .spot(boards, 0)]
    }

    /// 보면대: 모두 악기를 들고 무대에 모인다. 다 모이면 지휘자가 하나-둘-셋-넷을 세고 곡이 시작된다
    private func startConcert() {
        standK = 0; S.tick(6); S.wood(PENTA[7], 0.4); Haptic.buzz(8)
        guard !telling("concert") else { return }
        stopBand()
        let s = songs[song % songs.count], e = 30 / s.tempo
        begin(HTale(id: "concert", room: boards, places: band, pace: 1.35, lead: conductor, sleepy: true, beats: [
            HBeat(.gathered(12)) { [unowned self] in strike() },
            HBeat(.after(73 * e + 0.7)) { [unowned self] in finale() },
            HBeat(.after(3)) {},
        ]))
        // 첼로와 북은 들고 간다
        if dolls[cellist].held == nil, !(here(cellist, boards)) { dolls[cellist].prop = 1 }
        if dolls[drummer].held == nil, !(here(drummer, boards)) { dolls[drummer].prop = 2 }
    }
    /// 지휘봉을 든다: 박을 세기 시작한다
    private func strike() {
        stopBand()
        let s = songs[song % songs.count]
        quarter = 60 / s.tempo
        for i in dolls.indices { dolls[i].drowsy = 0 }
        if here(conductor, boards) { hop(conductor) }
        playing = true; tick8 = -9; soloist = -1; lastStep = CACurrentMediaTime()
        let t = Timer(timeInterval: quarter / 2, repeats: true) { [weak self] _ in self?.beat() }
        t.tolerance = 0.004
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }
    private func stopBand() {
        timer?.invalidate(); timer = nil
        if playing { song += 1 }          // 다음에 켜면 다른 곡
        playing = false; soloist = -1
    }
    /// 그 연주자가 지금 소리를 내는가(무대에 서 있고, 누가 독주 중이면 그 사람만)
    private func sounds(_ i: Int) -> Bool { here(i, boards) && (soloist < 0 || soloist == i) }
    /// 소리를 낸 연주자는 통 하고 튄다
    private func bump(_ i: Int, _ k: Double = 0.045) { pulse[i] = 0; dolls[i].up += m * k }

    /// 여덟 번째 음표마다
    private func beat() {
        guard telling("concert"), CACurrentMediaTime() - lastStep < 0.5 else { stopBand(); return }
        tick8 += 1
        if tick8 % 2 == 0 { beatK = 0 }
        if tick8 < 0 {                    // 하나, 둘, 셋, 넷
            if tick8 % 2 == 0 { S.tick(tick8 == -2 ? 6 : 2); if here(conductor, boards) { bump(conductor, 0.03) } }
            return
        }
        if tick8 >= 64 {                  // 마지막 화음
            soloist = -1
            if sounds(conductor) { S.bell(1046.5, 0.35); bump(conductor) }
            if sounds(singer) { S.glass(PENTA[5], 0.6); bump(singer) }
            if sounds(cellist) { S.pluck(130.81, 0.7); S.pluck(196, 0.4); bump(cellist) }
            if sounds(drummer) { S.drum(82, 0.6); S.cymbal(0.35); bump(drummer) }
            if sounds(cat) { S.wood(PENTA[7], 0.5); bump(cat) }
            Haptic.buzz(8)
            stopBand(); return
        }
        let s = songs[song % songs.count], bar = (tick8 / 8) % 4, i = tick8 % 8, chord = s.chords[bar], again = tick8 >= 32
        let note = s.tune[bar][i]
        if soloist >= 0 {
            soloLeft -= 1
            if i % 4 == 0 { S.tick(2) }   // 독주 동안에는 딸깍 소리가 박을 지킨다
            solo(bar, i, chord, note)
            if soloLeft <= 0 || !here(soloist, boards) {
                soloist = -1
                for k in present(boards) { hop(k, delay: Double(k) * 0.05) }
            }
            return
        }
        if sounds(drummer) {
            if s.kick.contains(i) { S.drum(82, 0.55); bump(drummer) }
            if s.snare.contains(i) { S.drum(190, 0.4); bump(drummer) }
            if i == 0, bar == 0 { S.cymbal(0.28) }
        }
        if sounds(cellist) {
            if i == 0 { S.pluck(bass[chord], 0.62); bump(cellist) }
            else if i % 2 == 0 { S.pluck(tones[chord][(i / 2 + bar) % 3] * 0.5, 0.4); bump(cellist, 0.03) }
        }
        if sounds(singer), note >= 0 {
            S.glass(PENTA[note], 0.55); bump(singer)
            if i % 4 == 0 { let p = above(singer); emit(.note, p.x + m * 0.1, p.y + m * 0.1, vx: 18, vy: -40, life: 1.1, size: 3.5, free: true) }
        }
        if sounds(cat) {                  // 피아노: 첫 바퀴는 화음만, 둘째 바퀴는 가락 사이를 메운다
            if i == 2 || i == 6 { S.wood(tones[chord][(i / 2 + bar) % 3] * 2, 0.34); bump(cat, 0.035) }
            else if again, note < 0, i % 2 == 1 { S.wood(tones[chord][(i + bar) % 3] * 2, 0.26); bump(cat, 0.03) }
        }
        if sounds(conductor) {
            if i == 0 { S.bell(tones[chord][0] * 4, 0.28); bump(conductor, 0.03) }
            else if again, i == 4, note >= 0 { S.bell(PENTA[note] * 2, 0.2) }
        }
    }
    /// 독주: 그 사람만 한 마디 반쯤 마음껏 연주한다
    private func solo(_ bar: Int, _ i: Int, _ chord: Int, _ note: Int) {
        guard here(soloist, boards) else { return }
        switch soloist {
        case singer: S.glass(note >= 0 ? PENTA[note] : tones[chord][i % 3] * 2, 0.6)
        case cellist: S.pluck(tones[chord][i % 3] * (i % 4 == 0 ? 0.5 : 1), 0.55)
        case drummer: S.drum([82, 190, 140, 190, 82, 82, 190, 140][i], 0.5); if i == 7 { S.cymbal(0.25) }
        case cat: S.wood(PENTA[Int.random(in: 2...9)] * (i % 3 == 0 ? 2 : 1), 0.45)
        default: if i % 2 == 0 { S.bell(tones[chord][(i / 2) % 3] * 4, 0.3) } else { return }
        }
        bump(soloist, 0.06)
        if i % 2 == 0 { let p = above(soloist); emit(.note, p.x, p.y + m * 0.06, vx: Double.random(in: -24...24), vy: -44, life: 1.1, size: 3.5, free: true) }
    }
    /// 연주 중에 연주자를 톡 쳤다: 그 사람의 독주
    private func startSolo(_ i: Int) {
        guard playing, tick8 >= 0, tick8 < 44, soloist < 0, here(i, boards) else { return }
        let at = tick8 % 8
        soloist = i; soloLeft = 15 - at + (at > 3 ? 8 : 0)   // 마디 끝에서 끝난다(한 마디 반에서 두 마디 반)
        for k in present(boards) where k != i { play(k, .look) }
        let p = above(i); stars(p.x, p.y, 5)
    }
    /// 곡이 끝났다: 모두 만세
    private func finale() {
        stopBand()
        for i in present(boards) { hop(i, delay: Double(i) * 0.07); play(i, .cheer) }
        let p = at(boards, 0.5, up: 0.8)
        stars(p.x, p.y, 8); tune(p.x, p.y, 3)
        notes([PENTA[5], PENTA[7], PENTA[9]], gap: 0.09) { S.glass($0, 0.45) }
        Haptic.buzz(7)
    }

    /// 금빛 별: 박수가 터지고 모두 무대 앞에 나와 인사한다. 가수에게 꽃다발이 날아온다
    private func applaud() {
        clapK = 0; Haptic.buzz(8)
        for k in 0..<22 { DispatchQueue.main.asyncAfter(deadline: .now() + Double(k) * 0.075 + Double.random(in: 0...0.04)) { S.tick(Int.random(in: 0...4)) } }
        guard !telling("bow") else { return }
        stopBand()
        begin(HTale(id: "bow", room: boards, places: [conductor: .at(boards, 0.24), singer: .at(boards, 0.4), cellist: .at(boards, 0.55), drummer: .at(boards, 0.69), cat: .at(boards, 0.14)],
                    pace: 1.4, sleepy: true, beats: [
            HBeat(.gathered(10)) { [unowned self] in bow() },
            HBeat(.after(1.6)) { [unowned self] in    // 꽃다발
                let who = [singer, conductor, cellist, drummer].first { here($0, boards) } ?? singer
                toss(0, from: at(boards, 0.02, up: 0.1), toDoll: who, dur: 0.9) { [unowned self] in
                    hop(who); play(who, .cheer); let p = above(who); hearts(p.x, p.y, 3); S.pop()
                }
            },
            HBeat(.after(1.8)) { [unowned self] in    // 한 번 더 인사
                bow()
                let p = at(boards, 0.5, up: 0.8); stars(p.x, p.y, 8)
                if here(cat, boards) { play(cat, .tilt); say(cat) }
            },
            HBeat(.after(2.4)) {},
        ]))
    }
    private func bow() {
        for i in present(boards) where cast[i].isPerson { dolls[i].lean = 1; play(i, .hug) }
        notes([PENTA[7], PENTA[5]], gap: 0.2) { S.glass($0, 0.45) }
        for k in 0..<10 { DispatchQueue.main.asyncAfter(deadline: .now() + Double(k) * 0.08) { S.tick(Int.random(in: 0...4)) } }
    }

    /// 피아노: 고양이가 건반 위로 뛰어올라 걷는다. 엉뚱한 소리에 모두 깜짝
    private func tapPiano(_ k: Int) {
        pianoK = 0; S.wood(PENTA[clamp(k, 0, 9)], 0.5); Haptic.buzz(5)
        if playing { startSolo(cat); return }
        guard !telling("concert") else { return }
        if here(cat, boards), dolls[cat].goal.spot == 0 { clonk(); return }
        if isAsleep(cat) { dolls[cat].awake = 4; play(cat, .startle) }
        send(cat, .spot(boards, 0), stay: 6, pace: 1.7, wait: 0.2)
    }
    private func clonk() {
        guard catWalk <= 0 else { return }
        catWalk = 2.2; catAcc = 1
        stay(cat, 5)
        for i in folk where !isAsleep(i) && dolls[i].held == nil { play(i, .startle); hop(i, delay: 0.1 + Double(i) * 0.06) }
        Haptic.buzz(7)
    }

    // MARK: 방마다의 이야기

    /// 식당 세모 종: 간식 시간. 모두 식탁에 모이면 접시가 차례로 차려지고, 고양이도 얻어먹으러 온다
    private func ringTriangle() {
        triK = 0; Haptic.buzz(8)
        notes([1568, 2093, 1568], gap: 0.15) { S.bell($0, 0.4) }
        let p = at(dining, 0.12, up: 0.6)
        tune(p.x, p.y, 2)
        guard !telling("snack") else { return }
        stopBand()
        plates = [0, 0, 0, 0]
        begin(HTale(id: "snack", room: dining,
                    places: [conductor: .spot(dining, 0), singer: .spot(dining, 1), cellist: .spot(dining, 2), drummer: .spot(dining, 3), cat: .at(dining, 0.12)],
                    pace: 1.2, sleepy: true, beats: [
            HBeat(.gathered(12)) { [unowned self] in serve(0) },
            HBeat(.after(0.3)) { [unowned self] in serve(1) },
            HBeat(.after(0.3)) { [unowned self] in serve(2) },
            HBeat(.after(0.3)) { [unowned self] in    // 잘 먹겠습니다
                serve(3)
                for i in dolls.indices { dolls[i].still = false }
                notes([PENTA[5], PENTA[7], PENTA[8]], gap: 0.1) { S.glass($0, 0.4) }
            },
            HBeat(.after(2.4)) { [unowned self] in if here(cat, dining) { play(cat, .tilt); say(cat) } },
            HBeat(.after(5)) { [unowned self] in      // 다 먹었다
                for (i, d) in dolls.enumerated() where d.settled && d.goal.room == dining && d.goal.pose == .eat && planned(i).room != dining {
                    if let s = d.goal.spot { plates[s] = 0; clink[s] = 0 }
                }
                for i in present(dining) { hop(i, delay: Double(i) * 0.05) }
                S.boing(523.25, 0.4); S.glass(PENTA[9], 0.4)
            },
        ]))
        for i in folk { dolls[i].still = true }
    }
    private func serve(_ k: Int) {
        plates[k] = k % 2 == 0 ? 1 : 2; clink[k] = 0
        S.glass(PENTA[5 + k], 0.5); Haptic.buzz(4)
        let p = at(dining, seats[k], up: 0.38)
        stars(p.x, p.y, 2)
    }
    private func fed(_ i: Int) {
        hop(i); play(i, .munch); Haptic.buzz(4)
        let p = above(i)
        hearts(p.x, p.y, 1)
    }

    /// 과자 단지: 뚜껑 소리에 아이가 달려와 하나 받아먹고, 고양이도 따라온다
    private func tapJar() {
        jarK = 0; S.glass(PENTA[6], 0.5); S.tick(3); Haptic.buzz(5)
        let from = at(dining, 0.58, up: 0.8)
        if here(drummer, dining) { toss(1, from: from, toDoll: drummer) { [unowned self] in fed(drummer) }; stay(drummer, 4); return }
        send(drummer, .at(dining, 0.58), stay: 5, pace: 1.6, then: { [unowned self] in
            toss(1, from: from, toDoll: drummer, dur: 0.45) { [unowned self] in fed(drummer) }
        })
        send(cat, .at(dining, 0.4), stay: 5, pace: 1.5, wait: 0.9, then: { [unowned self] in play(cat, .tilt); say(cat) })
    }

    /// 첼로: 주인이 와서 한 가락 연습한다
    private func tapCello() {
        celloK = 0; S.pluck(130.81, 0.55); Haptic.buzz(5)
        let phrase = { [unowned self] in
            celloK = 0; hop(cellist)
            notes([0, 2, 3, 4, 3, 2, 0].map { PENTA[$0] * 0.5 }, gap: 0.3) { [weak self] f in S.pluck(f, 0.5); self?.celloK = 0 }
            let p = above(cellist); tune(p.x, p.y)
        }
        if here(cellist, practiceA), dolls[cellist].goal.spot == 0 { stay(cellist, 6); phrase(); return }
        send(cellist, .spot(practiceA, 0), stay: 8, pace: 1.3, then: phrase)
    }

    /// 메트로놈: 똑딱 소리에 온 집 식구가 박에 맞춰 까딱까딱. 첼로 연주자는 연습실로 와서 박마다 한 음씩 켠다
    private func tapMetronome() {
        metroK = 0; Haptic.buzz(5)
        if metroN > 0 { metroN = 0; S.click(false); return }   // 다시 누르면 멈춘다
        metroN = 12; metroT = 0.5
        if !(here(cellist, practiceA) && dolls[cellist].goal.spot == 0) { send(cellist, .spot(practiceA, 0), stay: 8, pace: 1.4) } else { stay(cellist, 7) }
    }
    private func metroTick() {
        metroN -= 1; metroK = 0
        let strong = metroN % 4 == 3
        S.tick(strong ? 6 : 2); S.wood(strong ? 1046.5 : 783.99, 0.22)
        for i in dolls.indices where dolls[i].settled && !isAsleep(i) { dolls[i].up += m * (strong ? 0.05 : 0.035) }
        if here(cellist, practiceA), dolls[cellist].goal.spot == 0 {
            celloK = 0; S.pluck(PENTA[[0, 2, 3, 2, 4, 3, 2, 0, 3, 4, 3, 0][11 - clamp(metroN, 0, 11)]] * 0.5, 0.45)
        }
    }

    /// 악보 그림: 음표가 차례로 울린다
    private func tapPoster() {
        posterK = 0; Haptic.buzz(4)
        notes([4, 5, 7, 8].map { PENTA[$0] }, gap: 0.16) { S.glass($0, 0.4) }
        for i in present(practiceA) { play(i, .look) }
    }

    /// 북: 아이가 달려와 둥둥 친다. 곁에 있던 고양이는 놀라 분장실로 달아난다
    private func tapDrum() {
        drumK = 0; S.drum(110, 0.55); Haptic.buzz(7)
        let roll = { [unowned self] in
            hop(drummer); drumK = 0
            notes([82, 190, 82, 82, 190, 82, 190, 190], gap: 0.2) { [weak self] f in S.drum(f, 0.5); self?.drumK = 0 }
        }
        if dolls[cat].goal.room == practiceB, dolls[cat].held == nil, dolls[cat].errand <= 0 {
            play(cat, .startle); say(cat)
            send(cat, .at(dressing, 0.7), stay: 6, pace: 2, wait: 0.25)
        }
        if here(drummer, practiceB), dolls[drummer].goal.spot == 0 { stay(drummer, 6); roll(); return }
        send(drummer, .spot(practiceB, 0), stay: 8, pace: 1.6, then: roll)
    }

    /// 선반의 나팔: 빰빠라밤! 방 안 식구는 깜짝, 지휘자가 무슨 일인가 들여다보러 온다
    private func tapHorn() {
        hornK = 0; Haptic.buzz(8)
        notes([392, 392, 523.25], gap: 0.17) { S.boing($0, 0.6) }
        let p = at(practiceB, 0.76, up: 0.7)
        tune(p.x, p.y, 2)
        for i in present(practiceB) { play(i, .startle); hop(i) }
        guard !here(conductor, practiceB) else { return }
        send(conductor, .at(practiceB, 0.7), stay: 3.5, pace: 1.5, wait: 0.5, then: { [unowned self] in play(conductor, .look); hop(conductor); say(conductor) })
    }

    /// 탬버린: 찰찰찰
    private func tapTamb() {
        tambK = 0; Haptic.buzz(4)
        notes([2637, 3136, 2637], gap: 0.09) { S.bell($0, 0.18); S.tick(5) }
        for i in present(practiceB) { hop(i, delay: 0.1) }
    }

    /// 분장실 거울: 전구가 켜지고 가수가 와서 목을 푼다(라라라)
    private func tapMirror() {
        mirrorK = 0; S.click(true); S.glass(PENTA[8], 0.4); Haptic.buzz(5)
        let warm = { [unowned self] in
            mirrorK = 0; hop(singer); play(singer, .cheer)
            notes([5, 6, 7, 8, 7, 6, 5].map { PENTA[$0] }, gap: 0.24) { S.glass($0, 0.5) }
            let p = above(singer); tune(p.x, p.y)
        }
        if here(singer, dressing), dolls[singer].goal.spot == 0 { stay(singer, 5); warm(); return }
        send(singer, .spot(dressing, 0), stay: 7, pace: 1.3, then: warm)
    }

    /// 분첩: 하얀 가루가 폴폴. 곁에 있던 식구는 에취
    private func tapPuff() {
        puffK = 0; S.squish(0.4); Haptic.buzz(4)
        let p = at(dressing, 0.26, up: 0.34)
        for _ in 0..<7 { emit(.steam, p.x + Double.random(in: -0.08...0.08) * m, p.y, vx: Double.random(in: -22...30), vy: Double.random(in: -40 ... -14), life: 1.3, size: m * 0.03) }
        for i in present(dressing) {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
                guard let self, self.here(i, self.dressing) else { return }
                self.play(i, .startle); self.hop(i); self.say(i, 0.4)
            }
        }
    }

    /// 꽃병: 지휘자가 와서 꽃 한 송이를 뽑아 가수(자고 있으면 다른 식구)에게 던져 준다
    private func tapVase() {
        vaseK = 0; S.pop(); Haptic.buzz(5)
        send(conductor, .at(dressing, 0.68), stay: 4.5, pace: 1.3, then: { [unowned self] in
            hop(conductor); S.drop(700, 0.4)
            let who = [singer, cellist, drummer].first { !isAsleep($0) && dolls[$0].held == nil } ?? conductor
            toss(0, from: at(dressing, 0.82, up: 0.5), toDoll: who, dur: 0.85) { [unowned self] in
                hop(who); play(who, .cheer); let p = above(who); hearts(p.x, p.y, 2); S.glass(PENTA[8], 0.45)
            }
        })
    }

    /// 오르골: 자장가가 흐르면 숙소에 있던 식구는 하품하고, 아이는 제 침대로 가서 눕는다
    private func playBox() {
        boxK = 0; Haptic.buzz(5)
        notes([7, 5, 4, 5, 7, 9, 7, 4].map { PENTA[$0] }, gap: 0.42) { S.glass($0, 0.4) }
        let p = at(bedroom, 0.5, up: 0.7)
        tune(p.x, p.y, 2)
        for i in present(bedroom) where cast[i].isPerson && dolls[i].goal.pose != .sleep { play(i, .yawn); dolls[i].drowsy = 3 }
        guard !(dolls[drummer].goal.room == bedroom && dolls[drummer].goal.pose == .sleep) else { return }
        guard let bed = ([3, 2, 1, 0] as [Int]).first(where: { s in !dolls.contains { $0.kind != drummer && $0.goal.room == bedroom && $0.goal.spot == s } }) else { return }
        if send(drummer, .spot(bedroom, bed), stay: 12, wait: 1.2) { play(drummer, .yawn); dolls[drummer].drowsy = 6 }
    }

    /// 조명 다리의 등: 색이 바뀌며 무대를 훑고, 아이가 다리로 올라가 조명을 비춘다
    private func tapLamp(_ k: Int) {
        lightsK = 0; hue += 1; S.click(true); Haptic.buzz(6)
        notes([PENTA[5 + k], PENTA[7 + k]], gap: 0.1) { S.glass($0, 0.45) }
        for i in present(boards) { play(i, .look) }
        guard !here(drummer, bridge) else { hop(drummer); return }
        send(drummer, .at(bridge, lampFx[k] + 0.12), stay: 7, pace: 1.6, then: { [unowned self] in hop(drummer); play(drummer, .cheer) })
    }

    /// 첼로 연주자와 아이: 마주 보고 장단을 주고받는다
    private func duet(_ a: Int, _ b: Int) {
        play(a, .dance); play(b, .dance)
        for (k, f) in [130.81, 0, 196, 0, 130.81, 0, 196, 196].enumerated() {
            DispatchQueue.main.asyncAfter(deadline: .now() + Double(k) * 0.22) { if f > 0 { S.pluck(f, 0.5) } else { S.drum(190, 0.4) } }
        }
        let p = above(a), q = above(b)
        tune((p.x + q.x) / 2, min(p.y, q.y))
    }

    // MARK: 누르기

    override func tap(_ room: Int, _ p: HTap) {
        switch room {
        case bridge:
            if let k = lampFx.indices.first(where: { p.hit(lampFx[$0], up: 0.36, r: 0.2) }) { tapLamp(k) }
        case boards:
            let pw = pianoW(p.w / p.m) * p.m
            if p.hit(0.07, up: 0.36, r: 0.24) { startConcert() }
            else if p.wall(0.5, 0.2, r: 0.2) { applaud() }
            else if abs(p.lx - p.w * 0.87) < pw / 2 + 6, p.up < p.m * 0.62 { tapPiano(Int((p.lx - (p.w * 0.87 - pw / 2)) / pw * 10)) }
        case practiceA:
            if p.hit(0.24, up: 0.3, r: 0.2) { tapCello() }
            else if p.hit(0.8, up: 0.3, r: 0.2) { tapMetronome() }
            else if p.wall(0.56, 0.36, r: 0.2) { tapPoster() }
        case practiceB:
            if p.hit(0.22, up: 0.2, r: 0.2) { tapDrum() }
            else if p.wall(0.76, 0.4, r: 0.2) { tapHorn() }
            else if p.wall(0.22, 0.3, r: 0.16) { tapTamb() }
        case dressing:
            if p.wall(0.26, 0.34, r: 0.18) { tapMirror() }
            else if p.hit(0.26, up: 0.26, r: 0.16) { tapPuff() }
            else if p.hit(0.84, up: 0.4, r: 0.2) { tapVase() }
        case dining:
            if p.wall(0.12, 0.36, r: 0.17) { ringTriangle() }
            else if p.wall(0.58, 0.24, r: 0.16) { tapJar() }
            else if p.up > m * 0.2, p.up < m * 0.44, let i = seats.indices.min(by: { abs(seats[$0] * p.w - p.lx) < abs(seats[$1] * p.w - p.lx) }), abs(seats[i] * p.w - p.lx) < m * 0.14 {
                plates[i] = (plates[i] + 1) % 3; clink[i] = 0
                S.glass(PENTA[5 + i], 0.5); Haptic.buzz(4)
                for j in present(dining) where plates[i] != 0 && dolls[j].goal.spot == i { hop(j); S.crunch(0.2) }
            }
        default:
            if p.wall(0.5, 0.4, r: 0.17) { playBox() }
            else if p.up < m * 0.3 { S.squish(0.4); Haptic.buzz(3) }   // 폭신한 이불
        }
    }

    /// (확인용) JOMUL_HOUSE_STORY=<이름>: 시작 2초 뒤 손 없이 벌어진다
    override func demo(_ name: String) -> [(Double, () -> Void)] {
        func go(_ f: @escaping (HallModel) -> Void) -> () -> Void { { [unowned self] in f(self) } }
        switch name {
        case "concert": return [(2, go { $0.startConcert() })]
        case "solo": return [(2, go { $0.startConcert() }), (15, go { $0.startSolo($0.cellist) })]
        case "pick": return [(2, go { $0.startConcert() }), (13, go { $0.place($0.drummer, $0.dining, 0.5) })]
        case "bow": return [(2, go { $0.applaud() })]
        case "snack": return [(2, go { $0.ringTriangle() })]
        case "metro": return [(2, go { $0.tapMetronome() })]
        case "cello": return [(2, go { $0.tapCello() })]
        case "drum": return [(2, go { $0.tapDrum() })]
        case "horn": return [(2, go { $0.tapHorn() })]
        case "tamb": return [(2, go { $0.tapTamb() })]
        case "mirror": return [(2, go { $0.tapMirror() })]
        case "puff": return [(2, go { $0.tapPuff() })]
        case "flower": return [(2, go { $0.tapVase() })]
        case "piano": return [(2, go { $0.tapPiano(4) })]
        case "jar": return [(2, go { $0.tapJar() })]
        case "lullaby": return [(2, go { $0.playBox() })]
        case "lights": return [(2, go { $0.tapLamp(1) })]
        case "poster": return [(2, go { $0.tapPoster() })]
        case "bridge": return [(2, go { $0.place($0.singer, $0.bridge, 0.6) })]
        case "gift": return [(2, go { $0.beside($0.singer, $0.conductor) })]
        case "hug": return [(2, go { $0.beside($0.drummer, $0.singer) })]
        case "waltz": return [(2, go { $0.place($0.conductor, $0.practiceA, 0.7) })]
        case "duet": return [(2, go { $0.place($0.drummer, $0.practiceA, 0.72) })]
        case "pet": return [(2, go { $0.place($0.cat, $0.practiceA, 0.64) })]
        default: return []
        }
    }

    // MARK: 물건들의 시간

    override func step(_ dt: Double) {
        lastStep = CACurrentMediaTime()
        standK += dt; clapK += dt; pianoK += dt; celloK += dt; posterK += dt; metroK += dt; drumK += dt; hornK += dt; tambK += dt
        mirrorK += dt; puffK += dt; vaseK += dt; triK += dt; jarK += dt; boxK += dt; lightsK += dt; beatK += dt
        for i in pulse.indices { pulse[i] += dt }
        for i in clink.indices { clink[i] += dt }
        // 톡 친 인형(틀이 잠깐 깨워 둔다)을 알아채 독주를 시킨다
        for i in dolls.indices where dolls[i].awake > 2.95 { dolls[i].awake = 2.9; startSolo(i) }
        // 연주회: 무대에 닿으면 들고 온 악기를 잡는다. 아이가 무대 다른 곳에 내려놓아도 제 악기를 잡는다
        if telling("concert") {
            for (n, i) in folk.enumerated() where dolls[i].settled && dolls[i].goal.room == boards {
                dolls[i].prop = 0
                if dolls[i].goal.pose == .stand { dolls[i].goal.pose = .busy(n) }
            }
            if here(cat, boards), dolls[cat].goal.spot != 0, dolls[cat].errand <= 0 { dolls[cat].goal = goal(.spot(boards, 0)) }
        }
        // 메트로놈
        if metroN > 0 {
            metroT += dt
            if metroT >= 0.5 { metroT -= 0.5; metroTick() }
        }
        // 고양이가 건반에 올라섰다
        let on = here(cat, boards) && dolls[cat].goal.spot == 0
        if on, !catOn, !telling("concert"), T > 1 { clonk() }
        catOn = on
        if catWalk > 0 {
            catWalk -= dt; catAcc += dt * 5
            if catAcc >= 1, on {
                catAcc = 0; pianoK = 0
                S.wood(PENTA[Int.random(in: 0...9)] * [0.5, 1, 2][Int.random(in: 0...2)], 0.42)
                dolls[cat].up += m * 0.035; dolls[cat].face *= -1
            }
        }
        // 조명 다리에 새로 올라선 인형: 딸깍, 무대에 빛이 떨어진다
        let now = Set(present(bridge))
        for i in now.subtracting(wasOn) where T > 1 {
            S.click(true); S.glass(PENTA[5 + i], 0.4)
            let p = at(boards, 0, up: 0.1)
            stars(dolls[i].x, p.y, 4)
            for j in present(boards) where abs(dolls[j].x - dolls[i].x) < m * 0.36 { hop(j); play(j, .look) }
        }
        wasOn = now
        // 저녁 무대에서 혼자 노래하는 가수
        if !playing, here(singer, boards), dolls[singer].goal.pose == .busy(1) {
            humAcc += dt
            if humAcc > 1.7 { humAcc = 0; let p = above(singer); emit(.note, p.x + m * 0.12, p.y + m * 0.12, vx: 14, vy: -30, life: 1.3, size: 3.2, free: true) }
        }
        // 간식 시간: 냠냠
        if telling("snack"), stage >= 4 {
            munchAcc += dt
            if munchAcc > 0.5, dolls.contains(where: { $0.settled && $0.goal.room == dining && $0.goal.pose == .eat }) { munchAcc = 0; S.crunch(0.16 + Double.random(in: 0...0.08)) }
        }
    }

    private var hasCello: Bool { dolls[cellist].prop == 1 || (dolls[cellist].settled && dolls[cellist].goal.pose == .busy(2)) }
    private var hasDrum: Bool { dolls[drummer].prop == 2 || (dolls[drummer].settled && dolls[drummer].goal.pose == .busy(3)) }
    private func pianoW(_ w: Double) -> Double { min(0.6, w * 0.24) }
    private var stageLit: Bool { playing || telling("bow") || phase == 2 }

    // MARK: 건물 겉과 불빛

    /// 조개 부채꼴(가운데 아래 cx·base, 반지름 rx·ry)
    private func fan(_ ctx: GraphicsContext, _ cx: Double, _ base: Double, _ rx: Double, _ ry: Double, _ a: UInt32, _ b: UInt32, rim: Double) {
        let n = 9
        for k in 0..<n {
            let a0 = Double.pi * Double(k) / Double(n), a1 = Double.pi * Double(k + 1) / Double(n), am = (a0 + a1) / 2, c = vc(k % 2 == 0 ? a : b)
            ctx.fill(ellipsePath(cx - cos(am) * rx * 0.97, base - sin(am) * ry * 0.97, (rx + ry) * 0.09, (rx + ry) * 0.09), with: .color(c))
            var pts: [(Double, Double)] = [(cx, base)]
            for j in 0...4 { let q = a0 + (a1 - a0) * Double(j) / 4; pts.append((cx - cos(q) * rx, base - sin(q) * ry)) }
            ctx.fill(hpoly(pts), with: .color(c))
        }
        if rim > 0 {
            for k in 1..<n { let q = Double.pi * Double(k) / Double(n); ctx.stroke(hseg(cx, base, cx - cos(q) * rx, base - sin(q) * ry), with: .color(vc(0xfff4dc, 0.5)), lineWidth: rim) }
        }
        Pen(g: ctx, k: 1).dome(cx, base, rx * 0.16, ry * 0.16, .mustard)
    }

    override func paintShell(_ ctx: GraphicsContext) {
        let rb = rect(bridge), rs = rect(boards), wall = vc(0xf6ecd6), edge = vc(0xe0cfae), roof = Color.coral
        let y1 = Double(rs.minY) - slab
        // 조명 다리 뒤로 솟은 조개 지붕
        let cx = Double(rb.midX), ry = min(rh * 0.97, y1 + slab - 12)
        fan(ctx, cx, y1 + slab, Double(rb.width) / 2 + 8, ry, 0x3fa7a0, 0x57b9b0, rim: 2)
        Pen(g: ctx, k: 1).star(cx, y1 + slab - ry - 9, 9, .mustard, sin(T * 0.8) * 0.2)
        // 아래층 몸채
        ctx.fill(hbox(bx - 10, y1, bw + 20, bottom - y1 + 2, 6), with: .color(wall))
        ctx.fill(hbox(bx - 10, y1, bw + 20, 5, 2), with: .color(edge))
        // 다리 옆의 탑(세로: 계단 탑, 가로: 방들)
        for (x0, x1) in [(bx - 10, Double(rb.minX) - 3), (Double(rb.maxX) + 3, bx + bw + 10)] where x1 - x0 > 12 {
            ctx.fill(hbox(x0, top - 4, x1 - x0, y1 - top + 10, 5), with: .color(wall))
            ctx.fill(hbox(x0 - 4, top - 11, x1 - x0 + 8, 9, 4), with: .color(roof))
            if x1 - x0 < m {   // 좁은 계단 탑에는 고깔 지붕과 깃발
                let mx = (x0 + x1) / 2, hgt = min(m * 0.34, top * 0.3)
                ctx.fill(hpoly([(x0 - 4, top - 8), (mx, top - 8 - hgt), (x1 + 4, top - 8)]), with: .color(roof))
                ctx.stroke(hseg(mx, top - 8 - hgt, mx, top - 8 - hgt - m * 0.16), with: .color(.walnut), style: StrokeStyle(lineWidth: 2, lineCap: .round))
                ctx.fill(hpoly([(mx, top - 8 - hgt - m * 0.16), (mx + m * 0.14, top - 8 - hgt - m * 0.12 + sin(T * 3) * 1.5), (mx, top - 8 - hgt - m * 0.07)]), with: .color(.mustard))
            }
        }
    }

    override func paintOver(_ ctx: GraphicsContext) {
        let rs = rect(boards), rb = rect(bridge), floor = Double(rs.maxY), y0 = Double(rs.minY)
        let lo = Double(rs.minX) + m * 0.3, hi = Double(rs.maxX) - m * 0.3
        func cone(_ x: Double, _ tx: Double, _ c: UInt32, _ o: Double) {
            let wd = m * 0.3
            ctx.fill(hpoly([(x - m * 0.05, y0), (x + m * 0.05, y0), (tx + wd, floor), (tx - wd, floor)]), with: .linearGradient(
                Gradient(colors: [vc(c, o), vc(c, o * 0.3)]), startPoint: CGPoint(x: x, y: y0), endPoint: CGPoint(x: tx, y: floor)))
            ctx.fill(ellipsePath(tx, floor, wd, m * 0.045), with: .color(vc(c, o * 0.9)))
        }
        let o = 0.42 + 0.12 * dark
        // 다리에 올라선 인형이 비추는 조명
        for i in present(bridge) { let x = clamp(dolls[i].x, lo, hi); cone(x, x, hues[i % hues.count], o) }
        // 조명 등을 누르면 세 줄기가 무대를 훑는다
        if lightsK < 8 {
            for (k, fx) in lampFx.enumerated() {
                let x = Double(rb.minX) + fx * Double(rb.width)
                cone(x, clamp(x + sin(T * 1.8 + Double(k) * 2.1) * m * 0.5, lo, hi), hues[(hue + k) % hues.count], o * min(1, 8 - lightsK))
            }
        }
        // 독주하는 사람에게 떨어지는 빛
        if playing, soloist >= 0, here(soloist, boards) { let x = dolls[soloist].x; cone(x, x, 0xfff3c4, 0.42) }
        // 무대 앞 발치 등
        if stageLit {
            for k in 0..<6 {
                let x = Double(rs.minX) + Double(rs.width) * (0.1 + 0.16 * Double(k)), r = m * 0.2
                ctx.fill(ellipsePath(x, floor + slab * 0.5, r, r), with: .radialGradient(
                    Gradient(colors: [vc(hues[k % hues.count], 0.3 + 0.3 * dark), vc(hues[k % hues.count], 0)]), center: CGPoint(x: x, y: floor + slab * 0.5), startRadius: 1, endRadius: r))
            }
        }
    }

    // MARK: 방

    override func paintRoom(_ g: GraphicsContext, _ room: Int, _ w: Double, _ h: Double, front: Bool) {
        let d = Pen(g: g, k: m)
        switch room {
        case bridge: paintBridge(d, w / m, h / m, front)
        case boards: paintStage(g, d, w / m, h / m, front)
        case practiceA: paintPracticeA(d, w / m, h / m, front)
        case practiceB: paintPracticeB(d, w / m, h / m, front)
        case dressing: paintDressing(d, w / m, h / m, front)
        case dining: paintDining(g, w, h, front)
        default: paintBedroom(g, w, h, front)
        }
    }
    // 아래 그림들은 m을 1로 보는 붓(Pen)으로 그린다: w는 방 너비, Y는 바닥 높이(둘 다 m의 배수)

    private func paintBridge(_ d: Pen, _ w: Double, _ Y: Double, _ front: Bool) {
        guard !front else { return }
        let iron = vc(0x4a5568), s = slab / m
        // 난간과 줄줄이 알전구
        d.r(0, Y - 0.3, w, 0.035, 0.015, iron)
        let n = max(2, Int(w / 0.16))
        for i in 0...n { d.r((w - 0.03) * Double(i) / Double(n), Y - 0.3, 0.03, 0.3, 0.01, iron) }
        let glow = dark > 0.2 || lightsK < 8
        for i in 0..<n {
            let x = w * (Double(i) + 0.5) / Double(n), c = hues[i % hues.count]
            if glow { d.e(x, Y - 0.25, 0.05, 0.05, vc(c, 0.4)) }
            d.e(x, Y - 0.25, 0.022, 0.028, glow ? vc(c) : vc(0xd9d3c8))
        }
        // 쇠 다리 바닥(가새)
        d.r(-0.06, Y, w + 0.12, s, 0.02, iron); d.r(-0.06, Y, w + 0.12, 0.02, 0, vc(0x6a7588))
        // 조명 등 셋: 누르면 색이 바뀌고 무대를 훑는다
        for (k, fx) in lampFx.enumerated() {
            let x = w * fx, on = lightsK < 8, c = hues[(hue + k) % hues.count]
            let sw = on ? sin(T * 1.8 + Double(k) * 2.1) * 0.3 : 0, kick = lightsK < 0.4 ? sin(lightsK / 0.4 * .pi) * 0.03 : 0
            d.r(x - 0.015, Y - 0.42, 0.03, 0.14, 0, iron)
            let p = d.turned(x, Y - 0.42, sw)
            p.r(-0.075 - kick, -0.13 - kick, 0.15 + kick * 2, 0.17 + kick, 0.04, vc(0x2f3442))
            p.e(0, 0.035, 0.065, 0.03, on || dark > 0.3 ? vc(c) : vc(0xcfd6dc)); p.r(-0.09, -0.05, 0.18, 0.02, 0.01, vc(0x6a7588))
            if on { p.e(0, 0.04, 0.11, 0.06, vc(c, 0.35)) }
        }
    }

    private func paintStage(_ g: GraphicsContext, _ d: Pen, _ w: Double, _ Y: Double, _ front: Bool) {
        guard !front else { return }
        let m = self.m, red = vc(0xc9453a), dkred = vc(0xa8362e)
        // 조개 모양 뒷벽
        fan(g, w * m / 2, Y * m, min(w * 0.4, 1.25) * m, (Y - 0.1) * m, 0x3fa7a0, 0x57b9b0, rim: 1.5)
        // 막: 위쪽 주름 띠와 양옆으로 걷어 묶은 막
        for s in [0.0, 1.0] {
            let x = s == 0 ? 0.0 : w, k = s == 0 ? 1.0 : -1.0
            d.p([(x, 0), (x + k * 0.22, 0), (x + k * 0.1, Y * 0.5), (x + k * 0.05, Y * 0.52), (x + k * 0.12, Y * 0.84), (x, Y * 0.88)], red)
            d.p([(x + k * 0.1, 0), (x + k * 0.15, 0), (x + k * 0.07, Y * 0.5), (x + k * 0.04, Y * 0.5)], dkred)
            d.r(x + k * 0.07 - 0.05, Y * 0.5 - 0.02, 0.1, 0.045, 0.02, .mustard)
        }
        d.r(0, 0, w, 0.06, 0, red)
        let n = max(6, Int(w / 0.2))
        for i in 0..<n { d.dome((Double(i) + 0.5) * w / Double(n), 0.06, w / Double(n) / 2, -0.05, i % 2 == 0 ? red : dkred) }
        // 금빛 별: 누르면 박수가 터진다
        let sy = Y * 0.2, pop = clapK < 0.5 ? sin(clapK / 0.5 * .pi) * 0.03 : 0
        d.e(w / 2, sy, 0.12 + pop, 0.12 + pop, vc(0xfff4dc)); d.star(w / 2, sy, 0.1 + pop, .mustard, clapK < 2 ? clapK * 3 : sin(T) * 0.15)
        // 지휘자의 보면대: 누르면 연주회가 열린다
        let sx = w * 0.07, wob = standK < 1 ? sin(standK * 20) * exp(-standK * 4) * 0.25 : 0
        d.l([(sx, Y - 0.3), (sx - 0.08, Y)], vc(0x4a5568), 0.02); d.l([(sx, Y - 0.3), (sx + 0.08, Y)], vc(0x4a5568), 0.02); d.r(sx - 0.012, Y - 0.34, 0.024, 0.3, 0, vc(0x4a5568))
        let sp = d.turned(sx, Y - 0.36, -0.25 + wob)
        sp.r(-0.13, -0.11, 0.26, 0.15, 0.015, .walnut); sp.r(-0.11, -0.095, 0.22, 0.11, 0.008, vc(0xfbf6ea)); sp.r(-0.14, 0.03, 0.28, 0.025, 0.01, .walnut)
        for y in [-0.07, -0.045, -0.02] { sp.l([(-0.09, y), (0.09, y)], vc(0x2f3b55, 0.5), 0.006) }
        for (x, y) in [(-0.06, -0.06), (-0.01, -0.035), (0.05, -0.055)] { sp.e(x, y, 0.014, 0.011, .ink, -0.4) }
        if !playing { sp.l([(-0.1, 0.02), (0.14, -0.02)], vc(0xfbf6ea), 0.014); sp.e(-0.1, 0.02, 0.016, 0.016, vc(0xc99a62)) }   // 놓여 있는 지휘봉
        if !telling("concert") {          // 눌러 보라고 번지는 고리
            let ping = (T * 0.45).truncatingRemainder(dividingBy: 1)
            d.g.stroke(ellipsePath(sx * m, (Y - 0.38) * m, m * (0.1 + ping * 0.16), m * (0.1 + ping * 0.16)), with: .color(vc(0xf5c93a, 0.6 * (1 - ping))), lineWidth: 2)
        }
        // 피아노: 건반을 누르면 고양이가 올라와 걷는다
        let px = w * 0.87, pw = pianoW(w), wood = vc(0x5a3d2b), kb = pianoK < 0.25 ? 0.008 : 0
        d.r(px - pw / 2, Y - 0.54, pw, 0.54, 0.02, wood); d.r(px - pw / 2 - 0.02, Y - 0.56, pw + 0.04, 0.04, 0.015, vc(0x3f2a1d))
        d.r(px - pw / 2 + 0.04, Y - 0.48, pw - 0.08, 0.13, 0.01, vc(0x6e4a34))
        d.r(px - 0.07, Y - 0.47, 0.14, 0.1, 0.006, vc(0xfbf6ea)); for y in [0.44, 0.415, 0.39] { d.l([(px - 0.05, Y - y), (px + 0.05, Y - y)], vc(0x2f3b55, 0.4), 0.005) }
        d.r(px - pw / 2 - 0.03, Y - 0.3 + kb, pw + 0.06, 0.07, 0.01, vc(0x3f2a1d))
        d.r(px - pw / 2 - 0.01, Y - 0.3 + kb, pw + 0.02, 0.045, 0.006, vc(0xfbf6ea))
        let keys = 10
        for i in 1..<keys {
            let x = px - pw / 2 - 0.01 + (pw + 0.02) * Double(i) / Double(keys)
            d.r(x - 0.002, Y - 0.3 + kb, 0.004, 0.045, 0, vc(0x2f3b55, 0.3))
            if i % 7 != 3, i % 7 != 0 { d.r(x - 0.012, Y - 0.3 + kb, 0.024, 0.028, 0.003, .ink) }
        }
        for s in [-1.0, 1.0] { d.r(px + s * (pw / 2 - 0.05) - 0.025, Y - 0.23, 0.05, 0.23, 0.01, vc(0x3f2a1d)) }
        for s in [-1.0, 1.0] { d.r(px + s * 0.04 - 0.015, Y - 0.03, 0.03, 0.03, 0.008, .mustard) }
        // 무대 앞 발치 등
        for k in 0..<6 { d.dome(w * (0.1 + 0.16 * Double(k)), Y + slab / m, 0.035, 0.035, stageLit ? vc(hues[k % hues.count]) : vc(0xbfb6a4)) }
    }

    private func paintPracticeA(_ d: Pen, _ w: Double, _ Y: Double, _ front: Bool) {
        guard !front else { return }
        // 악보 그림: 누르면 음표가 차례로 울린다
        let cx = w * 0.56, cy = Y * 0.36
        d.r(cx - 0.2, cy - 0.13, 0.4, 0.26, 0.02, .walnut); d.r(cx - 0.18, cy - 0.11, 0.36, 0.22, 0.01, vc(0xfbf6ea))
        for i in 0..<5 { d.l([(cx - 0.15, cy - 0.06 + Double(i) * 0.03), (cx + 0.15, cy - 0.06 + Double(i) * 0.03)], vc(0x2f3b55, 0.35), 0.006) }
        for (i, q) in [(-0.1, 0.045), (-0.035, 0.015), (0.035, -0.03), (0.1, -0.06)].enumerated() {
            let t0 = posterK - Double(i) * 0.16, up = t0 > 0 && t0 < 0.3 ? sin(t0 / 0.3 * .pi) * 0.03 : 0
            let c: Color = t0 > 0 && t0 < 0.4 ? .coral : .ink
            d.e(cx + q.0, cy + q.1 - up, 0.022, 0.017, c, -0.4); d.l([(cx + q.0 + 0.019, cy + q.1 - up), (cx + q.0 + 0.019, cy + q.1 - up - 0.07)], c, 0.008)
        }
        // 첼로 받침대: 주인이 들고 있지 않으면 첼로가(밤에는 케이스가) 서 있다
        let x = w * 0.24
        d.l([(x - 0.1, Y), (x, Y - 0.12), (x + 0.1, Y)], vc(0x4a5568), 0.02)
        if phase == 3 {
            d.r(x - 0.11, Y - 0.62, 0.22, 0.6, 0.1, vc(0x3f4656)); d.r(x - 0.06, Y - 0.74, 0.12, 0.2, 0.05, vc(0x3f4656))
            d.r(x - 0.11, Y - 0.36, 0.22, 0.02, 0, vc(0x2f3442)); for y in [0.2, 0.46] { d.r(x + 0.07, Y - y, 0.035, 0.03, 0.006, .mustard) }
        } else if !hasCello {
            let sw = celloK < 1 ? sin(celloK * 24) * exp(-celloK * 4) * 0.05 : 0
            Self.cello(d.turned(x, Y - 0.08, sw), 0, 0, 0.72)
            d.l([(x + 0.16, Y - 0.04), (x + 0.2, Y - 0.56)], vc(0x8a5c36), 0.012)   // 기대어 둔 활
        }
        // 메트로놈: 누르면 똑딱똑딱, 온 집 식구가 까딱까딱
        let mx = w * 0.8
        for s in [-1.0, 1.0] { d.r(mx + s * 0.08 - 0.015, Y - 0.18, 0.03, 0.18, 0, vc(0xb58a58)) }
        d.r(mx - 0.12, Y - 0.2, 0.24, 0.035, 0.015, .beech)
        d.p([(mx - 0.085, Y - 0.2), (mx + 0.085, Y - 0.2), (mx + 0.035, Y - 0.46), (mx - 0.035, Y - 0.46)], vc(0x8a5c36))
        d.p([(mx - 0.05, Y - 0.23), (mx + 0.05, Y - 0.23), (mx + 0.022, Y - 0.43), (mx - 0.022, Y - 0.43)], vc(0xf0dfbf))
        let ang = metroN > 0 ? cos(metroT / 0.5 * .pi) * (metroN % 2 == 0 ? 1 : -1) * 0.5 : 0.22
        let arm = d.turned(mx, Y - 0.24, ang)
        arm.l([(0, 0), (0, -0.26)], vc(0x4a5568), 0.012); arm.r(-0.022, -0.2, 0.044, 0.035, 0.006, .mustard)
        d.e(mx, Y - 0.24, 0.016, 0.016, vc(0x4a5568))
    }

    private func paintPracticeB(_ d: Pen, _ w: Double, _ Y: Double, _ front: Bool) {
        guard !front else { return }
        // 탬버린
        let tx = w * 0.22, ty = Y * 0.3, sh = tambK < 0.6 ? sin(tambK * 40) * 0.012 : 0
        d.l([(tx, ty - 0.13), (tx, ty - 0.08)], .walnut, 0.01)
        d.e(tx + sh, ty, 0.085, 0.085, vc(0xc99a62)); d.e(tx + sh, ty, 0.062, 0.062, vc(0xfbf6ea))
        for k in 0..<6 { let a = Double(k) * TAU / 6; d.e(tx + sh + cos(a) * 0.074, ty + sin(a) * 0.074, 0.014, 0.014, .mustard) }
        // 북: 주인이 메고 있지 않으면 받침대 위에(밤에는 둥근 케이스에)
        let x = w * 0.22
        if phase == 3 {
            d.r(x - 0.15, Y - 0.24, 0.3, 0.24, 0.05, vc(0x3f4656)); d.r(x - 0.15, Y - 0.14, 0.3, 0.02, 0, vc(0x2f3442))
            d.r(x - 0.03, Y - 0.28, 0.06, 0.05, 0.015, vc(0x2f3442)); d.r(x - 0.02, Y - 0.15, 0.04, 0.035, 0.006, .mustard)
        } else if !hasDrum {
            let b = drumK < 0.25 ? sin(drumK / 0.25 * .pi) * 0.02 : 0
            d.l([(x - 0.12, Y), (x, Y - 0.12), (x + 0.12, Y)], vc(0x4a5568), 0.02)
            Self.drum(d, x, Y - 0.1 + b, 0.3)
            d.l([(x - 0.1, Y - 0.3), (x + 0.02, Y - 0.38)], vc(0xddb987), 0.014); d.l([(x + 0.1, Y - 0.3), (x - 0.02, Y - 0.39)], vc(0xddb987), 0.014)
        } else { d.l([(x - 0.12, Y), (x, Y - 0.12), (x + 0.12, Y)], vc(0x4a5568), 0.02) }
        // 악기 선반: 나팔(누르면 빰빠라밤), 아래 칸에는 실로폰과 마라카스
        let sx = w * 0.76, sy = Y * 0.4
        d.r(sx - 0.2, sy + 0.07, 0.4, 0.025, 0.008, .beech); d.r(sx - 0.2, sy + 0.3, 0.4, 0.025, 0.008, .beech)
        for s in [-1.0, 1.0] { d.r(sx + s * 0.18 - 0.01, sy + 0.07, 0.02, 0.25, 0, vc(0xc99a62)) }
        let k = hornK < 0.6 ? 1 + sin(hornK / 0.6 * .pi) * 0.2 : 1
        var hg = d.g
        hg.translateBy(x: sx * m, y: sy * m); hg.rotate(by: .radians(-0.12)); hg.scaleBy(x: k, y: k)
        let hp = Pen(g: hg, k: m)
        hp.r(-0.15, -0.015, 0.2, 0.03, 0.012, .mustard); hp.p([(0.03, -0.02), (0.17, -0.085), (0.17, 0.085), (0.03, 0.02)], .mustard)
        hp.e(0.17, 0, 0.022, 0.085, vc(0xa87a22)); hp.e(-0.16, 0, 0.02, 0.026, vc(0xd9a441))
        for i in 0..<3 { hp.r(-0.09 + Double(i) * 0.035, -0.045, 0.02, 0.04, 0.005, vc(0xd9a441)) }
        for i in 0..<5 { d.r(sx - 0.15 + Double(i) * 0.045, sy + 0.25 - Double(4 - i) * 0.012, 0.035, 0.05 + Double(4 - i) * 0.012, 0.006, vc(hues[i])) }
        for s in [0.0, 1.0] { d.e(sx + 0.11 + s * 0.05, sy + 0.21, 0.024, 0.03, s == 0 ? .coral : .sage); d.l([(sx + 0.11 + s * 0.05, sy + 0.24), (sx + 0.11 + s * 0.05, sy + 0.3)], .walnut, 0.012) }
    }

    private func paintDressing(_ d: Pen, _ w: Double, _ Y: Double, _ front: Bool) {
        guard !front else { return }
        // 전구 달린 거울: 누르면 불이 켜지고 가수가 와서 목을 푼다
        let cx = w * 0.26, cy = Y * 0.34, on = mirrorK < 4 || lit[dressing]
        d.r(cx - 0.16, cy - 0.17, 0.32, 0.34, 0.04, .mustard); d.r(cx - 0.125, cy - 0.135, 0.25, 0.27, 0.025, vc(0xcfe8ee))
        d.p([(cx - 0.09, cy - 0.1), (cx - 0.02, cy - 0.1), (cx - 0.1, cy + 0.06)], vc(0xffffff, 0.6))
        for i in 0..<4 { for s in [-1.0, 1.0] {
            let tw = on ? 0.75 + 0.25 * sin(T * 6 + Double(i) * 1.7 + s) : 0
            d.e(cx + s * 0.142, cy - 0.12 + Double(i) * 0.08, 0.02, 0.02, on ? vc(0xfff3c4, 0.6 + 0.4 * tw) : vc(0xe9dfc8))
        } }
        // 화장대와 분첩
        let ty = Y - 0.24
        for s in [-1.0, 1.0] { d.r(cx + s * 0.13 - 0.015, ty, 0.03, 0.24, 0, vc(0xb58a58)) }
        d.r(cx - 0.18, ty - 0.03, 0.36, 0.05, 0.02, .beech); d.r(cx - 0.12, ty + 0.02, 0.24, 0.07, 0.01, vc(0xd9b98a)); d.e(cx, ty + 0.055, 0.014, 0.014, .mustard)
        let pf = puffK < 0.4 ? sin(puffK / 0.4 * .pi) * 0.04 : 0
        d.r(cx - 0.05, ty - 0.065, 0.1, 0.04, 0.012, vc(0xf2a6b8)); d.e(cx, ty - 0.085 - pf, 0.045, 0.028, vc(0xfbe6ec))
        d.r(cx + 0.09, ty - 0.1, 0.035, 0.07, 0.01, .plum); d.r(cx + 0.1, ty - 0.125, 0.015, 0.03, 0.004, .mustard)
        d.r(cx - 0.14, ty - 0.09, 0.03, 0.06, 0.008, .coral)
        // 옷걸이에 걸린 무대 옷
        let hx = w * 0.62, hy = Y * 0.3
        d.l([(hx - 0.07, hy + 0.03), (hx, hy), (hx + 0.07, hy + 0.03)], .walnut, 0.012); d.l([(hx, hy), (hx, hy - 0.04)], .walnut, 0.01)
        d.p([(hx - 0.07, hy + 0.03), (hx + 0.07, hy + 0.03), (hx + 0.1, hy + 0.3), (hx - 0.1, hy + 0.3)], vc(0x4f7fc8)); d.r(hx - 0.1, hy + 0.27, 0.2, 0.03, 0, .mustard)
        // 꽃병: 누르면 지휘자가 와서 꽃을 던져 준다
        let vx = w * 0.84, vy = Y - 0.3, sw = vaseK < 1 ? sin(vaseK * 18) * exp(-vaseK * 3) * 0.2 : 0
        d.r(vx - 0.012, vy, 0.024, 0.3, 0, vc(0xb58a58)); d.r(vx - 0.09, Y - 0.03, 0.18, 0.03, 0.01, vc(0xb58a58)); d.r(vx - 0.11, vy - 0.03, 0.22, 0.04, 0.015, .beech)
        let fl = d.turned(vx, vy - 0.06, sw)
        for (i, a) in [-0.45, 0.0, 0.45].enumerated() {
            let st = fl.turned(0, 0, a), c: [Color] = [.coral, .mustard, vc(0xf2a6b8)]
            st.l([(0, 0), (0, -0.2)], vc(0x4f9a5c), 0.012)
            for k in 0..<5 { let q = Double(k) * TAU / 5; st.e(cos(q) * 0.028, -0.21 + sin(q) * 0.028, 0.022, 0.022, c[i]) }
            st.e(0, -0.21, 0.016, 0.016, vc(0xfff4dc))
        }
        d.p([(vx - 0.05, vy - 0.03), (vx + 0.05, vy - 0.03), (vx + 0.035, vy - 0.13), (vx - 0.035, vy - 0.13)], .sky); d.r(vx - 0.04, vy - 0.14, 0.08, 0.02, 0.008, vc(0x3a82b8))
    }

    private func paintDining(_ g: GraphicsContext, _ w: Double, _ h: Double, _ front: Bool) {
        let m = self.m, ty = h - m * 0.3, d = Pen(g: g, k: m)
        if !front {
            for fx in seats {   // 의자
                g.fill(hbox(w * fx - m * 0.08, h - m * 0.5, m * 0.16, m * 0.34, m * 0.05), with: .color(vc(0xc9705a)))
                for sgn in [-1.0, 1.0] { g.fill(hbox(w * fx + sgn * m * 0.06 - 2.5, h - m * 0.2, 5, m * 0.2), with: .color(vc(0xc9705a))) }
            }
            // 세모 종: 누르면 간식 시간
            let tx = w * 0.12 / m, tyy = h * 0.36 / m, sway = triK < 2 ? sin(triK * 18) * exp(-triK * 2.2) * 0.4 : 0
            d.r(tx - 0.05, tyy - 0.16, 0.1, 0.02, 0.008, .walnut)
            let tp = d.turned(tx, tyy - 0.15, sway)
            tp.l([(0, 0), (0, 0.05)], .walnut, 0.008)
            tp.l([(0, 0.05), (-0.085, 0.2), (0.085, 0.2), (0.03, 0.1)], vc(0xb9c2cc), 0.022)
            d.turned(tx, tyy - 0.15, -sway * 1.6).l([(0.1, 0.06), (0.1, 0.2)], vc(0x8a94a0), 0.014)
            // 과자 단지
            let jx = w * 0.58 / m, jy = h * 0.24 / m, lid = jarK < 0.5 ? sin(jarK / 0.5 * .pi) * 0.05 : 0
            d.r(jx - 0.14, jy + 0.08, 0.28, 0.025, 0.008, .beech)
            d.r(jx - 0.07, jy - 0.06, 0.14, 0.14, 0.04, vc(0xcfe8ee, 0.85))
            for (x, y) in [(-0.03, 0.04), (0.03, 0.03), (0, -0.005), (-0.035, -0.02)] { d.e(jx + x, jy + y, 0.028, 0.02, vc(0xd9a05a)) }
            d.r(jx - 0.08, jy - 0.085 - lid, 0.16, 0.03, 0.012, .coral); d.e(jx, jy - 0.095 - lid, 0.018, 0.018, vc(0xb8452f))
            return
        }
        g.fill(hbox(w * 0.2 + 4, ty, 7, m * 0.3), with: .color(vc(0xb58a58)))
        g.fill(hbox(w * 0.94 - 11, ty, 7, m * 0.3), with: .color(vc(0xb58a58)))
        g.fill(hbox(w * 0.18, ty - 4, w * 0.78, 9, 4), with: .color(.beech))
        // 물방울무늬 식탁보
        g.fill(hbox(w * 0.21, ty - 4, w * 0.72, m * 0.08, 3), with: .color(vc(0xfbf6ea)))
        let n = max(6, Int(w * 0.72 / 14))
        for i in 0..<n { g.fill(ellipsePath(w * 0.21 + w * 0.72 * (Double(i) + 0.5) / Double(n), ty - 4 + m * (i % 2 == 0 ? 0.025 : 0.055), m * 0.012, m * 0.012), with: .color(vc(0xe8604a, 0.6))) }
        for (i, fx) in seats.enumerated() {
            let x = w * fx, hopY = clink[i] < 0.3 ? -sin(clink[i] / 0.3 * .pi) * m * 0.05 : 0, py = ty - 6 + hopY
            g.fill(ellipsePath(x, py, m * 0.07, m * 0.02), with: .color(.white))
            g.stroke(ellipsePath(x, py, m * 0.07, m * 0.02), with: .color(vc(0xcfc6b4)), lineWidth: 1)
            switch plates[i] {
            case 1:   // 과자
                for (dx, dy) in [(-0.025, 0.0), (0.025, -0.004), (0, -0.022)] { g.fill(ellipsePath(x + m * dx, py - m * 0.014 + m * dy, m * 0.03, m * 0.016), with: .color(vc(0xd9a05a))) }
            case 2:   // 케이크 한 조각
                g.fill(hpoly([(x - m * 0.045, py - m * 0.005), (x + m * 0.045, py - m * 0.005), (x + m * 0.045, py - m * 0.06), (x - m * 0.045, py - m * 0.04)]), with: .color(vc(0xfbe6c4)))
                g.fill(hpoly([(x - m * 0.045, py - m * 0.04), (x + m * 0.045, py - m * 0.06), (x + m * 0.045, py - m * 0.075), (x - m * 0.045, py - m * 0.055)]), with: .color(vc(0xf2a6b8)))
                g.fill(ellipsePath(x + m * 0.02, py - m * 0.085, m * 0.016, m * 0.016), with: .color(.coral))
            default: break
            }
            g.fill(hbox(x + m * 0.085, py - m * 0.05, m * 0.03, m * 0.05, 2), with: .color(.sage))   // 잔
        }
    }

    private func paintBedroom(_ g: GraphicsContext, _ w: Double, _ h: Double, _ front: Bool) {
        let m = self.m, bedW = min(w * 0.2, m * 0.42), quilt: [Color] = [vc(0x2f3442), vc(0xd94f6a), vc(0x3f8f7c), .mustard]
        for (i, fx) in beds.enumerated() {
            let x = w * fx
            if !front {
                let top = m * (i % 2 == 0 ? 0.46 : 0.4)
                g.fill(hbox(x - bedW / 2, h - top, bedW, top - m * 0.03, m * 0.06), with: .color(.walnut))
                for sgn in [-1.0, 1.0] { g.fill(hbox(x + sgn * (bedW / 2 - m * 0.035) - m * 0.02, h - m * 0.06, m * 0.04, m * 0.06, 2), with: .color(.walnut)) }
                g.fill(ellipsePath(x, h - m * 0.29, bedW * 0.4, m * 0.07), with: .color(vc(0xfbf6ea)))
            } else {
                g.fill(hbox(x - bedW / 2, h - m * 0.25, bedW, m * 0.22, m * 0.05), with: .color(quilt[i]))
                g.fill(hbox(x - bedW / 2, h - m * 0.25, bedW, m * 0.06, m * 0.03), with: .color(vc(0xfbf6ea)))
                // 이불 무늬: 음표
                g.fill(ellipsePath(x - m * 0.015, h - m * 0.09, m * 0.026, m * 0.02, -0.4), with: .color(.white.opacity(0.5)))
                g.stroke(hseg(x + m * 0.008, h - m * 0.09, x + m * 0.008, h - m * 0.16), with: .color(.white.opacity(0.5)), style: StrokeStyle(lineWidth: 2, lineCap: .round))
            }
        }
        guard !front else { return }
        // 오르골: 누르면 자장가가 흐르고 발레 인형이 돈다
        let bx = w * 0.5, by = h * 0.46, on = boxK < 3.6
        g.fill(hbox(bx - m * 0.12, by, m * 0.24, m * 0.025, 2), with: .color(.beech))
        g.fill(hbox(bx - m * 0.08, by - m * 0.075, m * 0.16, m * 0.075, m * 0.015), with: .color(.plum))
        g.fill(hbox(bx - m * 0.08, by - m * 0.045, m * 0.16, m * 0.012), with: .color(.mustard))
        var lid = g
        lid.translateBy(x: bx - m * 0.08, y: by - m * 0.075); lid.rotate(by: .radians(-1.0))
        lid.fill(hbox(0, -m * 0.02, m * 0.16, m * 0.022, 2), with: .color(vc(0x7a5fb0)))
        var dn = g
        dn.translateBy(x: bx + m * 0.02, y: by - m * 0.075); dn.scaleBy(x: on ? cos(boxK * 4) : 1, y: 1)
        dn.fill(hpoly([(-m * 0.035, -m * 0.03), (m * 0.035, -m * 0.03), (0, -m * 0.07)]), with: .color(vc(0xf2a6b8)))
        dn.fill(hbox(-m * 0.006, -m * 0.03, m * 0.012, m * 0.03), with: .color(vc(0xf0d9b5)))
        dn.fill(ellipsePath(0, -m * 0.085, m * 0.018, m * 0.018), with: .color(vc(0xf0d9b5)))
    }

    // MARK: 악기, 손에 든 것, 하는 일, 날아가는 것

    /// 첼로(밑동이 원점, 온 길이 s)
    private static func cello(_ d: Pen, _ x: Double, _ y: Double, _ s: Double) {
        let wood = vc(0xb8703a), dk = vc(0x4a2f1f)
        d.l([(x, y), (x, y + s * 0.1)], vc(0x4a5568), s * 0.02)
        d.e(x, y - s * 0.2, s * 0.17, s * 0.2, wood); d.e(x, y - s * 0.46, s * 0.13, s * 0.14, wood)
        d.r(x - s * 0.11, y - s * 0.4, s * 0.22, s * 0.12, 0, wood)
        d.e(x, y - s * 0.2, s * 0.12, s * 0.15, vc(0xc98248))
        d.r(x - s * 0.02, y - s * 0.92, s * 0.04, s * 0.5, s * 0.01, dk); d.e(x, y - s * 0.94, s * 0.04, s * 0.04, dk)
        for sgn in [-1.0, 1.0] { d.e(x + sgn * s * 0.04, y - s * 0.89, s * 0.016, s * 0.016, .mustard); d.l([(x + sgn * s * 0.075, y - s * 0.3), (x + sgn * s * 0.085, y - s * 0.22)], dk, s * 0.012) }
        d.r(x - s * 0.045, y - s * 0.24, s * 0.09, s * 0.02, 0, vc(0xf0dfbf)); d.p([(x - s * 0.025, y - s * 0.16), (x + s * 0.025, y - s * 0.16), (x + s * 0.015, y - s * 0.04), (x - s * 0.015, y - s * 0.04)], dk)
        for sgn in [-1.0, 1.0] { d.l([(x + sgn * s * 0.01, y - s * 0.88), (x + sgn * s * 0.014, y - s * 0.16)], vc(0xfbf6ea, 0.7), s * 0.006) }
    }
    /// 북(밑바닥 가운데가 원점, 너비 s)
    private static func drum(_ d: Pen, _ x: Double, _ y: Double, _ s: Double) {
        d.r(x - s / 2, y - s * 0.56, s, s * 0.56, s * 0.05, .coral)
        var z: [(Double, Double)] = []
        for i in 0...6 { z.append((x - s / 2 + s * Double(i) / 6, y - (i % 2 == 0 ? s * 0.48 : s * 0.1))) }
        d.l(z, .mustard, s * 0.035)
        d.r(x - s * 0.53, y - s * 0.07, s * 1.06, s * 0.09, s * 0.03, vc(0xb8452f))
        d.e(x, y - s * 0.56, s * 0.53, s * 0.11, vc(0xb8452f)); d.e(x, y - s * 0.58, s * 0.47, s * 0.085, vc(0xfbf6ea))
    }

    override func busy(_ g: GraphicsContext, _ n: Int, _ h: Double, _ t: Double, _ hands: inout [(Double, Double)]) {
        let twid = h * 0.14, ty = -h * 0.56, d = Pen(g: g, k: h)
        switch n {
        case 0:   // 지휘: 박마다 지휘봉이 내려온다
            let q = playing ? min(1, beatK / max(0.2, quarter)) : (t * 0.45).truncatingRemainder(dividingBy: 1)
            let a = q * .pi, hx = twid + h * 0.2 + cos(a) * h * 0.07, hy = ty - h * 0.02 - sin(a) * h * 0.24
            g.stroke(hseg(hx, hy, hx + h * 0.1, hy - h * 0.28), with: .color(vc(0xfbf6ea)), style: StrokeStyle(lineWidth: max(1.5, h * 0.03), lineCap: .round))
            hands = [(-twid - h * 0.13, ty + h * 0.06 - sin(a) * h * 0.1), (hx, hy)]
        case 1:   // 노래: 마이크를 들고
            let sw = sin(t * 2) * h * 0.03
            g.stroke(hseg(h * 0.3, -h * 0.5, h * 0.26, -h * 0.63), with: .color(vc(0x4a5568)), style: StrokeStyle(lineWidth: h * 0.045, lineCap: .round))
            g.fill(ellipsePath(h * 0.255, -h * 0.66, h * 0.05, h * 0.05), with: .color(vc(0x2f3442)))
            hands = [(-twid - h * 0.14, ty + h * 0.08 + sw), (h * 0.3, -h * 0.52)]
        case 2:   // 첼로: 활이 오간다
            let live = playing ? pulse[cellist] < 0.5 : celloK < 2.6
            let bx = live ? sin((playing ? T : celloK) * 9) * 0.1 : -0.04
            Self.cello(d, 0.36, -0.03, 1.2)
            d.l([(0.08 + bx, -0.3), (0.68 + bx, -0.35)], vc(0x8a5c36), 0.022); d.l([(0.08 + bx, -0.285), (0.68 + bx, -0.335)], vc(0xfbf6ea, 0.8), 0.008)
            hands = [(0.36 * h, -0.78 * h), ((0.66 + bx) * h, -0.35 * h)]
        case 3:   // 북: 두 채를 번갈아
            let live = playing ? pulse[drummer] < 0.35 : drumK < 0.5
            let k0 = live ? max(0, sin(T * 22)) : 0.4, k1 = live ? max(0, -sin(T * 22)) : 0.7
            Self.drum(d, 0.52, -0.08, 0.76)
            let l = (0.22, -0.68 - k0 * 0.16), r = (0.82, -0.68 - k1 * 0.16)
            d.l([l, (0.42, -0.54 - k0 * 0.05)], vc(0xddb987), 0.035); d.l([r, (0.62, -0.54 - k1 * 0.05)], vc(0xddb987), 0.035)
            hands = [(l.0 * h, l.1 * h), (r.0 * h, r.1 * h)]
        default:  // 거울 앞에서 머리 빗기
            let hx = -h * 0.3, hy = -h * 0.7 + sin(t * 4) * h * 0.08
            g.fill(hbox(hx - h * 0.035, hy - h * 0.06, h * 0.07, h * 0.12, h * 0.02), with: .color(.mustard))
            hands[0] = (hx, hy + h * 0.05)
        }
    }

    override func carry(_ g: GraphicsContext, _ prop: Int, _ h: Double) {
        let d = Pen(g: g, k: h)
        if prop == 1 { Self.cello(d.turned(0, 0.1, 0.35), 0, 0, 0.62) }   // 첼로를 들고 간다
        else { Self.drum(d, 0, 0.06, 0.34) }                             // 북
    }

    override func paintToss(_ g: GraphicsContext, _ kind: Int) {
        let d = Pen(g: g, k: m)
        if kind == 0 {   // 꽃다발
            d.p([(-0.02, 0.07), (0.02, 0.07), (0.05, -0.01), (-0.05, -0.01)], vc(0xfbf6ea)); d.r(-0.03, 0.03, 0.06, 0.016, 0.004, .sky)
            for (x, y, c) in [(-0.035, -0.03, Color.coral), (0.035, -0.03, .mustard), (0.0, -0.055, vc(0xf2a6b8))] { d.e(x, y, 0.03, 0.03, c); d.e(x, y, 0.012, 0.012, vc(0xfff4dc)) }
        } else {         // 과자
            d.e(0, 0, 0.04, 0.036, vc(0xd9a05a)); for (x, y) in [(-0.014, -0.01), (0.012, 0.004), (-0.002, 0.016)] { d.e(x, y, 0.007, 0.007, vc(0x6e4a2e)) }
        }
    }

    // MARK: 고양이(발밑이 원점, 오른쪽을 본다)

    private static func paintCat(_ g: GraphicsContext, _ v: HView) {
        let c = v.c, fur = vc(0xe8973f), dk = vc(0xc9742a), belly = vc(0xfbf1dc), d = Pen(g: g, k: c)
        func ears(_ p: Pen) {
            p.p([(-0.36, -0.16), (-0.3, -0.62), (-0.04, -0.3)], fur); p.p([(0.04, -0.3), (0.3, -0.62), (0.36, -0.16)], fur)
            p.p([(-0.27, -0.26), (-0.26, -0.5), (-0.13, -0.32)], vc(0xf2a6b8)); p.p([(0.13, -0.32), (0.26, -0.5), (0.27, -0.26)], vc(0xf2a6b8))
        }
        if v.asleep {   // 몸을 말고 잔다
            d.l([(-0.7, -0.2), (-0.3, -0.06), (0.36, -0.06)], dk, 0.16)
            d.e(0, -0.36, 0.8, 0.36, fur); for x in [-0.3, -0.05, 0.2] { d.l([(x, -0.68), (x + 0.04, -0.5)], dk, 0.07) }
            let hd = d.turned(0.52, -0.34, 0.15)
            ears(hd); hd.e(0, 0, 0.4, 0.33, fur); hd.e(0, 0.1, 0.2, 0.14, belly)
            for s in [-1.0, 1.0] {
                var e = Path(); e.addArc(center: CGPoint(x: s * c * 0.16, y: -c * 0.04), radius: c * 0.07, startAngle: .radians(0.2), endAngle: .radians(.pi - 0.2), clockwise: false)
                hd.g.stroke(e, with: .color(.ink), style: StrokeStyle(lineWidth: 1.3, lineCap: .round))
            }
            hd.p([(-0.035, 0.07), (0.035, 0.07), (0, 0.11)], vc(0xe9867a))
            return
        }
        let run = v.moving ? sin(v.t * 15) : 0, arch = v.act == .startle ? 0.22 : 0, sw = sin(v.t * 2.4) * 0.22
        d.l([(-0.66, -0.6 - arch), (-1.0, -0.95 - arch), (-0.9 + sw, -1.42 - arch)], dk, 0.15)
        for (i, x) in [-0.5, -0.32, 0.28, 0.46].enumerated() { let k = run * (i % 2 == 0 ? 1.0 : -1.0) * 0.16; d.l([(x, -0.4), (x + k, -0.04)], i % 2 == 0 ? fur : dk, 0.15); d.e(x + k, -0.05, 0.085, 0.05, belly) }
        d.e(0, -0.58 - arch, 0.74, 0.36 + arch * 0.5, fur)
        for x in [-0.34, -0.1, 0.14] { d.l([(x, -0.92 - arch * 1.4), (x + 0.04, -0.72 - arch)], dk, 0.07) }
        d.e(0.1, -0.4, 0.42, 0.14, belly)
        var hg = g
        hg.translateBy(x: c * 0.7, y: -c * (1.0 + arch * 0.6))
        if v.act == .tilt { hg.rotate(by: .radians(sin(v.actT * 3.4) * 0.4 * min(1, (2.6 - v.actT) / 0.4))) }
        let hd = Pen(g: hg, k: c)
        ears(hd); hd.e(0, 0, 0.44, 0.37, fur); hd.e(0, 0.12, 0.22, 0.16, belly)
        for x in [-0.08, 0.0, 0.08] { hd.l([(x, -0.34), (x, -0.22)], dk, 0.05) }
        let k = v.act == .startle ? 1.5 : 1.0
        for s in [-1.0, 1.0] {
            hd.e(s * 0.18, -0.04, 0.065 * k, 0.09 * k, .ink); hd.e(s * 0.18 - 0.02, -0.07, 0.02, 0.02, .white)
            hd.l([(s * 0.2, 0.12), (s * 0.5, 0.08)], vc(0x2f3b55, 0.45), 0.02); hd.l([(s * 0.2, 0.16), (s * 0.5, 0.2)], vc(0x2f3b55, 0.45), 0.02)
        }
        hd.p([(-0.04, 0.07), (0.04, 0.07), (0, 0.12)], vc(0xe9867a))
        if v.act == .munch || v.act == .startle { hd.e(0, 0.19, 0.05, v.act == .munch ? 0.02 + abs(sin(v.actT * 9)) * 0.04 : 0.06, .ink) }
    }

    // MARK: 마을에 놓이는 그림(문 앞에서 손 흔드는 식구들. 100×100 칸, 땅은 y≈86)

    static func icon(_ g: GraphicsContext, _ t: Double) {
        let d = Pen(g: g, k: 1), skin = vc(0xf0d9b5), white = vc(0xfbf6ea)
        // 지휘봉을 흔드는 지휘자
        let b = abs(sin(t * 2.2)) * 2
        d.e(15, 89, 11, 2.4, vc(0x2f3b55, 0.12))
        d.p([(5, 88), (9, 66 - b), (21, 66 - b), (25, 88)], vc(0x2f3442)); d.p([(12, 66 - b), (18, 66 - b), (15, 78 - b)], white)
        d.p([(15, 69 - b), (12, 67.4 - b), (12, 70.6 - b)], .coral); d.p([(15, 69 - b), (18, 67.4 - b), (18, 70.6 - b)], .coral)
        for s in [-1.0, 1.0] { d.e(15 + s * 6.6, 58 - b, 3.4, 4.6, white) }
        d.e(15, 60 - b, 7.6, 7.6, skin); d.dome(15, 55 - b, 6.6, 3.4, white)
        for s in [-1.0, 1.0] { d.e(15 + s * 2.8, 59.5 - b, 0.9, 1.2, .ink); d.e(15 + s * 1.6, 63.2 - b, 1.9, 0.8, vc(0xd9d3c8)) }
        let wx = 28 + cos(t * 5) * 2, wy = 66 - b - abs(sin(t * 5)) * 7
        d.l([(wx, wy), (wx + 3, wy - 9)], white, 0.9); d.e(wx, wy, 2.2, 2.2, skin)
        // 노래하는 가수
        let h = abs(sin(t * 2.6 + 1)) * 3
        d.e(84, 89, 10, 2.2, vc(0x2f3b55, 0.12))
        d.r(77, 55 - h, 14, 19, 6.5, vc(0x6e4a2e))
        d.p([(75, 88), (79, 68 - h), (89, 68 - h), (93, 88)], vc(0xd94f6a)); d.r(75, 85, 18, 3, 0, vc(0xb83a56))
        for (x, y) in [(81.0, 80.0), (87, 76), (84, 72)] { d.e(x, y - h, 0.8, 0.8, .mustard) }
        d.e(84, 62 - h, 7, 7, skin); d.dome(83, 58 - h, 7, 4.6, vc(0x6e4a2e)); d.e(90, 57 - h, 2.3, 2.3, .mustard); d.e(90, 57 - h, 1, 1, white)
        for s in [-1.0, 1.0] { d.e(84 + s * 2.5, 61.6 - h, 0.85, 1.1, .ink) }
        d.e(84, 65.4 - h, 1.3, 1.6, .ink)
        d.e(74, 72 - h + sin(t * 10) * 1.6, 2, 2, skin)
        // 문에서 흘러나오는 음표
        for j in 0..<3 {
            let f = (t * 0.3 + Double(j) / 3).truncatingRemainder(dividingBy: 1), x = 50 + sin(f * 6 + Double(j) * 2) * 13, y = 44 - f * 30, c = vc(0x2f3b55, 1 - f)
            d.e(x, y, 2.6, 2, c, -0.4); d.l([(x + 2.3, y), (x + 2.3, y - 8), (x + 5.4, y - 6)], c, 1)
        }
    }
}
