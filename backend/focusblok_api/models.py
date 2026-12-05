"""Datamodel. Bewust minimaal: geen Schermtijd-data, app-selecties, taaknamen, notities of tijdstippen."""

import uuid
from datetime import date, datetime

from sqlalchemy import (
    CheckConstraint,
    Date,
    DateTime,
    ForeignKey,
    Index,
    Integer,
    LargeBinary,
    String,
    UniqueConstraint,
    func,
)
from sqlalchemy.dialects.postgresql import JSONB, UUID
from sqlalchemy.orm import DeclarativeBase, Mapped, mapped_column


class Base(DeclarativeBase):
    pass


def _uuid() -> uuid.UUID:
    return uuid.uuid4()


CASCADE = {"ondelete": "CASCADE"}


class User(Base):
    __tablename__ = "users"

    id: Mapped[uuid.UUID] = mapped_column(UUID(as_uuid=True), primary_key=True, default=_uuid)
    username: Mapped[str] = mapped_column(String(20), unique=True)
    # Geverifieerd e-mailadres (uniek). Een nieuw adres staat in pending_email tot het bevestigd is.
    email: Mapped[str | None] = mapped_column(String(254), unique=True)
    pending_email: Mapped[str | None] = mapped_column(String(254), index=True)
    email_verified_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))
    password_hash: Mapped[str | None] = mapped_column(String(255))
    password_peppered: Mapped[bool] = mapped_column(default=False)
    apple_sub: Mapped[str | None] = mapped_column(String(255), unique=True)
    accepted_privacy_version: Mapped[str] = mapped_column(String(20))
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now())
    last_login_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))
    username_changed_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))
    banned_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))

    # Delen (opt-in, standaard uit).
    share_focus_minutes: Mapped[bool] = mapped_column(default=False)
    share_xp: Mapped[bool] = mapped_column(default=False)
    share_streak: Mapped[bool] = mapped_column(default=False)
    time_zone: Mapped[str] = mapped_column(String(64), default="Europe/Amsterdam")
    total_focus_minutes: Mapped[int | None] = mapped_column(Integer)
    xp: Mapped[int | None] = mapped_column(Integer)
    streak: Mapped[int | None] = mapped_column(Integer)
    stats_updated_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))


class AuthSession(Base):
    """Een ingelogd apparaat. Access token en refresh tokens worden alleen als SHA-256-hash bewaard."""

    __tablename__ = "sessions"

    id: Mapped[uuid.UUID] = mapped_column(UUID(as_uuid=True), primary_key=True, default=_uuid)
    user_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("users.id", **CASCADE), index=True)
    access_hash: Mapped[bytes] = mapped_column(LargeBinary(32), unique=True)
    access_expires_at: Mapped[datetime] = mapped_column(DateTime(timezone=True))
    expires_at: Mapped[datetime] = mapped_column(DateTime(timezone=True))
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now())


class RefreshToken(Base):
    __tablename__ = "refresh_tokens"

    token_hash: Mapped[bytes] = mapped_column(LargeBinary(32), primary_key=True)
    session_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("sessions.id", **CASCADE), index=True)
    used_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))
    expires_at: Mapped[datetime] = mapped_column(DateTime(timezone=True))


class EmailToken(Base):
    """Eenmalige links voor e-mailverificatie en wachtwoordherstel (hash opgeslagen)."""

    __tablename__ = "email_tokens"

    token_hash: Mapped[bytes] = mapped_column(LargeBinary(32), primary_key=True)
    user_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("users.id", **CASCADE), index=True)
    purpose: Mapped[str] = mapped_column(String(16))
    email: Mapped[str] = mapped_column(String(254))
    expires_at: Mapped[datetime] = mapped_column(DateTime(timezone=True))
    used_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))

    __table_args__ = (CheckConstraint("purpose in ('verify', 'reset')", name="email_token_purpose"),)


class Friendship(Base):
    """Eén rij per vriendschap; user_a < user_b zodat er geen dubbele paren zijn."""

    __tablename__ = "friendships"

    user_a: Mapped[uuid.UUID] = mapped_column(ForeignKey("users.id", **CASCADE), primary_key=True)
    user_b: Mapped[uuid.UUID] = mapped_column(ForeignKey("users.id", **CASCADE), primary_key=True, index=True)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now())

    __table_args__ = (CheckConstraint("user_a < user_b", name="friendship_order"),)


class FriendRequest(Base):
    __tablename__ = "friend_requests"

    id: Mapped[uuid.UUID] = mapped_column(UUID(as_uuid=True), primary_key=True, default=_uuid)
    from_user: Mapped[uuid.UUID] = mapped_column(ForeignKey("users.id", **CASCADE), index=True)
    to_user: Mapped[uuid.UUID] = mapped_column(ForeignKey("users.id", **CASCADE), index=True)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now())

    __table_args__ = (
        UniqueConstraint("from_user", "to_user", name="friend_request_pair"),
        CheckConstraint("from_user <> to_user", name="friend_request_not_self"),
    )


class Block(Base):
    __tablename__ = "blocks"

    blocker: Mapped[uuid.UUID] = mapped_column(ForeignKey("users.id", **CASCADE), primary_key=True)
    blocked: Mapped[uuid.UUID] = mapped_column(
        ForeignKey("users.id", **CASCADE), primary_key=True, index=True
    )
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now())


class Invite(Base):
    """Uitnodigingscode: één actieve per gebruiker, 7 dagen, max 20 keer. Alleen de hash staat hier."""

    __tablename__ = "invites"

    user_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("users.id", **CASCADE), primary_key=True)
    code_hash: Mapped[bytes] = mapped_column(LargeBinary(32), unique=True)
    uses: Mapped[int] = mapped_column(Integer, default=0)
    expires_at: Mapped[datetime] = mapped_column(DateTime(timezone=True))


class Report(Base):
    __tablename__ = "reports"

    id: Mapped[uuid.UUID] = mapped_column(UUID(as_uuid=True), primary_key=True, default=_uuid)
    # Melder wordt geanonimiseerd (NULL) als die zijn account verwijdert.
    reporter_id: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("users.id", ondelete="SET NULL"))
    reported_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("users.id", **CASCADE), index=True)
    # Momentopname van de gemelde naam, zodat moderatie ook werkt als de naam intussen veranderd is.
    reported_username: Mapped[str] = mapped_column(String(20))
    reason: Mapped[str] = mapped_column(String(20))
    details: Mapped[str | None] = mapped_column(String(500))
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now())
    resolved_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))
    resolution: Mapped[str | None] = mapped_column(String(200))


class DailyStat(Base):
    """Focusminuten per kalenderdag. Alleen de laatste 62 dagen worden bewaard."""

    __tablename__ = "daily_stats"

    user_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("users.id", **CASCADE), primary_key=True)
    day: Mapped[date] = mapped_column(Date, primary_key=True)
    focus_minutes: Mapped[int] = mapped_column(Integer)

    __table_args__ = (
        CheckConstraint("focus_minutes between 0 and 1440", name="daily_stat_minutes"),
        Index("ix_daily_stats_day", "day"),
    )


class RateLimit(Base):
    """Vaste tijdvensters per sleutel. De sleutel is een HMAC (bevat dus geen IP of e-mail in leesbare vorm)."""

    __tablename__ = "rate_limits"

    key: Mapped[bytes] = mapped_column(LargeBinary(32), primary_key=True)
    window_start: Mapped[datetime] = mapped_column(DateTime(timezone=True), primary_key=True)
    count: Mapped[int] = mapped_column(Integer, default=0)


class AuditEvent(Base):
    """Auditlog zonder PII: subject is een HMAC van het gebruikers-ID, meta bevat nooit namen/adressen/tokens."""

    __tablename__ = "audit_log"

    id: Mapped[int] = mapped_column(Integer, primary_key=True, autoincrement=True)
    at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now(), index=True)
    event: Mapped[str] = mapped_column(String(40))
    subject: Mapped[bytes | None] = mapped_column(LargeBinary(32), index=True)
    meta: Mapped[dict] = mapped_column(JSONB, default=dict)
