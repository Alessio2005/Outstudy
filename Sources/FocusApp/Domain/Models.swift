import FamilyControls
import Foundation
import SwiftUI
import UIKit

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
    /// Begin van het blok, om de geparkeerde gedachten van dit blok te tonen.
    var sessionStart: Date? = nil
}

struct AppTheme: Identifiable, Equatable {
    var id: String
    var color: Color
    var price: Int

    /// Naam van de tint in de taal van de app.
    var name: String {
        switch id {
        case "ocean": return L("Antraciet", comment: "Thema: donkergrijze inkt")
        case "sunset": return L("Staal", comment: "Thema: middengrijze inkt")
        case "lavender": return L("Zilver", comment: "Thema: lichtgrijze inkt")
        default: return L("Grafiet", comment: "Thema (standaard): zwart in licht, wit in donker")
        }
    }

    /// Monochrome tinten voor hoofdknoppen, voortgang en de geselecteerde tab. Elke tint heeft een
    /// licht- en donkervariant met minstens 4,5:1 contrast tegen de achtergrond en tegen de tekst
    /// op een knop (`Theme.Colors.onAccent`).
    ///
    /// De id's zijn die van de oude kleurthema's, zodat gekochte thema's gekocht blijven.
    /// "forest" en "raspberry" zijn vervallen; `AppStore.migrateThemes()` geeft de munten terug.
    static let all: [AppTheme] = [
        AppTheme(id: "teal", color: Color("AccentColor"), price: 0),          // #1C1C1E / #F2F2F7
        AppTheme(id: "ocean", color: mono(light: 0x3A3A3C, dark: 0xD1D1D6), price: 20),  // 11,4:1 / 13,0:1
        AppTheme(id: "sunset", color: mono(light: 0x48484A, dark: 0xAEAEB2), price: 30), // 9,0:1 / 9,5:1
        AppTheme(id: "lavender", color: mono(light: 0x636366, dark: 0x8E8E93), price: 40), // 6,0:1 / 6,3:1
    ]

    /// Vervallen kleurthema's met hun oude prijs, voor de teruggave.
    static let retired: [String: Int] = ["forest": 30, "raspberry": 50]

    private static func mono(light: UInt32, dark: UInt32) -> Color {
        func ui(_ hex: UInt32) -> UIColor {
            UIColor(red: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
                    blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
        }
        return Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? ui(dark) : ui(light) })
    }

    static func with(id: String) -> AppTheme { all.first { $0.id == id } ?? all[0] }
}
