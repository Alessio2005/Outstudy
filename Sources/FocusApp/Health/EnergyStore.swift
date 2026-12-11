import Foundation

/// Energie van vandaag uit Apple Health. Houdt alleen instellingen bij (aan/uit, hoe vaak we de
/// koppeling hebben aangeboden); gezondheidsgegevens zelf staan alleen in het geheugen.
///
/// De instellingen staan in de gewone UserDefaults van de app: niet in de App Group (de
/// Schermtijd-extensies hebben ze niet nodig) en niet in iCloud (App Review-richtlijn 5.1.3).
@MainActor
final class EnergyStore: ObservableObject {
    enum Access: Equatable {
        /// Apple Health bestaat niet op dit toestel.
        case unavailable
        /// Het systeemscherm van Apple Health is nog niet getoond.
        case notConnected
        /// Het systeemscherm is getoond. Of iemand lezen toestond, vertelt iOS ons niet.
        case requested
    }

    static let enabledKey = "energy.enabled"
    static let offersKey = "energy.offersShown"
    /// Na het eerste blok bieden we de koppeling aan, en hooguit één keer opnieuw. Daarna alleen via Meer.
    static let maxOffers = 2

    @Published private(set) var reading: EnergyReading?
    /// Slaap × focus van de laatste weken. Alleen in het geheugen, nooit opgeslagen of verstuurd.
    @Published private(set) var pattern: SleepFocusPattern?
    @Published private(set) var access: Access = .unavailable
    @Published private(set) var isEnabled: Bool

    let provider: HealthDataProvider
    private let defaults: UserDefaults
    private let now: () -> Date

    init(provider: HealthDataProvider? = nil, defaults: UserDefaults = .standard, now: @escaping () -> Date = Date.init) {
        self.provider = provider ?? Self.defaultProvider()
        self.defaults = defaults
        self.now = now
        isEnabled = defaults.object(forKey: Self.enabledKey) as? Bool ?? true
    }

    private static func defaultProvider() -> HealthDataProvider {
        #if DEBUG
        // Screenshots in CI: nooit echte gezondheidsgegevens, en geen HealthKit-entitlement nodig.
        if let screen = ScreenshotMode.screen {
            return MockHealthProvider.demo(needsRequest: screen == "result")
        }
        #endif
        return HealthKitProvider()
    }

    // MARK: Status

    /// Toon de energie-kaart op Vandaag? Niet zonder Apple Health, niet als het uitstaat, en niet
    /// als er de afgelopen week geen slaap is (waarschijnlijk geweigerd of geen tracking): dan
    /// laten we liever niets zien dan elke dag "geen gegevens".
    var showsCard: Bool {
        guard isEnabled, access == .requested, let reading else { return false }
        return reading.level != nil || reading.hasRecentSleep
    }

    var offersShown: Int { defaults.integer(forKey: Self.offersKey) }

    func setEnabled(_ enabled: Bool) async {
        isEnabled = enabled
        defaults.set(enabled, forKey: Self.enabledKey)
        await refresh()
    }

    // MARK: Lezen

    /// Leest slaap en stappen opnieuw. Fouten (geen toestemming, toestel vergrendeld, geen data)
    /// leveren nooit een foutmelding op, alleen een lege uitkomst.
    func refresh() async {
        guard provider.isAvailable else {
            access = .unavailable
            reading = nil
            pattern = nil
            return
        }
        access = await provider.needsAuthorizationRequest() ? .notConnected : .requested
        guard isEnabled, access == .requested else {
            reading = nil
            pattern = nil
            return
        }
        let date = now()
        let night = EnergyCalculator.nightWindow(for: date)
        let week = DateInterval(start: night.start.addingTimeInterval(-6 * 86_400), end: night.end)
        let samples = (try? await provider.sleepSamples(in: week)) ?? []
        let steps = (try? await provider.steps(in: EnergyCalculator.today(for: date))) ?? nil
        reading = EnergyReading(sleepMinutes: EnergyCalculator.sleepMinutes(samples, in: night),
                                steps: steps,
                                hasRecentSleep: EnergyCalculator.sleepMinutes(samples, in: week) != nil)
    }

    /// Aantal nachten dat we terugkijken voor het patroon tussen slaap en focus.
    static let patternDays = 42

    /// Berekent het patroon tussen slaap en focus uit de blokken van de laatste weken. Leest alleen
    /// slaap, bewaart niets en doet niets als Energie uitstaat of Apple Health niet gekoppeld is.
    func loadPattern(sessions: [StudySession]) async {
        guard provider.isAvailable, isEnabled, access == .requested else {
            pattern = nil
            return
        }
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: now())
        guard let first = calendar.date(byAdding: .day, value: -Self.patternDays, to: today) else { return }
        let range = DateInterval(start: EnergyCalculator.nightWindow(for: first, calendar: calendar).start,
                                 end: EnergyCalculator.nightWindow(for: today, calendar: calendar).end)
        guard let samples = try? await provider.sleepSamples(in: range) else {
            pattern = nil
            return
        }
        var nights: [Date: Int] = [:]
        for offset in 0...Self.patternDays {
            guard let day = calendar.date(byAdding: .day, value: offset, to: first) else { continue }
            let window = EnergyCalculator.nightWindow(for: day, calendar: calendar)
            if let minutes = EnergyCalculator.sleepMinutes(samples, in: window) { nights[day] = minutes }
        }
        pattern = EnergyCalculator.sleepFocusPattern(nights: nights, sessions: sessions, calendar: calendar)
    }

    // MARK: Koppelen

    /// Op het resultaatscherm: de koppeling aanbieden? Alleen na een afgerond blok, als Energie aan
    /// staat, Apple Health er is en nog niet is gevraagd, en hooguit `maxOffers` keer. Telt mee als
    /// aangeboden, dus roep dit één keer per resultaatscherm aan.
    func takeConnectionOffer(blockCompleted: Bool) -> Bool {
        guard blockCompleted, isEnabled, access == .notConnected, offersShown < Self.maxOffers else { return false }
        defaults.set(offersShown + 1, forKey: Self.offersKey)
        return true
    }

    /// Toont het systeemscherm van Apple Health en leest daarna meteen.
    func connect() async {
        do {
            try await provider.requestAuthorization()
        } catch {
            // Bijvoorbeeld geen entitlement in een ongetekende build. Geen foutmelding: de app werkt gewoon zonder.
        }
        defaults.set(Self.maxOffers, forKey: Self.offersKey)
        await refresh()
    }

    /// Bij "Alle gegevens wissen": terug naar de beginstand. Toestemming in iOS blijft staan;
    /// die beheert de gebruiker zelf in Instellingen.
    func reset() {
        defaults.removeObject(forKey: Self.enabledKey)
        defaults.removeObject(forKey: Self.offersKey)
        isEnabled = true
        reading = nil
        pattern = nil
    }
}

// MARK: - Attribuut Energie

extension EnergyStore: EnergySource {
    /// Energie van vandaag als 0...100 voor het attribuut Energie in Voortgang, of nil zonder gegevens.
    /// Alleen in het geheugen; geen XP of beloning.
    func energyScore(now: Date) -> Int? {
        guard isEnabled, let reading,
              let score = EnergyCalculator.dailyScore(sleepMinutes: reading.sleepMinutes, steps: reading.steps)
        else { return nil }
        return Int((score * 100).rounded())
    }
}
