import Foundation

/// De beslissing over de herinnering voor het einde van de proefperiode, los van StoreKit en meldingen,
/// zodat ze getest kan worden (kopen en proefperiodes zelf zijn in CI niet te testen).
///
/// De betaalmuur belooft die herinnering. Daarom wordt een bestaande herinnering alleen gewist als
/// zeker is dat ze niet meer klopt (geen proef meer, opgezegd, of de datum is voorbij). Weet de app het
/// niet, bijvoorbeeld omdat de producten offline niet laden, dan blijft de herinnering staan.
enum TrialReminder {
    enum Plan: Equatable {
        /// Er hoort nu geen herinnering te zijn: wis een eventuele bestaande.
        case cancel
        /// Er is te weinig bekend om te beslissen: laat staan wat er is.
        case keepExisting
        /// Plan (of vervang) de herinnering op dit moment.
        case schedule(fireDate: Date)
    }

    /// - Parameters:
    ///   - trialEnd: einde van de lopende proef (de datum van de eerste afschrijving), `nil` zonder proef.
    ///   - willAutoRenew: verlengt het abonnement automatisch? Alleen betrouwbaar als `renewalKnown`.
    ///   - renewalKnown: kon de verlengstatus bij Apple worden gelezen?
    ///   - priceKnown: is het product (prijs en looptijd voor de meldingstekst) beschikbaar?
    static func plan(trialEnd: Date?, willAutoRenew: Bool, renewalKnown: Bool, priceKnown: Bool,
                     now: Date = Date(), daysBefore: Int = PlusConfig.trialReminderDaysBefore,
                     calendar: Calendar = .current) -> Plan {
        guard let trialEnd else { return .cancel }
        if renewalKnown && !willAutoRenew { return .cancel }
        guard let fireDate = calendar.date(byAdding: .day, value: -daysBefore, to: trialEnd),
              fireDate > now else { return .cancel }
        guard renewalKnown, priceKnown else { return .keepExisting }
        return .schedule(fireDate: fireDate)
    }
}
