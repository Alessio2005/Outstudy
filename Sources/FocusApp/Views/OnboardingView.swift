import FamilyControls
import SwiftUI

/// Onboarding die eindigt in een eerste blok (productstrategie, sectie 11):
///
/// 1. Welkom in één scherm.
/// 2. Drie vragen op één scherm. Elk antwoord verandert iets: de tip bij de appkiezer en de naam
///    van je lijst, het voorgestelde tijdstip van je volgende blok, en je weekdoel.
/// 3. Schermtijd: uitleg in één zin, de vraag van iOS, en direct daarna apps kiezen. Zonder
///    gekozen apps kan geen enkel blok starten, dus dit hoort in de onboarding (HIG Onboarding:
///    "integrating the permission request into your onboarding flow").
/// 4. Eerste blok: "Probeer nu 25 minuten." Meldingen vraagt iOS pas bij het starten.
///
/// Geen account, geen leeftijd, geen Apple Health vóór het eerste blok.
struct OnboardingView: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var screenTime: ScreenTimeManager
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .largeTitle) private var iconSize: CGFloat = 56

    enum Step: Int { case welcome, questions, apps, firstBlock }

    @State private var step: Step = OnboardingView.initialStep
    @State private var distraction: Distraction?
    @State private var moment: StudyMoment?
    @State private var goal: Int?
    @State private var list = BlockList(name: "")
    @State private var showPicker = false
    @State private var task = ""

    static let firstBlockMinutes = 25

    private static var initialStep: Step {
        switch ScreenshotMode.screen {
        case "onboarding-questions": return .questions
        case "onboarding-apps": return .apps
        case "onboarding-first": return .firstBlock
        default: return .welcome
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                Group {
                    switch step {
                    case .welcome: welcome
                    case .questions: questions
                    case .apps: apps
                    case .firstBlock: firstBlock
                    }
                }
                .padding(.horizontal, Theme.Spacing.xxl)
                .padding(.top, step == .welcome ? Theme.Spacing.xxl * 2 : Theme.Spacing.xxl)
                .padding(.bottom, Theme.Spacing.xl)
                .frame(maxWidth: 540)
                .frame(maxWidth: .infinity)
            }
            .scrollDismissesKeyboard(.interactively)

            bottomBar
                .padding(.horizontal, Theme.Spacing.xl)
                .padding(.bottom, Theme.Spacing.l)
                .frame(maxWidth: 540)
        }
        .background(Color(uiColor: .systemBackground).ignoresSafeArea())
        .familyActivityPicker(isPresented: $showPicker, selection: $list.selection)
        .onChange(of: list.selection) { _ in saveList() }
        .onChange(of: screenTime.isAuthorized) { authorized in
            // Direct door naar de appkiezer zodra iOS toestemming geeft.
            guard authorized, step == .apps else { return }
            store.updateFunnel { $0.mark(.screenTimeGranted) }
            if !list.hasSelection { showPicker = true }
        }
        .onAppear {
            list = store.firstList
            distraction = store.prefs.distraction
            moment = store.prefs.studyMoment
            goal = store.prefs.weeklyGoalHours
            #if DEBUG
            if ScreenshotMode.isOn {
                distraction = distraction ?? .social
                moment = moment ?? .evening
                goal = goal ?? 10
                return
            }
            #endif
            store.noteAppOpened()
        }
    }

    // MARK: Onderbalk

    @ViewBuilder
    private var bottomBar: some View {
        VStack(spacing: Theme.Spacing.s) {
            switch step {
            case .welcome:
                Button { go(to: .questions) } label: { PrimaryButtonLabel(L("Ga door")) }
                    .primaryButtonStyle()
            case .questions:
                Button(action: saveAnswers) { PrimaryButtonLabel(L("Ga door")) }
                    .primaryButtonStyle()
            case .apps:
                if !screenTime.isAuthorized {
                    Button {
                        Task { await screenTime.requestAuthorization() }
                    } label: {
                        PrimaryButtonLabel(L("Geef toegang tot Schermtijd"), systemImage: "hourglass")
                    }
                    .primaryButtonStyle()
                } else if !list.hasSelection {
                    Button { showPicker = true } label: {
                        PrimaryButtonLabel(L("Kies apps"), systemImage: "apps.iphone")
                    }
                    .primaryButtonStyle()
                } else {
                    Button { go(to: .firstBlock) } label: { PrimaryButtonLabel(L("Ga door")) }
                        .primaryButtonStyle()
                }
                Button("Later") { finish(startBlock: false) }
                    .font(.subheadline)
                    .frame(minHeight: Theme.Size.minTapTarget)
            case .firstBlock:
                Button { finish(startBlock: true) } label: {
                    PrimaryButtonLabel(L("Start 25 minuten"), systemImage: "play.fill")
                }
                .primaryButtonStyle()
                .disabled(!canStartFirstBlock)
                Button("Later") { finish(startBlock: false) }
                    .font(.subheadline)
                    .frame(minHeight: Theme.Size.minTapTarget)
            }
        }
    }

    // MARK: Stappen

    private var welcome: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xxl) {
            VStack(spacing: Theme.Spacing.m) {
                Text("Studeer telefoonvrij.")
                    .font(.largeTitle.bold())
                    .accessibilityAddTraits(.isHeader)
                Text("Zie wat werkt. Blokkeren is altijd gratis.")
                    .font(.title3)
                    .foregroundStyle(.secondary)
            }
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)

            VStack(alignment: .leading, spacing: Theme.Spacing.xl) {
                FeatureRow(systemImage: "lock", title: L("Afleiding op slot"),
                           text: L("De apps die jou afleiden gaan op slot. Bellen en berichten blijven werken."))
                FeatureRow(systemImage: "tray", title: L("Parkeer je gedachten"),
                           text: L("Schiet je iets te binnen? Zet het op je parkeerlijst en ga door."))
                FeatureRow(systemImage: "trophy", title: L("Strijd om de top"),
                           text: L("Verdien XP, studeer in je eigen weekritme en vul je seizoen. Een gemiste dag kost niets."))
            }
        }
    }

    private var questions: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xl) {
            header(title: L("Drie snelle vragen"),
                   text: L("Zo past Outstudy zich aan jou aan. Je kunt alles later wijzigen."))

            question(L("Wat leidt je het meest af?")) {
                ChoiceChips(options: Distraction.allCases.map { ChoiceChips<Distraction>.Option(value: $0, title: $0.title, systemImage: $0.systemImage) },
                            selection: $distraction, minWidth: 140)
            }
            question(L("Wanneer studeer je meestal?")) {
                ChoiceChips(options: StudyMoment.allCases.map { ChoiceChips<StudyMoment>.Option(value: $0, title: $0.title) },
                            selection: $moment, minWidth: 140)
            }
            question(L("Hoeveel uur per week wil je halen?")) {
                ChoiceChips(options: WeeklyGoal.options.map { ChoiceChips<Int>.Option(value: $0, title: L("\($0) uur", comment: "Weekdoel in uren")) },
                            selection: $goal, minWidth: 88)
            }
        }
    }

    private var apps: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.l) {
            Image(systemName: "hourglass")
                .font(.system(size: iconSize, weight: .regular))
                .foregroundStyle(.tint)
                .frame(maxWidth: .infinity)
                .accessibilityHidden(true)
            header(title: L("Kies wat op slot gaat"),
                   text: L("Outstudy gebruikt Schermtijd van iOS om apps te blokkeren. Je kiest zelf welke. Outstudy ziet niet welke apps je kiest, en alles blijft op je iPhone."))

            if screenTime.isAuthorized {
                Card {
                    Label("Toestemming gegeven", systemImage: "checkmark.circle")
                        .font(.subheadline.weight(.semibold))
                    if list.hasSelection {
                        Divider()
                        HStack {
                            Label(list.summary, systemImage: "lock")
                                .font(.subheadline)
                            Spacer(minLength: Theme.Spacing.s)
                            Button("Wijzig") { showPicker = true }
                                .font(.subheadline)
                                .frame(minHeight: Theme.Size.minTapTarget)
                        }
                    }
                }
            }

            Label((distraction ?? .social).pickerTip, systemImage: "lightbulb")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            if let error = screenTime.lastError {
                Text(error).font(.footnote).foregroundStyle(Theme.Colors.critical)
            }
        }
    }

    private var firstBlock: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xl) {
            VStack(spacing: Theme.Spacing.m) {
                Text("\(Self.firstBlockMinutes)")
                    .font(.system(size: iconSize * 1.4, weight: .light))
                    .monospacedDigit()
                    .accessibilityHidden(true)
                Text("Probeer nu 25 minuten")
                    .font(.title.bold())
                    .multilineTextAlignment(.center)
                    .accessibilityAddTraits(.isHeader)
                Text("Eén blok, één taak. Je gekozen apps gaan op slot tot het blok klaar is.")
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)

            VStack(alignment: .leading, spacing: Theme.Spacing.s) {
                Text("Wat ga je doen?").font(.headline)
                TextField("Bijv. hoofdstuk 3 samenvatten", text: $task, axis: .vertical)
                    .limitText($task, to: InputLimits.task)
                    .padding(.horizontal, Theme.Spacing.m)
                    .padding(.vertical, Theme.Spacing.m)
                    .frame(minHeight: Theme.Size.minTapTarget)
                    .background(Theme.Colors.fill, in: RoundedRectangle(cornerRadius: Theme.Radius.control, style: .continuous))
                    .submitLabel(.done)
                Text("Eén concrete taak werkt beter dan \"studeren\".")
                    .font(.footnote).foregroundStyle(.secondary)
            }

            if !canStartFirstBlock {
                Label("Kies eerst apps om te blokkeren. Zonder apps kan het blok niet starten.", systemImage: "exclamationmark.triangle")
                    .font(.footnote)
                    .foregroundStyle(Theme.Colors.warning)
            }
        }
    }

    // MARK: Onderdelen

    private func header(title: String, text: String) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            Text(title).font(.largeTitle.bold()).accessibilityAddTraits(.isHeader)
            Text(text).font(.body).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }
    }

    private func question<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            Text(title).font(.headline).accessibilityAddTraits(.isHeader)
            content()
        }
    }

    // MARK: Acties

    private var canStartFirstBlock: Bool {
        // In Debug-screenshots kan de simulator geen apps kiezen; doe dan alsof dat gebeurd is.
        screenTime.isAuthorized && (list.hasSelection || ScreenshotMode.isOn)
    }

    private func go(to next: Step) {
        withAnimation(Theme.Motion.animation(reduceMotion: reduceMotion)) { step = next }
    }

    private func saveAnswers() {
        store.updatePrefs {
            $0.distraction = distraction
            $0.studyMoment = moment
            $0.weeklyGoalHours = goal
        }
        // Het weekdoel uit de onboarding is ook het weekdoel van weekritme en seizoen.
        if let goal {
            var settings = store.profile.progress
            settings.weeklyGoalMinutes = goal * 60
            store.updateProfile { $0.progress = settings }
        }
        if distraction != nil || moment != nil || goal != nil {
            store.updateFunnel { $0.mark(.questionsAnswered) }
        }
        // Een nog lege eerste lijst krijgt de naam van wat jou afleidt.
        if let distraction, !list.hasSelection {
            list.name = distraction.listName
            store.save(list)
        }
        if screenTime.isAuthorized { store.updateFunnel { $0.mark(.screenTimeGranted) } }
        go(to: .apps)
    }

    private func saveList() {
        guard list.hasSelection else { return }
        store.save(list)
        store.updateFunnel { $0.mark(.appsChosen) }
    }

    private func finish(startBlock: Bool) {
        store.updateFunnel { $0.mark(.onboardingFinished) }
        if startBlock && canStartFirstBlock {
            AppStore.requestNotificationPermission()
            Haptics.success()
            let trimmed = task.trimmingCharacters(in: .whitespacesAndNewlines)
            let firstTask = trimmed.isEmpty ? L("Eerste studieblok", comment: "Taak als je bij het eerste blok niets invult") : trimmed
            store.start(task: firstTask, subject: "", plan: .single(Self.firstBlockMinutes), list: list, strict: false)
        }
        store.updateProfile { $0.onboardingDone = true }
    }
}
