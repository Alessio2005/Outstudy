from .conftest import auth, register


def test_security_headers(client):
    r = client.get("/healthz")
    assert r.json() == {"status": "ok"}
    h = r.headers
    assert h["strict-transport-security"].startswith("max-age=63072000")
    assert h["x-content-type-options"] == "nosniff"
    assert h["cache-control"] == "no-store"
    assert h["content-security-policy"].startswith("default-src 'none'")
    assert "server" not in {k.lower() for k in h if h[k].lower().startswith("uvicorn")}
    assert "access-control-allow-origin" not in h  # geen CORS nodig voor de native app


def test_html_pages_have_strict_csp(client):
    h = client.get("/account/verify?token=abc").headers
    assert "script-src" not in h["content-security-policy"]
    assert "form-action 'self'" in h["content-security-policy"]


def test_body_limit(client):
    r = client.post(
        "/v1/auth/login", content=b"{" + b" " * 20000 + b"}", headers={"content-type": "application/json"}
    )
    assert r.status_code == 413


def test_error_shape_and_404(client):
    r = client.get("/v1/bestaatniet")
    assert r.status_code == 404 and r.json() == {"error": {"code": "not_found", "message": "Niet gevonden."}}
    r = client.post("/v1/auth/login", json={"password": "x"})
    assert r.status_code == 400 and r.json()["error"]["code"] == "validation_failed"


def test_https_required_behind_proxy(client, monkeypatch):
    from focusblok_api.config import get_settings

    t = register(client)
    monkeypatch.setattr(get_settings(), "require_https", True)
    assert client.get("/v1/me", headers=auth(t)).status_code == 400
    assert client.get("/v1/me", headers=auth(t) | {"X-Forwarded-Proto": "https"}).status_code == 200


def test_production_config_refuses_insecure_defaults(monkeypatch):
    import pytest

    from focusblok_api.config import Settings

    with pytest.raises(RuntimeError):
        Settings(environment="production").validate_for_production()
    ok = Settings(
        environment="production",
        database_url="postgresql+psycopg://u:sterk@db/focusblok",
        audit_key="k" * 40,
        public_base_url="https://api.focusblok.nl",
        trust_proxy=True,
        require_https=True,
        mail_backend="smtp",
        moderation_email="moderatie@example.nl",
    )
    ok.validate_for_production()
