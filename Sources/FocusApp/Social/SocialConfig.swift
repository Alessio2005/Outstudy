import Foundation

/// Bepaalt of en hoe de vriendenfunctie werkt. Ingesteld via build settings in project.yml:
/// - `FOCUSBLOK_SUPABASE_URL`: het Supabase-project, bijvoorbeeld `https://efrcliycffavngstleqh.supabase.co`.
///   Alleen https wordt geaccepteerd.
/// - `FOCUSBLOK_SUPABASE_KEY`: de **publishable key** (`sb_publishable_…`). Een secret/service-role-sleutel
///   wordt geweigerd: die hoort nooit in een app.
/// - `FOCUSBLOK_SOCIAL_DEMO`: `YES` toont zonder server een demo met nepvrienden (alleen in het geheugen).
///
/// Zonder server en zonder demo is de vriendenfunctie onzichtbaar. Zo komt er nooit een halve functie
/// in de App Store (richtlijn 2.1) en blijft Outstudy volledig bruikbaar zonder account.
enum SocialConfig {
    enum Mode: Equatable {
        case live(url: URL, key: String)
        case demo
        case disabled
    }

    /// Versie van de privacyverklaring die je accepteert bij het maken van een account.
    static let privacyVersion = "2026-12"

    static var mode: Mode { mode(info: Bundle.main.infoDictionary ?? [:]) }

    static func mode(info: [String: Any]) -> Mode {
        let raw = (info["FocusBlokSupabaseURL"] as? String)?.trimmingCharacters(in: .whitespaces) ?? ""
        let key = (info["FocusBlokSupabaseKey"] as? String)?.trimmingCharacters(in: .whitespaces) ?? ""
        if let url = URL(string: raw), url.scheme?.lowercased() == "https", url.host?.isEmpty == false,
           isPublishableKey(key) {
            return .live(url: url, key: key)
        }
        let demo = (info["FocusBlokSocialDemo"] as? String)?.uppercased()
        return demo == "YES" || demo == "1" ? .demo : .disabled
    }

    /// Alleen een publishable key (of de oude anon-JWT) mag in de app. Secret- en service-role-sleutels niet.
    static func isPublishableKey(_ key: String) -> Bool {
        if key.hasPrefix("sb_publishable_") { return key.count > "sb_publishable_".count }
        if key.hasPrefix("sb_secret_") || key.isEmpty { return false }
        // Oude JWT-sleutels: lees de rol uit het middelste deel.
        let parts = key.split(separator: ".")
        guard parts.count == 3 else { return false }
        var payload = String(parts[1]).replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
        while payload.count % 4 != 0 { payload += "=" }
        guard let data = Data(base64Encoded: payload),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return false }
        return json["role"] as? String == "anon"
    }

    static var isEnabled: Bool { mode != .disabled }

    static var clientVersion: String {
        let info = Bundle.main.infoDictionary ?? [:]
        let version = info["CFBundleShortVersionString"] as? String ?? "?"
        let build = info["CFBundleVersion"] as? String ?? "?"
        return "\(version) (\(build))" // l10n-ok
    }

    /// Het Google-client-ID (type iOS) voor "Doorgaan met Google". Zonder ID is die knop verborgen.
    /// Ingesteld via `FOCUSBLOK_GOOGLE_CLIENT_ID` in project.yml. Het is geen geheim: het zit ook in de redirect-URL.
    static var googleClientID: String? { googleClientID(info: Bundle.main.infoDictionary ?? [:]) }

    static func googleClientID(info: [String: Any]) -> String? {
        let id = (info["FocusBlokGoogleClientID"] as? String)?.trimmingCharacters(in: .whitespaces) ?? ""
        return id.hasSuffix(".apps.googleusercontent.com") && id.count > ".apps.googleusercontent.com".count ? id : nil
    }

    /// Apple en Google tonen we alleen als er een server is (of de demo): zonder server is er geen account om te koppelen.
    static var offersSocialLogin: Bool { mode != .disabled }

    /// Maakt de juiste API voor deze build.
    static func makeAPI() -> SocialAPI {
        switch mode {
        case let .live(url, key):
            let tokens = KeychainTokenStore()
            tokens.clearIfFreshInstall()
            return SupabaseSocialAPI(projectURL: url, publishableKey: key, tokens: tokens)
        case .demo, .disabled: return MockSocialAPI.demo()
        }
    }
}
