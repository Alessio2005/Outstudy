import XCTest
@testable import Focus

/// Energie uit Apple Health, getest met nepgegevens (HealthKit werkt in de simulator-CI niet volledig).
final class EnergyTests: XCTestCase {
    private var calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Amsterdam")!
        return calendar
    }()

    /// 10 december 2026, 09:00 in Amsterdam.
    private var morning: Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: 10, hour: 9))!
    }

    private func at(_ hour: Int, _ minute: Int = 0, dayOffset: Int = 0) -> Date {
        let day = calendar.date(byAdding: .day, value: dayOffset, to: calendar.startOfDay(for: morning))!
        return calendar.date(byAdding: .minute, value: hour * 60 + minute, to: day)!
    }

    private func night(from start: Date, minutes: Int, kind: SleepSample.Kind = .asleep) -> SleepSample {
        SleepSample(start: start, end: start.addingTimeInterval(TimeInterval(minutes * 60)), kind: kind)
    }

    // MARK: Slaap tellen

    func testOverlappingSourcesCountOnce() {
        // iPhone en Apple Watch registreren dezelfde nacht: 23:00-07:00 en 23:30-06:30.
        let window = EnergyCalculator.nightWindow(for: morning, calendar: calendar)
        let samples = [night(from: at(23, dayOffset: -1), minutes: 480),
                       night(from: at(23, 30, dayOffset: -1), minutes: 420)]
        XCTAssertEqual(EnergyCalculator.sleepMinutes(samples, in: window), 480)
    }

    func testSleepPhasesWinOverInBed() {
        let window = EnergyCalculator.nightWindow(for: morning, calendar: calendar)
        let samples = [night(from: at(22, dayOffset: -1), minutes: 600, kind: .inBed),
                       night(from: at(23, dayOffset: -1), minutes: 300)]
        XCTAssertEqual(EnergyCalculator.sleepMinutes(samples, in: window), 300)
    }

    func testInBedIsUsedWhenThereAreNoPhases() {
        let window = EnergyCalculator.nightWindow(for: morning, calendar: calendar)
        let samples = [night(from: at(23, dayOffset: -1), minutes: 450, kind: .inBed)]
        XCTAssertEqual(EnergyCalculator.sleepMinutes(samples, in: window), 450)
    }

    func testOnlyLastNightCounts() {
        // Window: gisteren 18:00 tot vandaag 14:00. Eergisteren telt niet mee.
        let window = EnergyCalculator.nightWindow(for: morning, calendar: calendar)
        XCTAssertEqual(window.start, at(18, dayOffset: -1))
        XCTAssertEqual(window.end, at(14))
        let samples = [night(from: at(23, dayOffset: -2), minutes: 480)]
        XCTAssertNil(EnergyCalculator.sleepMinutes(samples, in: window))
    }

    func testTooLittleDataIsNoData() {
        let window = EnergyCalculator.nightWindow(for: morning, calendar: calendar)
        XCTAssertNil(EnergyCalculator.sleepMinutes([night(from: at(2), minutes: 40)], in: window))
        XCTAssertNil(EnergyCalculator.sleepMinutes([], in: window))
    }

    // MARK: Energiewoord

    func testEnergyWords() {
        XCTAssertNil(EnergyCalculator.level(sleepMinutes: nil))
        XCTAssertEqual(EnergyCalculator.level(sleepMinutes: 300), .shortSleep)
        XCTAssertEqual(EnergyCalculator.level(sleepMinutes: 359), .shortSleep)
        XCTAssertEqual(EnergyCalculator.level(sleepMinutes: 360), .normal)
        XCTAssertEqual(EnergyCalculator.level(sleepMinutes: 419), .normal)
        XCTAssertEqual(EnergyCalculator.level(sleepMinutes: 420), .rested)
        XCTAssertEqual(EnergyCalculator.level(sleepMinutes: 540), .rested)
        // Langer dan 9 uur is neutraal, niet "beter".
        XCTAssertEqual(EnergyCalculator.level(sleepMinutes: 600), .normal)
    }

    func testWordsAndHintsAreTranslated() {
        AppLanguage.set("en")
        defer { AppLanguage.set(nil) }
        XCTAssertEqual(EnergyLevel.rested.word, "Well rested")
        XCTAssertEqual(EnergyLevel.shortSleep.word, "Short night")
        XCTAssertEqual(EnergyLevel.shortSleep.hint, "Shorter blocks might work better today.")
    }

    func testNoGuiltInHints() {
        AppLanguage.set("nl")
        defer { AppLanguage.set(nil) }
        for level in EnergyLevel.allCases {
            let text = (level.word + " " + level.hint).lowercased()
            for word in ["slecht", "te weinig", "moet", "fout"] {
                XCTAssertFalse(text.contains(word), "\(level): \(text)")
            }
        }
    }

    // MARK: Attribuut Energie (geen XP)

    func testScoreOnlyCountsHealthyRanges() {
        XCTAssertNil(EnergyCalculator.dailyScore(sleepMinutes: nil, steps: nil))
        XCTAssertEqual(EnergyCalculator.dailyScore(sleepMinutes: 480, steps: 8_000), 1)
        // Minder of meer slapen dan 7-9 uur levert niets op; nooit meer dan binnen de bandbreedte.
        XCTAssertEqual(EnergyCalculator.dailyScore(sleepMinutes: 300, steps: nil), 0)
        XCTAssertEqual(EnergyCalculator.dailyScore(sleepMinutes: 660, steps: nil), 0)
        // Stappen boven het plafond leveren niets extra op.
        XCTAssertEqual(EnergyCalculator.dailyScore(sleepMinutes: nil, steps: 30_000), 0.5)
        XCTAssertEqual(EnergyCalculator.dailyScore(sleepMinutes: nil, steps: 4_000), 0.25)
        XCTAssertEqual(EnergyCalculator.dailyScore(sleepMinutes: nil, steps: -5), 0)
    }

    // MARK: EnergyStore met nepgegevens

    private func defaults() -> UserDefaults {
        let name = "energy-tests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        return defaults
    }

    @MainActor
    func testNoReadsBeforeConnecting() async {
        let provider = MockHealthProvider.demo(now: morning, calendar: .current, needsRequest: true)
        let store = EnergyStore(provider: provider, defaults: defaults(), now: { self.morning })
        await store.refresh()
        XCTAssertEqual(store.access, .notConnected)
        XCTAssertNil(store.reading)
        XCTAssertFalse(store.showsCard)
        XCTAssertEqual(provider.readCount, 0, "Zonder toestemming lezen we niets")
    }

    @MainActor
    func testOfferOnlyAfterCompletedBlockAndAtMostTwice() async {
        let provider = MockHealthProvider(needsRequest: true)
        let store = EnergyStore(provider: provider, defaults: defaults(), now: { self.morning })
        await store.refresh()
        XCTAssertFalse(store.takeConnectionOffer(blockCompleted: false))
        XCTAssertTrue(store.takeConnectionOffer(blockCompleted: true))
        XCTAssertTrue(store.takeConnectionOffer(blockCompleted: true))
        XCTAssertFalse(store.takeConnectionOffer(blockCompleted: true))
    }

    @MainActor
    func testNoOfferWhenEnergyIsOffOrHealthIsMissing() async {
        let off = EnergyStore(provider: MockHealthProvider(needsRequest: true), defaults: defaults())
        await off.setEnabled(false)
        XCTAssertFalse(off.takeConnectionOffer(blockCompleted: true))

        let missing = EnergyStore(provider: MockHealthProvider(isAvailable: false), defaults: defaults())
        await missing.refresh()
        XCTAssertEqual(missing.access, .unavailable)
        XCTAssertFalse(missing.takeConnectionOffer(blockCompleted: true))
    }

    @MainActor
    func testConnectThenShowsWord() async {
        let provider = MockHealthProvider.demo(now: Date(), needsRequest: true)
        let store = EnergyStore(provider: provider, defaults: defaults())
        await store.refresh()
        await store.connect()
        XCTAssertEqual(provider.requestCount, 1)
        XCTAssertEqual(store.access, .requested)
        XCTAssertEqual(store.reading?.sleepMinutes, 460)
        XCTAssertEqual(store.reading?.steps, 5_240)
        XCTAssertEqual(store.reading?.level, .rested)
        XCTAssertTrue(store.showsCard)
        // Na koppelen nooit meer het aanbod op het resultaatscherm.
        XCTAssertFalse(store.takeConnectionOffer(blockCompleted: true))
    }

    @MainActor
    func testDeniedOrEmptyIsNeutralNotAnError() async {
        // iOS meldt geen weigering: we krijgen gewoon niets terug.
        let provider = MockHealthProvider(needsRequest: false)
        let store = EnergyStore(provider: provider, defaults: defaults())
        await store.refresh()
        XCTAssertEqual(store.access, .requested)
        XCTAssertNotNil(store.reading)
        XCTAssertNil(store.reading?.level)
        XCTAssertFalse(store.showsCard, "Zonder slaap in de afgelopen week tonen we niets op Vandaag")
    }

    @MainActor
    func testErrorsAreNeutral() async {
        let provider = MockHealthProvider(needsRequest: false)
        provider.error = NSError(domain: "test", code: 1)
        let store = EnergyStore(provider: provider, defaults: defaults())
        await store.refresh()
        XCTAssertNil(store.reading?.level)
        XCTAssertFalse(store.showsCard)
    }

    @MainActor
    func testTurningEnergyOffStopsReading() async {
        let provider = MockHealthProvider.demo(now: Date())
        let store = EnergyStore(provider: provider, defaults: defaults())
        await store.refresh()
        XCTAssertTrue(store.showsCard)
        let reads = provider.readCount
        await store.setEnabled(false)
        XCTAssertNil(store.reading)
        XCTAssertFalse(store.showsCard)
        await store.refresh()
        XCTAssertEqual(provider.readCount, reads, "Uitgezet = niets meer lezen")
    }

    @MainActor
    func testSettingsSurviveRestartButNoHealthDataIsStored() async {
        let suite = defaults()
        let provider = MockHealthProvider.demo(now: Date())
        let store = EnergyStore(provider: provider, defaults: suite)
        await store.refresh()
        await store.setEnabled(false)
        XCTAssertFalse(EnergyStore(provider: provider, defaults: suite).isEnabled)
        // Alleen onze twee instellingen, geen slaap of stappen.
        let keys = Set(suite.dictionaryRepresentation().keys).filter { $0.hasPrefix("energy.") }
        XCTAssertTrue(keys.isSubset(of: [EnergyStore.enabledKey, EnergyStore.offersKey]), "\(keys)")
    }

    // MARK: Stappenwoord en bloklengte-tip

    func testStepsBandsAreNeutralWords() {
        XCTAssertEqual(EnergyCalculator.stepsBand(0), .quiet)
        XCTAssertEqual(EnergyCalculator.stepsBand(1_999), .quiet)
        XCTAssertEqual(EnergyCalculator.stepsBand(2_000), .moving)
        XCTAssertEqual(EnergyCalculator.stepsBand(7_999), .moving)
        XCTAssertEqual(EnergyCalculator.stepsBand(8_000), .active)
        AppLanguage.set("nl")
        defer { AppLanguage.set(nil) }
        for band in StepsBand.allCases {
            let text = band.word.lowercased()
            for word in ["slecht", "te weinig", "moet", "lui", "fout"] {
                XCTAssertFalse(text.contains(word), text)
            }
        }
    }

    func testBlockLengthTipIsOptionalAndAlwaysOffersAChip() {
        XCTAssertEqual(EnergyLevel.shortSleep.suggestedBlockMinutes, 25)
        XCTAssertNil(EnergyLevel.normal.suggestedBlockMinutes, "Normaal = geen afwijkende tip")
        XCTAssertEqual(EnergyLevel.rested.suggestedBlockMinutes, 45)
        // De tip moet op een van de vaste duurkeuzes passen, zodat het scherm een segment kan kiezen.
        for level in EnergyLevel.allCases {
            if let minutes = level.suggestedBlockMinutes {
                XCTAssertTrue(StartSessionView.durationChips.contains(minutes))
            }
        }
        XCTAssertNil(EnergyReading(sleepMinutes: nil, steps: 9_000, hasRecentSleep: true).suggestedBlockMinutes,
                     "Zonder slaap van vannacht geen tip")
        XCTAssertEqual(EnergyReading(sleepMinutes: 300, steps: nil, hasRecentSleep: true).suggestedBlockMinutes, 25)
    }

    func testFactsLineShowsSleepAndSteps() {
        AppLanguage.set("nl")
        defer { AppLanguage.set(nil) }
        let both = EnergyFormat.facts(EnergyReading(sleepMinutes: 460, steps: 5_240, hasRecentSleep: true))
        XCTAssertNotNil(both)
        XCTAssertTrue(both?.contains("stappen") == true, both ?? "")
        XCTAssertNil(EnergyFormat.facts(EnergyReading(sleepMinutes: nil, steps: nil, hasRecentSleep: false)))
    }

    // MARK: Slaap × focus (alleen in het geheugen)

    private func block(day: Int, minutes: Int) -> StudySession {
        let start = at(14, dayOffset: -day)
        return StudySession(startedAt: start, endedAt: start.addingTimeInterval(Double(minutes) * 60),
                            plannedFocusMinutes: minutes, focusedMinutes: minutes,
                            task: "", subject: "", listName: "", strict: false, attempts: 0, completed: true,
                            reward: Rewards.sessionReward(focusedMinutes: minutes, completed: true))
    }

    func testPatternNeedsEnoughBlocksOnBothSides() {
        var nights: [Date: Int] = [:]
        var sessions: [StudySession] = []
        for day in 1...4 {
            nights[calendar.startOfDay(for: at(0, dayOffset: -day))] = 480
            sessions.append(block(day: day, minutes: 50))
        }
        // Alleen lange nachten: nog niets te vergelijken.
        XCTAssertNil(EnergyCalculator.sleepFocusPattern(nights: nights, sessions: sessions, calendar: calendar))
        for day in 5...7 {
            nights[calendar.startOfDay(for: at(0, dayOffset: -day))] = 300
            sessions.append(block(day: day, minutes: 30))
        }
        XCTAssertNil(EnergyCalculator.sleepFocusPattern(nights: nights, sessions: sessions, calendar: calendar),
                     "3 blokken na een korte nacht is te weinig")
        nights[calendar.startOfDay(for: at(0, dayOffset: -8))] = 300
        sessions.append(block(day: 8, minutes: 30))
        let pattern = EnergyCalculator.sleepFocusPattern(nights: nights, sessions: sessions, calendar: calendar)
        XCTAssertEqual(pattern, SleepFocusPattern(longerNightAverage: 50, shorterNightAverage: 30,
                                                  longerNightBlocks: 4, shorterNightBlocks: 4))
    }

    func testPatternIgnoresBlocksWithoutSleepData() {
        var nights: [Date: Int] = [:]
        var sessions: [StudySession] = []
        for day in 1...4 {
            nights[calendar.startOfDay(for: at(0, dayOffset: -day))] = 480
            sessions.append(block(day: day, minutes: 50))
        }
        // Blokken op dagen zonder slaapgegevens tellen nergens mee.
        for day in 10...20 { sessions.append(block(day: day, minutes: 10)) }
        XCTAssertNil(EnergyCalculator.sleepFocusPattern(nights: nights, sessions: sessions, calendar: calendar))
    }

    @MainActor
    func testPatternIsComputedInMemoryOnlyAndOnlyWhenConnected() async {
        let cal = Calendar.current
        let now = Date()
        let today = cal.startOfDay(for: now)
        var samples: [SleepSample] = []
        var sessions: [StudySession] = []
        for day in 1...8 {
            let morning = cal.date(byAdding: .day, value: -day, to: today)!
            let long = day % 2 == 0
            let end = morning.addingTimeInterval(7 * 3600)
            let start = end.addingTimeInterval(TimeInterval(-(long ? 480 : 300) * 60))
            samples.append(SleepSample(start: start, end: end, kind: .asleep))
            let begin = morning.addingTimeInterval(14 * 3600)
            let minutes = long ? 50 : 30
            sessions.append(StudySession(startedAt: begin, endedAt: begin.addingTimeInterval(Double(minutes) * 60),
                                         plannedFocusMinutes: minutes, focusedMinutes: minutes, task: "", subject: "",
                                         listName: "", strict: false, attempts: 0, completed: true,
                                         reward: Rewards.sessionReward(focusedMinutes: minutes, completed: true)))
        }
        // Niet gekoppeld: niets lezen en geen patroon.
        let notConnected = MockHealthProvider(needsRequest: true, samples: samples)
        let first = EnergyStore(provider: notConnected, defaults: defaults(), now: { now })
        await first.refresh()
        await first.loadPattern(sessions: sessions)
        XCTAssertNil(first.pattern)
        XCTAssertEqual(notConnected.readCount, 0)

        let provider = MockHealthProvider(needsRequest: false, samples: samples)
        let suite = defaults()
        let store = EnergyStore(provider: provider, defaults: suite, now: { now })
        await store.refresh()
        await store.loadPattern(sessions: sessions)
        XCTAssertEqual(store.pattern?.longerNightBlocks, 4)
        XCTAssertEqual(store.pattern?.longerNightAverage, 50)
        XCTAssertEqual(store.pattern?.shorterNightAverage, 30)
        // Niets bewaard behalve de twee instellingen.
        let keys = Set(suite.dictionaryRepresentation().keys).filter { $0.hasPrefix("energy.") }
        XCTAssertTrue(keys.isSubset(of: [EnergyStore.enabledKey, EnergyStore.offersKey]), "\(keys)")

        await store.setEnabled(false)
        XCTAssertNil(store.pattern, "Uitzetten wist het patroon uit het geheugen")
        await store.loadPattern(sessions: sessions)
        XCTAssertNil(store.pattern)
    }

    func testPatternWordingDoesNotClaimCauseOrJudge() {
        AppLanguage.set("nl")
        defer { AppLanguage.set(nil) }
        let text = L("Een patroon in jouw eigen gegevens van de laatste weken, geen oorzaak of advies. Dit blijft op je iPhone.")
        XCTAssertTrue(text.contains("geen oorzaak"))
        XCTAssertTrue(text.contains("iPhone"))
    }
}

/// De wandelring: een richtpunt zonder beloning.
final class WalkRingTests: XCTestCase {
    func testProgressIsClampedBetweenZeroAndOne() {
        XCTAssertEqual(EnergyCalculator.walkProgress(steps: nil), 0)
        XCTAssertEqual(EnergyCalculator.walkProgress(steps: -5), 0)
        XCTAssertEqual(EnergyCalculator.walkProgress(steps: 3_000), 0.5, accuracy: 0.001)
        XCTAssertEqual(EnergyCalculator.walkProgress(steps: 20_000), 1)
    }

    func testGoalAndRemainingSteps() {
        XCTAssertFalse(EnergyCalculator.walkGoalReached(steps: nil))
        XCTAssertFalse(EnergyCalculator.walkGoalReached(steps: EnergyCalculator.walkGoal - 1))
        XCTAssertTrue(EnergyCalculator.walkGoalReached(steps: EnergyCalculator.walkGoal))
        XCTAssertEqual(EnergyCalculator.stepsToWalkGoal(steps: 5_240), 760)
        XCTAssertEqual(EnergyCalculator.stepsToWalkGoal(steps: 9_000), 0)
        XCTAssertEqual(EnergyCalculator.stepsToWalkGoal(steps: nil), EnergyCalculator.walkGoal)
    }

    func testWalkingNeverAffectsTheEnergyScoreBeyondTheExistingCap() {
        XCTAssertEqual(EnergyCalculator.dailyScore(sleepMinutes: nil, steps: 50_000), 0.5)
    }
}
