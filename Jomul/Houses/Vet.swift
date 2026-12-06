import SwiftUI

// 동물 병원 — "돌봄 마을"의 건물 놀이.
// 수의사 선생님·간호사·붕대 감은 강아지·감기 걸린 고양이·깁스한 토끼·앵무새가 아침·낮·저녁·밤을 산다.
// 환자는 진찰을 받으면 웃고(1), 약을 먹으면 붕대·얼음주머니·깁스를 벗는다(2). 아침이 오면 새 하루가 시작된다.
// 방: 0 옥상 햇볕 마당, 1 진찰실, 2 입원실, 3 약 짓는 방, 4 목욕 방, 5 대기실과 부엌
// 확인용: JOMUL_PLAY=vet, JOMUL_HOUSE=0…3(때), JOMUL_HOUSE_STORY=desk|meal|ouch|party|steth|brew|shower|dryer|duck|tank|xray|treat|lantern|lull|tuck|ball|carrot|pot|bowl|listen|snack|mimic|jig|pals|chase|roof

extension Play {
    static let vet = Play(id: "vet", name: "동물 병원", hint: "아픈 동물 친구들을 돌보는 병원을 들여다봐요.",
                          make: { VetModel() }, icon: VetModel.icon)
}

final class VetModel: HouseModel {
    // 등장인물과 방 번호
    private let doc = 0, nurse = 1, dog = 2, cat = 3, rabbit = 4, parrot = 5
    private let roof = 0, exam = 1, ward = 2, pharm = 3, bath = 4, lobby = 5
    private let patients = [2, 3, 4]
    private let beds = [0.2, 0.5, 0.8], bedside = [0.35, 0.65, 0.66], bowlX = [0.58, 0.69, 0.8], benchX = [0.2, 0.31, 0.42]

    // 환자의 상태(0 아픔, 1 진찰받고 기운 남, 2 다 나음)와 몸에 남은 시간들
    private var care = [Int](repeating: 0, count: 6)
    private var cureK = [Double](repeating: 9, count: 6), fluff = [Double](repeating: 0, count: 6)
    private var sunT = [Double](repeating: 0, count: 6), stroll = [Double](repeating: 2, count: 6)
    // 물건들(숫자는 누른 뒤 지난 시간. 9는 가만히 있는 상태)
    private var pending: Int?, pendT = 0.0, beatK = 9.0, stethDir = 1.0
    private var deskK = 9.0, stethK = 9.0, xrayK = 9.0, xrayOf = -1, jarK = 9.0
    private var mobileK = 9.0, mobA = 0.0, tuckK = [9.0, 9.0, 9.0], roundIn = 0.0
    private var bottleK = [9.0, 9.0, 9.0], mixK = 9.0, brew = 0, scaleK = 9.0
    private var showerT = 0.0, dryerK = 9.0, duckK = 9.0, towelK = 9.0, acc = 0.0
    private var tankK = 9.0, mealK = 9.0, potK = 9.0, bowls = [0, 0, 0], clink = [9.0, 9.0, 9.0], eating = false
    private var carrot = 0.0, carrotTo = 0.0, parasol = 1.0, parasolTo = 1.0, lineK = 9.0, ballK = 9.0, signK = 9.0
    private var ouchK = 9.0, ouchCool = 0.0, partyIn = 0.0, dancing = false

    // MARK: 등장인물·방·하루

    override func build() {
        let white = vc(0xfbf9f2), hair = vc(0x8a5c36), dark = vc(0x4a3428)
        cast = [
            // 수의사 선생님: 흰 가운에 청록 진료복, 목에 건 청진기, 동그란 안경, 올림머리
            .person(tall: 0.44, voice: 196, HLook(
                robe: 0xfbf9f2,
                trim: { g, h in
                    g.fill(hpoly([(-h * 0.1, -h * 0.58), (0, -h * 0.34), (h * 0.1, -h * 0.58)]), with: .color(.sage))
                    g.fill(hbox(-h * 0.25, -h * 0.05, h * 0.5, h * 0.05), with: .color(.sage))
                    var tube = Path()
                    tube.move(to: CGPoint(x: -h * 0.07, y: -h * 0.5)); tube.addQuadCurve(to: CGPoint(x: h * 0.07, y: -h * 0.5), control: CGPoint(x: 0, y: -h * 0.12))
                    g.stroke(tube, with: .color(vc(0x5a6a7a)), style: StrokeStyle(lineWidth: h * 0.025, lineCap: .round))
                    g.fill(ellipsePath(0, -h * 0.3, h * 0.04, h * 0.04), with: .color(.mustard))
                    g.fill(hbox(h * 0.07, -h * 0.2, h * 0.09, h * 0.08, 2), with: .color(vc(0xe3e8ec)))
                    g.fill(hbox(h * 0.1, -h * 0.24, h * 0.02, h * 0.07, 1), with: .color(.coral))
                },
                back: { g, r in
                    g.fill(ellipsePath(0, -r * 0.12, r * 1.1, r * 1.06), with: .color(hair))
                    g.fill(ellipsePath(0, -r * 1.2, r * 0.44, r * 0.4), with: .color(hair))
                },
                top: { g, r in
                    var c = g; c.clip(to: ellipsePath(0, 0, r, r))
                    c.fill(ellipsePath(-r * 0.3, -r * 0.95, r * 1.0, r * 0.52), with: .color(hair))
                },
                face: { g, r in
                    for s in [-1.0, 1.0] { g.stroke(ellipsePath(s * r * 0.38, r * 0.04, r * 0.25, r * 0.25), with: .color(vc(0x2f3b55)), lineWidth: max(1, r * 0.08)) }
                    g.stroke(hseg(-r * 0.13, r * 0.02, r * 0.13, r * 0.02), with: .color(vc(0x2f3b55)), lineWidth: max(1, r * 0.08))
                })),
            // 간호사: 분홍 옷에 흰 앞치마, 하트 달린 흰 모자, 단발머리
            .person(tall: 0.4, voice: 392, HLook(
                robe: 0xf08fa8,
                trim: { g, h in
                    g.fill(hbox(-h * 0.12, -h * 0.44, h * 0.24, h * 0.44, h * 0.05), with: .color(white))
                    g.fill(hbox(-h * 0.25, -h * 0.05, h * 0.5, h * 0.05), with: .color(vc(0xd96f8c)))
                    VetModel.heart(Pen(g: g, k: h), 0, -h * 0.3 / h, 0.045, .coral)
                },
                back: { g, r in g.fill(hbox(-r * 1.12, -r * 0.9, r * 2.24, r * 1.9, r * 0.7), with: .color(dark)) },
                top: { g, r in
                    var c = g; c.clip(to: ellipsePath(0, 0, r, r))
                    c.fill(ellipsePath(0, -r * 0.92, r * 1.1, r * 0.5), with: .color(dark))
                },
                hat: { g, r in
                    g.fill(hpoly([(-r * 0.8, -r * 0.66), (-r * 0.62, -r * 1.36), (r * 0.62, -r * 1.36), (r * 0.8, -r * 0.66)]), with: .color(white))
                    g.fill(hbox(-r * 0.82, -r * 0.8, r * 1.64, r * 0.18, r * 0.06), with: .color(vc(0xe3e8ec)))
                    VetModel.heart(Pen(g: g, k: r), 0, -1.08, 0.17, .coral)
                })),
            // 환자들: 강아지·고양이·토끼. 그리고 병원에 사는 앵무새
            .animal(size: 0.17, speed: 1.2, say: { S.boing(330, 0.5); DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) { S.boing(294, 0.5) } },
                    paint: { [unowned self] g, v in pet(g, v, dog) }),
            .animal(size: 0.15, speed: 1.1, say: { S.mew() }, paint: { [unowned self] g, v in pet(g, v, cat) }),
            .animal(size: 0.15, speed: 1.3, say: { S.animal(0) }, paint: { [unowned self] g, v in pet(g, v, rabbit) }),
            .animal(size: 0.11, speed: 1.7, flies: true, say: { [unowned self] in ouch() }, paint: { [unowned self] g, v in bird(g, v) }),
        ]
        rooms = [
            // 0 옥상 햇볕 마당: 벽 없이 하늘이 보인다. 올려놓으면 산책하고, 긴 의자에 놓으면 일광욕
            HRoom(wall: nil, shade: nil, walk: 0.1...0.9,
                  spots: [HSpot(0.3, .nap, lift: 0.16, only: [doc, nurse, dog, cat, rabbit]), HSpot(0.92, lift: 0.62, only: [parrot])]),
            // 1 진찰실: 진찰대(환자), 선생님 자리, 밤에 조는 의자
            HRoom(wall: 0xcfe8e0, lamp: 0.27, lampTint: .sage,
                  spots: [HSpot(0.52, lift: 0.3, only: patients), HSpot(0.78, .busy(0)), HSpot(0.92, .nap)]),
            // 2 입원실: 작은 침대 셋
            HRoom(wall: 0xdcd6ee, window: 0.5, lamp: 0.68, lampTint: .plum, spots: beds.map { HSpot($0, .sleep, lift: 0.22, only: patients) }),
            // 3 약 짓는 방
            HRoom(wall: 0xf6e3c0, lamp: 0.76, lampTint: .mustard, spots: [HSpot(0.64, .busy(1)), HSpot(0.9, .nap)]),
            // 4 목욕·털 손질 방
            HRoom(wall: 0xcfe3ef, lamp: 0.58, lampTint: .sky, spots: [HSpot(0.3, .soak, lift: 0.26, only: patients), HSpot(0.58, .busy(3))]),
            // 5 대기실(왼쪽)과 부엌(오른쪽)
            HRoom(wall: 0xf7dccd, lamp: 0.8, lampTint: .coral,
                  spots: benchX.map { HSpot($0, .sit, lift: 0.17, only: patients) }
                    + [HSpot(0.57, lift: 0.56, only: [parrot]), HSpot(0.57, .sleep, lift: 0.56, only: [parrot]), HSpot(0.89, .busy(2))]),
        ]
        // 세로: 옥상과 1층은 넓게. 가로: 왼쪽 위가 옥상 테라스
        layTall = HLayout(grid: [[0, 0], [1, 2], [3, 4], [5, 5]], shaft: 1, top: 0.2, bottom: 0.92)
        layWide = HLayout(grid: [[0, 1, 2], [3, 4, 5]], shaft: 1, side: 0.1, top: 0.27, bottom: 0.9)
        plan = [
            // 아침: 환자들이 대기실 의자에서 차례를 기다리고, 간호사는 아침밥을 끓인다
            [.spot(exam, 1), .spot(lobby, 5), .spot(lobby, 0), .spot(lobby, 1), .spot(lobby, 2), .spot(lobby, 3)],
            // 낮: 강아지는 진찰대에, 간호사는 약을 짓고, 고양이는 옥상에서 일광욕, 토끼는 옥상 산책
            [.spot(exam, 1), .spot(pharm, 0), .spot(exam, 0), .spot(roof, 0), .at(roof, 0.7), .spot(roof, 1)],
            // 저녁: 강아지 목욕, 고양이는 어항 구경, 토끼는 먼저 눕고 선생님이 곁에서 살핀다
            [.at(ward, 0.65, .busy(0)), .spot(bath, 1), .spot(bath, 0), .spot(lobby, 1), .spot(ward, 2), .spot(lobby, 3)],
            // 밤: 환자들은 침대에, 선생님과 간호사는 의자에서 꾸벅(곧 간호사가 등불을 들고 한 바퀴 돈다)
            [.spot(exam, 2), .spot(pharm, 1), .spot(ward, 0), .spot(ward, 1), .spot(ward, 2), .spot(lobby, 4)],
        ]
        pairs = [
            HPair(doc, nurse, snug: 0.36) { [unowned self] a, b in dance(a, b, [5, 7, 9, 7, 8, 7, 5]) },   // 선생님과 간호사: 오늘도 수고했어요 춤
            HPair(parrot, nil) { [unowned self] a, b in mimic(a, b) },                                     // 앵무새와 누구든: 말을 따라 한다
            HPair(doc, nil) { [unowned self] a, b in dolls[a].face = dolls[b].x >= dolls[a].x ? 1 : -1; listen(b) },   // 선생님과 환자: 청진기로 두근두근
            HPair(nurse, nil) { [unowned self] a, b in give(a, b, 0) { [unowned self] in fed(b) } },       // 간호사와 환자: 뼈다귀 과자
            HPair(dog, cat) { [unowned self] a, b in                                                       // 강아지와 고양이: 꼬리 치면 깜짝, 그러고는 친구
                play(a, .tilt); say(a); play(b, .startle); hop(b)
                let p = above(b); DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) { [weak self] in self?.hearts(p.x, p.y, 2); S.mew() }
            },
            HPair(rabbit, nil) { [unowned self] a, b in                                                    // 토끼와 친구: 코를 비빈다
                play(a, .tilt); play(b, .tilt); say(a)
                let p = above(a), q = above(b); hearts((p.x + q.x) / 2, min(p.y, q.y), 3)
            },
        ]
    }

    override func phaseChanged() {
        if phase == 0 { care = [Int](repeating: 0, count: 6); bowls = [0, 0, 0]; carrotTo = 0 }   // 새 하루
        showerT = 0; eating = false; dancing = false; pending = nil; partyIn = 0
        roundIn = phase == 3 ? 5 : 0
    }
    override var busyNow: Bool { showerT > 0 || pending != nil || roundIn > 0 || partyIn > 0 }

    // MARK: 이야기

    /// 선생님이 청진기를 대 본다: 두근두근, 하트. 아팠던 환자는 기운이 난다
    private func listen(_ p: Int) {
        guard cast[p].isPerson == false else { hug(doc, p); return }
        beatK = 0; stethDir = dolls[p].x >= dolls[doc].x ? 1 : -1
        dolls[doc].face = stethDir
        if dolls[doc].held == nil { dolls[doc].prop = 6 }
        play(doc, .look); hop(p); play(p, .tilt); dolls[p].awake = 5
        for t in [0.0, 0.18, 0.7, 0.88] { DispatchQueue.main.asyncAfter(deadline: .now() + t) { S.drum(t.truncatingRemainder(dividingBy: 0.7) < 0.1 ? 110 : 92, 0.5) } }
        let q = above(p); hearts(q.x, q.y, 3)
        if care[p] == 0 { care[p] = 1; cureK[p] = 0 }
        Haptic.buzz(6)
    }

    /// 접수 종: 환자들이 진찰실에 줄을 서고, 선생님이 한 명씩 진찰대에 올려 본다
    private func ringDesk() {
        deskK = 0; S.bell(1568, 0.5); Haptic.buzz(8)
        let p = at(lobby, 0.06, up: 0.5); tune(p.x + m * 0.1, p.y, 2)
        guard !telling("checkup") else { return }
        pending = nil
        begin(HTale(id: "checkup", room: exam,
                    places: [doc: .spot(exam, 1), dog: .spot(exam, 0), cat: .at(exam, 0.26), rabbit: .at(exam, 0.1)],
                    pace: 1.25, sleepy: true, beats: [
            HBeat(.gathered(11)) { [unowned self] in see(dog) },
            HBeat(.after(2.6)) { [unowned self] in move(dog, .at(exam, 0.1)); move(rabbit, .at(exam, 0.26)); move(cat, .spot(exam, 0)) },
            HBeat(.there(cat, 5)) { [unowned self] in see(cat) },
            HBeat(.after(2.6)) { [unowned self] in move(cat, .at(exam, 0.1)); move(dog, .at(exam, 0.26)); move(rabbit, .spot(exam, 0)) },
            HBeat(.there(rabbit, 5)) { [unowned self] in see(rabbit) },
            HBeat(.after(2.6)) { [unowned self] in    // 모두 참 잘했어요
                for i in present(exam) { hop(i, delay: Double(i) * 0.07); play(i, cast[i].isPerson ? .cheer : .tilt) }
                let q = at(exam, 0.5, up: 0.7); stars(q.x, q.y, 6)
                notes([PENTA[5], PENTA[7], PENTA[9]], gap: 0.1) { S.glass($0, 0.45) }; Haptic.buzz(6)
            },
            HBeat(.after(2)) {},
        ]))
    }
    private func see(_ p: Int) {
        guard here(doc, exam), here(p, exam), dolls[p].goal.spot == 0 else { return }
        stethK = 0; listen(p)
    }

    /// 청진기: 선생님이 진찰실로 오고, 진찰대가 비어 있으면 아픈 환자 하나가 올라온다
    private func tapSteth() {
        stethK = 0; S.pluck(PENTA[4], 0.4); Haptic.buzz(5)
        guard tale == nil else { return }
        let onTable = patients.first { dolls[$0].goal.room == exam && dolls[$0].goal.spot == 0 && dolls[$0].held == nil }
        guard let p = onTable ?? patients.first(where: { care[$0] < 2 && free($0) && !isAsleep($0) }) ?? patients.first(where: { free($0) && !isAsleep($0) }) else { return }
        if onTable == nil { send(p, .spot(exam, 0), stay: 10, pace: 1.4) } else { stay(p, 10) }
        if dolls[doc].goal.room == exam, dolls[doc].goal.spot == 1, dolls[doc].held == nil { stay(doc, 9) }
        else { send(doc, .spot(exam, 1), stay: 9, pace: 1.4) }
        pending = p; pendT = 0
    }

    /// 사진 상자(뱃속 사진): 진찰대의 환자가 뭘 먹었나 비춰 본다. 비어 있으면 토끼가 깡충깡충 온다
    private func tapXray() {
        xrayK = 0; S.click(true); S.glass(PENTA[8], 0.4); Haptic.buzz(5)
        if let p = patients.first(where: { here($0, exam) && dolls[$0].goal.spot == 0 }) {
            xrayOf = p - dog; hop(p); play(p, .tilt); stay(p, 5)
            if here(doc, exam) { play(doc, .look) }
            return
        }
        xrayOf = -1
        guard !isAsleep(rabbit) else { return }
        send(rabbit, .spot(exam, 0), stay: 6, pace: 1.5, then: { [unowned self] in
            xrayK = 0; xrayOf = 2; hop(rabbit); play(rabbit, .tilt); say(rabbit); S.glass(PENTA[9], 0.4)
            if here(doc, exam) { play(doc, .look); hop(doc, delay: 0.2) }
        })
    }

    /// 과자 단지: 진찰실에 있는 환자에게 뼈다귀 과자. 아무도 없으면 앵무새가 냉큼 날아온다
    private func tapJar() {
        jarK = 0; S.glass(PENTA[6], 0.45); Haptic.buzz(5)
        let from = at(exam, 0.86, up: 0.62)
        if let p = patients.first(where: { here($0, exam) && !isAsleep($0) }) {
            toss(0, from: from, toDoll: p) { [unowned self] in fed(p) }
            stay(p, 4.5)
        } else {
            send(parrot, .at(exam, 0.86, lift: 0.5), stay: 4.5, pace: 1.3, then: { [unowned self] in
                toss(2, from: from, toDoll: parrot, dur: 0.35) { [unowned self] in fed(parrot) }
            })
        }
    }
    private func fed(_ i: Int) {
        hop(i); play(i, .munch); Haptic.buzz(4)
        let p = above(i); hearts(p.x, p.y, 1)
    }

    /// 약병: 간호사가 와서 약을 짓고, 아픈 환자에게 가져다 먹인다. 먹으면 다 낫는다
    private func tapBottle(_ k: Int) {
        bottleK[k] = 0; S.glass(PENTA[4 + k * 2], 0.5); Haptic.buzz(5)
        let p = at(pharm, 0.2 + 0.14 * Double(k), up: 0.74); bubble(p.x, p.y)
        guard dolls[nurse].prop != 1 else { return }                                        // 벌써 약을 들고 가는 중
        if dolls[nurse].errand > 0, dolls[nurse].goal.room == pharm, dolls[nurse].goal.spot == 0 { brew = k; return }   // 짓는 중이면 색만 바꾼다
        brew = k
        send(nurse, .spot(pharm, 0), stay: 2.8, pace: 1.3, then: { [unowned self] in
            mixK = 0; hop(nurse)
            notes([0, 1, 2, 3, 4, 5], gap: 0.4) { _ in S.knock(.stone, 0.25) }
        }, done: { [unowned self] in deliver() })
    }
    private func deliver() {
        guard let p = patients.first(where: { care[$0] < 2 && dolls[$0].held == nil }) ?? patients.first(where: { dolls[$0].held == nil }) else { return }
        let g = dolls[p].goal, k = rooms[g.room].walk, off = m * 0.36 / max(1, Double(rect(g.room).width))
        let fx = clamp(g.fx + (g.fx > 0.55 ? -off : off), k.lowerBound, k.upperBound)
        if send(nurse, .at(g.room, fx), stay: 3.2, pace: 1.25, then: { [unowned self] in
            dolls[nurse].prop = 0; hop(nurse); S.pop()
            toss(1, from: (dolls[nurse].x, dolls[nurse].y - height(nurse) * 0.7), toDoll: p, dur: 0.5, spin: 0) { [unowned self] in cure(p) }
        }) { dolls[nurse].prop = 1; S.glass(PENTA[7], 0.4) }
    }
    /// 약을 꿀꺽: 붕대·얼음주머니·깁스가 날아가고 다 나았다. 셋 다 나으면 옥상에서 잔치
    private func cure(_ p: Int) {
        dolls[p].awake = 6; hop(p); play(p, .munch); Haptic.buzz(7)
        let q = above(p); hearts(q.x, q.y, 2)
        guard care[p] < 2 else { return }
        care[p] = 2; cureK[p] = 0
        stars(q.x, q.y + m * 0.1, 7); say(p)
        notes([PENTA[5], PENTA[7], PENTA[8], PENTA[9]], gap: 0.09) { S.glass($0, 0.5) }
        toss(4, from: (q.x, q.y + m * 0.12), to: (q.x + m * 0.5, q.y - m * 0.2), dur: 0.9, spin: 5)
        if patients.allSatisfy({ care[$0] == 2 }), phase != 3 { partyIn = 2.4 }
    }

    /// 다 나았다 잔치: 온 식구가 옥상에 올라가 춤춘다
    private func party() {
        guard tale == nil else { return }
        begin(HTale(id: "party", room: roof,
                    places: [doc: .at(roof, 0.14), dog: .at(roof, 0.38), cat: .at(roof, 0.56), rabbit: .at(roof, 0.7), nurse: .at(roof, 0.84), parrot: .spot(roof, 1)],
                    pace: 1.4, beats: [
            HBeat(.gathered(12)) { [unowned self] in
                dancing = true; signK = 0
                notes([5, 7, 9, 7, 8, 9, 8, 7, 5, 7, 9, 9].map { PENTA[$0] }, gap: 0.26) { S.pluck($0, 0.45) }
                confetti()
            },
            HBeat(.after(3.3)) { [unowned self] in confetti(); notes([PENTA[9], PENTA[8], PENTA[9]], gap: 0.12) { S.glass($0, 0.45) } },
            HBeat(.after(2.2)) { [unowned self] in    // 만세
                dancing = false
                for i in present(roof) { hop(i, delay: Double(i) * 0.06); play(i, cast[i].isPerson ? .cheer : .tilt) }
                for p in patients where here(p, roof) { let q = above(p); hearts(q.x, q.y, 2) }
                S.bell(1568, 0.5); Haptic.buzz(8)
            },
            HBeat(.after(2.2)) {},
        ]))
    }
    private func confetti() {
        for k in 0..<8 { let p = at(roof, 0.1 + 0.1 * Double(k), up: 0.75); stars(p.x, p.y, 2) }
        let p = at(roof, 0.5, up: 0.5); tune(p.x, p.y, 3)
    }

    /// 밥 종: 간호사가 냄비를 들고 그릇 셋을 채우면 환자들이 모여 냠냠. 선생님은 차 한 잔, 앵무새는 과자
    private func ringMeal() {
        mealK = 0; S.bell(1760, 0.45); Haptic.buzz(8)
        let p = at(lobby, 0.68, up: 0.66)
        emit(.note, p.x + 8, p.y, vx: 16, vy: -36, life: 1.1, size: 3.5)
        guard !telling("meal") else { return }
        bowls = [0, 0, 0]; eating = false
        begin(HTale(id: "meal", room: lobby,
                    places: [nurse: .at(lobby, 0.9), doc: .at(lobby, 0.44), dog: .at(lobby, bowlX[0], .eat), cat: .at(lobby, bowlX[1], .eat), rabbit: .at(lobby, bowlX[2], .eat), parrot: .spot(lobby, 3)],
                    lead: nurse, sleepy: true, beats: [
            HBeat(.there(nurse, 7)) { [unowned self] in     // 냄비를 든다
                potK = 0; S.knock(.iron, 0.3)
                if free(nurse), here(nurse, lobby) { dolls[nurse].prop = 2; dolls[nurse].face = -1; hop(nurse) }
            },
            HBeat(.gathered(9)) { [unowned self] in fill(0) },
            HBeat(.after(0.4)) { [unowned self] in fill(1) },
            HBeat(.after(0.4)) { [unowned self] in fill(2) },
            HBeat(.after(0.7)) { [unowned self] in          // 잘 먹겠습니다
                eating = true; dolls[nurse].prop = 0
                if free(doc), here(doc, lobby) { dolls[doc].prop = 5; dolls[doc].face = 1 }
                notes([PENTA[5], PENTA[7], PENTA[8]], gap: 0.1) { S.glass($0, 0.4) }
                if here(parrot, lobby) { toss(2, from: (dolls[nurse].x, dolls[nurse].y - height(nurse) * 0.7), toDoll: parrot, dur: 0.7) { [unowned self] in fed(parrot) } }
            },
            HBeat(.after(7)) { [unowned self] in            // 다 먹었다: 든든해서 기운이 난다
                eating = false; dolls[doc].prop = 0
                for (k, p) in patients.enumerated() where atBowl(p, k) {
                    bowls[k] = 0; clink[k] = 0; hop(p, delay: Double(k) * 0.08)
                    if care[p] == 0 { care[p] = 1; cureK[p] = 0 }
                    let q = above(p); hearts(q.x, q.y, 1)
                }
                S.boing(523.25, 0.4); S.glass(PENTA[9], 0.4)
            },
            HBeat(.after(1.6)) {},
        ]))
    }
    private func atBowl(_ p: Int, _ k: Int) -> Bool { here(p, lobby) && abs(dolls[p].goal.fx - bowlX[k]) < 0.01 }
    private func fill(_ k: Int) {
        bowls[k] = 1; clink[k] = 0; S.glass(PENTA[5 + k], 0.5); Haptic.buzz(4)
        let p = at(lobby, bowlX[k], up: 0.12); stars(p.x, p.y, 2)
        if atBowl(patients[k], k) { hop(patients[k]) }
    }
    /// 밥그릇 하나: 채우면 그 그릇 임자가 와서 먹는다
    private func tapBowl(_ k: Int) {
        clink[k] = 0; S.glass(PENTA[5 + k], 0.5); Haptic.buzz(4)
        guard !telling("meal") else { return }
        bowls[k] = 1
        let p = patients[k]
        if atBowl(p, k) { stay(p, 4); play(p, .munch); return }
        guard !isAsleep(p) else { return }
        send(p, .at(lobby, bowlX[k], .eat), stay: 4.2, pace: 1.5, then: { [unowned self] in fed(p) }, done: { [unowned self] in bowls[k] = 0; clink[k] = 0 })
    }

    /// 냄비: 보글보글. 간호사가 와서 젓고, 냄새를 맡은 앵무새가 날아온다
    private func tapPot() {
        potK = 0; S.squish(0.5); S.knock(.iron, 0.25); Haptic.buzz(5)
        guard !telling("meal") else { return }
        if !(dolls[nurse].goal.room == lobby && dolls[nurse].goal.spot == 5) { send(nurse, .spot(lobby, 5), stay: 6, pace: 1.3, then: { [unowned self] in potK = 0; hop(nurse) }) }
        else { hop(nurse); stay(nurse, 6) }
        if !isAsleep(parrot), dolls[parrot].errand <= 0 {
            send(parrot, .at(lobby, 0.97, lift: 0.5), stay: 4, pace: 1.2, wait: 1.2, then: { [unowned self] in play(parrot, .tilt); chirp(1320) })
        }
    }

    /// 앵무새가 "아야!" 하고 따라 하면 모두 깜짝. 선생님과 간호사가 구급 가방을 들고 달려오지만… 장난이었다
    private func ouch() {
        ouchK = 0
        S.boing(740, 0.5); DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { S.boing(554, 0.5) }
        guard phase != 3, tale == nil, ouchCool <= 0, dolls[parrot].held == nil, !dolls[parrot].falling else { return }
        ouchCool = 16
        let g = dolls[parrot].goal, r = g.room, k = rooms[r].walk, off = m * 0.34 / max(1, Double(rect(r).width))
        for p in patients where !isAsleep(p) && dolls[p].held == nil { hop(p, delay: 0.1); play(p, .startle) }
        begin(HTale(id: "ouch", room: r,
                    places: [doc: .at(r, clamp(g.fx - off, k.lowerBound, k.upperBound)), nurse: .at(r, clamp(g.fx + off, k.lowerBound, k.upperBound))],
                    pace: 1.7, lead: doc, beats: [
            HBeat(.gathered(9)) { [unowned self] in         // 어디가 아파요?
                for i in [doc, nurse] where here(i, r) { play(i, .look); hop(i) }
                S.pluck(PENTA[3], 0.4)
            },
            HBeat(.after(1.3)) { [unowned self] in          // 깔깔깔: 장난이었다
                ouchK = 0; play(parrot, .tilt); hop(parrot)
                notes([1320, 1175, 1320, 1175, 1480], gap: 0.11) { S.boing($0, 0.3) }
                let p = above(parrot); tune(p.x, p.y, 2)
            },
            HBeat(.after(1.5)) { [unowned self] in          // 휴, 다행이다: 과자 하나
                dolls[nurse].prop = 0
                for i in [doc, nurse] where here(i, r) { play(i, .cheer) }
                if here(nurse, r) { toss(2, from: (dolls[nurse].x, dolls[nurse].y - height(nurse) * 0.7), toDoll: parrot, dur: 0.6) { [unowned self] in fed(parrot) } }
                for p in patients where !isAsleep(p) && dolls[p].held == nil { hop(p, delay: 0.15) }
            },
            HBeat(.after(2.4)) {},
        ]))
        for i in [doc, nurse] where dolls[i].held == nil { play(i, .startle) }
        if dolls[nurse].held == nil { dolls[nurse].prop = 4 }
    }
    private func chirp(_ f: Double) { S.boing(f, 0.3); DispatchQueue.main.asyncAfter(deadline: .now() + 0.14) { S.boing(f * 1.12, 0.28) } }
    /// 앵무새 곁에 놓인 식구: 그 식구가 말하면 앵무새가 높은 목소리로 따라 한다
    private func mimic(_ bird: Int, _ who: Int) {
        dolls[bird].face = dolls[who].x >= dolls[bird].x ? 1 : -1
        hop(who); say(who)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.65) { [weak self] in
            guard let self else { return }
            ouchK = 0; play(bird, .tilt); hop(bird)
            if cast[who].isPerson { S.boing(cast[who].voice * 2.5, 0.35) } else { chirp(who == dog ? 990 : who == cat ? 1320 : 1568) }
            let p = above(bird); tune(p.x, p.y, 2)
        }
    }

    /// 등불: 간호사가 등불을 들고 침대마다 돌며 이불을 덮어 준다(밤이 되면 저절로 한 바퀴)
    private func nightRound() {
        guard tale == nil, dolls[nurse].prop != 3, dolls[nurse].held == nil else { return }
        S.click(true); Haptic.buzz(5)
        send(nurse, .at(ward, 0.86), stay: 0.5, pace: 0.9, then: { S.glass(PENTA[4], 0.35) }, done: { [unowned self] in tuckNext(0) })
    }
    private func tuckNext(_ k: Int) {
        guard k < 3 else { return }
        let order = [2, 1, 0][k]
        if send(nurse, .at(ward, bedside[order]), stay: 1.8, pace: 0.8, then: { [unowned self] in tuck(order) }, done: { [unowned self] in tuckNext(k + 1) }) { dolls[nurse].prop = 3 }
    }
    private func tuck(_ k: Int) {
        tuckK[k] = 0; S.squish(0.35); S.glass(PENTA[[4, 5, 7][k]], 0.3); Haptic.buzz(4)
        play(nurse, .look)
        if let p = patients.first(where: { here($0, ward) && dolls[$0].goal.spot == k }) { let q = above(p); hearts(q.x, q.y + m * 0.05, 1) }
    }
    /// 침대: 폭신. 누가 누워 있으면 간호사가 와서 이불을 덮어 준다
    private func tapBed(_ k: Int) {
        tuckK[k] = 0; S.squish(0.4); Haptic.buzz(3)
        guard dolls[nurse].prop != 3, tale == nil, patients.contains(where: { dolls[$0].goal.room == ward && dolls[$0].goal.spot == k }) else { return }
        send(nurse, .at(ward, bedside[k]), stay: 2.4, pace: 1.3, then: { [unowned self] in tuck(k) })
    }

    /// 모빌: 자장가가 흐르면 환자들이 제 침대로 가서 눕는다
    private func spinMobile() {
        mobileK = 0; Haptic.buzz(5)
        notes([7, 5, 4, 5, 7, 9, 7, 4].map { PENTA[$0] }, gap: 0.42) { S.glass($0, 0.4) }
        let p = at(ward, 0.2, up: 0.7); tune(p.x, p.y, 2)
        for i in present(ward) where cast[i].isPerson { play(i, .yawn); dolls[i].drowsy = 3 }
        guard tale == nil else { return }
        for (k, p) in patients.enumerated() where free(p) && !(dolls[p].goal.room == ward && dolls[p].goal.pose == .sleep) {
            guard !dolls.contains(where: { $0.kind != p && $0.goal.room == ward && $0.goal.spot == k }) else { continue }
            send(p, .spot(ward, k), stay: 12, pace: 0.9, wait: 0.8 + Double(k) * 0.5)
        }
    }

    /// 샤워기: 강아지가 와서 목욕하고, 나와서 바람에 털을 말리면 복슬복슬
    private func tapShower() {
        S.click(true); S.splash(0.4); Haptic.buzz(6)
        if showerT > 0 { showerT = 0; return }   // 한 번 더 누르면 잠근다
        showerT = 9
        let inTub = patients.first { dolls[$0].goal.room == bath && dolls[$0].goal.spot == 0 && dolls[$0].held == nil }
        if let p = inTub {
            hop(p); play(p, .tilt)
            if dolls[p].errand <= 0 { send(p, .spot(bath, 0), stay: 3.4, done: { [unowned self] in showerT = 0; dryOff(p, wait: 0) }) }
            return
        }
        guard let p = [dog, rabbit, cat].first(where: { free($0) && !isAsleep($0) }), tale == nil else { return }
        send(p, .spot(bath, 0), stay: 5.5, pace: 1.5, then: { [unowned self] in play(p, .tilt); say(p); showerT = max(showerT, 5.5) },
             done: { [unowned self] in showerT = 0; dryOff(p, wait: 0) })
    }
    private func dryOff(_ p: Int, wait: Double) {
        send(p, .at(bath, 0.78), stay: 4.5, wait: wait, then: { [unowned self] in showerT = 0; blow() })
    }
    /// 털 말리는 바람: 목욕 방에 서 있는 친구가 복슬복슬해진다
    private func blow() {
        dryerK = 0; Haptic.buzz(6)
        notes([0, 1, 2, 3, 4, 5, 6, 7], gap: 0.22) { _ in S.squish(0.16) }
        for i in present(bath) where dolls[i].goal.pose != .soak {
            hop(i, delay: 0.2)
            if cast[i].isPerson { play(i, .startle) } else { fluff[i] = 9; play(i, .tilt); if care[i] == 0 { care[i] = 1; cureK[i] = 0 } }   // 보송보송해지면 기분이 좋아진다
        }
    }
    /// 고무 오리: 꽥. 토끼(자고 있으면 고양이)가 구경하러 온다
    private func tapDuck() {
        duckK = 0; S.boing(880, 0.4); Haptic.buzz(5)
        for i in present(bath) { hop(i, delay: 0.1) }
        guard let p = [rabbit, cat].first(where: { free($0) && !isAsleep($0) && dolls[$0].goal.room != bath }) else { return }
        send(p, .at(bath, 0.66), stay: 4.5, pace: 1.5, then: { [unowned self] in
            duckK = 0; S.boing(988, 0.4); play(p, .tilt); hop(p); say(p)
        })
    }

    /// 어항: 물고기가 쏜살같이 달아나고 고양이가 와서 들여다본다
    private func tapTank() {
        tankK = 0; S.drop(PENTA[6], 0.45); Haptic.buzz(5)
        let p = at(lobby, 0.31, up: 0.7); bubble(p.x, p.y); bubble(p.x + 6, p.y + 4)
        if dolls[cat].goal.room == lobby, let s = dolls[cat].goal.spot, s < 3 { stay(cat, 6); if here(cat, lobby) { hop(cat); play(cat, .tilt) }; return }
        guard !isAsleep(cat) else { return }
        guard let seat = ([1, 0, 2] as [Int]).first(where: { s in !dolls.contains { $0.kind != cat && $0.goal.room == lobby && $0.goal.spot == s } }) else { return }
        send(cat, .spot(lobby, seat), stay: 6.5, pace: 1.5, then: { [unowned self] in tankK = 0; hop(cat); play(cat, .tilt); say(cat) })
    }

    /// 옥상의 공: 통통 튀면 강아지가 달려 올라온다
    private func kickBall() {
        ballK = 0; S.boing(392, 0.4); Haptic.buzz(5)
        guard let p = [dog, cat].first(where: { free($0) && !isAsleep($0) }) else { return }
        if here(p, roof) { hop(p); play(p, .tilt); return }
        send(p, .at(roof, 0.62), stay: 5.5, pace: 1.7, then: { [unowned self] in ballK = 0; S.boing(440, 0.4); hop(p); play(p, .tilt); say(p) })
    }
    /// 옥상 텃밭: 당근이 쑥 자라면 토끼가 와서 뽑아 먹는다
    private func growCarrot() {
        S.drop(PENTA[4], 0.4); Haptic.buzz(5)
        let p = at(roof, 0.08, up: 0.2)
        for _ in 0..<4 { emit(.drop, p.x + Double.random(in: -0.1...0.1) * m, p.y - m * 0.2, vy: 40, life: 0.4, size: 2, free: true) }
        guard carrotTo == 0 else { return }
        carrotTo = 1; S.wood(PENTA[6], 0.4)
        guard !isAsleep(rabbit) else { return }
        send(rabbit, .at(roof, 0.2), stay: 5, pace: 1.6, wait: 0.6, then: { [unowned self] in
            carrotTo = 0; carrot = 0; S.pop()
            toss(3, from: at(roof, 0.08, up: 0.16), toDoll: rabbit, dur: 0.45) { [unowned self] in fed(rabbit) }
        })
    }

    // MARK: 누르기

    override func tap(_ room: Int, _ p: HTap) {
        switch room {
        case roof:
                        if p.hit(0.5, up: 0.8, r: 0.22) {              // 병원 간판
                signK = 0; S.bell(1318, 0.4); Haptic.buzz(5)
                for i in present(roof) { hop(i, delay: 0.1) }
            } else if p.hit(0.08, up: 0.12, r: 0.2) { growCarrot() }
            else if p.hit(0.7, up: 0.08, r: 0.16) { kickBall() }
            else if p.hit(0.3, up: 0.8, r: 0.24) { parasolTo = parasolTo > 0.5 ? 0 : 1; S.click(parasolTo > 0.5); S.wood(PENTA[3], 0.3); Haptic.buzz(4) }
            else if p.band(0.58, 0.86, up: 0.26, 0.7) { lineK = 0; S.pluck(PENTA[2], 0.35); Haptic.buzz(4) }   // 빨랫줄
        case exam:
            if p.wall(0.13, 0.42, r: 0.18) { tapSteth() }
            else if p.wall(0.52, 0.32, r: 0.19) { tapXray() }
            else if p.wall(0.86, 0.36, r: 0.17) { tapJar() }
            else if p.band(0.34, 0.7, up: 0, 0.34) { S.squish(0.4); Haptic.buzz(3) }   // 폭신한 진찰대
        case ward:
            if p.wall(0.2, 0.2, r: 0.18) { spinMobile() }
            else if p.wall(0.9, 0.36, r: 0.16) { nightRound() }
            else if p.up < m * 0.36, let k = beds.indices.min(by: { abs(beds[$0] * p.w - p.lx) < abs(beds[$1] * p.w - p.lx) }) { tapBed(k) }
        case pharm:
            if p.ly > p.h * 0.14, p.ly < p.h * 0.5, p.lx < p.w * 0.58 {                // 선반의 약병 셋
                tapBottle(clamp(Int(((p.lx / p.w - 0.2) / 0.14).rounded()), 0, 2))
            } else if p.hit(0.44, up: 0.38, r: 0.14) { mixK = 0; S.knock(.stone, 0.3); Haptic.buzz(4) }   // 약절구
            else if p.hit(0.2, up: 0.4, r: 0.15) { scaleK = 0; S.tick(2); S.glass(PENTA[3], 0.3); Haptic.buzz(4) }   // 저울
        case bath:
            let dx = (p.w * 0.3 + m * 0.17) / p.w
            if p.wall(0.3, 0.2, r: 0.18) { tapShower() }
            else if p.wall(0.8, 0.38, r: 0.17) { blow() }
            else if p.hit(dx, up: 0.3, r: 0.13) { tapDuck() }
            else if p.hit(0.94, up: 0.3, r: 0.14) { towelK = 0; S.squish(0.3); Haptic.buzz(3) }
            else if p.up < m * 0.3, p.lx < p.w * 0.3 + m * 0.3 {   // 욕조: 찰방
                S.drop(PENTA[Int.random(in: 4...8)], 0.4); Haptic.buzz(4)
                for _ in 0..<3 { bubble(p.x + Double.random(in: -10...10), at(bath, 0, up: 0.26).y) }
            }
        default:
            if p.hit(0.06, up: 0.4, r: 0.2) { ringDesk() }
            else if p.wall(0.31, 0.3, r: 0.2) { tapTank() }
            else if p.wall(0.68, 0.34, r: 0.17) { ringMeal() }
            else if p.hit(0.96, up: 0.34, r: 0.17) { tapPot() }
            else if p.up < m * 0.2, let k = bowlX.indices.min(by: { abs(bowlX[$0] * p.w - p.lx) < abs(bowlX[$1] * p.w - p.lx) }), abs(bowlX[k] * p.w - p.lx) < max(m * 0.12, 22) { tapBowl(k) }
            else if p.band(0.13, 0.49, up: 0, 0.3) { S.squish(0.4); Haptic.buzz(3) }   // 폭신한 긴 의자
        }
    }

    /// (확인용) JOMUL_HOUSE_STORY=<이름>: 시작 2초 뒤 손 없이 벌어진다
    override func demo(_ name: String) -> [(Double, () -> Void)] {
        func go(_ f: @escaping (VetModel) -> Void) -> () -> Void { { [unowned self] in f(self) } }
        switch name {
        case "desk": return [(2, go { $0.ringDesk() })]
        case "meal": return [(2, go { $0.ringMeal() })]
        case "ouch": return [(2, go { $0.ouch() })]
        case "party": return [(2, go { for p in $0.patients { $0.care[p] = 2 }; $0.party() })]
        case "steth": return [(2, go { $0.tapSteth() })]
        case "brew": return [(2, go { $0.tapBottle(1) })]
        case "shower": return [(2, go { $0.tapShower() })]
        case "dryer": return [(2, go { $0.place($0.cat, $0.bath, 0.78) }), (3.5, go { $0.blow() })]
        case "duck": return [(2, go { $0.tapDuck() })]
        case "tank": return [(2, go { $0.tapTank() })]
        case "xray": return [(2, go { $0.tapXray() })]
        case "treat": return [(2, go { $0.tapJar() })]
        case "lantern": return [(2, go { $0.nightRound() })]
        case "lull": return [(2, go { $0.spinMobile() })]
        case "tuck": return [(2, go { $0.place($0.cat, $0.ward, 0.5) }), (3.5, go { $0.tapBed(1) })]
        case "ball": return [(2, go { $0.kickBall() })]
        case "carrot": return [(2, go { $0.growCarrot() })]
        case "pot": return [(2, go { $0.tapPot() })]
        case "bowl": return [(2, go { $0.tapBowl(1) })]
        case "listen": return [(2, go { $0.beside($0.doc, $0.dog) })]
        case "snack": return [(2, go { $0.beside($0.nurse, $0.cat) })]
        case "mimic": return [(2, go { $0.beside($0.doc, $0.parrot) })]
        case "jig": return [(2, go { $0.beside($0.nurse, $0.doc) })]
        case "pals": return [(2, go { $0.beside($0.rabbit, $0.dog) })]
        case "chase": return [(2, go { $0.beside($0.dog, $0.cat) })]
        case "roof": return [(2, go { $0.place($0.doc, $0.roof, 0.6) }), (2.4, go { $0.place($0.dog, $0.roof, 0.3) }), (2.8, go { $0.place($0.cat, $0.roof, 0.78) })]
        default: return []
        }
    }

    // MARK: 물건들의 시간

    override func step(_ dt: Double) {
        deskK += dt; stethK += dt; xrayK += dt; jarK += dt; beatK += dt; mobileK += dt; mixK += dt; scaleK += dt
        dryerK += dt; duckK += dt; towelK += dt; tankK += dt; mealK += dt; potK += dt; lineK += dt; ballK += dt; signK += dt; ouchK += dt
        ouchCool = max(0, ouchCool - dt)
        for i in 0..<3 { bottleK[i] += dt; tuckK[i] += dt; clink[i] += dt }
        for i in 0..<6 { cureK[i] += dt; fluff[i] = max(0, fluff[i] - dt) }
        mobA += dt * (0.5 + (mobileK < 4 ? 5 * exp(-mobileK * 0.8) : 0))
        carrot += (carrotTo - carrot) * min(1, dt * 2.5)
        parasol += (parasolTo - parasol) * min(1, dt * 7)
        if beatK > 2.2, dolls[doc].prop == 6 { dolls[doc].prop = 0 }
        // 청진기를 누르고 기다리는 중: 선생님과 환자가 다 오면 진찰한다
        if let p = pending {
            pendT += dt
            if here(doc, exam), dolls[doc].goal.spot == 1, here(p, exam), dolls[p].goal.spot == 0 { pending = nil; stethK = 0; listen(p) }
            else if pendT > 14 || tale != nil { pending = nil }
        }
        // 밤이 깊으면 간호사가 등불을 들고 한 바퀴
        if roundIn > 0 { roundIn -= dt; if roundIn <= 0 { roundIn = 0; if phase == 3 { nightRound() } } }
        if partyIn > 0 { partyIn -= dt; if partyIn <= 0 { partyIn = 0; party() } }
        // 샤워 물줄기와 거품
        if showerT > 0 {
            showerT = max(0, showerT - dt); acc += dt * 30
            let r = rect(bath), x = Double(r.minX) + Double(r.width) * 0.3, y = Double(r.minY) + Double(r.height) * 0.27
            while acc > 1 { acc -= 1; emit(.drop, x + Double.random(in: -0.09...0.09) * m, y, vx: Double.random(in: -12...12), vy: 70, life: 0.36, size: 1.8) }
            if Int(T * 60) % 14 == 0, patients.contains(where: { here($0, bath) && dolls[$0].goal.spot == 0 }) { bubble(x + Double.random(in: -0.16...0.16) * m, at(bath, 0, up: 0.3).y) }
        }
        // 냄비 김
        if potK < 3, Int(T * 60) % 7 == 0 {
            let p = at(lobby, 0.96, up: 0.42)
            emit(.steam, p.x + Double.random(in: -0.04...0.04) * m, p.y, vx: Double.random(in: -8...8), vy: -30, life: 1.2, size: m * 0.028)
        }
        // 밥 먹는 중: 그릇 앞 환자들이 냠냠. 잔치 중: 다 같이 덩실덩실
        if eating, telling("meal") { for (k, p) in patients.enumerated() where atBowl(p, k) && dolls[p].act == .none { play(p, .munch) } }
        if dancing, telling("party") { for i in present(roof) where dolls[i].act == .none { play(i, cast[i].isPerson ? .dance : .tilt) } }
        // 옥상에 올려놓은 식구는 이리저리 산책하고, 환자는 햇볕을 쬐면 기운이 난다
        for i in [doc, nurse, dog, cat, rabbit] {
            let d = dolls[i]
            guard d.goal.room == roof, d.settled, tale == nil, d.errand <= 0 else { continue }
            if d.goal.pose == .stand, d.goal.spot == nil, d.act == .none {
                stroll[i] -= dt
                if stroll[i] < 0 { stroll[i] = Double.random(in: 2.5...5.5); dolls[i].goal.fx = Double.random(in: 0.12...0.88); dolls[i].pace = 0.45 }
            }
            guard dark < 0.3, !cast[i].isPerson else { continue }
            sunT[i] += dt
            if sunT[i] > 5 {
                sunT[i] = 0
                let q = above(i); hearts(q.x, q.y, 1)
                if care[i] == 0 { care[i] = 1; cureK[i] = 0; S.glass(PENTA[7], 0.3) }
            }
        }
    }

    // MARK: 건물 겉

    override func paintShell(_ ctx: GraphicsContext) {
        let cream = vc(0xfffaf0), teal = Color.sage
        for room in 1...5 {
            let r = rect(room)
            ctx.fill(hbox(Double(r.minX) - 10, Double(r.minY) - slab, Double(r.width) + 20, Double(r.height) + slab * 2, 4), with: .color(cream))
        }
        for room in 1...5 {
            let r = rect(room)
            ctx.fill(hbox(Double(r.minX) - 10, Double(r.maxY), Double(r.width) + 20, slab), with: .color(teal))
            if Double(r.minY) < top + 1 {   // 맨 위층 방의 지붕(가로 화면)
                let rf = min(m * 0.2, top * 0.3)
                ctx.fill(hpoly([(Double(r.minX) - 14, top), (Double(r.minX) + 4, top - rf), (Double(r.maxX) - 4, top - rf), (Double(r.maxX) + 14, top)]), with: .color(teal))
                ctx.fill(hbox(Double(r.minX) - 14, top - 3, Double(r.width) + 28, 5, 2), with: .color(vc(0x3f8f7c)))
            }
        }
        // 옥상을 받치는 처마
        let r0 = rect(roof)
        ctx.fill(hbox(Double(r0.minX) - 16, Double(r0.maxY) - 1, Double(r0.width) + 32, slab + 3, 4), with: .color(vc(0x3f8f7c)))
    }

    override func paintOver(_ ctx: GraphicsContext) {
        // 간호사가 든 등불의 빛
        if dolls[nurse].prop == 3, dolls[nurse].held == nil {
            let d = dolls[nurse], h = height(nurse), x = d.x + d.face * h * 0.44, y = d.y - d.up - h * 0.74
            ctx.fill(ellipsePath(x, y, m * 0.5, m * 0.5), with: .radialGradient(
                Gradient(colors: [vc(0xffe08a, 0.2 + 0.4 * dark), vc(0xffe08a, 0)]), center: CGPoint(x: x, y: y), startRadius: 2, endRadius: m * 0.5))
        }
        if xrayK < 4, dark > 0.2 {   // 사진 상자의 빛
            let p = at(exam, 0.52, up: 0), y = Double(rect(exam).minY) + Double(rect(exam).height) * 0.32
            ctx.fill(ellipsePath(p.x, y, m * 0.34, m * 0.3), with: .radialGradient(
                Gradient(colors: [vc(0xbfe6f4, 0.4 * dark), vc(0xbfe6f4, 0)]), center: CGPoint(x: p.x, y: y), startRadius: 2, endRadius: m * 0.34))
        }
    }

    // MARK: 방

    override func paintRoom(_ g: GraphicsContext, _ room: Int, _ w: Double, _ h: Double, front: Bool) {
        let d = Pen(g: g, k: m)
        switch room {
        case roof: paintRoof(d, w / m, h / m, front)
        case exam: paintExam(d, w / m, h / m, front)
        case ward: paintWard(d, w / m, h / m, front)
        case pharm: paintPharm(d, w / m, h / m, front)
        case bath: paintBath(d, w / m, h / m, front)
        default: paintLobby(d, w / m, h / m, front)
        }
    }
    // 아래 그림들은 m을 1로 보는 붓(Pen)으로 그린다: w는 방 너비, Y는 바닥 높이(둘 다 m의 배수)

    private func paintRoof(_ d: Pen, _ w: Double, _ Y: Double, _ front: Bool) {
        guard !front else { return }
        let white = vc(0xfffaf0), teal = Color.sage, cx = w * 0.5
        // 난간과 나무 바닥
        d.r(0, Y - 0.24, w, 0.035, 0.015, teal)
        let n = max(2, Int(w / 0.16))
        for i in 0...n { d.r((w - 0.03) * Double(i) / Double(n), Y - 0.24, 0.03, 0.24, 0.01, white) }
        d.r(-0.06, Y, w + 0.12, slab / m, 0.02, .beech); d.r(-0.06, Y, w + 0.12, 0.02, 0, vc(0xf0dfbf))
        // 병원 간판: 하트 안의 발자국
        let sw = signK < 1.5 ? sin(signK * 14) * exp(-signK * 3) * 0.3 : 0
        for s in [-1.0, 1.0] { d.r(cx + s * 0.1 - 0.015, Y - 0.62, 0.03, 0.62, 0.01, vc(0x5a6a7a)) }
        let sg = d.turned(cx, Y - 0.8, sw)
        sg.e(0, 0, 0.23, 0.23, teal); sg.e(0, 0, 0.19, 0.19, white)
        Self.heart(sg, 0, -0.02, 0.105, .coral); Self.paw(sg, 0, 0, 0.055, white)
        // 텃밭 상자: 누르면 당근이 자란다
        let px = max(0.14, w * 0.08)
        d.r(px - 0.13, Y - 0.12, 0.26, 0.12, 0.02, vc(0xc99a62)); d.r(px - 0.14, Y - 0.14, 0.28, 0.04, 0.015, vc(0x8a6238)); d.r(px - 0.11, Y - 0.135, 0.22, 0.02, 0, vc(0x6e4a2e))
        for (i, x) in [-0.075, 0.0, 0.075].enumerated() {
            let k = i == 1 ? max(0.3, carrot) : 0.3 + 0.1 * sin(T * 1.4 + Double(i)), lift = i == 1 ? carrot * 0.07 : 0
            if i == 1, carrot > 0.05 { d.p([(px - 0.035, Y - 0.135 - lift), (px + 0.035, Y - 0.135 - lift), (px + 0.02, Y - 0.135), (px - 0.02, Y - 0.135)], vc(0xf28a3a)) }
            for a in [-0.4, 0.0, 0.4] { d.turned(px + x, Y - 0.135 - lift, a).e(0, -0.06 * k * 2, 0.022, 0.06 * k * 2, vc(0x5fbf7a)) }
        }
        // 긴 의자와 파라솔
        let lx = w * 0.3
        d.r(lx + 0.02, Y - 0.86, 0.025, 0.86, 0.01, vc(0x8a6238))
        let open = 0.22 + 0.78 * parasol, pcx = lx + 0.03
        d.dome(pcx, Y - 0.72 + (1 - parasol) * 0.1, 0.3 * open, 0.16 + (1 - parasol) * 0.22, .coral)
        for s in [-1.0, 1.0] { d.dome(pcx + s * 0.15 * open, Y - 0.72 + (1 - parasol) * 0.1, 0.075 * open, 0.13 + (1 - parasol) * 0.2, white) }
        d.e(pcx, Y - 0.89, 0.025, 0.025, .mustard)
        for s in [-1.0, 1.0] { d.r(lx + s * 0.16 - 0.015, Y - 0.14, 0.03, 0.14, 0.01, vc(0x8a6238)) }
        d.p([(lx - 0.2, Y - 0.16), (lx - 0.25, Y - 0.44), (lx - 0.19, Y - 0.46), (lx - 0.1, Y - 0.16)], vc(0x4fa3dc))
        d.r(lx - 0.22, Y - 0.18, 0.44, 0.06, 0.03, vc(0x4fa3dc))
        for x in [-0.1, 0.06] { d.r(lx + x, Y - 0.18, 0.07, 0.06, 0, white) }
        // 빨랫줄: 수건과 붕대가 마른다
        let x0 = w * 0.6, x1 = w * 0.84, ly = Y - 0.6, sway = lineK < 1.6 ? sin(lineK * 11) * exp(-lineK * 2.2) * 0.5 : 0
        for x in [x0, x1] { d.r(x - 0.015, ly - 0.03, 0.03, 0.63, 0.01, vc(0x8a6238)) }
        d.l([(x0, ly), ((x0 + x1) / 2, ly + 0.03), (x1, ly)], vc(0x5a6a7a), 0.012)
        let cols: [Color] = [.sky, white, .mustard, vc(0xf2a6b8)]
        for i in 0..<4 {
            let f = (Double(i) + 0.5) / 4, x = x0 + (x1 - x0) * f, y = ly + 0.03 * sin(f * .pi)
            let hp = d.turned(x, y, sway * (i % 2 == 0 ? 1 : -0.7) + sin(T * 1.3 + Double(i)) * 0.05)
            if i == 1 { hp.r(-0.02, 0, 0.04, 0.24, 0.01, cols[i]); hp.e(0, 0.25, 0.035, 0.035, cols[i]) }   // 붕대
            else { hp.r(-0.05, 0, 0.1, i == 0 ? 0.2 : 0.13, 0.015, cols[i]); hp.r(-0.05, 0.03, 0.1, 0.025, 0, vc(0xffffff, 0.5)) }
            hp.r(-0.012, -0.02, 0.024, 0.045, 0.008, vc(0x8a6238))
        }
        // 공
        let bb = ballK < 2 ? abs(sin(ballK * 7)) * exp(-ballK * 1.8) * 0.3 : 0, bx = w * 0.7 - (ballK < 2 ? sin(min(1, ballK) * .pi) * 0.05 : 0)
        d.e(bx, Y - 0.07 - bb, 0.07, 0.07, .coral); d.r(bx - 0.07, Y - 0.085 - bb, 0.14, 0.03, 0, white); d.e(bx - 0.02, Y - 0.1 - bb, 0.02, 0.014, vc(0xffffff, 0.6))
        // 앵무새가 앉는 깃대
        let fx = w * 0.92
        d.r(fx - 0.015, Y - 0.92, 0.03, 0.92, 0.01, vc(0x5a6a7a)); d.r(fx - 0.1, Y - 0.62, 0.2, 0.025, 0.012, vc(0x8a6238))
        d.p([(fx, Y - 0.92), (fx - 0.2, Y - 0.86 + sin(T * 3) * 0.015), (fx, Y - 0.78)], teal); d.e(fx, Y - 0.93, 0.025, 0.025, .mustard)
    }

    private func paintExam(_ d: Pen, _ w: Double, _ Y: Double, _ front: Bool) {
        guard !front else { return }
        let gray = vc(0x5a6a7a), white = vc(0xfffaf0)
        // 벽에 걸린 청진기: 누르면 선생님이 와서 진찰한다
        let sx = w * 0.13, sy = Y * 0.3, sw = stethK < 1.6 ? sin(stethK * 12) * exp(-stethK * 2.2) * 0.5 : sin(T * 1.1) * 0.03
        d.r(sx - 0.05, sy - 0.02, 0.1, 0.025, 0.01, vc(0x8a6238))
        let st = d.turned(sx, sy, sw)
        var tube = Path()
        tube.move(to: CGPoint(x: -0.05 * m, y: 0)); tube.addQuadCurve(to: CGPoint(x: 0.05 * m, y: 0), control: CGPoint(x: 0, y: 0.34 * m))
        st.g.stroke(tube, with: .color(gray), style: StrokeStyle(lineWidth: 0.022 * m, lineCap: .round))
        for s in [-1.0, 1.0] { st.e(s * 0.05, 0, 0.018, 0.018, .ink) }
        st.l([(0, 0.17), (0, 0.24)], gray, 0.022); st.e(0, 0.27, 0.05, 0.05, .mustard); st.e(0, 0.27, 0.028, 0.028, vc(0xfff3c4))
        // 사진 상자: 누르면 불이 들어와 환자 뱃속이 비친다
        let xx = w * 0.52, xy = Y * 0.32, on = xrayK < 4
        d.r(xx - 0.17, xy - 0.12, 0.34, 0.24, 0.03, gray)
        d.r(xx - 0.15, xy - 0.1, 0.3, 0.2, 0.02, on ? vc(0xbfe6f4) : vc(0x44546e))
        if on {
            let pulse = 1 + sin(xrayK * 6) * 0.06
            d.e(xx, xy + 0.01, 0.1, 0.075, vc(0xffffff, 0.45))
            if xrayOf >= 0 { Self.snack(d, xrayOf, xx, xy + 0.01, 0.06 * pulse, vc(0x44546e)) } else { Self.heart(d, xx, xy, 0.045 * pulse, .coral) }
        } else { d.l([(xx - 0.1, xy + 0.05), (xx - 0.02, xy - 0.04)], vc(0xffffff, 0.2), 0.02) }
        // 과자 단지
        let jx = w * 0.86, jy = Y * 0.44, jw = jarK < 1 ? sin(jarK * 20) * exp(-jarK * 4) * 0.25 : 0
        d.r(jx - 0.12, jy, 0.24, 0.025, 0.01, .beech)
        let jar = d.turned(jx, jy, jw)
        jar.r(-0.07, -0.15, 0.14, 0.15, 0.03, vc(0xcfe9f2, 0.9)); jar.r(-0.08, -0.18, 0.16, 0.04, 0.015, .coral); jar.e(0, -0.19, 0.025, 0.02, .coral)
        for (x, y) in [(-0.02, -0.04), (0.02, -0.08), (-0.015, -0.115)] { Self.snack(jar, 0, x, y, 0.03) }
        // 진찰대
        let tx = w * 0.52, tw = min(0.38, w * 0.34)
        for s in [-1.0, 1.0] { d.r(tx + s * (tw / 2 - 0.05) - 0.015, Y - 0.27, 0.03, 0.27, 0, gray) }
        d.r(tx - tw / 2 + 0.03, Y - 0.12, tw - 0.06, 0.02, 0, vc(0x8a98a8))
        d.r(tx - tw / 2, Y - 0.3, tw, 0.05, 0.02, teal); d.r(tx - tw / 2, Y - 0.3, tw, 0.018, 0.009, vc(0x8fd6c4))
        d.e(tx + tw / 2, Y - 0.275, 0.035, 0.035, white)   // 종이 두루마리
        // 밤에 조는 의자
        let cx = w * 0.92
        d.r(cx - 0.1, Y - 0.44, 0.2, 0.36, 0.05, .mustard); d.r(cx - 0.11, Y - 0.12, 0.22, 0.05, 0.02, vc(0xe0b02a))
        for s in [-1.0, 1.0] { d.r(cx + s * 0.08 - 0.012, Y - 0.08, 0.024, 0.08, 0, vc(0x8a6238)) }
    }
    private var teal: Color { .sage }

    private func paintWard(_ d: Pen, _ w: Double, _ Y: Double, _ front: Bool) {
        let bw = min(w * 0.27, 0.42), white = vc(0xfffaf0), quilt: [Color] = [.sky, .mustard, vc(0xf2a6b8)]
        for (i, fx) in beds.enumerated() {
            let x = w * fx
            if !front {
                d.r(x - bw / 2, Y - 0.52, bw, 0.49, 0.07, white); d.r(x - bw / 2 + 0.025, Y - 0.495, bw - 0.05, 0.16, 0.05, vc(0xbfe3d6))
                Self.snack(d, i, x, Y - 0.42, 0.05)   // 누구 침대인지: 뼈다귀·물고기·당근
                for s in [-1.0, 1.0] { d.r(x + s * (bw / 2 - 0.035) - 0.02, Y - 0.06, 0.04, 0.06, 0.01, vc(0xcfd6dc)) }
                d.r(x - bw / 2, Y - 0.2, bw, 0.15, 0.03, vc(0xe9eef2)); d.e(x, Y - 0.24, bw * 0.38, 0.06, vc(0xffffff))
            } else {
                let puff = tuckK[i] < 0.5 ? sin(tuckK[i] / 0.5 * .pi) * 0.035 : 0
                d.r(x - bw / 2 - puff, Y - 0.22 - puff, bw + puff * 2, 0.19 + puff, 0.05, quilt[i])
                d.r(x - bw / 2 - puff, Y - 0.22 - puff, bw + puff * 2, 0.055, 0.025, white)
                Self.paw(d, x, Y - 0.09, 0.04, vc(0xffffff, 0.5))
            }
        }
        guard !front else { return }
        // 모빌: 누르면 빙글 돌며 자장가가 흐른다
        let mx = w * 0.2, bar = 0.13 * cos(mobA)
        d.l([(mx, 0), (mx, Y * 0.12)], .walnut, 0.012); d.l([(mx - bar, Y * 0.12), (mx + bar, Y * 0.12)], vc(0x8a6238), 0.02)
        let hang = mobileK < 4 ? sin(mobileK * 5) * 0.03 : 0
        d.l([(mx - bar, Y * 0.12), (mx - bar + hang, Y * 0.12 + 0.1)], .walnut, 0.008); d.star(mx - bar + hang, Y * 0.12 + 0.13, 0.04, .mustard, mobA)
        d.l([(mx + bar, Y * 0.12), (mx + bar + hang, Y * 0.12 + 0.07)], .walnut, 0.008); Self.heart(d, mx + bar + hang, Y * 0.12 + 0.1, 0.03, .coral)
        d.l([(mx, Y * 0.12), (mx + hang, Y * 0.12 + 0.14)], .walnut, 0.008); d.e(mx + hang, Y * 0.12 + 0.17, 0.035, 0.035, .sky)
        // 등불: 누르면 간호사가 들고 한 바퀴 돈다
        let hx = w * 0.9, hy = Y * 0.3
        d.r(hx - 0.04, hy - 0.02, 0.08, 0.022, 0.01, vc(0x8a6238))
        if dolls[nurse].prop != 3 { Self.lantern(d, hx, hy + 0.1, dark > 0.3) }
    }

    private func paintPharm(_ d: Pen, _ w: Double, _ Y: Double, _ front: Bool) {
        guard !front else { return }
        // 선반의 약병 셋: 누르면 간호사가 와서 약을 짓는다
        let sy = Y * 0.42, cols: [Color] = [.coral, .mustard, .plum]
        d.r(w * 0.1, sy, w * 0.48, 0.03, 0.012, .beech)
        for s in [0.14, 0.54] { d.p([(w * s - 0.01, sy + 0.03), (w * s + 0.03, sy + 0.03), (w * s - 0.01, sy + 0.08)], vc(0xb58a58)) }
        for i in 0..<3 {
            let x = w * (0.2 + 0.14 * Double(i)), k = bottleK[i], wob = k < 1.2 ? sin(k * 16) * exp(-k * 3) * 0.3 : 0
            let b = d.turned(x, sy, wob)
            b.r(-0.055, -0.15, 0.11, 0.15, 0.03, vc(0xe9f4f6, 0.95)); b.r(-0.055, -0.1 - (k < 1.2 ? sin(k * 16) * 0.012 : 0), 0.11, 0.1, 0.03, cols[i])
            b.r(-0.025, -0.2, 0.05, 0.06, 0.01, vc(0xe9f4f6)); b.r(-0.03, -0.225, 0.06, 0.035, 0.012, vc(0xb58a58))
            Self.heart(b, 0, -0.06, 0.022, vc(0xffffff, 0.8))
        }
        // 약 짓는 탁자: 저울과 약절구
        let ty = Y - 0.3
        d.r(w * 0.08, ty, w * 0.46, 0.3, 0.02, vc(0xc99a62)); d.r(w * 0.07, ty - 0.03, w * 0.48, 0.05, 0.02, .beech)
        for i in 0..<2 { let x = w * (0.2 + 0.2 * Double(i)); d.r(x - 0.09, ty + 0.07, 0.18, 0.16, 0.02, vc(0xb58a58)); d.e(x, ty + 0.15, 0.02, 0.02, .mustard) }
        let kx = w * 0.2, tip = scaleK < 2 ? sin(scaleK * 8) * exp(-scaleK * 1.6) * 0.4 : 0
        d.r(kx - 0.012, ty - 0.2, 0.024, 0.17, 0, vc(0x5a6a7a)); d.r(kx - 0.05, ty - 0.045, 0.1, 0.02, 0.01, vc(0x5a6a7a))
        let beam = d.turned(kx, ty - 0.2, tip)
        beam.r(-0.11, -0.01, 0.22, 0.02, 0.01, .mustard)
        for s in [-1.0, 1.0] { beam.l([(s * 0.1, 0), (s * 0.1, 0.07)], vc(0x5a6a7a), 0.008); beam.dome(s * 0.1, 0.07, 0.05, -0.03, .mustard) }
        d.e(kx, ty - 0.2, 0.02, 0.02, .coral)
        let mx = w * 0.44, mixing = mixK < 2.6
        d.p([(mx - 0.08, ty - 0.11), (mx + 0.08, ty - 0.11), (mx + 0.05, ty - 0.03), (mx - 0.05, ty - 0.03)], vc(0xe3e8ec)); d.e(mx, ty - 0.11, 0.08, 0.02, mixing ? cols[brew] : vc(0xcfd6dc))
        if !(dolls[nurse].settled && dolls[nurse].goal.room == pharm && dolls[nurse].goal.spot == 0) {
            d.turned(mx, ty - 0.1, 0.5 + (mixing ? sin(mixK * 14) * 0.3 : 0)).r(-0.015, -0.16, 0.03, 0.17, 0.015, vc(0xcfd6dc))
        }
        if mixing { for i in 0..<3 { let f = (mixK * 0.9 + Double(i) / 3).truncatingRemainder(dividingBy: 1); d.e(mx + sin(f * 6 + Double(i)) * 0.04, ty - 0.13 - f * 0.22, 0.016 + f * 0.012, 0.016 + f * 0.012, cols[brew].opacity(0.8 * (1 - f))) } }
        // 간호사가 밤에 조는 흔들의자
        let cx = w * 0.9
        d.r(cx - 0.1, Y - 0.46, 0.2, 0.38, 0.05, vc(0xf2a6b8)); d.r(cx - 0.11, Y - 0.12, 0.22, 0.05, 0.02, vc(0xd96f8c))
        Pen(g: d.turned(cx, Y - 0.16, .pi).g, k: m).arc(0, 0, 0.13, vc(0x8a6238), 0.025)
    }

    private func paintBath(_ d: Pen, _ w: Double, _ Y: Double, _ front: Bool) {
        let x = w * 0.3, tw = min(0.56, w * 0.5), white = vc(0xfffaf0), water = vc(0x9fd6ea)
        if front {
            // 욕조 앞판과 물, 동동 뜬 오리
            d.r(x - tw / 2, Y - 0.26, tw, 0.22, 0.08, white); d.r(x - tw / 2 - 0.02, Y - 0.28, tw + 0.04, 0.05, 0.025, vc(0xe9eef2))
            d.r(x - tw / 2 + 0.03, Y - 0.14, tw - 0.06, 0.03, 0.015, .coral)
            for s in [-1.0, 1.0] { d.e(x + s * (tw / 2 - 0.07), Y - 0.03, 0.04, 0.035, .mustard) }
            let hop = duckK < 0.5 ? sin(duckK / 0.5 * .pi) * 0.07 : 0, dx = x + 0.17, dy = Y - 0.3 - hop + sin(T * 2) * 0.006
            d.e(dx, dy, 0.055, 0.04, .mustard); d.e(dx + 0.035, dy - 0.045, 0.032, 0.032, .mustard)
            d.p([(dx + 0.06, dy - 0.05), (dx + 0.095, dy - 0.04), (dx + 0.06, dy - 0.03)], vc(0xf28a3a)); d.e(dx + 0.042, dy - 0.052, 0.008, 0.008, .ink)
            return
        }
        for i in 1..<4 { d.r(0, Y * 0.7 * Double(i) / 4, w, 0.006, 0, vc(0xffffff, 0.4)) }   // 타일 줄눈
        // 샤워기: 누르면 물이 쏟아지고 강아지가 목욕하러 온다
        d.l([(x - 0.16, 0), (x - 0.16, Y * 0.14), (x, Y * 0.14)], vc(0x8a98a8), 0.03)
        d.p([(x - 0.04, Y * 0.14), (x + 0.04, Y * 0.14), (x + 0.09, Y * 0.14 + 0.07), (x - 0.09, Y * 0.14 + 0.07)], showerT > 0 ? .sky : vc(0x8a98a8))
        d.r(x - 0.1, Y * 0.14 + 0.065, 0.2, 0.02, 0.01, vc(0x5a6a7a))
        // 욕조 안쪽과 물
        d.r(x - tw / 2 + 0.02, Y - 0.27, tw - 0.04, 0.24, 0.06, vc(0xd9e4ea)); d.r(x - tw / 2 + 0.03, Y - 0.25, tw - 0.06, 0.2, 0.05, water)
        // 털 말리개
        let hx = w * 0.8, hy = Y * 0.38, on = dryerK < 2.8
        d.r(hx + 0.04, hy - 0.1, 0.03, 0.05, 0.01, vc(0x8a6238))
        let dr = d.turned(hx, hy, 0.5 + (on ? sin(dryerK * 30) * 0.04 : 0))
        dr.r(-0.1, -0.06, 0.2, 0.12, 0.05, .coral); dr.r(-0.15, -0.045, 0.07, 0.09, 0.02, vc(0xb8452f)); dr.r(0.01, 0.04, 0.06, 0.15, 0.025, vc(0xb8452f)); dr.e(0.05, 0, 0.03, 0.03, white)
        if on {
            for i in 0..<3 {
                let f = (dryerK * 1.6 + Double(i) / 3).truncatingRemainder(dividingBy: 1)
                dr.l([(-0.18 - f * 0.3, -0.06 + Double(i) * 0.06), (-0.26 - f * 0.3, -0.06 + Double(i) * 0.06 + sin(f * 9) * 0.02)], vc(0xffffff, 0.8 * (1 - f)), 0.02)
            }
        }
        // 수건걸이
        let rx = min(w - 0.1, w * 0.94), sw = towelK < 1.2 ? sin(towelK * 12) * exp(-towelK * 3) * 0.3 : 0
        d.r(rx - 0.1, Y - 0.46, 0.2, 0.022, 0.01, vc(0x8a98a8))
        let tp = d.turned(rx, Y - 0.45, sw)
        tp.r(-0.075, 0, 0.15, 0.26, 0.02, .mustard); tp.r(-0.075, 0.18, 0.15, 0.03, 0, white)
    }

    private func paintLobby(_ d: Pen, _ w: Double, _ Y: Double, _ front: Bool) {
        let white = vc(0xfffaf0)
        if front {
            // 밥그릇 셋(강아지·고양이·토끼)
            let cols: [Color] = [.sky, .plum, .sage]
            for (i, fx) in bowlX.enumerated() {
                let x = w * fx, hop = clink[i] < 0.3 ? sin(clink[i] / 0.3 * .pi) * 0.04 : 0, y = Y - hop
                if bowls[i] == 1 { d.dome(x, y - 0.05, 0.055, 0.04, i == 2 ? vc(0xf28a3a) : vc(0xb5793f)); if i == 2 { d.e(x + 0.02, y - 0.085, 0.02, 0.012, vc(0x5fbf7a)) } }
                d.p([(x - 0.075, y - 0.06), (x + 0.075, y - 0.06), (x + 0.055, y), (x - 0.055, y)], cols[i]); d.r(x - 0.08, y - 0.07, 0.16, 0.022, 0.01, white)
            }
            return
        }
        // 접수대와 종: 누르면 환자들이 차례로 진찰실에 간다
        let dx = max(0.12, w * 0.06), sq = deskK < 0.3 ? sin(deskK / 0.3 * .pi) * 0.02 : 0
        d.r(dx - 0.11, Y - 0.34, 0.22, 0.34, 0.03, .sage); d.r(dx - 0.13, Y - 0.37, 0.26, 0.05, 0.02, vc(0x3f8f7c))
        Self.paw(d, dx, Y - 0.17, 0.05, vc(0xffffff, 0.7))
        d.r(dx - 0.07, Y - 0.385, 0.14, 0.02, 0.01, vc(0x5a6a7a)); d.dome(dx, Y - 0.385, 0.06, 0.06 - sq, .mustard); d.r(dx - 0.012, Y - 0.47 + sq, 0.024, 0.035, 0.01, vc(0x5a6a7a))
        if deskK < 0.6 { for s in [-1.0, 1.0] { d.l([(dx + s * 0.09, Y - 0.45), (dx + s * 0.13, Y - 0.49)], vc(0xf5c93a, 1 - deskK / 0.6), 0.015) } }
        // 기다리는 긴 의자
        let b0 = w * 0.13, b1 = w * 0.49
        for x in [b0 + 0.04, b1 - 0.07] { d.r(x, Y - 0.14, 0.03, 0.14, 0, vc(0x8a6238)) }
        d.r(b0, Y - 0.34, b1 - b0, 0.16, 0.04, vc(0xddb987)); d.r(b0 - 0.01, Y - 0.17, b1 - b0 + 0.02, 0.05, 0.02, .beech)
        for (i, fx) in benchX.enumerated() { d.r(w * fx - 0.08, Y - 0.2, 0.16, 0.045, 0.02, [Color.coral, .mustard, .sky][i]) }
        // 어항: 누르면 물고기가 달아나고 고양이가 구경 온다
        let ax = w * 0.31, ay = Y * 0.3, dart = tankK < 1.2 ? exp(-tankK * 3) : 0
        d.r(ax - 0.2, ay + 0.1, 0.4, 0.03, 0.01, .beech); d.r(ax - 0.18, ay - 0.11, 0.36, 0.21, 0.03, vc(0x8fd0e8)); d.r(ax - 0.18, ay - 0.11, 0.36, 0.03, 0.015, vc(0xcfeaf4))
        d.r(ax - 0.17, ay + 0.075, 0.34, 0.025, 0, vc(0xe8cf9a))
        for (i, s) in [1.0, -1.0].enumerated() {
            let x = ax + sin(T * (0.7 + Double(i) * 0.3) + Double(i) * 2 + dart * 9) * 0.11, y = ay - 0.01 + Double(i) * 0.05 + sin(T * 1.3 + Double(i)) * 0.01
            let dir = cos(T * (0.7 + Double(i) * 0.3) + Double(i) * 2 + dart * 9) * s > 0 ? 1.0 : -1.0, c: Color = i == 0 ? .coral : .mustard
            d.e(x, y, 0.035, 0.02, c); d.p([(x - dir * 0.03, y), (x - dir * 0.06, y - 0.02), (x - dir * 0.06, y + 0.02)], c); d.e(x + dir * 0.018, y - 0.004, 0.005, 0.005, .ink)
        }
        for sx in [-0.13, 0.12] { d.turned(ax + sx, ay + 0.075, sin(T * 1.2 + sx * 9) * 0.15).e(0, -0.045, 0.012, 0.045, vc(0x5fbf7a)) }
        for i in 0..<3 { let f = (T * 0.5 + Double(i) / 3).truncatingRemainder(dividingBy: 1); d.e(ax + 0.06 + Double(i) * 0.012, ay + 0.06 - f * 0.14, 0.008, 0.008, vc(0xffffff, 0.8 * (1 - f))) }
        // 앵무새 횃대
        let px = w * 0.57
        d.l([(px, 0), (px, Y - 0.74)], vc(0x8a6238), 0.012); Pen(g: d.turned(px, Y - 0.56, .pi).g, k: m).arc(0, 0, 0.18, vc(0x8a6238), 0.018)
        d.r(px - 0.12, Y - 0.57, 0.24, 0.025, 0.012, vc(0xc99a62))
        // 밥 종: 누르면 모두 밥 먹으러 모인다
        let bx = w * 0.68, by = Y * 0.36, sway = mealK < 2 ? sin(mealK * 17) * exp(-mealK * 2.2) * 0.5 : 0
        d.r(bx - 0.07, by - 0.11, 0.14, 0.025, 0.01, .walnut); d.r(bx - 0.012, by - 0.11, 0.024, 0.05, 0, .walnut)
        let bp = d.turned(bx, by - 0.07, sway)
        bp.p([(-0.035, 0.02), (0.035, 0.02), (0.07, 0.13), (-0.07, 0.13)], .mustard); bp.e(0, 0.03, 0.036, 0.03, .mustard); bp.r(-0.08, 0.12, 0.16, 0.022, 0.01, vc(0xd9a441))
        let cp = d.turned(bx, by - 0.02, -sway * 1.5)
        cp.l([(0, 0.1), (0, 0.2)], .coral, 0.012); cp.e(0, 0.21, 0.018, 0.018, .coral)
        // 작은 화덕과 냄비
        let sx = min(w - 0.1, w * 0.96), lid = potK < 1.5 ? abs(sin(potK * 16)) * 0.02 : 0
        d.r(sx - 0.1, Y - 0.28, 0.2, 0.28, 0.03, vc(0x5c6167)); d.r(sx - 0.12, Y - 0.31, 0.24, 0.05, 0.02, vc(0x3f4347)); d.r(sx - 0.06, Y - 0.18, 0.12, 0.1, 0.02, vc(0xe89a4a, 0.5 + 0.3 * sin(T * 6)))
        if dolls[nurse].prop != 2 {
            d.r(sx - 0.08, Y - 0.41, 0.16, 0.1, 0.025, .coral); d.r(sx - 0.11, Y - 0.39, 0.22, 0.022, 0.01, vc(0xb8452f))
            d.r(sx - 0.085, Y - 0.425 - lid, 0.17, 0.025, 0.012, vc(0xb8452f)); d.e(sx, Y - 0.435 - lid, 0.018, 0.014, .mustard)
        }
    }

    // MARK: 손에 든 것, 하는 일, 날아가는 것

    static func heart(_ d: Pen, _ x: Double, _ y: Double, _ s: Double, _ c: Color) {
        for sg in [-1.0, 1.0] { d.e(x + sg * s * 0.48, y - s * 0.3, s * 0.56, s * 0.56, c) }
        d.p([(x - s, y - s * 0.08), (x + s, y - s * 0.08), (x, y + s * 1.05)], c)
    }
    static func paw(_ d: Pen, _ x: Double, _ y: Double, _ s: Double, _ c: Color) {
        d.e(x, y + s * 0.3, s * 0.56, s * 0.46, c)
        for (dx, dy) in [(-0.64, -0.14), (-0.24, -0.56), (0.24, -0.56), (0.64, -0.14)] { d.e(x + dx * s, y + dy * s, s * 0.21, s * 0.26, c) }
    }
    /// 0 뼈다귀, 1 물고기, 2 당근
    private static func snack(_ d: Pen, _ kind: Int, _ x: Double, _ y: Double, _ s: Double, _ tint: Color? = nil) {
        switch kind {
        case 0:
            let c = tint ?? vc(0xfff3d6)
            d.r(x - s * 0.7, y - s * 0.17, s * 1.4, s * 0.34, s * 0.1, c)
            for sx in [-1.0, 1.0] { for sy in [-1.0, 1.0] { d.e(x + sx * s * 0.74, y + sy * s * 0.2, s * 0.25, s * 0.25, c) } }
        case 1:
            let c = tint ?? vc(0x7fb6d6)
            d.e(x + s * 0.15, y, s * 0.72, s * 0.38, c); d.p([(x - s * 0.45, y), (x - s, y - s * 0.4), (x - s, y + s * 0.4)], c)
            d.e(x + s * 0.5, y - s * 0.08, s * 0.08, s * 0.08, tint == nil ? .ink : vc(0xffffff))
        default:
            d.p([(x - s * 0.9, y), (x + s * 0.4, y - s * 0.34), (x + s * 0.4, y + s * 0.34)], tint ?? vc(0xf28a3a))
            for a in [-0.5, 0.0, 0.5] { d.turned(x + s * 0.4, y, a + .pi / 2).e(0, -s * 0.3, s * 0.1, s * 0.3, tint ?? vc(0x5fbf7a)) }
        }
    }
    private static func lantern(_ d: Pen, _ x: Double, _ y: Double, _ lit: Bool) {
        Pen(g: d.g, k: d.k).arc(x, y - 0.07, 0.035, vc(0x5a6a7a), 0.012)
        d.r(x - 0.05, y - 0.07, 0.1, 0.025, 0.01, vc(0x3f4656)); d.r(x - 0.04, y - 0.05, 0.08, 0.1, 0.02, lit ? vc(0xffe08a) : vc(0xf5d98a))
        d.e(x, y - 0.005, 0.018, 0.028, lit ? vc(0xfffbe6) : vc(0xf28a3a)); d.r(x - 0.05, y + 0.045, 0.1, 0.025, 0.01, vc(0x3f4656))
    }

    override func busy(_ g: GraphicsContext, _ n: Int, _ h: Double, _ t: Double, _ hands: inout [(Double, Double)]) {
        let twid = h * 0.14, ty = -h * 0.56
        switch n {
        case 0:   // 진료 기록 적기
            let bx = -twid - h * 0.16, by = ty + h * 0.12
            g.fill(hbox(bx - h * 0.1, by - h * 0.12, h * 0.2, h * 0.26, h * 0.02), with: .color(vc(0xc99a62)))
            g.fill(hbox(bx - h * 0.08, by - h * 0.08, h * 0.16, h * 0.2, h * 0.01), with: .color(vc(0xfffaf0)))
            g.fill(hbox(bx - h * 0.04, by - h * 0.14, h * 0.08, h * 0.04, h * 0.01), with: .color(vc(0x5a6a7a)))
            for i in 0..<3 { g.fill(hbox(bx - h * 0.06, by - h * 0.04 + Double(i) * h * 0.05, h * 0.12, h * 0.012), with: .color(vc(0x2f3b55, 0.4))) }
            hands[0] = (bx - h * 0.1, by + h * 0.08)
            hands[1] = (bx + h * 0.04 + cos(t * 7) * h * 0.03, by + h * 0.02 + sin(t * 5) * h * 0.02)
        case 1:   // 약절구 젓기
            let hx = -twid - h * 0.2 + cos(t * 7) * h * 0.05, hy = ty + h * 0.12 + sin(t * 7) * h * 0.03
            hands[0] = (hx, hy)
            g.stroke(hseg(hx, hy, hx - h * 0.2, hy + h * 0.2), with: .color(vc(0xcfd6dc)), style: StrokeStyle(lineWidth: h * 0.05, lineCap: .round))
        case 2:   // 냄비 젓기
            let hx = twid + h * 0.2 + cos(t * 5) * h * 0.05, hy = ty + h * 0.04 + sin(t * 5) * h * 0.02
            hands[1] = (hx, hy)
            g.stroke(hseg(hx, hy, hx + h * 0.14, hy + h * 0.2), with: .color(vc(0xb58a58)), style: StrokeStyle(lineWidth: h * 0.035, lineCap: .round))
        default:  // 솔로 쓱쓱 씻기기
            let hx = -twid - h * 0.26 + cos(t * 6) * h * 0.08, hy = ty + h * 0.2 + sin(t * 12) * h * 0.02
            hands[0] = (hx, hy)
            g.fill(hbox(hx - h * 0.1, hy - h * 0.02, h * 0.16, h * 0.07, h * 0.02), with: .color(.mustard))
            g.fill(hbox(hx - h * 0.1, hy + h * 0.04, h * 0.16, h * 0.04, h * 0.01), with: .color(vc(0xfffaf0)))
        }
    }

    override func carry(_ g: GraphicsContext, _ prop: Int, _ h: Double) {
        let d = Pen(g: g, k: h)
        switch prop {
        case 1:   // 갓 지은 약병과 숟가락
            let c: Color = [.coral, .mustard, .plum][brew]
            d.r(-0.09, -0.12, 0.18, 0.2, 0.04, vc(0xe9f4f6)); d.r(-0.09, -0.05, 0.18, 0.13, 0.04, c); d.r(-0.04, -0.19, 0.08, 0.08, 0.02, vc(0xe9f4f6)); d.r(-0.05, -0.22, 0.1, 0.04, 0.015, vc(0xb58a58))
            Self.heart(d, 0, 0.0, 0.035, vc(0xffffff, 0.8))
        case 2:   // 김 나는 밥 냄비
            d.r(-0.15, -0.11, 0.3, 0.14, 0.03, .coral); d.r(-0.2, -0.09, 0.4, 0.03, 0.015, vc(0xb8452f)); d.e(0, -0.11, 0.15, 0.03, vc(0xf5c26a))
            for i in 0..<2 { let f = (T * 0.8 + Double(i) * 0.5).truncatingRemainder(dividingBy: 1); d.e(Double(i) * 0.1 - 0.05, -0.14 - f * 0.2, 0.03 + f * 0.03, 0.03 + f * 0.03, vc(0xffffff, 0.6 * (1 - f))) }
        case 3: Self.lantern(Pen(g: g, k: h * 2.2), 0, 0.02, true)   // 등불
        case 4:   // 구급 가방
            d.r(-0.17, -0.12, 0.34, 0.24, 0.05, vc(0xfffaf0)); Pen(g: g, k: h).arc(0, -0.12, 0.08, vc(0x5a6a7a), 0.03)
            Self.heart(d, 0, -0.01, 0.07, .coral)
        case 5:   // 따뜻한 차
            d.r(-0.08, -0.08, 0.16, 0.15, 0.03, .sky); d.e(0, -0.08, 0.08, 0.02, vc(0xc98a4a))
            let f = (T * 0.8).truncatingRemainder(dividingBy: 1); d.e(0, -0.12 - f * 0.16, 0.03 + f * 0.02, 0.03 + f * 0.02, vc(0xffffff, 0.6 * (1 - f)))
        default:  // 청진기를 대 본다
            d.l([(-stethDir * 0.3, 0.14), (-stethDir * 0.1, 0.1), (0, 0)], vc(0x5a6a7a), 0.03)
            let pulse = 1 + abs(sin(beatK * 9)) * 0.25
            d.e(0, 0, 0.07 * pulse, 0.07 * pulse, .mustard); d.e(0, 0, 0.04, 0.04, vc(0xfff3c4))
        }
    }

    override func paintToss(_ g: GraphicsContext, _ kind: Int) {
        let d = Pen(g: g, k: m)
        switch kind {
        case 0: Self.snack(d, 0, 0, 0, 0.055)                 // 뼈다귀 과자
        case 1:                                               // 약 한 숟갈
            d.e(0, 0, 0.045, 0.03, [Color.coral, .mustard, .plum][brew]); d.l([(0.03, 0), (0.1, -0.03)], vc(0xcfd6dc), 0.018)
        case 2: d.r(-0.035, -0.035, 0.07, 0.07, 0.012, vc(0xe8c07a)); for x in [-0.014, 0.014] { d.e(x, 0, 0.006, 0.006, vc(0xb5793f)) }   // 크래커
        case 3: Self.snack(d, 2, 0, 0, 0.07)                  // 당근
        default:                                              // 풀려 날아가는 붕대
            d.l([(-0.08, 0.02), (-0.03, -0.03), (0.03, 0.03), (0.08, -0.02)], vc(0xfffdf6), 0.035)
        }
    }

    // MARK: 동물들(발밑이 원점. 환자 셋은 앞을 보고 앉은 봉제 인형 같은 모습)

    private func pet(_ g0: GraphicsContext, _ v: HView, _ who: Int) {
        let c = v.c, state = care[who], well = state == 2
        let fur = who == dog ? vc(0xdba869) : who == cat ? vc(0x9aa6b8) : vc(0xfbf6ea)
        let deep = who == dog ? vc(0x9a6a44) : who == cat ? vc(0x6f7c94) : vc(0xd9cdb8)
        let pale = who == rabbit ? vc(0xffffff) : vc(0xfff6e6), pink = vc(0xf2a6b8), white = vc(0xfffdf6)
        let tucked = (v.pose == .sleep || v.pose == .soak) && !v.moving && !v.held
        let puff = min(1, fluff[who] / 1.5), pop = cureK[who] < 0.6 ? sin(cureK[who] / 0.6 * .pi) * 0.16 : 0
        var g = g0
        g.translateBy(x: 0, y: -c * (v.moving ? abs(sin(v.t * 11)) * 0.18 : 0))
        g.scaleBy(x: 1 + pop, y: 1 + pop)
        let d = Pen(g: g, k: c)
        if !tucked {
            let lively = state > 0 && !v.asleep, wag = sin(v.t * (lively ? 13 : 3)) * (lively ? 0.45 : 0.1)
            switch who {
            case dog: d.turned(-0.34, -0.36, -0.8 + wag).r(-0.07, -0.56, 0.14, 0.56, 0.07, deep)
            case cat: d.l([(-0.36, -0.2), (-0.7, -0.3), (-0.74 + wag * 0.3, -0.86)], deep, 0.14)
            default: d.e(-0.44, -0.26, 0.17, 0.17, white)
            }
            if puff > 0 { for i in 0..<10 { let a = Double(i) / 10 * TAU; d.e(cos(a) * 0.42, -0.45 + sin(a) * 0.4, 0.2 * puff, 0.2 * puff, fur) } }
            d.r(-0.44, -0.9, 0.88, 0.9, 0.38, fur); d.e(0, -0.36, 0.25, 0.3, pale)
            for s in [-1.0, 1.0] { d.e(s * 0.27, -0.06, 0.18, 0.1, deep) }
            if who == rabbit, !well {   // 깁스한 발
                d.r(0.06, -0.36, 0.4, 0.38, 0.13, white)
                for y in [-0.25, -0.14] { d.l([(0.12, y), (0.4, y)], vc(0xc3ccd6), 0.03) }
            }
            if who == cat, !well {      // 목도리
                d.r(-0.44, -0.98, 0.88, 0.22, 0.1, .coral); d.r(0.12, -0.9, 0.2, 0.44, 0.07, .coral); d.r(0.12, -0.6, 0.2, 0.05, 0, vc(0xfffaf0))
            }
        }
        // 머리
        let up = v.act == .startle
        var tilt = !tucked && state == 0 ? 0.1 : 0.0
        if v.act == .tilt { tilt = sin(v.actT * 3.4) * 0.34 * min(1, (2.6 - v.actT) / 0.4) }
        if tucked, v.pose == .sleep, v.asleep { tilt = 0.22 }
        let h = d.turned(0, tucked ? -0.52 : -1.24, tilt)
        switch who {
        case dog: for s in [-1.0, 1.0] { h.e(s * 0.56, up ? -0.12 : 0.08, 0.17, 0.36, deep, s * (up ? 0.9 : 0.2)) }
        case cat:
            for s in [-1.0, 1.0] { h.p([(s * 0.58, -0.14), (s * 0.5, -0.76), (s * 0.1, -0.44)], fur); h.p([(s * 0.47, -0.3), (s * 0.45, -0.6), (s * 0.26, -0.44)], pink) }
        default:
            for s in [-1.0, 1.0] {
                let flop = s > 0 && state == 0 && !up   // 아플 때는 한쪽 귀가 축 처진다
                let e = h.turned(s * 0.26, -0.4, flop ? 1.9 : s * 0.14 + (v.moving ? sin(v.t * 11) * 0.12 : 0))
                e.e(0, -0.42, 0.15, 0.46, fur); e.e(0, -0.42, 0.07, 0.32, pink)
            }
        }
        if puff > 0 { for i in 0..<9 { let a = Double(i) / 9 * TAU; h.e(cos(a) * 0.52, sin(a) * 0.46, 0.17 * puff, 0.17 * puff, fur) } }
        h.e(0, 0, 0.6, 0.54, fur)
        if who == dog { h.e(-0.27, -0.08, 0.2, 0.22, deep.opacity(0.5)) }
        h.e(0, 0.2, 0.3, 0.22, pale)
        for s in [-1.0, 1.0] {
            if v.asleep {
                var e = Path(); e.addArc(center: CGPoint(x: s * 0.27 * c, y: -0.06 * c), radius: c * 0.09, startAngle: .radians(0.2), endAngle: .radians(.pi - 0.2), clockwise: false)
                h.g.stroke(e, with: .color(.ink), style: StrokeStyle(lineWidth: max(1.2, c * 0.05), lineCap: .round))
            } else {
                let big = up ? 1.5 : 1.0
                h.e(s * 0.27, -0.06, 0.075 * big, 0.095 * big, .ink); h.e(s * 0.27 - 0.02, -0.09, 0.025, 0.025, .white)
                if state == 0, !up { h.l([(s * 0.42, -0.19), (s * 0.16, -0.28)], Color.ink.opacity(0.75), 0.04) }   // 시무룩한 눈썹
            }
            if well { h.e(s * 0.43, 0.13, 0.1, 0.06, vc(0xe9867a, 0.45)) }
            if who == cat { for y in [0.0, 0.08] { h.l([(s * 0.32, 0.18 + y), (s * 0.66, 0.14 + y * 2)], Color.ink.opacity(0.35), 0.02) } }
        }
        let sniff = who == cat && !well
        if sniff { h.e(0, 0.12, 0.12, 0.1, vc(0xe8604a, 0.3 + 0.2 * sin(v.t * 3))) }
        h.e(0, 0.12, who == dog ? 0.1 : 0.065, who == dog ? 0.07 : 0.05, who == dog ? .ink : (sniff ? .coral : pink))
        if v.act == .munch { h.e(0, 0.3, 0.09, 0.04 + 0.05 * abs(sin(v.actT * 9)), .ink) }
        else if up { h.e(0, 0.31, 0.06, 0.07, .ink) }
        else {
            var mo = Path()
            if state > 0 || v.asleep { mo.addArc(center: CGPoint(x: 0, y: 0.2 * c), radius: c * 0.13, startAngle: .radians(0.5), endAngle: .radians(.pi - 0.5), clockwise: false) }
            else { mo.addArc(center: CGPoint(x: 0, y: 0.42 * c), radius: c * 0.13, startAngle: .radians(.pi + 0.5), endAngle: .radians(TAU - 0.5), clockwise: false) }
            h.g.stroke(mo, with: .color(.ink), style: StrokeStyle(lineWidth: max(1.2, c * 0.05), lineCap: .round))
        }
        if !well {   // 아픈 데
            switch who {
            case dog:   // 머리에 감은 붕대
                let b = h.turned(0, -0.3, -0.16)
                b.r(-0.6, -0.11, 1.2, 0.22, 0.08, white); b.l([(-0.5, 0), (0.5, 0)], vc(0xc3ccd6), 0.025)
                b.p([(0.36, -0.1), (0.64, -0.36), (0.52, -0.06)], white); b.p([(0.4, -0.1), (0.74, -0.14), (0.52, 0.02)], white)
            case cat:   // 얼음주머니
                h.e(0.06, -0.52, 0.3, 0.2, .sky); h.r(0.0, -0.8, 0.12, 0.12, 0.03, vc(0x3a82b8)); h.e(-0.02, -0.57, 0.1, 0.05, vc(0xffffff, 0.5))
            default:    // 반창고
                let b = h.turned(-0.3, -0.3, 0.6); b.r(-0.17, -0.065, 0.34, 0.13, 0.05, vc(0xf5c9a0)); b.r(-0.05, -0.065, 0.1, 0.13, 0, vc(0xfffaf0))
            }
        }
        if tucked, v.pose == .soak { for (x, y, r) in [(-0.3, -0.5, 0.2), (0.05, -0.62, 0.26), (0.36, -0.48, 0.18)] { h.e(x, y, r, r, vc(0xffffff, 0.95)) } }
    }

    private func bird(_ g: GraphicsContext, _ v: HView) {
        let c = v.c, d = Pen(g: g, k: c), green = vc(0x5fbf7a), fly = v.moving || v.held
        d.p([(-0.2, -0.5), (-0.75, 0.25), (-0.42, 0.3), (-0.05, -0.3)], .sky); d.p([(-0.1, -0.45), (-0.48, 0.36), (-0.22, 0.36), (0.04, -0.3)], .coral)
        if !fly { for x in [-0.08, 0.18] { d.l([(x, -0.2), (x, 0), (x + 0.1, 0)], .mustard, 0.07) } }
        d.e(0.02, -0.72, 0.42, 0.58, green); d.e(0.12, -0.6, 0.24, 0.36, vc(0x9fdca8))
        if fly { let f = sin(v.t * 16); d.p([(-0.3, -0.9), (0.24, -0.9), (-0.3, -0.9 - 1.1 * f)], .sky); d.p([(-0.3, -0.9 - 0.75 * f), (-0.3, -0.9 - 1.1 * f), (-0.12, -0.9 - 0.8 * f)], vc(0x3a82b8)) }
        else { d.e(-0.2, -0.7, 0.24, 0.42, .sky, 0.2) }
        if v.asleep {   // 머리를 파묻고 잔다
            d.e(0.06, -1.14, 0.36, 0.32, .coral); d.p([(0.3, -1.12), (0.5, -1.02), (0.3, -0.96)], .mustard)
            var e = Path(); e.addArc(center: CGPoint(x: c * 0.12, y: -c * 1.16), radius: c * 0.08, startAngle: .radians(0.2), endAngle: .radians(.pi - 0.2), clockwise: false)
            g.stroke(e, with: .color(.ink), style: StrokeStyle(lineWidth: 1.2, lineCap: .round))
            return
        }
        var hg = g
        hg.translateBy(x: c * 0.1, y: -c * 1.3)
        if v.act == .tilt { hg.rotate(by: .radians(sin(v.actT * 9) * 0.28 * min(1, (2.6 - v.actT) / 0.4))) }
        let h = Pen(g: hg, k: c)
        let open = v.act == .munch || v.act == .tilt ? abs(sin(v.actT * 9)) * 0.16 : (ouchK < 0.6 ? 0.18 : 0)
        h.p([(-0.1, -0.28), (-0.34, -0.66), (0.08, -0.34)], .mustard)
        h.e(0, 0, 0.38, 0.36, .coral); h.e(0.14, 0.02, 0.2, 0.2, vc(0xfffaf0))
        h.p([(0.24, -0.16 - open * 0.3), (0.62, -0.06 - open), (0.56, 0.2 - open), (0.26, 0.08)], .mustard)
        h.p([(0.24, 0.1), (0.5, 0.12 + open), (0.26, 0.26)], vc(0xe0a52a))
        let k = v.act == .startle ? 1.5 : 1.0
        h.e(0.12, -0.04, 0.06 * k, 0.075 * k, .ink); h.e(0.1, -0.06, 0.02, 0.02, .white)
    }

    // MARK: 마을에 놓이는 그림(문 앞에서 손 흔드는 식구들. 100×100 칸, 땅은 y≈86)

    static func icon(_ g: GraphicsContext, _ t: Double) {
        let d = Pen(g: g, k: 1), skin = vc(0xf0d9b5), white = vc(0xfbf9f2), hair = vc(0x8a5c36)
        // 수의사 선생님
        let b = abs(sin(t * 2.2)) * 2
        d.e(15, 89, 11, 2.4, vc(0x2f3b55, 0.12))
        d.p([(5, 88), (9, 66 - b), (21, 66 - b), (25, 88)], white); d.p([(11.5, 66 - b), (15, 73 - b), (18.5, 66 - b)], .sage); d.e(15, 75 - b, 1.5, 1.5, .mustard)
        d.e(15, 59 - b, 8.4, 8.2, hair); d.e(15, 50.5 - b, 3.4, 3.2, hair); d.e(15, 60 - b, 7.4, 7.4, skin); d.dome(15, 56 - b, 7.2, 4.4, hair)
        for s in [-1.0, 1.0] { d.e(15 + s * 2.8, 60 - b, 0.9, 1.2, .ink); g.stroke(ellipsePath(15 + s * 2.8, 60 - b, 2.1, 2.1), with: .color(.ink), lineWidth: 0.7) }
        d.e(27, 70 - b + sin(t * 9) * 1.6, 2.2, 2.2, skin)
        // 붕대 감은 강아지가 폴짝
        let h = abs(sin(t * 2.6 + 1)) * 5, fur = vc(0xdba869), deep = vc(0x9a6a44)
        d.e(84, 89, 9, 2, vc(0x2f3b55, 0.12))
        d.turned(77, 82 - h, -0.8 + sin(t * 12) * 0.4).r(-1, -7, 2, 7, 1, deep)
        d.r(77.5, 75 - h, 13, 13, 5.5, fur); d.e(84, 83 - h, 3.6, 4.2, vc(0xfff6e6))
        for s in [-1.0, 1.0] { d.e(84 + s * 7.6, 69 - h, 2.4, 5, deep, s * 0.2) }
        d.e(84, 68 - h, 8.2, 7.4, fur); d.e(84, 71 - h, 4, 3, vc(0xfff6e6)); d.e(84, 69.8 - h, 1.4, 1, .ink)
        d.turned(84, 64 - h, -0.16).r(-8.2, -1.5, 16.4, 3, 1, vc(0xfffdf6))
        for s in [-1.0, 1.0] { d.e(84 + s * 3.6, 67.4 - h, 1, 1.3, .ink) }
        // 문 위를 맴도는 앵무새
        let gx = 50 + sin(t * 0.9) * 16, gy = 26 + cos(t * 1.8) * 4, f = sin(t * 9) * 5
        d.p([(gx - 3, gy), (gx - 10, gy + 3), (gx - 3, gy + 2)], .sky)
        d.e(gx, gy, 5, 3, vc(0x5fbf7a)); d.e(gx + 4, gy - 1.5, 2.8, 2.6, .coral); d.p([(gx - 3, gy - 1), (gx + 2, gy - 1), (gx - 2, gy - 7 - f)], .sky)
        d.p([(gx + 6, gy - 2.4), (gx + 9.4, gy - 1), (gx + 6, gy)], .mustard); d.e(gx + 4.6, gy - 2, 0.6, 0.6, .ink)
    }
}
