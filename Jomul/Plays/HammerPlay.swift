import SwiftUI

/// 망치 통통 — 말뚝 다섯이 솟은 나무 받침. 말뚝을 누르면 망치가 내려쳐 한 칸씩 들어가고(세 번이면 납작),
/// 그 바람에 옆 말뚝이 살짝 솟는다. 말뚝마다, 깊이마다 소리 높이가 다르다.
/// 다 들어가면 받침이 빙글 뒤집혀 말뚝이 다시 솟아 있다. 받침과 망치는 책상 널 위에 놓인다.
final class HammerPlay: ToyModel {
    private var clock = Clock(), sparks = Sparks()
    private var rolls = Rolls()   // 화면이 돌면 받침과 망치가 굴러서 제자리를 찾는다
    private var W = 0.0, H = 0.0
    private var pad: Bool { Qa.pad(W, H) }
    private var u: Double { pad ? 470 : min(W, H) }
    private var lv = [3.0, 3, 3, 3, 3], sh = [3.0, 3, 3, 3, 3]     // 솟은 높이(0 납작 … 3 다 솟음): 목표와 지금 보이는 값
    private var kick = [9.0, 9, 9, 9, 9], struck = [9.0, 9, 9, 9, 9]
    private var colors: [QaPaint] = QaPaint.five
    private var hit = CGPoint.zero, swing = 9.0, bump = 9.0, doneT = -1.0, turn = 1.0
    private var mx = 0.0, my = 0.0, mth = -0.28, mside = 1.0       // 망치: 머리가 닿는 자리, 든 각도, 손잡이가 뻗는 쪽
    private var gaze: CGPoint?, gazeT = 9.0

    private var wide: Bool { W > H * 1.15 }
    private var cx: Double { pad ? W / 2 : wide ? W * 0.44 : W / 2 }
    private var tableY: Double { H * (pad ? (W > H ? 0.6 : 0.66) : wide ? 0.64 : 0.64) }
    private var bw: Double { pad ? 540 : wide ? min(W * 0.66, u * 1.5) : W * 0.88 }
    private var sp: Double { bw * 0.82 / 5 }
    private var pw: Double { sp * 0.74 }
    private var ph: Double { min(pw * (pad || wide ? 1.9 : 2.5), H * 0.19) }
    private var pt: Double { min(40, u * 0.085) }
    private var sideH: Double { ph + pt / 2 + 6 }
    private var cy: Double { tableY + (pad ? 110 : H * (wide ? 0.26 : 0.1)) - sideH }
    private var L: Double { pad ? 150 : u * (wide ? 0.3 : 0.27) }
    private var rest: CGPoint {                                    // 쉴 때 망치 머리가 놓이는 자리(책상 위)
        if pad { return CGPoint(x: cx + bw / 2 + 200, y: cy + sideH + 40) }
        return wide ? CGPoint(x: W * 0.93, y: cy + sideH + H * 0.03) : CGPoint(x: W * 0.3, y: H * 0.93)
    }
    private func px(_ i: Int) -> Double { cx + (Double(i) - 2) * sp }
    private func topY(_ i: Int) -> Double { cy - pt / 2 - ph * sh[i] / 3 }
    private var flipA: Double {
        guard doneT > 1.5 else { return 0 }
        return Qa.back(clamp((doneT - 1.5) / 0.9, 0, 1)) * .pi * turn
    }

    func tick(_ date: Date, _ size: CGSize) {
        let fresh = W == 0, flip = !fresh && (W > H) != (size.width > size.height)
        W = size.width; H = size.height
        let dt = clock.step(date); sparks.tick(dt)
        if fresh {
            colors.shuffle(); mx = rest.x; my = rest.y
            if Qa.demo == 1 { lv = [3, 1, 0, 2, 3]; sh = lv; hit = CGPoint(x: px(3), y: cy - pt / 2 - ph * 2 / 3); swing = 0.2; struck[3] = 0.1 }     // (확인용) 두드리는 중
            if Qa.demo >= 2 { lv = [0, 0, 0, 0, 0]; sh = lv; doneT = 0; swing = 0.3; hit = CGPoint(x: px(4), y: cy - pt / 2); Cheer.win(&sparks, cx, cy - sideH) }
        }
        swing += dt; bump += dt; gazeT += dt
        for i in 0..<5 { sh[i] += (lv[i] - sh[i]) * min(1, dt * 22); kick[i] += dt; struck[i] += dt }
        // 망치: 두드릴 땐 그 자리로 휙, 한동안 안 쓰면 책상에 내려놓는다
        let active = swing < 1.7 && doneT < 0.6
        let to = active ? hit : rest, k = min(1, dt * (active ? 34 : 7))
        mx += (to.x - mx) * k; my += (to.y - my) * k
        if active { mside = hit.x + L * 1.1 > W - 8 ? -1 : 1 } else { mside = pad || wide ? -1 : 1 }
        let strike = swing < 0.07 ? swing / 0.07 : 0
        let raised = swing < 0.07 ? 0.5 * (1 - strike) : 0.5 * Qa.back(clamp((swing - 0.07) / 0.32, 0, 1))
        let goal = active ? raised : -0.27
        mth = active ? goal : mth + (goal - mth) * min(1, dt * 8)
        if flip, !active { mx = rest.x; my = rest.y }                    // 화면이 돌면 쉬던 망치는 새 자리로 바로 옮기고 구르기만 보인다
        rolls.track(size, dt, [CGPoint(x: cx, y: cy), CGPoint(x: mx, y: my)], r: bw / 2)
        if doneT >= 0 {
            doneT += dt
            if Qa.demo == 2 { doneT = min(doneT, 1.3) } else if Qa.demo == 3 { doneT = min(doneT, 1.95) }
            if doneT > 2.5 {                                             // 뒤집힌 받침: 아래로 나와 있던 말뚝이 이제 위로 솟아 있다
                doneT = -1; turn = -turn; colors.reverse()
                lv = [3, 3, 3, 3, 3]; sh = lv; hit = CGPoint(x: cx, y: cy - pt / 2 - ph)
                for i in 0..<5 { kick[i] = -0.05 * Double(i) }
                S.knock(.wood, 0.8); Haptic.buzz(8); bump = 0
            }
        }
    }

    /// 나무 망치: 원점은 머리 아랫면(때리는 자리), 손잡이는 옆으로 뻗는다
    private func mallet(_ ctx: GraphicsContext) {
        let hd = L * 0.4, hl = L * 0.58
        var m = ctx
        m.translateBy(x: mx, y: my); m.scaleBy(x: mside, y: 1)
        m.rotate(by: .radians(max(0, -mth)))                              // 내려놓을 땐 머리를 축으로 손잡이 끝이 책상에 닿는다
        m.translateBy(x: L, y: -hl / 2); m.rotate(by: .radians(max(0, mth)))
        Qa.lifted(m, clamp((rest.y - my) / 200, 0, 1) * 0.7) { l in
            Qa.wood(l, Qa.rr(-L, -L * 0.065, L * 1.08, L * 0.13, L * 0.065), Qa.beech, seed: 4, grain: 0.7)
            Qa.solid(l, Qa.rr(L * 0.0, -L * 0.075, L * 0.1, L * 0.15, L * 0.06), .mustard)
            let head = Qa.rr(-L - hd / 2, -hl / 2, hd, hl, hd * 0.24)
            Qa.solid(l, head, .coral)
            for yy in [-hl / 2 + hl * 0.1, hl / 2 - hl * 0.24] { l.fill(Path(CGRect(x: -L - hd / 2, y: yy, width: hd, height: hl * 0.14)), with: .color(Color.cream.opacity(0.85))) }
            l.fill(Qa.rr(-L - hd * 0.36, -hl * 0.44, hd * 0.14, hl * 0.88, hd * 0.07), with: .color(.white.opacity(0.28)))
        }
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        let T = clock.T, ty = tableY
        Backdrops.plain(ctx, W, H, 0xdfe9ee, floor: 0xe2bd88, floorY: ty / H)
        // 받침
        let frameW = bw + 10
        let board = rolls.on(ctx, 0)
        Qa.contact(board, cx, cy + sideH + 3, frameW * 0.54, 0.24, flat: 0.06)
        var g = board
        let dy = Qa.jelly(bump, 0.35, 26) * 5
        g.translateBy(x: cx, y: cy + dy); g.rotate(by: .radians(flipA)); g.translateBy(x: -cx, y: -cy)
        let lift = doneT > 1.5 ? sin(clamp((doneT - 1.5) / 0.9, 0, 1) * .pi) * sideH * 0.5 : 0
        g.translateBy(x: 0, y: -lift)
        // 말뚝: 판을 꿰뚫고 있어서, 위로 들어간 만큼 아래로 나온다
        for i in 0..<5 {
            let pop = kick[i] >= 0 && kick[i] < 0.3 ? sin(kick[i] / 0.3 * .pi) * ph * 0.1 : 0
            let sq = Qa.jelly(struck[i], 0.3, 30) * 0.12
            let y = topY(i) - pop, x = px(i), c = colors[i]
            var q = g
            q.translateBy(x: x, y: cy); q.scaleBy(x: 1 + sq, y: 1); q.translateBy(x: -x, y: -cy)
            let r = Qa.rr(x - pw / 2, y, pw, ph + pt, pw * 0.3)
            Qa.solid(q, r, c)
            q.fill(Qa.rr(x - pw * 0.36, y + pw * 0.14, pw * 0.14, ph + pt - pw * 0.28, pw * 0.07), with: .color(.white.opacity(0.26)))
            q.fill(Qa.rr(x - pw / 2, y + ph + pt - pw * 0.5, pw, pw * 0.5, pw * 0.3), with: .color(c.lo.opacity(0.6)))
            let mood = doneT >= 0 ? 3 : struck[i] < 0.35 ? 1 : kick[i] >= 0 && kick[i] < 0.5 ? 2 : 0
            Qa.face(q, x, y + pw * 0.62 + sq * pw, k: pw * 0.52, t: T, seed: Double(i) * 2.1, look: gazeT < 2 ? Qa.look(x, y, gaze) : .zero, mood: mood)
        }
        // 받침: 가운데 판과 양옆 다리(위아래가 같은 모양이라 뒤집어도 선다)
        let sw = bw * 0.085
        for s in [-1.0, 1.0] {
            let lx = cx + s * (bw / 2 - sw * 0.2)
            Qa.wood(g, Qa.rr(lx - sw / 2, cy - sideH, sw, sideH * 2, sw * 0.42), Qa.beech, vertical: true, seed: s < 0 ? 3 : 8)
            for yy in [-pt * 0.0] { g.fill(ellipsePath(lx, cy + yy, sw * 0.16, sw * 0.16), with: .color(Qa.col(Qa.walnut, 0.75))) }
        }
        Qa.wood(g, Qa.rr(cx - bw / 2 + sw * 0.55, cy - pt / 2, bw - sw * 1.1, pt, pt * 0.3), Qa.maple, seed: 6)
        g.fill(Qa.rr(cx - bw / 2 + sw * 0.9, cy - pt * 0.36, bw - sw * 1.8, pt * 0.12, pt * 0.06), with: .color(.white.opacity(0.4)))
        mallet(rolls.on(ctx, 1))
        sparks.draw(ctx)
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        if phase != .ended { gaze = p; gazeT = 0 }
        guard phase == .began else { return }
        swing = 0
        var peg = -1
        if doneT < 0, abs(p.y - cy) < sideH + 34 { for i in 0..<5 where abs(p.x - px(i)) <= sp / 2 { peg = i } }
        guard peg >= 0 else {                                            // 말뚝이 아닌 곳: 망치가 그 자리를 통 친다
            hit = CGPoint(x: p.x, y: max(p.y, H * 0.1 + L * 0.7))
            S.thock(); Haptic.buzz(4); sparks.add(0, hit.x, hit.y, vy: -150, life: 0.6, c: colors.randomElement()!.c)
            sparks.add(6, hit.x - 12, hit.y, vx: -30, vy: -20, life: 0.5); sparks.add(6, hit.x + 12, hit.y, vx: 30, vy: -20, life: 0.5)
            if abs(p.x - cx) < bw / 2, abs(p.y - cy) < sideH { bump = 0 }
            return
        }
        hit = CGPoint(x: px(peg), y: cy - pt / 2 - ph * max(0, lv[peg] - 1) / 3)
        bump = 0; struck[peg] = 0
        guard lv[peg] > 0 else { S.thock(); Haptic.buzz(4); return }
        lv[peg] = max(0, lv[peg] - 1)
        let step = clamp(Int(3 - lv[peg]), 0, 3)
        S.wood(PENTA[peg + step] * 0.75, 0.9); S.knock(.cork, 0.6); Haptic.buzz(lv[peg] == 0 ? 10 : 7)
        sparks.burst(hit.x, hit.y, n: 5, speed: 130, colors: [colors[peg].c, .cream])
        World.shared.add(1)
        if lv[peg] > 0 {                                                 // 덜 들어갔을 때만 옆 말뚝이 반 칸 솟는다
            let ns = [peg - 1, peg + 1].filter { $0 >= 0 && $0 < 5 && lv[$0] < 3 }
            if let n = ns.randomElement() {
                lv[n] = min(3, lv[n] + 0.5); kick[n] = 0
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.06) { S.pop() }
            }
        }
        if !lv.contains(where: { $0 > 0 }) { doneT = 0; Cheer.win(&sparks, cx, cy - sideH) }
    }
}

extension Play {
    static let hammer = Play(id: "hammer", name: "망치 통통", hint: "말뚝을 톡톡 두드려요.", make: { Qa.toy(HammerPlay()) }) { g, t in
        // 받침과 말뚝 셋(가운데가 맞을 때마다 쑥 들어간다), 통통 내려치는 망치
        let beat = (t * 1.6).truncatingRemainder(dividingBy: 1), down = beat < 0.5 ? Qa.smooth(beat / 0.15) * 10 : 10 - Qa.smooth((beat - 0.5) / 0.4) * 10
        for (i, p) in [QaPaint.sky, .mustard, .sage].enumerated() {
            let x = 26.0 + Double(i) * 24, y = 44.0 + (i == 1 ? down : i == 2 ? 6 : 0)
            Qa.solid(g, Qa.rr(x - 8, y, 16, 34, 5), p)
            Qa.face(g, x, y + 9, k: 6.5, t: t, seed: Double(i), mood: i == 1 && beat < 0.3 ? 1 : 0, blush: false)
        }
        Qa.wood(g, Qa.rr(8, 54, 9, 32, 4), Qa.beech, grain: 0); Qa.wood(g, Qa.rr(83, 54, 9, 32, 4), Qa.beech, grain: 0)
        Qa.wood(g, Qa.rr(12, 64, 76, 11, 4), Qa.maple, grain: 0)
        var m = g
        m.translateBy(x: 86, y: 30 + down * 0.5); m.rotate(by: .radians(beat < 0.5 ? 0.05 : 0.5 * Qa.smooth((beat - 0.5) / 0.4)))
        Qa.wood(m, Qa.rr(-36, -3, 40, 6, 3), Qa.beech, grain: 0)
        Qa.solid(m, Qa.rr(-45, -12, 15, 24, 4), .coral)
        m.fill(Path(CGRect(x: -45, y: -8, width: 15, height: 3.5)), with: .color(.cream)); m.fill(Path(CGRect(x: -45, y: 5, width: 15, height: 3.5)), with: .color(.cream))
    }
}
