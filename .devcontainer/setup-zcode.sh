#!/usr/bin/env bash
# Installs the newest ZCode Desktop for Linux x64 plus a headless X/VNC stack.
# Safe to re-run: it reads the version currently installed from dpkg and skips
# the download when it already matches the newest version published on zcode.z.ai.
set -euo pipefail

SCRIPT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/$(basename "${BASH_SOURCE[0]}")"
if [[ ${EUID} -ne 0 ]]; then
  exec sudo -E bash "$SCRIPT" "$@"
fi

log() { printf '[harness] %s\n' "$*"; }

# Some images ship an empty /etc/machine-id, which upsets Chrome and D-Bus.
if [[ ! -s /etc/machine-id ]]; then
  tr -d '-' < /proc/sys/kernel/random/uuid > /etc/machine-id
fi

export DEBIAN_FRONTEND=noninteractive
# The devcontainers base image ships a yarn apt source whose key is broken;
# drop it so apt-get update succeeds.
rm -f /etc/apt/sources.list.d/*yarn* /etc/apt/sources.list.d/yarn*
apt-get update -y
apt-get install -y --no-install-recommends \
  ca-certificates curl git sudo build-essential cmake ninja-build pkg-config \
  xvfb x11vnc novnc websockify dbus-x11 xterm tmux \
  xfce4 xfce4-terminal xfce4-taskmanager desktop-file-utils gnome-keyring \
  fontconfig fonts-dejavu-core fonts-liberation \
  libgtk-3-0 libnotify4 libnss3 libxss1 libxtst6 xdg-utils libatspi2.0-0 libuuid1 libsecret-1-0 \
  libgbm1 libxcomposite1 libxdamage1 libxrandr2 libxkbcommon0 libpango-1.0-0 libcairo2
apt-get install -y --no-install-recommends libasound2t64 2>/dev/null \
  || apt-get install -y --no-install-recommends libasound2 2>/dev/null || true

# Google Chrome (stable channel)
if ! command -v google-chrome-stable >/dev/null 2>&1; then
  log "installing Google Chrome"
  curl -fsSL --retry 3 --max-time 300 \
    https://dl.google.com/linux/direct/google-chrome-stable_current_amd64.deb \
    -o /tmp/google-chrome-stable_current_amd64.deb
  apt-get install -y --no-install-recommends /tmp/google-chrome-stable_current_amd64.deb
  rm -f /tmp/google-chrome-stable_current_amd64.deb
fi

# Chrome needs --no-sandbox inside an unprivileged container (user namespaces
# are blocked). Provide wrappers and patch the desktop entry.
cat > /usr/local/bin/google-chrome <<'WRAPPER'
#!/bin/sh
exec /usr/bin/google-chrome-stable --no-sandbox --disable-gpu --disable-dev-shm-usage --disable-software-rasterizer "$@"
WRAPPER
chmod 755 /usr/local/bin/google-chrome
cp /usr/local/bin/google-chrome /usr/local/bin/google-chrome-stable
for entry in /usr/share/applications/google-chrome.desktop; do
  if [[ -f "$entry" ]]; then
    sed -i \
      -e 's#^Exec=/usr/bin/google-chrome-stable\( \|$\)#Exec=/usr/bin/google-chrome-stable --no-sandbox --disable-gpu --disable-dev-shm-usage --disable-software-rasterizer\1#' \
      "$entry"
  fi
done

latest_version() {
  local html ver
  html="$(curl -fsSL --retry 3 --max-time 30 https://zcode.z.ai/en/docs/install || true)"
  ver="$(printf '%s' "$html" \
    | grep -oE 'releases/[0-9]+\.[0-9]+\.[0-9]+/linux-x64/ZCode-[0-9]+\.[0-9]+\.[0-9]+-linux-x64\.deb' \
    | sed -E 's#releases/([0-9.]+)/.*#\1#' \
    | sort -V | tail -n1 || true)"
  printf '%s\n' "${ver:-4.2.1}"
}

VERSION="${ZCODE_VERSION:-$(latest_version)}"
INSTALLED="$(dpkg-query -W -f='${Version}' zcode 2>/dev/null || true)"
log "latest ZCode version: ${VERSION} (installed: ${INSTALLED:-none})"

if [[ -n "$INSTALLED" && "$INSTALLED" == "${VERSION}-"* ]]; then
  log "ZCode ${VERSION} already installed"
else
  DEB="ZCode-${VERSION}-linux-x64.deb"
  URL="https://cdn-zcode.z.ai/zcode/electron/releases/${VERSION}/linux-x64/${DEB}"
  META="https://cdn-zcode.z.ai/zcode/electron/releases/${VERSION}/linux-x64/latest.yml"
  log "downloading ${URL}"
  curl -fsSL --retry 3 --max-time 900 "$URL" -o "/tmp/${DEB}"
  EXPECTED="$(curl -fsSL --retry 3 --max-time 60 "$META" 2>/dev/null \
    | awk -v f="$DEB" '$1=="-" && $2=="url:" && $3==f {getline; if ($1=="sha512:") print $2}' || true)"
  if [[ -n "$EXPECTED" ]]; then
    ACTUAL_HEX="$(sha512sum "/tmp/${DEB}" | awk '{print $1}')"
    EXPECTED_HEX="$(printf '%s' "$EXPECTED" | base64 -d | od -An -tx1 | tr -d ' \n')"
    if [[ "$ACTUAL_HEX" != "$EXPECTED_HEX" ]]; then
      log "checksum mismatch for ${DEB}"
      exit 1
    fi
    log "sha512 verified"
  fi
  apt-get install -y --no-install-recommends "/tmp/${DEB}"
  rm -f "/tmp/${DEB}"
fi

dpkg-query -W -f='${Package} ${Version}\n' zcode
command -v zcode >/dev/null
log "ZCode installed at $(command -v zcode)"

# Desktop shortcuts for the Codespace user
REAL_USER="${SUDO_USER:-vscode}"
REAL_HOME="$(getent passwd "$REAL_USER" | cut -d: -f6)"
if [[ -n "$REAL_HOME" ]]; then
  install -d -o "$REAL_USER" -g "$REAL_USER" "$REAL_HOME/Desktop"
  for entry in google-chrome.desktop zcode.desktop; do
    if [[ -f "/usr/share/applications/$entry" ]]; then
      install -o "$REAL_USER" -g "$REAL_USER" -m 755 \
        "/usr/share/applications/$entry" "$REAL_HOME/Desktop/$entry"
    fi
  done
fi
