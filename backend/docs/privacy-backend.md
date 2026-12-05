# Privacy: wat de backend verwerkt

Input voor de privacyverklaring (`docs/privacy.md` in de app) en de App Store-privacylabels.

## Gegevens, doel, grondslag, bewaartermijn

| Gegeven | Doel | Grondslag (AVG art. 6) | Bewaartermijn |
|---|---|---|---|
| Gebruikersnaam | account, vrienden vinden | overeenkomst | tot verwijdering account |
| E-mailadres (optioneel) | inloggen, wachtwoordherstel | overeenkomst | tot verwijdering; onbevestigd nieuw adres 7 dagen |
| Wachtwoord-hash (Argon2id) | inloggen | overeenkomst | tot verwijdering |
| Apple user-ID (optioneel) | inloggen met Apple | overeenkomst | tot verwijdering; Apple-tokens worden ingetrokken |
| Sessies (token-hashes) | ingelogd blijven | overeenkomst | max 30 dagen |
| Vrienden, verzoeken, blokkades | sociale functie | overeenkomst | tot jij of de ander het verwijdert |
| Focusminuten per dag, totaal, XP, streak | leaderboard met vrienden | **toestemming** (opt-in per cijfer, uitzetten wist direct) | dagcijfers 62 dagen |
| Tijdzone | week/maand bepalen | overeenkomst | tot verwijdering |
| Meldingen | moderatie (Apple 1.2) | gerechtvaardigd belang | tot 180 dagen na afhandeling; melder geanonimiseerd bij verwijderen |
| Auditlog (pseudoniem) | beveiliging | gerechtvaardigd belang | 90 dagen |
| Rate-limit-tellers (HMAC van IP/naam) | misbruik voorkomen | gerechtvaardigd belang | max 2 dagen |
| Inactief account | – | – | na 24 maanden zonder login volledig verwijderd |

Geen analytics, geen tracking, geen advertenties, geen doorverkoop. Geen Schermtijd-data, app-keuzes, taaknamen of notities.

## Minderjarigen

Registreren vraagt `isAtLeast16: true` (AVG art. 8 / UAVG: 16 jaar in Nederland). Zonder account werkt de app
volledig lokaal. We slaan geen geboortedatum op (dataminimalisatie). De App Store-leeftijdsclassificatie staat
los hiervan; de compliance-thread zet die.

## Rechten van gebruikers

- Inzage en overdraagbaarheid: `GET /v1/me/export` (JSON).
- Rectificatie: gebruikersnaam en e-mail wijzigen via `PATCH /v1/me`.
- Verwijderen: `DELETE /v1/me`, direct en definitief (back-ups binnen 14 dagen).
- Intrekken toestemming: delen per cijfer uitzetten wist die cijfers meteen.

## Verwerkers (nog af te sluiten, alles EU)

- Hosting: voorstel Hetzner Online GmbH (Duitsland), DPA via console.
- E-mail: voorstel Scaleway (Frankrijk) of Brevo (Frankrijk), DPA standaard.
- Apple (alleen bij Sign in with Apple, gebruiker kiest dit zelf).

## App Store-privacylabels zodra accounts live zijn

"Data Not Collected" klopt dan niet meer. Voorstel (alles **gekoppeld aan de gebruiker**, **niet voor tracking**):

| Categorie | Type | Doel |
|---|---|---|
| Contactgegevens | E-mailadres (optioneel) | App-functionaliteit |
| Identifiers | User ID (gebruikersnaam/UUID) | App-functionaliteit |
| Gebruiksgegevens | Productinteractie (focusminuten, XP, streak, alleen opt-in) | App-functionaliteit |
| Gebruikersinhoud | Overige (meldingen met toelichting) | App-functionaliteit |
