import os

os.environ.setdefault(
    "FOCUSBLOK_DATABASE_URL", "postgresql+psycopg://focusblok:devpassword@localhost:5432/focusblok_test"
)
os.environ["FOCUSBLOK_ENVIRONMENT"] = "test"
os.environ["FOCUSBLOK_MAIL_BACKEND"] = "memory"
os.environ["FOCUSBLOK_PUBLIC_BASE_URL"] = "https://api.test"

import re  # noqa: E402

import pytest  # noqa: E402
from alembic import command  # noqa: E402
from alembic.config import Config  # noqa: E402
from fastapi.testclient import TestClient  # noqa: E402
from sqlalchemy import text  # noqa: E402

from focusblok_api import mailer  # noqa: E402
from focusblok_api.db import get_engine  # noqa: E402
from focusblok_api.main import app  # noqa: E402
from focusblok_api.models import Base  # noqa: E402

PASSWORD = "paars-fiets-onder-water"


@pytest.fixture(scope="session", autouse=True)
def _schema():
    with get_engine().begin() as c:
        c.execute(text("drop schema public cascade; create schema public"))
    command.upgrade(Config(os.path.join(os.path.dirname(__file__), "..", "alembic.ini")), "head")


@pytest.fixture(autouse=True)
def _clean():
    tables = ", ".join(t.name for t in Base.metadata.sorted_tables)
    with get_engine().begin() as c:
        c.execute(text(f"truncate {tables} cascade"))
    mailer.OUTBOX.clear()
    yield


@pytest.fixture
def client():
    with TestClient(app, base_url="https://api.test") as c:
        yield c


def register(client, username="sam", email=None, password=PASSWORD, **extra):
    body = {
        "username": username,
        "password": password,
        "acceptedPrivacyVersion": "2026-12",
        "isAtLeast16": True,
    }
    if email:
        body["email"] = email
    body.update(extra)
    r = client.post("/v1/auth/register", json=body)
    assert r.status_code == 201, r.text
    return r.json()


def auth(tokens) -> dict:
    return {"Authorization": f"Bearer {tokens['accessToken']}"}


def link_from_outbox(path: str) -> str:
    for m in reversed(mailer.OUTBOX):
        found = re.search(r"https://api\.test(" + re.escape(path) + r"\?token=[\w-]+)", m.body)
        if found:
            return found.group(1)
    raise AssertionError("geen link in outbox")


def token_of(link: str) -> str:
    return link.split("token=", 1)[1]


def befriend(client, a, b):
    """a stuurt b een verzoek, b accepteert."""
    r = client.post("/v1/friends/requests", json={"username": b["user"]["username"]}, headers=auth(a))
    assert r.status_code == 201, r.text
    r = client.post(f"/v1/friends/requests/{r.json()['id']}/accept", headers=auth(b))
    assert r.status_code == 200, r.text
