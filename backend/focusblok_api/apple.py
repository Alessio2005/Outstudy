"""Sign in with Apple: identity token verifiëren en tokens intrekken bij accountverwijdering (TN3194).

Gebruikt PyJWT met Apple's publieke JWKS; geen eigen crypto.
"""

import hashlib
import hmac
import time
from functools import lru_cache

import httpx
import jwt

from .config import get_settings
from .errors import ApiError

APPLE_ISSUER = "https://appleid.apple.com"
APPLE_KEYS_URL = "https://appleid.apple.com/auth/keys"


@lru_cache
def _jwks() -> jwt.PyJWKClient:
    return jwt.PyJWKClient(APPLE_KEYS_URL, cache_keys=True, lifespan=3600, timeout=10)


def _disabled() -> ApiError:
    return ApiError(404, "not_found", "Inloggen met Apple is niet beschikbaar.")


def verify_identity_token(identity_token: str, raw_nonce: str) -> str:
    """Geeft de stabiele Apple user-ID ('sub') terug. De app stuurt sha256(nonce) mee naar Apple."""
    s = get_settings()
    if not s.apple_enabled:
        raise _disabled()
    invalid = ApiError(401, "invalid_credentials", "Inloggen met Apple is mislukt. Probeer het opnieuw.")
    try:
        key = _jwks().get_signing_key_from_jwt(identity_token).key
        claims = jwt.decode(
            identity_token,
            key=key,
            algorithms=["RS256"],
            audience=s.apple_client_id,
            issuer=APPLE_ISSUER,
            options={"require": ["exp", "iat", "sub", "aud", "iss", "nonce"]},
        )
    except jwt.PyJWTError:
        raise invalid from None
    expected = hashlib.sha256(raw_nonce.encode()).hexdigest()
    if not hmac.compare_digest(str(claims.get("nonce", "")), expected):
        raise invalid
    return str(claims["sub"])


def _client_secret() -> str:
    s = get_settings()
    if not (s.apple_team_id and s.apple_key_id and s.apple_private_key):
        raise _disabled()
    now = int(time.time())
    return jwt.encode(
        {"iss": s.apple_team_id, "iat": now, "exp": now + 300, "aud": APPLE_ISSUER, "sub": s.apple_client_id},
        s.apple_private_key.get_secret_value(),
        algorithm="ES256",
        headers={"kid": s.apple_key_id},
    )


def revoke_with_authorization_code(code: str) -> None:
    """Wissel een verse authorization code in en trek het resulterende token in (vereist bij verwijderen)."""
    s = get_settings()
    secret = _client_secret()
    fail = ApiError(502, "apple_unavailable", "Apple is nu niet bereikbaar. Probeer het zo opnieuw.")
    try:
        with httpx.Client(timeout=10) as client:
            r = client.post(
                f"{APPLE_ISSUER}/auth/token",
                data={
                    "client_id": s.apple_client_id,
                    "client_secret": secret,
                    "code": code,
                    "grant_type": "authorization_code",
                },
            )
            if r.status_code == 400:
                raise ApiError(400, "invalid_code", "Bevestig opnieuw met Apple.", "appleAuthorizationCode")
            r.raise_for_status()
            token = r.json().get("refresh_token") or r.json().get("access_token")
            hint = "refresh_token" if r.json().get("refresh_token") else "access_token"
            rv = client.post(
                f"{APPLE_ISSUER}/auth/revoke",
                data={
                    "client_id": s.apple_client_id,
                    "client_secret": secret,
                    "token": token,
                    "token_type_hint": hint,
                },
            )
            rv.raise_for_status()
    except httpx.HTTPError:
        raise fail from None
