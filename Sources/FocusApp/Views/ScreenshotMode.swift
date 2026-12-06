import Foundation

/// Alleen in Debug-builds: start de app met voorbeeldgegevens op een bepaald scherm, zodat CI
/// screenshots kan maken (`-demoScreen home`). In Release-builds staat dit altijd uit.
enum ScreenshotMode {
    static var screen: String? {
        #if DEBUG
        return UserDefaults.standard.string(forKey: "demoScreen")
        #else
        return nil
        #endif
    }

    static var isOn: Bool { screen != nil }

    /// Tabblad dat bij het starten geselecteerd moet zijn.
    static var initialTab: Int {
        switch screen {
        case "insights": return 1
        case "leaderboard", "rewards": return 2
        case "blocking": return 3
        case "more": return 4
        default: return 0
        }
    }
}
