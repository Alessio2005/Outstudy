import Foundation
import StoreKit

/// Looptijd los van StoreKit, zodat teksten testbaar zijn en screenshots zonder App Store kunnen.
struct PlanPeriod: Equatable {
    enum Unit: Equatable { case day, week, month, year }
    let unit: Unit
    let value: Int

    init(unit: Unit, value: Int) {
        self.unit = unit
        self.value = value
    }

    init(_ period: Product.SubscriptionPeriod) {
        switch period.unit {
        case .day: unit = .day
        case .week: unit = .week
        case .month: unit = .month
        default: unit = .year
        }
        value = period.value
    }
}

/// Wat de betaalmuur over één optie laat zien. Komt uit `Product` (StoreKit) of, in Debug-screenshots,
/// uit voorbeeldwaarden.
struct PlanOffer: Equatable {
    let productID: String
    /// Prijs zoals de App Store hem opmaakt, bijv. "€ 24,99".
    let displayPrice: String
    let price: Decimal
    let period: PlanPeriod
    /// Gratis proefperiode (alleen als de gebruiker er recht op heeft), anders nil.
    let trial: PlanPeriod?
    /// Bij een jaarabonnement: het bedrag per maand, in dezelfde opmaak.
    let monthlyEquivalent: String?

    init(productID: String, displayPrice: String, price: Decimal, period: PlanPeriod,
         trial: PlanPeriod?, monthlyEquivalent: String?) {
        self.productID = productID
        self.displayPrice = displayPrice
        self.price = price
        self.period = period
        self.trial = trial
        self.monthlyEquivalent = monthlyEquivalent
    }

    init?(product: Product, trialEligible: Bool) {
        guard let subscription = product.subscription else { return nil }
        let period = PlanPeriod(subscription.subscriptionPeriod)
        var trial: PlanPeriod?
        if trialEligible, let intro = subscription.introductoryOffer, intro.paymentMode == .freeTrial {
            trial = PlanPeriod(intro.period)
        }
        self.init(productID: product.id, displayPrice: product.displayPrice, price: product.price, period: period,
                  trial: trial,
                  monthlyEquivalent: period.unit == .year ? (product.price / Decimal(12 * period.value)).formatted(product.priceFormatStyle) : nil)
    }

    var pricePerPeriod: String { PaywallText.pricePerPeriod(displayPrice, period) }
    var trialDays: Int? { trial.flatMap(PaywallText.trialDays) }
}

/// Teksten van de betaalmuur. Apart, zodat de tests kunnen controleren dat prijs, looptijd en de
/// datum van de eerste afschrijving altijd letterlijk in beeld staan (App Review 3.1.2, HIG
/// Apple In-App Purchase › Making signup effortless).
enum PaywallText {

    /// "€ 24,99 per jaar", "€ 3,99 per maand".
    static func pricePerPeriod(_ price: String, _ period: PlanPeriod?) -> String {
        guard let period else { return price }
        switch (period.unit, period.value) {
        case (.year, 1): return L("\(price) per jaar", comment: "Prijs van een abonnement")
        case (.month, 1): return L("\(price) per maand", comment: "Prijs van een abonnement")
        case (.week, 1): return L("\(price) per week", comment: "Prijs van een abonnement")
        case (.month, let n): return L("\(price) per \(n) maanden", comment: "Prijs van een abonnement")
        default: return price
        }
    }

    /// Lengte van een proefperiode in dagen (2 weken = 14 dagen). Maanden en jaren tellen niet als
    /// vast aantal dagen; daarvoor is `nil` het antwoord.
    static func trialDays(_ period: PlanPeriod) -> Int? {
        switch period.unit {
        case .day: return period.value
        case .week: return period.value * 7
        default: return nil
        }
    }

    /// Datum van de eerste betaling als de proef vandaag begint.
    static func firstChargeDate(start: Date = Date(), trial period: PlanPeriod,
                                calendar: Calendar = .current) -> Date {
        let component: Calendar.Component
        switch period.unit {
        case .day: component = .day
        case .week: component = .weekOfYear
        case .month: component = .month
        default: component = .year
        }
        return calendar.date(byAdding: component, value: period.value, to: start) ?? start
    }

    /// "48%" (of "48 %" in het Frans), opgemaakt in de taal van de app.
    static func percent(_ value: Int) -> String {
        (Double(value) / 100).formatted(.percent.precision(.fractionLength(0)).locale(AppLanguage.locale))
    }

    static func date(_ date: Date) -> String {
        date.formatted(Date.FormatStyle(date: .long, time: .omitted).locale(AppLanguage.locale))
    }

    /// Knoptekst: "Probeer 14 dagen gratis" of "Abonneer voor € 3,99 per maand".
    static func buttonTitle(trialDays: Int?, pricePerPeriod: String) -> String {
        if let trialDays {
            return L("Probeer \(trialDays) dagen gratis", comment: "Knop op de betaalmuur")
        }
        return L("Abonneer voor \(pricePerPeriod)", comment: "Knop op de betaalmuur")
    }

    /// De kleine tekst boven de knop: exacte prijs, datum van de eerste afschrijving en hoe je opzegt.
    static func finePrint(pricePerPeriod: String, firstCharge: Date?, reminder: TrialReminder.Promise) -> [String] {
        var lines: [String] = []
        if let firstCharge {
            lines.append(L("Gratis tot \(date(firstCharge)). Daarna \(pricePerPeriod), tot je opzegt.",
                           comment: "Betaalmuur: proefperiode. Eerst datum, dan prijs per periode"))
            switch reminder {
            case .scheduled(let days):
                lines.append(L("We sturen je \(days) dagen van tevoren een herinnering.", comment: "Betaalmuur"))
            case .asksAfterStart:
                lines.append(L("Na het starten vragen we of we je een herinnering mogen sturen.", comment: "Betaalmuur: meldingen zijn nog niet gekozen"))
            case .none:
                break
            }
            lines.append(L("Opzeggen kan altijd in je Apple-account, ook tijdens de proefperiode.", comment: "Betaalmuur"))
        } else {
            lines.append(L("\(pricePerPeriod), tot je opzegt. De eerste betaling is vandaag.", comment: "Betaalmuur zonder proefperiode"))
            lines.append(L("Opzeggen kan altijd in je Apple-account.", comment: "Betaalmuur"))
        }
        lines.append(L("Blokkeren blijft altijd gratis.", comment: "Betaalmuur"))
        return lines
    }

    /// Hoeveel procent je bespaart met jaar t.o.v. twaalf keer de maandprijs (afgerond, nooit negatief).
    static func savingsPercent(yearly: Decimal, monthly: Decimal) -> Int {
        let twelve = monthly * 12
        guard twelve > 0 else { return 0 }
        let ratio = NSDecimalNumber(decimal: 1 - yearly / twelve).doubleValue
        return max(Int((ratio * 100).rounded()), 0)
    }

    static func trialReminderBody(price: String, period: PlanPeriod?, chargeDate: Date) -> String {
        L("Op \(date(chargeDate)) begint je abonnement van \(pricePerPeriod(price, period)). Wil je dat niet, zeg dan op in je Apple-account.",
          comment: "Melding twee dagen voor het einde van de proef")
    }
}
