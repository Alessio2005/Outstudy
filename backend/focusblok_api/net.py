from fastapi import Request

from .config import get_settings


def client_ip(request: Request) -> str:
    """IP voor rate limiting. Alleen X-Real-IP vertrouwen als de app achter onze eigen proxy staat."""
    if get_settings().trust_proxy:
        real = request.headers.get("x-real-ip")
        if real:
            return real.strip()[:64]
    return request.client.host if request.client else "unknown"
