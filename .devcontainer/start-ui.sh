#!/usr/bin/env bash
# Starts the virtual display + noVNC + ZCode inside a detached tmux session.
# Called on every Codespace start via postStartCommand; also safe to run manually.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LOG_DIR="${HOME}/.zcode-ui"
mkdir -p "$LOG_DIR"
export XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-/tmp/runtime-$(id -u)}"
mkdir -p "$XDG_RUNTIME_DIR"
chmod 700 "$XDG_RUNTIME_DIR"

if ! command -v tmux >/dev/null 2>&1; then
  echo "[harness-ui] tmux is not installed" >&2
  exit 1
fi

if ! tmux has-session -t zcode-ui 2>/dev/null; then
  echo "[harness-ui] starting tmux session zcode-ui"
  tmux new-session -d -s zcode-ui "bash '${SCRIPT_DIR}/ui-supervisor.sh'"
fi

if ! tmux has-session -t keepalive 2>/dev/null; then
  echo "[harness-ui] starting keepalive tmux session"
  tmux new-session -d -s keepalive \
    'while true; do printf "[keepalive] %s\n" "$(date -u +%FT%TZ)"; sleep 60; done'
fi
