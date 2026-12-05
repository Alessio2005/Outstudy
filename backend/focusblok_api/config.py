"""Instellingen, alleen uit omgevingsvariabelen (of een secret manager die ze zo aanlevert)."""

from functools import lru_cache
from typing import Literal

from pydantic import Field, SecretStr, field_validator
from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    model_config = SettingsConfigDict(env_prefix="FOCUSBLOK_", extra="ignore")

    environment: Literal["development", "test", "production"] = "development"
    database_url: SecretStr = SecretStr("postgresql+psycopg://focusblok:devpassword@localhost:5432/focusblok")

    # Publieke basis-URL, gebruikt in e-mails (verificatie, reset, uitnodigingen).
    public_base_url: str = "http://localhost:8000"

    # Geheimen. In productie verplicht (zie validate_for_production).
    # pepper: optionele extra sleutel voor wachtwoorden (HMAC vóór Argon2id), apart van de database bewaard.
    password_pepper: SecretStr | None = None
    # Sleutel voor pseudonieme ID's in de auditlog en voor het hashen van IP-adressen in rate limits.
    audit_key: SecretStr = SecretStr("dev-only-audit-key-change-me-0000000000")

    # Argon2id (OWASP Password Storage Cheat Sheet, minimaal 19 MiB, t=2, p=1).
    argon2_memory_kib: int = Field(default=19456, ge=19456)
    argon2_time_cost: int = Field(default=2, ge=2)
    argon2_parallelism: int = Field(default=1, ge=1)

    password_min_length: int = Field(default=12, ge=8)
    access_token_ttl_seconds: int = 900
    refresh_token_ttl_days: int = 30

    # Achter een reverse proxy (Caddy) die X-Real-IP zet. Alleen aanzetten als de app NIET direct bereikbaar is.
    trust_proxy: bool = False
    # Weiger verkeer dat niet via HTTPS binnenkwam (vereist trust_proxy, de proxy doet TLS).
    require_https: bool = False

    # E-mail
    mail_backend: Literal["memory", "file", "smtp"] = "memory"
    mail_from: str = "FocusBlok <noreply@localhost>"
    mail_dir: str = "dev-mail"
    smtp_host: str = ""
    smtp_port: int = 587
    smtp_username: str = ""
    smtp_password: SecretStr | None = None

    # Sign in with Apple (uit als apple_client_id leeg is).
    apple_client_id: str = ""  # bundle ID, bijv. nl.focusapp.focus
    apple_team_id: str = ""
    apple_key_id: str = ""
    apple_private_key: SecretStr | None = None  # inhoud van het .p8-bestand

    # Contactadres voor moderatie en privacy (Apple 1.2, AVG).
    contact_email: str = "privacy@example.invalid"
    # Mailbox die bij elke nieuwe melding een seintje krijgt (Apple 1.2: binnen 24 uur bekijken).
    moderation_email: str = ""
    # Demo-accounts voor App Review: worden nooit automatisch opgeruimd wegens inactiviteit.
    demo_usernames: list[str] = ["review_demo", "demo_lisa", "demo_noah"]

    @field_validator("public_base_url")
    @classmethod
    def _strip_slash(cls, v: str) -> str:
        return v.rstrip("/")

    def validate_for_production(self) -> None:
        if self.environment != "production":
            return
        problems = []
        if "dev-only" in self.audit_key.get_secret_value() or len(self.audit_key.get_secret_value()) < 32:
            problems.append("FOCUSBLOK_AUDIT_KEY moet een willekeurige geheime waarde van 32+ tekens zijn")
        if "devpassword" in self.database_url.get_secret_value():
            problems.append("FOCUSBLOK_DATABASE_URL gebruikt het ontwikkelwachtwoord")
        if not self.public_base_url.startswith("https://"):
            problems.append("FOCUSBLOK_PUBLIC_BASE_URL moet https:// zijn")
        if not self.require_https or not self.trust_proxy:
            problems.append("zet FOCUSBLOK_TRUST_PROXY en FOCUSBLOK_REQUIRE_HTTPS aan (TLS via Caddy)")
        if self.mail_backend != "smtp":
            problems.append("FOCUSBLOK_MAIL_BACKEND moet smtp zijn")
        if not self.moderation_email:
            problems.append("FOCUSBLOK_MODERATION_EMAIL ontbreekt (meldingen moeten bij een mens aankomen)")
        if self.password_pepper is not None and len(self.password_pepper.get_secret_value()) < 32:
            problems.append("FOCUSBLOK_PASSWORD_PEPPER moet 32+ tekens zijn")
        if problems:
            raise RuntimeError("Onveilige productieconfiguratie: " + "; ".join(problems))

    @property
    def apple_enabled(self) -> bool:
        return bool(self.apple_client_id)


@lru_cache
def get_settings() -> Settings:
    return Settings()
