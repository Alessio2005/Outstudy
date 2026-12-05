import XCTest
@testable import Focus

final class InputLimitsTests: XCTestCase {
    func testClampKeepsShortText() {
        XCTAssertEqual(InputLimits.clamp("Statistiek", to: InputLimits.subject), "Statistiek")
    }

    func testClampCutsLongText() {
        let long = String(repeating: "a", count: 200)
        XCTAssertEqual(InputLimits.clamp(long, to: InputLimits.task).count, InputLimits.task)
    }

    func testClampCountsEmojiAsOneCharacter() {
        let emoji = String(repeating: "👩‍🎓", count: 40)
        let clamped = InputLimits.clamp(emoji, to: InputLimits.nickname)
        XCTAssertEqual(clamped.count, InputLimits.nickname)
        XCTAssertTrue(clamped.allSatisfy { $0 == "👩‍🎓" })
    }

    func testCleanTrimsThenClamps() {
        XCTAssertEqual(InputLimits.clean("  Sam \n", to: InputLimits.nickname), "Sam")
    }

    func testAgreedLimits() {
        XCTAssertEqual(InputLimits.nickname, 30)
        XCTAssertEqual(InputLimits.task, 150)
        XCTAssertEqual(InputLimits.subject, 60)
        XCTAssertEqual(InputLimits.note, 500)
        XCTAssertEqual(InputLimits.listName, 40)
    }
}

final class ScheduleValidationTests: XCTestCase {
    private func rule(_ sh: Int, _ sm: Int, _ eh: Int, _ em: Int, days: Set<Int> = [2]) -> FocusRule {
        var r = FocusRule(name: "Test", kind: .schedule)
        r.startHour = sh; r.startMinute = sm; r.endHour = eh; r.endMinute = em
        r.weekdays = days
        return r
    }

    func testShortScheduleIsRejected() {
        let r = rule(9, 0, 9, 10)
        XCTAssertEqual(r.scheduleDurationMinutes, 10)
        XCTAssertNotNil(r.scheduleProblem)
    }

    func testFifteenMinutesIsAllowed() {
        XCTAssertNil(rule(9, 0, 9, 15).scheduleProblem)
    }

    func testEqualStartAndEndIsRejected() {
        XCTAssertEqual(rule(9, 0, 9, 0).scheduleDurationMinutes, 0)
        XCTAssertNotNil(rule(9, 0, 9, 0).scheduleProblem)
    }

    func testOvernightScheduleCountsIntoNextDay() {
        let r = rule(23, 50, 0, 10)
        XCTAssertEqual(r.scheduleDurationMinutes, 20)
        XCTAssertNil(r.scheduleProblem)
    }

    func testShortOvernightScheduleIsRejected() {
        XCTAssertNotNil(rule(23, 55, 0, 5).scheduleProblem)
    }

    func testNoWeekdaysIsRejected() {
        XCTAssertNotNil(rule(9, 0, 10, 0, days: []).scheduleProblem)
    }

    func testDailyLimitHasNoScheduleProblem() {
        XCTAssertNil(FocusRule(name: "Limiet", kind: .dailyLimit).scheduleProblem)
    }
}

final class PrivacyTextTests: XCTestCase {
    func testNotificationHidesTaskByDefault() {
        let body = PrivacyText.focusRoundBody(round: 2, task: "Hoofdstuk 3 samenvatten", showTask: false)
        XCTAssertFalse(body.contains("Hoofdstuk"))
        XCTAssertTrue(body.contains("Ronde 2"))
    }

    func testNotificationShowsTaskWhenAllowed() {
        let body = PrivacyText.focusRoundBody(round: 2, task: "Hoofdstuk 3 samenvatten", showTask: true)
        XCTAssertTrue(body.contains("Hoofdstuk 3 samenvatten"))
    }

    func testShieldHidesTask() {
        let lines = PrivacyText.shieldLines(task: "Geheim", minutesLeft: 5, isPomodoro: false, strict: true, showTask: false)
        XCTAssertFalse(lines.joined().contains("Geheim"))
        XCTAssertEqual(lines, ["Nog 5 min tot het einde."])
    }

    func testShieldShowsTaskWhenAllowed() {
        let lines = PrivacyText.shieldLines(task: "Geheim", minutesLeft: 5, isPomodoro: true, strict: false, showTask: true)
        XCTAssertEqual(lines.first, "Taak: Geheim")
        XCTAssertEqual(lines.count, 3)
    }

    func testShowTaskNameIsOffByDefault() {
        FocusShared.wipe()
        XCTAssertFalse(FocusShared.showTaskName)
    }
}

final class LocalFilesTests: XCTestCase {
    func testExportIsReplacedAndRemoved() throws {
        let first = try LocalFiles.writeExport(Data("een".utf8))
        let second = try LocalFiles.writeExport(Data("twee".utf8))
        XCTAssertEqual(first, second)
        XCTAssertEqual(try String(contentsOf: second, encoding: .utf8), "twee")
        try LocalFiles.removeExports()
        XCTAssertFalse(FileManager.default.fileExists(atPath: second.path))
    }

    func testRemoveAllFilesEmptiesFolder() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try LocalFiles.prepareFolder(folder)
        try LocalFiles.write(Data("{}".utf8), to: folder.appendingPathComponent("profile.json"))
        try LocalFiles.write(Data("[]".utf8), to: folder.appendingPathComponent("notes.json"))
        XCTAssertEqual(LocalFiles.removeAllFiles(in: folder), [])
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: folder.path), [])
    }

    func testSharedWipeLeavesNothing() {
        FocusShared.showTaskName = true
        FocusShared.sessionAttempts = 3
        XCTAssertEqual(FocusShared.wipe(), [])
        XCTAssertFalse(FocusShared.showTaskName)
        XCTAssertEqual(FocusShared.sessionAttempts, 0)
    }
}

final class RewardsAndPlanTests: XCTestCase {
    func testStoppedSessionEarnsNothing() {
        XCTAssertEqual(Rewards.sessionReward(focusedMinutes: 45, blockedAttempts: 0, completed: false), SessionReward.none)
    }

    func testCleanBonus() {
        XCTAssertEqual(Rewards.sessionReward(focusedMinutes: 50, blockedAttempts: 0, completed: true).xp, 60)
        XCTAssertEqual(Rewards.sessionReward(focusedMinutes: 50, blockedAttempts: 1, completed: true).xp, 50)
    }

    func testPomodoroPhases() {
        let plan = SessionPlan(focusMinutes: 25, breakMinutes: 5, rounds: 2)
        XCTAssertEqual(plan.totalMinutes, 55)
        XCTAssertTrue(plan.phase(at: 60).isFocus)
        XCTAssertFalse(plan.phase(at: 26 * 60).isFocus)
        XCTAssertTrue(plan.phase(at: 55 * 60).finished)
        XCTAssertEqual(plan.focusedSeconds(at: 55 * 60), 50 * 60)
    }
}
