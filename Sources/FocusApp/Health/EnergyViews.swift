import SwiftUI

// Schermen en kaarten voor Energie uit Apple Health.
//
// HIG Privacy › Requesting permission: leg eerst uit waarom. Daarom staat de vraag in een eigen
// onboardingstap (met uitleg en "Nu niet") en anders op het resultaatscherm na een afgerond blok.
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
                                if let facts = EnergyFormat.facts(reading) {
                                    Text(facts)
                                        .font(Theme.Typography.caption)
                                        .foregroundStyle(.secondary)
                                }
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

/// Ring met de stappen van vandaag richting het wandeldoel. Een richtpunt, geen score: er hangt
/// geen XP of ranglijst aan. Symbool en tekst staan erbij, de kleur is niet de enige aanwijzing.
struct WalkRing: View {
    let steps: Int?
    var diameter: CGFloat = 88
    var lineWidth: CGFloat = 11

    var body: some View {
        let reached = EnergyCalculator.walkGoalReached(steps: steps)
        ZStack {
            Circle().stroke(Theme.Colors.fill, lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: EnergyCalculator.walkProgress(steps: steps))
                .stroke(Theme.Colors.mint, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Image(systemName: reached ? "checkmark" : "figure.walk")
                .font(.title3.weight(.semibold))
                .foregroundStyle(reached ? Theme.Colors.positive : Theme.Colors.secondaryText)
        }
        .frame(width: diameter, height: diameter)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: label))
    }

    private var label: String {
        let current = (steps ?? 0).formatted(.number.locale(AppLanguage.locale))
        let goal = EnergyCalculator.walkGoal.formatted(.number.locale(AppLanguage.locale))
        return L("\(current) van \(goal) stappen", comment: "Wandelring, bijv. 5.240 van 6.000 stappen")
    }
}

/// Na een afgerond blok: een wandelpauze voorstellen, met de stappen van vandaag. Alleen als Apple
/// Health gekoppeld is en er stappen zijn; anders verschijnt er niets. Geen XP, geen ranglijst.
struct WalkBreakCard: View {
    @EnvironmentObject private var energy: EnergyStore

    var body: some View {
        Group {
            if energy.isEnabled, energy.access == .requested, let steps = energy.reading?.steps, steps > 0 {
                Card(title: L("Wandelpauze")) {
                    HStack(spacing: Theme.Spacing.l) {
                        WalkRing(steps: steps, diameter: 72, lineWidth: 9)
                        VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                            Text(verbatim: headline(steps)).font(.headline)
                            Text(verbatim: detail(steps))
                                .font(Theme.Typography.secondary)
                                .foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 0)
                    }
                }
            }
        }
        .task { await energy.refresh() }
    }

    private func headline(_ steps: Int) -> String {
        EnergyCalculator.walkGoalReached(steps: steps)
            ? L("Wandeldoel gehaald")
            : L("Even de benen strekken?")
    }

    private func detail(_ steps: Int) -> String {
        let formatted = steps.formatted(.number.locale(AppLanguage.locale))
        if EnergyCalculator.walkGoalReached(steps: steps) {
            return L("Je zit vandaag al op \(formatted) stappen. Mooi bewogen!", comment: "Wandelpauze: doel gehaald")
        }
        let left = EnergyCalculator.stepsToWalkGoal(steps: steps).formatted(.number.locale(AppLanguage.locale))
        return L("Nog \(left) stappen tot je wandeldoel. Tien minuten wandelen is zo'n 1.000 stappen.", comment: "Wandelpauze: tip na een blok")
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
