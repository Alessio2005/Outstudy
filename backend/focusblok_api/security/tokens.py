"""Willekeurige tokens (secrets-module, CSPRNG) en hun opslag als SHA-256.

Tokens hebben 256 bits entropie, dus een snelle hash is voldoende (geen wachtwoord-hash nodig).
Opzoeken gebeurt op de hash; de database bevat nooit een bruikbaar token.
"""

import hashlib
import hmac
import secrets

from ..config import get_settings

INVITE_ALPHABET = "23456789ABCDEFGHJKMNPQRSTUVWXYZ"


def new_token() -> str:
    return secrets.token_urlsafe(32)


def token_hash(token: str) -> bytes:
    return hashlib.sha256(token.encode("utf-8")).digest()


def new_invite_code() -> str:
    return "".join(secrets.choice(INVITE_ALPHABET) for _ in range(8))


def normalize_invite_code(code: str) -> str:
    return code.replace("-", "").replace(" ", "").upper()


def keyed_hash(value: str) -> bytes:
    """HMAC met de audit-sleutel: voor pseudonieme ID's en rate-limit-sleutels."""
    key = get_settings().audit_key.get_secret_value().encode()
    return hmac.new(key, value.encode("utf-8"), hashlib.sha256).digest()
