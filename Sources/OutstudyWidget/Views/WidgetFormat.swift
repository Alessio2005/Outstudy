import Foundation

/// Opmaak van tijden in de widget en de Live Activity, in de taal die in de app gekozen is.
enum WidgetFormat {
    /// "3 u 20 min", "45 min" of "0 min" (afgekort, volgens de taal).
    static func duration(minutes: Int) -> String {
        let formatter = DateComponentsFormatter()
        var calendar = Calendar.current
        calendar.locale = AppLanguage.locale
        formatter.calendar = calendar
        formatter.unitsStyle = .abbreviated
        formatter.allowedUnits = minutes >= 60 ? [.hour, .minute] : [.minute]
        formatter.zeroFormattingBehavior = .dropAll
        return formatter.string(from: TimeInterval(max(minutes, 0) * 60)) ?? "\(minutes)" // l10n-ok
    }

    /// Alleen uren, voor kleine plekken (ronde widget op het toegangsscherm): "3 u", "0 u".
    static func hoursShort(minutes: Int) -> String {
        let formatter = DateComponentsFormatter()
        var calendar = Calendar.current
        calendar.locale = AppLanguage.locale
        formatter.calendar = calendar
        formatter.unitsStyle = .abbreviated
        formatter.allowedUnits = minutes >= 60 ? [.hour] : [.minute]
        return formatter.string(from: TimeInterval(max(minutes, 0) * 60)) ?? "\(minutes)" // l10n-ok
    }

    static func time(_ date: Date) -> String {
        date.appFormatted(date: .omitted, time: .shortened)
    }

    /// Duur van het laatste blok voor de startknop: "25 min" of "4 × 25 min".
    static func block(minutes: Int, rounds: Int) -> String {
        rounds > 1 ? L("\(rounds) × \(minutes) min", comment: "Pomodoro: aantal rondes × minuten") : L("\(minutes) min")
    }
}
