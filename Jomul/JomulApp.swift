import SwiftUI

@main
struct JomulApp: App {
    init() {
        Theme.registerFonts()
        _ = Synth.shared   // 오디오 세션을 잡고 엔진을 미리 켜 둔다
    }

    var body: some Scene {
        WindowGroup {
            Turned { RootView() }
                .statusBarHidden(true)
                .persistentSystemOverlays(.hidden)
                .task { await JomulTip.tipJar.startStandalone() }   // 팁 값을 받아 두고, 낸 팁을 마무리한다
                .task { await JomulGift.start() }   // 선물 상품을 받아 두고, 못 받은 선물 코드를 마저 받는다
        }
    }
}
