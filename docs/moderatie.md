# Moderatie Outstudy

*Versie 1 · 5 december 2026 · geldt voor de vriendenfunctie op Supabase (PR 10).*

Outstudy heeft weinig gebruikerscontent: alleen **gebruikersnamen** en de **cijfers op het vriendenleaderboard**.
Er is geen chat, geen profielfoto en geen vrije tekst die anderen zien. Toch eist Apple (richtlijn 1.2) voor elke app
met gebruikerscontent: een filter, melden, blokkeren, een gepubliceerd contactadres en **binnen 24 uur actie** op
meldingen. Dit document legt vast wie dat doet en hoe.

## 1. Wie (👤 Alessio vult in)

| Rol | Taak | Naam | Bereikbaar via |
|---|---|---|---|
| Verantwoordelijke (AVG) | Eindverantwoordelijk, beslist bij twijfel en bij bezwaar | Alessio | `[e-mail invullen]` |
| Moderator 1 | Meldingen dagelijks afhandelen | `[naam]` | `[e-mail / telefoon]` |
| Moderator 2 (vervanger) | Neemt over bij ziekte/vakantie van moderator 1, behandelt bezwaren tegen besluiten van moderator 1 | `[naam]` | `[e-mail / telefoon]` |
| Contactadres in de app en op de supportpagina | Ontvangt meldingen van buiten de app en bezwaren | — | `[support-adres, bijv. support@…]` |

Voorstel: Alessio is moderator 1; een tweede moderator is optioneel. Moderatoren krijgen toegang tot het
Supabase-project met de rol **Developer** of **Read-only + SQL**, nooit de secret key. Neem moderatoren op in het
verwerkingsregister (fase 3) als mensen die persoonsgegevens inzien.

## 2. Waar meldingen binnenkomen

1. Iemand tikt in de app op **Rapporteer** (vriendenlijst: veeg naar links of houd ingedrukt; leaderboard: houd een
   naam ingedrukt). Redenen: *ongepaste gebruikersnaam*, *valsspelen*, *intimidatie*, *anders*, plus optioneel 500
   tekens toelichting.
2. De melding komt in `private.reports` (niet bereikbaar voor de app). Daar staan: wie meldde, over wie, de
   gebruikersnaam **op het moment van melden**, reden, toelichting, tijd.
3. **Seintje naar de moderator (verplicht voor de 24-uurstermijn).** Zet in Supabase → *Vault* een secret
   `moderation_webhook_url`. Gratis opties:
   - **ntfy.sh**: kies een lang, willekeurig onderwerp (bijv. `focusblok-mod-` + 20 willekeurige tekens), installeer
     de ntfy-app en abonneer je; URL is `https://ntfy.sh/<onderwerp>`.
   - **Discord**: privéserver → kanaal → *Integraties* → *Webhook*.
   Het bericht bevat alleen de reden, de gebruikersnaam en het meldingsnummer, niet de toelichting en niet wie meldde.
4. Meldingen per e-mail (van buiten de app, bijv. van iemand zonder account) gaan naar het contactadres en worden
   op dezelfde manier behandeld.

## 3. Termijnen

| Wat | Termijn |
|---|---|
| Melding bekijken en besluiten | **binnen 24 uur** (Apple 1.2), ook in het weekend |
| Dringend (bedreiging, zelfbeschadiging, kind in gevaar) | direct, zie §6 |
| Bezwaar behandelen | binnen 7 dagen |
| Afgehandelde meldingen bewaren | 180 dagen, daarna automatisch gewist (pg_cron) |

Lukt 24 uur een keer niet (vakantie), dan neemt moderator 2 over. Spreek een vaste dagelijkse controle af, ook als
het seintje niet komt (bijv. 's avonds om 20:00).

## 4. Werkwijze

Open Supabase → *SQL Editor* van project `focusblok`.

```sql
-- 1. Open meldingen, oudste eerst
select * from private.open_reports();

-- 2. Meer context: eerdere meldingen over dezelfde persoon
select created_at, reason, reported_username, details, resolution
from private.reports where reported_id = '<reported_id>' order by created_at;
```

Beslis met deze tabel:

| Situatie | Actie | SQL |
|---|---|---|
| Niets aan de hand (bijv. naam is prima, ruzie zonder overtreding) | Geen actie | `select private.resolve_report('<id>', 'GEEN; <initialen>; <korte reden>');` |
| Ongepaste gebruikersnaam | Naam vervangen door `user_…`; de gebruiker kiest zelf een nieuwe | `select private.force_rename('<reported_id>');` daarna `resolve_report(…, 'HERNOEMD; …')` |
| Valsspelen (onmogelijke cijfers) | Eerste keer: geen ban, cijfers zijn per dag al begrensd. Herhaald of duidelijk opzet: ban | zie hieronder |
| Intimidatie, haat, seksuele naam, imitatie van Outstudy/Apple/moderator, herhaalde overtreding | Ban (nultolerantie, zie voorwaarden) | `select private.ban_user('<reported_id>');` daarna `resolve_report(…, 'BAN; …')` |
| Melding over een demo-account (App Review test het melden) | Geen actie | `resolve_report(…, 'GEEN; <initialen>; App Review-test')` |
| Misbruik van melden (spam) | Melder waarschuwen kan niet (geen e-mail); bij herhaling melder bannen | — |

Ook nuttig:

```sql
select private.unban_user('<user_id>');             -- ban terugdraaien (na geslaagd bezwaar)
select private.force_rename('<user_id>', 'nieuwe_naam');  -- specifieke naam geven
```

**Valt een woord door het filter?** Voeg het toe aan `supabase/filters/usernames.json` (bij `contains` of `exact`),
voeg een regel toe aan `username-cases.tsv`, draai `python3 scripts/username_filter.py generate --migration
supabase/migrations/<datum>_username_filter_v3.sql` en `test`, en zet het via een PR live. Gaf het filter een vals
alarm (een gewone naam wordt geweigerd), zet het woord dan bij `allow`.

## 5. Gebruiker verwijderen

- **Ban** (`ban_user`) is de standaard: het account kan niet meer inloggen, sessies worden ingetrokken, de persoon
  verdwijnt uit zoeken en leaderboards, maar de gegevens blijven bestaan voor een eventueel bezwaar.
- **Definitief verwijderen** na een ban: als er binnen 30 dagen geen bezwaar is, verwijder het account in
  Supabase → *Authentication* → *Users* → gebruiker → *Delete user*. Alles wordt dan via `ON DELETE CASCADE` gewist.
  Zet dit in de resolutie van de laatste melding (`VERWIJDERD; …`) vóór je verwijdert.
- Wist iemand zelf het account (in de app), dan verdwijnen ook meldingen *over* dat account; meldingen die het
  account zelf deed blijven anoniem bestaan.

## 6. Escalatie

| Situatie | Wat te doen |
|---|---|
| Bedreiging met geweld, zelfmoordrisico of kind in gevaar | Direct ban; bij acuut gevaar **112**, anders politie via 0900-8844. Bewaar de melding (niet afhandelen tot de politie klaar is). |
| Mogelijk strafbaar (discriminatie, stalking) | Ban; verwijs de melder naar de politie of naar **Discriminatie.nl**; bewaar de melding. |
| Vermoeden van datalek (iemand ziet andermans gegevens) | Volg de datalekprocedure (fase 3); binnen 72 uur melden bij de Autoriteit Persoonsgegevens als dat nodig is. |
| Vraag van politie of justitie om gegevens | Niets afgeven zonder schriftelijke, rechtsgeldige vordering; overleg met Alessio. |
| Twijfel | Moderator 1 legt het voor aan Alessio; bij een besluit over iemand die moderator 1 kent, beslist moderator 2. |

## 7. Bezwaar

- Wie het niet eens is met een ban of hernoeming, mailt binnen 14 dagen naar het contactadres. Dat staat in de
  gebruiksvoorwaarden en op de supportpagina.
- Iemand anders dan wie het besluit nam (zo mogelijk moderator 2) bekijkt de melding opnieuw en antwoordt binnen
  7 dagen met een korte uitleg. Bij gelijk: `unban_user` of nieuwe naam toestaan, en dat in de resolutie noteren.
- Omdat accounts geen e-mailadres hebben, kunnen we iemand niet uit onszelf over een besluit informeren. De app moet
  bij een ban daarom een duidelijke melding tonen met het contactadres (open punt voor de app-koppeling op
  Supabase: Supabase Auth geeft bij inloggen de fout `user_banned`).
- De Europese Digital Services Act (art. 16, 17 en 20) vraagt van online diensten die gebruikersinhoud opslaan een
  meldmechanisme, een motivering van besluiten en een bezwaarmogelijkheid. Met de punten hierboven is dat in de
  basis gedekt; laat bij twijfel nagaan welke verplichtingen voor een kleine studentenapp gelden.

## 8. Vastleggen

- Elk besluit staat in `private.reports.resolution` in de vorm `ACTIE; initialen; korte reden`
  (bijv. `BAN; AG; seksuele naam, 2e melding`). Geen andere persoonsgegevens in de resolutie.
- Afgehandelde meldingen worden na 180 dagen automatisch gewist. Langer bewaren alleen bij een lopende zaak
  (politie of bezwaar): exporteer dan die ene melding naar een beveiligde plek en noteer waarom.
- Elk kwartaal: aantal meldingen, gemiddelde reactietijd en aantal bans tellen (voor jezelf, en handig als Apple of
  de AP ernaar vraagt):

```sql
select count(*) as meldingen,
       avg(resolved_at - created_at) as gemiddelde_afhandeltijd,
       count(*) filter (where resolution like 'BAN%') as bans
from private.reports where created_at > now() - interval '3 months';
```

## 9. Checklist voor livegang (👤 Alessio)

- [ ] Namen en contactgegevens in §1 ingevuld
- [ ] Contactadres staat in de app (supportpagina) en in de gebruiksvoorwaarden
- [ ] `moderation_webhook_url` in Vault gezet en getest (meld het demo-account `demo_noah` vanuit de app)
- [ ] Moderatoren hebben toegang tot het Supabase-project (niet als Owner)
- [ ] Vaste dagelijkse controle afgesproken, vervanging bij vakantie geregeld
