# syntax=docker/dockerfile:1
# Base images zijn vastgepind op digest (dependency pinning); Dependabot/Renovate kan ze bijwerken.
FROM python@sha256:168d3a5d10f2152f8e8d77b6843ac82c22a846cfefeef7afdf9aa630404e82a7 AS build
ENV PIP_NO_CACHE_DIR=1 PIP_DISABLE_PIP_VERSION_CHECK=1
WORKDIR /app
COPY requirements.txt .
# --require-hashes: alleen exact deze pakketten, met gecontroleerde hashes.
# Optioneel secret "pip_ca": extra CA-certificaat voor een bedrijfsproxy (komt niet in de image).
RUN --mount=type=secret,id=pip_ca,required=false \
    python -m venv /venv && \
    if [ -f /run/secrets/pip_ca ]; then export PIP_CERT=/run/secrets/pip_ca; fi && \
    /venv/bin/pip install --require-hashes --no-deps -r requirements.txt

FROM python@sha256:168d3a5d10f2152f8e8d77b6843ac82c22a846cfefeef7afdf9aa630404e82a7
ENV PATH=/venv/bin:$PATH PYTHONDONTWRITEBYTECODE=1 PYTHONUNBUFFERED=1
RUN useradd --system --uid 10001 --no-create-home focusblok
WORKDIR /app
COPY --from=build /venv /venv
COPY alembic.ini ./
COPY migrations ./migrations
COPY focusblok_api ./focusblok_api
USER focusblok
EXPOSE 8000
# Migraties draaien als aparte stap (zie docker-compose: service "migrate").
CMD ["uvicorn", "focusblok_api.main:app", "--host", "0.0.0.0", "--port", "8000", \
     "--no-server-header", "--no-access-log", "--proxy-headers", "--forwarded-allow-ips", "*"]
