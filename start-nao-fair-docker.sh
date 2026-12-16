#!/usr/bin/env bash
set -euo pipefail

root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
cd "$root"

if [[ ! -f nao-fair-server/pyproject.toml || ! -f nao-fair-frontend/pnpm-lock.yaml ]]; then
  echo 'Server or frontend checkout is missing. From this repository run: git submodule update --init' >&2
  exit 1
fi

# The image is built from the server and frontend commits this repository records.
if git -C "$root" rev-parse --git-dir >/dev/null 2>&1 \
  && git -C "$root" submodule status | grep -q '^[-+U]'; then
  git -C "$root" submodule status >&2
  echo 'A submodule is not at the recorded commit. Run: git submodule update --init' >&2
  exit 1
fi

if ! command -v docker >/dev/null 2>&1; then
  echo 'Docker is missing. Install Docker Engine and the Compose plugin: https://docs.docker.com/engine/install/' >&2
  exit 1
fi

# Read access to the private Zuruf repository for the build (a BuildKit secret, not
# stored in the image). GitHub CLI users need not set it.
if [[ -z "${GITHUB_TOKEN:-}" ]] && command -v gh >/dev/null 2>&1; then
  GITHUB_TOKEN="$(gh auth token 2>/dev/null || true)"
fi
export GITHUB_TOKEN="${GITHUB_TOKEN:-}"

mkdir -p nao-fair-server/data
chmod 700 nao-fair-server/data

export HOST_UID="$(id -u)"
export HOST_GID="$(id -g)"

echo 'NAO Fair production container:'
echo "  Web UI: http://127.0.0.1:${NAO_FAIR_PORT:-8000}"
echo 'Stop with Ctrl+C.'

exec docker compose up --build
