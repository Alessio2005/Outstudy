import SwiftUI

struct RewardsView: View {
    @EnvironmentObject private var store: AppStore

    private var xpToNext: Int { max(Rewards.xpForLevel(store.level + 1) - store.profile.xp, 0) }

    var body: some View {
        NavigationStack {
            ScrollScreen {
                Card {
                    HStack(spacing: Theme.Spacing.l) {
                        PlantView(stage: Rewards.plantStage(store.level))
                            .frame(width: 64, height: 80)
                        VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                            Text("Level \(store.level)").font(.title3.weight(.semibold)).monospacedDigit()
                            Text(Rewards.levelName(store.level)).font(.subheadline).foregroundStyle(.secondary)
                            ProgressView(value: Rewards.levelProgress(xp: store.profile.xp))
                                .padding(.top, Theme.Spacing.xs)
                                .accessibilityLabel("Voortgang naar level \(store.level + 1)")
                            Text("Nog \(xpToNext) XP tot level \(store.level + 1)")
                                .font(.footnote).foregroundStyle(.secondary).monospacedDigit()
                        }
                    }
                }

                MetricRow(metrics: [
                    Metric(value: "\(store.profile.coins)", label: L("munten")),
                    Metric(value: "\(store.currentStreak)", label: L("streak")),
                    Metric(value: "\(store.profile.pauseBank)", label: L("min pauze")),
                    Metric(value: "\(store.profile.freezes)", label: L("freezes")),
                ])

                Card(title: L("Zo verdien je")) {
                    VStack(alignment: .leading, spacing: Theme.Spacing.m) {
                        FeatureRow(systemImage: "star", title: L("XP"),
                                   text: L("1 XP per gefocuste minuut, 20% extra als je geen geblokkeerde app probeert."))
                        FeatureRow(systemImage: "circle.circle", title: L("Munten"),
                                   text: L("1 munt per 10 minuten en \(Rewards.achievementCoins) per prestatie."))
                        FeatureRow(systemImage: "cup.and.saucer", title: L("Pauzetegoed"),
                                   text: L("10 minuten per 50 minuten focus. Te gebruiken tijdens een blok, niet in strikte modus."))
                        FeatureRow(systemImage: "snowflake", title: L("Streak-freeze"),
                                   text: L("Elke 7 dagen streak één freeze (max \(Streaks.maxFreezes)). Die redt je streak als je een dag mist."))
                    }
                    .padding(.top, Theme.Spacing.xs)
                }

                Card(title: L("Prestaties")) {
                    Text("\(store.profile.achievements.count) van \(Achievement.allCases.count) behaald")
                        .font(.subheadline).foregroundStyle(.secondary).monospacedDigit()
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 140), spacing: Theme.Spacing.s)],
                              spacing: Theme.Spacing.s) {
                        ForEach(Achievement.allCases) { a in
                            achievementTile(a, unlocked: store.profile.achievements.contains(a.rawValue))
                        }
                    }
                    .padding(.top, Theme.Spacing.xs)
                }

                Card(title: L("Tint")) {
                    Text("Kies de tint van knoppen en voortgang. Nieuwe tinten koop je met munten.")
                        .font(.subheadline).foregroundStyle(.secondary)
                    ForEach(AppTheme.all) { theme in
                        Divider()
                        themeRow(theme)
                    }
                }
            }
            .navigationTitle(L("Beloningen"))
            .toolbar {
                ToolbarItem(placement: .primaryAction) { FriendsToolbarButton() }
            }
        }
    }

    private func achievementTile(_ a: Achievement, unlocked: Bool) -> some View {
        VStack(spacing: Theme.Spacing.xs) {
            Image(systemName: unlocked ? a.symbol : "lock")
                .font(.title2)
                .foregroundStyle(unlocked ? AnyShapeStyle(.primary) : AnyShapeStyle(.tertiary))
                .frame(height: 30)
            Text(a.title).font(.footnote.weight(.semibold)).multilineTextAlignment(.center)
                .foregroundStyle(unlocked ? .primary : .secondary)
            Text(a.detail).font(.caption).foregroundStyle(.secondary).multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, minHeight: 104)
        .padding(Theme.Spacing.s)
        .background(Theme.Colors.fill.opacity(unlocked ? 1 : 0.5),
                    in: RoundedRectangle(cornerRadius: Theme.Radius.control, style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityValue(unlocked ? L("Behaald") : L("Nog niet behaald"))
    }

    private func themeRow(_ theme: AppTheme) -> some View {
        let owned = store.profile.ownedThemes.contains(theme.id)
        let inUse = store.profile.themeID == theme.id
        return HStack(spacing: Theme.Spacing.m) {
            // Dunne rand, zodat ook een lichte of donkere tint op elk vlak zichtbaar is.
            Circle().fill(theme.color)
                .overlay(Circle().strokeBorder(Theme.Colors.separator, lineWidth: 1))
                .frame(width: 22, height: 22)
                .accessibilityHidden(true)
            Text(theme.name)
            Spacer()
            if inUse {
                Image(systemName: "checkmark").foregroundStyle(.tint).font(.body.weight(.semibold))
                    .accessibilityLabel("In gebruik")
            } else if owned {
                Button("Gebruik") {
                    Haptics.selection()
                    store.updateProfile { $0.themeID = theme.id }
                }
                .buttonStyle(.bordered).buttonBorderShape(.capsule).tint(.primary)
            } else {
                Button {
                    Haptics.success()
                    store.buy(theme)
                } label: {
                    Text("\(theme.price) munten").monospacedDigit()
                }
                .buttonStyle(.bordered).buttonBorderShape(.capsule).tint(.primary)
                .disabled(store.profile.coins < theme.price)
            }
        }
        .frame(minHeight: Theme.Size.minTapTarget)
    }
}
