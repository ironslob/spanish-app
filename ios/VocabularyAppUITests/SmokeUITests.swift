import XCTest

final class SmokeUITests: XCTestCase {
    private let baseArguments = ["-uiTestNow", "2027-01-04T09:00:00Z", "-uiTestTimeZone", "UTC"]

    override func setUp() {
        continueAfterFailure = false
    }

    private func launch(fixture: String? = "onboarded", extra: [String] = [], storePath: String? = nil)
        -> XCUIApplication
    {
        let app = XCUIApplication()
        var arguments = baseArguments
        if let storePath {
            arguments += ["-uiTestStorePath", storePath]
        } else {
            arguments += ["-uiTestStore", "temporary"]
        }
        if let fixture { arguments += ["-uiTestFixture", fixture] }
        app.launchArguments = arguments + extra
        app.launch()
        return app
    }

    private func element(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    private func wait(
        for id: String, in app: XCUIApplication, timeout: TimeInterval = 10, file: StaticString = #filePath,
        line: UInt = #line
    ) {
        XCTAssertTrue(
            element(app, id).waitForExistence(timeout: timeout), "expected \(id) to appear", file: file,
            line: line)
    }

    private func attach(_ app: XCUIApplication, named name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func counter(_ app: XCUIApplication) -> String { element(app, "card.counter").label }

    /// Stat rows combine title and value ("Items practised, 5"); the number is the last component.
    private func number(_ app: XCUIApplication, _ id: String) -> String {
        element(app, id).label.components(separatedBy: ", ").last ?? ""
    }

    private func startPractice(_ app: XCUIApplication) {
        wait(for: "home.practise", in: app)
        app.buttons["home.practise"].tap()
        wait(for: "card.showAnswer", in: app)
    }

    /// Reveals and rates every card until the summary appears.
    private func rateAll(_ app: XCUIApplication, rating: String = "rating.knewIt", maxCards: Int = 40) {
        for _ in 0..<maxCards {
            if app.buttons["summary.done"].exists { return }
            guard app.buttons["card.showAnswer"].waitForExistence(timeout: 5) else { break }
            app.buttons["card.showAnswer"].tap()
            let button = app.buttons[rating]
            XCTAssertTrue(button.waitForExistence(timeout: 5))
            let before = counter(app)
            button.tap()
            // Wait for the next card or the summary.
            let advanced = NSPredicate { _, _ in
                app.buttons["summary.done"].exists
                    || (self.element(app, "card.counter").exists && self.counter(app) != before)
            }
            wait(for: [expectation(for: advanced, evaluatedWith: nil)], timeout: 10)
        }
        wait(for: "summary.done", in: app)
    }

    // MARK: Required scenarios

    func testStartSessionAndCompleteToSummary() {
        let app = launch()
        startPractice(app)
        XCTAssertEqual(counter(app), "1 of up to 20")
        rateAll(app)
        XCTAssertEqual(number(app, "summary.unique"), "5")
        XCTAssertEqual(number(app, "summary.new"), "5")
        XCTAssertEqual(number(app, "summary.rating.knewIt"), "5")
        XCTAssertTrue(app.buttons["summary.practiseMore"].exists, "unlimited sessions per day are allowed")
        app.buttons["summary.practiseMore"].tap()
        wait(for: "card.showAnswer", in: app)
        rateAll(app)
        XCTAssertEqual(number(app, "summary.unique"), "5")
        XCTAssertEqual(number(app, "summary.new"), "5")
        app.buttons["summary.done"].tap()
        wait(for: "home.emptyState", in: app)
        XCTAssertTrue(app.buttons["home.practise"].isEnabled)
        XCTAssertEqual(number(app, "home.introduced"), "10")
    }

    func testRevealAndRatingGating() {
        let app = launch()
        startPractice(app)
        // Before reveal: no answer and no rating buttons anywhere in the accessibility hierarchy.
        XCTAssertFalse(element(app, "card.answer").exists)
        XCTAssertFalse(element(app, "card.back").exists)
        for id in ["rating.forgot", "rating.struggled", "rating.knewIt", "rating.alreadyKnow"] {
            XCTAssertFalse(app.buttons[id].exists, "\(id) must not exist before reveal")
        }
        let frontLabel = element(app, "card.front").label
        XCTAssertFalse(frontLabel.isEmpty)
        attach(app, named: "card-front")
        let hierarchyBefore = app.debugDescription
        XCTAssertFalse(
            hierarchyBefore.contains("meaning of"), "English must not be in the hierarchy before reveal")

        app.buttons["card.showAnswer"].tap()
        wait(for: "card.answer", in: app)
        attach(app, named: "card-back")
        for id in ["rating.forgot", "rating.struggled", "rating.knewIt"] {
            XCTAssertTrue(app.buttons[id].exists, "\(id) should exist after reveal")
        }
        XCTAssertFalse(app.buttons["rating.alreadyKnow"].exists, "Already know is calibration only")
        XCTAssertEqual(counter(app), "1 of up to 20", "revealing doesn't rate or advance")
    }

    func testDoubleTapCommitsOnce() {
        let app = launch()
        startPractice(app)
        app.buttons["card.showAnswer"].tap()
        let knew = app.buttons["rating.knewIt"]
        XCTAssertTrue(knew.waitForExistence(timeout: 5))
        knew.doubleTap()
        let next = NSPredicate { _, _ in
            self.element(app, "card.counter").exists && self.counter(app) == "2 of up to 20"
        }
        wait(for: [expectation(for: next, evaluatedWith: nil)], timeout: 10)
        // Give a stray second commit time to land, then confirm there was exactly one.
        Thread.sleep(forTimeInterval: 1)
        XCTAssertEqual(counter(app), "2 of up to 20")
        app.buttons["card.endSession"].tap()
        wait(for: "summary.done", in: app)
        XCTAssertEqual(number(app, "summary.unique"), "1")
        XCTAssertEqual(number(app, "summary.rating.knewIt"), "1")
    }

    func testSaveFailureShowsRetrySaveAndRecovers() {
        let app = launch(extra: ["-uiTestFailNextSave"])
        startPractice(app)
        app.buttons["card.showAnswer"].tap()
        app.buttons["rating.knewIt"].tap()
        wait(for: "card.saveFailed", in: app)
        XCTAssertEqual(counter(app), "1 of up to 20", "the card stays visible")
        XCTAssertTrue(element(app, "card.answer").exists)
        XCTAssertFalse(app.buttons["rating.knewIt"].isEnabled, "ratings are disabled while a save is pending")
        app.buttons["card.retrySave"].tap()
        let recovered = NSPredicate { _, _ in
            self.element(app, "card.counter").exists && self.counter(app) == "2 of up to 20"
        }
        wait(for: [expectation(for: recovered, evaluatedWith: nil)], timeout: 10)
        XCTAssertFalse(element(app, "card.saveFailed").exists)
    }

    func testResumeAfterTermination() {
        let path = NSTemporaryDirectory() + "resume-\(UUID().uuidString)"
        let first = launch(storePath: path)
        startPractice(first)
        first.buttons["card.showAnswer"].tap()
        wait(for: "card.answer", in: first)
        let term = element(first, "card.front").label
        first.terminate()

        let second = launch(fixture: nil, storePath: path)
        wait(for: "home.activeSession", in: second)
        second.buttons["home.resume"].tap()
        wait(for: "card.answer", in: second)
        XCTAssertEqual(element(second, "card.front").label, term, "the same card returns")
        XCTAssertEqual(counter(second), "1 of up to 20")
        XCTAssertTrue(second.buttons["rating.knewIt"].exists, "the reveal state was restored")
    }

    // MARK: M2 and M3 scenarios

    func testNoEligibleWorkExplainsAndDisablesPractise() {
        let app = launch(fixture: "allIntroduced")
        wait(for: "home.allIntroduced", in: app)
        XCTAssertFalse(app.buttons["home.practise"].isEnabled)
        XCTAssertFalse(element(app, "home.emptyState").exists)
    }

    func testEmptyStateCopyWhenNothingIsDueButNewWordsAreAllowed() {
        let app = launch()
        wait(for: "home.emptyState", in: app)
        XCTAssertEqual(
            element(app, "home.emptyState").label, "Nothing due. Come back later or learn a few new words.")
        XCTAssertTrue(app.buttons["home.practise"].isEnabled)
    }

    func testBacklogSessionStopsAtTwentyRatedPresentations() {
        let app = launch(fixture: "dueItems")
        wait(for: "home.due", in: app)
        XCTAssertEqual(number(app, "home.due"), "25")
        startPractice(app)
        rateAll(app, maxCards: 25)
        XCTAssertEqual(number(app, "summary.unique"), "20")
        XCTAssertEqual(number(app, "summary.new"), "0", "a backlog pauses new words")
        XCTAssertTrue(app.buttons["summary.practiseMore"].exists, "five reviews remain due")
    }

    func testOnboardingThroughCalibrationToACompletedSession() {
        let app = launch(fixture: nil)
        wait(for: "onboarding.question", in: app)
        app.buttons["onboarding.knowSome"].tap()
        wait(for: "card.showAnswer", in: app)
        XCTAssertEqual(counter(app), "1 of 12")
        XCTAssertTrue(
            app.buttons["rating.alreadyKnow"].exists, "Already know appears before reveal in calibration")
        XCTAssertFalse(element(app, "card.answer").exists)
        app.buttons["rating.alreadyKnow"].tap()
        let second = NSPredicate { _, _ in
            self.element(app, "card.counter").exists && self.counter(app) == "2 of 12"
        }
        wait(for: [expectation(for: second, evaluatedWith: nil)], timeout: 10)
        app.buttons["card.showAnswer"].tap()
        wait(for: "card.answer", in: app)
        XCTAssertEqual(app.buttons["rating.forgot"].label, "Don't know")
        XCTAssertFalse(app.buttons["rating.alreadyKnow"].exists)
        app.buttons["rating.knewIt"].tap()
        let third = NSPredicate { _, _ in
            self.element(app, "card.counter").exists && self.counter(app) == "3 of 12"
        }
        wait(for: [expectation(for: third, evaluatedWith: nil)], timeout: 10)
        rateAll(app)
        XCTAssertEqual(number(app, "summary.unique"), "12")
        app.buttons["summary.done"].tap()
        wait(for: "home.practise", in: app)
        XCTAssertEqual(number(app, "home.introduced"), "12")
    }

    func testSkipAndStartSimple() {
        let app = launch(fixture: nil)
        wait(for: "onboarding.question", in: app)
        app.buttons["onboarding.knowSome"].tap()
        wait(for: "card.skipCalibration", in: app)
        app.buttons["card.skipCalibration"].tap()
        wait(for: "summary.done", in: app)
        app.buttons["summary.done"].tap()
        wait(for: "home.practise", in: app)
        XCTAssertFalse(element(app, "onboarding.question").exists, "onboarding is asked once")
    }

    func testBeginnerGoesStraightToHome() {
        let app = launch(fixture: nil)
        wait(for: "onboarding.question", in: app)
        app.buttons["onboarding.beginner"].tap()
        wait(for: "home.practise", in: app)
        XCTAssertEqual(number(app, "home.introduced"), "0")
    }

    func testStartOverClearsProgressAndReturnsToOnboarding() {
        let app = launch()
        wait(for: "home.practise", in: app)
        startPractice(app)
        app.buttons["card.showAnswer"].tap()
        app.buttons["rating.knewIt"].tap()
        let next = NSPredicate { _, _ in
            self.element(app, "card.counter").exists && self.counter(app) == "2 of up to 20"
        }
        wait(for: [expectation(for: next, evaluatedWith: nil)], timeout: 10)
        app.buttons["card.endSession"].tap()
        wait(for: "summary.done", in: app)
        app.buttons["summary.done"].tap()
        wait(for: "home.startOver", in: app)
        XCTAssertEqual(number(app, "home.introduced"), "1")

        app.buttons["home.startOver"].tap()
        let confirm = app.buttons["Delete progress"]
        XCTAssertTrue(confirm.waitForExistence(timeout: 5))
        app.buttons["Cancel"].tap()
        wait(for: "home.practise", in: app)
        XCTAssertEqual(number(app, "home.introduced"), "1", "cancelling keeps progress")

        app.buttons["home.startOver"].tap()
        let confirmAgain = app.buttons["Delete progress"]
        XCTAssertTrue(confirmAgain.waitForExistence(timeout: 5))
        confirmAgain.tap()
        wait(for: "onboarding.question", in: app)
        app.buttons["onboarding.beginner"].tap()
        wait(for: "home.practise", in: app)
        XCTAssertEqual(number(app, "home.introduced"), "0")
        XCTAssertEqual(number(app, "home.due"), "0")
    }

    func testAccessibilityAuditOnHomeAndCard() throws {
        let app = launch()
        wait(for: "home.practise", in: app)
        try audit(app, screen: "home")
        startPractice(app)
        try audit(app, screen: "card front")
        app.buttons["card.showAnswer"].tap()
        wait(for: "card.answer", in: app)
        try audit(app, screen: "card back")
    }

    private func audit(_ app: XCUIApplication, screen: String) throws {
        try app.performAccessibilityAudit { issue in
            NSLog(
                "AUDIT[\(screen)] \(issue.auditType) \(issue.compactDescription) element=\(issue.element?.debugDescription ?? "nil")"
            )
            return false
        }
    }
}
