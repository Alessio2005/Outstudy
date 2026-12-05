"""Wachtwoorden: Argon2id via argon2-cffi (geen eigen crypto).

- Unieke salt per hash (16 bytes, door argon2-cffi gegenereerd en in de PHC-string opgeslagen).
- Parameters volgens OWASP Password Storage Cheat Sheet (minimaal m=19 MiB, t=2, p=1).
- Optionele pepper: HMAC-SHA256(pepper, wachtwoord) vóór Argon2id ("pre-hashing pepper"), pepper staat
  alleen in een secret, nooit in de database.
- Vergelijking gebeurt in argon2 zelf (constante tijd). Voor onbekende accounts verifiëren we tegen een
  dummy-hash zodat de responstijd niet verraadt of een account bestaat.
"""

import base64
import hashlib
import hmac
from functools import lru_cache
from importlib import resources

from argon2 import PasswordHasher
from argon2.exceptions import InvalidHashError, VerificationError, VerifyMismatchError

from ..config import get_settings


@lru_cache
def _hasher() -> PasswordHasher:
    s = get_settings()
    return PasswordHasher(
        time_cost=s.argon2_time_cost,
        memory_cost=s.argon2_memory_kib,
        parallelism=s.argon2_parallelism,
        hash_len=32,
        salt_len=16,
    )


def _prepare(password: str, peppered: bool) -> bytes:
    raw = password.encode("utf-8")
    if not peppered:
        return raw
    pepper = get_settings().password_pepper
    if pepper is None:
        raise RuntimeError("Wachtwoord is met pepper gehasht, maar FOCUSBLOK_PASSWORD_PEPPER ontbreekt")
    digest = hmac.new(pepper.get_secret_value().encode(), raw, hashlib.sha256).digest()
    # base64 zodat er geen NUL-bytes in de invoer van de hashfunctie komen.
    return base64.b64encode(digest)


def pepper_enabled() -> bool:
    return get_settings().password_pepper is not None


def hash_password(password: str) -> tuple[str, bool]:
    peppered = pepper_enabled()
    return _hasher().hash(_prepare(password, peppered)), peppered


@lru_cache
def _dummy_hash() -> str:
    return _hasher().hash(b"dummy-password-for-timing-equalisation")


def verify_password(stored_hash: str | None, peppered: bool, password: str) -> bool:
    if stored_hash is None:
        burn_time()
        return False
    try:
        return _hasher().verify(stored_hash, _prepare(password, peppered))
    except (VerifyMismatchError, VerificationError, InvalidHashError):
        return False


def burn_time() -> None:
    """Doe evenveel werk als een echte verificatie (tegen timing-enumeratie)."""
    try:
        _hasher().verify(_dummy_hash(), b"not-the-password")
    except VerifyMismatchError:
        pass


def needs_rehash(stored_hash: str, peppered: bool) -> bool:
    return _hasher().check_needs_rehash(stored_hash) or peppered != pepper_enabled()


@lru_cache
def _common_passwords() -> frozenset[str]:
    text = resources.files("focusblok_api.data").joinpath("common_passwords.txt").read_text("utf-8")
    return frozenset(line.strip() for line in text.splitlines() if line.strip())


def password_problem(password: str, username: str | None = None, email: str | None = None) -> str | None:
    """Geeft een Nederlandse foutmelding terug, of None als het wachtwoord acceptabel is (NIST 800-63B)."""
    s = get_settings()
    if len(password) < s.password_min_length:
        return f"Kies een wachtwoord van minimaal {s.password_min_length} tekens."
    if len(password) > 128:
        return "Een wachtwoord mag maximaal 128 tekens zijn."
    lowered = password.lower()
    if lowered in _common_passwords() or len(set(lowered)) < 4:
        return "Dit wachtwoord is te makkelijk te raden. Kies iets anders."
    if username and username.lower() in lowered:
        return "Je wachtwoord mag je gebruikersnaam niet bevatten."
    if email and lowered == email.lower():
        return "Je wachtwoord mag niet je e-mailadres zijn."
    return None
