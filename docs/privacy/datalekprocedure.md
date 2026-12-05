# Datalekprocedure FocusBlok

*Versie 2026-12 · concept, 5 december 2026 · eigenaar: [naam verantwoordelijke]. Geen juridisch advies.*

Een **datalek** is elke inbreuk op de beveiliging waardoor persoonsgegevens per ongeluk of onrechtmatig verloren gaan,
gewijzigd worden, of bij iemand terechtkomen die ze niet mag hebben (AVG art. 4 lid 12). Ook een lek dat "maar even"
open stond, telt.

Voorbeelden voor FocusBlok: de Supabase **secret/service-role key** staat in een commit, log of screenshot; een
RLS-fout laat gebruikers cijfers of instellingen van niet-vrienden zien; een beheerder verliest een laptop met
ingelogd Supabase-dashboard; een database-export (`db dump`) staat in een openbare map; Supabase meldt een incident;
de moderatiewebhook-URL lekt en iemand leest meldingen mee.

## Stappen en klok

De 72 uur beginnen op het moment dat we **weten** (redelijke zekerheid) dat er een lek is, ook in het weekend.

| Wanneer | Wat | Wie |
|---|---|---|
| **Direct** | Lek stoppen. Sleutel gelekt: in Supabase *Project Settings > API Keys* de secret key **intrekken en vervangen**, Edge Function-secrets bijwerken. RLS-fout: functie/policy terugdraaien of de API tijdelijk uitzetten. Account gekaapt: `select private.ban_user('<id>');` en sessies wissen. Wachtwoord beheerder: wijzigen en 2FA controleren | [naam] |
| **Binnen 24 uur** | Feiten vastleggen in het datalekregister hieronder: wat, sinds wanneer, hoeveel gebruikers, welke gegevens, wie kon erbij. Bewijs bewaren (logs uit het Supabase-dashboard: Free bewaart maar **1 dag**, dus meteen downloaden) | [naam] |
| **Binnen 24 uur** | Risico inschatten (tabel hieronder) | [naam] + Isabelle/Ties |
| **Binnen 72 uur** | Melden bij de **Autoriteit Persoonsgegevens** via het [meldloket datalekken](https://www.autoriteitpersoonsgegevens.nl/), tenzij het lek **waarschijnlijk geen risico** geeft. Niet alles bekend? Toch binnen 72 uur melden en later aanvullen. Te laat? Meld met de reden van de vertraging | [naam] |
| **Zonder onnodige vertraging** | Bij **hoog risico**: gebruikers informeren (in de app, eventueel via de supportpagina), in duidelijke taal: wat er gebeurde, welke gegevens, wat we doen, wat zij kunnen doen (bijv. wachtwoord wijzigen als ze het ook elders gebruiken) | [naam] |
| **Binnen 2 weken** | Oorzaak oplossen, test toevoegen (pgTAP/e2e), register bijwerken | [naam] |

## Risico inschatten

| Situatie | Melden bij AP? | Gebruikers informeren? |
|---|---|---|
| Alleen gebruikersnamen of gedeelde cijfers zichtbaar voor andere ingelogde gebruikers, kort | Meestal **ja** (vertrouwelijkheid geschonden), tenzij aantoonbaar niemand ze zag | Meestal niet |
| Secret key gelekt maar binnen minuten ingetrokken en logs tonen geen gebruik | Waarschijnlijk geen risico: **niet melden, wel registreren** met onderbouwing | Nee |
| Secret key gelekt en gebruikt, of database-export openbaar | **Ja** | **Ja**: wachtwoord-hashes (bcrypt) kunnen gekraakt worden bij zwakke wachtwoorden, IP-adressen en vriendenlijsten |
| Meldingen met toelichting gelekt | **Ja** | **Ja**, aan melders en gemelden |
| Gegevens per ongeluk verwijderd zonder back-up | **Ja** als gebruikers er last van hebben (beschikbaarheid) | Ja, als hun account of cijfers weg zijn |
| Lek alleen bij gegevens op één iPhone (verloren telefoon) | Nee, niet onze verwerking | n.v.t. |

Twijfel? Meld. Een melding die achteraf niet nodig was, is geen probleem; een gemiste melding wel.

## Lek bij Supabase (verwerker)

Volgens de DPA meldt Supabase een lek bij ons zonder onnodige vertraging. Zorg dat meldingen aankomen: het
e-mailadres van het Supabase-account moet gelezen worden, en abonneer op de
[subverwerkerslijst](https://supabase.com/legal/customer-resources/subprocessor-list) en
[status.supabase.com](https://status.supabase.com). De 72 uur voor óns beginnen zodra wíj het weten.

## Datalekregister (art. 33 lid 5)

Elk lek komt hierin, ook als we niet melden. Houd dit bestand privé (niet in de openbare repo): bijvoorbeeld een
gedeeld document of een privé-map. Gebruik deze kolommen:

| Nr | Ontdekt op | Wat gebeurde er | Periode | Gegevens | Aantal betrokkenen | Gevolgen | Maatregelen | Gemeld bij AP (datum, meldnummer) of waarom niet | Gebruikers geïnformeerd (datum) of waarom niet |
|---|---|---|---|---|---|---|---|---|---|

## Contacten

| Wie | Hoe |
|---|---|
| Verantwoordelijke | **[naam, telefoon]** |
| Back-up contactpersoon | **[naam, bijv. Isabelle of Ties]** |
| Supabase support | dashboard → *Support*; security: **[controleer adres op supabase.com/.well-known/security.txt]** |
| Autoriteit Persoonsgegevens | [meldloket datalekken](https://www.autoriteitpersoonsgegevens.nl/) |
| Apple (als App Store-gegevens of de developer-account betrokken zijn) | developer.apple.com/contact |

## Oefenen

Doe vóór de lancering één keer een droge oefening (30 minuten): "de secret key staat in een publieke commit". Loop de
stappen door, roteer de sleutel in een testproject en vul een proefregel in het register in.
