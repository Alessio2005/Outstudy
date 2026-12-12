# App Privacy Labels en privacy manifest (versie met account)

*Concept 5 december 2026, voor de release met account, vrienden en leaderboard op Supabase. Niets hiervan is in App
Store Connect gepubliceerd. Publiceren pas bij het indienen van die versie, met Alessio's akkoord.*

Basis: de Supabase-backend (`supabase/migrations/`, PR 10), het datacontract `docs/supabase-contract.md` en de
iOS-code van PR 7 (`Sources/FocusApp/Social/`). Apple-definities:
[App privacy details](https://developer.apple.com/app-store/app-privacy-details/).

## 1. Wat in App Store Connect moet staan

*"Do you or your third-party partners collect data from this app?"* → **Yes.** Alle typen: **App Functionality**,
**Linked to the user: ja**, **Used for tracking: nee**.

| Categorie | Type | Wat precies | Waarom dit type |
|---|---|---|---|
| Identifiers | **User ID** | account-ID (uuid) en gebruikersnaam | Apple: "screen name, handle, account ID" |
| Contacts | **Contacts** | vriendenlijst, verzoeken, blokkades | Apple noemt uitdrukkelijk "social graph" |
| Usage Data | **Product Interaction** | gedeelde focusminuten per dag, totaal, focus-XP, streak | gebruik van de app, opt-in |
| User Content | **Other User Content** | toelichting bij een melding (max. 500 tekens) en de gekozen reden | door de gebruiker geschreven tekst die de server bewaart |

**Niet** aanvinken:

| Type | Waarom niet |
|---|---|
| Email Address | Supabase-versie (v2) vraagt geen e-mail. Het interne adres `<uuid>@users.focusblok.invalid` is geen contactgegeven. **Komt e-mail terug** (wachtwoordherstel, open punt 1 van `docs/supabase-backend.md`), dan Email Address wél aanvinken |
| Name, Phone, Physical Address | niet gevraagd |
| Precise/Coarse Location | de tijdzone (`Europe/Amsterdam`) is geen locatie in Apple's zin, en IP-adressen in serverlogs gebruiken we niet om een locatie af te leiden. Gaat iemand IP-adressen wél voor locatie gebruiken: Coarse Location toevoegen |
| Diagnostics | geen eigen crash-SDK. Apple's eigen crashrapporten tellen niet mee |
| Other Usage Data, Browsing/Search History | niet verzameld. Opzoeken van een gebruikersnaam wordt niet bewaard (alleen een teller tegen misbruik, 2 dagen) |
| Health, Financial, Sensitive Info, Purchases | niet verzameld. Schermtijd-gegevens, gekozen apps en pogingen verlaten het toestel niet (compliance C-1) |
| Customer Support | er is geen supportformulier in de app; mail gaat buiten de app om |

**Tracking:** nee. Geen SDK's van derden die tracken, geen advertenties, geen koppeling met data van anderen.

**Privacy Policy URL:** `https://alessio2005.github.io/Outstudy/privacy` (pas na Alessio's akkoord publiceren, met de
tekst van [privacyverklaring-account.md](privacyverklaring-account.md)). Verandert de appnaam of het domein, dan ook
`AppLinks.swift` en deze URL aanpassen.

## 2. Verschil met wat nu (niet gepubliceerd) in App Store Connect staat

Op 5 december 2026 vulde een andere sessie via Alessio's browser in: **Email Address, Contacts, User ID, Product
Interaction** (App Functionality, linked, geen tracking). Niet gepubliceerd; Privacy Policy URL nog leeg.

| Type | In ASC nu | Moet zijn | Actie bij indienen |
|---|---|---|---|
| Email Address | ✅ | ❌ (zolang er geen e-mail is) | **Uitvinken** |
| User ID | ✅ | ✅ | ongewijzigd |
| Contacts | ✅ | ✅ | ongewijzigd |
| Product Interaction | ✅ | ✅ | ongewijzigd |
| Other User Content | ❌ | ✅ | **Toevoegen** (App Functionality, linked, geen tracking) |
| Privacy Policy URL | leeg | URL hierboven | Invullen na publicatie van de pagina |

Ik heb dit niet in App Store Connect gecontroleerd of veranderd (geen toegang vanuit deze sessie en geen akkoord).
De stand hierboven komt uit de projectnotities van die sessie. Controleer het zelf even in *App Store Connect > Outstudy >
App Privacy* voordat je publiceert.

**Belangrijk:** de labels gelden voor de hele app, ook voor de huidige versie zonder account. Publiceer ze dus pas
wanneer je de versie mét account indient. Tot die tijd blijft "Data Not Collected" correct.

## 3. Privacy manifest (PrivacyInfo.xcprivacy) per target

### Huidige stand (december 2026, groei-implementatie)

De app-target heeft nu een eigen manifest met de vier typen uit tabel 1 (`Sources/FocusApp/PrivacyInfo.xcprivacy`) en
`project.yml` sluit het gedeelde manifest voor de app uit (stap 1 en 2 hieronder zijn gedaan; stap 3 en 4 blijven handwerk bij
het indienen). De extensies en de widget houden `Sources/Shared/PrivacyInfo.xcprivacy`: geen tracking, geen verzamelde
gegevens, Required Reason API *UserDefaults* (`1C8F.1` App Group, `CA92.1` eigen app). Niet op een Mac gebouwd of in Xcode
gecontroleerd; de CI-stap *Check privacy manifests* controleert alle bundels.

### Stand van PR 5/7 (voor de overstap)

Eén manifest in `Sources/Shared/PrivacyInfo.xcprivacy`. Omdat `Sources/Shared` in alle targets zat, kreeg
elke bundel een kopie. Inhoud: geen tracking, geen verzamelde gegevens, Required Reason API *UserDefaults*.

### Controle van de code (branch van PR 7, 5 december 2026)

| Required Reason API-categorie | Gevonden? | Waar | Reden |
|---|---|---|---|
| UserDefaults | ja | `FocusShared.swift` (App Group, terugval `.standard`), `ScreenshotMode.swift` (`.standard`) | `1C8F.1` + `CA92.1`: klopt |
| File timestamp (`creationDate`, `modificationDate`, `attributesOfItem`, `resourceValues`) | nee in eigen code | `LocalFiles.swift`/`AppStore.swift` gebruiken alleen schrijven/verwijderen | n.v.t. |
| System boot time (`systemUptime`, `mach_absolute_time`) | nee | | n.v.t. |
| Disk space | nee | | n.v.t. |
| Active keyboards | nee | | n.v.t. |

Nieuwe netwerkcode (`HTTPSocialAPI.swift`, `URLSession` ephemeral) en Keychain (`TokenStore.swift`, `SecItem*` met
`AfterFirstUnlockThisDeviceOnly`) zijn **geen** Required Reason API's en hoeven niet in het manifest. Geen tracking-domeinen.

**supabase-swift.** Gaat de app de officiële SDK gebruiken (zoals `docs/supabase-contract.md` voorstelt), dan levert die
een eigen manifest mee (`Sources/Helpers/PrivacyInfo.xcprivacy` in supabase/supabase-swift, gecontroleerd op 5 december
2026): alleen *File timestamp* `C617.1`, geen verzamelde gegevens, geen tracking. Dat hoeft niet in ons manifest. De
verzamelde gegevens moeten wél in óns app-manifest, want de SDK weet niet wat wij ermee doen. Rechtstreeks HTTPS
(zonder SDK) verandert niets aan deze controle.

### Wat er moet veranderen bij de release met account

Alleen de **app-target** verzamelt gegevens; de drie extensies hebben geen netwerkcode en blijven leeg.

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

Dit is nu wel gedaan: de Release-build heeft een server-URL (`project.yml`), dus het app-manifest noemt de gegevens.
