"""Moderatie vanaf de server (geen web-admin = kleiner aanvalsoppervlak).

python -m focusblok_api.admin reports            open meldingen
python -m focusblok_api.admin resolve <id> <tekst>
python -m focusblok_api.admin ban <gebruikersnaam>   (trekt sessies in, verbergt uit lijsten)
python -m focusblok_api.admin unban <gebruikersnaam>
python -m focusblok_api.admin rename <oud> <nieuw>   (aanstootgevende naam vervangen)
python -m focusblok_api.admin purge                  bewaartermijnen nu toepassen
"""

import secrets
import sys
import uuid
from datetime import timedelta

from sqlalchemy import delete, select
from sqlalchemy.dialects.postgresql import insert

from . import audit
from .auth import now
from .config import get_settings
from .db import get_sessionmaker
from .jobs import run_once
from .models import AuthSession, DailyStat, Friendship, Report, User
from .security.passwords import hash_password


def main(argv: list[str]) -> int:
    if not argv:
        print(__doc__)
        return 1
    cmd, *args = argv
    with get_sessionmaker()() as db, db.begin():
        if cmd == "reports":
            for r in db.scalars(
                select(Report).where(Report.resolved_at.is_(None)).order_by(Report.created_at)
            ):
                print(
                    f"{r.id}  {r.created_at:%Y-%m-%d %H:%M}  {r.reason:<10} @{r.reported_username}  {r.details or ''}"
                )
        elif cmd == "resolve" and len(args) >= 2:
            r = db.get(Report, uuid.UUID(args[0]))
            if r is None:
                print("niet gevonden")
                return 1
            r.resolved_at, r.resolution = now(), " ".join(args[1:])[:200]
        elif cmd in ("ban", "unban", "rename") and args:
            u = db.scalar(select(User).where(User.username == args[0].lower()))
            if u is None:
                print("niet gevonden")
                return 1
            if cmd == "ban":
                u.banned_at = now()
                db.execute(delete(AuthSession).where(AuthSession.user_id == u.id))
            elif cmd == "unban":
                u.banned_at = None
            else:
                u.username = args[1].lower()
            audit.record(db, f"admin_{cmd}", u.id)
        elif cmd == "seed-demo":
            seed_demo(db)
        elif cmd == "purge":
            print(run_once())
        else:
            print(__doc__)
            return 1
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))


def seed_demo(db) -> None:
    """Demo-account voor App Review met twee vrienden die cijfers delen. Idempotent."""
    names = get_settings().demo_usernames
    users = []
    password = ""
    for i, name in enumerate(names):
        u = db.scalar(select(User).where(User.username == name))
        pw = secrets.token_urlsafe(12) if i == 0 else secrets.token_urlsafe(24)
        if i == 0:
            password = pw
        if u is None:
            u = User(id=uuid.uuid4(), username=name, accepted_privacy_version="demo")
            db.add(u)
        u.password_hash, u.password_peppered = hash_password(pw)
        u.share_focus_minutes = u.share_xp = u.share_streak = True
        u.banned_at = None
        u.last_login_at = now()
        db.flush()
        users.append(u)
    me, *friends = users
    today = now().date()
    for n, u in enumerate(users):
        total = 0
        for d in range(14):
            minutes = (40 + 17 * n + 13 * d) % 150 + 20
            total += minutes
            stmt = insert(DailyStat).values(
                user_id=u.id, day=today - timedelta(days=d), focus_minutes=minutes
            )
            db.execute(
                stmt.on_conflict_do_update(index_elements=["user_id", "day"], set_={"focus_minutes": minutes})
            )
        u.total_focus_minutes, u.xp, u.streak, u.stats_updated_at = (
            total + 1000 * (n + 1),
            1500 + 400 * n,
            3 + 2 * n,
            now(),
        )
    for f in friends:
        a, b = (me.id, f.id) if me.id < f.id else (f.id, me.id)
        if db.get(Friendship, (a, b)) is None:
            db.add(Friendship(user_a=a, user_b=b, created_at=now()))
    db.execute(delete(AuthSession).where(AuthSession.user_id.in_([u.id for u in users])))
    print(
        f"Demo-account voor App Store Connect (App Review Information):\n  gebruikersnaam: {me.username}\n  wachtwoord:     {password}"
    )
