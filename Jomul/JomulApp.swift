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
        }
    }
}
