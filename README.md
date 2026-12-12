# Outstudy (iOS)

Outstudy helpt studenten om tijdens zelfstandig studeren minder afgeleid te worden door hun telefoon. Je plant een
telefoonvrij studieblok met één concrete taak; Outstudy zet de apps die jou afleiden op slot met Apple's Schermtijd en
beloont je als je het blok afmaakt.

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
- XP en levels, een ranglijst met vrienden, streaks met streak-freezes, munten, 14 prestaties en kleurthema's in de winkel
- Bonus-XP als je tijdens een blok geen geblokkeerde app probeerde te openen
- Inzicht: minuten per dag (grafiek), per vak, pogingen en geschiedenis
- Meldingen bij pauze, volgende ronde en einde van je blok

**Privacy en je gegevens**
- Geen account, geen server, geen analytics of advertenties: alles blijft op de telefoon
- Een studieblok start alleen als iOS echt kan blokkeren (Schermtijd-toestemming en een gevulde blokkeerlijst).
  Wordt de toestemming tijdens een blok ingetrokken, dan levert dat blok geen beloning op
- Je taak staat standaard niet in meldingen en op het blokkeerscherm (aan te zetten onder *Instellingen > Privacy*)
- Export van al je gegevens als JSON, alleen op verzoek; het tijdelijke bestand wordt daarna weer verwijderd
- *Alle gegevens wissen* verwijdert bestanden, regels, blokkades, geplande en getoonde meldingen en exports, en meldt
  het als er iets is blijven staan
- Scherm *Meer > Privacy en je gegevens* legt uit wat er wordt bewaard, waar, en hoe back-ups werken
- Invoerlimieten: naam 30, taak 150, vak 60, notitie 500 en lijstnaam 40 tekens

**Overig**: onboarding, licht/donker/systeem, naam voor de begroeting, credits.

## Structuur

```
project.yml                          XcodeGen-configuratie (maakt Focus.xcodeproj)
Sources/FocusApp/                    De app: Domain (beloningen), Store (opslag, Schermtijd), Views (schermen), Assets
Sources/ActivityMonitor/             Extensie die op de achtergrond blokkeert en vrijgeeft (DeviceActivityMonitor)
Sources/ShieldConfiguration/         Extensie voor het uiterlijk van het blokkeerscherm
Sources/ShieldAction/                Extensie die pogingen op het blokkeerscherm telt
Sources/Shared/                      Code die app en extensies delen, plus het lege PrivacyInfo.xcprivacy voor de extensies en widget (de app heeft een eigen in Sources/FocusApp)
Tests/FocusTests/                    Unit-tests (invoerlimieten, tijdvakken, privacyteksten, wissen, beloningen)
docs/privacy.md                      Privacyverklaring (Nederlands en Engels)
docs/app-store-privacy.md            Wat je invult bij App Privacy in App Store Connect
.github/workflows/ios-build.yml      Simulator-build, controle privacy manifests en unit-tests
.github/workflows/ios-iphone.yml     Ondertekende build voor je iPhone of upload naar TestFlight
scripts/register_device.rb           Registreert een iPhone (UDID) in je Apple Developer-account
```

App en extensies delen gegevens via App Group `group.nl.focusapp.focus`. Bundle-ID's: `nl.focusapp.focus` en
`nl.focusapp.focus.ActivityMonitor`, `.ShieldConfiguration` en `.ShieldAction`.

## Bouwen en testen

Push naar `main`, open een pull request of start de workflow handmatig onder **Actions > Build iOS App > Run workflow**.
De workflow genereert het Xcode-project met XcodeGen, bouwt een simulator-build zonder signing, controleert dat de app en
alle drie de extensies een geldige privacy manifest bevatten, draait de unit-tests in een iPhone-simulator en zet
`Focus.app` klaar als artifact **Focus-iOS-Build**.

## Op je iPhone en in TestFlight

Zie [IPHONE.md](IPHONE.md). De workflow **iPhone-build (ondertekend)** maakt met een App Store Connect API-sleutel
(automatische cloud signing) een ontwikkel-build voor geregistreerde iPhones of uploadt een build naar TestFlight. Daarvoor
zijn het Apple Developer Program en het Family Controls-entitlement (Development en Distribution) nodig, voor alle vier
de bundle-ID's.

## Privacy

Zie [docs/privacy.md](docs/privacy.md) en in de app *Meer > Privacy en je gegevens*. Voor App Store Connect:
[docs/app-store-privacy.md](docs/app-store-privacy.md) (Outstudy verzamelt geen gegevens: *Data Not Collected*).

## Wat (nog) niet kan

- Echt blokkeren werkt niet in de simulator; daarvoor is een ondertekende build op een iPhone nodig.
- iOS laat apps Niet storen niet automatisch aanzetten (de Android-versie kan dat wel). Gebruik een iOS-focusmodus.
- Schermtijd per app tonen in de app vereist een apart DeviceActivityReport-rapport; dat zit er nog niet in.
- Losse studieblokken uit je geschiedenis verwijderen kan nog niet; alles wissen wel.

## Licentie

Copyright © 2026 Alessio, Isabelle en Ties. Alle rechten voorbehouden; zie [LICENSE](LICENSE). Je mag de code bekijken,
maar niet hergebruiken of verspreiden zonder toestemming. Ideeën zijn opgedaan bij de open-source apps Rewire en Reef;
er is geen code uit die apps overgenomen.
