import StoreKit
import SwiftUI

/// Meer > Outstudy Plus: status, verlengdatum, beheren (systeemscherm van Apple), herstellen en
/// de ingang naar Tentamens en doelen. HIG Apple In-App Purchase: "Include a sign-up opportunity
/// in your app's settings" en "Provide summaries of the customer's subscriptions".
struct PlusMoreSection: View {
    @EnvironmentObject private var plus: PlusStore
    @State private var manage = false

    private var planName: String {
        guard let id = plus.activeTransaction?.productID else { return L("Actief") }
        return PlusConfig.variants.contains { $0.yearlyProductID == id }
            ? L("Jaar", comment: "Abonnementsoptie") : L("Maand", comment: "Abonnementsoptie")
    }

    private var renewalText: String? {
        if let trialEnd = plus.trialEndDate {
            return plus.willAutoRenew
                ? L("Gratis tot \(PaywallText.date(trialEnd)), daarna verlengt het vanzelf.")
                : L("Gratis tot \(PaywallText.date(trialEnd)). Je hebt opgezegd; er wordt niets afgeschreven.")
        }
        // Verlopen datum (respijtperiode: Apple probeert de betaling nog) laten we weg i.p.v. "verlengt op" in het verleden.
        guard let end = plus.activeTransaction?.expirationDate, end > Date() else { return nil }
        return plus.willAutoRenew
            ? L("Verlengt op \(PaywallText.date(end)).")
            : L("Loopt af op \(PaywallText.date(end)). Je hebt opgezegd.")
    }

    var body: some View {
        Section {
            if plus.isPlus {
                LabeledContent("Outstudy Plus", value: planName)
                if let renewalText {
                    Text(renewalText).font(.subheadline).foregroundStyle(.secondary)
                }
                Button("Abonnement beheren") { manage = true }
            } else {
                Button { plus.offer(.settings) } label: {
                    Label("Bekijk Outstudy Plus", systemImage: "sparkles")
                }
            }
            NavigationLink { ExamsView() } label: {
                Label("Tentamens en doelen", systemImage: "calendar.badge.clock")
            }
            Button("Herstel aankopen") { Task { await plus.restore() } }
        } header: {
            Text("Outstudy Plus")
        } footer: {
            Text("Blokkeren, blokkeerlijsten en vaste studietijden blijven altijd gratis. Opzeggen gaat via je Apple-account.")
        }
        .manageSubscriptionsSheet(isPresented: $manage)
        .onChange(of: manage) { open in
            if !open { Task { await plus.refreshEntitlements() } }
        }
        .alert(plus.message ?? "", isPresented: Binding(
            get: { plus.message != nil && plus.paywall == nil },
            set: { if !$0 { plus.message = nil } }
        )) {
            Button("OK", role: .cancel) {}
        }
    }
}
