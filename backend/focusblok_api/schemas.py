"""Request- en responsemodellen. JSON-sleutels in camelCase; onbekende velden worden geweigerd."""

import uuid
from datetime import date, datetime
from typing import Annotated, Literal

from pydantic import BaseModel, ConfigDict, Field, StringConstraints, field_validator, model_validator
from pydantic.alias_generators import to_camel

Username = Annotated[
    str, StringConstraints(strip_whitespace=True, to_lower=True, min_length=3, max_length=20)
]
Password = Annotated[str, StringConstraints(min_length=1, max_length=128)]
Email = Annotated[str, StringConstraints(strip_whitespace=True, min_length=3, max_length=254)]
Token = Annotated[str, StringConstraints(min_length=16, max_length=200)]


class In(BaseModel):
    model_config = ConfigDict(alias_generator=to_camel, populate_by_name=True, extra="forbid")


class Out(BaseModel):
    model_config = ConfigDict(alias_generator=to_camel, populate_by_name=True, serialize_by_alias=True)


# ---------- account ----------


class SharingSettings(Out):
    focus_minutes: bool = False
    xp: bool = False
    streak: bool = False


class Me(Out):
    id: uuid.UUID
    username: str
    email: str | None = Field(description="Geverifieerd e-mailadres")
    pending_email: str | None = Field(description="Nieuw adres dat nog bevestigd moet worden")
    email_verified: bool
    has_password: bool
    apple_linked: bool
    created_at: datetime
    time_zone: str
    sharing: SharingSettings


class AuthResponse(Out):
    access_token: str
    refresh_token: str
    token_type: Literal["Bearer"] = "Bearer"  # noqa: S105
    expires_in: int
    user: Me


class RegisterIn(In):
    username: Username
    password: Password
    email: Email | None = None
    accepted_privacy_version: Annotated[str, StringConstraints(min_length=1, max_length=20)]
    is_at_least_16: bool = Field(description="Moet true zijn (AVG art. 8, Nederland: 16 jaar)")


class LoginIn(In):
    email: Email | None = Field(default=None, description="E-mailadres of gebruikersnaam")
    username: Username | None = None
    password: Password

    @model_validator(mode="after")
    def _one(self) -> "LoginIn":
        if not self.email and not self.username:
            raise ValueError("Vul je e-mailadres of gebruikersnaam in.")
        return self


class AppleIn(In):
    identity_token: Annotated[str, StringConstraints(min_length=20, max_length=4096)]
    nonce: Annotated[str, StringConstraints(min_length=16, max_length=128)]
    username: Username | None = Field(default=None, description="Alleen nodig bij de eerste keer")
    accepted_privacy_version: Annotated[str, StringConstraints(max_length=20)] | None = None
    is_at_least_16: bool | None = None


class RefreshIn(In):
    refresh_token: Token


class LogoutIn(In):
    refresh_token: Token | None = None


class ForgotIn(In):
    email: Email


class ChangePasswordIn(In):
    current_password: Password
    new_password: Password


class SharingPatch(In):
    focus_minutes: bool | None = None
    xp: bool | None = None
    streak: bool | None = None


class MePatch(In):
    username: Username | None = None
    email: Email | None = None
    sharing: SharingPatch | None = None


class DeleteMeIn(In):
    password: Password | None = None
    apple_authorization_code: Annotated[str, StringConstraints(min_length=10, max_length=1024)] | None = None


# ---------- statistieken ----------


class DayIn(In):
    date: date
    focus_minutes: int = Field(ge=0, le=1440)


class StatsIn(In):
    time_zone: Annotated[str, StringConstraints(min_length=1, max_length=64)]
    days: list[DayIn] | None = Field(default=None, max_length=62)
    total_focus_minutes: int | None = Field(default=None, ge=0, le=10_000_000)
    xp: int | None = Field(default=None, ge=0, le=10_000_000)
    streak: int | None = Field(default=None, ge=0, le=10_000)

    @field_validator("days")
    @classmethod
    def _unique_days(cls, v: list[DayIn] | None) -> list[DayIn] | None:
        if v is not None and len({d.date for d in v}) != len(v):
            raise ValueError("Elke datum mag maar één keer voorkomen.")
        return v


# ---------- sociaal ----------


class PublicUser(Out):
    id: uuid.UUID
    username: str


class Friend(Out):
    user: PublicUser
    since: datetime


class FriendList(Out):
    friends: list[Friend]


class FriendRequestOut(Out):
    id: uuid.UUID
    from_: PublicUser = Field(alias="from")
    to: PublicUser
    created_at: datetime


class FriendRequests(Out):
    incoming: list[FriendRequestOut]
    outgoing: list[FriendRequestOut]


class FriendRequestIn(In):
    username: Username | None = None
    invite_code: (
        Annotated[str, StringConstraints(strip_whitespace=True, min_length=8, max_length=12)] | None
    ) = None

    @model_validator(mode="after")
    def _exactly_one(self) -> "FriendRequestIn":
        if (self.username is None) == (self.invite_code is None):
            raise ValueError("Geef een gebruikersnaam of een uitnodigingscode.")
        return self


class InviteOut(Out):
    code: str
    url: str
    expires_at: datetime


class BlockIn(In):
    user_id: uuid.UUID


class BlockList(Out):
    blocked: list[PublicUser]


class ReportIn(In):
    user_id: uuid.UUID
    reason: Literal["username", "cheating", "harassment", "other"]
    details: Annotated[str, StringConstraints(strip_whitespace=True, max_length=500)] | None = None


class Accepted(Out):
    status: Literal["accepted"] = "accepted"


# ---------- leaderboard ----------


class LeaderboardEntry(Out):
    rank: int
    user: PublicUser
    value: int
    is_me: bool


class Leaderboard(Out):
    period: Literal["week", "month", "all"]
    metric: Literal["focusMinutes", "xp", "streak"]
    starts_on: date | None
    entries: list[LeaderboardEntry]
    updated_at: datetime


class ErrorBody(Out):
    code: str
    message: str
    field: str | None = None


class ErrorResponse(Out):
    error: ErrorBody
