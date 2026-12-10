import Foundation

/// Alle knoppen waaraan je draait voor Outstudy Plus: product-id's, prijsvarianten voor A/B-tests,
/// de momenten waarop de app Plus aanbiedt en wat de gratis versie laat zien.
///
/// Prijzen staan hier NIET: die komen altijd uit de App Store (`Product.displayPrice`), zodat de
/// app nooit een andere prijs toont dan Apple afschrijft. Een prijstest doe je door in App Store
/// Connect een tweede product met een andere prijs te maken en het hier als variant toe te voegen.
/// Zie docs/plus.md.
enum PlusConfig {

    // MARK: Producten

    /// Naam van de abonnementsgroep in App Store Connect. Alle producten hieronder zitten in deze
    /// ene groep, zodat iemand nooit twee Plus-abonnementen tegelijk heeft.
    static let subscriptionGroupName = "Outstudy Plus" // l10n-ok: naam in App Store Connect

    /// Een prijsvariant: welk jaar- en maandproduct een gebruiker te zien krijgt.
    struct PriceVariant: Equatable {
        /// Korte naam voor metingen, bijv. "a" of "b".
        let id: String
        let yearlyProductID: String
        let monthlyProductID: String
        /// Relatief gewicht bij de verdeling. 0 = staat uit.
        let weight: Int
    }

    /// Variant A is de startprijs uit de strategie (€ 24,99 per jaar met 14 dagen gratis, € 3,99 per
    /// maand). Variant B (€ 34,99 per jaar) is A/B-test 7 en staat uit tot het product in App Store
    /// Connect bestaat: zet dan `weight` op bijv. 50.
    static let variants: [PriceVariant] = [
        PriceVariant(id: "a", // l10n-ok
                     yearlyProductID: "nl.focusapp.focus.plus.yearly", // l10n-ok
                     monthlyProductID: "nl.focusapp.focus.plus.monthly", // l10n-ok
                     weight: 100),
        PriceVariant(id: "b", // l10n-ok
                     yearlyProductID: "nl.focusapp.focus.plus.yearly.b", // l10n-ok
                     monthlyProductID: "nl.focusapp.focus.plus.monthly", // l10n-ok
                     weight: 0),
    ]

    /// Elk product dat Plus geeft, ook uit varianten die nu uit staan (wie ooit variant B kocht,
    /// houdt Plus).
    static var allProductIDs: Set<String> {
        Set(variants.flatMap { [$0.yearlyProductID, $0.monthlyProductID] })
    }

    /// Welke optie voorgeselecteerd is op de betaalmuur.
    static let preselectedPlan: PlusPlan = .yearly

    /// Hoeveel dagen voor het einde van de proefperiode de herinnering komt.
    static let trialReminderDaysBefore = 2

    // MARK: Gratis versus Plus

    /// Gratis: geschiedenis van de laatste 28 dagen (ongeveer één onderwijsperiode-blok). Alles
    /// wat ouder is, blijft gewoon bewaard en zit altijd in de export; Plus laat het zien.
    static let freeHistoryDays = 28

    // MARK: Momenten (betaalmuur nooit in de onboarding)

    /// (a) Eerste weekoverzicht: pas na minstens 7 dagen sinds het eerste blok en 3 afgeronde blokken.
    /// A/B-test 5 vergelijkt dit met "na 10 blokken": zet `minDays` op 0 en `minCompleted` op 10.
    static let weeklyOverviewMinDays = 7
    static let weeklyOverviewMinCompleted = 3

    /// Persoonlijke inzichten pas met genoeg gegevens: minstens 10 afgeronde blokken, verspreid
    /// over minstens 5 verschillende dagen. Daarvoor toont de app hoeveel er nog nodig is.
    static let insightMinCompleted = 10
    static let insightMinDays = 5

    // MARK: Variant kiezen

    /// Vaste variant voor deze installatie. Debug: `-plusVariant b` bij het starten.
    static var variant: PriceVariant {
        #if DEBUG
        if let forced = UserDefaults.standard.string(forKey: "plusVariant"),
           let match = variants.first(where: { $0.id == forced }) {
            return match
        }
        #endif
        return variant(forBucket: bucket)
    }

    /// Kiest een variant op basis van een getal tussen 0 en 1. Varianten met gewicht 0 doen niet mee.
    static func variant(forBucket bucket: Double, in variants: [PriceVariant] = variants) -> PriceVariant {
        let active = variants.filter { $0.weight > 0 }
        guard let first = active.first else { return variants[0] }
        let total = Double(active.reduce(0) { $0 + $1.weight })
        var edge = 0.0
        for v in active {
            edge += Double(v.weight) / total
            if bucket < edge { return v }
        }
        return active.last ?? first
    }

    /// Willekeurig getal dat één keer per installatie wordt gekozen en alleen op dit toestel staat.
    /// Er gaat niets naar een server; het is geen identificatie.
    private static var bucket: Double {
        let key = "plus.bucket" // l10n-ok
        let defaults = UserDefaults.standard
        if let value = defaults.object(forKey: key) as? Double { return value }
        let value = Double.random(in: 0..<1)
        defaults.set(value, forKey: key)
        return value
    }
}

/// De twee keuzes op de betaalmuur. Lifetime komt later (strategie: pas na 6 maanden).
enum PlusPlan: String, CaseIterable, Identifiable {
    case yearly
    case monthly
    var id: String { rawValue }

    func productID(in variant: PlusConfig.PriceVariant = PlusConfig.variant) -> String {
        self == .yearly ? variant.yearlyProductID : variant.monthlyProductID
    }
}

/// Waarom de betaalmuur openging. Bepaalt de kop en welk voordeel bovenaan staat.
enum PaywallMoment: String, Identifiable {
    /// Het eerste weekoverzicht met genoeg gegevens.
    case weeklyOverview
    /// De gebruiker wil een tentamen of vakdoel toevoegen.
    case addExam
    /// De gebruiker tikt op een vervaagd inzicht of op vervaagde trends.
    case lockedInsight
    /// Zelf gekozen via Meer > Outstudy Plus.
    case settings

    var id: String { rawValue }
}
