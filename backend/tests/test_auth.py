from datetime import timedelta

from sqlalchemy import select, text, update

from focusblok_api import mailer
from focusblok_api.db import get_sessionmaker
from focusblok_api.models import AuthSession, RefreshToken, User

from .conftest import PASSWORD, auth, link_from_outbox, register, token_of


def db():
    return get_sessionmaker()()


def test_register_returns_tokens_and_me(client):
    t = register(client, "Sam_Studeert")
    assert t["tokenType"] == "Bearer" and t["expiresIn"] == 900
    assert t["user"]["username"] == "sam_studeert"
    assert t["user"]["sharing"] == {"focusMinutes": False, "xp": False, "streak": False}
    r = client.get("/v1/me", headers=auth(t))
    assert r.status_code == 200 and r.json()["username"] == "sam_studeert"


def test_password_stored_as_argon2id_with_owasp_params(client):
    register(client)
    with db() as s:
        h = s.scalar(select(User.password_hash))
    assert h.startswith("$argon2id$v=19$m=19456,t=2,p=1$")
    assert PASSWORD not in h
    # Geen tokens in leesbare vorm in de database.
    with db() as s:
        assert all(len(x) == 32 for x in s.scalars(select(RefreshToken.token_hash)))


def test_unique_salt_per_user(client):
    register(client, "aaa")
    register(client, "bbb")
    with db() as s:
        hashes = list(s.scalars(select(User.password_hash)))
    assert hashes[0] != hashes[1]


def test_register_requires_age_16(client):
    r = client.post(
        "/v1/auth/register",
        json={
            "username": "jong",
            "password": PASSWORD,
            "acceptedPrivacyVersion": "2026-12",
            "isAtLeast16": False,
        },
    )
    assert r.status_code == 400 and r.json()["error"]["code"] == "age_requirement"


def test_register_rejects_unknown_fields(client):
    r = client.post(
        "/v1/auth/register",
        json={
            "username": "sam",
            "password": PASSWORD,
            "acceptedPrivacyVersion": "x",
            "isAtLeast16": True,
            "admin": True,
        },
    )
    assert r.status_code == 400 and r.json()["error"]["code"] == "validation_failed"


def test_weak_passwords_rejected(client):
    for pw, field in [
        ("kort", "password"),
        ("password1234", "password"),
        ("aaaaaaaaaaaaaa", "password"),
        ("sam_is_mijn_naam", "password"),
    ]:
        r = client.post(
            "/v1/auth/register",
            json={"username": "sam", "password": pw, "acceptedPrivacyVersion": "x", "isAtLeast16": True},
        )
        assert r.status_code == 400, pw
        assert r.json()["error"]["field"] == field


def test_username_rules_and_filter(client):
    bad = {
        "ab": 400,
        "-sam": 400,
        "sam..x": 400,
        "admin": 422,
        "kanker123": 422,
        "f_u_c_k": 422,
        "k4nker": 422,
    }
    for name, status in bad.items():
        r = client.post(
            "/v1/auth/register",
            json={"username": name, "password": PASSWORD, "acceptedPrivacyVersion": "x", "isAtLeast16": True},
        )
        assert r.status_code == status, (name, r.text)
    # Gewone woorden met een verboden deelwoord in het midden blijven mogen.
    register(client, "analyse_student")
    register(client, "document.nl")


def test_username_taken(client):
    register(client, "sam")
    r = client.post(
        "/v1/auth/register",
        json={"username": "SAM", "password": PASSWORD, "acceptedPrivacyVersion": "x", "isAtLeast16": True},
    )
    assert r.status_code == 409 and r.json()["error"]["code"] == "username_taken"


def test_login_with_username_and_wrong_password_same_error(client):
    register(client, "sam", "sam@example.nl")
    ok = client.post("/v1/auth/login", json={"username": "sam", "password": PASSWORD})
    assert ok.status_code == 200
    wrong = client.post("/v1/auth/login", json={"username": "sam", "password": "fout-wachtwoord-123"})
    unknown = client.post(
        "/v1/auth/login", json={"username": "bestaatniet", "password": "fout-wachtwoord-123"}
    )
    unknown_mail = client.post("/v1/auth/login", json={"email": "niemand@example.nl", "password": "x" * 12})
    for r in (wrong, unknown, unknown_mail):
        assert r.status_code == 401
        assert r.json() == wrong.json()


def test_login_with_pending_and_verified_email(client):
    register(client, "sam", "Sam@Example.nl")
    r = client.post("/v1/auth/login", json={"email": "sam@example.nl", "password": PASSWORD})
    assert r.status_code == 200
    client.post(
        link_from_outbox("/account/verify").split("?")[0],
        data={"token": token_of(link_from_outbox("/account/verify"))},
    )
    r = client.post("/v1/auth/login", json={"email": "SAM@example.nl", "password": PASSWORD})
    assert r.status_code == 200 and r.json()["user"]["emailVerified"] is True


def test_email_verification_flow(client):
    t = register(client, "sam", "sam@example.nl")
    assert t["user"]["email"] is None and t["user"]["pendingEmail"] == "sam@example.nl"
    link = link_from_outbox("/account/verify")
    # GET voert niets uit (mailscanners), alleen POST.
    assert client.get(link).status_code == 200
    assert client.get("/v1/me", headers=auth(t)).json()["emailVerified"] is False
    r = client.post("/account/verify", data={"token": token_of(link)})
    assert r.status_code == 200
    me = client.get("/v1/me", headers=auth(t)).json()
    assert me["email"] == "sam@example.nl" and me["emailVerified"] and me["pendingEmail"] is None
    # Eenmalig.
    assert client.post("/account/verify", data={"token": token_of(link)}).status_code == 400


def test_register_with_taken_email_does_not_enumerate(client):
    t = register(client, "sam", "sam@example.nl")
    client.post("/account/verify", data={"token": token_of(link_from_outbox("/account/verify"))})
    mailer.OUTBOX.clear()
    r = client.post(
        "/v1/auth/register",
        json={
            "username": "indringer",
            "password": PASSWORD,
            "email": "sam@example.nl",
            "acceptedPrivacyVersion": "x",
            "isAtLeast16": True,
        },
    )
    assert r.status_code == 201  # zelfde antwoord als bij een vrij adres
    assert r.json()["user"]["email"] is None
    # De echte eigenaar krijgt een waarschuwing, geen verificatielink.
    assert len(mailer.OUTBOX) == 1 and "/account/verify" not in mailer.OUTBOX[0].body
    # De indringer kan niet inloggen op sam's adres.
    r = client.post("/v1/auth/login", json={"email": "sam@example.nl", "password": PASSWORD})
    assert r.json()["user"]["username"] == "sam"
    assert t


def test_refresh_rotates_and_reuse_revokes_session(client):
    t = register(client)
    r1 = client.post("/v1/auth/refresh", json={"refreshToken": t["refreshToken"]})
    assert r1.status_code == 200
    new = r1.json()
    assert new["refreshToken"] != t["refreshToken"] and new["accessToken"] != t["accessToken"]
    # Oud access token werkt niet meer.
    assert client.get("/v1/me", headers=auth(t)).status_code == 401
    # Hergebruik van het oude refresh token trekt de hele sessie in.
    r2 = client.post("/v1/auth/refresh", json={"refreshToken": t["refreshToken"]})
    assert r2.status_code == 401
    assert client.get("/v1/me", headers=auth(new)).status_code == 401
    assert client.post("/v1/auth/refresh", json={"refreshToken": new["refreshToken"]}).status_code == 401


def test_expired_access_token_gives_token_expired(client):
    t = register(client)
    with db() as s, s.begin():
        s.execute(
            update(AuthSession).values(access_expires_at=AuthSession.access_expires_at - timedelta(hours=1))
        )
    r = client.get("/v1/me", headers=auth(t))
    assert r.status_code == 401 and r.json()["error"]["code"] == "token_expired"
    assert client.post("/v1/auth/refresh", json={"refreshToken": t["refreshToken"]}).status_code == 200


def test_garbage_token(client):
    for h in (
        {},
        {"Authorization": "Bearer x"},
        {"Authorization": "Basic abcdefghijklmnopqrstuvwxyz"},
        {"Authorization": "Bearer " + "a" * 43},
    ):
        r = client.get("/v1/me", headers=h)
        assert r.status_code == 401 and r.json()["error"]["code"] == "unauthorized"


def test_logout_revokes_session_only(client):
    register(client)
    a = client.post("/v1/auth/login", json={"username": "sam", "password": PASSWORD}).json()
    b = client.post("/v1/auth/login", json={"username": "sam", "password": PASSWORD}).json()
    assert (
        client.post("/v1/auth/logout", json={"refreshToken": a["refreshToken"]}, headers=auth(a)).status_code
        == 204
    )
    assert client.get("/v1/me", headers=auth(a)).status_code == 401
    assert client.post("/v1/auth/refresh", json={"refreshToken": a["refreshToken"]}).status_code == 401
    assert client.get("/v1/me", headers=auth(b)).status_code == 200
    assert client.post("/v1/auth/logout-all", headers=auth(b)).status_code == 204
    assert client.get("/v1/me", headers=auth(b)).status_code == 401


def test_change_password_revokes_other_sessions(client):
    other = register(client, "sam", "sam@example.nl")
    me = client.post("/v1/auth/login", json={"username": "sam", "password": PASSWORD}).json()
    bad = client.post(
        "/v1/me/password",
        json={"currentPassword": "verkeerd-wachtwoord", "newPassword": "nieuw-lang-wachtwoord"},
        headers=auth(me),
    )
    assert bad.status_code == 401
    r = client.post(
        "/v1/me/password",
        json={"currentPassword": PASSWORD, "newPassword": "nieuw-lang-wachtwoord"},
        headers=auth(me),
    )
    assert r.status_code == 200
    assert client.get("/v1/me", headers=auth(other)).status_code == 401
    assert client.get("/v1/me", headers=auth(me)).status_code == 401  # ook dit apparaat krijgt nieuwe tokens
    assert client.get("/v1/me", headers=auth(r.json())).status_code == 200
    assert (
        client.post(
            "/v1/auth/login", json={"username": "sam", "password": "nieuw-lang-wachtwoord"}
        ).status_code
        == 200
    )


def test_password_reset_flow_and_no_enumeration(client):
    t = register(client, "sam", "sam@example.nl")
    client.post("/account/verify", data={"token": token_of(link_from_outbox("/account/verify"))})
    mailer.OUTBOX.clear()
    unknown = client.post("/v1/auth/password-reset", json={"email": "niemand@example.nl"})
    assert unknown.status_code == 202 and not mailer.OUTBOX
    known = client.post("/v1/auth/password-reset", json={"email": "sam@example.nl"})
    assert known.status_code == 202 and known.json() == unknown.json()
    link = link_from_outbox("/account/reset")
    tok = token_of(link)
    assert client.get(link).status_code == 200
    mismatch = client.post(
        "/account/reset", data={"token": tok, "password": "nieuw-lang-wachtwoord", "confirm": "anders"}
    )
    assert mismatch.status_code == 400
    ok = client.post(
        "/account/reset",
        data={"token": tok, "password": "nieuw-lang-wachtwoord", "confirm": "nieuw-lang-wachtwoord"},
    )
    assert ok.status_code == 200
    assert client.get("/v1/me", headers=auth(t)).status_code == 401  # alle sessies ingetrokken
    assert (
        client.post(
            "/account/reset",
            data={"token": tok, "password": "nog-een-ander-ww", "confirm": "nog-een-ander-ww"},
        ).status_code
        == 400
    )
    assert (
        client.post(
            "/v1/auth/login", json={"username": "sam", "password": "nieuw-lang-wachtwoord"}
        ).status_code
        == 200
    )


def test_reset_not_sent_to_unverified_email(client):
    register(client, "sam", "sam@example.nl")
    mailer.OUTBOX.clear()
    client.post("/v1/auth/password-reset", json={"email": "sam@example.nl"})
    assert not mailer.OUTBOX


def test_login_rate_limit_per_identifier(client):
    register(client)
    codes = [
        client.post("/v1/auth/login", json={"username": "sam", "password": "fout-wachtwoord-x"}).status_code
        for _ in range(11)
    ]
    assert codes[:10] == [401] * 10 and codes[10] == 429
    r = client.post("/v1/auth/login", json={"username": "sam", "password": PASSWORD})
    assert r.status_code == 429 and int(r.headers["Retry-After"]) > 0
    # Ook voor niet-bestaande accounts (geen verschil zichtbaar).
    codes = [
        client.post("/v1/auth/login", json={"username": "spook", "password": "fout-wachtwoord-x"}).status_code
        for _ in range(11)
    ]
    assert codes[10] == 429


def test_banned_user_cannot_login(client):
    t = register(client)
    with db() as s, s.begin():
        s.execute(text("update users set banned_at = now()"))
    assert client.get("/v1/me", headers=auth(t)).status_code == 401
    assert client.post("/v1/auth/login", json={"username": "sam", "password": PASSWORD}).status_code == 401


def test_rehash_on_login_when_pepper_added(client, monkeypatch):
    from pydantic import SecretStr

    from focusblok_api.config import get_settings

    register(client)
    monkeypatch.setattr(get_settings(), "password_pepper", SecretStr("p" * 40))
    assert client.post("/v1/auth/login", json={"username": "sam", "password": PASSWORD}).status_code == 200
    with db() as s:
        assert s.scalar(select(User.password_peppered)) is True
    assert client.post("/v1/auth/login", json={"username": "sam", "password": PASSWORD}).status_code == 200
    assert (
        client.post("/v1/auth/login", json={"username": "sam", "password": PASSWORD + "x"}).status_code == 401
    )
