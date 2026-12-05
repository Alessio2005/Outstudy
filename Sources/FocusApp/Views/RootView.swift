import SwiftUI

struct RootView: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var screenTime: ScreenTimeManager
    @EnvironmentObject private var social: SocialStore
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        Group {
            if store.profile.onboardingDone {
                MainTabs()
            } else {
                OnboardingView()
            }
        }
        .tint(store.theme.color)
        .accentColor(store.theme.color)
        .preferredColorScheme(store.colorScheme)
        .onAppear {
            #if DEBUG
            if let screen = ScreenshotMode.screen {
                store.loadScreenshotDemo(screen: screen)
                return
            }
            #endif
            refresh()
        }
        .onChange(of: scenePhase) { phase in
            if phase == .active && !ScreenshotMode.isOn { refresh() }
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
        screenTime.refresh()
        syncSocialStats(force: false)
    }

    private func syncSocialStats(force: Bool) {
        guard social.isEnabled else { return }
        Task {
            await social.start()
            await social.syncStats(sessions: store.focusMinutesPerSession, xp: store.profile.xp,
                                   streak: store.currentStreak, force: force)
        }
    }
}

struct MainTabs: View {
    @EnvironmentObject private var store: AppStore
    @State private var tab = ScreenshotMode.initialTab

    var body: some View {
        TabView(selection: $tab) {
            HomeView()
                .tabItem { Label("Vandaag", systemImage: "timer") }
                .tag(0)
            InsightsView()
                .tabItem { Label("Inzicht", systemImage: "chart.bar") }
                .tag(1)
            RewardsView()
                .tabItem { Label("Beloningen", systemImage: "rosette") }
                .tag(2)
            BlockingView()
                .tabItem { Label("Blokkeren", systemImage: "lock") }
                .tag(3)
            MoreView()
                .tabItem { Label("Meer", systemImage: "ellipsis.circle") }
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
