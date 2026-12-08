import SwiftUI

/// 세상 배우기 장난감들이 함께 쓰는 물건. 어디서든 같은 재료는 같은 식으로 행동한다:
/// 코르크는 크고 가볍고 물에 높이 뜨고, 쇠는 작아도 무겁고 가라앉는다.
enum Material {
    case cork, wood, stone, iron

    /// 물을 1로 본 밀도
    var density: Double {
        switch self {
        case .cork: return 0.25
        case .wood: return 0.6
        case .stone: return 2.6
        case .iron: return 7.8
        }
    }
    var colors: [Color] {
        switch self {
        case .cork: return [Color(hex: 0xe6cba3), Color(hex: 0xc9a777), Color(hex: 0xa5825a)]
        case .wood: return [Color(hex: 0xf6e7c8), Color(hex: 0xe2c89c), Color(hex: 0xc4a274)]
        case .stone: return [Color(hex: 0xcfcac0), Color(hex: 0x9d978d), Color(hex: 0x77716a)]
        case .iron: return [Color(hex: 0xa3a9af), Color(hex: 0x50555b), Color(hex: 0x2c2f33)]
        }
    }
}

struct Thing {
    let mat: Material
    let size: Double     // 기준 길이에 대한 한 변(지름)의 배수
    let round: Bool
    var x = 0.0, y = 0.0, vx = 0.0, vy = 0.0
    /// 무게 = 밀도 × 부피
    var mass: Double { mat.density * size * size * size }
}

private let specks: [(Double, Double)] = [(-0.5, -0.3), (0.2, -0.55), (0.55, 0.1), (-0.15, 0.25), (0.3, 0.55), (-0.55, 0.5), (0.05, -0.1), (-0.3, -0.65), (0.6, -0.45)]

/// 재료가 눈으로 구별되게 그린다
func drawThing(_ ctx: GraphicsContext, _ mat: Material, round: Bool, x: Double, y: Double, half: Double, angle: Double = 0) {
    var g = ctx
    g.translateBy(x: x, y: y)
    if angle != 0 { g.rotate(by: .radians(angle)) }
    let rect = CGRect(x: -half, y: -half, width: half * 2, height: half * 2)
    let shape = round ? Path(ellipseIn: rect) : Path(roundedRect: rect, cornerRadius: half * 0.26)
    let c = mat.colors
    g.fill(shape, with: .radialGradient(Gradient(colors: c), center: CGPoint(x: -half * 0.35, y: -half * 0.4),
                                        startRadius: half * 0.05, endRadius: half * (mat == .iron ? 1.5 : 1.9)))
    var d = g
    d.clip(to: shape)
    switch mat {
    case .wood:
        for k in [-0.45, 0.0, 0.45] {
            var p = Path()
            p.move(to: CGPoint(x: -half, y: half * k))
            p.addQuadCurve(to: CGPoint(x: half, y: half * (k + 0.1)), control: CGPoint(x: 0, y: half * (k - 0.22)))
            d.stroke(p, with: .color(Color(hex: 0x8a6238, opacity: 0.28)), lineWidth: max(1, half * 0.05))
        }
    case .cork:
        for (sx, sy) in specks { d.fill(ellipsePath(half * sx, half * sy, half * 0.07, half * 0.05), with: .color(Color(hex: 0x6e4a2e, opacity: 0.35))) }
    case .stone:
        for (i, s) in specks.enumerated() {
            d.fill(ellipsePath(half * s.0, half * s.1, half * 0.06, half * 0.06), with: .color(i % 2 == 0 ? .white.opacity(0.35) : .black.opacity(0.18)))
        }
    case .iron:
        d.fill(ellipsePath(-half * 0.35, -half * 0.42, half * 0.3, half * 0.16, -0.5), with: .color(.white.opacity(0.4)))
    }
    g.stroke(shape, with: .color(.black.opacity(0.14)), lineWidth: 1)
}

/// 화면에 그리고 손가락을 받는 장난감의 공통 모양
protocol ToyModel: AnyObject {
    func tick(_ date: Date, _ size: CGSize)
    func draw(_ ctx: GraphicsContext)
    func touch(_ id: Int, _ phase: TouchPhase, _ p: CGPoint)
}

/// 화면 끝(세이프 에리어 + 여유)과 홈 손잡이가 차지하는 가장자리. 장난감은 이만큼 안쪽(놀이 칸)에서만 놀고, 배경만 화면 끝까지 깔린다.
private struct PlayInsetKey: EnvironmentKey { static let defaultValue = EdgeInsets() }
extension EnvironmentValues {
    var playInset: EdgeInsets {
        get { self[PlayInsetKey.self] }
        set { self[PlayInsetKey.self] = newValue }
    }
}

/// 놀이 칸 밖으로 배경(바닥·물·언덕)을 넉넉히 이어 그릴 때 쓰는 길이
let BLEED = 260.0

/// 모델에게는 놀이 칸 크기와 놀이 칸 기준 좌표만 알려 준다. 그림은 칸 밖으로 넘쳐도 잘리지 않는다.
struct ToyCanvas<M: ToyModel>: View {
    let model: M
    @Environment(\.playInset) private var inset

    var body: some View {
        let ox = inset.leading, oy = inset.top
        TimelineView(.animation) { timeline in
            Canvas { ctx, size in
                let play = CGSize(width: max(1, size.width - inset.leading - inset.trailing),
                                  height: max(1, size.height - inset.top - inset.bottom))
                model.tick(timeline.date, play)
                var g = ctx
                g.translateBy(x: ox, y: oy)
                model.draw(g)
            }
        }
        .overlay(TouchSurface { model.touch($0, $1, CGPoint(x: $2.x - ox, y: $2.y - oy)) })
    }
}

/// 리넨 벽 + 아래쪽 너도밤나무 바닥
struct Backdrop: View {
    var plank: CGFloat   // 놀이 칸 높이에 대한 바닥 높이
    @Environment(\.playInset) private var inset

    var body: some View {
        GeometryReader { geo in
            let playH = geo.size.height - inset.top - inset.bottom
            VStack(spacing: 0) {
                Color.linen.grain(Tex.speckle, opacity: 0.3)
                Color.beech.grain(Tex.woodH, opacity: 0.5)
                    .overlay(alignment: .top) {
                        LinearGradient(colors: [.white.opacity(0.45), .clear], startPoint: .top, endPoint: .bottom).frame(height: 5)
                    }
                    .frame(height: max(0, playH * plank + inset.bottom))
            }
        }
    }
}

extension GraphicsContext {
    /// 납작하게 칠한 그림에 덩어리감을 입힌다: 왼쪽 위에서 드는 빛, 오른쪽 아래의 그늘, 바탕에 지는 고운 그림자.
    /// rect는 그림이 들어가는 네모(지금 좌표계). 그림의 칠한 자리에만 입혀진다.
    func volume(_ rect: CGRect, light: Double = 1, soft: Double = 1, _ draw: (inout GraphicsContext) -> Void) {
        // 그림체: 색종이를 오려 붙인 듯 납작하게. 빛·그늘 그러데이션 없이, 바탕에서 살짝 떠 보이는 얇은 그림자만 둔다.
        var c = self
        let r = Double(max(rect.width, rect.height))
        c.addFilter(.shadow(color: Color(hex: 0x2f3b55, opacity: 0.12), radius: 0.5, x: 0, y: max(1, r * 0.006)))
        c.drawLayer { l in draw(&l) }
    }
}
