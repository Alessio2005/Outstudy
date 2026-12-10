import StoreKit
import StoreKitTest
import XCTest
@testable import Focus

private func session(_ start: Date, minutes: Int, subject: String = "", completed: Bool = true) -> StudySession {
    StudySession(startedAt: start, endedAt: start.addingTimeInterval(Double(minutes * 60)), plannedFocusMinutes: minutes,
                 focusedMinutes: minutes, task: "Taak", subject: subject, listName: "Lijst", strict: false, // l10n-ok
                 attempts: 0, completed: completed, reward: .none)
}

private var utc: Calendar {
    var cal = Calendar(identifier: .gregorian)
    cal.timeZone = TimeZone(identifier: "Europe/Amsterdam")!
    cal.firstWeekday = 2
    return cal
}

private func day(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 10) -> Date {
    utc.date(from: DateComponents(year: y, month: m, day: d, hour: h))!
}

// MARK: - Configuratie en betaalmuurteksten

final class PlusConfigTests: XCTestCase {
    func testStartPricesComeFromVariantA() {
        let a = PlusConfig.variants[0]
        XCTAssertEqual(a.yearlyProductID, "nl.focusapp.focus.plus.yearly")
        XCTAssertEqual(a.monthlyProductID, "nl.focusapp.focus.plus.monthly")
        XCTAssertEqual(PlusConfig.preselectedPlan, .yearly)
    }

    func testVariantWithZeroWeightIsNeverChosen() {
        for bucket in stride(from: 0.0, to: 1.0, by: 0.05) {
            XCTAssertEqual(PlusConfig.variant(forBucket: bucket).id, "a")
        }
    }

    func testVariantSplitFollowsWeights() {
        let variants = [
            PlusConfig.PriceVariant(id: "a", yearlyProductID: "y1", monthlyProductID: "m", weight: 50),
            PlusConfig.PriceVariant(id: "b", yearlyProductID: "y2", monthlyProductID: "m", weight: 50),
        ]
        XCTAssertEqual(PlusConfig.variant(forBucket: 0.2, in: variants).id, "a")
        XCTAssertEqual(PlusConfig.variant(forBucket: 0.7, in: variants).id, "b")
    }

    func testEveryVariantProductGivesPlus() {
        XCTAssertTrue(PlusConfig.allProductIDs.contains("nl.focusapp.focus.plus.yearly.b"))
    }
}

final class PaywallTextTests: XCTestCase {
    override func setUp() { AppLanguage.set("nl") }
    override func tearDown() { AppLanguage.set(nil) }

    func testSavingsAgainstTwelveMonths() {
        // € 24,99 tegen 12 x € 3,99 = € 47,88: 48% voordeliger.
        XCTAssertEqual(PaywallText.savingsPercent(yearly: Decimal(string: "24.99")!, monthly: Decimal(string: "3.99")!), 48)
        XCTAssertEqual(PaywallText.savingsPercent(yearly: 60, monthly: 4), 0, "Nooit negatief")
    }

    func testTwoWeekTrialIsFourteenDays() {
        XCTAssertEqual(PaywallText.trialDays(PlanPeriod(unit: .week, value: 2)), 14)
        XCTAssertNil(PaywallText.trialDays(PlanPeriod(unit: .month, value: 1)))
    }

    func testFirstChargeDateIsAfterTrial() {
        let start = day(2027, 4, 1)
        XCTAssertEqual(PaywallText.firstChargeDate(start: start, trial: PlanPeriod(unit: .week, value: 2), calendar: utc), day(2027, 4, 15))
    }

    func testFinePrintShowsPriceDateReminderAndFreeBlocking() {
        let date = day(2027, 4, 15)
        let lines = PaywallText.finePrint(pricePerPeriod: "€ 24,99 per jaar", firstCharge: date, remindDaysBefore: 2) // l10n-ok
        XCTAssertTrue(lines[0].contains("€ 24,99 per jaar"), "Prijs staat in de eerste regel, direct boven de knop")
        XCTAssertTrue(lines[0].contains(PaywallText.date(date)), "Datum van de eerste afschrijving staat erbij")
        XCTAssertTrue(lines.contains { $0.contains("herinnering") })
        XCTAssertEqual(lines.last, "Blokkeren blijft altijd gratis.")
    }

    func testFinePrintWithoutTrialSaysPaymentIsToday() {
        let lines = PaywallText.finePrint(pricePerPeriod: "€ 3,99 per maand", firstCharge: nil, remindDaysBefore: 2) // l10n-ok
        XCTAssertTrue(lines[0].contains("€ 3,99 per maand"))
        XCTAssertFalse(lines.contains { $0.contains("herinnering") }, "Zonder proef geen herinnering beloven")
    }

    func testButtonTitles() {
        XCTAssertEqual(PaywallText.buttonTitle(trialDays: 14, pricePerPeriod: "x"), "Probeer 14 dagen gratis")
        XCTAssertEqual(PaywallText.buttonTitle(trialDays: nil, pricePerPeriod: "€ 3,99 per maand"), "Abonneer voor € 3,99 per maand") // l10n-ok
    }

    func testPricePerPeriod() {
        XCTAssertEqual(PaywallText.pricePerPeriod("€ 24,99", PlanPeriod(unit: .year, value: 1)), "€ 24,99 per jaar")
        XCTAssertEqual(PaywallText.pricePerPeriod("€ 3,99", PlanPeriod(unit: .month, value: 1)), "€ 3,99 per maand")
    }
}

// MARK: - Tentamenmodus

final class ExamPlannerTests: XCTestCase {
    func testEvenSplitOverRemainingDays() {
        // 10 uur doel, 10 dagen tot het tentamen, nog niets gedaan: 60 minuten per dag.
        let now = day(2027, 5, 1)
        let exam = Exam(subject: "Statistiek", date: day(2027, 5, 11), goalMinutes: 600, countFrom: now)
        let plan = ExamPlanner.plan(for: exam, sessions: [], now: now, calendar: utc)
        XCTAssertEqual(plan.daysLeft, 10)
        XCTAssertEqual(plan.perDay, 60)
        XCTAssertEqual(plan.todayRemaining, 60)
        XCTAssertEqual(plan.suggestedBlockMinutes, 60)
        XCTAssertTrue(plan.onTrack)
    }

    func testOnlySameSubjectSinceStartCounts() {
        let now = day(2027, 5, 5, 15)
        let exam = Exam(subject: "Statistiek", date: day(2027, 5, 11), goalMinutes: 600, countFrom: day(2027, 5, 1))
        let sessions = [
            session(day(2027, 5, 5, 9), minutes: 30, subject: " statistiek "), // vandaag, telt (hoofdletters/spaties)
            session(day(2027, 5, 3), minutes: 120, subject: "Statistiek"),     // eerder, telt
            session(day(2027, 4, 20), minutes: 300, subject: "Statistiek"),    // vóór de start, telt niet
            session(day(2027, 5, 4), minutes: 90, subject: "Onderzoek"),       // ander vak
        ]
        let plan = ExamPlanner.plan(for: exam, sessions: sessions, now: now, calendar: utc)
        XCTAssertEqual(plan.studiedMinutes, 150)
        // Begin van vandaag: 600 - 120 = 480 over 6 dagen = 80 per dag; vandaag al 30 gedaan.
        XCTAssertEqual(plan.perDay, 80)
        XCTAssertEqual(plan.todayRemaining, 50)
        XCTAssertFalse(plan.onTrack, "Na 4 van 10 dagen hoort 240 min gedaan te zijn, niet 120")
    }

    func testGoalReachedAndPastExam() {
        let exam = Exam(subject: "Statistiek", date: day(2027, 5, 3), goalMinutes: 60, countFrom: day(2027, 5, 1))
        let sessions = [session(day(2027, 5, 2), minutes: 90, subject: "Statistiek")]
        let after = ExamPlanner.plan(for: exam, sessions: sessions, now: day(2027, 5, 6), calendar: utc)
        XCTAssertTrue(after.isPast)
        XCTAssertTrue(after.goalReached)
        XCTAssertEqual(after.todayRemaining, 0)
        XCTAssertEqual(ExamPlanner.past([exam], now: day(2027, 5, 6), calendar: utc).count, 1)
        XCTAssertTrue(ExamPlanner.upcoming([exam], now: day(2027, 5, 6), calendar: utc).isEmpty)
    }

    func testSuggestedBlockStaysBetween15And90() {
        let now = day(2027, 5, 1)
        let big = Exam(subject: "A", date: day(2027, 5, 2), goalMinutes: 1200, countFrom: now)
        XCTAssertEqual(ExamPlanner.plan(for: big, sessions: [], now: now, calendar: utc).suggestedBlockMinutes, 90)
        let small = Exam(subject: "A", date: day(2027, 5, 30), goalMinutes: 60, countFrom: now)
        XCTAssertEqual(ExamPlanner.plan(for: small, sessions: [], now: now, calendar: utc).suggestedBlockMinutes, 15)
    }

    func testCountdownText() {
        AppLanguage.set("nl")
        defer { AppLanguage.set(nil) }
        XCTAssertEqual(examCountdown(0), "Vandaag")
        XCTAssertEqual(examCountdown(1), "Morgen")
        XCTAssertEqual(examCountdown(12), "Nog 12 dagen")
    }

    func testWeeklyGoalProgress() {
        let sessions = [
            session(day(2027, 5, 3), minutes: 60, subject: "Statistiek"), // maandag
            session(day(2027, 5, 6), minutes: 45, subject: "statistiek"),
            session(day(2027, 5, 1), minutes: 200, subject: "Statistiek"), // vorige week (zaterdag)
        ]
        XCTAssertEqual(GoalProgress.minutesThisWeek(subject: "Statistiek", sessions: sessions, now: day(2027, 5, 7), calendar: utc), 105)
    }
}

@MainActor
final class StudyPlanStoreTests: XCTestCase {
    func testSaveLoadAndOneGoalPerSubject() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = StudyPlanStore(folder: folder)
        store.save(Exam(subject: "  Statistiek ", date: Date(), goalMinutes: 600))
        store.save(SubjectGoal(subject: "Statistiek", weeklyMinutes: 120))
        store.save(SubjectGoal(subject: "statistiek", weeklyMinutes: 180))
        store.save(Exam(subject: "   ", date: Date(), goalMinutes: 600))

        let reloaded = StudyPlanStore(folder: folder)
        XCTAssertEqual(reloaded.exams.count, 1, "Lege vakken worden niet bewaard")
        XCTAssertEqual(reloaded.exams.first?.subject, "Statistiek")
        XCTAssertEqual(reloaded.goals.count, 1, "Eén doel per vak")
        XCTAssertEqual(reloaded.goals.first?.weeklyMinutes, 180)
    }
}

// MARK: - Persoonlijke inzichten

final class PersonalInsightsTests: XCTestCase {
    func testReadinessNeedsBlocksAndDays() {
        let few = (0..<4).map { session(day(2027, 5, 1 + $0), minutes: 30) }
        XCTAssertFalse(PersonalInsights.readiness(few, calendar: utc).isReady)
        XCTAssertEqual(PersonalInsights.readiness(few, calendar: utc).blocksToGo, 6)
        let enough = (0..<10).map { session(day(2027, 5, 1 + $0 % 5), minutes: 30) }
        XCTAssertTrue(PersonalInsights.readiness(enough, calendar: utc).isReady)
    }

    func testBestTimeComparesDayParts() {
        let morning = (1...4).map { session(day(2027, 5, $0, 9), minutes: 60) }
        let evening = (1...4).map { session(day(2027, 5, $0, 20), minutes: 30) }
        let best = PersonalInsights.bestTime(morning + evening, calendar: utc)
        XCTAssertEqual(best?.best.part, .morning)
        XCTAssertEqual(best?.best.averageMinutes, 60)
        XCTAssertEqual(best?.percentAboveAverage, 33) // 60 tegen een gemiddelde van 45
    }

    func testNoBestTimeWithOnlyOneDayPart() {
        let morning = (1...6).map { session(day(2027, 5, $0, 9), minutes: 60) }
        XCTAssertNil(PersonalInsights.bestTime(morning, calendar: utc))
    }

    func testWeeklyTotalsAndTrend() {
        let now = day(2027, 6, 30)
        var sessions: [StudySession] = []
        for week in 0..<8 {
            let date = utc.date(byAdding: .weekOfYear, value: -week, to: now)!
            sessions.append(session(date, minutes: week < 4 ? 150 : 100))
        }
        let totals = PersonalInsights.weeklyTotals(sessions, weeks: 12, now: now, calendar: utc)
        XCTAssertEqual(totals.count, 12)
        XCTAssertEqual(totals.last?.minutes, 150)
        XCTAssertEqual(PersonalInsights.monthTrend(totals), 50)
    }

    func testFirstWeekMoment() {
        let start = day(2027, 5, 1)
        let sessions = (0..<3).map { session(day(2027, 5, 1 + $0), minutes: 30) }
        XCTAssertFalse(PersonalInsights.firstWeekReached(sessions, now: day(2027, 5, 5), calendar: utc))
        XCTAssertTrue(PersonalInsights.firstWeekReached(sessions, now: utc.date(byAdding: .day, value: 7, to: start)!, calendar: utc))
        XCTAssertFalse(PersonalInsights.firstWeekReached(Array(sessions.prefix(2)), now: day(2027, 5, 20), calendar: utc))
    }
}

// MARK: - StoreKit (lokale testsessie met StoreKit/Outstudy.storekit)

@MainActor
final class PlusStoreKitTests: XCTestCase {
    private static let configURL = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("StoreKit/Outstudy.storekit")

    private var session: SKTestSession!

    override func setUp() async throws {
        session = try SKTestSession(contentsOf: Self.configURL)
        session.resetToDefaultState()
        session.disableDialogs = true
        session.clearTransactions()
    }

    override func tearDown() async throws {
        session?.clearTransactions()
    }

    func testProductsMatchTheConfiguredPrices() async throws {
        let plus = PlusStore()
        await plus.loadProducts()
        XCTAssertEqual(plus.loadState, .loaded)
        let yearly = try XCTUnwrap(plus.offers[.yearly])
        let monthly = try XCTUnwrap(plus.offers[.monthly])
        XCTAssertEqual(yearly.price, Decimal(string: "24.99"))
        XCTAssertEqual(monthly.price, Decimal(string: "3.99"))
        XCTAssertEqual(yearly.period, PlanPeriod(unit: .year, value: 1))
        XCTAssertEqual(yearly.trialDays, 14, "Jaar heeft 14 dagen gratis voor nieuwe abonnees")
        XCTAssertNil(monthly.trial, "Maand heeft geen proef")
        XCTAssertNotNil(yearly.monthlyEquivalent)
    }

    func testBuyingYearlyStartsTrialAndUnlocksPlus() async throws {
        let plus = PlusStore()
        await plus.loadProducts()
        await plus.refreshEntitlements()
        XCTAssertFalse(plus.isPlus)
        let ok = await plus.purchase(.yearly)
        XCTAssertTrue(ok)
        XCTAssertTrue(plus.isPlus)
        XCTAssertNotNil(plus.trialEndDate, "Eerste jaarabonnement begint met de proef")
    }
}
