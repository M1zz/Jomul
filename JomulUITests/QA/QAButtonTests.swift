import XCTest

/// 버튼: 마을 그림의 장난감을 하나씩 눌러 열리고, 닫으면 마을로 돌아오는지(막다른 화면 · 죽음 · 무반응) 본다.
final class QAButtonTests: XCTestCase {
    private func sweep(neighbor: Bool) {
        let app = QA.app()
        QA.launch(app)
        if neighbor { app.buttons["다음 마을"].tap(); sleep(2) }
        let screen = app.windows.firstMatch.frame
        // 해와 달은 놀이가 아니라 마을의 낮밤을 바꾸는 버튼이라 따로 본다(testSunTogglesVillage).
        let fixed: Set<String> = ["해와 달", "장난감 고르기", "부모님 화면", "소리 켜짐", "소리 꺼짐", "다음 마을", "이전 마을"]
        let names = app.buttons.allElementsBoundByIndex
            .filter { screen.contains($0.frame) && !fixed.contains($0.label) && !$0.label.isEmpty }
            .map(\.label)
        print("QAMETRIC sweep neighbor=\(neighbor) toys=\(names)")
        XCTAssertGreaterThan(names.count, 5)
        var dead: [String] = [], stuck: [String] = []
        for n in names {
            let village = QA.screen()
            app.buttons[n].firstMatch.tap()
            sleep(2)
            XCTAssertEqual(app.state, .runningForeground, "\(n) 을 눌렀더니 앱이 꺼졌다")
            if app.state != .runningForeground { QA.launch(app); continue }
            let opened = QA.diff(village, QA.screen())
            if opened < 0.25 { dead.append("\(n)(\(String(format: "%.2f", opened)))"); QA.shot("dead-\(n)", in: self); continue }
            QA.closeToy(app)
            let back = QA.diff(village, QA.screen())
            if back > 0.2 { stuck.append(n); QA.shot("stuck-\(n)", in: self); app.terminate(); QA.launch(app); if neighbor { app.buttons["다음 마을"].tap(); sleep(2) } }
        }
        print("QAMETRIC dead=\(dead) stuck=\(stuck)")
        XCTAssertTrue(dead.isEmpty, "눌러도 열리지 않는 것: \(dead)")
        XCTAssertTrue(stuck.isEmpty, "닫아도 마을로 돌아오지 않는 것: \(stuck)")
    }

    // 해와 달: 누르면 마을 하늘이 바뀌고, 다시 누르면 이어서 바뀐다(앱이 죽지 않는다).
    func testSunTogglesVillage() {
        let app = QA.app()
        QA.launch(app)
        let a = QA.screen()
        app.buttons["해와 달"].tap(); sleep(2)
        let b = QA.screen()
        QA.shot("sun-after", in: self)
        XCTAssertGreaterThan(QA.diff(a, b), 0.1, "해와 달을 눌러도 마을이 바뀌지 않았다")
        app.buttons["해와 달"].tap(); sleep(2)
        XCTAssertEqual(app.state, .runningForeground)
        XCTAssertTrue(app.buttons["냠냠 목장"].exists, "해와 달을 누른 뒤 마을이 사라졌다")
    }

    func testHomeVillageToysOpenAndClose() { sweep(neighbor: false) }
    func testToyRoomToysOpenAndClose() { sweep(neighbor: true) }

    // 부모님 화면 안의 버튼: 모두 보기 · 마을 접기/펼치기 · 닫기. (응원하기 · 선물하기는 결제라 있는지만 본다)
    func testParentsScreenButtons() {
        let app = QA.app()
        QA.launch(app)
        app.buttons["부모님 화면"].tap()
        XCTAssertTrue(QA.passGate(app))
        XCTAssertTrue(app.buttons["모두 보기"].waitForExistence(timeout: 5))
        let rowsBefore = app.staticTexts.matching(NSPredicate(format: "label ENDSWITH '분' OR label ENDSWITH '미만'")).count
        app.buttons["모두 보기"].tap(); sleep(1)
        let rowsAfter = app.staticTexts.matching(NSPredicate(format: "label ENDSWITH '분' OR label ENDSWITH '미만'")).count
        print("QAMETRIC rows before=\(rowsBefore) after=\(rowsAfter)")
        XCTAssertGreaterThan(rowsAfter, rowsBefore, "모두 보기를 눌러도 목록이 늘지 않았다")
        let toyRoom = app.buttons.matching(NSPredicate(format: "label == '장난감 방' AND value != nil")).firstMatch
        XCTAssertTrue(toyRoom.exists)
        let v0 = toyRoom.value as? String
        toyRoom.tap(); sleep(1)
        XCTAssertNotEqual(toyRoom.value as? String, v0, "마을 칸을 눌러도 펼쳐지지 않았다")
        XCTAssertTrue(app.buttons["개발자 응원하기, 기능은 그대로, 앱을 더 다듬는 데 쓰여요"].exists)
        XCTAssertTrue(app.buttons["Pro 선물하기"].exists)
        let close = app.buttons["닫기"].firstMatch
        while !close.isHittable { app.swipeUp() }
        close.tap(); sleep(1)
        XCTAssertFalse(app.buttons["모두 보기"].exists, "닫기를 눌러도 부모님 화면이 남아 있다")
    }
}
