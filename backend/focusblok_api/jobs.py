"""Bewaartermijnen afdwingen. Draai elk uur: python -m focusblok_api.jobs [--loop]

| Gegevens | Termijn |
|---|---|
| Dagcijfers focusminuten | 62 dagen |
| Verlopen sessies, refresh tokens, e-maillinks, rate-limit-tellers | direct na verlopen (rate limits na 2 dagen) |
| Onbevestigd nieuw e-mailadres | 7 dagen |
| Auditlog | 90 dagen |
| Afgehandelde meldingen | 180 dagen na afhandeling |
| Accounts zonder login | 24 maanden, daarna volledig verwijderd (behalve App Review-demo-accounts) |
"""

import logging
import sys
import time

from sqlalchemy import text

from .config import get_settings
from .db import get_engine

log = logging.getLogger("focusblok.jobs")

STATEMENTS = {
    "daily_stats": "delete from daily_stats where day < (current_date - interval '62 days')",
    "sessions": "delete from sessions where expires_at < now()",
    "refresh_tokens": "delete from refresh_tokens where expires_at < now() or used_at < now() - interval '1 day'",
    "email_tokens": "delete from email_tokens where expires_at < now() or used_at is not null",
    "rate_limits": "delete from rate_limits where window_start < now() - interval '2 days'",
    "pending_email": "update users set pending_email = null where pending_email is not null "
    "and not exists (select 1 from email_tokens t where t.user_id = users.id and t.purpose = 'verify') "
    "and created_at < now() - interval '7 days'",
    "audit_log": "delete from audit_log where at < now() - interval '90 days'",
    "reports": "delete from reports where resolved_at < now() - interval '180 days'",
    "inactive_users": "delete from users where coalesce(last_login_at, created_at) < now() - interval '24 months' "
    "and username <> all(:demo)",
}


def run_once() -> dict[str, int]:
    result = {}
    with get_engine().begin() as conn:
        for name, sql in STATEMENTS.items():
            params = {"demo": get_settings().demo_usernames} if ":demo" in sql else {}
            result[name] = conn.execute(text(sql), params).rowcount
    log.info("opgeschoond: %s", result)
    return result


if __name__ == "__main__":
    logging.basicConfig(level=logging.INFO, format="%(asctime)s %(levelname)s %(name)s %(message)s")
    if "--loop" in sys.argv:
        while True:
            run_once()
            time.sleep(3600)
    else:
        run_once()
