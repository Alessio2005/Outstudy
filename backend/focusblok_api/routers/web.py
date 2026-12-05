"""Minimale webpagina's voor links uit e-mails: e-mail bevestigen, nieuw wachtwoord, uitnodiging.

Geen JavaScript, geen cookies, geen externe bronnen (strikte CSP). Tokens staan alleen in de query/form
en worden nooit gelogd. GET toont alleen een knop; pas een POST voert iets uit (mailscanners volgen links).
"""

import html

from fastapi import APIRouter, BackgroundTasks, Form, Request
from fastapi.responses import HTMLResponse
from sqlalchemy import delete, select

from .. import audit, mailer, ratelimit
from ..auth import DB, now, revoke_sessions
from ..emailflow import use_token
from ..models import EmailToken, User
from ..net import client_ip
from ..ratelimit import HOUR
from ..security.passwords import hash_password, password_problem

router = APIRouter(include_in_schema=False)

STYLE = (
    "body{font:17px -apple-system,system-ui,sans-serif;max-width:420px;margin:48px auto;padding:0 20px;"
    "color:#1c1c1e;background:#fff}h1{font-size:28px;font-weight:700}p{color:#3c3c43;line-height:1.45}"
    "input{width:100%;box-sizing:border-box;font:inherit;padding:12px;border:1px solid #d1d1d6;"
    "border-radius:10px;margin:6px 0 14px}button{width:100%;font:inherit;font-weight:600;padding:14px;"
    "border:0;border-radius:12px;background:#007aff;color:#fff}.err{color:#d70015}"
    "@media(prefers-color-scheme:dark){body{background:#000;color:#fff}p{color:#ebebf5}"
    "input{background:#1c1c1e;color:#fff;border-color:#38383a}}"
)


def page(title: str, body: str, status: int = 200) -> HTMLResponse:
    doc = (
        '<!doctype html><html lang="nl"><head><meta charset="utf-8">'
        '<meta name="viewport" content="width=device-width,initial-scale=1">'
        f'<meta name="robots" content="noindex"><title>{html.escape(title)} · FocusBlok</title>'
        f"<style>{STYLE}</style></head><body><h1>{html.escape(title)}</h1>{body}</body></html>"
    )
    return HTMLResponse(doc, status_code=status)


def _hidden(token: str) -> str:
    return f'<input type="hidden" name="token" value="{html.escape(token, quote=True)}">'


INVALID = "<p>Deze link is ongeldig of verlopen. Vraag in de app een nieuwe aan.</p>"


@router.get("/account/verify")
def verify_form(token: str = "") -> HTMLResponse:
    return page(
        "E-mailadres bevestigen",
        "<p>Tik op de knop om je e-mailadres te koppelen aan je FocusBlok-account.</p>"
        f'<form method="post" action="/account/verify">{_hidden(token)}<button>Bevestigen</button></form>',
    )


@router.post("/account/verify")
def verify_submit(request: Request, db: DB, token: str = Form("", max_length=200)) -> HTMLResponse:
    ratelimit.hit("web-verify", client_ip(request), 30, HOUR)
    et = use_token(db, token, "verify")
    if et is None:
        return page("Link verlopen", INVALID, 400)
    user = db.get(User, et.user_id)
    taken = db.scalar(select(User.id).where(User.email == et.email, User.id != et.user_id))
    et.used_at = now()
    if user is None or taken or user.pending_email != et.email:
        return page("Link verlopen", INVALID, 400)
    user.email, user.pending_email, user.email_verified_at = et.email, None, now()
    audit.record(db, "email_verified", user.id)
    return page("Gelukt", "<p>Je e-mailadres is bevestigd. Je kunt terug naar de app.</p>")


@router.get("/account/reset")
def reset_form(token: str = "") -> HTMLResponse:
    return page(
        "Nieuw wachtwoord",
        f'<form method="post" action="/account/reset">{_hidden(token)}'
        '<label>Nieuw wachtwoord<input type="password" name="password" autocomplete="new-password" '
        'minlength="12" maxlength="128" required></label>'
        '<label>Nog een keer<input type="password" name="confirm" autocomplete="new-password" '
        'minlength="12" maxlength="128" required></label><button>Opslaan</button></form>',
    )


@router.post("/account/reset")
def reset_submit(
    request: Request,
    db: DB,
    bg: BackgroundTasks,
    token: str = Form("", max_length=200),
    password: str = Form("", max_length=128),
    confirm: str = Form("", max_length=128),
) -> HTMLResponse:
    ratelimit.hit("web-reset", client_ip(request), 30, HOUR)
    et = use_token(db, token, "reset")
    if et is None:
        return page("Link verlopen", INVALID, 400)
    user = db.get(User, et.user_id)
    if user is None or user.email != et.email:
        return page("Link verlopen", INVALID, 400)
    problem = (
        "De wachtwoorden zijn niet gelijk."
        if password != confirm
        else password_problem(password, user.username, user.email)
    )
    if problem:
        return page(
            "Nieuw wachtwoord",
            f'<p class="err">{html.escape(problem)}</p>'
            f'<form method="post" action="/account/reset">{_hidden(token)}'
            '<label>Nieuw wachtwoord<input type="password" name="password" autocomplete="new-password" '
            'maxlength="128" required></label><label>Nog een keer<input type="password" name="confirm" '
            'autocomplete="new-password" maxlength="128" required></label><button>Opslaan</button></form>',
            400,
        )
    user.password_hash, user.password_peppered = hash_password(password)
    db.execute(delete(EmailToken).where(EmailToken.user_id == user.id, EmailToken.purpose == "reset"))
    revoke_sessions(db, user.id)
    audit.record(db, "password_reset", user.id)
    bg.add_task(mailer.send, mailer.password_changed_mail(user.email))
    return page(
        "Gelukt", "<p>Je wachtwoord is gewijzigd en je bent overal uitgelogd. Log opnieuw in in de app.</p>"
    )


@router.get("/i/{code}")
def invite_page(code: str) -> HTMLResponse:
    safe = html.escape(code.upper()[:12])
    return page(
        "Uitnodiging",
        f"<p>Je bent uitgenodigd voor FocusBlok. Open de app, ga naar Vrienden en voer deze code in:</p>"
        f'<p style="font-size:32px;font-weight:700;letter-spacing:4px">{safe}</p>',
    )
