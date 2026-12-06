import SwiftUI

// 등대 — "물과 바람" 마을의 건물 놀이(HouseKit의 견본).
// 등대지기 할아버지·손주·어부·갈매기·물개가 아침·낮·저녁·밤을 산다.
// 방: 0 등불 방, 1 망원경과 바다 지도 방, 2 침실, 3 부엌, 4 식탁 방, 5 선착장(왼쪽은 보트 창고, 오른쪽은 바다)
// 확인용: JOMUL_PLAY=lighthouse, JOMUL_HOUSE=0…3(때), JOMUL_HOUSE_STORY=lamp|horn|bell|fish|feed|scope|chart|lullaby|kettle|buoy|rod|vane|radio|hug|shell|jig|pet

extension Play {
    static let lighthouse = Play(id: "lighthouse", name: "등대", hint: "등불을 켜고 종을 치고 식구들을 옮겨 보세요. 해를 누르면 때가 바뀌어요.",
                                 make: { LighthouseModel() }, icon: LighthouseModel.icon)
}

final class LighthouseModel: HouseModel {
    // 등장인물과 방 번호
    private let keeper = 0, kid = 1, fisher = 2, gull = 3, seal = 4
    private let lampRoom = 0, lookout = 1, bedroom = 2, kitchen = 3, dining = 4, dock = 5
    private let sea = 0.14          // 선착장 바닥에서 물까지(m의 배수)
    private let seats = [0.24, 0.5, 0.76]

    // 물건들(숫자는 누른 뒤 지난 시간. 9는 가만히 있는 상태)
    private var lampOn = false, lampK = 9.0, hornK = 9.0, vane = 0.0, vaneV = 0.4
    private var fog = 0.0, fogTo = 0.0
    private var boatK = 0.0, boatTo = 0.0, boatBob = 9.0, moored = false
    private var scopeK = 9.0, chartK = 0.0, chartTo = 0.0, whale = 9.0
    private var boxK = 9.0
    private var fry = 0, fryT = 0.0, smell = 0.0, acc = 0.0, bellK = 9.0, kettleK = 9.0   // fry: 0 빈 팬, 1 굽는 중, 2 다 구워짐
    private var bowls = [1, 3, 1], clink = [9.0, 9.0, 9.0], radioK = 9.0, munchAcc = 0.0   // 그릇: 0 빈 그릇, 1 수프, 2 생선, 3 빵
    private var floats = [9.0, 9.0, 9.0], buoyK = 9.0, bite = 0.0, bucket = 0

    // MARK: 등장인물·방·하루

    override func build() {
        let white = vc(0xfbf6ea), navy = vc(0x2f3b55)
        cast = [
            // 등대지기 할아버지: 남색 외투에 금단추, 선장 모자, 흰 수염
            .person(tall: 0.44, voice: 174.6, HLook(
                robe: 0x34507c,
                trim: { g, h in
                    for y in [-0.2, -0.34] { for s in [-1.0, 1.0] { g.fill(ellipsePath(s * h * 0.05, h * y, h * 0.022, h * 0.022), with: .color(.mustard)) } }
                    g.fill(hbox(-h * 0.25, -h * 0.05, h * 0.5, h * 0.05), with: .color(white))
                },
                hat: { g, r in
                    g.fill(ellipsePath(0, -r * 1.0, r * 0.98, r * 0.45), with: .color(white))
                    g.fill(hbox(-r * 0.92, -r * 0.94, r * 1.84, r * 0.32, r * 0.1), with: .color(navy))
                    g.fill(hbox(-r * 0.98, -r * 0.66, r * 1.96, r * 0.14, r * 0.07), with: .color(vc(0x1f2a4d)))
                    g.fill(ellipsePath(0, -r * 0.8, r * 0.13, r * 0.13), with: .color(.mustard))
                },
                beard: { g, r in g.fill(ellipsePath(0, r * 0.68, r * 0.8, r * 0.52), with: .color(white)) })),
            // 손주: 노란 비옷과 비 모자
            .person(tall: 0.3, voice: 523.25, HLook(
                robe: 0xf5c93a,
                trim: { g, h in
                    g.fill(hbox(-h * 0.012, -h * 0.56, h * 0.024, h * 0.56), with: .color(vc(0xd9a441)))
                    for y in [-0.14, -0.3] { g.fill(ellipsePath(h * 0.05, h * y, h * 0.028, h * 0.028), with: .color(.coral)) }
                },
                top: { g, r in
                    var c = g; c.clip(to: ellipsePath(0, 0, r, r))
                    c.fill(ellipsePath(0, -r * 0.78, r * 1.1, r * 0.55), with: .color(vc(0x6e4a2e)))
                },
                hat: { g, r in
                    g.fill(ellipsePath(0, -r * 0.74, r * 0.92, r * 0.6), with: .color(.mustard))
                    g.fill(hbox(-r * 1.25, -r * 0.5, r * 2.5, r * 0.2, r * 0.1), with: .color(vc(0xe0b02a)))
                })),
            // 어부: 초록 작업복에 주황 앞치마, 빨간 털모자, 갈색 수염
            .person(tall: 0.41, voice: 220, HLook(
                robe: 0x3f8f7c,
                trim: { g, h in
                    g.fill(hbox(-h * 0.11, -h * 0.42, h * 0.22, h * 0.42, h * 0.04), with: .color(vc(0xf28a3a)))
                    g.fill(hbox(-h * 0.25, -h * 0.07, h * 0.5, h * 0.07), with: .color(navy))
                },
                hat: { g, r in
                    g.fill(ellipsePath(0, -r * 0.72, r * 0.98, r * 0.56), with: .color(.coral))
                    g.fill(hbox(-r * 1.0, -r * 0.62, r * 2.0, r * 0.28, r * 0.12), with: .color(vc(0xb8452f)))
                    g.fill(ellipsePath(0, -r * 1.3, r * 0.2, r * 0.2), with: .color(white))
                },
                beard: { g, r in g.fill(ellipsePath(0, r * 0.72, r * 0.74, r * 0.42), with: .color(vc(0x8a5c36))) })),
            // 갈매기와 물개
            .animal(size: 0.11, speed: 1.7, flies: true,
                    say: { S.boing(960, 0.3); DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { S.boing(840, 0.28) } }, paint: LighthouseModel.paintGull),
            .animal(size: 0.15, speed: 0.85,
                    say: { S.boing(150, 0.5); DispatchQueue.main.asyncAfter(deadline: .now() + 0.26) { S.boing(165, 0.5) } }, paint: LighthouseModel.paintSeal),
        ]
        rooms = [
            // 0 등불 방: 유리 등실과 바깥 난간. 벽 없이 하늘이 보인다
            HRoom(wall: nil, shade: nil, walk: 0.2...0.8,
                  spots: [HSpot(0.36, .busy(0)), HSpot(0.64), HSpot(0.9, lift: 0.3, only: [gull]), HSpot(0.9, .sleep, lift: 0.3, only: [gull])]),
            // 1 망원경과 바다 지도
            HRoom(wall: 0xcfe3ea, window: 0.86, lamp: 0.56, lampTint: .sage, spots: [HSpot(0.4, .busy(1))]),
            // 2 침실
            HRoom(wall: 0xd9d3ea, window: 0.35, lamp: 0.65, lampTint: .plum, spots: [HSpot(0.2, .sleep), HSpot(0.5, .sleep), HSpot(0.8, .sleep)]),
            // 3 부엌
            HRoom(wall: 0xf2e3c4, window: 0.84, lamp: 0.66, spots: [HSpot(0.44, .busy(2))]),
            // 4 식탁 방
            HRoom(wall: 0xf3d9c6, window: 0.86, lamp: 0.5, lampTint: .mustard, spots: seats.map { HSpot($0, .eat) }),
            // 5 선착장: 왼쪽 절반은 보트 창고, 오른쪽은 바다. 사람은 나무 바닥 위에만 선다
            HRoom(wall: nil, shade: 0...0.58, walk: 0.07...0.52,
                  spots: [HSpot(0.48, .busy(3)), HSpot(0.27, .busy(4)), HSpot(0.86, .soak, lift: -sea, only: [seal]), HSpot(0.86, .nap, lift: -sea, only: [seal]),
                          HSpot(0.1, lift: 0.26, only: [gull])]),
        ]
        // 세로: 탑처럼 네 층(등불 방과 선착장은 넓게). 가로: 왼쪽에 등탑, 옆에 살림집
        layTall = HLayout(grid: [[0, 0], [1, 2], [3, 4], [5, 5]], shaft: 1, top: 0.2, bottom: 0.9)
        layWide = HLayout(grid: [[0, 1, 2], [3, 4, 5]], shaft: 1, side: 0.1, top: 0.27, bottom: 0.89)
        plan = [
            // 아침: 할아버지가 아침을 짓고 아이와 어부는 식탁에, 갈매기는 부엌을 기웃거린다
            [.spot(kitchen, 0), .spot(dining, 0), .spot(dining, 2), .at(kitchen, 0.66), .spot(dock, 2)],
            // 낮: 할아버지는 망원경, 아이는 선착장에서 공놀이, 어부는 낚시
            [.spot(lookout, 0), .spot(dock, 1), .spot(dock, 0), .spot(lampRoom, 2), .spot(dock, 2)],
            // 저녁: 할아버지는 등불을 닦고, 아이는 별을 보고, 어부가 저녁을 짓는다
            [.spot(lampRoom, 0), .spot(lookout, 0), .spot(kitchen, 0), .spot(dock, 4), .spot(dock, 2)],
            // 밤: 모두 잠들고 등불만 바다를 비춘다
            [.spot(bedroom, 0), .spot(bedroom, 1), .spot(bedroom, 2), .spot(lampRoom, 3), .spot(dock, 3)],
        ]
        pairs = [
            HPair(keeper, kid) { [unowned self] a, b in hug(a, b) },                                   // 할아버지와 아이: 꼭 안아 준다
            HPair(fisher, kid) { [unowned self] a, b in                                                 // 어부와 아이: 예쁜 소라를 건넨다
                give(a, b, 3) { [unowned self] in hop(b); play(b, .cheer); let p = above(b); stars(p.x, p.y, 5); S.glass(PENTA[8], 0.5) }
            },
            HPair(keeper, fisher, snug: 0.36) { [unowned self] a, b in dance(a, b, [5, 5, 7, 8, 7, 5, 4]) },   // 할아버지와 어부: 뱃노래에 맞춰 춤
            HPair(seal, nil) { [unowned self] a, b in pet(a, b) },                                      // 물개와 누구든: 쓰다듬으면 손뼉
            HPair(gull, nil) { [unowned self] a, b in pet(a, b) },                                      // 갈매기와 누구든
        ]
    }

    override func phaseChanged() {
        // 저녁부터 밤새 등불이 켜져 있다. 아침이면 끄고 배는 떠난다
        lampOn = phase >= 2; lampK = 0
        if phase == 0 { boatTo = 0; moored = false; bowls = [1, 3, 1] }
        fogTo = 0; bite = 0
    }
    override var busyNow: Bool { fry == 1 || (boatTo == 1 && !moored) || fog > 0.3 }

    // MARK: 이야기

    /// 등불: 켜면 빛줄기가 돌고, 돛단배가 들어오고, 어부가 선착장으로 마중 나간다
    private func lightUp() {
        lampOn.toggle(); lampK = 0; S.click(lampOn); Haptic.buzz(8)
        for i in present(lampRoom) { hop(i); play(i, lampOn ? .startle : .look) }
        guard lampOn else { boatTo = 0; moored = false; return }
        notes([PENTA[5], PENTA[7], PENTA[9]], gap: 0.1) { S.glass($0, 0.5) }
        let p = at(lampRoom, 0.5, up: 0.5)
        stars(p.x, p.y, 6)
        boatTo = 1
        send(fisher, .at(dock, 0.44), stay: 12, pace: 1.3, wait: 0.5, then: { [unowned self] in dolls[fisher].face = 1; hop(fisher); say(fisher) })
    }
    /// 배가 닿았다: 뱃고동, 생선 바구니가 어부에게 날아가고 물개가 반긴다
    private func landed() {
        moored = true; boatBob = 0
        notes([196, 261.63], gap: 0.22) { S.boing($0, 0.6) }
        Haptic.buzz(8)
        let b = boatPoint
        if here(fisher, dock), dolls[fisher].errand > 0 {
            toss(1, from: (b.x, b.y - m * 0.2), toDoll: fisher, dur: 0.7, spin: 0) { [unowned self] in
                dolls[fisher].prop = 2; play(fisher, .cheer); stay(fisher, 4)
                let p = above(fisher); hearts(p.x, p.y, 2); S.pop()
            }
        }
        if here(seal, dock) { hop(seal, delay: 0.3); play(seal, .tilt); dolls[seal].awake = 5; say(seal) }
    }

    /// 안개 나팔: 안개가 끼고 모두 망원경 방 창가로 모인다. 등불이 켜지면 안개가 걷히고 배가 무사히 들어온다
    private func blowHorn() {
        hornK = 0; Haptic.buzz(9)
        notes([130.81, 130.81], gap: 0.5) { S.boing($0, 0.85) }
        let p = at(lampRoom, 0.1, up: 0.5)
        tune(p.x - m * 0.2, p.y)
        guard !telling("fog") else { return }
        fogTo = 1
        begin(HTale(id: "fog", room: lookout,
                    places: [keeper: .spot(lookout, 0), kid: .at(lookout, 0.2), fisher: .at(lookout, 0.9), gull: .at(lookout, 0.66)],
                    pace: 1.25, sleepy: true, beats: [
            HBeat(.gathered(9)) { [unowned self] in   // 다 모였다: 창밖을 내다본다
                hornK = 0; S.boing(130.81, 0.85)
                for i in present(lookout) { play(i, .look) }
            },
            HBeat(.after(1.5)) { [unowned self] in    // 등불을 밝히면 안개가 걷힌다
                lampOn = true; lampK = 0; fogTo = 0; boatTo = 1
                S.click(true); notes([PENTA[5], PENTA[7], PENTA[9]], gap: 0.1) { S.glass($0, 0.5) }
            },
            HBeat(.after(2.6)) { [unowned self] in    // 만세
                for i in present(lookout) { hop(i, delay: Double(i) * 0.08); play(i, .cheer) }
                let p = at(lookout, 0.86, up: 0.7)
                stars(p.x, p.y, 6); S.boing(523.25, 0.4); notes([PENTA[5], PENTA[7], PENTA[9]], gap: 0.08) { S.glass($0, 0.45) }
                Haptic.buzz(6)
            },
            HBeat(.after(2.2)) {},
        ]))
    }

    /// 식사 종: 할아버지가 종을 흔들고 냄비를 들고 식탁으로, 모두 모여 먹는다(갈매기와 물개도 얻어먹으러 온다)
    private func ringBell() {
        bellK = 0; S.bell(1760, 0.45); Haptic.buzz(8)
        let p = at(kitchen, 0.5, up: 0.66)
        emit(.note, p.x + 8, p.y, vx: 16, vy: -36, life: 1.1, size: 3.5)
        guard !telling("meal") else { return }
        bowls = [0, 0, 0]
        begin(HTale(id: "meal", room: dining,
                    places: [keeper: .at(kitchen, 0.62), kid: .spot(dining, 0), fisher: .spot(dining, 2), gull: .at(dining, 0.38), seal: .at(dining, 0.1)],
                    lead: keeper, sleepy: true, beats: [
            HBeat(.there(keeper, 4)) { [unowned self] in    // 종 앞에 닿아 흔든다
                guard here(keeper, kitchen) else { return }
                bellK = 0; play(keeper, .ring); hop(keeper); Haptic.buzz(6)
                notes([1760, 1760, 1760], gap: 0.16) { S.bell($0, 0.4) }
            },
            HBeat(.after(1.1)) { [unowned self] in          // 냄비를 들고 식탁으로
                move(keeper, .spot(dining, 1))
                if free(keeper) { dolls[keeper].prop = 1 }
            },
            HBeat(.there(keeper, 9)) { [unowned self] in dolls[keeper].prop = 0; serve(0) },
            HBeat(.after(0.32)) { [unowned self] in serve(1) },
            HBeat(.after(0.32)) { [unowned self] in serve(2) },
            HBeat(.gathered(7)) { [unowned self] in         // 잘 먹겠습니다
                for i in dolls.indices { dolls[i].still = false }
                notes([PENTA[5], PENTA[7], PENTA[8]], gap: 0.1) { S.glass($0, 0.4) }
            },
            HBeat(.after(2.5)) { [unowned self] in          // 얻어먹으러 온 둘
                if here(gull, dining) { hop(gull); say(gull) }
                if here(seal, dining) { play(seal, .tilt); say(seal) }
            },
            HBeat(.after(6)) { [unowned self] in            // 다 먹었다: 그릇이 비고 모두 폴짝
                for (i, d) in dolls.enumerated() where d.settled && d.goal.room == dining && d.goal.pose == .eat && planned(i).room != dining {
                    if let s = d.goal.spot { bowls[s] = 0; clink[s] = 0 }
                }
                for i in present(dining) { hop(i, delay: Double(i) * 0.05) }
                S.boing(523.25, 0.4); S.glass(PENTA[9], 0.4)
            },
        ]))
        for i in [keeper, kid, fisher] { dolls[i].still = true }   // 음식이 다 차려질 때까지 수저를 들지 않는다
    }
    private func serve(_ k: Int) {
        bowls[k] = [1, 3, 1][k]; clink[k] = 0
        S.glass(PENTA[5 + k], 0.5); Haptic.buzz(4)
        let p = at(dining, seats[k], up: 0.38)
        stars(p.x, p.y, 2)
    }

    /// 생선 굽기: 다 구워지면 냄새에 갈매기와 물개가 몰려온다. 한 번 더 누르면 와 있는 식구가 받아먹는다
    private func tapPan() {
        let p = at(kitchen, 0.22, up: 0.36)
        switch fry {
        case 0:
            fry = 1; fryT = 0; S.click(true); S.squish(0.6); Haptic.buzz(8)
            if !dolls.contains(where: { $0.goal.room == kitchen && $0.goal.spot == 0 }) { send(keeper, .spot(kitchen, 0), stay: 8) }   // 굽는 사람이 없으면 할아버지가 온다
        case 1:
            S.squish(0.5); S.tick(2); Haptic.buzz(4)
            for _ in 0..<3 { emit(.steam, p.x + Double.random(in: -0.1...0.1) * m, p.y - m * 0.04, vx: Double.random(in: -8...8), vy: -30, life: 1.2, size: m * 0.03) }
        default:
            fry = 0; smell = 0; S.pop(); Haptic.buzz(6)
            if let e = [seal, gull, kid, fisher].first(where: { dolls[$0].held == nil && !dolls[$0].falling && roomAt(dolls[$0].x, dolls[$0].y - 2) == kitchen }) {
                toss(0, from: p, toDoll: e) { [unowned self] in fed(e) }
                stay(e, 4.5)
            } else {
                let k = bowls.firstIndex(of: 0) ?? 1
                toss(0, from: p, to: at(dining, seats[k], up: 0.36), dur: 0.85) { [unowned self] in
                    bowls[k] = 2; clink[k] = 0; S.glass(PENTA[5 + k], 0.5); Haptic.buzz(4)
                    for i in present(dining) where dolls[i].goal.spot == k { hop(i) }
                }
            }
        }
    }
    private func fed(_ i: Int) {
        hop(i); play(i, .munch); Haptic.buzz(4)
        let p = above(i)
        hearts(p.x, p.y, 1)
    }

    /// 망원경: 돌리면 아이가 달려와 들여다보고, 먼바다에서 고래가 물을 뿜는다
    private func turnScope() {
        scopeK = 0; S.tick(4); S.wood(PENTA[6], 0.4); Haptic.buzz(5)
        let k = dolls[kid]
        if k.goal.room == lookout, k.held == nil, k.errand > 0 || k.goal.spot == 0 {   // 벌써 와 있다
            stay(kid, 6)
            if k.settled { hop(kid); spout() }
            return
        }
        let taken = dolls.contains { $0.kind != kid && $0.goal.room == lookout && $0.goal.spot == 0 }
        send(kid, taken ? .at(lookout, 0.2) : .spot(lookout, 0), stay: 7, pace: 1.6, then: { [unowned self] in
            hop(kid); play(kid, .cheer); say(kid); spout()
        })
    }
    private func spout() { whale = 0; DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) { S.splash(0.5) } }

    /// 바다 지도: 종이배가 뱃길을 따라가고 할아버지가 와서 들여다본다
    private func tapChart() {
        chartTo += 1; S.pluck(PENTA[3 + Int(chartTo) % 5], 0.4); Haptic.buzz(4)
        if here(keeper, lookout), abs(dolls[keeper].goal.fx - 0.2) < 0.01 { stay(keeper, 5); hop(keeper); return }
        send(keeper, .at(lookout, 0.2), stay: 5, then: { [unowned self] in
            play(keeper, .look); hop(keeper)
            let p = at(lookout, 0.2, up: 0.75); stars(p.x, p.y, 3)
        })
    }

    /// 오르골: 자장가가 흐르면 침실에 있던 식구는 하품하고, 아이는 제 침대로 가서 눕는다
    private func playBox() {
        boxK = 0; Haptic.buzz(5)
        notes([7, 5, 4, 5, 7, 9, 7, 4].map { PENTA[$0] }, gap: 0.42) { S.glass($0, 0.4) }
        let p = at(bedroom, 0.86, up: 0.72)
        tune(p.x, p.y, 2)
        for i in present(bedroom) where cast[i].isPerson && dolls[i].goal.pose != .sleep { play(i, .yawn); dolls[i].drowsy = 3 }
        guard !(dolls[kid].goal.room == bedroom && dolls[kid].goal.pose == .sleep) else { return }
        guard let bed = ([1, 0, 2] as [Int]).first(where: { s in !dolls.contains { $0.kind != kid && $0.goal.room == bedroom && $0.goal.spot == s } }) else { return }
        if send(kid, .spot(bedroom, bed), stay: 12, wait: 1.2) { play(kid, .yawn); dolls[kid].drowsy = 6 }
    }

    /// 주전자: 삐이 하고 끓으면 할아버지가 와서 코코아를 타 아이(자고 있으면 어부)에게 건넨다
    private func tapKettle() {
        kettleK = 0; Haptic.buzz(6)
        notes([1568, 1760, 1975.5], gap: 0.12) { S.glass($0, 0.35) }
        send(keeper, .at(kitchen, 0.62), stay: 5, pace: 1.2, then: { [unowned self] in
            hop(keeper); S.drop(700, 0.4)
            let who = [kid, fisher].first { !isAsleep($0) && dolls[$0].held == nil } ?? keeper
            toss(2, from: at(kitchen, 0.82, up: 0.44), toDoll: who, dur: 0.8, spin: 0) { [unowned self] in fed(who) }
        })
    }

    /// 종 달린 부표: 땡 울리면 물개가 솟구쳐 손뼉을 친다
    private func ringBuoy() {
        buoyK = 0; S.bell(987.77, 0.6); Haptic.buzz(7)
        let p = at(dock, 0.96, up: -sea)
        for _ in 0..<6 { emit(.drop, p.x + Double.random(in: -8...8), p.y, vx: Double.random(in: -80...80), vy: Double.random(in: -220 ... -120), life: 0.7, size: 2.2, free: true) }
        if here(seal, dock) { hop(seal); play(seal, .tilt); dolls[seal].awake = 5; say(seal) }
        for i in present(dock) where i != seal { hop(i, delay: 0.12) }
    }

    /// 낚싯대: 어부가 와서 낚시를 하고, 잡은 물고기는 물개에게(없으면 양동이로) 던져 준다
    private func tapRod() {
        S.wood(PENTA[2], 0.5); Haptic.buzz(5)
        if here(fisher, dock), dolls[fisher].goal.spot == 0 { hop(fisher); if bite <= 0 { bite = 1.4 }; return }
        if send(fisher, .spot(dock, 0), stay: 9, pace: 1.3) { bite = 2.4 }
    }
    private func catchFish() {
        let x = dolls[fisher].x + height(fisher) * 0.75, y = at(dock, 0, up: -sea).y
        S.splash(0.6); Haptic.buzz(7)
        for _ in 0..<7 { emit(.drop, x + Double.random(in: -6...6), y, vx: Double.random(in: -90...90), vy: Double.random(in: -240 ... -130), life: 0.7, size: 2.2, free: true) }
        play(fisher, .cheer); hop(fisher)
        if here(seal, dock), !isAsleep(seal) {
            toss(4, from: (x, y), toDoll: seal, dur: 0.7) { [unowned self] in fed(seal); say(seal) }
        } else {
            toss(4, from: (x, y), to: at(dock, 0.3, up: 0.12), dur: 0.7) { [unowned self] in
                bucket = min(3, bucket + 1); S.pop(); S.glass(PENTA[6], 0.4)
                let p = at(dock, 0.3, up: 0.2); stars(p.x, p.y, 3)
            }
        }
    }

    /// 지붕 위 바람개비: 빙글 돌면 놀란 갈매기가 선착장까지 한 바퀴 날아갔다 온다
    private func spinVane() {
        vaneV = 14; S.tick(3); S.wood(PENTA[8], 0.4); Haptic.buzz(5)
        if send(gull, .spot(dock, 4), stay: 3.5, pace: 1.3, wait: 0.2, then: { [unowned self] in hop(gull); say(gull) }) { play(gull, .startle); hop(gull) }
    }

    /// 라디오: 뱃노래가 나오면 어부와 아이가 달려와 춤춘다
    private func tapRadio() {
        radioK = 0; Haptic.buzz(5)
        notes([5, 7, 8, 7, 5, 4, 5, 7].map { PENTA[$0] }, gap: 0.24) { S.pluck($0, 0.45) }
        let p = at(dining, 0.16, up: 0.78)
        tune(p.x, p.y)
        for i in present(dining) { play(i, .dance) }
        for (i, fx) in [(fisher, 0.36), (kid, 0.62)] where dolls[i].goal.room != dining {
            send(i, .at(dining, fx), stay: 5, pace: 1.5, then: { [unowned self] in play(i, .dance); hop(i) })
        }
    }

    // MARK: 누르기

    override func tap(_ room: Int, _ p: HTap) {
        switch room {
        case lampRoom:
            if p.hit(0.5, up: 0.45, r: 0.26) { lightUp() }
            else if p.hit(0.1, up: 0.44, r: 0.22) { blowHorn() }
        case lookout:
            let tx = (p.w * 0.4 + m * 0.34) / p.w
            if p.hit(tx, up: 0.45, r: 0.2) { turnScope() }
            else if p.wall(0.2, 0.34, r: 0.2) { tapChart() }
        case bedroom:
            if p.wall(0.86, 0.36, r: 0.17) { playBox() }
            else if p.up < m * 0.3 { S.squish(0.4); Haptic.buzz(3) }   // 폭신한 이불
        case kitchen:
            if p.wall(0.5, 0.36, r: 0.16) { ringBell() }
            else if p.hit(0.22, up: 0.38, r: 0.15) { tapPan() }
            else if p.hit(0.82, up: 0.42, r: 0.17) { tapKettle() }
            else if p.band(0.06, 0.4, up: 0, 0.3) { S.knock(.iron, 0.3); Haptic.buzz(4) }   // 화덕
        case dining:
            if p.wall(0.16, 0.36, r: 0.17) { tapRadio() }
            else if p.up > m * 0.2, p.up < m * 0.44, let i = seats.indices.min(by: { abs(seats[$0] * p.w - p.lx) < abs(seats[$1] * p.w - p.lx) }), abs(seats[i] * p.w - p.lx) < m * 0.16 {
                bowls[i] = (bowls[i] + 1) % 4; clink[i] = 0
                S.glass(PENTA[5 + i], 0.5); Haptic.buzz(4)
                for j in present(dining) where bowls[i] != 0 && dolls[j].goal.spot == i { hop(j); S.crunch(0.2) }   // 그 자리 식구가 새 음식을 반긴다
            }
        default:
            if p.hit(0.96, up: 0, r: 0.16) { ringBuoy() }
            else if p.hit(0.58, up: 0.26, r: 0.17) { tapRod() }
            else if p.lx < p.w * 0.46, p.ly < p.h * 0.55 {   // 그물에 매단 유리 부표
                let i = clamp(Int(((p.lx / p.w - 0.1) / 0.12).rounded()), 0, 2)
                floats[i] = 0; S.glass(PENTA[2 + i * 2] * 2, 0.5); Haptic.buzz(5)
            } else if p.lx > p.w * 0.6 {                    // 바다: 찰방
                if moored, abs(p.x - boatPoint.x) < m * 0.3 { boatBob = 0 }
                S.drop(PENTA[Int.random(in: 4...8)], 0.4); Haptic.buzz(4)
                for _ in 0..<5 { emit(.drop, p.x + Double.random(in: -10...10), max(p.y, at(dock, 0, up: -sea).y), vx: Double.random(in: -70...70), vy: Double.random(in: -200 ... -110), life: 0.6, size: 2.2, free: true) }
            }
        }
    }
    override func tapOutside(_ x: Double, _ y: Double) -> Bool {
        let v = roofTop
        if hypot(x - v.x, y - (v.y - m * 0.06)) < max(m * 0.24, 30) { spinVane(); return true }
        return false
    }

    /// (확인용) JOMUL_HOUSE_STORY=<이름>: 시작 2초 뒤 손 없이 벌어진다
    override func demo(_ name: String) -> [(Double, () -> Void)] {
        func go(_ f: @escaping (LighthouseModel) -> Void) -> () -> Void { { [unowned self] in f(self) } }
        switch name {
        case "lamp": return [(2, go { $0.lightUp() })]
        case "horn": return [(2, go { $0.blowHorn() })]
        case "bell": return [(2, go { $0.ringBell() })]
        case "fish": return [(2, go { $0.tapPan() })]
        case "feed": return [(2, go { $0.tapPan() }), (13, go { $0.tapPan() })]
        case "scope": return [(2, go { $0.turnScope() })]
        case "chart": return [(2, go { $0.tapChart() })]
        case "lullaby": return [(2, go { $0.playBox() })]
        case "kettle": return [(2, go { $0.tapKettle() })]
        case "buoy": return [(2, go { $0.ringBuoy() })]
        case "rod": return [(2, go { $0.tapRod() })]
        case "vane": return [(2, go { $0.spinVane() })]
        case "radio": return [(2, go { $0.tapRadio() })]
        case "hug": return [(2, go { $0.beside($0.kid, $0.keeper) })]
        case "shell": return [(2, go { $0.beside($0.kid, $0.fisher) })]
        case "jig": return [(2, go { $0.beside($0.keeper, $0.fisher) })]
        case "pet": return [(2, go { $0.place($0.kid, $0.dock, 0.5) }), (4, go { $0.place($0.seal, $0.dock, 0.42) })]
        default: return []
        }
    }

    // MARK: 물건들의 시간

    private var boatPoint: (x: Double, y: Double) {
        let home = at(dock, 0.72, up: -sea), k = boatK * boatK * (3 - 2 * boatK)
        return (W + m * 0.6 + (home.x - W - m * 0.6) * k, home.y)
    }
    /// 등실 지붕 꼭대기(화면 좌표)
    private var roofTop: (x: Double, y: Double) {
        let r = rect(lampRoom), gt = max(Double(r.minY) + m * 0.03, Double(r.maxY) - m * 0.9)
        return (Double(r.midX), gt - min(m * 0.4, max(8, gt - 14)))
    }

    override func step(_ dt: Double) {
        lampK += dt; hornK += dt; scopeK += dt; boxK += dt; bellK += dt; kettleK += dt; radioK += dt; buoyK += dt; boatBob += dt; whale += dt
        for i in clink.indices { clink[i] += dt; floats[i] += dt }
        vane += vaneV * dt; vaneV += (0.4 - vaneV) * min(1, dt * 0.9)
        fog += (fogTo - fog) * min(1, dt * 0.9)
        chartK += (chartTo - chartK) * min(1, dt * 3)
        // 배
        let before = boatK
        boatK = boatTo > boatK ? min(boatTo, boatK + dt / 5.5) : max(boatTo, boatK - dt / 5.5)
        if boatTo == 1, before < 1, boatK >= 1 { landed() }
        // 낚시: 어부가 낚싯대를 잡고 있으면 곧 입질이 온다
        if bite > 0, here(fisher, dock), dolls[fisher].goal.spot == 0 {
            bite -= dt
            if bite <= 0 { bite = 0; catchFish() }
        }
        // 굽는 중
        let pan = at(kitchen, 0.22, up: 0.36)
        if fry == 1 {
            let was = fryT
            fryT += dt
            if Int(fryT / 0.7) != Int(was / 0.7) { S.squish(0.22) }   // 지글지글
            acc += dt * 5
            if acc > 1 { acc = 0; emit(.steam, pan.x + Double.random(in: -0.08...0.08) * m, pan.y - m * 0.03, vx: Double.random(in: -8...8), vy: -26, life: 1.3, size: m * 0.028) }
            if fryT > 5 {
                fry = 2; smell = 3.5
                S.bell(1568, 0.6); Haptic.buzz(9)
                stars(pan.x, pan.y - m * 0.1, 5)
                // 고소한 냄새에 갈매기와 물개가 몰려온다
                if send(gull, .at(kitchen, 0.5), stay: 8, pace: 1.2, wait: 0.7, then: { [unowned self] in hop(gull); say(gull) }) { play(gull, .startle) }
                send(seal, .at(kitchen, 0.7), stay: 8, pace: 1.8, wait: 1.1, then: { [unowned self] in play(seal, .tilt); say(seal) })
            }
        } else if fry == 2 { fryT += dt }
        if smell > 0 {
            smell -= dt; acc += dt * 5
            if acc > 1 { acc = 0; emit(.smell, pan.x + Double.random(in: -0.1...0.1) * m, pan.y - m * 0.08, vx: Double.random(in: -0.12...0.12) * m, vy: -m * Double.random(in: 0.38...0.56), life: 3, size: m * 0.045, free: true) }
        }
        // 주전자 김
        if kettleK < 2.2, Int(T * 60) % 6 == 0 {
            let k = at(kitchen, 0.82, up: 0.5)
            emit(.steam, k.x + m * 0.08, k.y, vx: Double.random(in: 4...16), vy: -34, life: 1.1, size: m * 0.026)
        }
        // 식사 중: 냠냠
        if telling("meal"), stage >= 6 {
            munchAcc += dt
            if munchAcc > 0.5, dolls.contains(where: { $0.settled && $0.goal.room == dining && $0.goal.pose == .eat }) { munchAcc = 0; S.crunch(0.16 + Double.random(in: 0...0.08)) }
        }
        // 고래가 뿜는 물
        if whale > 0.7, whale < 1.5, Int(T * 60) % 3 == 0 {
            let w = whalePoint
            emit(.drop, w.x + m * 0.06, w.y - m * 0.08, vx: Double.random(in: -30...30), vy: Double.random(in: -260 ... -180), life: 0.6, size: 2, free: true)
        }
    }
    private var whalePoint: (x: Double, y: Double) {
        let s = at(dock, 0.74, up: -sea)
        return (s.x, min(s.y + m * 0.3, H - m * 0.1))
    }

    // MARK: 건물 겉과 바다

    override func paintGround(_ ctx: GraphicsContext) {
        let r5 = rect(dock), y = Double(r5.maxY) + m * sea, d = Pen(g: ctx, k: m)
        // 수평선의 먼 섬
        for (fx, rx) in [(0.06, 0.34), (0.9, 0.26)] { d.dome(W * fx / m, y / m + 0.01, rx, 0.1, vmix(0xb9dcd6, 0x2f4470, dark * 0.9)) }
        ctx.fill(Path(CGRect(x: -BLEED, y: y, width: W + BLEED * 2, height: H - y + BLEED)), with: .linearGradient(
            Gradient(colors: [vmix(0x8fd0e4, 0x2a3d6a, dark * 0.85), vmix(0x5fb0d4, 0x1b2a4d, dark * 0.85)]), startPoint: CGPoint(x: 0, y: y), endPoint: CGPoint(x: 0, y: y + m * 0.8)))
        for i in 0..<12 {   // 물비늘
            let x = vrand(i, 1) * W + sin(T * 0.5 + Double(i)) * 4, yy = y + 5 + vrand(i, 2) * m * 0.45, ww = 8 + 5 * sin(T * 1.4 + Double(i) * 1.7)
            ctx.fill(hbox(x - ww, yy, ww * 2, 2.4, 1.2), with: .color(.white.opacity(0.45 - 0.25 * dark)))
        }
        // 등대가 선 바위섬
        let top = Double(r5.maxY) + slab * 0.4, x1 = Double(r5.minX) + Double(r5.width) * 0.58
        ctx.fill(hpoly([(bx - m * 0.5, H + BLEED), (bx - m * 0.36, y + m * 0.04), (bx - 14, top), (x1 - 2, top), (x1 + m * 0.08, y + m * 0.2), (x1 + m * 0.12, H + BLEED)]), with: .color(vmix(0x9d978d, 0x3a4260, dark * 0.7)))
        ctx.fill(hpoly([(bx - m * 0.3, y + m * 0.02), (bx - 14, top), (bx + m * 0.4, top), (bx + m * 0.1, y + m * 0.12)]), with: .color(vmix(0xb8b3ab, 0x4a5272, dark * 0.7)))
    }

    override func paintShell(_ ctx: GraphicsContext) {
        let white = vc(0xfbf6ea), red = Color.coral, stone = vc(0xb8b3ab)
        // 흰 벽에 빨간 띠
        for room in [lookout, bedroom, kitchen, dining] {
            let r = rect(room)
            ctx.fill(hbox(Double(r.minX) - 10, Double(r.minY) - slab, Double(r.width) + 20, Double(r.height) + slab * 2, 4), with: .color(white))
        }
        for room in [lookout, bedroom, kitchen, dining] {
            let r = rect(room)
            ctx.fill(hbox(Double(r.minX) - 10, Double(r.maxY), Double(r.width) + 20, slab), with: .color(red))
            if Double(r.minY) < top + 1 {   // 맨 위층 살림집 지붕(가로 화면)
                let rf = min(m * 0.2, top * 0.3)
                ctx.fill(hpoly([(Double(r.minX) - 14, top), (Double(r.minX) + 4, top - rf), (Double(r.maxX) - 4, top - rf), (Double(r.maxX) + 14, top)]), with: .color(red))
                ctx.fill(hbox(Double(r.minX) - 14, top - 3, Double(r.width) + 28, 5, 2), with: .color(vc(0xb8452f)))
            }
        }
        // 선착장: 보트 창고 돌벽과, 바다 쪽 버팀기둥
        let r5 = rect(dock)
        ctx.fill(hbox(Double(r5.minX) - 10, Double(r5.minY) - 2, Double(r5.width) * 0.58 + 10, Double(r5.height) + slab + 2, 4), with: .color(stone))
        ctx.fill(hbox(Double(r5.maxX) - 2, Double(r5.minY) - 2, 12, Double(r5.height) + m * 0.6, 3), with: .color(stone))
        // 등실: 빨간 고깔 지붕과 바람개비
        let r0 = rect(lampRoom), cx = Double(r0.midX), gt = max(Double(r0.minY) + m * 0.03, Double(r0.maxY) - m * 0.9), tip = roofTop.y
        ctx.fill(hpoly([(cx - m * 0.62, gt + 2), (cx, tip), (cx + m * 0.62, gt + 2)]), with: .color(red))
        ctx.fill(hpoly([(cx, tip), (cx + m * 0.62, gt + 2), (cx + m * 0.2, gt + 2)]), with: .color(vc(0xa84a36, 0.45)))
        ctx.stroke(hseg(cx, tip, cx, tip - m * 0.12), with: .color(vc(0x4a5568)), style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
        ctx.fill(ellipsePath(cx, tip, m * 0.035, m * 0.035), with: .color(.mustard))
        var vg = ctx
        vg.translateBy(x: cx, y: tip - m * 0.1); vg.scaleBy(x: cos(vane), y: 1)
        vg.fill(hbox(-m * 0.13, -1.5, m * 0.26, 3, 1.5), with: .color(vc(0x4a5568)))
        vg.fill(hpoly([(m * 0.13, -m * 0.045), (m * 0.2, 0), (m * 0.13, m * 0.045)]), with: .color(.mustard))
        vg.fill(hpoly([(-m * 0.13, 0), (-m * 0.19, -m * 0.045), (-m * 0.19, m * 0.045)]), with: .color(.mustard))
    }

    override func paintOver(_ ctx: GraphicsContext) {
        if lampOn {   // 돌아가는 빛줄기: 옆에서 보면 길어졌다 짧아졌다 한다
            let p = at(lampRoom, 0.5, up: 0.46), a = T * 0.9, o = 0.22 + 0.3 * dark
            for s in [-1.0, 1.0] {
                let reach = cos(a) * s, len = (W + H) * 0.55 * abs(reach) + m * 0.5, dir = reach >= 0 ? 1.0 : -1.0
                ctx.fill(hpoly([(p.x + dir * m * 0.12, p.y - m * 0.07), (p.x + dir * len, p.y - len * 0.1 - m * 0.05), (p.x + dir * len, p.y + len * 0.1 + m * 0.05), (p.x + dir * m * 0.12, p.y + m * 0.07)]),
                         with: .linearGradient(Gradient(colors: [vc(0xfff3c4, o), vc(0xfff3c4, 0)]), startPoint: CGPoint(x: p.x, y: p.y), endPoint: CGPoint(x: p.x + dir * len, y: p.y)))
            }
            ctx.fill(ellipsePath(p.x, p.y, m * 0.5, m * 0.5), with: .radialGradient(
                Gradient(colors: [vc(0xffe08a, 0.25 + 0.3 * dark), vc(0xffe08a, 0)]), center: CGPoint(x: p.x, y: p.y), startRadius: 2, endRadius: m * 0.5))
        }
        if fog > 0.01 {   // 안개
            ctx.fill(Path(CGRect(x: -BLEED, y: -BLEED, width: W + BLEED * 2, height: H + BLEED * 2)), with: .color(vc(0xeef3f5, 0.34 * fog)))
            for i in 0..<6 {
                let x = (T * (10 + Double(i) * 5) + Double(i) * W * 0.37).truncatingRemainder(dividingBy: W + 360) - 180
                ctx.fill(ellipsePath(x, H * (0.1 + 0.16 * Double(i)), u * 0.55, u * 0.085), with: .color(vc(0xffffff, 0.4 * fog)))
            }
        }
    }

    // MARK: 방

    override func paintRoom(_ g: GraphicsContext, _ room: Int, _ w: Double, _ h: Double, front: Bool) {
        let d = Pen(g: g, k: m)
        switch room {
        case lampRoom: paintLamp(d, w / m, h / m, front)
        case lookout: paintLookout(d, w / m, h / m, front)
        case bedroom: paintBedroom(g, w, h, front)
        case kitchen: paintKitchen(d, w / m, h / m, front)
        case dining: paintDining(g, w, h, front)
        default: paintDock(g, d, w / m, h / m, front)
        }
    }
    // 아래 그림들은 m을 1로 보는 붓(Pen)으로 그린다: w는 방 너비, Y는 바닥 높이(둘 다 m의 배수)

    private func paintLamp(_ d: Pen, _ w: Double, _ Y: Double, _ front: Bool) {
        guard !front else { return }
        let cx = w * 0.5, gt = max(0.03, Y - 0.9), iron = vc(0x4a5568)
        // 바깥 난간
        for side in 0..<2 {
            let x0 = side == 0 ? 0 : cx + 0.5, x1 = side == 0 ? cx - 0.5 : w
            guard x1 - x0 > 0.06 else { continue }
            d.r(x0, Y - 0.3, x1 - x0, 0.035, 0.015, iron)
            let n = max(1, Int((x1 - x0) / 0.14))
            for i in 0...n { d.r(x0 + (x1 - x0 - 0.03) * Double(i) / Double(n), Y - 0.3, 0.03, 0.3, 0.01, iron) }
        }
        // 유리 등실
        d.r(cx - 0.5, gt, 1.0, Y - gt, 0.02, lampOn ? vc(0xfff3c4, 0.6) : vc(0xdff1f2, 0.65))
        for x in [-0.5, -0.17, 0.17, 0.5] { d.r(cx + x - 0.015, gt, 0.03, Y - gt, 0, iron) }
        d.r(cx - 0.52, gt, 1.04, 0.04, 0.02, iron)
        d.r(-0.06, Y, w + 0.12, slab / m, 0.02, iron); d.r(-0.06, Y, w + 0.12, 0.02, 0, vc(0x6a7588))
        // 큰 등: 누르면 켜진다
        let pulse = lampK < 0.5 ? sin(lampK / 0.5 * .pi) * 0.04 : 0
        d.r(cx - 0.12, Y - 0.2, 0.24, 0.2, 0.03, vc(0x5c6167)); d.r(cx - 0.16, Y - 0.05, 0.32, 0.05, 0.02, vc(0x3f4347))
        if lampOn { d.e(cx, Y - 0.46, 0.34 + sin(T * 3) * 0.02, 0.36, vc(0xffe08a, 0.35)) }
        d.e(cx, Y - 0.46, 0.17 + pulse, 0.25 + pulse, lampOn ? vc(0xffd24a) : vc(0xbfdfe6))
        d.e(cx, Y - 0.46, 0.09, 0.15, lampOn ? vc(0xfffbe6) : vc(0xe6f4f6))
        for y in [-0.12, 0.0, 0.12] { d.l([(cx - 0.15, Y - 0.46 + y), (cx + 0.15, Y - 0.46 + y)], vc(0xffffff, 0.55), 0.012) }
        d.r(cx - 0.1, Y - 0.75, 0.2, 0.05, 0.02, vc(0x5c6167))
        // 안개 나팔
        let hx = w * 0.1, k = hornK < 0.6 ? 1 + sin(hornK / 0.6 * .pi) * 0.25 : 1
        d.r(hx - 0.02, Y - 0.4, 0.04, 0.4, 0.01, iron)
        var hg = d.g
        hg.translateBy(x: hx * m, y: (Y - 0.44) * m); hg.rotate(by: .radians(0.3)); hg.scaleBy(x: k, y: k)
        let hp = Pen(g: hg, k: m)
        hp.r(-0.04, -0.03, 0.16, 0.06, 0.02, vc(0xd9a441)); hp.p([(-0.02, -0.03), (-0.2, -0.13), (-0.2, 0.13), (-0.02, 0.03)], .mustard)
        hp.e(-0.2, 0, 0.03, 0.13, vc(0xa87a22)); hp.e(0.13, 0, 0.04, 0.05, .coral)
    }

    private func paintLookout(_ d: Pen, _ w: Double, _ Y: Double, _ front: Bool) {
        guard !front else { return }
        // 바다 지도: 누르면 종이배가 뱃길을 따라간다
        let cx = w * 0.2, cy = Y * 0.34
        d.r(cx - 0.19, cy - 0.15, 0.38, 0.3, 0.02, .walnut); d.r(cx - 0.17, cy - 0.13, 0.34, 0.26, 0.01, vc(0xf6e6b8))
        d.e(cx - 0.09, cy - 0.05, 0.05, 0.035, .sage); d.e(cx + 0.07, cy + 0.07, 0.04, 0.028, .sage); d.e(cx + 0.02, cy - 0.01, 0.022, 0.018, .sage)
        let way: [(Double, Double)] = [(-0.13, 0.08), (-0.02, 0.04), (0.04, -0.07), (0.12, -0.04)]
        for i in 0..<3 { for j in 0..<4 { let f = Double(j) / 4; d.e(cx + way[i].0 + (way[i + 1].0 - way[i].0) * f, cy + way[i].1 + (way[i + 1].1 - way[i].1) * f, 0.008, 0.008, vc(0x2f3b55, 0.5)) } }
        d.l([(cx + 0.1, cy - 0.06), (cx + 0.14, cy - 0.02)], .coral, 0.016); d.l([(cx + 0.14, cy - 0.06), (cx + 0.1, cy - 0.02)], .coral, 0.016)
        let k = chartK.truncatingRemainder(dividingBy: 4), i0 = Int(k) % 4, i1 = (i0 + 1) % 4, f = k - floor(k)
        let px = cx + way[i0].0 + (way[i1].0 - way[i0].0) * f, py = cy + way[i0].1 + (way[i1].1 - way[i0].1) * f
        d.p([(px - 0.035, py), (px + 0.035, py), (px + 0.02, py + 0.02), (px - 0.02, py + 0.02)], .coral)
        d.p([(px, py - 0.045), (px + 0.028, py - 0.004), (px, py - 0.004)], vc(0xffffff))
        // 망원경: 누르면 빙글 돌고 아이가 달려온다
        let tx = w * 0.4 + 0.34, sw = scopeK < 1.3 ? sin(scopeK * 9) * exp(-scopeK * 2.5) * 0.4 : 0
        d.l([(tx, Y - 0.42), (tx - 0.13, Y)], .walnut, 0.03); d.l([(tx, Y - 0.42), (tx + 0.13, Y)], .walnut, 0.03); d.l([(tx, Y - 0.42), (tx, Y - 0.03)], vc(0x7a5636), 0.025)
        let tp = d.turned(tx, Y - 0.45, -0.38 + sw)
        tp.r(-0.24, -0.04, 0.3, 0.08, 0.02, .mustard); tp.r(0.04, -0.05, 0.2, 0.1, 0.02, vc(0xd9a441))
        tp.r(0.22, -0.06, 0.04, 0.12, 0.01, vc(0xa87a22)); tp.r(-0.27, -0.03, 0.04, 0.06, 0.01, .walnut)
        d.e(tx, Y - 0.45, 0.035, 0.035, .walnut)
    }

    private func paintBedroom(_ g: GraphicsContext, _ w: Double, _ h: Double, _ front: Bool) {
        let m = self.m, bedW = min(w * 0.27, m * 0.42), quilt: [Color] = [vc(0x3f5f8f), .mustard, vc(0xf28a3a)]
        for (i, s) in rooms[bedroom].spots.enumerated() {
            let x = w * s.fx
            if !front {
                let top = m * (i == 1 ? 0.4 : 0.46)
                g.fill(hbox(x - bedW / 2, h - top, bedW, top - m * 0.03, m * 0.06), with: .color(.walnut))
                for sgn in [-1.0, 1.0] { g.fill(hbox(x + sgn * (bedW / 2 - m * 0.035) - m * 0.02, h - m * 0.06, m * 0.04, m * 0.06, 2), with: .color(.walnut)) }
                g.fill(ellipsePath(x, h - m * 0.29, bedW * 0.4, m * 0.07), with: .color(vc(0xfbf6ea)))
            } else {
                g.fill(hbox(x - bedW / 2, h - m * 0.25, bedW, m * 0.22, m * 0.05), with: .color(quilt[i]))
                g.fill(hbox(x - bedW / 2, h - m * 0.25, bedW, m * 0.06, m * 0.03), with: .color(vc(0xfbf6ea)))
                // 이불 무늬: 닻
                g.stroke(hseg(x, h - m * 0.16, x, h - m * 0.07), with: .color(.white.opacity(0.45)), style: StrokeStyle(lineWidth: 2, lineCap: .round))
                g.stroke(hseg(x - m * 0.035, h - m * 0.09, x + m * 0.035, h - m * 0.09), with: .color(.white.opacity(0.45)), style: StrokeStyle(lineWidth: 2, lineCap: .round))
            }
        }
        guard !front else { return }
        // 오르골: 누르면 자장가가 흐르고 별이 돈다
        let bx = w * 0.86, by = h * 0.42
        g.fill(hbox(bx - m * 0.11, by, m * 0.22, m * 0.025, 2), with: .color(.beech))
        g.fill(hbox(bx - m * 0.075, by - m * 0.075, m * 0.15, m * 0.075, m * 0.015), with: .color(.coral))
        g.fill(hbox(bx - m * 0.075, by - m * 0.045, m * 0.15, m * 0.012), with: .color(.mustard))
        var lid = g
        lid.translateBy(x: bx - m * 0.075, y: by - m * 0.075); lid.rotate(by: .radians(-1.0))
        lid.fill(hbox(0, -m * 0.02, m * 0.15, m * 0.022, 2), with: .color(vc(0xb8452f)))
        let on = boxK < 3.6
        Pen(g: g, k: m).star(bx / m + 0.02, by / m - 0.14 - (on ? abs(sin(boxK * 3)) * 0.02 : 0), on ? 0.05 : 0.04, .mustard, on ? boxK * 3 : 0)
    }

    private func paintKitchen(_ d: Pen, _ w: Double, _ Y: Double, _ front: Bool) {
        guard !front else { return }
        let x = w * 0.22, iron = vc(0x5c6167)
        // 화덕과 생선 굽는 팬
        d.r(x - 0.18, Y - 0.3, 0.36, 0.3, 0.04, iron); d.r(x - 0.2, Y - 0.33, 0.4, 0.05, 0.02, vc(0x3f4347))
        d.r(x - 0.12, Y - 0.22, 0.24, 0.16, 0.03, vc(0x2c2f33))
        let hot = fry == 1 ? 0.7 + 0.3 * sin(T * 7) : 0.25
        d.r(x - 0.1, Y - 0.2, 0.2, 0.12, 0.02, vc(0xe89a4a, 0.3 + 0.6 * hot))
        d.r(x - 0.3, Y - 0.365, 0.2, 0.025, 0.012, vc(0x3f4347)); d.e(x, Y - 0.35, 0.14, 0.035, vc(0x2c2f33)); d.e(x, Y - 0.355, 0.12, 0.025, vc(0x50555b))
        if fry > 0 {
            let done = fry == 2 ? 1.0 : clamp(fryT / 5, 0, 1), wig = fry == 1 ? sin(T * 22) * 0.004 : 0
            let hopY = fry == 2 ? abs(sin(fryT * 2.5)) * 0.02 : 0
            Self.fish(d, x + wig, Y - 0.375 - hopY, 0.1, vmix(0x9fbccb, 0xd9a05a, done))
        }
        // 식사 종: 누르면 할아버지가 흔들고 모두 식탁으로 모인다
        let bx = w * 0.5, by = Y * 0.36, sway = bellK < 2 ? sin(bellK * 17) * exp(-bellK * 2.2) * 0.5 : 0
        d.r(bx - 0.07, by - 0.11, 0.14, 0.025, 0.01, .walnut); d.r(bx - 0.012, by - 0.11, 0.024, 0.05, 0, .walnut)
        let bp = d.turned(bx, by - 0.07, sway)
        bp.p([(-0.035, 0.02), (0.035, 0.02), (0.07, 0.13), (-0.07, 0.13)], .mustard); bp.e(0, 0.03, 0.036, 0.03, .mustard)
        bp.r(-0.08, 0.12, 0.16, 0.022, 0.01, vc(0xd9a441))
        let cp = d.turned(bx, by - 0.02, -sway * 1.5)
        cp.l([(0, 0.1), (0, 0.2)], .coral, 0.012); cp.e(0, 0.21, 0.018, 0.018, .coral)
        // 조리대와 주전자
        let tx = w * 0.82, ty = Y - 0.3
        for s in [-1.0, 1.0] { d.r(tx + s * 0.13 - 0.02, ty, 0.04, 0.3, 0, vc(0xb58a58)) }
        d.r(tx - 0.17, ty - 0.03, 0.34, 0.05, 0.02, .beech)
        let shake = kettleK < 1.6 ? sin(kettleK * 40) * 0.006 : 0
        d.e(tx + shake, ty - 0.1, 0.09, 0.08, .sky); d.r(tx - 0.06 + shake, ty - 0.05, 0.12, 0.025, 0.01, vc(0x3a82b8))
        d.p([(tx + 0.07 + shake, ty - 0.11), (tx + 0.15 + shake, ty - 0.17), (tx + 0.15 + shake, ty - 0.14), (tx + 0.08 + shake, ty - 0.07)], .sky)
        d.e(tx + shake, ty - 0.185, 0.02, 0.02, .walnut)
        Pen(g: d.g, k: m).arc(tx + shake, ty - 0.16, 0.06, .walnut, 0.018)
        d.r(tx - 0.16, ty - 0.085, 0.05, 0.055, 0.01, .cream); d.r(tx - 0.16, ty - 0.085, 0.05, 0.015, 0, .coral)
    }

    private func paintDining(_ g: GraphicsContext, _ w: Double, _ h: Double, _ front: Bool) {
        let m = self.m, ty = h - m * 0.3
        if !front {
            for fx in seats {   // 의자
                g.fill(hbox(w * fx - m * 0.09, h - m * 0.5, m * 0.18, m * 0.34, m * 0.05), with: .color(vc(0x5f8fa8)))
                for sgn in [-1.0, 1.0] { g.fill(hbox(w * fx + sgn * m * 0.07 - 2.5, h - m * 0.2, 5, m * 0.2), with: .color(vc(0x5f8fa8))) }
            }
            // 라디오: 누르면 뱃노래
            let rx = w * 0.16, ry = h * 0.4, bump = radioK < 2 ? abs(sin(radioK * 9)) * m * 0.012 : 0
            g.fill(hbox(rx - m * 0.12, ry, m * 0.24, m * 0.025, 2), with: .color(.beech))
            g.fill(hbox(rx - m * 0.1, ry - m * 0.12 - bump, m * 0.2, m * 0.12, m * 0.025), with: .color(.sage))
            g.fill(ellipsePath(rx - m * 0.04, ry - m * 0.06 - bump, m * 0.04, m * 0.04), with: .color(vc(0x2f6f62)))
            g.fill(ellipsePath(rx + m * 0.055, ry - m * 0.08 - bump, m * 0.016, m * 0.016), with: .color(.mustard))
            g.fill(ellipsePath(rx + m * 0.055, ry - m * 0.035 - bump, m * 0.016, m * 0.016), with: .color(.cream))
            g.stroke(hseg(rx + m * 0.08, ry - m * 0.12 - bump, rx + m * 0.13, ry - m * 0.24 - bump), with: .color(vc(0x5c6167)), style: StrokeStyle(lineWidth: 2, lineCap: .round))
            return
        }
        g.fill(hbox(w * 0.12 + 4, ty, 7, m * 0.3), with: .color(vc(0xb58a58)))
        g.fill(hbox(w * 0.88 - 11, ty, 7, m * 0.3), with: .color(vc(0xb58a58)))
        g.fill(hbox(w * 0.1, ty - 4, w * 0.8, 9, 4), with: .color(.beech))
        // 줄무늬 식탁보
        g.fill(hbox(w * 0.14, ty - 4, w * 0.72, m * 0.08, 3), with: .color(vc(0xfbf6ea)))
        let n = max(6, Int(w * 0.72 / 16))
        for i in 0..<n where i % 2 == 0 { g.fill(hbox(w * 0.14 + w * 0.72 * Double(i) / Double(n), ty - 4, w * 0.72 / Double(n), m * 0.08), with: .color(vc(0x4fa3dc, 0.5))) }
        for (i, fx) in seats.enumerated() {
            let x = w * fx, hopY = clink[i] < 0.3 ? -sin(clink[i] / 0.3 * .pi) * m * 0.05 : 0, py = ty - 6 + hopY
            g.fill(ellipsePath(x, py, m * 0.075, m * 0.02), with: .color(.white))
            g.stroke(ellipsePath(x, py, m * 0.075, m * 0.02), with: .color(vc(0xcfc6b4)), lineWidth: 1)
            switch bowls[i] {
            case 1:   // 수프
                g.fill(hbox(x - m * 0.05, py - m * 0.045, m * 0.1, m * 0.045, m * 0.02), with: .color(.coral))
                g.fill(ellipsePath(x, py - m * 0.045, m * 0.05, m * 0.012), with: .color(vc(0xf5c26a)))
            case 2: Self.fish(Pen(g: g, k: m), x / m, py / m - 0.028, 0.07, vc(0xd9a05a))
            case 3: g.fill(ellipsePath(x, py - m * 0.03, m * 0.055, m * 0.035), with: .color(vc(0xd9a05a)))
            default: break
            }
            g.fill(hbox(x + m * 0.1, py - m * 0.05, m * 0.035, m * 0.05, 2), with: .color(.sky))   // 잔
        }
    }

    private func paintDock(_ g: GraphicsContext, _ d: Pen, _ w: Double, _ Y: Double, _ front: Bool) {
        let wy = Y + sea, edge = w * 0.58
        if front {
            // 물: 헤엄치는 물개와 배 밑을 살짝 가린다
            d.r(edge, wy, w - edge + 6, 0.6, 0, vmix(0x7fc6de, 0x24365f, dark * 0.85, 0.55))
            for i in 0..<4 { let x = edge + (w - edge) * (Double(i) + 0.5) / 4 + sin(T * 1.3 + Double(i)) * 0.03; d.r(x - 0.06, wy - 0.006, 0.12, 0.014, 0.007, vc(0xffffff, 0.6)) }
            if whale < 4 {   // 망원경으로 찾은 고래
                let up = sin(clamp(whale / 4, 0, 1) * .pi), p = whalePoint, r = rect(dock)
                let x = (p.x - Double(r.minX)) / m, y = (p.y - Double(r.minY)) / m + (1 - up) * 0.12
                d.dome(x, y, 0.2, 0.1 * up, vc(0x4f7fa8)); d.p([(x - 0.2, y), (x - 0.3, y - 0.09 * up), (x - 0.26, y)], vc(0x4f7fa8))
                d.e(x + 0.11, y - 0.035 * up, 0.012, 0.012, vc(0xffffff, up))
            }
            return
        }
        // 보트 창고: 널빤지 벽과 나무 바닥
        d.r(0, 0, edge, Y, 0, vc(0xcdb590))
        var px = 0.12
        while px < edge { d.r(px, 0, 0.008, Y, 0, vc(0xb39b74)); px += 0.12 }
        d.r(0, Y * 0.7, edge, 0.02, 0, vc(0xffffff, 0.3))
        for x in [0.16 * w, 0.5 * w] { d.r(x - 0.025, Y, 0.05, 0.5, 0, vc(0x8a6a44)) }   // 물에 박힌 기둥
        d.r(0, Y, edge + 0.04, slab / m, 0.01, .beech); d.r(0, Y, edge + 0.04, 0.02, 0, vc(0xf0dfbf))
        // 그물에 매단 유리 부표 셋
        d.l([(w * 0.04, Y * 0.2), (w * 0.4, Y * 0.2)], .walnut, 0.02)
        for i in 0..<3 {
            let x = w * (0.1 + 0.12 * Double(i)), sw = floats[i] < 1.2 ? sin(floats[i] * 12) * exp(-floats[i] * 3) * 0.5 : 0
            let fp = d.turned(x, Y * 0.2, sw), c: [Color] = [.sage, .sky, .mustard]
            fp.l([(0, 0), (0, 0.1)], vc(0x8a6238), 0.014); fp.e(0, 0.16, 0.06, 0.06, c[i]); fp.e(-0.02, 0.14, 0.02, 0.014, vc(0xffffff, 0.5), -0.5)
            fp.l([(-0.06, 0.16), (0.06, 0.16)], vc(0x8a6238, 0.6), 0.01); fp.l([(0, 0.1), (0, 0.22)], vc(0x8a6238, 0.6), 0.01)
        }
        // 갈매기가 내려앉는 상자 더미, 물고기 양동이
        d.r(w * 0.1 - 0.1, Y - 0.14, 0.2, 0.14, 0.01, vc(0xc99a62)); d.r(w * 0.1 - 0.08, Y - 0.26, 0.16, 0.12, 0.01, vc(0xddb987))
        d.l([(w * 0.1 - 0.1, Y - 0.07), (w * 0.1 + 0.1, Y - 0.07)], vc(0x8a6238, 0.5), 0.01)
        let bk = w * 0.3
        d.p([(bk - 0.06, Y - 0.12), (bk + 0.06, Y - 0.12), (bk + 0.045, Y), (bk - 0.045, Y)], vc(0x7d8a96)); d.e(bk, Y - 0.12, 0.06, 0.015, vc(0x5c6167))
        for i in 0..<bucket { d.p([(bk - 0.04 + Double(i) * 0.035, Y - 0.12), (bk - 0.05 + Double(i) * 0.035, Y - 0.19), (bk - 0.01 + Double(i) * 0.035, Y - 0.17)], vc(0x9fbccb)) }
        // 낚싯대(어부가 잡고 있지 않을 때는 기둥에 기대어 있다)
        d.r(edge - 0.02, Y - 0.2, 0.04, 0.2, 0.01, vc(0x8a6a44)); d.e(edge, Y - 0.2, 0.03, 0.02, .cream)
        if !(here(fisher, dock) && dolls[fisher].goal.spot == 0) {
            d.l([(edge - 0.03, Y - 0.02), (edge + 0.1, Y - 0.62)], .walnut, 0.018)
            d.l([(edge + 0.1, Y - 0.62), (edge + 0.1, Y - 0.34)], vc(0x2f3b55, 0.5), 0.006); d.e(edge + 0.1, Y - 0.33, 0.016, 0.016, .coral)
        }
        // 돛단배: 등불을 켜면 들어온다
        if boatK > 0.001 {
            let bp = boatPoint, r = rect(dock), rock = sin(T * 1.6) * 0.05 + (boatBob < 1 ? sin(boatBob * 14) * exp(-boatBob * 3) * 0.2 : 0)
            let b = d.turned((bp.x - Double(r.minX)) / m, wy + 0.02, rock)
            b.r(-0.012, -0.5, 0.024, 0.46, 0.008, .walnut)
            b.p([(0.02, -0.48), (0.2, -0.12), (0.02, -0.12)], vc(0xfbf6ea)); b.p([(-0.02, -0.42), (-0.15, -0.12), (-0.02, -0.12)], .mustard)
            b.p([(-0.24, -0.1), (0.24, -0.1), (0.17, 0.03), (-0.17, 0.03)], .coral); b.r(-0.24, -0.1, 0.48, 0.025, 0.01, vc(0xb8452f))
            b.p([(0.012, -0.5), (0.07, -0.47), (0.012, -0.44)], .sky)
            if dark > 0.3 { b.e(-0.19, -0.14, 0.03, 0.03, vc(0xffe08a)); b.e(-0.19, -0.14, 0.08, 0.08, vc(0xffe08a, 0.3)) }
        }
        // 종 달린 부표
        let sway = sin(T * 1.5) * 0.12 + (buoyK < 2 ? sin(buoyK * 16) * exp(-buoyK * 2) * 0.5 : 0)
        let bu = d.turned(w * 0.96, wy + 0.01, sway)
        bu.p([(-0.07, 0), (-0.045, -0.12), (0.045, -0.12), (0.07, 0)], .coral); bu.r(-0.058, -0.075, 0.116, 0.03, 0, vc(0xfbf6ea))
        bu.r(-0.008, -0.2, 0.016, 0.09, 0, vc(0x5a6a7a)); bu.p([(-0.02, -0.2), (0.02, -0.2), (0.035, -0.15), (-0.035, -0.15)], .mustard)
    }

    // MARK: 손에 든 것, 하는 일, 날아가는 것

    private static func fish(_ d: Pen, _ x: Double, _ y: Double, _ s: Double, _ c: Color) {
        d.e(x, y, s, s * 0.42, c); d.p([(x - s * 0.8, y), (x - s * 1.35, y - s * 0.4), (x - s * 1.35, y + s * 0.4)], c)
        d.e(x + s * 0.55, y - s * 0.08, s * 0.08, s * 0.08, .ink)
    }

    override func busy(_ g: GraphicsContext, _ n: Int, _ h: Double, _ t: Double, _ hands: inout [(Double, Double)]) {
        let twid = h * 0.14, ty = -h * 0.56
        switch n {
        case 0:   // 등불 닦기
            let hx = twid + h * 0.22 + cos(t * 5) * h * 0.05, hy = ty - h * 0.02 + sin(t * 5) * h * 0.05
            g.fill(hbox(hx - h * 0.05, hy - h * 0.04, h * 0.12, h * 0.09, h * 0.02), with: .color(vc(0xfbf6ea)))
            hands[1] = (hx, hy)
        case 1:   // 망원경 들여다보기
            hands = [(h * 0.14, -h * 0.6), (h * 0.3, -h * 0.7)]
        case 2:   // 팬 뒤집개
            let hx = -twid - h * 0.2 + cos(t * 5) * h * 0.05, hy = ty + h * 0.14 + sin(t * 5) * h * 0.02
            hands[0] = (hx, hy)
            g.stroke(hseg(hx, hy, hx - h * 0.2, hy + h * 0.16), with: .color(vc(0xb58a58)), style: StrokeStyle(lineWidth: h * 0.035, lineCap: .round))
        case 3:   // 낚시: 찌가 까딱거리다 입질이 오면 쑥 들어간다
            let hx = twid + h * 0.1, hy = ty + h * 0.14, tipX = h * 0.75, tipY = -h * 0.95
            let dip = bite > 0 && bite < 0.5 ? m * 0.04 : sin(t * 2.2) * m * 0.01
            g.stroke(hseg(hx - h * 0.06, hy + h * 0.06, tipX, tipY), with: .color(.walnut), style: StrokeStyle(lineWidth: h * 0.035, lineCap: .round))
            g.stroke(hseg(tipX, tipY, tipX, m * sea + dip), with: .color(vc(0x2f3b55, 0.55)), lineWidth: 1)
            g.fill(ellipsePath(tipX, m * sea + dip - m * 0.012, m * 0.022, m * 0.022), with: .color(.coral))
            hands[1] = (hx, hy)
        default:  // 공놀이
            let by = -h * 0.12 - abs(sin(t * 4)) * h * 0.5
            g.fill(ellipsePath(h * 0.42, by, h * 0.11, h * 0.11), with: .color(.sky))
            g.fill(hbox(h * 0.31, by - h * 0.02, h * 0.22, h * 0.04), with: .color(vc(0xfbf6ea)))
            hands[1] = (twid + h * 0.12, ty + h * 0.12)
        }
    }

    override func carry(_ g: GraphicsContext, _ prop: Int, _ h: Double) {
        if prop == 1 {   // 김 나는 수프 냄비
            g.fill(hbox(-h * 0.15, -h * 0.11, h * 0.3, h * 0.14, h * 0.03), with: .color(.coral))
            g.fill(hbox(-h * 0.2, -h * 0.09, h * 0.4, h * 0.03, h * 0.015), with: .color(vc(0xb8452f)))
            g.fill(ellipsePath(0, -h * 0.11, h * 0.15, h * 0.03), with: .color(vc(0xf5c26a)))
            for i in 0..<2 { let f = (T * 0.8 + Double(i) * 0.5).truncatingRemainder(dividingBy: 1); g.fill(ellipsePath(Double(i) * h * 0.1 - h * 0.05, -h * 0.14 - f * h * 0.2, h * 0.03 + f * h * 0.03, h * 0.03 + f * h * 0.03), with: .color(.white.opacity(0.6 * (1 - f)))) }
        } else {         // 생선 바구니
            let d = Pen(g: g, k: h)
            d.p([(-0.17, -0.1), (0.17, -0.1), (0.13, 0.04), (-0.13, 0.04)], vc(0xc99a62)); d.r(-0.18, -0.11, 0.36, 0.03, 0.01, vc(0x8a6238))
            Self.fish(d, -0.03, -0.14, 0.09, vc(0x9fbccb)); Self.fish(d, 0.05, -0.18, 0.08, vc(0xb9d2de))
        }
    }

    override func paintToss(_ g: GraphicsContext, _ kind: Int) {
        let d = Pen(g: g, k: m)
        switch kind {
        case 0: Self.fish(d, 0, 0, 0.07, vc(0xd9a05a))        // 구운 생선
        case 1:                                               // 생선 바구니
            d.p([(-0.08, -0.04), (0.08, -0.04), (0.06, 0.04), (-0.06, 0.04)], vc(0xc99a62)); Self.fish(d, 0, -0.06, 0.05, vc(0x9fbccb))
        case 2:                                               // 코코아 잔
            d.r(-0.035, -0.035, 0.07, 0.07, 0.015, .cream); d.r(-0.035, -0.035, 0.07, 0.02, 0, vc(0x8a5c36))
            Pen(g: d.turned(0.035, 0, .pi / 2).g, k: m).arc(0, 0, 0.022, .cream, 0.012)
        case 3:                                               // 소라
            d.p([(-0.05, 0.03), (0.02, -0.05), (0.05, 0.03)], vc(0xf2a6b8)); d.e(0.012, 0.012, 0.035, 0.03, vc(0xf9c9d4)); d.e(0.02, 0.018, 0.012, 0.012, vc(0xfbf6ea))
        default: Self.fish(d, 0, 0, 0.065, vc(0x9fbccb))      // 갓 잡은 물고기
        }
    }

    // MARK: 갈매기와 물개(발밑이 원점, 오른쪽을 본다)

    private static func paintGull(_ g: GraphicsContext, _ v: HView) {
        let c = v.c, white = vc(0xfbf9f2), gray = vc(0x9aa7b4), tipc = vc(0x3f4656), d = Pen(g: g, k: c)
        if v.asleep {   // 웅크리고 머리를 파묻었다
            d.e(0, -0.42, 0.8, 0.44, white); d.e(-0.12, -0.5, 0.56, 0.3, gray, 0.1); d.e(0.42, -0.72, 0.3, 0.28, white)
            var e = Path(); e.addArc(center: CGPoint(x: c * 0.5, y: -c * 0.74), radius: c * 0.08, startAngle: .radians(0.2), endAngle: .radians(.pi - 0.2), clockwise: false)
            g.stroke(e, with: .color(.ink), style: StrokeStyle(lineWidth: 1.2, lineCap: .round))
            return
        }
        let fly = v.moving || v.held
        if !fly { for x in [-0.14, 0.14] { d.l([(x, -0.45), (x, 0), (x + 0.14, 0)], vc(0xf28a3a), 0.08) } }
        d.p([(-0.55, -0.82), (-1.15, -1.0), (-1.05, -0.62)], tipc)
        d.e(0, -0.8, 0.76, 0.42, white)
        if fly {   // 날갯짓
            let f = sin(v.t * 16)
            d.p([(-0.4, -0.86), (0.3, -0.86), (-0.25, -0.86 - 1.15 * f)], gray); d.p([(-0.32, -0.86 - 0.8 * f), (-0.25, -0.86 - 1.15 * f), (-0.12, -0.86 - 0.86 * f)], tipc)
        } else { d.e(-0.14, -0.82, 0.52, 0.26, gray, 0.15); d.p([(-0.5, -0.8), (-0.86, -0.72), (-0.5, -0.62)], tipc) }
        var hg = g
        hg.translateBy(x: c * 0.62, y: -c * 1.2)
        if v.act == .tilt { hg.rotate(by: .radians(sin(v.actT * 3.4) * 0.42 * min(1, (2.6 - v.actT) / 0.4))) }
        let hd = Pen(g: hg, k: c), open = v.act == .munch ? abs(sin(v.actT * 9)) * 0.16 : (v.act == .startle ? 0.14 : 0)
        hd.e(0, 0, 0.34, 0.32, white)
        hd.p([(0.24, -0.1 - open * 0.4), (0.74, 0.0 - open), (0.26, 0.06)], .mustard); hd.p([(0.24, 0.04), (0.7, 0.04 + open), (0.26, 0.15)], vc(0xe0a52a))
        let eye = v.act == .startle ? 1.5 : 1.0
        hd.e(0.08, -0.06, 0.055 * eye, 0.07 * eye, .ink)
    }

    private static func paintSeal(_ g: GraphicsContext, _ v: HView) {
        let c = v.c, fur = vc(0x8a98a8), belly = vc(0xc3ccd6), shade = vc(0x6f7d8e), d = Pen(g: g, k: c)
        func head(_ p: Pen, shut: Bool) {
            p.e(0, 0, 0.5, 0.46, fur); p.e(0.2, 0.12, 0.3, 0.22, belly); p.e(0.42, 0.03, 0.09, 0.07, .ink)
            for (i, y) in [0.1, 0.2].enumerated() { p.l([(0.3, y), (0.66, y - 0.04 + Double(i) * 0.12)], vc(0x2f3b55, 0.45), 0.02) }
            if shut {
                var e = Path(); e.addArc(center: CGPoint(x: c * 0.08, y: -c * 0.12), radius: c * 0.08, startAngle: .radians(0.2), endAngle: .radians(.pi - 0.2), clockwise: false)
                p.g.stroke(e, with: .color(.ink), style: StrokeStyle(lineWidth: 1.4, lineCap: .round))
            } else { let k = v.act == .startle ? 1.5 : 1.0; p.e(0.08, -0.12, 0.07 * k, 0.085 * k, .ink); p.e(0.06, -0.15, 0.022, 0.022, .white) }
        }
        let clap = v.act == .tilt ? abs(sin(v.actT * 10)) : -1.0, wet = (v.pose == .soak || v.pose == .nap) && !v.moving && !v.held
        if wet, v.asleep {   // 물 위에 누워 둥둥 떠서 잔다
            let bob = sin(v.t * 1.6) * 0.04
            d.e(0, -0.1 + bob, 1.0, 0.3, fur); d.e(0.05, -0.2 + bob, 0.66, 0.16, belly); d.p([(-0.9, -0.1 + bob), (-1.35, -0.34 + bob), (-1.3, 0.02 + bob)], shade)
            d.e(0.1, -0.3 + bob, 0.2, 0.08, shade, 0.3)
            head(d.turned(0.85, -0.26 + bob, -0.3), shut: true)
            g.stroke(ellipsePath(0, 0, c * 1.15, c * 0.14), with: .color(.white.opacity(0.55)), lineWidth: 1.5)
            return
        }
        if wet {             // 물 밖으로 목까지 내밀었다
            let bob = sin(v.t * 2) * 0.06
            d.r(-0.36, -0.55 + bob, 0.72, 1.3, 0.36, fur); d.e(0.04, -0.2 + bob, 0.24, 0.3, belly)
            if clap >= 0 { for s in [-1.0, 1.0] { d.e(s * (0.34 - clap * 0.22), -0.42 + bob, 0.16, 0.28, shade, s * (0.9 - clap * 0.5)) } }   // 손뼉
            head(d.turned(0.05, -0.85 + bob, v.act == .munch ? sin(v.actT * 9) * 0.12 : 0), shut: false)
            g.stroke(ellipsePath(0, 0, c * 0.8, c * 0.12), with: .color(.white.opacity(0.6)), lineWidth: 1.5)
            return
        }
        // 뭍에서는 배를 깔고 엎드려 꿈틀꿈틀 간다
        let gal = v.moving ? abs(sin(v.t * 9)) : 0
        d.p([(-0.95, -0.26), (-1.5, -0.56 - gal * 0.1), (-1.44, -0.02)], shade)
        d.e(-0.15, -0.42 - gal * 0.06, 0.95, 0.42 * (1 + gal * 0.14), fur); d.e(-0.05, -0.28, 0.7, 0.2, belly)
        if clap >= 0 { for s in [-1.0, 1.0] { d.e(0.5 + s * (0.2 - clap * 0.16), -0.78, 0.13, 0.26, shade, s * (0.8 - clap * 0.5)) } }
        else { d.p([(0.2, -0.3), (0.6, 0), (0.12, -0.02)], shade) }
        if v.asleep { head(d.turned(0.82, -0.42, 0.25), shut: true); return }
        d.e(0.56, -0.74, 0.36, 0.5, fur, 0.4)
        head(d.turned(0.74, -1.14 - gal * 0.06, v.act == .tilt || v.act == .munch ? sin(v.actT * 8) * 0.14 : 0), shut: false)
    }

    // MARK: 마을에 놓이는 그림(문 앞에서 손 흔드는 식구들. 100×100 칸, 땅은 y≈86)

    static func icon(_ g: GraphicsContext, _ t: Double) {
        let d = Pen(g: g, k: 1), skin = vc(0xf0d9b5), white = vc(0xfbf6ea)
        // 등대지기 할아버지
        let b = abs(sin(t * 2.2)) * 2
        d.e(15, 89, 11, 2.4, vc(0x2f3b55, 0.12))
        d.p([(5, 88), (9, 66 - b), (21, 66 - b), (25, 88)], vc(0x34507c)); d.e(15, 60 - b, 7.6, 7.6, skin); d.e(15, 65 - b, 6, 4.2, white)
        d.e(15, 52 - b, 7.4, 3.4, white); d.r(8, 52 - b, 14, 3.6, 1.4, vc(0x2f3b55))
        for s in [-1.0, 1.0] { d.e(15 + s * 2.8, 59.5 - b, 0.9, 1.2, .ink) }
        d.e(27, 70 - b + sin(t * 9) * 1.6, 2.2, 2.2, skin)
        // 폴짝거리는 손주
        let h = abs(sin(t * 2.6 + 1)) * 6
        d.e(84, 89, 9, 2, vc(0x2f3b55, 0.12))
        d.p([(76, 88 - h), (79, 73 - h), (89, 73 - h), (92, 88 - h)], .mustard); d.e(84, 68 - h, 6.2, 6.2, skin)
        d.dome(84, 66 - h, 6.8, 6.4, .mustard); d.r(75, 65 - h, 18, 2.4, 1.2, vc(0xe0b02a))
        for s in [-1.0, 1.0] { d.e(84 + s * 2.3, 68.6 - h, 0.8, 1.05, .ink) }
        d.e(73, 74 - h + sin(t * 11) * 1.6, 1.9, 1.9, skin)
        // 문 위를 맴도는 갈매기
        let gx = 50 + sin(t * 0.9) * 16, gy = 26 + cos(t * 1.8) * 4, f = sin(t * 9) * 5
        d.e(gx, gy, 5, 2.6, white); d.p([(gx - 3, gy - 1), (gx + 2, gy - 1), (gx - 2, gy - 1 - 6 - f)], vc(0x9aa7b4)); d.p([(gx + 4, gy - 1), (gx + 8, gy), (gx + 4, gy + 1)], .mustard)
    }
}
