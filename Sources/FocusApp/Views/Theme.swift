import SwiftUI
import UIKit

/// Het designsysteem van Outstudy.
///
/// Uitgangspunten (Apple Human Interface Guidelines, iOS 26):
/// - Standaardcomponenten (NavigationStack, TabView, List, Form, toolbars) zodat iOS zelf
///   Liquid Glass, Dynamic Type, dark mode en toegankelijkheid regelt. Geen eigen achtergrond
///   achter tab- of navigatiebalken.
/// - Merkpalet: bosgroen, smaragd (acties, selectie) en limoen (gelukt, voortgang, energie) op warm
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

    /// Merkpalet: bosgroen, smaragdgroen en limoen op warm off-white. Kleur heeft altijd een functie:
    /// smaragd = acties en selectie, limoen = gelukt, voortgang en energie, rood = fouten.
    /// Betekenis hangt nooit alleen aan kleur; er staat altijd een symbool of tekst bij.
    ///
    /// Contrast (WCAG 2.2 AA, tekst 4,5:1, grote tekst en symbolen 3:1):
    /// - donkergroen #12281C op off-white #F5F7F1 en op wit: 14,5:1 en 15,6:1
    /// - wit op smaragd #15803D: 5,0:1 (hoofdknop licht); smaragd op off-white 4,7:1
    /// - donker: #0B1A12 op #5BD68B (hoofdknop donker) 9,8:1; #F2F7F0 op #15271C 14,4:1
    /// - limoen-tekst licht #477010 op wit 5,8:1, op off-white 5,4:1 en op mintSoft 5,2:1; limoen donker #A3E635 op #15271C 10,4:1
    /// - secundaire tekst licht #55665B op off-white 5,7:1; donker #A5B8AC op #15271C 7,5:1
    enum Colors {
        /// Rauwe merkkleuren, voor logo, illustratie en achtergronden. Gebruik voor UI de rollen hieronder.
        static let brandNavy = Color(hex: 0x12281C)
        static let brandGreen = Color(hex: 0x15803D)
        static let brandMint = Color(hex: 0xA3E635)
        static let brandOffWhite = Color(hex: 0xF5F7F1)

        /// Smaragd: hoofdacties, geselecteerde tab, voortgang. Volgt `AccentColor` (licht #15803D, donker #5BD68B).
        static let accent = Color.accentColor
        /// Tekst en symbolen bovenop een vlak in de accentkleur (wit op smaragd, donkergroen op lichtgroen).
        static let onAccent = Color.dynamic(light: 0xFFFFFF, dark: 0x0B1A12)
        /// Zachte tint van de accentkleur voor een geselecteerde kaart of chip (nooit de enige aanwijzing).
        static let accentSoft = Color.dynamic(light: 0xE3F3E8, dark: 0x1B3A27)

        /// Achtergrond van een scherm: warm off-white in licht, diep bosgroen in donker.
        static let background = Color.dynamic(light: 0xF5F7F1, dark: 0x0B1A12)
        /// Vlak van een kaart of rij: wit in licht, donkergroen in donker.
        static let surface = Color.dynamic(light: 0xFFFFFF, dark: 0x15271C)
        /// Vlak binnen een kaart (spoor van een ring, tegel, tag).
        static let fill = Color.dynamic(light: 0xE6EBE0, dark: 0x223629)
        static let separator = Color(uiColor: .separator)
        /// Rand van een niet-gekozen keuzekaart. 3:1 tegen de achtergrond, zodat de vorm zichtbaar blijft.
        static let outline = Color.dynamic(light: 0x7F8C84, dark: 0x6B8074)

        static let primaryText = Color.dynamic(light: 0x12281C, dark: 0xF2F7F0)
        static let secondaryText = Color.dynamic(light: 0x55665B, dark: 0xA5B8AC)
        static let tertiaryText = Color(uiColor: .tertiaryLabel)

        /// Limoen als vlak, ring of symbool (niet voor kleine tekst op wit).
        static let mint = Color.dynamic(light: 0x65A30D, dark: 0xA3E635)
        /// Limoen voor tekst: donkerder in licht, zodat er 4,5:1 contrast is.
        static let mintText = Color.dynamic(light: 0x477010, dark: 0xA3E635)
        /// Zachte limoentint voor een kaart met goed nieuws (met symbool en tekst erbij).
        static let mintSoft = Color.dynamic(light: 0xECF5D9, dark: 0x24361A)

        /// Aan-stand van een schakelaar.
        static let toggleOn = Color.dynamic(light: 0x15803D, dark: 0x2FA866)

        /// Vlak van de glazen hoofdknop in een toolbar (iOS 26, `.confirmationAction`). iOS zet daar
        /// witte tekst op; wit op #15803D is 5,0:1, in licht en in donker.
        static let toolbarProminent = Color(hex: 0x15803D)

        /// Gelukt: limoen met een symbool (`checkmark.circle.fill`), zodat betekenis nooit alleen van kleur afhangt.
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

/// Hoofdknop: een massief groen vlak met witte tekst (in donker lichtgroen met donkergroene tekst). Volgens de HIG kleur je bij een hoofdactie het vlak, niet het label.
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
