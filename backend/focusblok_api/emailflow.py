"""E-mailverificatie en wachtwoordherstel via eenmalige links."""

from datetime import timedelta

from email_validator import EmailNotValidError, validate_email
from fastapi import BackgroundTasks
from sqlalchemy import delete, select
from sqlalchemy.orm import Session

from . import mailer
from .auth import now
from .config import get_settings
from .errors import validation
from .models import EmailToken, User
from .security.tokens import new_token, token_hash

VERIFY_TTL = timedelta(hours=24)
RESET_TTL = timedelta(minutes=30)


def normalize_email(raw: str) -> str:
    try:
        info = validate_email(raw, check_deliverability=False)
    except EmailNotValidError:
        raise validation("Dit e-mailadres klopt niet.", "email") from None
    return info.normalized.lower()


def start_verification(db: Session, user: User, email: str, bg: BackgroundTasks) -> None:
    """Zet email als pending en mail een link. Verraadt niet of het adres al bij een ander account hoort."""
    user.pending_email = email
    db.execute(delete(EmailToken).where(EmailToken.user_id == user.id, EmailToken.purpose == "verify"))
    owner = db.scalar(select(User).where(User.email == email))
    if owner is not None and owner.id != user.id:
        bg.add_task(mailer.send, mailer.already_registered_mail(email))
        return
    token = new_token()
    db.add(
        EmailToken(
            token_hash=token_hash(token),
            user_id=user.id,
            purpose="verify",
            email=email,
            expires_at=now() + VERIFY_TTL,
        )
    )
    link = f"{get_settings().public_base_url}/account/verify?token={token}"
    bg.add_task(mailer.send, mailer.verification_mail(email, link))


def start_reset(db: Session, email: str, bg: BackgroundTasks) -> None:
    user = db.scalar(select(User).where(User.email == email))
    if user is None or user.banned_at is not None:
        return
    db.execute(delete(EmailToken).where(EmailToken.user_id == user.id, EmailToken.purpose == "reset"))
    token = new_token()
    db.add(
        EmailToken(
            token_hash=token_hash(token),
            user_id=user.id,
            purpose="reset",
            email=email,
            expires_at=now() + RESET_TTL,
        )
    )
    link = f"{get_settings().public_base_url}/account/reset?token={token}"
    bg.add_task(mailer.send, mailer.reset_mail(email, link))


def use_token(db: Session, token: str, purpose: str) -> EmailToken | None:
    if not (16 <= len(token) <= 200):
        return None
    et = db.get(EmailToken, token_hash(token), with_for_update=True)
    if et is None or et.purpose != purpose or et.used_at is not None or et.expires_at <= now():
        return None
    return et
