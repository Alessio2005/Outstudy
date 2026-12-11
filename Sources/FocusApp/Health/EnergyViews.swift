import SwiftUI

// Schermen en kaarten voor Energie uit Apple Health.
//
// HIG Privacy › Requesting permission: vraag pas als iemand de functie wil gebruiken. Daarom staat
// de vraag op het resultaatscherm na een afgerond blok, en nooit bij het starten of in de onboarding.
// De kaart heeft één knop die het systeemscherm van Apple Health opent, met een titel die niet op
// "Sta toe" lijkt (HIG Privacy › Pre-alert screens). Niet koppelen kan gewoon met "Klaar".

/// Kaart op Vandaag: één woord en een vriendelijk advies. Tikken toont wat Outstudy leest.
struct EnergyCard: View {
    @EnvironmentObject private var energy: EnergyStore

    var body: some View {
        if energy.showsCard, let reading = energy.reading {
            NavigationLink { EnergySettingsView() } label: {
                Card {
                    HStack(spacing: Theme.Spacing.l) {
                        Image(systemName: reading.level?.systemImage ?? "bed.double")
                            .font(.title2)
                            .foregroundStyle(.secondary)
                            .frame(width: 32)
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                            Text("Energie")
                                .font(Theme.Typography.caption)
                                .foregroundStyle(.secondary)
                            if let level = reading.level {
                                Text(level.word).font(.headline)
                                Text(level.hint)
                                    .font(Theme.Typography.secondary)
                                    .foregroundStyle(.secondary)
                            } else {
                                // Geen slaap van vannacht: neutraal, geen fout of verwijt.
                                Text(L("Nog geen slaap van afgelopen nacht in Apple Health."))
                                    .font(Theme.Typography.secondary)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        Spacer(minLength: 0)
                        Image(systemName: "chevron.right")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(.tertiary)
                            .accessibilityHidden(true)
                    }
                }
                .accessibilityElement(children: .combine)
                .accessibilityHint(L("Toont wat Outstudy uit Apple Health leest"))
            }
            .buttonStyle(.plain)
        }
    }
}

/// Op het resultaatscherm, na een afgerond blok: het aanbod om Apple Health te koppelen.
struct HealthConnectCard: View {
    @EnvironmentObject private var energy: EnergyStore
    @State private var connecting = false
    @State private var done = false

    var body: some View {
        Card(title: L("Energie uit Apple Health")) {
            if done {
                Label(L("Klaar. Als er slaapgegevens zijn, zie je je energie op Vandaag."), systemImage: "checkmark")
                    .font(Theme.Typography.secondary)
            } else {
                Text(L("Zie elke dag op Vandaag hoe uitgerust je bent, op basis van je slaap. Outstudy leest alleen slaap en stappen, en alles blijft op je iPhone."))
                    .font(Theme.Typography.secondary)
                    .foregroundStyle(.secondary)
                Button {
                    Haptics.tap()
                    connecting = true
                    Task {
                        await energy.connect()
                        connecting = false
                        done = true
                    }
                } label: {
                    Label(L("Apple Health koppelen"), systemImage: "bed.double")
                        .frame(minHeight: Theme.Size.minTapTarget)
                }
                .buttonStyle(.bordered)
                .buttonBorderShape(.capsule)
                .disabled(connecting)
                Text(L("Wijzigen of uitzetten kan altijd in Meer > Energie."))
                    .font(Theme.Typography.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

/// Meer > Energie: aan/uit, status van Apple Health en precies wat Outstudy nu ziet.
struct EnergySettingsView: View {
    @EnvironmentObject private var energy: EnergyStore

    var body: some View {
        Form {
            Section {
                Toggle(L("Energie op Vandaag"), isOn: Binding(
                    get: { energy.isEnabled },
                    set: { value in Task { await energy.setEnabled(value) } }
                ))
            } footer: {
                Text(L("Outstudy leest je slaap en stappen uit Apple Health en toont één woord: uitgerust, normaal of kort geslapen. Energie telt nooit mee voor XP, de ranglijst of vrienden."))
            }

            Section {
                LabeledContent {
                    Text(statusText)
                } label: {
                    Text(verbatim: "Apple Health")
                }
                if energy.access == .notConnected && energy.isEnabled {
                    Button(L("Apple Health koppelen")) {
                        Task { await energy.connect() }
                    }
                }
            } footer: {
                if energy.access != .unavailable {
                    Text(L("Welke gegevens je deelt, wijzig je in Instellingen > Privacy en beveiliging > Gezondheid > Outstudy."))
                }
            }

            if energy.isEnabled && energy.access == .requested {
                Section {
                    LabeledContent(L("Slaap afgelopen nacht"), value: sleepText)
                    LabeledContent(L("Stappen vandaag"), value: stepsText)
                } header: {
                    Text(L("Wat Outstudy nu ziet"))
                } footer: {
                    Text(L("Deze gegevens blijven op je iPhone. Outstudy bewaart ze niet en stuurt ze nergens heen: niet naar de server, niet naar vrienden en niet naar iCloud."))
                }
            }

            Section {
                Text(L("Outstudy is geen medisch hulpmiddel en geeft geen medisch advies."))
                    .font(Theme.Typography.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .navigationTitle(L("Energie"))
        .navigationBarTitleDisplayMode(.inline)
        .task { await energy.refresh() }
    }

    private var statusText: String {
        switch energy.access {
        case .unavailable: return L("Niet beschikbaar op dit toestel")
        case .notConnected: return L("Niet gekoppeld")
        case .requested: return L("Toegang gevraagd")
        }
    }

    private var sleepText: String {
        guard let minutes = energy.reading?.sleepMinutes else { return L("Geen gegevens") }
        return EnergyFormat.duration(minutes: minutes)
    }

    private var stepsText: String {
        guard let steps = energy.reading?.steps else { return L("Geen gegevens") }
        return steps.formatted(.number.locale(AppLanguage.locale))
    }
}

enum EnergyFormat {
    /// "7 u 40 min" in de gekozen taal.
    static func duration(minutes: Int) -> String {
        let formatter = DateComponentsFormatter()
        var calendar = Calendar.current
        calendar.locale = AppLanguage.locale
        formatter.calendar = calendar
        formatter.allowedUnits = [.hour, .minute]
        formatter.unitsStyle = .abbreviated
        return formatter.string(from: TimeInterval(minutes * 60)) ?? "\(minutes) min" // l10n-ok: alleen als opmaak faalt
    }
}
