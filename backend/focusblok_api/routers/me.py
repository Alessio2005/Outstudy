from datetime import timedelta
from zoneinfo import ZoneInfo, ZoneInfoNotFoundError, available_timezones

from fastapi import APIRouter, BackgroundTasks, Response
from sqlalchemy import delete, or_, select
from sqlalchemy.dialects.postgresql import insert

from .. import apple, audit, mailer, ratelimit
from ..auth import DB, CurrentUser, me_out, now, revoke_sessions, start_session
from ..config import get_settings
from ..emailflow import normalize_email, start_verification
from ..errors import ApiError, validation
from ..models import (
    AuditEvent,
    Block,
    DailyStat,
    EmailToken,
    FriendRequest,
    Friendship,
    Invite,
    Report,
    User,
)
from ..ratelimit import DAY, HOUR
from ..schemas import AuthResponse, ChangePasswordIn, DeleteMeIn, InviteOut, Me, MePatch, StatsIn
from ..security.passwords import hash_password, password_problem, verify_password
from ..security.tokens import new_invite_code, normalize_invite_code, token_hash
from .auth import check_username

router = APIRouter(prefix="/v1/me", tags=["me"])

USERNAME_CHANGE_INTERVAL = timedelta(days=30)
STATS_RETENTION_DAYS = 62
INVITE_TTL = timedelta(days=7)


@router.get("", response_model=Me)
def get_me(cur: CurrentUser) -> Me:
    return me_out(cur.user)


def wipe_focus_stats(db, user: User) -> None:
    db.execute(delete(DailyStat).where(DailyStat.user_id == user.id))
    user.total_focus_minutes = None


@router.patch("", response_model=Me)
def patch_me(body: MePatch, cur: CurrentUser, db: DB, bg: BackgroundTasks) -> Me:
    user = cur.user
    if body.username is not None and body.username != user.username:
        if user.username_changed_at and now() - user.username_changed_at < USERNAME_CHANGE_INTERVAL:
            raise ApiError(429, "rate_limited", "Je kunt je gebruikersnaam één keer per 30 dagen wijzigen.")
        check_username(body.username)
        if db.scalar(select(User.id).where(User.username == body.username)):
            raise ApiError(409, "username_taken", "Deze gebruikersnaam is al bezet.", "username")
        user.username = body.username
        user.username_changed_at = now()
        audit.record(db, "username_changed", user.id)
    if body.email is not None:
        ratelimit.hit("email-change", str(user.id), 5, DAY)
        email = normalize_email(body.email)
        if email != user.email:
            start_verification(db, user, email, bg)
    if body.sharing is not None:
        sh = body.sharing
        # Uitzetten wist de bijbehorende cijfers direct (niet alleen verbergen).
        if sh.focus_minutes is not None:
            if not sh.focus_minutes:
                wipe_focus_stats(db, user)
            user.share_focus_minutes = sh.focus_minutes
        if sh.xp is not None:
            if not sh.xp:
                user.xp = None
            user.share_xp = sh.xp
        if sh.streak is not None:
            if not sh.streak:
                user.streak = None
            user.share_streak = sh.streak
        audit.record(db, "sharing_changed", user.id)
    db.flush()
    return me_out(user)


@router.post("/password", response_model=AuthResponse)
def change_password(body: ChangePasswordIn, cur: CurrentUser, db: DB, bg: BackgroundTasks) -> AuthResponse:
    """Wijzigt het wachtwoord en trekt ALLE sessies in; je krijgt een nieuwe sessie voor dit apparaat terug."""
    ratelimit.hit("password-change", str(cur.user.id), 10, HOUR)
    user = cur.user
    if not user.password_hash or not verify_password(
        user.password_hash, user.password_peppered, body.current_password
    ):
        raise ApiError(401, "invalid_credentials", "Je huidige wachtwoord klopt niet.", "currentPassword")
    if problem := password_problem(body.new_password, user.username, user.email):
        raise validation(problem, "newPassword")
    user.password_hash, user.password_peppered = hash_password(body.new_password)
    revoke_sessions(db, user.id)
    db.execute(delete(EmailToken).where(EmailToken.user_id == user.id, EmailToken.purpose == "reset"))
    audit.record(db, "password_changed", user.id)
    if user.email:
        bg.add_task(mailer.send, mailer.password_changed_mail(user.email))
    return start_session(db, user)


@router.delete("", status_code=204)
def delete_me(body: DeleteMeIn, cur: CurrentUser, db: DB) -> Response:
    """Verwijdert het account en ALLE bijbehorende gegevens direct en definitief (Apple 5.1.1(v), AVG art. 17)."""
    ratelimit.hit("delete-account", str(cur.user.id), 10, HOUR)
    user = cur.user
    if user.password_hash:
        if not body.password or not verify_password(
            user.password_hash, user.password_peppered, body.password
        ):
            raise ApiError(401, "invalid_credentials", "Je wachtwoord klopt niet.", "password")
    if user.apple_sub:
        if not body.apple_authorization_code:
            raise validation("Bevestig met Apple om je account te verwijderen.", "appleAuthorizationCode")
        apple.revoke_with_authorization_code(body.apple_authorization_code)
    if not user.password_hash and not user.apple_sub:
        raise validation("Kan je identiteit niet bevestigen.")
    subject = audit.subject_for(user.id)
    # Alle tabellen hebben ON DELETE CASCADE naar users; meldingen die deze gebruiker deed worden geanonimiseerd.
    db.execute(delete(AuditEvent).where(AuditEvent.subject == subject))
    db.delete(user)
    audit.record(db, "account_deleted")
    return Response(status_code=204)


@router.get("/export")
def export_me(cur: CurrentUser, db: DB) -> dict:
    """Alles wat de server over jou heeft (AVG art. 15 en 20)."""
    ratelimit.hit("export", str(cur.user.id), 10, HOUR)
    u = cur.user

    def name(uid) -> str | None:
        return db.scalar(select(User.username).where(User.id == uid))

    friends = db.scalars(select(Friendship).where(or_(Friendship.user_a == u.id, Friendship.user_b == u.id)))
    requests = db.scalars(
        select(FriendRequest).where(or_(FriendRequest.from_user == u.id, FriendRequest.to_user == u.id))
    )
    blocks = db.scalars(select(Block).where(Block.blocker == u.id))
    reports = db.scalars(select(Report).where(Report.reporter_id == u.id))
    days = db.scalars(select(DailyStat).where(DailyStat.user_id == u.id).order_by(DailyStat.day))
    invite = db.get(Invite, u.id)
    return {
        "exportedAt": now().isoformat(),
        "account": me_out(u).model_dump(mode="json", by_alias=True)
        | {
            "acceptedPrivacyVersion": u.accepted_privacy_version,
            "lastLoginAt": u.last_login_at.isoformat() if u.last_login_at else None,
            "banned": u.banned_at is not None,
        },
        "stats": {
            "totalFocusMinutes": u.total_focus_minutes,
            "xp": u.xp,
            "streak": u.streak,
            "updatedAt": u.stats_updated_at.isoformat() if u.stats_updated_at else None,
            "days": [{"date": d.day.isoformat(), "focusMinutes": d.focus_minutes} for d in days],
        },
        "friends": [
            {"username": name(f.user_b if f.user_a == u.id else f.user_a), "since": f.created_at.isoformat()}
            for f in friends
        ],
        "friendRequests": [
            {
                "direction": "outgoing" if r.from_user == u.id else "incoming",
                "username": name(r.to_user if r.from_user == u.id else r.from_user),
                "createdAt": r.created_at.isoformat(),
            }
            for r in requests
        ],
        "blocked": [{"username": name(b.blocked), "since": b.created_at.isoformat()} for b in blocks],
        "reportsMade": [
            {"reason": r.reason, "details": r.details, "createdAt": r.created_at.isoformat()} for r in reports
        ],
        "invite": {"uses": invite.uses, "expiresAt": invite.expires_at.isoformat()} if invite else None,
        "note": "Wachtwoorden en tokens worden alleen als onomkeerbare hash bewaard en staan daarom niet in deze export.",
    }


def _valid_tz(name: str) -> str:
    if name not in available_timezones():
        raise validation("Onbekende tijdzone.", "timeZone")
    try:
        ZoneInfo(name)
    except ZoneInfoNotFoundError:
        raise validation("Onbekende tijdzone.", "timeZone") from None
    return name


@router.put("/stats", status_code=204)
def put_stats(body: StatsIn, cur: CurrentUser, db: DB) -> Response:
    """Alleen geaggregeerde cijfers die de gebruiker deelt. Niet-gedeelde velden worden genegeerd."""
    ratelimit.hit("stats", str(cur.user.id), 60, HOUR)
    user = cur.user
    tz = _valid_tz(body.time_zone)
    today = now().astimezone(ZoneInfo(tz)).date()
    user.time_zone = tz
    if user.share_focus_minutes and body.days is not None:
        oldest = today - timedelta(days=STATS_RETENTION_DAYS - 1)
        for d in body.days:
            if d.date > today + timedelta(days=1) or d.date < oldest:
                raise validation("Datum valt buiten de laatste 62 dagen.", "days")
        if body.total_focus_minutes is not None and body.total_focus_minutes < sum(
            d.focus_minutes for d in body.days
        ):
            raise validation("Totaal is kleiner dan de som van de dagen.", "totalFocusMinutes")
        for d in body.days:
            stmt = insert(DailyStat).values(user_id=user.id, day=d.date, focus_minutes=d.focus_minutes)
            db.execute(
                stmt.on_conflict_do_update(
                    index_elements=[DailyStat.user_id, DailyStat.day],
                    set_={"focus_minutes": stmt.excluded.focus_minutes},
                )
            )
    if user.share_focus_minutes and body.total_focus_minutes is not None:
        user.total_focus_minutes = body.total_focus_minutes
    if user.share_xp and body.xp is not None:
        user.xp = body.xp
    if user.share_streak and body.streak is not None:
        user.streak = body.streak
    user.stats_updated_at = now()
    return Response(status_code=204)


@router.post("/invite", status_code=201, response_model=InviteOut)
def new_invite(cur: CurrentUser, db: DB) -> InviteOut:
    """Nieuwe uitnodigingscode (7 dagen, max 20 keer). De vorige vervalt."""
    ratelimit.hit("invite-new", str(cur.user.id), 20, DAY)
    code = new_invite_code()
    expires = now() + INVITE_TTL
    stmt = insert(Invite).values(user_id=cur.user.id, code_hash=token_hash(code), uses=0, expires_at=expires)
    db.execute(
        stmt.on_conflict_do_update(
            index_elements=[Invite.user_id],
            set_={"code_hash": stmt.excluded.code_hash, "uses": 0, "expires_at": expires},
        )
    )
    pretty = f"{code[:4]}-{code[4:]}"
    return InviteOut(
        code=pretty,
        url=f"{get_settings().public_base_url}/i/{normalize_invite_code(code)}",
        expires_at=expires,
    )
