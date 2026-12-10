import XCTest
@testable import Focus

/// Weekberekeningen voor Vandaag en Plannen.
final class PlanningTests: XCTestCase {
    private var cal: Calendar { WeekPlan.calendar }

    private func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 12, _ min: Int = 0) -> Date {
        cal.date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: min))!
    }

    private func rule(_ start: Int, _ end: Int, days: Set<Int>, enabled: Bool = true) -> FocusRule {
        FocusRule(name: "Blok", kind: .schedule, isEnabled: enabled, // l10n-ok
                  startHour: start, startMinute: 0, endHour: end, endMinute: 0, weekdays: days)
    }

    func testWeekStartsOnMonday() {
        // Donderdag 10 december 2026 → maandag 7 december.
        let start = WeekPlan.weekStart(for: date(2026, 12, 10))
        XCTAssertEqual(cal.component(.weekday, from: start), 2)
        XCTAssertEqual(cal.component(.day, from: start), 7)
        XCTAssertEqual(WeekPlan.days(of: date(2026, 12, 13)).count, 7)
        // Zondag hoort nog bij dezelfde week.
        XCTAssertEqual(WeekPlan.weekStart(for: date(2026, 12, 13)), start)
    }

    func testBlocksOnlyOnChosenEnabledDays() {
        let rules = [rule(9, 11, days: [2]), rule(14, 15, days: [2], enabled: false), rule(9, 10, days: [3])]
        let monday = date(2026, 12, 7)
        let blocks = WeekPlan.blocks(on: monday, rules: rules)
        XCTAssertEqual(blocks.count, 1)
        XCTAssertEqual(blocks.first?.minutes, 120)
    }

    func testNextBlockIsRunningOrUpcoming() {
        let rules = [rule(9, 11, days: [2, 4])]
        // Maandag 10:00: het blok loopt nu.
        let running = WeekPlan.nextBlock(after: date(2026, 12, 7, 10), rules: rules)
        XCTAssertEqual(running?.isNow(date(2026, 12, 7, 10)), true)
        // Maandag 12:00: volgende is woensdag 9:00.
        let next = WeekPlan.nextBlock(after: date(2026, 12, 7, 12), rules: rules)
        XCTAssertEqual(next.map { cal.component(.weekday, from: $0.start) }, 4)
        XCTAssertNil(WeekPlan.nextBlock(rules: []))
    }

    func testPlannedAndStudiedMinutes() {
        XCTAssertEqual(WeekPlan.plannedMinutesPerWeek(rules: [rule(9, 11, days: [2, 3, 4]), rule(9, 10, days: [2], enabled: false)]), 360)

        func session(_ start: Date, _ minutes: Int) -> StudySession {
            StudySession(startedAt: start, endedAt: start.addingTimeInterval(Double(minutes * 60)),
                         plannedFocusMinutes: minutes, focusedMinutes: minutes, task: "", subject: "",
                         listName: "", strict: false, attempts: 0, completed: true, reward: .none)
        }
        let sessions = [session(date(2026, 12, 7), 50), session(date(2026, 12, 13, 20), 25), session(date(2026, 12, 6), 90)]
        XCTAssertEqual(WeekPlan.studiedMinutes(in: sessions, weekOf: date(2026, 12, 10)), 75)
    }

    func testExamCountdown() {
        let now = date(2026, 12, 10, 18)
        XCTAssertEqual(Exam(subject: "S", date: date(2026, 12, 10, 9)).daysUntil(from: now), 0)
        XCTAssertEqual(Exam(subject: "S", date: date(2026, 12, 11, 9)).daysUntil(from: now), 1)
        XCTAssertEqual(Exam(subject: "S", date: date(2026, 12, 22, 9)).daysUntil(from: now), 12)
        XCTAssertFalse(Exam(subject: "S", date: date(2026, 12, 9, 9)).isUpcoming(from: now))
    }
}
