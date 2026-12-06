import SwiftUI
import UIKit

/// Het designsysteem van Outstudy.
///
/// Uitgangspunten (Apple Human Interface Guidelines, iOS 26):
/// - Standaardcomponenten (NavigationStack, TabView, List, Form, toolbars) zodat iOS zelf
///   Liquid Glass, Dynamic Type, dark mode en toegankelijkheid regelt. Geen eigen achtergrond
///   achter tab- of navigatiebalken.
/// - Monochroom: zwart, wit en donkergrijs. De accentkleur (`AccentColor`) is inkt: bijna zwart
///   in licht, bijna wit in donker. Geen groen of andere kleuren; alleen systeemrood voor fouten
///   en destructieve acties.
/// - Liquid Glass alleen op de zwevende laag (tab- en navigatiebalk doen dat zelf, plus
///   `.glassSurface()` en `.glassButtonStyle()` voor eigen zwevende bediening). Nooit op kaarten
///   of lijstrijen.
/// - Systeemtypografie (SF Pro) via tekststijlen, zodat Dynamic Type werkt. Geen vaste puntgroottes
///   voor tekst, behalve de grote timer (die schaalt mee via `@ScaledMetric`).
/// - SF Symbols in plaats van eigen illustraties, emoji of plaatjes.
/// - Tikdoelen minimaal 44 x 44 punten.
enum Theme {

    // MARK: Kleuren

    /// Monochroom palet: zwart, wit en donkergrijs, met Liquid Glass op de zwevende laag.
    /// Er is geen merkkleur meer. De accentkleur is "inkt": bijna zwart in licht, bijna wit in donker.
    /// Contrast (WCAG): inkt #1C1C1E op wit 17,0:1; #F2F2F7 op zwart 18,6:1 en op #1C1C1E 15,4:1.
    enum Colors {
        /// Inkt: hoofdacties, geselecteerde tab, voortgang. Volgt het gekozen monochrome thema.
        static let accent = Color.accentColor
        /// Tekst en symbolen bovenop een vlak in de accentkleur (wit op zwart, zwart op wit).
        static let onAccent = Color(uiColor: .systemBackground)

        /// Achtergrond van een scherm: lichtgrijs (#F2F2F7) in licht, zwart in donker.
        static let background = Color(uiColor: .systemGroupedBackground)
        /// Vlak van een kaart of rij: wit in licht, donkergrijs (#1C1C1E) in donker.
        static let surface = Color(uiColor: .secondarySystemGroupedBackground)
        /// Vlak binnen een kaart (spoor van een ring, tegel, tag).
        static let fill = Color(uiColor: .tertiarySystemFill)
        static let separator = Color(uiColor: .separator)

        static let primaryText = Color.primary
        static let secondaryText = Color.secondary
        static let tertiaryText = Color(uiColor: .tertiaryLabel)

        /// Aan-stand van een schakelaar. In donker grijs (#636366) in plaats van wit, zodat de
        /// witte knop zichtbaar blijft (knop op spoor 3,6:1). In licht inkt.
        static let toggleOn = Color(uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark
                ? UIColor(red: 0x63 / 255, green: 0x63 / 255, blue: 0x66 / 255, alpha: 1)
                : UIColor(red: 0x1C / 255, green: 0x1C / 255, blue: 0x1E / 255, alpha: 1)
        })

        /// Vlak van de glazen hoofdknop in een toolbar (iOS 26, `.confirmationAction`). iOS zet daar
        /// witte tekst op; in donker is inkt bijna wit, dus daar donkergrijs (#636366, wit erop 5,7:1).
        static let toolbarProminent = toggleOn

        /// Gelukt: geen groen meer. Gebruik inkt met een symbool (`checkmark.circle.fill`), zodat
        /// betekenis nooit alleen van kleur afhangt.
        static let positive = Color.primary
        /// Waarschuwing: ook monochroom, altijd met een symbool (`exclamationmark.triangle`).
        static let warning = Color.primary
        /// Alleen voor fouten en destructieve acties (systeemrood, zoals in elke Apple-app).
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

// MARK: - Liquid Glass

extension View {
    /// Glas achter een zwevend bedieningselement (bijv. de knoppen onderaan een lopend blok).
    /// iOS 26: echte Liquid Glass (past zich zelf aan bij Reduce Transparency en Increase Contrast).
    /// Ouder: het dunne systeemmateriaal. Alleen voor de functionele laag, nooit voor inhoud.
    @ViewBuilder
    func glassSurface<S: Shape>(in shape: S, interactive: Bool = false) -> some View {
        if #available(iOS 26.0, *) {
            glassEffect(interactive ? .regular.interactive() : .regular, in: shape)
        } else {
            background(.ultraThinMaterial, in: shape)
        }
    }

    /// Glazen knop (tweede actie, of een knop die boven inhoud zweeft).
    /// iOS 26: `.glass`. Ouder: `.bordered` met een neutrale tint.
    @ViewBuilder
    func glassButtonStyle() -> some View {
        if #available(iOS 26.0, *) {
            buttonStyle(.glass)
        } else {
            buttonStyle(.bordered).tint(.primary)
        }
    }

    /// Voor de bevestigknop in een toolbar (`.confirmationAction`, zoals "Klaar" of "Bewaar").
    /// iOS 26 maakt die knop een getint glasvlak met witte tekst; zie `Theme.Colors.toolbarProminent`.
    @ViewBuilder
    func confirmationTint() -> some View {
        if #available(iOS 26.0, *) {
            tint(Theme.Colors.toolbarProminent)
        } else {
            self
        }
    }

    /// Zwevende balk onderaan met de hoofdactie. iOS 26: `safeAreaBar`, zodat de inhoud eronder
    /// vervaagt (scroll edge effect, HIG Layout › Visual hierarchy) in plaats van door de knop heen
    /// te lopen. Ouder: `safeAreaInset` op het dunne systeemmateriaal.
    @ViewBuilder
    func floatingBottomBar<Bar: View>(@ViewBuilder _ bar: () -> Bar) -> some View {
        if #available(iOS 26.0, *) {
            safeAreaBar(edge: .bottom, content: bar)
        } else {
            safeAreaInset(edge: .bottom) {
                bar().frame(maxWidth: .infinity).background(.bar)
            }
        }
    }

    /// Schakelaars in het monochrome palet (iOS maakt ze anders groen).
    func monochromeToggles() -> some View {
        toggleStyle(MonochromeToggleStyle())
    }
}

/// Standaard iOS-schakelaar, maar met `Theme.Colors.toggleOn` in plaats van groen.
struct MonochromeToggleStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Toggle(configuration)
            .toggleStyle(.switch)
            .tint(Theme.Colors.toggleOn)
    }
}

/// Hoofdknop: een massief vlak in inkt met tekst in de omgekeerde kleur (zwart met wit, of
/// wit met zwart). Volgens de HIG kleur je bij een hoofdactie het vlak, niet het label.
struct InkButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(Theme.Colors.onAccent)
            .padding(.horizontal, Theme.Spacing.l)
            .padding(.vertical, Theme.Spacing.s)
            .frame(minHeight: Theme.Size.minTapTarget)
            .background(Theme.Colors.accent, in: Capsule())
            .opacity(isEnabled ? (configuration.isPressed ? 0.75 : 1) : 0.35)
            .contentShape(Capsule())
    }
}
