import Foundation
import StoreKit
import SwiftUI
import UserNotifications

/// Outstudy Plus met StoreKit 2: producten laden, kopen, herstellen en bijhouden of iemand Plus heeft.
///
/// - Alleen door Apple geverifieerde transacties tellen (`VerificationResult.verified`).
/// - Er is geen eigen server: StoreKit bewaart de aankoop in het Apple-account, dus herstellen
///   werkt op elke iPhone met hetzelfde Apple-account.
/// - Blokkeren gebruikt deze klasse nergens. Blokkeren blijft altijd gratis (App Review 4.10).
///
/// LET OP: deze app heeft een eigen klasse `AppStore` (de gegevensopslag). De StoreKit-variant
/// heet hier daarom voluit `StoreKit.AppStore`.
@MainActor
final class PlusStore: ObservableObject {
    enum LoadState: Equatable {
        case idle, loading, loaded, failed
    }

    @Published private(set) var products: [PlusPlan: Product] = [:]
    /// Wat de betaalmuur per optie toont (prijs, looptijd, proef). Afgeleid van `products`.
    @Published private(set) var offers: [PlusPlan: PlanOffer] = [:]
    @Published private(set) var loadState: LoadState = .idle
    /// Heeft deze gebruiker nu Plus (ook tijdens de proefperiode en een eventuele respijtperiode)?
    @Published private(set) var isPlus: Bool
    /// Het actieve abonnement, voor Meer > Outstudy Plus.
    @Published private(set) var activeTransaction: StoreKit.Transaction?
    @Published private(set) var willAutoRenew = true
    /// Kon de verlengstatus bij Apple worden gelezen? Zo niet, dan zegt `willAutoRenew` niets.
    private(set) var renewalStatusKnown = false
    /// Mag de proefperiode nog (alleen voor wie nog nooit een proef in deze groep had)?
    @Published private(set) var trialEligible = true
    @Published private(set) var purchasing = false
    @Published var message: String?

    /// Betaalmuur die nu open is (één tegelijk).
    @Published var paywall: PaywallMoment?

    let variant = PlusConfig.variant

    /// Schrijft een gebeurtenis in de lokale funnel (alleen op dit toestel, zie `FunnelLog`). Wordt in
    /// `FocusApp` aan `AppStore.updateFunnel` gekoppeld; zonder koppeling gebeurt er niets.
    var funnelRecorder: ((_ change: (inout FunnelLog) -> Void) -> Void)?
    private var updates: Task<Void, Never>?

    /// Laatst bekende stand, zodat de app offline meteen goed start. StoreKit controleert daarna.
    private static let cacheKey = "plus.active" // l10n-ok

    init() {
        isPlus = UserDefaults.standard.bool(forKey: Self.cacheKey)
        #if DEBUG
        if Self.demoPlus { isPlus = true }
        #endif
        updates = Task { [weak self] in
            for await update in StoreKit.Transaction.updates {
                if case .verified(let transaction) = update {
                    await transaction.finish()
                }
                await self?.refreshEntitlements()
            }
        }
    }

    deinit { updates?.cancel() }

    #if DEBUG
    /// Debug/screenshots: `-plusDemo YES` doet alsof Plus actief is.
    static var demoPlus: Bool { UserDefaults.standard.bool(forKey: "plusDemo") || ScreenshotMode.screen == "exams" }

    /// Voorbeeldprijzen voor screenshots in CI, waar geen App Store is. Kopen kan dan niet.
    private func loadScreenshotOffers() {
        let yearly = Decimal(string: "24.99") ?? 0
        let monthly = Decimal(string: "3.99") ?? 0
        let style = Decimal.FormatStyle.Currency(code: "EUR", locale: AppLanguage.locale) // l10n-ok
        offers = [
            .yearly: PlanOffer(productID: PlusPlan.yearly.productID(in: variant), displayPrice: yearly.formatted(style),
                               price: yearly, period: PlanPeriod(unit: .year, value: 1), trial: PlanPeriod(unit: .week, value: 2),
                               monthlyEquivalent: (yearly / 12).formatted(style)),
            .monthly: PlanOffer(productID: PlusPlan.monthly.productID(in: variant), displayPrice: monthly.formatted(style),
                                price: monthly, period: PlanPeriod(unit: .month, value: 1), trial: nil, monthlyEquivalent: nil),
        ]
        loadState = .loaded
    }
    #endif

    // MARK: Producten

    var canMakePayments: Bool { StoreKit.AppStore.canMakePayments }

    func loadProducts() async {
        #if DEBUG
        if ScreenshotMode.isOn { loadScreenshotOffers(); return }
        #endif
        guard loadState != .loading else { return }
        if loadState == .loaded, products.count == PlusPlan.allCases.count { return }
        loadState = .loading
        do {
            var ids = Set(PlusPlan.allCases.map { $0.productID(in: variant) })
            let fallback = PlusConfig.variants[0]
            ids.formUnion(PlusPlan.allCases.map { $0.productID(in: fallback) })
            let found = try await Product.products(for: ids)
            var map: [PlusPlan: Product] = [:]
            for plan in PlusPlan.allCases {
                // Bestaat het product van de variant (nog) niet, dan valt de app terug op variant A.
                map[plan] = found.first { $0.id == plan.productID(in: variant) }
                    ?? found.first { $0.id == plan.productID(in: fallback) }
            }
            products = map
            loadState = map.count == PlusPlan.allCases.count ? .loaded : .failed
            if let yearly = map[.yearly], let subscription = yearly.subscription {
                trialEligible = await subscription.isEligibleForIntroOffer
            }
            offers = map.compactMapValues { PlanOffer(product: $0, trialEligible: trialEligible) }
        } catch {
            loadState = .failed
        }
    }

    // MARK: Kopen

    /// Start de aankoop via het standaard bevestigscherm van Apple (dat passen we niet aan).
    /// Geeft `true` terug als Plus daarna actief is.
    @discardableResult
    func purchase(_ plan: PlusPlan) async -> Bool {
        guard let product = products[plan], !purchasing else {
            if products[plan] == nil { message = L("Deze optie is nu niet beschikbaar. Probeer het later opnieuw.") }
            return false
        }
        purchasing = true
        defer { purchasing = false }
        let variantID = variant.id
        funnelRecorder? { $0.purchaseTapped(plan: plan.rawValue, variant: variantID) }
        do {
            let result = try await product.purchase()
            switch result {
            case .success(let verification):
                guard case .verified(let transaction) = verification else {
                    funnelRecorder? { $0.purchaseFinished(.unverified) }
                    message = L("Apple kon deze aankoop niet bevestigen. Je hebt nog geen Plus; probeer het later opnieuw.")
                    return false
                }
                await transaction.finish()
                await refreshEntitlements()
                let startedTrial = transaction.offerType == .introductory
                funnelRecorder? { $0.purchaseFinished(startedTrial ? .trialStarted : .purchased) }
                if startedTrial {
                    // De betaalmuur belooft een herinnering voor het einde van de proef.
                    _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])
                    await scheduleTrialReminder()
                }
                Haptics.success()
                return isPlus
            case .pending:
                funnelRecorder? { $0.purchaseFinished(.pending) }
                message = L("Je aankoop wacht op goedkeuring (bijvoorbeeld via Vraag om te kopen). Plus gaat aan zodra die er is.")
                return false
            case .userCancelled:
                funnelRecorder? { $0.purchaseFinished(.cancelled) }
                return false
            @unknown default:
                return false
            }
        } catch {
            funnelRecorder? { $0.purchaseFinished(.failed) }
            message = L("Kopen lukte niet: \(error.localizedDescription)")
            return false
        }
    }

    /// Herstel aankopen: haalt de aankopen van dit Apple-account opnieuw op.
    func restore() async {
        do {
            try await StoreKit.AppStore.sync()
        } catch {
            // Annuleren van de inlogvraag is geen fout om te melden.
            if case StoreKitError.userCancelled? = error as? StoreKitError { return }
            funnelRecorder? { $0.restoreFinished(.failed) }
            message = L("Herstellen lukte niet: \(error.localizedDescription)")
            return
        }
        await refreshEntitlements()
        let restored = isPlus
        funnelRecorder? { $0.restoreFinished(restored ? .restored : .nothingFound) }
        message = isPlus
            ? L("Plus is hersteld.")
            : L("Geen Plus-abonnement gevonden bij dit Apple-account.")
    }

    // MARK: Rechten

    /// Leest de actieve abonnementen uit StoreKit en werkt `isPlus` bij.
    func refreshEntitlements() async {
        var best: StoreKit.Transaction?
        for await result in StoreKit.Transaction.currentEntitlements {
            guard case .verified(let transaction) = result,
                  PlusConfig.allProductIDs.contains(transaction.productID),
                  transaction.revocationDate == nil else { continue }
            if let expiry = transaction.expirationDate, expiry < Date() { continue }
            if best == nil || (transaction.expirationDate ?? .distantFuture) > (best?.expirationDate ?? .distantPast) {
                best = transaction
            }
        }
        if best == nil { best = await gracePeriodTransaction() }
        activeTransaction = best
        var active = best != nil
        #if DEBUG
        if Self.demoPlus { active = true }
        #endif
        isPlus = active
        UserDefaults.standard.set(active, forKey: Self.cacheKey)

        willAutoRenew = true
        renewalStatusKnown = false
        var product = best.flatMap { b in products.values.first { $0.id == b.productID } }
        if product == nil, let best {
            product = (try? await Product.products(for: [best.productID]))?.first
        }
        if let best, let product, let statuses = try? await product.subscription?.status {
            for status in statuses {
                if case .verified(let renewal) = status.renewalInfo, case .verified(let t) = status.transaction,
                   t.originalID == best.originalID {
                    willAutoRenew = renewal.willAutoRenew
                    renewalStatusKnown = true
                }
            }
        }
        await scheduleTrialReminder()
    }

    /// In de proefperiode: de datum waarop de eerste betaling plaatsvindt.
    var trialEndDate: Date? {
        guard let t = activeTransaction, t.offerType == .introductory else { return nil }
        return t.expirationDate
    }

    // MARK: Herinnering voor het einde van de proef

    static let trialReminderID = "plus.trialReminder" // l10n-ok

    /// Plant of schrapt de herinnering twee dagen voor het einde van de proef. Veilig om vaak aan te
    /// roepen: de melding heeft een vaste id en wordt telkens vervangen. Een bestaande herinnering wordt
    /// alleen gewist als zeker is dat ze niet meer klopt (`TrialReminder`); laden de producten niet
    /// (bijvoorbeeld zonder internet bij het opstarten), dan blijft ze staan.
    func scheduleTrialReminder() async {
        let center = UNUserNotificationCenter.current()
        var product = activeTransaction.flatMap { t in products.values.first { $0.id == t.productID } }
        if product == nil, let transaction = activeTransaction, transaction.offerType == .introductory {
            product = (try? await Product.products(for: [transaction.productID]))?.first
        }
        let plan = TrialReminder.plan(trialEnd: trialEndDate, willAutoRenew: willAutoRenew,
                                      renewalKnown: renewalStatusKnown, priceKnown: product != nil)
        switch plan {
        case .keepExisting:
            return
        case .cancel:
            center.removePendingNotificationRequests(withIdentifiers: [Self.trialReminderID])
        case .schedule(let date):
            guard let end = trialEndDate, let product else { return }
            let content = UNMutableNotificationContent()
            content.title = L("Je proefperiode van Plus eindigt bijna", comment: "Titel van melding")
            content.body = PaywallText.trialReminderBody(price: product.displayPrice,
                                                         period: product.subscription.map { PlanPeriod($0.subscriptionPeriod) },
                                                         chargeDate: end)
            content.sound = .default
            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: date.timeIntervalSinceNow, repeats: false)
            // Zelfde id: dit vervangt een bestaande herinnering.
            try? await center.add(UNNotificationRequest(identifier: Self.trialReminderID, content: content, trigger: trigger))
        }
    }

    // MARK: Respijtperiode

    /// Een abonnement in de respijtperiode (de betaling mislukte, Apple probeert het nog) moet gewoon Plus
    /// blijven geven. Dit wordt alleen gebruikt als `currentEntitlements` niets actiefs vond, dus het kan
    /// bestaande kopers nooit Plus ontnemen; het geeft alleen in dit ene geval Plus terug.
    /// Te verifiëren in Sandbox (Xcode: Transaction Manager of een Sandbox-account met "Billing Grace Period").
    private func gracePeriodTransaction() async -> StoreKit.Transaction? {
        var groups = Set(products.values.compactMap { $0.subscription?.subscriptionGroupID })
        if groups.isEmpty {
            let ids = Array(PlusConfig.allProductIDs)
            if let found = try? await Product.products(for: ids) {
                groups = Set(found.compactMap { $0.subscription?.subscriptionGroupID })
            }
        }
        for group in groups {
            guard let statuses = try? await Product.SubscriptionInfo.status(for: group) else { continue }
            for status in statuses where status.state == .inGracePeriod {
                if case .verified(let transaction) = status.transaction,
                   PlusConfig.allProductIDs.contains(transaction.productID),
                   transaction.revocationDate == nil {
                    return transaction
                }
            }
        }
        return nil
    }

    // MARK: Momenten

    /// De betaalmuur is zichtbaar geworden: onthoudt het moment en telt het in de lokale funnel
    /// (niet voor wie al Plus heeft).
    func paywallAppeared(_ moment: PaywallMoment) {
        markShown(moment)
        guard !isPlus else { return }
        let variantID = variant.id
        funnelRecorder? { $0.paywallShown(moment: moment.rawValue, variant: variantID) }
    }

    /// De betaalmuur kon na het laden geen prijzen tonen.
    func recordPricesFailed() {
        funnelRecorder? { $0.pricesFailedToLoad() }
    }

    /// Een automatisch aanbod (zoals het weekoverzicht) komt hooguit één keer per moment.
    func hasShown(_ moment: PaywallMoment) -> Bool {
        UserDefaults.standard.bool(forKey: "plus.shown.\(moment.rawValue)") // l10n-ok
    }

    func markShown(_ moment: PaywallMoment) {
        UserDefaults.standard.set(true, forKey: "plus.shown.\(moment.rawValue)") // l10n-ok
    }

    /// Opent de betaalmuur, behalve voor wie al Plus heeft (HIG: geen nieuw abonnement aanbieden
    /// aan een abonnee; die zou denken dat het abonnement verlopen is).
    func offer(_ moment: PaywallMoment) {
        guard !isPlus else { return }
        paywall = moment
    }
}
