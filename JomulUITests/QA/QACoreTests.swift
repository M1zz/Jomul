import XCTest

/// 핵심 기능: 스토어 설명이 약속한 놀이를 첫 화면부터 따라가 결과가 화면에 보이는지 본다(한국어 고정).
/// 놀이 화면 속 물건은 접근성 요소가 없어 자리(비율 좌표)로 누르고, 화면 그림이 바뀌었는지로 반응을 판정한다.
final class QACoreTests: XCTestCase {
    var app: XCUIApplication!

    override func setUp() {
        continueAfterFailure = false
        app = QA.app()
        QA.launch(app)
    }

    override func tearDown() {
        if let app, app.state == .runningForeground { QA.shot("end-\(name)", in: self) }
    }

    /// 가만히 있을 때 저절로 움직이는 정도.
    private func idle() -> Double {
        let a = QA.screen(); sleep(1); let b = QA.screen()
        return QA.diff(a, b)
    }

    /// 누르고 나서 화면이 가만히 있을 때보다 확실히 더 바뀌었는가.
    private func assertReacts(_ what: String, x: CGFloat, y: CGFloat, file: StaticString = #filePath, line: UInt = #line) {
        let base = idle()
        let before = QA.screen()
        QA.tap(app, x, y)
        let d = max(QA.diff(before, QA.screen()), QA.diff(before, QA.screen()))
        print("QAMETRIC \(what) idle=\(base) tap=\(d)")
        XCTAssertGreaterThan(d, base * 1.5 + 0.003, "\(what): 눌러도 화면이 바뀌지 않았다", file: file, line: line)
    }

    private func openFromVillage(_ name: String) -> Double {
        let village = QA.screen()
        app.buttons[name].firstMatch.tap()
        sleep(2)
        return QA.diff(village, QA.screen())
    }

    // 목장: 열고, 당근을 주고, 다른 동물로 넘기고, 닫으면 마을로 돌아온다.
    func testFarmFeedSwipeAndClose() {
        let village = QA.screen()
        app.buttons["냠냠 목장"].tap()
        let desc = app.otherElements.matching(NSPredicate(format: "label BEGINSWITH '냠냠 목장.'")).firstMatch
        XCTAssertTrue(desc.waitForExistence(timeout: 5), "목장이 열리지 않았다")
        sleep(2)
        XCTAssertGreaterThan(QA.diff(village, QA.screen()), 0.3, "목장 화면으로 바뀌지 않았다")
        // 당근을 동물 입까지 끌어다 준다.
        let base = idle()
        let before = QA.screen()
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.15, dy: 0.83))
            .press(forDuration: 0.3, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)))
        usleep(500_000)
        let fed = QA.diff(before, QA.screen())
        print("QAMETRIC 당근 끌어 주기 idle=\(base) drag=\(fed)")
        XCTAssertGreaterThan(fed, base + 0.01, "당근을 끌어다 줘도 화면이 바뀌지 않았다")
        sleep(2)
        assertReacts("다음 동물", x: 0.885, y: 0.595)
        sleep(1)
        QA.closeToy(app)
        XCTAssertFalse(desc.exists, "닫았는데 목장 설명이 남아 있다")
        XCTAssertLessThan(QA.diff(village, QA.screen()), 0.15, "닫은 뒤 마을로 돌아오지 않았다")
    }

    // 음악회: 악기 네 개가 보이고, 실로폰을 열어 건반을 두드리면 반응하고, 합주 버튼이 동작한다.
    func testConcertXylophoneAndBand() {
        app.buttons["음악회"].tap()
        sleep(2)
        for n in ["띠링 기타", "둥둥 북", "통통 나무", "딩동 종"] {
            XCTAssertTrue(app.buttons[n].exists, "음악회에 \(n) 이 없다")
        }
        app.buttons["통통 나무"].tap()
        sleep(2)
        assertReacts("실로폰 건반", x: 0.5, y: 0.886)
        let band = app.buttons["함께 연주하기"].firstMatch
        XCTAssertTrue(band.exists, "합주 버튼이 없다")
        band.tap()
        sleep(1)
        let after = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'stop' OR identifier BEGINSWITH 'pause' OR label CONTAINS '멈'")).firstMatch
        XCTAssertTrue(after.exists || !app.buttons["함께 연주하기"].exists, "합주를 눌러도 버튼 상태가 바뀌지 않았다")
        QA.closeToy(app)
    }

    // 우리 집: 아기 곰의 하루 일을 다음으로 넘길 수 있다.
    func testHomeRoutineNext() {
        let d = openFromVillage("우리 집")
        XCTAssertGreaterThan(d, 0.3, "우리 집이 열리지 않았다")
        assertReacts("다음 일로 넘기기", x: 0.885, y: 0.90)
        QA.closeToy(app)
    }

    // 성: 해를 누르면 아침·낮·저녁·밤이 바뀐다.
    func testCastleTimeOfDay() {
        let d = openFromVillage("성")
        XCTAssertGreaterThan(d, 0.3, "성이 열리지 않았다")
        assertReacts("해 눌러 시간 바꾸기", x: 0.336, y: 0.145)
        QA.closeToy(app)
    }

    // 이웃 마을: 옆으로 가서 장난감을 열고 놀고 닫고 돌아온다.
    func testNeighborVillageToy() {
        app.buttons["다음 마을"].tap()
        sleep(2)
        XCTAssertTrue(app.buttons["이전 마을"].waitForExistence(timeout: 3), "이웃 마을로 넘어가지 않았다")
        let toyRoom = app.otherElements["장난감 방"]
        XCTAssertLessThan(toyRoom.frame.minX, 1, "장난감 방이 화면에 오지 않았다")
        let d = openFromVillage("망치 통통")
        XCTAssertGreaterThan(d, 0.3, "망치 통통이 열리지 않았다")
        assertReacts("망치로 말뚝 치기", x: 0.22, y: 0.51)
        QA.closeToy(app)
        app.buttons["이전 마을"].tap()
        sleep(2)
        XCTAssertGreaterThan(app.buttons["냠냠 목장"].frame.minX, 0, "우리 마을로 돌아오지 않았다")
    }

    // 옆으로 쓸어도 이웃 마을이 나온다(설명: "옆으로 쓸면 이웃 마을이 나옵니다").
    func testSwipeToNeighbor() {
        app.swipeLeft()
        sleep(2)
        XCTAssertLessThan(app.otherElements["장난감 방"].frame.minX, 1, "옆으로 쓸어도 이웃 마을이 나오지 않았다")
    }

    // 부모 확인: 틀린 답이면 안 열리고, 맞는 답이면 부모님 화면이 열린다.
    func testParentGate() {
        app.buttons["부모님 화면"].tap()
        guard let q = QA.gateQuestion(app) else { return XCTFail("부모 확인 문제가 보이지 않는다") }
        let right = q.0 * q.1
        let wrong = app.buttons.allElementsBoundByIndex.first { Int($0.label) != nil && Int($0.label) != right }
        XCTAssertNotNil(wrong)
        wrong?.tap()
        sleep(1)
        XCTAssertFalse(app.staticTexts["아이가 좋아한 장난감"].exists, "틀린 답에도 부모님 화면이 열렸다")
        // 틀리면 창이 닫히고 약 10초 동안 버튼이 쉬게 되어 있다(QAGateProbeTests 로 잼) — 15초 기다린 뒤 다시 연다.
        sleep(15)
        app.buttons["부모님 화면"].tap()
        XCTAssertTrue(QA.passGate(app))
        XCTAssertTrue(app.staticTexts["아이가 좋아한 장난감"].waitForExistence(timeout: 5), "맞는 답에도 부모님 화면이 열리지 않았다")
        XCTAssertTrue(app.staticTexts["나이별 장난감"].exists, "나이별 장난감 칸이 없다")
        app.buttons["닫기"].firstMatch.tap()
        sleep(1)
        XCTAssertFalse(app.staticTexts["아이가 좋아한 장난감"].exists, "닫기를 눌러도 닫히지 않았다")
    }

    // 부모님 화면의 바로 가기로 장난감을 바로 연다.
    func testParentShortcutOpensToy() {
        app.buttons["부모님 화면"].tap()
        XCTAssertTrue(QA.passGate(app))
        XCTAssertTrue(app.buttons["우리 마을"].waitForExistence(timeout: 5))
        app.buttons["우리 마을"].tap()
        sleep(1)
        QA.dump(app, "parent-shortcut-expanded", in: self)
        // 바로 가기 칸의 작은 버튼(마을 그림의 큰 버튼과 이름이 같아 높이로 가린다).
        let farmQuery = app.buttons.matching(NSPredicate(format: "label == '냠냠 목장'"))
        var farm = farmQuery.allElementsBoundByIndex.first { $0.frame.height < 60 }
        if let f = farm, !f.isHittable { app.swipeUp(velocity: .slow); sleep(1); farm = farmQuery.allElementsBoundByIndex.first { $0.frame.height < 60 } }
        guard let farm else { return XCTFail("바로 가기 목록에 냠냠 목장이 없다") }
        farm.tap()
        let desc = app.otherElements.matching(NSPredicate(format: "label BEGINSWITH '냠냠 목장.'")).firstMatch
        XCTAssertTrue(desc.waitForExistence(timeout: 5), "바로 가기를 눌러도 목장이 열리지 않았다")
        XCTAssertFalse(app.staticTexts["아이가 좋아한 장난감"].exists, "부모님 화면이 닫히지 않았다")
        QA.closeToy(app)
    }

    // 소리 버튼: 누르면 꺼짐으로 바뀌고 다시 누르면 켜진다.
    func testSoundToggle() {
        let on = app.buttons["소리 켜짐"]
        XCTAssertTrue(on.exists)
        on.tap(); sleep(1)
        XCTAssertTrue(app.buttons["소리 꺼짐"].exists, "소리 버튼이 꺼짐으로 바뀌지 않았다")
        app.buttons["소리 꺼짐"].tap(); sleep(1)
        XCTAssertTrue(app.buttons["소리 켜짐"].exists, "다시 눌러도 켜지지 않았다")
    }
}
