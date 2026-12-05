import FamilyControls
import Foundation
import SwiftUI

struct Profile: Codable, Equatable {
    var xp = 0
    var coins = 0
    var pauseBank = 0
    var streak = 0
    var lastStreakDay: Int?
    var freezes = 0
    var themeID = "teal"
    var ownedThemes: Set<String> = ["teal"]
    /// 0 = systeem, 1 = licht, 2 = donker
    var darkMode = 0
    var onboardingDone = false
    var achievements: Set<String> = []
    var nickname = ""

    var streakState: StreakState { StreakState(streak: streak, lastDay: lastStreakDay, freezes: freezes) }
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
    var streak: Int
    var usedFreeze: Bool
    var earnedFreeze: Bool
    var newAchievements: [Achievement]
    var levelBefore: Int
    var levelAfter: Int
}

struct AppTheme: Identifiable, Equatable {
    var id: String
    var color: Color
    var price: Int

    /// Naam van de kleur in de taal van de app.
    var name: String {
        switch id {
        case "ocean": return L("Blauw", comment: "Themakleur")
        case "sunset": return L("Oranje", comment: "Themakleur")
        case "forest": return L("Groen", comment: "Themakleur")
        case "lavender": return L("Indigo", comment: "Themakleur")
        case "raspberry": return L("Roze", comment: "Themakleur")
        default: return L("Zeegroen", comment: "Themakleur (standaard, blauwgroen)")
        }
    }

    /// Accentkleuren. De standaardkleur komt uit de asset catalog (met eigen dark-mode-variant);
    /// de rest zijn Apple-systeemkleuren, die zich vanzelf aanpassen aan licht/donker en hoog contrast.
    static let all: [AppTheme] = [
        AppTheme(id: "teal", color: Color("AccentColor"), price: 0),
        AppTheme(id: "ocean", color: Color(uiColor: .systemBlue), price: 20),
        AppTheme(id: "sunset", color: Color(uiColor: .systemOrange), price: 30),
        AppTheme(id: "forest", color: Color(uiColor: .systemGreen), price: 30),
        AppTheme(id: "lavender", color: Color(uiColor: .systemIndigo), price: 40),
        AppTheme(id: "raspberry", color: Color(uiColor: .systemPink), price: 50),
    ]

    static func with(id: String) -> AppTheme { all.first { $0.id == id } ?? all[0] }
}
