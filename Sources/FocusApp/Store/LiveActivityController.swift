import Foundation
#if canImport(ActivityKit)
import ActivityKit
#endif

/// Start, werkt bij en beëindigt de Live Activity van het lopende blok.
///
/// - Alleen de app mag een Live Activity starten en bijwerken. Dat gebeurt bij het starten, bij
///   elke keer dat de app weer open gaat, bij een fasewissel terwijl de app open is en bij pauzetegoed.
/// - De klok telt zelf af. Na het einde van een fase (Pomodoro) terwijl de app dicht is, markeert iOS
///   de activiteit als verouderd; de weergave valt dan terug op de eindtijd van het hele blok, die
///   altijd klopt.
/// - Na het blok blijft een korte samenvatting 15 minuten op het toegangsscherm staan (HIG: korte,
///   evenredige verdwijntijd).
enum LiveActivityController {
    /// Activiteiten die al met een samenvatting beëindigd zijn; die laat `sync` met rust.
    private static var summarized = Set<String>()

    /// Kan deze iPhone een Live Activity tonen, en staat dat aan in iOS-Instellingen?
    static var isAvailable: Bool {
        #if canImport(ActivityKit)
        if #available(iOS 16.2, *) { return ActivityAuthorizationInfo().areActivitiesEnabled }
        #endif
        return false
    }

    static func sync(_ session: ActiveSession?, attempts: Int, now: Date = Date()) {
        #if canImport(ActivityKit)
        guard #available(iOS 16.2, *) else { return }
        guard let session, WidgetBridge.liveActivityEnabled else {
            // Geen blok (meer): alles wat nog loopt weg, behalve een samenvatting van een net afgerond blok.
            for activity in Activity<FocusActivityAttributes>.activities
            where activity.activityState == .active && !summarized.contains(activity.id) {
                Task { await activity.end(nil, dismissalPolicy: .immediate) }
            }
            return
        }
        let state = contentState(for: session, attempts: attempts, now: now)
        let content = ActivityContent(state: state, staleDate: state.phaseEnd)
        let current = Activity<FocusActivityAttributes>.activities
        if let match = current.first(where: { $0.attributes.startedAt == session.startedAt }) {
            for other in current where other.id != match.id {
                Task { await other.end(nil, dismissalPolicy: .immediate) }
            }
            guard match.content.state != state else { return }
            Task { await match.update(content) }
        } else {
            for other in current { Task { await other.end(nil, dismissalPolicy: .immediate) } }
            guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
            let attributes = FocusActivityAttributes(startedAt: session.startedAt, rounds: session.plan.rounds,
                                                     strict: session.strict)
            _ = try? Activity.request(attributes: attributes, content: content, pushType: nil)
        }
        #endif
    }

    /// Beëindigt alle activiteiten. Met `summaryAttempts` blijft een samenvatting kort staan.
    static func endAll(summaryAttempts: Int?) {
        #if canImport(ActivityKit)
        guard #available(iOS 16.2, *) else { return }
        for activity in Activity<FocusActivityAttributes>.activities where activity.activityState == .active {
            if summaryAttempts != nil { summarized.insert(activity.id) }
            var final = activity.content.state
            if let summaryAttempts { final.attempts = summaryAttempts }
            let now = Date()
            final.endsAt = min(final.endsAt, now)
            final.phaseEnd = min(final.phaseEnd, now)
            final.unlockedUntil = nil
            let policy: ActivityUIDismissalPolicy = summaryAttempts == nil
                ? .immediate : .after(now.addingTimeInterval(15 * 60))
            Task { await activity.end(ActivityContent(state: final, staleDate: nil), dismissalPolicy: policy) }
        }
        #endif
    }

    #if canImport(ActivityKit)
    @available(iOS 16.1, *)
    static func contentState(for session: ActiveSession, attempts: Int, now: Date) -> FocusActivityAttributes.ContentState {
        let phase = session.phase(at: now)
        let phaseEnd = min(now.addingTimeInterval(phase.remaining), session.endsAt)
        let length = TimeInterval((phase.isFocus ? session.plan.focusMinutes : session.plan.breakMinutes) * 60)
        let phaseStart = max(phaseEnd.addingTimeInterval(-length), session.startedAt)
        let showTask = FocusShared.showTaskName && !session.task.isEmpty
        let task = showTask ? (session.subject.isEmpty ? session.task : "\(session.task) · \(session.subject)") : nil // l10n-ok
        return FocusActivityAttributes.ContentState(
            endsAt: session.endsAt,
            // Hele seconden, zodat een update zonder echte wijziging niet als wijziging telt.
            phaseStart: Date(timeIntervalSince1970: phaseStart.timeIntervalSince1970.rounded()),
            phaseEnd: Date(timeIntervalSince1970: phaseEnd.timeIntervalSince1970.rounded()),
            isFocus: phase.isFocus,
            round: phase.round,
            attempts: attempts,
            unlockedUntil: session.unlockedUntil > now ? session.unlockedUntil : nil,
            task: task
        )
    }
    #endif
}
