import SwiftUI

// 서커스 천막 — "놀이 마당" 마을의 건물 놀이.
// 단장·광대·곡예사·사자·물개·원숭이가 아침·낮·저녁·밤을 산다.
// 방: 0 높은 줄과 그네(천막 꼭대기, 올려놓으면 줄 위를 왔다 갔다), 1 분장실, 2 동물 우리 겸 침실, 3 무대(둥근 링), 4 부엌 마차, 5 소품 창고
// 확인용: JOMUL_PLAY=circus, JOMUL_HOUSE=0…3(때),
//   JOMUL_HOUSE_STORY=show|parade|cannon|mirror|popcorn|feed|light|hoop|trapeze|brush|fishy|ball|unicycle|waltz|trunk|candy|clap|wire|dance|flower|banana|hug|pet

extension Play {
    static let circus = Play(id: "circus", name: "서커스 천막", hint: "천막 안 서커스 식구들을 만나요.",
                             make: { CircusModel() }, icon: CircusModel.icon)
}

final class CircusModel: HouseModel {
    // 등장인물과 방 번호
    private let master = 0, clown = 1, acrobat = 2, lion = 3, seal = 4, monkey = 5
    private let wire = 0, dressing = 1, den = 2, ring = 3, kitchen = 4, props = 5
    private let line = [0.56, 0.46, 0.36, 0.25, 0.14, 0.06]      // 행진할 때 선 자리(단장이 맨 앞)
    private let aim = -2.2                                       // 대포가 겨눈 쪽(왼쪽 위)

    // 물건들(숫자는 누른 뒤 지난 시간. 9는 가만히 있는 상태)
    private var trapK = 9.0, trapAmp = 0.012, trapOff = 0.0, hornK = 9.0, ropeK = 9.0
    private var mirrorK = 9.0, noseK = 99.0, phonoK = 9.0, trunkK = 9.0
    private var brushK = 9.0, fishK = 9.0, tubK = 9.0
    private var drumK = 9.0, hoopK = 9.0, clapK = 9.0, lightOn = false, lightK = 9.0
    private var pop = 0, popT = 0.0, smell = 0.0, acc = 0.0, candyK = 9.0, pans = [9.0, 9.0, 9.0]   // pop: 0 빈 통, 1 튀기는 중, 2 다 튀겨짐
    private var cannonK = 9.0, fuse = 0.0, basketK = 9.0, ringsK = 9.0, uniT = 0.0, rideOn = false
    private var sealBall = 0.0, marchAcc = 0.0, marchN = 0
    private var walkT = [Double](repeating: 0.7, count: 6)

    // 날아가는 인형(대포·고리 넘기·공중돌기)
    private struct Flight { var i: Int; var x0: Double, y0: Double; var t = 0.0; var hide: Double, dur: Double, arc: Double; var turn: Int; var launch: (() -> Void)?; var land: (() -> Void)? }
    private var flights: [Flight] = []
    private var turnNo = 0

    // MARK: 등장인물·방·하루

    override func build() {
        let white = vc(0xfbf6ea), gold = Color.mustard
        ground = (0xf2c64c, 0xf7d774)
        cast = [
            // 단장: 빨간 연미복에 금단추, 높은 검은 모자, 말린 콧수염
            .person(tall: 0.44, voice: 185, HLook(
                robe: 0xd9483b,
                trim: { g, h in
                    g.fill(hpoly([(-h * 0.06, -h * 0.56), (h * 0.06, -h * 0.56), (h * 0.025, -h * 0.2), (-h * 0.025, -h * 0.2)]), with: .color(white))
                    for y in [-0.14, -0.27, -0.4] { for s in [-1.0, 1.0] { g.fill(ellipsePath(s * h * 0.085, h * y, h * 0.022, h * 0.022), with: .color(gold)) } }
                    g.fill(hbox(-h * 0.25, -h * 0.07, h * 0.5, h * 0.07), with: .color(vc(0x2f3b55)))
                },
                hat: { g, r in
                    g.fill(hbox(-r * 0.72, -r * 1.95, r * 1.44, r * 1.3, r * 0.1), with: .color(vc(0x2f3b55)))
                    g.fill(hbox(-r * 0.72, -r * 1.05, r * 1.44, r * 0.26), with: .color(.coral))
                    g.fill(hbox(-r * 1.2, -r * 0.82, r * 2.4, r * 0.2, r * 0.1), with: .color(vc(0x1f2a4d)))
                },
                face: { g, r in
                    for s in [-1.0, 1.0] {
                        g.fill(ellipsePath(s * r * 0.26, r * 0.36, r * 0.27, r * 0.1, s * 0.3), with: .color(vc(0x3a2a1e)))
                        g.fill(ellipsePath(s * r * 0.5, r * 0.28, r * 0.08, r * 0.08), with: .color(vc(0x3a2a1e)))
                    }
                })),
            // 광대: 노란 물방울 옷에 주름 깃, 주황 곱슬머리, 고깔모자, 빨간 코
            .person(tall: 0.38, voice: 349.2, HLook(
                robe: 0xf5c93a, skin: 0xfdf3e7,
                trim: { g, h in
                    let dots: [(Double, Double, Color)] = [(-0.1, -0.12, .coral), (0.09, -0.24, .sky), (-0.05, -0.36, .sage), (0.16, -0.06, .plum), (-0.19, -0.02, .sky)]
                    for (x, y, c) in dots { g.fill(ellipsePath(h * x, h * y, h * 0.045, h * 0.045), with: .color(c)) }
                    for i in -2...2 { g.fill(ellipsePath(Double(i) * h * 0.07, -h * 0.52, h * 0.05, h * 0.045), with: .color(white)) }
                },
                back: { g, r in
                    for s in [-1.0, 1.0] { for (dx, dy) in [(0.92, -0.2), (1.0, 0.25), (0.7, -0.62)] { g.fill(ellipsePath(s * r * dx, r * dy, r * 0.42, r * 0.42), with: .color(vc(0xf28a3a))) } }
                },
                hat: { g, r in
                    g.fill(hpoly([(-r * 0.42, -r * 0.84), (0, -r * 1.85), (r * 0.42, -r * 0.84)]), with: .color(.sky))
                    g.fill(hbox(-r * 0.46, -r * 0.94, r * 0.92, r * 0.16, r * 0.08), with: .color(white))
                    g.fill(ellipsePath(0, -r * 1.85, r * 0.17, r * 0.17), with: .color(.coral))
                },
                face: { [unowned self] g, r in   // 거울 앞에서 새 코를 붙이면 한동안 커다랗게 반짝인다
                    let big = noseK < 7 ? 0.12 * min(1, noseK * 4) * min(1, (7 - noseK) * 2) : 0
                    g.fill(ellipsePath(0, r * 0.14, r * (0.2 + big), r * (0.2 + big)), with: .color(.coral))
                    g.fill(ellipsePath(-r * 0.06, r * 0.08, r * 0.06, r * 0.05), with: .color(.white.opacity(0.7)))
                })),
            // 곡예사: 분홍 옷에 금별, 올린 머리와 청록 리본
            .person(tall: 0.34, voice: 493.9, HLook(
                robe: 0xe9679a, skin: 0xe8c39e,
                trim: { g, h in
                    Pen(g: g, k: h).star(0, -0.3, 0.075, gold)
                    g.fill(hbox(-h * 0.25, -h * 0.09, h * 0.5, h * 0.035), with: .color(.sage))
                    g.fill(hbox(-h * 0.2, -h * 0.5, h * 0.4, h * 0.03), with: .color(white))
                },
                top: { g, r in
                    g.fill(ellipsePath(0, -r * 1.02, r * 0.4, r * 0.36), with: .color(vc(0x4a2f22)))
                    var c = g; c.clip(to: ellipsePath(0, 0, r, r))
                    c.fill(ellipsePath(0, -r * 0.8, r * 1.1, r * 0.55), with: .color(vc(0x4a2f22)))
                    g.fill(hbox(-r * 0.3, -r * 0.8, r * 0.6, r * 0.14, r * 0.07), with: .color(.sage))
                })),
            // 순한 사자, 공 돌리는 물개, 빨간 조끼 원숭이
            .animal(size: 0.16, speed: 0.95,
                    say: { S.boing(104, 0.55); DispatchQueue.main.asyncAfter(deadline: .now() + 0.24) { S.boing(92, 0.5) } },
                    paint: { [unowned self] g, v in paintLion(g, v) }),
            .animal(size: 0.14, speed: 0.85,
                    say: { S.boing(150, 0.5); DispatchQueue.main.asyncAfter(deadline: .now() + 0.26) { S.boing(165, 0.5) } },
                    paint: { [unowned self] g, v in paintSeal(g, v) }),
            .animal(size: 0.11, speed: 1.5, roams: true,
                    say: { S.boing(880, 0.28); DispatchQueue.main.asyncAfter(deadline: .now() + 0.13) { S.boing(1046.5, 0.28) }; DispatchQueue.main.asyncAfter(deadline: .now() + 0.26) { S.boing(880, 0.26) } },
                    paint: { [unowned self] g, v in paintMonkey(g, v) }),
        ]
        rooms = [
            // 0 높은 줄과 그네: 천막 꼭대기. 바닥이 곧 줄이라, 올려놓으면 줄 위를 왔다 갔다 한다
            HRoom(wall: nil, walk: 0.16...0.84,
                  spots: [HSpot(0.5, .sit, lift: 0.42, only: [acrobat, monkey]), HSpot(0.94, lift: 0.3, only: [monkey]), HSpot(0.94, .nap, lift: 0.3, only: [monkey])]),
            // 1 분장실
            HRoom(wall: 0xead9ee, lamp: 0.46, lampTint: .plum, spots: [HSpot(0.46, .busy(0))]),
            // 2 동물 우리 겸 침실: 짚더미(사자), 물통(물개), 이층 침대(광대·곡예사)
            HRoom(wall: 0xf2e2bf, lamp: 0.3, lampTint: .mustard,
                  spots: [HSpot(0.2, lift: 0.05, only: [lion]), HSpot(0.2, .nap, lift: 0.05, only: [lion]),
                          HSpot(0.61, .soak, lift: 0.2, only: [seal]), HSpot(0.61, .nap, lift: 0.2, only: [seal]),
                          HSpot(0.85, .sleep, lift: 0.2), HSpot(0.85, .sleep, lift: 0.58)]),
            // 3 무대: 사자와 물개의 받침대
            HRoom(wall: 0xc9dcf0, walk: 0.05...0.95, spots: [HSpot(0.4, lift: 0.14, only: [lion]), HSpot(0.84, lift: 0.14, only: [seal])]),
            // 4 부엌 마차: 팝콘 기계, 솜사탕 기계, 단장의 침대
            HRoom(wall: 0xf7e6c6, window: 0.5, lamp: 0.34, spots: [HSpot(0.38, .busy(1)), HSpot(0.84, .sleep)]),
            // 5 소품 창고: 대포, 공 바구니, 고리, 외발자전거
            HRoom(wall: 0xd5e6dc, lamp: 0.44, lampTint: .sage),
        ]
        // 세로: 꼭대기에 높은 줄, 땅에 넓은 무대. 가로: 가운데 위가 높은 줄, 그 아래가 무대(둘 다 두 칸 너비)
        layTall = HLayout(grid: [[0, 0], [1, 2], [4, 5], [3, 3]], shaft: 1, top: 0.21, bottom: 0.93)
        layWide = HLayout(grid: [[1, 0, 0, 2], [4, 3, 3, 5]], shaft: 1, side: 0.08, top: 0.33, bottom: 0.9)
        plan = [
            // 아침: 단장은 팝콘을 볶고, 광대는 분장하고, 곡예사는 무대에서 리본 연습, 원숭이는 부엌을 기웃거린다
            [.spot(kitchen, 0), .spot(dressing, 0), .at(ring, 0.62, .busy(4)), .spot(den, 0), .spot(den, 2), .at(kitchen, 0.62)],
            // 낮: 무대에서 연습. 광대는 저글링, 곡예사는 그네, 사자와 물개는 받침대 위, 원숭이는 소품 창고
            [.at(ring, 0.17), .at(ring, 0.28, .busy(2)), .spot(wire, 0), .spot(ring, 0), .spot(ring, 1), .at(props, 0.6)],
            // 저녁: 단장은 대포를 닦고, 광대는 팝콘을 볶고, 곡예사는 분장을 지운다. 원숭이는 기둥 위
            [.at(props, 0.54, .busy(0)), .spot(kitchen, 0), .spot(dressing, 0), .spot(den, 0), .spot(den, 2), .spot(wire, 1)],
            // 밤: 단장은 마차 침대, 광대와 곡예사는 이층 침대, 사자는 짚 위, 물개는 물통, 원숭이는 기둥 위에서 잔다
            [.spot(kitchen, 1), .spot(den, 4), .spot(den, 5), .spot(den, 1), .spot(den, 3), .spot(wire, 2)],
        ]
        pairs = [
            HPair(clown, acrobat, snug: 0.36) { [unowned self] a, b in dance(a, b, [5, 7, 9, 7, 8, 7, 5]) },      // 광대와 곡예사: 마주 보고 춤
            HPair(master, acrobat) { [unowned self] a, b in                                                        // 단장과 곡예사: 꽃다발을 건넨다
                give(a, b, 3) { [unowned self] in hop(b); play(b, .cheer); let p = above(b); stars(p.x, p.y, 5); S.glass(PENTA[8], 0.5) }
            },
            HPair(clown, monkey) { [unowned self] a, b in give(a, b, 4) { [unowned self] in fed(b); say(b) } },   // 광대와 원숭이: 바나나를 준다
            HPair(master, clown) { [unowned self] a, b in hug(a, b) },                                            // 단장과 광대: 꼭 안아 준다
            HPair(lion, nil) { [unowned self] a, b in pet(a, b) },                                                // 사자·물개·원숭이와 누구든: 쓰다듬는다
            HPair(seal, nil) { [unowned self] a, b in pet(a, b) },
            HPair(monkey, nil) { [unowned self] a, b in pet(a, b) },
        ]
    }

    override func phaseChanged() {
        // 저녁 공연에는 무대 조명이 켜지고, 밤에는 꺼진다
        turnNo += 1
        lightOn = phase == 2; lightK = 0
        if phase == 0 { pop = 0 }
        smell = 0; sealBall = 0; uniT = 0; rideOn = false; fuse = 0
    }
    override var busyNow: Bool { pop == 1 || !flights.isEmpty || fuse > 0 }

    // MARK: 이야기

    /// 단장의 북: 모두 무대에 모여 차례로 재주를 부린다(사자는 고리 넘기, 물개는 공 돌리기, 광대는 저글링, 곡예사는 공중돌기)
    private func drumRoll() {
        drumK = 0; S.drum(82, 0.9); Haptic.buzz(9)
        guard !telling("show") else { return }
        begin(HTale(id: "show", room: ring,
                    places: [master: .at(ring, 0.17), clown: .at(ring, 0.28), acrobat: .at(ring, 0.73), lion: .spot(ring, 0), seal: .spot(ring, 1), monkey: .at(ring, 0.94)],
                    pace: 1.3, lead: master, sleepy: true, beats: [
            HBeat(.there(master, 5)) { [unowned self] in     // 북을 둥둥 치고 호루라기를 분다
                guard here(master, ring) else { return }
                drumK = 0; play(master, .ring); hop(master); Haptic.buzz(6)
                notes([82, 82, 98], gap: 0.2) { S.drum($0, 0.8) }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) { S.glass(2093, 0.4); S.glass(2349, 0.3) }
            },
            HBeat(.gathered(11)) { [unowned self] in         // 다 모였다: 인사
                for i in present(ring) { hop(i, delay: Double(i) * 0.07) }
                applause()
            },
            HBeat(.after(1.3)) { [unowned self] in lionJump() },
            HBeat(.after(3.3)) { [unowned self] in           // 단장이 던진 공을 물개가 코로 받아 돌린다
                guard here(seal, ring) else { return }
                let from = free(master) ? above(master) : at(ring, 0.5, up: 0.6)
                toss(1, from: from, toDoll: seal, dur: 0.8) { [unowned self] in sealBall = 7; play(seal, .tilt); say(seal); S.pop() }
            },
            HBeat(.after(2.6)) { [unowned self] in           // 광대의 저글링
                guard here(clown, ring), free(clown) else { return }
                move(clown, .at(ring, 0.28, .busy(2))); hop(clown)
                notes([5, 7, 9, 7, 5, 7, 9, 8].map { PENTA[$0] }, gap: 0.2) { S.pluck($0, 0.4) }
            },
            HBeat(.after(2.8)) { [unowned self] in           // 곡예사의 공중돌기
                move(clown, .at(ring, 0.28))
                flip()
            },
            HBeat(.after(1.5)) { [unowned self] in
                flip()
                if here(monkey, ring) { hop(monkey); play(monkey, .cheer); say(monkey) }
            },
            HBeat(.after(1.6)) { [unowned self] in           // 다 함께 인사: 박수와 별
                for i in present(ring) { hop(i, delay: Double(i) * 0.06); if cast[i].isPerson { play(i, .cheer) } else { play(i, .tilt) } }
                applause(); S.cymbal(0.5)
                notes([PENTA[5], PENTA[7], PENTA[9]], gap: 0.1) { S.glass($0, 0.5) }
                for fx in [0.2, 0.4, 0.6, 0.8] { let p = at(ring, fx, up: 0.7); stars(p.x, p.y, 4) }
                Haptic.buzz(8)
            },
            HBeat(.after(2.8)) {},
        ]))
    }
    /// 사자가 고리를 훌쩍 넘었다가 제 받침대로 되넘어 온다
    private func lionJump() {
        guard dolls[lion].held == nil, here(lion, ring), !flights.contains(where: { $0.i == lion }) else { return }
        let back = dolls[lion].goal
        hoopK = 0; say(lion)
        dolls[lion].goal = goal(.at(ring, 0.66))
        fly(lion, arc: 0.28, dur: 0.7, land: { [unowned self] in
            hoopK = 0; S.glass(PENTA[7], 0.5); Haptic.buzz(6)
            let p = at(ring, 0.55, up: 0.45); stars(p.x, p.y, 5)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) { [weak self] in
                guard let self, self.dolls[self.lion].held == nil, !self.dolls[self.lion].falling,
                      self.dolls[self.lion].goal.room == self.ring, abs(self.dolls[self.lion].goal.fx - 0.66) < 0.01 else { return }
                self.dolls[self.lion].goal = back
                self.fly(self.lion, arc: 0.3, dur: 0.7, land: { [unowned self] in
                    self.hoopK = 0; self.play(self.lion, .tilt); S.glass(PENTA[9], 0.5)
                    let q = self.above(self.lion); self.hearts(q.x, q.y, 2)
                })
            }
        })
    }
    /// 곡예사가 제자리에서 높이 솟구쳐 돈다
    private func flip() {
        guard dolls[acrobat].settled, !flights.contains(where: { $0.i == acrobat }) else { return }
        S.boing(523.25, 0.4); tune(dolls[acrobat].x, dolls[acrobat].y - m * 0.5, 2)
        fly(acrobat, arc: 0.6, dur: 0.85, land: { [unowned self] in
            play(acrobat, .cheer); S.glass(PENTA[8], 0.5); Haptic.buzz(5)
            let p = above(acrobat); stars(p.x, p.y, 5)
        })
    }
    private func applause() {
        clapK = 0
        for k in 0..<9 { DispatchQueue.main.asyncAfter(deadline: .now() + Double(k) * 0.1) { S.click(k % 2 == 0) } }
    }

    /// 팡파르 나팔: 모두 무대에 한 줄로 서서 행진한다(갔다가 돌아온다)
    private func fanfare() {
        hornK = 0; Haptic.buzz(9)
        notes([392, 523.25, 659.25, 783.99], gap: 0.15) { S.boing($0, 0.45) }
        let p = at(wire, 0.14, up: 0.6)
        tune(p.x, p.y)
        guard !telling("parade") else { return }
        var places: [Int: HPlace] = [:]
        for i in line.indices { places[i] = .at(ring, line[i]) }
        begin(HTale(id: "parade", room: ring, places: places, pace: 1.3, lead: master, sleepy: true, beats: [
            HBeat(.gathered(12)) { [unowned self] in march(0.38) },
            HBeat(.gathered(12)) { [unowned self] in         // 끝까지 갔다: 빙글 돌아 되돌아간다
                for i in present(ring) { hop(i, delay: Double(i) * 0.05) }
                S.cymbal(0.4)
                march(0)
            },
            HBeat(.gathered(12)) { [unowned self] in         // 행진 끝: 만세
                for i in present(ring) { hop(i, delay: Double(i) * 0.06); if cast[i].isPerson { play(i, .cheer) } }
                applause(); S.cymbal(0.5); Haptic.buzz(7)
                let p = at(ring, 0.3, up: 0.7); stars(p.x, p.y, 6)
            },
            HBeat(.after(2.2)) {},
        ]))
    }
    private func march(_ shift: Double) {
        marchAcc = 0
        for i in dolls.indices where dolls[i].held == nil && dolls[i].errand <= 0 && dolls[i].goal.room == ring {
            move(i, .at(ring, line[i] + shift))
            dolls[i].pace = 0.42 * 1.15 / cast[i].speed    // 모두 같은 걸음으로
        }
    }

    /// 대포: 광대가 달려와 쏙 들어가고, 펑 하고 날아올라 높은 줄 아래 그물에 떨어진다
    private func tapCannon() {
        cannonK = 0.25; S.knock(.iron, 0.4); Haptic.buzz(6)
        guard fuse <= 0, !flights.contains(where: { $0.i == clown }), tale == nil else { return }
        if here(clown, props), abs(dolls[clown].goal.fx - 0.5) < 0.01 { loadCannon(); return }
        send(clown, .at(props, 0.5), stay: 5, pace: 1.6, then: { [unowned self] in loadCannon() })
    }
    private func loadCannon() {
        guard dolls[clown].held == nil, send(clown, .at(wire, 0.3), stay: 3.5) else { return }
        fuse = 0.9; S.pop(); S.tick(4); Haptic.buzz(5)
        fly(clown, from: cannonMouth, arc: 0.4, dur: 1.15, hide: 0.9, launch: { [unowned self] in
            fuse = 0; cannonK = 0
            S.drum(55, 1); S.cymbal(0.5); Haptic.buzz(12)
            let c = cannonMouth
            for _ in 0..<9 { emit(.steam, c.x + Double.random(in: -8...8), c.y + Double.random(in: -8...8), vx: Double.random(in: -50...10), vy: Double.random(in: -60 ... -10), life: 1.1, size: m * 0.05, free: true) }
            stars(c.x, c.y, 6)
            for i in present(props) { play(i, .startle); hop(i) }
        }, land: { [unowned self] in
            ropeK = 0; S.boing(196, 0.6); Haptic.buzz(7)
            play(clown, .cheer); say(clown)
            let p = above(clown); stars(p.x, p.y, 6)
            for i in present(wire) where i != clown { hop(i, delay: 0.1) }
            applause()
        })
    }
    /// 대포 주둥이(화면 좌표)
    private var cannonMouth: (x: Double, y: Double) {
        let p = at(props, 0.3, up: 0.2)
        return (p.x + cos(aim) * m * 0.36, p.y + sin(aim) * m * 0.36)
    }

    /// 분장실 거울: 광대가 와서 새 빨간 코를 붙인다
    private func tapMirror() {
        mirrorK = 0; Haptic.buzz(5)
        notes([PENTA[6], PENTA[8]], gap: 0.12) { S.glass($0, 0.4) }
        let put: () -> Void = { [unowned self] in
            noseK = 0; hop(clown); play(clown, .cheer)
            notes([330, 262], gap: 0.18) { S.boing($0, 0.5) }
            let p = above(clown); stars(p.x, p.y + m * 0.1, 4)
        }
        if here(clown, dressing), dolls[clown].goal.spot == 0 { stay(clown, 5); put(); return }
        let taken = dolls.contains { $0.kind != clown && $0.goal.room == dressing && $0.goal.spot == 0 }
        send(clown, taken ? .at(dressing, 0.62) : .spot(dressing, 0), stay: 6, pace: 1.5, then: put)
    }

    /// 축음기: 왈츠가 흐르면 광대와 곡예사가 달려와 춤춘다
    private func tapPhono() {
        phonoK = 0; Haptic.buzz(5)
        notes([5, 7, 9, 7, 8, 7, 5, 4, 5].map { PENTA[$0] }, gap: 0.26) { S.pluck($0, 0.45) }
        let p = at(dressing, 0.7, up: 0.8)
        tune(p.x, p.y)
        for i in present(dressing) { play(i, .dance) }
        for (i, fx) in [(clown, 0.5), (acrobat, 0.72)] where dolls[i].goal.room != dressing {
            send(i, .at(dressing, fx), stay: 5, pace: 1.5, then: { [unowned self] in play(i, .dance); hop(i) })
        }
    }

    /// 옷 궤짝: 뚜껑이 열리며 용수철 인형이 튀어나오고, 원숭이가 구경하러 달려온다
    private func tapTrunk() {
        trunkK = 0; S.boing(392, 0.6); Haptic.buzz(7)
        for i in present(dressing) { play(i, .startle); hop(i) }
        if dolls[monkey].goal.room != dressing {
            send(monkey, .at(dressing, 0.68), stay: 4.5, pace: 1.3, wait: 0.2, then: { [unowned self] in
                trunkK = 0; S.boing(392, 0.5); play(monkey, .startle); hop(monkey); say(monkey)
            })
        }
    }

    /// 빗: 단장이 와서 사자 갈기를 빗겨 준다(사자가 딴 데 있으면 짚더미로 온다)
    private func tapBrush() {
        brushK = 0; S.wood(PENTA[3], 0.4); Haptic.buzz(5)
        if !(dolls[lion].goal.room == den && dolls[lion].goal.fx < 0.3) { send(lion, .spot(den, 0), stay: 10, pace: 1.4) }
        else if isAsleep(lion) { dolls[lion].awake = 8 } else { stay(lion, 8) }
        let purr: () -> Void = { [unowned self] in
            guard here(lion, den) else { return }
            play(lion, .tilt); say(lion); hop(master)
            let p = above(lion); hearts(p.x, p.y, 3)
        }
        if here(master, den), abs(dolls[master].goal.fx - 0.42) < 0.01 { stay(master, 6); purr(); return }
        send(master, .at(den, 0.42, .busy(0)), stay: 7, pace: 1.2, then: purr)
    }

    /// 생선 양동이: 물개에게 생선이 날아간다
    private func tapFish() {
        fishK = 0; S.pop(); Haptic.buzz(5)
        dolls[seal].awake = 6
        toss(2, from: at(den, 0.4, up: 0.56), toDoll: seal, dur: 0.75) { [unowned self] in fed(seal); say(seal); play(seal, .tilt) }
    }

    /// 팝콘 기계: 다 튀겨지면 냄새에 원숭이와 사자가 몰려온다. 한 번 더 누르면 와 있는 식구가 받아먹는다
    private func tapPopcorn() {
        let p = at(kitchen, 0.18, up: 0.5)
        switch pop {
        case 0:
            pop = 1; popT = 0; S.click(true); Haptic.buzz(8)
            if !dolls.contains(where: { $0.goal.room == kitchen && $0.goal.spot == 0 }) { send(master, .spot(kitchen, 0), stay: 8) }   // 볶는 사람이 없으면 단장이 온다
        case 1:
            S.pop(); Haptic.buzz(4); stars(p.x, p.y, 2)
        default:
            pop = 0; smell = 0; S.pop(); Haptic.buzz(6)
            if let e = [monkey, lion, clown, acrobat, master, seal].first(where: { dolls[$0].held == nil && !dolls[$0].falling && !isAsleep($0) && roomAt(dolls[$0].x, dolls[$0].y - 2) == kitchen }) {
                toss(0, from: p, toDoll: e) { [unowned self] in fed(e) }
                stay(e, 4.5)
            } else { stars(p.x, p.y, 5); S.glass(PENTA[7], 0.4) }
        }
    }
    private func fed(_ i: Int) {
        hop(i); play(i, .munch); Haptic.buzz(4)
        let p = above(i)
        hearts(p.x, p.y, 1)
    }

    /// 솜사탕 기계: 빙글빙글 솜사탕이 부풀면 곡예사가 달려와 받아 든다
    private func tapCandy() {
        candyK = 0; S.tick(4); Haptic.buzz(5)
        notes([PENTA[5], PENTA[6], PENTA[7], PENTA[8]], gap: 0.14) { S.glass($0, 0.35) }
        send(acrobat, .at(kitchen, 0.46), stay: 5.5, pace: 1.5, wait: 0.4, then: { [unowned self] in
            candyK = 9; dolls[acrobat].prop = 2
            hop(acrobat); play(acrobat, .cheer); S.pop()
            let p = above(acrobat); hearts(p.x, p.y, 2)
        })
    }

    /// 조명 스위치: 무대에 빛기둥이 서고, 곡예사가 빛 속으로 나와 춤춘다
    private func tapLight() {
        lightOn.toggle(); lightK = 0; lit[ring] = lightOn
        S.click(lightOn); Haptic.buzz(8)
        for i in present(ring) { hop(i); play(i, lightOn ? .startle : .look) }
        guard lightOn else { return }
        notes([PENTA[5], PENTA[7], PENTA[9]], gap: 0.1) { S.glass($0, 0.5) }
        if !(here(acrobat, ring) && abs(dolls[acrobat].goal.fx - 0.47) < 0.01) {
            send(acrobat, .at(ring, 0.47), stay: 6, pace: 1.5, wait: 0.3, then: { [unowned self] in
                play(acrobat, .dance); hop(acrobat)
                notes([7, 8, 9, 8, 7, 5].map { PENTA[$0] }, gap: 0.24) { S.pluck($0, 0.4) }
                let p = above(acrobat); stars(p.x, p.y, 5)
            })
        }
    }

    /// 고리: 사자가 달려와 받침대에 올랐다가 훌쩍 넘는다
    private func tapHoop() {
        hoopK = 0; S.wood(PENTA[4], 0.4); Haptic.buzz(5)
        guard tale == nil else { return }
        if here(lion, ring), dolls[lion].goal.spot == 0 { stay(lion, 5); lionJump(); return }
        send(lion, .spot(ring, 0), stay: 6, pace: 1.6, then: { [unowned self] in lionJump() })
    }

    /// 그네: 곡예사가 올라와 크게 흔들며 탄다
    private func tapTrapeze() {
        trapK = 0; S.wood(PENTA[6], 0.45); Haptic.buzz(6)
        let p = at(wire, 0.5, up: 0.7)
        if let i = swinger {
            hop(i); play(i, .cheer); say(i); stars(p.x, p.y, 4)
            stay(i, 7)
            return
        }
        send(acrobat, .spot(wire, 0), stay: 9, pace: 1.5, then: { [unowned self] in
            trapK = 0; play(acrobat, .cheer); say(acrobat)
            notes([PENTA[5], PENTA[7], PENTA[9]], gap: 0.12) { S.glass($0, 0.45) }
            stars(p.x, p.y, 5)
        })
    }
    /// 지금 그네에 앉아 있는 인형
    private var swinger: Int? { [acrobat, monkey].first { dolls[$0].settled && dolls[$0].goal.room == wire && dolls[$0].goal.spot == 0 } }

    /// 공 바구니: 공이 물개에게 날아가 코 위에서 돈다(물개가 자고 있으면 원숭이가 받는다)
    private func tapBasket() {
        basketK = 0; S.pop(); Haptic.buzz(5)
        let from = at(props, 0.68, up: 0.24)
        if !isAsleep(seal), dolls[seal].held == nil {
            toss(1, from: from, toDoll: seal, dur: 0.8) { [unowned self] in sealBall = 7; play(seal, .tilt); say(seal); S.pop() }
        } else {
            toss(1, from: from, toDoll: monkey, dur: 0.7) { [unowned self] in hop(monkey); play(monkey, .cheer); say(monkey) }
        }
    }

    /// 외발자전거: 원숭이가 달려와 타고 창고 안을 왔다 갔다 한다
    private func tapUnicycle() {
        ringsK = 9; S.tick(3); S.wood(PENTA[8], 0.4); Haptic.buzz(5)
        if rideOn, uniT > 0 { uniT = 7; say(monkey); return }
        rideOn = false; uniT = 14
        send(monkey, .at(props, 0.6), stay: 30, pace: 1.5, then: { [unowned self] in
            rideOn = true; uniT = 7; say(monkey)
            let p = above(monkey); stars(p.x, p.y, 4)
        })
    }

    // MARK: 누르기

    override func tap(_ room: Int, _ p: HTap) {
        switch room {
        case wire:
            if p.hit(0.5 + trapOff * m / p.w, up: 0.5, r: 0.26) { tapTrapeze() }
            else if p.hit(0.06 + 0.1 * m / p.w, up: 0.52, r: 0.22) { fanfare() }
            else if p.up < m * 0.16 {   // 줄을 튕긴다
                ropeK = 0; S.boing(147, 0.5); Haptic.buzz(5)
                for i in dolls.indices where dolls[i].held == nil && dolls[i].goal.room == wire && dolls[i].goal.lift < 0.1 && !dolls[i].falling { hop(i) }
            }
        case dressing:
            if p.wall(0.26, 0.36, r: 0.22) { tapMirror() }
            else if p.wall(0.66, 0.36, r: 0.18) { tapPhono() }
            else if p.hit(0.86, up: 0.14, r: 0.18) { tapTrunk() }
        case den:
            if p.wall(0.13, 0.36, r: 0.16) { tapBrush() }
            else if p.wall(0.4, 0.4, r: 0.16) { tapFish() }
            else if p.hit(0.61, up: 0.12, r: 0.16) {   // 물통: 찰방
                tubK = 0; S.splash(0.4); Haptic.buzz(5)
                let c = at(den, 0.61, up: 0.2)
                for _ in 0..<5 { emit(.drop, c.x + Double.random(in: -10...10), c.y, vx: Double.random(in: -70...70), vy: Double.random(in: -200 ... -110), life: 0.6, size: 2.2) }
                if here(seal, den), dolls[seal].goal.fx > 0.4 { dolls[seal].awake = 5; play(seal, .tilt); say(seal) }
            }
            else if p.lx > p.w * 0.7 { S.squish(0.4); Haptic.buzz(3) }                 // 폭신한 이불
            else if p.up < m * 0.16 { S.crunch(0.3); Haptic.buzz(3) }                  // 바스락 짚
        case kitchen:
            if p.hit(0.18, up: 0.42, r: 0.2) { tapPopcorn() }
            else if p.hit(0.62, up: 0.3, r: 0.17) { tapCandy() }
            else if p.lx > p.w * 0.68, p.ly < p.h * 0.36 {   // 벽에 건 냄비 셋
                let i = clamp(Int(((p.lx / p.w - 0.76) / 0.09).rounded()), 0, 2)
                pans[i] = 0; S.bell(PENTA[3 + i * 2] * 2, 0.35); Haptic.buzz(5)
            }
            else if p.lx > p.w * 0.7, p.up < m * 0.3 { S.squish(0.4); Haptic.buzz(3) }
        case props:
            if p.hit(0.3, up: 0.3, r: 0.24) { tapCannon() }
            else if p.hit(0.68, up: 0.14, r: 0.17) { tapBasket() }
            else if p.wall(0.88, 0.36, r: 0.18) { tapUnicycle() }
            else if p.wall(0.62, 0.28, r: 0.16) {            // 벽에 건 고리: 짤랑
                ringsK = 0; Haptic.buzz(4)
                notes([PENTA[6], PENTA[8], PENTA[9]], gap: 0.07) { S.glass($0 * 2, 0.3) }
            }
        default:
            if p.hit(drumFx(p.w), up: 0.22, r: 0.2) { drumRoll() }
            else if p.hit(0.55, up: 0.42, r: 0.2) { tapHoop() }
            else if p.wall(0.96, 0.4, r: 0.18) { tapLight() }
            else if p.up > m * 0.5, p.lx > p.w * 0.1, p.lx < p.w * 0.9 {   // 관객석: 박수
                applause(); Haptic.buzz(5)
                for i in present(ring) { hop(i, delay: Double(i) * 0.05) }
            }
        }
    }
    /// 큰북의 자리(무대가 넓어도 벽에 묻히지 않게)
    private func drumFx(_ w: Double) -> Double { max(0.05, 0.17 * m / max(1, w)) }

    /// (확인용) JOMUL_HOUSE_STORY=<이름>: 시작 2초 뒤 손 없이 벌어진다
    override func demo(_ name: String) -> [(Double, () -> Void)] {
        func go(_ f: @escaping (CircusModel) -> Void) -> () -> Void { { [unowned self] in f(self) } }
        switch name {
        case "show": return [(2, go { $0.drumRoll() })]
        case "parade": return [(2, go { $0.fanfare() })]
        case "cannon": return [(2, go { $0.tapCannon() })]
        case "mirror": return [(2, go { $0.tapMirror() })]
        case "popcorn": return [(2, go { $0.tapPopcorn() })]
        case "feed": return [(2, go { $0.tapPopcorn() }), (13, go { $0.tapPopcorn() })]
        case "light": return [(2, go { $0.tapLight() })]
        case "hoop": return [(2, go { $0.tapHoop() })]
        case "trapeze": return [(2, go { $0.tapTrapeze() })]
        case "brush": return [(2, go { $0.tapBrush() })]
        case "fishy": return [(2, go { $0.tapFish() })]
        case "ball": return [(2, go { $0.tapBasket() })]
        case "unicycle": return [(2, go { $0.tapUnicycle() })]
        case "waltz": return [(2, go { $0.tapPhono() })]
        case "trunk": return [(2, go { $0.tapTrunk() })]
        case "candy": return [(2, go { $0.tapCandy() })]
        case "clap": return [(2, go { $0.applause() })]
        case "wire": return [(2, go { $0.place($0.clown, $0.wire, 0.3) }), (3, go { $0.place($0.master, $0.wire, 0.7) })]
        case "dance": return [(2, go { $0.beside($0.acrobat, $0.clown) })]
        case "flower": return [(2, go { $0.place($0.acrobat, $0.ring, 0.3) }), (4, go { $0.beside($0.master, $0.acrobat) })]
        case "banana": return [(2, go { $0.place($0.clown, $0.props, 0.4) }), (4, go { $0.place($0.monkey, $0.props, 0.5) })]
        case "hug": return [(2, go { $0.beside($0.clown, $0.master) })]
        case "pet": return [(2, go { $0.place($0.acrobat, $0.den, 0.38) })]
        default: return []
        }
    }

    // MARK: 물건들의 시간

    /// 인형을 제 목표 자리까지 포물선으로 날려 보낸다. 나는 동안은 손에 들린 것처럼 다뤄 틀이 걷게 하지 않는다(hide초 동안은 숨어 있다).
    private func fly(_ i: Int, from: (x: Double, y: Double)? = nil, arc: Double, dur: Double, hide: Double = 0, launch: (() -> Void)? = nil, land: (() -> Void)? = nil) {
        guard dolls[i].held == nil, !flights.contains(where: { $0.i == i }) else { return }
        let s = from ?? (dolls[i].x, dolls[i].y - dolls[i].up)
        dolls[i].held = Int.min + i; dolls[i].moving = false; dolls[i].falling = false; dolls[i].up = 0
        flights.append(Flight(i: i, x0: s.x, y0: s.y, hide: hide, dur: dur, arc: arc, turn: turnNo, launch: launch, land: land))
    }
    private func stepFlights(_ dt: Double) {
        guard !flights.isEmpty else { return }
        var landed: [Flight] = []
        for k in flights.indices {
            let was = flights[k].t
            flights[k].t += dt
            let f = flights[k], i = f.i
            if f.t < f.hide { dolls[i].x = -9999; dolls[i].y = -9999; continue }
            if was < f.hide || was == 0 { f.launch?() }
            let to = at(dolls[i].goal.room, dolls[i].goal.fx), q = clamp((f.t - f.hide) / f.dur, 0, 1)
            dolls[i].x = f.x0 + (to.x - f.x0) * q
            dolls[i].y = f.y0 + (to.y - f.y0) * q - sin(q * .pi) * f.arc * m
            if abs(to.x - f.x0) > 2 { dolls[i].face = to.x > f.x0 ? 1 : -1 }
            if q >= 1 { landed.append(f) }
        }
        flights.removeAll { f in landed.contains { $0.i == f.i } }
        for f in landed {
            let i = f.i
            if f.turn != turnNo, dolls[i].errand <= 0 { dolls[i].goal = planned(i) }   // 나는 사이에 때가 바뀌었으면 새 자리로
            let to = at(dolls[i].goal.room, dolls[i].goal.fx)
            dolls[i].held = nil; dolls[i].moving = false; dolls[i].hop = 0
            if f.turn == turnNo { dolls[i].x = to.x; dolls[i].y = to.y; dolls[i].up = 0; f.land?() }
            else { dolls[i].y = min(dolls[i].y, to.y) }
        }
    }

    override func step(_ dt: Double) {
        trapK += dt; hornK += dt; ropeK += dt; mirrorK += dt; noseK += dt; phonoK += dt; trunkK += dt; brushK += dt; fishK += dt; tubK += dt
        drumK += dt; hoopK += dt; clapK += dt; lightK += dt; candyK += dt; cannonK += dt; basketK += dt; ringsK += dt
        for i in pans.indices { pans[i] += dt }
        sealBall = max(0, sealBall - dt)
        if fuse > 0 { fuse = max(0.001, fuse - dt) }
        stepFlights(dt)

        // 높은 줄: 올려놓은 인형은 양산을 들고 줄 위를 왔다 갔다 한다
        for i in dolls.indices {
            let d = dolls[i]
            let on = d.held == nil && !d.falling && d.goal.room == wire && d.goal.spot == nil && d.goal.pose == .stand && d.errand <= 0 && tale == nil && !cast[i].roams
            if !on {
                walkT[i] = 0.7
                if d.prop == 1, d.held == nil, d.goal.room != wire || d.errand > 0 { dolls[i].prop = 0 }
                continue
            }
            guard d.settled else { continue }
            walkT[i] -= dt
            if walkT[i] <= 0 {
                walkT[i] = 0.9
                dolls[i].goal.fx = d.goal.fx < 0.5 ? 0.82 : 0.18
                dolls[i].pace = 0.42 * 1.15 / cast[i].speed
                if cast[i].isPerson { dolls[i].prop = 1 }
                S.tick(2)
            }
        }
        // 그네: 앉은 인형은 그네와 함께 흔들린다
        let rider = swinger
        trapAmp += ((rider != nil ? 0.05 : 0.012) + 0.12 * exp(-trapK * 0.45) - trapAmp) * min(1, dt * 3)
        trapOff = sin(T * 2.4) * trapAmp
        if let i = rider {
            let r = rect(wire), fx = 0.5 + trapOff * m / max(1, Double(r.width))
            dolls[i].goal.fx = fx; dolls[i].x = Double(r.minX) + fx * Double(r.width)
        }
        // 외발자전거
        if uniT > 0 {
            uniT -= dt
            let d = dolls[monkey], ok = rideOn && d.held == nil && d.goal.room == props && d.errand > 0
            if ok, d.settled { dolls[monkey].goal.fx = d.goal.fx < 0.65 ? 0.9 : 0.44; dolls[monkey].pace = 1.2; S.tick(1) }
            if uniT <= 0 { uniT = 0; if ok { recall(monkey) }; rideOn = false }
        }
        // 팝콘
        let pan = at(kitchen, 0.18, up: 0.5)
        if pop == 1 {
            let was = popT
            popT += dt
            if Int(popT / 0.22) != Int(was / 0.22) { S.tick(Int.random(in: 0...4)); if Int.random(in: 0...2) == 0 { S.pop() } }   // 토독토독
            if popT > 5 {
                pop = 2; smell = 3.5
                S.bell(1568, 0.6); Haptic.buzz(9)
                stars(pan.x, pan.y - m * 0.1, 5)
                // 고소한 냄새에 원숭이와 사자가 몰려온다
                if send(monkey, .at(kitchen, 0.36), stay: 8, pace: 1.3, wait: 0.6, then: { [unowned self] in hop(monkey); say(monkey) }) { play(monkey, .startle) }
                send(lion, .at(kitchen, 0.62), stay: 8, pace: 1.4, wait: 1.0, then: { [unowned self] in play(lion, .tilt); say(lion) })
            }
        } else if pop == 2 { popT += dt }
        if smell > 0 {
            smell -= dt; acc += dt * 5
            if acc > 1 { acc = 0; emit(.smell, pan.x + Double.random(in: -0.1...0.1) * m, pan.y - m * 0.2, vx: Double.random(in: -0.12...0.12) * m, vy: -m * Double.random(in: 0.38...0.56), life: 3, size: m * 0.045, free: true) }
        }
        // 행진: 걷는 동안 북과 가락
        if telling("parade"), stage >= 1, stage <= 2, dolls.contains(where: { $0.moving && $0.goal.room == ring }) {
            marchAcc += dt
            if marchAcc > 0.3 {
                marchAcc = 0; marchN += 1
                S.drum(marchN % 2 == 0 ? 82 : 110, 0.45)
                let song = [5, 5, 7, 5, 8, 7, 5, 4]
                S.pluck(PENTA[song[marchN % song.count]], 0.35)
                if marchN % 4 == 0 { let p = above(master); tune(p.x, p.y, 1) }
            }
        }
    }

    // MARK: 건물 겉

    private var roofH: Double { min(m * 0.42, top * (wide ? 0.3 : 0.33)) }

    override func paintShell(_ ctx: GraphicsContext) {
        let cream = vc(0xfffaf0), red = Color.coral, x0 = bx - 12, x1 = bx + bw + 12, cx = (x0 + x1) / 2
        // 줄무늬 천막 몸통
        let body = hbox(x0, top - 2, x1 - x0, bottom - top + 6, 5)
        ctx.fill(body, with: .color(cream))
        var bg = ctx
        bg.clip(to: body)
        let n = max(6, Int((x1 - x0) / 28)), sw = (x1 - x0) / Double(n)
        for i in 0..<n where i % 2 == 0 { bg.fill(Path(CGRect(x: x0 + sw * Double(i), y: top - 2, width: sw, height: bottom - top + 6)), with: .color(red)) }
        // 뾰족 지붕과 물결 자락
        let peak = top - roofH, k = 8, fw = (x1 - x0 + 16) / Double(k)
        for i in 0..<k {
            let a = x0 - 8 + fw * Double(i), b = a + fw, c = i % 2 == 0 ? red : cream
            ctx.fill(hpoly([(cx + (a - cx) * 0.08, peak), (cx + (b - cx) * 0.08, peak), (b, top), (a, top)]), with: .color(c))
            ctx.fill(ellipsePath((a + b) / 2, top, fw / 2, 5), with: .color(c))
        }
        ctx.fill(hpoly([(cx, peak), (cx + (x1 + 8 - cx) * 0.08, peak), (x1 + 8, top), (cx + (x1 - cx) * 0.5, top)]), with: .color(vc(0x7a3a2e, 0.12)))
        // 꼭대기 깃발, 양옆 깃대
        let fh = min(m * 0.16, max(10, peak - 6))
        ctx.stroke(hseg(cx, peak + 2, cx, peak - fh), with: .color(vc(0x8a6238)), style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
        ctx.fill(hpoly([(cx, peak - fh), (cx + fh * 0.9, peak - fh * 0.78 + sin(T * 3) * 1.5), (cx, peak - fh * 0.5)]), with: .color(.sky))
        for s in [-1.0, 1.0] {
            let px = s < 0 ? x0 - 4 : x1 + 4
            ctx.stroke(hseg(px, top + 4, px, top - fh * 0.9), with: .color(vc(0x8a6238)), style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
            ctx.fill(hpoly([(px, top - fh * 0.9), (px - s * fh * 0.6, top - fh * 0.72), (px, top - fh * 0.5)]), with: .color(.mustard))
        }
    }

    override func paintOver(_ ctx: GraphicsContext) {
        // 무대 조명: 천장 등 둘에서 가운데로 내리꽂히는 빛기둥
        if lightOn {
            let r = rect(ring), w = Double(r.width), y0 = Double(r.minY) + m * 0.08, y1 = Double(r.maxY), cx = Double(r.minX) + w * 0.5
            let o = (0.16 + 0.22 * dark) * min(1, lightK * 4)
            for (i, fx) in [0.25, 0.75].enumerated() {
                let lx = Double(r.minX) + w * fx, sway = sin(T * 0.9 + Double(i) * 2) * m * 0.12
                ctx.fill(hpoly([(lx - m * 0.03, y0), (lx + m * 0.03, y0), (cx + sway + m * 0.3, y1), (cx + sway - m * 0.3, y1)]),
                         with: .linearGradient(Gradient(colors: [vc(0xfff3c4, o * 1.3), vc(0xfff3c4, o * 0.5)]), startPoint: CGPoint(x: lx, y: y0), endPoint: CGPoint(x: cx, y: y1)))
            }
            ctx.fill(ellipsePath(cx, y1 - 2, m * 0.42, m * 0.05), with: .color(vc(0xfff3c4, o * 1.6)))
        }
        // 저녁과 밤: 지붕 자락을 따라 켜지는 꼬마전구
        if dark > 0.15 {
            let x0 = bx - 20, x1 = bx + bw + 20, cx = (x0 + x1) / 2, peak = top - roofH, o = min(1, dark * 1.6)
            let tint: [UInt32] = [0xffe08a, 0xf9a8b8, 0x9fd8f0, 0xb8e6c2]
            for s in [-1.0, 1.0] {
                for i in 1...7 {
                    let f = Double(i) / 7, x = cx + (s < 0 ? x0 - cx : x1 - cx) * f, y = peak + (top - peak) * f + 6
                    let tw = 0.6 + 0.4 * sin(T * 2.2 + Double(i) * 1.3 + s)
                    ctx.fill(ellipsePath(x, y, 7, 7), with: .color(vc(tint[i % 4], 0.28 * o * tw)))
                    ctx.fill(ellipsePath(x, y, 2.6, 2.6), with: .color(vc(tint[i % 4], o)))
                }
            }
        }
    }

    // MARK: 방

    override func paintRoom(_ g: GraphicsContext, _ room: Int, _ w: Double, _ h: Double, front: Bool) {
        let d = Pen(g: g, k: m)
        switch room {
        case wire: paintWire(d, w / m, h / m, front)
        case dressing: paintDressing(d, w / m, h / m, front)
        case den: paintDen(d, w / m, h / m, front)
        case ring: paintRing(d, w / m, h / m, front)
        case kitchen: paintKitchen(d, w / m, h / m, front)
        default: paintProps(d, w / m, h / m, front)
        }
    }
    // 아래 그림들은 m을 1로 보는 붓(Pen)으로 그린다: w는 방 너비, Y는 바닥 높이(둘 다 m의 배수)

    private func paintWire(_ d: Pen, _ w: Double, _ Y: Double, _ front: Bool) {
        guard !front else { return }
        let cx = w / 2, lx = w * 0.06, rx = w * 0.94, wood = vc(0x8a6238), sl = slab / m
        // 천막 안쪽: 꼭대기에서 퍼지는 줄무늬
        var c = d.g
        c.clip(to: Path(CGRect(x: 0, y: 0, width: w * m, height: Y * m + slab)))
        let cp = Pen(g: c, k: m), n = 10
        cp.r(0, 0, w, Y + sl, 0, vc(0xf3cfba))
        for i in 0..<n {
            let a = -0.2 * w + 1.4 * w * Double(i) / Double(n), b = a + 1.4 * w / Double(n)
            cp.p([(cx + (a - cx) * 0.1, -0.3), (cx + (b - cx) * 0.1, -0.3), (b, Y + sl), (a, Y + sl)], vc(i % 2 == 0 ? 0xf8e6d2 : 0xf3cfba))
        }
        // 줄 아래 그물
        cp.r(lx, Y + 0.02, rx - lx, sl - 0.02, 0, vc(0x2f3b55, 0.14))
        var nx = lx
        while nx < rx { cp.l([(nx, Y + 0.02), (nx + sl, Y + sl)], vc(0xfffaf0, 0.7), 0.008); cp.l([(nx + sl, Y + 0.02), (nx, Y + sl)], vc(0xfffaf0, 0.7), 0.008); nx += sl * 1.2 }
        // 양쪽 기둥과 발판, 원숭이가 올라앉는 가로대
        for x in [lx, rx] { d.r(x - 0.022, 0, 0.044, Y + sl, 0, wood) }
        d.r(0, Y - 0.012, lx + 0.1, 0.04, 0.01, .beech); d.r(rx - 0.1, Y - 0.012, w - rx + 0.1, 0.04, 0.01, .beech)
        d.r(rx - 0.1, Y - 0.3, 0.16, 0.03, 0.012, .beech)
        // 줄: 누르면 튕기고, 누가 올라서면 살짝 처진다
        let load = dolls.contains { $0.held == nil && $0.goal.room == wire && $0.goal.lift < 0.1 && !$0.falling } ? 0.012 : 0
        let tw = load + (ropeK < 1.5 ? sin(ropeK * 30) * exp(-ropeK * 3.5) * 0.035 : 0)
        d.l([(lx, Y + 0.01), (cx, Y + 0.01 + tw), (rx, Y + 0.01)], vc(0xb58a58), 0.026)
        // 그네
        let tx = cx + trapOff, by = Y - 0.42
        d.l([(cx - 0.1, 0), (tx - 0.13, by)], vc(0xcdb48c), 0.014); d.l([(cx + 0.1, 0), (tx + 0.13, by)], vc(0xcdb48c), 0.014)
        d.r(tx - 0.16, by - 0.005, 0.32, 0.032, 0.016, .coral)
        for s in [-1.0, 1.0] { d.e(tx + s * 0.13, by + 0.011, 0.022, 0.022, .mustard) }
        // 팡파르 나팔: 누르면 행진이 시작된다
        let k = hornK < 0.6 ? 1 + sin(hornK / 0.6 * .pi) * 0.25 : 1
        var hg = d.g
        hg.translateBy(x: (lx + 0.06) * m, y: (Y - 0.52) * m); hg.rotate(by: .radians(-0.3)); hg.scaleBy(x: k, y: k)
        let hp = Pen(g: hg, k: m)
        hp.p([(0.0, 0.02), (0.15, 0.02), (0.075, 0.16)], .coral)
        hp.r(-0.1, -0.025, 0.16, 0.05, 0.02, vc(0xd9a441)); hp.p([(0.04, -0.03), (0.24, -0.13), (0.24, 0.13), (0.04, 0.03)], .mustard)
        hp.e(0.24, 0, 0.03, 0.13, vc(0xa87a22)); hp.e(-0.1, 0, 0.03, 0.04, vc(0xa87a22))
    }

    private func paintDressing(_ d: Pen, _ w: Double, _ Y: Double, _ front: Bool) {
        guard !front else { return }
        // 전구 달린 거울과 화장대: 누르면 광대가 와서 코를 붙인다
        let mx = w * 0.26, my = Y * 0.36, glow = mirrorK < 3 || lit[dressing]
        d.r(mx - 0.16, my - 0.2, 0.32, 0.4, 0.09, vc(0xd9a441)); d.r(mx - 0.125, my - 0.165, 0.25, 0.33, 0.07, vc(0xd6ecf2))
        d.l([(mx - 0.07, my - 0.08), (mx - 0.02, my - 0.13)], vc(0xffffff, 0.85), 0.02); d.l([(mx - 0.03, my - 0.04), (mx, my - 0.07)], vc(0xffffff, 0.85), 0.016)
        for i in 0..<8 {
            let a = Double(i) / 8 * TAU + .pi / 8, pulse = mirrorK < 3 ? 0.006 * sin(mirrorK * 12 + Double(i)) : 0
            if glow { d.e(mx + cos(a) * 0.17, my + sin(a) * 0.21, 0.045, 0.045, vc(0xffe08a, 0.35)) }
            d.e(mx + cos(a) * 0.17, my + sin(a) * 0.21, 0.024 + pulse, 0.024 + pulse, glow ? vc(0xfff3c4) : vc(0xf0dfbf))
        }
        d.r(mx - 0.19, Y - 0.3, 0.38, 0.035, 0.01, .beech)
        for s in [-1.0, 1.0] { d.r(mx + s * 0.15 - 0.015, Y - 0.27, 0.03, 0.27, 0, vc(0xb58a58)) }
        d.e(mx - 0.09, Y - 0.33, 0.032, 0.032, .coral); d.e(mx - 0.1, Y - 0.34, 0.01, 0.008, vc(0xffffff, 0.7))
        d.r(mx + 0.03, Y - 0.36, 0.08, 0.06, 0.015, vc(0xf2a6b8)); d.e(mx + 0.07, Y - 0.37, 0.045, 0.025, vc(0xfbf6ea))
        // 축음기: 누르면 왈츠
        let px = w * 0.66, py = Y * 0.46, bump = phonoK < 2.4 ? abs(sin(phonoK * 9)) * 0.012 : 0
        d.r(px - 0.13, py, 0.26, 0.025, 0.01, .beech)
        d.r(px - 0.09, py - 0.08 - bump, 0.18, 0.08, 0.015, vc(0x8a5c36)); d.e(px - 0.01, py - 0.085 - bump, 0.075, 0.016, .ink)
        d.p([(px + 0.03, py - 0.09 - bump), (px + 0.14, py - 0.3 - bump), (px - 0.04, py - 0.27 - bump)], .mustard)
        d.e(px + 0.05, py - 0.285 - bump, 0.095, 0.035, vc(0xd9a441), -0.17); d.e(px + 0.05, py - 0.285 - bump, 0.06, 0.02, vc(0xa87a22), -0.17)
        // 옷 궤짝: 누르면 용수철 인형이 튀어나온다
        let tx = w * 0.86, open = trunkK < 2.6
        if open {
            let up = min(1, trunkK * 5) * min(1, (2.6 - trunkK) * 3), bob = sin(trunkK * 14) * exp(-trunkK * 1.6) * 0.05
            let top = Y - 0.18 - (0.24 + bob) * up
            var pts: [(Double, Double)] = []
            for j in 0...6 { pts.append((tx + (j % 2 == 0 ? -0.035 : 0.035), Y - 0.18 + (top + 0.05 - (Y - 0.18)) * Double(j) / 6)) }
            d.l(pts, vc(0x8a98a8), 0.014)
            d.e(tx, top, 0.07, 0.07, vc(0xfdf3e7)); d.e(tx, top + 0.015, 0.022, 0.022, .coral)
            for s in [-1.0, 1.0] { d.e(tx + s * 0.028, top - 0.012, 0.009, 0.012, .ink); d.e(tx + s * 0.07, top - 0.01, 0.03, 0.03, vc(0xf28a3a)) }
            d.p([(tx - 0.045, top - 0.055), (tx, top - 0.16), (tx + 0.045, top - 0.055)], .plum)
            let lid = d.turned(tx - 0.14, Y - 0.18, -1.15)
            lid.r(0, -0.05, 0.28, 0.05, 0.02, vc(0x2f8f7a))
        } else { d.r(tx - 0.14, Y - 0.23, 0.28, 0.06, 0.025, vc(0x2f8f7a)) }
        d.r(tx - 0.14, Y - 0.18, 0.28, 0.18, 0.02, .sage)
        for x in [-0.09, 0.07] { d.r(tx + x, Y - 0.18, 0.025, 0.18, 0, .mustard) }
        d.r(tx - 0.02, Y - 0.17, 0.04, 0.05, 0.01, vc(0xd9a441))
        // 벽에 걸린 모자와 깃털 목도리
        let hx = w * 0.84, hy = Y * 0.3
        d.r(hx - 0.12, hy - 0.06, 0.24, 0.02, 0.01, .walnut)
        d.r(hx - 0.1, hy - 0.04, 0.09, 0.07, 0.01, .ink); d.r(hx - 0.12, hy + 0.02, 0.13, 0.018, 0.009, .ink)
        d.l([(hx + 0.07, hy - 0.04), (hx + 0.05, hy + 0.06), (hx + 0.09, hy + 0.14)], vc(0xf2a6b8), 0.035)
    }

    private func paintDen(_ d: Pen, _ w: Double, _ Y: Double, _ front: Bool) {
        let tx = w * 0.61, bx = w * 0.85
        if front {
            // 물통 앞쪽(물개의 아랫몸을 가린다)
            d.p([(tx - 0.16, Y - 0.2), (tx + 0.16, Y - 0.2), (tx + 0.13, Y), (tx - 0.13, Y)], .sky)
            d.r(tx - 0.145, Y - 0.12, 0.29, 0.035, 0, vc(0xfbf6ea, 0.8)); d.r(tx - 0.17, Y - 0.215, 0.34, 0.032, 0.016, vc(0x3a82b8))
            // 이층 침대의 이불
            d.r(bx - 0.135, Y - 0.2, 0.27, 0.15, 0.035, .coral); d.r(bx - 0.135, Y - 0.2, 0.27, 0.04, 0.02, vc(0xfbf6ea))
            d.star(bx, Y - 0.1, 0.035, vc(0xffffff, 0.5))
            d.r(bx - 0.135, Y - 0.58, 0.27, 0.12, 0.035, .sky); d.r(bx - 0.135, Y - 0.58, 0.27, 0.04, 0.02, vc(0xfbf6ea))
            d.star(bx, Y - 0.5, 0.03, vc(0xffffff, 0.5))
            return
        }
        // 짚더미
        let sx = w * 0.2
        d.dome(sx, Y, 0.27, 0.085, vc(0xe9c46a)); d.dome(sx - 0.06, Y, 0.16, 0.05, vc(0xf2d483))
        for i in 0..<7 { let x = sx - 0.22 + Double(i) * 0.07; d.l([(x, Y - 0.01), (x + 0.03 * (i % 2 == 0 ? 1 : -1), Y - 0.07 - vrand(i, 3) * 0.04)], vc(0xd9a441), 0.012) }
        // 벽에 건 빗: 누르면 단장이 사자 갈기를 빗긴다
        let bp = d.turned(w * 0.13, Y * 0.3, brushK < 1.5 ? sin(brushK * 13) * exp(-brushK * 2.5) * 0.6 : 0)
        bp.e(0, 0, 0.014, 0.014, .walnut); bp.l([(0, 0), (0, 0.05)], vc(0x8a6238), 0.01)
        bp.r(-0.055, 0.05, 0.11, 0.045, 0.015, .coral); bp.r(-0.05, 0.095, 0.1, 0.035, 0.005, vc(0xfbf6ea))
        for i in 0..<5 { bp.r(-0.045 + Double(i) * 0.02, 0.095, 0.006, 0.035, 0, vc(0xd9cdb8)) }
        // 생선 양동이: 누르면 물개에게 생선이 날아간다
        let fp = d.turned(w * 0.4, Y * 0.32, fishK < 1.5 ? sin(fishK * 13) * exp(-fishK * 2.5) * 0.5 : 0)
        fp.e(0, 0, 0.014, 0.014, .walnut); Pen(g: fp.turned(0, 0.07, .pi).g, k: m).arc(0, 0, 0.06, vc(0x5c6167), 0.012)
        for (x, c) in [(-0.035, 0x9fbccb), (0.03, 0xb9d2de)] { fp.p([(x - 0.02, 0.09), (x - 0.035, 0.02), (x + 0.02, 0.04), (x + 0.02, 0.09)], vc(UInt32(c))) }
        fp.p([(-0.075, 0.07), (0.075, 0.07), (0.055, 0.19), (-0.055, 0.19)], vc(0x7d8a96)); fp.r(-0.08, 0.065, 0.16, 0.022, 0.01, vc(0x5c6167))
        // 물통 뒤쪽과 물
        let slosh = tubK < 1 ? sin(tubK * 16) * exp(-tubK * 3) * 0.012 : 0
        d.e(tx, Y - 0.2, 0.16, 0.035, vc(0x3a82b8)); d.e(tx, Y - 0.195 + slosh, 0.145, 0.026, vc(0x9fd8f0))
        // 이층 침대
        for s in [-1.0, 1.0] { d.r(bx + s * 0.15 - 0.015, Y - 0.84, 0.03, 0.84, 0.01, .walnut) }
        d.r(bx - 0.15, Y - 0.47, 0.3, 0.035, 0.01, .walnut); d.r(bx - 0.15, Y - 0.07, 0.3, 0.05, 0.01, .walnut)
        d.r(bx - 0.135, Y - 0.22, 0.27, 0.16, 0.03, vc(0xfbf6ea)); d.r(bx - 0.135, Y - 0.6, 0.27, 0.14, 0.03, vc(0xfbf6ea))
        d.e(bx, Y - 0.25, 0.11, 0.05, vc(0xffffff)); d.e(bx, Y - 0.63, 0.11, 0.05, vc(0xffffff))
    }

    private func paintRing(_ d: Pen, _ w: Double, _ Y: Double, _ front: Bool) {
        guard !front else { return }
        // 관객석: 누르면 박수
        let seats: [UInt32] = [0x9db7d9, 0xb3c7e3, 0xa6bddc]
        for row in 0..<2 {
            let y = Y - 0.56 - Double(row) * 0.15, n = max(4, Int(w * 0.8 / 0.13)), off = row == 0 ? 0.0 : 0.5
            d.r(w * 0.08, y + 0.05, w * 0.84, 0.03, 0.01, vc(0x8fa8cc))
            for i in 0..<n {
                let x = w * 0.1 + w * 0.8 * (Double(i) + 0.5 + off * 0.6) / (Double(n) + 0.3)
                let bob = clapK < 1.4 ? abs(sin(clapK * 13 + Double(i) * 1.7 + Double(row))) * 0.025 : sin(T * 1.2 + Double(i)) * 0.004
                d.r(x - 0.04, y - 0.0 - bob, 0.08, 0.07, 0.03, vc(seats[(i + row) % 3])); d.e(x, y - 0.035 - bob, 0.04, 0.04, vc(seats[(i + row + 1) % 3]))
                if clapK < 1.4 { for s in [-1.0, 1.0] { d.e(x + s * 0.045, y - 0.07 - bob * 2, 0.014, 0.014, vc(seats[(i + row + 1) % 3])) } }
            }
        }
        // 깃발 줄
        let flags: [Color] = [.coral, .mustard, .sky, .sage, .plum], fn = max(6, Int(w / 0.16))
        d.l([(0, Y * 0.05), (w / 2, Y * 0.09), (w, Y * 0.05)], vc(0x8a6238, 0.7), 0.008)
        for i in 0..<fn {
            let f = (Double(i) + 0.5) / Double(fn), x = w * f, y = Y * (0.05 + 0.04 * (1 - abs(f - 0.5) * 2))
            d.p([(x - 0.045, y), (x + 0.045, y), (x, y + 0.09)], flags[i % 5])
        }
        // 천장 조명 둘
        for fx in [0.25, 0.75] {
            d.r(w * fx - 0.05, 0, 0.1, 0.06, 0.02, .ink); d.e(w * fx, 0.065, 0.045, 0.022, lightOn ? vc(0xfff3c4) : vc(0x8a98a8))
        }
        // 둥근 링의 턱
        let sn = max(8, Int(w / 0.14)), segw = w * 0.96 / Double(sn)
        for i in 0..<sn { d.r(w * 0.02 + segw * Double(i), Y - 0.045, segw, 0.045, 0, i % 2 == 0 ? .coral : vc(0xfffaf0)) }
        d.r(w * 0.02, Y - 0.05, w * 0.96, 0.012, 0.006, vc(0xb8452f))
        // 큰북: 누르면 공연이 시작된다
        let dx = drumFx(w * m) * w, pulse = drumK < 0.4 ? sin(drumK / 0.4 * .pi) * 0.015 : 0
        d.l([(dx - 0.1, Y), (dx, Y - 0.2), (dx + 0.1, Y)], .walnut, 0.025)
        d.e(dx, Y - 0.24, 0.15, 0.15, .coral); d.e(dx, Y - 0.24, 0.12 + pulse, 0.12 + pulse, vc(0xfffaf0))
        d.star(dx, Y - 0.24, 0.06, .mustard, drumK < 1 ? drumK * 4 : 0)
        let mp = d.turned(dx + 0.16, Y - 0.2, drumK < 0.5 ? -1.0 + sin(drumK / 0.5 * .pi) * 0.9 : -0.35)
        mp.l([(0, 0), (0, -0.2)], vc(0xb58a58), 0.018); mp.e(0, -0.22, 0.035, 0.035, vc(0xfbf6ea))
        // 받침대 둘(사자는 주황, 물개는 파랑)
        for (fx, c, e) in [(0.4, 0xe8604a, 0xb8452f), (0.84, 0x4fa3dc, 0x3a82b8)] {
            let x = w * fx
            d.p([(x - 0.11, Y), (x - 0.08, Y - 0.14), (x + 0.08, Y - 0.14), (x + 0.11, Y)], vc(UInt32(c)))
            d.r(x - 0.09, Y - 0.15, 0.18, 0.025, 0.01, vc(UInt32(e))); d.star(x, Y - 0.065, 0.035, .mustard)
        }
        // 고리: 누르면 사자가 넘는다
        let hx = w * 0.55, wob = hoopK < 1 ? 1 + sin(hoopK * 18) * exp(-hoopK * 4) * 0.12 : 1
        d.r(hx - 0.08, Y - 0.03, 0.16, 0.03, 0.01, .walnut); d.r(hx - 0.014, Y - 0.27, 0.028, 0.27, 0, .walnut)
        let hoop = ellipsePath(hx * m, (Y - 0.45) * m, 0.075 * m * wob, 0.19 * m)
        d.g.stroke(hoop, with: .color(.mustard), lineWidth: 0.034 * m)
        d.g.stroke(hoop, with: .color(.coral), style: StrokeStyle(lineWidth: 0.034 * m, dash: [0.05 * m, 0.05 * m]))
        d.star(hx, Y - 0.66, 0.035, .mustard, T)
        // 조명 스위치
        let sx = w * 0.96, sy = Y * 0.4
        d.r(sx - 0.045, sy - 0.07, 0.09, 0.14, 0.02, vc(0x5c6167)); d.r(sx - 0.012, sy - 0.045, 0.024, 0.09, 0.012, vc(0x2c2f33))
        d.e(sx, sy + (lightOn ? -0.035 : 0.035), 0.03, 0.03, lightOn ? .mustard : .coral)
    }

    private func paintKitchen(_ d: Pen, _ w: Double, _ Y: Double, _ front: Bool) {
        let bx = w * 0.84
        if front {   // 단장 침대의 줄무늬 이불
            d.r(bx - 0.135, Y - 0.25, 0.27, 0.22, 0.05, .coral); d.r(bx - 0.135, Y - 0.25, 0.27, 0.06, 0.03, vc(0xfbf6ea))
            for i in 0..<3 { d.r(bx - 0.1 + Double(i) * 0.085, Y - 0.19, 0.03, 0.16, 0, vc(0xffffff, 0.35)) }
            return
        }
        // 팝콘 기계: 누르면 토독토독 튀겨진다
        let px = w * 0.18, level = pop == 2 ? 1.0 : (pop == 1 ? clamp(popT / 5, 0, 1) : 0.12)
        for s in [-1.0, 1.0] { d.e(px + s * 0.08, Y - 0.045, 0.045, 0.045, .walnut); d.e(px + s * 0.08, Y - 0.045, 0.018, 0.018, .mustard) }
        d.r(px - 0.13, Y - 0.32, 0.26, 0.26, 0.02, .coral); d.r(px - 0.13, Y - 0.24, 0.26, 0.04, 0, vc(0xfffaf0)); d.star(px, Y - 0.14, 0.04, .mustard)
        d.r(px - 0.12, Y - 0.6, 0.24, 0.28, 0.02, vc(0xeaf5f7))
        var cg = d.g
        cg.clip(to: Path(CGRect(x: (px - 0.12) * m, y: (Y - 0.6) * m, width: 0.24 * m, height: 0.28 * m)))
        let cp = Pen(g: cg, k: m), corn = vc(0xfff3c4)
        cp.dome(px, Y - 0.32, 0.13, 0.03 + 0.17 * level, corn)
        for i in 0..<6 { cp.e(px - 0.09 + Double(i) * 0.036, Y - 0.33 - 0.15 * level * vrand(i, 5), 0.022, 0.02, vc(0xf9e39a)) }
        if pop == 1 { for i in 0..<5 { let a = abs(sin(T * 8 + Double(i) * 1.3)); cp.e(px - 0.08 + Double(i) * 0.04, Y - 0.36 - a * 0.2, 0.02, 0.018, corn) } }
        d.r(px - 0.03, Y - 0.6, 0.06, 0.05, 0.01, vc(0x5c6167))
        d.g.stroke(hbox((px - 0.12) * m, (Y - 0.6) * m, 0.24 * m, 0.28 * m, 0.02 * m), with: .color(vc(0xb8452f)), lineWidth: 2)
        d.p([(px - 0.16, Y - 0.6), (px + 0.16, Y - 0.6), (px + 0.1, Y - 0.68), (px - 0.1, Y - 0.68)], .coral)
        for i in 0..<4 { d.e(px - 0.12 + Double(i) * 0.08, Y - 0.6, 0.04, 0.022, i % 2 == 0 ? vc(0xfffaf0) : .coral) }
        // 솜사탕 기계: 누르면 솜사탕이 부푼다
        let cx = w * 0.62, spin = candyK < 6
        d.r(cx - 0.02, Y - 0.22, 0.04, 0.22, 0, vc(0x8a98a8)); d.r(cx - 0.09, Y - 0.025, 0.18, 0.025, 0.01, vc(0x5c6167))
        d.p([(cx - 0.15, Y - 0.34), (cx + 0.15, Y - 0.34), (cx + 0.1, Y - 0.21), (cx - 0.1, Y - 0.21)], vc(0xf2a6b8)); d.e(cx, Y - 0.34, 0.15, 0.03, vc(0xfbe3ea))
        if spin {
            let gk = min(1, candyK / 1.6), wob = candyK < 2 ? sin(candyK * 20) * 0.01 : 0
            d.l([(cx + wob, Y - 0.34), (cx + wob, Y - 0.42)], vc(0xfbf6ea), 0.014)
            for (i, o) in [(-0.04, 0.0), (0.04, 0.01), (0.0, -0.05)].enumerated() {
                d.e(cx + wob + o.0 * gk, Y - 0.46 - 0.06 * gk + o.1 * gk, 0.03 + 0.06 * gk, 0.03 + 0.05 * gk, vc(i == 2 ? 0xfbd3de : 0xf9bfcf))
            }
        }
        // 단장의 침대와 그 위 냄비 셋
        d.r(bx - 0.135, Y - 0.44, 0.27, 0.41, 0.06, .walnut)
        for s in [-1.0, 1.0] { d.r(bx + s * 0.1 - 0.02, Y - 0.06, 0.04, 0.06, 0.01, .walnut) }
        d.e(bx, Y - 0.29, 0.1, 0.07, vc(0xfbf6ea))
        d.l([(w * 0.7, Y * 0.13), (w * 0.99, Y * 0.13)], .walnut, 0.016)
        let tint: [Color] = [vc(0x5c6167), vc(0xd98a4a), .mustard]
        for i in 0..<3 {
            let pp = d.turned(w * (0.76 + 0.09 * Double(i)), Y * 0.13, pans[i] < 1.4 ? sin(pans[i] * 15) * exp(-pans[i] * 2.5) * 0.5 : 0)
            let r = 0.05 - Double(i) * 0.006
            pp.r(-0.008, 0, 0.016, 0.07, 0.004, vc(0x3f4347)); pp.e(0, 0.07 + r, r, r, tint[i]); pp.e(0, 0.07 + r, r * 0.7, r * 0.7, vc(0xffffff, 0.18))
        }
    }

    private func paintProps(_ d: Pen, _ w: Double, _ Y: Double, _ front: Bool) {
        guard !front else { return }
        // 대포: 누르면 광대가 들어가 펑
        let cx = w * 0.3, kick = cannonK < 0.5 ? sin(cannonK / 0.5 * .pi) * 0.05 : 0
        let bp = d.turned(cx - cos(aim) * kick, Y - 0.2 - sin(aim) * kick, aim)
        bp.e(-0.1, 0, 0.075, 0.095, vc(0x2a4266)); bp.r(-0.1, -0.095, 0.47, 0.19, 0.04, vc(0x34507c))
        bp.r(0.0, -0.105, 0.045, 0.21, 0.01, .mustard); bp.r(0.31, -0.11, 0.06, 0.22, 0.015, .mustard); bp.e(0.37, 0, 0.022, 0.085, vc(0x1f2a4d))
        bp.star(0.17, 0, 0.055, vc(0xfffaf0))
        if fuse > 0 {   // 불붙은 심지
            bp.l([(-0.16, 0), (-0.22, -0.05)], vc(0x8a6238), 0.012)
            bp.star(-0.23, -0.06, 0.035 + 0.012 * sin(T * 30), .mustard, T * 9); bp.e(-0.23, -0.06, 0.014, 0.014, vc(0xfffaf0))
        }
        d.r(cx - 0.1, Y - 0.12, 0.26, 0.05, 0.02, .walnut)
        d.e(cx + 0.02, Y - 0.11, 0.11, 0.11, .coral); d.e(cx + 0.02, Y - 0.11, 0.08, 0.08, vc(0xfffaf0))
        for i in 0..<4 { let a = Double(i) * .pi / 4; d.l([(cx + 0.02 - cos(a) * 0.08, Y - 0.11 - sin(a) * 0.08), (cx + 0.02 + cos(a) * 0.08, Y - 0.11 + sin(a) * 0.08)], .coral, 0.014) }
        d.e(cx + 0.02, Y - 0.11, 0.028, 0.028, .mustard)
        // 벽에 건 고리 셋
        let rx = w * 0.62, ry = Y * 0.28, jig = ringsK < 1.2 ? sin(ringsK * 16) * exp(-ringsK * 3) * 0.3 : 0
        d.e(rx, ry - 0.09, 0.014, 0.014, .walnut)
        for (i, c) in [Color.coral, .sky, .mustard].enumerated() {
            let p = d.turned(rx, ry - 0.09, jig * (1 + Double(i) * 0.4))
            p.g.stroke(ellipsePath(0, (0.09 - Double(i) * 0.012) * m, (0.085 - Double(i) * 0.02) * m, (0.09 - Double(i) * 0.012) * m), with: .color(c), lineWidth: 0.018 * m)
        }
        // 공 바구니: 누르면 공이 물개에게 날아간다
        let kx = w * 0.68, hopY = basketK < 0.4 ? sin(basketK / 0.4 * .pi) * 0.05 : 0
        d.e(kx - 0.06, Y - 0.19 - hopY, 0.055, 0.055, .coral); d.e(kx + 0.02, Y - 0.215 - hopY * 0.6, 0.06, 0.06, .sky); d.e(kx + 0.085, Y - 0.185 - hopY * 0.8, 0.05, 0.05, .mustard)
        d.r(kx - 0.04, Y - 0.225 - hopY * 0.6, 0.12, 0.016, 0, vc(0xfffaf0, 0.8))
        d.p([(kx - 0.14, Y - 0.17), (kx + 0.14, Y - 0.17), (kx + 0.105, Y), (kx - 0.105, Y)], vc(0xc99a62)); d.r(kx - 0.15, Y - 0.18, 0.3, 0.03, 0.012, vc(0x8a6238))
        for i in 0..<3 { d.l([(kx - 0.08 + Double(i) * 0.08, Y - 0.15), (kx - 0.07 + Double(i) * 0.07, Y - 0.01)], vc(0x8a6238, 0.5), 0.008) }
        // 외발자전거(원숭이가 타고 나가면 벽이 빈다)
        let ux = w * 0.88, uy = Y * 0.36
        d.r(ux - 0.05, uy - 0.13, 0.1, 0.02, 0.01, .walnut)
        if !(rideOn && uniT > 0) { Self.unicycle(d.turned(ux, uy + 0.12, 0), 0.09, T * 0.3) }
    }
    /// 외발자전거(바퀴 중심이 원점, 반지름 r)
    private static func unicycle(_ p: Pen, _ r: Double, _ spin: Double) {
        p.g.stroke(ellipsePath(0, 0, r * p.k, r * p.k), with: .color(.ink), lineWidth: r * 0.22 * p.k)
        for i in 0..<3 { let a = spin + Double(i) * .pi / 3; p.l([(-cos(a) * r, -sin(a) * r), (cos(a) * r, sin(a) * r)], vc(0x8a98a8), r * 0.1) }
        p.e(0, 0, r * 0.2, r * 0.2, .mustard)
        p.l([(0, 0), (0, -r * 2.1)], vc(0x8a98a8), r * 0.2); p.r(-r * 0.7, -r * 2.4, r * 1.4, r * 0.4, r * 0.2, .coral)
    }

    // MARK: 손에 든 것, 하는 일, 날아가는 것

    override func busy(_ g: GraphicsContext, _ n: Int, _ h: Double, _ t: Double, _ hands: inout [(Double, Double)]) {
        let twid = h * 0.14, ty = -h * 0.56
        switch n {
        case 0:   // 분첩·헝겊으로 문지르기(분장, 대포 닦기, 갈기 빗기)
            let hx = -twid - h * 0.2 + cos(t * 5) * h * 0.05, hy = ty + h * 0.04 + sin(t * 5) * h * 0.05
            g.fill(ellipsePath(hx - h * 0.03, hy, h * 0.075, h * 0.06), with: .color(vc(0xf9c9d4)))
            hands[0] = (hx, hy)
        case 1:   // 팝콘 주걱
            let hx = -twid - h * 0.18 + cos(t * 4) * h * 0.06, hy = ty + h * 0.16 + sin(t * 4) * h * 0.02
            hands[0] = (hx, hy)
            g.stroke(hseg(hx, hy, hx - h * 0.2, hy + h * 0.12), with: .color(vc(0xb58a58)), style: StrokeStyle(lineWidth: h * 0.035, lineCap: .round))
            g.fill(ellipsePath(hx - h * 0.23, hy + h * 0.14, h * 0.06, h * 0.045), with: .color(vc(0xb58a58)))
        case 2:   // 저글링: 공 셋이 머리 위로 돈다
            let tint: [Color] = [.coral, .sky, .sage]
            for i in 0..<3 {
                let ph = t * 3.4 + Double(i) * TAU / 3
                g.fill(ellipsePath(cos(ph) * h * 0.32, -h * 1.02 - sin(ph) * h * 0.26 - h * 0.12, h * 0.065, h * 0.065), with: .color(tint[i]))
            }
            hands = [(-twid - h * 0.14, ty + h * 0.06 + sin(t * 6.8) * h * 0.06), (twid + h * 0.14, ty + h * 0.06 - sin(t * 6.8) * h * 0.06)]
        default:  // 리본 돌리기
            let hx = twid + h * 0.14, hy = ty - h * 0.08
            var rib = Path()
            for j in 0..<14 {
                let q = Double(j) / 13, pt = CGPoint(x: hx + h * 0.08 + q * h * 0.5, y: hy - h * 0.16 + sin(t * 6 - q * 7) * h * 0.12 * (0.4 + q))
                if j == 0 { rib.move(to: pt) } else { rib.addLine(to: pt) }
            }
            g.stroke(rib, with: .color(.sage), style: StrokeStyle(lineWidth: h * 0.045, lineCap: .round, lineJoin: .round))
            g.stroke(hseg(hx, hy, hx + h * 0.08, hy - h * 0.16), with: .color(vc(0xb58a58)), style: StrokeStyle(lineWidth: h * 0.025, lineCap: .round))
            hands[1] = (hx, hy)
        }
    }

    override func carry(_ g: GraphicsContext, _ prop: Int, _ h: Double) {
        let d = Pen(g: g, k: h)
        if prop == 1 {   // 줄 타는 양산
            d.l([(0, 0.08), (0, -0.3)], vc(0x8a6238), 0.025)
            d.dome(0, -0.26, 0.34, 0.2, .coral)
            for x in [-0.23, 0.0, 0.23] { d.dome(x, -0.26, 0.115, 0.18, x == 0 ? vc(0xfffaf0) : .coral) }
            for x in [-0.115, 0.115] { d.dome(x, -0.26, 0.06, 0.19, vc(0xfffaf0, 0.9)) }
            d.e(0, -0.47, 0.025, 0.025, .mustard)
        } else {         // 솜사탕
            d.l([(0, 0.1), (0, -0.12)], vc(0xfbf6ea), 0.025)
            d.e(-0.05, -0.18, 0.11, 0.1, vc(0xf9bfcf)); d.e(0.06, -0.2, 0.1, 0.1, vc(0xf9bfcf)); d.e(0, -0.27, 0.1, 0.09, vc(0xfbd3de))
        }
    }

    override func paintToss(_ g: GraphicsContext, _ kind: Int) {
        let d = Pen(g: g, k: m)
        switch kind {
        case 0:   // 팝콘 봉지
            d.p([(-0.04, -0.03), (0.04, -0.03), (0.03, 0.06), (-0.03, 0.06)], vc(0xfffaf0)); d.r(-0.012, -0.03, 0.024, 0.09, 0, .coral)
            for (x, y) in [(-0.025, -0.045), (0.02, -0.05), (0.0, -0.07)] { d.e(x, y, 0.022, 0.02, vc(0xfff3c4)) }
        case 1:   // 줄무늬 공
            d.e(0, 0, 0.06, 0.06, .coral); d.r(-0.058, -0.012, 0.116, 0.024, 0, vc(0xfffaf0)); d.star(0, 0, 0.02, .mustard)
        case 2:   // 생선
            d.e(0, 0, 0.065, 0.028, vc(0x9fbccb)); d.p([(-0.05, 0), (-0.09, -0.028), (-0.09, 0.028)], vc(0x9fbccb)); d.e(0.035, -0.006, 0.006, 0.006, .ink)
        case 3:   // 꽃다발
            d.p([(-0.02, 0.07), (0.02, 0.07), (0.05, -0.01), (-0.05, -0.01)], .sage)
            for (x, y, c) in [(-0.035, -0.03, Color.coral), (0.035, -0.03, .mustard), (0.0, -0.055, vc(0xf2a6b8))] { d.e(x, y, 0.03, 0.03, c); d.e(x, y, 0.01, 0.01, vc(0xfffaf0)) }
        default:  // 바나나
            Pen(g: d.turned(0, -0.03, .pi).g, k: m).arc(0, 0, 0.05, .mustard, 0.028)
            d.e(-0.05, -0.03, 0.01, 0.012, vc(0x8a6238))
        }
    }

    // MARK: 사자·물개·원숭이(발밑이 원점, 오른쪽을 본다)

    private func shutEye(_ g: GraphicsContext, _ x: Double, _ y: Double, _ r: Double) {
        var e = Path(); e.addArc(center: CGPoint(x: x, y: y), radius: r, startAngle: .radians(0.2), endAngle: .radians(.pi - 0.2), clockwise: false)
        g.stroke(e, with: .color(.ink), style: StrokeStyle(lineWidth: 1.4, lineCap: .round))
    }

    private func paintLion(_ g: GraphicsContext, _ v: HView) {
        let c = v.c, d = Pen(g: g, k: c), fur = vc(0xedb64f), mane = vc(0xb9652a), pale = vc(0xf7d98a), dk = vc(0xd9a23f)
        if v.asleep {   // 짚 위에 엎드려 잔다
            d.l([(-0.95, -0.3), (-1.35, -0.14), (-1.1, 0.0)], fur, 0.1); d.e(-1.08, -0.01, 0.1, 0.08, mane)
            d.e(-0.2, -0.32, 0.92, 0.34 + sin(v.t * 1.5) * 0.015, fur)
            for i in 0..<8 { let a = Double(i) / 8 * TAU; d.e(0.7 + cos(a) * 0.42, -0.4 + sin(a) * 0.38, 0.2, 0.2, mane) }
            d.e(0.7, -0.4, 0.44, 0.4, mane); d.e(0.76, -0.34, 0.36, 0.32, fur); d.e(0.8, -0.24, 0.2, 0.13, pale)
            shutEye(g, c * 0.64, -c * 0.4, c * 0.07); shutEye(g, c * 0.94, -c * 0.4, c * 0.07)
            d.p([(0.74, -0.3), (0.88, -0.3), (0.81, -0.23)], vc(0x8a4a2e))
            d.e(0.4, -0.06, 0.2, 0.08, pale)
            return
        }
        let run = v.moving ? sin(v.t * 11) : 0
        d.l([(-0.8, -0.74), (-1.25, -1.0 + run * 0.08), (-1.18, -1.3)], fur, 0.09); d.e(-1.18, -1.36, 0.13, 0.13, mane)
        if v.held {     // 훌쩍 뛰는 중: 다리를 쭉 뻗는다
            d.l([(-0.6, -0.55), (-1.15, -0.32)], dk, 0.2); d.l([(0.4, -0.55), (1.0, -0.42)], dk, 0.2)
        } else {
            for (i, x) in [-0.62, -0.32, 0.2, 0.5].enumerated() {
                let s = (i % 2 == 0 ? 1.0 : -1.0) * run * 0.16
                d.l([(x, -0.45), (x + s, -0.08)], i % 2 == 0 ? fur : dk, 0.2); d.e(x + s + 0.03, -0.05, 0.12, 0.06, pale)
            }
        }
        d.e(-0.08, -0.74, 0.86, 0.42, fur); d.e(-0.05, -0.56, 0.58, 0.18, pale)
        var hg = g
        hg.translateBy(x: c * 0.78, y: -c * 1.14)
        if v.act == .tilt { hg.rotate(by: .radians(sin(v.actT * 3.4) * 0.3 * min(1, (2.6 - v.actT) / 0.4))) }
        let h = Pen(g: hg, k: c)
        for i in 0..<9 { let a = Double(i) / 9 * TAU; h.e(cos(a) * 0.5, sin(a) * 0.5, 0.25, 0.25, mane) }
        h.e(0, 0, 0.52, 0.52, mane)
        for s in [-1.0, 1.0] { h.e(0.04 + s * 0.3, -0.36, 0.13, 0.13, fur); h.e(0.04 + s * 0.3, -0.36, 0.07, 0.07, pale) }
        h.e(0.04, 0.02, 0.4, 0.38, fur); h.e(0.08, 0.17, 0.23, 0.16, pale)
        let k = v.act == .startle ? 1.5 : 1.0
        if v.act == .tilt { shutEye(hg, -c * 0.1, -c * 0.03, c * 0.07); shutEye(hg, c * 0.25, -c * 0.03, c * 0.07) }   // 기분 좋아 눈을 감는다
        else { for x in [-0.1, 0.25] { h.e(x, -0.05, 0.055 * k, 0.07 * k, .ink); h.e(x - 0.015, -0.075, 0.018, 0.018, .white) } }
        h.p([(0.0, 0.08), (0.16, 0.08), (0.08, 0.16)], vc(0x8a4a2e))
        if v.act == .munch { h.e(0.08, 0.25, 0.07, 0.03 + abs(sin(v.actT * 9)) * 0.05, .ink) }
        else { h.smile(0.08, 0.2, 0.08) }
        for s in [-1.0, 1.0] { h.e(0.08 + s * 0.3, 0.12, 0.07, 0.045, vc(0xe9867a, 0.4)) }
    }

    private func paintSeal(_ g: GraphicsContext, _ v: HView) {
        let c = v.c, d = Pen(g: g, k: c), fur = vc(0x7f8ea3), belly = vc(0xc3ccd6), dk = vc(0x66748a)
        func head(_ p: Pen, shut: Bool) {
            p.e(0, 0, 0.5, 0.46, fur); p.e(0.2, 0.12, 0.3, 0.22, belly); p.e(0.42, 0.03, 0.09, 0.07, .ink)
            for (i, y) in [0.1, 0.2].enumerated() { p.l([(0.3, y), (0.66, y - 0.04 + Double(i) * 0.12)], vc(0x2f3b55, 0.45), 0.02) }
            if shut { shutEye(p.g, c * 0.08, -c * 0.12, c * 0.08) }
            else { let k = v.act == .startle ? 1.5 : 1.0; p.e(0.08, -0.12, 0.07 * k, 0.085 * k, .ink); p.e(0.06, -0.15, 0.022, 0.022, .white) }
        }
        /// 코끝에서 도는 공
        func ball(_ x: Double, _ y: Double) {
            guard sealBall > 0 else { return }
            let k = min(1, sealBall * 3), b = d.turned(x, y - 0.34 * k, v.t * 7)
            b.e(0, 0, 0.34 * k, 0.34 * k, .coral); b.r(-0.33 * k, -0.07 * k, 0.66 * k, 0.14 * k, 0, vc(0xfffaf0)); b.star(0, 0, 0.12 * k, .mustard)
        }
        let clap = v.act == .tilt ? abs(sin(v.actT * 10)) : -1.0, up = sealBall > 0 ? -0.5 : 0.0
        if v.asleep {   // 물통 가장자리에 턱을 걸치고 잔다
            let bob = sin(v.t * 1.6) * 0.03
            d.e(0, -0.1 + bob, 0.95, 0.3, fur); d.e(0.05, -0.2 + bob, 0.62, 0.16, belly); d.p([(-0.85, -0.1 + bob), (-1.3, -0.34 + bob), (-1.25, 0.02 + bob)], dk)
            head(d.turned(0.82, -0.24 + bob, -0.3), shut: true)
            return
        }
        if v.pose == .soak, !v.moving, !v.held {   // 물 밖으로 목까지 내밀었다
            let bob = sin(v.t * 2) * 0.06
            d.r(-0.36, -0.55 + bob, 0.72, 1.3, 0.36, fur); d.e(0.04, -0.2 + bob, 0.24, 0.3, belly)
            if clap >= 0 { for s in [-1.0, 1.0] { d.e(s * (0.34 - clap * 0.22), -0.42 + bob, 0.16, 0.28, dk, s * (0.9 - clap * 0.5)) } }
            head(d.turned(0.05, -0.85 + bob, up + (v.act == .munch ? sin(v.actT * 9) * 0.12 : 0)), shut: false)
            ball(0.3, -1.3 + bob)
            return
        }
        // 뭍에서는 꼬리로 앉아 몸을 세운다
        let gal = v.moving ? abs(sin(v.t * 9)) : 0
        d.p([(-0.7, -0.12), (-1.25, -0.34 - gal * 0.1), (-1.2, 0.0)], dk)
        d.e(-0.25, -0.3, 0.7, 0.32, fur)
        d.e(0.18, -0.72 - gal * 0.05, 0.42, 0.72, fur, 0.35); d.e(0.3, -0.62 - gal * 0.05, 0.22, 0.48, belly, 0.35)
        if clap >= 0 { for s in [-1.0, 1.0] { d.e(0.62 + s * (0.2 - clap * 0.16), -0.72, 0.13, 0.26, dk, s * (0.8 - clap * 0.5)) } }
        else { d.p([(0.3, -0.42), (0.78, -0.12), (0.22, -0.1)], dk) }
        head(d.turned(0.5, -1.34 - gal * 0.05, up + (v.act == .tilt || v.act == .munch ? sin(v.actT * 8) * 0.14 : 0)), shut: false)
        ball(0.78, -1.72 - gal * 0.05)
    }

    private func paintMonkey(_ g: GraphicsContext, _ v: HView) {
        let c = v.c, br = vc(0x8a5a36), tan = vc(0xf0cfa0), d0 = Pen(g: g, k: c)
        if v.asleep {   // 꼬리를 말고 웅크려 잔다
            d0.l([(-0.4, -0.2), (-0.75, -0.1), (-0.7, 0.2), (-0.3, 0.2)], br, 0.1)
            d0.e(0, -0.42, 0.62, 0.44, br); d0.r(-0.5, -0.6, 0.8, 0.4, 0.2, .coral)
            d0.e(0.42, -0.56, 0.38, 0.36, br); d0.e(0.5, -0.5, 0.25, 0.23, tan); d0.e(0.1, -0.74, 0.13, 0.13, br)
            shutEye(g, c * 0.42, -c * 0.54, c * 0.06); shutEye(g, c * 0.62, -c * 0.54, c * 0.06)
            return
        }
        let ride = rideOn && uniT > 0 && !v.held
        var q = g
        if ride { Self.unicycle(d0.turned(0, -0.5, 0), 0.5, v.t * (v.moving ? 9 : 0)); q.translateBy(x: 0, y: -c * 1.25) }
        let d = Pen(g: q, k: c), run = v.moving && !ride ? sin(v.t * 14) : 0, ped = ride && v.moving ? sin(v.t * 9) * 0.12 : 0
        d.l([(-0.3, -0.42), (-0.78, -0.5), (-0.92, -0.95), (-0.66, -1.2)], br, 0.1)
        d.l([(-0.15, -0.36), (-0.25 + run * 0.2, ped)], br, 0.16); d.l([(0.15, -0.36), (0.25 - run * 0.2, -ped)], br, 0.16)
        d.e(0, -0.68, 0.4, 0.5, br); d.r(-0.37, -0.98, 0.74, 0.46, 0.16, .coral); d.e(0.05, -0.7, 0.17, 0.2, tan)
        for y in [-0.82, -0.66] { d.e(0.05, y, 0.03, 0.03, .mustard) }
        let cheer = v.act == .cheer || v.act == .startle || v.held || ride
        if cheer { for s in [-1.0, 1.0] { d.l([(s * 0.32, -0.9), (s * 0.62, -1.38 + sin(v.t * 12) * 0.05)], br, 0.14) } }
        else { d.l([(0.3, -0.9), (0.56, -0.56 + run * 0.1)], br, 0.14); d.l([(-0.3, -0.9), (-0.52, -0.6 - run * 0.1)], br, 0.14) }
        var hg = q
        hg.translateBy(x: c * 0.08, y: -c * 1.44)
        if v.act == .tilt { hg.rotate(by: .radians(sin(v.actT * 3.4) * 0.35 * min(1, (2.6 - v.actT) / 0.4))) }
        let h = Pen(g: hg, k: c)
        for s in [-1.0, 1.0] { h.e(s * 0.44, 0.02, 0.17, 0.17, br); h.e(s * 0.44, 0.02, 0.09, 0.09, tan) }
        h.e(0, 0, 0.44, 0.42, br); h.e(0.06, 0.08, 0.3, 0.27, tan)
        let k = v.act == .startle ? 1.5 : 1.0
        for x in [-0.07, 0.2] { h.e(x, -0.02, 0.05 * k, 0.065 * k, .ink) }
        if v.act == .munch { h.e(0.07, 0.2, 0.08, 0.03 + abs(sin(v.actT * 9)) * 0.05, .ink) } else { h.smile(0.07, 0.15, 0.09) }
        h.p([(-0.2, -0.34), (0.2, -0.34), (0.14, -0.66), (-0.14, -0.66)], .coral)
        h.l([(0, -0.66), (0.2, -0.58 + sin(v.t * 5) * 0.03)], .mustard, 0.04)
    }

    // MARK: 마을에 놓이는 그림(문 앞에서 손 흔드는 식구들. 100×100 칸, 땅은 y≈86)

    static func icon(_ g: GraphicsContext, _ t: Double) {
        let d = Pen(g: g, k: 1), skin = vc(0xf0d9b5), white = vc(0xfbf6ea)
        // 단장: 빨간 옷에 높은 모자
        let b = abs(sin(t * 2.2)) * 2
        d.e(15, 89, 11, 2.4, vc(0x2f3b55, 0.12))
        d.p([(5, 88), (9, 66 - b), (21, 66 - b), (25, 88)], vc(0xd9483b)); d.p([(13.6, 66 - b), (16.4, 66 - b), (15.6, 80 - b), (14.4, 80 - b)], white)
        d.e(15, 60 - b, 7.6, 7.6, skin)
        d.r(9.6, 41 - b, 10.8, 13, 1, vc(0x2f3b55)); d.r(9.6, 50 - b, 10.8, 2.6, 0, .coral); d.r(6, 53 - b, 18, 2.2, 1.1, vc(0x1f2a4d))
        for s in [-1.0, 1.0] { d.e(15 + s * 2.8, 59.5 - b, 0.9, 1.2, .ink); d.e(15 + s * 2.2, 63.2 - b, 2.3, 0.9, vc(0x3a2a1e), s * 0.3) }
        d.e(27, 70 - b + sin(t * 9) * 1.6, 2.2, 2.2, skin)
        // 폴짝거리는 광대
        let h = abs(sin(t * 2.6 + 1)) * 6
        d.e(84, 89, 9, 2, vc(0x2f3b55, 0.12))
        d.p([(76, 88 - h), (79, 73 - h), (89, 73 - h), (92, 88 - h)], .mustard)
        d.e(81, 83 - h, 1.5, 1.5, .coral); d.e(86.5, 79 - h, 1.5, 1.5, .sky); d.e(88, 85 - h, 1.3, 1.3, .sage)
        for s in [-1.0, 1.0] { d.e(84 + s * 6.4, 67 - h, 3, 3, vc(0xf28a3a)) }
        d.e(84, 68 - h, 6.2, 6.2, vc(0xfdf3e7))
        d.p([(81.2, 63 - h), (84, 54 - h), (86.8, 63 - h)], .sky); d.e(84, 54 - h, 1.3, 1.3, .coral)
        for s in [-1.0, 1.0] { d.e(84 + s * 2.3, 67.6 - h, 0.8, 1.05, .ink) }
        d.e(84, 69.8 - h, 1.5, 1.5, .coral)
        d.e(73, 74 - h + sin(t * 11) * 1.6, 1.9, 1.9, vc(0xfdf3e7))
        // 문 위로 오르내리는 줄무늬 공
        let by = 24 - abs(sin(t * 2)) * 8
        d.e(50, by, 5, 5, .coral); d.r(45.2, by - 1.1, 9.6, 2.2, 0, white); d.star(50, by, 1.6, .mustard, t)
    }
}
