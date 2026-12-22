#!/usr/bin/env bash
# Starts the virtual display, VNC/noVNC bridge, window manager and ZCode Desktop.
# Idempotent: called on every Codespace start via postStartCommand.
set -euo pipefail

LOG_DIR="${HOME}/.zcode-ui"
mkdir -p "$LOG_DIR"
export XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-/tmp/runtime-$(id -u)}"
mkdir -p "$XDG_RUNTIME_DIR"
chmod 700 "$XDG_RUNTIME_DIR"

log() { printf '[harness-ui] %s\n' "$*"; }

start_if_dead() {
  local name="$1"; shift
  if ! pgrep -x "$name" >/dev/null 2>&1; then
    log "starting $name"
    nohup "$@" >>"$LOG_DIR/ui.log" 2>&1 &
    sleep 1
  fi
}

start_if_dead Xvfb Xvfb :1 -screen 0 1600x1000x24 -nolisten tcp
start_if_dead fluxbox env DISPLAY=:1 fluxbox
start_if_dead x11vnc x11vnc -display :1 -forever -shared -nopw -localhost -rfbport 5900 -quiet

if ! pgrep -f 'websockify.*6080' >/dev/null 2>&1 && ! pgrep -f 'novnc_proxy.*6080' >/dev/null 2>&1; then
  log "starting noVNC on :6080"
  if command -v websockify >/dev/null 2>&1 && [[ -d /usr/share/novnc ]]; then
    nohup websockify --web=/usr/share/novnc 0.0.0.0:6080 127.0.0.1:5900 >>"$LOG_DIR/ui.log" 2>&1 &
  elif command -v novnc_proxy >/dev/null 2>&1; then
    nohup novnc_proxy --vnc 127.0.0.1:5900 --listen 0.0.0.0:6080 >>"$LOG_DIR/ui.log" 2>&1 &
  else
    log "noVNC launcher not found"
  fi
  sleep 1
fi

if ! pgrep -x zcode >/dev/null 2>&1; then
  log "starting ZCode Desktop"
  DISPLAY=:1 nohup zcode --no-sandbox --disable-gpu --disable-dev-shm-usage --ozone-platform=x11 \
    >>"$LOG_DIR/zcode.log" 2>&1 &
  sleep 2
fi

# Keep the Codespace from hitting the idle timeout: GitHub resets the timer on
# terminal output, so a tmux pane prints a line every minute.
if command -v tmux >/dev/null 2>&1 && ! tmux has-session -t keepalive 2>/dev/null; then
  log "starting keepalive tmux session"
  tmux new-session -d -s keepalive \
    'while true; do printf "[keepalive] %s\n" "$(date -u +%FT%TZ)"; sleep 60; done'
fi

log "UI: port 6080 (noVNC), ZCode log: $LOG_DIR/zcode.log"
