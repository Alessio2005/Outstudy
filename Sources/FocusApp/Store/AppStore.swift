import DeviceActivity
import FamilyControls
import Foundation
import SwiftUI
import UserNotifications

/// Alles rond studieblokken: profiel, geschiedenis, parkeerlijst, blokkeerlijsten en het lopende blok.
/// Gegevens staan alleen op dit toestel (JSON in de App Group-map).
@MainActor
final class AppStore: ObservableObject {
    @Published private(set) var profile: Profile
    @Published private(set) var sessions: [StudySession]
    @Published private(set) var notes: [ParkedNote]
    @Published private(set) var lists: [BlockList]
    /// Tentamens en deadlines (tab Plannen).
    @Published private(set) var active: ActiveSession?
    @Published var lastResult: SessionResult?
    @Published var lastError: String?
    /// Onboarding-antwoorden, laatste blok en volgend gepland blok (`prefs.json`).
    @Published private(set) var prefs: StudyPrefs
    /// Funnelmeting, alleen op dit toestel (`funnel.json`). Zie `FunnelLog`.
    @Published private(set) var funnel: FunnelLog

    private let center = DeviceActivityCenter()
    private let folder: URL

    init() {
        let fm = FileManager.default
        let base = fm.containerURL(forSecurityApplicationGroupIdentifier: FocusShared.appGroup)
            ?? fm.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let dir = base.appendingPathComponent("FocusBlok", isDirectory: true) // l10n-ok: oude mapnaam blijft, anders zijn gegevens weg
        folder = dir

        profile = Self.read(Profile.self, "profile.json", in: dir) ?? Profile()
        sessions = Self.read([StudySession].self, "sessions.json", in: dir) ?? []
        notes = Self.read([ParkedNote].self, "notes.json", in: dir) ?? []
        lists = Self.read([BlockList].self, "lists.json", in: dir) ?? [BlockList(name: L("Social media", comment: "Naam van de eerste blokkeerlijst"))]
        active = FocusShared.activeSession()
        prefs = Self.read(StudyPrefs.self, "prefs.json", in: dir) ?? StudyPrefs()
        funnel = Self.read(FunnelLog.self, "funnel.json", in: dir) ?? FunnelLog()

        do {
            try LocalFiles.prepareFolder(dir)
        } catch {
            lastError = L("De opslagmap kon niet worden beveiligd (\(error.localizedDescription)).")
        }
        // Een export is alleen bedoeld om direct te delen; restanten van een vorige keer gaan weg.
        try? LocalFiles.removeExports()
        // Na de map: eenmalige overstap naar weekritme en seizoenen, en een afgelopen seizoen afsluiten.
        migrateProgression()
        rollOverSeason()
    }

    // MARK: Opslag

    private static func read<T: Decodable>(_ type: T.Type, _ name: String, in folder: URL) -> T? {
        let url = folder.appendingPathComponent(name)
        guard let data = try? Data(contentsOf: url) else { return nil }
        do {
            return try JSONDecoder().decode(type, from: data)
        } catch {
            // Niet te lezen (bijv. een bestand van een nieuwere versie)? Bewaar het origineel naast de
            // nieuwe gegevens, zodat het bij de volgende keer opslaan niet verloren gaat.
            let copy = folder.appendingPathComponent("unreadable-\(Int(Date().timeIntervalSince1970))-\(name)") // l10n-ok
            try? LocalFiles.write(data, to: copy)
            return nil
        }
    }

    private func write<T: Encodable>(_ value: T, _ name: String) {
        do {
            let data = try JSONEncoder().encode(value)
            try LocalFiles.write(data, to: folder.appendingPathComponent(name))
        } catch {
            lastError = L("Opslaan is mislukt (\(name)): \(error.localizedDescription)")
        }
    }

    private func saveProfile() { write(profile, "profile.json") }
    private func saveSessions() { write(sessions, "sessions.json") }
    private func saveNotes() { write(notes, "notes.json") }
    private func saveLists() { write(lists, "lists.json") }
    private func savePrefs() { write(prefs, "prefs.json") }
    private func saveFunnel() {
        #if DEBUG
        if ScreenshotMode.isOn { return }
        #endif
        write(funnel, "funnel.json")
    }

    func updateProfile(_ change: (inout Profile) -> Void) {
        change(&profile)
        saveProfile()
    }

    // MARK: Afgeleide waarden

    var theme: AppTheme { .graphite }
    var level: Int { Rewards.level(forXP: profile.xp) }
    /// Dagen op rij, alleen voor de gedeelde ranglijst (serverveld). De app toont het weekritme.
    var currentStreak: Int { LegacyStreak.daysInRow(sessions) }

    var thisWeek: WeekSummary { WeekRhythm.week(containing: Date(), sessions: sessions, settings: profile.progress) }
    var currentSeason: Season { profile.season ?? Seasons.first(now: Date(), settings: profile.progress) }
    var seasonMap: SeasonMapData {
        SeasonMapData.make(season: currentSeason, sessions: sessions, settings: profile.progress, now: Date())
    }
    var records: PersonalRecords {
        PersonalRecords.make(sessions: sessions, pastSeasons: profile.pastSeasons, current: profile.season)
    }

    /// Bron voor Energie (Apple Health). Zonder bron blijft Energie leeg en werkt alles gewoon.
    var energySource: EnergySource?

    func attribute(_ kind: AttributeKind) -> Int? {
        let now = Date()
        switch kind {
        case .focus: return Attributes.focus(sessions, settings: profile.progress, now: now)
        case .rhythm: return Attributes.rhythm(sessions, settings: profile.progress, now: now)
        case .energy: return energySource?.energyScore(now: now)
        }
    }

    /// Studeer je al 3 uur (bijna) aan één stuk? Dan stelt de app eerst een pauze voor.
    var suggestsBreak: Bool { XPRules.suggestsBreak(sessions, now: Date()) }
    var attempts: Int { FocusShared.sessionAttempts }

    /// De app volgt altijd licht/donker van iOS (HIG: geen eigen weergave-instelling in de app).
    /// `profile.darkMode` blijft bestaan zodat oude exports en back-ups blijven werken.
    var colorScheme: ColorScheme? { nil }

    func minutes(on day: Date) -> Int {
        let cal = Calendar.current
        return sessions.filter { cal.isDate($0.startedAt, inSameDayAs: day) }.reduce(0) { $0 + $1.focusedMinutes }
    }

    var minutesToday: Int { minutes(on: Date()) }
    var totalMinutes: Int { sessions.reduce(0) { $0 + $1.focusedMinutes } }
    var completedCount: Int { sessions.filter(\.completed).count }

    var recentSubjects: [String] {
        var seen = Set<String>()
        return sessions.map(\.subject).filter { !$0.isEmpty && seen.insert($0).inserted }.prefix(8).map { $0 }
    }

    func notes(for session: ActiveSession) -> [ParkedNote] {
        notes.filter { $0.sessionStart == session.startedAt }
    }

    // MARK: Blokkeerlijsten

    func save(_ list: BlockList) {
        var list = list
        list.name = InputLimits.clean(list.name, to: InputLimits.listName)
        if let i = lists.firstIndex(where: { $0.id == list.id }) { lists[i] = list } else { lists.append(list) }
        saveLists()
    }

    func delete(_ list: BlockList) {
        lists.removeAll { $0.id == list.id }
        saveLists()
    }

    // MARK: Parkeerlijst

    func park(_ text: String) {
        let trimmed = InputLimits.clean(text, to: InputLimits.note)
        guard !trimmed.isEmpty else { return }
        notes.insert(ParkedNote(sessionStart: active?.startedAt, text: trimmed), at: 0)
        saveNotes()
    }

    func toggle(_ note: ParkedNote) {
        guard let i = notes.firstIndex(where: { $0.id == note.id }) else { return }
        notes[i].done.toggle()
        saveNotes()
    }

    func delete(_ note: ParkedNote) {
        notes.removeAll { $0.id == note.id }
        saveNotes()
    }

    // MARK: Studieblok starten

    /// Kan iOS op dit moment echt blokkeren?
    static var canBlock: Bool { AuthorizationCenter.shared.authorizationStatus == .approved }

    func start(task: String, subject: String, plan: SessionPlan, list: BlockList, strict: Bool,
               secondsToStart: Int? = nil) {
        // Een studieblok belooft echte blokkade (en beloningen). Zonder toestemming of zonder
        // gekozen apps start het daarom niet; het startscherm legt uit wat er nog nodig is.
        guard Self.canBlock, list.hasSelection else {
            lastError = L("Studieblok niet gestart: geef Schermtijd-toestemming en kies apps in je blokkeerlijst.")
            updateFunnel { $0.startFailed() }
            return
        }
        // Een oude foutmelding hoort niet bij dit blok: begin schoon, zodat alles wat er nu verschijnt
        // (zoals een mislukte achtergrondbewaking) ook echt bij dit blok hoort.
        lastError = nil
        let session = ActiveSession(
            startedAt: Date(), plan: plan,
            task: InputLimits.clean(task, to: InputLimits.task),
            subject: InputLimits.clean(subject, to: InputLimits.subject),
            listName: list.name, selection: list.selection, strict: strict
        )
        lastResult = nil
        FocusShared.setActiveSession(session)
        FocusShared.sessionAttempts = 0
        active = session
        Blocker.blockSession(session)
        scheduleMonitoring(for: session)
        scheduleNotifications(for: session)

        updatePrefs {
            $0.lastBlock = LastBlock(task: session.task, subject: session.subject, plan: plan,
                                     listID: list.id, strict: strict)
            // Het geplande blok is nu begonnen (of vervangen door dit blok).
            if let planned = $0.nextPlanned, planned < Date().addingTimeInterval(3 * 3600) { $0.nextPlanned = nil }
        }
        updateFunnel { $0.blockStarted(secondsToStart: secondsToStart) }
        rememberLastBlock(task: session.task, subject: session.subject, plan: plan, list: list, strict: strict)
        publishWidgets()
    }

    /// Elke focusronde krijgt een eigen DeviceActivity-interval, zodat de extensie
    /// ook bij een gesloten app blokkeert en weer vrijgeeft.
    private func scheduleMonitoring(for session: ActiveSession) {
        stopSessionMonitoring()
        let cal = Calendar.current
        let parts: Set<Calendar.Component> = [.year, .month, .day, .hour, .minute, .second]
        for window in session.plan.focusWindows(from: session.startedAt) {
            let schedule = DeviceActivitySchedule(
                intervalStart: cal.dateComponents(parts, from: window.start),
                intervalEnd: cal.dateComponents(parts, from: window.end),
                repeats: false
            )
            do {
                try center.startMonitoring(ActivityNaming.name(.session, id: session.id, index: window.round), during: schedule)
            } catch {
                lastError = L("Achtergrondbewaking lukte niet (\(error.localizedDescription)). Open Outstudy na je blok om de apps vrij te geven.")
            }
        }
    }

    private func stopSessionMonitoring() {
        let names = center.activities.filter {
            guard let kind = ActivityNaming.parse($0)?.kind else { return false }
            return kind == .session || kind == .pause
        }
        if !names.isEmpty { center.stopMonitoring(names) }
    }

    private func scheduleNotifications(for session: ActiveSession) {
        let nc = UNUserNotificationCenter.current()
        Self.removeSessionNotifications()
        func add(_ id: String, _ title: String, _ body: String, at date: Date) {
            let seconds = date.timeIntervalSinceNow
            guard seconds > 1 else { return }
            let content = UNMutableNotificationContent()
            content.title = title
            content.body = body
            content.sound = .default
            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: seconds, repeats: false)
            nc.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
        }
        let windows = session.plan.focusWindows(from: session.startedAt)
        for window in windows where window.round < session.plan.rounds {
            add("break.\(window.round)", L("Pauze!", comment: "Titel van melding"),
                L("Ronde \(window.round) zit erop. Even \(session.plan.breakMinutes) min pauze.", comment: "Melding"), at: window.end)
            if let next = windows.first(where: { $0.round == window.round + 1 }) {
                add("focus.\(next.round)", L("Weer focussen", comment: "Titel van melding"),
                    PrivacyText.focusRoundBody(round: next.round, task: session.task, showTask: FocusShared.showTaskName),
                    at: next.start)
            }
        }
        add("done", L("Studieblok klaar", comment: "Titel van melding"),
            L("Goed gedaan! Open Outstudy voor je beloning.", comment: "Melding"), at: session.endsAt)
    }

    /// Meldingen van een lopend blok. Alleen die worden geschrapt bij een nieuw of afgerond blok, zodat
    /// andere meldingen (zoals de herinnering voor het einde van de Plus-proef) blijven staan.
    static let sessionNotificationIDs: [String] = ["done"] + (0...20).flatMap { ["break.\($0)", "focus.\($0)"] } // l10n-ok

    static func requestNotificationPermission() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }
    }

    // MARK: Tijdens het blok

    /// Pauzetegoed besteden: de apps zijn een paar minuten vrij. Niet in strikte modus.
    @discardableResult
    func usePause(minutes: Int) -> Bool {
        guard var session = active, !session.strict, profile.pauseBank >= minutes else { return false }
        let now = Date()
        updateProfile { $0.pauseBank -= minutes }
        session.unlockedUntil = now.addingTimeInterval(TimeInterval(minutes * 60))
        session.pauseUsedSeconds += TimeInterval(minutes * 60)
        persist(session)
        Blocker.unblockSession()

        // iOS wil intervallen van minstens 15 minuten. Daarom laten we het interval
        // eerder beginnen, zodat het einde precies op het eind van de pauze valt.
        let cal = Calendar.current
        let parts: Set<Calendar.Component> = [.year, .month, .day, .hour, .minute, .second]
        let end = session.unlockedUntil
        let schedule = DeviceActivitySchedule(
            intervalStart: cal.dateComponents(parts, from: end.addingTimeInterval(-16 * 60)),
            intervalEnd: cal.dateComponents(parts, from: end),
            repeats: false
        )
        let name = ActivityNaming.name(.pause, id: session.id)
        center.stopMonitoring([name])
        do {
            try center.startMonitoring(name, during: schedule)
        } catch {
            lastError = L("De pauze kon niet automatisch eindigen. Open Outstudy om weer te blokkeren.")
        }
        publishWidgets()
        return true
    }

    private func persist(_ session: ActiveSession?) {
        FocusShared.setActiveSession(session)
        active = session
    }

    /// Bijwerken als de app weer open gaat: blok afronden als de tijd om is,
    /// blokkade in de juiste stand zetten en vaste studietijden verwerken.
    func refresh() {
        active = FocusShared.activeSession()
        if let session = active {
            if session.phase().finished {
                finish(completed: true)
            } else {
                Blocker.syncSession(session)
            }
        }
        for run in FocusShared.takePendingRuns() { record(run) }
        rollOverSeason()
        noteAppOpened()
        Task { await reconcileWeeklyReview() }
        publishWidgets()
        objectWillChange.send()
    }

    // MARK: Afronden en belonen

    func finish(completed: Bool) {
        guard let session = active else { return }
        // Is de Schermtijd-toestemming tijdens het blok ingetrokken, dan waren de apps niet
        // (meer) geblokkeerd. Zo'n blok telt niet als afgerond en levert geen beloning op.
        var completed = completed
        let controlled = Self.canBlock
        if completed && !controlled {
            completed = false
            lastError = L("Schermtijd-toestemming is tijdens je blok uitgezet. Dit blok telt daarom niet voor beloningen.")
        }
        let attempts = FocusShared.sessionAttempts
        FocusShared.setActiveSession(nil)
        active = nil
        Blocker.unblockSession()
        stopSessionMonitoring()
        Self.removeSessionNotifications()

        let now = min(Date(), session.endsAt)
        let focused = max(session.plan.focusedSeconds(at: now.timeIntervalSince(session.startedAt)) - session.pauseUsedSeconds, 0)
        // Zonder blokkade waren de minuten niet gecontroleerd: dan tellen ze nergens mee.
        let minutes = controlled ? Int(focused / 60) : 0
        var result = award(
            task: session.task, subject: session.subject, listName: session.listName,
            start: session.startedAt, end: now, planned: session.plan.plannedFocusMinutes,
            focused: minutes, attempts: attempts, strict: session.strict, completed: completed, scheduled: false,
            controlled: controlled
        )
        result.sessionStart = session.startedAt
        lastResult = result
        if completed {
            updateFunnel { $0.blockCompleted(focusedMinutes: minutes) }
        } else {
            updateFunnel { $0.blockEndedEarly() }
        }
        LiveActivityController.endAll(summaryAttempts: attempts)
        publishWidgets()
    }

    /// Een vaste studietijd die buiten de app liep telt als afgerond blok.
    private func record(_ run: ScheduledRun) {
        let minutes = max(Int(run.end.timeIntervalSince(run.start) / 60), 0)
        guard minutes > 0, !sessions.contains(where: { $0.startedAt == run.start }) else { return }
        let result = award(
            task: run.task, subject: "", listName: run.listName, start: run.start, end: run.end,
            planned: minutes, focused: minutes, attempts: run.attempts, strict: false, completed: true, scheduled: true
        )
        if lastResult == nil { lastResult = result }
        // Een vaste studietijd is ook een gestart en afgerond blok. De controle hierboven
        // (`sessions.contains`) zorgt dat een herstart of dubbele melding niet dubbel telt.
        updateFunnel {
            $0.blockStarted(secondsToStart: nil, at: run.start)
            $0.blockCompleted(at: run.end, focusedMinutes: minutes)
        }
    }

    private func award(task: String, subject: String, listName: String, start: Date, end: Date,
                       planned: Int, focused: Int, attempts: Int, strict: Bool, completed: Bool,
                       scheduled: Bool, controlled: Bool = true) -> SessionResult {
        // Alleen gecontroleerde minuten: `finish` en `record` komen hier alleen na een blok met
        // echte Schermtijd-blokkade. Boven 6 uur per dag geen extra XP.
        let creditedToday = XPRules.creditedMinutes(on: start, sessions: sessions)
        let reward = controlled
            ? Rewards.sessionReward(focusedMinutes: focused, completed: completed, creditedToday: creditedToday)
            : .none
        let recordsBefore = records
        let levelBefore = level
        sessions.insert(StudySession(
            startedAt: start, endedAt: end, plannedFocusMinutes: planned, focusedMinutes: focused,
            task: task, subject: subject, listName: listName, strict: strict, attempts: attempts,
            completed: completed, reward: reward, scheduled: scheduled
        ), at: 0)
        sessions.sort { $0.startedAt > $1.startedAt }
        saveSessions()

        // Weekdoel gehaald? Eén kleine bonus per week.
        let week = WeekRhythm.week(containing: start, sessions: sessions, settings: profile.progress)
        let weekKey = ProgressCalendar.weekKey(start)
        let weekBonus = week.goalReached && !profile.weekGoalWeeks.contains(weekKey) ? XPRules.weekGoalBonus : 0
        updateProfile { p in
            p.xp += reward.xp + weekBonus
            p.pauseBank = min(p.pauseBank + reward.freeMinutes, Rewards.maxPauseBank)
            if weekBonus > 0 { p.weekGoalWeeks.insert(weekKey) }
        }
        let newly = unlockAchievements()
        return SessionResult(
            completed: completed, task: task, focusedMinutes: focused, attempts: attempts, reward: reward,
            weekBonusXP: weekBonus, xpCapped: reward.xp < focused,
            suggestBreak: XPRules.suggestsBreak(sessions, now: max(end, Date())),
            week: thisWeek,
            newRecords: records.improved(over: recordsBefore),
            newAchievements: newly, levelBefore: levelBefore, levelAfter: level
        )
    }

    // MARK: Onboarding, herhalen en volgend blok

    func updatePrefs(_ change: (inout StudyPrefs) -> Void) {
        change(&prefs)
        savePrefs()
    }

    func updateFunnel(_ change: (inout FunnelLog) -> Void) {
        // De meting begint bij de eerste wijziging, en bestaande gebruikers (onboarding al af vóór
        // de meting) worden daar altijd als zodanig gemarkeerd, ook als een blok eerder dan
        // `noteAppOpened` wordt afgerond.
        funnel.begin(at: Date(), existingUser: profile.onboardingDone)
        change(&funnel)
        saveFunnel()
    }

    /// Bij elke keer openen: meting beginnen (bestaande gebruikers apart) en de dag als actief tellen.
    func noteAppOpened() {
        updateFunnel {
            $0.begin(at: Date(), existingUser: profile.onboardingDone)
            $0.markActive()
        }
    }

    /// Focusminuten deze week (maandag tot nu), voor het weekdoel.
    var minutesThisWeek: Int {
        var cal = Calendar(identifier: .iso8601)
        cal.timeZone = .current
        guard let start = cal.dateInterval(of: .weekOfYear, for: Date())?.start else { return 0 }
        return sessions.filter { $0.startedAt >= start }.reduce(0) { $0 + $1.focusedMinutes }
    }

    /// De eerste blokkeerlijst, voor de onboarding.
    var firstList: BlockList {
        lists.first ?? BlockList(name: L("Social media", comment: "Naam van de eerste blokkeerlijst"))
    }

    static let nextBlockNotificationID = "plan.next"

    /// Plant het volgende blok: één melding op dat tijdstip, zonder taak erin (vergrendelscherm).
    func planNextBlock(at date: Date) {
        updatePrefs { $0.nextPlanned = date }
        updateFunnel { $0.mark(.nextBlockPlanned) }
        let nc = UNUserNotificationCenter.current()
        nc.removePendingNotificationRequests(withIdentifiers: [Self.nextBlockNotificationID])
        let seconds = date.timeIntervalSinceNow
        guard seconds > 60 else { return }
        let content = UNMutableNotificationContent()
        content.title = L("Tijd voor je studieblok", comment: "Titel van melding: gepland blok")
        content.body = L("Je had dit blok gepland. Open Outstudy en start met één tik.", comment: "Melding: gepland blok")
        content.sound = .default
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: seconds, repeats: false)
        nc.add(UNNotificationRequest(identifier: Self.nextBlockNotificationID, content: content, trigger: trigger))
    }

    // MARK: Wekelijkse herinnering (optioneel)

    /// Zet de wekelijkse herinnering aan of uit. Toestemming voor meldingen wordt pas gevraagd als je
    /// dit aanzet. Geeft terug of de herinnering daarna aan staat: `false` na aanzetten betekent
    /// dat iOS geen meldingen toestaat (dan blijft de instelling uit en leggen we uit hoe het kan).
    @discardableResult
    func setWeeklyReview(_ on: Bool) async -> Bool {
        let nc = UNUserNotificationCenter.current()
        if on {
            // Een fout of weigering telt als "geen toestemming"; de echte stand lezen we hieronder.
            _ = try? await nc.requestAuthorization(options: [.alert, .badge])
            let status = await nc.notificationSettings().authorizationStatus
            guard WeeklyReview.isDeliverable(status) else {
                updatePrefs { $0.weeklyReview = false }
                return false
            }
            updatePrefs { $0.weeklyReview = true }
            await scheduleWeeklyReview()
            return true
        }
        updatePrefs { $0.weeklyReview = false }
        nc.removePendingNotificationRequests(withIdentifiers: [WeeklyReview.notificationID])
        return false
    }

    /// Bij het openen van de app: de herinnering klopt weer met de instelling en met wat iOS toestaat.
    func reconcileWeeklyReview() async {
        let nc = UNUserNotificationCenter.current()
        let status = await nc.notificationSettings().authorizationStatus
        switch WeeklyReview.action(enabled: prefs.weeklyReviewOn, deliverable: WeeklyReview.isDeliverable(status)) {
        case .schedule:
            await scheduleWeeklyReview()
        case .cancel:
            nc.removePendingNotificationRequests(withIdentifiers: [WeeklyReview.notificationID])
        case .disable:
            updatePrefs { $0.weeklyReview = false }
            nc.removePendingNotificationRequests(withIdentifiers: [WeeklyReview.notificationID])
        }
    }

    /// Eén herhalende melding op zondag, zonder taak of cijfers erin. Dezelfde id vervangt de vorige.
    private func scheduleWeeklyReview() async {
        let nc = UNUserNotificationCenter.current()
        nc.removePendingNotificationRequests(withIdentifiers: [WeeklyReview.notificationID])
        let content = UNMutableNotificationContent()
        content.title = L("Je week in Outstudy", comment: "Titel van de optionele wekelijkse melding")
        content.body = L("Bekijk wat je deze week deed en plan een rustig volgend blok.", comment: "Tekst van de optionele wekelijkse melding")
        let trigger = UNCalendarNotificationTrigger(dateMatching: WeeklyReview.trigger(for: prefs.studyMoment), repeats: true)
        do {
            try await nc.add(UNNotificationRequest(identifier: WeeklyReview.notificationID, content: content, trigger: trigger))
        } catch {
            lastError = L("De wekelijkse herinnering kon niet worden ingepland: \(error.localizedDescription)")
        }
    }

    func cancelPlannedBlock() {
        updatePrefs { $0.nextPlanned = nil }
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [Self.nextBlockNotificationID])
    }

    /// Meldingen van een lopend blok (pauzes, rondes, einde). Een gepland volgend blok blijft staan.
    static func removeSessionNotifications() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: sessionNotificationIDs)
    }

    // MARK: Prestaties

    private var achievementStats: AchievementStats {
        let now = Date()
        let weeks = WeekRhythm.pastWeeks(520, sessions: sessions, settings: profile.progress, now: now)
            + [WeekRhythm.week(containing: now, sessions: sessions, settings: profile.progress, now: now)]
        let season = currentSeason
        return AchievementStats(
            completedSessions: completedCount,
            totalMinutes: totalMinutes,
            strictCompleted: sessions.filter { $0.completed && $0.strict }.count,
            cleanSessions: sessions.filter { $0.completed && $0.attempts == 0 }.count,
            parkedNotes: notes.count,
            longestBlock: sessions.filter(\.completed).map(\.focusedMinutes).max() ?? 0,
            weekGoalsReached: max(profile.weekGoalWeeks.count, weeks.filter(\.goalReached).count),
            rhythmWeeks: weeks.filter(\.rhythmReached).count,
            seasonsFinished: profile.pastSeasons.filter { $0.studiedDays > 0 }.count,
            seasonGoalsReached: profile.pastSeasons.filter(\.goalReached).count
                + (season.minutes(sessions) >= season.goalMinutes ? 1 : 0)
        )
    }

    /// Nieuwe prestaties vastleggen, met het seizoen waarin ze behaald zijn. Behaald blijft behaald.
    @discardableResult
    private func unlockAchievements() -> [Achievement] {
        let newly = Achievement.newlyUnlocked(achievementStats, unlocked: profile.achievements)
        guard !newly.isEmpty else { return [] }
        let seasonID = currentSeason.id
        updateProfile { p in
            for a in newly {
                p.achievements.insert(a.rawValue)
                p.achievementSeasons[a.rawValue] = seasonID
            }
        }
        return newly
    }

    // MARK: Progressie en seizoenen

    /// Eenmalige, veilige overstap naar weekritme en seizoenen. XP, level, pauzetegoed, blokken
    /// en behaalde prestaties blijven precies zoals ze waren; er komt alleen iets bij.
    /// Het oude profiel wordt eerst apart bewaard (profile-v1-backup.json).
    private func migrateProgression() {
        guard profile.progressionVersion < 2 else { return }
        let original = folder.appendingPathComponent("profile.json") // l10n-ok
        let backup = folder.appendingPathComponent("profile-v1-backup.json") // l10n-ok
        if let data = try? Data(contentsOf: original), !FileManager.default.fileExists(atPath: backup.path) {
            try? LocalFiles.write(data, to: backup)
        }
        var p = profile
        if p.season == nil { p.season = Seasons.first(now: Date(), settings: p.progress) }
        // Al behaalde prestaties horen bij "vóór de seizoenen".
        for id in p.achievements where p.achievementSeasons[id] == nil {
            p.achievementSeasons[id] = 0
        }
        // Weken waarin het weekdoel al gehaald was, krijgen achteraf geen bonus-XP, maar tellen
        // wel voor de prestatie "Weekdoel gehaald".
        for w in WeekRhythm.pastWeeks(520, sessions: sessions, settings: p.progress, now: Date()) where w.goalReached {
            p.weekGoalWeeks.insert(ProgressCalendar.weekKey(w.start))
        }
        p.progressionVersion = 2
        profile = p
        saveProfile()
        unlockAchievements()
    }

    /// Afgelopen seizoen afsluiten en het volgende beginnen.
    private func rollOverSeason() {
        guard let season = profile.season,
              let roll = Seasons.rollOver(current: season, sessions: sessions, now: Date()) else { return }
        updateProfile { p in
            p.pastSeasons.append(roll.archived)
            p.season = roll.next
        }
        unlockAchievements()
    }

    /// Doelen en seizoen aanpassen. XP, levels, records en prestaties veranderen hier nooit door.
    func updateProgress(settings: ProgressSettings, season: Season) {
        var settings = settings
        settings.weeklyGoalMinutes = min(max(settings.weeklyGoalMinutes, ProgressSettings.weeklyGoalRange.lowerBound),
                                         ProgressSettings.weeklyGoalRange.upperBound)
        settings.rhythmTargetDays = min(max(settings.rhythmTargetDays, ProgressSettings.rhythmRange.lowerBound),
                                        ProgressSettings.rhythmRange.upperBound)
        var season = season
        season.weeks = min(max(season.weeks, Season.weekRange.lowerBound), Season.weekRange.upperBound)
        season.goalMinutes = max(season.goalMinutes, 60)
        season.name = InputLimits.clean(season.name, to: InputLimits.subject)
        season.start = ProgressCalendar.startOfWeek(season.start)
        season.confirmed = true
        updateProfile { p in
            p.progress = settings
            p.season = season
        }
        rollOverSeason()
    }

    // MARK: Gegevens

    struct Export: Encodable {
        var profile: Profile
        var sessions: [StudySession]
        var notes: [ParkedNote]
        var blockLists: [String]
        var studyPrefs: StudyPrefs
        var funnel: FunnelLog
        /// Tentamens en doelen per vak. Altijd in de export, ook zonder Plus.
        var studyPlan: StudyPlanData
        var exportedAt = Date()
    }

    /// Maakt een verse export in de tijdelijke map. Een eerdere export wordt eerst verwijderd.
    func makeExport() throws -> URL {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        let export = Export(profile: profile, sessions: sessions, notes: notes, blockLists: lists.map(\.name),
                            studyPrefs: prefs, funnel: funnel,
                            studyPlan: StudyPlanStore.load(from: folder.appendingPathComponent(StudyPlanStore.fileName)))
        return try LocalFiles.writeExport(try encoder.encode(export))
    }

    /// Ruimt de tijdelijke export op zodra die niet meer nodig is.
    func removeExport() {
        do {
            try LocalFiles.removeExports()
        } catch {
            lastError = L("De tijdelijke export kon niet worden verwijderd: \(error.localizedDescription)")
        }
    }

    struct WipeError: LocalizedError {
        var leftovers: [String]
        var errorDescription: String? {
            L("Niet alles kon worden gewist: \(ListFormatter.localizedString(byJoining: leftovers)). Probeer het opnieuw of verwijder de app.")
        }
    }

    /// Wist alle gegevens: bestanden, gedeelde instellingen, blokkades, meldingen en exports.
    /// Gooit een fout met wat er is blijven staan, zodat de gebruiker dat te zien krijgt.
    func wipeAll() throws {
        center.stopMonitoring()
        Blocker.clearEverything()

        let notifications = UNUserNotificationCenter.current()
        notifications.removeAllPendingNotificationRequests()
        notifications.removeAllDeliveredNotifications()

        var leftovers: [String] = []
        do {
            try LocalFiles.removeExports()
        } catch {
            leftovers.append("export")
        }
        leftovers += LocalFiles.removeAllFiles(in: folder)
        leftovers += FocusShared.wipe()
        WidgetBridge.wipe()
        LiveActivityController.endAll(summaryAttempts: nil)

        profile = Profile()
        sessions = []
        notes = []
        lists = [BlockList(name: L("Social media", comment: "Naam van de eerste blokkeerlijst"))]
        active = nil
        lastResult = nil
        lastError = nil
        prefs = StudyPrefs()
        funnel = FunnelLog()
        // Merkjes in UserDefaults ("deze betaalmuur is al getoond") horen bij de gegevens en gaan mee.
        // De prijsvariant-loting en de taalkeuze blijven: dat zijn geen gegevens over jou.
        PlusStore.clearShownMarkers()

        if !leftovers.isEmpty {
            let error = WipeError(leftovers: leftovers)
            lastError = error.errorDescription
            throw error
        }
    }
}

#if DEBUG
// MARK: - Voorbeeldgegevens voor screenshots (alleen Debug, wordt nooit opgeslagen)

extension AppStore {
    func loadScreenshotDemo(screen: String) {
        let now = Date()
        let cal = Calendar.current
        func session(daysAgo: Int, minutes: Int, task: String, subject: String, completed: Bool = true) -> StudySession {
            let start = cal.date(byAdding: .day, value: -daysAgo, to: now)!.addingTimeInterval(-Double(minutes * 60) - 3600)
            return StudySession(startedAt: start, endedAt: start.addingTimeInterval(Double(minutes * 60)),
                                plannedFocusMinutes: minutes, focusedMinutes: completed ? minutes : minutes / 3,
                                task: task, subject: subject, listName: "Social media", strict: false,
                                attempts: completed ? 0 : 2, completed: completed,
                                reward: SessionReward(xp: completed ? minutes : minutes / 3, freeMinutes: completed && minutes >= 50 ? 10 : 0))
        }
        sessions = [
            session(daysAgo: 0, minutes: 50, task: L("Hoofdstuk 3 samenvatten", comment: "Voorbeeldtekst voor screenshots"), subject: L("Statistiek", comment: "Voorbeeldvak voor screenshots")),
            session(daysAgo: 0, minutes: 25, task: L("Oefentoets maken", comment: "Voorbeeldtekst voor screenshots"), subject: L("Statistiek", comment: "Voorbeeldvak voor screenshots")),
            session(daysAgo: 1, minutes: 45, task: L("Literatuur zoeken", comment: "Voorbeeldtekst voor screenshots"), subject: L("Onderzoek", comment: "Voorbeeldvak voor screenshots")),
            session(daysAgo: 2, minutes: 60, task: L("Verslag schrijven", comment: "Voorbeeldtekst voor screenshots"), subject: L("Design Challenge", comment: "Voorbeeldvak voor screenshots")),
            session(daysAgo: 3, minutes: 30, task: L("Flashcards herhalen", comment: "Voorbeeldtekst voor screenshots"), subject: L("Psychologie", comment: "Voorbeeldvak voor screenshots"), completed: false),
            session(daysAgo: 4, minutes: 90, task: L("Persona uitwerken", comment: "Voorbeeldtekst voor screenshots"), subject: L("Design Challenge", comment: "Voorbeeldvak voor screenshots")),
            session(daysAgo: 6, minutes: 40, task: L("College terugkijken", comment: "Voorbeeldtekst voor screenshots"), subject: L("Onderzoek", comment: "Voorbeeldvak voor screenshots")),
        ]
        var p = Profile()
        p.xp = 620
        p.pauseBank = 15
        p.onboardingDone = !screen.hasPrefix("onboarding")
        p.achievements = ["first", "hours10", "weekGoal"]
        p.achievementSeasons = ["first": 0, "hours10": 0, "weekGoal": 2]
        p.nickname = "Sam"
        p.progressionVersion = 2
        p.progress.restWeekdays = [1] // zondag
        // Seizoen dat drie weken geleden begon, zodat de seizoenskaart al gevuld is.
        p.season = Season(id: 2, start: ProgressCalendar.addDays(-21, to: ProgressCalendar.startOfWeek(now)),
                          weeks: 10, goalMinutes: 6000, confirmed: true)
        p.pastSeasons = [SeasonRecord(id: 1, name: "", start: ProgressCalendar.addDays(-91, to: ProgressCalendar.startOfWeek(now)),
                                      weeks: 10, goalMinutes: 5000, minutes: 5220, studiedDays: 41)]
        profile = p
        notes = [ParkedNote(sessionStart: nil, text: L("Mail docent over deadline", comment: "Voorbeeldtekst voor screenshots")),
                 ParkedNote(sessionStart: nil, text: L("Boodschappen bestellen", comment: "Voorbeeldtekst voor screenshots"), done: true)]

        let list = lists.first ?? BlockList(name: "Social media")
        prefs = StudyPrefs(distraction: .social, studyMoment: .evening, weeklyGoalHours: 5,
                           lastBlock: LastBlock(task: L("Hoofdstuk 3 samenvatten", comment: "Voorbeeldtekst voor screenshots"),
                                                subject: L("Statistiek", comment: "Voorbeeldvak voor screenshots"),
                                                plan: .single(45), listID: list.id, strict: false))
        switch screen {
        case "active":
            active = ActiveSession(startedAt: now.addingTimeInterval(-11 * 60 - 23), plan: SessionPlan(focusMinutes: 25, breakMinutes: 5, rounds: 4),
                                   task: L("Hoofdstuk 3 samenvatten", comment: "Voorbeeldtekst voor screenshots"), subject: L("Statistiek", comment: "Voorbeeldvak voor screenshots"), listName: list.name,
                                   selection: list.selection, strict: false)
            notes.append(ParkedNote(sessionStart: active?.startedAt, text: L("Mail docent over deadline", comment: "Voorbeeldtekst voor screenshots")))
        case "result":
            lastResult = SessionResult(completed: true, task: L("Hoofdstuk 3 samenvatten", comment: "Voorbeeldtekst voor screenshots"), focusedMinutes: 50, attempts: 0,
                                       reward: SessionReward(xp: 50, freeMinutes: 10), weekBonusXP: 50,
                                       week: thisWeek, newRecords: [.bestWeek], newAchievements: [.weekGoal],
                                       levelBefore: 3, levelAfter: 3, sessionStart: now.addingTimeInterval(-50 * 60))
            notes.insert(ParkedNote(sessionStart: now.addingTimeInterval(-50 * 60),
                                    text: L("Mail docent over deadline", comment: "Voorbeeldtekst voor screenshots")), at: 0)
        default:
            break
        }
    }
}
#endif
