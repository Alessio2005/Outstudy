# App Store Connect: privacygegevens invullen

Gebaseerd op de code van FocusBlok (december 2026): geen netwerkverkeer, geen SDK's van derden, geen account.
Controleer dit opnieuw zodra er een SDK, analytics, crashrapportage van derden of een netwerkfunctie bijkomt.

## App Privacy (App Store Connect > je app > App Privacy)

1. **Privacy Policy URL**: de openbare URL van [privacy.md](privacy.md) (bijvoorbeeld via GitHub Pages).
2. **Data Collection**: *"Do you or your third-party partners collect data from this app?"* → **No, we do not collect data from this app.**
   - Reden: Apple telt gegevens die alleen op het toestel worden verwerkt en niet van het toestel worden verstuurd,
     niet als *collected*. FocusBlok verstuurt niets.
   - Het label in de App Store wordt dan **Data Not Collected**.
3. **Tracking**: geen. De privacy manifest (`Sources/Shared/PrivacyInfo.xcprivacy`) zegt `NSPrivacyTracking = false`.

Let op: crashrapporten en statistieken die Apple zelf verzamelt bij gebruikers die dat delen (*Share With App Developers*)
hoef je niet op te geven, zolang je geen eigen crash-SDK toevoegt.

## Overige velden

- **Leeftijdsclassificatie**: zie `app-store-compliance.md`, L-1 (de vragenlijst verandert met het leaderboard).
- **Beschrijving**: noem dat Schermtijd-toestemming nodig is om apps te blokkeren en dat alles lokaal blijft.
- **Family Controls**: het Distribution-entitlement moet goedgekeurd zijn voor alle vier de bundle-ID's
  (`nl.focusapp.focus`, `.ActivityMonitor`, `.ShieldConfiguration`, `.ShieldAction`).
- **Review notes**: leg uit dat de reviewer Schermtijd-toestemming moet geven en apps in een blokkeerlijst moet kiezen
  voordat een studieblok kan starten.

---

# Deel 2: met account en vriendenleaderboard

Gebruik dit pas bij de versie waarin accounts live gaan. Pas de labels aan **vóór** je die versie indient
(ze gelden voor de hele app) en houd ze gelijk aan `docs/compliance/PrivacyInfo-met-account.xcprivacy`.

*"Do you or your third-party partners collect data from this app?"* → **Yes**. Kies daarna:

| Categorie in App Store Connect | Type | Wat | Gebruik | Linked to user | Tracking |
|---|---|---|---|---|---|
| Contact Info | Email Address | e-mail (optioneel, pas na verificatie gekoppeld) | App Functionality | Ja | Nee |
| Identifiers | User ID | account-ID en gebruikersnaam | App Functionality | Ja | Nee |
| Contacts | Contacts | vriendenlijst (sociale graaf) | App Functionality | Ja | Nee |
| Usage Data | Product Interaction | focusminuten per dag (62 dagen), totaal, focus-XP, streak (`LeaderboardStats`) | App Functionality | Ja | Nee |

**Niet** aanvinken (want niet verzameld): naam, telefoon, locatie, gezondheid, browsegeschiedenis, zoekgeschiedenis,
diagnostics (zolang er geen crash-SDK is), advertentiegegevens, *Other User Content*. Schermtijd, gekozen apps en pogingen
verlaten het toestel niet (zie `docs/app-store-compliance.md`, C-1).

Komt er een crash-SDK of analytics bij → *Diagnostics* toevoegen en dit bestand bijwerken.
Privacybeleid-URL blijft `https://alessio2005.github.io/focus-ios/privacy` (met de tekst uit `privacy-account-concept.md`).
