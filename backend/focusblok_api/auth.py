"""Sessies, tokens en de 'huidige gebruiker'-dependency."""

import uuid
from datetime import UTC, datetime, timedelta
from typing import Annotated

from fastapi import Depends, Request
from sqlalchemy import delete, select
from sqlalchemy.orm import Session

from . import audit
from .config import get_settings
from .db import get_db
from .errors import ApiError
from .models import AuthSession, RefreshToken, User
from .schemas import AuthResponse, Me, SharingSettings
from .security.tokens import new_token, token_hash


def now() -> datetime:
    return datetime.now(UTC)


def me_out(user: User) -> Me:
    return Me(
        id=user.id,
        username=user.username,
        email=user.email,
        pending_email=user.pending_email,
        email_verified=user.email is not None,
        has_password=user.password_hash is not None,
        apple_linked=user.apple_sub is not None,
        created_at=user.created_at,
        time_zone=user.time_zone,
        sharing=SharingSettings(
            focus_minutes=user.share_focus_minutes, xp=user.share_xp, streak=user.share_streak
        ),
    )


def _tokens(db: Session, session: AuthSession, user: User) -> AuthResponse:
    s = get_settings()
    access, refresh = new_token(), new_token()
    session.access_hash = token_hash(access)
    session.access_expires_at = now() + timedelta(seconds=s.access_token_ttl_seconds)
    db.add(RefreshToken(token_hash=token_hash(refresh), session_id=session.id, expires_at=session.expires_at))
    db.flush()
    db.refresh(user)
    return AuthResponse(
        access_token=access, refresh_token=refresh, expires_in=s.access_token_ttl_seconds, user=me_out(user)
    )


def start_session(db: Session, user: User) -> AuthResponse:
    s = get_settings()
    session = AuthSession(
        id=uuid.uuid4(),
        user_id=user.id,
        access_hash=b"",
        access_expires_at=now(),
        expires_at=now() + timedelta(days=s.refresh_token_ttl_days),
    )
    db.add(session)
    user.last_login_at = now()
    resp = _tokens(db, session, user)
    audit.record(db, "login", user.id)
    return resp


def rotate(db: Session, refresh: str) -> AuthResponse:
    invalid = ApiError(401, "unauthorized", "Je bent uitgelogd. Log opnieuw in.")
    rt = db.get(RefreshToken, token_hash(refresh), with_for_update=True)
    if rt is None:
        raise invalid
    session = db.get(AuthSession, rt.session_id)
    if session is None or session.expires_at <= now() or rt.expires_at <= now():
        raise invalid
    if rt.used_at is not None:
        # Hergebruik van een al gebruikt refresh token: mogelijk gestolen. Hele sessie intrekken.
        audit.record(db, "refresh_reuse_detected", session.user_id)
        db.delete(session)
        db.commit()
        raise invalid
    user = db.get(User, session.user_id)
    if user is None or user.banned_at is not None:
        raise invalid
    rt.used_at = now()
    return _tokens(db, session, user)


def revoke_sessions(db: Session, user_id: uuid.UUID, keep: uuid.UUID | None = None) -> None:
    stmt = delete(AuthSession).where(AuthSession.user_id == user_id)
    if keep is not None:
        stmt = stmt.where(AuthSession.id != keep)
    db.execute(stmt)


class Current:
    def __init__(self, user: User, session: AuthSession):
        self.user = user
        self.session = session


def current(request: Request, db: Annotated[Session, Depends(get_db)]) -> Current:
    header = request.headers.get("authorization", "")
    scheme, _, token = header.partition(" ")
    if scheme.lower() != "bearer" or not (16 <= len(token) <= 200):
        raise ApiError(401, "unauthorized", "Log in om verder te gaan.")
    session = db.scalar(select(AuthSession).where(AuthSession.access_hash == token_hash(token)))
    if session is None or session.expires_at <= now():
        raise ApiError(401, "unauthorized", "Log in om verder te gaan.")
    if session.access_expires_at <= now():
        raise ApiError(401, "token_expired", "Sessie verlopen, vernieuw je token.")
    user = db.get(User, session.user_id)
    if user is None or user.banned_at is not None:
        raise ApiError(401, "unauthorized", "Log in om verder te gaan.")
    request.state.user_id = user.id
    return Current(user, session)


CurrentUser = Annotated[Current, Depends(current)]
DB = Annotated[Session, Depends(get_db)]
