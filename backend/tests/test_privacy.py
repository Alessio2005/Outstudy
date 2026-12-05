from datetime import date

from sqlalchemy import func, select, text

from focusblok_api import apple
from focusblok_api.db import get_sessionmaker
from focusblok_api.models import AuditEvent, Base, Report

from .conftest import PASSWORD, auth, befriend, register


def count(table) -> int:
    with get_sessionmaker()() as s:
        return s.scalar(select(func.count()).select_from(table))


def test_delete_account_wipes_all_data(client):
    a, b = register(client, "anna", "anna@example.nl"), register(client, "bram")
    befriend(client, a, b)
    client.patch("/v1/me", json={"sharing": {"focusMinutes": True}}, headers=auth(a))
    client.put(
        "/v1/me/stats",
        json={
            "timeZone": "Europe/Amsterdam",
            "days": [{"date": date.today().isoformat(), "focusMinutes": 30}],
            "totalFocusMinutes": 30,
        },
        headers=auth(a),
    )
    client.post("/v1/me/invite", headers=auth(a))
    client.post("/v1/blocks", json={"userId": b["user"]["id"]}, headers=auth(a))
    client.post("/v1/reports", json={"userId": b["user"]["id"], "reason": "other"}, headers=auth(a))
    client.post("/v1/reports", json={"userId": a["user"]["id"], "reason": "other"}, headers=auth(b))

    assert client.request("DELETE", "/v1/me", json={"password": "fout"}, headers=auth(a)).status_code == 401
    assert client.request("DELETE", "/v1/me", json={}, headers=auth(a)).status_code == 401
    r = client.request("DELETE", "/v1/me", json={"password": PASSWORD}, headers=auth(a))
    assert r.status_code == 204

    with get_sessionmaker()() as s:
        uid = a["user"]["id"]
        for t in Base.metadata.sorted_tables:
            for col in t.columns:
                if col.foreign_keys and any(fk.column.table.name == "users" for fk in col.foreign_keys):
                    n = s.scalar(select(func.count()).select_from(t).where(col == uid))
                    assert n == 0, f"{t.name}.{col.name} bevat nog data"
        assert s.scalar(select(func.count()).select_from(text("users")).where(text("username = 'anna'"))) == 0
        # Melding die anna deed blijft geanonimiseerd bestaan; melding over anna is weg.
        reports = list(s.scalars(select(Report)))
        assert len(reports) == 1 and reports[0].reporter_id is None
        # Auditlog bevat geen sporen meer die naar anna te herleiden zijn.
        from focusblok_api.audit import subject_for

        assert (
            s.scalar(
                select(func.count())
                .select_from(AuditEvent)
                .where(AuditEvent.subject == subject_for(a["user"]["id"]))
            )
            == 0
        )
    assert client.get("/v1/me", headers=auth(a)).status_code == 401
    assert client.post("/v1/auth/login", json={"username": "anna", "password": PASSWORD}).status_code == 401
    assert client.get("/v1/friends", headers=auth(b)).json()["friends"] == []


def test_export_contains_own_data_only(client):
    a, b = register(client, "anna", "anna@example.nl"), register(client, "bram")
    befriend(client, a, b)
    exp = client.get("/v1/me/export", headers=auth(a)).json()
    assert exp["account"]["username"] == "anna" and exp["account"]["pendingEmail"] == "anna@example.nl"
    assert exp["friends"][0]["username"] == "bram"
    flat = str(exp)
    assert PASSWORD not in flat and "argon2" not in flat and a["refreshToken"] not in flat


def test_audit_log_has_no_pii(client):
    register(client, "anna", "anna@example.nl")
    client.post("/v1/auth/login", json={"username": "anna", "password": "fout-wachtwoord"})
    with get_sessionmaker()() as s:
        rows = list(s.scalars(select(AuditEvent)))
    assert rows
    blob = " ".join(f"{r.event} {r.meta} {r.subject!r}" for r in rows)
    for pii in ("anna", "example.nl", a_password := PASSWORD):
        assert pii not in blob, a_password


def test_logs_contain_no_secrets(client, caplog):
    caplog.set_level("DEBUG")
    t = register(client, "anna", "anna@example.nl")
    client.post("/v1/auth/login", json={"username": "anna", "password": PASSWORD})
    client.get("/account/reset?token=supergeheimtoken1234567890")
    text_ = caplog.text
    for secret in (PASSWORD, t["accessToken"], t["refreshToken"], "anna@example.nl", "supergeheimtoken"):
        assert secret not in text_


def test_sign_in_with_apple_and_delete_revokes(client, monkeypatch):
    from focusblok_api.config import get_settings

    monkeypatch.setattr(get_settings(), "apple_client_id", "nl.focusapp.focus")
    monkeypatch.setattr(apple, "verify_identity_token", lambda token, nonce: "apple-sub-123")
    revoked = []
    monkeypatch.setattr(apple, "revoke_with_authorization_code", lambda code: revoked.append(code))
    body = {"identityToken": "x" * 40, "nonce": "n" * 32}
    r = client.post("/v1/auth/apple", json=body)
    assert r.status_code == 409 and r.json()["error"]["code"] == "username_required"
    r = client.post(
        "/v1/auth/apple",
        json=body | {"username": "appel", "isAtLeast16": True, "acceptedPrivacyVersion": "2026-12"},
    )
    assert r.status_code == 201
    t = r.json()
    assert t["user"]["appleLinked"] and not t["user"]["hasPassword"]
    assert client.post("/v1/auth/apple", json=body).status_code == 200
    assert client.request("DELETE", "/v1/me", json={}, headers=auth(t)).status_code == 400
    assert (
        client.request(
            "DELETE", "/v1/me", json={"appleAuthorizationCode": "c" * 20}, headers=auth(t)
        ).status_code
        == 204
    )
    assert revoked == ["c" * 20]


def test_apple_disabled_by_default(client):
    r = client.post("/v1/auth/apple", json={"identityToken": "x" * 40, "nonce": "n" * 32})
    assert r.status_code == 404


def test_apple_token_verification_rejects_bad_tokens(monkeypatch):
    import hashlib
    import time

    import jwt
    import pytest
    from cryptography.hazmat.primitives.asymmetric import rsa

    from focusblok_api.config import get_settings
    from focusblok_api.errors import ApiError

    key = rsa.generate_private_key(public_exponent=65537, key_size=2048)
    monkeypatch.setattr(get_settings(), "apple_client_id", "nl.focusapp.focus")

    class FakeJwks:
        def get_signing_key_from_jwt(self, _):
            return type("K", (), {"key": key.public_key()})()

    monkeypatch.setattr(apple, "_jwks", lambda: FakeJwks())
    nonce = "raw-nonce-value-1234"
    good = {
        "iss": apple.APPLE_ISSUER,
        "aud": "nl.focusapp.focus",
        "sub": "s1",
        "iat": int(time.time()),
        "exp": int(time.time()) + 600,
        "nonce": hashlib.sha256(nonce.encode()).hexdigest(),
    }

    def tok(**over):
        return jwt.encode(good | over, key, algorithm="RS256")

    assert apple.verify_identity_token(tok(), nonce) == "s1"
    for bad in (
        tok(aud="other.app"),
        tok(iss="https://evil"),
        tok(exp=int(time.time()) - 10),
        tok(nonce="x"),
    ):
        with pytest.raises(ApiError):
            apple.verify_identity_token(bad, nonce)
    with pytest.raises(ApiError):
        apple.verify_identity_token(tok(), "andere-nonce-123456")
    other = rsa.generate_private_key(public_exponent=65537, key_size=2048)
    with pytest.raises(ApiError):
        apple.verify_identity_token(jwt.encode(good, other, algorithm="RS256"), nonce)
