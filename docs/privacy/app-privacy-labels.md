# App Privacy Labels en privacy manifest (versie met account)

*Opgesteld 5 december 2026, bijgewerkt 12 december 2026 tegen de code op `main`. Niets hiervan is door deze documentatie in App
Store Connect ingevuld of gepubliceerd; dat doet 👤 Alessio. Samenvatting voor het invullen: [../app-store-privacy.md](../app-store-privacy.md).*

**Belangrijkste wijziging sinds 5 december:** de Release-build heeft nu een Supabase-URL en publishable key (`project.yml`). De
accountfuncties zijn dus in Release live en *Data Not Collected* is niet meer juist. Zie §2 en §3.

Basis: de Supabase-backend (`supabase/migrations/`, PR 10), het datacontract `docs/supabase-contract.md` en de
iOS-code van PR 7 (`Sources/FocusApp/Social/`). Apple-definities:
[App privacy details](https://developer.apple.com/app-store/app-privacy-details/).

## 1. Wat in App Store Connect moet staan

*"Do you or your third-party partners collect data from this app?"* → **Yes.** Alle typen: **App Functionality**,
**Linked to the user: ja**, **Used for tracking: nee**.

| Categorie | Type | Wat precies | Waarom dit type |
|---|---|---|---|
| Identifiers | **User ID** | account-ID (uuid), gebruikersnaam en bij Apple/Google-login de vaste aanbieder-ID (`sub`) | Apple: "screen name, handle, account ID" |
| Contacts | **Contacts** | vriendenlijst, verzoeken, blokkades, groepsleden en uitnodigingen (Samen) | Apple noemt uitdrukkelijk "social graph" |
| Usage Data | **Product Interaction** | gedeelde focusminuten per dag, totaal, focus-XP, streak, en (opt-in per groepje) "studeert nu" met begin- en eindtijd | gebruik van de app, opt-in |
| User Content | **Other User Content** | toelichting bij een melding (max. 500 tekens), de gekozen reden en groepsnamen | door de gebruiker geschreven tekst die de server bewaart |

**Niet** aanvinken:

| Type | Waarom niet |
|---|---|
| Email Address | Supabase-versie (v2) vraagt geen e-mail, ook niet bij Apple- of Google-login (geen e-mailscope). Het interne adres `<uuid>@users.focusblok.invalid` is geen contactgegeven. **Komt e-mail terug** (wachtwoordherstel, open punt 1 van `docs/supabase-backend.md`), dan Email Address wél aanvinken |
| Name, Phone, Physical Address | niet gevraagd |
| Precise/Coarse Location | de tijdzone (`Europe/Amsterdam`) is geen locatie in Apple's zin, en IP-adressen in serverlogs gebruiken we niet om een locatie af te leiden. Gaat iemand IP-adressen wél voor locatie gebruiken: Coarse Location toevoegen |
| Diagnostics | geen eigen crash-SDK. Apple's eigen crashrapporten tellen niet mee |
| Other Usage Data, Browsing/Search History | niet verzameld. Opzoeken van een gebruikersnaam wordt niet bewaard (alleen een teller tegen misbruik, 2 dagen) |
| Health, Financial, Sensitive Info, Purchases | niet verzameld. Apple Health (slaap, stappen) wordt alleen op het toestel gelezen en niet bewaard of verstuurd; Plus-aankopen lopen via StoreKit en niets daarover gaat naar de server. Schermtijd-gegevens, gekozen apps en pogingen verlaten het toestel niet (compliance C-1) |
| Customer Support | er is geen supportformulier in de app; mail gaat buiten de app om |

**Tracking:** nee. Geen SDK's van derden die tracken, geen advertenties, geen koppeling met data van anderen.

**Privacy Policy URL:** de waarde van `AppLinks.privacyPolicy` (nu `https://alessio2005.github.io/focus-ios/privacy`), met de tekst van
[../privacy.md](../privacy.md). De repository heet nu `Outstudy` en haar Pages-homepage is `https://alessio2005.github.io/Outstudy/`;
of het oude pad nog werkt is niet gecontroleerd. 👤 Zie [../release-checklist.md](../release-checklist.md) §A. Verandert het domein, dan
ook `AppLinks.swift` en ASC gelijk zetten.

## 2. Verschil met wat in ASC staat

Laatst bekend (ASC-audit van 12 december 2026, door deze documentatie niet opnieuw gecontroleerd): het label is al **gepubliceerd** met
**User ID, Contacts, Product Interaction en Other User Content** (App Functionality, linked, geen tracking), dus gelijk aan tabel 1.
Email Address staat er niet meer op. De eerdere stand van 5 december (Email Address erbij, Other User Content ontbrak) is dus bijgewerkt.

De oude waarschuwing "publiceer de labels pas bij de versie met account; tot dan blijft Data Not Collected correct" geldt niet meer: de
Release-build bevat de server-URL, dus de accountfuncties zijn er. 👤 Controleer in *App Store Connect > Outstudy > App Privacy* dat het
label overeenkomt met tabel 1, ook na elke wijziging aan wat de app naar de server stuurt.

## 3. Privacy manifest (PrivacyInfo.xcprivacy) per target

### Huidige stand op `main` (12 december 2026)

Eén manifest in `Sources/Shared/PrivacyInfo.xcprivacy`. Omdat `Sources/Shared` in alle vijf de targets zit (`Focus`, `ActivityMonitor`,
`ShieldConfiguration`, `ShieldAction`, `OutstudyWidget`), krijgt elke bundel een kopie. Inhoud: geen tracking, **geen verzamelde
gegevens**, Required Reason API *UserDefaults* (`1C8F.1` App Group, `CA92.1` eigen app).

**Dit klopt voor de vier extensies en de widget, maar niet voor de app.** De app verzamelt (met account) de vier typen uit tabel 1,
terwijl haar manifest "niets" zegt. Het sjabloon in `docs/compliance/PrivacyInfo-met-account.xcprivacy` is nooit naar
`Sources/FocusApp/` gekopieerd en `project.yml` sluit het gedeelde manifest niet uit voor de app (nagelopen op `main`). De CI-stap
*Check privacy manifests* in `ios-build.yml` controleert alleen of elk manifest bestaat, geldig is en `1C8F.1` bevat; hij vergelijkt
het niet met de labels, dus dit valt in CI niet op. Dit moet vóór indienen worden rechtgezet (stap 1 tot 4 hieronder). 👤/dev

### Controle van de code (5 december 2026; op 12 december 2026 opnieuw met een zoekopdracht in `Sources` nagelopen: geen nieuwe categorieën)

| Required Reason API-categorie | Gevonden? | Waar | Reden |
|---|---|---|---|
| UserDefaults | ja | `FocusShared.swift` (App Group, terugval `.standard`), `ScreenshotMode.swift` (`.standard`) | `1C8F.1` + `CA92.1`: klopt |
| File timestamp (`creationDate`, `modificationDate`, `attributesOfItem`, `resourceValues`) | nee in eigen code | `LocalFiles.swift`/`AppStore.swift` gebruiken alleen schrijven/verwijderen | n.v.t. |
| System boot time (`systemUptime`, `mach_absolute_time`) | nee | | n.v.t. |
| Disk space | nee | | n.v.t. |
| Active keyboards | nee | | n.v.t. |

Netwerkcode (`SupabaseSocialAPI.swift`, `URLSession`) en Keychain (`TokenStore.swift`, `SecItem*` met
`AfterFirstUnlockThisDeviceOnly`) zijn **geen** Required Reason API's en hoeven niet in het manifest. Geen tracking-domeinen.

**supabase-swift.** De app gebruikt de officiële SDK niet (`project.yml` heeft geen packages; `SupabaseSocialAPI` praat rechtstreeks via HTTPS). Gaat dat veranderen, dan levert die
een eigen manifest mee (`Sources/Helpers/PrivacyInfo.xcprivacy` in supabase/supabase-swift, gecontroleerd op 5 december
2026): alleen *File timestamp* `C617.1`, geen verzamelde gegevens, geen tracking. Dat hoeft niet in ons manifest. De
verzamelde gegevens moeten wél in óns app-manifest, want de SDK weet niet wat wij ermee doen. Rechtstreeks HTTPS
(zonder SDK) verandert niets aan deze controle.

### Wat er moet veranderen bij de release met account

Alleen de **app-target** verzamelt gegevens; de drie Schermtijd-extensies en de widget hebben geen netwerkcode en blijven leeg.

1. Kopieer [`../compliance/PrivacyInfo-met-account.xcprivacy`](../compliance/PrivacyInfo-met-account.xcprivacy)
   (bijgewerkt in deze PR: Email eruit, Other User Content erbij) naar `Sources/FocusApp/PrivacyInfo.xcprivacy`.
2. Zorg dat de app maar **één** manifest krijgt. Twee bestanden met dezelfde naam in één bundel geeft de buildfout
   *Multiple commands produce …/PrivacyInfo.xcprivacy*. In `project.yml` bij target `Focus`:

   ```yaml
   sources:
     - Sources/FocusApp
     - path: Sources/Shared
       excludes:
         - PrivacyInfo.xcprivacy
   ```

   De extensies houden `Sources/Shared/PrivacyInfo.xcprivacy` (leeg, alleen UserDefaults).
3. Controleer na de build het privacyrapport: Xcode → *Product > Archive* → *Organizer* → rechtsklik op het archief →
   *Generate Privacy Report*. Het rapport moet precies de vier typen uit tabel 1 tonen.
4. Houd manifest en App Store Connect-labels gelijk (tabel 1). Komt e-mail terug: in beide Email Address toevoegen.

Dit is op `main` nog niet gedaan. Het uitgangspunt "zolang de Release-build geen server-URL heeft, moet het manifest leeg blijven"
is vervallen: de Release-build heeft nu een server-URL.
