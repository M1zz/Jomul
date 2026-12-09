import SwiftUI

/// 태엽 자동차 — 비스듬히 내려다본 놀이 매트 위의 장난감 차. 차를 잡고 뒤로 끌면 태엽이 드르륵 감기고(당길수록 음이 올라가고 차가 떤다),
/// 놓으면 당긴 만큼의 힘으로 쌩 달려 나간다. 길에는 블록 탑(와르르), 볼링 핀(쓰러져 구름), 점프대(붕), 종(땡)이 놓여 있다.
/// 어느 쪽으로 당기든 차가 그 반대쪽을 보고, 멈춘 자리에서 다시 잡아 당길 수 있다. 다 쓰러뜨리면 환호 후 다른 차·다른 배치.
final class PullbackPlay: ToyModel {
    /// 굴러다니는 것: 0 블록, 1 볼링 핀. (x, y)는 바닥 자리, z는 떠 있는 높이
    private struct Body {
        var kind: Int; var x: Double, y: Double; var r: Double, h: Double, m: Double; var hex: UInt32
        var z = 0.0, vx = 0.0, vy = 0.0, vz = 0.0, a = 0.0, wa = 0.0
        var tower = -1, up = true, tilt = 0.0, wob = 9.0          // tower: 쌓인 채 잠든 탑 번호(-1이면 깨어 있음), up: 핀이 서 있다
    }
    /// 차마다 다른 생김새와 무게감: 길이·폭(반폭 단위), 무게, 태엽이 풀리는 시간, 구름 저항
    private struct Model { let hex: UInt32, L: Double, hw: Double, mass: Double, boost: Double, drag: Double }
    private static let models = [Model(hex: 0xe8604a, L: 1.7, hw: 0.85, mass: 1.2, boost: 0.2, drag: 1.5),      // 꼬마 차
                                 Model(hex: 0x4fa3dc, L: 1.95, hw: 0.76, mass: 0.9, boost: 0.12, drag: 2.1),    // 경주차: 가볍고 톡 튀어 나간다
                                 Model(hex: 0x4fb8a0, L: 1.9, hw: 0.9, mass: 2.6, boost: 0.42, drag: 1.0),      // 트럭: 묵직하게 밀고 간다
                                 Model(hex: 0xf5c93a, L: 2.3, hw: 0.9, mass: 2.2, boost: 0.32, drag: 1.2)]      // 버스
    /// 배치: (0 탑·1 핀·2 점프대·3 종, 길 따라 0…1, 옆으로 −1…1, 탑 모양, 아이패드에서만)
    private static let courses: [[(Int, Double, Double, Int, Bool)]] = [
        [(2, 0.3, 0, 0, false), (1, 0.84, 0.02, 0, false), (0, 0.56, -0.64, 0, false), (3, 0.52, 0.66, 0, false), (0, 0.92, 0.72, 1, true)],
        [(1, 0.42, -0.12, 0, false), (0, 0.82, 0.2, 1, false), (3, 0.93, -0.62, 0, false), (2, 0.5, 0.64, 0, false), (0, 0.3, -0.72, 0, true)],
        [(0, 0.36, 0.42, 2, false), (3, 0.48, -0.66, 0, false), (2, 0.64, 0.06, 0, false), (1, 0.93, -0.3, 0, false), (0, 0.9, 0.7, 0, true)],
        [(0, 0.52, 0, 1, false), (1, 0.86, 0.5, 0, false), (3, 0.86, -0.52, 0, false), (2, 0.32, -0.62, 0, false), (1, 0.36, 0.66, 0, true)]]

    private var clock = Clock(), sparks = Sparks()
    private var W = 0.0, H = 0.0
    private var bodies: [Body] = [], towersUp: Set<Int> = [], ramp: CGPoint?, bell: CGPoint?
    private var car = 0, course = 0, launches = 0, rung = false, bellT = 9.0, stage = 0, stageT = 0.0, settle = 0.0   // stage: 0 놀이 1 환호 2 사라짐 3 새로 나타남
    // 차
    private var cx = 0.0, cy = 0.0, cz = 0.0, cvz = 0.0, th = 0.0, drawTh = 0.0, s = 0.0
    private var air = false, onRamp = false, boostT = -1.0, top = 0.0, wind = 0.0, keyA = 0.0, run = 0.0, squash = N2.Spring()
    // 손
    private var grab: Int?, start = CGPoint.zero, finger = CGPoint.zero, anchor = CGPoint.zero, notch = 0, note = 0
    private var clear = false, gaze: CGPoint?, idle = 0.0, sndT = 9.0, whirT = 9.0, autoT = 0.0, aim = CGVector.zero, autoWind = 1.0
    private var rolls = Rolls()   // 화면이 돌면 새로 짠 놀이판(차 · 탑 · 핀 · 점프대 · 종)이 통째로 굴러서 제자리를 찾는다

    private var wide: Bool { W > H * 1.15 }
    private var k: Double { clamp(N2.unit(W, H) * 0.07, 25, 34) }           // 차 반폭(모든 크기의 단위)
    private var sc: Double { k / 27 }
    private var G: Double { 1900 * sc }
    private var maxPull: Double { k * 4.6 }
    private var model: Model { Self.models[car % 4] }
    private var ex: Double { wide ? 1 : 0 }
    private var ey: Double { wide ? 0 : -1 }                                 // 길이 뻗은 쪽: 가로 화면은 오른쪽, 세로 화면은 위
    private var home: CGPoint { wide ? CGPoint(x: max(W * 0.17, maxPull + k * 2.2), y: H * 0.52) : CGPoint(x: W / 2, y: H - max(H * 0.17, maxPull + k * 2.2)) }
    private var reach: Double { (wide ? W - home.x : home.y) * 1.08 }        // 끝까지 당기면 닿는 거리
    private var rl: Double { k * 4.2 }
    private var rw: Double { k * 3.2 }
    private var rh: Double { k * 1.5 }
    private var rb: Double { k * 0.95 }
    private func spot(_ al: Double, _ ac: Double) -> CGPoint {
        let h = home
        return wide ? CGPoint(x: h.x + (W - h.x - k * 2.6) * al, y: H * 0.52 + ac * H * 0.35) : CGPoint(x: W / 2 + ac * W * 0.33, y: h.y - (h.y - k * 2.8) * al)
    }
    private func turn(_ a: Double, _ b: Double) -> Double { var d = (a - b).truncatingRemainder(dividingBy: TAU); if d > .pi { d -= TAU }; if d < -.pi { d += TAU }; return d }
    /// 점프대 위인가, 얼마나 올라왔나, 그 자리의 높이
    private func slope(_ x: Double, _ y: Double) -> (on: Bool, u: Double, h: Double) {
        guard let r = ramp else { return (false, 0, 0) }
        let u = (x - r.x) * ex + (y - r.y) * ey, w = -(x - r.x) * ey + (y - r.y) * ex, on = u >= 0 && u <= rl && abs(w) <= rw / 2
        return (on, u, on ? rh * u / rl : 0)
    }
    /// d만큼 굴러가려면 얼마나 빨리 튀어 나가야 하나(태엽이 풀리는 구간 + 저항으로 느려지는 구간)
    private func launchSpeed(_ d: Double) -> Double {
        let m = model, c0 = 60 * sc
        func dist(_ v: Double) -> Double { v * m.boost * 2 / 3 + v / m.drag - c0 / (m.drag * m.drag) * log(1 + m.drag * v / c0) }
        var lo = 0.0, hi = 9000.0
        for _ in 0..<24 { let mid = (lo + hi) / 2; if dist(mid) < d { lo = mid } else { hi = mid } }
        return hi
    }

    private func build() {
        bodies = []; towersUp = []; ramp = nil; bell = nil; rung = false; launches = 0; settle = 0; clear = false
        let hm = home, b = k * 1.5, pr = k * 0.5, nx = -ey, ny = ex, pad = N2.pad(W, H)
        cx = hm.x; cy = hm.y; cz = 0; cvz = 0; s = 0; air = false; onRamp = false; boostT = -1; grab = nil; wind = 0
        th = atan2(ey, ex); drawTh = th
        let cols: [UInt32] = [0xe8604a, 0xf5c93a, 0x4fa3dc, 0x4fb8a0, 0x9a7fd0, 0xf28a3a]
        let plans: [[(Double, Int)]] = [[(0, 0), (0, 1), (0, 2), (0, 3)], [(-1.05, 0), (0, 0), (1.05, 0), (-0.52, 1), (0.52, 1), (0, 2)], [(-0.53, 0), (0.53, 0), (-0.53, 1), (0.53, 1), (0, 2)]]
        var tw = 0
        defer { if N2.demo == 5 { for i in bodies.indices where bodies[i].kind == 1 && i % 2 == 0 { bodies[i].up = false; bodies[i].tilt = 1; bodies[i].a = -.pi / 2; bodies[i].h = bodies[i].r * 2 } } }      // (확인용) 핀 절반을 위쪽으로 곧게 눕혀 놓는다
        for (n, it) in Self.courses[course % 4].enumerated() where !it.4 || pad {
            let c = spot(it.1, it.2)
            switch it.0 {
            case 0:
                for (j, q) in plans[(it.3 + course / 4) % 3].enumerated() {
                    var bd = Body(kind: 0, x: c.x + nx * q.0 * b, y: c.y + ny * q.0 * b, r: b * 0.52, h: b * 0.55, m: 0.3, hex: cols[(j + n * 2 + course) % cols.count])
                    bd.z = Double(q.1) * b * 0.55; bd.a = Double((j * 7 + n) % 5 - 2) * 0.09; bd.tower = tw
                    bodies.append(bd)
                }
                towersUp.insert(tw); tw += 1
            case 1:
                let rows = pad && !it.4 ? 4 : 3
                for r in 0..<rows { for j in 0...r {
                    let du = (Double(r) - Double(rows - 1) / 2) * 2.3 * pr, dn = (Double(j) - Double(r) / 2) * 2.7 * pr
                    bodies.append(Body(kind: 1, x: c.x + ex * du + nx * dn, y: c.y + ey * du + ny * dn, r: pr, h: pr * 3.4, m: 0.2, hex: [0xe8604a, 0x4fa3dc, 0x9a7fd0][course % 3]))
                } }
            case 2: ramp = CGPoint(x: c.x - ex * rl / 2, y: c.y - ey * rl / 2)
            default: bell = c
            }
        }
    }

    // MARK: 움직임

    func tick(_ date: Date, _ size: CGSize) {
        if size.width != W || size.height != H {
            if W == 0, N2.demo > 1, N2.demo < 5 { car = N2.demo - 1; course = N2.demo - 1 }      // (확인용) 2…4는 다른 차·다른 배치로 시작
            W = size.width; H = size.height; build()
        }
        let dt = clock.step(date); sparks.tick(dt)
        rolls.track(size, dt, [CGPoint(x: W / 2, y: H / 2)], r: min(W, H) / 2)
        guard dt > 0 else { return }
        idle += dt; sndT += dt; whirT += dt; bellT += dt; stageT += dt
        if N2.demo > 0, N2.demo < 90 { auto(dt) }
        squash.step(dt, k: 240, d: 13)
        drawTh += turn(th, drawTh) * min(1, dt * 16)
        switch stage {
        case 1: if stageT > 1.5 { stage = 2; stageT = 0 }
        case 2: if stageT > 0.35 { car += 1; course += 1; build(); stage = 3; stageT = 0; S.pop(); S.drop(PENTA[3], 0.4) }
        case 3: if stageT > 0.6 { stage = 0 }
        default: break
        }
        if grab != nil { pull(dt) } else {
            let n = clamp(Int(abs(s) * dt / (k * 0.3)) + 1, 1, 5)
            for _ in 0..<n { drive(dt / Double(n)) }
        }
        roll(dt)
        // 한 판: 다 쓰러뜨리고(또는 여덟 번 달리고) 모두 멈추면 환호
        let left = towersUp.count + bodies.filter { $0.kind == 1 && $0.up }.count + (bell != nil && !rung ? 1 : 0)
        clear = launches > 0 && (left == 0 || launches >= 8)
        if stage == 0, clear, grab == nil, s == 0, !air {
            settle += dt
            if settle > 0.45 { stage = 1; stageT = 0; Cheer.win(&sparks, cx, cy - k * 2) }
        } else { settle = 0 }
    }

    /// 잡고 뒤로 끄는 동안: 끈 쪽의 반대를 보고, 끈 만큼 태엽이 감긴다
    private func pull(_ dt: Double) {
        let dx = finger.x - start.x, dy = finger.y - start.y, L = hypot(dx, dy)
        if L > 12 { th += turn(atan2(-dy, -dx), th) * min(1, dt * 12) }
        let Le = L < maxPull ? L : maxPull + (L - maxPull) * 0.12             // 끝까지 감기면 뻑뻑해진다
        let ux = L > 0.5 ? dx / L : 0, uy = L > 0.5 ? dy / L : 0, m = k * 1.15
        let nx = clamp(anchor.x + ux * Le, m, W - m), ny = clamp(anchor.y + uy * Le, m + k, H - m)
        let pvx = (nx - cx) / dt, pvy = (ny - cy) / dt
        cx = nx; cy = ny
        let sl = slope(cx, cy); onRamp = sl.on; cz = sl.h
        let was = wind; wind = min(1, L / maxPull)
        keyA -= (wind - was) * maxPull / (k * 0.22)
        let nt = Int(L / (k * 0.3))
        if nt != notch {                                                    // 드르륵: 톱니 하나마다 딸깍, 감길수록 높은 소리
            if nt > notch, sndT > 0.03, wind < 1 || was < 1 { sndT = 0; S.tick(Int(wind * 13)); Haptic.buzz(2 + wind * 6) }
            notch = nt
        }
        let step = Int(wind * 9.99)
        if step > note { S.wood(PENTA[step], 0.22 + wind * 0.2) }
        note = step
        hits(pvx, pvy, held: true)
    }

    private func release() {
        grab = nil; notch = 0; note = 0; idle = 0
        guard wind > 0.07 else { wind = 0; S.tick(0); return }
        top = launchSpeed(reach * pow(wind, 1.15)); boostT = 0; s = 0; launches += 1; squash.v = 5 + wind * 6
        S.pluck(PENTA[2 + Int(wind * 6)], 0.5); S.drop(PENTA[5], 0.25 + wind * 0.45); Haptic.buzz(5 + wind * 8)
        let fx = cos(th), fy = sin(th)
        for j in 0..<Int(3 + wind * 6) { sparks.add(6, cx - fx * k * model.L, cy - fy * k * model.L - cz, vx: -fx * Double.random(in: 30...140) + Double.random(in: -40...40), vy: -fy * Double.random(in: 30...140) + Double.random(in: -40...40), life: 0.5 + Double(j) * 0.05, size: 0.9) }
        wind = 0
        World.shared.add(1)
    }

    /// 단단한 것(벽·종·점프대 옆구리)에 닿은 차: 법선 쪽 빠르기를 되튕기고, 남은 쪽으로 머리를 돌린다. 부딪힌 세기를 돌려준다
    private func bounce(_ nx: Double, _ ny: Double, _ e: Double) -> Double {
        var vx = cos(th) * s, vy = sin(th) * s
        let vn = vx * nx + vy * ny
        guard vn < 0 else { return 0 }
        vx -= (1 + e) * vn * nx; vy -= (1 + e) * vn * ny
        let sp = hypot(vx, vy)
        if sp < 1 { s = 0 } else if vx * cos(th) + vy * sin(th) >= 0 { th = atan2(vy, vx); s = sp } else { th = atan2(-vy, -vx); s = -sp }
        boostT = -1
        if -vn > 50 * sc { squash.v = -min(9, -vn / 60); S.thock(); Haptic.buzz(clamp(-vn / 70, 4, 11)) }
        if -vn > 320 * sc { sparks.burst(cx - nx * k, cy - ny * k - cz, n: 5, speed: 110) }
        return -vn
    }

    private func drive(_ h: Double) {
        let m = model
        if boostT >= 0 {                                                    // 태엽이 풀린다: 처음에 확 밀고 차츰 잦아든다
            s += top / m.boost * 2 * max(0, 1 - boostT / m.boost) * h; boostT += h
            if boostT >= m.boost { boostT = -1 }
        } else if s != 0 {                                                  // 구르는 저항: 빠를수록 크게, 끝에는 스르르 멈춘다
            let dec = (60 * sc + m.drag * abs(s) * (air ? 0.5 : 1)) * h
            s = abs(s) <= dec ? 0 : s - (s > 0 ? dec : -dec)
        }
        let fx = cos(th), fy = sin(th)
        cx += fx * s * h; cy += fy * s * h
        keyA += s * h / (k * 0.22); run += abs(s) * h
        if run > k * 0.9, !air { run = 0; if whirT > 0.04 { whirT = 0; S.tick(Int(min(12, abs(s) / max(1, top) * 10))) } }
        // 점프대
        let sl = slope(cx, cy), along = fx * ex + fy * ey
        if air {
            cz += cvz * h; cvz -= G * h
            if cz <= 0 {
                cz = 0
                if cvz < -160 * sc { cvz = -cvz * 0.3; squash.v = -8; S.thock(); S.drum(PENTA[0] / 2, 0.5); Haptic.buzz(10); for j in 0..<6 { sparks.add(6, cx, cy, vx: cos(Double(j)) * 90, vy: sin(Double(j)) * 40, life: 0.5) } }
                else { cvz = 0; air = false; onRamp = sl.on; cz = sl.h }
            }
        } else if sl.on {
            if !onRamp, sl.h > rh * 0.35 { cx -= fx * s * h; cy -= fy * s * h; _ = bounce(-fx * (s >= 0 ? 1 : -1), -fy * (s >= 0 ? 1 : -1), 0.3) }      // 옆·뒤로는 못 오른다
            else { onRamp = true; cz = sl.h; s -= G * 0.45 * rh / rl * along * h }
        } else if onRamp {
            onRamp = false
            if sl.u > rl, s * along > 70 * sc {                              // 끝에서 붕 뜬다
                air = true; cvz = min(abs(s) * rh / rl * 1.25 + 80 * sc, G * 0.25)
                S.boing(PENTA[4], 0.6); S.drop(PENTA[8], 0.5); Haptic.buzz(8); sparks.burst(cx, cy - cz, n: 7, speed: 150); World.shared.add(1.5)
            } else if cz > 4 { air = true; cvz = 0 } else { cz = 0 }
        }
        // 벽
        let mg = k * 1.15
        if cx < mg { cx = mg; _ = bounce(1, 0, 0.22) } else if cx > W - mg { cx = W - mg; _ = bounce(-1, 0, 0.22) }
        if cy < mg + k { cy = mg + k; _ = bounce(0, 1, 0.22) } else if cy > H - mg { cy = H - mg; _ = bounce(0, -1, 0.22) }
        hits(cos(th) * s, sin(th) * s, held: false)
    }

    /// 차(앞·뒤 두 동그라미)가 종과 굴러다니는 것들을 민다
    private func hits(_ vx: Double, _ vy: Double, held: Bool) {
        let m = model, cr = k * m.hw * 1.05, off = k * (m.L - m.hw)
        for sg in [1.0, -1.0] {
            let fx = cos(th), fy = sin(th)
            var px = cx + fx * off * sg, py = cy + fy * off * sg
            if let bl = bell, cz < k * 1.2 {
                let dx = px - bl.x, dy = py - bl.y, d = max(0.01, hypot(dx, dy))
                if d < cr + rb {
                    cx += dx / d * (cr + rb - d); cy += dy / d * (cr + rb - d); px = cx + fx * off * sg; py = cy + fy * off * sg
                    let imp = held ? hypot(vx, vy) : bounce(dx / d, dy / d, 0.5)
                    if imp > 45 * sc { ring(imp) }
                }
            }
            for i in bodies.indices {
                let b = bodies[i]
                guard cz < b.z + b.h, b.z < cz + k else { continue }
                let dx = b.x - px, dy = b.y - py, d = max(0.01, hypot(dx, dy))
                guard d < cr + b.r else { continue }
                let nx = dx / d, ny = dy / d
                bodies[i].x += nx * (cr + b.r - d); bodies[i].y += ny * (cr + b.r - d)
                let rel = (vx - b.vx) * nx + (vy - b.vy) * ny
                guard rel > 0 else { continue }
                let j = 1.45 * rel / (1 / m.mass + 1 / b.m)
                bodies[i].vx += nx * j / b.m; bodies[i].vy += ny * j / b.m
                if !held { s -= j / m.mass * (nx * cos(th) + ny * sin(th)) }
                struck(i, nx, ny, j / b.m, vx, vy)
            }
        }
    }

    /// 무언가에 맞은 블록·핀: 탑이면 와르르 깨우고, 핀이면 넘어뜨린다
    private func struck(_ i: Int, _ nx: Double, _ ny: Double, _ dv: Double, _ vx: Double, _ vy: Double) {
        if bodies[i].tower >= 0 { wake(bodies[i].tower, vx, vy) }
        if bodies[i].kind == 1 {
            if bodies[i].up, dv > 28 * sc { fell(i, nx, ny) } else { bodies[i].wob = 0 }
        } else { bodies[i].vz += min(dv * 0.22, 260 * sc); bodies[i].wa += Double.random(in: -1...1) * dv / 40 }
        if sndT > 0.045, dv > 25 * sc {
            sndT = 0; S.wood(PENTA[(i * 3) % 10] * (bodies[i].kind == 1 ? 2 : 1), clamp(dv / 900, 0.15, 0.65)); Haptic.buzz(clamp(dv / 90, 3, 10))
        }
    }
    private func wake(_ t: Int, _ vx: Double, _ vy: Double) {
        var topY = 0.0, mx = 0.0, my = 0.0
        for i in bodies.indices where bodies[i].tower == t {
            let lv = bodies[i].z / max(1, bodies[i].h)
            bodies[i].tower = -1
            bodies[i].vx += vx * 0.3 + Double.random(in: -1...1) * 80 * sc * (1 + lv * 0.5); bodies[i].vy += vy * 0.3 + Double.random(in: -1...1) * 80 * sc * (1 + lv * 0.5)
            bodies[i].vz += Double.random(in: 40...170) * sc * (lv > 0 ? 1 : 0.3); bodies[i].wa = Double.random(in: -7...7)
            topY = max(topY, bodies[i].z + bodies[i].h); mx = bodies[i].x; my = bodies[i].y
        }
        towersUp.remove(t)
        sparks.burst(mx, my - topY, n: 9, speed: 190); Cheer.good(t); World.shared.add(2)
    }
    private func fell(_ i: Int, _ nx: Double, _ ny: Double) {
        bodies[i].up = false
        var a = atan2(ny, nx)
        for v in [-Double.pi / 2, Double.pi / 2] { let d = turn(a, v); if abs(d) < 0.45 { a = v + (d >= 0 ? 0.45 : -0.45) } }      // 위·아래로 곧게 눕지 않게 살짝 비스듬히
        bodies[i].a = a; bodies[i].wa = Double.random(in: -3...3); bodies[i].h = bodies[i].r * 2
        if !bodies.contains(where: { $0.kind == 1 && $0.up }) { sparks.burst(bodies[i].x, bodies[i].y - k, n: 9, speed: 190); Cheer.good(1); World.shared.add(2) }
    }
    private func ring(_ v: Double) {
        guard let b = bell, bellT > 0.12 else { return }
        bellT = 0; S.bell(PENTA[7] * 2, clamp(v / (500 * sc), 0.45, 1)); Haptic.buzz(9)
        for j in 0..<2 { sparks.add(5, b.x + Double(j) * 22 - 11, b.y - rb * 1.8, vx: Double(j) * 30 - 15, vy: -70, life: 1.1) }
        if !rung { rung = true; sparks.burst(b.x, b.y - rb, n: 9, speed: 190); World.shared.add(2) }
    }

    /// 블록과 핀이 떨어지고, 튕기고, 미끄러지고, 서로 부딪힌다
    private func roll(_ dt: Double) {
        let fixed: [(CGPoint, Double, Bool)] = [bell.map { ($0, rb, true) }, ramp.map { (CGPoint(x: $0.x + ex * rl / 2, y: $0.y + ey * rl / 2), rw * 0.52, false) }].compactMap { $0 }
        for i in bodies.indices {
            var b = bodies[i]; b.wob += dt
            if b.kind == 1, !b.up { b.tilt = min(1, b.tilt + dt * 4.5) }
            guard b.tower < 0 else { bodies[i] = b; continue }
            if b.z > 0 || b.vz != 0 {
                b.vz -= G * dt; b.z += b.vz * dt
                if b.z <= 0 {
                    b.z = 0
                    if b.vz < -120 * sc { if sndT > 0.05 { sndT = 0; S.knock(.wood, clamp(-b.vz / 900, 0.1, 0.5)) }; b.vz = -b.vz * 0.4; b.wa *= 0.6 } else { b.vz = 0 }
                }
            }
            let sp = hypot(b.vx, b.vy)
            if b.z == 0, sp > 0 {                                           // 블록은 금방 서고, 누운 핀은 데굴데굴 오래 구른다
                let f = max(0, 1 - (110 * sc + (b.kind == 1 && !b.up ? 0.9 : 2.4) * sp) * dt / sp)
                b.vx *= f; b.vy *= f; b.wa *= max(0, 1 - 3 * dt)
            }
            b.x += b.vx * dt; b.y += b.vy * dt; b.a += b.wa * dt
            let wm = b.kind == 1 ? b.r * 2.2 : b.r
            if b.x < wm { b.x = wm; b.vx = abs(b.vx) * 0.5 } else if b.x > W - wm { b.x = W - wm; b.vx = -abs(b.vx) * 0.5 }
            if b.y < k * 1.8 { b.y = k * 1.8; b.vy = abs(b.vy) * 0.5 } else if b.y > H - wm { b.y = H - wm; b.vy = -abs(b.vy) * 0.5 }
            for fx in fixed where b.z < k {
                let dx = b.x - fx.0.x, dy = b.y - fx.0.y, d = max(0.01, hypot(dx, dy))
                guard d < fx.1 + b.r else { continue }
                let nx = dx / d, ny = dy / d, vn = b.vx * nx + b.vy * ny
                b.x += nx * (fx.1 + b.r - d); b.y += ny * (fx.1 + b.r - d)
                if vn < 0 { b.vx -= 1.5 * vn * nx; b.vy -= 1.5 * vn * ny; if fx.2, -vn > 90 * sc { ring(-vn) } }
            }
            bodies[i] = b
        }
        for i in bodies.indices { for j in bodies.indices where j > i {
            let a = bodies[i], b = bodies[j]
            guard a.tower < 0 || b.tower < 0, abs(a.z - b.z) < min(a.h, b.h) * 0.9 else { continue }
            var dx = b.x - a.x, dy = b.y - a.y, d = hypot(dx, dy)
            guard d < a.r + b.r else { continue }
            if d < 0.01 { dx = cos(Double(i + j)); dy = sin(Double(i + j)); d = 1 }
            let nx = dx / d, ny = dy / d, over = a.r + b.r - d, rel = (b.vx - a.vx) * nx + (b.vy - a.vy) * ny
            if a.tower >= 0 || b.tower >= 0 {                               // 잠든 탑에 굴러온 것: 세게 오면 탑이 깨고, 살살 오면 비켜 간다
                let (st, mv, sg) = a.tower >= 0 ? (i, j, 1.0) : (j, i, -1.0)
                if rel < -90 * sc { wake(bodies[st].tower, bodies[mv].vx, bodies[mv].vy) }
                else { bodies[mv].x += nx * over * sg; bodies[mv].y += ny * over * sg; if rel < 0 { bodies[mv].vx -= rel * nx; bodies[mv].vy -= rel * ny } }
                continue
            }
            bodies[i].x -= nx * over / 2; bodies[i].y -= ny * over / 2; bodies[j].x += nx * over / 2; bodies[j].y += ny * over / 2
            guard rel < 0 else { continue }
            let imp = -1.4 * rel / (1 / a.m + 1 / b.m)
            bodies[i].vx -= nx * imp / a.m; bodies[i].vy -= ny * imp / a.m; bodies[j].vx += nx * imp / b.m; bodies[j].vy += ny * imp / b.m
            if a.kind == 1, a.up, imp / a.m > 36 * sc { fell(i, -nx, -ny) }
            if b.kind == 1, b.up, imp / b.m > 36 * sc { fell(j, nx, ny) }
            if imp / a.m > 60 * sc, sndT > 0.05 { sndT = 0; S.wood(PENTA[(i + j) % 10] * (a.kind == 1 ? 2 : 1), clamp(imp / a.m / 900, 0.12, 0.5)) }
        } }
    }

    /// (확인용) 손 없이: 남은 과녁을 겨눠 당겼다 놓기를 되풀이한다
    private func auto(_ dt: Double) {
        guard stage == 0, !clear else { autoT = 0; return }
        autoT += dt
        if grab == nil, s == 0, !air, autoT > 0.7 {
            var t = CGPoint(x: cx + ex * reach, y: cy + ey * reach)
            if let r = ramp, launches == 0 { t = CGPoint(x: r.x + ex * rl * 3, y: r.y + ey * rl * 3) }
            else if let b = bodies.first(where: { $0.tower >= 0 || ($0.kind == 1 && $0.up) }) { t = CGPoint(x: b.x, y: b.y) }
            else if let b = bell, !rung { t = b }
            let d = max(1, hypot(t.x - cx, t.y - cy))
            aim = CGVector(dx: (t.x - cx) / d, dy: (t.y - cy) / d); autoWind = clamp(pow(d * 1.25 / reach, 1 / 1.15), 0.35, 1); autoT = 0
            touch(-1, .began, CGPoint(x: cx, y: cy - cz))
        } else if grab == -1 {
            let f = N2.ease(autoT / 1.1) * autoWind * maxPull
            touch(-1, .moved, CGPoint(x: start.x - aim.dx * f, y: start.y - aim.dy * f))
            if autoT > 1.5 { touch(-1, .ended, finger); autoT = 0 }
        }
    }

    // MARK: 그림

    /// 두께가 있는 조각: 바닥 모양(p)을 th만큼 돌려 lift 높이에 h 두께로 올린다(옆면은 아래로 보인다)
    private func slab(_ g: GraphicsContext, _ p: Path, _ x: Double, _ y: Double, _ th: Double, lift: Double, h: Double, _ hex: UInt32, side: Color? = nil, sx: Double = 1, sy: Double = 1) {
        let q = p.applying(CGAffineTransform(rotationAngle: th).scaledBy(x: sx, y: sy)), n = max(1, Int(h / 2.5)), sd = side ?? shade(hex, -0.2)
        for i in 0..<n { g.fill(q.offsetBy(dx: x, dy: y - lift - h * Double(i) / Double(n)), with: .color(sd)) }
        g.fill(q.offsetBy(dx: x, dy: y - lift - h), with: .color(Color(hex: hex)))
    }
    private func box(_ x0: Double, _ x1: Double, _ hw: Double, _ rad: Double, _ u: Double) -> Path {
        Path(roundedRect: CGRect(x: x0 * u, y: -hw * u, width: (x1 - x0) * u, height: hw * 2 * u), cornerRadius: min(rad, hw) * u)
    }

    private func drawCar(_ ctx: GraphicsContext, _ T: Double) {
        let m = model, kind = car % 4, a = drawTh + (stage == 1 ? N2.ease(stageT / 1.0) * TAU : 0), fx = cos(a), fy = sin(a)
        var x = cx, y = cy, z = cz + (stage == 1 ? abs(sin(stageT * 7)) * k * 0.5 * max(0, 1 - stageT / 1.4) : 0)
        if grab != nil { x += Double.random(in: -1...1) * wind * 1.8; y += Double.random(in: -1...1) * wind * 1.8 }       // 감길수록 부르르
        else if stage == 0, idle > 4, s == 0 {                              // 가만히 두면 혼자 살짝 뒤로 갔다가 톡 나온다
            let e = (idle - 4).truncatingRemainder(dividingBy: 3), o = e < 0.5 ? -N2.ease(e / 0.5) : -(1 - N2.back((e - 0.5) / 0.3))
            x += fx * o * k * 0.7 + (e < 0.5 ? sin(T * 70) * e : 0); y += fy * o * k * 0.7
        }
        let gx = x; x -= z * lean                                           // 그림자는 바닥에 남고 차만 들린다
        let u = k * (1 + z / (k * 11)), L = m.L, hw = m.hw, sq = squash.x * 0.05 - wind * 0.05, sx = 1 + sq, sy = 1 - sq
        func S(_ p: Path, lift: Double, h: Double, _ hex: UInt32, side: Color? = nil) { slab(ctx, p, x, y - z, a, lift: lift * u, h: h * u, hex, side: side, sx: sx, sy: sy) }
        func at(_ lx: Double, _ ly: Double, _ lift: Double) -> CGPoint { CGPoint(x: x + (fx * lx * sx - fy * ly * sy) * u, y: y - z + (fy * lx * sx + fx * ly * sy) * u - lift * u) }
        ctx.fill(box(-L, L, hw, 0.45, u * max(0.5, 1 - z / (k * 9))).applying(CGAffineTransform(rotationAngle: a)).offsetBy(dx: gx + z * 0.12, dy: y + 3), with: .color(Color(hex: 0x2f3b55, opacity: 0.2)))
        for wx in [-L * 0.58, L * 0.58] { for wy in [-hw, hw] {                // 바퀴
            S(Path(roundedRect: CGRect(x: (wx - 0.42) * u, y: (wy - 0.19) * u, width: 0.84 * u, height: 0.38 * u), cornerRadius: 0.16 * u), lift: 0, h: 0.34, 0x3d4763)
        } }
        let glass = Color(hex: 0x3f6f9c), roof = 0.72
        S(box(-L, L, hw, 0.45, u), lift: 0.2, h: 0.52, m.hex)
        var keyX = -0.2, keyLift = 1.18
        switch kind {
        case 1:                                                             // 경주차: 낮은 몸, 가운데 줄, 조종석, 뒷날개
            S(box(-L + 0.5, L - 0.1, 0.17, 0.1, u), lift: roof, h: 0, 0xfbf3e2)
            S(box(-0.45, 0.4, hw * 0.6, 0.35, u), lift: roof, h: 0.28, 0xfbf3e2, side: glass)
            S(box(-L - 0.08, -L + 0.36, hw * 1.12, 0.1, u), lift: roof + 0.12, h: 0.14, 0xf5c93a)
            keyX = -0.95; keyLift = 0.86
        case 2:                                                             // 트럭: 앞에 운전석, 뒤에 나무 짐칸
            S(box(-L + 0.05, 0.2, hw * 0.94, 0.14, u), lift: roof, h: 0.4, 0xddb987); S(box(-L + 0.24, 0.02, hw * 0.74, 0.1, u), lift: roof + 0.4, h: 0, 0xb98d5c)
            S(box(0.32, L - 0.3, hw * 0.86, 0.3, u), lift: roof, h: 0.56, 0x8fd9c6, side: glass)
            keyX = 0.78; keyLift = 1.3
        case 3:                                                             // 버스: 긴 지붕과 줄지은 창
            S(box(-L + 0.16, L - 0.34, hw * 0.86, 0.36, u), lift: roof, h: 0.58, 0xfbe38a, side: glass)
            S(box(-L + 0.6, L - 0.9, 0.2, 0.1, u), lift: roof + 0.58, h: 0, 0xfbf3e2)
            keyX = 0; keyLift = 1.32
        default:
            S(box(-0.95, 0.5, hw * 0.8, 0.4, u), lift: roof, h: 0.44, 0xf5a08e, side: glass)
        }
        // 눈(전조등): 가는 쪽이나 손가락을 본다
        let cl = N2.blink(T, 1.3), lk = idle < 2.5 && s == 0 ? N2.look(CGPoint(x: x, y: y), gaze, reach: 200) : CGPoint(x: fx * 0.7, y: fy * 0.7)
        for sg in [-1.0, 1.0] { let p = at(L - 0.36, sg * hw * 0.5, roof); N2.eye(ctx, p.x, p.y, 0.22 * u, look: lk, blink: grab != nil && wind > 0.85 ? 0 : cl) }
        // 지붕 위 태엽 손잡이: 감기는 만큼, 달리는 만큼 돈다
        let kp = at(keyX, 0, keyLift), kc = cos(keyA), ks = sin(keyA), kr = 0.3 * u
        ctx.fill(ellipsePath(kp.x, kp.y + 0.2 * u, 0.13 * u, 0.1 * u), with: .color(Color(hex: 0x8a6a1e)))
        ctx.stroke(Path { p in p.move(to: CGPoint(x: kp.x, y: kp.y + 0.2 * u)); p.addLine(to: kp) }, with: .color(Color(hex: 0xb98a22)), lineWidth: 0.12 * u)
        for (dy, c) in [(0.07 * u, Color(hex: 0xb98a22)), (0.0, Color(hex: 0xf7d354))] {
            for sg in [-1.0, 1.0] { ctx.stroke(ellipsePath(kp.x + kc * kr * sg, kp.y + ks * kr * sg * 0.75 + dy, kr * 0.62, kr * 0.5), with: .color(c), lineWidth: 0.13 * u) }
        }
    }

    private func drawBody(_ ctx: GraphicsContext, _ b: Body, _ T: Double) {
        if b.kind == 0, b.tower < 0 || b.z == 0 { N2.shadow(ctx, b.x + b.z * 0.1, b.y + 2, b.r * (b.kind == 1 && b.up ? 1.0 : 1.15) * max(0.5, 1 - b.z / 200), 0.13) }
        if b.kind == 0 {
            let side = b.r / 0.52, wb = N2.wob(b.wob, 0.4, 26) * 0.08
            slab(ctx, Path(roundedRect: CGRect(x: -side / 2, y: -side / 2, width: side, height: side), cornerRadius: side * 0.16), b.x, b.y - b.z, b.a + wb, lift: 0, h: b.h, b.hex)
            ctx.fill(ellipsePath(b.x, b.y - b.z - b.h, side * 0.2, side * 0.2), with: .color(.white.opacity(0.35)))
            return
        }
        // 볼링 핀: 서 있는 핀은 위에서 내려다본 꼴(몸통이 짧게 줄고 둥근 머리가 몸통 위에 얹히며 발밑에 짙은 접지 그림자),
        // 누운 핀은 바닥에 길게 뻗은 옆모습 + 몸 전체 길이의 긴 그림자 + 납작한 밑바닥 원이 보인다. 어느 쪽으로 누워도 서 있는 핀과 생김새가 다르다.
        let t = N2.ease(b.tilt), ang = -.pi / 2 + turn(b.a, -.pi / 2) * t + N2.wob(b.wob, 0.5, 24) * 0.25 * (1 - t)
        let f = 0.58 + 0.42 * t, ox = b.x - cos(ang) * b.r * 1.6 * t, oy = b.y - b.z - sin(ang) * b.r * 1.6 * t
        let cream = Color(hex: 0xfdf8ee), under = Color(hex: 0xc9c2b4), band = Color(hex: b.hex)
        func shape(_ dx: Double, _ dy: Double, _ c: Color) -> Pen {
            let p = ctx.pen(ox + dx, oy + dy, k: b.r).turned(0, 0, ang)
            p.e(1.25 * f, 0, 1.4 * f, 0.98, c); p.r(1.9 * f, -0.42, 1.0 * f, 0.84, 0.3 * f, c); p.e(3.0 * f, 0, 0.62, 0.6, c)
            return p
        }
        if t < 1 { ctx.fill(ellipsePath(b.x + b.z * 0.1, b.y + b.r * 0.12, b.r * 1.12, b.r * 0.5), with: .color(Color(hex: 0x2f3b55, opacity: 0.24 * (1 - t)))) }
        if t > 0 { _ = shape(b.r * 0.28 + b.z * 0.1, b.r * 0.5 + b.z, Color(hex: 0x2f3b55, opacity: 0.15 * t)) }
        _ = shape(0, b.r * 0.22, under)
        let p = shape(0, 0, cream)
        p.r(2.02 * f, -0.44, 0.22, 0.88, 0.08, band); p.r(2.02 * f + 0.34, -0.42, 0.14, 0.84, 0.06, band)
        if t > 0.5 {                                                        // 누우면 보이는 밑바닥
            p.e(0.02, 0, 0.3, 0.74, Color(hex: 0xd9cfba, opacity: t)); p.e(0.02, 0, 0.17, 0.48, Color(hex: 0xbfb49c, opacity: t)); p.e(1.2, -0.42, 0.62, 0.17, .white)
        } else {                                                            // 서 있으면 보이는 정수리 빛
            p.e(3.0 * f + 0.12, -0.14, 0.22, 0.2, .white); p.e(1.25 * f + 0.2, -0.36, 0.3, 0.2, .white)
        }
    }

    /// 세로 화면에서는 높이를 위로만 올리면 점프대의 옆면이 다 가려지므로, 높을수록 왼쪽으로도 살짝 민다(오른쪽 옆면이 쐐기로 보인다). 차도 같은 만큼 밀린다.
    private var lean: Double { wide ? 0 : 0.6 }
    private func drawRamp(_ ctx: GraphicsContext, _ r: CGPoint) {
        let nx = -ey, ny = ex
        func pt(_ u: Double, _ w: Double, _ h: Double = 0) -> CGPoint { CGPoint(x: r.x + ex * u + nx * w - h * lean, y: r.y + ey * u + ny * w - h) }
        func poly(_ ps: [CGPoint], _ hex: UInt32, _ o: Double = 1) { var p = Path(); p.addLines(ps); p.closeSubpath(); ctx.fill(p, with: .color(Color(hex: hex, opacity: o))) }
        func hh(_ u: Double) -> Double { rh * u / rl }
        let hw = rw / 2, A = pt(0, -hw), B = pt(0, hw), C = pt(rl, hw), D = pt(rl, -hw), Cr = pt(rl, hw, rh), Dr = pt(rl, -hw, rh)
        let sh = CGPoint(x: rh * 1.0, y: rh * 0.3)
        poly([A, B, CGPoint(x: C.x + sh.x, y: C.y + sh.y), CGPoint(x: D.x + sh.x, y: D.y + sh.y), D], 0x2f3b55, 0.17)       // 높은 쪽일수록 길게 떨어지는 그림자
        poly([A, B, C, D], 0xa9783f); poly([D, C, Cr, Dr], 0xb98a52); poly([A, D, Dr], 0xb98a52)
        poly([B, C, Cr], 0xb07d44)                                           // 보이는 옆면(쐐기): 받침 기둥 두 줄
        for q in [0.5, 0.82] {
            ctx.stroke(Path { p in p.move(to: pt(rl * q, hw)); p.addLine(to: pt(rl * q, hw, hh(rl * q))) }, with: .color(Color(hex: 0x7e5527)), style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
        }
        ctx.stroke(Path { p in p.move(to: C); p.addLine(to: Cr) }, with: .color(Color(hex: 0x7e5527)), style: StrokeStyle(lineWidth: 3, lineCap: .round))
        var top = Path(); top.addLines([A, B, Cr, Dr]); top.closeSubpath()
        ctx.fill(top, with: .linearGradient(Gradient(colors: [Color(hex: 0xd3b27c), Color(hex: 0xfff8e6)]), startPoint: CGPoint(x: (A.x + B.x) / 2, y: (A.y + B.y) / 2), endPoint: CGPoint(x: (Cr.x + Dr.x) / 2, y: (Cr.y + Dr.y) / 2)))
        for i in 0..<3 {                                                    // 올라가는 쪽을 가리키는 화살 무늬
            let u0 = rl * (0.14 + Double(i) * 0.25)
            var c = Path(); c.addLines([pt(u0, -hw * 0.55, hh(u0)), pt(u0 + rl * 0.14, 0, hh(u0 + rl * 0.14)), pt(u0, hw * 0.55, hh(u0))])
            ctx.stroke(c, with: .color(Color(hex: i == 2 ? 0xe8604a : 0xf28a3a)), style: StrokeStyle(lineWidth: k * 0.26, lineCap: .round, lineJoin: .round))
        }
        // 높은 끝의 턱: 주홍 띠와 그 아래 두께
        let l0 = rl * 0.9, lip = k * 0.2
        poly([pt(l0, -hw, hh(l0)), pt(l0, hw, hh(l0)), Cr, Dr], 0xb9483a)
        poly([pt(l0, -hw, hh(l0) + lip), pt(l0, hw, hh(l0) + lip), pt(rl, hw, rh + lip), pt(rl, -hw, rh + lip)], 0xe8604a)
        ctx.stroke(Path { p in p.move(to: pt(rl, -hw, rh + lip)); p.addLine(to: pt(rl, hw, rh + lip)) }, with: .color(.white.opacity(0.75)), style: StrokeStyle(lineWidth: 3, lineCap: .round))
        ctx.stroke(Path { p in p.move(to: A); p.addLine(to: B) }, with: .color(Color(hex: 0xa9783f)), style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
    }

    private func drawBell(_ ctx: GraphicsContext, _ b: CGPoint, _ T: Double) {
        let r = rb, wb = N2.wob(bellT, 0.7, 34) * r * 0.14
        if bellT < 0.7 { for j in 0..<2 { let e = clamp(bellT / 0.7 - Double(j) * 0.25, 0, 1); ctx.stroke(ellipsePath(b.x, b.y - r * 0.4, r * (1 + e * 1.8), r * (1 + e * 1.8) * 0.8), with: .color(Color(hex: 0xf5c93a, opacity: (1 - e) * 0.8)), lineWidth: 3) } }
        else if !rung { N2.glow(ctx, b.x, b.y - r * 0.5, r * 1.9, T, Color(hex: 0xfff2b0)) }
        N2.shadow(ctx, b.x, b.y + r * 0.2, r * 1.25)
        ctx.fill(ellipsePath(b.x, b.y + r * 0.14, r * 1.08, r * 0.52), with: .color(Color(hex: 0x3d4763))); ctx.fill(ellipsePath(b.x, b.y, r * 1.08, r * 0.52), with: .color(Color(hex: 0x5d6b82)))
        ctx.fill(ellipsePath(b.x + wb, b.y - r * 0.12, r * 0.94, r * 0.44), with: .color(Color(hex: 0xc9982a)))
        var dome = Path(); dome.addArc(center: CGPoint(x: b.x + wb, y: b.y - r * 0.2), radius: r * 0.92, startAngle: .radians(.pi), endAngle: .radians(0), clockwise: false); dome.closeSubpath()
        ctx.fill(dome, with: .color(Color(hex: 0xf5c93a))); ctx.fill(ellipsePath(b.x + wb, b.y - r * 0.2, r * 0.92, r * 0.34), with: .color(Color(hex: 0xf5c93a)))
        ctx.fill(ellipsePath(b.x + wb - r * 0.36, b.y - r * 0.72, r * 0.2, r * 0.3, 0.6), with: .color(.white.opacity(0.6)))
        let press = bellT < 0.15 ? r * 0.12 : 0
        ctx.fill(Path(roundedRect: CGRect(x: b.x + wb - r * 0.09, y: b.y - r * 1.36 + press, width: r * 0.18, height: r * 0.3), cornerRadius: 2), with: .color(Color(hex: 0x5d6b82)))
        ctx.fill(ellipsePath(b.x + wb, b.y - r * 1.4 + press, r * 0.24, r * 0.15), with: .color(Color(hex: 0xe8604a)))
    }

    func draw(_ base: GraphicsContext) {
        guard W > 0 else { return }
        let T = clock.T, m = model
        Backdrops.plain(base, W, H, [0xdcebf2, 0xe8e6f4, 0xe1efe0, 0xf6ead6][course % 4])
        let ctx = rolls.on(base, 0)                                         // 놀이판 위의 것은 모두 한 붓으로
        let pop = stage == 2 ? 1 - N2.ease(stageT / 0.35) : stage == 3 ? N2.back(stageT / 0.6) : 1
        func popped(_ x: Double, _ y: Double) -> GraphicsContext { var g = ctx; if pop != 1 { g.translateBy(x: x, y: y); g.scaleBy(x: max(0.01, pop), y: max(0.01, pop)); g.translateBy(x: -x, y: -y) }; return g }
        let fx = cos(drawTh), fy = sin(drawTh)
        if grab != nil, wind > 0.07 {                                       // 당긴 만큼 길어지는 점선: 여기까지 달려요
            let far = reach * pow(wind, 1.15), gap = k * 0.95, n = Int(far / gap)
            for i in 1...max(1, n) {
                let d = k * m.L + Double(i) * gap, x = cx + fx * d, y = cy + fy * d
                guard x > 8, x < W - 8, y > 8, y < H - 8, d < far + k * m.L else { break }
                let last = i == n, r = last ? k * 0.3 : k * 0.13
                ctx.fill(ellipsePath(x, y, r, r), with: .color(.white.opacity(last ? 0.95 : 0.8)))
            }
        } else if abs(s) > 260 * sc, !air {                                  // 쌩 달릴 때 뒤로 날리는 바람 줄
            let len = min(k * 3, abs(s) * 0.07), sg = s > 0 ? 1.0 : -1.0
            for w in [-0.62, 0.0, 0.62] {
                let x0 = cx - fx * sg * k * (m.L + 0.2) - fy * w * k, y0 = cy - fy * sg * k * (m.L + 0.2) + fx * w * k - cz
                ctx.stroke(Path { p in p.move(to: CGPoint(x: x0, y: y0)); p.addLine(to: CGPoint(x: x0 - fx * sg * len * (w == 0 ? 1 : 0.6), y: y0 - fy * sg * len * (w == 0 ? 1 : 0.6))) }, with: .color(.white.opacity(0.75)), style: StrokeStyle(lineWidth: 3.5, lineCap: .round))
            }
        }
        if stage == 0, grab == nil, s == 0, idle > 4 { N2.glow(ctx, cx, cy - k * 0.4, k * 3, T) }
        var items: [(key: Double, f: () -> Void)] = []
        if let r = ramp { items.append((min(r.y, r.y + ey * rl) - rw / 2 - 1, { [self] in drawRamp(popped(r.x + ex * rl / 2, r.y + ey * rl / 2), r) })) }
        if let b = bell { items.append((b.y, { [self] in drawBell(popped(b.x, b.y), b, T) })) }
        for b in bodies { items.append((b.y + b.z * 1.2, { [self] in drawBody(popped(b.x, b.y - b.z), b, T) })) }
        items.append((cy + (air || onRamp || stage == 1 ? 10000 : 0), { [self] in drawCar(popped(cx, cy), T) }))
        for it in items.sorted(by: { $0.key < $1.key }) { it.f() }
        sparks.draw(base)
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        gaze = p; idle = 0
        switch phase {
        case .began:
            if grab == nil, stage == 0 || stage == 3, !air, hypot(p.x - cx, p.y - (cy - cz - k * 0.4)) < max(48, k * model.L * 1.15) {
                grab = id; start = p; finger = p; anchor = CGPoint(x: cx, y: cy); s = 0; boostT = -1; notch = 0; note = 0; wind = 0
                squash.v = -4; S.click(false); Haptic.buzz(5)
            } else if let b = bell, hypot(p.x - b.x, p.y - (b.y - rb * 0.5)) < max(44, rb * 1.5) { ring(400 * sc) }      // 종은 눌러도 땡
            else if let i = bodies.indices.min(by: { hypot(bodies[$0].x - p.x, bodies[$0].y - bodies[$0].z - p.y) < hypot(bodies[$1].x - p.x, bodies[$1].y - bodies[$1].z - p.y) }),
                    hypot(bodies[i].x - p.x, bodies[i].y - bodies[i].z - bodies[i].h / 2 - p.y) < max(36, bodies[i].r * 1.7) {      // 블록·핀을 톡: 까딱하거나 통 튄다
                if bodies[i].tower >= 0 || bodies[i].up && bodies[i].kind == 1 { let t = bodies[i].tower; for j in bodies.indices where j == i || (t >= 0 && bodies[j].tower == t) { bodies[j].wob = 0 } }
                else { bodies[i].vz += 300 * sc; bodies[i].wa += Double.random(in: -5...5) }
                S.wood(PENTA[(i * 3) % 10] * (bodies[i].kind == 1 ? 2 : 1), 0.4); Haptic.buzz(4)
            } else { S.tick(Int.random(in: 0...4)); Haptic.buzz(3); sparks.add(0, p.x, p.y, vy: -130, life: 0.6, c: [Color.coral, .mustard, .sky].randomElement()!) }
        case .moved: if grab == id { finger = p }
        case .ended: if grab == id { finger = p; release() }
        }
    }
}

extension Play {
    static let pullback = Play(id: "pullback", name: "태엽 자동차", hint: "뒤로 당겼다 놓으면 쌩 달려요.", make: { PullbackPlay() }) { g, t in
        // 천천히 뒤로 끌렸다가(부르르) 쌩 튀어 나가는 꼬마 차. 지붕의 태엽 손잡이가 돈다
        let c = t.truncatingRemainder(dividingBy: 2.6), back = c < 1.5 ? N2.ease(c / 1.5) : 1 - N2.back((c - 1.5) / 0.3)
        let x = 60 - back * 22 + (c > 0.8 && c < 1.5 ? sin(t * 60) * 0.7 : 0), zoom = c >= 1.5 && c < 1.95
        g.fill(ellipsePath(x, 86, 30, 4.5), with: .color(.black.opacity(0.15)))
        if zoom { for (j, y) in [58.0, 68, 78].enumerated() { g.fill(Path(roundedRect: CGRect(x: x - 46 - Double(j % 2) * 8, y: y, width: 14, height: 3), cornerRadius: 1.5), with: .color(.white.opacity(0.9))) } }
        let p = g.pen(x, 86, k: 24), spin = (60 - back * 22) / 7
        p.dome(-0.12, -0.92, 0.72, 0.62, .coral); p.dome(-0.12, -0.94, 0.52, 0.44, Color(hex: 0xcfeaf7)); p.r(-0.17, -1.4, 0.1, 0.5, 0, .coral)
        p.r(-1.2, -1.0, 2.4, 0.66, 0.3, .coral); p.r(-1.2, -0.52, 2.4, 0.18, 0.09, Color(hex: 0xb9483a))
        p.e(0.98, -0.74, 0.13, 0.13, .mustard); p.e(0.94, -0.76, 0.05, 0.05, .white)
        for wx in [-0.66, 0.66] {
            p.e(wx, -0.3, 0.33, 0.33, .ink); p.e(wx, -0.3, 0.15, 0.15, .cream)
            p.turned(wx, -0.3, spin).r(-0.26, -0.035, 0.52, 0.07, 0.03, .cream)
        }
        let kc = cos(t * 5 * (zoom ? 3 : 1))                              // 태엽 손잡이(옆에서 보면 넓어졌다 좁아졌다)
        p.r(-0.16, -1.86, 0.08, 0.34, 0.03, Color(hex: 0xb98a22))
        for sg in [-1.0, 1.0] { g.stroke(ellipsePath(x + (-0.12 + sg * 0.2 * kc) * 24, 86 - 1.98 * 24, max(1.2, 0.2 * abs(kc) * 24), 0.19 * 24), with: .color(.mustard), lineWidth: 2.6) }
    }
}
