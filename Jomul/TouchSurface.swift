import SwiftUI
import UIKit

enum TouchPhase { case began, moved, ended }

/// 여러 손가락을 따로따로 알려 주는 투명한 판.
/// (SwiftUI 제스처는 손가락 하나만 따라가서, 젤리 둘을 동시에 잡을 수 없다.)
struct TouchSurface: UIViewRepresentable {
    var onTouch: (_ id: Int, _ phase: TouchPhase, _ point: CGPoint) -> Void

    func makeUIView(context: Context) -> Pad {
        let v = Pad()
        v.onTouch = onTouch
        return v
    }

    func updateUIView(_ uiView: Pad, context: Context) { uiView.onTouch = onTouch }

    final class Pad: UIView {
        var onTouch: ((Int, TouchPhase, CGPoint) -> Void)?

        override init(frame: CGRect) {
            super.init(frame: frame)
            isMultipleTouchEnabled = true
            backgroundColor = .clear
        }
        required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

        private func send(_ touches: Set<UITouch>, _ phase: TouchPhase) {
            for t in touches { onTouch?(t.hash, phase, t.location(in: self)) }
        }
        override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) { send(touches, .began) }
        override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) { send(touches, .moved) }
        override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) { send(touches, .ended) }
        override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) { send(touches, .ended) }
    }
}

/// 왼쪽 가장자리에서 오른쪽으로 쓰는 손짓. 화면을 가리지 않도록 창에 직접 붙인다.
struct EdgeSwipe: UIViewRepresentable {
    var enabled: Bool
    var onChange: (CGFloat) -> Void
    var onEnd: (_ distance: CGFloat, _ velocity: CGFloat) -> Void

    func makeUIView(context: Context) -> Host {
        let v = Host()
        v.isUserInteractionEnabled = false
        return v
    }

    func updateUIView(_ uiView: Host, context: Context) {
        uiView.onChange = onChange
        uiView.onEnd = onEnd
        uiView.recognizer.isEnabled = enabled
    }

    final class Host: UIView {
        var onChange: ((CGFloat) -> Void)?
        var onEnd: ((CGFloat, CGFloat) -> Void)?
        lazy var recognizer: UIScreenEdgePanGestureRecognizer = {
            let g = UIScreenEdgePanGestureRecognizer(target: self, action: #selector(pan(_:)))
            g.edges = .left
            return g
        }()

        override func didMoveToWindow() {
            super.didMoveToWindow()
            recognizer.view?.removeGestureRecognizer(recognizer)
            window?.addGestureRecognizer(recognizer)
        }

        @objc private func pan(_ g: UIScreenEdgePanGestureRecognizer) {
            let x = g.translation(in: g.view).x
            switch g.state {
            case .began, .changed: onChange?(x)
            case .ended: onEnd?(x, g.velocity(in: g.view).x)
            case .cancelled, .failed: onEnd?(0, 0)
            default: break
            }
        }
    }
}

/// 한 손가락으로 옆으로 쓸기(마을 넘기기). 화면 전체에서 받고, 위아래로 움직이기 시작하면 받지 않는다.
struct PageSwipe: UIViewRepresentable {
    var enabled: Bool
    var onChange: (CGFloat) -> Void
    var onEnd: (_ distance: CGFloat, _ velocity: CGFloat) -> Void

    func makeUIView(context: Context) -> Host {
        let v = Host()
        v.isUserInteractionEnabled = false
        return v
    }

    func updateUIView(_ uiView: Host, context: Context) {
        uiView.onChange = onChange
        uiView.onEnd = onEnd
        uiView.recognizer.isEnabled = enabled
    }

    final class Host: UIView, UIGestureRecognizerDelegate {
        var onChange: ((CGFloat) -> Void)?
        var onEnd: ((CGFloat, CGFloat) -> Void)?
        lazy var recognizer: UIPanGestureRecognizer = {
            let g = UIPanGestureRecognizer(target: self, action: #selector(pan(_:)))
            g.maximumNumberOfTouches = 1
            g.delegate = self
            return g
        }()

        override func didMoveToWindow() {
            super.didMoveToWindow()
            recognizer.view?.removeGestureRecognizer(recognizer)
            window?.addGestureRecognizer(recognizer)
        }

        override func gestureRecognizerShouldBegin(_ g: UIGestureRecognizer) -> Bool {
            guard let p = g as? UIPanGestureRecognizer else { return true }
            let v = p.velocity(in: p.view)
            return abs(v.x) > abs(v.y) * 1.2
        }

        @objc private func pan(_ g: UIPanGestureRecognizer) {
            let x = g.translation(in: g.view).x
            switch g.state {
            case .began, .changed: onChange?(x)
            case .ended: onEnd?(x, g.velocity(in: g.view).x)
            case .cancelled, .failed: onEnd?(0, 0)
            default: break
            }
        }
    }
}
