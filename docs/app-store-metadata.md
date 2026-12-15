# App Store-metadata en leeftijdsclassificatie

*5 december 2026 · voor de eerste App Store-versie mét optioneel account en vriendenleaderboard.*
Niets hiervan is ingediend of gepubliceerd. 👤 = Alessio vult in of drukt op de knop in App Store Connect.

## 1. Leeftijdsclassificatie (nieuwe vragenlijst)

In App Store Connect staat nu: **4+**, *User-Generated Content* ja, *Contests* af en toe (infrequent), de rest nee.
Dat klopt ook voor de accountversie. Controle per vraag tegen Apples definities
([Age ratings values and definitions](https://developer.apple.com/help/app-store-connect/reference/app-information/age-ratings-values-and-definitions)):

| Vraag | Antwoord | Waarom | Effect |
|---|---|---|---|
| Parental Controls | Nee | De app blokkeert je eigen apps (Family Controls, individuele toestemming), maar geeft ouders geen toezicht op het kind. | — |
| Age Assurance | Nee | Het 16+-vinkje is een eigen verklaring, geen leeftijdscontrole (Apple noemt Declared Age Range API, schatting of ID). | — |
| Unrestricted Web Access | Nee | Links (privacy, support) openen in Safari; geen ingebouwde browser. | — |
| User-Generated Content | **Ja** | Gebruikersnamen zijn door gebruikers gemaakt en zichtbaar voor vrienden. Strikt genomen geen "brede verspreiding", maar ja is de veilige keuze en past bij de moderatiefuncties die Apple bij 1.2 verwacht. | 4+ |
| Social Media | **Nee** | Geen feed, geen likes, reacties of delen. Alleen vrienden die je zelf toevoegt zien elkaars naam en (opt-in) cijfers. | Ja zou 13+ geven |
| Messaging and Chat | **Nee** | Geen berichten tussen gebruikers. De toelichting bij een melding gaat alleen naar de moderator. | — |
| Shared Location | Nee | Tijdzone wordt alleen voor de weekgrens gebruikt, geen locatie. | — |
| Advertising | Nee | | — |
| Contests | **Infrequent** | Een ranglijst met vrienden telt als wedstrijdelement, maar er is geen prijs en het is niet het hoofddoel. *Frequent* zou 13+ geven. | 4+ |
| Gambling, loot boxes, simulated gambling | Nee | Munten zijn alleen te verdienen, niet te kopen; geen kansspel. | — |
| Mature themes, medical, sexuality, violence | Nee / None | | — |
| Made for Kids | Nee | Niet specifiek voor kinderen onder 12; accounts zijn 16+. | — |

Conclusie: **4+ blijft juist.** Herzien als er ooit chat, profielfoto's, een openbare ranglijst of een feed bijkomt
(dan Messaging/Social Media ja en waarschijnlijk 13+). De social-media-vragen zijn sinds september 2026 verplicht
bij elke inzending ([Apple, juli 2026](https://developer.apple.com/news?id=tlur8uvi)); ze zijn al beantwoord.

👤 Controleer in App Store Connect → *App Information* → *Age Rating* dat *Messaging and Chat* en *Social Media*
op Nee staan, en sla op. Wil je later echt leeftijd controleren, dan is de Declared Age Range API de route; dan pas
*Age Assurance* op Ja zetten.

## 2. Metadata (voorstel)

Primaire taal Nederlands; voeg Engels (VK of VS) toe als extra lokalisatie. De app zelf is alleen Nederlands;
zet in de Engelse beschrijving dat de app Nederlandstalig is, anders verwachten Engelse gebruikers een Engelse app.

### Nederlands

- **Naam** (max 30): `Outstudy`
- **Ondertitel** (24/30): `Studeer zonder afleiding`
- **Promotietekst** (163/170, kun je altijd zonder nieuwe versie aanpassen):
  `Zet afleidende apps op slot tijdens je studieblok, werk met een vaste taak en verdien beloningen. Werkt volledig zonder account. Nieuw: een ranglijst met vrienden.`
- **Trefwoorden** (99/100, komma's zonder spaties; woorden uit naam en ondertitel hoeven er niet in):
  `studeren,concentratie,pomodoro,schermtijd,apps blokkeren,huiswerk,tentamen,timer,productief,student`
- **Beschrijving**:

```
Pak je telefoon na tien minuten studeren alweer? Outstudy helpt je om telefoonvrij te studeren, zonder dat je onbereikbaar wordt.

STUDIEBLOK MET ÉÉN TAAK
Kies waar je aan werkt en hoe lang. Tijdens het blok zijn de apps die jou afleiden op slot. Bellen en de apps die je niet blokkeert blijven gewoon werken, dus je blijft bereikbaar.

APPS BLOKKEREN
Maak blokkeerlijsten met apps en categorieën die je afleiden. Probeer je toch een app te openen, dan zie je het Outstudy-scherm in plaats van je feed.

POMODORO EN PAUZES
Werk in blokken met korte pauzes. Met pauzetegoed bepaal je zelf wanneer je even mag kijken. Strikte modus voor als het echt moet.

PARKEERLIJST
Schiet je iets te binnen? Zet het op de parkeerlijst en ga verder. Na je blok pak je het op.

BELONINGEN
Verdien XP, ga een level omhoog, laat je plant groeien, houd je reeks vast en speel prestaties en thema's vrij.

INZICHT
Zie hoeveel je per dag en per week gefocust hebt.

VASTE STUDIETIJDEN
Plan vaste momenten waarop je apps automatisch op slot gaan.

VRIENDEN (OPTIONEEL, 16+)
Maak een account en vergelijk je focusminuten, XP en reeks met vrienden. Jij kiest per cijfer of je het deelt. Melden en blokkeren kan altijd.

PRIVACY
Alles werkt zonder account. Wat je blokkeert en je schermtijd blijven op je telefoon. Geen advertenties, geen tracking.

Outstudy is gemaakt door studenten van Saxion Deventer.
```

- **Nieuw in deze versie**:
  `Nieuw: vrienden en een ranglijst. Maak (vanaf 16 jaar) een account, voeg vrienden toe en vergelijk je focusminuten. Delen staat standaard uit. Plus een nieuw design.`

### English

- **Name**: `Outstudy`
- **Subtitle** (26/30): `Study without distractions`
- **Promotional text** (162/170):
  `Lock distracting apps during your study block, work on one clear task and earn rewards. Works fully without an account. New: an optional leaderboard with friends.`
- **Keywords** (93/100): `focus,pomodoro,screen time,app blocker,homework,exam,concentration,productivity,timer,student`
- **Description**:

```
Picking up your phone ten minutes into studying? Outstudy helps you study phone-free without becoming unreachable.

Note: the app is in Dutch.

ONE TASK PER STUDY BLOCK
Choose what you work on and for how long. During the block, the apps that distract you are locked. Calls and the apps you don't block keep working, so you stay reachable.

BLOCK APPS
Create block lists with apps and categories that distract you. Try to open one anyway and you see the Outstudy screen instead of your feed.

POMODORO AND BREAKS
Work in blocks with short breaks. Break credit lets you decide when you may take a quick look. Strict mode for when it really counts.

PARKING LIST
Something pops into your head? Park it and keep going. Pick it up after your block.

REWARDS
Earn XP, level up, grow your plant, keep your streak and unlock achievements and themes.

INSIGHTS
See how long you focused per day and per week.

FIXED STUDY TIMES
Schedule moments when apps lock automatically.

FRIENDS (OPTIONAL, 16+)
Create an account and compare focus minutes, XP and streak with friends. You choose what you share. Reporting and blocking are always available.

PRIVACY
Everything works without an account. What you block and your screen time stay on your phone. No ads, no tracking.

Made by students at Saxion University of Applied Sciences, Deventer.
```

- **What's New**:
  `New: friends and a leaderboard. Create an account (16+), add friends and compare focus minutes. Sharing is off by default. Plus a fresh design.`

### Overige velden

| Veld | Waarde | Status |
|---|---|---|
| Categorie | Primair *Productiviteit*, secundair *Onderwijs* | 👤 |
| Support-URL | `https://alessio2005.github.io/Outstudy/support` (live gecontroleerd op 14 december 2026: HTTP 200) | 👤 |
| Privacybeleid-URL | `https://alessio2005.github.io/Outstudy/privacy` | 👤 |
| Copyright | `2026 Alessio [achternaam]` | 👤 |
| Screenshots | 6,9"/6,5"-iPhone verplicht; route via CI in PR 9 | 👤 |
| App Privacy | Bij de accountversie: *Email Address* eruit (v2 heeft geen e-mail), *User ID*, *Product Interaction* en *Other User Content* (gebruikersnaam, meldingen) erin; publiceren pas bij indienen van de versie met account (zie fase 3, PR 12) | 👤 |

Controleer vóór indienen dat elke zin klopt met de build (richtlijn 2.3.1): Pomodoro, pauzetegoed, strikte modus,
parkeerlijst, plant, thema's en vaste studietijden zitten in de app sinds PR 1; noem niets wat er niet in zit.
