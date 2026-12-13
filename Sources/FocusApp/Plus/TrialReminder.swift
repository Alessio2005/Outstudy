import Foundation
import UserNotifications

/// Herinnering vlak voor het einde van de gratis proef. De regels staan hier los van StoreKit en
/// van het meldingencentrum, zodat ze per toestemmingsstatus testbaar zijn.
///
/// Uitgangspunt: de app belooft alleen een herinnering als die ook echt aankomt.
enum TrialReminder {
    /// Wat de betaalmuur over de herinnering mag zeggen.
    enum Promise: Equatable {
        /// Meldingen staan aan: de herinnering wordt ingepland en komt `daysBefore` dagen van tevoren.
        case scheduled(daysBefore: Int)
        /// Nog geen keuze gemaakt: na het starten vragen we of een herinnering mag. Geen belofte.
        case asksAfterStart
        /// Meldingen staan uit: geen herinnering en dus ook geen belofte.
        case none
    }

    /// Kan iOS een melding echt tonen met deze status?
    static func canDeliver(_ status: UNAuthorizationStatus) -> Bool {
        switch status {
        case .authorized, .provisional, .ephemeral: return true
        default: return false
        }
    }

    static func promise(for status: UNAuthorizationStatus, daysBefore: Int = PlusConfig.trialReminderDaysBefore) -> Promise {
        if canDeliver(status) { return .scheduled(daysBefore: daysBefore) }
        if status == .notDetermined { return .asksAfterStart }
        return .none
    }

    /// Moment waarop de melding komt, of `nil` als er geen herinnering hoort (opgezegd, te laat,
    /// geen einddatum). Liefst om 10:00 op die dag in plaats van midden in de nacht, zolang dat nog
    /// voor het einde van de proef en in de toekomst ligt.
    static func fireDate(trialEnd: Date, willAutoRenew: Bool, daysBefore: Int = PlusConfig.trialReminderDaysBefore,
                         now: Date = Date(), calendar: Calendar = .current) -> Date? {
        guard willAutoRenew,
              let nominal = calendar.date(byAdding: .day, value: -daysBefore, to: trialEnd) else { return nil }
        var parts = calendar.dateComponents([.year, .month, .day], from: nominal)
        parts.hour = 10
        parts.minute = 0
        if let morning = calendar.date(from: parts), morning > now, morning < trialEnd { return morning }
        return nominal > now ? nominal : nil
    }
}
