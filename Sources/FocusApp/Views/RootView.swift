import SwiftUI

struct RootView: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var screenTime: ScreenTimeManager
    @EnvironmentObject private var social: SocialStore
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
                OnboardingView()
            }
        }
        .tint(store.theme.color)
        .accentColor(store.theme.color)
        .monochromeToggles()
        .preferredColorScheme(store.colorScheme)
        .onAppear {
            #if DEBUG
            if let screen = ScreenshotMode.screen {
                store.loadScreenshotDemo(screen: screen)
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
    @EnvironmentObject private var social: SocialStore
    @State private var tab = MainTabs.takeStartTab()

    /// Tabblad om te openen na het opnieuw opbouwen van de interface (bijv. na een taalwissel).
    static var pendingTab: Int?

    static func takeStartTab() -> Int {
        defer { pendingTab = nil }
        return pendingTab ?? ScreenshotMode.initialTab
    }

    var body: some View {
        TabView(selection: $tab) {
            HomeView(openLeaderboard: { tab = 2 })
                .tabItem { Label(L("Vandaag"), systemImage: "timer") }
                .tag(0)
            InsightsView()
                .tabItem { Label(L("Inzicht"), systemImage: "chart.bar") }
                .tag(1)
            Group {
                if social.isEnabled {
                    LeaderboardTab()
                        .tabItem { Label(L("Ranglijst"), systemImage: "trophy") }
                        .badge(social.incomingCount)
                } else {
                    NavigationStack { RewardsView() }
                        .tabItem { Label(L("Beloningen"), systemImage: "rosette") }
                }
            }
            .tag(2)
            BlockingView()
                .tabItem { Label(L("Blokkeren"), systemImage: "lock") }
                .tag(3)
            MoreView()
                .tabItem { Label(L("Meer"), systemImage: "ellipsis.circle") }
                .tag(4)
        }
        .fullScreenCover(isPresented: Binding(
            get: { store.active != nil || store.lastResult != nil },
            set: { shown in if !shown { store.lastResult = nil } }
        )) {
            SessionFlowView()
                .environmentObject(store)
                .tint(store.theme.color)
                .accentColor(store.theme.color)
                .monochromeToggles()
                .preferredColorScheme(store.colorScheme)
        }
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
