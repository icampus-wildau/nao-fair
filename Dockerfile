# syntax=docker/dockerfile:1.10
# Build from a checkout whose submodules are at the recorded commits
# (git submodule update --init). The build context holds no operator data:
# .dockerignore drops data/, .env files and secrets.

FROM node:22-bookworm-slim AS frontend

WORKDIR /src/nao-fair-frontend
# Every input of the frozen install first, the vendored zuruf-client tarball included.
COPY nao-fair-frontend/package.json nao-fair-frontend/pnpm-lock.yaml ./
COPY nao-fair-frontend/vendor ./vendor
RUN corepack enable && corepack install && pnpm install --frozen-lockfile
COPY nao-fair-frontend/ ./
RUN pnpm run build

FROM python:3.12-slim-bookworm AS server

COPY --from=ghcr.io/astral-sh/uv:0.13.10 /uv /usr/local/bin/uv

# uv fetches the server's Zuruf dependency from Git at the locked commit. While
# github.com/vschroeter/Zuruf is private, git needs a read token: the optional build
# secret github_token. The helper reads it from the secret mount of the RUN steps
# below; it never lands in a layer, an argument or the environment.
RUN apt-get update \
    && apt-get install -y --no-install-recommends git \
    && rm -rf /var/lib/apt/lists/* \
    && git config --global credential.https://github.com.helper \
        '!f() { test -s /run/secrets/github_token || exit 0; echo username=x-access-token; printf "password=%s\n" "$(cat /run/secrets/github_token)"; }; f'

ENV UV_LINK_MODE=copy \
    UV_COMPILE_BYTECODE=1 \
    UV_PYTHON_DOWNLOADS=never \
    UV_PYTHON=/usr/local/bin/python3.12 \
    UV_PROJECT_ENVIRONMENT=/opt/nao-fair/venv \
    GIT_TERMINAL_PROMPT=0

WORKDIR /src/nao-fair-server
COPY nao-fair-server/pyproject.toml nao-fair-server/uv.lock nao-fair-server/.python-version ./
RUN --mount=type=secret,id=github_token,required=false \
    uv sync --locked --extra robot --no-install-project
# The server itself as a regular (non-editable) install: its wheel carries the
# packaged base project nao_fair/zuruf.toml.
COPY nao-fair-server/ ./
RUN --mount=type=secret,id=github_token,required=false \
    uv sync --locked --extra robot --no-editable

FROM python:3.12-slim-bookworm AS runtime

# ssh, ssh-keyscan and ssh-keygen install the robot programs (System → Programme).
RUN apt-get update \
    && apt-get install -y --no-install-recommends openssh-client \
    && rm -rf /var/lib/apt/lists/* \
    && useradd --system --uid 10001 --home-dir /nonexistent --no-create-home nao-fair \
    && mkdir /data \
    && chown nao-fair:nao-fair /data \
    && chmod 700 /data

COPY --from=server /opt/nao-fair/venv /opt/nao-fair/venv
COPY --from=frontend /src/nao-fair-frontend/dist /opt/nao-fair/frontend

# Operator data (database, keys, known robot host keys) lives only in the volume at
# /data; caches go to /tmp and end with the container.
ENV PATH=/opt/nao-fair/venv/bin:$PATH \
    PYTHONUNBUFFERED=1 \
    HOME=/tmp \
    NAO_FAIR_DB=/data/nao-fair.sqlite \
    NAO_FAIR_SECRETS=/data/operator-secrets.json \
    NAO_FAIR_FRONTEND_DIR=/opt/nao-fair/frontend

USER nao-fair
WORKDIR /tmp
EXPOSE 8000
CMD ["nao-fair"]
