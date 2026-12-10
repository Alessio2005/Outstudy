import Charts
import SwiftUI

struct InsightsView: View {
    @EnvironmentObject private var store: AppStore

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
                // Level en prestaties (stonden op Vandaag en in Meer).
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
                        ForEach(Array(store.sessions.prefix(30).enumerated()), id: \.element.id) { index, s in
                            if index > 0 { Divider() }
                            historyRow(s)
                        }
                    }
                }

                Text("Schermtijd per app zie je in iOS-instellingen > Schermtijd. Apple geeft die cijfers niet direct aan apps.")
                    .font(.footnote).foregroundStyle(.secondary)
                    .padding(.horizontal, Theme.Spacing.xs)
            }
            .navigationTitle(L("Voortgang"))
            .profileToolbar()
        }
    }

    private func historyDetail(_ s: StudySession) -> String {
        let date = s.startedAt.formatted(Date.FormatStyle(date: .abbreviated, time: .shortened).locale(AppLanguage.locale))
        var parts = [date, L("\(s.focusedMinutes) min", comment: "Duur in minuten, kort")]
        if !s.subject.isEmpty { parts.append(s.subject) }
        if s.scheduled { parts.append(L("vaste tijd", comment: "Blok dat vanzelf startte door een vaste studietijd")) }
        return parts.joined(separator: " · ")
    }

    private func historyRow(_ s: StudySession) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: Theme.Spacing.m) {
            Image(systemName: s.completed ? "checkmark.circle.fill" : "xmark.circle")
                .foregroundStyle(s.completed ? .primary : .secondary)
                .accessibilityLabel(s.completed ? L("Afgerond") : L("Gestopt"))
            VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                Text(s.task).font(.subheadline.weight(.medium))
                Text(historyDetail(s))
                    .font(.footnote).foregroundStyle(.secondary)
            }
            Spacer(minLength: Theme.Spacing.s)
            if s.reward.xp > 0 {
                Text("+\(s.reward.xp) XP").font(.footnote.weight(.medium)).foregroundStyle(.secondary).monospacedDigit()
            }
        }
        .padding(.vertical, Theme.Spacing.xs)
        .accessibilityElement(children: .combine)
    }
}
