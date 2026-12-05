import Foundation

/// Openbare adressen die Apple in de app en in App Store Connect verwacht (richtlijnen 1.2, 1.5 en 5.1.1(i)).
///
/// LET OP: deze pagina's bestaan pas als docs/ via GitHub Pages is gepubliceerd (alleen met akkoord van Alessio).
/// Gebruik in App Store Connect exact dezelfde URL's. Zie docs/app-store-compliance.md, eis M-2 en M-3.
enum AppLinks {
    static let privacyPolicy = URL(string: "https://alessio2005.github.io/focus-ios/privacy")!
    static let support = URL(string: "https://alessio2005.github.io/focus-ios/support")!
    static let terms = URL(string: "https://alessio2005.github.io/focus-ios/voorwaarden")!
}
