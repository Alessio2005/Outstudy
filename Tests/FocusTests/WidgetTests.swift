import XCTest
@testable import Focus

/// Cijfers voor de widget "Studieweek" en het startverzoek van de widgetknop.
final class WidgetTests: XCTestCase {
    private var calendar: Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Europe/Amsterdam")!
        cal.firstWeekday = 2 // maandag
        return cal
    }

    private func date(_ day: Int, _ hour: Int) -> Date {
        // December 2026: maandag 7 t/m zondag 13.
        calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour))!
    }

    func testWeekTotalsPerDayAndOnlyThisWeek() {
        let now = date(10, 15) // donderdag
        let snapshot = WidgetSnapshot.make(
            sessions: [(date(7, 9), 50), (date(7, 20), 25), (date(9, 10), 45), (date(6, 10), 90)],
            now: now, calendar: calendar, last: nil, activeStart: nil, activeEnd: nil
        )
        XCTAssertEqual(snapshot.weekStart, date(7, 0))
        XCTAssertEqual(snapshot.dayMinutes, [75, 0, 45, 0, 0, 0, 0])
        XCTAssertEqual(snapshot.weekMinutes, 120)
        XCTAssertEqual(snapshot.daysStudied, 2)
        XCTAssertEqual(snapshot.todayIndex(at: now, calendar: calendar), 3)
        XCTAssertEqual(snapshot.progress, 2.0 / 7, accuracy: 0.0001)
    }

    func testRingFollowsGoalWhenThereIsOne() {
        var snapshot = WidgetSnapshot.make(sessions: [(date(7, 9), 300)], now: date(8, 9), calendar: calendar,
                                           goalMinutes: 600, last: nil, activeStart: nil, activeEnd: nil)
        XCTAssertEqual(snapshot.progress, 0.5, accuracy: 0.0001)
        snapshot.dayMinutes[1] = 600
        XCTAssertEqual(snapshot.progress, 1)
    }

    func testNewWeekStartsEmptyAndFinishedBlockDisappears() {
        let snapshot = WidgetSnapshot.make(
            sessions: [(date(8, 9), 60)], now: date(8, 10), calendar: calendar,
            last: LastBlock(task: "", subject: "", plan: SessionPlan(focusMinutes: 25, breakMinutes: 5, rounds: 4),
                            listID: UUID(), strict: false),
            activeStart: date(8, 10), activeEnd: date(8, 12)
        )
        XCTAssertTrue(snapshot.isActive)
        XCTAssertEqual(snapshot.lastBlockMinutes, 25)
        XCTAssertEqual(snapshot.lastBlockRounds, 4)

        let later = snapshot.current(at: date(8, 13), calendar: calendar)
        XCTAssertFalse(later.isActive)
        XCTAssertEqual(later.weekMinutes, 60)

        let nextWeek = snapshot.current(at: date(14, 9), calendar: calendar)
        XCTAssertEqual(nextWeek.weekMinutes, 0)
        XCTAssertEqual(nextWeek.weekStart, date(14, 0))
        XCTAssertEqual(nextWeek.lastBlockMinutes, 25, "Herhalen blijft mogelijk in een nieuwe week")
    }

    func testRepeatRequestIsTakenOnceAndExpires() {
        WidgetBridge.requestRepeat(at: Date())
        XCTAssertTrue(WidgetBridge.takeRepeatRequest())
        XCTAssertFalse(WidgetBridge.takeRepeatRequest(), "Een verzoek start maar één blok")

        WidgetBridge.requestRepeat(at: Date().addingTimeInterval(-600))
        XCTAssertFalse(WidgetBridge.takeRepeatRequest(), "Een oud verzoek start niets meer")
    }

    func testLiveActivityTextsAreTranslated() {
        AppLanguage.set("en")
        defer { AppLanguage.set(nil) }
        XCTAssertEqual(L("\(2) keer teruggegaan naar je taak"), "Back to your task 2 times")
        XCTAssertEqual(L("\(1) keer teruggegaan naar je taak"), "Back to your task once")
        XCTAssertEqual(WidgetFormat.block(minutes: 25, rounds: 4), "4 × 25 min")
    }
}
