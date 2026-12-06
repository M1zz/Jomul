import SwiftUI

// 빵집 — "소꿉 마을"의 건물 놀이.
// 제빵사 아저씨·점원 누나·단골 아이·할머니 손님·강아지가 아침·낮·저녁·밤을 산다.
// 방: 0 옥상 텃밭(굴뚝·빨랫줄·딸기 화분), 1 살림집 부엌 겸 식탁, 2 침실, 3 빵 굽는 방(화덕·반죽대), 4 밀가루 창고, 5 가게(진열장·계산대·문 종)
// 확인용: JOMUL_PLAY=bakery, JOMUL_HOUSE=0…3(때),
//   JOMUL_HOUSE_STORY=oven|alarm|cake|door|till|bread|dough|flour|cookie|bear|tea|water|berry|chimney|laundry|tools|jars|roof|hug|bun|gift|dance|pet

extension Play {
    static let bakery = Play(id: "bakery", name: "빵집", hint: "빵 굽는 냄새가 나는 빵집을 들여다봐요.",
                             make: { BakeryModel() }, icon: BakeryModel.icon)
}

final class BakeryModel: HouseModel {
    // 등장인물과 방 번호
    private let baker = 0, clerk = 1, kid = 2, granny = 3, dog = 4
    private let roof = 0, dining = 1, bedroom = 2, bake = 3, store = 4, shop = 5
    private let seats = [0.14, 0.33, 0.6]
    private let cakeX = 0.465, chairX = 0.87

    // 물건들(숫자는 누른 뒤 지난 시간. 9는 가만히 있는 상태)
    private var oven = 0, ovenT = 0.0, glow = 0.2, dingK = 9.0, pokeK = 9.0, smell = 0.0, acc = 0.0, smokeAcc = 0.0   // oven: 0 식음, 1 불 넣음, 2 굽는 중, 3 다 구워짐
    private var shape = 0, doughK = 9.0, toolK = [9.0, 9.0, 9.0]                                                  // shape: 0 반죽 덩이, 1 식빵, 2 꽈배기, 3 곰빵
    private var sackK = 9.0, floury = 0.0, sneezeIn = 0.0, sneezeN = 0, sneezeK = 9.0, jarK = [9.0, 9.0, 9.0], cookieK = 9.0
    private var stock = 3, stockK = 9.0, breadK = 9.0, doorK = 9.0, tillK = 9.0, queue: [Int] = [], saleAcc = 0.0, queueT = 0.0
    private var deco = 0, cut = false, cakeK = 9.0, flame = false, plates = [0, 1, 0], clink = [9.0, 9.0, 9.0], teaK = 9.0, chairK = 9.0, munchAcc = 0.0
    private var alarmK = 9.0, bearK = 9.0, bearFly = 0.0, bearOut = false
    private var puffK = 9.0, flap = [9.0, 9.0, 9.0], berries = 1, grow = 9.0, growAcc = 0.0, leafK = 9.0, canK = 9.0, pourAcc = 0.0, watchAcc = 0.0, lineAcc = 0.0

    // MARK: 등장인물·방·하루

    override func build() {
        let white = vc(0xfbf6ea), brown = vc(0x7a4f2c), gray = vc(0xd9d6d0)
        ground = (0xf0c898, 0xf7dcb8)
        cast = [
            // 제빵사 아저씨: 흰 옷에 하늘색 앞치마, 빨간 목수건, 높은 요리사 모자, 콧수염
            .person(tall: 0.44, voice: 174.6, HLook(
                robe: 0xfbf6ea,
                trim: { g, h in
                    g.fill(hbox(-h * 0.3, -h * 0.34, h * 0.6, h * 0.34), with: .color(vc(0x8fbfd8)))
                    g.fill(hbox(-h * 0.3, -h * 0.36, h * 0.6, h * 0.035), with: .color(vc(0x6aa3c2)))
                    g.fill(hpoly([(-h * 0.1, -h * 0.56), (h * 0.1, -h * 0.56), (0, -h * 0.42)]), with: .color(.coral))
                },
                hat: { g, r in
                    g.fill(hbox(-r * 0.72, -r * 1.7, r * 1.44, r * 1.0, r * 0.2), with: .color(white))
                    for (x, y, k) in [(-0.52, -1.72, 0.5), (0.0, -1.9, 0.56), (0.52, -1.72, 0.5)] { g.fill(ellipsePath(r * x, r * y, r * k, r * k), with: .color(white)) }
                    g.fill(hbox(-r * 0.8, -r * 0.98, r * 1.6, r * 0.3, r * 0.1), with: .color(vc(0xe3dccb)))
                },
                face: { g, r in
                    for s in [-1.0, 1.0] { g.fill(ellipsePath(s * r * 0.24, r * 0.34, r * 0.3, r * 0.12, s * 0.3), with: .color(brown)) }
                })),
            // 점원 누나: 분홍 원피스에 흰 앞치마, 올림머리와 빨간 리본
            .person(tall: 0.4, voice: 392, HLook(
                robe: 0xf08fa6,
                trim: { g, h in
                    g.fill(hbox(-h * 0.12, -h * 0.4, h * 0.24, h * 0.4, h * 0.05), with: .color(white))
                    g.fill(hbox(-h * 0.3, -h * 0.05, h * 0.6, h * 0.05), with: .color(vc(0xd96a86)))
                    g.fill(ellipsePath(0, -h * 0.22, h * 0.035, h * 0.035), with: .color(vc(0xf08fa6)))
                },
                back: { g, r in
                    g.fill(ellipsePath(0, -r * 0.1, r * 1.12, r * 1.08), with: .color(brown))
                    g.fill(ellipsePath(0, -r * 1.12, r * 0.46, r * 0.42), with: .color(brown))
                },
                top: { g, r in
                    var c = g; c.clip(to: ellipsePath(0, 0, r, r))
                    c.fill(ellipsePath(-r * 0.3, -r * 0.82, r * 1.0, r * 0.5, -0.25), with: .color(brown))
                },
                hat: { g, r in
                    for s in [-1.0, 1.0] { g.fill(hpoly([(0, -r * 0.82), (s * r * 0.5, -r * 1.08), (s * r * 0.5, -r * 0.6)]), with: .color(.coral)) }
                    g.fill(ellipsePath(0, -r * 0.82, r * 0.12, r * 0.12), with: .color(vc(0xb8452f)))
                })),
            // 단골 아이: 파란 줄무늬 옷, 빨간 야구 모자
            .person(tall: 0.3, voice: 523.25, HLook(
                robe: 0x4fa3dc,
                trim: { g, h in
                    for y in [-0.12, -0.28, -0.44] { g.fill(hbox(-h * 0.3, h * y, h * 0.6, h * 0.06), with: .color(white)) }
                },
                top: { g, r in
                    var c = g; c.clip(to: ellipsePath(0, 0, r, r))
                    c.fill(ellipsePath(0, -r * 0.8, r * 1.1, r * 0.5), with: .color(vc(0x3a2c22)))
                },
                hat: { g, r in
                    var c = g; c.clip(to: Path(CGRect(x: -r * 1.2, y: -r * 1.4, width: r * 2.4, height: r * 0.92)))
                    c.fill(ellipsePath(0, -r * 0.5, r * 1.02, r * 0.78), with: .color(.coral))
                    g.fill(hbox(r * 0.1, -r * 0.6, r * 1.15, r * 0.2, r * 0.1), with: .color(vc(0xb8452f)))
                    g.fill(ellipsePath(0, -r * 1.26, r * 0.12, r * 0.1), with: .color(white))
                })),
            // 할머니 손님: 보라색 옷에 크림색 숄, 은빛 쪽머리, 동그란 안경
            .person(tall: 0.37, voice: 293.66, HLook(
                robe: 0x9a7fd0,
                trim: { g, h in
                    g.fill(hpoly([(-h * 0.3, -h * 0.6), (h * 0.3, -h * 0.6), (h * 0.2, -h * 0.36), (0, -h * 0.26), (-h * 0.2, -h * 0.36)]), with: .color(vc(0xf6e6b8)))
                    g.fill(ellipsePath(0, -h * 0.3, h * 0.03, h * 0.03), with: .color(.mustard))
                    for x in [-0.14, 0.0, 0.14] { g.fill(ellipsePath(h * x, -h * 0.1, h * 0.022, h * 0.022), with: .color(vc(0xc9b6ee))) }
                },
                back: { g, r in g.fill(ellipsePath(0, -r * 1.02, r * 0.5, r * 0.44), with: .color(gray)) },
                top: { g, r in
                    var c = g; c.clip(to: ellipsePath(0, 0, r, r))
                    c.fill(ellipsePath(0, -r * 0.86, r * 1.15, r * 0.52), with: .color(gray))
                },
                face: { g, r in
                    for s in [-1.0, 1.0] { g.stroke(ellipsePath(s * r * 0.38, r * 0.05, r * 0.26, r * 0.26), with: .color(vc(0x5a4a7a)), lineWidth: max(1, r * 0.08)) }
                    g.stroke(hseg(-r * 0.12, r * 0.05, r * 0.12, r * 0.05), with: .color(vc(0x5a4a7a)), lineWidth: max(1, r * 0.08))
                })),
            // 강아지: 빵 부스러기를 노린다
            .animal(size: 0.13, speed: 1.25, roams: true,
                    say: { S.boing(392, 0.4); DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { S.boing(330, 0.4) } },
                    paint: { [unowned self] g, v in paintDog(g, v) }),
        ]
        rooms = [
            // 0 옥상 텃밭: 굴뚝 옆 걸상(연기 구경), 빨랫줄(빨래 널기), 딸기 화분(물 주기). 벽 없이 하늘이 보인다
            HRoom(wall: nil, shade: nil, walk: 0.24...0.84,
                  spots: [HSpot(0.3, .sit, lift: 0.14), HSpot(0.54, .busy(3)), HSpot(0.76, .busy(5))]),
            // 1 살림집 부엌 겸 식탁: 의자 셋과 할머니의 흔들의자
            HRoom(wall: 0xf6e2c8, window: 0.67, lamp: 0.36, lampTint: .mustard,
                  spots: seats.map { HSpot($0, .eat) } + [HSpot(chairX, .sit), HSpot(chairX, .nap, only: [granny])]),
            // 2 침실
            HRoom(wall: 0xdcd6ee, window: 0.42, lamp: 0.66, lampTint: .plum, spots: [HSpot(0.2, .sleep), HSpot(0.5, .sleep), HSpot(0.8, .sleep)]),
            // 3 빵 굽는 방: 화덕 앞, 반죽대 앞
            HRoom(wall: 0xf1d3b0, lamp: 0.52, spots: [HSpot(0.47, .busy(0)), HSpot(0.6, .busy(1))]),
            // 4 밀가루 창고
            HRoom(wall: 0xd9e6d2, window: 0.8, lamp: 0.26, lampTint: .sage),
            // 5 가게: 계산대 앞, 진열장 앞 강아지 자리
            HRoom(wall: 0xfbe9d6, lamp: 0.45, walk: 0.06...0.86, spots: [HSpot(0.64, .busy(2)), HSpot(0.13, .nap, lift: 0, only: [dog])]),
        ]
        // 세로: 옥상과 가게는 넓게 네 층. 가로: 두 층 세 칸
        layTall = HLayout(grid: [[0, 0], [1, 2], [3, 4], [5, 5]], shaft: 1, top: 0.2, bottom: 0.92)
        layWide = HLayout(grid: [[0, 1, 2], [3, 4, 5]], shaft: 1, side: 0.1, top: 0.27, bottom: 0.89)
        plan = [
            // 아침: 제빵사는 화덕, 점원은 가게를 열고, 아이는 아침을 먹고, 할머니는 흔들의자, 강아지는 화덕 방을 기웃
            [.spot(bake, 0), .spot(shop, 0), .spot(dining, 1), .spot(dining, 3), .at(bake, 0.84)],
            // 낮: 제빵사는 반죽, 점원은 계산대, 아이는 창고에서 놀고, 할머니는 옥상 화분에 물을 주고, 강아지는 가게
            [.spot(bake, 1), .spot(shop, 0), .at(store, 0.6), .spot(roof, 2), .at(shop, 0.4)],
            // 저녁: 셋이 식탁에서 저녁을 먹고, 점원은 옥상에서 빨래를 걷는다
            [.spot(dining, 0), .spot(roof, 1), .spot(dining, 1), .spot(dining, 2), .at(dining, 0.74)],
            // 밤: 2층에서 자고(할머니는 흔들의자에서 꾸벅), 강아지만 진열장 앞
            [.spot(bedroom, 0), .spot(bedroom, 1), .spot(bedroom, 2), .spot(dining, 4), .spot(shop, 1)],
        ]
        pairs = [
            HPair(kid, granny) { [unowned self] a, b in hug(a, b) },                                    // 아이와 할머니: 꼭 안아 준다
            HPair(baker, kid) { [unowned self] a, b in give(a, b, 0) { [unowned self] in fed(b) } },    // 제빵사와 아이: 갓 구운 빵 하나
            HPair(clerk, granny) { [unowned self] a, b in                                               // 점원과 할머니: 빵 봉투를 건넨다
                give(a, b, 1) { [unowned self] in hop(b); play(b, .cheer); let p = above(b); hearts(p.x, p.y, 2); S.glass(PENTA[8], 0.5) }
            },
            HPair(baker, clerk, snug: 0.36) { [unowned self] a, b in dance(a, b, [5, 7, 8, 9, 8, 7, 5]) },   // 제빵사와 점원: 덩실덩실
            HPair(dog, nil) { [unowned self] a, b in pet(a, b) },                                       // 강아지와 누구든: 쓰다듬기
        ]
    }

    override func phaseChanged() {
        oven = 0; ovenT = 0; queue = []; flame = false; deco = 0; cut = false; bearOut = false; floury = 0; sneezeN = 0; sneezeIn = 0
        plates = [[0, 1, 0], [0, 0, 0], [2, 1, 2], [0, 0, 0]][phase]
        if phase == 0 { stock = max(stock, 3); berries = max(berries, 1) }
    }
    override var busyNow: Bool { oven == 1 || oven == 2 || !queue.isEmpty || floury > 0 }

    // MARK: 자리 계산(방 너비가 화면마다 달라, 일하는 자리 옆의 물건은 그 자리에서 잰다. 길이는 m의 배수)

    private func ovenX(_ w: Double) -> Double { max(0.23, w * 0.47 - 0.42) }
    private func tableX(_ w: Double) -> Double { w * 0.6 + 0.27 }
    private func counterX(_ w: Double) -> Double { w * 0.64 + 0.27 }
    private func planterX(_ w: Double) -> Double { w * 0.76 + 0.27 }
    private func caseW(_ w: Double) -> Double { min(0.82, w * 0.33) }
    private func wm(_ room: Int) -> Double { Double(rect(room).width) / max(1, m) }
    /// 방 왼쪽에서 x(m의 배수), 바닥에서 up인 점(화면 좌표)
    private func pt(_ room: Int, _ x: Double, up: Double = 0) -> (x: Double, y: Double) {
        let r = rect(room)
        return (Double(r.minX) + x * m, Double(r.maxY) - up * m)
    }
    private var chimneyTop: (x: Double, y: Double) { pt(roof, 0.2, up: 0.66) }
    private var ovenMouth: (x: Double, y: Double) { pt(bake, ovenX(wm(bake)), up: 0.3) }

    /// 심부름을 보내되, 벌써 그 자리에 있으면 기다리지 않고 바로 한다
    @discardableResult
    private func call(_ i: Int, _ to: HPlace, stay: Double, pace: Double = 1.3, wait: Double = 0, _ then: @escaping () -> Void) -> Bool {
        let g = goal(to), d = dolls[i]
        let already = d.settled && d.goal.room == g.room && abs(d.goal.fx - g.fx) < 0.02
        guard send(i, to, stay: stay, pace: pace, wait: already ? 0 : wait, then: already ? nil : then) else { return false }
        if already { then() }
        return true
    }

    // MARK: 이야기

    /// 화덕: 불을 넣으면 제빵사가 와서 반죽을 넣고, 다 구워지면 "땡" — 냄새를 맡고 모두 가게로 모인다
    private func tapOven() {
        Haptic.buzz(6)
        guard oven == 0 else { poke(); return }
        guard !telling("bake") else { return }
        fireUp()
        if here(baker, bake), dolls[baker].goal.spot == 0 { hop(baker) }
        else { send(baker, .spot(bake, 0), stay: 10, pace: 1.3) }
    }
    private func poke() {
        pokeK = 0; S.knock(.iron, 0.3); S.squish(0.3)
        let p = ovenMouth
        for _ in 0..<5 { emit(.star, p.x + Double.random(in: -0.08...0.08) * m, p.y, vx: Double.random(in: -40...40), vy: Double.random(in: -90 ... -40), life: 0.5, size: 3) }
    }
    private func fireUp() {
        oven = 1; ovenT = 0
        S.click(true); notes([PENTA[2], PENTA[4], PENTA[5]], gap: 0.09) { S.wood($0, 0.5) }; Haptic.buzz(8)
        poke()
    }
    private func loadOven() {
        oven = 2; ovenT = 0; S.thock(); Haptic.buzz(6)
        if here(baker, bake) { hop(baker) }
    }
    private func ding() {
        oven = 3; dingK = 0; smell = 5
        S.bell(1568, 0.7); DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { S.bell(2093, 0.5) }; Haptic.buzz(9)
        let p = ovenMouth
        stars(p.x, p.y - m * 0.1, 6)
        begin(HTale(id: "bake", room: shop,
                    places: [baker: .spot(bake, 0), clerk: .spot(shop, 0), kid: .at(shop, 0.42), granny: .at(shop, 0.53), dog: .at(shop, 0.475)],
                    pace: 1.2, lead: baker, sleepy: true, beats: [
            HBeat(.there(baker, 5)) { [unowned self] in     // 화덕에서 빵 판을 꺼내 가게로
                oven = 0; S.thock(); Haptic.buzz(6)
                if free(baker) { dolls[baker].prop = 1; hop(baker) }
                move(baker, .at(shop, 0.3))
            },
            HBeat(.there(baker, 11)) { [unowned self] in    // 진열장이 가득 찬다
                dolls[baker].prop = 0; restock()
            },
            HBeat(.gathered(8)) { [unowned self] in         // 모두 모였다: 와아
                for i in present(shop) { hop(i, delay: Double(i) * 0.07); play(i, .cheer) }
                notes([PENTA[5], PENTA[7], PENTA[9]], gap: 0.09) { S.glass($0, 0.45) }
            },
            HBeat(.after(1.3)) { [unowned self] in handOut(kid) },      // 점원이 하나씩 나눠 준다
            HBeat(.after(0.6)) { [unowned self] in handOut(granny) },
            HBeat(.after(0.6)) { [unowned self] in handOut(dog) },
            HBeat(.after(0.5)) { [unowned self] in chaChing() },
            HBeat(.after(5.5)) { [unowned self] in
                for i in present(shop) { hop(i, delay: Double(i) * 0.05) }
                S.boing(523.25, 0.4); S.glass(PENTA[9], 0.4)
            },
        ]))
    }
    private func restock() {
        stock = 6; stockK = 0; Haptic.buzz(7)
        notes([4, 5, 6, 7, 8, 9].map { PENTA[$0] }, gap: 0.09) { S.glass($0, 0.4) }
        let p = pt(shop, wm(shop) * 0.2, up: 0.5)
        stars(p.x, p.y, 6)
    }
    private func handOut(_ i: Int) {
        guard here(i, shop), stock > 0 else { return }
        breadK = 0; S.pop()
        var from = pt(shop, wm(shop) * 0.2, up: 0.42)
        if here(clerk, shop) { hop(clerk); from = (dolls[clerk].x, dolls[clerk].y - height(clerk) * 0.6) }
        toss(i == dog ? 6 : 0, from: from, toDoll: i, dur: 0.6) { [unowned self] in fed(i) }
    }
    /// 받아먹는다. 부스러기가 떨어지면 강아지가 달려와 조른다
    private func fed(_ i: Int) {
        hop(i); play(i, .munch); Haptic.buzz(4)
        let p = above(i)
        hearts(p.x, p.y, 1)
        guard i != dog, tale == nil, free(dog) else { return }
        let g = dolls[i].goal, wk = rooms[g.room].walk
        let fx = clamp(g.fx + (g.fx > 0.5 ? -1 : 1) * 0.24 / max(0.5, wm(g.room)), wk.lowerBound, wk.upperBound)
        send(dog, .at(g.room, fx), stay: 4.5, pace: 1.7, wait: 0.5, then: { [unowned self] in
            play(dog, .tilt); say(dog)
            toss(6, from: (dolls[i].x, dolls[i].y - height(i) * 0.5), toDoll: dog, dur: 0.45) { [unowned self] in S.crunch(0.25); hop(dog) }
        })
    }

    /// 가게 문 종: 손님(아이·할머니)이 들어와 줄을 서고, 점원이 계산대에서 빵을 봉투에 담아 준다. 밤에는 강아지만 깨어 짖는다
    private func ringDoor() {
        doorK = 0; S.bell(1318, 0.5); DispatchQueue.main.asyncAfter(deadline: .now() + 0.22) { S.bell(1568, 0.45) }; Haptic.buzz(7)
        let p = pt(shop, wm(shop) - 0.16, up: 0.66)
        tune(p.x - m * 0.1, p.y, 2)
        guard tale == nil else { return }
        if phase == 3 {
            if send(dog, .at(shop, 0.82), stay: 4, pace: 1.6, then: { [unowned self] in hop(dog); say(dog); play(dog, .tilt) }) { play(dog, .startle); hop(dog) }
            return
        }
        queue = []; queueT = 0; saleAcc = 0
        for (k, c) in [kid, granny].enumerated() {
            if call(c, .at(shop, 0.42 + 0.11 * Double(k)), stay: 9, pace: 1.35, wait: 0.3 + 0.5 * Double(k), { [unowned self] in hop(c); say(c); play(c, .look) }) { queue.append(c) }
        }
        if here(clerk, shop), dolls[clerk].goal.spot == 0 { hop(clerk) } else { send(clerk, .spot(shop, 0), stay: 11, pace: 1.4) }
    }
    private func sell(_ c: Int) {
        stock = max(0, stock - 1); breadK = 0
        hop(clerk); S.pop(); Haptic.buzz(5)
        toss(1, from: (dolls[clerk].x, dolls[clerk].y - height(clerk) * 0.6), toDoll: c, dur: 0.6, spin: 0) { [unowned self] in
            if dolls[c].held == nil, dolls[c].errand > 0 { dolls[c].prop = 2 }
            hop(c); play(c, .cheer)
            let p = above(c); hearts(p.x, p.y, 2)
            chaChing()
        }
        stay(c, 4.5)
    }

    /// 계산대: 딸깍 짤랑. 점원이 달려온다
    private func tapTill() {
        chaChing(); Haptic.buzz(6)
        if here(clerk, shop), dolls[clerk].goal.spot == 0 { hop(clerk, delay: 0.2) }
        else { send(clerk, .spot(shop, 0), stay: 5, pace: 1.5, then: { [unowned self] in hop(clerk); play(clerk, .cheer) }) }
        for i in present(shop) where i != clerk { hop(i, delay: 0.25) }
    }
    private func chaChing() {
        tillK = 0; S.click(true)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) { S.tick(2) }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.26) { S.bell(2093, 0.4); S.glass(PENTA[9] * 2, 0.35) }
        let w = wm(shop), p = pt(shop, counterX(w), up: 0.56)
        stars(p.x, p.y, 3)
    }

    /// 진열장의 빵: 가게에 있는 식구가 받아먹는다. 아무도 없으면 강아지가 고개를 든다
    private func tapBread() {
        breadK = 0; Haptic.buzz(4)
        guard stock > 0 else { S.knock(.wood, 0.3); return }
        let from = pt(shop, wm(shop) * 0.2, up: 0.42)
        if let e = [kid, granny, clerk, baker, dog].first(where: { here($0, shop) && !isAsleep($0) }) {
            stock -= 1; S.pop()
            toss(e == dog ? 6 : 0, from: from, toDoll: e) { [unowned self] in fed(e) }
            stay(e, 4.5)
        } else {
            S.pop()
            if here(dog, shop) { dolls[dog].awake = 4; play(dog, .tilt); say(dog) }
        }
    }

    /// 반죽: 제빵사가 와서 치대고, 누를 때마다 모양이 바뀐다(식빵·꽈배기·곰빵)
    private func tapDough() {
        Haptic.buzz(5)
        if here(baker, bake), dolls[baker].goal.spot == 1 { reshape(); stay(baker, 6); return }
        doughK = 0; S.squish(0.5)
        if !send(baker, .spot(bake, 1), stay: 8, pace: 1.3, then: { [unowned self] in reshape() }), tale == nil { reshape() }
    }
    private func reshape() {
        shape = shape % 3 + 1; doughK = 0
        if here(baker, bake) { hop(baker) }
        S.squish(0.7); S.glass(PENTA[4 + shape], 0.45); Haptic.buzz(5)
        let p = pt(bake, tableX(wm(bake)), up: 0.42)
        stars(p.x, p.y, 4)
    }
    private func tapTool(_ i: Int) {
        toolK[i] = 0; S.knock(.iron, 0.25); S.bell(PENTA[4 + i * 2] * 2, 0.3); Haptic.buzz(4)
    }

    /// 밀가루 자루: 가루가 풀썩. 강아지가 달려왔다가 하얘져서 재채기하고, 아이가 구경 와서 웃는다
    private func tapSack() {
        sackK = 0; S.squish(0.8); S.thock(); Haptic.buzz(8)
        let p = pt(store, wm(store) * 0.22, up: 0.4)
        for _ in 0..<12 {
            emit(.steam, p.x + Double.random(in: -0.16...0.16) * m, p.y + Double.random(in: -0.1...0.1) * m, vx: Double.random(in: -40...60), vy: Double.random(in: -60 ... -10), life: 1.5, size: m * 0.04)
        }
        for i in present(store) where cast[i].isPerson { play(i, .startle); hop(i) }
        if here(dog, store) { dust() }
        else { send(dog, .at(store, 0.46), stay: 7, pace: 1.8, then: { [unowned self] in dust() }) }
        if phase != 3, dolls[kid].goal.room != store {
            send(kid, .at(store, 0.7), stay: 6, pace: 1.4, wait: 0.9, then: { [unowned self] in play(kid, .cheer); hop(kid); say(kid) })
        }
    }
    private func dust() {
        floury = 8; sneezeN = 2; sneezeIn = 0.8
        play(dog, .startle); stay(dog, 6)
        let d = dolls[dog]
        for _ in 0..<6 { emit(.steam, d.x + Double.random(in: -0.1...0.1) * m, d.y - m * 0.1, vx: Double.random(in: -30...30), vy: Double.random(in: -50 ... -20), life: 1.2, size: m * 0.035) }
    }
    private func achoo() {
        sneezeK = 0; hop(dog); S.boing(880, 0.3); S.squish(0.6); Haptic.buzz(7)
        let d = dolls[dog]
        for _ in 0..<5 { emit(.steam, d.x + d.face * m * 0.12, d.y - m * 0.12, vx: d.face * Double.random(in: 40...110), vy: Double.random(in: -30...10), life: 0.8, size: m * 0.028) }
        for i in present(store) where cast[i].isPerson { hop(i, delay: 0.15); play(i, .cheer) }
    }
    private func tapJar(_ i: Int) {
        jarK[i] = 0; S.glass(PENTA[3 + i * 2] * 2, 0.5); Haptic.buzz(4)
    }

    /// 과자 단지: 아이가 살금살금 와서 하나 꺼내 먹는다(강아지가 부스러기를 얻으러 따라온다)
    private func tapCookie() {
        cookieK = 0; S.glass(PENTA[6], 0.4); S.tick(2); Haptic.buzz(5)
        let from = pt(store, wm(store) * 0.8, up: 0.5)
        if let e = present(store).first(where: { $0 != dog && $0 != kid && !isAsleep($0) }), !here(kid, store) {
            toss(3, from: from, toDoll: e, dur: 0.5) { [unowned self] in fed(e) }
            return
        }
        call(kid, .at(store, 0.62), stay: 6, pace: 1.6, wait: 0.3) { [unowned self] in
            toss(3, from: from, toDoll: kid, dur: 0.5) { [unowned self] in fed(kid) }
        }
    }

    /// 자명종: 따르릉. 자던 식구가 깨고, 제빵사는 일어나 화덕에 불을 넣으러 내려간다(새벽 빵 굽기로 이어진다)
    private func ringAlarm() {
        alarmK = 0; Haptic.buzz(8)
        notes([1568, 1976, 1568, 1976, 1568, 1976], gap: 0.09) { S.bell($0, 0.28) }
        let p = at(bedroom, 0.13, up: 0.74)
        tune(p.x, p.y, 2)
        for i in present(bedroom) { dolls[i].awake = 5; play(i, .startle); hop(i, delay: Double(i) * 0.05) }
        guard tale == nil, oven == 0 else { return }
        if call(baker, .spot(bake, 0), stay: 10, pace: 1.1, wait: 1.3, { [unowned self] in if oven == 0 { fireUp() } }) { play(baker, .stretch) }
    }

    /// 곰 인형: 아이가 달려와 꼭 껴안고 다닌다
    private func tapBear() {
        bearK = 0; S.boing(660, 0.35); Haptic.buzz(5)
        guard !bearOut, bearFly <= 0 else { return }
        let k = dolls[kid]
        if k.goal.room == bedroom, k.goal.pose == .sleep, k.held == nil {   // 이불 속: 잠결에 빙긋
            dolls[kid].awake = 4; hop(kid)
            let p = above(kid); hearts(p.x, p.y, 2)
            return
        }
        let fx = here(kid, bedroom) ? k.goal.fx : 0.66
        call(kid, .at(bedroom, fx), stay: 7, pace: 1.6) { [unowned self] in
            bearFly = 0.6
            toss(5, from: at(bedroom, 0.87, up: 0.66), toDoll: kid, dur: 0.6, spin: 0.5) { [unowned self] in
                guard dolls[kid].held == nil, dolls[kid].errand > 0 else { return }
                dolls[kid].prop = 4; bearOut = true
                hop(kid); play(kid, .cheer); say(kid)
                let p = above(kid); hearts(p.x, p.y, 3)
            }
        }
    }

    /// 찻주전자: 삐이 끓으면 할머니가 흔들의자로 와서 차 한 잔
    private func tapTea() {
        teaK = 0; Haptic.buzz(6)
        notes([1568, 1760, 1975.5], gap: 0.12) { S.glass($0, 0.35) }
        call(granny, .spot(dining, 3), stay: 7, pace: 1.2, wait: 0.4) { [unowned self] in
            chairK = 0
            toss(2, from: at(dining, chairX, up: 0.7), toDoll: granny, dur: 0.6, spin: 0) { [unowned self] in
                if dolls[granny].held == nil, dolls[granny].errand > 0 { dolls[granny].prop = 3 }
                hop(granny); S.drop(700, 0.4)
                let p = above(granny); hearts(p.x, p.y, 2)
            }
        }
    }

    /// 케이크 장식: 누를 때마다 크림 → 딸기 → 초. 초가 꽂히면 아이 생일 축하로 모두 식탁에 모여 촛불을 끈다
    private func tapCake() {
        cakeK = 0; Haptic.buzz(6)
        guard !telling("party") else { S.glass(PENTA[7], 0.3); return }
        cut = false; deco = min(3, deco + 1)
        let p = at(dining, cakeX, up: 0.52)
        stars(p.x, p.y, 3)
        switch deco {
        case 1: S.squish(0.6)
        case 2: S.pop(); S.glass(PENTA[6], 0.4)
        default:
            notes([PENTA[7], PENTA[8], PENTA[9]], gap: 0.1) { S.glass($0, 0.45) }
            party()
        }
    }
    private func party() {
        let wasLit = lit[dining]
        begin(HTale(id: "party", room: dining,
                    places: [kid: .spot(dining, 1), baker: .spot(dining, 0), granny: .spot(dining, 2), clerk: .at(dining, 0.77), dog: .at(dining, 0.92)],
                    pace: 1.25, sleepy: true, beats: [
            HBeat(.gathered(10)) { [unowned self] in        // 불을 끄고 촛불을 켠다. 생일 노래
                flame = true; lit[dining] = false; S.click(false)
                notes([5, 5, 6, 5, 8, 7, 5, 5, 6, 5, 9, 8].map { PENTA[$0] }, gap: 0.3) { S.glass($0, 0.45) }
                let p = at(dining, cakeX, up: 0.7)
                tune(p.x, p.y)
                for i in present(dining) where i != kid { play(i, .dance) }
            },
            HBeat(.after(3.9)) { [unowned self] in          // 아이가 후 분다
                if here(kid, dining) { play(kid, .yawn); hop(kid) }
                S.squish(0.5)
            },
            HBeat(.after(0.5)) { [unowned self] in
                flame = false; Haptic.buzz(7)
                let p = at(dining, cakeX, up: 0.56)
                for k in 0..<3 { emit(.steam, p.x + Double(k - 1) * m * 0.04, p.y, vx: Double.random(in: -6...6), vy: -30, life: 1.2, size: m * 0.02) }
            },
            HBeat(.after(0.6)) { [unowned self] in          // 만세
                lit[dining] = wasLit || phase >= 2; S.click(true)
                for i in present(dining) { hop(i, delay: Double(i) * 0.07); play(i, .cheer) }
                let p = at(dining, cakeX, up: 0.7)
                stars(p.x, p.y, 7); hearts(p.x, p.y - m * 0.1, 3)
                S.boing(523.25, 0.4); notes([PENTA[5], PENTA[7], PENTA[9]], gap: 0.08) { S.glass($0, 0.45) }
            },
            HBeat(.after(1.5)) { [unowned self] in          // 한 조각씩
                deco = 0; cut = true
                for k in 0..<3 { plates[k] = 3; clink[k] = Double(k) * -0.12 }
                for i in dolls.indices { dolls[i].still = false }
                notes([PENTA[5], PENTA[6], PENTA[7]], gap: 0.12) { S.glass($0, 0.45) }
                let from = at(dining, cakeX, up: 0.44)
                for e in [clerk, dog] where here(e, dining) { toss(6, from: from, toDoll: e, dur: 0.6) { [unowned self] in fed(e) } }
            },
            HBeat(.after(7.5)) { [unowned self] in          // 다 먹었다
                for (i, d) in dolls.enumerated() where d.settled && d.goal.room == dining && d.goal.pose == .eat && planned(i).room != dining {
                    if let s = d.goal.spot, s < 3 { plates[s] = 0; clink[s] = 0 }
                }
                for i in present(dining) { hop(i, delay: Double(i) * 0.05) }
                S.boing(523.25, 0.4); S.glass(PENTA[9], 0.4)
            },
        ]))
        for i in [kid, baker, granny] { dolls[i].still = true }   // 촛불을 끌 때까지 수저를 들지 않는다
    }

    /// 물뿌리개: 점원이 올라와 화분에 물을 주면 딸기가 조롱조롱 열린다
    private func tapCan() {
        canK = 0; S.knock(.iron, 0.25); Haptic.buzz(5)
        if let i = present(roof).first(where: { dolls[$0].goal.spot == 2 }) { hop(i); sprout(); return }
        call(clerk, .spot(roof, 2), stay: 7, pace: 1.4) { [unowned self] in sprout() }
    }
    private func sprout() {
        berries = 3; grow = 0; growAcc = 0
        notes([PENTA[5], PENTA[7], PENTA[9]], gap: 0.2) { S.glass($0, 0.45) }
        let p = pt(roof, planterX(wm(roof)), up: 0.36)
        stars(p.x, p.y, 4)
    }
    /// 딸기: 옥상에 있는 식구가 받아먹는다. 아무도 없으면 아이가 따 먹으러 올라온다
    private func tapBerry() {
        leafK = 0; Haptic.buzz(4)
        guard berries > 0 else { S.squish(0.3); return }
        let from = pt(roof, planterX(wm(roof)), up: 0.3)
        if let e = present(roof).first(where: { !isAsleep($0) }) {
            berries -= 1; S.pop()
            toss(4, from: from, toDoll: e, dur: 0.5) { [unowned self] in fed(e) }
            stay(e, 4)
        } else {
            S.pop()
            call(kid, .at(roof, 0.66), stay: 5, pace: 1.6) { [unowned self] in
                guard berries > 0 else { return }
                berries -= 1
                toss(4, from: from, toDoll: kid, dur: 0.5) { [unowned self] in fed(kid) }
            }
        }
    }
    /// 굴뚝: 뭉게뭉게 연기. 걸상에 앉은 식구가 올려다보며 좋아한다
    private func tapChimney() {
        puffK = 0; S.boing(110, 0.5); Haptic.buzz(6)
        let p = chimneyTop
        for k in 0..<6 {
            emit(.steam, p.x + Double.random(in: -0.04...0.04) * m, p.y - Double(k) * m * 0.03, vx: Double.random(in: 4...22), vy: -44 - Double(k) * 8, life: 1.9, size: m * 0.05, free: true)
        }
        hearts(p.x + m * 0.04, p.y - m * 0.16, 2)
        for i in present(roof) { play(i, dolls[i].goal.spot == 0 ? .cheer : .look); hop(i, delay: 0.2) }
    }
    private func tapLaundry(_ i: Int) {
        flap[i] = 0; S.squish(0.3); S.tick(1); Haptic.buzz(4)
        let w = wm(roof), p = pt(roof, w * 0.54 + (Double(i) - 1) * 0.2, up: 0.5)
        for _ in 0..<2 { bubble(p.x, p.y) }
        if let j = present(roof).first(where: { dolls[$0].goal.spot == 1 }) { hop(j) }
    }

    // MARK: 누르기

    override func tap(_ room: Int, _ p: HTap) {
        let w = p.w / m, x = p.lx / m, up = p.up / m
        switch room {
        case roof:
            let px = planterX(w)
            if x < 0.42, up < 0.9 { tapChimney() }
            else if hypot(x - px, up - 0.24) < 0.24 { tapBerry() }
            else if hypot(x - (px - 0.24), up - 0.08) < max(0.16, 26 / m) { tapCan() }
            else if abs(x - w * 0.54) < 0.34, up > 0.24, up < 0.8 { tapLaundry(clamp(Int(((x - w * 0.54) / 0.2).rounded()) + 1, 0, 2)) }
        case dining:
            if p.wall(chairX, 0.3, r: 0.17) { tapTea() }
            else if p.hit(cakeX, up: 0.44, r: 0.13) { tapCake() }
            else if p.hit(chairX, up: 0.2, r: 0.18) { chairK = 0; S.wood(PENTA[1], 0.4); Haptic.buzz(4) }
            else if p.up > m * 0.2, p.up < m * 0.46, let i = seats.indices.min(by: { abs(seats[$0] * p.w - p.lx) < abs(seats[$1] * p.w - p.lx) }), abs(seats[i] * p.w - p.lx) < m * 0.14 {
                plates[i] = (plates[i] + 1) % 4; clink[i] = 0
                S.glass(PENTA[5 + i], 0.5); Haptic.buzz(4)
                for j in present(dining) where plates[i] != 0 && dolls[j].goal.spot == i { hop(j); S.crunch(0.2) }
            }
        case bedroom:
            if p.wall(0.13, 0.36, r: 0.17) { ringAlarm() }
            else if p.wall(0.87, 0.36, r: 0.17) { tapBear() }
            else if p.up < m * 0.3 { S.squish(0.4); Haptic.buzz(3) }   // 폭신한 이불
        case bake:
            let ox = ovenX(w), tx = tableX(w)
            if abs(x - ox) < 0.25, up < 0.82 { tapOven() }
            else if hypot(x - tx, up - 0.32) < max(0.17, 26 / m) { tapDough() }
            else if abs(x - tx) < 0.2, up > 0.5, up < 0.82 { tapTool(clamp(Int(((x - tx) / 0.1).rounded()) + 1, 0, 2)) }
        case store:
            if p.hit(0.22, up: 0.22, r: 0.25) { tapSack() }
            else if p.hit(0.8, up: 0.4, r: 0.17) { tapCookie() }
            else if abs(x - w * 0.52) < 0.2, up > 0.5, up < 0.82 { tapJar(clamp(Int(((x - w * 0.52) / 0.11).rounded()) + 1, 0, 2)) }
        default:
            let cx = counterX(w)
            if x > w - 0.3, up < 0.86 { ringDoor() }
            else if hypot(x - cx, up - 0.42) < max(0.17, 26 / m) { tapTill() }
            else if abs(x - w * 0.2) < caseW(w) / 2 + 0.04, up < 0.56 { tapBread() }
        }
    }

    /// (확인용) JOMUL_HOUSE_STORY=<이름>: 시작 2초 뒤 손 없이 벌어진다
    override func demo(_ name: String) -> [(Double, () -> Void)] {
        func go(_ f: @escaping (BakeryModel) -> Void) -> () -> Void { { [unowned self] in f(self) } }
        switch name {
        case "oven": return [(2, go { $0.tapOven() })]
        case "alarm": return [(2, go { $0.ringAlarm() })]
        case "cake": return [(2, go { $0.tapCake() }), (2.8, go { $0.tapCake() }), (3.6, go { $0.tapCake() })]
        case "door": return [(2, go { $0.ringDoor() })]
        case "till": return [(2, go { $0.tapTill() })]
        case "bread": return [(2, go { $0.tapBread() })]
        case "dough": return [(2, go { $0.tapDough() }), (6, go { $0.tapDough() })]
        case "flour": return [(2, go { $0.tapSack() })]
        case "cookie": return [(2, go { $0.tapCookie() })]
        case "bear": return [(2, go { $0.tapBear() })]
        case "tea": return [(2, go { $0.tapTea() })]
        case "water": return [(2, go { $0.tapCan() })]
        case "berry": return [(2, go { $0.tapBerry() })]
        case "chimney": return [(2, go { $0.tapChimney() })]
        case "laundry": return [(2, go { $0.tapLaundry(0) }), (2.3, go { $0.tapLaundry(1) }), (2.6, go { $0.tapLaundry(2) })]
        case "tools": return [(2, go { $0.tapTool(0) }), (2.3, go { $0.tapTool(1) }), (2.6, go { $0.tapTool(2) })]
        case "jars": return [(2, go { $0.tapJar(0) }), (2.3, go { $0.tapJar(1) }), (2.6, go { $0.tapJar(2) })]
        case "roof": return [(2, go { $0.place($0.kid, $0.roof, 0.3) }), (2.6, go { $0.place($0.baker, $0.roof, 0.54) }), (5, go { $0.tapChimney() })]
        case "hug": return [(2, go { $0.beside($0.kid, $0.granny) })]
        case "bun": return [(2, go { $0.beside($0.kid, $0.baker) })]
        case "gift": return [(2, go { $0.beside($0.granny, $0.clerk) })]
        case "dance": return [(2, go { $0.beside($0.baker, $0.clerk) })]
        case "pet": return [(2, go { $0.place($0.kid, $0.shop, 0.5) }), (4, go { $0.place($0.dog, $0.shop, 0.44) })]
        default: return []
        }
    }

    // MARK: 물건들의 시간

    override func step(_ dt: Double) {
        dingK += dt; pokeK += dt; doughK += dt; sackK += dt; cookieK += dt; stockK += dt; breadK += dt; doorK += dt; tillK += dt
        cakeK += dt; teaK += dt; chairK += dt; alarmK += dt; bearK += dt; puffK += dt; canK += dt; grow += dt; leafK += dt; sneezeK += dt
        for i in 0..<3 { toolK[i] += dt; jarK[i] += dt; clink[i] += dt; flap[i] += dt }
        bearFly = max(0, bearFly - dt)
        if bearOut, dolls[kid].prop != 4 { bearOut = false }
        floury = max(0, floury - dt)
        if sneezeN > 0 {
            sneezeIn -= dt
            if sneezeIn <= 0 { sneezeN -= 1; sneezeIn = 1.4; achoo() }
        }
        // 화덕: 불을 넣으면 제빵사가 닿는 대로(늦어도 7초) 반죽이 들어가고, 5초 뒤 다 구워진다
        glow += ((oven > 0 ? 1.0 : (phase == 0 ? 0.55 : 0.15)) - glow) * min(1, dt * 2)
        if oven == 1 {
            ovenT += dt
            let ready = here(baker, bake) && dolls[baker].goal.spot == 0
            if (ready && ovenT > 0.9) || ovenT > 7 { loadOven() }
        } else if oven == 2 {
            let was = ovenT
            ovenT += dt
            if Int(ovenT / 0.8) != Int(was / 0.8) { S.tick(1) }   // 타닥타닥
            if ovenT > 5 { ding() }
        }
        // 굴뚝 연기
        smokeAcc += dt * (0.4 + glow * 2.2)
        if smokeAcc > 1 {
            smokeAcc = 0
            let c = chimneyTop
            emit(.steam, c.x + Double.random(in: -0.03...0.03) * m, c.y, vx: Double.random(in: 4...16), vy: -30, life: 2.2, size: m * 0.035, free: true)
        }
        // 갓 구운 빵 냄새
        if smell > 0 {
            smell -= dt; acc += dt * 5
            if acc > 1 {
                acc = 0
                let o = ovenMouth
                emit(.smell, o.x + Double.random(in: -0.1...0.1) * m, o.y - m * 0.1, vx: Double.random(in: -0.1...0.2) * m, vy: -m * Double.random(in: 0.36...0.54), life: 3, size: m * 0.045, free: true)
            }
        }
        // 줄 선 손님에게 차례로 빵 봉투를
        if !queue.isEmpty {
            queueT += dt
            if here(clerk, shop), dolls[clerk].goal.spot == 0 {
                saleAcc += dt
                if saleAcc > 1.1, let k = queue.firstIndex(where: { here($0, shop) && dolls[$0].errand > 0 }) {
                    saleAcc = 0
                    sell(queue.remove(at: k))
                }
            }
            if queueT > 18 { queue = [] }
        }
        // 주전자 김
        if teaK < 2.2, Int(T * 60) % 6 == 0 {
            let k = at(dining, chairX, up: 0.74)
            emit(.steam, k.x + m * 0.09, k.y, vx: Double.random(in: 4...16), vy: -30, life: 1.0, size: m * 0.024)
        }
        // 생일 케이크를 먹는 중: 냠냠
        if telling("party"), stage >= 5 {
            munchAcc += dt
            if munchAcc > 0.5, dolls.contains(where: { $0.settled && $0.goal.room == dining && $0.goal.pose == .eat }) { munchAcc = 0; S.crunch(0.16 + Double.random(in: 0...0.08)) }
        }
        // 옥상: 물을 주는 동안 물줄기가 떨어지고 딸기가 하나씩 익는다. 걸상에 앉으면 굴뚝이 연기 고리를 뿜고, 빨래가 펄럭인다
        if let i = present(roof).first(where: { dolls[$0].goal.spot == 2 }) {
            pourAcc += dt * 9
            if pourAcc > 1 {
                pourAcc = 0
                let d = dolls[i], h = height(i)
                emit(.drop, d.x + h * 0.78, d.y - h * 0.5, vx: Double.random(in: 10...40), vy: Double.random(in: -30...0), life: 0.45, size: 1.8)
            }
            growAcc += dt
            if growAcc > 4, berries < 3 { growAcc = 0; berries += 1; grow = 0.4 * Double(berries - 1); S.pop() }
        }
        if let i = present(roof).first(where: { dolls[$0].goal.spot == 0 }) {
            watchAcc += dt
            if watchAcc > 3.4 {
                watchAcc = 0; play(i, .look)
                let c = chimneyTop
                for k in 0..<3 { emit(.bubble, c.x, c.y - Double(k) * m * 0.05, vx: 12, vy: -34 - Double(k) * 6, life: 1.8, size: m * (0.03 + 0.012 * Double(k)), free: true) }
                S.boing(147, 0.25)
            }
        }
        if present(roof).contains(where: { dolls[$0].goal.spot == 1 }) {
            lineAcc += dt
            if lineAcc > 1.3 { lineAcc = 0; flap[Int.random(in: 0...2)] = 0 }
        }
    }

    // MARK: 건물 겉

    override func paintShell(_ ctx: GraphicsContext) {
        let wallC = vc(0xf7e3c6), tile = vc(0xd9694f), tileDk = vc(0xb8452f)
        for room in rooms.indices where room != roof {
            let r = rect(room)
            ctx.fill(hbox(Double(r.minX) - 10, Double(r.minY) - slab, Double(r.width) + 20, Double(r.height) + slab * 2, 4), with: .color(wallC))
        }
        for room in rooms.indices where room != roof {
            let r = rect(room)
            ctx.fill(hbox(Double(r.minX) - 10, Double(r.maxY), Double(r.width) + 20, slab), with: .color(vc(0xc9805a)))
            if Double(r.minY) < top + 1 {   // 맨 위층 살림집의 기와지붕(가로 화면)
                let rf = min(m * 0.22, top * 0.3)
                ctx.fill(hpoly([(Double(r.minX) - 14, top), (Double(r.minX) + 6, top - rf), (Double(r.maxX) - 6, top - rf), (Double(r.maxX) + 14, top)]), with: .color(tile))
                ctx.fill(hbox(Double(r.minX) - 14, top - 3, Double(r.width) + 28, 5, 2), with: .color(tileDk))
            }
        }
        // 가게 밖으로 내민 줄무늬 차양
        let s = rect(shop), ay = Double(s.minY) + m * 0.06, n = 3, aw = m * 0.2
        for i in 0..<n {
            let x = Double(s.maxX) + 8 + aw * Double(i) / Double(n), c = i % 2 == 0 ? Color.coral : vc(0xfffaf0)
            ctx.fill(hpoly([(x, ay), (x + aw / Double(n), ay), (x + aw / Double(n) + 3, ay + m * 0.14), (x + 3, ay + m * 0.14)]), with: .color(c))
            ctx.fill(ellipsePath(x + aw / Double(n) / 2 + 3, ay + m * 0.14, aw / Double(n) / 2, m * 0.025), with: .color(c))
        }
    }

    override func paintOver(_ ctx: GraphicsContext) {
        // 화덕 불빛과 촛불은 어둠 위에서 빛난다
        if glow > 0.3 {
            let p = ovenMouth, o = (glow - 0.3) * (0.18 + 0.4 * dark)
            ctx.fill(ellipsePath(p.x, p.y, m * 0.5, m * 0.42), with: .radialGradient(
                Gradient(colors: [vc(0xffb060, o), vc(0xffb060, 0)]), center: CGPoint(x: p.x, y: p.y), startRadius: 2, endRadius: m * 0.5))
        }
        if flame {
            let p = at(dining, cakeX, up: 0.52)
            ctx.fill(ellipsePath(p.x, p.y, m * 0.42, m * 0.42), with: .radialGradient(
                Gradient(colors: [vc(0xffe08a, 0.4), vc(0xffe08a, 0)]), center: CGPoint(x: p.x, y: p.y), startRadius: 2, endRadius: m * 0.42))
        }
    }

    // MARK: 방

    // 방 그림은 m을 1로 보는 붓(Pen)으로 그린다: w는 방 너비, Y는 바닥 높이(둘 다 m의 배수)
    override func paintRoom(_ g: GraphicsContext, _ room: Int, _ w: Double, _ h: Double, front: Bool) {
        let d = Pen(g: g, k: m)
        switch room {
        case roof: paintRoof(d, w / m, h / m, front)
        case dining: paintDining(d, w / m, h / m, front)
        case bedroom: paintBedroom(d, w / m, h / m, front)
        case bake: paintBake(d, w / m, h / m, front)
        case store: paintStore(d, w / m, h / m, front)
        default: paintShop(d, w / m, h / m, front)
        }
    }

    private func paintRoof(_ d: Pen, _ w: Double, _ Y: Double, _ front: Bool) {
        guard !front else { return }
        let brick = vc(0xc9705a), brickDk = vc(0x8f4a3a), wood = vc(0xc99a62), white = vc(0xfbf6ea)
        // 낮은 담과 기와 바닥
        d.r(-0.07, Y - 0.1, w + 0.14, 0.1, 0.02, vc(0xf7e3c6)); d.r(-0.09, Y - 0.125, w + 0.18, 0.04, 0.015, vc(0xd9694f))
        d.r(-0.07, Y, w + 0.14, slab / m, 0.02, vc(0xc9805a)); d.r(-0.07, Y, w + 0.14, 0.02, 0, vc(0xe3a27c))
        // 굴뚝: 누르면 뭉게뭉게
        let cx = 0.2, sq = puffK < 0.5 ? sin(puffK / 0.5 * .pi) * 0.03 : 0
        d.r(cx - 0.12 - sq, Y - 0.6, 0.24 + sq * 2, 0.6, 0.01, brick)
        for i in 0..<5 {
            let y = Y - 0.1 - Double(i) * 0.11
            d.r(cx - 0.12, y, 0.24, 0.008, 0, brickDk.opacity(0.5))
            d.r(cx + (i % 2 == 0 ? -0.04 : 0.05), y, 0.008, 0.11, 0, brickDk.opacity(0.5))
        }
        d.r(cx - 0.15 - sq, Y - 0.66, 0.3 + sq * 2, 0.07, 0.02, brickDk); d.e(cx, Y - 0.66, 0.09, 0.02, vc(0x3f2a24))
        // 연기 구경하는 걸상
        let bx = w * 0.3
        for s in [-1.0, 1.0] { d.r(bx + s * 0.1 - 0.015, Y - 0.13, 0.03, 0.13, 0, vc(0x8a6238)) }
        d.r(bx - 0.14, Y - 0.15, 0.28, 0.035, 0.012, .beech)
        // 빨랫줄
        let lx = w * 0.54, ly = Y - 0.68
        for s in [-1.0, 1.0] { d.r(lx + s * 0.32 - 0.015, ly - 0.04, 0.03, 0.72, 0.01, vc(0x8a6238)); d.e(lx + s * 0.32, ly - 0.04, 0.03, 0.02, .beech) }
        d.l([(lx - 0.32, ly), (lx - 0.1, ly + 0.035), (lx + 0.1, ly + 0.035), (lx + 0.32, ly)], vc(0x5a3d26, 0.7), 0.01)
        for i in 0..<3 {
            let x = lx + (Double(i) - 1) * 0.2, y = ly + (i == 1 ? 0.035 : 0.02)
            let sw = sin(T * 1.4 + Double(i) * 1.3) * 0.07 + (flap[i] < 1.4 ? sin(flap[i] * 13) * exp(-flap[i] * 2.6) * 0.6 : 0)
            let c = d.turned(x, y, sw)
            switch i {
            case 0:   // 줄무늬 윗도리
                c.r(-0.07, 0.0, 0.14, 0.17, 0.02, .sky); c.p([(-0.07, 0.0), (-0.13, 0.07), (-0.09, 0.1), (-0.05, 0.05)], .sky); c.p([(0.07, 0.0), (0.13, 0.07), (0.09, 0.1), (0.05, 0.05)], .sky)
                for yy in [0.05, 0.11] { c.r(-0.07, yy, 0.14, 0.022, 0, white) }
            case 1:   // 큰 수건
                c.r(-0.08, 0.0, 0.16, 0.24, 0.01, white); c.r(-0.08, 0.17, 0.16, 0.03, 0, .mustard); c.r(-0.08, 0.03, 0.16, 0.015, 0, vc(0xf2a6b8))
            default:  // 앞치마
                c.r(-0.06, 0.0, 0.12, 0.2, 0.03, vc(0xf08fa6)); c.r(-0.035, 0.07, 0.07, 0.06, 0.01, white)
            }
            for s in [-1.0, 1.0] { c.r(s * 0.045 - 0.01, -0.02, 0.02, 0.045, 0.005, wood) }
        }
        // 딸기 화분
        let px = planterX(w), rustle = leafK < 0.6 ? sin(leafK * 26) * exp(-leafK * 5) * 0.02 : 0
        for i in 0..<3 {
            let x = px + (Double(i) - 1) * 0.1 + rustle
            d.e(x - 0.035, Y - 0.2, 0.05, 0.035, .sage, -0.5); d.e(x + 0.035, Y - 0.2, 0.05, 0.035, vc(0x3f9a88), 0.5); d.e(x, Y - 0.24, 0.04, 0.05, .sage)
            if i < berries {
                let age = grow - Double(i) * 0.4, k = age < 0 ? 0 : (age < 0.3 ? sin(age / 0.3 * .pi / 2) * 1.25 : 1.0)
                d.p([(x - 0.032 * k, Y - 0.31), (x + 0.032 * k, Y - 0.31), (x, Y - 0.31 + 0.065 * k)], .coral); d.e(x, Y - 0.31, 0.032 * k, 0.022 * k, .coral)
                d.e(x, Y - 0.325, 0.022 * k, 0.01 * k, vc(0x3f9a88))
            }
        }
        d.r(px - 0.17, Y - 0.16, 0.34, 0.16, 0.02, wood); d.r(px - 0.19, Y - 0.18, 0.38, 0.045, 0.015, vc(0xa87a44))
        // 물뿌리개(누가 들고 있지 않을 때)
        if !dolls.contains(where: { $0.settled && $0.goal.room == roof && $0.goal.spot == 2 }) {
            let c = d.turned(px - 0.24, Y, canK < 0.8 ? sin(canK * 20) * exp(-canK * 4) * 0.3 : 0)
            Self.can(c, 0, -0.07, 1)
        }
    }

    private func paintDining(_ d: Pen, _ w: Double, _ Y: Double, _ front: Bool) {
        let ty = Y - 0.3, white = vc(0xfbf6ea)
        if !front {
            for fx in seats {   // 의자
                d.r(w * fx - 0.085, Y - 0.5, 0.17, 0.34, 0.05, vc(0xc9805a))
                for s in [-1.0, 1.0] { d.r(w * fx + s * 0.065 - 0.015, Y - 0.2, 0.03, 0.2, 0, vc(0xc9805a)) }
            }
            // 할머니의 흔들의자
            let rock = chairK < 2.4 ? sin(chairK * 6) * exp(-chairK * 1.3) * 0.12 : 0
            let a = d.turned(w * chairX, Y, rock)
            a.r(-0.13, -0.46, 0.26, 0.4, 0.08, vc(0x8f79c4)); a.r(-0.16, -0.17, 0.32, 0.1, 0.04, vc(0xa892d8))
            for s in [-1.0, 1.0] { a.r(s * 0.14 - 0.025, -0.25, 0.05, 0.19, 0.025, vc(0x7a64b0)) }
            a.e(0, -0.36, 0.06, 0.05, vc(0xf6e6b8))
            a.l([(-0.2, -0.045), (-0.1, -0.012), (0.1, -0.012), (0.2, -0.045)], .walnut, 0.03)
            // 찻주전자 선반: 누르면 삐이
            let sx = w * chairX, sy = Y * 0.36, shake = teaK < 1.6 ? sin(teaK * 40) * 0.006 : 0
            d.r(sx - 0.13, sy, 0.26, 0.025, 0.01, .beech)
            d.p([(sx + 0.06 + shake, sy - 0.08), (sx + 0.13 + shake, sy - 0.13), (sx + 0.13 + shake, sy - 0.1), (sx + 0.07 + shake, sy - 0.045)], vc(0x4fb8a0))
            Pen(g: d.turned(sx - 0.07 + shake, sy - 0.065, -.pi / 2).g, k: m).arc(0, 0, 0.035, vc(0x4fb8a0), 0.016)
            d.e(sx + shake, sy - 0.065, 0.085, 0.07, vc(0x4fb8a0)); d.e(sx + shake, sy - 0.13, 0.04, 0.014, vc(0x3f9a88)); d.e(sx + shake, sy - 0.148, 0.016, 0.016, .mustard)
            for (x, y) in [(-0.03, -0.08), (0.03, -0.05)] { d.e(sx + x + shake, sy + y, 0.012, 0.012, white) }
            return
        }
        // 식탁과 체크무늬 식탁보
        d.r(w * 0.07, ty, 0.05, 0.3, 0, vc(0xb58a58)); d.r(w * 0.68 - 0.05, ty, 0.05, 0.3, 0, vc(0xb58a58))
        d.r(w * 0.05, ty - 0.03, w * 0.65, 0.06, 0.03, .beech)
        d.r(w * 0.07, ty - 0.03, w * 0.61, 0.085, 0.02, white)
        let n = max(6, Int(w * 0.61 / 0.11))
        for i in 0..<n where i % 2 == 0 { d.r(w * 0.07 + w * 0.61 * Double(i) / Double(n), ty - 0.03, w * 0.61 / Double(n), 0.085, 0, vc(0xe8604a, 0.45)) }
        d.r(w * 0.07, ty + 0.012, w * 0.61, 0.02, 0, vc(0xe8604a, 0.3))
        for (i, fx) in seats.enumerated() {
            let x = w * fx, c = clink[i], hopY = c >= 0 && c < 0.3 ? -sin(c / 0.3 * .pi) * 0.05 : 0, py = ty - 0.045 + hopY
            d.e(x, py, 0.075, 0.02, .white); d.g.stroke(ellipsePath(x * m, py * m, 0.075 * m, 0.02 * m), with: .color(vc(0xcfc6b4)), lineWidth: 1)
            switch plates[i] {
            case 1: Self.bread(d, 0, x, py, 0.055)
            case 2:   // 수프
                d.r(x - 0.05, py - 0.045, 0.1, 0.045, 0.02, .sky); d.e(x, py - 0.045, 0.05, 0.012, vc(0xf5c26a))
            case 3:   // 케이크 조각
                d.p([(x - 0.055, py), (x + 0.045, py), (x + 0.045, py - 0.07)], vc(0xf2c988)); d.p([(x - 0.055, py), (x + 0.045, py - 0.07), (x + 0.045, py - 0.085), (x - 0.06, py - 0.012)], white)
                d.e(x + 0.03, py - 0.09, 0.016, 0.016, .coral)
            default: break
            }
        }
        // 케이크: 누를 때마다 크림 → 딸기 → 초
        let cx = w * cakeX, by = ty - 0.03, pop = cakeK < 0.3 ? sin(cakeK / 0.3 * .pi) * 0.02 : 0
        d.r(cx - 0.015, by - 0.05, 0.03, 0.05, 0, vc(0xd9d3c8)); d.e(cx, by - 0.05, 0.105, 0.018, .white)
        let x0 = cx - 0.085, cw = cut ? 0.115 : 0.17, top = by - 0.155 - pop
        d.r(x0, top, cw, 0.105 + pop, 0.015, vc(0xf2c988)); d.r(x0, top + 0.045, cw, 0.018, 0, vc(0xf08fa6))
        if cut { d.r(x0 + cw - 0.012, top, 0.012, 0.105 + pop, 0, vc(0xe6ad5c)) }
        if deco >= 1 {
            d.r(x0 - 0.006, top - 0.012, cw + 0.012, 0.04, 0.02, white)
            for i in 0..<4 { d.e(x0 + cw * (0.14 + 0.24 * Double(i)), top + 0.028, 0.02, 0.022 + Double(i % 2) * 0.012, white) }
        }
        if deco >= 2 { for i in 0..<3 { d.e(cx - 0.055 + Double(i) * 0.055, top - 0.022, 0.02, 0.02, .coral) } }
        if deco >= 3 {
            for (i, c) in [Color.sky, .mustard, .sage].enumerated() {
                let x = cx - 0.028 + Double(i) * 0.028
                d.r(x - 0.006, top - 0.085, 0.012, 0.07, 0.004, c)
                if flame { let f = 1 + sin(T * 17 + Double(i) * 2) * 0.2; d.e(x, top - 0.105, 0.013, 0.022 * f, vc(0xffb030)); d.e(x, top - 0.1, 0.006, 0.011 * f, vc(0xfff3c4)) }
            }
        }
    }

    private func paintBedroom(_ d: Pen, _ w: Double, _ Y: Double, _ front: Bool) {
        let bedW = min(w * 0.27, 0.42), quilt: [Color] = [vc(0x4fa3dc), vc(0xf08fa6), .mustard], white = vc(0xfbf6ea)
        for (i, s) in rooms[bedroom].spots.enumerated() {
            let x = w * s.fx
            if !front {
                let top = i == 2 ? 0.4 : 0.46
                d.r(x - bedW / 2, Y - top, bedW, top - 0.03, 0.06, vc(0xb58a58))
                for sgn in [-1.0, 1.0] { d.r(x + sgn * (bedW / 2 - 0.035) - 0.02, Y - 0.06, 0.04, 0.06, 0.01, vc(0xb58a58)) }
                d.e(x, Y - 0.29, bedW * 0.4, 0.07, white)
            } else {
                d.r(x - bedW / 2, Y - 0.25, bedW, 0.22, 0.05, quilt[i]); d.r(x - bedW / 2, Y - 0.25, bedW, 0.06, 0.03, white)
                for (dx, dy) in [(-0.22, 0.12), (0.2, 0.1), (0.0, 0.17)] { d.e(x + bedW * dx, Y - 0.25 + dy, 0.022, 0.022, vc(0xffffff, 0.5)) }   // 물방울무늬 이불
            }
        }
        guard !front else { return }
        // 자명종: 누르면 따르릉
        let ax = w * 0.13, ay = Y * 0.42, shake = alarmK < 0.7 ? sin(alarmK * 60) * 0.012 : 0
        d.r(ax - 0.11, ay, 0.22, 0.025, 0.01, .beech)
        let c = d.turned(ax + shake, ay - 0.075, shake * 6)
        for s in [-1.0, 1.0] { c.e(s * 0.05, -0.075, 0.035, 0.028, .mustard, s * 0.5); c.l([(s * 0.04, 0.05), (s * 0.06, 0.075)], vc(0x5c6167), 0.016) }
        c.e(0, 0, 0.075, 0.075, .coral); c.e(0, 0, 0.056, 0.056, white)
        c.l([(0, 0), (0, -0.04)], .ink, 0.012); c.l([(0, 0), (0.028, 0.012)], .ink, 0.012); c.e(0, -0.095, 0.012, 0.012, vc(0x5c6167))
        // 곰 인형: 누르면 아이가 달려와 껴안는다
        let bx = w * 0.87, by = Y * 0.42
        d.r(bx - 0.11, by, 0.22, 0.025, 0.01, .beech)
        if !bearOut, bearFly <= 0 {
            let sq = bearK < 0.4 ? sin(bearK / 0.4 * .pi) * 0.2 : 0
            var g = d.g
            g.translateBy(x: bx * m, y: by * m); g.scaleBy(x: 1 + sq, y: 1 - sq)
            Self.teddy(Pen(g: g, k: m), 0, 0, 0.085)
        }
    }

    private func paintBake(_ d: Pen, _ w: Double, _ Y: Double, _ front: Bool) {
        guard !front else { return }
        let brick = vc(0xc9705a), brickDk = vc(0x8f4a3a), x = ovenX(w)
        // 벽돌 화덕과 굴뚝으로 올라가는 연통
        d.r(x - 0.07, 0, 0.14, Y - 0.6, 0, brickDk)
        d.dome(x, Y - 0.6, 0.22, 0.14, brick); d.r(x - 0.22, Y - 0.6, 0.44, 0.6, 0.02, brick)
        for i in 0..<5 {
            let y = Y - 0.12 - Double(i) * 0.11
            d.r(x - 0.22, y, 0.44, 0.008, 0, brickDk.opacity(0.45))
            for k in 0..<3 { d.r(x - 0.16 + Double(k) * 0.15 + (i % 2 == 0 ? 0 : 0.07), y, 0.008, 0.11, 0, brickDk.opacity(0.45)) }
        }
        d.r(x - 0.24, Y - 0.17, 0.48, 0.035, 0.012, vc(0x8a8f96))
        // 장작 넣는 칸
        d.r(x - 0.13, Y - 0.12, 0.26, 0.12, 0.03, vc(0x3f2a24))
        for (lx, ly) in [(-0.06, -0.035), (0.05, -0.035), (0.0, -0.085)] { d.e(x + lx, Y + ly, 0.04, 0.035, vc(0xb58a58)); d.e(x + lx, Y + ly, 0.02, 0.017, vc(0xddb987)) }
        // 불 아궁이
        d.dome(x, Y - 0.24, 0.15, 0.2, vc(0x2c1e1a)); d.r(x - 0.15, Y - 0.24, 0.3, 0.05, 0, vc(0x2c1e1a))
        let fl = 0.75 + 0.25 * sin(T * 9)
        d.e(x, Y - 0.24, 0.13, 0.06 + 0.07 * glow * fl, vc(0xf28a3a, 0.25 + 0.65 * glow))
        if oven > 0 {
            let jump = pokeK < 0.4 ? 1 + sin(pokeK / 0.4 * .pi) * 0.6 : 1
            for (i, fx) in [-0.08, -0.03, 0.03, 0.08].enumerated() {
                let hh = (0.07 + 0.04 * sin(T * 11 + Double(i) * 1.9)) * jump
                d.p([(x + fx - 0.03, Y - 0.2), (x + fx, Y - 0.2 - hh), (x + fx + 0.03, Y - 0.2)], i % 2 == 0 ? vc(0xffb030) : vc(0xf5d04a))
            }
        }
        if oven >= 2 {   // 익어 가는 빵
            let done = oven == 3 ? 1.0 : clamp(ovenT / 5, 0, 1), puff = 0.8 + 0.3 * done
            d.e(x, Y - 0.25 - 0.02 * done, 0.075 * puff, 0.04 * puff, vmix(0xf4e3c3, 0xd9953f, done))
        }
        // 다 구워지면 "땡" 울리는 종
        let sway = dingK < 2 ? sin(dingK * 18) * exp(-dingK * 2.2) * 0.6 : 0
        let b = d.turned(x + 0.14, Y - 0.74, sway)
        b.p([(-0.02, 0), (0.02, 0), (0.045, 0.075), (-0.045, 0.075)], .mustard); b.r(-0.052, 0.07, 0.104, 0.016, 0.008, vc(0xd9a441)); b.e(0, 0.095, 0.012, 0.012, .coral)
        // 반죽대: 누르면 제빵사가 와서 치댄다
        let tx = tableX(w), ty = Y - 0.24
        for s in [-1.0, 1.0] { d.r(tx + s * 0.12 - 0.02, ty, 0.04, 0.24, 0, vc(0xb58a58)) }
        d.r(tx - 0.16, ty - 0.03, 0.32, 0.05, 0.02, .beech); d.e(tx, ty - 0.03, 0.13, 0.012, vc(0xffffff, 0.7))
        let sq = doughK < 0.5 ? sin(doughK / 0.5 * .pi) * 0.3 : 0
        var dg = d.g
        dg.translateBy(x: tx * m, y: (ty - 0.03) * m); dg.scaleBy(x: 1 + sq, y: 1 - sq)
        let q = Pen(g: dg, k: m), pale = vc(0xf4e3c3), paleDk = vc(0xe3cba0)
        switch shape {
        case 1:   // 식빵
            q.r(-0.09, -0.075, 0.18, 0.075, 0.02, pale); q.r(-0.1, -0.11, 0.2, 0.055, 0.027, pale); for xx in [-0.035, 0.035] { q.r(xx - 0.004, -0.1, 0.008, 0.09, 0, paleDk) }
        case 2:   // 꽈배기
            for i in 0..<4 { q.e(-0.075 + Double(i) * 0.05, -0.04, 0.04, 0.028, i % 2 == 0 ? pale : paleDk, i % 2 == 0 ? 0.7 : -0.7) }
        case 3:   // 곰빵
            for s in [-1.0, 1.0] { q.e(s * 0.065, -0.115, 0.03, 0.03, pale) }
            q.e(0, -0.065, 0.085, 0.07, pale); q.e(0, -0.045, 0.03, 0.022, paleDk); for s in [-1.0, 1.0] { q.e(s * 0.035, -0.08, 0.009, 0.011, .ink) }
            q.e(0, -0.052, 0.01, 0.008, .ink)
        default: q.e(0, -0.05, 0.1, 0.055, pale); q.e(-0.03, -0.07, 0.035, 0.015, vc(0xffffff, 0.5), -0.3)
        }
        // 밀대
        d.r(tx + 0.03, ty - 0.055, 0.12, 0.028, 0.014, vc(0xc99a62)); d.r(tx + 0.01, ty - 0.049, 0.16, 0.016, 0.008, vc(0x8a6238))
        // 벽에 건 도구 셋(거품기·국자·주걱): 누르면 댕그랑
        d.r(tx - 0.17, Y - 0.78, 0.34, 0.025, 0.01, .walnut)
        for i in 0..<3 {
            let sw = toolK[i] < 1.4 ? sin(toolK[i] * 14) * exp(-toolK[i] * 2.6) * 0.5 : 0
            let c = d.turned(tx + (Double(i) - 1) * 0.1, Y - 0.76, sw)
            c.l([(0, 0), (0, 0.12)], vc(0x8a8f96), 0.014)
            switch i {
            case 0: for s in [-1.0, 0.0, 1.0] { c.g.stroke(ellipsePath(0, 0.165 * m, (0.012 + abs(s) * 0.02) * m, 0.05 * m), with: .color(vc(0x8a8f96)), lineWidth: 1.4) }
            case 1: c.e(0, 0.15, 0.036, 0.03, vc(0x8a8f96)); c.e(0, 0.142, 0.026, 0.018, vc(0xb9bec4))
            default: c.r(-0.026, 0.11, 0.052, 0.085, 0.012, vc(0xc99a62))
            }
        }
    }

    private func paintStore(_ d: Pen, _ w: Double, _ Y: Double, _ front: Bool) {
        guard !front else { return }
        let sack = vc(0xf1e6cf), sackDk = vc(0xd9c8a4)
        // 밀가루 자루 더미: 누르면 가루가 풀썩
        let sx = w * 0.22, sq = sackK < 0.5 ? sin(sackK / 0.5 * .pi) * 0.12 : 0
        d.e(sx, Y - 0.005, 0.3, 0.025, vc(0xffffff, 0.8))
        for (i, o) in [(-0.13, 0.0), (0.13, 0.0), (0.0, 0.2)].enumerated() {
            let k = i == 2 ? sq : sq * 0.4
            var g = d.g
            g.translateBy(x: (sx + o.0) * m, y: (Y - o.1) * m); g.scaleBy(x: 1 + k, y: 1 - k)
            let q = Pen(g: g, k: m)
            q.r(-0.125, -0.22, 0.25, 0.22, 0.06, sack); q.p([(-0.06, -0.21), (0.06, -0.21), (0.09, -0.27), (-0.09, -0.27)], sackDk); q.r(-0.05, -0.225, 0.1, 0.02, 0.008, vc(0xb58a58))
            q.l([(0, -0.05), (0, -0.16)], vc(0xd9a441), 0.012)   // 밀 이삭 그림
            for s in [-1.0, 1.0] { for yy in [-0.09, -0.13] { q.e(s * 0.022, yy, 0.02, 0.01, vc(0xd9a441), s * -0.7) } }
        }
        // 우유 통
        let mx = w * 0.5
        d.r(mx - 0.05, Y - 0.2, 0.1, 0.2, 0.025, vc(0xb9bec4)); d.r(mx - 0.03, Y - 0.25, 0.06, 0.06, 0.012, vc(0xb9bec4)); d.r(mx - 0.045, Y - 0.26, 0.09, 0.022, 0.01, vc(0x8a8f96))
        d.r(mx - 0.05, Y - 0.13, 0.1, 0.012, 0, vc(0x8a8f96, 0.6))
        // 잼 병 선반: 누르면 맑은 소리
        d.r(w * 0.52 - 0.18, Y - 0.56, 0.36, 0.025, 0.01, .beech)
        for (i, c) in [Color.coral, .mustard, .plum].enumerated() {
            let sw = jarK[i] < 1.2 ? sin(jarK[i] * 16) * exp(-jarK[i] * 3) * 0.3 : 0
            let j = d.turned(w * 0.52 + (Double(i) - 1) * 0.11, Y - 0.56, sw)
            j.r(-0.04, -0.105, 0.08, 0.105, 0.02, c); j.r(-0.045, -0.125, 0.09, 0.03, 0.01, vc(0xfbf6ea)); j.r(-0.025, -0.07, 0.05, 0.035, 0.006, vc(0xffffff, 0.75))
        }
        // 나무통 위 과자 단지: 누르면 아이가 살금살금
        let bx = w * 0.8
        d.r(bx - 0.11, Y - 0.28, 0.22, 0.28, 0.05, vc(0xb58a58)); for yy in [0.07, 0.21] { d.r(bx - 0.115, Y - yy, 0.23, 0.022, 0, vc(0x6a7588)) }
        d.r(bx - 0.13, Y - 0.3, 0.26, 0.03, 0.012, vc(0x8a6238))
        d.r(bx - 0.075, Y - 0.44, 0.15, 0.14, 0.04, vc(0xcfe8ee, 0.85))
        for (cx, cy) in [(-0.035, -0.33), (0.03, -0.335), (-0.005, -0.365), (0.035, -0.39), (-0.04, -0.395)] { d.e(bx + cx, Y + cy, 0.026, 0.02, vc(0xc9884a)); d.e(bx + cx - 0.008, Y + cy - 0.004, 0.005, 0.005, vc(0x5a3d26)) }
        let lid = cookieK < 0.8 ? sin(cookieK * 24) * exp(-cookieK * 4) : 0
        let l = d.turned(bx, Y - 0.44 - abs(lid) * 0.03, lid * 0.3)
        l.r(-0.085, -0.03, 0.17, 0.035, 0.015, .coral); l.e(0, -0.04, 0.022, 0.018, vc(0xb8452f))
    }

    private func paintShop(_ d: Pen, _ w: Double, _ Y: Double, _ front: Bool) {
        guard !front else { return }
        let white = vc(0xfbf6ea), woodC = vc(0xc99a62)
        // 벽 위쪽 줄무늬 차양
        let n = max(8, Int(w / 0.16))
        for i in 0..<n {
            let x = w * Double(i) / Double(n), c = i % 2 == 0 ? Color.coral : white
            d.r(x, 0, w / Double(n) + 0.004, 0.05, 0, c); d.e(x + w / Double(n) / 2, 0.05, w / Double(n) / 2, 0.022, c)
        }
        // 차림표 칠판
        let mx = w * 0.56
        d.r(mx - 0.15, Y * 0.24, 0.3, 0.2, 0.015, .walnut); d.r(mx - 0.135, Y * 0.24 + 0.015, 0.27, 0.17, 0.008, vc(0x3f5a52))
        Self.bread(d, 2, mx - 0.07, Y * 0.24 + 0.13, 0.045); Self.bread(d, 4, mx + 0.06, Y * 0.24 + 0.14, 0.04)
        d.l([(mx - 0.1, Y * 0.24 + 0.16), (mx + 0.1, Y * 0.24 + 0.16)], vc(0xffffff, 0.6), 0.008)
        // 유리 진열장: 빵이 여섯 자리. 누르면 가게에 있는 식구에게 날아간다
        let cw = caseW(w), cx = w * 0.2, x0 = cx - cw / 2
        d.r(x0, Y - 0.1, cw, 0.1, 0.01, woodC); d.r(x0 - 0.01, Y - 0.115, cw + 0.02, 0.03, 0.01, vc(0x8a6238))
        d.r(x0, Y - 0.42, cw, 0.31, 0.02, vc(0xdff3fa, 0.9)); d.r(x0, Y - 0.27, cw, 0.014, 0, vc(0xb9d6e0))
        for s in [0.0, 1.0] { d.r(x0 + s * (cw - 0.02), Y - 0.42, 0.02, 0.31, 0, white) }
        d.r(x0 - 0.015, Y - 0.445, cw + 0.03, 0.035, 0.012, woodC)
        for i in 0..<stock {
            let row = i / 3, col = i % 3, bx = x0 + cw * (0.2 + 0.3 * Double(col)), by = Y - 0.115 - Double(row) * 0.155
            let age = stockK - Double(i) * 0.09, k = age < 0 ? 0 : (age < 0.25 ? sin(age / 0.25 * .pi / 2) * 1.2 : 1.0)
            let hopY = i == stock - 1 && breadK < 0.3 ? sin(breadK / 0.3 * .pi) * 0.03 : 0
            if k > 0 { Self.bread(d, i, bx, by - hopY, min(0.07, cw * 0.11) * k) }
        }
        // 진열장 위 바게트 바구니
        let kx = x0 + cw * 0.3
        for (i, a) in [-0.25, 0.0, 0.22].enumerated() { d.turned(kx + Double(i - 1) * 0.03, Y - 0.47, a).r(-0.02, -0.2, 0.04, 0.22, 0.02, vc(0xd9953f)) }
        d.p([(kx - 0.08, Y - 0.535), (kx + 0.08, Y - 0.535), (kx + 0.065, Y - 0.445), (kx - 0.065, Y - 0.445)], vc(0xb58a58)); d.r(kx - 0.085, Y - 0.545, 0.17, 0.022, 0.01, vc(0x8a6238))
        // 계산대와 금전 등록기: 누르면 딸깍 짤랑
        let tx = counterX(w)
        d.r(tx - 0.16, Y - 0.3, 0.32, 0.3, 0.02, woodC); d.r(tx - 0.18, Y - 0.32, 0.36, 0.04, 0.015, vc(0x8a6238)); d.r(tx - 0.12, Y - 0.24, 0.24, 0.18, 0.015, vc(0xb58a58))
        let pop = tillK < 0.9 ? min(1, tillK / 0.12) * (tillK < 0.6 ? 1 : (0.9 - tillK) / 0.3) : 0
        d.r(tx - 0.085 - pop * 0.07, Y - 0.365, 0.15, 0.04, 0.01, vc(0x3f9a88)); if pop > 0.3 { for i in 0..<2 { d.e(tx - 0.11 - pop * 0.03 + Double(i) * 0.03, Y - 0.368, 0.013, 0.006, .mustard) } }
        d.r(tx - 0.085, Y - 0.45, 0.17, 0.13, 0.025, .sage); d.r(tx - 0.065, Y - 0.5, 0.13, 0.07, 0.015, vc(0x3f9a88)); d.r(tx - 0.05, Y - 0.49, 0.1, 0.035, 0.006, vc(0xfff3c4))
        for i in 0..<6 { d.e(tx - 0.05 + Double(i % 3) * 0.05, Y - 0.415 + Double(i / 3) * 0.04, 0.014, 0.012, white) }
        if pop > 0 { d.r(tx + 0.02, Y - 0.5 - pop * 0.07, 0.035, 0.07, 0.006, white); d.e(tx + 0.0375, Y - 0.5 - pop * 0.07 + 0.02, 0.01, 0.01, .coral) }
        // 가게 문과 문 종: 누르면 손님이 들어온다
        let dx = w - 0.26, open = doorK < 1.6 ? sin(min(1, doorK / 1.6) * .pi) : 0
        d.r(dx - 0.015, Y - 0.6, 0.23, 0.6, 0.02, vc(0x8a6238)); d.r(dx, Y - 0.585, 0.2, 0.585, 0.01, skyLow)
        let dw = 0.2 * (1 - open * 0.55)
        d.r(dx + 0.2 - dw, Y - 0.585, dw, 0.585, 0.01, vc(0x3f9a88)); d.r(dx + 0.2 - dw * 0.85, Y - 0.53, dw * 0.7, 0.26, 0.01, vc(0xdff3fa, 0.9)); d.e(dx + 0.2 - dw * 0.82, Y - 0.24, 0.014, 0.014, .mustard)
        let sway = doorK < 2 ? sin(doorK * 17) * exp(-doorK * 2.2) * 0.6 : 0
        d.l([(dx - 0.01, Y - 0.74), (dx + 0.1, Y - 0.74)], .walnut, 0.02)
        let b = d.turned(dx + 0.1, Y - 0.74, sway)
        b.p([(-0.025, 0.02), (0.025, 0.02), (0.055, 0.1), (-0.055, 0.1)], .mustard); b.e(0, 0.03, 0.026, 0.022, .mustard); b.r(-0.062, 0.095, 0.124, 0.018, 0.009, vc(0xd9a441))
        d.turned(dx + 0.1, Y - 0.7, -sway * 1.4).e(0, 0.115, 0.014, 0.014, .coral)
    }

    // MARK: 손에 든 것, 하는 일, 날아가는 것

    /// 빵 여섯 가지(y는 놓인 바닥, s는 반 너비)
    private static func bread(_ d: Pen, _ kind: Int, _ x: Double, _ y: Double, _ s: Double) {
        let crust = vc(0xd9953f), light = vc(0xf2c988), dk = vc(0xb8742c)
        switch kind % 6 {
        case 0:   // 둥근 빵
            d.e(x, y - s * 0.5, s, s * 0.55, crust); d.e(x - s * 0.2, y - s * 0.7, s * 0.4, s * 0.14, light, -0.2)
        case 1:   // 식빵
            d.r(x - s * 0.9, y - s * 0.8, s * 1.8, s * 0.8, s * 0.15, crust); d.r(x - s, y - s * 1.1, s * 2, s * 0.5, s * 0.25, vc(0xe6ad5c))
        case 2:   // 프레첼
            d.g.stroke(ellipsePath(x * d.k, (y - s * 0.55) * d.k, s * 0.75 * d.k, s * 0.45 * d.k), with: .color(crust), lineWidth: s * 0.3 * d.k)
            d.l([(x - s * 0.45, y - s * 0.15), (x + s * 0.3, y - s * 0.8)], crust, s * 0.24); d.l([(x + s * 0.45, y - s * 0.15), (x - s * 0.3, y - s * 0.8)], crust, s * 0.24)
        case 3:   // 크루아상
            d.arc(x, y - s * 0.05, s * 0.62, crust, s * 0.6); for a in [-0.5, 0.0, 0.5] { d.l([(x + sin(a) * s * 0.36, y - s * 0.05 - cos(a) * s * 0.36), (x + sin(a) * s * 0.86, y - s * 0.05 - cos(a) * s * 0.86)], dk.opacity(0.6), s * 0.07) }
        case 4:   // 바게트
            let b = d.turned(x, y - s * 0.3, -0.2)
            b.r(-s * 1.1, -s * 0.25, s * 2.2, s * 0.5, s * 0.25, crust); for i in 0..<3 { b.l([(-s * 0.6 + Double(i) * s * 0.5, -s * 0.12), (-s * 0.4 + Double(i) * s * 0.5, s * 0.12)], light, s * 0.1) }
        default:  // 곰빵
            for sg in [-1.0, 1.0] { d.e(x + sg * s * 0.62, y - s * 1.0, s * 0.28, s * 0.28, crust) }
            d.e(x, y - s * 0.55, s * 0.85, s * 0.6, crust); d.e(x, y - s * 0.4, s * 0.3, s * 0.22, light)
            for sg in [-1.0, 1.0] { d.e(x + sg * s * 0.34, y - s * 0.7, s * 0.08, s * 0.1, .ink) }
            d.e(x, y - s * 0.46, s * 0.09, s * 0.07, .ink)
        }
    }
    private static func teddy(_ d: Pen, _ x: Double, _ y: Double, _ s: Double) {   // y는 앉은 바닥
        let fur = vc(0xc9884a), pale = vc(0xf2d9b0)
        for sg in [-1.0, 1.0] { d.e(x + sg * s * 0.6, y - s * 0.16, s * 0.3, s * 0.2, fur); d.e(x + sg * s * 0.75, y - s * 0.85, s * 0.2, s * 0.3, fur, sg * 0.6) }
        d.e(x, y - s * 0.6, s * 0.62, s * 0.62, fur); d.e(x, y - s * 0.55, s * 0.36, s * 0.38, pale)
        for sg in [-1.0, 1.0] { d.e(x + sg * s * 0.42, y - s * 1.78, s * 0.2, s * 0.2, fur) }
        d.e(x, y - s * 1.4, s * 0.52, s * 0.48, fur); d.e(x, y - s * 1.28, s * 0.22, s * 0.17, pale)
        for sg in [-1.0, 1.0] { d.e(x + sg * s * 0.2, y - s * 1.48, s * 0.055, s * 0.07, .ink) }
        d.e(x, y - s * 1.32, s * 0.07, s * 0.05, .ink)
        d.p([(x - s * 0.22, y - s * 1.02), (x, y - s * 0.94), (x - s * 0.22, y - s * 0.86)], .coral); d.p([(x + s * 0.22, y - s * 1.02), (x, y - s * 0.94), (x + s * 0.22, y - s * 0.86)], .coral)
    }
    private static func can(_ d: Pen, _ x: Double, _ y: Double, _ s: Double) {   // 물뿌리개(가운데가 x, y)
        d.p([(x + 0.05 * s, y - 0.01 * s), (x + 0.15 * s, y - 0.085 * s), (x + 0.165 * s, y - 0.065 * s), (x + 0.06 * s, y + 0.035 * s)], vc(0x3a82b8))
        d.e(x + 0.16 * s, y - 0.078 * s, 0.022 * s, 0.03 * s, vc(0x3a82b8), 0.7)
        d.r(x - 0.065 * s, y - 0.07 * s, 0.13 * s, 0.14 * s, 0.02 * s, .sky); d.r(x - 0.065 * s, y - 0.02 * s, 0.13 * s, 0.022 * s, 0, vc(0x3a82b8))
        d.g.stroke(ellipsePath((x - 0.07 * s) * d.k, y * d.k, 0.04 * s * d.k, 0.05 * s * d.k), with: .color(vc(0x3a82b8)), lineWidth: 0.018 * s * d.k)
    }
    private static func bag(_ d: Pen, _ s: Double) {   // 빵 봉투(바닥 가운데가 원점)
        d.turned(-0.02 * s, -0.1 * s, -0.2).r(-0.02 * s, -0.14 * s, 0.04 * s, 0.18 * s, 0.02 * s, vc(0xd9953f))
        d.turned(0.03 * s, -0.1 * s, 0.25).r(-0.018 * s, -0.11 * s, 0.036 * s, 0.14 * s, 0.018 * s, vc(0xe6ad5c))
        d.p([(-0.065 * s, -0.115 * s), (0.065 * s, -0.115 * s), (0.055 * s, 0), (-0.055 * s, 0)], vc(0xd9b98a)); d.r(-0.065 * s, -0.125 * s, 0.13 * s, 0.025 * s, 0.005 * s, vc(0xc4a070))
        d.e(0, -0.055 * s, 0.022 * s, 0.022 * s, .coral)
    }

    override func busy(_ g: GraphicsContext, _ n: Int, _ h: Double, _ t: Double, _ hands: inout [(Double, Double)]) {
        let twid = h * 0.14, ty = -h * 0.56
        switch n {
        case 0:   // 긴 나무 삽으로 화덕 속을 살핀다
            let push = sin(t * 1.7) * h * 0.07, hx = -twid - h * 0.1 + push, hy = ty + h * 0.2
            g.stroke(hseg(hx + h * 0.22, hy + h * 0.02, hx - h * 0.5, hy - h * 0.02), with: .color(vc(0xb58a58)), style: StrokeStyle(lineWidth: h * 0.04, lineCap: .round))
            g.fill(ellipsePath(hx - h * 0.58, hy - h * 0.02, h * 0.14, h * 0.045), with: .color(.beech))
            if oven == 1 { g.fill(ellipsePath(hx - h * 0.58, hy - h * 0.07, h * 0.1, h * 0.055), with: .color(vc(0xf4e3c3))) }
            hands = [(hx, hy), (hx + h * 0.2, hy + h * 0.02)]
        case 1:   // 반죽 치대기
            let k = abs(sin(t * 5)) * h * 0.05
            hands = [(twid + h * 0.2, -h * 0.66 + k), (twid + h * 0.36, -h * 0.66 + h * 0.05 - k)]
        case 2:   // 빵 봉투를 들고 손님을 기다린다
            let hx = twid + h * 0.2, hy = ty + h * 0.2 + sin(t * 2.4) * h * 0.012
            var c = g; c.translateBy(x: hx, y: hy + h * 0.05)
            Self.bag(Pen(g: c, k: h), 1.5)
            hands = [(hx - h * 0.09, hy - h * 0.03), (hx + h * 0.09, hy - h * 0.03)]
        case 3:   // 빨래 널기: 두 팔을 들어 집게를 꽂는다
            let k = sin(t * 3) * h * 0.04
            hands = [(-h * 0.14, -h * 1.02 + k), (h * 0.16, -h * 1.02 - k)]
            g.fill(hbox(h * 0.14, -h * 1.1 - k, h * 0.04, h * 0.09, 2), with: .color(vc(0xc99a62)))
        default:  // 물 주기
            let hx = twid + h * 0.2, hy = ty + h * 0.12
            var c = g; c.translateBy(x: hx + h * 0.12, y: hy); c.rotate(by: .radians(0.45 + sin(t * 2) * 0.08))
            Self.can(Pen(g: c, k: h), 0, 0, 2.3)
            hands[1] = (hx, hy)
        }
    }

    override func carry(_ g: GraphicsContext, _ prop: Int, _ h: Double) {
        let d = Pen(g: g, k: h)
        switch prop {
        case 1:   // 김 나는 빵 판
            d.r(-0.24, -0.02, 0.48, 0.04, 0.015, vc(0x8a8f96))
            for i in 0..<3 { Self.bread(d, i == 1 ? 5 : 0, -0.15 + Double(i) * 0.15, -0.02, 0.07) }
            for i in 0..<2 { let f = (T * 0.8 + Double(i) * 0.5).truncatingRemainder(dividingBy: 1); g.fill(ellipsePath(Double(i) * h * 0.14 - h * 0.07, -h * 0.14 - f * h * 0.2, h * 0.03 + f * h * 0.03, h * 0.03 + f * h * 0.03), with: .color(.white.opacity(0.6 * (1 - f)))) }
        case 2: Self.bag(d, 1.6)
        case 3:   // 찻잔
            d.r(-0.07, -0.1, 0.14, 0.1, 0.03, vc(0xfbf6ea)); d.r(-0.07, -0.1, 0.14, 0.03, 0, vc(0xc9884a)); d.e(0, 0.005, 0.11, 0.02, vc(0x4fb8a0))
            let f = (T * 0.8).truncatingRemainder(dividingBy: 1); d.e(0, -0.14 - f * 0.16, 0.025 + f * 0.03, 0.025 + f * 0.03, vc(0xffffff, 0.6 * (1 - f)))
        default: Self.teddy(d, -0.1, 0.1, 0.13)   // 곰 인형을 품에
        }
    }

    override func paintToss(_ g: GraphicsContext, _ kind: Int) {
        let d = Pen(g: g, k: m)
        switch kind {
        case 0: Self.bread(d, 0, 0, 0.035, 0.065)             // 갓 구운 빵
        case 1: Self.bag(d, 0.9)                              // 빵 봉투
        case 2:                                               // 찻잔
            d.r(-0.035, -0.035, 0.07, 0.07, 0.015, vc(0xfbf6ea)); d.r(-0.035, -0.035, 0.07, 0.02, 0, vc(0xc9884a))
        case 3: d.e(0, 0, 0.04, 0.036, vc(0xc9884a)); for (x, y) in [(-0.012, -0.01), (0.014, 0.004), (-0.004, 0.016)] { d.e(x, y, 0.007, 0.007, vc(0x5a3d26)) }   // 과자
        case 4: d.p([(-0.035, -0.02), (0.035, -0.02), (0, 0.05)], .coral); d.e(0, -0.02, 0.035, 0.024, .coral); d.e(0, -0.04, 0.024, 0.01, vc(0x3f9a88))   // 딸기
        case 5: Self.teddy(d, 0, 0.08, 0.075)                 // 곰 인형
        default: d.e(0, 0, 0.03, 0.024, vc(0xe6ad5c))         // 빵 조각
        }
    }

    // MARK: 강아지(발밑이 원점, 오른쪽을 본다). 밀가루를 뒤집어쓰면 하얘진다

    private func paintDog(_ g: GraphicsContext, _ v: HView) {
        let fl = clamp(floury / 1.5, 0, 1) * 0.92
        let c = v.c, fur = vmix(0xdfae6e, 0xffffff, fl), dk = vmix(0x8a5c36, 0xf1ece4, fl), snout = vmix(0xf4e3c3, 0xffffff, fl), d = Pen(g: g, k: c)
        let jerk = sneezeK < 0.3 ? sin(sneezeK / 0.3 * .pi) : 0
        func head(_ p: Pen, shut: Bool) {
            p.e(0, 0, 0.44, 0.4, fur); p.e(0.36, 0.1, 0.26, 0.2, snout); p.e(0.58, 0.03, 0.08, 0.065, .ink)
            p.e(-0.2, 0.08, 0.17, 0.36, dk, 0.3)
            if shut {
                var e = Path(); e.addArc(center: CGPoint(x: c * 0.12, y: -c * 0.08), radius: c * 0.08, startAngle: .radians(0.2), endAngle: .radians(.pi - 0.2), clockwise: false)
                p.g.stroke(e, with: .color(.ink), style: StrokeStyle(lineWidth: 1.4, lineCap: .round))
            } else {
                let k = v.act == .startle ? 1.5 : 1.0
                p.e(0.12, -0.1, 0.065 * k, 0.08 * k, .ink); p.e(0.1, -0.13, 0.022, 0.022, .white)
                if v.act == .tilt || v.act == .munch { p.e(0.4, 0.27, 0.07, 0.07 + abs(sin(v.actT * 9)) * 0.05, .coral) }
            }
        }
        if v.asleep {   // 웅크리고 잔다
            d.e(-0.72, -0.2, 0.3, 0.12, dk, 0.4); d.e(0, -0.34, 0.86, 0.36, fur); d.e(-0.25, -0.46, 0.3, 0.18, dk)
            head(d.turned(0.66, -0.3, 0.35), shut: true)
            return
        }
        let wag = sin(v.t * (v.act == .tilt ? 24 : 9)) * 0.45
        if v.act == .tilt, !v.moving, !v.held {   // 앉아서 앞발을 들고 조른다
            d.turned(-0.42, -0.16, -0.5 + wag).r(-0.56, -0.07, 0.56, 0.14, 0.07, dk)
            d.e(-0.3, -0.16, 0.36, 0.17, fur); d.e(-0.05, -0.56, 0.44, 0.58, fur, 0.15); d.e(0.08, -0.5, 0.24, 0.36, snout, 0.15)
            let paw = abs(sin(v.actT * 8)) * 0.1
            for s in [0.0, 1.0] { d.e(0.36, -0.7 + s * 0.16 - paw, 0.17, 0.085, fur, -0.3) }
            d.e(0.12, -1.0, 0.14, 0.1, .coral)
            head(d.turned(0.2, -1.24, -0.3 + sin(v.actT * 6) * 0.1), shut: false)
            return
        }
        let run = v.moving ? sin(v.t * 15) : 0
        for (x, ph) in [(-0.5, 1.0), (-0.32, -1.0), (0.3, -1.0), (0.48, 1.0)] { d.turned(x, -0.42, run * 0.55 * ph).r(-0.075, 0, 0.15, 0.42, 0.07, ph > 0 ? fur : dk) }
        d.turned(-0.68, -0.76, -0.8 + wag * 0.7).r(-0.06, -0.5, 0.12, 0.5, 0.06, dk)
        d.e(0, -0.7, 0.8, 0.38, fur); d.e(-0.22, -0.82, 0.32, 0.2, dk); d.e(0.52, -0.92, 0.14, 0.2, .coral, -0.5)
        head(d.turned(0.74 - jerk * 0.12, -1.14 + jerk * 0.2 + (v.act == .munch ? abs(sin(v.actT * 9)) * 0.1 : 0), jerk * 0.6 - (v.act == .startle ? 0.25 : 0)), shut: jerk > 0.2)
    }

    // MARK: 마을에 놓이는 그림(문 앞에서 손 흔드는 식구들. 100×100 칸, 땅은 y≈86)

    static func icon(_ g: GraphicsContext, _ t: Double) {
        let d = Pen(g: g, k: 1), skin = vc(0xf0d9b5), white = vc(0xfbf6ea)
        // 제빵사 아저씨
        let b = abs(sin(t * 2.2)) * 2
        d.e(15, 89, 11, 2.4, vc(0x2f3b55, 0.12))
        d.p([(5, 88), (9, 66 - b), (21, 66 - b), (25, 88)], white); d.p([(6.5, 88), (8, 78 - b), (22, 78 - b), (23.5, 88)], vc(0x8fbfd8)); d.p([(12, 66 - b), (18, 66 - b), (15, 71 - b)], .coral)
        d.e(15, 60 - b, 7.6, 7.6, skin)
        d.r(9.6, 42 - b, 10.8, 11, 2, white); for (x, y) in [(11.0, 43.0), (15.0, 41.4), (19.0, 43.0)] { d.e(x, y - b, 4, 3.8, white) }
        d.r(9, 51.4 - b, 12, 2.8, 1.2, vc(0xe3dccb))
        for s in [-1.0, 1.0] { d.e(15 + s * 2.8, 59.5 - b, 0.9, 1.2, .ink); d.e(15 + s * 2, 63 - b, 2.4, 1, vc(0x7a4f2c), s * 0.3) }
        d.e(27, 70 - b + sin(t * 9) * 1.6, 2.2, 2.2, skin)
        // 폴짝거리는 단골 아이
        let h = abs(sin(t * 2.6 + 1)) * 6
        d.e(84, 89, 9, 2, vc(0x2f3b55, 0.12))
        d.p([(76, 88 - h), (79, 73 - h), (89, 73 - h), (92, 88 - h)], .sky); for y in [77.0, 82.0] { d.r(78, y - h, 12, 1.8, 0, white) }
        d.e(84, 68 - h, 6.2, 6.2, skin)
        d.dome(84, 66.4 - h, 6.6, 5.6, .coral); d.r(84, 65 - h, 8.6, 1.9, 0.9, vc(0xb8452f))
        for s in [-1.0, 1.0] { d.e(84 + s * 2.3, 68.8 - h, 0.8, 1.05, .ink) }
        d.e(73, 74 - h + sin(t * 11) * 1.6, 1.9, 1.9, skin)
        // 문 위로 피어오르는 갓 구운 빵
        let by = 27 + sin(t * 1.8) * 3
        for i in 0..<2 { let f = (t * 0.5 + Double(i) * 0.5).truncatingRemainder(dividingBy: 1); d.e(46 + Double(i) * 8 + sin(f * 6) * 1.5, by - 8 - f * 10, 1.6 + f * 2, 1.6 + f * 2, vc(0xffffff, 0.7 * (1 - f))) }
        bread(d, 0, 50, by + 4, 7)
    }
}
