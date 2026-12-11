#if canImport(ActivityKit)
import ActivityKit
import Foundation

/// Live Activity van een lopend studieblok (toegangsscherm, Dynamic Island, StandBy).
///
/// Vaste gegevens staan in de attributen; wat tijdens het blok verandert in `ContentState`.
/// De klok zelf telt af via `Text(timerInterval:)`, dus de app hoeft niet elke seconde bij te werken.
@available(iOS 16.1, *)
struct FocusActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        /// Einde van het hele blok.
        var endsAt: Date
        /// Begin en einde van de huidige fase (focusronde of pauze).
        var phaseStart: Date
        var phaseEnd: Date
        var isFocus: Bool
        var round: Int
        /// Hoe vaak iemand een geblokkeerde app probeerde en terugging naar de taak.
        var attempts: Int
        /// Apps tijdelijk vrij met pauzetegoed, tot dit moment.
        var unlockedUntil: Date?
        /// Taak (en vak) alleen als de gebruiker taaknamen wil tonen; anders nil.
        var task: String?
    }

    var startedAt: Date
    var rounds: Int
    var strict: Bool
}
#endif
