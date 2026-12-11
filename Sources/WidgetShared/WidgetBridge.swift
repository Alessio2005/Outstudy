import Foundation
#if canImport(WidgetKit)
import WidgetKit
#endif

/// Instellingen van het laatst gestarte blok, zodat de widget, Siri en Opdrachten het kunnen herhalen.
/// Bevat geen app-keuze zelf: die staat in de blokkeerlijst (`listID`).
struct LastBlock: Codable, Equatable {
    var task: String
    var subject: String
    var plan: SessionPlan
    var listID: UUID
    var strict: Bool
}

/// Wat de widget en de Live Activity nodig hebben, door de app klaargezet in de App Group.
///
/// De widget leest bewust niet `ActiveSession` of de bestanden van de app: dit is een kleine kopie
/// met alleen getallen en tijden. Taak en vak staan er alleen in als de gebruiker taaknamen wil tonen
/// (Meer > Privacy), omdat een widget en het toegangsscherm voor anderen zichtbaar zijn.
struct WidgetSnapshot: Codable, Equatable {
    /// Begin van de week (00:00 op de eerste dag van de week, volgens de kalender van de iPhone).
    var weekStart: Date
    /// Gefocuste minuten per dag van deze week, 7 waarden vanaf `weekStart`.
    var dayMinutes: [Int]
    /// Weekdoel in minuten, als de app er een heeft. Zonder doel toont de ring het weekritme (dagen).
    var goalMinutes: Int?
    /// Het laatste blok, om te herhalen: minuten per ronde en aantal rondes (nil = nog nooit een blok gestart).
    var lastBlockMinutes: Int?
    var lastBlockRounds: Int?
    /// Lopend blok.
    var activeStart: Date?
    var activeEnd: Date?
    var updatedAt: Date = Date()

    static let empty = WidgetSnapshot(weekStart: WidgetSnapshot.weekStart(for: Date()), dayMinutes: Array(repeating: 0, count: 7))

    static func weekStart(for date: Date, calendar: Calendar = .current) -> Date {
        calendar.dateInterval(of: .weekOfYear, for: date)?.start ?? calendar.startOfDay(for: date)
    }

    /// De waarden voor `date`: valt die in een latere week, dan begint de week weer bij nul.
    func current(at date: Date = Date(), calendar: Calendar = .current) -> WidgetSnapshot {
        var copy = self
        let start = Self.weekStart(for: date, calendar: calendar)
        if start > weekStart {
            copy.weekStart = start
            copy.dayMinutes = Array(repeating: 0, count: 7)
        }
        if let end = activeEnd, end <= date {
            copy.activeStart = nil
            copy.activeEnd = nil
        }
        return copy
    }

    var weekMinutes: Int { dayMinutes.reduce(0, +) }
    var daysStudied: Int { dayMinutes.filter { $0 > 0 }.count }
    var isActive: Bool { activeEnd != nil }

    /// Index van vandaag (0...6) binnen deze week.
    func todayIndex(at date: Date = Date(), calendar: Calendar = .current) -> Int {
        let days = calendar.dateComponents([.day], from: weekStart, to: calendar.startOfDay(for: date)).day ?? 0
        return min(max(days, 0), 6)
    }

    /// Voortgang van de ring, 0...1: naar het weekdoel, of anders dagen gestudeerd van de 7.
    var progress: Double {
        if let goal = goalMinutes, goal > 0 { return min(Double(weekMinutes) / Double(goal), 1) }
        return Double(daysStudied) / 7
    }

    /// Bouwt de cijfers van deze week uit (start, gefocuste minuten) van afgeronde blokken.
    static func make(sessions: [(start: Date, minutes: Int)], now: Date = Date(), calendar: Calendar = .current,
                     goalMinutes: Int? = nil, last: LastBlock?, activeStart: Date?, activeEnd: Date?) -> WidgetSnapshot {
        let start = weekStart(for: now, calendar: calendar)
        var days = Array(repeating: 0, count: 7)
        for session in sessions where session.start >= start {
            let index = calendar.dateComponents([.day], from: start, to: calendar.startOfDay(for: session.start)).day ?? -1
            if (0..<7).contains(index) { days[index] += session.minutes }
        }
        return WidgetSnapshot(
            weekStart: start, dayMinutes: days, goalMinutes: goalMinutes,
            lastBlockMinutes: last?.plan.focusMinutes, lastBlockRounds: last?.plan.rounds,
            activeStart: activeStart, activeEnd: activeEnd, updatedAt: now
        )
    }
}

/// Opslag in de App Group, gedeeld door app, widget en Live Activity.
enum WidgetBridge {
    /// Naam van de widget (moet gelijk zijn aan `kind` in de widgetextensie).
    static let widgetKind = "OutstudyWeek" // l10n-ok
    private static let snapshotKey = "widget.snapshot"
    private static let lastBlockKey = "widget.lastBlock"
    private static let repeatRequestKey = "widget.repeatRequest"
    private static let liveActivityKey = "widget.liveActivityEnabled"

    static var keys: [String] { [snapshotKey, lastBlockKey, repeatRequestKey, liveActivityKey] }

    private static var defaults: UserDefaults { FocusShared.defaults }

    static var snapshot: WidgetSnapshot {
        guard let data = defaults.data(forKey: snapshotKey),
              let value = try? JSONDecoder().decode(WidgetSnapshot.self, from: data) else { return .empty }
        return value
    }

    static var lastBlock: LastBlock? {
        get {
            guard let data = defaults.data(forKey: lastBlockKey) else { return nil }
            return try? JSONDecoder().decode(LastBlock.self, from: data)
        }
        set {
            if let newValue, let data = try? JSONEncoder().encode(newValue) {
                defaults.set(data, forKey: lastBlockKey)
            } else {
                defaults.removeObject(forKey: lastBlockKey)
            }
        }
    }

    /// Live Activity tonen tijdens een blok? Standaard aan; uit te zetten in het lopende blok.
    static var liveActivityEnabled: Bool {
        get { defaults.object(forKey: liveActivityKey) as? Bool ?? true }
        set { defaults.set(newValue, forKey: liveActivityKey) }
    }

    /// Schrijft de cijfers en vraagt iOS de widget opnieuw te tekenen (alleen als er iets veranderde).
    static func publish(_ snapshot: WidgetSnapshot) {
        var old = self.snapshot
        old.updatedAt = snapshot.updatedAt
        guard old != snapshot || defaults.data(forKey: snapshotKey) == nil,
              let data = try? JSONEncoder().encode(snapshot) else { return }
        defaults.set(data, forKey: snapshotKey)
        #if canImport(WidgetKit)
        WidgetCenter.shared.reloadTimelines(ofKind: widgetKind)
        #endif
    }

    // MARK: Startverzoek vanaf de widget of Siri

    /// De knop op de widget draait in de widgetextensie of in de app, afhankelijk van de iOS-versie.
    /// Daarom zet hij alleen een verzoek klaar; de app (die de knop opent) start het blok.
    static func requestRepeat(at date: Date = Date()) {
        defaults.set(date.timeIntervalSince1970, forKey: repeatRequestKey)
    }

    /// Haalt een verzoek op dat niet ouder is dan twee minuten, en wist het.
    static func takeRepeatRequest(now: Date = Date()) -> Bool {
        let value = defaults.double(forKey: repeatRequestKey)
        guard value > 0 else { return false }
        defaults.removeObject(forKey: repeatRequestKey)
        return now.timeIntervalSince1970 - value < 120
    }

    static func wipe() {
        for key in keys { defaults.removeObject(forKey: key) }
        #if canImport(WidgetKit)
        WidgetCenter.shared.reloadAllTimelines()
        #endif
    }
}

/// Links vanuit de widget en de Live Activity naar de app.
enum WidgetLinks {
    static let scheme = "focusblok" // l10n-ok
    /// Opent de app op Vandaag.
    static let today = URL(string: "focusblok://today")! // l10n-ok
    /// Opent het lopende blok.
    static let session = URL(string: "focusblok://session")! // l10n-ok
    /// Herhaalt het laatste blok (iOS 16, waar widgets nog geen knoppen hebben).
    static let repeatLast = URL(string: "focusblok://repeat")! // l10n-ok

    static func isWidgetLink(_ url: URL) -> Bool {
        url.scheme == scheme && ["today", "session", "repeat"].contains(url.host ?? "")
    }
}
