import SwiftUI
import UIKit
import WebKit

/// 번들에 든 index.html(장난감 방)을 화면 가득 보여 주고,
/// 웹의 navigator.vibrate 호출을 아이폰 햅틱으로 바꿔 준다.
struct ToyWebView: UIViewRepresentable {
    func makeCoordinator() -> Haptics { Haptics() }

    func makeUIView(context: Context) -> WKWebView {
        let bridge = """
        (function () {
          try { if (navigator.audioSession) navigator.audioSession.type = 'playback'; } catch (e) {}
          var send = function (ms) {
            try { window.webkit.messageHandlers.haptic.postMessage(Number(ms) || 0); } catch (e) {}
            return true;
          };
          try { Object.defineProperty(navigator, 'vibrate', { value: send, configurable: true }); }
          catch (e) { navigator.vibrate = send; }
        })();
        """
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []
        config.userContentController.addUserScript(
            WKUserScript(source: bridge, injectionTime: .atDocumentStart, forMainFrameOnly: true))
        config.userContentController.add(context.coordinator, name: "haptic")

        let web = WKWebView(frame: .zero, configuration: config)
        web.isOpaque = false
        web.backgroundColor = .clear
        web.scrollView.backgroundColor = .clear
        web.scrollView.isScrollEnabled = false
        web.scrollView.bounces = false
        web.scrollView.contentInsetAdjustmentBehavior = .never
        web.allowsLinkPreview = false
        web.allowsBackForwardNavigationGestures = false

        if let url = Bundle.main.url(forResource: "index", withExtension: "html") {
            web.loadFileURL(url, allowingReadAccessTo: url.deletingLastPathComponent())
        }
        return web
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}

    final class Haptics: NSObject, WKScriptMessageHandler {
        private let soft = UIImpactFeedbackGenerator(style: .soft)
        private let light = UIImpactFeedbackGenerator(style: .light)
        private let medium = UIImpactFeedbackGenerator(style: .medium)

        func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
            let ms = (message.body as? NSNumber)?.doubleValue ?? 0
            if ms <= 5 { soft.impactOccurred() }
            else if ms <= 9 { light.impactOccurred() }
            else { medium.impactOccurred() }
        }
    }
}
