import Charts
import StoreKit
import SwiftUI
import UserNotifications

/// De betaalmuur van Outstudy Plus.
///
/// Vertrouwensregels (strategie § 11, HIG Apple In-App Purchase, App Review 3.1.2):
/// - de exacte prijs en de datum van de eerste afschrijving staan in gewone tekst boven de knop;
/// - twee opties, jaar voorgeselecteerd; geen nep-aftelling, geen doorgestreepte "van"-prijs;
/// - de sluitknop staat altijd zichtbaar linksboven, en vegen naar beneden sluit ook;
/// - Herstel aankopen, Voorwaarden en Privacy staan op het scherm;
/// - het bevestigscherm van Apple zelf passen we niet aan;
/// - "Blokkeren blijft altijd gratis" staat er altijd bij.
///
/// Bovenaan staat een echte, vervaagde grafiek uit de eigen blokken van de gebruiker.
struct PaywallView: View {
    let moment: PaywallMoment

    @EnvironmentObject private var plus: PlusStore
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var selected: PlusPlan = PlusConfig.preselectedPlan
    @State private var notificationsDenied = false
    @State private var redeemCode = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.Spacing.xl) {
                    if plus.isPlus {
                        alreadyPlus
                    } else {
                        header
                        benefits
                        plans
                        if inlineAction { purchaseArea }
                        moreFinePrint
                        links
                    }
                }
                .padding(.horizontal, Theme.Spacing.screen)
                .padding(.vertical, Theme.Spacing.s)
                .frame(maxWidth: 600)
                .frame(maxWidth: .infinity)
            }
            .background(Theme.Colors.background)
            // Bij gewone tekstgroottes zweven prijsregel en knop onderaan, binnen duimbereik. Bij de
            // grootste toegankelijkheidsgroottes staan ze in de scroll, zodat niets wordt afgedekt.
            .floatingBottomBar {
                if !plus.isPlus && !inlineAction {
                    purchaseArea
                        .padding(.horizontal, Theme.Spacing.screen)
                        .padding(.vertical, Theme.Spacing.s)
                        .frame(maxWidth: 600)
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button { dismiss() } label: {
                        Label("Sluit", systemImage: "xmark")
                    }
                    .labelStyle(.iconOnly)
                }
            }
        }
        .task {
            plus.markShown(moment)
            await plus.loadProducts()
            let settings = await UNUserNotificationCenter.current().notificationSettings()
            notificationsDenied = settings.authorizationStatus == .denied
        }
        .alert(plus.message ?? "", isPresented: Binding(
            get: { plus.message != nil },
            set: { if !$0 { plus.message = nil } }
        )) {
            Button("OK", role: .cancel) {}
        }
        .offerCodeRedemption(isPresented: $redeemCode) { _ in
            Task { await plus.refreshEntitlements() }
        }
    }

    private var inlineAction: Bool { typeSize.isAccessibilitySize }

    // MARK: Kop

    private var title: String {
        moment == .addExam ? L("Klaar voor je tentamens") : L("Haal meer uit je studie-uren")
    }

    private var subtitle: String {
        moment == .addExam
            ? L("Tel af naar je tentamen en zie elke dag wat je per vak nog moet doen.")
            : L("Jouw gegevens laten al iets zien. Plus laat je zien wat.")
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            OwnDataPreview(sessions: store.sessions)
            Text(title)
                .font(.largeTitle.bold())
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            Text(subtitle)
                .font(.body)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: Voordelen

    private var benefits: some View {
        let insight = L("Je beste studie-uur en je sterkste dag")
        let exams = L("Tentamenmodus met een plan en doel per vak")
        let history = L("Al je geschiedenis en trends")
        let ordered = moment == .addExam ? [exams, insight, history] : [insight, exams, history]
        return VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            ForEach(ordered, id: \.self) { text in
                Label {
                    Text(text).font(.body)
                } icon: {
                    Image(systemName: "checkmark").font(.body.weight(.semibold)).foregroundStyle(.tint)
                }
            }
        }
    }

    // MARK: Opties

    @ViewBuilder
    private var plans: some View {
        if !plus.canMakePayments {
            NoticeCard(systemImage: "exclamationmark.triangle",
                       title: L("Kopen staat uit op deze iPhone"),
                       message: L("Aankopen in apps zijn uitgeschakeld, bijvoorbeeld via Schermtijd-beperkingen. Outstudy blijft gewoon gratis werken."))
        } else {
            switch plus.loadState {
            case .loaded:
                VStack(spacing: Theme.Spacing.m) {
                    ForEach(PlusPlan.allCases) { plan in
                        if let product = plus.products[plan] {
                            PlanOption(plan: plan, product: product, monthly: plus.products[.monthly],
                                       trialDays: trialDays(for: plan), isSelected: selected == plan) {
                                Haptics.selection()
                                selected = plan
                            }
                        }
                    }
                }
            case .failed:
                EmptyStateView(systemImage: "wifi.exclamationmark",
                               title: L("Prijzen niet geladen"),
                               message: L("Controleer je internetverbinding en probeer het opnieuw."),
                               actionTitle: L("Probeer opnieuw")) {
                    Task { await plus.loadProducts() }
                }
            default:
                ProgressView()
                    .frame(maxWidth: .infinity, minHeight: 120)
                    .accessibilityLabel(L("Prijzen laden"))
            }
        }
    }

    private func trialDays(for plan: PlusPlan) -> Int? {
        guard plus.trialEligible, let offer = plus.products[plan]?.subscription?.introductoryOffer,
              offer.paymentMode == .freeTrial else { return nil }
        return PaywallText.trialDays(offer.period)
    }

    private var selectedProduct: Product? { plus.products[selected] }

    private var firstCharge: Date? {
        guard plus.trialEligible, let offer = selectedProduct?.subscription?.introductoryOffer,
              offer.paymentMode == .freeTrial else { return nil }
        return PaywallText.firstChargeDate(trial: offer.period)
    }

    private var finePrint: [String] {
        guard let product = selectedProduct else { return [] }
        return PaywallText.finePrint(
            pricePerPeriod: PaywallText.pricePerPeriod(product.displayPrice, product.subscription?.subscriptionPeriod),
            firstCharge: firstCharge,
            remindDaysBefore: notificationsDenied ? nil : PlusConfig.trialReminderDaysBefore)
    }

    // MARK: Knop

    /// Prijsregel (prijs en datum van de eerste afschrijving) direct boven de knop.
    private var purchaseArea: some View {
        VStack(spacing: Theme.Spacing.s) {
            if let first = finePrint.first {
                Text(first)
                    .font(.footnote)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Button {
                Task {
                    if await plus.purchase(selected) { dismiss() }
                }
            } label: {
                Group {
                    if plus.purchasing {
                        ProgressView().tint(Theme.Colors.onAccent)
                    } else {
                        Text(buttonTitle)
                    }
                }
                .font(.body.weight(.semibold))
                .frame(maxWidth: .infinity, minHeight: Theme.Size.primaryButtonHeight - 14)
            }
            .primaryButtonStyle()
            .disabled(selectedProduct == nil || !plus.canMakePayments || plus.purchasing)
        }
    }

    private var buttonTitle: String {
        guard let product = selectedProduct else { return L("Probeer Plus") }
        return PaywallText.buttonTitle(
            trialDays: firstCharge == nil ? nil : trialDays(for: selected),
            pricePerPeriod: PaywallText.pricePerPeriod(product.displayPrice, product.subscription?.subscriptionPeriod))
    }

    // MARK: Kleine tekst en links

    private var moreFinePrint: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
            ForEach(Array(finePrint.dropFirst()), id: \.self) { line in
                Text(line)
            }
        }
        .font(.footnote)
        .foregroundStyle(.secondary)
        .fixedSize(horizontal: false, vertical: true)
    }

    private var links: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: Theme.Spacing.l) { linkButtons }
            VStack(alignment: .leading, spacing: Theme.Spacing.s) { linkButtons }
        }
        .font(.footnote)
        .padding(.bottom, Theme.Spacing.l)
    }

    @ViewBuilder
    private var linkButtons: some View {
        Button("Herstel aankopen") { Task { await plus.restore() } }
            .frame(minHeight: Theme.Size.minTapTarget)
        Button("Code inwisselen") { redeemCode = true }
            .frame(minHeight: Theme.Size.minTapTarget)
        Link("Voorwaarden", destination: AppLinks.terms)
            .frame(minHeight: Theme.Size.minTapTarget)
        Link("Privacy", destination: AppLinks.privacyPolicy)
            .frame(minHeight: Theme.Size.minTapTarget)
    }

    // MARK: Al Plus

    private var alreadyPlus: some View {
        VStack(spacing: Theme.Spacing.m) {
            EmptyStateView(systemImage: "checkmark.seal",
                           title: L("Je hebt Plus"),
                           message: L("Alles staat voor je aan. Je abonnement beheer je in Meer > Outstudy Plus."))
            Button { dismiss() } label: { PrimaryButtonLabel(L("Klaar")) }
                .primaryButtonStyle()
        }
    }
}

// MARK: - Optie

/// Eén keuze (jaar of maand) als grote, selecteerbare rij. Selectie: dikkere inktrand en een
/// gevuld vinkje, dus nooit alleen kleur (HIG Accessibility).
private struct PlanOption: View {
    let plan: PlusPlan
    let product: Product
    let monthly: Product?
    let trialDays: Int?
    let isSelected: Bool
    let select: () -> Void

    private var name: String { plan == .yearly ? L("Jaar", comment: "Abonnementsoptie") : L("Maand", comment: "Abonnementsoptie") }

    private var price: String {
        PaywallText.pricePerPeriod(product.displayPrice, product.subscription?.subscriptionPeriod)
    }

    private var details: [String] {
        var parts: [String] = []
        if plan == .yearly {
            parts.append(L("\(PaywallText.monthlyEquivalent(yearly: product)) per maand", comment: "Jaarprijs omgerekend per maand"))
        }
        if let trialDays {
            parts.append(L("\(trialDays) dagen gratis", comment: "Proefperiode bij een optie"))
        }
        return parts
    }

    /// "48% voordeliger" ten opzichte van twaalf keer de maandprijs (echte vergelijking, geen "van"-prijs).
    private var savings: String? {
        guard plan == .yearly, let monthly else { return nil }
        let percent = PaywallText.savingsPercent(yearly: product.price, monthly: monthly.price)
        return percent >= 5 ? L("\(percent)% voordeliger", comment: "Jaar t.o.v. 12 x de maandprijs") : nil
    }

    var body: some View {
        Button(action: select) {
            HStack(alignment: .top, spacing: Theme.Spacing.m) {
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(isSelected ? AnyShapeStyle(.tint) : AnyShapeStyle(.secondary))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(name).font(.headline)
                        Spacer(minLength: Theme.Spacing.s)
                        if let savings {
                            Text(savings)
                                .font(.caption.weight(.semibold))
                                .padding(.horizontal, Theme.Spacing.s)
                                .padding(.vertical, Theme.Spacing.xxs)
                                .background(Theme.Colors.fill, in: Capsule())
                        }
                    }
                    Text(price).font(.body)
                    if !details.isEmpty {
                        Text(details.joined(separator: " · "))
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .padding(Theme.Spacing.l)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.Colors.surface, in: RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                    .strokeBorder(isSelected ? AnyShapeStyle(.tint) : AnyShapeStyle(Theme.Colors.separator),
                                  lineWidth: isSelected ? 2 : 1)
            )
            .contentShape(RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }
}

// MARK: - Vervaagde eigen gegevens

/// Echte grafiek uit de eigen blokken (minuten per dagdeel), vervaagd. Laat zien dat er al iets
/// in je gegevens zit, zonder het inzicht weg te geven. Zonder blokken: een rustig symbool.
struct OwnDataPreview: View {
    let sessions: [StudySession]
    var height: CGFloat = 140

    var body: some View {
        let slots = PersonalInsights.slots(sessions)
        ZStack {
            if slots.isEmpty {
                Image(systemName: "chart.bar.xaxis")
                    .font(.system(size: 48))
                    .foregroundStyle(.secondary)
            } else {
                Chart(slots) { slot in
                    BarMark(x: .value("Dagdeel", slot.part.name), y: .value("Minuten", slot.averageMinutes))
                        .foregroundStyle(.tint)
                        .cornerRadius(Theme.Radius.small / 2)
                }
                .chartYAxis(.hidden)
                .padding(Theme.Spacing.l)
                .blur(radius: 7)
            }
            Label("Uit jouw eigen blokken", systemImage: "lock.fill")
                .font(.footnote.weight(.semibold))
                .padding(.horizontal, Theme.Spacing.m)
                .padding(.vertical, Theme.Spacing.xs)
                .background(Theme.Colors.surface, in: Capsule())
        }
        .frame(maxWidth: .infinity, minHeight: height, maxHeight: height)
        .background(Theme.Colors.fill.opacity(0.5), in: RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous))
        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(L("Vervaagde grafiek uit je eigen blokken"))
    }
}

// MARK: - Presentatie

extension View {
    /// Toont de betaalmuur als `plus.paywall` gezet is. Eén keer, bovenaan de app.
    func plusPaywall(_ plus: PlusStore, store: AppStore) -> some View {
        sheet(item: Binding(get: { plus.paywall }, set: { plus.paywall = $0 })) { moment in
            PaywallView(moment: moment)
                .environmentObject(plus)
                .environmentObject(store)
                .tint(store.theme.color)
                .accentColor(store.theme.color)
        }
    }
}
