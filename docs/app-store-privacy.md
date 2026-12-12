# App Store Connect: privacygegevens invullen

*Bijgewerkt 12 december 2026 en nagelopen tegen de code op `main`. Niets hiervan is door deze documentatie in App Store Connect
(ASC) ingevuld of gepubliceerd; 👤 = Alessio.*

## Kort

De vorige versie van dit document ging uit van "geen netwerkverkeer, geen account, **Data Not Collected**". Dat klopt niet meer:

- De **Release-build bevat een Supabase-URL en publishable key** (`project.yml`, build settings `FOCUSBLOK_SUPABASE_URL` en
  `FOCUSBLOK_SUPABASE_KEY`). `SocialConfig.mode` geeft dan `.live`, dus de accountfuncties (vrienden, ranglijst, Samen, inloggen met
  Apple of Google) zijn in een Release-build zichtbaar en sturen gegevens naar de server.
- Daarom is het juiste antwoord: *"Do you or your third-party partners collect data from this app?"* → **Yes**, met de vier typen
  hieronder. Het label wordt dan **niet** *Data Not Collected*.

Laatst bekend in ASC (audit van 12 december 2026, niet door deze documentatie gecontroleerd): label al gepubliceerd met precies
deze vier typen, allemaal *App Functionality* en *Linked to You*, zonder tracking. 👤 Controleer dat zelf in *App Store Connect >
je app > App Privacy*.

## App Privacy: wat je invult

Alle typen: **Purpose = App Functionality**, **Linked to the user = ja**, **Used for tracking = nee**. Reden voor *linked*: ze hangen
aan je account-ID. Reden voor *niet tracking*: geen advertenties, geen koppeling met gegevens van anderen, geen SDK's van derden.

| Categorie | Type | Wat precies | Alleen met account? |
|---|---|---|---|
| Identifiers | **User ID** | account-ID, gebruikersnaam, en bij Apple/Google-login de vaste aanbieder-ID (`sub`) | ja |
| Contacts | **Contacts** | vriendenlijst, verzoeken, blokkades, groepsleden (de "sociale graaf") | ja |
| Usage Data | **Product Interaction** | gedeelde focusminuten per dag, totaal, focus-XP, streak, en in Samen "studeert nu" met eindtijd | ja, en alleen wat je zelf deelt |
| User Content | **Other User Content** | toelichting en reden bij een melding (max. 500 tekens), groepsnaam | ja |

**Niet aanvinken** (en waarom):

| Type | Waarom niet |
|---|---|
| Email Address, Name, Phone | Outstudy vraagt ze niet. Ook niet bij Apple/Google-login: de app vraagt geen scopes voor e-mail of naam (`docs/social-login.md`). Het interne inlogadres `<uuid>@users.focusblok.invalid` is geen mailbox |
| Health & Fitness | Apple Health (slaap en stappen) wordt alleen op het toestel gelezen en niet bewaard of verstuurd |
| Purchases | Aankopen van Plus lopen via StoreKit en blijven bij Apple en op de iPhone; Outstudy stuurt niets over Plus naar een server |
| Location | Alleen de tijdzone (`Europe/Amsterdam`) gaat mee, geen locatie |
| Browsing History, Search History, Diagnostics | Niet verzameld. Er is geen eigen crash-SDK; crashrapporten die Apple zelf verzamelt tellen niet mee |
| Sensitive Info, Financial Info | Niet verzameld |

**Schermtijd-gegevens.** Alles wat via Family Controls, DeviceActivity en ManagedSettings binnenkomt (gekozen apps, pogingen op het
blokkeerscherm, schermtijd) verlaat het toestel nooit en de extensies hebben geen netwerkcode.

**Lokale meting (Eerste stappen).** `Funnel.swift` bewaart alleen op het toestel (`funnel.json`) wanneer stappen gebeurden en een
paar tellers. Het wordt nergens automatisch verstuurd; de gebruiker kan zelf een samenvatting delen. Omdat het het toestel niet
verlaat, telt het niet als *collected*. **Controleer dit opnieuw zodra een meetroute naar buiten komt** (zie [plus.md](plus.md#meting-wat-er-wel-en-niet-is)): dan hoort er een
label bij, en een opt-in.

**Open punt (👤, privacyadvies).** De server bewaart bij inlogsessies een IP-adres en apparaattype (`docs/privacy.md` §4) en houdt
misbruiktellers bij (IP-hash). Apple heeft geen apart type "IP-adres"; het huidige label noemt geen type daarvoor. Beoordeel of dat
voor jullie gebruik (beveiliging en misbruik, korte bewaartermijn) volstaat. Dit is geen juridisch advies.

## Privacy manifest: de stand op `main` wijkt af van het label

| Bundel | Manifest op `main` | Zou moeten zijn |
|---|---|---|
| App (`Focus`) | `Sources/Shared/PrivacyInfo.xcprivacy`: **geen verzamelde gegevens** | de vier typen hierboven |
| ActivityMonitor, ShieldConfiguration, ShieldAction, OutstudyWidget | hetzelfde gedeelde manifest: geen verzamelde gegevens | klopt (geen netwerk) |

De app-target deelt het lege manifest in `Sources/Shared`; het sjabloon met de vier typen
(`docs/compliance/PrivacyInfo-met-account.xcprivacy`) is nooit in de app-target gekomen (`project.yml` sluit niets uit). Het manifest
van de app zegt dus *niets verzameld* terwijl het label *vier typen* zegt. Dat is een **mismatch die App Review of Apples
privacyrapport kan opmerken**. De oplossing is een code- en configuratiewijziging (een eigen manifest voor de app-target en het
gedeelde manifest daar uitsluiten) die buiten dit documentatiewerk valt; zie [privacy/app-privacy-labels.md](privacy/app-privacy-labels.md) §3
en [release-checklist.md](release-checklist.md) §B. Controleer na de fix in Xcode: *Product > Archive > Organizer > Generate Privacy
Report*; het moet precies de vier typen tonen.

Required Reason API's: alleen UserDefaults (`1C8F.1` voor de App Group, `CA92.1` voor de eigen app). Een zoekopdracht in `Sources`
(12 december 2026) vond geen bestandsdatums, opstarttijd, schijfruimte of toetsenborden. Netwerk en Keychain zijn geen Required
Reason API's. De app gebruikt geen SDK's van derden (`project.yml` heeft geen packages), dus er zijn ook geen SDK-manifesten.

## Overige velden

- **Privacy Policy URL**: `AppLinks.privacyPolicy` in de code. Gebruik in ASC exact dezelfde URL. Controleer dat hij bereikbaar is
  ([release-checklist.md](release-checklist.md) §A). De tekst staat in [privacy.md](privacy.md).
- **Leeftijdsclassificatie**: [app-store-metadata.md](app-store-metadata.md) §1 (de vragenlijst is nagelopen voor Samen).
- **Beschrijving**: noem dat Schermtijd-toestemming nodig is om apps te blokkeren, dat een account optioneel is en dat Apple Health
  optioneel en alleen-lezen is ([app-store-metadata.md](app-store-metadata.md)).
- **Family Controls**: het Distribution-entitlement moet goedgekeurd zijn voor alle vier de bundle-ID's met dat entitlement
  (`nl.focusapp.focus`, `.ActivityMonitor`, `.ShieldConfiguration`, `.ShieldAction`). De widget (`.OutstudyWidget`) heeft het niet nodig.
  Of Apple dit goedgekeurd heeft, staat niet in de repository. 👤
- **Review notes**: [review-notes.md](review-notes.md).
- **Encryptie**: `ITSAppUsesNonExemptEncryption = false` staat in `project.yml`; de app gebruikt alleen HTTPS en Apple-frameworks.

## Wanneer dit document opnieuw nalopen

Bij elke wijziging in wat de server ontvangt (nieuwe velden of RPC's), bij een SDK, analytics (ook eigen), crashrapportage van
derden, een meetroute buiten het toestel, of nieuwe Apple-login-scopes. Eerst de code, dan het manifest, dan het ASC-label, dan de
privacyverklaring.
