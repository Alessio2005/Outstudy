import uuid

from fastapi import APIRouter, BackgroundTasks, Request, Response
from sqlalchemy import select
from sqlalchemy.exc import IntegrityError

from .. import apple, audit, ratelimit
from ..auth import DB, CurrentUser, current, revoke_sessions, rotate, start_session
from ..emailflow import normalize_email, start_reset, start_verification
from ..errors import ApiError, validation
from ..models import AuthSession, RefreshToken, User
from ..net import client_ip
from ..ratelimit import HOUR
from ..schemas import (
    Accepted,
    AppleIn,
    AuthResponse,
    ForgotIn,
    LoginIn,
    LogoutIn,
    RefreshIn,
    RegisterIn,
)
from ..security.passwords import (
    burn_time,
    hash_password,
    needs_rehash,
    password_problem,
    verify_password,
)
from ..security.tokens import token_hash
from ..usernames import username_problem

router = APIRouter(prefix="/v1/auth", tags=["auth"])

INVALID_LOGIN = ApiError(401, "invalid_credentials", "E-mailadres, gebruikersnaam of wachtwoord klopt niet.")


def check_username(username: str) -> None:
    problem = username_problem(username)
    if problem:
        code, message = problem
        if code == "validation_failed":
            raise validation(message, "username")
        raise ApiError(422, code, message, "username")


def require_age_and_privacy(is_16: bool | None, privacy: str | None) -> None:
    if is_16 is not True:
        raise ApiError(
            400,
            "age_requirement",
            "Je moet 16 jaar of ouder zijn voor een account. De app werkt zonder account gewoon.",
            "isAtLeast16",
        )
    if not privacy:
        raise validation("Accepteer de privacyverklaring.", "acceptedPrivacyVersion")


@router.post("/register", status_code=201, response_model=AuthResponse)
def register(body: RegisterIn, request: Request, db: DB, bg: BackgroundTasks) -> AuthResponse:
    ratelimit.hit("register-ip", client_ip(request), 10, HOUR)
    require_age_and_privacy(body.is_at_least_16, body.accepted_privacy_version)
    check_username(body.username)
    email = normalize_email(body.email) if body.email else None
    if problem := password_problem(body.password, body.username, email):
        raise validation(problem, "password")
    if db.scalar(select(User.id).where(User.username == body.username)):
        raise ApiError(409, "username_taken", "Deze gebruikersnaam is al bezet.", "username")
    pw_hash, peppered = hash_password(body.password)
    user = User(
        id=uuid.uuid4(),
        username=body.username,
        password_hash=pw_hash,
        password_peppered=peppered,
        accepted_privacy_version=body.accepted_privacy_version,
    )
    db.add(user)
    try:
        db.flush()
    except IntegrityError:
        raise ApiError(409, "username_taken", "Deze gebruikersnaam is al bezet.", "username") from None
    if email:
        # Zelfde antwoord, of het adres nu vrij is of niet (geen enumeratie): het wordt pas na verificatie
        # gekoppeld, en de eigenaar van een bestaand account krijgt een waarschuwing in plaats van een link.
        start_verification(db, user, email, bg)
    audit.record(db, "register", user.id, method="password")
    return start_session(db, user)


def _candidates(db, body: LoginIn) -> list[User]:
    ident = body.username or (body.email or "")
    if "@" in ident:
        try:
            email = normalize_email(ident)
        except ApiError:
            return []
        owner = db.scalar(select(User).where(User.email == email))
        if owner:
            return [owner]
        return list(
            db.scalars(select(User).where(User.pending_email == email, User.email.is_(None)).limit(3))
        )
    user = db.scalar(select(User).where(User.username == ident.strip().lower()))
    return [user] if user else []


@router.post("/login", response_model=AuthResponse, responses={401: {}, 429: {}})
def login(body: LoginIn, request: Request, db: DB) -> AuthResponse:
    ident = (body.username or body.email or "").strip().lower()
    ratelimit.hit("login-ip", client_ip(request), 30, HOUR)
    # Werkt als lockout per account, ook voor accounts die niet bestaan (dus geen enumeratie).
    ratelimit.hit("login-id", ident, 10, HOUR)
    users = _candidates(db, body)
    if not users:
        burn_time()
        audit.record(db, "login_failed")
        db.commit()
        raise INVALID_LOGIN
    for user in users:
        if user.password_hash and verify_password(user.password_hash, user.password_peppered, body.password):
            if user.banned_at is not None:
                break
            if needs_rehash(user.password_hash, user.password_peppered):
                user.password_hash, user.password_peppered = hash_password(body.password)
            return start_session(db, user)
        if not user.password_hash:
            burn_time()
    audit.record(db, "login_failed")
    db.commit()
    raise INVALID_LOGIN


@router.post("/apple", response_model=AuthResponse, responses={201: {"model": AuthResponse}})
def sign_in_with_apple(body: AppleIn, request: Request, response: Response, db: DB) -> AuthResponse:
    ratelimit.hit("login-ip", client_ip(request), 30, HOUR)
    sub = apple.verify_identity_token(body.identity_token, body.nonce)
    user = db.scalar(select(User).where(User.apple_sub == sub))
    if user is not None:
        if user.banned_at is not None:
            raise INVALID_LOGIN
        return start_session(db, user)
    if body.username is None:
        raise ApiError(
            409, "username_required", "Kies een gebruikersnaam om je account te maken.", "username"
        )
    require_age_and_privacy(body.is_at_least_16, body.accepted_privacy_version)
    check_username(body.username)
    if db.scalar(select(User.id).where(User.username == body.username)):
        raise ApiError(409, "username_taken", "Deze gebruikersnaam is al bezet.", "username")
    user = User(
        id=uuid.uuid4(),
        username=body.username,
        apple_sub=sub,
        accepted_privacy_version=body.accepted_privacy_version or "",
    )
    db.add(user)
    db.flush()
    audit.record(db, "register", user.id, method="apple")
    response.status_code = 201
    return start_session(db, user)


@router.post("/refresh", response_model=AuthResponse)
def refresh(body: RefreshIn, request: Request, db: DB) -> AuthResponse:
    ratelimit.hit("refresh-ip", client_ip(request), 120, HOUR)
    return rotate(db, body.refresh_token)


@router.post("/logout", status_code=204)
def logout(db: DB, request: Request, body: LogoutIn | None = None) -> Response:
    """Trekt de sessie in. Werkt met het access token (header) en/of het refresh token (body)."""
    session_ids: set[uuid.UUID] = set()
    if body and body.refresh_token:
        rt = db.get(RefreshToken, token_hash(body.refresh_token))
        if rt:
            session_ids.add(rt.session_id)
    if request.headers.get("authorization"):
        try:
            session_ids.add(current(request, db).session.id)
        except ApiError:
            pass  # verlopen of ongeldig token: niets om in te trekken via de header
    for sid in session_ids:
        s = db.get(AuthSession, sid)
        if s:
            audit.record(db, "logout", s.user_id)
            db.delete(s)
    return Response(status_code=204)


@router.post("/logout-all", status_code=204)
def logout_all(cur: CurrentUser, db: DB) -> Response:
    revoke_sessions(db, cur.user.id)
    audit.record(db, "logout_all", cur.user.id)
    return Response(status_code=204)


@router.post("/password-reset", status_code=202, response_model=Accepted)
def password_reset(body: ForgotIn, request: Request, db: DB, bg: BackgroundTasks) -> Accepted:
    """Altijd 202, ook bij een onbekend adres. De mail bevat een link naar een webpagina."""
    ratelimit.hit("reset-ip", client_ip(request), 10, HOUR)
    try:
        email = normalize_email(body.email)
    except ApiError:
        return Accepted()
    ratelimit.hit("reset-email", email, 5, HOUR)
    start_reset(db, email, bg)
    return Accepted()


@router.post("/email/resend", status_code=202, response_model=Accepted)
def resend_verification(cur: CurrentUser, db: DB, bg: BackgroundTasks) -> Accepted:
    ratelimit.hit("verify-resend", str(cur.user.id), 5, HOUR)
    if cur.user.pending_email:
        start_verification(db, cur.user, cur.user.pending_email, bg)
    return Accepted()
