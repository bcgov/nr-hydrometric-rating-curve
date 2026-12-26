### BUILDER IMAGE ###
FROM python:3.15-slim AS builder

# set environment variables and /venv
ENV LANG=C.UTF-8 \
    PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    PIP_DISABLE_PIP_VERSION_CHECK=1 \
    PATH="/venv/bin:$PATH"

# Install gcc, pkg-config, libcairo2-dev and cleanup apt cache
RUN apt-get update && \
    apt-get install --no-install-recommends -y gcc pkg-config libcairo2-dev && \
    rm -rf /var/lib/apt/lists/*

# Setup venv and install requirements
COPY --from=ghcr.io/astral-sh/uv:0.14.0 /uv /uvx /bin/
WORKDIR /app
COPY pyproject.toml uv.lock ./
COPY rctool/ ./rctool
COPY rctool_project/ ./rctool_project
ENV UV_PROJECT_ENVIRONMENT=/venv
RUN uv sync --frozen --no-dev --extra pdf --no-cache


### APP IMAGE ###
FROM python:3.15-slim

# Install runtime dependencies (libcairo2)
RUN apt-get update && \
    apt-get install --no-install-recommends -y libcairo2 && \
    rm -rf /var/lib/apt/lists/*

# Envars and venv
COPY --from=builder /venv /venv
ENV LANG=C.UTF-8 \
    PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    PIP_DISABLE_PIP_VERSION_CHECK=1 \
    PATH="/venv/bin:$PATH"

# Copy app and set permissions (read all, write db.sqlite3)
WORKDIR /app
COPY . /app
RUN touch ./db.sqlite3 && \
    chmod 666 ./db.sqlite3

# Use a generic non-root user for security (OpenShift will override with a random UID)
USER nobody

# Healthcheck
HEALTHCHECK --interval=60s --timeout=10s \
    CMD python manage.py check --deploy

CMD ["sh", "-c", "/app/start_app.sh"]
