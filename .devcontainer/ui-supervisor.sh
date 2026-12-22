#!/usr/bin/env bash
# Long-running supervisor kept alive by the zcode-ui tmux session.
# Starts Xvfb, XFCE, x11vnc, websockify (noVNC on :6080) and ZCode Desktop,
# and restarts any component that exits.
set -u

LOG_DIR="${HOME}/.zcode-ui"
mkdir -p "$LOG_DIR"
export DISPLAY=:1
export XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-/tmp/runtime-$(id -u)}"
mkdir -p "$XDG_RUNTIME_DIR"
chmod 700 "$XDG_RUNTIME_DIR"

log() { printf '[supervisor] %s %s\n' "$(date -u +%FT%TZ)" "$*" >>"$LOG_DIR/ui.log"; }

if [[ ! -d /tmp/.X11-unix ]]; then
  sudo mkdir -p /tmp/.X11-unix 2>/dev/null || mkdir -p /tmp/.X11-unix 2>/dev/null || true
  sudo chmod 1777 /tmp/.X11-unix 2>/dev/null || true
fi

# System D-Bus (quietly used by XFCE/Chrome/ZCode).
if [[ ! -S /run/dbus/system_bus_socket ]]; then
  sudo mkdir -p /run/dbus 2>/dev/null || true
  sudo dbus-daemon --system --fork 2>>"$LOG_DIR/ui.log" || true
fi

# Session D-Bus shared by the supervisor and all launched apps.
if [[ -z "${DBUS_SESSION_BUS_ADDRESS:-}" ]]; then
  if [[ -f /tmp/.zcode-ui-dbus.env ]]; then
    # shellcheck disable=SC1091
    source /tmp/.zcode-ui-dbus.env
  fi
  if [[ -z "${DBUS_SESSION_BUS_ADDRESS:-}" ]] || ! kill -0 "${DBUS_SESSION_BUS_PID:-0}" 2>/dev/null; then
    eval "$(dbus-launch --sh-syntax)"
    printf 'export DBUS_SESSION_BUS_ADDRESS=%q\nexport DBUS_SESSION_BUS_PID=%q\n' \
      "$DBUS_SESSION_BUS_ADDRESS" "$DBUS_SESSION_BUS_PID" > /tmp/.zcode-ui-dbus.env
  fi
  export DBUS_SESSION_BUS_ADDRESS
fi

while true; do
  if ! pgrep -x Xvfb >/dev/null 2>&1; then
    pkill -x xfce4-session 2>/dev/null || true
    pkill -x xfwm4 2>/dev/null || true
    pkill -x x11vnc 2>/dev/null || true
    pkill -x zcode 2>/dev/null || true
    rm -f /tmp/.X1-lock /tmp/.X11-unix/X1 2>/dev/null || true
    log "starting Xvfb"
    Xvfb :1 -screen 0 1920x1080x24 -nolisten tcp >>"$LOG_DIR/ui.log" 2>&1 &
    sleep 2
  fi

  if ! pgrep -x xfce4-session >/dev/null 2>&1; then
    log "starting xfce4-session"
    xfce4-session >>"$LOG_DIR/ui.log" 2>&1 &
    sleep 2
  fi

  if ! pgrep -x x11vnc >/dev/null 2>&1; then
    log "starting x11vnc"
    x11vnc -display :1 -forever -shared -nopw -localhost -rfbport 5900 -quiet \
      >>"$LOG_DIR/ui.log" 2>&1 &
  fi

  if ! pgrep -f 'websockify.*6080' >/dev/null 2>&1 && ! pgrep -f 'novnc_proxy.*6080' >/dev/null 2>&1; then
    log "starting noVNC on :6080"
    if command -v websockify >/dev/null 2>&1 && [[ -d /usr/share/novnc ]]; then
      websockify --web=/usr/share/novnc 0.0.0.0:6080 127.0.0.1:5900 \
        >>"$LOG_DIR/ui.log" 2>&1 &
    elif command -v novnc_proxy >/dev/null 2>&1; then
      novnc_proxy --vnc 127.0.0.1:5900 --listen 0.0.0.0:6080 \
        >>"$LOG_DIR/ui.log" 2>&1 &
    fi
  fi

  if ! pgrep -x zcode >/dev/null 2>&1; then
    log "starting ZCode Desktop"
    zcode --no-sandbox --disable-gpu --disable-dev-shm-usage --ozone-platform=x11 \
      >>"$LOG_DIR/zcode.log" 2>&1 &
  fi

  sleep 5
done
