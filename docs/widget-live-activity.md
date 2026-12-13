# Widget en Live Activity

Functies 4 en 5 uit het strategiedocument (fase 2, retentie): de timer is altijd zichtbaar en de
widget geeft een aanleiding om te starten.

## Wat er is

| Onderdeel | Waar | Inhoud |
|---|---|---|
| **Live Activity** | toegangsscherm, StandBy, banner | fase (Focus/Pauze/Apps even vrij), aftellende klok, ronde, eindtijd, voortgangsbalk, taak (alleen als taaknamen tonen aan staat), "2 keer teruggegaan naar je taak" |
| **Dynamic Island** | compact | links het symbool van de fase, rechts de klok: één geheel |
| | minimaal | symbool van de fase |
| | uitgeklapt | fase en klok rond de camera, eronder voortgang, ronde/taak en terugkeer-teller |
| **Widget "Studieweek"** | klein | weekring, uren deze week, "4 van 7 dagen", knop **Herhaal** |
| | middel | grote weekring met 4/7, uren, knop **Herhaal 4 × 25 min** |
| | toegangsscherm | rond (ring + uren), rechthoek (uren + dagen), één regel |
| | tijdens een blok | aftellende klok, eindtijd en voortgang in plaats van de ring |
| **Opdracht** | Siri, Spotlight, Actieknop, Opdrachten | "Herhaal laatste blok in Outstudy" |

## Hoe het werkt

- **Gedeelde gegevens.** De app zet na elk blok, bij starten, pauzetegoed en bij openen een kleine
  `WidgetSnapshot` in de App Group (`WidgetBridge`): minuten per dag van deze week, duur van het
  laatste blok en begin/einde van een lopend blok. Geen taaknamen, geen app-keuzes. De widget leest
  alleen dat; de week begint vanzelf opnieuw op de eerste dag van de week.
- **Weekring.** Zeven segmenten, één per dag: gevuld = gestudeerd. Er is nog geen weekdoel in de app;
  zodra dat er is, vul je het in bij `AppStore.publishWidgets()` (`goalMinutes`) en wordt de ring een
  doorlopende ring naar het doel.
- **Startknop.** iOS 17+: `Button(intent: RepeatLastBlockIntent())`. De opdracht opent de app
  (`openAppWhenRun`) en zet een verzoek klaar; de app start het blok met dezelfde taak, duur, rondes,
  blokkeerlijst en strikte modus. Zo werkt het ongeacht in welk proces iOS de opdracht draait, en
  alleen de app mag apps blokkeren en een Live Activity starten. iOS 16: een link `focusblok://repeat`.
  Zonder eerder blok opent de knop Vandaag.
- **Live Activity bijwerken.** Alleen de app kan dat (geen pushserver). Bijgewerkt bij starten, bij
  elke keer dat de app opent, bij een fasewissel of poging terwijl de app open is, en bij pauzetegoed.
  De klok telt zelf af (`Text(timerInterval:)`). Is een Pomodoro-fase voorbij terwijl de app dicht is,
  dan wordt de activiteit *verouderd* (`staleDate`) en toont hij het hele blok tot de eindtijd, die
  altijd klopt. De terugkeer-teller loopt dus pas bij met de volgende keer dat de app opent; het
  blokkeerscherm (een extensie) kan de Live Activity niet bijwerken.
- **Einde.** Na het blok blijft een samenvatting 15 minuten staan (HIG: korte, evenredige
  verdwijntijd), daarna verdwijnt hij. Gestopt of gewist: direct weg.
- **Uitzetten.** In het lopende blok staat de schakelaar *Toon op toegangsscherm* (HIG: makkelijk uit
  te zetten in de app). In iOS-Instellingen kan het ook.

## Ontwerp (Apple HIG, monochroom)

- Alleen systeemtekststijlen (Dynamic Type), `.monospacedDigit()` voor tijden, SF Symbols.
- Inkt op systeemachtergrond; in het Dynamic Island wit op zwart met witte keyline. Geen kleur; de
  ring is `widgetAccentable`, zodat hij in de getinte en heldere weergave de accentkleur krijgt.
- Startknop: massief inktvlak in kleur, omlijnd in getinte/heldere weergave (daar wordt alles één kleur).
- Achtergrond via `containerBackground` (iOS 17+), zodat iOS hem kan weghalen in StandBy.
- Privacy: taak en vak alleen als *taaknamen tonen* aan staat (Profiel > Privacy); anders "Studieblok".
  Het toegangsscherm is voor anderen zichtbaar (HIG: geen gevoelige informatie).
- Taal: alle teksten via `L()`, dus de widget volgt ook de taalkeuze in de app (8 talen).

## Techniek

- Target `OutstudyWidget` (`nl.focusapp.focus.OutstudyWidget`), alleen de App Group, geen Family
  Controls. `scripts/check_project_entitlements.py` controleert dat.
- Gedeelde code: `Sources/WidgetShared` (app + widget). Weergaven: `Sources/OutstudyWidget/Views` (ook
  in de app voor de Debug-screenshot `-demoScreen widgets`).
- App: `NSSupportsLiveActivities = YES`.
- TestFlight: de workflow `ios-iphone.yml` gebruikt `-allowProvisioningUpdates` met de App Store
  Connect-sleutel; die registreert de nieuwe bundle-ID met de App Group automatisch. Gaat dat mis,
  maak de ID dan handmatig aan in het Developer-portaal (Identifiers > +, App Group
  `group.nl.focusapp.focus` aanvinken).
