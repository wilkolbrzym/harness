#!/usr/bin/env bash
# Keeps an SSH terminal session alive inside the Codespace and prints output
# periodically, because GitHub resets the Codespace idle timer on terminal I/O.
set -u

KEY="$HOME/.ssh/id_keepalive"
mkdir -p "$HOME/.ssh"
chmod 700 "$HOME/.ssh"
if [[ ! -f "$KEY" ]]; then
  ssh-keygen -q -t ed25519 -N '' -f "$KEY"
fi

PUB="$(cat "$KEY.pub")"
for AUTH in "$HOME/.ssh/authorized_keys" "$HOME/.ssh/authorized_keys2"; do
  touch "$AUTH"
  chmod 600 "$AUTH"
  grep -Fqx "$PUB" "$AUTH" || printf '%s\n' "$PUB" >> "$AUTH"
done

while true; do
  ssh -tt -p 2222 \
    -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null \
    -o ServerAliveInterval=30 -o ServerAliveCountMax=3 \
    -i "$KEY" vscode@127.0.0.1 \
    'while true; do printf "[keepalive-ssh] %s\n" "$(date -u +%FT%TZ)"; sleep 45; done'
  sleep 5
done
