"""Auditlog zonder persoonsgegevens. Bewaartermijn 90 dagen (zie jobs.py)."""

import logging
import uuid

from sqlalchemy.orm import Session

from .models import AuditEvent
from .security.tokens import keyed_hash

log = logging.getLogger("focusblok.audit")


def subject_for(user_id: uuid.UUID) -> bytes:
    return keyed_hash(f"user:{user_id}")


def record(db: Session, event: str, user_id: uuid.UUID | None = None, **meta: str | int | bool) -> None:
    db.add(AuditEvent(event=event, subject=subject_for(user_id) if user_id else None, meta=meta))
    log.info("audit %s", event)
