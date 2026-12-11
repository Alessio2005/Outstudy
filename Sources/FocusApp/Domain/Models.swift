import FamilyControls
import Foundation
import SwiftUI
import UIKit

struct Profile: Codable, Equatable {
    var xp = 0
    var pauseBank = 0
    /// 0 = systeem, 1 = licht, 2 = donker
    var darkMode = 0
    var onboardingDone = false
    var achievements: Set<String> = []
    var nickname = ""

    // Progressie (versie 2): weekdoel, weekritme en seizoenen.
    var progressionVersion = 0
    var progress = ProgressSettings()
    var season: Season?
    var pastSeasons: [SeasonRecord] = []
    /// Weken (`ProgressCalendar.weekKey`) waarin de weekdoelbonus al gegeven is.
    var weekGoalWeeks: Set<String> = []
    /// Prestatie-id → seizoen waarin hij behaald is (0 = vóór de seizoenen).
    var achievementSeasons: [String: Int] = [:]

    // Vervallen sinds versie 2 (munten, tinten, dagstreak). Ze blijven in het bestand staan zodat
    // een export of een oudere versie van de app niets kwijtraakt, maar de app gebruikt ze niet meer.
    var coins = 0
    var streak = 0
    var lastStreakDay: Int?
    var freezes = 0
    var themeID = "teal"
    var ownedThemes: Set<String> = ["teal"]

    init() {}

    /// Elk veld is optioneel bij het lezen: een profiel uit een oudere (of nieuwere) versie van de
    /// app laadt altijd, in plaats van terug te vallen op een leeg profiel en zo XP kwijt te raken.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = Profile()
        func v<T: Decodable>(_ key: CodingKeys, _ fallback: T) -> T {
            (try? c.decodeIfPresent(T.self, forKey: key)) ?? fallback
        }
        xp = v(.xp, d.xp)
        pauseBank = v(.pauseBank, d.pauseBank)
        darkMode = v(.darkMode, d.darkMode)
        onboardingDone = v(.onboardingDone, d.onboardingDone)
        achievements = v(.achievements, d.achievements)
        nickname = v(.nickname, d.nickname)
        progressionVersion = v(.progressionVersion, d.progressionVersion)
        progress = v(.progress, d.progress)
        season = (try? c.decodeIfPresent(Season.self, forKey: .season)) ?? nil
        pastSeasons = v(.pastSeasons, d.pastSeasons)
        weekGoalWeeks = v(.weekGoalWeeks, d.weekGoalWeeks)
        achievementSeasons = v(.achievementSeasons, d.achievementSeasons)
        coins = v(.coins, d.coins)
        streak = v(.streak, d.streak)
        lastStreakDay = (try? c.decodeIfPresent(Int.self, forKey: .lastStreakDay)) ?? nil
        freezes = v(.freezes, d.freezes)
        themeID = v(.themeID, d.themeID)
        ownedThemes = v(.ownedThemes, d.ownedThemes)
    }
}

struct BlockList: Codable, Equatable, Identifiable {
    var id = UUID()
    var name: String
    var selection = FamilyActivitySelection()

    var hasSelection: Bool {
        !selection.applicationTokens.isEmpty || !selection.categoryTokens.isEmpty || !selection.webDomainTokens.isEmpty
    }

    var summary: String {
        FocusRule(name: name, kind: .dailyLimit, selection: selection).selectionSummary
    }
}

struct StudySession: Codable, Equatable, Identifiable {
    var id = UUID()
    var startedAt: Date
    var endedAt: Date
    var plannedFocusMinutes: Int
    var focusedMinutes: Int
    var task: String
    var subject: String
    var listName: String
    var strict: Bool
    var attempts: Int
    var completed: Bool
    var reward: SessionReward
    var scheduled = false
}

extension StudySession {
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        startedAt = try c.decode(Date.self, forKey: .startedAt)
        endedAt = try c.decodeIfPresent(Date.self, forKey: .endedAt) ?? startedAt
        plannedFocusMinutes = try c.decodeIfPresent(Int.self, forKey: .plannedFocusMinutes) ?? 0
        focusedMinutes = try c.decodeIfPresent(Int.self, forKey: .focusedMinutes) ?? 0
        task = try c.decodeIfPresent(String.self, forKey: .task) ?? ""
        subject = try c.decodeIfPresent(String.self, forKey: .subject) ?? ""
        listName = try c.decodeIfPresent(String.self, forKey: .listName) ?? ""
        strict = try c.decodeIfPresent(Bool.self, forKey: .strict) ?? false
        attempts = try c.decodeIfPresent(Int.self, forKey: .attempts) ?? 0
        completed = try c.decodeIfPresent(Bool.self, forKey: .completed) ?? false
        reward = try c.decodeIfPresent(SessionReward.self, forKey: .reward) ?? .none
        scheduled = try c.decodeIfPresent(Bool.self, forKey: .scheduled) ?? false
    }
}

struct ParkedNote: Codable, Equatable, Identifiable {
    var id = UUID()
    var sessionStart: Date?
    var text: String
    var createdAt = Date()
    var done = false
}

struct SessionResult: Equatable, Identifiable {
    var id = UUID()
    var completed: Bool
    var task: String
    var focusedMinutes: Int
    var attempts: Int
    var reward: SessionReward
    /// Extra XP omdat dit blok je weekdoel haalde (één keer per week).
    var weekBonusXP = 0
    /// Minder XP dan minuten: je zit vandaag boven de 6 uur.
    var xpCapped = false
    /// Je studeert al 3 uur (bijna) aan één stuk: tijd voor een echte pauze.
    var suggestBreak = false
    var week: WeekSummary
    var newRecords: [RecordKind] = []
    var newAchievements: [Achievement]
    var levelBefore: Int
    var levelAfter: Int
    /// Begin van het blok, om de geparkeerde gedachten van dit blok te tonen.
    var sessionStart: Date? = nil
}

/// Accentkleur van de app. Sinds versie 2 is er één tint (Grafiet, `AccentColor`): de
/// tintenwinkel met munten is geschrapt. `Profile.themeID` wordt niet meer gebruikt.
struct AppTheme: Identifiable, Equatable {
    var id: String
    var color: Color

    static let graphite = AppTheme(id: "teal", color: Color("AccentColor")) // l10n-ok: oude id blijft
}
