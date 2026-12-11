import Foundation

/// Persoonlijke inzichten uit je eigen blokken (Outstudy Plus). Alles wordt op de iPhone berekend;
/// er gaat niets naar een server.
///
/// Slaap × focus volgt zodra Apple Health is gekoppeld (fase 4 van de roadmap). Tot die tijd
/// toont de app alleen inzichten die uit de eigen blokken komen; zie `PersonalInsights.sleepAvailable`.
enum PersonalInsights {

    /// Er is nog geen Apple Health-koppeling, dus geen inzicht over slaap. Zet dit pas op `true` als
    /// HealthKit (alleen lezen: slaap) en de privacyteksten klaar zijn.
    static let sleepAvailable = false

    // MARK: Genoeg gegevens?

    struct Readiness: Equatable {
        let completed: Int
        let days: Int
        let neededCompleted: Int
        let neededDays: Int
        var isReady: Bool { completed >= neededCompleted && days >= neededDays }
        /// Hoeveel afgeronde blokken nog ontbreken (minstens 1 als er nog dagen ontbreken).
        var blocksToGo: Int { isReady ? 0 : max(neededCompleted - completed, neededDays - days, 1) }
    }

    static func readiness(_ sessions: [StudySession], calendar: Calendar = .current) -> Readiness {
        let done = sessions.filter(\.completed)
        let days = Set(done.map { calendar.startOfDay(for: $0.startedAt) }).count
        return Readiness(completed: done.count, days: days,
                         neededCompleted: PlusConfig.insightMinCompleted, neededDays: PlusConfig.insightMinDays)
    }

    // MARK: Beste dagdeel

    enum DayPart: Int, CaseIterable, Identifiable {
        case morning, afternoon, evening, night
        var id: Int { rawValue }

        init(hour: Int) {
            switch hour {
            case 6..<12: self = .morning
            case 12..<17: self = .afternoon
            case 17..<22: self = .evening
            default: self = .night
            }
        }

        var name: String {
            switch self {
            case .morning: return L("Ochtend", comment: "Dagdeel, 6 tot 12 uur")
            case .afternoon: return L("Middag", comment: "Dagdeel, 12 tot 17 uur")
            case .evening: return L("Avond", comment: "Dagdeel, 17 tot 22 uur")
            case .night: return L("Nacht", comment: "Dagdeel, 22 tot 6 uur")
            }
        }

        var hours: String {
            switch self {
            case .morning: return "6–12" // l10n-ok
            case .afternoon: return "12–17" // l10n-ok
            case .evening: return "17–22" // l10n-ok
            case .night: return "22–6" // l10n-ok
            }
        }
    }

    struct Slot: Equatable, Identifiable {
        let part: DayPart
        let blocks: Int
        /// Gemiddeld gefocuste minuten per blok.
        let averageMinutes: Int
        /// Deel van de blokken dat je afrondde (0...1).
        let completionRate: Double
        var id: Int { part.rawValue }
        /// Score: gemiddelde focus, gewogen met hoe vaak je het blok afmaakt.
        var score: Double { Double(averageMinutes) * (0.5 + completionRate / 2) }
    }

    /// Per dagdeel: hoe lang en hoe vaak tot het eind je focust. Dagdelen zonder blokken ontbreken.
    static func slots(_ sessions: [StudySession], calendar: Calendar = .current) -> [Slot] {
        var groups: [DayPart: [StudySession]] = [:]
        for s in sessions { groups[DayPart(hour: calendar.component(.hour, from: s.startedAt)), default: []].append(s) }
        return DayPart.allCases.compactMap { part in
            guard let list = groups[part], !list.isEmpty else { return nil }
            let total = list.reduce(0) { $0 + $1.focusedMinutes }
            let done = list.filter(\.completed).count
            return Slot(part: part, blocks: list.count, averageMinutes: total / list.count,
                        completionRate: Double(done) / Double(list.count))
        }
    }

    struct BestTime: Equatable {
        let best: Slot
        /// Hoeveel procent langer je focust dan je gemiddelde over alle blokken.
        let percentAboveAverage: Int
    }

    /// Je beste dagdeel. Telt alleen dagdelen met minstens 3 blokken mee, en alleen als er een
    /// tweede dagdeel is om mee te vergelijken.
    static func bestTime(_ sessions: [StudySession], calendar: Calendar = .current) -> BestTime? {
        let candidates = slots(sessions, calendar: calendar).filter { $0.blocks >= 3 }
        guard candidates.count >= 2, let best = candidates.max(by: { $0.score < $1.score }) else { return nil }
        let overall = sessions.isEmpty ? 0 : sessions.reduce(0) { $0 + $1.focusedMinutes } / sessions.count
        let percent = overall > 0 ? Int((Double(best.averageMinutes - overall) / Double(overall) * 100).rounded()) : 0
        return BestTime(best: best, percentAboveAverage: max(percent, 0))
    }

    // MARK: Sterkste dag

    struct WeekdayStat: Equatable, Identifiable {
        /// 1 = zondag ... 7 = zaterdag (zoals `Calendar`).
        let weekday: Int
        let blocks: Int
        let averageMinutes: Int
        var id: Int { weekday }
    }

    static func weekdays(_ sessions: [StudySession], calendar: Calendar = .current) -> [WeekdayStat] {
        var groups: [Int: [StudySession]] = [:]
        for s in sessions { groups[calendar.component(.weekday, from: s.startedAt), default: []].append(s) }
        return groups.map { day, list in
            WeekdayStat(weekday: day, blocks: list.count, averageMinutes: list.reduce(0) { $0 + $1.focusedMinutes } / list.count)
        }
        .sorted { $0.weekday < $1.weekday }
    }

    /// Dag waarop je het langst per blok focust (minstens 2 blokken op die dag).
    static func bestWeekday(_ sessions: [StudySession], calendar: Calendar = .current) -> WeekdayStat? {
        let candidates = weekdays(sessions, calendar: calendar).filter { $0.blocks >= 2 }
        guard candidates.count >= 2 else { return nil }
        return candidates.max { $0.averageMinutes < $1.averageMinutes }
    }

    static func weekdayName(_ weekday: Int) -> String {
        var cal = Calendar(identifier: .gregorian)
        cal.locale = AppLanguage.locale
        let names = cal.standaloneWeekdaySymbols
        return names.indices.contains(weekday - 1) ? names[weekday - 1] : ""
    }

    // MARK: Trends

    struct WeekTotal: Equatable, Identifiable {
        let weekStart: Date
        let minutes: Int
        var id: Date { weekStart }
    }

    /// Totaal per week voor de laatste `weeks` weken, de oudste eerst. Weken zonder blokken tellen als 0.
    static func weeklyTotals(_ sessions: [StudySession], weeks: Int = 12, now: Date = Date(), calendar: Calendar = .current) -> [WeekTotal] {
        guard let thisWeek = calendar.dateInterval(of: .weekOfYear, for: now)?.start else { return [] }
        return (0..<weeks).reversed().compactMap { offset in
            guard let start = calendar.date(byAdding: .weekOfYear, value: -offset, to: thisWeek),
                  let end = calendar.date(byAdding: .weekOfYear, value: 1, to: start) else { return nil }
            let minutes = sessions.filter { $0.startedAt >= start && $0.startedAt < end }.reduce(0) { $0 + $1.focusedMinutes }
            return WeekTotal(weekStart: start, minutes: minutes)
        }
    }

    /// Verschil tussen de laatste 4 weken en de 4 weken daarvoor, in procent. nil zonder vergelijking.
    static func monthTrend(_ totals: [WeekTotal]) -> Int? {
        guard totals.count >= 8 else { return nil }
        let recent = totals.suffix(4).reduce(0) { $0 + $1.minutes }
        let before = totals.dropLast(4).suffix(4).reduce(0) { $0 + $1.minutes }
        guard before > 0 else { return nil }
        return Int((Double(recent - before) / Double(before) * 100).rounded())
    }

    // MARK: Eerste weekoverzicht (moment voor de betaalmuur)

    /// Klaar voor het eerste weekoverzicht: genoeg dagen sinds het eerste blok en genoeg afgeronde blokken.
    static func firstWeekReached(_ sessions: [StudySession], now: Date = Date(), calendar: Calendar = .current) -> Bool {
        guard let first = sessions.map(\.startedAt).min() else { return false }
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: first), to: calendar.startOfDay(for: now)).day ?? 0
        return days >= PlusConfig.weeklyOverviewMinDays
            && sessions.filter(\.completed).count >= PlusConfig.weeklyOverviewMinCompleted
    }
}
