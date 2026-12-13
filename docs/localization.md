# Talen en vertalingen / Localization

*NL hieronder, [English summary](#english-summary) onderaan.*

## Welke talen

| Code | Taal | Opmerking |
|---|---|---|
| `nl` | Nederlands | brontaal: de Nederlandse tekst in de code is de sleutel |
| `en` | Engels | terugvaltaal (`CFBundleDevelopmentRegion = en`) voor elke taal die de app niet heeft |
| `de` | Duits | |
| `fr` | Frans | |
| `es` | Spaans (Spanje) | |
| `it` | Italiaans | |
| `pt-BR` | Portugees (Brazilië) | `pt` en `pt-PT` vallen ook hierop terug |
| `tr` | Turks | |

**Stand op 12 december 2026 (nagelopen in de catalogus):** `Localizable.xcstrings` bevat 1126 sleutels. 1122 daarvan zijn te
vertalen en hebben een vertaling in alle acht talen; de overige vier (`%lld`, `%@ · %@`, `•` en `%lld/%lld`) zijn bewust niet te
vertalen. `InfoPlist.xcstrings` (de Apple Health-teksten die iOS toont) is ook in alle acht talen. `LocalizationTests` bewaakt dit
in CI. Wat dit **niet** bewijst: dat een moedertaalspreker de vertalingen heeft nagelopen. Dat is niet gebeurd; laat dit
vóór de lancering doen voor de teksten die de meeste gebruikers zien (onboarding, blokkeerscherm, betaalmuur).

Rechts-naar-links (Arabisch, Hebreeuws) volgt later. SwiftUI spiegelt de layout dan zelf; de pseudo-screenshot is de
eerste controle.

## Hoe het werkt

- Alle teksten staan in één String Catalog: `Sources/Shared/Localizable.xcstrings`. Die map wordt in alle
  targets gecompileerd (app, ActivityMonitor, ShieldConfiguration, ShieldAction, OutstudyWidget), dus ook het
  blokkeerscherm, de widget, de Live Activity en meldingen
  zijn vertaald.
- In SwiftUI werkt `Text("Nederlandse tekst")` vanzelf. Overal waar een `String` nodig is (meldingen, foutmeldingen,
  extensies, `navigationTitle`, toegankelijkheidslabels) gebruik je `L("Nederlandse tekst", comment: "waar staat dit")`.
- Meervoud (`1 dag` / `3 dagen`) staat als *plural variation* in de catalogus; schrijf in de code één sleutel met `\(n)`.
- Datums, tijden, weekdagen en getallen komen uit `AppLanguage.locale` (taal van de app + regio van de iPhone), dus
  24-uurs of 12-uurs volgt de iPhone.

### Taal kiezen: twee routes, één instelling

1. **Zoals iPhone** (standaard): de app volgt de taal van iOS.
2. **In de app** (Instellingen > Taal): direct wisselen zonder herstart.
3. **In iOS** (Instellingen > Outstudy > Taal, via de knop in de app): Apple's eigen per-app-taal.

Route 2 en 3 schrijven naar dezelfde `AppleLanguages`-instelling, zodat ze nooit tegen elkaar in werken. De keuze staat
daarnaast in de App Group (`app.language`), zodat de extensies (blokkeerscherm, meldingen die de monitor plant) dezelfde
taal gebruiken.

**Afweging.** Apple raadt route 3 aan; die is altijd consistent, maar de gebruiker moet de app uit en naar
Instellingen. Een eigen keuze in de app is prettiger (studenten delen soms een iPhone in een andere taal), maar extensies
lezen die keuze niet automatisch. Daarom leest `L()` de App Group en kiest het juiste `.lproj`. Nadeel: teksten die iOS
zelf toont (de appkiezer van Schermtijd, systeemmeldingen over toestemming) blijven in de iPhone-taal. Dat is acceptabel en
staat in de voettekst bij de taalkeuze.

De zinnen voor Siri en Opdrachten ("Herhaal laatste blok in Outstudy") staan apart in
`Sources/FocusApp/Shortcuts/<taal>.lproj/AppShortcuts.strings` (Apple vereist daar `${applicationName}`; een
catalogus kan pas vanaf iOS 17).

## Teksten toevoegen of wijzigen

1. Schrijf de Nederlandse tekst in de code (`Text("…")` of `L("…", comment: "…")`).
2. Start CI: `gh workflow run ios-build.yml --ref <branch>`. De job **l10n-sync** bouwt de app, haalt alle sleutels eruit
   (`xcstringstool sync`) en zet de bijgewerkte catalogus op branch `l10n-sync-<branch>`.
3. Neem die catalogus over en vul de nieuwe regels in voor alle 7 talen (Xcode toont ze als *New*).
4. De tests (`LocalizationTests`) falen zolang een tekst in een taal ontbreekt, plaatshouders (`%lld`, `%@`) niet kloppen,
   een korte knop/tab te lang wordt, of er een zichtbare tekst zonder `L()` in de code staat. Geen zichtbare tekst
   (bijvoorbeeld een id)? Zet `// l10n-ok` achter de regel.

Screenshots: de screenshots-job (alleen bij een handmatige start van `ios-build.yml`) maakt sets in `nl`, `nl` donker, `en`, `de` en
een **pseudo-taal** (Engels met elke tekst dubbel, `-NSDoubleLocalizedStrings YES`) om afgekapte teksten te vinden. **Frans, Spaans,
Italiaans, Portugees (Brazilië) en Turks hebben geen eigen screenshotset**; voeg die toe aan de `for lang in …`-regel in de workflow
vóór je ze in ASC gebruikt. Zie [app-store-screenshots.md](app-store-screenshots.md).

Let op bij de taalkeuze in de screenshots: de workflow zet iOS op Nederlands en kiest de app-taal met `-appLanguage`. Zo test je ook dat
de keuze in de app voorrang krijgt, maar systeemteksten (bijvoorbeeld een toestemmingsvraag) blijven dan Nederlands.

## Woordenlijst

Informeel in elke taal (je/du/tu/tú/você/sen). Schermtijd-termen volgen Apple's officiële benaming per taal.

| NL | EN | DE | FR | ES | IT | PT-BR | TR |
|---|---|---|---|---|---|---|---|
| studieblok | study block | Lernblock | bloc d'étude | bloque de estudio | blocco di studio | bloco de estudo | çalışma bloğu |
| parkeerlijst | parking list | Parkliste | pense-bête | para después | parcheggio pensieri | para depois | sonra bakılacaklar |
| blokkeerscherm | block screen | Sperrseite | écran de blocage | pantalla de bloqueo | schermata di blocco app | tela de bloqueio | engel ekranı |
| streak | streak | Serie | série | racha | serie | sequência | seri |
| pauzetegoed | break credit | Pausenguthaben | crédit de pause | saldo de descanso | credito pausa | saldo de pausa | mola hakkı |
| strikte modus | strict mode | Strenger Modus | mode strict | modo estricto | modalità rigorosa | modo rigoroso | katı mod |
| Schermtijd | Screen Time | Bildschirmzeit | Temps d'écran | Tiempo de uso | Tempo di utilizzo | Tempo de Uso | Ekran Süresi |
| munten | coins | Münzen | pièces | monedas | monete | moedas | jeton |

Let op: in het Duits is *Sperrbildschirm* het vergrendelscherm van de iPhone; het blokkeerscherm van de app heet
*Sperrseite*. In het Italiaans is *schermata di blocco* ook het vergrendelscherm, daarom *schermata di blocco app*.

## App Store-teksten / App Store metadata

Naam, ondertitel, promotietekst, beschrijving en leeftijdsclassificatie staan op **één plek**: [app-store-metadata.md](app-store-metadata.md).
Houd ze daar bij, niet hier, zodat de talen niet uiteenlopen. Niets daarvan is door deze documentatie in App Store Connect ingevuld.
Bij een nieuwe taal: voeg hem toe aan `CFBundleLocalizations` in `project.yml`, aan de catalogus, aan
`Sources/FocusApp/Shortcuts/<taal>.lproj/AppShortcuts.strings`, aan `InfoPlist.xcstrings`, aan de screenshots-job en aan ASC (inclusief
de weergavenaam en beschrijving van de abonnementen, zie [plus.md](plus.md)).

## English summary

The app ships in Dutch (source), English (fallback), German, French, Spanish, Italian, Brazilian Portuguese and Turkish.
All strings live in `Sources/Shared/Localizable.xcstrings`, compiled into the app and its three extensions. Use
`Text("…")` in SwiftUI and `L("…", comment:)` everywhere a `String` is needed. Users pick a language in Settings or in
iOS' per-app language page; both write `AppleLanguages`, and the choice is mirrored to the App Group so the shield and
notifications match. Run CI's `l10n-sync` job to extract new keys, then translate them; `LocalizationTests` fails on
missing translations, placeholder mismatches, overly long short labels and hard-coded UI strings.
