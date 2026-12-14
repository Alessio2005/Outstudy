import Foundation

// Energie uit Apple Health (strategie sectie 9 en 14).
//
// Regels die hier vastliggen, zodat ze testbaar zijn zonder HealthKit:
// - Alleen lezen: slaap en stappen. Geen workouts, hartslag, gewicht of andere typen.
// - Alles blijft op het toestel. Niets hiervan gaat naar Supabase, vrienden, exports of iCloud,
//   en niets wordt op schijf bewaard: we lezen op het moment van tonen.
// - Gezondheid is geen score: energie levert nooit XP, munten, streaks of een plek op de ranglijst op.
//   Ook de wandelring (stappen richting een dagdoel) is alleen een richtpunt op het toestel, zonder beloning.
// - Slaap telt alleen binnen 7 tot 9 uur; daarboven of daaronder neutraal. Stappen tellen tot een plafond.
// - Geen oordeel: korte nachten krijgen een vriendelijk advies, nooit een waarschuwing of melding.

/// Een slaapsample uit Apple Health, teruggebracht tot wat we nodig hebben.
struct SleepSample: Equatable {
    enum Kind: Equatable {
        /// Slapend (kern, diep, REM of onbekende fase).
        case asleep
        /// In bed. Alleen gebruikt als er geen slaapfases zijn (bijv. alleen de bedtijd-functie van iPhone).
        case inBed
    }

    let start: Date
    let end: Date
    let kind: Kind
}

/// Eén woord voor vandaag, afgeleid van de slaap van afgelopen nacht.
enum EnergyLevel: String, CaseIterable, Equatable {
    case rested
    case normal
    case shortSleep

    var word: String {
        switch self {
        case .rested: return L("Uitgerust", comment: "Energiewoord: 7 tot 9 uur geslapen")
        case .normal: return L("Normaal", comment: "Energiewoord: tussen 6 en 7 uur, of meer dan 9 uur geslapen")
        case .shortSleep: return L("Kort geslapen", comment: "Energiewoord: minder dan 6 uur geslapen")
        }
    }

    /// Vriendelijk advies, nooit een verwijt (strategie sectie 14: geen schuldoproepende teksten).
    var hint: String {
        switch self {
        case .rested: return L("Een goed moment voor een langer blok.")
        case .normal: return L("Plan je blokken zoals je gewend bent.")
        case .shortSleep: return L("Kortere blokken werken vandaag misschien beter.")
        }
    }

    /// Voorgestelde bloklengte in minuten, of nil als we niets afwijkends voorstellen. Alleen een
    /// suggestie: de student kiest zelf, en het scherm voor een nieuw blok verandert nooit uit zichzelf.
    var suggestedBlockMinutes: Int? {
        switch self {
        case .rested: return 45
        case .normal: return nil
        case .shortSleep: return 25
        }
    }

    var systemImage: String {
        switch self {
        case .rested: return "sun.max"
        case .normal: return "cloud.sun"
        case .shortSleep: return "moon.zzz"
        }
    }
}

/// Eén woord voor de stappen van vandaag. Het is een momentopname die de hele dag groeit, dus
/// "weinig" is nooit een oordeel: 's ochtends zijn het er altijd weinig.
enum StepsBand: Equatable, CaseIterable {
    case quiet
    case moving
    case active

    var word: String {
        switch self {
        case .quiet: return L("Rustig tot nu toe", comment: "Stappen vandaag: minder dan 2.000")
        case .moving: return L("In beweging", comment: "Stappen vandaag: 2.000 tot 8.000")
        case .active: return L("Lekker bewogen", comment: "Stappen vandaag: 8.000 of meer")
        }
    }
}

/// Wat Outstudy vandaag uit Apple Health heeft gelezen. Alleen in het geheugen, nooit opgeslagen.
struct EnergyReading: Equatable {
    /// Minuten slaap afgelopen nacht, of nil als er (bijna) niets is.
    var sleepMinutes: Int?
    /// Stappen vandaag, of nil als er niets is.
    var steps: Int?
    /// Of er de afgelopen week ergens slaap in Apple Health staat. Zo niet, dan is er waarschijnlijk
    /// geen toestemming of geen slaaptracking, en tonen we niets in plaats van elke dag "geen gegevens".
    var hasRecentSleep: Bool

    var level: EnergyLevel? { EnergyCalculator.level(sleepMinutes: sleepMinutes) }
    var stepsBand: StepsBand? { steps.map(EnergyCalculator.stepsBand) }
    /// Optionele tip voor de bloklengte van vandaag.
    var suggestedBlockMinutes: Int? { level?.suggestedBlockMinutes }
}

/// Patroon tussen slaap en focus, berekend uit eigen blokken en de slaap van die nachten. Alleen in
/// het geheugen: het wordt bij het openen van Inzichten berekend en nooit opgeslagen of verstuurd.
struct SleepFocusPattern: Equatable {
    /// Gemiddeld gefocuste minuten per blok op dagen na 7 uur slaap of meer.
    let longerNightAverage: Int
    /// Gemiddeld gefocuste minuten per blok op dagen na minder dan 7 uur slaap.
    let shorterNightAverage: Int
    let longerNightBlocks: Int
    let shorterNightBlocks: Int
}

enum EnergyCalculator {
    /// 7 tot 9 uur: uitgerust, en het enige bereik dat meetelt voor het attribuut Energie.
    static let restedRange = 420...540
    /// Minder dan 6 uur: kort geslapen.
    static let shortSleepBelow = 360
    /// Minder dan een uur aan samples zien we als "geen gegevens" (bijv. alleen een dutje of een vergeten horloge).
    static let minimumUsefulMinutes = 60
    /// Stappen tellen tot dit plafond mee; meer lopen levert niets extra op.
    static let stepCap = 8_000

    /// Dagdoel van de wandelring. Een vriendelijk richtpunt, geen score en geen beloning.
    static let walkGoal = 6_000

    /// Voortgang van de wandelring, 0 tot 1. Zonder stappen is dat 0.
    static func walkProgress(steps: Int?) -> Double {
        guard let steps, steps > 0 else { return 0 }
        return min(Double(steps) / Double(walkGoal), 1)
    }

    static func walkGoalReached(steps: Int?) -> Bool { (steps ?? 0) >= walkGoal }

    /// Stappen die nog nodig zijn voor het dagdoel (0 als het doel gehaald is).
    static func stepsToWalkGoal(steps: Int?) -> Int { max(walkGoal - max(steps ?? 0, 0), 0) }

    /// Afgelopen nacht: gisteren 18:00 tot vandaag 14:00 (lokale tijd).
    static func nightWindow(for date: Date, calendar: Calendar = .current) -> DateInterval {
        let startOfDay = calendar.startOfDay(for: date)
        let start = calendar.date(byAdding: .hour, value: -6, to: startOfDay) ?? startOfDay
        let end = calendar.date(byAdding: .hour, value: 14, to: startOfDay) ?? date
        return DateInterval(start: start, end: end)
    }

    /// Vandaag van 00:00 tot nu.
    static func today(for date: Date, calendar: Calendar = .current) -> DateInterval {
        let start = calendar.startOfDay(for: date)
        return DateInterval(start: start, end: max(start, date))
    }

    /// Totale slaap binnen het venster. Samples van meerdere bronnen (iPhone, Apple Watch, een slaap-app)
    /// overlappen vaak; we tellen elke minuut maar één keer. Slaapfases gaan voor "in bed".
    static func sleepMinutes(_ samples: [SleepSample], in window: DateInterval) -> Int? {
        let asleep = samples.filter { $0.kind == .asleep }
        let chosen = asleep.isEmpty ? samples.filter { $0.kind == .inBed } : asleep
        let clipped: [(Date, Date)] = chosen.compactMap { sample in
            let start = max(sample.start, window.start)
            let end = min(sample.end, window.end)
            return end > start ? (start, end) : nil
        }.sorted { $0.0 < $1.0 }

        var total: TimeInterval = 0
        var current: (Date, Date)?
        for interval in clipped {
            if let open = current, interval.0 <= open.1 {
                current = (open.0, max(open.1, interval.1))
            } else {
                if let open = current { total += open.1.timeIntervalSince(open.0) }
                current = interval
            }
        }
        if let open = current { total += open.1.timeIntervalSince(open.0) }

        let minutes = Int(total / 60)
        return minutes >= minimumUsefulMinutes ? minutes : nil
    }

    static func stepsBand(_ steps: Int) -> StepsBand {
        if steps < 2_000 { return .quiet }
        if steps < stepCap { return .moving }
        return .active
    }

    /// Minimaal aantal blokken aan elke kant voordat we een patroon tonen. Minder is toeval.
    static let patternMinBlocks = 4

    /// Slaap × focus. `nights` koppelt het begin van een dag aan de slaap van de nacht ervoor.
    /// Een blok telt mee bij de nacht van de dag waarop het begon. Geeft nil zolang aan één kant
    /// te weinig blokken zijn. Het patroon is beschrijvend, geen oorzaak.
    static func sleepFocusPattern(nights: [Date: Int], sessions: [StudySession],
                                  calendar: Calendar = .current) -> SleepFocusPattern? {
        var longer: [Int] = []
        var shorter: [Int] = []
        for session in sessions where session.focusedMinutes > 0 {
            guard let sleep = nights[calendar.startOfDay(for: session.startedAt)] else { continue }
            if sleep >= restedRange.lowerBound { longer.append(session.focusedMinutes) } else { shorter.append(session.focusedMinutes) }
        }
        guard longer.count >= patternMinBlocks, shorter.count >= patternMinBlocks else { return nil }
        return SleepFocusPattern(longerNightAverage: longer.reduce(0, +) / longer.count,
                                 shorterNightAverage: shorter.reduce(0, +) / shorter.count,
                                 longerNightBlocks: longer.count, shorterNightBlocks: shorter.count)
    }

    static func level(sleepMinutes: Int?) -> EnergyLevel? {
        guard let minutes = sleepMinutes else { return nil }
        if minutes < shortSleepBelow { return .shortSleep }
        if restedRange.contains(minutes) { return .rested }
        return .normal
    }

    /// Bijdrage van vandaag aan het attribuut Energie, van 0 tot 1, of nil zonder gegevens.
    ///
    /// Bedoeld voor het attributensysteem (strategie sectie 9). Dit is bewust GEEN bron van XP of
    /// beloningen. Slaap telt alleen binnen 7 tot 9 uur (minder of meer slapen levert nooit iets op);
    /// stappen tellen tot het plafond. Workouts tellen nooit mee.
    static func dailyScore(sleepMinutes: Int?, steps: Int?) -> Double? {
        guard sleepMinutes != nil || steps != nil else { return nil }
        // Slaap en beweging wegen even zwaar. Ontbrekende gegevens tellen als neutraal (0), net als
        // slaap buiten de gezonde bandbreedte: er is dus nooit iets te winnen met korter of langer slapen.
        let sleepPart = sleepMinutes.map { restedRange.contains($0) ? 0.5 : 0 } ?? 0
        let stepPart = steps.map { 0.5 * Double(min(max($0, 0), stepCap)) / Double(stepCap) } ?? 0
        return sleepPart + stepPart
    }
}
