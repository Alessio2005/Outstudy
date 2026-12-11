#if DEBUG
import SwiftUI
import WidgetKit

/// Alleen Debug: toont de widget en de Live Activity binnen de app, zodat CI er screenshots van kan
/// maken (`-demoScreen widgets`). In de echte widget en op het toegangsscherm tekent iOS de rand,
/// de achtergrond en het Dynamic Island zelf; hier zijn die nagebootst.
struct WidgetPreviewScreen: View {
    private let now = Date()

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text(verbatim: "Widget & Live Activity") // l10n-ok
                    .font(.largeTitle.bold())
                HStack(spacing: 16) {
                    widget(.systemSmall, entry: .sample(at: now), size: CGSize(width: 158, height: 158))
                    widget(.systemSmall, entry: activeEntry, size: CGSize(width: 158, height: 158))
                }
                widget(.systemMedium, entry: .sample(at: now), size: CGSize(width: 338, height: 158))
                HStack(spacing: 16) {
                    widget(.accessoryCircular, entry: .sample(at: now), size: CGSize(width: 72, height: 72), padding: 0)
                    widget(.accessoryRectangular, entry: .sample(at: now), size: CGSize(width: 172, height: 76), padding: 0)
                }
                if #available(iOS 16.1, *) {
                    FocusActivityLockScreenView(model: model)
                        .background(Color(uiColor: .secondarySystemBackground),
                                    in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                    island
                }
            }
            .padding(16)
        }
        .background(Color(uiColor: .systemGroupedBackground).ignoresSafeArea())
    }

    private var activeEntry: WeekEntry {
        var snapshot = WeekEntry.sample(at: now).snapshot
        snapshot.activeStart = now.addingTimeInterval(-11 * 60)
        snapshot.activeEnd = now.addingTimeInterval(14 * 60)
        return WeekEntry(date: now, snapshot: snapshot)
    }

    private func widget(_ family: WidgetFamily, entry: WeekEntry, size: CGSize, padding: CGFloat = 16) -> some View {
        WeekWidgetView(entry: entry, previewFamily: family)
            .padding(padding)
            .frame(width: size.width, height: size.height)
            .background(family.isAccessory ? Color.black.opacity(0.75) : Color(uiColor: .secondarySystemGroupedBackground),
                        in: RoundedRectangle(cornerRadius: family.isAccessory ? 12 : 22, style: .continuous))
            .modifier(AccessoryScheme(isAccessory: family.isAccessory))
    }

    @available(iOS 16.1, *)
    private var model: FocusActivityModel {
        let attributes = FocusActivityAttributes(startedAt: now.addingTimeInterval(-11 * 60), rounds: 4, strict: false)
        let state = FocusActivityAttributes.ContentState(
            endsAt: now.addingTimeInterval(104 * 60), phaseStart: now.addingTimeInterval(-11 * 60),
            phaseEnd: now.addingTimeInterval(14 * 60), isFocus: true, round: 1, attempts: 2, unlockedUntil: nil,
            task: L("Hoofdstuk 3 samenvatten", comment: "Voorbeeldtekst voor screenshots"))
        return FocusActivityModel(attributes: attributes, state: state, isStale: false)
    }

    @available(iOS 16.1, *)
    private var island: some View {
        VStack(spacing: 12) {
            HStack {
                FocusIslandCompactLeading(model: model)
                Spacer(minLength: 120)
                FocusIslandCompactTrailing(model: model)
            }
            .padding(.horizontal, 14)
            .frame(width: 250, height: 37)
            .background(Color.black, in: Capsule())

            VStack(spacing: 10) {
                HStack {
                    FocusIslandExpandedLeading(model: model)
                    Spacer()
                    FocusIslandExpandedTrailing(model: model)
                }
                FocusIslandExpandedBottom(model: model)
            }
            .padding(18)
            .frame(width: 370)
            .background(Color.black, in: RoundedRectangle(cornerRadius: 44, style: .continuous))
        }
        .environment(\.colorScheme, .dark)
        .frame(maxWidth: .infinity)
    }
}

/// Widgets op het beginscherm volgen licht/donker van het toestel; die op het toegangsscherm staan op
/// een donkere achtergrond (de bureaubladfoto).
private struct AccessoryScheme: ViewModifier {
    let isAccessory: Bool
    @ViewBuilder
    func body(content: Content) -> some View {
        if isAccessory { content.environment(\.colorScheme, .dark) } else { content }
    }
}

private extension WidgetFamily {
    var isAccessory: Bool {
        switch self {
        case .accessoryCircular, .accessoryRectangular, .accessoryInline: return true
        default: return false
        }
    }
}
#endif
