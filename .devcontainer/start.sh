#!/usr/bin/env bash
# Boots Biko inside a GitHub Codespace.
#
# Codespaces has no API for running commands after a workspace is created, so the
# devcontainer lifecycle runs this script. It brings up two servers, both
# detached, because the lifecycle command has to return:
#
#   8080 - Biko itself, the port the bootloader watches
#   8081 - this boot log as plain text, so a failed start can be read in a browser
#
# Safe to run more than once: starting an already-running workspace must not
# double-start anything.

set -u

cd "$(dirname "$0")/.." || exit 1
REPO="$PWD"
export BIKO_LOG="${BIKO_LOG:-/tmp/biko-boot.log}"
export PORT="${PORT:-8080}"
export PATH="$HOME/.local/bin:/usr/local/bin:$PATH"
export COREPACK_ENABLE_DOWNLOAD_PROMPT=0
export NODE_ENV="${NODE_ENV:-development}"

LOG="$BIKO_LOG"
printf '\n===== boot %s =====\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" >>"$LOG"

say() { printf '[biko] %s %s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$*" >>"$LOG"; }

say "repo=$REPO user=$(id -un) node=$(node --version 2>&1) npm=$(npm --version 2>&1) PORT=$PORT"

# Probe with node so the script never depends on curl being installed.
probe() {
  node -e 'const http=require("http");const r=http.get({host:"127.0.0.1",port:+process.argv[1],path:"/health",timeout:2000},res=>{process.exit(res.statusCode===200?0:1)});r.on("error",()=>process.exit(1));r.on("timeout",()=>{r.destroy();process.exit(1)})' "$1" >/dev/null 2>&1
}

# 8081 first, so whatever happens next is readable.
if ! probe 8081; then
  setsid node "$REPO/.devcontainer/logserver.js" >>"$LOG" 2>&1 </dev/null &
fi

if probe "$PORT"; then
  say "biko is already listening on $PORT"
  exit 0
fi

setsid bash -c '
  cd "$1" || exit 1
  LOG="${BIKO_LOG:-/tmp/biko-boot.log}"
  export PATH="$HOME/.local/bin:/usr/local/bin:$PATH"
  export COREPACK_ENABLE_DOWNLOAD_PROMPT=0
  say() { printf "[biko] %s %s\n" "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$*" >>"$LOG"; }

  if ! command -v pnpm >/dev/null 2>&1; then
    say "pnpm is missing; enabling corepack"
    corepack enable >>"$LOG" 2>&1 || true
  fi
  if ! command -v pnpm >/dev/null 2>&1; then
    say "corepack gave no pnpm; installing it with npm"
    sudo -n npm install -g pnpm@10.33.0 >>"$LOG" 2>&1 \
      || npm install -g pnpm@10.33.0 >>"$LOG" 2>&1 \
      || say "pnpm install failed"
  fi
  say "pnpm=$(pnpm --version 2>&1)"

  if command -v pnpm >/dev/null 2>&1 && pnpm install --reporter=append-only >>"$LOG" 2>&1; then
    say "pnpm install ok"
  else
    say "falling back to npm install"
    npm install --omit=dev --no-audit --no-fund >>"$LOG" 2>&1 \
      || say "npm install failed too; starting anyway to see what node says"
  fi

  say "starting node src/server.js"
  exec node src/server.js
' biko-boot "$REPO" >>"$LOG" 2>&1 </dev/null &

say "boot started in the background; read $LOG at port 8081"
echo "[biko] boot started, log at $LOG"
