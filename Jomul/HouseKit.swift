import SwiftUI

// 건물 놀이의 공용 틀 — 벽을 떼어 낸 인형의 집(성 CastleToy.swift에서 검증한 방식을 건물마다 쓸 수 있게 일반화).
// 건물 하나는 HouseModel을 물려받은 파일 하나다(견본: Houses/Lighthouse.swift).
//   build()      등장인물(cast)·방(rooms)·칸 배열(layTall/layWide)·하루 계획(plan)·곁에 놓였을 때(pairs)를 채운다
//   paintRoom()  방마다 가구를 그린다(front: false 인형 뒤, true 인형 앞)
//   tap()        방 안 물건을 눌렀을 때. 여기서 send(심부름)·begin(온 식구 이야기)을 부른다
//   step()       물건들의 시간(굽기, 흔들림…)
//   demo()       (확인용) JOMUL_HOUSE_STORY=<이름> 으로 손 없이 벌어질 이야기
// 틀이 맡는 것: 칸 배치(세로·가로·패드), 사다리, 인형의 걷기·집기·앉기·대답, 해와 하루의 때, 등과 어둠, 조각, 이야기의 차례.
// 길이는 모두 m(방 한 칸의 짧은 변)의 배수로 적는다. 방 안 자리는 fx(가로 0…1)와 up(바닥에서의 높이, m의 배수).

func hbox(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ r: Double = 0) -> Path {
    Path(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerRadius: r)
}
func hseg(_ x0: Double, _ y0: Double, _ x1: Double, _ y1: Double) -> Path {
    var p = Path(); p.move(to: CGPoint(x: x0, y: y0)); p.addLine(to: CGPoint(x: x1, y: y1)); return p
}
func hpoly(_ pts: [(Double, Double)]) -> Path {
    var p = Path()
    for (i, q) in pts.enumerated() { if i == 0 { p.move(to: CGPoint(x: q.0, y: q.1)) } else { p.addLine(to: CGPoint(x: q.0, y: q.1)) } }
    p.closeSubpath()
    return p
}

// MARK: - 건물 파일이 적는 자료

/// 자세. sleep·soak는 머리만 내놓는다(이불·욕조·물). busy(n)은 서서 하는 일 — 손과 도구는 건물의 busy()가 그린다.
enum HPose: Equatable { case stand, sit, eat, sleep, soak, nap, busy(Int) }

/// 방 안의 자리(의자·침대·식탁…). 인형을 가까이 내려놓으면 여기 앉는다.
struct HSpot {
    let fx: Double, pose: HPose
    var lift: Double?          // 발(자는 머리)이 놓이는 높이. 비우면 자세마다 정해진 값(앉기 0.1, 식탁 0.3, 침대 0.25, 물 0.3)
    var only: [Int]?           // 이 인형들만 쓰는 자리(횃대, 물속…). 비우면 사람 누구나
    init(_ fx: Double, _ pose: HPose = .stand, lift: Double? = nil, only: [Int]? = nil) { self.fx = fx; self.pose = pose; self.lift = lift; self.only = only }
}

struct HRoom {
    var wall: UInt32?                      // 벽지 색. nil이면 벽·바닥을 틀이 그리지 않는다(바깥으로 트인 곳: 건물이 직접 그린다)
    var window: Double? = nil              // 창의 자리(fx). nil이면 없음
    var lamp: Double? = nil                // 매달린 등의 자리(fx). 누르면 켜지고 꺼진다
    var lampTint: Color = .coral
    var shade: ClosedRange<Double>? = 0...1   // 밤에 어두워지는 가로 범위. nil이면 어두워지지 않는다
    var walk: ClosedRange<Double> = 0.08...0.92   // 인형이 설 수 있는 가로 범위(물 위·난간 밖에는 서지 않게)
    var spots: [HSpot] = []
}

/// 칸 배열. grid는 줄마다 방 번호(같은 번호가 옆으로 이어지면 넓은 방), shaft는 사다리 왼쪽에 놓이는 칸 수.
struct HLayout {
    let grid: [[Int]]
    let shaft: Int
    var side = 0.06, top = 0.25, bottom = 0.955   // 건물 양옆 여백, 지붕선, 땅(화면에 대한 비율)
    var cap = 300.0                               // 방 한 칸의 최대 크기(pt). 패드에서 건물이 지나치게 커지지 않게
    var cols: Int { grid.map(\.count).max() ?? 1 }
    var rows: Int { grid.count }
    func cell(_ room: Int) -> (col: Int, row: Int, span: Int)? {
        for (r, line) in grid.enumerated() {
            guard let c = line.firstIndex(of: room) else { continue }
            var n = 1
            while c + n < line.count, line[c + n] == room { n += 1 }
            return (c, r, n)
        }
        return nil
    }
}

/// 인형이 있을 곳: 방의 정해진 자리(.spot) 또는 방 안 아무 데(.at)
enum HPlace {
    case spot(Int, Int)
    case at(Int, Double, HPose = .stand, lift: Double = 0)
}
struct HGoal { var room: Int; var fx: Double; var pose = HPose.stand; var spot: Int? = nil; var lift = 0.0 }

/// 잠깐 짓는 몸짓·표정
enum HAct { case none, yawn, stretch, startle, tilt, look, ring, munch, hug, dance, cheer }

/// 사람 인형의 생김새(원점: 머리는 머리 중심·반지름 r, 옷 무늬는 발끝·키 h)
struct HLook {
    var robe: UInt32
    var skin: UInt32 = 0xf0d9b5
    var trim: ((GraphicsContext, Double) -> Void)? = nil    // 옷 무늬(몸통 안쪽만 칠해진다)
    var back: ((GraphicsContext, Double) -> Void)? = nil    // 머리 뒤(긴 머리, 두건)
    var top: ((GraphicsContext, Double) -> Void)? = nil     // 머리카락
    var hat: ((GraphicsContext, Double) -> Void)? = nil     // 모자(물에 들어가면 벗는다)
    var beard: ((GraphicsContext, Double) -> Void)? = nil   // 수염(입 뒤)
    var face: ((GraphicsContext, Double) -> Void)? = nil    // 안경·콧수염(얼굴 앞)
}

/// 동물을 그릴 때 받는 것. 원점은 발밑, 오른쪽을 보고 있다(틀이 뒤집어 준다).
struct HView {
    let c: Double                 // 크기(= m × tall)
    let pose: HPose
    let moving: Bool, held: Bool, asleep: Bool, slow: Bool
    let act: HAct, actT: Double
    let t: Double
}

struct HActor {
    var tall: Double                                   // 키(m의 배수). 동물은 몸통 단위
    var voice = 261.63                                 // 톡 치면 내는 소리 높이
    var say: (() -> Void)? = nil                       // 따로 내는 소리(동물 울음)
    var speed = 1.15
    var look: HLook? = nil                             // 사람
    var paint: ((GraphicsContext, HView) -> Void)? = nil   // 동물
    var roams = false                                  // 깨어 있으면 방 안을 어슬렁거린다
    var flies = false                                  // 사다리를 타지 않고 날아간다
    var isPerson: Bool { look != nil }
    static func person(tall: Double, voice: Double, _ look: HLook) -> HActor { HActor(tall: tall, voice: voice, look: look) }
    static func animal(size: Double, speed: Double = 0.9, roams: Bool = false, flies: Bool = false, say: @escaping () -> Void, paint: @escaping (GraphicsContext, HView) -> Void) -> HActor {
        HActor(tall: size, say: say, speed: speed, paint: paint, roams: roams, flies: flies)
    }
}

struct HDoll {
    let kind: Int
    var x = 0.0, y = 0.0, vy = 0.0, up = 0.0
    var goal: HGoal
    var moving = false, falling = false, face = 1.0
    var hop = 9.0, awake = 0.0, zz = 0.0, roam = 3.0
    var held: Int?, grabDX = 0.0, grabDY = 0.0, dragged = 0.0, heldAt = 0.0
    // 심부름: 남은 시간, 걸음 빠르기, 떠나기 전 머뭇거림, 졸음, 닿았을 때·마쳤을 때 할 일
    var errand = 0.0, pace = 1.0, wait = 0.0, drowsy = 0.0
    var then: (() -> Void)?, done: (() -> Void)?
    var act = HAct.none, actT = 0.0, lean = 0.0
    var prop = 0                   // 손에 든 것(건물의 carry()가 그린다)
    var still = false              // 식탁에서 수저를 들지 않고 기다린다
    var dropped = false
    /// 제자리에 가만히 있다(걷지도 떨어지지도 들리지도 머뭇거리지도 않는다)
    var settled: Bool { !moving && !falling && held == nil && wait <= 0 }
}

/// 이야기 한 마디가 시작되는 때
enum HWhen {
    case after(Double)          // 앞 마디에서 이만큼 지나면
    case gathered(Double)       // 모이는 방에 다 모이면(길어도 이만큼만 기다린다)
    case there(Int, Double)     // 그 인형이 제 자리에 닿으면(길어도 이만큼. 아이가 들고 있으면 기다리지 않는다)
}
struct HBeat {
    let when: HWhen
    let run: () -> Void
    init(_ when: HWhen, _ run: @escaping () -> Void) { self.when = when; self.run = run }
}
/// 온 식구가 함께하는 이야기: 저마다 places의 자리로 가고, beats가 차례로 벌어진 뒤 제자리로 돌아간다.
struct HTale {
    let id: String
    var room: Int                 // 모이는 방
    var places: [Int: HPlace]     // 인형 번호 → 이야기 동안 있을 곳(없는 인형은 하던 대로)
    var pace = 1.0
    var lead: Int? = nil          // 머뭇거리지 않고 바로 움직이는 인형(종을 치는 요리사)
    var sleepy = false            // 밤이면 하품하며 졸면서 온다
    var beats: [HBeat] = []
}
/// 아이가 인형 a를 b 곁에(또는 b를 a 곁에) 내려놓았을 때. b가 nil이면 누구든.
struct HPair {
    let a: Int, b: Int?
    var snug = 0.2                // 둘 다 서 있으면 이만큼 바짝 다가선다(키의 배수)
    let run: (Int, Int) -> Void   // (a 인형, 상대 인형)
    init(_ a: Int, _ b: Int?, snug: Double = 0.2, _ run: @escaping (Int, Int) -> Void) { self.a = a; self.b = b; self.snug = snug; self.run = run }
}

/// 조각: 김, 거품, 물방울, 음표, 졸음(Z), 별, 하트, 냄새
enum HBit { case steam, bubble, drop, note, zz, star, heart, smell }

/// 방 안을 누른 자리
struct HTap {
    let x: Double, y: Double                // 화면 좌표
    let lx: Double, ly: Double, up: Double  // 방 안 좌표(왼쪽 위 기준), 바닥에서의 높이
    let w: Double, h: Double, m: Double
    /// 바닥 기준 자리(fx, 높이 up·m) 근처를 눌렀나
    func hit(_ fx: Double, up u: Double, r: Double = 0.16) -> Bool { hypot(lx - w * fx, up - m * u) < max(m * r, 26) }
    /// 벽 기준 자리(fx, fy: 방 높이에 대한 비율) 근처를 눌렀나
    func wall(_ fx: Double, _ fy: Double, r: Double = 0.16) -> Bool { hypot(lx - w * fx, ly - h * fy) < max(m * r, 26) }
    /// 가로 fx0…fx1, 높이 up0…up1(m의 배수) 안을 눌렀나
    func band(_ fx0: Double, _ fx1: Double, up u0: Double, _ u1: Double) -> Bool { lx >= w * fx0 && lx <= w * fx1 && up >= m * u0 && up <= m * u1 }
}

// MARK: - 틀

class HouseModel: ObservableObject, ToyModel {
    // ── 건물 파일이 build()에서 채우는 것
    var cast: [HActor] = []
    var rooms: [HRoom] = []
    var layTall = HLayout(grid: [[0]], shaft: 1), layWide = HLayout(grid: [[0]], shaft: 1)
    var layPadTall: HLayout?, layPadWide: HLayout?     // 패드용 칸 배열(비우면 전화 것을 cap 안에서 쓴다)
    var plan: [[HPlace]] = []                          // [때 0 아침·1 낮·2 저녁·3 밤][인형]
    var pairs: [HPair] = []
    var shellColor: UInt32 = 0xe3d8c4, shellEdge: UInt32 = 0xcbbda3
    var ground: (UInt32, UInt32) = (0x8fd3a0, 0xa8dfb4)

    // ── 건물 파일이 읽는 것
    private(set) var W = 0.0, H = 0.0, T = 0.0, u = 0.0, m = 0.0
    private(set) var phase = 0, dark = 0.0
    private(set) var top = 0.0, bottom = 0.0, bx = 0.0, bw = 0.0, rw = 0.0, rh = 0.0, shaftX = 0.0, shaftW = 0.0
    private(set) var skyLow = Color.cream
    private(set) var tale: HTale?
    private(set) var stage = 0, stageT = 0.0
    var wide: Bool { W > H }
    var lit: [Bool] = []
    var dolls: [HDoll] = []
    let wallT = 6.0, slab = 9.0

    private struct Bit { var kind: HBit; var x: Double, y: Double, vx: Double, vy: Double; var t = 0.0; var life: Double; var size: Double; var lo = -Double.infinity, hi = Double.infinity }
    private struct Toss { var kind: Int; var x: Double, y: Double; var doll = -1; var tx = 0.0, ty = 0.0; var t = 0.0, dur = 0.7; var spin = 0.6; var land: (() -> Void)? }
    private var bits: [Bit] = [], tosses: [Toss] = []
    private var clock = 0.0, turns = 0, auto = 0.0
    private var skip = Int(ProcessInfo.processInfo.environment["JOMUL_HOUSE"] ?? "") ?? 0          // (확인용) 처음에 넘길 때의 수
    private let story = ProcessInfo.processInfo.environment["JOMUL_HOUSE_STORY"] ?? ""             // (확인용) 저절로 벌어질 이야기
    private lazy var script: [(Double, () -> Void)] = demo(story).sorted { $0.0 < $1.0 }
    private var scriptStep = 0
    private var lastDate: Date?
    private var rects: [CGRect] = [], lay = HLayout(grid: [[0]], shaft: 1)
    private var talePlace: [Int: HPlace] = [:]
    private var arrived: [Int] = [], finished: [Int] = []
    private var rolls = Rolls()   // 화면이 돌면 식구들 · 방마다의 가구 · 해가 굴러서 제자리를 찾는다(건물과 방 칸은 그대로)

    init() {
        build()
        lit = [Bool](repeating: false, count: rooms.count)
        dolls = cast.indices.map { HDoll(kind: $0, goal: HGoal(room: 0, fx: 0.5)) }
        for i in dolls.indices { dolls[i].goal = planned(i) }
    }

    // MARK: 건물 파일이 채우는 함수들

    func build() {}
    /// 방 하나의 가구. g의 원점은 방 왼쪽 위, 바닥은 y = h. front가 false면 인형 뒤, true면 인형 앞을 가리는 것(식탁·이불·욕조·물)
    func paintRoom(_ g: GraphicsContext, _ room: Int, _ w: Double, _ h: Double, front: Bool) {}
    /// 건물 겉(지붕·탑·깃발). 방들보다 먼저 그린다. 기본은 방 전체를 감싸는 벽.
    func paintShell(_ ctx: GraphicsContext) {
        ctx.fill(hbox(bx - 10, top - 4, bw + 20, bottom - top + 6, 6), with: .color(Color(hex: shellColor)))
        ctx.fill(hbox(bx - 10, top - 4, bw + 20, 5, 2), with: .color(Color(hex: shellEdge)))
    }
    /// 땅(하늘 다음, 건물 겉보다 먼저)
    func paintGround(_ ctx: GraphicsContext) {
        ctx.fill(Path(CGRect(x: -BLEED, y: bottom - 4, width: W + BLEED * 2, height: H - bottom + BLEED)), with: .color(Color(hex: ground.0)))
        ctx.fill(Path(CGRect(x: -BLEED, y: bottom - 4, width: W + BLEED * 2, height: 5)), with: .color(Color(hex: ground.1)))
    }
    /// 어둠 위에 얹는 것(불빛, 빛줄기, 안개)
    func paintOver(_ ctx: GraphicsContext) {}
    /// 사람이 busy(n) 자세일 때 손과 도구. 원점은 발끝, 키 h. hands[0] 왼손, hands[1] 오른손.
    func busy(_ g: GraphicsContext, _ n: Int, _ h: Double, _ t: Double, _ hands: inout [(Double, Double)]) {}
    /// 손에 든 것(prop). 원점은 받쳐 든 자리.
    func carry(_ g: GraphicsContext, _ prop: Int, _ h: Double) {}
    /// 날아가는 것(toss). 원점은 그 물건의 가운데.
    func paintToss(_ g: GraphicsContext, _ kind: Int) {}
    /// 방 안(등·인형 말고)을 눌렀을 때
    func tap(_ room: Int, _ p: HTap) {}
    /// 건물 밖(하늘·지붕·땅)을 눌렀을 때. 받았으면 true
    func tapOutside(_ x: Double, _ y: Double) -> Bool { false }
    /// 물건들의 시간
    func step(_ dt: Double) {}
    /// 때가 바뀌었을 때(phase가 새 때)
    func phaseChanged() {}
    /// 인형과 이야기 말고도 때가 넘어가면 안 되는 일이 벌어지는 중인가(굽는 중…)
    var busyNow: Bool { false }
    /// (확인용) 이야기 이름 → (몇 초에, 할 일)
    func demo(_ name: String) -> [(Double, () -> Void)] { [] }

    // MARK: 자리

    private func relayout() {
        let pad = min(W, H) >= 700
        lay = pad ? (wide ? layPadWide ?? layWide : layPadTall ?? layTall) : (wide ? layWide : layTall)
        u = min(W, H)
        shaftW = clamp(u * 0.085, 30, 54)
        let cols = lay.cols, inner = lay.shaft > 0 && lay.shaft < cols
        let walls = Double(cols - 1 - (inner ? 1 : 0))
        bw = W * (1 - lay.side * 2)
        rw = (bw - shaftW - wallT * walls) / Double(cols)
        if rw > lay.cap { rw = lay.cap; bw = rw * Double(cols) + shaftW + wallT * walls }
        bx = (W - bw) / 2
        bottom = H * lay.bottom; top = H * lay.top
        rh = (bottom - top) / Double(lay.rows)
        if rh > lay.cap + slab { rh = lay.cap + slab; top = bottom - rh * Double(lay.rows) }
        m = min(rw, rh - slab)
        var colX: [Double] = [], x = bx + (lay.shaft == 0 ? shaftW : 0)
        for c in 0..<cols { colX.append(x); x += rw + (c + 1 == lay.shaft ? shaftW : (c + 1 < cols ? wallT : 0)) }
        shaftX = lay.shaft == 0 ? bx + shaftW / 2 : colX[min(lay.shaft, cols) - 1] + rw + shaftW / 2
        rects = rooms.indices.map { room in
            guard let c = lay.cell(room) else { return .zero }
            let x0 = colX[c.col], x1 = colX[c.col + c.span - 1] + rw
            return CGRect(x: x0, y: top + Double(c.row) * rh, width: x1 - x0, height: rh - slab)
        }
    }
    /// 방 안쪽 네모(바닥 판은 빼고)
    func rect(_ room: Int) -> CGRect { rects.indices.contains(room) ? rects[room] : .zero }
    /// 방 안의 한 점(화면 좌표). up은 바닥에서의 높이(m의 배수)
    func at(_ room: Int, _ fx: Double, up: Double = 0) -> (x: Double, y: Double) {
        let r = rect(room)
        return (Double(r.minX) + fx * Double(r.width), Double(r.maxY) - up * m)
    }
    func roomAt(_ x: Double, _ y: Double) -> Int {
        var best = 0, bd = Double.infinity
        for k in rooms.indices {
            let r = rect(k)
            let dx = max(Double(r.minX) - x, 0, x - Double(r.maxX)), dy = max(Double(r.minY) - y, 0, y - Double(r.maxY) - slab)
            if dx + dy < bd { bd = dx + dy; best = k }
        }
        return best
    }
    /// 그 방이 사다리 통로를 가로지르는가(넓은 방)
    private func spansShaft(_ row: Int) -> Bool {
        guard lay.shaft > 0, lay.shaft < lay.cols, row < lay.grid.count, lay.grid[row].count > lay.shaft else { return false }
        return lay.grid[row][lay.shaft - 1] == lay.grid[row][lay.shaft]
    }
    func height(_ kind: Int) -> Double { m * cast[kind].tall }
    func goal(_ p: HPlace) -> HGoal {
        switch p {
        case .spot(let room, let s):
            let sp = rooms[room].spots[s]
            return HGoal(room: room, fx: sp.fx, pose: sp.pose, spot: s, lift: sp.lift ?? Self.lift(sp.pose))
        case .at(let room, let fx, let pose, let lift):
            return HGoal(room: room, fx: fx, pose: pose, spot: nil, lift: lift)
        }
    }
    private static func lift(_ p: HPose) -> Double {
        switch p {
        case .sit, .nap: return 0.1
        case .eat: return 0.3
        case .sleep: return 0.25
        case .soak: return 0.3
        default: return 0
        }
    }
    private func goalPoint(_ g: HGoal) -> (x: Double, y: Double) { at(g.room, g.fx) }
    /// 지금 때의 계획대로라면 있을 곳
    func planned(_ i: Int) -> HGoal {
        guard plan.indices.contains(phase), plan[phase].indices.contains(i) else { return HGoal(room: 0, fx: 0.5) }
        return goal(plan[phase][i])
    }
    /// 심부름을 마치고 돌아갈 곳(이야기 중이면 이야기 자리)
    func home(_ i: Int) -> HGoal { talePlace[i].map { goal($0) } ?? planned(i) }
    private func headOnly(_ d: HDoll) -> Bool { cast[d.kind].isPerson && d.settled && (d.goal.pose == .sleep || d.goal.pose == .soak) }
    /// 머리(동물은 몸) 중심
    func headPoint(_ d: HDoll) -> (x: Double, y: Double) {
        let h = height(d.kind)
        if !cast[d.kind].isPerson { return (d.x, d.y - d.up - h * 0.5) }
        if headOnly(d) { return (d.x, d.y - m * d.goal.lift - h * 0.21 * (d.goal.pose == .sleep ? 0.6 : 0.75)) }
        return (d.x, d.y - d.up - h * 0.6)
    }
    /// 인형 머리 위(하트·별이 피어오르는 자리)
    func above(_ i: Int) -> (x: Double, y: Double) {
        let d = dolls[i], h = height(d.kind)
        return (d.x, d.y - d.up - (cast[d.kind].isPerson ? h : h * 1.9) - m * 0.04)
    }
    /// 해(달)의 자리. 아침엔 왼쪽, 낮엔 가운데, 저녁엔 오른쪽. 밤과 낮이 바뀔 때는 가라앉았다가 떠오른다.
    private var sun: (x: Double, y: Double, r: Double, moon: Bool, show: Double) {
        let c = clock.truncatingRemainder(dividingBy: 4), k = Int(c) % 4, f = c - Double(Int(c)), n = (k + 1) % 4
        let keys = [0.2, 0.5, 0.8, 0.5], span = wide ? 0.5 : 0.56
        let swap = k >= 2
        let show = swap ? abs(f - 0.5) * 2 : 1.0
        let p = swap ? (f < 0.5 ? keys[k] : keys[n]) : keys[k] + (keys[n] - keys[k]) * f
        let moon = (k == 2 && f >= 0.5) || (k == 3 && f < 0.5)
        let r = clamp(u * 0.06, 20, 32), sk = min(top, H * 0.3)
        let y = max(r * 2, sk * (wide ? 0.46 : 0.36) - sin(p * .pi) * sk * 0.16) + (1 - show) * sk * 0.5
        return (W * (0.5 - span / 2 + span * p), y, r, moon, show)
    }

    // MARK: 하루

    /// 다음 때로 넘어간다(해를 누르거나 50초가 지나면)
    func advance() {
        turns += 1; phase = turns % 4; auto = 0
        // 때가 바뀌면 하던 이야기는 접고 모두 새 자리로 간다
        tale = nil; talePlace = [:]
        for i in dolls.indices where dolls[i].held == nil {
            dolls[i].goal = planned(i); dolls[i].awake = 0
            dolls[i].errand = 0; dolls[i].then = nil; dolls[i].done = nil; dolls[i].pace = 1; dolls[i].wait = 0; dolls[i].drowsy = 0
            dolls[i].act = .none; dolls[i].prop = 0; dolls[i].still = false; dolls[i].dropped = false
        }
        lit = [Bool](repeating: phase == 2, count: rooms.count)   // 저녁엔 불을 켜고, 밤엔 끈다
        phaseChanged()
        let tune: [[Int]] = [[0, 2, 4, 7], [4, 5, 7], [7, 5, 4, 2], [4, 2, 0]]
        notes(tune[phase].map { PENTA[$0] }, gap: 0.13) { S.glass($0, 0.5) }
        Haptic.buzz(8)
    }

    func tick(_ date: Date, _ size: CGSize) {
        let w = Double(size.width), h = Double(size.height)
        let resized = w != W || h != H
        W = w; H = h
        let dt = min(lastDate.map { date.timeIntervalSince($0) } ?? 1 / 60, 1 / 30)
        lastDate = date
        guard dt > 0, W > 0, !rooms.isEmpty else { return }
        if resized { relayout() }
        while skip > 0 { skip -= 1; advance(); clock = Double(turns) }
        if resized || T == 0 {
            for i in dolls.indices {
                let p = goalPoint(dolls[i].goal)
                dolls[i].x = p.x; dolls[i].y = p.y; dolls[i].moving = false; dolls[i].falling = false; dolls[i].up = liftPx(dolls[i])
            }
        }
        let folk = dolls.map { CGPoint(x: $0.x, y: $0.y - $0.up - height($0.kind) * 0.5) }, homes = rooms.indices.map { CGPoint(x: rect($0).midX, y: rect($0).midY) }
        let sp = sun
        rolls.track(size, dt, folk + homes + [CGPoint(x: sp.x, y: sp.y)], r: m * 0.3)
        T += dt
        while scriptStep < script.count, T >= script[scriptStep].0 { scriptStep += 1; script[scriptStep - 1].1() }
        clock += (Double(turns) - clock) * min(1, dt * 2.2)
        let c = clock.truncatingRemainder(dividingBy: 4), k = Int(c) % 4, f = c - Double(Int(c)), n = (k + 1) % 4
        let darks = [0.04, 0.0, 0.42, 1.0], lows: [UInt32] = [0xf7dcc0, 0xf4ecdc, 0xf2b48a, 0x4a4f7a]
        dark = darks[k] + (darks[n] - darks[k]) * f
        skyLow = vmix(lows[k], lows[n], f)
        // 이야기가 벌어지는 동안에는 때가 저절로 넘어가지 않는다(끝나고도 10초는 기다린다)
        auto += dt
        if tale != nil || busyNow || dolls.contains(where: { $0.errand > 0 }) { auto = min(auto, 40) }
        if auto > 50, !dolls.contains(where: { $0.held != nil }) { advance() }

        stepTale(dt)
        arrived = []; finished = []
        for i in dolls.indices { stepDoll(i, dt) }
        for i in finished { let f = dolls[i].done; dolls[i].done = nil; f?() }
        for i in arrived { arrive(i) }
        for k in tosses.indices { tosses[k].t += dt }
        let landed = tosses.filter { $0.t >= $0.dur }
        tosses.removeAll { $0.t >= $0.dur }
        for t in landed { t.land?() }
        step(dt)
        for i in bits.indices {
            bits[i].t += dt
            if bits[i].kind == .drop { bits[i].vy += 900 * dt }
            if bits[i].kind == .bubble { bits[i].vx += sin(T * 4 + Double(i)) * 30 * dt }
            bits[i].x += bits[i].vx * dt; bits[i].y += bits[i].vy * dt
        }
        bits.removeAll { $0.t > $0.life || $0.y < $0.lo || $0.y > $0.hi }
    }

    private func liftPx(_ d: HDoll) -> Double {
        let L = d.goal.lift * m
        guard cast[d.kind].isPerson else { return L }
        switch d.goal.pose {
        case .eat: return max(0, L - height(d.kind) * 0.22)
        case .sleep, .soak: return 0
        default: return L
        }
    }

    private func stepDoll(_ i: Int, _ dt: Double) {
        var d = dolls[i]
        let who = cast[d.kind]
        d.hop += dt
        d.awake = max(0, d.awake - dt)
        d.drowsy = max(0, d.drowsy - dt)
        if d.act != .none {
            let before = d.actT
            d.actT += dt
            if d.act == .munch, Int(d.actT / 0.45) != Int(before / 0.45) { S.crunch(0.2) }
            if d.actT > Self.actLen(d.act) { d.act = .none }
        }
        defer { dolls[i] = d }
        guard d.held == nil else { return }
        if d.drowsy > 3 {   // 졸면서 걷는다
            d.zz += dt
            if d.zz > 1.2 { d.zz = 0; emit(.zz, d.x + m * 0.06, d.y - height(d.kind) - m * 0.04, vx: 9, vy: -20, life: 1.4, size: m * 0.03, free: true) }
        }
        let g = goalPoint(d.goal)
        if d.falling {
            d.vy += 2400 * dt; d.y += d.vy * dt
            if d.y >= g.y {
                d.y = g.y; d.falling = false; d.hop = 0.22
                if who.isPerson { S.knock(.wood, clamp(d.vy / 2600, 0.1, 0.5)) } else { S.tick(3) }
                Haptic.buzz(5)
            }
            return
        }
        // 떠나기 전에 잠깐 멈칫한다(종소리를 듣고, 하품하고…)
        if d.wait > 0 { d.wait -= dt; d.moving = false; return }
        // 어슬렁거리는 동물(이야기나 심부름 중에는 제자리)
        if who.roams, d.goal.pose == .stand, d.goal.spot == nil, !d.moving, d.errand <= 0, tale == nil {
            d.roam -= dt
            if d.roam < 0 { let k = rooms[d.goal.room].walk; d.roam = Double.random(in: 3...7); d.goal.fx = Double.random(in: max(0.12, k.lowerBound)...min(0.9, max(0.13, k.upperBound))) }
        }
        let speed = m * who.speed * d.pace * (d.drowsy > 3 ? 0.65 : 1)
        func toward(_ v: Double, _ t: Double) -> Double { abs(t - v) <= speed * dt ? t : v + (t > v ? 1 : -1) * speed * dt }
        var here = false
        if who.flies {
            // 곧장 날아간다
            let dx = g.x - d.x, dy = g.y - d.y, far = hypot(dx, dy)
            if far > 1 {
                d.moving = true
                let s = min(far, speed * 1.5 * dt)
                d.x += dx / far * s; d.y += dy / far * s
                if abs(dx) > 2 { d.face = dx > 0 ? 1 : -1 }
            } else { here = true }
        } else if abs(d.y - g.y) > 1 {
            // 다른 층이면 사다리로 가서 오르내린다
            d.moving = true
            if abs(d.x - shaftX) > 1 { let nx = toward(d.x, shaftX); d.face = nx >= d.x ? 1 : -1; d.x = nx }
            else { d.y = toward(d.y, g.y) }
        } else if abs(d.x - g.x) > 1 {
            d.moving = true; d.y = g.y
            let nx = toward(d.x, g.x); d.face = nx >= d.x ? 1 : -1; d.x = nx
        } else { here = true }
        if here {
            if d.moving, d.goal.pose == .soak { S.splash(0.4); for _ in 0..<5 { bubble(d.x, d.y - m * d.goal.lift) } }
            if d.moving { arrived.append(i) }
            d.moving = false; d.x = g.x; d.y = g.y
            let asleep = (d.goal.pose == .sleep || d.goal.pose == .nap) && d.awake <= 0
            if asleep {
                d.zz += dt
                if d.zz > 1.5 { d.zz = 0; let hp = headPoint(d); emit(.zz, hp.x + m * 0.08, hp.y - m * 0.1, vx: 9, vy: -20, life: 1.6, size: m * 0.035) }
            }
            // 심부름은 가 닿은 뒤부터 시간을 센다. 다 되면 제자리(이야기 중이면 이야기 자리)로 돌아간다.
            if d.errand > 0 {
                d.errand -= dt
                if d.errand <= 0 { d.errand = 0; d.prop = 0; d.then = nil; d.goal = home(i); finished.append(i) }
            } else { d.pace = 1 }
        }
        let want = d.moving ? (who.flies ? m * 0.22 : 0) : liftPx(d)
        d.up += (want - d.up) * min(1, dt * 12)
    }

    // MARK: 이야기에 쓰는 것들

    private static func actLen(_ a: HAct) -> Double {
        switch a {
        case .none: return 0
        case .yawn: return 1.3
        case .stretch: return 1.1
        case .startle: return 0.9
        case .tilt: return 2.6
        case .look: return 1.6
        case .ring: return 1.3
        case .munch: return 3
        case .hug: return 2.6
        case .dance: return 3.2
        case .cheer: return 1.4
        }
    }
    /// 몸짓을 짓게 한다
    func play(_ i: Int, _ a: HAct) { dolls[i].act = a; dolls[i].actT = 0 }
    /// 폴짝 뛴다(늦추려면 delay)
    func hop(_ i: Int, delay: Double = 0) { dolls[i].hop = -delay }
    /// 제 목소리를 낸다
    func say(_ i: Int, _ v: Double = 0.45) { if let f = cast[dolls[i].kind].say { f() } else { S.boing(cast[dolls[i].kind].voice, v) } }
    /// 자고 있다(이불 속이거나 앉아 조는 중)
    func isAsleep(_ i: Int) -> Bool { dolls[i].settled && (dolls[i].goal.pose == .sleep || dolls[i].goal.pose == .nap) && dolls[i].awake <= 0 }
    /// 손에 들리지 않았고 딴 심부름도 없다
    func free(_ i: Int) -> Bool { dolls[i].held == nil && dolls[i].errand <= 0 && !dolls[i].falling }
    /// 그 방 그 자리에 와서 가만히 있다
    func here(_ i: Int, _ room: Int) -> Bool { dolls[i].settled && dolls[i].goal.room == room }
    /// 그 방에 와 있는 인형들
    func present(_ room: Int) -> [Int] { dolls.indices.filter { here($0, room) } }
    /// 지금 이 이야기가 벌어지는 중인가
    func telling(_ id: String) -> Bool { tale?.id == id }
    func hearts(_ x: Double, _ y: Double, _ n: Int = 3) {
        for k in 0..<n {
            emit(.heart, x + Double.random(in: -0.06...0.06) * m, y - Double(k) * m * 0.05, vx: Double.random(in: -10...10), vy: -26 - Double(k) * 9, life: 1.3 + Double(k) * 0.25, size: m * 0.04, free: true)
        }
    }
    func stars(_ x: Double, _ y: Double, _ n: Int = 4) {
        for _ in 0..<n { emit(.star, x + Double.random(in: -14...14), y + Double.random(in: -14...14), vy: -20, life: 0.6, size: 5, free: true) }
    }
    func bubble(_ x: Double, _ y: Double) {
        emit(.bubble, x, y, vx: Double.random(in: -14...14), vy: Double.random(in: -60 ... -30), life: Double.random(in: 0.9...1.7), size: Double.random(in: 0.022...0.045) * m)
    }
    /// 음표 조각 몇 개
    func tune(_ x: Double, _ y: Double, _ n: Int = 3) {
        for k in 0..<n { emit(.note, x, y, vx: -24 + Double(k) * 20, vy: -44 - Double(k) * 10, life: 1.2, size: 4, free: true) }
    }
    /// 소리를 차례로 낸다
    func notes(_ list: [Double], gap: Double, _ sound: @escaping (Double) -> Void) {
        for (k, f) in list.enumerated() { DispatchQueue.main.asyncAfter(deadline: .now() + Double(k) * gap) { sound(f) } }
    }
    /// 조각 하나. 방 안에서 생긴 것은 그 방 천장과 바닥을 넘지 않는다(free면 넘는다)
    func emit(_ kind: HBit, _ x: Double, _ y: Double, vx: Double = 0, vy: Double = 0, life: Double = 1, size: Double = 6, free: Bool = false) {
        guard bits.count < 180 else { return }
        var b = Bit(kind: kind, x: x, y: y, vx: vx, vy: vy, life: life, size: size)
        for room in rooms.indices where !free {
            let r = rect(room)
            if r.contains(CGPoint(x: x, y: y)) { b.lo = Double(r.minY) + size; b.hi = Double(r.maxY) - size }
        }
        bits.append(b)
    }
    /// 물건을 던진다: 인형에게(toDoll) 또는 어느 점으로(to). 닿으면 land.
    func toss(_ kind: Int, from: (x: Double, y: Double), toDoll: Int, dur: Double = 0.6, spin: Double = 0.6, land: (() -> Void)? = nil) {
        tosses.append(Toss(kind: kind, x: from.x, y: from.y, doll: toDoll, dur: dur, spin: spin, land: land))
    }
    func toss(_ kind: Int, from: (x: Double, y: Double), to: (x: Double, y: Double), dur: Double = 0.7, spin: Double = 0.6, land: (() -> Void)? = nil) {
        tosses.append(Toss(kind: kind, x: from.x, y: from.y, tx: to.x, ty: to.y, dur: dur, spin: spin, land: land))
    }

    /// 인형 하나를 잠깐 다른 데로 보낸다(심부름). stay초 머문 뒤 제자리로 돌아간다. then은 닿았을 때, done은 떠날 때.
    /// 손에 들린 인형과, 온 식구 이야기에 나선 인형은 가지 않는다(force면 간다). 갔으면 true.
    @discardableResult
    func send(_ i: Int, _ to: HPlace, stay: Double, pace: Double = 1, wait: Double = 0, force: Bool = false, then: (() -> Void)? = nil, done: (() -> Void)? = nil) -> Bool {
        guard dolls[i].held == nil, !dolls[i].falling, force || tale == nil || talePlace[i] == nil else { return false }
        let g = goal(to)
        dolls[i].goal = g
        dolls[i].errand = stay; dolls[i].pace = pace; dolls[i].wait = wait; dolls[i].then = then; dolls[i].done = done
        dolls[i].prop = 0; dolls[i].drowsy = 0; dolls[i].dropped = false
        if g.pose != .sleep { dolls[i].awake = 0 }
        return true
    }
    /// 하던 심부름을 접고 제자리로 돌려보낸다
    func recall(_ i: Int) {
        guard dolls[i].held == nil else { return }
        dolls[i].errand = 0; dolls[i].then = nil; dolls[i].done = nil; dolls[i].prop = 0; dolls[i].goal = home(i)
    }
    /// 이미 와 있는 인형의 심부름을 늘린다
    func stay(_ i: Int, _ sec: Double) { if dolls[i].errand > 0 { dolls[i].errand = max(dolls[i].errand, sec) } }

    /// 온 식구 이야기를 시작한다. 하던 이야기·심부름은 그 자리에서 접고 새 자리로 향한다.
    func begin(_ t: HTale) {
        let sleepy = t.sleepy && phase == 3
        tale = t; talePlace = t.places; stage = 0; stageT = 0
        for i in dolls.indices where dolls[i].held == nil && t.places[i] != nil {
            let slept = isAsleep(i)
            var d = dolls[i]
            d.errand = 0; d.then = nil; d.done = nil; d.prop = 0; d.still = false; d.dropped = false; d.awake = 0
            d.pace = t.pace
            d.goal = home(i)
            d.drowsy = sleepy ? 99 : 0
            d.wait = i == t.lead ? 0 : (sleepy ? 1.3 : 0.6) + Double(i) * 0.12
            d.actT = 0
            if sleepy { d.act = cast[d.kind].isPerson ? .yawn : .none } else { d.act = slept ? .startle : .look; d.hop = -Double(i) * 0.06 }
            dolls[i] = d
        }
    }
    /// 이야기 도중에 인형의 자리를 바꾼다(종을 친 요리사가 쟁반을 들고 식당으로)
    func move(_ i: Int, _ to: HPlace) {
        talePlace[i] = to
        if dolls[i].held == nil, dolls[i].errand <= 0 { dolls[i].goal = goal(to) }
    }
    func endTale() {
        tale = nil; talePlace = [:]
        for i in dolls.indices where dolls[i].held == nil {
            dolls[i].drowsy = 0; dolls[i].prop = 0; dolls[i].still = false
            if dolls[i].errand <= 0 { dolls[i].goal = planned(i) }
        }
    }
    private func stepTale(_ dt: Double) {
        guard let t = tale else { return }
        stageT += dt
        guard stage < t.beats.count else { endTale(); return }
        let b = t.beats[stage]
        var go = false
        switch b.when {
        case .after(let s): go = stageT >= s
        case .gathered(let limit):
            // 아직 오는 중인 식구(손에 들렸거나, 딴 심부름 중이거나, 아이가 딴 방에 내려놓은 인형은 기다리지 않는다)
            let coming = dolls.contains { $0.held == nil && $0.errand <= 0 && $0.goal.room == t.room && !$0.settled }
            go = (!coming && stageT > 0.3) || stageT > limit
        case .there(let i, let limit):
            let ok = dolls[i].held == nil && dolls[i].errand <= 0, g = home(i)
            let arrivedThere = ok && dolls[i].settled && dolls[i].goal.room == g.room && abs(dolls[i].goal.fx - g.fx) < 0.01
            go = arrivedThere || stageT > limit || (!ok && stageT > 1.2)
        }
        if go { stage += 1; stageT = 0; b.run() }
    }

    /// 걸어서 자리에 닿았을 때
    private func arrive(_ i: Int) {
        let d = dolls[i]
        if d.dropped { dolls[i].dropped = false; if meet(i) { return } }
        if let f = d.then { dolls[i].then = nil; f(); return }
        // 방에 들어서면 먼저 와 있던 식구와 폴짝 인사한다
        guard tale == nil, d.errand <= 0, cast[d.kind].isPerson, d.goal.pose != .sleep else { return }
        var met = false
        for j in dolls.indices where j != i && cast[dolls[j].kind].isPerson && dolls[j].goal.room == d.goal.room
            && dolls[j].settled && dolls[j].goal.pose != .sleep && dolls[j].goal.pose != .nap {
            dolls[j].hop = 0; met = true
        }
        if met { dolls[i].hop = 0; say(i, 0.3) }
    }

    /// 아이가 인형을 다른 인형 곁에 내려놓았을 때: pairs에 적힌 대로 반긴다.
    private func meet(_ i: Int) -> Bool {
        let a = dolls[i]
        var best: Int?, bd = m * 0.5
        for j in dolls.indices where j != i && dolls[j].held == nil && dolls[j].goal.room == a.goal.room && !dolls[j].moving && !dolls[j].falling {
            let dx = abs(dolls[j].x - a.x)
            if dx < bd { bd = dx; best = j }
        }
        guard let j = best else { return false }
        let b = dolls[j]
        guard let p = pairs.first(where: { ($0.a == a.kind && ($0.b ?? b.kind) == b.kind) || ($0.a == b.kind && ($0.b ?? a.kind) == a.kind) }) else { return false }
        if isAsleep(j) { dolls[j].awake = 5 }
        // 둘 다 서 있는 사람이면 바짝 다가선다
        if a.goal.pose == .stand, b.goal.pose == .stand, cast[a.kind].isPerson, cast[b.kind].isPerson {
            let r = rect(a.goal.room), side = a.x >= b.x ? 1.0 : -1.0
            dolls[i].goal.fx = clamp((b.x + side * (height(a.kind) + height(b.kind)) * p.snug - Double(r.minX)) / Double(r.width), 0.06, 0.94)
        }
        Haptic.buzz(6)
        if p.a == a.kind { p.run(i, j) } else { p.run(j, i) }
        return true
    }
    // 곁에 놓였을 때 흔히 쓰는 반김
    /// 꼭 안아 준다
    func hug(_ i: Int, _ j: Int) {
        let side = dolls[i].x >= dolls[j].x ? 1.0 : -1.0, p = above(i), q = above(j)
        dolls[i].lean = -side; dolls[j].lean = side
        play(i, .hug); play(j, .hug)
        hearts((p.x + q.x) / 2, min(p.y, q.y))
        notes([PENTA[7], PENTA[9]], gap: 0.16) { S.glass($0, 0.45) }
    }
    /// 마주 보고 춤춘다
    func dance(_ i: Int, _ j: Int, _ song: [Int] = [5, 7, 8, 7, 9, 8, 7]) {
        let p = above(i), q = above(j)
        play(i, .dance); play(j, .dance)
        notes(song.map { PENTA[$0] }, gap: 0.3) { S.pluck($0, 0.45) }
        tune((p.x + q.x) / 2, min(p.y, q.y))
    }
    /// 동물을 쓰다듬는다
    func pet(_ animal: Int, _ who: Int) {
        dolls[animal].face = dolls[who].x >= dolls[animal].x ? 1 : -1; dolls[animal].roam = 5
        play(animal, .tilt); hop(who); say(animal)
        let p = above(animal)
        hearts(p.x, p.y, 2)
    }
    /// i가 j에게 물건(toss 종류)을 건넨다. 받으면 land.
    func give(_ i: Int, _ j: Int, _ kind: Int, land: (() -> Void)? = nil) {
        hop(i); S.pop()
        toss(kind, from: (dolls[i].x, dolls[i].y - dolls[i].up - height(dolls[i].kind) * 0.5), toDoll: j, dur: 0.55, land: land)
    }

    /// 인형 하나를 방의 한 곳에 내려놓는다(확인용 이야기에서 손가락 대신)
    func place(_ i: Int, _ room: Int, _ fx: Double) {
        let p = at(room, fx, up: 0.3)
        dolls[i].x = p.x; dolls[i].y = p.y; dolls[i].up = 0; dolls[i].held = nil
        drop(i)
    }
    /// i를 j 옆에 내려놓는다(확인용)
    func beside(_ i: Int, _ j: Int) {
        let g = dolls[j].goal
        place(i, g.room, clamp(g.fx + (g.fx > 0.6 ? -1 : 1) * m * 0.3 / max(1, Double(rect(g.room).width)), 0.08, 0.92))
    }

    // MARK: 그리기

    func draw(_ ctx: GraphicsContext) {
        guard W > 0, !rects.isEmpty else { return }
        let c = clock.truncatingRemainder(dividingBy: 4), k = Int(c) % 4, f = c - Double(Int(c)), n = (k + 1) % 4
        let skyTop: [UInt32] = [0xbfdde0, 0xbcdde6, 0x8d8fbb, 0x1f2a4d]
        ctx.fill(Path(CGRect(x: -BLEED, y: -BLEED, width: W + BLEED * 2, height: H + BLEED * 2)), with: .linearGradient(
            Gradient(colors: [vmix(skyTop[k], skyTop[n], f), skyLow]), startPoint: CGPoint(x: 0, y: -40), endPoint: CGPoint(x: 0, y: wide ? H * 0.9 : max(top * 1.5, H * 0.4))))
        drawSky(ctx)
        paintGround(ctx)
        paintShell(ctx)

        for room in rooms.indices { drawRoom(ctx, room, front: false) }
        drawShaft(ctx)
        let behind: (HDoll) -> Bool = { d in d.settled && (d.goal.pose == .eat || d.goal.pose == .sleep || d.goal.pose == .soak) }
        for d in dolls where behind(d) { drawDoll(roll(ctx, d), d) }
        for room in rooms.indices { drawRoom(ctx, room, front: true) }
        for d in dolls where !behind(d) && d.held == nil { drawDoll(roll(ctx, d), d) }

        // 어둠과 불빛
        for room in rooms.indices {
            let r = rect(room), w = Double(r.width)
            if let s = rooms[room].shade {
                let shade = dark * (lit[room] ? 0.1 : 0.5)
                if shade > 0.01 {
                    ctx.fill(Path(CGRect(x: Double(r.minX) + w * s.lowerBound, y: Double(r.minY), width: w * (s.upperBound - s.lowerBound), height: Double(r.height))), with: .color(Color(hex: 0x1b2647, opacity: shade)))
                }
            }
            if lit[room], let lx0 = rooms[room].lamp {
                let lx = Double(r.minX) + lx0 * w, ly = Double(r.minY) + Double(r.height) * 0.1 + m * 0.1
                ctx.fill(ellipsePath(lx, ly, m * 0.55, m * 0.55), with: .radialGradient(
                    Gradient(colors: [Color(hex: 0xffe08a, opacity: 0.2 + 0.35 * dark), Color(hex: 0xffe08a, opacity: 0)]),
                    center: CGPoint(x: lx, y: ly), startRadius: 2, endRadius: m * 0.55))
            }
        }
        if dark > 0.01 {
            for row in 0..<lay.rows where !spansShaft(row) {
                ctx.fill(Path(CGRect(x: shaftX - shaftW / 2, y: top + Double(row) * rh, width: shaftW, height: rh)), with: .color(Color(hex: 0x1b2647, opacity: dark * 0.4)))
            }
        }
        paintOver(ctx)
        drawBits(ctx)
        for t in tosses {
            var to = (x: t.tx, y: t.ty)
            if dolls.indices.contains(t.doll) { let d = dolls[t.doll]; to = (d.x, d.y - d.up - height(d.kind) * (cast[d.kind].isPerson ? 0.7 : 0.9)) }
            let q = clamp(t.t / t.dur, 0, 1)
            var g = ctx
            g.translateBy(x: t.x + (to.x - t.x) * q, y: t.y + (to.y - t.y) * q - sin(q * .pi) * m * 0.32)
            g.rotate(by: .radians(q * t.spin))
            paintToss(g, t.kind)
        }
        for d in dolls where d.held != nil { drawDoll(ctx, d) }
    }

    private func drawSky(_ ctx: GraphicsContext) {
        let night = clamp((dark - 0.45) / 0.55, 0, 1), sk = max(top, H * 0.2)
        if night > 0.02 {
            for i in 0..<26 {
                let fx = (Double(i) * 0.6180339).truncatingRemainder(dividingBy: 1), fy = (Double(i) * 0.3819 + 0.2).truncatingRemainder(dividingBy: 1)
                let tw = 0.55 + 0.45 * sin(T * 1.7 + Double(i) * 2.1), r = 1.2 + Double(i % 3) * 0.6
                ctx.fill(ellipsePath(W * fx, sk * fy * 0.95 - 20, r, r), with: .color(Color(hex: 0xfff3c4, opacity: night * tw)))
            }
        }
        for (i, cl) in [(0.16, 9.0, 1.0), (0.42, 5.0, 0.7)].enumerated() {
            let x = (T * cl.1 + Double(i) * W * 0.6).truncatingRemainder(dividingBy: W + 200) - 100, y = sk * cl.0 + 10, kk = u * 0.045 * cl.2
            for (dx, r) in [(-1.2, 0.8), (0.0, 1.2), (1.3, 0.9)] {
                ctx.fill(ellipsePath(x + dx * kk, y + (1.2 - r) * kk * 0.6, r * kk * 1.1, r * kk * 0.8), with: .color(Color(hex: 0xfbf6ea, opacity: 0.9 - night * 0.6)))
            }
        }
        // 해와 달: 누르면 다음 때로 넘어간다
        let s = sun
        var g = rolls.on(ctx, dolls.count + rooms.count)
        g.opacity = s.show
        g.translateBy(x: s.x, y: s.y)
        if s.moon {
            g.fill(ellipsePath(0, 0, s.r * 1.6, s.r * 1.6), with: .color(Color(hex: 0xfff3c4, opacity: 0.16)))
            g.fill(ellipsePath(0, 0, s.r, s.r), with: .color(Color(hex: 0xfbf3d4)))
            for (x, y, r) in [(-0.32, -0.28, 0.2), (0.36, 0.16, 0.14), (-0.12, 0.44, 0.11)] { g.fill(ellipsePath(s.r * x, s.r * y, s.r * r, s.r * r), with: .color(Color(hex: 0xe6d9ac))) }
            for sgn in [-1.0, 1.0] {
                var e = Path(); e.addArc(center: CGPoint(x: sgn * s.r * 0.3, y: 0), radius: s.r * 0.1, startAngle: .radians(0), endAngle: .radians(.pi), clockwise: false)
                g.stroke(e, with: .color(.ink.opacity(0.7)), style: StrokeStyle(lineWidth: 2, lineCap: .round))
            }
        } else {
            g.fill(ellipsePath(0, 0, s.r * 1.75, s.r * 1.75), with: .color(Color(hex: 0xdba63f, opacity: 0.2)))
            // 눌러 보라고 가끔 번지는 고리
            let ping = (T * 0.4).truncatingRemainder(dividingBy: 1)
            if auto > 4 { g.stroke(ellipsePath(0, 0, s.r * (1.2 + ping * 1.4), s.r * (1.2 + ping * 1.4)), with: .color(Color(hex: 0xdba63f, opacity: 0.5 * (1 - ping))), lineWidth: 2.5) }
            var rays = g
            rays.rotate(by: .radians(T * 0.25))
            for i in 0..<10 { var r = rays; r.rotate(by: .radians(Double(i) * TAU / 10)); r.fill(hbox(-s.r * 0.1, -s.r * 1.6, s.r * 0.2, s.r * 0.4, s.r * 0.1), with: .color(.mustard)) }
            g.fill(ellipsePath(0, 0, s.r, s.r), with: .color(phase == 2 ? Color(hex: 0xe89a4a) : .mustard))
            for sgn in [-1.0, 1.0] { g.fill(ellipsePath(sgn * s.r * 0.32, -s.r * 0.12, s.r * 0.09, s.r * 0.11), with: .color(.ink)) }
            var smile = Path()
            smile.addArc(center: CGPoint(x: 0, y: s.r * 0.12), radius: s.r * 0.28, startAngle: .radians(0.4), endAngle: .radians(.pi - 0.4), clockwise: false)
            g.stroke(smile, with: .color(.ink), style: StrokeStyle(lineWidth: 2, lineCap: .round))
        }
    }

    /// 사다리. 넓은 방이 가로지르는 줄은 통로 벽 없이 사다리만 지나고, 맨 위 넓은 방에는 바닥 뚜껑으로 올라온다.
    private func drawShaft(_ ctx: GraphicsContext) {
        let x0 = shaftX - shaftW / 2, lw = shaftW * 0.46
        var from = bottom, to = top
        for row in 0..<lay.rows {
            let y0 = top + Double(row) * rh, y1 = y0 + rh
            if spansShaft(row) {
                if row == 0 { from = min(from, y1 - slab - 3); continue }
            } else {
                ctx.fill(Path(CGRect(x: x0, y: y0, width: shaftW, height: rh)), with: .color(Color(hex: 0xb9a98c)))
                ctx.fill(Path(CGRect(x: x0, y: y0, width: 4, height: rh)), with: .color(Color(hex: 0x8f7f66, opacity: 0.35)))
            }
            from = min(from, y0 + 6); to = max(to, y1 - 2)
        }
        guard to > from else { return }
        for sgn in [-1.0, 1.0] {
            ctx.stroke(hseg(shaftX + sgn * lw / 2, from, shaftX + sgn * lw / 2, to), with: .color(.walnut), style: StrokeStyle(lineWidth: 3.5, lineCap: .round))
        }
        var y = from + 8
        while y < to - 4 { ctx.stroke(hseg(shaftX - lw / 2, y, shaftX + lw / 2, y), with: .color(.beech), style: StrokeStyle(lineWidth: 3.5, lineCap: .round)); y += 13 }
    }

    /// 방 하나. 벽·바닥·문·창·등은 틀이, 가구는 건물이 그린다.
    private func drawRoom(_ ctx: GraphicsContext, _ room: Int, front: Bool) {
        let r = rect(room), w = Double(r.width), h = Double(r.height), info = rooms[room]
        var g = ctx
        g.translateBy(x: r.minX, y: r.minY)
        if !front, let wall = info.wall {
            g.fill(Path(CGRect(x: 0, y: 0, width: w, height: h)), with: .color(Color(hex: wall)))
            g.fill(Path(CGRect(x: 0, y: h * 0.7, width: w, height: h * 0.3)), with: .color(.black.opacity(0.05)))
            g.fill(Path(CGRect(x: 0, y: h * 0.7, width: w, height: 3)), with: .color(.white.opacity(0.35)))
            // 바닥 판
            g.fill(Path(CGRect(x: 0, y: h, width: w, height: slab)), with: .color(.beech))
            g.fill(Path(CGRect(x: 0, y: h, width: w, height: 2.5)), with: .color(Color(hex: 0xf0dfbf)))
            // 옆방·사다리로 나가는 문
            if let c = lay.cell(room) {
                var edges: [Double] = []
                if c.col > 0 || lay.shaft == 0 { edges.append(0) }
                if c.col + c.span < lay.cols || lay.shaft == lay.cols { edges.append(w) }
                for edge in edges { g.fill(hbox(edge - 7, h - m * 0.5, 14, m * 0.5, 7), with: .color(Color(hex: 0x5a3d26, opacity: 0.3))) }
            }
            // 창: 바깥 하늘빛이 비친다
            if let fx = info.window {
                let win = windowPath(w, h, fx), wx = fx * w, wy = h * 0.3, wh = m * 0.2
                g.fill(win, with: .color(skyLow))
                g.stroke(win, with: .color(Color(hex: 0xfbf6ea)), lineWidth: 3)
                g.stroke(hseg(wx, wy - wh * 0.5, wx, wy + wh / 2), with: .color(Color(hex: 0xfbf6ea)), lineWidth: 2)
            }
        }
        if !front, let fx = info.lamp {
            // 매달린 등
            let lx = fx * w, ly = h * 0.1
            g.stroke(hseg(lx, 0, lx, ly), with: .color(.walnut), lineWidth: 1.5)
            g.fill(ellipsePath(lx, ly + m * 0.075, m * 0.03, m * 0.03), with: .color(lit[room] ? Color(hex: 0xfff3c4) : Color(hex: 0xcdb48c)))
            g.fill(hpoly([(lx - m * 0.03, ly), (lx + m * 0.03, ly), (lx + m * 0.075, ly + m * 0.07), (lx - m * 0.075, ly + m * 0.07)]), with: .color(info.lampTint))
        }
        // 벽이 있는 방의 가구는 방마다 한 붓으로 굴러 온다(벽 없이 트인 곳은 건물의 일부라 그대로)
        var fg = info.wall == nil ? ctx : rolls.on(ctx, dolls.count + room)
        fg.translateBy(x: r.minX, y: r.minY)
        paintRoom(fg, room, w, h, front: front)
    }

    /// 인형을 그릴 붓: 손에 든 인형은 손가락 아래에, 벽 있는 방에 자리 잡은 인형은 그 방 가구와 함께 구른다
    private func roll(_ ctx: GraphicsContext, _ d: HDoll) -> GraphicsContext {
        guard d.held == nil else { return ctx }
        let room = d.settled && rooms.indices.contains(d.goal.room) && rooms[d.goal.room].wall != nil ? d.goal.room : nil
        return rolls.on(ctx, room.map { dolls.count + $0 } ?? d.kind)
    }
    /// 방 창의 모양(방 안 좌표). 커튼을 그릴 때 clip으로 쓴다.
    func windowPath(_ w: Double, _ h: Double, _ fx: Double) -> Path {
        let wx = fx * w, wy = h * 0.3, ww = m * 0.085, wh = m * 0.2
        var win = Path()
        win.move(to: CGPoint(x: wx - ww, y: wy + wh / 2)); win.addLine(to: CGPoint(x: wx - ww, y: wy - wh * 0.15))
        win.addQuadCurve(to: CGPoint(x: wx + ww, y: wy - wh * 0.15), control: CGPoint(x: wx, y: wy - wh * 0.85))
        win.addLine(to: CGPoint(x: wx + ww, y: wy + wh / 2)); win.closeSubpath()
        return win
    }

    // MARK: 인형

    /// 몸짓에 따른 표정: 입(0 웃음, 양수 벌린 입, 음수 오물오물), 휘둥그레진 눈, 눈길(음수면 위)
    private func mien(_ act: HAct, _ actT: Double) -> (mouth: Double, wide: Bool, look: Double) {
        switch act {
        case .yawn: return (0.35 + 0.65 * sin(clamp(actT / 1.3, 0, 1) * .pi), false, 0)
        case .startle: return (0.55, true, -0.4)
        case .look: return (0, false, -1.3)
        case .munch: return (-1, false, 0)
        case .cheer: return (0.4, false, -0.5)
        default: return (0, false, 0)
        }
    }

    private func drawDoll(_ ctx: GraphicsContext, _ d: HDoll) {
        let h = height(d.kind), settled = d.settled, who = cast[d.kind]
        let pose = settled ? d.goal.pose : HPose.stand
        let jump = d.hop >= 0 && d.hop < 0.4 ? sin(d.hop / 0.4 * .pi) : 0
        var shut = settled && (pose == .sleep || pose == .nap) && d.awake <= 0
        guard let look = who.look else {
            // 동물: 발밑으로 옮기고 보는 쪽으로 뒤집어 건물의 그림에 맡긴다
            let v = HView(c: h, pose: pose, moving: d.moving, held: d.held != nil, asleep: shut, slow: d.moving && d.pace < 0.6, act: d.act, actT: d.actT, t: T + Double(d.kind) * 1.7)
            ctx.volume(CGRect(x: d.x - h * 2, y: d.y - d.up - h * 3, width: h * 4, height: h * 3.4), light: 0.7) { l in
                var q = l
                q.translateBy(x: d.x, y: d.y - d.up - jump * h * 1.2)
                if d.held != nil { q.rotate(by: .radians(sin(T * 6) * 0.15)) }
                q.scaleBy(x: d.face, y: 1)
                who.paint?(q, v)
            }
            return
        }
        if d.drowsy > 0 || d.act == .yawn || d.act == .hug || (d.act == .stretch && d.actT < 0.7) { shut = true }
        if headOnly(d) {
            // 이불(물) 밖으로 머리만 보인다
            let hp = headPoint(d), f = mien(d.act, d.actT)
            var g = ctx
            g.translateBy(x: hp.x, y: hp.y - jump * h * 0.14)
            if pose == .sleep { g.rotate(by: .radians(shut ? 0.22 : 0)) }
            head(g, look, r: h * 0.21, shut: shut, look: f.look, hat: pose == .sleep, mouth: f.mouth, wide: f.wide)
            if pose == .soak {
                for (dx, dy, rr) in [(-0.5, -0.9, 0.4), (0.1, -1.15, 0.5), (0.6, -0.85, 0.36)] {
                    g.fill(ellipsePath(h * 0.21 * dx, h * 0.21 * dy, h * 0.21 * rr, h * 0.21 * rr), with: .color(.white.opacity(0.95)))
                }
            }
            return
        }
        var c = ctx
        if settled, pose == .eat {   // 식탁 윗면 아래로는 보이지 않는다(의자에 앉은 몸이 식탁 밑으로 비치지 않게)
            c.clip(to: Path(CGRect(x: d.x - m, y: d.y - m * 2, width: m * 2, height: m * (2 - d.goal.lift) + 2)))
        }
        c.volume(CGRect(x: d.x - h * 0.6, y: d.y - d.up - h * 1.3, width: h * 1.2, height: h * 1.4), light: 0.7) { l in
            figure(l, d, look, pose: pose, h: h, shut: shut, jump: jump, t: T + Double(d.kind) * 1.7)
        }
    }

    /// 나무 인형 하나(발끝 기준)
    private func figure(_ ctx: GraphicsContext, _ d: HDoll, _ look: HLook, pose: HPose, h: Double, shut: Bool, jump: Double, t: Double) {
        var g = ctx
        let held = d.held != nil, moving = d.moving
        let bob = moving ? abs(sin(t * 10)) * h * 0.04 : sin(t * 2) * h * 0.008
        let act = held ? HAct.none : d.act, at = d.actT
        g.translateBy(x: d.x, y: d.y - d.up - jump * h * 0.22 - bob)
        if moving { g.rotate(by: .radians(d.face * 0.07 + sin(t * 10) * 0.04)) }
        if held { g.rotate(by: .radians(sin(t * 6) * 0.12)) }
        switch act {
        case .hug: g.rotate(by: .radians(d.lean * 0.14 * min(1, at / 0.25) * min(1, (2.6 - at) / 0.3)))   // 기대어 안긴다
        case .dance: g.rotate(by: .radians(sin(at * 7) * 0.13))
        case .stretch: g.scaleBy(x: 1, y: 1 + 0.08 * sin(clamp(at / 1.1, 0, 1) * .pi))
        default: break
        }
        let skin = Color(hex: look.skin)
        let bwid = h * 0.25, twid = h * 0.14, ty = -h * 0.56
        var body = Path()
        body.move(to: CGPoint(x: -bwid, y: 0)); body.addLine(to: CGPoint(x: -twid, y: ty + h * 0.06))
        body.addQuadCurve(to: CGPoint(x: twid, y: ty + h * 0.06), control: CGPoint(x: 0, y: ty - h * 0.06))
        body.addLine(to: CGPoint(x: bwid, y: 0)); body.closeSubpath()
        if held { g.fill(ellipsePath(0, h * 0.12, bwid * 0.9, h * 0.05), with: .color(.black.opacity(0.12))) }
        g.fill(body, with: .color(Color(hex: look.robe)))
        if let trim = look.trim { var tg = g; tg.clip(to: body); trim(tg, h) }
        // 손
        let hy = ty + h * 0.2
        var hands: [(Double, Double)] = [(-twid - h * 0.08, hy), (twid + h * 0.08, hy)]
        switch pose {
        case .eat:
            let up = d.still ? 0 : abs(sin(t * 2.6)) * h * 0.13
            hands[1] = (twid + h * 0.07, ty + h * 0.2 - up)
            g.stroke(hseg(hands[1].0, hands[1].1, hands[1].0 - h * 0.05, hands[1].1 - h * 0.1), with: .color(Color(hex: 0xcfcac0)), style: StrokeStyle(lineWidth: h * 0.03, lineCap: .round))
        case .busy(let n): if !held { busy(g, n, h, t, &hands) }
        default: break
        }
        if held { hands = [(-twid - h * 0.12, ty - h * 0.02), (twid + h * 0.12, ty - h * 0.02)] }
        else if d.hop < 0.7 { hands[1] = (twid + h * 0.14, ty - h * 0.04 + sin(t * 16) * h * 0.03) }   // 손 흔들기
        var bite: (Double, Double)?
        switch act {
        case .yawn: hands[1] = (h * 0.1, -h * 0.62)                                   // 입을 가리고 하품
        case .stretch, .cheer: hands = [(-twid - h * 0.1, ty - h * 0.36), (twid + h * 0.1, ty - h * 0.36)]
        case .startle: hands = [(-twid - h * 0.16, ty), (twid + h * 0.16, ty)]
        case .ring:                                                                    // 손에 든 것을 흔든다
            hands[0] = (-twid - h * 0.16 + sin(t * 28) * h * 0.035, ty - h * 0.1)
        case .munch:
            let yy = -h * 0.58 + abs(sin(at * 7)) * h * 0.07
            hands[1] = (h * 0.15, yy + h * 0.03); bite = (h * 0.11, yy - h * 0.04)
        case .hug:
            let s = d.lean
            hands = [(s * (twid + h * 0.17), hy - h * 0.07), (s * (twid + h * 0.13), hy + h * 0.08)]
        case .dance:
            hands = [(-twid - h * 0.12, ty - h * 0.04 + sin(at * 7) * h * 0.09), (twid + h * 0.12, ty - h * 0.04 - sin(at * 7) * h * 0.09)]
        default: break
        }
        if d.prop != 0, !held {   // 무언가를 받쳐 든다
            let tx = d.face * (twid + h * 0.3), yy = ty - h * 0.18
            var pg = g
            pg.translateBy(x: tx, y: yy)
            carry(pg, d.prop, h)
            hands[d.face > 0 ? 1 : 0] = (tx - d.face * h * 0.08, yy + h * 0.05)
        }
        let f = mien(act, at)
        var hg = g
        hg.translateBy(x: 0, y: -h * 0.74)
        head(hg, look, r: h * 0.21, shut: shut, look: f.look, hat: true, mouth: f.mouth, wide: f.wide)
        for p in hands { g.fill(ellipsePath(p.0, p.1, h * 0.06, h * 0.06), with: .color(skin)) }
        if let b = bite { g.fill(ellipsePath(b.0, b.1, h * 0.065, h * 0.05), with: .color(Color(hex: 0xd9a05a))) }
    }

    private func head(_ g: GraphicsContext, _ look: HLook, r: Double, shut: Bool, look dir: Double, hat: Bool, mouth: Double, wide: Bool) {
        look.back?(g, r)
        g.fill(ellipsePath(0, 0, r, r), with: .color(Color(hex: look.skin)))
        look.top?(g, r)
        if hat { look.hat?(g, r) }
        let ey = r * 0.05 + dir * r * 0.12
        for sgn in [-1.0, 1.0] { g.fill(ellipsePath(sgn * r * 0.62, ey + r * 0.32, r * 0.18, r * 0.12), with: .color(Color(hex: 0xd0694f, opacity: 0.4))) }
        look.beard?(g, r)
        for sgn in [-1.0, 1.0] {
            if shut {
                var e = Path(); e.addArc(center: CGPoint(x: sgn * r * 0.38, y: ey - r * 0.04), radius: r * 0.12, startAngle: .radians(0.2), endAngle: .radians(.pi - 0.2), clockwise: false)
                g.stroke(e, with: .color(.ink), style: StrokeStyle(lineWidth: max(1, r * 0.09), lineCap: .round))
            } else {
                let k = wide ? 1.4 : 1.0
                g.fill(ellipsePath(sgn * r * 0.38, ey, r * 0.11 * k, r * 0.14 * k), with: .color(.ink))
            }
        }
        if mouth > 0 {          // 벌린 입(하품·깜짝)
            g.fill(ellipsePath(0, ey + r * 0.44, r * (0.1 + 0.08 * mouth), r * 0.24 * mouth), with: .color(.ink))
        } else if mouth < 0 {   // 오물오물
            g.fill(ellipsePath(0, ey + r * 0.42, r * 0.15, r * (0.06 + 0.07 * abs(sin(T * 11)))), with: .color(.ink))
        } else {
            var smile = Path()
            smile.addArc(center: CGPoint(x: 0, y: ey + r * 0.22), radius: r * 0.24, startAngle: .radians(0.5), endAngle: .radians(.pi - 0.5), clockwise: false)
            g.stroke(smile, with: .color(.ink), style: StrokeStyle(lineWidth: max(1, r * 0.08), lineCap: .round))
        }
        look.face?(g, r)
    }

    private func drawBits(_ ctx: GraphicsContext) {
        for b in bits {
            let k = b.t / b.life, o = clamp(1 - k, 0, 1)
            switch b.kind {
            case .steam:
                ctx.fill(ellipsePath(b.x, b.y, b.size * (1 + k * 1.6), b.size * (1 + k * 1.6)), with: .color(.white.opacity(0.55 * o)))
            case .bubble:
                ctx.stroke(ellipsePath(b.x, b.y, b.size, b.size), with: .color(.white.opacity(0.9 * min(1, o * 3))), lineWidth: 1.5)
                ctx.fill(ellipsePath(b.x - b.size * 0.3, b.y - b.size * 0.3, b.size * 0.25, b.size * 0.25), with: .color(.white.opacity(0.8 * min(1, o * 3))))
            case .drop:
                ctx.fill(ellipsePath(b.x, b.y, b.size, b.size * 1.8), with: .color(Color(hex: 0x5fa8dc, opacity: 0.9)))
            case .note:
                var g = ctx
                g.translateBy(x: b.x, y: b.y); g.opacity = o
                g.fill(ellipsePath(0, 0, b.size, b.size * 0.8, -0.4), with: .color(.ink))
                g.stroke(hseg(b.size * 0.85, 0, b.size * 0.85, -b.size * 3), with: .color(.ink), style: StrokeStyle(lineWidth: b.size * 0.4, lineCap: .round))
                g.stroke(hseg(b.size * 0.85, -b.size * 3, b.size * 2, -b.size * 2.2), with: .color(.ink), style: StrokeStyle(lineWidth: b.size * 0.4, lineCap: .round))
            case .zz:
                let s = b.size * (0.7 + k * 0.6)
                var z = Path()
                z.move(to: CGPoint(x: b.x - s, y: b.y - s)); z.addLine(to: CGPoint(x: b.x + s, y: b.y - s))
                z.addLine(to: CGPoint(x: b.x - s, y: b.y + s)); z.addLine(to: CGPoint(x: b.x + s, y: b.y + s))
                ctx.stroke(z, with: .color(Color(hex: 0xfbf6ea, opacity: o)), style: StrokeStyle(lineWidth: max(1.5, s * 0.35), lineCap: .round, lineJoin: .round))
            case .heart:
                var g = ctx
                g.translateBy(x: b.x, y: b.y); g.opacity = min(1, o * 2.5)
                let s = b.size * (0.6 + 0.4 * min(1, b.t * 5))
                for sgn in [-1.0, 1.0] { g.fill(ellipsePath(sgn * s * 0.48, -s * 0.3, s * 0.56, s * 0.56), with: .color(.coral)) }
                g.fill(hpoly([(-s * 1.0, -s * 0.08), (s * 1.0, -s * 0.08), (0, s * 1.05)]), with: .color(.coral))
            case .smell:   // 맛있는 냄새: 구불구불 피어오르는 김
                var p = Path()
                let s = b.size, sw = sin(b.t * 3 + b.x * 0.05) * s * 0.7
                p.move(to: CGPoint(x: b.x - sw, y: b.y + s * 1.4))
                p.addCurve(to: CGPoint(x: b.x + sw, y: b.y - s * 1.4), control1: CGPoint(x: b.x + s * 1.3, y: b.y + s * 0.5), control2: CGPoint(x: b.x - s * 1.3, y: b.y - s * 0.5))
                ctx.stroke(p, with: .color(Color(hex: 0xe6b070, opacity: 0.8 * min(1, o * 2) * min(1, b.t * 4))), style: StrokeStyle(lineWidth: max(2.5, s * 0.5), lineCap: .round))
            case .star:
                var star = Path()
                for i in 0..<8 {
                    let a = Double(i) * .pi / 4 + b.t * 3, rr = b.size * (i % 2 == 0 ? 1 : 0.4)
                    let pt = CGPoint(x: b.x + cos(a) * rr, y: b.y + sin(a) * rr)
                    if i == 0 { star.move(to: pt) } else { star.addLine(to: pt) }
                }
                star.closeSubpath()
                ctx.fill(star, with: .color(Color(hex: 0xdba63f, opacity: o)))
            }
        }
    }

    // MARK: 손가락

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        guard !rects.isEmpty else { return }
        let x = Double(p.x), y = Double(p.y), now = CACurrentMediaTime()
        switch phase {
        case .began:
            // 인형 집기(작은 것·앞에 있는 것 먼저)
            var hit: Int?
            for i in dolls.indices.reversed() where dolls[i].held == nil {
                let d = dolls[i], hp = headPoint(d), h = height(d.kind), person = cast[d.kind].isPerson
                let rx = max(h * (person ? 0.4 : 1.0), 24), ry = person ? max(h * 0.62, 26) : max(h * 0.9, 24)
                if abs(x - hp.x) < rx, abs(y - (person ? d.y - d.up - h * 0.5 : hp.y)) < ry || abs(y - hp.y) < 24 { hit = i; break }
            }
            if let i = hit {
                dolls[i].y -= dolls[i].up; dolls[i].up = 0
                dolls[i].held = id; dolls[i].grabDX = dolls[i].x - x; dolls[i].grabDY = dolls[i].y - y
                dolls[i].dragged = 0; dolls[i].heldAt = now; dolls[i].moving = false; dolls[i].falling = false
                Haptic.buzz(4)
                return
            }
            let s = sun
            if hypot(x - s.x, y - s.y) < max(s.r * 1.8, 30) { advance(); return }
            if tapOutside(x, y) { return }
            let room = roomAt(x, y), r = rect(room), w = Double(r.width), h = Double(r.height)
            let lx = x - Double(r.minX), ly = y - Double(r.minY)
            let under = lay.cell(room)?.row == lay.rows - 1 ? m * 0.5 : 0   // 맨 아래 줄은 바닥 아래(물·땅)도 그 방으로 받는다
            guard lx >= -4, lx <= w + 4, ly >= -4, ly <= h + slab + under else { return }
            if let fx = rooms[room].lamp, abs(lx - fx * w) < max(m * 0.14, 24), ly < h * 0.1 + m * 0.2 { toggleLamp(room); return }
            tap(room, HTap(x: x, y: y, lx: lx, ly: ly, up: h - ly, w: w, h: h, m: m))
        case .moved:
            guard let i = dolls.firstIndex(where: { $0.held == id }) else { return }
            let nx = x + dolls[i].grabDX, ny = y + dolls[i].grabDY
            dolls[i].dragged += hypot(nx - dolls[i].x, ny - dolls[i].y)
            if dolls[i].dragged > 8 { dolls[i].x = nx; dolls[i].y = ny }
        case .ended:
            guard let i = dolls.firstIndex(where: { $0.held == id }) else { return }
            dolls[i].held = nil
            if dolls[i].dragged <= 8, now - dolls[i].heldAt < 0.5 {
                // 톡: 폴짝 뛰며 대답한다. 자던 인형은 잠깐 깬다.
                dolls[i].hop = 0; dolls[i].awake = 3
                say(i, 0.6)
                Haptic.buzz(6)
                return
            }
            auto = 0
            drop(i)
        }
    }

    /// 들고 있던 인형을 놓는다: 그 방 바닥으로 떨어지고, 가까운 빈자리가 있으면 거기 앉는다.
    private func drop(_ i: Int) {
        let kind = dolls[i].kind
        let room = roomAt(dolls[i].x, dolls[i].y - height(kind) * 0.4), r = rect(room)
        let raw = (dolls[i].x - Double(r.minX)) / Double(r.width), fx = clamp(raw, rooms[room].walk.lowerBound, rooms[room].walk.upperBound)
        var g = HGoal(room: room, fx: fx)
        let spots = rooms[room].spots
        let taken = Set(dolls.indices.filter { $0 != i && dolls[$0].goal.room == room }.compactMap { dolls[$0].goal.spot })
        let near = min(0.2, m * 0.5 / Double(r.width))
        let open = spots.indices.filter { s in
            !taken.contains(s) && abs(spots[s].fx - raw) < near && (spots[s].only?.contains(kind) ?? cast[kind].isPerson)
        }
        if let s = open.min(by: { abs(spots[$0].fx - raw) < abs(spots[$1].fx - raw) }) { g = goal(.spot(room, s)) }
        dolls[i].goal = g
        dolls[i].x = Double(r.minX) + fx * Double(r.width)
        dolls[i].y = min(dolls[i].y, Double(r.maxY))
        dolls[i].vy = 0; dolls[i].falling = true; dolls[i].moving = true
        // 아이가 옮긴 인형은 하던 심부름을 잊는다. 내려앉으면 곁에 누가 있는지 본다.
        dolls[i].errand = 0; dolls[i].then = nil; dolls[i].done = nil; dolls[i].pace = 1; dolls[i].wait = 0; dolls[i].drowsy = 0
        dolls[i].act = .none; dolls[i].prop = 0; dolls[i].still = false; dolls[i].dropped = true
    }

    /// 등: 끄면 그 방 식구가 졸린 눈, 켜면 깜짝
    func toggleLamp(_ room: Int) {
        lit[room].toggle(); S.click(lit[room]); Haptic.buzz(6)
        if lit[room] { S.glass(PENTA[(room + 2) % PENTA.count], 0.4) }
        for i in dolls.indices where dolls[i].settled && dolls[i].goal.room == room {
            let slept = isAsleep(i)
            if lit[room] {
                if slept { dolls[i].awake = 3 }
                dolls[i].drowsy = 0; dolls[i].hop = 0; play(i, .startle)
            } else if !slept {
                dolls[i].drowsy = 2.8
                if cast[dolls[i].kind].isPerson { play(i, .yawn) }
            }
        }
    }
}

// MARK: - 마을에 놓인 건물(들어가는 문)

/// 이웃 마을의 가운데 건물 위에 얹는 단추. 건물 그림(풍경의 mark)은 그대로 두고,
/// 그 발치에 불 켜진 문과 손 흔드는 식구들을 그려 "들어갈 수 있는 곳"임을 알린다. 건물 어디를 눌러도 열린다.
struct VHouseView: View {
    let play: Play
    let prop: VProp
    let st: VStage
    let t: Double
    let night: Bool
    let fresh: Bool
    var locked = false   // 아직 열리지 않은 집: 문에 리본을 두르고 자물쇠를 단다
    let action: () -> Void

    /// 그 마을 배치에서 가운데 건물(mark 종류)의 자리
    static func anchor(_ lay: VLayout, _ mark: Int) -> VProp? {
        lay.props.first { if case .mark(let k) = $0.kind { return k == mark }; return false }
    }

    var body: some View {
        // 문 그림 칸(100×100 눈금, 땅은 y≈86)의 한 변과, 건물 전체를 덮는 누르는 자리
        let s = max(prop.k * 2.5, 72) * st.u, k = s / 100
        let hw = max(s * 0.62, 36), up = max(prop.k * 3.1 * st.u, s * 0.9), down = s * 0.2
        let w = hw * 2, h = up + down
        Button(action: action) {
            Canvas { ctx, _ in
                var g = ctx
                g.translateBy(x: w / 2 - 50 * k, y: up - 86 * k); g.scaleBy(x: k, y: k)
                Self.door(g, t, night: night, fresh: fresh)
                g.volume(CGRect(x: 0, y: 0, width: 100, height: 100)) { play.icon($0, t) }
                if locked { var r = g; r.translateBy(x: 15, y: 22); r.scaleBy(x: 0.7, y: 0.7); Gift.locked(r, t) }
            }
            .frame(width: w, height: h)
            .contentShape(Rectangle())
        }
        .buttonStyle(VHouseStyle())
        .tumbling()
        .position(x: st.x(prop.x), y: st.y(prop.y, prop.ay) - up + h / 2)
        .accessibilityLabel(LocalizedStringKey(play.name))
        .accessibilityHint(LocalizedStringKey(play.hint))
    }

    /// 활짝 열린 문: 안에서 새어 나오는 불빛, 디딤돌, 문 위로 떠오르는 반짝임
    static func door(_ g: GraphicsContext, _ t: Double, night: Bool, fresh: Bool) {
        let d = Pen(g: g, k: 1), pulse = 0.5 + 0.5 * sin(t * 2.4)
        // 바닥에 번지는 불빛과 발판
        d.e(50, 90, 46 + pulse * 5, 9 + pulse, vc(0xffe08a, night ? 0.4 : 0.3))
        d.e(50, 89, 30, 6, vc(0xfff3c4, 0.55))
        d.r(34, 85, 32, 5, 2, vc(0xd9d3c8)); d.r(30, 89, 40, 5, 2, vc(0xebe6dc))
        // 문틀과 환한 안쪽
        var arch = Path()
        arch.move(to: CGPoint(x: 36, y: 86)); arch.addLine(to: CGPoint(x: 36, y: 60))
        arch.addQuadCurve(to: CGPoint(x: 64, y: 60), control: CGPoint(x: 50, y: 36))
        arch.addLine(to: CGPoint(x: 64, y: 86)); arch.closeSubpath()
        g.fill(arch, with: .color(vc(0xffd978)))
        g.fill(ellipsePath(50, 72, 9 + pulse * 2, 12 + pulse * 2), with: .color(vc(0xfffaf0, 0.75)))
        g.stroke(arch, with: .color(vc(0x8a5c36)), style: StrokeStyle(lineWidth: 3.5, lineJoin: .round))
        // 밖으로 활짝 젖힌 문짝
        d.p([(36, 86), (36, 58), (24, 62), (24, 89)], vc(0xb9783c)); d.e(27, 76, 1.4, 1.4, vc(0xf5c93a))
        // 문에서 떠오르는 반짝임(안 가 본 곳은 더 많이)
        for j in 0..<(fresh ? 5 : 3) {
            let f = (t * 0.33 + Double(j) / 5).truncatingRemainder(dividingBy: 1), x = 50 + sin(f * 5 + Double(j) * 2.1) * (10 + f * 14)
            Pen(g: g, k: 3 + 3 * (1 - f)).star(x / (3 + 3 * (1 - f)), (56 - f * 46) / (3 + 3 * (1 - f)), 1, vc(j % 2 == 0 ? 0xffffff : 0xf5c93a, 1 - f), t + Double(j))
        }
    }
}

private struct VHouseStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.9 : 1, anchor: .bottom)
            .animation(.spring(response: 0.26, dampingFraction: 0.5), value: configuration.isPressed)
    }
}
