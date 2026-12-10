# Samen: studiegroepjes (ontwerpnotitie)

Bron: productstrategie sectie 7 (tab Samen), sectie 9 (Vrienden) en fase 5 (sectie 15). Branch
`claude/project-thread-63h2um`. Live samen studeren en grotere groepen of Plus komen later (zie onderaan).

## Wat de student krijgt

De tab **Samen** beantwoordt één vraag: *met wie studeer ik, en hoe staan we ervoor?* Volgorde op het scherm:

1. **Nu aan het studeren**: wie uit je groepjes nu een blok doet, met een timer die vanzelf aftelt.
2. **Uitnodigingen** voor een groepje (als die er zijn).
3. **Per groepje** een ring met het groepsdoel van de week ("samen 12 u van 40 uur") en de leden met hun minuten.
   Geen plaatsnummers: iedereen draagt bij aan één doel, niemand staat onderaan.
4. **Vrienden en ranglijst**: de bestaande vriendenlijst en ranglijst, één tik dieper.

Zonder groepje staat er een lege staat met drie regels uitleg en één knop "Groepje maken".

**Uitnodigen** gebeurt met de bestaande code en link (`create_invite`): na het **derde afgeronde blok** toont het
resultaatscherm één keer een kaart "Al 3 blokken. Samen gaat het makkelijker". Voor het **seizoenseinde** staat
`SamenInviteCard(moment: .seasonEnd)` klaar; de seizoenenthread plaatst die op het seizoensoverzicht.

## Regels

| Regel | Waarom |
|---|---|
| Max. 4 plekken per groepje (leden + open uitnodigingen), max. 3 groepjes per persoon | Klein en persoonlijk; strategie "groepjes tot 4" |
| Alleen vrienden uitnodigen, en zij accepteren zelf | Toestemming vooraf; geen onbekenden (functie 29 "niet bouwen") |
| Groepsdoel 1 tot 112 uur per week, standaard 40 | "Samen 40 uur" uit sectie 9 |
| Gedeeld: gebruikersnaam, focusminuten deze week (alleen als je focustijd deelt), en per groepje aan te zetten tot hoe laat je blok loopt | Alleen focusminuten, nooit gezondheid (sectie 9 en 14) |
| Nooit gedeeld: Schermtijd-gegevens, apps, taken, vakken, slaap, stappen | Compliance C-1 en HealthKit-regels; de tabellen hebben er geen kolommen voor |
| Blokkeren werkt door: elkaar niet zien in een groepje, ook niet in het totaal; open uitnodigingen weg | Bestaande moderatie (fase 4) |
| Groepsnaam door hetzelfde woordfilter als gebruikersnamen; melden via `report_user` (reden "other", "Groepsnaam: …") | Apple-richtlijn 1.2 (UGC) |
| Beheerder weg (verlaten, account verwijderd): langst zittende lid neemt over; laatste lid weg = groepje weg | Geen wezen |
| "Nu aan het studeren" verdwijnt bij stoppen en anders binnen een uur na de eindtijd | Bewaren zo kort mogelijk |

Het 16+-account, de bestaande meld- en blokkeerroutes en de beheerdersfuncties blijven zoals ze zijn.

## Backend (Supabase)

Migratie `supabase/migrations/20261207180000_samen_study_groups.sql`, kopie in de projectmap als
`supabase/samen-studiegroepjes.sql`. Tests: `supabase/tests/database/samen.test.sql` (47 checks).

- Tabellen `study_groups`, `study_group_members`, `study_presence`; RLS aan, geen directe toegang voor de app.
- RPC's (zelfde patroon: dunne `public`-wrapper, `private` SECURITY DEFINER): `get_samen`, `create_study_group`,
  `update_study_group`, `invite_to_study_group`, `respond_study_group_invite`, `remove_from_study_group`,
  `set_study_group_live`, `set_studying`, `stop_studying`. Contract: `docs/supabase-contract.md` › Samen.
- Beheer: `private.force_rename_group(id, naam)`. Opruimen: cron-job `outstudy-samen-cleanup` elk kwartier.
- `export_my_data` bevat nu ook `studyGroups` en `studyPresence` (AVG art. 15/20).

## Ontwerp (Apple HIG)

- **Tabbalk navigeert, toolbar handelt** (`tab-bars.md › Best practices`: "Use a tab bar to support navigation, not
  to provide actions"). Groepje maken, vriend uitnodigen en account staan in lijst en toolbar, niet in de tabbalk.
- **Bepaalde voortgang** voor het groepsdoel (`progress-indicators.md › Best practices`: "When possible, use a
  determinate progress indicator"): een ring met percentage plus de minuten in tekst, zodat het niet alleen op
  vorm of kleur leunt.
- **Toestemming in context** (`privacy.md › Best practices`: "Request access only to data that you actually need").
  Bij accepteren staan "deel mijn focusminuten" en "laat zien wanneer ik studeer" als losse schakelaars met uitleg;
  bij aanmaken alleen de tweede. Per groepje later aan of uit te zetten.
- **Monochroom** zoals de rest (PR 17): de ring gebruikt de inkt-tint, "studeert nu" is een gevulde avatar plus
  tekst en een boek-symbool, nooit alleen kleur. Alle tekst is Dynamic Type; rijen minimaal 44 pt.
- **Destructief met bevestiging**: verlaten en iemand verwijderen vragen eerst; uitnodiging intrekken is een veeg.

## Vervolg (niet in deze PR)

- **Live samen studeren**: samen één blok starten met een gedeelde timer (functie 28). Vraagt realtime en een
  extra moderatieronde.
- **Grotere groepen en Plus**: bijvoorbeeld 8 plekken of meerdere doelen per groepje als Plus-voordeel.
- **Weekchallenge met je groepje** (sectie 9, bouwstenen), zodra weekritme en seizoenen staan.
- Pushmelding als een uitnodiging binnenkomt (nu: badge op de tab).
