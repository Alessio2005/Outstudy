import SwiftUI
import WidgetKit
#if canImport(ActivityKit)
import ActivityKit
#endif

/// Widgetextensie van Outstudy: de widget "Studieweek" en de Live Activity van een lopend blok.
@main
struct OutstudyWidgets: WidgetBundle {
    var body: some Widget {
        WeekWidget()
        if #available(iOS 16.1, *) {
            FocusLiveActivity()
        }
    }
}

// MARK: - Widget "Studieweek"

struct WeekProvider: TimelineProvider {
    func placeholder(in context: Context) -> WeekEntry { .sample() }

    func getSnapshot(in context: Context, completion: @escaping (WeekEntry) -> Void) {
        let now = Date()
        let snapshot = WidgetBridge.snapshot.current(at: now)
        // In de widgetgalerij zonder eigen gegevens een realistisch voorbeeld (HIG).
        if context.isPreview && snapshot.weekMinutes == 0 && snapshot.lastBlockMinutes == nil {
            completion(.sample(at: now))
        } else {
            completion(WeekEntry(date: now, snapshot: snapshot))
        }
    }

    /// Eén moment nu, één bij het einde van een lopend blok en daarna vernieuwen om middernacht
    /// (vandaag schuift op de ring; op de eerste dag van de week begint de ring opnieuw).
    func getTimeline(in context: Context, completion: @escaping (Timeline<WeekEntry>) -> Void) {
        let now = Date()
        let stored = WidgetBridge.snapshot
        var dates = [now]
        if let end = stored.activeEnd, end > now { dates.append(end) }
        let midnight = Calendar.current.nextDate(after: now, matching: DateComponents(hour: 0, minute: 0),
                                                 matchingPolicy: .nextTime) ?? now.addingTimeInterval(3600)
        let entries = dates.map { WeekEntry(date: $0, snapshot: stored.current(at: $0)) }
        completion(Timeline(entries: entries, policy: .after(midnight)))
    }
}

struct WeekWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: WidgetBridge.widgetKind, provider: WeekProvider()) { entry in
            WeekWidgetView(entry: entry)
                .widgetBackground()
        }
        .configurationDisplayName(L("Studieweek", comment: "Naam van de widget"))
        .description(L("Zie je studieweek in één oogopslag en start je laatste blok opnieuw.", comment: "Beschrijving van de widget"))
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryCircular, .accessoryRectangular, .accessoryInline])
    }
}

private extension View {
    /// Wit in licht, #1C1C1E in donker (zoals de kaarten in de app).
    /// iOS 17+: systeemachtergrond die iOS kan weghalen (StandBy, getinte en heldere weergave).
    /// iOS 16: zelf de standaardmarge van 16 punten.
    @ViewBuilder
    func widgetBackground() -> some View {
        if #available(iOS 17.0, *) {
            containerBackground(for: .widget) { Color(uiColor: .secondarySystemGroupedBackground) }
        } else {
            modifier(LegacyWidgetPadding())
        }
    }
}

private struct LegacyWidgetPadding: ViewModifier {
    @Environment(\.widgetFamily) private var family
    func body(content: Content) -> some View {
        switch family {
        case .systemSmall, .systemMedium, .systemLarge, .systemExtraLarge:
            content.padding(16).background(Color(uiColor: .secondarySystemGroupedBackground))
        default:
            content
        }
    }
}

// MARK: - Live Activity

#if canImport(ActivityKit)
@available(iOS 16.1, *)
struct FocusLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: FocusActivityAttributes.self) { context in
            FocusActivityLockScreenView(model: Self.model(context))
                .activitySystemActionForegroundColor(.primary)
                .widgetURL(WidgetLinks.session)
        } dynamicIsland: { context in
            let model = Self.model(context)
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) { FocusIslandExpandedLeading(model: model) }
                DynamicIslandExpandedRegion(.trailing) { FocusIslandExpandedTrailing(model: model) }
                DynamicIslandExpandedRegion(.bottom) { FocusIslandExpandedBottom(model: model) }
            } compactLeading: {
                FocusIslandCompactLeading(model: model)
            } compactTrailing: {
                FocusIslandCompactTrailing(model: model)
            } minimal: {
                FocusIslandCompactLeading(model: model)
            }
            .widgetURL(WidgetLinks.session)
            .keylineTint(.white)
        }
    }

    private static func model(_ context: ActivityViewContext<FocusActivityAttributes>) -> FocusActivityModel {
        var stale = false
        if #available(iOS 16.2, *) { stale = context.isStale }
        return FocusActivityModel(attributes: context.attributes, state: context.state, isStale: stale)
    }
}
#endif
