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

Screenshots: de screenshots-job maakt sets in `nl`, `nl` donker, `en`, `de` en een **pseudo-taal** (Engels met elke tekst
dubbel, `-NSDoubleLocalizedStrings YES`) om afgekapte teksten te vinden.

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

Voorstellen, nog **niet** ingevuld in App Store Connect (alleen na akkoord van Alessio). De naam is `Outstudy` (gekozen 6 december 2026, voorheen FocusBlok); in App Store Connect bijvoorbeeld
`Outstudy: Focus vs Friends` (max. 30 tekens). Ondertitel max. 30 tekens, trefwoorden max. 100 tekens, geen
merknamen van anderen.

| Taal | Ondertitel | Trefwoorden |
|---|---|---|
| nl | Studeer meer dan je vrienden | studeren,focus,pomodoro,blokkeren,schermtijd,concentratie,huiswerk,tentamen,timer,afleiding |
| en | Focus more than your friends | study,focus,pomodoro,app blocker,screen time,concentration,homework,exam,timer,distraction |
| de | Lern mehr als deine Freunde | lernen,fokus,pomodoro,apps sperren,bildschirmzeit,konzentration,hausaufgaben,prüfung,timer |
| fr | Révise plus que tes amis | réviser,focus,pomodoro,bloquer apps,temps d'écran,concentration,devoirs,examen,minuteur |
| es | Estudia más que tus amigos | estudiar,concentración,pomodoro,bloquear apps,tiempo de uso,deberes,examen,temporizador |
| it | Studia più dei tuoi amici | studiare,focus,pomodoro,bloccare app,tempo di utilizzo,concentrazione,compiti,esame,timer |
| pt-BR | Estude mais que seus amigos | estudar,foco,pomodoro,bloquear apps,tempo de uso,concentração,lição,prova,timer,distração |
| tr | Arkadaşlarından çok çalış | ders,odak,pomodoro,uygulama engelle,ekran süresi,konsantrasyon,ödev,sınav,zamanlayıcı |

Beschrijving (begin, per taal aan te vullen vanuit de Nederlandse tekst in [app-store-compliance.md](app-store-compliance.md#m-1-teksten)):

- **nl** Plan een studieblok met één concrete taak. Outstudy zet afleidende apps op slot tot het blok klaar is.
- **en** Plan a study block with one clear task. Outstudy locks distracting apps until the block is done.
- **de** Plane einen Lernblock mit einer klaren Aufgabe. Outstudy sperrt ablenkende Apps, bis der Block geschafft ist.
- **fr** Planifie un bloc d'étude avec une tâche précise. Outstudy verrouille les apps qui te distraient jusqu'à la fin.
- **es** Planifica un bloque de estudio con una tarea concreta. Outstudy bloquea las apps que te distraen hasta que acabe.
- **it** Pianifica un blocco di studio con un compito preciso. Outstudy blocca le app che ti distraggono fino alla fine.
- **pt-BR** Planeje um bloco de estudo com uma tarefa clara. O Outstudy bloqueia apps que distraem até o bloco terminar.
- **tr** Tek ve net bir görevle bir çalışma bloğu planla. Outstudy, blok bitene kadar dikkat dağıtan uygulamaları kilitler.

## English summary

The app ships in Dutch (source), English (fallback), German, French, Spanish, Italian, Brazilian Portuguese and Turkish.
All strings live in `Sources/Shared/Localizable.xcstrings`, compiled into the app and its three extensions. Use
`Text("…")` in SwiftUI and `L("…", comment:)` everywhere a `String` is needed. Users pick a language in Settings or in
iOS' per-app language page; both write `AppleLanguages`, and the choice is mirrored to the App Group so the shield and
notifications match. Run CI's `l10n-sync` job to extract new keys, then translate them; `LocalizationTests` fails on
missing translations, placeholder mismatches, overly long short labels and hard-coded UI strings.
