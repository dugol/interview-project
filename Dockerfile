# Multi-stage build.
#   base -> shared runtime layer (runtime deps only)
#   dev  -> Django runserver + test tooling (used by docker-compose)
#   prod -> gunicorn, non-root, no test tooling (LAST stage = default target)

# ---------------------------------------------------------------------------
# base: shared runtime layer
# ---------------------------------------------------------------------------
FROM python:3.12-slim AS base

# Keep Python predictable inside containers.
ENV PYTHONUNBUFFERED=1 \
    PYTHONDONTWRITEBYTECODE=1 \
    PIP_NO_CACHE_DIR=1

WORKDIR /app

# Runtime dependencies only. psycopg[binary] ships precompiled wheels, so no
# gcc / libpq-dev / build-essential are needed.
COPY requirements.txt ./
RUN pip install --upgrade pip && pip install -r requirements.txt

# ---------------------------------------------------------------------------
# dev: development image (runserver + tests). Runs as root on purpose so the
# bind-mounted volume in docker-compose keeps working without permission churn.
# ---------------------------------------------------------------------------
FROM base AS dev

# Test / lint tooling on top of the runtime deps.
COPY requirements-dev.txt ./
RUN pip install -r requirements-dev.txt

COPY . .

EXPOSE 8000

CMD ["python", "manage.py", "runserver", "0.0.0.0:8000"]

# ---------------------------------------------------------------------------
# prod: production image (gunicorn, non-root, no test tooling). Must be the
# LAST stage so it is the default `docker build` target.
# ---------------------------------------------------------------------------
FROM base AS prod

COPY . .

# Run as an unprivileged user.
RUN adduser --disabled-password --gecos "" appuser \
    && chown -R appuser:appuser /app
USER appuser

EXPOSE 8000

# Liveness probe using the stdlib (the slim image has no curl).
HEALTHCHECK --interval=30s --timeout=5s --start-period=10s --retries=3 \
    CMD ["python", "-c", "import urllib.request,sys; sys.exit(0 if urllib.request.urlopen('http://localhost:8000/api/v1/health/').status == 200 else 1)"]

# gunicorn ONLY. No migrate, no collectstatic, no chained commands: migrations
# run as a separate ECS task in a later stage; the image never migrates on boot.
CMD ["gunicorn", "-c", "gunicorn.conf.py", "config.wsgi:application"]
