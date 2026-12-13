import SwiftUI

/// Voortgang: seizoen met seizoenskaart, weekritme, level, attributen, records en prestaties.
/// Vervangt het oude Beloningen-scherm (munten, tinten en streak-freezes zijn geschrapt).
struct ProgressScreen: View {
    @EnvironmentObject private var store: AppStore
    @State private var showSettings = false

    private var xpToNext: Int { max(Rewards.xpForLevel(store.level + 1) - store.profile.xp, 0) }
    /// Besluit 11-12: de seizoenskaart is een raster. Ringen bewaren we voor een later deelbaar eindoverzicht.
    private var mapStyle: SeasonMapStyle { .mosaic }

    var body: some View {
        ScrollScreen {
            if !store.currentSeason.confirmed {
                NoticeCard(systemImage: "calendar.badge.clock",
                           title: L("Stel je seizoen in"),
                           message: L("Een seizoen loopt gelijk met je onderwijsperiode. Kies wanneer hij begon en hoeveel uur je wilt studeren."),
                           actionTitle: L("Instellen")) {
                    showSettings = true
                }
            }

            SeasonCard(season: store.currentSeason, map: store.seasonMap, style: mapStyle)

            WeekRhythmCard(week: store.thisWeek)

            NavigationLink { InsightsView() } label: {
                Card {
                    HStack {
                        Label {
                            VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                                Text("Inzicht").font(.headline)
                                Text("Grafieken per dag en vak, pogingen en je geschiedenis.")
                                    .font(.footnote).foregroundStyle(.secondary)
                            }
                        } icon: {
                            Image(systemName: "chart.bar")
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

            Card(title: L("Level")) {
                HStack(spacing: Theme.Spacing.l) {
                    LevelBadge(level: store.level, progress: Rewards.levelProgress(xp: store.profile.xp))
                        .frame(width: 64, height: 64)
                    VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                        Text(Rewards.levelName(store.level)).font(.headline)
                        ProgressView(value: Rewards.levelProgress(xp: store.profile.xp))
                            .accessibilityLabel(L("Voortgang naar level \(store.level + 1)"))
                        Text("Nog \(xpToNext) XP tot level \(store.level + 1)")
                            .font(.footnote).foregroundStyle(.secondary).monospacedDigit()
                    }
                }
                Text("1 XP per gefocuste minuut met blokkade, tot 6 uur per dag. Haal je je weekdoel, dan krijg je \(XPRules.weekGoalBonus) XP extra. Je level daalt nooit.")
                    .font(.footnote).foregroundStyle(.secondary)
            }

            AttributesCard()

            RecordsCard(records: store.records)

            achievements

            if !store.profile.pastSeasons.isEmpty {
                Card(title: L("Eerdere seizoenen")) {
                    ForEach(Array(store.profile.pastSeasons.reversed().enumerated()), id: \.element.id) { index, season in
                        if index > 0 { Divider() }
                        LabeledContent {
                            Text(L("\(formatHours(season.minutes)) van \(formatHours(season.goalMinutes))", comment: "Weekdoel, bijv. 6 u 20 m van 10 u"))
                                .monospacedDigit()
                        } label: {
                            Label(season.name.isEmpty ? L("Seizoen \(season.id)", comment: "Standaardnaam, bijv. Seizoen 2") : season.name,
                                  systemImage: season.goalReached ? "flag.checkered" : "square.grid.3x3")
                        }
                        .font(.subheadline)
                        .padding(.vertical, Theme.Spacing.xxs)
                    }
                }
            }
        }
        .navigationTitle(L("Voortgang"))
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    showSettings = true
                } label: {
                    Label(L("Doelen"), systemImage: "slider.horizontal.3")
                }
                .accessibilityHint(L("Pas je seizoen en weekdoel aan"))
            }
        }
        .sheet(isPresented: $showSettings) {
            ProgressSettingsView(settings: store.profile.progress, season: store.currentSeason)
        }
    }

    /// Prestaties per seizoen: nieuwste seizoen eerst, daarna "Vóór de seizoenen".
    private var achievements: some View {
        let earned = Achievement.allCases.filter { store.profile.achievements.contains($0.rawValue) }
        let open = Achievement.allCases.filter { !store.profile.achievements.contains($0.rawValue) }
        let groups = Dictionary(grouping: earned) { store.profile.achievementSeasons[$0.rawValue] ?? 0 }
        return Card(title: L("Prestaties")) {
            Text("\(earned.count) van \(Achievement.allCases.count) behaald")
                .font(.subheadline).foregroundStyle(.secondary).monospacedDigit()
            ForEach(groups.keys.sorted(by: >), id: \.self) { seasonID in
                Text(seasonID == 0 ? L("Vóór de seizoenen") : seasonName(seasonID))
                    .font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
                    .padding(.top, Theme.Spacing.s)
                grid(groups[seasonID] ?? [], unlocked: true)
            }
            if !open.isEmpty {
                Text("Nog te behalen")
                    .font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
                    .padding(.top, Theme.Spacing.s)
                grid(open, unlocked: false)
            }
        }
    }

    private func seasonName(_ id: Int) -> String {
        if id == store.currentSeason.id { return store.currentSeason.displayName }
        if let past = store.profile.pastSeasons.first(where: { $0.id == id }), !past.name.isEmpty { return past.name }
        return L("Seizoen \(id)", comment: "Standaardnaam, bijv. Seizoen 2")
    }

    private func grid(_ items: [Achievement], unlocked: Bool) -> some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 140), spacing: Theme.Spacing.s)], spacing: Theme.Spacing.s) {
            ForEach(items) { a in
                AchievementTile(achievement: a, unlocked: unlocked)
            }
        }
    }
}

struct AchievementTile: View {
    let achievement: Achievement
    let unlocked: Bool

    var body: some View {
        VStack(spacing: Theme.Spacing.xs) {
            Image(systemName: unlocked ? achievement.symbol : "lock")
                .font(.title2)
                .foregroundStyle(unlocked ? AnyShapeStyle(.primary) : AnyShapeStyle(.tertiary))
                .frame(height: 30)
            Text(achievement.title).font(.footnote.weight(.semibold)).multilineTextAlignment(.center)
                .foregroundStyle(unlocked ? .primary : .secondary)
            Text(achievement.detail).font(.caption).foregroundStyle(.secondary).multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, minHeight: 104)
        .padding(Theme.Spacing.s)
        .background(Theme.Colors.fill.opacity(unlocked ? 1 : 0.5),
                    in: RoundedRectangle(cornerRadius: Theme.Radius.control, style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityValue(unlocked ? L("Behaald") : L("Nog niet behaald"))
    }
}

// MARK: - Doelen en seizoen instellen

struct ProgressSettingsView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    @State var settings: ProgressSettings
    @State var season: Season

    private var weekdays: [Int] {
        // Maandag eerst (ISO), als `Calendar`-weekdag 2...7, 1.
        [2, 3, 4, 5, 6, 7, 1]
    }

    private func weekdayName(_ weekday: Int) -> String {
        var cal = Calendar(identifier: .gregorian)
        cal.locale = AppLanguage.locale
        return cal.standaloneWeekdaySymbols[(weekday - 1) % 7].capitalized(with: AppLanguage.locale)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Stepper(value: Binding(get: { settings.weeklyGoalMinutes / 60 },
                                           set: { settings.weeklyGoalMinutes = $0 * 60 }),
                            in: 1...40) {
                        LabeledContent(L("Weekdoel"), value: formatHours(settings.weeklyGoalMinutes))
                    }
                    Stepper(value: $settings.rhythmTargetDays, in: ProgressSettings.rhythmRange) {
                        LabeledContent(L("Weekritme"), value: L("\(settings.rhythmTargetDays) van 7 dagen", comment: "Weekritme-doel"))
                    }
                } header: {
                    Text("Deze week")
                } footer: {
                    Text("Je ritme is het aantal dagen dat je studeert of bewust rust. Een gemiste dag breekt niets.")
                }

                Section {
                    ForEach(weekdays, id: \.self) { day in
                        Button {
                            Haptics.selection()
                            if settings.restWeekdays.contains(day) { settings.restWeekdays.remove(day) } else { settings.restWeekdays.insert(day) }
                        } label: {
                            HStack {
                                Text(weekdayName(day)).foregroundStyle(.primary)
                                Spacer()
                                if settings.restWeekdays.contains(day) {
                                    Image(systemName: "checkmark").foregroundStyle(.tint).fontWeight(.semibold)
                                }
                            }
                        }
                        .accessibilityAddTraits(settings.restWeekdays.contains(day) ? .isSelected : [])
                    }
                } header: {
                    Text("Rustdagen")
                } footer: {
                    Text("Een rustdag telt mee voor je weekritme.")
                }

                Section {
                    TextField(L("Naam (bijv. Periode 2)"), text: $season.name)
                        .textInputAutocapitalization(.sentences)
                    DatePicker(L("Begonnen op"), selection: $season.start, displayedComponents: .date)
                    Picker(L("Lengte"), selection: $season.weeks) {
                        ForEach(Season.weekRange, id: \.self) { weeks in
                            Text(L("\(weeks) weken", comment: "Lengte van een seizoen")).tag(weeks)
                        }
                    }
                    Stepper(value: Binding(get: { season.goalMinutes / 60 },
                                           set: { season.goalMinutes = $0 * 60 }),
                            in: 5...600, step: 5) {
                        LabeledContent(L("Seizoensdoel"), value: formatHours(season.goalMinutes))
                    }
                } header: {
                    Text("Seizoen")
                } footer: {
                    Text("Een seizoen is één onderwijsperiode van 8 tot 10 weken. De laatste week is je toetsweek. Daarna begint vanzelf een nieuw seizoen.")
                }
            }
            .navigationTitle(L("Doelen"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L("Annuleer")) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(L("Bewaar")) {
                        Haptics.success()
                        store.updateProgress(settings: settings, season: season)
                        dismiss()
                    }
                    .confirmationTint()
                }
            }
        }
    }
}
