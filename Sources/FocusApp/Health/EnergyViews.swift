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
    @EnvironmentObject private var store: AppStore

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
                                if let facts = EnergyFormat.facts(reading) {
                                    Text(facts)
                                        .font(Theme.Typography.caption)
                                        .foregroundStyle(.secondary)
                                }
                                WalkGoalView(steps: reading.steps, goal: store.prefs.stepGoal)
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

/// Wandeldoel op de energiekaart: je stappen van vandaag tegenover het doel uit de onboarding, met
/// een vriendelijke wandelpauze-tip. Alleen met stappen uit Apple Health en een gekozen doel; nooit
/// een oordeel (`WalkGoal` kijkt alleen naar vandaag) en de stappen blijven in het geheugen.
struct WalkGoalView: View {
    let steps: Int?
    let goal: Int?

    var body: some View {
        if let steps, let goal, let progress = WalkGoal.progress(steps: steps, goal: goal) {
            VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                ProgressView(value: progress)
                    .tint(WalkGoal.isReached(steps: steps, goal: goal) ? Theme.Colors.positive : Theme.Colors.accent)
                    .accessibilityHidden(true)
                Text(WalkGoal.message(steps: steps, goal: goal))
                    .font(Theme.Typography.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(.top, Theme.Spacing.xs)
        }
    }
}

/// Pure logica voor het wandeldoel, zodat het getest kan worden.
enum WalkGoal {
    /// Voortgang van 0 tot 1; nil zonder geldig doel.
    static func progress(steps: Int, goal: Int) -> Double? {
        guard goal > 0 else { return nil }
        return min(1, max(0, Double(steps) / Double(goal)))
    }

    static func isReached(steps: Int, goal: Int) -> Bool { goal > 0 && steps >= goal }

    /// Aantal wandelpauzes van 10 minuten dat nodig is voor de rest van het doel (minimaal 1).
    static func breaksLeft(steps: Int, goal: Int) -> Int {
        let left = max(0, goal - steps)
        return max(1, Int((Double(left) / Double(StepHabit.stepsPerWalkBreak)).rounded(.up)))
    }

    static func message(steps: Int, goal: Int) -> String {
        let number = { (n: Int) in n.formatted(.number.locale(AppLanguage.locale)) }
        if isReached(steps: steps, goal: goal) {
            return L("Wandeldoel gehaald: \(number(steps)) van \(number(goal)) stappen. Mooi gedaan.",
                     comment: "Wandeldoel bereikt, bijv. 6.200 van 6.000 stappen")
        }
        if breaksLeft(steps: steps, goal: goal) <= 1 {
            return L("\(number(steps)) van \(number(goal)) stappen. Eén wandelpauze van 10 minuten en je bent er.",
                     comment: "Wandeldoel bijna bereikt")
        }
        return L("\(number(steps)) van \(number(goal)) stappen. Loop in je pauze 10 minuten, dat zijn zo'n 1.000 stappen.",
                 comment: "Wandeldoel nog niet bereikt, tip voor een wandelpauze")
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
                Text(L("Zie op Vandaag hoe uitgerust je bent en welke bloklengte daarbij past. Outstudy leest alleen je slaap en stappen, schrijft niets naar Apple Health en houdt alles op je iPhone. iOS laat je zelf kiezen wat je deelt."))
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
            if let reading = energy.reading, energy.isEnabled, energy.access == .requested {
                EnergyDashboardSection(reading: reading)
            }

            Section {
                Toggle(L("Energie op Vandaag"), isOn: Binding(
                    get: { energy.isEnabled },
                    set: { value in Task { await energy.setEnabled(value) } }
                ))
            } footer: {
                VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                    Text(L("Zo gaat Outstudy met je gegevens om"))
                        .fontWeight(.semibold)
                    Label(L("Leest alleen je slaap en stappen, en schrijft niets naar Apple Health."), systemImage: "eye")
                    Label(L("Blijft op je iPhone: niet naar de server, vrienden of iCloud."), systemImage: "iphone")
                    Label(L("Telt niet mee voor XP, munten of de ranglijst."), systemImage: "xmark.circle")
                }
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

/// Bovenaan Meer > Energie: wat Outstudy van vandaag ziet, in gewone woorden, met een optionele tip.
struct EnergyDashboardSection: View {
    let reading: EnergyReading

    var body: some View {
        Section {
            if let level = reading.level {
                Label {
                    VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                        Text(level.word).font(.headline)
                        Text(level.hint).font(Theme.Typography.secondary).foregroundStyle(.secondary)
                    }
                } icon: {
                    Image(systemName: level.systemImage)
                }
                .accessibilityElement(children: .combine)
            } else {
                Text(L("Nog geen slaap van afgelopen nacht in Apple Health."))
                    .font(Theme.Typography.secondary)
                    .foregroundStyle(.secondary)
            }
            if let minutes = reading.sleepMinutes {
                LabeledContent(L("Slaap afgelopen nacht"), value: EnergyFormat.duration(minutes: minutes))
            }
            if let steps = reading.steps, let band = reading.stepsBand {
                LabeledContent {
                    Text(verbatim: "\(steps.formatted(.number.locale(AppLanguage.locale))) · \(band.word)") // l10n-ok: getal en vertaald woord
                } label: {
                    Text(L("Stappen vandaag"))
                }
            }
            if let minutes = reading.suggestedBlockMinutes {
                Label(EnergyFormat.suggestion(minutes: minutes), systemImage: "lightbulb")
                    .font(Theme.Typography.secondary)
            }
        } header: {
            Text(L("Vandaag", comment: "Kop boven je energie van vandaag"))
        }
    }
}

enum EnergyFormat {
    /// "7 u 40 min · 5.240 stappen" voor onder het energiewoord, of nil zonder gegevens.
    static func facts(_ reading: EnergyReading) -> String? {
        var parts: [String] = []
        if let minutes = reading.sleepMinutes { parts.append(duration(minutes: minutes)) }
        if let steps = reading.steps, steps > 0 {
            parts.append(L("\(steps.formatted(.number.locale(AppLanguage.locale))) stappen", comment: "Stappen vandaag, bijv. 5.240 stappen"))
        }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    /// Optionele tip bij de bloklengte. Een voorstel, geen regel.
    static func suggestion(minutes: Int) -> String {
        L("Probeer vandaag een blok van \(minutes) minuten.", comment: "Tip voor de bloklengte, op basis van slaap")
    }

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
