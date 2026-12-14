import Foundation

/// Privacyvriendelijke meting van de eerste stappen in de app (de funnel uit de productstrategie).
///
/// - Alles staat alleen op dit toestel (`funnel.json`). Outstudy stuurt het nergens heen.
/// - Er staat geen taak, vak, app of naam in: alleen *of* en *wanneer* een stap voor het eerst
///   gebeurde, als aantal minuten na de eerste keer openen, plus een paar tellers.
/// - Wie wil helpen (bijv. de testgroep van 100 studenten) deelt zelf een samenvatting via het
///   deelmenu. Die samenvatting bevat geen datums, alleen relatieve tijden.
/// - Alles is idempotent of begrensd: een stap telt alleen de eerste keer, onboardingstappen zijn
///   sets, tellers stoppen bij `maxCounter`. Definities en bekende beperkingen: docs/meetplan.md.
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
        /// Eerste keer dat de Plus-betaalmuur openging (nooit in de onboarding).
        case firstPaywallViewed
        /// Eerste geslaagde Plus-aankoop (ook als proef) op dit toestel.
        case firstPurchase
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
    /// Blokken die de gebruiker stopte (of waarvan de blokkade wegviel) voordat ze af waren.
    var blocksEndedEarly = 0
    /// Keren dat "Start studieblok" niet lukte (geen toestemming of geen apps gekozen).
    var startsFailed = 0
    /// Seconden van "Start studieblok" tot het blok liep, laatste 20 keer.
    var startDurations: [Int] = []
    /// Onboardingstappen (1...13) die zijn bereikt, beantwoord of overgeslagen. Sets, dus
    /// terug en weer vooruit of een herstart telt een stap nooit dubbel.
    var onboardingReached: Set<Int> = []
    var onboardingAnswered: Set<Int> = []
    var onboardingSkipped: Set<Int> = []
    /// Afgeronde blokken en gefocuste minuten per week sinds de eerste keer openen (week 0 = dag 0...6).
    var completedPerWeek: [Int: Int] = [:]
    var minutesPerWeek: [Int: Int] = [:]
    /// Betaalmuur en aankoop: alleen tellers met vaste namen, zie `PaywallEvent`.
    var paywall: [String: Int] = [:]
    /// Welke prijsvariant (bijv. "a") bij de eerste betaalmuur hoorde.
    var paywallVariant: String?

    static let maxStartDurations = 20
    static let maxTrackedDay = 60
    static let maxTrackedWeek = 12
    static let maxCounter = 9_999
    static let onboardingSlides = 1...13

    init() {}

    /// Oudere `funnel.json`-bestanden hebben minder velden. Elk veld is optioneel bij het lezen,
    /// anders zou een update de bestaande meting als "onleesbaar" wegzetten.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        startedAt = try c.decodeIfPresent(Date.self, forKey: .startedAt)
        existingUser = try c.decodeIfPresent(Bool.self, forKey: .existingUser) ?? false
        steps = try c.decodeIfPresent([String: Date].self, forKey: .steps) ?? [:]
        activeDays = try c.decodeIfPresent(Set<Int>.self, forKey: .activeDays) ?? []
        blocksStarted = try c.decodeIfPresent(Int.self, forKey: .blocksStarted) ?? 0
        blocksCompleted = try c.decodeIfPresent(Int.self, forKey: .blocksCompleted) ?? 0
        blocksEndedEarly = try c.decodeIfPresent(Int.self, forKey: .blocksEndedEarly) ?? 0
        startsFailed = try c.decodeIfPresent(Int.self, forKey: .startsFailed) ?? 0
        startDurations = try c.decodeIfPresent([Int].self, forKey: .startDurations) ?? []
        onboardingReached = try c.decodeIfPresent(Set<Int>.self, forKey: .onboardingReached) ?? []
        onboardingAnswered = try c.decodeIfPresent(Set<Int>.self, forKey: .onboardingAnswered) ?? []
        onboardingSkipped = try c.decodeIfPresent(Set<Int>.self, forKey: .onboardingSkipped) ?? []
        completedPerWeek = try c.decodeIfPresent([Int: Int].self, forKey: .completedPerWeek) ?? [:]
        minutesPerWeek = try c.decodeIfPresent([Int: Int].self, forKey: .minutesPerWeek) ?? [:]
        paywall = try c.decodeIfPresent([String: Int].self, forKey: .paywall) ?? [:]
        paywallVariant = try c.decodeIfPresent(String.self, forKey: .paywallVariant)
    }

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
        // Een klok die terugloopt geeft een negatieve dag; die telt niet.
        guard let day = dayNumber(date, calendar: calendar), day >= 0, day <= Self.maxTrackedDay else { return }
        activeDays.insert(day)
    }

    mutating func blockStarted(secondsToStart: Int?, at date: Date = Date()) {
        blocksStarted = min(blocksStarted + 1, Self.maxCounter)
        mark(.firstBlockStarted, at: date)
        if let secondsToStart, secondsToStart >= 0 {
            startDurations.append(min(secondsToStart, 3600))
            if startDurations.count > Self.maxStartDurations {
                startDurations.removeFirst(startDurations.count - Self.maxStartDurations)
            }
        }
    }

    /// Een afgerond blok: telt voor de eerste, de derde, en voor de week waarin het gebeurde.
    mutating func blockCompleted(at date: Date = Date(), focusedMinutes: Int = 0, calendar: Calendar = .current) {
        blocksCompleted = min(blocksCompleted + 1, Self.maxCounter)
        mark(.firstBlockCompleted, at: date)
        if blocksCompleted >= 3 { mark(.thirdBlockCompleted, at: date) }
        if let week = weekNumber(date, calendar: calendar), week >= 0, week < Self.maxTrackedWeek {
            completedPerWeek[week, default: 0] += 1
            minutesPerWeek[week, default: 0] += max(focusedMinutes, 0)
        }
    }

    /// Een blok dat gestopt werd (of waarvan de blokkade wegviel) voordat het af was.
    mutating func blockEndedEarly() {
        blocksEndedEarly = min(blocksEndedEarly + 1, Self.maxCounter)
    }

    /// "Start studieblok" lukte niet (geen toestemming of geen apps gekozen).
    mutating func startFailed() {
        startsFailed = min(startsFailed + 1, Self.maxCounter)
    }

    // MARK: Onboarding per stap

    /// De gebruiker kwam op stap `number` (1...13) aan.
    mutating func noteOnboardingReached(_ number: Int) {
        guard Self.onboardingSlides.contains(number) else { return }
        onboardingReached.insert(number)
    }

    /// De gebruiker gaat vooruit van een vraag. Beantwoord of overgeslagen; het laatste antwoord telt
    /// (wie terugkomt en alsnog antwoordt, staat daarna als beantwoord).
    mutating func noteOnboardingLeft(_ number: Int, answered: Bool) {
        guard Self.onboardingSlides.contains(number) else { return }
        if answered {
            onboardingAnswered.insert(number)
            onboardingSkipped.remove(number)
        } else {
            onboardingSkipped.insert(number)
            onboardingAnswered.remove(number)
        }
    }

    // MARK: Betaalmuur en aankoop

    /// Legt een betaalmuurgebeurtenis vast als teller. Geeft de nieuwe stand van die teller.
    @discardableResult
    mutating func record(_ event: PaywallEvent, at date: Date = Date()) -> Int {
        switch event {
        case .viewed:
            mark(.firstPaywallViewed, at: date)
            if paywallVariant == nil { paywallVariant = event.variant }
        case .purchaseResult(let outcome) where outcome.isSuccess:
            mark(.firstPurchase, at: date)
        default:
            break
        }
        let key = event.counterKey
        let value = min(paywall[key, default: 0] + 1, Self.maxCounter)
        paywall[key] = value
        return value
    }

    /// Dag sinds de eerste keer openen (0 = dezelfde kalenderdag).
    func dayNumber(_ date: Date, calendar: Calendar = .current) -> Int? {
        guard let startedAt else { return nil }
        let from = calendar.startOfDay(for: startedAt)
        let to = calendar.startOfDay(for: date)
        return calendar.dateComponents([.day], from: from, to: to).day
    }

    /// Week sinds de eerste keer openen (0 = dag 0 tot en met 6).
    func weekNumber(_ date: Date, calendar: Calendar = .current) -> Int? {
        guard let day = dayNumber(date, calendar: calendar) else { return nil }
        return day < 0 ? -1 : day / 7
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

    /// Terug op een van de dagen 1 t/m 7 (naast de strikte dag 1 en dag 7).
    var returnedWithin7Days: Bool { activeDays.contains { (1...7).contains($0) } }

    /// Derde afgeronde blok binnen zeven dagen na de eerste keer openen.
    var thirdBlockWithin7Days: Bool {
        guard let minutes = minutesAfterStart(.thirdBlockCompleted) else { return false }
        return minutes < 7 * 24 * 60
    }

    /// Anonieme samenvatting om zelf te delen. Geen datums, geen inhoud, geen toestel-id.
    struct Summary: Encodable, Equatable {
        var schema = 2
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
        var blocksEndedEarly: Int
        var startsFailed: Int
        var returnedWithin7Days: Bool
        var thirdBlockWithin7Days: Bool
        /// Onboardingstappen (1...13), gesorteerd.
        var onboardingReached: [Int]
        var onboardingAnswered: [Int]
        var onboardingSkipped: [Int]
        /// Afgeronde blokken en gefocuste minuten per week sinds de eerste keer openen (week 0 eerst).
        var completedBlocksPerWeek: [Int]
        var focusedMinutesPerWeek: [Int]
        /// Betaalmuurtellers met vaste namen (zie `PaywallEvent.counterKey`). Geen bedragen of ID's.
        var paywall: [String: Int]
        var paywallVariant: String?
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
            medianSecondsToStart: medianStartSeconds,
            blocksEndedEarly: blocksEndedEarly,
            startsFailed: startsFailed,
            returnedWithin7Days: returnedWithin7Days,
            thirdBlockWithin7Days: thirdBlockWithin7Days,
            onboardingReached: onboardingReached.sorted(),
            onboardingAnswered: onboardingAnswered.sorted(),
            onboardingSkipped: onboardingSkipped.sorted(),
            completedBlocksPerWeek: perWeek(completedPerWeek),
            focusedMinutesPerWeek: perWeek(minutesPerWeek),
            paywall: paywall,
            paywallVariant: paywallVariant
        )
    }

    /// Weektellers als lijst van week 0 t/m de laatste week met data (lege weken zijn 0).
    private func perWeek(_ values: [Int: Int]) -> [Int] {
        guard let last = values.keys.max() else { return [] }
        return (0...last).map { values[$0] ?? 0 }
    }

    func summaryJSON() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(summary)
    }
}

// MARK: - Betaalmuur en aankoop (alleen tellers op dit toestel)

/// Wat er rond de betaalmuur gebeurt, als vaste namen. Geen bedragen, geen transactie- of
/// toestel-ID's, geen vrije tekst: alleen *dat* iets gebeurde. Terugkerende betalingen, refunds en
/// opzeggingen zijn niet lokaal te meten; die staan in App Store Connect (zie docs/meetplan.md).
enum PaywallEvent: Equatable {
    /// De betaalmuur ging open. `moment` is de raw value van `PaywallMoment`, `variant` de prijsvariant.
    case viewed(moment: String, variant: String)
    /// De gebruiker tikte op de koopknop voor dit plan ("yearly" of "monthly").
    case purchaseStarted(plan: String)
    case purchaseResult(PurchaseOutcome)
    case restoreResult(RestoreOutcome)

    enum PurchaseOutcome: String, CaseIterable {
        case success, successTrial, pending, cancelled, unverified, failed, unavailable
        var isSuccess: Bool { self == .success || self == .successTrial }
    }

    enum RestoreOutcome: String, CaseIterable {
        case restored, nothingFound, failed
    }

    var variant: String? {
        if case .viewed(_, let variant) = self { return variant }
        return nil
    }

    /// Sleutel in `FunnelLog.paywall`, bijv. `view.addExam` of `purchase.successTrial`.
    var counterKey: String {
        switch self {
        case .viewed(let moment, _): return "view.\(moment)"
        case .purchaseStarted(let plan): return "plan.\(plan)"
        case .purchaseResult(let outcome): return "purchase.\(outcome.rawValue)"
        case .restoreResult(let outcome): return "restore.\(outcome.rawValue)"
        }
    }
}
