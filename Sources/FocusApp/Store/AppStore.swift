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
        migrateThemes()

        do {
            try LocalFiles.prepareFolder(dir)
        } catch {
            lastError = L("De opslagmap kon niet worden beveiligd (\(error.localizedDescription)).")
        }
        // Een export is alleen bedoeld om direct te delen; restanten van een vorige keer gaan weg.
        try? LocalFiles.removeExports()
    }

    // MARK: Opslag

    private static func read<T: Decodable>(_ type: T.Type, _ name: String, in folder: URL) -> T? {
        guard let data = try? Data(contentsOf: folder.appendingPathComponent(name)) else { return nil }
        return try? JSONDecoder().decode(type, from: data)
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

    var theme: AppTheme { AppTheme.with(id: profile.themeID) }
    var level: Int { Rewards.level(forXP: profile.xp) }
    var currentStreak: Int { Streaks.current(profile.streakState, today: Day.number(Date())) }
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
            return
        }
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
        noteAppOpened()
        objectWillChange.send()
    }

    // MARK: Afronden en belonen

    func finish(completed: Bool) {
        guard let session = active else { return }
        // Is de Schermtijd-toestemming tijdens het blok ingetrokken, dan waren de apps niet
        // (meer) geblokkeerd. Zo'n blok telt niet als afgerond en levert geen beloning op.
        var completed = completed
        if completed && !Self.canBlock {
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
        let minutes = Int(focused / 60)
        var result = award(
            task: session.task, subject: session.subject, listName: session.listName,
            start: session.startedAt, end: now, planned: session.plan.plannedFocusMinutes,
            focused: minutes, attempts: attempts, strict: session.strict, completed: completed, scheduled: false
        )
        result.sessionStart = session.startedAt
        lastResult = result
        if completed { updateFunnel { $0.blockCompleted() } }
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
    }

    private func award(task: String, subject: String, listName: String, start: Date, end: Date,
                       planned: Int, focused: Int, attempts: Int, strict: Bool, completed: Bool,
                       scheduled: Bool) -> SessionResult {
        let reward = Rewards.sessionReward(focusedMinutes: focused, blockedAttempts: attempts, completed: completed)
        sessions.insert(StudySession(
            startedAt: start, endedAt: end, plannedFocusMinutes: planned, focusedMinutes: focused,
            task: task, subject: subject, listName: listName, strict: strict, attempts: attempts,
            completed: completed, reward: reward, scheduled: scheduled
        ), at: 0)
        sessions.sort { $0.startedAt > $1.startedAt }
        saveSessions()

        let today = Day.number(Date())
        let levelBefore = level
        let update = Streaks.update(profile.streakState, today: today, minutesToday: minutesToday)
        updateProfile { p in
            p.xp += reward.xp
            p.coins += reward.coins
            p.pauseBank = min(p.pauseBank + reward.freeMinutes, Rewards.maxPauseBank)
            p.streak = update.state.streak
            p.lastStreakDay = update.state.lastDay
            p.freezes = update.state.freezes
        }
        let streakNow = currentStreak
        let stats = AchievementStats(
            completedSessions: completedCount,
            totalMinutes: totalMinutes,
            streak: streakNow,
            strictCompleted: sessions.filter { $0.completed && $0.strict }.count,
            cleanSessions: sessions.filter { $0.completed && $0.attempts == 0 }.count,
            parkedNotes: notes.count,
            level: level
        )
        let newly = Achievement.newlyUnlocked(stats, unlocked: profile.achievements)
        if !newly.isEmpty {
            updateProfile { p in
                p.achievements.formUnion(newly.map(\.rawValue))
                p.coins += newly.count * Rewards.achievementCoins
            }
        }
        return SessionResult(
            completed: completed, task: task, focusedMinutes: focused, attempts: attempts, reward: reward,
            streak: streakNow, usedFreeze: update.usedFreeze, earnedFreeze: update.earnedFreeze,
            newAchievements: newly, levelBefore: levelBefore, levelAfter: level
        )
    }

    // MARK: Onboarding, herhalen en volgend blok

    func updatePrefs(_ change: (inout StudyPrefs) -> Void) {
        change(&prefs)
        savePrefs()
    }

    func updateFunnel(_ change: (inout FunnelLog) -> Void) {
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

    func cancelPlannedBlock() {
        updatePrefs { $0.nextPlanned = nil }
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [Self.nextBlockNotificationID])
    }

    /// Meldingen van een lopend blok (pauzes, rondes, einde). Een gepland volgend blok blijft staan.
    static func removeSessionNotifications() {
        var ids = ["done"]
        for round in 0...12 { ids += ["break.\(round)", "focus.\(round)"] }
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ids)
    }

    // MARK: Winkel

    /// Sinds het monochrome ontwerp bestaan de kleurthema's Groen en Roze niet meer. Wie ze had
    /// gekocht krijgt de munten terug; wie ze gebruikte gaat terug naar Grafiet.
    private func migrateThemes() {
        let retired = profile.ownedThemes.filter { AppTheme.retired[$0] != nil }
        let inUseRetired = AppTheme.all.contains { $0.id == profile.themeID } == false
        guard !retired.isEmpty || inUseRetired else { return }
        var p = profile
        p.coins += retired.reduce(0) { $0 + (AppTheme.retired[$1] ?? 0) }
        p.ownedThemes.subtract(retired)
        if inUseRetired { p.themeID = AppTheme.all[0].id }
        profile = p
        saveProfile()
    }

    func buy(_ theme: AppTheme) {
        guard !profile.ownedThemes.contains(theme.id), profile.coins >= theme.price else { return }
        updateProfile { p in
            p.coins -= theme.price
            p.ownedThemes.insert(theme.id)
            p.themeID = theme.id
        }
    }

    // MARK: Gegevens

    struct Export: Encodable {
        var profile: Profile
        var sessions: [StudySession]
        var notes: [ParkedNote]
        var blockLists: [String]
        var studyPrefs: StudyPrefs
        var funnel: FunnelLog
        var exportedAt = Date()
    }

    /// Maakt een verse export in de tijdelijke map. Een eerdere export wordt eerst verwijderd.
    func makeExport() throws -> URL {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        let export = Export(profile: profile, sessions: sessions, notes: notes, blockLists: lists.map(\.name),
                            studyPrefs: prefs, funnel: funnel)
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

        profile = Profile()
        sessions = []
        notes = []
        lists = [BlockList(name: L("Social media", comment: "Naam van de eerste blokkeerlijst"))]
        active = nil
        lastResult = nil
        lastError = nil
        prefs = StudyPrefs()
        funnel = FunnelLog()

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
                                reward: completed ? SessionReward(xp: minutes, coins: minutes / 10, freeMinutes: minutes >= 50 ? 10 : 0) : .none)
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
        p.coins = 48
        p.pauseBank = 15
        p.streak = 5
        p.lastStreakDay = Day.number(now)
        p.freezes = 1
        p.onboardingDone = !screen.hasPrefix("onboarding")
        p.achievements = ["first", "five", "streak3", "clean", "hours10"]
        p.nickname = "Sam"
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
                                       reward: SessionReward(xp: 60, coins: 5, freeMinutes: 10), streak: 5,
                                       usedFreeze: false, earnedFreeze: false, newAchievements: [.five],
                                       levelBefore: 3, levelAfter: 3, sessionStart: now.addingTimeInterval(-50 * 60))
            notes.insert(ParkedNote(sessionStart: now.addingTimeInterval(-50 * 60),
                                    text: L("Mail docent over deadline", comment: "Voorbeeldtekst voor screenshots")), at: 0)
        default:
            break
        }
    }
}
#endif
