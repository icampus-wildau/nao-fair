#!/usr/bin/env bash
set -euo pipefail

root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"

if [[ ! -f "$root/nao-fair-server/pyproject.toml" || ! -f "$root/nao-fair-frontend/pnpm-lock.yaml" ]]; then
  echo 'Server or frontend checkout is missing. From this repository run: git submodule update --init' >&2
  exit 1
fi

missing=0
if ! command -v uv >/dev/null 2>&1; then
  echo 'uv is missing. Install it from https://docs.astral.sh/uv/getting-started/installation/' >&2
  missing=1
fi

# uv uses a Python 3.12 from PATH or installs its own; Git fetches Zuruf.
if ! command -v git >/dev/null 2>&1; then
  echo 'Git is missing. Install it from https://git-scm.com/downloads' >&2
  missing=1
fi

if ! command -v node >/dev/null 2>&1 || ! command -v pnpm >/dev/null 2>&1; then
  echo 'Node.js and pnpm are missing. Install Node.js 22.12+ from https://nodejs.org/ and pnpm from https://pnpm.io/installation' >&2
  missing=1
elif ! node -e 'const [maj, min] = process.versions.node.split(".").map(Number); const ok = maj > 22 || (maj === 22 && min >= 12); process.exit(ok ? 0 : 1)'; then
  echo "Node.js $(node --version) is not supported. Install Node.js 22.12+ from https://nodejs.org/" >&2
  missing=1
fi

if [[ "$missing" -ne 0 ]]; then
  exit 1
fi

cd "$root/nao-fair-server"
if ! uv sync --locked --python 3.12 --extra dev --extra robot; then
  echo 'uv sync failed. If Git could not fetch https://github.com/vschroeter/Zuruf: the repository is private; sign in with an account that can read it (gh auth login, then gh auth setup-git).' >&2
  exit 1
fi

cd "$root/nao-fair-frontend"
pnpm install --frozen-lockfile

echo 'NAO Fair is installed. Start it with ./start-nao-fair.sh or ./start-nao-fair-dev.sh'
