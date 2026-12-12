import XCTest
import UserNotifications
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
        let lines = PaywallText.finePrint(pricePerPeriod: "€ 24,99 per jaar", firstCharge: date, reminder: .scheduled(daysBefore: 2)) // l10n-ok
        XCTAssertTrue(lines[0].contains("€ 24,99 per jaar"), "Prijs staat in de eerste regel, direct boven de knop")
        XCTAssertTrue(lines[0].contains(PaywallText.date(date)), "Datum van de eerste afschrijving staat erbij")
        XCTAssertTrue(lines.contains { $0.contains("herinnering") })
        XCTAssertEqual(lines.last, "Blokkeren blijft altijd gratis.")
    }

    func testFinePrintPromisesNoReminderUnlessNotificationsAreAllowed() {
        let date = day(2027, 4, 15)
        func lines(_ status: UNAuthorizationStatus) -> [String] {
            PaywallText.finePrint(pricePerPeriod: "€ 24,99 per jaar", firstCharge: date, // l10n-ok
                                  reminder: TrialReminder.promise(for: status))
        }
        for status: UNAuthorizationStatus in [.authorized, .provisional, .ephemeral] {
            XCTAssertTrue(lines(status).contains("We sturen je 2 dagen van tevoren een herinnering."), "\(status.rawValue)")
        }
        // Nog niet gekozen: geen belofte, alleen de aankondiging dat we het na het starten vragen.
        XCTAssertFalse(lines(.notDetermined).contains { $0.hasPrefix("We sturen je") })
        XCTAssertTrue(lines(.notDetermined).contains("Na het starten vragen we of we je een herinnering mogen sturen."))
        // Geweigerd: helemaal niets over een herinnering.
        XCTAssertFalse(lines(.denied).contains { $0.contains("herinnering") })
        XCTAssertEqual(lines(.denied).first, lines(.authorized).first, "Prijsregel blijft gelijk")
    }

    func testFinePrintWithoutTrialSaysPaymentIsToday() {
        let lines = PaywallText.finePrint(pricePerPeriod: "€ 3,99 per maand", firstCharge: nil, reminder: .scheduled(daysBefore: 2)) // l10n-ok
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

final class TrialReminderTests: XCTestCase {
    func testOnlyAllowedStatusesCanDeliver() {
        XCTAssertTrue(TrialReminder.canDeliver(.authorized))
        XCTAssertTrue(TrialReminder.canDeliver(.provisional))
        XCTAssertTrue(TrialReminder.canDeliver(.ephemeral))
        XCTAssertFalse(TrialReminder.canDeliver(.notDetermined))
        XCTAssertFalse(TrialReminder.canDeliver(.denied))
    }

    func testPromisePerStatus() {
        XCTAssertEqual(TrialReminder.promise(for: .authorized, daysBefore: 2), .scheduled(daysBefore: 2))
        XCTAssertEqual(TrialReminder.promise(for: .provisional, daysBefore: 2), .scheduled(daysBefore: 2))
        XCTAssertEqual(TrialReminder.promise(for: .ephemeral, daysBefore: 2), .scheduled(daysBefore: 2))
        XCTAssertEqual(TrialReminder.promise(for: .notDetermined), .asksAfterStart)
        XCTAssertEqual(TrialReminder.promise(for: .denied), .none)
    }

    func testReminderComesTwoDaysBeforeAtTenInTheMorning() {
        let end = day(2027, 4, 15, 14)
        let fire = TrialReminder.fireDate(trialEnd: end, willAutoRenew: true, daysBefore: 2, now: day(2027, 4, 1), calendar: utc)
        XCTAssertEqual(fire, day(2027, 4, 13, 10))
    }

    func testReminderFallsBackToExactTimeWhenMorningHasPassed() {
        let end = day(2027, 4, 15, 14)
        let fire = TrialReminder.fireDate(trialEnd: end, willAutoRenew: true, daysBefore: 2, now: day(2027, 4, 13, 12), calendar: utc)
        XCTAssertEqual(fire, day(2027, 4, 13, 14))
    }

    func testNoReminderWhenCancelledOrTooLate() {
        let end = day(2027, 4, 15, 14)
        XCTAssertNil(TrialReminder.fireDate(trialEnd: end, willAutoRenew: false, now: day(2027, 4, 1), calendar: utc),
                     "Opgezegd: er wordt niets afgeschreven, dus geen herinnering")
        XCTAssertNil(TrialReminder.fireDate(trialEnd: end, willAutoRenew: true, daysBefore: 2, now: day(2027, 4, 14), calendar: utc),
                     "Het moment is al voorbij")
    }
}

final class PlusEntitlementTests: XCTestCase {
    private let now = day(2027, 5, 1)

    func testActiveAndTrialCount() {
        XCTAssertTrue(PlusEntitlement.grants(expirationDate: day(2027, 6, 1), revoked: false, inGracePeriod: false, now: now))
        XCTAssertTrue(PlusEntitlement.grants(expirationDate: nil, revoked: false, inGracePeriod: false, now: now))
    }

    func testExpiredDoesNotCountUnlessInGracePeriod() {
        XCTAssertFalse(PlusEntitlement.grants(expirationDate: day(2027, 4, 20), revoked: false, inGracePeriod: false, now: now))
        XCTAssertTrue(PlusEntitlement.grants(expirationDate: day(2027, 4, 20), revoked: false, inGracePeriod: true, now: now),
                      "Respijtperiode telt als actief")
    }

    func testRevokedNeverCounts() {
        XCTAssertFalse(PlusEntitlement.grants(expirationDate: day(2027, 6, 1), revoked: true, inGracePeriod: false, now: now))
        XCTAssertFalse(PlusEntitlement.grants(expirationDate: day(2027, 4, 20), revoked: true, inGracePeriod: true, now: now))
    }
}

final class PlusAccessTests: XCTestCase {
    func testFreeAndPlusRules() {
        XCTAssertTrue(PlusAccess.allows(.examCountdown, hasPlus: false))
        for feature in PlusFeature.allCases where feature != .examCountdown {
            XCTAssertFalse(PlusAccess.allows(feature, hasPlus: false), "\(feature) vraagt Plus")
            XCTAssertTrue(PlusAccess.allows(feature, hasPlus: true))
        }
    }
}

@MainActor
final class StudyPlanGatingTests: XCTestCase {
    private func makeStore() -> (StudyPlanStore, URL) {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        return (StudyPlanStore(folder: folder), folder)
    }

    func testFreeUserCanAddExamButGetsDefaultGoal() {
        let (store, folder) = makeStore()
        defer { try? FileManager.default.removeItem(at: folder) }
        XCTAssertEqual(store.save(Exam(subject: "Statistiek", date: Date(), goalMinutes: 5 * 60), hasPlus: false), .saved)
        XCTAssertEqual(store.exams.first?.goalMinutes, Exam.defaultGoalMinutes, "Eigen uren-doel is Plus")
    }

    func testFreeUserEditKeepsExistingGoalFromPlusDays() {
        let (store, folder) = makeStore()
        defer { try? FileManager.default.removeItem(at: folder) }
        var exam = Exam(subject: "Statistiek", date: Date(), goalMinutes: 8 * 60)
        store.save(exam, hasPlus: true)
        // Plus verloopt; de gebruiker wijzigt de naam en probeert het doel te veranderen.
        exam.subject = "Statistiek 2"
        exam.goalMinutes = 1 * 60
        store.save(exam, hasPlus: false)
        XCTAssertEqual(store.exams.count, 1)
        XCTAssertEqual(store.exams.first?.subject, "Statistiek 2")
        XCTAssertEqual(store.exams.first?.goalMinutes, 8 * 60, "Bestaand doel blijft staan")
    }

    func testFreeUserCannotAddOrEditSubjectGoal() {
        let (store, folder) = makeStore()
        defer { try? FileManager.default.removeItem(at: folder) }
        XCTAssertEqual(store.save(SubjectGoal(subject: "Statistiek", weeklyMinutes: 120), hasPlus: false), .requiresPlus)
        XCTAssertTrue(store.goals.isEmpty)

        var goal = SubjectGoal(subject: "Statistiek", weeklyMinutes: 120)
        XCTAssertEqual(store.save(goal, hasPlus: true), .saved)
        goal.weeklyMinutes = 600
        XCTAssertEqual(store.save(goal, hasPlus: false), .requiresPlus)
        XCTAssertEqual(store.goals.first?.weeklyMinutes, 120, "Zonder Plus verandert er niets")
    }

    func testDataSurvivesWhenPlusLapsesAndDeletingStaysFree() {
        let (store, folder) = makeStore()
        defer { try? FileManager.default.removeItem(at: folder) }
        let goal = SubjectGoal(subject: "Statistiek", weeklyMinutes: 120)
        store.save(Exam(subject: "Statistiek", date: Date(), goalMinutes: 8 * 60), hasPlus: true)
        store.save(goal, hasPlus: true)

        let reloaded = StudyPlanStore(folder: folder) // zoals na een herstart zonder Plus
        XCTAssertEqual(reloaded.exams.count, 1)
        XCTAssertEqual(reloaded.exams.first?.goalMinutes, 8 * 60)
        XCTAssertEqual(reloaded.goals.count, 1)

        reloaded.delete(goal)
        reloaded.delete(reloaded.exams[0])
        XCTAssertTrue(reloaded.exams.isEmpty && reloaded.goals.isEmpty, "Verwijderen vraagt nooit Plus")
    }
}

@MainActor
final class StudyPlanStoreTests: XCTestCase {
    func testSaveLoadAndOneGoalPerSubject() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = StudyPlanStore(folder: folder)
        store.save(Exam(subject: "  Statistiek ", date: Date(), goalMinutes: 600), hasPlus: true)
        store.save(SubjectGoal(subject: "Statistiek", weeklyMinutes: 120), hasPlus: true)
        store.save(SubjectGoal(subject: "statistiek", weeklyMinutes: 180), hasPlus: true)
        store.save(Exam(subject: "   ", date: Date(), goalMinutes: 600), hasPlus: true)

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

// StoreKit zelf (producten laden en kopen) testen we niet in CI: op de simulators van GitHub Actions
// geeft SKTestSession steeds "SKInternalErrorDomain Code=3" en laadt het geen producten, ook niet
// met het .storekit-bestand in de testbundel. Test kopen daarom in Xcode (Run gebruikt
// StoreKit/Outstudy.storekit) en daarna in TestFlight met een Sandbox-account. Zie docs/plus.md.
