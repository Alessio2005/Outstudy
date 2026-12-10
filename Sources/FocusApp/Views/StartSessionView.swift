import SwiftUI

struct StartSessionView: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var screenTime: ScreenTimeManager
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
    @State private var minutes = 45
    @State private var focusMinutes = 25
    @State private var breakMinutes = 5
    @State private var rounds = 4
    @State private var listID: UUID?
    @State private var strict = false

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
                Section {
                    TextField("Bijv. hoofdstuk 3 samenvatten", text: $task, axis: .vertical)
                        .limitText($task, to: InputLimits.task)
                } header: {
                    Text("Wat ga je doen?")
                } footer: {
                    Text("Eén concrete taak werkt beter dan \"studeren\".")
                }

                Section("Vak (optioneel)") {
                    TextField("Bijv. Statistiek", text: $subject)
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
                }

                Section("Soort blok") {
                    Picker("Soort", selection: $mode) {
                        ForEach(Mode.allCases) { Text($0.title).tag($0) }
                    }
                    .pickerStyle(.segmented)

                    switch mode {
                    case .free:
                        Stepper(value: $minutes, in: 15...180, step: 5) {
                            Text("\(minutes) minuten")
                        }
                    case .pomodoro:
                        Stepper(value: $focusMinutes, in: 15...60, step: 5) { Text("Focus: \(focusMinutes) min") }
                        Stepper(value: $breakMinutes, in: 3...20) { Text("Pauze: \(breakMinutes) min") }
                        Stepper(value: $rounds, in: 2...8) { Text("Rondes: \(rounds)") }
                        Text("Totaal \(formatMinutes(plan.totalMinutes)), waarvan \(plan.plannedFocusMinutes) min focus.")
                            .font(.footnote).foregroundStyle(.secondary)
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
                            Label("Deze lijst is nog leeg. Kies apps via het tabblad Blokkeren; zonder apps kan het blok niet starten.",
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
                    Toggle("Strikte modus", isOn: $strict)
                        .monochromeToggles()
                } footer: {
                    Text("Stoppen kost 30 seconden wachten en een zin overtypen. Pauzetegoed is uit en geblokkeerde apps kun je niet verwijderen.")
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
            .navigationTitle(L("Nieuw studieblok"))
            .navigationBarTitleDisplayMode(.inline)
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
        AppStore.requestNotificationPermission()
        Haptics.success()
        store.start(task: task, subject: subject, plan: plan, list: list, strict: strict)
        dismiss()
    }
}
