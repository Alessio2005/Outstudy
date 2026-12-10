import XCTest
@testable import Focus

final class FunnelLogTests: XCTestCase {
    private let start = Date(timeIntervalSince1970: 1_800_000_000)
    private var cal: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Europe/Amsterdam")!
        return c
    }

    func testStepsAreRecordedOnceWithMinutesAfterFirstOpen() {
        var log = FunnelLog()
        log.begin(at: start, existingUser: false)
        XCTAssertTrue(log.mark(.appsChosen, at: start.addingTimeInterval(90)))
        XCTAssertFalse(log.mark(.appsChosen, at: start.addingTimeInterval(900)), "Een stap telt alleen de eerste keer")
        XCTAssertEqual(log.minutesAfterStart(.appsChosen), 1)
        XCTAssertEqual(log.minutesAfterStart(.firstOpen), 0)
        XCTAssertNil(log.minutesAfterStart(.firstBlockStarted))
    }

    func testActivationWithin24Hours() {
        var log = FunnelLog()
        log.begin(at: start, existingUser: false)
        log.blockCompleted(at: start.addingTimeInterval(23 * 3600))
        XCTAssertTrue(log.activatedWithin24h)

        var late = FunnelLog()
        late.begin(at: start, existingUser: false)
        late.blockCompleted(at: start.addingTimeInterval(25 * 3600))
        XCTAssertFalse(late.activatedWithin24h)
    }

    func testThirdBlockMilestone() {
        var log = FunnelLog()
        log.begin(at: start, existingUser: false)
        log.blockCompleted(at: start)
        log.blockCompleted(at: start)
        XCTAssertFalse(log.has(.thirdBlockCompleted))
        log.blockCompleted(at: start)
        XCTAssertTrue(log.has(.thirdBlockCompleted))
        XCTAssertEqual(log.blocksCompleted, 3)
    }

    func testRetentionDaysAndCap() {
        var log = FunnelLog()
        log.begin(at: start, existingUser: false)
        log.markActive(at: start, calendar: cal)
        log.markActive(at: start.addingTimeInterval(86_400), calendar: cal)
        log.markActive(at: start.addingTimeInterval(7 * 86_400), calendar: cal)
        log.markActive(at: start.addingTimeInterval(400 * 86_400), calendar: cal)
        XCTAssertEqual(log.activeDays, [0, 1, 7])
        XCTAssertTrue(log.summary.returnedDay1)
        XCTAssertTrue(log.summary.returnedDay7)
        XCTAssertFalse(log.summary.returnedDay30)
    }

    func testStartDurationsKeepTheLast20AndGiveAMedian() {
        var log = FunnelLog()
        log.begin(at: start, existingUser: false)
        for seconds in 1...25 { log.blockStarted(secondsToStart: seconds, at: start) }
        XCTAssertEqual(log.startDurations.count, FunnelLog.maxStartDurations)
        XCTAssertEqual(log.startDurations.first, 6)
        XCTAssertEqual(log.medianStartSeconds, 16)
        XCTAssertEqual(log.blocksStarted, 25)
        XCTAssertTrue(log.has(.firstBlockStarted))
    }

    func testExistingUserIsMarked() {
        var log = FunnelLog()
        log.begin(at: start, existingUser: true)
        log.begin(at: start.addingTimeInterval(100), existingUser: false)
        XCTAssertTrue(log.existingUser, "De eerste meting bepaalt het")
        XCTAssertEqual(log.startedAt, start)
    }

    /// De samenvatting die iemand zelf deelt, bevat geen datums en geen inhoud.
    func testSummaryHasNoDatesOrContent() throws {
        var log = FunnelLog()
        log.begin(at: start, existingUser: false)
        log.mark(.questionsAnswered, at: start.addingTimeInterval(30))
        log.blockStarted(secondsToStart: 8, at: start.addingTimeInterval(300))
        let text = String(data: try log.summaryJSON(), encoding: .utf8) ?? ""
        XCTAssertFalse(text.contains("2027"))
        XCTAssertFalse(text.contains("1800000000"))
        XCTAssertFalse(text.contains("startedAt"))
        XCTAssertTrue(text.contains("\"firstBlockStarted\" : 5"))
        XCTAssertTrue(text.contains("\"medianSecondsToStart\" : 8"))
    }

    func testFunnelSurvivesARoundTrip() throws {
        var log = FunnelLog()
        log.begin(at: start, existingUser: false)
        log.mark(.appsChosen, at: start)
        log.markActive(at: start)
        let decoded = try JSONDecoder().decode(FunnelLog.self, from: JSONEncoder().encode(log))
        XCTAssertEqual(decoded, log)
    }
}

final class StudyPrefsTests: XCTestCase {
    private var cal: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Europe/Amsterdam")!
        return c
    }

    private func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int, _ min: Int) -> Date {
        cal.date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: min))!
    }

    func testEveningStudentGetsTomorrowEvening() {
        let prefs = StudyPrefs(studyMoment: .evening)
        let next = prefs.suggestedNextBlock(after: date(2027, 1, 10, 15, 12), calendar: cal)
        XCTAssertEqual(next, date(2027, 1, 11, 19, 30))
    }

    func testVaryingMomentUsesSameTimeTomorrowRoundedToQuarter() {
        let prefs = StudyPrefs(studyMoment: .varies)
        let next = prefs.suggestedNextBlock(after: date(2027, 1, 10, 15, 12), calendar: cal)
        XCTAssertEqual(next, date(2027, 1, 11, 15, 0))
    }

    func testWeeklyGoalDefaultsToFiveHours() {
        XCTAssertEqual(StudyPrefs().weeklyGoal, 5)
        XCTAssertEqual(StudyPrefs(weeklyGoalHours: 10).weeklyGoal, 10)
    }

    /// Oude of onvolledige bestanden mogen nooit tot een fout leiden.
    func testEmptyFileDecodes() throws {
        let prefs = try JSONDecoder().decode(StudyPrefs.self, from: Data("{}".utf8))
        XCTAssertEqual(prefs, StudyPrefs())
    }

    func testEveryDistractionHasATip() {
        for distraction in Distraction.allCases {
            XCTAssertFalse(distraction.pickerTip.isEmpty)
            XCTAssertFalse(distraction.listName.isEmpty)
        }
    }
}
