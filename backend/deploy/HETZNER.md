# FocusBlok-backend op Hetzner zetten: stappenplan

Voor Alessio. Duur: ongeveer een uur. Wat **jij** doet staat bij "Jij"; de serverstappen kan Claude daarna
samen met je doen (jij plakt de commando's, of je geeft Claude toegang via Remote Control).
Er gaat niets live voordat jij expliciet "ja, live" zegt.

**Kosten (indicatie, controleer de actuele prijs in de console):**

| Wat | Ongeveer |
|---|---|
| Server CX23 (2 vCPU, 4 GB, 40 GB) in Duitsland of Finland, met IPv4 | € 4-6 per maand |
| Storage Box BX11 (1 TB) voor back-ups | € 4 per maand |
| Domein `.nl` | € 5-15 per jaar |
| Mail (Scaleway Transactional Email of Brevo) | gratis bij zo weinig mail |
| Monitoring (healthchecks.io) | gratis |

## 1. Account en verwerkersovereenkomst (Jij)

1. Maak een account op <https://accounts.hetzner.com/signUp>. Hetzner vraagt een ID-check of een kleine
   aanbetaling via PayPal; dat is normaal.
2. Voeg een betaalmethode toe (SEPA of creditcard).
3. **Verwerkersovereenkomst (AVG):** console → *Your profile / Administration* → *Order data processing*
   (AVV / DPA). Vul in: categorie gegevens "accountgegevens (gebruikersnaam, e-mail), sociale relaties,
   geaggregeerde studiecijfers"; betrokkenen "gebruikers van de app". Sla de PDF op.

## 2. SSH-sleutel (Jij, op je eigen computer)

Windows (PowerShell) of macOS (Terminal):

```bash
ssh-keygen -t ed25519 -C "focusblok"
```

Druk Enter bij de vragen en kies een wachtwoord voor de sleutel. Toon daarna de **publieke** sleutel:

```bash
cat ~/.ssh/id_ed25519.pub          # Windows: type $env:USERPROFILE\.ssh\id_ed25519.pub
```

Deel nooit het bestand zonder `.pub`.

## 3. Server aanmaken (Jij, in <https://console.hetzner.cloud>)

1. **New project** → naam `focusblok`.
2. **Firewalls** → *Create firewall* `focusblok-web`. Inkomend alleen: TCP 22, TCP 80, TCP 443, UDP 443.
   (Dit is de buitenste laag; de server heeft zelf ook een firewall.)
3. **Servers** → *Add server*:
   - Locatie: **Falkenstein** of **Nürnberg** (Duitsland) of **Helsinki**. Alle drie EU.
   - Image: **Ubuntu 24.04**
   - Type: **Shared vCPU → Cost-Optimized → CX23** (of de kleinste x86 die beschikbaar is)
   - Networking: IPv4 en IPv6 aan
   - SSH keys: plak je publieke sleutel uit stap 2
   - Firewalls: `focusblok-web`
   - Backups: **aan** (+20% van de serverprijs; extra vangnet naast de database-back-up)
   - **Cloud config:** plak de inhoud van [`cloud-init.yaml`](cloud-init.yaml)
   - Naam: `focusblok-api`
4. Noteer het **IPv4- en IPv6-adres**.

## 4. Storage Box voor back-ups (Jij)

1. Console → *Storage Boxes* → bestel **BX11**, zelfde regio.
2. Zet in de Storage Box **SSH support** aan en noteer gebruikersnaam (`uXXXXXX`) en host
   (`uXXXXXX.your-storagebox.de`). Kies een sterk wachtwoord en bewaar het in je wachtwoordmanager.

## 5. Domein en DNS (Jij)

Koop een domein (bijv. bij TransIP, Versio of Hetzner zelf) en maak deze records:

| Type | Naam | Waarde |
|---|---|---|
| A | `api` | IPv4 van de server |
| AAAA | `api` | IPv6 van de server |
| CAA | `@` | `0 issue "letsencrypt.org"` |

De API komt dan op `https://api.<jouwdomein>`. De mailrecords volgen in stap 6.

## 6. Mail voor verificatie, wachtwoordherstel en moderatie (Jij)

Voorstel: **Scaleway Transactional Email** (Frans, EU, DPA standaard). Alternatief: **Brevo** (ook Frans).

1. Maak een Scaleway-account, kies regio **Paris**, open *Transactional Email* en voeg je domein toe.
2. Zet de records die Scaleway toont bij je domein: **SPF** (TXT), **DKIM** (TXT) en een **DMARC**-record,
   bijvoorbeeld `_dmarc` TXT `v=DMARC1; p=quarantine; rua=mailto:<jouw adres>`.
3. Maak SMTP-gegevens aan (gebruikersnaam is je project-ID, wachtwoord is een API-sleutel met alleen
   TEM-rechten). Accepteer de verwerkersovereenkomst van Scaleway.
4. Kies twee adressen waar je zelf mail ontvangt:
   - **privacycontact** (staat in de privacyverklaring en in mails), bijv. `privacy@<jouwdomein>`
   - **moderatiemailbox** (meldingen van gebruikers, Apple wil dat je binnen 24 uur reageert),
     bijv. `moderatie@<jouwdomein>`
   Doorsturen naar je eigen Gmail kan via de mailinstellingen van je domeinprovider.

## 7. Monitoring (Jij, 5 minuten)

Maak een gratis account op <https://healthchecks.io> (EU-bedrijf) en twee checks:

- `focusblok-api`: period 5 minuten, grace 10 minuten
- `focusblok-backup`: period 1 dag, grace 2 uur

Zet de meldingen op je e-mail (of de app). Noteer de twee ping-URL's.

## 8. Wat je aan Claude geeft (veilig)

Geef **geen** wachtwoorden in de chat. Wel:

- IPv4-adres van de server en het domein (`api.<jouwdomein>`)
- dat stap 1 t/m 7 klaar zijn

De geheimen (SMTP-wachtwoord, Storage Box-wachtwoord, ping-URL's) zet je zelf op de server in stap 9,
of je laat Claude via Remote Control meekijken terwijl jij ze plakt.

## 9. Server inrichten (samen)

Inloggen vanaf je computer: `ssh deploy@<IPv4>`

```bash
# Code ophalen
cd /opt/focusblok && git clone https://github.com/Alessio2005/focus-ios.git .
cd backend

# Configuratie
cp deploy/env.production.example .env && chmod 600 .env
nano .env        # vul alles met VERVANG_MIJ in; geheimen maken met:
openssl rand -base64 48 | tr -d '/+=' | cut -c1-48

# Back-up-configuratie
sudo install -d -m 700 -o deploy /etc/focusblok
sudo -u deploy tee /etc/focusblok/backup.env >/dev/null <<'CONF'
RESTIC_REPOSITORY=sftp:uXXXXXX@uXXXXXX.your-storagebox.de:focusblok
RESTIC_PASSWORD=<nieuw lang wachtwoord, ook in je wachtwoordmanager>
HEALTHCHECK_BACKUP_URL=https://hc-ping.com/<uuid-backup>
HEALTHCHECK_ALIVE_URL=https://hc-ping.com/<uuid-api>
CONF
sudo chmod 600 /etc/focusblok/backup.env
ssh-keygen -t ed25519 -N "" -f ~/.ssh/id_ed25519                    # sleutel voor de Storage Box
cat ~/.ssh/id_ed25519.pub | ssh -p23 uXXXXXX@uXXXXXX.your-storagebox.de install-ssh-key
set -a; . /etc/focusblok/backup.env; set +a; restic init            # eenmalig

# Starten (nog niet publiek bekendgemaakt; de app wijst er pas naar na jouw akkoord)
deploy/deploy.sh main

# Timers voor back-up en health-ping
sudo cp deploy/focusblok-*.service deploy/focusblok-*.timer /etc/systemd/system/
sudo systemctl daemon-reload
sudo systemctl enable --now focusblok-backup.timer focusblok-alive.timer
sudo systemctl start focusblok-backup.service && journalctl -u focusblok-backup -n 20

# Demo-account voor App Review (print het wachtwoord één keer)
docker compose -f docker-compose.yml -f deploy/docker-compose.prod.yml exec api python -m focusblok_api.admin seed-demo
```

## 10. Controle vóór livegang (Claude doet dit mee)

- [ ] `https://api.<domein>/healthz` geeft `{"status":"ok"}`, `http://` stuurt door naar `https://`
- [ ] <https://www.ssllabs.com/ssltest/> geeft A of A+
- [ ] `https://api.<domein>/docs` en `/openapi.json` geven 404 (uit in productie)
- [ ] Registreren met e-mail → verificatiemail komt aan (check ook spam) → link werkt
- [ ] Wachtwoord vergeten → mail → nieuw wachtwoord werkt
- [ ] Melding maken → mail op moderatieadres
- [ ] Eerste back-up staat in de Storage Box (`restic snapshots`) en healthchecks.io staat op groen
- [ ] Herstel getest op een kopie (`deploy/restore.sh`)
- [ ] `nmap <IPv4>` toont alleen 22, 80 en 443
- [ ] Privacyverklaring bijgewerkt met host (Hetzner), mail (Scaleway), contactadres, bewaartermijnen
- [ ] App Store-privacylabels bijgewerkt (zie `docs/privacy-backend.md`)

Pas daarna zet de iOS-app de basis-URL op `https://api.<domein>/v1`.

## Onderhoud

| Wat | Hoe vaak | Hoe |
|---|---|---|
| Nieuwe versie | bij elke merge | `ssh deploy@<IPv4>` → `/opt/focusblok/backend/deploy/deploy.sh main` |
| Meldingen afhandelen | dagelijks (mail) | `docker compose ... exec api python -m focusblok_api.admin reports` |
| Beveiligingsupdates OS | automatisch | unattended-upgrades; herstart af en toe: `sudo reboot` |
| Back-up controleren | maandelijks | `restic snapshots`; healthchecks.io waarschuwt als hij mist |
| Herstel oefenen | per kwartaal | `deploy/restore.sh` op een tijdelijke server |
| Dependencies bijwerken | maandelijks | `uv lock --upgrade` in een PR, CI draait `pip-audit` |
| Geheimen | bij vermoeden van lek | zie runbook in `backend/README.md` |
