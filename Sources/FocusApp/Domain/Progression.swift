import Foundation

// Progressie zonder straf (strategie sectie 9): weekdoel en weekritme in plaats van een dagstreak,
// seizoenen per onderwijsperiode, drie attributen en persoonlijke records.
//
// Regels die overal gelden:
// - Alleen gecontroleerde focusminuten (blokken met echte Schermtijd-blokkade) tellen.
// - Niets gaat verloren: levels dalen nooit, een gemiste dag breekt niets, rustdagen tellen mee.
// - Alles hier is pure logica zonder SwiftUI, zodat het te testen is.

// MARK: - Kalender

enum ProgressCalendar {
    /// ISO-weken (maandag eerst), in de tijdzone van de telefoon. Onderwijsperiodes in Europa
    /// beginnen op maandag; zo vallen week, ritme en seizoen altijd gelijk.
    static var calendar: Calendar {
        var cal = Calendar(identifier: .iso8601)
        cal.timeZone = .current
        return cal
    }

    static func startOfWeek(_ date: Date, calendar cal: Calendar = calendar) -> Date {
        let parts = cal.dateComponents([.yearForWeekOfYear, .weekOfYear], from: date)
        return cal.date(from: parts).map { cal.startOfDay(for: $0) } ?? cal.startOfDay(for: date)
    }

    /// Vaste sleutel per week, bijv. "2026-W49". Gebruikt om de weekdoelbonus één keer te geven.
    static func weekKey(_ date: Date, calendar cal: Calendar = calendar) -> String {
        let parts = cal.dateComponents([.yearForWeekOfYear, .weekOfYear], from: date)
        return String(format: "%04d-W%02d", parts.yearForWeekOfYear ?? 0, parts.weekOfYear ?? 0) // l10n-ok
    }

    static func addDays(_ days: Int, to date: Date, calendar cal: Calendar = calendar) -> Date {
        cal.date(byAdding: .day, value: days, to: date) ?? date.addingTimeInterval(Double(days) * 86_400)
    }
}

// MARK: - Instellingen

/// Doelen die de student zelf kiest. Alles heeft een veilige standaard, zodat de app zonder
/// instellen werkt.
struct ProgressSettings: Codable, Equatable {
    /// Weekdoel in minuten (standaard 10 uur).
    var weeklyGoalMinutes = 600
    /// Weekritme: zoveel dagen per week studeren (of rusten op een geplande rustdag).
    var rhythmTargetDays = 5
    /// Vaste rustdagen, als `Calendar` weekdag (1 = zondag ... 7 = zaterdag). Tellen mee voor het ritme.
    var restWeekdays: Set<Int> = []
    /// Stijl van de seizoenskaart (`SeasonMapStyle.rawValue`).
    var seasonMapStyle = SeasonMapStyle.mosaic.rawValue
    /// Energie tonen (alleen zinvol met Apple Health). Kan altijd uit.
    var showEnergy = true

    static let weeklyGoalRange = 60...(40 * 60)
    static let rhythmRange = 1...7

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = ProgressSettings()
        weeklyGoalMinutes = try c.decodeIfPresent(Int.self, forKey: .weeklyGoalMinutes) ?? d.weeklyGoalMinutes
        rhythmTargetDays = try c.decodeIfPresent(Int.self, forKey: .rhythmTargetDays) ?? d.rhythmTargetDays
        restWeekdays = try c.decodeIfPresent(Set<Int>.self, forKey: .restWeekdays) ?? d.restWeekdays
        seasonMapStyle = try c.decodeIfPresent(String.self, forKey: .seasonMapStyle) ?? d.seasonMapStyle
        showEnergy = try c.decodeIfPresent(Bool.self, forKey: .showEnergy) ?? d.showEnergy
    }

    /// Per studiedag ongeveer zoveel minuten, om de seizoenskaart in te kleuren.
    var dailyTargetMinutes: Int { max(weeklyGoalMinutes / max(rhythmTargetDays, 1), 15) }
}

// MARK: - Dagen en weken

/// Eén dag op de weekbalk of de seizoenskaart.
struct ProgressDay: Equatable, Identifiable {
    var date: Date
    var minutes: Int
    var isRestDay: Bool
    var isToday: Bool
    var isFuture: Bool
    /// 0 = niet gestudeerd, 1 tot 4 = steeds meer van je dagdoel.
    var intensity: Int

    var id: Date { date }
    var studied: Bool { minutes >= WeekRhythm.studyDayMinutes }
}

/// Een week met weekdoel en weekritme.
struct WeekSummary: Equatable {
    var start: Date
    var days: [ProgressDay]
    var minutes: Int
    var goalMinutes: Int
    var rhythmTarget: Int

    var studiedDays: Int { days.filter(\.studied).count }
    /// Dagen die meetellen voor het ritme: gestudeerd, of een rustdag tot en met vandaag.
    var rhythmDays: Int { days.filter { $0.studied || ($0.isRestDay && !$0.isFuture) }.count }
    var goalReached: Bool { minutes >= goalMinutes }
    var rhythmReached: Bool { rhythmDays >= rhythmTarget }
    var goalProgress: Double { goalMinutes > 0 ? min(Double(minutes) / Double(goalMinutes), 1) : 0 }
}

enum WeekRhythm {
    /// Vanaf zoveel gefocuste minuten telt een dag als studiedag.
    static let studyDayMinutes = 10

    /// Gefocuste minuten per dag (begin van de dag → minuten). Ook vroeg gestopte blokken
    /// tellen: die minuten waren echt geblokkeerd.
    static func minutesPerDay(_ sessions: [StudySession], calendar cal: Calendar = ProgressCalendar.calendar) -> [Date: Int] {
        var result: [Date: Int] = [:]
        for s in sessions where s.focusedMinutes > 0 {
            result[cal.startOfDay(for: s.startedAt), default: 0] += s.focusedMinutes
        }
        return result
    }

    static func intensity(minutes: Int, dailyTarget: Int) -> Int {
        guard minutes >= studyDayMinutes else { return 0 }
        let ratio = Double(minutes) / Double(max(dailyTarget, 1))
        return min(max(Int((ratio * 4).rounded(.up)), 1), 4)
    }

    static func day(_ date: Date, perDay: [Date: Int], settings: ProgressSettings, now: Date,
                    calendar cal: Calendar = ProgressCalendar.calendar) -> ProgressDay {
        let start = cal.startOfDay(for: date)
        let minutes = perDay[start] ?? 0
        let today = cal.startOfDay(for: now)
        return ProgressDay(
            date: start, minutes: minutes,
            isRestDay: settings.restWeekdays.contains(cal.component(.weekday, from: start)),
            isToday: start == today, isFuture: start > today,
            intensity: intensity(minutes: minutes, dailyTarget: settings.dailyTargetMinutes)
        )
    }

    static func week(containing date: Date, sessions: [StudySession], settings: ProgressSettings, now: Date = Date(),
                     calendar cal: Calendar = ProgressCalendar.calendar) -> WeekSummary {
        let perDay = minutesPerDay(sessions, calendar: cal)
        return week(containing: date, perDay: perDay, settings: settings, now: now, calendar: cal)
    }

    static func week(containing date: Date, perDay: [Date: Int], settings: ProgressSettings, now: Date,
                     calendar cal: Calendar = ProgressCalendar.calendar) -> WeekSummary {
        let start = ProgressCalendar.startOfWeek(date, calendar: cal)
        let days = (0..<7).map { day(ProgressCalendar.addDays($0, to: start, calendar: cal), perDay: perDay, settings: settings, now: now, calendar: cal) }
        return WeekSummary(start: start, days: days, minutes: days.reduce(0) { $0 + $1.minutes },
                           goalMinutes: settings.weeklyGoalMinutes, rhythmTarget: settings.rhythmTargetDays)
    }

    /// Afgeronde weken vóór deze week, nieuwste eerst, vanaf de week van het eerste blok.
    static func pastWeeks(_ count: Int, sessions: [StudySession], settings: ProgressSettings, now: Date,
                          calendar cal: Calendar = ProgressCalendar.calendar) -> [WeekSummary] {
        guard let first = sessions.map(\.startedAt).min() else { return [] }
        let firstWeek = ProgressCalendar.startOfWeek(first, calendar: cal)
        let perDay = minutesPerDay(sessions, calendar: cal)
        var result: [WeekSummary] = []
        var cursor = ProgressCalendar.addDays(-7, to: ProgressCalendar.startOfWeek(now, calendar: cal), calendar: cal)
        while result.count < count && cursor >= firstWeek {
            result.append(week(containing: cursor, perDay: perDay, settings: settings, now: now, calendar: cal))
            cursor = ProgressCalendar.addDays(-7, to: cursor, calendar: cal)
        }
        return result
    }
}

// MARK: - XP

enum XPRules {
    /// Boven 6 uur gefocuste studie op één dag geen extra XP (gezonde grens, strategie sectie 9).
    static let dailyXPMinutes = 6 * 60
    /// Kleine bonus, één keer per week, als je je weekdoel haalt.
    static let weekGoalBonus = 50
    /// Na zoveel minuten (bijna) aaneengesloten studie stelt de app een echte pauze voor.
    static let breakSuggestionMinutes = 3 * 60
    /// Blokken met minder dan zoveel minuten ertussen tellen als aaneengesloten.
    static let continuousGapMinutes = 15

    /// Minuten die op deze dag al XP opleverden (zonder weekbonus).
    static func creditedMinutes(on date: Date, sessions: [StudySession], calendar cal: Calendar = ProgressCalendar.calendar) -> Int {
        sessions.filter { cal.isDate($0.startedAt, inSameDayAs: date) }
            .reduce(0) { $0 + min($1.reward.xp, $1.focusedMinutes) }
    }

    /// Hoeveel minuten iemand nu aaneengesloten studeert: blokken met hooguit een kwartier ertussen.
    static func continuousMinutes(_ sessions: [StudySession], now: Date) -> Int {
        let sorted = sessions.filter { $0.focusedMinutes > 0 }.sorted { $0.endedAt > $1.endedAt }
        var edge = now
        var total = 0
        for s in sorted {
            if edge.timeIntervalSince(s.endedAt) > Double(continuousGapMinutes * 60) { break }
            total += s.focusedMinutes
            edge = s.startedAt
        }
        return total
    }

    static func suggestsBreak(_ sessions: [StudySession], now: Date) -> Bool {
        continuousMinutes(sessions, now: now) >= breakSuggestionMinutes
    }
}

// MARK: - Seizoenen

/// Eén seizoen = één onderwijsperiode (8 tot 10 weken). De laatste week is de toetsweek.
struct Season: Codable, Equatable, Identifiable {
    var id: Int
    var name: String
    var start: Date
    var weeks: Int
    var goalMinutes: Int
    /// Heeft de student het seizoen zelf ingesteld (anders tonen we een uitnodiging).
    var confirmed: Bool

    static let weekRange = 8...10

    init(id: Int, name: String = "", start: Date, weeks: Int, goalMinutes: Int, confirmed: Bool = false) {
        self.id = id
        self.name = name
        self.start = start
        self.weeks = weeks
        self.goalMinutes = goalMinutes
        self.confirmed = confirmed
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(Int.self, forKey: .id) ?? 1
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? ""
        start = try c.decode(Date.self, forKey: .start)
        weeks = try c.decodeIfPresent(Int.self, forKey: .weeks) ?? 10
        goalMinutes = try c.decodeIfPresent(Int.self, forKey: .goalMinutes) ?? 6000
        confirmed = try c.decodeIfPresent(Bool.self, forKey: .confirmed) ?? false
    }

    func end(calendar cal: Calendar = ProgressCalendar.calendar) -> Date {
        ProgressCalendar.addDays(weeks * 7, to: start, calendar: cal)
    }

    func examWeekStart(calendar cal: Calendar = ProgressCalendar.calendar) -> Date {
        ProgressCalendar.addDays((weeks - 1) * 7, to: start, calendar: cal)
    }

    func contains(_ date: Date, calendar cal: Calendar = ProgressCalendar.calendar) -> Bool {
        date >= start && date < end(calendar: cal)
    }

    func isExamWeek(_ date: Date, calendar cal: Calendar = ProgressCalendar.calendar) -> Bool {
        date >= examWeekStart(calendar: cal) && date < end(calendar: cal)
    }

    /// Week 1 tot en met `weeks`.
    func weekNumber(_ date: Date, calendar cal: Calendar = ProgressCalendar.calendar) -> Int {
        let days = cal.dateComponents([.day], from: start, to: cal.startOfDay(for: date)).day ?? 0
        return min(max(days / 7 + 1, 1), weeks)
    }

    func daysLeft(_ date: Date, calendar cal: Calendar = ProgressCalendar.calendar) -> Int {
        max(cal.dateComponents([.day], from: cal.startOfDay(for: date), to: end(calendar: cal)).day ?? 0, 0)
    }

    func minutes(_ sessions: [StudySession], calendar cal: Calendar = ProgressCalendar.calendar) -> Int {
        let end = end(calendar: cal)
        return sessions.filter { $0.startedAt >= start && $0.startedAt < end }.reduce(0) { $0 + $1.focusedMinutes }
    }
}

/// Een afgelopen seizoen, bewaard voor records, prestaties en het overzicht.
struct SeasonRecord: Codable, Equatable, Identifiable {
    var id: Int
    var name: String
    var start: Date
    var weeks: Int
    var goalMinutes: Int
    var minutes: Int
    var studiedDays: Int

    var goalReached: Bool { minutes >= goalMinutes }
}

enum Seasons {
    static let defaultWeeks = 10

    static func defaultGoal(settings: ProgressSettings, weeks: Int) -> Int {
        // De toetsweek telt mee: dan studeer je meestal juist meer.
        settings.weeklyGoalMinutes * weeks
    }

    /// Eerste seizoen: begint op de maandag van deze week, zodat er meteen iets te zien is.
    static func first(now: Date, settings: ProgressSettings, calendar cal: Calendar = ProgressCalendar.calendar) -> Season {
        Season(id: 1, start: ProgressCalendar.startOfWeek(now, calendar: cal), weeks: defaultWeeks,
               goalMinutes: defaultGoal(settings: settings, weeks: defaultWeeks))
    }

    static func record(_ season: Season, sessions: [StudySession], calendar cal: Calendar = ProgressCalendar.calendar) -> SeasonRecord {
        let end = season.end(calendar: cal)
        let inSeason = sessions.filter { $0.startedAt >= season.start && $0.startedAt < end }
        let studied = WeekRhythm.minutesPerDay(inSeason, calendar: cal).values.filter { $0 >= WeekRhythm.studyDayMinutes }.count
        return SeasonRecord(id: season.id, name: season.name, start: season.start, weeks: season.weeks,
                            goalMinutes: season.goalMinutes, minutes: inSeason.reduce(0) { $0 + $1.focusedMinutes },
                            studiedDays: studied)
    }

    /// Sluit een afgelopen seizoen af en begint het volgende met dezelfde lengte en hetzelfde doel.
    /// Was de app lang niet open, dan begint het nieuwe seizoen op de maandag van deze week
    /// (geen rij lege seizoenen).
    static func rollOver(current: Season, sessions: [StudySession], now: Date,
                         calendar cal: Calendar = ProgressCalendar.calendar) -> (archived: SeasonRecord, next: Season)? {
        let end = current.end(calendar: cal)
        guard now >= end else { return nil }
        let thisWeek = ProgressCalendar.startOfWeek(now, calendar: cal)
        let nextStart = ProgressCalendar.addDays(current.weeks * 7, to: end, calendar: cal) > now ? end : thisWeek
        let next = Season(id: current.id + 1, start: nextStart, weeks: current.weeks, goalMinutes: current.goalMinutes)
        return (record(current, sessions: sessions, calendar: cal), next)
    }
}

// MARK: - Seizoenskaart

/// Hoe de dagen op de seizoenskaart getekend worden. Nieuwe varianten (bijv. uit de mockups)
/// voeg je hier toe en teken je in `SeasonMapView.cell(_:)`; het datamodel blijft gelijk.
enum SeasonMapStyle: String, CaseIterable, Identifiable, Codable {
    /// Mozaïek: één afgerond vakje per dag, inkt naar intensiteit.
    case mosaic
    /// Stippen: één stip per dag, groter naarmate je meer studeerde.
    case dots

    var id: String { rawValue }
}

/// Alles wat een seizoenskaart nodig heeft, los van hoe hij eruitziet.
struct SeasonMapData: Equatable {
    /// Per week 7 dagen, maandag eerst.
    var weeks: [[ProgressDay]]
    /// Index van de toetsweek (de laatste week).
    var examWeekIndex: Int
    var minutes: Int
    var goalMinutes: Int

    var studiedDays: Int { weeks.joined().filter(\.studied).count }
    var progress: Double { goalMinutes > 0 ? min(Double(minutes) / Double(goalMinutes), 1) : 0 }

    static func make(season: Season, sessions: [StudySession], settings: ProgressSettings, now: Date,
                     calendar cal: Calendar = ProgressCalendar.calendar) -> SeasonMapData {
        let perDay = WeekRhythm.minutesPerDay(sessions, calendar: cal)
        let weeks = (0..<season.weeks).map { w in
            (0..<7).map { d in
                WeekRhythm.day(ProgressCalendar.addDays(w * 7 + d, to: season.start, calendar: cal),
                               perDay: perDay, settings: settings, now: now, calendar: cal)
            }
        }
        return SeasonMapData(weeks: weeks, examWeekIndex: season.weeks - 1,
                             minutes: season.minutes(sessions, calendar: cal), goalMinutes: season.goalMinutes)
    }
}

// MARK: - Attributen

enum AttributeKind: String, CaseIterable, Identifiable {
    case focus, energy, rhythm
    var id: String { rawValue }
}

/// Bron voor het attribuut Energie (Apple Health, alleen lezen). Zonder bron blijft Energie leeg
/// en werkt de rest van de app gewoon. Geeft 0...100 of nil als er (nog) geen gegevens zijn.
protocol EnergySource {
    func energyScore(now: Date) -> Int?
}

/// Je "vorm" over de laatste 4 weken. Kan stijgen en dalen, maar wordt altijd neutraal getoond.
enum Attributes {
    static let windowDays = 28

    /// Focus: gefocuste minuten tegenover je weekdoel (60%), gemiddelde bloklengte tegenover
    /// 50 minuten (20%) en hoe vaak je een blok afmaakt (20%). Nil zonder blokken.
    static func focus(_ sessions: [StudySession], settings: ProgressSettings, now: Date,
                      calendar cal: Calendar = ProgressCalendar.calendar) -> Int? {
        let from = ProgressCalendar.addDays(-windowDays, to: cal.startOfDay(for: now), calendar: cal)
        let recent = sessions.filter { $0.startedAt >= from && $0.startedAt <= now && $0.focusedMinutes > 0 }
        guard !recent.isEmpty else { return nil }
        let minutes = recent.reduce(0) { $0 + $1.focusedMinutes }
        let volume = min(Double(minutes) / Double(max(settings.weeklyGoalMinutes * 4, 1)), 1)
        let length = min(Double(minutes) / Double(recent.count) / 50, 1)
        let finished = Double(recent.filter(\.completed).count) / Double(recent.count)
        return Int((100 * (0.6 * volume + 0.2 * length + 0.2 * finished)).rounded())
    }

    /// Ritme: hoe vaak je in de laatste 4 afgeronde weken je weekritme en weekdoel haalde.
    /// In je eerste week telt de lopende week.
    static func rhythm(_ sessions: [StudySession], settings: ProgressSettings, now: Date,
                       calendar cal: Calendar = ProgressCalendar.calendar) -> Int? {
        guard !sessions.isEmpty else { return nil }
        var weeks = WeekRhythm.pastWeeks(4, sessions: sessions, settings: settings, now: now, calendar: cal)
        if weeks.isEmpty { weeks = [WeekRhythm.week(containing: now, sessions: sessions, settings: settings, now: now, calendar: cal)] }
        let scores = weeks.map { w -> Double in
            0.5 * min(Double(w.rhythmDays) / Double(max(w.rhythmTarget, 1)), 1) + 0.5 * w.goalProgress
        }
        return Int((100 * scores.reduce(0, +) / Double(scores.count)).rounded())
    }

    /// Neutrale omschrijving van een score.
    static func band(_ value: Int) -> Int { min(max(value / 25, 0), 3) }
}

// MARK: - Persoonlijke records

enum RecordKind: String, CaseIterable, Identifiable, Codable {
    case longestBlock, bestWeek, bestSeason, longestCleanBlock
    var id: String { rawValue }
}

/// Mijlpalen zonder vergelijking met anderen.
struct PersonalRecords: Equatable {
    /// Langste blok in minuten.
    var longestBlock = 0
    /// Meeste minuten in één week, en de maandag van die week.
    var bestWeekMinutes = 0
    var bestWeekStart: Date?
    /// Meeste minuten in één seizoen (afgelopen of lopend).
    var bestSeasonMinutes = 0
    var bestSeasonID: Int?
    /// Langste afgeronde blok zonder één poging om een geblokkeerde app te openen.
    var longestCleanBlock = 0

    func value(_ kind: RecordKind) -> Int {
        switch kind {
        case .longestBlock: return longestBlock
        case .bestWeek: return bestWeekMinutes
        case .bestSeason: return bestSeasonMinutes
        case .longestCleanBlock: return longestCleanBlock
        }
    }

    static func make(sessions: [StudySession], pastSeasons: [SeasonRecord], current: Season?,
                     calendar cal: Calendar = ProgressCalendar.calendar) -> PersonalRecords {
        var r = PersonalRecords()
        r.longestBlock = sessions.map(\.focusedMinutes).max() ?? 0
        r.longestCleanBlock = sessions.filter { $0.completed && $0.attempts == 0 }.map(\.focusedMinutes).max() ?? 0
        var perWeek: [Date: Int] = [:]
        for s in sessions where s.focusedMinutes > 0 {
            perWeek[ProgressCalendar.startOfWeek(s.startedAt, calendar: cal), default: 0] += s.focusedMinutes
        }
        if let best = perWeek.max(by: { $0.value < $1.value || ($0.value == $1.value && $0.key > $1.key) }) {
            r.bestWeekMinutes = best.value
            r.bestWeekStart = best.key
        }
        var seasons = pastSeasons.map { ($0.id, $0.minutes) }
        if let current { seasons.append((current.id, current.minutes(sessions, calendar: cal))) }
        if let best = seasons.max(by: { $0.1 < $1.1 }), best.1 > 0 {
            r.bestSeasonMinutes = best.1
            r.bestSeasonID = best.0
        }
        return r
    }

    /// Records die met dit blok verbeterd zijn. Een eerste waarde telt niet als "nieuw record".
    func improved(over before: PersonalRecords) -> [RecordKind] {
        RecordKind.allCases.filter { before.value($0) > 0 && value($0) > before.value($0) }
    }
}
