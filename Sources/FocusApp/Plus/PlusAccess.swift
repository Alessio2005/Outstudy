import Foundation

/// Eén tabel voor "wat is gratis en wat vraagt Plus?". Schermen én opslag vragen hier naar, zodat de
/// regel niet alleen in één knop zit. Zie docs/plus.md ("Gratis versus Plus").
///
/// Lezen en verwijderen blijft altijd gratis: gegevens van de gebruiker verdwijnen of verstoppen
/// nooit omdat Plus afloopt. Alleen toevoegen of wijzigen van Plus-onderdelen vraagt Plus.
enum PlusFeature: CaseIterable {
    /// Tentamen met vak en datum: aftelling op Plannen en in het weekraster. Het uren-doel staat dan
    /// op de standaardwaarde.
    case examCountdown
    /// Zelf het uren-doel van een tentamen kiezen (tentamenmodus).
    case examGoalHours
    /// Kaart "Tentamens" op Vandaag met wat vandaag nog moet.
    case examTodayCard
    /// Doelen per vak per week toevoegen of wijzigen.
    case subjectGoals
    /// Persoonlijke inzichten (beste dagdeel, sterkste dag).
    case personalInsights
    /// Trends over meerdere weken.
    case trends
    /// Geschiedenis ouder dan `PlusConfig.freeHistoryDays` dagen bekijken.
    case fullHistory

    var requiresPlus: Bool {
        switch self {
        case .examCountdown: return false
        case .examGoalHours, .examTodayCard, .subjectGoals, .personalInsights, .trends, .fullHistory: return true
        }
    }
}

enum PlusAccess {
    static func allows(_ feature: PlusFeature, hasPlus: Bool) -> Bool {
        hasPlus || !feature.requiresPlus
    }
}

/// Wanneer telt een abonnement als Plus? Los van StoreKit, zodat de regel testbaar is.
enum PlusEntitlement {
    /// - Ingetrokken (terugbetaling, Family Sharing weg): nooit.
    /// - Niet verlopen: ja (ook tijdens de gratis proef).
    /// - Verlopen maar in respijtperiode (betaling mislukt, Apple probeert opnieuw): ja.
    static func grants(expirationDate: Date?, revoked: Bool, inGracePeriod: Bool, now: Date = Date()) -> Bool {
        guard !revoked else { return false }
        if let expirationDate, expirationDate < now { return inGracePeriod }
        return true
    }
}
