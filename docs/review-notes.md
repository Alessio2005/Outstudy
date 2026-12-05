# App Review-notities (sjabloon)

Plak de Engelse tekst in App Store Connect > je versie > *App Review Information > Notes*.
Vul bij *Sign-In Information* het demo-account in (alleen nodig zodra het leaderboard erin zit).

## Demo-account (aanmaken op de productie-backend, mag niet verlopen)
- Gebruikersnaam/e-mail: `review@[jullie-domein]` · wachtwoord: sterk en uniek, alleen in App Store Connect bewaren
- Twee demovrienden (`demo_lisa`, `demo_ruben`) met scores in de huidige week, zodat het leaderboard niet leeg is.
- Backend moet tijdens de review aan staan (richtlijn 2.1(a)).

## Notes (English)

```
FocusBlok helps students study without phone distractions by blocking chosen apps during a study block.

HOW TO TEST BLOCKING
1. Complete the short onboarding.
2. Tap "Give Screen Time permission" and approve the system prompt (Family Controls, individual authorization).
3. Go to Blocking > New list, choose any apps (e.g. Safari or a category) and save.
4. On Home, start a study block (set 1 minute for a quick test). Opening a blocked app shows the FocusBlok shield.
A block can only start after Screen Time permission is granted and the list contains at least one app.

ACCOUNT (OPTIONAL)
All core features work without an account. An account is only used for the friends leaderboard (16+).
Demo account: see Sign-In Information. It has two demo friends with scores.
- Delete account: Account > Delete account (deletes the account and all server data immediately).
- Report / block a user: tap a name in the leaderboard or friends list.
- Usernames are filtered server-side; reports are reviewed within 24 hours; contact address on the support page.

SCREEN TIME DATA
No data obtained through the Family Controls / DeviceActivity / ManagedSettings frameworks ever leaves the device.
The leaderboard only uses the app's own timer: focus minutes and number of completed blocks per week. Selected apps,
blocked-app attempts and screen time are never uploaded or shared. The extensions make no network requests.

No ads, no tracking, no third-party analytics. Encryption: HTTPS only (exempt).
```
