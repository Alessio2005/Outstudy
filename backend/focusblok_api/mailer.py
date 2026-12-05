"""E-mail versturen. Inhoud en ontvanger worden nooit gelogd (bevatten tokens en PII)."""

import logging
import smtplib
import ssl
import uuid
from dataclasses import dataclass
from email.message import EmailMessage
from pathlib import Path

from .config import get_settings

log = logging.getLogger("focusblok.mail")


@dataclass
class Mail:
    to: str
    subject: str
    body: str


# Alleen voor tests en lokaal ontwikkelen.
OUTBOX: list[Mail] = []


def send(mail: Mail) -> None:
    s = get_settings()
    try:
        if s.mail_backend == "memory":
            OUTBOX.append(mail)
        elif s.mail_backend == "file":
            d = Path(s.mail_dir)
            d.mkdir(exist_ok=True)
            (d / f"{uuid.uuid4()}.txt").write_text(f"To: {mail.to}\nSubject: {mail.subject}\n\n{mail.body}")
        else:
            msg = EmailMessage()
            msg["From"] = s.mail_from
            msg["To"] = mail.to
            msg["Subject"] = mail.subject
            msg.set_content(mail.body)
            ctx = ssl.create_default_context()
            with smtplib.SMTP(s.smtp_host, s.smtp_port, timeout=15) as smtp:
                smtp.starttls(context=ctx)
                if s.smtp_username:
                    pw = s.smtp_password.get_secret_value() if s.smtp_password else ""
                    smtp.login(s.smtp_username, pw)
                smtp.send_message(msg)
        log.info("mail verstuurd: %s", mail.subject)
    except Exception:  # noqa: BLE001 - mailfout mag het verzoek niet laten falen of iets lekken
        log.exception("mail versturen mislukt")


def _footer() -> str:
    return (
        "\n\nHeb jij dit niet aangevraagd? Dan kun je deze mail negeren.\n"
        f"Vragen: {get_settings().contact_email}\n\nFocusBlok"
    )


def verification_mail(to: str, link: str) -> Mail:
    return Mail(
        to,
        "Bevestig je e-mailadres voor FocusBlok",
        f"Hoi,\n\nBevestig je e-mailadres via deze link (24 uur geldig):\n\n{link}" + _footer(),
    )


def already_registered_mail(to: str) -> Mail:
    return Mail(
        to,
        "Iemand probeerde een FocusBlok-account te maken met jouw e-mailadres",
        "Hoi,\n\nEr is geprobeerd een nieuw FocusBlok-account te koppelen aan dit e-mailadres. Je hebt al een "
        "account, dus we hebben het adres niet gekoppeld. Wachtwoord vergeten? Gebruik 'Wachtwoord vergeten' "
        "in de app." + _footer(),
    )


def reset_mail(to: str, link: str) -> Mail:
    return Mail(
        to,
        "Nieuw wachtwoord voor FocusBlok",
        f"Hoi,\n\nKies een nieuw wachtwoord via deze link (30 minuten geldig, één keer te gebruiken):\n\n{link}"
        + _footer(),
    )


def password_changed_mail(to: str) -> Mail:
    return Mail(
        to,
        "Je FocusBlok-wachtwoord is gewijzigd",
        "Hoi,\n\nJe wachtwoord is zojuist gewijzigd en je bent op je andere apparaten uitgelogd. "
        "Was jij dit niet? Kies dan meteen een nieuw wachtwoord via 'Wachtwoord vergeten'." + _footer(),
    )


def report_mail(to: str, report_id: str, reason: str, reported_username: str) -> Mail:
    return Mail(
        to,
        f"[FocusBlok moderatie] Nieuwe melding: {reason}",
        f"Er is een melding binnengekomen.\n\nID: {report_id}\nReden: {reason}\nGemelde gebruiker: @{reported_username}\n\n"
        "Bekijk en handel af binnen 24 uur:\n"
        "  python -m focusblok_api.admin reports\n"
        "  python -m focusblok_api.admin resolve <id> <toelichting>\n"
        "  python -m focusblok_api.admin rename <naam> <nieuwe_naam>   of   ban <naam>",
    )
