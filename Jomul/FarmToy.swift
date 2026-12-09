import SwiftUI

/// 냠냠 목장 — 동물을 한 마리씩 크게 만난다: 토끼·염소·말·돼지·젖소.
/// 화살표를 누르거나 옆으로 쓸면 다음 동물이 걸어 나온다.
/// 쓰다듬으면 눈을 감고 좋아하고, 톡 치면 대답하고, 먹이를 끌어다 주면 받아먹고 폴짝 뛴다.
/// 동물마다 좋아하는 먹이가 다르고, 배불리 먹으면 가끔 선물 상자를 내준다. 열어 본 선물은 선반에 모인다.
final class FarmModel: ObservableObject, ToyModel {
    private struct Heart { var x: Double, y: Double, t = 0.0, drift = 0.0 }
    private struct Crumb { var x: Double, y: Double, vx: Double, vy: Double, t = 0.0, c: Color }
    private struct Flying { var food: Int, slot: Int, x: Double, y: Double }
    /// 선물: 상자로 떨어져(0) 기다리다가, 누르면 열려서(1) 선반 제자리로 날아간다(2)
    private struct Gift { var kind: Int; var x: Double, y: Double, vy = -520.0; var stage = 0, t = 0.0; var fromX = 0.0, fromY = 0.0 }
    private struct Pet { var p: CGPoint, at: Double, moved = 0.0, acc = 0.0 }

    private let count = 5
    /// 지금까지 먹인 끼니. 두 끼마다 새 동물이 한 마리씩 찾아온다(처음엔 토끼 혼자).
    private var fed = UserDefaults.standard.integer(forKey: "jomul-farm-fed")
    private var all = ProcessInfo.processInfo.environment["JOMUL_FARM"] != nil
    private var unlocked: Int { all ? count : clamp(1 + fed / 2, 1, count) }
    private var newcomer: Int?

    /// 처음부터 다시: 토끼 혼자 있던 때로
    func restart() {
        fed = 0; all = false; cur = 0; next = 0; slide = 1; newcomer = nil; eating = nil
        UserDefaults.standard.removeObject(forKey: "jomul-farm-fed")
    }
    private let topK = [2.75, 1.85, 2.2, 1.45, 1.75]      // 머리 중심에서 꼭대기까지(s의 배수)
    private let footK = [3.1, 3.7, 4.4, 3.3, 4.1]         // 머리 중심에서 발끝까지
    private let mouthK = [0.55, 0.78, 1.25, 0.95, 1.02]
    private let crumbs: [Color] = [Color(hex: 0xf28a3a), Color(hex: 0x5fbf7a), Color(hex: 0xd0694f), Color(hex: 0xe2c06a), Color(hex: 0xf2c94c),
                                   Color(hex: 0xd0494f), Color(hex: 0xfbf6ea), Color(hex: 0xf28a3a), Color(hex: 0x5fbf7a)]
    /// 동물마다 차려 주는 먹이: 0 당근, 1 치커리, 2 사과, 3 건초, 4 옥수수, 5 딸기, 6 각설탕, 7 호박, 8 토끼풀
    private let menus = [[0, 5, 8, 1], [3, 1, 8, 2], [2, 6, 0, 3], [4, 7, 2, 5], [3, 8, 4, 7]]
    /// 동물마다 주는 선물 둘: 네잎클로버·데이지 / 치즈·방울 / 편자·리본 / 도토리·버섯 / 우유·아이스크림
    private let giftsOf = [[0, 1], [2, 3], [4, 5], [6, 7], [8, 9]]
    private static let saveKey = "jomul-farm-gifts"

    // 지금 나와 있는 동물과 그 기분
    private var next = 0, slide = 1.0, dir = 1.0
    private var cur = Int(ProcessInfo.processInfo.environment["JOMUL_FARM"] ?? "") ?? 0   // (확인용) 처음 나올 동물
    private var eating: Int?, bites = 0, chew = 0.0
    private var joy = 9.0, blink = 2.0, lookX = 0.0, lookY = 0.0, open = 0.0
    private var sq = 0.0, sqv = 0.0, love = 0.0, idle = 0.0

    private var carry: [Int: (food: Int, slot: Int, p: CGPoint)] = [:]
    private var gift: Gift?
    private var got: [Int] = {
        let saved = UserDefaults.standard.array(forKey: FarmModel.saveKey) as? [Int] ?? []
        return saved.count == 10 ? saved : [Int](repeating: 0, count: 10)
    }()
    private var call = 6.0, greet = false
    private var meals = 0, glow = [Double](repeating: 9, count: 10)
    private var pets: [Int: Pet] = [:]
    private var swipes: [Int: CGPoint] = [:]
    private var hearts: [Heart] = [], bits: [Crumb] = [], flying: [Flying] = []
    private var W = 0.0, H = 0.0, T = 0.0
    private var lastDate: Date?
    private var rolls = Rolls()   // 화면이 돌면 먹이 넷과 화살표 단추가 굴러서 제자리를 찾는다

    // MARK: 자리

    private var wide: Bool { W > H * 1.15 }
    private var fs: Double { clamp(min(W, H) * 0.09, 30, 56) }
    private var ground: Double { H * (wide ? 0.86 : 0.7) }
    /// 동물이 서는 칸의 왼쪽·오른쪽 끝
    private var area: (x0: Double, x1: Double) { wide ? (0, W - fs * 2.7) : (0, W) }
    private var midX: Double { (area.x0 + area.x1) / 2 }
    /// 지금 화면에 보이는(또는 걸어 들어오는) 동물
    private var shown: Int { slide >= 0.5 && slide < 1 ? next : cur }
    private var shelfH: Double { clamp(min(W, H) * 0.075, 50, 78) }
    private var arrowR: Double { clamp(min(W, H) * 0.05, 24, 38) }
    private var s: Double {
        let k = cur
        return min((ground - 14 - shelfH) * 0.92 / (topK[k] + footK[k]), (area.x1 - area.x0) * 0.36 / 1.5)
    }
    private func slot(_ i: Int) -> CGPoint { CGPoint(x: area.x0 + 8 + (area.x1 - area.x0 - 16) * (Double(i) + 0.5) / 10, y: shelfH / 2 + 2) }
    private var slotR: Double { min((area.x1 - area.x0 - 16) / 10 * 0.4, shelfH * 0.33) }
    private var slideX: Double {
        let far = (area.x1 - area.x0) / 2 + s * 2.2
        if slide >= 1 { return 0 }
        if slide < 0.5 { let t = slide * 2; return -dir * t * t * far }
        let t = (slide - 0.5) * 2
        return dir * (1 - t) * (1 - t) * far
    }
    private var hop: Double { joy < 0.55 ? -sin(joy / 0.55 * .pi) * s * 0.6 : 0 }
    private var headX: Double { midX + slideX + lookX * s * 0.14 }
    private var headY: Double { ground - s * footK[cur] + hop + lookY * s * 0.06 }
    private var mouth: CGPoint { CGPoint(x: headX, y: headY + s * mouthK[cur]) }
    private func foodHome(_ i: Int) -> CGPoint {
        if wide { return CGPoint(x: W - fs * 1.35, y: H * (Double(i) + 0.5) / 4) }
        return CGPoint(x: W * (Double(i) + 0.5) / 4, y: H - max(fs * 1.5, (H - ground) * 0.46))
    }
    private func arrow(_ d: Double) -> CGPoint {
        CGPoint(x: d < 0 ? area.x0 + arrowR + 10 : area.x1 - arrowR - 10, y: ground - max(44, s * 1.1))
    }
    private func onAnimal(_ p: CGPoint) -> Bool {
        abs(Double(p.x) - headX) < s * 1.6 && Double(p.y) > headY - s * topK[cur] && Double(p.y) < ground + 6
    }

    // MARK: 움직임

    private func go(_ d: Double) {
        guard slide >= 1, unlocked > 1 else { return }
        dir = d; slide = 0
        next = (cur + Int(d) + unlocked) % unlocked
        S.tick(next); Haptic.buzz(4)
    }

    func tick(_ date: Date, _ size: CGSize) {
        W = Double(size.width); H = Double(size.height)
        let dt = min(lastDate.map { date.timeIntervalSince($0) } ?? 1 / 60, 1 / 30)
        lastDate = date
        guard dt > 0, W > 0 else { return }
        rolls.track(size, dt, (0..<4).map { foodHome($0) } + [arrow(-1), arrow(1)], r: fs)
        if let n = Int(ProcessInfo.processInfo.environment["JOMUL_FARM_EAT"] ?? "") { eating = menus[cur][0]; bites = 4 - n; chew = -30 }   // (확인용) n입 베어 문 채로 멈춰 둔다
        if T == 0, ProcessInfo.processInfo.environment["JOMUL_FARM_GIFT"] != nil {   // (확인용) 선물 상자를 바로 내놓는다
            gift = Gift(kind: giftsOf[cur][0], x: midX + s * 1.9, y: ground - 200); gift?.fromX = midX
            got[2] = 1; got[4] = 3
        }
        T += dt

        // 동물 바꾸기: 걸어 나가고, 다음 동물이 들어와 폴짝 인사한다
        if slide < 1 {
            let before = slide
            slide = min(1, slide + dt / 0.6)
            if before < 0.5, slide >= 0.5 {
                cur = next
                eating = nil; bites = 0; love = 0; open = 0; lookX = 0; lookY = 0; sq = 0; sqv = 0
                pets = [:]
                if gift != nil { openGift() }   // 못 연 선물은 챙겨 간다
            }
            if slide >= 1 {
                joy = 0; sqv += 2; S.animal(cur)
                if greet {   // 새 친구가 왔다
                    greet = false
                    for h in 0..<6 { hearts.append(Heart(x: midX + (Double(h) - 2.5) * s * 0.6, y: headY - s * 1.4, t: -Double(h) * 0.08, drift: Double(h) - 2.5)) }
                    for (i, n) in [4, 5, 7, 9].enumerated() { DispatchQueue.main.asyncAfter(deadline: .now() + Double(i) * 0.12) { S.glass(PENTA[n], 0.5) } }
                    Haptic.buzz(10)
                }
            }
        } else if let n = newcomer, eating == nil, joy > 1.6, gift == nil || gift?.stage == 0 && gift?.vy == 0 {
            // 배불리 먹인 뒤 한숨 돌리면 새 동물이 걸어 들어온다
            newcomer = nil; greet = true
            dir = 1; slide = 0; next = n
            S.tick(n)
        }

        // 가만히 두면 가끔 제 소리로 운다
        call -= dt
        if call < 0 {
            call = Double.random(in: 9...16)
            if slide >= 1, eating == nil, carry.isEmpty, pets.isEmpty { S.animal(cur); sqv += 1.2; open = 0.6 }
        }
        joy += dt
        blink -= dt
        if blink < -0.12 { blink = Double.random(in: 1.5...4.5) }
        idle += dt

        // 쳐다보기: 먹이 > 쓰다듬는 손 > 가끔 두리번
        let m = mouth
        var tx = sin(T * 0.5) * 0.25 * (idle > 3 ? 1 : 0), ty = 0.0, near = 0.0
        if let c = carry.values.min(by: { hypot($0.p.x - m.x, $0.p.y - m.y) < hypot($1.p.x - m.x, $1.p.y - m.y) }) {
            let dx = Double(c.p.x - m.x), dy = Double(c.p.y - m.y), d = max(hypot(dx, dy), 1)
            tx = dx / d * min(1, d / (s * 1.5)); ty = dy / d * min(1, d / (s * 1.5))
            near = clamp(1.25 - d / (s * 3.6), 0, 1)   // 가까울수록 입이 점점 벌어진다
            idle = 0
        } else if let p = pets.values.first {
            tx = clamp(Double(p.p.x - m.x) / (s * 1.5), -1, 1) * 0.6; ty = -0.3
            idle = 0
        }
        let k = min(1, dt * 7)
        lookX += (tx - lookX) * k; lookY += (ty - lookY) * k
        open += (near - open) * min(1, dt * 10)
        love = max(0, love - dt * (pets.isEmpty ? 0.45 : 0))

        // 몸의 말랑한 출렁임. 쓰다듬는 동안은 살짝 눌려 있다.
        let rest = pets.isEmpty ? 0 : 0.045
        sqv += (-220 * (sq - rest) - 13 * sqv) * dt
        sq = clamp(sq + sqv * dt, -0.2, 0.25)

        if let f = eating {
            chew += dt
            if chew > 0.34 {
                chew = 0; bites -= 1
                S.crunch(0.8); Haptic.buzz(4); sqv += 0.9
                for _ in 0..<3 {
                    bits.append(Crumb(x: m.x + Double.random(in: -0.3...0.3) * s, y: m.y, vx: Double.random(in: -140...140), vy: Double.random(in: -220 ... -60), c: crumbs[f]))
                }
                if bites <= 0 {
                    eating = nil; joy = 0; love = min(1, love + 0.5)
                    S.animal(cur); Haptic.buzz(8)
                    for h in 0..<4 { hearts.append(Heart(x: headX + (Double(h) - 1.5) * s * 0.7, y: headY - s * 1.2, t: -Double(h) * 0.1, drift: Double(h) - 1.5)) }
                    // 가끔 선물: 세 번에 한 번은 꼭, 아니면 셋 중 하나 꼴로
                    let before = unlocked
                    fed += 1
                    UserDefaults.standard.set(fed, forKey: "jomul-farm-fed")
                    if unlocked > before { newcomer = unlocked - 1 }
                    meals += 1
                    World.shared.add(12)   // 배불리 먹인 한 끼는 큰 경험
                    if gift == nil, meals % 3 == 0 || Double.random(in: 0...1) < 0.34 {
                        let side = headX < (area.x0 + area.x1) / 2 ? 1.0 : (Bool.random() ? 1.0 : -1.0)
                        gift = Gift(kind: giftsOf[cur][Int.random(in: 0...1)], x: clamp(m.x + side * s * 1.9, area.x0 + 40, area.x1 - 40), y: m.y)
                        gift?.fromX = m.x
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { S.pop(); S.glass(PENTA[7], 0.4) }
                    }
                }
            }
        }
        // 먹이가 입에 닿으면 먹기 시작
        if eating == nil, slide >= 1 {
            for (id, c) in carry where hypot(c.p.x - m.x, c.p.y - fs * 0.5 - m.y) < s * 0.8 + fs * 0.45 {
                eating = c.food; bites = 4; chew = 0.16
                carry[id] = nil
                S.crunch(0.9); Haptic.buzz(6); sqv += 1.2
                break
            }
        }
        // 놓친 먹이는 상자로 스르륵 돌아간다
        for i in flying.indices {
            let h = foodHome(flying[i].slot), kk = min(1, dt * 11)
            flying[i].x += (h.x - flying[i].x) * kk; flying[i].y += (h.y - flying[i].y) * kk
        }
        flying.removeAll { hypot($0.x - foodHome($0.slot).x, $0.y - foodHome($0.slot).y) < 3 }
        for i in glow.indices { glow[i] += dt }
        if var g = gift {
            g.t += dt
            switch g.stage {
            case 0:   // 상자가 포물선으로 튀어나와 통통 튄다
                g.vy += 1900 * dt; g.y += g.vy * dt
                let k = min(1, g.t / 0.5)
                g.fromY = g.fromX + (g.x - g.fromX) * k   // fromY를 지금 x로 쓴다
                let rest = ground - fs * 0.5
                if g.y > rest { g.y = rest; if g.vy > 160 { g.vy = -g.vy * 0.4; S.knock(.wood, 0.3) } else { g.vy = 0 } }
            case 1:   // 열림: 선물이 떠올라 잠깐 보여 준다
                if g.t > 0.9 { g.stage = 2; g.t = 0; g.fromX = g.x; g.fromY = g.y - fs * 1.4 }
            default:  // 선반으로
                if g.t > 0.55 {
                    got[g.kind] += 1; glow[g.kind] = 0
                    UserDefaults.standard.set(got, forKey: FarmModel.saveKey)
                    S.glass(PENTA[8], 0.5); S.bell(1568, 0.25); Haptic.buzz(8)
                    gift = nil
                }
            }
            if gift != nil { gift = g }
        }
        for i in hearts.indices { hearts[i].t += dt; if hearts[i].t > 0 { hearts[i].y -= 70 * dt; hearts[i].x += hearts[i].drift * 14 * dt } }
        hearts.removeAll { $0.t > 1.2 }
        for i in bits.indices { bits[i].t += dt; bits[i].vy += 900 * dt; bits[i].x += bits[i].vx * dt; bits[i].y += bits[i].vy * dt }
        bits.removeAll { $0.t > 0.7 }
    }

    private func openGift() {
        guard var g = gift, g.stage == 0 else { return }
        g.x = g.t < 0.5 ? g.fromY : g.x
        g.stage = 1; g.t = 0
        gift = g
        S.pop(); S.glass(PENTA[5] * 2, 0.5); Haptic.buzz(8)
        for _ in 0..<8 { bits.append(Crumb(x: g.x, y: g.y, vx: Double.random(in: -220...220), vy: Double.random(in: -420 ... -120), c: [Color.mustard, .coral, .sky, .cream][Int.random(in: 0...3)])) }
    }
    private func giftX(_ g: Gift) -> Double { g.stage == 0 && g.t < 0.5 ? g.fromY : g.x }

    // MARK: 그리기

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        let u = min(W, H), s = self.s
        ctx.fill(ellipsePath(W * 0.14, shelfH + u * 0.14, u * 0.11, u * 0.11), with: .color(Color(hex: 0xdba63f, opacity: 0.22)))
        ctx.fill(ellipsePath(W * 0.14, shelfH + u * 0.14, u * 0.065, u * 0.065), with: .color(.mustard))
        var hill = Path()
        hill.move(to: CGPoint(x: -BLEED, y: ground - H * 0.16))
        hill.addQuadCurve(to: CGPoint(x: W + BLEED, y: ground - H * 0.1), control: CGPoint(x: W * 0.55, y: ground - H * 0.32))
        hill.addLine(to: CGPoint(x: W + BLEED, y: H)); hill.addLine(to: CGPoint(x: -BLEED, y: H)); hill.closeSubpath()
        ctx.fill(hill, with: .color(Color(hex: 0xc9ecd0)))
        // 울타리
        let fh = u * 0.2, post = max(8, u * 0.022)
        for r in [0.35, 0.72] { ctx.fill(Path(roundedRect: CGRect(x: -BLEED, y: ground - fh * r - post / 2, width: W + BLEED * 2, height: post), cornerRadius: post / 2), with: .color(.beech)) }
        let gap = u * 0.2
        var px = -gap * 2
        while px < W + gap * 2 {
            ctx.fill(Path(roundedRect: CGRect(x: px - post * 0.6, y: ground - fh, width: post * 1.2, height: fh + 4), cornerRadius: post * 0.6), with: .color(Color(hex: 0xcfa878)))
            px += gap
        }
        ctx.fill(Path(CGRect(x: -BLEED, y: ground, width: W + BLEED * 2, height: H - ground + BLEED)), with: .color(Color(hex: 0x8fd3a0)))
        ctx.fill(Path(CGRect(x: -BLEED, y: ground, width: W + BLEED * 2, height: 6)), with: .color(Color(hex: 0xa8dfb4)))
        // 풀 포기
        for i in 0..<7 {
            let gx = W * (Double(i) + 0.3) / 7 + sin(Double(i) * 2.3) * 12, gy = ground + 14 + Double(i % 3) * 9
            for a in [-0.4, 0.0, 0.4] {
                var blade = Path(); blade.move(to: CGPoint(x: gx, y: gy)); blade.addLine(to: CGPoint(x: gx + sin(a + sin(T * 1.2 + Double(i)) * 0.15) * 9, y: gy - 9))
                ctx.stroke(blade, with: .color(Color(hex: 0x5fb884)), style: StrokeStyle(lineWidth: 2.2, lineCap: .round))
            }
        }

        // 동물: 발을 축으로 말랑하게 출렁이고, 숨 쉬듯 살짝 부푼다
        let ax = midX + slideX, lift = max(0, -hop)
        ctx.fill(ellipsePath(ax, ground + 5, s * 1.7 * (1 - lift / (s * 2)), s * 0.3 * (1 - lift / (s * 2))), with: .color(Color(hex: 0x4a6a3a, opacity: 0.25)))
        var g = ctx
        let breathe = sin(T * 1.8) * 0.012, walk = slide < 1 ? sin(T * 16) * 0.05 : 0
        g.translateBy(x: ax, y: ground + hop)
        g.rotate(by: .radians(lookX * 0.05 + walk))
        g.scaleBy(x: 1 + sq * 0.7 - breathe, y: 1 - sq + breathe)
        g.translateBy(x: lookX * s * 0.14, y: -s * footK[cur] + lookY * s * 0.06)
        g.volume(CGRect(x: -s * 1.6, y: -s * 2.2, width: s * 3.2, height: s * 5.4), light: 1.15, soft: 0.4) { l in
        switch cur {
        case 0: rabbit(l, s)
        case 1: goat(l, s)
        case 2: horse(l, s)
        case 3: pig(l, s)
        default: cow(l, s)
        }
        }
        if let f = eating {
            // 먹이는 작아지지 않는다. 한 입, 두 입, 세 입… 입 쪽부터 베어 문 자국이 늘어난다.
            let m = mouth, nib = sin(clamp(chew / 0.34, 0, 1) * .pi) * fs * 0.06
            drawFood(ctx, f, x: m.x + fs * 1.25 - nib, y: m.y + s * 0.1, size: fs * 1.3, bitten: 4 - bites, held: true)
        }
        for b in bits { ctx.fill(ellipsePath(b.x, b.y, 3.5, 3.5), with: .color(b.c.opacity(clamp(1 - b.t / 0.7, 0, 1)))) }

        drawShelf(ctx)
        // 누가 나와 있는지 알려 주는 점
        for i in 0..<unlocked where unlocked > 1 {
            let on = i == shown, r = on ? 6.0 : 4.0
            ctx.fill(ellipsePath(midX + (Double(i) - Double(unlocked - 1) / 2) * 20, ground + 22, r, r), with: .color(on ? Color.cream : Color(hex: 0xf4ecdc, opacity: 0.45)))
        }
        // 양옆 화살표 단추
        for d in [-1.0, 1.0] where unlocked > 1 {
            let c = arrow(d), r = arrowR, q = arrowR / 24, ctx = rolls.on(ctx, d < 0 ? 4 : 5)
            ctx.fill(ellipsePath(c.x, c.y + 4, r, r), with: .color(Color(hex: 0x8a6238)))
            ctx.fill(ellipsePath(c.x, c.y, r, r), with: .color(.maple))
            ctx.stroke(ellipsePath(c.x, c.y, r - 1, r - 1), with: .color(.white.opacity(0.5)), lineWidth: 1.5)
            var ch = Path()
            ch.move(to: CGPoint(x: c.x - d * 4 * q, y: c.y - 9 * q)); ch.addLine(to: CGPoint(x: c.x + d * 6 * q, y: c.y)); ch.addLine(to: CGPoint(x: c.x - d * 4 * q, y: c.y + 9 * q))
            ctx.stroke(ch, with: .color(.ink.opacity(0.75)), style: StrokeStyle(lineWidth: 4.5 * q, lineCap: .round, lineJoin: .round))
        }

        // 먹이 상자
        let fsz = fs
        let box = wide ? CGRect(x: W - fsz * 2.5, y: 10, width: fsz * 2.3, height: H - 20)
                       : CGRect(x: 10, y: foodHome(0).y - fsz * 1.15, width: W - 20, height: fsz * 2.4)
        ctx.fill(Path(roundedRect: box.offsetBy(dx: 0, dy: 5), cornerRadius: 16), with: .color(Color(hex: 0xb58a58)))
        ctx.fill(Path(roundedRect: box, cornerRadius: 16), with: .color(.maple))
        let menu = menus[shown]
        for i in 0..<4 {
            let p = foodHome(i), ctx = rolls.on(ctx, i)
            ctx.fill(ellipsePath(p.x, p.y + fsz * 0.75, fsz * 0.9, fsz * 0.2), with: .color(Color(hex: 0x4a2d12, opacity: 0.15)))
            drawFood(ctx, menu[i], x: p.x, y: p.y, size: fsz)
        }
        if let g = gift { drawGift(ctx, g) }
        for f in flying { drawFood(ctx, f.food, x: f.x, y: f.y, size: fsz) }
        for c in carry.values {
            ctx.fill(ellipsePath(c.p.x, c.p.y + fsz * 0.5, fsz * 0.8, fsz * 0.18), with: .color(Color(hex: 0x4a2d12, opacity: 0.12)))
            drawFood(ctx, c.food, x: c.p.x, y: c.p.y - fsz * 0.5, size: fsz * 1.2)
        }
        for h in hearts where h.t > 0 {
            let k = u * 0.024 * min(1, h.t * 5), o = clamp(1.2 - h.t, 0, 1)
            var p = Path()
            p.move(to: CGPoint(x: h.x, y: h.y + k * 1.3))
            p.addCurve(to: CGPoint(x: h.x, y: h.y - k * 0.5), control1: CGPoint(x: h.x - k * 2.4, y: h.y - k * 0.2), control2: CGPoint(x: h.x - k * 0.9, y: h.y - k * 1.9))
            p.addCurve(to: CGPoint(x: h.x, y: h.y + k * 1.3), control1: CGPoint(x: h.x + k * 0.9, y: h.y - k * 1.9), control2: CGPoint(x: h.x + k * 2.4, y: h.y - k * 0.2))
            ctx.fill(p, with: .color(Color(hex: 0xd0694f, opacity: o)))
        }
    }

    /// 선물 선반: 아직 못 받은 선물은 흐릿한 그림자로, 받은 선물은 또렷하게(여러 개면 점으로 센다)
    private func drawShelf(_ ctx: GraphicsContext) {
        let x0 = area.x0 + 6, x1 = area.x1 - 6, r = slotR
        ctx.fill(Path(roundedRect: CGRect(x: x0, y: 6, width: x1 - x0, height: shelfH - 6), cornerRadius: 12), with: .color(Color(hex: 0xb58a58)))
        ctx.fill(Path(roundedRect: CGRect(x: x0, y: 3, width: x1 - x0, height: shelfH - 6), cornerRadius: 12), with: .color(.maple))
        for i in 0..<10 {
            let p = slot(i), pulse = glow[i] < 0.5 ? 1 + sin(glow[i] / 0.5 * .pi) * 0.5 : 1
            ctx.fill(ellipsePath(p.x, p.y - 1, r * 1.05, r * 1.05), with: .color(Color(hex: 0x4a2d12, opacity: 0.07)))
            var g = ctx
            if got[i] == 0 { g.opacity = 0.16 }
            drawPrize(g, i, x: p.x, y: p.y - 1, size: r * 0.82 * pulse)
            for k in 0..<min(got[i], 5) where got[i] > 1 {
                ctx.fill(ellipsePath(p.x + (Double(k) - Double(min(got[i], 5) - 1) / 2) * 5, p.y + r + 3, 1.7, 1.7), with: .color(.coral))
            }
        }
    }

    private func drawGift(_ ctx: GraphicsContext, _ gf: Gift) {
        let k = fs * 0.62, x = giftX(gf)
        switch gf.stage {
        case 0:
            let wig = gf.vy == 0 ? sin(T * 9) * max(0, sin(T * 1.6)) * 0.12 : 0
            ctx.fill(ellipsePath(x, ground - fs * 0.45 + k + 3, k * 1.1, k * 0.22), with: .color(Color(hex: 0x4a6a3a, opacity: 0.25)))
            var g = ctx
            g.translateBy(x: x, y: gf.y); g.rotate(by: .radians(wig))
            g.fill(Path(roundedRect: CGRect(x: -k, y: -k * 0.7, width: k * 2, height: k * 1.7), cornerRadius: k * 0.2), with: .color(.sky))
            g.fill(Path(roundedRect: CGRect(x: -k * 1.12, y: -k, width: k * 2.24, height: k * 0.6), cornerRadius: k * 0.18), with: .color(Color(hex: 0x6f9fb3)))
            g.fill(Path(CGRect(x: -k * 0.16, y: -k, width: k * 0.32, height: k * 2)), with: .color(.mustard))
            for sgn in [-1.0, 1.0] { g.fill(ellipsePath(sgn * k * 0.36, -k * 1.2, k * 0.38, k * 0.24, sgn * -0.5), with: .color(.mustard)) }
            g.fill(ellipsePath(0, -k * 1.05, k * 0.16, k * 0.16), with: .color(Color(hex: 0xc8962d)))
            // 눌러 보라는 반짝임
            if gf.vy == 0 {
                for i in 0..<3 {
                    let a = T * 2 + Double(i) * 2.1, tw = max(0, sin(T * 4 + Double(i) * 2))
                    ctx.fill(ellipsePath(x + cos(a) * k * 1.9, gf.y - k * 0.3 + sin(a) * k * 1.5, 3 * tw, 3 * tw), with: .color(Color(hex: 0xfff3c4)))
                }
            }
        case 1:
            let up = min(1, gf.t / 0.3)
            ctx.fill(ellipsePath(x, gf.y - fs * 1.4 * up, fs * 0.9, fs * 0.9), with: .color(Color(hex: 0xfff3c4, opacity: 0.45)))
            drawPrize(ctx, gf.kind, x: x, y: gf.y - fs * 1.4 * up, size: fs * 0.62 * (0.4 + 0.6 * up))
        default:
            let t = clamp(gf.t / 0.55, 0, 1), e = t * t * (3 - 2 * t), to = slot(gf.kind)
            drawPrize(ctx, gf.kind, x: gf.fromX + (to.x - gf.fromX) * e, y: gf.fromY + (to.y - gf.fromY) * e - sin(t * .pi) * 30, size: fs * 0.62 + (slotR * 0.82 - fs * 0.62) * e)
        }
    }

    /// 선물 그림(k는 반지름쯤): 0 네잎클로버, 1 데이지, 2 치즈, 3 방울, 4 편자, 5 리본, 6 도토리, 7 버섯, 8 우유, 9 아이스크림
    private func drawPrize(_ ctx: GraphicsContext, _ kind: Int, x: Double, y: Double, size k: Double) {
        var g = ctx
        g.translateBy(x: x, y: y)
        func rr(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ r: Double) -> Path { Path(roundedRect: CGRect(x: x * k, y: y * k, width: w * k, height: h * k), cornerRadius: r * k) }
        func el(_ x: Double, _ y: Double, _ rx: Double, _ ry: Double, _ rot: Double = 0) -> Path { ellipsePath(x * k, y * k, rx * k, ry * k, rot) }
        func tri(_ p: [(Double, Double)]) -> Path {
            var q = Path()
            for (i, v) in p.enumerated() { let pt = CGPoint(x: v.0 * k, y: v.1 * k); if i == 0 { q.move(to: pt) } else { q.addLine(to: pt) } }
            q.closeSubpath(); return q
        }
        let green = Color(hex: 0x4fa873)
        switch kind {
        case 0:
            g.stroke(Path { p in p.move(to: CGPoint(x: 0, y: 0.1 * k)); p.addQuadCurve(to: CGPoint(x: 0.3 * k, y: k), control: CGPoint(x: 0.3 * k, y: 0.5 * k)) }, with: .color(green), style: StrokeStyle(lineWidth: 0.14 * k, lineCap: .round))
            for i in 0..<4 { let a = Double(i) * .pi / 2 + .pi / 4; g.fill(el(cos(a) * 0.42, sin(a) * 0.42 - 0.1, 0.42, 0.42), with: .color(i % 2 == 0 ? Color(hex: 0x5fbf7a) : green)) }
        case 1:
            for i in 0..<8 { let a = Double(i) * .pi / 4; g.fill(el(cos(a) * 0.55, sin(a) * 0.55, 0.42, 0.2, a), with: .color(Color(hex: 0xfbf6ea))) }
            g.fill(el(0, 0, 0.32, 0.32), with: .color(.mustard))
        case 2:
            g.fill(tri([(-0.95, 0.6), (0.95, 0.6), (0.95, -0.15), (-0.2, -0.7)]), with: .color(Color(hex: 0xf2c94c)))
            g.fill(tri([(-0.95, 0.6), (0.95, 0.6), (0.95, 0.25), (-0.95, 0.25)]), with: .color(Color(hex: 0xe0b03a)))
            for (hx, hy, r) in [(0.1, -0.1, 0.16), (0.55, 0.02, 0.11), (-0.3, 0.42, 0.1), (0.5, 0.44, 0.08)] { g.fill(el(hx, hy, r, r), with: .color(Color(hex: 0xc8962d))) }
        case 3:
            g.fill(tri([(-0.45, -0.5), (0.45, -0.5), (0.85, 0.6), (-0.85, 0.6)]), with: .color(.mustard))
            g.fill(el(0, -0.5, 0.45, 0.35), with: .color(.mustard))
            g.fill(rr(-0.9, 0.5, 1.8, 0.22, 0.1), with: .color(Color(hex: 0xc8962d)))
            g.fill(el(0, 0.85, 0.2, 0.2), with: .color(Color(hex: 0xa87a22)))
            g.fill(el(0, -0.92, 0.16, 0.16), with: .color(.coral))
        case 4:
            var u = Path()
            u.addArc(center: CGPoint(x: 0, y: -0.1 * k), radius: 0.62 * k, startAngle: .radians(0.35), endAngle: .radians(.pi - 0.35), clockwise: true)
            g.stroke(u, with: .color(Color(hex: 0x8c949b)), style: StrokeStyle(lineWidth: 0.4 * k, lineCap: .round))
            for a in [0.9, 1.57, 2.24, -0.2, 3.34] { g.fill(el(-cos(a) * 0.62, -0.1 - sin(a) * 0.62, 0.06, 0.06), with: .color(Color(hex: 0x4a4f55))) }
        case 5:
            g.fill(tri([(-0.35, 0.2), (-0.6, 1.0), (-0.15, 0.75), (0, 0.3)]), with: .color(.sky))
            g.fill(tri([(0.35, 0.2), (0.6, 1.0), (0.15, 0.75), (0, 0.3)]), with: .color(.sky))
            for i in 0..<10 { let a = Double(i) * .pi / 5; g.fill(el(cos(a) * 0.55, sin(a) * 0.55 - 0.2, 0.2, 0.2), with: .color(.coral)) }
            g.fill(el(0, -0.2, 0.5, 0.5), with: .color(.mustard))
            g.fill(el(0, -0.2, 0.26, 0.26), with: .color(Color(hex: 0xfbf6ea)))
        case 6:
            g.fill(el(0, 0.2, 0.55, 0.72), with: .color(Color(hex: 0xc9864c)))
            g.fill(el(-0.18, 0.1, 0.12, 0.3, 0.2), with: .color(.white.opacity(0.3)))
            g.fill(rr(-0.66, -0.62, 1.32, 0.5, 0.24), with: .color(.walnut))
            g.fill(rr(-0.07, -0.95, 0.14, 0.4, 0.07), with: .color(.walnut))
        case 7:
            g.fill(rr(-0.25, -0.1, 0.5, 0.95, 0.2), with: .color(Color(hex: 0xfbf6ea)))
            var cap = Path()
            cap.addArc(center: CGPoint(x: 0, y: 0), radius: 0.9 * k, startAngle: .radians(.pi), endAngle: .radians(TAU), clockwise: false)
            cap.closeSubpath()
            g.fill(cap, with: .color(.coral))
            for (hx, hy, r) in [(-0.45, -0.3, 0.16), (0.2, -0.55, 0.19), (0.55, -0.2, 0.11)] { g.fill(el(hx, hy, r, r), with: .color(Color(hex: 0xfbf6ea))) }
        case 8:
            g.fill(rr(-0.5, -0.35, 1.0, 1.3, 0.2), with: .color(Color(hex: 0xfbf6ea)))
            g.fill(rr(-0.28, -0.8, 0.56, 0.6, 0.12), with: .color(Color(hex: 0xfbf6ea)))
            g.fill(rr(-0.34, -0.98, 0.68, 0.24, 0.1), with: .color(.sky))
            g.fill(rr(-0.5, 0.05, 1.0, 0.45, 0), with: .color(.sky))
            g.fill(el(0, 0.27, 0.16, 0.16), with: .color(Color(hex: 0xfbf6ea)))
        default:
            g.fill(tri([(-0.5, -0.05), (0.5, -0.05), (0, 1.0)]), with: .color(Color(hex: 0xd9a05a)))
            g.fill(el(0, -0.3, 0.6, 0.55), with: .color(Color(hex: 0xf2bcb0)))
            g.fill(el(-0.2, -0.5, 0.16, 0.1, -0.5), with: .color(.white.opacity(0.5)))
            g.fill(el(0.1, -0.88, 0.13, 0.13), with: .color(.coral))
        }
    }

    private func face(_ g: GraphicsContext, _ s: Double, eyeX: Double, eyeY: Double, mouthY: Double, mouthW: Double) {
        let lx = lookX * s * 0.07, ly = lookY * s * 0.07, happy = joy < 0.9 || love > 0.3
        for sgn in [-1.0, 1.0] {
            g.fill(ellipsePath(sgn * eyeX * 1.5 * s, (eyeY + 0.42) * s, s * 0.2, s * 0.12), with: .color(Color(hex: 0xe58a7a, opacity: 0.18 + 0.4 * love)))
            let ex = sgn * eyeX * s + lx, ey = eyeY * s + ly
            if happy {
                var arc = Path()
                arc.addArc(center: CGPoint(x: ex, y: ey + s * 0.06), radius: s * 0.13, startAngle: .radians(.pi), endAngle: .radians(TAU), clockwise: false)
                g.stroke(arc, with: .color(.ink), style: StrokeStyle(lineWidth: s * 0.07, lineCap: .round))
            } else {
                g.fill(ellipsePath(ex, ey, s * 0.12, blink < 0 ? s * 0.02 : s * 0.14), with: .color(.ink))
                if blink >= 0 { g.fill(ellipsePath(ex - s * 0.035, ey - s * 0.05, s * 0.04, s * 0.04), with: .color(.white)) }
            }
        }
        // 씹을 때는 입이 오물오물, 먹이가 가까우면 아 벌린다
        let chewing = eating != nil ? abs(sin(chew / 0.34 * .pi)) : 0, gape = max(open, chewing * 0.75)
        if gape > 0.08 {
            g.fill(ellipsePath(0, mouthY * s, mouthW * s * (0.6 + gape * 0.5), s * 0.06 + gape * s * 0.22), with: .color(Color(hex: 0x8a3c2c)))
            g.fill(ellipsePath(0, mouthY * s + gape * s * 0.12, mouthW * s * 0.4, gape * s * 0.09), with: .color(Color(hex: 0xe9867a)))
        } else {
            var m = Path()
            m.addArc(center: CGPoint(x: 0, y: (mouthY - 0.1) * s), radius: mouthW * s, startAngle: .radians(0.5), endAngle: .radians(.pi - 0.5), clockwise: false)
            g.stroke(m, with: .color(.ink), style: StrokeStyle(lineWidth: s * 0.06, lineCap: .round))
        }
    }

    /// 귀가 쫑긋: 가끔 저절로, 먹이를 보거나 쓰다듬으면 더
    private var perk: Double { open * 0.14 + love * 0.1 + max(0, sin(T * 0.9)) * max(0, sin(T * 7)) * 0.05 }

    private func rabbit(_ g: GraphicsContext, _ s: Double) {
        let fur = Color(hex: 0xf1eadd), pink = Color(hex: 0xe9b3a6)
        for sgn in [-1.0, 1.0] { g.fill(ellipsePath(sgn * s * 0.65, s * 3.02, s * 0.5, s * 0.22), with: .color(fur)) }
        g.fill(ellipsePath(0, s * 1.9, s * 1.2, s * 1.3), with: .color(fur))
        g.fill(ellipsePath(0, s * 2.1, s * 0.7, s * 0.85), with: .color(.white.opacity(0.6)))
        for sgn in [-1.0, 1.0] {
            let tw = sgn * (0.16 + sin(T * 1.1 + sgn) * 0.05 + perk) - lookX * 0.12
            g.fill(ellipsePath(sgn * s * 0.5, -s * 1.7, s * 0.34, s * 1.0, tw), with: .color(fur))
            g.fill(ellipsePath(sgn * s * 0.5, -s * 1.62, s * 0.17, s * 0.72, tw), with: .color(pink))
        }
        g.fill(ellipsePath(0, 0, s * 1.2, s * 1.1), with: .color(fur))
        g.fill(ellipsePath(0, s * 0.28, s * 0.13, s * 0.09), with: .color(pink))
        for sgn in [-1.0, 1.0] {   // 수염
            for a in [-0.18, 0.12] {
                var w = Path(); w.move(to: CGPoint(x: sgn * s * 0.42, y: s * (0.36 + a * 0.4))); w.addLine(to: CGPoint(x: sgn * s * 0.95, y: s * (0.36 + a)))
                g.stroke(w, with: .color(Color(hex: 0xb8ab98)), style: StrokeStyle(lineWidth: s * 0.025, lineCap: .round))
            }
        }
        face(g, s, eyeX: 0.45, eyeY: -0.12, mouthY: 0.55, mouthW: 0.2)
    }

    private func goat(_ g: GraphicsContext, _ s: Double) {
        let fur = Color(hex: 0xf3ede2), horn = Color(hex: 0xb99a72)
        for sgn in [-1.0, 1.0] { g.fill(Path(roundedRect: CGRect(x: sgn * s * 0.7 - s * 0.2, y: s * 2.7, width: s * 0.4, height: s * 1.0), cornerRadius: s * 0.15), with: .color(Color(hex: 0xd9cfbd))) }
        g.fill(ellipsePath(0, s * 2.1, s * 1.4, s * 1.4), with: .color(fur))
        for sgn in [-1.0, 1.0] {
            var h = Path()
            h.move(to: CGPoint(x: sgn * s * 0.4, y: -s * 0.85))
            h.addQuadCurve(to: CGPoint(x: sgn * s * 0.95, y: -s * 1.75), control: CGPoint(x: sgn * s * 0.35, y: -s * 1.6))
            g.stroke(h, with: .color(horn), style: StrokeStyle(lineWidth: s * 0.26, lineCap: .round))
            g.fill(ellipsePath(sgn * s * 1.2, -s * 0.3, s * 0.55, s * 0.22, sgn * (0.35 - perk * 2.5)), with: .color(fur))
        }
        var beard = Path()
        let wag = sin(chew / 0.34 * .pi) * (eating != nil ? s * 0.08 : 0)
        beard.move(to: CGPoint(x: -s * 0.2, y: s * 1.05)); beard.addLine(to: CGPoint(x: s * 0.2, y: s * 1.05)); beard.addLine(to: CGPoint(x: wag, y: s * 1.65)); beard.closeSubpath()
        g.fill(beard, with: .color(Color(hex: 0xd9cfbd)))
        g.fill(ellipsePath(0, 0, s * 0.98, s * 1.08), with: .color(fur))
        g.fill(ellipsePath(0, s * 0.6, s * 0.66, s * 0.52), with: .color(Color(hex: 0xfdfaf3)))
        for sgn in [-1.0, 1.0] { g.fill(ellipsePath(sgn * s * 0.16, s * 0.42, s * 0.05, s * 0.035), with: .color(Color(hex: 0xb99a72))) }
        face(g, s, eyeX: 0.48, eyeY: -0.2, mouthY: 0.78, mouthW: 0.2)
    }

    private func horse(_ g: GraphicsContext, _ s: Double) {
        let coat = Color(hex: 0xb07a4a), mane = Color.walnut
        for sgn in [-1.0, 1.0] { g.fill(Path(roundedRect: CGRect(x: sgn * s * 0.8 - s * 0.24, y: s * 3.2, width: s * 0.48, height: s * 1.2), cornerRadius: s * 0.16), with: .color(Color(hex: 0x8a5c36))) }
        g.fill(ellipsePath(0, s * 2.7, s * 1.5, s * 1.6), with: .color(coat))
        g.fill(ellipsePath(-s * 0.95, s * 0.4, s * 0.4, s * 1.5, 0.12 + sin(T * 1.4) * 0.03), with: .color(mane))
        for sgn in [-1.0, 1.0] {
            var ear = Path()
            ear.move(to: CGPoint(x: sgn * s * 0.3, y: -s * 1.3)); ear.addLine(to: CGPoint(x: sgn * s * (0.62 + perk), y: -s * (2.15 + perk * 0.6))); ear.addLine(to: CGPoint(x: sgn * s * 0.85, y: -s * 1.15)); ear.closeSubpath()
            g.fill(ear, with: .color(coat))
        }
        g.fill(ellipsePath(0, 0, s * 0.98, s * 1.55), with: .color(coat))
        g.fill(ellipsePath(0, -s * 1.45, s * 0.42, s * 0.36), with: .color(mane))
        g.fill(ellipsePath(0, -s * 0.25, s * 0.26, s * 0.95), with: .color(.cream))
        g.fill(ellipsePath(0, s * 1.05, s * 0.82, s * 0.62), with: .color(Color(hex: 0xcd9c70)))
        for sgn in [-1.0, 1.0] { g.fill(ellipsePath(sgn * s * 0.32, s * 0.9, s * 0.09, s * 0.06), with: .color(Color(hex: 0x6e4a2e))) }
        face(g, s, eyeX: 0.6, eyeY: -0.4, mouthY: 1.25, mouthW: 0.24)
    }

    private func pig(_ g: GraphicsContext, _ s: Double) {
        let skin = Color(hex: 0xf2bcb0), deep = Color(hex: 0xe59a8c)
        // 돌돌 말린 꼬리
        var tail = Path()
        tail.move(to: CGPoint(x: s * 1.35, y: s * 1.9))
        tail.addCurve(to: CGPoint(x: s * 1.85, y: s * 1.5), control1: CGPoint(x: s * 1.9, y: s * 2.1), control2: CGPoint(x: s * 2.1, y: s * 1.6))
        tail.addCurve(to: CGPoint(x: s * 1.7, y: s * 1.85), control1: CGPoint(x: s * 1.55, y: s * 1.4), control2: CGPoint(x: s * 1.5, y: s * 1.8))
        g.stroke(tail, with: .color(deep), style: StrokeStyle(lineWidth: s * 0.14, lineCap: .round))
        for sgn in [-1.0, 1.0] { g.fill(Path(roundedRect: CGRect(x: sgn * s * 0.75 - s * 0.26, y: s * 2.6, width: s * 0.52, height: s * 0.7), cornerRadius: s * 0.18), with: .color(deep)) }
        g.fill(ellipsePath(0, s * 1.95, s * 1.5, s * 1.3), with: .color(skin))
        for sgn in [-1.0, 1.0] {   // 접힌 귀
            var ear = Path()
            ear.move(to: CGPoint(x: sgn * s * 0.45, y: -s * 0.85))
            ear.addQuadCurve(to: CGPoint(x: sgn * s * (1.18 + perk), y: -s * (1.3 + perk)), control: CGPoint(x: sgn * s * 0.6, y: -s * 1.45))
            ear.addQuadCurve(to: CGPoint(x: sgn * s * 1.05, y: -s * 0.4), control: CGPoint(x: sgn * s * 1.35, y: -s * 0.7))
            ear.closeSubpath()
            g.fill(ear, with: .color(deep))
        }
        g.fill(ellipsePath(0, 0, s * 1.28, s * 1.1), with: .color(skin))
        let wig = sin(T * 6) * (open > 0.2 ? s * 0.03 : 0)   // 먹이 냄새에 코가 벌름
        g.fill(ellipsePath(0, s * 0.4 + wig, s * 0.5, s * 0.36), with: .color(deep))
        for sgn in [-1.0, 1.0] { g.fill(ellipsePath(sgn * s * 0.18, s * 0.4 + wig, s * 0.075, s * 0.11), with: .color(Color(hex: 0xb86a5e))) }
        face(g, s, eyeX: 0.55, eyeY: -0.22, mouthY: 0.95, mouthW: 0.17)
    }

    private func cow(_ g: GraphicsContext, _ s: Double) {
        let white = Color(hex: 0xf7f2e8), spot = Color(hex: 0x4a3b30), pink = Color(hex: 0xf0b9ad)
        for sgn in [-1.0, 1.0] { g.fill(Path(roundedRect: CGRect(x: sgn * s * 0.8 - s * 0.26, y: s * 3.0, width: s * 0.52, height: s * 1.1), cornerRadius: s * 0.16), with: .color(Color(hex: 0xddd4c4))) }
        let body = ellipsePath(0, s * 2.5, s * 1.5, s * 1.55)
        g.fill(body, with: .color(white))
        var b = g
        b.clip(to: body)
        b.fill(ellipsePath(-s * 1.1, s * 2.2, s * 0.7, s * 0.55, 0.4), with: .color(spot))
        b.fill(ellipsePath(s * 1.0, s * 3.2, s * 0.65, s * 0.5, -0.3), with: .color(spot))
        for sgn in [-1.0, 1.0] {
            var h = Path()
            h.move(to: CGPoint(x: sgn * s * 0.55, y: -s * 0.95)); h.addQuadCurve(to: CGPoint(x: sgn * s * 0.95, y: -s * 1.6), control: CGPoint(x: sgn * s * 1.0, y: -s * 1.05))
            g.stroke(h, with: .color(Color(hex: 0xe6d9ac)), style: StrokeStyle(lineWidth: s * 0.22, lineCap: .round))
            g.fill(ellipsePath(sgn * s * 1.28, -s * 0.45, s * 0.5, s * 0.25, sgn * (0.3 - perk * 2.5)), with: .color(sgn < 0 ? spot : white))
            g.fill(ellipsePath(sgn * s * 1.28, -s * 0.45, s * 0.3, s * 0.13, sgn * (0.3 - perk * 2.5)), with: .color(pink))
        }
        let head = ellipsePath(0, 0, s * 1.08, s * 1.22)
        g.fill(head, with: .color(white))
        var hd = g
        hd.clip(to: head)
        hd.fill(ellipsePath(-s * 0.62, -s * 0.45, s * 0.55, s * 0.62, 0.3), with: .color(spot))
        g.fill(ellipsePath(0, s * 0.78, s * 0.86, s * 0.54), with: .color(pink))
        for sgn in [-1.0, 1.0] { g.fill(ellipsePath(sgn * s * 0.34, s * 0.62, s * 0.09, s * 0.07), with: .color(Color(hex: 0xc9867a))) }
        // 목에 건 방울
        let ring = sin(T * 9) * (joy < 0.8 ? 0.25 : 0.03)
        var bell = g
        bell.translateBy(x: 0, y: s * 1.42); bell.rotate(by: .radians(ring))
        bell.fill(Path(roundedRect: CGRect(x: -s * 0.2, y: 0, width: s * 0.4, height: s * 0.36), cornerRadius: s * 0.1), with: .color(.mustard))
        bell.fill(ellipsePath(0, s * 0.38, s * 0.07, s * 0.07), with: .color(Color(hex: 0xa87a22)))
        face(g, s, eyeX: 0.52, eyeY: -0.28, mouthY: 1.02, mouthW: 0.2)
    }

    /// 0 당근, 1 치커리, 2 사과, 3 건초, 4 옥수수, 5 딸기, 6 각설탕, 7 호박, 8 토끼풀
    /// 먹이마다 가로 반폭(k의 배수): 베어 문 자리를 폭에 맞춰 나눈다
    private let foodHalf = [0.4, 0.85, 0.75, 0.85, 0.42, 0.72, 0.75, 0.92, 0.68]

    /// bitten: 베어 문 횟수(0…3). 왼쪽(입 쪽)부터 이빨 자국 모양으로 사라진다.
    private func drawFood(_ ctx: GraphicsContext, _ kind: Int, x: Double, y: Double, size k: Double, bitten: Int = 0, held: Bool = false) {
        var c = ctx
        c.translateBy(x: x, y: y)
        c.volume(CGRect(x: -k, y: -k, width: k * 2, height: k * 2)) { l in
            // 길쭉한 당근·옥수수는 입에 물릴 때 끝이 입을 향하게 눕힌다
            let lying = held && (kind == 0 || kind == 4)
            var f = l
            if lying { f.rotate(by: .radians(.pi / 2)) }
            drawFoodFlat(f, kind, k)
            guard bitten > 0 else { return }
            let hw = (lying ? 0.92 : foodHalf[kind]) * k, edge = -hw + 2 * hw * Double(min(bitten, 3)) / 4, r = hw * 0.34
            l.blendMode = .destinationOut
            l.fill(Path(CGRect(x: -k * 3, y: -k * 3, width: k * 3 + edge - r * 0.5, height: k * 6)), with: .color(.black))
            for i in -3...3 { l.fill(ellipsePath(edge - r * 0.5, Double(i) * r * 1.5 + r * 0.3, r, r * 0.86), with: .color(.black)) }
            l.blendMode = .normal
        }
    }

    private func drawFoodFlat(_ ctx: GraphicsContext, _ kind: Int, _ k: Double) {
        let g = ctx
        let green = Color(hex: 0x5fbf7a)
        switch kind {
        case 0:
            for a in [-0.5, 0.0, 0.5] { g.fill(ellipsePath(sin(a) * k * 0.35, -k * 0.75 - cos(a) * k * 0.1, k * 0.13, k * 0.4, a), with: .color(green)) }
            var c = Path()
            c.move(to: CGPoint(x: -k * 0.36, y: -k * 0.5))
            c.addQuadCurve(to: CGPoint(x: k * 0.36, y: -k * 0.5), control: CGPoint(x: 0, y: -k * 0.8))
            c.addQuadCurve(to: CGPoint(x: 0, y: k * 0.95), control: CGPoint(x: k * 0.3, y: k * 0.4))
            c.addQuadCurve(to: CGPoint(x: -k * 0.36, y: -k * 0.5), control: CGPoint(x: -k * 0.3, y: k * 0.4))
            g.fill(c, with: .color(Color(hex: 0xf28a3a)))
            for yy in [-0.2, 0.2] { var l = Path(); l.move(to: CGPoint(x: -k * 0.18, y: k * yy)); l.addLine(to: CGPoint(x: k * 0.08, y: k * yy)); g.stroke(l, with: .color(Color(hex: 0xb8642a)), style: StrokeStyle(lineWidth: 2, lineCap: .round)) }
        case 1:
            for (i, a) in [-0.55, -0.2, 0.2, 0.55].enumerated() {
                g.fill(ellipsePath(sin(a) * k * 0.55, -cos(a) * k * 0.25, k * 0.26, k * 0.85, a), with: .color(i % 2 == 0 ? green : Color(hex: 0x8fd39a)))
                var rib = Path(); rib.move(to: CGPoint(x: 0, y: k * 0.7)); rib.addLine(to: CGPoint(x: sin(a) * k * 1.1, y: -cos(a) * k * 0.85))
                g.stroke(rib, with: .color(Color(hex: 0xe6f0d8)), style: StrokeStyle(lineWidth: 2, lineCap: .round))
            }
            g.fill(ellipsePath(0, k * 0.75, k * 0.22, k * 0.16), with: .color(Color(hex: 0xe6f0d8)))
        case 2:
            g.fill(ellipsePath(-k * 0.2, 0, k * 0.55, k * 0.66), with: .color(.coral)); g.fill(ellipsePath(k * 0.2, 0, k * 0.55, k * 0.66), with: .color(.coral))
            g.fill(ellipsePath(-k * 0.32, -k * 0.2, k * 0.14, k * 0.24, 0.4), with: .color(.white.opacity(0.4)))
            var st = Path(); st.move(to: CGPoint(x: 0, y: -k * 0.5)); st.addLine(to: CGPoint(x: k * 0.06, y: -k * 0.9))
            g.stroke(st, with: .color(.walnut), style: StrokeStyle(lineWidth: 3, lineCap: .round))
            g.fill(ellipsePath(k * 0.3, -k * 0.82, k * 0.26, k * 0.12, -0.5), with: .color(green))
        case 4:
            for sgn in [-1.0, 1.0] { g.fill(ellipsePath(sgn * k * 0.3, k * 0.45, k * 0.2, k * 0.6, sgn * -0.35), with: .color(green)) }
            let cob = ellipsePath(0, -k * 0.1, k * 0.36, k * 0.85)
            g.fill(cob, with: .color(Color(hex: 0xf2c94c)))
            var c = g
            c.clip(to: cob)
            for i in 0..<7 { var l = Path(); let yy = -k * 0.9 + Double(i) * k * 0.26; l.move(to: CGPoint(x: -k * 0.4, y: yy)); l.addLine(to: CGPoint(x: k * 0.4, y: yy)); c.stroke(l, with: .color(Color(hex: 0xd9a92e)), lineWidth: 1.5) }
            for xx in [-0.13, 0.13] { var l = Path(); l.move(to: CGPoint(x: k * xx, y: -k)); l.addLine(to: CGPoint(x: k * xx, y: k)); c.stroke(l, with: .color(Color(hex: 0xd9a92e)), lineWidth: 1.5) }
        case 5:
            var b = Path()
            b.move(to: CGPoint(x: 0, y: k * 0.9))
            b.addCurve(to: CGPoint(x: 0, y: -k * 0.5), control1: CGPoint(x: -k * 1.1, y: k * 0.1), control2: CGPoint(x: -k * 0.7, y: -k * 0.8))
            b.addCurve(to: CGPoint(x: 0, y: k * 0.9), control1: CGPoint(x: k * 0.7, y: -k * 0.8), control2: CGPoint(x: k * 1.1, y: k * 0.1))
            g.fill(b, with: .color(Color(hex: 0xd0494f)))
            for (sx, sy) in [(-0.3, -0.1), (0.25, -0.15), (0.0, 0.2), (-0.2, 0.42), (0.28, 0.35)] { g.fill(ellipsePath(k * sx, k * sy, k * 0.045, k * 0.065), with: .color(Color(hex: 0xfbe9b8))) }
            for a in [-0.9, -0.3, 0.3, 0.9] { g.fill(ellipsePath(sin(a) * k * 0.3, -k * 0.55 - cos(a) * k * 0.08, k * 0.1, k * 0.26, a), with: .color(green)) }
        case 6:
            for (dx, dy, c) in [(-0.3, 0.15, 0xf1eadd), (0.28, -0.12, 0xfbf6ea)] {
                g.fill(Path(roundedRect: CGRect(x: k * (dx - 0.42), y: k * (dy - 0.38), width: k * 0.84, height: k * 0.84), cornerRadius: k * 0.14), with: .color(Color(hex: 0xd9cfbd)))
                g.fill(Path(roundedRect: CGRect(x: k * (dx - 0.42), y: k * (dy - 0.44), width: k * 0.84, height: k * 0.78), cornerRadius: k * 0.14), with: .color(Color(hex: UInt32(c))))
            }
            g.fill(ellipsePath(k * 0.5, -k * 0.55, k * 0.08, k * 0.08), with: .color(.white))
        case 7:
            g.fill(Path(roundedRect: CGRect(x: -k * 0.09, y: -k * 0.82, width: k * 0.18, height: k * 0.34), cornerRadius: k * 0.06), with: .color(Color(hex: 0x4fa873)))
            for (dx, w, c) in [(-0.5, 0.42, 0xe87a2a), (0.5, 0.42, 0xe87a2a), (0.0, 0.5, 0xe89040)] {
                g.fill(ellipsePath(k * dx, k * 0.1, k * w, k * 0.66), with: .color(Color(hex: UInt32(c))))
            }
            g.fill(ellipsePath(-k * 0.18, -k * 0.18, k * 0.08, k * 0.2, 0.2), with: .color(.white.opacity(0.3)))
        case 8:
            for (dx, a) in [(-0.45, -0.35), (0.0, 0.0), (0.45, 0.35)] {
                var st = Path(); st.move(to: CGPoint(x: 0, y: k * 0.9)); st.addQuadCurve(to: CGPoint(x: k * dx, y: -k * 0.2), control: CGPoint(x: k * dx * 0.3, y: k * 0.3))
                g.stroke(st, with: .color(Color(hex: 0x4fa873)), style: StrokeStyle(lineWidth: k * 0.08, lineCap: .round))
                for i in 0..<3 {
                    let b = a + Double(i) * TAU / 3 - .pi / 2
                    g.fill(ellipsePath(k * dx + cos(b) * k * 0.2, -k * 0.3 + sin(b) * k * 0.2, k * 0.2, k * 0.2), with: .color(i == 0 ? Color(hex: 0x8fd39a) : green))
                }
            }
        default:
            g.fill(Path(roundedRect: CGRect(x: -k * 0.85, y: -k * 0.55, width: k * 1.7, height: k * 1.15), cornerRadius: k * 0.2), with: .color(Color(hex: 0xe2c06a)))
            for i in 0..<6 { var l = Path(); let lx = -k * 0.7 + Double(i) * k * 0.28; l.move(to: CGPoint(x: lx, y: -k * 0.45)); l.addLine(to: CGPoint(x: lx + k * 0.06, y: k * 0.5)); g.stroke(l, with: .color(Color(hex: 0xc09a3c)), lineWidth: 1.5) }
            g.fill(Path(CGRect(x: -k * 0.12, y: -k * 0.6, width: k * 0.24, height: k * 1.25)), with: .color(.coral))
        }
    }

    // MARK: 손가락

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        let now = CACurrentMediaTime()
        switch phase {
        case .began:
            if let g = gift, g.stage == 0, hypot(Double(p.x) - giftX(g), Double(p.y) - g.y) < fs * 1.1 {
                openGift()
            } else if let i = (0..<4).first(where: { hypot(p.x - foodHome($0).x, p.y - foodHome($0).y) < fs * 1.3 }) {
                carry[id] = (menus[shown][i], i, p); S.tick(i); Haptic.buzz(4)
            } else if unlocked > 1, let d = [-1.0, 1.0].first(where: { hypot(p.x - arrow($0).x, p.y - arrow($0).y) < arrowR + 16 }) {
                go(d)
            } else if slide >= 1, onAnimal(p) {
                pets[id] = Pet(p: p, at: now)
                sqv += 1.0; Haptic.buzz(4)
            } else {
                swipes[id] = p
            }
        case .moved:
            if let c = carry[id] { carry[id] = (c.food, c.slot, p); return }
            if var pet = pets[id] {
                // 쓰다듬기: 손이 지나간 만큼 기분이 좋아지고, 하트가 손끝에서 피어난다
                let d = Double(hypot(p.x - pet.p.x, p.y - pet.p.y))
                pet.p = p; pet.moved += d; pet.acc += d
                love = min(1, love + d / 700)
                if pet.acc > 150 {
                    pet.acc = 0
                    hearts.append(Heart(x: Double(p.x), y: Double(p.y) - 24, drift: Double.random(in: -1...1)))
                    S.glass(PENTA[Int.random(in: 3...6)] * 2, 0.16); Haptic.buzz(4)
                }
                pets[id] = pet
                return
            }
            if let s0 = swipes[id], abs(p.x - s0.x) > 70, abs(p.x - s0.x) > abs(p.y - s0.y) * 1.5 {
                swipes[id] = nil
                go(p.x < s0.x ? 1 : -1)
            }
        case .ended:
            if let c = carry.removeValue(forKey: id) {
                flying.append(Flying(food: c.food, slot: c.slot, x: Double(c.p.x), y: Double(c.p.y) - fs * 0.5))
                return
            }
            if let pet = pets.removeValue(forKey: id), pet.moved < 14, now - pet.at < 0.35, eating == nil {
                joy = 0; sqv += 2.2; S.animal(cur); Haptic.buzz(6)   // 톡 치면 대답한다
            }
            swipes[id] = nil
        }
    }
}

struct FarmToy: View {
    let model: FarmModel
    var body: some View {
        ToyCanvas(model: model)
            .background(LinearGradient(colors: [Color(hex: 0xcde2df), .linen], startPoint: .top, endPoint: .center))
            .accessibilityElement()
            .accessibilityLabel("냠냠 목장. 동물을 쓰다듬고 먹이를 주세요. 옆으로 쓸면 다른 동물이 나와요.")
    }
}
