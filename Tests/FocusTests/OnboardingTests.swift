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

/// De onboarding in dertien stappen en wat de antwoorden in de app veranderen.
final class OnboardingFlowTests: XCTestCase {
    func testThereAreThirteenSlidesInOrder() {
        XCTAssertEqual(OnboardingSlide.total, 13)
        XCTAssertEqual(OnboardingSlide.welcome.number, 1)
        XCTAssertEqual(OnboardingSlide.firstBlock.number, 13)
        XCTAssertNil(OnboardingSlide.welcome.previous, "Op de eerste stap kun je niet terug")
        XCTAssertNil(OnboardingSlide.firstBlock.next)
        for slide in OnboardingSlide.allCases.dropFirst() {
            XCTAssertEqual(slide.previous?.next, slide, "Terug en verder horen bij elkaar")
        }
    }

    func testOnlyTheNineQuestionsCanBeSkipped() {
        let questions = OnboardingSlide.allCases.filter(\.isQuestion)
        XCTAssertEqual(questions, [.level, .distraction, .challenge, .moment, .blockLength, .goal, .exams, .company, .steps])
        XCTAssertFalse(OnboardingSlide.apps.isQuestion, "Schermtijd is geen vraag")
    }

    func testSkippedAnswersLeaveEverythingAtItsDefault() {
        let prefs = StudyPrefs()
        XCTAssertEqual(prefs.defaultBlockMinutes, 25)
        XCTAssertEqual(prefs.firstBlockMinutes, 25)
        XCTAssertEqual(prefs.suggestedGoal, 5)
        XCTAssertTrue(prefs.showsRankOnHome)
        XCTAssertFalse(prefs.suggestsExamSetup(hasExams: false))
        XCTAssertFalse(prefs.hasOnboardingAnswers)
    }

    func testBlockLengthBecomesTheDefaultBlock() {
        let prefs = StudyPrefs(blockMinutes: 45)
        XCTAssertEqual(prefs.defaultBlockMinutes, 45)
        XCTAssertEqual(prefs.firstBlockMinutes, 45)
    }

    func testStrugglingToStartGivesAShortFirstBlock() {
        XCTAssertEqual(StudyPrefs(challenge: .starting, blockMinutes: 60).firstBlockMinutes, 15)
        XCTAssertEqual(StudyPrefs(challenge: .starting).firstBlockMinutes, 15)
        // Een gekozen duur korter dan 15 minuten bestaat niet, maar het eerste blok wordt nooit langer.
        XCTAssertEqual(StudyPrefs(challenge: .focus, blockMinutes: 60).firstBlockMinutes, 60)
        XCTAssertEqual(StudyPrefs(challenge: .starting, blockMinutes: 60).defaultBlockMinutes, 60)
    }

    func testLevelSuggestsAGoalThatIsAnOption() {
        for level in StudyLevel.allCases {
            XCTAssertTrue(WeeklyGoal.options.contains(level.suggestedGoalHours))
        }
        XCTAssertEqual(StudyPrefs(level: .university).suggestedGoal, 15)
        XCTAssertEqual(StudyPrefs(weeklyGoalHours: 3, level: .university).suggestedGoal, 3, "Je eigen antwoord wint")
    }

    func testSoloHidesTheRankOnHome() {
        XCTAssertFalse(StudyPrefs(company: .solo).showsRankOnHome)
        XCTAssertTrue(StudyPrefs(company: .together).showsRankOnHome)
    }

    func testNearExamWithoutExamsSuggestsSettingOneUp() {
        XCTAssertTrue(StudyPrefs(examHorizon: .soon).suggestsExamSetup(hasExams: false))
        XCTAssertTrue(StudyPrefs(examHorizon: .mid).suggestsExamSetup(hasExams: false))
        XCTAssertFalse(StudyPrefs(examHorizon: .soon).suggestsExamSetup(hasExams: true))
        XCTAssertFalse(StudyPrefs(examHorizon: .later).suggestsExamSetup(hasExams: false))
        XCTAssertFalse(StudyPrefs(examHorizon: ExamHorizon.noExams).suggestsExamSetup(hasExams: false))
    }

    func testMomentStillDrivesTheSuggestedBlockTime() {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Europe/Amsterdam")!
        let now = cal.date(from: DateComponents(year: 2027, month: 1, day: 10, hour: 15))!
        let next = StudyPrefs(studyMoment: .morning).suggestedNextBlock(after: now, calendar: cal)
        XCTAssertEqual(cal.dateComponents([.day, .hour, .minute], from: next), DateComponents(day: 11, hour: 9, minute: 0))
    }

    func testNewAnswersSurviveARoundTripAndOldFilesStillLoad() throws {
        let prefs = StudyPrefs(distraction: .video, studyMoment: .evening, weeklyGoalHours: 10,
                               level: .hbo, challenge: .planning, blockMinutes: 60, examHorizon: .mid, company: .solo)
        let decoded = try JSONDecoder().decode(StudyPrefs.self, from: JSONEncoder().encode(prefs))
        XCTAssertEqual(decoded, prefs)
        // Een bestand van vóór de nieuwe vragen heeft alleen de oude velden.
        let old = try JSONDecoder().decode(StudyPrefs.self, from: Data(#"{"distraction":"social","weeklyGoalHours":5}"#.utf8))
        XCTAssertEqual(old.distraction, .social)
        XCTAssertNil(old.level)
        XCTAssertEqual(old.defaultBlockMinutes, 25)
    }

    func testEveryChoiceHasAReadableTitle() {
        XCTAssertTrue(StudyLevel.allCases.allSatisfy { !$0.title.isEmpty })
        XCTAssertTrue(StudyChallenge.allCases.allSatisfy { !$0.title.isEmpty && !$0.tip.isEmpty && !$0.systemImage.isEmpty })
        XCTAssertTrue(ExamHorizon.allCases.allSatisfy { !$0.title.isEmpty })
        XCTAssertTrue(StudyCompany.allCases.allSatisfy { !$0.title.isEmpty })
    }

    // MARK: Hervatten

    func testNothingSavedStartsAtTheWelcome() {
        XCTAssertEqual(OnboardingSlide.resume(from: nil, canStartFirstBlock: false), .welcome)
        XCTAssertEqual(OnboardingSlide.resume(from: 99, canStartFirstBlock: true), .welcome, "Een ongeldige stap valt terug op het begin")
        XCTAssertEqual(OnboardingSlide.resume(from: -1, canStartFirstBlock: true), .welcome)
    }

    func testResumeReturnsTheSavedSlide() {
        for slide in OnboardingSlide.allCases where slide != .firstBlock {
            XCTAssertEqual(OnboardingSlide.resume(from: slide.rawValue, canStartFirstBlock: false), slide)
        }
    }

    func testResumeNeverLandsOnAStartButtonWithoutBlocking() {
        XCTAssertEqual(OnboardingSlide.resume(from: OnboardingSlide.firstBlock.rawValue, canStartFirstBlock: false), .apps,
                       "Zonder toestemming of apps hervat je bij Schermtijd")
        XCTAssertEqual(OnboardingSlide.resume(from: OnboardingSlide.firstBlock.rawValue, canStartFirstBlock: true), .firstBlock)
    }

    func testOnboardingStepSurvivesARoundTripAndOldFilesHaveNone() throws {
        var prefs = StudyPrefs(level: .hbo)
        prefs.onboardingStep = OnboardingSlide.goal.rawValue
        let decoded = try JSONDecoder().decode(StudyPrefs.self, from: JSONEncoder().encode(prefs))
        XCTAssertEqual(decoded.onboardingStep, OnboardingSlide.goal.rawValue)
        XCTAssertEqual(decoded.level, .hbo, "Antwoorden blijven bewaard naast de stap")
        let old = try JSONDecoder().decode(StudyPrefs.self, from: Data(#"{"level":"mbo"}"#.utf8))
        XCTAssertNil(old.onboardingStep)
        XCTAssertEqual(OnboardingSlide.resume(from: old.onboardingStep, canStartFirstBlock: false), .welcome)
    }

    // MARK: Zichtbare personalisatie in "Jouw studieplan"

    func testPlanShowsWhatTheAnswersChanged() {
        let prefs = StudyPrefs(level: .university, challenge: .starting, blockMinutes: 60, examHorizon: .soon, company: .solo)
        XCTAssertNotNil(prefs.goalPlanDetail, "Je weekdoel komt uit je niveau en dat staat erbij")
        XCTAssertNotNil(prefs.firstBlockPlanDetail, "Een kort eerste blok krijgt een reden")
        XCTAssertNotNil(prefs.examPlanValue)
        XCTAssertNotNil(prefs.rankPlanValue)
        XCTAssertNotEqual(StudyPrefs(company: .solo).rankPlanValue, StudyPrefs(company: .together).rankPlanValue)
    }

    func testPlanSaysNothingAboutQuestionsYouSkipped() {
        let prefs = StudyPrefs()
        XCTAssertNil(prefs.goalPlanDetail)
        XCTAssertNil(prefs.firstBlockPlanDetail)
        XCTAssertNil(prefs.examPlanValue)
        XCTAssertNil(prefs.rankPlanValue)
    }

    func testOwnGoalOrBlockLengthNeedsNoExplanation() {
        XCTAssertNil(StudyPrefs(weeklyGoalHours: 10, level: .hbo).goalPlanDetail, "Je koos zelf een doel")
        XCTAssertNil(StudyPrefs(challenge: .starting, blockMinutes: 15).firstBlockPlanDetail, "Het eerste blok is niet korter dan je standaard")
        XCTAssertNil(StudyPrefs(challenge: .focus, blockMinutes: 60).firstBlockPlanDetail)
        XCTAssertNil(StudyPrefs(examHorizon: .noExams).examPlanValue)
        XCTAssertNotNil(StudyPrefs(examHorizon: .later).examPlanValue)
    }

    func testBlockLengthOptionsMatchTheStartScreen() {
        XCTAssertEqual(BlockLength.options, StartSessionView.durationChips)
        XCTAssertTrue(BlockLength.options.contains(BlockLength.defaultMinutes))
    }

    func testStepHabitSetsAGentleWalkingGoal() {
        XCTAssertEqual(StudyPrefs(stepHabit: .few).stepGoal, 4_000)
        XCTAssertEqual(StudyPrefs(stepHabit: .lots).stepGoal, 10_000)
        XCTAssertNil(StudyPrefs().stepGoal, "Overgeslagen: geen doel")
        XCTAssertNil(StudyPrefs().stepsPlanValue)
        XCTAssertNotNil(StudyPrefs(stepHabit: .some).stepsPlanValue)
        let goals = StepHabit.allCases.map(\.dailyGoal)
        XCTAssertEqual(goals, goals.sorted(), "Meer lopen geeft een hoger of gelijk doel")
        XCTAssertTrue(goals.allSatisfy { $0 <= 10_000 })
        XCTAssertTrue(StudyPrefs(stepHabit: .few).hasOnboardingAnswers)
    }

    func testStepHabitSurvivesSavingAndOldFilesStillLoad() throws {
        let data = try JSONEncoder().encode(StudyPrefs(stepHabit: .many))
        XCTAssertEqual(try JSONDecoder().decode(StudyPrefs.self, from: data).stepHabit, .many)
        let old = try JSONDecoder().decode(StudyPrefs.self, from: Data("{}".utf8))
        XCTAssertNil(old.stepHabit)
    }

    func testWalkGoalProgressAndMessages() {
        XCTAssertEqual(WalkGoal.progress(steps: 3_000, goal: 6_000), 0.5)
        XCTAssertEqual(WalkGoal.progress(steps: 9_000, goal: 6_000), 1, "Boven het doel blijft de balk vol")
        XCTAssertNil(WalkGoal.progress(steps: 100, goal: 0))
        XCTAssertTrue(WalkGoal.isReached(steps: 6_000, goal: 6_000))
        XCTAssertFalse(WalkGoal.isReached(steps: 5_999, goal: 6_000))
        XCTAssertEqual(WalkGoal.breaksLeft(steps: 5_400, goal: 6_000), 1)
        XCTAssertEqual(WalkGoal.breaksLeft(steps: 2_000, goal: 6_000), 4)
        XCTAssertEqual(WalkGoal.breaksLeft(steps: 7_000, goal: 6_000), 1, "Minimaal één pauze")
    }

    func testFunnelTracksAllThirteenSlides() {
        XCTAssertEqual(FunnelLog.onboardingSlides, 1...13)
    }
}
