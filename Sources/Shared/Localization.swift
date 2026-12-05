import Foundation

/// Taal van de app.
///
/// Standaard volgt de app de taal van iOS (Apple-conventie). De gebruiker kan per app een andere
/// taal kiezen, in iOS (Instellingen > FocusBlok > Taal) of in de app zelf. Beide schrijven
/// dezelfde instelling (`AppleLanguages` in de app), dus ze spreken elkaar nooit tegen.
///
/// Extensies (blokkeerscherm, blokkeeractie, bewaking) draaien in een eigen proces en zien de
/// instelling van de app niet. Daarom zetten we de gekozen taal ook in de App Group; `L()` kiest
/// daarmee in elk proces dezelfde vertaling. Meldingen worden in de app gemaakt, dus die volgen
/// automatisch.
public enum AppLanguage {
    /// Talen met een volledige vertaling in Localizable.xcstrings, in de volgorde van de taalkiezer.
    public static let supported = ["nl", "en", "de", "fr", "es", "it", "pt-BR", "tr"]

    /// Sleutel in de App Group: de gekozen taalcode, of niets = volg iOS.
    public static let groupKey = "app.language"

    /// Taalcode die de gebruiker zelf koos, of nil als de app de taal van iOS volgt.
    public static var chosen: String? {
        let code = FocusShared.defaults.string(forKey: groupKey)
        return code.flatMap(normalized)
    }

    /// Taal die nu echt gebruikt wordt (gekozen taal, anders de beste match met iOS).
    public static var current: String {
        if let chosen { return chosen }
        return Bundle.main.preferredLocalizations.first.flatMap(normalized) ?? "en"
    }

    /// Locale voor opmaak van getallen, datums en meervouden in de gekozen taal, met de regio
    /// van het apparaat (bijv. Engels met Nederlandse datumvolgorde blijft herkenbaar).
    public static var locale: Locale {
        guard let chosen else { return .autoupdatingCurrent }
        var identifier = chosen.replacingOccurrences(of: "-", with: "_")
        if !identifier.contains("_"), let region = Locale.current.region?.identifier {
            identifier += "_\(region)"
        }
        return Locale(identifier: identifier)
    }

    /// Bundle met de vertalingen van de gekozen taal. Valt terug op de gewone bundle.
    public static var bundle: Bundle {
        guard let chosen else { return .main }
        return lprojBundle(chosen) ?? .main
    }

    static func lprojBundle(_ code: String) -> Bundle? {
        let candidates = [code, code.lowercased(), code.replacingOccurrences(of: "-", with: "_")]
        for name in candidates {
            if let path = Bundle.main.path(forResource: name, ofType: "lproj"), let bundle = Bundle(path: path) {
                return bundle
            }
        }
        return nil
    }

    /// Zet de taal. nil = volg iOS. Werkt direct voor alles wat via `L()` of de SwiftUI-omgeving loopt;
    /// `AppleLanguages` zorgt dat ook iOS-onderdelen (zoals systeemknoppen) na een herstart meegaan.
    public static func set(_ code: String?) {
        let code = code.flatMap(normalized)
        if let code {
            FocusShared.defaults.set(code, forKey: groupKey)
            UserDefaults.standard.set([code], forKey: "AppleLanguages")
        } else {
            FocusShared.defaults.removeObject(forKey: groupKey)
            UserDefaults.standard.removeObject(forKey: "AppleLanguages")
        }
    }

    /// Bij het starten van de app: neem een keuze over die in iOS-Instellingen is gemaakt,
    /// zodat extensies die ook gebruiken.
    public static func syncFromSystemSetting() {
        let domain = Bundle.main.bundleIdentifier.flatMap { UserDefaults.standard.persistentDomain(forName: $0) }
        let appLevel = (domain?["AppleLanguages"] as? [String])?.first.flatMap(normalized)
        if appLevel != chosen {
            if let appLevel {
                FocusShared.defaults.set(appLevel, forKey: groupKey)
            } else {
                FocusShared.defaults.removeObject(forKey: groupKey)
            }
        }
    }

    /// Maakt van "en-US", "pt_BR" of "nl-NL" een code uit `supported`, of nil.
    public static func normalized(_ code: String) -> String? {
        let cleaned = code.replacingOccurrences(of: "_", with: "-")
        if let exact = supported.first(where: { $0.caseInsensitiveCompare(cleaned) == .orderedSame }) { return exact }
        let language = cleaned.split(separator: "-").first.map(String.init)?.lowercased() ?? cleaned
        if language == "pt" { return "pt-BR" }
        return supported.first { $0 == language }
    }

    /// Naam van een taal in die taal zelf (zoals iOS dat ook doet), bijv. "Deutsch".
    public static func nativeName(_ code: String) -> String {
        let locale = Locale(identifier: code)
        let name = locale.localizedString(forIdentifier: code) ?? code
        return name.prefix(1).uppercased() + name.dropFirst()
    }
}

/// Vertaalt een tekst in de gekozen taal. Gebruik dit voor alle zichtbare teksten die als `String`
/// door de code gaan (meldingen, foutmeldingen, het blokkeerscherm, parameters van componenten).
/// Teksten die direct in `Text("...")`, `Button("...")` enz. staan, vertaalt SwiftUI zelf.
/// Xcode haalt de sleutels uit `L("...")` voor Localizable.xcstrings.
public func L(_ key: String.LocalizationValue, comment: StaticString? = nil) -> String {
    String(localized: key, table: nil, bundle: AppLanguage.bundle, locale: AppLanguage.locale, comment: comment)
}

public extension Date {
    /// Zoals `formatted(date:time:)`, maar in de taal die in de app gekozen is.
    func appFormatted(date: Date.FormatStyle.DateStyle, time: Date.FormatStyle.TimeStyle) -> String {
        formatted(Date.FormatStyle(date: date, time: time).locale(AppLanguage.locale))
    }
}
