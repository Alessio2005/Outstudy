# App Store-compliance Outstudy

*Bijgewerkt: 5 december 2026 · geldt voor Outstudy 1.x mét de geplande uitbreidingen (account, vriendenleaderboard, nieuw design).*

Deze checklist loopt de [App Review Guidelines](https://developer.apple.com/app-store/review/guidelines/) (versie oktober 2026),
de Apple-documentatie en de AVG na. Per eis staat de **status**, **wat er gedaan is** en **wat Alessio zelf moet doen**
(meestal in App Store Connect). Onderaan staan de **eisen aan de andere onderdelen** (design, leaderboard, backend).

Statussen: ✅ klaar · 🟡 deels / klaar in code maar nog te publiceren · ⏳ wacht op backend of leaderboard · 👤 actie voor Alessio.

Bouwt voort op PR 5 (privacy manifest, wissen, export, privacyverklaring). Dat werk staat in deze branch.

## Overzicht

| # | Eis | Richtlijn / bron | Status |
|---|---|---|---|
| A-1 | Account is optioneel, app werkt volledig zonder | 5.1.1(v) | ⏳ |
| A-2 | Account verwijderen in de app | 5.1.1(v) | ⏳ |
| A-3 | Sign in with Apple alleen nodig bij social login | 4.8 | ✅ besluit |
| A-4 | Wachtwoorden veilig (hashing, autofill) | 5.1.1, AVG art. 32 | ⏳ |
| U-1 | Gebruikersnamen filteren | 1.2 | ✅ code + tests (fase 4, docs/moderatie.md) |
| U-2 | Melden van gebruikers | 1.2 | ✅ getest (block_report.test.sql) |
| U-3 | Blokkeren van gebruikers | 1.2 | ✅ getest (block_report.test.sql) |
| U-4 | Gepubliceerd contactadres + snelle afhandeling | 1.2, 1.5 | 🟡 👤 proces in docs/moderatie.md, namen invullen |
| U-5 | Gebruiksvoorwaarden met nultolerantie | 1.2 | 🟡 👤 |
| C-1 | Geen Schermtijd-gegevens van het toestel af | DPLA Family Controls, 5.1.2 | ✅ code |
| C-2 | Schermtijd-functies niet achter betaalmuur | 4.10 | ✅ |
| P-1 | Privacy manifest bijwerken bij accounts | Required Reason API / privacy manifest | ⏳ (sjabloon klaar) |
| P-2 | App Privacy-labels in App Store Connect | 5.1.1, App Privacy | 👤 |
| P-3 | Privacyverklaring, in de app én in App Store Connect | 5.1.1(i) | 🟡 👤 |
| P-4 | Toestemming en doelbinding | 5.1.1(ii), 5.1.2 | ⏳ |
| G-1 | Minimumleeftijd 16 voor een account | AVG art. 8, UAVG art. 5 | ⏳ |
| G-2 | Bewaartermijnen | AVG art. 5 lid 1e | ⏳ |
| G-3 | Verwerkersovereenkomst hostingpartij, EU-opslag | AVG art. 28, 44 | 👤 |
| G-4 | Rechten van betrokkenen (inzage, export, wissen) | AVG art. 15-20 | 🟡 |
| G-5 | Datalekprocedure en verwerkingsregister | AVG art. 30, 33 | 👤 |
| L-1 | Leeftijdsclassificatie (nieuwe vragenlijst) | Age ratings | ✅ 4+ gecontroleerd (docs/app-store-metadata.md) |
| E-1 | Exportnaleving (encryptie) | Export compliance | ✅ |
| M-1 | Metadata: naam, ondertitel, beschrijving, trefwoorden | 2.3 | 🟡 👤 voorstel NL/EN in docs/app-store-metadata.md |
| M-2 | Ondersteunings-URL | App Store Connect | 🟡 👤 |
| M-3 | Privacybeleid-URL | 5.1.1(i) | 🟡 👤 |
| M-4 | Screenshots | 2.3.3, 2.3.14 | 👤 |
| M-5 | Geen verborgen functies | 2.5.19, 2.3.1 | ✅ |
| R-1 | Review-notities + demo-account | 2.1(a) | 🟡 👤 notities klaar, demo seeden (docs/review-notes.md) |
| T-1 | Toegankelijkheid (VoiceOver, Dynamic Type, contrast) | EAA (vrijwillig), Accessibility Nutrition Labels | ⏳ design |

---

## A. Accounts en inloggen

### A-1 Account is optioneel · ⏳
**Regel.** 5.1.1(v): *"If your app doesn't include significant account-based features, let people use it without a login."*
Outstudy blokkeert apps lokaal; alleen het leaderboard heeft een account nodig.
**Eis.** Alle bestaande functies (blokken, blokkeerlijsten, statistieken, beloningen) blijven werken zonder account.
De app vraagt pas om een account als iemand het leaderboard opent. Geen inlogscherm bij de eerste start.
Persoonsgegevens alleen vragen als ze nodig zijn: e-mail en wachtwoord voor het account, gebruikersnaam voor vrienden.
Geen naam, geboortedatum of telefoonnummer verplicht maken (5.1.1(v) en (x)).
**Alessio.** Niets, behalve controleren bij het testen.

### A-2 Account verwijderen in de app · ⏳
**Regel.** 5.1.1(v) en [Offering account deletion in your app](https://developer.apple.com/support/offering-account-deletion-in-your-app):
- In de app zelf te starten, makkelijk te vinden (bijv. *Account > Account verwijderen*).
- Volledig verwijderen van het account en alle bijbehorende persoonsgegevens; alleen deactiveren is niet genoeg.
- Ook gedeelde content verwijderen: gebruikersnaam, vriendschappen, vriendverzoeken, scores, meldingen die de gebruiker deed
  (meldingen óver iemand mogen geanonimiseerd blijven zolang dat nodig is voor moderatie; zeg dat in de privacyverklaring).
- Niet via e-mail of supportformulier; bevestigen of opnieuw wachtwoord invullen mag.
- Vertel hoe lang het duurt en bevestig als het klaar is.
**Eis.** Backend: `DELETE /account` (na herauthenticatie), wist direct in de database en binnen 30 dagen uit back-ups.
App: knop *Account verwijderen* met uitleg en bevestiging, daarna uitloggen en lokale tokens uit de Keychain wissen.
Lokale studiegegevens blijven staan (die zijn niet van het account); de bestaande knop *Alle gegevens wissen* blijft.
**Alessio.** In de review-notities vermelden waar de knop zit (zie R-1).

### A-3 Sign in with Apple · ✅ besluit
**Regel.** 4.8: een gelijkwaardige privacyvriendelijke inlogdienst (zoals Sign in with Apple) is alleen verplicht als de app
een **third-party of social login** (Google, Facebook enz.) gebruikt voor het hoofdaccount. Niet nodig als de app
*"exclusively uses your company's own account setup and sign-in systems"*.
**Besluit.** Alleen eigen e-mail + wachtwoord → Sign in with Apple niet verplicht. Komt er later Google-login bij, dan
moet Sign in with Apple (of gelijkwaardig) er ook bij. Kies je zelf voor Sign in with Apple, dan moet de backend bij
accountverwijdering de tokens intrekken via de [Sign in with Apple REST API](https://developer.apple.com/documentation/signinwithapplerestapi/revoke-tokens).

**Bijgewerkt (december 2026): Apple én Google zijn er nu.** Outstudy biedt "Doorgaan met Google" aan, dus "Doorgaan met
Apple" staat er altijd naast (standaardknop van Apple, `SignInWithAppleButton`). Het account met gebruikersnaam en
wachtwoord blijft bestaan. Apple en Google geven alleen een vaste ID; we vragen geen naam of e-mailadres (Apple:
`requestedScopes = []`, Google: alleen scope `openid`) en bewaren die niet, dus de privacyverklaring en de labels
(geen Email Address) blijven kloppen. Bij het verwijderen vraagt de app een verse Apple- of Google-login; de server
verwijdert het account en trekt bij Apple het token in (`revoke`). Zie [social-login.md](social-login.md).

### A-4 Wachtwoorden en inlogveiligheid · ⏳
Zie de eisen aan de backend hieronder (Argon2id, TLS, rate limiting, geen wachtwoord in logs).
App: velden met `textContentType(.username)`, `.newPassword`/`.password` zodat iCloud-sleutelhanger werkt; tokens in de
Keychain (`kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly`), nooit in UserDefaults of App Group-bestanden.

---

## U. Gebruikerscontent (vrienden en gebruikersnamen)

**Regel.** 1.2 geldt voor apps waarin gebruikers content maken die anderen zien. Een gebruikersnaam die vrienden in een
leaderboard zien valt daaronder. Verplicht: filter, melden, blokkeren en gepubliceerde contactgegevens. Sinds oktober 2026
geldt: wie na een melding van Apple niet opruimt, kan de Developer Code of Conduct schenden (risico voor het hele account).

### U-1 Filteren · ⏳
Gebruikersnamen: 3–20 tekens, alleen letters, cijfers, `_` en `.`; filter op scheldwoorden en beledigende termen
(NL + EN), op namen die op "Outstudy", "Apple", "admin" of "support" lijken, en op e-mailadressen/telefoonnummers.
Controle **op de server** (de app mag het ook vooraf tonen). Geen vrije tekst anders dan de gebruikersnaam: geen bio,
geen chat, geen profielfoto. Dat houdt het risico en de leeftijdsclassificatie laag.

### U-2 Melden · ⏳
Op elke plek waar een gebruikersnaam van iemand anders staat (leaderboard, vriendverzoek, vriendenlijst): *Meld gebruiker*
met een reden (aanstootgevende naam, intimidatie, anders). Server bewaart de melding; de beheerder krijgt een e-mail.
Afhandeling binnen **24 uur** (dat is de termijn die Apple in de praktijk verwacht): naam resetten of account blokkeren.

### U-3 Blokkeren · ⏳
*Blokkeer gebruiker*: verwijdert de vriendschap, verbergt jullie wederzijds voor elkaar en voorkomt nieuwe vriendverzoeken.
Lijst van geblokkeerde gebruikers in de instellingen met *deblokkeren*. Vriendverzoeken afwijzen zonder dat de ander dat ziet.
Vrienden alleen via wederzijds akkoord; geen openbare zoekfunctie op e-mail (alleen exacte gebruikersnaam of uitnodigingscode).

### U-4 Contactadres · 🟡 👤
In de app (*Over* en *Privacy*) staat nu een link naar de supportpagina [support.md](support.md) en de privacyverklaring
(code: `AppLinks.swift`). Daar moet een e-mailadres staan dat echt gelezen wordt.
**Alessio.** Maak een apart adres (bijv. `focusblok.app@…`), vul het in op de `[e-mailadres invullen]`-plekken in
`docs/privacy.md`, `docs/support.md` en `docs/voorwaarden.md`, en publiceer de pagina's (GitHub Pages, zie M-2).

### U-5 Gebruiksvoorwaarden · 🟡 👤
Concept in [voorwaarden.md](voorwaarden.md): nultolerantie voor beledigende namen en intimidatie, minimumleeftijd 16 voor
een account, melden/blokkeren, verwijderen. Bij het aanmaken van een account moet de gebruiker hiermee akkoord gaan
(vinkje of "Door een account te maken ga je akkoord met …" met link). Apple's standaard-EULA blijft voor de app zelf gelden.
**Alessio.** Laten nalezen (bij twijfel door de opleiding/een jurist) en publiceren.

---

## C. Schermtijd (Family Controls) · ✅ code

### C-1 Geen Schermtijd-gegevens versturen
**Regel.** Het Apple Developer Program License Agreement (sectie over het Family Controls-framework):
*"Device or usage data received through the Family Controls Framework may only be used for providing family controls, or
individual device management. You and Your Application may not share device or usage data received through the Family
Controls Framework … beyond the family controls You provide, or the individual and their device."*
Een leaderboard met vrienden is geen schermtijdbeheer, dus daarvoor mag niets uit Family Controls mee.

**Wat telt als Family Controls-data in Outstudy:**
- Gekozen apps/categorieën/websites (`FamilyActivitySelection`, tokens).
- Pogingen om een geblokkeerde app te openen (komen uit de ShieldAction-extensie).
- Alles wat van DeviceActivity afkomt (limieten bereikt, gebeurtenissen).
- **XP**: bevat een bonus van 20% als er geen pogingen waren, is dus deels afgeleid van Family Controls-data.

**Gedaan.** `Sources/FocusApp/Domain/LeaderboardStats.swift` bouwt de body van `PUT /v1/me/stats` uit het
backend-contract (`/mnt/project-files/backend/api-contract-v1.md`): `timeZone`, `days` (minuten per dag, max. 62 dagen),
`totalFocusMinutes`, `xp` en `streak`. Alles komt uit Outstudy's eigen timer en alleen uit afgeronde blokken.
**`xp` is daarin bewust níet de profiel-XP**: de profiel-XP bevat de bonus van 20% voor blokken zonder pogingen, en die
pogingen zijn Family Controls-data. Voor het leaderboard telt 1 XP per gefocuste minuut. De streak is gebaseerd op minuten
per dag en mag mee. Tests in `LeaderboardStatsTests` falen als er een veld bijkomt of pogingen de cijfers beïnvloeden.

**Eis.** De app stuurt **alleen** `LeaderboardStats` naar `/me/stats`. Toont het leaderboard XP, dan de leaderboard-XP
(zonder bonus), niet de profiel-XP, en noem het in de app bijvoorbeeld "focus-XP". Geen levels, "schone blokken",
app-namen of schermtijd in het leaderboard. De extensies (ShieldAction, ShieldConfiguration, ActivityMonitor) maken nooit
netwerkverbindingen.
**Review-notitie.** Benoem dit expliciet (zie [review-notes.md](review-notes.md)): reviewers van Family Controls-apps letten erop.

### C-2 Geen betaalmuur op Schermtijd
4.10: *"You may not monetize … Screen Time APIs."* Blokkeren moet gratis blijven. Komt er ooit een betaalde functie, dan
niet het blokkeren zelf.

---

## P. Privacy

### P-1 Privacy manifest · ✅ in de code (labels in App Store Connect: 👤 controleren)
De **app**-target heeft een eigen manifest met de verzamelde gegevens (User ID, Contacts, Product Interaction, Other User
Content): `Sources/FocusApp/PrivacyInfo.xcprivacy`. `project.yml` sluit het lege gedeelde manifest
(`Sources/Shared/PrivacyInfo.xcprivacy`) uit voor de app, zodat er één manifest per bundel is; de extensies en de widget
houden het lege bestand, want zij verzamelen niets. Dit klopt met de Release-build, die een Supabase-URL heeft. De labels in
App Store Connect moeten hiermee gelijk zijn (zie [privacy/app-privacy-labels.md](privacy/app-privacy-labels.md) tabel 1).
Het oude sjabloon staat nog in [compliance/PrivacyInfo-met-account.xcprivacy](compliance/PrivacyInfo-met-account.xcprivacy).
Voegt de backend-thread een SDK toe (Firebase, Supabase-SDK, Sentry …), dan moet die SDK een eigen manifest + signature
hebben (Apple's lijst [commonly used SDKs](https://developer.apple.com/support/third-party-SDK-requirements/)).
Keychain en URLSession zijn geen Required Reason API's.
Gecontroleerd en uitgewerkt (incl. `project.yml`-excludes en supabase-swift-manifest): [privacy/app-privacy-labels.md](privacy/app-privacy-labels.md) §3.

### P-2 App Privacy-labels · 👤
Zie [app-store-privacy.md](app-store-privacy.md), deel 2 (met account). Supabase-versie (v2, geen e-mail): User ID (gebruikersnaam
en account-ID), Contacten (vriendenlijst = sociale graaf), Productinteractie (focusminuten per dag, totaal, focus-XP,
streak), Other User Content (toelichting bij meldingen). Geen e-mailadres zolang er geen e-mail is. Details en verschil met
App Store Connect: [privacy/app-privacy-labels.md](privacy/app-privacy-labels.md). Alles
*App Functionality*, *Linked to the user*, **geen** tracking. Zolang de versie zonder account in de winkel staat: *Data Not
Collected*. **Ingevuld op 5 december 2026 maar nog NIET gepubliceerd**: publiceer pas (App Privacy > Publish) als de versie
met account wordt ingediend, en vul eerst de Privacy Policy URL in.

### P-3 Privacyverklaring · 🟡 👤
`docs/privacy.md` klopt voor de huidige app. Voor de versie met account staat een concept klaar in
[privacy/privacyverklaring-account.md](privacy/privacyverklaring-account.md): welke gegevens, doel, grondslag, bewaartermijn, verwerker,
doorgifte, rechten, minimumleeftijd. Vervang `privacy.md` door die tekst in dezelfde release als het account.
In de app staat een link naar de online verklaring (*Profiel > Privacy > Volledige privacyverklaring* en *Over*).
**Alessio.** Invullijst in [privacy/README.md](privacy/README.md#invullijst) afwerken, publiceren (na akkoord), URL invullen in App Store Connect (*App Privacy >
Privacy Policy URL*).

### P-4 Toestemming en doelbinding · ⏳
- Leaderboard-deelname is een bewuste keuze: bij het maken van een account uitleg "Je vrienden zien je gebruikersnaam en je
  focusminuten van deze week". Schakelaar *Score delen met vrienden* (standaard aan bij een account, uit te zetten).
- Geen tracking, geen advertenties, geen analytics-SDK → geen App Tracking Transparency-prompt nodig.
- Push-meldingen voor vriendverzoeken: optioneel; functies mogen er niet van afhangen (5.1.2(i)).
- Geen contactenlijst uploaden om vrienden te vinden (5.1.2(iv)/(v)); vrienden via gebruikersnaam of uitnodigingslink.

---

## G. AVG (Nederlandse gebruikers)

### G-1 Minimumleeftijd · ⏳
Nederland: digitale toestemmingsleeftijd **16 jaar** (UAVG art. 5). Outstudy is bedoeld voor studenten.
**Besluit-advies.** Account en leaderboard vanaf 16 jaar: bij registratie een verplicht vinkje *"Ik ben 16 jaar of ouder"*
(geen geboortedatum opslaan, dataminimalisatie). Jonger? Dan de app zonder account gebruiken. Opnemen in voorwaarden en
privacyverklaring. De grondslag voor het account is *uitvoering van de overeenkomst* (art. 6 lid 1b), niet toestemming;
de leeftijdsgrens maakt het toch eenvoudig en veilig. Apple's Declared Age Range API is voor Nederland (nog) niet verplicht.

### G-2 Bewaartermijnen · ⏳
| Gegeven | Termijn |
|---|---|
| Account (e-mail, gebruikersnaam, wachtwoordhash) | tot verwijdering; na **24 maanden** inactiviteit automatisch verwijderd (30 dagen vooraf een e-mail) |
| Focusminuten per dag | **62 dagen**, daarna automatisch gewist (backend doet dit al) |
| Totaal, focus-XP, streak | tot je delen uitzet (dan direct gewist) of je account verwijdert |
| Vriendschappen, verzoeken, blokkades | tot verwijdering door gebruiker of account; openstaande verzoeken na 30 dagen weg |
| Meldingen (rapporten) | 6 maanden na afhandeling |
| Serverlogs (IP-adres) | maximaal 14 dagen |
| Back-ups | maximaal 30 dagen (verwijderde accounts verdwijnen dus binnen 30 dagen ook daaruit) |

### G-3 Verwerkersovereenkomst en hosting · 👤
De hostingpartij (bijv. Supabase, Firebase, Hetzner, Fly.io) verwerkt persoonsgegevens namens jullie:
- Kies een **EU-regio** (bijv. Frankfurt of Amsterdam) zodat er geen doorgifte buiten de EER nodig is.
- Sluit de **verwerkersovereenkomst (DPA)** af; bij de meeste partijen is dat een klik in het dashboard of onderdeel van de
  voorwaarden. Bewaar een kopie (pdf) bij het project.
- E-mailverzending (wachtwoord-reset): ook een verwerker (bijv. Postmark, Resend, Brevo) met DPA en EU-opslag waar mogelijk.
- Noem alle verwerkers in de privacyverklaring.

### G-4 Rechten · 🟡
Inzage/export: lokaal bestaat al export (PR 5). Voor serverdata: *Account > Download mijn gegevens* (JSON van e-mail,
gebruikersnaam, vrienden, scores) of op verzoek per e-mail binnen 1 maand. Wissen: A-2. Corrigeren: gebruikersnaam en
e-mail wijzigen in de app.

### G-5 Administratie · 👤
Klein **verwerkingsregister** (één A4: welke gegevens, doel, grondslag, termijn, verwerkers) en een **datalekprocedure**
(melden bij de Autoriteit Persoonsgegevens binnen 72 uur als er risico is). Sjabloon: [AP-website](https://www.autoriteitpersoonsgegevens.nl).
Wie is verwerkingsverantwoordelijke? Nu de drie makers als studieproject; noem dat zo in de verklaring.

---

## L. Leeftijdsclassificatie · 👤

Apple's vragenlijst is vernieuwd (klassen 4+, 9+, 13+, 16+, 18+; antwoorden verplicht sinds 31 januari 2026).
Advies voor Outstudy **met** vriendenleaderboard:

| Vraag | Antwoord |
|---|---|
| Alle inhoudscategorieën (geweld, seks, drugs, gokken, angst, grof taalgebruik, medisch) | Geen |
| Parental Controls (in-app controls) | Nee (Outstudy is zelfbeheer, geen ouderfunctie) |
| Age Assurance | Nee (alleen een vinkje 16+, geen leeftijdscontrole) |
| Unrestricted Web Access | Nee |
| User-Generated Content | **Ja** (gebruikersnamen zichtbaar voor vrienden) |
| Messaging and Chat | Nee (er is geen chat; zo houden) |
| Social Media | Nee (geen feed, geen likes/reacties, alleen wederzijdse vrienden) |
| Advertising | Nee |
| Contests | **Infrequent** (vriendenleaderboard = wedstrijd om ranglijst volgens Apple's definitie) |
| Loot boxes / gambling / simulated gambling | Nee |
| Health or Wellness Topics | Nee. **Met Apple Health (energiewoord uit slaap) opnieuw bekijken**: waarschijnlijk *Infrequent*; controleer bij het indienen welke leeftijdsklasse daaruit komt |

Uitkomst naar verwachting **4+** (UGC valt in de 4+-klasse volgens Apple's tabel). Wil je het voorzichtiger, dan mag je
handmatig een hogere klasse kiezen; dat is niet verplicht. Komt er chat of een openbare feed bij, dan opnieuw invullen
(Social Media = 13+).
**Ingevuld op 5 december 2026** (met Alessio's akkoord, zo als in deze tabel): uitkomst **4+** in 172 landen (Brazilië A6,
Korea ALL, Vietnam 00+); Apple meldt dat de app niet in Afghanistan en Marokko verkocht wordt. Verandert de app (chat,
feed), dan opnieuw invullen via App Information > Age Ratings > Edit.

## E. Exportnaleving · ✅
`ITSAppUsesNonExemptEncryption = false` (PR 4) blijft juist: HTTPS via `URLSession`, Keychain en wachtwoord-hashing op de
server vallen onder vrijgestelde encryptie ([Apple](https://developer.apple.com/documentation/security/complying-with-encryption-export-regulations)).
Alleen als de app zelf eigen encryptie gaat doen (bijv. end-to-end met een eigen algoritme) opnieuw beoordelen.

---

## M. Metadata en productpagina · 👤

### M-1 Teksten
- **Naam** (max. 30): `Outstudy – studeer zonder afleiding` is te lang; bijvoorbeeld `Outstudy`.
- **Ondertitel** (max. 30): `Telefoonvrij studeren` .
- **Beschrijving**: noem dat Schermtijd-toestemming nodig is, dat blokken lokaal werken, dat een account **optioneel** is
  (alleen voor het vriendenleaderboard) en dat Outstudy geen schermtijd met vrienden deelt.
- **Trefwoorden** (max. 100 tekens, komma's, geen spaties nodig, geen merknamen van anderen zoals Instagram/TikTok).
- Geen prijzen, "gratis" of "#1" in afbeeldingen (2.3.14, sinds oktober 2026). Geen Apple-logo's of iPhone-frames met
  Apple-merk zonder hun richtlijnen.
- **Categorie**: Productiviteit (primair), Onderwijs (secundair).
- **Copyright**: `2026 Alessio, Isabelle en Ties`.

### M-2 Ondersteunings-URL · 🟡
[support.md](support.md) staat klaar (FAQ, contact, account verwijderen, melden). Wordt na publicatie
`https://alessio2005.github.io/Outstudy/support` (dezelfde URL als in de app, `AppLinks.swift`).
**Alessio.** Akkoord geven om `docs/` via GitHub Pages te publiceren (repo is publiek; Settings > Pages > Branch `main`,
map `/docs`), daarna de URL invullen bij *App Information > Support URL*. Werkt de URL niet, dan wordt de app afgekeurd (2.1).

### M-3 Privacybeleid-URL · 🟡
Idem: `https://alessio2005.github.io/Outstudy/privacy`.

### M-4 Screenshots
- Alleen iPhone: upload de **6,9-inch** set (1320 × 2868 of 1290 × 2796 px, staand, PNG/JPEG zonder transparantie),
  3 tot 10 stuks. Kijk in App Store Connect of er nog een tweede verplichte maat bij staat.
- Echte schermen van de **nieuwe** versie (na het design-werk), geen mock-ups van functies die er niet zijn (2.3.3).
- Leaderboard-screenshot met **verzonnen** gebruikersnamen (geen echte vrienden zonder toestemming).
- Geen prijzen of acties in de afbeeldingen (2.3.14).

### M-6 Talen / Languages · 🟡 👤
**NL.** De app is vertaald in 8 talen: Nederlands, Engels, Duits, Frans, Spaans, Italiaans, Portugees (Brazilië) en
Turks. Dat staat in `CFBundleLocalizations`, dus de App Store toont die talen op de productpagina. Apple eist dan
**geen** vertaalde productpagina, maar het helpt wel: zet in App Store Connect per taal een naam, ondertitel, beschrijving
en trefwoorden (voorstellen in [localization.md](localization.md#app-store-teksten--app-store-metadata)). De
privacyverklaring is Nederlands en Engels; voor de andere talen is de Engelse versie de officiële. Screenshots per taal
zijn optioneel (zonder eigen set gebruikt Apple de primaire taal).
**Alessio.** Pas na akkoord: talen toevoegen in App Store Connect en teksten invullen. Claude verandert daar niets zonder toestemming.

**EN.** The app ships in 8 languages (nl, en, de, fr, es, it, pt-BR, tr), declared in `CFBundleLocalizations`, so the
App Store lists them. Apple does **not** require a localized product page, but adding name, subtitle, description and
keywords per language (proposals in [localization.md](localization.md)) improves search. The privacy policy is available
in Dutch and English; English is the reference version for all other languages. Per-language screenshots are optional.

### M-5 Geen verborgen functies · ✅
2.5.19 (nieuw, oktober 2026): geen verborgen, slapende of ongedocumenteerde functies. De debug-/testfuncties mogen niet in
de release-build zitten; feature flags die het leaderboard pas later aanzetten zijn riskant → leaderboard pas meesturen
als het af is en in de review-notities beschrijven.

---

## R. App Review · 🟡 👤
Sjabloon: [review-notes.md](review-notes.md). Bevat stappen voor Schermtijd-toestemming, een **demo-account** met twee
demovrienden en scores, en de uitleg over C-1.
**Alessio.** Demo-account aanmaken op de productie-backend (die moet aan staan tijdens review, 2.1(a)), gegevens invullen
bij *App Review Information > Sign-in required*, notities plakken.

## T. Toegankelijkheid · ⏳ design
De **European Accessibility Act** geldt sinds 28 juni 2025 voor o.a. e-commerce, bank- en vervoersdiensten; een
studieapp zonder verkoop valt daar waarschijnlijk niet onder, en micro-ondernemingen zijn voor diensten vrijgesteld.
Apple vraagt wel **Accessibility Nutrition Labels** (nu vrijwillig, later verplicht). Doel: alle onderstaande labels
eerlijk op *ja* kunnen zetten: VoiceOver, Larger Text, Dark Interface, Differentiate Without Color Alone, Sufficient
Contrast, Reduced Motion. Zie de eisen aan design.
**Alessio.** Na het design-werk: App Store Connect > Accessibility, alleen aanvinken wat getest is.

---

## Eisen aan de andere onderdelen

### Aan de backend
*Getoetst aan contract v1 (5 december 2026): punten 1–8, 10 en 12 zitten erin. Open: 9 (hostingkeuze + DPA), 11 (demo-account)
en de moderatiemailbox van 10.*

1. **Wachtwoorden**: Argon2id (of bcrypt cost ≥ 12) met unieke salt; nooit loggen; minimaal 8 tekens, controle tegen
   gelekte wachtwoorden (bijv. k-anonimiteit HIBP) is een plus. Of gebruik de auth van de hostingpartij (Supabase Auth,
   Firebase Auth) die dit al goed doet.
2. **Transport**: alleen HTTPS (TLS 1.2+), geen ATS-uitzonderingen in Info.plist.
3. **Sessies**: kortlevende access token + refresh token, intrekbaar bij uitloggen/wachtwoordwijziging/verwijderen.
4. **Rate limiting** op inloggen, registreren, wachtwoord-reset en vriendverzoeken; generieke foutmelding ("e-mail of
   wachtwoord onjuist") tegen account-enumeratie.
5. **Endpoints**: `DELETE /me` (alles wissen, A-2), `GET /me/export` (G-4), `POST /reports`, `POST/DELETE /blocks`,
   `PUT /me/stats` die onbekende velden weigert (zo kan er geen Schermtijd-data meeliften). ✅ In contract v1.
6. **Autorisatie**: scores alleen zichtbaar voor wederzijdse vrienden (bij Supabase: Row Level Security aan op álle tabellen).
7. **Gebruikersnaamfilter** op de server (U-1); unieke namen, hoofdletterongevoelig.
8. **Bewaartermijnen** uit G-2 als geplande opschoontaak.
9. **Hosting** in de EU met verwerkersovereenkomst (G-3); geen analytics of crash-SDK van derden zonder overleg.
10. **Moderatie**: meldingen naar een beheerdersmailbox, mogelijkheid om een naam te resetten of account te blokkeren.
11. **Demo-account** voor App Review dat niet verloopt (R-1).
12. **Minimumleeftijd 16**: registratie-API weigert zonder bevestiging (G-1); geen geboortedatum opslaan.

### Aan het leaderboard / de vriendenfunctie (app)
1. Alleen `LeaderboardStats` uploaden (C-1); XP alleen als focus-XP zonder pogingenbonus; **geen levels, pogingen of
   schone blokken** in vergelijking met vrienden. Delen staat per cijfer standaard **uit** (contract: `sharing`).
2. App volledig bruikbaar zonder account; account pas bij openen van het leaderboard (A-1).
3. Registratie: gebruikersnaam, wachtwoord (min. 12 tekens), e-mail optioneel, vinkje 16+ (`isAtLeast16`), akkoord
   privacyverklaring/voorwaarden met link (`acceptedPrivacyVersion`), uitleg wat vrienden zien.
4. *Account*-scherm: gebruikersnaam/e-mail wijzigen, uitloggen, *Download mijn gegevens*, **Account verwijderen** (A-2),
   schakelaar *Score delen met vrienden*, lijst *Geblokkeerde gebruikers*.
5. Bij elke andere gebruiker: **Meld** en **Blokkeer** (U-2, U-3), ook in vriendverzoeken.
6. Vrienden alleen via exacte gebruikersnaam of uitnodigingslink, wederzijds akkoord; geen contactenimport.
7. Tokens in de Keychain; `textContentType` voor wachtwoord-autofill (A-4).
8. Geen chat, bio of profielfoto (houdt 1.2-risico en leeftijdsclassificatie laag).
9. Geen prijzen of beloningen met geldwaarde voor de winnaar (anders gelden de wedstrijdregels van 5.3).

### Aan het design
1. **Dynamic Type**: alle tekst via tekststijlen (`.body`, `.title` …), geen vaste `.system(size:)`. De grote timer in
   `ActiveSessionView` met `@ScaledMetric` of `.largeTitle` + `minimumScaleFactor`. Testen op de grootste toegankelijkheidsmaat.
2. **VoiceOver**: decoratieve afbeeldingen `.accessibilityHidden(true)`; knoppen met alleen een icoon een `accessibilityLabel`;
   timer en voortgangsring met `accessibilityValue` ("nog 12 minuten"); grafiek in Inzicht met een samenvatting.
3. **Contrast**: minimaal 4,5:1 voor tekst, 3:1 voor grote tekst en iconen; ook in donkere modus. Systeemkleuren gebruiken.
4. **Niet alleen kleur**: status (af / gestopt, ranglijstpositie) ook met tekst of icoon.
5. **Reduce Motion**: animaties uit of vervangen door fade als `accessibilityReduceMotion` aan staat.
6. **Raakvlakken** minimaal 44 × 44 pt.
7. Privacy-, voorwaarden- en supportlinks bereikbaar laten (nu in *Profiel > Privacy* en *Over*); account verwijderen
   vindbaar in *Account*.
8. App-icoon en screenshots zonder prijzen of tekst als "gratis" (2.3.14).

---

## Bronnen (gecontroleerd 5 december 2026)
- [App Review Guidelines](https://developer.apple.com/app-store/review/guidelines/) (1.2, 2.1, 2.3, 2.5.19, 4.8, 4.10, 5.1.1, 5.1.2, 5.1.4, 5.3)
- [Offering account deletion in your app](https://developer.apple.com/support/offering-account-deletion-in-your-app)
- [Age ratings values and definitions](https://developer.apple.com/help/app-store-connect/reference/age-ratings) en [Age Rating Updates](https://developer.apple.com/support/upcoming-requirements/requirement-20260131a)
- [Age requirements Brazil/Australia/Singapore/Utah/Louisiana](https://developer.apple.com/news/?id=f5zj08ey) (niet van toepassing op NL)
- [Complying with encryption export regulations](https://developer.apple.com/documentation/security/complying-with-encryption-export-regulations)
- [Accessibility Nutrition Labels](https://developer.apple.com/help/app-store-connect/manage-app-accessibility/overview-of-accessibility-nutrition-labels)
- [Screenshot specifications](https://developer.apple.com/help/app-store-connect/reference/screenshot-specifications)
- Family Controls-clausule uit het DPLA, geciteerd in [Apple Developer Forums 756546](https://developer.apple.com/forums/thread/756546)
- Wijzigingen oktober 2026: [9to5Mac](https://9to5mac.com/2026/10/16/apples-new-app-store-rules-crack-down-on-ai-nudification-and-bait-and-switch-apps/)
- AVG / UAVG art. 5 (toestemmingsleeftijd 16), [Autoriteit Persoonsgegevens](https://www.autoriteitpersoonsgegevens.nl)

*Dit is geen juridisch advies; laat de voorwaarden en privacyverklaring bij twijfel nalezen.*
