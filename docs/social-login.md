# Inloggen met Apple en Google

Naast gebruikersnaam en wachtwoord kan een account nu met Apple of Google worden gemaakt en gebruikt. Er komt geen
e-mailadres of naam bij Outstudy binnen.

## Hoe het werkt

1. De app haalt een ID-token op: Apple via `SignInWithAppleButton` (geen scopes), Google via OAuth met PKCE in
   `ASWebAuthenticationSession` (scope `openid`, geen SDK). Beide met een willekeurige nonce.
2. De app stuurt het token naar de Edge Function `social-login`. Die controleert handtekening (JWKS van Apple/Google),
   uitgever, doelgroep (`aud`), verloop en nonce, en zoekt de koppeling `(provider, sub)` in `private.social_identities`.
3. Onbekend? Antwoord `404 signup_required`. De app vraagt een gebruikersnaam, 16+ en akkoord met de voorwaarden
   (`SocialSignupView`) en stuurt hetzelfde token opnieuw mee. De functie maakt dan het account met dezelfde regels en
   plafonds als `register`, zonder wachtwoord.
4. De functie geeft een gewone Supabase-sessie terug (eenmalige token-hash, direct ingewisseld). Verversen, uitloggen en
   alle vriendenfuncties werken daarna precies als bij een wachtwoordaccount.
5. `get_me` geeft `signInMethod` (`password`, `apple`, `google`). Bij Apple/Google verbergt de app "Wachtwoord wijzigen".

Waarom niet Supabase's eigen ID-token-login: openbare signups staan uit en elk account heeft gebruikersnaam,
leeftijds- en privacybevestiging nodig; de trigger `ensure_profile` draait elke andere aanmelding terug.

## Verwijderen en intrekken

`delete-account` vraagt bij een Apple/Google-account een verse login bij dezelfde aanbieder (de `sub` moet kloppen), zodat
een gestolen sessie een account niet kan wissen. Na het verwijderen trekt de functie bij Apple het opgeslagen refresh token
in (`appleid.apple.com/auth/revoke`, App Store-richtlijn 5.1.1(v)). Dat token komt uit de autorisatiecode die de app bij
Apple-login meestuurt en staat alleen in `private.social_identities`; het verdwijnt met het account.

## Wat jij moet instellen (eenmalig)

**Apple Developer-portaal**
1. Identifiers > App ID `nl.focusapp.focus` > capability **Sign in with Apple** aanzetten (de CI ondertekent met
   `-allowProvisioningUpdates`; zonder de capability faalt het archiveren).
2. Keys > nieuwe key met **Sign in with Apple** (primaire App ID `nl.focusapp.focus`). Bewaar de `.p8`, het Key ID en je Team ID.

**Google Cloud Console**
1. Project kiezen of maken > OAuth-toestemmingsscherm (extern; scopes: alleen `openid`).
2. Credentials > OAuth client ID > type **iOS**, bundle ID `nl.focusapp.focus`. Noteer het client-ID
   (`…apps.googleusercontent.com`).
3. Zet dat client-ID in `project.yml` bij `FOCUSBLOK_GOOGLE_CLIENT_ID`. Leeg = de Google-knop blijft verborgen.

**Supabase** (geen Auth-provider nodig; Apple/Google staan niet onder Authentication > Providers)
1. Edge Function secrets zetten:
   `supabase secrets set APPLE_CLIENT_ID=nl.focusapp.focus APPLE_TEAM_ID=… APPLE_KEY_ID=… GOOGLE_CLIENT_ID=… `
   en `APPLE_PRIVATE_KEY` met de inhoud van de `.p8` (regeleinden als `\n` mag).
2. Migratie en functie uitrollen: `supabase db push` en `supabase functions deploy social-login delete-account`.
3. "Allow new users to sign up" blijft **uit**.

Zonder `APPLE_TEAM_ID/KEY_ID/PRIVATE_KEY` werkt Apple-login nog wel, maar kan het token bij verwijderen niet worden
ingetrokken (de server logt dat). Zet ze dus aan vóór de App Store-indiening.

**App Store Connect**: in de review-notities vermelden dat inloggen ook met Apple/Google kan en dat het demo-account
`review_demo` met wachtwoord blijft werken.
