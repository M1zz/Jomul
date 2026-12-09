import SwiftUI

/// 아이폰에서는 화면을 앱이 직접 돌린다.
/// 시스템에 맡기면 화면을 통째로 찍어 돌려서, 물건들이 굴러가는 모습(Tumble)이 그 뒤에 묻힌다.
/// 그래서 아이폰은 세로로 고정해 두고, 기기가 누우면 그림을 새 방향으로 바로 세운 뒤 물건들만 굴린다.
/// 기기 방향 알림은 제어 센터의 '세로 화면 방향 고정'이 켜져 있으면 오지 않는다. 잠그면 이 앱도 돌지 않는다.
/// 아이패드는 시스템이 돌린다(화면 나눠 쓰기 때문에 고정할 수 없다).
final class Turn: ObservableObject {
    static let shared = Turn()
    static let own = UIDevice.current.userInterfaceIdiom == .phone
    @Published private(set) var ori = UIInterfaceOrientation.portrait

    private init() {
        guard Self.own else { return }
        UIDevice.current.beginGeneratingDeviceOrientationNotifications()
        NotificationCenter.default.addObserver(forName: UIDevice.orientationDidChangeNotification, object: nil, queue: .main) { [weak self] _ in
            switch UIDevice.current.orientation {   // 기기가 왼쪽으로 누우면 화면은 '오른쪽 가로'다
            case .portrait: self?.face(.portrait)
            case .landscapeLeft: self?.face(.landscapeRight)
            case .landscapeRight: self?.face(.landscapeLeft)
            default: break                          // 눕혀 놓았거나 거꾸로 든 것은 그대로 둔다
            }
        }
    }

    func face(_ o: UIInterfaceOrientation) {
        guard ori != o else { return }
        // 그림이 뚝 바뀌지 않게: 지금 화면을 한 장 찍어 덮어 두고, 새 그림 위에서 스르르 걷는다.
        // 물건들은 있던 자리에 붙어 있다가 구르기 시작하니(Tumble), 걷히는 동안 바뀌어 보이는 것은 배경뿐이다
        let window = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first?.windows.first
        if let window, let old = window.snapshotView(afterScreenUpdates: false) {
            old.isUserInteractionEnabled = false
            window.addSubview(old)
            UIView.animate(withDuration: 0.5, delay: 0.04, options: .curveEaseInOut) { old.alpha = 0 } completion: { _ in old.removeFromSuperview() }
        }
        ori = o
    }

    /// 지금 화면 방향
    static var now: UIInterfaceOrientation {
        own ? shared.ori : (UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first?.interfaceOrientation ?? .portrait)
    }
}

/// 앱 전체를 감싸서, 아이폰이 누우면 그림을 그 방향으로 세운다. 가로일 때의 안전 영역도 시스템이 주던 것처럼 넣어 준다.
struct Turned<Content: View>: View {
    @ObservedObject private var turn = Turn.shared
    @ViewBuilder var content: Content
    static var space: String { "room" }

    var body: some View {
        if Turn.own {
            GeometryReader { out in
                let ins = out.safeAreaInsets, wide = turn.ori.isLandscape
                GeometryReader { g in
                    content
                        .safeAreaPadding(wide ? EdgeInsets(top: 0, leading: ins.top, bottom: 21, trailing: ins.top) : ins)
                        .frame(width: wide ? g.size.height : g.size.width, height: wide ? g.size.width : g.size.height)
                        .coordinateSpace(name: Self.space)
                        .rotationEffect(.degrees(turn.ori == .landscapeRight ? 90 : turn.ori == .landscapeLeft ? -90 : 0))
                        .position(x: g.size.width / 2, y: g.size.height / 2)
                }
                .ignoresSafeArea()
            }
        } else {
            content
        }
    }
}
