import SwiftUI

// Kaarten voor weekritme, seizoen, attributen en records. Monochroom: inkt op het systeemvlak,
// betekenis nooit alleen via kleur (elke dag heeft een VoiceOver-label en een vorm).

// MARK: - Opmaak

/// Uren voor doelen: "10 u", of "6 u 20 m" als er minuten bij zijn.
func formatHours(_ minutes: Int) -> String {
    minutes % 60 == 0 && minutes >= 60 ? L("\(minutes / 60) u", comment: "Duur in hele uren, kort") : formatMinutes(minutes)
}

private func weekdayName(_ date: Date, wide: Bool = false) -> String {
    date.formatted(Date.FormatStyle().weekday(wide ? .wide : .narrow).locale(AppLanguage.locale))
}

private func dayAccessibility(_ day: ProgressDay) -> String {
    var parts = [day.date.formatted(Date.FormatStyle().weekday(.wide).day().month(.wide).locale(AppLanguage.locale))]
    if day.minutes > 0 { parts.append(formatMinutes(day.minutes)) }
    if day.isRestDay && !day.studied { parts.append(L("rustdag")) }
    if day.isToday { parts.append(L("vandaag")) }
    if day.isFuture && !day.isRestDay { parts.append(L("nog niet")) }
    return parts.joined(separator: ", ")
}

// MARK: - Weekritme

/// Deze week: weekdoel in uren en het ritme ("4 van 5 dagen"). Een gemiste dag breekt niets.
struct WeekRhythmCard: View {
    let week: WeekSummary
    var showsTitle = true

    var body: some View {
        Card(title: showsTitle ? L("Deze week") : nil) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                    Text(L("\(week.rhythmDays) van \(week.rhythmTarget) dagen", comment: "Weekritme, bijv. 4 van 5 dagen"))
                        .font(.title3.weight(.semibold)).monospacedDigit()
                    Text("Weekritme").font(.footnote).foregroundStyle(.secondary)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: Theme.Spacing.xxs) {
                    Text(L("\(formatMinutes(week.minutes)) van \(formatHours(week.goalMinutes))", comment: "Weekdoel, bijv. 6 u 20 m van 10 u"))
                        .font(.subheadline.weight(.semibold)).monospacedDigit()
                    Text("Weekdoel").font(.footnote).foregroundStyle(.secondary)
                }
            }
            .accessibilityElement(children: .combine)

            ProgressView(value: week.goalProgress)
                .accessibilityLabel(L("Weekdoel"))
                .accessibilityValue(L("\(Int((week.goalProgress * 100).rounded())) procent"))

            HStack(spacing: 0) {
                ForEach(week.days) { day in
                    VStack(spacing: Theme.Spacing.xs) {
                        Text(weekdayName(day.date))
                            .font(.caption2.weight(day.isToday ? .bold : .regular))
                            .foregroundStyle(day.isToday ? .primary : .secondary)
                        WeekDayMark(day: day)
                            .frame(width: 26, height: 26)
                    }
                    .frame(maxWidth: .infinity)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(dayAccessibility(day))
                }
            }
            .padding(.top, Theme.Spacing.xs)

            Text(footer).font(.footnote).foregroundStyle(.secondary)
        }
    }

    private var footer: String {
        if week.goalReached { return L("Weekdoel gehaald. Alles wat je nog doet is extra.") }
        if week.rhythmReached { return L("Je zit in je ritme deze week.") }
        return L("Rustdagen tellen mee. Een dag overslaan breekt niets.")
    }
}

/// Eén dag op de weekbalk: gevuld = gestudeerd, streepjesrand = rustdag, ring = vandaag.
struct WeekDayMark: View {
    let day: ProgressDay

    var body: some View {
        ZStack {
            if day.studied {
                Circle().fill(.tint)
                Image(systemName: "checkmark")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(Theme.Colors.onAccent)
            } else if day.isRestDay {
                Circle().strokeBorder(Theme.Colors.secondaryText, style: StrokeStyle(lineWidth: 1.5, dash: [2, 3]))
                Image(systemName: "moon")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            } else {
                Circle().fill(Theme.Colors.fill)
            }
            if day.isToday && !day.studied {
                Circle().strokeBorder(Color.primary, lineWidth: 1.5)
            }
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Seizoen

struct SeasonCard: View {
    let season: Season
    let map: SeasonMapData
    let style: SeasonMapStyle
    var now = Date()

    var body: some View {
        Card {
            HStack(alignment: .firstTextBaseline) {
                Text(season.displayName).font(Theme.Typography.sectionTitle).accessibilityAddTraits(.isHeader)
                Spacer()
                Text(L("Week \(season.weekNumber(now)) van \(season.weeks)", comment: "Seizoensweek, bijv. Week 3 van 10"))
                    .font(.subheadline).foregroundStyle(.secondary).monospacedDigit()
            }

            HStack(alignment: .firstTextBaseline) {
                Text(formatHours(map.minutes)).font(Theme.Typography.metric).monospacedDigit()
                Text(L("van \(formatHours(map.goalMinutes))", comment: "Seizoensdoel, bijv. van 100 u"))
                    .font(.subheadline).foregroundStyle(.secondary).monospacedDigit()
                Spacer()
                Text(L("\(map.studiedDays) dagen", comment: "Aantal studiedagen in dit seizoen"))
                    .font(.subheadline).foregroundStyle(.secondary).monospacedDigit()
            }
            .accessibilityElement(children: .combine)
            ProgressView(value: map.progress)
                .accessibilityLabel(L("Seizoensdoel"))
                .accessibilityValue(L("\(Int((map.progress * 100).rounded())) procent"))

            SeasonMapView(data: map, style: style)
                .padding(.top, Theme.Spacing.s)

            Label(examLine, systemImage: "flag")
                .font(.footnote).foregroundStyle(.secondary)
        }
    }

    private var examLine: String {
        if season.isExamWeek(now) {
            return L("Toetsweek: nog \(season.daysLeft(now)) dagen in dit seizoen.", comment: "Aftelling in de toetsweek")
        }
        let days = max(Calendar.current.dateComponents([.day], from: Calendar.current.startOfDay(for: now), to: season.examWeekStart()).day ?? 0, 0)
        return L("Toetsweek over \(days) dagen", comment: "Aftelling tot de toetsweek")
    }
}

extension Season {
    var displayName: String { name.isEmpty ? L("Seizoen \(id)", comment: "Standaardnaam, bijv. Seizoen 2") : name }
}

/// Seizoenskaart: één vakje per dag, één rij per week; de laatste rij is de toetsweek.
/// De stijl is verwisselbaar (`SeasonMapStyle`); het datamodel (`SeasonMapData`) blijft gelijk.
struct SeasonMapView: View {
    let data: SeasonMapData
    var style: SeasonMapStyle = .mosaic
    @ScaledMetric(relativeTo: .caption2) private var labelWidth: CGFloat = 18

    var body: some View {
        Grid(horizontalSpacing: 4, verticalSpacing: 4) {
            GridRow {
                Color.clear.frame(width: labelWidth, height: 1)
                ForEach(data.weeks.first ?? []) { day in
                    Text(weekdayName(day.date))
                        .font(.caption2).foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                }
            }
            .accessibilityHidden(true)
            ForEach(Array(data.weeks.enumerated()), id: \.offset) { index, week in
                GridRow {
                    Group {
                        if index == data.examWeekIndex {
                            Image(systemName: "flag.fill").font(.caption2)
                        } else {
                            Text("\(index + 1)").font(.caption2).monospacedDigit() // l10n-ok
                        }
                    }
                    .foregroundStyle(.secondary)
                    .frame(width: labelWidth)
                    ForEach(week) { day in
                        cell(day)
                            .aspectRatio(1, contentMode: .fit)
                            .frame(maxWidth: .infinity)
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(weekLabel(index: index, week: week))
            }
        }
    }

    /// Tekent één dag in de gekozen stijl. Een nieuwe stijl krijgt hier zijn eigen tak.
    @ViewBuilder
    private func cell(_ day: ProgressDay) -> some View {
        switch style {
        case .mosaic:
            RoundedRectangle(cornerRadius: 4, style: .continuous)
                .fill(fill(day))
                .overlay { restOrToday(day, shape: RoundedRectangle(cornerRadius: 4, style: .continuous)) }
        case .dots:
            ZStack {
                Circle().fill(Theme.Colors.fill).scaleEffect(0.35)
                if day.intensity > 0 {
                    Circle().fill(.tint).scaleEffect(0.35 + 0.65 * Double(day.intensity) / 4)
                }
                restOrToday(day, shape: Circle())
            }
        }
    }

    private func fill(_ day: ProgressDay) -> AnyShapeStyle {
        switch day.intensity {
        case 0: return AnyShapeStyle(Theme.Colors.fill.opacity(day.isFuture ? 0.5 : 1))
        case 1: return AnyShapeStyle(Color.accentColor.opacity(0.3))
        case 2: return AnyShapeStyle(Color.accentColor.opacity(0.5))
        case 3: return AnyShapeStyle(Color.accentColor.opacity(0.75))
        default: return AnyShapeStyle(Color.accentColor)
        }
    }

    @ViewBuilder
    private func restOrToday<S: InsettableShape>(_ day: ProgressDay, shape: S) -> some View {
        if day.isToday {
            shape.strokeBorder(Color.primary, lineWidth: 1.5)
        } else if day.isRestDay && !day.studied {
            shape.strokeBorder(Theme.Colors.secondaryText, style: StrokeStyle(lineWidth: 1, dash: [2, 2]))
        }
    }

    private func weekLabel(index: Int, week: [ProgressDay]) -> String {
        let minutes = week.reduce(0) { $0 + $1.minutes }
        let studied = week.filter(\.studied).count
        let name = index == data.examWeekIndex ? L("Toetsweek") : L("Week \(index + 1)", comment: "Week in het seizoen")
        return L("\(name): \(studied) dagen gestudeerd, \(formatMinutes(minutes))", comment: "VoiceOver per week op de seizoenskaart")
    }
}

// MARK: - Attributen

extension AttributeKind {
    var title: String {
        switch self {
        case .focus: return L("Focus")
        case .energy: return L("Energie")
        case .rhythm: return L("Ritme")
        }
    }

    var symbol: String {
        switch self {
        case .focus: return "scope"
        case .energy: return "bolt"
        case .rhythm: return "metronome"
        }
    }

    var explanation: String {
        switch self {
        case .focus: return L("Gefocuste minuten, bloklengte en afgemaakte blokken.")
        case .energy: return L("Regelmaat van slaap en beweging, uit Apple Health.")
        case .rhythm: return L("Hoe vaak je je weekritme en weekdoel haalt.")
        }
    }
}

/// Neutrale woorden: een lagere vorm is informatie, geen straf.
func attributeBandName(_ value: Int) -> String {
    switch Attributes.band(value) {
    case 0: return L("Opbouwen", comment: "Attribuut 0-24")
    case 1: return L("Op gang", comment: "Attribuut 25-49")
    case 2: return L("Stevig", comment: "Attribuut 50-74")
    default: return L("In vorm", comment: "Attribuut 75-100")
    }
}

struct AttributesCard: View {
    @EnvironmentObject private var store: AppStore

    private var kinds: [AttributeKind] {
        AttributeKind.allCases.filter { $0 != .energy || store.profile.progress.showEnergy }
    }

    var body: some View {
        Card(title: L("Attributen")) {
            Text("Je vorm van de laatste 4 weken. Je level daalt nooit.")
                .font(.footnote).foregroundStyle(.secondary)
            ForEach(Array(kinds.enumerated()), id: \.element) { index, kind in
                if index > 0 { Divider() }
                row(kind, value: store.attribute(kind))
            }
        }
    }

    private func row(_ kind: AttributeKind, value: Int?) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
            HStack {
                Label(kind.title, systemImage: kind.symbol).font(.body.weight(.semibold))
                Spacer()
                if let value {
                    Text(attributeBandName(value)).font(.subheadline).foregroundStyle(.secondary)
                }
            }
            if let value {
                ProgressView(value: Double(value), total: 100)
            }
            Text(value == nil ? emptyText(kind) : kind.explanation)
                .font(.footnote).foregroundStyle(.secondary)
        }
        .padding(.vertical, Theme.Spacing.xxs)
        .accessibilityElement(children: .combine)
        .accessibilityValue(value.map { "\(attributeBandName($0)), \($0) / 100" } ?? "") // l10n-ok
    }

    private func emptyText(_ kind: AttributeKind) -> String {
        kind == .energy
            ? L("Nog niet gekoppeld. Met Apple Health zie je hier je energie; Outstudy werkt ook zonder.")
            : L("Verschijnt na je eerste studieblok.")
    }
}

// MARK: - Records

extension RecordKind {
    var title: String {
        switch self {
        case .longestBlock: return L("Langste blok")
        case .bestWeek: return L("Beste week")
        case .bestSeason: return L("Beste seizoen")
        case .longestCleanBlock: return L("Langste blok zonder poging")
        }
    }

    var symbol: String {
        switch self {
        case .longestBlock: return "hourglass"
        case .bestWeek: return "calendar"
        case .bestSeason: return "square.grid.3x3"
        case .longestCleanBlock: return "sparkles"
        }
    }
}

struct RecordsCard: View {
    let records: PersonalRecords

    var body: some View {
        Card(title: L("Persoonlijke records")) {
            ForEach(Array(RecordKind.allCases.enumerated()), id: \.element) { index, kind in
                if index > 0 { Divider() }
                LabeledContent {
                    Text(records.value(kind) > 0 ? formatMinutes(records.value(kind)) : "–") // l10n-ok
                        .monospacedDigit()
                } label: {
                    Label(kind.title, systemImage: kind.symbol)
                }
                .font(.subheadline)
                .padding(.vertical, Theme.Spacing.xxs)
            }
        }
    }
}

// MARK: - Pauzevoorstel

/// Na 3 uur (bijna) aaneengesloten studie: een voorstel, geen blokkade.
struct BreakSuggestionCard: View {
    var body: some View {
        Card {
            Label {
                VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                    Text("Tijd voor een echte pauze").font(.subheadline.weight(.semibold))
                    Text("Je studeert al 3 uur bijna aan één stuk. Even lopen, eten of naar buiten helpt je volgende blok.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
            } icon: {
                Image(systemName: "figure.walk").foregroundStyle(.primary)
            }
        }
        .accessibilityElement(children: .combine)
    }
}
