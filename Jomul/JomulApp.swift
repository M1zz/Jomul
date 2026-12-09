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
        }
    }
}
