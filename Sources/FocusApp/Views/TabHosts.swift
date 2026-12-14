import SwiftUI

// De vier tabbladen en de profielknop.
//
// Elke tab is een vraag van de student: Vandaag (wat nu), Plannen (wanneer), Voortgang (hoe gaat
// het) en Samen (met wie). Instellingen, blokkeerlijsten, parkeerlijst en privacy zitten achter de
// profielknop rechtsboven, omdat het geen bestemmingen zijn (HIG Tab bars: "Use a tab bar to
// support navigation, not to provide actions").
//
// Voortgang (`ProgressScreen`) en Samen (`SamenView`) krijgen hier hun NavigationStack en de
// profielknop.

/// Tabbladen van de app, in volgorde.
enum AppTab: Int, CaseIterable {
    case today = 0
    case plan = 1
    case progress = 2
    case together = 3
}

// MARK: - Profielknop

private struct OpenProfileKey: EnvironmentKey {
    static let defaultValue: () -> Void = {}
}

private struct OpenBlockingKey: EnvironmentKey {
    static let defaultValue: () -> Void = {}
}

private struct OpenTabKey: EnvironmentKey {
    static let defaultValue: (AppTab) -> Void = { _ in }
}

extension EnvironmentValues {
    /// Opent het profielblad (instellingen, blokkeren, parkeerlijst, privacy).
    var openProfile: () -> Void {
        get { self[OpenProfileKey.self] }
        set { self[OpenProfileKey.self] = newValue }
    }

    /// Opent het profielblad direct op Blokkeren (kies welke apps op slot gaan).
    var openBlocking: () -> Void {
        get { self[OpenBlockingKey.self] }
        set { self[OpenBlockingKey.self] = newValue }
    }

    /// Wisselt naar een ander tabblad, bijv. van Vandaag naar Plannen.
    var openTab: (AppTab) -> Void {
        get { self[OpenTabKey.self] }
        set { self[OpenTabKey.self] = newValue }
    }
}

/// Ronde profielknop rechtsboven, zoals in de App Store en Muziek.
struct ProfileButton: View {
    @Environment(\.openProfile) private var openProfile

    var body: some View {
        Button(action: openProfile) {
            Image(systemName: "person.crop.circle")
                .font(.title3)
                .frame(minWidth: Theme.Size.minTapTarget, minHeight: Theme.Size.minTapTarget)
                .contentShape(Rectangle())
        }
        .accessibilityLabel(L("Profiel en instellingen"))
        .accessibilityHint(L("Opent blokkeren, parkeerlijst, instellingen en privacy"))
    }
}

extension View {
    /// Zet de profielknop rechtsboven in de navigatiebalk. Gebruik op het hoofdscherm van elke tab.
    func profileToolbar() -> some View {
        toolbar {
            ToolbarItem(placement: .navigationBarTrailing) { ProfileButton() }
        }
    }
}

// MARK: - Voortgang (host)

/// Tab Voortgang: seizoen, weekritme, level en prestaties (`ProgressScreen`), met de grafieken en
/// geschiedenis (`InsightsView`) een niveau dieper.
struct ProgressTab: View {
    @State private var showInsights = ScreenshotMode.screen == "insights"

    var body: some View {
        NavigationStack {
            ProgressScreen()
                .profileToolbar()
                .navigationDestination(isPresented: $showInsights) { InsightsView() }
        }
    }
}

// MARK: - Samen (host)

/// Tab Samen: studiegroepjes met groepsdoel, vrienden en de ranglijst (`SamenView`).
/// Zonder vriendenserver (build zonder backend) een lege toestand.
struct TogetherTab: View {
    @EnvironmentObject private var social: SocialStore

    var body: some View {
        NavigationStack {
            Group {
                if social.isEnabled {
                    SamenView()
                } else {
                    TogetherUnavailableView()
                        .navigationTitle(L("Samen"))
                }
            }
            .readableColumn()
            .profileToolbar()
        }
    }
}

/// Samen zonder vriendenserver: uitleg, geen doodlopende knoppen.
struct TogetherUnavailableView: View {
    var body: some View {
        ScrollScreen {
            EmptyStateView(systemImage: "person.2",
                           title: L("Samen studeren"),
                           message: L("In deze versie zijn vrienden en de ranglijst niet beschikbaar. Je studieblokken en voortgang werken gewoon."))
                .padding(.top, Theme.Spacing.xxl)
        }
    }
}
