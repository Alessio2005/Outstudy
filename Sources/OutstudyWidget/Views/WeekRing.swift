import SwiftUI
import WidgetKit

/// De weekring: zeven segmenten, één per dag van de week. Een gevuld segment = op die dag gestudeerd.
/// Met een weekdoel wordt het één doorlopende ring naar het doel.
///
/// Monochroom (inkt op een lichter spoor) en `widgetAccentable`, zodat de ring in de getinte en
/// heldere weergave van iOS de accentkleur krijgt. Betekenis hangt nooit alleen van kleur af: de
/// tekst ernaast zegt hoeveel dagen of minuten het zijn.
struct WeekRing: View {
    let snapshot: WidgetSnapshot
    var today: Int
    var lineWidth: CGFloat = 8

    var body: some View {
        ZStack {
            if let goal = snapshot.goalMinutes, goal > 0 {
                Circle().stroke(Color.primary.opacity(0.16), lineWidth: lineWidth)
                Circle()
                    .trim(from: 0, to: max(snapshot.progress, 0.001))
                    .stroke(Color.primary, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                    .widgetAccentable()
            } else {
                ForEach(0..<7, id: \.self) { day in
                    let studied = snapshot.dayMinutes.indices.contains(day) && snapshot.dayMinutes[day] > 0
                    segment(day)
                        .stroke(studied ? Color.primary : Color.primary.opacity(day == today ? 0.32 : 0.16),
                                style: StrokeStyle(lineWidth: lineWidth, lineCap: .butt))
                        .widgetAccentableIf(studied)
                }
            }
        }
        .rotationEffect(.degrees(-90))
        .padding(lineWidth / 2)
        .accessibilityElement()
        .accessibilityLabel(WeekRing.accessibilityText(snapshot))
    }

    private func segment(_ day: Int) -> some Shape {
        let gap = 0.012
        return Circle().trim(from: Double(day) / 7 + gap, to: Double(day + 1) / 7 - gap)
    }

    static func accessibilityText(_ snapshot: WidgetSnapshot) -> String {
        if let goal = snapshot.goalMinutes, goal > 0 {
            return L("\(WidgetFormat.duration(minutes: snapshot.weekMinutes)) van \(WidgetFormat.duration(minutes: goal)) deze week",
                     comment: "Weekring met doel, voor VoiceOver")
        }
        return L("Deze week op \(snapshot.daysStudied) van de 7 dagen gestudeerd", comment: "Weekring, voor VoiceOver")
    }
}

private extension View {
    @ViewBuilder
    func widgetAccentableIf(_ accent: Bool) -> some View {
        if accent { widgetAccentable() } else { self }
    }
}
