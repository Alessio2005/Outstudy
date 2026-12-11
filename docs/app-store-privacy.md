# App Store Connect: privacygegevens invullen

Gebaseerd op de code van Outstudy (december 2026): geen netwerkverkeer, geen SDK's van derden, geen account.
Controleer dit opnieuw zodra er een SDK, analytics, crashrapportage van derden of een netwerkfunctie bijkomt.

## App Privacy (App Store Connect > je app > App Privacy)

1. **Privacy Policy URL**: de openbare URL van [privacy.md](privacy.md) (bijvoorbeeld via GitHub Pages).
2. **Data Collection**: *"Do you or your third-party partners collect data from this app?"* → **No, we do not collect data from this app.**
   - Reden: Apple telt gegevens die alleen op het toestel worden verwerkt en niet van het toestel worden verstuurd,
     niet als *collected*. Outstudy verstuurt niets.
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

Verplaatst en bijgewerkt voor de Supabase-versie: zie [privacy/app-privacy-labels.md](privacy/app-privacy-labels.md)
(labels, verschil met wat nu in App Store Connect staat, controle van het privacy manifest per target).
Kort: **User ID, Contacts, Product Interaction, Other User Content**; Email Address niet zolang er geen e-mail is.
Ook niet met "Doorgaan met Apple/Google": we vragen geen e-mailadres of naam en bewaren alleen de vaste aanbieder-ID
(valt onder User ID; zie [social-login.md](social-login.md)).
Privacybeleid-URL `https://alessio2005.github.io/focus-ios/privacy` met de tekst uit
[privacy/privacyverklaring-account.md](privacy/privacyverklaring-account.md).
