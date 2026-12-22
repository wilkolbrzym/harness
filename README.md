# harness

Repository used only as a container for a private GitHub Codespace that runs the
latest **ZCode Desktop** harness (4 cores, 16 GB RAM, 32 GB disk).

- The repository is public, but the Codespace (and its forwarded ports) is
  private to the repository owner.
- `harness` does **not** contain any project code, builds or binaries.
- The Codespace exposes ZCode Desktop's UI through noVNC on port **6080**
  (forwarded privately by GitHub Codespaces).

## What the Codespace does

On creation (`.devcontainer/setup-zcode.sh` and `.devcontainer/setup-persist.sh`):

1. Installs Xvfb, x11vnc, noVNC/websockify, XFCE, Google Chrome, tmux and
   build tools.
2. Resolves the newest Linux x64 ZCode version from
   <https://zcode.z.ai/en/docs/install>, downloads the `.deb` from the official
   CDN, verifies its SHA-512 against the release `latest.yml`, and installs it.
3. Creates `/workspaces/.harness-data` on the persistent Codespace volume and
   links `~/Projects`, `~/.zcode`, `~/.config/ZCode`,
   `~/.config/google-chrome`, `~/Desktop`, `.gitconfig` and `.git-credentials`
   there, so all writes are saved automatically and survive stop/start and
   container rebuilds.

On every start (`.devcontainer/start-ui.sh`):

1. Starts a detached `tmux` session `zcode-ui` running
   `.devcontainer/ui-supervisor.sh`.
2. The supervisor starts Xvfb, XFCE, x11vnc, websockify on `:6080` and
   ZCode Desktop, and restarts any component that exits.
3. Starts a `tmux` keepalive session that prints a line every minute.

Logs: `~/.zcode-ui/ui.log` and `~/.zcode-ui/zcode.log`.

## Limits

- Idle timeout is set to the maximum: **240 minutes**. Codespaces have a hard
  maximum lifetime of **12 hours**, regardless of activity.
- The keepalive session produces terminal output, which GitHub documents as
  resetting the idle timeout, but the 12-hour cap still applies.
- GitHub Free includes 120 compute hours/month (4 cores = 30 h/month) and
  15 GB-month of storage.

## Local setup used to create the Codespace

```bash
gh codespace create -R wilkolbrzym/harness \
  --machine standardLinux32gb \
  --idle-timeout 240m \
  --display-name harness
```

Open the UI with:

```bash
gh codespace ports -c harness
gh codespace code -c harness   # or open in browser from github.com/codespaces
```
