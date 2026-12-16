import XCTest

/// 저장: 바꾼 것이 앱을 강제로 끄고 다시 켠 뒤에도 남는가(한국어 고정).
final class QASaveTests: XCTestCase {
    var app: XCUIApplication!

    override func setUp() {
        continueAfterFailure = false
        app = QA.app()
        QA.launch(app)
    }

    private func relaunch() {
        app.terminate()
        QA.launch(app)
    }

    private func openParents() {
        app.buttons["부모님 화면"].tap()
        XCTAssertTrue(QA.passGate(app), "부모 확인을 지나지 못했다")
        XCTAssertTrue(app.staticTexts["아이가 좋아한 장난감"].waitForExistence(timeout: 5))
    }

    private func totalMinutes() -> Int? {
        let t = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH '모두 '")).firstMatch
        guard t.waitForExistence(timeout: 3) else { return nil }
        // "모두 1시간 5분 놀았어요" 도 셈한다.
        let l = t.label
        var total = 0
        if let r = l.range(of: #"(\d+)시간"#, options: .regularExpression) { total += 60 * Int(l[r].dropLast(2))! }
        if let r = l.range(of: #"(\d+)분"#, options: .regularExpression) { total += Int(l[r].dropLast())! }
        print("QAMETRIC total label=\(l) -> \(total)")
        return total
    }

    // 소리를 끈 설정이 다시 켠 뒤에도 꺼져 있다.
    func testSoundOffPersists() {
        if app.buttons["소리 꺼짐"].exists { app.buttons["소리 꺼짐"].tap(); sleep(1) }
        app.buttons["소리 켜짐"].tap(); sleep(1)
        XCTAssertTrue(app.buttons["소리 꺼짐"].exists)
        relaunch()
        let kept = app.buttons["소리 꺼짐"].exists
        if kept { app.buttons["소리 꺼짐"].tap() } // 되돌린다
        XCTAssertTrue(kept, "소리를 끄고 다시 켰더니 소리가 켜져 있다")
    }

    // 논 시간이 다시 켠 뒤 부모님 화면에 더해져 있다.
    func testPlayTimeRecordedAfterRelaunch() {
        openParents()
        guard let before = totalMinutes() else { return XCTFail("놀이 시간 합계가 보이지 않는다") }
        app.buttons["닫기"].firstMatch.tap(); sleep(1)
        app.buttons["퐁당 연못"].tap()
        sleep(2)
        for _ in 0..<14 { QA.tap(app, 0.5, 0.55); sleep(5) }   // 약 75초 논다
        QA.closeToy(app)
        relaunch()
        openParents()
        guard let after = totalMinutes() else { return XCTFail("다시 켠 뒤 놀이 시간 합계가 보이지 않는다") }
        XCTAssertGreaterThanOrEqual(after, before + 1, "1분 넘게 놀고 다시 켰는데 합계가 \(before)분 → \(after)분")
        app.buttons["모두 보기"].tap(); sleep(1)
        let pond = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH '퐁당 연못'")).firstMatch
        XCTAssertTrue(pond.waitForExistence(timeout: 3), "모두 보기에 퐁당 연못이 없다")
    }

    // '마을 전부 열어 두기' 를 켜면 이웃 마을이 늘고, 다시 켠 뒤에도 켜져 있다.
    func testOpenAllVillagesSwitchPersists() {
        let villageNames = ["장난감 방", "아기 방", "배움 마당", "만들기 공방", "물과 바람", "돌봄 마을", "놀이 마당", "별밤 마을", "소꿉 마을", "장난감 가게", "악기 마을"]
        _ = villageNames
        func shownVillages() -> Int {
            // '다음 마을' 을 몇 번 누를 수 있는지 센다 = 보이는 이웃 마을 수. 센 뒤 처음 마을로 되돌아간다.
            var n = 0
            while n < 15, app.buttons["다음 마을"].exists, app.buttons["다음 마을"].isHittable {
                app.buttons["다음 마을"].tap(); usleep(900_000); n += 1
            }
            relaunch()
            return n
        }
        let before = shownVillages()
        openParents()
        let sw = app.switches["마을 전부 열어 두기"]
        while !sw.isHittable { app.swipeUp(velocity: .slow) }
        let wasOn = (sw.value as? String) == "1"
        if !wasOn { sw.coordinate(withNormalizedOffset: CGVector(dx: 0.93, dy: 0.5)).tap(); sleep(1) }
        XCTAssertEqual(sw.value as? String, "1", "스위치가 켜지지 않았다")
        relaunch()
        let afterCount = shownVillages()
        openParents()
        let sw2 = app.switches["마을 전부 열어 두기"]
        while !sw2.isHittable { app.swipeUp(velocity: .slow) }
        let kept = (sw2.value as? String) == "1"
        if !wasOn { sw2.coordinate(withNormalizedOffset: CGVector(dx: 0.93, dy: 0.5)).tap(); sleep(1) } // 되돌린다
        print("QAMETRIC villages before=\(before) after=\(afterCount)")
        XCTAssertTrue(kept, "다시 켰더니 스위치가 꺼져 있다")
        XCTAssertGreaterThan(afterCount, before, "마을 전부 열어 두기를 켜도 이웃 마을 수가 늘지 않았다(\(before) → \(afterCount))")
    }
}
