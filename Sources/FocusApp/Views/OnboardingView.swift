import FamilyControls
import SwiftUI

/// Onboarding in twaalf stappen die eindigt in een eerste blok. Elk antwoord verandert iets in de app
/// (zie `OnboardingFlow.swift`): de blokkeerlijst en tip, de standaardduur van een blok, het
/// voorgestelde tijdstip, het weekdoel, of Vandaag de ranglijst en een tentamenhulp toont.
///
/// 1. Welkom  2-9. Acht korte vragen (allemaal optioneel, met "Sla over")  10. Jouw plan
/// 11. Schermtijd: uitleg, de vraag van iOS en direct apps kiezen (zonder apps kan geen blok
/// starten, HIG Onboarding: "integrating the permission request into your onboarding flow")
/// 12. Eerste blok. Meldingen vraagt iOS pas bij het starten.
///
/// Geen account, geen leeftijd, geen betaalmuur en geen Apple Health vóór het eerste blok.
/// Terug kan altijd en bovenaan staat "x van 12".
struct OnboardingView: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var screenTime: ScreenTimeManager
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .largeTitle) private var iconSize: CGFloat = 56

    @State private var slide: OnboardingSlide = OnboardingView.initialSlide
    /// Antwoorden tot nu toe. Wordt bij elke stap naar `store.prefs` geschreven.
    @State private var draft = StudyPrefs()
    @State private var list = BlockList(name: "")
    @State private var showPicker = false
    @State private var task = ""

    private static var initialSlide: OnboardingSlide {
        switch ScreenshotMode.screen {
        case "onboarding-questions": return .distraction
        case "onboarding-plan": return .plan
        case "onboarding-apps": return .apps
        case "onboarding-first": return .firstBlock
        default: return .welcome
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            progressHeader
                .padding(.horizontal, Theme.Spacing.l)
                .padding(.top, Theme.Spacing.s)
                .frame(maxWidth: 540)

            ScrollView {
                Group {
                    switch slide {
                    case .welcome: welcome
                    case .level: levelQuestion
                    case .distraction: distractionQuestion
                    case .challenge: challengeQuestion
                    case .moment: momentQuestion
                    case .blockLength: blockLengthQuestion
                    case .goal: goalQuestion
                    case .exams: examsQuestion
                    case .company: companyQuestion
                    case .plan: plan
                    case .apps: apps
                    case .firstBlock: firstBlock
                    }
                }
                .id(slide)
                .transition(.opacity)
                .padding(.horizontal, Theme.Spacing.xxl)
                .padding(.top, slide == .welcome ? Theme.Spacing.xxl * 1.5 : Theme.Spacing.xl)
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
            guard authorized, slide == .apps else { return }
            store.updateFunnel { $0.mark(.screenTimeGranted) }
            if !list.hasSelection { showPicker = true }
        }
        .onAppear {
            list = store.firstList
            draft = store.prefs
            #if DEBUG
            if ScreenshotMode.isOn {
                draft.distraction = draft.distraction ?? .social
                draft.level = draft.level ?? .hbo
                draft.challenge = draft.challenge ?? .starting
                draft.studyMoment = draft.studyMoment ?? .evening
                draft.blockMinutes = draft.blockMinutes ?? 45
                draft.weeklyGoalHours = draft.weeklyGoalHours ?? 10
                draft.examHorizon = draft.examHorizon ?? .mid
                draft.company = draft.company ?? .together
                return
            }
            #endif
            store.noteAppOpened()
            store.updateFunnel { $0.noteOnboardingReached(slide.number) }
        }
    }

    // MARK: Voortgang en terug

    private var progressHeader: some View {
        HStack(spacing: Theme.Spacing.m) {
            Button { goBack() } label: {
                Image(systemName: "chevron.left")
                    .font(.body.weight(.semibold))
                    .frame(width: Theme.Size.minTapTarget, height: Theme.Size.minTapTarget)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel(Text("Terug"))
            .opacity(slide.previous == nil ? 0 : 1)
            .disabled(slide.previous == nil)

            ProgressView(value: Double(slide.number), total: Double(OnboardingSlide.total))
                .progressViewStyle(.linear)
                .tint(Theme.Colors.accent)
                .accessibilityHidden(true)

            Text(progressText)
                .font(.footnote.monospacedDigit())
                .foregroundStyle(.secondary)
                .fixedSize()
        }
    }

    private var progressText: String {
        L("\(slide.number) van \(OnboardingSlide.total)", comment: "Onboarding: voortgang, bijv. 3 van 12")
    }

    // MARK: Onderbalk

    @ViewBuilder
    private var bottomBar: some View {
        VStack(spacing: Theme.Spacing.s) {
            switch slide {
            case .welcome:
                Button { go(to: .level) } label: { PrimaryButtonLabel(L("Maak mijn plan")) }
                    .primaryButtonStyle()
            case .level, .distraction, .challenge, .moment, .blockLength, .goal, .exams, .company:
                Button(action: advance) { PrimaryButtonLabel(L("Ga door")) }
                    .primaryButtonStyle()
                    .disabled(!isAnswered(slide))
                Button("Sla over", action: advance)
                    .font(.subheadline)
                    .frame(minHeight: Theme.Size.minTapTarget)
            case .plan:
                Button(action: advance) { PrimaryButtonLabel(L("Ga door")) }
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
                    PrimaryButtonLabel(L("Start \(firstBlockMinutes) minuten"), systemImage: "play.fill")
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
                BrandLogo(markSize: 64)
                    .padding(.bottom, Theme.Spacing.s)
                Text("Studeer telefoonvrij.")
                    .font(Theme.Typography.display)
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

            Text("Acht korte vragen maken Outstudy persoonlijk. Je kunt elke vraag overslaan, en alles blijft op je iPhone.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
        }
    }

    private var levelQuestion: some View {
        questionSlide(title: L("Wat voor opleiding doe je?"),
                      text: L("Daar stemmen we je weekdoel op af.")) {
            cards(StudyLevel.allCases, selection: $draft.level) { $0.title }
        }
    }

    private var distractionQuestion: some View {
        questionSlide(title: L("Wat leidt je het meest af?"),
                      text: L("Daar stemmen we je blokkeerlijst en tips op af.")) {
            cards(Distraction.allCases, selection: $draft.distraction, title: { $0.title }, image: { $0.systemImage })
        }
    }

    private var challengeQuestion: some View {
        questionSlide(title: L("Wat is het lastigst aan studeren?"),
                      text: L("Kies wat het meest op jou lijkt.")) {
            cards(StudyChallenge.allCases, selection: $draft.challenge, title: { $0.title }, image: { $0.systemImage })
        }
    }

    private var momentQuestion: some View {
        questionSlide(title: L("Wanneer studeer je meestal?"),
                      text: L("Daar plannen we je volgende blok op.")) {
            cards(StudyMoment.allCases, selection: $draft.studyMoment) { $0.title }
        }
    }

    private var blockLengthQuestion: some View {
        questionSlide(title: L("Hoe lang kun je meestal gefocust blijven?"),
                      text: L("Dit wordt de standaardduur van een blok. Je past hem bij elk blok aan als je wilt.")) {
            ChoiceChips(options: BlockLength.options.map { ChoiceChips<Int>.Option(value: $0, title: L("\($0) min", comment: "Duur van een blok")) },
                        selection: $draft.blockMinutes, minWidth: 88)
        }
    }

    private var goalQuestion: some View {
        questionSlide(title: L("Hoeveel uur per week wil je halen?"),
                      text: L("Een haalbaar doel werkt beter dan een groot doel.")) {
            ChoiceChips(options: WeeklyGoal.options.map { ChoiceChips<Int>.Option(value: $0, title: L("\($0) uur", comment: "Weekdoel in uren")) },
                        selection: $draft.weeklyGoalHours, minWidth: 88)
            if let level = draft.level {
                Label(L("Suggestie bij \(level.title): \(level.suggestedGoalHours) uur", comment: "Onboarding: weekdoelsuggestie bij je niveau"),
                      systemImage: "lightbulb")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var examsQuestion: some View {
        questionSlide(title: L("Wanneer is je volgende tentamen?"),
                      text: L("Komt er een aan, dan helpt Vandaag je het in te stellen.")) {
            cards(ExamHorizon.allCases, selection: $draft.examHorizon) { $0.title }
        }
    }

    private var companyQuestion: some View {
        questionSlide(title: L("Studeer je liever alleen of samen?"),
                      text: L("Kies je alleen, dan houden we de ranglijst van Vandaag weg. Vrienden toevoegen kan altijd.")) {
            cards(StudyCompany.allCases, selection: $draft.company, title: { $0.title }, image: { $0.systemImage })
        }
    }

    /// Jouw plan: wat Outstudy met je antwoorden doet, voordat je Schermtijd instelt.
    private var plan: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xl) {
            header(title: L("Jouw studieplan"),
                   text: L("Dit stelt Outstudy voor je in. Je kunt het bij elk blok aanpassen."))
            Card {
                VStack(alignment: .leading, spacing: Theme.Spacing.m) {
                    planRow("clock", L("Standaard blokduur"), L("\(draft.defaultBlockMinutes) minuten"))
                    Divider()
                    planRow("play", L("Eerste blok"), L("\(draft.firstBlockMinutes) minuten"))
                    Divider()
                    planRow("target", L("Weekdoel"), L("\(draft.suggestedGoal) uur per week"))
                    Divider()
                    planRow("calendar", L("Voorgesteld volgend blok"),
                            draft.suggestedNextBlock(after: Date()).appFormatted(date: .abbreviated, time: .shortened))
                    if let distraction = draft.distraction {
                        Divider()
                        planRow("lock", L("Blokkeerlijst"), distraction.listName)
                    }
                }
            }
            if let challenge = draft.challenge {
                Label(challenge.tip, systemImage: "lightbulb")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func planRow(_ symbol: String, _ title: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: Theme.Spacing.m) {
            Label(title, systemImage: symbol)
                .font(.subheadline)
            Spacer(minLength: Theme.Spacing.s)
            Text(value)
                .font(.subheadline.weight(.semibold))
                .multilineTextAlignment(.trailing)
        }
        .accessibilityElement(children: .combine)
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

            Label((draft.distraction ?? .social).pickerTip, systemImage: "lightbulb")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            if let error = screenTime.lastError {
                Text(error).font(.footnote).foregroundStyle(Theme.Colors.critical)
            }
        }
    }

    private var firstBlockMinutes: Int { draft.firstBlockMinutes }

    private var firstBlock: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xl) {
            VStack(spacing: Theme.Spacing.m) {
                Text("\(firstBlockMinutes)")
                    .font(.system(size: iconSize * 1.4, weight: .light))
                    .monospacedDigit()
                    .accessibilityHidden(true)
                Text(L("Probeer nu \(firstBlockMinutes) minuten", comment: "Titel van het eerste blok"))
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
            Text(title).font(Theme.Typography.display).accessibilityAddTraits(.isHeader)
            Text(text).font(.body).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }
    }

    /// Keuzekaarten onder elkaar voor een vraag met één antwoord.
    private func cards<V: Hashable>(_ options: [V], selection: Binding<V?>,
                                    title: @escaping (V) -> String,
                                    image: @escaping (V) -> String? = { _ in nil }) -> some View {
        VStack(spacing: Theme.Spacing.s) {
            ForEach(options, id: \.self) { option in
                SelectableCard(title: title(option), systemImage: image(option),
                               isSelected: selection.wrappedValue == option) {
                    selection.wrappedValue = option
                }
            }
        }
    }

    /// Eén vraag per scherm: titel, uitleg en de keuzes.
    private func questionSlide<Content: View>(title: String, text: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xl) {
            header(title: title, text: text)
            VStack(alignment: .leading, spacing: Theme.Spacing.m) {
                content()
            }
        }
    }

    // MARK: Acties

    /// Heeft deze vraag een antwoord? Dan is "Ga door" actief; zonder antwoord kun je overslaan.
    private func isAnswered(_ slide: OnboardingSlide) -> Bool {
        switch slide {
        case .level: return draft.level != nil
        case .distraction: return draft.distraction != nil
        case .challenge: return draft.challenge != nil
        case .moment: return draft.studyMoment != nil
        case .blockLength: return draft.blockMinutes != nil
        case .goal: return draft.weeklyGoalHours != nil
        case .exams: return draft.examHorizon != nil
        case .company: return draft.company != nil
        default: return true
        }
    }

    private var canStartFirstBlock: Bool {
        // In Debug-screenshots kan de simulator geen apps kiezen; doe dan alsof dat gebeurd is.
        screenTime.isAuthorized && (list.hasSelection || ScreenshotMode.isOn)
    }

    private func go(to next: OnboardingSlide) {
        saveAnswers()
        recordProgress(from: slide, to: next)
        withAnimation(Theme.Motion.animation(reduceMotion: reduceMotion)) { slide = next }
    }

    /// Lokale meting per stap: bereikt, en bij een vraag of je antwoordde of oversloeg.
    /// Alleen het stapnummer en of er een antwoord was; nooit wát je antwoordde.
    private func recordProgress(from: OnboardingSlide, to next: OnboardingSlide) {
        let answered = isAnswered(from)
        store.updateFunnel {
            $0.noteOnboardingReached(next.number)
            if from.isQuestion, next.rawValue > from.rawValue {
                $0.noteOnboardingLeft(from.number, answered: answered)
            }
        }
    }

    private func advance() {
        if let next = slide.next { go(to: next) }
    }

    private func goBack() {
        if let previous = slide.previous { go(to: previous) }
    }

    /// Schrijft de antwoorden tot nu toe weg. Gebeurt bij elke stap, zodat er niets verloren gaat
    /// als je de app tussendoor sluit.
    private func saveAnswers() {
        store.updatePrefs {
            $0.level = draft.level
            $0.distraction = draft.distraction
            $0.challenge = draft.challenge
            $0.studyMoment = draft.studyMoment
            $0.blockMinutes = draft.blockMinutes
            $0.weeklyGoalHours = draft.weeklyGoalHours
            $0.examHorizon = draft.examHorizon
            $0.company = draft.company
        }
        // Het weekdoel uit de onboarding is ook het weekdoel van weekritme en seizoen.
        if let goal = draft.weeklyGoalHours {
            var settings = store.profile.progress
            settings.weeklyGoalMinutes = goal * 60
            store.updateProfile { $0.progress = settings }
        }
        if draft.hasOnboardingAnswers { store.updateFunnel { $0.mark(.questionsAnswered) } }
        // Een nog lege eerste lijst krijgt de naam van wat jou afleidt.
        if let distraction = draft.distraction, !list.hasSelection, list.name != distraction.listName {
            list.name = distraction.listName
            store.save(list)
        }
        if screenTime.isAuthorized { store.updateFunnel { $0.mark(.screenTimeGranted) } }
    }

    private func saveList() {
        guard list.hasSelection else { return }
        store.save(list)
        store.updateFunnel { $0.mark(.appsChosen) }
    }

    private func finish(startBlock: Bool) {
        saveAnswers()
        store.updateFunnel { $0.mark(.onboardingFinished) }
        if startBlock && canStartFirstBlock {
            AppStore.requestNotificationPermission()
            Haptics.success()
            let trimmed = task.trimmingCharacters(in: .whitespacesAndNewlines)
            let firstTask = trimmed.isEmpty ? L("Eerste studieblok", comment: "Taak als je bij het eerste blok niets invult") : trimmed
            store.start(task: firstTask, subject: "", plan: .single(draft.firstBlockMinutes), list: list, strict: false)
        }
        store.updateProfile { $0.onboardingDone = true }
    }
}
