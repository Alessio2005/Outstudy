import SwiftUI

struct StartSessionView: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var screenTime: ScreenTimeManager
    @EnvironmentObject private var energy: EnergyStore
    @Environment(\.dismiss) private var dismiss

    enum Mode: String, CaseIterable, Identifiable {
        case free = "Vrij"
        case pomodoro = "Pomodoro"
        var id: String { rawValue }
        var title: String { self == .free ? L("Vrij", comment: "Soort studieblok: zonder rondes") : L("Pomodoro") }
    }

    @State private var task = ""
    @State private var subject = ""
    @State private var mode: Mode = .free
    @State private var minutes = 25
    @State private var focusMinutes = 25
    @State private var breakMinutes = 5
    @State private var rounds = 4
    @State private var listID: UUID?
    @State private var strict = false
    /// Uitgeklapt als er al een vak of strikte modus staat, zodat niets verborgen blijft wat aan staat.
    @State private var showMoreOptions = false
    @State private var didPrefill = false
    /// Het vorige blok om meteen in te vullen (vanuit "Herhaal laatste blok" op Vandaag).
    private let prefill: LastBlock?
    /// Wanneer dit scherm openging, om de tijd tot de start te meten (doel: onder 10 seconden).
    @State private var openedAt = Date()
    /// Zonder vaste duur van buitenaf gebruikt een nieuw blok de duur uit de onboarding.
    private let usesPreferredLength: Bool
    @State private var appliedPreferredLength = false
    @State private var startError: String?

    /// Vaste duurkeuzes voor een vrij blok. Andere duur: met de stepper eronder.
    static let durationChips = [25, 45, 60, 90]

    /// `subject` en `minutes` vullen het formulier alvast in (bijv. vanuit de tentamenkaart op Vandaag).
    init(subject: String = "", minutes: Int? = nil, prefill: LastBlock? = nil) {
        self.prefill = prefill
        _subject = State(initialValue: subject)
        usesPreferredLength = minutes == nil
        if let minutes { _minutes = State(initialValue: min(max(minutes, 15), 180)) }
    }

    private var plan: SessionPlan {
        mode == .free ? .single(minutes) : SessionPlan(focusMinutes: focusMinutes, breakMinutes: breakMinutes, rounds: rounds)
    }

    private var selectedList: BlockList? {
        store.lists.first { $0.id == listID } ?? store.lists.first
    }

    /// Een studieblok belooft dat apps op slot gaan en levert daarvoor beloningen op.
    /// Daarom kan het alleen starten als iOS echt kan blokkeren: Schermtijd-toestemming
    /// is gegeven en de gekozen lijst bevat apps, categorieën of websites.
    private var blockingReady: Bool {
        screenTime.isAuthorized && (selectedList?.hasSelection ?? false)
    }

    private var canStart: Bool {
        !task.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && selectedList != nil && blockingReady
    }

    var body: some View {
        NavigationStack {
            Form {
                if store.suggestsBreak {
                    // Een voorstel, geen blokkade: je kunt gewoon starten.
                    Section {
                        Label {
                            VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                                Text("Tijd voor een echte pauze").font(.subheadline.weight(.semibold))
                                Text("Je studeert al 3 uur bijna aan één stuk. Even lopen, eten of naar buiten helpt je volgende blok.")
                                    .font(.footnote).foregroundStyle(.secondary)
                            }
                        } icon: {
                            Image(systemName: "figure.walk")
                        }
                        .accessibilityElement(children: .combine)
                    }
                }

                if let last = store.prefs.lastBlock {
                    Section {
                        Button { repeatLast(last) } label: {
                            Label {
                                VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                                    Text("Herhaal laatste blok").font(.body.weight(.semibold))
                                    Text(last.summary)
                                        .font(.footnote).foregroundStyle(.secondary)
                                        .lineLimit(2)
                                }
                            } icon: {
                                Image(systemName: "arrow.counterclockwise")
                            }
                        }
                        .foregroundStyle(.primary)
                        .accessibilityHint(Text("Vult taak, vak, duur en blokkeerlijst in zoals de vorige keer."))
                    }
                }

                Section {
                    TextField("Bijv. hoofdstuk 3 samenvatten", text: $task, axis: .vertical)
                        .limitText($task, to: InputLimits.task)
                } header: {
                    Text("Wat ga je doen?")
                } footer: {
                    Text("Eén concrete taak werkt beter dan \"studeren\".")
                }

                Section {
                    Picker("Soort", selection: $mode) {
                        ForEach(Mode.allCases) { Text($0.title).tag($0) }
                    }
                    .pickerStyle(.segmented)

                    switch mode {
                    case .free:
                        // Standaard segmented control (HIG Segmented controls): vaste keuzes met één tik.
                        // Een andere duur via de stepper; dan is geen segment gekozen.
                        Picker("Duur", selection: Binding<Int?>(get: { minutes }, set: { if let m = $0 { minutes = m } })) {
                            ForEach(Self.durationChips, id: \.self) { m in
                                Text(L("\(m) min", comment: "Duur van een blok")).tag(Optional(m))
                            }
                        }
                        .pickerStyle(.segmented)
                        .listRowSeparator(.hidden)
                        Stepper(value: $minutes, in: 15...180, step: 5) {
                            Text("\(minutes) minuten")
                        }
                        // Optionele tip uit je slaap van vannacht. Verandert nooit zelf iets: jij tikt, jij kiest.
                        if energy.showsCard, let tip = energy.reading?.suggestedBlockMinutes, tip != minutes {
                            Button {
                                Haptics.selection()
                                minutes = tip
                            } label: {
                                Label(L("Tip uit je slaap: \(tip) min", comment: "Knop die de bloklengte op de tip zet"), systemImage: "lightbulb")
                            }
                            .font(.subheadline)
                        }
                    case .pomodoro:
                        Stepper(value: $focusMinutes, in: 15...60, step: 5) { Text("Focus: \(focusMinutes) min") }
                        Stepper(value: $breakMinutes, in: 3...20) { Text("Pauze: \(breakMinutes) min") }
                        Stepper(value: $rounds, in: 2...8) { Text("Rondes: \(rounds)") }
                        Text("Totaal \(formatMinutes(plan.totalMinutes)), waarvan \(plan.plannedFocusMinutes) min focus.")
                            .font(.footnote).foregroundStyle(.secondary)
                    }
                } header: {
                    Text("Hoe lang?")
                } footer: {
                    if mode == .free {
                        Text("Vrij: één blok zonder pauzes, zo lang als jij kiest.")
                    } else {
                        Text("Pomodoro: korte focusrondes met een pauze ertussen. Je apps gaan in de pauze vanzelf open en daarna weer dicht.")
                    }
                }

                Section {
                    Picker("Blokkeerlijst", selection: Binding(
                        get: { selectedList?.id },
                        set: { listID = $0 }
                    )) {
                        ForEach(store.lists) { list in
                            Text(list.name).tag(Optional(list.id))
                        }
                    }
                    if let list = selectedList {
                        Text(list.summary).font(.footnote).foregroundStyle(.secondary)
                        if !list.hasSelection {
                            Label("Deze lijst is nog leeg. Kies apps via Profiel > Blokkeren; zonder apps kan het blok niet starten.",
                                  systemImage: "exclamationmark.triangle")
                                .font(.footnote).foregroundStyle(Theme.Colors.warning)
                        }
                    }
                } header: {
                    Text("Wat gaat op slot?")
                } footer: {
                    Text("Bellen en berichten van iOS zelf blijven altijd werken.")
                }

                Section {
                    DisclosureGroup(isExpanded: $showMoreOptions) {
                        TextField("Vak, bijv. Statistiek", text: $subject)
                            .limitText($subject, to: InputLimits.subject)
                        if !store.recentSubjects.isEmpty {
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack {
                                    ForEach(store.recentSubjects, id: \.self) { s in
                                        Button(s) { subject = InputLimits.clamp(s, to: InputLimits.subject) }
                                            .buttonStyle(.bordered)
                                            .controlSize(.small)
                                    }
                                }
                            }
                        }
                        Toggle("Strikte modus", isOn: $strict)
                            .monochromeToggles()
                        Text("Strikt: stoppen kost 30 seconden wachten en een zin overtypen. Pauzetegoed is uit en geblokkeerde apps kun je niet verwijderen.")
                            .font(.footnote).foregroundStyle(.secondary)
                    } label: {
                        Text("Meer opties")
                    }
                } footer: {
                    Text("Vak en strikte modus. Je hoeft hier niets in te vullen om te starten.")
                }

                // Het blok kon niet starten: zeg waarom, in plaats van het scherm stil te sluiten.
                if let error = startError {
                    Section {
                        Label(error, systemImage: "exclamationmark.triangle")
                            .font(.footnote)
                            .foregroundStyle(Theme.Colors.critical)
                    }
                }

                if !screenTime.isAuthorized {
                    Section {
                        Label("Schermtijd-toestemming nodig", systemImage: "lock.shield")
                            .font(.headline)
                            .foregroundStyle(.primary)
                        Text("Zonder deze toestemming kan iOS geen apps op slot zetten. Een studieblok start pas als Outstudy echt kan blokkeren.")
                            .font(.footnote).foregroundStyle(.secondary)
                        Button("Toestemming geven") { Task { await screenTime.requestAuthorization() } }
                        if let error = screenTime.lastError {
                            Text(error).font(.footnote).foregroundStyle(Theme.Colors.critical)
                        }
                    }
                }
            }
            .onAppear {
                guard !didPrefill else { return }
                didPrefill = true
                if let prefill { apply(prefill) }
            }
            .navigationTitle(L("Nieuw studieblok"))
            .navigationBarTitleDisplayMode(.inline)
            .onAppear {
                guard usesPreferredLength, !appliedPreferredLength else { return }
                appliedPreferredLength = true
                // Je allereerste blok is zo kort als je onboarding voorstelde (15 minuten als beginnen lastig is).
                let preferred = store.sessions.isEmpty ? store.prefs.firstBlockMinutes : store.prefs.defaultBlockMinutes
                minutes = min(max(preferred, 15), 180)
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annuleer") { dismiss() }
                }
            }
            // Eén hoofdactie onderaan in inkt, binnen duimbereik (HIG Buttons › Style). Niet in de
            // toolbar als bevestigingsknop: op iOS 26 wordt die een getint glasvlak met wit label,
            // en met een bijna witte inkttint in donker is dat onleesbaar.
            .floatingBottomBar {
                Button(action: startSession) {
                    PrimaryButtonLabel(L("Start studieblok"), systemImage: "play.fill")
                }
                .primaryButtonStyle()
                .disabled(!canStart)
                .padding(.horizontal, Theme.Spacing.screen)
                .padding(.bottom, Theme.Spacing.s)
                .frame(maxWidth: 600)
            }
        }
    }

    private func startSession() {
        guard let list = selectedList else { return }
        store.lastError = nil
        store.start(task: task, subject: subject, plan: plan, list: list, strict: strict,
                    secondsToStart: Int(Date().timeIntervalSince(openedAt)))
        // Alleen sluiten als het blok echt loopt; anders blijf je hier en staat uitgelegd wat er mist.
        guard store.active != nil else {
            startError = store.lastError
            Haptics.warning()
            return
        }
        AppStore.requestNotificationPermission()
        Haptics.success()
        dismiss()
    }

    /// Vult alles in zoals het vorige blok. Starten blijft een bewuste tik op de hoofdknop.
    private func repeatLast(_ last: LastBlock) {
        Haptics.selection()
        apply(last)
    }

    private func apply(_ last: LastBlock) {
        task = last.task
        subject = last.subject
        strict = last.strict
        if !last.subject.isEmpty || last.strict { showMoreOptions = true }
        if store.lists.contains(where: { $0.id == last.listID }) { listID = last.listID }
        if last.plan.isPomodoro {
            mode = .pomodoro
            focusMinutes = last.plan.focusMinutes
            breakMinutes = last.plan.breakMinutes
            rounds = last.plan.rounds
        } else {
            mode = .free
            minutes = last.plan.focusMinutes
        }
    }
}
