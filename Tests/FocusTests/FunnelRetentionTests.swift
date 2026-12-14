import UserNotifications
import XCTest
@testable import Focus

/// De lokale funnel (schema 2): idempotent, begrensd, achterwaarts leesbaar en zonder inhoud.
final class FunnelReliabilityTests: XCTestCase {
    private let start = Date(timeIntervalSince1970: 1_800_000_000)
    private let day: TimeInterval = 86_400
    private var cal: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Europe/Amsterdam")!
        return c
    }

    private func begun() -> FunnelLog {
        var log = FunnelLog()
        log.begin(at: start, existingUser: false)
        return log
    }

    // MARK: Bestaande bestanden en gebruikers

    /// Een `funnel.json` van vóór schema 2 heeft alleen de oude velden. Die moet blijven laden, anders
    /// zou `AppStore.read` het bestand als onleesbaar wegzetten en de meting kwijt zijn.
    func testFileFromBeforeSchema2StillLoads() throws {
        let old = #"{"startedAt":790000000,"existingUser":true,"steps":{"firstOpen":790000000},"activeDays":[0,1],"blocksStarted":2,"blocksCompleted":1,"startDurations":[7]}"#
        let log = try JSONDecoder().decode(FunnelLog.self, from: Data(old.utf8))
        XCTAssertTrue(log.existingUser)
        XCTAssertEqual(log.blocksStarted, 2)
        XCTAssertEqual(log.activeDays, [0, 1])
        XCTAssertEqual(log.blocksEndedEarly, 0)
        XCTAssertTrue(log.onboardingReached.isEmpty)
        XCTAssertTrue(log.paywall.isEmpty)
    }

    func testEmptyFileDecodesToAnEmptyLog() throws {
        let log = try JSONDecoder().decode(FunnelLog.self, from: Data("{}".utf8))
        XCTAssertEqual(log, FunnelLog())
    }

    func testNewFieldsSurviveARoundTrip() throws {
        var log = begun()
        log.noteOnboardingReached(3)
        log.noteOnboardingLeft(3, answered: false)
        log.blockCompleted(at: start, focusedMinutes: 25, calendar: cal)
        log.record(.viewed(moment: "addExam", variant: "a"), at: start)
        log.blockEndedEarly()
        log.startFailed()
        let decoded = try JSONDecoder().decode(FunnelLog.self, from: JSONEncoder().encode(log))
        XCTAssertEqual(decoded, log)
    }

    // MARK: Datumgrenzen

    func testAClockThatRunsBackwardsDoesNotCreateANegativeDay() {
        var log = begun()
        log.markActive(at: start.addingTimeInterval(-3 * day), calendar: cal)
        XCTAssertTrue(log.activeDays.isEmpty)
        log.markActive(at: start, calendar: cal)
        XCTAssertEqual(log.activeDays, [0])
    }

    func testWeekBoundariesAndTheTwelveWeekCap() {
        var log = begun()
        log.blockCompleted(at: start.addingTimeInterval(6 * day), focusedMinutes: 30, calendar: cal)   // dag 6: week 0
        log.blockCompleted(at: start.addingTimeInterval(7 * day), focusedMinutes: 20, calendar: cal)   // dag 7: week 1
        log.blockCompleted(at: start.addingTimeInterval(8 * day), focusedMinutes: 10, calendar: cal)   // dag 8: week 1
        log.blockCompleted(at: start.addingTimeInterval(120 * day), focusedMinutes: 99, calendar: cal) // te laat om te volgen
        XCTAssertEqual(log.completedPerWeek, [0: 1, 1: 2])
        XCTAssertEqual(log.minutesPerWeek, [0: 30, 1: 30])
        XCTAssertEqual(log.blocksCompleted, 4, "De totaalteller blijft wel doortellen")
        XCTAssertEqual(log.summary.completedBlocksPerWeek, [1, 2])
        XCTAssertEqual(log.summary.focusedMinutesPerWeek, [30, 30])
    }

    func testEmptyWeeksInTheMiddleAreZero() {
        var log = begun()
        log.blockCompleted(at: start, focusedMinutes: 25, calendar: cal)
        log.blockCompleted(at: start.addingTimeInterval(15 * day), focusedMinutes: 25, calendar: cal)
        XCTAssertEqual(log.summary.completedBlocksPerWeek, [1, 0, 1])
    }

    func testNegativeMinutesDoNotLowerTheTotal() {
        var log = begun()
        log.blockCompleted(at: start, focusedMinutes: -50, calendar: cal)
        XCTAssertEqual(log.minutesPerWeek[0], 0)
    }

    func testReturnWithinSevenDaysAndThirdBlockWithinSevenDays() {
        var log = begun()
        XCTAssertFalse(log.returnedWithin7Days)
        log.markActive(at: start.addingTimeInterval(3 * day), calendar: cal)
        XCTAssertTrue(log.returnedWithin7Days, "Dag 3 telt voor terugkeer binnen een week, ook al is het niet dag 1 of 7")
        XCTAssertFalse(log.summary.returnedDay1)

        var late = begun()
        late.markActive(at: start.addingTimeInterval(8 * day), calendar: cal)
        XCTAssertFalse(late.returnedWithin7Days)

        var third = begun()
        for _ in 0..<2 { third.blockCompleted(at: start, calendar: cal) }
        third.blockCompleted(at: start.addingTimeInterval(7 * day - 60), calendar: cal)
        XCTAssertTrue(third.thirdBlockWithin7Days)

        var tooLate = begun()
        for _ in 0..<2 { tooLate.blockCompleted(at: start, calendar: cal) }
        tooLate.blockCompleted(at: start.addingTimeInterval(7 * day), calendar: cal)
        XCTAssertFalse(tooLate.thirdBlockWithin7Days, "Precies zeven dagen erna valt buiten de eerste week")
    }

    // MARK: Onboarding per stap

    func testOnboardingStepsAreIdempotent() {
        var log = begun()
        for _ in 0..<3 { log.noteOnboardingReached(4) }
        XCTAssertEqual(log.onboardingReached, [4])
        for _ in 0..<3 { log.noteOnboardingLeft(4, answered: true) }
        XCTAssertEqual(log.onboardingAnswered, [4])
        XCTAssertTrue(log.onboardingSkipped.isEmpty)
    }

    func testTheLastAnswerStateWins() {
        var log = begun()
        log.noteOnboardingLeft(5, answered: false)
        XCTAssertEqual(log.onboardingSkipped, [5])
        // Terug, alsnog beantwoord.
        log.noteOnboardingLeft(5, answered: true)
        XCTAssertEqual(log.onboardingAnswered, [5])
        XCTAssertTrue(log.onboardingSkipped.isEmpty)
    }

    func testOnboardingNumbersOutsideTheThirteenStepsAreIgnored() {
        var log = begun()
        log.noteOnboardingReached(0)
        log.noteOnboardingReached(14)
        log.noteOnboardingLeft(-1, answered: true)
        XCTAssertTrue(log.onboardingReached.isEmpty)
        XCTAssertTrue(log.onboardingAnswered.isEmpty)
    }

    func testSummaryListsOnboardingStepsSorted() {
        var log = begun()
        for n in [7, 2, 5] { log.noteOnboardingReached(n) }
        log.noteOnboardingLeft(7, answered: true)
        log.noteOnboardingLeft(2, answered: false)
        XCTAssertEqual(log.summary.onboardingReached, [2, 5, 7])
        XCTAssertEqual(log.summary.onboardingAnswered, [7])
        XCTAssertEqual(log.summary.onboardingSkipped, [2])
    }

    // MARK: Kwaliteit van blokken

    func testEarlyEndsAndFailedStartsAreCountedAndCapped() {
        var log = begun()
        log.blockEndedEarly()
        log.startFailed()
        log.startFailed()
        XCTAssertEqual(log.summary.blocksEndedEarly, 1)
        XCTAssertEqual(log.summary.startsFailed, 2)

        log.startsFailed = FunnelLog.maxCounter
        log.startFailed()
        XCTAssertEqual(log.startsFailed, FunnelLog.maxCounter)
    }

    // MARK: Betaalmuur en aankoop

    func testPaywallEventsAreCountedPerNamedCounter() {
        var log = begun()
        log.record(.viewed(moment: "weeklyOverview", variant: "a"), at: start.addingTimeInterval(600))
        log.record(.viewed(moment: "weeklyOverview", variant: "a"), at: start.addingTimeInterval(900))
        log.record(.viewed(moment: "addExam", variant: "a"), at: start.addingTimeInterval(1_200))
        log.record(.purchaseStarted(plan: "yearly"))
        log.record(.purchaseResult(.cancelled))
        log.record(.restoreResult(.nothingFound))
        XCTAssertEqual(log.paywall["view.weeklyOverview"], 2)
        XCTAssertEqual(log.paywall["view.addExam"], 1)
        XCTAssertEqual(log.paywall["plan.yearly"], 1)
        XCTAssertEqual(log.paywall["purchase.cancelled"], 1)
        XCTAssertEqual(log.paywall["restore.nothingFound"], 1)
        XCTAssertEqual(log.minutesAfterStart(.firstPaywallViewed), 10, "Alleen de eerste keer telt voor de stap")
        XCTAssertFalse(log.has(.firstPurchase), "Annuleren is geen aankoop")
    }

    func testOnlyASuccessfulPurchaseMarksTheFirstPurchase() {
        for outcome in PaywallEvent.PurchaseOutcome.allCases {
            var log = begun()
            log.record(.purchaseResult(outcome), at: start.addingTimeInterval(60))
            XCTAssertEqual(log.has(.firstPurchase), outcome == .success || outcome == .successTrial, "\(outcome)")
        }
    }

    func testTheVariantOfTheFirstViewIsKept() {
        var log = begun()
        log.record(.viewed(moment: "settings", variant: "a"))
        log.record(.viewed(moment: "settings", variant: "b"))
        XCTAssertEqual(log.paywallVariant, "a")
        XCTAssertEqual(log.summary.paywallVariant, "a")
    }

    func testPaywallCountersAreCapped() {
        var log = begun()
        log.paywall["view.settings"] = FunnelLog.maxCounter
        XCTAssertEqual(log.record(.viewed(moment: "settings", variant: "a")), FunnelLog.maxCounter)
    }

    /// De betaalmuurtellers hebben vaste namen: alleen letters en punten, geen bedragen of ID's.
    func testPaywallCounterKeysAreFixedNamesWithoutAmountsOrIdentifiers() {
        var keys: [String] = []
        keys += ["yearly", "monthly"].map { PaywallEvent.purchaseStarted(plan: $0).counterKey }
        keys += PaywallEvent.PurchaseOutcome.allCases.map { PaywallEvent.purchaseResult($0).counterKey }
        keys += PaywallEvent.RestoreOutcome.allCases.map { PaywallEvent.restoreResult($0).counterKey }
        for moment in [PaywallMoment.weeklyOverview, .addExam, .lockedInsight, .settings] {
            keys.append(PaywallEvent.viewed(moment: moment.rawValue, variant: "a").counterKey)
        }
        for key in keys {
            XCTAssertNotNil(key.range(of: #"^[a-z]+\.[A-Za-z]+$"#, options: .regularExpression), key)
        }
        XCTAssertEqual(Set(keys).count, keys.count, "Elke gebeurtenis heeft een eigen teller")
    }

    func testEveryPaywallMomentHasAViewCounter() {
        // Een nieuw betaalmoment moet hier bewust worden toegevoegd; deze test valt dan op.
        let known: Set<String> = ["weeklyOverview", "addExam", "lockedInsight", "settings"]
        let cases: [PaywallMoment] = [.weeklyOverview, .addExam, .lockedInsight, .settings]
        XCTAssertEqual(Set(cases.map(\.rawValue)), known)
    }

    // MARK: Samenvatting

    func testSummaryIsSchema2AndStillHasNoDatesOrContent() throws {
        var log = begun()
        log.noteOnboardingReached(1)
        log.blockStarted(secondsToStart: 4, at: start.addingTimeInterval(300))
        log.blockCompleted(at: start.addingTimeInterval(2_000), focusedMinutes: 25, calendar: cal)
        log.record(.viewed(moment: "settings", variant: "a"), at: start.addingTimeInterval(3_000))
        let text = String(data: try log.summaryJSON(), encoding: .utf8) ?? ""
        XCTAssertTrue(text.contains("\"schema\" : 2"))
        XCTAssertTrue(text.contains("\"view.settings\" : 1"))
        XCTAssertTrue(text.contains("\"firstPaywallViewed\" : 50"))
        XCTAssertFalse(text.contains("startedAt"))
        XCTAssertFalse(text.contains("1800000000"))
        XCTAssertFalse(text.contains("2027"))
    }
}

/// De optionele wekelijkse herinnering: standaard uit, alleen met echte toestemming, één per week.
final class WeeklyReviewTests: XCTestCase {
    func testTheReminderIsOffUntilTheUserTurnsItOn() {
        XCTAssertFalse(StudyPrefs().weeklyReviewOn)
        XCTAssertNil(StudyPrefs().weeklyReview)
        XCTAssertTrue(StudyPrefs(weeklyReview: true).weeklyReviewOn)
    }

    func testOldPrefsFilesStillLoadWithTheReminderOff() throws {
        let old = try JSONDecoder().decode(StudyPrefs.self, from: Data(#"{"distraction":"social","weeklyGoalHours":5}"#.utf8))
        XCTAssertFalse(old.weeklyReviewOn)
        let decoded = try JSONDecoder().decode(StudyPrefs.self, from: JSONEncoder().encode(StudyPrefs(weeklyReview: true)))
        XCTAssertTrue(decoded.weeklyReviewOn)
    }

    /// Zondag (weekday 1), één keer per week, op een uur dat bij je studiemoment past.
    func testTriggerIsSundayAtAnHourThatFitsTheStudyMoment() {
        let expected: [(StudyMoment?, Int)] = [(.morning, 10), (.afternoon, 15), (.evening, 19), (.varies, 18), (nil, 18)]
        for (moment, hour) in expected {
            let parts = WeeklyReview.trigger(for: moment)
            XCTAssertEqual(parts.weekday, 1)
            XCTAssertEqual(parts.hour, hour)
            XCTAssertEqual(parts.minute, 0)
        }
    }

    func testTriggerFiresOnASundayInTheCalendar() throws {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Europe/Amsterdam")!
        let from = try XCTUnwrap(cal.date(from: DateComponents(year: 2027, month: 1, day: 13, hour: 12))) // woensdag
        let next = try XCTUnwrap(cal.nextDate(after: from, matching: WeeklyReview.trigger(for: .evening), matchingPolicy: .nextTime))
        XCTAssertEqual(cal.component(.weekday, from: next), 1)
        XCTAssertEqual(cal.component(.hour, from: next), 19)
        XCTAssertEqual(cal.dateComponents([.day], from: from, to: next).day, 4) // woensdag 12:00 tot zondag 19:00
    }

    func testOnlyRealPermissionAllowsScheduling() {
        XCTAssertTrue(WeeklyReview.isDeliverable(.authorized))
        XCTAssertTrue(WeeklyReview.isDeliverable(.provisional))
        XCTAssertTrue(WeeklyReview.isDeliverable(.ephemeral))
        XCTAssertFalse(WeeklyReview.isDeliverable(.notDetermined))
        XCTAssertFalse(WeeklyReview.isDeliverable(.denied))
    }

    func testActionMatrix() {
        XCTAssertEqual(WeeklyReview.action(enabled: true, deliverable: true), .schedule)
        XCTAssertEqual(WeeklyReview.action(enabled: true, deliverable: false), .disable,
                       "Geen herinnering beloven die iOS niet kan laten zien")
        XCTAssertEqual(WeeklyReview.action(enabled: false, deliverable: true), .cancel)
        XCTAssertEqual(WeeklyReview.action(enabled: false, deliverable: false), .cancel)
    }

    @MainActor
    func testTheReminderHasItsOwnStableIdentifier() {
        // Eén vaste id: opnieuw inplannen vervangt de oude, dus nooit een dubbele melding.
        XCTAssertEqual(WeeklyReview.notificationID, "review.weekly")
        XCTAssertFalse(AppStore.sessionNotificationIDs.contains(WeeklyReview.notificationID),
                       "Een afgerond blok mag de wekelijkse herinnering niet weghalen")
        XCTAssertNotEqual(WeeklyReview.notificationID, AppStore.nextBlockNotificationID)
    }
}
