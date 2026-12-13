import Charts
import SwiftUI

// Plus-onderdelen van het tabblad Inzicht: persoonlijke inzichten, trends, doelen per vak en de
// volledige geschiedenis. Voor gratis gebruikers tonen de inzichten en trends hun ECHTE eigen
// gegevens, vervaagd, met één knop naar de betaalmuur (moment "vervaagd inzicht").

// MARK: - Vervaagd

/// Toont de inhoud vervaagd met een slotje. Tik = betaalmuur. VoiceOver leest alleen de titel en
/// de uitleg, niet de vervaagde getallen.
struct LockedInsightCard<Content: View>: View {
    let title: String
    let teaser: String
    @ViewBuilder var content: Content
    @EnvironmentObject private var plus: PlusStore

    var body: some View {
        Button { plus.offer(.lockedInsight) } label: {
            Card(title: title) {
                ZStack {
                    content
                        .blur(radius: 8)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                    VStack(spacing: Theme.Spacing.s) {
                        Image(systemName: "lock.fill").font(.title3)
                        Text(teaser)
                            .font(.subheadline)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                        Text("Bekijk met Plus")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Theme.Colors.onAccent)
                            .padding(.horizontal, Theme.Spacing.l)
                            .frame(minHeight: Theme.Size.minTapTarget)
                            .background(Theme.Colors.accent, in: Capsule())
                    }
                    .padding(Theme.Spacing.m)
                    .background(Theme.Colors.surface.opacity(0.9), in: RoundedRectangle(cornerRadius: Theme.Radius.control, style: .continuous))
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: title + ". " + teaser)) // l10n-ok: al vertaald
        .accessibilityHint(L("Opent Outstudy Plus"))
        .accessibilityAddTraits(.isButton)
    }
}

// MARK: - Eerste weekoverzicht (moment a)

/// Na de eerste week met genoeg blokken: één rustige kaart met een knop naar Plus. Wegklikken =
/// nooit meer (hooguit één keer per moment).
struct FirstWeekOfferCard: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var plus: PlusStore
    @State private var dismissed = false

    var body: some View {
        if !plus.isPlus, !dismissed, !plus.hasShown(.weeklyOverview),
           PersonalInsights.firstWeekReached(store.sessions) {
            Card {
                HStack(alignment: .top) {
                    Text("Je eerste week zit erop")
                        .font(Theme.Typography.sectionTitle)
                        .accessibilityAddTraits(.isHeader)
                    Spacer(minLength: Theme.Spacing.s)
                    Button {
                        plus.markShown(.weeklyOverview)
                        dismissed = true
                    } label: {
                        Image(systemName: "xmark")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(.secondary)
                            .frame(minWidth: Theme.Size.minTapTarget, minHeight: Theme.Size.minTapTarget)
                    }
                    .accessibilityLabel(L("Verberg"))
                }
                Text("\(store.completedCount) blokken afgerond, samen \(formatMinutes(store.totalMinutes)). Met Plus zie je wanneer jij het best studeert.")
                    .font(.subheadline).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Button("Bekijk Plus") { plus.offer(.weeklyOverview) }
                    .compactPrimaryButtonStyle()
                    .frame(minHeight: Theme.Size.minTapTarget)
            }
        }
    }
}

// MARK: - Persoonlijke inzichten

struct PersonalInsightsCard: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var plus: PlusStore

    var body: some View {
        let readiness = PersonalInsights.readiness(store.sessions)
        if !readiness.isReady {
            Card(title: L("Persoonlijke inzichten")) {
                Text("Nog \(readiness.blocksToGo) blokken, dan ziet Outstudy wanneer jij het best studeert.")
                    .font(.subheadline).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                ProgressView(value: Double(min(readiness.completed, readiness.neededCompleted)),
                             total: Double(readiness.neededCompleted))
                    .tint(Theme.Colors.accent)
                    .accessibilityLabel(L("Voortgang naar je eerste inzicht"))
            }
        } else if plus.isPlus {
            Card(title: L("Persoonlijke inzichten")) { InsightContent(sessions: store.sessions) }
        } else {
            LockedInsightCard(title: L("Persoonlijke inzichten"),
                              teaser: L("Je gegevens laten al zien wanneer je het best studeert.")) {
                InsightContent(sessions: store.sessions)
            }
        }
    }
}

/// Beste dagdeel en sterkste dag, met een grafiek per dagdeel. Gelijk voor Plus en vervaagd.
private struct InsightContent: View {
    let sessions: [StudySession]

    var body: some View {
        let slots = PersonalInsights.slots(sessions)
        let best = PersonalInsights.bestTime(sessions)
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            if let best {
                Text("Je beste dagdeel: \(best.best.part.name) (\(best.best.part.hours) uur). Gemiddeld \(best.best.averageMinutes) min per blok, \(PaywallText.percent(best.percentAboveAverage)) langer dan je gemiddelde.")
                    .font(.body)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Text("Je studeert nog vooral op één moment van de dag. Probeer ook eens een ander dagdeel, dan kan Outstudy vergelijken.")
                    .font(.body)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Chart(slots) { slot in
                BarMark(x: .value("Dagdeel", slot.part.name), y: .value("Minuten", slot.averageMinutes))
                    .foregroundStyle(slot.part == best?.best.part ? AnyShapeStyle(.tint) : AnyShapeStyle(Color(uiColor: .secondaryLabel)))
                    .cornerRadius(Theme.Radius.small / 2)
                    .annotation(position: .top) {
                        Text(String(slot.averageMinutes)).font(.caption2).monospacedDigit()
                    }
                    .accessibilityLabel(slot.part.name)
                    .accessibilityValue(L("gemiddeld \(slot.averageMinutes) min per blok"))
            }
            .chartYAxis(.hidden)
            .frame(height: 140)
            if let day = PersonalInsights.bestWeekday(sessions) {
                Label {
                    Text("Sterkste dag: \(PersonalInsights.weekdayName(day.weekday)), gemiddeld \(day.averageMinutes) min per blok.")
                } icon: {
                    Image(systemName: "calendar")
                }
                .font(.subheadline)
            }
            SleepFocusRow(sessions: sessions)
        }
    }
}

/// Slaap × focus, alleen zichtbaar met Apple Health gekoppeld en genoeg blokken. Wordt op de iPhone
/// berekend en niet bewaard; het is een beschrijving van jouw gegevens, geen oorzaak of oordeel.
private struct SleepFocusRow: View {
    let sessions: [StudySession]
    @EnvironmentObject private var energy: EnergyStore

    var body: some View {
        Group {
            if let pattern = energy.pattern {
                VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                    Label(L("Na 7 uur slaap of meer focus je gemiddeld \(pattern.longerNightAverage) min per blok, na een kortere nacht \(pattern.shorterNightAverage) min.", comment: "Slaap en focus"),
                          systemImage: "bed.double")
                        .font(.subheadline)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(L("Een patroon in jouw eigen gegevens van de laatste weken, geen oorzaak of advies. Dit blijft op je iPhone."))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .task(id: sessions.count) { await energy.loadPattern(sessions: sessions) }
    }
}

// MARK: - Trends

struct TrendsCard: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var plus: PlusStore

    var body: some View {
        // Trends hebben pas zin met minstens twee weken aan blokken.
        let totals = PersonalInsights.weeklyTotals(store.sessions)
        if totals.filter({ $0.minutes > 0 }).count >= 2 {
            if plus.isPlus {
                Card(title: L("Trends")) { TrendContent(totals: totals) }
            } else {
                LockedInsightCard(title: L("Trends"), teaser: L("Zie hoe je studietijd per week verandert.")) {
                    TrendContent(totals: totals)
                }
            }
        }
    }
}

private struct TrendContent: View {
    let totals: [PersonalInsights.WeekTotal]

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            if let trend = PersonalInsights.monthTrend(totals) {
                Text(trend >= 0
                     ? L("De laatste 4 weken studeerde je \(PaywallText.percent(trend)) meer dan de 4 weken daarvoor.")
                     : L("De laatste 4 weken studeerde je \(PaywallText.percent(-trend)) minder dan de 4 weken daarvoor."))
                    .font(.body)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Text("Minuten per week, de laatste 12 weken.").font(.subheadline).foregroundStyle(.secondary)
            }
            Chart(totals) { week in
                BarMark(x: .value("Week", week.weekStart, unit: .weekOfYear), y: .value("Minuten", week.minutes))
                    .foregroundStyle(.tint)
                    .cornerRadius(Theme.Radius.small / 2)
                    .accessibilityLabel(week.weekStart.formatted(Date.FormatStyle().day().month(.abbreviated).locale(AppLanguage.locale)))
                    .accessibilityValue(formatMinutes(week.minutes))
            }
            .chartXAxis {
                AxisMarks(values: .stride(by: .weekOfYear, count: 3)) { _ in
                    AxisValueLabel(format: .dateTime.day().month(.abbreviated))
                }
            }
            .chartYAxis {
                AxisMarks(position: .trailing) { _ in
                    AxisGridLine()
                    AxisValueLabel()
                }
            }
            .frame(height: 160)
        }
    }
}

// MARK: - Doelen per vak

struct GoalsInsightCard: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var plan: StudyPlanStore
    @EnvironmentObject private var plus: PlusStore

    var body: some View {
        if plus.isPlus, !plan.goals.isEmpty {
            Card(title: L("Doelen deze week")) {
                ForEach(Array(plan.goals.enumerated()), id: \.element.id) { index, goal in
                    if index > 0 { Divider() }
                    GoalRow(goal: goal, minutes: GoalProgress.minutesThisWeek(subject: goal.subject, sessions: store.sessions))
                }
            }
        }
    }
}

// MARK: - Volledige geschiedenis

/// Alle blokken, per maand gegroepeerd (Plus).
struct FullHistoryView: View {
    @EnvironmentObject private var store: AppStore

    private struct Month: Identifiable {
        let start: Date
        let sessions: [StudySession]
        var id: Date { start }
    }

    private var months: [Month] {
        let cal = Calendar.current
        let groups = Dictionary(grouping: store.sessions) { cal.dateInterval(of: .month, for: $0.startedAt)?.start ?? $0.startedAt }
        return groups.map { Month(start: $0.key, sessions: $0.value.sorted { $0.startedAt > $1.startedAt }) }
            .sorted { $0.start > $1.start }
    }

    var body: some View {
        List {
            ForEach(months) { month in
                Section {
                    ForEach(month.sessions) { s in
                        HistoryRow(session: s)
                    }
                } header: {
                    Text(verbatim: month.start.formatted(Date.FormatStyle().month(.wide).year().locale(AppLanguage.locale)))
                } footer: {
                    Text("Blokken: \(month.sessions.count) · \(formatMinutes(month.sessions.reduce(0) { $0 + $1.focusedMinutes }))")
                }
            }
        }
        .navigationTitle(L("Alle blokken"))
    }
}

/// Eén blok in de geschiedenis (gedeeld door Inzicht en de volledige geschiedenis).
struct HistoryRow: View {
    let session: StudySession

    private var detail: String {
        let s = session
        let date = s.startedAt.formatted(Date.FormatStyle(date: .abbreviated, time: .shortened).locale(AppLanguage.locale))
        var parts = [date, L("\(s.focusedMinutes) min", comment: "Duur in minuten, kort")]
        if !s.subject.isEmpty { parts.append(s.subject) }
        if s.scheduled { parts.append(L("vaste tijd", comment: "Blok dat vanzelf startte door een vaste studietijd")) }
        return parts.joined(separator: " · ")
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: Theme.Spacing.m) {
            Image(systemName: session.completed ? "checkmark.circle.fill" : "xmark.circle")
                .foregroundStyle(session.completed ? .primary : .secondary)
                .accessibilityLabel(session.completed ? L("Afgerond") : L("Gestopt"))
            VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                Text(session.task).font(.subheadline.weight(.medium))
                Text(detail).font(.footnote).foregroundStyle(.secondary)
            }
            Spacer(minLength: Theme.Spacing.s)
            if session.reward.xp > 0 {
                Text("+\(session.reward.xp) XP").font(.footnote.weight(.medium)).foregroundStyle(.secondary).monospacedDigit()
            }
        }
        .padding(.vertical, Theme.Spacing.xs)
        .accessibilityElement(children: .combine)
    }
}
