#!/usr/bin/env bash
# Boots Biko inside a GitHub Codespace.
#
# Codespaces has no API for running commands after a workspace is created, so the
# devcontainer lifecycle runs `pnpm install && pnpm start` for us. The process is
# detached (setsid + nohup) so the lifecycle command returns immediately while the
# server keeps serving on port 8080, which is the port the bootloader watches.

set -u

cd "$(dirname "$0")/.." || exit 1

LOG="${BIKO_LOG:-/tmp/biko-boot.log}"
: > "$LOG"

setsid bash -c '
  cd "$1" || exit 1
  export COREPACK_ENABLE_DOWNLOAD_PROMPT=0

  if ! command -v pnpm >/dev/null 2>&1; then
    echo "[biko] installing pnpm"
    sudo -n npm install -g pnpm@10.33.0 2>/dev/null \
      || corepack enable --install-directory "$HOME/.local/bin" 2>/dev/null \
      || true
  fi
  export PATH="$HOME/.local/bin:$PATH"

  if ! command -v pnpm >/dev/null 2>&1; then
    echo "[biko] pnpm is unavailable, cannot continue"
    exit 1
  fi

  echo "[biko] $(date -Is) pnpm install"
  pnpm install || exit 1
  echo "[biko] $(date -Is) pnpm start"
  exec pnpm start
' biko-boot "$PWD" >>"$LOG" 2>&1 </dev/null &

echo "[biko] boot started, logs at $LOG"
