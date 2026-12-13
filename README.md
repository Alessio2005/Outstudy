# Outstudy (iOS)

Outstudy helpt studenten om tijdens zelfstandig studeren minder afgeleid te worden door hun telefoon. Je plant een
telefoonvrij studieblok met één concrete taak; Outstudy zet de apps die jou afleiden op slot met Apple's Schermtijd en
beloont je als je het blok afmaakt.

## De app in vier tabs

Elke tab beantwoordt één vraag. Bovenaan *Vandaag* staat één kaart met je volgende stap (toestemming geven, apps kiezen,
je eerste blok of het vorige blok herhalen); onderaan zweeft de knop *Start studieblok*.

| Tab | Vraag | Wat staat er |
| --- | --- | --- |
| **Vandaag** | Wat nu? | Volgende stap, weekring, energie, volgend vast blok, tentamen, ranglijst |
| **Plannen** | Wanneer? | Weekraster, tentamens met aftelling, vaste studietijden |
| **Voortgang** | Hoe gaat het? | Seizoen, weekritme, level, prestaties; *Inzicht* met grafieken en geschiedenis |
| **Samen** | Met wie? | Studiegroepjes, vrienden en ranglijst (met account) |

Alles wat geen bestemming is zit achter de profielknop rechtsboven: *Blokkeren* (welke apps op slot gaan),
*Parkeerlijst*, *Energie*, *Account*, *Instellingen*, *Privacy en je gegevens* en *Over Outstudy*.

Gemaakt door Alessio, Isabelle en Ties (Saxion Deventer, Design Challenge). Gebouwd met Swift en SwiftUI op Windows en
gecompileerd door GitHub Actions op macOS: er is geen Mac nodig.

## Functies

**Studeren**
- **Studieblok** met één taak en optioneel een vak: vrij (15 tot 180 minuten) of Pomodoro (focus, pauze en rondes instelbaar)
- **Echte blokkade** via Apple's Schermtijd (Family Controls, ManagedSettings, DeviceActivity). De blokkade loopt door als
  Outstudy dicht is en gaat in Pomodoro-pauzes vanzelf open en dicht
- **Blokkeerlijsten**: kies apps, categorieën en websites met Apple's appkiezer
- **Eigen blokkeerscherm** met de resterende tijd. Elke tik op het blokkeerscherm telt als poging
- **Parkeerlijst** voor gedachten tijdens je blok
- **Pauzetegoed** (5 of 10 minuten apps vrij) en **strikte modus** (30 seconden wachten en een zin overtypen om te stoppen,
  geen pauzetegoed, geblokkeerde apps niet te verwijderen)
- **Vaste studietijden** die vanzelf starten op gekozen dagen en tijden (minstens 15 minuten), ook als de app dicht is.
  Na afloop krijg je je beloning zodra je de app opent
- **Dagelijkse limieten**: na de limiet blokkeert iOS de gekozen apps tot middernacht
- **Noodknop** in Instellingen die alle limieten en vaste tijden uitzet
- Bellen en berichten van iOS blijven altijd werken

**Motivatie en inzicht**
- Seizoenen die meelopen met je onderwijsperiode, een weekdoel, XP en levels en prestaties. Rustdagen tellen mee en je level daalt nooit
- Bonus-XP als je tijdens een blok geen geblokkeerde app probeerde te openen
- Inzicht: minuten per dag (grafiek), per vak, pogingen en geschiedenis
- Meldingen bij pauze, volgende ronde en einde van je blok

**Samen studeren (optioneel, met account)**
- Studiegroepjes met een gezamenlijk weekdoel, vrienden en een ranglijst. Een account is nodig vanaf 16 jaar en alleen voor
  deze onderdelen; de rest van de app werkt zonder
- Je deelt alleen wat je zelf aanzet (focusminuten, XP, streak); delen staat standaard uit
- Draait op Supabase (Frankfurt) met Row Level Security, zie [docs/architectuur-besluit.md](docs/architectuur-besluit.md) en
  [docs/samen-ontwerp.md](docs/samen-ontwerp.md)

**Energie (Apple Health, optioneel)**
- Leest alleen slaap en stappen, alleen-lezen en pas nadat je dat toestaat; Outstudy bewaart die gegevens niet en geeft er geen XP voor

**Outstudy Plus (abonnement)**
- Blokkeren, Pomodoro, strikte modus, vaste tijden, vrienden, Samen en energie blijven gratis. Plus voegt tentamenmodus, doelen per vak,
  persoonlijke inzichten, trends en volledige geschiedenis toe, zie [docs/plus.md](docs/plus.md). Prijzen komen uit de App Store, niet uit de code

**Widget, Live Activity en Siri**
- Weekring-widget, Live Activity en Dynamic Island met de lopende timer, en een Opdracht "Herhaal laatste blok", zie
  [docs/widget-live-activity.md](docs/widget-live-activity.md)

**Privacy en je gegevens**
- Zonder account blijft alles op de telefoon. Met account staan alleen je gebruikersnaam en de cijfers die je deelt op de server
- Geen analytics van derden of advertenties
- Een studieblok start alleen als iOS echt kan blokkeren (Schermtijd-toestemming en een gevulde blokkeerlijst).
  Wordt de toestemming tijdens een blok ingetrokken, dan levert dat blok geen beloning op
- Je taak staat standaard niet in meldingen en op het blokkeerscherm (aan te zetten onder *Instellingen > Privacy*)
- Export van al je gegevens als JSON, alleen op verzoek; het tijdelijke bestand wordt daarna weer verwijderd
- *Alle gegevens wissen* verwijdert bestanden, regels, blokkades, geplande en getoonde meldingen en exports, en meldt
  het als er iets is blijven staan
- Scherm *Profiel > Privacy en je gegevens* legt uit wat er wordt bewaard, waar, en hoe back-ups werken
- Invoerlimieten: naam 30, taak 150, vak 60, notitie 500 en lijstnaam 40 tekens

**Overig**: onboarding in 12 stappen (de meeste vragen zijn optioneel; geen account, betaalmuur of Apple Health vóór je eerste blok), licht/donker/systeem, naam voor de begroeting, credits en 8 talen (Nederlands, Engels, Duits, Frans,
Spaans, Italiaans, Portugees (Brazilië) en Turks; zie [docs/localization.md](docs/localization.md)).

## Structuur

```
project.yml                          XcodeGen-configuratie (maakt Focus.xcodeproj); iOS 16.0 of nieuwer, alleen iPhone, versie 1.0.0
Sources/FocusApp/                    De app: Domain (beloningen, planning, volgende stap, onboarding, lokale funnel), Store (opslag, Schermtijd),
                                     Views (schermen), Social (account, vrienden, Samen), Plus (abonnement, tentamens, betaalmuur),
                                     Health (energie), Intents (Siri), Shortcuts (Siri-zinnen per taal), Assets
Sources/OutstudyWidget/              Widget en Live Activity
Sources/WidgetShared/                Gedeeld tussen app en widget
Sources/ActivityMonitor/             Extensie die op de achtergrond blokkeert en vrijgeeft (DeviceActivityMonitor)
Sources/ShieldConfiguration/         Extensie voor het uiterlijk van het blokkeerscherm
Sources/ShieldAction/                Extensie die pogingen op het blokkeerscherm telt
Sources/Shared/                      Code die app en extensies delen: String Catalog (Localizable.xcstrings) en PrivacyInfo.xcprivacy
StoreKit/Outstudy.storekit           Lokale StoreKit-configuratie voor Plus (alleen om te testen in Xcode)
supabase/                            Database-migraties, filters, tests en Edge Functions voor de online functies
Tests/FocusTests/                    Unit-tests (onboarding, planning, volgende stap, beloningen, Plus, energie, Samen, vrienden, inloggen,
                                     vertalingen, widget, privacyteksten en deze documentatie)
docs/                                Documentatie, zie "Documentatie" hieronder
scripts/                             Hulpscripts (vertalingen, merk, apparaat registreren, controles)
.github/workflows/ios-build.yml      Simulator-build, controle van privacy manifests en unit-tests; met de hand ook screenshots en vertaalsynchronisatie
.github/workflows/ios-iphone.yml     Ondertekende build voor je iPhone of upload naar TestFlight
.github/workflows/beveiligingsscan.yml, supabase-security.yml, supabase-backup.yml   Beveiligingsscan, backendtests en nachtelijke back-up
```

App en extensies delen gegevens via App Group `group.nl.focusapp.focus`. Bundle-ID's: `nl.focusapp.focus` en
`nl.focusapp.focus.ActivityMonitor`, `.ShieldConfiguration`, `.ShieldAction` en `.OutstudyWidget`.

## Bouwen en testen

Push naar `main`, open een pull request of start de workflow handmatig onder **Actions > Build iOS App > Run workflow**.
De workflow genereert het Xcode-project met XcodeGen, bouwt een simulator-build zonder signing, controleert dat de app en
alle drie de extensies een geldige privacy manifest bevatten, draait de unit-tests in een iPhone-simulator en zet
`Focus.app` klaar als artifact **Focus-iOS-Build**. Bij een handmatige start maakt de workflow ook screenshots
(NL licht en donker, EN, DE en een pseudo-taal; zie [docs/app-store-screenshots.md](docs/app-store-screenshots.md)) en synchroniseert hij de
vertaalcatalogus ([docs/localization.md](docs/localization.md)). Er is geen Mac nodig, maar ook geen lokale testrun: de
GitHub Actions-uitkomst is de eerste controle.

## Op je iPhone en in TestFlight

Zie [IPHONE.md](IPHONE.md). De workflow **iPhone-build (ondertekend)** maakt met een App Store Connect API-sleutel
(automatische cloud signing) een ontwikkel-build voor geregistreerde iPhones of uploadt een build naar TestFlight. Daarvoor
zijn het Apple Developer Program en het Family Controls-entitlement (Development en Distribution) nodig, voor alle vier
de bundle-ID's.

## Privacy

- Zonder account blijft alles op de telefoon en stuurt Outstudy niets naar internet. Met een account (optioneel, vanaf 16 jaar,
  alleen voor vrienden, ranglijst en Samen) staan de gegevens uit [docs/privacy.md](docs/privacy.md) in Supabase (Frankfurt).
- De Release-build bevat de Supabase-URL en publishable key (`project.yml`), dus de accountfuncties zijn in een Release-build zichtbaar.
  Daarom is *Data Not Collected* **niet** meer juist: App Store Connect hoort *Yes* te hebben met vier typen (User ID, Contacts,
  Product Interaction, Other User Content). Zie [docs/app-store-privacy.md](docs/app-store-privacy.md) en
  [docs/privacy/app-privacy-labels.md](docs/privacy/app-privacy-labels.md).
- Lokale meting (*Profiel > Privacy > Eerste stappen*): activatie en terugkeer, alleen op het toestel, nooit automatisch verstuurd.
  Er is **nog geen** meting van de betaalmuur of aankopen; zie [docs/plus.md](docs/plus.md#meting-wat-er-wel-en-niet-is).
- In de app: *Profiel > Privacy en je gegevens*. Privacyverklaring: [docs/privacy.md](docs/privacy.md) (NL en EN). Overzicht van het
  privacywerk: [docs/privacy/](docs/privacy/README.md).

## Documentatie

| Document | Waarvoor |
| --- | --- |
| [docs/release-checklist.md](docs/release-checklist.md) | Wat er vóór indienen moet kloppen, met de handmatige stappen voor Alessio apart |
| [docs/app-store-metadata.md](docs/app-store-metadata.md) | Naam, ondertitel, beschrijving, trefwoorden, leeftijdsclassificatie en positionering |
| [docs/app-store-screenshots.md](docs/app-store-screenshots.md) | Volgorde van het App Store-verhaal en hoe je de screenshots maakt |
| [docs/app-store-privacy.md](docs/app-store-privacy.md) | Wat je invult bij App Privacy |
| [docs/plus.md](docs/plus.md) | Outstudy Plus: gratis tegenover Plus, betaalmuur, producten, meting |
| [docs/localization.md](docs/localization.md) | Acht talen, String Catalog, vertaalwerkwijze |
| [docs/architectuur-besluit.md](docs/architectuur-besluit.md), [docs/supabase-backend.md](docs/supabase-backend.md), [docs/supabase-contract.md](docs/supabase-contract.md) | Backend op Supabase |
| [docs/review-notes.md](docs/review-notes.md) | Notities en demo-account voor App Review |
| [docs/docs-audit.md](docs/docs-audit.md) | Controle van deze documentatie tegen de code (12 december 2026) |

## Wat (nog) niet kan

- Echt blokkeren werkt niet in de simulator; daarvoor is een ondertekende build op een iPhone nodig.
- iOS laat apps Niet storen niet automatisch aanzetten (de Android-versie kan dat wel). Gebruik een iOS-focusmodus.
- Schermtijd per app tonen in de app vereist een apart DeviceActivityReport-rapport; dat zit er nog niet in.
- Losse studieblokken uit je geschiedenis verwijderen kan nog niet; alles wissen wel.
- Kopen, herstellen en een verlopen proefperiode van Plus zijn niet in CI te testen (`SKTestSession` werkt niet op GitHub-simulators):
  dat gaat handmatig in Xcode (StoreKit-configuratie) en TestFlight (Sandbox).
- De repository bewijst niet wat er in App Store Connect staat (producten, prijzen, metadata, labels). Zie de release-checklist.

## Licentie

Copyright © 2026 Alessio, Isabelle en Ties. Alle rechten voorbehouden; zie [LICENSE](LICENSE). Je mag de code bekijken,
maar niet hergebruiken of verspreiden zonder toestemming. Ideeën zijn opgedaan bij de open-source apps Rewire en Reef;
er is geen code uit die apps overgenomen.
