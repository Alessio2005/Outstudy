import SwiftUI

struct HomeView: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var screenTime: ScreenTimeManager
    @State private var showStart = ScreenshotMode.screen == "start"
    @State private var showProgress = ScreenshotMode.screen == "progress"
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

                MetricRow(metrics: [
                    Metric(value: "\(store.minutesToday)", label: L("min vandaag")),
                    Metric(value: "\(store.thisWeek.rhythmDays)/\(store.thisWeek.rhythmTarget)", label: L("weekritme")),
                    Metric(value: formatHours(store.thisWeek.minutes), label: L("deze week")),
                ])

                if !store.currentSeason.isExamWeek(Date()) {
                    RankSummaryCard(openLeaderboard: openLeaderboard)
                }

                NavigationLink { ProgressScreen() } label: {
                    WeekRhythmCard(week: store.thisWeek)
                        .overlay(alignment: .topTrailing) {
                            Image(systemName: "chevron.right")
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(.tertiary)
                                .padding(Theme.Spacing.l)
                                .accessibilityHidden(true)
                        }
                }
                .buttonStyle(.plain)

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
            .navigationDestination(isPresented: $showProgress) { ProgressScreen() }
            .sheet(isPresented: $showStart) {
                StartSessionView()
            }
        }
    }
}
