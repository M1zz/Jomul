import XCTest

/// QA 공용 도구: 언어를 고정해 켜고, 화면 계층과 스크린샷을 남긴다.
enum QA {
    static func app(lang: String = "ko", locale: String = "ko_KR", extra: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(\(lang))", "-AppleLocale", locale] + extra
        return app
    }

    /// 부모 확인 "a × b = ?" 를 읽어 맞는 답을 누른다.
    static func passGate(_ app: XCUIApplication) -> Bool {
        guard let q = gateQuestion(app) else { return false }
        let ans = app.buttons[String(q.0 * q.1)].firstMatch
        guard ans.waitForExistence(timeout: 3) else { return false }
        ans.tap()
        return true
    }

    static func gateQuestion(_ app: XCUIApplication) -> (Int, Int)? {
        let pred = NSPredicate(format: "label CONTAINS '×' OR label CONTAINS 'x '")
        let t = app.staticTexts.matching(pred).firstMatch
        guard t.waitForExistence(timeout: 5) else { return nil }
        let nums = t.label.components(separatedBy: CharacterSet.decimalDigits.inverted).compactMap { Int($0) }
        guard nums.count >= 2 else { return nil }
        return (nums[0], nums[1])
    }

    /// 화면 전체를 작은 격자로 줄여 두 그림이 얼마나 다른지(0~1) 잰다.
    static func pixels(_ s: XCUIScreenshot) -> [UInt8] {
        let w = 60, h = 130
        guard let cg = s.image.cgImage else { return [] }
        var buf = [UInt8](repeating: 0, count: w * h * 4)
        let ctx = CGContext(data: &buf, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
        return buf
    }

    static func diff(_ a: [UInt8], _ b: [UInt8]) -> Double {
        guard a.count == b.count, !a.isEmpty else { return 1 }
        var changed = 0
        for i in stride(from: 0, to: a.count, by: 4) {
            let d = abs(Int(a[i]) - Int(b[i])) + abs(Int(a[i+1]) - Int(b[i+1])) + abs(Int(a[i+2]) - Int(b[i+2]))
            if d > 40 { changed += 1 }
        }
        return Double(changed) / Double(a.count / 4)
    }

    static func screen() -> [UInt8] { pixels(XCUIScreen.main.screenshot()) }

    static func tap(_ app: XCUIApplication, _ x: CGFloat, _ y: CGFloat) {
        app.coordinate(withNormalizedOffset: CGVector(dx: x, dy: y)).tap()
    }

    /// 놀이를 닫는다(위쪽 집 모양 손잡이).
    static func closeToy(_ app: XCUIApplication) {
        app.buttons.element(boundBy: 0).tap()  // 맨 위 손잡이(첫 버튼)
        sleep(2)
    }

    static func launch(_ app: XCUIApplication) {
        app.launch()
        _ = app.buttons.element(boundBy: 3).waitForExistence(timeout: 15)
        sleep(2)
    }

    static func dump(_ app: XCUIApplication, _ name: String, in test: XCTestCase) {
        print("=== QADUMP \(name) BEGIN ===")
        print(app.debugDescription)
        print("=== QADUMP \(name) END ===")
        shot(name, in: test)
    }

    static func shot(_ name: String, in test: XCTestCase) {
        let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        a.name = name
        a.lifetime = .keepAlways
        test.add(a)
    }
}
