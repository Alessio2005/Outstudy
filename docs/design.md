# Design van Outstudy

Outstudy moet aanvoelen als een app van Apple zelf: rustig, duidelijk en zonder versiering.
Dit document beschrijft de regels. De code staat in `Sources/FocusApp/Views/Theme.swift`
(kleuren, ruimte, typografie, haptics) en `Sources/FocusApp/Views/Components.swift`
(herbruikbare onderdelen).

## Principes

1. **Standaardcomponenten eerst.** `NavigationStack`, `TabView`, `List`/`Form`, toolbars,
   sheets en `confirmationDialog`. Daarmee krijgt de app op iOS 26 vanzelf Liquid Glass in de
   tab- en navigatiebalk. Zet nooit een eigen achtergrond of kleur achter die balken.
2. **Monochroom: zwart, wit, donkergrijs en glas.** Geen groen of andere merkkleur. De accentkleur
   is inkt (`AccentColor`: #1C1C1E in licht, #F2F2F7 in donker; 17:1 en 18,6:1 contrast). Vlakken
   zijn systeemkleuren: lichtgrijs/wit in licht, zwart/donkergrijs (#1C1C1E) in donker. Gelukt en
   waarschuwing zijn ook monochroom en hebben altijd een symbool. Alleen systeemrood voor fouten
   en destructieve acties. Hoofdknoppen zijn een massief inktvlak met omgekeerde tekst
   (`InkButtonStyle`); schakelaars zijn inkt (licht) of #636366 (donker) via `.monochromeToggles()`.
   Bevestigknoppen in een toolbar krijgen `.confirmationTint()` (iOS 26 zet er wit op).
   Gekochte "thema's" zijn grijstinten: Grafiet, Antraciet, Staal, Zilver.
3. **Liquid Glass alleen op de zwevende laag.** Tab- en navigatiebalken (automatisch op iOS 26),
   tweede knoppen (`.secondaryButtonStyle()` = `.glass`) en de zwevende stopknop van een lopend
   blok (`.glassSurface`). Nooit op kaarten, lijstrijen of andere inhoud.
4. **Systeemtypografie.** Alleen tekststijlen (`.largeTitle` t/m `.caption`), zodat Dynamic Type
   werkt. Getallen met `.monospacedDigit()`. De grote timer schaalt via `@ScaledMetric`.
5. **SF Symbols, geen plaatjes.** Outline-variant in de UI (iOS vult tab-iconen zelf). Geen
   emoji, illustraties of logo's in schermen. Level toont als getal in een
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

## App-icoon

Een witte voortgangsring (driekwart vol) op donkergrijs naar zwart, hetzelfde beeld als de timer in de app.
Met aparte varianten voor dark mode en tinted icons (iOS 18 en later). Opnieuw te genereren met
`scripts/make_app_icon.py`.

## Screenshots

Handmatig gestarte runs van de workflow *Build iOS App* maken screenshots van alle schermen in
licht en donker, met voorbeeldgegevens (alleen in Debug-builds, via `-demoScreen <scherm>`), en
zetten ze op de branch `design-screenshots`.

## Weergave

De app volgt altijd licht/donker van iOS; er is geen eigen weergave-instelling meer (HIG Dark Mode:
"Avoid offering an app-specific appearance setting").
