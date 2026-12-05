import SwiftUI
import UIKit
import CoreMotion

/// 7. 흔들 구슬판 — 중력. 기기를 기울이면 진짜로 낮은 쪽으로 구슬이 굴러간다.
/// 다 같이 굴러가지만, 부딪히면 무거운 구슬이 가벼운 구슬을 밀어낸다.
final class TiltModel: ObservableObject, ToyModel {
    private struct Ball {
        let mat: Material, rk: Double
        var x = 0.0, y = 0.0, vx = 0.0, vy = 0.0, last = 0.0, rot = 0.0
        var grab: CGPoint?
        var mass: Double { mat.density * rk * rk * rk }
    }

    private var balls: [Ball] = [
        (Material.cork, 1.25), (.cork, 0.9), (.wood, 1.0), (.wood, 1.3), (.wood, 0.8), (.stone, 0.9), (.iron, 0.75), (.iron, 1.0),
    ].map { Ball(mat: $0.0, rk: $0.1) }
    private var grabs: [Int: Int] = [:]
    private var W = 0.0, H = 0.0, u = 30.0
    private var lastDate: Date?
    private let motion = CMMotionManager()
    private var orientation = UIInterfaceOrientation.portrait
    private var frame = 0
    private(set) var gx = 0.0, gy = 0.5
    private let G = 3200.0
    private var form = OtForm.tall
    private var inner = CGRect.zero          // 구슬이 굴러다니는 판 안쪽
    private var T = 0.0, shake = 0.0
    private var pal = QeFriend(.bunny, tint: .coral, scarf: true), pal2 = QeFriend(.bear, tint: .sky, scarf: true)
    private var sparks = Sparks()
    private var wallY: Double { form == .pad ? H * 0.2 : (form == .tall ? H * 0.2 : H * 0.22) }
    private var palK: Double { form == .pad ? 54 : (form == .tall ? 38 : 30) }
    private var palX: Double { form == .pad ? W * 0.38 : W * 0.5 }

    func start() {
        guard motion.isDeviceMotionAvailable, !motion.isDeviceMotionActive else { return }
        motion.deviceMotionUpdateInterval = 1 / 60
        motion.startDeviceMotionUpdates()
    }
    func stop() { motion.stopDeviceMotionUpdates() }

    private func r(_ i: Int) -> Double { u * balls[i].rk }

    private func layout(_ size: CGSize) {
        let w = Double(size.width), h = Double(size.height)
        guard w > 0, h > 0, w != W || h != H else { return }
        let first = W == 0, kx = first ? 1 : w / W, ky = first ? 1 : h / H
        W = w; H = h; form = Ot.form(W, H); u = clamp(min(W, H) * 0.082, 28, 54)
        // 쟁반: 전화에서는 화면 가득, 아이패드에서는 손에 맞게 묶어 탁자 가운데에
        switch form {
        case .tall: inner = CGRect(x: 18, y: wallY + 34, width: W - 36, height: H - wallY - 52)
        case .wide: inner = CGRect(x: 18, y: wallY + 30, width: W - 36, height: H - wallY - 46)
        case .pad: let iw = min(W - 150, 800), ih = min(H * 0.62, 820); inner = CGRect(x: (W - iw) / 2, y: H * 0.6 - ih / 2, width: iw, height: ih)
        }
        if first, form == .pad { for (m, k) in [(Material.cork, 1.0), (.wood, 1.1), (.stone, 1.1)] { balls.append(Ball(mat: m, rk: k)) } }
        for i in balls.indices {
            if first {
                balls[i].x = inner.minX + inner.width * (0.2 + 0.2 * Double(i % 4)); balls[i].y = inner.minY + inner.height * (0.3 + 0.2 * Double(i / 4))
            } else { balls[i].x *= kx; balls[i].y *= ky }
        }
    }

    /// 기기가 느끼는 중력을 화면 방향에 맞춰 돌린다
    private func readGravity() {
        frame += 1
        if frame % 30 == 1, let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene { orientation = scene.interfaceOrientation }
        guard let m = motion.deviceMotion else { gx = 0; gy = 0.5; return }   // 센서가 없으면(시뮬레이터) 아래로
        let ax = m.gravity.x + m.userAcceleration.x * 1.5, ay = m.gravity.y + m.userAcceleration.y * 1.5
        switch orientation {
        case .landscapeRight: gx = -ay; gy = -ax
        case .landscapeLeft: gx = ay; gy = ax
        case .portraitUpsideDown: gx = -ax; gy = ay
        default: gx = ax; gy = -ay
        }
    }

    private func clack(_ i: Int, _ strength: Double) {
        let now = CACurrentMediaTime()
        guard strength > 0.04, now - balls[i].last > 0.07 else { return }
        balls[i].last = now
        S.knock(balls[i].mat, strength)
    }

    func tick(_ date: Date, _ size: CGSize) {
        layout(size)
        let dt = min(lastDate.map { date.timeIntervalSince($0) } ?? 1 / 60, 1 / 30)
        lastDate = date
        guard dt > 0, W > 0 else { return }
        readGravity()
        T += dt; pal.tick(dt); pal2.tick(dt); sparks.tick(dt); shake = max(0, shake - dt * 2)
        step(dt * 0.5); step(dt * 0.5)
        // 친구는 가장 빨리 구르는 구슬을 눈으로 쫓는다
        if let b = balls.max(by: { hypot($0.vx, $0.vy) < hypot($1.vx, $1.vy) }), hypot(b.vx, b.vy) > 60 {
            pal.watch(b.x, b.y, from: palX, wallY, k: palK); pal2.watch(b.x, b.y, from: W * 0.64, wallY, k: palK)
        }
    }

    private func step(_ dt: Double) {
        for i in balls.indices {
            var b = balls[i]
            let r = r(i), m = b.mass
            if let g = b.grab {
                // 무거운 구슬은 손가락을 굼뜨게 따라온다
                let k = clamp(20 / sqrt(m + 0.15), 5, 30)
                b.vx = clamp((Double(g.x) - b.x) * k, -4000, 4000); b.vy = clamp((Double(g.y) - b.y) * k, -4000, 4000)
            } else {
                // 중력이 주는 가속도는 무게와 상관없이 같다
                b.vx += gx * G * dt; b.vy += gy * G * dt
                let f = pow(0.5, dt); b.vx *= f; b.vy *= f
            }
            b.x += b.vx * dt; b.y += b.vy * dt
            b.rot += (b.vx - b.vy * 0.4) * dt / r
            var bump = 0.0
            if b.x - r < inner.minX { b.x = inner.minX + r; if b.vx < 0 { bump = max(bump, -b.vx); b.vx *= -0.4 } }
            if b.x + r > inner.maxX { b.x = inner.maxX - r; if b.vx > 0 { bump = max(bump, b.vx); b.vx *= -0.4 } }
            if b.y - r < inner.minY { b.y = inner.minY + r; if b.vy < 0 { bump = max(bump, -b.vy); b.vy *= -0.4 } }
            if b.y + r > inner.maxY { b.y = inner.maxY - r; if b.vy > 0 { bump = max(bump, b.vy); b.vy *= -0.4 } }
            balls[i] = b
            if bump > 140 {
                shake += bump * sqrt(m) / 1400
                if bump * sqrt(m) > 1300 { pal.gasp(); pal2.gasp(); for k in 0..<3 { sparks.add(0, b.x, b.y, vx: Double(k - 1) * 120, vy: -160, life: 0.5, c: .white, size: 0.7) } }
                if shake > 5 { shake = 0; pal.cheer(); pal2.cheer() }
                clack(i, bump * sqrt(m) / 2600)
                if bump * m > 900 { Haptic.buzz(m > 1.5 ? 10 : 5) }
            }
        }
        for i in balls.indices {
            for j in (i + 1)..<balls.count {
                var a = balls[i], b = balls[j]
                let dx = b.x - a.x, dy = b.y - a.y, dist = max(hypot(dx, dy), 0.01), o = r(i) + r(j) - dist
                if o <= 0 { continue }
                let nx = dx / dist, ny = dy / dist
                let ia = a.grab != nil ? 0 : 1 / a.mass, ib = b.grab != nil ? 0 : 1 / b.mass
                guard ia + ib > 0 else { continue }
                // 겹친 만큼 밀어내되, 가벼운 쪽이 더 많이 밀린다
                a.x -= nx * o * ia / (ia + ib); a.y -= ny * o * ia / (ia + ib)
                b.x += nx * o * ib / (ia + ib); b.y += ny * o * ib / (ia + ib)
                let rel = (b.vx - a.vx) * nx + (b.vy - a.vy) * ny
                if rel < 0 {
                    let jmp = -(1 + 0.5) * rel / (ia + ib)
                    a.vx -= jmp * ia * nx; a.vy -= jmp * ia * ny
                    b.vx += jmp * ib * nx; b.vy += jmp * ib * ny
                    balls[i] = a; balls[j] = b
                    if -rel > 110 { clack(i, jmp / 1800); clack(j, jmp / 1800) }
                } else { balls[i] = a; balls[j] = b }
            }
        }
    }

    func draw(_ ctx: GraphicsContext) {
        guard W > 0 else { return }
        // 벽과 탁자 건너편의 친구
        Ot.wall(ctx, W, H, 0xfbe3d6, to: wallY, kind: 0, step: 60)
        switch form {
        case .tall: Qb.picture(ctx, CGRect(x: W * 0.07, y: H * 0.085, width: W * 0.2, height: W * 0.17), 3, T: T); Qb.picture(ctx, CGRect(x: W * 0.74, y: H * 0.08, width: W * 0.18, height: W * 0.19), 2, T: T)
        case .wide: Qb.picture(ctx, CGRect(x: W * 0.2, y: H * 0.02, width: 76, height: 58), 3, T: T); Qb.picture(ctx, CGRect(x: W * 0.72, y: H * 0.02, width: 60, height: 62), 2, T: T)
        case .pad:
            Qb.window(ctx, CGRect(x: W * 0.5 - 120, y: H * 0.045, width: 240, height: H * 0.125), T: T, curtain: Qb.plum)
            Qb.picture(ctx, CGRect(x: W * 0.07, y: H * 0.06, width: 130, height: 108), 3, T: T); Qb.picture(ctx, CGRect(x: W * 0.81, y: H * 0.055, width: 116, height: 120), 2, T: T)
        }
        pal.draw(ctx, palX, wallY + palK * 0.55, k: palK, armL: 0.6, armR: 0.6, shadow: false, feet: false)
        if form == .pad { pal2.draw(ctx, W * 0.64, wallY + palK * 0.55, k: palK * 0.94, armL: 0.6, armR: 0.6, shadow: false, feet: false) }
        // 탁자보(체크무늬)
        ctx.fill(Path(CGRect(x: -BLEED, y: wallY, width: W + BLEED * 2, height: H + BLEED - wallY)), with: .color(Qb.c(0xbfe0e6)))
        var stripes = Path(), q = -BLEED
        while q < max(W, H) + BLEED { stripes.addRect(CGRect(x: q, y: wallY, width: 30, height: H + BLEED)); stripes.addRect(CGRect(x: -BLEED, y: wallY + q + BLEED, width: W + BLEED * 2, height: 30)); q += 60 }
        var cloth = ctx
        cloth.clip(to: Path(CGRect(x: -BLEED, y: wallY, width: W + BLEED * 2, height: H + BLEED - wallY)))
        cloth.fill(stripes, with: .color(.white.opacity(0.22)))
        ctx.fill(Path(CGRect(x: -BLEED, y: wallY, width: W + BLEED * 2, height: 6)), with: .color(.white.opacity(0.6)))
        ctx.fill(Path(CGRect(x: -BLEED, y: wallY + 6, width: W + BLEED * 2, height: 14)), with: .linearGradient(
            Gradient(colors: [Qb.c(0x3a2640, 0.1), Qb.c(0x3a2640, 0)]), startPoint: CGPoint(x: 0, y: wallY + 6), endPoint: CGPoint(x: 0, y: wallY + 20)))
        // 쟁반: 호두나무 틀 안에 단풍나무 판
        let frame = inner.insetBy(dx: -15, dy: -15)
        ctx.fill(Path(roundedRect: frame.offsetBy(dx: 0, dy: 9), cornerRadius: 30), with: .color(Qb.c(0x3a2640, 0.18)))
        ctx.fill(Path(roundedRect: frame.offsetBy(dx: 0, dy: 5), cornerRadius: 30), with: .color(Qb.dark(Qb.walnut, 0.3)))
        Qb.solid(ctx, Path(roundedRect: frame, cornerRadius: 30), Qb.walnut, shade: 0.5)
        let floor = Path(roundedRect: inner, cornerRadius: 18)
        ctx.fill(floor, with: .color(Qb.c(0xf3dfbd)))
        var bd = ctx
        bd.clip(to: floor)
        for j in 0..<Int(inner.height / 54) + 1 {                 // 나뭇결
            let y = inner.minY + 30 + Double(j) * 54
            var p = Path()
            p.move(to: CGPoint(x: inner.minX, y: y)); p.addQuadCurve(to: CGPoint(x: inner.maxX, y: y + 6), control: CGPoint(x: inner.midX, y: y + (j % 2 == 0 ? -12 : 12)))
            bd.stroke(p, with: .color(Qb.c(0xb9804a, 0.13)), lineWidth: 3)
        }
        // 판에 칠해 둔 과녁과 별(구슬을 모아 보고 싶어지는 자리)
        let s = min(inner.width, inner.height), tx = inner.midX, ty = inner.minY + inner.height * 0.42
        for (k, h, o) in [(0.36, Qb.mustard, 0.22), (0.25, 0xfffaf0, 0.7), (0.14, Qb.coral, 0.3)] { bd.fill(ellipsePath(tx, ty, s * k, s * k), with: .color(Qb.c(h, o))) }
        bd.pen(inner.minX + inner.width * 0.2, inner.maxY - s * 0.2, k: s * 0.1).star(0, 0, 1, Qb.c(Qb.mustard, 0.3), 0.2)
        bd.pen(inner.maxX - inner.width * 0.2, inner.maxY - s * 0.16, k: s * 0.07).star(0, 0, 1, Qb.c(Qb.sage, 0.35), -0.3)
        bd.stroke(Path(roundedRect: inner.insetBy(dx: -3, dy: -3), cornerRadius: 20), with: .color(Qb.c(0x3a2640, 0.2)), lineWidth: 14)   // 틀이 판에 드리운 그늘
        for (i, b) in balls.enumerated() {
            let r = r(i)
            ctx.fill(ellipsePath(b.x + gx * 8 + 2, b.y + gy * 8 + 5, r, r), with: .color(Qb.c(0x3a2640, 0.2)))
        }
        for (i, b) in balls.enumerated() { Ot.thing(ctx, b.mat, round: true, x: b.x, y: b.y, half: r(i) * (b.grab != nil ? 1.08 : 1), angle: b.rot) }
        sparks.draw(ctx)
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        switch phase {
        case .began:
            var hit: Int?
            for i in balls.indices where balls[i].grab == nil && hypot(Double(p.x) - balls[i].x, Double(p.y) - balls[i].y) < max(r(i) * 1.3, 28) { hit = i }
            guard let i = hit else {
                if hypot(Double(p.x) - palX, Double(p.y) - (wallY - palK * 0.9)) < palK * 1.6 { pal.cheer(); S.boing(PENTA[6], 0.4); Haptic.buzz(5) }
                else if inner.contains(p) { S.knock(.wood, 0.1); pal.watch(Double(p.x), Double(p.y), from: palX, wallY, k: palK) }
                return
            }
            balls[i].grab = p; grabs[id] = i
            S.knock(balls[i].mat, 0.12); Haptic.buzz(balls[i].mass > 1.5 ? 10 : 4)
        case .moved:
            if let i = grabs[id] { balls[i].grab = p }
        case .ended:
            if let i = grabs.removeValue(forKey: id) { balls[i].grab = nil }
        }
    }
}

struct TiltToy: View {
    let model: TiltModel

    var body: some View {
        ToyCanvas(model: model)
            .background(Color(hex: 0xbfe0e6))
            .onAppear { model.start() }
            .onDisappear { model.stop() }
            .accessibilityElement()
            .accessibilityLabel("흔들 구슬판. 기기를 기울여 구슬을 굴려 보세요.")
    }
}
