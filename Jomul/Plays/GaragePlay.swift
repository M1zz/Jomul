import SwiftUI

/// 주차 타워: 3층 주차장을 옆에서 본 그림. 자리에 선 차를 누르면 승강기로 온다. 꼭대기의 감개 손잡이를 손가락으로 빙빙 돌리면
/// 승강기가 따각따각 올라가고(거꾸로 돌리면 내려온다), 층에 맞추면 차단기를 톡 쳐서 올린다. 차를 밀면 층을 달려
/// 달팽이 비탈길을 달그락달그락 돌아 내려와, 세차 발을 지나고, 주유기 앞에 선다(주유기를 꾹 누르고 있으면 꿀럭꿀럭 찬다).
/// 다 차면 제 색깔 자리로 돌아가 선다. 차마다 엔진 소리와 빵빵 소리가 다르고, 운전하는 친구가 타고 있다.
final class GaragePlay: ToyModel {
    private struct Way { var p: CGPoint; var warp = false }
    private struct Car {
        var st = 0, level = 0, bay = 0                // st: 0 자리 1 승강기로 2 승강기 3 층 4 비탈길 5 주유기로 6 주유 7 자리로
        var x = 0.0, y = 0.0, dir = 1.0, v = 0.0, th = 0.0, fuel = 0.0, wheel = 0.0, honk = 9.0, shine = 9.0, putt = 0.0, rat = 0.0, tilt = 0.0
        var route: [Way] = [], hop = N2.Spring()
    }
    private static let paint: [UInt32] = [0xe8604a, 0x4fa3dc, 0xf5c93a, 0x4fb8a0]
    private static let engine = [52.0, 62, 78, 92], horn = [3, 5, 6, 8]

    private var clock = Clock(), sparks = Sparks()
    private var W = 0.0, H = 0.0
    private var cars: [Car] = []
    private var liftH = 0.0, liftV = 0.0, liftCar: Int?, turn = N2.Turn(), crankId: Int?, crankA = 0.0, clickAcc = 0.0, liftSnap = true, liftCall = false
    private var gate = [N2.Spring(), N2.Spring(), N2.Spring()], gateOpen = [false, false, false], gateWig = [9.0, 9, 9]
    private var flap = N2.Spring(), pumpId: Int?, pumpWig = 9.0, glug = 0.0, done = Set<Int>(), eye: CGPoint?, grabCar: (id: Int, i: Int, x: Double)?

    private var wide: Bool { W > H * 1.15 }
    private var pad: Bool { N2.pad(W, H) }
    private var cl: Double { clamp(N2.unit(W, H) * 0.17, 62, 96) }                    // 차 길이
    private var sp: Double { wide ? min((H * 0.86 - cl * 0.5) / 4.1, cl * 1.6) : min(H * 0.125, cl * 1.6) }   // 층 높이
    private var groundY: Double { wide ? H * (pad ? 0.8 : 0.9) : H * (pad ? 0.7 : 0.7) }
    private var shaftW: Double { cl + 20 }
    private var rrx: Double { cl * 0.72 }
    private var floorLen: Double { wide ? min(cl * 3.4, W * 0.28) : min(cl * 3.3, W - 28 - shaftW - rrx * 2) }
    private var x0: Double { wide ? max(14 + cl * 5.0, (W - shaftW - floorLen - rrx * 2) / 2 + cl * 1.6) : (W - shaftW - floorLen - rrx * 2) / 2 }   // 타워 왼쪽 끝
    private var liftX: Double { x0 + shaftW / 2 }
    private var fx0: Double { x0 + shaftW }
    private var fx1: Double { fx0 + floorLen }
    private var rcx: Double { fx1 + rrx }
    private func floorY(_ l: Int) -> Double { groundY - Double(l) * sp }
    private var washX: Double { fx1 - floorLen * 0.22 }
    private var pumpX: Double { fx0 + floorLen * 0.3 }
    private var yardY: Double { wide ? groundY : min(H - 16, groundY + cl * 1.75) }
    private func bay(_ i: Int) -> CGPoint { wide ? CGPoint(x: x0 - cl * 0.75 - Double(3 - i) * cl * 1.2, y: groundY) : CGPoint(x: W / 2 + (Double(i) - 1.5) * min(cl * 1.36, (W - 20) / 4), y: yardY) }
    private var winch: (c: CGPoint, r: Double) { let r = clamp(cl * 0.62, 40, 58); return (wide ? CGPoint(x: x0 - r * 1.5, y: floorY(2) - sp * 0.2) : CGPoint(x: liftX, y: floorY(3) - sp - r * 0.25), r) }
    private func spiral(_ th: Double) -> CGPoint { CGPoint(x: rcx + rrx * cos(th), y: floorY(3) + (th - .pi) / TAU * sp - sin(th) * sp * 0.13) }
    private var liftLevel: Int? { let l = liftH / sp; return abs(l - l.rounded()) < 0.06 ? Int(l.rounded()) : nil }

    private func honk(_ i: Int) {
        cars[i].honk = 0; cars[i].hop.v = -6; let n = Self.horn[i]
        S.boing(PENTA[n], 0.7); if i % 2 == 0 { DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { S.boing(PENTA[n], 0.6) } }
        Haptic.buzz(7); sparks.add(5, cars[i].x, cars[i].y - cl * 0.8, vx: 20, vy: -70, life: 0.8)
    }
    private func toLift(_ i: Int) {
        let b = bay(cars[i].bay)
        cars[i].route = wide ? [Way(p: CGPoint(x: liftX, y: groundY))] : [Way(p: CGPoint(x: -cl, y: b.y), warp: true), Way(p: CGPoint(x: -cl, y: groundY)), Way(p: CGPoint(x: liftX, y: groundY))]
        cars[i].st = 1; liftCar = i; liftCall = true
    }
    private func toBay(_ i: Int) {
        let b = bay(cars[i].bay)
        cars[i].route = wide ? [Way(p: b)] : [Way(p: CGPoint(x: -cl, y: groundY), warp: true), Way(p: CGPoint(x: -cl, y: b.y)), Way(p: b)]
        cars[i].st = 7
    }

    func tick(_ date: Date, _ size: CGSize) {
        let changed = abs(W - size.width) > 1 || abs(H - size.height) > 1
        W = size.width; H = size.height
        if cars.isEmpty {
            cars = (0..<4).map { Car(bay: $0) }
            if N2.demo == 1 { cars[0].st = 2; liftCar = 0; liftH = sp * 1.6; crankId = -1 }
            if N2.demo == 2 { cars[1].st = 4; cars[1].th = .pi * 4.4; cars[1].v = 5; cars[2].st = 6; cars[2].fuel = 0.6; cars[2].x = pumpX; cars[2].y = groundY; cars[2].dir = -1; pumpId = -1 }
            if N2.demo == 3 { cars[3].st = 3; cars[3].level = 2; cars[3].x = fx0 + cl * 0.9; cars[3].y = floorY(2); cars[3].v = 60; liftH = sp * 2; gateOpen[1] = true; gate[1].x = 1; gate[1].to = 1 }
        }
        if changed { for i in cars.indices where cars[i].st == 0 || cars[i].st == 1 || cars[i].st == 7 { let b = bay(cars[i].bay); cars[i].x = b.x; cars[i].y = b.y; if cars[i].st == 1 { toLift(i) } else if cars[i].st == 7 { cars[i].st = 0 } }
            for i in cars.indices where cars[i].st == 5 || cars[i].st == 6 { cars[i].x = pumpX; cars[i].y = groundY; cars[i].st = 6 }; liftH = (liftH / max(1, sp)).rounded() * sp }
        let dt = clock.step(date); sparks.tick(dt)
        pumpWig += dt; flap.step(dt, k: 90, d: 5)
        for l in 0..<3 { gate[l].to = gateOpen[l] ? 1 : 0; gate[l].step(dt, k: 160, d: 13); gateWig[l] += dt }
        // 승강기: 손을 떼면 가까운 층에 철컥 맞는다. 빈 승강기는 부르면 내려온다
        if crankId == nil || N2.demo == 1 {
            let target = liftCall && liftCar.map({ cars[$0].st == 1 }) == true ? 0 : (liftH / sp).rounded() * sp
            liftV += ((target - liftH) * 120 - liftV * 16) * dt; liftH += liftV * dt
            if !liftSnap, abs(target - liftH) < 1.5, abs(liftV) < 20 { liftSnap = true; S.thock(); S.wood(196, 0.4); Haptic.buzz(8); if let l = liftLevel, l > 0, liftCar != nil { gateWig[l - 1] = 0 } }
        }
        liftH = clamp(liftH, 0, sp * 3)
        for i in cars.indices {
            var c = cars[i]; let ox = c.x
            c.honk += dt; c.shine += dt; c.hop.step(dt, k: 260, d: 13)
            switch c.st {
            case 1, 5, 7:                                               // 길을 따라 달린다
                c.v = min(cl * 2.6, c.v + cl * 5 * dt)
                var left = c.v * dt
                while left > 0, let w = c.route.first {
                    if w.warp { c.x = w.p.x; c.y = w.p.y; c.route.removeFirst(); if c.route.count > 1 { c.x = c.route[0].p.x; c.y = c.route[0].p.y; c.route.removeFirst() }; continue }
                    let d = hypot(w.p.x - c.x, w.p.y - c.y)
                    if d <= left { c.x = w.p.x; c.y = w.p.y; left -= d; c.route.removeFirst() } else { c.x += (w.p.x - c.x) / d * left; c.y += (w.p.y - c.y) / d * left; left = 0 }
                }
                if c.st == 5, (ox - washX) * (c.x - washX) < 0 {         // 세차 발
                    flap.v = -9; c.shine = 0; S.splash(0.4); S.squish(0.6); Haptic.buzz(6)
                    for _ in 0..<8 { sparks.add(2, washX + Double.random(in: -20...20), groundY - cl * Double.random(in: 0.2...0.8), vx: Double.random(in: -40...40), vy: -50, life: 1.1) }
                }
                if c.st == 1, liftH > 3, hypot(c.x - liftX, c.y - groundY) < cl * 1.3 { c.v = 0; c.x = ox }   // 승강기가 내려올 때까지 기다린다
                if c.route.isEmpty {
                    c.v = 0
                    if c.st == 1 { c.st = 2; liftCall = false; S.knock(.wood, 0.7); c.hop.v = -4; Haptic.buzz(6) }
                    else if c.st == 5 { c.st = 6; c.fuel = 0; pumpWig = 0; S.bell(PENTA[5] * 2, 0.3) }
                    else { c.st = 0; c.hop.v = -7; done.insert(i); Cheer.good(i); sparks.burst(c.x, c.y - cl * 0.5, n: 8, speed: 150)
                        if done.count == 4 { done = []; Cheer.win(&sparks, W / 2, groundY - sp * 2) } }
                }
            case 2: c.x = liftX; c.y = groundY - liftH
            case 3:                                                     // 층을 달려 비탈길로
                c.v = min(cl * 3, c.v + cl * 4 * dt); c.x += c.v * dt; c.y = floorY(c.level)
                if c.x > fx0 + cl * 1.4 { gateOpen[c.level - 1] = false }
                if c.x >= fx1 { c.st = 4; c.th = .pi + Double(3 - c.level) * TAU; c.v = 2.2 }
            case 4:
                c.v = min(6.6, c.v + 2.4 * dt); c.th += c.v * dt
                let p = spiral(c.th); c.x = p.x; c.y = p.y
                if Int(c.th / (.pi / 4)) != Int((c.th - c.v * dt) / (.pi / 4)) { let e = (c.th - .pi) / (3 * TAU); S.wood(PENTA[9 - Int(e * 9) % 10] * (i % 2 == 0 ? 1 : 0.75), 0.22); S.tick(Int(c.th) % 4); Haptic.buzz(3) }
                if c.th >= .pi + 3 * TAU { c.st = 5; c.v = cl * 2; c.y = groundY; c.route = [Way(p: CGPoint(x: pumpX, y: groundY))]; c.hop.v = -5; S.knock(.wood, 0.6) }
            case 6:
                c.x = pumpX; c.y = groundY
                if pumpId != nil {                                      // 꿀럭꿀럭
                    c.fuel += dt / 1.6; glug += dt
                    if glug > 0.17 { glug = 0; S.drop(PENTA[Int(c.fuel * 6) % 10] * 0.5, 0.6); Haptic.buzz(5); sparks.add(3, pumpX - cl * 0.1, groundY - cl * 0.5, vx: -30, vy: -60, life: 0.4, c: .mustard, size: 0.7) }
                }
                if c.fuel >= 1 { pumpId = nil; S.bell(PENTA[7] * 2, 0.5); Cheer.good(2); cars[i] = c; toBay(i); c = cars[i]; c.hop.v = -6 }
            default: let b = bay(c.bay); c.x = b.x; c.y = b.y
            }
            let dx = c.x - ox
            if abs(dx) > 0.05, abs(dx) < 60 { c.wheel += dx / (cl * 0.13); c.dir = dx > 0 ? 1 : -1 }
            if c.st == 0 { c.dir = 1 }
            if abs(dx) > 0.3, c.st != 4 { c.putt += abs(dx); if c.putt > cl * 0.42 { c.putt = 0; S.drum(Self.engine[i], 0.09) } }
            cars[i] = c
        }
    }

    // MARK: 그림

    private func car(_ ctx: GraphicsContext, _ i: Int, _ T: Double, dim: Bool = false) {
        let c = cars[i], k = cl / 2, hex = Self.paint[i]
        if c.st != 4 { N2.shadow(ctx, c.x, c.y + 2, k * 0.95, 0.14) }
        var g = ctx; g.translateBy(x: c.x, y: c.y + min(0, c.hop.x) * 3 - (c.st == 0 || c.st == 6 ? abs(sin(T * 9 + Double(i))) * 0.6 : 0)); g.scaleBy(x: c.dir, y: 1)
        if c.st == 4 { g.rotate(by: .radians(0.16)) }
        g.volume(CGRect(x: -k * 1.1, y: -k * 1.5, width: k * 2.2, height: k * 1.5)) { l in
            let d = Pen(g: l, k: k), body = Color(hex: hex), dk = shade(hex, -0.18), glass = Color(hex: 0xd6eef7)
            switch i {                                                  // 차마다 다른 지붕
            case 0: d.dome(-0.05, -0.7, 0.7, 0.62, body); d.dome(-0.05, -0.74, 0.56, 0.46, glass)
            case 1: d.r(-0.2, -1.3, 0.95, 0.66, 0.16, body); d.r(-0.08, -1.2, 0.7, 0.44, 0.1, glass); d.r(-0.98, -0.86, 0.8, 0.2, 0.06, dk)
            case 2: d.r(-0.72, -1.28, 1.36, 0.64, 0.2, body); d.r(-0.6, -1.18, 1.12, 0.42, 0.12, glass); d.r(-0.14, -1.42, 0.28, 0.16, 0.06, Color(hex: 0xfbf3e2))
            default: d.r(-0.62, -1.26, 0.1, 0.6, 0.04, dk); d.r(0.42, -1.26, 0.1, 0.6, 0.04, dk); d.r(-0.66, -1.32, 1.22, 0.12, 0.06, dk); d.e(-1.02, -0.62, 0.14, 0.24, Color(hex: 0x3a4a5a))
            }
            var w = l; w.clip(to: Path(CGRect(x: -k, y: -k * 1.5, width: k * 2, height: k * 0.8)))
            let hk = c.honk < 0.35 || c.st == 4
            N2.head(w, i, (i == 1 ? 0.28 : 0.02) * k, -0.92 * k, r: k * 0.3, T: T, look: N2.look(CGPoint(x: c.x, y: c.y - k), eye, reach: 240), mouth: hk ? 0.9 : 0, joy: c.st == 4 ? 1 : 0, seed: Double(i) * 2.1)
            d.r(-1.0, -0.74, 2.0, 0.52, 0.22, body); d.r(-0.94, -0.7, 1.88, 0.09, 0.04, .white.opacity(0.28)); d.r(-1.0, -0.36, 2.0, 0.14, 0.07, dk)
            d.e(0.93, -0.52, 0.08, 0.1, Color(hex: 0xfdf3c0)); d.e(-0.95, -0.52, 0.05, 0.08, Color(hex: 0xd9584a)); d.r(0.88, -0.3, 0.2, 0.1, 0.05, Color(hex: 0xc9d1d8))
            for wx in [-0.58, 0.58] {
                d.e(wx, -0.26, 0.27, 0.27, Color(hex: 0x3a4a5a)); let h = d.turned(wx, -0.26, c.wheel * c.dir)
                h.e(0, 0, 0.14, 0.14, Color(hex: 0xfbf3e2)); for q in 0..<2 { h.turned(0, 0, Double(q) * .pi / 2).r(-0.13, -0.025, 0.26, 0.05, 0.02, Color(hex: 0xc9d1d8)) }
            }
            if dim { d.r(-1.1, -1.5, 2.2, 1.5, 0, Color(hex: 0x8a93a8, opacity: 0.25)) }
        }
        if c.shine < 1.6 { for q in 0..<3 { let a = c.shine * 3 + Double(q) * 2.1; var sg = ctx; sg.translateBy(x: c.x + cos(a) * k * 0.9, y: c.y - k * 0.7 + sin(a) * k * 0.5); Pen(g: sg, k: 10 * (1 - c.shine / 1.6)).star(0, 0, 1, .white, a) } }
    }

    private func rampBand(_ ctx: GraphicsContext, front: Bool) {
        let lw = cl * 0.3
        for turn in 0..<3 {
            var p = Path(), edge = Path()
            let a0 = (front ? .pi : 0) + Double(turn + (front ? 0 : 1)) * TAU
            for j in 0...16 { let q = spiral(a0 + .pi * Double(j) / 16); if j == 0 { p.move(to: q); edge.move(to: CGPoint(x: q.x, y: q.y + lw * 0.55)) } else { p.addLine(to: q); edge.addLine(to: CGPoint(x: q.x, y: q.y + lw * 0.55)) } }
            ctx.stroke(edge, with: .color(Color(hex: front ? 0xc9483a : 0x9aa5b0)), style: StrokeStyle(lineWidth: lw * 0.5, lineCap: .round, lineJoin: .round))
            ctx.stroke(p, with: .color(Color(hex: front ? 0xf2e6d0 : 0xcfd6da)), style: StrokeStyle(lineWidth: lw, lineCap: .round, lineJoin: .round))
            if front { ctx.stroke(p, with: .color(Color(hex: 0xe8604a, opacity: 0.55)), style: StrokeStyle(lineWidth: 2.5, lineCap: .round, dash: [8, 9])) }
        }
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0, !cars.isEmpty else { return }
        let T = clock.T, cl = cl, sp = sp, gy = groundY, k = cl / 2
        // 동네: 하늘, 먼 건물, 길
        Backdrops.outdoor(ctx, W, H, sky: (0xc4e6f5, 0xf2f6ea), ground: (0xbfe0a8, 0xa9d498), hz: (gy - sp * 0.5) / H, t: T)
        for j in 0..<Int(W / 70) + 2 { let x = Double(j) * 70 - 20, hh = 50 + Double((j * 37) % 5) * 22
            if x < x0 - 30 || x > rcx + rrx + 20 { ctx.fill(Path(roundedRect: CGRect(x: x, y: gy - sp * 0.45 - hh, width: 50, height: hh + 10), cornerRadius: 6), with: .color(Color(hex: j % 2 == 0 ? 0xd5e6ee : 0xe2ecd8)))
                for q in 0..<Int(hh / 22) { for r in 0..<2 { ctx.fill(Path(roundedRect: CGRect(x: x + 9 + Double(r) * 20, y: gy - sp * 0.45 - hh + 10 + Double(q) * 22, width: 11, height: 11), cornerRadius: 2), with: .color(.white.opacity(0.6))) } } } }
        for (j, x) in [0.16, 0.7].enumerated() { let cx = (x * W + T * (5 + Double(j) * 3)).truncatingRemainder(dividingBy: W + 120) - 60; for q in [(-18.0, 0.0, 14.0), (0, -7, 19), (20, 0, 15)] { ctx.fill(ellipsePath(cx + q.0, H * (0.11 + Double(j) * 0.06) + q.1, q.2, q.2 * 0.75), with: .color(.white.opacity(0.9))) } }
        ctx.fill(Path(CGRect(x: -BLEED, y: gy - 4, width: W + BLEED * 2, height: cl * 0.5)), with: .color(Color(hex: 0x9aa3b0)))
        for j in 0..<Int(W / 46) + 1 { ctx.fill(Path(roundedRect: CGRect(x: Double(j) * 46, y: gy + cl * 0.2, width: 22, height: 4), cornerRadius: 2), with: .color(.white.opacity(0.7))) }
        if !wide {
            ctx.fill(Path(CGRect(x: -BLEED, y: yardY - 6, width: W + BLEED * 2, height: cl * 0.46)), with: .color(Color(hex: 0x9aa3b0)))
            ctx.fill(Path(CGRect(x: -BLEED, y: gy + cl * 0.46, width: W + BLEED * 2, height: yardY - gy - cl * 0.46 - 6)), with: .color(Color(hex: 0xb4dba0)))
            for j in 0..<Int(W / 120) + 1 { ctx.thing(j % 2 == 0 ? .tree : .flower, 40 + Double(j) * 120 + 20, gy + (yardY - gy) * 0.56, k: j % 2 == 0 ? 15 : 9, t: T + Double(j)) }
        }
        for i in 0..<4 {                                                // 색깔 자리(점의 수가 번호)
            let b = bay(i), r = CGRect(x: b.x - k * 1.12, y: b.y - 3, width: k * 2.24, height: cl * 0.38)
            ctx.fill(Path(roundedRect: r, cornerRadius: 8), with: .color(shade(Self.paint[i], 0.25)))
            ctx.stroke(Path(roundedRect: r.insetBy(dx: 2.5, dy: 2.5), cornerRadius: 6), with: .color(.white.opacity(0.8)), style: StrokeStyle(lineWidth: 2.5, dash: [6, 5]))
            for q in 0...i { ctx.fill(ellipsePath(b.x + (Double(q) - Double(i) / 2) * 11, r.maxY - 8, 3.6, 3.6), with: .color(.white)) }
        }
        // 타워 뼈대
        let top = floorY(3) - sp, tw = CGRect(x: x0, y: top, width: fx1 - x0, height: gy - top)
        ctx.fill(Path(roundedRect: tw.insetBy(dx: -5, dy: 0).offsetBy(dx: 0, dy: -8), cornerRadius: 10), with: .color(Color(hex: 0xe9eef0)))
        ctx.fill(Path(CGRect(x: x0, y: top - 8, width: shaftW, height: gy - top + 8)), with: .color(Color(hex: 0x5d6b82)))
        for j in 0..<Int((gy - top) / 26) { ctx.fill(Path(CGRect(x: x0 + 6, y: top + Double(j) * 26 + 8, width: shaftW - 12, height: 3)), with: .color(Color(hex: 0x6f7d94))) }
        for l in 0...3 {                                                // 층마다 벽 색과 점
            let y = floorY(l), wall = CGRect(x: fx0, y: y - sp + 8, width: floorLen, height: sp - 8)
            ctx.fill(Path(wall), with: .color(Color(hex: [0xf4ead8, 0xfde3d6, 0xfdf0c8, 0xdcefe6][l])))
            for q in 0..<max(1, l) where l > 0 { ctx.fill(ellipsePath(fx0 + floorLen * 0.5 + (Double(q) - Double(l - 1) / 2) * 18, y - sp * 0.62, 6, 6), with: .color(Color(hex: 0x2f3b55, opacity: 0.16))) }
            for px in [fx0 + floorLen * 0.02, fx1 - floorLen * 0.02 - 8] { ctx.fill(Path(CGRect(x: px, y: y - sp + 8, width: 8, height: sp - 8)), with: .color(Color(hex: 0xcfd6da))) }
        }
        // 세차 발과 주유기(1층)
        let fa = flap.x * 0.5
        N2.plank(ctx, CGRect(x: washX - cl * 0.34, y: gy - sp + 8, width: cl * 0.68, height: 12), rad: 4, 0x4fa3dc, thick: 3, grain: 0)
        for q in 0..<5 { var g = ctx; g.translateBy(x: washX - cl * 0.26 + Double(q) * cl * 0.13, y: gy - sp + 20); g.rotate(by: .radians(fa * (1 + Double(q % 2) * 0.4) + sin(T * 2 + Double(q)) * 0.03)); g.fill(Path(roundedRect: CGRect(x: -cl * 0.05, y: 0, width: cl * 0.1, height: sp * 0.56), cornerRadius: 4), with: .color(Color(hex: q % 2 == 0 ? 0x8ecdea : 0xfbf6ec))) }
        let pw = N2.wob(pumpWig, 0.5, 22) * 0.06, fuelCar = cars.firstIndex { $0.st == 6 }
        var pg = ctx; pg.translateBy(x: pumpX + cl * 0.5, y: gy - 2); pg.rotate(by: .radians(pw))
        if fuelCar != nil, pumpId == nil { N2.glow(ctx, pumpX + cl * 0.5, gy - sp * 0.42, cl * 0.6, T) }
        pg.volume(CGRect(x: -k, y: -sp, width: cl, height: sp)) { l in
            let d = Pen(g: l, k: sp * 0.8)
            d.r(-0.24, -0.92, 0.48, 0.92, 0.07, .coral); d.r(-0.24, -0.92, 0.48, 0.12, 0.06, Color(hex: 0xb9483a)); d.r(-0.18, -0.74, 0.36, 0.3, 0.04, Color(hex: 0xfbf3e2))
            let f = fuelCar.map { cars[$0].fuel } ?? 0
            d.r(-0.15, -0.47 - 0.24 * f, 0.3, 0.24 * f + 0.01, 0.02, .mustard)
            d.e(0, -0.24, 0.09, 0.09, Color(hex: 0xfbf3e2)); d.turned(0, -0.24, -1.2 + f * 2.4).r(-0.012, -0.08, 0.024, 0.08, 0.01, .ink)
        }
        var hose = Path(); let ha = CGPoint(x: pumpX + cl * 0.34, y: gy - sp * 0.4), hb = pumpId != nil ? CGPoint(x: pumpX - cl * 0.2, y: gy - cl * 0.36) : CGPoint(x: pumpX + cl * 0.26, y: gy - sp * 0.2)
        hose.move(to: ha); hose.addQuadCurve(to: hb, control: CGPoint(x: (ha.x + hb.x) / 2, y: gy - 2))
        ctx.stroke(hose, with: .color(Color(hex: 0x3a4a5a)), style: StrokeStyle(lineWidth: 4, lineCap: .round)); ctx.fill(Path(roundedRect: CGRect(x: hb.x - 9, y: hb.y - 5, width: 18, height: 10), cornerRadius: 4), with: .color(.mustard))
        // 비탈길 뒤쪽, 기둥, 뒤로 도는 차
        rampBand(ctx, front: false)
        for i in cars.indices where cars[i].st == 4 && sin(cars[i].th) > 0 { car(ctx, i, T, dim: true) }
        ctx.fill(Path(roundedRect: CGRect(x: rcx - cl * 0.16, y: top + sp * 0.3, width: cl * 0.32, height: gy - top - sp * 0.3), cornerRadius: 8), with: .color(Color(hex: 0xdfe5e8)))
        ctx.fill(Path(roundedRect: CGRect(x: rcx - cl * 0.16, y: top + sp * 0.3, width: cl * 0.1, height: gy - top - sp * 0.3), cornerRadius: 5), with: .color(.white.opacity(0.5)))
        ctx.fill(ellipsePath(rcx, top + sp * 0.3, cl * 0.3, cl * 0.12), with: .color(.coral))
        var fl = ctx; fl.translateBy(x: rcx, y: top + sp * 0.3); Pen(g: fl, k: sp * 0.36).l([(0, 0), (0, -1)], Color(hex: 0x8a6238), 0.06); Pen(g: fl, k: sp * 0.36).p([(0, -1), (0.7, -0.8 + sin(T * 4) * 0.06), (0, -0.56)], .mustard)
        // 바닥 판
        for l in 0...3 {
            let y = floorY(l)
            if l > 0 { N2.plank(ctx, CGRect(x: fx0 - 2, y: y, width: floorLen + 4, height: 9), rad: 4, 0xf2e6d0, thick: 4, grain: 0); ctx.fill(Path(CGRect(x: fx0, y: y + 9, width: floorLen, height: 3)), with: .color(Color(hex: Self.paint[l], opacity: 0.8))) }
        }
        N2.plank(ctx, CGRect(x: x0 - 8, y: top - 16, width: fx1 - x0 + 16, height: 12), rad: 6, 0xe8604a, thick: 4, grain: 0)   // 지붕
        // 승강기
        let py = gy - liftH, wn = winch
        for s in [-1.0, 1.0] { ctx.fill(Path(CGRect(x: liftX + s * shaftW * 0.3 - 1.5, y: top - 10, width: 3, height: max(0, py - top + 10 - cl * 0.86))), with: .color(Color(hex: 0xcfd6da))) }
        ctx.fill(Path(roundedRect: CGRect(x: liftX - shaftW * 0.44, y: py - cl * 0.9, width: shaftW * 0.88, height: 7), cornerRadius: 3), with: .color(.mustard))
        for s in [-1.0, 1.0] { ctx.fill(Path(CGRect(x: liftX + s * shaftW * 0.4 - 2.5, y: py - cl * 0.9, width: 5, height: cl * 0.9)), with: .color(Color(hex: 0xd9a82a))) }
        N2.plank(ctx, CGRect(x: liftX - shaftW * 0.46, y: py, width: shaftW * 0.92, height: 9), rad: 4, 0xf5c93a, thick: 4, grain: 0)
        for q in 0..<Int(shaftW * 0.92 / 16) where q % 2 == 0 { ctx.fill(Path(CGRect(x: liftX - shaftW * 0.46 + Double(q) * 16 + 4, y: py + 2, width: 9, height: 5)), with: .color(Color(hex: 0x3a4a5a, opacity: 0.7))) }
        // 차(비탈길 뒤쪽 것 말고)
        for i in cars.indices where cars[i].st != 4 { car(ctx, i, T) }
        // 차단기
        for l in 1...3 {
            let y = floorY(l), a = gate[l - 1].x * 1.35 + N2.wob(gateWig[l - 1], 0.5, 26) * 0.12, ready = liftLevel == l && liftCar.map { cars[$0].st == 2 } == true && !gateOpen[l - 1]
            if ready { N2.glow(ctx, fx0 + cl * 0.2, y - cl * 0.5, cl * 0.62, T) }
            ctx.fill(Path(roundedRect: CGRect(x: fx0 + 3, y: y - cl * 0.66, width: 10, height: cl * 0.66), cornerRadius: 4), with: .color(Color(hex: 0x3a4a5a)))
            var g = ctx; g.translateBy(x: fx0 + 8, y: y - cl * 0.6); g.rotate(by: .radians(-a))
            let arm = CGRect(x: -4, y: -5, width: cl * 0.86, height: 10)
            g.fill(Path(roundedRect: arm, cornerRadius: 5), with: .color(Color(hex: 0xfbf6ec)))
            var cg = g; cg.clip(to: Path(roundedRect: arm, cornerRadius: 5)); for q in 0..<6 where q % 2 == 0 { cg.fill(Path(CGRect(x: -4 + Double(q) * cl * 0.15, y: -5, width: cl * 0.15, height: 10)), with: .color(.coral)) }
            g.fill(ellipsePath(0, 0, 7, 7), with: .color(.mustard))
        }
        rampBand(ctx, front: true)
        for i in cars.indices where cars[i].st == 4 && sin(cars[i].th) <= 0 { car(ctx, i, T) }
        // 감개와 손잡이
        let cr = wn.r, live = liftCar.map { cars[$0].st == 2 } == true
        if wide {                                                       // 옆에 달린 감개: 받침대와 꼭대기로 가는 줄
            ctx.fill(Path(roundedRect: CGRect(x: wn.c.x, y: wn.c.y - 6, width: x0 - wn.c.x + 6, height: 12), cornerRadius: 5), with: .color(Color(hex: 0x5d6b82)))   // 타워 벽에서 뻗은 팔(차 자리를 가리지 않게)
            var rope = Path(); rope.move(to: CGPoint(x: wn.c.x, y: wn.c.y - cr * 0.8)); rope.addLine(to: CGPoint(x: liftX, y: top - 12)); ctx.stroke(rope, with: .color(Color(hex: 0xcfd6da)), lineWidth: 3)
        }
        if live, crankId == nil { N2.glow(ctx, wn.c.x, wn.c.y, cr * 1.7, T) }
        if !wide { N2.shadow(ctx, wn.c.x, wn.c.y + cr + 4, cr * 0.8, 0.1) }
        var wg = ctx; wg.translateBy(x: wn.c.x, y: wn.c.y); wg.rotate(by: .radians(crankA))
        wg.volume(CGRect(x: -cr, y: -cr, width: cr * 2, height: cr * 2)) { l in
            for q in 0..<12 { var t = l; t.rotate(by: .radians(Double(q) * TAU / 12)); t.fill(Path(roundedRect: CGRect(x: -cr * 0.12, y: -cr * 1.02, width: cr * 0.24, height: cr * 0.3), cornerRadius: 3), with: .color(Color(hex: 0xd9a82a))) }
            l.fill(ellipsePath(0, 0, cr * 0.86, cr * 0.86), with: .color(.mustard)); l.fill(ellipsePath(0, 0, cr * 0.62, cr * 0.62), with: .color(Color(hex: 0xf7d968)))
            for q in 0..<3 { var t = l; t.rotate(by: .radians(Double(q) * TAU / 3)); t.fill(Path(roundedRect: CGRect(x: -cr * 0.07, y: -cr * 0.7, width: cr * 0.14, height: cr * 0.7), cornerRadius: 3), with: .color(Color(hex: 0xd9a82a))) }
            l.fill(ellipsePath(0, 0, cr * 0.18, cr * 0.18), with: .color(Color(hex: 0x3a4a5a)))
            l.fill(ellipsePath(cr * 0.6, 0, cr * 0.27, cr * 0.27), with: .color(Color(hex: 0xb9483a))); l.fill(ellipsePath(cr * 0.6, -cr * 0.03, cr * 0.24, cr * 0.24), with: .color(.coral)); l.fill(ellipsePath(cr * 0.54, -cr * 0.1, cr * 0.08, cr * 0.06), with: .color(.white.opacity(0.6)))
        }
        sparks.draw(ctx)
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        eye = phase == .ended ? nil : p
        let wn = winch
        switch phase {
        case .began:
            if hypot(p.x - wn.c.x, p.y - wn.c.y) < wn.r * 1.7 { crankId = id; turn.begin(p, wn.c); S.click(false); Haptic.buzz(4); return }   // 감개
            for l in 1...3 where abs(p.x - (fx0 + cl * 0.3)) < cl * 0.52 && abs(p.y - (floorY(l) - cl * 0.5)) < min(sp * 0.5, cl * 0.6) && !(liftCar.map { cars[$0].st == 2 && liftLevel == l && abs(p.x - liftX) < cl * 0.5 } ?? false) {   // 차단기
                gateOpen[l - 1].toggle(); gateWig[l - 1] = 0; S.bell(PENTA[4 + l] * 2, 0.4); S.wood(PENTA[l + 2], 0.5); Haptic.buzz(7)
                return
            }
            if hypot(p.x - (pumpX + cl * 0.5), p.y - (groundY - sp * 0.4)) < max(40, cl * 0.56) {                // 주유기
                pumpWig = 0; Haptic.buzz(6)
                if let i = cars.firstIndex(where: { $0.st == 6 }) { pumpId = id; cars[i].fuel += 0.12; S.drop(PENTA[2], 0.6) } else { S.knock(.iron, 0.3); S.drop(PENTA[1] * 0.5, 0.4) }
                return
            }
            if abs(p.x - washX) < cl * 0.4, abs(p.y - (groundY - sp * 0.5)) < sp * 0.5 { flap.v = 7; S.squish(0.6); Haptic.buzz(4); for _ in 0..<4 { sparks.add(2, p.x + Double.random(in: -14...14), p.y, vy: -50, life: 0.9) }; return }
            if let i = cars.indices.min(by: { hypot(cars[$0].x - p.x, cars[$0].y - cl * 0.35 - p.y) < hypot(cars[$1].x - p.x, cars[$1].y - cl * 0.35 - p.y) }), hypot(cars[i].x - p.x, cars[i].y - cl * 0.35 - p.y) < cl * 0.62 {
                honk(i)
                switch cars[i].st {
                case 0: if liftCar == nil { toLift(i); done.remove(i) }                                           // 자리 → 승강기
                case 2: grabCar = (id, i, p.x); push(i)
                case 6: cars[i].fuel = max(cars[i].fuel, 0.34) + 0.33                                              // 재촉하면 그냥 간다
                default: break
                }
                return
            }
            S.tick(Int.random(in: 0...3)); Haptic.buzz(3); sparks.add(0, p.x, p.y, vy: -80, life: 0.5, size: 0.6)
        case .moved:
            if crankId == id {                                          // 한 바퀴에 한 층
                let d = turn.move(p, wn.c); crankA += d; liftSnap = false
                let before = liftH; liftH = clamp(liftH + d / TAU * sp, 0, sp * 3); liftV = 0
                clickAcc += abs(d)
                if clickAcc > 0.5 { clickAcc = 0; if liftH != before { S.click(d > 0); S.wood(180 + liftH / sp * 60, 0.16); Haptic.buzz(5) } else { S.tick(0) } }
            }
            if let gc = grabCar, gc.id == id, p.x - gc.x > 14 { push(gc.i); grabCar = nil }
        case .ended:
            if crankId == id { crankId = nil }
            if pumpId == id { pumpId = nil }
            if grabCar?.id == id { grabCar = nil }
        }
    }
    /// 승강기 위의 차를 층으로 밀어낸다(차단기가 내려와 있으면 통 튕긴다)
    private func push(_ i: Int) {
        guard let l = liftLevel, l > 0, crankId == nil else { if liftLevel == 0 || liftLevel == nil { let w = winch; sparks.add(0, w.c.x, w.c.y - w.r, vy: -60, life: 0.6) }; return }
        if gate[l - 1].x > 0.6 { cars[i].st = 3; cars[i].level = l; cars[i].v = cl * 1.2; liftCar = nil; S.squish(0.4); S.drum(Self.engine[i] * 1.5, 0.4) }
        else { gateWig[l - 1] = 0; cars[i].hop.v = -4; Cheer.nope() }
    }
}

extension Play {
    static let garage = Play(id: "garage", name: "주차 타워", hint: "손잡이를 돌려 차를 올리고 비탈길로 굴려요.", make: { GaragePlay() }) { g, t in
        g.fill(Path(roundedRect: CGRect(x: 16, y: 22, width: 52, height: 64), cornerRadius: 5), with: .color(Color(hex: 0xe9eef0)))
        g.fill(Path(CGRect(x: 16, y: 22, width: 18, height: 64)), with: .color(Color(hex: 0x5d6b82)))
        for (j, y) in [44.0, 65].enumerated() { g.fill(Path(roundedRect: CGRect(x: 34, y: y, width: 36, height: 4), cornerRadius: 2), with: .color(Color(hex: j == 0 ? 0xf5c93a : 0x4fa3dc))) }
        g.fill(Path(roundedRect: CGRect(x: 12, y: 17, width: 60, height: 6), cornerRadius: 3), with: .color(.coral))
        let up = (sin(t * 1.2) * 0.5 + 0.5) * 40, ly = 84 - up
        g.fill(Path(roundedRect: CGRect(x: 17, y: ly, width: 16, height: 3), cornerRadius: 1.5), with: .color(.mustard))
        let c = g.pen(25, ly, k: 7); c.dome(0, -0.6, 0.7, 0.6, .coral); c.r(-1, -0.74, 2, 0.5, 0.2, .coral); for wx in [-0.58, 0.58] { c.e(wx, -0.26, 0.27, 0.27, .ink) }
        for j in 0..<3 { var p = Path(); p.addArc(center: CGPoint(x: 80, y: 34 + Double(j) * 18), radius: 9, startAngle: .radians(.pi), endAngle: .radians(0), clockwise: true); g.stroke(p, with: .color(Color(hex: 0xf2e6d0)), style: StrokeStyle(lineWidth: 5, lineCap: .round)) }
        let a = t * 3, s = g.pen(80 + cos(a) * 9, 34 + (a.truncatingRemainder(dividingBy: TAU * 3)) / TAU * 18 * 0.9 + abs(sin(a)) * 3, k: 5)
        s.r(-1, -0.74, 2, 0.6, 0.2, .sky); for wx in [-0.58, 0.58] { s.e(wx, -0.2, 0.27, 0.27, .ink) }
        var w = g; w.translateBy(x: 25, y: 14); w.rotate(by: .radians(t * 2.4)); w.fill(ellipsePath(0, 0, 7, 7), with: .color(.mustard)); w.fill(ellipsePath(4.5, 0, 2.6, 2.6), with: .color(.coral))
    }
}
