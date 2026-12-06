# Privacyverklaring FocusBlok (versie met account)

*Versie 2026-12 · laatst bijgewerkt: [datum van publicatie] · [English version below](#privacy-policy-focusblok-version-with-account)*

> **Status: concept, nog niet publiceren.** Deze tekst vervangt `docs/privacy.md` pas in de release waarin accounts,
> vrienden en het leaderboard live gaan. Alles tussen **[vierkante haken]** moet nog ingevuld worden; zie
> [README.md](README.md#invullijst). De versie (`2026-12`) moet gelijk zijn aan `acceptedPrivacyVersion` die de app bij
> registreren meestuurt. Verandert de appnaam, vervang dan "FocusBlok" overal (ook in de Engelse tekst).
> Dit is conceptwerk en geen juridisch advies.

---

FocusBlok is een iOS-app die afleidende apps blokkeert tijdens studieblokken. De app is gemaakt door Alessio, Isabelle
en Ties als studieproject (Saxion Deventer, Design Challenge). In deze verklaring lees je welke gegevens FocusBlok
gebruikt, waar die staan, hoe lang we ze bewaren en wat je rechten zijn.

## 1. In het kort

- **Zonder account** blijft alles op je iPhone. FocusBlok stuurt dan niets naar internet.
- **Een account is optioneel** en alleen nodig voor vrienden en het leaderboard. Je moet daarvoor **16 jaar of ouder** zijn.
- Met een account bewaren we op onze server alleen wat daarvoor nodig is: je **gebruikersnaam**, een **beveiligde
  versie van je wachtwoord**, je **vrienden** en alleen de **cijfers die jij zelf deelt** (gefocuste minuten, focus-XP,
  streak). Delen staat standaard **uit**.
- We vragen **geen e-mailadres, geen echte naam, geen geboortedatum en geen telefoonnummer**.
- **Nooit** naar de server: welke apps je blokkeert, je schermtijd, hoe vaak je een geblokkeerde app probeerde te
  openen, je taken, vakken en parkeerlijst. Die gegevens komen deels van Apple's Schermtijd en blijven op je telefoon.
- **Geen advertenties, geen tracking, geen analytics** en we verkopen niets.
- Je kunt je gegevens in de app **downloaden**, **aanpassen** en je account **verwijderen**.

## 2. Wie is verantwoordelijk?

Verwerkingsverantwoordelijke voor de gegevens van accounts is: **[naam verantwoordelijke, zie invullijst punt 1]**,
[woonplaats of vestigingsplaats], e-mail **[privacy-e-mailadres]**. [KvK-nummer: alleen invullen als er een
inschrijving is.]

Gegevens die alleen op je iPhone staan, verwerken wij niet: daar heb je zelf de controle over.

## 3. Gegevens op je iPhone (met en zonder account)

| Gegeven | Voorbeeld | Waarvoor |
|---|---|---|
| Naam (optioneel) | "Sam" | Begroeting in de app |
| Studieblokken | taak, vak, datum, begin- en eindtijd, duur, afgerond of niet | Geschiedenis, statistieken, beloningen |
| Pogingen | hoe vaak je tijdens een blok een geblokkeerde app probeerde te openen | Feedback en beloningen |
| Parkeerlijst | "mail docent over deadline" | Gedachten die je tijdens een blok parkeert |
| Blokkeerlijsten en regels | naam van de lijst, vaste studietijden, dagelijkse limieten | Bepalen wat wanneer op slot gaat |
| Voortgang en instellingen | XP, munten, streak, prestaties, thema | Beloningen en weergave |
| Inlogsessie (alleen met account) | toegangs- en verversingstoken | Ingelogd blijven |

**Welke apps je kiest**, ziet FocusBlok niet: Apple's Schermtijd geeft de app alleen versleutelde verwijzingen (tokens),
geen namen. FocusBlok leest je schermtijd per app niet uit en heeft geen toegang tot je berichten, contacten,
locatie, foto's of gezondheidsgegevens.

De gegevens staan in de afgeschermde opslag van FocusBlok (een App Group die alleen FocusBlok en de eigen
Schermtijd-extensies kunnen lezen). Je inlogsessie staat in de beveiligde iOS-sleutelhanger, alleen op dit toestel
(niet in iCloud-sleutelhanger). Maak je een iPhone-back-up via iCloud of je computer, dan neemt iOS de appgegevens daarin
mee; die back-up valt onder jouw eigen Apple-account.

**Meldingen en blokkeerscherm.** FocusBlok stuurt alleen lokale meldingen. De naam van je taak staat standaard niet in
meldingen en op het blokkeerscherm, omdat anderen die kunnen zien. Je kunt dat aanzetten in *Meer > Instellingen > Privacy*.

**Toestemmingen.** *Schermtijd* (nodig om apps te blokkeren) en *Meldingen* (optioneel). Je kunt beide intrekken in de
iOS-instellingen.

## 4. Gegevens op de server (alleen met account)

| Gegeven | Waarvoor | Grondslag (AVG art. 6) | Hoe lang |
|---|---|---|---|
| Account-ID (willekeurige code) en **gebruikersnaam** | Inloggen; herkenbaar zijn voor je vrienden | Overeenkomst (1b) | Tot je je account verwijdert, of na 24 maanden zonder gebruik |
| **Wachtwoord** | Inloggen. We bewaren alleen een onomkeerbare hash (bcrypt), nooit het wachtwoord zelf | Overeenkomst (1b) | Idem |
| Intern inlogadres (`<account-ID>@users.focusblok.invalid`) | Technisch nodig voor de inlogdienst. Het is geen e-mailadres: er kan geen mail heen | Overeenkomst (1b) | Idem |
| Bevestiging 16+ (tijdstip) en akkoord met de privacyverklaring (versie) | Aantonen dat je 16+ hebt bevestigd en welke versie je zag | Wettelijke plicht (1c) en gerechtvaardigd belang (1f) | Idem |
| Tijdzone (bijv. `Europe/Amsterdam`) | Week en maand van het leaderboard op de juiste dag laten beginnen | Overeenkomst (1b) | Idem |
| Instellingen voor delen, datum van laatste naamswijziging | Je keuzes onthouden; naam max. 1× per 30 dagen wijzigen | Overeenkomst (1b) | Idem |
| **Gefocuste minuten per dag** (alleen als je die deelt) | Leaderboard per week en maand | Overeenkomst (1b) | **62 dagen**, daarna automatisch gewist. Delen uit = direct gewist |
| Totaal gefocuste minuten, **focus-XP** (1 punt per gefocuste minuut), **streak** (alleen als je die deelt) | Leaderboard | Overeenkomst (1b) | Tot je delen uitzet (dan direct gewist) of je account verwijdert |
| **Vrienden**, vriendverzoeken, geblokkeerde gebruikers | Leaderboard tonen aan wie jij kiest; contact voorkomen met wie jij blokkeert | Overeenkomst (1b) | Tot jij of de ander het weghaalt of een account verwijderd wordt. Open verzoeken: **30 dagen** |
| Uitnodigingscode (we bewaren alleen een hash) | Vrienden toevoegen met een code | Overeenkomst (1b) | **7 dagen** |
| **Meldingen** die jij doet of die over jou gaan (reden, eventuele toelichting, gebruikersnaam op dat moment) | Misbruik tegengaan, een veilige dienst | Gerechtvaardigd belang (1f) | Tot **180 dagen** na afhandeling |
| Verbanning (tijdstip) | Voorkomen dat een verbannen account weer meedoet | Gerechtvaardigd belang (1f) | Zolang het account bestaat |
| Inlogsessies: tijdstip, IP-adres en apparaattype (user agent); tijdstip laatste inlog | Ingelogd blijven; misbruik en inbraak herkennen; uitloggen op alle apparaten | Overeenkomst (1b) en gerechtvaardigd belang (1f) | Tot je uitlogt, je account verwijdert of **180 dagen** na laatste gebruik |
| Tellers tegen misbruik (per account, of per IP-adres als onomkeerbare hash bij registreren) | Te veel verzoeken in korte tijd blokkeren | Gerechtvaardigd belang (1f) | **2 dagen** |
| Beveiligingslogboek van de inlogdienst (inloggen, uitloggen, wachtwoord wijzigen; met IP-adres) | Beveiliging, inbraak onderzoeken | Gerechtvaardigd belang (1f) | **30 dagen** |
| Logboek van verzoeken aan de server (tijdstip, IP-adres, wat er werd opgevraagd) | Beveiliging en storingen | Gerechtvaardigd belang (1f) | **[1 dag (Free) / 7 dagen (Pro)]**, door onze hostingpartij |

**Wat zien anderen?** Andere gebruikers zien alleen je **gebruikersnaam**: je vrienden, wie een vriendverzoek met jou
heeft openstaan, en wie je gebruikersnaam precies intypt. Je **vrienden** zien daarnaast alleen de cijfers die jij
deelt. Niemand ziet je wachtwoord, tijdzone, sessies of meldingen.

**Gerechtvaardigd belang.** Waar we ons daarop baseren (beveiliging, misbruik tegengaan, moderatie), hebben we
afgewogen dat het belang van een veilige dienst zwaarder weegt, omdat het om weinig gegevens gaat die we kort bewaren
en niet voor iets anders gebruiken. Je kunt bezwaar maken (zie 8).

**Geen geautomatiseerde besluiten.** Een filter weigert aanstootgevende gebruikersnamen. Verder nemen we geen
besluiten over je op basis van alleen automatische verwerking; meldingen beoordeelt een mens.

## 5. Waar staan de gegevens en wie helpt ons?

- **Hosting: Supabase** (database, inlogdienst en serverfuncties). De gegevens staan in een datacenter in **Frankfurt,
  Duitsland** (Amazon Web Services, regio eu-central-1). Supabase is onze **verwerker**: zij gebruiken je gegevens
  alleen voor ons. Hun verwerkersovereenkomst (DPA) maakt deel uit van hun voorwaarden.
- **Buiten de EU.** Supabase-bedrijven in **Singapore** (Supabase Pte. Ltd.) en de **Verenigde Staten** (Supabase, Inc.)
  kunnen voor beheer en ondersteuning bij de gegevens. Daarvoor gelden de **standaardcontractbepalingen van de Europese
  Commissie** (art. 46 AVG), die in de verwerkersovereenkomst van Supabase zijn opgenomen. Je kunt een kopie van deze
  waarborgen bij ons opvragen.
- **[Alleen als ingesteld:] Moderatiemelding.** Bij een nieuwe melding sturen we een korte notificatie (reden en de
  gebruikersnaam waarover gemeld is, zonder toelichting) naar **[dienst, bijv. Discord of ntfy]**. [Staat de dienst
  buiten de EU, noem dan land en waarborg. Gebruik je dit niet: verwijder dit punt.]
- **Apple** levert de App Store en TestFlight en is daarvoor zelf verantwoordelijk (zie Apple's privacybeleid). Wij
  krijgen van Apple alleen geanonimiseerde statistieken en, als je dat hebt toegestaan, crashrapporten.
- Alle verbindingen zijn versleuteld (HTTPS). Toegang tot het beheer van de server hebben alleen
  **[namen of rollen, bijv. Alessio]**, met tweestapsverificatie.

## 6. Back-ups

[Kies één, zie invullijst punt 6:]
- *[Free-plan zonder eigen back-ups:]* Onze hostingpartij maakt op ons huidige abonnement geen automatische back-ups
  die wij kunnen terugzetten. Verwijderde gegevens zijn dus direct weg.
- *[Pro-plan of eigen back-ups:]* We maken dagelijks een back-up. Back-ups worden na **[7] dagen** automatisch
  verwijderd. Verwijder je je account, dan staan je gegevens dus nog tot **[7] dagen** in een back-up. Moeten we een
  back-up terugzetten, dan verwijderen we accounts die in de tussentijd verwijderd zijn opnieuw.

## 7. Minimumleeftijd

Een account kan vanaf **16 jaar**. Bij registreren vragen we je dat te bevestigen; we vragen geen geboortedatum. Ben je
jonger, gebruik FocusBlok dan zonder account: alles behalve vrienden en het leaderboard werkt dan gewoon. Merken we dat
een account van iemand jonger dan 16 is, dan verwijderen we het.

## 8. Je rechten

| Recht | Hoe |
|---|---|
| **Inzage en meenemen** (art. 15 en 20) | In de app: *Account > Download mijn gegevens* geeft een JSON-bestand met alles wat de server over je heeft. *Meer > Instellingen > Exporteer mijn gegevens* geeft de gegevens op je telefoon |
| **Corrigeren** (art. 16) | Gebruikersnaam wijzigen in *Account* (max. 1× per 30 dagen). Delen per cijfer aan of uit. Je tijdzone volgt je iPhone. Verkeerde cijfers worden bij de volgende synchronisatie overschreven |
| **Verwijderen** (art. 17) | *Account > Account verwijderen* (met je wachtwoord). Je account, gebruikersnaam, vriendschappen, verzoeken, blokkades, cijfers, sessies en meldingen over jou worden **direct** verwijderd. Meldingen die jij deed blijven zonder jouw naam bestaan tot 180 dagen na afhandeling. Back-ups: zie 6. Gegevens op je telefoon wis je met *Alle gegevens wissen* of door de app te verwijderen |
| **Beperking en bezwaar** (art. 18 en 21) | Mail ons. Bezwaar tegen verwerking op basis van gerechtvaardigd belang (beveiliging, moderatie) |
| **Toestemming intrekken** | Delen van cijfers zet je zelf uit; die cijfers wissen we dan direct |

**Wachtwoord kwijt?** We hebben geen e-mailadres van je, dus we kunnen je wachtwoord niet herstellen en niet
controleren of een account van jou is. Je kunt een nieuw account maken; het oude account verdwijnt automatisch na 24
maanden zonder gebruik. Mail ons gerust; we helpen als we kunnen aantonen dat het account van jou is.

We reageren binnen **een maand**. Om misbruik te voorkomen kunnen we je vragen aan te tonen dat het account van jou is,
bijvoorbeeld door in de app in te loggen. Ben je het niet met ons eens, dan kun je een klacht indienen bij de
**Autoriteit Persoonsgegevens** (autoriteitpersoonsgegevens.nl) of de toezichthouder in je eigen land.

## 9. Beveiliging en datalekken

We nemen passende maatregelen: versleutelde verbindingen, gehashte wachtwoorden, korte inlogtokens, strikte
toegangsregels in de database (elke gebruiker ziet alleen wat hij mag zien), limieten tegen misbruik, beperkte toegang tot
het beheer en automatisch opschonen. Gaat er toch iets mis dat een risico voor jou geeft, dan melden we dat binnen 72 uur
bij de Autoriteit Persoonsgegevens en, als het risico hoog is, ook aan jou (in de app).

## 10. Wijzigingen

Verandert er iets belangrijks, dan zie je de nieuwe versie in de app voordat die ingaat. Elke versie heeft een
versienummer bovenaan deze pagina.

## 11. Contact

**[naam verantwoordelijke]** · FocusBlok (studieproject van Alessio, Isabelle en Ties, Saxion Deventer)
E-mail: **[privacy-e-mailadres]**

---

# Privacy Policy FocusBlok (version with account)

*Version 2026-12 · last updated: [date of publication]*

FocusBlok is an iOS app that blocks distracting apps during study sessions, made by Alessio, Isabelle and Ties as a
student project (Saxion University of Applied Sciences, Deventer, the Netherlands).

## 1. Summary

- **Without an account** everything stays on your iPhone and FocusBlok sends nothing over the internet.
- **An account is optional** and only needed for friends and the leaderboard. You must be **16 or older**.
- With an account our server stores only what that needs: your **username**, a **protected form of your password**,
  your **friends** and only the **numbers you choose to share** (focus minutes, focus XP, streak). Sharing is **off** by
  default.
- We do **not** ask for an email address, real name, date of birth or phone number.
- **Never** sent to the server: which apps you block, your screen time, how often you tried to open a blocked app, your
  tasks, subjects and parking list.
- **No ads, no tracking, no analytics**, and we sell nothing.
- You can **download** and **correct** your data and **delete** your account in the app.

## 2. Who is responsible?

The controller for account data is **[name of controller]**, [town], email **[privacy email]**. Data that only lives
on your iPhone is not processed by us.

## 3. Data on your iPhone

Your optional nickname; study sessions (task, subject, date, times, duration, completed or not); how often you tried to
open a blocked app; parking list notes; block lists, scheduled study times and limits; progress and settings; and, with
an account, your sign-in session (stored in the iOS Keychain on this device only, not synced to iCloud). FocusBlok
cannot see which apps you select (Screen Time only provides encrypted tokens) and does not read your per-app screen time.
Your task name is hidden in notifications and on the shield screen by default.

## 4. Data on the server (account only)

| Data | Purpose | Legal basis (GDPR art. 6) | Retention |
|---|---|---|---|
| Account ID and **username** | Sign in; be recognisable to friends | Contract (1b) | Until you delete your account, or after 24 months without use |
| **Password** (only a one-way bcrypt hash) | Sign in | Contract (1b) | Same |
| Internal sign-in address (`<account ID>@users.focusblok.invalid`, not a real mailbox) | Technical requirement of the sign-in service | Contract (1b) | Same |
| 16+ confirmation (time) and accepted policy version | Show that you confirmed 16+ and which version you saw | Legal obligation (1c), legitimate interest (1f) | Same |
| Time zone, sharing settings, date of last username change | Correct week/month boundaries; remember your choices | Contract (1b) | Same |
| **Focus minutes per day** (only if shared) | Weekly and monthly leaderboard | Contract (1b) | **62 days**; deleted immediately when you stop sharing |
| Total focus minutes, **focus XP**, **streak** (only if shared) | Leaderboard | Contract (1b) | Until you stop sharing or delete your account |
| **Friends**, friend requests, blocked users | Show the leaderboard to the people you choose | Contract (1b) | Until removed; open requests **30 days** |
| Invite code (hash only) | Add friends with a code | Contract (1b) | **7 days** |
| **Reports** you make or that concern you | Prevent abuse | Legitimate interest (1f) | Up to **180 days** after handling |
| Ban (time) | Keep banned accounts out | Legitimate interest (1f) | As long as the account exists |
| Sign-in sessions: time, IP address, device type (user agent); last sign-in | Stay signed in; detect abuse; sign out everywhere | Contract (1b), legitimate interest (1f) | Until sign-out, account deletion, or **180 days** after last use |
| Abuse counters (per account, or a one-way hash of the IP address at registration) | Rate limiting | Legitimate interest (1f) | **2 days** |
| Security log of the sign-in service (with IP address) | Security | Legitimate interest (1f) | **30 days** |
| Server request logs (time, IP address, request) | Security and troubleshooting | Legitimate interest (1f) | **[1 day (Free) / 7 days (Pro)]**, kept by our hosting provider |

Other users only see your **username**; your **friends** also see the numbers you share. A filter rejects offensive
usernames; reports are reviewed by a person. No other automated decision-making takes place.

## 5. Where is the data and who helps us?

- **Hosting: Supabase** (database, sign-in service, server functions), data centre in **Frankfurt, Germany** (AWS
  eu-central-1). Supabase is our **processor** under its Data Processing Addendum.
- Supabase entities in **Singapore** and the **United States** may access data for operations and support. These
  transfers are covered by the European Commission's **Standard Contractual Clauses** (GDPR art. 46), included in
  Supabase's DPA. You can ask us for a copy.
- *[Only if configured:]* new reports trigger a short notification (reason and reported username, no details) to
  **[service]**.
- **Apple** runs the App Store and TestFlight as an independent controller.
- All connections use HTTPS. Only **[names/roles]** can access server administration, with two-factor authentication.

## 6. Backups

*[Choose one:]* Our current hosting plan has no automatic backups that we can restore, so deleted data is gone
immediately. / We make a daily backup that is deleted automatically after **[7] days**; after you delete your account,
your data may remain in a backup for up to **[7] days**. If we ever restore a backup, we delete accounts that were
deleted in the meantime again.

## 7. Minimum age

An account requires you to be **16 or older**; we ask you to confirm this and do not ask for your date of birth. If you
are younger, use FocusBlok without an account. If we learn that an account belongs to someone under 16, we delete it.

## 8. Your rights

- **Access and portability:** *Account > Download my data* (server data, JSON) and *More > Settings > Export my data*
  (data on your phone).
- **Rectification:** change your username in *Account* (once every 30 days); turn sharing on or off per number.
- **Erasure:** *Account > Delete account* (with your password) deletes your account, username, friendships, requests,
  blocks, numbers, sessions and reports about you **immediately**. Reports you made remain without your name until 180
  days after handling. Backups: see 6. Delete data on your phone with *Delete all data* or by removing the app.
- **Restriction and objection:** email us.
- **Lost your password?** We have no email address for you, so we cannot reset it or verify that an account is yours.
  You can create a new account; unused accounts are deleted automatically after 24 months.

We reply within **one month** and may ask you to prove that the account is yours (for example by signing in). You can
lodge a complaint with the Dutch Data Protection Authority (Autoriteit Persoonsgegevens) or your local authority.

## 9. Security and data breaches

Encrypted connections, hashed passwords, short-lived tokens, strict database access rules, rate limits, restricted admin
access and automatic clean-up. If a breach poses a risk to you, we notify the Dutch DPA within 72 hours and, if the risk
is high, you as well (in the app).

## 10. Changes

You will see important changes in the app before they take effect. Each version has a version number at the top.

## 11. Contact

**[name of controller]** · FocusBlok (student project by Alessio, Isabelle and Ties, Saxion Deventer)
Email: **[privacy email]**
