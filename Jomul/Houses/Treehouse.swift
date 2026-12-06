import SwiftUI

// 둥지 집 — "아기 방" 마을의 건물 놀이. 나무 속을 파서 만든 새 식구의 집.
// 엄마 새·아빠 새·첫째(분홍)·둘째(민트)·알에서 막 나오는 막내(노랑)·이웃 다람쥐가 아침·낮·저녁·밤을 산다.
// 방: 0 둥지 침실, 1 아기 방(요람·모빌), 2 부엌, 3 목욕 방(빗물 통), 4 다람쥐네 도토리 창고, 5 바깥 나뭇가지(올려놓으면 날갯짓 연습)
// 확인용: JOMUL_PLAY=treehouse, JOMUL_HOUSE=0…3(때),
//   JOMUL_HOUSE_STORY=meal|hatch|fly|lullaby|alarm|bath|towel|shower|soap|acorn|gift|berry|worm|xylo|peek|pile|shake|hug|lift|duet|chorus|share|warm|perch

extension Play {
    static let treehouse = Play(id: "treehouse", name: "둥지 집", hint: "나무 위 새 식구의 하루를 들여다봐요.",
                                make: { TreehouseModel() }, icon: TreehouseModel.icon)
}

final class TreehouseModel: HouseModel {
    // 등장인물과 방 번호
    private let mom = 0, dad = 1, pip = 2, bo = 3, baby = 4, squirrel = 5
    private let nest = 0, nursery = 1, kitchen = 2, bath = 3, store = 4, branch = 5
    private let seats = [0.17, 0.31, 0.45], cradles = [0.2, 0.5, 0.8], hangs = [0.56, 0.8]
    private struct Coat { let body: UInt32, belly: UInt32, wing: UInt32 }
    private let coats = [Coat(body: 0xe07a63, belly: 0xfbe6d2, wing: 0xc45f4c), Coat(body: 0x4f8fd0, belly: 0xeaf3fb, wing: 0x3b70ad),
                         Coat(body: 0xf5a3b5, belly: 0xfde4ea, wing: 0xe0809a), Coat(body: 0x7fcdb8, belly: 0xe4f6ef, wing: 0x58b09a),
                         Coat(body: 0xf7d35c, belly: 0xfff3bf, wing: 0xe8b93a)]

    // 막내의 알(처음엔 알 속에 있다), 새들의 몸짓(숫자는 지난 시간. 9는 가만히 있는 상태)
    private var inEgg = true, hatchedOnce = false, crack = 0, eggK = 9.0
    private var flaps = [Double](repeating: 9, count: 6), peep = [Double](repeating: 9, count: 6), perch = [Double](repeating: 0, count: 6)
    private var fluff = [Double](repeating: 0, count: 6), hungry = [Bool](repeating: false, count: 6), peepAcc = 0.0
    // 물건들
    private var alarmK = 9.0, mobileA = 0.0, mobileV = 0.25, lullK = 99.0, xyloK = 9.0, cradleK = [9.0, 9.0, 9.0]
    private var potK = 9.0, berryK = 9.0, berryTurn = 0, wormK = 9.0, bowls = [1, 1, 1], clink = [9.0, 9.0, 9.0], steamAcc = 0.0   // 그릇: 0 빈 그릇, 1 벌레 수프, 2 열매, 3 도토리 과자
    private var tubK = 9.0, showerK = 9.0, soapK = 9.0, towelK = 9.0, foam = 0.0, dropAcc = 0.0
    private var pile = 5, pileK = 9.0, basketK = 9.0, basketAway = 0.0, sqHold = 0, hamK = 9.0, jarK = [9.0, 9.0, 9.0]   // sqHold: 1 도토리, 2 선물 바구니
    private var bellK = 9.0, hang = [9.0, 9.0], shakeK = 9.0
    private var nutState = 0, nutFx = 0.5, nutUp = 0.0, nutVx = 0.0, nutVy = 0.0, nutWait = 0.0, nutSpin = 0.0   // 0 없음, 1 떨어지는 중, 2 가지 위에 놓임
    private struct Leaf { var x: Double, y: Double, vx: Double, a: Double, t = 0.0, tint: Int }
    private var leaves: [Leaf] = []

    // MARK: 등장인물·방·하루

    override func build() {
        let birds = [mom, dad, pip, bo, baby], chicks = [pip, bo, baby], parents = [mom, dad]
        func bird(_ who: Int, _ size: Double, _ speed: Double, flies: Bool) -> HActor {
            .animal(size: size, speed: speed, flies: flies,
                    say: { [unowned self] in if who == baby, inEgg { knockEgg() } else { chirp(who) } },
                    paint: { [unowned self] g, v in paintBird(g, v, who) })
        }
        cast = [
            bird(mom, 0.18, 1.5, flies: true),      // 엄마 새: 다홍 깃털, 머리에 흰 꽃
            bird(dad, 0.19, 1.5, flies: true),      // 아빠 새: 파란 깃털, 남색 모자와 나비넥타이
            bird(pip, 0.13, 1.25, flies: false),    // 첫째: 분홍 깃털에 빨간 리본
            bird(bo, 0.13, 1.25, flies: false),     // 둘째: 민트 깃털에 삐죽 솟은 머리털
            bird(baby, 0.105, 1.1, flies: false),   // 막내: 노란 솜털, 알껍데기 모자(처음엔 알 속)
            .animal(size: 0.15, speed: 1.6, roams: true,
                    say: { S.wood(988, 0.35); DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) { S.wood(1175, 0.35) } },
                    paint: { [unowned self] g, v in paintSquirrel(g, v) }),   // 이웃 다람쥐
        ]
        rooms = [
            // 0 둥지 침실: 잔가지 둥지 안에 알 자리와 엄마·아빠 잠자리
            HRoom(wall: 0xf1dcb6, window: 0.16, lamp: 0.82, lampTint: .mustard,
                  spots: [HSpot(0.24, .eat, lift: 0.1, only: [baby]), HSpot(0.52, .sleep, lift: 0.1, only: birds), HSpot(0.82, .sleep, lift: 0.1, only: birds)]),
            // 1 아기 방: 요람 셋
            HRoom(wall: 0xf7d9df, window: 0.84, lamp: 0.2, lampTint: .plum, spots: cradles.map { HSpot($0, .sleep, lift: 0.13, only: chicks) }),
            // 2 부엌: 통나무 식탁 자리 셋, 냄비 앞, 벽에 박힌 횃대
            HRoom(wall: 0xf6e7c0, lamp: 0.36, spots: seats.map { HSpot($0, .eat, lift: 0.2, only: birds) } + [HSpot(0.66, .busy(0), only: parents), HSpot(0.74, .sit, lift: 0.64, only: parents)]),
            // 3 목욕 방: 빗물 통 속 두 자리와 씻겨 주는 자리
            HRoom(wall: 0xcfe6ea, window: 0.62, lamp: 0.86, lampTint: .sky,
                  spots: [HSpot(0.23, .soak, lift: 0.1, only: birds), HSpot(0.37, .soak, lift: 0.1, only: birds), HSpot(0.6, .busy(2), only: parents)]),
            // 4 다람쥐네 도토리 창고: 잎사귀 그물침대
            HRoom(wall: 0xe4cfa8, window: 0.6, lamp: 0.42, lampTint: .sage, spots: [HSpot(0.8, .nap, lift: 0.2, only: [squirrel])]),
            // 5 바깥 나뭇가지: 벽 없이 하늘이 보인다. 올려놓은 새는 날갯짓을 연습한다
            HRoom(wall: nil, shade: nil, walk: 0.08...0.92),
        ]
        // 세로: 위에 둥지와 나뭇가지, 아래로 줄기 속 방들. 가로: 윗줄 오른쪽 끝이 나뭇가지
        layTall = HLayout(grid: [[0, 5], [1, 2], [3, 4]], shaft: 1, top: 0.25, bottom: 0.91)
        layWide = HLayout(grid: [[0, 1, 5], [3, 2, 4]], shaft: 1, side: 0.1, top: 0.31, bottom: 0.9)
        plan = [
            // 아침: 엄마는 수프를 젓고, 아빠는 둥지에서 알을 지키고, 아기들은 식탁에서 기다린다
            [.spot(kitchen, 3), .at(nest, 0.54, .eat, lift: 0.1), .spot(kitchen, 0), .spot(kitchen, 1), .spot(kitchen, 2), .at(store, 0.45)],
            // 낮: 엄마는 둘째를 씻기고, 아빠와 첫째는 가지에서 날갯짓, 막내는 아기 방, 다람쥐는 가지에서 도토리 줍기
            [.spot(bath, 2), .at(branch, 0.26), .at(branch, 0.5), .spot(bath, 0), .at(nursery, 0.42), .at(branch, 0.8)],
            // 저녁: 엄마가 아기 방에서 책을 읽어 주고, 아빠가 저녁을 짓고, 첫째가 거든다
            [.at(nursery, 0.5, .busy(1)), .spot(kitchen, 3), .spot(kitchen, 1), .at(nursery, 0.26), .at(nursery, 0.74), .at(store, 0.45)],
            // 밤: 엄마·아빠는 둥지에서, 아기들은 요람에서, 다람쥐는 그물침대에서 잔다
            [.spot(nest, 1), .spot(nest, 2), .spot(nursery, 0), .spot(nursery, 1), .spot(nursery, 2), .spot(store, 0)],
        ]
        pairs = []
        for c in chicks {   // 엄마와 아기: 꼭 안아 준다(알이면 품는다). 아빠와 아기: 높이 높이
            pairs.append(HPair(mom, c) { [unowned self] a, b in if c == baby, inEgg { warm(a) } else { hug(a, b) } })
            pairs.append(HPair(dad, c) { [unowned self] a, b in if c == baby, inEgg { warm(a) } else { lift(a, b) } })
        }
        pairs.append(HPair(mom, dad, snug: 0.36) { [unowned self] a, b in dance(a, b, [5, 7, 9, 8, 7, 5, 7]); flaps[a] = 0; flaps[b] = 0 })   // 엄마와 아빠: 노래에 맞춰 춤
        for (x, y) in [(pip, bo), (pip, baby), (bo, baby)] { pairs.append(HPair(x, y) { [unowned self] a, b in chorus(a, b) }) }              // 아기끼리: 짹짹 합창
        pairs.append(HPair(squirrel, nil) { [unowned self] a, b in share(a, b) })                                                             // 다람쥐와 누구든: 도토리를 나눠 준다
    }

    /// 알 속의 막내는 어느 때든 둥지 알 자리에 있다
    override func planned(_ i: Int) -> HGoal { i == baby && inEgg ? goal(.spot(nest, 0)) : super.planned(i) }

    override func phaseChanged() {
        hungry = [Bool](repeating: false, count: 6); sqHold = 0; basketAway = 0
        if phase == 0 { bowls = [1, 1, 1] }
        if phase == 3 { lullK = 99 }
    }
    override var busyNow: Bool { nutState != 0 || showerK < 2.6 }

    // MARK: 이야기

    private func chirp(_ i: Int, _ v: Double = 0.3) {
        peep[i] = 0
        let f = [1396.9, 1046.5, 1760, 1568, 2093][min(i, 4)]
        S.glass(f, v); DispatchQueue.main.asyncAfter(deadline: .now() + 0.11) { S.glass(f * 1.19, v * 0.9) }
    }
    private func canGo(_ i: Int) -> Bool { !(i == baby && inEgg) && free(i) && !isAsleep(i) }
    private func fed(_ i: Int) {
        hungry[i] = false; Haptic.buzz(4)
        if i == baby, inEgg { eggK = 0; return }
        hop(i); play(i, .munch)
        let p = above(i); hearts(p.x, p.y, 1)
    }
    /// 심부름을 보낸다. 벌써 그 자리에 서 있으면(걸을 일이 없으면) 닿았을 때 할 일을 바로 한다
    @discardableResult
    private func go(_ i: Int, _ to: HPlace, stay: Double, pace: Double = 1, wait: Double = 0, then: (() -> Void)? = nil) -> Bool {
        guard send(i, to, stay: stay, pace: pace, wait: wait, then: then) else { return false }
        let p = at(dolls[i].goal.room, dolls[i].goal.fx)
        if abs(dolls[i].x - p.x) <= 1, abs(dolls[i].y - p.y) <= 1, wait <= 0 { let f = dolls[i].then; dolls[i].then = nil; f?() }
        return true
    }
    private func wallPoint(_ room: Int, _ fx: Double, _ fy: Double) -> (x: Double, y: Double) {
        let r = rect(room)
        return (Double(r.minX) + Double(r.width) * fx, Double(r.minY) + Double(r.height) * fy)
    }

    /// 밥 때: 냄비를 누르면 요리하던 새가 지저귀고, 아기 새들이 식탁에 모여 입을 벌리고, 한 입씩 받아먹는다
    private func callMeal() {
        potK = 0; S.wood(PENTA[4], 0.45); Haptic.buzz(8)
        guard !telling("meal") else { return }
        let chef = planned(dad).room == kitchen && planned(dad).spot == 3 ? dad : mom, other = chef == mom ? dad : mom
        var places: [Int: HPlace] = [chef: .spot(kitchen, 3), other: .spot(kitchen, 4), pip: .spot(kitchen, 0), bo: .spot(kitchen, 1)]
        if !inEgg { places[baby] = .spot(kitchen, 2) }
        bowls = [0, 0, 0]
        begin(HTale(id: "meal", room: kitchen, places: places, lead: chef, sleepy: true, beats: [
            HBeat(.there(chef, 5)) { [unowned self] in     // 냄비 앞에서 지저귄다: 밥 먹자
                guard here(chef, kitchen) else { return }
                play(chef, .ring); hop(chef); flaps[chef] = 0
                notes([1568, 1760, 1568, 2093], gap: 0.16) { S.glass($0, 0.35) }
                let p = above(chef); tune(p.x, p.y)
            },
            HBeat(.gathered(9)) { [unowned self] in        // 다 모였다: 아기 새들이 입을 쩍 벌린다
                dolls[chef].face = -1
                for i in present(kitchen) where i >= pip && i <= baby && dolls[i].goal.pose == .eat { hungry[i] = true; hop(i, delay: Double(i) * 0.07) }
            },
            HBeat(.after(1.0)) { [unowned self] in feed(0) },
            HBeat(.after(0.7)) { [unowned self] in feed(1) },
            HBeat(.after(0.7)) { [unowned self] in feed(2) },
            HBeat(.after(1.2)) { [unowned self] in         // 기다리던 엄마(아빠)도 열매 한 알
                guard here(other, kitchen) else { return }
                toss(1, from: at(kitchen, 0.86, up: 0.46), toDoll: other, dur: 0.8) { [unowned self] in fed(other) }
            },
            HBeat(.after(2.6)) { [unowned self] in         // 잘 먹었습니다: 모두 폴짝, 다람쥐가 부스러기를 얻으러 온다
                for i in present(kitchen) { hop(i, delay: Double(i) * 0.06); play(i, .cheer) }
                notes([PENTA[5], PENTA[7], PENTA[9]], gap: 0.1) { S.glass($0, 0.4) }
                go(squirrel, .at(kitchen, 0.4), stay: 3.5, pace: 1.3, then: { [unowned self] in play(squirrel, .munch); say(squirrel) })
            },
            HBeat(.after(3)) { [unowned self] in hungry = [Bool](repeating: false, count: 6) },
        ]))
    }
    private func feed(_ k: Int) {
        potK = 0; S.pop(); Haptic.buzz(4)
        let pot = at(kitchen, 0.86, up: 0.46)
        if let i = dolls.firstIndex(where: { $0.settled && $0.goal.room == kitchen && $0.goal.spot == k }) {
            toss(0, from: pot, toDoll: i, dur: 0.6) { [unowned self] in fed(i); bowls[k] = 1; clink[k] = 0; S.glass(PENTA[5 + k], 0.45) }
        } else {
            toss(0, from: pot, to: at(kitchen, seats[k], up: 0.26), dur: 0.6) { [unowned self] in bowls[k] = 1; clink[k] = 0; S.glass(PENTA[5 + k], 0.45) }
        }
    }

    /// 알: 톡톡 두드릴 때마다 금이 간다. 세 번째에 온 식구가 둥지로 모이고 막내가 나온다
    private func knockEgg() {
        eggK = 0; S.knock(.wood, 0.3); Haptic.buzz(6)
        guard !telling("hatch") else { return }
        crack += 1
        let g = dolls[baby].goal
        switch crack {
        case 1:   // 안에서 삐약. 엄마가 달려와 들여다본다
            S.glass(2093, 0.2)
            if !hatchedOnce { go(mom, .at(g.room, clamp(g.fx + 0.24, 0.1, 0.9)), stay: 5, pace: 1.3, then: { [unowned self] in play(mom, .tilt); hop(mom); chirp(mom) }) }
        case 2:   // 금이 더 간다. 아빠도 온다
            notes([2093, 2349], gap: 0.14) { S.glass($0, 0.22) }
            if !hatchedOnce { go(dad, .at(g.room, clamp(g.fx + 0.46, 0.1, 0.9)), stay: 5, pace: 1.3, then: { [unowned self] in play(dad, .look); hop(dad); chirp(dad) }) }
        default:
            guard !hatchedOnce else { popOut(); return }   // 까꿍 놀이로 다시 들어간 알은 바로 열린다
            begin(HTale(id: "hatch", room: nest,
                        places: [baby: .spot(nest, 0), mom: .at(nest, 0.52), dad: .at(nest, 0.86), pip: .at(nest, 0.06), bo: .at(nest, 0.68), squirrel: .at(nest, 0.94)],
                        pace: 1.35, beats: [
                HBeat(.gathered(9)) { [unowned self] in     // 다 모였다: 알이 크게 흔들린다
                    eggK = 0; S.tick(4); Haptic.buzz(7)
                    for i in present(nest) where i != baby { play(i, .look) }
                },
                HBeat(.after(1.5)) { [unowned self] in popOut() },
                HBeat(.after(1.1)) { [unowned self] in      // 만세
                    for i in present(nest) where i != baby { hop(i, delay: Double(i) * 0.07); play(i, .cheer) }
                    notes([PENTA[5], PENTA[7], PENTA[8], PENTA[9]], gap: 0.1) { S.glass($0, 0.45) }
                    let p = above(baby); hearts(p.x, p.y, 3)
                },
                HBeat(.after(1.7)) { [unowned self] in if here(mom, nest), here(baby, nest) { hug(mom, baby) } },
                HBeat(.after(2.8)) {},
            ]))
        }
    }
    private func popOut() {
        inEgg = false; hatchedOnce = true; crack = 0
        S.pop(); S.glass(PENTA[9], 0.5); Haptic.buzz(9)
        let p = above(baby); stars(p.x, p.y + m * 0.1, 7)
        hop(baby); play(baby, .cheer); flaps[baby] = 0; chirp(baby, 0.4)
        for i in present(dolls[baby].goal.room) where i != baby { hop(i, delay: 0.15) }
        if tale == nil, dolls[baby].held == nil, dolls[baby].errand <= 0 { dolls[baby].goal = home(baby) }
    }
    /// 까꿍: 빈 알껍데기를 누르면 막내가 달려와 쏙 숨는다(두드리면 다시 나온다)
    private func peekaboo() {
        S.wood(PENTA[7], 0.4); Haptic.buzz(5)
        guard canGo(baby), tale == nil else { return }
        go(baby, .spot(nest, 0), stay: 0.5, pace: 1.7, then: { [unowned self] in
            inEgg = true; crack = 0; eggK = 0; S.pop()
            let p = at(nest, 0.24, up: 0.3); stars(p.x, p.y, 4)
        })
    }
    private func warm(_ a: Int) {   // 알을 품어 준다
        eggK = 0; play(a, .hug); dolls[a].lean = dolls[baby].x >= dolls[a].x ? 1 : -1
        let p = above(baby); hearts(p.x, p.y)
        notes([PENTA[7], PENTA[9]], gap: 0.16) { S.glass($0, 0.4) }
    }

    /// 초롱꽃 종: 아빠가 가지로 날아와 날갯짓을 가르치고, 모두 가지에 줄지어 서서 차례로 폴짝
    private func flightLesson() {
        bellK = 0; S.bell(1568, 0.4); Haptic.buzz(8)
        let b = wallPoint(branch, 0.18, 0.3); tune(b.x, b.y)
        guard !telling("fly") else { return }
        var places: [Int: HPlace] = [dad: .at(branch, 0.14), pip: .at(branch, 0.34), bo: .at(branch, 0.5), mom: .at(branch, 0.84)]
        if !inEgg { places[baby] = .at(branch, 0.66) }
        let pupils = [pip, bo, baby, mom]
        func jump(_ i: Int, _ n: Int) {
            guard here(i, branch), !(i == baby && inEgg) else { return }
            hop(i); flaps[i] = 0; play(i, .cheer); S.glass(PENTA[5 + n], 0.4); Haptic.buzz(4)
        }
        begin(HTale(id: "fly", room: branch, places: places, pace: 1.3, lead: dad, sleepy: true, beats: [
            HBeat(.there(dad, 6)) { [unowned self] in dolls[dad].face = 1; play(dad, .ring); chirp(dad, 0.4) },
            HBeat(.gathered(10)) { [unowned self] in        // 다 모였다: 아빠가 먼저 보여 준다
                for i in pupils where here(i, branch) { dolls[i].face = -1; play(i, .look) }
                dolls[dad].face = 1; hop(dad); flaps[dad] = -0.5; S.tick(3); S.boing(392, 0.3)
            },
            HBeat(.after(1.5)) { jump(pupils[0], 0) },
            HBeat(.after(0.6)) { jump(pupils[1], 1) },
            HBeat(.after(0.6)) { jump(pupils[2], 2) },
            HBeat(.after(0.6)) { jump(pupils[3], 3) },
            HBeat(.after(1.1)) { [unowned self] in          // 다 같이 파닥파닥: 잎이 흩날린다
                for i in present(branch) where i != squirrel { hop(i); flaps[i] = -0.4 }
                shakeK = 0; dropLeaves(7)
                notes([PENTA[5], PENTA[7], PENTA[8], PENTA[9]], gap: 0.09) { S.glass($0, 0.45) }
                let p = at(branch, 0.5, up: 0.7); stars(p.x, p.y, 6); Haptic.buzz(7)
            },
            HBeat(.after(1.3)) { [unowned self] in for i in present(branch) where i != squirrel { hop(i, delay: Double(i) * 0.05); flaps[i] = 0; play(i, .cheer) } },
            HBeat(.after(2.2)) {},
        ]))
    }

    /// 모빌: 돌리면 자장가가 흐르고, 아기 새들이 하품하며 요람으로 와서 잠든다. 엄마가 와서 지켜본다
    private func spinMobile() {
        mobileV = 7; lullK = 0; Haptic.buzz(5)
        notes([7, 5, 4, 5, 7, 9, 7, 4].map { PENTA[$0] }, gap: 0.42) { S.glass($0, 0.38) }
        let p = wallPoint(nursery, 0.5, 0.24); tune(p.x, p.y, 2)
        for i in present(nursery) where dolls[i].goal.pose != .sleep && i != squirrel && !(i == baby && inEgg) { play(i, .yawn) }
        guard tale == nil else { return }
        for (k, c) in [pip, bo, baby].enumerated() where canGo(c) && !(dolls[c].goal.room == nursery && dolls[c].goal.pose == .sleep) {
            guard let bed = ([k, 0, 1, 2] as [Int]).first(where: { s in !dolls.contains { $0.kind != c && $0.goal.room == nursery && $0.goal.spot == s } }) else { continue }
            if go(c, .spot(nursery, bed), stay: 13, wait: 0.7 + Double(k) * 0.5) { play(c, .yawn); dolls[c].drowsy = 6 }
        }
        if canGo(mom), dolls[mom].goal.room != nursery {
            go(mom, .at(nursery, 0.96), stay: 9, pace: 1.1, wait: 0.5, then: { [unowned self] in play(mom, .tilt); let q = above(mom); hearts(q.x, q.y, 1) })
        }
    }

    /// 자명종: 따르릉 울리면 온 집의 잠든 식구가 깨어 기지개를 켠다
    private func ringAlarm() {
        alarmK = 0; Haptic.buzz(9)
        notes([1760, 1760, 1760, 1760], gap: 0.13) { S.bell($0, 0.35) }
        for i in dolls.indices where dolls[i].held == nil && !(i == baby && inEgg) {
            if isAsleep(i) { dolls[i].awake = 6; play(i, .stretch); hop(i, delay: 0.3 + Double(i) * 0.12); flaps[i] = -0.3 - Double(i) * 0.12 }
            else if here(i, nest) { play(i, .startle); hop(i) }
        }
        if inEgg { eggK = 0 }
    }

    /// 빗물 통: 누르면 아기 새가 달려와 첨벙. 누가 들어가 있으면 물장구
    private func tapTub() {
        tubK = 0; Haptic.buzz(5)
        let inTub = dolls.indices.filter { here($0, bath) && dolls[$0].goal.pose == .soak }
        let p = at(bath, 0.3, up: 0.22)
        if !inTub.isEmpty {
            S.splash(0.5)
            for _ in 0..<7 { emit(.drop, p.x + Double.random(in: -0.2...0.2) * m, p.y, vx: Double.random(in: -80...80), vy: Double.random(in: -230 ... -120), life: 0.7, size: 2.2) }
            for i in inTub { hop(i); flaps[i] = 0; stay(i, 6); bubble(dolls[i].x, p.y) }
            return
        }
        S.drop(PENTA[6], 0.4)
        guard tale == nil, let c = [bo, pip, baby].first(where: { canGo($0) }) else { return }
        go(c, .spot(bath, 0), stay: 10, pace: 1.6, then: { [unowned self] in play(c, .cheer); flaps[c] = 0; chirp(c) })
    }
    /// 수건: 엄마(아빠)가 와서 통 속 아기 새를 닦아 준다. 깃털이 보송보송 부푼다
    private func tapTowel() {
        towelK = 0; S.squish(0.4); Haptic.buzz(4)
        guard let c = dolls.indices.first(where: { here($0, bath) && dolls[$0].goal.pose == .soak }) else { return }
        let p = here(mom, bath) || canGo(mom) ? mom : dad
        let dry: () -> Void = { [unowned self] in
            dolls[p].face = dolls[c].x >= dolls[p].x ? 1 : -1; hop(p)
            toss(3, from: at(bath, 0.84, up: 0.34), toDoll: c, dur: 0.6, spin: 0.3) { [unowned self] in
                fluff[c] = 7; foam = 0; play(c, .tilt); hop(c); S.squish(0.5); chirp(c)
                let q = above(c); hearts(q.x, q.y, 2)
            }
        }
        if here(p, bath) { dry() } else { go(p, .at(bath, 0.62), stay: 4.5, pace: 1.4, then: dry) }
    }
    /// 잎사귀 물받이: 빗물이 쏴 쏟아진다
    private func shower() {
        showerK = 0; S.splash(0.35); Haptic.buzz(6)
        for i in present(bath) where dolls[i].goal.pose == .soak { hop(i); play(i, .cheer); flaps[i] = 0; stay(i, 6) }
    }
    /// 비누: 거품이 뽀글뽀글. 통 속 아기 새는 거품 모자를 쓴다
    private func tapSoap() {
        soapK = 0; foam = 8; S.pop(); S.squish(0.3); Haptic.buzz(4)
        for i in present(bath) where dolls[i].goal.pose == .soak { hop(i) }
    }

    /// 가지에 달린 도토리: 톡 떨어져 구르면 다람쥐가 달려와 주워 창고에 쌓는다
    private func dropAcorn(_ i: Int) {
        guard hang[i] > 5, nutState == 0 else { S.tick(2); Haptic.buzz(3); return }
        hang[i] = 0; nutState = 1; nutFx = hangs[i]; nutUp = rect(branch).height / m * 0.74; nutVy = 0
        nutVx = (hangs[i] > 0.7 ? -1 : 1) * Double.random(in: 0.12...0.2); nutWait = 0
        S.pop(); Haptic.buzz(6)
    }
    private func fetchNut() {
        let ok = go(squirrel, .at(branch, clamp(nutFx - 0.07, 0.08, 0.9)), stay: 0.7, pace: 1.8, then: { [unowned self] in
            guard nutState == 2 else { return }
            nutState = 0; sqHold = 1; hop(squirrel); say(squirrel)
            go(squirrel, .at(store, 0.4), stay: 2.6, pace: 1.4, then: { [unowned self] in
                sqHold = 0; pile = min(9, pile + 1); pileK = 0
                S.wood(PENTA[5], 0.5); play(squirrel, .tilt); hop(squirrel)
                let p = at(store, 0.22, up: 0.3); stars(p.x, p.y, 4)
            })
        })
        nutWait = ok ? 14 : 5
    }
    /// 도토리 더미: 다람쥐가 와서 하나 까먹는다. 놀러 온 새가 있으면 나눠 준다
    private func tapPile() {
        pileK = 0; S.wood(PENTA[2], 0.45); Haptic.buzz(5)
        let eat: () -> Void = { [unowned self] in
            if let guest = present(store).first(where: { $0 != squirrel && !isAsleep($0) }) { share(squirrel, guest) }
            else { play(squirrel, .munch); hop(squirrel) }
            if pile > 3 { pile -= 1 }
        }
        if here(squirrel, store), dolls[squirrel].goal.pose == .stand { dolls[squirrel].roam = 5; eat() }
        else if sqHold == 0 { go(squirrel, .at(store, 0.42), stay: 4.5, pace: 1.4, then: eat) }
    }
    /// 선물 바구니: 다람쥐가 도토리 과자를 부엌으로 가져다준다
    private func tapBasket() {
        basketK = 0; S.wood(PENTA[4], 0.4); Haptic.buzz(5)
        guard basketAway <= 0, sqHold == 0, tale == nil else { return }
        go(squirrel, .at(store, 0.4), stay: 0.5, pace: 1.5, then: { [unowned self] in
            sqHold = 2; basketAway = 12; hop(squirrel); say(squirrel)
            go(squirrel, .at(kitchen, 0.5), stay: 4, pace: 1.2, then: { [unowned self] in
                sqHold = 0; bowls = [3, 3, 3]; clink = [0, -0.12, -0.24]
                notes([PENTA[5], PENTA[6], PENTA[8]], gap: 0.12) { S.glass($0, 0.45) }
                play(squirrel, .tilt)
                for i in present(kitchen) where i != squirrel { hop(i, delay: 0.1 + Double(i) * 0.06); play(i, .cheer) }
                if let host = [mom, dad].first(where: { here($0, kitchen) }) { let p = above(host); hearts(p.x, p.y, 2); chirp(host) }
            })
        })
    }

    /// 열매 바구니: 아빠가 날아와 열매를 한 알씩 던져 준다(받는 아기는 차례대로)
    private func tapBerries() {
        berryK = 0; S.pluck(PENTA[6], 0.4); Haptic.buzz(5)
        let who = here(mom, kitchen) && !here(dad, kitchen) ? mom : dad
        let give: () -> Void = { [unowned self] in
            hop(who); chirp(who)
            let from = wallPoint(kitchen, 0.22, 0.4)
            let eaters = [pip, bo, baby].filter { !($0 == baby && inEgg) && !isAsleep($0) && dolls[$0].held == nil && !dolls[$0].falling }
            berryTurn += 1
            if eaters.isEmpty { toss(1, from: from, toDoll: who, dur: 0.6) { [unowned self] in fed(who) } }
            else { let e = eaters[berryTurn % eaters.count]; toss(1, from: from, toDoll: e, dur: 0.85) { [unowned self] in fed(e) } }
        }
        if here(who, kitchen) { give() } else { go(who, .at(kitchen, 0.36), stay: 3.5, pace: 1.3, then: give) }
    }
    /// 꿈틀이 병: 애벌레가 쏙 나와 인사하면 아기 새가 구경하러 달려온다
    private func tapWormJar() {
        wormK = 0; S.boing(660, 0.35); Haptic.buzz(5)
        guard tale == nil, let c = [pip, bo, baby].first(where: { canGo($0) && dolls[$0].goal.room != kitchen }) else {
            for i in present(kitchen) { hop(i, delay: 0.2) }
            return
        }
        go(c, .at(kitchen, 0.5), stay: 4, pace: 1.7, then: { [unowned self] in play(c, .startle); hop(c); chirp(c); wormK = min(wormK, 1) })
    }
    /// 실로폰: 통통 울리면 아기 새들과 다람쥐가 달려와 춤춘다
    private func playXylo() {
        xyloK = 0; Haptic.buzz(5)
        notes([5, 7, 8, 9, 8, 7, 5, 7].map { PENTA[$0] }, gap: 0.22) { S.wood($0, 0.5) }
        let p = wallPoint(nursery, 0.2, 0.5); tune(p.x, p.y)
        for i in present(nursery) where !isAsleep(i) && !(i == baby && inEgg) { play(i, .dance) }
        guard tale == nil else { return }
        for (i, fx) in [(pip, 0.34), (bo, 0.58), (squirrel, 0.78)] where canGo(i) && dolls[i].goal.room != nursery {
            go(i, .at(nursery, fx), stay: 5, pace: 1.6, then: { [unowned self] in play(i, .dance); hop(i) })
        }
    }

    /// 나무를 흔든다: 잎이 흩날리고, 익은 도토리가 떨어지고, 가지 위 식구가 깜짝 놀란다
    private func shakeTree() {
        shakeK = 0; S.crunch(0.3); S.tick(3); Haptic.buzz(6)
        dropLeaves(5)
        for i in present(branch) where !(i == baby && inEgg) { hop(i); play(i, .startle) }
        if let i = hang.indices.first(where: { hang[$0] > 5 }), nutState == 0 { dropAcorn(i) }
    }
    private func dropLeaves(_ n: Int) {
        for k in 0..<n where leaves.count < 24 {
            leaves.append(Leaf(x: bx + bw * Double.random(in: 0...1), y: top - crown * Double.random(in: 0.1...0.5), vx: Double.random(in: -18...18), a: Double.random(in: 0...6), tint: k % 3))
        }
    }

    // 곁에 놓였을 때
    private func lift(_ a: Int, _ c: Int) {   // 아빠가 높이 높이: 아기가 두 번 파닥 뛴다
        play(a, .cheer); flaps[a] = 0; hop(c); flaps[c] = -0.1; play(c, .cheer)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in guard let self, self.dolls[c].held == nil else { return }; self.hop(c); self.flaps[c] = 0; self.chirp(c) }
        notes([PENTA[5], PENTA[7], PENTA[9]], gap: 0.14) { S.glass($0, 0.4) }
        let p = above(c); stars(p.x, p.y, 4)
    }
    private func chorus(_ a: Int, _ b: Int) {   // 짹짹 합창
        if inEgg, a == baby || b == baby { eggK = 0; hop(a == baby ? b : a); S.glass(2093, 0.2); return }
        play(a, .ring); play(b, .ring); hop(a); hop(b, delay: 0.2)
        notes([1568, 2093, 1760, 2349, 2093], gap: 0.18) { S.glass($0, 0.3) }
        let p = above(a), q = above(b); tune((p.x + q.x) / 2, min(p.y, q.y))
    }
    private func share(_ a: Int, _ b: Int) {   // 다람쥐가 도토리를 건넨다
        dolls[a].face = dolls[b].x >= dolls[a].x ? 1 : -1; dolls[a].roam = 5
        play(a, .tilt); say(a)
        give(a, b, 2) { [unowned self] in fed(b) }
    }

    // MARK: 누르기

    override func tap(_ room: Int, _ p: HTap) {
        switch room {
        case nest:
            if p.wall(0.5, 0.36, r: 0.17) { ringAlarm() }
            else if !inEgg, p.hit(0.24, up: 0.14, r: 0.17) { peekaboo() }
            else if p.up < m * 0.3 { S.crunch(0.22); Haptic.buzz(3); for i in present(nest) where !(i == baby && inEgg) { hop(i) } }   // 바스락 둥지
        case nursery:
            if p.wall(0.5, 0.2, r: 0.22) { spinMobile() }
            else if p.wall(0.2, 0.52, r: 0.16) { playXylo() }
            else if p.up < m * 0.36, let i = cradles.indices.min(by: { abs(cradles[$0] * p.w - p.lx) < abs(cradles[$1] * p.w - p.lx) }) {   // 요람 흔들기
                cradleK[i] = 0; S.wood(PENTA[3 + i], 0.35); Haptic.buzz(4)
                for j in dolls.indices where dolls[j].settled && dolls[j].goal.room == nursery && dolls[j].goal.spot == i { let q = above(j); hearts(q.x, q.y, 1) }
            }
        case kitchen:
            if p.hit(0.86, up: 0.38, r: 0.2) { callMeal() }
            else if p.wall(0.22, 0.4, r: 0.15) { tapBerries() }
            else if p.wall(0.48, 0.4, r: 0.15) { tapWormJar() }
            else if p.band(0.04, 0.6, up: 0.12, 0.38), let i = seats.indices.min(by: { abs(seats[$0] * p.w - p.lx) < abs(seats[$1] * p.w - p.lx) }) {
                bowls[i] = (bowls[i] + 1) % 4; clink[i] = 0
                S.glass(PENTA[5 + i], 0.5); Haptic.buzz(4)
                for j in present(kitchen) where bowls[i] != 0 && dolls[j].goal.spot == i { hop(j); peep[j] = 0; S.crunch(0.2) }   // 그 자리 아기가 새 밥을 반긴다
            }
        case bath:
            if p.wall(0.3, 0.3, r: 0.16) { shower() }
            else if p.hit(0.3, up: 0.14, r: 0.22) { tapTub() }
            else if p.hit(0.84, up: 0.3, r: 0.16) { tapTowel() }
            else if p.hit(0.67, up: 0.2, r: 0.14) { tapSoap() }
        case store:
            if p.hit(0.22, up: 0.1, r: 0.2) { tapPile() }
            else if p.hit(0.5, up: 0.1, r: 0.15) { tapBasket() }
            else if p.hit(0.8, up: 0.26, r: 0.2) {   // 그물침대
                hamK = 0; S.squish(0.35); Haptic.buzz(4)
                if here(squirrel, store), dolls[squirrel].goal.spot == 0 { hop(squirrel); dolls[squirrel].awake = 3 }
            } else if p.wall(0.3, 0.38, r: 0.22) {   // 유리병 셋: 저마다 다른 소리
                let i = clamp(Int(((p.lx - p.w * 0.3) / (m * 0.11)).rounded()) + 1, 0, 2)
                jarK[i] = 0; S.glass(PENTA[4 + i * 2], 0.5); Haptic.buzz(4)
                if here(squirrel, store), !isAsleep(squirrel) { play(squirrel, .tilt) }
            }
        default:
            if p.wall(0.18, 0.3, r: 0.18) { flightLesson() }
            else if p.wall(hangs[0], 0.26, r: 0.15) { dropAcorn(0) }
            else if p.wall(hangs[1], 0.26, r: 0.15) { dropAcorn(1) }
            else if p.up < m * 0.12 {   // 가지를 통통
                S.knock(.wood, 0.35); Haptic.buzz(4)
                for i in present(branch) where !(i == baby && inEgg) { hop(i, delay: abs(dolls[i].x - p.x) / (m * 4)) }
            } else if p.ly < p.h * 0.2 { shakeTree() }
        }
    }
    override func tapOutside(_ x: Double, _ y: Double) -> Bool {
        guard y < top + 2, y > top - crown - 8, x > bx - m * 0.4, x < bx + bw + m * 0.4 else { return false }
        shakeTree(); return true
    }

    /// (확인용) JOMUL_HOUSE_STORY=<이름>: 시작 2초 뒤 손 없이 벌어진다
    override func demo(_ name: String) -> [(Double, () -> Void)] {
        func go(_ f: @escaping (TreehouseModel) -> Void) -> () -> Void { { [unowned self] in f(self) } }
        let out = go { $0.inEgg = false; $0.hatchedOnce = true; $0.dolls[$0.baby].goal = $0.planned($0.baby) }
        switch name {
        case "meal": return [(0.5, out), (2, go { $0.callMeal() })]
        case "hatch": return [(2, go { $0.knockEgg() }), (3.6, go { $0.knockEgg() }), (5.2, go { $0.knockEgg() })]
        case "fly": return [(0.5, out), (2, go { $0.flightLesson() })]
        case "lullaby": return [(0.5, out), (2, go { $0.spinMobile() })]
        case "alarm": return [(2, go { $0.ringAlarm() })]
        case "bath": return [(2, go { $0.tapTub() })]
        case "towel": return [(2, go { $0.tapTub() }), (9, go { $0.tapTowel() })]
        case "shower": return [(2, go { $0.tapTub() }), (8, go { $0.shower() })]
        case "soap": return [(2, go { $0.tapTub() }), (8, go { $0.tapSoap() })]
        case "acorn": return [(2, go { $0.dropAcorn(0) })]
        case "gift": return [(2, go { $0.tapBasket() })]
        case "berry": return [(0.5, out), (2, go { $0.tapBerries() }), (6, go { $0.tapBerries() })]
        case "worm": return [(2, go { $0.tapWormJar() })]
        case "xylo": return [(2, go { $0.playXylo() })]
        case "peek": return [(0.5, out), (2, go { $0.peekaboo() }), (12, go { $0.knockEgg() }), (13, go { $0.knockEgg() }), (14, go { $0.knockEgg() })]
        case "pile": return [(2, go { $0.tapPile() })]
        case "shake": return [(2, go { $0.shakeTree() })]
        case "hug": return [(0.5, out), (2, go { $0.beside($0.pip, $0.mom) })]
        case "lift": return [(2, go { $0.beside($0.bo, $0.dad) })]
        case "duet": return [(2, go { $0.beside($0.dad, $0.mom) })]
        case "chorus": return [(2, go { $0.beside($0.bo, $0.pip) })]
        case "share": return [(2, go { $0.place($0.pip, $0.store, 0.36) }), (4, go { $0.place($0.squirrel, $0.store, 0.5) })]
        case "warm": return [(2, go { $0.beside($0.mom, $0.baby) })]
        case "perch": return [(2, go { $0.place($0.pip, $0.branch, 0.45) }), (3, go { $0.place($0.bo, $0.branch, 0.7) })]
        default: return []
        }
    }

    // MARK: 물건들의 시간

    /// 나무갓의 높이(지붕선 위로 솟은 잎 덩어리)
    private var crown: Double { min(m * 0.7, top * (wide ? 0.34 : 0.42)) }
    private func night(_ hex: UInt32, _ o: Double = 1) -> Color { vmix(hex, 0x26355a, dark * 0.55, o) }

    override func step(_ dt: Double) {
        eggK += dt; alarmK += dt; lullK += dt; xyloK += dt; potK += dt; berryK += dt; wormK += dt; tubK += dt; showerK += dt; soapK += dt
        towelK += dt; basketK += dt; pileK += dt; hamK += dt; bellK += dt; shakeK += dt
        for i in 0..<3 { cradleK[i] += dt; clink[i] += dt; jarK[i] += dt }
        for i in hang.indices { hang[i] += dt }
        for i in 0..<6 { flaps[i] += dt; peep[i] += dt; fluff[i] = max(0, fluff[i] - dt) }
        foam = max(0, foam - dt); basketAway = sqHold == 2 ? basketAway : max(0, basketAway - dt)
        mobileA += mobileV * dt; mobileV += (0.25 - mobileV) * min(1, dt * 0.45)

        // 보는 쪽: 식탁과 냄비는 오른쪽, 씻겨 주는 통은 왼쪽
        let feeding = telling("meal") && stage >= 2
        for i in dolls.indices where dolls[i].settled {
            let g = dolls[i].goal
            if g.room == kitchen, g.pose == .eat || g.pose == .busy(0) { dolls[i].face = feeding && g.spot == 3 ? -1 : 1 }
            if g.room == bath, g.pose == .busy(2) { dolls[i].face = -1 }
        }
        // 손에서 놓친 것은 내려놓는다
        if sqHold != 0, dolls[squirrel].held != nil || (dolls[squirrel].errand <= 0 && dolls[squirrel].settled) { sqHold = 0 }

        // 바깥 나뭇가지: 올려놓은 새는 날갯짓을 연습하며 지저귄다(제 차례로 와 있는 새는 가끔 조용히)
        for i in mom...baby {
            let d = dolls[i]
            guard d.settled, d.goal.room == branch, d.goal.pose == .stand, d.errand <= 0, tale == nil, !(i == baby && inEgg) else { perch[i] = 0; continue }
            let placed = planned(i).room != branch, every = placed ? 2.3 : 5.0 + Double(i) * 0.7
            if perch[i] == 0 { perch[i] = every - 0.5 }
            perch[i] += dt
            if perch[i] > every {
                perch[i] = 0.001; flaps[i] = 0; hop(i)
                if placed { chirp(i, 0.22); let p = above(i); emit(.note, p.x, p.y, vx: 14, vy: -34, life: 1, size: 3.5, free: true) }
            }
        }
        // 배고픈 아기들의 삐약삐약
        let crying = (pip...baby).filter { hungry[$0] }
        if !crying.isEmpty {
            peepAcc += dt
            if peepAcc > 0.34, let i = crying.randomElement() { peepAcc = 0; peep[i] = 0; S.glass([1760, 1975.5, 2349][i - pip], 0.14) }
        }
        // 떨어진 도토리: 가지 위에서 통통 튀다 멈추면 다람쥐를 부른다
        if nutState == 1 {
            nutVy -= 6.5 * dt; nutUp += nutVy * dt; nutFx = clamp(nutFx + nutVx * dt, 0.1, 0.9); nutSpin += nutVx * dt * 30
            if nutUp <= 0.05 {
                nutUp = 0.05
                if abs(nutVy) < 0.7 { nutState = 2; nutVx = 0; fetchNut() }
                else { nutVy = -nutVy * 0.42; nutVx *= 0.7; S.knock(.wood, 0.3); Haptic.buzz(3) }
            }
        } else if nutState == 2 {
            nutWait -= dt
            if nutWait <= 0 { nutState = 0 }
        }
        // 냄비 김, 쏟아지는 빗물, 비누 거품
        steamAcc += dt
        if steamAcc > (potK < 2 ? 0.12 : 0.5) {
            steamAcc = 0
            let p = at(kitchen, 0.86, up: 0.46)
            emit(.steam, p.x + Double.random(in: -0.07...0.07) * m, p.y, vx: Double.random(in: -6...6), vy: -24, life: 1.3, size: m * 0.026)
        }
        if showerK < 2.4 {
            dropAcc += dt
            let s = wallPoint(bath, 0.3, 0.3)
            if Int(T * 60) % 2 == 0 { emit(.drop, s.x + Double.random(in: -0.05...0.05) * m, s.y + m * 0.1, vx: Double.random(in: -12...12), vy: 60, life: 0.5, size: 2.2) }
            if dropAcc > 0.3 { dropAcc = 0; S.drop(PENTA[Int.random(in: 5...9)], 0.25) }
        }
        if soapK < 2.2, Int(T * 60) % 5 == 0 { let p = at(bath, 0.67, up: 0.26); bubble(p.x + Double.random(in: -0.05...0.05) * m, p.y) }
        if foam > 0, Int(T * 60) % 14 == 0 { let p = at(bath, 0.3, up: 0.22); bubble(p.x + Double.random(in: -0.2...0.2) * m, p.y) }
        // 흩날리는 잎
        for i in leaves.indices {
            leaves[i].t += dt; leaves[i].y += (34 + Double(leaves[i].tint) * 8) * dt
            leaves[i].x += (leaves[i].vx + sin(leaves[i].t * 3 + leaves[i].a) * 26) * dt
        }
        leaves.removeAll { $0.t > 5 || $0.y > bottom }
    }

    // MARK: 나무와 땅

    override func paintGround(_ ctx: GraphicsContext) {
        super.paintGround(ctx)
        let d = Pen(g: ctx, k: m), y = bottom / m
        // 꽃과 버섯
        for (i, fx) in [-0.12, 0.05, 0.93, 1.1].enumerated() {
            let x = (bx + bw * fx) / m, c: [Color] = [vc(0xf9c9d4), .mustard, vc(0xfbf6ea), vc(0xf2a6b8)]
            d.l([(x, y + 0.02), (x, y - 0.1)], night(0x5fae7a), 0.016)
            for k in 0..<5 { let a = Double(k) * TAU / 5 + T * 0.2; d.e(x + cos(a) * 0.035, y - 0.1 + sin(a) * 0.035, 0.026, 0.026, c[i]) }
            d.e(x, y - 0.1, 0.02, 0.02, vc(0xf5a03a))
        }
        for fx in [-0.03, 1.02] {
            let x = (bx + bw * fx) / m
            d.r(x - 0.018, y - 0.05, 0.036, 0.07, 0.01, vc(0xfbf3e0)); d.dome(x, y - 0.045, 0.06, 0.05, night(0xe8604a))
            d.e(x - 0.02, y - 0.07, 0.012, 0.012, vc(0xffffff, 0.9)); d.e(x + 0.025, y - 0.062, 0.01, 0.01, vc(0xffffff, 0.9))
        }
    }

    override func paintShell(_ ctx: GraphicsContext) {
        let bark = night(0xa9794e), barkD = night(0x8a5f3c)
        // 줄기: 방들과 사다리 통로를 감싼다
        var x0 = Double.infinity, x1 = -Double.infinity
        ctx.fill(hbox(shaftX - shaftW / 2 - 8, top - slab, shaftW + 16, bottom - top + slab + 4, 6), with: .color(bark))
        for room in rooms.indices where rooms[room].wall != nil {
            let r = rect(room)
            ctx.fill(hbox(Double(r.minX) - 14, Double(r.minY) - slab - 4, Double(r.width) + 28, Double(r.height) + slab * 2 + 8, 14), with: .color(bark))
            if Double(r.maxY) > bottom - slab - 2 { x0 = min(x0, Double(r.minX) - 14); x1 = max(x1, Double(r.maxX) + 14) }
        }
        // 뿌리와 나무껍질 결
        for (x, s) in [(x0, -1.0), (x1, 1.0)] {
            ctx.fill(hpoly([(x - s * 6, bottom - m * 0.34), (x + s * m * 0.3, bottom + 5), (x - s * 6, bottom + 5)]), with: .color(bark))
            ctx.fill(hpoly([(x - s * 6, bottom - m * 0.1), (x + s * m * 0.3, bottom + 5), (x - s * 6, bottom + 5)]), with: .color(barkD))
            for k in 0..<3 {
                let y = bottom - rh * (0.3 + 0.2 * Double(k))
                ctx.stroke(hseg(x - s * 5, y, x - s * 5, y + m * 0.16), with: .color(barkD), style: StrokeStyle(lineWidth: 3, lineCap: .round))
            }
        }
        // 나무갓: 흔들면 출렁인다. 사이사이 분홍 꽃
        let ch = crown, sway = shakeK < 1.3 ? sin(shakeK * 26) * exp(-shakeK * 3) * 6 : 0
        let c0 = bx - m * 0.4, c1 = bx + bw + m * 0.4, n = max(5, Int((c1 - c0) / (m * 0.5)))
        let greens: [UInt32] = [0x6dbb80, 0x86cf95, 0x7cc58c]
        for layer in 0..<2 {
            for i in 0...n {
                let x = c0 + (c1 - c0) * Double(i) / Double(n) + sway * (layer == 0 ? 1 : -0.6)
                let y = top - ch * (layer == 0 ? 0.4 : 0.62) + sin(Double(i) * 1.9 + Double(layer) * 2) * ch * 0.09
                let rx = (c1 - c0) / Double(n) * (layer == 0 ? 0.78 : 0.62), ry = ch * (layer == 0 ? 0.5 : 0.36)
                ctx.fill(ellipsePath(x, y, rx, ry), with: .color(night(layer == 0 ? greens[i % 3] : 0x9bdaa6)))
            }
        }
        for i in 0..<9 {
            let x = c0 + (c1 - c0) * (0.06 + 0.11 * Double(i)) + sway, y = top - ch * (0.3 + 0.5 * vrand(i, 3)), r = max(3, m * 0.022)
            for k in 0..<5 { let a = Double(k) * TAU / 5; ctx.fill(ellipsePath(x + cos(a) * r, y + sin(a) * r, r * 0.75, r * 0.75), with: .color(night(0xf9c9d4))) }
            ctx.fill(ellipsePath(x, y, r * 0.6, r * 0.6), with: .color(night(0xf5c93a)))
        }
    }

    override func paintOver(_ ctx: GraphicsContext) {
        let tints: [UInt32] = [0x6dbb80, 0x9bdaa6, 0xf5c93a]
        for l in leaves {
            var g = ctx
            g.translateBy(x: l.x, y: l.y); g.rotate(by: .radians(l.a + l.t * 2.4)); g.opacity = min(1, (5 - l.t) * 1.5)
            g.fill(ellipsePath(0, 0, m * 0.045, m * 0.022), with: .color(vc(tints[l.tint])))
            g.stroke(hseg(-m * 0.04, 0, m * 0.04, 0), with: .color(vc(0xffffff, 0.4)), lineWidth: 1)
        }
        if dark > 0.35 {   // 반딧불이
            let r = rect(branch), o = clamp((dark - 0.35) / 0.4, 0, 1)
            for i in 0..<6 {
                let x = Double(r.minX) + Double(r.width) * (0.1 + 0.8 * vrand(i, 5)) + sin(T * 0.7 + Double(i) * 2) * m * 0.08
                let y = Double(r.minY) + Double(r.height) * (0.2 + 0.5 * vrand(i, 6)) + cos(T * 0.9 + Double(i)) * m * 0.05, tw = 0.5 + 0.5 * sin(T * 2.2 + Double(i) * 1.7)
                ctx.fill(ellipsePath(x, y, m * 0.05, m * 0.05), with: .color(vc(0xfff3a0, 0.22 * o * tw)))
                ctx.fill(ellipsePath(x, y, 2, 2), with: .color(vc(0xfffbe0, o * (0.4 + 0.6 * tw))))
            }
        }
    }

    // MARK: 방

    override func paintRoom(_ g: GraphicsContext, _ room: Int, _ w: Double, _ h: Double, front: Bool) {
        let d = Pen(g: g, k: m)
        switch room {
        case nest: paintNest(d, w / m, h / m, front)
        case nursery: paintNursery(d, w / m, h / m, front)
        case kitchen: paintKitchen(d, w / m, h / m, front)
        case bath: paintBath(d, w / m, h / m, front)
        case store: paintStore(d, w / m, h / m, front)
        default: paintBranch(d, w / m, h / m, front)
        }
    }
    // 아래 그림들은 m을 1로 보는 붓(Pen)으로 그린다: w는 방 너비, Y는 바닥 높이(둘 다 m의 배수)

    private func paintNest(_ d: Pen, _ w: Double, _ Y: Double, _ front: Bool) {
        let x0 = w * 0.16, x1 = w * 0.94, twig = vc(0xc09458), twigD = vc(0x8f6a3e), straw = vc(0xdcb87c)
        if front {   // 둥지 앞 테두리: 잔가지를 엮었다
            d.r(x0, Y - 0.15, x1 - x0, 0.15, 0.07, twig)
            let n = max(6, Int((x1 - x0) / 0.09))
            for i in 0..<n {
                let x = x0 + (x1 - x0) * (Double(i) + 0.5) / Double(n)
                d.l([(x - 0.05, Y - 0.025), (x + 0.05, Y - 0.12)], twigD, 0.014); d.l([(x + 0.04, Y - 0.03), (x - 0.03, Y - 0.115)], straw, 0.012)
            }
            d.r(x0 - 0.02, Y - 0.17, x1 - x0 + 0.04, 0.045, 0.022, straw)
            d.e(x0 + 0.01, Y - 0.18, 0.05, 0.024, vc(0x86cf95), -0.5); d.e(x1 - 0.02, Y - 0.185, 0.05, 0.024, vc(0x6dbb80), 0.5)
            return
        }
        d.r(x0 + 0.02, Y - 0.25, x1 - x0 - 0.04, 0.25, 0.1, twigD)
        d.e((x0 + x1) / 2, Y - 0.2, (x1 - x0) / 2 - 0.05, 0.05, vc(0xfbf3e0))   // 깃털 이불
        if !inEgg {   // 막내가 나온 알껍데기: 누르면 까꿍
            let ex = w * 0.24, white = vc(0xfffaf0)
            d.p([(ex - 0.085, Y - 0.32), (ex - 0.05, Y - 0.27), (ex - 0.02, Y - 0.33), (ex + 0.02, Y - 0.27), (ex + 0.05, Y - 0.325), (ex + 0.085, Y - 0.28),
                 (ex + 0.07, Y - 0.21), (ex, Y - 0.17), (ex - 0.07, Y - 0.21)], white)
            d.e(ex - 0.03, Y - 0.23, 0.014, 0.014, vc(0xa9d4f0)); d.e(ex + 0.035, Y - 0.24, 0.012, 0.012, vc(0xf2a6b8))
        }
        // 자명종: 누르면 온 집이 깬다
        let ax = w * 0.5 + (alarmK < 1.6 ? sin(alarmK * 50) * 0.012 : 0), ay = Y * 0.36
        d.r(w * 0.5 - 0.13, ay + 0.1, 0.26, 0.025, 0.01, .beech)
        for s in [-1.0, 1.0] { d.e(ax + s * 0.06, ay - 0.075, 0.042, 0.032, .mustard); d.l([(ax + s * 0.05, ay + 0.08), (ax + s * 0.07, ay + 0.1)], .walnut, 0.02) }
        d.l([(ax, ay - 0.1), (ax, ay - 0.13)], .walnut, 0.014); d.e(ax, ay - 0.135, 0.016, 0.016, .coral)
        d.e(ax, ay + 0.01, 0.092, 0.092, .coral); d.e(ax, ay + 0.01, 0.07, 0.07, vc(0xfffaf0))
        d.l([(ax, ay + 0.01), (ax, ay - 0.04)], .ink, 0.012); d.l([(ax, ay + 0.01), (ax + 0.035, ay + 0.025)], .ink, 0.012)
    }

    private func paintNursery(_ d: Pen, _ w: Double, _ Y: Double, _ front: Bool) {
        let tint: [Color] = [vc(0xf2a6b8), vc(0x9fd8c8), vc(0xfbd08a)], deep: [Color] = [vc(0xd98aa0), vc(0x7fc0ae), vc(0xe8b45e)]
        for (i, fx) in cradles.enumerated() {   // 요람: 모빌이 돌면 살살 흔들린다
            let rock = (lullK < 10 ? sin(T * 2.4 + Double(i)) * 0.06 : 0) + (cradleK[i] < 1.6 ? sin(cradleK[i] * 9) * exp(-cradleK[i] * 2) * 0.24 : 0)
            let c = d.turned(w * fx, Y, rock)
            if !front {
                c.r(-0.12, -0.35, 0.24, 0.3, 0.1, deep[i]); c.e(0, -0.2, 0.09, 0.03, vc(0xfffaf0))
            } else {
                c.l([(-0.11, -0.03), (-0.05, -0.006), (0.05, -0.006), (0.11, -0.03)], vc(0xb58a58), 0.024)
                c.r(-0.135, -0.2, 0.27, 0.17, 0.07, tint[i]); c.r(-0.135, -0.2, 0.27, 0.04, 0.02, vc(0xfffaf0))
                c.star(0, -0.095, 0.035, vc(0xfffaf0, 0.8))
            }
        }
        guard !front else { return }
        // 모빌: 돌리면 자장가
        let cx = w * 0.5, hy = Y * 0.1
        d.l([(cx, 0), (cx, hy)], .walnut, 0.01); d.e(cx, hy, 0.2, 0.028, .beech); d.e(cx, hy - 0.004, 0.17, 0.016, vc(0xf0dfbf))
        for i in 0..<4 {
            let a = mobileA + Double(i) * TAU / 4, x = cx + cos(a) * 0.185, s = 0.85 + 0.15 * sin(a), y = hy + 0.1 + 0.035 * Double(i % 2)
            d.l([(x, hy), (x, y)], vc(0x8a6238, 0.6), 0.006)
            switch i {
            case 0: d.star(x, y + 0.03, 0.05 * s, .mustard, a)
            case 1: d.e(x, y + 0.03, 0.045 * s, 0.045 * s, vc(0xfbf3d4)); d.e(x + 0.022 * s, y + 0.018, 0.036 * s, 0.036 * s, vc(0xf7d9df))
            case 2: for q in [-1.0, 1.0] { d.e(x + q * 0.02 * s, y + 0.02, 0.026 * s, 0.026 * s, .coral) }; d.p([(x - 0.044 * s, y + 0.03), (x + 0.044 * s, y + 0.03), (x, y + 0.078)], .coral)
            default: d.e(x, y + 0.03, 0.055 * s, 0.03 * s, vc(0xfffaf0)); d.e(x - 0.02 * s, y + 0.015, 0.03 * s, 0.026 * s, vc(0xfffaf0))
            }
        }
        // 실로폰: 누르면 춤
        let sx = w * 0.2, sy = Y * 0.52 + 0.07
        d.r(sx - 0.14, sy, 0.28, 0.025, 0.01, .beech)
        let bars: [Color] = [.coral, .mustard, .sage, .sky]
        for i in 0..<4 {
            let k = xyloK - Double(i) * 0.22, up = k > 0 && k < 0.3 ? sin(k / 0.3 * .pi) * 0.025 : 0, bh = 0.1 - Double(i) * 0.014
            d.r(sx - 0.115 + Double(i) * 0.06, sy - bh - 0.012 - up, 0.05, bh, 0.012, bars[i])
        }
        d.l([(sx + 0.13, sy - 0.02), (sx + 0.08, sy - 0.13)], .walnut, 0.012); d.e(sx + 0.08, sy - 0.135, 0.02, 0.02, vc(0xfbf3e0))
    }

    private func paintKitchen(_ d: Pen, _ w: Double, _ Y: Double, _ front: Bool) {
        let ty = Y - 0.22, x0 = w * 0.06, x1 = w * 0.56
        if front {   // 통나무 식탁과 도토리깍정이 그릇
            for x in [x0 + 0.05, x1 - 0.12] { d.r(x, ty + 0.05, 0.07, 0.17, 0.01, vc(0xa9794e)) }
            d.r(x0, ty, x1 - x0, 0.085, 0.04, vc(0xc99a62)); d.r(x0 + 0.02, ty, x1 - x0 - 0.04, 0.02, 0.01, vc(0xe6c79a))
            d.e(x0 + 0.012, ty + 0.042, 0.022, 0.038, vc(0xe6c79a)); d.e(x0 + 0.012, ty + 0.042, 0.01, 0.018, vc(0xc99a62))
            for (i, fx) in seats.enumerated() {
                let x = w * fx + 0.075, k = clink[i], py = ty - (k > 0 && k < 0.3 ? sin(k / 0.3 * .pi) * 0.05 : 0)
                d.e(x, py + 0.004, 0.075, 0.016, vc(0x86cf95))   // 잎사귀 깔개
                d.p([(x - 0.052, py - 0.042), (x + 0.052, py - 0.042), (x + 0.034, py), (x - 0.034, py)], vc(0x8a5c36))
                switch bowls[i] {
                case 1: d.e(x, py - 0.042, 0.05, 0.013, vc(0xf5c26a)); d.l([(x - 0.02, py - 0.046), (x, py - 0.062), (x + 0.02, py - 0.046)], vc(0xf2a6b8), 0.014)
                case 2: d.e(x - 0.02, py - 0.052, 0.024, 0.024, .coral); d.e(x + 0.018, py - 0.055, 0.024, 0.024, vc(0x6f7fd0)); d.e(x, py - 0.07, 0.022, 0.022, .coral)
                case 3: d.e(x, py - 0.05, 0.045, 0.022, vc(0xd9a05a)); d.e(x - 0.012, py - 0.054, 0.008, 0.008, vc(0x8a5c36)); d.e(x + 0.014, py - 0.05, 0.008, 0.008, vc(0x8a5c36))
                default: d.e(x, py - 0.042, 0.05, 0.012, vc(0x6e4a2e))
                }
            }
            return
        }
        // 선반: 열매 바구니와 꿈틀이 병
        let sy = Y * 0.4 + 0.07
        d.r(w * 0.1, sy, w * 0.5, 0.025, 0.01, .beech)
        let bxx = w * 0.22, by = sy - (berryK < 0.4 ? sin(berryK / 0.4 * .pi) * 0.03 : 0)
        d.p([(bxx - 0.09, by - 0.08), (bxx + 0.09, by - 0.08), (bxx + 0.065, by), (bxx - 0.065, by)], vc(0xc99a62)); d.r(bxx - 0.095, by - 0.09, 0.19, 0.025, 0.01, vc(0x8a6238))
        let berries: [(Double, Double, Color)] = [(-0.05, -0.105, .coral), (0.0, -0.115, vc(0x6f7fd0)), (0.05, -0.105, .coral), (-0.025, -0.14, vc(0x6f7fd0)), (0.028, -0.14, .coral)]
        for b in berries { d.e(bxx + b.0, by + b.1, 0.03, 0.03, b.2); d.e(bxx + b.0 - 0.01, by + b.1 - 0.01, 0.008, 0.008, vc(0xffffff, 0.7)) }
        let jx = w * 0.48, out = wormK < 3 ? sin(clamp(wormK / 3, 0, 1) * .pi) : 0
        if out > 0.02 {   // 쏙 나온 애벌레
            let wy = sy - 0.15 - out * 0.12, wig = sin(T * 9) * 0.02
            d.l([(jx, sy - 0.1), (jx + wig, sy - 0.15 - out * 0.06), (jx - wig, wy)], vc(0xf2a6b8), 0.04)
            d.e(jx - wig, wy, 0.028, 0.028, vc(0xf2a6b8)); d.e(jx - wig - 0.01, wy - 0.005, 0.006, 0.008, .ink); d.e(jx - wig + 0.012, wy - 0.005, 0.006, 0.008, .ink)
        }
        d.r(jx - 0.055, sy - 0.14, 0.11, 0.14, 0.03, vc(0xdff1f2, 0.75)); d.r(jx - 0.05, sy - 0.05, 0.1, 0.05, 0.02, vc(0x8a5c36, 0.8))
        if out <= 0.02 { d.l([(jx - 0.02, sy - 0.055), (jx, sy - 0.075), (jx + 0.02, sy - 0.055)], vc(0xf2a6b8), 0.022) }
        d.r(jx - 0.06, sy - 0.16, 0.12, 0.03, 0.012, .sage); d.e(jx - 0.03, sy - 0.1, 0.008, 0.03, vc(0xffffff, 0.6))
        d.r(w * 0.74 - 0.13, Y - 0.64, 0.26, 0.03, 0.015, .walnut); d.e(w * 0.74 - 0.13, Y - 0.625, 0.02, 0.026, vc(0x8a6238))   // 횃대
        // 돌 화덕과 벌레 수프 냄비: 누르면 밥 때
        let x = w * 0.86, wob = potK < 0.6 ? sin(potK * 30) * exp(-potK * 4) * 0.012 : 0
        d.r(x - 0.17, Y - 0.3, 0.34, 0.3, 0.06, vc(0xb9aea0)); d.r(x - 0.19, Y - 0.32, 0.38, 0.045, 0.02, vc(0x9d9488))
        d.r(x - 0.09, Y - 0.2, 0.18, 0.16, 0.06, vc(0x4a3a34))
        let f = 0.8 + 0.2 * sin(T * 9)
        d.p([(x - 0.06, Y - 0.05), (x - 0.02, Y - 0.05 - 0.1 * f), (x + 0.01, Y - 0.07), (x + 0.04, Y - 0.05 - 0.07 * f), (x + 0.06, Y - 0.05)], vc(0xf28a3a)); d.e(x, Y - 0.06, 0.035, 0.02, .mustard)
        d.r(x - 0.125 + wob, Y - 0.45, 0.25, 0.135, 0.045, vc(0x5f8fa8)); d.r(x - 0.145 + wob, Y - 0.455, 0.29, 0.03, 0.014, vc(0x4a7690))
        d.e(x + wob, Y - 0.452, 0.11, 0.02, vc(0xf5c26a))
        let peek = sin(T * 1.3) * 0.5 + 0.5
        d.l([(x - 0.03 + wob, Y - 0.455), (x - 0.03 + wob, Y - 0.475 - peek * 0.02), (x + 0.0 + wob, Y - 0.49 - peek * 0.02)], vc(0xf2a6b8), 0.02)
        for s in [-1.0, 1.0] { d.e(x + s * 0.145 + wob, Y - 0.4, 0.02, 0.028, vc(0x4a7690)) }
    }

    private func paintBath(_ d: Pen, _ w: Double, _ Y: Double, _ front: Bool) {
        let x = w * 0.3, water = vc(0x8fd0e4), wood = vc(0xc99a62)
        if front {   // 통 앞판과 찰랑이는 물, 고무 오리
            d.r(x - 0.26, Y - 0.2, 0.52, 0.2, 0.05, wood)
            for xx in stride(from: -0.2, through: 0.2, by: 0.1) { d.r(x + xx - 0.004, Y - 0.2, 0.008, 0.2, 0, vc(0xa9794e, 0.6)) }
            d.r(x - 0.26, Y - 0.15, 0.52, 0.022, 0, vc(0x7d8a96)); d.r(x - 0.26, Y - 0.06, 0.52, 0.022, 0, vc(0x7d8a96))
            let slosh = tubK < 1 ? sin(tubK * 16) * exp(-tubK * 3) * 0.015 : 0
            d.r(x - 0.23, Y - 0.222 + slosh, 0.46, 0.04, 0.02, vc(0xbfe6f0))
            if foam > 0 { for i in 0..<6 { d.e(x - 0.19 + Double(i) * 0.076, Y - 0.225 + sin(T * 2 + Double(i)) * 0.006, 0.045, 0.03, vc(0xffffff, min(1, foam))) } }
            let dx = x + 0.17, dy = Y - 0.235 + sin(T * 2.1) * 0.008 + slosh
            d.e(dx, dy, 0.045, 0.032, .mustard); d.e(dx + 0.03, dy - 0.035, 0.026, 0.026, .mustard); d.p([(dx + 0.05, dy - 0.04), (dx + 0.08, dy - 0.032), (dx + 0.05, dy - 0.024)], vc(0xf28a3a))
            d.e(dx + 0.036, dy - 0.04, 0.006, 0.006, .ink)
            return
        }
        d.r(x - 0.24, Y - 0.25, 0.48, 0.25, 0.05, vc(0xa9794e)); d.r(x - 0.21, Y - 0.215, 0.42, 0.2, 0.02, water)
        // 잎사귀 물받이: 누르면 빗물이 쏟아진다
        let sy = Y * 0.3, tip = showerK < 2.4 ? 0.2 : 0
        d.l([(0, sy - 0.1), (x - 0.1, sy - 0.03)], vc(0x8a6238), 0.03)
        let lp = d.turned(x - 0.1, sy - 0.03, tip)
        lp.p([(-0.04, -0.03), (0.08, -0.07), (0.2, -0.02), (0.1, 0.05), (-0.02, 0.03)], vc(0x6dbb80)); lp.l([(-0.02, 0), (0.18, -0.02)], vc(0x9bdaa6), 0.012)
        let drip = (T * 0.7).truncatingRemainder(dividingBy: 1)
        if showerK >= 2.4 { d.e(x + 0.08, sy + 0.02 + drip * drip * (Y * 0.5), 0.012, 0.02, vc(0x5fa8dc, 1 - drip)) }
        // 비누와 걸상
        let px = w * 0.67
        d.r(px - 0.08, Y - 0.15, 0.16, 0.03, 0.012, .beech); for s in [-1.0, 1.0] { d.r(px + s * 0.055 - 0.012, Y - 0.13, 0.024, 0.13, 0, vc(0xb58a58)) }
        let sq = soapK < 0.4 ? sin(soapK / 0.4 * .pi) * 0.012 : 0
        d.r(px - 0.055, Y - 0.2 + sq, 0.11, 0.05 - sq, 0.02, vc(0xf2a6b8)); d.e(px - 0.02, Y - 0.185 + sq, 0.02, 0.008, vc(0xffffff, 0.6))
        // 수건걸이: 누르면 통 속 아기를 닦아 준다
        let tx = w * 0.84, sw = towelK < 1.4 ? sin(towelK * 10) * exp(-towelK * 2.5) * 0.4 : 0
        d.r(tx - 0.012, Y - 0.44, 0.024, 0.44, 0.01, .walnut); d.r(tx - 0.06, Y - 0.02, 0.12, 0.02, 0.01, .walnut); d.r(tx - 0.11, Y - 0.44, 0.22, 0.024, 0.012, .walnut)
        let tp = d.turned(tx, Y - 0.43, sw)
        tp.r(-0.085, 0, 0.17, 0.24, 0.02, vc(0x9fd8c8)); tp.r(-0.085, 0.17, 0.17, 0.03, 0, vc(0xfffaf0)); tp.r(-0.085, 0.05, 0.17, 0.02, 0, vc(0xfffaf0, 0.7))
    }

    private func paintStore(_ d: Pen, _ w: Double, _ Y: Double, _ front: Bool) {
        guard !front else { return }
        // 유리병 셋(꿀·잼·씨앗)
        let sx = w * 0.3, sy = Y * 0.38 + 0.08, fills: [Color] = [.mustard, .coral, .sage]
        d.r(sx - 0.18, sy, 0.36, 0.025, 0.01, .beech)
        for i in 0..<3 {
            let x = sx + Double(i - 1) * 0.11, up = jarK[i] < 0.3 ? sin(jarK[i] / 0.3 * .pi) * 0.03 : 0
            d.r(x - 0.04, sy - 0.11 - up, 0.08, 0.11, 0.022, vc(0xdff1f2, 0.8)); d.r(x - 0.034, sy - 0.07 - up, 0.068, 0.066, 0.018, fills[i])
            d.r(x - 0.045, sy - 0.125 - up, 0.09, 0.025, 0.01, .walnut)
        }
        // 도토리 더미: 다람쥐가 주워 올 때마다 늘어난다
        let px = w * 0.22, rowsN = [4, 3, 2]
        var k = 0
        for (row, n) in rowsN.enumerated() {
            for c in 0..<n where k < pile {
                let x = px + (Double(c) - Double(n - 1) / 2) * 0.085, y = Y - 0.045 - Double(row) * 0.068
                let up = k == pile - 1 && pileK < 0.35 ? sin(pileK / 0.35 * .pi) * 0.04 : 0
                Self.acorn(d, x, y - up, 0.05); k += 1
            }
        }
        // 선물 바구니: 누르면 다람쥐가 부엌으로 가져간다
        if basketAway <= 0 {
            let x = w * 0.5, up = basketK < 0.35 ? sin(basketK / 0.35 * .pi) * 0.03 : 0
            Self.basket(d, x, Y - up, 1)
        }
        // 잎사귀 그물침대
        let hx = w * 0.8, sw = (hamK < 2 ? sin(hamK * 7) * exp(-hamK * 1.6) * 0.25 : 0) + sin(T * 1.2) * 0.02
        for s in [-1.0, 1.0] { d.r(hx + s * 0.18 - 0.014, Y - 0.4, 0.028, 0.4, 0.01, .walnut) }
        let hp = d.turned(hx, Y - 0.38, sw)
        hp.p([(-0.18, 0), (-0.1, 0.14), (0, 0.18), (0.1, 0.14), (0.18, 0), (0.1, 0.09), (0, 0.115), (-0.1, 0.09)], vc(0x6dbb80))
        hp.l([(-0.16, 0.02), (0, 0.15), (0.16, 0.02)], vc(0x9bdaa6), 0.012)
    }

    private func paintBranch(_ d: Pen, _ w: Double, _ Y: Double, _ front: Bool) {
        if front {   // 가지 위를 구르는 도토리
            if nutState != 0 { Self.acorn(d.turned(w * nutFx, Y - nutUp - 0.04, nutSpin), 0, 0.04, 0.055) }
            return
        }
        let bark = night(0xa9794e), barkD = night(0x8a5f3c), leaf = night(0x86cf95), leafD = night(0x6dbb80)
        // 굵은 가지와 끝의 잔가지
        d.l([(w + 0.1, Y + 0.03), (w + 0.34, Y - 0.16), (w + 0.5, Y - 0.2)], bark, 0.05); d.l([(w + 0.2, Y - 0.04), (w + 0.3, Y - 0.26)], bark, 0.035)
        for (x, y, r) in [(w + 0.36, Y - 0.2, -0.5), (w + 0.5, Y - 0.22, 0.2), (w + 0.3, Y - 0.3, -1.2), (w + 0.22, Y - 0.16, 0.9)] { d.e(x, y, 0.08, 0.04, leaf, r) }
        d.r(-0.02, Y - 0.015, w + 0.3, slab / m + 0.09, 0.05, bark); d.r(-0.02, Y - 0.015, w + 0.3, 0.03, 0.015, night(0xc4925f))
        for fx in [0.2, 0.47, 0.72] { d.l([(w * fx, Y + 0.05), (w * fx + 0.1, Y + 0.05)], barkD, 0.014) }
        d.e(w * 0.9, Y + 0.06, 0.035, 0.025, barkD)
        // 위에서 드리운 잎
        let n = max(4, Int(w / 0.3))
        for i in 0...n {
            let x = w * Double(i) / Double(n) + (shakeK < 1.3 ? sin(shakeK * 26) * exp(-shakeK * 3) * 0.03 : 0)
            d.e(x, 0.0 + sin(Double(i) * 2.3) * 0.02, w / Double(n) * 0.7, 0.085, i % 2 == 0 ? leafD : leaf)
        }
        // 초롱꽃 종: 누르면 날갯짓 공부
        let bxx = w * 0.18, by = Y * 0.3, sw = bellK < 2 ? sin(bellK * 15) * exp(-bellK * 2) * 0.5 : sin(T * 1.1) * 0.04
        d.l([(bxx, 0.04), (bxx, by - 0.1)], leafD, 0.014)
        let bp = d.turned(bxx, by - 0.1, sw)
        bp.p([(-0.035, 0), (0.035, 0), (0.075, 0.13), (0.04, 0.115), (0, 0.14), (-0.04, 0.115), (-0.075, 0.13)], night(0x8f9fe8)); bp.e(0, 0.01, 0.04, 0.025, leafD)
        let cp = d.turned(bxx, by - 0.08, -sw * 1.4)
        cp.l([(0, 0.08), (0, 0.15)], night(0xf5c93a), 0.012); cp.e(0, 0.16, 0.018, 0.018, night(0xf5c93a))
        // 달린 도토리: 누르면 떨어진다(조금 있으면 다시 열린다)
        for (i, fx) in hangs.enumerated() where hang[i] > 3.5 {
            let s = clamp((hang[i] - 3.5) / 1.5, 0.3, 1), x = w * fx, y = Y * 0.26, sway = sin(T * 1.4 + Double(i) * 2) * 0.06
            let ap = d.turned(x, 0.05, sway)
            ap.l([(0, 0), (0, y - 0.09)], barkD, 0.012); ap.e(0.03, y * 0.4, 0.045, 0.022, leaf, 0.5)
            Self.acorn(ap, 0, y - 0.01, 0.065 * s)
        }
        // 가지 끝의 반딧불이 등
        let lx = w * 0.95, glow = clamp((dark - 0.2) / 0.3, 0, 1)
        d.l([(lx, 0.05), (lx, Y * 0.42)], barkD, 0.01)
        d.r(lx - 0.035, Y * 0.42, 0.07, 0.09, 0.02, vmix(0xdff1f2, 0xffe08a, glow, 0.9)); d.r(lx - 0.04, Y * 0.42 - 0.012, 0.08, 0.022, 0.01, .walnut)
        if glow > 0 { d.e(lx, Y * 0.42 + 0.045, 0.16, 0.16, vc(0xffe08a, 0.22 * glow)); d.e(lx, Y * 0.42 + 0.05, 0.012, 0.012, vc(0xfffbe0)) }
    }

    // MARK: 날아가는 것, 도토리와 바구니

    private static func acorn(_ d: Pen, _ x: Double, _ y: Double, _ s: Double) {
        d.e(x, y, s * 0.72, s * 0.9, vc(0xc98a4a)); d.e(x - s * 0.2, y - s * 0.1, s * 0.16, s * 0.3, vc(0xffffff, 0.3))
        d.dome(x, y - s * 0.3, s * 0.82, s * 0.62, vc(0x8a5c36)); d.r(x - s * 0.08, y - s * 1.1, s * 0.16, s * 0.24, s * 0.06, vc(0x6e4a2e))
    }
    /// 리본 단 바구니(원점은 바닥 가운데)
    private static func basket(_ d: Pen, _ x: Double, _ y: Double, _ s: Double) {
        d.arc(x, y - 0.1 * s, 0.075 * s, vc(0x8a6238), 0.016 * s)
        for q in [-0.035, 0.0, 0.035] { acorn(d, x + q * s, y - 0.115 * s, 0.035 * s) }
        d.p([(x - 0.095 * s, y - 0.1 * s), (x + 0.095 * s, y - 0.1 * s), (x + 0.07 * s, y), (x - 0.07 * s, y)], vc(0xddb987)); d.r(x - 0.1 * s, y - 0.11 * s, 0.2 * s, 0.026 * s, 0.01 * s, vc(0xc99a62))
        for q in [-1.0, 1.0] { d.p([(x, y - 0.05 * s), (x + q * 0.045 * s, y - 0.075 * s), (x + q * 0.045 * s, y - 0.025 * s)], .coral) }
        d.e(x, y - 0.05 * s, 0.014 * s, 0.014 * s, vc(0xb8452f))
    }

    override func paintToss(_ g: GraphicsContext, _ kind: Int) {
        let d = Pen(g: g, k: m)
        switch kind {
        case 0:   // 꿈틀 벌레 한 입
            d.l([(-0.045, 0.01), (-0.015, -0.02), (0.015, 0.01), (0.045, -0.015)], vc(0xf2a6b8), 0.026); d.e(0.048, -0.02, 0.006, 0.006, .ink)
        case 1: d.e(0, 0, 0.034, 0.034, .coral); d.e(-0.01, -0.012, 0.01, 0.01, vc(0xffffff, 0.7)); d.l([(0, -0.03), (0.012, -0.05)], vc(0x5fae7a), 0.01)   // 열매
        case 2: Self.acorn(d, 0, 0.01, 0.045)                                                                                                     // 도토리
        default: d.r(-0.07, -0.05, 0.14, 0.1, 0.02, vc(0x9fd8c8)); d.r(-0.07, 0.015, 0.14, 0.02, 0, vc(0xfffaf0))                                   // 수건
        }
    }

    // MARK: 새와 다람쥐(발밑이 원점, 오른쪽을 본다)

    private func paintBird(_ g0: GraphicsContext, _ v: HView, _ who: Int) {
        if who == baby, inEgg { paintEgg(g0, v); return }
        let coat = coats[who], parent = who < pip, me = dolls[who], c = v.c
        let low = !v.moving && !v.held && (v.pose == .eat || v.pose == .sleep || v.pose == .soak || v.pose == .nap || v.pose == .sit)
        let air = v.held || (v.moving && parent)
        let gape = hungry[who] && !v.asleep, sing = v.act == .ring
        let flap = air || (flaps[who] > 0 && flaps[who] < 0.9) || gape || v.act == .cheer || v.act == .stretch || v.act == .startle
        var g = g0
        if v.act == .hug { g.rotate(by: .radians(me.lean * me.face * 0.16 * min(1, v.actT / 0.25) * min(1, (2.6 - v.actT) / 0.3))) }
        if v.act == .dance { g.rotate(by: .radians(sin(v.actT * 7) * 0.16)) }
        let d = Pen(g: g, k: c), orange = vc(0xf5a03a), body = vc(coat.body), wing = vc(coat.wing)
        let puff = fluff[who] > 0 ? 1 + 0.12 * min(1, fluff[who]) : 1.0
        let by = (low ? -0.5 : -0.68) + (v.asleep ? 0.05 : 0) - (v.moving && !air ? abs(sin(v.t * 14)) * 0.06 : 0)
        // 다리
        if !low, !air {
            let st = v.moving ? sin(v.t * 14) : 0
            for (k, x) in [-0.16, 0.18].enumerated() {
                let up = max(0, k == 0 ? st : -st) * 0.12
                d.l([(x, by + 0.4), (x, -up), (x + 0.16, -up)], orange, 0.07)
            }
        }
        // 꽁지와 먼 쪽 날개
        if parent { d.p([(-0.4, by - 0.12), (-1.08, by - 0.4), (-1.0, by + 0.08)], wing) } else { d.p([(-0.4, by - 0.05), (-0.74, by - 0.26), (-0.68, by + 0.1)], wing) }
        let beat = sin(v.t * 20), wa = flap ? 0.45 + 0.7 * beat : (v.asleep ? -0.1 : -0.25)
        if flap { d.turned(0.12, by - 0.14, -wa).e(0.3, 0.04, 0.38, 0.22, wing) }
        // 몸통
        d.e(0, by, 0.6 * puff, 0.56 * puff * (v.asleep ? 0.9 : 1), body)
        if fluff[who] > 0 { for i in 0..<12 { let a = Double(i) * TAU / 12 + 0.2; d.e(cos(a) * 0.62 * puff, by + sin(a) * 0.58 * puff, 0.1, 0.1, body) } }   // 보송보송
        d.e(0.14, by + 0.1, 0.4, 0.38, vc(coat.belly))
        let nw = d.turned(-0.02, by - 0.12, wa)
        nw.e(-0.3, 0.05, 0.4, 0.24, wing); nw.l([(-0.52, 0.06), (-0.2, 0.1)], vc(0xffffff, 0.3), 0.03)
        // 하는 일
        if case .busy(let n) = v.pose, !v.moving, !v.held {
            switch n {
            case 0:   // 수프 젓기
                let sx = 0.98 + cos(v.t * 5) * 0.08, sy = by - 0.02 + sin(v.t * 5) * 0.04
                d.l([(0.3, by - 0.1), (sx, sy)], vc(0xb58a58), 0.07); d.e(sx, sy + 0.03, 0.1, 0.07, vc(0xb58a58))
            case 1:   // 그림책 읽어 주기
                d.p([(0.4, by - 0.22), (0.92, by - 0.34), (0.92, by + 0.12), (0.4, by + 0.2)], .coral); d.p([(0.45, by - 0.17), (0.87, by - 0.27), (0.87, by + 0.07), (0.45, by + 0.14)], vc(0xfffaf0))
                d.star(0.66, by - 0.06, 0.1, .mustard); d.l([(0.52, by + 0.07), (0.8, by + 0.01)], vc(0x2f3b55, 0.4), 0.02)
            default:  // 씻겨 주기: 거품 솔
                let sx = 0.62 + cos(v.t * 6) * 0.1, sy = by - 0.12 + sin(v.t * 6) * 0.07
                d.r(sx - 0.14, sy - 0.08, 0.28, 0.16, 0.05, .mustard); d.e(sx + 0.1, sy - 0.1, 0.07, 0.07, vc(0xffffff, 0.9)); d.e(sx - 0.02, sy - 0.14, 0.05, 0.05, vc(0xffffff, 0.9))
            }
        }
        // 머리
        let r = parent ? 0.42 : 0.47
        var tilt = 0.0, open = 0.0
        if v.asleep { tilt = 0.28 }
        else if gape { tilt = -0.55 + sin(v.t * 16) * 0.05; open = 0.34 }
        else if sing { tilt = -0.3 + sin(v.t * 9) * 0.07; open = 0.08 + 0.16 * abs(sin(v.t * 10)) }
        else {
            switch v.act {
            case .tilt: tilt = sin(v.actT * 3.4) * 0.4 * min(1, (2.6 - v.actT) / 0.4)
            case .look: tilt = -0.35
            case .munch: tilt = sin(v.actT * 9) * 0.1; open = abs(sin(v.actT * 9)) * 0.14
            case .yawn: tilt = -0.25; open = 0.3 * sin(clamp(v.actT / 1.3, 0, 1) * .pi)
            case .cheer: tilt = -0.2; open = 0.14
            case .startle: open = 0.18
            default: break
            }
            if peep[who] < 0.28 { open = max(open, 0.2) }
        }
        let hp = d.turned((parent ? 0.24 : 0.16) - (v.asleep ? 0.06 : 0), by - (v.asleep ? 0.42 : 0.6), tilt)
        hp.e(0, 0, r, r, body); hp.e(0.08, 0.17, 0.11, 0.07, vc(0xe9667a, 0.4))
        let ex = 0.15, ey = -0.07
        if v.asleep || v.act == .yawn || v.act == .hug || v.act == .munch {
            var e = Path(); e.addArc(center: CGPoint(x: ex * c, y: ey * c), radius: 0.08 * c, startAngle: .radians(0.2), endAngle: .radians(.pi - 0.2), clockwise: false)
            hp.g.stroke(e, with: .color(.ink), style: StrokeStyle(lineWidth: max(1.2, c * 0.04), lineCap: .round))
        } else {
            let k = v.act == .startle ? 1.4 : 1.0
            hp.e(ex, ey, 0.075 * k, 0.092 * k, .ink); hp.e(ex - 0.022, ey - 0.032, 0.026, 0.026, .white)
        }
        let bk = r * 0.8, bl = parent ? 0.36 : 0.28
        hp.p([(bk, -0.1 - open * 0.3), (bk + bl, 0.0 - open), (bk + 0.02, 0.07)], orange)
        if open > 0.04 { hp.p([(bk, 0.0), (bk + bl * 0.8, 0.02 - open * 0.5), (bk + bl * 0.8, 0.06 + open * 0.5), (bk, 0.12)], vc(0xc9503f)) }
        hp.p([(bk, 0.05), (bk + bl * 0.9, 0.06 + open), (bk + 0.02, 0.17)], vc(0xe0862a))
        switch who {
        case mom:   // 머리에 흰 꽃, 속눈썹
            for i in 0..<5 { let a = Double(i) * TAU / 5 - 0.3; hp.e(-0.1 + cos(a) * 0.1, -r * 0.96 + sin(a) * 0.1, 0.075, 0.075, vc(0xfffaf0)) }
            hp.e(-0.1, -r * 0.96, 0.06, 0.06, .mustard)
            if !v.asleep { hp.l([(ex + 0.06, ey - 0.08), (ex + 0.13, ey - 0.15)], .ink, 0.03) }
        case dad:   // 남색 모자와 나비넥타이
            hp.dome(-0.03, -r * 0.5, r * 0.9, r * 0.62, vc(0x2f3b55)); hp.r(-0.02, -r * 0.6, r * 1.2, 0.1, 0.045, vc(0x1f2a4d)); hp.e(-0.03, -r * 1.1, 0.045, 0.04, .mustard)
            for q in [-1.0, 1.0] { d.p([(0.4, by - 0.14), (0.4 + q * 0.17, by - 0.25), (0.4 + q * 0.17, by - 0.03)], .coral) }
            d.e(0.4, by - 0.14, 0.05, 0.05, vc(0xb8452f))
        case pip:   // 빨간 리본
            for q in [-1.0, 1.0] { hp.p([(-0.04, -r * 0.98), (-0.04 + q * 0.24, -r * 0.98 - 0.15), (-0.04 + q * 0.24, -r * 0.98 + 0.12)], .coral) }
            hp.e(-0.04, -r * 0.98, 0.06, 0.06, vc(0xb8452f))
        case bo:    // 삐죽 솟은 머리털
            let tufts: [(Double, Double)] = [(-0.18, -0.2), (-0.02, -0.3), (0.14, -0.2)]
            for q in tufts { hp.l([(q.0 * 0.4, -r * 0.9), (q.0, -r * 0.9 + q.1)], wing, 0.08) }
        default:    // 알껍데기 모자
            let pts: [(Double, Double)] = [(-0.86, -0.5), (-0.7, -0.86), (-0.36, -1.06), (0, -1.12), (0.36, -1.06), (0.7, -0.86), (0.86, -0.5), (0.55, -0.7), (0.28, -0.46), (0, -0.7), (-0.28, -0.46), (-0.55, -0.7)]
            hp.p(pts.map { ($0.0 * r, $0.1 * r) }, vc(0xfffaf0)); hp.e(-0.14, -r * 0.88, 0.03, 0.03, vc(0xa9d4f0)); hp.e(0.12, -r * 0.82, 0.026, 0.026, vc(0xf2a6b8))
        }
        if foam > 0, low, v.pose == .soak { for (x, y, s) in [(-0.16, -0.92, 0.16), (0.04, -1.06, 0.2), (0.22, -0.9, 0.14)] { hp.e(x * r * 2, y * r, s, s, vc(0xffffff, 0.95)) } }   // 거품 모자
    }

    /// 알 속의 막내: 두드릴수록 금이 가고 흔들린다. 딴 데 놓이면 작은 발로 뒤뚱뒤뚱 돌아간다
    private func paintEgg(_ g0: GraphicsContext, _ v: HView) {
        var g = g0
        let wob = eggK < 1.4 ? sin(eggK * 24) * exp(-eggK * 2.4) * (0.14 + 0.1 * Double(crack)) : sin(v.t * 1.5) * 0.03
        g.rotate(by: .radians(wob + (v.moving ? sin(v.t * 12) * 0.12 : 0)))
        let d = Pen(g: g, k: v.c * 1.3)
        if v.moving { for x in [-0.18, 0.18] { d.l([(x, -0.1), (x, 0.0), (x + 0.14, 0.0)], vc(0xf5a03a), 0.07) } }
        d.e(0, -0.76, 0.6, 0.76, vc(0xfffaf0))
        for (x, y, s, c) in [(-0.22, -1.0, 0.08, 0xa9d4f0), (0.24, -0.62, 0.1, 0xf2a6b8), (-0.14, -0.38, 0.07, 0xfbd08a), (0.1, -1.2, 0.06, 0xb9e3c8)] as [(Double, Double, Double, UInt32)] { d.e(x, y, s, s, vc(c)) }
        let ink = vc(0x2f3b55, 0.7)
        if crack >= 1 { d.l([(-0.34, -0.86), (-0.14, -0.98), (0.02, -0.82), (0.2, -0.96)], ink, 0.04) }
        if crack >= 2 {
            d.l([(0.2, -0.96), (0.38, -0.8), (0.52, -0.9)], ink, 0.04); d.l([(-0.34, -0.86), (-0.5, -0.74)], ink, 0.04); d.l([(0.02, -0.82), (0.0, -0.64)], ink, 0.035)
            d.p([(-0.02, -0.9), (0.12, -0.84), (-0.02, -0.78)], vc(0xf5a03a))   // 삐죽 나온 부리
        }
    }

    private func paintSquirrel(_ g: GraphicsContext, _ v: HView) {
        let c = v.c, d = Pen(g: g, k: c), fur = vc(0xc47a3e), dk = vc(0xa5612c), belly = vc(0xfbe9cf)
        func shutEye(_ p: Pen, _ x: Double, _ y: Double) {
            var e = Path(); e.addArc(center: CGPoint(x: x * c, y: y * c), radius: 0.08 * c, startAngle: .radians(0.2), endAngle: .radians(.pi - 0.2), clockwise: false)
            p.g.stroke(e, with: .color(.ink), style: StrokeStyle(lineWidth: 1.4, lineCap: .round))
        }
        if v.asleep {   // 꼬리를 이불 삼아 동그랗게 말고 잔다
            d.e(0, -0.36, 0.74, 0.38, fur); d.e(0.52, -0.5, 0.36, 0.32, fur)
            d.p([(0.42, -0.74), (0.5, -1.0), (0.64, -0.76)], fur); shutEye(d, 0.6, -0.5); d.e(0.86, -0.44, 0.05, 0.04, .ink)
            d.e(-0.2, -0.5, 0.62, 0.3, dk, -0.25); d.e(-0.24, -0.54, 0.4, 0.15, vc(0xdc9a5a), -0.25)
            return
        }
        let run = v.moving ? abs(sin(v.t * 12)) : 0, munch = v.act == .munch
        let wag = v.act == .tilt ? sin(v.actT * 10) * 0.3 : sin(v.t * 1.8) * 0.05
        let tp = d.turned(-0.36, -0.2, wag - (v.moving ? 0.45 : 0))   // 복슬복슬한 꼬리
        tp.e(-0.28, -0.6, 0.38, 0.74, dk, -0.25); tp.e(-0.22, -0.7, 0.2, 0.48, vc(0xdc9a5a), -0.25); tp.e(-0.02, -1.26, 0.3, 0.26, dk)
        d.e(0.14, -0.06 - run * 0.1, 0.26, 0.09, dk); d.e(-0.2, -0.06 - (1 - run) * (v.moving ? 0.1 : 0), 0.22, 0.09, dk)
        d.e(0, -0.58 - run * 0.05, 0.44, 0.56, fur); d.e(0.12, -0.5 - run * 0.05, 0.26, 0.38, belly)
        let tilt = v.act == .tilt ? sin(v.actT * 3.4) * 0.3 : (v.act == .look ? -0.3 : (munch ? sin(v.actT * 9) * 0.08 : 0))
        let hp = d.turned(0.16, -1.2 - run * 0.05, tilt)
        hp.p([(-0.24, -0.2), (-0.16, -0.62), (0.02, -0.3)], fur); hp.p([(0.02, -0.26), (0.14, -0.6), (0.26, -0.24)], dk)
        hp.e(0, 0, 0.42, 0.36, fur); hp.e(0.2, 0.1, 0.25, 0.19, belly); hp.e(0.43, 0.03, 0.06, 0.05, .ink)
        if munch { hp.e(0.12, 0.16, 0.14 + 0.03 * sin(v.actT * 9), 0.12, belly) }
        if v.act == .hug { shutEye(hp, 0.1, -0.08) } else { let k = v.act == .startle ? 1.4 : 1.0; hp.e(0.1, -0.08, 0.07 * k, 0.085 * k, .ink); hp.e(0.08, -0.11, 0.024, 0.024, .white) }
        // 앞발과 든 것
        let hy = munch ? -0.96 : -0.66
        d.l([(0.2, -0.74), (0.48, hy + 0.04)], fur, 0.14)
        if sqHold == 2 { Self.basket(Pen(g: d.g, k: m), 0.62 * c / m, -0.5 * c / m, 0.75) }
        else if sqHold == 1 || munch { Self.acorn(d, 0.56, hy, 0.2) }
    }

    // MARK: 마을에 놓이는 그림(문 앞의 식구들. 100×100 칸, 땅은 y≈86)

    static func icon(_ g: GraphicsContext, _ t: Double) {
        func bird(_ x: Double, _ y: Double, _ s: Double, _ face: Double, _ body: UInt32, _ belly: UInt32, _ wing: UInt32, flap: Double) {
            var q = g; q.translateBy(x: x, y: y); q.scaleBy(x: face, y: 1)
            let d = Pen(g: q, k: s)
            for lx in [-0.16, 0.18] { d.l([(lx, -0.3), (lx, 0), (lx + 0.16, 0)], vc(0xf5a03a), 0.07) }
            d.p([(-0.4, -0.78), (-0.95, -1.0), (-0.9, -0.6)], vc(wing))
            d.e(0, -0.68, 0.6, 0.56, vc(body)); d.e(0.14, -0.58, 0.4, 0.38, vc(belly))
            d.turned(-0.02, -0.8, flap).e(-0.3, 0.05, 0.4, 0.24, vc(wing))
            d.e(0.2, -1.28, 0.44, 0.44, vc(body)); d.e(0.35, -1.35, 0.075, 0.09, .ink); d.e(0.28, -1.1, 0.1, 0.06, vc(0xe9667a, 0.4))
            d.p([(0.55, -1.38), (0.92, -1.26), (0.57, -1.14)], vc(0xf5a03a))
        }
        let d = Pen(g: g, k: 1)
        // 엄마 새(머리에 흰 꽃)
        let b = abs(sin(t * 2.2)) * 2
        d.e(15, 89, 11, 2.4, vc(0x2f3b55, 0.12))
        bird(15, 88 - b, 11, 1, 0xe07a63, 0xfbe6d2, 0xc45f4c, flap: -0.25 + abs(sin(t * 2.2)) * 0.5)
        for i in 0..<5 { let a = Double(i) * TAU / 5; d.e(16 + cos(a) * 1.3, 69 - b + sin(a) * 1.3, 1.1, 1.1, vc(0xfffaf0)) }
        d.e(16, 69 - b, 0.8, 0.8, .mustard)
        // 폴짝거리는 막내(알껍데기 모자)
        let h = abs(sin(t * 2.6 + 1)) * 6
        d.e(84, 89, 8, 1.8, vc(0x2f3b55, 0.12))
        bird(84, 88 - h, 8, -1, 0xf7d35c, 0xfff3bf, 0xe8b93a, flap: 0.3 + sin(t * 16) * 0.6)
        d.p([(77.6, 75.6 - h), (79, 72.6 - h), (82.4, 71 - h), (85.8, 72.6 - h), (87.2, 75.6 - h), (84.6, 74.2 - h), (82.4, 76 - h), (80.2, 74.2 - h)], vc(0xfffaf0))
        // 문 위를 맴도는 아빠 새
        let gx = 50 + sin(t * 0.9) * 16, gy = 30 + cos(t * 1.8) * 4, f = sin(t * 9) * 5
        d.e(gx, gy, 5.4, 3.6, vc(0x4f8fd0)); d.e(gx + 4.4, gy - 2.2, 3, 3, vc(0x4f8fd0)); d.p([(gx - 4, gy - 1), (gx - 9, gy - 3), (gx - 8, gy + 1)], vc(0x3b70ad))
        d.p([(gx - 3, gy - 1), (gx + 2, gy - 1), (gx - 2, gy - 7 - f)], vc(0x3b70ad)); d.p([(gx + 6.8, gy - 2.8), (gx + 10, gy - 2), (gx + 6.8, gy - 1.2)], vc(0xf5a03a))
        d.e(gx + 5.2, gy - 2.8, 0.6, 0.7, .ink); d.dome(gx + 4.2, gy - 3.6, 3, 2.2, vc(0x2f3b55))
    }
}
