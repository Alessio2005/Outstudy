import Foundation
import FamilyControls

/// Soort regel: een dagelijkse limiet of een vaste studietijd.
enum RuleKind: String, Codable, CaseIterable {
    case dailyLimit
    case schedule
}

/// Eén blokkeerregel. Wordt gedeeld tussen de app en de ActivityMonitor-extensie.
struct FocusRule: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    var name: String
    var kind: RuleKind
    var selection: FamilyActivitySelection = FamilyActivitySelection()
    var isEnabled: Bool = true
    /// Taak voor een vaste studietijd (bijv. "Hoofdstuk 3 samenvatten").
    var task: String = ""

    // Dagelijkse limiet
    var dailyLimitMinutes: Int = 30

    // Tijdschema
    var startHour: Int = 9
    var startMinute: Int = 0
    var endHour: Int = 17
    var endMinute: Int = 0
    /// Calendar-weekdagen: 1 = zondag, 2 = maandag ... 7 = zaterdag.
    var weekdays: Set<Int> = [2, 3, 4, 5, 6]

    var hasSelection: Bool {
        !selection.applicationTokens.isEmpty
            || !selection.categoryTokens.isEmpty
            || !selection.webDomainTokens.isEmpty
    }

    var selectionSummary: String {
        let apps = selection.applicationTokens.count
        let cats = selection.categoryTokens.count
        let webs = selection.webDomainTokens.count
        var parts: [String] = []
        if apps > 0 { parts.append(L("\(apps) apps", comment: "Aantal gekozen apps (meervoud)")) }
        if cats > 0 { parts.append(L("\(cats) categorieën", comment: "Aantal gekozen categorieën (meervoud)")) }
        if webs > 0 { parts.append(L("\(webs) websites", comment: "Aantal gekozen websites (meervoud)")) }
        return parts.isEmpty ? L("Nog niets gekozen") : ListFormatter.localizedString(byJoining: parts)
    }

    var timeRangeText: String {
        String(format: "%02d:%02d – %02d:%02d", startHour, startMinute, endHour, endMinute)
    }

    var weekdaysText: String {
        if weekdays.count == 7 { return L("Iedere dag") }
        if weekdays == [2, 3, 4, 5, 6] { return L("Ma t/m vr", comment: "Maandag tot en met vrijdag, kort") }
        if weekdays == [1, 7] { return L("Weekend") }
        return Weekday.ordered
            .filter { weekdays.contains($0.rawValue) }
            .map(\.shortName)
            .joined(separator: ", ")
    }

    /// True als het schema over middernacht loopt, bijvoorbeeld 22:00 – 08:00.
    var crossesMidnight: Bool {
        (endHour * 60 + endMinute) <= (startHour * 60 + startMinute)
    }

    /// iOS (DeviceActivity) accepteert alleen tijdvakken van minstens 15 minuten.
    static let minimumScheduleMinutes = 15

    /// Lengte van het tijdvak in minuten. Over middernacht telt door tot de volgende dag.
    /// Gelijke begin- en eindtijd geeft 0: dat is geen geldig tijdvak.
    var scheduleDurationMinutes: Int {
        let start = startHour * 60 + startMinute
        let end = endHour * 60 + endMinute
        if end == start { return 0 }
        return end > start ? end - start : end + 24 * 60 - start
    }

    /// Foutmelding voor het tijdvak, of nil als het tijdvak geldig is.
    var scheduleProblem: String? {
        guard kind == .schedule else { return nil }
        if scheduleDurationMinutes == 0 { return L("Begin- en eindtijd zijn gelijk. Kies een tijdvak van minstens \(Self.minimumScheduleMinutes) minuten.") }
        if scheduleDurationMinutes < Self.minimumScheduleMinutes {
            return L("Een vaste studietijd duurt minstens \(Self.minimumScheduleMinutes) minuten (nu \(scheduleDurationMinutes)).")
        }
        if weekdays.isEmpty { return L("Kies minstens één dag.") }
        return nil
    }

    var detailText: String {
        switch kind {
        case .dailyLimit: return L("\(dailyLimitMinutes) min per dag")
        case .schedule: return "\(weekdaysText), \(timeRangeText)" // l10n-ok
        }
    }
}

enum Weekday: Int, CaseIterable, Identifiable {
    case sunday = 1, monday, tuesday, wednesday, thursday, friday, saturday

    var id: Int { rawValue }

    /// Nederlandse volgorde: maandag eerst.
    static let ordered: [Weekday] = [.monday, .tuesday, .wednesday, .thursday, .friday, .saturday, .sunday]

    /// Korte dagnaam in de taal van de app (ma, Mon, Mo, lun., ...), van iOS zelf.
    var shortName: String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = AppLanguage.locale
        return calendar.shortStandaloneWeekdaySymbols[rawValue - 1]
    }

    /// Volledige dagnaam, voor VoiceOver.
    var fullName: String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = AppLanguage.locale
        return calendar.standaloneWeekdaySymbols[rawValue - 1]
    }
}
