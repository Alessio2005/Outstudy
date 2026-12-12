# Privacy en wetgeving (productie fase 3)

*5 december 2026, bijgewerkt 12 december 2026. Werk voor de versie met account, vrienden, Samen en Apple/Google-login op Supabase
(EU, Frankfurt). Geen juridisch advies: laat de teksten bij twijfel nalezen (bijv. door de juridische hulp van Saxion of het
Juridisch Loket).*

**Stand 12 december 2026.** De definitieve privacyverklaring is [`../privacy.md`](../privacy.md) (NL en EN, versie 2026-12). Het
concept `privacyverklaring-account.md` is daarin opgegaan en is nu een verwijzing. In `privacy.md` zijn op 12 december
studiegroepjes (Samen), Apple/Google-login, de Plus-opmerking en het verwijderen via Apple/Google toegevoegd. 👤 Lees dat na voordat
je publiceert; of dit een nieuwe `privacyVersion` (nu `2026-12` in `SocialConfig.swift`) vraagt, beslis jij.

| Bestand | Wat | Checklistpunt |
|---|---|---|
| [`../privacy.md`](../privacy.md) | **Privacyverklaring NL + EN** (versie met account; dit is de tekst voor de privacy-URL). `privacyverklaring-account.md` is alleen nog een verwijzing | Privacyverklaring |
| [app-privacy-labels.md](app-privacy-labels.md) | App Store-labels, verschil met wat nu in App Store Connect staat, controle `PrivacyInfo.xcprivacy` per target | Labels, privacy manifest |
| [`../compliance/PrivacyInfo-met-account.xcprivacy`](../compliance/PrivacyInfo-met-account.xcprivacy) | Manifest voor de app-target bij de release met account. **Nog niet in de app-target gebruikt**: zie [../app-store-privacy.md](../app-store-privacy.md) | Privacy manifest |
| [`../voorwaarden.md`](../voorwaarden.md), [`../support.md`](../support.md) | Gebruiksvoorwaarden NL + EN en supportpagina, afgestemd op Supabase (geen e-mail) | Voorwaarden en contact |
| [bewaartermijnen.md](bewaartermijnen.md) + [bewaartermijnen-voorstel.sql](bewaartermijnen-voorstel.sql) | Alle termijnen, bevindingen in PR 10 en SQL-voorstel (pg_cron) | Bewaartermijnen |
| [testplan-rechten.md](testplan-rechten.md) | Testplan exporteren, corrigeren, verwijderen + gevonden gaten | Rechten testen |
| [verwerkingsregister.md](verwerkingsregister.md) | Register van verwerkingen (art. 30) | Register |
| [datalekprocedure.md](datalekprocedure.md) | 72-uursprocedure, risicotabel, datalekregister | Datalekprocedure |

**Naam en talen.** Overal staat nu "Outstudy". Verandert de naam, vervang die in alle bestanden hierboven, in
`AppLinks.swift` en in het interne inlogdomein `users.focusblok.invalid` (dat laatste alleen in nieuwe accounts; het
is niet zichtbaar voor gebruikers). Komen er meer talen, dan is de Nederlandse tekst leidend en volgen vertalingen
dezelfde paragraafnummers.

## Invullijst

Dit moet Alessio (eventueel met Isabelle en Ties) beslissen of invullen. Er is niets gegokt. Op 12 december staan in `privacy.md` een
verantwoordelijke, adres en e-mailadres ingevuld (punt 1, 2 en 4); of de overige punten (5 t/m 9) zijn afgehandeld staat niet in de
repository, dus loop ze na. Het ingevulde e-mailadres is een studentenmailadres van Saxion: kies een adres dat niet verloopt als
je de opleiding verlaat (punt 4).

1. **Wie is verantwoordelijk?** Aanbeveling: **Alessio alleen**, omdat de app onder zijn Apple-developeraccount in de
   App Store staat. Isabelle en Ties blijven als makers genoemd. Kies je voor alle drie samen, dan is een korte
   onderlinge regeling nodig (art. 26 AVG) en moeten alle drie in de teksten.
2. **Woonplaats** (privacyverklaring §2, voorwaarden). Een volledig adres hoeft niet in de privacyverklaring; e-mail is
   genoeg als contactgegeven. Het volledige adres alleen in het verwerkingsregister (privé).
3. **KvK-nummer**: alleen als er een inschrijving is. Zonder inschrijving: weglaten.
4. **E-mailadressen**: privacy, contact en moderatie. Mag één adres zijn. Advies: een apart adres voor de app (bijv.
   een nieuw Gmail- of Proton-adres), zodat je het later aan iemand anders kunt overdragen. Daarna ook invullen in
   `docs/privacy.md` (huidige versie zonder account) en `docs/support.md`.
5. **Datum van publicatie** in privacyverklaring en voorwaarden.
6. **Back-ups** (§6 privacyverklaring): Free-plan zonder back-ups, of Pro/eigen back-ups met termijn. Hangt af van het
   besluit in fase 1. Ook de **logtermijn** (1 dag Free, 7 dagen Pro) in §4.
7. **Moderatiewebhook**: gebruik je er een (Discord, ntfy, …)? Zo ja: welke dienst, dan noem ik die als ontvanger.
   Zo nee: het punt uit §5 schrappen.
8. **Beheerders**: wie heeft toegang tot het Supabase-dashboard, en staat tweestapsverificatie aan?
9. **E-mailprovider** van het contactadres (voor het register).
10. **Supabase-DPA als pdf** downloaden en bewaren (geldt automatisch via de Terms; ondertekenen hoeft niet). Abonneer
    op wijzigingen in de subverwerkerslijst.
11. **Inzage in meldingen over jezelf**: wel of niet in de export (zie testplan, voorstel `reportsAboutYou` zonder
    melder en zonder toelichting).
12. **Handelaarsstatus (DSA) in App Store Connect.** Apple vraagt voor de EU of je "trader" bent. Ben je dat, dan
    toont Apple je adres en telefoonnummer openbaar. Voor een gratis studieproject zonder inkomsten is "geen handelaar"
    waarschijnlijk juist, maar kijk wat er nu ingesteld staat en beslis dit bewust.
13. **Telefoonnummer en back-upcontact** voor de datalekprocedure (alleen intern).

## Wat andere threads moeten doen

- **Supabase-backend:** `bewaartermijnen-voorstel.sql` als migratie met tests; `export_my_data` aanvullen (sessies,
  `lastActiveAt`, verbanning); in `docs/supabase-backend.md` de back-up-regel (Free heeft geen back-ups) en de
  doorgifte-grondslag (SCC's, niet DPF) corrigeren.
- **iOS (omzetting naar Supabase):** e-mailvelden uit Account/registratie halen (v2 heeft geen e-mail); bij eerste start
  na (her)installatie de Keychain-sessie wissen; `acceptedPrivacyVersion` = `2026-12`; manifest-overstap uit
  `app-privacy-labels.md` §3.
- **Fase 2 (beveiliging):** autorisatietests rond verwijderen en tokens (testplan D-6, D-7).
- **Fase 4 (Apple):** App Privacy in App Store Connect: Email uit, Other User Content erbij, URL invullen; pas bij
  indienen publiceren.
- **Publiceren (GitHub Pages):** pas na uitdrukkelijk akkoord van Alessio.
