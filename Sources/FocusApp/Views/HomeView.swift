import FamilyControls
import SwiftUI
import UIKit

/// Tab Vandaag: in drie seconden weten wat je nu moet doen.
/// Weekring (uren van je weekdoel), energie van vandaag, het volgende blok en je plek bij vrienden.
/// De hoofdactie "Start studieblok" zweeft onderaan, binnen duimbereik.
struct HomeView: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var screenTime: ScreenTimeManager
    @EnvironmentObject private var studyPlan: StudyPlanStore
    @Environment(\.openTab) private var openTab
    @Environment(\.openBlocking) private var openBlocking
    @State private var showStart = ScreenshotMode.screen == "start"
    /// Gevuld als je op "Herhaal laatste blok" tikte: het startscherm staat dan al ingevuld.
    @State private var repeatBlock: LastBlock?

    private var nextStep: NextStep {
        let goal = store.thisWeek.goalMinutes
        return NextStep.resolve(.init(
            screenTimeAuthorized: screenTime.isAuthorized,
            listHasSelection: store.lists.contains(where: \.hasSelection),
            hasFinishedBlock: !store.sessions.isEmpty,
            plannedBlockNow: WeekPlan.nextBlock(rules: screenTime.rules)?.isNow() ?? false,
            weekGoalReached: goal > 0 && store.thisWeek.minutes >= goal,
            hasLastBlock: store.prefs.lastBlock != nil))
    }

    private func perform(_ action: NextStep.Action) {
        switch action {
        case .requestPermission:
            if screenTime.authorizationStatus == .denied {
                // iOS toont de vraag niet opnieuw; de enige weg is Instellingen.
                if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
            } else {
                Task { await screenTime.requestAuthorization() }
            }
        case .openBlocking:
            openBlocking()
        case .repeatLast:
            Haptics.tap()
            repeatBlock = store.prefs.lastBlock
            showStart = true
        }
    }

    private var greeting: String {
        let hour = Calendar.current.component(.hour, from: Date())
        let part = hour < 6 ? L("Goedenacht") : hour < 12 ? L("Goedemorgen") : hour < 18 ? L("Goedemiddag") : L("Goedenavond")
        let name = store.profile.nickname.trimmingCharacters(in: .whitespaces)
        return name.isEmpty ? part : "\(part), \(name)"
    }

    var body: some View {
        NavigationStack {
            ScrollScreen {
                HStack(alignment: .center, spacing: Theme.Spacing.s) {
                    Text(greeting)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, Theme.Spacing.xs)

                // De ene volgende stap in één zin (zie NextStep): toestemming, apps kiezen, eerste blok, herhalen.
                NextStepCard(step: nextStep, lastBlock: store.prefs.lastBlock,
                             firstBlockMinutes: store.prefs.firstBlockMinutes,
                             tip: store.prefs.challenge?.tip,
                             permissionDenied: screenTime.authorizationStatus == .denied,
                             permissionError: screenTime.isAuthorized ? nil : screenTime.lastError,
                             perform: perform)

                if store.currentSeason.isExamWeek(Date()) {
                    // Toetsweek: rustiger scherm, alleen wat je nu nodig hebt.
                    Card {
                        Label {
                            VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                                Text("Toetsweek").font(.headline)
                                Text(L("Nog \(store.currentSeason.daysLeft(Date())) dagen in dit seizoen. Rust telt ook mee.", comment: "Toetsweek op Vandaag"))
                                    .font(.subheadline).foregroundStyle(.secondary)
                            }
                        } icon: {
                            Image(systemName: "flag")
                        }
                        .accessibilityElement(children: .combine)
                    }
                }

                WeekRingCard(studied: store.thisWeek.minutes,
                             goal: store.thisWeek.goalMinutes,
                             today: store.minutesToday)

                // Energie uit Apple Health; verschijnt alleen als het gekoppeld is en er slaap is.
                EnergyCard()

                // Gekozen in de onboarding: een tentamen op komst, maar nog niets ingesteld.
                if store.prefs.suggestsExamSetup(hasExams: !studyPlan.upcomingExams.isEmpty) {
                    NoticeCard(systemImage: "calendar.badge.clock",
                               title: L("Tentamen op komst"),
                               message: L("Zet je tentamen in je plan. Dan zie je het terug op Vandaag."),
                               actionTitle: L("Naar Plannen")) {
                        openTab(.plan)
                    }
                }

                NextBlockCard(block: WeekPlan.nextBlock(rules: screenTime.rules),
                              exam: studyPlan.upcomingExams.first { $0.daysUntil() <= 21 }) {
                    openTab(.plan)
                }

                // Tentamenmodus (Plus): wat je vandaag nog moet doen voor je eerstvolgende tentamen.
                ExamTodayCard()

                if !store.currentSeason.isExamWeek(Date()) && store.prefs.showsRankOnHome {
                    RankSummaryCard(openLeaderboard: { openTab(.together) })
                }

                if store.profile.pauseBank > 0 {
                    Card {
                        LabeledContent {
                            Text("\(store.profile.pauseBank) min").monospacedDigit()
                        } label: {
                            Label("Pauzetegoed", systemImage: "cup.and.saucer")
                        }
                    }
                    .font(.subheadline)
                }

                // Uitleg alleen zolang je nog geen blok hebt gedaan (HIG Writing: lege toestanden
                // wijzen de volgende stap aan).
                if store.sessions.isEmpty {
                    Card(title: L("Zo werkt het")) {
                        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
                            FeatureRow(systemImage: "checklist", title: L("Eén taak"),
                                       text: L("Kies één concrete taak voor dit blok."))
                            FeatureRow(systemImage: "lock", title: L("Afleiding op slot"),
                                       text: L("Gekozen apps gaan op slot tot het blok klaar is."))
                            FeatureRow(systemImage: "tray", title: L("Parkeerlijst"),
                                       text: L("Schiet je iets te binnen? Parkeer het en ga door."))
                            FeatureRow(systemImage: "calendar", title: L("Weekritme"),
                                       text: L("Elke gefocuste minuut telt voor je weekdoel en seizoen. Rustdagen tellen mee."))
                        }
                        .padding(.top, Theme.Spacing.xs)
                    }
                }

                if let error = store.lastError {
                    Text(error).font(.footnote).foregroundStyle(Theme.Colors.critical)
                }
            }
            // De hoofdactie zweeft onderaan, binnen duimbereik (HIG Layout). Het is een massief
            // inktvlak, dus er hoort geen extra glas achter (HIG Liquid Glass: met mate).
            .floatingBottomBar {
                Button {
                    Haptics.tap()
                    repeatBlock = nil
                    showStart = true
                } label: {
                    PrimaryButtonLabel(L("Start studieblok"), systemImage: "play.fill")
                }
                .primaryButtonStyle()
                .accessibilityHint(L("Kies een taak en zet je afleiding op slot"))
                .padding(.horizontal, Theme.Spacing.screen)
                .padding(.bottom, Theme.Spacing.s)
                .frame(maxWidth: 600)
            }
            .navigationTitle(L("Vandaag"))
            .profileToolbar()
            .sheet(isPresented: $showStart) {
                StartSessionView(prefill: repeatBlock)
            }
        }
    }
}

// MARK: - Volgende stap

/// Eén kaart bovenaan Vandaag die zegt wat je nu het beste kunt doen, met zo nodig één knop.
struct NextStepCard: View {
    let step: NextStep
    let lastBlock: LastBlock?
    /// Duur van het eerste blok volgens je onboarding (15 minuten als beginnen lastig is).
    var firstBlockMinutes = BlockLength.defaultMinutes
    /// Je persoonlijke tip uit de onboarding, alleen bij het eerste blok.
    var tip: String?
    /// iOS heeft Schermtijd geweigerd: de vraag komt niet terug en Instellingen is de weg.
    var permissionDenied = false
    /// Waarom de toestemmingsvraag niet lukte.
    var permissionError: String?
    let perform: (NextStep.Action) -> Void

    private var content: (icon: String, title: String, message: String, button: String?) {
        switch step {
        case .allowBlocking where permissionDenied:
            return ("lock.shield", L("Schermtijd staat uit voor Outstudy"),
                    L("iOS heeft de toestemming niet gegeven of ingetrokken. Zet Schermtijd voor Outstudy aan in Instellingen, of ga nu verder zonder: dan start er nog geen studieblok."),
                    L("Open Instellingen"))
        case .allowBlocking:
            return ("lock.shield", L("Sta blokkeren toe"),
                    L("Outstudy zet apps op slot met Schermtijd van iOS. Zonder jouw toestemming kan er geen studieblok starten."),
                    L("Toestemming geven"))
        case .chooseApps:
            return ("lock", L("Kies wat op slot gaat"),
                    L("Je blokkeerlijst is nog leeg. Kies de apps en websites die je afleiden; zonder lijst kan een blok niet starten."),
                    L("Kies apps"))
        case .firstBlock:
            return ("play.circle", L("Begin met één klein blok"),
                    L("Kies één taak en start. \(firstBlockMinutes) minuten is genoeg: je apps gaan op slot tot het blok klaar is."), nil)
        case .plannedBlockNow:
            return ("clock", L("Je vaste studietijd loopt nu"),
                    L("Start een blok, dan telt het mee voor je weekdoel."), nil)
        case .weekGoalReached:
            return ("checkmark.circle", L("Weekdoel gehaald"),
                    L("Een extra blok is bonus. Rust mag ook: rustdagen tellen mee."), nil)
        case .repeatLast:
            return ("arrow.counterclockwise", L("Ga verder waar je bleef"),
                    lastBlock?.summary ?? L("Begin met hetzelfde blok als de vorige keer."),
                    L("Herhaal laatste blok"))
        case .startBlock:
            return ("play.circle", L("Klaar voor een nieuw blok?"),
                    L("Kies één taak en start. Je apps gaan op slot tot het blok klaar is."), nil)
        }
    }

    var body: some View {
        let c = content
        Card {
            Label(c.title, systemImage: c.icon).font(.headline)
            Text(c.message).font(.subheadline).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            if step == .firstBlock, let tip {
                Label(tip, systemImage: "lightbulb")
                    .font(.footnote).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if step == .allowBlocking, let permissionError {
                Text(verbatim: permissionError)
                    .font(.footnote).foregroundStyle(Theme.Colors.critical)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let button = c.button, let action = step.action {
                Button(button) { perform(action) }
                    .compactPrimaryButtonStyle()
                    .frame(minHeight: Theme.Size.minTapTarget)
                    .padding(.top, Theme.Spacing.xs)
            }
        }
    }
}

// MARK: - Weekring

/// Grote ring met de gestudeerde tijd van deze week ten opzichte van het weekdoel.
/// Bij grote tekst (toegankelijkheidsgroottes) staan ring en tekst onder elkaar.
struct WeekRingCard: View {
    let studied: Int
    let goal: Int
    let today: Int

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .title) private var ringSize: CGFloat = 92

    private var progress: Double { goal > 0 ? Double(studied) / Double(goal) : 0 }
    private var percent: Int { Int((progress * 100).rounded()) }

    var body: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Theme.Spacing.l))
            : AnyLayout(HStackLayout(alignment: .center, spacing: Theme.Spacing.l))

        Card {
            layout {
                ZStack {
                    ProgressRing(progress: progress, lineWidth: 12)
                    Text(verbatim: progress.formatted(.percent.precision(.fractionLength(0)).locale(AppLanguage.locale)))
                        .font(.headline.monospacedDigit())
                }
                .frame(width: ringSize, height: ringSize)

                VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                    Text("Deze week")
                        .font(.subheadline).foregroundStyle(.secondary)
                    Text(formatMinutes(studied))
                        .font(Theme.Typography.metricLarge)
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    Text("van \(formatMinutes(goal)) weekdoel")
                        .font(.subheadline).foregroundStyle(.secondary)
                    Text("Vandaag \(formatMinutes(today))")
                        .font(.footnote).foregroundStyle(.secondary)
                        .padding(.top, Theme.Spacing.xxs)
                }
                Spacer(minLength: 0)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(L("Deze week"))
        .accessibilityValue(L("\(formatMinutes(studied)) van \(formatMinutes(goal)) weekdoel, \(percent) procent. Vandaag \(formatMinutes(today))."))
    }
}

// MARK: - Volgende blok

/// Het blok dat nu loopt of als volgende gepland staat, en het eerstvolgende tentamen.
/// Tik om naar Plannen te gaan.
struct NextBlockCard: View {
    let block: PlannedBlock?
    let exam: Exam?
    let openPlan: () -> Void

    var body: some View {
        Button {
            Haptics.tap()
            openPlan()
        } label: {
            Card(title: L("Volgende blok")) {
                HStack(spacing: Theme.Spacing.m) {
                    VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                        if let block {
                            Text(block.name).font(.body.weight(.semibold))
                            Text(whenText(block)).font(.subheadline).foregroundStyle(.secondary)
                        } else {
                            Text("Nog niets gepland").font(.body.weight(.semibold))
                            Text("Zet vaste studietijden in je week.")
                                .font(.subheadline).foregroundStyle(.secondary)
                        }
                    }
                    Spacer(minLength: 0)
                    if let block, block.isNow() {
                        Text("Nu")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(Theme.Colors.onAccent)
                            .padding(.horizontal, Theme.Spacing.s)
                            .padding(.vertical, Theme.Spacing.xxs)
                            .background(Theme.Colors.accent, in: Capsule())
                    }
                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.tertiary)
                        .accessibilityHidden(true)
                }

                if let exam {
                    Divider().padding(.vertical, Theme.Spacing.xxs)
                    Label {
                        Text(verbatim: "\(exam.subject) · \(exam.countdownText())")
                            .font(.subheadline)
                    } icon: {
                        Image(systemName: "graduationcap")
                    }
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityHint(L("Opent Plannen"))
    }

    private func whenText(_ block: PlannedBlock) -> String {
        let start = block.start.appFormatted(date: .omitted, time: .shortened)
        let end = block.end.appFormatted(date: .omitted, time: .shortened)
        if block.isNow() { return L("Nu, tot \(end)", comment: "Vaste studietijd die nu loopt") }
        let cal = WeekPlan.calendar
        if cal.isDateInToday(block.start) { return L("Vandaag, \(start) – \(end)") }
        if cal.isDateInTomorrow(block.start) { return L("Morgen, \(start) – \(end)") }
        let weekday = Weekday(rawValue: cal.component(.weekday, from: block.start))?.fullName ?? ""
        return "\(weekday), \(start) – \(end)" // l10n-ok
    }
}
