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
                Text(L("\(map.studiedDays) dagen", comment: "Aantal studiedagen"))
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

/// Seizoenskaart: elke dag een vakje. De stijl is verwisselbaar (`SeasonMapStyle`); het datamodel
/// (`SeasonMapData`) blijft gelijk. Maten en tinten volgen de mockups (artboard Seizoenskaart).
struct SeasonMapView: View {
    let data: SeasonMapData
    var style: SeasonMapStyle = .mosaic
    /// Laat het vakje van vandaag inkleuren (resultaatscherm). Met Reduce Motion direct.
    var animateToday = false

    var body: some View {
        switch style {
        case .mosaic: MosaicSeasonMap(data: data, animateToday: animateToday)
        case .rings: RingSeasonMap(data: data)
        }
    }
}

/// Inkt-tint per intensiteit: 0 = leeg vlak, 1 tot 4 = 30, 55, 80 en 100 procent inkt.
private func intensityStyle(_ intensity: Int) -> AnyShapeStyle {
    switch intensity {
    case 0: return AnyShapeStyle(Color(uiColor: .tertiarySystemFill))
    case 1: return AnyShapeStyle(Color.accentColor.opacity(0.30))
    case 2: return AnyShapeStyle(Color.accentColor.opacity(0.55))
    case 3: return AnyShapeStyle(Color.accentColor.opacity(0.80))
    default: return AnyShapeStyle(Color.accentColor)
    }
}

private func weekAccessibility(_ data: SeasonMapData, index: Int, week: [ProgressDay]) -> String {
    let minutes = week.reduce(0) { $0 + $1.minutes }
    let studied = week.filter(\.studied).count
    let name = index == data.examWeekIndex ? L("Toetsweek") : L("Week \(index + 1)", comment: "Week in het seizoen")
    let days = L("\(studied) dagen", comment: "Aantal studiedagen")
    return L("\(name): \(days), \(formatMinutes(minutes))", comment: "VoiceOver per week op de seizoenskaart: naam, dagen, tijd")
}

/// Raster: een kolom per week (toetsweek als laatste), een rij per dag van maandag tot zondag.
private struct MosaicSeasonMap: View {
    let data: SeasonMapData
    var animateToday = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var todayShown = true

    private let spacing: CGFloat = 5
    private let maxCell: CGFloat = 26

    var body: some View {
        Grid(horizontalSpacing: spacing, verticalSpacing: spacing) {
            GridRow {
                Color.clear.frame(width: 1, height: 1)
                ForEach(data.weeks.indices, id: \.self) { index in
                    Group {
                        if index == data.examWeekIndex {
                            Image(systemName: "flag.fill")
                        } else {
                            Text(verbatim: "\(index + 1)").monospacedDigit()
                        }
                    }
                    .font(.caption2).foregroundStyle(.secondary)
                }
            }
            ForEach(0..<7, id: \.self) { weekday in
                GridRow {
                    if let first = data.weeks.first, weekday < first.count {
                        Text(weekdayName(first[weekday].date))
                            .font(.caption2).foregroundStyle(.secondary)
                            .gridColumnAlignment(.leading)
                    }
                    ForEach(data.weeks.indices, id: \.self) { index in
                        if weekday < data.weeks[index].count {
                            cell(data.weeks[index][weekday], exam: index == data.examWeekIndex)
                                .aspectRatio(1, contentMode: .fit)
                                .frame(maxWidth: maxCell)
                        }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(L("Seizoenskaart"))
        .accessibilityValue(data.weeks.enumerated().map { weekAccessibility(data, index: $0.offset, week: $0.element) }.joined(separator: ". "))
        .onAppear {
            guard animateToday, !reduceMotion else { return }
            todayShown = false
            withAnimation(.easeOut(duration: 0.4).delay(0.2)) { todayShown = true }
        }
    }

    private func cell(_ day: ProgressDay, exam: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: 7, style: .continuous)
        return ZStack {
            if day.isFuture {
                if exam {
                    shape.strokeBorder(Color(uiColor: .secondaryLabel), style: StrokeStyle(lineWidth: 1.5, dash: [2, 2]))
                } else {
                    shape.strokeBorder(Color(uiColor: .tertiarySystemFill), lineWidth: 1.5)
                }
            } else {
                shape.fill(intensityStyle(day.isToday && !todayShown ? 0 : day.intensity))
                if day.isRestDay && !day.studied {
                    shape.strokeBorder(Color(uiColor: .secondaryLabel), style: StrokeStyle(lineWidth: 1, dash: [2, 2]))
                }
            }
            if day.isToday {
                // Ring van 2 pt inkt met 2 pt witruimte eromheen.
                shape.inset(by: -4).strokeBorder(Color.primary, lineWidth: 2)
            }
        }
    }
}

/// Ringen: elke week een ring (binnen week 1, buiten de toetsweek), 7 bogen per ring vanaf
/// 12 uur met de klok mee. In het midden de uren van dit seizoen.
private struct RingSeasonMap: View {
    let data: SeasonMapData

    var body: some View {
        ZStack {
            Canvas { context, size in
                let side = min(size.width, size.height)
                let scale = side / 240
                let center = CGPoint(x: size.width / 2, y: size.height / 2)
                let gap = 2.2
                for (w, week) in data.weeks.enumerated() {
                    let radius = (34 + 9.4 * Double(w)) * scale
                    let exam = w == data.examWeekIndex
                    for (d, day) in week.enumerated() {
                        let start = -90 + Double(d) * (360 / 7) + gap
                        let end = -90 + Double(d + 1) * (360 / 7) - gap
                        var path = Path()
                        path.addArc(center: center, radius: radius, startAngle: .degrees(start), endAngle: .degrees(end), clockwise: false)
                        let width = 7 * scale
                        if day.isFuture {
                            let style = StrokeStyle(lineWidth: width, lineCap: .butt, dash: exam ? [2 * scale, 2 * scale] : [])
                            context.stroke(path, with: .color(Color(uiColor: exam ? .secondaryLabel : .tertiarySystemFill)), style: style)
                        } else {
                            context.stroke(path, with: .style(intensityStyle(day.intensity)), style: StrokeStyle(lineWidth: width, lineCap: .butt))
                        }
                        if day.isToday {
                            context.stroke(path, with: .color(.primary), style: StrokeStyle(lineWidth: 1.5 * scale, lineCap: .round))
                        }
                    }
                }
            }
            VStack(spacing: 0) {
                Text(formatHours(data.minutes))
                    .font(.system(.title3, design: .rounded).weight(.semibold)).monospacedDigit()
                Text(L("van \(formatHours(data.goalMinutes))", comment: "Seizoensdoel, bijv. van 100 u"))
                    .font(.caption2).foregroundStyle(.secondary)
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .frame(maxWidth: 280)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(L("Seizoenskaart"))
        .accessibilityValue(data.weeks.enumerated().map { weekAccessibility(data, index: $0.offset, week: $0.element) }.joined(separator: ". "))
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

    private var kinds: [AttributeKind] { AttributeKind.allCases }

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
