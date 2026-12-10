import SwiftUI

struct HomeView: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var screenTime: ScreenTimeManager
    @State private var showStart = ScreenshotMode.screen == "start"
    var openLeaderboard: () -> Void = {}

    private var greeting: String {
        let hour = Calendar.current.component(.hour, from: Date())
        let part = hour < 6 ? L("Goedenacht") : hour < 12 ? L("Goedemorgen") : hour < 18 ? L("Goedemiddag") : L("Goedenavond")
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
                               title: L("Schermtijd-toegang nodig"),
                               message: L("Outstudy heeft toestemming nodig om apps te blokkeren tijdens je studieblok."),
                               actionTitle: L("Toestemming geven")) {
                        Task { await screenTime.requestAuthorization() }
                    }
                }

                MetricRow(metrics: [
                    Metric(value: "\(store.minutesToday)", label: L("min vandaag")),
                    Metric(value: "\(store.currentStreak)", label: store.currentStreak == 1 ? L("dag streak") : L("dagen streak")),
                    Metric(value: "\(store.profile.coins)", label: L("munten")),
                ])

                // Energie uit Apple Health; verschijnt alleen als het gekoppeld is en er slaap is.
                EnergyCard()

                RankSummaryCard(openLeaderboard: openLeaderboard)

                NavigationLink { RewardsView() } label: {
                    Card {
                        HStack(spacing: Theme.Spacing.l) {
                            LevelBadge(level: store.level, progress: Rewards.levelProgress(xp: store.profile.xp))
                                .frame(width: 56, height: 56)
                            VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                                Text("Level \(store.level)").font(.headline)
                                Text(Rewards.levelName(store.level)).font(.subheadline).foregroundStyle(.secondary)
                                Text("\(store.profile.xp) XP").font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer(minLength: 0)
                            Image(systemName: "chevron.right")
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(.tertiary)
                                .accessibilityHidden(true)
                        }
                    }
                }
                .buttonStyle(.plain)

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

                Card(title: L("Zo werkt het")) {
                    VStack(alignment: .leading, spacing: Theme.Spacing.m) {
                        FeatureRow(systemImage: "checklist", title: L("Eén taak"),
                                   text: L("Kies één concrete taak voor dit blok."))
                        FeatureRow(systemImage: "lock", title: L("Afleiding op slot"),
                                   text: L("Gekozen apps gaan op slot tot het blok klaar is."))
                        FeatureRow(systemImage: "tray", title: L("Parkeerlijst"),
                                   text: L("Schiet je iets te binnen? Parkeer het en ga door."))
                        FeatureRow(systemImage: "rosette", title: L("Beloning"),
                                   text: L("Klaar? Je krijgt XP, munten en pauzetegoed."))
                    }
                    .padding(.top, Theme.Spacing.xs)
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
                    showStart = true
                } label: {
                    PrimaryButtonLabel(L("Start studieblok"), systemImage: "play.fill")
                }
                .primaryButtonStyle()
                .padding(.horizontal, Theme.Spacing.screen)
                .padding(.bottom, Theme.Spacing.s)
                .frame(maxWidth: 600)
            }
            .navigationTitle(L("Vandaag"))
            .sheet(isPresented: $showStart) {
                StartSessionView()
            }
        }
    }
}
