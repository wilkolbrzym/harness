#!/usr/bin/env bash
# Keeps user data on the persistent Codespace volume (/workspaces) and links it
# into the home directory, so writes are saved automatically and survive
# stop/start and container rebuilds.
set -euo pipefail

DATA_ROOT="/workspaces/.harness-data"

if ! mkdir -p "$DATA_ROOT" 2>/dev/null; then
  sudo mkdir -p "$DATA_ROOT"
  sudo chown -R "$(id -u):$(id -g)" "$DATA_ROOT"
fi
mkdir -p "$DATA_ROOT"/{Projects,zcode,config-ZCode,config-google-chrome,config-xfce4,config-autostart,local-share-xfce4,Desktop}

link_dir() {
  local target="$1" dest="$2"
  mkdir -p "$target"
  if [[ -L "$dest" ]]; then
    ln -sfn "$target" "$dest"
    return
  fi
  if [[ -d "$dest" ]]; then
    cp -a "$dest/." "$target/" 2>/dev/null || true
    rm -rf "$dest"
  fi
  ln -sfn "$target" "$dest"
}

mkdir -p "$HOME/.config"
link_dir "$DATA_ROOT/Projects" "$HOME/Projects"
link_dir "$DATA_ROOT/zcode" "$HOME/.zcode"
link_dir "$DATA_ROOT/config-ZCode" "$HOME/.config/ZCode"
link_dir "$DATA_ROOT/config-google-chrome" "$HOME/.config/google-chrome"
link_dir "$DATA_ROOT/config-xfce4" "$HOME/.config/xfce4"
link_dir "$DATA_ROOT/config-autostart" "$HOME/.config/autostart"
mkdir -p "$HOME/.local/share"
link_dir "$DATA_ROOT/local-share-xfce4" "$HOME/.local/share/xfce4"
link_dir "$DATA_ROOT/Desktop" "$HOME/Desktop"

for f in .gitconfig .git-credentials; do
  if [[ -f "$HOME/$f" && ! -L "$HOME/$f" ]]; then
    cp -a "$HOME/$f" "$DATA_ROOT/$f"
    rm -f "$HOME/$f"
  fi
  if [[ -f "$DATA_ROOT/$f" ]]; then
    ln -sfn "$DATA_ROOT/$f" "$HOME/$f"
  fi
done

# Keep the original /home/bosyj paths working inside the Codespace.
if [[ ! -e /home/bosyj ]]; then
  sudo ln -sfn "$HOME" /home/bosyj || true
fi

echo "[harness] persistent data root: $DATA_ROOT"
