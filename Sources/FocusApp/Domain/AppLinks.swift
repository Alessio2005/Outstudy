import Foundation

/// Openbare adressen die Apple in de app en in App Store Connect verwacht (richtlijnen 1.2, 1.5 en 5.1.1(i)).
///
/// Het pad is de naam van de repository (`Outstudy`), zoals het GitHub-adres en de homepage van de repository
/// (https://alessio2005.github.io/Outstudy/). De oude naam `focus-ios` hoort na de hernoeming van de repository niet meer te werken.
/// LET OP: deze pagina's bestaan pas als docs/ via GitHub Pages is gepubliceerd (alleen met akkoord van Alessio).
/// Gebruik in App Store Connect exact dezelfde URL's. Zie docs/app-store-compliance.md, eis M-2 en M-3.
enum AppLinks {
    static let privacyPolicy = URL(string: "https://alessio2005.github.io/Outstudy/privacy")!
    static let support = URL(string: "https://alessio2005.github.io/Outstudy/support")!
    static let terms = URL(string: "https://alessio2005.github.io/Outstudy/voorwaarden")!
}
