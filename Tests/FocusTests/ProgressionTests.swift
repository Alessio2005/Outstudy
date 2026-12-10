import XCTest
@testable import Focus

/// Weekritme, seizoenen, XP-grenzen, attributen, records, prestaties en de migratie van oude gegevens.
final class ProgressionTests: XCTestCase {
    private let tz = TimeZone(identifier: "Europe/Amsterdam")!
    private var cal: Calendar {
        var c = Calendar(identifier: .iso8601)
        c.timeZone = tz
        return c
    }

    /// Maandag 7 december 2026 is het begin van ISO-week 50.
    private func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 10, _ min: Int = 0) -> Date {
        cal.date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: min))!
    }

    private func session(_ start: Date, minutes: Int, attempts: Int = 0, completed: Bool = true, strict: Bool = false) -> StudySession {
        StudySession(startedAt: start, endedAt: start.addingTimeInterval(Double(minutes) * 60),
                     plannedFocusMinutes: minutes, focusedMinutes: minutes, task: "", subject: "", listName: "",
                     strict: strict, attempts: attempts, completed: completed,
                     reward: Rewards.sessionReward(focusedMinutes: minutes, completed: completed))
    }

    // MARK: Weekritme

    func testWeekStartsOnMonday() {
        XCTAssertEqual(ProgressCalendar.startOfWeek(date(2026, 12, 10), calendar: cal), date(2026, 12, 7, 0))
        XCTAssertEqual(ProgressCalendar.startOfWeek(date(2026, 12, 13, 23), calendar: cal), date(2026, 12, 7, 0))
        XCTAssertEqual(ProgressCalendar.weekKey(date(2026, 12, 10), calendar: cal), "2026-W50")
    }

    func testRhythmCountsStudyDaysAndRestDays() {
        var settings = ProgressSettings()
        settings.rhythmTargetDays = 5
        settings.restWeekdays = [1] // zondag
        let sessions = [
            session(date(2026, 12, 7), minutes: 30),
            session(date(2026, 12, 8), minutes: 5),   // te kort voor een studiedag
            session(date(2026, 12, 9), minutes: 60),
            session(date(2026, 12, 11), minutes: 45),
        ]
        // Op zondag: drie studiedagen plus de rustdag.
        let sunday = WeekRhythm.week(containing: date(2026, 12, 13, 20), sessions: sessions, settings: settings,
                                     now: date(2026, 12, 13, 20), calendar: cal)
        XCTAssertEqual(sunday.studiedDays, 3)
        XCTAssertEqual(sunday.rhythmDays, 4)
        XCTAssertEqual(sunday.minutes, 140)
        XCTAssertFalse(sunday.rhythmReached)

        // Een rustdag in de toekomst telt nog niet mee.
        let friday = WeekRhythm.week(containing: date(2026, 12, 11, 20), sessions: sessions, settings: settings,
                                     now: date(2026, 12, 11, 20), calendar: cal)
        XCTAssertEqual(friday.rhythmDays, 3)
    }

    func testMissedDayBreaksNothing() {
        // Weekritme kent geen "op rij": een gat midden in de week verlaagt niets.
        let settings = ProgressSettings()
        let withGap = [7, 9, 11, 12, 13].map { session(date(2026, 12, $0), minutes: 30) }
        let week = WeekRhythm.week(containing: date(2026, 12, 13, 20), sessions: withGap, settings: settings,
                                   now: date(2026, 12, 13, 20), calendar: cal)
        XCTAssertEqual(week.rhythmDays, 5)
        XCTAssertTrue(week.rhythmReached)
    }

    func testWeekGoal() {
        var settings = ProgressSettings()
        settings.weeklyGoalMinutes = 120
        let week = WeekRhythm.week(containing: date(2026, 12, 9), sessions: [session(date(2026, 12, 8), minutes: 130)],
                                   settings: settings, now: date(2026, 12, 9), calendar: cal)
        XCTAssertTrue(week.goalReached)
        XCTAssertEqual(week.goalProgress, 1)
    }

    // MARK: XP

    func testDailyXPStopsAfterSixHours() {
        XCTAssertEqual(Rewards.sessionReward(focusedMinutes: 90, completed: true, creditedToday: 300).xp, 60)
        XCTAssertEqual(Rewards.sessionReward(focusedMinutes: 90, completed: true, creditedToday: 360).xp, 0)
        // Pauzetegoed blijft gewoon gelden.
        XCTAssertEqual(Rewards.sessionReward(focusedMinutes: 90, completed: true, creditedToday: 360).freeMinutes, 10)
    }

    func testCreditedMinutesIgnoreOldCleanBonus() {
        // Oude blokken hadden 20% bonus-XP; voor de daglimiet tellen alleen de minuten.
        var old = session(date(2026, 12, 7, 9), minutes: 50)
        old.reward = SessionReward(xp: 60, coins: 5, freeMinutes: 10)
        XCTAssertEqual(XPRules.creditedMinutes(on: date(2026, 12, 7, 15), sessions: [old], calendar: cal), 50)
    }

    func testBreakSuggestionAfterThreeHours() {
        let start = date(2026, 12, 7, 9)
        let blocks = [
            session(start, minutes: 60),
            session(start.addingTimeInterval(65 * 60), minutes: 60),
            session(start.addingTimeInterval(130 * 60), minutes: 60),
        ]
        let end = start.addingTimeInterval(190 * 60)
        XCTAssertEqual(XPRules.continuousMinutes(blocks, now: end), 180)
        XCTAssertTrue(XPRules.suggestsBreak(blocks, now: end))
        // Na een echte pauze van een uur niet meer.
        XCTAssertFalse(XPRules.suggestsBreak(blocks, now: end.addingTimeInterval(3600)))
        // Met een lange pauze ertussen ook niet.
        let split = [session(start, minutes: 100), session(start.addingTimeInterval(160 * 60), minutes: 100)]
        XCTAssertFalse(XPRules.suggestsBreak(split, now: start.addingTimeInterval(260 * 60)))
    }

    func testLevelsNeverDropBecauseXPOnlyGrows() {
        // Level hangt alleen af van XP, en XP wordt alleen opgeteld.
        for xp in stride(from: 0, to: 20_000, by: 37) {
            XCTAssertLessThanOrEqual(Rewards.level(forXP: xp), Rewards.level(forXP: xp + 1))
        }
    }

    // MARK: Seizoenen

    func testSeasonWeeksAndExamWeek() {
        let season = Season(id: 1, start: date(2026, 11, 9, 0), weeks: 8, goalMinutes: 4800)
        XCTAssertEqual(season.end(calendar: cal), date(2027, 1, 4, 0))
        XCTAssertEqual(season.weekNumber(date(2026, 11, 9), calendar: cal), 1)
        XCTAssertEqual(season.weekNumber(date(2026, 12, 30), calendar: cal), 8)
        XCTAssertTrue(season.isExamWeek(date(2026, 12, 30), calendar: cal))
        XCTAssertFalse(season.isExamWeek(date(2026, 12, 27), calendar: cal))
        XCTAssertEqual(season.daysLeft(date(2026, 12, 30), calendar: cal), 5)
    }

    func testSeasonRollsOverAndKeepsRecord() {
        let season = Season(id: 1, start: date(2026, 9, 7, 0), weeks: 10, goalMinutes: 600)
        let sessions = [session(date(2026, 9, 8), minutes: 400), session(date(2026, 10, 1), minutes: 300)]
        let now = date(2026, 11, 18)
        let roll = Seasons.rollOver(current: season, sessions: sessions, now: now, calendar: cal)
        XCTAssertEqual(roll?.archived.minutes, 700)
        XCTAssertEqual(roll?.archived.studiedDays, 2)
        XCTAssertEqual(roll?.archived.goalReached, true)
        XCTAssertEqual(roll?.next.id, 2)
        XCTAssertEqual(roll?.next.start, season.end(calendar: cal), "Direct aansluitend als de app in de volgende periode opent")
        XCTAssertNil(Seasons.rollOver(current: season, sessions: sessions, now: date(2026, 10, 1), calendar: cal))
    }

    func testLongAbsenceStartsSeasonThisWeek() {
        let season = Season(id: 3, start: date(2025, 1, 6, 0), weeks: 10, goalMinutes: 600)
        let roll = Seasons.rollOver(current: season, sessions: [], now: date(2026, 12, 10), calendar: cal)
        XCTAssertEqual(roll?.next.start, date(2026, 12, 7, 0))
        XCTAssertEqual(roll?.next.id, 4)
    }

    func testSeasonMapHasOneCellPerDay() {
        let season = Season(id: 1, start: date(2026, 12, 7, 0), weeks: 9, goalMinutes: 3000)
        let map = SeasonMapData.make(season: season, sessions: [session(date(2026, 12, 8), minutes: 90)],
                                     settings: ProgressSettings(), now: date(2026, 12, 9), calendar: cal)
        XCTAssertEqual(map.weeks.count, 9)
        XCTAssertTrue(map.weeks.allSatisfy { $0.count == 7 })
        XCTAssertEqual(map.examWeekIndex, 8)
        XCTAssertEqual(map.weeks[0][1].intensity, 4)
        XCTAssertTrue(map.weeks[0][2].isToday)
        XCTAssertTrue(map.weeks[0][3].isFuture)
        XCTAssertEqual(map.minutes, 90)
    }

    func testIntensityThresholds() {
        XCTAssertEqual(WeekRhythm.intensity(minutes: 5), 0)
        XCTAssertEqual(WeekRhythm.intensity(minutes: 20), 1)
        XCTAssertEqual(WeekRhythm.intensity(minutes: 45), 2)
        XCTAssertEqual(WeekRhythm.intensity(minutes: 70), 3)
        XCTAssertEqual(WeekRhythm.intensity(minutes: 85), 4)
    }

    // MARK: Attributen

    func testAttributesWorkWithoutHealth() {
        let now = date(2026, 12, 10, 20)
        let sessions = (0..<20).map { session(date(2026, 11, 20 + $0 / 2, 9 + $0 % 2 * 4), minutes: 50) }
        let focus = Attributes.focus(sessions, settings: ProgressSettings(), now: now, calendar: cal)
        let rhythm = Attributes.rhythm(sessions, settings: ProgressSettings(), now: now, calendar: cal)
        XCTAssertNotNil(focus)
        XCTAssertNotNil(rhythm)
        XCTAssertTrue((0...100).contains(focus!))
        XCTAssertTrue((0...100).contains(rhythm!))
        XCTAssertNil(Attributes.focus([], settings: ProgressSettings(), now: now, calendar: cal))
    }

    // MARK: Records

    func testRecordsAndImprovement() {
        let before = PersonalRecords.make(sessions: [session(date(2026, 12, 7), minutes: 50, attempts: 2)],
                                          pastSeasons: [], current: nil, calendar: cal)
        XCTAssertEqual(before.longestBlock, 50)
        XCTAssertEqual(before.longestCleanBlock, 0)
        let after = PersonalRecords.make(sessions: [session(date(2026, 12, 7), minutes: 50, attempts: 2),
                                                    session(date(2026, 12, 8), minutes: 70)],
                                         pastSeasons: [], current: nil, calendar: cal)
        XCTAssertEqual(after.bestWeekMinutes, 120)
        // Langste blok en beste week verbeterd; het eerste schone blok telt niet als "nieuw record".
        XCTAssertEqual(Set(after.improved(over: before)), [.longestBlock, .bestWeek])
    }

    // MARK: Prestaties

    func testAchievementIDsThatExistedStayTheSame() {
        for id in ["first", "hours10", "hours50", "clean10", "strict", "parker"] {
            XCTAssertNotNil(Achievement(rawValue: id), "\(id) moet behaald blijven na de update")
        }
        XCTAssertLessThanOrEqual(Achievement.allCases.count, 12, "Klein aantal prestaties")
    }

    // MARK: Migratie

    func testOldProfileDecodesWithoutLosingXP() throws {
        let json = """
        {"xp": 1234, "coins": 48, "pauseBank": 30, "streak": 5, "lastStreakDay": 20000, "freezes": 1,
         "themeID": "ocean", "ownedThemes": ["teal", "ocean"], "darkMode": 0, "onboardingDone": true,
         "achievements": ["first", "streak3"], "nickname": "Sam"}
        """
        let profile = try JSONDecoder().decode(Profile.self, from: Data(json.utf8))
        XCTAssertEqual(profile.xp, 1234)
        XCTAssertEqual(profile.pauseBank, 30)
        XCTAssertEqual(profile.coins, 48, "Oude waarde blijft bewaard, al wordt hij niet meer gebruikt")
        XCTAssertEqual(profile.achievements, ["first", "streak3"])
        XCTAssertEqual(profile.progressionVersion, 0)
        XCTAssertNil(profile.season)
        XCTAssertEqual(profile.progress, ProgressSettings())

        // Heen en terug: niets gaat verloren.
        let again = try JSONDecoder().decode(Profile.self, from: JSONEncoder().encode(profile))
        XCTAssertEqual(again, profile)
    }

    func testProfileWithMissingOrWrongFieldsStillLoads() throws {
        let json = #"{"xp": 99, "nickname": 5, "progress": {"weeklyGoalMinutes": 300}}"#
        let profile = try JSONDecoder().decode(Profile.self, from: Data(json.utf8))
        XCTAssertEqual(profile.xp, 99)
        XCTAssertEqual(profile.nickname, "")
        XCTAssertEqual(profile.progress.weeklyGoalMinutes, 300)
        XCTAssertEqual(profile.progress.rhythmTargetDays, 5)
    }

    func testOldSessionWithCoinsAndWithoutScheduledDecodes() throws {
        let json = """
        [{"id": "8C5B7B3E-7E2A-4C1E-9D7E-1B2C3D4E5F60", "startedAt": 786000000, "endedAt": 786003000,
          "plannedFocusMinutes": 50, "focusedMinutes": 50, "task": "T", "subject": "", "listName": "L",
          "strict": false, "attempts": 0, "completed": true, "reward": {"xp": 60, "coins": 5, "freeMinutes": 10}}]
        """
        let sessions = try JSONDecoder().decode([StudySession].self, from: Data(json.utf8))
        XCTAssertEqual(sessions.count, 1)
        XCTAssertEqual(sessions[0].reward.xp, 60)
        XCTAssertFalse(sessions[0].scheduled)
    }

    func testLegacyStreakForLeaderboard() {
        let now = date(2026, 12, 10, 8)
        let sessions = [8, 9].map { session(date(2026, 12, $0), minutes: 30) } + [session(date(2026, 12, 6), minutes: 30)]
        // Vandaag nog niets: telt niet als onderbreking.
        XCTAssertEqual(LegacyStreak.daysInRow(sessions, now: now, calendar: cal), 2)
    }
}
