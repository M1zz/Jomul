import AppIntents

/// Siri · 단축어: "조물조물 열어 줘" 하나. 아이 대신 부모가 앱을 여는 길이다.
struct OpenJomul: AppIntent {
    static let title: LocalizedStringResource = "조물조물 열기"
    static let openAppWhenRun = true
    func perform() async throws -> some IntentResult { .result() }
}

struct JomulShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: OpenJomul(), phrases: ["\(.applicationName) 열어 줘", "\(.applicationName) 놀자"],
                    shortTitle: "조물조물 열기", systemImageName: "teddybear.fill")
    }
}
