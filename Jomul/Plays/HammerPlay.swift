import SwiftUI

/// 망치 통통 — 말뚝 다섯이 솟은 나무 받침. 말뚝을 누르면 망치가 내려쳐 한 칸씩 들어가고(세 번이면 납작),
/// 그 바람에 옆 말뚝이 살짝 솟는다. 말뚝마다, 깊이마다 소리 높이가 다르다.
/// 다 들어가면 받침이 빙글 뒤집혀 말뚝이 다시 솟아 있다.
final class HammerPlay: ToyModel {
    private var clock = Clock(), sparks = Sparks()
    private var W = 0.0, H = 0.0
    private var u: Double { min(W, H) }
    private var lv = [3.0, 3, 3, 3, 3], sh = [3.0, 3, 3, 3, 3]     // 솟은 높이(0 납작 … 3 다 솟음): 목표와 지금 보이는 값
    private var kick = [9.0, 9, 9, 9, 9]
    private var colors: [Color] = [.coral, .mustard, .sage, .sky, .plum]
    private var hit = CGPoint.zero, swing = 9.0, bump = 9.0, doneT = -1.0, turn = 1.0

    private var cx: Double { W / 2 }
    private var cy: Double { H * (W > H ? 0.58 : 0.56) }
    private var bw: Double { min(W * 0.9, u * 1.6) }
    private var sp: Double { bw * 0.84 / 5 }
    private var ph: Double { min(H * 0.2, u * 0.3) }
    private var pt: Double { u * 0.09 }
    private var sideH: Double { ph + pt / 2 + 8 }
    private func px(_ i: Int) -> Double { cx + (Double(i) - 2) * sp }
    private func topY(_ i: Int) -> Double { cy - pt / 2 - ph * sh[i] / 3 }
    private var flipA: Double {
        guard doneT > 1.5 else { return 0 }
        let e = clamp((doneT - 1.5) / 0.9, 0, 1)
        return (e * e * (3 - 2 * e)) * .pi * turn
    }

    func tick(_ date: Date, _ size: CGSize) {
        let fresh = W == 0
        W = size.width; H = size.height
        let dt = clock.step(date); sparks.tick(dt)
        if fresh { colors.shuffle(); hit = CGPoint(x: cx, y: cy - pt / 2 - ph) }
        swing += dt; bump += dt
        for i in 0..<5 { sh[i] += (lv[i] - sh[i]) * min(1, dt * 22); kick[i] += dt }
        if doneT >= 0 {
            doneT += dt
            if doneT > 2.5 {                                             // 뒤집힌 받침: 아래로 나와 있던 말뚝이 이제 위로 솟아 있다
                doneT = -1; turn = -turn; colors.reverse()
                lv = [3, 3, 3, 3, 3]; sh = lv; hit = CGPoint(x: cx, y: cy - pt / 2 - ph)
                S.knock(.wood, 0.8); Haptic.buzz(8)
            }
        }
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        Backdrops.room(ctx, W, H, wall: 0xe9f0f5, floor: 0xe3caa0, floorY: clamp((cy + sideH * 0.45) / H, 0.3, 0.95))
        Backdrops.shadow(ctx, cx, cy + sideH + 2, bw * 0.56)
        var g = ctx
        let dy = bump < 0.2 ? sin(bump / 0.2 * .pi) * 5 : 0
        g.translateBy(x: cx, y: cy + dy); g.rotate(by: .radians(flipA)); g.translateBy(x: -cx, y: -cy)
        let pw = sp * 0.62
        // 말뚝: 판을 꿰뚫고 있어서, 위로 들어간 만큼 아래로 나온다
        for i in 0..<5 {
            let pop = kick[i] < 0.3 ? sin(kick[i] / 0.3 * .pi) * ph * 0.08 : 0
            let y = topY(i) - pop, x = px(i)
            let r = CGRect(x: x - pw / 2, y: y, width: pw, height: ph + pt)
            g.volume(r) { l in
                l.fill(Path(roundedRect: r, cornerRadius: pw * 0.3), with: .color(colors[i]))
                l.fill(Path(roundedRect: CGRect(x: x - pw / 2, y: y, width: pw, height: pw * 0.3), cornerRadius: pw * 0.15), with: .color(.white.opacity(0.28)))
            }
            let d = g.pen(x, y + pw * 0.62, k: pw)
            d.eyes(0, 0, 0.22, 0.085)
            if kick[i] < 0.3 || swing < 0.25 && abs(hit.x - x) < 1 { d.e(0, 0.24, 0.08, 0.1, .ink) } else { d.smile(0, 0.2, 0.12) }
        }
        // 받침: 가운데 판과 양옆 다리(위아래가 같은 모양이라 뒤집어도 선다)
        let frame = CGRect(x: cx - bw / 2, y: cy - sideH, width: bw, height: sideH * 2)
        g.volume(frame) { l in
            l.fill(Path(roundedRect: CGRect(x: cx - bw / 2, y: cy - pt / 2, width: bw, height: pt), cornerRadius: pt * 0.25), with: .color(.maple))
            l.fill(Path(roundedRect: CGRect(x: cx - bw / 2 + 6, y: cy + pt * 0.2, width: bw - 12, height: pt * 0.16), cornerRadius: 3), with: .color(Color(hex: 0xb58a58, opacity: 0.35)))
            for s in [-1.0, 1.0] {
                let sw = bw * 0.06
                l.fill(Path(roundedRect: CGRect(x: cx + s * (bw / 2 - sw / 2) - sw / 2, y: cy - sideH, width: sw, height: sideH * 2), cornerRadius: sw * 0.4), with: .color(.beech))
            }
        }
        // 망치: 맞힌 자리 위에서 내려쳤다가 다시 들린다
        let L = u * 0.24, hh = L * 0.45, hw = L * 0.62
        let strike = swing < 0.07 ? swing / 0.07 : max(0, 1 - (swing - 0.07) / 0.3)
        let theta = 0.45 * (1 - strike) + (swing > 0.5 ? sin(clock.T * 2.2) * 0.04 : 0)
        var m = ctx
        m.translateBy(x: hit.x, y: hit.y); m.scaleBy(x: hit.x > W * 0.6 ? -1 : 1, y: 1)
        m.translateBy(x: L, y: L * 0.25); m.rotate(by: .radians(theta))
        m.volume(CGRect(x: -L - hw / 2, y: -L * 0.25 - hh, width: L + hw, height: hh + L * 0.3)) { l in
            var handle = Path()
            handle.move(to: CGPoint(x: -L, y: -L * 0.25 - hh / 2)); handle.addLine(to: CGPoint(x: 0, y: 0))
            l.stroke(handle, with: .color(.beech), style: StrokeStyle(lineWidth: max(9, L * 0.11), lineCap: .round))
            l.fill(Path(roundedRect: CGRect(x: -L - hw / 2, y: -L * 0.25 - hh, width: hw, height: hh), cornerRadius: hh * 0.28), with: .color(.coral))
            l.fill(Path(roundedRect: CGRect(x: -L - hw / 2, y: -L * 0.25 - hh, width: hw * 0.2, height: hh), cornerRadius: hh * 0.1), with: .color(.cream.opacity(0.7)))
            l.fill(Path(roundedRect: CGRect(x: -L + hw * 0.3, y: -L * 0.25 - hh, width: hw * 0.2, height: hh), cornerRadius: hh * 0.1), with: .color(.cream.opacity(0.7)))
        }
        sparks.draw(ctx)
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        guard phase == .began else { return }
        swing = 0
        var peg = -1
        if doneT < 0, abs(p.y - cy) < sideH + 30 { for i in 0..<5 where abs(p.x - px(i)) <= sp / 2 { peg = i } }
        guard peg >= 0 else {                                            // 말뚝이 아닌 곳: 망치가 그 자리를 통 친다
            hit = CGPoint(x: p.x, y: max(p.y, H * 0.1 + u * 0.2))
            S.thock(); Haptic.buzz(4); sparks.add(0, hit.x, hit.y, vy: -150, life: 0.6, c: colors.randomElement()!)
            if abs(p.x - cx) < bw / 2, abs(p.y - cy) < sideH { bump = 0 }
            return
        }
        hit = CGPoint(x: px(peg), y: cy - pt / 2 - ph * max(0, lv[peg] - 1) / 3)
        bump = 0
        guard lv[peg] > 0 else { S.thock(); Haptic.buzz(4); return }
        lv[peg] = max(0, lv[peg] - 1)
        let step = clamp(Int(3 - lv[peg]), 0, 3)
        S.wood(PENTA[peg + step] * 0.75, 0.9); S.knock(.cork, 0.6); Haptic.buzz(lv[peg] == 0 ? 10 : 7)
        sparks.burst(hit.x, hit.y, n: 5, speed: 130, colors: [colors[peg], .cream])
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
    static let hammer = Play(id: "hammer", name: "망치 통통", hint: "말뚝을 톡톡 두드려요.", make: { HammerPlay() }) { g, t in
        let d = g.pen(50, 86, k: 20)
        let down = max(0, sin(t * 3)) * 0.5
        d.r(-1.4, -1.9, 0.5, 1.3, 0.14, .sky); d.r(-0.25, -1.9 + down, 0.5, 1.3, 0.14, .mustard); d.r(0.9, -1.5, 0.5, 0.9, 0.14, .sage)
        d.r(-1.9, -0.9, 3.8, 0.5, 0.14, .maple); d.r(-1.9, -1.2, 0.3, 1.2, 0.1, .beech); d.r(1.6, -1.2, 0.3, 1.2, 0.1, .beech)
        let m = d.turned(1.6, -2.6 + down, 0.25 - down * 0.5)
        m.l([(0, 0), (-1.5, -0.3)], .beech, 0.16); m.r(-1.95, -0.85, 0.75, 0.6, 0.15, .coral)
    }
}
