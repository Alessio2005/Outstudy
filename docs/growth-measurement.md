# Groei meten en experimenteren (analytics en A/B-testplan)

*Versie 1 · 12 december 2026 · deel E van de groeiopdracht (secties 10 en 11 van de brief). Dit is een ontwerp- en
planningsdocument: er is geen code, geen App Store Connect-instelling en geen privacylabel gewijzigd. Geen juridisch
advies; de AVG- en ePrivacy-punten hieronder zijn een voorbereiding voor een toets, geen conclusie.*

Bronnen van Apple zijn op 12 december 2026 gelezen; zie [Bronnen](#bronnen-en-controledatum). Wat ik niet kon
controleren, staat er ook zo bij. **Er zijn geen conversiecijfers van Outstudy.** Waar een getal staat, is het een
rekenvoorbeeld of een drempel, nooit een gemeten of verwacht resultaat.

## 1. Samenvatting

1. **Meet in drie lagen, van privacyvriendelijk naar rijker.** Laag 0: wat Apple al levert (App Store Connect). Laag 1:
   de lokale meting die al in de app zit (`FunnelLog`), uitgebreid met paywall en aankoop. Laag 2 (alleen na akkoord van
   Alessio): vrijwillige, anonieme totalen naar de eigen Supabase. **Geen SDK van derden.**
2. **Het grootste gat zit tussen "app geopend" en "Plus gekocht".** De app meet nu 9 stappen lokaal, maar niets rond
   Plus-interesse, paywall, plankeuze en aankoopuitkomst (zie §3). Voor de onboarding weet je wel *of* iemand klaar was,
   niet *waar* iemand stopte.
3. **Aankopen en opzeggingen meet je het betrouwbaarst bij Apple**, niet in de app: trial-start, trial-naar-betaald,
   verlengingen, opzeggingen en terugbetalingen staan in App Store Connect. De prijsvarianten hebben een eigen product-ID
   (`nl.focusapp.focus.plus.yearly` en `.yearly.b`), dus Apple splitst de uitkomst per variant zonder dat de app iets stuurt.
   Wat Apple niet geeft, is de noemer: hoeveel mensen de paywall zagen per variant.
4. **De steekproef is de beperking, niet de tooling.** Een paywall-test op een aankoopconversie van enkele procenten vraagt
   duizenden paywallweergaven per variant (§8). Bij een nieuwe app is dat voorlopig niet haalbaar. Daarom staan
   experimenten hieronder in een volgorde met drempels, en geldt een eerlijk bewijsniveau per uitkomst (§9).
5. **Nieuwe meting betekent een nieuwe privacybeoordeling.** Alles wat de iPhone verlaat, raakt de privacyverklaring
   (`docs/privacy.md`), de App Privacy-labels en het privacy manifest. Het ontwerp in §6 houdt dat zo klein mogelijk.

## 2. Principes en harde grenzen

Outstudy heeft privacy als onderscheidend vermogen (brief §10). Daarom:

**Nooit meten, versturen of loggen** (ook niet lokaal in een bestand dat gedeeld kan worden):

| Categorie | Voorbeelden | Waarom |
| --- | --- | --- |
| Geblokkeerde apps en sites | `FamilyActivitySelection`, namen, categorieën, aantal per app | Brief, `docs/privacy.md` §3: Outstudy ziet alleen versleutelde tokens en dat moet zo blijven |
| Screen Time-tokens | `ApplicationToken`, `ActivityCategoryToken`, `WebDomainToken` | Idem |
| Taken en vakken | taaktekst, vaknaam, parkeerlijst, tentamennamen en -data, vakdoelen | Persoonlijke inhoud |
| Namen van blokkeerlijsten | `BlockList.name` | De gebruiker kan die zelf typen |
| Gezondheidsgegevens | slaap, stappen, energiewoord, **ook of Apple Health gekoppeld is** | Gezondheid; de koppelstatus zelf is al een aanwijzing |
| Account en sociale gegevens | gebruikersnaam, account-ID, vrienden, groepen, uitnodigingscodes | Zouden events koppelbaar maken aan een persoon |
| Identificatie | IDFA, IDFV, vaste installatie-ID, push-token, IP-adres, locatie, tijdzone | Maakt van tellers een profiel |
| Vrije tekst | alles wat een gebruiker kan intypen | Kan alles bevatten |
| Exacte tijdstippen | tijdstempels op de seconde of minuut | Kan iemand uniek maken; gebruik "minuten na eerste keer openen" of dag-emmers |

**Ontwerpregels voor elke nieuwe meting:**

1. **Gesloten set.** Events en eigenschappen zijn enums (geen vrije strings), zodat een ontwikkelaar per ongeluk geen
   taak of naam in een event kan stoppen. Een test faalt zodra een eigenschap buiten de toegestane lijst verschijnt.
2. **Emmers in plaats van waarden** (bijvoorbeeld blokduur 15 / 25 / 45 / 60 / 90 / anders; geen exacte seconden).
3. **Geen koppeling over events heen met een vaste ID.** Een samenvatting per installatie is één record zonder ID.
4. **Eerst lokaal, versturen alleen met een bewuste keuze** van de gebruiker, nooit in de onboarding en nooit achter een
   betaalmuur of als voorwaarde voor een functie.
5. **Kleine cellen niet tonen.** In rapportages geen groepen onder 10 gebruikers (Apple gebruikt zelf een drempel van 5).
6. **Blokkeren blijft gratis en onafhankelijk van meting** (App Review 4.10, `docs/plus.md`).

## 3. Wat er nu al is (controle van de code, 12 december 2026)

### 3.1 In de app

| Wat | Waar | Stand |
| --- | --- | --- |
| Lokale funnel `FunnelLog` met 9 stappen: `firstOpen`, `questionsAnswered`, `screenTimeGranted`, `appsChosen`, `onboardingFinished`, `firstBlockStarted`, `firstBlockCompleted`, `nextBlockPlanned`, `thirdBlockCompleted` | `Sources/FocusApp/Domain/Funnel.swift` | Werkt. Opslag in `funnel.json` in de app-container; geen netwerk |
| Tellers: gestarte en afgeronde blokken, mediaan van "tijd tot start" (laatste 20), actieve dagen (tot dag 60) voor retentie dag 1/7/30 | `Funnel.swift` (`activeDays`, `markActive`) | Werkt. `noteAppOpened()` wordt bij elke `refresh()` aangeroepen (`AppStore.swift:337`) |
| Definitie "activatie" = eerste blok afgerond binnen 24 uur na eerste keer openen | `FunnelLog.activatedWithin24h` | Bestaat al; gebruiken we hieronder als KPI |
| Eigen inzage en handmatig delen van een anonieme samenvatting (schema 1: geen datums, geen inhoud, geen toestel-ID) | `Sources/FocusApp/Views/FunnelView.swift`, bereikbaar via Privacy | Werkt; de gebruiker kiest zelf met wie hij deelt (`ShareLink`) |
| Wissen en export | `AppStore.swift:594-606` (export), `:656` (wissen) | Funnel gaat mee in export en wordt gewist met "Alle gegevens wissen" |
| Tests | `Tests/FocusTests/OnboardingTests.swift` (`FunnelLogTests`) | Aanwezig |
| Prijsvariant per installatie | `PlusConfig.variant`, willekeurig getal `plus.bucket` in `UserDefaults` | Werkt. Variant B staat op gewicht 0 en `variants` is niet gekoppeld aan een meting |
| Paywallmomenten | `PaywallMoment`: `weeklyOverview`, `addExam`, `lockedInsight`, `settings`; `plus.markShown(moment)` onthoudt alleen *dat* een moment geweest is | Geen telling, geen uitkomst |
| Aankoop, herstel, proef, auto-verlenging | `PlusStore.purchase`, `restore`, `refreshEntitlements` (`willAutoRenew`), `trialEndDate` | De app weet de uitkomst, maar legt die nergens vast |
| Analytics-SDK's, tracking, crash-SDK | geen | `PrivacyInfo.xcprivacy`: `NSPrivacyTracking = false`, geen tracking-domeinen |
| Supabase | alleen account, vrienden, leaderboard, groepjes, meldingen (`Sources/FocusApp/Social/`, `supabase/migrations/`) | **Geen** tabel of functie voor productstatistieken |

### 3.2 Gaten in de funnel (wat nu ontbreekt)

1. **Onboarding gestart en uitval per slide.** Er zijn 12 slides (`OnboardingSlide`, `OnboardingFlow.swift`), maar alleen
   `firstOpen` en `onboardingFinished` zijn gemeten. `questionsAnswered` wordt gezet zodra *één* vraag is beantwoord
   (`OnboardingView.swift:495`), niet als alle vragen klaar zijn. Je ziet dus niet of mensen bij slide 3 of slide 11 stoppen.
2. **Screen Time: gevraagd, geweigerd, uitgesteld.** Alleen "verleend" wordt gemeten (`OnboardingView.swift:83, 501`).
   Zonder het aantal weigeringen of uitstellen ("Later") is een toestemmingspercentage niet te berekenen. De vraag komt
   op drie plekken (`OnboardingView.swift:158`, `StartSessionView.swift:216`, `MoreView.swift:159`); waar hij komt, is niet vastgelegd.
3. **Alles rond Plus.** Geen Plus-interesse, paywallweergave, plankeuze, aankoopstart of uitkomst (geannuleerd, wachtend,
   mislukt). Ook niet welke `variant` iemand zag.
4. **Retentie is "app geopend"**, niet "gestudeerd". Een gebruiker die alleen via widget of Live Activity een blok
   afrondt, telt mogelijk niet als teruggekomen. Voor een studie-app is "minstens één afgerond blok in week N" een
   betere kern-retentie (§5).
5. **Een herinstallatie wist de lokale meting** (opslag verdwijnt met de app). Een terugkerende gebruiker telt dan als
   nieuw. Dat is een bekende beperking van lokale meting en een reden om Apples cijfers ernaast te houden.

### 3.3 Tegenstrijdigheden in de documentatie en code (voor de implementatiethread)

| Bevinding | Waar |
| --- | --- |
| `docs/plus.md` zegt "er is nog geen meting in de app (fase 1)". Verouderd: `FunnelLog` bestaat. Wel waar voor paywall en aankoop | `docs/plus.md`, "Prijzen en A/B-tests" |
| De privacypagina in de app noemt "dag 1 en 7" (`PrivacyView.swift`, kaart Eerste stappen); `docs/privacy.md` §3 noemt "1, 7 en 30"; `FunnelLog.Summary` bevat dag 30; `FunnelView` toont alleen dag 1 en 7 | `PrivacyView.swift`, `FunnelView.swift:41-42`, `Funnel.swift` |
| `Sources/Shared/PrivacyInfo.xcprivacy` zegt "geen verzamelde gegevens: alles blijft op het toestel", terwijl `project.yml` (`FOCUSBLOK_SUPABASE_URL`/`KEY`) de vriendenfunctie in de build aanzet. Het eigen plan staat in `docs/privacy/app-privacy-labels.md` §3 en `docs/compliance/PrivacyInfo-met-account.xcprivacy`. **Controleer dit vóór je iets indient** | `PrivacyInfo.xcprivacy`, `project.yml` |
| `docs/app-store-privacy.md` deel 1 zegt "geen account" en "Data Not Collected"; deel 2 verwijst naar de accountversie. Welke stand nu in App Store Connect staat, kon ik niet controleren | `docs/app-store-privacy.md`, `docs/privacy/app-privacy-labels.md` §2 |

## 4. Wat App Store Connect al levert, en wat niet

Gecontroleerd op de Apple-pagina's van 12 december 2026 (zie Bronnen). Ik heb **geen toegang** tot Outstudy's eigen
App Store Connect; of er al data is, weet ik niet.

| Apple levert | Details | Beperking |
| --- | --- | --- |
| **Impressions** en **Impressions (unique devices)** | Weergaven op Vandaag, Spellen, Apps en Zoeken, meer dan 1 seconde zichtbaar | Telt productpaginaweergaven mee, dus "weergave ÷ impressie" is een grove indicatie |
| **Product Page Views** (ook unique devices) | Ook als een app de productpagina via StoreKit laadt | Idem |
| **Conversion Rate** | Totaal downloads en pre-orders ÷ unieke apparaat-impressies. Apples pagina over prestatiemetrics definieert daarnaast "product page conversion" als downloads van de productpagina ÷ unieke productpaginaweergaven | Twee definities: noteer per rapport welke je gebruikt |
| **First Time Downloads**, Redownloads, Total Downloads | Per territorium, apparaat, bron | Pas beschikbaar vanaf 5 eerste downloads |
| **Bronnen** (Acquisition) | App Store Browse, App Store Search, App Referrer, Web Referrer, Institutional, App Clip, Unavailable | Bron = laatste (her)download; handmatig opnieuw downloaden zet de bron opnieuw; "Unavailable" bij o.a. promo codes en plan-wissel |
| **Installations**, **Sessions**, **Active Devices**, **Crashes**, **Deletions** | Gebruiksdata | **Alleen gebruikers die delen met ontwikkelaars** (opt-in in iOS), dus een deel van de gebruikers. Sessie = minstens 2 seconden gebruik |
| **Retentie** | Cohort per installatiedag; percentage dat na N dagen weer opent | Zelfde opt-in. Dag-1 en dag-7 bevestigd door een zoekresultaat uit een derde bron; **dag 30 niet bevestigd**, daarom wil de app dag 30 zelf lokaal tellen |
| **Sales**: Proceeds, Sales, Paying Users, Refunds en refund rate | Netto-opbrengst na belasting en Apples commissie | Per product-ID, dus per prijsvariant |
| **Abonnementen**: Active Plans, Free Trials, Paid Plans, Grace Period, Billing Retry, Churned (vrijwillig/onvrijwillig), Renewals, Refunds, **Trial to Paid Conversion**, Monthly Recurring Revenue | Standen, gebeurtenissen en percentages | Beschikbaar zodra er één abonnement is verkocht |
| **Product Page Optimization** | Tot 3 varianten van **icoon, screenshots en app-preview**; 90 dagen maximaal; Apple toont conversie, verbetering en betrouwbaarheid; advies: pas een variant toe bij minstens 90% betrouwbaarheid; **één test tegelijk** | Geen tekst (ondertitel, naam, beschrijving); varianten gaan door App Review |
| **Custom Product Pages** | Eigen productpagina's per doelgroep en link | Rapportage hier niet gecontroleerd; **controleer in App Store Connect** of abonnementsuitkomsten per pagina zichtbaar zijn |
| **Analytics Reports API** | Gedetailleerde bestanden (engagement, commerce, app-gebruik); rijen met minder dan 5 gebruikers ontbreken en er wordt kleine ruis toegevoegd; de eerste aanvraag van een rapporttype vraagt Admin | Handig om wekelijks te exporteren naar een sheet; vraagt een API-sleutel |

**Wat Apple niet geeft** (en dus intern moet, of niet meetbaar is):

- Alles *binnen* de app: onboarding-stappen, Screen Time-toestemming, blokkeerlijst, eerste blok, paywallmomenten, plankeuze.
- Een koppeling per gebruiker tussen impressie, download, activatie en aankoop. Je kunt alleen cohorten en periodes vergelijken.
- De noemer voor paywall-conversie (paywallweergaven per variant).
- Waarom iemand opzegt.

## 5. De funnel in 21 stappen: events, KPI's en bron

**Leeswijzer.** *Bron nu*: **A** = App Store Connect, **L** = lokaal in de app (bestaat al), **L+** = lokaal, nog te
bouwen, **O** = vrijwillige anonieme totalen (laag 2, alleen na akkoord), **n.v.t.** = niet in de app meetbaar.
Stappen 1 t/m 3 en 19 t/m 21 zijn Apple-metrics, geen app-events: de eventnaam is dan een label voor de rapportage.
Alle app-events delen dezelfde kleine envelop (zie §6.2).

| # | Stap | Eventnaam (voorstel) | Betekenis en meetmoment | Eigenschappen (alleen deze) | Bron nu | KPI |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | App Store-impressie | `store_impression` | Outstudy zichtbaar in zoeken, browse of Vandaag | bron, territorium, apparaat (zoals Apple ze geeft) | A | Unieke impressies per week, per bronsoort |
| 2 | Productpaginaweergave | `store_page_view` | Productpagina geopend | idem; later `custom_page_id` | A | Weergave ÷ impressie (indicatie, zie §4) |
| 3 | Eerste download | `store_first_download` | Eerste installatie op dat apparaat | bron, territorium | A | Productpaginaconversie; downloads per bron |
| 4 | Eerste app-open | `app_first_open` (= `FunnelLog.Step.firstOpen`) | Eerste keer dat de app opent na installatie | `app_version`, `app_language` | L (A: Sessions als indicatie) | Open ÷ download (benadering uit A-cohorten) |
| 5 | Onboarding gestart | `onboarding_started` | Eerste slide (`welcome`) zichtbaar | `slide_count` = 12, `existing_user` | L+ (nu: `firstOpen` als stand-in) | Start ÷ eerste open |
| 6 | Onboarding afgerond | `onboarding_finished` (= `onboardingFinished`) | Laatste knop op slide `firstBlock` | `max_slide_reached` (1-12), `questions_answered_count` (0-8), `skipped_count`, `started_first_block` (ja/nee), `minutes_since_first_open` | L (uitval per slide: L+) | Onboarding-voltooiing; uitval per slide |
| 7 | Screen Time-toestemming | `screen_time_prompt_result` (= `screenTimeGranted` voor "granted") | Resultaat van `requestAuthorization` | `result` (granted, denied, deferred), `asked_from` (onboarding, start_block, more) | L voor granted; denied en deferred L+ | Toestemmingsgraad = granted ÷ gevraagd |
| 8 | Blokkeerlijst aangemaakt | `block_list_created` (= `appsChosen`) | Eerste lijst met een niet-lege selectie bewaard | `from` (onboarding, settings). **Geen** namen, tokens of aantallen per app | L | Lijst ÷ toestemming |
| 9 | Eerste studieblok gestart | `first_block_started` (= `firstBlockStarted`) | Eerste blok loopt | `minutes_bucket` (15, 25, 45, 60, 90, anders), `pomodoro`, `strict`, `started_from` (onboarding, home, widget, shortcut, planned, repeat), `seconds_to_start_bucket`, `minutes_since_first_open` | L (eigenschappen: L+) | Start ÷ onboarding afgerond; tijd tot eerste blok |
| 10 | Eerste studieblok afgerond | `first_block_completed` (= `firstBlockCompleted`) | Eerste blok eindigt als `completed` | `focused_minutes_bucket`, `attempts_bucket` (0, 1-3, 4+), `minutes_since_first_open` | L | **Activatie** = binnen 24 uur (`activatedWithin24h`); afrondingsgraad |
| 11 | Dag 1-retentie | `retained_d1` | App geopend op kalenderdag 1 na eerste open | alleen ja/nee in de samenvatting | L (`activeDays`), A (opt-in) | D1 |
| 12 | Dag 7-retentie | `retained_d7` | idem, dag 7 | idem | L, A (opt-in) | D7 |
| 13 | Dag 30-retentie | `retained_d30` | idem, dag 30 | idem | L; A niet bevestigd | D30 |
| 14 | Plus-interesse | `plus_interest` | Tik op een Plus-ingang vóór de paywall opent (kaart "Bekijk Plus", vervaagd inzicht, tentamen of doel toevoegen, Meer > Plus) | `moment` (`weeklyOverview`, `addExam`, `lockedInsight`, `settings`), `completed_blocks_bucket`, `days_since_first_open_bucket` | L+ | Interesse ÷ actieve gebruikers met genoeg data |
| 15 | Paywallweergave | `paywall_viewed` | `PaywallView` verschijnt (`.task`, na `markShown`) | `moment`, `variant` (a, b), `prices_loaded` (ja/nee), `trial_eligible`, `trial_days` (0, 7, 14) | L+ | Weergaven per gebruiker per moment (frequentie); share zonder prijzen |
| 16 | Abonnement geselecteerd | `paywall_plan_selected` | Gebruiker wisselt van plan (of bevestigt de voorselectie door door te gaan) | `plan` (yearly, monthly), `preselected_plan`, `changed` (ja/nee) | L+ | Aandeel jaar ÷ maand |
| 17 | Aankoop gestart | `purchase_started` | Tik op de koopknop, vlak vóór `product.purchase()` | `plan`, `variant`, `moment`, `has_intro_offer` | L+ | Start ÷ paywallweergave |
| 18 | Trial gestart | `trial_started` | Geverifieerde transactie met `offerType == .introductory` | `plan`, `variant`, `trial_days`, `moment` | A (betrouwbaar), L+ voor `moment` | Trial-start ÷ paywallweergave; uitkomst van aankoop: `purchase_result` (purchased, cancelled, pending, failed, unverified) |
| 19 | Trial omgezet naar betaald | (geen app-event) | Eerste betaling na de proef | n.v.t. | **A**: *Trial to Paid Conversion* en de abonnementsgebeurtenissen | Trial-naar-betaald, per product dus per variant |
| 20 | Abonnement verlengd | (geen app-event) | Verlenging van een betaald abonnement | n.v.t. | **A**: *Renewals* | Verlengingsgraad; MRR; proceeds per 100 installs |
| 21 | Abonnement opgezegd | `auto_renew_off_seen` (alleen als signaal) | `willAutoRenew == false` gezien in `refreshEntitlements` (de gebruiker opende de app na het uitzetten) | `during_trial` (ja/nee) | **A**: *Voluntary Churn*, *Churned*, *Refunds*. L+ geeft alleen een voorloper | Opzegging in de proef; vrijwillige churn; terugbetalingen |

**Aanvullende events** (klein houden, alleen als ze een beslissing sturen): `paywall_closed` met `outcome`
(purchased, dismissed, restored), `restore_result` (found, not_found, failed), `notification_permission_result`
(granted, denied; relevant omdat de paywall een herinnering belooft), `offer_card_dismissed` (`FirstWeekOfferCard`),
`invite_card_shown` en `invite_accepted` (groeilus via `SamenInviteCard`, alleen tellers).

### 5.1 KPI-definities (één plek voor afspraken)

| KPI | Formule | Bron | Opmerking |
| --- | --- | --- | --- |
| **Productpaginaconversie** | downloads ÷ unieke productpaginaweergaven (of Apples *Conversion Rate*: downloads ÷ unieke impressies) | A | Kies één definitie per rapport en schrijf die erbij |
| **Activatie (24 uur)** | gebruikers met `first_block_completed` binnen 24 uur ÷ gebruikers met `app_first_open` | L, O | Bestaande definitie in `Funnel.swift`; uitsluiten: `existing_user = true` |
| **Onboarding-voltooiing** | `onboarding_finished` ÷ `onboarding_started` | L+ | Per slide uitsplitsen |
| **Toestemmingsgraad Screen Time** | granted ÷ (granted + denied + deferred) | L+ | Zonder denied/deferred niet te berekenen |
| **Retentie D1 / D7 / D30** | zie stappen 11-13 | L, A | Lokaal: kalenderdag na eerste open; Apple: cohort per installatiedag, alleen opt-in-apparaten. Niet één-op-één vergelijkbaar |
| **Kern-retentie ("studeert nog")** | gebruikers met minstens één afgerond blok in week N ÷ gebruikers met een afgerond blok in week 0 (N = 1, 4) | L+ | Beter gekoppeld aan echte waarde dan "app geopend" |
| **Afgeronde blokken per actieve gebruiker per week** | `blocksCompleted` per actieve week | L | Uit `Summary.blocksCompleted` en weken |
| **Paywall-naar-trial** | `trial_started` ÷ `paywall_viewed` (zelfde periode, per variant) | A (teller) ÷ L+/O (noemer) | **Gemengde bronnen: benadering**, geen exacte conversie |
| **Trial-naar-betaald** | volgens Apple | A | Per product-ID |
| **Netto-opbrengst per 100 installs** | proceeds ÷ first-time downloads × 100, per periode | A | Houdt rekening met terugbetalingen en commissie |
| **Opzegging in de proef** | trials die vóór het einde uitzetten ÷ trials | A (en L+ als voorloper) | Een voorloper, geen eindcijfer |
| **Terugbetalingsgraad** | refunds ÷ aankopen | A | Guardrail voor elke paywall-test |

## 6. Meetstrategie: drie lagen

### Laag 0. Apple (geen code, nu starten)

1. Zet een vaste **wekelijkse nulmeting** op: één sheet met per week impressies (unique), productpaginaweergaven (unique),
   first-time downloads, conversie, per bronsoort; sessies, actieve apparaten, D1/D7 (opt-in); abonnementsstanden;
   proceeds en refunds. Handmatig exporteren uit App Store Connect is genoeg om te beginnen. De Analytics Reports API
   is een latere stap als de handmatige export te veel werk wordt.
2. Noteer elke wijziging (nieuwe screenshots, ondertitel, prijs, versie) in een **wijzigingslogboek** met datum. Zonder
   dat zijn voor/na-vergelijkingen niet te duiden.
3. Gebruik Product Page Optimization voor icoon en screenshots (daar doet Apple de statistiek). Tekstwijzigingen
   (ondertitel) kunnen alleen sequentieel (§9).

### Laag 1. Lokaal in de app (uitbreiding van `FunnelLog`)

Doel: uitval en aankoopgedrag **zien zonder dat iets de iPhone verlaat**, voor eigen testgroepen die vrijwillig delen.

Wat erbij moet (allemaal tellers en enums, geen inhoud). De implementatie hoort in de thread voor veilige
codewijzigingen; dit document levert de eisen:

1. `onboardingMaxSlide` (hoogste bereikte slide, 1-12) en `onboardingStarted`.
2. `screenTimePrompt`: tellers `granted`, `denied`, `deferred`, en per `asked_from`.
3. Per `PaywallMoment`: aantal weergaven, `interestTaps`, gekozen plan, en laatste uitkomst (`purchased`, `cancelled`,
   `pending`, `failed`).
4. De toegewezen `variant` en later de experimentarmen (§9.1), zodat ze in de samenvatting staan.
5. `willAutoRenewOffSeen` en `trialStartedSeen` uit `refreshEntitlements`/`purchase`.
6. Kern-retentie: afgeronde blokken per week (kleine array, bijvoorbeeld 12 weken).
7. Samenvatting **schema 2** met dezelfde regels als schema 1: geen datums, geen ID, alleen emmers en tellers.
8. Teksten in `PrivacyView` en `FunnelView` bijwerken (bijvoorbeeld "dag 1, 7 en 30"), en `docs/privacy.md` §3 bijwerken.

**Wat dit wel en niet kan.** Een testgroep (de code noemt een groep van ongeveer 100 studenten) die zelf een samenvatting
deelt, geeft een eerste beeld van uitval, maar dat beeld is vertekend: wie deelt, is vaak gemotiveerder. Een gedeelde
samenvatting bevat geen ID, maar het kanaal (iMessage, mail) laat wel zien van wie hij komt. Bewaar daarom alleen de JSON,
niet de afzender, en zeg dat in de uitnodiging aan testers.

### Laag 2. Vrijwillige, anonieme totalen naar de eigen Supabase (alleen na akkoord van Alessio)

Alleen invoeren als lagen 0 en 1 de vragen niet beantwoorden. Ontwerp:

- **Schakelaar "Help Outstudy verbeteren"**, standaard **uit**, pas zichtbaar na het eerste afgeronde blok (nooit in de
  onboarding), uit te zetten in Privacy, en nooit gekoppeld aan een functie of aan Plus.
- Verstuurt wekelijks of bij mijlpalen (dag 7, dag 30) **dezelfde samenvatting als laag 1**: één JSON, **zonder
  gebruikers-ID, apparaat-ID, account of token**; de Supabase-sessie van een eventueel account wordt niet meegestuurd.
- Eigen, aparte Edge Function die alleen insert en geen IP opslaat (de gateway houdt verzoeklogs 1 dag bij, zoals
  `docs/privacy.md` §4 al beschrijft). Een minimale tabel; ruwe records na bijvoorbeeld 90 dagen weg, daarna alleen totalen
  (voorstel, past bij `docs/privacy/bewaartermijnen.md`).
- Zonder ID kun je dubbele inzendingen niet uitsluiten (herinstallatie, meerdere toestellen). Dat is een bewuste afweging:
  iets minder nauwkeurig, veel minder privacyrisico.
- Rapportage per cel alleen vanaf 10 inzendingen.

**Risico dat hier bij hoort:** de app is geclassificeerd als 4+ (`docs/app-store-metadata.md`) en alleen een *account*
vraagt 16+. Dus ook jongeren onder 16 kunnen de meting aanzetten. Als de samenvatting werkelijk anoniem is (geen ID, grove
emmers, geen IP opgeslagen), is het geen persoonsgegeven; zo niet, dan speelt AVG art. 8 (toestemming van kinderen). Dit is
het eerste punt voor de juridische toets (§7).

### Laag 3. SDK van derden: **niet nu**

Redenen: (1) verandert de belofte "zonder account stuurt Outstudy niets naar internet" (`PrivacyView`); (2) het label
"Data Not Collected" vervalt en het privacy manifest moet worden uitgebreid; (3) extra verwerker, verwerkersovereenkomst en
mogelijk doorgifte buiten de EU; (4) bij deze steekproefgrootte voegt een SDK weinig toe boven laag 1 en 2. Herbeoordeel
als lagen 0-2 aantoonbaar tekortschieten. De checklist staat in bijlage A.

### Optioneel: App Store Server Notifications

Een eigen server die Apples Server Notifications V2 ontvangt, geeft trial-start, verlenging en opzegging exact, maar het
dubbelt wat App Store Connect al geeft en vraagt een nieuwe verwerking van aankoopgegevens. **Niet nodig**; Apple's rapporten
volstaan voor de abonnementsuitkomst.

## 7. Privacybeoordeling

Overzicht per laag. De rechterkolom is wat Alessio of een jurist moet bevestigen; ik heb geen juridische toets uitgevoerd.

| Laag | Persoonsgegevens? | ePrivacy / AVG | Privacyverklaring | Privacylabels en manifest | App Review | Te bevestigen |
| --- | --- | --- | --- | --- | --- | --- |
| 0. Apple | Apple is zelf verantwoordelijk; Outstudy ziet alleen totalen | Geen nieuwe verwerking door Outstudy | Staat al in `docs/privacy.md` §5 (Apple, geanonimiseerd) | Geen wijziging | Geen | Niets |
| 1. Lokaal | Staat op het toestel; Outstudy verwerkt het niet | Valt buiten de controle van Outstudy zolang het niet wordt verstuurd | `docs/privacy.md` §3 noemt "Eerste stappen" al; bijwerken voor de nieuwe tellers | Apple telt gegevens die alleen op het toestel blijven niet als *collected* (`docs/app-store-privacy.md`); geen wijziging | Geen | Wel: de handmatig gedeelde samenvatting komt via een kanaal waar de afzender zichtbaar is |
| 2. Opt-in totalen | **Bedoeld als anoniem**; blijft zo alleen met de ontwerpregels (geen ID, emmers, geen opgeslagen IP) | Lezen van gegevens op het toestel en versturen valt onder art. 5(3) ePrivacy; een uitzondering voor "strikt noodzakelijke" meting is onzeker, dus **toestemming (opt-in)** is de veilige keuze. De Nederlandse uitzondering voor privacyvriendelijke analyse en de definitieve EDPB-richtsnoeren 2/2023 heb ik **niet** kunnen bevestigen | Nieuw artikel: wat, waarom, standaard uit, uit te zetten, bewaartermijn | App Privacy: waarschijnlijk **Usage Data > Product Interaction**, doel *Analytics*, niet gekoppeld, geen tracking. Apple's criteria voor optionele vermelding niet gecontroleerd: **vermeld het liever**. Manifest: `NSPrivacyCollectedDataTypes` aanvullen | 5.1.1 en 5.1.2: privacy policy en transparantie; geen verplichte toestemming voor functionaliteit | Anoniem of niet; minderjarigen (<16); toets ePrivacy-uitzondering |
| 3. SDK | Hangt van de SDK af; meestal een apparaat- of installatie-ID | Verwerker, DPA, doorgifte, ePrivacy | Verwerker en doel noemen | Label en manifest uitbreiden; SDK's moeten een eigen privacy manifest en handtekening hebben | Hoger risico bij afwijkende labels | Niet nu |

**Algemene punten:**

- **Tracking** in Apples zin (koppeling met data van andere bedrijven voor advertenties of delen met databrokers) vindt
  niet plaats en mag niet gaan plaatsvinden; `NSPrivacyTracking` blijft `false`, dus geen App Tracking Transparency-vraag.
- **Geen IDFA, geen IDFV, geen fingerprinting.**
- **Apple Search Ads-attributie** (AdServices) is een latere stap als betaalde campagnes starten. Dat vraagt een eigen
  beoordeling (een token naar Apple sturen en de uitkomst bewaren); hier niet uitgewerkt.
- **Gelijktijdige wijziging:** zodra laag 2 live gaat, in dezelfde release `privacy.md`, `PrivacyView`, de labels en het
  manifest bijwerken. Niet eerder publiceren dan de privacypagina.

## 8. Wat een steekproef kan en niet kan

Alle getallen hieronder zijn **rekenvoorbeelden**, geen metingen van Outstudy. Berekening: tweezijdige toets op twee
percentages, significantie 5%, power 80% (normale benadering). Een baseline kennen we nog niet; vul die in zodra laag 0
en 1 data geven.

### 8.1 Benodigd aantal per variant

| Baseline | Relatieve verbetering | Absolute stap | n per variant (5%) | n per variant (10%) |
| --- | --- | --- | --- | --- |
| 60% (bijv. onboarding afgerond) | +10% | 60 → 66% | ≈ 1.000 | ≈ 800 |
| 40% | +25% | 40 → 50% | ≈ 390 | ≈ 305 |
| 30% | +20% | 30 → 36% | ≈ 960 | ≈ 760 |
| 30% | +10% | 30 → 33% | ≈ 3.760 | ≈ 2.960 |
| 10% | +30% | 10 → 13% | ≈ 1.770 | ≈ 1.400 |
| 5% (bijv. paywall → trial) | +50% | 5 → 7,5% | ≈ 1.470 | ≈ 1.160 |
| 5% | +20% | 5 → 6% | ≈ 8.160 | ≈ 6.430 |
| 2% (bijv. paywall → betaald) | +50% | 2 → 3% | ≈ 3.830 | ≈ 3.010 |
| 2% | +25% | 2 → 2,5% | ≈ 13.810 | ≈ 10.880 |

*Lees:* een paywall-test die een stijging van 2% naar 3% wil aantonen, heeft ruim 3.800 paywallweergaven **per variant**
nodig. Bij Outstudy's omvang is dat voorlopig niet te verwachten. Dat is geen reden om niets te testen, wel om kleine
effecten niet te willen bewijzen.

### 8.2 Wat 100 testers wel en niet zeggen

Voorbeeld met 95%-Wilson-intervallen:

| Uitkomst | Gemeten | Aannemelijk bereik in de populatie |
| --- | --- | --- |
| 30 van 100 | 30% | 22% tot 40% |
| 50 van 100 | 50% | 40% tot 60% |
| 5 van 100 | 5% | 2% tot 11% |
| 10 van 200 | 5% | 3% tot 9% |
| 25 van 500 | 5% | 3% tot 7% |

Met 50 mensen per groep kun je bij een baseline van 50% alleen verschillen van ongeveer 25 tot 30 procentpunt betrouwbaar
zien. **Conclusie:** met een testgroep van 100 zijn alleen grote verschillen of kwalitatieve inzichten bruikbaar ("bij slide 7
stopt de helft"), geen percentages van enkele punten.

### 8.3 Overige valkuilen

- **Seizoen.** Tentamenweken, studiestart en vakanties veranderen gedrag en zoekvolume. Vergelijk geen week in een
  tentamenperiode met een week erbuiten.
- **Meerdere wijzigingen tegelijk.** Eén experiment per laag (store, onboarding, paywall, retentie) tegelijk, en geen
  winkelwijziging tijdens een paywall-test op dezelfde instroom.
- **Meerdere vergelijkingen.** Elke extra variant of KPI vergroot de kans op toevalstreffers. Leg vooraf één primaire KPI vast.
- **Niet "gluren".** Stoppen op het moment dat een lijn gunstig oogt, verhoogt de foutkans. Alleen guardrails mogen een test vroegtijdig stoppen.
- **Herinstallatie** kan iemand een nieuwe `plus.bucket` geven en dus een andere variant tonen. Klein effect, maar noteer het.
- **Bestaande kopers.** Een experiment wijzigt nooit het recht op Plus. `PlusConfig.allProductIDs` bevat ook uitgezette
  varianten; dat moet blijven gelden. Prijsvarianten gelden alleen voor nieuwe kopers.

## 9. Experimentenplan

### 9.1 Spelregels

**Bewijsniveaus** (gebruik dezelfde woorden in elke samenvatting):

| Niveau | Betekent | Mag leiden tot |
| --- | --- | --- |
| **Aanwijzing** | Richting zichtbaar, aantallen onder de vooraf bepaalde drempel of betrouwbaarheid onder 90% | Alleen een goedkope, omkeerbare keuze; opnieuw testen als het aantal er is |
| **Onderbouwd** | Drempel per variant gehaald en de uitkomst past bij de beslisregel, guardrails binnen de grenzen | Uitrollen; vastleggen als nieuwe controle |
| **Onbeslist** | Geen verschil dat zich losmaakt van toeval | Houden wat er is; niet "winnen" op gevoel |

**Beslisregels:**

- **Regel A, Apple (Product Page Optimization).** Run de test volledig (maximaal 90 dagen), stop niet vroeg, pas een
  behandeling alleen toe bij Apples label "beter" met minstens 90% betrouwbaarheid. Eén PPO-test tegelijk.
- **Regel B, in-app A/B.** Per test vooraf: één primaire KPI, het aantal per variant uit §8, minimale looptijd van twee volle
  weken, en wie meedoet. Winnen = het interval van het verschil sluit nul uit **en** alle guardrails blijven binnen de grens.
  Aantal niet gehaald na de geplande looptijd = *Aanwijzing* of *Onbeslist*, niet verlengen "tot het goed uitkomt".
- **Regel C, kleine instroom.** Bij te weinig verkeer voor Regel B: sequentiële vergelijking (periode voor en na, met
  wijzigingslogboek) en kwalitatief testen met 5 tot 10 studenten. Resultaat is hoogstens een *Aanwijzing*.

**Algemene guardrails** (gelden voor elk experiment): activatie (eerste blok binnen 24 uur), D1 en D7, kern-retentie,
terugbetalingsgraad, opzegging in de proef, en altijd: **blokkeren blijft gratis**, geen nieuwe dark patterns (geen
nep-schaarste, geen misleidende aftelling, sluitknop blijft), prijs en eerste afschrijfdatum blijven boven de knop.

**Toewijzing in de app.** Uitbreiden van het bestaande `plus.bucket`-mechanisme: een stabiele toewijzing per experiment
(bijvoorbeeld een hash van de installatie-emmer en een experimentsleutel), lokaal bewaard en in de samenvatting als
`experiment_arms`. Zonder server geen remote configuratie: varianten staan in de binary en wisselen via een release.
Een netwerkaanroep alleen om configuratie op te halen zou de belofte "zonder account stuurt Outstudy niets" breken, dus niet doen.

**Inspanning:** S = enkele uren tot een dag, M = meerdere dagen, L = een week of meer, inclusief tests en lokalisatie in 8 talen.

**Verwachte impact.** Ik noem geen verwachte percentages: er is geen eigen baseline en geen onderbouwing. In plaats daarvan
staat per experiment de *kleinste effectgrootte die je met het vereiste aantal kunt aantonen* (zie §8) en een kwalitatieve
inschatting van de kans op een groot effect (laag, middel, hoog) die uit het productontwerp volgt, niet uit data.

### 9.2 Volgorde

| Fase | Wanneer | Wat |
| --- | --- | --- |
| 0 | Nu | Laag 0 nulmeting en wijzigingslogboek; laag 1 uitbreiden; geen A/B-tests |
| 1 | Zodra er wekelijks stabiel verkeer is (zie Apples drempel van 5 downloads voor beschikbaarheid) | PPO op screenshots of icoon (Regel A); sequentiële test op ondertitel |
| 2 | Zodra onboardingvoltooiing een aantal inzendingen per variant haalt (§8) | Onboarding-experimenten O1 tot O4, één tegelijk |
| 3 | Zodra paywallweergaven per variant het vereiste aantal halen | Paywall-experimenten P1 tot P6, één tegelijk. Prijs en proefduur pas als laatste (grootste risico, grootste n) |
| Doorlopend | Seizoensgevoelig | Retentie-experimenten R1 tot R4, buiten tentamenpieken |

Zolang de aantallen er niet zijn, blijven P1 tot P6 en R1 tot R4 ontwerp en **geen** test.

### 9.3 Store listing

**S1. Screenshot 1: probleem versus oplossing**

| Onderdeel | Inhoud |
| --- | --- |
| Hypothese | Een eerste screenshot dat het herkenbare probleem noemt ("je telefoon leidt je af") leidt tot meer downloads dan een screenshot dat de oplossing noemt ("blokkeer apps tijdens je blok"), omdat het de zoekintentie van studenten herkent |
| Controle | Huidige eerste screenshot (gegenereerd door CI-screenshotjob, `docs/design.md`) |
| Variant | Eerste screenshot met probleemformulering, zelfde echte UI |
| Doelgroep | Willekeurige bezoekers van de productpagina; per taal los (NL en EN eerst) |
| Primaire KPI | Productpaginaconversie volgens Apple |
| Guardrail | Activatie en D1 van installs in de testperiode (de aantrekkelijkere pagina mag geen verkeerde verwachting scheppen); geen functie tonen die niet bestaat |
| Verwachte impact | Niet te kwantificeren; kans op groot effect: middel. Kleinste aantoonbare effect hangt af van Apples verkeer, niet van ons |
| Inspanning | S (afbeeldingen; PPO-behandeling gaat door App Review) |
| Beslissing | Regel A |

**S2. Screenshot 1: functionele demonstratie versus emotionele boodschap**

| Onderdeel | Inhoud |
| --- | --- |
| Hypothese | Een duidelijke demonstratie (geblokkeerde app met het blokkeerscherm) converteert beter dan een emotioneel beeld, omdat de belofte direct concreet is |
| Controle | Winnaar van S1 |
| Variant | Eerste screenshot met alleen de demonstratie; of omgekeerd, afhankelijk van S1 |
| Doelgroep | Bezoekers van de productpagina |
| Primaire KPI | Productpaginaconversie |
| Guardrail | Activatie en D1 |
| Verwachte impact | Niet te kwantificeren; kans op groot effect: laag tot middel |
| Inspanning | S |
| Beslissing | Regel A. Pas na afloop van S1 starten (één PPO-test tegelijk) |

**S3. Verschillende app-iconen**

| Onderdeel | Inhoud |
| --- | --- |
| Hypothese | Een icoon dat "focus en blokkeren" sterker suggereert valt meer op in zoekresultaten dan het huidige merkicoon |
| Controle | Huidig icoon (`Sources/FocusApp/Assets.xcassets/AppIcon.appiconset`) |
| Variant | Maximaal 2 alternatieve iconen; alternatieve iconen moeten in de app-binary zitten (Apple) |
| Doelgroep | Bezoekers van de productpagina en zoekresultaten |
| Primaire KPI | Conversie volgens Apple |
| Guardrail | Merkherkenning: gebruikersfeedback; geen verwarring met andere apps (geen concurrentlook) |
| Verwachte impact | Niet te kwantificeren; kans op groot effect: laag tot middel |
| Inspanning | M (iconen ontwerpen, in binary opnemen, App Review) |
| Beslissing | Regel A |

**S4. Verschillende ondertitels**

| Onderdeel | Inhoud |
| --- | --- |
| Hypothese | Een ondertitel met de zoekintentie ("apps blokkeren om te studeren") verhoogt impressies en conversie op relevante zoektermen |
| Controle | Huidige ondertitel (`docs/app-store-metadata.md`) |
| Variant | Nieuwe ondertitel per taal (uit de ASO-thread) |
| Doelgroep | Alle bezoekers; **PPO kan tekst niet testen** (alleen icoon, screenshots, previews) |
| Primaire KPI | Unieke impressies en productpaginaconversie, bron *App Store Search* |
| Guardrail | Impressies op merkzoektermen; geen daling van downloads uit andere bronnen |
| Verwachte impact | Niet te kwantificeren; kans op groot effect: middel (via zichtbaarheid) |
| Inspanning | S |
| Beslissing | Regel C: minstens vier weken voor en na, wijzigingslogboek, geen tentamenpiek tussen de twee periodes. Resultaat is een *Aanwijzing* |

**S5. Doelgroepgerichte productpagina's (Custom Product Pages)**

| Onderdeel | Inhoud |
| --- | --- |
| Hypothese | Een pagina per doelgroep (te veel op de telefoon; tentamenvoorbereiding; vaste studieroutine) converteert beter dan de algemene pagina voor verkeer uit de bijbehorende campagne |
| Controle | Standaard productpagina met hetzelfde verkeer als referentie |
| Variant | Drie pagina's met eigen link per kanaal |
| Doelgroep | Alleen verkeer dat via de eigen link binnenkomt; geen willekeurige toewijzing, dus geen A/B maar een vergelijking per kanaal |
| Primaire KPI | Conversie per pagina in App Store Connect |
| Guardrail | Activatie en D7 van installs per pagina; of abonnementsuitkomsten per pagina zichtbaar zijn moet in App Store Connect worden gecontroleerd |
| Verwachte impact | Niet te kwantificeren; kans op groot effect: middel, verschil tussen kanalen is deels doelgroep, niet pagina |
| Inspanning | M |
| Beslissing | Regel C. Vergelijkt kanalen met verschillende doelgroepen; behandel als *Aanwijzing* |

### 9.4 Onboarding

Deze vier raken `Sources/FocusApp/Views/OnboardingView.swift` en `Domain/OnboardingFlow.swift`. Voor alle vier geldt: eerst laag 1
(uitval per slide, toestemmingsgraad) en kijk waar het grootste gat zit voordat je iets bouwt.

**O1. Kortere versus huidige onboarding**

| Onderdeel | Inhoud |
| --- | --- |
| Hypothese | Minder slides (bijvoorbeeld welkom, Screen Time, apps, eerste blok; vragen later) verhoogt voltooiing en eerste blok, zonder de personalisatie te laten verdwijnen |
| Controle | 12 slides (`OnboardingSlide`) |
| Variant | Verkorte route; de overgeslagen vragen komen later als suggestie op Vandaag |
| Doelgroep | Nieuwe installaties (`existing_user = false`) |
| Primaire KPI | Activatie (eerste blok afgerond binnen 24 uur) |
| Guardrail | D7; kwaliteit van het weekdoel (aandeel zonder doel); Screen Time-toestemmingsgraad |
| Verwachte impact | Niet te kwantificeren; kans op groot effect: middel tot hoog (de huidige route is lang) |
| Inspanning | M |
| Beslissing | Regel B, 60% baseline-voorbeeld: ≈ 1.000 per variant voor +10% relatief; kleiner aantal = *Aanwijzing*. Bij een kleine instroom eerst Regel C met uitval per slide |

**O2. Directe actie versus eerst meer uitleg**

| Onderdeel | Inhoud |
| --- | --- |
| Hypothese | Een eerste blok starten vóór de vragen (waarde eerst) verhoogt activatie ten opzichte van eerst vragen en uitleg |
| Controle | Huidige volgorde: welkom, vragen, plan, apps, eerste blok |
| Variant | Welkom, Screen Time, apps, eerste blok, daarna pas de vragen |
| Doelgroep | Nieuwe installaties |
| Primaire KPI | Eerste blok gestart binnen de eerste sessie, en activatie |
| Guardrail | Afbreken tijdens het eerste blok; D1; kwaliteit van personalisatie (aandeel dat de vragen later alsnog beantwoordt) |
| Verwachte impact | Niet te kwantificeren; kans op groot effect: middel |
| Inspanning | M |
| Beslissing | Regel B. Niet tegelijk met O1 |

**O3. Verschillende introductie van Screen Time**

| Onderdeel | Inhoud |
| --- | --- |
| Hypothese | Een uitleg die vóór de systeemvraag toont wat er gebeurt (alleen jij kiest apps; Outstudy ziet geen namen) verhoogt de toestemmingsgraad |
| Controle | Huidige uitleg op slide `apps` (`OnboardingView.swift:158`) |
| Variant | Uitleg met voorbeeld van het blokkeerscherm en de privacybelofte, of een korte demo |
| Doelgroep | Nieuwe installaties die slide `apps` bereiken |
| Primaire KPI | Toestemmingsgraad (granted ÷ gevraagd) |
| Guardrail | Gedeeltelijke toestemming wordt weer ingetrokken; terugkeer naar de vraag via Meer; geen misleidende belofte |
| Verwachte impact | Niet te kwantificeren; kans op groot effect: middel (de toestemming is de zwaarste drempel in de onboarding, maar zonder meting weten we niet hoe zwaar) |
| Inspanning | S tot M |
| Beslissing | Regel B. Vereist eerst de nieuwe teller voor `denied` en `deferred` |

**O4. Verschillende standaardduur van het eerste blok**

| Onderdeel | Inhoud |
| --- | --- |
| Hypothese | Een korter eerste blok (15 minuten voor iedereen) verhoogt de afrondingsgraad van het eerste blok zonder latere blokduur te verkleinen |
| Controle | Standaard 25 minuten, 15 voor wie "Beginnen" noemt (`StudyPrefs.firstBlockMinutes`, `StudyChallenge.startingBlockMinutes`) |
| Variant | 15 minuten voor iedereen; een tweede variant 25 voor iedereen is te overwegen |
| Doelgroep | Nieuwe installaties die het eerste blok starten |
| Primaire KPI | Eerste blok afgerond ÷ eerste blok gestart |
| Guardrail | Gemiddelde blokduur in de weken erna; XP en doelen; D7 |
| Verwachte impact | Niet te kwantificeren; kans op groot effect: laag tot middel |
| Inspanning | S |
| Beslissing | Regel B met 40% baseline-voorbeeld: ≈ 390 per variant voor +25% relatief |

### 9.5 Paywall

Alle zes raken `Sources/FocusApp/Plus/` (`PaywallView.swift`, `PaywallText.swift`, `PlusConfig.swift`). Voor alle zes geldt:
vooraf **laag 1 + noemer** (paywallweergaven per variant), anders is er geen uitkomst. Prijzen komen altijd uit de App Store
(`displayPrice`) en de eerste afschrijfdatum en prijs staan boven de knop; dat blijft.

**P1. Verschillende headlines**

| Onderdeel | Inhoud |
| --- | --- |
| Hypothese | Een kop met een concreet persoonlijk voordeel ("Ontdek wanneer jij het langst gefocust blijft") levert meer proefstarts dan de huidige kop ("Haal meer uit je studie-uren") |
| Controle | `title` in `PaywallView.swift` (twee varianten: `addExam` en rest) |
| Variant | Voordeel-kop per moment, alleen over functies die echt bestaan |
| Doelgroep | Gebruikers die een paywall zien |
| Primaire KPI | Paywall → trialstart |
| Guardrail | Terugbetalingsgraad; opzegging in de proef; sluitgraad; geen belofte buiten wat Plus doet |
| Verwachte impact | Niet te kwantificeren; kans op groot effect: laag tot middel |
| Inspanning | S (8 talen) |
| Beslissing | Regel B met 5% baseline-voorbeeld: ≈ 1.470 weergaven per variant voor +50% relatief; kleiner = *Aanwijzing* |

**P2. Verschillende voordeelpresentaties**

| Onderdeel | Inhoud |
| --- | --- |
| Hypothese | Voordelen als uitkomst in de eigen gegevens ("jouw beste dagdeel") werken beter dan functienamen |
| Controle | Huidige drie voordelen (`PaywallText.swift`) |
| Variant | Voordelen met een voorbeeld uit de eigen vervaagde grafiek, of met een korte koppeling aan het tentamenmoment |
| Doelgroep | Gebruikers die een paywall zien |
| Primaire KPI | Paywall → trialstart |
| Guardrail | Terugbetalingsgraad; opzegging in de proef |
| Verwachte impact | Niet te kwantificeren; kans op groot effect: laag tot middel |
| Inspanning | M |
| Beslissing | Regel B. Niet tegelijk met P1 |

**P3. Jaar versus maand als vooraf geselecteerd abonnement**

| Onderdeel | Inhoud |
| --- | --- |
| Hypothese | Het voorgeselecteerde jaarabonnement (`PlusConfig.preselectedPlan = .yearly`) verhoogt de opbrengst per paywallweergave ten opzichte van maand voorgeselecteerd, zonder meer opzeggingen |
| Controle | Jaar voorgeselecteerd |
| Variant | Maand voorgeselecteerd. Beide opties blijven zichtbaar en gelijkwaardig |
| Doelgroep | Gebruikers die een paywall zien en proefgeschikt zijn |
| Primaire KPI | Proceeds per 100 paywallweergaven (niet alleen aantal aankopen) |
| Guardrail | Opzegging in de proef; terugbetalingen; trial-naar-betaald per plan |
| Verwachte impact | Niet te kwantificeren; kans op groot effect: middel; een trial-gebaseerd jaarplan trekt proefgebruikers aan die later niet betalen, daarom proceeds en niet alleen trialstarts |
| Inspanning | S |
| Beslissing | Regel B met opbrengst als continue maat; vraagt meer data dan een percentage. Waarschijnlijk alleen *Aanwijzing* |

**P4. 7 versus 14 dagen gratis**

| Onderdeel | Inhoud |
| --- | --- |
| Hypothese | Een proef van 7 dagen geeft een hogere trial-naar-betaald dan 14 dagen, omdat de afschrijving minder ver weg voelt; 14 dagen geeft meer proefstarts |
| Controle | 14 dagen (`StoreKit/Outstudy.storekit`, `docs/plus.md`) |
| Variant | 7 dagen; vraagt een nieuw jaarproduct (of een tweede introductieaanbod) in App Store Connect, door Alessio aan te maken |
| Doelgroep | Nieuwe proefgeschikte gebruikers |
| Primaire KPI | Proceeds per 100 paywallweergaven na minstens één afschrijving |
| Guardrail | Trial-naar-betaald; terugbetalingen; opzegging in de proef |
| Verwachte impact | Niet te kwantificeren; kans op groot effect: middel |
| Inspanning | M plus handmatige App Store Connect-stappen |
| Beslissing | Regel B, maar de uitkomst (eerste afschrijving) komt pas na de proefduur; plan minstens proefduur plus 3 weken. Waarschijnlijk alleen *Aanwijzing* |

**P5. Verschillende contextuele momenten**

| Onderdeel | Inhoud |
| --- | --- |
| Hypothese | Het eerste weekoverzicht pas na 10 blokken (`weeklyOverviewMinDays = 0`, `weeklyOverviewMinCompleted = 10`) geeft meer proefstarts per aanbod dan na 7 dagen en 3 blokken, omdat de waarde dan beter zichtbaar is |
| Controle | 7 dagen en 3 afgeronde blokken |
| Variant | 10 afgeronde blokken zonder minimale dagen (`PlusConfig` ondersteunt dit al, test 5) |
| Doelgroep | Gebruikers die de kaart bereiken |
| Primaire KPI | Proefstarts per 100 actieve gebruikers (niet per kaart: de variant verandert wie de kaart ziet) |
| Guardrail | Retentie en ergernis: sluitgraad van de kaart; geen herhaling van hetzelfde moment (`markShown` blijft) |
| Verwachte impact | Niet te kwantificeren; kans op groot effect: laag tot middel |
| Inspanning | S (config) tot M (meting) |
| Beslissing | Regel B met de noemer "actieve gebruikers per variant". Waarschijnlijk alleen *Aanwijzing* |

**P6. Verschillende prijsvarianten**

| Onderdeel | Inhoud |
| --- | --- |
| Hypothese | Een jaarprijs van € 34,99 geeft een hogere opbrengst per paywallweergave dan € 24,99, ondanks een lagere conversie |
| Controle | Variant A: € 24,99 per jaar met 14 dagen gratis (`PlusConfig.variants[0]`) |
| Variant | Variant B: € 34,99 per jaar (`nl.focusapp.focus.plus.yearly.b`, gewicht nu 0). Product moet in App Store Connect bestaan (Alessio) |
| Doelgroep | Nieuwe kopers; bestaande abonnees houden hun prijs en Plus |
| Primaire KPI | Proceeds per 100 paywallweergaven |
| Guardrail | Terugbetalingsgraad; opzegging in de proef; klachten; vertrouwen (geen doorgestreepte vanprijs, geen nep-korting) |
| Verwachte impact | Niet te kwantificeren; kans op groot effect: middel. Een prijstest heeft de grootste n-eis; de Apple-rapporten splitsen al per product-ID, de noemer is het probleem |
| Inspanning | S (code bestaat) plus meting plus handmatige App Store Connect-stappen |
| Beslissing | Regel B met opbrengst als maat; waarschijnlijk alleen *Aanwijzing*. Overweeg een gerichte, korte test per periode in plaats van een permanente splitsing, en leg de verdeling per territorium vast omdat prijzen per land verschillen |

### 9.6 Retentie

Alle vier gebruiken kern-retentie of D7 als primaire KPI en vragen laag 1 uitbreiding.

**R1. Andere weekoverzichten**

| Onderdeel | Inhoud |
| --- | --- |
| Hypothese | Een weekoverzicht dat het doel en de voortgang laat zien (doelgradiënt) verhoogt het aantal gebruikers dat in week 2 weer een blok afrondt |
| Controle | Huidig weekoverzicht en kaarten op Vandaag/Inzicht |
| Variant | Weekoverzicht met duidelijke voortgang naar het weekdoel en een eerste suggestie voor volgende week |
| Doelgroep | Gebruikers na hun eerste week |
| Primaire KPI | Kern-retentie week 2 |
| Guardrail | Geen schuldgevoel of verliesboodschappen; geen toename van afmeldingen voor meldingen |
| Verwachte impact | Niet te kwantificeren; kans op groot effect: laag tot middel |
| Inspanning | M |
| Beslissing | Regel B met 40% baseline-voorbeeld: ≈ 390 per variant voor +25% relatief; kleiner = *Aanwijzing* |

**R2. Andere herinneringsmomenten**

| Onderdeel | Inhoud |
| --- | --- |
| Hypothese | Een herinnering op het door de gebruiker gekozen studiemoment (`studyMoment`) levert meer afgeronde blokken dan een herinnering direct na een afgerond blok |
| Controle | Huidige "volgend blok plannen"-melding (`AppStore.planNextBlock`) |
| Variant | Alternatief tijdstip of een eenmalige "klaar voor je volgende blok?"-melding, altijd als gebruiker meldingen toestond |
| Doelgroep | Gebruikers met meldingen aan |
| Primaire KPI | Afgeronde blokken per actieve gebruiker per week |
| Guardrail | Meldingen uitgezet na de test; geen opdringerige frequentie (maximaal één per dag); geen taken in de melding |
| Verwachte impact | Niet te kwantificeren; kans op groot effect: laag tot middel |
| Inspanning | S tot M |
| Beslissing | Regel B met een continue maat (blokken per week); meer ruis, dus waarschijnlijk *Aanwijzing* |

**R3. Verschillende voortgangspresentaties**

| Onderdeel | Inhoud |
| --- | --- |
| Hypothese | Voortgang per vak en richting weekdoel (endowed progress, zonder nepvoortgang) vergroot de terugkeer meer dan een totaal van XP |
| Controle | Huidige `ProgressScreen` en `ProgressCards` |
| Variant | Eén kaart met "van jouw weekdoel" en een zichtbare volgende mijlpaal |
| Doelgroep | Gebruikers met een weekdoel |
| Primaire KPI | Kern-retentie week 4 |
| Guardrail | XP-inflatie; geen gedrag dat meer blokken forceert; geen verlies-angst |
| Verwachte impact | Niet te kwantificeren; kans op groot effect: laag |
| Inspanning | M |
| Beslissing | Regel B, vraagt een lange looptijd (week 4). Waarschijnlijk *Aanwijzing* |

**R4. Verschillende persoonlijke aanbevelingen**

| Onderdeel | Inhoud |
| --- | --- |
| Hypothese | Een aanbeveling voor de volgende blokduur of het tijdstip, op basis van eigen gegevens op het toestel, verhoogt de afronding van het volgende blok |
| Controle | Huidige tips (`NextStep.swift`, `StudyChallenge.tip`) |
| Variant | Een aanbeveling met reden ("jouw afgeronde blokken zijn gemiddeld 25 minuten") |
| Doelgroep | Gebruikers met minstens 5 afgeronde blokken |
| Primaire KPI | Afronding van het volgende blok |
| Guardrail | Aanbevelingen zijn geen medische of schuldgevoel-adviezen; afgeronde minuten blijven gelijk of stijgen |
| Verwachte impact | Niet te kwantificeren; kans op groot effect: laag tot middel |
| Inspanning | M |
| Beslissing | Regel B met afrondingsgraad als maat |

### 9.7 Wat Alessio zelf in App Store Connect moet doen

Niets hiervan is door mij gedaan of gecontroleerd.

1. Controleer in *App Analytics* welke metrics en bronnen al data tonen en of de retentiekolommen beschikbaar zijn (dag 30 onbevestigd).
2. Maak een **PPO-test** aan voor S1 zodra er verkeer is; één tegelijk.
3. Maak, voor P4 en P6, de extra abonnementsproducten of het extra introductieaanbod in de abonnementsgroep aan (zie `docs/plus.md` "Voor Alessio").
4. Controleer of de **Analytics Reports API** nodig is; een Admin vraagt het rapporttype de eerste keer aan.
5. Controleer de **App Privacy-labels** tegen de huidige build (zie §3.3) voordat iets nieuws wordt verstuurd.
6. Leg een wijzigingslogboek aan (wat, wanneer, welke versie).

## 10. Besluiten voor Alessio

| # | Vraag | Aanbeveling |
| --- | --- | --- |
| 1 | Laag 1 uitbreiden (alleen lokaal, geen privacywijziging buiten tekst)? | **Ja**, eerst. Het is de goedkoopste route naar inzicht in uitval en aankoopgedrag |
| 2 | Laag 2 (vrijwillige anonieme totalen naar Supabase) bouwen? | **Nog niet.** Eerst laag 0 en 1 een periode draaien, dan opnieuw beslissen. Vraagt privacytoets, labels en tekst |
| 3 | Een SDK van derden toevoegen? | **Nee** (§6, bijlage A) |
| 4 | Welke definitie van productpaginaconversie gebruiken we? | Apples *Conversion Rate* uit het dashboard, en daarnaast de productpagina-definitie, met de definitie in de sheet |
| 5 | Mogen experimenten ook nieuwe gebruikers < 16 treffen? | In-app experimenten zijn lokaal en bevatten geen persoonsgegevens; bij laag 2 hoort dit bij de juridische toets (§6, §7) |

## Bijlage A. Checklist voordat een SDK of externe dienst wordt toegevoegd

Alleen doorgaan als alle punten met "ja" kunnen worden beantwoord (of Alessio bewust afwijkt):

1. Wordt er een apparaat- of installatie-ID verstuurd, en kan dat uit?
2. Worden IP-adressen opgeslagen? Waar staan de servers (EU?) en welke verwerkersovereenkomst geldt?
3. Is er doorgifte buiten de EU, en onder welke waarborg?
4. Heeft de SDK een eigen privacy manifest en handtekening, en kloppen de Required Reason API's?
5. Wat zijn de privacylabels van de SDK, en blijven onze labels waar? (Zelf in te vullen, niet de claim van de aanbieder overnemen.)
6. Kan de integratie worden beperkt tot een gesloten set events zonder vrije tekst?
7. Is er een uitschakelaar in de app, standaard uit?
8. Blijft `NSPrivacyTracking = false`?
9. Kunnen gegevens worden verwijderd op verzoek, en past dat bij de wis- en exportfunctie?
10. Is de afweging gemaakt dat laag 1 en 2 echt niet volstaan?

## Bronnen en controledatum

Alle Apple-pagina's op 12 december 2026 geraadpleegd. "Gelezen" = pagina opgehaald; "zoekresultaat" = alleen een uittreksel gezien.

- App Store Connect, metrics (impressies, productpaginaweergaven, downloads, sales, gebruik, abonnementsstanden en -rates): <https://developer.apple.com/help/app-store-connect/reference/app-metrics> (gelezen)
- App Store Connect, acquisition (bronsoorten, attributie): <https://developer.apple.com/help/app-store-connect-analytics/acquisition/acquisition> (gelezen)
- Analytics Reports API (categorieën, drempel van 5, ruis, aanvraagtypen): <https://developer.apple.com/help/app-store-connect-analytics/overview/analytics-reports-api> (gelezen)
- Product Page Optimization (wat te testen, behandelingen, 90 dagen, één test tegelijk, 90% betrouwbaarheid): <https://developer.apple.com/app-store/product-page-optimization/> (gelezen)
- App Store Connect, retentie: <https://developer.apple.com/help/app-store-connect-analytics/engagement/app-retention> (zoekresultaat via een Apple-spiegelhost; dag 7 en dag 30 niet bevestigd)
- App Store Connect, prestatiemetrics (definitie van productpaginaconversie): <https://developer.apple.com/help/app-store-connect/reference/reporting/performance-metrics/> (zoekresultaat)
- App Privacy details: <https://developer.apple.com/app-store/app-privacy-details/> (niet gelezen; criteria voor optionele vermelding niet gecontroleerd)
- EDPB Guidelines 2/2023 over het technische bereik van art. 5(3) ePrivacy: <https://www.edpb.europa.eu/our-work-tools/documents/public-consultations/2023/guidelines-22023-technical-scope-art-53-eprivacy_nl> (alleen de consultatiepagina gezien; definitieve tekst en de Nederlandse uitzondering voor privacyvriendelijke analyse niet gecontroleerd)
- Eigen repository: `Sources/FocusApp/Domain/Funnel.swift`, `Views/FunnelView.swift`, `Views/PrivacyView.swift`, `Views/OnboardingView.swift`, `Domain/OnboardingFlow.swift`, `Plus/PlusStore.swift`, `Plus/PlusConfig.swift`, `Plus/PaywallView.swift`, `Plus/InsightsPlusSections.swift`, `Store/AppStore.swift`, `Sources/Shared/PrivacyInfo.xcprivacy`, `project.yml`, `docs/privacy.md`, `docs/plus.md`, `docs/app-store-privacy.md`, `docs/privacy/app-privacy-labels.md`, `docs/privacy/verwerkingsregister.md`.
