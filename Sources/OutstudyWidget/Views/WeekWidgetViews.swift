import AppIntents
import SwiftUI
import WidgetKit

/// Eén moment van de widget: de cijfers zoals ze op `date` gelden.
struct WeekEntry: TimelineEntry {
    let date: Date
    let snapshot: WidgetSnapshot

    var today: Int { snapshot.todayIndex(at: date) }

    /// Voorbeeld voor de widgetgalerij en als placeholder.
    static func sample(at date: Date = Date()) -> WeekEntry {
        let start = WidgetSnapshot.weekStart(for: date)
        let snapshot = WidgetSnapshot(weekStart: start, dayMinutes: [50, 75, 0, 45, 0, 0, 0], goalMinutes: nil,
                                      lastBlockMinutes: 25, lastBlockRounds: 4, activeStart: nil, activeEnd: nil)
        return WeekEntry(date: date, snapshot: snapshot)
    }
}

/// De widget "Studieweek": weekring, uren deze week en een knop die het laatste blok herhaalt.
/// Tijdens een blok toont hij de afteltijd. Monochroom, systeemtekststijlen, zonder eigen achtergrond
/// (iOS kiest licht, donker, getint of helder).
struct WeekWidgetView: View {
    let entry: WeekEntry
    /// Alleen voor voorbeelden in de app (screenshots); in de widget bepaalt iOS de grootte.
    var previewFamily: WidgetFamily?
    @Environment(\.widgetFamily) private var environmentFamily

    private var family: WidgetFamily { previewFamily ?? environmentFamily }

    var body: some View {
        Group {
            switch family {
            case .accessoryCircular: circular
            case .accessoryRectangular: rectangular
            case .accessoryInline: inline
            case .systemMedium: medium
            default: small
            }
        }
        .environment(\.locale, AppLanguage.locale)
        .widgetURL(entry.snapshot.isActive ? WidgetLinks.session : WidgetLinks.today)
    }

    private var snapshot: WidgetSnapshot { entry.snapshot }

    private var daysText: String {
        if let goal = snapshot.goalMinutes, goal > 0 {
            return L("van \(WidgetFormat.duration(minutes: goal))", comment: "Widget: weekdoel, onder de uren")
        }
        return L("\(snapshot.daysStudied) van 7 dagen", comment: "Widget: weekritme")
    }

    // MARK: Beginscherm

    private var small: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let start = snapshot.activeStart, let end = snapshot.activeEnd {
                ActiveBlockSummary(start: start, end: end, large: false)
            } else {
                HStack(spacing: 10) {
                    WeekRing(snapshot: snapshot, today: entry.today, lineWidth: 6)
                        .frame(width: 44, height: 44)
                    VStack(alignment: .leading, spacing: 0) {
                        Text(WidgetFormat.duration(minutes: snapshot.weekMinutes))
                            .font(.headline)
                            .monospacedDigit()
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                        Text(L("deze week"))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                    }
                }
                .accessibilityElement(children: .combine)
                Spacer(minLength: 4)
                Text(daysText)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .padding(.bottom, 6)
                RepeatButton(snapshot: snapshot, compact: true)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }

    private var medium: some View {
        HStack(spacing: 16) {
            ZStack {
                WeekRing(snapshot: snapshot, today: entry.today, lineWidth: 10)
                Text(verbatim: snapshot.goalMinutes == nil ? "\(snapshot.daysStudied)/7" : "\(Int(snapshot.progress * 100))%") // l10n-ok
                    .font(.headline)
                    .monospacedDigit()
                    .accessibilityHidden(true)
            }
            .frame(width: 100, height: 100)

            VStack(alignment: .leading, spacing: 0) {
                if let start = snapshot.activeStart, let end = snapshot.activeEnd {
                    ActiveBlockSummary(start: start, end: end, large: true)
                } else {
                    Text(L("Deze week"))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    Text(WidgetFormat.duration(minutes: snapshot.weekMinutes))
                        .font(.title2.weight(.semibold))
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    Text(daysText)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                    Spacer(minLength: 6)
                    RepeatButton(snapshot: snapshot, compact: false)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        }
    }

    // MARK: Toegangsscherm

    private var circular: some View {
        ZStack {
            AccessoryWidgetBackground()
            if let end = snapshot.activeEnd {
                VStack(spacing: 0) {
                    Image(systemName: "lock.fill")
                        .font(.caption)
                    Text(WidgetFormat.time(end))
                        .font(.caption2.weight(.semibold))
                        .monospacedDigit()
                        .minimumScaleFactor(0.7)
                }
                .accessibilityElement(children: .combine)
                .accessibilityLabel(L("Studieblok tot \(WidgetFormat.time(end))", comment: "Widget, voor VoiceOver"))
            } else {
                WeekRing(snapshot: snapshot, today: entry.today, lineWidth: 5)
                    .padding(3)
                Text(WidgetFormat.hoursShort(minutes: snapshot.weekMinutes))
                    .font(.caption.weight(.semibold))
                    .monospacedDigit()
                    .minimumScaleFactor(0.7)
                    .lineLimit(1)
                    .padding(.horizontal, 8)
                    .accessibilityHidden(true)
            }
        }
    }

    private var rectangular: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let start = snapshot.activeStart, let end = snapshot.activeEnd {
                Label(L("Studieblok"), systemImage: "lock.fill")
                    .font(.headline)
                Text(timerInterval: start...end, countsDown: true)
                    .font(.body.weight(.semibold))
                    .monospacedDigit()
                Text(L("Klaar om \(WidgetFormat.time(end))"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                Text(WidgetFormat.duration(minutes: snapshot.weekMinutes))
                    .font(.headline)
                    .monospacedDigit()
                Text(L("deze week"))
                    .font(.caption)
                Text(daysText)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private var inline: some View {
        if let end = snapshot.activeEnd {
            return Text(L("Studieblok tot \(WidgetFormat.time(end))", comment: "Widget, voor VoiceOver"))
        }
        return Text(L("\(WidgetFormat.duration(minutes: snapshot.weekMinutes)) deze week", comment: "Widget op één regel"))
    }
}

/// Lopend blok in de widget: aftellen tot het einde, met de eindtijd.
private struct ActiveBlockSummary: View {
    let start: Date
    let end: Date
    let large: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Label(L("Studieblok"), systemImage: "lock.fill")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            Spacer(minLength: 0)
            Text(timerInterval: start...end, countsDown: true)
                .font(large ? .largeTitle.weight(.semibold) : .title.weight(.semibold))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text(L("Klaar om \(WidgetFormat.time(end))"))
                .font(.caption)
                .foregroundStyle(.secondary)
            ProgressView(timerInterval: start...end, countsDown: false) {
                EmptyView()
            } currentValueLabel: {
                EmptyView()
            }
            .tint(.primary)
            .padding(.top, 4)
        }
        .accessibilityElement(children: .combine)
    }
}

/// Startknop: herhaalt het laatste blok (iOS 17+: direct via de App Intent, iOS 16: via een link).
/// Zonder eerder blok opent hij Vandaag, waar je een blok kiest.
struct RepeatButton: View {
    let snapshot: WidgetSnapshot
    let compact: Bool
    @Environment(\.widgetRenderingMode) private var renderingMode

    var body: some View {
        if let minutes = snapshot.lastBlockMinutes {
            let duration = WidgetFormat.block(minutes: minutes, rounds: snapshot.lastBlockRounds ?? 1)
            let title = compact ? L("Herhaal", comment: "Knop op kleine widget") : L("Herhaal \(duration)", comment: "Knop op widget")
            Group {
                if #available(iOS 17.0, *) {
                    Button(intent: RepeatLastBlockIntent()) { label(title, symbol: "play.fill") }
                        .buttonStyle(.plain)
                } else {
                    Link(destination: WidgetLinks.repeatLast) { label(title, symbol: "play.fill") }
                }
            }
            .accessibilityLabel(L("Herhaal laatste blok, \(duration)", comment: "Widgetknop, voor VoiceOver"))
        } else {
            Link(destination: WidgetLinks.today) { label(L("Start studieblok"), symbol: "play.fill") }
        }
    }

    /// Massieve inktknop in kleur; in de getinte en heldere weergave een omlijnde knop, omdat iOS
    /// daar alles één kleur geeft (tekst op een gevuld vlak zou dan wegvallen).
    @ViewBuilder
    private func label(_ title: String, symbol: String) -> some View {
        let content = Label(title, systemImage: symbol)
            .font(.subheadline.weight(.semibold))
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .padding(.horizontal, 12)
            .frame(maxWidth: .infinity, minHeight: 34)
        if renderingMode == .fullColor {
            content
                .foregroundStyle(Color(uiColor: .systemBackground))
                .background(Capsule().fill(Color.primary))
        } else {
            content
                .overlay(Capsule().stroke(Color.primary, lineWidth: 1.5))
                .widgetAccentable()
        }
    }
}
