import SwiftUI
import UIKit

/// Het designsysteem van FocusBlok.
///
/// Uitgangspunten (Apple Human Interface Guidelines, iOS 26):
/// - Standaardcomponenten (NavigationStack, TabView, List, Form, toolbars) zodat iOS zelf
///   Liquid Glass, Dynamic Type, dark mode en toegankelijkheid regelt. Geen eigen achtergrond
///   achter tab- of navigatiebalken.
/// - Eén accentkleur (`AccentColor` in de asset catalog, ook in dark mode afgestemd). Verder
///   alleen semantische systeemkleuren. Rood/oranje/groen alleen voor betekenis, nooit als decoratie.
/// - Systeemtypografie (SF Pro) via tekststijlen, zodat Dynamic Type werkt. Geen vaste puntgroottes
///   voor tekst, behalve de grote timer (die schaalt mee via `@ScaledMetric`).
/// - SF Symbols in plaats van eigen illustraties, emoji of plaatjes.
/// - Tikdoelen minimaal 44 x 44 punten.
enum Theme {

    // MARK: Kleuren

    enum Colors {
        /// De enige merkkleur. Gebruik bij voorkeur `.tint` / `Color.accentColor` zodat
        /// de door de gebruiker gekozen accentkleur ook meekomt.
        static let accent = Color.accentColor

        /// Achtergrond van een scherm met gegroepeerde inhoud (zoals Instellingen).
        static let background = Color(uiColor: .systemGroupedBackground)
        /// Vlak van een kaart of rij bovenop `background`.
        static let surface = Color(uiColor: .secondarySystemGroupedBackground)
        /// Vlak binnen een kaart (bijv. een spoor van een voortgangsring of een tag).
        static let fill = Color(uiColor: .tertiarySystemFill)
        static let separator = Color(uiColor: .separator)

        static let primaryText = Color.primary
        static let secondaryText = Color.secondary
        static let tertiaryText = Color(uiColor: .tertiaryLabel)

        /// Alleen voor betekenis: gelukt, waarschuwing, fout of destructief.
        static let positive = Color(uiColor: .systemGreen)
        static let warning = Color(uiColor: .systemOrange)
        static let critical = Color(uiColor: .systemRed)
    }

    // MARK: Ruimte (8-puntsraster)

    enum Spacing {
        static let xxs: CGFloat = 2
        static let xs: CGFloat = 4
        static let s: CGFloat = 8
        static let m: CGFloat = 12
        static let l: CGFloat = 16
        static let xl: CGFloat = 24
        static let xxl: CGFloat = 32
        /// Horizontale marge van een scherm, gelijk aan die van een `.insetGrouped` List.
        static let screen: CGFloat = 16
    }

    // MARK: Vormen

    enum Radius {
        /// Kaarten en gegroepeerde vlakken (iOS 26 gebruikt ronder hoeken dan vroeger).
        static let card: CGFloat = 20
        /// Knoppen en kleine vlakken.
        static let control: CGFloat = 12
        static let small: CGFloat = 8
    }

    // MARK: Afmetingen

    enum Size {
        /// Minimaal tikdoel volgens de HIG.
        static let minTapTarget: CGFloat = 44
        /// Hoogte van een grote hoofdknop onderaan een scherm.
        static let primaryButtonHeight: CGFloat = 50
        static let avatarSmall: CGFloat = 32
        static let avatar: CGFloat = 40
        static let avatarLarge: CGFloat = 72
    }

    // MARK: Typografie

    /// Tekststijlen. Gebruik altijd deze of de standaard SwiftUI-stijlen; ze schalen mee met Dynamic Type.
    enum Typography {
        static let screenTitle = Font.largeTitle.bold()
        static let sectionTitle = Font.headline
        static let body = Font.body
        static let secondary = Font.subheadline
        static let caption = Font.footnote
        /// Grote getallen in een metriek (bijv. "45 min").
        static let metric = Font.title2.weight(.semibold)
        /// Grote getallen bovenaan een scherm (bijv. eigen score in het leaderboard).
        static let metricLarge = Font.largeTitle.weight(.semibold)
    }

    // MARK: Animatie

    enum Motion {
        static let standard = Animation.easeInOut(duration: 0.25)
        static let gentle = Animation.spring(response: 0.4, dampingFraction: 0.9)

        /// Geeft `nil` terug als Reduce Motion aan staat, zodat er geen beweging is.
        static func animation(_ animation: Animation = standard, reduceMotion: Bool) -> Animation? {
            reduceMotion ? nil : animation
        }
    }
}

// MARK: - Haptics

/// Subtiele haptische feedback. Werkt ook op iOS 16 (daarom geen `.sensoryFeedback`).
enum Haptics {
    static func success() {
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }

    static func warning() {
        UINotificationFeedbackGenerator().notificationOccurred(.warning)
    }

    static func selection() {
        UISelectionFeedbackGenerator().selectionChanged()
    }

    static func tap() {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }
}
