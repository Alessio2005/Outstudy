# App Store-screenshots: verhaal, volgorde en maken

*12 december 2026. Gebaseerd op de screenshots die CI van `main` maakt (branch `design-screenshots`, build van 11 december) en op de code. Er is niets
geüpload of in App Store Connect (ASC) gewijzigd. 👤 = Alessio.*

## Het verhaal in één zin

Eén taak, je eigen afleidende apps echt op slot, rustig verder studeren, zien dat het werkt. Dezelfde belofte als in
[app-store-metadata.md](app-store-metadata.md) §0. Eén boodschap per screenshot, in de eerste twee seconden te lezen; de eerste drie beelden
beslissen de conversie omdat die in de zoekresultaten zichtbaar zijn.

## Voorgestelde volgorde

Pas de volgorde aan op de build die je indient. Gebruik alleen schermen die in die build bestaan (richtlijn 2.3.3).

| # | Boodschap (bijschrift NL / EN) | Scherm | Kan CI dit maken? |
|---|---|---|---|
| 1 | **Kies één taak en start.** / *Pick one task and start.* | Nieuw studieblok: taak, duur (Vrij of Pomodoro), blokkeerlijst, knop *Start studieblok* (`start`) | Ja, `start`. Het demo-scherm toont nu *Nog niets gekozen* bij de blokkeerlijst; zie "Wat nog beter kan" |
| 2 | **Je afleidende apps zijn echt op slot.** / *Your distracting apps are really locked.* | Het Outstudy-blokkeerscherm met resterende tijd, of een geblokkeerde app die niet opent | **Nee.** Schermtijd-blokkering bestaat niet in de simulator; dit beeld moet je op een fysieke iPhone maken (handmatig) |
| 3 | **Blijf gefocust met Pomodoro en de parkeerlijst.** / *Stay focused with Pomodoro and the parking list.* | Actief blok: ronde, timer, taak, pauzetegoed, parkeerlijst (`active`) | Ja, `active` |
| 4 | **Zie je voortgang, zonder schuldgevoel.** / *See your progress, without guilt.* | Voortgang: seizoen, weekritme, weekdoel (`progress`) | Ja |
| 5 | **Je weekring en lopende blok, altijd in beeld.** / *Your week ring and running block, always in sight.* | Widget en Live Activity (`widgets`) | Ja |
| 6 | **Plan je tentamens en doelen met Plus.** / *Plan exams and goals with Plus.* | Plannen met tentamens, of de tentamenweergave (`plan`, `exams`) | Ja, maar zie de opmerking over `exams` hieronder. **Alleen opnemen als Plus in deze indiening zit** |
| 7 | **Studeer optioneel samen met vrienden.** / *Optionally study together with friends.* | Samen met een gevuld groepje en verzonnen namen (`leaderboard`) | Deels: het demo-scherm toont nu de uitgelogde lege staat |

Waarom deze volgorde: 1 en 2 vertellen de kernbelofte (taak plus echte blokkade) en bewijzen die. 3 laat zien hoe je blijft zitten.
4 en 5 laten zien dat het blijft werken zonder druk. Plus en Samen komen laatst omdat ze optioneel zijn en niet de reden zijn om
de app te nemen; Samen staat achter een account en is vanaf 16 jaar. Wil je juist de vriendenwedstrijd voorop (zie het open
besluit over naam en ondertitel in de metadata), zet 7 dan op plaats 3 en pas de beschrijving aan.

Het onboardingbeeld (`onboarding`, 12 stappen) is bewust niet in de lijst: het verkoopt de app niet. Overweeg het alleen voor een
Custom Product Page rond "persoonlijk plan".

## Regels

- Alleen echte schermen van de build die je indient; geen functies die niet bestaan. Er is geen plant, geen munten of kleurthema meer.
- **Geen prijzen, "gratis" of acties in de afbeeldingen** (2.3.14, zoals genoteerd in [app-store-compliance.md](app-store-compliance.md) M-1).
  Het paywallbeeld (`paywall`) is dus alleen geschikt als *reviewscreenshot* bij de abonnementen, niet als App Store-screenshot.
- Gebruikersnamen in Samen en de ranglijst: verzonnen (`demo_lisa`, `demo_noah`), nooit echte mensen zonder toestemming.
- Geen echte taken of persoonsgegevens in de voorbeeldgegevens.
- Alleen iPhone (de app is `TARGETED_DEVICE_FAMILY: 1`). Controleer in ASC welke schermmaat(en) verplicht zijn; de CI-simulator levert 1206 × 2622 (6,3 inch).
  Of ASC die maat voor 6,9 inch accepteert, is niet in de repository vastgesteld. 👤
- Alle schermen gelokaliseerd en actueel: zie hieronder.

## Talen

De screenshots-job in `.github/workflows/ios-build.yml` (alleen bij handmatig starten: *Actions > Build iOS App > Run workflow*) maakt vijftien
schermen in **NL licht, NL donker, EN, DE en een pseudo-taal** (dubbele tekst om afkapping te vinden) en zet ze op de branch
`design-screenshots` (of `screenshots-<branch>`). Dat zijn **vier van de acht** app-talen. **FR, ES, IT, PT-BR en TR hebben geen eigen set**:
voeg die toe aan de regel `for lang in nl en de pseudo` en aan de `shoot …`-regels in de workflow en draai hem opnieuw. Zonder eigen
set gebruikt ASC de set van de primaire taal en zie je Nederlandse schermen bij Franse tekst, wat de belofte van "8 talen" ondermijnt. Laat
de bijschriften door een moedertaalspreker nalezen; ze staan niet in de app-catalogus maar in de ASC-/ontwerpbestanden.

## Wat nog beter kan (vraagt een kleine codewijziging in de voorbeeldgegevens; buiten dit documentatiewerk)

- `ScreenshotMode` toont op Vandaag en Nieuw studieblok een lege blokkeerlijst ("Kies wat op slot gaat"). Voor beeld 1 en 2 is een gevulde lijst
  (bijvoorbeeld *Sociale media*) overtuigender; het Actief-scherm toont die al.
- Het demo-scherm `exams` ziet er op de build van 11 december uit als Vandaag. Gebruik `plan` voor tentamens of corrigeer het demo-scherm.
- `leaderboard` toont de uitgelogde lege staat. Voor beeld 7 is een demo met verzonnen groepje nodig (`MockSocialAPI.demo()` bestaat).
- De CI maakt kale simulatorbeelden zonder bijschrift of toestelkader. Bijschriften en kaders maak je in een ontwerptool.

## Een screenshot op een echte iPhone maken (beeld 2)

1. Installeer een ondertekende build ([IPHONE.md](../IPHONE.md)) en geef Schermtijd-toestemming.
2. Maak een blokkeerlijst met één app, start een blok van enkele minuten, open de geblokkeerde app en maak een schermafbeelding van het
   blokkeerscherm.
3. Geen persoonlijke taak in beeld: de taaknaam staat standaard niet op het blokkeerscherm (*Instellingen > Privacy*).
