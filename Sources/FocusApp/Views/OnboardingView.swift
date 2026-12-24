import FamilyControls
import SwiftUI
import UIKit

/// Onboarding in dertien stappen die eindigt in een eerste blok. Elk antwoord verandert iets in de app
/// (zie `OnboardingFlow.swift`): de blokkeerlijst en tip, de standaardduur van een blok, het
/// voorgestelde tijdstip, het weekdoel, of Vandaag de ranglijst en een tentamenhulp toont.
///
/// 1. Welkom  2-9. Acht korte vragen (allemaal optioneel, met "Sla over")  10. Beweging (Apple Health,
/// optioneel, met "Nu niet")  11. Jouw plan
/// 12. Schermtijd: uitleg, de vraag van iOS en direct apps kiezen (zonder apps kan geen blok
/// starten, HIG Onboarding: "integrating the permission request into your onboarding flow")
/// 13. Eerste blok. Meldingen vraagt iOS pas bij het starten.
///
/// Geen account, geen leeftijd en geen betaalmuur vóór het eerste blok. Apple Health is een eigen,
/// overslaanbare stap met uitleg vooraf.
/// Terug kan altijd en bovenaan staat "x van 13". Sluit je de app tussendoor, dan ga je bij het
/// volgende openen verder bij de stap waar je was (`StudyPrefs.onboardingStep`).
struct OnboardingView: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var screenTime: ScreenTimeManager
    @EnvironmentObject private var energy: EnergyStore
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .largeTitle) private var iconSize: CGFloat = 56

    @State private var slide: OnboardingSlide
    /// Antwoorden tot nu toe. Wordt bij elke stap naar `store.prefs` geschreven.
    @State private var draft: StudyPrefs
    @State private var list: BlockList
    @State private var showPicker = false
    @State private var task = ""
    /// Waarom het eerste blok niet startte (blijft zichtbaar, de onboarding sluit dan niet).
    @State private var startError: String?

    /// `resumeAt`, `prefs` en `list` komen uit de opslag, zodat een hervatte onboarding meteen de
    /// juiste stap met je eerdere antwoorden toont (en niet eerst een lege).
    init(resumeAt: OnboardingSlide = .welcome, prefs: StudyPrefs = StudyPrefs(), list: BlockList = BlockList(name: "")) {
        _slide = State(initialValue: Self.screenshotSlide ?? resumeAt)
        _draft = State(initialValue: prefs)
        _list = State(initialValue: list)
    }

    private static var screenshotSlide: OnboardingSlide? {
        switch ScreenshotMode.screen {
        case "onboarding-questions": return .distraction
        case "onboarding-movement": return .movement
        case "onboarding-plan": return .plan
        case "onboarding-apps": return .apps
        case "onboarding-first": return .firstBlock
        default: return nil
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
                    case .movement: movement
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
            .accessibilityHidden(slide.previous == nil)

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
        L("\(slide.number) van \(OnboardingSlide.total)", comment: "Onboarding: voortgang, bijv. 3 van 13")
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
            case .movement:
                if energy.provider.isAvailable && energy.access == .notConnected {
                    // Eén knop zonder overslaan: na de uitleg komt altijd de systeemvraag van iOS
                    // (App Store-richtlijn 5.1.1(iv)). Daarna ga je door, ook als je niets deelt.
                    Button {
                        Task {
                            await energy.connect()
                            advance()
                        }
                    } label: {
                        PrimaryButtonLabel(L("Ga door"))
                    }
                    .primaryButtonStyle()
                } else {
                    Button(action: advance) { PrimaryButtonLabel(L("Ga door")) }
                        .primaryButtonStyle()
                }
            case .plan:
                Button(action: advance) { PrimaryButtonLabel(L("Ga door")) }
                    .primaryButtonStyle()
            case .apps:
                if screenTime.authorizationStatus == .denied && !screenTime.isAuthorized {
                    // iOS toont de vraag niet opnieuw; de enige weg terug is Instellingen.
                    Button(action: openSystemSettings) {
                        PrimaryButtonLabel(L("Open Instellingen"), systemImage: "gearshape")
                    }
                    .primaryButtonStyle()
                } else if !screenTime.isAuthorized {
                    Button {
                        Task { await screenTime.requestAuthorization() }
                    } label: {
                        PrimaryButtonLabel(L("Ga door"))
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
                // Geen "Later" vóór de systeemvraag (richtlijn 5.1.1(iv)); pas erna, als iOS al gevraagd heeft.
                if screenTime.authorizationStatus != .notDetermined || screenTime.lastError != nil {
                    Button("Later") { finish(startBlock: false) }
                        .font(.subheadline)
                        .frame(minHeight: Theme.Size.minTapTarget)
                }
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
                      text: L("Hiermee stellen we straks een haalbaar weekdoel voor.")) {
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
                      text: L("Hiermee kiezen we je eerste blok en je persoonlijke tip.")) {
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

    /// Beweging: optioneel Apple Health koppelen en meteen zien hoeveel stappen je vandaag zet. Zonder
    /// toestemming (of zonder Apple Health) werkt de app gewoon; iOS vertelt niet of je geweigerd hebt,
    /// dus een lege uitkomst is altijd neutraal.
    private var movement: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xl) {
            header(title: L("Studeren met beweging"),
                   text: L("Een korte wandeling tussen twee blokken geeft je hoofd rust. Koppel Apple Health en zie hoeveel stappen je vandaag zet."))
            Card { movementStatus }
            VStack(alignment: .leading, spacing: Theme.Spacing.s) {
                Label(L("Leest alleen je stappen en slaap, en schrijft niets."), systemImage: "eye")
                Label(L("Blijft op je iPhone."), systemImage: "iphone")
                Label(L("Geen punten of ranglijst: alleen een wandelring als richtpunt."), systemImage: "figure.walk")
            }
            .font(.footnote)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
        }
        .task { await energy.refresh() }
    }

    @ViewBuilder
    private var movementStatus: some View {
        if !energy.provider.isAvailable {
            Label(L("Apple Health is niet beschikbaar op dit apparaat. Je kunt gewoon doorgaan."), systemImage: "heart.slash")
                .font(Theme.Typography.secondary)
        } else if energy.access == .requested, let steps = energy.reading?.steps, steps > 0 {
            HStack(spacing: Theme.Spacing.l) {
                WalkRing(steps: steps)
                VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                    Text(verbatim: steps.formatted(.number.locale(AppLanguage.locale)))
                        .font(Theme.Typography.metricLarge)
                    Text(L("stappen vandaag"))
                        .font(Theme.Typography.secondary)
                        .foregroundStyle(.secondary)
                    if let band = energy.reading?.stepsBand {
                        Text(band.word).font(.subheadline.weight(.semibold))
                    }
                }
                Spacer(minLength: 0)
            }
        } else if energy.access == .requested {
            Label(L("Nog geen stappen gezien. Misschien deel je ze niet, of heb je er vandaag nog geen gezet. Dat is prima: je kunt het later wijzigen in Meer."),
                  systemImage: "figure.walk")
                .font(Theme.Typography.secondary)
        } else {
            HStack(spacing: Theme.Spacing.l) {
                WalkRing(steps: nil)
                VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                    Text(L("Jouw stappen vandaag")).font(.headline)
                    Text(L("Koppel Apple Health om ze hier te zien. Daarna toont Outstudy na elk blok een wandelpauze."))
                        .font(Theme.Typography.secondary)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
            }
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
                    planRow("play", L("Eerste blok"), L("\(draft.firstBlockMinutes) minuten"),
                            detail: draft.firstBlockPlanDetail)
                    Divider()
                    planRow("target", L("Weekdoel"), L("\(draft.suggestedGoal) uur per week"),
                            detail: draft.goalPlanDetail)
                    Divider()
                    planRow("calendar", L("Voorgesteld volgend blok"),
                            draft.suggestedNextBlock(after: Date()).appFormatted(date: .abbreviated, time: .shortened))
                    if let distraction = draft.distraction {
                        Divider()
                        planRow("lock", L("Blokkeerlijst"), distraction.listName)
                    }
                    if let exam = draft.examPlanValue {
                        Divider()
                        planRow("graduationcap", L("Tentamen"), exam)
                    }
                    if let rank = draft.rankPlanValue {
                        Divider()
                        planRow("trophy", L("Ranglijst"), rank)
                    }
                }
            }
            if !draft.hasOnboardingAnswers {
                Text("Je hebt de vragen overgeslagen. Dit zijn de standaardinstellingen; je past alles later aan in je profiel.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let challenge = draft.challenge {
                Label(challenge.tip, systemImage: "lightbulb")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func planRow(_ symbol: String, _ title: String, _ value: String, detail: String? = nil) -> some View {
        // Bij de grootste tekstgroottes staan titel en waarde onder elkaar, zodat niets afbreekt.
        let large = dynamicTypeSize.isAccessibilitySize
        let layout = large
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Theme.Spacing.xxs))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: Theme.Spacing.m))
        return VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
            layout {
                Label(title, systemImage: symbol)
                    .font(.subheadline)
                if !large { Spacer(minLength: Theme.Spacing.s) }
                Text(value)
                    .font(.subheadline.weight(.semibold))
                    .multilineTextAlignment(large ? .leading : .trailing)
            }
            if let detail {
                Text(detail)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: large ? .leading : .trailing)
                    .multilineTextAlignment(large ? .leading : .trailing)
            }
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

            if !screenTime.isAuthorized {
                // Eerlijk vooraf: wat wel en niet op slot gaat, voordat iOS zijn toestemmingsvraag toont.
                VStack(alignment: .leading, spacing: Theme.Spacing.l) {
                    FeatureRow(systemImage: "checkmark.shield", title: L("Alleen wat jij kiest"),
                               text: L("Alleen de apps en websites die jij kiest gaan op slot, en alleen tijdens een studieblok."))
                    FeatureRow(systemImage: "phone", title: L("Bereikbaar blijven"),
                               text: L("Bellen en Berichten van iOS blijven altijd werken."))
                    FeatureRow(systemImage: "hand.raised", title: L("Jij houdt de regie"),
                               text: L("Je kunt een blok altijd stoppen. Alleen in de optionele strikte modus wacht je eerst 30 seconden."))
                }
            }

            if screenTime.authorizationStatus == .denied {
                Card {
                    Label(L("Schermtijd staat uit voor Outstudy"), systemImage: "exclamationmark.triangle")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Theme.Colors.warning)
                    Text("iOS heeft de toestemming niet gegeven of ingetrokken. Zet Schermtijd voor Outstudy aan in Instellingen, of ga nu verder zonder: dan start er nog geen studieblok.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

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

            if let error = screenTime.lastError, !screenTime.isAuthorized, screenTime.authorizationStatus != .denied {
                VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                    Text("Dat lukte niet. Probeer het opnieuw, of kies Later. Zonder toestemming start er nog geen studieblok.")
                        .font(.footnote)
                        .foregroundStyle(Theme.Colors.critical)
                    Text(verbatim: error)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .fixedSize(horizontal: false, vertical: true)
            }

            Text("Kies je Later? Dan maak je dit straks af op Vandaag.")
                .font(.footnote)
                .foregroundStyle(.secondary)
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
                Text("Eén blok, één taak. Je gekozen apps gaan op slot tot het blok klaar is. Bellen en Berichten blijven werken, en stoppen kan altijd.")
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

            if canStartFirstBlock {
                Text("iOS vraagt zo of Outstudy je een melding mag sturen als je blok klaar is.")
                    .font(.footnote).foregroundStyle(.secondary)
            } else {
                VStack(alignment: .leading, spacing: Theme.Spacing.s) {
                    Label("Kies eerst apps om te blokkeren. Zonder apps kan het blok niet starten.", systemImage: "exclamationmark.triangle")
                        .font(.footnote)
                        .foregroundStyle(Theme.Colors.warning)
                    Button("Kies apps") { go(to: .apps) }
                        .font(.subheadline)
                        .frame(minHeight: Theme.Size.minTapTarget)
                }
            }

            if let error = startError {
                Label(error, systemImage: "exclamationmark.triangle")
                    .font(.footnote)
                    .foregroundStyle(Theme.Colors.critical)
                    .fixedSize(horizontal: false, vertical: true)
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
        // Onthoud de stap, zodat een gesloten app bij het volgende openen hier verdergaat.
        store.updatePrefs { $0.onboardingStep = next.rawValue }
        startError = nil
        recordProgress(from: slide, to: next)
        withAnimation(Theme.Motion.animation(reduceMotion: reduceMotion)) { slide = next }
        // VoiceOver: meld dat het scherm veranderd is, zodat de focus naar de nieuwe titel gaat.
        UIAccessibility.post(notification: .screenChanged, argument: nil)
    }

    private func openSystemSettings() {
        if let url = URL(string: UIApplication.openSettingsURLString) {
            UIApplication.shared.open(url)
        }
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
        if startBlock && canStartFirstBlock {
            let trimmed = task.trimmingCharacters(in: .whitespacesAndNewlines)
            let firstTask = trimmed.isEmpty ? L("Eerste studieblok", comment: "Taak als je bij het eerste blok niets invult") : trimmed
            store.lastError = nil
            store.start(task: firstTask, subject: "", plan: .single(draft.firstBlockMinutes), list: list, strict: false)
            // Geen vals succes: lukte het starten niet, dan blijf je hier met een uitleg en kun je het
            // opnieuw proberen of "Later" kiezen. De onboarding is dan nog niet afgerond.
            guard store.active != nil else {
                startError = store.lastError
                Haptics.warning()
                return
            }
            AppStore.requestNotificationPermission()
            Haptics.success()
        }
        store.updateFunnel { $0.mark(.onboardingFinished) }
        store.updatePrefs { $0.onboardingStep = nil }
        store.updateProfile { $0.onboardingDone = true }
    }
}
