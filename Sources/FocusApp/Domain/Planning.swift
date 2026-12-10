import Foundation

// Plannen en de week: tentamens, vaste studietijden in de week, het volgende blok en het weekdoel.
// Alles hier is pure logica zonder UI, zodat het testbaar is en andere schermen (Vandaag, Plannen,
// later widgets) dezelfde berekening gebruiken.

/// Een tentamen of deadline met een datum. Wordt lokaal bewaard (exams.json in de app-map).
struct Exam: Codable, Equatable, Identifiable {
    var id = UUID()
    var subject: String
    /// Dag (en eventueel tijd) van het tentamen.
    var date: Date

    /// Aantal kalenderdagen tot het tentamen: 0 = vandaag, 1 = morgen, negatief = voorbij.
    func daysUntil(from now: Date = Date(), calendar: Calendar = .current) -> Int {
        let from = calendar.startOfDay(for: now)
        let to = calendar.startOfDay(for: date)
        return calendar.dateComponents([.day], from: from, to: to).day ?? 0
    }

    /// Een tentamen blijft tot en met de dag zelf zichtbaar.
    func isUpcoming(from now: Date = Date()) -> Bool { daysUntil(from: now) >= 0 }

    /// Korte aftelling: "Vandaag", "Morgen", "Over 12 dagen".
    func countdownText(from now: Date = Date()) -> String {
        let days = daysUntil(from: now)
        switch days {
        case ..<0: return L("Geweest", comment: "Tentamen dat al voorbij is")
        case 0: return L("Vandaag")
        case 1: return L("Morgen")
        default: return L("Over \(days) dagen", comment: "Aftelling tot een tentamen")
        }
    }
}

/// Eén geplande studietijd op een bepaalde dag (uit een vaste studietijd).
struct PlannedBlock: Identifiable, Equatable {
    let ruleID: UUID
    let name: String
    let start: Date
    let end: Date
    var id: String { "\(ruleID.uuidString)-\(start.timeIntervalSince1970)" } // l10n-ok
    var minutes: Int { max(Int(end.timeIntervalSince(start) / 60), 0) }

    func isNow(_ now: Date = Date()) -> Bool { start <= now && now < end }
}

/// Weekberekeningen. De week begint op maandag (zoals in Nederland en de rest van Europa),
/// net als `Weekday.ordered`.
enum WeekPlan {
    static var calendar: Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.firstWeekday = 2
        cal.minimumDaysInFirstWeek = 4
        cal.locale = AppLanguage.locale
        cal.timeZone = .current
        return cal
    }

    /// Maandag 00:00 van de week waarin `date` valt.
    static func weekStart(for date: Date = Date()) -> Date {
        let cal = calendar
        let start = cal.dateInterval(of: .weekOfYear, for: date)?.start
        return start ?? cal.startOfDay(for: date)
    }

    /// De zeven dagen (maandag t/m zondag) van de week waarin `date` valt.
    static func days(of date: Date = Date()) -> [Date] {
        let start = weekStart(for: date)
        return (0..<7).compactMap { calendar.date(byAdding: .day, value: $0, to: start) }
    }

    /// Geplande blokken van één dag, uit de vaste studietijden die aan staan, op begintijd.
    static func blocks(on day: Date, rules: [FocusRule]) -> [PlannedBlock] {
        let cal = calendar
        let weekday = cal.component(.weekday, from: day)
        let midnight = cal.startOfDay(for: day)
        return rules
            .filter { $0.kind == .schedule && $0.isEnabled && $0.weekdays.contains(weekday) && $0.scheduleProblem == nil }
            .compactMap { rule -> PlannedBlock? in
                guard let start = cal.date(bySettingHour: rule.startHour, minute: rule.startMinute, second: 0, of: midnight) else { return nil }
                let end = start.addingTimeInterval(Double(rule.scheduleDurationMinutes * 60))
                return PlannedBlock(ruleID: rule.id, name: rule.name, start: start, end: end)
            }
            .sorted { $0.start < $1.start }
    }

    /// Het blok dat nu loopt, of anders het eerstvolgende in de komende 7 dagen.
    static func nextBlock(after now: Date = Date(), rules: [FocusRule]) -> PlannedBlock? {
        let cal = calendar
        let today = cal.startOfDay(for: now)
        // Gisteren meenemen: een blok van 22:00 tot 01:00 kan nu nog lopen.
        for offset in -1...7 {
            guard let day = cal.date(byAdding: .day, value: offset, to: today) else { continue }
            if let block = blocks(on: day, rules: rules).first(where: { $0.end > now }) {
                return block
            }
        }
        return nil
    }

    /// Geplande minuten per week volgens de vaste studietijden die aan staan.
    static func plannedMinutesPerWeek(rules: [FocusRule]) -> Int {
        rules
            .filter { $0.kind == .schedule && $0.isEnabled && $0.scheduleProblem == nil }
            .reduce(0) { $0 + $1.scheduleDurationMinutes * $1.weekdays.count }
    }

    /// Gestudeerde minuten in de week waarin `date` valt.
    static func studiedMinutes(in sessions: [StudySession], weekOf date: Date = Date()) -> Int {
        let start = weekStart(for: date)
        guard let end = calendar.date(byAdding: .day, value: 7, to: start) else { return 0 }
        return sessions
            .filter { $0.startedAt >= start && $0.startedAt < end }
            .reduce(0) { $0 + $1.focusedMinutes }
    }
}

/// Weekdoel in minuten.
///
/// Tijdelijk: een vast doel van 5 uur per week. De thread "weekritme en seizoenen" vervangt dit
/// door een doel dat de student zelf kiest; Vandaag leest alleen `WeekGoal.minutes`.
enum WeekGoal {
    static let defaultMinutes = 300

    static var minutes: Int { defaultMinutes }
}

/// Energie van vandaag, in één woord uit de slaap van afgelopen nacht.
enum EnergyLevel: String, CaseIterable {
    case rested
    case normal
    case shortSleep

    var title: String {
        switch self {
        case .rested: return L("Uitgerust", comment: "Energie van vandaag: goed geslapen")
        case .normal: return L("Normaal", comment: "Energie van vandaag: gewone nacht")
        case .shortSleep: return L("Kort geslapen", comment: "Energie van vandaag: weinig slaap")
        }
    }

    var systemImage: String {
        switch self {
        case .rested: return "battery.100"
        case .normal: return "battery.50"
        case .shortSleep: return "battery.25"
        }
    }
}

/// Bron voor de energiechip op Vandaag.
///
/// Placeholder: zonder Apple Health is er geen energie, en dan toont Vandaag geen chip (we
/// verzinnen niets). De Health-thread zet hier de echte waarde uit de slaapgegevens.
enum EnergySource {
    static var today: EnergyLevel? {
        #if DEBUG
        if ScreenshotMode.isOn { return .rested }
        #endif
        return nil
    }
}
