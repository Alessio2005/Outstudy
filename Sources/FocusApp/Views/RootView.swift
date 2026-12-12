import SwiftUI

struct RootView: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var screenTime: ScreenTimeManager
    @EnvironmentObject private var social: SocialStore
    @EnvironmentObject private var energy: EnergyStore
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        Group {
            if ScreenshotMode.screen == "widgets" { // l10n-ok
                #if DEBUG
                WidgetPreviewScreen()
                #endif
            } else if store.profile.onboardingDone {
                MainTabs()
            } else {
                let canStart = screenTime.isAuthorized && store.lists.contains(where: \.hasSelection)
                OnboardingView(resumeAt: OnboardingSlide.resume(from: store.prefs.onboardingStep, canStartFirstBlock: canStart),
                               prefs: store.prefs, list: store.firstList)
            }
        }
        .tint(store.theme.color)
        .accentColor(store.theme.color)
        .monochromeToggles()
        .preferredColorScheme(store.colorScheme)
        .onAppear {
            store.energySource = energy
            #if DEBUG
            if let screen = ScreenshotMode.screen {
                store.loadScreenshotDemo(screen: screen)
                screenTime.loadScreenshotDemo()
                Task { await energy.refresh() }
                // Voor screenshots van de ranglijst: inloggen bij de nepserver en alles delen.
                if social.isDemo {
                    Task {
                        try? await social.register(username: "sam", password: "Demo-focus-2026!", isAtLeast16: true) // l10n-ok
                        try? await social.updateSharing(SharingSettings(focusMinutes: true, xp: true, streak: true),
                                                        stats: store.leaderboardStats)
                    }
                }
                return
            }
            #endif
            refresh()
        }
        .onChange(of: scenePhase) { phase in
            if phase == .active && !ScreenshotMode.isOn { refresh() }
        }
        .onReceive(NotificationCenter.default.publisher(for: .outstudyRepeatRequested)) { _ in
            if !ScreenshotMode.isOn { store.handleRepeatRequest() }
        }
        // Na een afgerond blok de gedeelde cijfers meteen bijwerken (alleen met account en als je iets deelt).
        .onChange(of: store.sessions.count) { _ in syncSocialStats(force: true) }
        // Samen: "nu aan het studeren" alleen voor groepjes waar je dat aanzette (anders bewaart de server niets).
        .onChange(of: store.active?.id) { id in
            guard social.isEnabled, !ScreenshotMode.isOn else { return }
            let minutes = store.active.map { Int(($0.endsAt.timeIntervalSinceNow / 60).rounded(.up)) }
            Task {
                if id != nil, let minutes, minutes > 0 {
                    await social.blockStarted(minutes: minutes)
                } else {
                    await social.blockEnded()
                }
            }
        }
        .alert("Vrienden", isPresented: Binding(
            get: { social.notice != nil },
            set: { if !$0 { social.notice = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(social.notice ?? "")
        }
    }

    private func refresh() {
        store.refresh()
        // Startknop op de widget of Siri: "Herhaal laatste blok" (zie RepeatLastBlockIntent).
        store.handleRepeatRequest()
        screenTime.refresh()
        syncSocialStats(force: false)
        Task { await energy.refresh() }
    }

    private func syncSocialStats(force: Bool) {
        guard social.isEnabled else { return }
        Task {
            await social.start()
            await social.syncStats(store.leaderboardStats, force: force)
        }
    }
}

struct MainTabs: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var screenTime: ScreenTimeManager
    @EnvironmentObject private var social: SocialStore
    @EnvironmentObject private var energy: EnergyStore
    @EnvironmentObject private var plus: PlusStore
    @EnvironmentObject private var studyPlan: StudyPlanStore
    @State private var tab = MainTabs.takeStartTab()
    @State private var showProfile = MainTabs.takeStartProfile()
    /// Opent het profielblad direct op Blokkeren (vanuit de volgende-stapkaart op Vandaag).
    @State private var profileOpensBlocking = false

    /// Tabblad om te openen na het opnieuw opbouwen van de interface (bijv. na een taalwissel).
    static var pendingTab: AppTab?
    /// Profielblad weer openen na het opnieuw opbouwen (de taal kies je in het profiel).
    static var pendingProfile = false

    static func takeStartTab() -> AppTab {
        defer { pendingTab = nil }
        return pendingTab ?? ScreenshotMode.initialTab
    }

    static func takeStartProfile() -> Bool {
        defer { pendingProfile = false }
        return pendingProfile || ScreenshotMode.opensProfile
    }

    // Vier tabs, elk een vraag van de student: wat nu, wanneer, hoe gaat het, met wie.
    // Instellingen en blokkeren zijn geen bestemming en zitten achter de profielknop.
    var body: some View {
        TabView(selection: $tab) {
            HomeView()
                .tabItem { Label(L("Vandaag"), systemImage: "sun.max") }
                .tag(AppTab.today)
            PlanView()
                .tabItem { Label(L("Plannen"), systemImage: "calendar") }
                .tag(AppTab.plan)
            ProgressTab()
                .tabItem { Label(L("Voortgang"), systemImage: "chart.bar") }
                .tag(AppTab.progress)
            TogetherTab()
                .tabItem { Label(L("Samen"), systemImage: "person.2") }
                .badge(social.isEnabled ? social.incomingCount + social.samen.invites.count : 0)
                .tag(AppTab.together)
        }
        .environment(\.openTab, { tab = $0 })
        .environment(\.openProfile, { showProfile = true })
        .environment(\.openBlocking, { profileOpensBlocking = true; showProfile = true })
        .sheet(isPresented: $showProfile, onDismiss: { profileOpensBlocking = false }) {
            MoreView(opensBlocking: profileOpensBlocking)
                // Betaalmuur ook vanuit het profielblad (Outstudy Plus staat daar).
                .plusPaywall(plus, store: store)
                .environmentObject(store)
                .environmentObject(screenTime)
                .environmentObject(social)
                .environmentObject(energy)
                .environmentObject(plus)
                .environmentObject(studyPlan)
                .tint(store.theme.color)
                .accentColor(store.theme.color)
                .monochromeToggles()
        }
        .fullScreenCover(isPresented: Binding(
            get: { store.active != nil || store.lastResult != nil },
            set: { shown in if !shown { store.lastResult = nil } }
        )) {
            SessionFlowView()
                .environmentObject(store)
                .environmentObject(energy)
                .environmentObject(plus)
                .environmentObject(studyPlan)
                .environmentObject(social)
                .tint(store.theme.color)
                .accentColor(store.theme.color)
                .monochromeToggles()
                .preferredColorScheme(store.colorScheme)
        }
        // Outstudy Plus: één betaalmuur voor de hele app, alleen op de afgesproken momenten.
        .plusPaywall(plus, store: store)
        #if DEBUG
        .onAppear {
            guard let screen = ScreenshotMode.screen else { return }
            studyPlan.loadScreenshotDemo()
            if screen == "paywall" { plus.offer(.weeklyOverview) }
        }
        #endif
    }
}

/// Lopend blok, en daarna de uitslag.
struct SessionFlowView: View {
    @EnvironmentObject private var store: AppStore

    var body: some View {
        if store.active != nil {
            ActiveSessionView()
        } else if let result = store.lastResult {
            ResultView(result: result)
        } else {
            Color.clear
        }
    }
}
