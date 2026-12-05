from datetime import date, timedelta

from sqlalchemy import func, select, text

from focusblok_api.admin import main as admin
from focusblok_api.db import get_engine, get_sessionmaker
from focusblok_api.jobs import run_once
from focusblok_api.models import DailyStat, User

from .conftest import PASSWORD, auth, register


def test_retention_removes_old_stats_and_inactive_accounts(client):
    a = register(client, "anna")
    register(client, "oud")
    with get_engine().begin() as c:
        c.execute(
            text("insert into daily_stats values (:u, :d, 10)"),
            {"u": a["user"]["id"], "d": date.today() - timedelta(days=80)},
        )
        c.execute(
            text("insert into daily_stats values (:u, :d, 10)"), {"u": a["user"]["id"], "d": date.today()}
        )
        c.execute(
            text("update users set last_login_at = now() - interval '25 months' where username = 'oud'")
        )
    result = run_once()
    assert result["daily_stats"] == 1 and result["inactive_users"] == 1
    with get_sessionmaker()() as s:
        assert s.scalar(select(func.count()).select_from(DailyStat)) == 1
        assert list(s.scalars(select(User.username))) == ["anna"]


def test_admin_ban_and_reports(client, capsys):
    a, b = register(client, "anna"), register(client, "bram")
    client.post("/v1/reports", json={"userId": b["user"]["id"], "reason": "username"}, headers=auth(a))
    assert admin(["reports"]) == 0
    assert "@bram" in capsys.readouterr().out
    assert admin(["ban", "bram"]) == 0
    assert client.get("/v1/me", headers=auth(b)).status_code == 401
    assert client.get("/v1/users/lookup", params={"username": "bram"}, headers=auth(a)).status_code == 404
    assert admin(["unban", "bram"]) == 0
    assert client.post("/v1/auth/login", json={"username": "bram", "password": PASSWORD}).status_code == 200


def test_seed_demo_account_for_app_review(client, capsys):
    import re

    assert admin(["seed-demo"]) == 0
    out = capsys.readouterr().out
    password = re.search(r"wachtwoord:\s+(\S+)", out).group(1)
    t = client.post("/v1/auth/login", json={"username": "review_demo", "password": password}).json()
    names = [f["user"]["username"] for f in client.get("/v1/friends", headers=auth(t)).json()["friends"]]
    assert names == ["demo_lisa", "demo_noah"]
    lb = client.get("/v1/leaderboard", headers=auth(t)).json()
    assert len(lb["entries"]) == 3
    assert admin(["seed-demo"]) == 0  # idempotent
    # Demo-accounts worden niet opgeruimd wegens inactiviteit.
    with get_engine().begin() as c:
        c.execute(text("update users set last_login_at = now() - interval '30 months'"))
    assert run_once()["inactive_users"] == 0


def test_report_notifies_moderation_mailbox(client, monkeypatch):
    from focusblok_api import mailer
    from focusblok_api.config import get_settings

    monkeypatch.setattr(get_settings(), "moderation_email", "moderatie@example.nl")
    a, b = register(client, "anna"), register(client, "bram")
    mailer.OUTBOX.clear()
    client.post("/v1/reports", json={"userId": b["user"]["id"], "reason": "username"}, headers=auth(a))
    assert len(mailer.OUTBOX) == 1 and mailer.OUTBOX[0].to == "moderatie@example.nl"
    assert "@bram" in mailer.OUTBOX[0].body and "anna" not in mailer.OUTBOX[0].body
