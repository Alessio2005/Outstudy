# Testplan: gegevens exporteren, corrigeren en verwijderen

*Concept 5 december 2026. Voor de Supabase-versie (PR 10) en de iOS-app met account (PR 7, na omzetting naar
Supabase). Afspraak met fase 2 (beveiliging): die thread test autorisatie (IDOR/BOLA, tokens, rate limits); dit plan
test of de AVG-rechten volledig werken. Overlap (verwijderen, wachtwoord) staat hier één keer en wordt daar alleen
op autorisatie getest.*

Uitvoeren: lokaal met `supabase start` + `supabase/tests/e2e_api.py`, en één keer met de echte app op TestFlight.
Gebruik drie testaccounts: **A** (onderwerp), **B** (vriend van A), **C** (geblokkeerd door A, heeft A gemeld).

## 0. Voorbereiding (vult alle tabellen)

1. A registreert (16+ aangevinkt, `acceptedPrivacyVersion` = `2026-12`), logt in op twee toestellen of twee sessies.
2. A zet alle drie de cijfers op delen en uploadt cijfers met 5 dagen.
3. A en B worden vrienden; A stuurt C een verzoek; A maakt een uitnodigingscode.
4. A blokkeert C. C meldt A met toelichting "test". A meldt B met toelichting "test2".

## 1. Inzage en meenemen (art. 15 en 20)

| # | Stap | Verwacht |
|---|---|---|
| E-1 | A: *Account > Download mijn gegevens* (`rpc/export_my_data`) | JSON-bestand, deelbaar via het deelvenster, leesbaar (camelCase, ISO-datums) |
| E-2 | Vergelijk met de database (`select` als `postgres` op alle tabellen voor A's id) | Elk veld dat over A bewaard is, staat in de export, behalve wat in "bewust niet" staat |
| E-3 | Export bevat geen gegevens van anderen behalve hun gebruikersnaam en id (vrienden, verzoeken, blokkades) | Geen cijfers, tijdzone of instellingen van B of C |
| E-4 | Export bevat de meldingen die A deed (`reportsYouMade`), met toelichting | ✅ |
| E-5 | Export zonder geldige sessie | `401` |
| E-6 | iOS: tijdelijk exportbestand wordt verwijderd bij verlaten scherm en bij uitloggen | Geen `Outstudy-account-export.json` meer in `tmp` |
| E-7 | Lokale export (*Profiel > Instellingen > Exporteer mijn gegevens*) werkt ook met account | Lokale gegevens, geen tokens in het bestand |

**Gevonden bij het lezen van `export_my_data` (PR 10), voorstel aan de Supabase-thread:**
- **Ontbreekt: sessies** (aangemaakt, laatst ververst, IP-adres, user agent). Dat zijn persoonsgegevens over A;
  toevoegen als `sessions: [{createdAt, refreshedAt, ip, userAgent}]`.
- **Ontbreekt: `lastActiveAt`** zodra het voorstel uit `bewaartermijnen-voorstel.sql` erin zit.
- **Ontbreekt: verbanning** (`banned_at`), als `me_json` die niet al toont.
- **Bewust niet:** meldingen óver A. Die bevatten gegevens van de melder (art. 15 lid 4 AVG: rechten van anderen).
  Redelijk compromis: `reportsAboutYou: [{reason, createdAt, resolvedAt, resolution}]` zonder melder en zonder
  toelichting. Beslissing aan Alessio; tot die tijd vermeldt de privacyverklaring dat je dit per mail kunt opvragen.
- **Bewust niet:** wachtwoord-hash, interne rate-limit-tellers (2 dagen, alleen hash/ID).

## 2. Corrigeren (art. 16)

| # | Stap | Verwacht |
|---|---|---|
| C-1 | A wijzigt gebruikersnaam | Nieuwe naam direct zichtbaar voor B (vriendenlijst, leaderboard); oude naam weer vrij |
| C-2 | Nogmaals binnen 30 dagen | `409 username_change_limit`, duidelijke tekst in de app |
| C-3 | Aanstootgevende of gereserveerde naam | `422 username_not_allowed` |
| C-4 | A zet *delen focusminuten* uit | `user_stats.total_focus_minutes` = null en `daily_focus` van A leeg, **direct**; A verdwijnt uit B's leaderboard voor minuten |
| C-5 | Idem voor XP en streak | Kolom null; weg uit B's leaderboard voor dat cijfer |
| C-6 | Delen weer aan | Pas na de volgende upload weer zichtbaar, oude waarden komen niet terug |
| C-7 | Tijdzone van iPhone wijzigen | Volgende upload zet `time_zone`; ongeldige tijdzone geeft `400` |
| C-8 | Na `force_rename` door moderator | A ziet de neutrale naam en kan meteen een nieuwe kiezen (`username_changed_at` = null) |

## 3. Verwijderen (art. 17)

| # | Stap | Verwacht |
|---|---|---|
| D-1 | A: *Account > Account verwijderen* met **fout** wachtwoord | `401 invalid_credentials`, niets verwijderd |
| D-2 | Met juist wachtwoord | `204`; app wist lokale sessie (Keychain leeg) en toont de app zonder account; lokale studiegegevens blijven |
| D-3 | Database na D-2: zoek A's id in **alle** tabellen (`auth.users`, `auth.sessions`, `auth.refresh_tokens`, `auth.identities`, `public.*`, `private.*`) | Nergens meer, behalve: melding van A over B met `reporter_id = null` |
| D-4 | Melding van C over A | Verdwenen (cascade op `reported_id`) |
| D-5 | B's vriendenlijst en leaderboard | A is weg |
| D-6 | Oude access token van A (binnen 15 minuten) | Elke RPC geeft `401`/geen gegevens (sessie globaal uitgelogd; fase 2 test dit verder) |
| D-7 | Oude refresh token van A | Werkt niet meer |
| D-8 | A's oude gebruikersnaam | Weer vrij voor registratie |
| D-9 | `resolve_login` met A's oude naam | Nep-adres, inloggen faalt met `invalid_credentials` |
| D-10 | Supabase-logs (dashboard) | Bevatten nog IP-adressen tot de logtermijn (1/7 dagen): klopt met privacyverklaring |
| D-11 | Lokaal *Alle gegevens wissen* terwijl ingelogd | Wist ook de Keychain-sessie (anders blijft het account ingelogd op een "leeg" toestel). Code in PR 7 doet dit al (`MoreView.wipe()` roept `social.logout()` aan); account op de server blijft bestaan en dat zegt de app ook |
| D-12 | App verwijderen terwijl ingelogd | Keychain-items blijven op iOS bestaan na verwijderen. Na herinstallatie mag de app **niet** stil weer ingelogd zijn: bij eerste start Keychain wissen (supabase-swift `KeychainStorage` noemt dezelfde aanpak met een first-launch-vlag). **Ontbreekt nu in PR 7**: meenemen bij de omzetting naar Supabase |

## 4. Bewaartermijnen (automatisch)

Zie de pgTAP-voorstellen onderaan [`bewaartermijnen-voorstel.sql`](bewaartermijnen-voorstel.sql). Plus:

| # | Stap | Verwacht |
|---|---|---|
| R-1 | Dagcijfer van 63 dagen geleden uploaden | Geweigerd of meteen gewist |
| R-2 | `select private.run_retention();` na tijdreizen in testdata (zet `created_at` terug) | Aantallen in het resultaat kloppen |
| R-3 | `cron.job` bevat `focusblok-retention` in productie | Eén rij, elk uur |

## 5. Verzoeken per e-mail (handmatig proces)

| # | Situatie | Aanpak |
|---|---|---|
| M-1 | Iemand mailt "verwijder mijn account" maar kan niet inloggen | Er is geen e-mail gekoppeld, dus geen manier om eigendom te bewijzen. Vraag om in te loggen en het in de app te doen. Lukt dat niet: leg uit dat het account na 24 maanden zonder gebruik automatisch verdwijnt. Niet verwijderen op alleen een mail (iemand kan zo andermans account laten wissen) |
| M-2 | Inzage in meldingen over jezelf | Gegevens zonder melder en zonder toelichting geven, binnen 1 maand |
| M-3 | Ouder meldt account van kind onder 16 | Account verwijderen na redelijke controle (gebruikersnaam noemen); vastleggen in het register van verzoeken |

Houd een eenvoudig **register van verzoeken** bij (datum, soort, afgehandeld op, hoe), bijvoorbeeld een tabblad in
het verwerkingsregister. Termijn: 1 maand, eenmalig verlengbaar met 2 maanden bij complexe verzoeken (art. 12 lid 3).
