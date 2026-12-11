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
    static var initialTab: AppTab {
        switch screen {
        case "plan": return .plan
        case "insights", "progress", "rewards": return .progress
        case "leaderboard", "together": return .together
        default: return .today
        }
    }

    /// Profielblad meteen open (instellingen, blokkeren). `blocking` is sinds de vier tabs ook
    /// het profielblad; daar staat Blokkeren als eerste rij.
    static var opensProfile: Bool {
        screen == "more" || screen == "blocking"
    }
}
