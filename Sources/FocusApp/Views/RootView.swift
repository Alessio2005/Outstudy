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
        .onAppear { refresh() }
        .onChange(of: scenePhase) { phase in
            if phase == .active { refresh() }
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

    var body: some View {
        TabView {
            HomeView()
                .tabItem { Label("Vandaag", systemImage: "timer") }
            InsightsView()
                .tabItem { Label("Inzicht", systemImage: "chart.bar") }
            RewardsView()
                .tabItem { Label("Beloningen", systemImage: "rosette") }
            BlockingView()
                .tabItem { Label("Blokkeren", systemImage: "lock") }
            MoreView()
                .tabItem { Label("Meer", systemImage: "ellipsis.circle") }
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
