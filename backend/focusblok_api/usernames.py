"""Gebruikersnamen: vorm, gereserveerde namen en een filter tegen aanstootgevende namen (Apple 1.2)."""

import re
from functools import lru_cache
from importlib import resources

USERNAME_RE = re.compile(r"^[a-z0-9](?:[a-z0-9_.]{1,18})[a-z0-9_]$")

RESERVED = {
    "admin", "administrator", "root", "system", "support", "help", "moderator", "mod", "staff",
    "focusblok", "focus", "official", "apple", "privacy", "security", "null", "undefined", "me",
    "anonymous", "deleted", "team", "info", "noreply", "api", "www",
}  # fmt: skip

_LEET = str.maketrans(
    {"0": "o", "1": "i", "3": "e", "4": "a", "5": "s", "7": "t", "8": "b", "9": "g", "$": "s"}
)


@lru_cache
def _blocklist() -> tuple[frozenset[str], tuple[str, ...]]:
    text = resources.files("focusblok_api.data").joinpath("blocked_words.txt").read_text("utf-8")
    exact: set[str] = set()
    contains: list[str] = []
    for line in text.splitlines():
        word = line.split("#", 1)[0].strip().lower()
        if not word:
            continue
        if word.startswith("="):
            exact.add(word[1:])
        else:
            contains.append(word)
    return frozenset(exact), tuple(contains)


def normalize(username: str) -> str:
    return username.strip().lower()


def _skeleton(username: str) -> str:
    s = username.translate(_LEET).replace("_", "").replace(".", "")
    return re.sub(r"(.)\1+", r"\1", s)  # "kkkut" -> "kut"


def username_problem(username: str) -> tuple[str, str] | None:
    """(code, melding) als de naam niet mag, anders None."""
    if not USERNAME_RE.fullmatch(username) or ".." in username:
        return (
            "validation_failed",
            "Gebruik 3 tot 20 tekens: kleine letters, cijfers, _ en punt (niet aan het begin of eind).",
        )
    if username in RESERVED or username.replace("_", "").replace(".", "") in RESERVED:
        return "username_not_allowed", "Deze gebruikersnaam is niet beschikbaar."
    exact, contains = _blocklist()
    skel = _skeleton(username)
    plain = username.replace("_", "").replace(".", "")
    if skel in exact or plain in exact or any(w in skel or w in plain for w in contains):
        return "username_not_allowed", "Deze gebruikersnaam is niet toegestaan. Kies een andere."
    return None
