import Foundation

/// Beloning van één blok. `coins` bestaat alleen nog zodat oude blokken te lezen blijven;
/// munten zijn geschrapt (strategie sectie 2) en nieuwe blokken krijgen er 0.
struct SessionReward: Codable, Equatable {
    var xp: Int
    var coins: Int
    var freeMinutes: Int

    init(xp: Int, coins: Int = 0, freeMinutes: Int) {
        self.xp = xp
        self.coins = coins
        self.freeMinutes = freeMinutes
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        xp = try c.decodeIfPresent(Int.self, forKey: .xp) ?? 0
        coins = try c.decodeIfPresent(Int.self, forKey: .coins) ?? 0
        freeMinutes = try c.decodeIfPresent(Int.self, forKey: .freeMinutes) ?? 0
    }

    static let none = SessionReward(xp: 0, freeMinutes: 0)
}

enum Rewards {
    static let maxPauseBank = 120

    /// 1 XP per gecontroleerde focusminuut, tot 6 uur per dag (`XPRules.dailyXPMinutes`).
    /// Ook een vroeg gestopt blok telt: die minuten waren echt geblokkeerd (nooit straf).
    /// Pauzetegoed (10 minuten per 50 minuten focus) alleen voor een afgerond blok.
    static func sessionReward(focusedMinutes: Int, completed: Bool, creditedToday: Int = 0) -> SessionReward {
        guard focusedMinutes > 0 else { return .none }
        // Vroeg gestopt: XP per gewerkte minuut, maar pas vanaf 10 minuten (geen XP voor even starten en stoppen).
        if !completed && focusedMinutes < XPRules.earlyStopMinimumMinutes { return .none }
        let room = max(XPRules.dailyXPMinutes - max(creditedToday, 0), 0)
        return SessionReward(
            xp: min(focusedMinutes, room),
            freeMinutes: completed ? (focusedMinutes / 50) * 10 : 0
        )
    }

    /// Totale XP voor een level: 0, 100, 300, 600, 1000, ...
    static func xpForLevel(_ level: Int) -> Int { 50 * (level - 1) * level }

    static func level(forXP xp: Int) -> Int {
        var level = 1
        while xpForLevel(level + 1) <= xp { level += 1 }
        return level
    }

    static func levelProgress(xp: Int) -> Double {
        let current = Self.level(forXP: xp)
        let from = xpForLevel(current)
        let to = xpForLevel(current + 1)
        return min(max(Double(xp - from) / Double(to - from), 0), 1)
    }

    private static var levelNames: [String] {
        [
            L("Beginner", comment: "Levelnaam 1"), L("Starter", comment: "Levelnaam 2"),
            L("Doorzetter", comment: "Levelnaam 3"), L("Focusser", comment: "Levelnaam 4"),
            L("Studieheld", comment: "Levelnaam 5"), L("Kennisjager", comment: "Levelnaam 6"),
            L("Meesterbrein", comment: "Levelnaam 7"), L("Focusmeester", comment: "Levelnaam 8"),
            L("Legende", comment: "Levelnaam 9"),
        ]
    }

    static func levelName(_ level: Int) -> String {
        let names = levelNames
        return level <= names.count ? names[max(level, 1) - 1] : L("Legende \(level - names.count + 1)", comment: "Levelnaam na level 9, bijv. Legende 2")
    }
}

/// Aantal dagen op rij met minstens 25 gefocuste minuten. Alleen nog voor de gedeelde ranglijst
/// (serverveld `streak`); de app zelf toont weekritme en seizoenen, en er is niets te verliezen.
enum LegacyStreak {
    static let dailyMinutes = 25

    static func daysInRow(_ sessions: [StudySession], now: Date = Date(),
                          calendar cal: Calendar = ProgressCalendar.calendar) -> Int {
        let perDay = WeekRhythm.minutesPerDay(sessions, calendar: cal)
        var day = cal.startOfDay(for: now)
        // Vandaag nog niet gestudeerd telt niet als onderbreking.
        if (perDay[day] ?? 0) < dailyMinutes { day = ProgressCalendar.addDays(-1, to: day, calendar: cal) }
        var count = 0
        while (perDay[day] ?? 0) >= dailyMinutes {
            count += 1
            day = ProgressCalendar.addDays(-1, to: day, calendar: cal)
        }
        return count
    }
}

// MARK: - Prestaties

/// Cijfers waarop prestaties worden beoordeeld.
struct AchievementStats {
    var completedSessions: Int
    var totalMinutes: Int
    var strictCompleted: Int
    var cleanSessions: Int
    var parkedNotes: Int
    var longestBlock: Int
    var weekGoalsReached: Int
    var rhythmWeeks: Int
    var seasonsFinished: Int
    var seasonGoalsReached: Int
}

/// Een klein aantal prestaties, gekoppeld aan seizoenen en records (strategie sectie 9).
/// Behaalde prestaties blijven behaald; bij elke prestatie onthoudt de app in welk seizoen.
/// Id's die al bestonden ("first", "hours10", ...) zijn gelijk gebleven, zodat ze behaald blijven.
enum Achievement: String, CaseIterable, Identifiable, Codable {
    case first, hours10, hours50, hours100
    case weekGoal, rhythm4, longBlock, clean10, strict, parker
    case seasonGoal, seasonDone

    var id: String { rawValue }

    var title: String {
        switch self {
        case .first: return L("Eerste blok")
        case .hours10: return L("Tien uur")
        case .hours50: return L("Vijftig uur")
        case .hours100: return L("Honderd uur")
        case .weekGoal: return L("Weekdoel gehaald")
        case .rhythm4: return L("In je ritme")
        case .longBlock: return L("Lange adem")
        case .clean10: return L("Smetteloos")
        case .strict: return L("IJzeren wil")
        case .parker: return L("Gedachteparkeerder")
        case .seasonGoal: return L("Seizoensdoel gehaald")
        case .seasonDone: return L("Seizoen afgerond")
        }
    }

    var detail: String {
        switch self {
        case .first: return L("Rond je eerste studieblok af")
        case .hours10: return L("Studeer in totaal 10 uur gefocust")
        case .hours50: return L("Studeer in totaal 50 uur gefocust")
        case .hours100: return L("Studeer in totaal 100 uur gefocust")
        case .weekGoal: return L("Haal voor het eerst je weekdoel")
        case .rhythm4: return L("Haal je weekritme in 4 weken")
        case .longBlock: return L("Rond een blok van 90 minuten of langer af")
        case .clean10: return L("Rond 10 blokken af zonder poging")
        case .strict: return L("Rond een blok af in strikte modus")
        case .parker: return L("Zet 5 gedachten op je parkeerlijst")
        case .seasonGoal: return L("Haal het doel van een seizoen")
        case .seasonDone: return L("Studeer een heel seizoen mee, tot en met de toetsweek")
        }
    }

    var symbol: String {
        switch self {
        case .first: return "checkmark.seal"
        case .hours10, .hours50, .hours100: return "clock"
        case .weekGoal: return "target"
        case .rhythm4: return "calendar"
        case .longBlock: return "hourglass"
        case .clean10: return "sparkles"
        case .strict: return "lock"
        case .parker: return "note.text"
        case .seasonGoal: return "flag.checkered"
        case .seasonDone: return "square.grid.3x3.fill"
        }
    }

    func isMet(_ s: AchievementStats) -> Bool {
        switch self {
        case .first: return s.completedSessions >= 1
        case .hours10: return s.totalMinutes >= 600
        case .hours50: return s.totalMinutes >= 3000
        case .hours100: return s.totalMinutes >= 6000
        case .weekGoal: return s.weekGoalsReached >= 1
        case .rhythm4: return s.rhythmWeeks >= 4
        case .longBlock: return s.longestBlock >= 90
        case .clean10: return s.cleanSessions >= 10
        case .strict: return s.strictCompleted >= 1
        case .parker: return s.parkedNotes >= 5
        case .seasonGoal: return s.seasonGoalsReached >= 1
        case .seasonDone: return s.seasonsFinished >= 1
        }
    }

    static func newlyUnlocked(_ stats: AchievementStats, unlocked: Set<String>) -> [Achievement] {
        allCases.filter { !unlocked.contains($0.rawValue) && $0.isMet(stats) }
    }
}
