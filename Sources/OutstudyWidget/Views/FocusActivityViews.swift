#if canImport(ActivityKit)
import ActivityKit
import SwiftUI
import WidgetKit

/// Wat de Live Activity op dit moment toont. Na het einde van een fase zonder update (app dicht)
/// is de activiteit verouderd; dan tonen we het hele blok, want die eindtijd klopt altijd.
@available(iOS 16.1, *)
struct FocusActivityModel {
    let attributes: FocusActivityAttributes
    let state: FocusActivityAttributes.ContentState
    let isStale: Bool

    private var showsPhase: Bool { !isStale }
    var isPomodoro: Bool { attributes.rounds > 1 }
    var isUnlocked: Bool { showsPhase && state.unlockedUntil != nil }
    var isBreak: Bool { showsPhase && !state.isFocus }

    var interval: ClosedRange<Date> {
        let start = showsPhase ? state.phaseStart : attributes.startedAt
        let end = showsPhase ? state.phaseEnd : state.endsAt
        return start...max(end, start)
    }

    var title: String {
        if isUnlocked { return L("Apps even vrij") }
        if isBreak { return L("Pauze") }
        return showsPhase && isPomodoro ? L("Focus") : L("Studieblok")
    }

    var symbol: String {
        isUnlocked || isBreak ? "cup.and.saucer.fill" : "lock.fill"
    }

    var roundText: String? {
        guard showsPhase, isPomodoro else { return nil }
        return L("Ronde \(state.round) van \(attributes.rounds)")
    }

    var endText: String { L("Klaar om \(WidgetFormat.time(state.endsAt))") }

    var taskText: String { state.task ?? L("Studieblok") }

    /// "2 keer teruggegaan naar je taak": positief geformuleerd, alleen als het al gebeurde.
    var attemptsText: String? {
        state.attempts > 0 ? L("\(state.attempts) keer teruggegaan naar je taak", comment: "Live Activity") : nil
    }
}

/// Toegangsscherm, StandBy en de banner op iPhones zonder Dynamic Island.
@available(iOS 16.1, *)
struct FocusActivityLockScreenView: View {
    let model: FocusActivityModel

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Label(model.title, systemImage: model.symbol)
                    .font(.headline)
                Spacer(minLength: 8)
                Text(model.endText)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            HStack(alignment: .lastTextBaseline) {
                Text(timerInterval: model.interval, countsDown: true)
                    .font(.system(.largeTitle, design: .default).weight(.semibold))
                    .monospacedDigit()
                    .lineLimit(1)
                Spacer(minLength: 8)
                if let round = model.roundText {
                    Text(round)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.secondary)
                }
            }
            ProgressView(timerInterval: model.interval, countsDown: false) {
                EmptyView()
            } currentValueLabel: {
                EmptyView()
            }
            .tint(.primary)
            VStack(alignment: .leading, spacing: 4) {
                Label(model.taskText, systemImage: "checklist")
                    .lineLimit(1)
                if let attempts = model.attemptsText {
                    Label(attempts, systemImage: "arrow.uturn.backward")
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .font(.subheadline.weight(.medium))
            .foregroundStyle(.secondary)
        }
        .padding(14)
        .environment(\.locale, AppLanguage.locale)
        .accessibilityElement(children: .combine)
    }
}

/// Uitgeklapt Dynamic Island: dezelfde opbouw als het toegangsscherm, rond de camera gevouwen.
@available(iOS 16.1, *)
struct FocusIslandExpandedLeading: View {
    let model: FocusActivityModel
    var body: some View {
        Label(model.title, systemImage: model.symbol)
            .font(.headline)
            .lineLimit(1)
            .padding(.leading, 4)
    }
}

@available(iOS 16.1, *)
struct FocusIslandExpandedTrailing: View {
    let model: FocusActivityModel
    var body: some View {
        Text(timerInterval: model.interval, countsDown: true)
            .font(.title2.weight(.semibold))
            .monospacedDigit()
            .multilineTextAlignment(.trailing)
            .frame(maxWidth: 110, alignment: .trailing)
            .padding(.trailing, 4)
    }
}

@available(iOS 16.1, *)
struct FocusIslandExpandedBottom: View {
    let model: FocusActivityModel
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ProgressView(timerInterval: model.interval, countsDown: false) {
                EmptyView()
            } currentValueLabel: {
                EmptyView()
            }
            .tint(.primary)
            HStack(spacing: 12) {
                Text(model.roundText.map { "\($0) · \(model.taskText)" } ?? model.taskText) // l10n-ok
                    .lineLimit(1)
                Spacer(minLength: 0)
                if model.state.attempts > 0 {
                    Label("\(model.state.attempts)", systemImage: "arrow.uturn.backward") // l10n-ok
                        .monospacedDigit()
                        .accessibilityLabel(model.attemptsText ?? "")
                }
            }
            .font(.subheadline.weight(.medium))
            .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 4)
    }
}

/// Compact links: symbool van de fase. Compact rechts: de klok. Samen lezen ze als één geheel.
@available(iOS 16.1, *)
struct FocusIslandCompactLeading: View {
    let model: FocusActivityModel
    var body: some View {
        Image(systemName: model.symbol)
            .font(.body.weight(.semibold))
            .accessibilityLabel(model.title)
    }
}

@available(iOS 16.1, *)
struct FocusIslandCompactTrailing: View {
    let model: FocusActivityModel
    var body: some View {
        Text(timerInterval: model.interval, countsDown: true)
            .font(.body.weight(.semibold))
            .monospacedDigit()
            .multilineTextAlignment(.trailing)
            .frame(maxWidth: 52)
    }
}
#endif
