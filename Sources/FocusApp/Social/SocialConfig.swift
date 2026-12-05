import Foundation

/// Bepaalt of en hoe de vriendenfunctie werkt. Ingesteld via build settings in project.yml:
/// - `FOCUSBLOK_API_BASE_URL`: adres van de vriendenserver, bijvoorbeeld `https://api.example.nl/v1`.
///   Alleen https wordt geaccepteerd.
/// - `FOCUSBLOK_SOCIAL_DEMO`: `YES` toont zonder server een demo met nepvrienden (alleen in het geheugen).
///
/// Zonder server en zonder demo is de vriendenfunctie onzichtbaar. Zo komt er nooit een halve functie
/// in de App Store (richtlijn 2.1) en blijft FocusBlok volledig bruikbaar zonder account.
enum SocialConfig {
    enum Mode: Equatable {
        case live(URL)
        case demo
        case disabled
    }

    /// Versie van de privacyverklaring die je accepteert bij het maken van een account.
    static let privacyVersion = "2026-12"

    /// Link naar de privacyverklaring. Pas aan zodra die gepubliceerd is.
    static let privacyPolicyURL = URL(string: "https://github.com/Alessio2005/focus-ios/blob/main/docs/privacy.md")!

    static var mode: Mode { mode(info: Bundle.main.infoDictionary ?? [:]) }

    static func mode(info: [String: Any]) -> Mode {
        let raw = (info["FocusBlokAPIBaseURL"] as? String)?.trimmingCharacters(in: .whitespaces) ?? ""
        if let url = URL(string: raw), url.scheme?.lowercased() == "https", url.host?.isEmpty == false {
            return .live(url)
        }
        let demo = (info["FocusBlokSocialDemo"] as? String)?.uppercased()
        return demo == "YES" || demo == "1" ? .demo : .disabled
    }

    static var isEnabled: Bool { mode != .disabled }

    static var clientVersion: String {
        let info = Bundle.main.infoDictionary ?? [:]
        let version = info["CFBundleShortVersionString"] as? String ?? "?"
        let build = info["CFBundleVersion"] as? String ?? "?"
        return "\(version) (\(build))"
    }

    /// Maakt de juiste API voor deze build.
    static func makeAPI() -> SocialAPI {
        switch mode {
        case let .live(url): return HTTPSocialAPI(baseURL: url, tokens: KeychainTokenStore())
        case .demo, .disabled: return MockSocialAPI.demo()
        }
    }
}
