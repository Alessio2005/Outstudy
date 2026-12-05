import logging
import time
import uuid

from fastapi import FastAPI, Request
from fastapi.exceptions import RequestValidationError
from fastapi.responses import JSONResponse, Response
from starlette.exceptions import HTTPException as StarletteHTTPException
from starlette.types import ASGIApp, Message, Receive, Scope, Send

from .config import get_settings
from .errors import ApiError
from .routers import auth, me, social, web

log = logging.getLogger("focusblok.http")

MAX_BODY = 16 * 1024

SECURITY_HEADERS = {
    "Strict-Transport-Security": "max-age=63072000; includeSubDomains",
    "X-Content-Type-Options": "nosniff",
    "X-Frame-Options": "DENY",
    "Referrer-Policy": "no-referrer",
    "Cross-Origin-Opener-Policy": "same-origin",
    "Cross-Origin-Resource-Policy": "same-origin",
    "Permissions-Policy": "camera=(), microphone=(), geolocation=(), interest-cohort=()",
    "Cache-Control": "no-store",
}
API_CSP = "default-src 'none'; frame-ancestors 'none'"
PAGE_CSP = "default-src 'none'; style-src 'unsafe-inline'; form-action 'self'; base-uri 'none'; frame-ancestors 'none'"


def error(status: int, code: str, message: str, field: str | None = None, headers=None) -> JSONResponse:
    body = {"code": code, "message": message}
    if field:
        body["field"] = field
    return JSONResponse({"error": body}, status_code=status, headers=headers)


class BodyLimit:
    """Weigert bodies groter dan 16 KB, ook zonder Content-Length (chunked)."""

    def __init__(self, app: ASGIApp):
        self.app = app

    async def __call__(self, scope: Scope, receive: Receive, send: Send) -> None:
        if scope["type"] != "http":
            return await self.app(scope, receive, send)
        for name, value in scope.get("headers", []):
            if name == b"content-length" and value.isdigit() and int(value) > MAX_BODY:
                return await error(413, "payload_too_large", "Verzoek is te groot.")(scope, receive, send)
        seen = 0

        async def limited() -> Message:
            nonlocal seen
            msg = await receive()
            if msg["type"] == "http.request":
                seen += len(msg.get("body", b""))
                if seen > MAX_BODY:
                    raise ApiError(413, "payload_too_large", "Verzoek is te groot.")
            return msg

        await self.app(scope, limited, send)


def create_app() -> FastAPI:
    settings = get_settings()
    settings.validate_for_production()
    prod = settings.environment == "production"
    app = FastAPI(
        title="FocusBlok API",
        version="1.0.0",
        description="Accounts, vrienden en leaderboard voor FocusBlok. Zie docs/api.md.",
        docs_url=None if prod else "/docs",
        redoc_url=None,
        openapi_url=None if prod else "/openapi.json",
    )

    @app.middleware("http")
    async def harden(request: Request, call_next) -> Response:
        start = time.perf_counter()
        if settings.require_https and request.headers.get("x-forwarded-proto", "") != "https":
            return error(400, "https_required", "Alleen HTTPS.")
        request.state.request_id = uuid.uuid4().hex[:12]
        try:
            response = await call_next(request)
        except Exception:
            log.exception("onverwachte fout id=%s", request.state.request_id)
            response = error(500, "server_error", "Er ging iets mis. Probeer het later opnieuw.")
        for k, v in SECURITY_HEADERS.items():
            response.headers.setdefault(k, v)
        page = response.headers.get("content-type", "").startswith("text/html")
        response.headers["Content-Security-Policy"] = PAGE_CSP if page else API_CSP
        response.headers["X-Request-ID"] = request.state.request_id
        route = request.scope.get("route")
        # Alleen het route-sjabloon loggen: geen query (tokens), geen IP, geen body, geen headers.
        log.info(
            "%s %s %s %.0fms id=%s",
            request.method,
            getattr(route, "path", "<onbekend>"),
            response.status_code,
            (time.perf_counter() - start) * 1000,
            request.state.request_id,
        )
        return response

    app.add_middleware(BodyLimit)

    @app.exception_handler(ApiError)
    async def api_error(_: Request, exc: ApiError) -> JSONResponse:
        return error(exc.status_code, exc.code, exc.message, exc.field, exc.headers)

    @app.exception_handler(RequestValidationError)
    async def validation_error(_: Request, exc: RequestValidationError) -> JSONResponse:
        first = exc.errors()[0] if exc.errors() else {}
        loc = [str(p) for p in first.get("loc", []) if p not in ("body", "query", "path")]
        msg = str(first.get("msg", "Ongeldige invoer.")).removeprefix("Value error, ")
        return error(400, "validation_failed", msg, loc[0] if loc else None)

    @app.exception_handler(StarletteHTTPException)
    async def http_error(_: Request, exc: StarletteHTTPException) -> JSONResponse:
        codes = {404: "not_found", 405: "method_not_allowed", 401: "unauthorized", 403: "forbidden"}
        return error(
            exc.status_code,
            codes.get(exc.status_code, "error"),
            "Niet gevonden." if exc.status_code == 404 else str(exc.detail),
        )

    @app.get("/healthz", include_in_schema=False)
    def healthz() -> dict:
        return {"status": "ok"}

    app.include_router(auth.router)
    app.include_router(me.router)
    app.include_router(social.router)
    app.include_router(web.router)
    return app


def _configure_logging() -> None:
    logging.basicConfig(level=logging.INFO, format="%(asctime)s %(levelname)s %(name)s %(message)s")


_configure_logging()
app = create_app()
