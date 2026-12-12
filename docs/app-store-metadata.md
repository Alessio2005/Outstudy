# App Store-metadata en leeftijdsclassificatie

*Bijgewerkt 12 december 2026 en nagelopen tegen de code op `main` (versie 1.0.0, acht talen, optioneel account, Samen,
Apple Health, Outstudy Plus). Dit document is een **voorstel**: er is niets ingediend, gepubliceerd of in App Store Connect
(ASC) gewijzigd door deze documentatie. 👤 = Alessio vult in of drukt op de knop in ASC.*

**Wat dit document wel en niet bewijst.** Het bewijst wat de app *kan* (staat in de code). Het bewijst niet wat er *nu in
ASC staat*: producten, prijzen, labels, screenshots, beschikbaarheid en reviewstatus. Die controleer je zelf, zie
[release-checklist.md](release-checklist.md).

## 0. Positionering (één zin)

> **NL:** Kies één concrete studietaak en zet je zelfgekozen afleidende apps op slot tijdens je focusblok, zonder onbereikbaar
> te worden en zonder account.
> **EN:** Pick one concrete study task and lock the distracting apps you choose during your focus block, without becoming
> unreachable and without an account.

Dit staat zo in de app: de onboarding vraagt om één taak en één blokkeerlijst, Schermtijd blokkeert echt (ook als Outstudy
dicht is), bellen en berichten van iOS blijven werken, en alles behalve vrienden, ranglijst en Samen werkt zonder account.

**Verschil tussen de belofte en de huidige live tekst (open besluit voor 👤 Alessio).** Volgens de laatst bekende
ASC-gegevens (audit van 12 december 2026, niet door deze documentatie opnieuw gecontroleerd) is de naam
`Outstudy: Focus vs Friends` en de ondertitel `Studeer meer dan je vrienden`. Daarmee staat de *vriendenwedstrijd* voorop,
terwijl de app en de onboarding de *blokkade en één taak* voorop zetten en Samen optioneel en pas vanaf 16 jaar met
account is. Aanbeveling: laat de naam staan en kies een ondertitel die de blokkade noemt (§2). Test dit na de lancering met
Product Page Optimization in plaats van op gevoel. Wil je de vriendenwedstrijd juist voorop, dan klopt de huidige ondertitel,
maar zet dan ook de screenshots in die volgorde ([app-store-screenshots.md](app-store-screenshots.md)).

## 1. Leeftijdsclassificatie (nieuwe vragenlijst)

Laatst bekend in ASC: **4+**, *User-Generated Content* ja, *Contests* af en toe (infrequent), de rest nee (details van de
vragenlijst zijn niet opnieuw geopend). Controle per vraag tegen Apples definities
([Age ratings values and definitions](https://developer.apple.com/help/app-store-connect/reference/app-information/age-ratings-values-and-definitions))
en tegen de code:

| Vraag | Antwoord | Waarom | Effect |
|---|---|---|---|
| Parental Controls | Nee | De app blokkeert je eigen apps (Family Controls, individuele toestemming), maar geeft ouders geen toezicht op het kind. | — |
| Age Assurance | Nee | Het 16+-vinkje is een eigen verklaring, geen leeftijdscontrole (Apple noemt Declared Age Range API, schatting of ID). | — |
| Unrestricted Web Access | Nee | Links (privacy, support, voorwaarden) openen buiten de app; geen ingebouwde browser. Websites in de blokkeerlijst gaan via Schermtijd, niet via een eigen browser. | — |
| User-Generated Content | **Ja** | Gebruikersnamen en groepsnamen (Samen) zijn door gebruikers gemaakt en zichtbaar voor vrienden of groepsleden. Past bij de meld- en blokkeerfuncties die Apple bij 1.2 verwacht. | 4+ |
| Social Media | **Nee** | Geen feed, geen likes, reacties of delen. Alleen vrienden en groepsleden die je zelf toevoegt zien je naam en (opt-in) cijfers. | Ja zou 13+ geven |
| Messaging and Chat | **Nee** | Geen berichten tussen gebruikers. De toelichting bij een melding gaat alleen naar de moderator. | — |
| Shared Location | Nee | Tijdzone wordt alleen voor de weekgrens gebruikt, geen locatie. | — |
| Advertising | Nee | Geen advertenties, geen advertentie-SDK. | — |
| Contests | **Infrequent** | Ranglijst met vrienden telt als wedstrijdelement, maar er is geen prijs en het is niet het hoofddoel. Groepsdoelen in Samen zijn samenwerken, geen wedstrijd. *Frequent* zou 13+ geven. | 4+ |
| Gambling, loot boxes, simulated gambling | Nee | Er zijn geen munten meer; XP is alleen te verdienen, niet te kopen; geen kansspel. | — |
| Health or Wellness Topics / Medical information | **Open (👤 controleren)** | Apple Health (slaap, stappen) toont één woord voor je energie met een vriendelijke tip; de app zegt zelf dat het geen medisch hulpmiddel is. Een eerdere nalezing (`app-store-compliance.md` L) verwachtte *Infrequent* en vroeg om controle bij het indienen. Welke klasse Apple daaruit afleidt is hier **niet vastgesteld**. | onbekend |
| Mature themes, sexuality, violence | Nee / None | | — |
| Made for Kids | Nee | Niet specifiek voor kinderen onder 12; accounts zijn 16+. | — |

Conclusie: **4+ is het laatst bekende resultaat** en blijft juist voor de rijen hierboven zolang er geen chat, profielfoto's, openbare ranglijst of feed bijkomt (dan Messaging of Social
Media ja en waarschijnlijk 13+). De Health-vraag is de enige die dat kan veranderen. 👤 Controleer in ASC → *App Information* → *Age Rating* dat *Messaging and Chat* en
*Social Media* op Nee staan.

## 2. Metadata (voorstel)

Acht lokalisaties: Nederlands (primair, bron van de app-tekst), Engels, Duits, Frans, Spaans (Spanje), Italiaans, Portugees
(Brazilië) en Turks. De app zelf is in al die talen beschikbaar (zie [localization.md](localization.md)); de Engelse tekst
hoeft dus **niet** meer te zeggen dat de app in het Nederlands is.

### Nederlands

- **Naam** (max 30): behouden zoals nu in ASC staat (👤 besluit hierboven). Zonder besluit: `Outstudy`.
- **Ondertitel** (29/30): `Apps blokkeren om te studeren`
- **Promotietekst** (144/170, altijd aan te passen zonder nieuwe versie):
  `Kies één taak, zet je afleidende apps op slot en studeer zonder onderbrekingen. Werkt volledig zonder account. Vrienden en Samen zijn optioneel.`
- **Trefwoorden** (max 100, komma's zonder spaties; woorden uit naam en ondertitel hoeven er niet in). Laatst bekend in ASC:
  `studeren,student,pomodoro,blokkeren,schermtijd,concentratie,huiswerk,tentamen,timer,afleiding`.
  Kies je bovenstaande ondertitel, laat dan `blokkeren` en `studeren` vallen en vul aan met bijvoorbeeld `leren,examen`.
- **Beschrijving**:

```
Pak je telefoon na tien minuten studeren alweer? Outstudy helpt je telefoonvrij te studeren, zonder dat je onbereikbaar wordt.

ÉÉN TAAK PER STUDIEBLOK
Kies waar je aan werkt en hoe lang: een vrij blok of Pomodoro met korte pauzes. Tijdens het blok staan de apps die jij kiest op slot via Apple's Schermtijd, ook als Outstudy dicht is. Bellen en berichten van iOS blijven werken.

JOUW APPS, JOUW REGELS
Maak blokkeerlijsten met apps, categorieën en websites. Open je er toch een, dan zie je het Outstudy-blokkeerscherm met de resterende tijd. Met pauzetegoed bepaal je zelf wanneer je even mag kijken; de strikte modus is er voor als het echt moet.

PARKEERLIJST
Schiet je iets te binnen? Zet het op de parkeerlijst en ga verder. Na je blok pak je het op.

VASTE STUDIETIJDEN EN LIMIETEN
Laat je apps op gekozen dagen en tijden vanzelf op slot gaan, of stel een dagelijkse limiet in.

JE VOORTGANG, ZONDER SCHULDGEVOEL
Zie je weekdoel, weekritme, level, seizoen en persoonlijke records. Rustdagen tellen mee en je level daalt nooit.

WIDGET, LIVE ACTIVITY EN SIRI
De weekring op je beginscherm, je lopende blok op het toegangsscherm en in het Dynamic Island, en "Herhaal laatste blok" met Siri.

SAMEN STUDEREN (OPTIONEEL, 16+)
Maak een account om vrienden, een ranglijst en studiegroepjes met een gezamenlijk weekdoel te gebruiken. Jij kiest per cijfer of je het deelt; delen staat standaard uit. Melden en blokkeren kan altijd. Inloggen kan met een gebruikersnaam, Apple of Google.

ENERGIE (OPTIONEEL)
Koppel Apple Gezondheid (alleen lezen: slaap en stappen) voor een woord over je energie van vandaag en een tip voor je bloklengte. Die gegevens blijven op je iPhone. Outstudy is geen medisch hulpmiddel.

OUTSTUDY PLUS (OPTIONEEL)
Plus voegt tentamenmodus, doelen per vak, persoonlijke inzichten, trends en je volledige geschiedenis toe. Apps blokkeren blijft altijd gratis.
[Abonnementsregel: zie §3]

PRIVACY
Alles behalve vrienden, ranglijst en Samen werkt zonder account en blijft op je telefoon. Welke apps je blokkeert en je schermtijd verlaten je iPhone nooit. Geen advertenties, geen tracking van derden.

Beschikbaar in het Nederlands, Engels, Duits, Frans, Spaans, Italiaans, Portugees (Brazilië) en Turks. Gemaakt door studenten van Saxion Deventer.
```

### English

- **Name**: as in ASC (see decision above); otherwise `Outstudy`.
- **Subtitle** (26/30): `Block apps while you study`
- **Promotional text** (141/170):
  `Pick one task, lock your distracting apps and study without interruptions. Works fully without an account. Friends and Together are optional.`
- **Keywords**, last known in ASC: `study,student,pomodoro,app blocker,screen time,concentration,homework,exam,timer,distraction`
  (drop `app blocker` words that now appear in the subtitle if you choose the subtitle above).
- **Description**:

```
Picking up your phone ten minutes into studying? Outstudy helps you study phone-free without becoming unreachable.

ONE TASK PER STUDY BLOCK
Choose what you work on and for how long: a free block or Pomodoro with short breaks. During the block the apps you choose are locked with Apple's Screen Time, even when Outstudy is closed. Calls and messages from iOS keep working.

YOUR APPS, YOUR RULES
Create block lists with apps, categories and websites. Open one anyway and you see the Outstudy block screen with the time left. Break credit lets you decide when you may take a quick look; strict mode is there for when it really counts.

PARKING LIST
Something pops into your head? Park it and keep going. Pick it up after your block.

SCHEDULED STUDY TIMES AND LIMITS
Let your apps lock automatically on the days and times you choose, or set a daily limit.

YOUR PROGRESS, WITHOUT GUILT
See your weekly goal, weekly rhythm, level, season and personal records. Rest days count and your level never goes down.

WIDGET, LIVE ACTIVITY AND SIRI
The week ring on your Home Screen, your running block on the Lock Screen and in the Dynamic Island, and "Repeat last block" with Siri.

STUDY TOGETHER (OPTIONAL, 16+)
Create an account to use friends, a leaderboard and study groups with a shared weekly goal. You choose per number whether to share it; sharing is off by default. Reporting and blocking are always available. Sign in with a username, Apple or Google.

ENERGY (OPTIONAL)
Connect Apple Health (read only: sleep and steps) for one word about today's energy and a tip for your block length. That data stays on your iPhone. Outstudy is not a medical device.

OUTSTUDY PLUS (OPTIONAL)
Plus adds exam mode, goals per subject, personal insights, trends and your full history. Blocking apps is always free.
[Subscription line: see §3]

PRIVACY
Everything except friends, leaderboard and study groups works without an account and stays on your phone. Which apps you block and your screen time never leave your iPhone. No ads, no third-party tracking.

Available in Dutch, English, German, French, Spanish, Italian, Brazilian Portuguese and Turkish. Made by students at Saxion University of Applied Sciences, Deventer.
```

### Overige zes talen

Naam, categorie en afbeeldingen zijn gelijk aan NL/EN. Per taal een voorstel voor de ondertitel (max 30 tekens) en de eerste
regel van de beschrijving; vul de rest van de beschrijving aan vanuit de Engelse tekst hierboven. Trefwoorden: zie
[localization.md](localization.md) (dat verwijst hiernaartoe) en de laatst bekende ASC-waarden.

| Taal | Ondertitel | Eerste regel van de beschrijving |
|---|---|---|
| de | `Apps sperren, besser lernen` (27) | Plane einen Lernblock mit einer klaren Aufgabe. Outstudy sperrt ablenkende Apps, bis der Block geschafft ist. |
| fr | `Bloque tes apps pour réviser` (28) | Planifie un bloc d'étude avec une tâche précise. Outstudy verrouille les apps qui te distraient jusqu'à la fin. |
| es | `Bloquea apps para estudiar` (26) | Planifica un bloque de estudio con una tarea concreta. Outstudy bloquea las apps que te distraen hasta que acabe. |
| it | `Blocca le app e studia` (22) | Pianifica un blocco di studio con un compito preciso. Outstudy blocca le app che ti distraggono fino alla fine. |
| pt-BR | `Bloqueie apps para estudar` (26) | Planeje um bloco de estudo com uma tarefa clara. O Outstudy bloqueia apps que distraem até o bloco terminar. |
| tr | `Çalışırken uygulama engelle` (27) | Tek ve net bir görevle bir çalışma bloğu planla. Outstudy, blok bitene kadar dikkat dağıtan uygulamaları kilitler. |

**Trefwoorden per taal** (max 100 tekens, komma's zonder spaties, geen merknamen van anderen). NL, EN, FR en IT: laatst bekende
ASC-concept (12 december 2026). DE, ES, PT-BR en TR: eerder voorstel, in ASC niet opnieuw gecontroleerd. Het woord `focus` staat in de
naam (zolang die `Outstudy: Focus vs Friends` blijft) en hoeft dan niet in het veld.

| Taal | Trefwoorden |
|---|---|
| nl | studeren,student,pomodoro,blokkeren,schermtijd,concentratie,huiswerk,tentamen,timer,afleiding |
| en | study,student,pomodoro,app blocker,screen time,concentration,homework,exam,timer,distraction |
| de | lernen,fokus,pomodoro,apps sperren,bildschirmzeit,konzentration,hausaufgaben,prüfung,timer |
| fr | réviser,étudiant,pomodoro,bloquer apps,temps d'écran,concentration,devoirs,examen,minuteur |
| es | estudiar,concentración,pomodoro,bloquear apps,tiempo de uso,deberes,examen,temporizador |
| it | studiare,studente,pomodoro,bloccare app,tempo di utilizzo,concentrazione,compiti,esame,timer |
| pt-BR | estudar,foco,pomodoro,bloquear apps,tempo de uso,concentração,lição,prova,timer,distração |
| tr | ders,odak,pomodoro,uygulama engelle,ekran süresi,konsantrasyon,ödev,sınav,zamanlayıcı |

Laat de vertalingen van de volledige beschrijving door een moedertaalspreker nalezen; de app-teksten zelf zijn niet door een
moedertaalspreker gecontroleerd (zie [localization.md](localization.md)).

### Wat er bewust níét meer in staat

Eerder stond in dit document: "de app is alleen Nederlands", "een plant laten groeien", "speel thema's vrij", "houd je reeks vast"
en "nieuw: een ranglijst met vrienden". Die zijn weggehaald omdat de code ze niet (meer) bevat of ze druk op de gebruiker leggen:
de plant is vervangen door een levelring (`docs/design.md`), de tintenwinkel met munten en thema's is geschrapt
(`Models.swift`: `AppTheme`), en de app heeft acht talen. Houd richtlijn 2.3.1 aan: noem niets wat er niet in zit.

## 3. Abonnementsregel in de beschrijving (alleen opnemen als Plus mee wordt ingediend)

Apple verwacht bij een abonnement (richtlijn 3.1.2) prijs, duur, automatische verlenging en links naar voorwaarden en privacy
in de metadata. **Vul prijzen alleen in na controle in ASC**; de repository bevat repository-configuratie (in `PlusConfig.swift`
en `docs/plus.md`), geen bewijs dat die producten live bestaan. De app zelf toont altijd de prijs uit StoreKit.

```
Outstudy Plus: <prijs per jaar uit ASC> per jaar (<proefduur uit ASC> gratis voor nieuwe abonnees) of <prijs per maand uit ASC> per maand. Verlengt automatisch tot je opzegt in je Apple-account.
Voorwaarden: <Voorwaarden-URL> · Privacy: <Privacy-URL>
```

Of zet Apple's standaard-EULA in *License Agreement* en de privacy-URL in het privacyveld. Laat de regel weg als Plus niet in
dezelfde indiening zit: noem geen betaalde functie die de reviewer niet kan kopen.

## 4. Overige velden

| Veld | Waarde | Status |
|---|---|---|
| Categorie | Primair *Productiviteit*, secundair *Onderwijs* (laatst bekend ook zo in ASC) | 👤 |
| Support-URL | Waarde uit `AppLinks.support` in de code. **Controleer of hij bereikbaar is**, zie [release-checklist.md](release-checklist.md) §A | 👤 |
| Privacybeleid-URL | Waarde uit `AppLinks.privacyPolicy`; zelfde controle | 👤 |
| Voorwaarden-URL | `AppLinks.terms` (alleen nodig voor de abonnementsregel of een eigen EULA) | 👤 |
| Copyright | Kies één juridisch correcte vorm (ASC heeft nu mogelijk `2026 Alessio, Isabelle en Ties`; eerdere docs noemden `2026 Alessio [achternaam]`) | 👤 |
| Screenshots | 6,9"-iPhone verplicht, per taal; verhaal en volgorde in [app-store-screenshots.md](app-store-screenshots.md) | 👤 |
| App Privacy | *Yes* met vier typen, zie [app-store-privacy.md](app-store-privacy.md) | 👤 |
| Reviewnotities | [review-notes.md](review-notes.md); gebruik een contactadres dat niet verloopt (het adres in de docs is een studentenmailadres) | 👤 |
| Vrijgave | Handmatig vrijgeven is veiliger tot alles (producten, prijzen, screenshots) klopt | 👤 |

## 5. Controle vóór indienen (richtlijn 2.3.1)

Elke zin hierboven is gecontroleerd tegen de code op `main` van 12 december 2026. Controleer vóór indienen opnieuw tegen de
build die je indient, vooral na wijzigingen aan Plus, onboarding en Samen. Open punten voor Alessio staan in
[release-checklist.md](release-checklist.md).
