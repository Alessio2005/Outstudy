import SwiftUI

struct ActiveSessionView: View {
    @EnvironmentObject private var store: AppStore
    @State private var noteText = ""
    @State private var confirmStop = false
    @State private var showStrictStop = false
    @ScaledMetric(relativeTo: .largeTitle) private var timerSize: CGFloat = 64

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            if let session = store.active {
                content(session, now: context.date)
                    .onChange(of: session.phase(at: context.date).finished) { finished in
                        if finished {
                            Haptics.success()
                            store.finish(completed: true)
                        }
                    }
                    // Live Activity bijwerken bij een nieuwe ronde, pauze of poging (niet elke seconde).
                    .onChange(of: liveActivityKey(session, now: context.date)) { _ in
                        store.publishWidgets()
                    }
            }
        }
        .background(Theme.Colors.background.ignoresSafeArea())
        .confirmationDialog("Studieblok stoppen?", isPresented: $confirmStop, titleVisibility: .visible) {
            Button("Blok stoppen", role: .destructive) { store.finish(completed: false) }
            Button("Doorgaan", role: .cancel) {}
        } message: {
            Text("Je gefocuste minuten tellen mee voor XP en je weekdoel. Pauzetegoed krijg je alleen als je het blok afmaakt.")
        }
        .sheet(isPresented: $showStrictStop) {
            StrictStopView { store.finish(completed: false) }
        }
    }

    private func liveActivityKey(_ session: ActiveSession, now: Date) -> String {
        let phase = session.phase(at: now)
        return "\(phase.isFocus)-\(phase.round)-\(store.attempts)-\(now < session.unlockedUntil)" // l10n-ok
    }

    @ViewBuilder
    private func content(_ session: ActiveSession, now: Date) -> some View {
        let phase = session.phase(at: now)
        let unlocked = now < session.unlockedUntil
        let phaseLength = TimeInterval((phase.isFocus ? session.plan.focusMinutes : session.plan.breakMinutes) * 60)

        ScrollView {
            VStack(spacing: Theme.Spacing.l) {
                VStack(spacing: Theme.Spacing.xs) {
                    Text(phase.isFocus ? L("Focus") : L("Pauze"))
                        .font(.title3.weight(.semibold))
                    if session.plan.isPomodoro {
                        Text("Ronde \(phase.round) van \(session.plan.rounds)")
                            .font(.subheadline).foregroundStyle(.secondary)
                    }
                }
                .accessibilityElement(children: .combine)
                .padding(.top, Theme.Spacing.xl)

                ZStack {
                    ProgressRing(progress: phaseLength > 0 ? 1 - phase.remaining / phaseLength : 1, lineWidth: 8)
                    VStack(spacing: Theme.Spacing.xs) {
                        Text(formatClock(phase.remaining))
                            .font(.system(size: timerSize, weight: .light))
                            .monospacedDigit()
                            .lineLimit(1)
                            .minimumScaleFactor(0.5)
                        Text("Klaar om \(session.endsAt.appFormatted(date: .omitted, time: .shortened))")
                            .font(.subheadline).foregroundStyle(.secondary)
                    }
                    .padding(Theme.Spacing.xl)
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel("Nog \(formatClock(phase.remaining)), klaar om \(session.endsAt.appFormatted(date: .omitted, time: .shortened))")
                }
                .frame(width: 280, height: 280)
                .padding(.bottom, Theme.Spacing.s)

                // Eerlijk tijdens het blok: lukte iets niet (bijv. de bewaking op de achtergrond), dan staat het hier.
                if let error = store.lastError {
                    Card {
                        Label(error, systemImage: "exclamationmark.triangle")
                            .font(.subheadline)
                            .foregroundStyle(Theme.Colors.warning)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }

                Card {
                    infoRow(session.task, systemImage: "checklist", primary: true)
                    if !session.subject.isEmpty {
                        infoRow(session.subject, systemImage: "book.closed")
                    }
                    infoRow(L("Op slot: \(session.listName)", comment: "Welke blokkeerlijst actief is"), systemImage: "lock")
                    if session.strict {
                        infoRow(L("Strikte modus"), systemImage: "lock.shield")
                    }
                    let attempts = store.attempts
                    if attempts > 0 {
                        Label(L("\(attempts) keer een geblokkeerde app geprobeerd"),
                              systemImage: "hand.raised")
                            .font(.subheadline).foregroundStyle(Theme.Colors.warning)
                    }
                    if LiveActivityController.isAvailable {
                        Toggle(isOn: Binding(
                            get: { WidgetBridge.liveActivityEnabled },
                            set: { store.setLiveActivityEnabled($0) }
                        )) {
                            Label(L("Toon op toegangsscherm"), systemImage: "lock.rectangle.on.rectangle")
                                .font(.subheadline)
                        }
                        .accessibilityHint(L("Timer op het toegangsscherm en in het Dynamic Island", comment: "Uitleg bij schakelaar Live Activity"))
                    }
                }

                if unlocked {
                    Card {
                        Label("Apps vrij tot \(session.unlockedUntil.appFormatted(date: .omitted, time: .shortened))",
                              systemImage: "cup.and.saucer")
                            .font(.subheadline)
                    }
                } else if phase.isFocus && !session.strict && store.profile.pauseBank >= 5 {
                    Card(title: L("Pauzetegoed")) {
                        Text("Je hebt \(store.profile.pauseBank) minuten. Gebruik het om je apps even vrij te geven.")
                            .font(.subheadline).foregroundStyle(.secondary)
                        HStack(spacing: Theme.Spacing.s) {
                            ForEach([5, 10], id: \.self) { minutes in
                                if store.profile.pauseBank >= minutes {
                                    Button("\(minutes) min") {
                                        Haptics.tap()
                                        store.usePause(minutes: minutes)
                                    }
                                    .buttonStyle(.bordered)
                                    .buttonBorderShape(.capsule)
                                }
                            }
                        }
                    }
                }

                Card(title: L("Parkeerlijst")) {
                    Text("Schiet je iets te binnen? Parkeer het hier en ga door.")
                        .font(.subheadline).foregroundStyle(.secondary)
                    HStack(spacing: Theme.Spacing.s) {
                        TextField("Bijv. mail docent over deadline", text: $noteText)
                            .textFieldStyle(.plain)
                            .padding(.horizontal, Theme.Spacing.m)
                            .frame(minHeight: Theme.Size.minTapTarget)
                            .background(Theme.Colors.fill, in: RoundedRectangle(cornerRadius: Theme.Radius.control, style: .continuous))
                            .limitText($noteText, to: InputLimits.note)
                            .submitLabel(.done)
                            .onSubmit(park)
                        Button(action: park) {
                            Image(systemName: "plus")
                                .font(.body.weight(.semibold))
                                .frame(width: Theme.Size.minTapTarget, height: Theme.Size.minTapTarget)
                        }
                        .buttonStyle(.borderless)
                        .accessibilityLabel("Parkeer")
                        .disabled(noteText.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                    ForEach(store.notes(for: session)) { note in
                        Label(note.text, systemImage: "tray.and.arrow.down")
                            .font(.subheadline)
                            .padding(.top, Theme.Spacing.xxs)
                    }
                }
            }
            .padding(.horizontal, Theme.Spacing.screen)
            .padding(.bottom, Theme.Spacing.l)
            .frame(maxWidth: 600)
            .frame(maxWidth: .infinity)
        }
        .floatingBottomBar {
            stopControl(session)
        }
    }

    /// Zwevende bediening onderaan: de enige eigen Liquid Glass-laag op dit scherm (HIG Liquid
    /// Glass › Where the material belongs). Neutraal, want de knop zelf vernietigt niets: pas de
    /// bevestiging erna is destructief en daar staat het systeemrood (HIG Buttons › Role).
    private func stopControl(_ session: ActiveSession) -> some View {
        Button {
            Haptics.warning()
            if session.strict { showStrictStop = true } else { confirmStop = true }
        } label: {
            Label("Stop blok", systemImage: "stop.fill")
                .font(.body.weight(.semibold))
                .foregroundStyle(.primary)
                .padding(.horizontal, Theme.Spacing.xl)
                .frame(minHeight: Theme.Size.primaryButtonHeight)
                .contentShape(Capsule())
                .glassSurface(in: Capsule(), interactive: true)
        }
        .buttonStyle(.plain)
        .padding(.bottom, Theme.Spacing.s)
    }

    private func infoRow(_ text: String, systemImage: String, primary: Bool = false) -> some View {
        Label {
            Text(text)
        } icon: {
            Image(systemName: systemImage).foregroundStyle(.secondary)
        }
        .font(primary ? .headline : .subheadline)
        .foregroundStyle(primary ? .primary : .secondary)
    }

    private func park() {
        store.park(noteText)
        noteText = ""
    }
}

/// Strikte modus: 30 seconden wachten en een zin overtypen voordat je kunt stoppen.
struct StrictStopView: View {
    let onStop: () -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var startedAt = Date()
    @State private var typed = ""

    static var sentence: String { L("Ik stop bewust met mijn studieblok", comment: "Zin die je moet overtypen om te stoppen") }

    var body: some View {
        NavigationStack {
            TimelineView(.periodic(from: .now, by: 1)) { context in
                let left = max(0, 30 - Int(context.date.timeIntervalSince(startedAt)))
                Form {
                    Section {
                        Text("Weet je het zeker? Wacht even en typ de zin hieronder over.")
                    }
                    Section("Typ over: \"\(Self.sentence)\"") {
                        TextField(Self.sentence, text: $typed)
                            .autocorrectionDisabled()
                            .textInputAutocapitalization(.never)
                    }
                    Section {
                        Button("Blok stoppen", role: .destructive) {
                            dismiss()
                            onStop()
                        }
                        .disabled(left > 0 || typed.trimmingCharacters(in: .whitespaces).lowercased() != Self.sentence.lowercased())
                    } footer: {
                        if left > 0 { Text("Nog \(left) seconden wachten.") }
                    }
                }
            }
            .navigationTitle(L("Stoppen"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Doorgaan met studeren") { dismiss() }
                }
            }
        }
    }
}

/// Het seizoen in het klein op het resultaatscherm; het vakje van vandaag kleurt in.
private struct SeasonMapCompact: View {
    @EnvironmentObject private var store: AppStore

    var body: some View {
        Card(title: store.currentSeason.displayName) {
            SeasonMapView(data: store.seasonMap,
                          style: .mosaic,
                          animateToday: true)
        }
    }
}

struct ResultView: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var energy: EnergyStore
    /// Eén keer per resultaatscherm bepaald, zodat de kaart niet verdwijnt als de teller ophoogt.
    @State private var offerHealth: Bool?
    @ScaledMetric(relativeTo: .largeTitle) private var iconSize: CGFloat = 56
    @State private var showPlanner = false
    let result: SessionResult
    /// Eén keer bepaald bij het openen, zodat de kaart niet verdwijnt zodra hij als getoond is gemarkeerd.
    @State private var showInviteCard = false

    /// Gedachten die je tijdens dit blok parkeerde.
    private var parkedNotes: [ParkedNote] {
        guard let start = result.sessionStart else { return [] }
        return store.notes.filter { $0.sessionStart == start }
    }

    /// Is er een volgend blok gepland dat nog moet komen?
    private var plannedNext: Date? {
        guard let date = store.prefs.nextPlanned, date > Date() else { return nil }
        return date
    }

    var body: some View {
        NavigationStack {
            ScrollScreen {
                VStack(spacing: Theme.Spacing.s) {
                    // Monochroom: het symbool (vinkje of stop) draagt de betekenis, niet de kleur.
                    Image(systemName: result.completed ? "checkmark.circle" : "stop.circle")
                        .font(.system(size: iconSize, weight: .light))
                        .foregroundStyle(result.completed ? Theme.Colors.positive : Theme.Colors.secondaryText)
                        .accessibilityHidden(true)
                    Text(result.completed ? L("Blok afgerond") : L("Blok gestopt"))
                        .font(.title.bold())
                        .accessibilityAddTraits(.isHeader)
                    Text(result.task).font(.body).foregroundStyle(.secondary).multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, Theme.Spacing.xl)

                MetricRow(metrics: [
                    Metric(value: "\(result.focusedMinutes)", label: L("min gefocust")),
                    Metric(value: "\(result.attempts)", label: result.attempts == 1 ? L("poging") : L("pogingen")),
                    Metric(value: "\(result.week.rhythmDays)/\(result.week.rhythmTarget)", label: L("weekritme")),
                ])

                if result.reward.xp > 0 || result.weekBonusXP > 0 || result.reward.freeMinutes > 0 {
                    Card(title: L("Je voortgang")) {
                        rewardRow(L("XP"), value: "+\(result.reward.xp)",
                                  note: result.xpCapped ? L("Boven 6 uur per dag tellen minuten niet meer voor XP. Rust is ook studeren.") : nil)
                        if result.weekBonusXP > 0 {
                            Divider()
                            rewardRow(L("Weekdoel gehaald"), value: "+\(result.weekBonusXP)")
                        }
                        if result.reward.freeMinutes > 0 {
                            Divider()
                            rewardRow(L("Pauzetegoed"), value: L("+\(result.reward.freeMinutes) min", comment: "Extra pauzetegoed"))
                        }
                        if result.levelAfter > result.levelBefore {
                            Divider()
                            Label("Level \(result.levelAfter): \(Rewards.levelName(result.levelAfter))", systemImage: "arrow.up.circle")
                                .font(.subheadline.weight(.semibold))
                        }
                    }
                }

                if !result.completed {
                    Card {
                        Text(result.focusedMinutes >= XPRules.earlyStopMinimumMinutes
                             ? L("Vroeg gestopt. Je gefocuste minuten tellen gewoon mee. Pauzetegoed krijg je alleen voor een afgerond blok.")
                             : result.focusedMinutes > 0
                             ? L("Vroeg gestopt na minder dan 10 minuten. Dit blok levert geen XP op; je minuten staan wel in je geschiedenis.")
                             : L("Dit blok had geen gefocuste minuten. Kies volgende keer gerust een korter blok."))
                            .font(.subheadline).foregroundStyle(.secondary)
                    }
                }

                if result.suggestBreak {
                    BreakSuggestionCard()
                }

                WeekRhythmCard(week: result.week)

                SeasonMapCompact()

                if !result.newRecords.isEmpty {
                    Card(title: L("Nieuw record")) {
                        ForEach(result.newRecords) { kind in
                            Label(kind.title, systemImage: kind.symbol).font(.subheadline.weight(.semibold))
                        }
                    }
                }

                // Na een afgerond blok, in context: Apple Health koppelen (strategie sectie 11, onboarding stap 5).
                if offerHealth == true {
                    HealthConnectCard()
                } else if result.completed {
                    WalkBreakCard()
                }

                if !parkedNotes.isEmpty {
                    Card(title: L("Geparkeerd tijdens dit blok")) {
                        ForEach(parkedNotes) { note in
                            Button {
                                Haptics.selection()
                                store.toggle(note)
                            } label: {
                                Label {
                                    Text(note.text)
                                        .strikethrough(note.done)
                                        .foregroundStyle(note.done ? Color.secondary : Color.primary)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                } icon: {
                                    Image(systemName: note.done ? "checkmark.circle.fill" : "circle")
                                        .foregroundStyle(note.done ? Color.secondary : Color.primary)
                                }
                                .font(.subheadline)
                                .frame(minHeight: Theme.Size.minTapTarget)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityAddTraits(note.done ? .isSelected : [])
                            .accessibilityHint(Text("Vinkt deze gedachte af."))
                        }
                        Text("Afvinken wat je meteen kunt doen. De rest staat bij Meer > Parkeerlijst.")
                            .font(.footnote).foregroundStyle(.secondary)
                    }
                }

                nextBlockCard

                // Na het derde afgeronde blok: samen studeren voorstellen (strategie sectie 7, Resultaat).
                if result.completed && showInviteCard {
                    SamenInviteCard(moment: .thirdBlock)
                }

                if !result.newAchievements.isEmpty {
                    Card(title: L("Nieuwe prestaties")) {
                        ForEach(result.newAchievements) { a in
                            Label {
                                VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                                    Text(a.title).font(.subheadline.weight(.semibold))
                                    Text(a.detail).font(.footnote).foregroundStyle(.secondary)
                                }
                            } icon: {
                                Image(systemName: a.symbol).foregroundStyle(.tint)
                            }
                        }
                    }
                }

            }
            // Eén hoofdactie: de vervolgstap. Zolang er niets gepland is, is dat "Plan volgend blok";
            // daarna "Klaar". Afsluiten kan altijd met de knop eronder (HIG Buttons › Style).
            .floatingBottomBar {
                VStack(spacing: Theme.Spacing.xs) {
                    if plannedNext == nil {
                        Button {
                            Haptics.tap()
                            showPlanner = true
                        } label: {
                            PrimaryButtonLabel(L("Plan volgend blok"), systemImage: "calendar.badge.plus")
                        }
                        .primaryButtonStyle()
                        Button("Niet nu") { store.lastResult = nil }
                            .font(.subheadline)
                            .frame(minHeight: Theme.Size.minTapTarget)
                    } else {
                        Button {
                            store.lastResult = nil
                        } label: {
                            PrimaryButtonLabel(L("Klaar"))
                        }
                        .primaryButtonStyle()
                    }
                }
                .padding(.horizontal, Theme.Spacing.screen)
                .padding(.bottom, Theme.Spacing.s)
                .frame(maxWidth: 600)
            }
            .onAppear { showInviteCard = SamenInviteMoment.shouldShowAfterBlock(completedCount: store.completedCount) }
            .navigationTitle(L("Resultaat"))
            .navigationBarTitleDisplayMode(.inline)
            .onAppear {
                if offerHealth == nil {
                    offerHealth = energy.takeConnectionOffer(blockCompleted: result.completed)
                }
            }
            .sheet(isPresented: $showPlanner) {
                PlanNextBlockView(initial: plannedNext ?? store.prefs.suggestedNextBlock(after: Date()))
                    .presentationDetents([.medium, .large])
            }
        }
    }

    @ViewBuilder
    private var nextBlockCard: some View {
        if let date = plannedNext {
            Card(title: L("Volgend blok")) {
                HStack {
                    Label(date.appFormatted(date: .abbreviated, time: .shortened), systemImage: "calendar")
                        .font(.subheadline.weight(.semibold))
                    Spacer(minLength: Theme.Spacing.s)
                    Button("Wijzig") { showPlanner = true }
                        .font(.subheadline)
                        .frame(minHeight: Theme.Size.minTapTarget)
                }
                Text("Je krijgt op dat moment één melding, zonder je taak erin.")
                    .font(.footnote).foregroundStyle(.secondary)
            }
        }
    }

    private func rewardRow(_ title: String, value: String, note: String? = nil) -> some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                Text(title).font(.body)
                if let note { Text(note).font(.footnote).foregroundStyle(.secondary) }
            }
            Spacer()
            Text(value).font(.body.weight(.semibold)).monospacedDigit()
        }
        .accessibilityElement(children: .combine)
    }
}

/// Het volgende blok plannen vanaf het resultaatscherm: één datum en tijd, één melding.
struct PlanNextBlockView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    @State private var date: Date

    init(initial: Date) {
        _date = State(initialValue: initial)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    DatePicker("Wanneer", selection: $date, in: Date()..., displayedComponents: [.date, .hourAndMinute])
                } footer: {
                    Text("Je krijgt op dat moment één melding, zonder je taak erin.")
                }
                if store.prefs.nextPlanned != nil {
                    Section {
                        Button("Niet meer plannen", role: .destructive) {
                            store.cancelPlannedBlock()
                            dismiss()
                        }
                    }
                }
            }
            .navigationTitle(L("Plan volgend blok"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annuleer") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Plan") {
                        AppStore.requestNotificationPermission()
                        Haptics.success()
                        store.planNextBlock(at: date)
                        dismiss()
                    }
                    .confirmationTint()
                }
            }
        }
    }
}
