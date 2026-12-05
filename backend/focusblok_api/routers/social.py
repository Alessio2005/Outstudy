"""Vrienden, verzoeken, uitnodigingen, blokkeren, melden en het leaderboard.

Autorisatie: elk object wordt gecontroleerd op eigenaarschap. Andermans gegevens zijn alleen zichtbaar
voor geaccepteerde vrienden en alleen voor cijfers die zij zelf delen (geen IDOR).
"""

import uuid
from datetime import timedelta
from typing import Literal
from zoneinfo import ZoneInfo

from fastapi import APIRouter, BackgroundTasks, Query, Response
from sqlalchemy import and_, delete, func, or_, select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from .. import audit, mailer, ratelimit
from ..auth import DB, CurrentUser, now
from ..config import get_settings
from ..errors import ApiError, not_found
from ..models import Block, DailyStat, FriendRequest, Friendship, Invite, Report, User
from ..ratelimit import DAY, HOUR
from ..schemas import (
    Accepted,
    BlockIn,
    BlockList,
    Friend,
    FriendList,
    FriendRequestIn,
    FriendRequestOut,
    FriendRequests,
    Leaderboard,
    LeaderboardEntry,
    PublicUser,
    ReportIn,
)
from ..security.tokens import normalize_invite_code, token_hash

router = APIRouter(prefix="/v1", tags=["social"])

MAX_FRIENDS = 200
MAX_OUTGOING = 50
MAX_INVITE_USES = 20


def pub(u: User) -> PublicUser:
    return PublicUser(id=u.id, username=u.username)


def _pair(a: uuid.UUID, b: uuid.UUID) -> tuple[uuid.UUID, uuid.UUID]:
    return (a, b) if a < b else (b, a)


def is_blocked_either_way(db: Session, a: uuid.UUID, b: uuid.UUID) -> bool:
    return (
        db.scalar(
            select(func.count())
            .select_from(Block)
            .where(
                or_(
                    and_(Block.blocker == a, Block.blocked == b), and_(Block.blocker == b, Block.blocked == a)
                )
            )
        )
        > 0
    )


def friendship(db: Session, a: uuid.UUID, b: uuid.UUID) -> Friendship | None:
    x, y = _pair(a, b)
    return db.get(Friendship, (x, y))


def friend_ids(db: Session, uid: uuid.UUID) -> list[uuid.UUID]:
    rows = db.execute(
        select(Friendship.user_a, Friendship.user_b).where(
            or_(Friendship.user_a == uid, Friendship.user_b == uid)
        )
    )
    return [b if a == uid else a for a, b in rows]


def visible_user(db: Session, me: uuid.UUID, uid: uuid.UUID) -> User | None:
    """Een andere gebruiker zoals ik hem mag zien: bestaat, niet verbannen, geen blokkade. Anders None."""
    if uid == me:
        return None
    u = db.get(User, uid)
    if u is None or u.banned_at is not None or is_blocked_either_way(db, me, uid):
        return None
    return u


def _make_friends(db: Session, a: uuid.UUID, b: uuid.UUID) -> Friendship:
    for uid in (a, b):
        if len(friend_ids(db, uid)) >= MAX_FRIENDS:
            raise ApiError(409, "friend_limit", f"Maximaal {MAX_FRIENDS} vrienden.")
    db.execute(
        delete(FriendRequest).where(
            or_(
                and_(FriendRequest.from_user == a, FriendRequest.to_user == b),
                and_(FriendRequest.from_user == b, FriendRequest.to_user == a),
            )
        )
    )
    x, y = _pair(a, b)
    f = Friendship(user_a=x, user_b=y, created_at=now())
    db.add(f)
    db.flush()
    return f


# ---------- opzoeken ----------


@router.get("/users/lookup", response_model=PublicUser, tags=["social"])
def lookup(cur: CurrentUser, db: DB, username: str = Query(min_length=3, max_length=20)) -> PublicUser:
    """Exacte gebruikersnaam (geen zoeken op een deel, tegen het afstruinen van namen)."""
    ratelimit.hit("lookup", str(cur.user.id), 30, HOUR)
    u = db.scalar(select(User).where(User.username == username.strip().lower()))
    if u is None or (v := visible_user(db, cur.user.id, u.id)) is None:
        raise not_found("Gebruiker niet gevonden.")
    return pub(v)


# ---------- vrienden ----------


@router.get("/friends", response_model=FriendList)
def list_friends(cur: CurrentUser, db: DB) -> FriendList:
    me = cur.user.id
    rows = db.execute(
        select(Friendship, User)
        .join(
            User,
            or_(
                and_(Friendship.user_a == me, User.id == Friendship.user_b),
                and_(Friendship.user_b == me, User.id == Friendship.user_a),
            ),
        )
        .where(User.banned_at.is_(None))
        .order_by(User.username)
    )
    return FriendList(friends=[Friend(user=pub(u), since=f.created_at) for f, u in rows])


@router.delete("/friends/{user_id}", status_code=204)
def remove_friend(user_id: uuid.UUID, cur: CurrentUser, db: DB) -> Response:
    f = friendship(db, cur.user.id, user_id)
    if f is None:
        raise not_found()
    db.delete(f)
    audit.record(db, "friend_removed", cur.user.id)
    return Response(status_code=204)


def _req_out(db: Session, r: FriendRequest) -> FriendRequestOut:
    frm, to = db.get(User, r.from_user), db.get(User, r.to_user)
    return FriendRequestOut.model_validate(
        {"id": r.id, "from": pub(frm), "to": pub(to), "created_at": r.created_at}
    )


@router.get("/friends/requests", response_model=FriendRequests)
def list_requests(cur: CurrentUser, db: DB) -> FriendRequests:
    me = cur.user.id
    incoming = db.scalars(
        select(FriendRequest).where(FriendRequest.to_user == me).order_by(FriendRequest.created_at.desc())
    )
    outgoing = db.scalars(
        select(FriendRequest).where(FriendRequest.from_user == me).order_by(FriendRequest.created_at.desc())
    )

    def ok(r: FriendRequest) -> bool:
        other = r.from_user if r.to_user == me else r.to_user
        return visible_user(db, me, other) is not None

    return FriendRequests(
        incoming=[_req_out(db, r) for r in incoming if ok(r)],
        outgoing=[_req_out(db, r) for r in outgoing if ok(r)],
    )


@router.post(
    "/friends/requests",
    status_code=201,
    response_model=FriendRequestOut | Friend,
    responses={
        200: {"model": Friend, "description": "Direct vrienden (uitnodigingscode of wederzijds verzoek)"}
    },
)
def send_request(
    body: FriendRequestIn, cur: CurrentUser, db: DB, response: Response
) -> FriendRequestOut | Friend:
    me = cur.user.id
    ratelimit.hit("friend-request", str(me), 30, HOUR)

    if body.invite_code is not None:
        code = normalize_invite_code(body.invite_code)
        inv = db.scalar(select(Invite).where(Invite.code_hash == token_hash(code)).with_for_update())
        if inv is None or inv.expires_at <= now() or inv.uses >= MAX_INVITE_USES:
            raise not_found("Deze uitnodiging is ongeldig of verlopen.")
        other = visible_user(db, me, inv.user_id)
        if other is None:
            raise not_found("Deze uitnodiging is ongeldig of verlopen.")
        if friendship(db, me, other.id):
            raise ApiError(409, "already_friends", "Jullie zijn al vrienden.")
        f = _make_friends(db, me, other.id)
        inv.uses += 1
        audit.record(db, "friend_added", me, via="invite")
        response.status_code = 200
        return Friend(user=pub(other), since=f.created_at)

    target = db.scalar(select(User).where(User.username == body.username))
    other = visible_user(db, me, target.id) if target else None
    if other is None:
        raise not_found("Gebruiker niet gevonden.")
    if friendship(db, me, other.id):
        raise ApiError(409, "already_friends", "Jullie zijn al vrienden.")
    reverse = db.scalar(
        select(FriendRequest).where(FriendRequest.from_user == other.id, FriendRequest.to_user == me)
    )
    if reverse is not None:
        f = _make_friends(db, me, other.id)
        audit.record(db, "friend_added", me, via="mutual")
        response.status_code = 200
        return Friend(user=pub(other), since=f.created_at)
    outgoing = db.scalar(select(func.count()).select_from(FriendRequest).where(FriendRequest.from_user == me))
    if outgoing >= MAX_OUTGOING:
        raise ApiError(409, "request_limit", f"Je hebt al {MAX_OUTGOING} openstaande verzoeken.")
    r = FriendRequest(id=uuid.uuid4(), from_user=me, to_user=other.id, created_at=now())
    db.add(r)
    try:
        db.flush()
    except IntegrityError:
        raise ApiError(409, "request_exists", "Je hebt al een verzoek gestuurd.") from None
    audit.record(db, "friend_request_sent", me)
    return _req_out(db, r)


def _incoming(db: Session, me: uuid.UUID, request_id: uuid.UUID) -> FriendRequest:
    r = db.get(FriendRequest, request_id)
    if r is None or r.to_user != me:  # alleen de ontvanger
        raise not_found()
    return r


@router.post("/friends/requests/{request_id}/accept", response_model=Friend)
def accept(request_id: uuid.UUID, cur: CurrentUser, db: DB) -> Friend:
    r = _incoming(db, cur.user.id, request_id)
    other = visible_user(db, cur.user.id, r.from_user)
    if other is None:
        db.delete(r)
        db.commit()
        raise not_found()
    f = _make_friends(db, cur.user.id, other.id)
    audit.record(db, "friend_added", cur.user.id, via="request")
    return Friend(user=pub(other), since=f.created_at)


@router.post("/friends/requests/{request_id}/decline", status_code=204)
def decline(request_id: uuid.UUID, cur: CurrentUser, db: DB) -> Response:
    db.delete(_incoming(db, cur.user.id, request_id))
    return Response(status_code=204)


@router.delete("/friends/requests/{request_id}", status_code=204)
def cancel(request_id: uuid.UUID, cur: CurrentUser, db: DB) -> Response:
    r = db.get(FriendRequest, request_id)
    if r is None or r.from_user != cur.user.id:  # alleen de verzender
        raise not_found()
    db.delete(r)
    return Response(status_code=204)


# ---------- blokkeren en melden ----------


@router.get("/blocks", response_model=BlockList)
def list_blocks(cur: CurrentUser, db: DB) -> BlockList:
    rows = db.scalars(
        select(User)
        .join(Block, Block.blocked == User.id)
        .where(Block.blocker == cur.user.id)
        .order_by(User.username)
    )
    return BlockList(blocked=[pub(u) for u in rows])


@router.post("/blocks", status_code=204)
def block(body: BlockIn, cur: CurrentUser, db: DB) -> Response:
    me = cur.user.id
    ratelimit.hit("block", str(me), 60, HOUR)
    if body.user_id == me or db.get(User, body.user_id) is None:
        raise not_found()
    if db.get(Block, (me, body.user_id)) is None:
        db.add(Block(blocker=me, blocked=body.user_id, created_at=now()))
    f = friendship(db, me, body.user_id)
    if f:
        db.delete(f)
    db.execute(
        delete(FriendRequest).where(
            or_(
                and_(FriendRequest.from_user == me, FriendRequest.to_user == body.user_id),
                and_(FriendRequest.from_user == body.user_id, FriendRequest.to_user == me),
            )
        )
    )
    audit.record(db, "user_blocked", me)
    return Response(status_code=204)


@router.delete("/blocks/{user_id}", status_code=204)
def unblock(user_id: uuid.UUID, cur: CurrentUser, db: DB) -> Response:
    b = db.get(Block, (cur.user.id, user_id))
    if b is None:
        raise not_found()
    db.delete(b)
    return Response(status_code=204)


@router.post("/reports", status_code=202, response_model=Accepted)
def report(body: ReportIn, cur: CurrentUser, db: DB, bg: BackgroundTasks) -> Accepted:
    """Melding voor moderatie (binnen 24 uur bekeken, Apple 1.2)."""
    me = cur.user.id
    ratelimit.hit("report", str(me), 20, DAY)
    target = db.get(User, body.user_id)
    if target is None or target.id == me:
        raise not_found()
    report_id = uuid.uuid4()
    db.add(
        Report(
            id=report_id,
            reporter_id=me,
            reported_id=target.id,
            reported_username=target.username,
            reason=body.reason,
            details=body.details or None,
        )
    )
    audit.record(db, "report_created", me, reason=body.reason)
    if to := get_settings().moderation_email:
        bg.add_task(mailer.send, mailer.report_mail(to, str(report_id), body.reason, target.username))
    return Accepted()


# ---------- leaderboard ----------


def _rank(values: list[tuple[User, int]], me: uuid.UUID) -> list[LeaderboardEntry]:
    values.sort(key=lambda t: (-t[1], t[0].username))
    out: list[LeaderboardEntry] = []
    prev, rank = None, 0
    for i, (u, v) in enumerate(values, start=1):
        if v != prev:
            rank, prev = i, v
        out.append(LeaderboardEntry(rank=rank, user=pub(u), value=v, is_me=u.id == me))
    return out


@router.get("/leaderboard", response_model=Leaderboard)
def leaderboard(
    cur: CurrentUser,
    db: DB,
    period: Literal["week", "month", "all"] = "week",
    metric: Literal["focusMinutes", "xp", "streak"] = "focusMinutes",
) -> Leaderboard:
    ratelimit.hit("leaderboard", str(cur.user.id), 120, HOUR)
    me = cur.user
    ids = [me.id, *friend_ids(db, me.id)]
    users = [u for u in db.scalars(select(User).where(User.id.in_(ids), User.banned_at.is_(None)))]
    today = now().astimezone(ZoneInfo(me.time_zone)).date()
    starts_on = None
    values: list[tuple[User, int]] = []
    if metric == "focusMinutes":
        sharing = [u for u in users if u.share_focus_minutes]
        if period == "all":
            values = [(u, u.total_focus_minutes) for u in sharing if u.total_focus_minutes is not None]
        else:
            starts_on = today - timedelta(days=today.weekday()) if period == "week" else today.replace(day=1)
            sums = dict(
                db.execute(
                    select(DailyStat.user_id, func.sum(DailyStat.focus_minutes))
                    .where(DailyStat.user_id.in_([u.id for u in sharing]), DailyStat.day >= starts_on)
                    .group_by(DailyStat.user_id)
                ).all()
            )
            values = [(u, int(sums.get(u.id, 0))) for u in sharing if u.stats_updated_at is not None]
    elif metric == "xp":
        values = [(u, u.xp) for u in users if u.share_xp and u.xp is not None]
    else:
        values = [(u, u.streak) for u in users if u.share_streak and u.streak is not None]
    return Leaderboard(
        period=period, metric=metric, starts_on=starts_on, entries=_rank(values, me.id), updated_at=now()
    )
