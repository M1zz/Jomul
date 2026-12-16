import XCTest

/// 부모 확인에서 틀린 답을 누른 뒤 무슨 일이 생기는지 본다.
final class QAGateProbeTests: XCTestCase {
    func testWrongAnswerWaitThenRetry() {
        let app = QA.app()
        QA.launch(app)
        app.buttons["부모님 화면"].tap()
        guard let q = QA.gateQuestion(app) else { return XCTFail("문제가 안 보인다") }
        let wrong = app.buttons.allElementsBoundByIndex.first { Int($0.label) != nil && Int($0.label) != q.0 * q.1 }!
        wrong.tap()
        sleep(6)
        app.buttons["부모님 화면"].tap()
        sleep(2)
        QA.dump(app, "gate-wait6-retap", in: self)
        sleep(10)
        app.buttons["부모님 화면"].tap()
        sleep(2)
        QA.dump(app, "gate-wait16-retap", in: self)
    }

    /// 틀린 답 뒤 부모님 화면 버튼이 다시 듣기까지 걸리는 시간. 1분 안에 반응이 없으면 실패.
    func testWrongAnswerLockoutDuration() {
        let app = QA.app()
        QA.launch(app)
        app.buttons["부모님 화면"].tap()
        guard let q = QA.gateQuestion(app) else { return XCTFail("문제가 안 보인다") }
        let wrong = app.buttons.allElementsBoundByIndex.first { Int($0.label) != nil && Int($0.label) != q.0 * q.1 }!
        wrong.tap()
        let start = Date()
        sleep(6)
        QA.shot("gate-after-wrong", in: self)
        var reopened: Int? = nil
        while Date().timeIntervalSince(start) < 120 {
            app.buttons["부모님 화면"].tap()
            if app.staticTexts.matching(NSPredicate(format: "label CONTAINS '×'")).firstMatch.waitForExistence(timeout: 2) {
                reopened = Int(Date().timeIntervalSince(start)); break
            }
            sleep(3)
        }
        print("QAMETRIC gate lockout=\(reopened.map(String.init) ?? "120+")s")
        XCTAssertNotNil(reopened, "틀린 답 뒤 2분이 지나도 부모님 화면 버튼이 반응하지 않는다")
        XCTAssertLessThan(reopened ?? 999, 10, "틀린 답 뒤 \(reopened ?? 999)초 동안 부모님 화면 버튼이 안내 없이 반응하지 않는다")
    }
}
