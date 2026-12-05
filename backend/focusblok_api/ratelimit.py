"""Rate limiting in Postgres (werkt ook met meerdere app-instanties). Vaste vensters per sleutel.

Draait in een eigen transactie, zodat een poging ook telt als het verzoek daarna faalt en wordt teruggedraaid.
"""

from datetime import UTC, datetime, timedelta

from sqlalchemy import text

from .db import get_engine
from .errors import ApiError
from .security.tokens import keyed_hash

HOUR = timedelta(hours=1)
DAY = timedelta(days=1)
MINUTE = timedelta(minutes=1)


def hit(scope: str, subject: str, limit: int, window: timedelta) -> None:
    """Telt één poging. Gooit 429 als de limiet in dit venster overschreden is."""
    now = datetime.now(UTC)
    seconds = int(window.total_seconds())
    start = datetime.fromtimestamp(int(now.timestamp()) // seconds * seconds, UTC)
    key = keyed_hash(f"{scope}:{subject}")
    with get_engine().begin() as conn:
        count = conn.execute(
            text(
                "insert into rate_limits (key, window_start, count) values (:k, :w, 1) "
                "on conflict (key, window_start) do update set count = rate_limits.count + 1 "
                "returning count"
            ),
            {"k": key, "w": start},
        ).scalar_one()
    if count > limit:
        retry = int((start + window - now).total_seconds()) + 1
        raise ApiError(
            429,
            "rate_limited",
            "Te veel pogingen. Probeer het later opnieuw.",
            headers={"Retry-After": str(max(retry, 1))},
        )
