# App Review-notities

Plak de Engelse tekst in App Store Connect → je versie → *App Review Information → Notes*.
Vul bij *Sign-In Information* het demo-account in. **Het wachtwoord staat nooit in deze repository**: Alessio kiest
het, zet het in de seed (zie hieronder) en vult het alleen in App Store Connect in.

## Demo-accounts klaarzetten (👤 Alessio, eenmalig, nadat PR 10 op het Supabase-project staat)

1. Kies een sterk, uniek wachtwoord (minstens 12 tekens) en bewaar het in je wachtwoordmanager.
2. Supabase → *SQL Editor*: open `supabase/scripts/seed_demo.sql`, vervang `:'demo_password'` door je wachtwoord
   tussen enkele aanhalingstekens, voer uit, en **sluit het tabblad zonder op te slaan** (zo blijft het wachtwoord
   niet in de opgeslagen queries staan). Of via de terminal:
   `psql "$DB_URL" -v demo_password='…' -f supabase/scripts/seed_demo.sql`.
3. Dit maakt `review_demo` met twee vrienden, `demo_lisa` en `demo_noah`, met cijfers voor de afgelopen 14 dagen.
   De job `focusblok-review-demo` (elke nacht 03:07 UTC) zet de demo terug in de beginstand: cijfers bijgewerkt,
   blokkades tussen demo-accounts weg, vriendschappen terug. Zo is het leaderboard ook weken na indienen gevuld.
4. Test zelf in TestFlight: inloggen met `review_demo`, leaderboard toont drie namen, melden en blokkeren werkt.
5. Demo-accounts worden nooit automatisch opgeruimd (`private.protected_usernames`), en gewone gebruikers kunnen geen
   naam die met `demo_` of `review_` begint aanmaken.
6. Supabase Free pauzeert een project na 7 dagen zonder verkeer. Controleer vlak vóór het indienen dat het project
   aan staat (richtlijn 2.1: de backend moet tijdens de review werken).

**Sign-In Information** in App Store Connect: *User name* `review_demo`, *Password* het gekozen wachtwoord.

## Notes (English)

```
Outstudy helps students study without phone distractions by blocking chosen apps during a study block.

HOW TO TEST BLOCKING
1. Complete the short onboarding.
2. Tap "Give Screen Time permission" and approve the system prompt (Family Controls, individual authorization).
3. Go to Blocking > New list, choose any apps (e.g. Safari or a category) and save.
4. On Today, tap "Start study block" (set a short duration for a quick test). Opening a blocked app shows the Outstudy shield.
A block can only start after Screen Time permission is granted and the list contains at least one app.
Real blocking does not work in the simulator; please test on a physical iPhone.
The app is available in Dutch, English, German, French, Spanish, Italian, Brazilian Portuguese and Turkish and follows the iPhone language.

FRIENDS, LEADERBOARD AND STUDY GROUPS (OPTIONAL ACCOUNT, 16+)
All core features work without an account. An account is only used for friends, a leaderboard and study groups.
Open the "Samen" tab ("Together" in English), tap "Sign in" and use the demo account
(username review_demo, password in Sign-In Information). The demo account already has two friends,
demo_lisa and demo_noah, with scores for this week.
- Report a user: in the friends list, swipe left on a name or touch and hold it, then "Rapporteer".
  On the leaderboard, touch and hold a name. You can also block the user in the same sheet.
- Block a user: touch and hold a name > "Blokkeer". Blocked users disappear from your leaderboard and friends
  list immediately and can no longer find or add you. Unblock: Account > "Geblokkeerd".
- Delete account: Account > "Account verwijderen" (deletes the account and all server data immediately).
- Usernames are filtered on the server (offensive words in several languages, look-alike spellings,
  impersonation of staff or Apple). Reports reach a moderator immediately and are handled within 24 hours.
  Contact address: see the support URL.
Feel free to report or block the demo users; the demo is reset automatically every night.

SIGN-IN OPTIONS
Besides username and password, an account can be created or used with "Continue with Apple" and "Continue with Google". Neither
provider gives us an email address or name (no email or name scope is requested); we only store the provider's stable user ID.
Deleting the account (Account > "Account verwijderen") asks for a fresh Apple/Google sign-in and revokes the Apple token.
The demo account review_demo uses username and password.

STUDY GROUPS (Samen)
A group has at most 4 places and an owner; only friends can be invited and they must accept. Members only see usernames, the focus
minutes a member chooses to share and, if that member turns it on per group, that they are in a block (start and end time only).
Group names go through the same filter as usernames; groups can be reported like users.

There is no chat, no photos and no free text visible to other users. Friends only see each other's username
and, if each user opts in, focus minutes, focus XP and streak.

SCREEN TIME DATA
No data obtained through the Family Controls / DeviceActivity / ManagedSettings frameworks ever leaves the device.
The leaderboard only uses the app's own study timer (minutes of completed study blocks). Selected apps,
blocked-app attempts and screen time are never uploaded or shared. The extensions make no network requests.

APPLE HEALTH (OPTIONAL, READ ONLY)
Outstudy reads (never writes) two HealthKit types: Sleep Analysis and Step Count. It uses them only to show one
word for today's energy on the Today tab ("Well rested", "Normal" or "Short night") with a friendly tip.
- The app asks only after the first completed study block: on the result screen, tap "Connect Apple Health"
  ("Apple Health koppelen"); the system Health sheet follows. It is also under Profile > Energy ("Profiel > Energie").
- Declining changes nothing in the core features. Without Health data the app shows nothing or a neutral line,
  never an error. Energy can be turned off completely in Profile > Energy.
- Health data is processed on the device only, at the moment a screen shows it. It is not stored by the app, never
  sent to our server (Supabase), never shared with friends, never used for advertising, marketing or data mining,
  never stored in iCloud and never written to HealthKit (guideline 5.1.3). It never affects XP, rewards or the
  leaderboard.
- The app states that it is not a medical device and gives no medical advice (Profile > Energy).

OUTSTUDY PLUS (OPTIONAL SUBSCRIPTION)
[Include this section only if the subscriptions are submitted with this version.]
Plus adds exam mode, goals per subject, personal insights, trends and full history. Blocking apps (Screen Time) is always free and
never requires a purchase. Plus is offered on the paywall: Profile > "Outstudy Plus", or by tapping a blurred insight on Progress >
Insights, or by adding an exam in Profile > "Tentamens en doelen". The paywall shows the exact App Store price, the trial and the first
charge date before the buy button, has a close button, "Herstel aankopen" (restore purchases), "Code inwisselen" (redeem code), terms
and privacy links. Test purchases with a Sandbox account. The paywall is never shown during onboarding.

No ads, no tracking, no third-party analytics. Encryption: HTTPS only (exempt).
```

## Controle vóór indienen

- [ ] Build met `FOCUSBLOK_SUPABASE_URL` en `FOCUSBLOK_SUPABASE_KEY` ingevuld (staat nu in `project.yml`; anders is Vrienden in Release verborgen en klopt deze tekst niet)
- [ ] Inloggen met `review_demo` werkt in de TestFlight-build
- [ ] Leaderboard toont drie namen bij *Deze week*
- [ ] Menupaden in de tekst kloppen met het definitieve design (PR 9)
- [ ] Moderatie-seintje werkt (zie `docs/moderatie.md` §9)
- [ ] HealthKit-capability staat aan op App ID `nl.focusapp.focus` (automatische signing in CI doet dit normaal zelf)
- [ ] Na een afgerond blok verschijnt "Apple Health koppelen" op het resultaatscherm, en het systeemscherm vraagt alleen Slaap en Stappen
- [ ] App Store-beschrijving noemt de Apple Health-koppeling (richtlijn 2.5.1) en de medische disclaimer
