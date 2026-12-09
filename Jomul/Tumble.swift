import SwiftUI

/// 화면을 가로·세로로 돌릴 때: 물건들은 손에 든 기기 위에서 있던 자리에 그대로 있다가,
/// 새로 아래가 된 쪽으로 떨어지고 데굴데굴 굴러서 제자리를 찾는다.
/// 놓는 자리(.position)를 정하기 전에 `.tumbling()` 한 줄을 붙이면 된다.
private struct Tumbling: ViewModifier {
    /// 마지막으로 앉아 있던 자리(화면 좌표)와 그때의 화면
    private struct Seat { var at = CGPoint.zero, room = CGSize.zero, face = 0 }
    @State private var seat = Seat()
    @State private var dx: CGFloat = 0
    @State private var dy: CGFloat = 0
    @State private var spin = 0.0
    @State private var from: CGPoint?   // 떨어지기를 기다리는 동안, 붙어 있을 자리
    @State private var lean = 0.0       // 그때 누운 각도

    func body(content: Content) -> some View {
        content
            .onGeometryChange(for: CGRect.self) { $0.frame(in: Turn.own ? .named(Turned<EmptyView>.space) : .global) } action: { moved($0) }
            .rotationEffect(.degrees(spin))
            .offset(x: dx, y: dy)
    }

    /// 화면과 그 방향(세로 0, 가로 1·3, 거꾸로 2)
    private static var screen: (room: CGSize, face: Int) {
        let scene = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first
        var room = scene?.windows.first?.bounds.size ?? .zero
        let o = Turn.now
        if Turn.own, o.isLandscape { room = CGSize(width: room.height, height: room.width) }   // 아이폰은 창이 늘 세로다
        return (room, o == .landscapeRight ? 1 : o == .portraitUpsideDown ? 2 : o == .landscapeLeft ? 3 : 0)
    }

    private func moved(_ f: CGRect) {
        // 재어 온 자리에는 지금 밀어 둔 만큼(dx, dy)이 들어 있다. 그만큼 빼야 진짜 놓인 자리다
        let now = Self.screen, c = CGPoint(x: f.midX - dx, y: f.midY - dy), was = seat
        guard abs(c.x - was.at.x) > 0.5 || abs(c.y - was.at.y) > 0.5 || now.room != was.room else { return }
        seat = Seat(at: c, room: now.room, face: now.face)
        let r = max(f.width / 2, 24)
        guard was.room.width > 0, now.room.width > 0, (was.room.width > was.room.height) != (now.room.width > now.room.height) else {
            // 화면이 도는 동안 새 자리가 몇 번에 걸쳐 잡힌다. 떨어지기 전까지는 있던 자리에 그대로 붙여 둔다
            if let from { hold(from, c, r) }
            return
        }
        guard !UIAccessibility.isReduceMotionEnabled,
              // 화면 밖에 서 있던 것(옆 마을의 물건)은 구르지 않는다. 굴리면 모서리를 가로질러 비친다
              CGRect(origin: .zero, size: was.room).contains(was.at), CGRect(origin: .zero, size: now.room).contains(c) else { return }
        // 기기가 돈 만큼 거꾸로 돌려 보면, 있던 자리가 새 화면의 어디인지 나온다
        let turn = ((now.face - was.face) % 4 + 4) % 4 == 3 ? -1.0 : 1.0
        let ox = was.at.x - was.room.width / 2, oy = was.at.y - was.room.height / 2
        let start = CGPoint(x: now.room.width / 2 + oy * turn, y: now.room.height / 2 - ox * turn)
        lean = -90 * turn; from = start
        hold(start, c, r)
        // 시스템이 화면을 돌리는 동안(아이패드)은 가만히 있다가, 저마다 조금씩 다른 때에 떨어진다
        let wait = (Turn.own ? 0.12 : 0.45) + Double(abs(Int(c.x + c.y)) % 7) * 0.02
        DispatchQueue.main.asyncAfter(deadline: .now() + wait) {
            guard from == start else { return }                                   // 그사이 또 돌았으면 그쪽이 맡는다
            from = nil
            withAnimation(.easeInOut(duration: 0.95)) { dx = 0; spin = 0 }        // 옆으로는 데굴데굴
            withAnimation(.spring(duration: 0.7, bounce: 0.38)) { dy = 0 }        // 아래로는 떨어져 통
        }
    }

    /// 새 자리 c 에 놓인 것을, 있던 자리에 있던 모습 그대로(새 화면에서는 누운 모습) 붙여 둔다. 굴러갈 거리만큼 바퀴를 채워 돈다
    private func hold(_ start: CGPoint, _ c: CGPoint, _ r: CGFloat) {
        var still = Transaction(); still.disablesAnimations = true
        withTransaction(still) {
            dx = start.x - c.x; dy = start.y - c.y
            spin = lean + 360 * (Double(dx / r) / (2 * .pi)).rounded()
        }
    }
}

extension View {
    func tumbling() -> some View { modifier(Tumbling()) }
}

/// 캔버스에 그리는 장난감의 물건들도 화면이 돌 때 굴러서 제자리를 찾는다(`.tumbling()` 의 캔버스판).
/// 모델이 틱마다 `track` 으로 물건들의 자리를 알려 주고, 그릴 때 `on(ctx, i)` 가 준 붓으로 i 번째 물건을 그리면 된다.
struct Rolls {
    private struct One { var dx = 0.0, dy = 0.0, a = 0.0, wait = 0.0 }
    private var spots: [CGPoint] = []
    private var ones: [One] = []
    private var room = CGSize.zero
    private var face = 0
    private var t = 9.0

    /// spots: 지금 놓인 자리들(놀이 칸 좌표), r: 물건의 반지름쯤(굴러갈 거리만큼 바퀴를 채워 돈다).
    /// lean: 물건이 화면과 함께 돌아 눕는가. 화면이 돌아도 손에 든 기기 위에서는 같은 쪽으로 누워 있는 것(실로폰 막대)은 false
    mutating func track(_ size: CGSize, _ dt: Double, _ now: [CGPoint], r: Double, lean: Bool = true) {
        let o = Turn.now, f = o == .landscapeRight ? 1 : o == .portraitUpsideDown ? 2 : o == .landscapeLeft ? 3 : 0
        defer { spots = now; room = size; face = f }
        t += dt
        guard room.width > 0, spots.count == now.count, (room.width > room.height) != (size.width > size.height),
              !UIAccessibility.isReduceMotionEnabled else { return }
        // 기기가 돈 만큼 거꾸로 돌려 보면, 있던 자리가 새 화면의 어디인지 나온다
        let turn = ((f - face) % 4 + 4) % 4 == 3 ? -1.0 : 1.0
        ones = now.indices.map { i in
            let ox = spots[i].x - room.width / 2, oy = spots[i].y - room.height / 2
            let dx = size.width / 2 + oy * turn - now[i].x, dy = size.height / 2 - ox * turn - now[i].y
            var a = (lean ? -.pi / 2 * turn : 0) + 2 * .pi * (dx / max(r, 12) / (2 * .pi)).rounded()
            if abs(a) < 0.1 { a = 2 * .pi * (dx < 0 ? -1 : 1) }      // 적어도 한 바퀴는 돈다
            return One(dx: dx, dy: dy, a: a, wait: 0.1 + Double(i * 3 % 7) * 0.03)
        }
        t = 0
    }

    /// i 번째 물건을 그릴 붓: 구르는 동안에는 그만큼 밀리고 돌아가 있다
    func on(_ ctx: GraphicsContext, _ i: Int) -> GraphicsContext {
        guard t < 1.6, i < ones.count, i < spots.count else { return ctx }
        let one = ones[i], p = clamp((t - one.wait) / 0.95, 0, 1), e = 1 - p * p * (3 - 2 * p)
        let q = max(0, (t - one.wait) / 0.7), fall = q >= 1.6 ? 0 : exp(-5 * q) * cos(q * 6.5)   // 아래로는 떨어져 통
        var g = ctx
        g.translateBy(x: spots[i].x + one.dx * e, y: spots[i].y + one.dy * fall)
        g.rotate(by: .radians(one.a * e))
        g.translateBy(x: -spots[i].x, y: -spots[i].y)
        return g
    }
}
