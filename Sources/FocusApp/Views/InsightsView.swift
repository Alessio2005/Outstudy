import Charts
import SwiftUI

struct InsightsView: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var plus: PlusStore

    private struct DayMinutes: Identifiable {
        let date: Date
        let minutes: Int
        let isToday: Bool
        var id: Date { date }
    }

    private var lastSevenDays: [DayMinutes] {
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        return (0..<7).reversed().compactMap { offset in
            guard let day = cal.date(byAdding: .day, value: -offset, to: today) else { return nil }
            return DayMinutes(date: day, minutes: store.minutes(on: day), isToday: offset == 0)
        }
    }

    private struct SubjectMinutes: Identifiable {
        let subject: String
        let minutes: Int
        var id: String { subject }
    }

    private var perSubject: [SubjectMinutes] {
        var totals: [String: Int] = [:]
        for s in store.sessions {
            totals[s.subject.isEmpty ? L("Overig") : s.subject, default: 0] += s.focusedMinutes
        }
        return totals.map { SubjectMinutes(subject: $0.key, minutes: $0.value) }.sorted { $0.minutes > $1.minutes }
    }

    private var weekMinutes: Int { lastSevenDays.reduce(0) { $0 + $1.minutes } }
    private var totalAttempts: Int { store.sessions.reduce(0) { $0 + $1.attempts } }

    var body: some View {
        NavigationStack {
            ScrollScreen {
                FirstWeekOfferCard()

                MetricRow(metrics: [
                    Metric(value: formatMinutes(weekMinutes), label: L("deze week")),
                    Metric(value: "\(store.completedCount)", label: L("blokken af")),
                    Metric(value: "\(totalAttempts)", label: L("pogingen")),
                ])

                Card(title: L("Minuten per dag")) {
                    Chart(lastSevenDays) { day in
                        BarMark(
                            x: .value("Dag", day.date, unit: .day),
                            y: .value("Minuten", day.minutes)
                        )
                        // Monochroom: vandaag in inkt, de andere dagen in grijs (secondaryLabel,
                        // minstens 3:1 tegen de kaart). Vandaag krijgt ook een waardelabel, zodat de
                        // betekenis niet alleen van kleur afhangt (HIG › Charts › Color).
                        .foregroundStyle(day.isToday ? AnyShapeStyle(.tint) : AnyShapeStyle(Color(uiColor: .secondaryLabel)))
                        .cornerRadius(Theme.Radius.small / 2)
                        .annotation(position: .top, alignment: .center) {
                            Text(day.isToday ? String(day.minutes) : "")
                                .font(.caption2.weight(.semibold))
                                .monospacedDigit()
                                .foregroundStyle(.primary)
                        }
                        .accessibilityLabel(day.date.formatted(Date.FormatStyle().weekday(.wide).locale(AppLanguage.locale)))
                        .accessibilityValue(L("\(day.minutes) min", comment: "Duur in minuten, kort"))
                        RuleMark(y: .value("Streakdoel", Streaks.dailyMinutes))
                            .foregroundStyle(Color(uiColor: .secondaryLabel))
                            .lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 3]))
                    }
                    .chartXAxis {
                        AxisMarks(values: .stride(by: .day)) { _ in
                            AxisValueLabel(format: .dateTime.weekday(.narrow))
                        }
                    }
                    .chartYAxis {
                        AxisMarks(position: .trailing) { _ in
                            AxisGridLine()
                            AxisValueLabel()
                        }
                    }
                    .frame(height: 180)
                    .padding(.top, Theme.Spacing.xs)
                    Text("Stippellijn: streakdoel van \(Streaks.dailyMinutes) minuten per dag.")
                        .font(.footnote).foregroundStyle(.secondary)
                }

                PersonalInsightsCard()
                TrendsCard()
                GoalsInsightCard()

                if !perSubject.isEmpty {
                    Card(title: L("Per vak")) {
                        ForEach(Array(perSubject.enumerated()), id: \.element.id) { index, item in
                            if index > 0 { Divider() }
                            LabeledContent(item.subject) {
                                Text(formatMinutes(item.minutes)).monospacedDigit()
                            }
                            .padding(.vertical, Theme.Spacing.xxs)
                        }
                    }
                }

                Card(title: L("Geschiedenis")) {
                    if store.sessions.isEmpty {
                        EmptyStateView(systemImage: "clock",
                                       title: L("Nog geen blokken"),
                                       message: L("Je afgeronde studieblokken verschijnen hier."))
                    } else {
                        ForEach(Array(visibleHistory.prefix(30).enumerated()), id: \.element.id) { index, s in
                            if index > 0 { Divider() }
                            HistoryRow(session: s)
                        }
                        if plus.isPlus, store.sessions.count > 30 {
                            Divider()
                            NavigationLink { FullHistoryView() } label: {
                                Label("Alle \(store.sessions.count) blokken", systemImage: "list.bullet")
                                    .frame(maxWidth: .infinity, minHeight: Theme.Size.minTapTarget, alignment: .leading)
                            }
                        } else if !plus.isPlus, hiddenOlderCount > 0 {
                            Divider()
                            // Gratis: de laatste weken. Oudere blokken blijven bewaard en zitten in de export.
                            Button { plus.offer(.lockedInsight) } label: {
                                Label("\(hiddenOlderCount) oudere blokken bekijk je met Plus", systemImage: "lock.fill")
                                    .font(.subheadline)
                                    .frame(maxWidth: .infinity, minHeight: Theme.Size.minTapTarget, alignment: .leading)
                            }
                        }
                    }
                }

                Text("Schermtijd per app zie je in iOS-instellingen > Schermtijd. Apple geeft die cijfers niet direct aan apps.")
                    .font(.footnote).foregroundStyle(.secondary)
                    .padding(.horizontal, Theme.Spacing.xs)
            }
            .navigationTitle(L("Inzicht"))
        }
    }

    /// Gratis: blokken van de laatste `PlusConfig.freeHistoryDays` dagen. Plus: alles.
    private var visibleHistory: [StudySession] {
        guard !plus.isPlus else { return store.sessions }
        let cutoff = Calendar.current.date(byAdding: .day, value: -PlusConfig.freeHistoryDays, to: Date()) ?? .distantPast
        return store.sessions.filter { $0.startedAt >= cutoff }
    }

    private var hiddenOlderCount: Int { store.sessions.count - visibleHistory.count }
}
