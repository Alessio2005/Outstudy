import Foundation
import UserNotifications

/// De optionele wekelijkse herinnering om je week te bekijken.
///
/// Regels (strategie sectie 8):
/// - Staat standaard uit en wordt alleen ingepland nadat de gebruiker het zelf aanzet. De
///   toestemming voor meldingen wordt pas op dat moment gevraagd, nooit eerder.
/// - Eén herhalende melding met een vaste id: opnieuw inplannen vervangt de oude, dus er komt
///   nooit een dubbele.
/// - Zonder taak, vak, cijfers of namen in de tekst (die staat op het vergrendelscherm).
/// - Zijn meldingen later in iOS uitgezet, dan zet de app de instelling ook uit, in plaats van
///   een herinnering te beloven die niet kan komen.
/// Pure logica staat hier zodat ze te testen is; het plannen zelf zit in `AppStore`.
enum WeeklyReview {
    static let notificationID = "review.weekly"

    /// Zondag (`weekday` 1 in de gregoriaanse kalender), op een uur dat bij het studiemoment past.
    /// De ISO-week van de app loopt van maandag tot zondag, dus zondag is het einde van je week.
    static func trigger(for moment: StudyMoment?) -> DateComponents {
        var parts = DateComponents()
        parts.weekday = 1
        parts.minute = 0
        switch moment {
        case .morning: parts.hour = 10
        case .afternoon: parts.hour = 15
        case .evening: parts.hour = 19
        case .varies, nil: parts.hour = 18
        }
        return parts
    }

    /// Kan iOS een melding echt laten zien? `notDetermined` en `denied` niet.
    static func isDeliverable(_ status: UNAuthorizationStatus) -> Bool {
        switch status {
        case .authorized, .provisional, .ephemeral: return true
        case .notDetermined, .denied: return false
        @unknown default: return false
        }
    }

    enum Action: Equatable {
        /// Herinnering (opnieuw) inplannen; dezelfde id vervangt de vorige.
        case schedule
        /// Uit: eventueel ingeplande herinnering weghalen.
        case cancel
        /// Aan in de app, maar iOS laat geen meldingen toe: instelling uitzetten en weghalen.
        case disable
    }

    static func action(enabled: Bool, deliverable: Bool) -> Action {
        guard enabled else { return .cancel }
        return deliverable ? .schedule : .disable
    }
}
