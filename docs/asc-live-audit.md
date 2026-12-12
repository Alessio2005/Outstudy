# App Store Connect: live audit (alleen lezen)

Gelezen op **12 december 2026** in de ingelogde App Store Connect van Alessio (app-ID `6843342337`, bundle-ID
`nl.focusapp.focus`, SKU `focusblok-ios`). Er is **niets gewijzigd, opgeslagen of ingediend**.
Aanbevolen waarden zijn voorstellen: pas niets aan zonder goedkeuring van Alessio voor die exacte stap.

Niet in dit document: het wachtwoord van het review-demoaccount en het telefoonnummer en e-mailadres in de
review-contactgegevens. Die staan wel live in App Store Connect (zie punt 9 in de tabel).

Deze audit hoort bij het playbook in `docs/app-store-connect-growth.md` (andere thread). Waar dit document en het
playbook verschillen, wint dit document voor wat **nu live staat**.

## 0. Wijzigingen die daarna zijn doorgevoerd (12 december 2026, op verzoek van Alessio)

Alles hieronder is **opgeslagen als concept** in App Store Connect. Er is **niets ingediend** bij App Review en er is
niets live. De tabellen verderop beschrijven de toestand **vóór** deze wijzigingen, tenzij anders vermeld.

| Wat | Nieuwe waarde |
|---|---|
| Keywords NL | `studeren,student,pomodoro,blokkeren,schermtijd,concentratie,huiswerk,tentamen,timer,afleiding` ("focus" vervangen door "student": "focus" staat al in de naam) |
| Keywords EN | `study,student,pomodoro,app blocker,screen time,concentration,homework,exam,timer,distraction` |
| Keywords FR | `réviser,étudiant,pomodoro,bloquer apps,temps d'écran,concentration,devoirs,examen,minuteur` |
| Keywords IT | `studiare,studente,pomodoro,bloccare app,tempo di utilizzo,concentrazione,compiti,esame,timer` |
| Beschrijving (8 talen) | Eén alinea "Apple Gezondheid (optioneel)" onderaan toegevoegd: alleen lezen, slaap en stappen, data blijft op de iPhone, geen medisch hulpmiddel (richtlijn 2.5.1). **Geen Plus-tekst en geen prijs**, omdat Plus nog niet is ingediend. |
| Review-notities | Secties *Sign-in options* (Apple en Google) en *Apple Health* uit `docs/review-notes.md` toegevoegd. Wachtwoord en contactgegevens ongewijzigd. |
| Vrijgave | Van "automatisch na goedkeuring" naar **handmatig vrijgeven**. |
| Abonnementsgroep | `Outstudy Plus` (groep-ID 22695945). Weergavenaam "Outstudy Plus" in 8 talen, appnaam standaard. |
| `nl.focusapp.focus.plus.yearly` | Apple-ID 6846428366, 1 jaar, **€ 24,99** (basis Nederland), automatische omrekening naar 175 landen, **gratis proef van 2 weken** voor alle 175 landen vanaf 12 dec 2026 zonder einddatum. Weergavenaam en beschrijving in 8 talen, review-notitie ingevuld. Family Sharing uit. |
| `nl.focusapp.focus.plus.monthly` | Apple-ID 6846429451, 1 maand, **€ 3,99** (basis Nederland), 175 landen, geen proef. Weergavenaam en beschrijving in 8 talen, review-notitie ingevuld. Family Sharing uit. |

Let op:

- **Productcodes zijn definitief.** Een product-ID kan na verwijderen niet opnieuw worden gebruikt.
- **Niveaus:** jaar staat op niveau 1 en maand op niveau 2 (dus maand naar jaar is een upgrade). `docs/plus.md` noemt
  "hetzelfde niveau"; ik heb het Apple-standaardgedrag gelaten. Pas aan als je liever gelijke niveaus wilt.
- **Automatische omrekening:** Apple rekent de € 24,99 zelf om. Voorbeelden uit het overzicht: Verenigde Staten
  $ 22,99, Canada CAD 29,99, Australië AUD 39,99. Dat zijn Apples prijspunten, geen gekozen optimum. Controleer ze per land.
- **Later toegevoegd (12 dec, na akkoord van Alessio):** *Billing Grace Period* aan, 16 dagen, alle verlengingen,
  productie en sandbox. Appprijs **gratis** (basis Nederland, EUR 0,00). Beschikbaarheid **174 landen, zonder
  China-vasteland** (de China-compliance staat nog op "Missing Info"). Het abonnement is wel in 175 landen ingesteld; dat is
  onschadelijk zolang de app zelf niet in China staat.
- **Business gecontroleerd (alleen lezen):** Paid Apps Agreement en Free Apps Agreement actief, Rabobank-rekening en beide
  belastingformulieren actief, DSA-handelaarsstatus "In Review". **DAC7 staat op "Missing Info"** en moet Alessio zelf invullen.
- **Later toegevoegd (12 dec, op verzoek van Alessio):** *Content Rights* = "geen content van derden" (de repo bevat
  geen licentieplichtige content van anderen; gebruikersnamen in de ranglijst zijn content van de gebruikers zelf).
  Screenshots uit de branch `design-screenshots` (bare simulatorbeelden van `main`, 1206 x 2622): **8 per taal voor NL, EN en DE**,
  in de volgorde Vandaag, Nieuw studieblok, Actief blok, Resultaat, Voortgang, Plannen, Widget en Live Activity, Samen. Het
  beeld "Tentamens" (15) is weggelaten omdat het identiek is aan Vandaag. **FR, ES, IT, PT-BR en TR hebben nog geen eigen
  screenshots**; ze tonen wellicht de Nederlandse set (niet bevestigd). Het blokkeerscherm ontbreekt, omdat dat niet in de
  simulator te maken is. Het paywallbeeld (EN, € 24,99, € 3,99, 14 dagen gratis) staat als reviewscreenshot bij beide abonnementen.
- **Nog open voor Alessio:** DAC7, build koppelen en indienen. De screenshots zijn werkbaar maar kaal (geen bijschriften):
  zie `docs/aso-strategy.md` (PR 48) §8 voor de verkoopversie.

## 1. Belangrijkste conclusies

1. **Plus kan nog niet gekocht worden.** Er bestaat geen abonnementsgroep, geen abonnement en geen in-app-aankoop
   in App Store Connect. De repo (`docs/plus.md`, `StoreKit/Outstudy.storekit`) gaat uit van
   `nl.focusapp.focus.plus.yearly`, `.monthly` en later `.yearly.b`. Die bestaan live niet.
2. **De eerste in-app-aankoop moet samen met een nieuwe appversie worden ingediend** (tekst van Apple op de pagina
   *In-App Purchases*). Maak je de abonnementen pas na het indienen van 1.0, dan komt Plus pas met een update.
3. **Versie 1.0 staat op "Prepare for Submission"**, zonder gekoppelde build, terwijl TestFlight al builds tot en met
   build 17 heeft (1.0.0). Nog niets is naar App Review gestuurd.
4. **Prijs en beschikbaarheid zijn niet ingesteld** (*Add Pricing* en *Set Up Availability* staan nog open).
5. **Digital Services Act (handelaarsstatus) staat op "Set Up"**, dus waarschijnlijk niet afgerond. Dat kan de
   beschikbaarheid in de EU raken.
6. **Analytics bestaat nog niet** ("currently unavailable for Analytics"), logisch zolang de app niet live is.
   Meten in de eerste weken moet dus uit de app zelf of uit TestFlight komen.

## 2. Live waarde tegenover aanbevolen waarde

| Onderdeel | Live waarde | Aanbeveling | Prioriteit |
|---|---|---|---|
| Naam | `Outstudy: Focus vs Friends` (26 tekens, in alle 8 talen gelijk) | Behouden. Wel bewust kiezen: "Focus" en "Friends" zijn zoekwoorden in de naam en hoeven niet in het keywordveld. | laag |
| Ondertitel NL | `Studeer meer dan je vrienden` (28) | Werkt als sociale belofte, maar bevat weinig zoekwoorden. Test een variant met zoekintentie (bijv. "Apps blokkeren om te studeren", max. 30 tekens) via Product Page Optimization of bij de volgende versie. | middel |
| Ondertitel EN | `Focus more than your friends` | Idem. `docs/app-store-metadata.md` noemt nog `Study without distractions`: docs en live verschillen. | middel |
| Ondertitels overig | FR `Révise plus que tes amis`, DE `Lern mehr als deine Freunde`, IT `Studia più dei tuoi amici`, PT-BR `Estude mais que seus amigos`, ES `Estudia más que tus amigos`, TR `Arkadaşlarından çok çalış` | Zelfde afweging als NL. Kies één lijn en werk de docs bij. | middel |
| Primaire taal | Nederlands | Behouden zolang NL de hoofdmarkt is. Let op: de EN-versie is de enige die in de VS-winkel zoekt; zie keywords. | laag |
| Gelokaliseerd | 8 talen: NL (primair), EN-US, FR, DE, IT, PT-BR, ES-ES, TR. Alle velden gevuld. | Klopt met de repo. Controle van de vertaalkwaliteit en van de EN-GB/EN-AU-dekking (nu valt EN-US terug) is niet gedaan. | laag |
| Keywords NL | `studeren,focus,pomodoro,blokkeren,schermtijd,concentratie,huiswerk,tentamen,timer,afleiding` (91 van 100) | "focus" staat al in de naam: vervangen door een nieuw zoekwoord (bijv. "studie" of "leren"). Geen komma-spaties gebruiken. | middel |
| Keywords EN | `study,focus,pomodoro,app blocker,screen time,concentration,homework,exam,timer,distraction` (90 van 100) | "focus" dubbel met de naam. Vervangen. | middel |
| Keywords FR/DE/IT/PT/ES/TR | 85 tot 90 van 100 tekens gebruikt | Vijf tot vijftien tekens ongebruikt in elke taal. Vul aan met een concreet woord. De repo noemt 93/100 voor EN: de repo en live verschillen. | laag |
| Promotietekst NL | 71 van 170 tekens: `Zet afleidende apps op slot, studeer in blokken en kijk wie deze week de meeste focusminuten haalt.` | Ruimte over. Dit veld mag je zonder nieuwe versie wijzigen: ideaal om later Plus of tentamenmodus te testen. | laag |
| Beschrijving NL/EN | ~1000 tekens, noemt blokken, vrienden, privacy. **Noemt Plus, tentamenmodus, Apple Health en widgets niet.** | Zodra Plus bestaat: abonnementsregel onderaan (prijs, duur, automatisch verlengen, links naar voorwaarden en privacy) zoals in `docs/plus.md` stap 8. Apple Health-koppeling noemen (`docs/review-notes.md`, richtlijn 2.5.1). | hoog (bij Plus) |
| Support-URL | `https://alessio2005.github.io/focus-ios/support` (alle talen) | Pad `focus-ios` wijkt af van de reponaam Outstudy. Controleer dat de pagina bereikbaar is en dat de naamgeving klopt. | middel |
| Marketing-URL | leeg | Optioneel. Een eenvoudige landingspagina helpt voor externe campagnes. | laag |
| Privacybeleid-URL | `https://alessio2005.github.io/focus-ios/privacy` | Zelfde pad-opmerking. Controleer bereikbaarheid. | middel |
| Copyright | `2026 Alessio, Isabelle en Ties` | De docs noemen `2026 Alessio [achternaam]`. Kies één juridisch correcte vorm. | laag |
| Versie | `1.0` | Passend bij build 1.0.0. | n.v.t. |
| Build | **Geen build gekoppeld**. TestFlight: builds 1, 8, 9, 16 en 17 (build 9 goedgekeurd voor testers, de rest "Ready to Submit"). | Koppel pas een build nadat de abonnementen zijn aangemaakt en de metadata klopt. | hoog |
| Screenshots en app-previews | **Niet kunnen vaststellen.** De sectie was niet zichtbaar in de pagina die ik kon lezen. Alleen het optionele headerbeeld ("0 of 1 Header Asset") is leeg. | Alessio moet dit zelf kijken in de versiepagina. Verplicht om in te dienen. | hoog |
| Categorie | Primair *Productiviteit*, secundair *Onderwijs* | Klopt met `docs/app-store-metadata.md`. Overweeg om te testen of *Onderwijs* als primair beter zichtbaar is bij studenten. Dit is een aanname, geen meting. | laag |
| Leeftijdsclassificatie | 4+ wereldwijd, met regionale afwijkingen (Brazilië, Zuid-Korea, Vietnam). Details niet geopend. | Repo adviseert controle van *Messaging and Chat* en *Social Media* (`docs/review-notes.md` sectie 1). Niet geverifieerd. | middel |
| Content Rights | **Niet ingesteld** ("Set Up Content Rights Information") | Invullen vóór indienen. | middel |
| Licentie | Apple's standaardlicentie | Prima. | n.v.t. |
| Encryptiedocumentatie | Niet geüpload | Review-notities zeggen "HTTPS only (exempt)". Controleer of `ITSAppUsesNonExemptEncryption` in de Info.plist staat (niet in App Store Connect na te gaan). | laag |
| App Store-servernotificaties | Productie- en sandbox-URL **niet ingesteld** | Zonder server blijft verlengings- en opzegdata beperkt tot wat de app zelf ziet (`PlusStore`). Voor retentieanalyse is een eigen endpoint nuttig. | middel |
| Vrijgave | "Automatically release this version" na goedkeuring (datum-invoerveld toont 12 dec 2026 14:00, niet de gekozen optie) | Kies *handmatig* tot abonnementen, prijzen en screenshots kloppen. Dan bepaal jij het moment. | middel |
| App Review: inloggen | Vereist = ja, gebruikersnaam `review_demo`, wachtwoord ingevuld | Klopt met `docs/review-notes.md`. | n.v.t. |
| App Review: contact | Voornaam, achternaam, telefoon en een **studentenmailadres van Saxion** ingevuld | Vervang het schoolmailadres door een adres dat niet verloopt: Apple gebruikt dit bij problemen. | middel |
| App Review: notities | ~2.450 tekens Engels. Beschrijft blokkeren testen, optioneel account, demo-vrienden, verwijderen, melden, Screen Time-data. **Noemt Plus, abonnementen, Apple Health en inloggen met Apple of Google niet.** | Voeg toe hoe de reviewer Plus test (sandbox, kooppad, herstellen) en de Apple Health-koppeling. Docs en memory van het project noemen ook Apple/Google-login als ontbrekend. | hoog (bij Plus) |

## 3. Abonnementen en prijzen

| Onderdeel | Live | Repo / aanbeveling |
|---|---|---|
| Abonnementsgroep | **Geen** | Eén groep "Outstudy Plus" met jaar en maand, zodat gebruikers kunnen wisselen. |
| `nl.focusapp.focus.plus.yearly` | Bestaat niet | € 24,99 per jaar, 14 dagen gratis voor nieuwe abonnees (`docs/plus.md`). Let op: `docs/plus.md` toont een tekst "Gratis tot 24 december 2026" als voorbeeld; de einddatum moet uit StoreKit komen, niet hardcoded. |
| `nl.focusapp.focus.plus.monthly` | Bestaat niet | € 3,99 per maand, zonder proef. |
| `nl.focusapp.focus.plus.yearly.b` | Bestaat niet | € 34,99 per jaar als prijstest (gewicht 0 tot het product bestaat). Pas aanmaken als er genoeg verkeer is om iets te meten: zonder cijfers is dit uitstel zonder risico. |
| Billing Grace Period | **Niet aangezet** ("Set Up Billing Grace Period") | Aanzetten. Dit kan betalingsmislukkingen onzichtbaar opvangen. Let op: de repo bevat volgens het projectgeheugen een filter voor de gracefase in `PlusStore`; controleer dat de app toegang geeft tijdens de gracefase. |
| Streamlined Purchasing | Aan | Laten staan. |
| Retention Messaging | Niet ingesteld | Pas relevant na de eerste abonnees. |
| Introductory offer, promotional offers, win-back | Niet aanwezig (geen producten) | Pas na de lancering beoordelen. |
| Territoria en prijsrijen | Niet ingesteld (zowel app als abonnementen) | Bij aanmaken per land controleren welke prijzen Apple voorstelt; de € 24,99 is een gekozen NL-prijs, geen gemeten optimum. |
| Paid Apps Agreement, belasting, bank | **Niet kunnen vaststellen** (sectie *Business* niet geopend) | Alessio moet controleren of de Paid Apps Agreement actief is. Zonder dat kunnen abonnementen niet verkocht worden. |

## 4. Privacylabels

Gepubliceerd 6 dagen geleden door Alessio Gulizia. Vier datatypes, allemaal *App Functionality* en
*gekoppeld aan de gebruiker*:

- Contacts
- User ID
- Product Interaction
- Other User Content

Dit komt overeen met `docs/app-store-privacy.md` (User ID, Contacts, Product Interaction, Other User Content).
Er staat **geen** tracking en geen derde-partijanalyse op het label, wat past bij de beschrijving ("Geen
advertenties, geen tracking"). Open punten:

- Het projectgeheugen noemt een mogelijk verschil tussen privacymanifest, labels en de Release-build (Supabase-URL
  ingesteld). Dat heb ik niet in App Store Connect kunnen controleren: het blijft een repocontrole.
- Als je later analytics (ook eigen) toevoegt, moet het label eerst worden aangepast.
- *User Privacy Choices URL* is leeg (optioneel).

## 5. Wat ik niet kon of niet heb gedaan

- **Screenshots en app-previews**: sectie niet zichtbaar, dus niet beoordeeld.
- **Business-sectie** (overeenkomsten, belastingen, bank, handelaarsstatus): niet geopend. Alleen de pagina
  *App Compliance* zegt dat DSA nog op "Set Up" staat.
- **Leeftijdsclassificatie-details**, **Custom Product Pages**, **Product Page Optimization**, **In-App Events**,
  **Promocodes**, **Nominaties** en **Ratings and Reviews**: niet inhoudelijk gelezen. Er zijn nog geen
  gebruikersbeoordelingen omdat de app niet live is.
- **Analytics**: niet beschikbaar voor deze app.
- **Conversiecijfers**: er zijn er geen, dus ik doe geen uitspraken over impressies, conversie of retentie.
- **Appversie op de winkel**: de app is nog niet gepubliceerd, dus er is geen publieke productpagina om te
  vergelijken.
- Alle waarden komen uit de webinterface van App Store Connect op de genoemde datum. Ze kunnen intussen zijn
  gewijzigd.

## 6. Voorgestelde volgorde (voor Alessio, per stap eigen goedkeuring)

1. Controleer *Business*: Paid Apps Agreement, belasting, bank en DSA-handelaarsstatus.
2. Maak de abonnementsgroep en de producten aan zoals in `docs/plus.md`, inclusief lokalisaties, prijzen en
   beoordelingsscreenshot. Zet Billing Grace Period aan.
3. Vul ontbrekende app-gegevens: Content Rights, prijs en beschikbaarheid, screenshots.
4. Werk de beschrijving en de review-notities bij met Plus en Apple Health.
5. Koppel een build en dien 1.0 in samen met de abonnementen. Kies handmatige vrijgave.
6. Pas na de eerste weken op echte cijfers (App Analytics, TestFlight) keywords, ondertitel en prijsvarianten
   aanpassen.

## 7. Indienen: stand van zaken (12 december, avond)

- Build 17 (1.0.0) is aan versie 1.0 gekoppeld en opgeslagen. Niets is ingediend.
- "Add for Review" op de versie wordt geblokkeerd door: *You must upload a screenshot for 13-inch iPad displays.* De repo is bedoeld als iPhone-only (`TARGETED_DEVICE_FAMILY: "1"` op projectniveau), maar ASC ziet build 17 als iPad-geschikt. De oorzaak is niet geverifieerd.
- Voorgestelde fix (in deze branch): `TARGETED_DEVICE_FAMILY: "1"` expliciet per target (app en vier extensies). Daarna een nieuwe TestFlight-build starten, die aan 1.0 koppelen, en de versie, de maand- en jaarabonnementen en de groep samen indienen.
- Het concept-indienpakket bevat nu alleen het maandabonnement; versie en jaarabonnement moeten er nog bij.
