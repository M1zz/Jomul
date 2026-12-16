import XCTest

/// 다국어: 언어마다 주요 화면을 돌며 그 언어가 아닌 글자 · 번역 키가 보이는지 본다.
/// 문구가 아니라 자리 · 아이콘 식별자로 요소를 찾는다.
final class QALocaleTests: XCTestCase {
    private var labels: [(screen: String, label: String)] = []

    private func collect(_ app: XCUIApplication, _ screen: String) {
        // 화면 계층을 한 번에 읽어 label · value 를 모은다(요소마다 묻는 것보다 훨씬 빠르다).
        let d = app.debugDescription
        let re = try! NSRegularExpression(pattern: "(?:label|value): '([^']*)'")
        for m in re.matches(in: d, range: NSRange(d.startIndex..., in: d)) {
            if let r = Range(m.range(at: 1), in: d), !d[r].isEmpty { labels.append((screen, String(d[r]))) }
        }
        QA.shot("locale-\(screen)", in: self)
    }

    private func walk(_ app: XCUIApplication, tag: String) {
        QA.launch(app)
        collect(app, "\(tag)-village")
        // 목장
        app.buttons.allElementsBoundByIndex.last { $0.frame.minY > 700 && $0.frame.minX > 200 && $0.frame.height > 120 }?.tap()
        sleep(2); collect(app, "\(tag)-farm"); QA.closeToy(app)
        // 이웃 마을
        app.images["chevron.right"].firstMatch.tap(); sleep(2)
        collect(app, "\(tag)-neighbor")
        app.images["chevron.left"].firstMatch.tap(); sleep(2)
        // 부모 확인 → 부모님 화면
        app.images["figure.and.child.holdinghands"].firstMatch.tap(); sleep(1)
        collect(app, "\(tag)-gate")
        XCTAssertTrue(QA.passGate(app), "[\(tag)] 부모 확인 문제를 읽지 못했다")
        sleep(2)
        for i in 0..<7 { collect(app, "\(tag)-parents\(i)"); app.swipeUp(); sleep(1) }
    }

    private func hasHangul(_ s: String) -> Bool { s.unicodeScalars.contains { (0xAC00...0xD7A3).contains($0.value) || (0x3131...0x318E).contains($0.value) } }
    private func looksLikeKey(_ s: String) -> Bool { s.range(of: #"^[a-z][a-zA-Z0-9]*([._][a-zA-Z0-9]+)+$"#, options: .regularExpression) != nil }

    // 한국어: 번역 키가 그대로 보이지 않는다.
    func testKoreanNoRawKeys() {
        walk(QA.app(lang: "ko", locale: "ko_KR"), tag: "ko")
        let keys = Set(labels.filter { looksLikeKey($0.label) }.map { "\($0.screen): \($0.label)" })
        print("QAMETRIC ko labels=\(labels.count) keys=\(keys.sorted())")
        XCTAssertTrue(keys.isEmpty, "번역 키가 보인다: \(keys.sorted())")
    }

    // 영어: 한글이나 번역 키가 보이지 않는다.
    func testEnglishNoKoreanOrKeys() {
        walk(QA.app(lang: "en-US", locale: "en_US"), tag: "en")
        let bad = Set(labels.filter { hasHangul($0.label) || looksLikeKey($0.label) }.map { "\($0.screen): \($0.label)" })
        print("QAMETRIC en labels=\(labels.count)")
        for b in bad.sorted() { print("QABAD \(b)") }
        XCTAssertTrue(bad.isEmpty, "영어 화면에 한글 · 번역 키가 \(bad.count)곳 보인다: \(bad.sorted().prefix(15))")
    }
}
