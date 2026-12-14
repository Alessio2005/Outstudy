import Foundation

/// Openbare adressen die Apple in de app en in App Store Connect verwacht (richtlijnen 1.2, 1.5 en 5.1.1(i)).
///
/// De privacytekst staat volledig in de app (Profiel > Over > Privacy en je gegevens); de app linkt er niet meer naar.
/// `privacyPolicy` bestaat alleen nog voor het veld "Privacybeleid-URL" in App Store Connect, dat Apple verplicht stelt.
///
/// LET OP: deze pagina's bestaan pas als docs/ via GitHub Pages is gepubliceerd (alleen met akkoord van Alessio).
/// Gebruik in App Store Connect exact dezelfde URL's. Zie docs/app-store-compliance.md, eis M-2 en M-3.
enum AppLinks {
    static let privacyPolicy = URL(string: "https://alessio2005.github.io/Outstudy/privacy")!
    static let support = URL(string: "https://alessio2005.github.io/Outstudy/support")!
    static let terms = URL(string: "https://alessio2005.github.io/Outstudy/voorwaarden")!
}
