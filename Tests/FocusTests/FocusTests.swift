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

final class LeaderboardScoreTests: XCTestCase {
    private var cal: Calendar {
        var c = Calendar(identifier: .iso8601)
        c.timeZone = TimeZone(identifier: "Europe/Amsterdam")!
        return c
    }

    private func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 10) -> Date {
        cal.date(from: DateComponents(year: y, month: m, day: d, hour: h))!
    }

    private func session(_ start: Date, minutes: Int, attempts: Int = 0, completed: Bool = true) -> StudySession {
        StudySession(startedAt: start, endedAt: start.addingTimeInterval(Double(minutes) * 60),
                     plannedFocusMinutes: minutes, focusedMinutes: minutes,
                     task: "Geheime taak", subject: "Statistiek", listName: "Sociale media",
                     strict: false, attempts: attempts, completed: completed,
                     reward: Rewards.sessionReward(focusedMinutes: minutes, blockedAttempts: attempts, completed: completed))
    }

    func testOnlyCompletedSessionsOfThisIsoWeekCount() {
        // Week van maandag 30 november 2026 t/m zondag 6 december 2026.
        let sessions = [
            session(date(2026, 11, 30), minutes: 50),
            session(date(2026, 12, 6, 22), minutes: 25, attempts: 7),
            session(date(2026, 12, 2), minutes: 40, completed: false),
            session(date(2026, 11, 29), minutes: 90),   // zondag ervoor
            session(date(2026, 12, 7), minutes: 30),    // maandag erna
        ]
        let score = LeaderboardScore.make(from: sessions, weekOf: date(2026, 12, 5), calendar: cal)
        XCTAssertEqual(score, LeaderboardScore(week: "2026-11-30", focusMinutes: 75, completedBlocks: 2))
    }

    func testAttemptsDoNotChangeTheScore() {
        let clean = LeaderboardScore.make(from: [session(date(2026, 12, 1), minutes: 50, attempts: 0)],
                                          weekOf: date(2026, 12, 1), calendar: cal)
        let tried = LeaderboardScore.make(from: [session(date(2026, 12, 1), minutes: 50, attempts: 12)],
                                          weekOf: date(2026, 12, 1), calendar: cal)
        XCTAssertEqual(clean, tried, "Schermtijd-pogingen (Family Controls) mogen het leaderboard niet beïnvloeden")
    }

    func testMinutesAreCapped() {
        let huge = session(date(2026, 12, 1), minutes: 20_000)
        let score = LeaderboardScore.make(from: [huge], weekOf: date(2026, 12, 1), calendar: cal)
        XCTAssertEqual(score.focusMinutes, LeaderboardScore.maxMinutesPerWeek)
    }

    func testJSONContainsOnlyAllowedKeys() throws {
        let score = LeaderboardScore.make(from: [session(date(2026, 12, 1), minutes: 50, attempts: 3)],
                                          weekOf: date(2026, 12, 1), calendar: cal)
        let data = try JSONEncoder().encode(score)
        let object = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        XCTAssertEqual(Set(object.keys), ["week", "focus_minutes", "completed_blocks"])
        let text = String(decoding: data, as: UTF8.self)
        XCTAssertFalse(text.contains("Geheime taak"))
        XCTAssertFalse(text.contains("Statistiek"))
        XCTAssertFalse(text.contains("Sociale media"))
    }
}

final class AppLinksTests: XCTestCase {
    func testLinksUseHTTPS() {
        for url in [AppLinks.privacyPolicy, AppLinks.support, AppLinks.terms] {
            XCTAssertEqual(url.scheme, "https")
        }
    }
}
