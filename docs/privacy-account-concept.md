# Privacyverklaring FocusBlok: versie met account (CONCEPT)

*Concept, 5 december 2026. Vervangt `privacy.md` pas in de release waarin accounts en het vriendenleaderboard live gaan.
Vul de punten tussen [vierkante haken] in. De delen over lokale gegevens, meldingen, Schermtijd, export en wissen uit de
huidige `privacy.md` blijven gelden en worden hieronder samengevoegd.*

---

FocusBlok is een iOS-app die afleidende apps blokkeert tijdens studieblokken, gemaakt door Alessio, Isabelle en Ties als
studieproject (Saxion Deventer). Zij zijn samen verantwoordelijk voor de verwerking van je gegevens
("verwerkingsverantwoordelijke").

## In het kort
- **Zonder account** blijft alles op je iPhone, zoals altijd. FocusBlok stuurt dan niets naar internet.
- **Met een account** (optioneel, vanaf 16 jaar) bewaren we op onze server alleen wat nodig is voor het vriendenleaderboard:
  je gebruikersnaam, wachtwoord-hash, vrienden, je e-mailadres als je dat opgeeft, en alleen de cijfers die jij kiest te
  delen: gefocuste minuten per dag, je totaal, je focus-XP en je streak.
- **Nooit** naar de server: welke apps je blokkeert, je schermtijd, hoe vaak je een geblokkeerde app probeerde te openen,
  je taken, vakken, parkeerlijst of je XP-bonus voor blokken zonder pogingen. Die gegevens komen van Apple's Schermtijd en blijven op je telefoon.
- Geen advertenties, geen tracking, geen analytics, geen verkoop van gegevens.
- Je kunt je account en alle servergegevens zelf verwijderen in de app.

## Gegevens op de server (alleen met account)

| Gegeven | Doel | Grondslag (AVG art. 6) | Bewaartermijn |
|---|---|---|---|
| E-mailadres (optioneel; pas gekoppeld nadat je de verificatielink aanklikt) | wachtwoord herstellen, inloggen, belangrijke berichten over je account | uitvoering overeenkomst (1b) | tot je het verwijdert of je account verwijdert, of na 24 maanden inactiviteit (met e-mail: 30 dagen vooraf een waarschuwing) |
| Wachtwoord | inloggen; we bewaren alleen een onomkeerbare hash (Argon2id), nooit het wachtwoord zelf | uitvoering overeenkomst (1b) | idem |
| Gebruikersnaam en account-ID | herkenbaar zijn voor je vrienden | uitvoering overeenkomst (1b) | idem |
| Vrienden, vriendverzoeken, geblokkeerde gebruikers | het leaderboard tonen aan wie jij kiest | uitvoering overeenkomst (1b) | tot je ze verwijdert of je account verwijdert; open verzoeken 30 dagen |
| Gefocuste minuten per dag (alleen als je ze deelt) | het leaderboard (week/maand) | uitvoering overeenkomst (1b) | 62 dagen, daarna automatisch gewist |
| Totaal aantal minuten, focus-XP (1 punt per gefocuste minuut), streak (alleen als je ze deelt) | het leaderboard | uitvoering overeenkomst (1b) | tot je delen uitzet (dan direct gewist) of je account verwijdert |
| Uitnodigingscode | vrienden toevoegen via een link | uitvoering overeenkomst (1b) | 7 dagen |
| Akkoord met de privacyverklaring (versie en datum) | aantonen wat je hebt gezien | wettelijke plicht (1c) | zolang je account bestaat |
| Meldingen die je doet of die over jou gaan | misbruik tegengaan | gerechtvaardigd belang (1f): een veilige dienst | 6 maanden na afhandeling |
| IP-adres en tijdstip in serverlogs | beveiliging en storingen | gerechtvaardigd belang (1f) | maximaal 14 dagen |

Je vrienden zien alleen je **gebruikersnaam** en de cijfers die jij deelt. Delen staat standaard **uit**; je zet het per
cijfer aan of uit in je account. Zet je het uit, dan wissen we die cijfers direct. Je e-mailadres ziet niemand behalve wij.

## Minimumleeftijd
Een account kan vanaf **16 jaar**. Ben je jonger, gebruik FocusBlok dan zonder account. We vragen geen geboortedatum.
Merken we dat een account van iemand jonger dan 16 is, dan verwijderen we het.

## Waar staan de gegevens en wie helpt ons?
- Hosting: **[naam hostingpartij]**, servers in **[land/regio in de EU]**. Met deze partij hebben we een
  verwerkersovereenkomst; zij gebruiken je gegevens alleen voor ons en beschermen ze minstens zo goed als wij.
- E-mail (wachtwoord herstellen): **[naam e-maildienst]**, met verwerkersovereenkomst.
- Er gaan geen gegevens naar landen buiten de Europese Economische Ruimte. [Zo niet: noem het land en de waarborg, bijv.
  het EU-VS Data Privacy Framework.]
- Alle verbindingen zijn versleuteld (HTTPS). Je inlogtoken staat in de beveiligde iOS-sleutelhanger.
- Inloggen met Apple (als we dat aanzetten): Apple geeft ons een ID en eventueel een (verborgen) e-mailadres. Verwijder je
  je account, dan trekken we die koppeling bij Apple in.

## Je rechten
- **Inzien en meenemen**: *Account > Download mijn gegevens* (servergegevens) en *Meer > Instellingen > Exporteer mijn
  gegevens* (gegevens op je telefoon).
- **Corrigeren**: gebruikersnaam en e-mailadres wijzig je in de app.
- **Verwijderen**: *Account > Account verwijderen* wist je account, gebruikersnaam, vriendschappen, verzoeken en scores
  direct, en binnen 30 dagen uit onze back-ups. Je krijgt een bevestiging. Meldingen die jij deed, blijven geanonimiseerd
  bestaan; meldingen over jou worden gewist. Gegevens op je telefoon wis je met *Alle gegevens wissen*.
- **Bezwaar** tegen verwerking op basis van gerechtvaardigd belang, en **beperking**: mail ons.
- We reageren binnen een maand. Je kunt ook een klacht indienen bij de **Autoriteit Persoonsgegevens**.

## Gegevens op je telefoon
[Neem hier de secties "Welke gegevens bewaart FocusBlok op je iPhone?", "Waar staan de gegevens?", "Meldingen en
blokkeerscherm", "Toestemmingen" en "Exporteren en wissen" over uit de huidige privacy.md.]

## Beveiliging en datalekken
We nemen passende maatregelen: versleutelde verbindingen, gehashte wachtwoorden, beperkte toegang tot de server en
regelmatig opschonen. Gaat er toch iets mis met risico voor jou, dan melden we dat bij de Autoriteit Persoonsgegevens en,
waar nodig, aan jou.

## Wijzigingen
Grote wijzigingen melden we in de app voordat ze ingaan.

## Contact
FocusBlok · Alessio, Isabelle en Ties · Saxion Deventer
E-mail: **[e-mailadres invullen vóór publicatie]**

*Een Engelse vertaling volgt in dezelfde vorm als in de huidige privacy.md.*
