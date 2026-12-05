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

- **Leeftijdsclassificatie**: geen van de categorieën (geweld, gokken, enzovoort) is van toepassing → 4+.
  Geen ongefilterde webtoegang, geen chat, geen gebruikerscontent die anderen zien.
- **Beschrijving**: noem dat Schermtijd-toestemming nodig is om apps te blokkeren en dat alles lokaal blijft.
- **Family Controls**: het Distribution-entitlement moet goedgekeurd zijn voor alle vier de bundle-ID's
  (`nl.focusapp.focus`, `.ActivityMonitor`, `.ShieldConfiguration`, `.ShieldAction`).
- **Review notes**: leg uit dat de reviewer Schermtijd-toestemming moet geven en apps in een blokkeerlijst moet kiezen
  voordat een studieblok kan starten.

## Zodra Vrienden live gaat (account + vriendenserver)

Vrienden is alleen zichtbaar als `FOCUSBLOK_API_BASE_URL` is ingevuld (of in Debug-builds als demo zonder netwerk).
Gaat een build met een echte server naar de App Store, dan klopt **Data Not Collected** niet meer. Pas dan aan:

**App Privacy in App Store Connect** (allemaal *Linked to the user*, *niet* voor tracking, doel *App Functionality*):

| Apple-categorie | Wat | Waarom |
|---|---|---|
| Contact Info → Email Address | e-mailadres | inloggen en wachtwoordherstel |
| Identifiers → User ID | gebruikersnaam en account-ID | vrienden vinden, ranglijst |
| Usage Data → Product Interaction | focusminuten per dag, totaal, XP, streak (alleen wat de gebruiker aanzet) | ranglijst |
| User Content → Other User Content | optionele toelichting bij een melding | moderatie (richtlijn 1.2) |

Niet verzameld, ook niet met account: Schermtijd-gegevens, gekozen apps/websites, taken, vakken, parkeerlijst,
tijdstippen van blokken, locatie, contacten.

**Privacy manifest** (`Sources/Shared/PrivacyInfo.xcprivacy`, `NSPrivacyCollectedDataTypes`): dezelfde vier met
`NSPrivacyCollectedDataTypeEmailAddress`, `…UserID`, `…ProductInteraction`, `…OtherUserContent`,
`NSPrivacyCollectedDataTypeLinked = true`, `NSPrivacyCollectedDataTypeTracking = false`,
doel `NSPrivacyCollectedDataTypePurposeAppFunctionality`.

**Verder:** privacyverklaring aanvullen (verwerker/hosting, bewaartermijnen, rechtsgrond: uitvoering overeenkomst),
een werkende privacy-URL in `SocialConfig.privacyPolicyURL`, en in de review notes een testaccount
(geen echt e-mailadres) plus uitleg waar Vrienden, Rapporteren, Blokkeren en Account verwijderen zitten.
Exportnaleving: alleen HTTPS via iOS zelf, dus `ITSAppUsesNonExemptEncryption = false` blijft kloppen.
