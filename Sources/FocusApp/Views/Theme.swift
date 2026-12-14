import SwiftUI
import UIKit

/// Het designsysteem van Outstudy.
///
/// Uitgangspunten (Apple Human Interface Guidelines, iOS 26):
/// - Standaardcomponenten (NavigationStack, TabView, List, Form, toolbars) zodat iOS zelf
///   Liquid Glass, Dynamic Type, dark mode en toegankelijkheid regelt. Geen eigen achtergrond
///   achter tab- of navigatiebalken.
/// - Merkpalet: bosgroen, smaragd (acties, selectie) en mint (gelukt, voortgang, energie) op warm
///   off-white, met een eigen donkere variant. Kleur heeft altijd een functie en nooit alleen:
///   er staat een symbool of tekst bij. Systeemrood voor fouten en destructieve acties.
/// - Liquid Glass alleen op de zwevende laag (tab- en navigatiebalk doen dat zelf, plus
///   `.glassSurface()` en `.glassButtonStyle()` voor eigen zwevende bediening). Nooit op kaarten
///   of lijstrijen.
/// - Systeemtypografie (SF Pro) via tekststijlen, zodat Dynamic Type werkt. Geen vaste puntgroottes
///   voor tekst, behalve de grote timer (die schaalt mee via `@ScaledMetric`).
/// - SF Symbols in plaats van eigen illustraties, emoji of plaatjes.
/// - Tikdoelen minimaal 44 x 44 punten.
enum Theme {

    // MARK: Kleuren

    /// Merkpalet: bosgroen, smaragd en mint op warm off-white. Kleur heeft altijd een functie:
    /// smaragd = acties en selectie, mint = gelukt, voortgang en energie, rood = fouten.
    /// Betekenis hangt nooit alleen aan kleur; er staat altijd een symbool of tekst bij.
    ///
    /// Contrast (WCAG 2.2 AA, tekst 4,5:1, grote tekst en symbolen 3:1):
    /// - bosgroen #14291F op off-white #F7F6F2 en op wit: ruim 14:1
    /// - wit op smaragd #15803D: 5,0:1 (hoofdknop licht)
    /// - donker: #0B1A10 op #4ADE80 (hoofdknop donker) ruim 10:1; #F4F3EE op #16271E ruim 13:1
    /// - mint-tekst licht #1F7A63 op wit 5,2:1 en op off-white 4,8:1; mint donker #5FD0B2 op #19233A 7,5:1
    /// - secundaire tekst licht #56645B op off-white 5,7:1; donker #A6B8AD op #16271E 7,5:1
    enum Colors {
        /// Rauwe merkkleuren, voor logo, illustratie en achtergronden. Gebruik voor UI de rollen hieronder.
        static let brandNavy = Color(hex: 0x14291F)
        static let brandIndigo = Color(hex: 0x15803D)
        static let brandMint = Color(hex: 0x50BFA2)
        static let brandOffWhite = Color(hex: 0xF7F6F2)

        /// Smaragd: hoofdacties, geselecteerde tab, voortgang. Volgt `AccentColor` (licht #15803D, donker #4ADE80).
        static let accent = Color.accentColor
        /// Tekst en symbolen bovenop een vlak in de accentkleur (wit op smaragd, bosgroen op lichtgroen).
        static let onAccent = Color.dynamic(light: 0xFFFFFF, dark: 0x0B1A10)
        /// Zachte tint van de accentkleur voor een geselecteerde kaart of chip (nooit de enige aanwijzing).
        static let accentSoft = Color.dynamic(light: 0xE3F3E8, dark: 0x1F3D2B)

        /// Achtergrond van een scherm: warm off-white in licht, diep bosgroen in donker.
        static let background = Color.dynamic(light: 0xF7F6F2, dark: 0x0E1A14)
        /// Vlak van een kaart of rij: wit in licht, bosgroen in donker.
        static let surface = Color.dynamic(light: 0xFFFFFF, dark: 0x16271E)
        /// Vlak binnen een kaart (spoor van een ring, tegel, tag).
        static let fill = Color.dynamic(light: 0xEDEBE4, dark: 0x23382C)
        static let separator = Color(uiColor: .separator)
        /// Rand van een niet-gekozen keuzekaart. 3:1 tegen de achtergrond, zodat de vorm zichtbaar blijft.
        static let outline = Color.dynamic(light: 0x8A9A90, dark: 0x6B8576)

        static let primaryText = Color.dynamic(light: 0x14291F, dark: 0xF4F3EE)
        static let secondaryText = Color.dynamic(light: 0x56645B, dark: 0xA6B8AD)
        static let tertiaryText = Color(uiColor: .tertiaryLabel)

        /// Mint als vlak, ring of symbool (niet voor kleine tekst op wit).
        static let mint = Color.dynamic(light: 0x50BFA2, dark: 0x5FD0B2)
        /// Mint voor tekst: donkerder in licht, zodat er 4,5:1 contrast is.
        static let mintText = Color.dynamic(light: 0x1F7A63, dark: 0x5FD0B2)
        /// Zachte mint-tint voor een kaart met goed nieuws (met symbool en tekst erbij).
        static let mintSoft = Color.dynamic(light: 0xE3F5EF, dark: 0x1B3A33)

        /// Aan-stand van een schakelaar.
        static let toggleOn = Color.dynamic(light: 0x15803D, dark: 0x3FB868)

        /// Vlak van de glazen hoofdknop in een toolbar (iOS 26, `.confirmationAction`). iOS zet daar
        /// witte tekst op; wit op #15803D is 5,0:1, in licht en in donker.
        static let toolbarProminent = Color(hex: 0x15803D)

        /// Gelukt: mint met een symbool (`checkmark.circle.fill`), zodat betekenis nooit alleen van kleur afhangt.
        static let positive = mintText
        /// Waarschuwing: amber, altijd met een symbool (`exclamationmark.triangle`). Licht 5,0:1, donker 9:1.
        static let warning = Color.dynamic(light: 0xB45309, dark: 0xF5B65B)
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
        static let screenTitle = Font.system(.largeTitle, design: .rounded).weight(.bold)
        /// Grote, vriendelijke titel voor onboarding en lege toestanden.
        static let display = Font.system(.largeTitle, design: .rounded).weight(.bold)
        static let sectionTitle = Font.headline
        static let body = Font.body
        static let secondary = Font.subheadline
        static let caption = Font.footnote
        /// Grote getallen in een metriek (bijv. "45 min").
        static let metric = Font.system(.title2, design: .rounded).weight(.semibold)
        /// Grote getallen bovenaan een scherm (bijv. eigen score in het leaderboard).
        static let metricLarge = Font.system(.largeTitle, design: .rounded).weight(.semibold)
    }

    // MARK: Animatie

    enum Motion {
        static let standard = Animation.easeInOut(duration: 0.25)
        static let gentle = Animation.spring(response: 0.4, dampingFraction: 0.9)
        /// Keuze die "inklikt": korte veer, voor selectie van kaarten en chips.
        static let select = Animation.spring(response: 0.3, dampingFraction: 0.75)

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

/// Hoofdknop: een massief smaragdgroen vlak met witte tekst (in donker lichtgroen met donkere tekst). Volgens de HIG kleur je bij een hoofdactie het vlak, niet het label.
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


// MARK: - Kleurhulpen

extension Color {
    /// Kleur uit een hexwaarde (sRGB), bijv. `Color(hex: 0x15803D)`.
    init(hex: UInt32, opacity: Double = 1) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255,
                  opacity: opacity)
    }

    /// Kleur die met licht en donker meeverandert (zonder asset-catalogus).
    static func dynamic(light: UInt32, dark: UInt32) -> Color {
        Color(uiColor: UIColor { traits in
            UIColor(hex: traits.userInterfaceStyle == .dark ? dark : light)
        })
    }
}

extension UIColor {
    convenience init(hex: UInt32) {
        self.init(red: CGFloat((hex >> 16) & 0xFF) / 255,
                  green: CGFloat((hex >> 8) & 0xFF) / 255,
                  blue: CGFloat(hex & 0xFF) / 255,
                  alpha: 1)
    }
}
