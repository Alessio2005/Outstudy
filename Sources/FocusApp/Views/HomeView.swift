import SwiftUI

struct HomeView: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var screenTime: ScreenTimeManager
    @State private var showStart = ScreenshotMode.screen == "start"

    private var greeting: String {
        let hour = Calendar.current.component(.hour, from: Date())
        let part = hour < 6 ? "Goedenacht" : hour < 12 ? "Goedemorgen" : hour < 18 ? "Goedemiddag" : "Goedenavond"
        let name = store.profile.nickname.trimmingCharacters(in: .whitespaces)
        return name.isEmpty ? part : "\(part), \(name)"
    }

    var body: some View {
        NavigationStack {
            ScrollScreen {
                Text(greeting)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, Theme.Spacing.xs)

                if !screenTime.isAuthorized {
                    NoticeCard(systemImage: "lock.shield",
                               title: "Schermtijd-toegang nodig",
                               message: "FocusBlok heeft toestemming nodig om apps te blokkeren tijdens je studieblok.",
                               actionTitle: "Toestemming geven") {
                        Task { await screenTime.requestAuthorization() }
                    }
                }

                MetricRow(metrics: [
                    Metric(value: "\(store.minutesToday)", label: "min vandaag"),
                    Metric(value: "\(store.currentStreak)", label: store.currentStreak == 1 ? "dag streak" : "dagen streak"),
                    Metric(value: "\(store.profile.coins)", label: "munten"),
                ])

                Button {
                    Haptics.tap()
                    showStart = true
                } label: {
                    PrimaryButtonLabel("Start studieblok", systemImage: "play.fill")
                }
                .primaryButtonStyle()

                Card {
                    HStack(spacing: Theme.Spacing.l) {
                        PlantView(stage: Rewards.plantStage(store.level))
                            .frame(width: 56, height: 72)
                        VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                            Text("Level \(store.level)").font(.headline)
                            Text(Rewards.levelName(store.level)).font(.subheadline).foregroundStyle(.secondary)
                            ProgressView(value: Rewards.levelProgress(xp: store.profile.xp))
                                .padding(.top, Theme.Spacing.xs)
                                .accessibilityLabel("Voortgang naar level \(store.level + 1)")
                            Text("\(store.profile.xp) XP").font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }

                if store.profile.pauseBank > 0 || store.profile.freezes > 0 {
                    Card {
                        if store.profile.pauseBank > 0 {
                            LabeledContent {
                                Text("\(store.profile.pauseBank) min").monospacedDigit()
                            } label: {
                                Label("Pauzetegoed", systemImage: "cup.and.saucer")
                            }
                        }
                        if store.profile.freezes > 0 {
                            LabeledContent {
                                Text("\(store.profile.freezes)").monospacedDigit()
                            } label: {
                                Label("Streak-freezes", systemImage: "snowflake")
                            }
                        }
                    }
                    .font(.subheadline)
                }

                Card(title: "Zo werkt het") {
                    VStack(alignment: .leading, spacing: Theme.Spacing.m) {
                        FeatureRow(systemImage: "checklist", title: "Eén taak",
                                   text: "Kies één concrete taak voor dit blok.")
                        FeatureRow(systemImage: "lock", title: "Afleiding op slot",
                                   text: "Gekozen apps gaan op slot tot het blok klaar is.")
                        FeatureRow(systemImage: "tray", title: "Parkeerlijst",
                                   text: "Schiet je iets te binnen? Parkeer het en ga door.")
                        FeatureRow(systemImage: "rosette", title: "Beloning",
                                   text: "Klaar? Je krijgt XP, munten en pauzetegoed.")
                    }
                    .padding(.top, Theme.Spacing.xs)
                }

                if let error = store.lastError {
                    Text(error).font(.footnote).foregroundStyle(Theme.Colors.critical)
                }
            }
            .navigationTitle("Vandaag")
            .sheet(isPresented: $showStart) {
                StartSessionView()
            }
        }
    }
}
