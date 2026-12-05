import SwiftUI
import UIKit
import CoreMotion

/// 7. 흔들 구슬판 — 중력. 기기를 기울이면 진짜로 낮은 쪽으로 구슬이 굴러간다.
/// 다 같이 굴러가지만, 부딪히면 무거운 구슬이 가벼운 구슬을 밀어낸다.
final class TiltModel: ObservableObject, ToyModel {
    private struct Ball {
        let mat: Material, rk: Double
        var x = 0.0, y = 0.0, vx = 0.0, vy = 0.0, last = 0.0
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
    private let rim = 14.0, G = 3200.0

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
        W = w; H = h; u = clamp(min(W, H) * 0.075, 24, 54)
        for i in balls.indices {
            if first {
                balls[i].x = W * (0.2 + 0.2 * Double(i % 4)); balls[i].y = H * (0.35 + 0.25 * Double(i / 4))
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
        step(dt * 0.5); step(dt * 0.5)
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
            var bump = 0.0
            if b.x - r < rim { b.x = rim + r; if b.vx < 0 { bump = max(bump, -b.vx); b.vx *= -0.4 } }
            if b.x + r > W - rim { b.x = W - rim - r; if b.vx > 0 { bump = max(bump, b.vx); b.vx *= -0.4 } }
            if b.y - r < rim { b.y = rim + r; if b.vy < 0 { bump = max(bump, -b.vy); b.vy *= -0.4 } }
            if b.y + r > H - rim { b.y = H - rim - r; if b.vy > 0 { bump = max(bump, b.vy); b.vy *= -0.4 } }
            balls[i] = b
            if bump > 140 {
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
        for (i, b) in balls.enumerated() {
            let r = r(i)
            ctx.fill(ellipsePath(b.x + gx * 6 + 2, b.y + gy * 6 + 4, r, r), with: .color(Color(hex: 0x4a2d12, opacity: 0.22)))
        }
        for (i, b) in balls.enumerated() { drawThing(ctx, b.mat, round: true, x: b.x, y: b.y, half: r(i)) }
    }

    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint) {
        switch phase {
        case .began:
            var hit: Int?
            for i in balls.indices where balls[i].grab == nil && hypot(Double(p.x) - balls[i].x, Double(p.y) - balls[i].y) < max(r(i) * 1.3, 28) { hit = i }
            guard let i = hit else { return }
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
    @Environment(\.playInset) private var inset

    var body: some View {
        ToyCanvas(model: model)
            // 호두나무 틀 안에 단풍나무 판. 손잡이 쪽 틀은 그만큼 두껍다.
            .background(ZStack {
                Color.walnut
                Color.maple.grain(Tex.woodH, opacity: 0.4)
                    .overlay(Rectangle().strokeBorder(Color.black.opacity(0.25), lineWidth: 6).blur(radius: 5))
                    .clipped()
                    .padding(14)
                    .padding(inset)
            })
            .onAppear { model.start() }
            .onDisappear { model.stop() }
            .accessibilityElement()
            .accessibilityLabel("흔들 구슬판. 기기를 기울여 구슬을 굴려 보세요.")
    }
}
