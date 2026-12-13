# Documentatie-audit (Fase 0 en 5), 12 december 2026

Doel: README, App Store-metadata, lokalisatie-, privacy-, Plus-, architectuur- en Supabase-documentatie gelijkzetten met de echte code op `main`.
Alleen documentatie en metadata zijn gewijzigd; er is geen appcode aangepast. Prioriteiten: P0 correctheid/privacy/aankoop · P1 activatie/UX ·
P2 retentie/groei · P3 metadata en afwerking.

## Wat is geverifieerd en wat niet

| Wel (in de repository gecontroleerd) | Niet (kan alleen Alessio of een Mac) |
|---|---|
| Acht talen in `CFBundleLocalizations`, catalogus 1122/1122 vertaald, extensies en Siri-zinnen | Kwaliteit van de vertalingen door een moedertaalspreker |
| Release-build heeft Supabase-URL en publishable key (`project.yml`, `SocialConfig`) | Wat er in ASC staat: labels, producten, prijzen, screenshots, beschikbaarheid, reviewstatus |
| Manifest van de app zegt "niets verzameld"; er zijn geen SDK's of packages | Of de `focus-ios`- of `Outstudy`-Pages-URL's bereikbaar zijn (host geblokkeerd in de sessie) |
| Plus-gating, herinnering en entitlement-code gelezen (`PlusStore`, `PaywallView`, `PlanView`, `ExamViews`) | Gedrag van kopen, restore, proef, respijt en refund (alleen Sandbox/TestFlight) |
| Lokale funnel (`Funnel.swift`) en het ontbreken van paywallmeting | Of Supabase-project, regio, plan, back-ups en DPA nog kloppen |
| Supabase-migraties, Edge Functions en RPC-aanroepen in de app | Draaien van unit-tests of build: geen macOS in deze sessie; de CI-uitkomst is de eerste controle |

## Bevindingen en wat ermee is gedaan

| # | Prio | Document | Afwijking | Gedaan |
|---|---|---|---|---|
| 1 | P0 | `app-store-privacy.md` | Zei *Data Not Collected*, geen account. De Release-build bevat de server; het label hoort *Yes* met vier typen te zijn | Herschreven |
| 2 | P0 | manifest versus label | App-manifest zegt "niets verzameld", label zegt vier typen. CI vergelijkt dat niet | Gedocumenteerd, 🔧 code-fix nodig (checklist B) |
| 3 | P0 | `plus.md` | Tentamens via *Plannen* zonder Plus toe te voegen; `StudyPlanStore.save` controleert niets; doc zei dat het naar de paywall leidt | Afwijking beschreven, productbesluit gevraagd |
| 4 | P0 | `plus.md` | Herinnering voor de proef wordt beloofd bij `.notDetermined`; toestemming wordt pas na aankoop gevraagd | Afwijking beschreven |
| 5 | P0 | `plus.md` | Claim dat de app respijt als actief telt, niet in de code aantoonbaar | Teruggebracht tot "niet geverifieerd" |
| 6 | P0 | `privacy.md` | Studiegroepjes (Samen) en Apple/Google-login ontbraken; "munten, thema" bestonden niet meer; verwijderen alleen met wachtwoord beschreven | Aangevuld (NL en EN), verwerkingsregister en bewaartermijnen mee |
| 7 | P0 | `privacy/*` | `privacyverklaring-account.md` was een tweede, afwijkende, niet ingevulde versie naast `privacy.md` | Wordt een verwijzing |
| 8 | P1 | `plus.md` | "Er is nog geen meting" terwijl `Funnel.swift` lokale activatiemeting heeft | Onderscheid lokaal versus ontbrekende paywallmeting |
| 9 | P3 | `app-store-metadata.md` | "De app is alleen Nederlands", plant, thema's, reeks, "Nieuw: ranglijst", geen Plus/Health/Samen/widget | Herschreven in 8 talen, nagelopen |
| 10 | P3 | metadata en ASC | Live naam/ondertitel (volgens audit) zetten vrienden voorop; app en onboarding zetten blokkade en één taak voorop | Open besluit, aanbeveling |
| 11 | P3 | `localization.md` | App Store-teksten dubbel en uiteenlopend met metadata; screenshots-job dekt maar 4 van 8 talen, niet vermeld | Eén bron (metadata), screenshotdekking benoemd |
| 12 | P3 | `architectuur-besluit.md`, `supabase-*.md` | "Drie Edge Functions", `supabase-swift`, `FOCUSBLOK_API_BASE_URL`, "Vrienden uit in Release", PR 8 open | Bijgewerkt; `social-login` toegevoegd |
| 13 | P3 | `review-notes.md` | Navigatie via oude tabbladen, "app is Dutch", geen Apple/Google-login, Samen of Plus | Bijgewerkt |
| 14 | P3 | `app-store-compliance.md` | Statussen van vóór de bouw; manifest, labels, talen, URL | Banner en gerichte correcties; rest niet opnieuw beoordeeld |
| 15 | P3 | URL's | Code en docs wijzen naar `focus-ios`, repo en Pages-homepage heten `Outstudy` | Niet geraden: handmatige controle in de checklist |
| 16 | P3 | `README.md` | Privacyalinea sprak zichzelf tegen, structuur en workflows onvolledig, geen docs-index, geen vermelding van lokale funnel | Bijgewerkt |
| 17 | P3 | `support.md` | Geen Plus-, Samen-, Health- of Apple/Google-uitleg | Aangevuld |
| 18 | P3 | `voorwaarden.md` | Geen abonnementsartikel | Niet geschreven (juridisch); open in checklist |
| 19 | P3 | `IPHONE.md`, `productie-fase1.md` | Oude repo-URL, verouderd plan | URL gecorrigeerd, banner "historisch" |

## Niet aangeraakt (bewust)
Appcode, `project.yml`, het manifest, prijzen, product-ID's, de twaalfstappen-onboarding, Screen Time-logica, backendarchitectuur, ASC en Supabase.
De URL-keuze en de privacyversie zijn beslissingen van Alessio.

## Raakvlakken met andere werkzaamheden
Andere threads werken aan Plus/paywall, onboarding/UX en funnel-meting. Dit document beschrijft `main` op 12 december. Zodra een fix voor de
afwijkingen die hier eerder in `plus.md` stonden (tentamens, herinnering, paywallmeting) zijn met PR 52 en 54 opgelost; wordt het manifest gemerged, moeten `plus.md`, `app-store-privacy.md`,
`privacy/app-privacy-labels.md` en de release-checklist worden bijgewerkt. Gelijktijdig openstaande documentatie-PR's kunnen op dezelfde regels
conflicteren (met name de URL-regels en het privacylabel); los dat op door de code als bron van waarheid te nemen.
