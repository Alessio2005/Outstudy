# Design van Outstudy

Outstudy moet aanvoelen als een app van Apple zelf: rustig, duidelijk en zonder versiering.
Dit document beschrijft de regels. De code staat in `Sources/FocusApp/Views/Theme.swift`
(kleuren, ruimte, typografie, haptics) en `Sources/FocusApp/Views/Components.swift`
(herbruikbare onderdelen).

## Principes

1. **Standaardcomponenten eerst.** `NavigationStack`, `TabView`, `List`/`Form`, toolbars,
   sheets en `confirmationDialog`. Daarmee krijgt de app op iOS 26 vanzelf Liquid Glass in de
   tab- en navigatiebalk. Zet nooit een eigen achtergrond of kleur achter die balken.
2. **Merkpalet met een functie voor elke kleur.** Navy (tekst, donkere vlakken), indigo (acties en
   selectie), mint (gelukt, voortgang, energie) op warm off-white; eigen donkere variant (diep navy).
   Alle rollen staan in `Theme.Colors` (`accent`, `onAccent`, `accentSoft`, `background`, `surface`,
   `fill`, `outline`, `primaryText`, `secondaryText`, `mint`, `mintText`, `mintSoft`, `warning`,
   `critical`); de ruwe merkkleuren (`brandNavy`, `brandIndigo`, `brandMint`, `brandOffWhite`) alleen
   voor logo en illustratie. Betekenis hangt nooit alleen aan kleur: altijd symbool of tekst erbij.
   Hoofdknoppen zijn een massief indigo vlak met witte tekst (`InkButtonStyle`; in donker lichtindigo
   `#8B8AF5` met navy tekst). Contrastwaarden (WCAG AA) staan bij `Theme.Colors`. Alleen systeemrood
   voor fouten en destructieve acties. Kleur spaarzaam: de meeste schermen zijn neutraal (off-white,
   wit, navy) en indigo is de enige kleur die om aandacht vraagt; mint alleen voor goed nieuws.
3. **Liquid Glass alleen op de zwevende laag.** Tab- en navigatiebalken (automatisch op iOS 26),
   tweede knoppen (`.secondaryButtonStyle()` = `.glass`) en de zwevende stopknop van een lopend
   blok (`.glassSurface`). Nooit op kaarten, lijstrijen of andere inhoud.
4. **Systeemtypografie met een afgeronde kop.** Alleen tekststijlen (`.largeTitle` t/m `.caption`),
   zodat Dynamic Type werkt. Titels en grote getallen gebruiken SF Rounded (`Theme.Typography.display`,
   `metric`); lopende tekst blijft SF Pro. Getallen met `.monospacedDigit()`. De grote timer schaalt via `@ScaledMetric`.
5. **SF Symbols, plus het merk.** Outline-variant in de UI (iOS vult tab-iconen zelf). Geen
   emoji of illustraties; het enige eigen beeld is het merk (`BrandMark`, `BrandLogo`) op welkom,
   onboarding en Over Outstudy. Level toont als getal in een
   voortgangsring (`LevelBadge`); er is geen plant meer.
6. **Ruimte.** 8-puntsraster (`Theme.Spacing`), schermmarge 16, kaarthoeken 20 (continuous).
   Geen schaduwen of randen.
7. **Toegankelijkheid.** Tikdoelen minimaal 44 × 44 pt, VoiceOver-labels op iconen zonder tekst,
   gecombineerde elementen voor metrieken en ranglijstregels, Reduce Motion uitgeschakelde
   animaties (`Theme.Motion.animation(reduceMotion:)`, `ProgressRing`).
8. **Haptics spaarzaam.** `Haptics.tap()` bij starten, `success()` bij een afgerond blok of
   aankoop, `warning()` bij stoppen, `selection()` bij een keuze.

## Componenten

| Component | Gebruik |
| --- | --- |
| `ScrollScreen` | Scherm met kaarten op de gegroepeerde achtergrond |
| `Card(title:)` | Vlak met optionele kop |
| `MetricRow([Metric])` | 2 tot 4 getallen naast elkaar, gescheiden door lijnen |
| `PrimaryButtonLabel` + `.primaryButtonStyle()` | Eén hoofdactie per scherm, zwevend onderaan via `.safeAreaInset(edge: .bottom)` |
| `.secondaryButtonStyle()` | Tweede actie (Liquid Glass) |
| `.compactPrimaryButtonStyle()` | Kleine hoofdknop in een kaart |
| `FeatureRow` | Symbool + titel + uitleg (onboarding, uitleg) |
| `NoticeCard` | Melding met één actie, bijv. ontbrekende toestemming |
| `EmptyStateView` | Lege lijst |
| `AvatarView` | Initialen op neutraal vlak (vrienden) |
| `RankRow` | Regel in een ranglijst, in een `List` |
| `SelectableCard` | Grote keuzekaart (onboarding, instellingen): gekozen = indigo rand, zachte vulling en vinkje |
| `StatusPill` | Kleine status met symbool en tekst (`accent`, `positive`, `neutral`) |
| `InfoButton` | (i)-knop met korte extra uitleg; essentiële uitleg staat in de tekst zelf |
| `BrandMark`, `BrandLogo` | Het merk, alleen waar het iets betekent |
| `ProgressRing`, `LevelBadge` | Voortgang |

## Widget en Live Activity

Zie [widget-live-activity.md](widget-live-activity.md). Kort: dezelfde regels buiten de app. Inkt op
systeemachtergrond, `WeekRing` (7 dagsegmenten, `widgetAccentable`) als enige grafisch element, één
startknop, tijden met `.monospacedDigit()`. In het Dynamic Island wit op zwart. Taaknaam alleen als de
gebruiker dat aanzet.

## Tabbladen

Vier tabs, elk een vraag van de student (strategie, sectie 7):

| Tab | Icoon | Vraag | Scherm |
| --- | --- | --- | --- |
| Vandaag | `sun.max` | wat nu? | `HomeView`: weekring, energiechip, volgende blok, ranglijstkaart, zwevende knop *Start studieblok* |
| Plannen | `calendar` | wanneer? | `PlanView`: weekraster (ma t/m zo), tentamens met aftelling, vaste studietijden |
| Voortgang | `chart.bar` | hoe gaat het? | host `ProgressTab` (nu `InsightsView` met levelkaart) |
| Samen | `person.2` | met wie? | host `TogetherTab` (nu `FriendsView`; zonder vriendenserver een lege toestand) |

Alles wat geen bestemming is (Blokkeren, Parkeerlijst, Beloningen, Account, Instellingen, Privacy, Over) zit
achter de **profielknop** rechtsboven (`ProfileButton`, `.profileToolbar()`), in een blad met *Klaar*.
HIG Tab bars: "Use a tab bar to support navigation, not to provide actions." Vaste studietijden staan in Plannen,
dagelijkse limieten en blokkeerlijsten onder Profiel > Blokkeren.

Wisselen van tab vanuit een scherm gaat via `@Environment(\.openTab)`, het profiel openen via
`@Environment(\.openProfile)`.

Glas: alleen de tabbalk, navigatiebalk en de zwevende hoofdknop. Weekraster, tentamenkaarten, weekring en
energiechip zijn inhoud: neutrale vlakken, geen glas.

## Merk en app-icoon

Het merk is de **O van Outstudy als focusring** (310 graden, open rechtsboven) met een **opengeslagen
boek** erin en een **mint focuspunt** in de opening: focus, studeren en ruimte om te beginnen.
Het is op elke grootte herkenbaar als silhouet (ring met stip) en geen standaard hoed, hersenen of lamp.

| Bestand | Gebruik |
| --- | --- |
| `AppIcon-1024.png` | Wit merk op indigo verloop |
| `AppIcon-1024-dark.png` | Lichtindigo ring en off-white boek op navy |
| `AppIcon-1024-tinted.png` | Grijstinten op zwart, iOS kleurt het |
| `docs/brand/logo-*.png` | Merk met woordmerk (licht, donker) en compact |
| `docs/brand/mark-*.png/svg` | Alleen het merk (licht, donker, mono zwart en wit) |

Alles is te genereren met `python3 scripts/make_brand.py`; de geometrie staat ook in
`Sources/FocusApp/Views/BrandMark.swift` (SwiftUI, vector) en moet gelijk blijven.
In de app: `BrandMark(style:)` en `BrandLogo(compact:)`.

## Screenshots

Handmatig gestarte runs van de workflow *Build iOS App* maken screenshots van alle schermen in
licht en donker, met voorbeeldgegevens (alleen in Debug-builds, via `-demoScreen <scherm>`), en
zetten ze op de branch `design-screenshots`.

## Weergave

De app volgt altijd licht/donker van iOS; er is geen eigen weergave-instelling meer (HIG Dark Mode:
"Avoid offering an app-specific appearance setting").
