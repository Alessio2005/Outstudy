import Foundation

/// Privacyvriendelijke meting van de eerste stappen in de app (de funnel uit de productstrategie).
///
/// - Alles staat alleen op dit toestel (`funnel.json`). Outstudy stuurt het nergens heen.
/// - Er staat geen taak, vak, app of naam in: alleen *of* en *wanneer* een stap voor het eerst
///   gebeurde, als aantal minuten na de eerste keer openen, plus een paar tellers.
/// - Wie wil helpen (bijv. de testgroep van 100 studenten) deelt zelf een samenvatting via het
///   deelmenu. Die samenvatting bevat geen datums, alleen relatieve tijden.
/// - "Alle gegevens wissen" wist het mee; het zit ook in de gewone export.
struct FunnelLog: Codable, Equatable {
    enum Step: String, Codable, CaseIterable {
        case firstOpen
        case questionsAnswered
        case screenTimeGranted
        case appsChosen
        case onboardingFinished
        case firstBlockStarted
        case firstBlockCompleted
        case nextBlockPlanned
        case thirdBlockCompleted
    }

    /// Eerste keer openen (of de eerste keer meten bij iemand die de app al had).
    var startedAt: Date?
    /// Had de gebruiker de app al vóór deze meting? Dan tellen de onboardingstappen niet mee.
    var existingUser = false
    /// Per stap: eerste moment.
    var steps: [String: Date] = [:]
    /// Dagen (sinds de eerste keer openen) waarop de app gebruikt is, voor retentie dag 1/7/30.
    var activeDays: Set<Int> = []
    var blocksStarted = 0
    var blocksCompleted = 0
    /// Seconden van "Start studieblok" tot het blok liep, laatste 20 keer.
    var startDurations: [Int] = []

    static let maxStartDurations = 20
    static let maxTrackedDay = 60

    func has(_ step: Step) -> Bool { steps[step.rawValue] != nil }

    /// Legt een stap vast als die nog niet eerder gebeurde. Geeft true als dat zo was.
    @discardableResult
    mutating func mark(_ step: Step, at date: Date = Date()) -> Bool {
        begin(at: date, existingUser: false)
        guard steps[step.rawValue] == nil else { return false }
        steps[step.rawValue] = date
        return true
    }

    /// Begint de meting. Bestaande gebruikers krijgen geen onboardingstappen.
    mutating func begin(at date: Date, existingUser: Bool) {
        guard startedAt == nil else { return }
        startedAt = date
        self.existingUser = existingUser
        steps[Step.firstOpen.rawValue] = date
    }

    mutating func markActive(at date: Date = Date(), calendar: Calendar = .current) {
        guard let day = dayNumber(date, calendar: calendar), day <= Self.maxTrackedDay else { return }
        activeDays.insert(day)
    }

    mutating func blockStarted(secondsToStart: Int?, at date: Date = Date()) {
        blocksStarted += 1
        mark(.firstBlockStarted, at: date)
        if let secondsToStart, secondsToStart >= 0 {
            startDurations.append(min(secondsToStart, 3600))
            if startDurations.count > Self.maxStartDurations {
                startDurations.removeFirst(startDurations.count - Self.maxStartDurations)
            }
        }
    }

    mutating func blockCompleted(at date: Date = Date()) {
        blocksCompleted += 1
        mark(.firstBlockCompleted, at: date)
        if blocksCompleted >= 3 { mark(.thirdBlockCompleted, at: date) }
    }

    /// Dag sinds de eerste keer openen (0 = dezelfde kalenderdag).
    func dayNumber(_ date: Date, calendar: Calendar = .current) -> Int? {
        guard let startedAt else { return nil }
        let from = calendar.startOfDay(for: startedAt)
        let to = calendar.startOfDay(for: date)
        return calendar.dateComponents([.day], from: from, to: to).day
    }

    /// Minuten na de eerste keer openen waarop een stap gebeurde.
    func minutesAfterStart(_ step: Step) -> Int? {
        guard let startedAt, let date = steps[step.rawValue] else { return nil }
        return max(Int(date.timeIntervalSince(startedAt) / 60), 0)
    }

    var medianStartSeconds: Int? {
        guard !startDurations.isEmpty else { return nil }
        let sorted = startDurations.sorted()
        return sorted[sorted.count / 2]
    }

    /// Activatie volgens de strategie: eerste blok afgerond binnen 24 uur na de eerste keer openen.
    var activatedWithin24h: Bool {
        guard let minutes = minutesAfterStart(.firstBlockCompleted) else { return false }
        return minutes <= 24 * 60
    }

    /// Anonieme samenvatting om zelf te delen. Geen datums, geen inhoud, geen toestel-id.
    struct Summary: Encodable, Equatable {
        var schema = 1
        var existingUser: Bool
        /// Minuten na de eerste keer openen, per stap die gebeurde.
        var stepsMinutesAfterFirstOpen: [String: Int]
        var activatedWithin24h: Bool
        var returnedDay1: Bool
        var returnedDay7: Bool
        var returnedDay30: Bool
        var blocksStarted: Int
        var blocksCompleted: Int
        var medianSecondsToStart: Int?
    }

    var summary: Summary {
        var minutes: [String: Int] = [:]
        for step in Step.allCases {
            if let value = minutesAfterStart(step) { minutes[step.rawValue] = value }
        }
        return Summary(
            existingUser: existingUser,
            stepsMinutesAfterFirstOpen: minutes,
            activatedWithin24h: activatedWithin24h,
            returnedDay1: activeDays.contains(1),
            returnedDay7: activeDays.contains(7),
            returnedDay30: activeDays.contains(30),
            blocksStarted: blocksStarted,
            blocksCompleted: blocksCompleted,
            medianSecondsToStart: medianStartSeconds
        )
    }

    func summaryJSON() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(summary)
    }
}
